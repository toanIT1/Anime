--!strict
local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyAssetIds = require(ReplicatedStorage.Shared.LobbyAssetIds) :: {
	[string]: { NumericId: number },
}

local ORIGIN = Vector3.new(360, 140, -420)
local SCALE = 1 / 0.28

local SummonSanctuaryBuilder = {}

local function prepareModel(model: Model, key: string): ()
	model:ScaleTo(SCALE)

	for _, desc in model:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = not string.find(key, "Bush", 1, true)

			if key == "Summon_Island_Base" and desc:IsA("MeshPart") then
				desc.Color = Color3.fromRGB(205, 202, 195)
				desc.DoubleSided = true
			end

			local isCrystal: boolean = string.find(desc.Name, "Crystal", 1, true) ~= nil
				and not string.find(desc.Name, "Ring", 1, true)
			local isShrineCrystal: boolean = key == "Summon_Shrine_Pavilion"
				and desc:IsA("MeshPart")
				and desc.Size.X < 25

			if isCrystal or isShrineCrystal then
				desc.Material = Enum.Material.Neon
				desc.Color = if key == "Prop_StreetLamp" or key == "Archway_Bridge_Module"
					then Color3.fromRGB(255, 215, 145)
					else Color3.fromRGB(56, 189, 248)
			elseif key == "Summon_Crystal_Pylon" and string.find(desc.Name, "Ring", 1, true) then
				desc.Material = Enum.Material.Metal
				desc.Color = Color3.fromRGB(212, 175, 106)
			end
		end
	end
end

local function loadTemplate(cache: { [string]: Model }, key: string): Model?
	local entry = LobbyAssetIds[key]
	if not entry then
		warn(`[SummonSanctuaryBuilder] Missing asset id for {key}`)
		return nil
	end

	local cached = cache[key]
	if cached then
		return cached:Clone() :: Model
	end

	local ok, loaded = pcall(function(): Instance
		return InsertService:LoadAsset(entry.NumericId)
	end)

	if not ok then
		warn(`[SummonSanctuaryBuilder] Failed to load {key}: {loaded}`)
		return nil
	end

	local model = loaded :: Instance
	if not model:IsA("Model") then
		model:Destroy()
		return nil
	end

	model.Name = key
	cache[key] = model
	return model:Clone() :: Model
end

local function raycastY(island: Model, wx: number, wz: number, fb: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { island }
	params.IgnoreWater = true

	local result = Workspace:Raycast(
		Vector3.new(wx, ORIGIN.Y + 300, wz),
		Vector3.new(0, -1000, 0),
		params
	)

	if result then
		return result.Position.Y
	end

	return fb
end

local function snap(inst: Instance, pos: Vector3, lookAt: Vector3?, sy: number?): ()
	local target = Vector3.new(pos.X, sy or pos.Y, pos.Z)
	local cf: CFrame

	if lookAt then
		local flatLook = Vector3.new(lookAt.X, target.Y, lookAt.Z)
		if (flatLook - target).Magnitude > 1e-3 then
			cf = CFrame.lookAt(target, flatLook)
		else
			cf = CFrame.new(target)
		end
	else
		cf = CFrame.new(target)
	end

	if inst:IsA("Model") then
		inst:PivotTo(cf)

		if sy ~= nil then
			local boxCf: CFrame, boxSize: Vector3 = inst:GetBoundingBox()
			local bottomY = boxCf.Position.Y - boxSize.Y * 0.5
			local dy = sy - bottomY
			if math.abs(dy) > 0.001 then
				inst:PivotTo(inst:GetPivot() + Vector3.new(0, dy, 0))
			end
		end
	elseif inst:IsA("BasePart") then
		inst.CFrame = cf
	end
end

function SummonSanctuaryBuilder.Build(forceRebuild: boolean?)
	local existing = Workspace:FindFirstChild("SummonSanctuary")
	if existing then
		if not forceRebuild then
			return
		end
		existing:Destroy()
	end

	local sanctuary = Instance.new("Model")
	sanctuary.Name = "SummonSanctuary"
	sanctuary.Parent = Workspace

	local cache: { [string]: Model } = {}

	local function spawnAsset(key: string): Model?
		local inst = loadTemplate(cache, key)
		if not inst then
			return nil
		end

		prepareModel(inst, key)
		inst.Name = key
		inst.Parent = sanctuary
		return inst
	end

	local island = spawnAsset("Summon_Island_Base")
	if not island then
		sanctuary:Destroy()
		return
	end

	island.Name = "Summon_Island_Base"
	island:PivotTo(CFrame.new(ORIGIN.X, ORIGIN.Y - 32.1, ORIGIN.Z))

	local cy = raycastY(island, ORIGIN.X, ORIGIN.Z, ORIGIN.Y - 32.1)
	local center = Vector3.new(ORIGIN.X, cy, ORIGIN.Z)

	local function placeGround(key: string, x: number, z: number, lookAt: Vector3?): Model?
		local inst = spawnAsset(key)
		if not inst then
			return nil
		end

		local wx = ORIGIN.X + x
		local wz = ORIGIN.Z + z
		local y = raycastY(island, wx, wz, cy)
		snap(inst, Vector3.new(wx, y, wz), lookAt, y)
		return inst
	end

	placeGround("Summon_Altar_Platform", 0, 0, center)
	placeGround("Summon_Shrine_Pavilion", 0, -69.6, center)

	for _, x in ipairs({ -34, 34 }) do
		for _, z in ipairs({ -34, 34 }) do
			placeGround("Summon_Crystal_Pylon", x, z, center)
		end
	end

	placeGround("Sanctuary_Side_Gazebo", -67.8, 0, center)
	placeGround("Sanctuary_Side_Gazebo", 67.8, 0, center)
	placeGround("Archway_Bridge_Module", 0, 82, center)

	local rockAngles = { 35, 110, 180, 250, 325 }
	local rockHeights = { 10, 18, 14, 20, 12 }

	for i, deg in ipairs(rockAngles) do
		local rock = spawnAsset("Floating_Crystal_Rock")
		if rock then
			local rad = math.rad(deg)
			local wx = ORIGIN.X + math.cos(rad) * 122
			local wz = ORIGIN.Z + math.sin(rad) * 122
			local y = cy + rockHeights[i]
			snap(rock, Vector3.new(wx, y, wz), Vector3.new(ORIGIN.X, y, ORIGIN.Z), y)
		end
	end

	for i = 0, 29 do
		local deg = i * 12
		if not (deg >= 76 and deg <= 104) then
			local rail = spawnAsset("Prop_IslandRailing")
			if rail then
				local rad = math.rad(deg)
				local wx = ORIGIN.X + math.cos(rad) * 91
				local wz = ORIGIN.Z + math.sin(rad) * 91
				local y = raycastY(island, wx, wz, cy)
				snap(rail, Vector3.new(wx, y, wz), center, y)
			end
		end
	end

	for i, deg in ipairs({ 38, 52, 128, 142, 218, 232, 308, 322 }) do
		local rad = math.rad(deg)
		local treeKey: string = if i % 2 == 1 then "Stylized_Tree_A" else "Stylized_Tree_B"
		placeGround(treeKey, math.cos(rad) * 76, math.sin(rad) * 76, center)
	end

	for _, deg in ipairs({ 30, 150, 210, 330 }) do
		local rad = math.rad(deg)
		placeGround("Foliage_Bush_Cluster", math.cos(rad) * 80, math.sin(rad) * 80, center)
	end

	for _, deg in ipairs({ 45, 135, 225, 315 }) do
		local rad = math.rad(deg)
		placeGround("Prop_MarbleBench", math.cos(rad) * 58, math.sin(rad) * 58, center)
	end

	for _, deg in ipairs({ 0, 60, 120, 180, 240, 300 }) do
		local rad = math.rad(deg)
		placeGround("Prop_StreetLamp", math.cos(rad) * 84, math.sin(rad) * 84, center)
	end

	local connections: { RBXScriptConnection } = {}

	local function createPad(
		name: string,
		pos: Vector3,
		destPos: Vector3,
		lookDir: Vector3,
		parent: Instance
	): (Part, Attachment)
		local pad = Instance.new("Part")
		pad.Name = name
		pad.Shape = Enum.PartType.Cylinder
		pad.Size = Vector3.new(0.6, 9, 9)
		pad.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
		pad.Anchored = true
		pad.CanCollide = false
		pad.Material = Enum.Material.Neon
		pad.Color = Color3.fromRGB(56, 189, 248)
		pad.Parent = parent

		local att = Instance.new("Attachment")
		att.Name = name .. "Attachment"
		att.Position = Vector3.new(0, 0.3, 0)
		att.Parent = pad

		local conn = pad.Touched:Connect(function(hit: BasePart): ()
			local character = hit.Parent
			if not character or not character:IsA("Model") then
				return
			end

			local player = Players:GetPlayerFromCharacter(character)
			if not player then
				return
			end

			local now = os.clock()
			local last = player:GetAttribute("_IslandTpAt") :: number?
			if last and now - last < 1.5 then
				return
			end

			local hrp = character:FindFirstChild("HumanoidRootPart")
			if not hrp or not hrp:IsA("BasePart") then
				return
			end

			player:SetAttribute("_IslandTpAt", now)
			hrp.CFrame = CFrame.lookAt(destPos, destPos + lookDir)
		end)
		table.insert(connections, conn)

		return pad, att
	end

	local folder = Instance.new("Folder")
	folder.Name = "TeleportPads"
	folder.Parent = sanctuary

	local padPlaza, attPlaza = createPad(
		"PlazaToSanctuaryPad",
		Vector3.new(360, cy + 0.3, -96),
		Vector3.new(360, cy + 4, -346),
		Vector3.new(0, 0, -1),
		folder
	)

	local padSanc, attSanc = createPad(
		"SanctuaryToPlazaPad",
		Vector3.new(360, cy + 0.3, -328),
		Vector3.new(360, cy + 4, -76),
		Vector3.new(0, 0, 1),
		folder
	)

	local beam = Instance.new("Beam")
	beam.Name = "TeleportBeam"
	beam.Attachment0 = attPlaza
	beam.Attachment1 = attSanc
	beam.Width0 = 3
	beam.Width1 = 3
	beam.LightEmission = 1
	beam.Color = ColorSequence.new(Color3.fromRGB(56, 189, 248))
	beam.Transparency = NumberSequence.new(0.25)
	beam.FaceCamera = true
	beam.Parent = padPlaza

	local destroyingConn = sanctuary.Destroying:Connect(function(): ()
		for _, conn in ipairs(connections) do
			conn:Disconnect()
		end
	end)
	table.insert(connections, destroyingConn)
end

function SummonSanctuaryBuilder.EnsureStationPrompt(
	parentName: string,
	promptName: string,
	stationType: string,
	objectText: string,
	actionText: string,
	signTitle: string,
	pos: Vector3,
	maxDist: number?
): BillboardGui?
	local container = Workspace:FindFirstChild(parentName)
	if not container then
		return nil
	end
	if container:FindFirstChild(promptName, true) then
		return nil
	end

	local anchor = Instance.new("Part")
	anchor.Name = promptName .. "Anchor"
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = CFrame.new(pos)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Parent = container

	local att = Instance.new("Attachment")
	att.Parent = anchor

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = promptName
	prompt.ObjectText = objectText
	prompt.ActionText = actionText
	prompt.MaxActivationDistance = maxDist or 16
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("StationType", stationType)
	prompt.Parent = att

	local bill = Instance.new("BillboardGui")
	bill.Name = promptName .. "Sign"
	bill.Size = UDim2.fromOffset(220, 34)
	bill.StudsOffset = Vector3.new(0, 6.5, 0)
	bill.MaxDistance = 120
	bill.AlwaysOnTop = false
	bill.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromHex("E8C984")
	lbl.TextStrokeTransparency = 0.25
	lbl.Text = signTitle
	lbl.Parent = bill
	return bill
end

function SummonSanctuaryBuilder.EnsureIslandStationPrompts()
	SummonSanctuaryBuilder.EnsureStationPrompt(
		"SummonSanctuary",
		"SummonBannerPrompt",
		"Banner",
		"Summon Sanctuary",
		"Open Summon Banner",
		"SUMMON BANNER",
		Vector3.new(360, 143, -822)
	)
	SummonSanctuaryBuilder.EnsureStationPrompt(
		"ForgeIsland",
		"BlacksmithForgePrompt",
		"Forge",
		"Blacksmith Forge",
		"Forge & Enhance Gear",
		"BLACKSMITH FORGE",
		Vector3.new(-428, 143, 0),
		11
	)
	SummonSanctuaryBuilder.EnsureStationPrompt(
		"ForgeIsland",
		"CraftWorkshopPrompt",
		"Craft",
		"Craft Workshop",
		"Craft Potions & Alloys",
		"CRAFT WORKSHOP",
		Vector3.new(-428, 143, -16),
		11
	)
	SummonSanctuaryBuilder.EnsureStationPrompt(
		"ChallengeTower",
		"ChallengeTowerPrompt",
		"Tower",
		"Challenge Tower",
		"Open Play Hub",
		"CHALLENGE TOWER",
		Vector3.new(1115, 143, 0)
	)

	-- De-overlap & unify SpawnPlaza portal billboards (EN language + perspective-scaled + AlwaysOnTop = false)
	local plaza = Workspace:FindFirstChild("SpawnPlaza")
	if plaza then
		local function tunePortalSign(portalName: string, titleText: string, subText: string, offset: Vector3)
			local portal = plaza:FindFirstChild(portalName)
			local sign = if portal then portal:FindFirstChild("PortalSign", true) else nil
			if sign and sign:IsA("BillboardGui") then
				sign.AlwaysOnTop = false
				sign.MaxDistance = 72
				sign.StudsOffset = offset
				sign.Size = UDim2.fromScale(8.8, 2.35)
				local labels: { TextLabel } = {}
				for _, d in ipairs(sign:GetDescendants()) do
					if d:IsA("TextLabel") then
						table.insert(labels, d)
					end
				end
				table.sort(labels, function(a, b)
					return a.Position.Y.Offset < b.Position.Y.Offset
				end)
				if labels[1] then
					labels[1].Text = titleText
					labels[1].Position = UDim2.fromScale(0.05, 0.08)
					labels[1].Size = UDim2.fromScale(0.90, 0.48)
					labels[1].TextScaled = true
				end
				if labels[2] then
					labels[2].Text = subText
					labels[2].Position = UDim2.fromScale(0.05, 0.58)
					labels[2].Size = UDim2.fromScale(0.90, 0.34)
					labels[2].TextScaled = true
				end
			end
		end
		tunePortalSign("TowerPortal", "CENTRAL TOWER", "SEASON 1 • FLOORS 1–3", Vector3.new(0, 9.6, 0))
		tunePortalSign("MinePortal", "CRYSTAL MINE", "TOUCH OR [E] TO ENTER", Vector3.new(2.8, 12.2, 0))
	end
end

function SummonSanctuaryBuilder.BuildIfMissing()
	SummonSanctuaryBuilder.Build(false)
	SummonSanctuaryBuilder.EnsureIslandStationPrompts()
end

return SummonSanctuaryBuilder
