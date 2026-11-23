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
	ArtKey: string,
	GetProgress: (ach: any) -> number,
	FormatDescription: (tier: any) -> string,
	FormatRewardPill: (tier: any) -> string,
	FormatPermanentReward: (tier: any) -> string,
}

type LeftCardRef = {
	Meta: BranchMeta,
	Button: TextButton,
	CardFrameImg: ImageLabel?,
	DescLabel: TextLabel,
	RewardPill: TextLabel,
	ProgressText: TextLabel,
	ProgBar: AnimeTheme.ProgressBarHandle,
}

local BRANCH_ORDER: { BranchMeta } = {
	{
		Branch = "Playtime",
		DisplayName = "Online Time",
		ArtKey = "Achieve_Online",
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
		ArtKey = "Achieve_Kills",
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
		ArtKey = "Achieve_Trial",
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
		ArtKey = "Achieve_Eggs",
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
		ArtKey = "Achieve_Raids",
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
local modalShell: UIComponents.ModalShellHandle? = nil
local lastDetailArtKey: string = ""

local leftCards: { [Types.AchievementBranch]: LeftCardRef } = {}

-- Right Detail Panel Refs
local detailCategoryLabel: TextLabel? = nil
local detailTitleLabel: TextLabel? = nil
local detailDescLabel: TextLabel? = nil
local detailPctLabel: TextLabel? = nil
local detailCountLabel: TextLabel? = nil
local detailRemainLabel: TextLabel? = nil
local detailProgBar: AnimeTheme.ProgressBarHandle? = nil
local detailRewardText: TextLabel? = nil
local detailRewardIcon: ImageLabel? = nil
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
			cardRef.ProgBar.SetProgress(snap.Ratio)
			cardRef.ProgBar.SetFillColor(if snap.IsReady or snap.IsAllClaimed then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.Achievements.Neon)

			if cardRef.CardFrameImg then
				if meta.Branch == selectedBranch then
					cardRef.CardFrameImg.ImageColor3 = AnimeTheme.Colors.Equipment.Neon
				elseif snap.IsReady then
					cardRef.CardFrameImg.ImageColor3 = AnimeTheme.Colors.TextGreen
				else
					cardRef.CardFrameImg.ImageColor3 = AnimeTheme.Colors.Divider
				end
			end
		end
	end

	local selMeta = BRANCH_ORDER[1]
	for _, m in ipairs(BRANCH_ORDER) do
		if m.Branch == selectedBranch then
			selMeta = m
			break
		end
	end
	local snap = getBranchSnapshot(selMeta, profile)

	if detailRewardIcon and lastDetailArtKey ~= selMeta.ArtKey then
		lastDetailArtKey = selMeta.ArtKey
		AnimeIcons.SetImageKey(detailRewardIcon, selMeta.ArtKey, false)
	end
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
	if detailProgBar then
		detailProgBar.SetProgress(snap.Ratio)
		detailProgBar.SetFillColor(if snap.IsReady or snap.IsAllClaimed then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.Achievements.Neon)
	end
	if detailRewardText then
		detailRewardText.Text = selMeta.FormatPermanentReward(snap.Tier)
	end
	if detailClaimBtn then
		if snap.IsAllClaimed then
			detailClaimBtn.SetText("CLAIMED")
			detailClaimBtn.SetColors(AnimeTheme.Colors.ActionGreen.Dark, AnimeTheme.Colors.ShellBg)
			detailClaimBtn.SetEnabled(false)
			AnimeTheme.AttachBreathingCTA(detailClaimBtn.Button, false)
		elseif snap.IsReady then
			detailClaimBtn.SetText("CLAIM REWARD")
			detailClaimBtn.SetColors(AnimeTheme.Colors.ActionGreen.Light, AnimeTheme.Colors.ActionGreen.Dark)
			detailClaimBtn.SetEnabled(not isClaiming)
			AnimeTheme.AttachBreathingCTA(detailClaimBtn.Button, not isClaiming)
		else
			detailClaimBtn.SetText("In Progress")
			detailClaimBtn.SetColors(AnimeTheme.Colors.ActionSlate.Light, AnimeTheme.Colors.ActionSlate.Dark)
			detailClaimBtn.SetEnabled(false)
			AnimeTheme.AttachBreathingCTA(detailClaimBtn.Button, false)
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
		Size = UDim2.fromOffset(820, 485),
		OnOpened = function()
			refreshUI(UIComponents.GetProfile())
		end,
	})
	modalShell = shell

	-- Left Column (54%): 5 AI Achievement Cards
	local leftPanel = AnimeTheme.CreateInnerCard(
		shell.ContentArea,
		UDim2.new(0.54, -6, 1, 0),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.Divider,
		46
	)

	local leftList = Instance.new("ScrollingFrame")
	leftList.Position = UDim2.fromOffset(4, 4)
	leftList.Size = UDim2.new(1, -8, 1, -8)
	leftList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	leftList.CanvasSize = UDim2.new(0, 0, 0, 0)
	leftList.ZIndex = 47
	leftList.Parent = leftPanel
	AnimeTheme.StyleScrollingFrame(leftList)

	local lLayout = Instance.new("UIListLayout")
	lLayout.FillDirection = Enum.FillDirection.Vertical
	lLayout.Padding = UDim.new(0, 8)
	lLayout.SortOrder = Enum.SortOrder.LayoutOrder
	lLayout.Parent = leftList

	local lPad = Instance.new("UIPadding")
	lPad.PaddingTop = UDim.new(0, 10)
	lPad.PaddingLeft = UDim.new(0, 10)
	lPad.PaddingRight = UDim.new(0, 10)
	lPad.PaddingBottom = UDim.new(0, 10)
	lPad.Parent = leftList

	for idx, meta in ipairs(BRANCH_ORDER) do
		local card = Instance.new("TextButton")
		card.Name = "AchieveCard_" .. meta.Branch
		card.LayoutOrder = idx
		card.Text = ""
		card.AutoButtonColor = false
		card.BackgroundTransparency = 1
		card.Size = UDim2.new(1, 0, 0, 76)
		card.ZIndex = 47
		card.Parent = leftList

		local cardFrame = AnimeTheme.CreateInnerCard(
			card,
			UDim2.fromScale(1, 1),
			UDim2.fromOffset(0, 0),
			AnimeTheme.Colors.Divider,
			47
		)
		local frameImg = cardFrame:FindFirstChild("ChromeFrame") :: ImageLabel?

		local iconSlot = AnimeTheme.CreateSlotCard(
			cardFrame,
			UDim2.fromOffset(54, 54),
			UDim2.new(0, 10, 0.5, -27),
			AnimeTheme.Colors.Achievements.Neon,
			48,
			AnimeTheme.Colors.Achievements.TintBg
		)
		local branchIcon = AnimeIcons.CreateImage(iconSlot.Inner, meta.ArtKey, {
			Name = "BranchIconAI",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.84, 0.84),
			DropShadow = true,
			ZIndex = 50,
		})
		AnimeTheme.AttachCardHover(card, cardFrame:FindFirstChildOfClass("UIStroke"), branchIcon, 1.0)

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.fromOffset(72, 7)
		titleLbl.Size = UDim2.new(1, -196, 0, 20)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.FredokaOne
		titleLbl.TextSize = 15
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		titleLbl.Text = meta.DisplayName
		titleLbl.ZIndex = 49
		titleLbl.Parent = cardFrame
		AnimeTheme.ApplyTextConstraint(titleLbl, 10, 15)
		AnimeTheme.ApplyTextStroke(titleLbl, 1.6)

		local descLbl = Instance.new("TextLabel")
		descLbl.Position = UDim2.fromOffset(72, 28)
		descLbl.Size = UDim2.new(1, -84, 0, 15)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = Enum.Font.GothamBold
		descLbl.TextSize = 11
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
		descLbl.Text = "Tier 1/3"
		descLbl.TextTruncate = Enum.TextTruncate.AtEnd
		descLbl.ZIndex = 49
		descLbl.Parent = cardFrame

		local rPillBox = AnimeTheme.CreateInnerCard(
			cardFrame,
			UDim2.fromOffset(110, 22),
			UDim2.new(1, -10, 0, 7),
			AnimeTheme.Colors.Achievements.Neon,
			49,
			Vector2.new(1, 0)
		)
		local rPill = Instance.new("TextLabel")
		rPill.Position = UDim2.fromOffset(4, 0)
		rPill.Size = UDim2.new(1, -8, 1, 0)
		rPill.BackgroundTransparency = 1
		rPill.Font = Enum.Font.GothamBlack
		rPill.TextSize = 10
		rPill.TextColor3 = AnimeTheme.Colors.TextGold
		rPill.Text = "+0%"
		rPill.ZIndex = 51
		rPill.Parent = rPillBox
		AnimeTheme.ApplyTextConstraint(rPill, 7, 10)

		local progBar = AnimeTheme.CreateProgressBar(
			cardFrame,
			UDim2.new(0, 72, 1, -21),
			UDim2.new(1, -182, 0, 12),
			AnimeTheme.Colors.Achievements.Neon,
			49
		)

		local progLbl = Instance.new("TextLabel")
		progLbl.AnchorPoint = Vector2.new(1, 1)
		progLbl.Position = UDim2.new(1, -10, 1, -7)
		progLbl.Size = UDim2.fromOffset(82, 16)
		progLbl.BackgroundTransparency = 1
		progLbl.Font = Enum.Font.GothamBold
		progLbl.TextSize = 10
		progLbl.TextXAlignment = Enum.TextXAlignment.Right
		progLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		progLbl.Text = "0 / 1"
		progLbl.ZIndex = 49
		progLbl.Parent = cardFrame

		leftCards[meta.Branch] = {
			Meta = meta,
			Button = card,
			CardFrameImg = frameImg,
			DescLabel = descLbl,
			RewardPill = rPill,
			ProgressText = progLbl,
			ProgBar = progBar,
		}

		card.MouseButton1Click:Connect(function()
			selectedBranch = meta.Branch
			refreshUI(UIComponents.GetProfile())
		end)
	end

	-- Right Column (46%): Detail & Claim Panel
	local rightPanel = AnimeTheme.CreateInnerCard(
		shell.ContentArea,
		UDim2.new(0.46, -8, 1, 0),
		UDim2.new(0.54, 8, 0, 0),
		AnimeTheme.Colors.Achievements.Neon,
		46
	)

	detailCategoryLabel = Instance.new("TextLabel")
	detailCategoryLabel.Position = UDim2.fromOffset(18, 16)
	detailCategoryLabel.Size = UDim2.new(1, -36, 0, 18)
	detailCategoryLabel.BackgroundTransparency = 1
	detailCategoryLabel.Font = Enum.Font.GothamBold
	detailCategoryLabel.TextSize = 12
	detailCategoryLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailCategoryLabel.TextColor3 = AnimeTheme.Colors.TextCyan
	detailCategoryLabel.Text = "Permanent Milestone"
	detailCategoryLabel.ZIndex = 49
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
	detailTitleLabel.ZIndex = 49
	detailTitleLabel.Parent = rightPanel
	AnimeTheme.ApplyTextStroke(detailTitleLabel, 1.8)

	detailDescLabel = Instance.new("TextLabel")
	detailDescLabel.Position = UDim2.fromOffset(18, 68)
	detailDescLabel.Size = UDim2.new(1, -36, 0, 36)
	detailDescLabel.BackgroundTransparency = 1
	detailDescLabel.Font = Enum.Font.GothamBold
	detailDescLabel.TextSize = 13
	detailDescLabel.TextWrapped = true
	detailDescLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailDescLabel.TextYAlignment = Enum.TextYAlignment.Top
	detailDescLabel.TextColor3 = AnimeTheme.Colors.TextSecondary
	detailDescLabel.Text = ""
	detailDescLabel.ZIndex = 49
	detailDescLabel.Parent = rightPanel

	local progBox = AnimeTheme.CreateInnerCard(
		rightPanel,
		UDim2.new(1, -36, 0, 76),
		UDim2.fromOffset(18, 114),
		AnimeTheme.Colors.Divider,
		48
	)

	detailPctLabel = Instance.new("TextLabel")
	detailPctLabel.Position = UDim2.fromOffset(12, 8)
	detailPctLabel.Size = UDim2.new(0.5, 0, 0, 18)
	detailPctLabel.BackgroundTransparency = 1
	detailPctLabel.Font = Enum.Font.GothamBold
	detailPctLabel.TextSize = 12
	detailPctLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailPctLabel.TextColor3 = AnimeTheme.Colors.TextGold
	detailPctLabel.Text = "Progress 0%"
	detailPctLabel.ZIndex = 50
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
	detailCountLabel.ZIndex = 50
	detailCountLabel.Parent = progBox

	detailProgBar = AnimeTheme.CreateProgressBar(
		progBox,
		UDim2.fromOffset(12, 31),
		UDim2.new(1, -24, 0, 16),
		AnimeTheme.Colors.Achievements.Neon,
		50
	)

	detailRemainLabel = Instance.new("TextLabel")
	detailRemainLabel.Position = UDim2.fromOffset(12, 53)
	detailRemainLabel.Size = UDim2.new(1, -24, 0, 16)
	detailRemainLabel.BackgroundTransparency = 1
	detailRemainLabel.Font = Enum.Font.GothamBold
	detailRemainLabel.TextSize = 11
	detailRemainLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailRemainLabel.TextColor3 = AnimeTheme.Colors.TextSecondary
	detailRemainLabel.Text = ""
	detailRemainLabel.ZIndex = 50
	detailRemainLabel.Parent = progBox

	-- Permanent Reward Showcase Box
	local rewBox = AnimeTheme.CreateInnerCard(
		rightPanel,
		UDim2.new(1, -36, 0, 120),
		UDim2.fromOffset(18, 206),
		AnimeTheme.Colors.Units.Neon,
		48
	)

	local rwHeader = Instance.new("TextLabel")
	rwHeader.Position = UDim2.fromOffset(12, 8)
	rwHeader.Size = UDim2.new(1, -24, 0, 16)
	rwHeader.BackgroundTransparency = 1
	rwHeader.Font = Enum.Font.GothamBold
	rwHeader.TextSize = 11
	rwHeader.TextXAlignment = Enum.TextXAlignment.Left
	rwHeader.TextColor3 = AnimeTheme.Colors.TextGold
	rwHeader.Text = "PERMANENT REWARD"
	rwHeader.ZIndex = 50
	rwHeader.Parent = rewBox

	local rwSlot = AnimeTheme.CreateSlotCard(
		rewBox,
		UDim2.fromOffset(74, 74),
		UDim2.fromOffset(14, 32),
		AnimeTheme.Colors.Units.Neon,
		49,
		AnimeTheme.Colors.Units.TintBg
	)
	detailRewardIcon = AnimeIcons.CreateImage(rwSlot.Inner, "Achieve_Online", {
		Name = "RewardIconAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.84, 0.84),
		DropShadow = true,
		ZIndex = 51,
	})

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
	detailRewardText.ZIndex = 50
	detailRewardText.Parent = rewBox
	AnimeTheme.ApplyTextStroke(detailRewardText, 1.6)

	detailClaimBtn = AnimeTheme.CreateJuicyButtonHandle({
		Parent = rightPanel,
		Position = UDim2.new(0, 18, 1, -60),
		Size = UDim2.new(1, -36, 0, 46),
		Text = "In Progress",
		TextSize = 17,
		LightColor = AnimeTheme.Colors.ActionGreen.Light,
		DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
		SparkOnClick = true,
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
	UIComponents.OnProfileChanged(function(profile: Types.PlayerProfileData)
		if not modalShell or not modalShell.IsOpen() then
			return
		end
		refreshUI(profile)
	end)
end

return AchievementsModalUI
