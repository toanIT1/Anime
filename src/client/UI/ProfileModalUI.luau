--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local LivingUIMotion = require(script.Parent.LivingUIMotion)
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)
local UIComponents = require(script.Parent.UIComponents)

type CheckpointBadgeSpec = {
	Floor: number,
	ShortName: string,
	Color: Color3,
}

type GamepassBadgeSpec = {
	Key: string,
	ShortName: string,
	ArtKey: string,
	Color: Color3,
}

type BadgeVisualRef<T> = {
	Frame: Frame,
	Label: TextLabel,
	Icon: ImageLabel?,
	Stroke: UIStroke,
	Spotlight: Frame,
	SpotCore: Frame,
	Spec: T,
}

type StatTileRef = {
	ValueLabel: TextLabel,
	SubLabel: TextLabel?,
}

-- Semantic Anime Crusaders Profile Palette
local COLOR_POWER_YELLOW = Color3.fromHex("#FACC15")
local COLOR_KILLS_EMERALD = Color3.fromHex("#4ADE80")
local COLOR_TOWER_SKY = Color3.fromHex("#60A5FA")
local COLOR_MISC_WHITE = Color3.fromHex("#FFFFFF")
local COLOR_MUTED_HANDLE = Color3.fromHex("#9CA3AF")
local COLOR_OBSIDIAN_CARD = Color3.fromHex("#0B0B10")
local COLOR_EMPTY_SLOT = Color3.fromHex("#08080D")
local COLOR_SUBTLE_BORDER = Color3.fromHex("#2D2D3A")

local CHECKPOINT_BADGES: { CheckpointBadgeSpec } = {
	{ Floor = 1, ShortName = "CP Fl.1", Color = COLOR_KILLS_EMERALD },
	{ Floor = 16, ShortName = "CP Fl.16", Color = COLOR_TOWER_SKY },
	{ Floor = 31, ShortName = "CP Fl.31", Color = Color3.fromHex("#C084FC") },
	{ Floor = 46, ShortName = "CP Fl.46", Color = COLOR_POWER_YELLOW },
}

local GAMEPASS_BADGES: { GamepassBadgeSpec } = {
	{ Key = "GP_ExtraSquadSlots", ShortName = "+1 Squad", ArtKey = "Store_SquadSlots", Color = COLOR_TOWER_SKY },
	{ Key = "GP_RemoteEggAndMulti", ShortName = "Remote Banner", ArtKey = "Store_RemoteSummon", Color = Color3.fromHex("#A855F7") },
	{ Key = "GP_LuckyMiner", ShortName = "Lucky Miner", ArtKey = "Store_MineOre", Color = Color3.fromHex("#F97316") },
}

local CURRENCY_DISPLAY: { { Key: string, Label: string, ArtKey: string, Color: Color3 } } = {
	{ Key = "TowerCoin", Label = "TowerCoin", ArtKey = "Coin", Color = COLOR_POWER_YELLOW },
	{ Key = "Gems", Label = "Gems", ArtKey = "Store_MineOre", Color = COLOR_TOWER_SKY },
}

local ProfileModalUI = {}

local initialized = false
local started = false
local localPlayer = Players.LocalPlayer

local modalShell: UIComponents.ModalShellHandle? = nil
local avatarImg: ImageLabel? = nil
local avatarLevelLabel: TextLabel? = nil
local displayNameLabel: TextLabel? = nil
local subIdentityLabel: TextLabel? = nil
local cpBadgeRefs: { [number]: BadgeVisualRef<CheckpointBadgeSpec> } = {}
local gpBadgeRefs: { [string]: BadgeVisualRef<GamepassBadgeSpec> } = {}

-- Left Hero Stats
local powerTile: StatTileRef? = nil
local towerTile: StatTileRef? = nil
local playtimeTile: StatTileRef? = nil
local unitBagTile: StatTileRef? = nil
local equipBagTile: StatTileRef? = nil
local currencyValueLabels: { [string]: TextLabel } = {}

-- Right Squad Showcase
local dmgTile: StatTileRef? = nil
local hpTile: StatTileRef? = nil
local spdTile: StatTileRef? = nil
local squadSummaryLabel: TextLabel? = nil
local teamRosterFrame: Frame? = nil
local lastTeamSig = ""

-- Right Key Records & Bonuses (6 focused tiles)
local killsTile: StatTileRef? = nil
local bossesTile: StatTileRef? = nil
local summonsTile: StatTileRef? = nil
local indexTile: StatTileRef? = nil
local globalDmgTile: StatTileRef? = nil
local luckBonusTile: StatTileRef? = nil

local basePlaytimeSeconds = 0
local playtimeSyncedClock = os.clock()
local playtimeConn: RBXScriptConnection? = nil
local playtimeAccum = 0

local function formatPlaytime(totalSeconds: number): string
	local sec = math.max(0, math.floor(totalSeconds + 0.5))
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	if h > 0 then
		return string.format("%dh %dm", h, m)
	elseif m > 0 then
		return string.format("%dm %ds", m, s)
	end
	return string.format("%ds", s)
end

local function stopPlaytimeTicker()
	if playtimeConn then
		playtimeConn:Disconnect()
		playtimeConn = nil
	end
	playtimeAccum = 0
end

local function startPlaytimeTicker()
	stopPlaytimeTicker()
	playtimeConn = RunService.Heartbeat:Connect(function(dt: number)
		playtimeAccum += dt
		if playtimeAccum < 1.0 then
			return
		end
		playtimeAccum -= 1.0
		if modalShell and modalShell.IsOpen() and playtimeTile then
			local liveSec = basePlaytimeSeconds + math.max(0, math.floor(os.clock() - playtimeSyncedClock))
			playtimeTile.ValueLabel.Text = formatPlaytime(liveSec)
		else
			stopPlaytimeTicker()
		end
	end)
end

local function makeConstrainedLabel(
	parent: Instance,
	text: string,
	pos: UDim2,
	size: UDim2,
	font: Enum.Font,
	maxTextSize: number,
	minTextSize: number,
	color: Color3,
	xAlign: Enum.TextXAlignment,
	zIndex: number
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Position = pos
	lbl.Size = size
	lbl.BackgroundTransparency = 1
	lbl.Font = font
	lbl.TextSize = maxTextSize
	lbl.TextScaled = true
	lbl.TextXAlignment = xAlign
	lbl.TextColor3 = color
	lbl.Text = text
	lbl.ZIndex = zIndex
	lbl.Parent = parent

	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = minTextSize
	constraint.MaxTextSize = maxTextSize
	constraint.Parent = lbl

	return lbl
end

local function createRadialGlow(
	parent: Instance,
	color: Color3,
	_size: UDim2,
	_pos: UDim2,
	zIndex: number,
	outerAlpha: number,
	_coreAlpha: number
): (Frame, Frame)
	local halo = Instance.new("Frame")
	halo.Name = "RadialSpotlight"
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.Position = UDim2.fromScale(0.5, 0.5)
	halo.Size = UDim2.fromScale(1, 1)
	halo.BackgroundColor3 = color
	halo.BackgroundTransparency = 0
	halo.BorderSizePixel = 0
	halo.Active = false
	halo.ZIndex = zIndex
	halo.Parent = parent
	AnimeTheme.AddCorner(halo, UDim.new(0, 10))

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, math.clamp(outerAlpha, 0.72, 0.90)),
		NumberSequenceKeypoint.new(0.50, 0.92),
		NumberSequenceKeypoint.new(1.00, 1.00),
	})
	grad.Parent = halo

	return halo, halo
end

local function createCleanSurface(
	parent: Instance,
	size: UDim2,
	pos: UDim2,
	bgColor: Color3,
	bgTransparency: number,
	cornerRadius: UDim,
	zIndex: number,
	strokeColor: Color3?,
	strokeThickness: number?,
	strokeTransparency: number?,
	enableHoverSnap: boolean?
): (Frame, UIStroke?)
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = bgColor
	f.BackgroundTransparency = bgTransparency
	f.BorderSizePixel = 0
	f.ZIndex = zIndex
	f.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = cornerRadius
	corner.Parent = f

	local stroke: UIStroke? = nil
	if strokeColor and strokeThickness and strokeThickness > 0 then
		local st = Instance.new("UIStroke")
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.LineJoinMode = Enum.LineJoinMode.Round
		st.Color = strokeColor
		st.Thickness = strokeThickness
		st.Transparency = strokeTransparency or 0.45
		st.Parent = f
		stroke = st
		if enableHoverSnap then
			AnimeTheme.AttachCardHoverSnap(f, st)
		end
	end

	local sheen = Instance.new("Frame")
	sheen.Name = "TopSheen"
	sheen.Size = UDim2.new(1, -12, 0, 1)
	sheen.Position = UDim2.fromOffset(6, 0)
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.BackgroundTransparency = 0.86
	sheen.BorderSizePixel = 0
	sheen.Active = false
	sheen.ZIndex = zIndex + 1
	sheen.Parent = f

	return f, stroke
end

local function createStatTile(
	parent: Instance,
	layoutOrder: number,
	labelText: string,
	valueColor: Color3,
	centered: boolean?,
	valueSize: number?,
	iconKey: string?,
	iconTint: Color3?
): StatTileRef
	local card = createCleanSurface(
		parent,
		UDim2.fromOffset(100, 50),
		UDim2.fromOffset(0, 0),
		COLOR_OBSIDIAN_CARD,
		0.06,
		UDim.new(0, 10),
		49,
		COLOR_SUBTLE_BORDER,
		1.3,
		0.24,
		true
	)
	card.LayoutOrder = layoutOrder
	card.ClipsDescendants = true

	if centered then
		if iconKey and iconKey ~= "" then
			local hdr = Instance.new("Frame")
			hdr.AnchorPoint = Vector2.new(0.5, 0)
			hdr.Position = UDim2.new(0.5, 0, 0, 5)
			hdr.Size = UDim2.fromOffset(0, 15)
			hdr.AutomaticSize = Enum.AutomaticSize.X
			hdr.BackgroundTransparency = 1
			hdr.ZIndex = 51
			hdr.Parent = card

			local hl = Instance.new("UIListLayout")
			hl.FillDirection = Enum.FillDirection.Horizontal
			hl.VerticalAlignment = Enum.VerticalAlignment.Center
			hl.Padding = UDim.new(0, 4)
			hl.SortOrder = Enum.SortOrder.LayoutOrder
			hl.Parent = hdr

			local ic = AnimeIcons.CreateImage(hdr, iconKey, {
				Name = "TileHeaderIcon",
				Size = UDim2.fromOffset(13, 13),
				Tint = iconTint or valueColor,
				DropShadow = false,
				ZIndex = 51,
			})
			ic.LayoutOrder = 1

			local lbl = Instance.new("TextLabel")
			lbl.LayoutOrder = 2
			lbl.Size = UDim2.fromOffset(0, 14)
			lbl.AutomaticSize = Enum.AutomaticSize.X
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.BuilderSansMedium
			lbl.TextSize = 10
			lbl.TextColor3 = COLOR_MUTED_HANDLE
			lbl.Text = labelText
			lbl.ZIndex = 51
			lbl.Parent = hdr
		else
			makeConstrainedLabel(
				card,
				labelText,
				UDim2.fromOffset(8, 6),
				UDim2.new(1, -16, 0, 13),
				Enum.Font.BuilderSansMedium,
				10,
				8,
				COLOR_MUTED_HANDLE,
				Enum.TextXAlignment.Center,
				51
			)
		end

		local valLbl = makeConstrainedLabel(
			card,
			"--",
			UDim2.fromOffset(8, 21),
			UDim2.new(1, -16, 0, 22),
			Enum.Font.BuilderSansExtraBold,
			valueSize or 19,
			11,
			valueColor,
			Enum.TextXAlignment.Center,
			51
		)
		AnimeTheme.ApplyTextStroke(valLbl, 1.8, Color3.new(0, 0, 0))
		return { ValueLabel = valLbl }
	end

	local xPad = 10
	if iconKey and iconKey ~= "" then
		AnimeIcons.CreateImage(card, iconKey, {
			Name = "TileSideIcon",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 9, 0.5, 0),
			Size = UDim2.fromOffset(20, 20),
			Tint = iconTint or valueColor,
			DropShadow = true,
			ZIndex = 51,
		})
		xPad = 35
	end

	makeConstrainedLabel(
		card,
		labelText,
		UDim2.fromOffset(xPad, 6),
		UDim2.new(1, -(xPad + 6), 0, 13),
		Enum.Font.BuilderSansMedium,
		10,
		8,
		COLOR_MUTED_HANDLE,
		Enum.TextXAlignment.Left,
		51
	)

	local valLbl = makeConstrainedLabel(
		card,
		"--",
		UDim2.fromOffset(xPad, 20),
		UDim2.new(1, -(xPad + 6), 0, 22),
		Enum.Font.BuilderSansExtraBold,
		valueSize or 16,
		11,
		valueColor,
		Enum.TextXAlignment.Left,
		51
	)
	AnimeTheme.ApplyTextStroke(valLbl, 1.8, Color3.new(0, 0, 0))

	return {
		ValueLabel = valLbl,
	}
end

local function refreshTeamRoster(profile: Types.PlayerProfileData, maxSlots: number, dmgBuffVal: number)
	local container = teamRosterFrame
	if not container then
		return
	end

	local soulLv = math.max(1, profile.SoulTowerLevel or 1)
	local equippedUnits: { Types.UnitInstanceData } = {}
	local parts: { string } = { tostring(maxSlots), tostring(math.floor(dmgBuffVal * 100 + 0.5)) }
	for _, guid in ipairs(profile.ActiveSquad or {}) do
		local u = if profile.Units then profile.Units[guid] else nil
		if u then
			table.insert(equippedUnits, u)
			table.insert(parts, string.format("%s:%d:%s", u.UnitId, soulLv, u.Potential))
		end
	end
	local sig = table.concat(parts, "|")
	if lastTeamSig == sig then
		return
	end
	lastTeamSig = sig

	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIGridLayout") then
			child:Destroy()
		end
	end

	local totalShowcaseSlots = math.max(5, maxSlots)
	for slotIdx = 1, totalShowcaseSlots do
		local u = equippedUnits[slotIdx]
		if u then
			local def = GameConfig.Units[u.UnitId]
			local rarity = if def then def.Rarity else "Common"
			local rSpec = AnimeTheme.Colors.Rarity[rarity] or AnimeTheme.Colors.Rarity.Common
			local potColor = AnimeTheme.Colors.Potential[u.Potential] or COLOR_POWER_YELLOW
			local stats = StatCalculator.CalculateUnitFinalStats(u, profile, dmgBuffVal)

			local card = Instance.new("Frame")
			card.Name = "SquadSlot_" .. tostring(slotIdx)
			card.LayoutOrder = slotIdx
			card.Size = UDim2.fromOffset(96, 110)
			card.BackgroundColor3 = COLOR_OBSIDIAN_CARD
			card.BackgroundTransparency = 0.06
			card.BorderSizePixel = 0
			card.ClipsDescendants = true
			card.ZIndex = 49
			card.Parent = container
			AnimeTheme.AddCorner(card, UDim.new(0, 10))

			createRadialGlow(card, rSpec.Main, UDim2.fromOffset(78, 78), UDim2.new(0.5, 0, 0, 38), 49, 0.78, 0.72)

			local cardStroke = Instance.new("UIStroke")
			cardStroke.Name = "SlotRarityStroke"
			cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			cardStroke.LineJoinMode = Enum.LineJoinMode.Round
			cardStroke.Thickness = 1.5
			cardStroke.Color = if rarity == "Secret" then Color3.fromHex("#DC2626") else Color3.new(1, 1, 1)
			cardStroke.Transparency = 0.06
			cardStroke.Parent = card

			if rarity == "Mythical" then
				local rbGrad = Instance.new("UIGradient")
				rbGrad.Rotation = 45
				rbGrad.Parent = cardStroke
				LivingUIMotion.AttachMythicRainbow(rbGrad, 54, (slotIdx - 1) * 55)
			elseif rarity ~= "Secret" then
				local stGrad = Instance.new("UIGradient")
				stGrad.Rotation = 90
				stGrad.Color = ColorSequence.new(
					rSpec.Main:Lerp(Color3.new(1, 1, 1), 0.16),
					rSpec.Main:Lerp(COLOR_OBSIDIAN_CARD, 0.55)
				)
				stGrad.Parent = cardStroke
			end

			AnimeTheme.AttachCardHoverSnap(card, cardStroke)

			-- 2px bottom rarity accent bar
			local rBar = Instance.new("Frame")
			rBar.AnchorPoint = Vector2.new(0, 1)
			rBar.Position = UDim2.fromScale(0, 1)
			rBar.Size = UDim2.new(1, 0, 0, 2)
			rBar.BackgroundColor3 = rSpec.Main
			rBar.BorderSizePixel = 0
			rBar.ZIndex = 52
			rBar.Parent = card

			-- Unit 3D/Bust Portrait
			local portWrap = Instance.new("Frame")
			portWrap.Position = UDim2.fromOffset(6, 6)
			portWrap.Size = UDim2.new(1, -12, 0, 64)
			portWrap.BackgroundColor3 = COLOR_EMPTY_SLOT
			portWrap.BackgroundTransparency = 0.24
			portWrap.BorderSizePixel = 0
			portWrap.ClipsDescendants = true
			portWrap.ZIndex = 50
			portWrap.Parent = card
			AnimeTheme.AddCorner(portWrap, UDim.new(0, 7))
			pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, portWrap, u.UnitId, false)

			-- Potential rank badge top-left
			local potPill = Instance.new("Frame")
			potPill.Position = UDim2.fromOffset(4, 4)
			potPill.Size = UDim2.fromOffset(20, 18)
			potPill.BackgroundColor3 = Color3.fromHex("#0A090B")
			potPill.BackgroundTransparency = 0.14
			potPill.BorderSizePixel = 0
			potPill.ZIndex = 53
			potPill.Parent = portWrap
			AnimeTheme.AddCorner(potPill, UDim.new(0, 4))
			AnimeTheme.AddGlassStroke(potPill, potColor, 1.0, 0.35)
			local potLbl = makeConstrainedLabel(
				potPill,
				tostring(u.Potential),
				UDim2.fromScale(0, 0),
				UDim2.fromScale(1, 1),
				Enum.Font.BuilderSansExtraBold,
				12,
				9,
				potColor,
				Enum.TextXAlignment.Center,
				54
			)
			AnimeTheme.ApplyTextStroke(potLbl, 1.5, Color3.new(0, 0, 0))

			-- Level badge top-right
			local lvPill = Instance.new("Frame")
			lvPill.AnchorPoint = Vector2.new(1, 0)
			lvPill.Position = UDim2.new(1, -4, 0, 4)
			lvPill.Size = UDim2.fromOffset(34, 18)
			lvPill.BackgroundColor3 = Color3.fromHex("#0A090B")
			lvPill.BackgroundTransparency = 0.16
			lvPill.BorderSizePixel = 0
			lvPill.ZIndex = 53
			lvPill.Parent = portWrap
			AnimeTheme.AddCorner(lvPill, UDim.new(0, 4))
			makeConstrainedLabel(
				lvPill,
				"Lv." .. tostring(soulLv),
				UDim2.fromScale(0, 0),
				UDim2.fromScale(1, 1),
				Enum.Font.BuilderSansBold,
				10,
				8,
				COLOR_POWER_YELLOW,
				Enum.TextXAlignment.Center,
				54
			)

			local nameLbl = makeConstrainedLabel(
				card,
				if def then def.Name else u.UnitId,
				UDim2.fromOffset(6, 74),
				UDim2.new(1, -12, 0, 28),
				Enum.Font.BuilderSansExtraBold,
				12,
				9,
				COLOR_MISC_WHITE,
				Enum.TextXAlignment.Center,
				52
			)
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			AnimeTheme.ApplyTextStroke(nameLbl, 1.6, Color3.new(0, 0, 0))

			local seriesInfo = if def then (GameConfig.SeriesInfo :: { [string]: any })[def.Series] else nil
			local seriesName = if seriesInfo then tostring(seriesInfo.DisplayName) else "Multiverse"
			local seriesCol = if seriesInfo and seriesInfo.Color then seriesInfo.Color else COLOR_TOWER_SKY
			local unitName = if def then def.Name else u.UnitId
			local skillDesc = if def
				then string.format(
					"Skill: %s (%.1fx %s)\nPassive: %s",
					tostring(def.SkillName or "Attack"),
					tonumber(def.SkillMultiplier) or 1,
					tostring(def.SkillTarget or "Single"),
					tostring(def.PassiveName or "None")
				)
				else "Active Squad Unit"

			UIComponents.BindHoverTooltip(card, function(): UIComponents.HoverTooltipSpec
				return {
					Owner = card,
					Title = unitName,
					Subtitle = string.format("%s • Potential [%s] • Soul Lv.%d", rarity, tostring(u.Potential), soulLv),
					SubtitleColor = rSpec.Main,
					Description = skillDesc,
					IconKey = "Units",
					IconTint = rSpec.Main:Lerp(Color3.new(1, 1, 1), 0.35),
					AccentColor = rSpec.Main,
					Tags = {
						{ Text = string.upper(rarity), Color = rSpec.Main },
						{ Text = "POT " .. tostring(u.Potential), Color = potColor },
						{ Text = seriesName, Color = seriesCol },
					},
					Stats = {
						{ Label = "DMG", Value = AnimeTheme.FormatCompact(stats.Damage), Color = COLOR_POWER_YELLOW },
						{ Label = "HP", Value = AnimeTheme.FormatCompact(stats.MaxHP), Color = COLOR_KILLS_EMERALD },
						{ Label = "SPD", Value = string.format("%.1f", stats.Speed), Color = COLOR_TOWER_SKY },
					},
					FooterText = string.format("Active Squad Showcase • Slot #%d", slotIdx),
				}
			end)
		elseif slotIdx <= maxSlots then
			-- Crisp translucent "+" empty squad showcase slot (#08080D + subtle #2D2D3A border + #FFFFFF 2px hover snap)
			local emptySlot = createCleanSurface(
				container,
				UDim2.fromOffset(96, 110),
				UDim2.fromOffset(0, 0),
				COLOR_EMPTY_SLOT,
				0.22,
				UDim.new(0, 10),
				49,
				COLOR_SUBTLE_BORDER,
				1.4,
				0.18,
				true
			)
			emptySlot.Name = "EmptySquadSlot_" .. tostring(slotIdx)
			emptySlot.LayoutOrder = slotIdx

			makeConstrainedLabel(
				emptySlot,
				"+",
				UDim2.new(0, 0, 0.5, -24),
				UDim2.new(1, 0, 0, 32),
				Enum.Font.BuilderSansExtraBold,
				30,
				22,
				COLOR_MUTED_HANDLE,
				Enum.TextXAlignment.Center,
				51
			)
			makeConstrainedLabel(
				emptySlot,
				"EMPTY SLOT",
				UDim2.new(0, 6, 0.5, 14),
				UDim2.new(1, -12, 0, 16),
				Enum.Font.BuilderSansMedium,
				10,
				8,
				Color3.fromHex("#6B7280"),
				Enum.TextXAlignment.Center,
				51
			)

			UIComponents.BindHoverTooltip(emptySlot, function(): UIComponents.HoverTooltipSpec
				return {
					Owner = emptySlot,
					Title = string.format("Empty Squad Slot #%d", slotIdx),
					Subtitle = "Open Deployment Slot",
					SubtitleColor = COLOR_TOWER_SKY,
					Description = "Deploy a hero from your Unit Bag into this slot to boost Total Combat Power, DMG, and HP.",
					IconKey = "Units",
					IconTint = COLOR_TOWER_SKY,
					AccentColor = COLOR_TOWER_SKY,
					Tags = {
						{ Text = "AVAILABLE", Color = COLOR_KILLS_EMERALD },
					},
					FooterText = "Open Units [U] to equip a hero",
				}
			end)
		else
			-- Locked 5th slot unlocked via +1 Squad Slot Gamepass
			local lockedSlot = createCleanSurface(
				container,
				UDim2.fromOffset(96, 110),
				UDim2.fromOffset(0, 0),
				COLOR_EMPTY_SLOT,
				0.36,
				UDim.new(0, 10),
				49,
				COLOR_SUBTLE_BORDER,
				1.2,
				0.35,
				true
			)
			lockedSlot.Name = "LockedSquadSlot_" .. tostring(slotIdx)
			lockedSlot.LayoutOrder = slotIdx

			AnimeIcons.CreateImage(lockedSlot, "Icon_LockClosed", {
				Name = "SlotLockIconAI",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.42, 0),
				Size = UDim2.fromOffset(26, 26),
				Tint = COLOR_MUTED_HANDLE,
				DropShadow = false,
				ZIndex = 51,
			})
			makeConstrainedLabel(
				lockedSlot,
				"5TH SLOT",
				UDim2.new(0, 6, 0.66, 0),
				UDim2.new(1, -12, 0, 16),
				Enum.Font.BuilderSansBold,
				10,
				8,
				Color3.fromHex("#6B7280"),
				Enum.TextXAlignment.Center,
				51
			)

			UIComponents.BindHoverTooltip(lockedSlot, function(): UIComponents.HoverTooltipSpec
				local gpCfg = (GameConfig.Monetization.Gamepasses :: { [string]: any }).GP_ExtraSquadSlots
				local robux = if gpCfg and gpCfg.Robux then gpCfg.Robux else 399
				return {
					Owner = lockedSlot,
					Title = "Locked 5th Squad Slot",
					Subtitle = "Gamepass Upgrade",
					SubtitleColor = COLOR_POWER_YELLOW,
					Description = "Unlock a 5th deployment slot permanently with the +1 Squad Slot Gamepass.",
					IconKey = "Store_SquadSlots",
					IconTint = COLOR_TOWER_SKY,
					AccentColor = COLOR_POWER_YELLOW,
					Tags = {
						{ Text = "LOCKED", Color = COLOR_MUTED_HANDLE },
						{ Text = "+1 SQUAD PASS", Color = COLOR_POWER_YELLOW },
					},
					FooterText = string.format("Available in Store [F] • %s R$", AnimeTheme.FormatNumber(robux)),
				}
			end)
		end
	end
end

local function refreshProfile()
	if not modalShell or not modalShell.IsOpen() then
		return
	end
	local profile = UIComponents.GetProfile()
	if not profile then
		return
	end

	local soulLv = math.max(1, profile.SoulTowerLevel or 1)
	local forgeLv = math.max(1, profile.ForgeLevel or 1)
	if displayNameLabel then
		displayNameLabel.Text = localPlayer.DisplayName
	end
	if avatarLevelLabel then
		avatarLevelLabel.Text = "LV." .. tostring(soulLv)
	end
	if subIdentityLabel then
		subIdentityLabel.Text = string.format("@%s  |  Soul Lv.%d  |  Forge Lv.%d", localPlayer.Name, soulLv, forgeLv)
	end

	local unlockedCPs = profile.UnlockedCheckpoints or {}
	for _, entry in pairs(cpBadgeRefs) do
		local unlocked = (entry.Spec.Floor == 1) or (unlockedCPs[entry.Spec.Floor] == true)
		entry.Frame.BackgroundColor3 = if unlocked then entry.Spec.Color:Lerp(COLOR_OBSIDIAN_CARD, 0.78) else COLOR_EMPTY_SLOT
		entry.Frame.BackgroundTransparency = if unlocked then 0.08 else 0.30
		entry.Stroke.Color = if unlocked then entry.Spec.Color else COLOR_SUBTLE_BORDER
		entry.Stroke.Transparency = if unlocked then 0.12 else 0.45
		entry.Spotlight.BackgroundTransparency = if unlocked then 0.60 else 0.94
		entry.SpotCore.BackgroundTransparency = if unlocked then 0.56 else 0.96
		entry.Label.TextColor3 = if unlocked then COLOR_MISC_WHITE else COLOR_MUTED_HANDLE
		if entry.Icon then
			AnimeIcons.SetImageKey(entry.Icon, if unlocked then "Teleport" else "Icon_LockClosed", false)
			entry.Icon.ImageColor3 = if unlocked then entry.Spec.Color:Lerp(Color3.new(1, 1, 1), 0.25) else COLOR_MUTED_HANDLE
		end
	end

	local ownedGP = profile.OwnedGamepasses or {}
	for _, entry in pairs(gpBadgeRefs) do
		local owned = (ownedGP[entry.Spec.Key] == true)
		entry.Frame.BackgroundColor3 = if owned then entry.Spec.Color:Lerp(COLOR_OBSIDIAN_CARD, 0.78) else COLOR_EMPTY_SLOT
		entry.Frame.BackgroundTransparency = if owned then 0.08 else 0.30
		entry.Stroke.Color = if owned then entry.Spec.Color else COLOR_SUBTLE_BORDER
		entry.Stroke.Transparency = if owned then 0.12 else 0.45
		entry.Spotlight.BackgroundTransparency = if owned then 0.60 else 0.94
		entry.SpotCore.BackgroundTransparency = if owned then 0.56 else 0.96
		entry.Label.TextColor3 = if owned then COLOR_MISC_WHITE else COLOR_MUTED_HANDLE
		if entry.Icon then
			entry.Icon.ImageColor3 = if owned then entry.Spec.Color:Lerp(Color3.new(1, 1, 1), 0.25) else COLOR_MUTED_HANDLE
			entry.Icon.ImageTransparency = if owned then 0 else 0.35
		end
	end

	local activeBuffs = UIComponents.GetActiveBuffs()
	local luckBuffVal = math.max(0, activeBuffs.LuckBuff or 0)
	local dmgBuffVal = math.max(0, activeBuffs.DamageBuff or 0)

	local totalPower = 0
	local totalDMG = 0
	local totalHP = 0
	local sumSPD = 0
	local eqCount = 0
	for _, guid in ipairs(profile.ActiveSquad or {}) do
		local unit = if profile.Units then profile.Units[guid] else nil
		if unit then
			eqCount += 1
			local stats = StatCalculator.CalculateUnitFinalStats(unit, profile, dmgBuffVal)
			local critFactor = 1 + stats.CritRate * (stats.CritDamage - 1)
			local unitPower = (stats.Damage * critFactor * 4.0) + (stats.MaxHP * 0.45) + (stats.Speed * 8.0)
			totalPower += math.floor(unitPower)
			totalDMG += stats.Damage
			totalHP += stats.MaxHP
			sumSPD += stats.Speed
		end
	end
	local avgSPD = if eqCount > 0 then (sumSPD / eqCount) else 0

	local maxSlots = GameConfig.ServerLimits.DefaultSquadSlots or 4
	if ownedGP.GP_ExtraSquadSlots == true then
		maxSlots += (GameConfig.ServerLimits.GamepassExtraSquadSlots or 1)
	end
	local ach = StatCalculator.GetAchievementBonuses(profile)
	local idxBonuses = StatCalculator.GetIndexBonuses(profile)

	if powerTile then powerTile.ValueLabel.Text = AnimeTheme.FormatCompact(totalPower) end
	if dmgTile then dmgTile.ValueLabel.Text = AnimeTheme.FormatCompact(totalDMG) end
	if hpTile then hpTile.ValueLabel.Text = AnimeTheme.FormatCompact(totalHP) end
	if spdTile then spdTile.ValueLabel.Text = string.format("%.1f", avgSPD) end
	if squadSummaryLabel then
		squadSummaryLabel.Text = string.format(
			"Squad %d / %d  |  Best Floor %d / %d",
			eqCount,
			maxSlots,
			math.max(1, profile.HighestTowerFloor or 1),
			GameConfig.Tower.MaxFloor
		)
	end
	refreshTeamRoster(profile, maxSlots, dmgBuffVal)

	local totalLuckPct = math.floor((ach.LuckBonus + luckBuffVal) * 100 + 0.5)
	local totalGlobalDmgPct = math.floor((idxBonuses.DamagePct + ach.DamagePct + dmgBuffVal) * 100 + 0.5)
	local ownedUnitCount = 0
	for _ in pairs(profile.Units or {}) do ownedUnitCount += 1 end
	local maxUnitCap = (GameConfig.ServerLimits.DefaultUnitBagCapacity or 150) + (ach.ExtraUnitBagSlots or 0)
	local ownedEquipCount = 0
	for _ in pairs(profile.Equipments or {}) do ownedEquipCount += 1 end
	local maxEquipCap = GameConfig.ServerLimits.DefaultEquipBagCapacity or 100

	if luckBonusTile then luckBonusTile.ValueLabel.Text = string.format("+%d%%", totalLuckPct) end
	if globalDmgTile then globalDmgTile.ValueLabel.Text = string.format("+%d%%", totalGlobalDmgPct) end
	if unitBagTile then unitBagTile.ValueLabel.Text = string.format("%d / %d", ownedUnitCount, maxUnitCap) end
	if equipBagTile then equipBagTile.ValueLabel.Text = string.format("%d / %d", ownedEquipCount, maxEquipCap) end

	local achs = profile.Achievements
	basePlaytimeSeconds = if achs then (achs.PlaytimeSeconds or 0) else 0
	playtimeSyncedClock = os.clock()
	if playtimeTile then playtimeTile.ValueLabel.Text = formatPlaytime(basePlaytimeSeconds) end
	if killsTile then killsTile.ValueLabel.Text = AnimeTheme.FormatCompact(if achs then (achs.MonstersKilled or 0) else 0) end
	if towerTile then towerTile.ValueLabel.Text = string.format("Floor %d", math.max(1, profile.HighestTowerFloor or 1)) end
	if bossesTile then bossesTile.ValueLabel.Text = AnimeTheme.FormatNumber(if achs then (achs.TotalBossesCleared or 0) else 0) end
	if summonsTile then summonsTile.ValueLabel.Text = AnimeTheme.FormatCompact(if achs then (achs.TotalSummons or 0) else 0) end

	local discoveredMap = profile.DiscoveredIndex or {}
	local totalDisc, totalBase = 0, 0
	local seenIds: { [string]: boolean } = {}
	for _, def in pairs(GameConfig.Units) do
		if def.IsBaseIndexUnit == true and not seenIds[def.Id] then
			seenIds[def.Id] = true
			totalBase += 1
			if discoveredMap[def.Id] == true then
				totalDisc += 1
			end
		end
	end
	if indexTile then
		indexTile.ValueLabel.Text = string.format("%d / %d", totalDisc, totalBase)
	end

	local currs = (profile.Currencies or {}) :: { [string]: number }
	for _, spec in ipairs(CURRENCY_DISPLAY) do
		local lbl = currencyValueLabels[spec.Key]
		if lbl then
			lbl.Text = AnimeTheme.FormatCompact(math.max(0, math.floor(tonumber(currs[spec.Key]) or 0)))
		end
	end
end

function ProfileModalUI.Init(_controllers: any)
	if initialized then
		return
	end
	initialized = true

	local shell = UIComponents.CreateModalShell({
		ModalId = "Profile",
		Title = "COMMANDER PROFILE",
		GlowTheme = "Profile",
		TransitionMode = "ScalePop",
		Size = UDim2.fromOffset(880, 510),
		OnOpened = function()
			refreshProfile()
			startPlaytimeTicker()
		end,
		OnClosed = function()
			stopPlaytimeTicker()
		end,
	})
	modalShell = shell

	local content = shell.ContentArea

	-- =========================================================================
	-- LEFT COLUMN (34%): COMMANDER IDENTITY CARD
	-- =========================================================================
	local leftCard = createCleanSurface(
		content,
		UDim2.new(0.34, -8, 1, 0),
		UDim2.fromOffset(0, 0),
		COLOR_OBSIDIAN_CARD,
		0.08,
		UDim.new(0, 10),
		46,
		COLOR_SUBTLE_BORDER,
		1.2,
		0.35
	)

	-- Framed Square Avatar with Orbiting Violet Luminance Wave + Straddling Corner Level Badge
	local avatarHolder = Instance.new("Frame")
	avatarHolder.Name = "AvatarFrame"
	avatarHolder.AnchorPoint = Vector2.new(0.5, 0)
	avatarHolder.Position = UDim2.new(0.5, 0, 0, 14)
	avatarHolder.Size = UDim2.fromOffset(86, 86)
	avatarHolder.BackgroundColor3 = COLOR_EMPTY_SLOT
	avatarHolder.BackgroundTransparency = 0.04
	avatarHolder.BorderSizePixel = 0
	avatarHolder.ClipsDescendants = false
	avatarHolder.ZIndex = 48
	avatarHolder.Parent = leftCard
	AnimeTheme.AddCorner(avatarHolder, UDim.new(0, 12))

	local avStroke = Instance.new("UIStroke")
	avStroke.Name = "AvatarOrbitStroke"
	avStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	avStroke.LineJoinMode = Enum.LineJoinMode.Round
	avStroke.Color = Color3.new(1, 1, 1)
	avStroke.Thickness = 2.4
	avStroke.Transparency = 0
	avStroke.Parent = avatarHolder
	LivingUIMotion.AttachRotatingGradient(avStroke, LivingUIMotion.Palettes.VioletOrbit, 75, 45)

	local avClip = Instance.new("Frame")
	avClip.Name = "AvatarClip"
	avClip.Size = UDim2.fromScale(1, 1)
	avClip.BackgroundColor3 = COLOR_EMPTY_SLOT
	avClip.BackgroundTransparency = 0.04
	avClip.BorderSizePixel = 0
	avClip.ClipsDescendants = true
	avClip.ZIndex = 48
	avClip.Parent = avatarHolder
	AnimeTheme.AddCorner(avClip, UDim.new(0, 11))

	createRadialGlow(avClip, AnimeTheme.Colors.Profile.Neon, UDim2.fromOffset(82, 82), UDim2.fromScale(0.5, 0.5), 48, 0.72, 0.68)

	local avImg = Instance.new("ImageLabel")
	avImg.Name = "PlayerHeadshot"
	avImg.Size = UDim2.fromScale(1, 1)
	avImg.BackgroundTransparency = 1
	avImg.BorderSizePixel = 0
	avImg.ZIndex = 49
	avImg.Parent = avClip
	AnimeTheme.AddCorner(avImg, UDim.new(0, 10))
	avatarImg = avImg

	-- Level badge straddling bottom-right corner of square avatar
	local avLvBadge = Instance.new("Frame")
	avLvBadge.Name = "AvatarLevelBadge"
	avLvBadge.AnchorPoint = Vector2.new(0.5, 0.5)
	avLvBadge.Position = UDim2.new(1, -2, 1, -2)
	avLvBadge.Size = UDim2.fromOffset(0, 20)
	avLvBadge.AutomaticSize = Enum.AutomaticSize.X
	avLvBadge.BackgroundColor3 = Color3.fromHex("#0A090B")
	avLvBadge.BackgroundTransparency = 0.04
	avLvBadge.BorderSizePixel = 0
	avLvBadge.ZIndex = 53
	avLvBadge.Parent = avatarHolder
	AnimeTheme.AddCorner(avLvBadge, UDim.new(0, 6))
	local avLvStroke = Instance.new("UIStroke")
	avLvStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	avLvStroke.Color = COLOR_POWER_YELLOW
	avLvStroke.Thickness = 1.5
	avLvStroke.Parent = avLvBadge
	local avLvPad = Instance.new("UIPadding")
	avLvPad.PaddingLeft = UDim.new(0, 6)
	avLvPad.PaddingRight = UDim.new(0, 6)
	avLvPad.Parent = avLvBadge

	local avLvLbl = Instance.new("TextLabel")
	avLvLbl.Size = UDim2.fromScale(0, 1)
	avLvLbl.AutomaticSize = Enum.AutomaticSize.X
	avLvLbl.BackgroundTransparency = 1
	avLvLbl.Font = Enum.Font.BuilderSansExtraBold
	avLvLbl.TextSize = 11
	avLvLbl.TextColor3 = COLOR_POWER_YELLOW
	avLvLbl.Text = "LV.1"
	avLvLbl.ZIndex = 54
	avLvLbl.Parent = avLvBadge
	AnimeTheme.ApplyTextStroke(avLvLbl, 1.8, Color3.new(0, 0, 0))
	avatarLevelLabel = avLvLbl

	UIComponents.BindHoverTooltip(avatarHolder, function(): UIComponents.HoverTooltipSpec
		local prof = UIComponents.GetProfile()
		local sLv = if prof then math.max(1, prof.SoulTowerLevel or 1) else 1
		local fLv = if prof then math.max(1, prof.ForgeLevel or 1) else 1
		local bestFl = if prof then math.max(1, prof.HighestTowerFloor or 1) else 1
		return {
			Owner = avatarHolder,
			Title = localPlayer.DisplayName,
			Subtitle = "@" .. localPlayer.Name,
			SubtitleColor = AnimeTheme.Colors.Profile.Light,
			Description = "Multiverse Squad Commander profile. Level up Soul Tower and Forge to scale every deployed hero.",
			IconKey = "Nav_Profile",
			IconTint = AnimeTheme.Colors.Profile.Light,
			AccentColor = AnimeTheme.Colors.Profile.Neon,
			Stats = {
				{ Label = "SOUL LV", Value = tostring(sLv), Color = COLOR_POWER_YELLOW },
				{ Label = "FORGE LV", Value = tostring(fLv), Color = COLOR_KILLS_EMERALD },
				{ Label = "TOWER", Value = "Fl." .. tostring(bestFl), Color = COLOR_TOWER_SKY },
			},
			FooterText = "Commander ID #" .. tostring(localPlayer.UserId),
		}
	end)

	task.spawn(function()
		local ok, thumb = pcall(function()
			return Players:GetUserThumbnailAsync(localPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
		end)
		if ok and type(thumb) == "string" and thumb ~= "" and avatarImg then
			avatarImg.Image = thumb
		end
	end)

	-- Bold white player identity (2px #000000 stroke) + @handle in stroke-free clean muted #9CA3AF
	local nameLbl = makeConstrainedLabel(
		leftCard,
		localPlayer.DisplayName,
		UDim2.fromOffset(12, 108),
		UDim2.new(1, -24, 0, 26),
		Enum.Font.BuilderSansExtraBold,
		22,
		14,
		COLOR_MISC_WHITE,
		Enum.TextXAlignment.Center,
		48
	)
	AnimeTheme.ApplyTextStroke(nameLbl, 2.0, Color3.new(0, 0, 0))
	displayNameLabel = nameLbl

	subIdentityLabel = makeConstrainedLabel(
		leftCard,
		string.format("@%s  |  Soul Lv.1  |  Forge Lv.1", localPlayer.Name),
		UDim2.fromOffset(12, 135),
		UDim2.new(1, -24, 0, 18),
		Enum.Font.BuilderSansMedium,
		12,
		9,
		COLOR_MUTED_HANDLE,
		Enum.TextXAlignment.Center,
		48
	)

	-- Hero Combat Power Spotlight (Power / Level = #FACC15 Yellow)
	local cpSpotlight = createCleanSurface(
		leftCard,
		UDim2.new(1, -28, 0, 72),
		UDim2.fromOffset(14, 160),
		COLOR_OBSIDIAN_CARD,
		0.05,
		UDim.new(0, 10),
		48,
		COLOR_POWER_YELLOW,
		1.4,
		0.35,
		true
	)
	cpSpotlight.ClipsDescendants = true
	createRadialGlow(cpSpotlight, COLOR_POWER_YELLOW, UDim2.fromOffset(150, 80), UDim2.fromScale(0.5, 0.6), 48, 0.84, 0.82)

	local cpHeaderWrap = Instance.new("Frame")
	cpHeaderWrap.AnchorPoint = Vector2.new(0.5, 0)
	cpHeaderWrap.Position = UDim2.new(0.5, 0, 0, 8)
	cpHeaderWrap.AutomaticSize = Enum.AutomaticSize.X
	cpHeaderWrap.Size = UDim2.fromOffset(0, 16)
	cpHeaderWrap.BackgroundTransparency = 1
	cpHeaderWrap.ZIndex = 50
	cpHeaderWrap.Parent = cpSpotlight
	local cpHdrLayout = Instance.new("UIListLayout")
	cpHdrLayout.FillDirection = Enum.FillDirection.Horizontal
	cpHdrLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	cpHdrLayout.Padding = UDim.new(0, 5)
	cpHdrLayout.SortOrder = Enum.SortOrder.LayoutOrder
	cpHdrLayout.Parent = cpHeaderWrap

	local cpIcon = AnimeIcons.CreateImage(cpHeaderWrap, "Stat_DMG", {
		Name = "CombatPowerSwordIcon",
		Size = UDim2.fromOffset(14, 14),
		Tint = COLOR_POWER_YELLOW,
		DropShadow = false,
		ZIndex = 51,
	})
	if cpIcon then
		cpIcon.LayoutOrder = 1
	end

	local cpHdrLbl = Instance.new("TextLabel")
	cpHdrLbl.LayoutOrder = 2
	cpHdrLbl.AutomaticSize = Enum.AutomaticSize.X
	cpHdrLbl.Size = UDim2.fromOffset(0, 14)
	cpHdrLbl.BackgroundTransparency = 1
	cpHdrLbl.Font = Enum.Font.BuilderSansBold
	cpHdrLbl.TextSize = 11
	cpHdrLbl.TextColor3 = COLOR_MUTED_HANDLE
	cpHdrLbl.Text = "TOTAL COMBAT POWER"
	cpHdrLbl.ZIndex = 51
	cpHdrLbl.Parent = cpHeaderWrap

	local cpVal = makeConstrainedLabel(
		cpSpotlight,
		"0",
		UDim2.fromOffset(8, 25),
		UDim2.new(1, -16, 0, 38),
		Enum.Font.BuilderSansExtraBold,
		32,
		18,
		COLOR_POWER_YELLOW,
		Enum.TextXAlignment.Center,
		50
	)
	AnimeTheme.ApplyTextStroke(cpVal, 2.0, Color3.new(0, 0, 0))
	powerTile = { ValueLabel = cpVal }

	-- 2x2 Compact Identity Grid (Tower=#60A5FA, Playtime/Misc=#FFFFFF)
	local leftGrid = Instance.new("Frame")
	leftGrid.Position = UDim2.fromOffset(14, 242)
	leftGrid.Size = UDim2.new(1, -28, 0, 114)
	leftGrid.BackgroundTransparency = 1
	leftGrid.ZIndex = 48
	leftGrid.Parent = leftCard
	local lgLayout = Instance.new("UIGridLayout")
	lgLayout.CellSize = UDim2.new(0.48, 0, 0, 52)
	lgLayout.CellPadding = UDim2.fromOffset(8, 8)
	lgLayout.SortOrder = Enum.SortOrder.LayoutOrder
	lgLayout.Parent = leftGrid

	towerTile = createStatTile(leftGrid, 1, "BEST FLOOR", COLOR_TOWER_SKY, false, 16, "Achieve_Trial", COLOR_TOWER_SKY)
	playtimeTile = createStatTile(leftGrid, 2, "PLAYTIME", COLOR_MISC_WHITE, false, 16, "Achieve_Online", Color3.fromHex("#E2E8F0"))
	unitBagTile = createStatTile(leftGrid, 3, "UNIT BAG", COLOR_MISC_WHITE, false, 15, "Units", Color3.fromHex("#C084FC"))
	equipBagTile = createStatTile(leftGrid, 4, "GEAR BAG", COLOR_MISC_WHITE, false, 15, "Equip_Armor", Color3.fromHex("#5CE1FF"))

	-- Currencies Dock at bottom of Left Card
	local currGrid = Instance.new("Frame")
	currGrid.AnchorPoint = Vector2.new(0, 1)
	currGrid.Position = UDim2.new(0, 14, 1, -12)
	currGrid.Size = UDim2.new(1, -28, 0, 50)
	currGrid.BackgroundTransparency = 1
	currGrid.ZIndex = 48
	currGrid.Parent = leftCard
	local cLayout = Instance.new("UIGridLayout")
	cLayout.CellSize = UDim2.new(0.48, 0, 0, 50)
	cLayout.CellPadding = UDim2.fromOffset(8, 0)
	cLayout.SortOrder = Enum.SortOrder.LayoutOrder
	cLayout.Parent = currGrid

	for idx, spec in ipairs(CURRENCY_DISPLAY) do
		local card = createCleanSurface(
			currGrid,
			UDim2.fromOffset(100, 50),
			UDim2.fromOffset(0, 0),
			COLOR_OBSIDIAN_CARD,
			0.06,
			UDim.new(0, 10),
			49,
			COLOR_SUBTLE_BORDER,
			1.3,
			0.24,
			true
		)
		card.LayoutOrder = idx

		AnimeIcons.CreateImage(card, spec.ArtKey, {
			Name = "CurrIconAI",
			Position = UDim2.fromOffset(9, 15),
			Size = UDim2.fromOffset(20, 20),
			DropShadow = true,
			ZIndex = 51,
		})

		makeConstrainedLabel(
			card,
			spec.Label,
			UDim2.fromOffset(35, 6),
			UDim2.new(1, -41, 0, 12),
			Enum.Font.BuilderSansMedium,
			10,
			8,
			COLOR_MUTED_HANDLE,
			Enum.TextXAlignment.Left,
			51
		)

		local vLbl = makeConstrainedLabel(
			card,
			"0",
			UDim2.fromOffset(35, 20),
			UDim2.new(1, -41, 0, 22),
			Enum.Font.BuilderSansExtraBold,
			16,
			11,
			spec.Color,
			Enum.TextXAlignment.Left,
			51
		)
		AnimeTheme.ApplyTextStroke(vLbl, 1.6, Color3.new(0, 0, 0))
		currencyValueLabels[spec.Key] = vLbl
	end

	-- =========================================================================
	-- RIGHT COLUMN (66%): SQUAD SHOWCASE + CHECKPOINTS + KEY RECORDS
	-- =========================================================================
	local rightCol = Instance.new("Frame")
	rightCol.Position = UDim2.new(0.34, 8, 0, 0)
	rightCol.Size = UDim2.new(0.66, -8, 1, 0)
	rightCol.BackgroundTransparency = 1
	rightCol.ZIndex = 46
	rightCol.Parent = content

	local rightLayout = Instance.new("UIListLayout")
	rightLayout.FillDirection = Enum.FillDirection.Vertical
	rightLayout.Padding = UDim.new(0, 10)
	rightLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rightLayout.Parent = rightCol

	-- 1. ACTIVE SQUAD SHOWCASE (Height 216)
	local squadCard = createCleanSurface(
		rightCol,
		UDim2.new(1, 0, 0, 216),
		UDim2.fromOffset(0, 0),
		COLOR_OBSIDIAN_CARD,
		0.08,
		UDim.new(0, 10),
		47,
		COLOR_SUBTLE_BORDER,
		1.2,
		0.35
	)
	squadCard.LayoutOrder = 1

	AnimeIcons.CreateImage(squadCard, "Units", {
		Name = "SquadShowcaseIcon",
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.fromOffset(18, 18),
		Tint = AnimeTheme.Colors.Profile.Light,
		DropShadow = false,
		ZIndex = 49,
	})

	local squadTitle = makeConstrainedLabel(
		squadCard,
		"ACTIVE SQUAD SHOWCASE",
		UDim2.fromOffset(37, 10),
		UDim2.fromOffset(195, 18),
		Enum.Font.BuilderSansExtraBold,
		12,
		10,
		COLOR_MISC_WHITE,
		Enum.TextXAlignment.Left,
		49
	)
	AnimeTheme.ApplyTextStroke(squadTitle, 1.6, Color3.new(0, 0, 0))

	squadSummaryLabel = makeConstrainedLabel(
		squadCard,
		"Squad 0 / 4  |  Best Floor 1 / 60",
		UDim2.new(1, -240, 0, 10),
		UDim2.fromOffset(226, 18),
		Enum.Font.BuilderSansMedium,
		11,
		9,
		COLOR_MUTED_HANDLE,
		Enum.TextXAlignment.Right,
		49
	)

	local s1Grid = Instance.new("Frame")
	s1Grid.Position = UDim2.fromOffset(14, 34)
	s1Grid.Size = UDim2.new(1, -28, 0, 50)
	s1Grid.BackgroundTransparency = 1
	s1Grid.ZIndex = 48
	s1Grid.Parent = squadCard
	local s1Layout = Instance.new("UIGridLayout")
	s1Layout.CellSize = UDim2.new(0.322, 0, 0, 50)
	s1Layout.CellPadding = UDim2.fromOffset(8, 0)
	s1Layout.SortOrder = Enum.SortOrder.LayoutOrder
	s1Layout.Parent = s1Grid

	dmgTile = createStatTile(s1Grid, 1, "SQUAD DMG", COLOR_POWER_YELLOW, true, 19, "Stat_DMG", COLOR_POWER_YELLOW)
	hpTile = createStatTile(s1Grid, 2, "SQUAD HP", COLOR_KILLS_EMERALD, true, 19, "Stat_HP", COLOR_KILLS_EMERALD)
	spdTile = createStatTile(s1Grid, 3, "AVG SPD", COLOR_TOWER_SKY, true, 19, "Stat_SPD", COLOR_TOWER_SKY)

	local teamFrame = Instance.new("Frame")
	teamFrame.Position = UDim2.fromOffset(14, 94)
	teamFrame.Size = UDim2.new(1, -28, 0, 110)
	teamFrame.BackgroundTransparency = 1
	teamFrame.ZIndex = 48
	teamFrame.Parent = squadCard
	teamRosterFrame = teamFrame

	local teamLayout = Instance.new("UIGridLayout")
	teamLayout.CellSize = UDim2.new(0.188, 0, 0, 110)
	teamLayout.CellPadding = UDim2.fromOffset(7, 0)
	teamLayout.SortOrder = Enum.SortOrder.LayoutOrder
	teamLayout.Parent = teamFrame

	-- 2. TOWER CHECKPOINTS & PASSES (Height 80, radial spotlights + hover tooltips)
	local badgesCard = createCleanSurface(
		rightCol,
		UDim2.new(1, 0, 0, 80),
		UDim2.fromOffset(0, 0),
		COLOR_OBSIDIAN_CARD,
		0.08,
		UDim.new(0, 10),
		47,
		COLOR_SUBTLE_BORDER,
		1.2,
		0.35
	)
	badgesCard.LayoutOrder = 2

	AnimeIcons.CreateImage(badgesCard, "Achieve_Trial", {
		Name = "TowerRowIcon",
		Position = UDim2.fromOffset(14, 16),
		Size = UDim2.fromOffset(15, 15),
		Tint = COLOR_TOWER_SKY,
		DropShadow = false,
		ZIndex = 49,
	})
	makeConstrainedLabel(
		badgesCard,
		"TOWER CP",
		UDim2.fromOffset(33, 12),
		UDim2.fromOffset(62, 24),
		Enum.Font.BuilderSansBold,
		10,
		8,
		COLOR_MUTED_HANDLE,
		Enum.TextXAlignment.Left,
		49
	)
	local cpGrid = Instance.new("Frame")
	cpGrid.Position = UDim2.fromOffset(96, 11)
	cpGrid.Size = UDim2.new(1, -110, 0, 26)
	cpGrid.BackgroundTransparency = 1
	cpGrid.ZIndex = 48
	cpGrid.Parent = badgesCard
	local cpLayout = Instance.new("UIGridLayout")
	cpLayout.CellSize = UDim2.new(0.236, 0, 1, 0)
	cpLayout.CellPadding = UDim2.fromOffset(6, 0)
	cpLayout.SortOrder = Enum.SortOrder.LayoutOrder
	cpLayout.Parent = cpGrid

	for idx, spec in ipairs(CHECKPOINT_BADGES) do
		local badge, stroke = createCleanSurface(
			cpGrid,
			UDim2.fromOffset(72, 26),
			UDim2.fromOffset(0, 0),
			COLOR_EMPTY_SLOT,
			0.30,
			UDim.new(0, 8),
			49,
			COLOR_SUBTLE_BORDER,
			1.3,
			0.45,
			true
		)
		badge.LayoutOrder = idx
		badge.ClipsDescendants = true

		local halo, core = createRadialGlow(badge, spec.Color, UDim2.fromOffset(58, 34), UDim2.fromScale(0.5, 0.5), 49, 0.94, 0.96)

		local cpIcon = AnimeIcons.CreateImage(badge, "Icon_LockClosed", {
			Name = "CPBadgeIcon",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 7, 0.5, 0),
			Size = UDim2.fromOffset(13, 13),
			Tint = COLOR_MUTED_HANDLE,
			DropShadow = false,
			ZIndex = 51,
		})

		local lbl = makeConstrainedLabel(
			badge,
			spec.ShortName,
			UDim2.fromOffset(22, 0),
			UDim2.new(1, -26, 1, 0),
			Enum.Font.BuilderSansExtraBold,
			11,
			8,
			COLOR_MUTED_HANDLE,
			Enum.TextXAlignment.Center,
			51
		)
		AnimeTheme.ApplyTextStroke(lbl, 1.5, Color3.new(0, 0, 0))

		cpBadgeRefs[spec.Floor] = {
			Frame = badge,
			Label = lbl,
			Icon = cpIcon,
			Stroke = stroke :: UIStroke,
			Spotlight = halo,
			SpotCore = core,
			Spec = spec,
		}

		UIComponents.BindHoverTooltip(badge, function(): UIComponents.HoverTooltipSpec
			local prof = UIComponents.GetProfile()
			local cps = if prof and prof.UnlockedCheckpoints then prof.UnlockedCheckpoints else {}
			local unlocked = (spec.Floor == 1) or (cps[spec.Floor] == true)
			return {
				Owner = badge,
				Title = string.format("Tower Checkpoint — Floor %d", spec.Floor),
				Subtitle = if unlocked then "CHECKPOINT UNLOCKED" else "CHECKPOINT LOCKED",
				SubtitleColor = if unlocked then COLOR_KILLS_EMERALD else COLOR_MUTED_HANDLE,
				Description = if spec.Floor == 1
					then "Default Tower entrance checkpoint. Always available to start new Tactical Tower runs."
					else string.format("Allows starting Tower runs directly at Floor %d after defeating the Floor %d Boss.", spec.Floor, spec.Floor - 1),
				IconKey = "Teleport",
				IconTint = spec.Color,
				AccentColor = spec.Color,
				Tags = {
					{ Text = "FLOOR " .. tostring(spec.Floor), Color = spec.Color },
					{ Text = if unlocked then "ACTIVE" else "LOCKED", Color = if unlocked then COLOR_KILLS_EMERALD else COLOR_MUTED_HANDLE },
				},
				FooterText = if unlocked
					then "Available at the Tower Portal"
					else string.format("Defeat Floor %d Boss to unlock", spec.Floor - 1),
			}
		end)
	end

	AnimeIcons.CreateImage(badgesCard, "Store", {
		Name = "PassesRowIcon",
		Position = UDim2.fromOffset(14, 49),
		Size = UDim2.fromOffset(15, 15),
		Tint = COLOR_POWER_YELLOW,
		DropShadow = false,
		ZIndex = 49,
	})
	makeConstrainedLabel(
		badgesCard,
		"PASSES",
		UDim2.fromOffset(33, 45),
		UDim2.fromOffset(62, 24),
		Enum.Font.BuilderSansBold,
		10,
		8,
		COLOR_MUTED_HANDLE,
		Enum.TextXAlignment.Left,
		49
	)
	local gpGrid = Instance.new("Frame")
	gpGrid.Position = UDim2.fromOffset(96, 44)
	gpGrid.Size = UDim2.new(1, -110, 0, 26)
	gpGrid.BackgroundTransparency = 1
	gpGrid.ZIndex = 48
	gpGrid.Parent = badgesCard
	local gpLayout = Instance.new("UIGridLayout")
	gpLayout.CellSize = UDim2.new(0.320, 0, 1, 0)
	gpLayout.CellPadding = UDim2.fromOffset(6, 0)
	gpLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gpLayout.Parent = gpGrid

	for idx, spec in ipairs(GAMEPASS_BADGES) do
		local badge, stroke = createCleanSurface(
			gpGrid,
			UDim2.fromOffset(100, 26),
			UDim2.fromOffset(0, 0),
			COLOR_EMPTY_SLOT,
			0.30,
			UDim.new(0, 8),
			49,
			COLOR_SUBTLE_BORDER,
			1.3,
			0.45,
			true
		)
		badge.LayoutOrder = idx
		badge.ClipsDescendants = true

		local halo, core = createRadialGlow(badge, spec.Color, UDim2.fromOffset(74, 34), UDim2.fromScale(0.5, 0.5), 49, 0.94, 0.96)

		local gpIcon = AnimeIcons.CreateImage(badge, spec.ArtKey, {
			Name = "GPBadgeIcon",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 7, 0.5, 0),
			Size = UDim2.fromOffset(14, 14),
			Tint = COLOR_MUTED_HANDLE,
			DropShadow = false,
			ZIndex = 51,
		})

		local lbl = makeConstrainedLabel(
			badge,
			spec.ShortName,
			UDim2.fromOffset(23, 0),
			UDim2.new(1, -27, 1, 0),
			Enum.Font.BuilderSansExtraBold,
			11,
			8,
			COLOR_MUTED_HANDLE,
			Enum.TextXAlignment.Center,
			51
		)
		AnimeTheme.ApplyTextStroke(lbl, 1.5, Color3.new(0, 0, 0))

		gpBadgeRefs[spec.Key] = {
			Frame = badge,
			Label = lbl,
			Icon = gpIcon,
			Stroke = stroke :: UIStroke,
			Spotlight = halo,
			SpotCore = core,
			Spec = spec,
		}

		UIComponents.BindHoverTooltip(badge, function(): UIComponents.HoverTooltipSpec
			local prof = UIComponents.GetProfile()
			local owned = prof ~= nil and prof.OwnedGamepasses ~= nil and prof.OwnedGamepasses[spec.Key] == true
			local gpCfg = (GameConfig.Monetization.Gamepasses :: { [string]: any })[spec.Key]
			local gpName = if gpCfg and gpCfg.Name then tostring(gpCfg.Name) else spec.ShortName
			local gpDesc = if gpCfg and gpCfg.Description then tostring(gpCfg.Description) else "Permanent Account Gamepass."
			local robux = if gpCfg and gpCfg.Robux then gpCfg.Robux else 0
			return {
				Owner = badge,
				Title = gpName,
				Subtitle = if owned then "OWNED GAMEPASS" else "NOT OWNED",
				SubtitleColor = if owned then COLOR_KILLS_EMERALD else COLOR_POWER_YELLOW,
				Description = gpDesc,
				IconKey = spec.ArtKey,
				IconTint = spec.Color:Lerp(Color3.new(1, 1, 1), 0.40),
				AccentColor = spec.Color,
				Tags = {
					{ Text = "GAMEPASS", Color = spec.Color },
					{ Text = if owned then "ACTIVE" else "STORE", Color = if owned then COLOR_KILLS_EMERALD else COLOR_POWER_YELLOW },
				},
				FooterText = if owned
					then "Permanent upgrade active on your profile"
					else string.format("Available in Store [F] • %s R$", AnimeTheme.FormatNumber(robux)),
			}
		end)
	end

	-- 3. KEY RECORDS & BONUSES (6 semantic color-coded tiles, Height 116)
	local recordsCard = createCleanSurface(
		rightCol,
		UDim2.new(1, 0, 0, 116),
		UDim2.fromOffset(0, 0),
		COLOR_OBSIDIAN_CARD,
		0.08,
		UDim.new(0, 10),
		47,
		COLOR_SUBTLE_BORDER,
		1.2,
		0.35
	)
	recordsCard.LayoutOrder = 3

	local rGrid = Instance.new("Frame")
	rGrid.Position = UDim2.fromOffset(14, 10)
	rGrid.Size = UDim2.new(1, -28, 1, -20)
	rGrid.BackgroundTransparency = 1
	rGrid.ZIndex = 48
	rGrid.Parent = recordsCard
	local rLayout = Instance.new("UIGridLayout")
	rLayout.CellSize = UDim2.new(0.322, 0, 0, 44)
	rLayout.CellPadding = UDim2.fromOffset(8, 8)
	rLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rLayout.Parent = rGrid

	killsTile = createStatTile(rGrid, 1, "MONSTERS KILLED", COLOR_KILLS_EMERALD, false, 16, "Achieve_Kills", COLOR_KILLS_EMERALD)
	bossesTile = createStatTile(rGrid, 2, "BOSSES DEFEATED", COLOR_KILLS_EMERALD, false, 16, "Achieve_Raids", COLOR_KILLS_EMERALD)
	summonsTile = createStatTile(rGrid, 3, "TOTAL SUMMONS", COLOR_TOWER_SKY, false, 16, "Achieve_Eggs", COLOR_TOWER_SKY)
	indexTile = createStatTile(rGrid, 4, "INDEX DISCOVERED", COLOR_TOWER_SKY, false, 16, "Index", COLOR_TOWER_SKY)
	globalDmgTile = createStatTile(rGrid, 5, "GLOBAL DMG BONUS", COLOR_POWER_YELLOW, false, 16, "Stat_DMG", COLOR_POWER_YELLOW)
	luckBonusTile = createStatTile(rGrid, 6, "LUCK BONUS", COLOR_MISC_WHITE, false, 16, "Skill", COLOR_POWER_YELLOW)
end

function ProfileModalUI.Start()
	if started then
		return
	end
	started = true

	UIComponents.EnsureProfileSyncStarted()
	UIComponents.OnProfileChanged(function()
		if modalShell and modalShell.IsOpen() then
			refreshProfile()
		end
	end)
	UIComponents.OnBuffsChanged(function()
		if modalShell and modalShell.IsOpen() then
			refreshProfile()
		end
	end)
end

return ProfileModalUI

