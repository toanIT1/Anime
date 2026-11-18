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

local UITheme = require(script.Parent.UITheme)
local UIComponents = require(script.Parent.UIComponents)
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)

type CurrencyCapsuleHandle = {
	Button: TextButton,
	ValueLabel: TextLabel,
	Scale: UIScale,
}

type MedallionSpec = {
	Id: string,
	Label: string,
	IconType: string?,
	ShowBadge: boolean?,
	OnActivated: () -> (),
}

type CommanderSkillVisual = {
	Id: Types.CommanderSkillId,
	ShortTag: string,
	TopColor: Color3,
	BottomColor: Color3,
	GlowColor: Color3,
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

local COMMANDER_SKILL_VISUALS: { [Types.CommanderSkillId]: CommanderSkillVisual } = {
	HealShield = {
		Id = "HealShield",
		ShortTag = "HEAL",
		TopColor = Color3.fromRGB(74, 222, 128),
		BottomColor = Color3.fromRGB(21, 128, 61),
		GlowColor = Color3.fromRGB(52, 211, 153),
	},
	RageBuff = {
		Id = "RageBuff",
		ShortTag = "RAGE",
		TopColor = Color3.fromRGB(251, 146, 60),
		BottomColor = Color3.fromRGB(194, 65, 12),
		GlowColor = Color3.fromRGB(249, 115, 22),
	},
	ShockwaveStun = {
		Id = "ShockwaveStun",
		ShortTag = "STUN",
		TopColor = Color3.fromRGB(56, 189, 248),
		BottomColor = Color3.fromRGB(109, 40, 217),
		GlowColor = Color3.fromRGB(168, 85, 247),
	},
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

local hudRoot: Frame? = nil
local goldCapsule: CurrencyCapsuleHandle? = nil
local gemsCapsule: CurrencyCapsuleHandle? = nil
local shardsCapsule: CurrencyCapsuleHandle? = nil

local shardsPopover: Frame? = nil
local shardsPopoverVisible = false
local trialShardsValLabel: TextLabel? = nil
local raidShardsValLabel: TextLabel? = nil
local raidTicketsValLabel: TextLabel? = nil
local expEssenceValLabel: TextLabel? = nil

local achievementDot: Frame? = nil
local dailyDot: Frame? = nil
local isSidebarCollapsed = false

local combatCluster: Frame? = nil
local sprintButton: TextButton? = nil
local sprintOuterStroke: UIStroke? = nil
local sprintGradient: UIGradient? = nil

local skillButton: TextButton? = nil
local skillOuterStroke: UIStroke? = nil
local skillGradient: UIGradient? = nil
local skillTagLabel: TextLabel? = nil
local skillCooldownOverlay: Frame? = nil
local skillCooldownLabel: TextLabel? = nil

local dungeonBar: Frame? = nil
local dungeonModeLabel: TextLabel? = nil
local dungeonTimerLabel: TextLabel? = nil
local dungeonDetailLabel: TextLabel? = nil
local dungeonStroke: UIStroke? = nil
local dungeonLeaveBusy = false
local dungeonModeActive = false
local dungeonTimeLeft = 0
local dungeonLastSyncClock = 0

local announceQueue: { SummonAnnouncePayload } = {}
local announceRunning = false

local currentProfile: Types.PlayerProfileData? = nil
local equippedSkillId: Types.CommanderSkillId = "HealShield"
local cooldownReadyAt = 0
local cooldownDuration = 35
local lastLocalSkillCastClock = 0
local skillCastBusy = false

local clickHistory: { number } = {}
local lastClickClock = 0
local lastSprintToggleClock = 0

local function playSFX(name: string)
	if controllersRef and controllersRef.WorldAndVFXController and controllersRef.WorldAndVFXController.PlayLocalSFX then
		controllersRef.WorldAndVFXController.PlayLocalSFX(name)
	end
end

local function escapeRichText(str: string): string
	local escaped = string.gsub(str, "&", "&amp;")
	escaped = string.gsub(escaped, "<", "&lt;")
	escaped = string.gsub(escaped, ">", "&gt;")
	return escaped
end

local function applyBounceAnimation(button: GuiButton, scaleObj: UIScale, hoverScale: number?)
	local targetHover = hoverScale or 1.08
	local fast = TweenInfo.new(0.11, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local isHovered = false
	local isPressed = false
	local lastInputWasTouch = false

	local function tweenScale(target: number)
		TweenService:Create(scaleObj, fast, { Scale = target }):Play()
	end

	button.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			lastInputWasTouch = true
			isPressed = true
			tweenScale(0.94)
		elseif
			input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			lastInputWasTouch = false
		end
	end)

	button.MouseEnter:Connect(function()
		if not lastInputWasTouch then
			isHovered = true
			if not isPressed then
				tweenScale(targetHover)
			end
		end
	end)

	button.MouseLeave:Connect(function()
		isHovered = false
		isPressed = false
		tweenScale(1.0)
	end)

	button.MouseButton1Down:Connect(function()
		isPressed = true
		tweenScale(0.94)
	end)

	local function handleRelease()
		isPressed = false
		local restScale = if isHovered and not lastInputWasTouch then 1.04 else 1.0
		tweenScale(restScale)
	end

	button.MouseButton1Up:Connect(handleRelease)

	button.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch then
			lastInputWasTouch = true
			isHovered = false
			handleRelease()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			handleRelease()
		end
	end)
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

local function setShardsPopoverVisible(visible: boolean)
	shardsPopoverVisible = visible
	local pop = shardsPopover
	if not pop then
		return
	end
	if visible then
		pop.Visible = true
		local scale = pop:FindFirstChildOfClass("UIScale")
		if scale then
			scale.Scale = 0.88
			TweenService:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
		end
	else
		pop.Visible = false
	end
end

local function buildCurrencyCapsule(
	parent: Instance,
	name: string,
	layoutOrder: number,
	iconType: string,
	strokeColor: Color3,
	textColor: Color3
): CurrencyCapsuleHandle
	local capsule = Instance.new("TextButton")
	capsule.Name = name
	capsule.LayoutOrder = layoutOrder
	capsule.Size = UDim2.fromOffset(165, 40)
	capsule.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	capsule.BorderSizePixel = 0
	capsule.AutoButtonColor = false
	capsule.Text = ""
	capsule.ZIndex = 12
	capsule.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UITheme.Corners.Pill
	corner.Parent = capsule

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(36, 45, 66)),
		ColorSequenceKeypoint.new(0.45, UITheme.Colors.CapsuleBg),
		ColorSequenceKeypoint.new(1, UITheme.Colors.CapsuleBgDark),
	})
	grad.Parent = capsule

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = strokeColor
	stroke.Thickness = 2.0
	stroke.Parent = capsule

	local gloss = Instance.new("Frame")
	gloss.Name = "TopGloss"
	gloss.AnchorPoint = Vector2.new(0.5, 0)
	gloss.Position = UDim2.new(0.5, 0, 0, 3)
	gloss.Size = UDim2.new(1, -24, 0.36, 0)
	gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	gloss.BackgroundTransparency = 0.90
	gloss.BorderSizePixel = 0
	gloss.ZIndex = 13
	gloss.Parent = capsule

	local glossCorner = Instance.new("UICorner")
	glossCorner.CornerRadius = UITheme.Corners.Pill
	glossCorner.Parent = gloss

	local iconHolder = Instance.new("Frame")
	iconHolder.Name = "IconHolder"
	iconHolder.AnchorPoint = Vector2.new(0, 0.5)
	iconHolder.Position = UDim2.new(0, 2, 0.5, 0)
	iconHolder.Size = UDim2.fromOffset(38, 38)
	iconHolder.BackgroundTransparency = 1
	iconHolder.ZIndex = 15
	iconHolder.Parent = capsule
	PortraitAndIconRenderer.Attach3DIcon(iconHolder, iconType)

	local valLabel = Instance.new("TextLabel")
	valLabel.Name = "ValueLabel"
	valLabel.Position = UDim2.fromOffset(42, 0)
	valLabel.Size = UDim2.new(1, -52, 1, 0)
	valLabel.BackgroundTransparency = 1
	valLabel.Font = UITheme.Fonts.Primary
	valLabel.Text = "0"
	valLabel.TextColor3 = textColor
	valLabel.TextSize = 21
	valLabel.TextXAlignment = Enum.TextXAlignment.Center
	valLabel.ZIndex = 15
	valLabel.Parent = capsule
	UIComponents.ApplyTextStroke(valLabel, UITheme.Stroke.BodyThickness)

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = capsule

	return {
		Button = capsule,
		ValueLabel = valLabel,
		Scale = scale,
	}
end

local function buildShardsPopover(parent: Instance)
	local pop = Instance.new("Frame")
	pop.Name = "ShardsInfoPopover"
	pop.AnchorPoint = Vector2.new(0.5, 0)
	pop.Position = UDim2.new(0.5, 181, 0.018, 48)
	pop.Size = UDim2.fromOffset(232, 134)
	pop.BackgroundColor3 = UITheme.Colors.RecessedPanel
	pop.BorderSizePixel = 0
	pop.Visible = false
	pop.Active = true
	pop.ZIndex = 32
	pop.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UITheme.Corners.RowCard
	corner.Parent = pop

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(194, 65, 12)
	stroke.Thickness = 2.2
	stroke.Parent = pop

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = pop

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -16, 0, 24)
	title.Position = UDim2.fromOffset(8, 6)
	title.BackgroundTransparency = 1
	title.Font = UITheme.Fonts.Primary
	title.Text = "SHARDS & TICKETS"
	title.TextColor3 = UITheme.Colors.TextGoldWarm
	title.TextSize = 15
	title.ZIndex = 33
	title.Parent = pop
	UIComponents.ApplyTextStroke(title, UITheme.Stroke.SmallThickness)

	local listHolder = Instance.new("Frame")
	listHolder.Position = UDim2.fromOffset(12, 34)
	listHolder.Size = UDim2.new(1, -24, 1, -42)
	listHolder.BackgroundTransparency = 1
	listHolder.ZIndex = 33
	listHolder.Parent = pop

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = listHolder

	local function makeInfoRow(order: number, labelText: string, valColor: Color3): TextLabel
		local row = Instance.new("Frame")
		row.LayoutOrder = order
		row.Size = UDim2.new(1, 0, 0, 20)
		row.BackgroundTransparency = 1
		row.ZIndex = 33
		row.Parent = listHolder

		local leftLbl = Instance.new("TextLabel")
		leftLbl.Size = UDim2.fromScale(0.62, 1)
		leftLbl.BackgroundTransparency = 1
		leftLbl.Font = UITheme.Fonts.Secondary
		leftLbl.Text = labelText
		leftLbl.TextColor3 = UITheme.Colors.TextMuted
		leftLbl.TextSize = 13
		leftLbl.TextXAlignment = Enum.TextXAlignment.Left
		leftLbl.ZIndex = 34
		leftLbl.Parent = row

		local rightLbl = Instance.new("TextLabel")
		rightLbl.Size = UDim2.fromScale(0.38, 1)
		rightLbl.Position = UDim2.fromScale(0.62, 0)
		rightLbl.BackgroundTransparency = 1
		rightLbl.Font = UITheme.Fonts.Primary
		rightLbl.Text = "0"
		rightLbl.TextColor3 = valColor
		rightLbl.TextSize = 14
		rightLbl.TextXAlignment = Enum.TextXAlignment.Right
		rightLbl.ZIndex = 34
		rightLbl.Parent = row
		UIComponents.ApplyTextStroke(rightLbl, 1.5)

		return rightLbl
	end

	trialShardsValLabel = makeInfoRow(1, "Trial Shards", Color3.fromRGB(56, 189, 248))
	raidShardsValLabel = makeInfoRow(2, "Raid Shards", Color3.fromRGB(251, 146, 60))
	raidTicketsValLabel = makeInfoRow(3, "Raid Tickets", UITheme.Colors.TextGold)
	expEssenceValLabel = makeInfoRow(4, "EXP Essence", Color3.fromRGB(192, 132, 252))

	shardsPopover = pop
end

local function buildTopCurrencyBar(parent: Instance)
	local bar = Instance.new("Frame")
	bar.Name = "TopCurrencyBar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.fromScale(0.5, 0.018)
	bar.Size = UDim2.fromOffset(540, 44)
	bar.BackgroundTransparency = 1
	bar.ZIndex = 12
	bar.Parent = parent

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 16)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = bar

	local gold = buildCurrencyCapsule(
		bar,
		"GoldCapsule",
		1,
		"GoldCoin",
		Color3.fromRGB(168, 114, 24),
		UITheme.Colors.TextGold
	)
	local gems = buildCurrencyCapsule(
		bar,
		"GemsCapsule",
		2,
		"BlueDiamond",
		Color3.fromRGB(71, 85, 105),
		UITheme.Colors.TextWhite
	)
	local shards = buildCurrencyCapsule(
		bar,
		"ShardsCapsule",
		3,
		"FlameShard",
		Color3.fromRGB(194, 65, 12),
		Color3.fromRGB(255, 247, 237)
	)

	applyBounceAnimation(shards.Button, shards.Scale, 1.05)
	shards.Button.Activated:Connect(function()
		playSFX("Button")
		setShardsPopoverVisible(not shardsPopoverVisible)
	end)

	goldCapsule = gold
	gemsCapsule = gems
	shardsCapsule = shards

	buildShardsPopover(parent)
end

local function hasClaimableDaily(profile: Types.PlayerProfileData): boolean
	local daily = profile.DailyTracking
	if not daily then
		return false
	end
	if not daily.ClaimedDailyLoginToday then
		return true
	end
	local onlineSec = daily.OnlineSecondsToday or 0
	local claimedOnline = daily.ClaimedOnlineRewardsToday or {}
	local milestones = GameConfig.Retention and GameConfig.Retention.OnlineMilestones
	if milestones then
		for idx, m in ipairs(milestones) do
			if onlineSec >= (m.Seconds or 0) and not claimedOnline[idx] then
				return true
			end
		end
	end
	return false
end

local function buildTopRightUtilityBar(parent: Instance)
	local bar = Instance.new("Frame")
	bar.Name = "TopRightUtilityBar"
	bar.AnchorPoint = Vector2.new(1, 0)
	bar.Position = UDim2.new(1, -18, 0.018, 0)
	bar.Size = UDim2.fromOffset(260, 42)
	bar.BackgroundTransparency = 1
	bar.ZIndex = 13
	bar.Parent = parent

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = bar

	-- Button 1: Daily / Gifts
	local dailyBtn = Instance.new("TextButton")
	dailyBtn.Name = "DailyGiftsButton"
	dailyBtn.LayoutOrder = 1
	dailyBtn.Size = UDim2.fromOffset(108, 40)
	dailyBtn.BackgroundColor3 = UITheme.Colors.CapsuleBg
	dailyBtn.BorderSizePixel = 0
	dailyBtn.AutoButtonColor = false
	dailyBtn.Text = ""
	dailyBtn.ZIndex = 13
	dailyBtn.Parent = bar

	local dCorner = Instance.new("UICorner")
	dCorner.CornerRadius = UITheme.Corners.Pill
	dCorner.Parent = dailyBtn

	local dStroke = Instance.new("UIStroke")
	dStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	dStroke.Color = Color3.fromRGB(245, 158, 11)
	dStroke.Thickness = 2
	dStroke.Parent = dailyBtn

	local dScale = Instance.new("UIScale")
	dScale.Scale = 1
	dScale.Parent = dailyBtn
	applyBounceAnimation(dailyBtn, dScale, 1.08)

	local dIconHolder = Instance.new("Frame")
	dIconHolder.Name = "IconHolder"
	dIconHolder.AnchorPoint = Vector2.new(0, 0.5)
	dIconHolder.Position = UDim2.new(0, 8, 0.5, 0)
	dIconHolder.Size = UDim2.fromOffset(28, 28)
	dIconHolder.BackgroundTransparency = 1
	dIconHolder.ZIndex = 14
	dIconHolder.Parent = dailyBtn
	PortraitAndIconRenderer.Attach3DIcon(dIconHolder, "GoldenEgg")

	local dLabel = Instance.new("TextLabel")
	dLabel.Name = "Label"
	dLabel.Position = UDim2.fromOffset(38, 0)
	dLabel.Size = UDim2.new(1, -46, 1, 0)
	dLabel.BackgroundTransparency = 1
	dLabel.Font = UITheme.Fonts.Primary
	dLabel.Text = "Daily"
	dLabel.TextColor3 = UITheme.Colors.TextGold
	dLabel.TextSize = 18
	dLabel.TextXAlignment = Enum.TextXAlignment.Left
	dLabel.ZIndex = 14
	dLabel.Parent = dailyBtn
	UIComponents.ApplyTextStroke(dLabel, 2.0)

	local dot = Instance.new("Frame")
	dot.Name = "DailyDot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(1, -4, 0, 4)
	dot.Size = UDim2.fromOffset(12, 12)
	dot.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
	dot.BorderSizePixel = 0
	dot.Visible = false
	dot.ZIndex = 16
	dot.Parent = dailyBtn

	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UITheme.Corners.Pill
	dotCorner.Parent = dot

	local dotStroke = Instance.new("UIStroke")
	dotStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	dotStroke.Color = UITheme.Colors.TextWhite
	dotStroke.Thickness = 1.5
	dotStroke.Parent = dot

	dailyDot = dot

	dailyBtn.Activated:Connect(function()
		playSFX("Button")
		setShardsPopoverVisible(false)
		UIComponents.ToggleModal("Daily")
	end)

	-- Button 2: Update Log (rightmost capsule)
	local updateBtn = Instance.new("TextButton")
	updateBtn.Name = "UpdateLogButton"
	updateBtn.LayoutOrder = 2
	updateBtn.Size = UDim2.fromOffset(132, 40)
	updateBtn.BackgroundColor3 = UITheme.Colors.CapsuleBg
	updateBtn.BorderSizePixel = 0
	updateBtn.AutoButtonColor = false
	updateBtn.Text = ""
	updateBtn.ZIndex = 13
	updateBtn.Parent = bar

	local uCorner = Instance.new("UICorner")
	uCorner.CornerRadius = UITheme.Corners.Pill
	uCorner.Parent = updateBtn

	local uStroke = Instance.new("UIStroke")
	uStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	uStroke.Color = UITheme.WindowGlows.Station
	uStroke.Thickness = 2
	uStroke.Parent = updateBtn

	local uScale = Instance.new("UIScale")
	uScale.Scale = 1
	uScale.Parent = updateBtn
	applyBounceAnimation(updateBtn, uScale, 1.08)

	local uIconHolder = Instance.new("Frame")
	uIconHolder.Name = "IconHolder"
	uIconHolder.AnchorPoint = Vector2.new(0, 0.5)
	uIconHolder.Position = UDim2.new(0, 8, 0.5, 0)
	uIconHolder.Size = UDim2.fromOffset(26, 26)
	uIconHolder.BackgroundTransparency = 1
	uIconHolder.ZIndex = 14
	uIconHolder.Parent = updateBtn
	PortraitAndIconRenderer.Attach3DIcon(uIconHolder, "MagicBook")

	local uLabel = Instance.new("TextLabel")
	uLabel.Name = "Label"
	uLabel.Position = UDim2.fromOffset(36, 0)
	uLabel.Size = UDim2.new(1, -44, 1, 0)
	uLabel.BackgroundTransparency = 1
	uLabel.Font = UITheme.Fonts.Primary
	uLabel.Text = "Update Log"
	uLabel.TextColor3 = Color3.fromRGB(224, 242, 254)
	uLabel.TextSize = 15
	uLabel.TextXAlignment = Enum.TextXAlignment.Left
	uLabel.ZIndex = 14
	uLabel.Parent = updateBtn
	UIComponents.ApplyTextStroke(uLabel, 2.0)

	updateBtn.Activated:Connect(function()
		playSFX("Button")
		setShardsPopoverVisible(false)
		UIComponents.ToggleModal("UpdateLog")
	end)
end

-- Builds the vertically centered 2x3 floating circular medallion dock on the left edge.
local function buildLeftMedallionDock(parent: Instance)
	local openDockPos = UDim2.new(0.014, 0, 0.5, 0)
	local collapsedDockPos = UDim2.new(0, -174, 0.5, 0)

	local dock = Instance.new("Frame")
	dock.Name = "LeftMedallionDock"
	dock.AnchorPoint = Vector2.new(0, 0.5)
	dock.Position = if isSidebarCollapsed then collapsedDockPos else openDockPos
	dock.Size = UDim2.fromOffset(218, 288)
	dock.BackgroundTransparency = 1
	dock.Active = false
	dock.ZIndex = 15
	dock.Parent = parent

	local panel = Instance.new("Frame")
	panel.Name = "DockPanel"
	panel.Position = UDim2.fromOffset(0, 0)
	panel.Size = UDim2.fromOffset(172, 288)
	panel.BackgroundTransparency = 1
	panel.BorderSizePixel = 0
	panel.Active = false
	panel.ZIndex = 16
	panel.Parent = dock

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(78, 88)
	gridLayout.CellPadding = UDim2.fromOffset(12, 10)
	gridLayout.FillDirection = Enum.FillDirection.Horizontal
	gridLayout.FillDirectionMaxCells = 2
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gridLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = panel

	local specs: { MedallionSpec } = {
		{
			Id = "Units",
			Label = "Units",
			OnActivated = function()
				UIComponents.ToggleModal("Units")
			end,
		},
		{
			Id = "Worlds",
			Label = "Worlds",
			IconType = "WorldOrb",
			OnActivated = function()
				UIComponents.ToggleModal("Teleport")
			end,
		},
		{
			Id = "Store",
			Label = "Store",
			OnActivated = function()
				UIComponents.ToggleModal("Store")
			end,
		},
		{
			Id = "Index",
			Label = "Index",
			OnActivated = function()
				UIComponents.ToggleModal("Index")
			end,
		},
		{
			Id = "Achievements",
			Label = "Achieve",
			ShowBadge = true,
			OnActivated = function()
				UIComponents.ToggleModal("Achievements")
			end,
		},
		{
			Id = "Settings",
			Label = "Settings",
			OnActivated = function()
				UIComponents.ToggleModal("Settings")
			end,
		},
	}

	local sidebarUV = GameConfig.SidebarUV
	local sheetImageId = sidebarUV.ImageId
	local uvItems = sidebarUV.Items

	for idx, spec in ipairs(specs) do
		local btn = Instance.new("TextButton")
		btn.Name = spec.Id .. "Cell"
		btn.LayoutOrder = idx
		btn.BackgroundTransparency = 1
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.ZIndex = 17
		btn.Parent = panel

		local btnScale = Instance.new("UIScale")
		btnScale.Scale = 1
		btnScale.Parent = btn
		applyBounceAnimation(btn, btnScale, 1.08)

		if spec.IconType == "WorldOrb" then
			local worldOrb = Instance.new("Frame")
			worldOrb.Name = "WorldOrb"
			worldOrb.AnchorPoint = Vector2.new(0.5, 0)
			worldOrb.Position = UDim2.new(0.5, 0, 0, 2)
			worldOrb.Size = UDim2.fromOffset(68, 68)
			worldOrb.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			worldOrb.BorderSizePixel = 0
			worldOrb.ZIndex = 18
			worldOrb.Parent = btn

			local orbCorner = Instance.new("UICorner")
			orbCorner.CornerRadius = UDim.new(1, 0)
			orbCorner.Parent = worldOrb

			local orbGrad = Instance.new("UIGradient")
			orbGrad.Rotation = 90
			orbGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(56, 189, 248)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 58, 138)),
			})
			orbGrad.Parent = worldOrb

			local orbStroke = Instance.new("UIStroke")
			orbStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			orbStroke.Color = Color3.fromRGB(125, 211, 252)
			orbStroke.Thickness = 2.0
			orbStroke.Parent = worldOrb

			local orbIcon = Instance.new("Frame")
			orbIcon.AnchorPoint = Vector2.new(0.5, 0.5)
			orbIcon.Position = UDim2.fromScale(0.5, 0.5)
			orbIcon.Size = UDim2.fromOffset(42, 42)
			orbIcon.BackgroundTransparency = 1
			orbIcon.ZIndex = 19
			orbIcon.Parent = worldOrb
			PortraitAndIconRenderer.Attach3DIcon(orbIcon, "VortexPortal")
		else
			local iconClip = Instance.new("CanvasGroup")
			iconClip.Name = "IconClip"
			iconClip.AnchorPoint = Vector2.new(0.5, 0)
			iconClip.Position = UDim2.new(0.5, 0, 0, 2)
			iconClip.Size = UDim2.fromOffset(68, 68)
			iconClip.BackgroundTransparency = 1
			iconClip.BorderSizePixel = 0
			iconClip.Active = false
			iconClip.ZIndex = 18
			iconClip.Parent = btn

			local clipAspect = Instance.new("UIAspectRatioConstraint")
			clipAspect.AspectRatio = 1
			clipAspect.Parent = iconClip

			local clipCorner = Instance.new("UICorner")
			clipCorner.CornerRadius = UDim.new(1, 0)
			clipCorner.Parent = iconClip

			local uv = uvItems[spec.Id]
			local sprite = Instance.new("ImageLabel")
			sprite.Name = "MedallionSprite"
			sprite.BackgroundTransparency = 1
			sprite.BorderSizePixel = 0
			sprite.Image = sheetImageId
			sprite.ScaleType = Enum.ScaleType.Stretch
			sprite.ImageRectOffset = Vector2.zero
			sprite.ImageRectSize = Vector2.zero
			if uv then
				sprite.AnchorPoint = Vector2.new(uv.uCenter, uv.vCenter)
				sprite.Position = UDim2.fromScale(0.5, 0.5)
				sprite.Size = UDim2.fromScale(1 / uv.uScale, 1 / uv.vScale)
			else
				sprite.AnchorPoint = Vector2.new(0.5, 0.5)
				sprite.Position = UDim2.fromScale(0.5, 0.5)
				sprite.Size = UDim2.fromScale(1, 1)
			end
			sprite.ZIndex = 18
			sprite.Parent = iconClip
		end

		local titleLabel = Instance.new("TextLabel")
		titleLabel.Name = "TitleLabel"
		titleLabel.AnchorPoint = Vector2.new(0.5, 1)
		titleLabel.Position = UDim2.new(0.5, 0, 1, 0)
		titleLabel.Size = UDim2.new(1, 8, 0, 17)
		titleLabel.BackgroundTransparency = 1
		titleLabel.Font = UITheme.Fonts.Primary
		titleLabel.Text = spec.Label
		titleLabel.TextColor3 = UITheme.Colors.TextWhite
		titleLabel.TextSize = 14
		titleLabel.ZIndex = 20
		titleLabel.Parent = btn
		UIComponents.ApplyTextStroke(titleLabel, UITheme.Stroke.BodyThickness)

		if spec.ShowBadge then
			local dot = Instance.new("Frame")
			dot.Name = "NotificationDot"
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Position = UDim2.new(1, -6, 0, 4)
			dot.Size = UDim2.fromOffset(18, 18)
			dot.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
			dot.BorderSizePixel = 0
			dot.Visible = false
			dot.ZIndex = 22
			dot.Parent = btn

			local dotCorner = Instance.new("UICorner")
			dotCorner.CornerRadius = UITheme.Corners.Pill
			dotCorner.Parent = dot

			local dotStroke = Instance.new("UIStroke")
			dotStroke.Color = Color3.fromRGB(255, 255, 255)
			dotStroke.Thickness = 1.8
			dotStroke.Parent = dot

			local bang = Instance.new("TextLabel")
			bang.Size = UDim2.fromScale(1, 1)
			bang.BackgroundTransparency = 1
			bang.Font = UITheme.Fonts.Primary
			bang.Text = "!"
			bang.TextColor3 = UITheme.Colors.TextWhite
			bang.TextSize = 12
			bang.ZIndex = 23
			bang.Parent = dot

			achievementDot = dot
		end

		btn.Activated:Connect(function()
			playSFX("Button")
			setShardsPopoverVisible(false)
			spec.OnActivated()
		end)
	end

	local collapseBtn = Instance.new("TextButton")
	collapseBtn.Name = "CollapseToggle"
	collapseBtn.AnchorPoint = Vector2.new(0, 0.5)
	collapseBtn.Position = UDim2.new(0, 178, 0.5, 0)
	collapseBtn.Size = UDim2.fromOffset(36, 36)
	collapseBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	collapseBtn.BorderSizePixel = 0
	collapseBtn.AutoButtonColor = false
	collapseBtn.Text = ""
	collapseBtn.ZIndex = 18
	collapseBtn.Parent = dock

	local collapseCorner = Instance.new("UICorner")
	collapseCorner.CornerRadius = UDim.new(1, 0)
	collapseCorner.Parent = collapseBtn

	local collapseGrad = Instance.new("UIGradient")
	collapseGrad.Rotation = 90
	collapseGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(249, 115, 22)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(194, 65, 12)),
	})
	collapseGrad.Parent = collapseBtn

	local collapseStroke = Instance.new("UIStroke")
	collapseStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	collapseStroke.Color = Color3.fromRGB(17, 24, 39)
	collapseStroke.Thickness = 1.8
	collapseStroke.Parent = collapseBtn

	local collapseGloss = Instance.new("Frame")
	collapseGloss.AnchorPoint = Vector2.new(0.5, 0)
	collapseGloss.Position = UDim2.new(0.5, 0, 0, 2)
	collapseGloss.Size = UDim2.new(0.68, 0, 0.34, 0)
	collapseGloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	collapseGloss.BackgroundTransparency = 0.78
	collapseGloss.BorderSizePixel = 0
	collapseGloss.ZIndex = 19
	collapseGloss.Parent = collapseBtn

	local glossCorner = Instance.new("UICorner")
	glossCorner.CornerRadius = UDim.new(1, 0)
	glossCorner.Parent = collapseGloss

	-- Vector chevron avoids missing-glyph tofu boxes across mobile/desktop fonts: -90 points left, +90 points right.
	local arrowIcon = Instance.new("Frame")
	arrowIcon.Name = "ArrowChevron"
	arrowIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	arrowIcon.Position = UDim2.fromScale(0.5, 0.5)
	arrowIcon.Size = UDim2.fromOffset(16, 16)
	arrowIcon.Rotation = if isSidebarCollapsed then 90 else -90
	arrowIcon.BackgroundTransparency = 1
	arrowIcon.ZIndex = 20
	arrowIcon.Parent = collapseBtn

	for _, side in ipairs({ -1, 1 }) do
		local wing = Instance.new("Frame")
		wing.AnchorPoint = Vector2.new(0.5, 0.5)
		wing.Position = UDim2.new(0.5, side * 3, 0.5, 0)
		wing.Size = UDim2.fromOffset(10, 3)
		wing.Rotation = side * 42
		wing.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		wing.BorderSizePixel = 0
		wing.ZIndex = 21
		wing.Parent = arrowIcon

		local wingCorner = Instance.new("UICorner")
		wingCorner.CornerRadius = UITheme.Corners.Pill
		wingCorner.Parent = wing
	end

	local collapseScale = Instance.new("UIScale")
	collapseScale.Scale = 1
	collapseScale.Parent = collapseBtn
	applyBounceAnimation(collapseBtn, collapseScale, 1.08)

	collapseBtn.Activated:Connect(function()
		playSFX("Button")
		isSidebarCollapsed = not isSidebarCollapsed
		local tweenInfo = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(dock, tweenInfo, {
			Position = if isSidebarCollapsed then collapsedDockPos else openDockPos,
		}):Play()
		TweenService:Create(arrowIcon, tweenInfo, {
			Rotation = if isSidebarCollapsed then 90 else -90,
		}):Play()
	end)
end

-- Creates a circular floating action button for the bottom-center combat cluster.
local function createHotbarSlot(
	parent: Instance,
	name: string,
	sizePx: number,
	pos: UDim2,
	labelText: string,
	labelSize: number,
	borderColor: Color3,
	topColor: Color3,
	bottomColor: Color3,
	zIndex: number,
	hoverScale: number
): (TextButton, UIStroke, UIGradient, UIScale)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.AnchorPoint = Vector2.new(0.5, 1)
	btn.Position = pos
	btn.Size = UDim2.fromOffset(sizePx, sizePx)
	btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.ZIndex = zIndex
	btn.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = btn

	local outerStroke = Instance.new("UIStroke")
	outerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outerStroke.Color = borderColor
	outerStroke.Thickness = 2.2
	outerStroke.Parent = btn

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, topColor),
		ColorSequenceKeypoint.new(1, bottomColor),
	})
	grad.Parent = btn

	local topGloss = Instance.new("Frame")
	topGloss.Name = "TopGloss"
	topGloss.AnchorPoint = Vector2.new(0.5, 0)
	topGloss.Position = UDim2.new(0.5, 0, 0, 3)
	topGloss.Size = UDim2.new(0.66, 0, 0.30, 0)
	topGloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	topGloss.BackgroundTransparency = 0.80
	topGloss.BorderSizePixel = 0
	topGloss.ZIndex = zIndex + 1
	topGloss.Parent = btn

	local glossCorner = Instance.new("UICorner")
	glossCorner.CornerRadius = UDim.new(1, 0)
	glossCorner.Parent = topGloss

	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = btn
	applyBounceAnimation(btn, scale, hoverScale)

	local lbl = Instance.new("TextLabel")
	lbl.Name = "ButtonLabel"
	lbl.AnchorPoint = Vector2.new(0.5, 1)
	lbl.Position = UDim2.new(0.5, 0, 1, 14)
	lbl.Size = UDim2.new(1, 16, 0, 16)
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.Fonts.Primary
	lbl.Text = labelText
	lbl.TextColor3 = UITheme.Colors.TextWhite
	lbl.TextSize = labelSize
	lbl.ZIndex = zIndex + 2
	lbl.Parent = btn
	UIComponents.ApplyTextStroke(lbl, UITheme.Stroke.BodyThickness)

	return btn, outerStroke, grad, scale
end

local function createHotbarKeycap(
	parent: Instance,
	keyText: string,
	widthPx: number,
	heightPx: number,
	pos: UDim2,
	zIndex: number
)
	local pill = Instance.new("Frame")
	pill.Name = "KeycapPill"
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = pos
	pill.Size = UDim2.fromOffset(widthPx, heightPx)
	pill.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	pill.BorderSizePixel = 0
	pill.ZIndex = zIndex
	pill.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = pill

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(148, 163, 184)
	stroke.Thickness = 1.2
	stroke.Parent = pill

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Position = UDim2.fromOffset(0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = UITheme.Fonts.Primary
	lbl.Text = keyText
	lbl.TextColor3 = UITheme.Colors.TextWhite
	lbl.TextSize = 11
	lbl.TextXAlignment = Enum.TextXAlignment.Center
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.ZIndex = zIndex + 1
	lbl.Parent = pill
end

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
	if sprintOuterStroke then
		sprintOuterStroke.Color = if isSprinting
			then Color3.fromRGB(34, 211, 238)
			else Color3.fromRGB(100, 116, 139)
	end
	if sprintGradient then
		if isSprinting then
			sprintGradient.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(34, 211, 238)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(3, 105, 161)),
			})
		else
			sprintGradient.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(71, 85, 105)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 41, 59)),
			})
		end
	end
end

local function updateSkillSelectorVisuals()
	local vis = COMMANDER_SKILL_VISUALS[equippedSkillId] or COMMANDER_SKILL_VISUALS.HealShield
	if skillOuterStroke then
		skillOuterStroke.Color = vis.GlowColor
	end
	if skillGradient then
		skillGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, vis.TopColor),
			ColorSequenceKeypoint.new(1, vis.BottomColor),
		})
	end
	if skillTagLabel then
		skillTagLabel.Text = vis.ShortTag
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
		if skillTagLabel then
			skillTagLabel.Visible = true
		end
		return
	end

	overlay.Visible = true
	label.Visible = true
	if skillTagLabel then
		skillTagLabel.Visible = false
	end
	local total = math.max(1, cooldownDuration)
	local fraction = math.clamp(remaining / total, 0, 1)
	overlay.Size = UDim2.fromScale(1, fraction)

	if remaining < 3 then
		label.Text = string.format("%.1f", remaining)
	else
		label.Text = tostring(math.ceil(remaining))
	end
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

-- Builds the bottom-center floating 3-circle combat cluster (Sprint / Attack / Skill).
local function buildCombatCluster(parent: Instance)
	local cluster = Instance.new("Frame")
	cluster.Name = "CombatActionCluster"
	cluster.AnchorPoint = Vector2.new(0.5, 1)
	cluster.Position = UDim2.new(0.5, 0, 1, -12)
	cluster.Size = UDim2.fromOffset(280, 108)
	cluster.BackgroundTransparency = 1
	cluster.Active = false
	cluster.ZIndex = 15
	cluster.Parent = parent

	-- 1. Left circle: Sprint [Shift]
	local sBtn, sStroke, sGrad = createHotbarSlot(
		cluster,
		"SprintButton",
		68,
		UDim2.new(0.5, -92, 1, -20),
		"Sprint",
		13,
		Color3.fromRGB(100, 116, 139),
		Color3.fromRGB(71, 85, 105),
		Color3.fromRGB(30, 41, 59),
		18,
		1.06
	)
	createHotbarKeycap(sBtn, "Shift", 36, 16, UDim2.new(0.18, 0, 0.10, 0), 23)

	local boltBox = Instance.new("Frame")
	boltBox.AnchorPoint = Vector2.new(0.5, 0.5)
	boltBox.Position = UDim2.fromScale(0.5, 0.5)
	boltBox.Size = UDim2.fromOffset(26, 26)
	boltBox.BackgroundTransparency = 1
	boltBox.ZIndex = 20
	boltBox.Parent = sBtn

	for i, angle in ipairs({ -38, 38 }) do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.new(0.5, 0, 0.36 + (i - 1) * 0.28, 0)
		bar.Size = UDim2.fromOffset(14, 4.5)
		bar.Rotation = angle
		bar.BackgroundColor3 = UITheme.Colors.TextWhite
		bar.BorderSizePixel = 0
		bar.ZIndex = 20
		bar.Parent = boltBox
		local barCorner = Instance.new("UICorner")
		barCorner.CornerRadius = UITheme.Corners.Pill
		barCorner.Parent = bar
	end

	sBtn.Activated:Connect(triggerToggleSprint)

	sprintButton = sBtn
	sprintOuterStroke = sStroke
	sprintGradient = sGrad
	updateSprintVisual()

	-- 2. Center focal circle: Attack (82x82)
	local atkBtn, _, _, atkScale = createHotbarSlot(
		cluster,
		"AttackButton",
		82,
		UDim2.new(0.5, 0, 1, -18),
		"Attack",
		14,
		Color3.fromRGB(254, 202, 202),
		Color3.fromRGB(248, 113, 113),
		Color3.fromRGB(185, 28, 28),
		19,
		1.07
	)
	local atkIcon = Instance.new("Frame")
	atkIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	atkIcon.Position = UDim2.fromScale(0.5, 0.48)
	atkIcon.Size = UDim2.fromOffset(46, 46)
	atkIcon.BackgroundTransparency = 1
	atkIcon.ZIndex = 21
	atkIcon.Parent = atkBtn
	PortraitAndIconRenderer.Attach3DIcon(atkIcon, "CrossedSwords")

	atkBtn.Activated:Connect(function()
		playSFX("Click")
		TweenService:Create(atkScale, TweenInfo.new(0.08), { Scale = 0.90 }):Play()
		task.delay(0.08, function()
			if atkBtn.Parent then
				TweenService:Create(atkScale, TweenInfo.new(0.1), { Scale = 1.0 }):Play()
			end
		end)
		tryFireClickAttack(nil)
	end)

	-- 3. Right circle: Commander Skill [Q]
	local skBtn, skStroke, skGrad = createHotbarSlot(
		cluster,
		"SkillButton",
		68,
		UDim2.new(0.5, 92, 1, -20),
		"Skill",
		13,
		COMMANDER_SKILL_VISUALS.HealShield.GlowColor,
		COMMANDER_SKILL_VISUALS.HealShield.TopColor,
		COMMANDER_SKILL_VISUALS.HealShield.BottomColor,
		18,
		1.06
	)
	createHotbarKeycap(skBtn, "Q", 20, 20, UDim2.new(0.15, 0, 0.10, 0), 24)

	local skTag = Instance.new("TextLabel")
	skTag.AnchorPoint = Vector2.new(0.5, 0.5)
	skTag.Position = UDim2.fromScale(0.5, 0.5)
	skTag.Size = UDim2.new(1, -8, 0, 22)
	skTag.BackgroundTransparency = 1
	skTag.Font = UITheme.Fonts.Primary
	skTag.Text = "HEAL"
	skTag.TextColor3 = UITheme.Colors.TextWhite
	skTag.TextSize = 16
	skTag.ZIndex = 20
	skTag.Parent = skBtn
	UIComponents.ApplyTextStroke(skTag, UITheme.Stroke.BodyThickness)

	-- Circular CanvasGroup masks vertical cooldown fill flush to 100% round button perimeter
	local cdClip = Instance.new("CanvasGroup")
	cdClip.Name = "CooldownClip"
	cdClip.Size = UDim2.fromScale(1, 1)
	cdClip.BackgroundTransparency = 1
	cdClip.BorderSizePixel = 0
	cdClip.Active = false
	cdClip.ZIndex = 21
	cdClip.Parent = skBtn

	local cdClipCorner = Instance.new("UICorner")
	cdClipCorner.CornerRadius = UDim.new(1, 0)
	cdClipCorner.Parent = cdClip

	local cdOverlay = Instance.new("Frame")
	cdOverlay.Name = "CooldownOverlay"
	cdOverlay.AnchorPoint = Vector2.new(0.5, 1)
	cdOverlay.Position = UDim2.fromScale(0.5, 1)
	cdOverlay.Size = UDim2.fromScale(1, 1)
	cdOverlay.BackgroundColor3 = Color3.fromRGB(12, 16, 28)
	cdOverlay.BackgroundTransparency = 0.28
	cdOverlay.BorderSizePixel = 0
	cdOverlay.Visible = false
	cdOverlay.ZIndex = 22
	cdOverlay.Parent = cdClip

	local cdText = Instance.new("TextLabel")
	cdText.Name = "CooldownSeconds"
	cdText.AnchorPoint = Vector2.new(0.5, 0.5)
	cdText.Position = UDim2.fromScale(0.5, 0.5)
	cdText.Size = UDim2.fromScale(1, 1)
	cdText.BackgroundTransparency = 1
	cdText.Font = UITheme.Fonts.Primary
	cdText.Text = ""
	cdText.TextColor3 = UITheme.Colors.TextGold
	cdText.TextSize = 22
	cdText.Visible = false
	cdText.ZIndex = 23
	cdText.Parent = skBtn
	UIComponents.ApplyTextStroke(cdText, 2.2)

	skBtn.Activated:Connect(triggerCastCommanderSkill)

	skillButton = skBtn
	skillOuterStroke = skStroke
	skillGradient = skGrad
	skillTagLabel = skTag
	skillCooldownOverlay = cdOverlay
	skillCooldownLabel = cdText
	updateSkillSelectorVisuals()
	updateSkillCooldownVisual()

	combatCluster = cluster
end

local function buildDungeonCountdownBar(parent: Instance)
	local bar = Instance.new("Frame")
	bar.Name = "DungeonCountdownBar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0.018, 50)
	bar.Size = UDim2.fromOffset(470, 44)
	bar.BackgroundColor3 = UITheme.Colors.RecessedPanel
	bar.BorderSizePixel = 0
	bar.Visible = false
	bar.ZIndex = 20
	bar.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UITheme.Corners.Pill
	corner.Parent = bar

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 41, 59)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(15, 23, 42)),
	})
	grad.Parent = bar

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = UITheme.WindowGlows.Station
	stroke.Thickness = 2.2
	stroke.Parent = bar

	local modeLbl = Instance.new("TextLabel")
	modeLbl.Name = "ModeLabel"
	modeLbl.Position = UDim2.fromOffset(16, 4)
	modeLbl.Size = UDim2.fromOffset(220, 18)
	modeLbl.BackgroundTransparency = 1
	modeLbl.Font = UITheme.Fonts.Primary
	modeLbl.Text = "TRIAL • WAVE 1"
	modeLbl.TextColor3 = UITheme.Colors.TextGold
	modeLbl.TextSize = 14
	modeLbl.TextXAlignment = Enum.TextXAlignment.Left
	modeLbl.TextTruncate = Enum.TextTruncate.AtEnd
	modeLbl.ZIndex = 21
	modeLbl.Parent = bar
	UIComponents.ApplyTextStroke(modeLbl, 1.8)

	local detailLbl = Instance.new("TextLabel")
	detailLbl.Name = "DetailLabel"
	detailLbl.Position = UDim2.fromOffset(16, 22)
	detailLbl.Size = UDim2.fromOffset(240, 16)
	detailLbl.BackgroundTransparency = 1
	detailLbl.Font = UITheme.Fonts.Secondary
	detailLbl.Text = ""
	detailLbl.TextColor3 = UITheme.Colors.TextMuted
	detailLbl.TextSize = 12
	detailLbl.TextXAlignment = Enum.TextXAlignment.Left
	detailLbl.TextTruncate = Enum.TextTruncate.AtEnd
	detailLbl.ZIndex = 21
	detailLbl.Parent = bar

	local timerLbl = Instance.new("TextLabel")
	timerLbl.Name = "TimerLabel"
	timerLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	timerLbl.Position = UDim2.new(0.68, 0, 0.5, 0)
	timerLbl.Size = UDim2.fromOffset(82, 32)
	timerLbl.BackgroundTransparency = 1
	timerLbl.Font = UITheme.Fonts.Primary
	timerLbl.Text = "00:00"
	timerLbl.TextColor3 = UITheme.Colors.TextWhite
	timerLbl.TextSize = 22
	timerLbl.ZIndex = 21
	timerLbl.Parent = bar
	UIComponents.ApplyTextStroke(timerLbl, 2.2)

	local leaveHandle = UIComponents.CreateGlossyButton({
		Parent = bar,
		Name = "LeaveDungeonButton",
		Text = "Leave",
		Preset = "Red",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(78, 30),
		CornerRadius = UITheme.Corners.Pill,
		TextSize = 14,
		ZIndex = 22,
		OnActivated = function()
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
	leaveHandle.Button.ZIndex = 22

	dungeonBar = bar
	dungeonModeLabel = modeLbl
	dungeonDetailLabel = detailLbl
	dungeonTimerLabel = timerLbl
	dungeonStroke = stroke
end

local function formatMMSS(totalSeconds: number): string
	local sec = math.max(0, math.floor(totalSeconds + 0.5))
	local mins = math.floor(sec / 60)
	local rem = sec % 60
	return string.format("%02d:%02d", mins, rem)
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
				dungeonStroke.Color = UITheme.WindowGlows.Station
			end
			if dungeonModeLabel then
				dungeonModeLabel.Text = string.format("TRIAL • WAVE %d", math.max(1, tonumber(payload.Wave) or 1))
				dungeonModeLabel.TextColor3 = Color3.fromRGB(103, 232, 249)
			end
			if dungeonDetailLabel then
				if allKO then
					dungeonDetailLabel.Text = string.format("ALL KO! Revive in %ds", reviveIn)
					dungeonDetailLabel.TextColor3 = Color3.fromRGB(248, 113, 113)
				else
					local remaining = math.max(0, tonumber(payload.EnemiesRemaining) or 0)
					local shardsEarned = math.max(0, tonumber(payload.TotalShardsEarned) or 0)
					dungeonDetailLabel.Text = string.format("Enemies: %d  •  +%s Shards", remaining, UIComponents.FormatCompact(shardsEarned))
					dungeonDetailLabel.TextColor3 = UITheme.Colors.TextMuted
				end
			end
		else
			if dungeonStroke then
				dungeonStroke.Color = Color3.fromRGB(249, 115, 22)
			end
			if dungeonModeLabel then
				local diff = tostring(payload.Difficulty or "Normal")
				local bossName = tostring(payload.BossName or "Raid Boss")
				dungeonModeLabel.Text = string.format("RAID [%s] • %s", string.upper(diff), bossName)
				dungeonModeLabel.TextColor3 = Color3.fromRGB(253, 186, 116)
			end
			if dungeonDetailLabel then
				if allKO then
					dungeonDetailLabel.Text = string.format("ALL KO! Revive in %ds", reviveIn)
					dungeonDetailLabel.TextColor3 = Color3.fromRGB(248, 113, 113)
				else
					local hp = math.max(0, tonumber(payload.BossHP) or 0)
					local maxHP = math.max(1, tonumber(payload.BossMaxHP) or 1)
					local members = math.max(1, tonumber(payload.MemberCount) or 1)
					dungeonDetailLabel.Text = string.format(
						"Boss HP: %s / %s  •  Squads: %d",
						UIComponents.FormatCompact(hp),
						UIComponents.FormatCompact(maxHP),
						members
					)
					dungeonDetailLabel.TextColor3 = UITheme.Colors.TextMuted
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
	local parent = hudRoot
	if not parent or not parent.Parent then
		table.clear(announceQueue)
		return
	end

	announceRunning = true
	local item = table.remove(announceQueue, 1) :: SummonAnnouncePayload

	local yOffset = if dungeonModeActive then 104 else 50
	local banner = Instance.new("Frame")
	banner.Name = "GlobalSummonBanner"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.new(1.5, 0, 0.018, yOffset)
	banner.Size = UDim2.fromOffset(560, 48)
	banner.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	banner.BorderSizePixel = 0
	banner.ZIndex = 30
	banner.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UITheme.Corners.Pill
	corner.Parent = banner

	local grad = Instance.new("UIGradient")
	grad.Rotation = 15
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromRGB(180, 83, 9)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(250, 204, 21)),
		ColorSequenceKeypoint.new(0.7, Color3.fromRGB(245, 158, 11)),
		ColorSequenceKeypoint.new(1.0, Color3.fromRGB(146, 64, 14)),
	})
	grad.Parent = banner

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(254, 240, 138)
	stroke.Thickness = 2.4
	stroke.Parent = banner

	local gloss = Instance.new("Frame")
	gloss.AnchorPoint = Vector2.new(0.5, 0)
	gloss.Position = UDim2.new(0.5, 0, 0, 3)
	gloss.Size = UDim2.new(1, -24, 0.36, 0)
	gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	gloss.BackgroundTransparency = 0.78
	gloss.BorderSizePixel = 0
	gloss.ZIndex = 31
	gloss.Parent = banner

	local glossCorner = Instance.new("UICorner")
	glossCorner.CornerRadius = UITheme.Corners.Pill
	glossCorner.Parent = gloss

	local portraitFrame = Instance.new("Frame")
	portraitFrame.AnchorPoint = Vector2.new(0, 0.5)
	portraitFrame.Position = UDim2.new(0, 6, 0.5, 0)
	portraitFrame.Size = UDim2.fromOffset(38, 38)
	portraitFrame.BackgroundColor3 = UITheme.Colors.ModalInnerDark
	portraitFrame.BorderSizePixel = 0
	portraitFrame.ZIndex = 32
	portraitFrame.Parent = banner

	local pCorner = Instance.new("UICorner")
	pCorner.CornerRadius = UITheme.Corners.Pill
	pCorner.Parent = portraitFrame

	local rarityVis = UITheme.GetRarityVisual(item.Rarity)
	local pStroke = Instance.new("UIStroke")
	pStroke.Color = rarityVis.Stroke
	pStroke.Thickness = 2.0
	pStroke.Parent = portraitFrame

	PortraitAndIconRenderer.AttachUnitBustPortrait(portraitFrame, item.UnitId, false)

	local safePlayer = escapeRichText(item.PlayerName)
	local safeUnit = escapeRichText(item.UnitName)
	local safeRarity = escapeRichText(string.upper(item.Rarity))
	local safePot = escapeRichText(item.Potential)

	local textLbl = Instance.new("TextLabel")
	textLbl.Position = UDim2.fromOffset(52, 0)
	textLbl.Size = UDim2.new(1, -66, 1, 0)
	textLbl.BackgroundTransparency = 1
	textLbl.RichText = true
	textLbl.Font = UITheme.Fonts.Primary
	textLbl.Text = string.format(
		"%s summoned <font color=\"#FEF08A\">%s</font> %s [<font color=\"#67E8F9\">%s</font>]!",
		safePlayer,
		safeRarity,
		safeUnit,
		safePot
	)
	textLbl.TextColor3 = UITheme.Colors.TextWhite
	textLbl.TextSize = 18
	textLbl.TextTruncate = Enum.TextTruncate.AtEnd
	textLbl.ZIndex = 32
	textLbl.Parent = banner
	UIComponents.ApplyTextStroke(textLbl, 2.2, UITheme.Stroke.TitleBannerBrown)

	local slideIn = TweenService:Create(
		banner,
		TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0.018, yOffset) }
	)
	slideIn:Play()

	task.delay(3.8, function()
		if banner.Parent then
			local slideOut = TweenService:Create(
				banner,
				TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Position = UDim2.new(-0.5, 0, 0.018, yOffset) }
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
	currentProfile = profile
	local currencies = profile.Currencies
	if currencies then
		local gold = tonumber(currencies.Gold) or 0
		local gems = tonumber(currencies.Gems) or 0
		local trialShards = tonumber(currencies.TrialShards) or 0
		local raidShards = tonumber(currencies.RaidShards) or 0
		local raidTickets = tonumber(currencies.RaidTickets) or 0
		local expEssence = tonumber(currencies.ExpEssence) or 0

		if goldCapsule then
			goldCapsule.ValueLabel.Text = UIComponents.FormatCompact(gold)
		end
		if gemsCapsule then
			gemsCapsule.ValueLabel.Text = UIComponents.FormatCompact(gems)
		end
		if shardsCapsule then
			shardsCapsule.ValueLabel.Text = UIComponents.FormatCompact(trialShards + raidShards)
		end
		if trialShardsValLabel then
			trialShardsValLabel.Text = UIComponents.FormatCommas(trialShards)
		end
		if raidShardsValLabel then
			raidShardsValLabel.Text = UIComponents.FormatCommas(raidShards)
		end
		if raidTicketsValLabel then
			raidTicketsValLabel.Text = UIComponents.FormatCommas(raidTickets)
		end
		if expEssenceValLabel then
			expEssenceValLabel.Text = UIComponents.FormatCommas(expEssence)
		end
	end

	if achievementDot then
		achievementDot.Visible = hasClaimableAchievement(profile)
	end
	if dailyDot then
		dailyDot.Visible = hasClaimableDaily(profile)
	end

	if profile.EquippedCommanderSkill and COMMANDER_SKILL_VISUALS[profile.EquippedCommanderSkill] then
		equippedSkillId = profile.EquippedCommanderSkill
		local cfg = (GameConfig.CommanderSkills :: { [string]: any })[equippedSkillId]
		if cfg and type(cfg.CooldownSeconds) == "number" then
			cooldownDuration = cfg.CooldownSeconds
		end
	end
	updateSkillSelectorVisuals()
end

local function updateCombatVisibility(activeModalId: string?)
	local modalOpen = (activeModalId ~= nil)
	if combatCluster then
		combatCluster.Visible = not modalOpen
	end
	if modalOpen then
		setShardsPopoverVisible(false)
	end
end

local function onInputBegan(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if UIComponents.GetActiveModal() ~= nil then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		if shardsPopoverVisible then
			setShardsPopoverVisible(false)
			return
		end
		local screenPos = Vector2.new(input.Position.X, input.Position.Y)
		local targetEnemyUID = raycastEnemyUIDAtScreenPos(screenPos)
		tryFireClickAttack(targetEnemyUID)
	elseif input.UserInputType == Enum.UserInputType.Keyboard then
		if input.KeyCode == Enum.KeyCode.Q then
			triggerCastCommanderSkill()
		elseif input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			triggerToggleSprint()
		end
	end
end

local function onRenderStepped()
	if (cooldownReadyAt - os.clock()) > 0.05 then
		updateSkillCooldownVisual()
	elseif skillCooldownOverlay and skillCooldownOverlay.Visible then
		skillCooldownOverlay.Visible = false
		if skillCooldownLabel then
			skillCooldownLabel.Visible = false
		end
		if skillTagLabel then
			skillTagLabel.Visible = true
		end
	end

	if dungeonModeActive and dungeonTimerLabel then
		local elapsed = math.max(0, os.clock() - dungeonLastSyncClock)
		local displaySec = math.max(0, dungeonTimeLeft - elapsed)
		dungeonTimerLabel.Text = formatMMSS(displaySec)
	end
end

function HUDAndSidebarUI.Init(controllers: any)
	if initialized then
		return
	end
	initialized = true
	controllersRef = controllers
end

function HUDAndSidebarUI.Start()
	if started then
		return
	end
	started = true

	UIComponents.EnsureProfileSyncStarted()
	local layer = UIComponents.GetHUDLayer()

	local oldRoot = layer:FindFirstChild("HUDContainer")
	if oldRoot then
		oldRoot:Destroy()
	end

	local container = Instance.new("Frame")
	container.Name = "HUDContainer"
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundTransparency = 1
	container.ZIndex = 10
	container.Parent = layer
	hudRoot = container

	buildTopCurrencyBar(container)
	buildTopRightUtilityBar(container)
	buildLeftMedallionDock(container)
	buildCombatCluster(container)
	buildDungeonCountdownBar(container)

	UIComponents.OnProfileChanged(applyProfile)
	UIComponents.OnModalStateChanged(updateCombatVisibility)
	updateCombatVisibility(UIComponents.GetActiveModal())

	Remotes.GetEvent(Remotes.EventNames.CombatStateSync).OnClientEvent:Connect(onCombatStateSync)
	Remotes.GetEvent(Remotes.EventNames.DungeonStateSync).OnClientEvent:Connect(onDungeonStateSync)
	Remotes.GetEvent(Remotes.EventNames.GlobalSummonAnnounce).OnClientEvent:Connect(onGlobalSummonAnnounce)

	if localPlayer then
		localPlayer:GetAttributeChangedSignal("IsSprinting"):Connect(updateSprintVisual)
	end

	UserInputService.InputBegan:Connect(onInputBegan)
	RunService.RenderStepped:Connect(onRenderStepped)

	local existingProfile = UIComponents.GetProfile()
	if existingProfile then
		applyProfile(existingProfile)
	end
end

return HUDAndSidebarUI
