--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

local AnimeTheme = require(script.Parent.AnimeTheme)
local UITheme = require(script.Parent.UITheme)
local GlassPrimitives = require(script.Parent.InventoryHub.GlassPrimitives)
local AnimeIcons = require(script.Parent.AnimeIcons)
local LivingUIMotion = require(script.Parent.LivingUIMotion)
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)
local UIComponents = require(script.Parent.UIComponents)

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
	Spec: T,
}

type StatTileRef = {
	ValueLabel: TextLabel,
}


-- HSR cold-glass register (docs/UI_STYLE_BIBLE.md §1): every color routes
-- through UITheme.Palette; no literal colors live in this file.
local COLOR_POWER_YELLOW = UITheme.Palette.Text.Gold
local COLOR_KILLS_EMERALD = UITheme.Palette.Text.Green
local COLOR_TOWER_SKY = UITheme.Palette.Text.Cyan
local COLOR_TEXT_WHITE = UITheme.Palette.Text.Primary
local COLOR_MUTED = UITheme.Palette.Text.Muted
local COLOR_DIM_LABEL = UITheme.Palette.Text.Faint

local GAMEPASS_BADGES: { GamepassBadgeSpec } = {
	{ Key = "GP_ExtraSquadSlots", ShortName = "+1 Squad", ArtKey = "Store_SquadSlots", Color = UITheme.Palette.Accents.Cyan.Base },
	{ Key = "GP_RemoteEggAndMulti", ShortName = "Remote Banner", ArtKey = "Store_RemoteSummon", Color = UITheme.Palette.Accents.Purple.Base },
	{ Key = "GP_LuckyMiner", ShortName = "Lucky Miner", ArtKey = "Store_MineOre", Color = UITheme.Palette.Accents.Bronze.Base },
}

local CURRENCY_DISPLAY: { { Key: string, ArtKey: string, Color: Color3 } } = {
	{ Key = "TowerCoin", ArtKey = "Profile_TowerCoin", Color = UITheme.Palette.Text.Gold },
	{ Key = "Gems", ArtKey = "Summon_GemCrystal", Color = UITheme.Palette.Text.Cyan },
}

local ProfileModalUI = {}

local initialized = false
local started = false
local localPlayer = Players.LocalPlayer

local modalShell: UIComponents.ModalShellHandle? = nil
local avatarImg: ImageLabel? = nil
local avatarLevelLabel: TextLabel? = nil
local displayNameLabel: TextLabel? = nil
local handleLabel: TextLabel? = nil
local rankTitleLabel: TextLabel? = nil
local soulPillLabel: TextLabel? = nil
local forgePillLabel: TextLabel? = nil
local buffStatusLabel: TextLabel? = nil
local gpBadgeRefs: { [string]: BadgeVisualRef<GamepassBadgeSpec> } = {}


local powerTile: StatTileRef? = nil
local towerTile: StatTileRef? = nil
local towerSubLabel: TextLabel? = nil
local towerFillBar: Frame? = nil
local indexFillBar: Frame? = nil
local towerPctLbl: TextLabel? = nil
local indexPctLbl: TextLabel? = nil
local playtimeTile: StatTileRef? = nil
local currencyValueLabels: { [string]: TextLabel } = {}

local squadCountPillLabel: TextLabel? = nil
local teamRosterFrame: Frame? = nil
local lastTeamSig = ""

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

local function getCommanderRank(bestFloor: number, totalSummons: number): (string, Color3)
	if bestFloor >= 50 then
		return "FLOOR SOVEREIGN", UITheme.Palette.Accents.Gold.Base
	elseif bestFloor >= 30 or totalSummons >= 100 then
		return "ELITE COMMANDER", UITheme.Palette.Accents.Purple.Base
	elseif bestFloor >= 10 or totalSummons >= 20 then
		return "TOWER CHALLENGER", UITheme.Palette.Accents.Cyan.Base
	end
	return "SQUAD VANGUARD", UITheme.Palette.Text.Green
end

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
	lbl.TextStrokeTransparency = 1
	lbl.Text = text
	lbl.ZIndex = zIndex
	lbl.Parent = parent

	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = minTextSize
	constraint.MaxTextSize = maxTextSize
	constraint.Parent = lbl

	return lbl
end

local function attachSubtleHover(frame: Frame, restColor: Color3, hoverColor: Color3)
	local hoverTweenInfo = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	frame.MouseEnter:Connect(function()
		TweenService:Create(frame, hoverTweenInfo, { BackgroundColor3 = hoverColor }):Play()
	end)
	frame.MouseLeave:Connect(function()
		TweenService:Create(frame, hoverTweenInfo, { BackgroundColor3 = restColor }):Play()
	end)
end

local function createSectionPlate(parent: Instance, size: UDim2, pos: UDim2, zIndex: number): Frame
	-- HSR cold glass plate: Surfaces.Glass + uniform 1px Hairline stroke.
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = UITheme.Palette.Surfaces.Glass
	f.BackgroundTransparency = 0.12
	f.BorderSizePixel = 0
	f.ZIndex = zIndex
	f.Parent = parent
	AnimeTheme.AddCorner(f, UITheme.Radii.Panel)

	local glassGrad = Instance.new("UIGradient")
	glassGrad.Rotation = UITheme.Gradients.Glass.Rotation
	glassGrad.Color = UITheme.Gradients.Glass.Color
	glassGrad.Parent = f

	local st = Instance.new("UIStroke")
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.LineJoinMode = Enum.LineJoinMode.Round
	st.Color = UITheme.StrokePresets.Hairline.Color
	st.Thickness = UITheme.StrokePresets.Hairline.Thickness
	st.Transparency = UITheme.StrokePresets.Hairline.Transparency
	st.Parent = f

	return f
end

local function createAmbientWash(parent: Instance, color: Color3, zIndex: number, topAlpha: number): Frame
	local wash = Instance.new("Frame")
	wash.Name = "AmbientWash"
	wash.Size = UDim2.fromScale(1, 1)
	wash.BackgroundColor3 = color
	wash.BackgroundTransparency = 0
	wash.BorderSizePixel = 0
	wash.Active = false
	wash.ZIndex = zIndex
	wash.Parent = parent
	AnimeTheme.AddCorner(wash, UDim.new(0, 10))

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, topAlpha),
		NumberSequenceKeypoint.new(0.55, 0.94),
		NumberSequenceKeypoint.new(1.00, 1.00),
	})
	grad.Parent = wash
	return wash
end

local function createMicroPill(parent: Instance, text: string, accentColor: Color3, layoutOrder: number, pillHeight: number?, textSize: number?): TextLabel
	-- HSR badge: cold glass well + 1px neutral border; accent lives in the text only.
	local pill = Instance.new("Frame")
	pill.LayoutOrder = layoutOrder
	pill.Size = UDim2.fromOffset(0, pillHeight or 20)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
	pill.BackgroundTransparency = 0.15
	pill.BorderSizePixel = 0
	pill.ZIndex = 50
	pill.Parent = parent
	AnimeTheme.AddCorner(pill, UITheme.Radii.Chip)

	local st = Instance.new("UIStroke")
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Color = UITheme.StrokePresets.Hairline.Color
	st.Thickness = UITheme.StrokePresets.Hairline.Thickness
	st.Transparency = UITheme.StrokePresets.Hairline.Transparency
	st.Parent = pill

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = pill

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(0, 1)
	lbl.AutomaticSize = Enum.AutomaticSize.X
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.BuilderSansExtraBold
	lbl.TextSize = textSize or 10
	lbl.TextStrokeTransparency = 1
	lbl.TextColor3 = accentColor
	lbl.Text = text
	lbl.ZIndex = 51
	lbl.Parent = pill

	return lbl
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
			local rSpec = UITheme.Palette.AccentByRarity[rarity] or UITheme.Palette.AccentByRarity.Common
			local potColor = AnimeTheme.Colors.Potential[u.Potential] or COLOR_POWER_YELLOW
			local stats = StatCalculator.CalculateUnitFinalStats(u, profile, dmgBuffVal)

			-- Inventory-matching unit card: cold glass + 1px rarity edge.
			local card = Instance.new("Frame")
			card.Name = "SquadSlot_" .. tostring(slotIdx)
			card.LayoutOrder = slotIdx
			card.Size = UDim2.fromOffset(96, 128)
			card.BackgroundColor3 = UITheme.Palette.Surfaces.Glass
			card.BackgroundTransparency = 0.08
			card.BorderSizePixel = 0
			card.ClipsDescendants = true
			card.ZIndex = 49
			card.Parent = container
			AnimeTheme.AddCorner(card, UITheme.Radii.Slot)

			createAmbientWash(card, rSpec.Base, 49, 0.85)

			local cardStroke = Instance.new("UIStroke")
			cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			cardStroke.LineJoinMode = Enum.LineJoinMode.Round
			cardStroke.Thickness = 1
			cardStroke.Color = rSpec.Base
			cardStroke.Transparency = 0.25
			cardStroke.Parent = card

			if rarity == "Mythical" then
				local rbGrad = Instance.new("UIGradient")
				rbGrad.Rotation = 45
				rbGrad.Parent = cardStroke
				LivingUIMotion.AttachMythicRainbow(rbGrad, 54, (slotIdx - 1) * 55)
			end

			AnimeTheme.AttachCardHoverSnap(card, cardStroke)

			local portWrap = Instance.new("Frame")
			portWrap.Position = UDim2.fromOffset(5, 5)
			portWrap.Size = UDim2.new(1, -10, 1, -40)
			portWrap.BackgroundColor3 = UITheme.Palette.Surfaces.InsetDeep
			portWrap.BackgroundTransparency = 0.10
			portWrap.BorderSizePixel = 0
			portWrap.ClipsDescendants = true
			portWrap.ZIndex = 50
			portWrap.Parent = card
			AnimeTheme.AddCorner(portWrap, UDim.new(0, 7))
			pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, portWrap, u.UnitId, false)

			local potPill = Instance.new("Frame")
			potPill.Position = UDim2.fromOffset(4, 4)
			potPill.Size = UDim2.fromOffset(20, 18)
			potPill.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
			potPill.BackgroundTransparency = 0.15
			potPill.BorderSizePixel = 0
			potPill.ZIndex = 53
			potPill.Parent = portWrap
			AnimeTheme.AddCorner(potPill, UDim.new(0, 4))
			local potStroke = Instance.new("UIStroke")
			potStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			potStroke.Color = UITheme.StrokePresets.Hairline.Color
			potStroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
			potStroke.Transparency = UITheme.StrokePresets.Hairline.Transparency
			potStroke.Parent = potPill
			makeConstrainedLabel(potPill, tostring(u.Potential), UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Enum.Font.BuilderSansExtraBold, 11, 8, potColor, Enum.TextXAlignment.Center, 54)

			local lvPill = Instance.new("Frame")
			lvPill.AnchorPoint = Vector2.new(1, 0)
			lvPill.Position = UDim2.new(1, -4, 0, 4)
			lvPill.Size = UDim2.fromOffset(34, 18)
			lvPill.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
			lvPill.BackgroundTransparency = 0.15
			lvPill.BorderSizePixel = 0
			lvPill.ZIndex = 53
			lvPill.Parent = portWrap
			AnimeTheme.AddCorner(lvPill, UDim.new(0, 4))
			local lvStroke = Instance.new("UIStroke")
			lvStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			lvStroke.Color = UITheme.StrokePresets.Hairline.Color
			lvStroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
			lvStroke.Transparency = UITheme.StrokePresets.Hairline.Transparency
			lvStroke.Parent = lvPill
			makeConstrainedLabel(lvPill, "Lv." .. tostring(soulLv), UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Enum.Font.BuilderSansBold, 10, 8, UITheme.Palette.Text.Gold, Enum.TextXAlignment.Center, 54)

			-- Name plate over the bust art: obsidian well, no glyph strokes.
			local nameScrim = Instance.new("Frame")
			nameScrim.AnchorPoint = Vector2.new(0, 1)
			nameScrim.Position = UDim2.fromScale(0, 1)
			nameScrim.Size = UDim2.new(1, 0, 0, 34)
			nameScrim.BackgroundColor3 = UITheme.Palette.Surfaces.Outline
			nameScrim.BackgroundTransparency = 0.2
			nameScrim.BorderSizePixel = 0
			nameScrim.ZIndex = 51
			nameScrim.Parent = card

			local nameLbl = makeConstrainedLabel(
				nameScrim,
				if def then def.Name else u.UnitId,
				UDim2.fromOffset(4, 2),
				UDim2.new(1, -8, 0, 17),
				Enum.Font.BuilderSansExtraBold,
				12,
				9,
				UITheme.Palette.Text.Primary,
				Enum.TextXAlignment.Center,
				52
			)
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd

			makeConstrainedLabel(
				nameScrim,
				AnimeTheme.FormatCompact(stats.Damage) .. " DMG",
				UDim2.fromOffset(4, 18),
				UDim2.new(1, -8, 0, 14),
				Enum.Font.BuilderSansBold,
				10,
				8,
				UITheme.Palette.Text.Secondary,
				Enum.TextXAlignment.Center,
				52
			)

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
					SubtitleColor = rSpec.Base,
					Description = skillDesc,
					IconKey = "Profile_UnitBag",
					AccentColor = rSpec.Base,
					Tags = {
						{ Text = string.upper(rarity), Color = rSpec.Base },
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
			local emptySlot = Instance.new("Frame")
			emptySlot.Name = "EmptySquadSlot_" .. tostring(slotIdx)
			emptySlot.LayoutOrder = slotIdx
			emptySlot.Size = UDim2.fromOffset(96, 128)
			emptySlot.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
			emptySlot.BackgroundTransparency = 0.10
			emptySlot.BorderSizePixel = 0
			emptySlot.ZIndex = 49
			emptySlot.Parent = container
			AnimeTheme.AddCorner(emptySlot, UITheme.Radii.Slot)

			local esStroke = Instance.new("UIStroke")
			esStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			esStroke.Color = UITheme.StrokePresets.Hairline.Color
			esStroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
			esStroke.Transparency = UITheme.StrokePresets.Hairline.Transparency
			esStroke.Parent = emptySlot
			AnimeTheme.AttachCardHoverSnap(emptySlot, esStroke)

			local plusRing = Instance.new("Frame")
			plusRing.AnchorPoint = Vector2.new(0.5, 0.5)
			plusRing.Position = UDim2.new(0.5, 0, 0.42, 0)
			plusRing.Size = UDim2.fromOffset(34, 34)
			plusRing.BackgroundColor3 = UITheme.Palette.Surfaces.Glass
			plusRing.BackgroundTransparency = 0.25
			plusRing.BorderSizePixel = 0
			plusRing.ZIndex = 50
			plusRing.Parent = emptySlot
			AnimeTheme.AddCorner(plusRing, UDim.new(1, 0))
			AnimeTheme.AddGlassStroke(plusRing, UITheme.Palette.Surfaces.Divider, 1, 0.45)

			makeConstrainedLabel(plusRing, "+", UDim2.fromOffset(0, -1), UDim2.fromScale(1, 1), Enum.Font.BuilderSansBold, 20, 16, UITheme.Palette.Text.Muted, Enum.TextXAlignment.Center, 51)
			makeConstrainedLabel(emptySlot, "OPEN SLOT", UDim2.new(0, 6, 0.68, 0), UDim2.new(1, -12, 0, 14), Enum.Font.BuilderSansBold, 9, 8, UITheme.Palette.Text.Faint, Enum.TextXAlignment.Center, 51)

			UIComponents.BindHoverTooltip(emptySlot, function(): UIComponents.HoverTooltipSpec
				return {
					Owner = emptySlot,
					Title = string.format("Empty Squad Slot #%d", slotIdx),
					Subtitle = "Open Deployment Slot",
					SubtitleColor = COLOR_TOWER_SKY,
					Description = "Deploy a hero from Inventory [B] into this slot to boost Total Combat Power.",
					IconKey = "Profile_UnitBag",
					AccentColor = COLOR_TOWER_SKY,
					Tags = { { Text = "AVAILABLE", Color = COLOR_KILLS_EMERALD } },
					FooterText = "Open Inventory [B] to equip a hero",
				}
			end)
		else
			local lockedSlot = Instance.new("Frame")
			lockedSlot.Name = "LockedSquadSlot_" .. tostring(slotIdx)
			lockedSlot.LayoutOrder = slotIdx
			lockedSlot.Size = UDim2.fromOffset(96, 128)
			lockedSlot.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
			lockedSlot.BackgroundTransparency = 0.22
			lockedSlot.BorderSizePixel = 0
			lockedSlot.ZIndex = 49
			lockedSlot.Parent = container
			AnimeTheme.AddCorner(lockedSlot, UITheme.Radii.Slot)

			local lsStroke = Instance.new("UIStroke")
			lsStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			lsStroke.Color = UITheme.StrokePresets.Hairline.Color
			lsStroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
			lsStroke.Transparency = UITheme.StrokePresets.Hairline.Transparency
			lsStroke.Parent = lockedSlot
			AnimeTheme.AttachCardHoverSnap(lockedSlot, lsStroke)

			AnimeIcons.CreateImage(lockedSlot, "Profile_Lock", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.42, 0),
				Size = UDim2.fromOffset(32, 32),
				ImageTransparency = 0.15,
				DropShadow = true,
				ZIndex = 51,
			})
			makeConstrainedLabel(lockedSlot, "5TH SLOT", UDim2.new(0, 6, 0.68, 0), UDim2.new(1, -12, 0, 14), Enum.Font.BuilderSansBold, 9, 8, COLOR_DIM_LABEL, Enum.TextXAlignment.Center, 51)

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
					AccentColor = COLOR_POWER_YELLOW,
					Tags = {
						{ Text = "LOCKED", Color = COLOR_MUTED },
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
	local achs = profile.Achievements
	local bestFloor = math.max(1, profile.HighestTowerFloor or 1)
	local totalSummons = if achs then (achs.TotalSummons or 0) else 0
	local rankTitle, rankColor = getCommanderRank(bestFloor, totalSummons)

	if displayNameLabel then displayNameLabel.Text = if localPlayer then localPlayer.DisplayName else "PreviewCommander" end
	if avatarLevelLabel then avatarLevelLabel.Text = "LV." .. tostring(soulLv) end
	if handleLabel then handleLabel.Text = if localPlayer then "@" .. localPlayer.Name else "@preview" end
	if rankTitleLabel then
		rankTitleLabel.Text = rankTitle
		rankTitleLabel.TextColor3 = rankColor
	end
	if soulPillLabel then soulPillLabel.Text = "SOUL LV." .. tostring(soulLv) end
	if forgePillLabel then forgePillLabel.Text = "FORGE LV." .. tostring(forgeLv) end

	local ownedGP = profile.OwnedGamepasses or {}
	for _, entry in pairs(gpBadgeRefs) do
		local owned = (ownedGP[entry.Spec.Key] == true)
		entry.Frame.BackgroundColor3 = if owned then entry.Spec.Color:Lerp(UITheme.Palette.Surfaces.Glass, 0.84) else UITheme.Palette.Surfaces.Inset
		entry.Frame.BackgroundTransparency = if owned then 0.08 else 0.15
		entry.Stroke.Color = if owned then entry.Spec.Color else UITheme.StrokePresets.Hairline.Color
		entry.Stroke.Transparency = if owned then 0.30 else UITheme.StrokePresets.Hairline.Transparency
		entry.Label.TextColor3 = if owned then UITheme.Palette.Text.Primary else UITheme.Palette.Text.Faint
		if entry.Icon then
			entry.Icon.ImageTransparency = if owned then 0 else 0.55
		end
	end

	local activeBuffs = UIComponents.GetActiveBuffs()
	local luckBuffVal = math.max(0, activeBuffs.LuckBuff or 0)
	local dmgBuffVal = math.max(0, activeBuffs.DamageBuff or 0)

	if buffStatusLabel then
		local activeList: { string } = {}
		if luckBuffVal > 0 then table.insert(activeList, string.format("+%d%% Luck", math.floor(luckBuffVal * 100))) end
		if dmgBuffVal > 0 then table.insert(activeList, string.format("+%d%% DMG", math.floor(dmgBuffVal * 100))) end
		buffStatusLabel.Text = if #activeList > 0 then table.concat(activeList, " • ") else "No Active Potions"
		buffStatusLabel.TextColor3 = if #activeList > 0 then COLOR_KILLS_EMERALD else COLOR_DIM_LABEL
	end

	local totalPower = 0
	local eqCount = 0
	for _, guid in ipairs(profile.ActiveSquad or {}) do
		local unit = if profile.Units then profile.Units[guid] else nil
		if unit then
			eqCount += 1
			local stats = StatCalculator.CalculateUnitFinalStats(unit, profile, dmgBuffVal)
			local critFactor = 1 + stats.CritRate * (stats.CritDamage - 1)
			local unitPower = (stats.Damage * critFactor * 4.0) + (stats.MaxHP * 0.45) + (stats.Speed * 8.0)
			totalPower += math.floor(unitPower)
		end
	end

	local maxSlots = GameConfig.ServerLimits.DefaultSquadSlots or 4
	if ownedGP.GP_ExtraSquadSlots == true then
		maxSlots += (GameConfig.ServerLimits.GamepassExtraSquadSlots or 1)
	end
	local ach = StatCalculator.GetAchievementBonuses(profile)
	local idxBonuses = StatCalculator.GetIndexBonuses(profile)

	if powerTile then powerTile.ValueLabel.Text = AnimeTheme.FormatCompact(totalPower) end
	if squadCountPillLabel then
		squadCountPillLabel.Text = string.format("%d / %d", eqCount, maxSlots)
	end
	refreshTeamRoster(profile, maxSlots, dmgBuffVal)

	local totalLuckPct = math.floor((ach.LuckBonus + luckBuffVal) * 100 + 0.5)
	local totalGlobalDmgPct = math.floor((idxBonuses.DamagePct + ach.DamagePct + dmgBuffVal) * 100 + 0.5)

	if luckBonusTile then luckBonusTile.ValueLabel.Text = string.format("+%d%%", totalLuckPct) end
	if globalDmgTile then globalDmgTile.ValueLabel.Text = string.format("+%d%%", totalGlobalDmgPct) end

	basePlaytimeSeconds = if achs then (achs.PlaytimeSeconds or 0) else 0
	playtimeSyncedClock = os.clock()
	if playtimeTile then playtimeTile.ValueLabel.Text = formatPlaytime(basePlaytimeSeconds) end
	if killsTile then killsTile.ValueLabel.Text = AnimeTheme.FormatCompact(if achs then (achs.MonstersKilled or 0) else 0) end
	local maxFloor = math.max(1, GameConfig.Tower.MaxFloor or 60)
	if towerTile then towerTile.ValueLabel.Text = string.format("Floor %d", bestFloor) end
	if towerSubLabel then towerSubLabel.Text = string.format("%d / %d", bestFloor, maxFloor) end
	local towerRatio = math.clamp(bestFloor / maxFloor, 0, 1)
	if towerFillBar then towerFillBar.Size = UDim2.fromScale(towerRatio, 1) end
	if towerPctLbl then towerPctLbl.Text = string.format("%d%%", math.floor(towerRatio * 100)) end

	if bossesTile then bossesTile.ValueLabel.Text = AnimeTheme.FormatNumber(if achs then (achs.TotalBossesCleared or 0) else 0) end
	if summonsTile then summonsTile.ValueLabel.Text = AnimeTheme.FormatCompact(totalSummons) end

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
	if indexTile then indexTile.ValueLabel.Text = string.format("%d / %d", totalDisc, totalBase) end
	local idxRatio = if totalBase > 0 then math.clamp(totalDisc / totalBase, 0, 1) else 0
	if indexFillBar then indexFillBar.Size = UDim2.fromScale(idxRatio, 1) end
	if indexPctLbl then indexPctLbl.Text = string.format("%d%%", math.floor(idxRatio * 100)) end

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
		Title = "PROFILE",
		GlowTheme = "Profile",
		TransitionMode = "ScalePop",
		Size = UDim2.fromOffset(920, 540),
		OnOpened = function()
			refreshProfile()
			startPlaytimeTicker()
		end,
		OnClosed = function()
			stopPlaytimeTicker()
		end,
	})
	modalShell = shell

	-- Theme selector removed; collapse the top bar slot to avoid empty gap.
	shell.TopBarSlot.Visible = false
	shell.TopBarSlot.Size = UDim2.fromOffset(0, 0)

	local content = shell.ContentArea

	-- =========================================================================
	-- TOP COMMANDER CALLING CARD BANNER
	-- =========================================================================
	local heroBanner = Instance.new("Frame")
	heroBanner.Name = "HeroCallingCard"
	heroBanner.Size = UDim2.new(1, 0, 0, 134)
	heroBanner.BackgroundColor3 = UITheme.Palette.Surfaces.Glass
	heroBanner.BackgroundTransparency = 0.10
	heroBanner.BorderSizePixel = 0
	heroBanner.ClipsDescendants = true
	heroBanner.ZIndex = 46
	heroBanner.Parent = content
	AnimeTheme.AddCorner(heroBanner, UITheme.Radii.Panel)

	local heroGrad = Instance.new("UIGradient")
	heroGrad.Rotation = UITheme.Gradients.Glass.Rotation
	heroGrad.Color = UITheme.Gradients.Glass.Color
	heroGrad.Parent = heroBanner

	-- Uniform 1px neutral hairline; no bevel bars, no accent underline.
	local heroStroke = Instance.new("UIStroke")
	heroStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	heroStroke.LineJoinMode = Enum.LineJoinMode.Round
	heroStroke.Color = UITheme.StrokePresets.Hairline.Color
	heroStroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
	heroStroke.Transparency = UITheme.StrokePresets.Hairline.Transparency
	heroStroke.Parent = heroBanner

	local avatarHolder = Instance.new("Frame")
	avatarHolder.AnchorPoint = Vector2.new(0, 0.5)
	avatarHolder.Position = UDim2.new(0, 18, 0.5, -2)
	avatarHolder.Size = UDim2.fromOffset(88, 88)
	avatarHolder.BackgroundColor3 = UITheme.Palette.Surfaces.Glass
	avatarHolder.BackgroundTransparency = 0.10
	avatarHolder.BorderSizePixel = 0
	avatarHolder.ClipsDescendants = false
	avatarHolder.ZIndex = 48
	avatarHolder.Parent = heroBanner
	AnimeTheme.AddCorner(avatarHolder, UITheme.Radii.Panel)

	-- Subtle champagne gold ring: the one gold accent on the avatar card.
	local avStroke = Instance.new("UIStroke")
	avStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	avStroke.LineJoinMode = Enum.LineJoinMode.Round
	avStroke.Color = UITheme.Palette.Accents.Gold.Base
	avStroke.Thickness = 1
	avStroke.Transparency = 0.35
	avStroke.Parent = avatarHolder

	local avClip = Instance.new("Frame")
	avClip.Size = UDim2.fromScale(1, 1)
	avClip.BackgroundColor3 = UITheme.Palette.Surfaces.InsetDeep
	avClip.BackgroundTransparency = 0.10
	avClip.BorderSizePixel = 0
	avClip.ClipsDescendants = true
	avClip.ZIndex = 48
	avClip.Parent = avatarHolder
	AnimeTheme.AddCorner(avClip, UDim.new(0, 11))

	local avImg = Instance.new("ImageLabel")
	avImg.Size = UDim2.fromScale(1, 1)
	avImg.BackgroundTransparency = 1
	avImg.BorderSizePixel = 0
	avImg.ZIndex = 49
	avImg.Parent = avClip
	AnimeTheme.AddCorner(avImg, UDim.new(0, 10))
	avatarImg = avImg

	local avLvBadge = Instance.new("Frame")
	avLvBadge.AnchorPoint = Vector2.new(1, 0.5)
	avLvBadge.Position = UDim2.new(1, 4, 1, -2)
	avLvBadge.Size = UDim2.fromOffset(0, 22)
	avLvBadge.AutomaticSize = Enum.AutomaticSize.X
	avLvBadge.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
	avLvBadge.BackgroundTransparency = 0.15
	avLvBadge.BorderSizePixel = 0
	avLvBadge.ZIndex = 53
	avLvBadge.Parent = avatarHolder
	AnimeTheme.AddCorner(avLvBadge, UITheme.Radii.Chip)
	local avLvStroke = Instance.new("UIStroke")
	avLvStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	avLvStroke.Color = UITheme.StrokePresets.Hairline.Color
	avLvStroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
	avLvStroke.Transparency = UITheme.StrokePresets.Hairline.Transparency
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
	avLvLbl.TextSize = 12
	avLvLbl.TextStrokeTransparency = 1
	avLvLbl.TextColor3 = UITheme.Palette.Text.Gold
	avLvLbl.Text = "LV.1"
	avLvLbl.ZIndex = 54
	avLvLbl.Parent = avLvBadge
	avatarLevelLabel = avLvLbl

	task.spawn(function()
		if not localPlayer then
			return
		end
		local ok, thumb = pcall(function()
			return Players:GetUserThumbnailAsync(localPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
		end)
		if ok and type(thumb) == "string" and thumb ~= "" and avatarImg then
			avatarImg.Image = thumb
		end
	end)

	-- Rank Badge + DisplayName + @handle + UID Button
	rankTitleLabel = createMicroPill(heroBanner, "SQUAD VANGUARD", COLOR_KILLS_EMERALD, 1, 20, 10)
	rankTitleLabel.Parent.Position = UDim2.fromOffset(122, 14)

	local nameLbl = makeConstrainedLabel(
		heroBanner,
		if localPlayer then localPlayer.DisplayName else "PreviewCommander",
		UDim2.fromOffset(122, 36),
		UDim2.fromOffset(290, 28),
		Enum.Font.BuilderSansExtraBold,
		24,
		16,
		COLOR_TEXT_WHITE,
		Enum.TextXAlignment.Left,
		49
	)
	displayNameLabel = nameLbl

	handleLabel = makeConstrainedLabel(
		heroBanner,
		if localPlayer then "@" .. localPlayer.Name else "@preview",
		UDim2.fromOffset(122, 64),
		UDim2.fromOffset(160, 16),
		Enum.Font.BuilderSansMedium,
		12,
		10,
		COLOR_MUTED,
		Enum.TextXAlignment.Left,
		49
	)

	local uidBtn = Instance.new("TextButton")
	uidBtn.Position = UDim2.fromOffset(286, 60)
	uidBtn.Size = UDim2.fromOffset(146, 22)
	uidBtn.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
	uidBtn.BackgroundTransparency = 0.15
	uidBtn.BorderSizePixel = 0
	uidBtn.AutoButtonColor = false
	uidBtn.Font = Enum.Font.BuilderSansBold
	uidBtn.TextSize = 12
	uidBtn.TextStrokeTransparency = 1
	uidBtn.TextColor3 = UITheme.Palette.Text.Secondary
	uidBtn.Text = "UID #" .. tostring(if localPlayer then localPlayer.UserId else 0)
	uidBtn.ZIndex = 50
	uidBtn.Parent = heroBanner
	AnimeTheme.AddCorner(uidBtn, UITheme.Radii.Chip)
	local uidStroke = Instance.new("UIStroke")
	uidStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	uidStroke.Color = UITheme.StrokePresets.Hairline.Color
	uidStroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
	uidStroke.Transparency = UITheme.StrokePresets.Hairline.Transparency
	uidStroke.Parent = uidBtn
	uidBtn.Activated:Connect(function()
		UIComponents.ShowToast("Commander UID #" .. tostring(if localPlayer then localPlayer.UserId else 0), "Info")
	end)

	local pillsRow = Instance.new("Frame")
	pillsRow.Position = UDim2.fromOffset(122, 88)
	pillsRow.Size = UDim2.fromOffset(330, 28)
	pillsRow.BackgroundTransparency = 1
	pillsRow.ZIndex = 49
	pillsRow.Parent = heroBanner
	local pillsLayout = Instance.new("UIListLayout")
	pillsLayout.FillDirection = Enum.FillDirection.Horizontal
	pillsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	pillsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	pillsLayout.Padding = UDim.new(0, 6)
	pillsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pillsLayout.Parent = pillsRow

	soulPillLabel = createMicroPill(pillsRow, "SOUL LV.1", UITheme.Palette.Text.Gold, 1, 26, 12)
	forgePillLabel = createMicroPill(pillsRow, "FORGE LV.1", UITheme.Palette.Text.Cyan, 2, 26, 12)

	local ptChip = Instance.new("Frame")
	ptChip.LayoutOrder = 3
	ptChip.Size = UDim2.fromOffset(0, 26)
	ptChip.AutomaticSize = Enum.AutomaticSize.X
	ptChip.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
	ptChip.BackgroundTransparency = 0.15
	ptChip.BorderSizePixel = 0
	ptChip.ZIndex = 50
	ptChip.Parent = pillsRow
	AnimeTheme.AddCorner(ptChip, UITheme.Radii.Chip)
	AnimeTheme.AddGlassStroke(ptChip, UITheme.Palette.Surfaces.Divider, 1, 0.45)
	local ptPad = Instance.new("UIPadding")
	ptPad.PaddingLeft = UDim.new(0, 7)
	ptPad.PaddingRight = UDim.new(0, 9)
	ptPad.Parent = ptChip
	local ptList = Instance.new("UIListLayout")
	ptList.FillDirection = Enum.FillDirection.Horizontal
	ptList.VerticalAlignment = Enum.VerticalAlignment.Center
	ptList.Padding = UDim.new(0, 5)
	ptList.Parent = ptChip
	AnimeIcons.CreateImage(ptChip, "Profile_Playtime", { Size = UDim2.fromOffset(15, 15), DropShadow = false, ZIndex = 51 })
	local ptVal = Instance.new("TextLabel")
	ptVal.Size = UDim2.fromScale(0, 1)
	ptVal.AutomaticSize = Enum.AutomaticSize.X
	ptVal.BackgroundTransparency = 1
	ptVal.Font = Enum.Font.BuilderSansExtraBold
	ptVal.TextSize = 12
	ptVal.TextStrokeTransparency = 1
	ptVal.TextColor3 = UITheme.Palette.Text.Secondary
	ptVal.Text = "0s"
	ptVal.ZIndex = 51
	ptVal.Parent = ptChip
	playtimeTile = { ValueLabel = ptVal }

	-- Right Focal Metrics (Combat Power + Best Floor + Currencies)
	local heroMetrics = Instance.new("Frame")
	heroMetrics.AnchorPoint = Vector2.new(1, 0.5)
	heroMetrics.Position = UDim2.new(1, -18, 0.5, -2)
	heroMetrics.Size = UDim2.fromOffset(412, 96)
	heroMetrics.BackgroundTransparency = 1
	heroMetrics.ZIndex = 49
	heroMetrics.Parent = heroBanner

	local cpZone = Instance.new("Frame")
	cpZone.Size = UDim2.fromOffset(210, 58)
	cpZone.BackgroundTransparency = 1
	cpZone.ZIndex = 50
	cpZone.Parent = heroMetrics
	AnimeIcons.CreateImage(cpZone, "Profile_CombatPower", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(42, 42), DropShadow = true, ZIndex = 51 })
	makeConstrainedLabel(cpZone, "COMBAT POWER", UDim2.fromOffset(50, 4), UDim2.new(1, -50, 0, 15), Enum.Font.BuilderSansBold, 11, 9, COLOR_MUTED, Enum.TextXAlignment.Left, 51)
	local cpVal = makeConstrainedLabel(cpZone, "0", UDim2.fromOffset(50, 19), UDim2.new(1, -50, 0, 34), Enum.Font.BuilderSansExtraBold, 30, 20, UITheme.Palette.Text.Gold, Enum.TextXAlignment.Left, 51)
	powerTile = { ValueLabel = cpVal }

	local vDiv = Instance.new("Frame")
	vDiv.Position = UDim2.fromOffset(218, 8)
	vDiv.Size = UDim2.fromOffset(1, 44)
	vDiv.BackgroundColor3 = UITheme.Palette.Surfaces.Divider
	vDiv.BackgroundTransparency = 0.35
	vDiv.BorderSizePixel = 0
	vDiv.ZIndex = 50
	vDiv.Parent = heroMetrics

	local flZone = Instance.new("Frame")
	flZone.Position = UDim2.fromOffset(230, 0)
	flZone.Size = UDim2.fromOffset(182, 58)
	flZone.BackgroundTransparency = 1
	flZone.ZIndex = 50
	flZone.Parent = heroMetrics
	AnimeIcons.CreateImage(flZone, "Profile_BestFloor", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(36, 36), DropShadow = true, ZIndex = 51 })
	makeConstrainedLabel(flZone, "BEST FLOOR", UDim2.fromOffset(44, 4), UDim2.new(1, -44, 0, 15), Enum.Font.BuilderSansBold, 11, 9, COLOR_MUTED, Enum.TextXAlignment.Left, 51)
	local floorVal = makeConstrainedLabel(flZone, "Floor 1", UDim2.fromOffset(44, 21), UDim2.fromOffset(82, 28), Enum.Font.BuilderSansExtraBold, 22, 15, UITheme.Palette.Text.Cyan, Enum.TextXAlignment.Left, 51)
	towerTile = { ValueLabel = floorVal }

	local floorPillWrap = Instance.new("Frame")
	floorPillWrap.AnchorPoint = Vector2.new(1, 0.5)
	floorPillWrap.Position = UDim2.new(1, 0, 0, 35)
	floorPillWrap.Size = UDim2.fromOffset(0, 20)
	floorPillWrap.AutomaticSize = Enum.AutomaticSize.X
	floorPillWrap.BackgroundTransparency = 1
	floorPillWrap.ZIndex = 51
	floorPillWrap.Parent = flZone
	towerSubLabel = createMicroPill(floorPillWrap, "1 / 60", COLOR_TOWER_SKY, 1)

	local currRow = Instance.new("Frame")
	currRow.Position = UDim2.fromOffset(0, 68)
	currRow.Size = UDim2.new(1, 0, 0, 28)
	currRow.BackgroundTransparency = 1
	currRow.ZIndex = 50
	currRow.Parent = heroMetrics
	local currLayout = Instance.new("UIListLayout")
	currLayout.FillDirection = Enum.FillDirection.Horizontal
	currLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	currLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	currLayout.Padding = UDim.new(0, 10)
	currLayout.SortOrder = Enum.SortOrder.LayoutOrder
	currLayout.Parent = currRow

	for idx, spec in ipairs(CURRENCY_DISPLAY) do
		local pill = Instance.new("Frame")
		pill.LayoutOrder = idx
		pill.Size = UDim2.fromOffset(136, 26)
		pill.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
		pill.BackgroundTransparency = 0.15
		pill.BorderSizePixel = 0
		pill.ZIndex = 50
		pill.Parent = currRow
		AnimeTheme.AddCorner(pill, UITheme.Radii.Chip)
		AnimeTheme.AddGlassStroke(pill, UITheme.Palette.Surfaces.Divider, 1, 0.45)

		AnimeIcons.CreateImage(pill, spec.ArtKey, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(18, 18), DropShadow = false, ZIndex = 51 })
		local valLbl = makeConstrainedLabel(pill, "0", UDim2.fromOffset(30, 0), UDim2.new(1, -36, 1, 0), Enum.Font.BuilderSansExtraBold, 15, 11, spec.Color, Enum.TextXAlignment.Right, 51)
		currencyValueLabels[spec.Key] = valLbl
	end

	-- =========================================================================
	-- BOTTOM TWO-COLUMN SPLIT (Left 56%: Squad + Passes/Buffs | Right 44%: 2x3 Records + Mastery)
	-- =========================================================================
	local bottomSplit = Instance.new("Frame")
	bottomSplit.Position = UDim2.fromOffset(0, 146)
	bottomSplit.Size = UDim2.new(1, 0, 1, -146)
	bottomSplit.BackgroundTransparency = 1
	bottomSplit.ZIndex = 46
	bottomSplit.Parent = content

	local leftSplit = Instance.new("Frame")
	leftSplit.Size = UDim2.new(0.56, -6, 1, 0)
	leftSplit.BackgroundTransparency = 1
	leftSplit.ZIndex = 46
	leftSplit.Parent = bottomSplit

	local squadCard = createSectionPlate(leftSplit, UDim2.new(1, 0, 1, -86), UDim2.fromOffset(0, 0), 47)
	squadCard.BackgroundTransparency = 0.12

	local squadTitle = makeConstrainedLabel(squadCard, "ACTIVE SQUAD", UDim2.fromOffset(14, 11), UDim2.fromOffset(120, 18), Enum.Font.BuilderSansExtraBold, 13, 11, UITheme.Palette.Text.Primary, Enum.TextXAlignment.Left, 49)

	local countPillWrap = Instance.new("Frame")
	countPillWrap.Position = UDim2.fromOffset(140, 10)
	countPillWrap.Size = UDim2.fromOffset(0, 20)
	countPillWrap.AutomaticSize = Enum.AutomaticSize.X
	countPillWrap.BackgroundTransparency = 1
	countPillWrap.ZIndex = 49
	countPillWrap.Parent = squadCard
	squadCountPillLabel = createMicroPill(countPillWrap, "0 / 4", UITheme.Palette.Text.Gold, 1)

	-- Quick Edit Squad button: flat champagne gold glass (HSR primary CTA).
	local editSquadBtn = GlassPrimitives.CreateGlassButton({
		Parent = squadCard,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.fromOffset(102, 24),
		Text = "EDIT SQUAD",
		TextSize = 11,
		Preset = "Gold",
		TextColor = UITheme.Palette.Text.OnAccent,
		ZIndex = 50,
		OnClick = function()
			UIComponents.OpenModal("Inventory")
		end,
	})
	editSquadBtn.Name = "QuickEditSquadBtn"

	local teamFrame = Instance.new("Frame")
	teamFrame.Position = UDim2.fromOffset(12, 40)
	teamFrame.Size = UDim2.new(1, -24, 1, -52)
	teamFrame.BackgroundTransparency = 1
	teamFrame.ZIndex = 48
	teamFrame.Parent = squadCard
	teamRosterFrame = teamFrame

	local teamLayout = Instance.new("UIGridLayout")
	teamLayout.CellSize = UDim2.new(0.188, 0, 1, 0)
	teamLayout.CellPadding = UDim2.fromOffset(6, 0)
	teamLayout.SortOrder = Enum.SortOrder.LayoutOrder
	teamLayout.Parent = teamFrame

	-- Passes & Active Buffs Strip
	local badgesCard = createSectionPlate(leftSplit, UDim2.new(1, 0, 0, 76), UDim2.new(0, 0, 1, -76), 47)
	badgesCard.BackgroundTransparency = 0.12

	AnimeIcons.CreateImage(badgesCard, "Profile_Passes", { Position = UDim2.fromOffset(12, 10), Size = UDim2.fromOffset(20, 20), DropShadow = false, ZIndex = 49 })
	makeConstrainedLabel(badgesCard, "PASSES", UDim2.fromOffset(38, 11), UDim2.fromOffset(68, 18), Enum.Font.BuilderSansExtraBold, 12, 10, COLOR_MUTED, Enum.TextXAlignment.Left, 49)

	local buffLbl = makeConstrainedLabel(badgesCard, "No Active Potions", UDim2.fromOffset(112, 11), UDim2.new(1, -124, 0, 18), Enum.Font.BuilderSansBold, 11, 9, COLOR_DIM_LABEL, Enum.TextXAlignment.Right, 49)
	buffStatusLabel = buffLbl

	local gpGrid = Instance.new("Frame")
	gpGrid.Position = UDim2.fromOffset(12, 34)
	gpGrid.Size = UDim2.new(1, -24, 0, 32)
	gpGrid.BackgroundTransparency = 1
	gpGrid.ZIndex = 48
	gpGrid.Parent = badgesCard
	local gpLayout = Instance.new("UIGridLayout")
	gpLayout.CellSize = UDim2.new(0.324, 0, 1, 0)
	gpLayout.CellPadding = UDim2.fromOffset(6, 0)
	gpLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gpLayout.Parent = gpGrid

	for idx, spec in ipairs(GAMEPASS_BADGES) do
		local badge = Instance.new("Frame")
		badge.LayoutOrder = idx
		badge.Size = UDim2.fromOffset(100, 32)
		badge.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
		badge.BackgroundTransparency = 0.15
		badge.BorderSizePixel = 0
		badge.ClipsDescendants = true
		badge.ZIndex = 49
		badge.Parent = gpGrid
		AnimeTheme.AddCorner(badge, UITheme.Radii.Chip)
		local stroke = AnimeTheme.AddGlassStroke(badge, UITheme.StrokePresets.Hairline.Color, 1, UITheme.StrokePresets.Hairline.Transparency)
		AnimeTheme.AttachCardHoverSnap(badge, stroke)

		local gpIcon = AnimeIcons.CreateImage(badge, spec.ArtKey, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0), Size = UDim2.fromOffset(20, 20), DropShadow = false, ZIndex = 51 })
		local lbl = makeConstrainedLabel(badge, spec.ShortName, UDim2.fromOffset(30, 0), UDim2.new(1, -34, 1, 0), Enum.Font.BuilderSansExtraBold, 11, 9, UITheme.Palette.Text.Faint, Enum.TextXAlignment.Center, 51)

		gpBadgeRefs[spec.Key] = { Frame = badge, Label = lbl, Icon = gpIcon, Stroke = stroke, Spec = spec }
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
				AccentColor = spec.Color,
				Tags = {
					{ Text = "GAMEPASS", Color = spec.Color },
					{ Text = if owned then "ACTIVE" else "STORE", Color = if owned then COLOR_KILLS_EMERALD else COLOR_POWER_YELLOW },
				},
				FooterText = if owned then "Permanent upgrade active on your profile" else string.format("Available in Store [F] • %s R$", AnimeTheme.FormatNumber(robux)),
			}
		end)
	end

	-- RIGHT COLUMN (44%): 2x3 SCULPTED CAREER RECORDS GRID + MASTERY PROGRESS BARS
	local recordsCard = createSectionPlate(bottomSplit, UDim2.new(0.44, -6, 1, 0), UDim2.new(0.56, 6, 0, 0), 47)
	recordsCard.BackgroundTransparency = 0.12

	makeConstrainedLabel(recordsCard, "CAREER RECORDS", UDim2.fromOffset(14, 11), UDim2.fromOffset(160, 18), Enum.Font.BuilderSansExtraBold, 13, 11, UITheme.Palette.Text.Primary, Enum.TextXAlignment.Left, 49)
	makeConstrainedLabel(recordsCard, "LIFETIME", UDim2.new(1, -82, 0, 12), UDim2.fromOffset(68, 16), Enum.Font.BuilderSansBold, 11, 9, UITheme.Palette.Text.Faint, Enum.TextXAlignment.Right, 49)

	local recGrid = Instance.new("Frame")
	recGrid.Position = UDim2.fromOffset(12, 38)
	recGrid.Size = UDim2.new(1, -24, 1, -120)
	recGrid.BackgroundTransparency = 1
	recGrid.ZIndex = 48
	recGrid.Parent = recordsCard

	local recGridLayout = Instance.new("UIGridLayout")
	recGridLayout.CellSize = UDim2.new(0.486, 0, 0.315, 0)
	recGridLayout.CellPadding = UDim2.new(0.028, 0, 0.026, 0)
	recGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	recGridLayout.Parent = recGrid

	local function createRecordGridTile(order: number, labelText: string, valCol: Color3, artKey: string): StatTileRef
		-- HSR record tile: cold inset well + uniform 1px neutral border.
		local tile = Instance.new("Frame")
		tile.LayoutOrder = order
		tile.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
		tile.BackgroundTransparency = 0.10
		tile.BorderSizePixel = 0
		tile.ZIndex = 49
		tile.Parent = recGrid
		AnimeTheme.AddCorner(tile, UITheme.Radii.Slot)
		local tileStroke = Instance.new("UIStroke")
		tileStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		tileStroke.Color = UITheme.StrokePresets.Hairline.Color
		tileStroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
		tileStroke.Transparency = UITheme.StrokePresets.Hairline.Transparency
		tileStroke.Parent = tile
		attachSubtleHover(tile, UITheme.Palette.Surfaces.Inset, UITheme.Palette.Surfaces.CardHover)

		AnimeIcons.CreateImage(tile, artKey, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(26, 26), DropShadow = false, ZIndex = 51 })
		makeConstrainedLabel(tile, labelText, UDim2.fromOffset(42, 6), UDim2.new(1, -48, 0, 14), Enum.Font.BuilderSansBold, 10, 8, UITheme.Palette.Text.Muted, Enum.TextXAlignment.Left, 51)
		local valLbl = makeConstrainedLabel(tile, "0", UDim2.fromOffset(42, 22), UDim2.new(1, -48, 0, 24), Enum.Font.BuilderSansExtraBold, 18, 12, valCol, Enum.TextXAlignment.Left, 51)
		return { ValueLabel = valLbl }
	end

	killsTile = createRecordGridTile(1, "MONSTERS SLAIN", COLOR_KILLS_EMERALD, "Profile_MonstersKilled")
	bossesTile = createRecordGridTile(2, "BOSSES CLEARED", COLOR_KILLS_EMERALD, "Profile_BossesDefeated")
	summonsTile = createRecordGridTile(3, "TOTAL SUMMONS", COLOR_TOWER_SKY, "Profile_TotalSummons")
	indexTile = createRecordGridTile(4, "INDEX COLLECTED", COLOR_TOWER_SKY, "Profile_Index")
	globalDmgTile = createRecordGridTile(5, "GLOBAL DMG", COLOR_POWER_YELLOW, "Profile_GlobalDmg")
	luckBonusTile = createRecordGridTile(6, "LUCK BONUS", COLOR_KILLS_EMERALD, "Profile_LuckBonus")

	-- Mastery Progress Box at bottom of Records column: cold glass well.
	local masteryBox = Instance.new("Frame")
	masteryBox.Size = UDim2.new(1, -24, 0, 68)
	masteryBox.Position = UDim2.new(0, 12, 1, -78)
	masteryBox.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
	masteryBox.BackgroundTransparency = 0.15
	masteryBox.BorderSizePixel = 0
	masteryBox.ZIndex = 48
	masteryBox.Parent = recordsCard
	AnimeTheme.AddCorner(masteryBox, UITheme.Radii.Row)
	local masteryStroke = Instance.new("UIStroke")
	masteryStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	masteryStroke.Color = UITheme.StrokePresets.Hairline.Color
	masteryStroke.Thickness = UITheme.StrokePresets.Hairline.Thickness
	masteryStroke.Transparency = UITheme.StrokePresets.Hairline.Transparency
	masteryStroke.Parent = masteryBox

	-- Star Rail thin progress bar: Track well + champagne gold fill (Bible §3.1).
	local function createMiniBar(yPos: number, labelText: string): (Frame, TextLabel)
		makeConstrainedLabel(masteryBox, labelText, UDim2.fromOffset(12, yPos), UDim2.fromOffset(140, 14), Enum.Font.BuilderSansBold, 11, 9, UITheme.Palette.Text.Muted, Enum.TextXAlignment.Left, 50)
		local pct = makeConstrainedLabel(masteryBox, "0%", UDim2.new(1, -62, 0, yPos), UDim2.fromOffset(50, 14), Enum.Font.BuilderSansExtraBold, 11, 9, UITheme.Palette.Text.Gold, Enum.TextXAlignment.Right, 50)
		local track = Instance.new("Frame")
		track.Position = UDim2.fromOffset(12, yPos + 16)
		track.Size = UDim2.new(1, -24, 0, UITheme.Metrics.ProgressThin)
		track.BackgroundColor3 = UITheme.Palette.Surfaces.Track
		track.BorderSizePixel = 0
		track.ZIndex = 50
		track.Parent = masteryBox
		AnimeTheme.AddCorner(track, UDim.new(0.5, 0))
		local trackStroke = Instance.new("UIStroke")
		trackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		trackStroke.Color = UITheme.Palette.Surfaces.Divider
		trackStroke.Thickness = 1
		trackStroke.Transparency = 0.45
		trackStroke.Parent = track
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = UITheme.Palette.Text.Bright
		fill.BorderSizePixel = 0
		fill.ZIndex = 51
		fill.Parent = track
		AnimeTheme.AddCorner(fill, UDim.new(0.5, 0))
		local fillGrad = Instance.new("UIGradient")
		fillGrad.Rotation = UITheme.Gradients.ProgressGold.Rotation
		fillGrad.Color = UITheme.Gradients.ProgressGold.Color
		fillGrad.Parent = fill
		return fill, pct
	end

	towerFillBar, towerPctLbl = createMiniBar(8, "TOWER PROGRESSION")
	indexFillBar, indexPctLbl = createMiniBar(36, "HERO INDEX CODEX")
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
