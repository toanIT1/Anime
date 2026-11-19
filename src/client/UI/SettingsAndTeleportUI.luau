--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local UITheme = require(script.Parent.UITheme)
local UIComponents = require(script.Parent.UIComponents)
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)

type DailyTabKey = "Daily" | "UpdateLog"

local SettingsAndTeleportUI = {}

local WORLD_DESCRIPTIONS: { [string]: string } = {
	Lobby = "Central hub for Forge, Evolutions, Trial & Raid portals.",
	DragonBall = "Starter anime world. Defeat Frieza Scout & Frieza Final Form.",
	OnePiece = "High seas adventure. Battle Donquixote Officer & Doflamingo.",
	JujutsuKaisen = "Endgame cursed realm. Challenge Grade-1 Curse & Mahoraga.",
	MiningZone = "Crystal cavern with 4 ore zones to forge & enhance gear.",
}

local WORLD_THEME_COLORS: { [string]: Color3 } = {
	Lobby = Color3.fromRGB(226, 198, 120),
	DragonBall = Color3.fromRGB(56, 182, 112),
	OnePiece = Color3.fromRGB(59, 134, 208),
	JujutsuKaisen = Color3.fromRGB(158, 84, 228),
	MiningZone = Color3.fromRGB(168, 136, 90),
}

local TELEPORT_CARD_BG = Color3.fromRGB(27, 33, 48)
local TELEPORT_DESC_COLOR = Color3.fromRGB(206, 214, 228)
local TELEPORT_UNLOCKED_COLOR = Color3.fromRGB(74, 222, 128)
local TELEPORT_LOCKED_COLOR = Color3.fromRGB(253, 224, 71)
local TELEPORT_GOLD_BORDER = Color3.fromRGB(214, 168, 74)

local MATERIAL_LABELS: { [string]: string } = {
	IronOre = "Iron Ore",
	IronHammer = "Iron Hammer",
	MasterHammer = "Master Hammer",
	ProtectionHammer = "Protect Hammer",
}

local controllersRef: any = nil
local settingsShell: UIComponents.ModalShellHandle? = nil
local teleportShell: UIComponents.ModalShellHandle? = nil
local dailyShell: UIComponents.ModalShellHandle? = nil

local activeDailyTab: DailyTabKey = "Daily"
local initialized = false
local started = false
local requestBusy = false

local dailyTabButtons: { [DailyTabKey]: UIComponents.GlossyButtonHandle } = {}
local dailyTabPages: { [DailyTabKey]: Frame } = {}

-- Settings modal state & widgets
local localSettings: Types.PlayerSettings = {
	BGMVolume = 0.75,
	SFXVolume = 0.75,
	HideOtherUnits = false,
	HideOtherVFX = false,
	HideAuras = false,
	ShowDamageNumbers = true,
}
local toggleButtons: { [string]: UIComponents.GlossyButtonHandle } = {}
local volumeOptionButtons: { [string]: { [number]: UIComponents.GlossyButtonHandle } } = {}
local volumeValueLabels: { [string]: TextLabel } = {}

-- Teleport modal widgets
type TeleportRowHandle = {
	Card: Frame,
	StatusLabel: TextLabel,
	ButtonSlot: Frame,
	Unlocked: boolean?,
}

local teleportScroll: ScrollingFrame? = nil
local teleportRowHandles: { [string]: TeleportRowHandle } = {}

-- Daily & Gifts modal widgets & timer tracking
local lastOnlineSyncClock = os.clock()
local lastOnlineSecondsBase = 0
local onlineCountdownLabels: { [number]: TextLabel } = {}
local onlineClaimButtons: { [number]: UIComponents.GlossyButtonHandle } = {}
local dailyLoginButtons: { [number]: UIComponents.GlossyButtonHandle } = {}

local function normalizeDailyTabKey(raw: string?): DailyTabKey
	if raw == "UpdateLog" or raw == "Updates" then
		return "UpdateLog"
	end
	return "Daily"
end

local function formatCountdown(secondsLeft: number): string
	local clamped = math.max(0, math.floor(secondsLeft))
	local mins = math.floor(clamped / 60)
	local secs = clamped % 60
	return string.format("%02d:%02d", mins, secs)
end

local function formatDurationLabel(totalSeconds: number): string
	local mins = math.floor(totalSeconds / 60)
	return string.format("%dm", mins)
end

local function copySettings(src: Types.PlayerSettings): Types.PlayerSettings
	return {
		BGMVolume = src.BGMVolume,
		SFXVolume = src.SFXVolume,
		HideOtherUnits = src.HideOtherUnits,
		HideOtherVFX = src.HideOtherVFX,
		HideAuras = src.HideAuras,
		ShowDamageNumbers = src.ShowDamageNumbers,
	}
end

local function applyAndPersistSettings(newSettings: Types.PlayerSettings)
	localSettings = copySettings(newSettings)

	if controllersRef and controllersRef.WorldAndVFXController and controllersRef.WorldAndVFXController.ApplySettings then
		controllersRef.WorldAndVFXController.ApplySettings(copySettings(localSettings))
	end

	task.spawn(function()
		local ok, res = pcall(function()
			return Remotes.GetFunction(Remotes.FunctionNames.RetentionAction):InvokeServer({
				Action = "UpdateSettings",
				Settings = localSettings,
			})
		end)
		if not ok then
			UIComponents.ShowToast("Failed to save settings.", "Error")
		elseif type(res) == "table" and res.Success == false and type(res.Message) == "string" then
			UIComponents.ShowToast(res.Message, "Error")
		end
	end)
end

local function refreshSettingsVisuals()
	local boolKeys: { { Key: string, Value: boolean } } = {
		{ Key = "HideOtherUnits", Value = localSettings.HideOtherUnits },
		{ Key = "HideOtherVFX", Value = localSettings.HideOtherVFX },
		{ Key = "HideAuras", Value = localSettings.HideAuras },
		{ Key = "ShowDamageNumbers", Value = localSettings.ShowDamageNumbers },
	}
	for _, entry in ipairs(boolKeys) do
		local btn = toggleButtons[entry.Key]
		if btn then
			if entry.Value then
				btn.SetText("ON")
				btn.SetPreset("Green")
			else
				btn.SetText("OFF")
				btn.SetPreset("Red")
			end
		end
	end

	local volKeys: { { Key: string, Value: number } } = {
		{ Key = "BGMVolume", Value = localSettings.BGMVolume },
		{ Key = "SFXVolume", Value = localSettings.SFXVolume },
	}
	for _, entry in ipairs(volKeys) do
		local pct = math.floor(math.clamp(entry.Value, 0, 1) * 100 + 0.5)
		local lbl = volumeValueLabels[entry.Key]
		if lbl then
			lbl.Text = string.format("%d%%", pct)
		end
		local btnMap = volumeOptionButtons[entry.Key]
		if btnMap then
			for stepPct, stepBtn in pairs(btnMap) do
				if math.abs(pct - stepPct) <= 12 then
					stepBtn.SetPreset("Cyan")
				else
					stepBtn.SetPreset("DarkTab")
				end
			end
		end
	end
end

local function invokeRetentionAction(payload: { [string]: any }, onSuccessMessage: string?, onDone: ((boolean) -> ())?)
	if requestBusy then
		return
	end
	requestBusy = true
	task.spawn(function()
		local ok, res = pcall(function()
			return Remotes.GetFunction(Remotes.FunctionNames.RetentionAction):InvokeServer(payload)
		end)
		requestBusy = false
		if not ok then
			UIComponents.ShowToast("Action failed. Please try again.", "Error")
			if onDone then
				onDone(false)
			end
			return
		end
		local success = false
		if type(res) == "table" then
			if res.Success then
				success = true
				UIComponents.ShowToast(res.Message or onSuccessMessage or "Success!", "Success")
			else
				UIComponents.ShowToast(res.Message or "Unable to complete action.", "Error")
			end
		end
		if onDone then
			onDone(success)
		end
	end)
end

local function invokeWorldAction(remoteName: string, worldId: string)
	if requestBusy then
		return
	end
	requestBusy = true
	task.spawn(function()
		local ok, res = pcall(function()
			return Remotes.GetFunction(remoteName):InvokeServer(worldId)
		end)
		requestBusy = false
		if not ok then
			UIComponents.ShowToast("World request failed.", "Error")
			return
		end
		if type(res) == "table" then
			if res.Success then
				UIComponents.ShowToast(res.Message or "World updated!", "Success")
				if remoteName == Remotes.FunctionNames.TeleportWorld then
					UIComponents.CloseModal("Teleport")
				end
			else
				UIComponents.ShowToast(res.Message or "Action failed.", "Error")
			end
		end
	end)
end

local function buildRewardSummary(reward: { [string]: any }): string
	local parts: { string } = {}
	if type(reward.Gold) == "number" and reward.Gold > 0 then
		table.insert(parts, UIComponents.FormatCompact(reward.Gold) .. " Gold")
	end
	if type(reward.Gems) == "number" and reward.Gems > 0 then
		table.insert(parts, UIComponents.FormatCompact(reward.Gems) .. " Gems")
	end
	if type(reward.ExpEssence) == "number" and reward.ExpEssence > 0 then
		table.insert(parts, tostring(reward.ExpEssence) .. " EXP")
	end
	if type(reward.RaidTickets) == "number" and reward.RaidTickets > 0 then
		table.insert(parts, tostring(reward.RaidTickets) .. " Raid Tkt")
	end
	if type(reward.MaterialId) == "string" and type(reward.MaterialCount) == "number" then
		local matName = MATERIAL_LABELS[reward.MaterialId] or reward.MaterialId
		table.insert(parts, string.format("%dx %s", reward.MaterialCount, matName))
	end
	return table.concat(parts, " + ")
end

local function createCardFrame(
	parent: Instance,
	name: string,
	height: number,
	layoutOrder: number,
	strokeColor: Color3?,
	strokeThickness: number?,
	bgColor: Color3?
): Frame
	local card = Instance.new("Frame")
	card.Name = name
	card.Size = UDim2.new(1, -8, 0, height)
	card.LayoutOrder = layoutOrder
	card.BackgroundColor3 = bgColor or UITheme.Colors.CardSurface
	card.BorderSizePixel = 0
	card.ZIndex = 55
	card.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UITheme.Corners.RowCard
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = strokeColor or UITheme.Colors.RecessedBorder
	stroke.Thickness = strokeThickness or 1.8
	stroke.Parent = card

	return card
end

local function createText(
	parent: Instance,
	text: string,
	size: UDim2,
	pos: UDim2,
	font: Enum.Font,
	textSize: number,
	color: Color3,
	alignX: Enum.TextXAlignment?,
	strokeThickness: number?
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size = size
	lbl.Position = pos
	lbl.BackgroundTransparency = 1
	lbl.Font = font
	lbl.Text = text
	lbl.TextSize = textSize
	lbl.TextColor3 = color
	lbl.TextXAlignment = alignX or Enum.TextXAlignment.Left
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = 56
	lbl.Parent = parent
	if strokeThickness and strokeThickness > 0 then
		UIComponents.ApplyTextStroke(lbl, strokeThickness)
	end
	return lbl
end

local function createIconBox(parent: Instance, iconType: string, sizePx: number, pos: UDim2, borderColor: Color3): Frame
	local box = Instance.new("Frame")
	box.Name = "IconBox"
	box.Size = UDim2.fromOffset(sizePx, sizePx)
	box.Position = pos
	box.AnchorPoint = Vector2.new(0, 0.5)
	box.BackgroundColor3 = UITheme.Colors.RecessedPanel
	box.BorderSizePixel = 0
	box.ZIndex = 56
	box.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = box

	local stroke = Instance.new("UIStroke")
	stroke.Color = borderColor
	stroke.Thickness = 2.0
	stroke.Parent = box

	PortraitAndIconRenderer.Attach3DIcon(box, iconType)
	return box
end

-- ============================================================================
-- MODAL 1: SETTINGS (Lag Optimization Toggles & Volume Bars)
-- ============================================================================
local function buildSettingsContent(container: Frame)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "SettingsScroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = UITheme.WindowGlows.Settings
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ZIndex = 54
	scroll.Parent = container

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = scroll

	local toggleDefs: { { Key: string, Title: string, Desc: string, Icon: string } } = {
		{
			Key = "HideOtherUnits",
			Title = "Hide Other Units",
			Desc = "Hide other players' anime squad models to boost FPS.",
			Icon = "CrossedSwords",
		},
		{
			Key = "HideOtherVFX",
			Title = "Hide Other VFX",
			Desc = "Disable skill particles & explosions from other squads.",
			Icon = "FlameShard",
		},
		{
			Key = "HideAuras",
			Title = "Hide S-Rank Auras",
			Desc = "Hide glowing S-Rank aura clouds above S-Potential units.",
			Icon = "SStarBadge",
		},
		{
			Key = "ShowDamageNumbers",
			Title = "Damage Numbers",
			Desc = "Display floating hit & critical damage numbers in combat.",
			Icon = "GoldStar",
		},
	}

	for idx, def in ipairs(toggleDefs) do
		local card = createCardFrame(scroll, def.Key .. "Card", 60, idx)
		createIconBox(card, def.Icon, 44, UDim2.new(0, 10, 0.5, 0), UITheme.WindowGlows.Settings)

		createText(
			card,
			def.Title,
			UDim2.new(1, -200, 0, 24),
			UDim2.fromOffset(66, 7),
			UITheme.Fonts.Primary,
			20,
			UITheme.Colors.TextWhite,
			Enum.TextXAlignment.Left,
			2.0
		)
		createText(
			card,
			def.Desc,
			UDim2.new(1, -200, 0, 18),
			UDim2.fromOffset(66, 33),
			UITheme.Fonts.Secondary,
			12,
			UITheme.Colors.TextMuted,
			Enum.TextXAlignment.Left,
			0
		)

		local toggleBtn = UIComponents.CreateGlossyButton({
			Parent = card,
			Name = def.Key .. "Toggle",
			Text = "OFF",
			Size = UDim2.fromOffset(108, 38),
			Position = UDim2.new(1, -14, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Preset = "Red",
			TextSize = 18,
			ZIndex = 57,
			OnActivated = function()
				local nextSettings = copySettings(localSettings)
				if def.Key == "HideOtherUnits" then
					nextSettings.HideOtherUnits = not nextSettings.HideOtherUnits
				elseif def.Key == "HideOtherVFX" then
					nextSettings.HideOtherVFX = not nextSettings.HideOtherVFX
				elseif def.Key == "HideAuras" then
					nextSettings.HideAuras = not nextSettings.HideAuras
				elseif def.Key == "ShowDamageNumbers" then
					nextSettings.ShowDamageNumbers = not nextSettings.ShowDamageNumbers
				end
				applyAndPersistSettings(nextSettings)
				refreshSettingsVisuals()
			end,
		})
		toggleButtons[def.Key] = toggleBtn
	end

	local volumeDefs: { { Key: string, Title: string, Icon: string } } = {
		{ Key = "BGMVolume", Title = "BGM Volume", Icon = "MagicBook" },
		{ Key = "SFXVolume", Title = "SFX Volume", Icon = "GearCog" },
	}
	local steps = { 0, 25, 50, 75, 100 }

	for vIdx, vDef in ipairs(volumeDefs) do
		local card = createCardFrame(scroll, vDef.Key .. "Card", 68, #toggleDefs + vIdx)
		createIconBox(card, vDef.Icon, 46, UDim2.new(0, 10, 0.5, 0), UITheme.WindowGlows.Station)

		createText(
			card,
			vDef.Title,
			UDim2.fromOffset(180, 26),
			UDim2.fromOffset(68, 9),
			UITheme.Fonts.Primary,
			20,
			UITheme.Colors.TextWhite,
			Enum.TextXAlignment.Left,
			2.0
		)

		local valLbl = createText(
			card,
			"75%",
			UDim2.fromOffset(70, 22),
			UDim2.fromOffset(68, 37),
			UITheme.Fonts.Primary,
			16,
			UITheme.Colors.ActiveCyanUnderline,
			Enum.TextXAlignment.Left,
			1.8
		)
		volumeValueLabels[vDef.Key] = valLbl

		local stepsHolder = Instance.new("Frame")
		stepsHolder.Name = "VolumeSteps"
		stepsHolder.AnchorPoint = Vector2.new(1, 0.5)
		stepsHolder.Position = UDim2.new(1, -14, 0.5, 0)
		stepsHolder.Size = UDim2.fromOffset(390, 40)
		stepsHolder.BackgroundColor3 = UITheme.Colors.RecessedPanel
		stepsHolder.BorderSizePixel = 0
		stepsHolder.ZIndex = 56
		stepsHolder.Parent = card

		local shCorner = Instance.new("UICorner")
		shCorner.CornerRadius = UITheme.Corners.Pill
		shCorner.Parent = stepsHolder

		local shStroke = Instance.new("UIStroke")
		shStroke.Color = UITheme.Colors.RecessedBorder
		shStroke.Thickness = 1.6
		shStroke.Parent = stepsHolder

		local shLayout = Instance.new("UIListLayout")
		shLayout.FillDirection = Enum.FillDirection.Horizontal
		shLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		shLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		shLayout.Padding = UDim.new(0, 6)
		shLayout.SortOrder = Enum.SortOrder.LayoutOrder
		shLayout.Parent = stepsHolder

		volumeOptionButtons[vDef.Key] = {}
		for sIdx, stepPct in ipairs(steps) do
			local stepBtn = UIComponents.CreateGlossyButton({
				Parent = stepsHolder,
				Name = string.format("Vol_%d", stepPct),
				Text = string.format("%d%%", stepPct),
				Size = UDim2.fromOffset(68, 30),
				LayoutOrder = sIdx,
				CornerRadius = UITheme.Corners.Pill,
				Preset = "DarkTab",
				TextSize = 14,
				ZIndex = 58,
				OnActivated = function()
					local nextSettings = copySettings(localSettings)
					local decimal = stepPct / 100
					if vDef.Key == "BGMVolume" then
						nextSettings.BGMVolume = decimal
					else
						nextSettings.SFXVolume = decimal
					end
					applyAndPersistSettings(nextSettings)
					refreshSettingsVisuals()
				end,
			})
			volumeOptionButtons[vDef.Key][stepPct] = stepBtn
		end
	end

	refreshSettingsVisuals()
end

-- ============================================================================
-- MODAL 2: TELEPORT (5 Worlds + Custom 3D Emblems + RPG Frame)
-- ============================================================================
local EMBLEM_OUTLINE_DARK = Color3.fromRGB(18, 22, 34)
local cachedWorldEmblems: { [string]: Model } = {}

local function makeEmblemPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function makeEmblemWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material or Enum.Material.SmoothPlastic
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Anchored = true
	w.CanCollide = false
	w.Parent = parent
	return w
end

local function makeEmblemSphere(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?
): Part
	local p = makeEmblemPart(parent, name, size, cf, color, material, transparency)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function makeEmblemCylinderZ(
	parent: Instance,
	name: string,
	diameter: number,
	thickness: number,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	return makeEmblemPart(
		parent,
		name,
		Vector3.new(thickness, diameter, diameter),
		cf * CFrame.Angles(0, math.rad(90), 0),
		color,
		material,
		0,
		Enum.PartType.Cylinder
	)
end

local function makeEmblemCylinderY(
	parent: Instance,
	name: string,
	diameter: number,
	height: number,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	return makeEmblemPart(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		cf * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		0,
		Enum.PartType.Cylinder
	)
end

local function addEmblemSpike(
	parent: Instance,
	baseCF: CFrame,
	width: number,
	height: number,
	depth: number,
	color: Color3,
	material: Enum.Material?
)
	makeEmblemWedge(
		parent,
		"SpikeL",
		Vector3.new(depth, height, width * 0.5),
		baseCF * CFrame.new(-width * 0.25, height * 0.5, 0) * CFrame.Angles(0, math.rad(90), 0),
		color,
		material
	)
	makeEmblemWedge(
		parent,
		"SpikeR",
		Vector3.new(depth, height, width * 0.5),
		baseCF * CFrame.new(width * 0.25, height * 0.5, 0) * CFrame.Angles(0, math.rad(-90), 0),
		color,
		material
	)
end

local function addEmblemRing(
	parent: Instance,
	namePrefix: string,
	radius: number,
	tubeThick: number,
	segments: number,
	baseCF: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?
)
	local segLen = 2 * radius * math.sin(math.pi / segments) * 1.16
	for i = 0, segments - 1 do
		local ang = (i / segments) * math.pi * 2
		local segCF = baseCF * CFrame.Angles(0, 0, ang) * CFrame.new(0, radius, 0)
		makeEmblemPart(
			parent,
			namePrefix .. "_" .. tostring(i),
			Vector3.new(segLen, tubeThick, tubeThick),
			segCF,
			color,
			material,
			transparency
		)
	end
end

local function addEmblemStar(
	parent: Instance,
	centerCF: CFrame,
	radius: number,
	thickness: number,
	coreColor: Color3,
	tipColor: Color3,
	outlineColor: Color3?,
	material: Enum.Material?
)
	makeEmblemCylinderZ(parent, "StarCore", radius * 0.92, thickness, centerCF, coreColor, material)
	if outlineColor then
		makeEmblemCylinderZ(
			parent,
			"StarOutline",
			radius * 1.12,
			thickness * 0.65,
			centerCF * CFrame.new(0, 0, thickness * 0.35),
			outlineColor
		)
	end
	for i = 0, 4 do
		local deg = i * 72
		local armCF = centerCF * CFrame.Angles(0, 0, math.rad(deg)) * CFrame.new(0, radius * 0.40, 0)
		addEmblemSpike(parent, armCF, radius * 0.70, radius * 0.96, thickness, tipColor, material)
		if outlineColor then
			addEmblemSpike(
				parent,
				armCF * CFrame.new(0, -0.02, thickness * 0.35),
				radius * 0.88,
				radius * 1.12,
				thickness * 0.60,
				outlineColor
			)
		end
	end
end

local function getWorldEmblemModel(worldId: string): Model
	local cached = cachedWorldEmblems[worldId]
	if cached then
		return cached
	end

	local m = Instance.new("Model")
	m.Name = "WorldEmblem_" .. worldId

	if worldId == "Lobby" then
		-- Winged Golden Nexus Star / Crown Emblem
		local goldBright = Color3.fromRGB(254, 232, 108)
		local goldMid = Color3.fromRGB(245, 178, 36)
		local goldDeep = Color3.fromRGB(192, 118, 22)
		local nexusCyan = Color3.fromRGB(125, 240, 255)

		for _, side in ipairs({ -1, 1 }) do
			for i = 0, 2 do
				local wCF = CFrame.new((1.12 - i * 0.10) * side, 0.28 - i * 0.40, 0.28 + i * 0.02)
					* CFrame.Angles(0, 0, math.rad((22 - i * 16) * side))
				local len = 1.44 - i * 0.20
				local col = if i == 0 then goldBright elseif i == 1 then goldMid else goldDeep
				makeEmblemPart(m, "WingBack_" .. tostring(i), Vector3.new(len + 0.12, 0.42, 0.20), wCF * CFrame.new(0, 0, 0.10), EMBLEM_OUTLINE_DARK)
				makeEmblemPart(m, "Wing_" .. tostring(i), Vector3.new(len, 0.32, 0.22), wCF, col)
			end
		end

		-- Royal Crown Crest cleanly crowning above the star
		makeEmblemPart(m, "CrownBand", Vector3.new(1.14, 0.24, 0.28), CFrame.new(0, 1.06, -0.08), goldMid)
		addEmblemSpike(m, CFrame.new(0, 1.14, -0.08), 0.44, 0.52, 0.24, goldBright)
		addEmblemSpike(m, CFrame.new(0.40, 1.10, -0.06) * CFrame.Angles(0, 0, math.rad(-18)), 0.34, 0.40, 0.22, goldBright)
		addEmblemSpike(m, CFrame.new(-0.40, 1.10, -0.06) * CFrame.Angles(0, 0, math.rad(18)), 0.34, 0.40, 0.22, goldBright)
		makeEmblemPart(m, "CrownJewel", Vector3.new(0.22, 0.22, 0.18), CFrame.new(0, 1.06, -0.22) * CFrame.Angles(0, 0, math.rad(45)), nexusCyan, Enum.Material.Neon)

		-- Central Radiant Star & Nexus Gem
		addEmblemStar(m, CFrame.new(0, -0.22, -0.06), 0.86, 0.42, goldBright, goldMid, EMBLEM_OUTLINE_DARK, Enum.Material.SmoothPlastic)
		makeEmblemPart(
			m,
			"NexusGem",
			Vector3.new(0.48, 0.48, 0.24),
			CFrame.new(0, -0.22, -0.32) * CFrame.Angles(0, 0, math.rad(45)),
			nexusCyan,
			Enum.Material.Neon
		)
	elseif worldId == "DragonBall" then
		-- 4-Star Dragon Ball + Warm Aura Ring
		local amberGlow = Color3.fromRGB(255, 158, 24)
		local starRed = Color3.fromRGB(232, 26, 36)
		local auraGold = Color3.fromRGB(253, 224, 71)
		local radius = 1.24

		makeEmblemCylinderZ(m, "OrbOutline", 2.66, 0.20, CFrame.new(0, 0, 0.48), Color3.fromRGB(48, 22, 8))
		makeEmblemSphere(m, "DragonOrb", Vector3.new(radius * 2, radius * 2, radius * 2), CFrame.new(0, 0, 0), amberGlow)
		makeEmblemSphere(
			m,
			"OrbHighlight",
			Vector3.new(0.42, 0.64, 0.22),
			CFrame.new(0.72, 0.64, -0.84) * CFrame.Angles(0, 0, math.rad(-26)),
			Color3.fromRGB(255, 244, 184),
			Enum.Material.Neon,
			0.18
		)

		-- 4 Red Star Pips arranged in a crisp diamond cluster on front face
		local starOffsets = {
			Vector2.new(0, 0.46),
			Vector2.new(0.46, 0),
			Vector2.new(-0.46, 0),
			Vector2.new(0, -0.46),
		}
		for _, off in ipairs(starOffsets) do
			local zFront = -math.sqrt(math.max(0.1, radius * radius - off.X * off.X - off.Y * off.Y))
			local pos = Vector3.new(off.X, off.Y, zFront).Unit * (radius - 0.02)
			local pipCF = CFrame.lookAt(pos, pos * 2)
			addEmblemStar(m, pipCF, 0.20, 0.11, starRed, starRed, nil, Enum.Material.Neon)
		end

		-- Warm Orbital Aura Ring
		local ringCF = CFrame.Angles(math.rad(68), math.rad(14), math.rad(-16))
		addEmblemRing(m, "AuraRing", 1.74, 0.11, 16, ringCF, auraGold, Enum.Material.Neon, 0.22)
	elseif worldId == "OnePiece" then
		-- Pirate Straw Hat & Crossed Cutlasses
		local steelBlade = Color3.fromRGB(228, 236, 248)
		local steelFuller = Color3.fromRGB(118, 134, 158)
		local goldGuard = Color3.fromRGB(246, 198, 62)
		local gripWood = Color3.fromRGB(102, 56, 30)

		for idx, ang in ipairs({ 40, -40 }) do
			local zOff = if idx == 1 then 0.56 else 0.72
			local sCF = CFrame.new(0, -0.04, zOff) * CFrame.Angles(0, 0, math.rad(ang))
			makeEmblemPart(m, "CutlassBlade_" .. tostring(idx), Vector3.new(0.40, 2.18, 0.12), sCF * CFrame.new(0, 0.44, 0), steelBlade)
			makeEmblemPart(m, "CutlassFuller_" .. tostring(idx), Vector3.new(0.12, 1.92, 0.14), sCF * CFrame.new(0, 0.38, 0), steelFuller)
			addEmblemSpike(m, sCF * CFrame.new(0, 1.50, 0), 0.40, 0.52, 0.12, steelBlade)
			makeEmblemPart(m, "CutlassGuard_" .. tostring(idx), Vector3.new(1.02, 0.18, 0.22), sCF * CFrame.new(0, -0.66, 0), goldGuard)
			makeEmblemPart(m, "CutlassGrip_" .. tostring(idx), Vector3.new(0.20, 0.66, 0.18), sCF * CFrame.new(0, -1.04, 0), gripWood)
			makeEmblemSphere(m, "CutlassPommel_" .. tostring(idx), Vector3.new(0.30, 0.30, 0.30), sCF * CFrame.new(0, -1.42, 0), goldGuard)
		end

		local hatCF = CFrame.new(0, -0.10, -0.22) * CFrame.Angles(math.rad(-20), math.rad(-10), math.rad(6))
		makeEmblemCylinderY(m, "BrimShadow", 2.86, 0.10, hatCF * CFrame.new(0, -0.05, 0), Color3.fromRGB(168, 114, 24))
		makeEmblemCylinderY(m, "StrawBrim", 2.74, 0.16, hatCF, Color3.fromRGB(248, 208, 84))
		makeEmblemSphere(m, "StrawDome", Vector3.new(1.56, 0.96, 1.56), hatCF * CFrame.new(0, 0.44, 0), Color3.fromRGB(252, 218, 102))
		makeEmblemCylinderY(m, "CrimsonBand", 1.58, 0.30, hatCF * CFrame.new(0, 0.22, 0), Color3.fromRGB(218, 34, 44))
		makeEmblemCylinderY(m, "CrownWeave", 1.26, 0.14, hatCF * CFrame.new(0, 0.78, 0), Color3.fromRGB(238, 192, 68))
	elseif worldId == "JujutsuKaisen" then
		-- Cursed Six-Eyes / Crimson Sukuna Seal Core
		local obsidianCore = Color3.fromRGB(20, 12, 36)
		local cursedViolet = Color3.fromRGB(168, 85, 247)
		local cursedCrimson = Color3.fromRGB(238, 42, 74)
		local sixEyeGlow = Color3.fromRGB(208, 118, 255)

		makeEmblemSphere(m, "CursedOrb", Vector3.new(2.04, 2.04, 2.04), CFrame.new(0, 0, 0), obsidianCore)
		makeEmblemSphere(m, "CursedAuraShell", Vector3.new(2.24, 2.24, 2.24), CFrame.new(0, 0, 0.18), Color3.fromRGB(118, 46, 224), Enum.Material.Neon, 0.56)

		-- Glowing Cursed Seal Rings & 8 Radial Seal Spikes
		addEmblemRing(m, "CursedRingOuter", 1.48, 0.13, 16, CFrame.new(0, 0, 0.20), cursedViolet, Enum.Material.Neon, 0.05)
		addEmblemRing(
			m,
			"CursedRingTilted",
			1.60,
			0.08,
			14,
			CFrame.new(0, 0, 0.18) * CFrame.Angles(math.rad(28), math.rad(22), 0),
			cursedCrimson,
			Enum.Material.Neon,
			0.14
		)
		for i = 0, 7 do
			local deg = i * 45
			local spikeCol = if i % 2 == 0 then cursedCrimson else cursedViolet
			local spCF = CFrame.new(0, 0, 0.20) * CFrame.Angles(0, 0, math.rad(deg)) * CFrame.new(0, 1.44, 0)
			addEmblemSpike(m, spCF, 0.28, 0.50, 0.12, spikeCol, Enum.Material.Neon)
		end

		-- Cross-Slit Six-Eyes / Sukuna Seal on front face
		makeEmblemCylinderZ(m, "SixEyeIris", 0.98, 0.14, CFrame.new(0, 0, -1.04), sixEyeGlow, Enum.Material.Neon)
		makeEmblemCylinderZ(m, "SukunaEyeRing", 0.62, 0.14, CFrame.new(0, 0, -1.06), cursedCrimson, Enum.Material.Neon)
		makeEmblemPart(m, "EyeCrossSeal", Vector3.new(1.44, 0.11, 0.14), CFrame.new(0, 0, -1.08), cursedCrimson, Enum.Material.Neon)
		makeEmblemPart(m, "EyeVerticalSlit", Vector3.new(0.16, 0.86, 0.14), CFrame.new(0, 0, -1.10), Color3.fromRGB(10, 8, 16))
		for _, sx in ipairs({ -1, 1 }) do
			for _, sy in ipairs({ -1, 1 }) do
				makeEmblemPart(
					m,
					"SukunaMark",
					Vector3.new(0.40, 0.10, 0.12),
					CFrame.new(0.48 * sx, 0.56 * sy, -0.74) * CFrame.Angles(0, 0, math.rad(30 * sx * sy)),
					cursedCrimson,
					Enum.Material.Neon
				)
			end
		end
	end

	cachedWorldEmblems[worldId] = m
	return m
end

local function attachWorldEmblem(targetFrame: GuiObject, worldId: string)
	if worldId == "MiningZone" then
		PortraitAndIconRenderer.Attach3DIcon(targetFrame, "GoldPickaxe")
		return
	end

	local vf = Instance.new("ViewportFrame")
	vf.Name = "WorldEmblem_" .. worldId
	vf.AnchorPoint = Vector2.new(0.5, 0.5)
	vf.Position = UDim2.fromScale(0.5, 0.5)
	vf.Size = UDim2.fromScale(1, 1)
	vf.BackgroundTransparency = 1
	vf.BorderSizePixel = 0
	vf.ImageColor3 = Color3.fromRGB(255, 255, 255)
	vf.ImageTransparency = 0
	vf.Ambient = Color3.fromRGB(186, 194, 214)
	vf.LightColor = Color3.fromRGB(255, 250, 236)
	vf.LightDirection = Vector3.new(-0.34, -0.46, 0.82)
	vf.ZIndex = targetFrame.ZIndex
	vf.Parent = targetFrame

	local model = getWorldEmblemModel(worldId):Clone()
	model.Parent = vf

	local bbCF, bbSize = model:GetBoundingBox()
	local centerPos = bbCF.Position
	local maxSpan = math.max(bbSize.X, bbSize.Y, 2.2)
	local halfFovRad = math.rad(15)
	local camDist = (maxSpan * 0.5 / math.tan(halfFovRad)) * 1.14 + (bbSize.Z * 0.5)

	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(
		centerPos + Vector3.new(-0.08 * camDist, 0.06 * camDist, -camDist),
		centerPos
	)
	cam.Parent = vf
	vf.CurrentCamera = cam
end

local function createTeleportIconBox(parent: Instance, worldId: string, borderColor: Color3): Frame
	local box = Instance.new("Frame")
	box.Name = "IconBox"
	box.Size = UDim2.fromOffset(56, 56)
	box.Position = UDim2.new(0, 12, 0.5, 0)
	box.AnchorPoint = Vector2.new(0, 0.5)
	box.BackgroundColor3 = TELEPORT_CARD_BG
	box.BorderSizePixel = 0
	box.ZIndex = 56
	box.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = box

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = borderColor
	stroke.Thickness = 2.2
	stroke.Parent = box

	local viewportHolder = Instance.new("Frame")
	viewportHolder.Name = "EmblemHolder"
	viewportHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	viewportHolder.Position = UDim2.fromScale(0.5, 0.5)
	viewportHolder.Size = UDim2.new(1, -4, 1, -4)
	viewportHolder.BackgroundTransparency = 1
	viewportHolder.ZIndex = 57
	viewportHolder.Parent = box

	attachWorldEmblem(viewportHolder, worldId)
	return box
end

local function enhanceRpgBevelButton(handle: UIComponents.GlossyButtonHandle, isGreen: boolean)
	local btn = handle.Button
	handle.OuterStroke.Thickness = 2.4

	local topGloss = btn:FindFirstChild("GlossHighlight")
	if topGloss and topGloss:IsA("Frame") then
		topGloss.BackgroundTransparency = 0.80
		topGloss.Size = UDim2.new(1, -8, 0.42, 0)
		topGloss.Position = UDim2.new(0.5, 0, 0, 2)
	end

	local bottomLip = Instance.new("Frame")
	bottomLip.Name = "BevelBottomLip"
	bottomLip.AnchorPoint = Vector2.new(0.5, 1)
	bottomLip.Position = UDim2.new(0.5, 0, 1, -1)
	bottomLip.Size = UDim2.new(1, -4, 0, 5)
	bottomLip.BackgroundColor3 = if isGreen then Color3.fromRGB(12, 82, 38) else Color3.fromRGB(146, 72, 4)
	bottomLip.BackgroundTransparency = 0.22
	bottomLip.BorderSizePixel = 0
	bottomLip.ZIndex = btn.ZIndex + 1
	bottomLip.Parent = btn

	local lipCorner = Instance.new("UICorner")
	lipCorner.CornerRadius = UDim.new(0, 8)
	lipCorner.Parent = bottomLip

	local innerRim = Instance.new("Frame")
	innerRim.Name = "BevelInnerHighlight"
	innerRim.AnchorPoint = Vector2.new(0.5, 0.5)
	innerRim.Position = UDim2.fromScale(0.5, 0.5)
	innerRim.Size = UDim2.new(1, -4, 1, -4)
	innerRim.BackgroundTransparency = 1
	innerRim.ZIndex = btn.ZIndex + 1
	innerRim.Parent = btn

	local rimCorner = Instance.new("UICorner")
	rimCorner.CornerRadius = UDim.new(0, 8)
	rimCorner.Parent = innerRim

	local rimStroke = Instance.new("UIStroke")
	rimStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rimStroke.Color = if isGreen then Color3.fromRGB(167, 243, 208) else Color3.fromRGB(254, 240, 138)
	rimStroke.Thickness = 1.3
	rimStroke.Transparency = 0.46
	rimStroke.Parent = innerRim
end

local function styleTeleportModalShell(shell: UIComponents.ModalShellHandle)
	-- 1. Hide neon cyan OuterGlowHalo frames on RootWrapper
	for _, child in ipairs(shell.RootWrapper:GetChildren()) do
		if string.sub(child.Name, 1, 13) == "OuterGlowHalo" and child:IsA("Frame") then
			child.Visible = false
			for _, sub in ipairs(child:GetChildren()) do
				if sub:IsA("UIStroke") then
					sub.Transparency = 1
				end
			end
		end
	end

	-- 2. Outer frame warm RPG Gold/Bronze stroke + recessed inner double-frame border
	local outerStroke = shell.ModalBody:FindFirstChild("OuterGlowStroke")
	if outerStroke and outerStroke:IsA("UIStroke") then
		outerStroke.Color = TELEPORT_GOLD_BORDER
		outerStroke.Thickness = 3.2
	end

	local innerBorder = Instance.new("Frame")
	innerBorder.Name = "TeleportInnerBorder"
	innerBorder.AnchorPoint = Vector2.new(0.5, 0.5)
	innerBorder.Position = UDim2.fromScale(0.5, 0.5)
	innerBorder.Size = UDim2.new(1, -10, 1, -10)
	innerBorder.BackgroundTransparency = 1
	innerBorder.ZIndex = 51
	innerBorder.Parent = shell.ModalBody

	local innerCorner = Instance.new("UICorner")
	innerCorner.CornerRadius = UDim.new(0, 13)
	innerCorner.Parent = innerBorder

	local innerStroke = Instance.new("UIStroke")
	innerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	innerStroke.Color = Color3.fromRGB(98, 76, 42)
	innerStroke.Thickness = 2.2
	innerStroke.Transparency = 0.15
	innerStroke.Parent = innerBorder

	-- 3. Top Header Plaque: warm burnt-orange / rust-crimson rectangular RPG plaque
	local headerBadge = shell.TitleLabel.Parent
	if headerBadge and headerBadge:IsA("Frame") then
		headerBadge.Size = UDim2.fromOffset(310, 48)
		headerBadge.Position = UDim2.new(0.5, 0, 0, 2)
		headerBadge.ZIndex = 61

		local hCorner = headerBadge:FindFirstChildOfClass("UICorner")
		if hCorner then
			hCorner.CornerRadius = UDim.new(0, 8)
		end

		local hGrad = headerBadge:FindFirstChildOfClass("UIGradient")
		if hGrad then
			hGrad.Rotation = 90
			hGrad.Color = ColorSequence.new(Color3.fromRGB(186, 68, 32), Color3.fromRGB(136, 44, 18))
		end

		local hStroke = headerBadge:FindFirstChildOfClass("UIStroke")
		if hStroke then
			hStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			hStroke.Color = Color3.fromRGB(232, 182, 82)
			hStroke.Thickness = 2.6
		end
	end

	shell.TitleLabel.Text = "WORLD TELEPORT"
	shell.TitleLabel.TextColor3 = UITheme.Colors.TextWhite
	shell.TitleLabel.TextSize = 27
	shell.TitleLabel.ZIndex = 62
	UIComponents.ApplyTextStroke(shell.TitleLabel, 3.0, Color3.fromRGB(24, 12, 8))

	-- 4. Top-Right Close Button: sleek rounded-square crimson RPG X button
	local closeBtn = shell.CloseButton
	closeBtn.Size = UDim2.fromOffset(44, 44)
	closeBtn.Position = UDim2.new(1, -10, 0, 10)
	closeBtn.ZIndex = 65

	local cCorner = closeBtn:FindFirstChildOfClass("UICorner")
	if cCorner then
		cCorner.CornerRadius = UDim.new(0, 10)
	end

	local cGrad = closeBtn:FindFirstChildOfClass("UIGradient")
	if cGrad then
		cGrad.Rotation = 90
		cGrad.Color = ColorSequence.new(Color3.fromRGB(228, 58, 58), Color3.fromRGB(158, 22, 26))
	end

	local cStroke = closeBtn:FindFirstChildOfClass("UIStroke")
	if cStroke then
		cStroke.Color = Color3.fromRGB(26, 16, 20)
		cStroke.Thickness = 2.4
	end

	local innerRing = closeBtn:FindFirstChild("InnerHighlightRing")
	if innerRing and innerRing:IsA("Frame") then
		innerRing.ZIndex = 66
		local rCorner = innerRing:FindFirstChildOfClass("UICorner")
		if rCorner then
			rCorner.CornerRadius = UDim.new(0, 8)
		end
		local rStroke = innerRing:FindFirstChildOfClass("UIStroke")
		if rStroke then
			rStroke.Color = Color3.fromRGB(252, 165, 165)
			rStroke.Transparency = 0.34
		end
	end

	local topGloss = closeBtn:FindFirstChild("TopGloss")
	if topGloss and topGloss:IsA("Frame") then
		topGloss.ZIndex = 66
		topGloss.Position = UDim2.new(0.5, 0, 0, 3)
		topGloss.Size = UDim2.new(0.82, 0, 0.36, 0)
		topGloss.BackgroundTransparency = 0.80
		local gCorner = topGloss:FindFirstChildOfClass("UICorner")
		if gCorner then
			gCorner.CornerRadius = UDim.new(0, 7)
		end
	end

	local xGlyph = closeBtn:FindFirstChild("XGlyph")
	if xGlyph and xGlyph:IsA("TextLabel") then
		xGlyph.TextSize = 23
		xGlyph.ZIndex = 67
	end
end

local function rebuildTeleportTab(profile: Types.PlayerProfileData?)
	local scroll = teleportScroll
	if not scroll then
		return
	end

	for idx, worldId in ipairs(GameConfig.WorldOrder) do
		local worldDef = GameConfig.Worlds[worldId]
		if worldDef then
			local unlocked = false
			if profile and profile.UnlockedWorlds then
				unlocked = profile.UnlockedWorlds[worldId] == true
			end
			if worldDef.UnlockGold == 0 then
				unlocked = true
			end

			local row = teleportRowHandles[worldId]
			if not row or row.Card.Parent ~= scroll then
				local themeColor = WORLD_THEME_COLORS[worldId] or worldDef.Color or TELEPORT_GOLD_BORDER
				local card = createCardFrame(scroll, worldId .. "WorldCard", 78, idx, themeColor, 2.6, TELEPORT_CARD_BG)
				createTeleportIconBox(card, worldId, themeColor)

				createText(
					card,
					worldDef.DisplayName,
					UDim2.new(1, -264, 0, 26),
					UDim2.fromOffset(82, 7),
					UITheme.Fonts.Primary,
					22,
					UITheme.Colors.TextWhite,
					Enum.TextXAlignment.Left,
					2.2
				)

				createText(
					card,
					WORLD_DESCRIPTIONS[worldId] or "",
					UDim2.new(1, -264, 0, 18),
					UDim2.fromOffset(82, 34),
					UITheme.Fonts.Secondary,
					13,
					TELEPORT_DESC_COLOR,
					Enum.TextXAlignment.Left,
					0
				)

				local statusLabel = createText(
					card,
					"",
					UDim2.new(1, -264, 0, 16),
					UDim2.fromOffset(82, 54),
					UITheme.Fonts.Secondary,
					12,
					TELEPORT_UNLOCKED_COLOR,
					Enum.TextXAlignment.Left,
					1.2
				)

				local buttonSlot = Instance.new("Frame")
				buttonSlot.Name = "ActionButtonSlot"
				buttonSlot.Size = UDim2.fromOffset(154, 44)
				buttonSlot.Position = UDim2.new(1, -14, 0.5, 0)
				buttonSlot.AnchorPoint = Vector2.new(1, 0.5)
				buttonSlot.BackgroundTransparency = 1
				buttonSlot.ZIndex = 57
				buttonSlot.Parent = card

				row = {
					Card = card,
					StatusLabel = statusLabel,
					ButtonSlot = buttonSlot,
					Unlocked = nil,
				}
				teleportRowHandles[worldId] = row
			end

			if row and row.Unlocked ~= unlocked then
				row.Unlocked = unlocked
				local badgeText = if unlocked
					then "UNLOCKED"
					else string.format("LOCKED (%s Gold)", UIComponents.FormatCompact(worldDef.UnlockGold))
				row.StatusLabel.Text = badgeText
				row.StatusLabel.TextColor3 = if unlocked then TELEPORT_UNLOCKED_COLOR else TELEPORT_LOCKED_COLOR

				for _, oldChild in ipairs(row.ButtonSlot:GetChildren()) do
					oldChild:Destroy()
				end

				if unlocked then
					local tpBtn = UIComponents.CreateGlossyButton({
						Parent = row.ButtonSlot,
						Name = "TeleportBtn",
						Text = "TELEPORT",
						Size = UDim2.fromOffset(154, 44),
						Position = UDim2.fromScale(0.5, 0.5),
						AnchorPoint = Vector2.new(0.5, 0.5),
						Preset = "Green",
						TextSize = 18,
						ZIndex = 57,
						OnActivated = function()
							invokeWorldAction(Remotes.FunctionNames.TeleportWorld, worldId)
						end,
					})
					enhanceRpgBevelButton(tpBtn, true)
				else
					local unlockLabel = string.format("UNLOCK (%s)", UIComponents.FormatCompact(worldDef.UnlockGold))
					local unlockBtn = UIComponents.CreateGlossyButton({
						Parent = row.ButtonSlot,
						Name = "UnlockBtn",
						Text = unlockLabel,
						Size = UDim2.fromOffset(154, 44),
						Position = UDim2.fromScale(0.5, 0.5),
						AnchorPoint = Vector2.new(0.5, 0.5),
						Preset = "Gold",
						TextSize = 16,
						ZIndex = 57,
						OnActivated = function()
							invokeWorldAction(Remotes.FunctionNames.UnlockWorld, worldId)
						end,
					})
					enhanceRpgBevelButton(unlockBtn, false)
				end
			end
		end
	end
end

local function buildTeleportContent(container: Frame)
	teleportRowHandles = {}

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "TeleportScroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = TELEPORT_GOLD_BORDER
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ZIndex = 54
	scroll.Parent = container

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = scroll

	teleportScroll = scroll
	rebuildTeleportTab(UIComponents.GetProfile())
end

-- ============================================================================
-- MODAL 3: DAILY & UPDATES (Daily Login, Online Gifts, Codes, Group, Update Log)
-- ============================================================================
local function refreshDailyTimersAndButtons(profile: Types.PlayerProfileData?)
	if not profile or not profile.DailyTracking then
		return
	end
	local tracking = profile.DailyTracking
	local currentOnlineSec = lastOnlineSecondsBase + math.max(0, math.floor(os.clock() - lastOnlineSyncClock))

	for i, milestone in ipairs(GameConfig.Retention.OnlineMilestones) do
		local claimed = tracking.ClaimedOnlineRewardsToday and tracking.ClaimedOnlineRewardsToday[i] == true
		local remaining = milestone.Seconds - currentOnlineSec
		local timerLbl = onlineCountdownLabels[i]
		local btn = onlineClaimButtons[i]

		if claimed then
			if timerLbl then
				timerLbl.Text = "CLAIMED"
				timerLbl.TextColor3 = UITheme.Colors.StatHPEnd
			end
			if btn then
				btn.SetText("CLAIMED")
				btn.SetEnabled(false)
			end
		elseif remaining <= 0 then
			if timerLbl then
				timerLbl.Text = "READY!"
				timerLbl.TextColor3 = UITheme.Colors.TextGold
			end
			if btn then
				btn.SetText("CLAIM")
				btn.SetPreset("Green")
				btn.SetEnabled(true)
			end
		else
			if timerLbl then
				timerLbl.Text = formatCountdown(remaining)
				timerLbl.TextColor3 = UITheme.Colors.TextMuted
			end
			if btn then
				btn.SetText(formatCountdown(remaining))
				btn.SetEnabled(false)
			end
		end
	end

	local streak = tracking.LoginStreak or 0
	local claimedToday = tracking.ClaimedDailyLoginToday == true
	local nextDay = (streak % 7) + 1
	if claimedToday and streak > 0 then
		nextDay = ((streak - 1) % 7) + 1
	end

	for day = 1, 7 do
		local btn = dailyLoginButtons[day]
		if btn then
			if claimedToday then
				if day <= ((streak - 1) % 7) + 1 and streak > 0 then
					btn.SetText("CLAIMED")
					btn.SetEnabled(false)
				else
					btn.SetText("LOCKED")
					btn.SetEnabled(false)
				end
			else
				if day < nextDay then
					btn.SetText("CLAIMED")
					btn.SetEnabled(false)
				elseif day == nextDay then
					btn.SetText("CLAIM")
					btn.SetPreset("Green")
					btn.SetEnabled(true)
				else
					btn.SetText("LOCKED")
					btn.SetEnabled(false)
				end
			end
		end
	end
end

local function buildDailyTab(page: Frame)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "DailyScroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = UITheme.WindowGlows.Achievements
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ZIndex = 54
	scroll.Parent = page

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 4)
	pad.Parent = scroll

	-- Section 1: 7-Day Daily Login
	local dailyHeader = createText(
		scroll,
		"7-DAY DAILY LOGIN",
		UDim2.new(1, -8, 0, 24),
		UDim2.fromOffset(0, 0),
		UITheme.Fonts.Primary,
		20,
		UITheme.Colors.TextGold,
		Enum.TextXAlignment.Left,
		2.0
	)
	dailyHeader.LayoutOrder = 1

	local dailyGridContainer = Instance.new("Frame")
	dailyGridContainer.Name = "DailyGridContainer"
	dailyGridContainer.Size = UDim2.new(1, -8, 0, 0)
	dailyGridContainer.AutomaticSize = Enum.AutomaticSize.Y
	dailyGridContainer.LayoutOrder = 2
	dailyGridContainer.BackgroundTransparency = 1
	dailyGridContainer.ZIndex = 54
	dailyGridContainer.Parent = scroll

	local dailyGridLayout = Instance.new("UIGridLayout")
	dailyGridLayout.CellSize = UDim2.fromOffset(96, 134)
	dailyGridLayout.CellPadding = UDim2.fromOffset(7, 8)
	dailyGridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	dailyGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dailyGridLayout.Parent = dailyGridContainer

	for day = 1, 7 do
		local rewardDef = GameConfig.Retention.DailyLoginRewards[day]
		local dayCard = Instance.new("Frame")
		dayCard.Name = "Day" .. tostring(day)
		dayCard.LayoutOrder = day
		dayCard.BackgroundColor3 = UITheme.Colors.CardSurface
		dayCard.BorderSizePixel = 0
		dayCard.ZIndex = 55
		dayCard.Parent = dailyGridContainer

		local dc = Instance.new("UICorner")
		dc.CornerRadius = UITheme.Corners.UnitCard
		dc.Parent = dayCard

		local ds = Instance.new("UIStroke")
		ds.Color = if day == 7 then UITheme.WindowGlows.Achievements else UITheme.Colors.RecessedBorder
		ds.Thickness = if day == 7 then 2.2 else 1.6
		ds.Parent = dayCard

		createText(
			dayCard,
			"DAY " .. tostring(day),
			UDim2.new(1, -6, 0, 20),
			UDim2.fromOffset(3, 5),
			UITheme.Fonts.Primary,
			15,
			UITheme.Colors.TextGold,
			Enum.TextXAlignment.Center,
			1.8
		)

		local iconHolder = Instance.new("Frame")
		iconHolder.AnchorPoint = Vector2.new(0.5, 0)
		iconHolder.Position = UDim2.new(0.5, 0, 0, 26)
		iconHolder.Size = UDim2.fromOffset(38, 38)
		iconHolder.BackgroundTransparency = 1
		iconHolder.ZIndex = 56
		iconHolder.Parent = dayCard
		PortraitAndIconRenderer.Attach3DIcon(iconHolder, if day == 7 then "GoldTrophy" else "GoldCoin")

		local rewardText = createText(
			dayCard,
			if rewardDef then buildRewardSummary(rewardDef) else "",
			UDim2.new(1, -8, 0, 32),
			UDim2.fromOffset(4, 64),
			UITheme.Fonts.Secondary,
			11,
			UITheme.Colors.TextWhite,
			Enum.TextXAlignment.Center,
			1.2
		)
		rewardText.TextWrapped = true
		rewardText.TextTruncate = Enum.TextTruncate.None

		local claimBtn = UIComponents.CreateGlossyButton({
			Parent = dayCard,
			Name = "ClaimDay" .. tostring(day),
			Text = "CLAIM",
			Size = UDim2.new(1, -12, 0, 28),
			Position = UDim2.new(0.5, 0, 1, -6),
			AnchorPoint = Vector2.new(0.5, 1),
			Preset = "Green",
			TextSize = 13,
			ZIndex = 57,
			OnActivated = function()
				invokeRetentionAction({ Action = "ClaimDailyLogin" }, "Daily login reward claimed!")
			end,
		})
		dailyLoginButtons[day] = claimBtn
	end

	-- Section 2: 6 Online Rewards
	local onlineHeader = createText(
		scroll,
		"ONLINE PLAYTIME GIFTS (6 MILESTONES)",
		UDim2.new(1, -8, 0, 24),
		UDim2.fromOffset(0, 0),
		UITheme.Fonts.Primary,
		20,
		UITheme.Colors.ActiveCyanUnderline,
		Enum.TextXAlignment.Left,
		2.0
	)
	onlineHeader.LayoutOrder = 3

	local onlineGridContainer = Instance.new("Frame")
	onlineGridContainer.Name = "OnlineGridContainer"
	onlineGridContainer.Size = UDim2.new(1, -8, 0, 0)
	onlineGridContainer.AutomaticSize = Enum.AutomaticSize.Y
	onlineGridContainer.LayoutOrder = 4
	onlineGridContainer.BackgroundTransparency = 1
	onlineGridContainer.ZIndex = 54
	onlineGridContainer.Parent = scroll

	local onlineGridLayout = Instance.new("UIGridLayout")
	onlineGridLayout.CellSize = UDim2.fromOffset(234, 96)
	onlineGridLayout.CellPadding = UDim2.fromOffset(10, 10)
	onlineGridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	onlineGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	onlineGridLayout.Parent = onlineGridContainer

	for i, milestone in ipairs(GameConfig.Retention.OnlineMilestones) do
		local mCard = Instance.new("Frame")
		mCard.Name = "Milestone" .. tostring(i)
		mCard.LayoutOrder = i
		mCard.BackgroundColor3 = UITheme.Colors.CardSurface
		mCard.BorderSizePixel = 0
		mCard.ZIndex = 55
		mCard.Parent = onlineGridContainer

		local mc = Instance.new("UICorner")
		mc.CornerRadius = UITheme.Corners.RowCard
		mc.Parent = mCard

		local ms = Instance.new("UIStroke")
		ms.Color = UITheme.Colors.RecessedBorder
		ms.Thickness = 1.6
		ms.Parent = mCard

		createIconBox(mCard, "GoldenEgg", 44, UDim2.new(0, 8, 0.5, 0), UITheme.WindowGlows.Station)

		createText(
			mCard,
			string.format("Play %s", formatDurationLabel(milestone.Seconds)),
			UDim2.fromOffset(92, 20),
			UDim2.fromOffset(58, 8),
			UITheme.Fonts.Primary,
			15,
			UITheme.Colors.TextWhite,
			Enum.TextXAlignment.Left,
			1.8
		)

		local cdLbl = createText(
			mCard,
			formatCountdown(milestone.Seconds),
			UDim2.fromOffset(88, 20),
			UDim2.new(1, -94, 0, 8),
			UITheme.Fonts.Primary,
			14,
			UITheme.Colors.TextMuted,
			Enum.TextXAlignment.Right,
			1.6
		)
		onlineCountdownLabels[i] = cdLbl

		local rwLbl = createText(
			mCard,
			buildRewardSummary(milestone),
			UDim2.new(1, -66, 0, 28),
			UDim2.fromOffset(58, 27),
			UITheme.Fonts.Secondary,
			12,
			UITheme.Colors.TextGold,
			Enum.TextXAlignment.Left,
			0
		)
		rwLbl.TextWrapped = true

		local mBtn = UIComponents.CreateGlossyButton({
			Parent = mCard,
			Name = "ClaimOnline" .. tostring(i),
			Text = formatCountdown(milestone.Seconds),
			Size = UDim2.new(1, -66, 0, 28),
			Position = UDim2.fromOffset(58, 59),
			Preset = "Green",
			TextSize = 13,
			ZIndex = 57,
			OnActivated = function()
				invokeRetentionAction({ Action = "ClaimOnlineReward", MilestoneIndex = i }, "Online reward claimed!")
			end,
		})
		onlineClaimButtons[i] = mBtn
	end

	refreshDailyTimersAndButtons(UIComponents.GetProfile())
end

local function buildUpdateLogTab(page: Frame)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "UpdateLogScroll"
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = UITheme.WindowGlows.Achievements
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ZIndex = 54
	scroll.Parent = page

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 4)
	pad.Parent = scroll

	for idx, entry in ipairs(GameConfig.Retention.UpdateLog) do
		local highlights = entry.Highlights or {}
		local card = createCardFrame(scroll, "Update_" .. tostring(idx), 92, idx * 10, UITheme.WindowGlows.Station)

		local verBadge = Instance.new("Frame")
		verBadge.Size = UDim2.fromOffset(148, 30)
		verBadge.Position = UDim2.fromOffset(14, 12)
		verBadge.BackgroundColor3 = UITheme.Colors.RecessedPanel
		verBadge.BorderSizePixel = 0
		verBadge.ZIndex = 56
		verBadge.Parent = card

		local vc = Instance.new("UICorner")
		vc.CornerRadius = UITheme.Corners.Pill
		vc.Parent = verBadge

		local vs = Instance.new("UIStroke")
		vs.Color = UITheme.Colors.TextGold
		vs.Thickness = 1.8
		vs.Parent = verBadge

		createText(
			verBadge,
			entry.Version,
			UDim2.fromScale(1, 1),
			UDim2.fromOffset(0, 0),
			UITheme.Fonts.Primary,
			16,
			UITheme.Colors.TextGold,
			Enum.TextXAlignment.Center,
			1.8
		)

		local liveBadge = Instance.new("Frame")
		liveBadge.Size = UDim2.fromOffset(62, 24)
		liveBadge.Position = UDim2.fromOffset(172, 15)
		liveBadge.BackgroundColor3 = Color3.fromRGB(22, 163, 74)
		liveBadge.BorderSizePixel = 0
		liveBadge.ZIndex = 56
		liveBadge.Parent = card

		local lc = Instance.new("UICorner")
		lc.CornerRadius = UITheme.Corners.Pill
		lc.Parent = liveBadge

		createText(
			liveBadge,
			"LIVE",
			UDim2.fromScale(1, 1),
			UDim2.fromOffset(0, 0),
			UITheme.Fonts.Primary,
			13,
			UITheme.Colors.TextWhite,
			Enum.TextXAlignment.Center,
			1.4
		)

		createText(
			card,
			"Released: " .. tostring(entry.Date) .. "  •  Multiverse Launch Patch",
			UDim2.new(1, -260, 0, 24),
			UDim2.fromOffset(244, 15),
			UITheme.Fonts.Secondary,
			13,
			UITheme.Colors.TextMuted,
			Enum.TextXAlignment.Left,
			0
		)

		local summaryLbl = createText(
			card,
			"Explore 3 Anime Worlds, evolve S-Potential Heroes, forge +10 Equipment, and conquer Co-op Raids & Trial Tower!",
			UDim2.new(1, -28, 0, 34),
			UDim2.fromOffset(14, 50),
			UITheme.Fonts.Secondary,
			13,
			UITheme.Colors.TextWhite,
			Enum.TextXAlignment.Left,
			0
		)
		summaryLbl.TextWrapped = true

		local featureGrid = Instance.new("Frame")
		featureGrid.Name = "FeatureShowcaseGrid"
		featureGrid.LayoutOrder = idx * 10 + 1
		featureGrid.Size = UDim2.new(1, -12, 0, 212)
		featureGrid.BackgroundTransparency = 1
		featureGrid.ZIndex = 55
		featureGrid.Parent = scroll

		local fLayout = Instance.new("UIGridLayout")
		fLayout.CellSize = UDim2.new(0.49, 0, 0, 100)
		fLayout.CellPadding = UDim2.fromOffset(10, 10)
		fLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		fLayout.SortOrder = Enum.SortOrder.LayoutOrder
		fLayout.Parent = featureGrid

		local featureSpecs = {
			{ Icon = "VortexPortal", Title = "3 ANIME WORLDS", Desc = highlights[1] or "Dragon Ball, One Piece & Jujutsu Kaisen.", Color = UITheme.WindowGlows.Station },
			{ Icon = "SStarBadge", Title = "S-RANK EVOLUTION", Desc = highlights[2] or "Destiny Aura & Evolution Altar for Lv.50 Units.", Color = UITheme.Colors.TextGold },
			{ Icon = "GoldPickaxe", Title = "MINE & +10 FORGE", Desc = highlights[3] or "4 Crystal Mine Zones & Protection Hammers.", Color = UITheme.WindowGlows.Store },
			{ Icon = "CrossedSwords", Title = "TRIAL & CO-OP RAID", Desc = highlights[4] or "25m Trial Tower, 10m Raid & Leaderboards.", Color = UITheme.WindowGlows.Units },
		}

		for fIdx, feat in ipairs(featureSpecs) do
			local fCard = Instance.new("Frame")
			fCard.Name = "FeatureCard_" .. tostring(fIdx)
			fCard.LayoutOrder = fIdx
			fCard.BackgroundColor3 = UITheme.Colors.CardSurface
			fCard.BorderSizePixel = 0
			fCard.ZIndex = 55
			fCard.Parent = featureGrid

			local fc = Instance.new("UICorner")
			fc.CornerRadius = UITheme.Corners.RowCard
			fc.Parent = fCard

			local fs = Instance.new("UIStroke")
			fs.Color = feat.Color
			fs.Transparency = 0.45
			fs.Thickness = 1.8
			fs.Parent = fCard

			createIconBox(fCard, feat.Icon, 56, UDim2.new(0, 12, 0.5, 0), feat.Color)

			createText(
				fCard,
				feat.Title,
				UDim2.new(1, -86, 0, 22),
				UDim2.fromOffset(78, 12),
				UITheme.Fonts.Primary,
				15,
				feat.Color,
				Enum.TextXAlignment.Left,
				1.6
			)

			local dLbl = createText(
				fCard,
				feat.Desc,
				UDim2.new(1, -86, 0, 52),
				UDim2.fromOffset(78, 36),
				UITheme.Fonts.Secondary,
				12,
				UITheme.Colors.TextWhite,
				Enum.TextXAlignment.Left,
				0
			)
			dLbl.TextWrapped = true
		end

		local codeBanner = createCardFrame(scroll, "PromoCodesBanner_" .. tostring(idx), 58, idx * 10 + 2, UITheme.Colors.TextGold)
		createIconBox(codeBanner, "GoldenEgg", 40, UDim2.new(0, 12, 0.5, 0), UITheme.Colors.TextGold)
		createText(
			codeBanner,
			"ACTIVE LAUNCH CODES:  RELEASE2026  •  ANIMEV1  •  MULTIVERSE",
			UDim2.new(1, -180, 0, 22),
			UDim2.fromOffset(64, 9),
			UITheme.Fonts.Primary,
			14,
			UITheme.Colors.TextGold,
			Enum.TextXAlignment.Left,
			1.5
		)
		createText(
			codeBanner,
			"Open Store > Codes at the bottom to redeem rewards!",
			UDim2.new(1, -180, 0, 18),
			UDim2.fromOffset(64, 31),
			UITheme.Fonts.Secondary,
			12,
			UITheme.Colors.TextMuted,
			Enum.TextXAlignment.Left,
			0
		)
	end
end

-- ============================================================================
-- DAILY TAB SWITCHING & PROFILE SYNC
-- ============================================================================
local function switchDailyTab(tabKey: DailyTabKey)
	activeDailyTab = tabKey
	for key, page in pairs(dailyTabPages) do
		page.Visible = (key == tabKey)
	end
	for key, btn in pairs(dailyTabButtons) do
		if key == tabKey then
			btn.SetPreset("Gold")
		else
			btn.SetPreset("DarkTab")
		end
	end
	if dailyShell then
		dailyShell.SetTitle(if tabKey == "UpdateLog" then "UPDATE LOG" else "DAILY & GIFTS")
	end
	if tabKey == "Daily" then
		refreshDailyTimersAndButtons(UIComponents.GetProfile())
	end
end

local function onProfileUpdated(profile: Types.PlayerProfileData)
	if profile.Settings then
		localSettings = copySettings(profile.Settings)
		refreshSettingsVisuals()
	end
	if profile.DailyTracking then
		lastOnlineSecondsBase = profile.DailyTracking.OnlineSecondsToday or 0
		lastOnlineSyncClock = os.clock()
	end
	rebuildTeleportTab(profile)
	refreshDailyTimersAndButtons(profile)
end

-- ============================================================================
-- LIFECYCLE EXPORTS
-- ============================================================================
function SettingsAndTeleportUI.Init(controllers: any)
	if initialized then
		return
	end
	initialized = true
	controllersRef = controllers

	UIComponents.EnsureProfileSyncStarted()

	-- 1. Independent Settings Modal
	local sShell = UIComponents.CreateModalShell({
		ModalId = "Settings",
		Title = "SETTINGS",
		GlowTheme = "Settings",
		HeaderStyle = "CrimsonGoldBanner",
		Size = UDim2.fromOffset(780, 490),
		OnOpened = function()
			refreshSettingsVisuals()
		end,
	})
	settingsShell = sShell

	local settingsPanel = UIComponents.CreateRecessedPanel(
		sShell.ContentArea,
		UDim2.fromScale(1, 1),
		UDim2.fromOffset(0, 0)
	)
	settingsPanel.ZIndex = 53
	buildSettingsContent(settingsPanel)

	-- 2. Independent Teleport Modal
	local tShell = UIComponents.CreateModalShell({
		ModalId = "Teleport",
		Title = "WORLD TELEPORT",
		GlowTheme = "Station",
		HeaderStyle = "CrimsonGoldBanner",
		Size = UDim2.fromOffset(820, 520),
		OnOpened = function()
			rebuildTeleportTab(UIComponents.GetProfile())
		end,
	})
	teleportShell = tShell
	styleTeleportModalShell(tShell)

	local teleportPanel = UIComponents.CreateRecessedPanel(
		tShell.ContentArea,
		UDim2.fromScale(1, 1),
		UDim2.fromOffset(0, 0)
	)
	teleportPanel.ZIndex = 53
	local tpPanelStroke = teleportPanel:FindFirstChildOfClass("UIStroke")
	if tpPanelStroke then
		tpPanelStroke.Color = Color3.fromRGB(78, 68, 52)
		tpPanelStroke.Thickness = 1.8
	end
	buildTeleportContent(teleportPanel)

	-- 3. Independent Daily & Gifts Modal (Update Log separated into its own modal)
	local dShell = UIComponents.CreateModalShell({
		ModalId = "Daily",
		Title = "DAILY & GIFTS",
		GlowTheme = "Achievements",
		HeaderStyle = "CrimsonGoldBanner",
		Size = UDim2.fromOffset(820, 510),
		OnOpened = function(_context: any?)
			refreshDailyTimersAndButtons(UIComponents.GetProfile())
		end,
	})
	dailyShell = dShell

	local dailyPanel = UIComponents.CreateRecessedPanel(
		dShell.ContentArea,
		UDim2.fromScale(1, 1),
		UDim2.fromOffset(0, 0)
	)
	dailyPanel.ZIndex = 53
	buildDailyTab(dailyPanel)

	-- 4. Independent Update Log Modal
	local uShell = UIComponents.CreateModalShell({
		ModalId = "UpdateLog",
		Title = "UPDATE LOG",
		GlowTheme = "Station",
		HeaderStyle = "CrimsonGoldBanner",
		Size = UDim2.fromOffset(780, 490),
	})

	local updateLogPanel = UIComponents.CreateRecessedPanel(
		uShell.ContentArea,
		UDim2.fromScale(1, 1),
		UDim2.fromOffset(0, 0)
	)
	updateLogPanel.ZIndex = 53
	buildUpdateLogTab(updateLogPanel)

	UIComponents.OnProfileChanged(onProfileUpdated)
end

function SettingsAndTeleportUI.Start()
	if started then
		return
	end
	started = true

	-- Real-time 1s countdown loop for Online Playtime Gifts while Daily modal is open
	task.spawn(function()
		while true do
			task.wait(1)
			if dailyShell and dailyShell.IsOpen() then
				refreshDailyTimersAndButtons(UIComponents.GetProfile())
			end
		end
	end)
end

function SettingsAndTeleportUI.OpenTab(tabName: string)
	if tabName == "Teleport" then
		UIComponents.OpenModal("Teleport")
	elseif tabName == "Daily" or tabName == "DailyGifts" then
		UIComponents.OpenModal("Daily")
	elseif tabName == "UpdateLog" or tabName == "Updates" then
		UIComponents.OpenModal("UpdateLog")
	else
		UIComponents.OpenModal("Settings")
	end
end

return SettingsAndTeleportUI
