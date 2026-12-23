--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local Catalog = require(Shared.TraitCatalog)
local Stats = require(Shared.StatCalculator)
local Remotes = require(Shared.Remotes)
local UI = require(script.Parent.UIComponents)
local Theme = require(script.Parent.UITheme)
local V = require(script.Parent.StationUI)
local UnitView = require(script.Parent.StationUnitUI)
local TraitModalUI = {}
local M, T, A = Theme.Metrics, Theme.Palette.Text, Theme.Palette.Accents
local row, part = V.row, V.part
local full = UDim2.fromScale(1, 1)
local id = "TraitAltar"
local accent = A.Purple
local shell: UI.ModalShellHandle?
local stopDual = false
local targets: { [string]: boolean } = {}
local double = math.round(Catalog.DOUBLE_TRAIT_CHANCE * 100)

local function rarity(value: string): Theme.AccentSpec
	return Theme.Palette.AccentByRarity[value] or A.Silver
end

local function showcase(parent: GuiObject, def: Catalog.TraitDef, index: boolean)
	local tint = rarity(def.Rarity)
	local card = V.card(parent, tint)
	local header = V.stack(card, row(M.RowHeight), true)
	local side = if index then M.ButtonHeight else M.RowHeight
	V.icon(header, def.IconKey, side)
	local info = V.stack(header, UDim2.new(1, -side - M.ListGap, 1, 0), false, 0)
	local tags = def.Rarity .. "   /   " .. def.Element
	if index then
		tags ..= ("   •   %.2f%%"):format(Catalog.GetDropChancePct(def.Id))
	end
	V.label(info, string.upper(tags), row(20), "Micro", tint.Light)
	V.label(info, def.Name, row(30), if index then "H3" else "Stat")
	V.copy(card, def.Description, T.Secondary, if index then "Caption" else "Body")
end

local function invoke(payload: { [string]: unknown }): any
	local ok, result = pcall(function()
		return Remotes.GetFunction(Remotes.FunctionNames.TraitAction):InvokeServer(payload)
	end)
	if ok and type(result) == "table" then
		return result
	end
	return { Success = false, Message = "Trait altar unavailable." }
end
local function mount(root: Frame, context: any)
	local target = if type(context) == "table" then context.UnitGUID else context
	local selected = if type(target) == "string" then target else UI.GetSelectedUnitGUID() or ""
	local opened, auto, busy, saving = true, false, false, false
	local pendingRoll: thread?
	local shards = 0
	local prefs = Catalog.GetDefaultLockPrefs()
	local roll: (boolean) -> ()
	local display: () -> ()
	local options: () -> ()
	local rolled: { string }?
	local tab = 0
	local body = V.stack(root, full)
	local work = V.frame(body, full)
	local left, right = V.split(root, work, full, 0.53, 0.56)
	local wallet = V.stack(left, row(M.TabHeight), true)
	local counter = V.stat(V.frame(wallet, full), "Item_TraitShard", "Trait Shards", "0", T.Gold)
	local content = UDim2.new(1, 0, 1, -M.TabHeight - M.ListGap)
	local stage = V.scroll(left, content, accent)
	local list = V.scroll(left, content, accent)
	list.Visible = false
	local footer = V.frame(body, row(M.ButtonHeightLarge))
	local layout = V.layout(footer, true)
	local tabs = V.stack(footer, part(2), true)
	local actions = V.stack(footer, part(2), true)
	local function fit()
		local narrow = root.Size.X.Offset < 660 and root.Size.Y.Offset >= 390
		local height = if narrow then M.ButtonHeight + M.ButtonHeightLarge + M.ListGap else M.ButtonHeightLarge
		layout.FillDirection = if narrow then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
		tabs.Size = if narrow then row(M.ButtonHeight) else part(2)
		actions.Size = if narrow then row(M.ButtonHeightLarge) else part(2)
		work.Size = UDim2.new(1, 0, 1, -height - M.ListGap)
		footer.Size = row(height)
	end
	root:GetPropertyChangedSignal("Size"):Connect(fit)
	fit()
	local manual = V.button(actions, "REROLL", UDim2.new(0.6, -M.ListGap / 2, 1, 0), function()
		if not auto then
			roll(false)
		end
	end, accent, true, false)
	local toggle: V.Button
	local function controls()
		if not opened then
			return
		end
		counter.Text = UI.FormatCommas(shards)
		local ready = selected ~= "" and shards >= Catalog.REROLL_COST and not busy and not saving
		manual.Set(
			ready and not auto,
			accent,
			if busy then "ROLLING…" else ("REROLL   /   %d SHARD"):format(Catalog.REROLL_COST)
		)
		toggle.Set(auto or ready, if auto then A.Red else nil, if auto then "STOP AUTO-ROLL" else "Auto-roll")
	end
	local updatePortrait = UnitView.portrait(right, function()
		if busy or auto or saving then
			UI.ShowToast("Finish rolling or saving first.")
			return
		end
		UnitView.pick(selected, id, "Trait Reroll")
	end)
	local function stop()
		if pendingRoll then
			task.cancel(pendingRoll)
			pendingRoll = nil
		end
		auto = false
		controls()
	end
	local function nextRoll()
		pendingRoll = nil
		if opened and auto then
			roll(false)
			if opened and auto then
				pendingRoll = task.delay(0.32, nextRoll)
			end
		end
	end
	toggle = V.button(actions, "Auto-roll", UDim2.new(0.4, -M.ListGap / 2, 1, 0), function()
		if auto then
			stop()
			return
		end
		if busy or saving or shards <= 0 or not opened then
			return
		end
		auto = true
		controls()
		nextRoll()
	end, nil, false, false)

	local buttons: { V.Button } = {}
	options = function()
		if not opened then
			return
		end
		local pos = list.CanvasPosition
		V.clear(list)
		stage.Visible = tab == 0
		list.Visible = tab ~= 0
		for i, b in buttons do
			b.Set(true, if i == tab then accent else nil)
		end
		if tab == 0 then
			return
		end
		V.button(list, "‹  Current traits", row(M.ButtonHeight), function()
			tab = 0
			options()
		end)
		local locks = tab == 3
		local function check(key: string, title: string, tint: Theme.AccentSpec, icon: string?)
			local checked = if key == "Dual" then stopDual elseif locks then prefs[key] else targets[key]
			local b = V.option(list, M.ButtonHeight, if checked then accent else nil, function()
				if key == "Dual" then
					stopDual = not stopDual
					options()
					return
				end
				if not locks then
					targets[key] = not targets[key]
					options()
					return
				end
				if saving or busy or auto then
					UI.ShowToast("Finish rolling or saving first.")
					return
				end
				saving = true
				controls()
				local nextPrefs = table.clone(prefs)
				nextPrefs[key] = not nextPrefs[key]
				local result = invoke({ Action = "UpdateLockPrefs", LockPrefs = nextPrefs })
				saving = false
				if not opened then
					return
				end
				if result.Success then
					prefs = result.LockPrefs
				else
					UI.ShowToast(result.Message)
				end
				controls()
				options()
			end)
			V.icon(b, icon or "Icon_LockClosed", M.PillHeight)
			V.label(b, title, UDim2.new(1, -M.PillHeight - M.ButtonHeight - 2 * M.ListGap, 1, 0), "Body", tint.Light)
			V.label(
				b,
				if checked then "ON" else "OFF",
				UDim2.fromOffset(M.ButtonHeight, M.PillHeight),
				"Caption",
				if checked then T.Green else T.Muted,
				Enum.TextXAlignment.Right
			)
		end
		if tab == 2 then
			V.copy(list, "Stop auto-roll when any selected trait appears.", T.Secondary, "Caption")
			check("Dual", ("Double trait   •   %d%%"):format(double), A.Gold, "Item_TraitShard")
		elseif locks then
			V.label(list, "PROTECT BY RARITY", row(M.PillHeight), "Caption", T.Muted)
			for _, r in Catalog.RarityOrder do
				check(r, r, rarity(r))
			end
			V.label(list, "PROTECT BY TRAIT", row(M.PillHeight), "Caption", T.Muted)
		end
		for _, def in Catalog.List do
			if tab == 1 then
				showcase(list, def, true)
			else
				check(def.Id, def.Name, rarity(def.Rarity), def.IconKey)
			end
		end
		list.CanvasPosition = pos
	end
	for i, title in { "Index " .. #Catalog.List, "Targets", "Locks" } do
		buttons[i] = V.button(tabs, title, part(3), function()
			tab = if tab == i then 0 else i
			list.CanvasPosition = Vector2.zero
			options()
			V.reveal(if tab == 0 then stage else list)
		end)
	end

	display = function()
		V.clear(stage)
		stage.BackgroundTransparency = 1
		local profile = UI.GetProfile()
		local unit = profile and profile.Units[selected]
		if not profile or not unit then
			updatePortrait(nil, nil, nil)
			V.copy(stage, "Select a unit to see its traits.")
			return
		end
		updatePortrait(unit.UnitId, unit.Potential, unit.IsEvolved)
		local snapshot = table.clone(profile)
		snapshot.ActiveSquad = { selected }
		if rolled then
			snapshot.Units = table.clone(profile.Units)
			local copy = table.clone(unit)
			copy.Traits = rolled
			snapshot.Units[selected] = copy
		end
		local traits = rolled or unit.Traits or {}
		local dual = traits[1] and traits[2]
		for i = 1, 2 do
			local caption = if i == 1
				then "01    PRIMARY"
				elseif dual then "02    DUAL RESONANCE"
				else "02    DOUBLE TRAIT"
			V.label(stage, caption, row(20), "Caption", if dual then T.Gold else T.Muted)
			local defTrait = Catalog.Get(traits[i])
			if defTrait then
				showcase(stage, defTrait, false)
			else
				local slot = V.card(stage)
				V.label(
					slot,
					if i == 1 then "Empty slot" else ("%d%% single   /   %d%% double"):format(100 - double, double),
					row(M.TabHeight),
					"Body",
					T.Muted,
					Enum.TextXAlignment.Center
				)
			end
		end
		local summary = V.card(stage, accent)
		V.stat(
			summary,
			"Profile_CombatPower",
			"Unit power",
			UI.FormatCommas(Stats.CalculateSquadTotalPower(snapshot)),
			T.Gold
		)
		V.copy(
			summary,
			"Each roll replaces both slots. Set targets for auto-roll or protect traits with Locks.",
			T.Secondary,
			"Caption"
		)
	end

	local function flash(jackpot: boolean)
		stage.BackgroundColor3 = if jackpot then A.Gold.Base else accent.Base
		stage.BackgroundTransparency = 0.55
		V.animate(
			stage,
			{ BackgroundTransparency = 1 },
			if jackpot then Theme.Effects.Motion.TabSwitch else Theme.Effects.Motion.Hover
		)
		V.reveal(stage)
	end
	roll = function(confirmed)
		if busy or saving or not opened or selected == "" or shards <= 0 then
			stop()
			return
		end
		if tab ~= 0 then
			tab = 0
			options()
		end
		local guid = selected
		busy = true
		controls()
		local result = invoke({ Action = "Roll", UnitGUID = guid, ConfirmProtected = confirmed })
		busy = false
		controls()
		if not opened or guid ~= selected then
			return
		end
		if result.RequiresConfirm then
			stop()
			local names = {}
			for _, key in result.ProtectedTraits do
				local trait = Catalog.Get(key)
				table.insert(names, if trait then trait.Name .. " (" .. trait.Rarity .. ")" else key)
			end
			UI.ShowConfirmDialog({
				Title = "Overwrite protected traits?",
				Message = "Rerolling replaces both slots, including " .. table.concat(names, ", ") .. ".",
				ConfirmText = "OVERWRITE",
				OnConfirm = function()
					if opened and selected == guid and not auto then
						roll(true)
					end
				end,
			})
			return
		end
		if not result.Success then
			stop()
			UI.ShowToast(result.Message)
			return
		end
		local traits: { string } = result.Traits
		rolled = traits
		shards = result.RemainingShards
		local hit = stopDual and result.IsDoubleRoll
		local jackpot = result.IsDoubleRoll
		for _, key in traits do
			local trait = Catalog.Get(key)
			if targets[key] then
				hit = true
			end
			if trait and trait.Rarity == "Mythical" then
				jackpot = true
			end
		end
		if hit or shards <= 0 then
			stop()
		end
		display()
		controls()
		flash(jackpot)
	end

	local function refresh()
		if not opened then
			return
		end
		local profile = UI.GetProfile()
		rolled = nil
		if profile then
			if not profile.Units[selected] then
				stop()
				selected = profile.ActiveSquad[1] or ""
				if not profile.Units[selected] then
					selected = next(profile.Units) or ""
				end
			end
			shards = profile.Materials[Catalog.REROLL_MATERIAL_ID] or 0
			if shards <= 0 then
				stop()
			end
			local locks = profile.TraitLockPrefs or Catalog.GetDefaultLockPrefs()
			if prefs ~= locks then
				prefs = locks
				if tab == 3 then
					options()
				end
			end
		end
		display()
		controls()
	end
	options()
	controls()
	local unsubscribe = UI.OnProfileChanged(function()
		if not opened then
			return
		end
		-- Roll responses already refresh both slots during a streak.
		local profile = UI.GetProfile()
		if
			auto
			and profile
			and profile.Units[selected]
			and (profile.Materials[Catalog.REROLL_MATERIAL_ID] or 0) > 0
		then
			return
		end
		refresh()
	end)
	return function()
		opened = false
		stop()
		unsubscribe()
	end
end

function TraitModalUI.Init(_controllers: any)
	UI.EnsureProfileSyncStarted()
end

function TraitModalUI.Start()
	if not shell then
		shell = V.modal(id, "Trait Reroll", accent, mount)
	end
end

function TraitModalUI.Open(unitGUID: string?)
	TraitModalUI.Start()
	UI.OpenModal(id, unitGUID)
end

return TraitModalUI
