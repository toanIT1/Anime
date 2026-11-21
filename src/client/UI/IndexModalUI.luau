--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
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
local progBarHandle: AnimeTheme.ProgressBarHandle? = nil
local bonusLabel: TextLabel? = nil
local claimBtnHandle: AnimeTheme.JuicyBtnHandle? = nil

local function clearChildren(container: Instance)
	for _, c in ipairs(container:GetChildren()) do
		if not c:IsA("UIGridLayout") and not c:IsA("UIListLayout") and not c:IsA("UIPadding") and c.Name ~= "ChromeFrame" then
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

		local card = AnimeTheme.CreateInnerCard(
			grid,
			UDim2.fromOffset(240, 108),
			UDim2.fromOffset(0, 0),
			if isUnlocked then rSpec.Main else AnimeTheme.Colors.Divider,
			47
		)
		card.Name = "IndexCard_" .. def.Id
		card.LayoutOrder = idx

		-- Left 84x90 AI Chrome_SlotFrame containing either 3D portrait (unlocked) or AI Icon_IndexLocked (locked)
		local slotHandle = AnimeTheme.CreateSlotCard(
			card,
			UDim2.fromOffset(84, 90),
			UDim2.new(0, 8, 0.5, -45),
			if isUnlocked then rSpec.Main else AnimeTheme.Colors.MutedBorder,
			48,
			if isUnlocked then rSpec.Bg else AnimeTheme.Colors.SlotBg
		)

		if isUnlocked then
			PortraitAndIconRenderer.AttachUnitBustPortrait(slotHandle.Inner, def.Id, false)
		else
			AnimeIcons.CreateImage(slotHandle.Inner, "Icon_IndexLocked", {
				Name = "IndexLockedAI",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.84, 0.84),
				ZIndex = 50,
			})
		end

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(100, 12)
		nameLbl.Size = UDim2.new(1, -108, 0, 34)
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
		rarLbl.Position = UDim2.fromOffset(100, 50)
		rarLbl.Size = UDim2.new(1, -108, 0, 18)
		rarLbl.BackgroundTransparency = 1
		rarLbl.Font = Enum.Font.GothamBold
		rarLbl.TextSize = 11
		rarLbl.TextXAlignment = Enum.TextXAlignment.Left
		rarLbl.TextColor3 = if isUnlocked then rSpec.Main else AnimeTheme.Colors.TextMuted
		rarLbl.Text = if isUnlocked then string.upper(def.Rarity) else "LOCKED"
		rarLbl.ZIndex = 49
		rarLbl.Parent = card

		local statusHolder = AnimeTheme.CreateInnerCard(
			card,
			UDim2.fromOffset(88, 24),
			UDim2.fromOffset(100, 74),
			if isUnlocked then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.MutedBorder,
			49
		)
		local statusLbl = Instance.new("TextLabel")
		statusLbl.Size = UDim2.fromScale(1, 1)
		statusLbl.BackgroundTransparency = 1
		statusLbl.Font = Enum.Font.GothamBold
		statusLbl.TextSize = 10
		statusLbl.TextColor3 = if isUnlocked then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.TextMuted
		statusLbl.Text = if isUnlocked then "UNLOCKED" else "Locked"
		statusLbl.ZIndex = 51
		statusLbl.Parent = statusHolder
	end

	-- Bottom AI Progress Bar + World Bonus
	local totalCount = math.max(1, #units)
	if progBarHandle then
		progBarHandle.SetProgress(discCount / totalCount)
		progBarHandle.SetFillColor(if discCount >= totalCount then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.Index.Neon)
	end

	if bonusLabel then
		bonusLabel.Text = string.format("+15%% Total Squad Damage World Bonus (%d/%d)", discCount, totalCount)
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

	-- TopBarSlot: 3 World Pill Tabs (Dragon Ball, One Piece, Jujutsu Kaisen)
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
			AnimeTheme.Colors.Index.Neon,
			function()
				selectedWorldId = info.WorldId
				refreshUI(UIComponents.GetProfile())
			end,
			idx,
			56
		)
	end

	-- 3x3 Grid Container
	local gridPanel = AnimeTheme.CreateInnerCard(
		shell.ContentArea,
		UDim2.new(1, 0, 1, -60),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.Divider,
		46
	)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(4, 4)
	scroll.Size = UDim2.new(1, -8, 1, -8)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ScrollBarThickness = 5
	scroll.ZIndex = 47
	scroll.Parent = gridPanel
	gridScroll = scroll

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.32, 0, 0, 108)
	grid.CellPadding = UDim2.new(0.018, 0, 0, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	local gPad = Instance.new("UIPadding")
	gPad.PaddingTop = UDim.new(0, 8)
	gPad.PaddingLeft = UDim.new(0, 8)
	gPad.PaddingRight = UDim.new(0, 8)
	gPad.PaddingBottom = UDim.new(0, 8)
	gPad.Parent = scroll

	-- Bottom AI Progress Bar + World Bonus Claim
	local footer = AnimeTheme.CreateInnerCard(
		shell.ContentArea,
		UDim2.new(1, 0, 0, 52),
		UDim2.new(0, 0, 1, -52),
		AnimeTheme.Colors.Index.Neon,
		47
	)

	local bLbl = Instance.new("TextLabel")
	bLbl.Position = UDim2.fromOffset(14, 5)
	bLbl.Size = UDim2.new(1, -196, 0, 18)
	bLbl.BackgroundTransparency = 1
	bLbl.Font = Enum.Font.FredokaOne
	bLbl.TextSize = 14
	bLbl.TextXAlignment = Enum.TextXAlignment.Left
	bLbl.TextColor3 = AnimeTheme.Colors.TextGold
	bLbl.Text = "+15% Total Squad Damage World Bonus (0/9)"
	bLbl.ZIndex = 49
	bLbl.Parent = footer
	AnimeTheme.ApplyTextStroke(bLbl, 1.6)
	bonusLabel = bLbl

	progBarHandle = AnimeTheme.CreateProgressBar(
		footer,
		UDim2.fromOffset(14, 27),
		UDim2.new(1, -196, 0, 16),
		AnimeTheme.Colors.Index.Neon,
		49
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
