--!strict

-- TowerArenaBuilder: Builds per-session 3D 8x6 Tactical Grid Arenas with wall obstacles
-- and spawns 3D visuals for both Anime Units and Classic RPG Monsters/Bosses.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TowerConfig = require(ReplicatedStorage.Shared.TowerConfig)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

local TowerArenaBuilder = {}

local CELL_SIZE = TowerConfig.Grid.CellSizeStuds
local COLS = TowerConfig.Grid.Cols
local ROWS = TowerConfig.Grid.Rows
local ARENA_BASE_ORIGIN = Vector3.new(-2800, 12, 0)
local ARENA_SPACING_Z = 160

local function ensureRootFolder(): Folder
	local existing = Workspace:FindFirstChild("TowerArenas")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = "TowerArenas"
	f.Parent = Workspace
	return f
end

function TowerArenaBuilder.GetArenaOrigin(slotIndex: number): Vector3
	return ARENA_BASE_ORIGIN + Vector3.new(0, 0, (slotIndex - 1) * ARENA_SPACING_Z)
end

function TowerArenaBuilder.CellToWorld(arenaOrigin: Vector3, col: number, row: number): Vector3
	local xOffset = (col - (COLS + 1) * 0.5) * CELL_SIZE
	local zOffset = (row - (ROWS + 1) * 0.5) * CELL_SIZE
	return arenaOrigin + Vector3.new(xOffset, 1.5, zOffset)
end

function TowerArenaBuilder.BuildArena(
	arenaId: string,
	arenaOrigin: Vector3,
	template: TowerConfig.GridTemplateDef,
	bracket: TowerConfig.FloorBracketDef
): Folder
	local root = ensureRootFolder()
	local old = root:FindFirstChild(arenaId)
	if old then
		old:Destroy()
	end

	local arenaFolder = Instance.new("Folder")
	arenaFolder.Name = arenaId
	arenaFolder.Parent = root

	local wallSet: { [string]: boolean } = {}
	for _, w in ipairs(template.Walls) do
		wallSet[string.format("%d_%d", w[1], w[2])] = true
	end

	-- Base platform
	local base = Instance.new("Part")
	base.Name = "ArenaBase"
	base.Size = Vector3.new(COLS * CELL_SIZE + 14, 2, ROWS * CELL_SIZE + 14)
	base.Position = arenaOrigin - Vector3.new(0, 1, 0)
	base.Anchored = true
	base.Material = Enum.Material.Slate
	base.Color = Color3.fromRGB(22, 24, 32)
	base.Parent = arenaFolder

	-- Build 8x6 Grid tiles + 3D Wall Obstacles
	for col = 1, COLS do
		for row = 1, ROWS do
			local key = string.format("%d_%d", col, row)
			local cellPos = TowerArenaBuilder.CellToWorld(arenaOrigin, col, row)

			local tile = Instance.new("Part")
			tile.Name = string.format("Tile_%d_%d", col, row)
			tile.Size = Vector3.new(CELL_SIZE - 0.35, 0.3, CELL_SIZE - 0.35)
			tile.Position = Vector3.new(cellPos.X, arenaOrigin.Y + 0.15, cellPos.Z)
			tile.Anchored = true
			tile.Material = Enum.Material.SmoothPlastic
			tile:SetAttribute("Col", col)
			tile:SetAttribute("Row", row)

			local isWall = wallSet[key] == true
			if isWall then
				tile.Color = bracket.WallColor
			elseif col <= TowerConfig.Grid.PlayerMaxDeployCol then
				tile.Color = Color3.fromRGB(42, 74, 118)
				tile:SetAttribute("IsDeployable", true)
			elseif col >= TowerConfig.Grid.EnemyMinSpawnCol then
				tile.Color = Color3.fromRGB(92, 42, 48)
			else
				local checker = (col + row) % 2 == 0
				tile.Color = if checker then bracket.FloorColor else bracket.FloorColor:Lerp(Color3.fromRGB(28, 30, 38), 0.25)
			end
			tile.Parent = arenaFolder

			if isWall then
				local wall = Instance.new("Part")
				wall.Name = string.format("Wall_%d_%d", col, row)
				wall.Size = Vector3.new(CELL_SIZE - 0.4, 7.5, CELL_SIZE - 0.4)
				wall.Position = Vector3.new(cellPos.X, arenaOrigin.Y + 3.9, cellPos.Z)
				wall.Anchored = true
				wall.Material = Enum.Material.Cobblestone
				wall.Color = bracket.WallColor
				wall.Parent = arenaFolder
			end
		end
	end

	local actorsFolder = Instance.new("Folder")
	actorsFolder.Name = "Actors"
	actorsFolder.Parent = arenaFolder

	return arenaFolder
end

function TowerArenaBuilder.SpawnActorModel(
	arenaFolder: Folder,
	actorId: string,
	displayName: string,
	isEnemy: boolean,
	unitOrMonsterId: string,
	role: string,
	worldPos: Vector3,
	facingPos: Vector3
): Model
	local actorsFolder = arenaFolder:FindFirstChild("Actors") :: Folder?
	if not actorsFolder then
		local f = Instance.new("Folder")
		f.Name = "Actors"
		f.Parent = arenaFolder
		actorsFolder = f
	end

	local model: Model
	local templates = ReplicatedStorage:FindFirstChild("UnitModels")
	local foundTemplate = if (not isEnemy) and templates then templates:FindFirstChild(unitOrMonsterId) else nil

	if foundTemplate and foundTemplate:IsA("Model") then
		model = foundTemplate:Clone()
	else
		model = Instance.new("Model")
		local mDef = if isEnemy then TowerConfig.Monsters[unitOrMonsterId] else nil
		local uDef = if not isEnemy then GameConfig.Units[unitOrMonsterId] else nil
		local scale = if mDef then mDef.Scale else 1.0
		local primaryColor = if mDef then mDef.PrimaryColor elseif uDef then uDef.PrimaryColor else Color3.fromRGB(160, 160, 180)
		local accentColor = if mDef then mDef.AccentColor elseif uDef then uDef.AccentColor else Color3.fromRGB(255, 210, 90)

		local body = Instance.new("Part")
		body.Name = "HumanoidRootPart"
		body.Size = Vector3.new(2.4 * scale, 3.6 * scale, 2.0 * scale)
		body.Color = primaryColor
		body.Material = Enum.Material.SmoothPlastic
		body.Anchored = true
		body.CanCollide = false
		body.Parent = model

		local head = Instance.new("Part")
		head.Name = "Head"
		head.Shape = Enum.PartType.Ball
		head.Size = Vector3.new(1.8 * scale, 1.8 * scale, 1.8 * scale)
		head.Color = accentColor
		head.Material = Enum.Material.Neon
		head.Anchored = true
		head.CanCollide = false
		head.CFrame = body.CFrame * CFrame.new(0, 2.4 * scale, 0)
		head.Parent = model

		model.PrimaryPart = body
	end

	model.Name = actorId
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
		end
	end
	model:PivotTo(CFrame.lookAt(worldPos, Vector3.new(facingPos.X, worldPos.Y, facingPos.Z)))

	local rootPart = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if rootPart and rootPart:IsA("BasePart") then
		local bb = Instance.new("BillboardGui")
		bb.Name = "OverheadHP"
		bb.Size = UDim2.fromOffset(120, 34)
		bb.StudsOffset = Vector3.new(0, 4.4, 0)
		bb.AlwaysOnTop = true
		bb.Parent = rootPart

		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.Size = UDim2.new(1, 0, 0.55, 0)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamBold
		title.TextScaled = true
		title.TextColor3 = if isEnemy then Color3.fromRGB(255, 138, 138) else Color3.fromRGB(138, 224, 255)
		title.TextStrokeTransparency = 0.25
		title.Text = string.format("[%s] %s", role, displayName)
		title.Parent = bb

		local bg = Instance.new("Frame")
		bg.Name = "BarBG"
		bg.Size = UDim2.new(1, 0, 0.35, 0)
		bg.Position = UDim2.new(0, 0, 0.62, 0)
		bg.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
		bg.BorderSizePixel = 0
		bg.Parent = bb

		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = if isEnemy then Color3.fromRGB(232, 68, 76) else Color3.fromRGB(68, 224, 128)
		fill.BorderSizePixel = 0
		fill.Parent = bg
	end

	model.Parent = actorsFolder
	return model
end

function TowerArenaBuilder.UpdateActorVisual(
	model: Model?,
	worldPos: Vector3,
	facingPos: Vector3,
	hpRatio: number,
	isAlive: boolean
)
	if not model or not model.Parent then
		return
	end
	if not isAlive then
		model:Destroy()
		return
	end
	if (facingPos - worldPos).Magnitude > 0.1 then
		model:PivotTo(CFrame.lookAt(worldPos, Vector3.new(facingPos.X, worldPos.Y, facingPos.Z)))
	else
		model:PivotTo(CFrame.new(worldPos))
	end
	local rootPart = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if rootPart then
		local bb = rootPart:FindFirstChild("OverheadHP")
		local bg = if bb then bb:FindFirstChild("BarBG") else nil
		local fill = if bg then bg:FindFirstChild("Fill") else nil
		if fill and fill:IsA("Frame") then
			fill.Size = UDim2.fromScale(math.clamp(hpRatio, 0, 1), 1)
		end
	end
end

function TowerArenaBuilder.DestroyArena(arenaId: string)
	local root = Workspace:FindFirstChild("TowerArenas")
	if root then
		local existing = root:FindFirstChild(arenaId)
		if existing then
			existing:Destroy()
		end
	end
end

return TowerArenaBuilder
