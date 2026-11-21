--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local UIComponents = require(script.Parent.UIComponents)

type BranchMeta = {
	Branch: Types.AchievementBranch,
	DisplayName: string,
	GetProgress: (ach: any) -> number,
	FormatDescription: (tier: any) -> string,
	FormatRewardPill: (tier: any) -> string,
	FormatPermanentReward: (tier: any) -> string,
}

type LeftCardRef = {
	Meta: BranchMeta,
	Button: TextButton,
	Stroke: UIStroke,
	DescLabel: TextLabel,
	RewardPill: TextLabel,
	ProgressText: TextLabel,
	SegBar: { Container: Frame, SetProgress: (number) -> (), SetFillColor: (Color3) -> () },
}

local BRANCH_ORDER: { BranchMeta } = {
	{
		Branch = "Playtime",
		DisplayName = "Online Time",
		GetProgress = function(ach: any): number return ach.PlaytimeSeconds or 0 end,
		FormatDescription = function(tier: any): string
			local secs = tier.Threshold or 0
			if secs >= 3600 then
				local hrs = secs / 3600
				return string.format("Stay online for %g hour%s", hrs, if hrs == 1 then "" else "s")
			end
			local mins = math.floor(secs / 60)
			return string.format("Stay online for %d minute%s", mins, if mins == 1 then "" else "s")
		end,
		FormatRewardPill = function(tier: any): string
			return string.format("+%gx Luck", tier.BonusValue or 0)
		end,
		FormatPermanentReward = function(tier: any): string
			return string.format("+%gx Permanent Luck\n+%d Gems", tier.BonusValue or 0, tier.GemsReward or 0)
		end,
	},
	{
		Branch = "Kills",
		DisplayName = "Kill Monsters",
		GetProgress = function(ach: any): number return ach.MonstersKilled or 0 end,
		FormatDescription = function(tier: any): string
			return string.format("Defeat %s monsters", AnimeTheme.FormatNumber(tier.Threshold or 0))
		end,
		FormatRewardPill = function(tier: any): string
			return string.format("+%d%% Unit DMG", math.floor((tier.BonusValue or 0) * 100 + 0.5))
		end,
		FormatPermanentReward = function(tier: any): string
			return string.format("+%d%% Global Unit DMG\n+%d Gems", math.floor((tier.BonusValue or 0) * 100 + 0.5), tier.GemsReward or 0)
		end,
	},
	{
		Branch = "Trial",
		DisplayName = "Climb Trial",
		GetProgress = function(ach: any): number return ach.HighestTrialWave or 0 end,
		FormatDescription = function(tier: any): string
			return string.format("Reach Trial Wave %d", tier.Threshold or 0)
		end,
		FormatRewardPill = function(tier: any): string
			local slots = tier.BonusValue or 0
			return string.format("+%d Squad %s", slots, if slots == 1 then "Slot" else "Slots")
		end,
		FormatPermanentReward = function(tier: any): string
			local slots = tier.BonusValue or 0
			return string.format("+%d Squad %s & Speed\n+%d Gems", slots, if slots == 1 then "Slot" else "Slots", tier.GemsReward or 0)
		end,
	},
	{
		Branch = "Eggs",
		DisplayName = "Open Eggs",
		GetProgress = function(ach: any): number return ach.TotalEggsOpened or 0 end,
		FormatDescription = function(tier: any): string
			return string.format("Open %s eggs", AnimeTheme.FormatNumber(tier.Threshold or 0))
		end,
		FormatRewardPill = function(tier: any): string
			return string.format("+%d Bag Space", tier.BagBonus or 0)
		end,
		FormatPermanentReward = function(tier: any): string
			return string.format("+%d Bag Space & Egg SPD\n+%d Gems", tier.BagBonus or 0, tier.GemsReward or 0)
		end,
	},
	{
		Branch = "Raids",
		DisplayName = "Finish Raids",
		GetProgress = function(ach: any): number return ach.TotalRaidsCleared or 0 end,
		FormatDescription = function(tier: any): string
			return string.format("Clear %s raids", AnimeTheme.FormatNumber(tier.Threshold or 0))
		end,
		FormatRewardPill = function(tier: any): string
			return string.format("+%d%% Raid Shards", math.floor((tier.BonusValue or 0) * 100 + 0.5))
		end,
		FormatPermanentReward = function(tier: any): string
			return string.format("+%d%% Raid Shards Gain\n+%d Gems", math.floor((tier.BonusValue or 0) * 100 + 0.5), tier.GemsReward or 0)
		end,
	},
}

local AchievementsModalUI = {}

local isInitialized = false
local isStarted = false
local isClaiming = false
local selectedBranch: Types.AchievementBranch = "Playtime"

local leftCards: { [Types.AchievementBranch]: LeftCardRef } = {}

-- Right Detail Panel Refs
local detailCategoryLabel: TextLabel? = nil
local detailTitleLabel: TextLabel? = nil
local detailDescLabel: TextLabel? = nil
local detailPctLabel: TextLabel? = nil
local detailCountLabel: TextLabel? = nil
local detailRemainLabel: TextLabel? = nil
local detailSegBar: { Container: Frame, SetProgress: (number) -> (), SetFillColor: (Color3) -> () }? = nil
local detailRewardText: TextLabel? = nil
local detailClaimBtn: AnimeTheme.JuicyBtnHandle? = nil

local function getBranchSnapshot(meta: BranchMeta, profile: Types.PlayerProfileData?)
	local ach = if profile then profile.Achievements else nil
	local branchCfg = (GameConfig.Achievements :: { [string]: any })[meta.Branch]
	local tiers = if branchCfg and branchCfg.Tiers then branchCfg.Tiers else {}
	local totalTiers = math.max(1, #tiers)
	local claimedTier = if ach and ach.ClaimedTiers then (ach.ClaimedTiers[meta.Branch] or 0) else 0
	local isAllClaimed = claimedTier >= totalTiers
	local displayIdx = math.clamp(claimedTier + 1, 1, totalTiers)
	local tier = tiers[displayIdx] or { Threshold = 1, BonusValue = 0, GemsReward = 0 }
	local target = math.max(1, tier.Threshold or 1)
	local current = if ach then math.max(0, math.floor(meta.GetProgress(ach))) else 0
	local ratio = if isAllClaimed then 1 else math.clamp(current / target, 0, 1)
	local isReady = (not isAllClaimed) and (current >= target)

	return {
		TierIndex = displayIdx,
		TotalTiers = totalTiers,
		Tier = tier,
		Target = target,
		Current = current,
		Ratio = ratio,
		IsReady = isReady,
		IsAllClaimed = isAllClaimed,
	}
end

local function refreshUI(profile: Types.PlayerProfileData?)
	for _, meta in ipairs(BRANCH_ORDER) do
		local cardRef = leftCards[meta.Branch]
		if cardRef then
			local snap = getBranchSnapshot(meta, profile)
			cardRef.DescLabel.Text = if snap.IsAllClaimed
				then string.format("Tier %d/%d Completed!", snap.TotalTiers, snap.TotalTiers)
				else string.format("Tier %d/%d: %s", snap.TierIndex, snap.TotalTiers, meta.FormatDescription(snap.Tier))
			cardRef.RewardPill.Text = meta.FormatRewardPill(snap.Tier)
			cardRef.ProgressText.Text = string.format("%s / %s", AnimeTheme.FormatCompact(snap.Current), AnimeTheme.FormatCompact(snap.Target))
			cardRef.SegBar.SetProgress(snap.Ratio)
			cardRef.SegBar.SetFillColor(if snap.IsReady or snap.IsAllClaimed then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.Achievements.Neon)

			local isSel = (meta.Branch == selectedBranch)
			if isSel then
				cardRef.Stroke.Color = AnimeTheme.Colors.Equipment.Neon
				cardRef.Stroke.Thickness = 2.4
			elseif snap.IsReady then
				cardRef.Stroke.Color = AnimeTheme.Colors.TextGreen
				cardRef.Stroke.Thickness = 2.0
			else
				cardRef.Stroke.Color = Color3.fromHex("#25304A")
				cardRef.Stroke.Thickness = 1.5
			end
		end
	end

	-- Right Detail Panel
	local selMeta = BRANCH_ORDER[1]
	for _, m in ipairs(BRANCH_ORDER) do
		if m.Branch == selectedBranch then
			selMeta = m
			break
		end
	end
	local snap = getBranchSnapshot(selMeta, profile)

	if detailCategoryLabel then
		detailCategoryLabel.Text = string.format("Permanent Milestone | Tier %d / %d", snap.TierIndex, snap.TotalTiers)
	end
	if detailTitleLabel then
		detailTitleLabel.Text = selMeta.DisplayName
	end
	if detailDescLabel then
		detailDescLabel.Text = if snap.IsAllClaimed
			then "You have mastered every tier of this milestone!"
			else selMeta.FormatDescription(snap.Tier)
	end
	if detailPctLabel then
		detailPctLabel.Text = string.format("Progress %d%%", math.floor(snap.Ratio * 100 + 0.5))
	end
	if detailCountLabel then
		detailCountLabel.Text = string.format("%s / %s", AnimeTheme.FormatCompact(snap.Current), AnimeTheme.FormatCompact(snap.Target))
	end
	if detailRemainLabel then
		if snap.IsAllClaimed then
			detailRemainLabel.Text = "All milestone tiers completed!"
		elseif snap.IsReady then
			detailRemainLabel.Text = "Ready to claim permanent reward!"
		else
			local rem = math.max(0, snap.Target - snap.Current)
			detailRemainLabel.Text = string.format("%s more to go", AnimeTheme.FormatNumber(rem))
		end
	end
	if detailSegBar then
		detailSegBar.SetProgress(snap.Ratio)
		detailSegBar.SetFillColor(if snap.IsReady or snap.IsAllClaimed then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.Achievements.Neon)
	end
	if detailRewardText then
		detailRewardText.Text = selMeta.FormatPermanentReward(snap.Tier)
	end
	if detailClaimBtn then
		if snap.IsAllClaimed then
			detailClaimBtn.SetText("CLAIMED")
			detailClaimBtn.SetColors(AnimeTheme.Colors.ActionGreen.Dark, AnimeTheme.Colors.ShellBg)
			detailClaimBtn.SetEnabled(false)
		elseif snap.IsReady then
			detailClaimBtn.SetText("CLAIM REWARD")
			detailClaimBtn.SetColors(AnimeTheme.Colors.ActionGreen.Light, AnimeTheme.Colors.ActionGreen.Dark)
			detailClaimBtn.SetEnabled(not isClaiming)
		else
			detailClaimBtn.SetText("In Progress")
			detailClaimBtn.SetColors(AnimeTheme.Colors.ActionSlate.Light, AnimeTheme.Colors.ActionSlate.Dark)
			detailClaimBtn.SetEnabled(false)
		end
	end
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
		HeaderStyle = "HexagonOrange",
		Size = UDim2.fromOffset(820, 485),
		OnOpened = function()
			refreshUI(UIComponents.GetProfile())
		end,
	})

	-- Left Column (54%): Scrollable 5 Milestone Cards
	local leftList = Instance.new("ScrollingFrame")
	leftList.Position = UDim2.fromOffset(0, 0)
	leftList.Size = UDim2.new(0.54, -6, 1, 0)
	leftList.BackgroundColor3 = Color3.fromHex("#0B0F19")
	leftList.BorderSizePixel = 0
	leftList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	leftList.CanvasSize = UDim2.new(0, 0, 0, 0)
	leftList.ScrollBarThickness = 5
	leftList.ZIndex = 46
	leftList.Parent = shell.ContentArea
	AnimeTheme.AddCorner(leftList, UDim.new(0, 12))
	AnimeTheme.AddStroke(leftList, 1.5, AnimeTheme.Colors.Divider, 0)

	local lLayout = Instance.new("UIListLayout")
	lLayout.FillDirection = Enum.FillDirection.Vertical
	lLayout.Padding = UDim.new(0, 8)
	lLayout.SortOrder = Enum.SortOrder.LayoutOrder
	lLayout.Parent = leftList

	local lPad = Instance.new("UIPadding")
	lPad.PaddingTop = UDim.new(0, 8)
	lPad.PaddingLeft = UDim.new(0, 8)
	lPad.PaddingRight = UDim.new(0, 8)
	lPad.PaddingBottom = UDim.new(0, 8)
	lPad.Parent = leftList

	for idx, meta in ipairs(BRANCH_ORDER) do
		local card = Instance.new("TextButton")
		card.Name = "AchieveCard_" .. meta.Branch
		card.LayoutOrder = idx
		card.Text = ""
		card.AutoButtonColor = false
		card.Size = UDim2.new(1, 0, 0, 76)
		card.BackgroundColor3 = Color3.fromHex("#0E1320")
		card.ZIndex = 47
		card.Parent = leftList
		AnimeTheme.AddCorner(card, UDim.new(0, 10))
		local cStroke = AnimeTheme.AddStroke(card, 1.5, Color3.fromHex("#25304A"), 0)

		local tagLbl = Instance.new("TextLabel")
		tagLbl.Position = UDim2.fromOffset(12, 6)
		tagLbl.Size = UDim2.new(0.58, 0, 0, 13)
		tagLbl.BackgroundTransparency = 1
		tagLbl.Font = Enum.Font.GothamBold
		tagLbl.TextSize = 10
		tagLbl.TextXAlignment = Enum.TextXAlignment.Left
		tagLbl.TextColor3 = AnimeTheme.Colors.TextCyan
		tagLbl.Text = "Permanent Milestone"
		tagLbl.ZIndex = 48
		tagLbl.Parent = card

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.fromOffset(12, 20)
		titleLbl.Size = UDim2.new(0.60, 0, 0, 20)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.FredokaOne
		titleLbl.TextSize = 16
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		titleLbl.Text = meta.DisplayName
		titleLbl.ZIndex = 48
		titleLbl.Parent = card
		AnimeTheme.ApplyTextStroke(titleLbl, 1.6)

		local descLbl = Instance.new("TextLabel")
		descLbl.Position = UDim2.fromOffset(12, 41)
		descLbl.Size = UDim2.new(0.66, 0, 0, 14)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = Enum.Font.Gotham
		descLbl.TextSize = 11
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
		descLbl.Text = "Tier 1/3"
		descLbl.TextTruncate = Enum.TextTruncate.AtEnd
		descLbl.ZIndex = 48
		descLbl.Parent = card

		local rPill = Instance.new("TextLabel")
		rPill.AnchorPoint = Vector2.new(1, 0)
		rPill.Position = UDim2.new(1, -10, 0, 8)
		rPill.Size = UDim2.fromOffset(118, 22)
		rPill.BackgroundColor3 = AnimeTheme.Colors.Achievements.TintBg
		rPill.Font = Enum.Font.GothamBold
		rPill.TextSize = 10
		rPill.TextColor3 = AnimeTheme.Colors.TextGold
		rPill.Text = "+0%"
		rPill.ZIndex = 48
		rPill.Parent = card
		AnimeTheme.AddCorner(rPill, UDim.new(1, 0))
		AnimeTheme.AddStroke(rPill, 1.2, AnimeTheme.Colors.Achievements.Neon, 0.35)

		local segBar = AnimeTheme.CreateSegmentedProgressBar(
			card,
			UDim2.new(0, 12, 1, -16),
			UDim2.new(1, -110, 0, 9),
			5,
			AnimeTheme.Colors.Achievements.Neon,
			48
		)

		local progLbl = Instance.new("TextLabel")
		progLbl.AnchorPoint = Vector2.new(1, 1)
		progLbl.Position = UDim2.new(1, -10, 1, -4)
		progLbl.Size = UDim2.fromOffset(88, 16)
		progLbl.BackgroundTransparency = 1
		progLbl.Font = Enum.Font.GothamBold
		progLbl.TextSize = 10
		progLbl.TextXAlignment = Enum.TextXAlignment.Right
		progLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		progLbl.Text = "0 / 1"
		progLbl.ZIndex = 48
		progLbl.Parent = card

		leftCards[meta.Branch] = {
			Meta = meta,
			Button = card,
			Stroke = cStroke,
			DescLabel = descLbl,
			RewardPill = rPill,
			ProgressText = progLbl,
			SegBar = segBar,
		}

		card.MouseButton1Click:Connect(function()
			selectedBranch = meta.Branch
			refreshUI(UIComponents.GetProfile())
		end)
	end

	-- Right Column (44%): Detail & Claim Panel
	local rightPanel = Instance.new("Frame")
	rightPanel.Position = UDim2.new(0.54, 8, 0, 0)
	rightPanel.Size = UDim2.new(0.46, -8, 1, 0)
	rightPanel.BackgroundColor3 = Color3.fromHex("#0B0F19")
	rightPanel.ZIndex = 46
	rightPanel.Parent = shell.ContentArea
	AnimeTheme.AddCorner(rightPanel, UDim.new(0, 12))
	AnimeTheme.AddStroke(rightPanel, 1.6, AnimeTheme.Colors.Achievements.Neon, 0.35)

	detailCategoryLabel = Instance.new("TextLabel")
	detailCategoryLabel.Position = UDim2.fromOffset(18, 16)
	detailCategoryLabel.Size = UDim2.new(1, -36, 0, 18)
	detailCategoryLabel.BackgroundTransparency = 1
	detailCategoryLabel.Font = Enum.Font.GothamBold
	detailCategoryLabel.TextSize = 12
	detailCategoryLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailCategoryLabel.TextColor3 = AnimeTheme.Colors.TextCyan
	detailCategoryLabel.Text = "Permanent Milestone"
	detailCategoryLabel.ZIndex = 48
	detailCategoryLabel.Parent = rightPanel

	detailTitleLabel = Instance.new("TextLabel")
	detailTitleLabel.Position = UDim2.fromOffset(18, 36)
	detailTitleLabel.Size = UDim2.new(1, -36, 0, 28)
	detailTitleLabel.BackgroundTransparency = 1
	detailTitleLabel.Font = Enum.Font.FredokaOne
	detailTitleLabel.TextSize = 22
	detailTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailTitleLabel.TextColor3 = AnimeTheme.Colors.TextPrimary
	detailTitleLabel.Text = "Online Time"
	detailTitleLabel.ZIndex = 48
	detailTitleLabel.Parent = rightPanel
	AnimeTheme.ApplyTextStroke(detailTitleLabel, 1.8)

	detailDescLabel = Instance.new("TextLabel")
	detailDescLabel.Position = UDim2.fromOffset(18, 68)
	detailDescLabel.Size = UDim2.new(1, -36, 0, 36)
	detailDescLabel.BackgroundTransparency = 1
	detailDescLabel.Font = Enum.Font.Gotham
	detailDescLabel.TextSize = 13
	detailDescLabel.TextWrapped = true
	detailDescLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailDescLabel.TextYAlignment = Enum.TextYAlignment.Top
	detailDescLabel.TextColor3 = AnimeTheme.Colors.TextSecondary
	detailDescLabel.Text = ""
	detailDescLabel.ZIndex = 48
	detailDescLabel.Parent = rightPanel

	-- Progress Box (10-Segment Bar)
	local progBox = Instance.new("Frame")
	progBox.Position = UDim2.fromOffset(18, 114)
	progBox.Size = UDim2.new(1, -36, 0, 76)
	progBox.BackgroundColor3 = AnimeTheme.Colors.CardBg
	progBox.ZIndex = 47
	progBox.Parent = rightPanel
	AnimeTheme.AddCorner(progBox, UDim.new(0, 10))
	AnimeTheme.AddStroke(progBox, 1.4, AnimeTheme.Colors.Divider, 0)

	detailPctLabel = Instance.new("TextLabel")
	detailPctLabel.Position = UDim2.fromOffset(12, 8)
	detailPctLabel.Size = UDim2.new(0.5, 0, 0, 18)
	detailPctLabel.BackgroundTransparency = 1
	detailPctLabel.Font = Enum.Font.GothamBold
	detailPctLabel.TextSize = 12
	detailPctLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailPctLabel.TextColor3 = AnimeTheme.Colors.TextGold
	detailPctLabel.Text = "Progress 0%"
	detailPctLabel.ZIndex = 48
	detailPctLabel.Parent = progBox

	detailCountLabel = Instance.new("TextLabel")
	detailCountLabel.Position = UDim2.new(0.5, 0, 0, 8)
	detailCountLabel.Size = UDim2.new(0.5, -12, 0, 18)
	detailCountLabel.BackgroundTransparency = 1
	detailCountLabel.Font = Enum.Font.FredokaOne
	detailCountLabel.TextSize = 13
	detailCountLabel.TextXAlignment = Enum.TextXAlignment.Right
	detailCountLabel.TextColor3 = AnimeTheme.Colors.TextPrimary
	detailCountLabel.Text = "0 / 1"
	detailCountLabel.ZIndex = 48
	detailCountLabel.Parent = progBox

	detailSegBar = AnimeTheme.CreateSegmentedProgressBar(
		progBox,
		UDim2.fromOffset(12, 32),
		UDim2.new(1, -24, 0, 16),
		10,
		AnimeTheme.Colors.Achievements.Neon,
		48
	)

	detailRemainLabel = Instance.new("TextLabel")
	detailRemainLabel.Position = UDim2.fromOffset(12, 53)
	detailRemainLabel.Size = UDim2.new(1, -24, 0, 16)
	detailRemainLabel.BackgroundTransparency = 1
	detailRemainLabel.Font = Enum.Font.Gotham
	detailRemainLabel.TextSize = 11
	detailRemainLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailRemainLabel.TextColor3 = AnimeTheme.Colors.TextSecondary
	detailRemainLabel.Text = ""
	detailRemainLabel.ZIndex = 48
	detailRemainLabel.Parent = progBox

	-- Permanent Reward Showcase Box (76x76 double-neon icon + labels)
	local rewBox = Instance.new("Frame")
	rewBox.Position = UDim2.fromOffset(18, 206)
	rewBox.Size = UDim2.new(1, -36, 0, 120)
	rewBox.BackgroundColor3 = AnimeTheme.Colors.CardBg
	rewBox.ZIndex = 47
	rewBox.Parent = rightPanel
	AnimeTheme.AddCorner(rewBox, UDim.new(0, 10))
	AnimeTheme.AddStroke(rewBox, 1.5, AnimeTheme.Colors.Units.Neon, 0.35)

	local rwHeader = Instance.new("TextLabel")
	rwHeader.Position = UDim2.fromOffset(12, 8)
	rwHeader.Size = UDim2.new(1, -24, 0, 16)
	rwHeader.BackgroundTransparency = 1
	rwHeader.Font = Enum.Font.GothamBold
	rwHeader.TextSize = 11
	rwHeader.TextXAlignment = Enum.TextXAlignment.Left
	rwHeader.TextColor3 = AnimeTheme.Colors.TextGold
	rwHeader.Text = "PERMANENT REWARD"
	rwHeader.ZIndex = 48
	rwHeader.Parent = rewBox

	local _, rwIconInner = AnimeTheme.CreateDoubleNeonFrame(
		rewBox,
		UDim2.fromOffset(74, 74),
		UDim2.fromOffset(14, 32),
		AnimeTheme.Colors.Units.Neon,
		AnimeTheme.Colors.Units.TintBg,
		10,
		48
	)
	local rwHolder = Instance.new("Frame")
	rwHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	rwHolder.Position = UDim2.fromScale(0.5, 0.5)
	rwHolder.Size = UDim2.fromScale(0.76, 0.76)
	rwHolder.BackgroundTransparency = 1
	rwHolder.ZIndex = 50
	rwHolder.Parent = rwIconInner
	AnimeIcons.DrawAchieveScroll(rwHolder)

	detailRewardText = Instance.new("TextLabel")
	detailRewardText.Position = UDim2.fromOffset(102, 34)
	detailRewardText.Size = UDim2.new(1, -114, 0, 72)
	detailRewardText.BackgroundTransparency = 1
	detailRewardText.Font = Enum.Font.FredokaOne
	detailRewardText.TextSize = 16
	detailRewardText.TextWrapped = true
	detailRewardText.TextXAlignment = Enum.TextXAlignment.Left
	detailRewardText.TextYAlignment = Enum.TextYAlignment.Center
	detailRewardText.TextColor3 = AnimeTheme.Colors.TextPrimary
	detailRewardText.Text = "+0.05x Luck"
	detailRewardText.ZIndex = 48
	detailRewardText.Parent = rewBox
	AnimeTheme.ApplyTextStroke(detailRewardText, 1.6)

	-- Bottom Full-Width Claim Button (Height 46)
	detailClaimBtn = AnimeTheme.CreateJuicyButtonHandle({
		Parent = rightPanel,
		Position = UDim2.new(0, 18, 1, -60),
		Size = UDim2.new(1, -36, 0, 46),
		Text = "In Progress",
		TextSize = 17,
		LightColor = AnimeTheme.Colors.ActionGreen.Light,
		DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
		ZIndex = 49,
		OnClick = function()
			if isClaiming then
				return
			end
			isClaiming = true
			refreshUI(UIComponents.GetProfile())
			task.spawn(function()
				local ok, res = pcall(function()
					return Remotes.GetFunction(Remotes.FunctionNames.ClaimAchievement):InvokeServer(selectedBranch)
				end)
				isClaiming = false
				if ok and type(res) == "table" then
					local success = res.Success == true
					UIComponents.ShowToast(tostring(res.Message or (if success then "Achievement claimed!" else "Not ready")), if success then "Success" else "Warning")
				else
					UIComponents.ShowToast("Failed to claim achievement.", "Error")
				end
				refreshUI(UIComponents.GetProfile())
			end)
		end,
	})
end

function AchievementsModalUI.Start()
	if isStarted then
		return
	end
	isStarted = true

	UIComponents.EnsureProfileSyncStarted()
	UIComponents.OnProfileChanged(refreshUI)
end

return AchievementsModalUI
