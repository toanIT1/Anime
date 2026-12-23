--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local AnimeTheme = require(script.Parent.Parent.AnimeTheme)
local UITheme = require(script.Parent.Parent.UITheme)
local Palette = UITheme.Palette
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
	ProgressSpec: UITheme.GradientSpec,
	GetProgress: (ach: any, profile: Types.PlayerProfileData?) -> number,
	FormatDescription: (tier: any) -> string,
	FormatRewardPill: (tier: any) -> string,
	FormatPermanentReward: (tier: any) -> string,
}

type LeftCardRef = {
	Meta: BranchMeta,
	Panel: GlassPrimitives.GlassPanelHandle,
	Button: TextButton,
	HoverHandle: GlassPrimitives.HoverScaleHandle,
	IconSpotlight: Frame,
	TierBadge: TextLabel,
	ReadyDot: Frame,
	ProgFill: Frame,
	ProgFillGradient: UIGradient,
}

local BRANCH_ORDER: { BranchMeta } = {
	{
		Branch = "Playtime",
		DisplayName = "Online Time",
		ArtKey = "Profile_Playtime",
		AccentColor = Palette.Accents.Cyan.Base,
		ProgressSpec = UITheme.Gradients.ProgressCyan,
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
		AccentColor = Palette.Accents.Red.Base,
		ProgressSpec = UITheme.Gradients.ProgressRed,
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
		ArtKey = "Profile_BestFloor",
		AccentColor = Palette.Accents.Gold.Base,
		ProgressSpec = UITheme.Gradients.ProgressGold,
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
		AccentColor = Palette.Accents.Purple.Base,
		ProgressSpec = UITheme.Gradients.ProgressPurple,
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
		AccentColor = Palette.Accents.Green.Base,
		ProgressSpec = UITheme.Gradients.ProgressGreen,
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
	{
		Branch = "UnitIndex",
		DisplayName = "Unit Index",
		ArtKey = "Index",
		AccentColor = Palette.Accents.Cyan.Base,
		ProgressSpec = UITheme.Gradients.ProgressCyan,
		GetProgress = function(_ach: any, profile: Types.PlayerProfileData?): number
			local disc = if profile and profile.DiscoveredIndex then profile.DiscoveredIndex else {}
			local count = 0
			local seen: { [string]: boolean } = {}
			for _, def in pairs(GameConfig.Units) do
				if def.IsBaseIndexUnit == true and not seen[def.Id] then
					seen[def.Id] = true
					if disc[def.Id] == true then
						count += 1
					end
				end
			end
			return count
		end,
		FormatDescription = function(tier: any): string
			return string.format("Discover %d Units in Index", tier.Threshold or 0)
		end,
		FormatRewardPill = function(tier: any): string
			local pct = math.floor((tier.BonusValue or 0) * 100 + 0.5)
			return string.format("+%d%% DMG/HP", pct)
		end,
		FormatPermanentReward = function(tier: any): string
			local pct = math.floor((tier.BonusValue or 0) * 100 + 0.5)
			return string.format("+%d%% DMG & HP\n+%d Gems", pct, tier.GemsReward or 0)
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
	local current = if ach then math.max(0, math.floor(meta.GetProgress(ach, profile))) else 0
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
		BackgroundColor = Palette.Surfaces.Glass,
		BackgroundTransparency = 0.22,
		CornerRadius = UITheme.Radii.Panel,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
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

	local lGrid = Instance.new("UIGridLayout")
	lGrid.CellSize = UDim2.fromOffset(220, 126)
	lGrid.CellPadding = UDim2.fromOffset(12, 12)
	lGrid.SortOrder = Enum.SortOrder.LayoutOrder
	lGrid.Parent = leftList

	local function updateAchieveGridCellSize()
		local rawW = leftList.AbsoluteSize.X
		local rawH = leftList.AbsoluteSize.Y
		if rawW <= 40 then
			return
		end
		local uiScaleVal = 1
		local anc: Instance? = leftList.Parent
		while anc do
			if anc.Name == "ModalLayer" then
				local sc = anc:FindFirstChildOfClass("UIScale")
				if sc and sc.Scale > 0.05 then
					uiScaleVal = sc.Scale
				end
				break
			end
			anc = anc.Parent
		end
		local availW = (rawW / uiScaleVal) - 20
		local availH = (rawH / uiScaleVal) - 20
		local cols = 2
		local rows = 3
		local padX = 12
		local padY = 12
		local cellW = math.clamp(math.floor((availW - padX * (cols - 1)) / cols), 160, 420)
		local cellH = math.clamp(math.floor((availH - padY * (rows - 1)) / rows), 104, 180)
		lGrid.CellSize = UDim2.fromOffset(cellW, cellH)
	end
	leftList:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateAchieveGridCellSize)
	task.defer(updateAchieveGridCellSize)

	local lPad = Instance.new("UIPadding")
	lPad.PaddingTop = UDim.new(0, 4)
	lPad.PaddingBottom = UDim.new(0, 8)
	lPad.PaddingLeft = UDim.new(0, 4)
	lPad.PaddingRight = UDim.new(0, 10)
	lPad.Parent = leftList

	-- Right Column (46%): Detail & Claim Glass Panel
	local rightPanel = GlassPrimitives.CreateGlassPanel(root, {
		Name = "AchieveDetailPanel",
		Position = UDim2.new(0.54, 6, 0, 8),
		Size = UDim2.new(0.46, -20, 1, -20),
		BackgroundColor = Palette.Surfaces.Glass,
		BackgroundTransparency = 0.22,
		CornerRadius = UITheme.Radii.Panel,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ClipsDescendants = true,
		ZIndex = 45,
	})

	local detailCategoryLabel = Instance.new("TextLabel")
	detailCategoryLabel.Position = UDim2.fromOffset(20, 16)
	detailCategoryLabel.Size = UDim2.new(1, -40, 0, 22)
	detailCategoryLabel.BackgroundTransparency = 1
	detailCategoryLabel.Font = UITheme.Fonts.Secondary
	detailCategoryLabel.TextSize = UITheme.Typography.Scale.Caption.Size
	detailCategoryLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailCategoryLabel.TextColor3 = Palette.Text.Cyan
	detailCategoryLabel.Text = "Permanent Milestone"
	detailCategoryLabel.ZIndex = 47
	detailCategoryLabel.Parent = rightPanel.Frame

	local detailTitleLabel = Instance.new("TextLabel")
	detailTitleLabel.Position = UDim2.fromOffset(20, 42)
	detailTitleLabel.Size = UDim2.new(1, -40, 0, 30)
	detailTitleLabel.BackgroundTransparency = 1
	detailTitleLabel.Font = UITheme.Fonts.Primary
	detailTitleLabel.TextSize = UITheme.Typography.Scale.H2.Size
	detailTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailTitleLabel.TextColor3 = Palette.Text.Primary
	detailTitleLabel.TextStrokeTransparency = 1
	detailTitleLabel.Text = "Online Time"
	detailTitleLabel.ZIndex = 47
	detailTitleLabel.Parent = rightPanel.Frame

	local detailDescLabel = Instance.new("TextLabel")
	detailDescLabel.Position = UDim2.fromOffset(20, 74)
	detailDescLabel.Size = UDim2.new(1, -40, 0, 36)
	detailDescLabel.BackgroundTransparency = 1
	detailDescLabel.Font = UITheme.Fonts.Secondary
	detailDescLabel.TextSize = UITheme.Typography.Scale.Body.Size
	detailDescLabel.TextWrapped = true
	detailDescLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailDescLabel.TextYAlignment = Enum.TextYAlignment.Top
	detailDescLabel.TextColor3 = Palette.Text.Secondary
	detailDescLabel.TextStrokeTransparency = 1
	detailDescLabel.Text = ""
	detailDescLabel.ZIndex = 47
	detailDescLabel.Parent = rightPanel.Frame

	local progBox = GlassPrimitives.CreateGlassPanel(rightPanel.Frame, {
		Position = UDim2.fromOffset(20, 122),
		Size = UDim2.new(1, -40, 0, 82),
		BackgroundColor = Palette.Surfaces.Inset,
		BackgroundTransparency = 0.28,
		CornerRadius = UITheme.Radii.Row,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ZIndex = 47,
	})

	local detailPctLabel = Instance.new("TextLabel")
	detailPctLabel.Position = UDim2.fromOffset(14, 10)
	detailPctLabel.Size = UDim2.new(0.5, -14, 0, 18)
	detailPctLabel.BackgroundTransparency = 1
	detailPctLabel.Font = UITheme.Fonts.Secondary
	detailPctLabel.TextSize = UITheme.Typography.Scale.Caption.Size
	detailPctLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailPctLabel.TextColor3 = Palette.Text.Primary
	detailPctLabel.TextStrokeTransparency = 1
	detailPctLabel.Text = "Progress 0%"
	detailPctLabel.ZIndex = 49
	detailPctLabel.Parent = progBox.Frame

	local detailCountLabel = Instance.new("TextLabel")
	detailCountLabel.Position = UDim2.new(0.5, 0, 0, 10)
	detailCountLabel.Size = UDim2.new(0.5, -14, 0, 18)
	detailCountLabel.BackgroundTransparency = 1
	detailCountLabel.Font = UITheme.Fonts.Primary
	detailCountLabel.TextSize = UITheme.Typography.Scale.Body.Size
	detailCountLabel.TextXAlignment = Enum.TextXAlignment.Right
	detailCountLabel.TextColor3 = Palette.Text.Primary
	detailCountLabel.TextStrokeTransparency = 1
	detailCountLabel.Text = "0 / 1"
	detailCountLabel.ZIndex = 49
	detailCountLabel.Parent = progBox.Frame

	-- Star Rail progress bar (Bible §3.1): pill track on Surfaces.Track with a
	-- 1px inset stroke, gradient fill from UITheme.Gradients.Progress*.
	local detailProgTrack = Instance.new("Frame")
	detailProgTrack.Name = "DetailProgTrack"
	detailProgTrack.Position = UDim2.fromOffset(14, 36)
	detailProgTrack.Size = UDim2.new(1, -28, 0, UITheme.Metrics.ProgressThin)
	detailProgTrack.BackgroundColor3 = Palette.Surfaces.Track
	detailProgTrack.BackgroundTransparency = 0.05
	detailProgTrack.BorderSizePixel = 0
	detailProgTrack.ClipsDescendants = true
	detailProgTrack.ZIndex = 49
	detailProgTrack.Parent = progBox.Frame
	local detailProgTrackCorner = Instance.new("UICorner")
	detailProgTrackCorner.CornerRadius = UDim.new(1, 0)
	detailProgTrackCorner.Parent = detailProgTrack
	local detailProgTrackStroke = Instance.new("UIStroke")
	detailProgTrackStroke.Thickness = UITheme.StrokePresets.Inset.Thickness
	detailProgTrackStroke.Color = UITheme.StrokePresets.Inset.Color
	detailProgTrackStroke.Transparency = UITheme.StrokePresets.Inset.Transparency
	detailProgTrackStroke.Parent = detailProgTrack

	local detailProgFill = Instance.new("Frame")
	detailProgFill.Name = "DetailProgFill"
	detailProgFill.Size = UDim2.fromScale(0, 1)
	detailProgFill.BackgroundColor3 = Palette.Text.Primary
	detailProgFill.BorderSizePixel = 0
	detailProgFill.ZIndex = 50
	detailProgFill.Parent = detailProgTrack
	local detailProgFillCorner = Instance.new("UICorner")
	detailProgFillCorner.CornerRadius = UDim.new(1, 0)
	detailProgFillCorner.Parent = detailProgFill
	local detailProgFillGradient = Instance.new("UIGradient")
	detailProgFillGradient.Rotation = UITheme.Gradients.ProgressGold.Rotation
	detailProgFillGradient.Color = UITheme.Gradients.ProgressGold.Color
	detailProgFillGradient.Parent = detailProgFill

	local detailProgBar = {
		SetProgress = function(ratio: number)
			local r = math.clamp(ratio, 0, 1)
			local trackWidth = detailProgTrack.AbsoluteSize.X
			local minScale = 0
			if trackWidth > 8 then
				-- Bible §3.1: minimum visible fill so 0% never looks broken.
				minScale = math.min(6 / trackWidth, 1)
			end
			detailProgFill.Size = UDim2.fromScale(math.max(r, minScale), 1)
		end,
		SetFillGradient = function(spec: UITheme.GradientSpec)
			detailProgFillGradient.Rotation = spec.Rotation
			detailProgFillGradient.Color = spec.Color
		end,
	}

	local detailRemainLabel = Instance.new("TextLabel")
	detailRemainLabel.Position = UDim2.fromOffset(14, 56)
	detailRemainLabel.Size = UDim2.new(1, -28, 0, 16)
	detailRemainLabel.BackgroundTransparency = 1
	detailRemainLabel.Font = UITheme.Fonts.Secondary
	detailRemainLabel.TextSize = UITheme.Typography.Scale.Caption.Size
	detailRemainLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailRemainLabel.TextColor3 = Palette.Text.Secondary
	detailRemainLabel.TextStrokeTransparency = 1
	detailRemainLabel.Text = ""
	detailRemainLabel.ZIndex = 49
	detailRemainLabel.Parent = progBox.Frame

	local rewBox = GlassPrimitives.CreateGlassPanel(rightPanel.Frame, {
		Position = UDim2.fromOffset(20, 220),
		Size = UDim2.new(1, -40, 0, 126),
		BackgroundColor = Palette.Surfaces.Inset,
		BackgroundTransparency = 0.28,
		CornerRadius = UITheme.Radii.Row,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ZIndex = 47,
	})

	local rwHeader = Instance.new("TextLabel")
	rwHeader.Position = UDim2.fromOffset(14, 10)
	rwHeader.Size = UDim2.new(1, -28, 0, 16)
	rwHeader.BackgroundTransparency = 1
	rwHeader.Font = UITheme.Fonts.Secondary
	rwHeader.TextSize = UITheme.Typography.Scale.Caption.Size
	rwHeader.TextXAlignment = Enum.TextXAlignment.Left
	rwHeader.TextColor3 = Palette.Text.Secondary
	rwHeader.TextStrokeTransparency = 1
	rwHeader.Text = "REWARD"
	rwHeader.ZIndex = 49
	rwHeader.Parent = rewBox.Frame

	local rwSlot = GlassPrimitives.CreateGlassPanel(rewBox.Frame, {
		Position = UDim2.fromOffset(14, 34),
		Size = UDim2.fromOffset(76, 76),
		BackgroundColor = Palette.Surfaces.InsetDeep,
		BackgroundTransparency = 0.05,
		CornerRadius = UITheme.Radii.Slot,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ClipsDescendants = true,
		ZIndex = 48,
	})
	local detailRewardSpotlight = GlassPrimitives.CreateRadialSpotlight(rwSlot.Frame, Palette.Accents.Gold.Base, 49, 0.90, 0.50)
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
				{ Text = selMeta.FormatRewardPill(snap.Tier), Color = Palette.Text.Gold },
				{ Text = "+" .. tostring(snap.Tier.GemsReward or 0) .. " Gems", Color = Palette.Text.Cyan },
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
	detailRewardText.Font = UITheme.Fonts.Primary
	detailRewardText.TextSize = UITheme.Typography.Scale.Price.Size
	detailRewardText.TextWrapped = true
	detailRewardText.TextXAlignment = Enum.TextXAlignment.Left
	detailRewardText.TextYAlignment = Enum.TextYAlignment.Center
	detailRewardText.TextColor3 = Palette.Text.Primary
	detailRewardText.TextStrokeTransparency = 1
	detailRewardText.Text = "+0.05x Permanent Luck"
	detailRewardText.ZIndex = 49
	detailRewardText.Parent = rewBox.Frame

	local gemRewardPill = GlassPrimitives.CreateGlassPanel(rewBox.Frame, {
		Position = UDim2.fromOffset(104, 76),
		Size = UDim2.fromOffset(124, 28),
		BackgroundColor = Palette.Surfaces.Panel,
		BackgroundTransparency = 0.15,
		CornerRadius = UITheme.Radii.Pill,
		StrokeColor = UITheme.StrokePresets.Hairline.Color,
		StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
		StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
		ZIndex = 49,
	})
	AnimeIcons.CreateImage(gemRewardPill.Frame, "Summon_GemCrystal", {
		Name = "AchGemIcon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		DropShadow = false,
		ZIndex = 50,
	})
	local detailGemsRewardLabel = Instance.new("TextLabel")
	detailGemsRewardLabel.Position = UDim2.fromOffset(30, 0)
	detailGemsRewardLabel.Size = UDim2.new(1, -36, 1, 0)
	detailGemsRewardLabel.BackgroundTransparency = 1
	detailGemsRewardLabel.Font = UITheme.Fonts.Primary
	detailGemsRewardLabel.TextSize = UITheme.Typography.Scale.Body.Size
	detailGemsRewardLabel.TextXAlignment = Enum.TextXAlignment.Left
	detailGemsRewardLabel.TextColor3 = Palette.Text.Primary
	detailGemsRewardLabel.TextStrokeTransparency = 1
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
				cardRef.TierBadge.Text = if snap.IsAllClaimed
					then "MAX"
					else string.format("%d/%d", snap.TierIndex, snap.TotalTiers)
				cardRef.TierBadge.TextColor3 = if snap.IsAllClaimed or snap.IsReady
					then Palette.Text.Green
					else Palette.Text.Secondary
				cardRef.ReadyDot.Visible = snap.IsReady
				cardRef.ProgFill.Size = UDim2.fromScale(math.clamp(snap.Ratio, 0, 1), 1)
				cardRef.ProgFillGradient.Color = if snap.IsReady or snap.IsAllClaimed
					then UITheme.Gradients.ProgressGreen.Color
					else meta.ProgressSpec.Color

				GlassPrimitives.SetRadialSpotlightColor(cardRef.IconSpotlight, if snap.IsReady then Palette.Accents.Green.Base else meta.AccentColor)

				if meta.Branch == selectedBranch then
					cardRef.HoverHandle.SetBaseStroke(meta.AccentColor, 2.0, 0.05)
				elseif snap.IsReady then
					cardRef.HoverHandle.SetBaseStroke(Palette.Accents.Green.Base, 1.5, 0.10)
				else
					cardRef.HoverHandle.SetBaseStroke(
						UITheme.StrokePresets.Hairline.Color,
						UITheme.StrokePresets.Hairline.Thickness,
						UITheme.StrokePresets.Hairline.Transparency
					)
				end
			end
		end

		local selMeta = getSelectedBranchMeta()
		local snap = getBranchSnapshot(selMeta, profile)

		if lastDetailArtKey ~= selMeta.ArtKey then
			lastDetailArtKey = selMeta.ArtKey
			AnimeIcons.SetImageKey(detailRewardIcon, selMeta.ArtKey, false)
		end
		GlassPrimitives.SetRadialSpotlightColor(detailRewardSpotlight, if snap.IsReady then Palette.Accents.Green.Base else selMeta.AccentColor)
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
		detailProgBar.SetFillGradient(
			if snap.IsReady or snap.IsAllClaimed then UITheme.Gradients.ProgressGreen else selMeta.ProgressSpec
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
			detailClaimBtn.SetPreset("Gold")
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

	-- Gold CTA (Claim): text inherits ButtonPresets.Gold.TextColor = Palette.Text.OnAccent; no text stroke.
	detailClaimBtn = GlassPrimitives.CreateGlassButton({
		Parent = rightPanel.Frame,
		Name = "ClaimAchievementBtn",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -20, 1, -20),
		Size = UDim2.fromOffset(224, 44),
		Text = "In Progress",
		TextSize = UITheme.Typography.Scale.Body.Size,
		Preset = "Gold",
		IsPrimaryCTA = true,
		CornerRadius = UITheme.Radii.Button,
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
		local btn = Instance.new("TextButton")
		btn.Name = "AchieveCard_" .. meta.Branch
		btn.LayoutOrder = idx
		btn.Size = UDim2.fromOffset(118, 118)
		btn.BackgroundTransparency = 1
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.ZIndex = 47
		btn.Parent = leftList

		local cardPanel = GlassPrimitives.CreateGlassPanel(btn, {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor = Palette.Surfaces.Card,
			BackgroundTransparency = 0.24,
			CornerRadius = UITheme.Radii.Row,
			StrokeColor = UITheme.StrokePresets.Hairline.Color,
			StrokeThickness = UITheme.StrokePresets.Hairline.Thickness,
			StrokeTransparency = UITheme.StrokePresets.Hairline.Transparency,
			ClipsDescendants = true,
			ZIndex = 47,
		})
		local hoverHandle = GlassPrimitives.AttachHoverScale(btn, cardPanel.Stroke, 1.03)

		local iconSpotlight = GlassPrimitives.CreateRadialSpotlight(cardPanel.Frame, meta.AccentColor, 48, 0.84, 0.42)
		-- Star Rail card polish: subtle accent glow rising from the bottom edge.
		local bottomGlow = Instance.new("Frame")
		bottomGlow.Name = "BottomGlow"
		bottomGlow.AnchorPoint = Vector2.new(0.5, 1)
		bottomGlow.Position = UDim2.fromScale(0.5, 1)
		bottomGlow.Size = UDim2.new(1, 0, 0.38, 0)
		bottomGlow.BackgroundColor3 = meta.AccentColor
		bottomGlow.BorderSizePixel = 0
		bottomGlow.ZIndex = 47
		bottomGlow.Parent = cardPanel.Frame
		local bottomGlowGradient = Instance.new("UIGradient")
		bottomGlowGradient.Rotation = 90
		bottomGlowGradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 0.85),
		})
		bottomGlowGradient.Parent = bottomGlow
		AnimeIcons.CreateImage(cardPanel.Frame, meta.ArtKey, {
			Name = "BranchIconAI",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.38),
			Size = UDim2.fromOffset(44, 44),
			DropShadow = true,
			ZIndex = 50,
		})

		local tierBadge = Instance.new("TextLabel")
		tierBadge.Name = "TierBadge"
		tierBadge.Position = UDim2.fromOffset(7, 6)
		tierBadge.Size = UDim2.fromOffset(38, 16)
		tierBadge.BackgroundTransparency = 1
		tierBadge.Font = UITheme.Fonts.Primary
		tierBadge.TextSize = UITheme.Typography.Scale.Micro.Size
		tierBadge.TextXAlignment = Enum.TextXAlignment.Left
		tierBadge.TextColor3 = Palette.Text.Secondary
		tierBadge.TextStrokeTransparency = 1
		tierBadge.Text = "1/3"
		tierBadge.ZIndex = 51
		tierBadge.Parent = cardPanel.Frame

		local readyDot = Instance.new("Frame")
		readyDot.Name = "ReadyDot"
		readyDot.AnchorPoint = Vector2.new(1, 0)
		readyDot.Position = UDim2.new(1, -8, 0, 8)
		readyDot.Size = UDim2.fromOffset(9, 9)
		readyDot.BackgroundColor3 = Palette.Accents.Green.Base
		readyDot.BorderSizePixel = 0
		readyDot.Visible = false
		readyDot.ZIndex = 51
		readyDot.Parent = cardPanel.Frame
		local dotCorner = Instance.new("UICorner")
		dotCorner.CornerRadius = UITheme.Radii.Pill
		dotCorner.Parent = readyDot

		local titleLbl = Instance.new("TextLabel")
		titleLbl.AnchorPoint = Vector2.new(0.5, 1)
		titleLbl.Position = UDim2.new(0.5, 0, 1, -21)
		titleLbl.Size = UDim2.new(1, -16, 0, 26)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = UITheme.Fonts.Primary
		titleLbl.TextSize = UITheme.Typography.Scale.Caption.Size
		titleLbl.TextWrapped = true
		titleLbl.TextXAlignment = Enum.TextXAlignment.Center
		titleLbl.TextYAlignment = Enum.TextYAlignment.Center
		titleLbl.TextColor3 = Palette.Text.Primary
		titleLbl.TextStrokeTransparency = 1
		titleLbl.Text = meta.DisplayName
		titleLbl.ZIndex = 50
		titleLbl.Parent = cardPanel.Frame
		GlassPrimitives.ApplyTextConstraint(titleLbl, 10, 14)

		local progTrack = Instance.new("Frame")
		progTrack.Name = "TileProgTrack"
		progTrack.AnchorPoint = Vector2.new(0.5, 1)
		progTrack.Position = UDim2.new(0.5, 0, 1, -8)
		progTrack.Size = UDim2.new(1, -24, 0, UITheme.Metrics.ProgressThin)
		progTrack.BackgroundColor3 = Palette.Surfaces.Track
		progTrack.BackgroundTransparency = 0.05
		progTrack.BorderSizePixel = 0
		progTrack.ClipsDescendants = true
		progTrack.ZIndex = 50
		progTrack.Parent = cardPanel.Frame
		local progTrackCorner = Instance.new("UICorner")
		progTrackCorner.CornerRadius = UDim.new(1, 0)
		progTrackCorner.Parent = progTrack
		local progTrackStroke = Instance.new("UIStroke")
		progTrackStroke.Thickness = UITheme.StrokePresets.Inset.Thickness
		progTrackStroke.Color = UITheme.StrokePresets.Inset.Color
		progTrackStroke.Transparency = UITheme.StrokePresets.Inset.Transparency
		progTrackStroke.Parent = progTrack

		local progFill = Instance.new("Frame")
		progFill.Name = "TileProgFill"
		progFill.Size = UDim2.fromScale(0, 1)
		progFill.BackgroundColor3 = Palette.Text.Primary
		progFill.BorderSizePixel = 0
		progFill.ZIndex = 51
		progFill.Parent = progTrack
		local progFillCorner = Instance.new("UICorner")
		progFillCorner.CornerRadius = UDim.new(1, 0)
		progFillCorner.Parent = progFill
		local progFillGradient = Instance.new("UIGradient")
		progFillGradient.Rotation = meta.ProgressSpec.Rotation
		progFillGradient.Color = meta.ProgressSpec.Color
		progFillGradient.Parent = progFill

		leftCards[meta.Branch] = {
			Meta = meta,
			Panel = cardPanel,
			Button = btn,
			HoverHandle = hoverHandle,
			IconSpotlight = iconSpotlight,
			TierBadge = tierBadge,
			ReadyDot = readyDot,
			ProgFill = progFill,
			ProgFillGradient = progFillGradient,
		}

		UIComponents.BindHoverTooltip(btn, function(): UIComponents.HoverTooltipSpec?
			local snap = getBranchSnapshot(meta, UIComponents.GetProfile())
			return {
				Owner = btn,
				Title = meta.DisplayName,
				Subtitle = string.format("Milestone Tier %d / %d", snap.TierIndex, snap.TotalTiers),
				SubtitleColor = meta.AccentColor,
				AccentColor = if snap.IsReady then Palette.Accents.Green.Base else meta.AccentColor,
				IconKey = meta.ArtKey,
				Description = if snap.IsAllClaimed
					then "All tiers of this permanent milestone have been claimed!"
					else meta.FormatDescription(snap.Tier),
				Tags = {
					{ Text = meta.FormatRewardPill(snap.Tier), Color = Palette.Text.Gold },
					{ Text = "+" .. tostring(snap.Tier.GemsReward or 0) .. " Gems", Color = Palette.Text.Cyan },
				},
				Stats = {
					{
						Label = "PROGRESS",
						Value = string.format("%d%%", math.floor(snap.Ratio * 100 + 0.5)),
						Color = if snap.IsReady or snap.IsAllClaimed then Palette.Text.Green else meta.AccentColor,
					},
					{
						Label = "CURRENT",
						Value = string.format("%s/%s", AnimeTheme.FormatCompact(snap.Current), AnimeTheme.FormatCompact(snap.Target)),
						Color = Palette.Text.Primary,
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
				updateAchieveGridCellSize()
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
