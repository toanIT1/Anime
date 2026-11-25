--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local UIComponents = require(script.Parent.UIComponents)
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)

type CommanderSkillVisual = {
	Id: Types.CommanderSkillId,
	ShortTag: string,
	Title: string,
	NeonColor: Color3,
}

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
	{ Branch = "Trial", Field = "HighestTrialWave" },
	{ Branch = "Eggs", Field = "TotalEggsOpened" },
	{ Branch = "Raids", Field = "TotalRaidsCleared" },
}

local COMMANDER_SKILL_LIST: { CommanderSkillVisual } = {
	{ Id = "HealShield", ShortTag = "HEAL", Title = "Sacred Recovery", NeonColor = Color3.fromHex("#4ADE80") },
	{ Id = "RageBuff", ShortTag = "RAGE", Title = "Overdrive +50%", NeonColor = Color3.fromHex("#F97316") },
	{ Id = "ShockwaveStun", ShortTag = "STUN", Title = "Shockwave Stun", NeonColor = Color3.fromHex("#A855F7") },
}

local COMMANDER_SKILL_BY_ID: { [Types.CommanderSkillId]: CommanderSkillVisual } = {
	HealShield = COMMANDER_SKILL_LIST[1],
	RageBuff = COMMANDER_SKILL_LIST[2],
	ShockwaveStun = COMMANDER_SKILL_LIST[3],
}

local CLICK_MAX_PER_WINDOW = GameConfig.ServerLimits.MaxClicksPerSecond or 5
local CLICK_WINDOW_SECONDS = 1.05
local CLICK_DEBOUNCE_SECONDS = 0.08
local AUTO_CLICK_INTERVAL = math.max(0.22, (CLICK_WINDOW_SECONDS / math.max(1, CLICK_MAX_PER_WINDOW)) + 0.01)
local SPRINT_DEBOUNCE_SECONDS = 0.16

local HUDAndSidebarUI = {}

local localPlayer = Players.LocalPlayer
local controllersRef: any = nil
local initialized = false
local started = false

-- Persistent TopCoinPill (Layer 5, ZIndex 100 - Coins ONLY)
local coinPillFrame: Frame? = nil
local coinValueLabel: TextLabel? = nil
local coinDisplayValue = 0
local coinTargetValue = 0
local coinStartValue = 0
local coinTweenStartClock = 0
local coinTweenDuration = 0.35
local coinInitialized = false

-- Left Collapsible HUD (CollapseToggleBtn outside ButtonsSlideContainer)
local leftHudAnchor: Frame? = nil
local collapseArrowImg: ImageLabel? = nil
local collapsePlateImg: ImageLabel? = nil
local buttonsSlideContainer: Frame? = nil
local hudSlideTween: Tween? = nil
local isLeftHudCollapsed = false
local achievementDot: Frame? = nil
local teleportBtn: TextButton? = nil
local hasTeleportPass = false

-- Right Collapsible HUD (RightCollapseBtn + Bag [B] & Profile [P])
local rightHudAnchor: Frame? = nil
local rightCollapseArrowImg: ImageLabel? = nil
local rightCollapsePlateImg: ImageLabel? = nil
local rightSlideContainer: Frame? = nil
local rightSlideTween: Tween? = nil
local isRightHudCollapsed = false

-- Bottom-Right Square Action Buttons (Skill, Sprint & Gamepass Auto-Click)
local bottomRightActions: Frame? = nil
local skillHandle: AnimeTheme.SquareHudHandle? = nil
local skillCooldownOverlay: Frame? = nil
local skillCooldownLabel: TextLabel? = nil
local sprintHandle: AnimeTheme.SquareHudHandle? = nil
local autoClickHandle: AnimeTheme.SquareHudHandle? = nil
local autoClickStatusPill: TextLabel? = nil
local autoClickGlowStroke: UIStroke? = nil
local hasAutoClickPass = false
local autoClickEnabled = false
local lastAutoClickFireClock = 0

-- Dungeon Top Bar
local dungeonBar: Frame? = nil
local dungeonFrameImg: ImageLabel? = nil
local dungeonModeLabel: TextLabel? = nil
local dungeonTimerLabel: TextLabel? = nil
local dungeonDetailLabel: TextLabel? = nil
local dungeonLeaveBusy = false
local dungeonModeActive = false
local dungeonTimeLeft = 0
local dungeonLastSyncClock = 0

-- Global Summon Announcements
local announceQueue: { SummonAnnouncePayload } = {}
local announceRunning = false

-- Combat & Profile State
local equippedSkillId: Types.CommanderSkillId = "HealShield"
local cooldownReadyAt = 0
local cooldownDuration = 35
local lastLocalSkillCastClock = 0
local skillCastBusy = false

local clickHistory: { number } = {}
local lastClickClock = 0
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
-- 1. TOP COIN PILL (ZINDEX 100 - COINS ONLY + Frame_CoinPill 9-Slice + Coin AI)
-- ============================================================================
local function formatCoinPillText(amount: number): string
	local rounded = math.max(0, math.floor(amount + 0.5))
	if rounded >= 100000000 then
		return AnimeTheme.FormatCompact(rounded)
	end
	return AnimeTheme.FormatNumber(rounded)
end

local function setCoinTarget(newGold: number)
	if not coinInitialized then
		coinInitialized = true
		coinDisplayValue = newGold
		coinTargetValue = newGold
		coinStartValue = newGold
		if coinValueLabel then
			coinValueLabel.Text = formatCoinPillText(newGold)
		end
		return
	end
	if math.abs(newGold - coinTargetValue) < 0.5 then
		return
	end
	coinStartValue = coinDisplayValue
	coinTargetValue = newGold
	coinTweenStartClock = os.clock()
end

local function buildTopCoinPill(parent: Instance)
	local pill = Instance.new("Frame")
	pill.Name = "TopCoinPill"
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.new(0.5, 0, 0, 10)
	pill.Size = UDim2.fromOffset(188, 38)
	pill.BackgroundColor3 = AnimeTheme.Colors.ShellBgBottom
	pill.BackgroundTransparency = 0.14
	pill.BorderSizePixel = 0
	pill.ZIndex = 100
	pill.Parent = parent
	AnimeTheme.AddCorner(pill, UDim.new(0.16, 0))
	AnimeTheme.AddGradient(pill, AnimeTheme.Colors.DeepSlate, AnimeTheme.Colors.ShellBg, 90)
	AnimeTheme.AddNeonStroke(pill, AnimeTheme.Colors.Units.Light, AnimeTheme.Colors.Units.Dark, 2.0)

	AnimeIcons.CreateImage(pill, "Coin", {
		Name = "CoinIconAI",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(24, 24),
		DropShadow = true,
		ZIndex = 102,
	})

	local valLbl = Instance.new("TextLabel")
	valLbl.Name = "CoinValueLabel"
	valLbl.Position = UDim2.fromOffset(42, 0)
	valLbl.Size = UDim2.new(1, -54, 1, 0)
	valLbl.BackgroundTransparency = 1
	valLbl.Font = Enum.Font.FredokaOne
	valLbl.TextSize = 17
	valLbl.TextXAlignment = Enum.TextXAlignment.Right
	valLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	valLbl.Text = "0"
	valLbl.TextTruncate = Enum.TextTruncate.AtEnd
	valLbl.ZIndex = 103
	valLbl.Parent = pill
	AnimeTheme.ApplyTextConstraint(valLbl, 11, 18)
	AnimeTheme.ApplyTextStroke(valLbl, 1.8)

	coinPillFrame = pill
	coinValueLabel = valLbl
end

-- ============================================================================
-- 2. LEFT HUD ANCHOR (ANTI-DISAPPEAR: Frame_CollapseBtn + 5 AI BUTTONS ONLY)
-- ============================================================================
local function SetLeftHudCollapsed(collapsed: boolean)
	isLeftHudCollapsed = collapsed
	if hudSlideTween then
		hudSlideTween:Cancel()
		hudSlideTween = nil
	end

	local container = buttonsSlideContainer
	if container then
		local targetPos = if collapsed then UDim2.fromOffset(-220, 32) else UDim2.fromOffset(0, 32)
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
	if collapsePlateImg then
		collapsePlateImg.ImageColor3 = if collapsed
			then AnimeTheme.Colors.Settings.Neon
			else AnimeTheme.Colors.Achievements.Neon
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
	AnimeTheme.AddGlassStroke(dot, Color3.fromHex("#FCA5A5"), 1.6, 0.1)

	local bang = Instance.new("TextLabel")
	bang.Size = UDim2.fromScale(1, 1)
	bang.BackgroundTransparency = 1
	bang.Font = Enum.Font.FredokaOne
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
	anchor.Position = UDim2.new(0, 14, 0.48, 0)
	anchor.Size = UDim2.fromOffset(145, 270)
	anchor.BackgroundTransparency = 1
	anchor.ClipsDescendants = false
	anchor.ZIndex = 15
	anchor.Parent = parent
	leftHudAnchor = anchor

	-- CollapseToggleBtn sits DIRECTLY on LeftHudAnchor outside ButtonsSlideContainer
	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name = "CollapseToggleBtn"
	toggleBtn.Position = UDim2.fromOffset(0, 0)
	toggleBtn.Size = UDim2.fromOffset(28, 28)
	toggleBtn.BackgroundColor3 = AnimeTheme.Colors.ShellBgBottom
	toggleBtn.BackgroundTransparency = 0.12
	toggleBtn.BorderSizePixel = 0
	toggleBtn.AutoButtonColor = false
	toggleBtn.Text = ""
	toggleBtn.ZIndex = 25
	toggleBtn.Parent = anchor
	AnimeTheme.AddCorner(toggleBtn, UDim.new(0.28, 0))
	local colStroke = AnimeTheme.AddGlassStroke(toggleBtn, AnimeTheme.Colors.Achievements.Neon, 1.6, 0.12)

	local colProxy = Instance.new("ImageLabel")
	colProxy.Name = "CollapsePlateAI"
	colProxy.Size = UDim2.fromScale(0, 0)
	colProxy.BackgroundTransparency = 1
	colProxy.Image = ""
	colProxy.ImageColor3 = AnimeTheme.Colors.Achievements.Neon
	colProxy.Visible = false
	colProxy.Parent = toggleBtn
	colProxy:GetPropertyChangedSignal("ImageColor3"):Connect(function()
		colStroke.Color = colProxy.ImageColor3
	end)
	collapsePlateImg = colProxy

	collapseArrowImg = AnimeIcons.CreateImage(toggleBtn, "Icon_ArrowLeft", {
		Name = "CollapseArrowAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(15, 15),
		ZIndex = 26,
	})

	AnimeTheme.AttachInteractiveButton(toggleBtn, {
		ScaleTarget = toggleBtn,
		Stroke = colStroke,
		HoverScale = 1.03,
		PressScale = 0.92,
		EnableGlowSweep = true,
		SweepCorner = UDim.new(0.28, 0),
	})

	toggleBtn.MouseButton1Click:Connect(function()
		playSFX("Button")
		SetLeftHudCollapsed(not isLeftHudCollapsed)
	end)

	-- Static-coordinate slide container (NEVER attach UIListLayout or UIGridLayout here!)
	local slide = Instance.new("Frame")
	slide.Name = "ButtonsSlideContainer"
	slide.Position = UDim2.fromOffset(0, 32)
	slide.Size = UDim2.fromOffset(138, 238)
	slide.BackgroundTransparency = 1
	slide.ClipsDescendants = false
	slide.ZIndex = 15
	slide.Parent = anchor
	buttonsSlideContainer = slide

	-- Exact 5 Buttons from Section 3.4: Store (0,0), Units (0,50), Index (72,50), Achieve (0,122), Settings (72,122)
	AnimeTheme.CreateHudStoreBanner({
		Parent = slide,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(136, 42),
		Hotkey = "F",
		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Store")
		end,
	})

	AnimeTheme.CreateHudSquareButton({
		Parent = slide,
		Name = "HudBtn_Units",
		Position = UDim2.fromOffset(0, 50),
		SizePx = 64,
		LabelText = "Units",
		Hotkey = "U",
		ArtKey = "Units",
		NeonColor = AnimeTheme.Colors.Units.Neon,
		TintBg = AnimeTheme.Colors.Units.TintBg,
		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Units")
		end,
	})

	AnimeTheme.CreateHudSquareButton({
		Parent = slide,
		Name = "HudBtn_Index",
		Position = UDim2.fromOffset(72, 50),
		SizePx = 64,
		LabelText = "Index",
		Hotkey = "I",
		ArtKey = "Index",
		NeonColor = AnimeTheme.Colors.Index.Neon,
		TintBg = AnimeTheme.Colors.Index.TintBg,
		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Index")
		end,
	})

	local achieveHandle = AnimeTheme.CreateHudSquareButton({
		Parent = slide,
		Name = "HudBtn_Achieve",
		Position = UDim2.fromOffset(0, 122),
		SizePx = 64,
		LabelText = "Achieve",
		Hotkey = "J",
		ArtKey = "Achievements",
		NeonColor = AnimeTheme.Colors.Achievements.Neon,
		TintBg = AnimeTheme.Colors.Achievements.TintBg,
		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Achievements")
		end,
	})
	achievementDot = createNotificationBadge(achieveHandle.Button, "AchieveRedDot", 24)

	AnimeTheme.CreateHudSquareButton({
		Parent = slide,
		Name = "HudBtn_Settings",
		Position = UDim2.fromOffset(72, 122),
		SizePx = 64,
		LabelText = "Settings",
		Hotkey = nil,
		ArtKey = "Settings",
		NeonColor = AnimeTheme.Colors.Settings.Neon,
		TintBg = AnimeTheme.Colors.Settings.TintBg,
		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Settings")
		end,
	})

	local tBtn = AnimeTheme.CreateHudStoreBanner({
		Parent = slide,
		Name = "HudBtn_Teleport",
		Position = UDim2.fromOffset(0, 194),
		Size = UDim2.fromOffset(136, 42),
		LabelText = "Teleport",
		ArtKey = "Teleport",
		FrameKey = "Frame_HudSquareBtn",
		FrameTint = AnimeTheme.Colors.Teleport.Neon,
		TintBg = AnimeTheme.Colors.Teleport.TintBg,
		SliceScale = 0.22,
		TextSize = 15,
		Hotkey = "T",
		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Teleport")
		end,
	})
	tBtn.Visible = false
	teleportBtn = tBtn
end

local function SetRightHudCollapsed(collapsed: boolean)
	isRightHudCollapsed = collapsed
	if rightSlideTween then
		rightSlideTween:Cancel()
		rightSlideTween = nil
	end

	local container = rightSlideContainer
	if container then
		local targetPos = if collapsed then UDim2.new(1, 160, 0, 34) else UDim2.new(1, 0, 0, 34)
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
	if rightCollapsePlateImg then
		rightCollapsePlateImg.ImageColor3 = if collapsed
			then AnimeTheme.Colors.Settings.Neon
			else AnimeTheme.Colors.Profile.Neon
	end
end

local function buildRightHud(parent: Instance)
	local anchor = Instance.new("Frame")
	anchor.Name = "RightHudAnchor"
	anchor.AnchorPoint = Vector2.new(1, 0.5)
	anchor.Position = UDim2.new(1, -14, 0.46, 0)
	anchor.Size = UDim2.fromOffset(74, 182)
	anchor.BackgroundTransparency = 1
	anchor.ClipsDescendants = false
	anchor.ZIndex = 15
	anchor.Parent = parent
	rightHudAnchor = anchor

	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name = "RightCollapseToggleBtn"
	toggleBtn.AnchorPoint = Vector2.new(1, 0)
	toggleBtn.Position = UDim2.new(1, 0, 0, 0)
	toggleBtn.Size = UDim2.fromOffset(28, 28)
	toggleBtn.BackgroundColor3 = AnimeTheme.Colors.ShellBgBottom
	toggleBtn.BackgroundTransparency = 0.12
	toggleBtn.BorderSizePixel = 0
	toggleBtn.AutoButtonColor = false
	toggleBtn.Text = ""
	toggleBtn.ZIndex = 25
	toggleBtn.Parent = anchor
	AnimeTheme.AddCorner(toggleBtn, UDim.new(0.28, 0))
	local rColStroke = AnimeTheme.AddGlassStroke(toggleBtn, AnimeTheme.Colors.Profile.Neon, 1.6, 0.12)

	local rColProxy = Instance.new("ImageLabel")
	rColProxy.Name = "CollapsePlateAI"
	rColProxy.Size = UDim2.fromScale(0, 0)
	rColProxy.BackgroundTransparency = 1
	rColProxy.Image = ""
	rColProxy.ImageColor3 = AnimeTheme.Colors.Profile.Neon
	rColProxy.Visible = false
	rColProxy.Parent = toggleBtn
	rColProxy:GetPropertyChangedSignal("ImageColor3"):Connect(function()
		rColStroke.Color = rColProxy.ImageColor3
	end)
	rightCollapsePlateImg = rColProxy

	rightCollapseArrowImg = AnimeIcons.CreateImage(toggleBtn, "Icon_ArrowRight", {
		Name = "CollapseArrowAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(15, 15),
		ZIndex = 26,
	})

	AnimeTheme.AttachInteractiveButton(toggleBtn, {
		ScaleTarget = toggleBtn,
		Stroke = rColStroke,
		HoverScale = 1.03,
		PressScale = 0.92,
		EnableGlowSweep = true,
		SweepCorner = UDim.new(0.28, 0),
	})

	toggleBtn.MouseButton1Click:Connect(function()
		playSFX("Button")
		SetRightHudCollapsed(not isRightHudCollapsed)
	end)

	local slide = Instance.new("Frame")
	slide.Name = "RightButtonsSlideContainer"
	slide.AnchorPoint = Vector2.new(1, 0)
	slide.Position = UDim2.new(1, 0, 0, 34)
	slide.Size = UDim2.fromOffset(64, 146)
	slide.BackgroundTransparency = 1
	slide.ClipsDescendants = false
	slide.ZIndex = 15
	slide.Parent = anchor
	rightSlideContainer = slide

	AnimeTheme.CreateHudSquareButton({
		Parent = slide,
		Name = "HudBtn_Inventory",
		Position = UDim2.fromOffset(0, 0),
		SizePx = 64,
		LabelText = "Bag",
		Hotkey = "B",
		ArtKey = AnimeIcons.NavigationKeys.Inventory,
		NeonColor = AnimeTheme.Colors.Inventory.Neon,
		TintBg = AnimeTheme.Colors.Inventory.TintBg,
		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Inventory")
		end,
	})

	AnimeTheme.CreateHudSquareButton({
		Parent = slide,
		Name = "HudBtn_Profile",
		Position = UDim2.fromOffset(0, 78),
		SizePx = 64,
		LabelText = "Profile",
		Hotkey = "P",
		ArtKey = AnimeIcons.NavigationKeys.Profile,
		NeonColor = AnimeTheme.Colors.Profile.Neon,
		TintBg = AnimeTheme.Colors.Profile.TintBg,
		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Profile")
		end,
	})
end

-- ============================================================================
-- 3. COMBAT ACTIONS: CLICK ATTACK + BOTTOM-RIGHT 2 SQUARE BUTTONS (SKILL, SPRINT)
-- ============================================================================
local function tryFireClickAttack(payload: any)
	local now = os.clock()
	if (now - lastClickClock) < CLICK_DEBOUNCE_SECONDS then
		return
	end

	local writeIdx = 1
	local total = #clickHistory
	for readIdx = 1, total do
		local ts = clickHistory[readIdx]
		if (now - ts) < CLICK_WINDOW_SECONDS then
			clickHistory[writeIdx] = ts
			writeIdx += 1
		end
	end
	for clearIdx = total, writeIdx, -1 do
		clickHistory[clearIdx] = nil
	end

	if #clickHistory >= CLICK_MAX_PER_WINDOW then
		return
	end

	lastClickClock = now
	table.insert(clickHistory, now)
	Remotes.GetEvent(Remotes.EventNames.PlayerClickAttack):FireServer(payload)
end

local function raycastEnemyUIDAtScreenPos(screenPos: Vector2): string?
	local cam = Workspace.CurrentCamera
	local enemiesFolder = Workspace:FindFirstChild("ClientEnemyVisuals")
	if not cam or not enemiesFolder then
		return nil
	end

	local ray = cam:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { enemiesFolder }

	local result = Workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	if not result or not result.Instance then
		return nil
	end

	local node: Instance? = result.Instance
	while node and node ~= enemiesFolder do
		if node:IsA("Model") and string.sub(node.Name, 1, 6) == "Enemy_" then
			return string.sub(node.Name, 7)
		end
		node = node.Parent
	end
	return nil
end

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
	local isSprinting = localPlayer:GetAttribute("IsSprinting") == true
	if sprintHandle then
		sprintHandle.SetTint(if isSprinting then AnimeTheme.Colors.Units.Neon else AnimeTheme.Colors.Settings.Neon)
		sprintHandle.Label.Text = if isSprinting then "Sprint *" else "Sprint"
		sprintHandle.Label.TextColor3 = if isSprinting then AnimeTheme.Colors.TextGold else AnimeTheme.Colors.TextPrimary
	end
end

local function updateAutoClickVisual()
	if not autoClickHandle then
		return
	end
	local active = autoClickEnabled and hasAutoClickPass
	autoClickHandle.SetTint(if active then AnimeTheme.Colors.Settings.Neon else AnimeTheme.Colors.Equipment.Neon)
	autoClickHandle.Label.Text = if active then "Auto ON" else "Auto"
	autoClickHandle.Label.TextColor3 = if active then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.TextPrimary
	AnimeTheme.AttachBreathingCTA(autoClickHandle.Button, active)
	if autoClickStatusPill then
		autoClickStatusPill.Text = if active then "ON" else "OFF"
		autoClickStatusPill.TextColor3 = if active then AnimeTheme.Colors.StrokeBlack else AnimeTheme.Colors.TextSecondary
		autoClickStatusPill.BackgroundColor3 = if active then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.DeepSlate
	end
	if autoClickGlowStroke then
		autoClickGlowStroke.Color = if active then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.Equipment.Neon
		autoClickGlowStroke.Transparency = if active then 0.05 else 0.15
		autoClickGlowStroke.Thickness = if active then 2.4 else 2.0
	end
end

local function triggerToggleAutoClick()
	if not hasAutoClickPass then
		return
	end
	autoClickEnabled = not autoClickEnabled
	if autoClickEnabled then
		lastAutoClickFireClock = 0
	end
	Remotes.GetEvent(Remotes.EventNames.PlayerClickAttack):FireServer({
		ToggleOnly = true,
		AutoClickEnabled = autoClickEnabled,
	})
	playSFX("Button")
	updateAutoClickVisual()
	UIComponents.ShowToast(
		if autoClickEnabled then "Auto-Click Enabled" else "Auto-Click Paused",
		if autoClickEnabled then "Success" else "Info"
	)
end

local function updateSkillVisuals()
	local vis = COMMANDER_SKILL_BY_ID[equippedSkillId] or COMMANDER_SKILL_LIST[1]
	if skillHandle then
		skillHandle.SetTint(vis.NeonColor)
	end
end

local function updateSkillCooldownVisual()
	local overlay = skillCooldownOverlay
	local label = skillCooldownLabel
	if not overlay or not label then
		return
	end

	local remaining = cooldownReadyAt - os.clock()
	if remaining <= 0.05 then
		overlay.Visible = false
		label.Visible = false
		return
	end

	overlay.Visible = true
	label.Visible = true
	local total = math.max(1, cooldownDuration)
	overlay.Size = UDim2.fromScale(1, math.clamp(remaining / total, 0, 1))
	label.Text = if remaining < 3 then string.format("%.1f", remaining) else tostring(math.ceil(remaining))
end

local function cycleNextCommanderSkill()
	local currentIdx = 1
	for idx, entry in ipairs(COMMANDER_SKILL_LIST) do
		if entry.Id == equippedSkillId then
			currentIdx = idx
			break
		end
	end
	local nextVis = COMMANDER_SKILL_LIST[(currentIdx % #COMMANDER_SKILL_LIST) + 1]
	playSFX("Button")
	task.spawn(function()
		local ok, res = pcall(function()
			return Remotes.GetFunction(Remotes.FunctionNames.SelectCommanderSkill):InvokeServer(nextVis.Id)
		end)
		if ok and type(res) == "table" and res.Success then
			equippedSkillId = nextVis.Id
			local cfg = (GameConfig.CommanderSkills :: { [string]: any })[nextVis.Id]
			if cfg and type(cfg.CooldownSeconds) == "number" then
				cooldownDuration = cfg.CooldownSeconds
			end
			updateSkillVisuals()
			UIComponents.ShowToast("Selected Skill: " .. nextVis.Title, "Success")
		elseif ok and type(res) == "table" and type(res.Message) == "string" then
			UIComponents.ShowToast(res.Message, "Warning")
		end
	end)
end

local function triggerCastCommanderSkill()
	if skillCastBusy then
		return
	end
	local remaining = cooldownReadyAt - os.clock()
	if remaining > 0.1 then
		UIComponents.ShowToast(string.format("Skill on cooldown (%ds)", math.ceil(remaining)), "Warning")
		return
	end

	skillCastBusy = true
	playSFX("Skill")

	task.spawn(function()
		local ok, res = pcall(function()
			return Remotes.GetFunction(Remotes.FunctionNames.CastCommanderSkill):InvokeServer(equippedSkillId)
		end)
		skillCastBusy = false

		if not ok or type(res) ~= "table" then
			UIComponents.ShowToast("Failed to cast Commander Skill.", "Error")
			return
		end

		if res.Success then
			lastLocalSkillCastClock = os.clock()
			local cdSec = tonumber(res.CooldownSeconds) or 35
			cooldownDuration = math.max(1, cdSec)
			cooldownReadyAt = os.clock() + cdSec
			updateSkillCooldownVisual()
			local vis = COMMANDER_SKILL_BY_ID[equippedSkillId]
			if skillHandle then
				AnimeTheme.EmitSparkBurst(skillHandle.Button, if vis then vis.NeonColor else AnimeTheme.Colors.TextGold)
			end
			UIComponents.TriggerScreenFeedback(if vis then vis.NeonColor else nil)
		else
			if type(res.RemainingSeconds) == "number" and res.RemainingSeconds > 0 then
				cooldownReadyAt = os.clock() + res.RemainingSeconds
				updateSkillCooldownVisual()
			end
			if type(res.Message) == "string" then
				UIComponents.ShowToast(res.Message, "Warning")
			end
		end
	end)
end

local function buildBottomRightActions(parent: Instance)
	local container = Instance.new("Frame")
	container.Name = "BottomRightActions"
	container.AnchorPoint = Vector2.new(1, 1)
	container.Position = UDim2.new(1, -16, 1, -16)
	container.Size = UDim2.fromOffset(124, 58)
	container.BackgroundTransparency = 1
	container.ClipsDescendants = false
	container.ZIndex = 15
	container.Parent = parent
	bottomRightActions = container

	-- 1. Skill [56x56]
	local skH = AnimeTheme.CreateHudSquareButton({
		Parent = container,
		Name = "SkillButton",
		Position = UDim2.fromOffset(0, 0),
		SizePx = 56,
		LabelText = "Skill",
		Hotkey = "E",
		ArtKey = "Skill",
		NeonColor = AnimeTheme.Colors.Achievements.Neon,
		TintBg = AnimeTheme.Colors.Achievements.TintBg,
		OnClick = triggerCastCommanderSkill,
	})
	skillHandle = skH
	skH.Button.MouseButton2Click:Connect(cycleNextCommanderSkill)

	local cdOverlay = Instance.new("Frame")
	cdOverlay.Name = "CooldownOverlay"
	cdOverlay.AnchorPoint = Vector2.new(0, 1)
	cdOverlay.Position = UDim2.fromScale(0, 1)
	cdOverlay.Size = UDim2.fromScale(1, 0)
	cdOverlay.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	cdOverlay.BackgroundTransparency = 0.22
	cdOverlay.Visible = false
	cdOverlay.ZIndex = 20
	cdOverlay.Parent = skH.Button
	AnimeTheme.AddCorner(cdOverlay, UDim.new(0.14, 0))
	skillCooldownOverlay = cdOverlay

	local cdLbl = Instance.new("TextLabel")
	cdLbl.Name = "CooldownText"
	cdLbl.Size = UDim2.fromScale(1, 1)
	cdLbl.BackgroundTransparency = 1
	cdLbl.Font = Enum.Font.FredokaOne
	cdLbl.TextSize = 18
	cdLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	cdLbl.Text = ""
	cdLbl.Visible = false
	cdLbl.ZIndex = 23
	cdLbl.Parent = skH.Button
	AnimeTheme.ApplyTextConstraint(cdLbl, 10, 18)
	AnimeTheme.ApplyTextStroke(cdLbl, 2.0)
	skillCooldownLabel = cdLbl

	-- 2. Sprint [56x56]
	sprintHandle = AnimeTheme.CreateHudSquareButton({
		Parent = container,
		Name = "SprintButton",
		Position = UDim2.fromOffset(66, 0),
		SizePx = 56,
		LabelText = "Sprint",
		Hotkey = "Q",
		ArtKey = "Sprint",
		NeonColor = AnimeTheme.Colors.Settings.Neon,
		TintBg = AnimeTheme.Colors.Settings.TintBg,
		OnClick = triggerToggleSprint,
	})

	-- 3. Auto-Click [56x56, GP_AutoClick ONLY]
	local acH = AnimeTheme.CreateHudSquareButton({
		Parent = container,
		Name = "AutoClickButton",
		Position = UDim2.fromOffset(132, 0),
		SizePx = 56,
		LabelText = "Auto",
		Hotkey = "R",
		ArtKey = "AutoClick",
		NeonColor = AnimeTheme.Colors.Equipment.Neon,
		TintBg = AnimeTheme.Colors.Equipment.TintBg,
		OnClick = triggerToggleAutoClick,
	})
	autoClickHandle = acH
	acH.Button.Visible = false

	local sqBody = acH.Button:FindFirstChild("SquareBody")
	if sqBody and sqBody:IsA("Frame") then
		autoClickGlowStroke = sqBody:FindFirstChild("BorderStroke") :: UIStroke?
	end

	local statusPill = Instance.new("TextLabel")
	statusPill.Name = "AutoStatusBadge"
	statusPill.AnchorPoint = Vector2.new(1, 0)
	statusPill.Position = UDim2.new(1, 4, 0, -4)
	statusPill.Size = UDim2.fromOffset(28, 15)
	statusPill.BackgroundColor3 = AnimeTheme.Colors.DeepSlate
	statusPill.BackgroundTransparency = 0.05
	statusPill.Font = Enum.Font.GothamBlack
	statusPill.TextSize = 9
	statusPill.TextColor3 = AnimeTheme.Colors.TextSecondary
	statusPill.Text = "OFF"
	statusPill.ZIndex = 24
	statusPill.Parent = acH.Button
	AnimeTheme.AddCorner(statusPill, UDim.new(0.28, 0))
	AnimeTheme.ApplyTextConstraint(statusPill, 7, 10)
	AnimeTheme.AddGlassStroke(statusPill, AnimeTheme.Colors.StrokeBlack, 1.3, 0.15)
	autoClickStatusPill = statusPill

	updateAutoClickVisual()
end

-- ============================================================================
-- 4. ACTIVE DUNGEON BAR & GLOBAL SUMMON ANNOUNCEMENT (9-SLICE AI CHROME)
-- ============================================================================
local function buildDungeonBar(parent: Instance)
	local bar = AnimeTheme.CreateInnerCard(
		parent,
		UDim2.fromOffset(470, 50),
		UDim2.new(0.5, 0, 0, 56),
		AnimeTheme.Colors.Equipment.Neon,
		20,
		Vector2.new(0.5, 0)
	)
	bar.Name = "ActiveDungeonBar"
	bar.Visible = false
	dungeonFrameImg = bar:FindFirstChild("ChromeFrame") :: ImageLabel?

	local modeLbl = Instance.new("TextLabel")
	modeLbl.Position = UDim2.fromOffset(14, 5)
	modeLbl.Size = UDim2.new(1, -200, 0, 20)
	modeLbl.BackgroundTransparency = 1
	modeLbl.Font = Enum.Font.FredokaOne
	modeLbl.TextSize = 15
	modeLbl.TextXAlignment = Enum.TextXAlignment.Left
	modeLbl.TextColor3 = AnimeTheme.Colors.TextCyan
	modeLbl.Text = "TRIAL WAVE 1"
	modeLbl.TextTruncate = Enum.TextTruncate.AtEnd
	modeLbl.ZIndex = 22
	modeLbl.Parent = bar
	AnimeTheme.ApplyTextConstraint(modeLbl, 10, 15)
	AnimeTheme.ApplyTextStroke(modeLbl, 1.6)

	local detailLbl = Instance.new("TextLabel")
	detailLbl.Position = UDim2.fromOffset(14, 26)
	detailLbl.Size = UDim2.new(1, -200, 0, 16)
	detailLbl.BackgroundTransparency = 1
	detailLbl.Font = Enum.Font.GothamBlack
	detailLbl.TextSize = 11
	detailLbl.TextXAlignment = Enum.TextXAlignment.Left
	detailLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	detailLbl.Text = "Enemies: 0"
	detailLbl.TextTruncate = Enum.TextTruncate.AtEnd
	detailLbl.ZIndex = 22
	detailLbl.Parent = bar
	AnimeTheme.ApplyTextConstraint(detailLbl, 8, 11)

	local timerBox = AnimeTheme.CreateInnerCard(
		bar,
		UDim2.fromOffset(74, 28),
		UDim2.new(1, -104, 0.5, 0),
		AnimeTheme.Colors.Units.Neon,
		22,
		Vector2.new(1, 0.5)
	)
	local timerLbl = Instance.new("TextLabel")
	timerLbl.Size = UDim2.fromScale(1, 1)
	timerLbl.BackgroundTransparency = 1
	timerLbl.Font = Enum.Font.FredokaOne
	timerLbl.TextSize = 15
	timerLbl.TextColor3 = AnimeTheme.Colors.TextGold
	timerLbl.Text = "25:00"
	timerLbl.ZIndex = 23
	timerLbl.Parent = timerBox
	AnimeTheme.ApplyTextConstraint(timerLbl, 10, 15)
	AnimeTheme.ApplyTextStroke(timerLbl, 1.5)

	AnimeTheme.CreateJuicyButton({
		Parent = bar,
		Name = "LeaveDungeonBtn",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(82, 32),
		Text = "LEAVE",
		TextSize = 13,
		LightColor = AnimeTheme.Colors.ActionRed.Light,
		DarkColor = AnimeTheme.Colors.ActionRed.Dark,
		ZIndex = 22,
		OnClick = function()
			if dungeonLeaveBusy then
				return
			end
			dungeonLeaveBusy = true
			playSFX("Button")
			task.spawn(function()
				local ok, res = pcall(function()
					return Remotes.GetFunction(Remotes.FunctionNames.DungeonAction):InvokeServer({
						Action = "LeaveDungeon",
					})
				end)
				dungeonLeaveBusy = false
				if ok and type(res) == "table" and not res.Success and type(res.Message) == "string" then
					UIComponents.ShowToast(res.Message, "Warning")
				end
			end)
		end,
	})

	dungeonBar = bar
	dungeonModeLabel = modeLbl
	dungeonDetailLabel = detailLbl
	dungeonTimerLabel = timerLbl
end

local function onDungeonStateSync(payload: any)
	if type(payload) ~= "table" then
		return
	end

	local mode = tostring(payload.Mode or "OpenWorld")
	local status = tostring(payload.Status or "")

	if (mode == "Trial" or mode == "Raid") and status == "InProgress" then
		dungeonModeActive = true
		dungeonTimeLeft = math.max(0, tonumber(payload.TimeLeft) or 0)
		dungeonLastSyncClock = os.clock()

		if dungeonBar then
			dungeonBar.Visible = true
		end
		if dungeonTimerLabel then
			dungeonTimerLabel.Text = formatMMSS(dungeonTimeLeft)
		end

		local allKO = payload.AllUnitsKnockedOut == true
		local reviveIn = math.max(0, math.ceil(tonumber(payload.NextUnitReviveIn) or 0))

		if mode == "Trial" then
			if dungeonFrameImg then
				dungeonFrameImg.ImageColor3 = AnimeTheme.Colors.Profile.Neon
			end
			if dungeonModeLabel then
				dungeonModeLabel.Text = string.format("TRIAL | WAVE %d", math.max(1, tonumber(payload.Wave) or 1))
				dungeonModeLabel.TextColor3 = AnimeTheme.Colors.Profile.Light
			end
			if dungeonDetailLabel then
				if allKO then
					dungeonDetailLabel.Text = string.format("ALL KO! Revive in %ds", reviveIn)
					dungeonDetailLabel.TextColor3 = AnimeTheme.Colors.TextRed
				else
					local remaining = math.max(0, tonumber(payload.EnemiesRemaining) or 0)
					local shardsEarned = math.max(0, tonumber(payload.TotalShardsEarned) or 0)
					dungeonDetailLabel.Text = string.format("Enemies: %d | +%s Shards", remaining, AnimeTheme.FormatCompact(shardsEarned))
					dungeonDetailLabel.TextColor3 = AnimeTheme.Colors.TextSecondary
				end
			end
		else
			if dungeonFrameImg then
				dungeonFrameImg.ImageColor3 = AnimeTheme.Colors.Raid.Neon
			end
			if dungeonModeLabel then
				local diff = tostring(payload.Difficulty or "Normal")
				local bossName = tostring(payload.BossName or "Raid Boss")
				dungeonModeLabel.Text = string.format("RAID [%s] | %s", string.upper(diff), bossName)
				dungeonModeLabel.TextColor3 = AnimeTheme.Colors.Raid.Light
			end
			if dungeonDetailLabel then
				if allKO then
					dungeonDetailLabel.Text = string.format("ALL KO! Revive in %ds", reviveIn)
					dungeonDetailLabel.TextColor3 = AnimeTheme.Colors.TextRed
				else
					local hp = math.max(0, tonumber(payload.BossHP) or 0)
					local maxHP = math.max(1, tonumber(payload.BossMaxHP) or 1)
					local members = math.max(1, tonumber(payload.MemberCount) or 1)
					dungeonDetailLabel.Text = string.format(
						"Boss HP: %s / %s | Squads: %d",
						AnimeTheme.FormatCompact(hp),
						AnimeTheme.FormatCompact(maxHP),
						members
					)
					dungeonDetailLabel.TextColor3 = AnimeTheme.Colors.TextSecondary
				end
			end
		end
		return
	end

	dungeonModeActive = false
	if dungeonBar then
		dungeonBar.Visible = false
	end

	if status == "Victory" and type(payload.Rewards) == "table" then
		local r = payload.Rewards
		local shards = tonumber(r.RaidShards) or 0
		local matAmt = tonumber(r.EvoMaterialAmount) or 0
		local matId = tostring(r.EvoMaterialId or "Material")
		local extra = if type(r.HammerId) == "string" and (tonumber(r.HammerAmount) or 0) > 0
			then string.format(" + %dx %s", tonumber(r.HammerAmount) or 1, r.HammerId)
			else ""
		playSFX("Victory")
		UIComponents.ShowToast(
			string.format("Raid Victory! +%d Raid Shards, +%dx %s%s", shards, matAmt, matId, extra),
			"Success"
		)
	elseif status == "Timeout" then
		UIComponents.ShowToast("Dungeon time expired! Returned to Lobby.", "Warning")
	elseif status == "Removed" then
		UIComponents.ShowToast("Returned from Raid room.", "Info")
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
	local yOffset = if dungeonModeActive then 112 else 58

	local banner = AnimeTheme.CreateInnerCard(
		parent,
		UDim2.fromOffset(520, 46),
		UDim2.new(1.5, 0, 0, yOffset),
		raritySpec.Main,
		24,
		Vector2.new(0.5, 0)
	)
	banner.Name = "GlobalSummonBanner"

	local pSlot = AnimeTheme.CreateSlotCard(
		banner,
		UDim2.fromOffset(36, 36),
		UDim2.new(0, 6, 0.5, -18),
		raritySpec.Main,
		25,
		raritySpec.Bg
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
	textLbl.Font = Enum.Font.FredokaOne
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
	AnimeTheme.ApplyTextStroke(textLbl, 1.8)

	local sweep = AnimeTheme.AttachGlowSweep(banner, UDim.new(0.12, 0), 27)
	local slideIn = TweenService:Create(
		banner,
		TweenInfo.new(0.40, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, yOffset) }
	)
	slideIn.Completed:Connect(function()
		sweep()
	end)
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

local function onCombatStateSync(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local remaining = payload.CommanderCooldownRemaining
	if type(remaining) == "number" then
		if remaining > 0.05 then
			cooldownReadyAt = os.clock() + remaining
			local cfg = (GameConfig.CommanderSkills :: { [string]: any })[equippedSkillId]
			local defaultCd = if cfg and type(cfg.CooldownSeconds) == "number" then cfg.CooldownSeconds else 35
			cooldownDuration = math.max(cooldownDuration, defaultCd, remaining)
		elseif (os.clock() - lastLocalSkillCastClock) > 0.5 then
			cooldownReadyAt = 0
		end
		updateSkillCooldownVisual()
	end
end

local function applyProfile(profile: Types.PlayerProfileData)
	local gold = if profile.Currencies and type(profile.Currencies.Gold) == "number" then profile.Currencies.Gold else 0
	setCoinTarget(gold)

	if achievementDot then
		local claimable = hasClaimableAchievement(profile)
		achievementDot.Visible = claimable
		AnimeTheme.AttachBreathingCTA(achievementDot, claimable)
	end

	hasTeleportPass = (profile.OwnedGamepasses ~= nil and profile.OwnedGamepasses["GP_FastTeleportVIP"] == true)
	if teleportBtn then
		teleportBtn.Visible = hasTeleportPass
	end

	hasAutoClickPass = (profile.OwnedGamepasses ~= nil and profile.OwnedGamepasses["GP_AutoClick"] == true)
	if not hasAutoClickPass and autoClickEnabled then
		autoClickEnabled = false
	end
	if autoClickHandle then
		autoClickHandle.Button.Visible = hasAutoClickPass
	end
	if bottomRightActions then
		bottomRightActions.Size = UDim2.fromOffset(if hasAutoClickPass then 190 else 124, 58)
	end
	updateAutoClickVisual()

	if profile.EquippedCommanderSkill and COMMANDER_SKILL_BY_ID[profile.EquippedCommanderSkill] then
		equippedSkillId = profile.EquippedCommanderSkill
		local cfg = (GameConfig.CommanderSkills :: { [string]: any })[equippedSkillId]
		if cfg and type(cfg.CooldownSeconds) == "number" then
			cooldownDuration = cfg.CooldownSeconds
		end
	end
	updateSkillVisuals()
end

-- ============================================================================
-- 5. LIFECYCLE & PC HOTKEYS (F, U, I, J, Esc, E, Q)
-- ============================================================================
function HUDAndSidebarUI.Init(controllers: any)
	if initialized then
		return
	end
	initialized = true
	controllersRef = controllers

	UIComponents.GetRootGui()
	local hudLayer = UIComponents.GetHUDLayer()
	local currencyLayer = UIComponents.GetCurrencyLayer()

	buildTopCoinPill(currencyLayer)
	buildLeftHud(hudLayer)
	buildRightHud(hudLayer)
	buildBottomRightActions(hudLayer)
	buildDungeonBar(hudLayer)

	UIComponents.OnModalStateChanged(function(activeModalId: string?)
		local hasModal = activeModalId ~= nil
		if bottomRightActions then
			bottomRightActions.Visible = not hasModal
		end
	end)
end

function HUDAndSidebarUI.Start()
	if started then
		return
	end
	started = true

	UIComponents.EnsureProfileSyncStarted()
	UIComponents.OnProfileChanged(applyProfile)

	Remotes.GetEvent(Remotes.EventNames.CombatStateSync).OnClientEvent:Connect(onCombatStateSync)
	Remotes.GetEvent(Remotes.EventNames.DungeonStateSync).OnClientEvent:Connect(onDungeonStateSync)
	Remotes.GetEvent(Remotes.EventNames.GlobalSummonAnnounce).OnClientEvent:Connect(onGlobalSummonAnnounce)

	local existingProfile = UIComponents.GetProfile()
	if existingProfile then
		applyProfile(existingProfile)
	end

	localPlayer:GetAttributeChangedSignal("IsSprinting"):Connect(updateSprintVisual)
	updateSprintVisual()

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if UIComponents.GetActiveModal() == nil then
				local targetUID = raycastEnemyUIDAtScreenPos(Vector2.new(input.Position.X, input.Position.Y))
				tryFireClickAttack({
					TargetEnemyUID = targetUID,
					ClearIfEmpty = true,
					AutoClickEnabled = autoClickEnabled and hasAutoClickPass,
				})
			end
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
		elseif kc == Enum.KeyCode.U then
			playSFX("Button")
			UIComponents.ToggleModal("Units")
		elseif kc == Enum.KeyCode.I then
			playSFX("Button")
			UIComponents.ToggleModal("Index")
		elseif kc == Enum.KeyCode.J then
			playSFX("Button")
			UIComponents.ToggleModal("Achievements")
		elseif kc == Enum.KeyCode.B then
			playSFX("Button")
			UIComponents.ToggleModal("Inventory")
		elseif kc == Enum.KeyCode.P then
			playSFX("Button")
			UIComponents.ToggleModal("Profile")
		elseif kc == Enum.KeyCode.T and hasTeleportPass then
			playSFX("Button")
			UIComponents.ToggleModal("Teleport")
		elseif kc == Enum.KeyCode.E then
			triggerCastCommanderSkill()
		elseif kc == Enum.KeyCode.Q then
			triggerToggleSprint()
		elseif kc == Enum.KeyCode.R and hasAutoClickPass then
			local eggPopup = UIComponents.GetHUDLayer():FindFirstChild("ProximityEggPopup")
			local isEggPromptOpen = eggPopup ~= nil and eggPopup:IsA("GuiObject") and eggPopup.Visible
			if not isEggPromptOpen then
				triggerToggleAutoClick()
			end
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

		updateSkillCooldownVisual()

		if dungeonModeActive and dungeonTimerLabel then
			local elapsed = now - dungeonLastSyncClock
			dungeonTimerLabel.Text = formatMMSS(math.max(0, dungeonTimeLeft - elapsed))
		end

		if localPlayer:GetAttribute("AutoSprintEnabled") == true and localPlayer:GetAttribute("IsSprinting") ~= true then
			if (now - lastAutoSprintTryClock) >= 1.2 then
				lastAutoSprintTryClock = now
				Remotes.GetEvent(Remotes.EventNames.ToggleSprint):FireServer()
			end
		end
	end)
end

return HUDAndSidebarUI
