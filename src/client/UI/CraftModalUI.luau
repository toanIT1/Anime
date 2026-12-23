--!strict
local HttpService = game:GetService("HttpService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Catalog = require(Shared.ItemCatalog)
local Config = require(Shared.GameConfig)
local Remotes = require(Shared.Remotes)
local UI = require(script.Parent.UIComponents)
local AnimeTheme = require(script.Parent.AnimeTheme)
local Theme = require(script.Parent.UITheme)
local Portrait = require(script.Parent.PortraitAndIconRenderer)
local V = require(script.Parent.StationUI)

local CraftModalUI = {}
local M, T, A = Theme.Metrics, Theme.Palette.Text, Theme.Palette.Accents
local gap, green, red = M.ListGap, T.Green, T.Red
local row, part = V.row, V.part
local full = UDim2.fromScale(1, 1)
local accent = A.Gold
local secret = "SecretExchange"
type Entry = {
	Id: string,
	read Category: string,
	ResultItemId: string,
	ResultCount: number,
	Ingredients: { Catalog.CraftIngredient },
	TowerCoinCost: number,
	RequiredFloor: number?,
}
local entries: { Entry } = {}
for _, recipe in Catalog.Recipes do
	table.insert(entries, recipe)
end
for id, offer in Config.SecretExchange :: { [string]: typeof(Config.SecretExchange.Sukuna) } do
	table.insert(entries, {
		Id = id,
		Category = secret,
		ResultItemId = offer.ResultUnitId,
		ResultCount = 1,
		Ingredients = { { ItemId = offer.MaterialId, Count = offer.MaterialCount } },
		TowerCoinCost = offer.TowerCoinCost,
	})
end

local shell: UI.ModalShellHandle?
local busy = false

local function mount(root: Frame, context: any)
	local requested = if type(context) == "table" then context.Category or context.Station else context
	local category: string = Catalog.CategoryOrder[1]
	for _, entry in entries do
		if entry.Category == requested then
			category = entry.Category
			break
		end
	end
	local opened = true
	local selected: Entry? = if type(context) == "table" then Catalog.GetRecipe(context.RecipeId) else nil
	local batch = 1 -- Zero keeps MAX linked to the latest inventory.
	local render: () -> ()
	local nav = V.frame(root, row(M.ButtonHeight))
	local grid = Instance.new("UIGridLayout")
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.CellPadding = UDim2.fromOffset(gap, gap)
	grid.Parent = nav
	local body = V.frame(root, full)
	local left, right = V.split(root, body, full, 0.3, 0.33)
	local search = V.search(left, "Search recipes")
	local list = V.scroll(left, UDim2.new(1, 0, 1, -M.ButtonHeight - gap), accent)
	local details = V.scroll(right, UDim2.new(1, 0, 1, -M.ButtonHeightLarge - gap), accent)
	local footer = V.stack(right, row(M.ButtonHeightLarge), true)
	local tabs: { [string]: V.Button } = {}
	local function fit()
		local count = #Catalog.CategoryOrder + 1
		local cols = if root.Size.X.Offset < 860 and root.Size.Y.Offset > 400 then 3 else count
		local rows = math.ceil(count / cols)
		local h = if rows > 1 then M.TabHeight else M.ButtonHeight
		grid.CellSize = part(cols, h)
		nav.Size = row(rows * (h + gap) - gap)
		body.Size = UDim2.new(1, 0, 1, -rows * (h + gap))
	end
	root:GetPropertyChangedSignal("Size"):Connect(fit)
	fit()

	local function choose(cat: string, entry: Entry?)
		category = cat
		selected = entry
		batch = 1
		list.CanvasPosition = Vector2.zero
		details.CanvasPosition = Vector2.zero
		search.Text = ""
		render()
		V.reveal(right)
	end

	local function tab(id: string, title: string)
		tabs[id] = V.button(nav, title, full, function()
			choose(id, nil)
		end)
	end
	for _, id in Catalog.CategoryOrder do
		tab(id, (Catalog.CategoryLabels :: { [string]: string })[id])
	end
	tab(secret, "Secret Exchange")

	local function invoke(name: string, payload: any)
		if busy or not opened then
			return
		end
		busy = true
		local ok, result = pcall(function()
			return Remotes.GetFunction(name):InvokeServer(payload)
		end)
		busy = false
		if not opened then
			return
		end
		local success = ok and type(result) == "table" and result.Success == true
		UI.ShowToast(
			if ok and type(result) == "table"
				then result.Message or "Workshop updated"
				else "Workshop request unavailable",
			if success then "Success" else "Error"
		)
		UI.TriggerScreenFeedback(if success then green else red)
		render()
	end
	local function chain(title: string, values: { string })
		local line = V.stack(details, row(M.RowHeight), true)
		V.label(line, title, UDim2.fromOffset(M.SlotSize, M.TabHeight), "Micro", T.Muted)
		local strip = V.scroll(line, UDim2.new(1, -M.SlotSize - gap, 1, 0), accent, true)
		for _, value in values do
			local target = Catalog.GetRecipe(value)
			local name = if target then target.Name else value
			local size = UDim2.fromOffset(math.max(M.TabMinWidth, #name * 9 + M.ModalPadding), M.TabHeight)
			if target then
				V.button(strip, name, size, function()
					choose(target.Category, target)
				end)
			else
				local chip = V.label(strip, name, size, "Caption", T.Secondary, Enum.TextXAlignment.Center)
				V.skin(chip, Theme.Palette.Surfaces.Inset, nil, Theme.Radii.Sharp)
			end
		end
		if #values == 0 then
			V.label(strip, "—", UDim2.fromOffset(M.TabHeight, M.TabHeight))
		end
	end

	render = function()
		if not opened then
			return
		end
		local profile = UI.GetProfile()
		local function stock(id: string): number
			if not profile then
				return 0
			end
			if id == "TowerCoin" then
				return profile.Currencies.TowerCoin or 0
			end
			return profile.Materials[id] or 0
		end
		local function maximum(e: Entry): number
			if not profile or (e.RequiredFloor and profile.HighestTowerFloor < e.RequiredFloor) then
				return 0
			end
			local n = math.min(if e.Category == secret then 1 else 50, math.floor(stock("TowerCoin") / e.TowerCoinCost))
			for _, ing in e.Ingredients do
				n = math.min(n, math.floor(stock(ing.ItemId) / ing.Count))
			end
			return n
		end
		local listPos, detailPos = list.CanvasPosition, details.CanvasPosition
		V.clear(list)
		V.clear(details)
		V.clear(footer)
		for id, b in tabs do
			b.Set(true, if category == id then accent else nil)
		end
		local visible: { Entry } = {}
		local query = string.lower(search.Text)
		for _, e in entries do
			if category ~= e.Category then
				continue
			end
			local def = Catalog.Get(e.ResultItemId)
			local name = if def then def.Name else e.ResultItemId
			if string.find(string.lower(name), query, 1, true) then
				table.insert(visible, e)
			end
		end
		if not selected or not table.find(visible, selected) then
			selected = visible[1]
			batch = 1
			detailPos = Vector2.zero
		end
		if #visible == 0 then
			V.copy(list, "No matching recipes.", T.Muted)
			local empty = V.card(details)
			V.heading(empty, "Item_MasterHammer", "No results", "WORKSHOP")
			V.copy(empty, "Try another name or switch categories.")
			V.button(footer, "Clear search", full, function()
				search.Text = ""
			end)
			return
		end
		local selectedIndex: number? = nil
		for idx, e in visible do
			if selected == e then
				selectedIndex = idx
			end
			local exchange = e.Category == secret
			local def = Catalog.Get(e.ResultItemId)
			local name = if def then def.Name else e.ResultItemId
			local rarity = if def then def.Rarity else "Secret"
			local color = Theme.Palette.AccentByRarity[rarity] or A.Silver
			local icon = if def then def.IconKey else "Item_" .. e.Ingredients[1].ItemId
			local owned = stock(e.ResultItemId)
			if exchange and profile then
				owned = 0
				for _, unit in profile.Units do
					if unit.UnitId == e.ResultItemId then
						owned += 1
					end
				end
			end
			local max = maximum(e)
			local card = V.option(list, M.SlotSize, if selected == e then accent else nil, function()
				if selected == e then
					return
				end
				selected = e
				batch = 1
				details.CanvasPosition = Vector2.zero
				render()
				V.reveal(right)
			end)
			V.icon(card, icon, M.ButtonHeight)
			local info = V.stack(card, UDim2.new(1, -M.ButtonHeight - gap, 0, M.HeaderHeight), false, 0)
			V.label(info, name .. "  ×" .. e.ResultCount, row(M.PillHeight), "Price", color.Light)
			local chips = V.stack(info, row(M.PillHeight), true)
			V.label(chips, "Owned " .. UI.FormatCommas(owned), part(2), "Caption", T.Muted)
			V.label(
				chips,
				if max > 0 then "READY" else "MISSING",
				part(2),
				"Micro",
				if max > 0 then green else T.Muted,
				Enum.TextXAlignment.Right
			)
			if selected ~= e then
				continue
			end

			local qty = if batch == 0 then math.max(1, max) else batch
			local output = qty * e.ResultCount
			local head = V.stack(details, row(M.PillHeight), true)
			V.label(head, "REQUIREMENTS", part(2), "Caption", T.Gold)
			V.label(
				head,
				if exchange then "SECRET UNIT" else "RESULT",
				part(2),
				"Caption",
				color.Light,
				Enum.TextXAlignment.Center
			)
			local stage = V.stack(details, row(M.SlotSize * 2 + 22), true)
			local offset = M.TabHeight / 2 + gap
			local pane = UDim2.new(0.5, -offset, 1, 0)
			local costs = V.frame(stage, pane)
			local stack = V.layout(costs, false, M.StrokeStrong)
			stack.VerticalAlignment = Enum.VerticalAlignment.Center
			V.skin(costs, Theme.Palette.Surfaces.Inset, nil, Theme.Radii.Card)
			V.pad(costs, gap, 0)
			for _, ing in e.Ingredients do
				local item = Catalog.Get(ing.ItemId)
				local have, need = stock(ing.ItemId), ing.Count * qty
				local line = V.stack(costs, row(38), true)
				V.icon(line, if item then item.IconKey else "Item_" .. ing.ItemId, 30)
				local data = V.stack(line, UDim2.new(1, -30 - gap, 1, 0), false, 0)
				V.label(data, if item then item.Name else ing.ItemId, row(16), "Caption", T.Secondary)
				V.label(
					data,
					AnimeTheme.FormatCompact(have) .. " / " .. AnimeTheme.FormatCompact(need),
					row(20),
					"Price",
					if have >= need then green else red
				)
			end
			local coins, price = stock("TowerCoin"), e.TowerCoinCost * qty
			local currency = V.stack(costs, row(32), true)
			V.icon(currency, "Profile_TowerCoin", 28)
			V.label(
				currency,
				AnimeTheme.FormatCompact(coins) .. " / " .. AnimeTheme.FormatCompact(price),
				UDim2.new(1, -28 - gap, 1, 0),
				"Body",
				if coins >= price then green else red
			)
			V.icon(stage, "Icon_ArrowRight", M.TabHeight)
			local hero = V.frame(stage, pane)
			V.skin(hero, T.Bright, color.Base, Theme.Radii.Card)
			V.gradient(hero, Theme.TintedBandGradient(color, 0.5))
			V.pad(hero, gap, gap)
			local align = V.layout(hero, false, 0)
			align.HorizontalAlignment = Enum.HorizontalAlignment.Center
			align.VerticalAlignment = Enum.VerticalAlignment.Center
			local middle = Enum.TextXAlignment.Center
			V.label(
				hero,
				string.upper(rarity) .. "   /   OWNED " .. UI.FormatCommas(owned),
				row(M.ModalPadding),
				"Micro",
				color.Light,
				middle
			)
			if exchange and Config.Units[e.ResultItemId] then
				local view = V.frame(hero, row(M.TabMinWidth + M.PillHeight))
				Portrait.AttachFullBodyInspectorRig(view, e.ResultItemId, false)
			else
				V.icon(hero, icon, M.TabMinWidth)
			end
			local title = V.label(hero, name .. "  ×" .. output, row(M.TabHeight), "H3", T.Primary, middle)
			if exchange then
				V.unitName(title, rarity, true)
			end
			V.copy(
				details,
				if def then def.Description else "Exchange boss relics for one secret unit.",
				T.Secondary,
				"Caption"
			)
			if e.RequiredFloor then
				local unlocked = profile and profile.HighestTowerFloor >= e.RequiredFloor
				V.stat(
					details,
					if unlocked then "Profile_BestFloor" else "Icon_LockClosed",
					"Required floor",
					tostring(e.RequiredFloor),
					if unlocked then green else red
				)
			end
			if not exchange then
				local batches = V.stack(details, row(34), true)
				for _, amount in { 1, 5, 10, 0 } do
					V.button(batches, if amount == 0 then "MAX " .. max else "×" .. amount, part(4), function()
						batch = amount
						render()
					end, if amount == batch then accent else nil)
				end
			end
			chain("SOURCES", if def then def.Sources else { "Secret Exchange" })
			chain("USED IN", if def then def.UsedIn else { "Squad" })
			local usable = def and def.IsUsable
			V.button(
				footer,
				if exchange then "EXCHANGE" else "CRAFT ×" .. qty,
				if usable then part(2) else full,
				function()
					if exchange then
						invoke(Remotes.FunctionNames.ExchangeSecretUnit, e.Id)
					else
						invoke(Remotes.FunctionNames.CraftItem, { RecipeId = e.Id, Quantity = qty })
					end
				end,
				accent,
				true,
				max >= qty
			)
			if usable then
				V.button(footer, "Use / Open 1", part(2), function()
					invoke(
						Remotes.FunctionNames.UseConsumable,
						{ ItemId = e.ResultItemId, RequestId = HttpService:GenerateGUID(false) }
					)
				end, nil, false, owned > 0)
			end
		end
		if selectedIndex and listPos.Y == 0 and selectedIndex > 4 then
			list.CanvasPosition = Vector2.new(0, (selectedIndex - 2) * (M.HeaderHeight + gap))
		else
			list.CanvasPosition = listPos
		end
		details.CanvasPosition = detailPos
	end

	search:GetPropertyChangedSignal("Text"):Connect(function()
		list.CanvasPosition = Vector2.zero
		render()
	end)
	local unsubscribe = UI.OnProfileChanged(function()
		render()
	end)
	if not UI.GetProfile() then
		render()
	end
	return function()
		opened = false
		unsubscribe()
	end
end

function CraftModalUI.Init(_controllers: any)
	if not shell then
		shell = V.modal("CraftAltar", "Craft Workshop", accent, mount)
	end
end

function CraftModalUI.Start()
	CraftModalUI.Init(nil)
	UI.EnsureProfileSyncStarted()
end

function CraftModalUI.Open(categoryId: string?)
	CraftModalUI.Start()
	UI.OpenModal("CraftAltar", categoryId)
end

return CraftModalUI
