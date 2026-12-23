--!strict
local HttpService = game:GetService("HttpService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.GameConfig)
local Catalog = require(Shared.ItemCatalog)
local Stats = require(Shared.StatCalculator)
local Types = require(Shared.Types)
local Remotes = require(Shared.Remotes)
local UI = require(script.Parent.UIComponents)
local AnimeTheme = require(script.Parent.AnimeTheme)
local V = require(script.Parent.StationUI)
local Theme = require(script.Parent.UITheme)
local UnitView = require(script.Parent.StationUnitUI)

local UnitUpgradeUI = {}
local M, T, A = Theme.Metrics, Theme.Palette.Text, Theme.Palette.Accents
local row, part = V.row, V.part
local full = UDim2.fromScale(1, 1)
local middle = Enum.TextXAlignment.Center
local ranks: { Types.RankTier } = { "D", "C", "B", "A", "S" }
local initialized = false
local playEvolution: ((string, string, string) -> ())?
local function target(context: any): string
	local guid = if type(context) == "table" then context.UnitGUID else context
	return if type(guid) == "string" then guid else UI.GetSelectedUnitGUID() or ""
end

local function request(remote: string, payload: any): any
	local ok, result = pcall(function()
		return Remotes.GetFunction(remote):InvokeServer(payload)
	end)
	if ok and type(result) == "table" then
		return result
	end
	return { Success = false, Message = "Upgrade unavailable. Try again." }
end

local function statRow(parent: GuiObject, key: string, title: string, value: string, rank: Types.RankTier)
	local tint = Theme.PotentialColors[rank]
	local card = V.stack(parent, UDim2.fromScale(1, 0.22), true)
	local limits = Instance.new("UISizeConstraint")
	limits.MinSize = Vector2.new(0, M.HeaderHeight)
	limits.MaxSize = Vector2.new(math.huge, M.TabMinWidth)
	limits.Parent = card
	local edge = V.skin(card, Theme.TintedSurface(tint, 0.12), tint, Theme.Radii.Row)
	edge.Transparency = 0.55
	V.pad(card, M.ContentInset, 0)
	V.icon(card, key, M.ButtonHeight)
	local used = M.ButtonHeight + M.RowHeight + 3 * M.ListGap
	local info = V.stack(card, UDim2.new(0.6, -math.ceil(used * 0.6), 0, M.RowHeight), false, 0)
	V.label(info, title, row(M.PillHeight), "H3")
	local pct = math.round((Stats.GetRankMultiplier(rank) - 1) * 100)
	V.label(
		info,
		("Rank bonus   %s%d%%"):format(if pct > 0 then "+" else "", pct),
		row(M.ModalPadding),
		"Caption",
		tint
	)
	V.label(card, value, UDim2.new(0.4, -math.ceil(used * 0.4), 1, 0), "Stat", T.Primary, Enum.TextXAlignment.Right)
	local chip = V.label(card, rank, UDim2.fromOffset(M.RowHeight, M.ButtonHeight), "H2", tint, middle)
	V.skin(chip, Theme.Palette.Surfaces.InsetDeep, tint, Theme.Radii.Sharp)
end

local function mountStats(root: Frame, context: any)
	local opened, busy = true, false
	local selected = target(context)
	local body = V.stack(root, full)
	local left, right = V.split(root, body, UDim2.new(1, 0, 1, -M.ButtonHeightLarge - M.ListGap), 0.4, 0.37)
	local wallet = V.stack(right, row(M.TabHeight), true, M.CardGap)
	local crystalPill = V.frame(wallet, part(2, M.CardGap))
	V.skin(crystalPill, Theme.Palette.Surfaces.Inset, nil, Theme.Radii.Chip)
	V.pad(crystalPill, 10, 0)
	local crystals = V.stat(crystalPill, "Item_StatRerollCrystal", "Crystals", "0", A.Purple.Light)
	local scrollPill = V.frame(wallet, part(2, M.CardGap))
	V.skin(scrollPill, Theme.Palette.Surfaces.Inset, nil, Theme.Radii.Chip)
	V.pad(scrollPill, 10, 0)
	local scrolls = V.stat(scrollPill, "Item_PotentialScroll", "Scrolls", "0", T.Gold)
	local details = V.scroll(right, UDim2.new(1, 0, 1, -M.TabHeight - M.ListGap), A.Purple)
	local actions = V.stack(body, row(M.ButtonHeightLarge), true)
	local refresh: () -> ()
	local portrait = UnitView.portrait(left, function()
		if busy then
			return
		end
		UnitView.pick(selected, "StatReroll", "Stat Potential")
	end)
	local function confirm(itemId: string)
		local guid = selected
		local profile = UI.GetProfile()
		local unit = profile and profile.Units[guid]
		if not opened or busy or not unit then
			return
		end
		local def = Config.Units[unit.UnitId]
		local name = if def then def.Name else unit.UnitId
		local reroll = itemId == "StatRerollCrystal"
		UI.ShowConfirmDialog({
			Title = if reroll then "Reroll all three stats?" else "Improve Potential?",
			Message = if reroll
				then "Spend 1 crystal to replace " .. name .. "'s Damage, HP and Speed ranks. Ranks can decrease."
				else "Spend 1 scroll on " .. name .. ". The scroll is consumed even if promotion fails.",
			ConfirmText = if reroll then "REROLL" else "USE SCROLL",
			OnConfirm = function()
				if not opened or busy or selected ~= guid then
					return
				end
				busy = true
				refresh()
				local result = request(Remotes.FunctionNames.UseConsumable, {
					ItemId = itemId,
					UnitGUID = guid,
					RequestId = HttpService:GenerateGUID(false),
				})
				busy = false
				if not opened then
					return
				end
				UI.ShowToast(
					result.Message,
					if result.Success and result.Changed ~= false then "Success" else "Warning"
				)
				refresh()
				if result.Success then
					V.reveal(details)
				end
			end,
		})
	end
	local reroll = V.button(actions, "REROLL   /   1 CRYSTAL", UDim2.new(0.58, -M.ListGap, 1, 0), function()
		confirm("StatRerollCrystal")
	end, A.Purple, true, false)
	local promote = V.button(actions, "Use 1 scroll", UDim2.fromScale(0.42, 1), function()
		confirm("PotentialScroll")
	end, nil, false, false)

	refresh = function()
		if not opened then
			return
		end
		local profile = UI.GetProfile()
		if not profile then
			return
		end
		if not profile.Units[selected] then
			selected = UI.GetSelectedUnitGUID() or ""
		end
		local unit = profile.Units[selected]
		local count = profile.Materials.StatRerollCrystal or 0
		local scrollCount = profile.Materials.PotentialScroll or 0
		crystals.Text = UI.FormatCommas(count)
		scrolls.Text = UI.FormatCommas(scrollCount)
		local ready = not busy and unit ~= nil and not unit.IsLocked
		reroll.Set(ready and count > 0, A.Purple)
		promote.Set(
			ready and unit.Potential ~= "S" and scrollCount > 0,
			nil,
			if unit and unit.Potential == "S" then "Max Potential" else "Use 1 scroll"
		)
		local pos = details.CanvasPosition
		V.clear(details)
		if not unit then
			portrait(nil, nil, nil)
			V.copy(details, "Select a unit to see its stat ranks.")
			return
		end
		portrait(unit.UnitId, unit.Potential, unit.IsEvolved)
		if unit.IsLocked then
			V.copy(details, "Unlock this unit in Inventory to change its stats.", T.Gold)
		end
		local stats = Stats.CalculateUnitFinalStats(unit, profile)
		statRow(details, "Stat_DMG", "Damage", UI.FormatCommas(stats.Damage), unit.StatRanks.Damage)
		statRow(details, "Stat_HP", "HP", UI.FormatCommas(stats.MaxHP), unit.StatRanks.HP)
		statRow(details, "Stat_SPD", "Speed", ("%.1f"):format(stats.Speed), unit.StatRanks.Speed)
		local growth = V.card(details, A.Purple)
		V.stat(growth, "Item_PotentialScroll", "Potential", unit.Potential, Theme.PotentialColors[unit.Potential])
		local track = V.stack(growth, row(M.ProgressThin), true)
		for i = 1, #ranks do
			local fill = V.bar(track, part(#ranks), Theme.Gradients.ProgressPurple)
			fill.Size = UDim2.fromScale(if i <= (table.find(ranks, unit.Potential) or 0) then 1 else 0, 1)
		end
		V.copy(
			growth,
			"A crystal rerolls all three ranks. A scroll can raise Potential by one grade, up to S.",
			T.Secondary,
			"Caption"
		)
		details.CanvasPosition = pos
	end
	local unsubscribe = UI.OnProfileChanged(refresh)
	return function()
		opened = false
		unsubscribe()
	end
end

local function mountEvolution(root: Frame, context: any)
	local opened, busy = true, false
	local selected = target(context)
	local body = V.stack(root, full)
	local stage = V.frame(body, full)
	local alignment = V.layout(stage, true, M.CardGap)
	alignment.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local before = V.frame(stage, full)
	local arrow = V.icon(stage, "Icon_ArrowRight", M.RowHeight)
	local after = V.frame(stage, full)
	local panel = V.stack(body, full, true, M.CardGap)
	V.skin(panel, Theme.Palette.Surfaces.Inset, nil, Theme.Radii.Panel)
	V.pad(panel, M.ContentInset, M.ContentInset)
	local needs = V.scroll(panel, full, A.Gold)
	local changes = V.scroll(panel, full, A.Gold)
	local actions = V.stack(panel, full)
	local refresh: () -> ()
	local function fit()
		local w, h = root.Size.X.Offset, root.Size.Y.Offset
		local narrow = w < 660 and h >= 390
		local height = if narrow then math.floor(h * 0.52) else math.min(M.TabMinWidth * 2, math.floor(h * 0.45))
		local icon = if narrow then M.PillHeight else M.RowHeight
		arrow.Size = UDim2.fromOffset(icon, icon)
		stage.Size = UDim2.new(1, 0, 1, -height - M.ListGap)
		local cardWidth = math.floor(w * 0.41)
		if w < 860 then
			cardWidth = math.floor((w - icon - M.CardGap * 2) / 2)
		end
		before.Size = UDim2.new(0, cardWidth, 1, 0)
		after.Size = UDim2.new(0, cardWidth, 1, 0)
		panel.Size = row(height)
		needs.Size = if narrow then UDim2.new(0.5, -M.CardGap / 2, 1, 0) else UDim2.new(0.4, -M.CardGap, 1, 0)
		changes.Size = if narrow then needs.Size else UDim2.new(0.37, -M.CardGap, 1, 0)
		actions.Size = if narrow then row(M.ButtonHeightLarge) else UDim2.fromScale(0.23, 1)
		actions.Parent = if narrow then body else panel
		local layout = actions:FindFirstChildOfClass("UIListLayout")
		if layout then
			layout.FillDirection = if narrow then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
			layout.Padding = UDim.new(0, 8)
			layout.VerticalAlignment = Enum.VerticalAlignment.Center
		end
		if narrow then
			panel.Size = row(height - M.ButtonHeightLarge - M.ListGap)
		end
		for _, v in actions:GetChildren() do
			if v:IsA("TextButton") then
				v.Size = if narrow then part(2) else UDim2.new(1, 0, 0, 40)
			end
		end
	end
	local current = UnitView.portrait(before, function()
		if busy then
			return
		end
		UnitView.pick(selected, "Evolution", "Evolve")
	end)
	local preview = UnitView.portrait(after, nil)
	local evolve = V.button(actions, "EVOLVE", full, function()
		if not opened or busy then
			return
		end
		local profile = UI.GetProfile()
		local unit = profile and profile.Units[selected]
		if not unit then
			return
		end
		busy = true
		refresh()
		local result = request(Remotes.FunctionNames.EvolveUnit, selected)
		busy = false
		if not opened then
			return
		end
		UI.ShowToast(result.Message, if result.Success then "Success" else "Error")
		if result.Success and result.NewUnitId and playEvolution then
			local nextForm = Config.Units[result.NewUnitId]
			if nextForm then
				playEvolution(result.NewUnitId, nextForm.Rarity, unit.Potential)
			end
		end
		refresh()
	end, A.Gold, true, false)
	V.button(actions, "Cancel", full, function()
		UI.CloseModal("Evolution")
	end)
	root:GetPropertyChangedSignal("Size"):Connect(fit)
	fit()
	refresh = function()
		if not opened then
			return
		end
		local profile = UI.GetProfile()
		if not profile then
			return
		end
		if not profile.Units[selected] then
			selected = UI.GetSelectedUnitGUID() or ""
		end
		local unit = profile.Units[selected]
		local def = if unit then Config.Units[unit.UnitId] else nil
		local nextForm = def and def.EvolvesTo and Config.Units[def.EvolvesTo]
		current(if unit then unit.UnitId else nil, if unit then unit.Potential else nil, unit and unit.IsEvolved)
		preview(if nextForm then nextForm.Id else nil, unit and unit.Potential, true)
		V.clear(needs)
		V.clear(changes)
		V.label(needs, "REQUIREMENTS", row(M.ModalPadding), "Caption", T.Gold)
		V.label(changes, "WHAT CHANGES", row(M.ModalPadding), "Caption", T.Gold)
		if not unit or not def then
			evolve.Set(false)
			V.copy(needs, "Select a unit with an evolved form.", T.Secondary, "Caption")
			V.copy(changes, "Choose a unit to compare stats.", T.Muted, "Caption")
			return
		end
		if not nextForm then
			evolve.Set(false)
			V.copy(needs, "This unit is already at its final form.", T.Secondary, "Caption")
			V.copy(changes, "No further evolution for this unit.", T.Secondary, "Body")
			return
		end
		local level = if unit.IsEvolved then 45 else 30
		local soul = profile.SoulTowerLevel or 1
		local coins, cost = profile.Currencies.TowerCoin, def.EvolutionCoinCost or 0
		local material, amount = def.EvolutionMaterial, def.EvolutionMaterialCount or 0
		local ready = true
		local function requirement(key: string, title: string, value: string, met: boolean)
			ready = ready and met
			V.stat(needs, key, title, value, if met then T.Green else T.Red)
		end
		requirement("Profile_BestFloor", "Soul Tower", ("%d / %d"):format(soul, level), soul >= level)
		requirement("Item_PotentialScroll", "Potential", unit.Potential .. " / S", unit.Potential == "S")
		if material and amount > 0 then
			local item = Catalog.Get(material)
			local have = profile.Materials[material] or 0
			requirement(
				if item then item.IconKey else "Item_SoulEssence",
				if item then item.Name else material,
				("%d / %d"):format(have, amount),
				have >= amount
			)
		end
		if cost > 0 then
			requirement(
				"Profile_TowerCoin",
				"Tower Coins",
				AnimeTheme.FormatCompact(coins) .. " / " .. AnimeTheme.FormatCompact(cost),
				coins >= cost
			)
		end
		local base = Stats.CalculateUnitFinalStats(unit, profile)
		local evolved = table.clone(unit)
		evolved.UnitId, evolved.IsEvolved = nextForm.Id, true
		local result = Stats.CalculateUnitFinalStats(evolved, profile)
		V.stat(changes, "Stat_DMG", "Damage", ("%d → %d"):format(base.Damage, result.Damage), T.Cyan)
		V.stat(changes, "Stat_HP", "HP", ("%d → %d"):format(base.MaxHP, result.MaxHP), T.Green)
		V.stat(changes, "Stat_SPD", "Speed", ("%.1f → %.1f"):format(base.Speed, result.Speed))
		V.copy(
			changes,
			("Passive: %s   •   Crit %d%%   /   %.2f×"):format(
				nextForm.PassiveName,
				math.round(result.CritRate * 100),
				result.CritDamage
			),
			T.Secondary,
			"Caption"
		)
		evolve.Set(ready and not busy, A.Gold)
	end
	local unsubscribe = UI.OnProfileChanged(refresh)
	return function()
		opened = false
		unsubscribe()
	end
end

function UnitUpgradeUI.Init(controllers: any)
	if initialized then
		return
	end
	initialized = true
	playEvolution = controllers.WorldStationModalsUI and controllers.WorldStationModalsUI.PlaySummonCutscene
	V.modal("Evolution", "Evolve", A.Gold, mountEvolution)
	V.modal("StatReroll", "Stat Potential", A.Purple, mountStats)
end

function UnitUpgradeUI.Start()
	UI.EnsureProfileSyncStarted()
end

return UnitUpgradeUI
