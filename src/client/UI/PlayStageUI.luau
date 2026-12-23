--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.GameConfig)
local Items = require(Shared.ItemCatalog)
local Stats = require(Shared.StatCalculator)
local Theme = require(script.Parent.UITheme)
local UI = require(script.Parent.UIComponents)
local Portrait = require(script.Parent.PortraitAndIconRenderer)
local V = require(script.Parent.StationUI)

local Stage = {}
local M, T, A = Theme.Metrics, Theme.Palette.Text, Theme.Palette.Accents
local full = UDim2.fromScale(1, 1)
local center = Enum.TextXAlignment.Center

export type Scene = {
	Title: string,
	Mode: string,
	Detail: string,
	Icon: string,
	Tint: Theme.AccentSpec,
	Model: string?,
	Art: string?,
}

local ARENA_BANNERS: { [string]: string } = {
	Raid_CopperFoundry = "Banner_CopperFoundry",
	Raid_GoldenVault = "Banner_GoldenVault",
	Raid_SaiyanCrater = "Banner_SaiyanCrater",
	Raid_MythrilGorge = "Banner_MythrilStorm",
	Raid_GrandLineArmada = "Banner_TowerHarbor",
	Raid_SoulSanctuary = "Banner_MineMythrilGorge",
	Raid_ShibuyaShrine = "Banner_ShibuyaShrine",
	Raid_VoidAbyssRift = "Banner_VoidAbyss",
	Raid_AstralRelicCitadel = "Banner_AstralCitadel",
	Raid_EclipseNexus = "Banner_EclipseNexus",
	Tower_Ch1_Wastes = "Banner_TowerWastes",
	Tower_Ch2_Harbor = "Banner_TowerHarbor",
	Tower_Ch3_Shibuya = "Banner_ShibuyaShrine",
}

function Stage.arenaArt(themeId: string?): string
	if themeId then
		local mapped = ARENA_BANNERS[themeId]
		if mapped then
			return mapped
		end
	end
	return "Banner_CrimsonArena"
end

local function artwork(tint: Theme.AccentSpec): string
	return if tint == A.Red or tint == A.Gold then "Banner_CrimsonArena" else "Summon_BgGlobal"
end

local function headline(parent: GuiObject, text: string, size: UDim2, style: string)
	local title = V.label(parent, text, size, style)
	UI.ApplyTextStroke(title, Theme.Typography.Scale[style].Stroke, Theme.StrokePresets.TextOutline.Color)
end

function Stage.map(
	parent: GuiObject,
	title: string,
	tag: string,
	icon: string,
	tint: Theme.AccentSpec,
	selected: boolean,
	selectMap: () -> (),
	progress: number?,
	art: string?
)
	local btn = V.banner(parent, V.row(M.TabMinWidth), tint, art or artwork(tint), selectMap)
	btn.Name = title
	local border = btn:FindFirstChildOfClass("UIStroke")
	if selected and border then
		border.Thickness = M.StrokeHeavy
		V.glassRim(border, T.Bright:Lerp(tint.Light, 0.35), tint.Base, 0.02, 0.26, 115)
	end
	local strip = V.stack(btn, full, true)
	V.pad(strip, M.ContentInset, 0)
	local info = V.stack(strip, UDim2.new(1, -M.ButtonHeight - M.ListGap, 0, M.AvatarSize), false, 0)
	V.label(info, tag, V.row(M.ModalPadding), "Micro", if selected then tint.Light else T.Secondary)
	headline(info, title, V.row(M.TabHeight), "H3")
	if progress then
		local bar = V.bar(info, V.row(M.ProgressThin), Theme.AccentGradient(tint))
		bar.Size = UDim2.fromScale(progress, 1)
	end
	V.icon(strip, icon, M.ButtonHeight)
	if selected then
		local flash = V.frame(btn, UDim2.new(0, M.StrokeHeavy, 1, 0))
		flash.BackgroundTransparency = 0
		flash.BackgroundColor3 = tint.Light
	end
end

function Stage.hero(parent: GuiObject, scene: Scene)
	local tint = scene.Tint
	local hero = V.banner(parent, V.row(M.HeaderHeight + M.SlotSize), tint, scene.Art or artwork(tint), nil)
	hero.Name = "StagePreview"
	local figure = V.frame(hero, UDim2.fromScale(0.34, 1))
	figure.AnchorPoint = Vector2.new(1, 0)
	figure.Position = UDim2.fromScale(1, 0)
	local shine = V.icon(figure, "Summon_RadialGlow", M.SlotSize * 3)
	shine.AnchorPoint = Vector2.new(0.5, 0.5)
	shine.Position = UDim2.fromScale(0.5, 0.5)
	shine.ImageColor3 = tint.Light
	shine.ImageTransparency = 0.78
	if scene.Model and Config.Units[scene.Model] then
		local bust = Portrait.AttachUnitBustPortrait(figure, scene.Model)
		bust.ZIndex = shine.ZIndex + 1
	else
		local badge = V.icon(figure, scene.Icon, M.TabMinWidth)
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = UDim2.fromScale(0.5, 0.5)
	end
	local info = V.stack(hero, UDim2.fromScale(0.69, 1), false, 0)
	V.pad(info, M.PanelPadding, M.CardPadding)
	V.label(info, scene.Mode, V.row(M.PillHeight), "Caption", tint.Light)
	headline(info, scene.Title, V.row(M.ButtonHeight), "H1")
	V.label(info, scene.Detail, V.row(M.PillHeight), "Body", T.Secondary)
end

-- Show amounts, odds and material names together, including rare drops off the right edge.
function Stage.loot(parent: GuiObject, title: string, tint: Theme.AccentSpec): ScrollingFrame
	local panel = V.card(parent, nil, M.StrokeStrong)
	panel.BackgroundTransparency = 0.14
	V.label(panel, title, V.row(M.ModalPadding), "Caption", tint.Light)
	return V.scroll(panel, V.row(M.TabMinWidth + M.ContentInset), tint, true)
end

function Stage.tile(strip: ScrollingFrame, key: string, name: string, amount: string, tint: Theme.AccentSpec)
	local tile = V.stack(strip, UDim2.fromOffset(74, M.TabMinWidth - M.ListGap), false, 0)
	tile.Name = name
	local stroke = V.skin(tile, T.Bright, nil, Theme.Radii.Card)
	tile.BackgroundTransparency = 0.22
	local grad = Instance.new("UIGradient")
	grad.Rotation = 115
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Theme.TintedSurface(tint, 0.62)),
		ColorSequenceKeypoint.new(0.55, Theme.TintedSurface(tint, 0.26)),
		ColorSequenceKeypoint.new(1, Theme.Palette.Surfaces.InsetDeep),
	})
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.06),
		NumberSequenceKeypoint.new(0.55, 0.24),
		NumberSequenceKeypoint.new(1, 0.14),
	})
	grad.Parent = tile
	stroke.Thickness = 1.4
	V.glassRim(stroke, T.Bright:Lerp(tint.Light, 0.45), tint.Dark, 0.12, 0.56, 115)
	V.pad(tile, M.StrokeHeavy, 0)
	V.label(tile, amount, V.row(M.ModalPadding), "Caption", tint.Light, center)
	local holder = V.frame(tile, V.row(M.ButtonHeight))
	local icon = V.icon(holder, key, M.ButtonHeight)
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.fromScale(0.5, 0)
	V.label(tile, name, V.row(M.ModalPadding), "Micro", T.Primary, center)
end

function Stage.item(strip: ScrollingFrame, id: string, amount: string, label: string?)
	local def = Items.Get(id)
	Stage.tile(
		strip,
		if def then def.IconKey else "Store_MineOre",
		label or (if def then def.Name else id),
		amount,
		if def then Theme.Palette.AccentByRarity[def.Rarity] or A.Teal else A.Teal
	)
end

function Stage.chest(
	parent: GuiObject,
	title: string,
	shards: number,
	gems: number,
	coins: number,
	materials: { [string]: number }
)
	local strip = Stage.loot(parent, title, A.Gold)
	Stage.tile(strip, "Item_TraitShard", "Trait Shards", "×" .. shards, A.Purple)
	Stage.tile(strip, "Summon_GemCrystal", "Gems", "×" .. gems, A.Cyan)
	Stage.tile(strip, "Profile_TowerCoin", "Tower Coins", UI.FormatCommas(coins), A.Gold)
	local order = {}
	for id in materials do
		table.insert(order, id)
	end
	table.sort(order)
	for _, id in order do
		Stage.item(strip, id, "×" .. materials[id])
	end
end

function Stage.unit(parent: GuiObject, guid: string?, size: UDim2)
	local profile = UI.GetProfile()
	local unit = profile and guid and profile.Units[guid]
	local def = unit and Config.Units[unit.UnitId]
	local tint = if def then Theme.Palette.AccentByRarity[def.Rarity] or A.Silver else A.Silver
	local slot = V.frame(parent, size)
	local stroke = V.skin(slot, T.Bright, nil, Theme.Radii.Card)
	if unit then
		slot.BackgroundTransparency = 0.22
		V.gradient(slot, Theme.TintedBandGradient(tint, 0.58))
		stroke.Thickness = 1.5
		V.glassRim(stroke, T.Bright:Lerp(tint.Light, 0.45), tint.Dark, 0.12, 0.54, 115)
	else
		slot.BackgroundColor3 = Theme.Palette.Surfaces.Inset
		slot.BackgroundTransparency = 0.44
		stroke.Thickness = 1.15
		V.glassRim(stroke, T.Bright, Theme.Palette.Surfaces.Edge, 0.52, 0.82, 115)
	end
	if unit then
		local model = V.frame(slot, UDim2.new(1, 0, 1, -M.ModalPadding))
		Portrait.AttachUnitBustPortrait(model, unit.UnitId)
		local name =
			V.label(slot, if def then def.Name else unit.UnitId, V.row(M.ModalPadding), "Micro", tint.Light, center)
		name.Position = UDim2.new(0, 0, 1, -M.ModalPadding)
	else
		V.label(slot, "+", full, "H1", T.Muted, center)
	end
end

function Stage.squad(parent: GuiObject, edit: () -> ())
	local profile = UI.GetProfile()
	if not profile then
		return
	end
	local panel = V.card(parent, A.Gold)
	panel.BackgroundTransparency = 0.14
	local line = V.stack(panel, V.row(M.TabMinWidth), true)
	local caption = V.stack(line, UDim2.fromScale(0.27, 1), false, M.StrokeStrong)
	local power = UI.FormatCommas(math.round(Stats.CalculateSquadTotalPower(profile)))
	V.label(caption, game:GetService("Players").LocalPlayer.DisplayName, V.row(M.ModalPadding), "Price")
	V.label(caption, power .. " POWER", V.row(M.ModalPadding), "Caption", T.Gold)
	V.button(caption, "Edit team", V.row(M.ButtonHeight), edit)
	local count = Config.ServerLimits.DefaultSquadSlots
	if profile.OwnedGamepasses and profile.OwnedGamepasses.GP_ExtraSquadSlots then
		count += Config.ServerLimits.GamepassExtraSquadSlots
	end
	local bar = V.hit(line, UDim2.new(0.73, -M.ListGap, 1, 0), edit)
	V.layout(bar, true)
	for i = 1, count do
		Stage.unit(bar, profile.ActiveSquad[i], V.part(count))
	end
end

-- Keep the ready check anchored to the left of the live lobby. Only the contents
-- scroll, so the player can always start, return or close on compact screens.
function Stage.readyPanel()
	local layer = UI.GetModalLayer()
	local layerScale = layer:FindFirstChildOfClass("UIScale")
	local pane = V.frame(layer, full)
	pane.Name = "StageReady"
	pane.Visible = false
	pane.AnchorPoint = Vector2.new(0.5, 0.5)
	local column = V.stack(pane, full)
	local head = V.stack(pane, V.row(M.ButtonHeightLarge), true)
	head.AnchorPoint = Vector2.new(1, 1)
	head.Position = UDim2.fromScale(1, 1)
	local scale = Instance.new("UIScale")
	scale.Parent = pane
	local function fit()
		local vp = layer.AbsoluteSize
		local factor = math.clamp(math.min(vp.X / 1140, vp.Y / 720), 0.76, 1.55)
		scale.Scale = factor / (if layerScale then layerScale.Scale else 1)
		local width = math.floor(vp.X / factor)
		local above = math.ceil(M.HeaderHeight / factor)
		local pad = if width < 720 then M.ContentInset else M.ModalPadding
		local available = width - pad * 2
		local narrow = available < 840
		local w = if narrow then available else math.clamp(math.floor(width * 0.47), 470, 640)
		local h = math.min(670, math.floor(vp.Y / factor) - above - M.ModalPadding)
		pane.Size = UDim2.fromOffset(available, h)
		pane.Position = UDim2.new(0.5, 0, 0.5, above * 0.5 * scale.Scale)
		column.Size = UDim2.fromOffset(w, if narrow then h - M.ButtonHeightLarge - M.ListGap else h)
		head.Size = UDim2.fromOffset(if narrow then w else M.TabMinWidth * 3, M.ButtonHeightLarge)
	end
	fit()
	local resize = layer:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	V.button(head, "Modes", V.part(2), function()
		UI.OpenModal("PlayMenu")
	end)
	V.button(head, "Close", V.part(2), function()
		UI.CloseModal("PlayHub")
	end)
	local content = V.scroll(column, UDim2.new(1, 0, 1, -M.ButtonHeightLarge - M.ListGap), A.Cyan)
	local controls = V.stack(column, V.row(M.ButtonHeightLarge), true)
	return pane, content, controls, function()
		resize:Disconnect()
		V.release(pane)
		pane:Destroy()
	end
end

return Stage
