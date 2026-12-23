--!strict

-- MineAndShopUI: Quick-Access Idle AFK Unit Mine Manager (anywhere) + TowerCoin Shop
-- + Quick-Sell Monster Drops + Unit Star Merge (1*->5*) & Potential Reroll (PotentialStone).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local MineAndShopUI = {}

local localPlayer = Players.LocalPlayer
local controllersRef: any = nil
local mineModal: Frame? = nil
local shopModal: Frame? = nil
local mineStatusLabel: TextLabel? = nil
local mineZoneList: ScrollingFrame? = nil
local shopToast: TextLabel? = nil
local selectedZoneIndex = 1
local latestMineData: any = nil

local function toast(msg: string, ok: boolean)
	if not shopToast then
		return
	end
	shopToast.Text = msg
	shopToast.TextColor3 = if ok then Color3.fromRGB(122, 245, 162) else Color3.fromRGB(255, 112, 112)
	shopToast.Visible = true
	task.delay(3.0, function()
		if shopToast and shopToast.Text == msg then
			shopToast.Visible = false
		end
	end)
end

local function makeBtn(parent: Instance, text: string, size: UDim2, pos: UDim2, bg: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = bg
	b.TextColor3 = Color3.fromRGB(245, 248, 255)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.Text = text
	b.BorderSizePixel = 0
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
	b.Parent = parent
	return b
end

local function invokeMine(payload: { [string]: any })
	local fn = Remotes.GetFunction(Remotes.FunctionNames.MineIdleAction)
	local ok, res = pcall(function()
		return fn:InvokeServer(payload)
	end)
	if ok and type(res) == "table" then
		if res.Message and res.Message ~= "OK" then
			toast(res.Message, res.Success == true)
		end
		return res
	end
	return nil
end

local function invokeShop(payload: { [string]: any })
	local fn = Remotes.GetFunction(Remotes.FunctionNames.ShopAndSellAction)
	local ok, res = pcall(function()
		return fn:InvokeServer(payload)
	end)
	if ok and type(res) == "table" and res.Message then
		toast(res.Message, res.Success == true)
		return res
	end
	return nil
end

local function refreshMineUI()
	if not mineStatusLabel or not mineZoneList then
		return
	end
	local data = latestMineData
	if data and data.Pending then
		local p = data.Pending
		local pct = math.floor((p.FillRatio or 0) * 100)
		local capHrs = math.floor((p.CapSeconds or 28800) / 3600)
		mineStatusLabel.Text = string.format(
			"Mine Lv.%d | Storage Lv.%d (%dh Cap - %d%% Full) | Power: %d | Pending: +%d TowerCoin, +%d EXP",
			data.MineLevel or 1,
			data.StorageLevel or 1,
			capHrs,
			pct,
			p.TotalPower or 0,
			p.TowerCoin or 0,
			p.ExpEssence or 0
		)
	end

	for _, c in ipairs(mineZoneList:GetChildren()) do
		if c:IsA("TextButton") then
			c:Destroy()
		end
	end

	local uiComp = controllersRef and controllersRef.UIComponents
	local profile = if uiComp and uiComp.GetProfileSnapshot then uiComp.GetProfileSnapshot() else nil
	if not profile or not profile.Units then
		return
	end

	local y = 0
	for guid, unit in pairs(profile.Units) do
		local def = GameConfig.Units[unit.UnitId]
		local name = if def then def.Name else unit.UnitId
		local inMine = unit.AssignedMineZone ~= nil
		local label = if inMine
			then string.format("[MINING Z%d] %s (%d★) — Click to Recall", unit.AssignedMineZone, name, unit.Stars or 1)
			else string.format("[IDLE] %s (%d★ %s) — Click to Assign Zone %d", name, unit.Stars or 1, if def then def.WorldId else "", selectedZoneIndex)

		local btn = makeBtn(
			mineZoneList,
			label,
			UDim2.new(1, -12, 0, 34),
			UDim2.new(0, 4, 0, y),
			if inMine then Color3.fromRGB(168, 112, 42) else Color3.fromRGB(40, 52, 78)
		)
		btn.MouseButton1Click:Connect(function()
			if inMine then
				invokeMine({ Action = "UnassignUnit", UnitGUID = guid })
			else
				invokeMine({ Action = "AssignUnit", ZoneIndex = selectedZoneIndex, UnitGUID = guid })
			end
		end)
		y += 40
	end
	mineZoneList.CanvasSize = UDim2.new(0, 0, 0, y + 8)
end

local function buildUI()
	local pg = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "IdleMineAndShopUI"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = pg

	-- Floating Quick Access Buttons (Bottom Center-Right)
	local openMineBtn = makeBtn(gui, "IDLE MINE", UDim2.new(0, 130, 0, 42), UDim2.new(0.5, -75, 1, -58), Color3.fromRGB(186, 122, 36))
	openMineBtn.MouseButton1Click:Connect(function()
		if mineModal then
			mineModal.Visible = not mineModal.Visible
			if mineModal.Visible then
				if shopModal then shopModal.Visible = false end
				local res = invokeMine({ Action = "GetStatus" })
				if res and res.Data then
					latestMineData = res.Data
				end
				refreshMineUI()
			end
		end
	end)

	local openShopBtn = makeBtn(gui, "TOWER SHOP", UDim2.new(0, 140, 0, 42), UDim2.new(0.5, 68, 1, -58), Color3.fromRGB(54, 132, 188))
	openShopBtn.MouseButton1Click:Connect(function()
		if shopModal then
			shopModal.Visible = not shopModal.Visible
			if shopModal.Visible and mineModal then
				mineModal.Visible = false
			end
		end
	end)

	local tLbl = Instance.new("TextLabel")
	tLbl.Size = UDim2.new(0, 520, 0, 32)
	tLbl.Position = UDim2.new(0.5, -260, 0, 114)
	tLbl.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
	tLbl.Font = Enum.Font.GothamBold
	tLbl.TextSize = 14
	tLbl.Visible = false
	tLbl.Parent = gui
	Instance.new("UICorner", tLbl).CornerRadius = UDim.new(0, 8)
	shopToast = tLbl

	-- 1. IDLE MINE MODAL
	local mModal = Instance.new("Frame")
	mModal.Size = UDim2.new(0, 560, 0, 410)
	mModal.Position = UDim2.new(0.5, -280, 0.5, -205)
	mModal.BackgroundColor3 = Color3.fromRGB(20, 24, 38)
	mModal.Visible = false
	mModal.Parent = gui
	Instance.new("UICorner", mModal).CornerRadius = UDim.new(0, 12)
	mineModal = mModal

	local mTitle = Instance.new("TextLabel")
	mTitle.Size = UDim2.new(1, -24, 0, 32)
	mTitle.Position = UDim2.new(0, 12, 0, 8)
	mTitle.BackgroundTransparency = 1
	mTitle.Font = Enum.Font.GothamBlack
	mTitle.TextSize = 18
	mTitle.TextColor3 = Color3.fromRGB(255, 206, 86)
	mTitle.Text = "IDLE AFK UNIT MINE (4-16 SLOTS | 8h-16h STORAGE)"
	mTitle.Parent = mModal

	local mStatus = Instance.new("TextLabel")
	mStatus.Size = UDim2.new(1, -24, 0, 28)
	mStatus.Position = UDim2.new(0, 12, 0, 42)
	mStatus.BackgroundTransparency = 1
	mStatus.Font = Enum.Font.GothamBold
	mStatus.TextSize = 13
	mStatus.TextColor3 = Color3.fromRGB(180, 224, 255)
	mStatus.Text = "Assign surplus units to mine 24/7!"
	mStatus.Parent = mModal
	mineStatusLabel = mStatus

	-- Zone Selector Tabs (1..4)
	for z = 1, 4 do
		local zCfg = GameConfig.IdleMine.Zones[z]
		local zBtn = makeBtn(
			mModal,
			string.format("Z%d: %s", z, zCfg.BonusWorldId),
			UDim2.new(0, 128, 0, 30),
			UDim2.new(0, 14 + (z - 1) * 134, 0, 74),
			Color3.fromRGB(48, 56, 84)
		)
		zBtn.MouseButton1Click:Connect(function()
			selectedZoneIndex = z
			refreshMineUI()
		end)
	end

	local mScroll = Instance.new("ScrollingFrame")
	mScroll.Size = UDim2.new(1, -24, 0, 200)
	mScroll.Position = UDim2.new(0, 12, 0, 112)
	mScroll.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	mScroll.BorderSizePixel = 0
	mScroll.Parent = mModal
	mineZoneList = mScroll

	-- Mine Action Row
	local collectBtn = makeBtn(mModal, "COLLECT", UDim2.new(0, 125, 0, 38), UDim2.new(0, 14, 0, 322), Color3.fromRGB(48, 178, 98))
	collectBtn.MouseButton1Click:Connect(function() invokeMine({ Action = "Collect" }) end)

	local upgMineBtn = makeBtn(mModal, "UPGRADE MINE", UDim2.new(0, 130, 0, 38), UDim2.new(0, 146, 0, 322), Color3.fromRGB(64, 118, 212))
	upgMineBtn.MouseButton1Click:Connect(function() invokeMine({ Action = "UpgradeMine" }) end)

	local upgCapBtn = makeBtn(mModal, "UPGRADE CAP", UDim2.new(0, 125, 0, 38), UDim2.new(0, 284, 0, 322), Color3.fromRGB(118, 72, 212))
	upgCapBtn.MouseButton1Click:Connect(function() invokeMine({ Action = "UpgradeStorage" }) end)

	local boostBtn = makeBtn(mModal, "2x BOOST", UDim2.new(0, 125, 0, 38), UDim2.new(0, 418, 0, 322), Color3.fromRGB(212, 132, 38))
	boostBtn.MouseButton1Click:Connect(function() invokeMine({ Action = "UseMineBoost" }) end)

	local closeMine = makeBtn(mModal, "CLOSE", UDim2.new(0, 120, 0, 30), UDim2.new(0.5, -60, 1, -38), Color3.fromRGB(112, 42, 52))
	closeMine.MouseButton1Click:Connect(function() mModal.Visible = false end)

	-- 2. TOWERCOIN SHOP & QUICK-SELL MODAL
	local sModal = Instance.new("Frame")
	sModal.Size = UDim2.new(0, 540, 0, 400)
	sModal.Position = UDim2.new(0.5, -270, 0.5, -200)
	sModal.BackgroundColor3 = Color3.fromRGB(20, 24, 38)
	sModal.Visible = false
	sModal.Parent = gui
	Instance.new("UICorner", sModal).CornerRadius = UDim.new(0, 12)
	shopModal = sModal

	local sTitle = Instance.new("TextLabel")
	sTitle.Size = UDim2.new(1, -24, 0, 34)
	sTitle.Position = UDim2.new(0, 12, 0, 8)
	sTitle.BackgroundTransparency = 1
	sTitle.Font = Enum.Font.GothamBlack
	sTitle.TextSize = 18
	sTitle.TextColor3 = Color3.fromRGB(120, 218, 255)
	sTitle.Text = "TOWERCOIN SHOP & QUICK-SELL"
	sTitle.Parent = sModal

	local quickSellBtn = makeBtn(sModal, "QUICK-SELL MONSTER DROPS -> TOWERCOIN", UDim2.new(1, -28, 0, 38), UDim2.new(0, 14, 0, 46), Color3.fromRGB(206, 138, 36))
	quickSellBtn.MouseButton1Click:Connect(function()
		invokeShop({ Action = "QuickSellDrops", IncludeOres = false })
	end)

	local shopScroll = Instance.new("ScrollingFrame")
	shopScroll.Size = UDim2.new(1, -24, 0, 255)
	shopScroll.Position = UDim2.new(0, 12, 0, 92)
	shopScroll.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	shopScroll.BorderSizePixel = 0
	shopScroll.Parent = sModal

	local sy = 6
	for itemId, itemCfg in pairs(GameConfig.TowerShop) do
		local buyBtn = makeBtn(
			shopScroll,
			string.format("BUY %s — %d TowerCoin", itemCfg.Name, itemCfg.CostTowerCoin),
			UDim2.new(1, -14, 0, 36),
			UDim2.new(0, 6, 0, sy),
			Color3.fromRGB(42, 58, 92)
		)
		buyBtn.MouseButton1Click:Connect(function()
			invokeShop({ Action = "BuyItem", ItemId = itemId, Amount = 1 })
		end)
		sy += 42
	end
	shopScroll.CanvasSize = UDim2.new(0, 0, 0, sy + 8)

	local closeShop = makeBtn(sModal, "CLOSE", UDim2.new(0, 120, 0, 32), UDim2.new(0.5, -60, 1, -40), Color3.fromRGB(112, 42, 52))
	closeShop.MouseButton1Click:Connect(function() sModal.Visible = false end)
end

function MineAndShopUI.Init(controllers: any)
	controllersRef = controllers
end

function MineAndShopUI.Start()
	buildUI()
	Remotes.GetEvent(Remotes.EventNames.MineIdleSync).OnClientEvent:Connect(function(snapshot: any)
		latestMineData = snapshot
		if mineModal and mineModal.Visible then
			refreshMineUI()
		end
	end)
end

return MineAndShopUI
