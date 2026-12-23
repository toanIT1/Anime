--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local UIComponents = require(script.Parent.Parent.UIComponents)
local TopNavBar = require(script.Parent.TopNavBar)
local UnitsTabPanel = require(script.Parent.UnitsTabPanel)
local ItemsTabPanel = require(script.Parent.ItemsTabPanel)
local IndexTabPanel = require(script.Parent.IndexTabPanel)
local AchievementsTabPanel = require(script.Parent.AchievementsTabPanel)
local UnitShowcaseRoom = require(script.Parent.UnitShowcaseRoom)
local UITheme = require(script.Parent.Parent.UITheme)
local V = require(script.Parent.Parent.StationUI)

type InventoryTabId = TopNavBar.InventoryTabId

local InventoryHubUI = {}

local localPlayer = Players.LocalPlayer
local controllersRef: any = nil
local isInitialized = false
local isStarted = false
local isOpen = false
local activeTab: InventoryTabId = "Units"

local rootFrame: Frame? = nil
local contentHostFrame: Frame? = nil
local contentSwitchScale: UIScale? = nil
local contentTopY: number = 0
local activeScaleTween: Tween? = nil
local activePositionTween: Tween? = nil
local topNav: TopNavBar.TopNavBarHandle? = nil
local unitsPanel: UnitsTabPanel.UnitsTabPanelHandle? = nil
local itemsPanel: ItemsTabPanel.ItemsTabPanelHandle? = nil
local indexPanel: IndexTabPanel.IndexTabPanelHandle? = nil
local achievePanel: AchievementsTabPanel.AchievementsTabPanelHandle? = nil

local function playSFX(name: string)
	if
		controllersRef
		and controllersRef.WorldAndVFXController
		and controllersRef.WorldAndVFXController.PlayLocalSFX
	then
		pcall(controllersRef.WorldAndVFXController.PlayLocalSFX, name)
	end
end

local function resolveTabAndContext(context: any?): (InventoryTabId, any?)
	if context == "Units" or context == "Equipment" or context == "Gear" then
		return "Units", context
	elseif context == "Items" or context == "Materials" or context == "Forge" or context == "Buffs" then
		return "Items", context
	elseif context == "Index" then
		return "Index", nil
	elseif context == "Achievements" then
		return "Achievements", nil
	elseif type(context) == "table" then
		local tab = context.Tab
		if tab == "Units" or tab == "Items" or tab == "Index" or tab == "Achievements" then
			return tab, context.SubContext
		end
	end
	return "Units", nil
end

local function updateVisualBackdrop()
	if not isOpen then
		return
	end
	if activeTab == "Units" and UnitShowcaseRoom.IsCameraStageAvailable() then
		UIComponents.SetModalVisualBackdrop(0, nil)
	else
		UIComponents.SetModalVisualBackdrop(18, 0.42)
	end
end

-- Star Rail style tab-switch transition (docs/UI_STYLE_BIBLE.md §4.7): the
-- content host dips to 0.985 scale / +8px Y, then eases back to its resting
-- pose using the shared UITheme.Effects.Motion tokens.
local function playTabSwitchTransition()
	local host = contentHostFrame
	local scale = contentSwitchScale
	if not host or not scale then
		return
	end

	if activeScaleTween then
		activeScaleTween:Cancel()
	end
	if activePositionTween then
		activePositionTween:Cancel()
	end

	scale.Scale = 0.985
	host.Position = UDim2.fromOffset(0, contentTopY + 8)

	local tweenInfo = TweenInfo.new(
		UITheme.Effects.Motion.PanelFade,
		UITheme.Effects.Motion.EasingStyle,
		UITheme.Effects.Motion.EasingDirection
	)

	activeScaleTween = TweenService:Create(scale, tweenInfo, { Scale = 1.0 })
	activePositionTween = TweenService:Create(host, tweenInfo, { Position = UDim2.fromOffset(0, contentTopY) })
	activeScaleTween:Play()
	activePositionTween:Play()
end

local function switchTab(targetTab: InventoryTabId, subContext: any?)
	local previousTab = activeTab
	local shouldPlayTransition = isOpen and targetTab ~= previousTab
	activeTab = targetTab
	UIComponents.HideHoverTooltip()
	if topNav then
		topNav.SetActiveTab(targetTab)
		topNav.UpdateBadges(UIComponents.GetProfile())
	end

	-- Deactivate inactive panels first so Viewports & Studio Camera release cleanly before activating next tab
	if targetTab ~= "Units" and unitsPanel then
		unitsPanel.SetVisible(false)
	end
	if targetTab ~= "Items" and itemsPanel then
		itemsPanel.SetVisible(false)
	end
	if targetTab ~= "Index" and indexPanel then
		indexPanel.SetVisible(false)
	end
	if targetTab ~= "Achievements" and achievePanel then
		achievePanel.SetVisible(false)
	end

	if targetTab == "Units" and unitsPanel then
		unitsPanel.SetVisible(true, subContext)
	elseif targetTab == "Items" and itemsPanel then
		itemsPanel.SetVisible(true, subContext)
	elseif targetTab == "Index" and indexPanel then
		indexPanel.SetVisible(true)
	elseif targetTab == "Achievements" and achievePanel then
		achievePanel.SetVisible(true)
	end

	updateVisualBackdrop()

	-- Visual-only transition runs after panel activation so the existing
	-- Viewport/Camera release order stays untouched.
	if shouldPlayTransition then
		playTabSwitchTransition()
	end
end

function InventoryHubUI.Init(controllers: any)
	if isInitialized then
		return
	end
	isInitialized = true
	controllersRef = controllers

	UIComponents.EnsureProfileSyncStarted()
	if UIComponents.GetProfile() == nil then
		task.spawn(function()
			local reqFn = Remotes.GetFunction(Remotes.FunctionNames.RequestProfileSync)
			for _ = 1, 3 do
				if UIComponents.GetProfile() ~= nil then
					break
				end
				local ok, initial = pcall(function()
					return reqFn:InvokeServer()
				end)
				if ok and type(initial) == "table" then
					UIComponents.SetProfile(initial :: Types.PlayerProfileData)
					break
				end
				task.wait(0.35)
			end
		end)
	end

	local modalLayer = UIComponents.GetModalLayer()

	local root = Instance.new("Frame")
	root.Name = "InventoryHubRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.Position = UDim2.fromScale(0, 0)
	root.BackgroundTransparency = 1
	root.Visible = false
	root.ZIndex = 42
	root.Parent = modalLayer
	rootFrame = root

	local contentHost = Instance.new("Frame")
	contentHost.Name = "InventoryContentHost"
	contentHost.BackgroundTransparency = 1
	contentHost.ZIndex = 43
	contentHost.Parent = root
	contentHostFrame = contentHost

	-- Host scale driven by the Star Rail tab-switch transition (see playTabSwitchTransition).
	local contentScale = Instance.new("UIScale")
	contentScale.Name = "ContentSwitchScale"
	contentScale.Scale = 1
	contentScale.Parent = contentHost
	contentSwitchScale = contentScale

	local M = UITheme.Metrics
	local picker = V.stack(root, V.row(M.HeaderHeight), true)
	picker.Name = "UnitSelectionBar"
	picker.ZIndex = root.ZIndex + 2
	picker.Visible = false
	V.skin(picker, UITheme.Palette.Surfaces.Glass, UITheme.Palette.Surfaces.Edge)
	V.pad(picker, M.CardPadding, 0)
	local function applyContentBounds(bottomY: number)
		local topY = bottomY + 6
		if picker.Visible then
			local narrow = root.AbsoluteSize.X < 820
			local inset = if narrow then 0 else math.floor(M.TabMinWidth * 2.5)
			local above = if narrow then M.HeaderHeight else M.ListGap
			picker.Position = UDim2.fromOffset(inset, above)
			picker.Size = UDim2.new(1, -inset - M.ListGap, 0, M.HeaderHeight)
			topY = above + M.HeaderHeight + M.ListGap
		end
		contentTopY = topY
		if activePositionTween then
			activePositionTween:Cancel()
			activePositionTween = nil
		end
		contentHost.Position = UDim2.fromOffset(0, topY)
		contentHost.Size = UDim2.new(1, 0, 1, -topY)
	end

	local nav = TopNavBar.Create(root, function(tabId: InventoryTabId)
		playSFX("Button")
		switchTab(tabId, nil)
	end, function()
		playSFX("Button")
		UIComponents.CloseModal("Inventory")
	end, applyContentBounds)
	topNav = nav
	applyContentBounds(nav.GetBottomY())
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if picker.Visible then
			applyContentBounds(nav.GetBottomY())
		end
	end)

	local function selectMode(request: any)
		V.clear(picker)
		picker.Visible = type(request) == "table"
		nav.Root.Visible = not picker.Visible
		applyContentBounds(nav.GetBottomY())
		if not picker.Visible then
			return
		end
		local previous = request.UnitGUID or UIComponents.GetSelectedUnitGUID()
		UIComponents.SetSelectedUnitGUID(previous)
		local function finish(confirm: boolean)
			if not isOpen or not picker.Visible then
				return
			end
			local guid = if confirm then UIComponents.GetSelectedUnitGUID() else previous
			if confirm and not guid then
				UIComponents.ShowToast("Select a unit first.")
				return
			end
			if confirm and request.Stage and request.Stage.Tab == "Dispatch" then
				local profile = UIComponents.GetProfile()
				if not profile or not guid or table.find(profile.ActiveSquad, guid) then
					UIComponents.ShowToast("Choose a unit outside the active squad.")
					return
				end
				for _, zone in profile.MineZones do
					if table.find(zone.AssignedUnitGUIDs, guid) then
						UIComponents.ShowToast("This unit is already mining.")
						return
					end
				end
			end
			UIComponents.SetSelectedUnitGUID(guid)
			if request.Stage then
				local stage = table.clone(request.Stage)
				stage.UnitGUID = if confirm then guid else nil
				UIComponents.OpenModal("PlayHub", stage)
			else
				UIComponents.OpenModal(request.Station, { UnitGUID = guid })
			end
		end
		local editing = request.EditSquad == true
		local width = if editing then 0.30 else 0.24
		local size = UDim2.new(width, -M.ListGap, 0, M.ButtonHeight)
		V.button(picker, if editing then "Done" else "Back", size, function()
			finish(false)
		end, if editing then UITheme.Palette.Accents.Green else nil, editing)
		V.label(
			picker,
			request.Title,
			UDim2.fromScale(1 - width * (if editing then 1 else 2), 1),
			"H3",
			UITheme.Palette.Text.Cyan,
			Enum.TextXAlignment.Center
		)
		if not editing then
			V.button(picker, "Use unit", size, function()
				finish(true)
			end, UITheme.Palette.Accents.Green, true)
		end
	end

	unitsPanel = UnitsTabPanel.Create(contentHost, playSFX, function(series: Types.AnimeSeries)
		if picker.Visible then
			UIComponents.ShowToast("Finish unit selection to browse the Index.")
			return
		end
		if indexPanel then
			indexPanel.SetSeries(series)
		end
		switchTab("Index", nil)
	end)

	itemsPanel = ItemsTabPanel.Create(contentHost, playSFX, function()
		switchTab("Units", "Gear")
	end)

	indexPanel = IndexTabPanel.Create(contentHost, playSFX)
	achievePanel = AchievementsTabPanel.Create(contentHost, playSFX)

	UIComponents.RegisterModal("Inventory", {
		SkipGlobalBlur = true,
		IsTabActive = function(context: any?): boolean
			if not isOpen then
				return false
			end
			local requestedTab = resolveTabAndContext(context)
			return activeTab == requestedTab
		end,
		Open = function(context: any?)
			local targetTab, subCtx = resolveTabAndContext(context)
			if context == nil then
				targetTab = activeTab
			end
			isOpen = true
			if rootFrame then
				rootFrame.Visible = true
			end
			local request = if type(context) == "table" then context.UnitPicker else nil
			selectMode(request)
			if request and not request.EditSquad then
				subCtx = { PickFor = request.Station or "Dispatch" }
			end
			switchTab(targetTab, subCtx)
		end,
		Close = function()
			if not isOpen then
				return
			end
			isOpen = false
			if picker.Visible then
				selectMode(nil)
			end
			UIComponents.HideHoverTooltip()
			if rootFrame then
				rootFrame.Visible = false
			end
			if unitsPanel then
				unitsPanel.SetVisible(false)
			end
			if itemsPanel then
				itemsPanel.SetVisible(false)
			end
			if indexPanel then
				indexPanel.SetVisible(false)
			end
			if achievePanel then
				achievePanel.SetVisible(false)
			end
		end,
		IsOpen = function(): boolean
			return isOpen
		end,
	})

	UIComponents.RegisterModalAlias("Units", "Inventory", "Units")
	UIComponents.RegisterModalAlias("Index", "Inventory", "Index")
	UIComponents.RegisterModalAlias("Achievements", "Inventory", "Achievements")
end

function InventoryHubUI.Start()
	if isStarted then
		return
	end
	isStarted = true

	UIComponents.EnsureProfileSyncStarted()

	UIComponents.OnProfileChanged(function(profile: Types.PlayerProfileData)
		if topNav then
			topNav.UpdateBadges(profile)
		end
		if not isOpen then
			return
		end
		if activeTab == "Units" and unitsPanel then
			unitsPanel.Refresh(profile)
		elseif activeTab == "Items" and itemsPanel then
			itemsPanel.Refresh(profile)
		elseif activeTab == "Index" and indexPanel then
			indexPanel.Refresh(profile)
		elseif activeTab == "Achievements" and achievePanel then
			achievePanel.Refresh(profile)
		end
	end)

	UIComponents.OnBuffsChanged(function()
		if isOpen and activeTab == "Items" and itemsPanel then
			itemsPanel.Refresh(UIComponents.GetProfile())
		end
	end)

	if localPlayer then
		localPlayer:GetAttributeChangedSignal("CombatMode"):Connect(function()
			if isOpen and activeTab == "Units" and unitsPanel then
				unitsPanel.Refresh(UIComponents.GetProfile())
				updateVisualBackdrop()
			end
		end)
	end
end

return InventoryHubUI
