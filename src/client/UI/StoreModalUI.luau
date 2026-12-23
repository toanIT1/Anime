--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local LivingUIMotion = require(script.Parent.LivingUIMotion)
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)
local UIComponents = require(script.Parent.UIComponents)

type StoreTab = "Gamepasses" | "Boosts" | "Codes"

type GamepassCardSpec = {
	Key: string,
	Title: string,
	TagPill: string,
	BadgeText: string,
	ArtKey: string,
	NeonColor: Color3,
	TopHue: Color3,
	BottomHue: Color3,
	TintBg: Color3,
	FallbackRobux: number,
	Featured: boolean?,
	Description: string,
	Tags: { UIComponents.TooltipTag },
}

type BoostCardSpec = {
	Key: string,
	Title: string,
	TagPill: string,
	BadgeText: string,
	ArtKey: string,
	NeonColor: Color3,
	TopHue: Color3,
	BottomHue: Color3,
	TintBg: Color3,
	Featured: boolean?,
	IsMythic: boolean?,
	Subtitle: string,
	Description: string,
	Tags: { UIComponents.TooltipTag },
}

local GAMEPASS_CARDS: { GamepassCardSpec } = {
	{
		Key = "GP_ExtraSquadSlots",
		Title = "+1 Squad Slot",
		TagPill = "Deploy 5 Units",
		BadgeText = "BEST",
		ArtKey = "Store_SquadSlots",
		NeonColor = Color3.fromHex("#38BDF8"),
		TopHue = Color3.fromHex("#0EA5E9"),
		BottomHue = Color3.fromHex("#075985"),
		TintBg = Color3.fromHex("#081722"),
		FallbackRobux = 399,
		Featured = true,
		Description = "Deploy 5 Units instead of 4 on the Tower Tactical Grid for higher squad DPS and survivability.",
		Tags = {
			{ Text = "PERMANENT", Color = Color3.fromHex("#38BDF8") },
			{ Text = "5-UNIT SQUAD", Color = Color3.fromHex("#4ADE80") },
		},
	},
	{
		Key = "GP_RemoteEggAndMulti",
		Title = "Remote Banner",
		TagPill = "Summon Anywhere",
		BadgeText = "10x FAST",
		ArtKey = "Store_RemoteSummon",
		NeonColor = Color3.fromHex("#C084FC"),
		TopHue = Color3.fromHex("#A855F7"),
		BottomHue = Color3.fromHex("#4C1D95"),
		TintBg = Color3.fromHex("#160B24"),
		FallbackRobux = 449,
		Featured = true,
		Description = "Open the Hourly Rotating Banner anywhere and summon 10x faster without visiting the Altar.",
		Tags = {
			{ Text = "PERMANENT", Color = Color3.fromHex("#C084FC") },
			{ Text = "REMOTE 10X", Color = Color3.fromHex("#FACC15") },
		},
	},
	{
		Key = "GP_LuckyMiner",
		Title = "Lucky Miner",
		TagPill = "2x Mine Yield",
		BadgeText = "2x YIELD",
		ArtKey = "Store_MineOre",
		NeonColor = Color3.fromHex("#FB923C"),
		TopHue = Color3.fromHex("#F97316"),
		BottomHue = Color3.fromHex("#7C2D12"),
		TintBg = Color3.fromHex("#1E1007"),
		FallbackRobux = 249,
		Description = "Permanently doubles ore and crystal production yield across all 3 Mine Zones.",
		Tags = {
			{ Text = "PERMANENT", Color = Color3.fromHex("#FB923C") },
			{ Text = "2X MINE ORE", Color = Color3.fromHex("#4ADE80") },
		},
	},
}

local BOOST_CARDS: { BoostCardSpec } = {
	{
		Key = "DP_ShopMythicUnit",
		Title = "Mythic Goku",
		TagPill = "Special Unit",
		BadgeText = "MYTHIC",
		ArtKey = "Units",
		NeonColor = Color3.fromHex("#F87171"),
		TopHue = Color3.fromHex("#F43F5E"),
		BottomHue = Color3.fromHex("#7F1D1D"),
		TintBg = Color3.fromHex("#220B0D"),
		Featured = true,
		IsMythic = true,
		Subtitle = "MYTHICAL Unit Bundle",
		Description = "Instantly recruits Mythical Son Goku (AoE Kamehameha, +17% Limit Breaker passive) into your Unit Bag.",
		Tags = {
			{ Text = "MYTHICAL", Color = Color3.fromHex("#F43F5E") },
			{ Text = "INSTANT UNIT", Color = Color3.fromHex("#FACC15") },
		},
	},
	{
		Key = "DP_LuckPotion30m",
		Title = "2x Luck (30m)",
		TagPill = "+100% Luck",
		BadgeText = "+100%",
		ArtKey = "Summon_ShopLuck",
		NeonColor = Color3.fromHex("#4ADE80"),
		TopHue = Color3.fromHex("#22C55E"),
		BottomHue = Color3.fromHex("#14532D"),
		TintBg = Color3.fromHex("#081D11"),
		Subtitle = "Timed Consumable Buff",
		Description = "Grants +100% Summon & Drop Luck for 30 minutes. Stacks with Achievements and Server Boosts.",
		Tags = {
			{ Text = "+100% LUCK", Color = Color3.fromHex("#4ADE80") },
			{ Text = "30 MIN", Color = Color3.fromHex("#38BDF8") },
		},
	},
	{
		Key = "DP_DamagePotion30m",
		Title = "2x DMG (30m)",
		TagPill = "+100% Damage",
		BadgeText = "+100%",
		ArtKey = "Stat_DMG",
		NeonColor = Color3.fromHex("#FB923C"),
		TopHue = Color3.fromHex("#F97316"),
		BottomHue = Color3.fromHex("#7C2D12"),
		TintBg = Color3.fromHex("#1E1007"),
		Subtitle = "Timed Consumable Buff",
		Description = "Doubles your entire squad's Damage (+100% DMG) across Tower Floors and Boss Raids for 30 minutes.",
		Tags = {
			{ Text = "+100% DMG", Color = Color3.fromHex("#F97316") },
			{ Text = "30 MIN", Color = Color3.fromHex("#38BDF8") },
		},
	},
	{
		Key = "DP_ServerBuff15m",
		Title = "Server Boost",
		TagPill = "+50% Luck & DMG",
		BadgeText = "2x BUFF",
		ArtKey = "Summon_ShopServer",
		NeonColor = Color3.fromHex("#C084FC"),
		TopHue = Color3.fromHex("#A855F7"),
		BottomHue = Color3.fromHex("#4C1D95"),
		TintBg = Color3.fromHex("#160D24"),
		Subtitle = "Global Server-Wide Buff",
		Description = "Activates +50% Luck and +50% Damage for EVERY player in your server for 15 minutes.",
		Tags = {
			{ Text = "SERVER-WIDE", Color = Color3.fromHex("#C084FC") },
			{ Text = "15 MIN", Color = Color3.fromHex("#38BDF8") },
		},
	},
	{
		Key = "DP_ResourceBundle",
		Title = "Tower Pack",
		TagPill = "50K Coin + 500 Gem",
		BadgeText = "BEST",
		ArtKey = "Summon_ShopPack",
		NeonColor = Color3.fromHex("#FBBF24"),
		TopHue = Color3.fromHex("#FACC15"),
		BottomHue = Color3.fromHex("#713F12"),
		TintBg = Color3.fromHex("#1C1507"),
		Featured = true,
		Subtitle = "Economy Value Bundle",
		Description = "Instantly grants 50,000 TowerCoin and 500 Gems to upgrade Soul Tower, Forge gear, and summon heroes.",
		Tags = {
			{ Text = "50K COIN", Color = Color3.fromHex("#FACC15") },
			{ Text = "500 GEMS", Color = Color3.fromHex("#38BDF8") },
		},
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

type GamepassBtnEntry = {
	Handle: AnimeTheme.JuicyBtnHandle,
	PriceText: string,
	SetPriceDisplay: (text: string, isOwned: boolean) -> (),
}

local gamepassButtons: { [string]: GamepassBtnEntry } = {}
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

local function setTab(tab: StoreTab, _playScanline: boolean?)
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
			entry.SetPriceDisplay("OWNED", true)
			entry.Handle.SetEnabled(false)
		else
			entry.SetPriceDisplay(entry.PriceText, false)
			entry.Handle.SetEnabled(true)
		end
	end

	local resetCount = 0
	if profile and profile.DailyTracking then
		resetCount = profile.DailyTracking.PotentialResetBPlusCountToday or 0
	end
	local maxDaily = GameConfig.ServerLimits.DailyBPlusResetLimit or 5
	if resetDailyLabel then
		resetDailyLabel.Text = string.format("%d/%d", resetCount, maxDaily)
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

type StoreCardBuildOpts = {
	Parent: Instance,
	Name: string,
	LayoutOrder: number,
	Position: UDim2?,
	Size: UDim2,
	Title: string,
	PillText: string,
	BadgeText: string,
	ArtKey: string,
	NeonColor: Color3,
	TopHue: Color3,
	BottomHue: Color3,
	TintBg: Color3,
	PriceText: string,
	Featured: boolean?,
	IsMythic: boolean?,
	Compact: boolean?,
	OnBuy: () -> (),
	BuildTooltip: (owner: GuiObject) -> UIComponents.HoverTooltipSpec,
}

-- Inset dark-obsidian glowing Robux price pill mounted inside an inverted bottom-bright CTA button
local function attachInsetRobuxPill(
	handle: AnimeTheme.JuicyBtnHandle,
	initialText: string,
	glowColor: Color3,
	zIndex: number,
	maxTextSize: number
): (string, boolean) -> ()
	handle.Label.Visible = false

	local pill = Instance.new("Frame")
	pill.Name = "InsetRobuxPill"
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.Size = UDim2.new(1, -12, 0, 26)
	pill.BackgroundColor3 = Color3.fromHex("#080A10")
	pill.BackgroundTransparency = 0.28
	pill.BorderSizePixel = 0
	pill.Active = false
	pill.ZIndex = zIndex
	pill.Parent = handle.Face
	AnimeTheme.AddCorner(pill, UDim.new(0, 7))

	local pillStroke = Instance.new("UIStroke")
	pillStroke.Name = "PillGlowStroke"
	pillStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	pillStroke.LineJoinMode = Enum.LineJoinMode.Round
	pillStroke.Thickness = 1.2
	pillStroke.Color = glowColor
	pillStroke.Transparency = 0.22
	pillStroke.Parent = pill

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 5)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = pill

	-- DropShadow MUST be false inside a UIListLayout container, otherwise the shadow ImageLabel
	-- lays out as a second sibling icon next to the Robux icon!
	local robuxIcon = AnimeIcons.CreateImage(pill, "Store_RobuxIcon", {
		Name = "InsetRobuxIconAI",
		Size = UDim2.fromOffset(16, 16),
		DropShadow = false,
		ZIndex = zIndex + 1,
	})
	robuxIcon.LayoutOrder = 1

	local priceLbl = Instance.new("TextLabel")
	priceLbl.Name = "InsetPriceLabel"
	priceLbl.LayoutOrder = 2
	priceLbl.Size = UDim2.fromOffset(0, 20)
	priceLbl.AutomaticSize = Enum.AutomaticSize.X
	priceLbl.BackgroundTransparency = 1
	AnimeTheme.ApplyBoldItalicFont(priceLbl)
	priceLbl.TextSize = maxTextSize
	priceLbl.TextColor3 = Color3.new(1, 1, 1)
	priceLbl.Text = string.upper(initialText)
	priceLbl.ZIndex = zIndex + 1
	priceLbl.Parent = pill
	AnimeTheme.ApplyTextStroke(priceLbl, 2.0, Color3.new(0, 0, 0))

	return function(nextText: string, isOwned: boolean)
		priceLbl.Text = string.upper(nextText)
		robuxIcon.Visible = not isOwned
		if isOwned then
			priceLbl.TextColor3 = Color3.fromHex("#9CA3AF")
			pillStroke.Color = AnimeTheme.Colors.MutedBorder
			pillStroke.Transparency = 0.45
		else
			priceLbl.TextColor3 = Color3.new(1, 1, 1)
			pillStroke.Color = glowColor
			pillStroke.Transparency = 0.22
		end
	end
end

local function buildStoreCard(opts: StoreCardBuildOpts): (Frame, AnimeTheme.JuicyBtnHandle, (string, boolean) -> ())
	local compact = opts.Compact == true
	local obsidian = Color3.fromHex("#0B0D12")

	-- Outer wrapper keeps ClipsDescendants = false for overflowing top-right badge & breakout icon
	local card = Instance.new("Frame")
	card.Name = opts.Name
	card.LayoutOrder = opts.LayoutOrder
	card.Position = opts.Position or UDim2.fromOffset(0, 0)
	card.Size = opts.Size
	card.BackgroundTransparency = 1
	card.BorderSizePixel = 0
	card.ClipsDescendants = false
	card.ZIndex = 47
	card.Parent = opts.Parent

	-- Clipped card surface with rich vertical two-tone hue gradient over obsidian
	local surface = Instance.new("Frame")
	surface.Name = "CardSurface"
	surface.Size = UDim2.fromScale(1, 1)
	surface.BackgroundColor3 = Color3.new(1, 1, 1)
	surface.BackgroundTransparency = 0.04
	surface.BorderSizePixel = 0
	surface.ClipsDescendants = true
	surface.ZIndex = 47
	surface.Parent = card
	AnimeTheme.AddCorner(surface, UDim.new(0, 12))

	-- Anti-slop dark layered card surface: restrained 14% top accent wash into deep obsidian
	local bgGrad = Instance.new("UIGradient")
	bgGrad.Name = "SemanticHueGradient"
	bgGrad.Rotation = 90
	bgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, opts.TopHue:Lerp(obsidian, 0.80)),
		ColorSequenceKeypoint.new(0.42, opts.BottomHue:Lerp(obsidian, 0.88)),
		ColorSequenceKeypoint.new(1.00, obsidian),
	})
	bgGrad.Parent = surface

	-- Matching 1.5px colored gradient UIStroke with 1-frame #FFFFFF 2px hover snap
	local stroke = Instance.new("UIStroke")
	stroke.Name = "CardStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Thickness = 1.5
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = 0.04
	stroke.Parent = surface

	local strokeGrad = Instance.new("UIGradient")
	strokeGrad.Name = "StrokeGradient"
	strokeGrad.Rotation = 90
	strokeGrad.Color = ColorSequence.new(
		opts.NeonColor:Lerp(Color3.new(1, 1, 1), 0.20),
		opts.BottomHue:Lerp(obsidian, 0.25)
	)
	strokeGrad.Parent = stroke

	-- Top 1px inner specular highlight
	local topRim = Instance.new("Frame")
	topRim.Name = "TopRim"
	topRim.Size = UDim2.new(1, -16, 0, 1)
	topRim.Position = UDim2.fromOffset(8, 1)
	topRim.BackgroundColor3 = Color3.new(1, 1, 1)
	topRim.BackgroundTransparency = 0.72
	topRim.BorderSizePixel = 0
	topRim.Active = false
	topRim.ZIndex = 48
	topRim.Parent = surface

	-- Soft top-down ambient glow behind icon (no hard circle edges)
	local spotHalo = Instance.new("Frame")
	spotHalo.Name = "RadialSpotlight"
	spotHalo.Position = UDim2.fromScale(0, 0)
	spotHalo.Size = UDim2.new(1, 0, 0.62, 0)
	spotHalo.BackgroundColor3 = opts.NeonColor
	spotHalo.BackgroundTransparency = 0
	spotHalo.BorderSizePixel = 0
	spotHalo.Active = false
	spotHalo.ZIndex = 48
	spotHalo.Parent = surface
	AnimeTheme.AddCorner(spotHalo, UDim.new(0, 10))
	local spotGrad = Instance.new("UIGradient")
	spotGrad.Rotation = 90
	spotGrad.Color = ColorSequence.new(opts.NeonColor:Lerp(Color3.new(1, 1, 1), 0.25), opts.NeonColor)
	spotGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 0.86),
		NumberSequenceKeypoint.new(0.50, 0.94),
		NumberSequenceKeypoint.new(1.00, 1.00),
	})
	spotGrad.Parent = spotHalo

	-- Periodic diagonal specular sheen sweep on featured/Mythic cards
	if opts.Featured or opts.IsMythic then
		LivingUIMotion.AttachSpecularSheen(surface, 3.5, 0.28)
	end

	-- Breakout AI Icon (or 3D Goku bust for Mythic Goku bundle) sitting over radial spotlight
	if opts.Name == "DP_ShopMythicUnit" or opts.Name == "DP_MythicGoku" or opts.Title == "Mythic Goku" then
		local bustWrap = Instance.new("Frame")
		bustWrap.Name = "MythicBustWrap"
		bustWrap.AnchorPoint = Vector2.new(0.5, 0)
		bustWrap.Position = UDim2.new(0.5, 0, 0, 6)
		bustWrap.Size = UDim2.fromOffset(74, 74)
		bustWrap.BackgroundColor3 = opts.TintBg
		bustWrap.BackgroundTransparency = 0.16
		bustWrap.BorderSizePixel = 0
		bustWrap.ClipsDescendants = true
		bustWrap.ZIndex = 50
		bustWrap.Parent = card
		AnimeTheme.AddCorner(bustWrap, UDim.new(0, 10))
		local bustStroke = Instance.new("UIStroke")
		bustStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		bustStroke.Color = opts.NeonColor
		bustStroke.Thickness = 1.5
		bustStroke.Parent = bustWrap
		PortraitAndIconRenderer.AttachUnitBustPortrait(bustWrap, "DB_Goku", false)
	else
		local iconPx = if compact then 76 else 84
		AnimeIcons.CreateImage(card, opts.ArtKey, {
			Name = "StoreCardIconAI",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, -4),
			Size = UDim2.fromOffset(iconPx, iconPx),
			Tint = opts.NeonColor:Lerp(Color3.new(1, 1, 1), 0.52),
			DropShadow = true,
			ZIndex = 51,
		})
	end

	-- Overflowing top-right dark-gold corner value badge straddling corner
	local badge = Instance.new("Frame")
	badge.Name = "CornerValueBadge"
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, 6, 0, -6)
	badge.Size = UDim2.fromOffset(0, if compact then 20 else 22)
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.BackgroundColor3 = Color3.fromHex("#0A090B")
	badge.BackgroundTransparency = 0.04
	badge.BorderSizePixel = 0
	badge.Active = false
	badge.ZIndex = 54
	badge.Parent = card
	AnimeTheme.AddCorner(badge, UDim.new(0, 7))

	local badgeGrad = Instance.new("UIGradient")
	badgeGrad.Rotation = 90
	badgeGrad.Color = ColorSequence.new(Color3.fromHex("#241B0B"), Color3.fromHex("#0A090B"))
	badgeGrad.Parent = badge

	local badgeStroke = Instance.new("UIStroke")
	badgeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	badgeStroke.LineJoinMode = Enum.LineJoinMode.Round
	badgeStroke.Color = Color3.fromHex("#FACC15")
	badgeStroke.Thickness = 1.5
	badgeStroke.Parent = badge

	local badgePad = Instance.new("UIPadding")
	badgePad.PaddingLeft = UDim.new(0, 7)
	badgePad.PaddingRight = UDim.new(0, 7)
	badgePad.Parent = badge

	local badgeLbl = Instance.new("TextLabel")
	badgeLbl.Size = UDim2.fromScale(0, 1)
	badgeLbl.AutomaticSize = Enum.AutomaticSize.X
	badgeLbl.BackgroundTransparency = 1
	badgeLbl.Font = Enum.Font.BuilderSansExtraBold
	badgeLbl.TextSize = if compact then 10 else 11
	badgeLbl.TextColor3 = Color3.fromHex("#FDE047")
	badgeLbl.Text = string.upper(opts.BadgeText)
	badgeLbl.ZIndex = 55
	badgeLbl.Parent = badge
	AnimeTheme.ApplyTextStroke(badgeLbl, 2.0, Color3.new(0, 0, 0))

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(8, 86)
	titleLbl.Size = UDim2.new(1, -16, 0, 24)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.BuilderSansExtraBold
	titleLbl.TextSize = if compact then 15 else 17
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = Color3.new(1, 1, 1)
	titleLbl.Text = opts.Title
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = 50
	titleLbl.Parent = surface
	AnimeTheme.ApplyTextConstraint(titleLbl, 10, if compact then 15 else 17)
	AnimeTheme.ApplyTextStroke(titleLbl, 2.0, Color3.new(0, 0, 0))

	local pillBox = Instance.new("Frame")
	pillBox.Name = "PerkPill"
	pillBox.AnchorPoint = Vector2.new(0.5, 0)
	pillBox.Position = UDim2.new(0.5, 0, 0, 116)
	pillBox.Size = UDim2.new(1, if compact then -16 else -22, 0, 24)
	pillBox.BackgroundColor3 = Color3.fromHex("#08090E")
	pillBox.BackgroundTransparency = 0.16
	pillBox.BorderSizePixel = 0
	pillBox.ZIndex = 50
	pillBox.Parent = surface
	AnimeTheme.AddCorner(pillBox, UDim.new(0, 7))
	AnimeTheme.AddGlassStroke(pillBox, opts.NeonColor, 1.0, 0.52)

	local pillLbl = Instance.new("TextLabel")
	pillLbl.Position = UDim2.fromOffset(6, 0)
	pillLbl.Size = UDim2.new(1, -12, 1, 0)
	pillLbl.BackgroundTransparency = 1
	pillLbl.Font = Enum.Font.BuilderSansBold
	pillLbl.TextSize = 11
	pillLbl.TextColor3 = Color3.fromHex("#E2E8F0")
	pillLbl.Text = opts.PillText
	pillLbl.TextTruncate = Enum.TextTruncate.AtEnd
	pillLbl.ZIndex = 51
	pillLbl.Parent = pillBox
	AnimeTheme.ApplyTextConstraint(pillLbl, 8, 11)

	local btnPalette = if opts.IsMythic then AnimeTheme.Colors.ActionGold else AnimeTheme.Colors.ActionGreen
	local buyBtn = AnimeTheme.CreateJuicyButtonHandle({
		Parent = card,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, if compact then -10 else -12),
		Size = UDim2.new(1, if compact then -16 else -20, 0, 40),
		Text = "",
		TextSize = if compact then 13 else 14,
		LightColor = btnPalette.Light,
		DarkColor = btnPalette.Dark,
		SparkOnClick = true,
		ZIndex = 50,
		OnClick = opts.OnBuy,
	})
	local setPriceDisplay = attachInsetRobuxPill(
		buyBtn,
		opts.PriceText,
		if opts.IsMythic then Color3.fromHex("#FACC15") else Color3.fromHex("#6FED57"),
		54,
		if compact then 13 else 14
	)

	-- 1-frame #FFFFFF 2px hover snap + cursor-tracking tooltip
	AnimeTheme.AttachCardHoverSnap(card, stroke)
	UIComponents.BindHoverTooltip(card, function()
		return opts.BuildTooltip(card)
	end)

	return card, buyBtn, setPriceDisplay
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
		Size = UDim2.fromOffset(860, 520),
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
	introTitle.Font = Enum.Font.BuilderSansExtraBold
	introTitle.TextSize = 14
	introTitle.TextXAlignment = Enum.TextXAlignment.Left
	introTitle.TextColor3 = AnimeTheme.Colors.TextGold
	introTitle.Text = "Exclusive Multiverse Store"
	introTitle.ZIndex = 48
	introTitle.Parent = intro
	AnimeTheme.ApplyTextStroke(introTitle, 1.5)

	local introSub = Instance.new("TextLabel")
	introSub.Position = UDim2.fromOffset(44, 21)
	introSub.Size = UDim2.new(1, -56, 0, 14)
	introSub.BackgroundTransparency = 1
	introSub.Font = Enum.Font.BuilderSansBold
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
	rowFrame.Position = UDim2.fromOffset(0, 6)
	rowFrame.Size = UDim2.new(1, 0, 0, 226)
	rowFrame.BackgroundTransparency = 1
	rowFrame.ClipsDescendants = false
	rowFrame.ZIndex = 46
	rowFrame.Parent = gpPage

	local gapScale = 0.016
	local cardCount = math.max(1, #GAMEPASS_CARDS)
	local cardScaleW = (1 - gapScale * (cardCount - 1)) / cardCount
	for idx, spec in ipairs(GAMEPASS_CARDS) do
		local gpCfg = (GameConfig.Monetization.Gamepasses :: { [string]: any })[spec.Key]
		local robux = if gpCfg and gpCfg.Robux then gpCfg.Robux else spec.FallbackRobux
		local priceText = AnimeTheme.FormatNumber(robux) .. " R$"
		local descText = if gpCfg and gpCfg.Description then tostring(gpCfg.Description) else spec.Description
		local xScale = (idx - 1) * (cardScaleW + gapScale)

		local _, buyHandle, setPriceDisplay = buildStoreCard({
			Parent = rowFrame,
			Name = spec.Key,
			LayoutOrder = idx,
			Position = UDim2.fromScale(xScale, 0),
			Size = UDim2.new(cardScaleW, 0, 1, 0),
			Title = spec.Title,
			PillText = spec.TagPill,
			BadgeText = spec.BadgeText,
			ArtKey = spec.ArtKey,
			NeonColor = spec.NeonColor,
			TopHue = spec.TopHue,
			BottomHue = spec.BottomHue,
			TintBg = spec.TintBg,
			PriceText = priceText,
			Featured = spec.Featured,
			OnBuy = function()
				invokeRetention({ Action = "PromptRobuxItem", Key = spec.Key })
			end,
			BuildTooltip = function(owner: GuiObject): UIComponents.HoverTooltipSpec
				local prof = UIComponents.GetProfile()
				local isOwned = prof ~= nil and prof.OwnedGamepasses ~= nil and prof.OwnedGamepasses[spec.Key] == true
				return {
					Owner = owner,
					Title = spec.Title,
					Subtitle = if isOwned then "OWNED GAMEPASS" else "Permanent Gamepass",
					SubtitleColor = if isOwned then AnimeTheme.Colors.TextGreen else spec.NeonColor,
					Description = descText,
					IconKey = spec.ArtKey,
					IconTint = spec.NeonColor:Lerp(Color3.new(1, 1, 1), 0.45),
					AccentColor = spec.NeonColor,
					Tags = spec.Tags,
					FooterText = if isOwned
						then "Active on your account permanently"
						else string.format("Permanent Upgrade • %s • Click to Purchase", priceText),
				}
			end,
		})
		gamepassButtons[spec.Key] = {
			Handle = buyHandle,
			PriceText = priceText,
			SetPriceDisplay = setPriceDisplay,
		}
	end

	-- Horizontal Gold POTENTIAL RESET (B+ GUARANTEED) Banner (Y: 244..318)
	local goldBanner = AnimeTheme.CreateInnerCard(
		gpPage,
		UDim2.new(1, 0, 0, 74),
		UDim2.fromOffset(0, 244),
		AnimeTheme.Colors.Store.Neon,
		47,
		nil,
		{ EnableHoverSnap = true }
	)
	UIComponents.BindHoverTooltip(goldBanner, function(): UIComponents.HoverTooltipSpec
		local prof = UIComponents.GetProfile()
		local usedToday = if prof and prof.DailyTracking then (prof.DailyTracking.PotentialResetBPlusCountToday or 0) else 0
		local maxDaily = GameConfig.ServerLimits.DailyBPlusResetLimit or 5
		local vouchers = if prof and prof.Materials then (prof.Materials.BPlusResetVoucher or 0) else 0
		return {
			Owner = goldBanner,
			Title = "Potential Reset (B+ Guaranteed)",
			Subtitle = "Premium Unit Reroll",
			SubtitleColor = Color3.fromHex("#FACC15"),
			Description = "Rerolls your currently selected unit's Potential grade with guaranteed Rank B, A, or S.",
			IconKey = "Store_PotentialReset",
			AccentColor = Color3.fromHex("#FACC15"),
			Tags = {
				{ Text = "GUARANTEED B/A/S", Color = Color3.fromHex("#FACC15") },
				{ Text = string.format("%d/%d DAILY", usedToday, maxDaily), Color = Color3.fromHex("#38BDF8") },
			},
			FooterText = if vouchers >= 1
				then string.format("You own %d B+ Reset Voucher(s)!", vouchers)
				else "2,000 R$ per reroll • Select target unit in Units [U]",
		}
	end)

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
	rTitle.Font = Enum.Font.BuilderSansExtraBold
	rTitle.TextSize = 17
	rTitle.TextXAlignment = Enum.TextXAlignment.Left
	rTitle.TextColor3 = AnimeTheme.Colors.TextGold
	rTitle.Text = "POTENTIAL RESET"
	rTitle.ZIndex = 49
	rTitle.Parent = goldBanner
	AnimeTheme.ApplyTextStroke(rTitle, 1.8)

	local rDesc = Instance.new("TextLabel")
	rDesc.Position = UDim2.fromOffset(80, 29)
	rDesc.Size = UDim2.new(0.56, 0, 0, 17)
	rDesc.BackgroundTransparency = 1
	rDesc.Font = Enum.Font.BuilderSansBold
	rDesc.TextSize = 13
	rDesc.TextXAlignment = Enum.TextXAlignment.Left
	rDesc.TextColor3 = AnimeTheme.Colors.TextSecondary
	rDesc.Text = "Guaranteed B, A, or S rank"
	rDesc.TextTruncate = Enum.TextTruncate.AtEnd
	rDesc.ZIndex = 49
	rDesc.Parent = goldBanner
	AnimeTheme.ApplyTextConstraint(rDesc, 11, 13)

	local rTarget = Instance.new("TextLabel")
	rTarget.Position = UDim2.fromOffset(80, 48)
	rTarget.Size = UDim2.fromOffset(220, 18)
	rTarget.BackgroundTransparency = 1
	rTarget.Font = Enum.Font.BuilderSansBold
	rTarget.TextSize = 12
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
	rDaily.Font = Enum.Font.BuilderSansBold
	rDaily.TextSize = 12
	rDaily.TextXAlignment = Enum.TextXAlignment.Left
	rDaily.TextColor3 = AnimeTheme.Colors.TextGold
	rDaily.Text = "0/5"
	rDaily.ZIndex = 49
	rDaily.Parent = goldBanner
	resetDailyLabel = rDaily

	local resetBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = goldBanner,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(146, 42),
		Text = "",
		TextSize = 15,
		LightColor = AnimeTheme.Colors.ActionGold.Light,
		DarkColor = AnimeTheme.Colors.ActionGold.Dark,
		SparkOnClick = true,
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
	attachInsetRobuxPill(resetBtnHandle, "2,000 R$", Color3.fromHex("#FACC15"), 53, 14)
	LivingUIMotion.AttachSpecularSheen(resetBtnHandle.Face, 3.5, 0.28)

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
	pLbl.Font = Enum.Font.BuilderSansExtraBold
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
	pInput.Font = Enum.Font.BuilderSansBold
	pInput.TextSize = 13
	pInput.TextXAlignment = Enum.TextXAlignment.Left
	pInput.TextColor3 = AnimeTheme.Colors.TextPrimary
	pInput.PlaceholderColor3 = AnimeTheme.Colors.TextMuted
	pInput.PlaceholderText = "Enter code..."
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
	bGrid.CellSize = UDim2.fromOffset(148, 222)
	bGrid.CellPadding = UDim2.fromOffset(12, 14)
	bGrid.SortOrder = Enum.SortOrder.LayoutOrder
	bGrid.Parent = bPage

	local bPad = Instance.new("UIPadding")
	bPad.PaddingTop = UDim.new(0, 14)
	bPad.PaddingLeft = UDim.new(0, 10)
	bPad.PaddingRight = UDim.new(0, 14)
	bPad.PaddingBottom = UDim.new(0, 14)
	bPad.Parent = bPage

	for idx, bSpec in ipairs(BOOST_CARDS) do
		local dp = (GameConfig.Monetization.DevProducts :: { [string]: any })[bSpec.Key]
		local robux = if dp and dp.Robux then dp.Robux else 99
		local priceText = AnimeTheme.FormatNumber(robux) .. " R$"
		buildStoreCard({
			Parent = bPage,
			Name = bSpec.Key,
			LayoutOrder = idx,
			Position = nil,
			Size = UDim2.fromOffset(148, 222),
			Title = bSpec.Title,
			PillText = bSpec.TagPill,
			BadgeText = bSpec.BadgeText,
			ArtKey = bSpec.ArtKey,
			NeonColor = bSpec.NeonColor,
			TopHue = bSpec.TopHue,
			BottomHue = bSpec.BottomHue,
			TintBg = bSpec.TintBg,
			PriceText = priceText,
			Featured = bSpec.Featured,
			IsMythic = bSpec.IsMythic,
			Compact = true,
			OnBuy = function()
				invokeRetention({ Action = "PromptRobuxItem", ProductKey = bSpec.Key })
			end,
			BuildTooltip = function(owner: GuiObject): UIComponents.HoverTooltipSpec
				return {
					Owner = owner,
					Title = if dp and dp.Name then tostring(dp.Name) else bSpec.Title,
					Subtitle = bSpec.Subtitle,
					SubtitleColor = bSpec.NeonColor,
					Description = bSpec.Description,
					IconKey = bSpec.ArtKey,
					IconTint = bSpec.NeonColor:Lerp(Color3.new(1, 1, 1), 0.45),
					AccentColor = bSpec.NeonColor,
					Tags = bSpec.Tags,
					FooterText = string.format("Repeatable Store Item • %s • Click to Purchase", priceText),
				}
			end,
		})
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
	cTitle.Font = Enum.Font.BuilderSansExtraBold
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
	cHint.Font = Enum.Font.BuilderSansBold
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
	cBox.Font = Enum.Font.BuilderSansBold
	cBox.TextSize = 15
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
	gTitle.Font = Enum.Font.BuilderSansExtraBold
	gTitle.TextSize = 18
	gTitle.TextXAlignment = Enum.TextXAlignment.Left
	gTitle.TextColor3 = AnimeTheme.Colors.TextGold
	gTitle.Text = "COMMUNITY GROUP BONUS"
	gTitle.ZIndex = 49
	gTitle.Parent = grpCard
	AnimeTheme.ApplyTextStroke(gTitle, 1.6)

	local gr = GameConfig.Retention.GroupReward
	local gDesc = Instance.new("TextLabel")
	gDesc.Position = UDim2.fromOffset(20, 46)
	gDesc.Size = UDim2.new(0.62, 0, 0, 40)
	gDesc.BackgroundTransparency = 1
	gDesc.Font = Enum.Font.BuilderSansBold
	gDesc.TextSize = 13
	gDesc.TextWrapped = true
	gDesc.TextXAlignment = Enum.TextXAlignment.Left
	gDesc.TextColor3 = AnimeTheme.Colors.TextPrimary
	gDesc.Text = string.format("Reward: %s TowerCoin + %d Gems", AnimeTheme.FormatNumber(gr.TowerCoin or 0), gr.Gems or 0)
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

	setTab("Gamepasses", false)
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

