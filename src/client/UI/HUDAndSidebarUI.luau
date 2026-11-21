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
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local UITheme = require(script.Parent.UITheme)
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

type MiniSquadSlotHandle = {
	Button: TextButton,
	PortraitClip: Frame,
	HPFill: Frame,
	ChargeFill: Frame,
	KOOverlay: Frame,
	LvLabel: TextLabel,
	RenderedKey: string,
	UnitGUID: string?,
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
local SPRINT_DEBOUNCE_SECONDS = 0.16

local HUDAndSidebarUI = {}

local localPlayer = Players.LocalPlayer
local controllersRef: any = nil
local initialized = false
local started = false

-- Persistent Coin Pill (Layer 5, ZIndex 100)
local coinPillFrame: Frame? = nil
local coinValueLabel: TextLabel? = nil
local coinDisplayValue = 0
local coinTargetValue = 0
local coinStartValue = 0
local coinTweenStartClock = 0
local coinTweenDuration = 0.35
local coinInitialized = false

-- Left Collapsible HUD
local leftHudAnchor: Frame? = nil
local collapseToggleBtn: TextButton? = nil
local collapseToggleStroke: UIStroke? = nil
local buttonsSlideContainer: Frame? = nil
local hudSlideTween: Tween? = nil
local isLeftHudCollapsed = false
local achievementDot: Frame? = nil
local dailyDot: Frame? = nil

-- Bottom-Right Action Squares (Auto, Skill, Sprint)
local bottomRightActions: Frame? = nil
local autoClickBtn: TextButton? = nil
local autoClickStroke: UIStroke? = nil
local autoClickEnabled = false
local autoClickLastClock = 0

local skillBtn: TextButton? = nil
local skillOuterStroke: UIStroke? = nil
local skillTagBadge: TextLabel? = nil
local skillCooldownOverlay: Frame? = nil
local skillCooldownLabel: TextLabel? = nil
local skillSelectorPopover: Frame? = nil
local skillSelectorOpen = false

local sprintBtn: TextButton? = nil
local sprintOuterStroke: UIStroke? = nil
local sprintLabel: TextLabel? = nil

-- Bottom-Center Active Squad Mini-Dock
local squadMiniDock: Frame? = nil
local squadPowerLabel: TextLabel? = nil
local squadEmptyHintLabel: TextLabel? = nil
local miniSquadSlots: { MiniSquadSlotHandle } = {}
local latestCombatUnits: { [string]: Types.UnitCombatRuntimeState } = {}

-- Dungeon Top Bar
local dungeonBar: Frame? = nil
local dungeonModeLabel: TextLabel? = nil
local dungeonTimerLabel: TextLabel? = nil
local dungeonDetailLabel: TextLabel? = nil
local dungeonStroke: UIStroke? = nil
local dungeonLeaveBusy = false
local dungeonModeActive = false
local dungeonTimeLeft = 0
local dungeonLastSyncClock = 0

-- Global Summon Announcements
local announceQueue: { SummonAnnouncePayload } = {}
local announceRunning = false

-- Combat & Profile State
local currentProfile: Types.PlayerProfileData? = nil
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

local function hasClaimableDaily(profile: Types.PlayerProfileData): boolean
	local daily = profile.DailyTracking
	if not daily then
		return false
	end
	if daily.ClaimedDailyLoginToday == false then
		return true
	end
	local onlineSecs = daily.OnlineSecondsToday or 0
	local claimedOnline = daily.ClaimedOnlineRewardsToday or {}
	for i, milestone in ipairs(GameConfig.Retention.OnlineMilestones) do
		if onlineSecs >= milestone.Seconds and claimedOnline[i] ~= true then
			return true
		end
	end
	return false
end

-- ============================================================================
-- 1. TOP COIN PILL (ZINDEX 100 - COINS ONLY + NUMBER ROLL)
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
	pill.Size = UDim2.fromOffset(172, 34)
	pill.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	pill.BackgroundTransparency = 0.03
	pill.ZIndex = 100
	pill.Parent = parent

	AnimeTheme.AddCorner(pill, UDim.new(1, 0))
	AnimeTheme.AddStroke(pill, 2.2, AnimeTheme.Colors.Units.Neon, 0)

	local glow = Instance.new("Frame")
	glow.Name = "GlowHalo"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.new(1, 6, 1, 6)
	glow.BackgroundTransparency = 1
	glow.ZIndex = 99
	glow.Parent = pill
	AnimeTheme.AddCorner(glow, UDim.new(1, 0))
	AnimeTheme.AddStroke(glow, 3.0, AnimeTheme.Colors.Units.Neon, 0.78)

	local iconHolder = Instance.new("Frame")
	iconHolder.Name = "CoinIconHolder"
	iconHolder.AnchorPoint = Vector2.new(0, 0.5)
	iconHolder.Position = UDim2.new(0, 7, 0.5, 0)
	iconHolder.Size = UDim2.fromOffset(24, 24)
	iconHolder.BackgroundTransparency = 1
	iconHolder.ZIndex = 101
	iconHolder.Parent = pill
	AnimeIcons.DrawGoldCoin(iconHolder)

	local valLbl = Instance.new("TextLabel")
	valLbl.Name = "CoinValueLabel"
	valLbl.Position = UDim2.fromOffset(36, 0)
	valLbl.Size = UDim2.new(1, -46, 1, 0)
	valLbl.BackgroundTransparency = 1
	valLbl.Font = Enum.Font.FredokaOne
	valLbl.TextSize = 16
	valLbl.TextXAlignment = Enum.TextXAlignment.Right
	valLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	valLbl.Text = "0"
	valLbl.TextTruncate = Enum.TextTruncate.AtEnd
	valLbl.ZIndex = 102
	valLbl.Parent = pill
	AnimeTheme.ApplyTextStroke(valLbl, 1.8)

	coinPillFrame = pill
	coinValueLabel = valLbl
end

-- ============================================================================
-- 2. LEFT HUD ANCHOR (COLLAPSIBLE WITHOUT EVER MUTATING CHILD VISIBLE/SIZE)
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

	if collapseToggleBtn then
		collapseToggleBtn.Text = if collapsed then ">" else "<"
	end
	if collapseToggleStroke then
		collapseToggleStroke.Color = if collapsed
			then AnimeTheme.Colors.Settings.Neon
			else AnimeTheme.Colors.Achievements.Neon
	end
end

local function createNotificationDot(parent: Instance, name: string, zIndex: number): Frame
	local dot = Instance.new("Frame")
	dot.Name = name
	dot.AnchorPoint = Vector2.new(1, 0)
	dot.Position = UDim2.new(1, 3, 0, -3)
	dot.Size = UDim2.fromOffset(13, 13)
	dot.BackgroundColor3 = Color3.fromHex("#EF4444")
	dot.Visible = false
	dot.ZIndex = zIndex
	dot.Parent = parent
	AnimeTheme.AddCorner(dot, UDim.new(1, 0))
	AnimeTheme.AddStroke(dot, 1.8, Color3.new(1, 1, 1), 0)
	return dot
end

local function createCompactUtilPill(
	parent: Instance,
	name: string,
	pos: UDim2,
	labelText: string,
	hotkey: string,
	neonColor: Color3,
	tintBg: Color3,
	iconBuilder: (Frame) -> (),
	onClick: () -> ()
): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.BackgroundTransparency = 1
	btn.Position = pos
	btn.Size = UDim2.fromOffset(64, 34)
	btn.ZIndex = 15
	btn.Parent = parent

	local outer, inner = AnimeTheme.CreateDoubleNeonFrame(btn, UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0), neonColor, tintBg, 9, 15)

	local iconHolder = Instance.new("Frame")
	iconHolder.Name = "IconHolder"
	iconHolder.AnchorPoint = Vector2.new(0, 0.5)
	iconHolder.Position = UDim2.new(0, 5, 0.5, 0)
	iconHolder.Size = UDim2.fromOffset(18, 18)
	iconHolder.BackgroundTransparency = 1
	iconHolder.ZIndex = 18
	iconHolder.Parent = inner
	iconBuilder(iconHolder)

	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.fromOffset(25, 0)
	lbl.Size = UDim2.new(1, -27, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = AnimeTheme.Colors.TextPrimary
	lbl.Text = labelText
	lbl.ZIndex = 19
	lbl.Parent = inner
	AnimeTheme.ApplyTextStroke(lbl, 1.5)

	local hk = Instance.new("TextLabel")
	hk.Name = "HotkeyBadge"
	hk.Position = UDim2.fromOffset(-4, -4)
	hk.Size = UDim2.fromOffset(15, 15)
	hk.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	hk.Font = Enum.Font.GothamBold
	hk.TextSize = 9
	hk.TextColor3 = AnimeTheme.Colors.TextPrimary
	hk.Text = hotkey
	hk.ZIndex = 22
	hk.Parent = btn
	AnimeTheme.AddCorner(hk, UDim.new(1, 0))
	AnimeTheme.AddStroke(hk, 1.2, AnimeTheme.Colors.MutedBorder, 0)

	btn.MouseButton1Click:Connect(function()
		outer.Position = UDim2.fromOffset(0, 1)
		task.delay(0.08, function()
			if outer and outer.Parent then
				outer.Position = UDim2.fromOffset(0, 0)
			end
		end)
		onClick()
	end)

	return btn
end

local function buildLeftHud(parent: Instance)
	local anchor = Instance.new("Frame")
	anchor.Name = "LeftHudAnchor"
	anchor.AnchorPoint = Vector2.new(0, 0.5)
	anchor.Position = UDim2.new(0, 14, 0.46, 0)
	anchor.Size = UDim2.fromOffset(145, 280)
	anchor.BackgroundTransparency = 1
	anchor.ClipsDescendants = false
	anchor.ZIndex = 15
	anchor.Parent = parent
	leftHudAnchor = anchor

	-- CollapseToggleBtn sits DIRECTLY on LeftHudAnchor outside ButtonsSlideContainer
	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name = "CollapseToggleBtn"
	toggleBtn.Position = UDim2.fromOffset(0, 0)
	toggleBtn.Size = UDim2.fromOffset(28, 26)
	toggleBtn.BackgroundColor3 = AnimeTheme.Colors.PanelBg
	toggleBtn.AutoButtonColor = false
	toggleBtn.Font = Enum.Font.FredokaOne
	toggleBtn.TextSize = 15
	toggleBtn.TextColor3 = AnimeTheme.Colors.TextPrimary
	toggleBtn.Text = "<"
	toggleBtn.ZIndex = 25
	toggleBtn.Parent = anchor
	AnimeTheme.AddCorner(toggleBtn, UDim.new(0, 7))
	local tStroke = AnimeTheme.AddStroke(toggleBtn, 1.8, AnimeTheme.Colors.Achievements.Neon, 0)
	AnimeTheme.ApplyTextStroke(toggleBtn, 1.6)
	collapseToggleBtn = toggleBtn
	collapseToggleStroke = tStroke

	toggleBtn.MouseButton1Click:Connect(function()
		playSFX("Button")
		SetLeftHudCollapsed(not isLeftHudCollapsed)
	end)

	-- Static-coordinate slide container (NEVER attach UIListLayout or UIGridLayout here!)
	local slide = Instance.new("Frame")
	slide.Name = "ButtonsSlideContainer"
	slide.Position = UDim2.fromOffset(0, 32)
	slide.Size = UDim2.fromOffset(138, 246)
	slide.BackgroundTransparency = 1
	slide.ClipsDescendants = false
	slide.ZIndex = 15
	slide.Parent = anchor
	buttonsSlideContainer = slide

	-- Row 0: Pink Neon Store Banner (136x42)
	AnimeTheme.CreateStoreBannerButton({
		Parent = slide,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(136, 42),
		Hotkey = "F",
		IconBuilder = AnimeIcons.DrawStoreBasket,
		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Store")
		end,
	})

	-- Row 1-2: 2x2 Square Neon Grid (Units, Index, Achieve, Settings)
	AnimeTheme.CreateSquareNeonHudButton({
		Parent = slide,
		Name = "HudBtn_Units",
		Position = UDim2.fromOffset(0, 50),
		SizePx = 64,
		LabelText = "Units",
		Hotkey = "U",
		NeonColor = AnimeTheme.Colors.Units.Neon,
		TintBg = AnimeTheme.Colors.Units.TintBg,
		IconBuilder = AnimeIcons.DrawUnitsStar,
		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Units")
		end,
	})

	AnimeTheme.CreateSquareNeonHudButton({
		Parent = slide,
		Name = "HudBtn_Index",
		Position = UDim2.fromOffset(72, 50),
		SizePx = 64,
		LabelText = "Index",
		Hotkey = "I",
		NeonColor = AnimeTheme.Colors.Equipment.Neon,
		TintBg = AnimeTheme.Colors.Equipment.TintBg,
		IconBuilder = AnimeIcons.DrawIndexBook,
		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Index")
		end,
	})

	local achieveBtn = AnimeTheme.CreateSquareNeonHudButton({
		Parent = slide,
		Name = "HudBtn_Achieve",
		Position = UDim2.fromOffset(0, 122),
		SizePx = 64,
		LabelText = "Achieve",
		Hotkey = "J",
		NeonColor = AnimeTheme.Colors.Achievements.Neon,
		TintBg = AnimeTheme.Colors.Achievements.TintBg,
		IconBuilder = AnimeIcons.DrawAchieveScroll,
		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Achievements")
		end,
	})
	achievementDot = createNotificationDot(achieveBtn, "AchieveRedDot", 24)

	AnimeTheme.CreateSquareNeonHudButton({
		Parent = slide,
		Name = "HudBtn_Settings",
		Position = UDim2.fromOffset(72, 122),
		SizePx = 64,
		LabelText = "Settings",
		Hotkey = nil,
		NeonColor = AnimeTheme.Colors.Settings.Neon,
		TintBg = AnimeTheme.Colors.Settings.TintBg,
		IconBuilder = AnimeIcons.DrawGear,
		OnClick = function()
			playSFX("Button")
			UIComponents.ToggleModal("Settings")
		end,
	})

	-- Row 3: Simulator Quick-Access Pills (Worlds Teleport & Daily/Online Gifts)
	createCompactUtilPill(
		slide,
		"HudBtn_Worlds",
		UDim2.fromOffset(0, 206),
		"Worlds",
		"T",
		AnimeTheme.Colors.Teleport.Neon,
		AnimeTheme.Colors.Teleport.TintBg,
		AnimeIcons.DrawTeleportPortal,
		function()
			playSFX("Button")
			UIComponents.ToggleModal("Teleport")
		end
	)

	local giftsBtn = createCompactUtilPill(
		slide,
		"HudBtn_Gifts",
		UDim2.fromOffset(72, 206),
		"Gifts",
		"G",
		AnimeTheme.Colors.Daily.Neon,
		AnimeTheme.Colors.Daily.TintBg,
		AnimeIcons.DrawGiftBox,
		function()
			playSFX("Button")
			UIComponents.ToggleModal("Daily")
		end
	)
	dailyDot = createNotificationDot(giftsBtn, "GiftsRedDot", 24)
end

-- ============================================================================
-- 3. COMBAT ACTIONS: AUTO-CLICK, COMMANDER SKILL + SWITCHER, SPRINT
-- ============================================================================
local function tryFireClickAttack(targetEnemyUID: string?)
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
	Remotes.GetEvent(Remotes.EventNames.PlayerClickAttack):FireServer(targetEnemyUID)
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

local function findNearestEnemyUID(): string?
	local enemiesFolder = Workspace:FindFirstChild("ClientEnemyVisuals")
	local char = localPlayer.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not enemiesFolder or not hrp or not hrp:IsA("BasePart") then
		return nil
	end

	local bestUID: string? = nil
	local bestDist = 80
	for _, model in ipairs(enemiesFolder:GetChildren()) do
		if model:IsA("Model") and string.sub(model.Name, 1, 6) == "Enemy_" then
			local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
			if root and root:IsA("BasePart") then
				local d = (root.Position - hrp.Position).Magnitude
				if d < bestDist then
					bestDist = d
					bestUID = string.sub(model.Name, 7)
				end
			end
		end
	end
	return bestUID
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

local function updateAutoClickVisual()
	if autoClickStroke then
		autoClickStroke.Color = if autoClickEnabled
			then AnimeTheme.Colors.Units.Neon
			else AnimeTheme.Colors.Equipment.Neon
	end
	if autoClickBtn then
		local lbl = autoClickBtn:FindFirstChild("Label")
		if lbl and lbl:IsA("TextLabel") then
			lbl.Text = if autoClickEnabled then "Auto: ON" else "Auto"
			lbl.TextColor3 = if autoClickEnabled then AnimeTheme.Colors.TextGold else AnimeTheme.Colors.TextPrimary
		end
	end
end

local function toggleAutoClick()
	autoClickEnabled = not autoClickEnabled
	playSFX("Button")
	updateAutoClickVisual()
	UIComponents.ShowToast(
		if autoClickEnabled then "Auto-Click enabled!" else "Auto-Click paused.",
		if autoClickEnabled then "Success" else "Info"
	)
end

local function updateSprintVisual()
	local isSprinting = localPlayer:GetAttribute("IsSprinting") == true
	if sprintOuterStroke then
		sprintOuterStroke.Color = if isSprinting
			then AnimeTheme.Colors.Units.Neon
			else AnimeTheme.Colors.Settings.Neon
	end
	if sprintLabel then
		sprintLabel.Text = if isSprinting then "Sprint *" else "Sprint"
		sprintLabel.TextColor3 = if isSprinting then AnimeTheme.Colors.TextGold else AnimeTheme.Colors.TextPrimary
	end
end

local function updateSkillSelectorVisuals()
	local vis = COMMANDER_SKILL_BY_ID[equippedSkillId] or COMMANDER_SKILL_LIST[1]
	if skillOuterStroke then
		skillOuterStroke.Color = vis.NeonColor
	end
	if skillTagBadge then
		skillTagBadge.Text = vis.ShortTag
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

local function toggleSkillSelectorPopover(forceState: boolean?)
	if forceState ~= nil then
		skillSelectorOpen = forceState
	else
		skillSelectorOpen = not skillSelectorOpen
	end
	if skillSelectorPopover then
		skillSelectorPopover.Visible = skillSelectorOpen
	end
end

local function buildBottomRightActions(parent: Instance)
	local container = Instance.new("Frame")
	container.Name = "BottomRightActions"
	container.AnchorPoint = Vector2.new(1, 1)
	container.Position = UDim2.new(1, -16, 1, -16)
	container.Size = UDim2.fromOffset(192, 62)
	container.BackgroundTransparency = 1
	container.ClipsDescendants = false
	container.ZIndex = 15
	container.Parent = parent
	bottomRightActions = container

	-- 1. Auto-Click Quick Action [R]
	local aBtn = AnimeTheme.CreateSquareNeonHudButton({
		Parent = container,
		Name = "AutoClickButton",
		Position = UDim2.fromOffset(0, 0),
		SizePx = 56,
		LabelText = "Auto",
		Hotkey = "R",
		NeonColor = AnimeTheme.Colors.Equipment.Neon,
		TintBg = AnimeTheme.Colors.Equipment.TintBg,
		IconBuilder = AnimeIcons.DrawAutoClick,
		OnClick = toggleAutoClick,
	})
	autoClickBtn = aBtn
	local aOuter = aBtn:FindFirstChildOfClass("Frame")
	if aOuter then
		autoClickStroke = aOuter:FindFirstChildOfClass("UIStroke")
	end

	-- 2. Commander Skill [E] + Cooldown Overlay + Skill Switcher
	local skBtn = AnimeTheme.CreateSquareNeonHudButton({
		Parent = container,
		Name = "SkillButton",
		Position = UDim2.fromOffset(66, 0),
		SizePx = 56,
		LabelText = "Skill",
		Hotkey = "E",
		NeonColor = AnimeTheme.Colors.Achievements.Neon,
		TintBg = AnimeTheme.Colors.Achievements.TintBg,
		IconBuilder = AnimeIcons.DrawSkillBurst,
		OnClick = triggerCastCommanderSkill,
	})
	skillBtn = skBtn

	local skOuter = skBtn:FindFirstChildOfClass("Frame")
	if skOuter then
		skillOuterStroke = skOuter:FindFirstChildOfClass("UIStroke")
	end

	local cdOverlay = Instance.new("Frame")
	cdOverlay.Name = "CooldownOverlay"
	cdOverlay.AnchorPoint = Vector2.new(0, 1)
	cdOverlay.Position = UDim2.fromScale(0, 1)
	cdOverlay.Size = UDim2.fromScale(1, 0)
	cdOverlay.BackgroundColor3 = Color3.fromHex("#04060A")
	cdOverlay.BackgroundTransparency = 0.25
	cdOverlay.Visible = false
	cdOverlay.ZIndex = 20
	cdOverlay.Parent = skBtn
	AnimeTheme.AddCorner(cdOverlay, UDim.new(0, 12))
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
	cdLbl.Parent = skBtn
	AnimeTheme.ApplyTextStroke(cdLbl, 2.0)
	skillCooldownLabel = cdLbl

	-- Mini tag badge showing HEAL/RAGE/STUN; clicking switches skills
	local switchPill = Instance.new("TextButton")
	switchPill.Name = "SkillSwitchPill"
	switchPill.AnchorPoint = Vector2.new(0.5, 0)
	switchPill.Position = UDim2.new(0.5, 0, 0, -16)
	switchPill.Size = UDim2.fromOffset(48, 16)
	switchPill.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	switchPill.AutoButtonColor = false
	switchPill.Font = Enum.Font.GothamBold
	switchPill.TextSize = 9
	switchPill.TextColor3 = AnimeTheme.Colors.TextGold
	switchPill.Text = "HEAL"
	switchPill.ZIndex = 24
	switchPill.Parent = skBtn
	AnimeTheme.AddCorner(switchPill, UDim.new(1, 0))
	AnimeTheme.AddStroke(switchPill, 1.4, AnimeTheme.Colors.Achievements.Neon, 0)
	skillTagBadge = switchPill
	switchPill.MouseButton1Click:Connect(function()
		playSFX("Button")
		toggleSkillSelectorPopover(nil)
	end)

	-- Popover menu above Skill button
	local pop = Instance.new("Frame")
	pop.Name = "SkillSelectorPopover"
	pop.AnchorPoint = Vector2.new(0.5, 1)
	pop.Position = UDim2.new(0.5, 0, 0, -22)
	pop.Size = UDim2.fromOffset(156, 118)
	pop.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	pop.Visible = false
	pop.ZIndex = 28
	pop.Parent = skBtn
	AnimeTheme.AddCorner(pop, UDim.new(0, 10))
	AnimeTheme.AddStroke(pop, 2.0, AnimeTheme.Colors.Achievements.Neon, 0)
	skillSelectorPopover = pop

	local popLayout = Instance.new("UIListLayout")
	popLayout.FillDirection = Enum.FillDirection.Vertical
	popLayout.Padding = UDim.new(0, 5)
	popLayout.SortOrder = Enum.SortOrder.LayoutOrder
	popLayout.Parent = pop

	local popPad = Instance.new("UIPadding")
	popPad.PaddingTop = UDim.new(0, 7)
	popPad.PaddingLeft = UDim.new(0, 7)
	popPad.PaddingRight = UDim.new(0, 7)
	popPad.Parent = pop

	for idx, skVis in ipairs(COMMANDER_SKILL_LIST) do
		AnimeTheme.CreateJuicyButton({
			Parent = pop,
			Name = "Select_" .. skVis.Id,
			Size = UDim2.new(1, 0, 0, 30),
			Text = skVis.Title,
			TextSize = 12,
			LightColor = skVis.NeonColor,
			DarkColor = AnimeTheme.Colors.PanelBg,
			LayoutOrder = idx,
			ZIndex = 29,
			OnClick = function()
				toggleSkillSelectorPopover(false)
				playSFX("Button")
				task.spawn(function()
					local ok, res = pcall(function()
						return Remotes.GetFunction(Remotes.FunctionNames.SelectCommanderSkill):InvokeServer(skVis.Id)
					end)
					if ok and type(res) == "table" and res.Success then
						equippedSkillId = skVis.Id
						local cfg = (GameConfig.CommanderSkills :: { [string]: any })[skVis.Id]
						if cfg and type(cfg.CooldownSeconds) == "number" then
							cooldownDuration = cfg.CooldownSeconds
						end
						updateSkillSelectorVisuals()
						UIComponents.ShowToast("Selected Skill: " .. skVis.Title, "Success")
					elseif ok and type(res) == "table" and type(res.Message) == "string" then
						UIComponents.ShowToast(res.Message, "Warning")
					end
				end)
			end,
		})
	end

	-- 3. Sprint [Q]
	local spBtn = AnimeTheme.CreateSquareNeonHudButton({
		Parent = container,
		Name = "SprintButton",
		Position = UDim2.fromOffset(132, 0),
		SizePx = 56,
		LabelText = "Sprint",
		Hotkey = "Q",
		NeonColor = AnimeTheme.Colors.Settings.Neon,
		TintBg = AnimeTheme.Colors.Settings.TintBg,
		IconBuilder = AnimeIcons.DrawSprintBolt,
		OnClick = triggerToggleSprint,
	})
	sprintBtn = spBtn
	local spOuter = spBtn:FindFirstChildOfClass("Frame")
	if spOuter then
		sprintOuterStroke = spOuter:FindFirstChildOfClass("UIStroke")
	end
	sprintLabel = spBtn:FindFirstChild("Label") :: TextLabel?
end

-- ============================================================================
-- 4. BOTTOM-CENTER ACTIVE SQUAD MINI-DOCK + TOTAL POWER SCORE
-- ============================================================================
local function clearChildren(parent: Instance)
	for _, c in ipairs(parent:GetChildren()) do
		c:Destroy()
	end
end

local function refreshSquadMiniDock(profile: Types.PlayerProfileData?)
	if not squadMiniDock or not squadPowerLabel then
		return
	end
	if not profile then
		squadPowerLabel.Text = "PWR: 0"
		if squadEmptyHintLabel then
			squadEmptyHintLabel.Visible = true
		end
		for _, slot in ipairs(miniSquadSlots) do
			slot.Button.Visible = false
		end
		return
	end

	local power = StatCalculator.CalculateSquadTotalPower(profile)
	squadPowerLabel.Text = "PWR: " .. AnimeTheme.FormatCompact(power)

	local squad = profile.ActiveSquad or {}
	if squadEmptyHintLabel then
		squadEmptyHintLabel.Visible = (#squad == 0)
	end
	for i, slot in ipairs(miniSquadSlots) do
		local guid = squad[i]
		local unit = if guid and profile.Units then profile.Units[guid] else nil
		if unit then
			slot.Button.Visible = true
			slot.UnitGUID = guid
			slot.LvLabel.Text = "Lv." .. tostring(unit.Level)

			local renderKey = unit.UnitId .. "|" .. tostring(unit.Potential)
			if slot.RenderedKey ~= renderKey then
				slot.RenderedKey = renderKey
				clearChildren(slot.PortraitClip)
				PortraitAndIconRenderer.AttachUnitBustPortrait(slot.PortraitClip, unit.UnitId, false)
			end

			local rt = latestCombatUnits[guid]
			if rt then
				local hpFrac = if rt.MaxHP > 0 then math.clamp(rt.CurrentHP / rt.MaxHP, 0, 1) else 1
				slot.HPFill.Size = UDim2.fromScale(hpFrac, 1)
				local def = GameConfig.Units[unit.UnitId]
				local reqClicks = if def and def.SkillClicksRequired > 0 then def.SkillClicksRequired else 15
				local chargeFrac = math.clamp((rt.ClickCharge or 0) / reqClicks, 0, 1)
				slot.ChargeFill.Size = UDim2.fromScale(chargeFrac, 1)
				slot.KOOverlay.Visible = rt.IsKnockedOut == true
			else
				slot.HPFill.Size = UDim2.fromScale(1, 1)
				slot.ChargeFill.Size = UDim2.fromScale(0, 1)
				slot.KOOverlay.Visible = false
			end
		else
			slot.Button.Visible = false
			slot.UnitGUID = nil
		end
	end
end

local function buildSquadMiniDock(parent: Instance)
	local dock = Instance.new("Frame")
	dock.Name = "SquadMiniDock"
	dock.AnchorPoint = Vector2.new(0.5, 1)
	dock.Position = UDim2.new(0.5, 0, 1, -12)
	dock.Size = UDim2.fromOffset(270, 56)
	dock.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	dock.BackgroundTransparency = 0.08
	dock.ZIndex = 14
	dock.Parent = parent
	AnimeTheme.AddCorner(dock, UDim.new(0, 12))
	AnimeTheme.AddStroke(dock, 1.8, AnimeTheme.Colors.Divider, 0)
	squadMiniDock = dock

	-- Top Power Pill overlapping top border
	local pwrPill = Instance.new("Frame")
	pwrPill.Name = "PowerBadge"
	pwrPill.AnchorPoint = Vector2.new(0.5, 0.5)
	pwrPill.Position = UDim2.new(0.5, 0, 0, -2)
	pwrPill.Size = UDim2.fromOffset(118, 18)
	pwrPill.BackgroundColor3 = AnimeTheme.Colors.Units.TintBg
	pwrPill.ZIndex = 18
	pwrPill.Parent = dock
	AnimeTheme.AddCorner(pwrPill, UDim.new(1, 0))
	AnimeTheme.AddStroke(pwrPill, 1.5, AnimeTheme.Colors.Units.Neon, 0)

	local pwrLbl = Instance.new("TextLabel")
	pwrLbl.Size = UDim2.fromScale(1, 1)
	pwrLbl.BackgroundTransparency = 1
	pwrLbl.Font = Enum.Font.FredokaOne
	pwrLbl.TextSize = 11
	pwrLbl.TextColor3 = AnimeTheme.Colors.TextGold
	pwrLbl.Text = "PWR: 0"
	pwrLbl.ZIndex = 19
	pwrLbl.Parent = pwrPill
	AnimeTheme.ApplyTextStroke(pwrLbl, 1.5)
	squadPowerLabel = pwrLbl

	local row = Instance.new("Frame")
	row.Name = "SlotsRow"
	row.Position = UDim2.fromOffset(8, 10)
	row.Size = UDim2.new(1, -16, 1, -14)
	row.BackgroundTransparency = 1
	row.ZIndex = 15
	row.Parent = dock

	local emptyHint = Instance.new("TextLabel")
	emptyHint.Name = "EmptySquadHint"
	emptyHint.Position = UDim2.fromOffset(8, 14)
	emptyHint.Size = UDim2.new(1, -16, 1, -18)
	emptyHint.BackgroundTransparency = 1
	emptyHint.Font = Enum.Font.GothamBold
	emptyHint.TextSize = 12
	emptyHint.TextColor3 = AnimeTheme.Colors.TextSecondary
	emptyHint.Text = "Equip Units [U]"
	emptyHint.Visible = true
	emptyHint.ZIndex = 16
	emptyHint.Parent = dock
	squadEmptyHintLabel = emptyHint

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row

	for i = 1, 4 do
		local slotBtn = Instance.new("TextButton")
		slotBtn.Name = "MiniSlot_" .. tostring(i)
		slotBtn.LayoutOrder = i
		slotBtn.Text = ""
		slotBtn.AutoButtonColor = false
		slotBtn.Size = UDim2.fromOffset(44, 42)
		slotBtn.BackgroundColor3 = AnimeTheme.Colors.CardBg
		slotBtn.Visible = false
		slotBtn.ZIndex = 16
		slotBtn.Parent = row
		AnimeTheme.AddCorner(slotBtn, UDim.new(0, 8))
		AnimeTheme.AddStroke(slotBtn, 1.5, AnimeTheme.Colors.Units.Neon, 0.25)

		local clip = Instance.new("Frame")
		clip.Name = "PortraitClip"
		clip.Position = UDim2.fromOffset(2, 2)
		clip.Size = UDim2.new(1, -4, 1, -11)
		clip.ClipsDescendants = true
		clip.BackgroundTransparency = 1
		clip.ZIndex = 17
		clip.Parent = slotBtn

		local lvLbl = Instance.new("TextLabel")
		lvLbl.Position = UDim2.fromOffset(2, 1)
		lvLbl.Size = UDim2.fromOffset(30, 12)
		lvLbl.BackgroundTransparency = 1
		lvLbl.Font = Enum.Font.GothamBold
		lvLbl.TextSize = 8
		lvLbl.TextXAlignment = Enum.TextXAlignment.Left
		lvLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		lvLbl.Text = "Lv.1"
		lvLbl.ZIndex = 20
		lvLbl.Parent = slotBtn
		AnimeTheme.ApplyTextStroke(lvLbl, 1.2)

		local hpTrack = Instance.new("Frame")
		hpTrack.Position = UDim2.new(0, 3, 1, -8)
		hpTrack.Size = UDim2.new(1, -6, 0, 3)
		hpTrack.BackgroundColor3 = Color3.fromHex("#090C14")
		hpTrack.BorderSizePixel = 0
		hpTrack.ZIndex = 19
		hpTrack.Parent = slotBtn
		local hpFill = Instance.new("Frame")
		hpFill.Size = UDim2.fromScale(1, 1)
		hpFill.BackgroundColor3 = AnimeTheme.Colors.StatHP
		hpFill.BorderSizePixel = 0
		hpFill.ZIndex = 20
		hpFill.Parent = hpTrack

		local chTrack = Instance.new("Frame")
		chTrack.Position = UDim2.new(0, 3, 1, -4)
		chTrack.Size = UDim2.new(1, -6, 0, 2)
		chTrack.BackgroundColor3 = Color3.fromHex("#090C14")
		chTrack.BorderSizePixel = 0
		chTrack.ZIndex = 19
		chTrack.Parent = slotBtn
		local chFill = Instance.new("Frame")
		chFill.Size = UDim2.fromScale(0, 1)
		chFill.BackgroundColor3 = AnimeTheme.Colors.StatSPD
		chFill.BorderSizePixel = 0
		chFill.ZIndex = 20
		chFill.Parent = chTrack

		local ko = Instance.new("Frame")
		ko.Size = UDim2.fromScale(1, 1)
		ko.BackgroundColor3 = Color3.fromHex("#450A0A")
		ko.BackgroundTransparency = 0.35
		ko.Visible = false
		ko.ZIndex = 21
		ko.Parent = slotBtn
		AnimeTheme.AddCorner(ko, UDim.new(0, 8))
		local koTxt = Instance.new("TextLabel")
		koTxt.Size = UDim2.fromScale(1, 1)
		koTxt.BackgroundTransparency = 1
		koTxt.Font = Enum.Font.FredokaOne
		koTxt.TextSize = 11
		koTxt.TextColor3 = AnimeTheme.Colors.TextRed
		koTxt.Text = "KO"
		koTxt.ZIndex = 22
		koTxt.Parent = ko

		local handle: MiniSquadSlotHandle = {
			Button = slotBtn,
			PortraitClip = clip,
			HPFill = hpFill,
			ChargeFill = chFill,
			KOOverlay = ko,
			LvLabel = lvLbl,
			RenderedKey = "",
			UnitGUID = nil,
		}
		table.insert(miniSquadSlots, handle)

		slotBtn.MouseButton1Click:Connect(function()
			if handle.UnitGUID then
				UIComponents.SetSelectedUnitGUID(handle.UnitGUID)
			end
			playSFX("Button")
			UIComponents.OpenModal("Units")
		end)
	end
end

-- ============================================================================
-- 5. ACTIVE DUNGEON TOP BAR & GLOBAL SUMMON ANNOUNCE BANNER
-- ============================================================================
local function buildDungeonBar(parent: Instance)
	local bar = Instance.new("Frame")
	bar.Name = "ActiveDungeonBar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 52)
	bar.Size = UDim2.fromOffset(470, 50)
	bar.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	bar.BackgroundTransparency = 0.05
	bar.Visible = false
	bar.ZIndex = 20
	bar.Parent = parent
	AnimeTheme.AddCorner(bar, UDim.new(0, 12))
	local stroke = AnimeTheme.AddStroke(bar, 2.0, AnimeTheme.Colors.Equipment.Neon, 0)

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
	modeLbl.ZIndex = 21
	modeLbl.Parent = bar
	AnimeTheme.ApplyTextStroke(modeLbl, 1.6)

	local detailLbl = Instance.new("TextLabel")
	detailLbl.Position = UDim2.fromOffset(14, 26)
	detailLbl.Size = UDim2.new(1, -200, 0, 16)
	detailLbl.BackgroundTransparency = 1
	detailLbl.Font = Enum.Font.GothamBold
	detailLbl.TextSize = 11
	detailLbl.TextXAlignment = Enum.TextXAlignment.Left
	detailLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
	detailLbl.Text = "Enemies: 0"
	detailLbl.TextTruncate = Enum.TextTruncate.AtEnd
	detailLbl.ZIndex = 21
	detailLbl.Parent = bar

	local timerLbl = Instance.new("TextLabel")
	timerLbl.AnchorPoint = Vector2.new(1, 0.5)
	timerLbl.Position = UDim2.new(1, -104, 0.5, 0)
	timerLbl.Size = UDim2.fromOffset(74, 28)
	timerLbl.BackgroundColor3 = AnimeTheme.Colors.PanelBg
	timerLbl.Font = Enum.Font.FredokaOne
	timerLbl.TextSize = 15
	timerLbl.TextColor3 = AnimeTheme.Colors.TextGold
	timerLbl.Text = "25:00"
	timerLbl.ZIndex = 21
	timerLbl.Parent = bar
	AnimeTheme.AddCorner(timerLbl, UDim.new(0, 8))
	AnimeTheme.AddStroke(timerLbl, 1.4, AnimeTheme.Colors.Divider, 0)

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
	dungeonStroke = stroke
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
			if dungeonStroke then
				dungeonStroke.Color = AnimeTheme.Colors.Equipment.Neon
			end
			if dungeonModeLabel then
				dungeonModeLabel.Text = string.format("TRIAL | WAVE %d", math.max(1, tonumber(payload.Wave) or 1))
				dungeonModeLabel.TextColor3 = AnimeTheme.Colors.TextCyan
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
			if dungeonStroke then
				dungeonStroke.Color = AnimeTheme.Colors.Achievements.Neon
			end
			if dungeonModeLabel then
				local diff = tostring(payload.Difficulty or "Normal")
				local bossName = tostring(payload.BossName or "Raid Boss")
				dungeonModeLabel.Text = string.format("RAID [%s] | %s", string.upper(diff), bossName)
				dungeonModeLabel.TextColor3 = AnimeTheme.Colors.TextGold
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
	local yOffset = if dungeonModeActive then 110 else 54

	local banner = Instance.new("Frame")
	banner.Name = "GlobalSummonBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(1.5, 0, 0, yOffset)
	banner.Size = UDim2.fromOffset(520, 44)
	banner.BackgroundColor3 = AnimeTheme.Colors.ShellBg
	banner.ZIndex = 24
	banner.Parent = parent
	AnimeTheme.AddCorner(banner, UDim.new(1, 0))
	AnimeTheme.AddStroke(banner, 2.2, raritySpec.Main, 0)

	local portraitFrame = Instance.new("Frame")
	portraitFrame.AnchorPoint = Vector2.new(0, 0.5)
	portraitFrame.Position = UDim2.new(0, 6, 0.5, 0)
	portraitFrame.Size = UDim2.fromOffset(34, 34)
	portraitFrame.BackgroundColor3 = raritySpec.Bg
	portraitFrame.ZIndex = 25
	portraitFrame.Parent = banner
	AnimeTheme.AddCorner(portraitFrame, UDim.new(1, 0))
	AnimeTheme.AddStroke(portraitFrame, 1.8, raritySpec.Main, 0)
	PortraitAndIconRenderer.AttachUnitBustPortrait(portraitFrame, item.UnitId, false)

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
	AnimeTheme.ApplyTextStroke(textLbl, 1.8)

	TweenService:Create(
		banner,
		TweenInfo.new(0.40, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, yOffset) }
	):Play()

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

	if type(payload.Units) == "table" then
		table.clear(latestCombatUnits)
		for guid, rt in pairs(payload.Units) do
			if type(rt) == "table" then
				local unitGuid = tostring(rt.GUID or guid)
				latestCombatUnits[unitGuid] = rt :: Types.UnitCombatRuntimeState
			end
		end
		refreshSquadMiniDock(currentProfile)
	end
end

local function applyProfile(profile: Types.PlayerProfileData)
	currentProfile = profile
	local gold = if profile.Currencies and type(profile.Currencies.Gold) == "number" then profile.Currencies.Gold else 0
	setCoinTarget(gold)

	if achievementDot then
		achievementDot.Visible = hasClaimableAchievement(profile)
	end
	if dailyDot then
		dailyDot.Visible = hasClaimableDaily(profile)
	end

	if profile.EquippedCommanderSkill and COMMANDER_SKILL_BY_ID[profile.EquippedCommanderSkill] then
		equippedSkillId = profile.EquippedCommanderSkill
		local cfg = (GameConfig.CommanderSkills :: { [string]: any })[equippedSkillId]
		if cfg and type(cfg.CooldownSeconds) == "number" then
			cooldownDuration = cfg.CooldownSeconds
		end
	end
	updateSkillSelectorVisuals()
	refreshSquadMiniDock(profile)
end

-- ============================================================================
-- 6. LIFECYCLE & PC HOTKEYS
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
	buildBottomRightActions(hudLayer)
	buildSquadMiniDock(hudLayer)
	buildDungeonBar(hudLayer)

	UIComponents.OnModalStateChanged(function(activeModalId: string?)
		local hasModal = activeModalId ~= nil
		if hasModal then
			toggleSkillSelectorPopover(false)
		end
		if squadMiniDock then
			squadMiniDock.Visible = not hasModal
		end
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
	updateAutoClickVisual()

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if UIComponents.GetActiveModal() == nil then
				local targetUID = raycastEnemyUIDAtScreenPos(Vector2.new(input.Position.X, input.Position.Y))
				tryFireClickAttack(targetUID)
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
		elseif kc == Enum.KeyCode.T then
			playSFX("Button")
			UIComponents.ToggleModal("Teleport")
		elseif kc == Enum.KeyCode.G then
			playSFX("Button")
			UIComponents.ToggleModal("Daily")
		elseif kc == Enum.KeyCode.E then
			triggerCastCommanderSkill()
		elseif kc == Enum.KeyCode.Q then
			triggerToggleSprint()
		elseif kc == Enum.KeyCode.R then
			toggleAutoClick()
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()

		-- Smooth NumberRoll for TopCoinPill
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

		-- Safe Client Auto-Click Loop (max ~4.1 clicks/sec, well under server 5/sec limit)
		if autoClickEnabled and UIComponents.GetActiveModal() == nil and (now - autoClickLastClock) >= 0.24 then
			autoClickLastClock = now
			tryFireClickAttack(findNearestEnemyUID())
		end

		-- Auto-Sprint Helper when Settings AutoSprintEnabled is true
		if localPlayer:GetAttribute("AutoSprintEnabled") == true and localPlayer:GetAttribute("IsSprinting") ~= true then
			if (now - lastAutoSprintTryClock) >= 1.2 then
				lastAutoSprintTryClock = now
				Remotes.GetEvent(Remotes.EventNames.ToggleSprint):FireServer()
			end
		end
	end)
end

return HUDAndSidebarUI
