--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local AnimeTheme = require(script.Parent.AnimeTheme)
local UIComponents = require(script.Parent.UIComponents)
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)

type WorldTabInfo = {
	WorldId: Types.WorldId,
	DisplayLabel: string,
}

local WORLD_TABS: { WorldTabInfo } = {
	{ WorldId = "DragonBall", DisplayLabel = "Dragon Ball" },
	{ WorldId = "OnePiece", DisplayLabel = "One Piece" },
	{ WorldId = "JujutsuKaisen", DisplayLabel = "Jujutsu Kaisen" },
}

local RARITY_PRIORITY: { [string]: number } = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythical = 6,
	Secret = 7,
	Craft = 8,
}

local IndexModalUI = {}

local initialized = false
local started = false
local selectedWorldId: Types.WorldId = "DragonBall"
local isClaiming = false

local modalShell: UIComponents.ModalShellHandle? = nil
local tabHandles: { [Types.WorldId]: AnimeTheme.PillTabHandle } = {}
local gridScroll: ScrollingFrame? = nil
local segBarHandle: { Container: Frame, SetProgress: (number) -> (), SetFillColor: (Color3) -> () }? = nil
local bonusLabel: TextLabel? = nil
local claimBtnHandle: AnimeTheme.JuicyBtnHandle? = nil

local function clearChildren(container: Instance)
	for _, c in ipairs(container:GetChildren()) do
		if not c:IsA("UIGridLayout") and not c:IsA("UIListLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
end

local function getBaseUnitsForWorld(worldId: Types.WorldId): { Types.UnitDefinition }
	local list: { Types.UnitDefinition } = {}
	local seenIds: { [string]: boolean } = {}
	for _, def in pairs(GameConfig.Units) do
		if def.WorldId == worldId and def.IsBaseIndexUnit == true and not seenIds[def.Id] then
			seenIds[def.Id] = true
			table.insert(list, def)
		end
	end
	table.sort(list, function(a, b)
		local ra = RARITY_PRIORITY[a.Rarity] or 1
		local rb = RARITY_PRIORITY[b.Rarity] or 1
		if ra ~= rb then
			return ra < rb
		end
		return a.Name < b.Name
	end)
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

local function refreshUI(profile: Types.PlayerProfileData?)
	for _, info in ipairs(WORLD_TABS) do
		local handle = tabHandles[info.WorldId]
		if handle then
			local disc, tot = countDiscoveredInWorld(info.WorldId, profile)
			handle.SetText(string.format("%s (%d/%d)", info.DisplayLabel, disc, math.max(9, tot)))
			handle.SetActive(info.WorldId == selectedWorldId)
		end
	end

	local grid = gridScroll
	if not grid then
		return
	end
	if not modalShell or not modalShell.IsOpen() then
		return
	end
	clearChildren(grid)

	local units = getBaseUnitsForWorld(selectedWorldId)
	local discoveredMap = if profile and profile.DiscoveredIndex then profile.DiscoveredIndex else {}
	local discCount = 0

	for idx, def in ipairs(units) do
		local isUnlocked = discoveredMap[def.Id] == true
		if isUnlocked then
			discCount += 1
		end
		local rSpec = AnimeTheme.Colors.Rarity[def.Rarity] or AnimeTheme.Colors.Rarity.Common

		local card = Instance.new("Frame")
		card.Name = "IndexCard_" .. def.Id
		card.LayoutOrder = idx
		card.BackgroundColor3 = if isUnlocked then rSpec.Bg else AnimeTheme.Colors.SlotBg
		card.ZIndex = 47
		card.Parent = grid
		AnimeTheme.AddCorner(card, UDim.new(0, 12))
		AnimeTheme.AddStroke(card, if isUnlocked then 2.2 else 1.5, if isUnlocked then rSpec.Main else AnimeTheme.Colors.Divider, 0)

		-- Left 82x92 3D Portrait (or Silhouette + "?")
		local pBox = Instance.new("Frame")
		pBox.AnchorPoint = Vector2.new(0, 0.5)
		pBox.Position = UDim2.new(0, 8, 0.5, 0)
		pBox.Size = UDim2.fromOffset(82, 92)
		pBox.BackgroundColor3 = AnimeTheme.Colors.ShellBg
		pBox.ClipsDescendants = true
		pBox.ZIndex = 48
		pBox.Parent = card
		AnimeTheme.AddCorner(pBox, UDim.new(0, 9))
		AnimeTheme.AddStroke(pBox, 1.4, if isUnlocked then rSpec.Main else AnimeTheme.Colors.MutedBorder, 0.25)

		PortraitAndIconRenderer.AttachUnitBustPortrait(pBox, def.Id, not isUnlocked)

		if not isUnlocked then
			local qLbl = Instance.new("TextLabel")
			qLbl.Size = UDim2.fromScale(1, 1)
			qLbl.BackgroundTransparency = 1
			qLbl.Font = Enum.Font.FredokaOne
			qLbl.TextSize = 32
			qLbl.TextColor3 = AnimeTheme.Colors.TextPrimary
			qLbl.Text = "?"
			qLbl.ZIndex = 51
			qLbl.Parent = pBox
			AnimeTheme.ApplyTextStroke(qLbl, 2.2)
		end

		-- Right Metadata
		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(98, 12)
		nameLbl.Size = UDim2.new(1, -106, 0, 34)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.TextSize = 15
		nameLbl.TextWrapped = true
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextYAlignment = Enum.TextYAlignment.Top
		nameLbl.TextColor3 = if isUnlocked then AnimeTheme.Colors.TextPrimary else AnimeTheme.Colors.TextMuted
		nameLbl.Text = if isUnlocked then def.Name else "???"
		nameLbl.ZIndex = 49
		nameLbl.Parent = card
		AnimeTheme.ApplyTextStroke(nameLbl, 1.6)

		local rarLbl = Instance.new("TextLabel")
		rarLbl.Position = UDim2.fromOffset(98, 50)
		rarLbl.Size = UDim2.new(1, -106, 0, 18)
		rarLbl.BackgroundTransparency = 1
		rarLbl.Font = Enum.Font.GothamBold
		rarLbl.TextSize = 11
		rarLbl.TextXAlignment = Enum.TextXAlignment.Left
		rarLbl.TextColor3 = if isUnlocked then rSpec.Main else AnimeTheme.Colors.TextMuted
		rarLbl.Text = if isUnlocked then string.upper(def.Rarity) else "UNDISCOVERED"
		rarLbl.ZIndex = 49
		rarLbl.Parent = card

		local statusPill = Instance.new("TextLabel")
		statusPill.Position = UDim2.fromOffset(98, 74)
		statusPill.Size = UDim2.fromOffset(82, 22)
		statusPill.BackgroundColor3 = if isUnlocked then Color3.fromHex("#0B2A1A") else AnimeTheme.Colors.PanelBg
		statusPill.Font = Enum.Font.GothamBold
		statusPill.TextSize = 10
		statusPill.TextColor3 = if isUnlocked then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.TextMuted
		statusPill.Text = if isUnlocked then "UNLOCKED" else "Locked"
		statusPill.ZIndex = 49
		statusPill.Parent = card
		AnimeTheme.AddCorner(statusPill, UDim.new(1, 0))
		AnimeTheme.AddStroke(statusPill, 1.2, if isUnlocked then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.MutedBorder, 0.2)
	end

	-- Bottom 9-Segment Progress Bar + World Bonus
	local totalCount = math.max(1, #units)
	if segBarHandle then
		segBarHandle.SetProgress(discCount / totalCount)
		segBarHandle.SetFillColor(if discCount >= totalCount then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.Index.Neon)
	end

	local worldCfg = (GameConfig.Worlds :: { [string]: any })[selectedWorldId]
	local bonus = if worldCfg then worldCfg.IndexCompletionBonus else nil
	local dmgPct = if bonus then math.floor((bonus.DamagePct or 0.15) * 100 + 0.5) else 15
	local hpPct = if bonus then math.floor((bonus.HPPct or 0.10) * 100 + 0.5) else 10
	if bonusLabel then
		bonusLabel.Text = string.format("+%d%% Squad DMG & +%d%% HP World Bonus (%d/%d)", dmgPct, hpPct, discCount, totalCount)
	end

	local claimedMap = if profile and profile.ClaimedWorldIndexRewards then profile.ClaimedWorldIndexRewards else {}
	local alreadyClaimed = claimedMap[selectedWorldId] == true
	if claimBtnHandle then
		if alreadyClaimed then
			claimBtnHandle.SetText("BONUS ACTIVE")
			claimBtnHandle.SetEnabled(false)
		elseif discCount >= totalCount then
			claimBtnHandle.SetText("CLAIM BONUS")
			claimBtnHandle.SetEnabled(true)
		else
			claimBtnHandle.SetText(string.format("%d/%d Unlocked", discCount, totalCount))
			claimBtnHandle.SetEnabled(false)
		end
	end
end

function IndexModalUI.Init(_controllers: any)
	if initialized then
		return
	end
	initialized = true

	local shell = UIComponents.CreateModalShell({
		ModalId = "Index",
		Title = "INDEX",
		GlowTheme = "Index",
		HeaderStyle = "TrapezoidGold",
		Size = UDim2.fromOffset(820, 485),
		OnOpened = function()
			refreshUI(UIComponents.GetProfile())
		end,
		OnClosed = function()
			if gridScroll then
				clearChildren(gridScroll)
			end
		end,
	})
	modalShell = shell

	-- TopBarSlot: 3 World Pill Tabs
	local topLayout = Instance.new("UIListLayout")
	topLayout.FillDirection = Enum.FillDirection.Horizontal
	topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topLayout.Padding = UDim.new(0, 8)
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.Parent = shell.TopBarSlot

	for idx, info in ipairs(WORLD_TABS) do
		tabHandles[info.WorldId] = AnimeTheme.CreatePillTab(
			shell.TopBarSlot,
			info.DisplayLabel .. " (0/9)",
			UDim2.fromOffset(154, 28),
			AnimeTheme.Colors.Index.Dark,
			function()
				selectedWorldId = info.WorldId
				refreshUI(UIComponents.GetProfile())
			end,
			idx,
			56
		)
	end

	-- 3-Column x 3-Row Portrait Card Grid (Y: 0..356)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(0, 0)
	scroll.Size = UDim2.new(1, 0, 1, -60)
	scroll.BackgroundColor3 = Color3.fromHex("#0B0F19")
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ScrollBarThickness = 5
	scroll.ZIndex = 46
	scroll.Parent = shell.ContentArea
	AnimeTheme.AddCorner(scroll, UDim.new(0, 12))
	AnimeTheme.AddStroke(scroll, 1.5, AnimeTheme.Colors.Divider, 0)
	gridScroll = scroll

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.32, 0, 0, 108)
	grid.CellPadding = UDim2.new(0.018, 0, 0, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	local gPad = Instance.new("UIPadding")
	gPad.PaddingTop = UDim.new(0, 10)
	gPad.PaddingLeft = UDim.new(0, 10)
	gPad.PaddingRight = UDim.new(0, 10)
	gPad.PaddingBottom = UDim.new(0, 10)
	gPad.Parent = scroll

	-- Bottom World Completion Bar (Y: 100%-52)
	local footer = Instance.new("Frame")
	footer.Position = UDim2.new(0, 0, 1, -52)
	footer.Size = UDim2.new(1, 0, 0, 50)
	footer.BackgroundColor3 = AnimeTheme.Colors.PanelBg
	footer.ZIndex = 47
	footer.Parent = shell.ContentArea
	AnimeTheme.AddCorner(footer, UDim.new(0, 12))
	AnimeTheme.AddStroke(footer, 1.6, AnimeTheme.Colors.Index.Neon, 0.35)

	local bLbl = Instance.new("TextLabel")
	bLbl.Position = UDim2.fromOffset(14, 5)
	bLbl.Size = UDim2.new(1, -196, 0, 18)
	bLbl.BackgroundTransparency = 1
	bLbl.Font = Enum.Font.FredokaOne
	bLbl.TextSize = 14
	bLbl.TextXAlignment = Enum.TextXAlignment.Left
	bLbl.TextColor3 = AnimeTheme.Colors.TextGold
	bLbl.Text = "+15% Squad Damage World Bonus"
	bLbl.ZIndex = 48
	bLbl.Parent = footer
	AnimeTheme.ApplyTextStroke(bLbl, 1.6)
	bonusLabel = bLbl

	segBarHandle = AnimeTheme.CreateSegmentedProgressBar(
		footer,
		UDim2.fromOffset(14, 28),
		UDim2.new(1, -196, 0, 13),
		9,
		AnimeTheme.Colors.Index.Neon,
		48
	)

	claimBtnHandle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = footer,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(162, 36),
		Text = "0/9 Unlocked",
		TextSize = 14,
		LightColor = AnimeTheme.Colors.ActionGreen.Light,
		DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
		ZIndex = 49,
		OnClick = function()
			if isClaiming then
				return
			end
			isClaiming = true
			task.spawn(function()
				local ok, res = pcall(function()
					return Remotes.GetFunction(Remotes.FunctionNames.ClaimWorldIndexReward):InvokeServer(selectedWorldId)
				end)
				isClaiming = false
				if ok and type(res) == "table" then
					local success = res.Success == true
					UIComponents.ShowToast(tostring(res.Message or (if success then "Bonus Unlocked!" else "Cannot claim")), if success then "Success" else "Warning")
				else
					UIComponents.ShowToast("Failed to claim Index bonus.", "Error")
				end
			end)
		end,
	})
end

function IndexModalUI.Start()
	if started then
		return
	end
	started = true

	UIComponents.EnsureProfileSyncStarted()
	UIComponents.OnProfileChanged(refreshUI)
end

return IndexModalUI
