--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local AnimeTheme = require(script.Parent.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.Parent.AnimeIcons)
local LivingUIMotion = require(script.Parent.Parent.LivingUIMotion)
local UIComponents = require(script.Parent.Parent.UIComponents)
local GlassPrimitives = require(script.Parent.GlassPrimitives)

export type AchievementsTabPanelHandle = {
	Root: Frame,
	SetVisible: (visible: boolean) -> (),
	Refresh: (profile: Types.PlayerProfileData?) -> (),
}

type BranchMeta = {
	Branch: Types.AchievementBranch,
	DisplayName: string,
	ArtKey: string,
	AccentColor: Color3,
	GetProgress: (ach: any) -> number,
	FormatDescription: (tier: any) -> string,
	FormatRewardPill: (tier: any) -> string,
	FormatPermanentReward: (tier: any) -> string,
}

type LeftCardRef = {
	Meta: BranchMeta,
	Panel: GlassPrimitives.GlassPanelHandle,
	Button: TextButton,
	HoverHandle: GlassPrimitives.HoverScaleHandle,
	IconStroke: UIStroke,
	IconSpotlight: Frame,
	PhaseDeg: number,
	DescLabel: TextLabel,
	RewardPill: TextLabel,
	ProgressText: TextLabel,
	ProgBar: GlassPrimitives.ProgressBarHandle,
}

local BRANCH_ORDER: { BranchMeta } = {
	{
		Branch = "Playtime",
		DisplayName = "Online Time",
		ArtKey = "Summon_ShopLuck",
		AccentColor = Color3.fromHex("#38BDF8"),
		GetProgress = function(ach: any): number
			return ach.PlaytimeSeconds or 0
		end,
		FormatDescription = function(tier: any): string
			local secs = tier.Threshold or 0
			if secs >= 3600 then
				return string.format("Online %gh", secs / 3600)
			end
			return string.format("Online %dm", math.floor(secs / 60))
		end,
		FormatRewardPill = function(tier: any): string
			return string.format("+%gx Luck", tier.BonusValue or 0)
		end,
		FormatPermanentReward = function(tier: any): string
			return string.format("+%gx Luck\n+%d Gems", tier.BonusValue or 0, tier.GemsReward or 0)
		end,
	},
	{
		Branch = "Kills",
		DisplayName = "Kill Monsters",
		ArtKey = "Equip_Weapon",
		AccentColor = Color3.fromHex("#F87171"),
		GetProgress = function(ach: any): number
			return ach.MonstersKilled or 0
		end,
		FormatDescription = function(tier: any): string
			return string.format("Kill %s monsters", AnimeTheme.FormatNumber(tier.Threshold or 0))
		end,
		FormatRewardPill = function(tier: any): string
			return string.format("+%d%% DMG", math.floor((tier.BonusValue or 0) * 100 + 0.5))
		end,
		FormatPermanentReward = function(tier: any): string
			return string.format("+%d%% Unit DMG\n+%d Gems", math.floor((tier.BonusValue or 0) * 100 + 0.5), tier.GemsReward or 0)
		end,
	},
	{
		Branch = "TowerFloor",
		DisplayName = "Climb Tower",
		ArtKey = "Summon_ShopPack",
		AccentColor = Color3.fromHex("#FAC14D"),
		GetProgress = function(ach: any): number
			return ach.HighestTowerFloor or 0
		end,
		FormatDescription = function(tier: any): string
			return string.format("Reach Floor %d", tier.Threshold or 0)
		end,
		FormatRewardPill = function(tier: any): string
			return string.format("+%d%% Coin", math.floor((tier.BonusValue or 0) * 100 + 0.5))
		end,
		FormatPermanentReward = function(tier: any): string
			return string.format("+%d%% TowerCoin\n+%d Gems", math.floor((tier.BonusValue or 0) * 100 + 0.5), tier.GemsReward or 0)
		end,
	},
	{
		Branch = "Summons",
		DisplayName = "Roll Banner",
		ArtKey = "Store_RemoteSummon",
		AccentColor = Color3.fromHex("#C084FC"),
		GetProgress = function(ach: any): number
			return ach.TotalSummons or 0
		end,
		FormatDescription = function(tier: any): string
			return string.format("Summon %s times", AnimeTheme.FormatNumber(tier.Threshold or 0))
		end,
		FormatRewardPill = function(tier: any): string
			return string.format("+%d Bag", tier.BagBonus or 0)
		end,
		FormatPermanentReward = function(tier: any): string
			return string.format("+%d Bag Space\n+%d Gems", tier.BagBonus or 0, tier.GemsReward or 0)
		end,
	},
	{
		Branch = "TowerBosses",
		DisplayName = "Slay Bosses",
		ArtKey = "Summon_ShopMythic",
		AccentColor = Color3.fromHex("#4ADE80"),
		GetProgress = function(ach: any): number
			return ach.TotalBossesCleared or 0
		end,
		FormatDescription = function(tier: any): string
			return string.format("Defeat %s Bosses", AnimeTheme.FormatNumber(tier.Threshold or 0))
		end,
		FormatRewardPill = function(tier: any): string
			return string.format("+%d%% HP", math.floor((tier.BonusValue or 0) * 100 + 0.5))
		end,
		FormatPermanentReward = function(tier: any): string
			return string.format("+%d%% Squad HP\n+%d Gems", math.floor((tier.BonusValue or 0) * 100 + 0.5), tier.GemsReward or 0)
		end,
	},
}

local function formatBranchValue(branch: Types.AchievementBranch, val: number): string
	if branch == "Playtime" then
		if val >= 3600 then
			local hrs = val / 3600
			if math.abs(hrs - math.floor(hrs + 0.5)) < 0.05 then
				return string.format("%dh", math.floor(hrs + 0.5))
			end
			return string.format("%.1fh", hrs)
		end
		return string.format("%dm", math.floor(val / 60))
	end
	return AnimeTheme.FormatCompact(val)
end

local AchievementsTabPanel = {}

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

function AchievementsTabPanel.Create(parent: Instance, playSFX: (string) -> ()): AchievementsTabPanelHandle
	local root = Instance.new("Frame")
	root.Name = "AchievementsTabRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Visible = false
	root.ZIndex = 44
	root.Parent = parent

	local isPanelVisible = false
	local isClaiming = false
	local selectedBranch: Types.AchievementBranch = "Playtime"
	local lastDetailArtKey = ""
	local leftCards: { [Types.AchievementBranch]: LeftCardRef } = {}

	-- Left Column (54%): 5 Milestone Branch Cards (strict 14px inner padding)
	local leftPanel = GlassPrimitives.CreateGlassPanel(root, {
		Name = "AchieveLeftList",
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.new(0.54, -20, 1, -20),
		BackgroundColor = AnimeTheme.Colors.CardBg,
		BackgroundTransparency = 0.08,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = AnimeTheme.Colors.Divider,
		StrokeThickness = 1.5,
		StrokeTransparency = 0.35,
		ClipsDescendants = true,
		ZIndex = 45,
	})

	local leftList = Instance.new("ScrollingFrame")
	leftList.Position = UDim2.fromOffset(14, 14)
	leftList.Size = UDim2.new(1, -28, 1, -28)
	leftList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	leftList.CanvasSize = UDim2.new(0, 0, 0, 0)
	leftList.ZIndex = 46
	leftList.Parent = leftPanel.Frame
	GlassPrimitives.StyleScrollFrame(leftList)

	local lLayout = Instance.new("UIListLayout")
	lLayout.FillDirection = Enum.FillDirection.Vertical
	lLayout.Padding = UDim.new(0, 10)
	lLayout.SortOrder = Enum.SortOrder.LayoutOrder
	lLayout.Parent = leftList

	local lPad = Instance.new("UIPadding")
	lPad.PaddingTop = UDim.new(0, 2)
	lPad.PaddingBottom = UDim.new(0, 4)
	lPad.PaddingLeft = UDim.new(0, 2)
	lPad.PaddingRight = UDim.new(0, 2)
	lPad.Parent = leftList

	-- Right Column (46%): Detail & Claim Glass Panel
	local rightPanel = GlassPrimitives.CreateGlassPanel(root, {
		Name = "AchieveDetailPanel",
		Position = UDim2.new(0.54, 6, 0, 8),
		Size = UDim2.new(0.46, -20, 1, -20),
		BackgroundColor = AnimeTheme.Colors.CardBg,
		BackgroundTransparency = 0.08,
		CornerRadius = UDim.new(0, 8),
		StrokeColor = AnimeTheme.Colors.Divider,
		StrokeThickness = 1.5,
		StrokeTransparency = 0.35,
		ClipsDescendants = true,
		ZIndex = 45,
	})

	local detailCategoryLabel = Instance.new("TextLabel")
	detailCategoryLabel.Position = UDim2.fromOffset(20, 18)
	detailCategoryLabel.Size = UDim2.new(1, -40, 0, 18)
	detailCategoryLabel.BackgroundTransparency = 1
	detailCategoryLabel.Font = Enum.Font.BuilderSansBold
	detailCategoryLabel.TextSize = 14
	detailCategoryLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailCategoryLabel.TextColor3 = AnimeTheme.Colors.TextCyan
	detailCategoryLabel.Text = "Permanent Milestone"
	detailCategoryLabel.ZIndex = 47
	detailCategoryLabel.Parent = rightPanel.Frame

	local detailTitleLabel = Instance.new("TextLabel")
	detailTitleLabel.Position = UDim2.fromOffset(20, 40)
	detailTitleLabel.Size = UDim2.new(1, -40, 0, 30)
	detailTitleLabel.BackgroundTransparency = 1
	detailTitleLabel.Font = Enum.Font.BuilderSansExtraBold
	detailTitleLabel.TextSize = 27
	detailTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailTitleLabel.TextColor3 = Color3.new(1, 1, 1)
	detailTitleLabel.Text = "Online Time"
	detailTitleLabel.ZIndex = 47
	detailTitleLabel.Parent = rightPanel.Frame
	GlassPrimitives.ApplyDropShadow(detailTitleLabel, 2, 0.45)

	local detailDescLabel = Instance.new("TextLabel")
	detailDescLabel.Position = UDim2.fromOffset(20, 74)
	detailDescLabel.Size = UDim2.new(1, -40, 0, 36)
	detailDescLabel.BackgroundTransparency = 1
	detailDescLabel.Font = Enum.Font.BuilderSansBold
	detailDescLabel.TextSize = 15
	detailDescLabel.TextWrapped = true
	detailDescLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailDescLabel.TextYAlignment = Enum.TextYAlignment.Top
	detailDescLabel.TextColor3 = AnimeTheme.Colors.TextSecondary
	detailDescLabel.Text = ""
	detailDescLabel.ZIndex = 47
	detailDescLabel.Parent = rightPanel.Frame

	local progBox = GlassPrimitives.CreateGlassPanel(rightPanel.Frame, {
		Position = UDim2.fromOffset(20, 122),
		Size = UDim2.new(1, -40, 0, 82),
		BackgroundColor = AnimeTheme.Colors.SlotBg,
		BackgroundTransparency = 0.12,
		CornerRadius = UDim.new(0, 6),
		StrokeColor = AnimeTheme.Colors.WellBorder,
		StrokeThickness = 1.0,
		StrokeTransparency = 0.45,
		ZIndex = 47,
	})

	local detailPctLabel = Instance.new("TextLabel")
	detailPctLabel.Position = UDim2.fromOffset(14, 10)
	detailPctLabel.Size = UDim2.new(0.5, 0, 0, 18)
	detailPctLabel.BackgroundTransparency = 1
	detailPctLabel.Font = Enum.Font.BuilderSansBold
	detailPctLabel.TextSize = 14
	detailPctLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailPctLabel.TextColor3 = AnimeTheme.Colors.TextGold
	detailPctLabel.Text = "Progress 0%"
	detailPctLabel.ZIndex = 49
	detailPctLabel.Parent = progBox.Frame

	local detailCountLabel = Instance.new("TextLabel")
	detailCountLabel.Position = UDim2.new(0.5, 0, 0, 10)
	detailCountLabel.Size = UDim2.new(0.5, -14, 0, 18)
	detailCountLabel.BackgroundTransparency = 1
	detailCountLabel.Font = Enum.Font.BuilderSansExtraBold
	detailCountLabel.TextSize = 15
	detailCountLabel.TextXAlignment = Enum.TextXAlignment.Right
	detailCountLabel.TextColor3 = AnimeTheme.Colors.TextPrimary
	detailCountLabel.Text = "0 / 1"
	detailCountLabel.ZIndex = 49
	detailCountLabel.Parent = progBox.Frame

	local detailProgBar = GlassPrimitives.CreateProgressBar(
		progBox.Frame,
		UDim2.new(1, -28, 0, 16),
		UDim2.fromOffset(14, 34),
		AnimeTheme.Colors.Achievements.Neon,
		49
	)

	local detailRemainLabel = Instance.new("TextLabel")
	detailRemainLabel.Position = UDim2.fromOffset(14, 56)
	detailRemainLabel.Size = UDim2.new(1, -28, 0, 16)
	detailRemainLabel.BackgroundTransparency = 1
	detailRemainLabel.Font = Enum.Font.BuilderSansBold
	detailRemainLabel.TextSize = 13
	detailRemainLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailRemainLabel.TextColor3 = AnimeTheme.Colors.TextSecondary
	detailRemainLabel.Text = ""
	detailRemainLabel.ZIndex = 49
	detailRemainLabel.Parent = progBox.Frame

	local rewBox = GlassPrimitives.CreateGlassPanel(rightPanel.Frame, {
		Position = UDim2.fromOffset(20, 220),
		Size = UDim2.new(1, -40, 0, 126),
		BackgroundColor = AnimeTheme.Colors.SlotBg,
		BackgroundTransparency = 0.12,
		CornerRadius = UDim.new(0, 6),
		StrokeColor = AnimeTheme.Colors.WellBorder,
		StrokeThickness = 1.0,
		StrokeTransparency = 0.45,
		ZIndex = 47,
	})

	local rwHeader = Instance.new("TextLabel")
	rwHeader.Position = UDim2.fromOffset(14, 10)
	rwHeader.Size = UDim2.new(1, -28, 0, 16)
	rwHeader.BackgroundTransparency = 1
	rwHeader.Font = Enum.Font.BuilderSansBold
	rwHeader.TextSize = 13
	rwHeader.TextXAlignment = Enum.TextXAlignment.Left
	rwHeader.TextColor3 = AnimeTheme.Colors.TextGold
	rwHeader.Text = "REWARD"
	rwHeader.ZIndex = 49
	rwHeader.Parent = rewBox.Frame

	local rwSlot = GlassPrimitives.CreateGlassPanel(rewBox.Frame, {
		Position = UDim2.fromOffset(14, 34),
		Size = UDim2.fromOffset(76, 76),
		BackgroundColor = Color3.fromHex("#08080D"),
		BackgroundTransparency = 0.12,
		CornerRadius = UDim.new(0, 10),
		StrokeColor = Color3.new(1, 1, 1),
		StrokeThickness = 2.0,
		StrokeTransparency = 0,
		ClipsDescendants = true,
		ZIndex = 48,
	})
	LivingUIMotion.AttachRotatingGradient(rwSlot.Stroke, LivingUIMotion.Palettes.IridescentSlot, 50, 0)
	local detailRewardSpotlight = GlassPrimitives.CreateRadialSpotlight(rwSlot.Frame, AnimeTheme.Colors.Achievements.Neon, 49, 0.90, 0.50)
	local detailRewardIcon = AnimeIcons.CreateImage(rwSlot.Frame, "Summon_ShopLuck", {
		Name = "RewardIconAI",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.76, 0.76),
		DropShadow = false,
		ZIndex = 50,
	})

	local function getSelectedBranchMeta(): BranchMeta
		for _, m in ipairs(BRANCH_ORDER) do
			if m.Branch == selectedBranch then
				return m
			end
		end
		return BRANCH_ORDER[1]
	end

	UIComponents.BindHoverTooltip(rwSlot.Frame, function(): UIComponents.HoverTooltipSpec?
		local selMeta = getSelectedBranchMeta()
		local snap = getBranchSnapshot(selMeta, UIComponents.GetProfile())
		return {
			Owner = rwSlot.Frame,
			Title = selMeta.DisplayName .. " Reward",
			Subtitle = string.format("Milestone Tier %d / %d", snap.TierIndex, snap.TotalTiers),
			SubtitleColor = selMeta.AccentColor,
			AccentColor = selMeta.AccentColor,
			IconKey = selMeta.ArtKey,
			Description = selMeta.FormatPermanentReward(snap.Tier),
			Tags = {
				{ Text = selMeta.FormatRewardPill(snap.Tier), Color = AnimeTheme.Colors.TextGold },
				{ Text = "+" .. tostring(snap.Tier.GemsReward or 0) .. " Gems", Color = AnimeTheme.Colors.TextCyan },
			},
			FooterText = if snap.IsAllClaimed
				then "All milestone tiers claimed!"
				elseif snap.IsReady then "READY TO CLAIM!"
				else string.format("Progress: %d%%", math.floor(snap.Ratio * 100 + 0.5)),
		}
	end)

	local detailRewardText = Instance.new("TextLabel")
	detailRewardText.Position = UDim2.fromOffset(104, 34)
	detailRewardText.Size = UDim2.new(1, -118, 0, 38)
	detailRewardText.BackgroundTransparency = 1
	detailRewardText.Font = Enum.Font.BuilderSansExtraBold
	detailRewardText.TextSize = 18
	detailRewardText.TextWrapped = true
	detailRewardText.TextXAlignment = Enum.TextXAlignment.Left
	detailRewardText.TextYAlignment = Enum.TextYAlignment.Center
	detailRewardText.TextColor3 = AnimeTheme.Colors.TextPrimary
	detailRewardText.Text = "+0.05x Permanent Luck"
	detailRewardText.ZIndex = 49
	detailRewardText.Parent = rewBox.Frame

	local gemRewardPill = GlassPrimitives.CreateGlassPanel(rewBox.Frame, {
		Position = UDim2.fromOffset(104, 76),
		Size = UDim2.fromOffset(124, 28),
		BackgroundColor = Color3.fromRGB(16, 22, 34),
		BackgroundTransparency = 0.20,
		CornerRadius = UDim.new(0, 6),
		StrokeThickness = 1.0,
		StrokeTransparency = 0.80,
		ZIndex = 49,
	})
	AnimeIcons.CreateImage(gemRewardPill.Frame, "Store_MineOre", {
		Name = "AchGemIcon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		Tint = Color3.fromRGB(56, 224, 255),
		DropShadow = false,
		ZIndex = 50,
	})
	local detailGemsRewardLabel = Instance.new("TextLabel")
	detailGemsRewardLabel.Position = UDim2.fromOffset(30, 0)
	detailGemsRewardLabel.Size = UDim2.new(1, -36, 1, 0)
	detailGemsRewardLabel.BackgroundTransparency = 1
	detailGemsRewardLabel.Font = Enum.Font.BuilderSansExtraBold
	detailGemsRewardLabel.TextSize = 15
	detailGemsRewardLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailGemsRewardLabel.TextColor3 = Color3.fromRGB(125, 211, 252)
	detailGemsRewardLabel.Text = "+0"
	detailGemsRewardLabel.ZIndex = 50
	detailGemsRewardLabel.Parent = gemRewardPill.Frame

	local detailClaimBtn: GlassPrimitives.GlassButtonHandle
	local claimSheen: Frame? = nil

	local function refresh(profile: Types.PlayerProfileData?)
		if not isPanelVisible then
			return
		end

		for _, meta in ipairs(BRANCH_ORDER) do
			local cardRef = leftCards[meta.Branch]
			if cardRef then
				local snap = getBranchSnapshot(meta, profile)
				cardRef.DescLabel.Text = if snap.IsAllClaimed
					then string.format("MAX (%d/%d)", snap.TotalTiers, snap.TotalTiers)
					else string.format("Tier %d/%d  |  %s", snap.TierIndex, snap.TotalTiers, meta.FormatDescription(snap.Tier))
				cardRef.RewardPill.Text = meta.FormatRewardPill(snap.Tier)
				cardRef.ProgressText.Text = string.format(
					"%s / %s",
					formatBranchValue(meta.Branch, snap.Current),
					formatBranchValue(meta.Branch, snap.Target)
				)
				cardRef.ProgBar.SetProgress(snap.Ratio)
				cardRef.ProgBar.SetFillColor(
					if snap.IsReady or snap.IsAllClaimed then AnimeTheme.Colors.TextGreen else meta.AccentColor
				)

				-- Iridescent rotating slot border on claimable or high-tier milestone icon slots
				local useIridescent = snap.IsReady or snap.IsAllClaimed or snap.TierIndex >= 3
				local existingRot = cardRef.IconStroke:FindFirstChild("LivingRotGradient")
				if useIridescent then
					cardRef.IconStroke.Color = Color3.new(1, 1, 1)
					cardRef.IconStroke.Thickness = 2.0
					cardRef.IconStroke.Transparency = 0
					if not existingRot then
						LivingUIMotion.AttachRotatingGradient(cardRef.IconStroke, LivingUIMotion.Palettes.IridescentSlot, 50, cardRef.PhaseDeg)
					end
				else
					if existingRot then
						existingRot:Destroy()
					end
					cardRef.IconStroke.Color = meta.AccentColor
					cardRef.IconStroke.Thickness = 1.5
					cardRef.IconStroke.Transparency = 0.12
				end
				GlassPrimitives.SetRadialSpotlightColor(cardRef.IconSpotlight, if snap.IsReady then AnimeTheme.Colors.TextGreen else meta.AccentColor)

				if meta.Branch == selectedBranch then
					cardRef.HoverHandle.SetBaseStroke(meta.AccentColor, 1.8, 0.08)
				elseif snap.IsReady then
					cardRef.HoverHandle.SetBaseStroke(AnimeTheme.Colors.TextGreen, 1.8, 0.08)
				else
					cardRef.HoverHandle.SetBaseStroke(Color3.fromHex("#2D2D3A"), 1.0, 0.45)
				end
			end
		end

		local selMeta = getSelectedBranchMeta()
		local snap = getBranchSnapshot(selMeta, profile)

		if lastDetailArtKey ~= selMeta.ArtKey then
			lastDetailArtKey = selMeta.ArtKey
			AnimeIcons.SetImageKey(detailRewardIcon, selMeta.ArtKey, false)
		end
		GlassPrimitives.SetRadialSpotlightColor(detailRewardSpotlight, if snap.IsReady then AnimeTheme.Colors.TextGreen else selMeta.AccentColor)
		detailCategoryLabel.Text = string.format("Tier %d / %d", snap.TierIndex, snap.TotalTiers)
		detailCategoryLabel.TextColor3 = selMeta.AccentColor
		detailTitleLabel.Text = selMeta.DisplayName
		detailDescLabel.Text = if snap.IsAllClaimed
			then "Max tier completed"
			else selMeta.FormatDescription(snap.Tier)
		detailPctLabel.Text = string.format("%d%%", math.floor(snap.Ratio * 100 + 0.5))
		detailCountLabel.Text = string.format(
			"%s / %s",
			formatBranchValue(selMeta.Branch, snap.Current),
			formatBranchValue(selMeta.Branch, snap.Target)
		)

		if snap.IsAllClaimed then
			detailRemainLabel.Text = ""
		elseif snap.IsReady then
			detailRemainLabel.Text = "Ready to claim"
		else
			local rem = math.max(0, snap.Target - snap.Current)
			detailRemainLabel.Text = string.format("%s left", formatBranchValue(selMeta.Branch, rem))
		end

		detailProgBar.SetProgress(snap.Ratio)
		detailProgBar.SetFillColor(
			if snap.IsReady or snap.IsAllClaimed then AnimeTheme.Colors.TextGreen else selMeta.AccentColor
		)
		local permFull = selMeta.FormatPermanentReward(snap.Tier)
		local firstLine = string.split(permFull, "\n")[1] or permFull
		detailRewardText.Text = firstLine
		detailGemsRewardLabel.Text = string.format("+%d", tonumber(snap.Tier.GemsReward) or 0)

		if snap.IsAllClaimed then
			detailClaimBtn.SetText("CLAIMED")
			detailClaimBtn.SetEnabled(false)
			if claimSheen then
				claimSheen.Visible = false
			end
		elseif snap.IsReady then
			detailClaimBtn.SetText("CLAIM REWARD")
			detailClaimBtn.SetPreset("Green")
			detailClaimBtn.SetEnabled(not isClaiming)
			if claimSheen then
				claimSheen.Visible = not isClaiming
			end
		else
			detailClaimBtn.SetText("In Progress")
			detailClaimBtn.SetEnabled(false)
			if claimSheen then
				claimSheen.Visible = false
			end
		end
	end

	detailClaimBtn = GlassPrimitives.CreateGlassButton({
		Parent = rightPanel.Frame,
		Name = "ClaimAchievementBtn",
		Position = UDim2.new(0, 20, 1, -66),
		Size = UDim2.new(1, -40, 0, 48),
		Text = "In Progress",
		TextSize = 18,
		Preset = "Green",
		IsPrimaryCTA = true,
		CornerRadius = UDim.new(0, 10),
		ZIndex = 48,
		OnClick = function()
			if isClaiming then
				return
			end
			isClaiming = true
			refresh(UIComponents.GetProfile())
			task.spawn(function()
				local ok, res = pcall(function()
					return Remotes.GetFunction(Remotes.FunctionNames.ClaimAchievement):InvokeServer(selectedBranch)
				end)
				isClaiming = false
				if ok and type(res) == "table" then
					local success = res.Success == true
					UIComponents.ShowToast(
						tostring(res.Message or (if success then "Achievement claimed!" else "Not ready")),
						if success then "Success" else "Warning"
					)
					playSFX(if success then "LevelUp" else "Error")
				else
					UIComponents.ShowToast("Failed to claim achievement.", "Error")
				end
				refresh(UIComponents.GetProfile())
			end)
		end,
	})
	claimSheen = LivingUIMotion.AttachSpecularSheen(detailClaimBtn.Button, 3.2, 0.28)
	if claimSheen then
		claimSheen.Visible = false
	end

	for idx, meta in ipairs(BRANCH_ORDER) do
		local phaseDeg = ((idx - 1) * 72) % 360
		local btn = Instance.new("TextButton")
		btn.Name = "AchieveCard_" .. meta.Branch
		btn.LayoutOrder = idx
		btn.Size = UDim2.new(1, 0, 0, 82)
		btn.BackgroundTransparency = 1
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.ZIndex = 47
		btn.Parent = leftList

		local cardPanel = GlassPrimitives.CreateGlassPanel(btn, {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor = Color3.fromHex("#0B0B10"),
			BackgroundTransparency = 0.08,
			CornerRadius = UDim.new(0, 8),
			StrokeColor = Color3.fromHex("#2D2D3A"),
			StrokeThickness = 1.0,
			StrokeTransparency = 0.45,
			ZIndex = 47,
		})
		local hoverHandle = GlassPrimitives.AttachHoverScale(btn, cardPanel.Stroke, 1.02)

		local iconSlot = GlassPrimitives.CreateGlassPanel(cardPanel.Frame, {
			Position = UDim2.new(0, 12, 0.5, -27),
			Size = UDim2.fromOffset(54, 54),
			BackgroundColor = Color3.fromHex("#08080D"),
			BackgroundTransparency = 0.12,
			CornerRadius = UDim.new(0, 8),
			StrokeColor = meta.AccentColor,
			StrokeThickness = 1.5,
			StrokeTransparency = 0.12,
			ClipsDescendants = true,
			ZIndex = 48,
		})
		local iconSpotlight = GlassPrimitives.CreateRadialSpotlight(iconSlot.Frame, meta.AccentColor, 49, 0.88, 0.50)
		AnimeIcons.CreateImage(iconSlot.Frame, meta.ArtKey, {
			Name = "BranchIconAI",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.82, 0.82),
			DropShadow = true,
			ZIndex = 50,
		})

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.fromOffset(76, 8)
		titleLbl.Size = UDim2.new(1, -206, 0, 20)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.BuilderSansExtraBold
		titleLbl.TextSize = 17
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		titleLbl.Text = meta.DisplayName
		titleLbl.ZIndex = 49
		titleLbl.Parent = cardPanel.Frame
		GlassPrimitives.ApplyTextConstraint(titleLbl, 12, 18)
		GlassPrimitives.ApplyTextStroke(titleLbl, 1.8)

		local descLbl = Instance.new("TextLabel")
		descLbl.Position = UDim2.fromOffset(76, 30)
		descLbl.Size = UDim2.new(1, -88, 0, 16)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = Enum.Font.BuilderSansBold
		descLbl.TextSize = 13
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.TextColor3 = AnimeTheme.Colors.TextSecondary
		descLbl.Text = "Tier 1/3"
		descLbl.TextTruncate = Enum.TextTruncate.AtEnd
		descLbl.ZIndex = 49
		descLbl.Parent = cardPanel.Frame

		local rPillBox = GlassPrimitives.CreateGlassPanel(cardPanel.Frame, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 8),
			Size = UDim2.fromOffset(124, 24),
			BackgroundColor = meta.AccentColor:Lerp(Color3.fromHex("#08080D"), 0.82),
			BackgroundTransparency = 0.14,
			CornerRadius = UDim.new(0, 6),
			StrokeColor = meta.AccentColor,
			StrokeThickness = 1.2,
			StrokeTransparency = 0.20,
			ZIndex = 49,
		})
		local rPill = Instance.new("TextLabel")
		rPill.Position = UDim2.fromOffset(4, 0)
		rPill.Size = UDim2.new(1, -8, 1, 0)
		rPill.BackgroundTransparency = 1
		rPill.Font = Enum.Font.BuilderSansExtraBold
		rPill.TextSize = 12
		rPill.TextColor3 = meta.AccentColor:Lerp(Color3.new(1, 1, 1), 0.30)
		rPill.Text = "+0%"
		rPill.ZIndex = 50
		rPill.Parent = rPillBox.Frame
		GlassPrimitives.ApplyTextConstraint(rPill, 10, 13)
		GlassPrimitives.ApplyTextStroke(rPill, 1.4)

		local progBar = GlassPrimitives.CreateProgressBar(
			cardPanel.Frame,
			UDim2.new(1, -186, 0, 12),
			UDim2.new(0, 76, 1, -22),
			meta.AccentColor,
			49
		)

		local progLbl = Instance.new("TextLabel")
		progLbl.AnchorPoint = Vector2.new(1, 1)
		progLbl.Position = UDim2.new(1, -12, 1, -8)
		progLbl.Size = UDim2.fromOffset(86, 16)
		progLbl.BackgroundTransparency = 1
		progLbl.Font = Enum.Font.BuilderSansBold
		progLbl.TextSize = 12
		progLbl.TextXAlignment = Enum.TextXAlignment.Right
		progLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
		progLbl.Text = "0 / 1"
		progLbl.ZIndex = 49
		progLbl.Parent = cardPanel.Frame

		leftCards[meta.Branch] = {
			Meta = meta,
			Panel = cardPanel,
			Button = btn,
			HoverHandle = hoverHandle,
			IconStroke = iconSlot.Stroke,
			IconSpotlight = iconSpotlight,
			PhaseDeg = phaseDeg,
			DescLabel = descLbl,
			RewardPill = rPill,
			ProgressText = progLbl,
			ProgBar = progBar,
		}

		UIComponents.BindHoverTooltip(btn, function(): UIComponents.HoverTooltipSpec?
			local snap = getBranchSnapshot(meta, UIComponents.GetProfile())
			return {
				Owner = btn,
				Title = meta.DisplayName,
				Subtitle = string.format("Milestone Tier %d / %d", snap.TierIndex, snap.TotalTiers),
				SubtitleColor = meta.AccentColor,
				AccentColor = if snap.IsReady then AnimeTheme.Colors.TextGreen else meta.AccentColor,
				IconKey = meta.ArtKey,
				Description = if snap.IsAllClaimed
					then "All tiers of this permanent milestone have been claimed!"
					else meta.FormatDescription(snap.Tier),
				Tags = {
					{ Text = meta.FormatRewardPill(snap.Tier), Color = AnimeTheme.Colors.TextGold },
					{ Text = "+" .. tostring(snap.Tier.GemsReward or 0) .. " Gems", Color = AnimeTheme.Colors.TextCyan },
				},
				Stats = {
					{
						Label = "PROGRESS",
						Value = string.format("%d%%", math.floor(snap.Ratio * 100 + 0.5)),
						Color = if snap.IsReady or snap.IsAllClaimed then AnimeTheme.Colors.TextGreen else meta.AccentColor,
					},
					{
						Label = "CURRENT",
						Value = string.format("%s/%s", AnimeTheme.FormatCompact(snap.Current), AnimeTheme.FormatCompact(snap.Target)),
						Color = Color3.new(1, 1, 1),
					},
				},
				FooterText = if snap.IsAllClaimed
					then "Milestone Mastered!"
					elseif snap.IsReady then "READY TO CLAIM — Click to claim reward!"
					else "Click to view permanent bonus details",
			}
		end)

		btn.Activated:Connect(function()
			playSFX("Button")
			selectedBranch = meta.Branch
			refresh(UIComponents.GetProfile())
		end)
	end

	return {
		Root = root,
		SetVisible = function(visible: boolean)
			isPanelVisible = visible
			root.Visible = visible
			if visible then
				refresh(UIComponents.GetProfile())
			else
				UIComponents.HideHoverTooltip()
			end
		end,
		Refresh = function(profile: Types.PlayerProfileData?)
			if isPanelVisible then
				refresh(profile)
			end
		end,
	}
end

return AchievementsTabPanel

