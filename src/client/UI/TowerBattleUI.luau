--!strict

-- TowerBattleUI: Complete Infinite Tower HUD, Lobby Launcher (Solo & Co-op 2P),
-- Grid Prep Phase Unit Placement (click unit -> click blue 3D tile), 1/3 Roguelike Buff Modal,
-- Mystery Event Modal, Treasure Room Modal, and x2 Speed toggle.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local TowerConfig = require(ReplicatedStorage.Shared.TowerConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local TowerBattleUI = {}

local localPlayer = Players.LocalPlayer
local controllersRef: any = nil
local screenGui: ScreenGui? = nil
local latestState: any = nil
local selectedUnitGUID: string? = nil

-- UI References
local lobbyFrame: Frame? = nil
local battleBar: Frame? = nil
local prepDrawer: Frame? = nil
local buffModal: Frame? = nil
local eventModal: Frame? = nil
local treasureModal: Frame? = nil
local statusLabel: TextLabel? = nil
local speedBtn: TextButton? = nil
local readyBtn: TextButton? = nil
local toastLabel: TextLabel? = nil

local function showToast(msg: string, color: Color3?)
	if not toastLabel then
		return
	end
	toastLabel.Text = msg
	toastLabel.TextColor3 = color or Color3.fromRGB(255, 232, 128)
	toastLabel.Visible = true
	task.delay(3.0, function()
		if toastLabel and toastLabel.Text == msg then
			toastLabel.Visible = false
		end
	end)
end

local function invokeTower(payload: { [string]: any })
	local fn = Remotes.GetFunction(Remotes.FunctionNames.TowerAction)
	local ok, res = pcall(function()
		return fn:InvokeServer(payload)
	end)
	if not ok then
		showToast("Tower request failed.", Color3.fromRGB(255, 96, 96))
		return nil
	end
	if type(res) == "table" and res.Message then
		showToast(res.Message, if res.Success then Color3.fromRGB(120, 245, 160) else Color3.fromRGB(255, 110, 110))
	end
	return res
end

local function makeStyledButton(parent: Instance, text: string, size: UDim2, pos: UDim2, bg: Color3): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = size
	btn.Position = pos
	btn.BackgroundColor3 = bg
	btn.TextColor3 = Color3.fromRGB(245, 248, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 14
	btn.Text = text
	btn.AutoButtonColor = true
	btn.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = btn
	btn.Parent = parent
	return btn
end

local function clearChildrenOfClass(parent: Instance, className: string)
	for _, c in ipairs(parent:GetChildren()) do
		if c:IsA(className) then
			c:Destroy()
		end
	end
end

local function rebuildPrepUnitList()
	if not prepDrawer then
		return
	end
	local listFrame = prepDrawer:FindFirstChild("UnitScroll") :: ScrollingFrame?
	if not listFrame then
		return
	end
	clearChildrenOfClass(listFrame, "TextButton")

	local uiComp = controllersRef and controllersRef.UIComponents
	local profile = if uiComp and uiComp.GetProfileSnapshot then uiComp.GetProfileSnapshot() else nil
	if not profile or not profile.Units then
		return
	end

	local order = 0
	for guid, unit in pairs(profile.Units) do
		if unit.AssignedMineZone == nil then
			order += 1
			local def = GameConfig.Units[unit.UnitId]
			local name = if def then def.Name else unit.UnitId
			local role = if def and def.CombatRole then def.CombatRole else "Fighter"
			local isSel = (selectedUnitGUID == guid)
			local btn = makeStyledButton(
				listFrame,
				string.format("[%s] %s (%d★ Lv.%d)", role, name, unit.Stars or 1, unit.Level or 1),
				UDim2.new(0, 175, 0, 44),
				UDim2.new(0, 0, 0, 0),
				if isSel then Color3.fromRGB(58, 148, 245) else Color3.fromRGB(36, 42, 62)
			)
			btn.LayoutOrder = order
			btn.MouseButton1Click:Connect(function()
				selectedUnitGUID = guid
				showToast("Selected " .. name .. " — Click a blue Grid tile to deploy!", Color3.fromRGB(138, 224, 255))
				rebuildPrepUnitList()
			end)
		end
	end
end

local function rebuildBuffModal(state: any)
	if not buffModal then
		return
	end
	local container = buffModal:FindFirstChild("CardsContainer") :: Frame?
	if not container then
		return
	end
	clearChildrenOfClass(container, "TextButton")

	local choices = state.PendingBuffChoices or {}
	for i, buffId in ipairs(choices) do
		local def = TowerConfig.RoguelikeBuffsById[buffId]
		if def then
			local curLv = (state.MyBuffs and state.MyBuffs[buffId]) or 0
			local card = makeStyledButton(
				container,
				string.format("%s (Lv.%d -> %d)\n%s", def.Name, curLv, curLv + 1, def.Description),
				UDim2.new(0, 180, 0, 150),
				UDim2.new(0, (i - 1) * 192, 0, 0),
				Color3.fromRGB(30, 36, 54)
			)
			card.TextWrapped = true
			local stroke = Instance.new("UIStroke")
			stroke.Color = def.AccentColor
			stroke.Thickness = 2
			stroke.Parent = card
			card.MouseButton1Click:Connect(function()
				invokeTower({ Action = "PickBuff", BuffId = buffId })
			end)
		end
	end
end

local function rebuildEventModal(state: any)
	if not eventModal or not state.CurrentEvent then
		return
	end
	local titleLbl = eventModal:FindFirstChild("Title") :: TextLabel?
	local descLbl = eventModal:FindFirstChild("Desc") :: TextLabel?
	local choicesFrame = eventModal:FindFirstChild("Choices") :: Frame?
	if titleLbl then titleLbl.Text = state.CurrentEvent.Title end
	if descLbl then descLbl.Text = state.CurrentEvent.Description end
	if choicesFrame then
		clearChildrenOfClass(choicesFrame, "TextButton")
		for idx, ch in ipairs(state.CurrentEvent.Choices) do
			local btn = makeStyledButton(
				choicesFrame,
				string.format("%s\n(%s)", ch.Label, ch.Description),
				UDim2.new(1, 0, 0, 56),
				UDim2.new(0, 0, 0, (idx - 1) * 64),
				Color3.fromRGB(48, 56, 84)
			)
			btn.TextWrapped = true
			btn.MouseButton1Click:Connect(function()
				invokeTower({ Action = "ResolveEvent", ChoiceId = ch.ChoiceId })
			end)
		end
	end
end

local function applyTowerState(state: any)
	latestState = state
	local phase = if state then state.Phase else "Exited"
	local camCtrl = controllersRef and controllersRef.TowerCameraController

	if phase == "Exited" or not state then
		if camCtrl then camCtrl.Disable() end
		if battleBar then battleBar.Visible = false end
		if prepDrawer then prepDrawer.Visible = false end
		if buffModal then buffModal.Visible = false end
		if eventModal then eventModal.Visible = false end
		if treasureModal then treasureModal.Visible = false end
		return
	end

	if lobbyFrame then lobbyFrame.Visible = false end
	if camCtrl and state.ArenaOrigin then
		camCtrl.Enable(state.ArenaOrigin)
	end

	if battleBar then battleBar.Visible = true end
	if statusLabel then
		local affixText = if state.ActiveAffix then (" | Affix: " .. state.ActiveAffix.Name) else ""
		statusLabel.Text = string.format(
			"FLOOR %d (%s) | %s | Time: %ds%s",
			state.Floor or 1,
			tostring(state.RoomType or "Combat"),
			tostring(phase),
			state.TimeLeftSec or 0,
			affixText
		)
	end
	if speedBtn then
		speedBtn.Text = string.format("Speed: %dx", state.SpeedMult or 1)
	end
	if readyBtn then
		readyBtn.Visible = (phase == "Prep" or phase == "Lobby")
		readyBtn.Text = if phase == "Lobby" then "START CO-OP" elseif state.Ready then "WAITING..." else "START COMBAT"
	end

	if prepDrawer then
		prepDrawer.Visible = (phase == "Prep")
		if phase == "Prep" then
			rebuildPrepUnitList()
		end
	end
	if buffModal then
		buffModal.Visible = (phase == "BuffPick")
		if phase == "BuffPick" then
			rebuildBuffModal(state)
		end
	end
	if eventModal then
		eventModal.Visible = (phase == "MysteryEvent")
		if phase == "MysteryEvent" then
			rebuildEventModal(state)
		end
	end
	if treasureModal then
		treasureModal.Visible = (phase == "Treasure")
	end

	if phase == "Victory" then
		showToast("CONGRATULATIONS! Floor 50 Conquered! Floor 51+ coming in future updates!", Color3.fromRGB(255, 224, 96))
	elseif phase == "Defeat" then
		showToast("DEFEAT! Return to Lobby and resume from your latest 10-floor Checkpoint.", Color3.fromRGB(255, 92, 92))
	end
end

local function buildUI()
	local pg = localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "InfiniteTowerUI"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = pg
	screenGui = gui

	-- Floating Tower Entry Button (Bottom-Center Left)
	local openTowerBtn = makeStyledButton(
		gui,
		"INFINITE TOWER",
		UDim2.new(0, 155, 0, 42),
		UDim2.new(0.5, -245, 1, -58),
		Color3.fromRGB(168, 46, 72)
	)
	openTowerBtn.MouseButton1Click:Connect(function()
		if lobbyFrame then
			lobbyFrame.Visible = not lobbyFrame.Visible
		end
	end)

	-- Toast Banner
	local toast = Instance.new("TextLabel")
	toast.Size = UDim2.new(0, 520, 0, 34)
	toast.Position = UDim2.new(0.5, -260, 0, 74)
	toast.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
	toast.BackgroundTransparency = 0.15
	toast.Font = Enum.Font.GothamBold
	toast.TextSize = 15
	toast.TextColor3 = Color3.fromRGB(255, 232, 128)
	toast.Visible = false
	toast.Parent = gui
	Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 8)
	toastLabel = toast

	-- 1. Tower Lobby Modal (Checkpoint + Solo / Co-op 2P + Potions)
	local lobby = Instance.new("Frame")
	lobby.Size = UDim2.new(0, 460, 0, 320)
	lobby.Position = UDim2.new(0.5, -230, 0.5, -160)
	lobby.BackgroundColor3 = Color3.fromRGB(20, 24, 38)
	lobby.Visible = false
	lobby.Parent = gui
	Instance.new("UICorner", lobby).CornerRadius = UDim.new(0, 12)
	lobbyFrame = lobby

	local lTitle = Instance.new("TextLabel")
	lTitle.Size = UDim2.new(1, -24, 0, 38)
	lTitle.Position = UDim2.new(0, 12, 0, 8)
	lTitle.BackgroundTransparency = 1
	lTitle.Font = Enum.Font.GothamBlack
	lTitle.TextSize = 20
	lTitle.TextColor3 = Color3.fromRGB(255, 220, 110)
	lTitle.Text = "INFINITE TOWER (FLOORS 1 - 50)"
	lTitle.Parent = lobby

	local selectedCheckpoint = 1
	local useDmgPot = false
	local useDropPot = false

	local cpLabel = Instance.new("TextLabel")
	cpLabel.Size = UDim2.new(1, -24, 0, 24)
	cpLabel.Position = UDim2.new(0, 12, 0, 50)
	cpLabel.BackgroundTransparency = 1
	cpLabel.Font = Enum.Font.GothamBold
	cpLabel.TextSize = 14
	cpLabel.TextColor3 = Color3.fromRGB(190, 210, 255)
	cpLabel.Text = "Select Checkpoint (Boss Every 10F, Buff Every 5F):"
	cpLabel.Parent = lobby

	local checkpoints = { 1, 11, 21, 31, 41 }
	for i, cp in ipairs(checkpoints) do
		local cpBtn = makeStyledButton(
			lobby,
			"F" .. tostring(cp),
			UDim2.new(0, 76, 0, 34),
			UDim2.new(0, 18 + (i - 1) * 86, 0, 80),
			Color3.fromRGB(46, 56, 86)
		)
		cpBtn.MouseButton1Click:Connect(function()
			selectedCheckpoint = cp
			showToast("Selected Checkpoint: Floor " .. tostring(cp), Color3.fromRGB(138, 224, 255))
		end)
	end

	local dmgToggle = makeStyledButton(lobby, "Damage Potion: OFF", UDim2.new(0, 205, 0, 34), UDim2.new(0, 18, 0, 130), Color3.fromRGB(46, 48, 66))
	dmgToggle.MouseButton1Click:Connect(function()
		useDmgPot = not useDmgPot
		dmgToggle.Text = "Damage Potion: " .. (if useDmgPot then "ON" else "OFF")
	end)

	local dropToggle = makeStyledButton(lobby, "Drop Potion: OFF", UDim2.new(0, 205, 0, 34), UDim2.new(0, 236, 0, 130), Color3.fromRGB(46, 48, 66))
	dropToggle.MouseButton1Click:Connect(function()
		useDropPot = not useDropPot
		dropToggle.Text = "Drop Potion: " .. (if useDropPot then "ON" else "OFF")
	end)

	local soloBtn = makeStyledButton(lobby, "ENTER SOLO TOWER", UDim2.new(0, 205, 0, 44), UDim2.new(0, 18, 0, 185), Color3.fromRGB(52, 168, 96))
	soloBtn.MouseButton1Click:Connect(function()
		invokeTower({ Action = "StartRun", StartFloor = selectedCheckpoint, IsCoop = false, UseDamagePotion = useDmgPot, UseDropPotion = useDropPot })
	end)

	local coopCreateBtn = makeStyledButton(lobby, "HOST CO-OP (2P)", UDim2.new(0, 205, 0, 44), UDim2.new(0, 236, 0, 185), Color3.fromRGB(58, 122, 224))
	coopCreateBtn.MouseButton1Click:Connect(function()
		invokeTower({ Action = "StartRun", StartFloor = selectedCheckpoint, IsCoop = true, UseDamagePotion = useDmgPot, UseDropPotion = useDropPot })
	end)

	local coopJoinBtn = makeStyledButton(lobby, "JOIN OPEN CO-OP ROOM", UDim2.new(0, 280, 0, 38), UDim2.new(0, 18, 0, 245), Color3.fromRGB(112, 74, 212))
	coopJoinBtn.MouseButton1Click:Connect(function()
		invokeTower({ Action = "JoinCoop" })
	end)

	local closeLobbyBtn = makeStyledButton(lobby, "CLOSE", UDim2.new(0, 130, 0, 38), UDim2.new(0, 312, 0, 245), Color3.fromRGB(96, 44, 52))
	closeLobbyBtn.MouseButton1Click:Connect(function()
		lobby.Visible = false
	end)

	-- 2. Active Tower Top Bar
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 720, 0, 52)
	bar.Position = UDim2.new(0.5, -360, 0, 12)
	bar.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
	bar.Visible = false
	bar.Parent = gui
	Instance.new("UICorner", bar).CornerRadius = UDim.new(0, 10)
	battleBar = bar

	local sLbl = Instance.new("TextLabel")
	sLbl.Size = UDim2.new(0, 380, 1, 0)
	sLbl.Position = UDim2.new(0, 12, 0, 0)
	sLbl.BackgroundTransparency = 1
	sLbl.Font = Enum.Font.GothamBold
	sLbl.TextSize = 14
	sLbl.TextXAlignment = Enum.TextXAlignment.Left
	sLbl.TextColor3 = Color3.fromRGB(240, 245, 255)
	sLbl.Parent = bar
	statusLabel = sLbl

	local sBtn = makeStyledButton(bar, "Speed: 1x", UDim2.new(0, 96, 0, 36), UDim2.new(0, 400, 0, 8), Color3.fromRGB(58, 92, 168))
	sBtn.MouseButton1Click:Connect(function()
		invokeTower({ Action = "ToggleSpeed" })
	end)
	speedBtn = sBtn

	local rBtn = makeStyledButton(bar, "START COMBAT", UDim2.new(0, 122, 0, 36), UDim2.new(0, 504, 0, 8), Color3.fromRGB(48, 178, 98))
	rBtn.MouseButton1Click:Connect(function()
		if latestState and latestState.Phase == "Lobby" then
			invokeTower({ Action = "StartCoopNow" })
		else
			invokeTower({ Action = "ReadyCombat" })
		end
	end)
	readyBtn = rBtn

	local leaveBtn = makeStyledButton(bar, "LEAVE", UDim2.new(0, 78, 0, 36), UDim2.new(0, 634, 0, 8), Color3.fromRGB(158, 48, 56))
	leaveBtn.MouseButton1Click:Connect(function()
		invokeTower({ Action = "Leave" })
	end)

	-- 3. Prep Phase Unit Drawer (Bottom)
	local drawer = Instance.new("Frame")
	drawer.Size = UDim2.new(0, 660, 0, 84)
	drawer.Position = UDim2.new(0.5, -330, 1, -96)
	drawer.BackgroundColor3 = Color3.fromRGB(20, 24, 38)
	drawer.Visible = false
	drawer.Parent = gui
	Instance.new("UICorner", drawer).CornerRadius = UDim.new(0, 10)
	prepDrawer = drawer

	local hint = Instance.new("TextLabel")
	hint.Size = UDim2.new(1, -16, 0, 22)
	hint.Position = UDim2.new(0, 8, 0, 4)
	hint.BackgroundTransparency = 1
	hint.Font = Enum.Font.GothamBold
	hint.TextSize = 13
	hint.TextColor3 = Color3.fromRGB(142, 212, 255)
	hint.Text = "PREP PHASE: Click a unit below, then click any BLUE Grid tile to position your squad!"
	hint.Parent = drawer

	local uScroll = Instance.new("ScrollingFrame")
	uScroll.Name = "UnitScroll"
	uScroll.Size = UDim2.new(1, -16, 0, 52)
	uScroll.Position = UDim2.new(0, 8, 0, 28)
	uScroll.BackgroundTransparency = 1
	uScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	uScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	uScroll.ScrollingDirection = Enum.ScrollingDirection.X
	uScroll.Parent = drawer
	local hLayout = Instance.new("UIListLayout")
	hLayout.FillDirection = Enum.FillDirection.Horizontal
	hLayout.Padding = UDim.new(0, 8)
	hLayout.Parent = uScroll

	-- 4. Roguelike Buff Pick Modal (1 of 3)
	local bModal = Instance.new("Frame")
	bModal.Size = UDim2.new(0, 600, 0, 270)
	bModal.Position = UDim2.new(0.5, -300, 0.5, -135)
	bModal.BackgroundColor3 = Color3.fromRGB(20, 24, 38)
	bModal.Visible = false
	bModal.Parent = gui
	Instance.new("UICorner", bModal).CornerRadius = UDim.new(0, 12)
	buffModal = bModal

	local bTitle = Instance.new("TextLabel")
	bTitle.Size = UDim2.new(1, 0, 0, 40)
	bTitle.BackgroundTransparency = 1
	bTitle.Font = Enum.Font.GothamBlack
	bTitle.TextSize = 19
	bTitle.TextColor3 = Color3.fromRGB(255, 218, 92)
	bTitle.Text = "CHOOSE 1 ROGUELIKE BUFF"
	bTitle.Parent = bModal

	local cardsContainer = Instance.new("Frame")
	cardsContainer.Name = "CardsContainer"
	cardsContainer.Size = UDim2.new(0, 564, 0, 156)
	cardsContainer.Position = UDim2.new(0, 18, 0, 48)
	cardsContainer.BackgroundTransparency = 1
	cardsContainer.Parent = bModal

	local rerollBtn = makeStyledButton(bModal, "REROLL BUFFS (1 Scroll)", UDim2.new(0, 220, 0, 38), UDim2.new(0.5, -110, 1, -48), Color3.fromRGB(118, 68, 212))
	rerollBtn.MouseButton1Click:Connect(function()
		invokeTower({ Action = "RerollBuffs" })
	end)

	-- 5. Mystery Event Modal
	local eModal = Instance.new("Frame")
	eModal.Size = UDim2.new(0, 480, 0, 260)
	eModal.Position = UDim2.new(0.5, -240, 0.5, -130)
	eModal.BackgroundColor3 = Color3.fromRGB(22, 24, 42)
	eModal.Visible = false
	eModal.Parent = gui
	Instance.new("UICorner", eModal).CornerRadius = UDim.new(0, 12)
	eventModal = eModal

	local eTitle = Instance.new("TextLabel")
	eTitle.Name = "Title"
	eTitle.Size = UDim2.new(1, -24, 0, 34)
	eTitle.Position = UDim2.new(0, 12, 0, 10)
	eTitle.BackgroundTransparency = 1
	eTitle.Font = Enum.Font.GothamBlack
	eTitle.TextSize = 18
	eTitle.TextColor3 = Color3.fromRGB(218, 152, 255)
	eTitle.Parent = eModal

	local eDesc = Instance.new("TextLabel")
	eDesc.Name = "Desc"
	eDesc.Size = UDim2.new(1, -24, 0, 46)
	eDesc.Position = UDim2.new(0, 12, 0, 46)
	eDesc.BackgroundTransparency = 1
	eDesc.Font = Enum.Font.Gotham
	eDesc.TextSize = 14
	eDesc.TextWrapped = true
	eDesc.TextColor3 = Color3.fromRGB(225, 230, 245)
	eDesc.Parent = eModal

	local eChoices = Instance.new("Frame")
	eChoices.Name = "Choices"
	eChoices.Size = UDim2.new(1, -24, 0, 140)
	eChoices.Position = UDim2.new(0, 12, 0, 104)
	eChoices.BackgroundTransparency = 1
	eChoices.Parent = eModal

	-- 6. Treasure Room Modal
	local tModal = Instance.new("Frame")
	tModal.Size = UDim2.new(0, 360, 0, 170)
	tModal.Position = UDim2.new(0.5, -180, 0.5, -85)
	tModal.BackgroundColor3 = Color3.fromRGB(26, 24, 38)
	tModal.Visible = false
	tModal.Parent = gui
	Instance.new("UICorner", tModal).CornerRadius = UDim.new(0, 12)
	treasureModal = tModal

	local tTitle = Instance.new("TextLabel")
	tTitle.Size = UDim2.new(1, 0, 0, 44)
	tTitle.Position = UDim2.new(0, 0, 0, 16)
	tTitle.BackgroundTransparency = 1
	tTitle.Font = Enum.Font.GothamBlack
	tTitle.TextSize = 20
	tTitle.TextColor3 = Color3.fromRGB(255, 214, 72)
	tTitle.Text = "TREASURE CHEST ROOM!"
	tTitle.Parent = tModal

	local openChestBtn = makeStyledButton(tModal, "OPEN CHEST (GEMS + COINS)", UDim2.new(0, 260, 0, 48), UDim2.new(0.5, -130, 0, 88), Color3.fromRGB(218, 152, 34))
	openChestBtn.MouseButton1Click:Connect(function()
		invokeTower({ Action = "ClaimTreasure" })
	end)
end

function TowerBattleUI.Init(controllers: any)
	controllersRef = controllers
end

function TowerBattleUI.Start()
	buildUI()

	Remotes.GetEvent(Remotes.EventNames.TowerStateSync).OnClientEvent:Connect(applyTowerState)

	-- 3D Grid Tile click listener for Prep Phase placement
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or not latestState or latestState.Phase ~= "Prep" or not selectedUnitGUID then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local cam = Workspace.CurrentCamera
			if not cam then
				return
			end
			local ray = cam:ViewportPointToRay(input.Position.X, input.Position.Y)
			local result = Workspace:Raycast(ray.Origin, ray.Direction * 250)
			if result and result.Instance and result.Instance:GetAttribute("IsDeployable") == true then
				local col = result.Instance:GetAttribute("Col")
				local row = result.Instance:GetAttribute("Row")
				if type(col) == "number" and type(row) == "number" then
					invokeTower({
						Action = "PlaceUnit",
						UnitGUID = selectedUnitGUID,
						Col = col,
						Row = row,
					})
				end
			end
		end
	end)
end

return TowerBattleUI
