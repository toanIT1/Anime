--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local PlaceConfig = require(ReplicatedStorage.Shared.PlaceConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local LivingUIMotion = require(script.Parent.LivingUIMotion)
local UIComponents = require(script.Parent.UIComponents)
local TeleportUI = require(script.Parent.TeleportUI)
local Palette = require(script.Parent.UITheme).Palette
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)

type SummonAnnouncePayload = {
	PlayerName: string,
	UnitId: string,
	UnitName: string,
	Rarity: string,
	Potential: string,
}

local ACHIEVEMENT_BRANCH_FIELDS: { { Branch: Types.AchievementBranch, Field: string } } = {
	{ Branch = "Playtime", Field = "PlaytimeSeconds" },
	{ Branch = "Kills", Field = "MonstersKilled" },
	{ Branch = "TowerFloor", Field = "HighestTowerFloor" },
	{ Branch = "Summons", Field = "TotalSummons" },
	{ Branch = "TowerBosses", Field = "TotalBossesCleared" },
}

local SPRINT_DEBOUNCE_SECONDS = 0.16

-- Vivid neon-obsidian HUD tile palettes matching reference video
local HUD_STORE_NEON = AnimeTheme.Colors.TextGold
local HUD_INVENTORY_NEON = AnimeTheme.Colors.TextCyan
local HUD_SETTINGS_NEON = AnimeTheme.Colors.TextSoft
local HUD_PROFILE_NEON = AnimeTheme.Colors.AccentViolet
local HUD_SPRINT_NEON = AnimeTheme.Colors.TextGreen
local HUD_SPRINT_ACTIVE_GOLD = AnimeTheme.Colors.AccentGold

local HUDAndSidebarUI = {}

local localPlayer = Players.LocalPlayer
local controllersRef: any = nil
local initialized = false
local started = false

-- Persistent Top 2 Currency Pills (TowerCoin + Gems, ZIndex 100)
local topCurrencyContainer: Frame? = nil
local coinValueLabel: TextLabel? = nil
local coinDisplayValue = 0
local coinTargetValue = 0
local coinStartValue = 0
local coinTweenStartClock = 0
local coinTweenDuration = 0.35
local coinInitialized = false

local gemsValueLabel: TextLabel? = nil
local gemsDisplayValue = 0
local gemsTargetValue = 0
local gemsStartValue = 0
local gemsTweenStartClock = 0
local gemsInitialized = false

-- Left Collapsible HUD (CollapseToggleBtn outside ButtonsSlideContainer)
local leftHudAnchor: Frame? = nil
local collapseArrowImg: ImageLabel? = nil
local leftCollapseStroke: UIStroke? = nil
local leftCollapseHovered = false
local buttonsSlideContainer: Frame? = nil
local hudSlideTween: Tween? = nil
local isLeftHudCollapsed = false
local achievementDot: Frame? = nil

-- Right Collapsible HUD (RightCollapseToggleBtn + Profile [P])
local rightHudAnchor: Frame? = nil
local rightCollapseArrowImg: ImageLabel? = nil
local rightCollapseStroke: UIStroke? = nil
local rightCollapseHovered = false
local rightSlideContainer: Frame? = nil
local rightSlideTween: Tween? = nil
local isRightHudCollapsed = false

-- Bottom-Right Action Button (Sprint only - click attack & commander skills removed)
local bottomRightActions: Frame? = nil
local sprintHandle: AnimeTheme.SquareHudHandle? = nil

-- Bottom-Center Equipped Squad Hotbar Dock
local bottomSquadDock: Frame? = nil
local bottomSquadCardsRow: Frame? = nil
local lastBottomSquadSig = ""

-- Active Tower Top Bar
local towerBar: Frame? = nil
local towerBarStroke: UIStroke? = nil
local towerFloorLabel: TextLabel? = nil
local towerDetailLabel: TextLabel? = nil
local towerTimerLabel: TextLabel? = nil
local towerStartBtn: AnimeTheme.JuicyBtnHandle? = nil
local towerViewBtn: AnimeTheme.JuicyBtnHandle? = nil
local towerActionBusy = false
local towerModeActive = false
local towerCurrentPhase: string? = nil
local towerTimeLeft = 0
local towerLastSyncClock = 0

-- Active 3D Mine View Top Bar
local mineViewBar: Frame? = nil
local mineViewTitleLabel: TextLabel? = nil
local mineViewingZone: number? = nil
local mineActionBusy = false

-- Global Summon Announcements
local announceQueue: { SummonAnnouncePayload } = {}
local announceRunning = false

local lastSprintToggleClock = 0
local lastAutoSprintTryClock = 0

local function playSFX(name: string)
	if controllersRef and controllersRef.WorldAndVFXController and controllersRef.WorldAndVFXController.PlayLocalSFX then
		pcall(controllersRef.WorldAndVFXController.PlayLocalSFX, name)
	end
end

local function escapeRichText(str: string): string
	local escaped = string.gsub(str, "&", "&amp;")
	escaped = string.gsub(escaped, "<", "&lt;")
	escaped = string.gsub(escaped, ">", "&gt;")
	return escaped
end

local function formatMMSS(totalSeconds: number): string
	local sec = math.max(0, math.floor(totalSeconds + 0.5))
	local mins = math.floor(sec / 60)
	local rem = sec % 60
	return string.format("%02d:%02d", mins, rem)
end

local function hasClaimableAchievement(profile: Types.PlayerProfileData): boolean
	local achievements = profile.Achievements
	if not achievements then
		return false
	end
	local claimedTiers = achievements.ClaimedTiers
	for _, entry in ipairs(ACHIEVEMENT_BRANCH_FIELDS) do
		local branchCfg = (GameConfig.Achievements :: { [string]: any })[entry.Branch]
		if branchCfg and branchCfg.Tiers then
			local claimed = if claimedTiers then (claimedTiers[entry.Branch] or 0) else 0
			local nextTier = branchCfg.Tiers[claimed + 1]
			local progress = (achievements :: { [string]: any })[entry.Field]
			if nextTier and type(progress) == "number" and progress >= nextTier.Threshold then
				return true
			end
		end
	end
	return false
end

-- ============================================================================
-- 1. TOP CURRENCY READOUT (ZINDEX 100 - unboxed icon + outlined number)
-- ============================================================================
local function formatCoinPillText(amount: number): string
	local rounded = math.max(0, math.floor(amount + 0.5))
	if rounded >= 1000000 then
		return AnimeTheme.FormatCompact(rounded)
	end
	return AnimeTheme.FormatNumber(rounded)
end

local function setTowerCoinTarget(newCoins: number)
	if not coinInitialized then
		coinInitialized = true
		coinDisplayValue = newCoins
		coinTargetValue = newCoins
		coinStartValue = newCoins
		if coinValueLabel then
			coinValueLabel.Text = formatCoinPillText(newCoins)
		end
		return
	end
	if math.abs(newCoins - coinTargetValue) < 0.5 then
		return
	end
	coinStartValue = coinDisplayValue
	coinTargetValue = newCoins
	coinTweenStartClock = os.clock()
end

local function setGemsTarget(newGems: number)
	if not gemsInitialized then
		gemsInitialized = true
		gemsDisplayValue = newGems
		gemsTargetValue = newGems
		gemsStartValue = newGems
		if gemsValueLabel then
			gemsValueLabel.Text = formatCoinPillText(newGems)
		end
		return
	end
	if math.abs(newGems - gemsTargetValue) < 0.5 then
		return
	end
	gemsStartValue = gemsDisplayValue
	gemsTargetValue = newGems
	gemsTweenStartClock = os.clock()
end

local function attachOrbitingBorder(
	card: Frame,
	palette: ColorSequence,
	speed: number,
	thickness: number?,
	phaseDeg: number?
): UIStroke?
	local stroke = card:FindFirstChild("CardStroke")
	if not stroke or not stroke:IsA("UIStroke") then
		return nil
	end
	local oldGrad = stroke:FindFirstChild("StrokeGradient")
	if oldGrad then
		oldGrad:Destroy()
	end
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = thickness or 2.0
	stroke.Transparency = 0
	LivingUIMotion.AttachRotatingGradient(stroke, palette, speed, phaseDeg or 0)
	return stroke
end

local function buildTopCurrencyPills(parent: Instance)
	local container = Instance.new("Frame")
	container.Name = "TopCurrencyContainer"
	container.AnchorPoint = Vector2.new(0.5, 0)
	container.Position = UDim2.new(0.5, 0, 0, 10)
	container.Size = UDim2.fromOffset(244, 34)
	container.BackgroundTransparency = 1
	container.ZIndex = 100
	container.Parent = parent
	topCurrencyContainer = container

	-- Unboxed currency readout (icon + outlined number, no pill chrome). Top TD titles
	-- put plain icon+value on the HUD, and the 9-slice pill behind the number was the
	-- loudest boxed element left at the top of the screen.
	local coinPill = Instance.new("Frame")
	coinPill.Name = "TopTowerCoinPill"
	coinPill.Position = UDim2.fromOffset(0, 0)
	coinPill.Size = UDim2.fromOffset(118, 34)
	coinPill.BackgroundTransparency = .1
	coinPill.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	AnimeTheme.AddCorner(coinPill, AnimeTheme.Tokens.Radius.Chip)
	AnimeTheme.AddGlassStroke(coinPill, AnimeTheme.Colors.TextGold, 1, .48)
	coinPill.BorderSizePixel = 0
	coinPill.ClipsDescendants = false
	coinPill.ZIndex = 100
	coinPill.Parent = container

	AnimeIcons.CreateImage(coinPill, "Coin", {
		Name = "CoinIconAI",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(18, 18),
		DropShadow = true,
		ZIndex = 102,
	})

	local coinValLbl = Instance.new("TextLabel")
	coinValLbl.Name = "CoinValueLabel"
	coinValLbl.Position = UDim2.fromOffset(35, 0)
	coinValLbl.Size = UDim2.new(1, -42, 1, 0)
	coinValLbl.BackgroundTransparency = 1
	coinValLbl.Font = Enum.Font.BuilderSansExtraBold
	coinValLbl.TextSize = 16
	coinValLbl.TextXAlignment = Enum.TextXAlignment.Left
	coinValLbl.TextColor3 = Color3.new(1, 1, 1)
	coinValLbl.Text = "0"
	coinValLbl.TextTruncate = Enum.TextTruncate.AtEnd
	coinValLbl.ZIndex = 103
	coinValLbl.Parent = coinPill
	coinValLbl.TextColor3 = AnimeTheme.Colors.TextGold
	AnimeTheme.ApplyTextConstraint(coinValLbl, 10, 17)
	AnimeTheme.ApplyTextStroke(coinValLbl, 1, Color3.new(0, 0, 0))

	-- 2. Gems readout (same unboxed icon + number treatment)
	local gemsPill = Instance.new("Frame")
	gemsPill.Name = "TopGemsPill"
	gemsPill.Position = UDim2.fromOffset(126, 0)
	gemsPill.Size = UDim2.fromOffset(118, 34)
	gemsPill.BackgroundTransparency = .1
	gemsPill.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	AnimeTheme.AddCorner(gemsPill, AnimeTheme.Tokens.Radius.Chip)
	AnimeTheme.AddGlassStroke(gemsPill, AnimeTheme.Colors.TextCyan, 1, .48)
	gemsPill.BorderSizePixel = 0
	gemsPill.ClipsDescendants = false
	gemsPill.ZIndex = 100
	gemsPill.Parent = container

	AnimeIcons.CreateImage(gemsPill, "Summon_GemCrystal", {
		Name = "GemIconAI",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(18, 18),
		Tint = AnimeTheme.Colors.TextCyan,
		DropShadow = true,
		ZIndex = 102,
	})

	local gemsValLbl = Instance.new("TextLabel")
	gemsValLbl.Name = "GemsValueLabel"
	gemsValLbl.Position = UDim2.fromOffset(35, 0)
	gemsValLbl.Size = UDim2.new(1, -42, 1, 0)
	gemsValLbl.BackgroundTransparency = 1
	gemsValLbl.Font = Enum.Font.BuilderSansExtraBold
	gemsValLbl.TextSize = 16
	gemsValLbl.TextXAlignment = Enum.TextXAlignment.Left
	gemsValLbl.TextColor3 = Color3.new(1, 1, 1)
	gemsValLbl.Text = "0"
	gemsValLbl.TextTruncate = Enum.TextTruncate.AtEnd
	gemsValLbl.ZIndex = 103
	gemsValLbl.Parent = gemsPill
	gemsValLbl.TextColor3 = AnimeTheme.Colors.TextCyan
	AnimeTheme.ApplyTextConstraint(gemsValLbl, 10, 17)
	AnimeTheme.ApplyTextStroke(gemsValLbl, 1, Color3.new(0, 0, 0))

	coinValueLabel = coinValLbl
	gemsValueLabel = gemsValLbl
end

-- ============================================================================
-- 2. LEFT HUD ANCHOR (ANTI-DISAPPEAR: Frame_CollapseBtn + 5 AI BUTTONS ONLY)
-- ============================================================================
local function getLeftCollapseRestColor(): Color3
	return if isLeftHudCollapsed then HUD_SETTINGS_NEON else HUD_INVENTORY_NEON
end

local function SetLeftHudCollapsed(collapsed: boolean)
	isLeftHudCollapsed = collapsed
	if hudSlideTween then
		hudSlideTween:Cancel()
		hudSlideTween = nil
	end

	local container = buttonsSlideContainer
	if container then
		local targetPos = if collapsed then UDim2.fromOffset(-220, 54) else UDim2.fromOffset(0, 54)
		local info = if collapsed
			then TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
			else TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		local tw = TweenService:Create(container, info, { Position = targetPos })
		hudSlideTween = tw
		tw:Play()
	end

	if collapseArrowImg then
		AnimeIcons.SetImageKey(collapseArrowImg, if collapsed then "Icon_ArrowRight" else "Icon_ArrowLeft", false)
	end
	if leftCollapseStroke and not leftCollapseHovered then
		leftCollapseStroke.Color = getLeftCollapseRestColor()
	end
end

local function createNotificationBadge(parent: Instance, name: string, zIndex: number): Frame
	local dot = Instance.new("Frame")
	dot.Name = name
	dot.AnchorPoint = Vector2.new(1, 0)
	dot.Position = UDim2.new(1, 4, 0, -4)
	dot.Size = UDim2.fromOffset(18, 18)
	dot.BackgroundColor3 = AnimeTheme.Colors.ActionRed.Light
	dot.BorderSizePixel = 0
	dot.Visible = false
	dot.ZIndex = zIndex
	dot.Parent = parent
	AnimeTheme.AddCorner(dot, UDim.new(0.5, 0))
	AnimeTheme.AddGradient(dot, AnimeTheme.Colors.ActionRed.Light, AnimeTheme.Colors.ActionRed.Dark, 90)
	AnimeTheme.AddGlassStroke(dot, Palette.Accents.Red.Light, 1.6, 0.1)

	local bang = Instance.new("TextLabel")
	bang.Size = UDim2.fromScale(1, 1)
	bang.BackgroundTransparency = 1
	bang.Font = Enum.Font.BuilderSansExtraBold
	bang.TextSize = 12
	bang.TextColor3 = Color3.new(1, 1, 1)
	bang.Text = "!"
	bang.ZIndex = zIndex + 1
	bang.Parent = dot
	AnimeTheme.ApplyTextStroke(bang, 1.5)

	return dot
end

local function buildLeftHud(parent: Instance)
	local anchor = Instance.new("Frame")
	anchor.Name = "LeftHudAnchor"
	anchor.AnchorPoint = Vector2.new(0, 0.5)
	anchor.Position = UDim2.new(0, 18, 0.48, 0)
	anchor.Size = UDim2.fromOffset(178, 270)
	anchor.BackgroundTransparency = 1
	anchor.ClipsDescendants = false
	anchor.ZIndex = 15
	anchor.Parent = parent
	leftHudAnchor = anchor

	-- CollapseToggleBtn sits DIRECTLY on LeftHudAnchor outside ButtonsSlideContainer
	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name = "CollapseToggleBtn"
	toggleBtn.Position = UDim2.fromOffset(0, 0)
	toggleBtn.Size = UDim2.fromOffset(38, 38)
	toggleBtn.BackgroundTransparency = 1
	toggleBtn.BorderSizePixel = 0
	toggleBtn.AutoButtonColor = false
	toggleBtn.Text = ""
	toggleBtn.ZIndex = 25
	toggleBtn.Parent = anchor

	AnimeIcons.CreateImage(toggleBtn, "Frame_CollapseBtn", {
		Name = "CollapseFrameAI",
		Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Stretch,
		KeepAspectRatio = false,
		Tint = getLeftCollapseRestColor():Lerp(Color3.new(1, 1, 1), 0.55),
		DropShadow = false,
		ShowPlaceholderTag = false,
		ZIndex = 25,
	})
	local colStroke = AnimeTheme.AddGlassStroke(toggleBtn, getLeftCollapseRestColor(), 1.5, 1)
	leftCollapseStroke = colStroke

	collapseArrowImg = AnimeIcons.CreateImage(toggleBtn, "Icon_ArrowLeft", {
		Name = "CollapseArrowAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(19, 19),
		ZIndex = 26,
	})

	AnimeTheme.AttachCardHoverSnap(toggleBtn, colStroke)
	toggleBtn.MouseEnter:Connect(function()
		leftCollapseHovered = true
	end)
	toggleBtn.MouseLeave:Connect(function()
		leftCollapseHovered = false
		colStroke.Transparency = 1
	end)

	AnimeTheme.AttachInteractiveButton(toggleBtn, {
		ScaleTarget = toggleBtn,
		HoverScale = 1.04,
		PressScale = 0.92,
		EnableGlowSweep = true,
		SweepCorner = UDim.new(0, 8),
	})

	toggleBtn.MouseButton1Click:Connect(function()
		playSFX("Button")
		SetLeftHudCollapsed(not isLeftHudCollapsed)
	end)

	-- Static-coordinate slide container (NEVER attach UIListLayout or UIGridLayout here!)
	local slide = Instance.new("Frame")
	slide.Name = "ButtonsSlideContainer"
	slide.Position = UDim2.fromOffset(0, 54)
	slide.Size = UDim2.fromOffset(176, 272)
	slide.BackgroundTransparency = 1
	slide.ClipsDescendants = false
	slide.ZIndex = 15
	slide.Parent = anchor
	AnimeTheme.AddRibbon(anchor, "MENU", UDim2.fromOffset(36, 4), 146, AnimeTheme.Colors.AccentGold, 24)
	local stack = Instance.new("UIListLayout")
	stack.Padding = UDim.new(0,8)
	stack.SortOrder = Enum.SortOrder.LayoutOrder
	stack.Parent = slide
	buttonsSlideContainer = slide

	AnimeTheme.CreateHudSquareButton({
		Parent = slide,
		Name = "HudBtn_PlayHub",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(174, 48),
		LabelText = "Play",
		Hotkey = "G",
		ArtKey = "Achieve_Trial",
		NeonColor = AnimeTheme.Colors.TextGold,
		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("PlayMenu")
		end,
	})

	AnimeTheme.CreateHudStoreBanner({
		Parent = slide,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(174, 48),
		TextSize = 18,
		Hotkey = "F",
		NeonColor = HUD_STORE_NEON,


		EnableSheen = true,
		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Store")
		end,
	})

	local inventoryHandle = AnimeTheme.CreateHudSquareButton({
		Parent = slide,
		Name = "HudBtn_Inventory",
		Position = UDim2.fromOffset(0,0),
		Size = UDim2.fromOffset(174,48),
		LabelText = "Inventory",
		Hotkey = "B",
		ArtKey = AnimeIcons.NavigationKeys.Inventory,
		NeonColor = HUD_INVENTORY_NEON,


		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Inventory", "Units")
		end,
	})
	achievementDot = createNotificationBadge(inventoryHandle.Button, "AchieveRedDot", 24)

	AnimeTheme.CreateHudSquareButton({
		Parent = slide,
		Name = "HudBtn_Teleport",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(174, 48),
		LabelText = "Teleport",
		Hotkey = "T",
		ArtKey = "Teleport",
		NeonColor = AnimeTheme.Colors.AccentViolet,
		OnClick = function()
			playSFX("Button")
			TeleportUI.Toggle(towerModeActive or mineViewingZone ~= nil)
		end,
	})

	AnimeTheme.CreateHudSquareButton({
		Parent = slide,
		Name = "HudBtn_Settings",
		Position = UDim2.fromOffset(0,0),
		Size = UDim2.fromOffset(174,48),
		LabelText = "Settings",
		Hotkey = nil,
		ArtKey = "Settings",
		NeonColor = HUD_SETTINGS_NEON,


		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Settings")
		end,
	})
end

local function getRightCollapseRestColor(): Color3
	return if isRightHudCollapsed then HUD_SETTINGS_NEON else HUD_PROFILE_NEON
end

local function SetRightHudCollapsed(collapsed: boolean)
	isRightHudCollapsed = collapsed
	if rightSlideTween then
		rightSlideTween:Cancel()
		rightSlideTween = nil
	end

	local container = rightSlideContainer
	if container then
		local targetPos = if collapsed then UDim2.new(1, 160, 0, 54) else UDim2.new(1, 0, 0, 54)
		local info = if collapsed
			then TweenInfo.new(0.22, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
			else TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		local tw = TweenService:Create(container, info, { Position = targetPos })
		rightSlideTween = tw
		tw:Play()
	end

	if rightCollapseArrowImg then
		AnimeIcons.SetImageKey(rightCollapseArrowImg, if collapsed then "Icon_ArrowLeft" else "Icon_ArrowRight", false)
	end
	if rightCollapseStroke and not rightCollapseHovered then
		rightCollapseStroke.Color = getRightCollapseRestColor()
	end
end

local function buildRightHud(parent: Instance)
	local anchor = Instance.new("Frame")
	anchor.Name = "RightHudAnchor"
	anchor.AnchorPoint = Vector2.new(1, 0.5)
	anchor.Position = UDim2.new(1, -18, 0.46, 0)
	anchor.Size = UDim2.fromOffset(84, 144)
	anchor.BackgroundTransparency = 1
	anchor.ClipsDescendants = false
	anchor.ZIndex = 15
	anchor.Parent = parent
	rightHudAnchor = anchor

	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name = "RightCollapseToggleBtn"
	toggleBtn.AnchorPoint = Vector2.new(1, 0)
	toggleBtn.Position = UDim2.fromScale(1, 0)
	toggleBtn.Size = UDim2.fromOffset(38, 38)
	toggleBtn.BackgroundTransparency = 1
	toggleBtn.BorderSizePixel = 0
	toggleBtn.AutoButtonColor = false
	toggleBtn.Text = ""
	toggleBtn.ZIndex = 25
	toggleBtn.Parent = anchor

	AnimeIcons.CreateImage(toggleBtn, "Frame_CollapseBtn", {
		Name = "RightCollapseFrameAI",
		Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Stretch,
		KeepAspectRatio = false,
		Tint = getRightCollapseRestColor():Lerp(Color3.new(1, 1, 1), 0.55),
		DropShadow = false,
		ShowPlaceholderTag = false,
		ZIndex = 25,
	})
	local rColStroke = AnimeTheme.AddGlassStroke(toggleBtn, getRightCollapseRestColor(), 1.5, 1)
	rightCollapseStroke = rColStroke

	rightCollapseArrowImg = AnimeIcons.CreateImage(toggleBtn, "Icon_ArrowRight", {
		Name = "CollapseArrowAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(19, 19),
		ZIndex = 26,
	})

	AnimeTheme.AttachCardHoverSnap(toggleBtn, rColStroke)
	toggleBtn.MouseEnter:Connect(function()
		rightCollapseHovered = true
	end)
	toggleBtn.MouseLeave:Connect(function()
		rightCollapseHovered = false
		rColStroke.Transparency = 1
	end)

	AnimeTheme.AttachInteractiveButton(toggleBtn, {
		ScaleTarget = toggleBtn,
		HoverScale = 1.04,
		PressScale = 0.92,
		EnableGlowSweep = true,
		SweepCorner = UDim.new(0, 8),
	})

	toggleBtn.MouseButton1Click:Connect(function()
		playSFX("Button")
		SetRightHudCollapsed(not isRightHudCollapsed)
	end)

	local slide = Instance.new("Frame")
	slide.Name = "RightButtonsSlideContainer"
	slide.AnchorPoint = Vector2.new(1, 0)
	slide.Position = UDim2.new(1, 0, 0, 54)
	slide.Size = UDim2.fromOffset(80, 84)
	slide.BackgroundTransparency = 1
	slide.ClipsDescendants = false
	slide.ZIndex = 15
	slide.Parent = anchor
	rightSlideContainer = slide

	AnimeTheme.CreateHudSquareButton({
		Parent = slide,
		Name = "HudBtn_Profile",
		Position = UDim2.fromOffset(0, 0),
		SizePx = 80,
		LabelText = "Profile",
		Hotkey = "P",
		ArtKey = AnimeIcons.NavigationKeys.Profile,
		NeonColor = HUD_PROFILE_NEON,


		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Profile")
		end,
	})
end

-- ============================================================================
-- 3. MOVEMENT ACTION: BOTTOM-RIGHT SPRINT BUTTON
-- ============================================================================
local function triggerToggleSprint()
	local now = os.clock()
	if (now - lastSprintToggleClock) < SPRINT_DEBOUNCE_SECONDS then
		return
	end
	lastSprintToggleClock = now
	playSFX("Button")
	Remotes.GetEvent(Remotes.EventNames.ToggleSprint):FireServer()
end

local function updateSprintVisual()
	if not localPlayer then
		return
	end
	local isSprinting = localPlayer:GetAttribute("IsSprinting") == true
	if not sprintHandle then
		return
	end
	if isSprinting then
		sprintHandle.SetTint(HUD_SPRINT_ACTIVE_GOLD)
		sprintHandle.Label.Text = "Sprint *"
		sprintHandle.Label.TextColor3 = HUD_SPRINT_ACTIVE_GOLD
	else
		sprintHandle.SetTint(HUD_SPRINT_NEON)
		sprintHandle.Label.Text = "Sprint"
		sprintHandle.Label.TextColor3 = AnimeTheme.Colors.TextPrimary
	end
end

local function buildBottomRightActions(parent: Instance)
	local container = Instance.new("Frame")
	container.Name = "BottomRightActions"
	container.AnchorPoint = Vector2.new(1, 1)
	container.Position = if UserInputService.TouchEnabled then UDim2.new(1, -20, 0.68, 0) else UDim2.new(1, -20, 1, -26)
	container.Size = UDim2.fromOffset(70, 70)
	container.BackgroundTransparency = 1
	container.ClipsDescendants = false
	container.ZIndex = 15
	container.Parent = parent
	bottomRightActions = container

	sprintHandle = AnimeTheme.CreateHudSquareButton({
		Parent = container,
		Name = "SprintButton",
		Position = UDim2.fromOffset(0, 0),
		SizePx = 68,
		LabelText = "Sprint",
		Hotkey = "Q",
		ArtKey = "Sprint",
		NeonColor = HUD_SPRINT_NEON,


		OnClick = triggerToggleSprint,
	})
end

-- ============================================================================
-- 3B. BOTTOM-CENTER EQUIPPED SQUAD HOTBAR DOCK (TOP ANIME HUD STYLE)
-- ============================================================================
local function updateBottomSquadVisibility()
	if not bottomSquadDock then
		return
	end
	local hasModal = UIComponents.GetActiveModal() ~= nil
	-- Yield bottom-center to TowerPlacementTray during Tower Placement prep
	local inPlacementTray = towerModeActive and (towerCurrentPhase == "Placement")
	bottomSquadDock.Visible = (not hasModal) and (not inPlacementTray)
end

local function makeHotbarLabel(
	parent: Instance,
	text: string,
	pos: UDim2,
	size: UDim2,
	font: Enum.Font,
	maxSz: number,
	minSz: number,
	col: Color3,
	align: Enum.TextXAlignment,
	zIdx: number
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Position = pos
	lbl.Size = size
	lbl.BackgroundTransparency = 1
	lbl.Font = font
	lbl.Text = text
	lbl.TextSize = maxSz
	lbl.TextColor3 = col
	lbl.TextXAlignment = align
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = zIdx
	lbl.Parent = parent
	AnimeTheme.ApplyTextConstraint(lbl, minSz, maxSz)
	AnimeTheme.ApplyTextStroke(lbl, 1.7, Color3.new(0, 0, 0))
	return lbl
end

local function buildBottomSquadDock(parent: Instance)
	local slotW = 72
	local slotH = 76
	local gap = 8
	local totalSlots = (GameConfig.ServerLimits.DefaultSquadSlots or 4) + (GameConfig.ServerLimits.GamepassExtraSquadSlots or 1)
	local totalW = totalSlots * slotW + (totalSlots - 1) * gap

	local dock = Instance.new("Frame")
	dock.Name = "BottomSquadDock"
	dock.AnchorPoint = Vector2.new(0.5, 1)
	dock.Position = UDim2.new(0.5, 0, 1, -14)
	dock.Size = UDim2.fromOffset(totalW + 16, slotH + 16)
	dock.BackgroundTransparency = .12
	dock.BackgroundColor3 = AnimeTheme.Colors.ShellBgBottom
	dock.BorderSizePixel = 0
	AnimeTheme.AddCorner(dock, AnimeTheme.Tokens.Radius.Card)
	AnimeTheme.AddGlassStroke(dock, AnimeTheme.Colors.TextGold, 1, .39)
	dock.ClipsDescendants = false
	dock.ZIndex = 16
	dock.Parent = parent
	bottomSquadDock = dock

	local cardsRow = Instance.new("Frame")
	cardsRow.Name = "CardsRow"
	cardsRow.Position = UDim2.fromOffset(8, 8)
	cardsRow.Size = UDim2.fromOffset(totalW, slotH)
	cardsRow.BackgroundTransparency = 1
	cardsRow.ClipsDescendants = false
	cardsRow.ZIndex = 16
	cardsRow.Parent = dock
	bottomSquadCardsRow = cardsRow

	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rowLayout.Padding = UDim.new(0, gap)
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Parent = cardsRow
end

local function refreshBottomSquadDock(profile: Types.PlayerProfileData)
	local container = bottomSquadCardsRow
	if not container then
		return
	end

	local ownedGP: { [string]: boolean } = profile.OwnedGamepasses or {}
	local maxSlots = GameConfig.ServerLimits.DefaultSquadSlots or 4
	if ownedGP.GP_ExtraSquadSlots == true then
		maxSlots += (GameConfig.ServerLimits.GamepassExtraSquadSlots or 1)
	end

	local equippedUnits: { Types.UnitInstance } = {}
	local sigParts: { string } = { tostring(maxSlots) }
	for _, guid in ipairs(profile.ActiveSquad or {}) do
		local u = if profile.Units then profile.Units[guid] else nil
		if u then
			table.insert(equippedUnits, u)
			table.insert(sigParts, string.format("%s:%s:%s", u.UnitId, tostring(u.Potential), tostring(u.IsEvolved == true)))
		end
	end

	local sig = table.concat(sigParts, "|")
	if lastBottomSquadSig == sig then
		return
	end
	lastBottomSquadSig = sig

	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end

	local totalDisplay = (GameConfig.ServerLimits.DefaultSquadSlots or 4) + (GameConfig.ServerLimits.GamepassExtraSquadSlots or 1)
	for slotIdx = 1, totalDisplay do
		local u = equippedUnits[slotIdx]
		if u then
			local def = GameConfig.Units[u.UnitId]
			local rarity = if def then def.Rarity else "Common"
			local rSpec = AnimeTheme.Colors.Rarity[rarity] or AnimeTheme.Colors.Rarity.Common
			local potColor = AnimeTheme.Colors.Potential[u.Potential] or AnimeTheme.Colors.TextGold
			local unitName = if def then def.Name else u.UnitId

			local card = Instance.new("Frame")
			card.Name = "HotbarSlot_" .. tostring(slotIdx)
			card.LayoutOrder = slotIdx
			card.Size = UDim2.fromOffset(72, 76)
			card.BackgroundColor3 = AnimeTheme.Colors.InkDeep
			card.BackgroundTransparency = 0.08
			card.BorderSizePixel = 0
			card.ClipsDescendants = true
			card.ZIndex = 17
			card.Parent = container
			AnimeTheme.AddCorner(card, UDim.new(0, 10))

			local wash = Instance.new("Frame")
			wash.Size = UDim2.fromScale(1, 1)
			wash.BackgroundColor3 = rSpec.Main
			wash.BackgroundTransparency = 0.80
			wash.BorderSizePixel = 0
			wash.ZIndex = 17
			wash.Parent = card

			local cardStroke = Instance.new("UIStroke")
			cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			cardStroke.LineJoinMode = Enum.LineJoinMode.Round
			cardStroke.Thickness = 1.8
			cardStroke.Color = if rarity == "Secret" then Palette.Accents.Red.Base else Color3.new(1, 1, 1)
			cardStroke.Transparency = 0.05
			cardStroke.Parent = card

			if rarity == "Mythical" then
				local rbGrad = Instance.new("UIGradient")
				rbGrad.Rotation = 45
				rbGrad.Parent = cardStroke
				LivingUIMotion.AttachMythicRainbow(rbGrad, 54, (slotIdx - 1) * 55)
			elseif rarity ~= "Secret" then
				local stGrad = Instance.new("UIGradient")
				stGrad.Rotation = 90
				stGrad.Color = ColorSequence.new(
					rSpec.Main:Lerp(Color3.new(1, 1, 1), 0.22),
					rSpec.Main:Lerp(AnimeTheme.Colors.InkDeep, 0.50)
				)
				stGrad.Parent = cardStroke
			end

			local portWrap = Instance.new("Frame")
			portWrap.Size = UDim2.fromScale(1, 1)
			portWrap.BackgroundTransparency = 1
			portWrap.ClipsDescendants = true
			portWrap.ZIndex = 18
			portWrap.Parent = card
			pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, portWrap, u.UnitId, u.IsEvolved == true)

			local scrim = Instance.new("Frame")
			scrim.AnchorPoint = Vector2.new(0, 1)
			scrim.Position = UDim2.fromScale(0, 1)
			scrim.Size = UDim2.new(1, 0, 0, 24)
			scrim.BackgroundColor3 = Palette.Surfaces.Void
			scrim.BackgroundTransparency = 0.22
			scrim.BorderSizePixel = 0
			scrim.ZIndex = 20
			scrim.Parent = card

			local rBar = Instance.new("Frame")
			rBar.AnchorPoint = Vector2.new(0, 1)
			rBar.Position = UDim2.fromScale(0, 1)
			rBar.Size = UDim2.new(1, 0, 0, 2)
			rBar.BackgroundColor3 = rSpec.Main
			rBar.BorderSizePixel = 0
			rBar.ZIndex = 22
			rBar.Parent = card

			local idxPill = Instance.new("Frame")
			idxPill.Position = UDim2.fromOffset(4, 4)
			idxPill.Size = UDim2.fromOffset(16, 15)
			idxPill.BackgroundColor3 = AnimeTheme.Colors.Ink
			idxPill.BackgroundTransparency = 0.16
			idxPill.BorderSizePixel = 0
			idxPill.ZIndex = 21
			idxPill.Parent = card
			AnimeTheme.AddCorner(idxPill, UDim.new(0, 4))
			AnimeTheme.AddGlassStroke(idxPill, AnimeTheme.Colors.TextFaint, 1.0, 0.35)
			makeHotbarLabel(
				idxPill,
				tostring(slotIdx),
				UDim2.fromScale(0, 0),
				UDim2.fromScale(1, 1),
				Enum.Font.BuilderSansExtraBold,
				10,
				8,
				AnimeTheme.Colors.TextPrimary,
				Enum.TextXAlignment.Center,
				22
			)

			local potPill = Instance.new("Frame")
			potPill.AnchorPoint = Vector2.new(1, 0)
			potPill.Position = UDim2.new(1, -4, 0, 4)
			potPill.Size = UDim2.fromOffset(20, 15)
			potPill.BackgroundColor3 = AnimeTheme.Colors.Ink
			potPill.BackgroundTransparency = 0.16
			potPill.BorderSizePixel = 0
			potPill.ZIndex = 21
			potPill.Parent = card
			AnimeTheme.AddCorner(potPill, UDim.new(0, 4))
			AnimeTheme.AddGlassStroke(potPill, potColor, 1.0, 0.30)
			makeHotbarLabel(
				potPill,
				tostring(u.Potential),
				UDim2.fromScale(0, 0),
				UDim2.fromScale(1, 1),
				Enum.Font.BuilderSansExtraBold,
				10,
				8,
				potColor,
				Enum.TextXAlignment.Center,
				22
			)

			makeHotbarLabel(
				card,
				unitName,
				UDim2.new(0, 4, 1, -21),
				UDim2.new(1, -8, 0, 16),
				Enum.Font.BuilderSansExtraBold,
				10,
				8,
				AnimeTheme.Colors.TextPrimary,
				Enum.TextXAlignment.Center,
				22
			)

			local hitBtn = Instance.new("TextButton")
			hitBtn.Name = "HotbarHit"
			hitBtn.Size = UDim2.fromScale(1, 1)
			hitBtn.BackgroundTransparency = 1
			hitBtn.Text = ""
			hitBtn.AutoButtonColor = false
			hitBtn.ZIndex = 24
			hitBtn.Parent = card
			AnimeTheme.AttachCardHoverSnap(card, cardStroke)

			hitBtn.Activated:Connect(function()
				playSFX("Button")
				UIComponents.OpenModal("Inventory", "Units")
			end)
		elseif slotIdx <= maxSlots then
			local emptyCard = Instance.new("Frame")
			emptyCard.Name = "HotbarEmpty_" .. tostring(slotIdx)
			emptyCard.LayoutOrder = slotIdx
			emptyCard.Size = UDim2.fromOffset(72, 76)
			emptyCard.BackgroundColor3 = AnimeTheme.Colors.InkDeep
			emptyCard.BackgroundTransparency = 0.26
			emptyCard.BorderSizePixel = 0
			emptyCard.ZIndex = 17
			emptyCard.Parent = container
			AnimeTheme.AddCorner(emptyCard, UDim.new(0, 10))

			local esStroke = Instance.new("UIStroke")
			esStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			esStroke.Color = AnimeTheme.Colors.SlateMuted
			esStroke.Thickness = 1.2
			esStroke.Transparency = 0.35
			esStroke.Parent = emptyCard

			makeHotbarLabel(
				emptyCard,
				tostring(slotIdx),
				UDim2.fromOffset(5, 3),
				UDim2.fromOffset(14, 14),
				Enum.Font.BuilderSansBold,
				10,
				8,
				AnimeTheme.Colors.TextDim,
				Enum.TextXAlignment.Left,
				20
			)
			makeHotbarLabel(
				emptyCard,
				"+",
				UDim2.fromScale(0, 0.32),
				UDim2.new(1, 0, 0, 22),
				Enum.Font.BuilderSansBold,
				20,
				16,
				AnimeTheme.Colors.TextDim,
				Enum.TextXAlignment.Center,
				20
			)
			-- No "EMPTY" caption: the centered "+" already reads as an open slot,
			-- and the duplicate word was the loudest text in the dock.

			local hitBtn = Instance.new("TextButton")
			hitBtn.Name = "EmptyHit"
			hitBtn.Size = UDim2.fromScale(1, 1)
			hitBtn.BackgroundTransparency = 1
			hitBtn.Text = ""
			hitBtn.AutoButtonColor = false
			hitBtn.ZIndex = 24
			hitBtn.Parent = emptyCard
			AnimeTheme.AttachCardHoverSnap(emptyCard, esStroke)

			hitBtn.Activated:Connect(function()
				playSFX("Button")
				UIComponents.OpenModal("Inventory", "Units")
			end)
		else
			local lockCard = Instance.new("Frame")
			lockCard.Name = "HotbarLocked_" .. tostring(slotIdx)
			lockCard.LayoutOrder = slotIdx
			lockCard.Size = UDim2.fromOffset(72, 76)
			lockCard.BackgroundColor3 = Palette.Surfaces.InsetDeep
			lockCard.BackgroundTransparency = 0.34
			lockCard.BorderSizePixel = 0
			lockCard.ZIndex = 17
			lockCard.Parent = container
			AnimeTheme.AddCorner(lockCard, UDim.new(0, 10))

			local lsStroke = Instance.new("UIStroke")
			lsStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			lsStroke.Color = AnimeTheme.Colors.SlateMuted
			lsStroke.Thickness = 1.2
			lsStroke.Transparency = 0.45
			lsStroke.Parent = lockCard

			AnimeIcons.CreateImage(lockCard, "Profile_Lock", {
				Name = "SlotLockIcon",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.40),
				Size = UDim2.fromOffset(26, 26),
				ImageTransparency = 0.12,
				DropShadow = true,
				ZIndex = 20,
			})
			makeHotbarLabel(
				lockCard,
				"VIP +1",
				UDim2.new(0, 4, 1, -19),
				UDim2.new(1, -8, 0, 14),
				Enum.Font.BuilderSansExtraBold,
				9,
				8,
				AnimeTheme.Colors.TextGold,
				Enum.TextXAlignment.Center,
				20
			)

			local hitBtn = Instance.new("TextButton")
			hitBtn.Name = "LockedHit"
			hitBtn.Size = UDim2.fromScale(1, 1)
			hitBtn.BackgroundTransparency = 1
			hitBtn.Text = ""
			hitBtn.AutoButtonColor = false
			hitBtn.ZIndex = 24
			hitBtn.Parent = lockCard
			AnimeTheme.AttachCardHoverSnap(lockCard, lsStroke)

			hitBtn.Activated:Connect(function()
				playSFX("Button")
				UIComponents.OpenModal("Store")
			end)
		end
	end
end

-- ============================================================================
-- 4. ACTIVE TOWER TOP BAR, 3D MINE VIEW BAR & GLOBAL SUMMON ANNOUNCEMENT
-- ============================================================================
local function formatTowerBuffSummary(buffs: any): string
	if type(buffs) ~= "table" then
		return "WASD Pan | Q/E or Right-Drag Orbit | Scroll Zoom"
	end
	local tags: { string } = {}
	if (tonumber(buffs.DamagePct) or 0) > 0 then
		table.insert(tags, string.format("+%d%% DMG", math.floor((buffs.DamagePct or 0) * 100 + 0.5)))
	end
	if (tonumber(buffs.SpeedPct) or 0) > 0 then
		table.insert(tags, string.format("+%d%% SPD", math.floor((buffs.SpeedPct or 0) * 100 + 0.5)))
	end
	if (tonumber(buffs.MaxHPPct) or 0) > 0 then
		table.insert(tags, string.format("+%d%% HP", math.floor((buffs.MaxHPPct or 0) * 100 + 0.5)))
	end
	if (tonumber(buffs.CritRateBonus) or 0) > 0 then
		table.insert(tags, string.format("+%d%% CRIT", math.floor((buffs.CritRateBonus or 0) * 100 + 0.5)))
	end
	if (tonumber(buffs.TempSoulLevels) or 0) > 0 then
		table.insert(tags, string.format("+%d SoulLv", buffs.TempSoulLevels))
	end
	if buffs.PhantomAllyUnitId and (tonumber(buffs.PhantomAllyRemainingFloors) or 0) > 0 then
		table.insert(tags, "+1 Phantom Ally")
	end
	if #tags == 0 then
		return "WASD Pan | Q/E or Right-Drag Orbit | Scroll Zoom"
	end
	return table.concat(tags, " | ")
end

local function refreshTowerViewButtonLabel()
	if not towerViewBtn then
		return
	end
	local tCtrl = if controllersRef then controllersRef.TowerTacticalController else nil
	local isDirect = if tCtrl and tCtrl.IsDirectView then tCtrl.IsDirectView() else false
	towerViewBtn.SetText(if isDirect then "CAM: CLOSE [C]" else "CAM: ISO [C]")
end

local function buildTowerBar(parent: Instance)
	local bar = AnimeTheme.CreateInnerCard(
		parent,
		UDim2.fromOffset(720, 56),
		UDim2.new(0.5, 0, 0, 54),
		AnimeTheme.Colors.Settings.Neon,
		20,
		Vector2.new(0.5, 0)
	)
	bar.Name = "ActiveTowerBar"
	bar.Visible = false
	towerBarStroke = attachOrbitingBorder(
		bar,
		LivingUIMotion.Palettes.FrostCyan,
		LivingUIMotion.PaletteSpeeds.FrostCyan,
		2.0,
		0
	)

	local floorLbl = Instance.new("TextLabel")
	floorLbl.Position = UDim2.fromOffset(14, 5)
	floorLbl.Size = UDim2.new(1, -370, 0, 22)
	floorLbl.BackgroundTransparency = 1
	floorLbl.Font = Enum.Font.BuilderSansExtraBold
	floorLbl.TextSize = 15
	floorLbl.TextXAlignment = Enum.TextXAlignment.Left
	floorLbl.TextColor3 = AnimeTheme.Colors.TextCyan
	floorLbl.Text = "FLOOR 1 / 60"
	floorLbl.TextTruncate = Enum.TextTruncate.AtEnd
	floorLbl.ZIndex = 22
	floorLbl.Parent = bar
	AnimeTheme.ApplyTextConstraint(floorLbl, 10, 15)
	AnimeTheme.ApplyTextStroke(floorLbl, 2.0, Color3.new(0, 0, 0))

	local detailLbl = Instance.new("TextLabel")
	detailLbl.Position = UDim2.fromOffset(14, 29)
	detailLbl.Size = UDim2.new(1, -370, 0, 18)
	detailLbl.BackgroundTransparency = 1
	detailLbl.Font = Enum.Font.BuilderSansMedium
	detailLbl.TextSize = 11
	detailLbl.TextXAlignment = Enum.TextXAlignment.Left
	detailLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	detailLbl.Text = "Tactical Formation"
	detailLbl.TextTruncate = Enum.TextTruncate.AtEnd
	detailLbl.ZIndex = 22
	detailLbl.Parent = bar
	AnimeTheme.ApplyTextConstraint(detailLbl, 8, 11)

	local timerBox = AnimeTheme.CreateInnerCard(
		bar,
		UDim2.fromOffset(66, 32),
		UDim2.new(1, -286, 0.5, 0),
		AnimeTheme.Colors.Achievements.Neon,
		22,
		Vector2.new(1, 0.5)
	)
	attachOrbitingBorder(
		timerBox,
		LivingUIMotion.Palettes.AnniversaryGold,
		LivingUIMotion.PaletteSpeeds.AnniversaryGold,
		1.6,
		90
	)
	local timerLbl = Instance.new("TextLabel")
	timerLbl.Size = UDim2.fromScale(1, 1)
	timerLbl.BackgroundTransparency = 1
	timerLbl.Font = Enum.Font.BuilderSansExtraBold
	timerLbl.TextSize = 14
	timerLbl.TextColor3 = AnimeTheme.Colors.TextGold
	timerLbl.Text = "PREP"
	timerLbl.ZIndex = 23
	timerLbl.Parent = timerBox
	AnimeTheme.ApplyTextConstraint(timerLbl, 10, 14)
	AnimeTheme.ApplyTextStroke(timerLbl, 2.0, Color3.new(0, 0, 0))

	local viewBtn = AnimeTheme.CreateJuicyButtonHandle({
		Parent = bar,
		Name = "TowerViewModeBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -178, 0.5, 0),
		Size = UDim2.fromOffset(102, 34),
		Text = "CAM: ISO [C]",
		TextSize = 11,
		LightColor = AnimeTheme.Colors.ActionCyan.Light,
		DarkColor = AnimeTheme.Colors.ActionCyan.Dark,
		ZIndex = 22,
		OnClick = function()
			playSFX("Button")
			local tCtrl = if controllersRef then controllersRef.TowerTacticalController else nil
			if tCtrl and tCtrl.SetDirectView and tCtrl.IsDirectView then
				tCtrl.SetDirectView(not tCtrl.IsDirectView())
				refreshTowerViewButtonLabel()
			end
		end,
	})

	local startBtn = AnimeTheme.CreateJuicyButtonHandle({
		Parent = bar,
		Name = "TowerStartBattleBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -92, 0.5, 0),
		Size = UDim2.fromOffset(82, 34),
		Text = "FIGHT",
		TextSize = 13,
		LightColor = AnimeTheme.Colors.ActionGreen.Light,
		DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
		SparkOnClick = true,
		ZIndex = 22,
		OnClick = function()
			if towerActionBusy then
				return
			end
			towerActionBusy = true
			playSFX("Button")
			local tCtrl = if controllersRef then controllersRef.TowerTacticalController else nil
			task.spawn(function()
				if tCtrl and tCtrl.InvokeAction then
					tCtrl.InvokeAction({ Action = "StartFloorBattle" })
				else
					local fn = Remotes.GetFunction(Remotes.FunctionNames.TowerAction)
					pcall(function()
						return fn:InvokeServer({ Action = "StartFloorBattle" })
					end)
				end
				towerActionBusy = false
			end)
		end,
	})

	AnimeTheme.CreateJuicyButton({
		Parent = bar,
		Name = "RetreatTowerBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(78, 34),
		Text = "EXIT",
		TextSize = 12,
		LightColor = AnimeTheme.Colors.ActionRed.Light,
		DarkColor = AnimeTheme.Colors.ActionRed.Dark,
		ZIndex = 22,
		OnClick = function()
			if towerActionBusy then
				return
			end
			towerActionBusy = true
			playSFX("Button")
			UIComponents.TriggerTeleportTransition(function()
				task.spawn(function()
					local fn = Remotes.GetFunction(Remotes.FunctionNames.TowerAction)
					local ok, res = pcall(function()
						return fn:InvokeServer({ Action = "ExitTower" })
					end)
					towerActionBusy = false
					if ok and type(res) == "table" and not res.Success and type(res.Message) == "string" then
						UIComponents.ShowToast(res.Message, "Warning")
					end
				end)
			end)
		end,
	})

	towerBar = bar
	towerFloorLabel = floorLbl
	towerDetailLabel = detailLbl
	towerTimerLabel = timerLbl
	towerStartBtn = startBtn
	towerViewBtn = viewBtn
end

local function buildMineViewBar(parent: Instance)
	local bar = AnimeTheme.CreateInnerCard(
		parent,
		UDim2.fromOffset(470, 50),
		UDim2.new(0.5, 0, 0, 56),
		AnimeTheme.Colors.Achievements.Neon,
		20,
		Vector2.new(0.5, 0)
	)
	bar.Name = "ActiveMineViewBar"
	bar.Visible = false
	attachOrbitingBorder(
		bar,
		LivingUIMotion.Palettes.AnniversaryGold,
		LivingUIMotion.PaletteSpeeds.AnniversaryGold,
		2.0,
		0
	)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Position = UDim2.fromOffset(14, 0)
	titleLbl.Size = UDim2.new(1, -220, 1, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.BuilderSansExtraBold
	titleLbl.TextSize = 15
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = AnimeTheme.Colors.TextGold
	titleLbl.Text = "3D MINE ZONE"
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = 22
	titleLbl.Parent = bar
	AnimeTheme.ApplyTextConstraint(titleLbl, 10, 15)
	AnimeTheme.ApplyTextStroke(titleLbl, 2.0, Color3.new(0, 0, 0))

	AnimeTheme.CreateJuicyButton({
		Parent = bar,
		Name = "LeaveMineViewBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(96, 32),
		Text = "LOBBY",
		TextSize = 12,
		LightColor = AnimeTheme.Colors.ActionGold.Light,
		DarkColor = AnimeTheme.Colors.ActionGold.Dark,
		ZIndex = 22,
		OnClick = function()
			if mineActionBusy then
				return
			end
			mineActionBusy = true
			playSFX("Button")
			UIComponents.TriggerTeleportTransition(function()
				task.spawn(function()
					local fn = Remotes.GetFunction(Remotes.FunctionNames.MineAction)
					pcall(function()
						return fn:InvokeServer({ Action = "LeaveMineView" })
					end)
					mineActionBusy = false
				end)
			end)
		end,
	})

	mineViewBar = bar
	mineViewTitleLabel = titleLbl
end

local function applyTowerStateToHUD(state: any)
	if type(state) ~= "table" or state.InTower ~= true then
		towerModeActive = false
		towerCurrentPhase = nil
		if towerBar then
			towerBar.Visible = false
		end
		updateBottomSquadVisibility()
		return
	end

	towerModeActive = true
	towerCurrentPhase = tostring(state.Phase or "Placement")
	updateBottomSquadVisibility()
	local invOpen = (UIComponents.GetActiveModal() == "Inventory")
	if mineViewBar then
		mineViewBar.Visible = false
	end
	if towerBar then
		towerBar.Visible = not invOpen
	end

	local floorNum = tonumber(state.Floor) or 1
	local maxFloor = tonumber(state.MaxFloor) or GameConfig.Tower.MaxFloor
	local roomType = tostring(state.RoomType or "Monster")
	local phase = tostring(state.Phase or "Placement")
	local modKind = state.BattleModifierKind

	local roomTag = string.upper(roomType)
	if roomType == "TreasureChallenge" then
		roomTag = "TREASURE CHALLENGE"
	elseif roomType == "Boss" then
		roomTag = "BOSS FLOOR"
	end
	if type(modKind) == "string" and modKind ~= "Normal" and modKind ~= roomType then
		roomTag = roomTag .. " [" .. string.upper(modKind) .. "]"
	end

	local roomColor = AnimeTheme.Colors.TextCyan
	local borderPalette = LivingUIMotion.Palettes.FrostCyan
	local borderSpeed = LivingUIMotion.PaletteSpeeds.FrostCyan
	if roomType == "Boss" then
		roomColor = AnimeTheme.Colors.Raid.Light
		borderPalette = LivingUIMotion.Palettes.UnitsFireGold
		borderSpeed = LivingUIMotion.PaletteSpeeds.UnitsFireGold
	elseif roomType == "TreasureChallenge" then
		roomColor = AnimeTheme.Colors.TextGold
		borderPalette = LivingUIMotion.Palettes.AnniversaryGold
		borderSpeed = LivingUIMotion.PaletteSpeeds.AnniversaryGold
	elseif roomType == "Event" then
		roomColor = Palette.Accents.Purple.Light
		borderPalette = LivingUIMotion.Palettes.VioletOrbit
		borderSpeed = LivingUIMotion.PaletteSpeeds.VioletOrbit
	end

	if towerBarStroke then
		LivingUIMotion.SetRotatingGradientPalette(towerBarStroke, borderPalette, borderSpeed)
	end
	if towerFloorLabel then
		local chPrefix = if type(state.ChapterName) == "string" and state.ChapterName ~= ""
			then ("CH." .. tostring(state.ChapterIndex or 1) .. "  |  ")
			else ""
		towerFloorLabel.Text = string.format("%sFLOOR %d/%d  |  %s", chPrefix, floorNum, maxFloor, roomTag)
		towerFloorLabel.TextColor3 = roomColor
	end
	if towerDetailLabel then
		if phase == "Combat" then
			towerDetailLabel.Text = formatTowerBuffSummary(state.RunBuffs)
		else
			local placed = 0
			if type(state.Placements) == "table" then
				for _ in pairs(state.Placements) do
					placed += 1
				end
			end
			local maxPlace = tonumber(state.MaxPlaceable) or 4
			towerDetailLabel.Text = string.format("Deployed: %d/%d Units  |  %s", placed, maxPlace, formatTowerBuffSummary(state.RunBuffs))
		end
	end

	if phase == "Combat" and type(state.BattleTimeRemaining) == "number" then
		towerTimeLeft = math.max(0, state.BattleTimeRemaining)
		towerLastSyncClock = os.clock()
		if towerTimerLabel then
			towerTimerLabel.Text = formatMMSS(towerTimeLeft)
		end
	elseif towerTimerLabel then
		local phaseTag = if phase == "Placement" then "PREP"
			elseif phase == "EventChoice" then "EVENT"
			elseif phase == "Chest" then "CHEST"
			elseif phase == "Completed" then "CLEAR"
			else string.upper(string.sub(phase, 1, 6))
		towerTimerLabel.Text = phaseTag
	end

	if towerStartBtn then
		towerStartBtn.Button.Visible = (phase == "Placement")
	end
	refreshTowerViewButtonLabel()
end

local function onMineStateSyncForHUD(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local vz = payload.ViewingZone
	if type(vz) == "number" and not towerModeActive then
		mineViewingZone = vz
		local zCfg = GameConfig.Mining.Zones[vz]
		if mineViewTitleLabel then
			mineViewTitleLabel.Text = if zCfg then ("3D MINE  |  " .. zCfg.Name) else ("3D MINE ZONE " .. tostring(vz))
		end
		if mineViewBar then
			mineViewBar.Visible = (UIComponents.GetActiveModal() ~= "Inventory")
		end
	else
		mineViewingZone = nil
		if mineViewBar then
			mineViewBar.Visible = false
		end
	end
end

local function showNextSummonAnnouncement()
	if announceRunning or #announceQueue == 0 then
		return
	end
	local parent = UIComponents.GetHUDLayer()
	announceRunning = true
	local item = table.remove(announceQueue, 1) :: SummonAnnouncePayload

	local raritySpec = AnimeTheme.Colors.Rarity[item.Rarity] or AnimeTheme.Colors.Rarity.Mythical
	local isMythical = (item.Rarity == "Mythical")
	local isSecret = (item.Rarity == "Secret")
	local yOffset = if towerModeActive or (mineViewingZone ~= nil) then 116 else 58

	local banner = AnimeTheme.CreateInnerCard(
		parent,
		UDim2.fromOffset(520, 46),
		UDim2.new(1.5, 0, 0, yOffset),
		raritySpec.Main,
		24,
		Vector2.new(0.5, 0)
	)
	banner.Name = "GlobalSummonBanner"

	if isMythical then
		local bStroke = banner:FindFirstChild("CardStroke")
		if bStroke and bStroke:IsA("UIStroke") then
			local oldGrad = bStroke:FindFirstChild("StrokeGradient")
			if oldGrad then
				oldGrad:Destroy()
			end
			bStroke.Color = Color3.new(1, 1, 1)
			bStroke.Thickness = 2.2
			bStroke.Transparency = 0
			local rainbowGrad = Instance.new("UIGradient")
			rainbowGrad.Name = "MythicRainbowGrad"
			rainbowGrad.Rotation = 45
			rainbowGrad.Parent = bStroke
			LivingUIMotion.AttachMythicRainbow(rainbowGrad, 54, 0)
		end
	else
		local bannerPalette = if isSecret
			then LivingUIMotion.Palettes.UnitsFireGold
			else LivingUIMotion.Palettes.AnniversaryGold
		attachOrbitingBorder(banner, bannerPalette, 54, 2.2, 0)
	end

	local pSlot = AnimeTheme.CreateSlotCard(
		banner,
		UDim2.fromOffset(36, 36),
		UDim2.new(0, 6, 0.5, -18),
		raritySpec.Main,
		25,
		raritySpec.Bg,
		{ IsRainbow = isMythical, PhaseDeg = 115 }
	)
	PortraitAndIconRenderer.AttachUnitBustPortrait(pSlot.Inner, item.UnitId, false)

	local safePlayer = escapeRichText(item.PlayerName)
	local safeUnit = escapeRichText(item.UnitName)
	local safeRarity = escapeRichText(string.upper(item.Rarity))
	local safePot = escapeRichText(item.Potential)

	local textLbl = Instance.new("TextLabel")
	textLbl.Position = UDim2.fromOffset(48, 0)
	textLbl.Size = UDim2.new(1, -60, 1, 0)
	textLbl.BackgroundTransparency = 1
	textLbl.RichText = true
	textLbl.Font = Enum.Font.BuilderSansExtraBold
	textLbl.Text = string.format(
		"%s summoned <font color=\"#FDE047\">%s</font> %s [<font color=\"#38BDF8\">%s</font>]!",
		safePlayer,
		safeRarity,
		safeUnit,
		safePot
	)
	textLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	textLbl.TextSize = 15
	textLbl.TextTruncate = Enum.TextTruncate.AtEnd
	textLbl.ZIndex = 26
	textLbl.Parent = banner
	AnimeTheme.ApplyTextConstraint(textLbl, 10, 15)
	AnimeTheme.ApplyTextStroke(textLbl, 2.0, Color3.new(0, 0, 0))

	LivingUIMotion.AttachSpecularSheen(banner, 1.8, 0.30)
	local slideIn = TweenService:Create(
		banner,
		TweenInfo.new(0.40, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, yOffset) }
	)
	slideIn:Play()

	task.delay(3.6, function()
		if banner.Parent then
			local slideOut = TweenService:Create(
				banner,
				TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = UDim2.new(-0.5, 0, 0, yOffset) }
			)
			slideOut:Play()
			slideOut.Completed:Connect(function()
				if banner.Parent then
					banner:Destroy()
				end
				announceRunning = false
				showNextSummonAnnouncement()
			end)
		else
			announceRunning = false
			showNextSummonAnnouncement()
		end
	end)
end

local function onGlobalSummonAnnounce(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local unitId = tostring(payload.UnitId or "")
	local unitDef = GameConfig.Units[unitId]
	local unitName = if type(payload.UnitName) == "string" and #payload.UnitName > 0
		then payload.UnitName
		elseif unitDef then unitDef.Name
		else unitId

	table.insert(announceQueue, {
		PlayerName = tostring(payload.PlayerName or "Player"),
		UnitId = unitId,
		UnitName = unitName,
		Rarity = tostring(payload.Rarity or (if unitDef then unitDef.Rarity else "Mythical")),
		Potential = tostring(payload.Potential or "S"),
	})
	if #announceQueue > 6 then
		table.remove(announceQueue, 1)
	end
	showNextSummonAnnouncement()
end

local function applyProfile(profile: Types.PlayerProfileData)
	local coins = if profile.Currencies and type(profile.Currencies.TowerCoin) == "number" then profile.Currencies.TowerCoin else 0
	local gems = if profile.Currencies and type(profile.Currencies.Gems) == "number" then profile.Currencies.Gems else 0
	setTowerCoinTarget(coins)
	setGemsTarget(gems)

	if achievementDot then
		local claimable = hasClaimableAchievement(profile)
		achievementDot.Visible = claimable
		AnimeTheme.AttachBreathingCTA(achievementDot, claimable)
	end
	refreshBottomSquadDock(profile)
end

-- ============================================================================
-- 5. LIFECYCLE & PC HOTKEYS (F, U, I, J, B, P, Q, Esc)
-- ============================================================================
function HUDAndSidebarUI.Init(controllers: any)
	if initialized then
		return
	end
	initialized = true
	controllersRef = controllers

	UIComponents.GetRootGui()
	local hudLayer = UIComponents.GetHUDLayer()
	if UserInputService.TouchEnabled then
		local function positionGuide(item: Instance)
			if item.Name == "TutorialGuideRibbon" and item:IsA("Frame") then
				item.AnchorPoint = Vector2.new(0.5, 1)
				item.Position = UDim2.new(0.5, 0, 1, -115)
				item.Size = UDim2.fromOffset(380, 34)
			end
		end
		for _, child in hudLayer:GetChildren() do
			positionGuide(child)
		end
		local layout = hudLayer.ChildAdded:Connect(positionGuide)
		hudLayer.Destroying:Once(function() layout:Disconnect() end)
	end
	local currencyLayer = UIComponents.GetCurrencyLayer()

	buildTopCurrencyPills(currencyLayer)
	buildLeftHud(hudLayer)
	buildRightHud(hudLayer)
	buildBottomRightActions(hudLayer)
	buildBottomSquadDock(hudLayer)
	buildTowerBar(hudLayer)
	buildMineViewBar(hudLayer)

	local function syncFloor1LobbyChrome()
		local inF1 = if localPlayer then localPlayer:GetAttribute("InFloor1Battle") == true else false
		local activeModalId = UIComponents.GetActiveModal()
		local hasModal = activeModalId ~= nil
		local isFullScreenInventory = activeModalId == "Inventory" or activeModalId == "ForgeFullscreen"
		local isCombatServer = PlaceConfig.IsCombatServer()
		local hideLobby = inF1 or hasModal
		local hideSideChrome = hideLobby or isCombatServer
		hudLayer.Visible = not hideLobby
		if leftHudAnchor then
			leftHudAnchor.Visible = not hideSideChrome
		end
		if rightHudAnchor then
			rightHudAnchor.Visible = not hideSideChrome
		end
		if bottomRightActions then
			bottomRightActions.Visible = (not inF1) and (not hasModal) and (not isCombatServer)
		end
		if bottomSquadDock then
			if inF1 then
				bottomSquadDock.Visible = false
			else
				updateBottomSquadVisibility()
			end
		else
			updateBottomSquadVisibility()
		end
		currencyLayer.Visible = not (inF1 or isFullScreenInventory)
		if topCurrencyContainer then
			topCurrencyContainer.Visible = currencyLayer.Visible
			topCurrencyContainer.AnchorPoint = Vector2.new(0.5, 0)
			topCurrencyContainer.Position = UDim2.new(0.5, 0, 0, 10)
		end
		if towerBar then
			towerBar.Visible = (not hideLobby) and towerModeActive
		end
		if mineViewBar then
			mineViewBar.Visible = (not hideLobby) and (not towerModeActive) and (mineViewingZone ~= nil)
		end
	end

	UIComponents.OnModalStateChanged(function(_activeModalId: string?)
		syncFloor1LobbyChrome()
	end)
	if localPlayer then
		localPlayer:GetAttributeChangedSignal("InFloor1Battle"):Connect(syncFloor1LobbyChrome)
	end
	syncFloor1LobbyChrome()
end

function HUDAndSidebarUI.Start()
	if started then
		return
	end
	started = true

	UIComponents.EnsureProfileSyncStarted()
	UIComponents.OnProfileChanged(applyProfile)

	Remotes.GetEvent(Remotes.EventNames.GlobalSummonAnnounce).OnClientEvent:Connect(onGlobalSummonAnnounce)
	Remotes.GetEvent(Remotes.EventNames.MineStateSync).OnClientEvent:Connect(onMineStateSyncForHUD)

	local tCtrl = if controllersRef then controllersRef.TowerTacticalController else nil
	if tCtrl and tCtrl.OnStateChanged then
		tCtrl.OnStateChanged(applyTowerStateToHUD)
		if tCtrl.GetState then
			applyTowerStateToHUD(tCtrl.GetState())
		end
	end

	local existingProfile = UIComponents.GetProfile()
	if existingProfile then
		applyProfile(existingProfile)
	end

	if localPlayer then
		localPlayer:GetAttributeChangedSignal("IsSprinting"):Connect(updateSprintVisual)
	end
	updateSprintVisual()

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end

		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end

		local kc = input.KeyCode
		if kc == Enum.KeyCode.Escape then
			if UIComponents.GetActiveModal() ~= nil then
				UIComponents.CloseAllModals()
			end
		elseif kc == Enum.KeyCode.F then
			playSFX("Button")
			UIComponents.ToggleModal("Store")
		elseif kc == Enum.KeyCode.U or kc == Enum.KeyCode.B then
			playSFX("Button")
			UIComponents.ToggleModal("Inventory", "Units")
		elseif kc == Enum.KeyCode.I then
			playSFX("Button")
			UIComponents.ToggleModal("Inventory", "Index")
		elseif kc == Enum.KeyCode.J then
			playSFX("Button")
			UIComponents.ToggleModal("Inventory", "Achievements")
		elseif kc == Enum.KeyCode.T then
			playSFX("Button")
			TeleportUI.Toggle(towerModeActive or mineViewingZone ~= nil)
		elseif kc == Enum.KeyCode.G then
			playSFX("Button")
			UIComponents.ToggleModal("PlayMenu")
		elseif kc == Enum.KeyCode.P then
			playSFX("Button")
			UIComponents.ToggleModal("Profile")
		elseif kc == Enum.KeyCode.Q and not towerModeActive then
			triggerToggleSprint()
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()

		if coinValueLabel and math.abs(coinDisplayValue - coinTargetValue) >= 0.5 then
			local t = math.clamp((now - coinTweenStartClock) / coinTweenDuration, 0, 1)
			local eased = 1 - (1 - t) * (1 - t)
			coinDisplayValue = coinStartValue + (coinTargetValue - coinStartValue) * eased
			coinValueLabel.Text = formatCoinPillText(coinDisplayValue)
		end

		if gemsValueLabel and math.abs(gemsDisplayValue - gemsTargetValue) >= 0.5 then
			local t = math.clamp((now - gemsTweenStartClock) / coinTweenDuration, 0, 1)
			local eased = 1 - (1 - t) * (1 - t)
			gemsDisplayValue = gemsStartValue + (gemsTargetValue - gemsStartValue) * eased
			gemsValueLabel.Text = formatCoinPillText(gemsDisplayValue)
		end

		if towerModeActive and towerTimerLabel and towerStartBtn and not towerStartBtn.Button.Visible then
			local state = if tCtrl and tCtrl.GetState then tCtrl.GetState() else nil
			if state and state.Phase == "Combat" then
				local elapsed = now - towerLastSyncClock
				towerTimerLabel.Text = formatMMSS(math.max(0, towerTimeLeft - elapsed))
			end
		end

		if localPlayer and (not towerModeActive) and localPlayer:GetAttribute("AutoSprintEnabled") == true and localPlayer:GetAttribute("IsSprinting") ~= true then
			if (now - lastAutoSprintTryClock) >= 1.2 then
				lastAutoSprintTryClock = now
				Remotes.GetEvent(Remotes.EventNames.ToggleSprint):FireServer()
			end
		end
	end)
end

return HUDAndSidebarUI
