--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.GameConfig)
local Traits = require(Shared.TraitCatalog)
local Types = require(Shared.Types)
local UI = require(script.Parent.UIComponents)
local Theme = require(script.Parent.UITheme)
local Icons = require(script.Parent.AnimeIcons)
local Portrait = require(script.Parent.PortraitAndIconRenderer)
local V = require(script.Parent.StationUI)

local UnitView = {}
local M, T, A = Theme.Metrics, Theme.Palette.Text, Theme.Palette.Accents
local full = UDim2.fromScale(1, 1)
local middle = Enum.TextXAlignment.Center

-- Reuse the inspector across profile updates and consecutive rolls.
function UnitView.portrait(parent: GuiObject, choose: (() -> ())?): (string?, string?, boolean?) -> ()
	local card = V.frame(parent, full)
	card.ClipsDescendants = true
	local edge = V.skin(card, T.Bright, A.Silver.Dark, Theme.Radii.Card)
	local wash = V.gradient(card, Theme.Gradients.Glass)
	local glow = Icons.CreateImage(card, "Summon_RadialGlow", {
		Size = full,
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ImageTransparency = 0.78,
		ZIndex = card.ZIndex,
	})
	local host = V.frame(card, UDim2.new(1, 0, 1, -M.SlotSize))
	host.Position = UDim2.fromOffset(0, M.ButtonHeight)
	local header = V.stack(card, V.row(M.HeaderHeight + M.PanelPadding), false, 0)
	V.pad(header, M.CardPadding, M.ListGap)
	local unknown = V.icon(host, if choose then "Units" else "Icon_IndexLocked", M.SlotSize)
	unknown.AnchorPoint = Vector2.new(0.5, 0.5)
	unknown.Position = UDim2.fromScale(0.5, 0.5)
	unknown.ImageTransparency = 0.35
	local prompt: TextLabel?
	if choose then
		local button = V.hit(card, full, choose)
		button.Name = "ChooseUnit"
		button.ZIndex = header.ZIndex + 1
		local hint = V.label(button, "Change unit", UDim2.new(0.78, 0, 0, M.TabHeight), "Body", T.Primary, middle)
		prompt = hint
		hint.AnchorPoint = Vector2.new(0.5, 1)
		hint.Position = UDim2.new(0.5, 0, 1, -M.ListGap)
		local edgeHint = V.skin(hint, Theme.Palette.Surfaces.Inset, Theme.Palette.Surfaces.Edge, Theme.Radii.Chip)
		button.MouseEnter:Connect(function()
			edgeHint.Color = edge.Color
		end)
		button.MouseLeave:Connect(function()
			edgeHint.Color = Theme.Palette.Surfaces.Edge
		end)
	end
	local lastId: string?
	local lastRank: string?
	local initialized = false
	return function(unitId, potential, evolved)
		local def = if unitId then Config.Units[unitId] else nil
		if initialized and unitId == lastId and potential == lastRank then
			return
		end
		initialized, lastId, lastRank = true, unitId, potential
		V.clear(header)
		local rarity = if def then def.Rarity else "Common"
		local tint = Theme.Palette.AccentByRarity[rarity] or A.Silver
		wash.Color = if def then Theme.TintedBandGradient(tint, 0.34).Color else Theme.Gradients.Inset.Color
		edge.Color = tint.Base
		edge.Transparency = if def then 0.45 else 0.55
		glow.ImageColor3 = tint.Light
		glow.Visible = def ~= nil
		unknown.Visible = not def
		if prompt then
			prompt.Text = if def then "Change unit" else "Choose unit"
		end
		local seriesDisplay = if def
			then (
				(if (Config.SeriesInfo :: any)[def.Series] then (Config.SeriesInfo :: any)[def.Series].DisplayName else nil)
				or string.gsub(def.Series, "(%l)(%u)", "%1 %2")
			)
			else ""
		local title = V.label(
			header,
			if def then def.Name elseif choose then "Select a unit" else "Max Form",
			V.row(M.TabHeight),
			"H2"
		)
		V.unitName(title, rarity, true)
		V.label(
			header,
			if def
				then string.upper(rarity) .. "   /   " .. seriesDisplay
				elseif choose then "No unit selected"
				else "No further evolution",
			V.row(M.ModalPadding),
			"Caption",
			tint.Light
		)
		if unitId and def then
			Portrait.AttachFullBodyInspectorRig(host, unitId, evolved, potential)
		else
			local old = host:FindFirstChildOfClass("ViewportFrame")
			if old then
				old:Destroy()
			end
		end
	end
end

-- The read-only picker shares the inventory's inspector. Keep the relevant
-- trait, stat rolls or evolution target visible while comparing duplicates.
function UnitView.comparison(parent: Frame, mode: string, unit: Types.UnitInstance)
	V.clear(parent)
	local def = Config.Units[unit.UnitId]
	local card = V.card(parent, if mode == "Evolution" then A.Gold else A.Purple)
	local tag = (if def then def.Name else unit.UnitId) .. "   /   #" .. unit.GUID:sub(1, 6)
	if mode == "Evolution" then
		local nextForm = def and def.EvolvesTo and Config.Units[def.EvolvesTo]
		V.heading(
			card,
			"Store_PotentialReset",
			if nextForm then "→ " .. nextForm.Name else "No further evolution",
			tag,
			T.Gold
		)
	elseif mode == "TraitAltar" then
		local names = {}
		local icon = "Item_TraitShard"
		for _, id in unit.Traits or {} do
			local trait = Traits.Get(id)
			if trait then
				icon = trait.IconKey
				table.insert(names, trait.Name)
			end
		end
		V.heading(card, icon, if #names > 0 then table.concat(names, " + ") else "No traits", tag, A.Purple.Light)
	elseif mode == "StatReroll" then
		local stats = unit.StatRanks
		V.heading(
			card,
			"Item_StatRerollCrystal",
			("DMG %s   HP %s   SPD %s"):format(stats.Damage, stats.HP, stats.Speed),
			tag,
			A.Purple.Light
		)
	else
		local rate = if def then Config.Mining.RaritySpeedMultiplier[def.Rarity] or 1 else 1
		V.heading(card, "Store_MineOre", ("%g× mining speed"):format(rate), tag, T.Cyan)
	end
end

-- The inventory owns its grid, filters, selection and 3D showcase. Reopen the
-- station by ID because changing modals disposes the old station's views.
function UnitView.pick(selected: string, station: string, title: string)
	UI.OpenModal("Inventory", {
		Tab = "Units",
		UnitPicker = { Station = station, Title = title, UnitGUID = selected },
	})
end

return UnitView
