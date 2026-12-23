--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local GridPathfinder = require(ReplicatedStorage.Shared.GridPathfinder)
local VFXToolkit = require(script.Parent.VFXToolkit)
local CastLayers = require(script.Parent.CastLayers)
local CastArt = require(ReplicatedStorage.Shared.CastArt)

local CombatStatusVFX = {}

local MAX_HAZARD_CELLS = 60

local STATUS_COLORS: { [string]: Color3 } = {
	Stun = Color3.fromRGB(255, 224, 94),
	Freeze = Color3.fromRGB(145, 226, 255),
	TimeStop = Color3.fromRGB(184, 184, 255),
	Burn = Color3.fromRGB(255, 104, 45),
	Bleed = Color3.fromRGB(220, 45, 62),
	BloodPoison = Color3.fromRGB(164, 74, 210),
	Slow = Color3.fromRGB(90, 190, 255),
	ArmorShred = Color3.fromRGB(255, 178, 76),
	Blind = Color3.fromRGB(236, 236, 236),
	Mark = Color3.fromRGB(255, 82, 129),
	AntiHeal = Color3.fromRGB(115, 230, 130),
	Shield = Color3.fromRGB(88, 190, 255),
	Taunt = Color3.fromRGB(255, 140, 76),
	DamageReduction = Color3.fromRGB(140, 150, 170),
	Haste = Color3.fromRGB(126, 255, 184),
	Invulnerable = Color3.fromRGB(255, 255, 255),
	Unstoppable = Color3.fromRGB(255, 203, 74),
}

local STATUS_LABELS: { [string]: string } = {
	Stun = "STUN",
	Freeze = "FRZ",
	TimeStop = "STOP",
	Burn = "BURN",
	Bleed = "BLD",
	BloodPoison = "PSN",
	Slow = "SLOW",
	ArmorShred = "SHRD",
	Blind = "BLND",
	Mark = "MARK",
	AntiHeal = "NOHL",
	Shield = "SHLD",
	Taunt = "TAUNT",
	DamageReduction = "DR",
	Haste = "HASTE",
	Invulnerable = "INV",
	Unstoppable = "UNST",
}

local STATUS_KEYS: { string } = {
	"Stun",
	"Freeze",
	"TimeStop",
	"Burn",
	"Bleed",
	"BloodPoison",
	"Slow",
	"ArmorShred",
	"Blind",
	"Mark",
	"AntiHeal",
	"Shield",
	"Taunt",
	"DamageReduction",
	"Haste",
	"Invulnerable",
	"Unstoppable",
}

type ActiveEntry = {
	BattleId: number,
	Kind: string,
	Instances: { Instance },
	Connections: { RBXScriptConnection },
	ExpireAtClock: number?,
	Scope: VFXToolkit.VisualScope?,
}

local activeEntries: { [string]: ActiveEntry } = {}
local currentArenaOrigin: Vector3? = nil
local currentHideOtherVFX = false
local currentHideAuras = false

function CombatStatusVFX.SetArenaOrigin(origin: Vector3?)
	currentArenaOrigin = origin
end

function CombatStatusVFX.SetVisibilityPrefs(hideOtherVFX: boolean, hideAuras: boolean)
	currentHideOtherVFX = hideOtherVFX
	currentHideAuras = hideAuras
end

function CombatStatusVFX.GetStatusKeys(): { string }
	return STATUS_KEYS
end

function CombatStatusVFX.GetStatusColor(statusKey: string): Color3
	return STATUS_COLORS[statusKey] or Color3.fromRGB(210, 220, 255)
end

function CombatStatusVFX.GetStatusShortLabel(statusKey: string): string
	return STATUS_LABELS[statusKey] or string.upper(string.sub(statusKey, 1, 4))
end

local function releaseEntry(entry: ActiveEntry)
	if entry.Scope then entry.Scope.Cancel() end
	for _, conn in ipairs(entry.Connections) do
		conn:Disconnect()
	end
	table.clear(entry.Connections)
	for _, inst in ipairs(entry.Instances) do
		if inst.Parent then
			inst:Destroy()
		end
	end
	table.clear(entry.Instances)
end

function CombatStatusVFX.Clear(key: string)
	local entry = activeEntries[key]
	if entry then
		releaseEntry(entry)
		activeEntries[key] = nil
	end
end

local function expire(key: string, entry: ActiveEntry, duration: number)
	activeEntries[key] = entry
	local scope = entry.Scope or VFXToolkit.CreateVisualScope(key)
	entry.Scope = scope
	scope.Delay(duration, function()
		if activeEntries[key] == entry then CombatStatusVFX.Clear(key) end
	end)
end

function CombatStatusVFX.ClearBattle(battleId: number)
	local toRemove: { string } = {}
	for key, entry in pairs(activeEntries) do
		if entry.BattleId == battleId then
			table.insert(toRemove, key)
		end
	end
	for _, key in ipairs(toRemove) do
		CombatStatusVFX.Clear(key)
	end
end

function CombatStatusVFX.ClearAll()
	for key, entry in pairs(activeEntries) do
		releaseEntry(entry)
		activeEntries[key] = nil
	end
end

function CombatStatusVFX.GetActiveCount(): number
	local count = 0
	for _ in pairs(activeEntries) do
		count += 1
	end
	return count
end

local function cellWorldPos(origin: Vector3, row: number, col: number): Vector3
	local p = GridPathfinder.GridToWorld(origin, row, col)
	return Vector3.new(p.X, p.Y + 0.14, p.Z)
end

local function spawnTelegraph(key: string, battleId: number, payload: { [string]: unknown }, folder: Folder)
	-- Boss telegraphs MUST remain visible even when HideOtherVFX or HideAuras is enabled.
	CombatStatusVFX.Clear(key)
	local cells = payload.Cells
	if type(cells) ~= "table" then
		return
	end
	local fallbackPos = if typeof(payload.Position) == "Vector3" then (payload.Position :: Vector3) else Vector3.zero
	local arenaOrigin = currentArenaOrigin
	local color = if typeof(payload.Color) == "Color3" then (payload.Color :: Color3) else Color3.fromRGB(255, 58, 72)
	local rawResolvesAt = tonumber(payload.ResolvesAt)
	local nowServer = workspace:GetServerTimeNow()
	local totalDur = if rawResolvesAt then math.clamp(rawResolvesAt - nowServer, 0.25, 6.0) else math.clamp(tonumber(payload.Duration) or 1.25, 0.25, 6.0)
	local tileSize = GameConfig.Tower.Grid.TileSize

	local entry: ActiveEntry = {
		BattleId = battleId,
		Kind = "Telegraph",
		Instances = {},
		Connections = {},
		ExpireAtClock = os.clock() + totalDur + 0.15,
	}

	local made = 0
	local pulseParts: { Part } = {}
	for _, cell in ipairs(cells :: { unknown }) do
		if made >= MAX_HAZARD_CELLS then
			break
		end
		if type(cell) == "table" then
			local row = tonumber((cell :: { [string]: unknown }).Row) or 0
			local col = tonumber((cell :: { [string]: unknown }).Col) or 0
			if row >= 1 and row <= 6 and col >= 1 and col <= 10 then
				local worldPos = if arenaOrigin
					then cellWorldPos(arenaOrigin, row, col)
					else (fallbackPos + Vector3.new((col - 5.5) * tileSize, 0.14, (row - 3.5) * tileSize))
				local border = VFXToolkit.MakeSafePart(
					folder,
					"BossTelegraphCell",
					Enum.PartType.Block,
					Vector3.new(tileSize - 0.18, 0.08, tileSize - 0.18),
					CFrame.new(worldPos),
					color,
					Enum.Material.Neon,
					0.62
				)
				local box = Instance.new("SelectionBox")
				box.Name = "TelegraphOutline"
				box.Adornee = border
				box.Color3 = color
				box.LineThickness = 0.06
				box.SurfaceTransparency = 1
				box.Parent = border

				local fill = VFXToolkit.MakeSafePart(
					folder,
					"BossTelegraphSweep",
					Enum.PartType.Block,
					Vector3.new(0.2, 0.11, 0.2),
					CFrame.new(worldPos + Vector3.new(0, 0.02, 0)),
					Color3.fromRGB(255, 224, 180),
					Enum.Material.Neon,
					0.45
				)
				TweenService:Create(fill, TweenInfo.new(totalDur, Enum.EasingStyle.Linear), {
					Size = Vector3.new(tileSize - 0.26, 0.11, tileSize - 0.26),
					Transparency = 0.20,
				}):Play()

				table.insert(entry.Instances, border)
				table.insert(entry.Instances, fill)
				table.insert(pulseParts, border)
				Debris:AddItem(border, totalDur + 0.12)
				Debris:AddItem(fill, totalDur + 0.12)
				made += 1
			end
		end
	end

	if #pulseParts > 0 then
		local startClock = os.clock()
		local conn = RunService.Heartbeat:Connect(function()
			local elapsed = os.clock() - startClock
			if elapsed >= totalDur + 0.05 then
				CombatStatusVFX.Clear(key)
				return
			end
			local wave = 0.42 + 0.26 * (0.5 + 0.5 * math.sin(elapsed * 16.0))
			for _, p in ipairs(pulseParts) do
				if p.Parent then
					p.Transparency = wave
				end
			end
		end)
		table.insert(entry.Connections, conn)
	end

	expire(key, entry, totalDur + .13)
end

local function spawnStatusVisual(key: string, battleId: number, statusKey: string, payload: { [string]: unknown }, folder: Folder)
	if currentHideOtherVFX and payload.IsLocal == false then
		return
	end
	CombatStatusVFX.Clear(key)
	local pos = if typeof(payload.Position) == "Vector3" then (payload.Position :: Vector3) else nil
	if not pos then
		return
	end
	local color = CombatStatusVFX.GetStatusColor(statusKey)
	local duration = math.clamp(tonumber(payload.Duration) or 1.8, 0.3, 12.0)

	local entry: ActiveEntry = {
		BattleId = battleId,
		Kind = "Status",
		Instances = {},
		Connections = {},
		ExpireAtClock = os.clock() + duration,
	}

	local source = payload.SourceUnit
	if type(source) == "string" and CastArt[source] and STATUS_COLORS[statusKey] then
		local scope = VFXToolkit.CreateVisualScope(key)
		entry.Scope = scope
		CastLayers.Status(scope, folder, source, statusKey, pos, color, duration)
	else
		local ringMesh = if statusKey == "Shield" or statusKey == "Invulnerable"
			then "ShieldHexDome"
			elseif statusKey == "TimeStop" or statusKey == "Stun" or statusKey == "Unstoppable"
				then "TimeClockGear"
				else "ShockwaveTorus"

		local markerSize = if statusKey == "Shield" or statusKey == "Invulnerable"
			then Vector3.new(3.8, 3.6, 3.8)
			else Vector3.new(2.8, 0.25, 2.8)
		local offsetY = if statusKey == "Shield" or statusKey == "Invulnerable" then 2.4 else 0.35

		local marker = VFXToolkit.SpawnManagedMesh(
			folder,
			ringMesh,
			markerSize,
			CFrame.new(pos + Vector3.new(0, offsetY, 0)),
			color,
			Enum.Material.Neon,
			if statusKey == "Shield" then 0.55 else 0.28,
			math.min(duration, 1.4),
			{ Transparency = 1, Size = markerSize * 1.18 }
		)
		if marker then
			table.insert(entry.Instances, marker)
		end

	end

	-- Small floating status chip for immediate combat readability
	if not currentHideAuras then
		local chipPart = VFXToolkit.MakeSafePart(
			folder,
			"StatusChip_" .. statusKey,
			Enum.PartType.Ball,
			Vector3.new(0.2, 0.2, 0.2),
			CFrame.new(pos + Vector3.new(0, 4.9, 0)),
			color,
			Enum.Material.SmoothPlastic,
			1
		)
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(58, 18)
		bb.AlwaysOnTop = true
		bb.MaxDistance = 95
		bb.Parent = chipPart
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(9, 14, 25)
		lbl.BackgroundTransparency = 0.22
		lbl.BorderSizePixel = 0
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 10
		lbl.TextColor3 = color
		lbl.Text = CombatStatusVFX.GetStatusShortLabel(statusKey)
		lbl.Parent = bb
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 4)
		corner.Parent = lbl
		table.insert(entry.Instances, chipPart)
		Debris:AddItem(chipPart, math.min(duration, 1.4))
	end

	expire(key, entry, duration)
end

local function spawnPassiveProc(key: string, battleId: number, payload: { [string]: unknown }, folder: Folder)
	if currentHideOtherVFX and payload.IsLocal == false then
		return
	end
	local pos = if typeof(payload.Position) == "Vector3" then (payload.Position :: Vector3) else nil
	if not pos then
		return
	end
	CombatStatusVFX.Clear(key)
	local passive = payload.PassiveId
	local uid = if type(passive) == "string" then string.match(passive, "^Passive_([%w]+)$") else nil
	if uid and CastArt[uid] then
		local scope = VFXToolkit.CreateVisualScope(key)
		expire(key, { BattleId = battleId, Kind = "PassiveProc", Instances = {}, Connections = {}, Scope = scope }, .82)
		local target = if typeof(payload.TargetPosition) == "Vector3" then payload.TargetPosition :: Vector3 else nil
		CastLayers.Passive(scope, folder, uid, pos, target)
		return
	end
	local color = if typeof(payload.Color) == "Color3" then (payload.Color :: Color3) else Color3.fromRGB(250, 204, 21)
	local ring = VFXToolkit.SpawnManagedMesh(
		folder,
		"ShockwaveTorus",
		Vector3.new(1.6, 0.22, 1.6),
		CFrame.new(pos + Vector3.new(0, 0.25, 0)),
		color,
		Enum.Material.Neon,
		0.15,
		0.36,
		{ Size = Vector3.new(5.2, 0.16, 5.2), Transparency = 1 }
	)
	if ring then
		expire(key, {
			BattleId = battleId,
			Kind = "PassiveProc",
			Instances = { ring },
			Connections = {},
			ExpireAtClock = os.clock() + 0.4,
		}, .4)
	end
end

function CombatStatusVFX.Handle(payload: { [string]: unknown }, folder: Folder)
	local kind = payload.Kind
	local battleId = tonumber(payload.BattleId) or 0
	local entity = if type(payload.EntityGUID) == "string"
		then (payload.EntityGUID :: string)
		elseif type(payload.TargetUID) == "string"
			then (payload.TargetUID :: string)
			elseif type(payload.CasterGUID) == "string"
				then (payload.CasterGUID :: string)
				else "global"
	local status = if type(payload.StatusKey) == "string" then (payload.StatusKey :: string) else ""
	local key = if kind == "Telegraph" or kind == "TelegraphCancelled"
		then string.format("tele:%d:%s", battleId, tostring(payload.TelegraphId or entity))
		elseif kind == "PassiveProc"
			then string.format("proc:%d:%s:%s", battleId, entity, tostring(payload.PassiveId or os.clock()))
			else string.format("st:%d:%s:%s", battleId, entity, tostring(payload.Key or status))

	if kind == "StatusRemoved" or kind == "TelegraphCancelled" or kind == "CastCancelled" then
		CombatStatusVFX.Clear(key)
		return
	end
	if kind == "Telegraph" then
		spawnTelegraph(key, battleId, payload, folder)
		return
	end
	if kind == "PassiveProc" then
		spawnPassiveProc(key, battleId, payload, folder)
		return
	end
	spawnStatusVisual(key, battleId, status, payload, folder)
end

return CombatStatusVFX
