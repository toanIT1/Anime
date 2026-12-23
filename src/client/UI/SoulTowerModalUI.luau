--!strict

local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.GameConfig)
local Stats = require(Shared.StatCalculator)
local Types = require(Shared.Types)
local Remotes = require(Shared.Remotes)
local UI = require(script.Parent.UIComponents)
local Theme = require(script.Parent.UITheme)
local Items = require(Shared.ItemCatalog)
local Icons = require(script.Parent.AnimeIcons)
local V = require(script.Parent.StationUI)

local SoulTowerModalUI = {}
local M, T, A = Theme.Metrics, Theme.Palette.Text, Theme.Palette.Accents
local accent = A.Teal
local row, part = V.row, V.part
local rightAlign = Enum.TextXAlignment.Right
local middle = Enum.TextXAlignment.Center
local full = UDim2.fromScale(1, 1)
local tower = Config.SoulTower
local ranks: { Types.RankTier } = { "D", "C", "B", "A", "S" }
local tiers = { "Awakening", "Resonance", "Transcendence", "Sovereign" }
local span = tower.MaxLevel / #tiers
local shell: UI.ModalShellHandle?

local function mount(root: Frame, _context: any)
	local left, right = V.split(root, root, full, 0.49, 0.43)
	local column = V.scroll(left, full, accent)
	local details = V.scroll(right, UDim2.new(1, 0, 1, -M.ButtonHeightLarge - M.ListGap), accent)
	local actions = V.stack(right, row(M.ButtonHeightLarge), true)
	local hero = V.card(column, accent)
	local header = V.stack(hero, row(M.SlotSize), true)
	V.icon(header, "Item_GrandSoulCrystal", M.SlotSize)
	local title = V.stack(header, UDim2.new(1, -M.SlotSize - M.ListGap, 1, 0), false, 0)
	local tier = V.label(title, "SOUL SPIRE", row(20), "Body", accent.Light)
	local level = V.label(title, "…", row(40), "Display")
	local track = V.stack(hero, row(M.ProgressThin), true)
	local fills: { Frame } = {}
	for i = 1, #tiers do
		fills[i] = V.bar(track, part(#tiers), Theme.Gradients.ProgressCyan)
	end
	local power = V.stat(hero, "Profile_CombatPower", "Squad power", "—", T.Gold)

	local path = V.stack(column, row(88), true)
	local states: { TextLabel } = {}
	local outlines: { UIStroke } = {}
	for i = 1, #tiers do
		local step = V.stack(path, part(#tiers), false, M.StrokeStrong)
		outlines[i] = V.skin(step, Theme.Palette.Surfaces.Inset)
		V.pad(step, M.StrokeHeavy, M.StrokeHeavy)
		local milestone = tower.MilestoneMaterials[i * span]
		local item = if milestone then Items.Get(milestone.MaterialId) else nil
		local icon = V.frame(step, row(28))
		local art = V.icon(icon, if item then item.IconKey else "Achievements", 28)
		art.AnchorPoint = Vector2.new(0.5, 0.5)
		art.Position = UDim2.fromScale(0.5, 0.5)
		V.label(step, "LV. " .. i * span, row(14), "Micro", T.Muted, middle)
		V.label(step, if item then item.Name else "Max level", row(16), "Caption", T.Primary, middle)
		states[i] = V.label(step, "", row(14), "Micro", T.Muted, middle)
	end

	local squad = V.card(column, nil, M.StrokeStrong)
	local labels = V.stack(squad, row(20), true)
	for i, text in { "ACTIVE SQUAD", "ATK   /   NEXT", "HP   /   NEXT" } do
		V.label(labels, text, part(3), "Micro", T.Muted, if i == 1 then Enum.TextXAlignment.Left else rightAlign)
	end
	local units = {}
	local limits = Config.ServerLimits
	for i = 1, limits.DefaultSquadSlots + limits.GamepassExtraSquadSlots do
		local line = V.stack(squad, row(24), true)
		units[i] = {
			name = V.label(line, "—", part(3), "Caption"),
			atk = V.label(line, "", part(3), "Caption", T.Gold, rightAlign),
			hp = V.label(line, "", part(3), "Caption", T.Green, rightAlign),
		}
	end

	local stats = V.card(details)
	V.heading(stats, "Store_PotentialReset", "Potential bonus", "MULTIPLIER   /   NEXT LEVEL", accent.Light)
	local headings = V.stack(stats, row(22), true)
	V.label(headings, "RANK", part(4), "Caption", T.Muted)
	local current = V.label(headings, "NOW", part(4), "Caption", T.Muted, rightAlign)
	local nextLevel = V.label(headings, "NEXT", part(4), "Caption", accent.Light, rightAlign)
	V.label(headings, "GAIN", part(4), "Caption", T.Green, rightAlign)
	local rows = {}
	for i, rank in ranks do
		local line = V.stack(stats, row(28), true)
		local rankCol = V.frame(line, part(4))
		local badge = V.label(rankCol, rank, UDim2.fromOffset(28, 28), "Price", Theme.PotentialColors[rank], middle)
		V.skin(badge, Theme.TintedSurface(Theme.PotentialColors[rank]), nil, Theme.Radii.Sharp)
		rows[i] = {
			before = V.label(line, "—", part(4), "Body", T.Secondary, rightAlign),
			after = V.label(line, "—", part(4), "Price", T.Primary, rightAlign),
			gain = V.label(line, "—", part(4), "Body", T.Green, rightAlign),
		}
	end
	local costPanel = V.card(details, accent)
	V.label(costPanel, "NEXT LEVEL   /   COST", row(22), "Caption", accent.Light)
	local coins = V.stat(costPanel, "Profile_TowerCoin", "Tower Coins", "—")
	local costBar = V.bar(costPanel, row(M.ProgressThin), Theme.Gradients.ProgressGold)
	local material = V.stack(costPanel, row(M.TabHeight), true)
	local icon = V.icon(material, "Item_SoulEssence", M.PillHeight)
	local materialName =
		V.label(material, "Material", UDim2.new(0.60, -M.PillHeight - M.ListGap, 1, 0), "Body", T.Secondary)
	local requirement = V.label(material, "—", UDim2.new(0.40, -M.ListGap, 1, 0), "Body", T.Muted, rightAlign)

	local busy, allowed, opened = false, false, true
	local single: V.Button
	local batch: V.Button
	local function enable()
		single.Set(allowed and not busy, accent, if busy then "UPGRADING…" else "UPGRADE +1")
		batch.Set(allowed and not busy, nil)
	end
	local function upgrade(count: number)
		if busy or not allowed or not opened then
			return
		end
		busy = true
		enable()
		local ok, result, message = pcall(function()
			return Remotes.GetFunction(Remotes.FunctionNames.UpgradeSoulTower):InvokeServer(count)
		end)
		if not opened then
			return
		end
		busy = false
		enable()
		if not ok or result == false then
			UI.ShowToast(if type(message) == "string" then message else "Upgrade unavailable", "Error")
		elseif type(result) == "table" and result.Message then
			UI.ShowToast(result.Message, if result.Success then "Success" else "Error")
		end
	end
	single = V.button(actions, "UPGRADE +1", part(2), function()
		upgrade(1)
	end, accent, true, false)
	batch = V.button(actions, "Batch +5", part(2), function()
		upgrade(5)
	end, nil, false, false)

	local previous: number?
	local function refresh(profile: Types.PlayerProfileData)
		if not opened then
			return
		end
		local lv = profile.SoulTowerLevel
		local target = math.min(lv + 1, tower.MaxLevel)
		local maxed = lv == target
		local index = math.clamp(math.ceil(lv / span), 1, #tiers)
		level.Text = ("LV. %02d / %d"):format(lv, tower.MaxLevel)
		tier.Text = ("%s   •   Lv. %d–%d"):format(tiers[index], (index - 1) * span + 1, index * span)
		power.Text = UI.FormatCommas(Stats.CalculateSquadTotalPower(profile))
		if previous ~= lv then
			if previous then
				V.reveal(hero)
			end
			previous = lv
			for i, fill in fills do
				V.animate(
					fill,
					{ Size = UDim2.fromScale(math.clamp(lv / span - i + 1, 0, 1), 1) },
					Theme.Effects.Motion.TabSwitch
				)
				local done = lv > i * span or maxed
				states[i].Text = if done then "CLEARED" elseif i == index then "ACTIVE" else "LOCKED"
				states[i].TextColor3 = if done then T.Green elseif i == index then accent.Light else T.Muted
				outlines[i].Color = if i == index then accent.Base else Theme.StrokePresets.Hairline.Color
			end
		end
		for i, row in units do
			local unit = profile.Units[profile.ActiveSquad[i]]
			if unit then
				local def = Config.Units[unit.UnitId]
				row.name.Text = if def then def.Name else unit.UnitId
				local a = Stats.CalculateUnitFinalStats(unit, profile)
				local b = Stats.CalculateUnitFinalStats(unit, profile, 0, target - lv)
				row.atk.Text = string.format("%d → %d", a.Damage, b.Damage)
				row.hp.Text = string.format("%d → %d", a.MaxHP, b.MaxHP)
			else
				row.name.Text = "—"
				row.atk.Text = ""
				row.hp.Text = ""
			end
		end
		current.Text = "LV. " .. lv
		nextLevel.Text = if maxed then "MAX" else "→ LV. " .. target
		for i, rank in ranks do
			local a = Stats.GetLevelMultiplier(lv, rank)
			local b = Stats.GetLevelMultiplier(target, rank)
			local row = rows[i]
			row.before.Text = string.format("%.3f×", a)
			row.after.Text = string.format("%.3f×", b)
			row.gain.Text = if maxed then "MAX" else string.format("+%.2f%%", (b / a - 1) * 100)
		end
		local cost, id, amount = tower.GetUpgradeCost(lv)
		local have = profile.Currencies.TowerCoin
		local owned = if id then profile.Materials[id] or 0 else 0
		coins.Text = if maxed then "MAX LEVEL" else UI.FormatCommas(have) .. " / " .. UI.FormatCommas(cost)
		coins.TextColor3 = if maxed or have >= cost then T.Green else T.Red
		V.animate(
			costBar,
			{ Size = UDim2.fromScale(if maxed then 1 else math.clamp(have / math.max(1, cost), 0, 1), 1) }
		)
		local item = if id then Items.Get(id) else nil
		Icons.SetImageKey(icon, if item then item.IconKey else "Item_SoulEssence")
		materialName.Text = if item then item.Name elseif id then id else "Material"
		requirement.Text = if maxed then "Sovereign" elseif id then ("%d / %d"):format(owned, amount) else "None needed"
		requirement.TextColor3 = if not id then T.Muted elseif owned >= amount then T.Green else T.Red
		allowed = not maxed and have >= cost and owned >= amount
		enable()
	end
	local unsubscribe = UI.OnProfileChanged(refresh)
	return function()
		opened = false
		unsubscribe()
	end
end

function SoulTowerModalUI.Init(_controllers: any)
	if not shell then
		shell = V.modal("SoulTower", "Soul Tower", accent, mount)
	end
end

function SoulTowerModalUI.Start()
	SoulTowerModalUI.Init(nil)
	UI.EnsureProfileSyncStarted()
end

function SoulTowerModalUI.Open()
	SoulTowerModalUI.Start()
	UI.OpenModal("SoulTower")
end

return SoulTowerModalUI
