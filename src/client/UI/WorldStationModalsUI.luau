--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

local UITheme = require(script.Parent.UITheme)
local UIComponents = require(script.Parent.UIComponents)
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)

type StationType =
	"Egg"
	| "Evolution"
	| "PotentialTransfer"
	| "Craft"
	| "Forge"
	| "Mine"
	| "Trial"
	| "Raid"
	| "Leaderboards"

local STATION_TABS: { { Id: StationType, Title: string } } = {
	{ Id = "Egg", Title = "SUMMON EGG" },
	{ Id = "Evolution", Title = "EVOLUTION ALTAR" },
	{ Id = "PotentialTransfer", Title = "POTENTIAL TRANSFER" },
	{ Id = "Craft", Title = "CRAFT TABLE" },
	{ Id = "Forge", Title = "BLACKSMITH FORGE +10" },
	{ Id = "Mine", Title = "MINING STATION" },
	{ Id = "Trial", Title = "TRIAL TOWER (25M)" },
	{ Id = "Raid", Title = "RAID LOBBY (10M)" },
	{ Id = "Leaderboards", Title = "GLOBAL LEADERBOARDS" },
}

local EGG_WORLDS: { Types.WorldId } = { "DragonBall", "OnePiece", "JujutsuKaisen" }
local AUTO_FILTER_RARITIES: { Types.Rarity } = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }
local FORGE_SLOTS: { Types.EquipmentSlot } = { "Weapon", "Armor", "Boots", "Necklace" }

local PROXIMITY_POPUP_W = 340
local PROXIMITY_POPUP_H = 438

local RARITY_ORDER: { [string]: number } = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythical = 6,
	Secret = 7,
	Craft = 8,
}

local WorldStationModalsUI = {}

local isInitialized = false
local isStarted = false
local modalShell: UIComponents.ModalShellHandle? = nil
local currentStation: StationType = "Egg"

local stationContainers: { [StationType]: Frame } = {}

-- Per-station state
local selectedEggWorld: Types.WorldId = "DragonBall"
local autoHatchLoopRunning = false
local eggWobbleConn: RBXScriptConnection? = nil
local eggWobbleViewport: Frame? = nil

local selectedEvoUnitGUID: string? = nil
local selectedTransferSourceGUID: string? = nil
local selectedTransferTargetGUID: string? = nil
local selectedCraftWorld: Types.WorldId = "DragonBall"
local selectedCraftFodders: { [string]: boolean } = {}

local selectedForgeSlot: Types.EquipmentSlot? = nil
local selectedEnhanceEquipGUID: string? = nil
local selectedHammerId: ("IronHammer" | "MasterHammer")? = nil
local useProtectionHammer = false

local selectedRaidWorld: Types.WorldId = "DragonBall"
local cachedRaidRooms: { any } = {}
local cachedLeaderboards: any = nil

local currentCutsceneFrame: Frame? = nil

type ProximityCellHandle = {
	Rarity: Types.Rarity,
	DimCover: Frame,
	XBadge: Frame,
}

type ProximityFilterPillHandle = {
	Rarity: Types.Rarity,
	Button: TextButton,
	BgFill: Frame,
	Gradient: UIGradient,
	Stroke: UIStroke,
	Label: TextLabel,
	XBadge: Frame,
}

local proximityEggPopup: Frame? = nil
local proximityEggScale: UIScale? = nil
local proximityEggWorldId: Types.WorldId = "DragonBall"
local isProximityEggOpen = false
local proximityHideToken = 0
local proximityRenderConn: RBXScriptConnection? = nil
local proximityInputConn: RBXScriptConnection? = nil
local eggActionDebounceClock = 0

local proximityBuiltWorldId: Types.WorldId? = nil
local proximityPityStroke: UIStroke? = nil
local proximityPityFill: Frame? = nil
local proximityPityGradient: UIGradient? = nil
local proximityPityTitleLabel: TextLabel? = nil
local proximityPityCountLabel: TextLabel? = nil
local proximityPityFillTween: Tween? = nil
local proximityDeleteBtn: UIComponents.GlossyButtonHandle? = nil
local proximityAutoBtn: UIComponents.GlossyButtonHandle? = nil
local proximityFilterCells: { ProximityCellHandle } = {}
local proximityFilterPills: { ProximityFilterPillHandle } = {}

-- ============================================================================
-- HELPERS
-- ============================================================================
local function clearChildren(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function makeLabel(
	parent: Instance,
	text: string,
	size: UDim2,
	pos: UDim2,
	textSize: number,
	color: Color3?,
	alignX: Enum.TextXAlignment?,
	font: Enum.Font?,
	strokeThick: number?
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size = size
	lbl.Position = pos
	lbl.BackgroundTransparency = 1
	lbl.Font = font or UITheme.Fonts.Primary
	lbl.Text = text
	lbl.TextSize = textSize
	lbl.TextColor3 = color or UITheme.Colors.TextWhite
	lbl.TextXAlignment = alignX or Enum.TextXAlignment.Left
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = 56
	lbl.Parent = parent
	UIComponents.ApplyTextStroke(lbl, strokeThick or UITheme.Stroke.SmallThickness)
	return lbl
end

local function makeCardFrame(parent: Instance, name: string, size: UDim2, pos: UDim2, bgColor: Color3?, strokeColor: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = bgColor or UITheme.Colors.CardSurface
	f.BorderSizePixel = 0
	f.ZIndex = 54
	f.Parent = parent

	local c = Instance.new("UICorner")
	c.CornerRadius = UITheme.Corners.RowCard
	c.Parent = f

	local s = Instance.new("UIStroke")
	s.Color = strokeColor or UITheme.Colors.RecessedBorder
	s.Thickness = 2
	s.Parent = f

	return f
end

local function getGearIconType(slot: string): string
	if slot == "Weapon" then
		return "SwordGear"
	elseif slot == "Armor" then
		return "ArmorGear"
	elseif slot == "Boots" then
		return "BootsGear"
	else
		return "NecklaceGear"
	end
end

local function isRemoteEggOpen(worldId: Types.WorldId): boolean
	local eggCfg = GameConfig.Gacha.Eggs[worldId]
	if not eggCfg then
		return true
	end
	local localPlayer = Players.LocalPlayer
	local char = localPlayer and localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return true
	end
	local dist = (hrp.Position - eggCfg.Position).Magnitude
	return dist > 28
end

local function formatPlaytime(sec: number): string
	local s = math.max(0, math.floor(sec))
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	return string.format("%dh %02dm", h, m)
end

local function getBaseEggPoolForWorld(worldId: Types.WorldId): { { Def: Types.UnitDefinition, ChancePct: number } }
	local unitsInWorld: { Types.UnitDefinition } = {}
	local countByRarity: { [string]: number } = {}
	for _, def in pairs(GameConfig.Units) do
		if def.WorldId == worldId and def.IsBaseIndexUnit then
			table.insert(unitsInWorld, def)
			countByRarity[def.Rarity] = (countByRarity[def.Rarity] or 0) + 1
		end
	end
	table.sort(unitsInWorld, function(a, b)
		local ra = RARITY_ORDER[a.Rarity] or 0
		local rb = RARITY_ORDER[b.Rarity] or 0
		if ra ~= rb then
			return ra < rb
		end
		return a.Name < b.Name
	end)

	local weightByRarity: { [string]: number } = {}
	for _, entry in ipairs(GameConfig.Gacha.RarityWeights) do
		weightByRarity[entry.Rarity] = entry.Weight
	end

	local result: { { Def: Types.UnitDefinition, ChancePct: number } } = {}
	for _, def in ipairs(unitsInWorld) do
		local w = weightByRarity[def.Rarity] or 0
		local cnt = math.max(1, countByRarity[def.Rarity] or 1)
		table.insert(result, {
			Def = def,
			ChancePct = w / cnt,
		})
	end
	return result
end

local function safeInvoke(fnName: string, ...: any): (boolean, any)
	local args = { ... }
	local ok, res = pcall(function()
		local fn = Remotes.GetFunction(fnName)
		return fn:InvokeServer(table.unpack(args))
	end)
	if not ok then
		UIComponents.ShowToast("Loi ket noi: " .. tostring(res), "Error")
		return false, nil
	end
	return true, res
end

-- ============================================================================
-- SUMMON CUTSCENE (POPUP LAYER)
-- ============================================================================
function WorldStationModalsUI.PlaySummonCutscene(unitId: string, rarity: string, potential: string)
	local popupLayer = UIComponents.GetPopupLayer()
	if currentCutsceneFrame and currentCutsceneFrame.Parent then
		currentCutsceneFrame:Destroy()
		currentCutsceneFrame = nil
	end

	local def = GameConfig.Units[unitId]
	local unitName = if def then def.Name else unitId
	local rVis = UITheme.GetRarityVisual(rarity)

	local overlay = Instance.new("TextButton")
	overlay.Name = "SummonCutsceneOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.fromRGB(6, 10, 18)
	overlay.BackgroundTransparency = 0.2
	overlay.Text = ""
	overlay.AutoButtonColor = false
	overlay.ZIndex = 120
	overlay.Parent = popupLayer
	currentCutsceneFrame = overlay :: any

	local card = Instance.new("Frame")
	card.Name = "CutsceneCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(360, 420)
	card.BackgroundColor3 = UITheme.Colors.ModalBody
	card.BorderSizePixel = 0
	card.ZIndex = 122
	card.Parent = overlay

	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0, 22)
	cc.Parent = card

	local cs = Instance.new("UIStroke")
	cs.Color = rVis.Stroke
	cs.Thickness = 4.5
	cs.Parent = card

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(rVis.BgTop, rVis.BgBottom)
	grad.Parent = card

	local scale = Instance.new("UIScale")
	scale.Scale = 0.45
	scale.Parent = card
	TweenService:Create(scale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()

	makeLabel(card, "SUMMONED!", UDim2.new(1, -20, 0, 34), UDim2.fromOffset(10, 12), 26, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 3.0)

	local rigFrame = Instance.new("Frame")
	rigFrame.Size = UDim2.fromOffset(240, 240)
	rigFrame.AnchorPoint = Vector2.new(0.5, 0)
	rigFrame.Position = UDim2.new(0.5, 0, 0, 52)
	rigFrame.BackgroundTransparency = 1
	rigFrame.ZIndex = 124
	rigFrame.Parent = card
	PortraitAndIconRenderer.AttachFullBodyInspectorRig(rigFrame, unitId, def and def.IsEvolvedForm or false, potential)

	makeLabel(card, string.upper(unitName), UDim2.new(1, -24, 0, 34), UDim2.fromOffset(12, 298), 24, UITheme.Colors.TextWhite, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.5)
	makeLabel(card, string.upper(rarity), UDim2.new(0.5, -16, 0, 28), UDim2.fromOffset(16, 336), 18, rVis.TextColor, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 2.0)

	local potLbl = makeLabel(card, "POTENTIAL: " .. potential, UDim2.new(0.5, -16, 0, 28), UDim2.new(0.5, 0, 0, 336), 18, UITheme.PotentialColors[potential] or UITheme.Colors.TextWhite, Enum.TextXAlignment.Right, UITheme.Fonts.Primary, 2.0)
	if potential == "S" then
		local holo = Instance.new("UIGradient")
		holo.Color = UITheme.HoloSSequence
		holo.Parent = potLbl
	end

	makeLabel(card, "Click anywhere to continue", UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 384), 13, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4)

	local dismissed = false
	local function dismiss()
		if dismissed then
			return
		end
		dismissed = true
		if overlay.Parent then
			overlay:Destroy()
		end
		if currentCutsceneFrame == overlay :: any then
			currentCutsceneFrame = nil
		end
	end

	overlay.Activated:Connect(dismiss)
	task.delay(3.5, dismiss)
end

-- ============================================================================
-- STATION 1: EGG (SUMMON EGG)
-- ============================================================================
local refreshStationContent: (station: StationType) -> ()

local function startAutoHatchLoop()
	if autoHatchLoopRunning then
		return
	end
	autoHatchLoopRunning = true
	task.spawn(function()
		while autoHatchLoopRunning do
			local profile = UIComponents.GetProfile()
			if not profile or not profile.AutoGacha or not profile.AutoGacha.AutoOpenEnabled then
				break
			end
			local ok, res = safeInvoke(Remotes.FunctionNames.RollEgg, {
				WorldId = selectedEggWorld,
				Count = 1,
				IsRemoteUI = isRemoteEggOpen(selectedEggWorld),
			})
			if not ok or not res or not res.Success then
				if res and res.Message then
					UIComponents.ShowToast(res.Message, "Warning")
				end
				-- Turn off auto hatch on server failure (e.g. out of gold / full bag)
				safeInvoke(Remotes.FunctionNames.SetAutoGachaConfig, { AutoOpenEnabled = false })
				break
			end
			if res.Results then
				for _, r in ipairs(res.Results) do
					if r.Rarity == "Legendary" or r.Rarity == "Mythical" or r.Rarity == "Secret" or r.Potential == "S" then
						WorldStationModalsUI.PlaySummonCutscene(r.UnitId, r.Rarity, r.Potential)
						break
					end
				end
			end
			task.wait(0.85)
		end
		autoHatchLoopRunning = false
	end)
end

local function resolveEggWorldId(worldAttr: any): Types.WorldId
	if worldAttr == "DragonBall" or worldAttr == "OnePiece" or worldAttr == "JujutsuKaisen" then
		return worldAttr :: Types.WorldId
	end
	return selectedEggWorld
end

local function isFilterableRarity(rarity: string): boolean
	for _, r in ipairs(AUTO_FILTER_RARITIES) do
		if r == rarity then
			return true
		end
	end
	return false
end

local function formatEggChancePct(pct: number): string
	if math.abs(pct - math.round(pct)) < 0.01 then
		return string.format("%d%%", math.round(pct))
	elseif pct >= 1 then
		return string.format("%.1f%%", pct)
	else
		return string.format("%.2f%%", pct)
	end
end

local function executeEggRoll(worldId: Types.WorldId, count: number)
	local ok, res = safeInvoke(Remotes.FunctionNames.RollEgg, {
		WorldId = worldId,
		Count = count,
		IsRemoteUI = isRemoteEggOpen(worldId),
	})
	if not ok or not res then
		return
	end
	if not res.Success then
		UIComponents.ShowToast(res.Message or "Khong the mo trung", "Error")
		return
	end
	if res.Results and #res.Results > 0 then
		local first = res.Results[1]
		UIComponents.ShowToast(string.format("Mo trung x%d thanh cong! (%s)", #res.Results, first.UnitName), "Success")
		for _, r in ipairs(res.Results) do
			if r.Rarity == "Legendary" or r.Rarity == "Mythical" or r.Rarity == "Secret" or r.Potential == "S" then
				WorldStationModalsUI.PlaySummonCutscene(r.UnitId, r.Rarity, r.Potential)
				break
			end
		end
	end
end

local function toggleEggAutoHatch(worldId: Types.WorldId, profile: Types.PlayerProfileData?)
	local isAutoEnabled = if profile and profile.AutoGacha then profile.AutoGacha.AutoOpenEnabled else false
	local nextState = not isAutoEnabled
	selectedEggWorld = worldId
	local ok, res = safeInvoke(Remotes.FunctionNames.SetAutoGachaConfig, {
		AutoOpenEnabled = nextState,
		WorldId = worldId,
		Count = 1,
		IsRemoteUI = isRemoteEggOpen(worldId),
	})
	if ok and res and res.Success then
		UIComponents.ShowToast(if nextState then "Bat Auto Hatch!" else "Tat Auto Hatch!", "Info")
		if nextState then
			startAutoHatchLoop()
		end
	elseif res and res.Message then
		UIComponents.ShowToast(res.Message, "Error")
	end
end

local function getHUDScaleFactor(): number
	local hud = UIComponents.GetHUDLayer()
	local uiScale = hud:FindFirstChildOfClass("UIScale")
	return if uiScale and uiScale.Scale > 0 then uiScale.Scale else 1
end

local function getPlayerCharacterAnchorPart(): BasePart?
	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		return nil
	end
	local character = localPlayer.Character
	if not character then
		return nil
	end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return character.PrimaryPart
end

local function updateProximityEggViewportPosition()
	local popup = proximityEggPopup
	if not isProximityEggOpen or not popup or not popup.Visible then
		return
	end

	local cam = Workspace.CurrentCamera
	local rootPart = getPlayerCharacterAnchorPart()
	if not cam or not rootPart then
		popup.Position = UDim2.fromScale(0.68, 0.50)
		return
	end

	local vp = cam.ViewportSize
	if vp.X <= 0 or vp.Y <= 0 then
		popup.Position = UDim2.fromScale(0.68, 0.50)
		return
	end

	local screenPos, _ = cam:WorldToViewportPoint(rootPart.Position + Vector3.new(0, 1.2, 0))
	if screenPos.Z <= 0 then
		popup.Position = UDim2.fromScale(0.68, 0.50)
		return
	end

	local hudS = getHUDScaleFactor()
	local halfW = PROXIMITY_POPUP_W * 0.5 * hudS
	local halfH = PROXIMITY_POPUP_H * 0.5 * hudS

	-- Always anchor to the RIGHT of the player character regardless of camera angle
	local rawX = screenPos.X + 195 * hudS
	local rawY = screenPos.Y - 12 * hudS

	local minX = vp.X * 0.56 + halfW
	local maxX = vp.X - halfW - 16 * hudS
	if maxX < minX then
		maxX = math.max(halfW, vp.X - halfW - 8 * hudS)
		minX = math.min(maxX, vp.X * 0.56 + halfW * 0.4)
		if maxX < minX then
			minX = maxX
		end
	end

	local minY = halfH + 64 * hudS
	local maxY = vp.Y - halfH - 18 * hudS
	if maxY < minY then
		minY = vp.Y * 0.5
		maxY = minY
	end

	local clampedX = math.clamp(rawX, minX, maxX)
	local clampedY = math.clamp(rawY, minY, maxY)

	-- Keep clear of the bottom-center combat cluster (Sprint / Attack / Skill)
	local combatHalfW = 148 * hudS
	local combatTopY = vp.Y - 118 * hudS
	if (clampedX + halfW) > (vp.X * 0.5 - combatHalfW) and (clampedX - halfW) < (vp.X * 0.5 + combatHalfW) then
		if (clampedY + halfH) > combatTopY then
			clampedY = math.max(minY, combatTopY - halfH - 8 * hudS)
		end
	end

	popup.Position = UDim2.fromScale(clampedX / vp.X, clampedY / vp.Y)
end

local function buildClearedFilterMap(): { [Types.Rarity]: boolean }
	local cleared: { [Types.Rarity]: boolean } = {}
	for _, rar in ipairs(AUTO_FILTER_RARITIES) do
		cleared[rar] = false
	end
	return cleared
end

local function countActiveAutoDeletes(autoDeleteMap: { [Types.Rarity]: boolean }): number
	local count = 0
	for _, rar in ipairs(AUTO_FILTER_RARITIES) do
		if autoDeleteMap[rar] == true then
			count += 1
		end
	end
	return count
end

local function sendAutoDeleteUpdate(nextDeleteMap: { [Types.Rarity]: boolean }): (boolean, any)
	-- Clear AutoFuseRarities when configuring Auto-Delete to prevent delete/fuse conflicts
	return safeInvoke(Remotes.FunctionNames.SetAutoGachaConfig, {
		AutoDeleteRarities = nextDeleteMap,
		AutoFuseRarities = buildClearedFilterMap(),
	})
end

local function toggleAutoDeleteRarity(rarity: Types.Rarity)
	local curProf = UIComponents.GetProfile()
	local curAuto = curProf and curProf.AutoGacha
	local curMap = if curAuto and curAuto.AutoDeleteRarities then curAuto.AutoDeleteRarities else {}
	local nextMap = table.clone(curMap)
	nextMap[rarity] = not (curMap[rarity] == true)
	sendAutoDeleteUpdate(nextMap)
end

local function toggleQuickAutoDelete(profile: Types.PlayerProfileData?)
	if not profile then
		return
	end
	local autoCfg = profile.AutoGacha
	local autoDeleteMap = if autoCfg and autoCfg.AutoDeleteRarities then autoCfg.AutoDeleteRarities else {}
	local activeCount = countActiveAutoDeletes(autoDeleteMap)

	if activeCount > 0 then
		local ok, res = sendAutoDeleteUpdate(buildClearedFilterMap())
		if ok and res and res.Success then
			UIComponents.ShowToast("Auto-Delete: OFF", "Info")
		end
		return
	end

	local quickPreset: { [Types.Rarity]: boolean } = {
		Common = true,
		Uncommon = true,
		Rare = true,
		Epic = true,
		Legendary = false,
	}
	local ok, res = sendAutoDeleteUpdate(quickPreset)
	if ok and res and res.Success then
		UIComponents.ShowToast("Auto-Delete: Common - Epic", "Success")
	elseif res and res.Message then
		UIComponents.ShowToast(res.Message, "Warning")
	end
end

local function resolveActivePityInfo(profile: Types.PlayerProfileData?): (Types.PityStage, number, number)
	local counters = profile and profile.PityCounters
	local activeStage: Types.PityStage = if counters and counters.ActiveStage == "Mythical"
		then "Mythical"
		else "Legendary"
	if activeStage == "Mythical" then
		local cur = if counters then counters.Mythical else 0
		return "Mythical", cur, GameConfig.Gacha.PityThresholds.Mythical
	end
	local cur = if counters then counters.Legendary else 0
	return "Legendary", cur, GameConfig.Gacha.PityThresholds.Legendary
end

local function makePopupLabel(
	parent: Instance,
	text: string,
	size: UDim2,
	pos: UDim2,
	textSize: number,
	color: Color3,
	alignX: Enum.TextXAlignment,
	font: Enum.Font,
	zIndex: number,
	anchor: Vector2?
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size = size
	lbl.Position = pos
	lbl.AnchorPoint = anchor or Vector2.new(0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = font
	lbl.Text = text
	lbl.TextSize = textSize
	lbl.TextColor3 = color
	lbl.TextXAlignment = alignX
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = zIndex
	lbl.Parent = parent
	return lbl
end

local PITY_LEGENDARY_GRAD = ColorSequence.new(Color3.fromRGB(253, 224, 71), Color3.fromRGB(249, 115, 22))
local PITY_MYTHICAL_GRAD = ColorSequence.new(Color3.fromRGB(251, 113, 133), Color3.fromRGB(147, 51, 234))
local PITY_LEGENDARY_STROKE = Color3.fromRGB(250, 204, 21)
local PITY_MYTHICAL_STROKE = Color3.fromRGB(192, 132, 252)

local function updateProximityDynamicStates(profile: Types.PlayerProfileData?)
	local autoCfg = profile and profile.AutoGacha
	local autoDeleteMap = if autoCfg and autoCfg.AutoDeleteRarities then autoCfg.AutoDeleteRarities else {}
	local activeDeleteCount = countActiveAutoDeletes(autoDeleteMap)

	if proximityDeleteBtn then
		proximityDeleteBtn.SetText(if activeDeleteCount > 0
			then string.format("Delete (%d)", activeDeleteCount)
			else "Auto-Delete")
		proximityDeleteBtn.SetPreset(if activeDeleteCount > 0 then "Red" else "DarkTab")
	end

	local stage, pityCur, pityMax = resolveActivePityInfo(profile)
	local ratio = math.clamp(pityCur / math.max(1, pityMax), 0, 1)
	if stage == "Mythical" then
		if proximityPityStroke then
			proximityPityStroke.Color = PITY_MYTHICAL_STROKE
		end
		if proximityPityGradient then
			proximityPityGradient.Color = PITY_MYTHICAL_GRAD
		end
		if proximityPityTitleLabel then
			proximityPityTitleLabel.Text = "MYTHICAL PITY"
		end
	else
		if proximityPityStroke then
			proximityPityStroke.Color = PITY_LEGENDARY_STROKE
		end
		if proximityPityGradient then
			proximityPityGradient.Color = PITY_LEGENDARY_GRAD
		end
		if proximityPityTitleLabel then
			proximityPityTitleLabel.Text = "LEGENDARY PITY"
		end
	end
	if proximityPityCountLabel then
		proximityPityCountLabel.Text = string.format("%d / %d", pityCur, pityMax)
	end
	if proximityPityFill then
		if proximityPityFillTween then
			proximityPityFillTween:Cancel()
		end
		proximityPityFillTween = TweenService:Create(
			proximityPityFill,
			TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = UDim2.fromScale(ratio, 1) }
		)
		if proximityPityFillTween then
			proximityPityFillTween:Play()
		end
	end

	local isAutoEnabled = if autoCfg then autoCfg.AutoOpenEnabled else false
	if proximityAutoBtn then
		proximityAutoBtn.SetText(if isAutoEnabled then "[T] Auto: ON" else "[T] Auto")
		proximityAutoBtn.SetPreset(if isAutoEnabled then "Cyan" else "Gold")
	end

	for _, pill in ipairs(proximityFilterPills) do
		local isDeleted = autoDeleteMap[pill.Rarity] == true
		local rVis = UITheme.GetRarityVisual(pill.Rarity)
		if isDeleted then
			pill.BgFill.BackgroundTransparency = 0
			pill.Gradient.Color = ColorSequence.new(rVis.BgTop, rVis.BgBottom)
			pill.Stroke.Color = Color3.fromRGB(239, 68, 68)
			pill.Stroke.Thickness = 2.0
			pill.Stroke.Transparency = 0
			pill.Label.TextColor3 = UITheme.Colors.TextWhite
			pill.XBadge.Visible = true
		else
			pill.BgFill.BackgroundTransparency = 0.08
			pill.Gradient.Color = ColorSequence.new(Color3.fromRGB(30, 41, 59), Color3.fromRGB(15, 23, 42))
			pill.Stroke.Color = rVis.Stroke
			pill.Stroke.Thickness = 1.6
			pill.Stroke.Transparency = 0.15
			pill.Label.TextColor3 = rVis.TextColor
			pill.XBadge.Visible = false
		end
	end

	for _, cell in ipairs(proximityFilterCells) do
		local isDeleted = autoDeleteMap[cell.Rarity] == true
		cell.DimCover.Visible = isDeleted
		cell.XBadge.Visible = isDeleted
	end
end

local function refreshProximityEggPopup()
	local popup = proximityEggPopup
	if not popup then
		return
	end

	local worldId = proximityEggWorldId
	local profile = UIComponents.GetProfile()
	if proximityBuiltWorldId == worldId and proximityPityFill then
		updateProximityDynamicStates(profile)
		return
	end

	if proximityPityFillTween then
		proximityPityFillTween:Cancel()
		proximityPityFillTween = nil
	end
	for _, child in ipairs(popup:GetChildren()) do
		if not child:IsA("UICorner") and not child:IsA("UIStroke") and not child:IsA("UIGradient") and not child:IsA("UIScale") then
			child:Destroy()
		end
	end
	table.clear(proximityFilterCells)
	table.clear(proximityFilterPills)
	proximityBuiltWorldId = worldId

	local eggCfg = GameConfig.Gacha.Eggs[worldId]

	-- 1. Compact Header (Egg Name + Price + Top-right Auto-Delete indicator pill)
	local titleText = if eggCfg
		then string.format("%s • %s Gold", eggCfg.DisplayName, UIComponents.FormatCompact(eggCfg.GoldCost))
		else "Summon Egg"
	makePopupLabel(
		popup,
		titleText,
		UDim2.new(1, -124, 0, 24),
		UDim2.fromOffset(12, 8),
		15,
		Color3.fromRGB(15, 23, 42),
		Enum.TextXAlignment.Left,
		UITheme.Fonts.Primary,
		33
	)

	proximityDeleteBtn = UIComponents.CreateGlossyButton({
		Parent = popup,
		Name = "QuickAutoDeleteBtn",
		Text = "Auto-Delete",
		Size = UDim2.fromOffset(102, 24),
		Position = UDim2.new(1, -12, 0, 8),
		AnchorPoint = Vector2.new(1, 0),
		CornerRadius = UITheme.Corners.Pill,
		TextSize = 11,
		Preset = "DarkTab",
		ZIndex = 34,
		OnActivated = function()
			toggleQuickAutoDelete(UIComponents.GetProfile())
		end,
	})

	-- 1B. Glossy Single Active Pity Progress Bar (Legendary <-> Mythical)
	local pityBarBg = Instance.new("Frame")
	pityBarBg.Name = "SinglePityBar"
	pityBarBg.Size = UDim2.new(1, -24, 0, 24)
	pityBarBg.Position = UDim2.fromOffset(12, 38)
	pityBarBg.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	pityBarBg.BorderSizePixel = 0
	pityBarBg.ClipsDescendants = true
	pityBarBg.ZIndex = 33
	pityBarBg.Parent = popup

	local pityCorner = Instance.new("UICorner")
	pityCorner.CornerRadius = UITheme.Corners.Pill
	pityCorner.Parent = pityBarBg

	local pityStroke = Instance.new("UIStroke")
	pityStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	pityStroke.Color = PITY_LEGENDARY_STROKE
	pityStroke.Thickness = 2.0
	pityStroke.Parent = pityBarBg
	proximityPityStroke = pityStroke

	local pityFill = Instance.new("Frame")
	pityFill.Name = "PityFill"
	pityFill.Size = UDim2.fromScale(0, 1)
	pityFill.BackgroundColor3 = Color3.new(1, 1, 1)
	pityFill.BorderSizePixel = 0
	pityFill.ZIndex = 34
	pityFill.Parent = pityBarBg
	proximityPityFill = pityFill

	local pityFillCorner = Instance.new("UICorner")
	pityFillCorner.CornerRadius = UITheme.Corners.Pill
	pityFillCorner.Parent = pityFill

	local pityGrad = Instance.new("UIGradient")
	pityGrad.Color = PITY_LEGENDARY_GRAD
	pityGrad.Parent = pityFill
	proximityPityGradient = pityGrad

	local topGloss = Instance.new("Frame")
	topGloss.Name = "TopGloss"
	topGloss.Size = UDim2.new(1, -6, 0.42, 0)
	topGloss.Position = UDim2.fromOffset(3, 2)
	topGloss.BackgroundColor3 = Color3.new(1, 1, 1)
	topGloss.BackgroundTransparency = 0.78
	topGloss.BorderSizePixel = 0
	topGloss.ZIndex = 35
	topGloss.Parent = pityBarBg

	local glossCorner = Instance.new("UICorner")
	glossCorner.CornerRadius = UITheme.Corners.Pill
	glossCorner.Parent = topGloss

	local pityLeftLbl = makePopupLabel(
		pityBarBg,
		"LEGENDARY PITY",
		UDim2.new(0.62, -10, 1, 0),
		UDim2.fromOffset(10, 0),
		11,
		UITheme.Colors.TextWhite,
		Enum.TextXAlignment.Left,
		UITheme.Fonts.Primary,
		36
	)
	pityLeftLbl.TextYAlignment = Enum.TextYAlignment.Center
	UIComponents.ApplyTextStroke(pityLeftLbl, 1.8)
	proximityPityTitleLabel = pityLeftLbl

	local pityRightLbl = makePopupLabel(
		pityBarBg,
		"0 / 50",
		UDim2.new(0.38, -10, 1, 0),
		UDim2.new(1, -10, 0, 0),
		11,
		UITheme.Colors.TextWhite,
		Enum.TextXAlignment.Right,
		UITheme.Fonts.Primary,
		36,
		Vector2.new(1, 0)
	)
	pityRightLbl.TextYAlignment = Enum.TextYAlignment.Center
	UIComponents.ApplyTextStroke(pityRightLbl, 1.8)
	proximityPityCountLabel = pityRightLbl

	-- 1C. Quick 5-Rarity Auto-Delete Filter Pill Strip (Common .. Legendary)
	local filterStrip = Instance.new("Frame")
	filterStrip.Name = "RarityFilterStrip"
	filterStrip.AnchorPoint = Vector2.new(0.5, 0)
	filterStrip.Position = UDim2.new(0.5, 0, 0, 67)
	filterStrip.Size = UDim2.new(1, -24, 0, 24)
	filterStrip.BackgroundTransparency = 1
	filterStrip.ZIndex = 33
	filterStrip.Parent = popup

	local stripLayout = Instance.new("UIListLayout")
	stripLayout.FillDirection = Enum.FillDirection.Horizontal
	stripLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stripLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	stripLayout.Padding = UDim.new(0, 4)
	stripLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stripLayout.Parent = filterStrip

	for idx, rar in ipairs(AUTO_FILTER_RARITIES) do
		local rVis = UITheme.GetRarityVisual(rar)
		local pillBtn = Instance.new("TextButton")
		pillBtn.Name = "FilterPill_" .. rar
		pillBtn.LayoutOrder = idx
		pillBtn.Size = UDim2.fromOffset(60, 24)
		pillBtn.BackgroundTransparency = 1
		pillBtn.BorderSizePixel = 0
		pillBtn.AutoButtonColor = false
		pillBtn.Text = ""
		pillBtn.ClipsDescendants = false
		pillBtn.ZIndex = 34
		pillBtn.Parent = filterStrip

		local pillScale = Instance.new("UIScale")
		pillScale.Scale = 1
		pillScale.Parent = pillBtn

		local bgFill = Instance.new("Frame")
		bgFill.Name = "BgFill"
		bgFill.Size = UDim2.fromScale(1, 1)
		bgFill.BackgroundColor3 = Color3.new(1, 1, 1)
		bgFill.BackgroundTransparency = 0.08
		bgFill.BorderSizePixel = 0
		bgFill.ZIndex = 34
		bgFill.Parent = pillBtn

		local bgCorner = Instance.new("UICorner")
		bgCorner.CornerRadius = UITheme.Corners.Pill
		bgCorner.Parent = bgFill

		local pillGrad = Instance.new("UIGradient")
		pillGrad.Rotation = 90
		pillGrad.Color = ColorSequence.new(Color3.fromRGB(30, 41, 59), Color3.fromRGB(15, 23, 42))
		pillGrad.Parent = bgFill

		local pillStroke = Instance.new("UIStroke")
		pillStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		pillStroke.Color = rVis.Stroke
		pillStroke.Thickness = 1.6
		pillStroke.Transparency = 0.15
		pillStroke.Parent = bgFill

		local pillLbl = makePopupLabel(
			pillBtn,
			rar,
			UDim2.new(1, -6, 1, 0),
			UDim2.fromOffset(3, 0),
			10,
			rVis.TextColor,
			Enum.TextXAlignment.Center,
			UITheme.Fonts.Secondary,
			35
		)
		pillLbl.TextYAlignment = Enum.TextYAlignment.Center
		pillLbl.TextTruncate = Enum.TextTruncate.None
		UIComponents.ApplyTextStroke(pillLbl, 1.4)

		local pxBadge = Instance.new("Frame")
		pxBadge.Name = "PillXBadge"
		pxBadge.AnchorPoint = Vector2.new(1, 0)
		pxBadge.Position = UDim2.new(1, 2, 0, -2)
		pxBadge.Size = UDim2.fromOffset(13, 13)
		pxBadge.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
		pxBadge.BorderSizePixel = 0
		pxBadge.Visible = false
		pxBadge.ZIndex = 36
		pxBadge.Parent = pillBtn

		local pxCorner = Instance.new("UICorner")
		pxCorner.CornerRadius = UITheme.Corners.Pill
		pxCorner.Parent = pxBadge

		local pxStroke = Instance.new("UIStroke")
		pxStroke.Color = UITheme.Colors.TextWhite
		pxStroke.Thickness = 1.2
		pxStroke.Parent = pxBadge

		local pxLbl = makePopupLabel(
			pxBadge,
			"X",
			UDim2.fromScale(1, 1),
			UDim2.fromOffset(0, 0),
			9,
			UITheme.Colors.TextWhite,
			Enum.TextXAlignment.Center,
			UITheme.Fonts.Primary,
			37
		)
		pxLbl.TextYAlignment = Enum.TextYAlignment.Center

		table.insert(proximityFilterPills, {
			Rarity = rar,
			Button = pillBtn,
			BgFill = bgFill,
			Gradient = pillGrad,
			Stroke = pillStroke,
			Label = pillLbl,
			XBadge = pxBadge,
		})

		pillBtn.Activated:Connect(function()
			TweenService:Create(pillScale, TweenInfo.new(0.07), { Scale = 0.92 }):Play()
			task.delay(0.07, function()
				if pillScale.Parent then
					TweenService:Create(pillScale, TweenInfo.new(0.09), { Scale = 1.0 }):Play()
				end
			end)
			toggleAutoDeleteRarity(rar)
		end)
	end

	makePopupLabel(
		popup,
		"Tap pill or unit to Auto-Delete (Common - Legendary)",
		UDim2.new(1, -24, 0, 14),
		UDim2.new(0.5, 0, 0, 94),
		10,
		Color3.fromRGB(100, 116, 139),
		Enum.TextXAlignment.Center,
		UITheme.Fonts.Secondary,
		33,
		Vector2.new(0.5, 0)
	)

	-- 2. Vibrant 3x3 Unit Pool Grid (86x86 cells, CellPadding 8x8)
	local gridHost = Instance.new("Frame")
	gridHost.Name = "PoolGrid3x3"
	gridHost.AnchorPoint = Vector2.new(0.5, 0)
	gridHost.Position = UDim2.new(0.5, 0, 0, 110)
	gridHost.Size = UDim2.fromOffset(274, 274)
	gridHost.BackgroundTransparency = 1
	gridHost.ZIndex = 32
	gridHost.Parent = popup

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(86, 86)
	gridLayout.CellPadding = UDim2.fromOffset(8, 8)
	gridLayout.FillDirection = Enum.FillDirection.Horizontal
	gridLayout.FillDirectionMaxCells = 3
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gridLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = gridHost

	local pool = getBaseEggPoolForWorld(worldId)
	for idx, entry in ipairs(pool) do
		if idx > 9 then
			break
		end
		local def = entry.Def
		local rVis = UITheme.GetRarityVisual(def.Rarity)
		local canFilter = isFilterableRarity(def.Rarity)

		local cardBtn = Instance.new("TextButton")
		cardBtn.Name = def.Id .. "_Cell"
		cardBtn.LayoutOrder = idx
		cardBtn.Size = UDim2.fromOffset(86, 86)
		cardBtn.BackgroundColor3 = Color3.new(1, 1, 1)
		cardBtn.BorderSizePixel = 0
		cardBtn.AutoButtonColor = false
		cardBtn.Text = ""
		cardBtn.ZIndex = 33
		cardBtn.Parent = gridHost

		local cardCorner = Instance.new("UICorner")
		cardCorner.CornerRadius = UDim.new(0, 12)
		cardCorner.Parent = cardBtn

		local cardStroke = Instance.new("UIStroke")
		cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		cardStroke.Color = rVis.Stroke
		cardStroke.Thickness = 2.4
		cardStroke.Parent = cardBtn

		if rVis.IsRainbow then
			UIComponents.AttachRainbowGradient(cardBtn)
		else
			local cardGrad = Instance.new("UIGradient")
			cardGrad.Rotation = 90
			cardGrad.Color = ColorSequence.new(rVis.BgTop, rVis.BgBottom)
			cardGrad.Parent = cardBtn
		end

		local cardScale = Instance.new("UIScale")
		cardScale.Scale = 1
		cardScale.Parent = cardBtn

		local portHolder = Instance.new("Frame")
		portHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		portHolder.Position = UDim2.fromScale(0.5, 0.43)
		portHolder.Size = UDim2.fromOffset(60, 60)
		portHolder.BackgroundTransparency = 1
		portHolder.ZIndex = 34
		portHolder.Parent = cardBtn
		PortraitAndIconRenderer.AttachUnitBustPortrait(portHolder, def.Id, false)

		local pctLbl = makePopupLabel(
			cardBtn,
			formatEggChancePct(entry.ChancePct),
			UDim2.new(1, -6, 0, 18),
			UDim2.new(0.5, 0, 1, -2),
			13,
			UITheme.Colors.TextWhite,
			Enum.TextXAlignment.Center,
			UITheme.Fonts.Primary,
			35,
			Vector2.new(0.5, 1)
		)
		UIComponents.ApplyTextStroke(pctLbl, 2.0)

		if canFilter then
			local dimCover = Instance.new("Frame")
			dimCover.Name = "AutoDeleteDim"
			dimCover.Size = UDim2.fromScale(1, 1)
			dimCover.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
			dimCover.BackgroundTransparency = 0.52
			dimCover.BorderSizePixel = 0
			dimCover.Visible = false
			dimCover.ZIndex = 35
			dimCover.Parent = cardBtn

			local dimCorner = Instance.new("UICorner")
			dimCorner.CornerRadius = UDim.new(0, 12)
			dimCorner.Parent = dimCover

			local xBadge = Instance.new("Frame")
			xBadge.Name = "AutoDeleteBadge"
			xBadge.AnchorPoint = Vector2.new(1, 0)
			xBadge.Position = UDim2.new(1, -3, 0, 3)
			xBadge.Size = UDim2.fromOffset(20, 20)
			xBadge.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
			xBadge.BorderSizePixel = 0
			xBadge.Visible = false
			xBadge.ZIndex = 36
			xBadge.Parent = cardBtn

			local xCorner = Instance.new("UICorner")
			xCorner.CornerRadius = UITheme.Corners.Pill
			xCorner.Parent = xBadge

			local xStroke = Instance.new("UIStroke")
			xStroke.Color = Color3.fromRGB(255, 255, 255)
			xStroke.Thickness = 1.6
			xStroke.Parent = xBadge

			local xLbl = makePopupLabel(
				xBadge,
				"X",
				UDim2.fromScale(1, 1),
				UDim2.fromOffset(0, 0),
				12,
				UITheme.Colors.TextWhite,
				Enum.TextXAlignment.Center,
				UITheme.Fonts.Primary,
				37
			)
			xLbl.TextYAlignment = Enum.TextYAlignment.Center

			local rarKey = def.Rarity :: Types.Rarity
			table.insert(proximityFilterCells, {
				Rarity = rarKey,
				DimCover = dimCover,
				XBadge = xBadge,
			})

			cardBtn.Activated:Connect(function()
				TweenService:Create(cardScale, TweenInfo.new(0.08), { Scale = 0.92 }):Play()
				task.delay(0.08, function()
					if cardScale.Parent then
						TweenService:Create(cardScale, TweenInfo.new(0.1), { Scale = 1.0 }):Play()
					end
				end)
				toggleAutoDeleteRarity(rarKey)
			end)
		end
	end

	-- 3. Bottom Pill Action Row: [E] x1, [R] x3, [T] Auto
	local actionsRow = Instance.new("Frame")
	actionsRow.Name = "HatchActionsRow"
	actionsRow.AnchorPoint = Vector2.new(0.5, 1)
	actionsRow.Position = UDim2.new(0.5, 0, 1, -10)
	actionsRow.Size = UDim2.new(1, -18, 0, 38)
	actionsRow.BackgroundTransparency = 1
	actionsRow.ZIndex = 33
	actionsRow.Parent = popup

	local actionsLayout = Instance.new("UIListLayout")
	actionsLayout.FillDirection = Enum.FillDirection.Horizontal
	actionsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	actionsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	actionsLayout.Padding = UDim.new(0, 7)
	actionsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	actionsLayout.Parent = actionsRow

	UIComponents.CreateGlossyButton({
		Parent = actionsRow,
		Name = "Hatch1Btn",
		Text = "[E] x1",
		Size = UDim2.fromOffset(94, 38),
		LayoutOrder = 1,
		CornerRadius = UITheme.Corners.Pill,
		TextSize = 15,
		Preset = "Green",
		ZIndex = 34,
		OnActivated = function()
			executeEggRoll(worldId, 1)
		end,
	})

	UIComponents.CreateGlossyButton({
		Parent = actionsRow,
		Name = "Hatch3Btn",
		Text = "[R] x3",
		Size = UDim2.fromOffset(94, 38),
		LayoutOrder = 2,
		CornerRadius = UITheme.Corners.Pill,
		TextSize = 15,
		Preset = "Purple",
		ZIndex = 34,
		OnActivated = function()
			executeEggRoll(worldId, 3)
		end,
	})

	proximityAutoBtn = UIComponents.CreateGlossyButton({
		Parent = actionsRow,
		Name = "AutoHatchBtn",
		Text = "[T] Auto",
		Size = UDim2.fromOffset(112, 38),
		LayoutOrder = 3,
		CornerRadius = UITheme.Corners.Pill,
		TextSize = 14,
		Preset = "Gold",
		ZIndex = 34,
		OnActivated = function()
			toggleEggAutoHatch(worldId, UIComponents.GetProfile())
		end,
	})

	updateProximityDynamicStates(profile)
end

local function ensureProximityEggPopup()
	if proximityEggPopup and proximityEggPopup.Parent then
		return
	end
	if proximityPityFillTween then
		proximityPityFillTween:Cancel()
		proximityPityFillTween = nil
	end
	proximityBuiltWorldId = nil
	proximityPityStroke = nil
	proximityPityFill = nil
	proximityPityGradient = nil
	proximityPityTitleLabel = nil
	proximityPityCountLabel = nil
	proximityDeleteBtn = nil
	proximityAutoBtn = nil
	table.clear(proximityFilterCells)
	table.clear(proximityFilterPills)

	local hudLayer = UIComponents.GetHUDLayer()

	local popup = Instance.new("Frame")
	popup.Name = "ProximityEggPopup"
	popup.AnchorPoint = Vector2.new(0.5, 0.5)
	popup.Position = UDim2.fromScale(0.68, 0.50)
	popup.Size = UDim2.fromOffset(PROXIMITY_POPUP_W, PROXIMITY_POPUP_H)
	popup.BackgroundColor3 = Color3.new(1, 1, 1)
	popup.BorderSizePixel = 0
	popup.Visible = false
	popup.ZIndex = 30
	popup.Parent = hudLayer

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 20)
	corner.Parent = popup

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(251, 191, 36)
	stroke.Thickness = 3.5
	stroke.Parent = popup

	local bgGrad = Instance.new("UIGradient")
	bgGrad.Rotation = 90
	bgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 253, 246)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(248, 250, 252)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(219, 240, 254)),
	})
	bgGrad.Parent = popup

	local scale = Instance.new("UIScale")
	scale.Scale = 0.72
	scale.Parent = popup

	proximityEggPopup = popup
	proximityEggScale = scale

	if not proximityRenderConn then
		proximityRenderConn = RunService.RenderStepped:Connect(function()
			updateProximityEggViewportPosition()
		end)
	end

	if not proximityInputConn then
		proximityInputConn = UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
			if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then
				return
			end
			if not isProximityEggOpen or not proximityEggPopup or not proximityEggPopup.Visible then
				return
			end
			if UIComponents.GetActiveModal() ~= nil or currentCutsceneFrame ~= nil then
				return
			end
			if input.UserInputType ~= Enum.UserInputType.Keyboard then
				return
			end

			local now = os.clock()
			if (now - eggActionDebounceClock) < 0.18 then
				return
			end

			if input.KeyCode == Enum.KeyCode.E then
				eggActionDebounceClock = now
				executeEggRoll(proximityEggWorldId, 1)
			elseif input.KeyCode == Enum.KeyCode.R then
				eggActionDebounceClock = now
				executeEggRoll(proximityEggWorldId, 3)
			elseif input.KeyCode == Enum.KeyCode.T then
				eggActionDebounceClock = now
				toggleEggAutoHatch(proximityEggWorldId, UIComponents.GetProfile())
			end
		end)
	end
end

function WorldStationModalsUI.IsProximityEggOpen(): boolean
	return isProximityEggOpen
end

function WorldStationModalsUI.ShowProximityEggPopup(worldAttr: any, _eggWorldPos: Vector3?)
	ensureProximityEggPopup()
	local popup = proximityEggPopup
	local scale = proximityEggScale
	if not popup or not scale then
		return
	end

	local resolvedWorld = resolveEggWorldId(worldAttr)
	selectedEggWorld = resolvedWorld
	proximityEggWorldId = resolvedWorld

	local wasOpen = isProximityEggOpen
	isProximityEggOpen = true
	proximityHideToken += 1

	refreshProximityEggPopup()
	popup.Visible = true
	updateProximityEggViewportPosition()

	if not wasOpen then
		scale.Scale = 0.72
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	else
		scale.Scale = 1.0
	end
end

function WorldStationModalsUI.HideProximityEggPopup()
	if not isProximityEggOpen then
		return
	end
	isProximityEggOpen = false
	proximityHideToken += 1
	local myToken = proximityHideToken

	local popup = proximityEggPopup
	local scale = proximityEggScale
	if not popup or not scale then
		return
	end

	TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.72 }):Play()
	task.delay(0.18, function()
		if proximityHideToken == myToken and not isProximityEggOpen and popup.Parent then
			popup.Visible = false
		end
	end)
end

local function buildEggStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local leftPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.41, -6, 1, 0), UDim2.fromOffset(0, 0))
	local rightPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.59, -6, 1, 0), UDim2.new(0.41, 6, 0, 0))

	-- 3D Wobbling Egg
	local eggStage = Instance.new("Frame")
	eggStage.Size = UDim2.new(1, -20, 0, 128)
	eggStage.Position = UDim2.fromOffset(10, 8)
	eggStage.BackgroundTransparency = 1
	eggStage.ZIndex = 55
	eggStage.Parent = leftPanel
	eggWobbleViewport = eggStage

	local eggHolder = Instance.new("Frame")
	eggHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	eggHolder.Position = UDim2.fromScale(0.5, 0.5)
	eggHolder.Size = UDim2.fromOffset(118, 118)
	eggHolder.BackgroundTransparency = 1
	eggHolder.ZIndex = 56
	eggHolder.Parent = eggStage
	PortraitAndIconRenderer.Attach3DIcon(eggHolder, "GoldenEgg")

	if eggWobbleConn then
		eggWobbleConn:Disconnect()
		eggWobbleConn = nil
	end
	local t0 = os.clock()
	eggWobbleConn = RunService.Heartbeat:Connect(function()
		if not eggHolder.Parent or not container.Visible then
			return
		end
		local elapsed = os.clock() - t0
		eggHolder.Rotation = math.sin(elapsed * 3.2) * 7
		eggHolder.Position = UDim2.new(0.5, 0, 0.5, math.sin(elapsed * 6.4) * 3)
	end)

	-- 3 Map Egg Selector
	local worldRow = Instance.new("Frame")
	worldRow.Size = UDim2.new(1, -16, 0, 38)
	worldRow.Position = UDim2.fromOffset(8, 140)
	worldRow.BackgroundTransparency = 1
	worldRow.ZIndex = 55
	worldRow.Parent = leftPanel

	local worldLayout = Instance.new("UIListLayout")
	worldLayout.FillDirection = Enum.FillDirection.Horizontal
	worldLayout.Padding = UDim.new(0, 6)
	worldLayout.Parent = worldRow

	for _, wId in ipairs(EGG_WORLDS) do
		local eggCfg = GameConfig.Gacha.Eggs[wId]
		local shortName = if wId == "DragonBall" then "DBZ" elseif wId == "OnePiece" then "OP" else "JJK"
		local costText = if eggCfg then UIComponents.FormatCompact(eggCfg.GoldCost) else "?"
		local isSelected = (selectedEggWorld == wId)
		UIComponents.CreateGlossyButton({
			Parent = worldRow,
			Text = string.format("%s (%sG)", shortName, costText),
			Size = UDim2.new(0.333, -4, 1, 0),
			TextSize = 13,
			Preset = if isSelected then "Orange" else "DarkTab",
			OnActivated = function()
				selectedEggWorld = wId
				refreshStationContent("Egg")
			end,
		})
	end

	-- Single Alternating Pity Bar (Legendary <-> Mythical)
	local pityStage, pityCur, pityMax = resolveActivePityInfo(profile)
	local pityTitle = if pityStage == "Mythical"
		then string.format("MYTHICAL PITY: %d / %d", pityCur, pityMax)
		else string.format("LEGENDARY PITY: %d / %d", pityCur, pityMax)
	local pityGrad = if pityStage == "Mythical" then PITY_MYTHICAL_GRAD else PITY_LEGENDARY_GRAD
	local pityBorder = if pityStage == "Mythical" then PITY_MYTHICAL_STROKE else PITY_LEGENDARY_STROKE

	makeLabel(leftPanel, pityTitle, UDim2.new(1, -20, 0, 20), UDim2.fromOffset(10, 198), 14, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.8)
	local pityBg = Instance.new("Frame")
	pityBg.Size = UDim2.new(1, -20, 0, 20)
	pityBg.Position = UDim2.fromOffset(10, 222)
	pityBg.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	pityBg.BorderSizePixel = 0
	pityBg.ClipsDescendants = true
	pityBg.ZIndex = 55
	pityBg.Parent = leftPanel
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UITheme.Corners.Pill
	bc.Parent = pityBg
	local bs = Instance.new("UIStroke")
	bs.Color = pityBorder
	bs.Thickness = 1.8
	bs.Parent = pityBg

	local pityFill = Instance.new("Frame")
	pityFill.Size = UDim2.fromScale(math.clamp(pityCur / math.max(1, pityMax), 0, 1), 1)
	pityFill.BackgroundColor3 = Color3.new(1, 1, 1)
	pityFill.BorderSizePixel = 0
	pityFill.ZIndex = 56
	pityFill.Parent = pityBg
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UITheme.Corners.Pill
	fc.Parent = pityFill
	local fg = Instance.new("UIGradient")
	fg.Color = pityGrad
	fg.Parent = pityFill

	local modalGloss = Instance.new("Frame")
	modalGloss.Size = UDim2.new(1, -6, 0.42, 0)
	modalGloss.Position = UDim2.fromOffset(3, 2)
	modalGloss.BackgroundColor3 = Color3.new(1, 1, 1)
	modalGloss.BackgroundTransparency = 0.78
	modalGloss.BorderSizePixel = 0
	modalGloss.ZIndex = 57
	modalGloss.Parent = pityBg
	local mGc = Instance.new("UICorner")
	mGc.CornerRadius = UITheme.Corners.Pill
	mGc.Parent = modalGloss

	-- Distance indicator
	local remoteFlag = isRemoteEggOpen(selectedEggWorld)
	makeLabel(
		leftPanel,
		if remoteFlag then "Mode: Remote Summon (>28 studs)" else "Mode: Station Pedestal (<=28 studs)",
		UDim2.new(1, -20, 0, 18),
		UDim2.fromOffset(10, 272),
		12,
		if remoteFlag then Color3.fromRGB(56, 189, 248) else Color3.fromRGB(74, 222, 128),
		Enum.TextXAlignment.Center,
		UITheme.Fonts.Secondary,
		1.4
	)

	-- 3 Hatch Buttons
	UIComponents.CreateGlossyButton({
		Parent = leftPanel,
		Text = "Hatch x1",
		Size = UDim2.new(0.48, -12, 0, 44),
		Position = UDim2.fromOffset(10, 298),
		TextSize = 16,
		Preset = "Green",
		OnActivated = function()
			executeEggRoll(selectedEggWorld, 1)
		end,
	})

	UIComponents.CreateGlossyButton({
		Parent = leftPanel,
		Text = "Hatch x3",
		Size = UDim2.new(0.48, -12, 0, 44),
		Position = UDim2.new(0.52, 2, 0, 298),
		TextSize = 16,
		Preset = "Purple",
		OnActivated = function()
			executeEggRoll(selectedEggWorld, 3)
		end,
	})

	local isAutoEnabled = if profile and profile.AutoGacha then profile.AutoGacha.AutoOpenEnabled else false
	UIComponents.CreateGlossyButton({
		Parent = leftPanel,
		Text = if isAutoEnabled then "Auto Hatch: ON (FREE)" else "Auto Hatch (FREE)",
		Size = UDim2.new(1, -20, 0, 44),
		Position = UDim2.fromOffset(10, 352),
		TextSize = 16,
		Preset = if isAutoEnabled then "Cyan" else "Gold",
		OnActivated = function()
			toggleEggAutoHatch(selectedEggWorld, profile)
		end,
	})

	-- Right Panel: 9 Unit Pool Grid + Auto-Delete / Auto-Fuse Filters
	local eggCfg = GameConfig.Gacha.Eggs[selectedEggWorld]
	makeLabel(
		rightPanel,
		if eggCfg then eggCfg.DisplayName .. " Pool (9 Units)" else "Egg Pool",
		UDim2.new(1, -20, 0, 22),
		UDim2.fromOffset(10, 8),
		16,
		UITheme.Colors.TextGold,
		Enum.TextXAlignment.Left,
		UITheme.Fonts.Primary,
		2.0
	)

	local gridFrame = Instance.new("Frame")
	gridFrame.Size = UDim2.new(1, -16, 0, 260)
	gridFrame.Position = UDim2.fromOffset(8, 34)
	gridFrame.BackgroundTransparency = 1
	gridFrame.ZIndex = 55
	gridFrame.Parent = rightPanel

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(152, 80)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = gridFrame

	local pool = getBaseEggPoolForWorld(selectedEggWorld)
	for idx, entry in ipairs(pool) do
		local def = entry.Def
		local rVis = UITheme.GetRarityVisual(def.Rarity)
		local card = makeCardFrame(gridFrame, def.Id, UDim2.fromOffset(152, 80), UDim2.new(), rVis.BgTop, rVis.Stroke)
		card.LayoutOrder = idx

		local portHolder = Instance.new("Frame")
		portHolder.Size = UDim2.fromOffset(60, 68)
		portHolder.Position = UDim2.fromOffset(6, 6)
		portHolder.BackgroundTransparency = 1
		portHolder.ZIndex = 56
		portHolder.Parent = card
		PortraitAndIconRenderer.AttachUnitBustPortrait(portHolder, def.Id, false)

		makeLabel(card, def.Name, UDim2.new(1, -72, 0, 20), UDim2.fromOffset(70, 8), 13, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.7)
		makeLabel(card, def.Rarity, UDim2.new(1, -72, 0, 16), UDim2.fromOffset(70, 30), 11, rVis.TextColor, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)
		makeLabel(card, string.format("%.2f%%", entry.ChancePct), UDim2.new(1, -72, 0, 20), UDim2.fromOffset(70, 50), 13, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.7)
	end

	-- Auto-Delete 5-Rarity Quick Filter Row (Common .. Legendary)
	local autoCfg = profile and profile.AutoGacha
	local autoDeleteMap = if autoCfg and autoCfg.AutoDeleteRarities then autoCfg.AutoDeleteRarities else {}

	makeLabel(rightPanel, "Auto-Delete:", UDim2.fromOffset(92, 24), UDim2.fromOffset(10, 314), 12, Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.6)
	for i, rar in ipairs(AUTO_FILTER_RARITIES) do
		local active = autoDeleteMap[rar] == true
		UIComponents.CreateGlossyButton({
			Parent = rightPanel,
			Text = rar,
			Size = UDim2.fromOffset(72, 28),
			Position = UDim2.fromOffset(102 + (i - 1) * 76, 312),
			TextSize = 11,
			Preset = if active then "Red" else "DarkTab",
			OnActivated = function()
				local newMap = table.clone(autoDeleteMap)
				newMap[rar] = not active
				sendAutoDeleteUpdate(newMap)
			end,
		})
	end

	makeLabel(
		rightPanel,
		"Mythical, Secret, Craft, and Potential S units are always protected from Auto-Delete.",
		UDim2.new(1, -20, 0, 22),
		UDim2.fromOffset(10, 356),
		12,
		UITheme.Colors.TextMuted,
		Enum.TextXAlignment.Left,
		UITheme.Fonts.Secondary,
		1.4
	)
end

-- ============================================================================
-- STATION 2: EVOLUTION (UPGRADE ALTAR)
-- ============================================================================
local function buildEvolutionStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local leftPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.42, -6, 1, 0), UDim2.fromOffset(0, 0))
	local rightPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.58, -6, 1, 0), UDim2.new(0.42, 6, 0, 0))

	makeLabel(leftPanel, "Evolvable Units", UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 8), 15, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.8)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -16, 1, -40)
	scroll.Position = UDim2.fromOffset(8, 34)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ZIndex = 55
	scroll.Parent = leftPanel

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 6)
	listLayout.Parent = scroll

	local unitsList: { Types.UnitInstance } = {}
	if profile then
		for _, u in pairs(profile.Units) do
			local def = GameConfig.Units[u.UnitId]
			if def and def.EvolvesTo and not u.IsEvolved then
				table.insert(unitsList, u)
			end
		end
	end
	table.sort(unitsList, function(a, b)
		if a.Potential == "S" and b.Potential ~= "S" then
			return true
		elseif b.Potential == "S" and a.Potential ~= "S" then
			return false
		end
		return a.Level > b.Level
	end)

	if not selectedEvoUnitGUID or not (profile and profile.Units[selectedEvoUnitGUID]) then
		if #unitsList > 0 then
			selectedEvoUnitGUID = unitsList[1].GUID
		else
			selectedEvoUnitGUID = nil
		end
	end

	for _, u in ipairs(unitsList) do
		local def = GameConfig.Units[u.UnitId]
		local rVis = UITheme.GetRarityVisual(def.Rarity)
		local isSel = (selectedEvoUnitGUID == u.GUID)
		local row = makeCardFrame(scroll, u.GUID, UDim2.new(1, -6, 0, 54), UDim2.new(), if isSel then Color3.fromRGB(30, 58, 95) else UITheme.Colors.CardSurface, if isSel then UITheme.Colors.ActiveCyanUnderline else rVis.Stroke)

		local pFrame = Instance.new("Frame")
		pFrame.Size = UDim2.fromOffset(42, 42)
		pFrame.Position = UDim2.fromOffset(6, 6)
		pFrame.BackgroundTransparency = 1
		pFrame.ZIndex = 56
		pFrame.Parent = row
		PortraitAndIconRenderer.AttachUnitBustPortrait(pFrame, u.UnitId, false)

		makeLabel(row, def.Name, UDim2.new(1, -120, 0, 20), UDim2.fromOffset(54, 6), 14, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.7)
		makeLabel(row, string.format("Lv.%d | Pot: %s", u.Level, u.Potential), UDim2.new(1, -120, 0, 18), UDim2.fromOffset(54, 28), 12, if u.Potential == "S" then UITheme.PotentialColors.S else UITheme.Colors.TextMuted, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)

		UIComponents.CreateGlossyButton({
			Parent = row,
			Text = if isSel then "Selected" else "Pick",
			Size = UDim2.fromOffset(68, 32),
			Position = UDim2.new(1, -74, 0.5, -16),
			TextSize = 12,
			Preset = if isSel then "Cyan" else "DarkTab",
			OnActivated = function()
				selectedEvoUnitGUID = u.GUID
				refreshStationContent("Evolution")
			end,
		})
	end

	-- Right Preview
	local selUnit = if profile and selectedEvoUnitGUID then profile.Units[selectedEvoUnitGUID] else nil
	local selDef = if selUnit then GameConfig.Units[selUnit.UnitId] else nil
	local evoDef = if selDef and selDef.EvolvesTo then GameConfig.Units[selDef.EvolvesTo] else nil

	if not selUnit or not selDef or not evoDef then
		makeLabel(rightPanel, "Chon Unit co the Tien Hoa ben trai (can Lv.50 + Tiem nang S)", UDim2.new(1, -24, 0, 40), UDim2.fromOffset(12, 160), 15, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.5)
		return
	end

	makeLabel(rightPanel, "EVOLUTION PREVIEW", UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 10), 18, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.0)

	local curPort = Instance.new("Frame")
	curPort.Size = UDim2.fromOffset(140, 150)
	curPort.Position = UDim2.fromOffset(36, 52)
	curPort.BackgroundTransparency = 1
	curPort.ZIndex = 56
	curPort.Parent = rightPanel
	PortraitAndIconRenderer.AttachFullBodyInspectorRig(curPort, selUnit.UnitId, false, selUnit.Potential)

	makeLabel(rightPanel, ">>>", UDim2.fromOffset(60, 40), UDim2.fromOffset(210, 110), 26, UITheme.Colors.ActiveCyanUnderline, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.5)

	local nextPort = Instance.new("Frame")
	nextPort.Size = UDim2.fromOffset(140, 150)
	nextPort.Position = UDim2.new(1, -176, 0, 52)
	nextPort.BackgroundTransparency = 1
	nextPort.ZIndex = 56
	nextPort.Parent = rightPanel
	PortraitAndIconRenderer.AttachFullBodyInspectorRig(nextPort, evoDef.Id, true, selUnit.Potential)

	makeLabel(rightPanel, selDef.Name, UDim2.fromOffset(160, 22), UDim2.fromOffset(26, 206), 14, UITheme.Colors.TextWhite, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.7)
	makeLabel(rightPanel, evoDef.Name, UDim2.fromOffset(160, 22), UDim2.new(1, -186, 0, 206), 14, Color3.fromRGB(103, 232, 249), Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.7)

	local matId = selDef.EvolutionMaterial or "SaiyanCore"
	local matNeed = selDef.EvolutionMaterialCount or 5
	local goldNeed = selDef.EvolutionGoldCost or 35000
	local matHave = if profile and profile.Materials then (profile.Materials[matId] or 0) else 0
	local goldHave = if profile then profile.Currencies.Gold else 0

	local reqBox = makeCardFrame(rightPanel, "ReqBox", UDim2.new(1, -24, 0, 110), UDim2.fromOffset(12, 238), UITheme.Colors.ModalInnerDark, UITheme.Colors.RecessedBorder)
	local okLv = selUnit.Level >= 50
	local okPot = selUnit.Potential == "S"
	local okMat = matHave >= matNeed
	local okGold = goldHave >= goldNeed

	makeLabel(reqBox, string.format("1. Level: %d / 50", selUnit.Level), UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 8), 13, if okLv then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)
	makeLabel(reqBox, string.format("2. Potential: %s (Require S)", selUnit.Potential), UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 32), 13, if okPot then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)
	makeLabel(reqBox, string.format("3. Material (%s): %d / %d", matId, matHave, matNeed), UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 56), 13, if okMat then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)
	makeLabel(reqBox, string.format("4. Gold: %s / %s", UIComponents.FormatCompact(goldHave), UIComponents.FormatCompact(goldNeed)), UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 80), 13, if okGold then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)

	local canEvo = okLv and okPot and okMat and okGold
	UIComponents.CreateGlossyButton({
		Parent = rightPanel,
		Text = "EVOLVE UNIT",
		Size = UDim2.new(1, -40, 0, 46),
		Position = UDim2.fromOffset(20, 358),
		TextSize = 18,
		Preset = if canEvo then "HoloEvolve" else "DisabledGrey",
		OnActivated = function()
			-- Pass string GUID directly!
			local ok, res = safeInvoke(Remotes.FunctionNames.EvolveUnit, selUnit.GUID)
			if ok and res then
				UIComponents.ShowToast(res.Message or "Tien hoa!", if res.Success then "Success" else "Error")
				if res.Success and res.NewUnitId then
					WorldStationModalsUI.PlaySummonCutscene(res.NewUnitId, evoDef.Rarity, selUnit.Potential)
				end
			end
		end,
	})
end

-- ============================================================================
-- STATION 3: POTENTIAL TRANSFER
-- ============================================================================
local function buildPotentialTransferStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local leftPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.48, -6, 1, 0), UDim2.fromOffset(0, 0))
	local rightPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.52, -6, 1, 0), UDim2.new(0.48, 6, 0, 0))

	makeLabel(leftPanel, "1. Chon Nguon (Source) & Dich (Target)", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 8), 14, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.7)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -16, 1, -40)
	scroll.Position = UDim2.fromOffset(8, 34)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ZIndex = 55
	scroll.Parent = leftPanel

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = scroll

	local unlockedUnits: { Types.UnitInstance } = {}
	if profile then
		for _, u in pairs(profile.Units) do
			if not u.IsLocked then
				table.insert(unlockedUnits, u)
			end
		end
	end
	table.sort(unlockedUnits, function(a, b)
		return a.Level > b.Level
	end)

	for _, u in ipairs(unlockedUnits) do
		local def = GameConfig.Units[u.UnitId]
		if def then
			local rVis = UITheme.GetRarityVisual(def.Rarity)
			local isSrc = (selectedTransferSourceGUID == u.GUID)
			local isTgt = (selectedTransferTargetGUID == u.GUID)
			local row = makeCardFrame(scroll, u.GUID, UDim2.new(1, -6, 0, 48), UDim2.new(), UITheme.Colors.CardSurface, if isSrc then Color3.fromRGB(250, 204, 21) elseif isTgt then Color3.fromRGB(34, 211, 238) else rVis.Stroke)

			makeLabel(row, string.format("%s [%s]", def.Name, def.Rarity), UDim2.new(1, -155, 0, 20), UDim2.fromOffset(8, 4), 13, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.6)
			makeLabel(row, string.format("Lv.%d | Potential: %s", u.Level, u.Potential), UDim2.new(1, -155, 0, 16), UDim2.fromOffset(8, 26), 11, UITheme.PotentialColors[u.Potential] or UITheme.Colors.TextMuted, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)

			UIComponents.CreateGlossyButton({
				Parent = row,
				Text = if isSrc then "SRC*" else "Src",
				Size = UDim2.fromOffset(62, 30),
				Position = UDim2.new(1, -134, 0.5, -15),
				TextSize = 12,
				Preset = if isSrc then "Gold" else "DarkTab",
				OnActivated = function()
					if selectedTransferTargetGUID == u.GUID then
						selectedTransferTargetGUID = nil
					end
					selectedTransferSourceGUID = u.GUID
					refreshStationContent("PotentialTransfer")
				end,
			})

			UIComponents.CreateGlossyButton({
				Parent = row,
				Text = if isTgt then "TGT*" else "Tgt",
				Size = UDim2.fromOffset(62, 30),
				Position = UDim2.new(1, -68, 0.5, -15),
				TextSize = 12,
				Preset = if isTgt then "Cyan" else "DarkTab",
				OnActivated = function()
					if selectedTransferSourceGUID == u.GUID then
						selectedTransferSourceGUID = nil
					end
					selectedTransferTargetGUID = u.GUID
					refreshStationContent("PotentialTransfer")
				end,
			})
		end
	end

	makeLabel(rightPanel, "POTENTIAL TRANSFER", UDim2.new(1, -20, 0, 28), UDim2.fromOffset(10, 12), 18, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.0)
	makeLabel(rightPanel, "Chuyen Tiem Nang tu Source -> Target cung do hiem (Source se bi tieu huy).", UDim2.new(1, -24, 0, 34), UDim2.fromOffset(12, 42), 12, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4)

	local srcUnit = if profile and selectedTransferSourceGUID then profile.Units[selectedTransferSourceGUID] else nil
	local tgtUnit = if profile and selectedTransferTargetGUID then profile.Units[selectedTransferTargetGUID] else nil
	local srcDef = if srcUnit then GameConfig.Units[srcUnit.UnitId] else nil
	local tgtDef = if tgtUnit then GameConfig.Units[tgtUnit.UnitId] else nil

	local srcCard = makeCardFrame(rightPanel, "SrcSlot", UDim2.new(0.44, 0, 0, 150), UDim2.fromOffset(14, 92), UITheme.Colors.ModalInnerDark, Color3.fromRGB(250, 204, 21))
	local tgtCard = makeCardFrame(rightPanel, "TgtSlot", UDim2.new(0.44, 0, 0, 150), UDim2.new(0.56, -14, 0, 92), UITheme.Colors.ModalInnerDark, Color3.fromRGB(34, 211, 238))

	makeLabel(srcCard, "SOURCE (Consume)", UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 6), 11, Color3.fromRGB(250, 204, 21), Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.5)
	if srcUnit and srcDef then
		local p = Instance.new("Frame")
		p.Size = UDim2.fromOffset(80, 80)
		p.AnchorPoint = Vector2.new(0.5, 0)
		p.Position = UDim2.new(0.5, 0, 0, 26)
		p.BackgroundTransparency = 1
		p.ZIndex = 56
		p.Parent = srcCard
		PortraitAndIconRenderer.AttachUnitBustPortrait(p, srcUnit.UnitId, false)
		makeLabel(srcCard, string.format("%s (%s)", srcDef.Name, srcUnit.Potential), UDim2.new(1, -10, 0, 22), UDim2.fromOffset(5, 114), 13, UITheme.Colors.TextWhite, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.6)
	else
		makeLabel(srcCard, "Chua chon", UDim2.new(1, -10, 0, 22), UDim2.fromOffset(5, 70), 13, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4)
	end

	makeLabel(tgtCard, "TARGET (Receive)", UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 6), 11, Color3.fromRGB(34, 211, 238), Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.5)
	if tgtUnit and tgtDef then
		local p = Instance.new("Frame")
		p.Size = UDim2.fromOffset(80, 80)
		p.AnchorPoint = Vector2.new(0.5, 0)
		p.Position = UDim2.new(0.5, 0, 0, 26)
		p.BackgroundTransparency = 1
		p.ZIndex = 56
		p.Parent = tgtCard
		PortraitAndIconRenderer.AttachUnitBustPortrait(p, tgtUnit.UnitId, false)
		makeLabel(tgtCard, string.format("%s (%s)", tgtDef.Name, tgtUnit.Potential), UDim2.new(1, -10, 0, 22), UDim2.fromOffset(5, 114), 13, UITheme.Colors.TextWhite, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.6)
	else
		makeLabel(tgtCard, "Chua chon", UDim2.new(1, -10, 0, 22), UDim2.fromOffset(5, 70), 13, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4)
	end

	local sameRarity = (srcDef ~= nil and tgtDef ~= nil and srcDef.Rarity == tgtDef.Rarity)
	local costCfg = if tgtDef then GameConfig.Gacha.PotentialTransferCosts[tgtDef.Rarity] else nil
	local costText = if costCfg then string.format("Cost: %s Gold + %d %s", UIComponents.FormatCompact(costCfg.Gold), costCfg.MaterialCount, costCfg.MaterialId) else "Chon du 2 Unit cung do hiem"
	makeLabel(rightPanel, costText, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 268), 13, if sameRarity then UITheme.Colors.TextGold else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.5)

	UIComponents.CreateGlossyButton({
		Parent = rightPanel,
		Text = "TRANSFER POTENTIAL",
		Size = UDim2.new(1, -40, 0, 46),
		Position = UDim2.fromOffset(20, 350),
		TextSize = 16,
		Preset = if sameRarity then "Purple" else "DisabledGrey",
		OnActivated = function()
			if not srcUnit or not tgtUnit then
				UIComponents.ShowToast("Vui long chon du Source va Target", "Warning")
				return
			end
			local ok, res = safeInvoke(Remotes.FunctionNames.TransferPotential, {
				SourceGUID = srcUnit.GUID,
				TargetGUID = tgtUnit.GUID,
			})
			if ok and res then
				UIComponents.ShowToast(res.Message or "Chuyen tiem nang!", if res.Success then "Success" else "Error")
				if res.Success then
					selectedTransferSourceGUID = nil
				end
			end
		end,
	})
end

-- ============================================================================
-- STATION 4: CRAFT MYTHICAL
-- ============================================================================
local function buildCraftStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local leftPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.48, -6, 1, 0), UDim2.fromOffset(0, 0))
	local rightPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.52, -6, 1, 0), UDim2.new(0.48, 6, 0, 0))

	makeLabel(leftPanel, "Chon 4 Mythical chua khoa:", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 8), 14, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.7)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -16, 1, -40)
	scroll.Position = UDim2.fromOffset(8, 34)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ZIndex = 55
	scroll.Parent = leftPanel

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = scroll

	local mythicals: { Types.UnitInstance } = {}
	if profile then
		for _, u in pairs(profile.Units) do
			local def = GameConfig.Units[u.UnitId]
			if def and def.Rarity == "Mythical" and not u.IsLocked then
				table.insert(mythicals, u)
			end
		end
	end

	local selectedList: { string } = {}
	for guid, checked in pairs(selectedCraftFodders) do
		if checked and profile and profile.Units[guid] then
			table.insert(selectedList, guid)
		else
			selectedCraftFodders[guid] = nil
		end
	end

	if #mythicals == 0 then
		makeLabel(scroll, "Khong co Unit Mythical nao chua khoa", UDim2.new(1, -10, 0, 30), UDim2.fromOffset(5, 20), 13, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4)
	end

	for _, u in ipairs(mythicals) do
		local def = GameConfig.Units[u.UnitId]
		local isPicked = selectedCraftFodders[u.GUID] == true
		local row = makeCardFrame(scroll, u.GUID, UDim2.new(1, -6, 0, 48), UDim2.new(), UITheme.Colors.CardSurface, if isPicked then Color3.fromRGB(74, 222, 128) else UITheme.RarityColors.Mythical.Stroke)
		makeLabel(row, def.Name, UDim2.new(1, -90, 0, 20), UDim2.fromOffset(8, 4), 13, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.6)
		makeLabel(row, string.format("Lv.%d | Pot: %s", u.Level, u.Potential), UDim2.new(1, -90, 0, 16), UDim2.fromOffset(8, 26), 11, UITheme.Colors.TextMuted, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)

		UIComponents.CreateGlossyButton({
			Parent = row,
			Text = if isPicked then "Picked" else "Pick",
			Size = UDim2.fromOffset(72, 30),
			Position = UDim2.new(1, -78, 0.5, -15),
			TextSize = 12,
			Preset = if isPicked then "Green" else "DarkTab",
			OnActivated = function()
				if isPicked then
					selectedCraftFodders[u.GUID] = nil
				else
					if #selectedList >= 4 then
						UIComponents.ShowToast("Da chon du 4 Mythical!", "Warning")
						return
					end
					selectedCraftFodders[u.GUID] = true
				end
				refreshStationContent("Craft")
			end,
		})
	end

	-- Right Recipe Panel
	local worldRow = Instance.new("Frame")
	worldRow.Size = UDim2.new(1, -20, 0, 34)
	worldRow.Position = UDim2.fromOffset(10, 10)
	worldRow.BackgroundTransparency = 1
	worldRow.ZIndex = 55
	worldRow.Parent = rightPanel
	local wLayout = Instance.new("UIListLayout")
	wLayout.FillDirection = Enum.FillDirection.Horizontal
	wLayout.Padding = UDim.new(0, 6)
	wLayout.Parent = worldRow

	for _, wId in ipairs(EGG_WORLDS) do
		UIComponents.CreateGlossyButton({
			Parent = worldRow,
			Text = wId,
			Size = UDim2.new(0.333, -4, 1, 0),
			TextSize = 12,
			Preset = if selectedCraftWorld == wId then "Orange" else "DarkTab",
			OnActivated = function()
				selectedCraftWorld = wId
				refreshStationContent("Craft")
			end,
		})
	end

	local recipe = GameConfig.CraftRecipes[selectedCraftWorld]
	local resDef = if recipe then GameConfig.Units[recipe.ResultUnitId] else nil
	if not recipe or not resDef then
		return
	end

	local rigBox = Instance.new("Frame")
	rigBox.Size = UDim2.fromOffset(150, 150)
	rigBox.AnchorPoint = Vector2.new(0.5, 0)
	rigBox.Position = UDim2.new(0.5, 0, 0, 50)
	rigBox.BackgroundTransparency = 1
	rigBox.ZIndex = 56
	rigBox.Parent = rightPanel
	PortraitAndIconRenderer.AttachFullBodyInspectorRig(rigBox, resDef.Id, false, "S")

	makeLabel(rightPanel, string.upper(resDef.Name), UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 202), 18, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.0)

	local curTrial = if profile then profile.Currencies.TrialShards else 0
	local curRaid = if profile then profile.Currencies.RaidShards else 0
	local curGold = if profile then profile.Currencies.Gold else 0
	local curMat = if profile and profile.Materials then (profile.Materials[recipe.RequiredMaterialId] or 0) else 0

	local reqBox = makeCardFrame(rightPanel, "CraftReq", UDim2.new(1, -20, 0, 112), UDim2.fromOffset(10, 234), UITheme.Colors.ModalInnerDark, UITheme.Colors.RecessedBorder)
	makeLabel(reqBox, string.format("Mythical Fodders: %d / %d", #selectedList, recipe.RequiredMythicalCount), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 6), 12, if #selectedList == 4 then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)
	makeLabel(reqBox, string.format("Trial Shards: %d / %d | Raid Shards: %d / %d", curTrial, recipe.RequiredTrialShards, curRaid, recipe.RequiredRaidShards), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 30), 12, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)
	makeLabel(reqBox, string.format("%s: %d / %d", recipe.RequiredMaterialId, curMat, recipe.RequiredMaterialCount), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 54), 12, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)
	makeLabel(reqBox, string.format("Gold: %s / %s", UIComponents.FormatCompact(curGold), UIComponents.FormatCompact(recipe.GoldCost)), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 78), 12, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)

	UIComponents.CreateGlossyButton({
		Parent = rightPanel,
		Text = "CRAFT MYTHICAL",
		Size = UDim2.new(1, -40, 0, 44),
		Position = UDim2.fromOffset(20, 358),
		TextSize = 17,
		Preset = if #selectedList == 4 then "Gold" else "DisabledGrey",
		OnActivated = function()
			if #selectedList ~= 4 then
				UIComponents.ShowToast("Can chon dung 4 Mythical chua khoa!", "Warning")
				return
			end
			local ok, res = safeInvoke(Remotes.FunctionNames.CraftMythicalUnit, {
				WorldId = selectedCraftWorld,
				FodderGUIDs = selectedList,
			})
			if ok and res then
				UIComponents.ShowToast(res.Message or "Craft!", if res.Success then "Success" else "Error")
				if res.Success then
					selectedCraftFodders = {}
					if res.Unit then
						WorldStationModalsUI.PlaySummonCutscene(res.Unit.UnitId, "Craft", res.Unit.Potential)
					end
				end
			end
		end,
	})
end

-- ============================================================================
-- STATION 5: FORGE (+0 -> +10 ENHANCE)
-- ============================================================================
local function buildForgeStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local leftPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.42, -6, 1, 0), UDim2.fromOffset(0, 0))
	local rightPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.58, -6, 1, 0), UDim2.new(0.42, 6, 0, 0))

	-- Left: Forge New Gear + Equipment List
	makeLabel(leftPanel, "Forge New Equipment", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 8), 15, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.8)

	local slotRow = Instance.new("Frame")
	slotRow.Size = UDim2.new(1, -16, 0, 32)
	slotRow.Position = UDim2.fromOffset(8, 34)
	slotRow.BackgroundTransparency = 1
	slotRow.ZIndex = 55
	slotRow.Parent = leftPanel
	local sLayout = Instance.new("UIListLayout")
	sLayout.FillDirection = Enum.FillDirection.Horizontal
	sLayout.Padding = UDim.new(0, 4)
	sLayout.Parent = slotRow

	local function addSlotBtn(label: string, slotVal: Types.EquipmentSlot?)
		UIComponents.CreateGlossyButton({
			Parent = slotRow,
			Text = label,
			Size = UDim2.new(0.2, -3, 1, 0),
			TextSize = 11,
			Preset = if selectedForgeSlot == slotVal then "Orange" else "DarkTab",
			OnActivated = function()
				selectedForgeSlot = slotVal
				refreshStationContent("Forge")
			end,
		})
	end
	addSlotBtn("Rand", nil)
	for _, sl in ipairs(FORGE_SLOTS) do
		addSlotBtn(string.sub(sl, 1, 4), sl)
	end

	makeLabel(leftPanel, "Cost: 15K Gold | 6 Copper, 4 Iron, 1 SaiyanCore", UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 70), 11, UITheme.Colors.TextMuted, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)

	UIComponents.CreateGlossyButton({
		Parent = leftPanel,
		Text = "FORGE GEAR",
		Size = UDim2.new(1, -16, 0, 38),
		Position = UDim2.fromOffset(8, 92),
		TextSize = 15,
		Preset = "Orange",
		OnActivated = function()
			-- Pass string slot or nil directly!
			local ok, res = safeInvoke(Remotes.FunctionNames.ForgeEquipment, selectedForgeSlot)
			if ok and res then
				UIComponents.ShowToast(res.Message or "Forge!", if res.Success then "Success" else "Error")
				if res.Success and res.Equipment then
					selectedEnhanceEquipGUID = res.Equipment.GUID
				end
			end
		end,
	})

	makeLabel(leftPanel, "Select Gear to Enhance:", UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 138), 14, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.7)

	local eqScroll = Instance.new("ScrollingFrame")
	eqScroll.Size = UDim2.new(1, -16, 1, -168)
	eqScroll.Position = UDim2.fromOffset(8, 162)
	eqScroll.BackgroundTransparency = 1
	eqScroll.BorderSizePixel = 0
	eqScroll.ScrollBarThickness = 5
	eqScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	eqScroll.CanvasSize = UDim2.new()
	eqScroll.ZIndex = 55
	eqScroll.Parent = leftPanel
	local eqLayout = Instance.new("UIListLayout")
	eqLayout.Padding = UDim.new(0, 6)
	eqLayout.Parent = eqScroll

	local equips: { Types.EquipmentInstance } = {}
	if profile then
		for _, eq in pairs(profile.Equipments) do
			table.insert(equips, eq)
		end
	end
	table.sort(equips, function(a, b)
		if a.EnhanceLevel ~= b.EnhanceLevel then
			return a.EnhanceLevel > b.EnhanceLevel
		end
		return (RARITY_ORDER[a.Rarity] or 0) > (RARITY_ORDER[b.Rarity] or 0)
	end)

	if not selectedEnhanceEquipGUID or not (profile and profile.Equipments[selectedEnhanceEquipGUID]) then
		selectedEnhanceEquipGUID = if #equips > 0 then equips[1].GUID else nil
	end

	for _, eq in ipairs(equips) do
		local rVis = UITheme.GetRarityVisual(eq.Rarity)
		local isSel = (selectedEnhanceEquipGUID == eq.GUID)
		local row = makeCardFrame(eqScroll, eq.GUID, UDim2.new(1, -6, 0, 46), UDim2.new(), UITheme.Colors.CardSurface, if isSel then UITheme.Colors.ActiveCyanUnderline else rVis.Stroke)

		local ic = Instance.new("Frame")
		ic.Size = UDim2.fromOffset(36, 36)
		ic.Position = UDim2.fromOffset(5, 5)
		ic.BackgroundTransparency = 1
		ic.ZIndex = 56
		ic.Parent = row
		PortraitAndIconRenderer.Attach3DIcon(ic, getGearIconType(eq.Slot))

		makeLabel(row, string.format("%s +%d", eq.Slot, eq.EnhanceLevel), UDim2.new(1, -110, 0, 18), UDim2.fromOffset(46, 4), 13, rVis.TextColor, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.6)
		makeLabel(row, string.format("%s | Stat: %d", eq.Rarity, math.floor(StatCalculator.GetEnhancedGearStat(eq.BonusStatValue, eq.EnhanceLevel))), UDim2.new(1, -110, 0, 16), UDim2.fromOffset(46, 24), 11, UITheme.Colors.TextMuted, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)

		UIComponents.CreateGlossyButton({
			Parent = row,
			Text = if isSel then "Active" else "Pick",
			Size = UDim2.fromOffset(58, 30),
			Position = UDim2.new(1, -64, 0.5, -15),
			TextSize = 12,
			Preset = if isSel then "Cyan" else "DarkTab",
			OnActivated = function()
				selectedEnhanceEquipGUID = eq.GUID
				refreshStationContent("Forge")
			end,
		})
	end

	-- Right: Enhance +0 -> +10 Anvil
	local selEq = if profile and selectedEnhanceEquipGUID then profile.Equipments[selectedEnhanceEquipGUID] else nil
	if not selEq then
		makeLabel(rightPanel, "Chon trang bi ben trai hoac ren trang bi moi de cuong hoa +0 -> +10", UDim2.new(1, -24, 0, 40), UDim2.fromOffset(12, 160), 14, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.5)
		return
	end

	local rVis = UITheme.GetRarityVisual(selEq.Rarity)
	makeLabel(rightPanel, string.format("%s (%s) +%d", string.upper(selEq.Slot), selEq.Rarity, selEq.EnhanceLevel), UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 10), 18, rVis.TextColor, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.0)

	local iconPreview = Instance.new("Frame")
	iconPreview.Size = UDim2.fromOffset(82, 82)
	iconPreview.Position = UDim2.fromOffset(20, 44)
	iconPreview.BackgroundTransparency = 1
	iconPreview.ZIndex = 56
	iconPreview.Parent = rightPanel
	PortraitAndIconRenderer.Attach3DIcon(iconPreview, getGearIconType(selEq.Slot))

	local curStat = math.floor(StatCalculator.GetEnhancedGearStat(selEq.BonusStatValue, selEq.EnhanceLevel))
	local nextLvl = math.min(GameConfig.ServerLimits.MaxEnhanceLevel, selEq.EnhanceLevel + 1)
	local nextStat = math.floor(StatCalculator.GetEnhancedGearStat(selEq.BonusStatValue, nextLvl))
	makeLabel(rightPanel, string.format("Stat: %d  >>>  %d (+%d)", curStat, nextStat, nextLvl), UDim2.new(1, -120, 0, 24), UDim2.fromOffset(112, 56), 15, Color3.fromRGB(74, 222, 128), Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.8)

	local enhCost = GameConfig.Forge.EnhanceCosts[selEq.EnhanceLevel]
	local costStr = if enhCost then string.format("Cost: %s Gold + %d %s", UIComponents.FormatCompact(enhCost.Gold), enhCost.OreCount, enhCost.OreId) else "MAX LEVEL (+10)"
	makeLabel(rightPanel, costStr, UDim2.new(1, -120, 0, 20), UDim2.fromOffset(112, 86), 13, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.5)

	-- Hammer Selector + Protection Hammer Toggle
	local ironCount = if profile and profile.Materials then (profile.Materials.IronHammer or 0) else 0
	local masterCount = if profile and profile.Materials then (profile.Materials.MasterHammer or 0) else 0
	local protCount = if profile and profile.Materials then (profile.Materials.ProtectionHammer or 0) else 0

	makeLabel(rightPanel, "Forge Hammer:", UDim2.fromOffset(110, 20), UDim2.fromOffset(12, 134), 13, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.6)
	UIComponents.CreateGlossyButton({
		Parent = rightPanel,
		Text = "None",
		Size = UDim2.fromOffset(72, 30),
		Position = UDim2.fromOffset(12, 158),
		TextSize = 12,
		Preset = if selectedHammerId == nil then "Cyan" else "DarkTab",
		OnActivated = function()
			selectedHammerId = nil
			refreshStationContent("Forge")
		end,
	})
	UIComponents.CreateGlossyButton({
		Parent = rightPanel,
		Text = string.format("Iron +10%% (%d)", ironCount),
		Size = UDim2.fromOffset(124, 30),
		Position = UDim2.fromOffset(90, 158),
		TextSize = 12,
		Preset = if selectedHammerId == "IronHammer" then "Blue" else "DarkTab",
		OnActivated = function()
			selectedHammerId = "IronHammer"
			refreshStationContent("Forge")
		end,
	})
	UIComponents.CreateGlossyButton({
		Parent = rightPanel,
		Text = string.format("Master +22%% (%d)", masterCount),
		Size = UDim2.fromOffset(138, 30),
		Position = UDim2.fromOffset(220, 158),
		TextSize = 12,
		Preset = if selectedHammerId == "MasterHammer" then "Purple" else "DarkTab",
		OnActivated = function()
			selectedHammerId = "MasterHammer"
			refreshStationContent("Forge")
		end,
	})

	UIComponents.CreateGlossyButton({
		Parent = rightPanel,
		Text = string.format("Protection Hammer 1-Use (%d): %s", protCount, if useProtectionHammer then "ON" else "OFF"),
		Size = UDim2.new(1, -24, 0, 32),
		Position = UDim2.fromOffset(12, 196),
		TextSize = 13,
		Preset = if useProtectionHammer then "Gold" else "DarkTab",
		OnActivated = function()
			useProtectionHammer = not useProtectionHammer
			refreshStationContent("Forge")
		end,
	})

	-- 5 Odds Display from StatCalculator.GetEnhanceOddsWithCap
	local hammerBonus = 0
	if selectedHammerId == "IronHammer" then
		hammerBonus = GameConfig.Forge.Hammers.IronHammer.SuccessBonus
	elseif selectedHammerId == "MasterHammer" then
		hammerBonus = GameConfig.Forge.Hammers.MasterHammer.SuccessBonus
	end

	local odds = StatCalculator.GetEnhanceOddsWithCap(selEq.EnhanceLevel, hammerBonus)
	local oddsBox = makeCardFrame(rightPanel, "OddsBox", UDim2.new(1, -24, 0, 108), UDim2.fromOffset(12, 236), UITheme.Colors.ModalInnerDark, UITheme.Colors.RecessedBorder)
	makeLabel(oddsBox, string.format("Enhance Odds (Cap: %d%%):", odds.SuccessCap), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 6), 13, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.6)
	makeLabel(oddsBox, string.format("+2 Tier: %.1f%%   |   +1 Tier: %.1f%%", odds.PlusTwo, odds.PlusOne), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 30), 13, Color3.fromRGB(74, 222, 128), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.5)
	makeLabel(oddsBox, string.format("Maintain: %.1f%%   |   -1 Tier: %.1f%%", odds.Maintain, odds.MinusOne), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 54), 13, Color3.fromRGB(250, 204, 21), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.5)
	makeLabel(oddsBox, string.format("Destroyed: %.1f%% %s", odds.Destroyed, if useProtectionHammer then "(PROTECTED!)" else ""), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 78), 13, if useProtectionHammer then Color3.fromRGB(56, 189, 248) else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.5)

	local isMax = selEq.EnhanceLevel >= GameConfig.ServerLimits.MaxEnhanceLevel
	UIComponents.CreateGlossyButton({
		Parent = rightPanel,
		Text = if isMax then "MAX (+10)" else string.format("ENHANCE (+%d -> +%d)", selEq.EnhanceLevel, nextLvl),
		Size = UDim2.new(1, -40, 0, 44),
		Position = UDim2.fromOffset(20, 356),
		TextSize = 17,
		Preset = if isMax then "DisabledGrey" else "Cyan",
		OnActivated = function()
			if isMax then
				return
			end
			local ok, res = safeInvoke(Remotes.FunctionNames.EnhanceEquipment, {
				EquipGUID = selEq.GUID,
				HammerId = selectedHammerId,
				UseProtectionHammer = useProtectionHammer,
			})
			if ok and res then
				UIComponents.ShowToast(res.Message or "Enhance!", if res.Success then "Success" else "Error")
				if useProtectionHammer then
					useProtectionHammer = false
				end
			end
		end,
	})
end

-- ============================================================================
-- STATION 6: MINE (PICKAXE & 4 MINE ZONES)
-- ============================================================================
local function buildMineStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local leftPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.42, -6, 1, 0), UDim2.fromOffset(0, 0))
	local rightPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.58, -6, 1, 0), UDim2.new(0.42, 6, 0, 0))

	local pickLv = if profile then profile.PickaxeLevel else 1
	local curPick = GameConfig.Mining.Pickaxes[pickLv]
	local nextPick = GameConfig.Mining.Pickaxes[pickLv + 1]

	makeLabel(leftPanel, "PICKAXE UPGRADE", UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 10), 17, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.0)

	local pickIcon = Instance.new("Frame")
	pickIcon.Size = UDim2.fromOffset(110, 110)
	pickIcon.AnchorPoint = Vector2.new(0.5, 0)
	pickIcon.Position = UDim2.new(0.5, 0, 0, 44)
	pickIcon.BackgroundTransparency = 1
	pickIcon.ZIndex = 56
	pickIcon.Parent = leftPanel
	PortraitAndIconRenderer.Attach3DIcon(pickIcon, "GoldPickaxe")

	if curPick then
		makeLabel(leftPanel, string.format("Lv.%d: %s", curPick.Level, curPick.Name), UDim2.new(1, -20, 0, 24), UDim2.fromOffset(10, 162), 16, UITheme.Colors.TextWhite, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.8)
		makeLabel(leftPanel, string.format("Yield: %.1fx | Rare Bonus: +%.0f%%", curPick.YieldMultiplier, curPick.RareBonus * 100), UDim2.new(1, -20, 0, 20), UDim2.fromOffset(10, 190), 13, Color3.fromRGB(74, 222, 128), Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.5)
	end

	if nextPick then
		makeLabel(leftPanel, string.format("Next: %s (%.1fx)", nextPick.Name, nextPick.YieldMultiplier), UDim2.new(1, -20, 0, 20), UDim2.fromOffset(10, 224), 13, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4)
		makeLabel(leftPanel, string.format("Upgrade Cost: %s Gold", UIComponents.FormatCommas(nextPick.UpgradeGold)), UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 248), 14, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.7)
	else
		makeLabel(leftPanel, "MAX PICKAXE LEVEL!", UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 236), 15, Color3.fromRGB(56, 189, 248), Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.8)
	end

	UIComponents.CreateGlossyButton({
		Parent = leftPanel,
		Text = if nextPick then "UPGRADE PICKAXE" else "MAXED",
		Size = UDim2.new(1, -32, 0, 44),
		Position = UDim2.fromOffset(16, 294),
		TextSize = 16,
		Preset = if nextPick then "Green" else "DisabledGrey",
		OnActivated = function()
			if not nextPick then
				return
			end
			local ok, res = safeInvoke(Remotes.FunctionNames.UpgradePickaxe)
			if ok and res then
				UIComponents.ShowToast(res.Message or "Upgrade Pickaxe!", if res.Success then "Success" else "Error")
			end
		end,
	})

	UIComponents.CreateGlossyButton({
		Parent = leftPanel,
		Text = "TELEPORT TO MINING ZONE",
		Size = UDim2.new(1, -32, 0, 40),
		Position = UDim2.fromOffset(16, 350),
		TextSize = 14,
		Preset = "Cyan",
		OnActivated = function()
			local ok, res = safeInvoke(Remotes.FunctionNames.TeleportWorld, "MiningZone")
			if ok and res then
				UIComponents.ShowToast(res.Message or "Teleported!", if res.Success then "Success" else "Error")
				if res.Success and modalShell then
					modalShell.Close()
				end
			end
		end,
	})

	-- Right: 4 Mine Zones
	makeLabel(rightPanel, "MINE ZONES (1 - 4)", UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 10), 16, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.8)

	for zIdx = 1, 4 do
		local zCfg = GameConfig.Mining.Zones[zIdx]
		if zCfg then
			local isUnlocked = profile and profile.UnlockedMineZones and profile.UnlockedMineZones[zIdx] == true
			local card = makeCardFrame(rightPanel, "Zone" .. tostring(zIdx), UDim2.new(1, -20, 0, 82), UDim2.fromOffset(10, 40 + (zIdx - 1) * 90), UITheme.Colors.CardSurface, if isUnlocked then Color3.fromRGB(74, 222, 128) else UITheme.Colors.RecessedBorder)

			makeLabel(card, string.format("Zone %d: %s", zIdx, zCfg.Name), UDim2.new(1, -140, 0, 22), UDim2.fromOffset(10, 8), 15, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.8)
			makeLabel(card, string.format("Req Pickaxe Lv.%d | Cost: %s Gold", zCfg.RequiredPickaxeLevel, UIComponents.FormatCompact(zCfg.UnlockGold)), UDim2.new(1, -140, 0, 20), UDim2.fromOffset(10, 34), 12, UITheme.Colors.TextMuted, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)

			UIComponents.CreateGlossyButton({
				Parent = card,
				Text = if isUnlocked then "UNLOCKED" else "UNLOCK",
				Size = UDim2.fromOffset(116, 40),
				Position = UDim2.new(1, -126, 0.5, -20),
				TextSize = 14,
				Preset = if isUnlocked then "DisabledGrey" else "Gold",
				OnActivated = function()
					if isUnlocked then
						return
					end
					-- Pass integer zoneIndex directly!
					local ok, res = safeInvoke(Remotes.FunctionNames.UnlockMineZone, zIdx)
					if ok and res then
						UIComponents.ShowToast(res.Message or "Unlock Zone!", if res.Success then "Success" else "Error")
					end
				end,
			})
		end
	end
end

-- ============================================================================
-- STATION 7: TRIAL (25M) + SHOP TRIAL
-- ============================================================================
local function buildTrialStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local leftPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.40, -6, 1, 0), UDim2.fromOffset(0, 0))
	local rightPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.60, -6, 1, 0), UDim2.new(0.40, 6, 0, 0))

	local highestWave = if profile and profile.Achievements then profile.Achievements.HighestTrialWave else 0
	local trialShards = if profile then profile.Currencies.TrialShards else 0

	makeLabel(leftPanel, "INFINITE TRIAL (25M)", UDim2.new(1, -16, 0, 28), UDim2.fromOffset(8, 12), 18, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.0)

	local iconF = Instance.new("Frame")
	iconF.Size = UDim2.fromOffset(104, 104)
	iconF.AnchorPoint = Vector2.new(0.5, 0)
	iconF.Position = UDim2.new(0.5, 0, 0, 48)
	iconF.BackgroundTransparency = 1
	iconF.ZIndex = 56
	iconF.Parent = leftPanel
	PortraitAndIconRenderer.Attach3DIcon(iconF, "CrossedSwords")

	makeLabel(leftPanel, string.format("Highest Wave: %d", highestWave), UDim2.new(1, -20, 0, 24), UDim2.fromOffset(10, 166), 16, Color3.fromRGB(56, 189, 248), Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.8)
	makeLabel(leftPanel, string.format("Trial Shards: %s", UIComponents.FormatCommas(trialShards)), UDim2.new(1, -20, 0, 24), UDim2.fromOffset(10, 196), 16, Color3.fromRGB(251, 146, 60), Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.8)
	makeLabel(leftPanel, "Leo thap vo tan trong 25 phut de nhan Trial Shards!", UDim2.new(1, -24, 0, 36), UDim2.fromOffset(12, 230), 12, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4)

	UIComponents.CreateGlossyButton({
		Parent = leftPanel,
		Text = "ENTER TRIAL (25m)",
		Size = UDim2.new(1, -32, 0, 48),
		Position = UDim2.fromOffset(16, 286),
		TextSize = 17,
		Preset = "Green",
		OnActivated = function()
			local ok, res = safeInvoke(Remotes.FunctionNames.DungeonAction, { Action = "StartTrial" })
			if ok and res then
				UIComponents.ShowToast(res.Message or "Start Trial!", if res.Success then "Success" else "Error")
				if res.Success and modalShell then
					modalShell.Close()
				end
			end
		end,
	})

	UIComponents.CreateGlossyButton({
		Parent = leftPanel,
		Text = "LEAVE DUNGEON",
		Size = UDim2.new(1, -32, 0, 40),
		Position = UDim2.fromOffset(16, 346),
		TextSize = 15,
		Preset = "Red",
		OnActivated = function()
			local ok, res = safeInvoke(Remotes.FunctionNames.DungeonAction, { Action = "LeaveDungeon" })
			if ok and res then
				UIComponents.ShowToast(res.Message or "Left Dungeon", if res.Success then "Info" else "Error")
			end
		end,
	})

	-- Right: Shop Trial
	makeLabel(rightPanel, "TRIAL SHARD SHOP", UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 10), 17, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.8)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -16, 1, -46)
	scroll.Position = UDim2.fromOffset(8, 40)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ZIndex = 55
	scroll.Parent = rightPanel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.Parent = scroll

	for _, item in pairs(GameConfig.Dungeon.TrialShop) do
		local card = makeCardFrame(scroll, item.Id, UDim2.new(1, -6, 0, 62), UDim2.new(), UITheme.Colors.CardSurface, UITheme.Colors.RecessedBorder)
		makeLabel(card, item.Name, UDim2.new(1, -140, 0, 22), UDim2.fromOffset(12, 8), 15, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.7)
		makeLabel(card, string.format("Cost: %d Trial Shards", item.CostTrialShards), UDim2.new(1, -140, 0, 18), UDim2.fromOffset(12, 34), 12, Color3.fromRGB(251, 146, 60), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.5)

		local canAfford = trialShards >= item.CostTrialShards
		UIComponents.CreateGlossyButton({
			Parent = card,
			Text = "BUY",
			Size = UDim2.fromOffset(104, 38),
			Position = UDim2.new(1, -114, 0.5, -19),
			TextSize = 15,
			Preset = if canAfford then "Gold" else "DisabledGrey",
			OnActivated = function()
				local ok, res = safeInvoke(Remotes.FunctionNames.DungeonAction, {
					Action = "BuyTrialShop",
					ShopItemId = item.Id,
					Amount = 1,
				})
				if ok and res then
					UIComponents.ShowToast(res.Message or "Mua thanh cong!", if res.Success then "Success" else "Error")
				end
			end,
		})
	end
end

-- ============================================================================
-- STATION 8: RAID (10M)
-- ============================================================================
local function buildRaidStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local leftPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.40, -6, 1, 0), UDim2.fromOffset(0, 0))
	local rightPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.60, -6, 1, 0), UDim2.new(0.40, 6, 0, 0))

	local tickets = if profile then profile.Currencies.RaidTickets else 0
	local raidShards = if profile then profile.Currencies.RaidShards else 0

	makeLabel(leftPanel, "RAID BOSS (10M)", UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 10), 18, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.0)

	local iconF = Instance.new("Frame")
	iconF.Size = UDim2.fromOffset(88, 88)
	iconF.AnchorPoint = Vector2.new(0.5, 0)
	iconF.Position = UDim2.new(0.5, 0, 0, 42)
	iconF.BackgroundTransparency = 1
	iconF.ZIndex = 56
	iconF.Parent = leftPanel
	PortraitAndIconRenderer.Attach3DIcon(iconF, "RaidCrest")

	makeLabel(leftPanel, string.format("Raid Tickets: %d | Shards: %d", tickets, raidShards), UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 136), 13, Color3.fromRGB(251, 146, 60), Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.6)

	for i, wId in ipairs(EGG_WORLDS) do
		local bossCfg = GameConfig.Dungeon.Raid.WorldBosses[wId]
		UIComponents.CreateGlossyButton({
			Parent = leftPanel,
			Text = if bossCfg then bossCfg.Name else wId,
			Size = UDim2.new(1, -24, 0, 34),
			Position = UDim2.fromOffset(12, 168 + (i - 1) * 40),
			TextSize = 13,
			Preset = if selectedRaidWorld == wId then "Orange" else "DarkTab",
			OnActivated = function()
				selectedRaidWorld = wId
				refreshStationContent("Raid")
			end,
		})
	end

	UIComponents.CreateGlossyButton({
		Parent = leftPanel,
		Text = "CREATE RAID ROOM",
		Size = UDim2.new(1, -24, 0, 42),
		Position = UDim2.fromOffset(12, 300),
		TextSize = 15,
		Preset = "Green",
		OnActivated = function()
			local ok, res = safeInvoke(Remotes.FunctionNames.DungeonAction, {
				Action = "CreateRaidRoom",
				WorldId = selectedRaidWorld,
			})
			if ok and res then
				UIComponents.ShowToast(res.Message or "Created Room!", if res.Success then "Success" else "Error")
				local okR, resR = safeInvoke(Remotes.FunctionNames.DungeonAction, { Action = "GetRaidRooms" })
				if okR and resR and resR.Success and resR.Data and resR.Data.Rooms then
					cachedRaidRooms = resR.Data.Rooms
				end
				refreshStationContent("Raid")
			end
		end,
	})

	UIComponents.CreateGlossyButton({
		Parent = leftPanel,
		Text = "START MY RAID",
		Size = UDim2.new(1, -24, 0, 38),
		Position = UDim2.fromOffset(12, 350),
		TextSize = 14,
		Preset = "Purple",
		OnActivated = function()
			local ok, res = safeInvoke(Remotes.FunctionNames.DungeonAction, { Action = "StartRaidRoom" })
			if ok and res then
				UIComponents.ShowToast(res.Message or "Start Raid!", if res.Success then "Success" else "Error")
				if res.Success and modalShell then
					modalShell.Close()
				end
			end
		end,
	})

	-- Right: Active Raid Rooms (res.Data.Rooms)
	makeLabel(rightPanel, "ACTIVE RAID ROOMS", UDim2.new(1, -130, 0, 26), UDim2.fromOffset(10, 10), 17, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.8)
	UIComponents.CreateGlossyButton({
		Parent = rightPanel,
		Text = "Refresh",
		Size = UDim2.fromOffset(100, 28),
		Position = UDim2.new(1, -110, 0, 8),
		TextSize = 13,
		Preset = "Cyan",
		OnActivated = function()
			local ok, res = safeInvoke(Remotes.FunctionNames.DungeonAction, { Action = "GetRaidRooms" })
			if ok and res and res.Success and res.Data and res.Data.Rooms then
				cachedRaidRooms = res.Data.Rooms
				refreshStationContent("Raid")
			end
		end,
	})

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -16, 1, -46)
	scroll.Position = UDim2.fromOffset(8, 42)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ZIndex = 55
	scroll.Parent = rightPanel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.Parent = scroll

	if #cachedRaidRooms == 0 then
		makeLabel(scroll, "Chua co phong Raid nao. Bam CREATE RAID ROOM hoac Refresh!", UDim2.new(1, -10, 0, 34), UDim2.fromOffset(5, 20), 13, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4)
		return
	end

	for _, room in ipairs(cachedRaidRooms) do
		local card = makeCardFrame(scroll, tostring(room.RoomId), UDim2.new(1, -6, 0, 62), UDim2.new(), UITheme.Colors.CardSurface, UITheme.Colors.RecessedBorder)
		makeLabel(card, string.format("%s (%s)", tostring(room.BossName or room.WorldId), tostring(room.WorldId)), UDim2.new(1, -160, 0, 22), UDim2.fromOffset(10, 8), 14, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.7)
		makeLabel(card, string.format("Host: %s | %d/%d", tostring(room.HostName or "?"), tonumber(room.MemberCount) or 1, tonumber(room.MaxMembers) or 4), UDim2.new(1, -160, 0, 18), UDim2.fromOffset(10, 34), 12, UITheme.Colors.TextMuted, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)

		UIComponents.CreateGlossyButton({
			Parent = card,
			Text = "JOIN",
			Size = UDim2.fromOffset(66, 34),
			Position = UDim2.new(1, -142, 0.5, -17),
			TextSize = 13,
			Preset = "Green",
			OnActivated = function()
				local ok, res = safeInvoke(Remotes.FunctionNames.DungeonAction, {
					Action = "JoinRaidRoom",
					RoomId = room.RoomId,
				})
				if ok and res then
					UIComponents.ShowToast(res.Message or "Joined!", if res.Success then "Success" else "Error")
				end
			end,
		})

		UIComponents.CreateGlossyButton({
			Parent = card,
			Text = "START",
			Size = UDim2.fromOffset(66, 34),
			Position = UDim2.new(1, -72, 0.5, -17),
			TextSize = 13,
			Preset = "Gold",
			OnActivated = function()
				local ok, res = safeInvoke(Remotes.FunctionNames.DungeonAction, {
					Action = "StartRaidRoom",
					RoomId = room.RoomId,
				})
				if ok and res then
					UIComponents.ShowToast(res.Message or "Started!", if res.Success then "Success" else "Error")
					if res.Success and modalShell then
						modalShell.Close()
					end
				end
			end,
		})
	end
end

-- ============================================================================
-- STATION 9: LEADERBOARDS (3 GLOBAL BOARDS)
-- ============================================================================
local function buildLeaderboardsStation(container: Frame)
	clearChildren(container)

	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, 0, 0, 34)
	topBar.BackgroundTransparency = 1
	topBar.ZIndex = 55
	topBar.Parent = container
	makeLabel(topBar, "TOP 10 GLOBAL LEADERBOARDS", UDim2.new(1, -120, 1, 0), UDim2.fromOffset(4, 0), 17, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.8)
	UIComponents.CreateGlossyButton({
		Parent = topBar,
		Text = "Refresh",
		Size = UDim2.fromOffset(104, 30),
		Position = UDim2.new(1, -106, 0, 2),
		TextSize = 13,
		Preset = "Cyan",
		OnActivated = function()
			local ok, res = safeInvoke(Remotes.FunctionNames.GetLeaderboards)
			if ok and res then
				cachedLeaderboards = res
				refreshStationContent("Leaderboards")
			end
		end,
	})

	local boardsCfg = {
		{ Key = "TopPower", Title = "TOP POWER", Color = Color3.fromRGB(250, 204, 21), Format = function(v: number) return UIComponents.FormatCompact(v) end },
		{ Key = "TopPlaytime", Title = "TOP PLAYTIME", Color = Color3.fromRGB(56, 189, 248), Format = function(v: number) return formatPlaytime(v) end },
		{ Key = "TopTrial", Title = "TOP TRIAL WAVE", Color = Color3.fromRGB(248, 113, 113), Format = function(v: number) return "Wave " .. tostring(v) end },
	}

	for i, b in ipairs(boardsCfg) do
		local col = UIComponents.CreateRecessedPanel(container, UDim2.new(0.333, -6, 1, -40), UDim2.new((i - 1) * 0.333, (i - 1) * 3, 0, 40))
		makeLabel(col, b.Title, UDim2.new(1, -12, 0, 26), UDim2.fromOffset(6, 6), 15, b.Color, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.8)

		local entries = if cachedLeaderboards then cachedLeaderboards[b.Key] else nil
		if not entries or #entries == 0 then
			makeLabel(col, "No data yet", UDim2.new(1, -12, 0, 24), UDim2.fromOffset(6, 60), 13, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4)
		else
			for rIdx = 1, math.min(10, #entries) do
				local entry = entries[rIdx]
				local row = makeCardFrame(col, "R" .. tostring(rIdx), UDim2.new(1, -12, 0, 28), UDim2.fromOffset(6, 36 + (rIdx - 1) * 32), UITheme.Colors.CardSurface, if rIdx == 1 then UITheme.Colors.TextGold else UITheme.Colors.RecessedBorder)
				makeLabel(row, string.format("#%d %s", entry.Rank or rIdx, tostring(entry.Name)), UDim2.new(0.62, 0, 1, 0), UDim2.fromOffset(6, 0), 12, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.5)
				makeLabel(row, b.Format(entry.Value or 0), UDim2.new(0.38, -8, 1, 0), UDim2.new(0.62, 0, 0, 0), 12, b.Color, Enum.TextXAlignment.Right, UITheme.Fonts.Primary, 1.5)
			end
		end
	end
end

-- ============================================================================
-- STATION ROUTING & SHELL
-- ============================================================================
refreshStationContent = function(station: StationType)
	local shell = modalShell
	if not shell then
		return
	end

	currentStation = station
	for _, tabInfo in ipairs(STATION_TABS) do
		if tabInfo.Id == station then
			shell.SetTitle(tabInfo.Title)
		end
		local cont = stationContainers[tabInfo.Id]
		if cont then
			cont.Visible = (tabInfo.Id == station)
		end
	end

	local profile = UIComponents.GetProfile()
	local targetCont = stationContainers[station]
	if not targetCont then
		return
	end

	if station == "Egg" then
		buildEggStation(targetCont, profile)
	elseif station == "Evolution" then
		buildEvolutionStation(targetCont, profile)
	elseif station == "PotentialTransfer" then
		buildPotentialTransferStation(targetCont, profile)
	elseif station == "Craft" then
		buildCraftStation(targetCont, profile)
	elseif station == "Forge" then
		buildForgeStation(targetCont, profile)
	elseif station == "Mine" then
		buildMineStation(targetCont, profile)
	elseif station == "Trial" then
		buildTrialStation(targetCont, profile)
	elseif station == "Raid" then
		buildRaidStation(targetCont, profile)
	elseif station == "Leaderboards" then
		buildLeaderboardsStation(targetCont)
	end
end

local function applyOpenContext(context: any?)
	local targetStation: StationType = "Egg"
	if type(context) == "table" then
		if type(context.Station) == "string" and stationContainers[context.Station] then
			targetStation = context.Station :: StationType
		end
		if type(context.WorldId) == "string" and (context.WorldId == "DragonBall" or context.WorldId == "OnePiece" or context.WorldId == "JujutsuKaisen") then
			selectedEggWorld = context.WorldId :: Types.WorldId
			selectedCraftWorld = context.WorldId :: Types.WorldId
			selectedRaidWorld = context.WorldId :: Types.WorldId
		end
		if type(context.UnitGUID) == "string" then
			selectedEvoUnitGUID = context.UnitGUID
		end
		if type(context.EquipGUID) == "string" then
			selectedEnhanceEquipGUID = context.EquipGUID
		end
	end

	if targetStation == "Raid" then
		task.spawn(function()
			local ok, res = safeInvoke(Remotes.FunctionNames.DungeonAction, { Action = "GetRaidRooms" })
			if ok and res and res.Success and res.Data and res.Data.Rooms then
				cachedRaidRooms = res.Data.Rooms
				if modalShell and modalShell.IsOpen() and currentStation == "Raid" then
					refreshStationContent("Raid")
				end
			end
		end)
	elseif targetStation == "Leaderboards" then
		task.spawn(function()
			local ok, res = safeInvoke(Remotes.FunctionNames.GetLeaderboards)
			if ok and res then
				cachedLeaderboards = res
				if modalShell and modalShell.IsOpen() and currentStation == "Leaderboards" then
					refreshStationContent("Leaderboards")
				end
			end
		end)
	end

	refreshStationContent(targetStation)
end

function WorldStationModalsUI.OpenStation(stationType: string, context: any?)
	local ctx = if type(context) == "table" then table.clone(context) else {}
	ctx.Station = stationType
	UIComponents.OpenModal("WorldStation", ctx)
end

function WorldStationModalsUI.Init(_controllers: any)
	if isInitialized then
		return
	end
	isInitialized = true

	local shell = UIComponents.CreateModalShell({
		ModalId = "WorldStation",
		Title = "SUMMON EGG",
		GlowTheme = "Station",
		HeaderStyle = "CyanStation",
		Size = UDim2.fromOffset(880, 530),
		OnOpened = function(context: any?)
			applyOpenContext(context)
		end,
	})
	modalShell = shell

	local bodyHost = Instance.new("Frame")
	bodyHost.Name = "StationBodyHost"
	bodyHost.Size = UDim2.fromScale(1, 1)
	bodyHost.Position = UDim2.fromOffset(0, 0)
	bodyHost.BackgroundTransparency = 1
	bodyHost.ZIndex = 53
	bodyHost.Parent = shell.ContentArea

	for _, tabInfo in ipairs(STATION_TABS) do
		local cont = Instance.new("Frame")
		cont.Name = "Container_" .. tabInfo.Id
		cont.Size = UDim2.fromScale(1, 1)
		cont.BackgroundTransparency = 1
		cont.Visible = false
		cont.ZIndex = 53
		cont.Parent = bodyHost
		stationContainers[tabInfo.Id] = cont
	end
end

function WorldStationModalsUI.Start()
	if isStarted then
		return
	end
	isStarted = true

	UIComponents.EnsureProfileSyncStarted()
	UIComponents.OnProfileChanged(function(profile)
		if profile.AutoGacha and profile.AutoGacha.AutoOpenEnabled then
			startAutoHatchLoop()
		end
		if isProximityEggOpen then
			refreshProximityEggPopup()
		end
		if modalShell and modalShell.IsOpen() then
			refreshStationContent(currentStation)
		end
	end)
end

return WorldStationModalsUI
