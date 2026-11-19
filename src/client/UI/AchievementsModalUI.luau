--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)
local UIComponents = require(script.Parent.UIComponents)
local UITheme = require(script.Parent.UITheme)

type BranchMeta = {
	Branch: Types.AchievementBranch,
	DisplayName: string,
	IconType: string,
	GetProgress: (ach: any) -> number,
	FormatDescription: (tier: any) -> string,
	FormatPermanentReward: (tier: any) -> string,
}

type RowRefs = {
	Meta: BranchMeta,
	DescLabel: TextLabel,
	ProgressFill: Frame,
	ProgressGradient: UIGradient,
	ProgressText: TextLabel,
	PermanentRewardLabel: TextLabel,
	ClaimButton: UIComponents.GlossyButtonHandle,
	ClaimedLabel: TextLabel,
	IsClaiming: boolean,
}

local BRANCH_ORDER: { BranchMeta } = {
	{
		Branch = "Playtime",
		DisplayName = "Online Time",
		IconType = "GoldTrophy",
		GetProgress = function(ach: any): number
			return ach.PlaytimeSeconds or 0
		end,
		FormatDescription = function(tier: any): string
			local secs = tier.Threshold or 0
			if secs >= 3600 then
				local hrs = secs / 3600
				return string.format("Stay online for %g hour%s", hrs, if hrs == 1 then "" else "s")
			end
			local mins = math.floor(secs / 60)
			return string.format("Stay online for %d minute%s", mins, if mins == 1 then "" else "s")
		end,
		FormatPermanentReward = function(tier: any): string
			return string.format("+%gx\nLuck", tier.BonusValue or 0)
		end,
	},
	{
		Branch = "Kills",
		DisplayName = "Kill Monsters",
		IconType = "GoldStar",
		GetProgress = function(ach: any): number
			return ach.MonstersKilled or 0
		end,
		FormatDescription = function(tier: any): string
			return string.format("Defeat %s monsters", UIComponents.FormatCommas(tier.Threshold or 0))
		end,
		FormatPermanentReward = function(tier: any): string
			local pct = math.floor((tier.BonusValue or 0) * 100 + 0.5)
			return string.format("+%d%%\nUnit DMG", pct)
		end,
	},
	{
		Branch = "Trial",
		DisplayName = "Climb Trial",
		IconType = "GoldTrophy",
		GetProgress = function(ach: any): number
			return ach.HighestTrialWave or 0
		end,
		FormatDescription = function(tier: any): string
			return string.format("Reach Trial Wave %d", tier.Threshold or 0)
		end,
		FormatPermanentReward = function(tier: any): string
			local slots = tier.BonusValue or 0
			return string.format("+%d Squad\n%s", slots, if slots == 1 then "Slot" else "Slots")
		end,
	},
	{
		Branch = "Eggs",
		DisplayName = "Open Eggs",
		IconType = "GoldenEgg",
		GetProgress = function(ach: any): number
			return ach.TotalEggsOpened or 0
		end,
		FormatDescription = function(tier: any): string
			return string.format("Open %s eggs", UIComponents.FormatCommas(tier.Threshold or 0))
		end,
		FormatPermanentReward = function(tier: any): string
			return string.format("+%d Bag\nSpace", tier.BagBonus or 0)
		end,
	},
	{
		Branch = "Raids",
		DisplayName = "Finish Raids",
		IconType = "RaidCrest",
		GetProgress = function(ach: any): number
			return ach.TotalRaidsCleared or 0
		end,
		FormatDescription = function(tier: any): string
			return string.format("Clear %s raids", UIComponents.FormatCommas(tier.Threshold or 0))
		end,
		FormatPermanentReward = function(tier: any): string
			local pct = math.floor((tier.BonusValue or 0) * 100 + 0.5)
			return string.format("+%d%% Raid\nShards", pct)
		end,
	},
}

local AchievementsModalUI = {}

local shellHandle: UIComponents.ModalShellHandle? = nil
local rowRefsList: { RowRefs } = {}
local isInitialized = false
local isStarted = false

local function refreshAllRows(profile: Types.PlayerProfileData?)
	if not profile or not profile.Achievements then
		return
	end

	local ach = profile.Achievements
	local claimedMap = ach.ClaimedTiers or {}

	for _, row in ipairs(rowRefsList) do
		local branch = row.Meta.Branch
		local branchCfg = (GameConfig.Achievements :: { [string]: any })[branch]
		if not branchCfg or not branchCfg.Tiers then
			continue
		end

		local tiers = branchCfg.Tiers :: { any }
		local totalTiers = #tiers
		local claimedTier = claimedMap[branch] or 0
		local isAllClaimed = claimedTier >= totalTiers

		local displayTierIndex = math.clamp(claimedTier + 1, 1, totalTiers)
		local displayTier = tiers[displayTierIndex]
		local targetThreshold = math.max(1, displayTier.Threshold or 1)
		local currentProgress = math.max(0, math.floor(row.Meta.GetProgress(ach)))

		local ratio = if isAllClaimed then 1 else math.clamp(currentProgress / targetThreshold, 0, 1)
		local isReady = (not isAllClaimed) and (currentProgress >= targetThreshold)

		if isAllClaimed then
			row.DescLabel.Text = string.format("All %d tiers completed!", totalTiers)
		else
			row.DescLabel.Text = row.Meta.FormatDescription(displayTier)
		end

		row.ProgressFill.Visible = ratio > 0
		row.ProgressFill.Size = UDim2.fromScale(ratio, 1)

		if ratio >= 1 then
			row.ProgressGradient.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, UITheme.Colors.ProgressDoneStart),
				ColorSequenceKeypoint.new(1, UITheme.Colors.ProgressDoneEnd),
			})
		else
			row.ProgressGradient.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, UITheme.Colors.ProgressPartStart),
				ColorSequenceKeypoint.new(1, UITheme.Colors.ProgressPartEnd),
			})
		end

		row.ProgressText.Text = string.format(
			"%s/%s",
			UIComponents.FormatCompact(currentProgress),
			UIComponents.FormatCompact(targetThreshold)
		)
		row.PermanentRewardLabel.Text = row.Meta.FormatPermanentReward(displayTier)

		if isAllClaimed then
			row.ClaimButton.Button.Visible = false
			row.ClaimedLabel.Visible = true
		else
			row.ClaimedLabel.Visible = false
			row.ClaimButton.Button.Visible = true
			row.ClaimButton.SetEnabled(isReady and not row.IsClaiming)
		end
	end
end

local function createAchievementRow(parent: Instance, layoutOrder: number, meta: BranchMeta): RowRefs
	local card = Instance.new("Frame")
	card.Name = "AchievementRow_" .. meta.Branch
	card.LayoutOrder = layoutOrder
	card.Size = UDim2.new(1, -8, 0, 86)
	card.BackgroundColor3 = UITheme.Colors.CardSurface -- #232A3B
	card.BorderSizePixel = 0
	card.ZIndex = 53
	card.Parent = parent

	local cardCorner = Instance.new("UICorner")
	cardCorner.CornerRadius = UITheme.Corners.RowCard -- 12px
	cardCorner.Parent = card

	local cardStroke = Instance.new("UIStroke")
	cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cardStroke.Color = Color3.fromRGB(51, 65, 85) -- #334155
	cardStroke.Thickness = 1.8
	cardStroke.Parent = card

	-- 1. Left Golden Square Icon Box (68x68px)
	local iconBox = Instance.new("Frame")
	iconBox.Name = "IconBox"
	iconBox.AnchorPoint = Vector2.new(0, 0.5)
	iconBox.Position = UDim2.new(0, 10, 0.5, 0)
	iconBox.Size = UDim2.fromOffset(68, 68)
	iconBox.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	iconBox.BorderSizePixel = 0
	iconBox.ZIndex = 54
	iconBox.Parent = card

	local iconCorner = Instance.new("UICorner")
	iconCorner.CornerRadius = UDim.new(0, 10)
	iconCorner.Parent = iconBox

	local iconStroke = Instance.new("UIStroke")
	iconStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	iconStroke.Color = Color3.fromRGB(245, 158, 11) -- #F59E0B
	iconStroke.Thickness = 2.2
	iconStroke.Parent = iconBox

	local iconGrad = Instance.new("UIGradient")
	iconGrad.Rotation = 90
	iconGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 53, 15)), -- #78350F
		ColorSequenceKeypoint.new(1, Color3.fromRGB(69, 26, 3)),   -- #451A03
	})
	iconGrad.Parent = iconBox

	local iconHolder = Instance.new("Frame")
	iconHolder.Name = "Icon3DHolder"
	iconHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	iconHolder.Position = UDim2.fromScale(0.5, 0.5)
	iconHolder.Size = UDim2.fromScale(0.86, 0.86)
	iconHolder.BackgroundTransparency = 1
	iconHolder.ZIndex = 55
	iconHolder.Parent = iconBox

	PortraitAndIconRenderer.Attach3DIcon(iconHolder, meta.IconType)

	-- 2. Middle Cluster: Title, Description, Pill Progress Bar
	local infoCluster = Instance.new("Frame")
	infoCluster.Name = "InfoCluster"
	infoCluster.Position = UDim2.fromOffset(90, 8)
	infoCluster.Size = UDim2.new(1, -364, 1, -16)
	infoCluster.BackgroundTransparency = 1
	infoCluster.ZIndex = 54
	infoCluster.Parent = card

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Name = "Title"
	titleLbl.Position = UDim2.fromOffset(0, 0)
	titleLbl.Size = UDim2.new(1, 0, 0, 24)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = UITheme.Fonts.Primary
	titleLbl.Text = meta.DisplayName
	titleLbl.TextColor3 = UITheme.Colors.TextWhite
	titleLbl.TextSize = 22
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.ZIndex = 55
	titleLbl.Parent = infoCluster
	UIComponents.ApplyTextStroke(titleLbl, UITheme.Stroke.BodyThickness)

	local descLbl = Instance.new("TextLabel")
	descLbl.Name = "Description"
	descLbl.Position = UDim2.fromOffset(0, 25)
	descLbl.Size = UDim2.new(1, 0, 0, 18)
	descLbl.BackgroundTransparency = 1
	descLbl.Font = UITheme.Fonts.Secondary
	descLbl.Text = ""
	descLbl.TextColor3 = UITheme.Colors.TextMuted -- #94A3B8
	descLbl.TextSize = 13
	descLbl.TextXAlignment = Enum.TextXAlignment.Left
	descLbl.TextTruncate = Enum.TextTruncate.AtEnd
	descLbl.ZIndex = 55
	descLbl.Parent = infoCluster

	local barTrack = Instance.new("Frame")
	barTrack.Name = "ProgressBarTrack"
	barTrack.AnchorPoint = Vector2.new(0, 1)
	barTrack.Position = UDim2.new(0, 0, 1, 0)
	barTrack.Size = UDim2.new(1, 0, 0, 22)
	barTrack.BackgroundColor3 = Color3.fromRGB(15, 23, 42) -- #0F172A
	barTrack.BorderSizePixel = 0
	barTrack.ClipsDescendants = true
	barTrack.ZIndex = 55
	barTrack.Parent = infoCluster

	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UITheme.Corners.Pill -- UDim.new(1, 0)
	trackCorner.Parent = barTrack

	local trackStroke = Instance.new("UIStroke")
	trackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	trackStroke.Color = Color3.fromRGB(30, 41, 59)
	trackStroke.Thickness = 1.5
	trackStroke.Parent = barTrack

	local barFill = Instance.new("Frame")
	barFill.Name = "ProgressFill"
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	barFill.BorderSizePixel = 0
	barFill.ZIndex = 56
	barFill.Parent = barTrack

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UITheme.Corners.Pill
	fillCorner.Parent = barFill

	local fillGrad = Instance.new("UIGradient")
	fillGrad.Rotation = 0
	fillGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, UITheme.Colors.ProgressPartStart),
		ColorSequenceKeypoint.new(1, UITheme.Colors.ProgressPartEnd),
	})
	fillGrad.Parent = barFill

	local progressText = Instance.new("TextLabel")
	progressText.Name = "ProgressValue"
	progressText.Size = UDim2.fromScale(1, 1)
	progressText.BackgroundTransparency = 1
	progressText.Font = UITheme.Fonts.Primary
	progressText.Text = "0/0"
	progressText.TextColor3 = UITheme.Colors.TextWhite
	progressText.TextSize = 14
	progressText.ZIndex = 57
	progressText.Parent = barTrack
	UIComponents.ApplyTextStroke(progressText, 2.0)

	-- 3. Permanent Reward Badge (118x62px)
	local permBadge = Instance.new("Frame")
	permBadge.Name = "PermanentBadge"
	permBadge.AnchorPoint = Vector2.new(1, 0.5)
	permBadge.Position = UDim2.new(1, -144, 0.5, 2)
	permBadge.Size = UDim2.fromOffset(118, 62)
	permBadge.BackgroundColor3 = UITheme.Colors.ModalInnerDark -- #111827
	permBadge.BorderSizePixel = 0
	permBadge.ZIndex = 54
	permBadge.Parent = card

	local permCorner = Instance.new("UICorner")
	permCorner.CornerRadius = UDim.new(0, 10)
	permCorner.Parent = permBadge

	local permStroke = Instance.new("UIStroke")
	permStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	permStroke.Color = Color3.fromRGB(245, 158, 11) -- #F59E0B
	permStroke.Thickness = 1.8
	permStroke.Parent = permBadge

	local permTag = Instance.new("TextLabel")
	permTag.Name = "PermanentTag"
	permTag.AnchorPoint = Vector2.new(0.5, 0.5)
	permTag.Position = UDim2.new(0.5, 0, 0, 0)
	permTag.Size = UDim2.fromOffset(72, 14)
	permTag.BackgroundColor3 = UITheme.Colors.CardSurface -- Matches card bg to sit cleanly on top border
	permTag.BorderSizePixel = 0
	permTag.Font = UITheme.Fonts.Secondary
	permTag.Text = "Permanent"
	permTag.TextColor3 = UITheme.Colors.TextGoldWarm -- #FBBF24
	permTag.TextSize = 11
	permTag.ZIndex = 56
	permTag.Parent = permBadge
	UIComponents.ApplyTextStroke(permTag, 1.5)

	local permRewardLbl = Instance.new("TextLabel")
	permRewardLbl.Name = "RewardValue"
	permRewardLbl.Position = UDim2.fromOffset(4, 7)
	permRewardLbl.Size = UDim2.new(1, -8, 1, -10)
	permRewardLbl.BackgroundTransparency = 1
	permRewardLbl.Font = UITheme.Fonts.Primary
	permRewardLbl.Text = ""
	permRewardLbl.TextColor3 = UITheme.Colors.TextGold -- #FDE047
	permRewardLbl.TextSize = 16
	permRewardLbl.TextWrapped = true
	permRewardLbl.ZIndex = 55
	permRewardLbl.Parent = permBadge
	UIComponents.ApplyTextStroke(permRewardLbl, 1.8)

	-- 4. Right Action: CLAIM Glossy Button or CLAIMED Text
	local rowRefs: RowRefs

	local claimBtn = UIComponents.CreateGlossyButton({
		Parent = card,
		Name = "ClaimButton",
		Text = "CLAIM",
		Size = UDim2.fromOffset(118, 44),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		TextSize = 20,
		Preset = "Green",
		ZIndex = 55,
		OnActivated = function()
			if rowRefs.IsClaiming then
				return
			end
			rowRefs.IsClaiming = true
			rowRefs.ClaimButton.SetEnabled(false)

			task.spawn(function()
				local claimFn = Remotes.GetFunction(Remotes.FunctionNames.ClaimAchievement)
				local ok, result = pcall(function()
					return claimFn:InvokeServer(meta.Branch)
				end)
				rowRefs.IsClaiming = false

				if ok and type(result) == "table" then
					local res = result :: { Success: boolean, Message: string? }
					UIComponents.ShowToast(
						res.Message or (if res.Success then "Achievement claimed!" else "Cannot claim yet."),
						if res.Success then "success" else "error"
					)
				else
					UIComponents.ShowToast("Failed to claim achievement.", "error")
				end

				refreshAllRows(UIComponents.GetProfile())
			end)
		end,
	})

	local claimedLbl = Instance.new("TextLabel")
	claimedLbl.Name = "ClaimedLabel"
	claimedLbl.AnchorPoint = Vector2.new(1, 0.5)
	claimedLbl.Position = UDim2.new(1, -14, 0.5, 0)
	claimedLbl.Size = UDim2.fromOffset(118, 44)
	claimedLbl.BackgroundTransparency = 1
	claimedLbl.Font = UITheme.Fonts.Primary
	claimedLbl.Text = "CLAIMED"
	claimedLbl.TextColor3 = Color3.fromRGB(165, 175, 192)
	claimedLbl.TextSize = 20
	claimedLbl.Visible = false
	claimedLbl.ZIndex = 55
	claimedLbl.Parent = card
	UIComponents.ApplyTextStroke(claimedLbl, UITheme.Stroke.BodyThickness)

	rowRefs = {
		Meta = meta,
		DescLabel = descLbl,
		ProgressFill = barFill,
		ProgressGradient = fillGrad,
		ProgressText = progressText,
		PermanentRewardLabel = permRewardLbl,
		ClaimButton = claimBtn,
		ClaimedLabel = claimedLbl,
		IsClaiming = false,
	}

	return rowRefs
end

function AchievementsModalUI.Init(_controllers: any)
	if isInitialized then
		return
	end
	isInitialized = true

	local shell = UIComponents.CreateModalShell({
		ModalId = "Achievements",
		Title = "ACHIEVEMENTS",
		GlowTheme = "Achievements",
		HeaderStyle = "CrimsonGoldBanner",
		Size = UDim2.fromOffset(820, 510),
		OnOpened = function()
			refreshAllRows(UIComponents.GetProfile())
		end,
	})
	shellHandle = shell

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "AchievementsScroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = UITheme.WindowGlows.Achievements
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ZIndex = 53
	scroll.Parent = shell.ContentArea

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 4)
	padding.PaddingRight = UDim.new(0, 4)
	padding.Parent = scroll

	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Vertical
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, 10)
	listLayout.Parent = scroll

	for idx, meta in ipairs(BRANCH_ORDER) do
		local refs = createAchievementRow(scroll, idx, meta)
		table.insert(rowRefsList, refs)
	end
end

function AchievementsModalUI.Start()
	if isStarted then
		return
	end
	isStarted = true

	UIComponents.OnProfileChanged(function(profile: Types.PlayerProfileData)
		refreshAllRows(profile)
	end)

	local current = UIComponents.GetProfile()
	if current then
		refreshAllRows(current)
	end
end

return AchievementsModalUI
