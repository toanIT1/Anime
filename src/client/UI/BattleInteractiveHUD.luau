--!strict
-- Live story, chapter actions [Z], drops [1/2/3] and raid results.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ItemCatalog = require(ReplicatedStorage.Shared.ItemCatalog)
local TraitCatalog = require(ReplicatedStorage.Shared.TraitCatalog)
local RaidCatalog = require(ReplicatedStorage.Shared.RaidCatalog)
local Theme = require(script.Parent.UITheme)
local UI = require(script.Parent.UIComponents)
local V = require(script.Parent.StationUI)

local BattleInteractiveHUD = {}
local M, T, A = Theme.Metrics, Theme.Palette.Text, Theme.Palette.Accents
local row = V.row
local full = UDim2.fromScale(1, 1)
local center = Enum.TextXAlignment.Center
local right = Enum.TextXAlignment.Right
local drops = {
	{ Id = "FireBomb", Key = Enum.KeyCode.One, Name = "FIRE", Icon = "Item_BattleDropPack_Fire", Tint = A.Red },
	{ Id = "FrostBomb", Key = Enum.KeyCode.Two, Name = "FROST", Icon = "Item_BattleDropPack_Frost", Tint = A.Cyan },
	{ Id = "EnergyOrb", Key = Enum.KeyCode.Three, Name = "SURGE", Icon = "Item_BattleDropPack_Storm", Tint = A.Purple },
}
type Tactical = {
	OnStateChanged: ((callback: (any) -> ()) -> () -> ())?,
	SetExternalRaidOrigin: ((Vector3?) -> ())?,
	GetState: (() -> any)?,
}
local tactical: Tactical?
local started = false
local towerInCombat = false
local actionBusy = false
local mechReadyAtClock = 0

local function formatMMSS(sec: number): string
	local s = math.max(0, math.floor(sec))
	return string.format("%02d:%02d", math.floor(s / 60), s % 60)
end

local function towerAction(dropId: string?)
	if not towerInCombat or actionBusy or (not dropId and os.clock() < mechReadyAtClock) then
		return
	end
	actionBusy = true
	local ok, res = pcall(function()
		local remote = Remotes.GetFunction(Remotes.FunctionNames.TowerAction)
		if dropId then
			return remote:InvokeServer({ Action = "UseBattleDrop", DropId = dropId })
		end
		return remote:InvokeServer({ Action = "TriggerChapterMechanic" })
	end)
	actionBusy = false
	if ok and type(res) == "table" and res.Message then
		UI.ShowToast(res.Message, if res.Success then "Success" else "Warning")
	end
end

local function leaveRaid()
	pcall(function()
		Remotes.GetFunction(Remotes.FunctionNames.RaidAction):InvokeServer({ Action = "LeaveRaid" })
	end)
end

local replayBusy = false
local function replayRaid(): boolean
	if replayBusy then
		return false
	end
	replayBusy = true
	local ok, res = pcall(function()
		return Remotes.GetFunction(Remotes.FunctionNames.RaidAction):InvokeServer({ Action = "ReplayRaid" })
	end)
	replayBusy = false
	if ok and type(res) == "table" then
		if res.Message then
			UI.ShowToast(tostring(res.Message), if res.Success then "Success" else "Warning")
		end
		return res.Success == true
	end
	UI.ShowToast("Could not replay Raid. Please try again.", "Warning")
	return false
end

local function onTraitGlobalAnnounce(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local names: { string } = {}
	if type(payload.Traits) == "table" then
		for _, tid in ipairs(payload.Traits) do
			local def = TraitCatalog.Get(tostring(tid))
			table.insert(names, if def then def.Name .. " [" .. def.Rarity .. "]" else tostring(tid))
		end
	end
	local prefix = if payload.IsDoubleRoll then "[3% DUAL TRAIT!] " else "[MYTHICAL TRAIT!] "
	UI.ShowToast(
		("%s%s rolled %s on %s!"):format(
			prefix,
			tostring(payload.PlayerName or "Player"),
			table.concat(names, " + "),
			tostring(payload.UnitName or "Unit")
		),
		"Success"
	)
end

local function panel(parent: Frame, name: string, horizontal: boolean, accent: Theme.AccentSpec): Frame
	local host = V.stack(parent, full, horizontal)
	host.Name = name
	host.AnchorPoint = Vector2.new(0.5, 0)
	host.Visible = false
	V.skin(host, T.Bright, accent.Dark, Theme.Radii.Panel)
	V.gradient(host, Theme.TintedBandGradient(accent, 0.24))
	V.pad(host, M.ContentInset, M.ListGap)
	return host
end

local function show(host: Frame, visible: boolean)
	if host.Visible == visible then
		return
	end
	host.Visible = visible
	if visible then
		V.reveal(host)
	else
		V.release(host)
	end
end

local function rewards(parent: ScrollingFrame, summary: any)
	V.clear(parent)
	parent.CanvasPosition = Vector2.zero
	local isVictory = summary.Victory ~= false
	local accent = if isVictory then A.Gold else A.Red
	local head = V.card(parent, accent)
	V.heading(
		head,
		if isVictory then "Achievements" else "Achieve_Raids",
		tostring(summary.RaidName or "Raid"),
		string.upper(tostring(summary.Difficulty or "Normal")),
		if isVictory then T.Gold else T.Red
	)
	if isVictory then
		V.stat(head, "Profile_TowerCoin", "Tower Coins", "+" .. UI.FormatCommas(tonumber(summary.TowerCoin) or 0), T.Gold)
		V.stat(head, "Summon_GemCrystal", "Gems", "+" .. tostring(summary.Gems or 0), T.Cyan)
	else
		local failReason = if summary.EndedReason == "TimedOut"
			then "Time expired before clearing all waves."
			else "All squad units were knocked out."
		V.label(head, failReason, row(28), "Body", T.Secondary, center)
	end
	if summary.IsDaily and summary.DailyRemaining ~= nil then
		V.stat(
			parent,
			"Achieve_Trial",
			"Daily runs left",
			("%d / %d"):format(tonumber(summary.DailyRemaining) or 0, RaidCatalog.DAILY_MAX_RUNS_PER_DAY)
		)
	end
	if isVictory and type(summary.Materials) == "table" then
		local entries: { { name: string, icon: string, count: number } } = {}
		for id, count in pairs(summary.Materials) do
			local item = ItemCatalog.Get(tostring(id))
			table.insert(entries, {
				name = if item then item.Name else tostring(id),
				icon = if item then item.IconKey else "Store_MineOre",
				count = math.floor(tonumber(count) or 0),
			})
		end
		table.sort(entries, function(a: { read name: string }, b: { read name: string })
			return a.name < b.name
		end)
		for _, entry in entries do
			V.stat(parent, entry.icon, entry.name, "×" .. entry.count, T.Green)
		end
	end
end

local function mount(hud: Frame)
	local root = V.frame(hud, full)
	root.Name = "BattleInteractiveHUD"
	root.ZIndex = 34
	local links: { RBXScriptConnection } = {}
	local strip = panel(root, "TowerInteractiveStrip", true, A.Cyan)
	strip.AnchorPoint = Vector2.new(0.5, 1)
	local mech = V.option(strip, M.AvatarSize, A.Cyan, function()
		towerAction(nil)
	end)
	mech.Name = "ChapterMechanicBtn"
	mech.Size = UDim2.new(0.37, -M.ListGap, 1, 0)
	local skill = V.stack(mech, row(M.HeaderHeight), false, 0)
	local action = V.label(skill, "[Z]   ACTION", row(26), "H3", T.Primary, center)
	local cooldown = V.label(skill, "READY", row(20), "Caption", T.Green, center)
	local charge = V.bar(skill, row(M.ProgressThin), Theme.Gradients.ProgressCyan)
	local buttons = {}
	for i, spec in drops do
		local button = V.option(strip, M.AvatarSize, nil, function()
			towerAction(spec.Id)
		end)
		button.Name = "DropBtn_" .. spec.Id
		button.Size = UDim2.new(0.21, -6, 1, 0)
		local icon = V.icon(button, spec.Icon, M.TabHeight)
		local labels = V.stack(button, full, false, 0)
		local name = V.label(labels, ("[%d]  %s"):format(i, spec.Name), row(24), "Caption", spec.Tint.Light, center)
		local count = V.label(labels, "×0", row(26), "Price", T.Muted, center)
		buttons[spec.Id] = { icon = icon, labels = labels, count = count, name = name }
	end

	local story = panel(root, "ChapterStoryCard", false, A.Gold)
	local line = V.stack(story, row(M.TabHeight), true)
	local speaker = V.label(line, "", UDim2.new(0.40, -M.ButtonHeight, 1, 0), "Caption", T.Gold)
	local title = V.label(line, "", UDim2.new(0.60, -M.ButtonHeight, 1, 0), "Price", T.Primary, right)
	local lastFloor = -1
	local storyUntil = 0
	V.button(line, "Skip", UDim2.fromOffset(M.SlotSize, M.TabHeight), function()
		show(story, false)
	end)
	local dialogue = V.label(story, "", UDim2.new(1, 0, 1, -M.TabHeight - M.ListGap), "Body", T.Secondary)
	dialogue.TextWrapped = true

	local raid = panel(root, "ActiveRaidTopBar", true, A.Cyan)
	local badge = V.icon(raid, "Achieve_Raids", M.ButtonHeight)
	local raidInfo = V.stack(raid, full, false, M.StrokeStrong)
	local raidTitle = V.label(raidInfo, "", row(26), "H3")
	local raidSub = V.label(raidInfo, "", row(22), "Caption", T.Secondary)
	local waves = V.bar(raidInfo, row(M.StrokeHeavy), Theme.Gradients.ProgressCyan)
	local timer = V.label(raid, "", UDim2.fromOffset(M.SlotSize, M.ButtonHeight), "Stat", T.Gold, center)
	V.button(raid, "Leave", UDim2.fromOffset(M.SlotSize, M.ButtonHeight), leaveRaid, A.Red)
	local victory = panel(root, "RaidRewardOverlay", false, A.Gold)
	victory.AnchorPoint = Vector2.new(0.5, 0.5)
	local winTitle = V.label(victory, "RAID CLEARED", row(M.TabHeight), "H2", T.Gold, center)
	UI.ApplyTextStroke(winTitle, Theme.Typography.Scale.H2.Stroke, Theme.StrokePresets.TextOutline.Color)
	local loot = V.scroll(victory, UDim2.new(1, 0, 1, -M.TabHeight - M.ButtonHeightLarge - 2 * M.ListGap), A.Gold)
	local victoryActions = V.stack(victory, row(M.ButtonHeightLarge), true, M.ListGap)
	victoryActions.Name = "RaidResultActions"
	local playAgainBtn = V.button(victoryActions, "PLAY AGAIN", UDim2.new(0.5, -M.ListGap * 0.5, 1, 0), function()
		if replayRaid() then
			show(victory, false)
		end
	end, A.Green)
	playAgainBtn.Name = "PlayAgainBtn"
	local returnLobbyBtn = V.button(victoryActions, "RETURN TO LOBBY", UDim2.new(0.5, -M.ListGap * 0.5, 1, 0), function()
		show(victory, false)
		leaveRaid()
	end, A.Gold)
	returnLobbyBtn.Name = "ReturnLobbyBtn"
	local layerScale = hud:FindFirstChildOfClass("UIScale")
	local function fit()
		local scale = if layerScale then layerScale.Scale else 1
		local vp = hud.AbsoluteSize / scale
		local dock = hud:FindFirstChild("BottomSquadDock")
		local bottom = if dock and dock:IsA("Frame") then dock.Size.Y.Offset - dock.Position.Y.Offset else 106
		local guide = hud:FindFirstChild("TutorialGuideRibbon")
		if guide and guide:IsA("GuiObject") and guide.Position.Y.Scale == 1 then
			bottom = math.max(bottom, guide.Size.Y.Offset - guide.Position.Y.Offset)
		end
		-- Only reserve the side menus where they actually share a row with combat.
		local function place(host: Frame, top: number, height: number, preferred: number): number
			local x1, x2 = M.PanelPadding, vp.X - M.PanelPadding
			for _, key in { "LeftHudAnchor", "RightHudAnchor", "BottomRightActions" } do
				local side = hud:FindFirstChild(key)
				if not side or not side:IsA("Frame") then
					continue
				end
				local pos = side.Position
				local y = vp.Y * pos.Y.Scale + pos.Y.Offset - side.AnchorPoint.Y * side.Size.Y.Offset
				local extent = side.Size.Y.Offset + (if key == "LeftHudAnchor" then M.HeaderHeight else 0)
				if top + height <= y or top >= y + extent then
					continue
				end
				if key == "LeftHudAnchor" then
					x1 = math.max(x1, pos.X.Offset + side.Size.X.Offset + M.ListGap)
				else
					x2 = math.min(x2, vp.X + pos.X.Offset - side.Size.X.Offset - M.ListGap)
				end
			end
			local width = math.min(preferred, x2 - x1)
			local x = math.clamp(vp.X / 2, x1 + width / 2, x2 - width / 2)
			host.Position = UDim2.fromOffset(x, top + height * host.AnchorPoint.Y)
			host.Size = UDim2.fromOffset(width, height)
			return width
		end
		local stripHeight = M.AvatarSize + 2 * M.ListGap
		local stripWidth = place(strip, vp.Y - bottom - M.ListGap - stripHeight, stripHeight, 700)
		local small = stripWidth < 620
		for _, b in buttons do
			b.icon.Visible = not small
			b.labels.Size = UDim2.new(1, if small then 0 else -M.TabHeight - M.ListGap, 0, 50)
		end
		place(story, 118, 110, 640)
		local raidWidth = place(raid, 54, M.SlotSize, 700)
		badge.Visible = raidWidth >= 620
		raidInfo.Size = UDim2.new(
			1,
			-2 * (M.SlotSize + M.ListGap) - (if badge.Visible then M.ButtonHeight + M.ListGap else 0),
			0,
			M.HeaderHeight
		)
		local top = 54 + M.SlotSize + M.ListGap
		local available = vp.Y - top - bottom - M.ListGap
		local height = math.clamp(available, 180, 460)
		place(victory, top + (available - height) / 2, height, 480)
	end
	fit()
	table.insert(links, hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
	local function onChild(child: Instance)
		if child.Name == "TutorialGuideRibbon" or child.Name == "BottomSquadDock" then
			fit()
		end
	end
	table.insert(links, hud.ChildAdded:Connect(onChild))
	table.insert(links, hud.ChildRemoved:Connect(onChild))

	local raidDeadline = 0
	local duration = 1
	local lastTick, lastSecond = -1, -1
	local heartbeat: RBXScriptConnection?
	local function tickHUD()
		local now = os.clock()
		if story.Visible and now >= storyUntil then
			show(story, false)
		end
		if towerInCombat then
			local ticks = math.max(0, math.ceil((mechReadyAtClock - now) * 10))
			if ticks ~= lastTick then
				lastTick = ticks
				cooldown.Text = if ticks > 0 then ("%.1fs"):format(ticks / 10) else "READY"
				cooldown.TextColor3 = if ticks > 0 then T.Secondary else T.Green
				charge.Size = UDim2.fromScale(1 - math.clamp(ticks / (duration * 10), 0, 1), 1)
			end
		end
		if raid.Visible then
			local seconds = math.max(0, math.floor(raidDeadline - now))
			if seconds ~= lastSecond then
				lastSecond = seconds
				timer.Text = formatMMSS(seconds)
				timer.TextColor3 = if seconds <= 10 then T.Red else T.Gold
			end
		end
		if not story.Visible and not raid.Visible and (not towerInCombat or lastTick == 0) and heartbeat then
			heartbeat:Disconnect()
			heartbeat = nil
		end
	end
	local function updateClock()
		if not heartbeat and (story.Visible or raid.Visible or (towerInCombat and mechReadyAtClock > os.clock())) then
			heartbeat = RunService.Heartbeat:Connect(tickHUD)
		end
		tickHUD()
	end

	local function onTowerState(state: any)
		if type(state) ~= "table" or state.InTower ~= true then
			towerInCombat = false
			lastFloor = -1
			mechReadyAtClock = 0
			show(strip, false)
			show(story, false)
			updateClock()
			return
		end
		towerInCombat = state.Phase == "Combat"
		show(strip, towerInCombat)
		local chapter = state.ChapterMechanic
		if chapter then
			action.Text = "[Z]  " .. string.upper(tostring(chapter.ActionLabel or "ACTION"))
			duration = math.max(1, tonumber(chapter.CooldownSec) or 1)
			mechReadyAtClock = os.clock() + (tonumber(chapter.ReadyIn) or 0)
		end
		local stock = state.BattleDropStock
		for dropId, b in buttons do
			local count = if type(stock) == "table" then math.floor(tonumber(stock[dropId]) or 0) else 0
			b.count.Text = "×" .. count
			b.count.TextColor3 = if count > 0 then T.Primary else T.Muted
			b.icon.ImageTransparency = if count > 0 then 0 else 0.55
			b.name.TextTransparency = if count > 0 then 0 else 0.25
		end
		local beat = state.StoryBeat
		local floor = tonumber(state.Floor) or 1
		if type(beat) == "table" and floor ~= lastFloor then
			lastFloor = floor
			speaker.Text = string.upper(tostring(beat.Speaker or "Chronicle"))
			title.Text = tostring(beat.Title or "")
			dialogue.Text = tostring(beat.Line or "")
			storyUntil = os.clock() + 9
			show(story, true)
		end
		updateClock()
		local chest = state.LastChestSummary
		if state.Phase == "RewardChest" and type(chest) == "table" and type(chest.FirstClearMilestone) == "table" then
			local m = chest.FirstClearMilestone
			UI.ShowToast(
				("FIRST CLEAR! %s: +%d Trait Shards, +%d Gems!"):format(
					tostring(m.Title),
					tonumber(m.TraitShards) or 0,
					tonumber(m.Gems) or 0
				),
				"Success"
			)
		end
	end

	local controller = tactical
	local setOrigin = controller and controller.SetExternalRaidOrigin
	local function onRaidState(payload: any)
		if type(payload) ~= "table" then
			return
		end
		if payload.InRaid ~= true then
			show(raid, false)
			show(victory, false)
			V.clear(loot)
			if setOrigin then
				setOrigin(nil)
			end
			updateClock()
			return
		end
		if setOrigin and typeof(payload.ArenaOrigin) == "Vector3" then
			setOrigin(payload.ArenaOrigin)
		end
		show(raid, true)
		local wave = tonumber(payload.Wave) or 1
		local total = tonumber(payload.MaxWaves) or 3
		local players = if type(payload.Teammates) == "table" then #payload.Teammates else 1
		local phase = if payload.Phase == "WaveTransition"
			then "Next wave incoming…"
			else "Boss: " .. tostring(payload.BossName or "Boss")
		raidTitle.Text = ("%s   /   %s   •   %s"):format(
			if payload.IsDaily then "DAILY SOLO" else "RAID",
			tostring(payload.RaidName or "Raid"),
			string.upper(tostring(payload.Difficulty or "Normal"))
		)
		raidSub.Text = ("Wave %d/%d    •    %d players    •    %s"):format(wave, total, players, phase)
		waves.Size = UDim2.fromScale(math.clamp(wave / math.max(1, total), 0, 1), 1)
		raidDeadline = os.clock() + (tonumber(payload.TimeRemaining) or 0)
		updateClock()
		if payload.Phase == "Victory" or payload.Phase == "Defeat" then
			local isVictory = payload.Phase == "Victory"
			winTitle.Text = if isVictory then "RAID CLEARED" else "RAID FAILED"
			winTitle.TextColor3 = if isVictory then T.Gold else T.Red
			local canReplay = payload.CanReplay == true
			playAgainBtn.Visible = canReplay
			returnLobbyBtn.Size = if canReplay
				then UDim2.new(0.5, -M.ListGap * 0.5, 1, 0)
				else UDim2.fromScale(1, 1)
			local summary = if type(payload.RewardSummary) == "table"
				then payload.RewardSummary
				else {
					Victory = isVictory,
					RaidName = payload.RaidName,
					Difficulty = payload.Difficulty,
					IsDaily = payload.IsDaily,
				}
			rewards(loot, summary)
			show(victory, true)
			if not isVictory then
				UI.ShowToast("Raid failed! Click Play Again to retry or return to Lobby.", "Warning")
			end
		else
			show(victory, false)
		end
	end

	local unsubscribe = if controller and controller.OnStateChanged
		then controller.OnStateChanged(onTowerState)
		else nil
	if controller and controller.GetState then
		onTowerState(controller.GetState())
	end
	table.insert(links, Remotes.GetEvent(Remotes.EventNames.RaidStateSync).OnClientEvent:Connect(onRaidState))
	table.insert(
		links,
		Remotes.GetEvent(Remotes.EventNames.TraitGlobalAnnounce).OnClientEvent:Connect(onTraitGlobalAnnounce)
	)
	table.insert(
		links,
		UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if processed or not towerInCombat then
				return
			end
			if input.KeyCode == Enum.KeyCode.Z then
				towerAction(nil)
				return
			end
			for _, spec in drops do
				if input.KeyCode == spec.Key then
					towerAction(spec.Id)
					return
				end
			end
		end)
	)
	root.Destroying:Once(function()
		for _, link in links do
			link:Disconnect()
		end
		if unsubscribe then
			unsubscribe()
		end
		if heartbeat then
			heartbeat:Disconnect()
		end
		V.release(root)
		towerInCombat = false
		started = false
	end)
end

function BattleInteractiveHUD.Init(controllers: { [string]: any })
	tactical = controllers.TowerTacticalController
end

function BattleInteractiveHUD.Start()
	if started then
		return
	end
	started = true
	mount(UI.GetHUDLayer())
end

return BattleInteractiveHUD
