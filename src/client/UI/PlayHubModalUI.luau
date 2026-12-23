--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local player = game:GetService("Players").LocalPlayer
local Remotes = require(Shared.Remotes)
local Tower = require(Shared.TowerChapters)
local Raids = require(Shared.RaidCatalog)
local Stage = require(script.Parent.PlayStageUI)
local UI = require(script.Parent.UIComponents)
local Theme = require(script.Parent.UITheme)
local V = require(script.Parent.StationUI)
local Config = require(Shared.GameConfig)

local PlayHubModalUI = {}
local M, T, A = Theme.Metrics, Theme.Palette.Text, Theme.Palette.Accents
local accent = A.Cyan
local row, part = V.row, V.part
local full = UDim2.fromScale(1, 1)
local functions = Remotes.FunctionNames
local tabs = { "Tower", "Raids", "Daily", "Dispatch" }
local chapterKeys = { "Item_SaiyanCore", "Item_HakiCrystal", "Item_CursedFinger" }
local chapterColors = { A.Gold, A.Cyan, A.Purple }
local dispatchZoneArt = { "Banner_MineIronDepths", "Banner_MineMythrilGorge", "Banner_VoidAbyss" }
local shell: UI.ModalShellHandle?
local selected = Raids.NormalRaids[1]
local difficulty = "Normal"
local zoneIndex = 1
type Zone = { SlotLevel: number, Unlocked: boolean, AssignedUnitGUIDs: { string }, StoredOres: { [string]: number } }

local function now(): number
	return math.floor(workspace:GetServerTimeNow())
end

-- The mode browser floats over the live lobby. Details use the normal station shell.
local function registerMenu()
	local layer = UI.GetModalLayer()
	local layerScale = layer:FindFirstChildOfClass("UIScale")
	local host = V.frame(layer, full)
	host.Name = "PlayMenu"
	host.Visible = false
	host.AnchorPoint = Vector2.new(0.5, 0.5)
	host.Position = UDim2.fromScale(0.5, 0.5)
	local scale = Instance.new("UIScale")
	scale.Parent = host
	local cleanup: (() -> ())?
	local function close()
		host.Visible = false
		if cleanup then
			cleanup()
			cleanup = nil
		end
		V.clear(host)
	end
	local function open()
		close()
		UI.SetModalVisualBackdrop(0)
		host.Visible = true
		local column = V.stack(host, full)
		local search = V.search(column, "Search modes")
		local modes = V.scroll(column, UDim2.new(1, 0, 1, -M.ButtonHeight - M.ListGap), accent)
		local actions = V.stack(host, row(M.ButtonHeightLarge), true)
		actions.AnchorPoint = Vector2.new(1, 1)
		actions.Position = UDim2.fromScale(1, 1)
		V.button(actions, "Raid party", part(2), function()
			UI.OpenModal("PlayHub", { Tab = "Raids", Rooms = true })
		end, A.Green, true)
		V.button(actions, "Close", part(2), function()
			UI.CloseModal("PlayMenu")
		end)
		local function fit()
			local vp = layer.AbsoluteSize
			local factor = math.clamp(math.min(vp.X / 1120, vp.Y / 720), 0.8, 1.55)
			scale.Scale = factor / (if layerScale then layerScale.Scale else 1)
			local w = math.floor(vp.X / factor) - 2 * M.ModalPadding
			local h = math.floor(vp.Y / factor) - math.ceil(M.HeaderHeight / factor) - M.ModalPadding * 2
			local narrow = w < 720
			host.Size = UDim2.fromOffset(w, h)
			host.Position = UDim2.new(0.5, 0, 0.5, M.HeaderHeight / (2 * factor) * scale.Scale)
			column.Size = if narrow
				then UDim2.new(1, 0, 1, -M.ButtonHeightLarge - M.ListGap)
				else UDim2.fromOffset(math.clamp(math.floor(w * 0.4), 348, 520), h)
			actions.Size = UDim2.fromOffset(math.min(w, M.TabMinWidth * 3), M.ButtonHeightLarge)
		end
		fit()
		local resize = layer:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		local headers: { [string]: Frame } = {}
		local cards: { { group: string, keywords: string, button: TextButton } } = {}
		local function group(title: string, color: Theme.AccentSpec)
			local line = V.stack(modes, row(M.TabHeight), true)
			headers[title] = line
			local tag = V.label(
				line,
				title,
				UDim2.fromOffset(M.TabMinWidth + M.AvatarSize, M.PillHeight),
				"Caption",
				color.Ink,
				Enum.TextXAlignment.Center
			)
			V.skin(tag, T.Bright, color.Dark, Theme.Radii.Sharp)
			V.gradient(tag, Theme.AccentGradient(color))
			local rule = V.frame(line, UDim2.new(1, -M.TabMinWidth - M.AvatarSize - M.ListGap, 0, M.StrokeStrong))
			rule.BackgroundTransparency = 0.32
			rule.BackgroundColor3 = color.Base
		end
		local function mode(
			section: string,
			tab: string,
			title: string,
			tag: string,
			hint: string,
			key: string,
			tint: Theme.AccentSpec,
			art: string
		): TextLabel
			local btn = V.banner(
				modes,
				row(M.TabMinWidth),
				tint,
				art,
				function()
					UI.OpenModal("PlayHub", tab)
				end
			)
			btn.Name = tab
			local line = V.stack(btn, full, true)
			V.pad(line, M.CardPadding, 0)
			local info = V.stack(line, UDim2.new(1, -M.AvatarSize - M.ListGap, 0, M.SlotSize), false, 0)
			local meta = V.label(info, tag, row(M.ModalPadding), "Micro", tint.Light)
			local name = V.label(info, title, row(M.PillHeight), "H2")
			UI.ApplyTextStroke(name, Theme.Typography.Scale.H2.Stroke, Theme.StrokePresets.TextOutline.Color)
			V.label(info, hint, row(M.ModalPadding), "Caption", T.Secondary)
			V.icon(line, key, M.AvatarSize)
			table.insert(
				cards,
				{ group = section, keywords = string.lower(table.concat({ tab, title, tag, hint }, " ")), button = btn }
			)
			return meta
		end
		group("FEATURED", A.Gold)
		local daily = mode(
			"FEATURED",
			"Daily",
			"Daily Raid",
			"SOLO",
			"Rotating bosses and bonus rewards",
			"Achievements",
			A.Gold,
			"Banner_EclipseNexus"
		)
		mode(
			"FEATURED",
			"Raids",
			"Raids",
			"SOLO  /  CO-OP",
			"Fight bosses for rare materials",
			"Achieve_Raids",
			A.Red,
			"Banner_CrimsonArena"
		)
		group("PROGRESSION", accent)
		local tower = mode(
			"PROGRESSION",
			"Tower",
			"Tower",
			"STORY",
			"Chapters, checkpoints and milestone chests",
			"Profile_BestFloor",
			accent,
			"Banner_AstralCitadel"
		)
		mode(
			"PROGRESSION",
			"Dispatch",
			"Mine Dispatch",
			"IDLE",
			"Assign units and collect ore",
			"Store_MineOre",
			A.Teal,
			"Banner_MineIronDepths"
		)
		local empty = V.copy(modes, "No modes match your search.")
		empty.Visible = false
		search:GetPropertyChangedSignal("Text"):Connect(function()
			local query = string.lower(search.Text)
			empty.Visible = true
			for _, header in headers do
				header.Visible = false
			end
			for _, item in cards do
				item.button.Visible = string.find(item.keywords, query, 1, true) ~= nil
				if item.button.Visible then
					headers[item.group].Visible = true
					empty.Visible = false
				end
			end
			modes.CanvasPosition = Vector2.zero
		end)
		local unsubscribe = UI.OnProfileChanged(function(profile)
			if not tower.Parent then
				return
			end
			local total = Tower.STORY_MAX_FLOOR
			tower.Text = ("STORY   /   %d OF %d FLOORS"):format(math.clamp(profile.HighestTowerFloor, 0, total), total)
			local used = if profile.DailyTracking then profile.DailyTracking.DailyRaidRunsToday or 0 else 0
			daily.Text = ("SOLO   /   %d RUNS LEFT"):format(math.max(0, Raids.DAILY_MAX_RUNS_PER_DAY - used))
		end)
		cleanup = function()
			resize:Disconnect()
			unsubscribe()
		end
		V.reveal(column)
	end
	UI.RegisterModal("PlayMenu", {
		Open = open,
		Close = close,
		IsOpen = function()
			return host.Visible
		end,
		SkipGlobalBlur = true,
	})
end

local function mount(root: Frame, context: any)
	local args = if type(context) == "table" then context else { Tab = context }
	local target = args.Tab
	local active = if type(target) == "string" and table.find(tabs, target) then target else "Tower"
	local checkpoint: number? = args.Checkpoint
	local preview: number? = args.Floor
	local worker: string? = args.UnitGUID
	local preparing = args.Ready == true
	local browsing = args.Rooms == true
	local rooms: { any } = {}
	local seenRoom: string?
	local stageScroll, floorScroll = Vector2.zero, Vector2.zero
	local dailyUsed: number?
	local resetAt = 0
	local timer: TextLabel?
	local mineZones: { [number]: Zone }?
	local opened, busy = true, false
	local render: (boolean?, boolean?) -> ()
	local window = assert(shell, "PlayHub shell must be initialized before mounting")
	local left, right = V.split(root, root, full, 0.49, 0.43)
	local nav = V.stack(left, row(M.ButtonHeight), true)
	local tabButtons: { V.Button } = {}
	local content = V.stack(left, UDim2.new(1, 0, 1, -M.ButtonHeight - M.ButtonHeightLarge - M.ListGap * 2), true)
	local list = V.scroll(content, full, accent)
	local floors = V.scroll(content, UDim2.new(0.39, -M.ListGap, 1, 0), accent)
	local bottom = V.stack(left, row(M.ButtonHeightLarge), true)
	V.button(bottom, "‹ Back", UDim2.new(0.3, -M.ListGap, 1, 0), function()
		UI.OpenModal("PlayMenu")
	end)
	local hint = V.label(bottom, "", UDim2.fromScale(0.7, 1), "Caption", T.Secondary)
	local detail = V.scroll(right, UDim2.new(1, 0, 1, -M.ButtonHeightLarge - M.ListGap), accent)
	local actions = V.stack(right, row(M.ButtonHeightLarge), true)
	local pane, ready, controls, dispose = Stage.readyPanel()
	local page, footer = detail, actions

	local function feedback(message: string)
		if message ~= "" then
			UI.ShowToast(message)
		end
	end

	local function send(remote: string, payload: { [string]: any }, launch: boolean?)
		if busy or not opened then
			return
		end
		busy = true
		local ok, result = pcall(function()
			return Remotes.GetFunction(remote):InvokeServer(payload)
		end)
		if not opened then
			return
		end
		busy = false
		if not ok or type(result) ~= "table" then
			feedback("Connection failed. Try again.")
			return
		end
		feedback(result.Message or (if result.Success then "" else "Action unavailable"))
		if result.Success and launch then
			UI.CloseModal("PlayHub")
		end
	end

	local function prepare()
		preparing = true
		browsing = false
		render(true, true)
	end
	local function back()
		preparing, browsing = false, false
		render(true, true)
	end
	local function team()
		Stage.squad(page, function()
			UI.OpenModal("Inventory", {
				Tab = "Units",
				UnitPicker = {
					EditSquad = true,
					Title = "Edit active squad",
					Stage = { Tab = active, Ready = true, Checkpoint = checkpoint, Floor = preview },
				},
			})
		end)
	end

	local function story()
		local profile = UI.GetProfile()
		if not profile then
			V.copy(page, "Loading tower progress…")
			return
		end
		local highest = math.clamp(profile.HighestTowerFloor, 0, Tower.STORY_MAX_FLOOR)
		local cpMap = (profile.UnlockedCheckpoints or {}) :: { [any]: boolean }
		local function isCheckpointOpen(floorNum: number): boolean
			if floorNum == 1 then
				return true
			end
			if cpMap[floorNum] == true or cpMap[tostring(floorNum)] == true then
				return true
			end
			return highest >= (floorNum - 1)
		end
		local cp = checkpoint or 1
		if not checkpoint then
			for _, floor in Tower.CHECKPOINTS do
				if isCheckpointOpen(floor) then
					cp = floor
				end
			end
		end
		local chapter = Tower.GetChapterForFloor(cp)
		local tint = chapterColors[chapter.ChapterIndex]
		local locked = not isCheckpointOpen(cp)
		local focus = math.clamp(preview or cp, cp, chapter.EndFloor)
		local boss = Tower.GetBossSpecForFloor(focus)
		local beat = Tower.GetStoryBeatForFloor(focus)
		local gate = if focus <= chapter.MiniBoss.Floor then chapter.MiniBoss else chapter.ChapterBoss
		local name = chapter.Name:gsub("^Chapter %d+: ", "")
		if not preparing then
			hint.Text = ("Cleared %d/%d   •   Starts at floor %d"):format(highest, Tower.STORY_MAX_FLOOR, cp)
			for i, floor in Tower.CHECKPOINTS do
				local ch = Tower.GetChapterForFloor(floor)
				local closed = not isCheckpointOpen(floor)
				local cleared = math.clamp(highest - floor + 1, 0, Tower.FLOORS_PER_CHAPTER)
				local tag = ("CH. %02d   /   %s"):format(
					i,
					if closed then "LOCKED" else cleared .. "/" .. Tower.FLOORS_PER_CHAPTER .. " CLEARED"
				)
				Stage.map(
					list,
					ch.Name:gsub("^Chapter %d+: ", ""),
					tag,
					if closed then "Icon_LockClosed" else chapterKeys[i],
					if closed then A.Silver else chapterColors[i],
					cp == floor,
					function()
						checkpoint, preview = floor, floor
						floors.CanvasPosition = Vector2.zero
						render(true, true)
					end,
					cleared / Tower.FLOORS_PER_CHAPTER,
					Stage.arenaArt(ch.ArenaThemeId)
				)
			end
			for floor = cp, chapter.EndFloor do
				local enemy = Tower.GetBossSpecForFloor(floor)
				local node = V.option(floors, M.RowHeight, if floor == focus then tint else nil, function()
					preview = floor
					render(true, true)
				end)
				local info = V.stack(node, UDim2.new(1, -M.PillHeight - M.ListGap, 0, M.ButtonHeight), false, 0)
				V.label(info, "Floor " .. floor, row(M.ModalPadding), "Price")
				local tag = if highest >= floor
					then "CLEARED"
					elseif locked then "LOCKED"
					elseif floor == cp then "START"
					elseif enemy then "BOSS"
					else "PREVIEW"
				V.label(
					info,
					tag,
					row(M.ModalPadding),
					"Micro",
					if highest >= floor then T.Green elseif enemy then T.Gold else T.Muted
				)
				V.icon(
					node,
					if enemy then "Item_ChapterSupplyCrate" elseif locked then "Icon_LockClosed" else "Profile_BestFloor",
					M.PillHeight
				)
			end
		end
		local scene: Stage.Scene = {
			Title = if preparing then name elseif boss then boss.Name elseif beat then beat.Title else name,
			Mode = if preparing
				then "STORY   /   SOLO"
				else ("CH. %02d   /   FLOOR %02d"):format(chapter.ChapterIndex, focus),
			Detail = if preparing
				then ("Floors %d – %d   •   %s"):format(cp, chapter.EndFloor, chapter.ChapterBoss.Name)
				elseif boss or beat then name
				else chapter.Subtitle,
			Model = if preparing then chapter.ChapterBoss.EnemyModelId else gate.EnemyModelId,
			Icon = chapterKeys[chapter.ChapterIndex],
			Tint = tint,
			Art = Stage.arenaArt(chapter.ArenaThemeId),
		}
		Stage.hero(page, scene)
		local function milestone(floor: number)
			local reward = Tower.GetMilestoneForFloor(floor)
			if not reward then
				return
			end
			local claimed = profile.ClaimedTowerMilestones and profile.ClaimedTowerMilestones[floor]
			local title = ("F%d   /   %s   •   %s"):format(
				floor,
				reward.Title,
				if claimed then "CLAIMED" else "FIRST CLEAR"
			)
			Stage.chest(page, title, reward.TraitShards, reward.Gems, reward.TowerCoin, reward.Materials)
		end
		local selectedFloor = if (focus >= 1 and focus <= 3) then focus else cp
		local canLaunch = (not locked) or (selectedFloor >= 1 and selectedFloor <= 3)
		if preparing then
			milestone(gate.Floor)
			team()
			V.button(footer, "Start  /  Floor " .. selectedFloor, part(2), function()
				if selectedFloor >= 1 and selectedFloor <= 3 then
					local protoRemotes = game:GetService("ReplicatedStorage"):FindFirstChild("PrototypeCh1Remotes")
					local enterFloor = if protoRemotes then protoRemotes:FindFirstChild("EnterFloor") else nil
					if enterFloor and enterFloor:IsA("RemoteEvent") then
						UI.CloseModal("PlayHub")
						enterFloor:FireServer(selectedFloor)
						return
					end
				end
				send(functions.TowerAction, { Action = "EnterTower", Checkpoint = cp }, true)
			end, A.Green, true, canLaunch)
			V.button(footer, "Change map", part(2), back)
			return
		end
		V.stat(page, "Profile_BossesDefeated", "Floor " .. gate.Floor .. " boss", gate.Name, T.Gold)
		milestone(gate.Floor)
		if gate.Floor ~= chapter.ChapterBoss.Floor then
			milestone(chapter.ChapterBoss.Floor)
		end
		local skill = V.card(page, tint)
		V.stat(skill, "Skill", chapter.Mechanic.Name, chapter.Mechanic.CooldownSec .. "s cooldown", tint.Light)
		V.copy(skill, chapter.Mechanic.Description, T.Secondary, "Caption")
		V.copy(skill, chapter.Description, T.Muted, "Caption")
		if beat then
			V.copy(skill, beat.Speaker .. "  •  " .. beat.Line)
		end
		V.button(
			footer,
			if not canLaunch then "Locked  /  Clear floor " .. (cp - 1) else "Select stage  /  Floor " .. selectedFloor,
			full,
			prepare,
			A.Green,
			true,
			canLaunch
		)
	end

	local function membership(): (any?, any?)
		for _, room in rooms do
			for _, member in room.Members do
				if member.UserId == player.UserId then
					return room, member
				end
			end
		end
		return nil, nil
	end

	local function party(room: any, member: any)
		local host = room.HostUserId == player.UserId
		local count = #room.Members
		local allReady = true
		local panel = V.card(page, A.Teal, M.StrokeHeavy)
		V.label(panel, ("PARTY   /   %d OF %d"):format(count, room.MaxMembers), row(M.ModalPadding), "Caption", T.Cyan)
		for _, m in room.Members do
			local leader = m.UserId == room.HostUserId
			local isReady = leader or m.Ready
			if not isReady then
				allReady = false
			end
			if m.UserId == player.UserId then
				continue
			end
			V.stat(
				panel,
				if leader then "Store_SquadSlots" else "Units",
				m.DisplayName,
				UI.FormatCommas(math.round(m.Power))
					.. "  •  "
					.. (if leader then "Host" elseif m.Ready then "Ready" else "Waiting"),
				if isReady then T.Green else T.Muted
			)
		end
		if count < room.MaxMembers then
			if host then
				V.button(
					panel,
					("+  Invite server   (%d open)"):format(room.MaxMembers - count),
					row(M.ButtonHeight),
					function()
						send(functions.RaidAction, { Action = "InviteAll" })
					end,
					A.Teal
				)
			else
				V.copy(panel, "Waiting for the host to start.", T.Secondary, "Caption")
			end
		end
		if host then
			V.button(footer, if allReady then "Start raid" else "Waiting…", part(2), function()
				send(functions.RaidAction, { Action = "StartRoom" }, true)
			end, A.Green, true, allReady)
		else
			V.button(footer, if member.Ready then "Unready" else "Ready", part(2), function()
				send(functions.RaidAction, { Action = "ToggleReady" })
			end, A.Green, true)
		end
		V.button(footer, "Leave room", part(2), function()
			send(functions.RaidAction, { Action = "LeaveRoom" })
		end, A.Red)
	end
	local function luckyBonus(): number
		local profile = UI.GetProfile()
		return if profile
				and profile.OwnedGamepasses
				and profile.OwnedGamepasses.GP_LuckyMiner
			then Raids.LUCKY_HARVESTER_MULT
			else 1
	end
	local function raids()
		local room, member = membership()
		local raid = if room then Raids.GetNormalRaid(room.RaidId) or selected else selected
		local mode = if room then room.Difficulty else difficulty
		local cfg = Raids.GetDifficulty(mode)
		local mult = if cfg then cfg.RewardMult else 1
		local tint = if mode == "Normal" then A.Green elseif mode == "Hard" then A.Gold else A.Red
		local function create()
			send(functions.RaidAction, { Action = "CreateRoom", RaidId = selected.Id, Difficulty = difficulty })
		end
		if not preparing then
			if browsing then
				hint.Text = "Choose an open room to join."
				V.label(list, "SERVER ROOMS  /  " .. #rooms, row(M.PillHeight), "Price", T.Cyan)
				if #rooms == 0 then
					local empty = V.card(list, A.Teal)
					V.heading(empty, "Store_SquadSlots", "No open rooms", "CO-OP")
					V.copy(empty, "Create a party for the selected raid to invite players on this server.")
				end
				for _, group in rooms do
					local def = Raids.GetNormalRaid(group.RaidId)
					local count = #group.Members
					local filled = count >= group.MaxMembers
					Stage.map(
						list,
						group.RaidName,
						("%s   •   %d/%d   /   %s"):format(
							group.Difficulty,
							count,
							group.MaxMembers,
							if filled then "FULL" else "JOIN"
						),
						if def then def.IconKey else "Store_SquadSlots",
						if filled then A.Silver else A.Teal,
						false,
						function()
							if not filled then
								send(functions.RaidAction, { Action = "JoinRoom", RoomId = group.RoomId })
							end
						end,
						nil,
						Stage.arenaArt(if def then def.ArenaThemeId else nil)
					)
				end
			else
				hint.Text = "Pick a raid and difficulty."
				for _, entry in Raids.NormalRaids do
					local tag = ("RAID %02d   /   %s   •   %s PWR"):format(
						entry.Index,
						string.upper(entry.Category),
						UI.FormatCommas(entry.RecommendedPower)
					)
					Stage.map(
						list,
						entry.Name,
						tag,
						entry.IconKey,
						if selected == entry then A.Red else A.Purple,
						selected == entry,
						function()
							selected = entry
							render(true, true)
						end,
						nil,
						Stage.arenaArt(entry.ArenaThemeId)
					)
				end
			end
		end
		Stage.hero(page, {
			Title = raid.Name,
			Mode = (if room then "PARTY" else "RAID")
				.. "   /   "
				.. string.upper(mode)
				.. "   •   "
				.. UI.FormatCommas(raid.RecommendedPower)
				.. " PWR",
			Detail = raid.BossName,
			Icon = raid.IconKey,
			Model = raid.BossModelId,
			Tint = A.Red,
			Art = Stage.arenaArt(raid.ArenaThemeId),
		})
		if not preparing then
			local choices = V.stack(page, row(M.ButtonHeight), true)
			for _, level in Raids.NormalDifficulties do
				V.button(choices, level, part(#Raids.NormalDifficulties), function()
					difficulty = level
					render(true, true)
				end, if level == mode then tint else nil)
			end
		end
		local strip = Stage.loot(
			page,
			("REWARDS   /   %g×   •   %s"):format(
				mult,
				if luckyBonus() > 1 then "LUCKY MINER ACTIVE" else "BASE LOOT"
			),
			A.Gold
		)
		Stage.tile(strip, "Summon_GemCrystal", "Gems", "×" .. math.round(raid.BaseGems * mult), A.Cyan)
		Stage.tile(
			strip,
			"Profile_TowerCoin",
			"Tower Coins",
			UI.FormatCommas(math.round(raid.BaseTowerCoin * mult)),
			A.Gold
		)
		local chance = if mode == "Nightmare" then 1.25 elseif mode == "Hard" then 1.1 else 1
		for _, drop in raid.Drops do
			local lo = math.max(1, math.round(drop.MinCount * mult * luckyBonus()))
			local hi = math.max(1, math.round(drop.MaxCount * mult * luckyBonus()))
			local count = if lo == hi then tostring(lo) else lo .. "–" .. hi
			Stage.item(
				strip,
				drop.ItemId,
				("×%s  %g%%"):format(count, math.min(100, drop.Chance * chance * 100)),
				drop.Label
			)
		end
		if preparing then
			team()
			if room and member then
				party(room, member)
			else
				V.button(footer, "Start solo", part(3), function()
					send(functions.RaidAction, { Action = "StartSolo", RaidId = raid.Id, Difficulty = mode }, true)
				end, A.Green, true)
				V.button(footer, "Create party", part(3), create)
				V.button(footer, "Change map", part(3), back)
			end
			return
		end
		if cfg then
			V.stat(
				page,
				"Profile_BossesDefeated",
				"Enemy HP  /  Damage",
				("%g×   /   %g×"):format(cfg.EnemyHPMult, cfg.EnemyDmgMult),
				tint.Light
			)
		end
		V.copy(page, raid.Description, T.Secondary, "Caption")
		V.button(footer, if browsing then "Maps" else "Rooms  /  " .. #rooms, part(2), function()
			browsing = not browsing
			render()
		end)
		V.button(
			footer,
			if browsing then "Create party" else "Select stage",
			part(2),
			if browsing then create else prepare,
			A.Green,
			true
		)
	end

	local function tickTimer()
		if not timer then
			return
		end
		local seconds = math.max(0, resetAt - now())
		timer.Text = ("%02d:%02d:%02d"):format(math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60)
	end
	local function daily()
		local rotation = Raids.GetCurrentDailyRotation(now())
		local preset = rotation.Preset
		resetAt = rotation.NextResetUnix
		local limit = Raids.DAILY_MAX_RUNS_PER_DAY
		local remaining = if dailyUsed then math.max(0, limit - dailyUsed) else nil
		local runs = (if remaining then tostring(remaining) else "…") .. " / " .. limit
		Stage.hero(page, {
			Title = preset.Name,
			Mode = "DAILY   /   SOLO   •   " .. string.upper(preset.Difficulty),
			Detail = preset.BossName,
			Icon = "Achieve_Trial",
			Model = preset.BossModelId,
			Tint = A.Gold,
			Art = Stage.arenaArt(preset.ArenaThemeId),
		})
		local clock = V.card(if preparing then page else list, A.Teal, M.StrokeHeavy)
		if preparing then
			timer = V.stat(clock, "Achieve_Trial", "Next rotation", "", T.Gold)
		else
			hint.Text = "Solo only   •   Fixed difficulty"
			V.label(
				clock,
				("NEW RAID IN   /   %gH CYCLE"):format(Raids.DAILY_ROTATION_SECONDS / 3600),
				row(M.PillHeight),
				"Caption",
				T.Cyan
			)
			timer = V.label(clock, "", row(M.HeaderHeight), "Display")
			V.stat(clock, "Achieve_Trial", "Runs left", runs, T.Gold)
			local segments = V.stack(clock, row(M.ProgressThin), true)
			for i = 1, limit do
				local fill = V.bar(segments, part(limit), Theme.Gradients.ProgressGold)
				fill.Size = UDim2.fromScale(if remaining and i <= remaining then 1 else 0, 1)
			end
			local buff = V.card(list, A.Gold)
			V.heading(buff, "Skill", preset.ModifierTitle, "DAILY MODIFIER", T.Gold)
			V.copy(buff, preset.ModifierDesc)
			V.stat(
				page,
				"Profile_BossesDefeated",
				"Enemy HP  /  Damage",
				("%g×   /   %g×"):format(preset.EnemyHPMult, preset.EnemyDmgMult),
				T.Gold
			)
		end
		tickTimer()
		local bonus = {}
		for id, value in preset.BonusMaterials do
			bonus[id] = math.max(1, math.round(value * luckyBonus()))
		end
		Stage.chest(
			page,
			"CLEAR REWARDS   /   " .. runs .. " RUNS LEFT",
			preset.RewardTraitShards,
			preset.RewardGems,
			preset.RewardTowerCoin,
			bonus
		)
		local available = remaining ~= nil and remaining > 0
		if preparing then
			team()
			V.button(footer, "Start daily", part(2), function()
				if now() >= rotation.NextResetUnix then
					back()
					return
				end
				send(functions.RaidAction, { Action = "StartDaily" }, true)
			end, A.Green, true, available)
			V.button(footer, "Back", part(2), back)
		else
			V.button(
				footer,
				if remaining == 0 then "No runs left" else "Select stage",
				full,
				prepare,
				A.Green,
				true,
				available
			)
		end
	end

	local function dispatch()
		local profile = UI.GetProfile()
		if not profile then
			V.copy(list, "Loading dispatch…")
			return
		end
		local zones = mineZones or profile.MineZones
		hint.Text = "Assign spare units to gather ore."
		for i, spec in Config.Mining.Zones do
			local z = zones[i]
			local unlocked = z and z.Unlocked
			local tag = if unlocked
				then ("%d / %d DISPATCHED"):format(#z.AssignedUnitGUIDs, Config.Mining.GetZoneSlotCap(z.SlotLevel))
				else "LOCKED   /   " .. UI.FormatCommas(spec.UnlockTowerCoin) .. " COINS"
			Stage.map(
				list,
				spec.Name,
				tag,
				if unlocked then "Item_" .. spec.Ores[1].OreId else "Icon_LockClosed",
				if unlocked then A.Teal else A.Silver,
				zoneIndex == i,
				function()
					zoneIndex, worker = i, nil
					render(true, true)
				end,
				nil,
				dispatchZoneArt[i]
			)
		end
		local function mine(action: string, guid: string?)
			send(functions.MineAction, { Action = action, ZoneIndex = zoneIndex, UnitGUID = guid })
		end
		local zone = zones[zoneIndex]
		local spec = Config.Mining.Zones[zoneIndex]
		local unlocked = zone and zone.Unlocked
		Stage.hero(page, {
			Title = spec.Name,
			Mode = "DISPATCH   /   ZONE " .. zoneIndex,
			Detail = if unlocked then "Passive ore production" else "Unlock at floor " .. spec.UnlockFloor,
			Icon = "Store_MineOre",
			Tint = A.Teal,
			Art = dispatchZoneArt[zoneIndex],
		})
		local strip = Stage.loot(page, if unlocked then "ORE STORAGE" else "ZONE RESOURCES", A.Teal)
		for _, entry in spec.Ores do
			local amount = if zone then zone.StoredOres[entry.OreId] or 0 else 0
			Stage.item(
				strip,
				entry.OreId,
				if unlocked then "×" .. math.floor(amount) else string.format("%g/min", entry.BasePerMinPerUnit)
			)
		end
		if not zone or not zone.Unlocked then
			V.stat(page, "Profile_TowerCoin", "Unlock cost", UI.FormatCommas(spec.UnlockTowerCoin), T.Gold)
			V.button(footer, "Unlock zone", full, function()
				mine("UnlockZone")
			end, A.Gold, true)
			return
		end
		if worker and table.find(zone.AssignedUnitGUIDs, worker) then
			worker = nil
		end
		local count = #zone.AssignedUnitGUIDs
		local cap = Config.Mining.GetZoneSlotCap(zone.SlotLevel)
		V.label(
			page,
			("WORKERS   /   %d OF %d   •   SELECT TO REMOVE"):format(count, cap),
			row(M.ModalPadding),
			"Caption",
			T.Cyan
		)
		local slots = V.stack(page, row(M.TabMinWidth), true)
		local function isSpare(guid: string): boolean
			if table.find(profile.ActiveSquad, guid) then
				return false
			end
			for _, other in zones do
				if table.find(other.AssignedUnitGUIDs, guid) then
					return false
				end
			end
			return true
		end
		local function choose()
			local spare = false
			for guid in profile.Units do
				if isSpare(guid) then
					spare = true
					break
				end
			end
			if not spare then
				feedback("No spare units. Unequip a unit or recall a miner first.")
				return
			end
			UI.OpenModal("Inventory", {
				Tab = "Units",
				UnitPicker = { Title = "Choose a spare unit", Stage = { Tab = "Dispatch" } },
			})
		end
		for index = 1, cap do
			local guid = zone.AssignedUnitGUIDs[index]
			local btn = V.hit(slots, part(cap), function()
				if guid then
					mine("RemoveMinerUnit", guid)
				else
					choose()
				end
			end)
			Stage.unit(btn, guid, full)
		end
		local candidate = worker and profile.Units[worker]
		if worker and candidate and isSpare(worker) and count < cap then
			local def = Config.Units[candidate.UnitId]
			local name = if def then def.Name else candidate.UnitId
			V.button(footer, "Assign " .. name, part(2), function()
				mine("AssignMinerUnit", worker)
			end, A.Teal)
		elseif count < cap then
			V.button(footer, "Choose unit", part(2), choose, A.Teal)
		end
		V.button(footer, "Collect ores", if count < cap then part(2) else full, function()
			mine("CollectMineOres")
		end, A.Green, true)
	end
	render = function(preserve, resetDetail)
		if not opened then
			return
		end
		timer = nil
		if active == "Raids" then
			local room = membership()
			if room then
				seenRoom = room.RoomId
				preparing = true
			elseif seenRoom then
				seenRoom = nil
				preparing = false
				browsing = false
			end
		end
		local wasPreparing = pane.Visible
		local changed = wasPreparing ~= preparing
		if changed then
			window.RootWrapper.Visible = not preparing
			pane.Visible = preparing
			if preparing then
				UI.SetModalVisualBackdrop(0)
			else
				UI.SetModalVisualBackdrop(24, 0.64)
			end
		end
		page = if preparing then ready else detail
		footer = if preparing then controls else actions
		if not preserve then
			stageScroll, floorScroll = Vector2.zero, Vector2.zero
		elseif not wasPreparing then
			stageScroll, floorScroll = list.CanvasPosition, floors.CanvasPosition
		end
		local detailScroll = if preserve and not resetDetail and not changed then page.CanvasPosition else Vector2.zero
		V.clear(list)
		V.clear(floors)
		V.clear(detail)
		V.clear(actions)
		V.clear(ready)
		V.clear(controls)
		window.SetTitle(
			if active == "Tower"
				then "STORY TOWER"
				elseif active == "Raids" then "RAIDS"
				elseif active == "Daily" then "DAILY RAID"
				else "MINE DISPATCH"
		)
		floors.Visible = active == "Tower"
		list.Size = if floors.Visible then UDim2.fromScale(0.61, 1) else full
		for i, btn in tabButtons do
			btn.Set(true, if active == tabs[i] then accent else nil)
		end
		if active == "Tower" then
			story()
		elseif active == "Raids" then
			raids()
		elseif active == "Daily" then
			daily()
		else
			dispatch()
		end
		list.CanvasPosition = stageScroll
		page.CanvasPosition = detailScroll
		floors.CanvasPosition = floorScroll
		if not preserve or resetDetail or changed then
			V.reveal(if preparing then ready else right)
		end
	end
	for i, tab in tabs do
		tabButtons[i] = V.button(nav, tab, part(#tabs), function()
			if busy then
				return
			end
			if active == tab and not browsing then
				return
			end
			active, browsing = tab, false
			render()
		end)
	end
	local receivedRooms = false
	local lobbyConnection = Remotes.GetEvent(Remotes.EventNames.RaidLobbySync).OnClientEvent:Connect(function(state)
		if not opened or not state.Rooms then
			return
		end
		receivedRooms = true
		rooms = state.Rooms
		if active == "Raids" then
			render(true)
		end
	end)
	local mineConnection = Remotes.GetEvent(Remotes.EventNames.MineStateSync).OnClientEvent:Connect(function(state)
		if not opened then
			return
		end
		local snapshot: { [number]: Zone } = {}
		for index, zone in state.Zones do
			local workers: { string } = {}
			for _, worker in zone.Workers do
				table.insert(workers, worker.GUID)
			end
			snapshot[index] = {
				SlotLevel = zone.SlotLevel,
				Unlocked = zone.Unlocked,
				AssignedUnitGUIDs = workers,
				StoredOres = zone.StoredOres,
			}
		end
		mineZones = snapshot
		if active == "Dispatch" then
			render(true)
		end
	end)
	local unsubscribe = UI.OnProfileChanged(function(profile)
		if not opened then
			return
		end
		local used = if profile.DailyTracking then profile.DailyTracking.DailyRaidRunsToday or 0 else 0
		local changed = used ~= dailyUsed
		dailyUsed = used
		if preparing or active == "Tower" or active == "Dispatch" or (active == "Daily" and changed) then
			render(true)
		end
	end)
	if not UI.GetProfile() or active == "Raids" then
		render()
	end
	local rotationTask = task.spawn(function()
		while opened do
			if timer then
				if now() >= resetAt then
					preparing = false
					render()
				else
					tickTimer()
				end
			end
			task.wait(1)
		end
	end)
	task.spawn(function()
		local ok, state = pcall(function()
			return Remotes.GetFunction(functions.RaidAction):InvokeServer({ Action = "GetState" })
		end)
		if not opened then
			return
		end
		if ok and state and state.Success then
			if not receivedRooms then
				rooms = state.Rooms
			end
			dailyUsed = state.DailyUsed
		else
			local profile = UI.GetProfile()
			if profile and profile.DailyTracking then
				dailyUsed = profile.DailyTracking.DailyRaidRunsToday or 0
			end
			feedback("Raid lobby unavailable. Reopen to retry.")
		end
		if active == "Raids" or active == "Daily" then
			render(true)
		end
	end)
	return function()
		opened = false
		dispose()
		task.cancel(rotationTask)
		lobbyConnection:Disconnect()
		mineConnection:Disconnect()
		unsubscribe()
	end
end

function PlayHubModalUI.Init(_controllers: any)
	if not shell then
		shell = V.modal("PlayHub", "Play Hub", accent, mount)
		registerMenu()
	end
end

function PlayHubModalUI.Start()
	PlayHubModalUI.Init(nil)
end

function PlayHubModalUI.Open(tabName: string?)
	PlayHubModalUI.Start()
	UI.OpenModal(if tabName then "PlayHub" else "PlayMenu", tabName)
end

return PlayHubModalUI
