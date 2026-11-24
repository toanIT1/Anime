--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SkillRegistry = require(ReplicatedStorage.Shared.SkillRegistry)

local ClientRoot = script.Parent.Parent
local R15RigController = require(ClientRoot.Combat.R15RigController)
local VFXEngine = require(ClientRoot.Combat.VFXEngine)
local CombatAnimator = require(ClientRoot.Combat.CombatAnimator)
local AnimeTheme = require(ClientRoot.UI.AnimeTheme)
local UITheme = require(ClientRoot.UI.UITheme)
local UIComponents = require(ClientRoot.UI.UIComponents)
local WorldStationModalsUI = require(ClientRoot.UI.WorldStationModalsUI)

local WorldAndVFXController = {}

local LocalPlayer = Players.LocalPlayer

type R15JointHandle = {
	Motor: Motor6D,
	OrigC0: CFrame,
}

type R15JointMap = {
	Root: R15JointHandle?,
	Waist: R15JointHandle?,
	Neck: R15JointHandle?,
	LeftShoulder: R15JointHandle?,
	RightShoulder: R15JointHandle?,
	LeftElbow: R15JointHandle?,
	RightElbow: R15JointHandle?,
	LeftWrist: R15JointHandle?,
	RightWrist: R15JointHandle?,
	LeftHip: R15JointHandle?,
	RightHip: R15JointHandle?,
	LeftKnee: R15JointHandle?,
	RightKnee: R15JointHandle?,
	LeftAnkle: R15JointHandle?,
	RightAnkle: R15JointHandle?,
}

local UNIT_WORLD_SCALE = 0.36
local UNIT_SECRET_WORLD_SCALE = 0.40
local ENEMY_WORLD_SCALE = 0.20
local BOSS_WORLD_SCALE = 0.35

type UnitAnimTracks = {
	Animator: Animator,
	Idle: AnimationTrack?,
	Walk: AnimationTrack?,
	Run: AnimationTrack?,
	Attack: AnimationTrack?,
	CurrentLocomotion: "None" | "Idle" | "Run",
}

type CloudPuffAnimRef = {
	Weld: Weld,
	BaseOffset: Vector3,
	Index: number,
}

type SRankAuraAnimHandle = {
	Scale: number,
	Puffs: { CloudPuffAnimRef },
	OuterBeam: Beam,
	InnerBeam: Beam,
	OuterBaseW0: number,
	OuterBaseW1: number,
	InnerBaseW0: number,
	InnerBaseW1: number,
	GroundHaloWeld: Weld,
	GroundHaloOffsetY: number,
	RingBeams: { Beam },
	BaseRingWidth: number,
}

type UnitVisualEntry = {
	GUID: string,
	UnitId: string,
	OwnerUserId: number,
	IsLocal: boolean,
	Potential: Types.RankTier,
	Model: Model,
	RootPart: BasePart?,
	SoleOffsetY: number,
	HeadTopOffsetY: number,
	CachedFloorY: number,
	LastFloorSamplePos: Vector3,
	NextFloorCheckClock: number,
	IsCatalogR15: boolean,
	IsFromUnitsAsset: boolean,
	IsArtistModel: boolean,
	AccessoryCount: number,
	Joints: R15JointMap?,
	AnimTracks: UnitAnimTracks?,
	CurrentPos: Vector3,
	TargetPos: Vector3,
	SmoothedSpeed: number,
	FacingYaw: number,
	PhaseOffset: number,
	AttackStartClock: number,
	AttackTargetPos: Vector3?,
	IsKnockedOut: boolean,
	ReviveAtClock: number,
	LastClickCharge: number,
	Billboard: BillboardGui,
	HPFill: Frame,
	ShieldFill: Frame,
	StatusLabel: TextLabel,
	AuraFolder: Folder?,
	AuraAnim: SRankAuraAnimHandle?,
}

type EnemyVisualEntry = {
	EnemyUID: string,
	EnemyId: string,
	WorldId: Types.WorldId,
	IsBoss: boolean,
	Model: Model,
	RootPart: BasePart?,
	SoleOffsetY: number,
	HeadTopOffsetY: number,
	CachedFloorY: number,
	LastFloorSamplePos: Vector3,
	NextFloorCheckClock: number,
	Joints: R15JointMap?,
	CurrentPos: Vector3,
	TargetPos: Vector3,
	SmoothedSpeed: number,
	FacingYaw: number,
	PhaseOffset: number,
	LastHP: number,
	MaxHP: number,
	Billboard: BillboardGui,
	HPFill: Frame,
	HPLabel: TextLabel,
}

type OreNodeVisual = {
	NodeId: string,
	OreId: string,
	Model: Instance,
	Position: Vector3,
	Color: Color3,
}

type StationRingEntry = {
	Instance: Instance,
	StationType: string,
	WorldId: any,
	Position: Vector3,
	Radius: number,
	IsPlayerInside: boolean,
}

local _registeredControllers: any = nil
local isStarted = false

local currentProfile: Types.PlayerProfileData? = nil
local currentSettings: Types.PlayerSettings = {
	BGMVolume = 0.5,
	SFXVolume = 0.7,
	HideOtherUnits = false,
	HideOtherVFX = false,
	HideAuras = false,
	ShowDamageNumbers = true,
}

local unitVisuals: { [string]: UnitVisualEntry } = {}
local enemyVisuals: { [string]: EnemyVisualEntry } = {}
local oreNodes: { [string]: OreNodeVisual } = {}
local connectedOreIds: { [string]: boolean } = {}
local stationRings: { [Instance]: StationRingEntry } = {}
local connectedStationInteractables: { [Instance]: boolean } = {}
local activeEggRingInst: Instance? = nil

local vfxFolder: Folder? = nil
local unitsFolder: Folder? = nil
local enemiesFolder: Folder? = nil

local bgmSound: Sound? = nil
local currentZoneId: string = ""
local serverClockOffset: number = 0

local tutorialStep: number = 0 -- 0 = inactive/done, 1..3 = active steps
local tutorialCompletedSent: boolean = false
local tutorialHasClickedAttack: boolean = false
local tutorialBeam: Beam? = nil
local tutorialAttach0: Attachment? = nil
local tutorialAttach1: Attachment? = nil
local tutorialTargetPart: Part? = nil
local tutorialBannerFrame: Frame? = nil
local tutorialBannerLabel: TextLabel? = nil

-- Optional real audio asset overrides (no fake asset IDs)
local ZONE_BGM_IDS: { [string]: string } = {}
local SFX_IDS: { [string]: string } = {}

local function formatCompact(n: number): string
	return UIComponents.FormatCompact(n)
end

local function ensureVisualContainers()
	if not unitsFolder then
		local existing = Workspace:FindFirstChild("ClientUnitVisuals")
		if existing and existing:IsA("Folder") then
			unitsFolder = existing
		else
			local f = Instance.new("Folder")
			f.Name = "ClientUnitVisuals"
			f.Parent = Workspace
			unitsFolder = f
		end
	end
	if not enemiesFolder then
		local existing = Workspace:FindFirstChild("ClientEnemyVisuals")
		if existing and existing:IsA("Folder") then
			enemiesFolder = existing
		else
			local f = Instance.new("Folder")
			f.Name = "ClientEnemyVisuals"
			f.Parent = Workspace
			enemiesFolder = f
		end
	end
	if not vfxFolder then
		local existing = Workspace:FindFirstChild("ClientVFX")
		if existing and existing:IsA("Folder") then
			vfxFolder = existing
		else
			local f = Instance.new("Folder")
			f.Name = "ClientVFX"
			f.Parent = Workspace
			vfxFolder = f
		end
	end
end

local floorRaycastParams = RaycastParams.new()
floorRaycastParams.FilterType = Enum.RaycastFilterType.Exclude
floorRaycastParams.RespectCanCollide = true

local function resolveFloorY(worldPos: Vector3): number
	local excludeList: { Instance } = {}
	if LocalPlayer.Character then
		table.insert(excludeList, LocalPlayer.Character)
	end
	if unitsFolder then
		table.insert(excludeList, unitsFolder)
	end
	if enemiesFolder then
		table.insert(excludeList, enemiesFolder)
	end
	if vfxFolder then
		table.insert(excludeList, vfxFolder)
	end
	floorRaycastParams.FilterDescendantsInstances = excludeList

	local origin = Vector3.new(worldPos.X, worldPos.Y + 3.5, worldPos.Z)
	local result = Workspace:Raycast(origin, Vector3.new(0, -14, 0), floorRaycastParams)
	if result then
		return result.Position.Y
	end
	return worldPos.Y - 3.0
end

local function resolveCachedFloorY(
	entry: { CachedFloorY: number, LastFloorSamplePos: Vector3, NextFloorCheckClock: number },
	worldPos: Vector3,
	nowClock: number
): number
	local dx = worldPos.X - entry.LastFloorSamplePos.X
	local dz = worldPos.Z - entry.LastFloorSamplePos.Z
	local dy = math.abs(worldPos.Y - entry.LastFloorSamplePos.Y)
	if nowClock >= entry.NextFloorCheckClock or (dx * dx + dz * dz) > 4.0 or dy > 4.0 then
		entry.CachedFloorY = resolveFloorY(worldPos)
		entry.LastFloorSamplePos = worldPos
		entry.NextFloorCheckClock = nowClock + 0.15
	end
	return entry.CachedFloorY
end

local function computeUnitWorldScale(unitDef: Types.UnitDefinition?): number
	if unitDef and (unitDef.Rarity == "Secret" or unitDef.Rarity == "Craft") then
		return UNIT_SECRET_WORLD_SCALE
	end
	return UNIT_WORLD_SCALE
end

local function measureRigVerticalOffsets(model: Model, targetScale: number): (number, number)
	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	local fallback = 3.0 * targetScale
	if not root or not root:IsA("BasePart") then
		return fallback, fallback * 0.9
	end

	-- Model:ScaleTo scales Part.Size and Motor6D.C0/C1 immediately, while desc.CFrame updates asynchronously.
	-- Traverse joints synchronously from root so sole/head offsets match the scaled rig on frame 0.
	type JointEdge = { Target: BasePart, RelOffset: CFrame }
	local adj: { [BasePart]: { JointEdge } } = {}
	local function addJointEdge(p0: BasePart, p1: BasePart, p0ToP1: CFrame)
		local edges0 = adj[p0]
		if not edges0 then
			edges0 = {}
			adj[p0] = edges0
		end
		table.insert(edges0, { Target = p1, RelOffset = p0ToP1 })
		local edges1 = adj[p1]
		if not edges1 then
			edges1 = {}
			adj[p1] = edges1
		end
		table.insert(edges1, { Target = p0, RelOffset = p0ToP1:Inverse() })
	end

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("JointInstance") and desc.Part0 and desc.Part1 and desc.Part0:IsDescendantOf(model) and desc.Part1:IsDescendantOf(model) then
			local p0 = desc.Part0 :: BasePart
			local p1 = desc.Part1 :: BasePart
			local tf = if desc:IsA("Motor6D") then desc.Transform else CFrame.identity
			addJointEdge(p0, p1, desc.C0 * tf * desc.C1:Inverse())
		elseif desc:IsA("AnimationConstraint") and desc.Attachment0 and desc.Attachment1 then
			local a0 = desc.Attachment0
			local a1 = desc.Attachment1
			local a0p = a0.Parent
			local a1p = a1.Parent
			if a0p and a0p:IsA("BasePart") and a1p and a1p:IsA("BasePart") and a0p:IsDescendantOf(model) and a1p:IsDescendantOf(model) then
				addJointEdge(a0p, a1p, a0.CFrame * desc.Transform * a1.CFrame:Inverse())
			end
		end
	end

	local relCFByPart: { [BasePart]: CFrame } = { [root] = CFrame.identity }
	local queue: { BasePart } = { root }
	local qHead = 1
	while qHead <= #queue do
		local cur = queue[qHead]
		qHead += 1
		local curCF = relCFByPart[cur]
		local edges = adj[cur]
		if edges then
			for _, edge in ipairs(edges) do
				if not relCFByPart[edge.Target] then
					relCFByPart[edge.Target] = curCF * edge.RelOffset
					table.insert(queue, edge.Target)
				end
			end
		end
	end

	local auraFolder = model:FindFirstChild("ThienMenhChiTuAura")
	local minRelY = math.huge
	local maxRelY = -math.huge
	local measuredAny = false

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			local accAncestor = desc:FindFirstAncestorOfClass("Accessory")
			local isWrapPart = desc:FindFirstChildOfClass("WrapLayer") ~= nil
				or (accAncestor ~= nil and accAncestor:FindFirstChildWhichIsA("WrapLayer", true) ~= nil)
			local skip = (desc == root)
				or desc.Name == "HumanoidRootPart"
				or desc.Name == "ClickHitbox"
				or isWrapPart
				or (auraFolder ~= nil and desc:IsDescendantOf(auraFolder))
			if not skip then
				local relCF = relCFByPart[desc] or root.CFrame:ToObjectSpace(desc.CFrame)
				local halfSize = desc.Size * 0.5
				local extY = math.abs(relCF.XVector.Y) * halfSize.X
					+ math.abs(relCF.YVector.Y) * halfSize.Y
					+ math.abs(relCF.ZVector.Y) * halfSize.Z
				local relY = relCF.Position.Y
				minRelY = math.min(minRelY, relY - extY)
				maxRelY = math.max(maxRelY, relY + extY)
				measuredAny = true
			end
		end
	end

	if not measuredAny then
		return fallback, fallback * 0.9
	end

	local soleOffsetY = if minRelY < 0 then -minRelY else fallback
	local headTopOffsetY = if maxRelY > 0 then maxRelY else fallback * 0.9
	return soleOffsetY, headTopOffsetY
end

local function setModelVisibility(model: Model, visible: boolean)
	local hideBaseHead = model:GetAttribute("HideBaseHead") == true
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			if desc.Name == "HumanoidRootPart" or desc.Name == "ClickHitbox" or (hideBaseHead and desc.Name == "Head") then
				desc.LocalTransparencyModifier = 1
			else
				desc.LocalTransparencyModifier = if visible then 0 else 1
			end
		elseif desc:IsA("BillboardGui") then
			desc.Enabled = visible
		elseif desc:IsA("ParticleEmitter") or desc:IsA("Beam") then
			desc.Enabled = visible
		end
	end
end

local function setAuraVisibility(auraFolder: Folder?, visible: boolean)
	if not auraFolder then
		return
	end
	for _, desc in ipairs((auraFolder :: Folder):GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.LocalTransparencyModifier = if visible then 0 else 1
		elseif desc:IsA("Beam") or desc:IsA("ParticleEmitter") then
			desc.Enabled = visible
		end
	end
end

local function createThienMenhChiTuAura(
	model: Model,
	headTopOffsetY: number?,
	soleOffsetY: number?,
	unitScale: number?
): (Folder, SRankAuraAnimHandle?)
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	local auraFolder = Instance.new("Folder")
	auraFolder.Name = "ThienMenhChiTuAura"
	auraFolder.Parent = model

	if not root then
		return auraFolder, nil
	end

	local s = unitScale or UNIT_WORLD_SCALE
	local headTop = headTopOffsetY or (2.2 * s)
	local soleOff = soleOffsetY or (3.0 * s)
	-- Keep the sculpted golden cloud cleanly above the tallest crown/hair/horns (0.90 studs clear)
	local cloudBaseY = headTop + 0.90
	local sideCloudY = cloudBaseY - 0.16 * s

	local cloudOffsets = {
		{ Offset = Vector3.new(0, cloudBaseY, 0), Size = Vector3.new(2.5, 0.95, 2.1) * s, Color = Color3.fromRGB(255, 250, 224) },
		{ Offset = Vector3.new(-1.05 * s, sideCloudY, 0.18 * s), Size = Vector3.new(1.75, 0.80, 1.65) * s, Color = Color3.fromRGB(255, 232, 145) },
		{ Offset = Vector3.new(1.05 * s, sideCloudY, -0.18 * s), Size = Vector3.new(1.75, 0.80, 1.65) * s, Color = Color3.fromRGB(255, 232, 145) },
	}

	local mainCloud: Part? = nil
	local puffAnimRefs: { CloudPuffAnimRef } = {}
	for i, cfg in ipairs(cloudOffsets) do
		local puff = Instance.new("Part")
		puff.Name = "CloudPuff_" .. tostring(i)
		puff.Shape = Enum.PartType.Ball
		puff.Size = cfg.Size
		puff.Color = cfg.Color
		puff.Material = Enum.Material.Neon
		puff.Transparency = 0.15
		puff.Anchored = false
		puff.CanCollide = false
		puff.CanTouch = false
		puff.CanQuery = false
		puff.Massless = true
		puff.CFrame = root.CFrame * CFrame.new(cfg.Offset)
		puff.Parent = auraFolder

		local weld = Instance.new("Weld")
		weld.Name = "CloudWeld_" .. tostring(i)
		weld.Part0 = root
		weld.Part1 = puff
		weld.C0 = CFrame.new(cfg.Offset)
		weld.Parent = puff

		table.insert(puffAnimRefs, {
			Weld = weld,
			BaseOffset = cfg.Offset,
			Index = i,
		})

		if i == 1 then
			mainCloud = puff
		end
	end

	local cloudPart = mainCloud :: Part
	local topAttach = Instance.new("Attachment")
	topAttach.Name = "SunbeamTop"
	topAttach.Position = Vector3.new(0, -0.15 * s, 0)
	topAttach.Parent = cloudPart

	-- Reach all the way down to the unit's feet / floor level
	local groundLocalY = -soleOff + 0.04
	local bottomAttach = Instance.new("Attachment")
	bottomAttach.Name = "SunbeamBottom"
	bottomAttach.Position = Vector3.new(0, groundLocalY, 0)
	bottomAttach.Parent = root

	local outerW0 = 2.6 * s
	local outerW1 = 4.5 * s
	local outerBeam = Instance.new("Beam")
	outerBeam.Name = "OuterGoldenShaft"
	outerBeam.Attachment0 = topAttach
	outerBeam.Attachment1 = bottomAttach
	outerBeam.Width0 = outerW0
	outerBeam.Width1 = outerW1
	outerBeam.FaceCamera = true
	outerBeam.LightEmission = 1
	outerBeam.Color = ColorSequence.new(Color3.fromRGB(255, 232, 125), Color3.fromRGB(255, 178, 45))
	outerBeam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.55, 0.62),
		NumberSequenceKeypoint.new(1, 0.92),
	})
	outerBeam.Parent = auraFolder

	local innerW0 = 1.15 * s
	local innerW1 = 2.0 * s
	local innerBeam = Instance.new("Beam")
	innerBeam.Name = "InnerDivineRay"
	innerBeam.Attachment0 = topAttach
	innerBeam.Attachment1 = bottomAttach
	innerBeam.Width0 = innerW0
	innerBeam.Width1 = innerW1
	innerBeam.FaceCamera = true
	innerBeam.LightEmission = 1
	innerBeam.Color = ColorSequence.new(Color3.fromRGB(255, 252, 205), Color3.fromRGB(255, 222, 85))
	innerBeam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.20),
		NumberSequenceKeypoint.new(0.6, 0.40),
		NumberSequenceKeypoint.new(1, 0.85),
	})
	innerBeam.Parent = auraFolder

	-- Rotating golden ground halo ring + subtle floor disc at feet
	local haloOffsetY = -soleOff + 0.03
	local haloHub = Instance.new("Part")
	haloHub.Name = "GroundHaloHub"
	haloHub.Size = Vector3.new(0.1, 0.04, 0.1)
	haloHub.Transparency = 1
	haloHub.Anchored = false
	haloHub.CanCollide = false
	haloHub.CanTouch = false
	haloHub.CanQuery = false
	haloHub.Massless = true
	haloHub.CFrame = root.CFrame * CFrame.new(0, haloOffsetY, 0)
	haloHub.Parent = auraFolder

	local haloWeld = Instance.new("Weld")
	haloWeld.Name = "GroundHaloWeld"
	haloWeld.Part0 = root
	haloWeld.Part1 = haloHub
	haloWeld.C0 = CFrame.new(0, haloOffsetY, 0)
	haloWeld.Parent = haloHub

	local floorDisc = Instance.new("Part")
	floorDisc.Name = "GroundHaloDisc"
	floorDisc.Shape = Enum.PartType.Cylinder
	floorDisc.Size = Vector3.new(0.02, 4.1 * s, 4.1 * s)
	floorDisc.Color = Color3.fromRGB(255, 212, 72)
	floorDisc.Material = Enum.Material.Neon
	floorDisc.Transparency = 0.70
	floorDisc.Anchored = false
	floorDisc.CanCollide = false
	floorDisc.CanTouch = false
	floorDisc.CanQuery = false
	floorDisc.Massless = true
	floorDisc.CFrame = haloHub.CFrame * CFrame.Angles(0, 0, math.rad(90))
	floorDisc.Parent = auraFolder

	local discWeld = Instance.new("Weld")
	discWeld.Part0 = haloHub
	discWeld.Part1 = floorDisc
	discWeld.C0 = CFrame.Angles(0, 0, math.rad(90))
	discWeld.Parent = floorDisc

	local ringRadius = 2.35 * s
	local ringCurve = ringRadius * 1.333
	local ringAttFront = Instance.new("Attachment")
	ringAttFront.Name = "RingFront"
	ringAttFront.CFrame = CFrame.new(0, 0, -ringRadius) * CFrame.Angles(math.rad(90), 0, 0)
	ringAttFront.Parent = haloHub

	local ringAttBack = Instance.new("Attachment")
	ringAttBack.Name = "RingBack"
	ringAttBack.CFrame = CFrame.new(0, 0, ringRadius) * CFrame.Angles(math.rad(90), 0, 0)
	ringAttBack.Parent = haloHub

	local ringWidth = 0.34 * s
	local ringBeams: { Beam } = {}
	for _, curveSign in ipairs({ 1, -1 }) do
		local rb = Instance.new("Beam")
		rb.Name = if curveSign > 0 then "GroundRingArcA" else "GroundRingArcB"
		rb.Attachment0 = ringAttFront
		rb.Attachment1 = ringAttBack
		rb.CurveSize0 = ringCurve * curveSign
		-- Opposite CurveSize1 sign keeps both cubic Bezier tangents on the same semicircle side
		rb.CurveSize1 = -ringCurve * curveSign
		rb.Segments = 16
		rb.FaceCamera = false
		rb.Width0 = ringWidth
		rb.Width1 = ringWidth
		rb.LightEmission = 1
		rb.Color = ColorSequence.new(Color3.fromRGB(255, 240, 140), Color3.fromRGB(255, 190, 45))
		rb.Transparency = NumberSequence.new(0.08)
		rb.Parent = auraFolder
		table.insert(ringBeams, rb)
	end

	-- 4 small orbiting golden motes at the halo ring cardinal points
	for k = 0, 3 do
		local ang = k * (math.pi * 0.5)
		local orbPos = Vector3.new(math.cos(ang) * ringRadius, 0.04 * s, math.sin(ang) * ringRadius)
		local orb = Instance.new("Part")
		orb.Name = "HaloOrb_" .. tostring(k + 1)
		orb.Shape = Enum.PartType.Ball
		orb.Size = Vector3.new(0.26, 0.26, 0.26) * s
		orb.Color = Color3.fromRGB(255, 245, 175)
		orb.Material = Enum.Material.Neon
		orb.Transparency = 0.1
		orb.Anchored = false
		orb.CanCollide = false
		orb.CanTouch = false
		orb.CanQuery = false
		orb.Massless = true
		orb.CFrame = haloHub.CFrame * CFrame.new(orbPos)
		orb.Parent = auraFolder

		local orbWeld = Instance.new("Weld")
		orbWeld.Part0 = haloHub
		orbWeld.Part1 = orb
		orbWeld.C0 = CFrame.new(orbPos)
		orbWeld.Parent = orb
	end

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "S_RankSparkles"
	sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 240, 140), Color3.fromRGB(255, 190, 40))
	sparkles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22 * s),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkles.Lifetime = NumberRange.new(0.8, 1.4)
	sparkles.Rate = 10
	sparkles.Speed = NumberRange.new(1.5 * s, 3.0 * s)
	sparkles.EmissionDirection = Enum.NormalId.Bottom
	sparkles.LightEmission = 1
	sparkles.Parent = cloudPart

	local risingSparks = Instance.new("ParticleEmitter")
	risingSparks.Name = "GroundRisingSparks"
	risingSparks.Color = ColorSequence.new(Color3.fromRGB(255, 244, 155), Color3.fromRGB(255, 195, 50))
	risingSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.20 * s),
		NumberSequenceKeypoint.new(1, 0),
	})
	risingSparks.Lifetime = NumberRange.new(0.75, 1.35)
	risingSparks.Rate = 12
	risingSparks.Speed = NumberRange.new(1.8 * s, 3.4 * s)
	risingSparks.SpreadAngle = Vector2.new(18, 18)
	risingSparks.EmissionDirection = Enum.NormalId.Top
	risingSparks.LightEmission = 1
	risingSparks.Parent = floorDisc

	local animHandle: SRankAuraAnimHandle = {
		Scale = s,
		Puffs = puffAnimRefs,
		OuterBeam = outerBeam,
		InnerBeam = innerBeam,
		OuterBaseW0 = outerW0,
		OuterBaseW1 = outerW1,
		InnerBaseW0 = innerW0,
		InnerBaseW1 = innerW1,
		GroundHaloWeld = haloWeld,
		GroundHaloOffsetY = haloOffsetY,
		RingBeams = ringBeams,
		BaseRingWidth = ringWidth,
	}

	setAuraVisibility(auraFolder, not currentSettings.HideAuras)
	return auraFolder, animHandle
end

local DISABLED_RIG_HUMANOID_STATES: { Enum.HumanoidStateType } = {
	Enum.HumanoidStateType.FallingDown,
	Enum.HumanoidStateType.Ragdoll,
	Enum.HumanoidStateType.GettingUp,
	Enum.HumanoidStateType.Seated,
	Enum.HumanoidStateType.Swimming,
	Enum.HumanoidStateType.Climbing,
	Enum.HumanoidStateType.Dead,
}

local function createFallbackBlockyRig(name: string, primaryColor: Color3, accentColor: Color3, scale: number, isBoss: boolean): Model
	local model = Instance.new("Model")
	model.Name = name

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1) * scale
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.CFrame = CFrame.new(0, 3 * scale, 0)
	root.Parent = model

	local function makePart(partName: string, size: Vector3, pos: Vector3, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = partName
		p.Size = size * scale
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = false
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Massless = true
		p.CFrame = CFrame.new(pos * scale)
		p.Parent = model
		return p
	end

	local function connectMotor(motorName: string, part0: BasePart, part1: BasePart, worldPivot: Vector3)
		local pivotCF = CFrame.new(worldPivot * scale)
		local motor = Instance.new("Motor6D")
		motor.Name = motorName
		motor.Part0 = part0
		motor.Part1 = part1
		motor.C0 = part0.CFrame:ToObjectSpace(pivotCF)
		motor.C1 = part1.CFrame:ToObjectSpace(pivotCF)
		motor.Parent = part1
	end

	local skinColor = if isBoss then accentColor else Color3.fromRGB(255, 224, 196)
	local handColor = if isBoss then primaryColor else skinColor
	local legUpperColor = Color3.fromRGB(36, 40, 52)
	local legLowerColor = Color3.fromRGB(30, 34, 46)
	local footColor = Color3.fromRGB(22, 24, 34)

	-- 15 articulated R15 body parts (feet rest at Y = 0, HumanoidRootPart centered at Y = 3.0 * scale)
	local lowerTorso = makePart("LowerTorso", Vector3.new(1.86, 0.55, 0.96), Vector3.new(0, 2.275, 0), accentColor)
	local upperTorso = makePart("UpperTorso", Vector3.new(1.94, 1.35, 1.02), Vector3.new(0, 3.225, 0), primaryColor)
	local head = makePart("Head", Vector3.new(1.22, 1.20, 1.22), Vector3.new(0, 4.50, 0), skinColor)

	local leftUpperArm = makePart("LeftUpperArm", Vector3.new(0.84, 0.90, 0.84), Vector3.new(-1.41, 3.40, 0), accentColor)
	local leftLowerArm = makePart("LeftLowerArm", Vector3.new(0.78, 0.78, 0.78), Vector3.new(-1.41, 2.56, 0), accentColor)
	local leftHand = makePart("LeftHand", Vector3.new(0.76, 0.32, 0.76), Vector3.new(-1.41, 2.01, 0), handColor)

	local rightUpperArm = makePart("RightUpperArm", Vector3.new(0.84, 0.90, 0.84), Vector3.new(1.41, 3.40, 0), accentColor)
	local rightLowerArm = makePart("RightLowerArm", Vector3.new(0.78, 0.78, 0.78), Vector3.new(1.41, 2.56, 0), accentColor)
	local rightHand = makePart("RightHand", Vector3.new(0.76, 0.32, 0.76), Vector3.new(1.41, 2.01, 0), handColor)

	local leftUpperLeg = makePart("LeftUpperLeg", Vector3.new(0.88, 0.85, 0.88), Vector3.new(-0.48, 1.575, 0), legUpperColor)
	local leftLowerLeg = makePart("LeftLowerLeg", Vector3.new(0.84, 0.85, 0.84), Vector3.new(-0.48, 0.725, 0), legLowerColor)
	local leftFoot = makePart("LeftFoot", Vector3.new(0.86, 0.30, 0.96), Vector3.new(-0.48, 0.15, 0), footColor)

	local rightUpperLeg = makePart("RightUpperLeg", Vector3.new(0.88, 0.85, 0.88), Vector3.new(0.48, 1.575, 0), legUpperColor)
	local rightLowerLeg = makePart("RightLowerLeg", Vector3.new(0.84, 0.85, 0.84), Vector3.new(0.48, 0.725, 0), legLowerColor)
	local rightFoot = makePart("RightFoot", Vector3.new(0.86, 0.30, 0.96), Vector3.new(0.48, 0.15, 0), footColor)

	-- 15 proper R15 Motor6D joints
	connectMotor("Root", root, lowerTorso, Vector3.new(0, 2.275, 0))
	connectMotor("Waist", lowerTorso, upperTorso, Vector3.new(0, 2.55, 0))
	connectMotor("Neck", upperTorso, head, Vector3.new(0, 3.90, 0))

	connectMotor("LeftShoulder", upperTorso, leftUpperArm, Vector3.new(-1.41, 3.65, 0))
	connectMotor("LeftElbow", leftUpperArm, leftLowerArm, Vector3.new(-1.41, 2.95, 0))
	connectMotor("LeftWrist", leftLowerArm, leftHand, Vector3.new(-1.41, 2.17, 0))

	connectMotor("RightShoulder", upperTorso, rightUpperArm, Vector3.new(1.41, 3.65, 0))
	connectMotor("RightElbow", rightUpperArm, rightLowerArm, Vector3.new(1.41, 2.95, 0))
	connectMotor("RightWrist", rightLowerArm, rightHand, Vector3.new(1.41, 2.17, 0))

	connectMotor("LeftHip", lowerTorso, leftUpperLeg, Vector3.new(-0.48, 2.00, 0))
	connectMotor("LeftKnee", leftUpperLeg, leftLowerLeg, Vector3.new(-0.48, 1.15, 0))
	connectMotor("LeftAnkle", leftLowerLeg, leftFoot, Vector3.new(-0.48, 0.30, 0))

	connectMotor("RightHip", lowerTorso, rightUpperLeg, Vector3.new(0.48, 2.00, 0))
	connectMotor("RightKnee", rightUpperLeg, rightLowerLeg, Vector3.new(0.48, 1.15, 0))
	connectMotor("RightAnkle", rightLowerLeg, rightFoot, Vector3.new(0.48, 0.30, 0))

	if isBoss then
		local crown = makePart("BossCrown", Vector3.new(1.56, 0.55, 1.56), Vector3.new(0, 5.38, 0), Color3.fromRGB(255, 200, 60), Enum.Material.Neon)
		local crownWeld = Instance.new("WeldConstraint")
		crownWeld.Part0 = head
		crownWeld.Part1 = crown
		crownWeld.Parent = crown
	end

	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.AutoRotate = false
	hum.WalkSpeed = 0
	hum.JumpPower = 0
	for _, stateType in ipairs(DISABLED_RIG_HUMANOID_STATES) do
		pcall(function()
			hum:SetStateEnabled(stateType, false)
		end)
	end
	hum.Parent = model

	local animator = Instance.new("Animator")
	animator.Parent = hum

	model.PrimaryPart = root
	model:SetAttribute("IsFallbackR15", true)
	return model
end

local function createOverheadHUD(
	model: Model,
	displayName: string,
	nameColor: Color3,
	isUnit: boolean,
	headTopOffsetY: number,
	isBoss: boolean?,
	isSRank: boolean?
): (BillboardGui, Frame, Frame, TextLabel)
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	local bossFlag = (not isUnit) and (isBoss == true)

	local gui = Instance.new("BillboardGui")
	gui.Name = "OverheadHUD"
	gui.Size = if isUnit
		then UDim2.fromScale(2.15, 0.68)
		elseif bossFlag then UDim2.fromScale(3.20, 0.88)
		else UDim2.fromScale(2.25, 0.64)
	-- S-Rank units float a glowing cloud at headTopOffsetY + 0.90; keep full BillboardGui height cleanly above cloud
	local verticalClearance = if isUnit and isSRank
		then 2.05
		elseif bossFlag then 0.55
		else 0.36
	gui.StudsOffset = Vector3.new(0, headTopOffsetY + verticalClearance, 0)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = if bossFlag then 75 else 42
	gui.Adornee = anchor
	gui.Parent = model

	local rootFrame = Instance.new("Frame")
	rootFrame.Name = "OverheadContainer"
	rootFrame.Size = UDim2.fromScale(1, 1)
	rootFrame.BackgroundTransparency = 1
	rootFrame.BorderSizePixel = 0
	rootFrame.Parent = gui

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "NameLabel"
	nameLabel.Size = UDim2.new(1, 0, 0.42, 0)
	nameLabel.Position = UDim2.fromScale(0, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = UITheme.Fonts.Primary
	nameLabel.TextScaled = true
	nameLabel.TextColor3 = nameColor
	nameLabel.Text = displayName
	nameLabel.Parent = rootFrame
	UIComponents.ApplyTextStroke(nameLabel, 1.6)

	local hpTrack = Instance.new("Frame")
	hpTrack.Name = "HPTrack"
	hpTrack.AnchorPoint = Vector2.new(0.5, 0)
	hpTrack.Position = UDim2.fromScale(0.5, 0.46)
	hpTrack.Size = UDim2.fromScale(0.78, 0.16)
	hpTrack.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
	hpTrack.BackgroundTransparency = 0.25
	hpTrack.BorderSizePixel = 0
	hpTrack.Parent = rootFrame

	local hpCorner = Instance.new("UICorner")
	hpCorner.CornerRadius = UDim.new(1, 0)
	hpCorner.Parent = hpTrack

	local trackStroke = Instance.new("UIStroke")
	trackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	trackStroke.Color = UITheme.Stroke.TextDark
	trackStroke.Thickness = 1.2
	trackStroke.Parent = hpTrack

	local hpFill = Instance.new("Frame")
	hpFill.Name = "HPFill"
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = if isUnit then UITheme.Colors.StatHPEnd else Color3.fromRGB(248, 78, 88)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpTrack

	local hpFillCorner = Instance.new("UICorner")
	hpFillCorner.CornerRadius = UDim.new(1, 0)
	hpFillCorner.Parent = hpFill

	local shieldFill = Instance.new("Frame")
	shieldFill.Name = "ShieldFill"
	shieldFill.Size = UDim2.fromScale(0, 1)
	shieldFill.BackgroundColor3 = UITheme.Colors.StatSPDEnd
	shieldFill.BackgroundTransparency = 0.2
	shieldFill.BorderSizePixel = 0
	shieldFill.ZIndex = 2
	shieldFill.Parent = hpTrack

	local shieldCorner = Instance.new("UICorner")
	shieldCorner.CornerRadius = UDim.new(1, 0)
	shieldCorner.Parent = shieldFill

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "StatusLabel"
	statusLabel.Position = UDim2.fromScale(0, 0.66)
	statusLabel.Size = UDim2.new(1, 0, 0.30, 0)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = UITheme.Fonts.Primary
	statusLabel.TextScaled = true
	statusLabel.TextColor3 = Color3.fromRGB(232, 238, 248)
	statusLabel.Text = ""
	statusLabel.Parent = rootFrame
	UIComponents.ApplyTextStroke(statusLabel, 1.4)

	return gui, hpFill, shieldFill, statusLabel
end

local function spawnDamageNumber(position: Vector3, amount: number, isCrit: boolean?, isSkill: boolean?, customColor: Color3?)
	if not currentSettings.ShowDamageNumbers then
		return
	end
	ensureVisualContainers()

	local anchor = Instance.new("Part")
	anchor.Name = "DmgPopup"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.Position = position + Vector3.new((math.random() - 0.5) * 0.65, 1.05, (math.random() - 0.5) * 0.65)
	anchor.Parent = vfxFolder

	local gui = Instance.new("BillboardGui")
	gui.Size = if isCrit or isSkill then UDim2.fromScale(2.0, 0.65) else UDim2.fromScale(1.45, 0.48)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true
	gui.MaxDistance = 55
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = UITheme.Fonts.Primary
	label.TextScaled = true

	local stroke = UIComponents.ApplyTextStroke(label, if isCrit or isSkill then 2.4 else 1.9)

	local textColor = customColor
	if not textColor then
		if isCrit then
			textColor = UITheme.Colors.TextGold
		elseif isSkill then
			textColor = Color3.fromRGB(192, 132, 252)
		else
			textColor = UITheme.Colors.TextWhite
		end
	end
	label.TextColor3 = textColor :: Color3
	label.Text = (if isCrit then "CRIT! " else "") .. "-" .. formatCompact(amount)
	label.Parent = gui

	local endPos = anchor.Position + Vector3.new(0, 1.4, 0)
	local tweenPos = TweenService:Create(anchor, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = endPos })
	local tweenFadeText = TweenService:Create(label, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1 })
	local tweenFadeStroke = TweenService:Create(stroke, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 })
	tweenPos:Play()
	tweenFadeText:Play()
	tweenFadeStroke:Play()

	task.delay(0.72, function()
		if anchor and anchor.Parent then
			anchor:Destroy()
		end
	end)
end

local function playSkillExplosionVFX(position: Vector3, targetType: Types.SkillTargetType, radius: number, color: Color3, isLocalOwner: boolean)
	if not isLocalOwner and currentSettings.HideOtherVFX then
		return
	end
	ensureVisualContainers()

	local ring = Instance.new("Part")
	ring.Name = "SkillVFX"
	ring.Shape = Enum.PartType.Ball
	ring.Size = Vector3.new(2, 2, 2)
	ring.Color = color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.25
	ring.Anchored = true
	ring.CanCollide = false
	ring.Position = position + Vector3.new(0, 1.5, 0)
	ring.Parent = vfxFolder

	local finalDiameter = if targetType == "AoE" then math.max(8, radius * 1.4) else 7
	local tween = TweenService:Create(ring, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(finalDiameter, finalDiameter, finalDiameter),
		Transparency = 1,
	})
	tween:Play()

	task.delay(0.45, function()
		if ring and ring.Parent then
			ring:Destroy()
		end
	end)
end

local function playMineHitVFX(position: Vector3, color: Color3)
	ensureVisualContainers()

	for _ = 1, 5 do
		local shard = Instance.new("Part")
		shard.Name = "OreShard"
		shard.Size = Vector3.new(0.55, 0.55, 0.55)
		shard.Color = color
		shard.Material = Enum.Material.Neon
		shard.Anchored = true
		shard.CanCollide = false
		shard.Position = position + Vector3.new(0, 1.5, 0)
		shard.Parent = vfxFolder

		local dir = Vector3.new((math.random() - 0.5) * 6, math.random() * 4 + 1.5, (math.random() - 0.5) * 6)
		local tween = TweenService:Create(shard, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = shard.Position + dir,
			Size = Vector3.new(0.1, 0.1, 0.1),
			Transparency = 1,
		})
		tween:Play()

		task.delay(0.38, function()
			if shard and shard.Parent then
				shard:Destroy()
			end
		end)
	end
end

local function resolveUnitPotential(guid: string, rawState: any): Types.RankTier
	if type(rawState.Potential) == "string" then
		return rawState.Potential :: Types.RankTier
	end
	if currentProfile and currentProfile.Units and currentProfile.Units[guid] then
		return currentProfile.Units[guid].Potential
	end
	return "C"
end

local function findUnitAssetTemplate(unitId: string): (Model?, boolean)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		return nil, false
	end

	local unitsFolderAsset = assets:FindFirstChild("Units")
	if unitsFolderAsset then
		local direct = unitsFolderAsset:FindFirstChild(unitId)
		if direct and direct:IsA("Model") then
			return direct, true
		end
		local unitDef = GameConfig.Units[unitId]
		if unitDef then
			if type(unitDef.Id) == "string" then
				local byId = unitsFolderAsset:FindFirstChild(unitDef.Id)
				if byId and byId:IsA("Model") then
					return byId, true
				end
			end
			local byName = unitsFolderAsset:FindFirstChild(unitDef.Name)
			if byName and byName:IsA("Model") then
				return byName, true
			end
			if type(unitDef.CharacterKey) == "string" then
				local byKey = unitsFolderAsset:FindFirstChild(unitDef.CharacterKey)
				if byKey and byKey:IsA("Model") then
					return byKey, true
				end
			end
		end
	end

	local unitModels = assets:FindFirstChild("UnitModels")
	local fallback = if unitModels then unitModels:FindFirstChild(unitId) else nil
	if fallback and fallback:IsA("Model") then
		return fallback, false
	end

	return nil, false
end

local R15_JOINT_SPECS: { { Key: string, MotorName: string, LimbName: string } } = {
	{ Key = "Root", MotorName = "Root", LimbName = "LowerTorso" },
	{ Key = "Waist", MotorName = "Waist", LimbName = "UpperTorso" },
	{ Key = "Neck", MotorName = "Neck", LimbName = "Head" },
	{ Key = "LeftShoulder", MotorName = "LeftShoulder", LimbName = "LeftUpperArm" },
	{ Key = "RightShoulder", MotorName = "RightShoulder", LimbName = "RightUpperArm" },
	{ Key = "LeftElbow", MotorName = "LeftElbow", LimbName = "LeftLowerArm" },
	{ Key = "RightElbow", MotorName = "RightElbow", LimbName = "RightLowerArm" },
	{ Key = "LeftWrist", MotorName = "LeftWrist", LimbName = "LeftHand" },
	{ Key = "RightWrist", MotorName = "RightWrist", LimbName = "RightHand" },
	{ Key = "LeftHip", MotorName = "LeftHip", LimbName = "LeftUpperLeg" },
	{ Key = "RightHip", MotorName = "RightHip", LimbName = "RightUpperLeg" },
	{ Key = "LeftKnee", MotorName = "LeftKnee", LimbName = "LeftLowerLeg" },
	{ Key = "RightKnee", MotorName = "RightKnee", LimbName = "RightLowerLeg" },
	{ Key = "LeftAnkle", MotorName = "LeftAnkle", LimbName = "LeftFoot" },
	{ Key = "RightAnkle", MotorName = "RightAnkle", LimbName = "RightFoot" },
}

local function findR15Motor(model: Model, motorName: string, expectedLimbName: string): R15JointHandle?
	local limb = model:FindFirstChild(expectedLimbName, true)
	if limb then
		local directMotor = limb:FindFirstChild(motorName)
		if directMotor and directMotor:IsA("Motor6D") then
			return {
				Motor = directMotor,
				OrigC0 = directMotor.C0,
			}
		end
	end

	local recursiveFound = model:FindFirstChild(motorName, true)
	if recursiveFound and recursiveFound:IsA("Motor6D") then
		return {
			Motor = recursiveFound,
			OrigC0 = recursiveFound.C0,
		}
	end

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("Motor6D") and desc.Name == motorName then
			return {
				Motor = desc,
				OrigC0 = desc.C0,
			}
		end
	end

	return nil
end

local function extractR15Joints(model: Model): R15JointMap?
	local joints: R15JointMap = {
		Root = nil,
		Waist = nil,
		Neck = nil,
		LeftShoulder = nil,
		RightShoulder = nil,
		LeftElbow = nil,
		RightElbow = nil,
		LeftWrist = nil,
		RightWrist = nil,
		LeftHip = nil,
		RightHip = nil,
		LeftKnee = nil,
		RightKnee = nil,
		LeftAnkle = nil,
		RightAnkle = nil,
	}
	local foundCount = 0
	for _, spec in ipairs(R15_JOINT_SPECS) do
		local handle = findR15Motor(model, spec.MotorName, spec.LimbName)
		if handle then
			(joints :: { [string]: R15JointHandle? })[spec.Key] = handle
			foundCount += 1
		end
	end
	if foundCount == 0 then
		return nil
	end
	return joints
end

local function countModelAccessories(model: Model): number
	local count = 0
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("Accessory") then
			count += 1
		end
	end
	return count
end

local function resolveClientAccessoryFallback(model: Model, acc: Accessory): (BasePart?, Attachment?)
	local aType = acc.AccessoryType
	local targetLimbName: string
	local preferredAttNames: { string }

	if
		aType == Enum.AccessoryType.Hair
		or aType == Enum.AccessoryType.Hat
		or aType == Enum.AccessoryType.Face
		or aType == Enum.AccessoryType.Eyebrow
		or aType == Enum.AccessoryType.Eyelash
	then
		targetLimbName = "Head"
		preferredAttNames = if aType == Enum.AccessoryType.Face
			then { "FaceFrontAttachment", "FaceCenterAttachment", "HatAttachment", "HairAttachment" }
			elseif aType == Enum.AccessoryType.Hair then { "HairAttachment", "HatAttachment" }
			else { "HatAttachment", "HairAttachment" }
	elseif aType == Enum.AccessoryType.Waist then
		targetLimbName = if model:FindFirstChild("LowerTorso") then "LowerTorso" else "Torso"
		preferredAttNames = { "WaistCenterAttachment", "WaistBackAttachment", "WaistFrontAttachment" }
	else
		targetLimbName = if model:FindFirstChild("UpperTorso") then "UpperTorso" else "Torso"
		preferredAttNames = { "BodyBackAttachment", "BodyFrontAttachment", "NeckAttachment", "LeftCollarAttachment" }
	end

	local limb = model:FindFirstChild(targetLimbName) or model:FindFirstChild("Head") or model.PrimaryPart
	if not limb or not limb:IsA("BasePart") then
		return nil, nil
	end

	for _, attName in ipairs(preferredAttNames) do
		local att = limb:FindFirstChild(attName)
		if att and att:IsA("Attachment") then
			return limb, att
		end
	end
	return limb, limb:FindFirstChildOfClass("Attachment")
end

local function ensureClientAccessoryWelds(model: Model)
	for _, desc in ipairs(model:GetChildren()) do
		if desc:IsA("Accessory") and desc:FindFirstChildWhichIsA("WrapLayer", true) == nil then
			local handle = desc:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				-- Weld any secondary BasePart inside multi-part UGC accessories cleanly to Handle
				for _, subDesc in ipairs(desc:GetDescendants()) do
					if subDesc:IsA("BasePart") and subDesc ~= handle then
						local linked = false
						for _, jc in ipairs(subDesc:GetChildren()) do
							if (jc:IsA("Weld") or jc:IsA("WeldConstraint") or jc:IsA("Motor6D")) and (jc.Part0 == handle or jc.Part1 == handle) then
								linked = true
								break
							end
						end
						if not linked then
							local wc = Instance.new("WeldConstraint")
							wc.Name = "SubPartWeld"
							wc.Part0 = handle
							wc.Part1 = subDesc
							wc.Parent = handle
						end
					end
				end

				local hasWeld = false
				for _, child in ipairs(handle:GetChildren()) do
					if (child:IsA("Weld") or child:IsA("Motor6D") or child:IsA("WeldConstraint")) and child.Part0 and child.Part1 then
						if child.Part1:IsDescendantOf(model) and not child.Part1:IsDescendantOf(desc) then
							hasWeld = true
							break
						elseif child.Part0:IsDescendantOf(model) and not child.Part0:IsDescendantOf(desc) then
							hasWeld = true
							break
						end
					end
				end
				if not hasWeld then
					local accAtt: Attachment? = nil
					local targetPart: BasePart? = nil
					local targetAtt: Attachment? = nil
					for _, hDesc in ipairs(handle:GetDescendants()) do
						if hDesc:IsA("Attachment") then
							for _, mDesc in ipairs(model:GetDescendants()) do
								if mDesc:IsA("Attachment") and mDesc.Name == hDesc.Name and not mDesc:IsDescendantOf(desc) then
									local p = mDesc.Parent
									if p and p:IsA("BasePart") then
										accAtt = hDesc
										targetPart = p
										targetAtt = mDesc
										break
									end
								end
							end
							if targetPart then
								break
							end
						end
					end
					if not targetPart then
						targetPart, targetAtt = resolveClientAccessoryFallback(model, desc)
						accAtt = handle:FindFirstChildOfClass("Attachment")
					end
					if targetPart and targetAtt and accAtt then
						handle.CFrame = targetPart.CFrame * targetAtt.CFrame * accAtt.CFrame:Inverse()
						local w = Instance.new("Weld")
						w.Name = "AccessoryWeld"
						w.Part0 = handle
						w.Part1 = targetPart
						w.C0 = accAtt.CFrame
						w.C1 = targetAtt.CFrame
						w.Parent = handle
					elseif targetPart and targetAtt then
						handle.CFrame = targetPart.CFrame * targetAtt.CFrame
						local w = Instance.new("Weld")
						w.Name = "AccessoryWeld"
						w.Part0 = handle
						w.Part1 = targetPart
						w.C1 = targetAtt.CFrame
						w.Parent = handle
					elseif targetPart then
						handle.CFrame = targetPart.CFrame
						local w = Instance.new("Weld")
						w.Name = "AccessoryWeld"
						w.Part0 = handle
						w.Part1 = targetPart
						w.Parent = handle
					end
				end
			end
		end
	end
end

local function makeR6Motor(motorName: string, part0: BasePart, part1: BasePart, pivotInPart1: Vector3): R15JointHandle
	local c1 = CFrame.new(pivotInPart1)
	local relCF = part0.CFrame:ToObjectSpace(part1.CFrame)
	local c0 = relCF * c1
	local motor = Instance.new("Motor6D")
	motor.Name = motorName
	motor.Part0 = part0
	motor.Part1 = part1
	motor.C0 = c0
	motor.C1 = c1
	motor.Parent = part0
	return {
		Motor = motor,
		OrigC0 = c0,
	}
end

local function setupR6BlockyJoints(model: Model, root: BasePart): R15JointMap?
	local torsoInst = model:FindFirstChild("Torso")
	if not torsoInst or not torsoInst:IsA("BasePart") then
		return nil
	end
	local torso = torsoInst :: BasePart

	local headInst = model:FindFirstChild("Head")
	local leftArmInst = model:FindFirstChild("LeftArm")
	local rightArmInst = model:FindFirstChild("RightArm")
	local leftLegInst = model:FindFirstChild("LeftLeg")
	local rightLegInst = model:FindFirstChild("RightLeg")

	local head: BasePart? = if headInst and headInst:IsA("BasePart") then headInst else nil
	local leftArm: BasePart? = if leftArmInst and leftArmInst:IsA("BasePart") then leftArmInst else nil
	local rightArm: BasePart? = if rightArmInst and rightArmInst:IsA("BasePart") then rightArmInst else nil
	local leftLeg: BasePart? = if leftLegInst and leftLegInst:IsA("BasePart") then leftLegInst else nil
	local rightLeg: BasePart? = if rightLegInst and rightLegInst:IsA("BasePart") then rightLegInst else nil

	local limbSet: { [Instance]: boolean } = {
		[torso] = true,
	}
	if head then
		limbSet[head] = true
	end
	if leftArm then
		limbSet[leftArm] = true
	end
	if rightArm then
		limbSet[rightArm] = true
	end
	if leftLeg then
		limbSet[leftLeg] = true
	end
	if rightLeg then
		limbSet[rightLeg] = true
	end

	-- Remove direct root <-> limb WeldConstraints while preserving Head/Torso/Arm accessory welds
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("WeldConstraint") or desc:IsA("Weld") then
			local p0 = desc.Part0
			local p1 = desc.Part1
			if (p0 == root and p1 ~= nil and limbSet[p1]) or (p1 == root and p0 ~= nil and limbSet[p0]) then
				desc:Destroy()
			end
		end
	end

	return {
		Root = makeR6Motor("RootJoint", root, torso, Vector3.zero),
		Waist = nil,
		Neck = if head then makeR6Motor("Neck", torso, head, Vector3.new(0, -head.Size.Y * 0.45, 0)) else nil,
		LeftShoulder = if leftArm then makeR6Motor("LeftShoulder", torso, leftArm, Vector3.new(0, leftArm.Size.Y * 0.38, 0)) else nil,
		RightShoulder = if rightArm then makeR6Motor("RightShoulder", torso, rightArm, Vector3.new(0, rightArm.Size.Y * 0.38, 0)) else nil,
		LeftElbow = nil,
		RightElbow = nil,
		LeftWrist = nil,
		RightWrist = nil,
		LeftHip = if leftLeg then makeR6Motor("LeftHip", torso, leftLeg, Vector3.new(0, leftLeg.Size.Y * 0.45, 0)) else nil,
		RightHip = if rightLeg then makeR6Motor("RightHip", torso, rightLeg, Vector3.new(0, rightLeg.Size.Y * 0.45, 0)) else nil,
		LeftKnee = nil,
		RightKnee = nil,
		LeftAnkle = nil,
		RightAnkle = nil,
	}
end

local function prepareUnitModelForWorld(
	model: Model,
	startPos: Vector3,
	facingYaw: number,
	targetScale: number
): (BasePart?, number, number, R15JointMap?)
	local rootInst = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart")
	local root: BasePart? = if rootInst and rootInst:IsA("BasePart") then rootInst else nil
	if root then
		model.PrimaryPart = root
		root.PivotOffset = CFrame.identity
		if root.Name == "HumanoidRootPart" then
			root.Transparency = 1
		end
	end

	local defaultAnimate = model:FindFirstChild("Animate")
	if defaultAnimate then
		defaultAnimate:Destroy()
	end

	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		if not hum:FindFirstChildOfClass("Animator") then
			local animator = Instance.new("Animator")
			animator.Parent = hum
		end
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.AutoRotate = false
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.PlatformStand = false
	end

	ensureClientAccessoryWelds(model)

	-- Position upright first, then scale ONLY the cloned world model (never touch ReplicatedStorage.Assets templates)
	model:PivotTo(CFrame.new(startPos))
	model:ScaleTo(targetScale)

	-- Extract joints and measure sole/head offsets AFTER ScaleTo so C0 and stud offsets reflect 0.20x/0.22x scale
	local joints = extractR15Joints(model)
	if not joints and root then
		joints = setupR6BlockyJoints(model, root)
	end
	local soleOffsetY, headTopOffsetY = measureRigVerticalOffsets(model, targetScale)

	-- Anchor ONLY PrimaryPart (HumanoidRootPart); keep all child limbs/accessories/welds unanchored & massless
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			local isPrimary = (desc == root)
			desc.Anchored = isPrimary
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.Massless = not isPrimary
		elseif desc:IsA("Motor6D") then
			desc.Transform = CFrame.identity
		elseif desc:IsA("Script") or desc:IsA("LocalScript") then
			desc:Destroy()
		end
	end

	local floorY = resolveFloorY(startPos)
	local initCF = CFrame.new(startPos.X, floorY + soleOffsetY, startPos.Z) * CFrame.Angles(0, facingYaw, 0)
	if root then
		root.CFrame = initCF
	else
		model:PivotTo(initCF)
	end
	return root, soleOffsetY, headTopOffsetY, joints
end

local function loadUnitAnimatorTracks(model: Model): UnitAnimTracks?
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum then
		return nil
	end
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = hum
	end
	local realAnimator = animator :: Animator
	local animFolder = model:FindFirstChild("R15Anims")

	local function loadNamedTrack(animName: string, priority: Enum.AnimationPriority, looped: boolean): AnimationTrack?
		if not animFolder then
			return nil
		end
		local animInst = animFolder:FindFirstChild(animName)
		if not animInst or not animInst:IsA("Animation") or animInst.AnimationId == "" then
			return nil
		end
		local ok, track = pcall(function()
			return realAnimator:LoadAnimation(animInst)
		end)
		if ok and track then
			track.Priority = priority
			track.Looped = looped
			return track
		end
		return nil
	end

	local idleTrack = loadNamedTrack("Idle", Enum.AnimationPriority.Idle, true)
	local walkTrack = loadNamedTrack("Walk", Enum.AnimationPriority.Movement, true)
	local runTrack = loadNamedTrack("Run", Enum.AnimationPriority.Movement, true) or walkTrack
	local attackTrack = loadNamedTrack("Attack", Enum.AnimationPriority.Action, false)

	local locState: "None" | "Idle" | "Run" = "None"
	if idleTrack then
		pcall(function()
			idleTrack:Play(0.1)
		end)
		locState = "Idle"
	end

	return {
		Animator = realAnimator,
		Idle = idleTrack,
		Walk = walkTrack,
		Run = runTrack,
		Attack = attackTrack,
		CurrentLocomotion = locState,
	}
end

local function triggerUnitAttackVisual(entry: UnitVisualEntry, targetPos: any)
	entry.AttackStartClock = os.clock()
	if typeof(targetPos) == "Vector3" then
		entry.AttackTargetPos = targetPos
	end
	local tracks = entry.AnimTracks
	if tracks and tracks.Attack then
		local atkTrack = tracks.Attack
		pcall(function()
			if atkTrack.IsPlaying then
				atkTrack:Stop(0.03)
			end
			atkTrack:Play(0.05, 1.0, 1.65)
		end)
	end
end

local function buildUnitVisualInstance(
	guid: string,
	unitId: string,
	displayName: string,
	potential: Types.RankTier,
	isLocal: boolean,
	startPos: Vector3,
	facingYaw: number
): (Model, BasePart?, number, number, boolean, boolean, boolean, number, R15JointMap?, UnitAnimTracks?, BillboardGui, Frame, Frame, TextLabel, Folder?, SRankAuraAnimHandle?)
	local unitDef = GameConfig.Units[unitId]
	local targetScale = computeUnitWorldScale(unitDef)
	local template, isFromUnitsAsset = findUnitAssetTemplate(unitId)
	local clonedModel: Model
	if template then
		clonedModel = template:Clone()
	else
		local pColor = if unitDef then unitDef.PrimaryColor else Color3.fromRGB(100, 180, 255)
		local aColor = if unitDef then unitDef.AccentColor else Color3.fromRGB(255, 220, 90)
		clonedModel = createFallbackBlockyRig(guid, pColor, aColor, 1.0, false)
	end

	local isR15 = isFromUnitsAsset
		or clonedModel:GetAttribute("IsCatalogR15") == true
		or clonedModel:FindFirstChild("UpperTorso", true) ~= nil
	local isArtist = clonedModel:GetAttribute("IsArtistModel") == true
	local accCount = countModelAccessories(clonedModel)

	-- Parent into Workspace at 1.0x first and rebind WrapLayer accessories before ScaleTo
	-- so Roblox Layered Clothing keeps proportional world scale with the skeleton.
	local preRoot = clonedModel.PrimaryPart or clonedModel:FindFirstChild("HumanoidRootPart") or clonedModel:FindFirstChildWhichIsA("BasePart")
	if preRoot and preRoot:IsA("BasePart") then
		clonedModel.PrimaryPart = preRoot
		preRoot.Anchored = true
	end
	clonedModel.Name = "Unit_" .. guid
	clonedModel:PivotTo(CFrame.new(startPos))
	clonedModel.Parent = unitsFolder

	local wrapHum = clonedModel:FindFirstChildOfClass("Humanoid")
	local wrapAnchor = clonedModel:FindFirstChild("UpperTorso") or clonedModel:FindFirstChild("Torso") or clonedModel.PrimaryPart
	if wrapHum and wrapAnchor and wrapAnchor:IsA("BasePart") then
		for _, ch in ipairs(clonedModel:GetChildren()) do
			if ch:IsA("Accessory") and ch:FindFirstChildWhichIsA("WrapLayer", true) ~= nil then
				local handle = ch:FindFirstChild("Handle")
				if handle and handle:IsA("BasePart") then
					handle.CFrame = wrapAnchor.CFrame
				end
				ch.Parent = nil
				wrapHum:AddAccessory(ch)
			end
		end
	end

	local rootPart, soleOffsetY, headTopOffsetY, joints = prepareUnitModelForWorld(clonedModel, startPos, facingYaw, targetScale)

	-- Must load AnimationTracks AFTER parenting clonedModel inside Workspace
	local animTracks = if isR15 then loadUnitAnimatorTracks(clonedModel) else nil

	local isSRank = (potential == "S")
	local titlePrefix = if isSRank then "[S] " else ""
	local nameColor = if isSRank then UITheme.Colors.TextGold else UITheme.Colors.TextWhite
	local billboard, hpFill, shieldFill, statusLabel =
		createOverheadHUD(clonedModel, titlePrefix .. displayName, nameColor, true, headTopOffsetY, false, isSRank)

	local auraFolder: Folder? = nil
	local auraAnim: SRankAuraAnimHandle? = nil
	if isSRank then
		auraFolder, auraAnim = createThienMenhChiTuAura(clonedModel, headTopOffsetY, soleOffsetY, targetScale)
	end

	if not isLocal and currentSettings.HideOtherUnits then
		setModelVisibility(clonedModel, false)
	end

	return clonedModel, rootPart, soleOffsetY, headTopOffsetY, isR15, isFromUnitsAsset, isArtist, accCount, joints, animTracks, billboard, hpFill, shieldFill, statusLabel, auraFolder, auraAnim
end

local function computePhaseOffset(guid: string): number
	local sum = 0
	for i = 1, math.min(8, #guid) do
		sum += string.byte(guid, i)
	end
	return (sum % 628) * 0.01
end

local function getOrCreateUnitVisual(guid: string, rawState: any, ownerUserId: number): UnitVisualEntry
	local existing = unitVisuals[guid]
	if existing then
		return existing
	end
	ensureVisualContainers()

	local unitId = tostring(rawState.UnitId or "DB_Krillin")
	local unitDef = GameConfig.Units[unitId]
	local displayName = if unitDef then unitDef.Name else unitId
	local potential = resolveUnitPotential(guid, rawState)
	local isLocal = (ownerUserId == LocalPlayer.UserId)
	local startPos: Vector3 = if typeof(rawState.Position) == "Vector3" then rawState.Position else Vector3.new(0, 5, 0)
	local initialFloorY = resolveFloorY(startPos)
	local nowClock = os.clock()

	local model, rootPart, soleOffsetY, headTopOffsetY, isCatalogR15, isFromUnitsAsset, isArtist, accCount, joints, animTracks, billboard, hpFill, shieldFill, statusLabel, auraFolder, auraAnim =
		buildUnitVisualInstance(guid, unitId, displayName, potential, isLocal, startPos, 0)

	local entry: UnitVisualEntry = {
		GUID = guid,
		UnitId = unitId,
		OwnerUserId = ownerUserId,
		IsLocal = isLocal,
		Potential = potential,
		Model = model,
		RootPart = rootPart,
		SoleOffsetY = soleOffsetY,
		HeadTopOffsetY = headTopOffsetY,
		CachedFloorY = initialFloorY,
		LastFloorSamplePos = startPos,
		NextFloorCheckClock = nowClock + 0.15,
		IsCatalogR15 = isCatalogR15,
		IsFromUnitsAsset = isFromUnitsAsset,
		IsArtistModel = isArtist,
		AccessoryCount = accCount,
		Joints = joints,
		AnimTracks = animTracks,
		CurrentPos = startPos,
		TargetPos = startPos,
		SmoothedSpeed = 0,
		FacingYaw = 0,
		PhaseOffset = computePhaseOffset(guid),
		AttackStartClock = -10,
		AttackTargetPos = nil,
		IsKnockedOut = false,
		ReviveAtClock = 0,
		LastClickCharge = tonumber(rawState.ClickCharge) or 0,
		Billboard = billboard,
		HPFill = hpFill,
		ShieldFill = shieldFill,
		StatusLabel = statusLabel,
		AuraFolder = auraFolder,
		AuraAnim = auraAnim,
	}
	unitVisuals[guid] = entry
	return entry
end

local function upgradeFallbackUnitsForAssetKey(assetKey: string)
	for _, entry in pairs(unitVisuals) do
		local unitDef = GameConfig.Units[entry.UnitId]
		local matches = entry.UnitId == assetKey
			or (unitDef ~= nil and (unitDef.CharacterKey == assetKey or unitDef.Name == assetKey))
		if matches then
			local template, templateIsFromUnitsAsset = findUnitAssetTemplate(entry.UnitId)
			local templateIsArtist = if template then template:GetAttribute("IsArtistModel") == true else false
			local templateIsEvolved = if template then template:GetAttribute("IsEvolvedForm") == true else false
			local entryIsEvolved = entry.Model:GetAttribute("IsEvolvedForm") == true
			local templateAccCount = if template then countModelAccessories(template) else 0
			if
				(not entry.IsCatalogR15)
				or (templateIsFromUnitsAsset and not entry.IsFromUnitsAsset)
				or (templateIsArtist and not entry.IsArtistModel)
				or (templateIsEvolved and not entryIsEvolved)
				or (templateAccCount > entry.AccessoryCount)
			then
				local oldStatusText = entry.StatusLabel.Text
				local oldStatusColor = entry.StatusLabel.TextColor3
				local oldHPSize = entry.HPFill.Size
				local oldShieldSize = entry.ShieldFill.Size
				if entry.Model and entry.Model.Parent then
					entry.Model:Destroy()
				end
				local displayName = if unitDef then unitDef.Name else entry.UnitId
				local model, rootPart, soleOffsetY, headTopOffsetY, isR15, isFromUnitsAsset, isArtist, accCount, joints, animTracks, billboard, hpFill, shieldFill, statusLabel, auraFolder, auraAnim =
					buildUnitVisualInstance(
						entry.GUID,
						entry.UnitId,
						displayName,
						entry.Potential,
						entry.IsLocal,
						entry.CurrentPos,
						entry.FacingYaw
					)
				entry.Model = model
				entry.RootPart = rootPart
				entry.SoleOffsetY = soleOffsetY
				entry.HeadTopOffsetY = headTopOffsetY
				entry.IsCatalogR15 = isR15
				entry.IsFromUnitsAsset = isFromUnitsAsset
				entry.IsArtistModel = isArtist
				entry.AccessoryCount = accCount
				entry.Joints = joints
				entry.AnimTracks = animTracks
				entry.Billboard = billboard
				entry.HPFill = hpFill
				entry.ShieldFill = shieldFill
				entry.StatusLabel = statusLabel
				entry.AuraFolder = auraFolder
				entry.AuraAnim = auraAnim
				entry.HPFill.Size = oldHPSize
				entry.ShieldFill.Size = oldShieldSize
				entry.StatusLabel.Text = oldStatusText
				entry.StatusLabel.TextColor3 = oldStatusColor
			end
		end
	end
end

local function findEnemyDisplayInfo(enemyId: string, worldId: Types.WorldId, isBoss: boolean): (string, Color3)
	local wCfg = (GameConfig.Worlds :: any)[worldId]
	if wCfg then
		if isBoss and wCfg.Boss and wCfg.Boss.EnemyId == enemyId then
			return "[BOSS] " .. wCfg.Boss.Name, wCfg.Boss.Color
		elseif wCfg.RegularEnemy and wCfg.RegularEnemy.EnemyId == enemyId then
			return wCfg.RegularEnemy.Name, wCfg.RegularEnemy.Color
		end
	end
	if isBoss then
		return "[BOSS] " .. enemyId, Color3.fromRGB(255, 95, 115)
	end
	return enemyId, Color3.fromRGB(210, 120, 235)
end

local function prepareEnemyModelForWorld(realModel: Model, startPos: Vector3, targetScale: number, isBoss: boolean): (BasePart?, number, number, R15JointMap?)
	local rootInst = realModel.PrimaryPart or realModel:FindFirstChild("HumanoidRootPart") or realModel:FindFirstChildWhichIsA("BasePart")
	local root: BasePart? = if rootInst and rootInst:IsA("BasePart") then rootInst else nil
	if root then
		realModel.PrimaryPart = root
		root.PivotOffset = CFrame.identity
		if root.Name == "HumanoidRootPart" then
			root.Transparency = 1
		end
	end

	local hum = realModel:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.AutoRotate = false
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.PlatformStand = false
	end

	ensureClientAccessoryWelds(realModel)
	realModel:PivotTo(CFrame.new(startPos))
	realModel:ScaleTo(targetScale)

	for _, desc in ipairs(realModel:GetDescendants()) do
		if desc:IsA("BasePart") then
			local isPrimary = (desc == root)
			desc.Anchored = isPrimary
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.Massless = not isPrimary
			local accAncestor = desc:FindFirstAncestorOfClass("Accessory")
			local isWrapAccessory = desc:FindFirstChildOfClass("WrapLayer") ~= nil
				or (accAncestor ~= nil and accAncestor:FindFirstChildWhichIsA("WrapLayer", true) ~= nil)
			if (not isPrimary) and root and not isWrapAccessory then
				local hasJoint = desc:FindFirstChildOfClass("WeldConstraint") ~= nil
					or desc:FindFirstChildOfClass("Weld") ~= nil
					or desc:FindFirstChildOfClass("Motor6D") ~= nil
				if not hasJoint then
					local w = Instance.new("WeldConstraint")
					w.Part0 = root
					w.Part1 = desc
					w.Parent = desc
				end
			end
		elseif desc:IsA("Motor6D") then
			desc.Transform = CFrame.identity
		elseif desc:IsA("Script") or desc:IsA("LocalScript") then
			desc:Destroy()
		end
	end

	-- Extract R15 joints AFTER ScaleTo so Motor6D C0/C1 match world scale
	local joints = extractR15Joints(realModel)
	if not joints and root then
		joints = setupR6BlockyJoints(realModel, root)
	end

	local soleOffsetY, headTopOffsetY = measureRigVerticalOffsets(realModel, targetScale)

	if root then
		local hitbox = Instance.new("Part")
		hitbox.Name = "ClickHitbox"
		hitbox.Size = if isBoss then Vector3.new(3.4, 3.4, 3.4) else Vector3.new(2.4, 2.4, 2.4)
		hitbox.Transparency = 1
		hitbox.Anchored = false
		hitbox.CanCollide = false
		hitbox.CanTouch = false
		hitbox.CanQuery = true
		hitbox.Massless = true
		hitbox.CFrame = root.CFrame
		hitbox.Parent = realModel

		local hbWeld = Instance.new("WeldConstraint")
		hbWeld.Part0 = root
		hbWeld.Part1 = hitbox
		hbWeld.Parent = hitbox
	end

	return root, soleOffsetY, headTopOffsetY, joints
end

local function getOrCreateEnemyVisual(enemyUID: string, rawEnemy: any): EnemyVisualEntry
	local existing = enemyVisuals[enemyUID]
	if existing then
		return existing
	end
	ensureVisualContainers()

	local enemyId = tostring(rawEnemy.EnemyId or "Enemy")
	local worldId: Types.WorldId = (rawEnemy.WorldId or "DragonBall") :: Types.WorldId
	local isBoss = rawEnemy.IsBoss == true
	local displayName, color = findEnemyDisplayInfo(enemyId, worldId, isBoss)
	local targetScale = if isBoss then BOSS_WORLD_SCALE else ENEMY_WORLD_SCALE

	local model: Model? = nil
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local enemyModels = if assets then assets:FindFirstChild("EnemyModels") else nil
	local template = if enemyModels then enemyModels:FindFirstChild(enemyId) else nil
	if template and template:IsA("Model") then
		model = template:Clone()
	else
		model = createFallbackBlockyRig(enemyUID, color, Color3.fromRGB(38, 32, 46), 1.0, isBoss)
	end

	local realModel = model :: Model
	realModel.Name = "Enemy_" .. enemyUID
	local startPos: Vector3 = if typeof(rawEnemy.Position) == "Vector3" then rawEnemy.Position else Vector3.new(0, 5, 0)
	local rootPart, soleOffsetY, headTopOffsetY, joints = prepareEnemyModelForWorld(realModel, startPos, targetScale, isBoss)
	local initialFloorY = resolveFloorY(startPos)
	local initCF = CFrame.new(startPos.X, initialFloorY + soleOffsetY, startPos.Z)
	if rootPart then
		rootPart.CFrame = initCF
	else
		realModel:PivotTo(initCF)
	end
	realModel.Parent = enemiesFolder

	local billboard, hpFill, _, hpLabel = createOverheadHUD(
		realModel,
		displayName,
		if isBoss then UITheme.Colors.TextGold else Color3.fromRGB(255, 142, 142),
		false,
		headTopOffsetY,
		isBoss
	)

	local maxHP = math.max(1, tonumber(rawEnemy.MaxHP) or 100)
	local curHP = math.max(0, tonumber(rawEnemy.CurrentHP) or maxHP)
	hpFill.Size = UDim2.fromScale(math.clamp(curHP / maxHP, 0, 1), 1)
	hpLabel.Text = string.format("%s/%s", formatCompact(curHP), formatCompact(maxHP))

	local entry: EnemyVisualEntry = {
		EnemyUID = enemyUID,
		EnemyId = enemyId,
		WorldId = worldId,
		IsBoss = isBoss,
		Model = realModel,
		RootPart = rootPart,
		SoleOffsetY = soleOffsetY,
		HeadTopOffsetY = headTopOffsetY,
		CachedFloorY = initialFloorY,
		LastFloorSamplePos = startPos,
		NextFloorCheckClock = os.clock() + 0.15,
		Joints = joints,
		CurrentPos = startPos,
		TargetPos = startPos,
		SmoothedSpeed = 0,
		FacingYaw = 0,
		PhaseOffset = computePhaseOffset(enemyUID),
		LastHP = curHP,
		MaxHP = maxHP,
		Billboard = billboard,
		HPFill = hpFill,
		HPLabel = hpLabel,
	}
	enemyVisuals[enemyUID] = entry
	return entry
end

local function resolveNearestEnemyTargetPos(originPos: Vector3, fallbackForward: Vector3?): Vector3
	local bestPos: Vector3? = nil
	local bestDist = 110
	for _, enemy in pairs(enemyVisuals) do
		if enemy.LastHP > 0 then
			local d = (enemy.CurrentPos - originPos).Magnitude
			if d < bestDist then
				bestDist = d
				bestPos = enemy.CurrentPos
			end
		end
	end
	if bestPos then
		return bestPos
	end
	local fwd = if fallbackForward and fallbackForward.Magnitude > 0.01 then fallbackForward.Unit else Vector3.new(0, 0, -1)
	return originPos + Vector3.new(fwd.X, 0, fwd.Z).Unit * 28
end

local function setEntryLocomotionWeight(entry: UnitVisualEntry, locked: boolean)
	local tracks = entry.AnimTracks
	if not tracks then
		return
	end
	local w = if locked then 0.05 else 1.0
	local fade = if locked then 0.08 else 0.12
	for _, tr in ipairs({ tracks.Idle, tracks.Walk, tracks.Run }) do
		if tr and tr.IsPlaying then
			pcall(function()
				tr:AdjustWeight(w, fade)
			end)
		end
	end
end

local function playRegisteredUnitSkill(entry: UnitVisualEntry, overrideUnitId: string?, targetPos: Vector3?)
	local unitId = overrideUnitId or entry.UnitId
	if not SkillRegistry.Get(unitId) then
		return
	end
	local lookForward = if entry.RootPart then entry.RootPart.CFrame.LookVector else Vector3.new(math.sin(-entry.FacingYaw), 0, math.cos(-entry.FacingYaw))
	local resolvedTarget = targetPos or resolveNearestEnemyTargetPos(entry.CurrentPos, lookForward)
	entry.AttackTargetPos = resolvedTarget
	entry.AttackStartClock = os.clock()

	local toTarget = resolvedTarget - entry.CurrentPos
	if Vector3.new(toTarget.X, 0, toTarget.Z).Magnitude > 0.05 then
		entry.FacingYaw = math.atan2(-toTarget.X, -toTarget.Z)
		local floorY = resolveCachedFloorY(entry, entry.CurrentPos, os.clock())
		local rotCF = CFrame.new(entry.CurrentPos.X, floorY + entry.SoleOffsetY, entry.CurrentPos.Z) * CFrame.Angles(0, entry.FacingYaw, 0)
		local unitRoot = entry.RootPart or entry.Model.PrimaryPart
		if unitRoot then
			unitRoot.CFrame = rotCF
		end
	end

	CombatAnimator.PlayUnitSkill(entry.Model, unitId, resolvedTarget, function(locked: boolean)
		setEntryLocomotionWeight(entry, locked)
	end)
end

local previewGokuModel: Model? = nil
local lastGokuPreviewClock = 0

local function triggerGokuPreviewSkill()
	local now = os.clock()
	if (now - lastGokuPreviewClock) < 0.25 then
		return
	end
	lastGokuPreviewClock = now

	local char = LocalPlayer.Character
	local charRoot = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	local lookFwd = if charRoot then charRoot.CFrame.LookVector else Vector3.new(0, 0, -1)

	-- Prefer an existing local DB_Goku unit, otherwise first local active squad unit
	local chosenEntry: UnitVisualEntry? = nil
	for _, entry in pairs(unitVisuals) do
		if entry.IsLocal and not entry.IsKnockedOut then
			if entry.UnitId == "DB_Goku" then
				chosenEntry = entry
				break
			elseif not chosenEntry then
				chosenEntry = entry
			end
		end
	end

	if chosenEntry then
		local realEntry = chosenEntry :: UnitVisualEntry
		local targetPos = resolveNearestEnemyTargetPos(realEntry.CurrentPos, lookFwd)
		playRegisteredUnitSkill(realEntry, "DB_Goku", targetPos)
		WorldAndVFXController.PlayLocalSFX("Skill")
		UIComponents.ShowToast("Preview: Son Goku — Super Kamehameha [G]", "Info")
		return
	end

	-- No active squad unit spawned: spawn/reuse a temporary DB_Goku preview rig 6 studs beside the player
	if not charRoot then
		return
	end
	ensureVisualContainers()

	local rightVec = Vector3.new(charRoot.CFrame.RightVector.X, 0, charRoot.CFrame.RightVector.Z)
	if rightVec.Magnitude < 0.01 then
		rightVec = Vector3.new(1, 0, 0)
	else
		rightVec = rightVec.Unit
	end
	local spawnXZ = charRoot.Position + rightVec * 6.0
	local floorY = resolveFloorY(spawnXZ)
	local flatLook = Vector3.new(lookFwd.X, 0, lookFwd.Z)
	if flatLook.Magnitude < 0.01 then
		flatLook = Vector3.new(0, 0, -1)
	else
		flatLook = flatLook.Unit
	end
	local previewYaw = math.atan2(-flatLook.X, -flatLook.Z)

	if not previewGokuModel or not previewGokuModel.Parent then
		local unitDef = GameConfig.Units["DB_Goku"]
		local targetScale = computeUnitWorldScale(unitDef)
		local template = findUnitAssetTemplate("DB_Goku")
		local cloned: Model
		if template then
			cloned = template:Clone()
		else
			local pColor = if unitDef then unitDef.PrimaryColor else Color3.fromRGB(255, 118, 42)
			local aColor = if unitDef then unitDef.AccentColor else Color3.fromRGB(48, 128, 224)
			cloned = createFallbackBlockyRig("Preview_DB_Goku", pColor, aColor, 1.0, false)
		end
		cloned.Name = "Preview_DB_Goku"
		local preRoot = cloned.PrimaryPart or cloned:FindFirstChild("HumanoidRootPart") or cloned:FindFirstChildWhichIsA("BasePart")
		if preRoot and preRoot:IsA("BasePart") then
			cloned.PrimaryPart = preRoot
			preRoot.Anchored = true
		end
		cloned:PivotTo(CFrame.new(spawnXZ.X, floorY + 2.5, spawnXZ.Z))
		cloned.Parent = unitsFolder
		prepareUnitModelForWorld(cloned, spawnXZ, previewYaw, targetScale)
		previewGokuModel = cloned
	else
		local realPreview = previewGokuModel :: Model
		local _, soleY = measureRigVerticalOffsets(realPreview, computeUnitWorldScale(GameConfig.Units["DB_Goku"]))
		local rootPart = realPreview.PrimaryPart or realPreview:FindFirstChild("HumanoidRootPart")
		local targetCF = CFrame.new(spawnXZ.X, floorY + soleY, spawnXZ.Z) * CFrame.Angles(0, previewYaw, 0)
		if rootPart and rootPart:IsA("BasePart") then
			rootPart.CFrame = targetCF
		else
			realPreview:PivotTo(targetCF)
		end
	end

	local previewModel = previewGokuModel :: Model
	local originPos = previewModel:GetPivot().Position
	local targetPos = resolveNearestEnemyTargetPos(originPos, flatLook)
	local toTarget = targetPos - originPos
	if Vector3.new(toTarget.X, 0, toTarget.Z).Magnitude > 0.05 then
		local rootPart = previewModel.PrimaryPart or previewModel:FindFirstChild("HumanoidRootPart")
		local yaw = math.atan2(-toTarget.X, -toTarget.Z)
		if rootPart and rootPart:IsA("BasePart") then
			rootPart.CFrame = CFrame.new(rootPart.Position) * CFrame.Angles(0, yaw, 0)
		end
	end

	CombatAnimator.PlayUnitSkill(previewModel, "DB_Goku", targetPos, nil)
	WorldAndVFXController.PlayLocalSFX("Skill")
	UIComponents.ShowToast("Preview: Son Goku — Super Kamehameha [G]", "Info")
end

local function onPlayUnitSkillEvent(payload: any)
	if type(payload) ~= "table" or type(payload.CasterGUID) ~= "string" then
		return
	end
	local entry = unitVisuals[payload.CasterGUID]
	if not entry or entry.IsKnockedOut then
		return
	end
	local unitId = if type(payload.UnitId) == "string" then payload.UnitId else entry.UnitId
	if not SkillRegistry.Get(unitId) then
		return
	end
	local targetPos = if typeof(payload.TargetPos) == "Vector3" then payload.TargetPos else nil
	playRegisteredUnitSkill(entry, unitId, targetPos)
end

local function updateUnitState(guid: string, rawState: any, ownerUserId: number)
	local entry = getOrCreateUnitVisual(guid, rawState, ownerUserId)
	if typeof(rawState.Position) == "Vector3" then
		entry.TargetPos = rawState.Position
	end

	local maxHP = math.max(1, tonumber(rawState.MaxHP) or 100)
	local curHP = math.clamp(tonumber(rawState.CurrentHP) or 0, 0, maxHP)
	local shieldHP = math.max(0, tonumber(rawState.ShieldHP) or 0)
	local clickCharge = math.max(0, tonumber(rawState.ClickCharge) or 0)

	entry.IsKnockedOut = rawState.IsKnockedOut == true or curHP <= 0
	entry.ReviveAtClock = tonumber(rawState.ReviveAtClock) or 0

	local hpRatio = curHP / maxHP
	entry.HPFill.Size = UDim2.fromScale(hpRatio, 1)
	local shieldRatio = math.clamp(shieldHP / maxHP, 0, 1)
	entry.ShieldFill.Size = UDim2.fromScale(shieldRatio, 1)

	local def = GameConfig.Units[entry.UnitId]
	local reqClicks = if def then def.SkillClicksRequired else 15
	if clickCharge > entry.LastClickCharge and not entry.IsKnockedOut then
		local nowClk = os.clock()
		if (nowClk - entry.AttackStartClock) > 0.20 then
			triggerUnitAttackVisual(entry, nil)
		end
	elseif clickCharge < entry.LastClickCharge and entry.LastClickCharge >= reqClicks - 1 and not entry.IsKnockedOut then
		if SkillRegistry.Get(entry.UnitId) then
			playRegisteredUnitSkill(entry, entry.UnitId, entry.AttackTargetPos)
		else
			local skillColor = if def then def.AccentColor else Color3.fromRGB(120, 210, 255)
			local targetType: Types.SkillTargetType = if def then def.SkillTarget else "Single"
			local radius = if def then def.SkillAoERadius else 12
			playSkillExplosionVFX(entry.CurrentPos, targetType, radius, skillColor, entry.IsLocal)
			triggerUnitAttackVisual(entry, nil)
		end
		if entry.IsLocal then
			WorldAndVFXController.PlayLocalSFX("Skill")
		end
	end
	entry.LastClickCharge = clickCharge

	if not entry.IsKnockedOut then
		local remaining = math.max(0, reqClicks - clickCharge)
		entry.StatusLabel.TextColor3 = Color3.fromRGB(150, 225, 255)
		entry.StatusLabel.Text = if remaining <= 0 then "SKILL READY" else string.format("CHG %d", remaining)
	end
end

local function onCombatStateSync(payload: any)
	if type(payload) ~= "table" then
		return
	end

	if type(payload.ServerClock) == "number" then
		serverClockOffset = payload.ServerClock - os.clock()
	elseif type(payload.Clock) == "number" then
		serverClockOffset = payload.Clock - os.clock()
	end

	local seenUnits: { [string]: boolean } = {}
	local seenEnemies: { [string]: boolean } = {}

	local squadSource = payload.SquadStates or payload.Units or payload.Squad or payload.MySquad
	if type(squadSource) == "table" then
		for key, item in pairs(squadSource) do
			if type(item) == "table" and (item.GUID or type(key) == "string") then
				local guid = tostring(item.GUID or key)
				local ownerId = tonumber(item.OwnerUserId) or LocalPlayer.UserId
				seenUnits[guid] = true
				updateUnitState(guid, item, ownerId)
			end
		end
	end

	if type(payload.PlayerSquads) == "table" then
		for userKey, playerUnits in pairs(payload.PlayerSquads) do
			local ownerId = tonumber(userKey) or LocalPlayer.UserId
			if type(playerUnits) == "table" then
				for uKey, item in pairs(playerUnits) do
					if type(item) == "table" then
						local guid = tostring(item.GUID or uKey)
						seenUnits[guid] = true
						updateUnitState(guid, item, ownerId)
					end
				end
			end
		end
	end

	local enemySource = payload.Enemies or payload.WorldEnemies or payload.ActiveEnemies
	if type(enemySource) == "table" then
		for key, rawEnemy in pairs(enemySource) do
			if type(rawEnemy) == "table" then
				local uid = tostring(rawEnemy.EnemyUID or key)
				seenEnemies[uid] = true
				local entry = getOrCreateEnemyVisual(uid, rawEnemy)
				if typeof(rawEnemy.Position) == "Vector3" then
					entry.TargetPos = rawEnemy.Position
				end
				local maxHP = math.max(1, tonumber(rawEnemy.MaxHP) or entry.MaxHP)
				local curHP = math.max(0, tonumber(rawEnemy.CurrentHP) or 0)
				if curHP < entry.LastHP and not payload.DamageEvents and not payload.DamageNumbers then
					local delta = entry.LastHP - curHP
					spawnDamageNumber(Vector3.new(entry.CurrentPos.X, entry.CachedFloorY + entry.SoleOffsetY, entry.CurrentPos.Z), delta, false, false, nil)
				end
				entry.LastHP = curHP
				entry.MaxHP = maxHP
				entry.HPFill.Size = UDim2.fromScale(math.clamp(curHP / maxHP, 0, 1), 1)
				entry.HPLabel.TextColor3 = Color3.fromRGB(232, 238, 248)
				entry.HPLabel.Text = string.format("%s/%s", formatCompact(curHP), formatCompact(maxHP))
			end
		end
	end

	local events = payload.DamageNumbers or payload.DamageEvents or payload.Events or payload.CombatEvents
	if type(events) == "table" then
		for _, ev in ipairs(events) do
			if type(ev) == "table" then
				local pos = ev.Position or ev.TargetPos
				if type(ev.AttackerUnitGUID) == "string" then
					local attacker = unitVisuals[ev.AttackerUnitGUID]
					if attacker and not attacker.IsKnockedOut then
						triggerUnitAttackVisual(attacker, pos)
					end
				end
				if typeof(pos) == "Vector3" then
					local isLocalOwner = (ev.AttackerUserId == nil or ev.AttackerUserId == LocalPlayer.UserId)
					local amount = tonumber(ev.Damage or ev.Amount) or 0
					if amount > 0 then
						spawnDamageNumber(pos, amount, ev.IsCrit == true, ev.IsSkill == true, ev.Color)
					end
					if ev.IsSkill then
						local targetType: Types.SkillTargetType = if (ev.SkillTarget == "AoE" or ev.TargetType == "AoE") then "AoE" else "Single"
						playSkillExplosionVFX(pos, targetType, tonumber(ev.AoERadius) or 20, ev.Color or Color3.fromRGB(165, 118, 255), isLocalOwner)
					end
				end
			end
		end
	end

	if type(payload.SkillEvents) == "table" then
		for _, ev in ipairs(payload.SkillEvents) do
			if type(ev) == "table" then
				local pos = ev.TargetPos or ev.Position
				if type(ev.CasterGUID) == "string" then
					local caster = unitVisuals[ev.CasterGUID]
					if caster and not caster.IsKnockedOut then
						triggerUnitAttackVisual(caster, pos)
					end
				end
				if typeof(pos) == "Vector3" then
					local isLocalOwner = (ev.AttackerUserId == nil or ev.AttackerUserId == LocalPlayer.UserId)
					local targetType: Types.SkillTargetType = if (ev.TargetType == "AoE" or ev.SkillTarget == "AoE") then "AoE" else "Single"
					playSkillExplosionVFX(pos, targetType, tonumber(ev.AoERadius) or 22, ev.Color or Color3.fromRGB(165, 118, 255), isLocalOwner)
				end
			end
		end
	end

	for guid, entry in pairs(unitVisuals) do
		if not seenUnits[guid] then
			if entry.Model and entry.Model.Parent then
				entry.Model:Destroy()
			end
			unitVisuals[guid] = nil
		end
	end
	for uid, entry in pairs(enemyVisuals) do
		if not seenEnemies[uid] then
			if entry.Model and entry.Model.Parent then
				entry.Model:Destroy()
			end
			enemyVisuals[uid] = nil
		end
	end
end

local function setOreNodeAvailable(node: OreNodeVisual, available: boolean)
	for _, desc in ipairs(node.Model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Transparency = if available then 0 else 0.82
			desc.CanCollide = available
		elseif desc:IsA("ClickDetector") then
			desc.MaxActivationDistance = if available then 32 else 0
		elseif desc:IsA("ProximityPrompt") then
			desc.Enabled = available
		elseif desc:IsA("BillboardGui") then
			desc.Enabled = available
		end
	end
end

local function onMineNodeActivated(node: OreNodeVisual)
	playMineHitVFX(node.Position, node.Color)
	WorldAndVFXController.PlayLocalSFX("MineHit")
	task.spawn(function()
		local fn = Remotes.GetFunction(Remotes.FunctionNames.MineOreNode)
		local ok, result = pcall(function()
			return fn:InvokeServer(node.NodeId)
		end)
		if ok and type(result) == "table" then
			if result.Success then
				WorldAndVFXController.PlayLocalSFX("MineBreak")
				if type(result.Message) == "string" and result.Message ~= "" then
					UIComponents.ShowToast(result.Message, "Success")
				end
			elseif type(result.Message) == "string" and result.Message ~= "" then
				UIComponents.ShowToast(result.Message, "Error")
			end
		end
	end)
end

local function scanAndBindOreNodes()
	local miningZone = Workspace:FindFirstChild("MiningZone")
	if not miningZone then
		return
	end

	for _, desc in ipairs(miningZone:GetDescendants()) do
		local nodeIdAttr = desc:GetAttribute("NodeId")
		if type(nodeIdAttr) == "string" and not connectedOreIds[nodeIdAttr] then
			local oreIdAttr = desc:GetAttribute("OreId")
			local oreId = if type(oreIdAttr) == "string" then oreIdAttr else "CopperOre"
			local oreCfg = (GameConfig.Mining.Ores :: any)[oreId]
			local oreColor = if oreCfg then oreCfg.Color else Color3.fromRGB(190, 190, 190)

			local targetModel: Instance = if desc:IsA("Model") then desc elseif desc.Parent and desc.Parent:IsA("Model") then desc.Parent else desc
			local pos = Vector3.new(0, 4, 480)
			if targetModel:IsA("Model") then
				pos = targetModel:GetPivot().Position
			elseif targetModel:IsA("BasePart") then
				pos = targetModel.Position
			end

			local nodeEntry: OreNodeVisual = {
				NodeId = nodeIdAttr,
				OreId = oreId,
				Model = targetModel,
				Position = pos,
				Color = oreColor,
			}
			oreNodes[nodeIdAttr] = nodeEntry
			connectedOreIds[nodeIdAttr] = true

			for _, child in ipairs(targetModel:GetDescendants()) do
				if child:IsA("ClickDetector") then
					child.MouseClick:Connect(function(playerWhoClicked: Player)
						if playerWhoClicked == LocalPlayer then
							onMineNodeActivated(nodeEntry)
						end
					end)
				elseif child:IsA("ProximityPrompt") then
					child.Triggered:Connect(function(playerWhoTriggered: Player)
						if playerWhoTriggered == LocalPlayer then
							onMineNodeActivated(nodeEntry)
						end
					end)
				end
			end
		end
	end
end

local function onMineStateSync(payload: any)
	scanAndBindOreNodes()
	if type(payload) ~= "table" then
		return
	end

	local depleted = payload.DepletedNodes or payload.Nodes or payload
	if type(depleted) ~= "table" then
		return
	end

	local now = os.clock() + serverClockOffset
	for nodeId, node in pairs(oreNodes) do
		local state = depleted[nodeId]
		local available = true
		if type(state) == "boolean" then
			available = state
		elseif type(state) == "number" then
			available = (state <= now)
		elseif type(state) == "table" then
			if type(state.Available) == "boolean" then
				available = state.Available
			elseif type(state.RespawnAt) == "number" then
				available = (state.RespawnAt <= now)
			end
		end
		setOreNodeAvailable(node, available)
	end
end

local function detectPlayerZone(pos: Vector3): string
	if (pos - GameConfig.DungeonArenas.Trial).Magnitude < 110 then
		return "Trial"
	elseif (pos - GameConfig.DungeonArenas.Raid).Magnitude < 120 then
		return "Raid"
	end

	local mineSpawn = GameConfig.Worlds.MiningZone.SpawnPosition
	if math.abs(pos.X - mineSpawn.X) < 120 and pos.Z >= mineSpawn.Z - 60 and pos.Z <= mineSpawn.Z + 320 then
		return "MiningZone"
	end

	local combatWorlds: { Types.WorldId } = { "DragonBall", "OnePiece", "JujutsuKaisen" }
	for _, worldId in ipairs(combatWorlds) do
		local wCfg = (GameConfig.Worlds :: any)[worldId]
		if wCfg and wCfg.SpawnPosition and wCfg.BossPosition then
			local minX = math.min(wCfg.SpawnPosition.X, wCfg.BossPosition.X)
			local maxX = math.max(wCfg.SpawnPosition.X, wCfg.BossPosition.X)
			local minZ = math.min(wCfg.SpawnPosition.Z, wCfg.BossPosition.Z)
			local maxZ = math.max(wCfg.SpawnPosition.Z, wCfg.BossPosition.Z)
			if wCfg.MobZones then
				for _, mz in ipairs(wCfg.MobZones) do
					minX = math.min(minX, mz.X)
					maxX = math.max(maxX, mz.X)
					minZ = math.min(minZ, mz.Z)
					maxZ = math.max(maxZ, mz.Z)
				end
			end
			local padLeftX = if worldId == "DragonBall" then 580 else 300
			local padRightX = if worldId == "DragonBall" then 970 else 355
			local padZ = if worldId == "DragonBall" then 1050 else 350
			if pos.X >= minX - padLeftX and pos.X <= maxX + padRightX and pos.Z >= minZ - padZ and pos.Z <= maxZ + padZ then
				return worldId
			end
		end
	end

	return "Lobby"
end

-- ============================================================================
-- WORLD STATION INTERACTION (GLOWING GROUND RINGS + PROMPT/CLICK)
-- ============================================================================
local function openStationByType(stationType: string, worldAttr: any, stationPos: Vector3?)
	WorldAndVFXController.PlayLocalSFX("Button")
	if stationType == "Egg" then
		WorldStationModalsUI.ShowProximityEggPopup(worldAttr, stationPos)
	elseif stationType == "Evolution" then
		UIComponents.OpenModal("WorldStation", { Station = "Evolution" })
	elseif stationType == "PotentialTransfer" then
		UIComponents.OpenModal("WorldStation", { Station = "PotentialTransfer" })
	elseif stationType == "Craft" then
		UIComponents.OpenModal("WorldStation", { Station = "Craft", WorldId = worldAttr })
	elseif stationType == "Forge" then
		UIComponents.OpenModal("WorldStation", { Station = "Forge" })
	elseif stationType == "Mine" then
		if currentZoneId == "MiningZone" or not Workspace:FindFirstChild("MiningZone") then
			UIComponents.OpenModal("WorldStation", { Station = "Mine" })
		else
			task.spawn(function()
				local fn = Remotes.GetFunction(Remotes.FunctionNames.TeleportWorld)
				local ok, result = pcall(function()
					return fn:InvokeServer("MiningZone")
				end)
				if ok and type(result) == "table" then
					if not result.Success and type(result.Message) == "string" then
						UIComponents.ShowToast(result.Message, "Error")
					end
				else
					UIComponents.OpenModal("WorldStation", { Station = "Mine" })
				end
			end)
		end
	elseif stationType == "Trial" then
		UIComponents.OpenModal("WorldStation", { Station = "Trial" })
	elseif stationType == "Raid" then
		UIComponents.OpenModal("WorldStation", { Station = "Raid" })
	elseif stationType == "Teleport" then
		UIComponents.OpenModal("Teleport")
	elseif stationType == "Index" then
		UIComponents.OpenModal("Index")
	elseif stationType == "Store" then
		UIComponents.OpenModal("Store")
	end
end

local function bindStationInteractable(target: Instance, stationType: string, worldAttr: any, stationPos: Vector3?)
	if target:IsA("ProximityPrompt") then
		if stationType == "Egg" then
			target.Enabled = false
			connectedStationInteractables[target] = true
			return
		end
		if connectedStationInteractables[target] then
			return
		end
		connectedStationInteractables[target] = true
		target.Triggered:Connect(function(playerWhoTriggered: Player)
			if playerWhoTriggered == LocalPlayer then
				openStationByType(stationType, worldAttr, stationPos)
			end
		end)
	elseif target:IsA("ClickDetector") then
		if connectedStationInteractables[target] then
			return
		end
		connectedStationInteractables[target] = true
		target.MouseClick:Connect(function(playerWhoClicked: Player)
			if playerWhoClicked == LocalPlayer then
				openStationByType(stationType, worldAttr, stationPos)
			end
		end)
	end
end

local function registerStationInstance(inst: Instance)
	local stationAttr = inst:GetAttribute("StationType")
	if type(stationAttr) ~= "string" then
		return
	end
	local worldAttr = inst:GetAttribute("WorldId")

	local stationPos = Vector3.zero
	if not stationRings[inst] then
		local radius = 6.5
		local customRadius = inst:GetAttribute("TriggerRadius")
		if inst:IsA("BasePart") then
			stationPos = inst.Position
			if type(customRadius) == "number" then
				radius = customRadius
			else
				radius = math.clamp(math.max(inst.Size.X, inst.Size.Z) * 0.5 + 1.5, 5.5, 14)
			end
		elseif inst:IsA("Model") then
			stationPos = inst:GetPivot().Position
			local _, size = inst:GetBoundingBox()
			if type(customRadius) == "number" then
				radius = customRadius
			else
				radius = math.clamp(math.max(size.X, size.Z) * 0.5 + 1.5, 5.5, 14)
			end
		end

		if stationAttr == "Egg" then
			radius = 16
		end

		stationRings[inst] = {
			Instance = inst,
			StationType = stationAttr,
			WorldId = worldAttr,
			Position = stationPos,
			Radius = radius,
			IsPlayerInside = false,
		}
	else
		stationPos = stationRings[inst].Position
	end

	for _, child in ipairs(inst:GetDescendants()) do
		bindStationInteractable(child, stationAttr, worldAttr, stationPos)
	end
	if inst.Parent and inst.Parent:IsA("Model") then
		for _, sibling in ipairs(inst.Parent:GetDescendants()) do
			bindStationInteractable(sibling, stationAttr, worldAttr, stationPos)
		end
	end
end

local function scanStations()
	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:GetAttribute("StationType") ~= nil then
			registerStationInstance(desc)
		end
	end
end

local function clearActiveEggProximity()
	if activeEggRingInst then
		activeEggRingInst = nil
	end
	for _, entry in pairs(stationRings) do
		if entry.StationType == "Egg" then
			entry.IsPlayerInside = false
		end
	end
	if WorldStationModalsUI.IsProximityEggOpen() then
		WorldStationModalsUI.HideProximityEggPopup()
	end
end

local function checkStationRings(playerPos: Vector3)
	local nearestEggInst: Instance? = nil
	local nearestEggEntry: StationRingEntry? = nil
	local nearestEggDist = math.huge

	for inst, entry in pairs(stationRings) do
		if not inst.Parent then
			if activeEggRingInst == inst then
				activeEggRingInst = nil
				WorldStationModalsUI.HideProximityEggPopup()
			end
			stationRings[inst] = nil
			continue
		end

		local dx = playerPos.X - entry.Position.X
		local dz = playerPos.Z - entry.Position.Z
		local horizDist = math.sqrt(dx * dx + dz * dz)
		local vertDist = math.abs(playerPos.Y - entry.Position.Y)

		if entry.StationType == "Egg" then
			if horizDist <= entry.Radius and vertDist <= 12 and horizDist < nearestEggDist then
				nearestEggDist = horizDist
				nearestEggInst = inst
				nearestEggEntry = entry
			end
		else
			if not entry.IsPlayerInside then
				if horizDist <= entry.Radius and vertDist <= 10 then
					entry.IsPlayerInside = true
					openStationByType(entry.StationType, entry.WorldId, entry.Position)
				end
			else
				if horizDist > (entry.Radius + 2.0) or vertDist > 12 then
					entry.IsPlayerInside = false
				end
			end
		end
	end

	if nearestEggInst and nearestEggEntry then
		for inst, entry in pairs(stationRings) do
			if entry.StationType == "Egg" then
				entry.IsPlayerInside = (inst == nearestEggInst)
			end
		end
		if activeEggRingInst ~= nearestEggInst or not WorldStationModalsUI.IsProximityEggOpen() then
			activeEggRingInst = nearestEggInst
			WorldStationModalsUI.ShowProximityEggPopup(nearestEggEntry.WorldId, nearestEggEntry.Position)
		end
	elseif activeEggRingInst then
		local activeEntry = stationRings[activeEggRingInst]
		if not activeEntry or not activeEggRingInst.Parent then
			clearActiveEggProximity()
		else
			local dx = playerPos.X - activeEntry.Position.X
			local dz = playerPos.Z - activeEntry.Position.Z
			local horizDist = math.sqrt(dx * dx + dz * dz)
			local vertDist = math.abs(playerPos.Y - activeEntry.Position.Y)
			if horizDist > 18 or vertDist > 14 then
				clearActiveEggProximity()
			end
		end
	end
end

local function updateZoneBGM(pos: Vector3)
	local zone = detectPlayerZone(pos)
	if zone == currentZoneId then
		return
	end
	currentZoneId = zone

	local targetId = ZONE_BGM_IDS[zone] or ZONE_BGM_IDS.Lobby
	if type(targetId) ~= "string" or targetId == "" then
		if bgmSound and bgmSound.IsPlaying then
			bgmSound:Stop()
		end
		return
	end

	if not bgmSound then
		local s = Instance.new("Sound")
		s.Name = "WorldBGM"
		s.Looped = true
		s.Volume = currentSettings.BGMVolume * 0.4
		s.Parent = SoundService
		bgmSound = s
	end

	local realBGM = bgmSound :: Sound
	if realBGM.SoundId ~= targetId then
		realBGM:Stop()
		realBGM.SoundId = targetId
		realBGM.Volume = currentSettings.BGMVolume * 0.4
		pcall(function()
			realBGM:Play()
		end)
	end
end

-- ============================================================================
-- COMPACT 3-STEP TUTORIAL RIBBON + GROUND GUIDE BEAM
-- ============================================================================
local function cleanupTutorial()
	tutorialStep = 0
	if tutorialBeam then
		tutorialBeam:Destroy()
		tutorialBeam = nil
	end
	if tutorialAttach0 then
		tutorialAttach0:Destroy()
		tutorialAttach0 = nil
	end
	if tutorialAttach1 then
		tutorialAttach1:Destroy()
		tutorialAttach1 = nil
	end
	if tutorialTargetPart then
		tutorialTargetPart:Destroy()
		tutorialTargetPart = nil
	end
	if tutorialBannerFrame then
		tutorialBannerFrame:Destroy()
		tutorialBannerFrame = nil
		tutorialBannerLabel = nil
	end
end

local function ensureTutorialUI()
	if not tutorialBannerFrame then
		local hudLayer = UIComponents.GetHUDLayer()

		local banner = Instance.new("Frame")
		banner.Name = "TutorialGuideRibbon"
		banner.AnchorPoint = Vector2.new(0.5, 0)
		banner.Position = UDim2.new(0.5, 0, 0, 56)
		banner.Size = UDim2.fromOffset(470, 36)
		banner.BackgroundColor3 = AnimeTheme.Colors.ShellBgBottom
		banner.BackgroundTransparency = 0.14
		banner.BorderSizePixel = 0
		banner.ZIndex = 18
		banner.Parent = hudLayer

		AnimeTheme.AddCorner(banner, UDim.new(0.14, 0))
		AnimeTheme.AddGradient(banner, AnimeTheme.Colors.DeepSlate, AnimeTheme.Colors.ShellBg, 90)
		AnimeTheme.AddNeonStroke(banner, AnimeTheme.Colors.Units.Light, AnimeTheme.Colors.Units.Dark, 2.0)

		local label = Instance.new("TextLabel")
		label.Name = "TutorialText"
		label.Size = UDim2.new(1, -24, 1, -4)
		label.Position = UDim2.fromOffset(12, 2)
		label.BackgroundTransparency = 1
		label.Font = UITheme.Fonts.Primary
		label.TextSize = 14
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.TextColor3 = Color3.fromRGB(255, 248, 214)
		label.Text = ""
		label.ZIndex = 19
		label.Parent = banner
		AnimeTheme.ApplyTextConstraint(label, 9, 14)
		UIComponents.ApplyTextStroke(label, 1.8)

		tutorialBannerFrame = banner
		tutorialBannerLabel = label
	end

	if not tutorialTargetPart then
		local tp = Instance.new("Part")
		tp.Name = "TutorialTargetMarker"
		tp.Size = Vector3.new(1.5, 1.5, 1.5)
		tp.Transparency = 1
		tp.Anchored = true
		tp.CanCollide = false
		tp.Parent = Workspace
		tutorialTargetPart = tp

		local a1 = Instance.new("Attachment")
		a1.Parent = tp
		tutorialAttach1 = a1
	end
end

local function updateTutorialBeam(targetPos: Vector3?)
	local char = LocalPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root or not targetPos then
		if tutorialBeam then
			tutorialBeam.Enabled = false
		end
		return
	end

	ensureTutorialUI()
	if tutorialTargetPart then
		tutorialTargetPart.Position = Vector3.new(targetPos.X, math.max(2.5, targetPos.Y - 2.0), targetPos.Z)
	end

	if not tutorialAttach0 or tutorialAttach0.Parent ~= root then
		if tutorialAttach0 then
			tutorialAttach0:Destroy()
		end
		local a0 = Instance.new("Attachment")
		a0.Name = "TutorialPlayerAttach"
		a0.Position = Vector3.new(0, -2.2, 0)
		a0.Parent = root
		tutorialAttach0 = a0
	end

	if not tutorialBeam then
		local beam = Instance.new("Beam")
		beam.Name = "TutorialGuideBeam"
		beam.Width0 = 0.7
		beam.Width1 = 1.15
		beam.Segments = 10
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.Color = ColorSequence.new(Color3.fromRGB(255, 224, 92), Color3.fromRGB(56, 189, 248))
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(0.5, 0.45),
			NumberSequenceKeypoint.new(1, 0.25),
		})
		beam.Parent = Workspace
		tutorialBeam = beam
	end

	local realBeam = tutorialBeam :: Beam
	realBeam.Attachment0 = tutorialAttach0
	realBeam.Attachment1 = tutorialAttach1
	realBeam.Enabled = true
end

local function evaluateTutorialProgress()
	if not currentProfile then
		return
	end
	if currentProfile.CompletedTutorial then
		if tutorialStep > 0 or tutorialBannerFrame then
			cleanupTutorial()
		end
		return
	end

	local hasAnyUnit = false
	for _ in pairs(currentProfile.Units) do
		hasAnyUnit = true
		break
	end

	local hasEquippedSquad = #currentProfile.ActiveSquad > 0
	local monstersKilled = if currentProfile.Achievements then (tonumber(currentProfile.Achievements.MonstersKilled) or 0) else 0
	local hasKilled = monstersKilled > 0

	if not hasAnyUnit then
		tutorialStep = 1
		ensureTutorialUI()
		if tutorialBannerLabel then
			tutorialBannerLabel.Text = "Step 1/3: Visit an Egg Pedestal to hatch your first Hero!"
		end
		local char = LocalPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local targetPos = GameConfig.Gacha.Eggs.DragonBall.Position
		if root and root.Position.X < 250 then
			local lobby = Workspace:FindFirstChild("Lobby")
			local summon = if lobby then lobby:FindFirstChild("SummonAltarPortal") else nil
			if summon and summon:IsA("Model") and summon.PrimaryPart then
				targetPos = summon.PrimaryPart.Position + Vector3.new(0, 2, 0)
			else
				targetPos = Vector3.new(-82, 3, 68)
			end
		end
		updateTutorialBeam(targetPos)
	elseif not hasEquippedSquad then
		tutorialStep = 2
		ensureTutorialUI()
		if tutorialBannerLabel then
			tutorialBannerLabel.Text = "Step 2/3: Open Heroes Bag and equip a Hero to your Party!"
		end
		updateTutorialBeam(nil)
	elseif not (tutorialHasClickedAttack or hasKilled) then
		tutorialStep = 3
		ensureTutorialUI()
		if tutorialBannerLabel then
			tutorialBannerLabel.Text = "Step 3/3: Click or tap anywhere (or enter Tower Trial) to attack!"
		end
		local targetPos: Vector3? = nil
		for _, enemy in pairs(enemyVisuals) do
			targetPos = enemy.CurrentPos
			break
		end
		if not targetPos then
			local lobby = Workspace:FindFirstChild("Lobby")
			local trial = if lobby then lobby:FindFirstChild("TrialPortal", true) else nil
			if trial and trial:IsA("Model") and trial.PrimaryPart then
				targetPos = trial.PrimaryPart.Position + Vector3.new(0, 2, 0)
			elseif Workspace:FindFirstChild("DragonBall") then
				targetPos = GameConfig.Worlds.DragonBall.MobZones[1]
			end
		end
		updateTutorialBeam(targetPos)
	else
		if not tutorialCompletedSent then
			tutorialCompletedSent = true
			cleanupTutorial()
			task.spawn(function()
				local fn = Remotes.GetFunction(Remotes.FunctionNames.RetentionAction)
				pcall(function()
					fn:InvokeServer({ Action = "CompleteTutorial" })
				end)
			end)
		end
	end
end

local function applyProfileData(profile: Types.PlayerProfileData)
	currentProfile = profile
	if profile.Settings then
		WorldAndVFXController.ApplySettings(profile.Settings)
	end
	evaluateTutorialProgress()
end

function WorldAndVFXController.ApplySettings(settings: Types.PlayerSettings)
	currentSettings = settings
	if type((settings :: any).VFXQuality) == "string" then
		VFXEngine.SetVFXQuality((settings :: any).VFXQuality)
	end

	if bgmSound then
		bgmSound.Volume = math.clamp(settings.BGMVolume, 0, 1) * 0.4
	end

	for _, entry in pairs(unitVisuals) do
		if not entry.IsLocal then
			setModelVisibility(entry.Model, not settings.HideOtherUnits)
		end
		if entry.AuraFolder then
			local shouldShowAura = (not settings.HideAuras) and (entry.IsLocal or not settings.HideOtherUnits)
			setAuraVisibility(entry.AuraFolder, shouldShowAura)
		end
	end
end

function WorldAndVFXController.PlayLocalSFX(sfxName: string)
	if currentSettings.SFXVolume <= 0 then
		return
	end
	local assetId = SFX_IDS[sfxName]
	if type(assetId) ~= "string" or assetId == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = assetId
	sound.Volume = math.clamp(currentSettings.SFXVolume, 0, 1) * 0.6
	sound.Parent = SoundService
	pcall(function()
		sound:Play()
	end)
	task.delay(2.0, function()
		if sound and sound.Parent then
			sound:Destroy()
		end
	end)
end

local ATTACK_ANIM_DURATION = 0.25
local CLIENT_FORMATION_RADIUS = 4.0

local function computeClientFormationPos(cmdPos: Vector3, cmdLook: Vector3, slotIndex: number, totalSlots: number): Vector3
	local flatForward = Vector3.new(cmdLook.X, 0, cmdLook.Z)
	if flatForward.Magnitude < 0.01 then
		flatForward = Vector3.new(0, 0, -1)
	else
		flatForward = flatForward.Unit
	end
	local flatRight = Vector3.new(-flatForward.Z, 0, flatForward.X)

	local angle = 0
	if totalSlots > 1 then
		local halfSpread = math.rad(math.min(65, 25 * (totalSlots - 1)))
		local t = (slotIndex - 1) / (totalSlots - 1)
		angle = -halfSpread + (2 * halfSpread * t)
	end

	local radius = CLIENT_FORMATION_RADIUS + math.max(0, totalSlots - 3) * 0.7
	local offset = (-flatForward * math.cos(angle) + flatRight * math.sin(angle)) * radius
	return cmdPos + offset
end

local function applyJointTransform(handle: R15JointHandle?, offsetCF: CFrame, alpha: number)
	if not handle then
		return
	end
	if alpha >= 0.999 then
		handle.Motor.Transform = offsetCF
	else
		handle.Motor.Transform = handle.Motor.Transform:Lerp(offsetCF, alpha)
	end
end

local function updateUnitAnimatorLocomotion(entry: UnitVisualEntry)
	if CombatAnimator.IsUnitCasting(entry.Model) then
		return
	end
	local tracks = entry.AnimTracks
	if not tracks then
		return
	end

	if entry.IsKnockedOut then
		if tracks.CurrentLocomotion ~= "None" then
			if tracks.Idle and tracks.Idle.IsPlaying then
				pcall(function()
					tracks.Idle:Stop(0.1)
				end)
			end
			if tracks.Run and tracks.Run.IsPlaying then
				pcall(function()
					tracks.Run:Stop(0.1)
				end)
			end
			tracks.CurrentLocomotion = "None"
		end
		return
	end

	if entry.SmoothedSpeed >= 0.8 then
		if tracks.CurrentLocomotion ~= "Run" then
			if tracks.Idle and tracks.Idle.IsPlaying then
				pcall(function()
					tracks.Idle:Stop(0.18)
				end)
			end
			if tracks.Run then
				pcall(function()
					tracks.Run:Play(0.18)
				end)
			end
			tracks.CurrentLocomotion = "Run"
		end
		if tracks.Run and tracks.Run.IsPlaying then
			pcall(function()
				tracks.Run:AdjustSpeed(math.clamp(entry.SmoothedSpeed / 16, 0.8, 1.65))
			end)
		end
	else
		if tracks.CurrentLocomotion ~= "Idle" then
			if tracks.Run and tracks.Run.IsPlaying then
				pcall(function()
					tracks.Run:Stop(0.20)
				end)
			end
			if tracks.Idle then
				pcall(function()
					tracks.Idle:Play(0.20)
				end)
			end
			tracks.CurrentLocomotion = "Idle"
		end
	end
end

type R15PoseTransforms = {
	Root: CFrame,
	Waist: CFrame,
	Neck: CFrame,
	LeftShoulder: CFrame,
	RightShoulder: CFrame,
	LeftElbow: CFrame,
	RightElbow: CFrame,
	LeftHip: CFrame,
	RightHip: CFrame,
	LeftKnee: CFrame,
	RightKnee: CFrame,
}

local IDENTITY_R15_POSE: R15PoseTransforms = {
	Root = CFrame.identity,
	Waist = CFrame.identity,
	Neck = CFrame.identity,
	LeftShoulder = CFrame.identity,
	RightShoulder = CFrame.identity,
	LeftElbow = CFrame.identity,
	RightElbow = CFrame.identity,
	LeftHip = CFrame.identity,
	RightHip = CFrame.identity,
	LeftKnee = CFrame.identity,
	RightKnee = CFrame.identity,
}

local function applyR15PoseTransforms(joints: R15JointMap, pose: R15PoseTransforms, baseAlpha: number, slashAlpha: number?)
	local rightAlpha = slashAlpha or baseAlpha
	if joints.Waist then
		applyJointTransform(joints.Root, pose.Root, baseAlpha)
		applyJointTransform(joints.Waist, pose.Waist, rightAlpha)
	else
		applyJointTransform(joints.Root, pose.Root * pose.Waist, rightAlpha)
	end
	applyJointTransform(joints.Neck, pose.Neck, baseAlpha)
	applyJointTransform(joints.LeftShoulder, pose.LeftShoulder, baseAlpha)
	applyJointTransform(joints.RightShoulder, pose.RightShoulder, rightAlpha)
	applyJointTransform(joints.LeftElbow, pose.LeftElbow, baseAlpha)
	applyJointTransform(joints.RightElbow, pose.RightElbow, rightAlpha)
	applyJointTransform(joints.LeftHip, pose.LeftHip, baseAlpha)
	applyJointTransform(joints.RightHip, pose.RightHip, baseAlpha)
	applyJointTransform(joints.LeftKnee, pose.LeftKnee, baseAlpha)
	applyJointTransform(joints.RightKnee, pose.RightKnee, baseAlpha)
end

local function computeAttackSlashOffsets(atkElapsed: number): (CFrame, CFrame, number)
	local t = math.clamp(atkElapsed / ATTACK_ANIM_DURATION, 0, 1)
	local rPitch: number
	local rYaw: number
	local rRoll: number
	local elbowBend: number
	local waistTurn: number
	if t < 0.28 then
		local w = t / 0.28
		rPitch = math.rad(135 * w)
		rYaw = math.rad(-18 * w)
		rRoll = math.rad(20 * w)
		elbowBend = math.rad(14 + 28 * w)
		waistTurn = math.rad(-18 * w)
	else
		local s = math.clamp((t - 0.28) / 0.72, 0, 1)
		local slashEased = 1 - (1 - s) * (1 - s)
		rPitch = math.rad(135 - 120 * slashEased)
		rYaw = math.rad(-18 + 44 * slashEased)
		rRoll = math.rad(20 - 28 * slashEased)
		elbowBend = math.rad(42 - 30 * slashEased)
		waistTurn = math.rad(-18 + 40 * slashEased)
	end
	return CFrame.Angles(rPitch, rYaw, rRoll), CFrame.Angles(elbowBend, 0, 0), waistTurn
end

local function computeR15LocomotionPose(
	speed: number,
	elapsed: number,
	phaseOffset: number,
	rigScale: number,
	isEnemy: boolean
): R15PoseTransforms
	local moveThreshold = if isEnemy then 0.6 else 0.8
	if speed >= moveThreshold then
		local freq = if isEnemy
			then math.clamp(7.5 + speed * 0.25, 8.0, 13.5)
			else math.clamp(8.5 + speed * 0.30, 9.5, 16.0)
		local phase = elapsed * freq + phaseOffset
		local sinP = math.sin(phase)
		local cosP = math.cos(phase)
		local amp = if isEnemy
			then math.clamp(speed / 12, 0.45, 1.0)
			else math.clamp(speed / 14, 0.50, 1.15)
		local armSwing = sinP * math.rad((if isEnemy then 42 else 54) * amp)
		local legSwing = sinP * math.rad((if isEnemy then 38 else 48) * amp)
		local kneeScale = if isEnemy then 34 else 42
		local elbowBase = if isEnemy then 22 else 26
		local elbowFlex = if isEnemy then 22 else 28
		local splay = if isEnemy then 8 else 6

		return {
			Root = CFrame.new(0, math.abs(cosP) * (if isEnemy then 0.10 else 0.14) * rigScale * amp, 0)
				* CFrame.Angles(-math.rad((if isEnemy then 6 else 8) * amp), 0, 0),
			Waist = CFrame.Angles(-math.rad(5 * amp), -sinP * math.rad((if isEnemy then 7 else 8) * amp), 0),
			Neck = CFrame.Angles(math.rad((if isEnemy then 7 else 9) * amp), sinP * math.rad((if isEnemy then 4 else 5) * amp), 0),
			LeftShoulder = CFrame.Angles(-armSwing, 0, -math.rad(splay)),
			RightShoulder = CFrame.Angles(armSwing, 0, math.rad(splay)),
			LeftElbow = CFrame.Angles(math.rad(elbowBase) + math.max(0, -sinP) * math.rad(elbowFlex * amp), 0, 0),
			RightElbow = CFrame.Angles(math.rad(elbowBase) + math.max(0, sinP) * math.rad(elbowFlex * amp), 0, 0),
			LeftHip = CFrame.Angles(legSwing, 0, 0),
			RightHip = CFrame.Angles(-legSwing, 0, 0),
			LeftKnee = CFrame.Angles(-math.max(0, -sinP) * math.rad(kneeScale * amp), 0, 0),
			RightKnee = CFrame.Angles(-math.max(0, sinP) * math.rad(kneeScale * amp), 0, 0),
		}
	end

	local breathRate = if isEnemy then 2.4 else 2.6
	local swayRate = if isEnemy then 1.2 else 1.3
	local breath = math.sin(elapsed * breathRate + phaseOffset)
	local sway = math.cos(elapsed * swayRate + phaseOffset)
	local rootLift = if isEnemy then math.max(0, breath) * 0.04 else breath * 0.045
	local waistLift = if isEnemy then math.max(0, breath) * 0.03 else breath * 0.04
	local shoulderPitch = if isEnemy then math.rad(6) else 0
	local shoulderAmp = if isEnemy then 4.5 else 6.0
	local shoulderSplay = if isEnemy then 8.0 else 6.0
	local elbowIdle = if isEnemy then 18 else 14

	return {
		Root = CFrame.new(0, rootLift * rigScale, 0),
		Waist = CFrame.new(0, waistLift * rigScale, 0)
			* CFrame.Angles(-math.rad(if isEnemy then 3.0 else 2.0) + breath * math.rad(2.6), sway * math.rad(2.4), 0),
		Neck = CFrame.Angles(-breath * math.rad(2.0), -sway * math.rad(if isEnemy then 2.5 else 2.0), 0),
		LeftShoulder = CFrame.Angles(shoulderPitch + breath * math.rad(shoulderAmp), 0, -math.rad(shoulderSplay + breath * 1.6)),
		RightShoulder = CFrame.Angles(shoulderPitch - breath * math.rad(shoulderAmp), 0, math.rad(shoulderSplay + breath * 1.6)),
		LeftElbow = CFrame.Angles(math.rad(elbowIdle + breath * 2.8), 0, 0),
		RightElbow = CFrame.Angles(math.rad(elbowIdle - breath * 2.8), 0, 0),
		LeftHip = CFrame.Angles(0, 0, -math.rad(if isEnemy then 2.5 else 2.0)),
		RightHip = CFrame.Angles(0, 0, math.rad(if isEnemy then 2.5 else 2.0)),
		LeftKnee = CFrame.Angles(-math.rad(if isEnemy then 4.0 else 3.0), 0, 0),
		RightKnee = CFrame.Angles(-math.rad(if isEnemy then 4.0 else 3.0), 0, 0),
	}
end

-- PreAnimation Motor6D.Transform driver (serves as Attack Slash enhancer & zero-delay fallback while Animator clips stream)
local function stepUnitPreAnimation(entry: UnitVisualEntry, dt: number, elapsed: number, nowClock: number)
	if CombatAnimator.IsUnitCasting(entry.Model) then
		R15RigController.ResetTransforms(entry.Model)
		return
	end

	local joints = entry.Joints
	if not joints then
		return
	end

	local tracks = entry.AnimTracks
	local hasLoadedLocomotionClip = tracks ~= nil
		and ((tracks.Idle ~= nil and tracks.Idle.Length > 0) or (tracks.Run ~= nil and tracks.Run.Length > 0))
	local hasLoadedAttackClip = tracks ~= nil and tracks.Attack ~= nil and tracks.Attack.Length > 0

	local atkElapsed = nowClock - entry.AttackStartClock
	local isAttacking = (not entry.IsKnockedOut) and atkElapsed >= 0 and atkElapsed <= ATTACK_ANIM_DURATION

	-- When native R15 Animator clips are active, let Animator drive locomotion & WrapLayer deformation natively
	if hasLoadedLocomotionClip then
		if isAttacking and not hasLoadedAttackClip then
			local rShoulderCF, rElbowCF, waistTurn = computeAttackSlashOffsets(atkElapsed)
			applyJointTransform(joints.RightShoulder, rShoulderCF, 1)
			applyJointTransform(joints.RightElbow, rElbowCF, 1)
			local waistTarget = if joints.Waist
				then joints.Waist.Motor.Transform * CFrame.Angles(-math.rad(8), waistTurn, 0)
				else CFrame.identity
			applyJointTransform(joints.Waist, waistTarget, 1)
		end
		return
	end

	local animAlpha = math.clamp(dt * 18, 0, 1)
	if entry.IsKnockedOut then
		applyR15PoseTransforms(joints, IDENTITY_R15_POSE, animAlpha, nil)
		return
	end

	local unitScale = computeUnitWorldScale(GameConfig.Units[entry.UnitId])
	local pose = computeR15LocomotionPose(entry.SmoothedSpeed, elapsed, entry.PhaseOffset, unitScale, false)

	if isAttacking then
		local rShoulderCF, rElbowCF, waistTurn = computeAttackSlashOffsets(atkElapsed)
		local slashAlpha = math.clamp(dt * 38, 0, 1)
		pose.RightShoulder = rShoulderCF
		pose.RightElbow = rElbowCF
		pose.Waist = pose.Waist * CFrame.Angles(-math.rad(10), waistTurn, 0)
		applyR15PoseTransforms(joints, pose, animAlpha, slashAlpha)
		return
	end

	applyR15PoseTransforms(joints, pose, animAlpha, nil)
end

local function stepEnemyPreAnimation(entry: EnemyVisualEntry, dt: number, elapsed: number)
	local joints = entry.Joints
	if not joints then
		return
	end

	local animAlpha = math.clamp(dt * 14, 0, 1)
	local rigScale = if entry.IsBoss then BOSS_WORLD_SCALE else ENEMY_WORLD_SCALE
	local pose = computeR15LocomotionPose(entry.SmoothedSpeed, elapsed, entry.PhaseOffset, rigScale, true)
	applyR15PoseTransforms(joints, pose, animAlpha, nil)
end

function WorldAndVFXController.Init(controllers: any)
	_registeredControllers = controllers
end

function WorldAndVFXController.Start()
	if isStarted then
		return
	end
	isStarted = true

	ensureVisualContainers()
	scanAndBindOreNodes()
	scanStations()

	local pendingAssetUpgrade: { [string]: boolean } = {}
	local function scheduleUnitAssetUpgrade(assetKey: string)
		if pendingAssetUpgrade[assetKey] then
			return
		end
		pendingAssetUpgrade[assetKey] = true
		task.delay(0.08, function()
			pendingAssetUpgrade[assetKey] = nil
			upgradeFallbackUnitsForAssetKey(assetKey)
		end)
	end

	local function watchUnitsAssetFolder(unitsFolderAsset: Instance)
		for _, child in ipairs(unitsFolderAsset:GetChildren()) do
			if child:IsA("Model") then
				upgradeFallbackUnitsForAssetKey(child.Name)
			end
		end
		unitsFolderAsset.ChildAdded:Connect(function(child: Instance)
			if child:IsA("Model") then
				scheduleUnitAssetUpgrade(child.Name)
			end
		end)
		unitsFolderAsset.DescendantAdded:Connect(function(desc: Instance)
			if desc:IsA("Accessory") then
				local parent = desc.Parent
				if parent and parent:IsA("Model") and parent.Parent == unitsFolderAsset then
					scheduleUnitAssetUpgrade(parent.Name)
				end
			end
		end)
	end

	local existingAssets = ReplicatedStorage:FindFirstChild("Assets")
	local existingUnitsAsset = if existingAssets then existingAssets:FindFirstChild("Units") else nil
	if existingUnitsAsset then
		watchUnitsAssetFolder(existingUnitsAsset)
	else
		ReplicatedStorage.DescendantAdded:Connect(function(desc: Instance)
			if desc.Name == "Units" and desc.Parent and desc.Parent.Name == "Assets" and desc.Parent.Parent == ReplicatedStorage then
				watchUnitsAssetFolder(desc)
			end
		end)
	end

	Workspace.DescendantAdded:Connect(function(desc: Instance)
		if desc:GetAttribute("StationType") ~= nil then
			registerStationInstance(desc)
		elseif desc:IsA("ProximityPrompt") or desc:IsA("ClickDetector") then
			local parent = desc.Parent
			if parent then
				local sType = parent:GetAttribute("StationType")
				if type(sType) == "string" then
					local entry = stationRings[parent]
					local sPos = if entry
						then entry.Position
						elseif parent:IsA("BasePart") then parent.Position
						elseif parent:IsA("Model") then parent:GetPivot().Position
						else nil
					bindStationInteractable(desc, sType, parent:GetAttribute("WorldId"), sPos)
				end
			end
		elseif desc:GetAttribute("NodeId") ~= nil then
			scanAndBindOreNodes()
		end
	end)

	Remotes.GetEvent(Remotes.EventNames.CombatStateSync).OnClientEvent:Connect(onCombatStateSync)
	Remotes.GetEvent(Remotes.EventNames.MineStateSync).OnClientEvent:Connect(onMineStateSync)
	Remotes.GetEvent(Remotes.EventNames.PlayUnitSkill).OnClientEvent:Connect(onPlayUnitSkillEvent)

	-- Sync profile via central UIComponents bus
	UIComponents.EnsureProfileSyncStarted()
	local existingProfile = UIComponents.GetProfile()
	if existingProfile then
		applyProfileData(existingProfile)
	end
	UIComponents.OnProfileChanged(applyProfileData)

	-- Track click-to-attack for Tutorial Step 3 & [G] Skill Preview keybind
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if input.KeyCode == Enum.KeyCode.G then
			triggerGokuPreviewSkill()
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if tutorialStep == 3 then
				tutorialHasClickedAttack = true
				evaluateTutorialProgress()
			end
		end
	end)

	local elapsed = 0
	local auraElapsed = 0
	local ringCheckAccum = 0

	local towerHaloRings: { [Model]: { BasePivot: CFrame, Speed: number } } = {}
	local function registerHaloRing(inst: Instance)
		if inst:IsA("Model") and not towerHaloRings[inst] then
			towerHaloRings[inst] = {
				BasePivot = inst:GetPivot(),
				Speed = tonumber(inst:GetAttribute("SpinSpeed")) or 0.16,
			}
		end
	end
	for _, tagged in ipairs(CollectionService:GetTagged("TowerHaloRing")) do
		registerHaloRing(tagged)
	end
	CollectionService:GetInstanceAddedSignal("TowerHaloRing"):Connect(registerHaloRing)

	RunService.RenderStepped:Connect(function(dtRender: number)
		auraElapsed += dtRender
		for ringModel, info in pairs(towerHaloRings) do
			if not ringModel.Parent then
				towerHaloRings[ringModel] = nil
			else
				ringModel:PivotTo(info.BasePivot * CFrame.Angles(0, auraElapsed * info.Speed, 0))
			end
		end
		if currentSettings.HideAuras then
			return
		end
		for _, entry in pairs(unitVisuals) do
			local anim = entry.AuraAnim
			if anim and (entry.IsLocal or not currentSettings.HideOtherUnits) then
				local t = auraElapsed + entry.PhaseOffset
				local s = anim.Scale
				local mainBob = math.sin(t * 2.3) * (0.16 * s)
				for _, puffRef in ipairs(anim.Puffs) do
					local idx = puffRef.Index
					local base = puffRef.BaseOffset
					if idx == 1 then
						puffRef.Weld.C0 = CFrame.new(base.X, base.Y + mainBob, base.Z)
					else
						local orbitAng = t * 0.95 + (idx - 2) * math.pi
						local ox = math.cos(orbitAng) * (0.28 * s)
						local oz = math.sin(orbitAng) * (0.24 * s)
						local sideBob = math.sin(t * 2.6 + idx * 1.4) * (0.12 * s)
						puffRef.Weld.C0 = CFrame.new(base.X + ox, base.Y + mainBob + sideBob, base.Z + oz)
					end
				end

				local shaftPulse = 1 + 0.14 * math.sin(t * 2.8)
				anim.OuterBeam.Width0 = anim.OuterBaseW0 * shaftPulse
				anim.OuterBeam.Width1 = anim.OuterBaseW1 * (1 + 0.10 * math.sin(t * 2.8 + 0.6))
				local corePulse = 1 + 0.18 * math.sin(t * 3.6 + 1.1)
				anim.InnerBeam.Width0 = anim.InnerBaseW0 * corePulse
				anim.InnerBeam.Width1 = anim.InnerBaseW1 * corePulse

				anim.GroundHaloWeld.C0 = CFrame.new(0, anim.GroundHaloOffsetY, 0) * CFrame.Angles(0, t * 0.95, 0)
				local ringPulse = anim.BaseRingWidth * (1 + 0.14 * math.sin(t * 3.1))
				for _, rb in ipairs(anim.RingBeams) do
					rb.Width0 = ringPulse
					rb.Width1 = ringPulse
				end
			end
		end
	end)

	RunService.PreAnimation:Connect(function(dtSim: number)
		local nowClock = os.clock()
		for _, entry in pairs(unitVisuals) do
			stepUnitPreAnimation(entry, dtSim, elapsed, nowClock)
		end
		for _, entry in pairs(enemyVisuals) do
			stepEnemyPreAnimation(entry, dtSim, elapsed)
		end
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		ringCheckAccum += dt
		local unitLerpAlpha = math.clamp(dt * 12, 0, 1)
		local enemyLerpAlpha = math.clamp(dt * 14, 0, 1)
		local serverNow = os.clock() + serverClockOffset
		local nowClock = os.clock()

		local char = LocalPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local isLocalCommanderAlive = (root ~= nil) and (not hum or hum.Health > 0)

		-- Build ordered slot map for LocalPlayer's active squad for zero-latency 60 FPS formation tracking
		local localSlotByGUID: { [string]: number } = {}
		local totalLocalUnits = 0
		if isLocalCommanderAlive then
			if currentProfile and currentProfile.ActiveSquad then
				for _, guid in ipairs(currentProfile.ActiveSquad) do
					local uEntry = unitVisuals[guid]
					if uEntry and uEntry.IsLocal and not localSlotByGUID[guid] then
						totalLocalUnits += 1
						localSlotByGUID[guid] = totalLocalUnits
					end
				end
			end
			for guid, uEntry in pairs(unitVisuals) do
				if uEntry.IsLocal and not localSlotByGUID[guid] then
					totalLocalUnits += 1
					localSlotByGUID[guid] = totalLocalUnits
				end
			end
		end

		-- Option A: Move ONLY PrimaryPart.CFrame (never Model:PivotTo per frame) + native R15 Animator state switching
		for _, entry in pairs(unitVisuals) do
			if entry.IsLocal and not entry.IsKnockedOut and isLocalCommanderAlive and root then
				local slotIdx = localSlotByGUID[entry.GUID] or 1
				local formPos = computeClientFormationPos(
					root.Position,
					root.CFrame.LookVector,
					slotIdx,
					math.max(1, totalLocalUnits)
				)
				local atkTarget = entry.AttackTargetPos
				if atkTarget and (nowClock - entry.AttackStartClock) <= 0.6 then
					local toAtk = atkTarget - formPos
					local flatAtk = Vector3.new(toAtk.X, 0, toAtk.Z)
					if flatAtk.Magnitude > 1.8 and flatAtk.Magnitude <= 30 then
						formPos = formPos + flatAtk.Unit * math.min(2.6, flatAtk.Magnitude - 1.5)
					end
				end
				entry.TargetPos = formPos
			end

			local prevPos = entry.CurrentPos
			if (entry.CurrentPos - entry.TargetPos).Magnitude > 60 then
				entry.CurrentPos = entry.TargetPos
				prevPos = entry.TargetPos
			else
				entry.CurrentPos = entry.CurrentPos:Lerp(entry.TargetPos, unitLerpAlpha)
			end

			local stepDelta = entry.CurrentPos - prevPos
			local rawHorizSpeed = Vector3.new(stepDelta.X, 0, stepDelta.Z).Magnitude / math.max(dt, 1 / 240)
			if rawHorizSpeed > 120 then
				rawHorizSpeed = 0
			end
			entry.SmoothedSpeed += (rawHorizSpeed - entry.SmoothedSpeed) * math.clamp(dt * 14, 0, 1)

			local lookVec: Vector3? = nil
			local atkTarget = entry.AttackTargetPos
			if atkTarget and (nowClock - entry.AttackStartClock) <= 0.6 then
				lookVec = atkTarget - entry.CurrentPos
			elseif Vector3.new(stepDelta.X, 0, stepDelta.Z).Magnitude > 0.015 then
				lookVec = stepDelta
			else
				local toTarget = entry.TargetPos - entry.CurrentPos
				if Vector3.new(toTarget.X, 0, toTarget.Z).Magnitude > 0.18 then
					lookVec = toTarget
				elseif entry.IsLocal and isLocalCommanderAlive and root then
					lookVec = root.CFrame.LookVector
				end
			end
			if lookVec then
				local flatSq = lookVec.X * lookVec.X + lookVec.Z * lookVec.Z
				if flatSq > 0.0025 then
					local desiredYaw = math.atan2(-lookVec.X, -lookVec.Z)
					local yawDiff = math.atan2(math.sin(desiredYaw - entry.FacingYaw), math.cos(desiredYaw - entry.FacingYaw))
					entry.FacingYaw += yawDiff * math.clamp(dt * 14, 0, 1)
				end
			end

			local bobY = 0
			local rotCF = CFrame.Angles(0, entry.FacingYaw, 0)
			if entry.IsKnockedOut then
				bobY = -entry.SoleOffsetY * 0.65
				rotCF = rotCF * CFrame.Angles(math.rad(85), 0, 0)
				local remain = math.max(0, entry.ReviveAtClock - serverNow)
				entry.StatusLabel.TextColor3 = Color3.fromRGB(255, 138, 138)
				entry.StatusLabel.Text = string.format("Revive %.1fs", remain)
			end

			local floorY = resolveCachedFloorY(entry, entry.CurrentPos, nowClock)
			local targetRootCF = CFrame.new(entry.CurrentPos.X, floorY + entry.SoleOffsetY + bobY, entry.CurrentPos.Z) * rotCF
			local unitRoot = entry.RootPart or entry.Model.PrimaryPart
			if unitRoot then
				unitRoot.CFrame = targetRootCF
			else
				entry.Model:PivotTo(targetRootCF)
			end

			updateUnitAnimatorLocomotion(entry)
		end

		-- Smooth Enemy/Boss interpolation + floor alignment + subtle facing yaw + speed tracking for R15 stride
		for _, entry in pairs(enemyVisuals) do
			local prevPos = entry.CurrentPos
			if (entry.CurrentPos - entry.TargetPos).Magnitude > 60 then
				entry.CurrentPos = entry.TargetPos
				prevPos = entry.TargetPos
			else
				entry.CurrentPos = entry.CurrentPos:Lerp(entry.TargetPos, enemyLerpAlpha)
			end

			local stepDelta = entry.CurrentPos - prevPos
			local rawHorizSpeed = Vector3.new(stepDelta.X, 0, stepDelta.Z).Magnitude / math.max(dt, 1 / 240)
			if rawHorizSpeed > 120 then
				rawHorizSpeed = 0
			end
			entry.SmoothedSpeed += (rawHorizSpeed - entry.SmoothedSpeed) * math.clamp(dt * 12, 0, 1)

			if (stepDelta.X * stepDelta.X + stepDelta.Z * stepDelta.Z) > 0.0004 then
				local desiredYaw = math.atan2(-stepDelta.X, -stepDelta.Z)
				local yawDiff = math.atan2(math.sin(desiredYaw - entry.FacingYaw), math.cos(desiredYaw - entry.FacingYaw))
				entry.FacingYaw += yawDiff * math.clamp(dt * 12, 0, 1)
			end

			local floorY = resolveCachedFloorY(entry, entry.CurrentPos, nowClock)
			local bobY = if entry.Joints then 0 else math.sin(elapsed * 3.2 + entry.CurrentPos.Z) * 0.035
			local enemyCF = CFrame.new(entry.CurrentPos.X, floorY + entry.SoleOffsetY + bobY, entry.CurrentPos.Z)
				* CFrame.Angles(0, entry.FacingYaw, 0)
			local enemyRoot = entry.RootPart or entry.Model.PrimaryPart
			if enemyRoot then
				enemyRoot.CFrame = enemyCF
			else
				entry.Model:PivotTo(enemyCF)
			end
		end

		-- Zone BGM, Tutorial beam & 0.2s Station Ring proximity check
		if isLocalCommanderAlive and root then
			updateZoneBGM(root.Position)
			if tutorialStep == 1 or tutorialStep == 3 then
				evaluateTutorialProgress()
			end
			if ringCheckAccum >= 0.2 then
				ringCheckAccum = 0
				checkStationRings(root.Position)
			end
		else
			clearActiveEggProximity()
		end
	end)
end

return WorldAndVFXController
