--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)

local MineMoonEvent = {}

export type MeteoriteSpawnSpec = {
	Id: string,
	NodeName: string,
	TemplateName: string,
	Scale: number,
	Volume: number,
	VolumeRatio: number,
	StartPos: Vector3,
	LandingPos: Vector3,
	FinalCFrame: CFrame,
	FlightDuration: number,
	HorizRadius: number,
	Height: number,
	MaxHP: number,
	CurrentHP: number,
	OreId: string,
	OreName: string,
	OreColor: Color3,
	Model: Model?,
	HPFill: Frame?,
	HPLabel: TextLabel?,
}

type ActiveEventState = {
	Phase: "Idle" | "Cutscene" | "Active" | "Cooldown",
	Seed: number,
	Outcome: "GroundImpact" | "Airburst",
	SplitMode: "ManySmall" | "FewLarge" | "Mixed",
	StartPos: Vector3,
	TargetPos: Vector3,
	GroundY: number,
	FallDuration: number,
	ScatterDuration: number,
	MoonDiameter: number,
	MoonVolume: number,
	CraterRadius: number,
	CraterDepth: number,
	TotalDuration: number,
	CamWatchPos: Vector3,
	CamWidePos: Vector3,
	BarrierLocked: boolean,
	EventId: number,
	StartedClock: number,
	SyncedPlayers: { [Player]: number },
	Meteorites: { [string]: MeteoriteSpawnSpec },
	MeteoriteList: { MeteoriteSpawnSpec },
}

local TOTAL_CUTSCENE_DURATION = 17.0
-- A freshly entered mine stays clean for a moment before the moon falls, so the
-- reset from the last visit is actually visible on arrival.
local EVENT_START_DELAY = 8.0
local METEOR_ASSETS_FOLDER_NAME = "MineEventAssets"
local METEOR_NAMES = { "Meteorite_01", "Meteorite_02", "Meteorite_03", "Meteorite_04", "Meteorite_05" }

-- Quarry map (MineMapBuilder): safe deck at ZONE 01 and the bowl that surrounds it.
local MINE_MAP_NAME = "Mine_Map_5x"
local PLAZA_CENTER = Vector3.new(-390, 11.5, 11790)
local PLAZA_RADIUS = 66
local PIT_CENTER = Vector2.new(-390, 11790)
-- sink waterfall and its plunge pool (MineMapBuilder.BuildSinkWaterfall); the
-- bowl is hand-tuned terrain and a crater there would eat the fall
local SINK_CENTER = Vector2.new(720, 12560)
local SINK_CLEAR = 350
local MINE_MIN_X, MINE_MAX_X = -1328, 1328
local MINE_MIN_Z, MINE_MAX_Z = 10852, 13152
local MINE_MIN_Y, MINE_MAX_Y = -80, 620
local lastCraterPos: Vector3? = nil

local ORE_TIERS: { { OreId: string, Name: string, Color: Color3, Weight: number } } = {
	{ OreId = "CopperOre", Name = "Copper Meteor", Color = Color3.fromRGB(224, 132, 74), Weight = 28 },
	{ OreId = "IronOre", Name = "Iron Meteor", Color = Color3.fromRGB(168, 182, 198), Weight = 24 },
	{ OreId = "MythrilOre", Name = "Mythril Meteor", Color = Color3.fromRGB(78, 212, 240), Weight = 20 },
	{ OreId = "CobaltOre", Name = "Cobalt Meteor", Color = Color3.fromRGB(92, 136, 255), Weight = 14 },
	{ OreId = "CelestialOre", Name = "Celestial Meteor", Color = Color3.fromRGB(228, 146, 255), Weight = 9 },
	{ OreId = "VoidCrystal", Name = "Void Meteor", Color = Color3.fromRGB(182, 68, 245), Weight = 5 },
}

local registry: Types.ServiceRegistry? = nil
local mineMeteorRemote: RemoteEvent? = nil
local rng = Random.new()

-- The Moon_Roblox asset ships at ~122 studs; the event uses it MOON_SCALE times bigger.
local MOON_SCALE = 2.0
local cachedMoonSize = Vector3.new(121.46, 122.11, 122.41)
local cachedMoonDiameter = 122.0 * MOON_SCALE
local cachedMoonVolume = (math.pi / 6) * 121.46 * 122.11 * 122.41 * MOON_SCALE ^ 3
-- The moon sheds about two thirds of its body as fragments: the ejected chunks
-- keep their random count and types, but their volumes add up to V_moon / 1.5.
local EJECT_VOLUME_FRACTION = 1 / 1.5
local cachedMetSizes: { [string]: Vector3 } = {}
local cachedMetVolumes: { [string]: number } = {}
local meteorCandidates: { Vector3 } = {}
local meteorCacheBuilt = false
local eventNonce = 0

local currentState: ActiveEventState = {
	Phase = "Idle",
	Seed = 1,
	Outcome = "GroundImpact",
	SplitMode = "Mixed",
	StartPos = Vector3.zero,
	TargetPos = Vector3.zero,
	GroundY = 0,
	FallDuration = 3.8,
	ScatterDuration = 2.2,
	MoonDiameter = cachedMoonDiameter,
	MoonVolume = cachedMoonVolume,
	CraterRadius = (cachedMoonDiameter * 0.5) * math.sqrt(1.5),
	CraterDepth = cachedMoonDiameter,
	TotalDuration = TOTAL_CUTSCENE_DURATION,
	CamWatchPos = Vector3.new(-390, 240, 11500),
	CamWidePos = Vector3.new(-390, 300, 11420),
	BarrierLocked = false,
	EventId = 0,
	StartedClock = 0,
	SyncedPlayers = {},
	Meteorites = {},
	MeteoriteList = {},
}

local function getAssetsFolder(): Folder?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = if assets then assets:FindFirstChild(METEOR_ASSETS_FOLDER_NAME) else nil
	if folder and folder:IsA("Folder") then
		return folder
	end
	return nil
end

local function ensureActiveFolder(): Folder
	local existing = Workspace:FindFirstChild("MineEventActive")
	if existing and existing:IsA("Folder") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "MineEventActive"
	folder.Parent = Workspace
	return folder
end

local function measureTemplates()
	local folder = getAssetsFolder()
	if not folder then
		return
	end
	local moon = folder:FindFirstChild("Moon_Roblox")
	if moon and moon:IsA("Model") then
		local _, sz = moon:GetBoundingBox()
		if sz.Magnitude > 1 then
			cachedMoonSize = sz
			cachedMoonDiameter = ((sz.X + sz.Y + sz.Z) / 3) * MOON_SCALE
			cachedMoonVolume = (math.pi / 6) * sz.X * sz.Y * sz.Z * MOON_SCALE ^ 3
		end
	end
	for _, name in ipairs(METEOR_NAMES) do
		local met = folder:FindFirstChild(name)
		if met and met:IsA("Model") then
			local _, sz = met:GetBoundingBox()
			if sz.Magnitude > 0.5 then
				cachedMetSizes[name] = sz
				cachedMetVolumes[name] = (math.pi / 6) * sz.X * sz.Y * sz.Z
			end
		end
	end
end

local function raycastMineGround(x: number, z: number): (boolean, Vector3, Vector3)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(
		Vector3.new(x, MINE_MAX_Y, z),
		Vector3.new(0, -(MINE_MAX_Y - MINE_MIN_Y + 200), 0),
		params
	)
	if hit then
		return true, hit.Position, hit.Normal
	end
	return false, Vector3.new(x, PLAZA_CENTER.Y, z), Vector3.yAxis
end

-- MineMapBuilder's river channel; falls stay well clear of the gorge.
local function canyonCenterZ(z: number): number
	return 340 + 155 * math.sin((z - 10600) / 360) + 55 * math.sin((z - 10900) / 130)
end

local function isNearCanyonRiver(x: number, z: number): boolean
	return math.abs(x - canyonCenterZ(z)) < 210
end

local function isInsideMineMap(x: number, z: number): boolean
	return x >= MINE_MIN_X + 60 and x <= MINE_MAX_X - 60
		and z >= MINE_MIN_Z + 60 and z <= MINE_MAX_Z - 60
end

local function isNearSinkWaterfall(x: number, z: number, margin: number): boolean
	local reach = SINK_CLEAR + margin
	return (x - SINK_CENTER.X) ^ 2 + (z - SINK_CENTER.Y) ^ 2 < reach ^ 2
end

-- A landing pad needs solid ground all around it; a crater on a cliff edge opens into the
-- cliff face and reads as missing terrain.
local function hasSolidPad(x: number, z: number, radius: number, maxRise: number, minNormal: number): boolean
	local okCenter, centerPos, centerNorm = raycastMineGround(x, z)
	if not okCenter or centerPos.Y < 8 or centerNorm.Y < minNormal then
		return false
	end
	for i = 0, 7 do
		local ang = i * (math.pi * 0.25)
		local ok, pos, norm = raycastMineGround(x + math.cos(ang) * radius, z + math.sin(ang) * radius)
		if not ok or pos.Y < 6 or norm.Y < minNormal or math.abs(pos.Y - centerPos.Y) > maxRise then
			return false
		end
	end
	return true
end

local function buildMeteorCandidateCache()
	if meteorCacheBuilt then
		return
	end
	meteorCacheBuilt = true
	table.clear(meteorCandidates)

	if not Workspace:FindFirstChild(MINE_MAP_NAME) then
		return
	end

	-- Whole island, minus the river gorge and the spawn deck. Jitter keeps the fall spots
	-- from looking like a grid.
	for gx = MINE_MIN_X + 90, MINE_MAX_X - 90, 44 do
		for gz = MINE_MIN_Z + 90, MINE_MAX_Z - 90, 44 do
			local x = gx + ((gx * 7 + gz * 13) % 29) - 14
			local z = gz + ((gx * 11 + gz * 5) % 29) - 14
			if isInsideMineMap(x, z) and not isNearCanyonRiver(x, z) and not isNearSinkWaterfall(x, z, 60) then
				local ok, pos, norm = raycastMineGround(x, z)
				local distPlaza = Vector2.new(x - PLAZA_CENTER.X, z - PLAZA_CENTER.Z).Magnitude
				if ok
					and norm.Y >= 0.82
					and pos.Y >= 8
					and pos.Y <= 380
					and distPlaza >= PLAZA_RADIUS + 96
				then
					table.insert(meteorCandidates, pos)
				end
			end
		end
	end
end

local function pickValidCraterCenter(craterRadius: number): Vector3
	buildMeteorCandidateCache()
	local minPlazaDist = PLAZA_RADIUS + craterRadius + 55
	-- A large bowl needs clearance from the map edge and the river gorge, otherwise it
	-- opens into the coast or floats the glass sea tiles over a hole.
	local edgeMargin = craterRadius + 40
	local minRiverDist = craterRadius + 120
	local fresh: { Vector3 } = {}
	local fallback: { Vector3 } = {}
	for _, pos in ipairs(meteorCandidates) do
		local distPlaza = Vector2.new(pos.X - PLAZA_CENTER.X, pos.Z - PLAZA_CENTER.Z).Magnitude
		local insideEdge = pos.X >= MINE_MIN_X + edgeMargin and pos.X <= MINE_MAX_X - edgeMargin
			and pos.Z >= MINE_MIN_Z + edgeMargin and pos.Z <= MINE_MAX_Z - edgeMargin
		if distPlaza >= minPlazaDist and insideEdge and math.abs(pos.X - canyonCenterZ(pos.Z)) >= minRiverDist
			and not isNearSinkWaterfall(pos.X, pos.Z, craterRadius + 40) then
			table.insert(fallback, pos)
			local repeatGap = if lastCraterPos
				then Vector2.new(pos.X - lastCraterPos.X, pos.Z - lastCraterPos.Z).Magnitude
				else math.huge
			if repeatGap >= craterRadius * 1.6 then
				table.insert(fresh, pos)
			end
		end
	end

	local pool = if #fresh > 0 then fresh else fallback
	if #pool > 0 then
		-- Random probes until the local ground is even enough for a clean bowl.
		for attempt = 1, 120 do
			local candidate = pool[rng:NextInteger(1, #pool)]
			local tight = attempt <= 80
			if hasSolidPad(candidate.X, candidate.Z, craterRadius * (if tight then 0.62 else 0.5), if tight then 30 else 40, if tight then 0.7 else 0.6) then
				lastCraterPos = candidate
				return candidate
			end
		end
		local candidate = pool[rng:NextInteger(1, #pool)]
		lastCraterPos = candidate
		return candidate
	end

	local ok, pos = raycastMineGround(PIT_CENTER.X, PIT_CENTER.Y + 290)
	local chosen = if ok then pos else Vector3.new(PIT_CENTER.X, PLAZA_CENTER.Y + 20, PIT_CENTER.Y + 290)
	lastCraterPos = chosen
	return chosen
end

local function pickMeteoriteLandingPoint(
	outcome: "GroundImpact" | "Airburst",
	impactPos: Vector3,
	craterRadius: number,
	horizRadius: number,
	placedSpots: { { Pos: Vector3, Radius: number } }
): Vector3
	buildMeteorCandidateCache()
	local minPlazaDist = PLAZA_RADIUS + horizRadius + 16

	local function isSpotFree(candidate: Vector3, minGapFactor: number): boolean
		local distPlaza = Vector2.new(candidate.X - PLAZA_CENTER.X, candidate.Z - PLAZA_CENTER.Z).Magnitude
		if distPlaza < minPlazaDist then
			return false
		end
		if isNearSinkWaterfall(candidate.X, candidate.Z, horizRadius + 30) then
			return false
		end
		if outcome == "GroundImpact" then
			local distCrater = Vector2.new(candidate.X - impactPos.X, candidate.Z - impactPos.Z).Magnitude
			if distCrater < (155 + horizRadius) then
				return false
			end
		end
		for _, other in ipairs(placedSpots) do
			local sep = Vector2.new(candidate.X - other.Pos.X, candidate.Z - other.Pos.Z).Magnitude
			if sep < (horizRadius + other.Radius + 6) * minGapFactor then
				return false
			end
		end
		return true
	end

	if outcome == "GroundImpact" then
		-- Scatter around the crater outer lip
		for attempt = 1, 70 do
			local ang = rng:NextNumber(0, math.pi * 2)
			local minR = 160 + horizRadius * 0.45
			local maxR = if attempt < 45 then 245 else 285
			local dist = rng:NextNumber(minR, maxR)
			local tx = impactPos.X + math.cos(ang) * dist
			local tz = impactPos.Z + math.sin(ang) * dist
			if isInsideMineMap(tx, tz) and not isNearCanyonRiver(tx, tz) then
				local ok, gPos, norm = raycastMineGround(tx, tz)
				if ok and math.abs(gPos.Y - impactPos.Y) <= 70 and norm.Y >= 0.55 then
					if hasSolidPad(tx, tz, math.max(32, horizRadius + 10), 34, 0.55) then
						local gapFactor = if attempt < 45 then 1.0 else 0.45
						if isSpotFree(gPos, gapFactor) then
							return gPos
						end
					end
				end
			end
		end
	end

	-- Airburst or GroundImpact fallback: drop on any solid map ground
	for attempt = 1, 90 do
		if #meteorCandidates > 0 then
			local base = meteorCandidates[rng:NextInteger(1, #meteorCandidates)]
			local jx = base.X + rng:NextNumber(-12, 12)
			local jz = base.Z + rng:NextNumber(-12, 12)
			local ok, gPos, norm = raycastMineGround(jx, jz)
			if ok and gPos.Y >= 8 and gPos.Y <= 380 and norm.Y >= 0.72 then
				if hasSolidPad(jx, jz, math.max(38, horizRadius + 12), 40, 0.6) then
					local gapFactor = if attempt < 60 then 1.0 else 0.45
					if isSpotFree(gPos, gapFactor) then
						return gPos
					end
				end
			end
		end
	end

	local fallback = Vector3.new(PIT_CENTER.X, PLAZA_CENTER.Y + 20, PIT_CENTER.Y + 290)
	local foundSafeFallback = false
	for _, cand in ipairs(meteorCandidates) do
		local distPlaza = Vector2.new(cand.X - PLAZA_CENTER.X, cand.Z - PLAZA_CENTER.Z).Magnitude
		local distCrater = if outcome == "GroundImpact"
			then Vector2.new(cand.X - impactPos.X, cand.Z - impactPos.Z).Magnitude
			else 9999
		if distPlaza >= minPlazaDist and distCrater >= (155 + horizRadius) then
			fallback = cand
			foundSafeFallback = true
			break
		end
	end
	if not foundSafeFallback and #meteorCandidates > 0 then
		fallback = meteorCandidates[rng:NextInteger(1, #meteorCandidates)]
	end
	local ok, gPos = raycastMineGround(fallback.X, fallback.Z)
	return if ok then gPos else fallback
end

local function pickOreForVolumeRatio(ratio: number): (string, string, Color3)
	-- Larger chunks bias slightly toward rarer ores, while keeping full variety
	local minIdx = if ratio >= 0.22 then 3 elseif ratio >= 0.10 then 2 else 1
	local totalW = 0
	for i = minIdx, #ORE_TIERS do
		totalW += ORE_TIERS[i].Weight
	end
	local roll = rng:NextNumber(0, totalW)
	local acc = 0
	for i = minIdx, #ORE_TIERS do
		local tier = ORE_TIERS[i]
		acc += tier.Weight
		if roll <= acc then
			return tier.OreId, tier.Name, tier.Color
		end
	end
	local last = ORE_TIERS[#ORE_TIERS]
	return last.OreId, last.Name, last.Color
end

local function splitMoonIntoMeteorites(
	outcome: "GroundImpact" | "Airburst",
	explosionPos: Vector3,
	impactGroundPos: Vector3,
	craterRadius: number
): ("ManySmall" | "FewLarge" | "Mixed", { MeteoriteSpawnSpec })
	measureTemplates()

	local modeRoll = rng:NextInteger(1, 100)
	-- Keep FewLarge rare (10%) and favor smaller/medium fragments
	local splitMode: "ManySmall" | "FewLarge" | "Mixed" = if modeRoll <= 10
		then "FewLarge"
		elseif modeRoll <= 55 then "Mixed"
		else "ManySmall"

	local count = if splitMode == "ManySmall"
		then rng:NextInteger(7, 11)
		elseif splitMode == "FewLarge" then rng:NextInteger(3, 4)
		else rng:NextInteger(5, 8)

	local weights: { number } = {}
	local weightSum = 0
	for i = 1, count do
		local w = if splitMode == "ManySmall"
			then rng:NextNumber(0.65, 1.30)
			elseif splitMode == "FewLarge" then rng:NextNumber(0.80, 1.20)
			else (if i == 1 then rng:NextNumber(1.65, 2.25) else rng:NextNumber(0.55, 1.05))
		weights[i] = w
		weightSum += w
	end

	-- Shuffle template order so all 5 distinct meteorite models are represented naturally
	local templatePool: { string } = {}
	while #templatePool < count do
		local batch = table.clone(METEOR_NAMES)
		for i = #batch, 2, -1 do
			local j = rng:NextInteger(1, i)
			batch[i], batch[j] = batch[j], batch[i]
		end
		for _, name in ipairs(batch) do
			table.insert(templatePool, name)
			if #templatePool >= count then
				break
			end
		end
	end

	local assetsFolder = getAssetsFolder()
	local specs: { MeteoriteSpawnSpec } = {}
	local placedSpots: { { Pos: Vector3, Radius: number } } = {}

	for i = 1, count do
		local tName = templatePool[i]
		local baseSize = cachedMetSizes[tName] or Vector3.new(45, 40, 40)
		local baseVol = cachedMetVolumes[tName] or ((math.pi / 6) * baseSize.X * baseSize.Y * baseSize.Z)
		local ratio = weights[i] / weightSum
		local targetVol = cachedMoonVolume * EJECT_VOLUME_FRACTION * ratio
		local scale = (targetVol / math.max(1, baseVol)) ^ (1 / 3)
		local scaledSize = baseSize * scale
		local horizRadius = math.max(scaledSize.X, scaledSize.Z) * 0.48
		local landingPos = pickMeteoriteLandingPoint(outcome, impactGroundPos, craterRadius, horizRadius, placedSpots)
		table.insert(placedSpots, { Pos = landingPos, Radius = horizRadius })

		local tiltCF = CFrame.Angles(math.rad(rng:NextNumber(-16, 16)), rng:NextNumber(0, math.pi * 2), math.rad(rng:NextNumber(-16, 16)))
		local finalCF = CFrame.new(landingPos.X, landingPos.Y + scaledSize.Y * 0.34, landingPos.Z) * tiltCF
		local tmpl = if assetsFolder then assetsFolder:FindFirstChild(tName) else nil
		if tmpl and tmpl:IsA("Model") then
			local probe = tmpl:Clone()
			probe:ScaleTo(math.max(0.05, probe:GetScale() * scale))
			local curCF, curSize = probe:GetBoundingBox()
			local embedY = landingPos.Y + curSize.Y * 0.34
			local targetCF = CFrame.new(landingPos.X, embedY, landingPos.Z) * tiltCF
			local deltaCF = targetCF * curCF:Inverse()
			finalCF = deltaCF * probe:GetPivot()
			probe:Destroy()
		end

		local oreId, oreName, oreColor = pickOreForVolumeRatio(ratio)
		local maxHP = math.max(250, math.round(9000 * ratio))
		local distXZ = Vector2.new(landingPos.X - explosionPos.X, landingPos.Z - explosionPos.Z).Magnitude
		local flightDur = math.clamp(2.8 + distXZ / 135 + rng:NextNumber(-0.25, 0.3), 2.8, 5.4)

		table.insert(specs, {
			Id = string.format("Met_%d_%d", currentState.EventId, i),
			NodeName = "MeteoriteNode_" .. tostring(i),
			TemplateName = tName,
			Scale = scale,
			Volume = targetVol,
			VolumeRatio = ratio,
			StartPos = explosionPos + Vector3.new(rng:NextNumber(-14, 14), rng:NextNumber(4, 18), rng:NextNumber(-14, 14)),
			LandingPos = landingPos,
			FinalCFrame = finalCF,
			FlightDuration = flightDur,
			HorizRadius = horizRadius,
			Height = scaledSize.Y,
			MaxHP = maxHP,
			CurrentHP = maxHP,
			OreId = oreId,
			OreName = oreName,
			OreColor = oreColor,
		})
	end

	return splitMode, specs
end

local SAFE_ZONE_LIGHT_NAME = "MineSafeZoneLightRing"

local function clearSafeZoneVisuals()
	local folder = Workspace:FindFirstChild(SAFE_ZONE_LIGHT_NAME)
	if folder then
		folder:Destroy()
	end
	local mineZones = Workspace:FindFirstChild("MineZones")
	local barrier = if mineZones then mineZones:FindFirstChild("MineSpawnBarrier") else nil
	if barrier then
		barrier:Destroy()
	end
end

function MineMoonEvent.SetBarrierLocked(_locked: boolean)
	currentState.BarrierLocked = false
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Parent == Players and p:GetAttribute("MineCutsceneActive") == true then
			p:SetAttribute("MineCutsceneActive", false)
		end
	end
	clearSafeZoneVisuals()
end

function MineMoonEvent.IsSpawnZoneLocked(): boolean
	return currentState.BarrierLocked
end

function MineMoonEvent.IsPlayerOnMars(player: Player): boolean
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root then
		return false
	end
	local p = root.Position
	return p.X >= MINE_MIN_X and p.X <= MINE_MAX_X
		and p.Z >= MINE_MIN_Z and p.Z <= MINE_MAX_Z
		and p.Y >= MINE_MIN_Y and p.Y <= MINE_MAX_Y
end

local function getPlayersOnMars(): { Player }
	local list: { Player } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Parent == Players and MineMoonEvent.IsPlayerOnMars(player) then
			table.insert(list, player)
		end
	end
	return list
end

-- The quarry is voxel terrain, so the impact hole is carved straight into it: bowl, ejecta
-- lip and floor rubble are all real terrain voxels, same material as the map.
-- The pre-carve voxel grid is snapshotted so the event can hand the ground back untouched.
local TERRAIN_RESOLUTION = 4
local activeTerrainCarve: { region: Region3, materials: any, occupancies: any }? = nil

local function restoreTerrainCarve()
	local carve = activeTerrainCarve
	if not carve then
		return
	end
	activeTerrainCarve = nil
	pcall(function()
		Workspace.Terrain:WriteVoxels(carve.region, TERRAIN_RESOLUTION, carve.materials, carve.occupancies)
	end)
end

-- The crater claims its footprint: map props that would poke through the bowl are parked
-- out of the world while the crater exists, then handed back untouched.
local hiddenCraterProps: { [BasePart]: Instance? }? = nil
local hiddenPropsHost: Folder? = nil

local function restoreCraterProps()
	local hidden = hiddenCraterProps
	if not hidden then
		return
	end
	local host = hiddenPropsHost
	hiddenCraterProps = nil
	hiddenPropsHost = nil
	for part, parent in pairs(hidden) do
		if part.Parent == host and parent and parent.Parent then
			part.Parent = parent
		end
	end
	if host then
		host:Destroy()
	end
end

local function claimCraterArea(center: Vector3, craterRadius: number, depth: number, rimTopY: number)
	restoreCraterProps()
	local map = Workspace:FindFirstChild(MINE_MAP_NAME)
	if not map then
		return
	end
	local sea = map:FindFirstChild("Sea")
	local host = Instance.new("Folder")
	host.Name = "MineCraterHiddenProps"
	host.Parent = ServerStorage
	local hidden: { [BasePart]: Instance? } = {}
	local topY = math.max(rimTopY, center.Y) + 40
	local bottomY = center.Y - depth - 10
	for _, inst in ipairs(map:GetDescendants()) do
		if inst:IsA("BasePart") and not (sea and inst:IsDescendantOf(sea)) then
			local cf = inst.CFrame
			local half = inst.Size * 0.5
			local rel = cf:PointToObjectSpace(center)
			local closest = cf:PointToWorldSpace(Vector3.new(
				math.clamp(rel.X, -half.X, half.X),
				0,
				math.clamp(rel.Z, -half.Z, half.Z)
			))
			local horiz = Vector2.new(closest.X - center.X, closest.Z - center.Z).Magnitude
			local extY = math.abs(cf.RightVector.Y) * half.X
				+ math.abs(cf.UpVector.Y) * half.Y
				+ math.abs(cf.LookVector.Y) * half.Z
			local partTop = cf.Position.Y + extY
			local partBottom = cf.Position.Y - extY
			if horiz <= craterRadius + 10 and partBottom <= topY and partTop >= bottomY then
				hidden[inst] = inst.Parent
				inst.Parent = host
			end
		end
	end

	if next(hidden) then
		hiddenCraterProps = hidden
		hiddenPropsHost = host
	else
		host:Destroy()
	end
end

local function terrainUndersideY(x: number, z: number): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, -400, z), Vector3.new(0, 1200, 0), params)
	return if hit then hit.Position.Y else nil
end

local function buildPhysicalCrater(centerPos: Vector3, craterRadius: number, craterDepth: number, eventId: number)
	restoreTerrainCarve()
	local activeFolder = ensureActiveFolder()
	local old = activeFolder:FindFirstChild("MineEventCrater")
	if old then
		old:Destroy()
	end

	local terrain = Workspace.Terrain
	local _, groundPos = raycastMineGround(centerPos.X, centerPos.Z)
	local center = Vector3.new(centerPos.X, groundPos.Y, centerPos.Z)

	-- the quarry body is only ~23-45 studs thick; keep at least 10 studs of rock under the bowl
	local underside = terrainUndersideY(center.X, center.Z)
	local thickness = if underside then math.max(6, center.Y - underside) else math.huge
	-- ...and the island sits over a flat glass sea plane at y = -1.8, so stop the bowl above it
	local depth = math.max(6, math.min(craterDepth, thickness - 10, center.Y - 3))

	local rimMax = -math.huge
	for i = 0, 7 do
		local a = i * math.pi * 0.25
		local ok, rimPos = raycastMineGround(center.X + math.cos(a) * craterRadius, center.Z + math.sin(a) * craterRadius)
		if ok then
			rimMax = math.max(rimMax, rimPos.Y)
		end
	end
	if rimMax == -math.huge then
		rimMax = center.Y
	end

	local pad = 28
	local x0 = math.floor((center.X - craterRadius - pad) / TERRAIN_RESOLUTION) * TERRAIN_RESOLUTION
	local x1 = math.ceil((center.X + craterRadius + pad) / TERRAIN_RESOLUTION) * TERRAIN_RESOLUTION
	local z0 = math.floor((center.Z - craterRadius - pad) / TERRAIN_RESOLUTION) * TERRAIN_RESOLUTION
	local z1 = math.ceil((center.Z + craterRadius + pad) / TERRAIN_RESOLUTION) * TERRAIN_RESOLUTION
	local y0 = math.floor((center.Y - depth - 14) / TERRAIN_RESOLUTION) * TERRAIN_RESOLUTION
	local y1 = math.ceil((rimMax + pad) / TERRAIN_RESOLUTION) * TERRAIN_RESOLUTION
	local region = Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1))
	local materials, occupancies = terrain:ReadVoxels(region, TERRAIN_RESOLUTION)
	activeTerrainCarve = { region = region, materials = materials, occupancies = occupancies }

	claimCraterArea(center, craterRadius, depth, rimMax)

	-- Carve the bowl column by column: every column loses at most `depth` studs measured
	-- from its own surface, so an impact next to a cliff can never hollow the cliff out.
	-- (A single FillBall ball reached ~157 studs up into the walls beside the bowl.)
	local carveMats, carveOcc = terrain:ReadVoxels(region, TERRAIN_RESOLUTION)
	local nx, ny, nz = #carveMats, #carveMats[1], #carveMats[1][1]
	local corner = region.CFrame.Position - region.Size * 0.5
	-- Freshly cut walls are the map's deep Slate, which reads like a water pool under the
	-- sky. Paint the exposed bowl as dark impact basalt, but only inside an irregular
	-- outline: ReplaceMaterial over the whole square region left a square scorch mark.
	local scorchPhases = { rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, math.pi * 2), rng:NextNumber(0, math.pi * 2) }
	local scorchTop = rimMax + 2
	local scorchBottom = center.Y - depth - 20
	local outer2 = (craterRadius * 1.25) ^ 2
	for ix = 1, nx do
		local dx = corner.X + (ix - 0.5) * TERRAIN_RESOLUTION - center.X
		for iz = 1, nz do
			local dz = corner.Z + (iz - 0.5) * TERRAIN_RESOLUTION - center.Z
			local horiz2 = dx * dx + dz * dz
			if horiz2 <= outer2 then
				local angle = math.atan2(dz, dx)
				local limit = craterRadius * (1
					+ 0.10 * math.sin(angle * 3 + scorchPhases[1])
					+ 0.07 * math.sin(angle * 5 + scorchPhases[2])
					+ 0.04 * math.sin(angle * 7 + scorchPhases[3]))
				local inside = horiz2 <= limit * limit
				local topIy: number? = nil
				for iy = ny, 1, -1 do
					if carveOcc[ix][iy][iz] > 0.02 then
						topIy = iy
						break
					end
				end
				-- still solid at the region roof: a wall taller than the rim, leave it alone
				if inside and topIy and topIy < ny then
					local topY = corner.Y + (topIy - 0.5) * TERRAIN_RESOLUTION
					local bowl = depth * (1 - math.clamp(horiz2 / (craterRadius * craterRadius), 0, 1))
					-- one flat bowl bottom: a column that already sits in a dip must not dig deeper than the center
					local floorY = math.max(topY - bowl, center.Y - depth)
					for iy = topIy, 1, -1 do
						local vy = corner.Y + (iy - 0.5) * TERRAIN_RESOLUTION
						if vy <= floorY then
							break
						end
						if carveOcc[ix][iy][iz] > 0.02 then
							carveMats[ix][iy][iz] = Enum.Material.Air
							carveOcc[ix][iy][iz] = 0
						end
					end
				end
				if inside then
					for iy = 1, topIy or ny do
						local vy = corner.Y + (iy - 0.5) * TERRAIN_RESOLUTION
						if vy > scorchTop then
							break
						end
						if vy >= scorchBottom and carveOcc[ix][iy][iz] > 0.02 then
							local mat = carveMats[ix][iy][iz]
							if mat == Enum.Material.Slate or mat == Enum.Material.Rock then
								carveMats[ix][iy][iz] = Enum.Material.Basalt
							end
						end
					end
				end
			end
		end
	end
	terrain:WriteVoxels(region, TERRAIN_RESOLUTION, carveMats, carveOcc)

	-- terrain writes land a frame later; raycast once they are in so props sit on the new floor
	task.wait()
	-- the mine emptied during the carve: hand the ground back instead of painting a crater
	if currentState.EventId ~= eventId or currentState.Phase ~= "Cutscene" then
		restoreTerrainCarve()
		restoreCraterProps()
		return
	end

	-- Ejecta lip: basalt clumps thrown out past the rim
	for i = 1, 15 do
		local a = (i / 15) * math.pi * 2 + rng:NextNumber(-0.12, 0.12)
		local dist = craterRadius * rng:NextNumber(0.88, 1.14)
		local ok, rimPos = raycastMineGround(center.X + math.cos(a) * dist, center.Z + math.sin(a) * dist)
		if ok then
			local r = rng:NextNumber(3.5, 9)
			terrain:FillBall(Vector3.new(rimPos.X, rimPos.Y + r * 0.15, rimPos.Z), r, Enum.Material.Basalt)
		end
	end

	-- Broken rock left on the bowl floor
	for i = 1, 7 do
		local d = craterRadius * rng:NextNumber(0.18, 0.6)
		local a = rng:NextNumber(0, math.pi * 2)
		local rx, rz = center.X + math.cos(a) * d, center.Z + math.sin(a) * d
		local ok, floorPos = raycastMineGround(rx, rz)
		if ok then
			local r = rng:NextNumber(2.5, 5.5)
			terrain:FillBall(Vector3.new(rx, floorPos.Y + r * 0.15, rz), r, Enum.Material.Basalt)
		end
	end

	local crater = Instance.new("Model")
	crater.Name = "MineEventCrater"

	for i = 1, 6 do
		local d = craterRadius * rng:NextNumber(0.12, 0.55)
		local a = rng:NextNumber(0, math.pi * 2)
		local ex, ez = center.X + math.cos(a) * d, center.Z + math.sin(a) * d
		local ok, floorPos = raycastMineGround(ex, ez)
		local ember = Instance.new("Part")
		ember.Name = "CraterEmber"
		ember.Shape = Enum.PartType.Cylinder
		ember.Size = Vector3.new(0.4, rng:NextNumber(2.5, 7), rng:NextNumber(2.5, 7))
		if ok then
			ember.CFrame = CFrame.new(ex, floorPos.Y + 0.35, ez)
				* CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), math.rad(90))
			ember.Color = Color3.fromRGB(255, 112, 34)
			ember.Material = Enum.Material.Neon
			ember.Anchored = true
			ember.CanCollide = false
			ember.CanQuery = false
			ember.CanTouch = false
			ember.CastShadow = false
			ember.Parent = crater
		end
	end

	local okGlow, glowFloor = raycastMineGround(center.X, center.Z)
	if okGlow then
		local glowHost = Instance.new("Part")
		glowHost.Name = "CraterGlow"
		glowHost.Size = Vector3.new(2, 2, 2)
		glowHost.Transparency = 1
		glowHost.Anchored = true
		glowHost.CanCollide = false
		glowHost.CanQuery = false
		glowHost.CanTouch = false
		glowHost.CastShadow = false
		glowHost.CFrame = CFrame.new(center.X, glowFloor.Y + 6, center.Z)
		glowHost.Parent = crater

		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 116, 38)
		light.Brightness = 2.2
		light.Range = craterRadius * 0.9
		light.Shadows = false
		light.Parent = glowHost
	end

	crater.Parent = activeFolder
end

local function createMeteoriteBillboard(hostPart: BasePart, spec: MeteoriteSpawnSpec): (Frame, TextLabel)
	local bb = Instance.new("BillboardGui")
	bb.Name = "MeteoriteInfo"
	bb.Size = UDim2.fromOffset(148, 44)
	bb.StudsOffset = Vector3.new(0, spec.Height * 0.55 + 4.5, 0)
	bb.MaxDistance = 95
	bb.AlwaysOnTop = false
	bb.Adornee = hostPart
	bb.Parent = hostPart

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
	bg.BackgroundTransparency = 0.22
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = spec.OreColor
	stroke.Thickness = 1.6
	stroke.Parent = bg

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -12, 0, 22)
	title.Position = UDim2.fromOffset(6, 3)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.TextColor3 = spec.OreColor
	title.Text = string.upper(spec.OreName)
	title.Parent = bg

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.new(1, -14, 0, 12)
	barBg.Position = UDim2.new(0, 7, 0, 27)
	barBg.BackgroundColor3 = Color3.fromRGB(32, 36, 48)
	barBg.BorderSizePixel = 0
	barBg.Parent = bg

	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(0, 4)
	barCorner.Parent = barBg

	local hpFill = Instance.new("Frame")
	hpFill.Name = "HPFill"
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = spec.OreColor
	hpFill.BorderSizePixel = 0
	hpFill.Parent = barBg

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 4)
	fillCorner.Parent = hpFill

	local hpLbl = Instance.new("TextLabel")
	hpLbl.Size = UDim2.fromScale(1, 1)
	hpLbl.BackgroundTransparency = 1
	hpLbl.Font = Enum.Font.GothamBold
	hpLbl.TextSize = 11
	hpLbl.TextColor3 = Color3.new(1, 1, 1)
	hpLbl.Text = string.format("%d / %d", spec.CurrentHP, spec.MaxHP)
	hpLbl.ZIndex = 2
	hpLbl.Parent = barBg

	local hint = Instance.new("TextLabel")
	hint.Size = UDim2.new(1, -12, 0, 14)
	hint.Position = UDim2.new(0, 6, 0, 40)
	hint.BackgroundTransparency = 1
	hint.Font = Enum.Font.Gotham
	hint.TextSize = 10
	hint.TextColor3 = Color3.fromRGB(208, 218, 236)
	hint.Text = "Walk close for Squad to mine"
	hint.Parent = bg

	return hpFill, hpLbl
end

local function ensureMeteoritesFolder(): Folder
	local activeFolder = ensureActiveFolder()
	local existing = activeFolder:FindFirstChild("Meteorites")
	if existing and existing:IsA("Folder") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local metFolder = Instance.new("Folder")
	metFolder.Name = "Meteorites"
	metFolder.Parent = activeFolder
	return metFolder
end

local function spawnSinglePhysicalMeteorite(metFolder: Folder, spec: MeteoriteSpawnSpec)
	if spec.Model and spec.Model.Parent then
		return
	end
	local assetsFolder = getAssetsFolder()
	if not assetsFolder then
		return
	end
	local template = assetsFolder:FindFirstChild(spec.TemplateName)
	if not template or not template:IsA("Model") then
		return
	end

	local clone = template:Clone()
	clone.Name = spec.NodeName
	clone:ScaleTo(math.max(0.05, clone:GetScale() * spec.Scale))
	clone:PivotTo(spec.FinalCFrame)

	local mainMesh: BasePart? = nil
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = true
			d.CanQuery = true
			if not mainMesh then
				mainMesh = d
			end
		end
	end
	if mainMesh then
		clone.PrimaryPart = mainMesh
	end

	clone:SetAttribute("MeteoriteId", spec.Id)
	clone:SetAttribute("OreId", spec.OreId)
	clone:SetAttribute("OreColor", spec.OreColor)
	clone:SetAttribute("HorizRadius", spec.HorizRadius)
	clone:SetAttribute("CurrentHP", spec.CurrentHP)
	clone:SetAttribute("MaxHP", spec.MaxHP)

	if mainMesh then
		local light = Instance.new("PointLight")
		light.Color = spec.OreColor
		light.Brightness = 1.6
		light.Range = math.clamp(spec.HorizRadius * 1.4, 18, 45)
		light.Parent = mainMesh

		local hpFill, hpLbl = createMeteoriteBillboard(mainMesh, spec)
		spec.HPFill = hpFill
		spec.HPLabel = hpLbl
	end

	clone.Parent = metFolder
	spec.Model = clone
	currentState.Meteorites[spec.Id] = spec
end

local function clearActiveEventWorld()
	restoreTerrainCarve()
	restoreCraterProps()
	local activeFolder = Workspace:FindFirstChild("MineEventActive")
	if activeFolder then
		activeFolder:ClearAllChildren()
	end
	table.clear(currentState.Meteorites)
	table.clear(currentState.MeteoriteList)
	table.clear(currentState.SyncedPlayers)
	-- the event id moves on, so coroutines still waiting on the old impact bail out
	eventNonce += 1
	currentState.EventId = eventNonce
	MineMoonEvent.SetBarrierLocked(false)
	currentState.Phase = "Idle"
end

local function isLineClearOfMine(fromPos: Vector3, toPos: Vector3): boolean
	local includeList: { Instance } = { Workspace.Terrain }
	local mineMap = Workspace:FindFirstChild(MINE_MAP_NAME)
	if mineMap then
		table.insert(includeList, mineMap)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = includeList
	local dir = toPos - fromPos
	if dir.Magnitude < 2 then
		return true
	end
	local hit = Workspace:Raycast(fromPos, dir.Unit * (dir.Magnitude - 4), params)
	return hit == nil
end

local function pickSharedCameraVantage(startPos: Vector3, targetPos: Vector3, groundFocus: Vector3): (Vector3, Vector3)
	local flatPath = Vector3.new(targetPos.X - startPos.X, 0, targetPos.Z - startPos.Z)
	local pathDir = if flatPath.Magnitude > 1 then flatPath.Unit else Vector3.new(0, 0, 1)
	local perpDir = Vector3.new(-pathDir.Z, 0, pathDir.X)
	local midMoonPos = startPos:Lerp(targetPos, 0.5)

	local candidates: { Vector3 } = {}
	for _, side in ipairs({ 1, -1 }) do
		-- Wide 3/4 side profile shows Moon + long tapered fire tail + trailing smoke plume clearly
		local dirProfile = (perpDir * side - pathDir * 0.16).Unit
		table.insert(candidates, groundFocus + dirProfile * 340 + Vector3.new(0, 155, 0))
		table.insert(candidates, groundFocus + dirProfile * 280 + Vector3.new(0, 165, 0))
		local dirDiag = (perpDir * side - pathDir * 0.36).Unit
		table.insert(candidates, groundFocus + dirDiag * 310 + Vector3.new(0, 160, 0))
	end
	for angStep = 0, 7 do
		local a = angStep * (math.pi * 0.25)
		table.insert(candidates, groundFocus + Vector3.new(math.cos(a) * 265, 175, math.sin(a) * 265))
	end
	-- Guaranteed high overlook straight over the impact point
	table.insert(candidates, groundFocus + Vector3.new(0, 300, 0))

	local aimTarget = targetPos + Vector3.new(0, 22, 0)
	local function isSafeCameraVantage(pt: Vector3): boolean
		if not isInsideMineMap(pt.X, pt.Z) or isNearCanyonRiver(pt.X, pt.Z) then
			return false
		end
		local okFloor, floorPos = raycastMineGround(pt.X, pt.Z)
		if not okFloor or pt.Y < floorPos.Y + 45 then
			return false
		end
		return isLineClearOfMine(pt, aimTarget)
			and isLineClearOfMine(aimTarget, pt)
			and isLineClearOfMine(pt, midMoonPos)
	end

	local chosenWatch = groundFocus + Vector3.new(0, 300, 0)
	for _, cand in ipairs(candidates) do
		if isSafeCameraVantage(cand) then
			chosenWatch = cand
			break
		end
	end

	local away = Vector3.new(chosenWatch.X - groundFocus.X, 0, chosenWatch.Z - groundFocus.Z)
	local awayDir = if away.Magnitude > 1 then away.Unit else Vector3.new(0, 0, -1)
	local chosenWide = Vector3.new(
		groundFocus.X + awayDir.X * (away.Magnitude + 75),
		math.max(chosenWatch.Y + 65, groundFocus.Y + 205),
		groundFocus.Z + awayDir.Z * (away.Magnitude + 75)
	)
	local rel = chosenWide - groundFocus
	local panYaw = math.rad(14)
	local pannedEnd = groundFocus + Vector3.new(rel.X * math.cos(panYaw) - rel.Z * math.sin(panYaw), rel.Y, rel.X * math.sin(panYaw) + rel.Z * math.cos(panYaw))
	if not isSafeCameraVantage(chosenWide) or not isSafeCameraVantage(pannedEnd) then
		chosenWide = Vector3.new(chosenWatch.X, chosenWatch.Y + 75, chosenWatch.Z)
	end
	return chosenWatch, chosenWide
end

local function buildClientEventPayload(phase: string, extra: { [string]: any }?): { [string]: any }
	local metPayload = {}
	for _, spec in ipairs(currentState.MeteoriteList) do
		table.insert(metPayload, {
			Id = spec.Id,
			NodeName = spec.NodeName,
			TemplateName = spec.TemplateName,
			Scale = spec.Scale,
			StartPos = spec.StartPos,
			LandingPos = spec.LandingPos,
			FinalCFrame = spec.FinalCFrame,
			FlightDuration = spec.FlightDuration,
			HorizRadius = spec.HorizRadius,
			OreColor = spec.OreColor,
		})
	end

	local out: { [string]: any } = {
		Phase = phase,
		EventId = currentState.EventId,
		Seed = currentState.Seed,
		Outcome = currentState.Outcome,
		SplitMode = currentState.SplitMode,
		StartPos = currentState.StartPos,
		TargetPos = currentState.TargetPos,
		GroundY = currentState.GroundY,
		FallDuration = currentState.FallDuration,
		ScatterDuration = currentState.ScatterDuration,
		TotalDuration = currentState.TotalDuration,
		CamWatchPos = currentState.CamWatchPos,
		CamWidePos = currentState.CamWidePos,
		MoonDiameter = currentState.MoonDiameter,
		CraterRadius = currentState.CraterRadius,
		CraterDepth = currentState.CraterDepth,
		BarrierLocked = currentState.BarrierLocked,
		PlazaCenter = PLAZA_CENTER,
		PlazaRadius = PLAZA_RADIUS,
		Meteorites = metPayload,
	}
	if extra then
		for k, v in pairs(extra) do
			out[k] = v
		end
	end
	return out
end

local function fireToPlayersOnMars(payload: { [string]: any })
	local ev = mineMeteorRemote
	if not ev then
		return
	end
	for _, player in ipairs(getPlayersOnMars()) do
		currentState.SyncedPlayers[player] = currentState.EventId
		ev:FireClient(player, payload)
	end
end

-- forcedCenter is a QA hook: it pins the impact spot so a cliff-side bowl can be checked on demand
function MineMoonEvent.TriggerEvent(forcedOutcome: ("GroundImpact" | "Airburst")?, forcedCenter: Vector3?)
	if currentState.Phase == "Cutscene" and not forcedOutcome then
		return
	end
	measureTemplates()
	clearActiveEventWorld()

	eventNonce += 1
	local thisEventId = eventNonce
	local moonRadius = cachedMoonDiameter * 0.5
	local craterRadius = moonRadius * 1.5
	-- real impact craters are shallow bowls: ~0.3 of the rim radius, capped by terrain thickness in buildPhysicalCrater
	local craterDepth = math.clamp(craterRadius * 0.32, 12, 68)

	local outcome: "GroundImpact" | "Airburst" = if forcedOutcome
		then forcedOutcome
		elseif rng:NextNumber() < 0.5 then "GroundImpact"
		else "Airburst"
	local groundFocus = forcedCenter or pickValidCraterCenter(craterRadius)
	local targetPos = if outcome == "GroundImpact"
		then groundFocus
		else Vector3.new(groundFocus.X, groundFocus.Y + rng:NextNumber(205, 275), groundFocus.Z)

	local approachYaw = rng:NextNumber(0, math.pi * 2)
	local horizDist = rng:NextNumber(420, 520)
	local startPos = targetPos + Vector3.new(math.cos(approachYaw) * horizDist, 560, math.sin(approachYaw) * horizDist)
	local fallDuration = if outcome == "GroundImpact" then 10.0 else 9.2
	local camWatch, camWide = pickSharedCameraVantage(startPos, targetPos, groundFocus)

	currentState.Phase = "Cutscene"
	currentState.EventId = thisEventId
	currentState.Seed = rng:NextInteger(1, 999999)
	currentState.Outcome = outcome
	currentState.StartPos = startPos
	currentState.TargetPos = targetPos
	currentState.GroundY = groundFocus.Y
	currentState.FallDuration = fallDuration
	currentState.TotalDuration = TOTAL_CUTSCENE_DURATION
	currentState.CamWatchPos = camWatch
	currentState.CamWidePos = camWide
	currentState.MoonDiameter = cachedMoonDiameter
	currentState.MoonVolume = cachedMoonVolume
	currentState.CraterRadius = craterRadius
	currentState.CraterDepth = craterDepth
	currentState.StartedClock = os.clock()
	MineMoonEvent.SetBarrierLocked(false)

	local splitMode, metSpecs = splitMoonIntoMeteorites(outcome, targetPos, groundFocus, craterRadius)
	currentState.SplitMode = splitMode
	currentState.MeteoriteList = metSpecs

	local maxFlight = 4.2
	for _, spec in ipairs(metSpecs) do
		maxFlight = math.max(maxFlight, spec.FlightDuration)
	end
	currentState.ScatterDuration = maxFlight

	fireToPlayersOnMars(buildClientEventPayload("StartCutscene"))

	task.spawn(function()
		task.wait(fallDuration)
		if currentState.EventId ~= thisEventId or currentState.Phase ~= "Cutscene" then
			return
		end

		if outcome == "GroundImpact" then
			buildPhysicalCrater(targetPos, craterRadius, craterDepth, thisEventId)
		end

		-- Spawn each physical meteorite at the exact moment its ballistic flight finishes (zero gap)
		local metFolder = ensureMeteoritesFolder()
		for _, spec in ipairs(currentState.MeteoriteList) do
			task.delay(spec.FlightDuration, function()
				if currentState.EventId ~= thisEventId or (currentState.Phase ~= "Cutscene" and currentState.Phase ~= "Active") then
					return
				end
				spawnSinglePhysicalMeteorite(metFolder, spec)
			end)
		end

		local postImpactWait = math.max(maxFlight + 1.0, TOTAL_CUTSCENE_DURATION - fallDuration)
		task.wait(postImpactWait)
		if currentState.EventId ~= thisEventId or currentState.Phase ~= "Cutscene" then
			return
		end

		-- Safety sweep in case any meteorite missed its timer
		for _, spec in ipairs(currentState.MeteoriteList) do
			spawnSinglePhysicalMeteorite(metFolder, spec)
		end
		currentState.Phase = "Active"
		MineMoonEvent.SetBarrierLocked(false)
		fireToPlayersOnMars(buildClientEventPayload("UnlockZone"))
	end)
end

function MineMoonEvent.NotifyPlayerEnteredMars(player: Player)
	if currentState.Phase == "Idle" then
		-- the Start loop arms the fall a few seconds later so arrivals see a clean map
		return
	end

	if mineMeteorRemote and player.Parent == Players then
		currentState.SyncedPlayers[player] = currentState.EventId
		mineMeteorRemote:FireClient(player, buildClientEventPayload("SyncState", {
			Elapsed = os.clock() - currentState.StartedClock,
		}))
	end
end

function MineMoonEvent.GetNearestActiveMeteorite(pos: Vector3, maxSurfaceDistance: number): MeteoriteSpawnSpec?
	if currentState.Phase ~= "Active" then
		return nil
	end
	local best: MeteoriteSpawnSpec? = nil
	local bestDist = maxSurfaceDistance
	for _, spec in pairs(currentState.Meteorites) do
		if spec.CurrentHP > 0 and spec.Model and spec.Model.Parent then
			local centerDist = (spec.LandingPos - pos).Magnitude
			local surfaceDist = math.max(0, centerDist - spec.HorizRadius)
			if surfaceDist <= bestDist then
				bestDist = surfaceDist
				best = spec
			end
		end
	end
	return best
end

function MineMoonEvent.GetMeteoriteById(metId: string): MeteoriteSpawnSpec?
	return currentState.Meteorites[metId]
end

function MineMoonEvent.ApplyMeteoriteMiningHit(
	player: Player,
	metId: string,
	damage: number
): (boolean, Vector3, boolean)
	local spec = currentState.Meteorites[metId]
	if not spec or spec.CurrentHP <= 0 or currentState.Phase ~= "Active" then
		return false, Vector3.zero, false
	end

	local reg = registry
	local appliedDmg = math.max(1, math.floor(damage + 0.5))
	spec.CurrentHP = math.max(0, spec.CurrentHP - appliedDmg)
	local broken = spec.CurrentHP <= 0

	if spec.Model then
		spec.Model:SetAttribute("CurrentHP", spec.CurrentHP)
	end
	if spec.HPFill then
		spec.HPFill.Size = UDim2.fromScale(math.clamp(spec.CurrentHP / math.max(1, spec.MaxHP), 0, 1), 1)
	end
	if spec.HPLabel then
		spec.HPLabel.Text = string.format("%d / %d", spec.CurrentHP, spec.MaxHP)
	end

	if reg then
		local profile = reg.ProfileManager.GetProfileData(player)
		local luckyBonus = if profile and profile.OwnedGamepasses and profile.OwnedGamepasses.GP_LuckyMiner == true then 2 else 1
		local orePerHit = (if broken then 6 else 1) * luckyBonus
		local coinBonus = (if broken then math.max(150, math.round(1400 * spec.VolumeRatio)) else 18) * luckyBonus
		reg.ProfileManager.AddMaterial(player, spec.OreId, orePerHit)
		reg.ProfileManager.AddCurrency(player, "TowerCoin", coinBonus)
	end

	local metPos = spec.LandingPos
	if broken then
		currentState.Meteorites[metId] = nil
		if spec.Model and spec.Model.Parent then
			spec.Model:Destroy()
		end
		spec.Model = nil
		fireToPlayersOnMars({
			Phase = "MeteoriteBroken",
			MeteoriteId = metId,
			Position = metPos,
			OreId = spec.OreId,
			OreName = spec.OreName,
			OreColor = spec.OreColor,
			HorizRadius = spec.HorizRadius,
		})

		local remaining = 0
		for _ in pairs(currentState.Meteorites) do
			remaining += 1
		end
		if remaining == 0 and currentState.Phase == "Active" then
			currentState.Phase = "Cooldown"
			local thisEventId = currentState.EventId
			fireToPlayersOnMars({
				Phase = "AllCleared",
				RespawnSeconds = 10,
			})
			task.delay(10, function()
				if currentState.EventId ~= thisEventId or currentState.Phase ~= "Cooldown" then
					return
				end
				clearActiveEventWorld()
				if #getPlayersOnMars() > 0 then
					MineMoonEvent.TriggerEvent()
				end
			end)
		end
	end

	return true, metPos, broken
end

function MineMoonEvent.Init(services: Types.ServiceRegistry)
	registry = services
	mineMeteorRemote = Remotes.GetEvent(Remotes.EventNames.MineMeteorEvent)
end

function MineMoonEvent.Start()
	measureTemplates()

	local eventArmAt: number? = nil
	task.spawn(function()
		while true do
			task.wait(0.25)
			local marsPlayers = getPlayersOnMars()

			if #marsPlayers == 0 then
				eventArmAt = nil
				if currentState.Phase ~= "Idle" then
					-- empty mine: hand the quarry back untouched, even mid-cutscene
					clearActiveEventWorld()
				end
			else
				if currentState.Phase == "Idle" then
					local now = os.clock()
					if not eventArmAt then
						eventArmAt = now
						local notification = Remotes.GetEvent(Remotes.EventNames.ServerNotification)
						for _, p in ipairs(marsPlayers) do
							notification:FireClient(p, {
								Message = string.format("Moon impact in %d seconds!", math.round(EVENT_START_DELAY)),
								Kind = "Info",
							})
						end
					elseif now - eventArmAt >= EVENT_START_DELAY then
						eventArmAt = nil
						MineMoonEvent.TriggerEvent()
					end
				end
			end
		end
	end)
end

return MineMoonEvent
