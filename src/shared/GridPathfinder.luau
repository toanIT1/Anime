--!strict

local GameConfig = require(script.Parent.GameConfig)
local Types = require(script.Parent.Types)

local GridPathfinder = {}

local ROWS = GameConfig.Tower.Grid.Rows
local COLS = GameConfig.Tower.Grid.Cols
local TILE_SIZE = GameConfig.Tower.Grid.TileSize

function GridPathfinder.CellKey(row: number, col: number): string
	return tostring(row) .. "_" .. tostring(col)
end

function GridPathfinder.BuildBlockedMap(obstacles: { Types.TowerObstacle }?): { [string]: boolean }
	local blocked: { [string]: boolean } = {}
	if not obstacles then
		return blocked
	end
	for _, obs in ipairs(obstacles) do
		blocked[GridPathfinder.CellKey(obs.Row, obs.Col)] = true
	end
	return blocked
end

function GridPathfinder.GridToWorld(arenaOrigin: Vector3, row: number, col: number): Vector3
	local xOffset = (col - (COLS + 1) * 0.5) * TILE_SIZE
	local zOffset = (row - (ROWS + 1) * 0.5) * TILE_SIZE
	return arenaOrigin + Vector3.new(xOffset, 0, zOffset)
end

function GridPathfinder.WorldToGrid(arenaOrigin: Vector3, pos: Vector3): (number, number)
	local dx = pos.X - arenaOrigin.X
	local dz = pos.Z - arenaOrigin.Z
	local col = math.clamp(math.floor((dx / TILE_SIZE) + (COLS + 1) * 0.5 + 0.5), 1, COLS)
	local row = math.clamp(math.floor((dz / TILE_SIZE) + (ROWS + 1) * 0.5 + 0.5), 1, ROWS)
	return row, col
end

function GridPathfinder.HasLineOfSight(
	arenaOrigin: Vector3,
	fromPos: Vector3,
	toPos: Vector3,
	blockedMap: { [string]: boolean }?
): boolean
	if not blockedMap or next(blockedMap) == nil then
		return true
	end
	local delta = Vector3.new(toPos.X - fromPos.X, 0, toPos.Z - fromPos.Z)
	local dist = delta.Magnitude
	if dist < TILE_SIZE * 0.5 then
		return true
	end
	local steps = math.max(2, math.ceil(dist / (TILE_SIZE * 0.35)))
	for i = 1, steps - 1 do
		local t = i / steps
		local sample = fromPos + delta * t
		local r, c = GridPathfinder.WorldToGrid(arenaOrigin, sample)
		if blockedMap[GridPathfinder.CellKey(r, c)] then
			return false
		end
	end
	return true
end

local CARDINALS = {
	{ dr = -1, dc = 0 },
	{ dr = 1, dc = 0 },
	{ dr = 0, dc = -1 },
	{ dr = 0, dc = 1 },
}

-- 60-cell BFS returning the next world-space waypoint around blocked obstacle cells
function GridPathfinder.GetNextWaypoint(
	arenaOrigin: Vector3,
	fromPos: Vector3,
	toPos: Vector3,
	blockedMap: { [string]: boolean }?
): Vector3
	if not blockedMap or next(blockedMap) == nil then
		return toPos
	end
	if GridPathfinder.HasLineOfSight(arenaOrigin, fromPos, toPos, blockedMap) then
		return toPos
	end

	local startR, startC = GridPathfinder.WorldToGrid(arenaOrigin, fromPos)
	local goalR, goalC = GridPathfinder.WorldToGrid(arenaOrigin, toPos)
	if startR == goalR and startC == goalC then
		return toPos
	end

	local startKey = GridPathfinder.CellKey(startR, startC)
	local goalKey = GridPathfinder.CellKey(goalR, goalC)

	local queue: { { r: number, c: number } } = { { r = startR, c = startC } }
	local parent: { [string]: string } = {}
	local coords: { [string]: { r: number, c: number } } = { [startKey] = { r = startR, c = startC } }
	local visited: { [string]: boolean } = { [startKey] = true }

	local head = 1
	local found = false
	while head <= #queue do
		local cur = queue[head]
		head += 1
		local curKey = GridPathfinder.CellKey(cur.r, cur.c)
		if curKey == goalKey then
			found = true
			break
		end

		for _, d in ipairs(CARDINALS) do
			local nr = cur.r + d.dr
			local nc = cur.c + d.dc
			if nr >= 1 and nr <= ROWS and nc >= 1 and nc <= COLS then
				local nKey = GridPathfinder.CellKey(nr, nc)
				if not visited[nKey] and ((not blockedMap[nKey]) or nKey == goalKey) then
					visited[nKey] = true
					parent[nKey] = curKey
					coords[nKey] = { r = nr, c = nc }
					table.insert(queue, { r = nr, c = nc })
				end
			end
		end
	end

	if not found then
		return toPos
	end

	local walkKey = goalKey
	while parent[walkKey] and parent[walkKey] ~= startKey do
		walkKey = parent[walkKey]
	end

	local nextCell = coords[walkKey]
	if nextCell then
		return GridPathfinder.GridToWorld(arenaOrigin, nextCell.r, nextCell.c)
	end
	return toPos
end

return GridPathfinder
