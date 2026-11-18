--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local UITheme = require(script.Parent.UITheme)
local UIComponents = require(script.Parent.UIComponents)

type WorldTabInfo = {
	WorldId: Types.WorldId,
	DisplayLabel: string,
}

type TabButtonBundle = {
	WorldId: Types.WorldId,
	Button: TextButton,
	Label: TextLabel,
	Gradient: UIGradient,
	Stroke: UIStroke,
}

local WORLD_TABS: { WorldTabInfo } = {
	{ WorldId = "DragonBall", DisplayLabel = "Dragon Ball" },
	{ WorldId = "OnePiece", DisplayLabel = "One Piece" },
	{ WorldId = "JujutsuKaisen", DisplayLabel = "Jujutsu Kaisen" },
}

local RARITY_PRIORITY: { [string]: number } = {
	Craft = 8,
	Secret = 7,
	Mythical = 6,
	Legendary = 5,
	Epic = 4,
	Rare = 3,
	Uncommon = 2,
	Common = 1,
}

local IndexModalUI = {}

local initialized = false
local started = false
local selectedWorldId: Types.WorldId = "DragonBall"
local isClaimingReward = false

local modalShell: UIComponents.ModalShellHandle? = nil
local tabBundles: { [Types.WorldId]: TabButtonBundle } = {}
local gridScroll: ScrollingFrame? = nil
local bonusButton: TextButton? = nil
local bonusLabel: TextLabel? = nil
local bonusStatusLabel: TextLabel? = nil
local bonusStroke: UIStroke? = nil

local cachedPortraitRenderer: any = nil

local function attachBustPortrait(frame: Frame, unitId: string, isSilhouette: boolean)
	if not cachedPortraitRenderer then
		local parentInst = script.Parent
		local moduleInst = if parentInst then parentInst:FindFirstChild("PortraitAndIconRenderer") else nil
		if moduleInst and moduleInst:IsA("ModuleScript") then
			local ok, loaded = pcall(require, moduleInst)
			if ok then
				cachedPortraitRenderer = loaded
			end
		end
	end

	if cachedPortraitRenderer and type(cachedPortraitRenderer.AttachUnitBustPortrait) == "function" then
		cachedPortraitRenderer.AttachUnitBustPortrait(frame, unitId, isSilhouette)
	end
end

local function getBaseUnitsForWorld(worldId: Types.WorldId): { Types.UnitDefinition }
	local list: { Types.UnitDefinition } = {}
	for _, def in pairs(GameConfig.Units) do
		if def.WorldId == worldId and def.IsBaseIndexUnit == true then
			table.insert(list, def)
		end
	end
	return list
end

local function countDiscoveredInWorld(worldId: Types.WorldId, profile: Types.PlayerProfileData?): (number, number)
	local units = getBaseUnitsForWorld(worldId)
	local total = #units
	local discovered = 0
	local discoveredMap = if profile and profile.DiscoveredIndex then profile.DiscoveredIndex else {}

	for _, def in ipairs(units) do
		if discoveredMap[def.Id] == true then
			discovered += 1
		end
	end

	return discovered, total
end

local function clearGridCards()
	local scroll = gridScroll
	if not scroll then
		return
	end
	for _, child in ipairs(scroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

local function createUnitIndexCard(parent: ScrollingFrame, def: Types.UnitDefinition, isDiscovered: boolean, layoutOrder: number)
	local wrapper = Instance.new("Frame")
	wrapper.Name = "IndexCard_" .. def.Id
	wrapper.LayoutOrder = layoutOrder
	wrapper.BackgroundTransparency = 1
	wrapper.ZIndex = 56
	wrapper.Parent = parent

	local inner = Instance.new("Frame")
	inner.Name = "InnerCard"
	inner.Size = UDim2.fromScale(1, 1)
	inner.BorderSizePixel = 0
	inner.ClipsDescendants = true
	inner.ZIndex = 56
	inner.Parent = wrapper

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UITheme.Corners.UnitCard
	corner.Parent = inner

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = inner

	local portraitHolder = Instance.new("Frame")
	portraitHolder.Name = "PortraitHolder"
	portraitHolder.Size = UDim2.fromScale(1, 1)
	portraitHolder.BackgroundTransparency = 1
	portraitHolder.ZIndex = 57
	portraitHolder.Parent = inner

	if isDiscovered then
		local rarityVisual = UITheme.GetRarityVisual(def.Rarity)
		stroke.Color = rarityVisual.Stroke
		stroke.Thickness = 3.0

		if rarityVisual.IsRainbow then
			UIComponents.AttachRainbowGradient(stroke)
		end

		inner.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		local bgGrad = Instance.new("UIGradient")
		bgGrad.Rotation = 90
		bgGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rarityVisual.BgTop),
			ColorSequenceKeypoint.new(1, rarityVisual.BgBottom),
		})
		bgGrad.Parent = inner

		attachBustPortrait(portraitHolder, def.Id, false)

		local rarityLabel = Instance.new("TextLabel")
		rarityLabel.Name = "RarityTag"
		rarityLabel.AnchorPoint = Vector2.new(0.5, 0.5)
		rarityLabel.Position = UDim2.new(0.5, 0, 0, 1)
		rarityLabel.Size = UDim2.new(1, -12, 0, 20)
		rarityLabel.BackgroundTransparency = 1
		rarityLabel.Font = UITheme.Fonts.Primary
		rarityLabel.Text = string.upper(def.Rarity)
		rarityLabel.TextColor3 = rarityVisual.TextColor
		rarityLabel.TextSize = 15
		rarityLabel.ZIndex = 62
		rarityLabel.Parent = wrapper
		UIComponents.ApplyTextStroke(rarityLabel, 2.4)

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Name = "UnitName"
		nameLabel.AnchorPoint = Vector2.new(0.5, 1)
		nameLabel.Position = UDim2.new(0.5, 0, 1, -5)
		nameLabel.Size = UDim2.new(1, -14, 0, 24)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Font = UITheme.Fonts.Primary
		nameLabel.Text = string.upper(def.Name)
		nameLabel.TextColor3 = UITheme.Colors.TextWhite
		nameLabel.TextSize = 18
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		nameLabel.ZIndex = 62
		nameLabel.Parent = wrapper
		UIComponents.ApplyTextStroke(nameLabel, 2.5)
	else
		stroke.Color = UITheme.Colors.LockedBorder -- #374151
		stroke.Thickness = 2.5

		inner.BackgroundColor3 = Color3.fromRGB(24, 30, 44) -- #181E2C

		attachBustPortrait(portraitHolder, def.Id, true)

		local unknownLabel = Instance.new("TextLabel")
		unknownLabel.Name = "UnknownName"
		unknownLabel.AnchorPoint = Vector2.new(0.5, 1)
		unknownLabel.Position = UDim2.new(0.5, 0, 1, -5)
		unknownLabel.Size = UDim2.new(1, -14, 0, 24)
		unknownLabel.BackgroundTransparency = 1
		unknownLabel.Font = UITheme.Fonts.Primary
		unknownLabel.Text = "?"
		unknownLabel.TextColor3 = Color3.fromRGB(203, 213, 225)
		unknownLabel.TextSize = 20
		unknownLabel.ZIndex = 62
		unknownLabel.Parent = wrapper
		UIComponents.ApplyTextStroke(unknownLabel, 2.2)
	end
end

local function refreshTabs(profile: Types.PlayerProfileData?)
	for _, tabInfo in ipairs(WORLD_TABS) do
		local bundle = tabBundles[tabInfo.WorldId]
		if bundle then
			local discovered, total = countDiscoveredInWorld(tabInfo.WorldId, profile)
			bundle.Label.Text = string.format("%s (%d/%d)", tabInfo.DisplayLabel, discovered, total)

			local isSelected = (tabInfo.WorldId == selectedWorldId)
			if isSelected then
				bundle.Button.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				bundle.Gradient.Enabled = true
				bundle.Gradient.Rotation = 90
				bundle.Gradient.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(245, 158, 11)), -- #F59E0B
					ColorSequenceKeypoint.new(1, Color3.fromRGB(180, 83, 9)),   -- #B45309
				})
				bundle.Stroke.Color = Color3.fromRGB(253, 224, 71) -- #FDE047
				bundle.Stroke.Thickness = 2.2
				bundle.Label.TextColor3 = UITheme.Colors.TextWhite
			else
				bundle.Gradient.Enabled = false
				bundle.Button.BackgroundColor3 = Color3.fromRGB(30, 38, 56) -- #1E2638
				bundle.Stroke.Color = Color3.fromRGB(51, 65, 85) -- #334155
				bundle.Stroke.Thickness = 1.8
				bundle.Label.TextColor3 = Color3.fromRGB(226, 232, 240)
			end
		end
	end
end

local function refreshGrid(profile: Types.PlayerProfileData?)
	local scroll = gridScroll
	if not scroll then
		return
	end

	clearGridCards()

	local units = getBaseUnitsForWorld(selectedWorldId)
	local discoveredMap = if profile and profile.DiscoveredIndex then profile.DiscoveredIndex else {}

	table.sort(units, function(a: Types.UnitDefinition, b: Types.UnitDefinition): boolean
		local aDisc = discoveredMap[a.Id] == true
		local bDisc = discoveredMap[b.Id] == true
		if aDisc ~= bDisc then
			return aDisc
		end
		local aPrio = RARITY_PRIORITY[a.Rarity] or 0
		local bPrio = RARITY_PRIORITY[b.Rarity] or 0
		if aPrio ~= bPrio then
			return aPrio > bPrio
		end
		if a.BaseDamage ~= b.BaseDamage then
			return a.BaseDamage > b.BaseDamage
		end
		return a.Name < b.Name
	end)

	for idx, def in ipairs(units) do
		local isDiscovered = discoveredMap[def.Id] == true
		createUnitIndexCard(scroll, def, isDiscovered, idx)
	end

	scroll.CanvasPosition = Vector2.zero
end

local function refreshBottomBonusBar(profile: Types.PlayerProfileData?)
	local lbl = bonusLabel
	local statusLbl = bonusStatusLabel
	local stroke = bonusStroke
	local btn = bonusButton
	if not lbl or not statusLbl or not stroke or not btn then
		return
	end

	local worldCfg = (GameConfig.Worlds :: { [string]: any })[selectedWorldId]
	local bonusPct = 0
	if worldCfg and worldCfg.IndexCompletionBonus and type(worldCfg.IndexCompletionBonus.DamagePct) == "number" then
		bonusPct = math.round(worldCfg.IndexCompletionBonus.DamagePct * 100)
	end

	lbl.Text = string.format("+%d%% Total Squad Damage World Bonus", bonusPct)

	local discovered, total = countDiscoveredInWorld(selectedWorldId, profile)
	local claimedMap = if profile and profile.ClaimedWorldIndexRewards then profile.ClaimedWorldIndexRewards else {}
	local isClaimed = claimedMap[selectedWorldId] == true
	local isComplete = total > 0 and discovered >= total

	if isComplete and not isClaimed then
		btn.Active = true
		stroke.Color = UITheme.Colors.TextGold -- #FDE047
		stroke.Thickness = 2.6
		statusLbl.Visible = true
		statusLbl.Text = "CLICK TO CLAIM!"
		statusLbl.TextColor3 = UITheme.Colors.TextGold
	elseif isClaimed then
		btn.Active = false
		stroke.Color = Color3.fromRGB(216, 180, 254) -- #D8B4FE
		stroke.Thickness = 2.2
		statusLbl.Visible = true
		statusLbl.Text = "CLAIMED"
		statusLbl.TextColor3 = Color3.fromRGB(74, 222, 128)
	else
		btn.Active = false
		stroke.Color = Color3.fromRGB(216, 180, 254) -- #D8B4FE
		stroke.Thickness = 2.2
		statusLbl.Visible = false
		statusLbl.Text = ""
	end
end

local function refreshAll()
	local profile = UIComponents.GetProfile()
	refreshTabs(profile)
	refreshGrid(profile)
	refreshBottomBonusBar(profile)
end

local function onClaimBonusClicked()
	if isClaimingReward then
		return
	end
	local profile = UIComponents.GetProfile()
	local discovered, total = countDiscoveredInWorld(selectedWorldId, profile)
	local claimedMap = if profile and profile.ClaimedWorldIndexRewards then profile.ClaimedWorldIndexRewards else {}
	if total <= 0 or discovered < total or claimedMap[selectedWorldId] == true then
		return
	end

	isClaimingReward = true
	task.spawn(function()
		local claimFn = Remotes.GetFunction(Remotes.FunctionNames.ClaimWorldIndexReward)
		local ok, result = pcall(function()
			return claimFn:InvokeServer(selectedWorldId)
		end)
		isClaimingReward = false

		if ok and type(result) == "table" then
			local msg = if type(result.Message) == "string" then result.Message else "Index reward updated!"
			UIComponents.ShowToast(msg, if result.Success then "success" else "error")
		else
			UIComponents.ShowToast("Failed to claim world index reward.", "error")
		end
		refreshAll()
	end)
end

local function buildUI()
	local shell = UIComponents.CreateModalShell({
		ModalId = "Index",
		Title = "INDEX",
		GlowTheme = "Index",
		HeaderStyle = "HexagonOrange",
		Size = UDim2.fromOffset(780, 540),
		OnOpened = function()
			refreshAll()
		end,
	})
	modalShell = shell

	local content = shell.ContentArea

	-- 1. Top 3 World Filter Tabs
	local tabBar = Instance.new("Frame")
	tabBar.Name = "WorldTabBar"
	tabBar.Size = UDim2.new(1, 0, 0, 40)
	tabBar.Position = UDim2.fromOffset(0, 0)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 53
	tabBar.Parent = content

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tabLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	tabLayout.Padding = UDim.new(0, 14)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabBar

	for idx, tabInfo in ipairs(WORLD_TABS) do
		local tabBtn = Instance.new("TextButton")
		tabBtn.Name = "Tab_" .. tabInfo.WorldId
		tabBtn.LayoutOrder = idx
		tabBtn.Size = UDim2.fromOffset(224, 38)
		tabBtn.BackgroundColor3 = Color3.fromRGB(30, 38, 56)
		tabBtn.BorderSizePixel = 0
		tabBtn.AutoButtonColor = false
		tabBtn.Text = ""
		tabBtn.ZIndex = 54
		tabBtn.Parent = tabBar

		local tabCorner = Instance.new("UICorner")
		tabCorner.CornerRadius = UITheme.Corners.Button
		tabCorner.Parent = tabBtn

		local tabGrad = Instance.new("UIGradient")
		tabGrad.Enabled = false
		tabGrad.Parent = tabBtn

		local tabStroke = Instance.new("UIStroke")
		tabStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		tabStroke.Color = Color3.fromRGB(51, 65, 85)
		tabStroke.Thickness = 1.8
		tabStroke.Parent = tabBtn

		local tabScale = Instance.new("UIScale")
		tabScale.Scale = 1
		tabScale.Parent = tabBtn

		local tabLabel = Instance.new("TextLabel")
		tabLabel.Name = "Label"
		tabLabel.Size = UDim2.new(1, -12, 1, 0)
		tabLabel.Position = UDim2.fromOffset(6, 0)
		tabLabel.BackgroundTransparency = 1
		tabLabel.Font = UITheme.Fonts.Primary
		tabLabel.Text = tabInfo.DisplayLabel .. " (0/9)"
		tabLabel.TextColor3 = UITheme.Colors.TextWhite
		tabLabel.TextSize = 18
		tabLabel.ZIndex = 55
		tabLabel.Parent = tabBtn
		UIComponents.ApplyTextStroke(tabLabel, 2.0)

		tabBtn.MouseEnter:Connect(function()
			TweenService:Create(tabScale, TweenInfo.new(0.1), { Scale = 1.03 }):Play()
		end)
		tabBtn.MouseLeave:Connect(function()
			TweenService:Create(tabScale, TweenInfo.new(0.1), { Scale = 1.0 }):Play()
		end)
		tabBtn.Activated:Connect(function()
			if selectedWorldId ~= tabInfo.WorldId then
				selectedWorldId = tabInfo.WorldId
				refreshAll()
			end
		end)

		tabBundles[tabInfo.WorldId] = {
			WorldId = tabInfo.WorldId,
			Button = tabBtn,
			Label = tabLabel,
			Gradient = tabGrad,
			Stroke = tabStroke,
		}
	end

	-- 2. Recessed 3x3 Collection Grid
	local recessed = UIComponents.CreateRecessedPanel(
		content,
		UDim2.new(1, 0, 1, -104),
		UDim2.fromOffset(0, 48)
	)
	recessed.ZIndex = 53

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "IndexGridScroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = UITheme.WindowGlows.Index
	scroll.CanvasSize = UDim2.fromScale(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ZIndex = 54
	scroll.Parent = recessed
	gridScroll = scroll

	local gridPadding = Instance.new("UIPadding")
	gridPadding.PaddingTop = UDim.new(0, 14)
	gridPadding.PaddingBottom = UDim.new(0, 14)
	gridPadding.PaddingLeft = UDim.new(0, 16)
	gridPadding.PaddingRight = UDim.new(0, 16)
	gridPadding.Parent = scroll

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(216, 152)
	gridLayout.CellPadding = UDim2.fromOffset(18, 16)
	gridLayout.FillDirection = Enum.FillDirection.Horizontal
	gridLayout.FillDirectionMaxCells = 3
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = scroll

	-- 3. Bottom Neon Purple World Damage Bonus Bar
	local bonusBar = Instance.new("TextButton")
	bonusBar.Name = "WorldBonusBar"
	bonusBar.AnchorPoint = Vector2.new(0, 1)
	bonusBar.Position = UDim2.new(0, 0, 1, 0)
	bonusBar.Size = UDim2.new(1, 0, 0, 44)
	bonusBar.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	bonusBar.BorderSizePixel = 0
	bonusBar.AutoButtonColor = false
	bonusBar.Text = ""
	bonusBar.ZIndex = 54
	bonusBar.Parent = content
	bonusButton = bonusBar

	local bonusCorner = Instance.new("UICorner")
	bonusCorner.CornerRadius = UITheme.Corners.Pill
	bonusCorner.Parent = bonusBar

	local bonusGrad = Instance.new("UIGradient")
	bonusGrad.Rotation = 0
	bonusGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(168, 85, 247)), -- #A855F7
		ColorSequenceKeypoint.new(1, Color3.fromRGB(76, 29, 149)),  -- #4C1D95
	})
	bonusGrad.Parent = bonusBar

	local bStroke = Instance.new("UIStroke")
	bStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bStroke.Color = Color3.fromRGB(216, 180, 254) -- #D8B4FE
	bStroke.Thickness = 2.2
	bStroke.Parent = bonusBar
	bonusStroke = bStroke

	local bonusScale = Instance.new("UIScale")
	bonusScale.Scale = 1
	bonusScale.Parent = bonusBar

	local bLabel = Instance.new("TextLabel")
	bLabel.Name = "BonusText"
	bLabel.Size = UDim2.new(1, -24, 1, 0)
	bLabel.Position = UDim2.fromOffset(12, 0)
	bLabel.BackgroundTransparency = 1
	bLabel.Font = UITheme.Fonts.Primary
	bLabel.Text = "+12% Total Squad Damage World Bonus"
	bLabel.TextColor3 = UITheme.Colors.TextWhite
	bLabel.TextSize = 20
	bLabel.ZIndex = 56
	bLabel.Parent = bonusBar
	UIComponents.ApplyTextStroke(bLabel, 2.4)
	bonusLabel = bLabel

	local bStatus = Instance.new("TextLabel")
	bStatus.Name = "ClaimStatusText"
	bStatus.AnchorPoint = Vector2.new(1, 0.5)
	bStatus.Position = UDim2.new(1, -18, 0.5, 0)
	bStatus.Size = UDim2.fromOffset(150, 28)
	bStatus.BackgroundTransparency = 1
	bStatus.Font = UITheme.Fonts.Primary
	bStatus.TextXAlignment = Enum.TextXAlignment.Right
	bStatus.Text = ""
	bStatus.TextColor3 = UITheme.Colors.TextGold
	bStatus.TextSize = 16
	bStatus.Visible = false
	bStatus.ZIndex = 57
	bStatus.Parent = bonusBar
	UIComponents.ApplyTextStroke(bStatus, 2.0)
	bonusStatusLabel = bStatus

	bonusBar.MouseEnter:Connect(function()
		if bonusBar.Active then
			TweenService:Create(bonusScale, TweenInfo.new(0.1), { Scale = 1.015 }):Play()
		end
	end)
	bonusBar.MouseLeave:Connect(function()
		TweenService:Create(bonusScale, TweenInfo.new(0.1), { Scale = 1.0 }):Play()
	end)
	bonusBar.Activated:Connect(onClaimBonusClicked)
end

function IndexModalUI.Init(_controllers: any)
	if initialized then
		return
	end
	initialized = true
	UIComponents.GetRootGui()
	buildUI()
end

function IndexModalUI.Start()
	if started then
		return
	end
	started = true
	UIComponents.EnsureProfileSyncStarted()
	UIComponents.OnProfileChanged(function(_profile: Types.PlayerProfileData)
		local shell = modalShell
		if shell and shell.IsOpen() then
			refreshAll()
		end
	end)
	refreshAll()
end

return IndexModalUI
