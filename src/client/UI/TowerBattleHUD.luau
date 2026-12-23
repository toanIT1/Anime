--!strict
--[[
	TowerBattleHUD
	In-Tower-only HUD (top dock, floor banner, action pills, squad panel, bag CTA,
	AUTO + START) plus the "Túi đồ nhân vật" character-bag modal.

	Contract:
		TowerBattleHUD.Init(controllers)
		TowerBattleHUD.Start()
		TowerBattleHUD.ToggleBag()

	Design space is a fixed 1920x1080 virtual canvas that is uniformly fitted to the
	viewport (and divided by the layer's existing responsive UIScale so it does not
	double-scale). Everything is parented under UIComponents.GetHUDLayer() /
	GetPopupLayer(); no new ScreenGui is ever created.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local TowerBattleHUD = {}

local controllersRef: { [string]: any } = {}

local UIComponents: any
local AnimeTheme: any
local UITheme: any
local AnimeIcons: any
local GlassPrimitives: any
local PortraitAndIconRenderer: any
local GameConfig: any
local TowerConfig: any
local StatCalculator: any
local Remotes: any

-- ============================================================================
-- DESIGN TOKENS
-- ============================================================================
local BG_DARK = Color3.fromHex("#0B0D14")
local GLASS_TOP = Color3.fromHex("#141A26")
local GLASS_BOTTOM = Color3.fromHex("#060608")
local STROKE = Color3.fromHex("#3A4152")
local GOLD = Color3.fromHex("#FAC14D")
local CYAN = Color3.fromHex("#5CE1FF")
local GREEN = Color3.fromHex("#4ADE80")
local RED = Color3.fromHex("#F87171")
local VIOLET = Color3.fromHex("#A855F7")

local CANVAS_W = 1920
local CANVAS_H = 1080
local CARD_W = 198
local CARD_H = 246

local PHASE_LABELS: { [string]: string } = {
	Placement = "CHUẨN BỊ",
	Combat = "CHIẾN ĐẤU",
	Battle = "CHIẾN ĐẤU",
	BuffPick = "CHỌN BUFF",
	EventChoice = "SỰ KIỆN",
	RewardChest = "KHO BÁU",
	Lobby = "PHÒNG CHỜ",
	Victory = "CHIẾN THẮNG",
	Defeat = "THẤT BẠI",
	Ended = "KẾT THÚC",
}

local RARITY_TAG: { [string]: string } = {
	Common = "C",
	Uncommon = "UC",
	Rare = "R",
	Epic = "SR",
	Legendary = "SSR",
	Mythical = "UR",
	Secret = "SECRET",
	Craft = "UR",
}

local RARITY_RANK: { [string]: number } = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythical = 6,
	Secret = 7,
	Craft = 7,
}

local SORT_ORDER: { string } = { "Potential", "Power", "Level", "Name" }
local SORT_LABELS: { [string]: string } = {
	Potential = "Độ hiểm",
	Power = "Sức mạnh",
	Level = "Cấp độ",
	Name = "Tên A-Z",
}

-- ============================================================================
-- MODULE STATE
-- ============================================================================
local hudLayer: Frame? = nil
local popupLayer: Frame? = nil
local hudRoot: Frame? = nil
local hudCanvas: Frame? = nil
local hudScale: UIScale? = nil
local hudVisible = false

local modalRoot: Frame? = nil
local modalCanvas: Frame? = nil
local modalScale: UIScale? = nil

local refs: { [string]: any } = {}

local bagOpen = false
local bagFilter = "All"
local bagSort = "Potential"
local bagPage = 1
local bagRenderedKey = ""
local bagFilterPills: { [string]: any } = {}
local bagSortMenu: Frame? = nil
local bagHelpCard: Frame? = nil

local currentState: any = nil
local syncClock = os.clock()
local syncTimeLeft = 0

local squadKey = ""
local suppressionConns: { RBXScriptConnection } = {}
local canvasConns: { RBXScriptConnection } = {}
local viewportConn: RBXScriptConnection? = nil

local lastBreakpoint = ""
local lastFit = 1

local bagBreathTween: Tween? = nil

-- Forward declarations
local openBag: () -> ()
local closeBag: (boolean?) -> ()
local toggleBag: () -> ()
local refreshBag: (boolean?) -> ()
local refreshSquad: () -> ()
local refreshHud: () -> ()
local rebuildHud: () -> ()
local rebuildModal: () -> ()
local showHelpCard: () -> ()
local hideHelpCard: () -> ()
local setBagBreathing: (boolean) -> ()

local function layerScaleOf(layer: Frame?): number
	if not layer then
		return 1
	end
	local s = layer:FindFirstChildOfClass("UIScale")
	return if s then s.Scale else 1
end

-- ============================================================================
-- SMALL HELPERS
-- ============================================================================
local function strokeText(obj: TextLabel | TextButton)
	AnimeTheme.ApplyTextStroke(obj, 2.0, Color3.new(0, 0, 0))
end

local function makeLabel(
	parent: Instance,
	name: string,
	size: UDim2,
	pos: UDim2,
	text: string,
	textSize: number,
	color: Color3,
	font: Enum.Font,
	xAlign: Enum.TextXAlignment?,
	zIndex: number?,
	anchor: Vector2?
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Name = name
	lbl.Size = size
	lbl.Position = pos
	if anchor then
		lbl.AnchorPoint = anchor
	end
	lbl.BackgroundTransparency = 1
	lbl.BorderSizePixel = 0
	lbl.Font = font
	lbl.TextSize = textSize
	lbl.TextColor3 = color
	lbl.TextXAlignment = xAlign or Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.Text = text
	lbl.ZIndex = zIndex or 61
	lbl.Parent = parent
	strokeText(lbl)
	return lbl
end

local function makePill(
	parent: Instance,
	name: string,
	size: UDim2,
	pos: UDim2,
	bg: Color3,
	bgTransparency: number,
	strokeColor: Color3,
	text: string,
	textSize: number,
	textColor: Color3,
	font: Enum.Font,
	zIndex: number?,
	anchor: Vector2?
): (Frame, TextLabel)
	local z = zIndex or 62
	local pill = Instance.new("Frame")
	pill.Name = name
	pill.Size = size
	pill.Position = pos
	if anchor then
		pill.AnchorPoint = anchor
	end
	pill.BackgroundColor3 = bg
	pill.BackgroundTransparency = bgTransparency
	pill.BorderSizePixel = 0
	pill.ZIndex = z
	pill.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = pill
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 1.2
	stroke.Color = strokeColor
	stroke.Transparency = 0.15
	stroke.Parent = pill
	local lbl = makeLabel(pill, "PillText", UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0), text, textSize, textColor, font, Enum.TextXAlignment.Center, z + 1)
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	return pill, lbl
end

local function formatClock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%02d:%02d", math.floor(s / 60), s % 60)
end

local function phaseLabelFor(phase: string?): string
	return PHASE_LABELS[tostring(phase or "")] or string.upper(tostring(phase or "—"))
end

local function deployedCount(state: any): number
	if not state or type(state.Placements) ~= "table" then
		return 0
	end
	local n = 0
	for _ in pairs(state.Placements) do
		n += 1
	end
	return n
end

local function maxDeploy(state: any): number
	if state and type(state.MaxPlaceable) == "number" and state.MaxPlaceable > 0 then
		return state.MaxPlaceable
	end
	if GameConfig then
		if type(GameConfig.MaxTowerSquadSlots) == "number" and GameConfig.MaxTowerSquadSlots > 0 then
			return GameConfig.MaxTowerSquadSlots
		end
		if GameConfig.ServerLimits and type(GameConfig.ServerLimits.DefaultSquadSlots) == "number" then
			return GameConfig.ServerLimits.DefaultSquadSlots
		end
	end
	return 4
end

local function viewportX(): number
	local cam = Workspace.CurrentCamera
	if cam then
		return cam.ViewportSize.X
	end
	return 1920
end

-- Y of the top dock row. Must clear the CoreGui topbar plus the game's
-- currency bar, which sit in the top strip at every resolution.
local function dockYFor(bp: string): number
	if bp == "Desktop" then
		return 96
	end
	return 130
end

local function breakpointName(): string
	local x = viewportX()
	if x >= 1280 then
		return "Desktop"
	elseif x >= 900 then
		return "Tablet"
	end
	return "Phone"
end

-- ============================================================================
-- CANVAS (1920x1080 virtual design space)
-- ============================================================================
local function createCanvas(layer: Frame, name: string): (Frame, Frame, UIScale)
	local root = Instance.new("Frame")
	root.Name = name
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Visible = false
	root.ZIndex = 50
	root.Parent = layer

	local canvas = Instance.new("Frame")
	canvas.Name = name .. "Canvas"
	canvas.Size = UDim2.fromOffset(CANVAS_W, CANVAS_H)
	-- The shared HUD layer is sized 1/scale and centred, so its rendered box is
	-- exactly the viewport. Centring with scale offsets keeps the design canvas
	-- aligned no matter what the layer's own UIScale or ScreenGui inset is.
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.Position = UDim2.fromScale(0.5, 0.5)
	canvas.BackgroundTransparency = 1
	canvas.Parent = root

	local canvasScale = Instance.new("UIScale")
	canvasScale.Name = "TowerCanvasScale"
	canvasScale.Scale = 1
	canvasScale.Parent = canvas

	local function refresh()
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local vp = cam.ViewportSize
		if vp.X <= 0 or vp.Y <= 0 then
			return
		end
		-- Never floor the fit higher than the real aspect fit, or the canvas
		-- overflows the viewport and the bottom bar (START/AUTO) drifts off-screen.
		local fit = math.clamp(math.min(vp.X / CANVAS_W, vp.Y / CANVAS_H), 0.22, 1.0)
		lastFit = fit
		local ls = math.max(layerScaleOf(layer), 0.01)
		canvasScale.Scale = fit / ls
	end

	refresh()

	-- The shared HUD layer's UIScale settles a frame or two after boot and the
	-- camera can be swapped on spawn, so re-fit briefly instead of trusting a
	-- single early read.
	task.spawn(function()
		for _ = 1, 12 do
			task.wait(0.1)
			if not root.Parent then
				return
			end
			refresh()
		end
	end)

	if viewportConn then
		viewportConn:Disconnect()
		viewportConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then
		viewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
	end

	local layerScaleObj = layer:FindFirstChildOfClass("UIScale")
	if layerScaleObj then
		table.insert(canvasConns, layerScaleObj:GetPropertyChangedSignal("Scale"):Connect(refresh))
	end
	table.insert(canvasConns, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		if viewportConn then
			viewportConn:Disconnect()
		end
		local newCam = Workspace.CurrentCamera
		if newCam then
			viewportConn = newCam:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
			refresh()
		end
	end))

	return root, canvas, canvasScale
end

-- ============================================================================
-- HUD BUILD
-- ============================================================================
local function buildTopDock(canvas: Frame, bp: string)
	local icons = {
		{
			Key = "TowerDockBag",
			Art = "Nav_Inventory",
			Neon = GOLD,
			Tint = Color3.fromHex("#1D1408"),
			Hotkey = "B",
			Action = function()
				toggleBag()
			end,
		},
		{
			Key = "TowerDockSquad",
			Art = "Units",
			Neon = CYAN,
			Tint = Color3.fromHex("#08192C"),
			Hotkey = "T",
			Action = function()
				local panel = refs.squadPanel
				if not panel then
					return
				end
				local stroke = panel:FindFirstChild("GlassStroke", true)
				if stroke and stroke:IsA("UIStroke") then
					local base = stroke.Color
					local baseTr = stroke.Transparency
					TweenService:Create(stroke, TweenInfo.new(0.16, Enum.EasingStyle.Quad), {
						Color = GOLD,
						Transparency = 0,
					}):Play()
					task.delay(0.35, function()
						if stroke.Parent then
							TweenService:Create(stroke, TweenInfo.new(0.2, Enum.EasingStyle.Quad), {
								Color = base,
								Transparency = baseTr,
							}):Play()
						end
					end)
				end
			end,
		},
		{
			Key = "TowerDockGuide",
			Art = "Index",
			Neon = VIOLET,
			Tint = Color3.fromHex("#150C24"),
			Hotkey = "H",
			Action = function()
				showHelpCard()
			end,
		},
	}

	local px = if bp == "Phone" then 64 else 56
	local dockY = dockYFor(bp)

	for i, cfg in ipairs(icons) do
		local x = 16 + (i - 1) * (px + 10)
		local handle = AnimeTheme.CreateHudSquareButton({
			Parent = canvas,
			Name = cfg.Key,
			Position = UDim2.fromOffset(x, dockY),
			SizePx = px,
			LabelText = "",
			ArtKey = cfg.Art,
			NeonColor = cfg.Neon,
			TintBg = cfg.Tint,
			ZIndex = 60,
			OnClick = cfg.Action,
		})
		refs[cfg.Key] = handle

		local badge = makeLabel(
			canvas,
			cfg.Key .. "Hotkey",
			UDim2.fromOffset(16, 16),
			UDim2.fromOffset(x + px - 18, dockY + 2),
			cfg.Hotkey,
			10,
			Color3.fromHex("#CBD5E1"),
			UITheme.Fonts.Secondary,
			Enum.TextXAlignment.Center,
			72
		)
		badge.BackgroundColor3 = BG_DARK
		badge.BackgroundTransparency = 0.3
		local bCorner = Instance.new("UICorner")
		bCorner.CornerRadius = UDim.new(0, 4)
		bCorner.Parent = badge
		refs[cfg.Key .. "Hotkey"] = badge
	end

	-- Live deployed counter on the dock bag
	local counter = makeLabel(
		canvas,
		"TowerDockBagCount",
		UDim2.fromOffset(38, 20),
		UDim2.fromOffset(16 + px - 34, dockY + px - 14),
		"0/5",
		11,
		GOLD,
		UITheme.Fonts.Primary,
		Enum.TextXAlignment.Center,
		72
	)
	counter.BackgroundColor3 = BG_DARK
	counter.BackgroundTransparency = 0.25
	local cCorner = Instance.new("UICorner")
	cCorner.CornerRadius = UDim.new(0, 6)
	cCorner.Parent = counter
	local cStroke = Instance.new("UIStroke")
	cStroke.Thickness = 1
	cStroke.Color = GOLD
	cStroke.Transparency = 0.25
	cStroke.Parent = counter
	refs.dockBagCount = counter
end

local function buildFloorBanner(canvas: Frame, bp: string)
	local banner = GlassPrimitives.CreateGlassPanel(canvas, {
		Name = "TowerFloorBanner",
		Size = UDim2.fromOffset(380, 118),
		Position = UDim2.fromOffset(960, dockYFor(bp) - 2),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundGradient = ColorSequence.new(GLASS_TOP, GLASS_BOTTOM),
		BackgroundTransparency = 0.14,
		CornerRadius = UDim.new(0, 12),
		StrokeColor = GOLD,
		StrokeThickness = 1.6,
		StrokeTransparency = 0.12,
		ZIndex = 60,
		ShowSheen = true,
	})
	refs.banner = banner
	local frame = banner.Frame :: Frame

	refs.floorTitle = makeLabel(
		frame,
		"FloorTitle",
		UDim2.fromOffset(380, 34),
		UDim2.fromOffset(0, 12),
		"TẦNG 1 — ĐỢT 1/5",
		26,
		GOLD,
		UITheme.Fonts.Primary,
		Enum.TextXAlignment.Center,
		62
	)

	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.Size = UDim2.fromOffset(300, 1)
	divider.Position = UDim2.fromOffset(40, 52)
	divider.BackgroundColor3 = GOLD
	divider.BackgroundTransparency = 0.62
	divider.BorderSizePixel = 0
	divider.ZIndex = 62
	divider.Parent = frame

	local pill, pillText = makePill(
		frame,
		"PhasePill",
		UDim2.fromOffset(190, 26),
		UDim2.fromOffset(95, 60),
		Color3.fromHex("#0E2A3A"),
		0.2,
		CYAN,
		"GIAI ĐOẠN: CHUẨN BỊ",
		12,
		CYAN,
		UITheme.Fonts.Secondary,
		62
	)
	refs.phasePill = pill
	refs.phasePillText = pillText

	refs.timerLabel = makeLabel(
		frame,
		"Timer",
		UDim2.fromOffset(160, 36),
		UDim2.fromOffset(110, 78),
		"∞",
		30,
		Color3.new(1, 1, 1),
		UITheme.Fonts.Primary,
		Enum.TextXAlignment.Center,
		62
	)

	local roomPill, roomText = makePill(
		frame,
		"RoomChip",
		UDim2.fromOffset(96, 20),
		UDim2.fromOffset(10, 86),
		Color3.fromHex("#0E2A3A"),
		0.25,
		CYAN,
		"COMBAT",
		10,
		CYAN,
		UITheme.Fonts.Secondary,
		62
	)
	refs.roomChip = roomPill
	refs.roomChipText = roomText

	-- Decorative gold corner notches
	local notches = {
		{ pos = UDim2.fromOffset(6, 6), size = UDim2.fromOffset(14, 2) },
		{ pos = UDim2.fromOffset(6, 6), size = UDim2.fromOffset(2, 14) },
		{ pos = UDim2.fromOffset(360, 6), size = UDim2.fromOffset(14, 2) },
		{ pos = UDim2.fromOffset(372, 6), size = UDim2.fromOffset(2, 14) },
		{ pos = UDim2.fromOffset(6, 110), size = UDim2.fromOffset(14, 2) },
		{ pos = UDim2.fromOffset(6, 98), size = UDim2.fromOffset(2, 14) },
		{ pos = UDim2.fromOffset(360, 110), size = UDim2.fromOffset(14, 2) },
		{ pos = UDim2.fromOffset(372, 98), size = UDim2.fromOffset(2, 14) },
	}
	for i, n in ipairs(notches) do
		local notch = Instance.new("Frame")
		notch.Name = "CornerNotch" .. i
		notch.Size = n.size
		notch.Position = n.pos
		notch.BackgroundColor3 = GOLD
		notch.BackgroundTransparency = 0.25
		notch.BorderSizePixel = 0
		notch.ZIndex = 62
		notch.Parent = frame
	end
end

local function buildTopRightPills(canvas: Frame, bp: string)
	local defs = {
		{
			Key = "Leave",
			Text = "Rời sảnh",
			W = 126,
			Icon = "Index",
			StrokeColor = RED,
			OnClick = function()
				AnimeTheme.PlayClickSFX("Button")
				local ctrl = controllersRef.TowerTacticalController
				if ctrl then
					ctrl.InvokeAction({ Action = "Leave" })
				end
			end,
		},
		{
			Key = "Settings",
			Text = "Cài đặt",
			W = 120,
			Icon = "Settings",
			StrokeColor = STROKE,
			OnClick = function()
				AnimeTheme.PlayClickSFX("Button")
				UIComponents.OpenModal("Settings")
			end,
		},
		{
			Key = "Guide",
			Text = "Hướng dẫn",
			W = 130,
			Icon = "Teleport",
			StrokeColor = STROKE,
			OnClick = function()
				AnimeTheme.PlayClickSFX("Button")
				showHelpCard()
			end,
		},
	}

	local offset = 16
	for i, cfg in ipairs(defs) do
		local isPhone = bp == "Phone"
		local size = if isPhone then UDim2.fromOffset(46, 46) else UDim2.fromOffset(cfg.W, 42)
		local handle = GlassPrimitives.CreateGlassButton({
			Parent = canvas,
			Name = "TowerPill" .. cfg.Key,
			Text = if isPhone then "" else cfg.Text,
			Size = size,
			Position = UDim2.new(1, -offset, 0, dockYFor(bp)),
			AnchorPoint = Vector2.new(1, 0),
			IconKey = cfg.Icon,
			IconSize = if isPhone then 22 else 18,
			Preset = "DarkTab",
			BackgroundTransparency = 0.18,
			StrokeColor = cfg.StrokeColor,
			StrokeThickness = 1.4,
			TextSize = 13,
			HoverScale = 1.05,
			ZIndex = 60,
			OnClick = cfg.OnClick,
		})
		refs["pill" .. cfg.Key] = handle
		offset += (if isPhone then 46 else cfg.W) + 10
	end
end

local function buildSquadPanel(canvas: Frame)
	local panel = GlassPrimitives.CreateGlassPanel(canvas, {
		Name = "TowerSquadPanel",
		Size = UDim2.fromOffset(300, 96),
		Position = UDim2.fromOffset(16, 266),
		BackgroundGradient = ColorSequence.new(GLASS_TOP, GLASS_BOTTOM),
		BackgroundTransparency = 0.16,
		CornerRadius = UDim.new(0, 12),
		StrokeColor = STROKE,
		StrokeThickness = 1.4,
		ZIndex = 60,
		ClipsDescendants = true,
	})
	refs.squadPanel = panel.Frame
	local frame = panel.Frame :: Frame

	AnimeIcons.CreateImage(frame, "Units", {
		Name = "SquadIcon",
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.fromOffset(18, 18),
		ZIndex = 62,
	})

	refs.squadHeader = makeLabel(
		frame,
		"SquadHeader",
		UDim2.fromOffset(250, 22),
		UDim2.fromOffset(38, 10),
		"ĐỘI HÌNH HIỆN TẠI (0/5)",
		14,
		GOLD,
		UITheme.Fonts.Primary,
		Enum.TextXAlignment.Left,
		62
	)

	local divider = Instance.new("Frame")
	divider.Name = "SquadDivider"
	divider.Size = UDim2.new(1, 0, 0, 1)
	divider.Position = UDim2.fromOffset(0, 40)
	divider.BackgroundColor3 = Color3.fromHex("#2D2D3A")
	divider.BackgroundTransparency = 0.4
	divider.BorderSizePixel = 0
	divider.ZIndex = 62
	divider.Parent = frame

	local rows = Instance.new("Frame")
	rows.Name = "SquadRows"
	rows.Size = UDim2.new(1, 0, 1, -48)
	rows.Position = UDim2.fromOffset(0, 48)
	rows.BackgroundTransparency = 1
	rows.ZIndex = 62
	rows.Parent = frame
	refs.squadRows = rows
end

local function buildBagButton(canvas: Frame, bp: string)
	local px = if bp == "Phone" then 96 else 76
	local posY = CANVAS_H - 20 - px
	local handle = AnimeTheme.CreateHudSquareButton({
		Parent = canvas,
		Name = "TowerBagButton",
		Position = UDim2.fromOffset(20, posY),
		SizePx = px,
		LabelText = "",
		ArtKey = "Nav_Inventory",
		NeonColor = GOLD,
		TintBg = Color3.fromHex("#1D1408"),
		ZIndex = 70,
		OnClick = function()
			toggleBag()
		end,
	})
	refs.bagButton = handle

	local badge = makeLabel(
		canvas,
		"TowerBagCount",
		UDim2.fromOffset(52, 26),
		UDim2.fromOffset(20 + px - 58, posY + px - 26),
		"0/5",
		12,
		GOLD,
		UITheme.Fonts.Primary,
		Enum.TextXAlignment.Center,
		72
	)
	badge.BackgroundColor3 = BG_DARK
	badge.BackgroundTransparency = 0.28
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = badge
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.2
	stroke.Color = GOLD
	stroke.Transparency = 0.18
	stroke.Parent = badge
	refs.bagBadge = badge

	-- Tooltip
	UIComponents.BindHoverTooltip(handle.Button, function()
		return { Owner = handle.Button, Title = "TÚI TƯỚNG [B]", AccentColor = GOLD }
	end)
end

local function buildAutoButton(canvas: Frame, bp: string)
	local isPhone = bp == "Phone"
	local handle = GlassPrimitives.CreateGlassButton({
		Parent = canvas,
		Name = "TowerAutoBtn",
		Text = "AUTO: BẬT",
		Size = UDim2.fromOffset(if isPhone then 220 else 190, if isPhone then 64 else 54),
		Position = UDim2.new(1, if isPhone then -260 else -380, 1, if isPhone then -100 else -24),
		AnchorPoint = Vector2.new(1, 1),
		IconKey = "AutoClick",
		IconSize = 20,
		Preset = "DarkTab",
		BackgroundTransparency = 0.14,
		StrokeColor = CYAN,
		StrokeThickness = 1.4,
		TextSize = 15,
		HoverScale = 1.05,
		ZIndex = 70,
		OnClick = function()
			AnimeTheme.PlayClickSFX("Button")
			local ctrl = controllersRef.TowerTacticalController
			if ctrl then
				local supported = ctrl.InvokeAction({ Action = "ToggleSpeed" })
				if not supported then
					UIComponents.ShowToast("Tốc độ 2× chưa hỗ trợ ở chế độ tháp này — trận đấu tự động chạy.", "Info")
				end
			end
		end,
	})
	refs.autoBtn = handle
end

local function buildStartButton(canvas: Frame, bp: string)
	local isPhone = bp == "Phone"
	local handle = AnimeTheme.CreateJuicyButtonHandle({
		Parent = canvas,
		Name = "TowerStartBtn",
		Size = UDim2.fromOffset(if isPhone then 360 else 300, if isPhone then 92 else 78),
		Position = UDim2.new(1, if isPhone then -260 else -20, 1, if isPhone then -14 else -18),
		AnchorPoint = Vector2.new(1, 1),
		Text = "BẮT ĐẦU!  (START)",
		TextSize = if isPhone then 24 else 20,
		LightColor = AnimeTheme.Colors.ActionGreen.Light,
		DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
		CornerRadius = 16,
		ZIndex = 70,
		SparkOnClick = true,
		OnClick = function()
			local ctrl = controllersRef.TowerTacticalController
			if not ctrl then
				return
			end
			local st = ctrl.GetState()
			if st.Phase ~= "Placement" then
				UIComponents.ShowToast("Chờ giai đoạn chuẩn bị để bắt đầu.", "Info")
				return
			end
			AnimeTheme.PlayClickSFX("Button")
			ctrl.InvokeAction({ Action = "ReadyCombat" })
		end,
	})
	refs.startBtn = handle
end

local function buildHud()
	local bp = breakpointName()
	lastBreakpoint = bp

	local layer = UIComponents.GetHUDLayer() :: Frame
	local root, canvas, scaleObj = createCanvas(layer, "TowerBattleHUDRoot")
	hudLayer = layer
	hudRoot = root
	hudCanvas = canvas
	hudScale = scaleObj

	buildTopDock(canvas, bp)
	buildFloorBanner(canvas, bp)
	buildTopRightPills(canvas, bp)
	buildSquadPanel(canvas)
	if refs.squadPanel then
		refs.squadPanel.Visible = bp ~= "Phone"
	end
	buildBagButton(canvas, bp)
	buildAutoButton(canvas, bp)
	buildStartButton(canvas, bp)

	if currentState and currentState.InTower then
		root.Visible = true
		hudVisible = true
	end

	refreshHud()
	refreshSquad()
end

local function applyHudVisibility(visible: boolean)
	if not hudRoot then
		return
	end
	if visible then
		if not hudVisible then
			hudVisible = true
			hudRoot.Visible = true
			if hudScale then
				local target = lastFit / math.max(layerScaleOf(hudLayer), 0.01)
				hudScale.Scale = target * 0.965
				TweenService:Create(hudScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Scale = target,
				}):Play()
			end
		end
	else
		if hudVisible then
			hudVisible = false
			closeBag(false)
			hudRoot.Visible = false
			hideHelpCard()
		end
	end
end

-- ============================================================================
-- SQUAD PANEL
-- ============================================================================
local function collectDeployed(state: any): { { GUID: string, Row: number, Col: number } }
	local list: { { GUID: string, Row: number, Col: number } } = {}
	if not state or type(state.Placements) ~= "table" then
		return list
	end
	for guid, coord in pairs(state.Placements) do
		if type(coord) == "table" then
			table.insert(list, { GUID = guid, Row = coord.Row or 1, Col = coord.Col or 1 })
		end
	end
	table.sort(list, function(a, b)
		if a.Col ~= b.Col then
			return a.Col < b.Col
		end
		return a.Row < b.Row
	end)
	return list
end

local function clearChildren(parent: Instance)
	for _, child in ipairs(parent:GetChildren()) do
		child:Destroy()
	end
end

-- ============================================================================
-- MYSTERY EVENT CARD
-- The legacy overlay posts ResolveEventChoice/OptionId, which the server does
-- not handle (it only accepts ResolveEvent/ChoiceId), so the run would sit on
-- the event forever. The HUD owns this phase instead.
-- ============================================================================
local function resolveEventChoice(optionId: string)
	local ctrl = controllersRef.TowerTacticalController
	if not ctrl then
		return
	end
	AnimeTheme.PlayClickSFX("Button")
	ctrl.InvokeAction({ Action = "ResolveEvent", ChoiceId = optionId })
end

local function buildEventCard(canvas: Frame)
	local card = Instance.new("Frame")
	card.Name = "TowerEventCard"
	card.Size = UDim2.fromOffset(640, 306)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.44)
	card.BackgroundColor3 = Color3.fromHex("#0B0D14")
	card.BackgroundTransparency = 0.04
	card.BorderSizePixel = 0
	card.Visible = false
	card.ZIndex = 74
	card.Parent = canvas
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.6
	stroke.Color = VIOLET
	stroke.Transparency = 0.05
	stroke.Parent = card
	refs.eventCard = card

	makeLabel(
		card,
		"EventTag",
		UDim2.new(1, -40, 0, 22),
		UDim2.fromOffset(20, 16),
		"SỰ KIỆN BÍ ẨN",
		13,
		VIOLET,
		UITheme.Fonts.Secondary,
		Enum.TextXAlignment.Center,
		75
	)

	refs.eventTitle = makeLabel(
		card,
		"EventTitle",
		UDim2.new(1, -40, 0, 34),
		UDim2.fromOffset(20, 42),
		"",
		24,
		GOLD,
		UITheme.Fonts.Primary,
		Enum.TextXAlignment.Center,
		75
	)

	refs.eventDesc = makeLabel(
		card,
		"EventDesc",
		UDim2.new(1, -56, 0, 46),
		UDim2.fromOffset(28, 80),
		"",
		14,
		Color3.new(1, 1, 1),
		UITheme.Fonts.Secondary,
		Enum.TextXAlignment.Center,
		75
	)
	refs.eventDesc.TextWrapped = true

	local opts = Instance.new("Frame")
	opts.Name = "EventOptions"
	opts.BackgroundTransparency = 1
	opts.Size = UDim2.new(1, -56, 0, 120)
	opts.Position = UDim2.fromOffset(28, 140)
	opts.ZIndex = 75
	opts.Parent = card
	refs.eventOptions = opts
end

local function refreshEventCard(state: any)
	if not state or not state.InTower then
		if refs.eventCard then
			refs.eventCard.Visible = false
			refs.eventCardKey = ""
		end
		return
	end
	if not refs.eventCard then
		if not hudCanvas then
			return
		end
		buildEventCard(hudCanvas)
	end
	local card = refs.eventCard
	local options = state.ActiveEventOptions
	local phase = tostring(state.Phase or "")
	if phase ~= "EventChoice" or type(options) ~= "table" or #options == 0 then
		card.Visible = false
		refs.eventCardKey = ""
		return
	end

	local keyParts: { string } = { tostring(state.Floor or 1) }
	for _, opt in ipairs(options) do
		table.insert(keyParts, tostring(opt.OptionId or ""))
	end
	local key = table.concat(keyParts, "|")

	if key ~= refs.eventCardKey then
		refs.eventCardKey = key
		local meta = state.ActiveEventMeta or {}
		refs.eventTitle.Text = tostring(meta.Name or state.ActiveEventId or "Sự kiện bí ẩn")
		refs.eventDesc.Text = tostring(meta.Description or "")

		clearChildren(refs.eventOptions)
		refs.eventOptions.Size = UDim2.new(1, -56, 0, #options * 64)
		card.Size = UDim2.fromOffset(640, 178 + #options * 64)

		for i, opt in ipairs(options) do
			local row = Instance.new("TextButton")
			row.Name = "EventOpt_" .. tostring(i)
			row.Size = UDim2.new(1, 0, 0, 56)
			row.Position = UDim2.fromOffset(0, (i - 1) * 64)
			row.BackgroundColor3 = Color3.fromHex("#111827")
			row.BackgroundTransparency = 0.04
			row.AutoButtonColor = false
			row.Text = ""
			row.ZIndex = 76
			row.Parent = refs.eventOptions
			local rCorner = Instance.new("UICorner")
			rCorner.CornerRadius = UDim.new(0, 12)
			rCorner.Parent = row
			local rStroke = Instance.new("UIStroke")
			rStroke.Thickness = 1.2
			rStroke.Color = CYAN
			rStroke.Transparency = 0.4
			rStroke.Parent = row

			local label = makeLabel(
				row,
				"OptLabel",
				UDim2.new(1, -150, 0, 22),
				UDim2.fromOffset(16, 8),
				tostring(opt.Label or opt.OptionId or "?"),
				15,
				GOLD,
				UITheme.Fonts.Primary,
				Enum.TextXAlignment.Left,
				77
			)
			label.TextTruncate = Enum.TextTruncate.AtEnd

			local sub = makeLabel(
				row,
				"OptSub",
				UDim2.new(1, -150, 0, 20),
				UDim2.fromOffset(16, 30),
				tostring(opt.Subtext or ""),
				12,
				Color3.fromHex("#B4BCD0"),
				UITheme.Fonts.Secondary,
				Enum.TextXAlignment.Left,
				77
			)
			sub.TextTruncate = Enum.TextTruncate.AtEnd

			local optionId = tostring(opt.OptionId or "")
			AnimeTheme.CreateJuicyButtonHandle({
				Parent = row,
				Name = "Choose",
				Size = UDim2.fromOffset(120, 40),
				Position = UDim2.new(1, -134, 0.5, -20),
				AnchorPoint = Vector2.new(0, 0),
				Text = "CHỌN",
				TextSize = 14,
				LightColor = AnimeTheme.Colors.ActionGreen.Light,
				DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
				CornerRadius = 12,
				ZIndex = 78,
				SparkOnClick = true,
				OnClick = function()
					resolveEventChoice(optionId)
				end,
			})
		end
	end
	card.Visible = true
end

-- ============================================================================
-- TREASURE + BUFF-PICK CARDS
-- The legacy chest overlay only renders when state.LastChestSummary exists (the
-- controller never fills it) and the buff picker lives in the retired
-- TowerBattleUI screen, so both phases used to dead-end. The HUD owns them.
-- ============================================================================
local function makePhaseCard(name: string, accent: Color3)
	local card = Instance.new("Frame")
	card.Name = name
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.44)
	card.BackgroundColor3 = Color3.fromHex("#0B0D14")
	card.BackgroundTransparency = 0.04
	card.BorderSizePixel = 0
	card.Visible = false
	card.ZIndex = 74
	card.Parent = hudCanvas

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.6
	stroke.Color = accent
	stroke.Transparency = 0.05
	stroke.Parent = card

	local tagLabel = makeLabel(card, "Tag", UDim2.new(1, -40, 0, 22), UDim2.fromOffset(20, 16), "", 13, accent, UITheme.Fonts.Secondary, Enum.TextXAlignment.Center, 75)
	local titleLabel = makeLabel(card, "Title", UDim2.new(1, -40, 0, 34), UDim2.fromOffset(20, 42), "", 24, GOLD, UITheme.Fonts.Primary, Enum.TextXAlignment.Center, 75)
	local descLabel = makeLabel(card, "Desc", UDim2.new(1, -56, 0, 46), UDim2.fromOffset(28, 80), "", 14, Color3.new(1, 1, 1), UITheme.Fonts.Secondary, Enum.TextXAlignment.Center, 75)
	descLabel.TextWrapped = true

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Size = UDim2.new(1, -56, 0, 64)
	body.Position = UDim2.fromOffset(28, 140)
	body.ZIndex = 75
	body.Parent = card

	return card, tagLabel, titleLabel, descLabel, body
end

local function refreshTreasureCard(state: any)
	local phase = tostring(state and state.Phase or "")
	local visible = state ~= nil and state.InTower == true and phase == "RewardChest"
	if not refs.treasureCard then
		if not (visible and hudCanvas) then
			return
		end
		local card, tag, title, desc, body = makePhaseCard("TowerTreasureCard", GOLD)
		card.Size = UDim2.fromOffset(560, 250)
		tag.Text = "KHO BÁU"
		title.Text = string.format("TẦNG %d — RƯƠNG THƯỞNG", tonumber(state.Floor) or 1)
		desc.Text = "Mở rương để nhận Gems và TowerCoin, sau đó tiến lên tầng tiếp theo."
		body.Size = UDim2.fromOffset(0, 0)
		AnimeTheme.CreateJuicyButtonHandle({
			Parent = card,
			Name = "ClaimChest",
			Size = UDim2.fromOffset(240, 52),
			Position = UDim2.new(0.5, -120, 1, -30),
			AnchorPoint = Vector2.new(0, 1),
			Text = "MỞ RƯƠNG",
			TextSize = 17,
			LightColor = AnimeTheme.Colors.ActionGreen.Light,
			DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
			CornerRadius = 14,
			ZIndex = 78,
			SparkOnClick = true,
			OnClick = function()
				local ctrl = controllersRef.TowerTacticalController
				if ctrl then
					ctrl.InvokeAction({ Action = "ClaimTreasure" })
				end
			end,
		})
		refs.treasureCard = card
	end
	refs.treasureCard.Visible = visible
end

local function refreshBuffCard(state: any)
	local phase = tostring(state and state.Phase or "")
	local visible = state ~= nil and state.InTower == true and phase == "BuffPick"
	if not refs.buffCard then
		if not (visible and hudCanvas) then
			return
		end
		local card, tag, title, desc, body = makePhaseCard("TowerBuffCard", CYAN)
		tag.Text = "PHẦN THƯỞNG MỐC TẦNG"
		title.Text = "CHỌN BUFF"
		desc.Text = "Chọn 1 buff để tăng sức mạnh cho đội hình trước khi leo tiếp."
		card.Size = UDim2.fromOffset(640, 258)
		refs.buffCard = card
		refs.buffTag = tag
		refs.buffTitle = title
		refs.buffDesc = desc
		refs.buffBody = body
	end
	local card = refs.buffCard
	card.Visible = visible
	if not visible then
		refs.buffCardKey = ""
		return
	end

	local raw = state.Raw or {}
	local ids: { string } = {}
	if type(raw.PendingBuffChoices) == "table" then
		for _, id in ipairs(raw.PendingBuffChoices) do
			table.insert(ids, tostring(id))
		end
	end
	local key = string.format("%d|%s", tonumber(state.Floor) or 1, table.concat(ids, ","))
	if key == refs.buffCardKey then
		return
	end
	refs.buffCardKey = key

	refs.buffTitle.Text = string.format("CHỌN BUFF — TẦNG %d", tonumber(state.Floor) or 1)
	refs.buffDesc.Text = "Chọn 1 buff để tăng sức mạnh cho đội hình trước khi leo tiếp."
	clearChildren(refs.buffBody)
	refs.buffBody.Size = UDim2.new(1, -56, 0, #ids * 64)
	card.Size = UDim2.fromOffset(640, 178 + math.max(#ids, 1) * 64)

	for i, id in ipairs(ids) do
		local def = if TowerConfig and TowerConfig.RoguelikeBuffsById then TowerConfig.RoguelikeBuffsById[id] else nil
		local row = Instance.new("TextButton")
		row.Name = "BuffOpt_" .. tostring(i)
		row.Size = UDim2.new(1, 0, 0, 56)
		row.Position = UDim2.fromOffset(0, (i - 1) * 64)
		row.BackgroundColor3 = Color3.fromHex("#111827")
		row.BackgroundTransparency = 0.04
		row.AutoButtonColor = false
		row.Text = ""
		row.ZIndex = 76
		row.Parent = refs.buffBody
		local rCorner = Instance.new("UICorner")
		rCorner.CornerRadius = UDim.new(0, 12)
		rCorner.Parent = row
		local rStroke = Instance.new("UIStroke")
		rStroke.Thickness = 1.2
		rStroke.Color = if def and def.AccentColor then def.AccentColor else CYAN
		rStroke.Transparency = 0.35
		rStroke.Parent = row

		local label = makeLabel(row, "OptLabel", UDim2.new(1, -150, 0, 22), UDim2.fromOffset(16, 8), tostring(def and def.Name or id), 15, GOLD, UITheme.Fonts.Primary, Enum.TextXAlignment.Left, 77)
		label.TextTruncate = Enum.TextTruncate.AtEnd
		local sub = makeLabel(row, "OptSub", UDim2.new(1, -150, 0, 20), UDim2.fromOffset(16, 30), tostring(def and def.Description or ""), 12, Color3.fromHex("#B4BCD0"), UITheme.Fonts.Secondary, Enum.TextXAlignment.Left, 77)
		sub.TextTruncate = Enum.TextTruncate.AtEnd

		AnimeTheme.CreateJuicyButtonHandle({
			Parent = row,
			Name = "Choose",
			Size = UDim2.fromOffset(120, 40),
			Position = UDim2.new(1, -134, 0.5, -20),
			Text = "CHỌN",
			TextSize = 14,
			LightColor = AnimeTheme.Colors.ActionGreen.Light,
			DarkColor = AnimeTheme.Colors.ActionGreen.Dark,
			CornerRadius = 12,
			ZIndex = 78,
			SparkOnClick = true,
			OnClick = function()
				local ctrl = controllersRef.TowerTacticalController
				if ctrl then
					AnimeTheme.PlayClickSFX("Button")
					ctrl.InvokeAction({ Action = "PickBuff", BuffId = id })
				end
			end,
		})
	end
end

refreshSquad = function()
	local panel = refs.squadPanel
	local rows = refs.squadRows
	if not panel or not rows then
		return
	end
	local state = currentState
	local deployed = collectDeployed(state)
	local max = maxDeploy(state)
	refs.squadHeader.Text = string.format("ĐỘI HÌNH HIỆN TẠI (%d/%d)", #deployed, max)

	local profile = UIComponents.GetProfile()
	local keyParts: { string } = {}
	for _, entry in ipairs(deployed) do
		table.insert(keyParts, string.format("%s:%d:%d", entry.GUID, entry.Row, entry.Col))
	end
	local key = table.concat(keyParts, "|")
	if key == squadKey then
		return
	end
	squadKey = key

	clearChildren(rows)

	if #deployed == 0 then
		panel.Size = UDim2.fromOffset(300, 96)
		local existing = panel:FindFirstChild("SquadEmpty")
		if not existing then
			makeLabel(
				panel,
				"SquadEmpty",
				UDim2.new(1, -24, 0, 20),
				UDim2.fromOffset(12, 62),
				"CHƯA CÓ TƯỚNG RA TRẬN — MỞ TÚI ĐỂ CHỌN",
				12,
				Color3.fromHex("#9CA3AF"),
				UITheme.Fonts.Secondary,
				Enum.TextXAlignment.Center,
				62
			)
		end
		return
	end

	local emptyLbl = panel:FindFirstChild("SquadEmpty")
	if emptyLbl then
		emptyLbl:Destroy()
	end

	local visibleRows = math.min(#deployed, 5)
	panel.Size = UDim2.fromOffset(300, 64 + visibleRows * 92 + 12)

	for i = 1, visibleRows do
		local entry = deployed[i]
		local unit = if profile then profile.Units[entry.GUID] else nil
		local def = if unit then GameConfig.Units[unit.UnitId] else nil
		if unit and def then
			local rarity = def.Rarity or "Common"
			local raritySpec = AnimeTheme.Colors.Rarity[rarity] or AnimeTheme.Colors.Rarity.Common
			local card = AnimeTheme.CreateInnerCard(
				rows,
				UDim2.fromOffset(284, 84),
				UDim2.fromOffset(8, (i - 1) * 90),
				raritySpec.Main,
				62,
				nil,
				{ EnableHoverSnap = true }
			)

			local portrait = Instance.new("Frame")
			portrait.Name = "Portrait"
			portrait.Size = UDim2.fromOffset(64, 64)
			portrait.Position = UDim2.fromOffset(8, 10)
			portrait.BackgroundColor3 = Color3.fromHex("#07080C")
			portrait.BorderSizePixel = 0
			portrait.ClipsDescendants = true
			portrait.ZIndex = 64
			portrait.Parent = card
			local pCorner = Instance.new("UICorner")
			pCorner.CornerRadius = UDim.new(0, 8)
			pCorner.Parent = portrait
			local pStroke = Instance.new("UIStroke")
			pStroke.Thickness = 2
			pStroke.Color = raritySpec.Main
			pStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			pStroke.Parent = portrait

			pcall(function()
				PortraitAndIconRenderer.AttachUnitBustPortrait(portrait, unit.UnitId, false)
			end)

			local potential = tostring(unit.Potential or "D")
			local potentialColor = AnimeTheme.Colors.Potential[potential] or AnimeTheme.Colors.Potential.D
			local pBadge = makePill(
				portrait,
				"Potential",
				UDim2.fromOffset(18, 18),
				UDim2.fromOffset(44, 2),
				potentialColor,
				0.2,
				potentialColor,
				potential,
				11,
				potentialColor,
				UITheme.Fonts.Primary,
				66
			)
			pBadge.Visible = true

			local nameLbl = makeLabel(
				card,
				"UnitName",
				UDim2.fromOffset(150, 20),
				UDim2.fromOffset(80, 6),
				string.upper(def.Name or "?"),
				15,
				Color3.new(1, 1, 1),
				UITheme.Fonts.Primary,
				Enum.TextXAlignment.Left,
				64
			)
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

			local levelLbl = makeLabel(
				card,
				"Level",
				UDim2.fromOffset(46, 16),
				UDim2.fromOffset(230, 8),
				string.format("Lv.%d", unit.Level or 1),
				11,
				Color3.fromHex("#9CA3AF"),
				UITheme.Fonts.Secondary,
				Enum.TextXAlignment.Right,
				64
			)

			local stars = unit.Stars or 1
			for s = 1, 5 do
				makeLabel(
					card,
					"Star" .. s,
					UDim2.fromOffset(14, 14),
					UDim2.fromOffset(80 + (s - 1) * 16, 30),
					"★",
					14,
					if s <= stars then GOLD else Color3.fromHex("#3F3F46"),
					UITheme.Fonts.Primary,
					Enum.TextXAlignment.Center,
					64
				)
			end

			local stats = nil
			if profile then
				local okStats, result = pcall(function()
					return StatCalculator.CalculateUnitFinalStats(unit, profile)
				end)
				if okStats then
					stats = result
				end
			end

			local hpBar = AnimeTheme.CreateProgressBar(
				card,
				UDim2.fromOffset(80, 50),
				UDim2.fromOffset(170, 10),
				AnimeTheme.Colors.StatHP,
				63
			)
			hpBar.SetProgress(1)

			makeLabel(
				card,
				"HPLabel",
				UDim2.fromOffset(90, 12),
				UDim2.fromOffset(186, 48),
				if stats then string.format("HP %s", UIComponents.FormatCompact(stats.MaxHP)) else "HP —",
				10,
				Color3.fromHex("#E2E8F0"),
				UITheme.Fonts.Secondary,
				Enum.TextXAlignment.Right,
				64
			)

			local _, statusText = makePill(
				card,
				"Status",
				UDim2.fromOffset(92, 18),
				UDim2.fromOffset(80, 66),
				Color3.fromHex("#22C55E"),
				0.82,
				GREEN,
				"ĐANG RA TRẬN",
				10,
				GREEN,
				UITheme.Fonts.Secondary,
				64
			)
			statusText.TextColor3 = GREEN
		end
	end
end

-- ============================================================================
-- HUD REFRESH
-- ============================================================================
refreshHud = function()
	if not hudRoot or not hudCanvas or not currentState then
		return
	end
	local state = currentState
	applyHudVisibility(state.InTower == true)
	if not hudVisible then
		return
	end

	local floor = state.Floor or 1
	if refs.floorTitle then
		refs.floorTitle.Text = string.format("TẦNG %d — ĐỢT %d/5", floor, ((floor - 1) % 5) + 1)
	end
	if refs.phasePillText then
		refs.phasePillText.Text = "GIAI ĐOẠN: " .. phaseLabelFor(state.Phase)
	end
	if refs.phasePill then
		local stroke = refs.phasePill:FindFirstChild("UIStroke")
		if stroke then
			stroke.Color = if state.Phase == "Battle" then GOLD else CYAN
		end
		if refs.phasePillText then
			refs.phasePillText.TextColor3 = if state.Phase == "Battle" then GOLD else CYAN
		end
	end

	local roomType = tostring(state.RoomType or "Combat")
	if refs.roomChipText then
		refs.roomChipText.Text = string.upper(roomType)
		local color = if roomType == "Boss" or roomType == "MegaBoss" or roomType == "HiddenBoss"
			then RED
			elseif roomType == "Treasure" then GOLD
			else CYAN
		refs.roomChipText.TextColor3 = color
		local stroke = refs.roomChip:FindFirstChild("UIStroke")
		if stroke then
			stroke.Color = color
		end
	end

	local count = deployedCount(state)
	local max = maxDeploy(state)
	local countText = string.format("%d/%d", count, max)
	if refs.bagBadge then
		refs.bagBadge.Text = countText
	end
	if refs.dockBagCount then
		refs.dockBagCount.Text = countText
	end

	-- AUTO toggle
	local auto = refs.autoBtn
	if auto then
		if state.SpeedMult == 2 then
			auto.SetText("AUTO: x2")
			auto.SetAccent(CYAN, GOLD, nil, 1.4, 0, GOLD, 0.14)
		else
			auto.SetText("AUTO: BẬT")
			auto.SetAccent(Color3.fromHex("#111118"), CYAN, nil, 1.4, 0, CYAN, 0.14)
		end
	end

	-- START
	local start = refs.startBtn
	if start then
		local phase = tostring(state.Phase or "")
		if phase == "Placement" then
			if state.Ready == true then
				start.SetText("ĐANG CHỜ ĐỒNG ĐỘI...")
				start.SetEnabled(false)
				AnimeTheme.AttachBreathingCTA(start.Button, false)
			else
				start.SetText("BẮT ĐẦU!  (START)")
				start.SetEnabled(true)
				AnimeTheme.AttachBreathingCTA(start.Button, true)
			end
		elseif phase == "Battle" then
			start.SetText("ĐANG CHIẾN ĐẤU")
			start.SetEnabled(false)
			AnimeTheme.AttachBreathingCTA(start.Button, false)
		elseif phase == "Lobby" then
			start.SetText("CHỜ ĐỒNG ĐỘI...")
			start.SetEnabled(true)
			AnimeTheme.AttachBreathingCTA(start.Button, false)
		else
			start.SetText(phaseLabelFor(phase))
			start.SetEnabled(false)
			AnimeTheme.AttachBreathingCTA(start.Button, false)
		end
	end

	refreshEventCard(state)
	refreshTreasureCard(state)
	refreshBuffCard(state)
	refreshSquad()

	if bagOpen and tostring(state.Phase) ~= "Placement" then
		closeBag(true)
	end
end

local function updateTimer()
	if not hudVisible or not refs.timerLabel then
		return
	end
	local state = currentState
	if not state then
		return
	end
	local phase = tostring(state.Phase or "")
	local remaining = syncTimeLeft - (os.clock() - syncClock)
	if remaining <= 0 then
		remaining = 0
	end
	if phase == "Placement" and syncTimeLeft <= 0 then
		refs.timerLabel.Text = "∞"
		refs.timerLabel.TextColor3 = GOLD
	elseif phase == "Battle" and remaining <= 0 then
		refs.timerLabel.Text = "00:00"
		refs.timerLabel.TextColor3 = RED
	else
		refs.timerLabel.Text = formatClock(remaining)
		refs.timerLabel.TextColor3 = if remaining <= 10 and phase == "Battle" then RED else Color3.new(1, 1, 1)
	end
end

-- ============================================================================
-- HELP CARD
-- ============================================================================
showHelpCard = function()
	if not hudCanvas then
		return
	end
	if not bagHelpCard or not bagHelpCard.Parent then
		local canvas = hudCanvas :: Frame
		local card = GlassPrimitives.CreateGlassPanel(canvas, {
			Name = "TowerHelpCard",
			Size = UDim2.fromOffset(420, 260),
			Position = UDim2.fromOffset(960, 540),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundGradient = ColorSequence.new(GLASS_TOP, GLASS_BOTTOM),
			BackgroundTransparency = 0.08,
			CornerRadius = UDim.new(0, 14),
			StrokeColor = GOLD,
			StrokeThickness = 1.5,
			StrokeTransparency = 0.1,
			ZIndex = 80,
			ShowSheen = true,
		})
		card.Frame.Visible = false
		bagHelpCard = card.Frame

		makeLabel(
			card.Frame,
			"HelpTitle",
			UDim2.new(1, -70, 0, 34),
			UDim2.fromOffset(24, 18),
			"HƯỚNG DẪN NHANH",
			20,
			GOLD,
			UITheme.Fonts.Primary,
			Enum.TextXAlignment.Left,
			82
		)

		local lines = {
			"• Mở TÚI [B], chọn tướng trong ĐỘI rồi bấm ô XANH để đặt quân.",
			"• Chuột phải ô có tướng để rút tướng khỏi bàn cờ.",
			"• Bấm BẮT ĐẦU khi đã đặt xong đội hình.",
			"• Trận đấu tự động; [C] đổi góc nhìn, [R] reset camera.",
		}
		for i, line in ipairs(lines) do
			makeLabel(
				card.Frame,
				"HelpLine" .. i,
				UDim2.new(1, -48, 0, 30),
				UDim2.fromOffset(24, 62 + (i - 1) * 32),
				line,
				13,
				Color3.fromHex("#CBD5E1"),
				UITheme.Fonts.Secondary,
				Enum.TextXAlignment.Left,
				82
			)
		end

		local close = Instance.new("TextButton")
		close.Name = "HelpClose"
		close.Size = UDim2.fromOffset(34, 34)
		close.Position = UDim2.fromOffset(420 - 44, 14)
		close.BackgroundTransparency = 1
		close.Text = "✕"
		close.Font = UITheme.Fonts.Primary
		close.TextSize = 18
		close.TextColor3 = Color3.fromHex("#CBD5E1")
		close.ZIndex = 83
		close.Parent = card.Frame
		strokeText(close)
		close.Activated:Connect(function()
			hideHelpCard()
		end)
	end
	bagHelpCard.Visible = true
	local s = bagHelpCard:FindFirstChildOfClass("UIScale")
	if s then
		s.Scale = 0.94
		TweenService:Create(s, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

hideHelpCard = function()
	if bagHelpCard then
		bagHelpCard.Visible = false
	end
end

-- ============================================================================
-- BAG MODAL
-- ============================================================================
local function bagMetrics()
	local bp = breakpointName()
	if bp == "Phone" then
		-- The popup layer sits under the 58px top inset, so the visible canvas
		-- band starts ~155 design units down. A shorter window keeps the header
		-- and close button on-screen.
		return { W = 1560, H = 900, CellW = 300, CellH = 330, Cols = 4 }
	elseif bp == "Tablet" then
		return { W = 1080, H = 760, CellW = 236, CellH = 280, Cols = 4 }
	end
	return { W = 900, H = 760, CellW = 198, CellH = 246, Cols = 4 }
end

-- The modal pages instead of scrolling, so the page must hold exactly the cards
-- that fit inside the grid area for the current breakpoint.
local function bagPageSize(m: any): number
	local gridH = m.H - 128 - 54
	local rows = math.max(1, math.floor((gridH + 12) / (m.CellH + 12)))
	return m.Cols * rows
end

local function destroySortMenu()
	if bagSortMenu then
		bagSortMenu:Destroy()
		bagSortMenu = nil
	end
end

local function buildBagModal()
	local m = bagMetrics()
	local bp = breakpointName()

	local layer = UIComponents.GetPopupLayer() :: Frame
	local root, canvas, scaleObj = createCanvas(layer, "TowerBagModalRoot")
	popupLayer = layer
	modalRoot = root
	modalCanvas = canvas
	modalScale = scaleObj

	-- Blocking backdrop
	local blocker = Instance.new("TextButton")
	blocker.Name = "TowerBagBlocker"
	blocker.Size = UDim2.fromScale(1, 1)
	blocker.BackgroundColor3 = Color3.fromHex("#04060A")
	blocker.BackgroundTransparency = 0.55
	blocker.Text = ""
	blocker.AutoButtonColor = false
	blocker.ZIndex = 90
	blocker.Parent = canvas
	blocker.Activated:Connect(function()
		closeBag(true)
	end)
	refs.bagBlocker = blocker

	local window = GlassPrimitives.CreateGlassPanel(canvas, {
		Name = "TowerBagModal",
		Size = UDim2.fromOffset(m.W, m.H),
		Position = UDim2.fromOffset(960, 540 + (if bp == "Phone" then 65 else 0)),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundGradient = ColorSequence.new(Color3.fromHex("#0F1522"), Color3.fromHex("#070910")),
		BackgroundTransparency = 0.10,
		CornerRadius = UDim.new(0, 16),
		StrokeColor = Color3.fromHex("#3E4759"),
		StrokeThickness = 1.5,
		StrokeTransparency = 0.05,
		ZIndex = 91,
		ShowSheen = true,
		ClipsDescendants = true,
	})
	refs.bagWindow = window.Frame
	local win = window.Frame :: Frame

	local pop = Instance.new("UIScale")
	pop.Name = "BagScalePop"
	pop.Scale = 1
	pop.Parent = win
	refs.bagPop = pop

	-- Header
	AnimeIcons.CreateImage(win, "Nav_Inventory", {
		Name = "BagIcon",
		Position = UDim2.fromOffset(24, 19),
		Size = UDim2.fromOffset(26, 26),
		Tint = GOLD,
		ZIndex = 94,
	})

	refs.bagTitle = makeLabel(
		win,
		"BagTitle",
		UDim2.new(1, -100, 0, 30),
		UDim2.fromOffset(60, 14),
		"TÚI ĐỒ NHÂN VẬT — CHỌN TƯỚNG RA TRẬN (0/5)",
		22,
		GOLD,
		UITheme.Fonts.Primary,
		Enum.TextXAlignment.Left,
		94
	)
	refs.bagTitle.TextTruncate = Enum.TextTruncate.AtEnd

	local closeX = Instance.new("TextButton")
	closeX.Name = "BagClose"
	closeX.Size = UDim2.fromOffset(40, 40)
	closeX.Position = UDim2.fromOffset(m.W - 56, 12)
	closeX.BackgroundTransparency = 1
	closeX.Text = "✕"
	closeX.Font = UITheme.Fonts.Primary
	closeX.TextSize = 22
	closeX.TextColor3 = Color3.fromHex("#CBD5E1")
	closeX.ZIndex = 95
	closeX.Parent = win
	strokeText(closeX)
	closeX.MouseEnter:Connect(function()
		closeX.TextColor3 = RED
	end)
	closeX.MouseLeave:Connect(function()
		closeX.TextColor3 = Color3.fromHex("#CBD5E1")
	end)
	closeX.Activated:Connect(function()
		closeBag(true)
	end)

	local divider = Instance.new("Frame")
	divider.Name = "HeaderDivider"
	divider.Size = UDim2.new(1, 0, 0, 1)
	divider.Position = UDim2.fromOffset(0, 64)
	divider.BackgroundColor3 = Color3.fromHex("#2D2D3A")
	divider.BackgroundTransparency = 0.35
	divider.BorderSizePixel = 0
	divider.ZIndex = 94
	divider.Parent = win

	-- Filter pills
	local filters = {
		{ Key = "All", Label = "TẤT CẢ" },
		{ Key = "Attack", Label = "TẤN CÔNG" },
		{ Key = "Support", Label = "HỖ TRỢ" },
		{ Key = "Deployed", Label = "ĐÃ ĐẶT" },
	}
	table.clear(bagFilterPills)
	for i, f in ipairs(filters) do
		local pill = AnimeTheme.CreatePillTab(
			win,
			f.Label,
			UDim2.fromOffset(150, 36),
			CYAN,
			function()
				bagFilter = f.Key
				bagPage = 1
				for k, p in pairs(bagFilterPills) do
					p.SetActive(k == bagFilter)
				end
				refreshBag(true)
			end,
			nil,
			92
		)
		pill.Button.Position = UDim2.fromOffset(24 + (i - 1) * 158, 76)
		pill.SetActive(f.Key == bagFilter)
		bagFilterPills[f.Key] = pill
	end

	-- Sort control
	local sortX = if bp == "Phone" then m.W - 260 else m.W - 176
	makeLabel(
		win,
		"SortLabel",
		UDim2.fromOffset(70, 20),
		UDim2.fromOffset(sortX - 74, 84),
		"Sắp xếp:",
		13,
		Color3.fromHex("#9CA3AF"),
		UITheme.Fonts.Secondary,
		Enum.TextXAlignment.Right,
		92
	)

	local sortBtn = GlassPrimitives.CreateGlassButton({
		Parent = win,
		Name = "SortButton",
		Text = SORT_LABELS[bagSort] .. "  ▾",
		Size = UDim2.fromOffset(158, 36),
		Position = UDim2.fromOffset(sortX + 6, 76),
		Preset = "DarkTab",
		TextSize = 13,
		StrokeColor = STROKE,
		HoverScale = 1.04,
		ZIndex = 92,
		OnClick = function()
			if bagSortMenu then
				destroySortMenu()
				return
			end
			local menu = GlassPrimitives.CreateGlassPanel(canvas, {
				Name = "SortMenu",
				Size = UDim2.fromOffset(176, 4 * 34 + 12),
				Position = UDim2.fromOffset(960 + (sortX + 6 - m.W / 2), 540 + (118 - m.H / 2)),
				BackgroundGradient = ColorSequence.new(GLASS_TOP, GLASS_BOTTOM),
				BackgroundTransparency = 0.06,
				CornerRadius = UDim.new(0, 10),
				StrokeColor = STROKE,
				StrokeThickness = 1.2,
				ZIndex = 97,
			})
			bagSortMenu = menu.Frame
			for i, key in ipairs(SORT_ORDER) do
				local row = Instance.new("TextButton")
				row.Name = "Sort" .. key
				row.Size = UDim2.fromOffset(164, 34)
				row.Position = UDim2.fromOffset(6, 6 + (i - 1) * 34)
				row.BackgroundColor3 = Color3.fromHex("#181822")
				row.BackgroundTransparency = 1
				row.Text = ""
				row.AutoButtonColor = false
				row.ZIndex = 98
				row.Parent = menu.Frame
				local lbl = makeLabel(
					row,
					"Label",
					UDim2.new(1, -16, 1, 0),
					UDim2.fromOffset(8, 0),
					SORT_LABELS[key],
					13,
					if key == bagSort then GOLD else Color3.fromHex("#E2E8F0"),
					UITheme.Fonts.Secondary,
					Enum.TextXAlignment.Left,
					99
				)
				row.MouseEnter:Connect(function()
					row.BackgroundTransparency = 0.12
				end)
				row.MouseLeave:Connect(function()
					row.BackgroundTransparency = 1
				end)
				row.Activated:Connect(function()
					bagSort = key
					bagPage = 1
					if refs.bagSortBtn then
						refs.bagSortBtn.SetText(SORT_LABELS[bagSort] .. "  ▾")
					end
					destroySortMenu()
					refreshBag(true)
				end)
				_ = lbl
			end
		end,
	})
	refs.bagSortBtn = sortBtn

	-- Grid
	local gridW = m.W - 48
	local gridH = m.H - 128 - 54
	-- Plain Frame (not a ScrollingFrame): the grid is paginated, and a
	-- ScrollingFrame nested under the scaled canvas swallowed card clicks.
	local grid = Instance.new("Frame")
	grid.Name = "BagGrid"
	grid.Size = UDim2.fromOffset(gridW, gridH)
	grid.Position = UDim2.fromOffset(24, 128)
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.ClipsDescendants = true
	grid.ZIndex = 92
	grid.Parent = win
	refs.bagGrid = grid

	local layout = Instance.new("UIGridLayout")
	layout.Name = "BagGridLayout"
	layout.CellSize = UDim2.fromOffset(m.CellW, m.CellH)
	layout.CellPadding = UDim2.fromOffset(12, 12)
	layout.FillDirectionMaxCells = m.Cols
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = if bp == "Phone" then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left
	layout.Parent = grid
	refs.bagLayout = layout

	refs.bagEmpty = makeLabel(
		win,
		"BagEmpty",
		UDim2.fromOffset(gridW, 30),
		UDim2.fromOffset(24, 128 + gridH / 2 - 15),
		"Không có tướng phù hợp bộ lọc.",
		14,
		Color3.fromHex("#9CA3AF"),
		UITheme.Fonts.Secondary,
		Enum.TextXAlignment.Center,
		93
	)
	refs.bagEmpty.Visible = false

	-- Footer
	makeLabel(
		win,
		"BagFooter",
		UDim2.new(1, -200, 0, 30),
		UDim2.new(0, 100, 1, -40),
		"TIP: Bấm vào Tướng → chọn ô Xanh trên bàn cờ để đặt quân",
		13,
		Color3.fromHex("#9CA3AF"),
		UITheme.Fonts.Secondary,
		Enum.TextXAlignment.Center,
		93
	)

	local prevBtn = GlassPrimitives.CreateGlassButton({
		Parent = win,
		Name = "BagPrev",
		Text = "‹",
		Size = UDim2.fromOffset(38, 30),
		Position = UDim2.new(1, -152, 1, -40),
		Preset = "DarkTab",
		TextSize = 16,
		StrokeColor = STROKE,
		HoverScale = 1.05,
		ZIndex = 93,
		OnClick = function()
			if bagPage > 1 then
				bagPage -= 1
				refreshBag(true)
			end
		end,
	})
	_ = prevBtn

	refs.bagPageLabel = makeLabel(
		win,
		"BagPageLabel",
		UDim2.fromOffset(50, 24),
		UDim2.new(1, -112, 1, -36),
		"1/1",
		12,
		Color3.fromHex("#9CA3AF"),
		UITheme.Fonts.Secondary,
		Enum.TextXAlignment.Center,
		93
	)

	local nextBtn = GlassPrimitives.CreateGlassButton({
		Parent = win,
		Name = "BagNext",
		Text = "›",
		Size = UDim2.fromOffset(38, 30),
		Position = UDim2.new(1, -62, 1, -40),
		Preset = "DarkTab",
		TextSize = 16,
		StrokeColor = STROKE,
		HoverScale = 1.05,
		ZIndex = 93,
		OnClick = function()
			bagPage += 1
			refreshBag(true)
		end,
	})
	_ = nextBtn

	win.Visible = false
	blocker.Visible = false
	root.Visible = false
	bagRenderedKey = ""
end

local function unitStatusInfo(guid: string, unit: any, state: any, count: number, max: number, inSquad: boolean): (string, Color3, string)
	if not inSquad then
		return "CHƯA VÀO ĐỘI", Color3.fromHex("#F59E0B"), "CHƯA VÀO ĐỘI"
	end
	if state and type(state.Placements) == "table" and state.Placements[guid] ~= nil then
		return "ĐANG RA TRẬN", GREEN, "ĐANG RA TRẬN"
	end
	if unit.AssignedMineZone ~= nil then
		return "ĐANG ĐI MỎ", Color3.fromHex("#9CA3AF"), "ĐANG ĐI MỎ"
	end
	if count >= max then
		return "HẾT SLOT", Color3.fromHex("#9CA3AF"), "HẾT SLOT"
	end
	return "BẤM ĐỂ ĐẶT", Color3.fromHex("#7DD3FC"), "BẤM ĐỂ ĐẶT"
end

local function filterUnits(list: { { GUID: string, Unit: any, Def: any, Stats: any } }, filter: string, state: any)
	if filter == "All" then
		return list
	end
	local out = {}
	for _, entry in ipairs(list) do
		if filter == "Deployed" then
			if state and type(state.Placements) == "table" and state.Placements[entry.GUID] ~= nil then
				table.insert(out, entry)
			end
		elseif filter == "Attack" then
			local role = entry.Def.CombatRole
			if role == "Fighter" or role == "Assassin" or role == "Tank" then
				table.insert(out, entry)
			end
		elseif filter == "Support" then
			if entry.Def.CombatRole == "Ranged" then
				table.insert(out, entry)
			end
		end
	end
	return out
end

local function sortUnits(list: { { GUID: string, Unit: any, Def: any, Stats: any } }, sortMode: string)
	local copy = table.clone(list)
	if sortMode == "Potential" then
		table.sort(copy, function(a, b)
			local ra = RARITY_RANK[a.Def.Rarity or "Common"] or 0
			local rb = RARITY_RANK[b.Def.Rarity or "Common"] or 0
			if ra ~= rb then
				return ra > rb
			end
			return (a.Unit.Level or 1) > (b.Unit.Level or 1)
		end)
	elseif sortMode == "Power" then
		local function power(e: any): number
			local s = e.Stats
			if not s then
				return 0
			end
			return s.Damage * 10 + s.MaxHP * 0.45 + s.Speed * 8
		end
		table.sort(copy, function(a, b)
			return power(a) > power(b)
		end)
	elseif sortMode == "Level" then
		table.sort(copy, function(a, b)
			return (a.Unit.Level or 1) > (b.Unit.Level or 1)
		end)
	else
		table.sort(copy, function(a, b)
			return string.lower(a.Def.Name or "") < string.lower(b.Def.Name or "")
		end)
	end
	return copy
end

local function buildUnitCard(parent: Instance, entry: any, order: number, scaleFactor: number, state: any, count: number, max: number)
	local guid = entry.GUID
	local unit = entry.Unit
	local def = entry.Def
	local inSquad = entry.InSquad ~= false
	local rarity = def.Rarity or "Common"
	local raritySpec = AnimeTheme.Colors.Rarity[rarity] or AnimeTheme.Colors.Rarity.Common

	local cell = Instance.new("Frame")
	cell.Name = "BagCell_" .. guid
	cell.BackgroundTransparency = 1
	cell.LayoutOrder = order
	cell.ClipsDescendants = false
	cell.Parent = parent

	local inner = Instance.new("Frame")
	inner.Name = "CardInner"
	inner.Size = UDim2.fromOffset(CARD_W, CARD_H)
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.BackgroundTransparency = 1
	inner.Parent = cell
	local cardScale = Instance.new("UIScale")
	cardScale.Scale = scaleFactor
	cardScale.Parent = inner

	local slot = AnimeTheme.CreateSlotCard(
		inner,
		UDim2.fromOffset(CARD_W, CARD_H),
		UDim2.fromOffset(0, 0),
		raritySpec.Main,
		93,
		nil,
		{
			EnableHoverSnap = false,
			IsRainbow = (rarity == "Mythical" or rarity == "Craft"),
			Iridescent = (rarity == "Secret"),
			PhaseDeg = order * 37,
		}
	)

	local portrait = Instance.new("Frame")
	portrait.Name = "Portrait"
	portrait.Size = UDim2.fromOffset(194, 176)
	portrait.Position = UDim2.fromOffset(2, 2)
	portrait.BackgroundColor3 = Color3.fromHex("#07080C")
	portrait.BorderSizePixel = 0
	portrait.ClipsDescendants = true
	portrait.ZIndex = 94
	portrait.Parent = slot.Root
	local pCorner = Instance.new("UICorner")
	pCorner.CornerRadius = UDim.new(0, 8)
	pCorner.Parent = portrait

	pcall(function()
		PortraitAndIconRenderer.AttachUnitBustPortrait(portrait, unit.UnitId, false)
	end)

	local cover = Instance.new("Frame")
	cover.Name = "CoverGradient"
	cover.Size = UDim2.fromOffset(194, 86)
	cover.Position = UDim2.fromOffset(2, 92)
	cover.BackgroundColor3 = Color3.fromHex("#070910")
	cover.BackgroundTransparency = 0
	cover.BorderSizePixel = 0
	cover.ZIndex = 94
	cover.Parent = slot.Root
	local coverGrad = Instance.new("UIGradient")
	coverGrad.Rotation = 90
	coverGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.15),
	})
	coverGrad.Parent = cover

	local rarityLabel = RARITY_TAG[rarity] or string.upper(string.sub(rarity, 1, 1))
	local _, rarityText = makePill(
		slot.Root,
		"RarityBadge",
		UDim2.fromOffset(46, 22),
		UDim2.fromOffset(8, 8),
		raritySpec.Main,
		0.84,
		raritySpec.Main,
		rarityLabel,
		11,
		raritySpec.Main,
		UITheme.Fonts.Primary,
		95
	)
	rarityText.TextColor3 = raritySpec.Main

	local potential = tostring(unit.Potential or "D")
	local potentialColor = AnimeTheme.Colors.Potential[potential] or AnimeTheme.Colors.Potential.D
	local _, potText = makePill(
		slot.Root,
		"PotentialBadge",
		UDim2.fromOffset(24, 22),
		UDim2.fromOffset(166, 8),
		Color3.fromHex("#0B0D14"),
		0.2,
		potentialColor,
		potential,
		12,
		potentialColor,
		UITheme.Fonts.Primary,
		95
	)
	potText.TextColor3 = potentialColor

	local nameLbl = makeLabel(
		slot.Root,
		"UnitName",
		UDim2.fromOffset(178, 22),
		UDim2.fromOffset(10, 182),
		string.upper(def.Name or "?"),
		15,
		Color3.new(1, 1, 1),
		UITheme.Fonts.Primary,
		Enum.TextXAlignment.Left,
		95
	)
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

	local stars = unit.Stars or 1
	for s = 1, 5 do
		makeLabel(
			slot.Root,
			"Star" .. s,
			UDim2.fromOffset(14, 14),
			UDim2.fromOffset(10 + (s - 1) * 16, 204),
			"★",
			14,
			if s <= stars then GOLD else Color3.fromHex("#3F3F46"),
			UITheme.Fonts.Primary,
			Enum.TextXAlignment.Center,
			95
		)
	end

	local statusText, statusColor = unitStatusInfo(guid, unit, state, count, max, inSquad)
	local _, pillText = makePill(
		slot.Root,
		"StatusPill",
		UDim2.fromOffset(182, 24),
		UDim2.fromOffset(8, 214),
		statusColor,
		0.82,
		statusColor,
		statusText,
		10,
		statusColor,
		UITheme.Fonts.Secondary,
		95
	)
	pillText.TextColor3 = statusColor

	GlassPrimitives.AttachHoverScale(slot.Root, slot.Stroke, 1.05)

	local hit = Instance.new("TextButton")
	hit.Name = "CardHit"
	hit.Size = UDim2.fromScale(1, 1)
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.AutoButtonColor = false
	hit.ZIndex = 96
	hit.Parent = slot.Root

	local isDeployed = state and type(state.Placements) == "table" and state.Placements[guid] ~= nil
	local isMine = unit.AssignedMineZone ~= nil
	local atCap = count >= max

	hit.Activated:Connect(function()
		if not inSquad then
			AnimeTheme.PlayClickSFX("Error")
			UIComponents.ShowToast("Tướng chưa vào đội hình — mở TÚI ĐỒ để xếp đội trước.", "Warning")
			closeBag(true)
			UIComponents.OpenModal("Inventory", "Units")
			return
		end
		if isDeployed then
			UIComponents.ShowToast("Tướng đã ra trận — chọn tướng khác rồi bấm ô xanh để đổi vị trí.", "Info")
			return
		end
		if isMine or atCap then
			UIComponents.ShowToast(string.format("Đã đủ %d tướng ra trận.", max), "Warning")
			AnimeTheme.PlayClickSFX("Error")
			return
		end
		local ctrl = controllersRef.TowerTacticalController
		if not ctrl then
			return
		end
		AnimeTheme.PlayClickSFX("Button")
		-- SelectTrayUnit toggles off when the same GUID is already selected, which
		-- made a second bag click silently clear the pending deployment.
		if not (ctrl.GetSelectedTrayUnitGUID and ctrl.GetSelectedTrayUnitGUID() == guid) then
			ctrl.SelectTrayUnit(guid)
		end
		closeBag(true)
		UIComponents.ShowToast(string.format("Đã chọn %s — bấm ô XANH để đặt.", def.Name or "tướng"), "Info")
	end)

	return cell
end

refreshBag = function(force: boolean?)
	if not bagOpen or not refs.bagGrid then
		return
	end
	local state = currentState
	if not state then
		return
	end
	local profile = UIComponents.GetProfile()
	if not profile then
		return
	end

	local count = deployedCount(state)
	local max = maxDeploy(state)
	local m = bagMetrics()
	local pageSize = bagPageSize(m)

	local entries: { { GUID: string, Unit: any, Def: any, Stats: any, InSquad: boolean? } } = {}
	local squadSet: { [string]: boolean } = {}
	for _, guid in ipairs(profile.ActiveSquad or {}) do
		squadSet[guid] = true
	end
	for guid, unit in pairs(profile.Units) do
		local def = GameConfig.Units[unit.UnitId]
		if def then
			local stats = nil
			local okStats, result = pcall(function()
				return StatCalculator.CalculateUnitFinalStats(unit, profile)
			end)
			if okStats then
				stats = result
			end
			table.insert(entries, {
				GUID = guid,
				Unit = unit,
				Def = def,
				Stats = stats,
				InSquad = squadSet[guid] == true,
			})
		end
	end

	local filtered = sortUnits(filterUnits(entries, bagFilter, state), bagSort)
	local totalPages = math.max(1, math.ceil(#filtered / pageSize))
	if bagPage > totalPages then
		bagPage = totalPages
	end

	local placementSig = ""
	if type(state.Placements) == "table" then
		local placed = {}
		for guid in pairs(state.Placements) do
			table.insert(placed, guid)
		end
		table.sort(placed)
		placementSig = table.concat(placed, ",")
	end

	-- Signature of what each card actually shows. Profile syncs arrive a couple of
	-- times per second; rebuilding the grid on every sync would kill hover tweens
	-- and swallow clicks (the button dies between mouse down and up).
	local dataParts: { string } = {}
	for i = 1, #filtered do
		local e = filtered[i]
		table.insert(
			dataParts,
			string.format(
				"%s:%s:%s:%s",
				e.GUID,
				tostring(e.Unit.Level),
				tostring(e.Unit.Stars),
				tostring(e.Unit.Potential)
			)
		)
	end
	local dataSig = table.concat(dataParts, ",")

	local key = string.format(
		"%s|%s|%d|%d|%d|%d|%s|%s|%s",
		bagFilter,
		bagSort,
		bagPage,
		count,
		max,
		#filtered,
		breakpointName(),
		placementSig,
		dataSig
	)
	if not force and key == bagRenderedKey then
		return
	end
	bagRenderedKey = key

	refs.bagTitle.Text = string.format("TÚI ĐỒ NHÂN VẬT — CHỌN TƯỚNG RA TRẬN (%d/%d)", count, max)
	if refs.bagPageLabel then
		refs.bagPageLabel.Text = string.format("%d/%d", bagPage, totalPages)
	end

	local grid = refs.bagGrid :: Frame
	-- Only clear the cards: the UIGridLayout lives in this frame and would be
	-- destroyed by a blanket clearChildren, leaving every card stacked at 0,0.
	for _, child in ipairs(grid:GetChildren()) do
		if string.sub(child.Name, 1, 8) == "BagCell_" then
			child:Destroy()
		end
	end
	destroySortMenu()

	if #filtered == 0 then
		refs.bagEmpty.Visible = true
		return
	end
	refs.bagEmpty.Visible = false

	local m = bagMetrics()
	local scaleFactor = math.min(m.CellW / CARD_W, m.CellH / CARD_H)
	local startIndex = (bagPage - 1) * pageSize + 1
	local endIndex = math.min(#filtered, startIndex + pageSize - 1)
	for i = startIndex, endIndex do
		local entry = filtered[i]
		local cell = buildUnitCard(grid, entry, i, scaleFactor, state, count, max)
		cell.Size = UDim2.fromOffset(m.CellW, m.CellH)
	end

	-- UIGridLayout owns sizing/placement; extra cards are paged, not scrolled.
end

openBag = function()
	if not modalRoot or not modalCanvas or not refs.bagWindow then
		return
	end
	if bagOpen then
		return
	end
	local state = currentState
	if not state or not state.InTower then
		return
	end
	if tostring(state.Phase) ~= "Placement" then
		UIComponents.ShowToast("Túi tướng chỉ mở trong giai đoạn chuẩn bị.", "Info")
		return
	end
	bagOpen = true
	modalRoot.Visible = true
	UIComponents.HideHoverTooltip()
	refs.bagBlocker.Visible = true
	refs.bagWindow.Visible = true
	modalCanvas.Visible = true

	bagRenderedKey = ""
	bagPage = 1
	refreshBag(true)

	refs.bagBlocker.BackgroundTransparency = 0.95
	TweenService:Create(refs.bagBlocker, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 0.55,
	}):Play()

	refs.bagPop.Scale = 0.90
	TweenService:Create(refs.bagPop, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1.0,
	}):Play()

	UIComponents.SetModalBlurActive(true, 14)
	AnimeTheme.PlayClickSFX("Button")
	setBagBreathing(false)
end

closeBag = function(_restoreBlur: boolean?)
	if not bagOpen then
		return
	end
	bagOpen = false
	destroySortMenu()
	if refs.bagPop and refs.bagWindow then
		TweenService:Create(refs.bagPop, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Scale = 0.94,
		}):Play()
		TweenService:Create(refs.bagBlocker, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			BackgroundTransparency = 1,
		}):Play()
		local token = os.clock()
		task.delay(0.13, function()
			if bagOpen then
				return
			end
			if refs.bagWindow then
				refs.bagWindow.Visible = false
			end
			if refs.bagBlocker then
				refs.bagBlocker.Visible = false
			end
			if modalRoot then
				modalRoot.Visible = false
			end
			if refs.bagPop then
				refs.bagPop.Scale = 1
			end
			if math.abs(os.clock() - token) < 5 then
				setBagBreathing(true)
			end
		end)
	end
	UIComponents.SetModalBlurActive(false)
end

toggleBag = function()
	if bagOpen then
		closeBag(true)
	else
		openBag()
	end
end

setBagBreathing = function(active: boolean)
	local handle = refs.bagButton
	if not handle then
		return
	end
	if bagBreathTween then
		bagBreathTween:Cancel()
		bagBreathTween = nil
	end
	local body = handle.Button:FindFirstChild("SquareBody")
	local stroke = if body then body:FindFirstChildOfClass("UIStroke") else nil
	if not stroke then
		return
	end
	if active then
		stroke.Transparency = 0.12
		bagBreathTween = TweenService:Create(stroke, TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			Transparency = 0.38,
		})
		bagBreathTween:Play()
	else
		stroke.Transparency = 0.12
	end
end

-- ============================================================================
-- LEGACY SUPPRESSION + HOTKEYS
-- ============================================================================
local function suppressLegacyNode(node: Instance)
	if
		node.Name == "TowerPlacementTray"
		or node.Name == "ActiveTowerBar"
		or node.Name == "TowerEventOverlay"
		or node.Name == "TowerChestOverlay"
	then
		if node:IsA("GuiObject") then
			node.Visible = false
			pcall(function()
				local conn
				conn = node:GetPropertyChangedSignal("Visible"):Connect(function()
					if node.Parent and (node :: GuiObject).Visible then
						(node :: GuiObject).Visible = false
					end
				end)
				table.insert(suppressionConns, conn)
			end)
		end
	end
end

local function setupLegacySuppression()
	local layer = hudLayer
	if not layer then
		return
	end
	for _, child in ipairs(layer:GetChildren()) do
		suppressLegacyNode(child)
	end
	table.insert(suppressionConns, layer.ChildAdded:Connect(suppressLegacyNode))

	-- Legacy tower event/chest overlays are parented to the popup layer, not the
	-- HUD layer, so watch both.
	local popupLayer = UIComponents.GetPopupLayer()
	if popupLayer then
		for _, child in ipairs(popupLayer:GetChildren()) do
			suppressLegacyNode(child)
		end
		table.insert(suppressionConns, popupLayer.ChildAdded:Connect(suppressLegacyNode))
	end
end

local function setupHotkeys()
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or UserInputService:GetFocusedTextBox() then
			return
		end
		local state = currentState
		if not state or not state.InTower then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.B then
			toggleBag()
		elseif key == Enum.KeyCode.H then
			showHelpCard()
		elseif key == Enum.KeyCode.T then
			local panel = refs.squadPanel
			if panel then
				local stroke = panel:FindFirstChild("GlassStroke", true)
				if stroke and stroke:IsA("UIStroke") then
					local base = stroke.Color
					TweenService:Create(stroke, TweenInfo.new(0.16), { Color = GOLD, Transparency = 0 }):Play()
					task.delay(0.35, function()
						TweenService:Create(stroke, TweenInfo.new(0.2), { Color = base, Transparency = 0.35 }):Play()
					end)
				end
			end
		elseif key == Enum.KeyCode.Escape and bagOpen then
			closeBag(true)
		end
	end)
end

-- ============================================================================
-- STATE PIPELINE
-- ============================================================================
local function onStateChanged(state: any)
	currentState = state
	syncClock = os.clock()
	syncTimeLeft = if type(state.BattleTimeRemaining) == "number" then state.BattleTimeRemaining else 0

	if bagOpen then
		refreshBag()
	end
	refreshHud()
	updateTimer()

	if state.InTower and not bagOpen then
		setBagBreathing(true)
	end
end

-- ============================================================================
-- MODULE LIFECYCLE
-- ============================================================================
function TowerBattleHUD.Init(controllers: { [string]: any })
	controllersRef = controllers or {}
	UIComponents = controllersRef.UIComponents or require(script.Parent.UIComponents)
	AnimeTheme = controllersRef.AnimeTheme or require(script.Parent.AnimeTheme)
	UITheme = controllersRef.UITheme or require(script.Parent.UITheme)
	AnimeIcons = controllersRef.AnimeIcons or require(script.Parent.AnimeIcons)
	GlassPrimitives = require(script.Parent.InventoryHub.GlassPrimitives)
	PortraitAndIconRenderer = controllersRef.PortraitAndIconRenderer or require(script.Parent.PortraitAndIconRenderer)
	GameConfig = require(ReplicatedStorage.Shared.GameConfig)
	local towerConfigChild = ReplicatedStorage.Shared:FindFirstChild("TowerConfig")
	TowerConfig = nil
	if towerConfigChild then
		local okTowerConfig, required = pcall(require, towerConfigChild)
		if okTowerConfig and type(required) == "table" then
			TowerConfig = required
		end
	end
	StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)
	Remotes = require(ReplicatedStorage.Shared.Remotes)
end

rebuildModal = function()
	if modalRoot then
		modalRoot:Destroy()
		modalRoot = nil
	end
	bagHelpCard = nil
	bagRenderedKey = ""
	buildBagModal()
end

rebuildHud = function()
	closeBag(true)
	bagHelpCard = nil
	if hudRoot then
		hudRoot:Destroy()
		hudRoot = nil
	end
	table.clear(refs)
	squadKey = ""
	buildHud()
	if currentState then
		refreshHud()
	end
end

function TowerBattleHUD.Start()
	if not UIComponents or not AnimeTheme then
		warn("[TowerBattleHUD] Start called before Init; aborting.")
		return
	end

	-- 9.3 no duplicate HUD
	local layer = UIComponents.GetHUDLayer() :: Frame
	local stale = layer:FindFirstChild("TowerBattleHUDRoot")
	if stale then
		stale:Destroy()
	end
	layer:SetAttribute("TowerBattleHUD", true)

	buildHud()
	buildBagModal()
	setupLegacySuppression()
	setupHotkeys()

	-- Responsive breakpoint switching (rebuild only on actual tier change)
	local cam = Workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			local bp = breakpointName()
			if bp ~= lastBreakpoint then
				rebuildHud()
				rebuildModal()
			end
		end)
	end

	-- Throttled timer (5 Hz)
	task.spawn(function()
		while true do
			task.wait(0.2)
			updateTimer()
		end
	end)

	local ctrl = controllersRef.TowerTacticalController
	if ctrl then
		ctrl.OnStateChanged(onStateChanged)
		onStateChanged(ctrl.GetState())
	end

	UIComponents.OnProfileChanged(function()
		if bagOpen then
			refreshBag()
		end
		squadKey = ""
		refreshSquad()
	end)
end

return TowerBattleHUD
