--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local LivingUIMotion = require(script.Parent.Parent.LivingUIMotion)
local UIComponents = require(script.Parent.Parent.UIComponents)
local TopNavBar = require(script.Parent.TopNavBar)
local UnitsTabPanel = require(script.Parent.UnitsTabPanel)
local ItemsTabPanel = require(script.Parent.ItemsTabPanel)
local IndexTabPanel = require(script.Parent.IndexTabPanel)
local AchievementsTabPanel = require(script.Parent.AchievementsTabPanel)
local UnitShowcaseRoom = require(script.Parent.UnitShowcaseRoom)

type InventoryTabId = TopNavBar.InventoryTabId

local InventoryHubUI = {}

local localPlayer = Players.LocalPlayer
local controllersRef: any = nil
local isInitialized = false
local isStarted = false
local isOpen = false
local activeTab: InventoryTabId = "Units"

local rootFrame: Frame? = nil
local topNav: TopNavBar.TopNavBarHandle? = nil
local unitsPanel: UnitsTabPanel.UnitsTabPanelHandle? = nil
local itemsPanel: ItemsTabPanel.ItemsTabPanelHandle? = nil
local indexPanel: IndexTabPanel.IndexTabPanelHandle? = nil
local achievePanel: AchievementsTabPanel.AchievementsTabPanelHandle? = nil

local function playSFX(name: string)
	if controllersRef and controllersRef.WorldAndVFXController and controllersRef.WorldAndVFXController.PlayLocalSFX then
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

local function switchTab(targetTab: InventoryTabId, subContext: any?)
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

	local function applyContentBounds(bottomY: number)
		local topY = bottomY + 6
		contentHost.Position = UDim2.fromOffset(0, topY)
		contentHost.Size = UDim2.new(1, 0, 1, -topY)
	end

	local nav = TopNavBar.Create(
		root,
		function(tabId: InventoryTabId)
			playSFX("Button")
			switchTab(tabId, nil)
		end,
		function()
			playSFX("Button")
			UIComponents.CloseModal("Inventory")
		end,
		applyContentBounds
	)
	topNav = nav
	applyContentBounds(nav.GetBottomY())

	unitsPanel = UnitsTabPanel.Create(contentHost, playSFX, function(series: Types.AnimeSeries)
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
			switchTab(targetTab, subCtx)
		end,
		Close = function()
			if not isOpen then
				return
			end
			isOpen = false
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

