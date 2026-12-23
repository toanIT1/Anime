--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local GridPathfinder = require(ReplicatedStorage.Shared.GridPathfinder)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local UIComponents = require(script.Parent.Parent.UI.UIComponents)

export type TowerClientState = {
	InTower: boolean,
	Floor: number,
	MaxFloor: number,
	RoomType: string,
	IsMiniBoss: boolean?,
	Phase: string,
	ArenaId: string?,
	ArenaOrigin: Vector3?,
	ChapterIndex: number?,
	ChapterName: string?,
	ChapterSubtitle: string?,
	ChapterThemeId: string?,
	ChapterColor: Color3?,
	StoryBeat: { Floor: number, Speaker: string, Title: string, Line: string, AccentColor: Color3 }?,
	ChapterMechanic: { Id: string, Name: string, ActionLabel: string, Description: string, CooldownSec: number, ReadyIn: number, AccentColor: Color3 }?,
	BattleDropStock: { [string]: number }?,
	Obstacles: { Types.TowerObstacle }?,
	Placements: { [string]: Types.TowerTileCoord }?,
	MaxPlaceable: number?,
	RunBuffs: Types.TowerRunBuffs?,
	ActiveEventId: string?,
	ActiveEventOptions: { { OptionId: string, Label: string, Subtext: string?, TowerCoinCost: number?, GemCost: number? } }?,
	ActiveEventMeta: { Name: string?, Category: string?, Description: string? }?,
	EnemyMeta: { [string]: { EnemyId: string, Name: string, Series: string } }?,
	BattleModifierKind: string?,
	BattleTimeRemaining: number?,
	TotalCoinEarned: number?,
	TotalGemsEarned: number?,
	LastChestSummary: { [string]: any }?,
	BattleSummary: Types.BattleSummary?,
	TeamSynergies: { { Id: string, Name: string, Description: string } }?,
	EndedReason: string?,
}

local ROWS = GameConfig.Tower.Grid.Rows
local COLS = GameConfig.Tower.Grid.Cols
local PLAYER_MAX_COL = GameConfig.Tower.Grid.PlayerMaxCol
local TILE_SIZE = GameConfig.Tower.Grid.TileSize

local DEFAULT_PITCH = math.rad(52) -- 45°-60° isometric sweet spot
local DEFAULT_YAW = math.rad(14)
local DEFAULT_DIST = 56
local DIRECT_PITCH = math.rad(26)
local DIRECT_DIST = 28

local TowerTacticalController = {}

local controllersRef: { [string]: any } = {}
local currentState: TowerClientState = {
	InTower = false,
	Floor = 1,
	MaxFloor = GameConfig.Tower.MaxFloor,
	RoomType = "Monster",
	Phase = "Ended",
}

local stateListeners: { (TowerClientState) -> () } = {}
local tileParts: { [string]: BasePart } = {}
local overlayFolder: Folder? = nil
local selectionHalo: Part? = nil
local hoveredTileKey: string? = nil
local selectedUnitGUID: string? = nil
local directViewEnabled = false

-- Camera rig state
local wasInTower = false
local externalRaidOrigin: Vector3? = nil
local camYaw = DEFAULT_YAW
local camPitch = DEFAULT_PITCH
local camDist = DEFAULT_DIST
local camPanOffset = Vector3.zero
local currentCamPos: Vector3? = nil
local currentCamLook: Vector3? = nil

-- Pointer drag tracking
local leftMouseDown = false
local rightMouseDown = false
local midMouseDown = false
local leftPressPos = Vector2.zero
local rightPressPos = Vector2.zero
local lastPointerPos = Vector2.zero
local leftDragged = false
local rightDragged = false
local keysHeld: { [Enum.KeyCode]: boolean } = {}

local function playSFX(name: string)
	local vfx = controllersRef.WorldAndVFXController
	if vfx and vfx.PlayLocalSFX then
		pcall(function()
			vfx.PlayLocalSFX(name)
		end)
	end
end

local function notifyListeners()
	for _, cb in ipairs(stateListeners) do
		task.spawn(cb, currentState)
	end
end

local function restoreCustomCamera()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Custom
	local lp = Players.LocalPlayer
	if lp and lp.Character then
		local hum = lp.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			camera.CameraSubject = hum
		end
	end
	currentCamPos = nil
	currentCamLook = nil
end

local function destroyGridOverlay()
	if selectionHalo then
		selectionHalo:Destroy()
		selectionHalo = nil
	end
	if overlayFolder then
		overlayFolder:Destroy()
		overlayFolder = nil
	end
	table.clear(tileParts)
	hoveredTileKey = nil
end

local function getOccupantAtCell(row: number, col: number): string?
	local placements = currentState.Placements
	if not placements then
		return nil
	end
	for guid, coord in pairs(placements) do
		if coord.Row == row and coord.Col == col then
			return guid
		end
	end
	return nil
end

local function buildBlockedSet(): { [string]: boolean }
	local blocked: { [string]: boolean } = {}
	if currentState.Obstacles then
		for _, obs in ipairs(currentState.Obstacles) do
			blocked[GridPathfinder.CellKey(obs.Row, obs.Col)] = true
		end
	end
	return blocked
end

local function buildArcaneMap(): { [string]: string }
	local map: { [string]: string } = {}
	local buffs = currentState.RunBuffs
	if buffs and buffs.ArcaneTiles then
		for _, tile in ipairs(buffs.ArcaneTiles) do
			map[GridPathfinder.CellKey(tile.Row, tile.Col)] = tile.BuffType
		end
	end
	return map
end

local function ensureSelectionHalo(parentFolder: Folder): Part
	if selectionHalo and selectionHalo.Parent == parentFolder then
		return selectionHalo
	end
	local halo = Instance.new("Part")
	halo.Name = "SelectedUnitHalo"
	halo.Shape = Enum.PartType.Cylinder
	halo.Anchored = true
	halo.CanCollide = false
	halo.CanQuery = false
	halo.Material = Enum.Material.Neon
	halo.Color = Color3.fromRGB(250, 204, 21)
	halo.Transparency = 0.25
	halo.Size = Vector3.new(0.24, TILE_SIZE * 0.88, TILE_SIZE * 0.88)
	halo.Parent = parentFolder
	selectionHalo = halo
	return halo
end

local function refreshGridVisuals()
	if not currentState.InTower or not currentState.ArenaOrigin then
		destroyGridOverlay()
		return
	end

	local origin = currentState.ArenaOrigin
	if not overlayFolder or not overlayFolder.Parent then
		destroyGridOverlay()
		local f = Instance.new("Folder")
		f.Name = "TowerTacticalOverlay"
		f.Parent = Workspace
		overlayFolder = f

		for r = 1, ROWS do
			for c = 1, COLS do
				local key = GridPathfinder.CellKey(r, c)
				local part = Instance.new("Part")
				part.Name = "Tile_" .. key
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = true
				part.Material = Enum.Material.SmoothPlastic
				part.Size = Vector3.new(TILE_SIZE - 0.4, 0.14, TILE_SIZE - 0.4)
				part.Position = GridPathfinder.GridToWorld(origin, r, c) + Vector3.new(0, 0.08, 0)
				part:SetAttribute("GridTile", true)
				part:SetAttribute("TileRow", r)
				part:SetAttribute("TileCol", c)

				local outline = Instance.new("SelectionBox")
				outline.Name = "CellBorder"
				outline.LineThickness = 0.045
				outline.SurfaceTransparency = 1
				outline.Adornee = part
				outline.Parent = part

				part.Parent = f
				tileParts[key] = part
			end
		end
	end

	local blocked = buildBlockedSet()
	local arcaneMap = buildArcaneMap()
	local isPlacement = currentState.Phase == "Placement"
	local occupiedByKey: { [string]: string } = {}
	if currentState.Placements then
		for guid, coord in pairs(currentState.Placements) do
			occupiedByKey[GridPathfinder.CellKey(coord.Row, coord.Col)] = guid
		end
	end

	for r = 1, ROWS do
		for c = 1, COLS do
			local key = GridPathfinder.CellKey(r, c)
			local part = tileParts[key]
			if part then
				-- Reposition cleanly when jumping between arena slots or floors
				part.Position = GridPathfinder.GridToWorld(origin, r, c) + Vector3.new(0, 0.08, 0)
				local outline = part:FindFirstChild("CellBorder") :: SelectionBox?

				local isBlocked = blocked[key] == true
				local isPlayerSide = c <= PLAYER_MAX_COL
				local occupant = occupiedByKey[key]
				local arcaneType = arcaneMap[key]
				local isHovered = (hoveredTileKey == key)

				if isBlocked then
					part.Color = Color3.fromRGB(35, 35, 45)
					part.Transparency = 0.92
					if outline then
						outline.Color3 = Color3.fromRGB(239, 68, 68)
						outline.Transparency = if isPlacement then 0.55 else 0.90
					end
				elseif arcaneType == "Damage" then
					part.Color = Color3.fromRGB(168, 85, 247)
					part.Transparency = if isPlacement then 0.36 else 0.72
					if outline then
						outline.Color3 = Color3.fromRGB(216, 180, 254)
						outline.Transparency = if isPlacement then 0.10 else 0.45
					end
				elseif arcaneType == "Vitality" then
					part.Color = Color3.fromRGB(34, 197, 94)
					part.Transparency = if isPlacement then 0.36 else 0.72
					if outline then
						outline.Color3 = Color3.fromRGB(134, 239, 172)
						outline.Transparency = if isPlacement then 0.10 else 0.45
					end
				elseif isPlayerSide then
					if occupant and occupant == selectedUnitGUID and isPlacement then
						part.Color = Color3.fromRGB(250, 204, 21)
						part.Transparency = 0.32
						if outline then
							outline.Color3 = Color3.fromRGB(254, 240, 138)
							outline.Transparency = 0.05
						end
					elseif isHovered and isPlacement then
						part.Color = Color3.fromRGB(56, 189, 248)
						part.Transparency = 0.34
						if outline then
							outline.Color3 = Color3.fromRGB(125, 211, 252)
							outline.Transparency = 0.05
						end
					elseif occupant then
						part.Color = Color3.fromRGB(34, 211, 238)
						part.Transparency = if isPlacement then 0.52 else 0.85
						if outline then
							outline.Color3 = Color3.fromRGB(56, 189, 248)
							outline.Transparency = if isPlacement then 0.18 else 0.72
						end
					else
						part.Color = Color3.fromRGB(30, 64, 110)
						part.Transparency = if isPlacement then 0.68 else 0.90
						if outline then
							outline.Color3 = if selectedUnitGUID and isPlacement
								then Color3.fromRGB(56, 189, 248)
								else Color3.fromRGB(59, 130, 246)
							outline.Transparency = if isPlacement then (if selectedUnitGUID then 0.25 else 0.50) else 0.84
						end
					end
				else
					-- Enemy side (Cols 6-10)
					part.Color = Color3.fromRGB(127, 29, 29)
					part.Transparency = if isPlacement then 0.78 else 0.92
					if outline then
						outline.Color3 = Color3.fromRGB(248, 113, 113)
						outline.Transparency = if isPlacement then 0.58 else 0.86
					end
				end
			end
		end
	end

	-- Position halo under selected placed unit
	if overlayFolder and isPlacement and selectedUnitGUID and currentState.Placements and currentState.Placements[selectedUnitGUID] then
		local coord = currentState.Placements[selectedUnitGUID]
		local halo = ensureSelectionHalo(overlayFolder)
		local worldPos = GridPathfinder.GridToWorld(origin, coord.Row, coord.Col)
		halo.CFrame = CFrame.new(worldPos + Vector3.new(0, 0.22, 0)) * CFrame.Angles(0, 0, math.rad(90))
		halo.Transparency = 0.25
	elseif selectionHalo then
		selectionHalo.Transparency = 1
	end
end

function TowerTacticalController.GetState(): TowerClientState
	return currentState
end

function TowerTacticalController.OnStateChanged(callback: (TowerClientState) -> ()): () -> ()
	table.insert(stateListeners, callback)
	return function()
		local idx = table.find(stateListeners, callback)
		if idx then
			table.remove(stateListeners, idx)
		end
	end
end

function TowerTacticalController.GetSelectedTrayUnitGUID(): string?
	return selectedUnitGUID
end

function TowerTacticalController.SelectTrayUnit(guid: string?)
	if selectedUnitGUID == guid then
		selectedUnitGUID = nil
	else
		selectedUnitGUID = guid
	end
	refreshGridVisuals()
	notifyListeners()
end

function TowerTacticalController.IsDirectView(): boolean
	return directViewEnabled
end

function TowerTacticalController.SetDirectView(enabled: boolean)
	directViewEnabled = enabled
	if currentState.InTower then
		if directViewEnabled then
			camPitch = DIRECT_PITCH
			camDist = DIRECT_DIST
		else
			camPitch = DEFAULT_PITCH
			camDist = DEFAULT_DIST
		end
	end
	notifyListeners()
end

function TowerTacticalController.SetExternalRaidOrigin(origin: Vector3?)
	local had = externalRaidOrigin ~= nil
	externalRaidOrigin = origin
	if origin then
		if not had and not currentState.InTower then
			directViewEnabled = false
			camYaw = DEFAULT_YAW
			camPitch = DEFAULT_PITCH
			camDist = DEFAULT_DIST
			camPanOffset = Vector3.zero
			currentCamPos = nil
			currentCamLook = nil
		end
	elseif had and not currentState.InTower then
		restoreCustomCamera()
	end
end

function TowerTacticalController.ResetCameraView()
	directViewEnabled = false
	camYaw = DEFAULT_YAW
	camPitch = DEFAULT_PITCH
	camDist = DEFAULT_DIST
	camPanOffset = Vector3.zero
	notifyListeners()
end

function TowerTacticalController.InvokeAction(payload: { [string]: any }): (boolean, string, any)
	local fn = Remotes.GetFunction(Remotes.FunctionNames.TowerAction)
	local ok, result = pcall(function()
		return fn:InvokeServer(payload)
	end)
	if not ok then
		local msg = tostring(result)
		UIComponents.ShowToast("Tower error: " .. msg, "Error")
		return false, msg, nil
	end
	if type(result) == "table" then
		if not result.Success and result.Message then
			UIComponents.ShowToast(result.Message, "Warning")
		end
		return result.Success == true, tostring(result.Message or ""), result
	end
	return false, "Invalid server response", nil
end

local function raycastGridTile(screenPos: Vector2): (number?, number?, string?)
	if not overlayFolder or not currentState.InTower then
		return nil, nil, nil
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil, nil, nil
	end
	local ray = camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { overlayFolder }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 400, params)
	if not hit or not hit.Instance then
		return nil, nil, nil
	end
	local row = hit.Instance:GetAttribute("TileRow")
	local col = hit.Instance:GetAttribute("TileCol")
	if type(row) == "number" and type(col) == "number" then
		return row, col, GridPathfinder.CellKey(row, col)
	end
	return nil, nil, nil
end

local function handleTileLeftClick(row: number, col: number)
	if not currentState.InTower or currentState.Phase ~= "Placement" then
		return
	end
	if col > PLAYER_MAX_COL then
		UIComponents.ShowToast("Units can only be placed on your side (Cols 1-5).", "Warning")
		return
	end

	local blocked = buildBlockedSet()
	if blocked[GridPathfinder.CellKey(row, col)] then
		UIComponents.ShowToast("That tile is blocked by an obstacle!", "Warning")
		return
	end

	local occupant = getOccupantAtCell(row, col)

	if not selectedUnitGUID then
		if occupant then
			selectedUnitGUID = occupant
			playSFX("Button")
			refreshGridVisuals()
			notifyListeners()
		else
			UIComponents.ShowToast("Select a Squad unit below, then click a tile to deploy!", "Info")
		end
		return
	end

	if occupant == selectedUnitGUID then
		-- Clicking the already-selected unit's own tile toggles deselection cleanly
		selectedUnitGUID = nil
		playSFX("Button")
		refreshGridVisuals()
		notifyListeners()
		return
	end

	local unitToPlace = selectedUnitGUID
	task.spawn(function()
		playSFX("Button")
		local ok, msg = TowerTacticalController.InvokeAction({
			Action = "PlaceUnit",
			UnitGUID = unitToPlace,
			Row = row,
			Col = col,
		})
		if ok then
			selectedUnitGUID = nil
			notifyListeners()
		elseif msg ~= "" then
			refreshGridVisuals()
		end
	end)
end

local function handleTileRightClick(row: number, col: number)
	if not currentState.InTower or currentState.Phase ~= "Placement" then
		return
	end
	if col > PLAYER_MAX_COL then
		return
	end
	local occupant = getOccupantAtCell(row, col)
	if not occupant then
		return
	end
	task.spawn(function()
		playSFX("Button")
		local ok = TowerTacticalController.InvokeAction({
			Action = "RemoveUnit",
			UnitGUID = occupant,
		})
		if ok and selectedUnitGUID == occupant then
			selectedUnitGUID = nil
		end
		notifyListeners()
	end)
end

local function stepCamera(dt: number)
	local activeOrigin = if currentState.InTower and currentState.ArenaOrigin
		then currentState.ArenaOrigin
		else externalRaidOrigin
	if not activeOrigin then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable

	-- Keyboard rotation (Q/E) and panning (WASD / Arrows) when not typing
	if not UserInputService:GetFocusedTextBox() and not UIComponents.GetActiveModal() then
		if keysHeld[Enum.KeyCode.Q] then
			camYaw -= 1.65 * dt
		end
		if keysHeld[Enum.KeyCode.E] then
			camYaw += 1.65 * dt
		end

		local forwardXZ = Vector3.new(-math.sin(camYaw), 0, -math.cos(camYaw))
		local rightXZ = Vector3.new(math.cos(camYaw), 0, -math.sin(camYaw))
		local moveVec = Vector3.zero
		if keysHeld[Enum.KeyCode.W] or keysHeld[Enum.KeyCode.Up] then
			moveVec += forwardXZ
		end
		if keysHeld[Enum.KeyCode.S] or keysHeld[Enum.KeyCode.Down] then
			moveVec -= forwardXZ
		end
		if keysHeld[Enum.KeyCode.D] or keysHeld[Enum.KeyCode.Right] then
			moveVec += rightXZ
		end
		if keysHeld[Enum.KeyCode.A] or keysHeld[Enum.KeyCode.Left] then
			moveVec -= rightXZ
		end
		if moveVec.Magnitude > 0.01 then
			camPanOffset += moveVec.Unit * (28 * dt)
			camPanOffset = Vector3.new(
				math.clamp(camPanOffset.X, -32, 32),
				0,
				math.clamp(camPanOffset.Z, -22, 22)
			)
		end
	end

	local targetPitch = camPitch
	local targetDist = camDist
	local focusBase = activeOrigin + Vector3.new(0, 1.8, 0)

	if directViewEnabled then
		-- Close-up view dynamically leans slightly toward action center unless user panned manually
		targetPitch = math.clamp(camPitch, math.rad(16), math.rad(42))
		targetDist = math.clamp(camDist, 18, 45)
	else
		targetPitch = math.clamp(camPitch, math.rad(42), math.rad(66))
		targetDist = math.clamp(camDist, 32, 84)
	end

	local desiredLook = focusBase + camPanOffset
	local horiz = math.cos(targetPitch) * targetDist
	local vert = math.sin(targetPitch) * targetDist
	local offset = Vector3.new(math.sin(camYaw) * horiz, vert, math.cos(camYaw) * horiz)
	local desiredPos = desiredLook + offset

	local alpha = math.clamp(dt * 12, 0.05, 1)
	if not currentCamPos or not currentCamLook then
		currentCamPos = desiredPos
		currentCamLook = desiredLook
	else
		currentCamPos = (currentCamPos :: Vector3):Lerp(desiredPos, alpha)
		currentCamLook = (currentCamLook :: Vector3):Lerp(desiredLook, alpha)
	end

	camera.CFrame = CFrame.lookAt(currentCamPos :: Vector3, currentCamLook :: Vector3)
end

local function onTowerStateSync(payload: any)
	if type(payload) ~= "table" then
		return
	end

	local prevFloor = currentState.Floor
	local prevPhase = currentState.Phase
	local prevOrigin = currentState.ArenaOrigin

	currentState = {
		InTower = payload.InTower == true,
		Floor = payload.Floor or currentState.Floor or 1,
		MaxFloor = payload.MaxFloor or 30,
		RoomType = payload.RoomType or "Monster",
		IsMiniBoss = payload.IsMiniBoss == true,
		Phase = payload.Phase or (if payload.InTower then "Placement" else "Ended"),
		ArenaId = payload.ArenaId,
		ArenaOrigin = payload.ArenaOrigin,
		ChapterIndex = payload.ChapterIndex,
		ChapterName = payload.ChapterName,
		ChapterSubtitle = payload.ChapterSubtitle,
		ChapterThemeId = payload.ChapterThemeId,
		ChapterColor = payload.ChapterColor,
		StoryBeat = payload.StoryBeat,
		ChapterMechanic = payload.ChapterMechanic,
		BattleDropStock = payload.BattleDropStock,
		Obstacles = payload.Obstacles,
		Placements = payload.Placements,
		MaxPlaceable = payload.MaxPlaceable,
		RunBuffs = payload.RunBuffs,
		ActiveEventId = payload.ActiveEventId,
		ActiveEventOptions = payload.ActiveEventOptions,
		ActiveEventMeta = payload.ActiveEventMeta,
		EnemyMeta = payload.EnemyMeta,
		BattleModifierKind = payload.BattleModifierKind,
		BattleTimeRemaining = payload.BattleTimeRemaining,
		TotalCoinEarned = payload.TotalCoinEarned,
		TotalGemsEarned = payload.TotalGemsEarned,
		LastChestSummary = payload.LastChestSummary,
		EndedReason = payload.EndedReason,
	}

	if currentState.InTower then
		if not wasInTower then
			wasInTower = true
			directViewEnabled = false
			camYaw = DEFAULT_YAW
			camPitch = DEFAULT_PITCH
			camDist = DEFAULT_DIST
			camPanOffset = Vector3.zero
			currentCamPos = nil
			currentCamLook = nil
			selectedUnitGUID = nil
		elseif currentState.Floor ~= prevFloor or currentState.ArenaOrigin ~= prevOrigin then
			-- Reset pan & selection on floor transition
			camPanOffset = Vector3.zero
			selectedUnitGUID = nil
			if directViewEnabled and currentState.Phase == "Placement" then
				directViewEnabled = false
				camPitch = DEFAULT_PITCH
				camDist = DEFAULT_DIST
			end
		elseif currentState.Phase ~= prevPhase and currentState.Phase ~= "Placement" then
			selectedUnitGUID = nil
		end
		refreshGridVisuals()
	else
		if wasInTower then
			wasInTower = false
			directViewEnabled = false
			selectedUnitGUID = nil
			destroyGridOverlay()
			restoreCustomCamera()

			local ended = currentState.EndedReason
			if ended == "Completed" or ended == "TowerCleared30" or ended == "TowerCleared60" then
				UIComponents.ShowToast("VICTORY! Conquered all 30 Floors of Season 1 Story Tower!", "Success")
			elseif ended == "Defeated" then
				UIComponents.ShowToast(string.format("Defeated on Floor %d! Checkpoints saved.", currentState.Floor), "Warning")
			elseif ended == "TimedOut" then
				UIComponents.ShowToast(string.format("Time expired on Floor %d!", currentState.Floor), "Warning")
			end
		end
	end

	notifyListeners()
end

function TowerTacticalController.Init(controllers: { [string]: any })
	controllersRef = controllers

	local towerSync = Remotes.GetEvent(Remotes.EventNames.TowerStateSync)
	towerSync.OnClientEvent:Connect(onTowerStateSync)
end

function TowerTacticalController.Start()
	local lp = Players.LocalPlayer
	if lp then
		lp.CharacterAdded:Connect(function()
			if not currentState.InTower then
				task.defer(restoreCustomCamera)
			end
		end)
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		keysHeld[input.KeyCode] = true

		if not currentState.InTower then
			return
		end

		if not gameProcessed and not UserInputService:GetFocusedTextBox() then
			if input.KeyCode == Enum.KeyCode.C then
				TowerTacticalController.SetDirectView(not directViewEnabled)
				playSFX("Button")
				return
			elseif input.KeyCode == Enum.KeyCode.R then
				TowerTacticalController.ResetCameraView()
				playSFX("Button")
				return
			end
		end

		if gameProcessed or UIComponents.GetActiveModal() then
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			leftMouseDown = true
			leftDragged = false
			leftPressPos = UserInputService:GetMouseLocation()
			lastPointerPos = leftPressPos
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			rightMouseDown = true
			rightDragged = false
			rightPressPos = UserInputService:GetMouseLocation()
			lastPointerPos = rightPressPos
		elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
			midMouseDown = true
			lastPointerPos = UserInputService:GetMouseLocation()
		end
	end)

	UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
		if not currentState.InTower and externalRaidOrigin == nil then
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseWheel and not gameProcessed and not UIComponents.GetActiveModal() then
			camDist = math.clamp(camDist - input.Position.Z * 5, if directViewEnabled then 18 else 32, if directViewEnabled then 45 else 84)
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local curPos = UserInputService:GetMouseLocation()
			local delta = curPos - lastPointerPos
			lastPointerPos = curPos

			if rightMouseDown then
				if (curPos - rightPressPos).Magnitude > 6 then
					rightDragged = true
				end
				if rightDragged then
					camYaw -= delta.X * 0.0075
					local minPitch = if directViewEnabled then math.rad(16) else math.rad(42)
					local maxPitch = if directViewEnabled then math.rad(42) else math.rad(66)
					camPitch = math.clamp(camPitch + delta.Y * 0.0055, minPitch, maxPitch)
				end
			elseif midMouseDown then
				local forwardXZ = Vector3.new(-math.sin(camYaw), 0, -math.cos(camYaw))
				local rightXZ = Vector3.new(math.cos(camYaw), 0, -math.sin(camYaw))
				camPanOffset += (-rightXZ * delta.X + forwardXZ * delta.Y) * 0.085
				camPanOffset = Vector3.new(math.clamp(camPanOffset.X, -32, 32), 0, math.clamp(camPanOffset.Z, -22, 22))
			elseif leftMouseDown then
				if (curPos - leftPressPos).Magnitude > 10 then
					leftDragged = true
				end
				if leftDragged then
					local forwardXZ = Vector3.new(-math.sin(camYaw), 0, -math.cos(camYaw))
					local rightXZ = Vector3.new(math.cos(camYaw), 0, -math.sin(camYaw))
					camPanOffset += (-rightXZ * delta.X + forwardXZ * delta.Y) * 0.085
					camPanOffset = Vector3.new(math.clamp(camPanOffset.X, -32, 32), 0, math.clamp(camPanOffset.Z, -22, 22))
				end
			end

			-- Update tile hover highlight during Placement
			if currentState.Phase == "Placement" and not UIComponents.GetActiveModal() then
				local r, c, key = raycastGridTile(curPos)
				local newHover = if r and c and c <= PLAYER_MAX_COL then key else nil
				if newHover ~= hoveredTileKey then
					hoveredTileKey = newHover
					refreshGridVisuals()
				end
			elseif hoveredTileKey ~= nil then
				hoveredTileKey = nil
				refreshGridVisuals()
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject, gameProcessed: boolean)
		keysHeld[input.KeyCode] = nil

		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local wasClick = leftMouseDown and not leftDragged
			leftMouseDown = false
			if wasClick and currentState.InTower and not gameProcessed and not UIComponents.GetActiveModal() then
				local pos = UserInputService:GetMouseLocation()
				local r, c = raycastGridTile(pos)
				if r and c then
					handleTileLeftClick(r, c)
				end
			end
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			local wasRightClick = rightMouseDown and not rightDragged
			rightMouseDown = false
			if wasRightClick and currentState.InTower and not gameProcessed and not UIComponents.GetActiveModal() then
				local pos = UserInputService:GetMouseLocation()
				local r, c = raycastGridTile(pos)
				if r and c then
					handleTileRightClick(r, c)
				end
			end
		elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
			midMouseDown = false
		end
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		if currentState.InTower or externalRaidOrigin ~= nil then
			stepCamera(dt)
		end
	end)
end

return TowerTacticalController
