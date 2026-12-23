--!strict
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Remotes = require(Shared.Remotes)
local destinations = require(Shared.GameConfig).LobbyTravel
local UI = require(script.Parent.UIComponents)
local Theme = require(script.Parent.UITheme)
local V = require(script.Parent.StationUI)

local TeleportUI = {}
local M, T, A = Theme.Metrics, Theme.Palette.Text, Theme.Palette.Accents
local accent = A.Teal
local full = UDim2.fromScale(1, 1)
local center = Enum.TextXAlignment.Center
local groups: { [string]: string } = {
	Tower = "Battle",
	Trials = "Battle",
	Summon = "Units",
	Upgrade = "Units",
	Forge = "Gear",
	Plaza = "Lobby",
}
local bannerArt: { [string]: string } = {
	Summon = "Summon_BgGlobal",
	Tower = "Banner_AstralCitadel",
	Forge = "Banner_CopperFoundry",
	Trials = "Banner_CrimsonArena",
	Upgrade = "Summon_BgSelection",
	Plaza = "Banner_SkyPlaza",
}
local pins: { [string]: boolean } = {}
local player = Players.LocalPlayer
local busy = false
local ready = false

local function travel(id: string, point: Vector3, face: Vector3)
	if busy then
		return
	end
	busy = true
	UI.CloseModal("Teleport")
	UI.TriggerTeleportTransition(function()
		local ok, message = pcall(function()
			return Remotes.GetFunction(Remotes.FunctionNames.LobbyTravel):InvokeServer(id)
		end)
		busy = false
		if not ok or message ~= "" then
			UI.ShowToast(if ok and type(message) == "string" then message else "Travel unavailable.", "Warning")
			return
		end
		local camera = workspace.CurrentCamera
		if camera and camera.CameraType == Enum.CameraType.Custom then
			local zoom = (camera.Focus.Position - camera.CFrame.Position).Magnitude
			local focus = point + Vector3.yAxis * 5
			local view = CFrame.lookAt(focus, focus + face - Vector3.yAxis * 0.16)
			camera.Focus = CFrame.new(focus)
			camera.CFrame = view * CFrame.new(0, 0, zoom)
		end
	end)
end

local function mount(root: Frame, _context: any)
	local selected = "All"
	local filters = { "All", "Battle", "Units", "Gear", "Lobby", "Starred" }
	local tabs = V.frame(root, V.row(M.ButtonHeight))
	local tabGrid = Instance.new("UIGridLayout")
	tabGrid.CellPadding = UDim2.fromOffset(M.ListGap, M.ListGap)
	tabGrid.SortOrder = Enum.SortOrder.LayoutOrder
	tabGrid.Parent = tabs
	local buttons: { V.Button } = {}
	local area = V.scroll(root, full, accent)
	local cards = V.frame(area, V.row(0))
	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.CellPadding = UDim2.fromOffset(M.GridGap, M.GridGap)
	grid.Parent = cards
	local empty = V.copy(area, "Tap a star to keep a destination here for this session.", T.Muted)
	empty.TextXAlignment = center
	local tiles: { Frame } = {}
	local count = 0
	local function fit()
		local w, h = root.Size.X.Offset, root.Size.Y.Offset
		local cols = if w < 660 then 2 else 3
		local across = if w < 660 then 3 else #filters
		local bar = math.ceil(#filters / across) * (M.ButtonHeight + M.ListGap)
		tabs.Size = V.row(bar - M.ListGap)
		tabGrid.CellSize = V.part(across, M.ButtonHeight)
		area.Size = UDim2.new(1, 0, 1, -bar)
		local rows = math.ceil(#destinations / cols)
		local cell = math.max(M.RowHeight * 3, math.floor((h - bar - M.PanelPadding - (rows - 1) * M.GridGap) / rows))
		grid.CellSize = UDim2.new(1 / cols, -math.ceil(M.GridGap * (cols - 1) / cols), 0, cell)
		cards.Size = V.row(math.max(0, math.ceil(count / cols) * (cell + M.GridGap) - M.GridGap))
	end
	local function filter()
		for i, button in buttons do
			button.Set(true, if selected == filters[i] then accent else nil)
		end
		count = 0
		for i, stop in destinations do
			local tile = tiles[i]
			tile.Visible = selected == "All"
				or groups[stop.Id] == selected
				or (selected == "Starred" and pins[stop.Id] == true)
			if tile.Visible then
				count += 1
				tile.LayoutOrder = if pins[stop.Id] then i else #destinations + i
			end
		end
		empty.Visible = count == 0
		cards.Visible = count > 0
		fit()
	end
	for i, name in filters do
		buttons[i] = V.button(tabs, name, full, function()
			selected = name
			area.CanvasPosition = Vector2.zero
			filter()
		end)
	end
	local character = player.Character
	local position = if character then character:GetPivot().Position else nil
	local tints: { [string]: Theme.AccentSpec } = { Battle = A.Red, Units = A.Purple, Gear = A.Gold, Lobby = A.Teal }
	for i, stop in destinations do
		local group = groups[stop.Id] or "Lobby"
		local tint = tints[group]
		local tile = V.frame(cards, full)
		tiles[i] = tile
		local btn = V.banner(
			tile,
			full,
			tint,
			bannerArt[stop.Id] or "Banner_SkyPlaza",
			function()
				travel(stop.Id, stop.Point, stop.Face)
			end,
			true
		)
		btn.Name = stop.Id
		local copy = V.frame(btn, full)
		V.pad(copy, M.ContentInset, 0)
		local layout = V.layout(copy, false, M.StrokeStrong)
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
		V.icon(copy, stop.Icon, M.RowHeight)
		local title = V.label(copy, stop.Name, V.row(M.TabHeight), "H2", tint.Light, center)
		UI.ApplyTextStroke(title, Theme.Typography.Scale.H2.Stroke, Theme.StrokePresets.TextOutline.Color)
		V.label(copy, stop.Hint, V.row(M.PillHeight), "Caption", T.Primary, center)
		local d = if position then (position - stop.Point).Magnitude else nil
		local here = d and d < 7
		V.label(
			copy,
			if here then "HERE" elseif d then ("%d studs"):format(math.round(d)) else group,
			V.row(M.ModalPadding),
			"Caption",
			if here then T.Green else T.Cyan,
			center
		)
		local star: TextLabel
		local pin = V.hit(tile, UDim2.fromOffset(M.ButtonHeight, M.ButtonHeight), function()
			pins[stop.Id] = not pins[stop.Id]
			star.TextColor3 = if pins[stop.Id] then T.Gold else T.Faint
			filter()
		end)
		pin.Name = "Favorite"
		pin.ZIndex = btn.ZIndex + 1
		pin.AnchorPoint = Vector2.xAxis
		pin.Position = UDim2.new(1, -M.ListGap, 0, M.ListGap)
		V.skin(pin, Theme.Palette.Surfaces.Inset, nil, Theme.Radii.Chip)
		star = V.label(pin, "★", full, "H2", if pins[stop.Id] then T.Gold else T.Faint, center)
	end
	filter()
	local resize = root:GetPropertyChangedSignal("Size"):Connect(fit)
	return function()
		resize:Disconnect()
	end
end

function TeleportUI.Toggle(blocked: boolean)
	if busy then
		return
	end
	if blocked or player:GetAttribute("InFloor1Battle") == true then
		UI.ShowToast("Return to the lobby first.", "Warning")
		return
	end
	if not ready then
		V.modal("Teleport", "Areas", accent, mount)
		ready = true
	end
	UI.ToggleModal("Teleport")
end

return TeleportUI
