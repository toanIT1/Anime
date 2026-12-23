--!strict

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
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
local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)

local ClientRoot = script.Parent.Parent
local UnitSkillVFXEngine = require(ClientRoot.Visuals.UnitSkillVFXEngine)
local CastLayers = require(ClientRoot.Visuals.CastLayers)
local UnitCombatMotion = require(ClientRoot.Visuals.UnitCombatMotion)
local VFXToolkit = require(ClientRoot.Visuals.VFXToolkit)
local CombatStatusVFX = require(ClientRoot.Visuals.CombatStatusVFX)
local CameraJuice = require(ClientRoot.Combat.CameraJuice)
local AnimeTheme = require(ClientRoot.UI.AnimeTheme)
local UITheme = require(ClientRoot.UI.UITheme)
local UIComponents = require(ClientRoot.UI.UIComponents)

local WorldAndVFXController = {}

local LocalPlayer = Players.LocalPlayer

type R15JointHandle = {
	Motor: Motor6D?,
	OrigC0: CFrame,
	AnimConstraint: AnimationConstraint?,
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

local UNIT_WORLD_SCALE = 1.0
local UNIT_SECRET_WORLD_SCALE = 1.0
local ENEMY_WORLD_SCALE = 1.0
local BOSS_WORLD_SCALE = 1.4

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
	SmoothedJointOffsets: { [string]: CFrame },
	CurrentPos: Vector3,
	TargetPos: Vector3,
	SmoothedSpeed: number,
	FacingYaw: number,
	LastYaw: number,
	SmoothedYawVel: number,
	PhaseOffset: number,
	StridePhase: number,
	AttackStartClock: number,
	AttackTargetPos: Vector3?,
	ComboStep: number,
	IsBlackFlashAttack: boolean,
	AttackVFXFired: boolean,
	CurrentMotionHoverY: number,
	CurrentMotionLungeZ: number,
	SkillStartClock: number,
	SkillTargetPos: Vector3?,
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
	WorldId: string,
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
	HitFlinchClock: number,
	Billboard: BillboardGui,
	HPFill: Frame,
	HPLabel: TextLabel,
}

type MineWorkerVisual = {
	ZoneIndex: number,
	UnitId: string,
	NodePos: Vector3,
	OreColor: Color3,
	Visual: UnitVisualEntry,
	NextSwingClock: number,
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
local mineWorkerVisuals: { MineWorkerVisual } = {}
local connectedStationInteractables: { [Instance]: boolean } = {}

local vfxFolder: Folder? = nil
local unitsFolder: Folder? = nil
local enemiesFolder: Folder? = nil

local bgmSound: Sound? = nil
local currentZoneId: string = ""
local serverClockOffset: number = 0

local tutorialStep: number = 0 -- 0 = inactive/done, 1..5 = active steps
local tutorialCompletedSent: boolean = false
local tutorialDismissedLocally: boolean = false
local lastObservedTutorialStep: number = 0
local tutorialBeam: Beam? = nil
local tutorialAttach0: Attachment? = nil
local tutorialAttach1: Attachment? = nil
local tutorialTargetPart: Part? = nil
local tutorialBannerFrame: Frame? = nil
local tutorialBannerLabel: TextLabel? = nil

-- Optional real audio asset overrides (no fake asset IDs)
local ZONE_BGM_IDS: { [string]: string } = {}
local SFX_IDS: { [string]: string } = {
	AnvilClink1 = "rbxassetid://9113133643",
	AnvilClink2 = "rbxassetid://9125361455",
	AnvilClink3 = "rbxassetid://94770719520666",
}
local residentClinkSounds: { [string]: Sound } = {}

task.spawn(function()
	local toPreload: { Instance } = {}
	for key, id in pairs(SFX_IDS) do
		local snd = Instance.new("Sound")
		snd.Name = "Resident_" .. key
		snd.SoundId = id
		snd.Parent = SoundService
		residentClinkSounds[key] = snd
		table.insert(toPreload, snd)
	end
	pcall(function()
		ContentProvider:PreloadAsync(toPreload)
	end)
end)

local focusedEnemyUID: string? = nil
local focusApproachOrigin: Vector3? = nil
local focusRingHub: Part? = nil
local focusRingDisc: Part? = nil
local focusTargetHighlight: Highlight? = nil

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
			existing:ClearAllChildren()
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

local function resolveFloorY(worldPos: Vector3): number
	return VFXToolkit.ResolveFloorY(worldPos)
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
		if desc:IsA("JointInstance") then
			local p0, p1 = desc.Part0, desc.Part1
			if not p0 or not p1 or not p0:IsDescendantOf(model) or not p1:IsDescendantOf(model) then
				continue
			end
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
		elseif desc:IsA("BillboardGui") or desc:IsA("ParticleEmitter") or desc:IsA("Beam") then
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
	-- Keep the sleek warm-gold cloud cleanly above the tallest crown/hair/horns with zero blinding glare
	local cloudBaseY = headTop + 1.15
	local sideCloudY = cloudBaseY - 0.12 * s

	local cloudOffsets = {
		{ Offset = Vector3.new(0, cloudBaseY, 0), Size = Vector3.new(1.61, 0.62, 1.37) * s, Color = Color3.fromRGB(186, 142, 62) },
		{ Offset = Vector3.new(-0.72 * s, sideCloudY, 0.12 * s), Size = Vector3.new(1.16, 0.52, 1.08) * s, Color = Color3.fromRGB(172, 130, 54) },
		{ Offset = Vector3.new(0.72 * s, sideCloudY, -0.12 * s), Size = Vector3.new(1.16, 0.52, 1.08) * s, Color = Color3.fromRGB(172, 130, 54) },
	}

	local mainCloud: Part? = nil
	local puffAnimRefs: { CloudPuffAnimRef } = {}
	for i, cfg in ipairs(cloudOffsets) do
		local puff = Instance.new("Part")
		puff.Name = "CloudPuff_" .. tostring(i)
		puff.Shape = Enum.PartType.Ball
		puff.Size = cfg.Size
		puff.Color = cfg.Color
		puff.Material = Enum.Material.SmoothPlastic
		puff.Transparency = 0.45
		puff.Reflectance = 0.08
		puff.CastShadow = false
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

	local outerW0 = 2.0 * s
	local outerW1 = 3.4 * s
	local outerBeam = Instance.new("Beam")
	outerBeam.Name = "OuterGoldenShaft"
	outerBeam.Attachment0 = topAttach
	outerBeam.Attachment1 = bottomAttach
	outerBeam.Texture = VFXAssets.Textures.Trail_1
	outerBeam.TextureMode = Enum.TextureMode.Wrap
	outerBeam.TextureLength = 8 * s
	outerBeam.TextureSpeed = 1.35
	outerBeam.Width0 = outerW0
	outerBeam.Width1 = outerW1
	outerBeam.FaceCamera = true
	outerBeam.LightEmission = 0.42
	outerBeam.LightInfluence = 0
	outerBeam.Color = ColorSequence.new(Color3.fromRGB(214, 162, 52), Color3.fromRGB(178, 124, 30))
	outerBeam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.64),
		NumberSequenceKeypoint.new(0.55, 0.80),
		NumberSequenceKeypoint.new(1, 0.96),
	})
	outerBeam.Parent = auraFolder

	local innerW0 = 0.85 * s
	local innerW1 = 1.45 * s
	local innerBeam = Instance.new("Beam")
	innerBeam.Name = "InnerDivineRay"
	innerBeam.Attachment0 = topAttach
	innerBeam.Attachment1 = bottomAttach
	innerBeam.Texture = VFXAssets.Textures.Trail_1
	innerBeam.TextureMode = Enum.TextureMode.Wrap
	innerBeam.TextureLength = 6 * s
	innerBeam.TextureSpeed = 1.80
	innerBeam.Width0 = innerW0
	innerBeam.Width1 = innerW1
	innerBeam.FaceCamera = true
	innerBeam.LightEmission = 0.46
	innerBeam.LightInfluence = 0
	innerBeam.Color = ColorSequence.new(Color3.fromRGB(238, 192, 82), Color3.fromRGB(178, 124, 30))
	innerBeam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.56),
		NumberSequenceKeypoint.new(0.6, 0.78),
		NumberSequenceKeypoint.new(1, 0.94),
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
	floorDisc.Size = Vector3.new(0.02, 3.6 * s, 3.6 * s)
	floorDisc.Color = Color3.fromRGB(196, 148, 56)
	floorDisc.Material = Enum.Material.SmoothPlastic
	floorDisc.Transparency = 0.78
	floorDisc.CastShadow = false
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

	local ringRadius = 2.15 * s
	local ringCurve = ringRadius * 1.333
	local ringAttFront = Instance.new("Attachment")
	ringAttFront.Name = "RingFront"
	ringAttFront.CFrame = CFrame.new(0, 0, -ringRadius) * CFrame.Angles(math.rad(90), 0, 0)
	ringAttFront.Parent = haloHub

	local ringAttBack = Instance.new("Attachment")
	ringAttBack.Name = "RingBack"
	ringAttBack.CFrame = CFrame.new(0, 0, ringRadius) * CFrame.Angles(math.rad(90), 0, 0)
	ringAttBack.Parent = haloHub

	local ringWidth = 0.24 * s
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
		rb.LightEmission = 0.40
		rb.Color = ColorSequence.new(Color3.fromRGB(214, 162, 52), Color3.fromRGB(178, 124, 30))
		rb.Transparency = NumberSequence.new(0.32)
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
		orb.Size = Vector3.new(0.20, 0.20, 0.20) * s
		orb.Color = Color3.fromRGB(214, 162, 52)
		orb.Material = Enum.Material.SmoothPlastic
		orb.Transparency = 0.25
		orb.CastShadow = false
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
	sparkles.Texture = VFXAssets.Textures.Star_1
	sparkles.Color = ColorSequence.new(Color3.fromRGB(214, 162, 52), Color3.fromRGB(178, 124, 30))
	sparkles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.24 * s),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkles.Lifetime = NumberRange.new(0.8, 1.3)
	sparkles.Rate = 8
	sparkles.Speed = NumberRange.new(1.3 * s, 2.6 * s)
	sparkles.EmissionDirection = Enum.NormalId.Bottom
	sparkles.LightEmission = 0.45
	sparkles.LightInfluence = 0
	sparkles.Parent = cloudPart

	local risingSparks = Instance.new("ParticleEmitter")
	risingSparks.Name = "GroundRisingSparks"
	risingSparks.Texture = VFXAssets.Textures.Star_1
	risingSparks.Color = ColorSequence.new(Color3.fromRGB(214, 162, 52), Color3.fromRGB(178, 124, 30))
	risingSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22 * s),
		NumberSequenceKeypoint.new(1, 0),
	})
	risingSparks.Lifetime = NumberRange.new(0.7, 1.25)
	risingSparks.Rate = 8
	risingSparks.Speed = NumberRange.new(1.5 * s, 2.9 * s)
	risingSparks.SpreadAngle = Vector2.new(16, 16)
	risingSparks.EmissionDirection = Enum.NormalId.Top
	risingSparks.LightEmission = 0.45
	risingSparks.LightInfluence = 0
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
		then UDim2.fromScale(2.55, 0.78)
		elseif bossFlag then UDim2.fromScale(3.40, 0.94)
		else UDim2.fromScale(2.45, 0.72)
	-- S-Rank units float a glowing cloud at headTopOffsetY + 0.90; keep full BillboardGui height cleanly above cloud
	local verticalClearance = if isUnit and isSRank
		then 2.10
		elseif isUnit then 0.48
		elseif bossFlag then 0.60
		else 0.42
	gui.StudsOffset = Vector3.new(0, headTopOffsetY + verticalClearance, 0)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = if bossFlag then 70 else 45
	if anchor then
		gui.Adornee = anchor
	end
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

local function spawnDamageNumber(
	position: Vector3,
	amount: number,
	isCrit: boolean?,
	isSkill: boolean?,
	customColor: Color3?,
	isBlackFlash: boolean?
)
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
	gui.Size = if isBlackFlash
		then UDim2.fromScale(2.55, 0.82)
		elseif isCrit or isSkill then UDim2.fromScale(2.0, 0.65)
		else UDim2.fromScale(1.45, 0.48)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = 45
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = UITheme.Fonts.Primary
	label.TextScaled = true

	local stroke = UIComponents.ApplyTextStroke(label, if isBlackFlash then 3.0 elseif isCrit or isSkill then 2.4 else 1.9)
	if isBlackFlash then
		stroke.Color = Color3.fromRGB(16, 4, 8)
	end

	local textColor = customColor
	if not textColor then
		if isBlackFlash then
			textColor = Color3.fromHex("#EF4444")
		elseif isCrit then
			textColor = UITheme.Colors.TextGold
		elseif isSkill then
			textColor = Color3.fromRGB(192, 132, 252)
		else
			textColor = UITheme.Colors.TextWhite
		end
	end
	label.TextColor3 = textColor :: Color3
	if isBlackFlash then
		label.Text = "BLACK FLASH! -" .. formatCompact(amount)
	else
		label.Text = (if isCrit then "CRIT! " else "") .. "-" .. formatCompact(amount)
	end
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

local function wrapR15Joint(inst: Instance?): R15JointHandle?
	if not inst then
		return nil
	end
	if inst:IsA("Motor6D") then
		return {
			Motor = inst,
			OrigC0 = inst.C0,
			AnimConstraint = nil,
		}
	elseif inst:IsA("AnimationConstraint") then
		inst.IsKinematic = true
		inst.Enabled = true
		return {
			Motor = nil,
			OrigC0 = CFrame.identity,
			AnimConstraint = inst,
		}
	end
	return nil
end

local function findR15Motor(model: Model, motorName: string, expectedLimbName: string): R15JointHandle?
	local limb = model:FindFirstChild(expectedLimbName, true)
	if limb then
		local directHandle = wrapR15Joint(limb:FindFirstChild(motorName))
		if directHandle then
			return directHandle
		end
	end

	local recursiveHandle = wrapR15Joint(model:FindFirstChild(motorName, true))
	if recursiveHandle then
		return recursiveHandle
	end

	for _, desc in ipairs(model:GetDescendants()) do
		if desc.Name == motorName then
			local descHandle = wrapR15Joint(desc)
			if descHandle then
				return descHandle
			end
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
					if child:IsA("Weld") or child:IsA("Motor6D") or child:IsA("WeldConstraint") then
						local p0, p1 = child.Part0, child.Part1
						if p0 and p1 and ((p1:IsDescendantOf(model) and not p1:IsDescendantOf(desc))
							or (p0:IsDescendantOf(model) and not p0:IsDescendantOf(desc))) then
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
		AnimConstraint = nil,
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
		local animator = hum:FindFirstChildOfClass("Animator")
		if animator then
			for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
				pcall(function()
					tr:Stop(0)
				end)
			end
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

	-- Extract joints and measure sole/head offsets AFTER ScaleTo so C0 and stud offsets match the active world scale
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
		elseif desc:IsA("AnimationConstraint") then
			desc.IsKinematic = true
			desc.Enabled = true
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

local function stopAllAnimatorTracksOnModel(model: Model)
	local hum = model:FindFirstChildOfClass("Humanoid")
	local animator = if hum then hum:FindFirstChildOfClass("Animator") else nil
	if animator then
		for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
			pcall(function()
				tr:Stop(0)
			end)
		end
	end
end

local function createEmptyJointOffsetMap(): { [string]: CFrame }
	local map: { [string]: CFrame } = {}
	for _, jName in ipairs(UnitCombatMotion.JOINT_NAMES) do
		map[jName] = CFrame.identity
	end
	return map
end

local function triggerUnitAttackVisual(entry: UnitVisualEntry, targetPos: any, forcedComboStep: number?, isBlackFlash: boolean?)
	local nowClk = os.clock()
	if (nowClk - entry.AttackStartClock) < 0.20 and not forcedComboStep then
		if typeof(targetPos) == "Vector3" then
			entry.AttackTargetPos = targetPos
		end
		return
	end
	if forcedComboStep then
		entry.ComboStep = math.clamp(forcedComboStep, 1, 4)
	elseif entry.AttackStartClock > 0 and (nowClk - entry.AttackStartClock) <= UnitCombatMotion.COMBO_RESET_SECONDS then
		entry.ComboStep = (entry.ComboStep % 4) + 1
	else
		entry.ComboStep = 1
	end
	entry.IsBlackFlashAttack = (isBlackFlash == true)
	entry.AttackStartClock = nowClk
	entry.AttackVFXFired = false
	if typeof(targetPos) == "Vector3" then
		entry.AttackTargetPos = targetPos
		if VFXToolkit.IsRangedProjectileUnit(entry.UnitId) and vfxFolder then
			if entry.IsLocal or not currentSettings.HideOtherVFX then
				local def = GameConfig.Units[entry.UnitId]
				local rigScale = computeUnitWorldScale(def)
				VFXToolkit.SpawnProjectile({
					Parent = vfxFolder :: Folder,
					UnitId = entry.UnitId,
					Origin = entry.CurrentPos + Vector3.new(0, 2.4 * rigScale, 0),
					Target = (targetPos :: Vector3) + Vector3.new(0, 2.0, 0),
					Color = if def then def.PrimaryColor else nil,
					AccentColor = if def then def.AccentColor else nil,
					RigScale = rigScale,
				})
			end
		end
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

	-- Stop any bundled AnimationTracks so Motor6D.C0 procedural 15-joint combat motion has 100% deterministic control
	stopAllAnimatorTracksOnModel(clonedModel)
	local animTracks: UnitAnimTracks? = nil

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

	if (not isLocal and currentSettings.HideOtherUnits) or LocalPlayer:GetAttribute("InFloor1Battle") == true then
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

	local unitId = tostring(rawState.UnitId or "Luffy")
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
		SmoothedJointOffsets = createEmptyJointOffsetMap(),
		CurrentPos = startPos,
		TargetPos = startPos,
		SmoothedSpeed = 0,
		FacingYaw = 0,
		LastYaw = 0,
		SmoothedYawVel = 0,
		PhaseOffset = computePhaseOffset(guid),
		StridePhase = computePhaseOffset(guid),
		AttackStartClock = -10,
		AttackTargetPos = nil,
		ComboStep = 1,
		IsBlackFlashAttack = false,
		AttackVFXFired = false,
		CurrentMotionHoverY = 0,
		CurrentMotionLungeZ = 0,
		SkillStartClock = -10,
		SkillTargetPos = nil,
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
	CastLayers.Reside(model, unitId, model:GetPivot().Position)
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
				CastLayers.Reside(model, entry.UnitId, model:GetPivot().Position)
				entry.RootPart = rootPart
				entry.SoleOffsetY = soleOffsetY
				entry.HeadTopOffsetY = headTopOffsetY
				entry.IsCatalogR15 = isR15
				entry.IsFromUnitsAsset = isFromUnitsAsset
				entry.IsArtistModel = isArtist
				entry.AccessoryCount = accCount
				entry.Joints = joints
				entry.AnimTracks = animTracks
				entry.SmoothedJointOffsets = createEmptyJointOffsetMap()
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

local function findEnemyDisplayInfo(enemyId: string, worldId: string, isBoss: boolean): (string, Color3)
	if enemyId == "Lobby_TrainingDummy" then
		return "Training Dummy", Color3.fromRGB(228, 178, 92)
	end
	for _, bossCfg in pairs(GameConfig.Tower.Bosses) do
		if bossCfg.BossId == enemyId then
			return "[BOSS] " .. bossCfg.Name, bossCfg.Color
		end
	end
	local unitDef = GameConfig.Units[enemyId]
	if unitDef then
		local prefix = if isBoss then "[BOSS] " else ""
		return prefix .. unitDef.Name, unitDef.PrimaryColor
	end
	local wInfo = GameConfig.SeriesInfo[worldId :: Types.AnimeSeries]
	if isBoss then
		return "[BOSS] " .. enemyId, if wInfo then wInfo.Color else Color3.fromRGB(255, 95, 115)
	end
	return enemyId, if wInfo then wInfo.Color else Color3.fromRGB(210, 120, 235)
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
		elseif desc:IsA("AnimationConstraint") then
			desc.IsKinematic = true
			desc.Enabled = true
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

local function buildTrainingDummyModel(name: string): Model
	local model = Instance.new("Model")
	model.Name = name

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2.6, 5.4, 2.2)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = true
	root.CFrame = CFrame.new(0, 2.7, 0)
	root.Parent = model

	local function addPiece(
		pieceName: string,
		shape: Enum.PartType,
		size: Vector3,
		offsetCF: CFrame,
		color: Color3,
		material: Enum.Material,
		canQuery: boolean?
	): Part
		local p = Instance.new("Part")
		p.Name = pieceName
		p.Shape = shape
		p.Size = size
		p.Color = color
		p.Material = material
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = canQuery == true
		p.Massless = true
		p.CFrame = root.CFrame * offsetCF
		p.Parent = model
		return p
	end

	-- Stone/Iron pedestal + oak sparring post + iron armor bands + glowing rune core
	addPiece("StoneBase", Enum.PartType.Cylinder, Vector3.new(0.45, 3.2, 3.2), CFrame.new(0, -2.48, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(58, 64, 78), Enum.Material.Slate, true)
	addPiece("IronBaseRim", Enum.PartType.Cylinder, Vector3.new(0.24, 3.55, 3.55), CFrame.new(0, -2.58, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(36, 42, 52), Enum.Material.Metal, false)
	addPiece("WoodenPost", Enum.PartType.Cylinder, Vector3.new(2.8, 0.72, 0.72), CFrame.new(0, -1.35, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(124, 82, 46), Enum.Material.Wood, true)

	addPiece("DummyTorso", Enum.PartType.Cylinder, Vector3.new(2.15, 1.85, 1.85), CFrame.new(0, 0.45, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(146, 98, 54), Enum.Material.WoodPlanks, true)
	addPiece("IronBandLower", Enum.PartType.Cylinder, Vector3.new(0.24, 1.98, 1.98), CFrame.new(0, -0.30, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(62, 70, 86), Enum.Material.Metal, true)
	addPiece("IronBandUpper", Enum.PartType.Cylinder, Vector3.new(0.28, 2.02, 2.02), CFrame.new(0, 1.05, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(62, 70, 86), Enum.Material.Metal, true)

	-- Rune crest & shoulder crossbar + iron helm
	addPiece("RuneCorePlate", Enum.PartType.Ball, Vector3.new(0.62, 0.62, 0.24), CFrame.new(0, 0.48, -0.92), Color3.fromRGB(56, 189, 248), Enum.Material.Neon, false)
	addPiece("ArmCrossbar", Enum.PartType.Cylinder, Vector3.new(3.75, 0.36, 0.36), CFrame.new(0, 0.85, 0), Color3.fromRGB(112, 74, 40), Enum.Material.Wood, true)
	addPiece("PauldronL", Enum.PartType.Ball, Vector3.new(0.92, 0.72, 0.92), CFrame.new(-1.25, 1.05, 0), Color3.fromRGB(72, 82, 102), Enum.Material.Metal, true)
	addPiece("PauldronR", Enum.PartType.Ball, Vector3.new(0.92, 0.72, 0.92), CFrame.new(1.25, 1.05, 0), Color3.fromRGB(72, 82, 102), Enum.Material.Metal, true)
	addPiece("DummyHead", Enum.PartType.Ball, Vector3.new(1.38, 1.45, 1.38), CFrame.new(0, 2.10, 0), Color3.fromRGB(164, 114, 66), Enum.Material.WoodPlanks, true)
	addPiece("IronHelm", Enum.PartType.Cylinder, Vector3.new(0.75, 1.48, 1.48), CFrame.new(0, 2.28, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(58, 66, 82), Enum.Material.Metal, true)
	addPiece("HelmVisorRune", Enum.PartType.Cylinder, Vector3.new(0.85, 0.14, 0.14), CFrame.new(0, 2.08, -0.68), Color3.fromRGB(250, 204, 21), Enum.Material.Neon, false)

	model.PrimaryPart = root
	return model
end

local function getOrCreateEnemyVisual(enemyUID: string, rawEnemy: any): EnemyVisualEntry
	local existing = enemyVisuals[enemyUID]
	if existing then
		return existing
	end
	ensureVisualContainers()

	local enemyId = tostring(rawEnemy.EnemyId or "Enemy")
	local isDummy = (enemyId == "Lobby_TrainingDummy") or (rawEnemy.IsTrainingDummy == true)
	local worldId = tostring(rawEnemy.Series or rawEnemy.WorldId or "DragonBall")
	local isBoss = rawEnemy.IsBoss == true
	local displayName, color = findEnemyDisplayInfo(enemyId, worldId, isBoss)
	local targetScale = if isDummy then 1.0 elseif isBoss then BOSS_WORLD_SCALE else ENEMY_WORLD_SCALE

	local model: Model? = nil
	if isDummy then
		model = buildTrainingDummyModel(enemyUID)
	else
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local enemyModels = if assets then assets:FindFirstChild("EnemyModels") else nil
		local template = if enemyModels then enemyModels:FindFirstChild(enemyId) else nil
		if template and template:IsA("Model") then
			model = template:Clone()
		else
			local unitTmpl = findUnitAssetTemplate(enemyId)
			if unitTmpl then
				model = unitTmpl:Clone()
			else
				model = createFallbackBlockyRig(enemyUID, color, Color3.fromRGB(38, 32, 46), 1.0, isBoss)
			end
		end
	end

	local realModel = model :: Model
	realModel.Name = "Enemy_" .. enemyUID
	local startPos: Vector3 = if typeof(rawEnemy.Position) == "Vector3" then rawEnemy.Position else Vector3.new(0, 5, 0)
	local rootPart: BasePart?
	local soleOffsetY: number
	local headTopOffsetY: number
	local joints: R15JointMap?
	if isDummy then
		rootPart = realModel.PrimaryPart
		soleOffsetY = 2.70
		headTopOffsetY = 2.75
		joints = nil
		local hitbox = Instance.new("Part")
		hitbox.Name = "ClickHitbox"
		hitbox.Size = Vector3.new(4.2, 5.8, 4.2)
		hitbox.Transparency = 1
		hitbox.Anchored = true
		hitbox.CanCollide = false
		hitbox.CanTouch = false
		hitbox.CanQuery = true
		hitbox.Massless = true
		if rootPart then
			hitbox.CFrame = rootPart.CFrame
			hitbox.Parent = realModel
		end
	else
		rootPart, soleOffsetY, headTopOffsetY, joints = prepareEnemyModelForWorld(realModel, startPos, targetScale, isBoss)
	end
	local initialFloorY = resolveFloorY(startPos)
	local initCF = CFrame.new(startPos.X, initialFloorY + soleOffsetY, startPos.Z)
	if rootPart and not isDummy then
		rootPart.CFrame = initCF
	else
		realModel:PivotTo(initCF)
	end
	realModel.Parent = enemiesFolder

	local billboard, hpFill, _, hpLabel = createOverheadHUD(
		realModel,
		displayName,
		if isDummy then Color3.fromRGB(251, 191, 36) elseif isBoss then UITheme.Colors.TextGold else Color3.fromRGB(255, 142, 142),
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
		HitFlinchClock = -10,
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

local function queryNearbyEnemies(originPos: Vector3, maxRange: number): (boolean, Vector3?, { Vector3 })
	local nearestPos: Vector3? = nil
	local nearestDist = maxRange
	local collected: { Vector3 } = {}
	for _, enemy in pairs(enemyVisuals) do
		if enemy.LastHP > 0 then
			local dist = (enemy.CurrentPos - originPos).Magnitude
			if dist <= maxRange then
				table.insert(collected, enemy.CurrentPos)
				if dist < nearestDist then
					nearestDist = dist
					nearestPos = enemy.CurrentPos
				end
			end
		end
	end
	return (nearestPos ~= nil), nearestPos, collected
end

-- Sample only on the five visual hooks. The server resolves damage independently.
local function weakestVisibleEnemy(center: Vector3, radius: number): Vector3?
	local point: Vector3? = nil
	local fraction = math.huge
	local closest = math.huge
	for _, enemy in enemyVisuals do
		local hp = enemy.LastHP / math.max(enemy.MaxHP, 1)
		local d = enemy.CurrentPos - center
		local range = d.X * d.X + d.Z * d.Z
		if hp > 0 and range <= radius * radius and (hp < fraction or (hp == fraction and range < closest)) then
			point, fraction, closest = enemy.CurrentPos, hp, range
		end
	end
	return point
end

local function triggerUnitSkillShowcase(
	entry: UnitVisualEntry,
	explicitTargetPos: Vector3?,
	castMeta: { CastId: string?, BattleId: number?, StartsAt: number?, ArenaId: string?, TargetGUIDs: { string }? }?
): boolean
	if entry.IsKnockedOut then
		return false
	end
	if (not entry.IsLocal) and currentSettings.HideOtherVFX then
		return true
	end

	local nowClock = os.clock()
	local skillDur = UnitSkillVFXEngine.GetSkillDuration(entry.UnitId)
	if (nowClock - entry.SkillStartClock) < (skillDur * 0.92) then
		return true
	end

	ensureVisualContainers()
	local targetFolder = vfxFolder :: Folder

	local _, nearestEnemyPos, allEnemyPositions = queryNearbyEnemies(entry.CurrentPos, 95)
	local allyPositions: { Vector3 }? = nil
	if entry.UnitId == "Chopper" or entry.UnitId == "Sakura" or entry.UnitId == "Bulma" or entry.UnitId == "MajinBuu" then
		local positions = {}
		for _, ally in unitVisuals do
			if ally.OwnerUserId == entry.OwnerUserId and not ally.IsKnockedOut then
				table.insert(positions, ally.CurrentPos)
			end
		end
		allyPositions = positions
	end
	local resolvedTarget: Vector3
	if typeof(explicitTargetPos) == "Vector3" then
		resolvedTarget = explicitTargetPos :: Vector3
	elseif nearestEnemyPos then
		resolvedTarget = nearestEnemyPos
	else
		local look = CFrame.Angles(0, entry.FacingYaw, 0).LookVector
		resolvedTarget = entry.CurrentPos + Vector3.new(look.X, 0, look.Z).Unit * 26
	end

	entry.SkillStartClock = nowClock
	entry.SkillTargetPos = resolvedTarget
	if not UnitSkillVFXEngine.IsSupportedUnit(entry.UnitId) then
		triggerUnitAttackVisual(entry, resolvedTarget)
		return true
	end
	entry.AttackStartClock = -10
	stopAllAnimatorTracksOnModel(entry.Model)

	local def = GameConfig.Units[entry.UnitId]
	local rigScale = computeUnitWorldScale(def)
	local castScope = VFXToolkit.CreateVisualScope(
		if castMeta and castMeta.CastId then string.format("%d:%s", castMeta.BattleId or 0, castMeta.CastId) else (entry.UnitId .. ":" .. tostring(nowClock))
	)
	UnitSkillVFXEngine.PlayGojoSkillVFX({
		UnitId = entry.UnitId,
		UnitModel = entry.Model,
		VFXFolder = targetFolder,
		ResolveFloorY = resolveFloorY,
		StartPos = entry.CurrentPos,
		FacingYaw = entry.FacingYaw,
		TargetPos = resolvedTarget,
		EnemyPositions = allEnemyPositions,
		AllyPositions = allyPositions,
		WeakestEnemyAt = if entry.UnitId == "Muzan" then weakestVisibleEnemy else nil,
		RigScale = rigScale,
		SoleOffsetY = entry.SoleOffsetY,
		HeadTopOffsetY = entry.HeadTopOffsetY,
		IsLocal = entry.IsLocal,
		CastId = if castMeta then castMeta.CastId else nil,
		BattleId = if castMeta then castMeta.BattleId else nil,
		StartsAt = if castMeta then castMeta.StartsAt else nil,
		ArenaId = if castMeta then castMeta.ArenaId else nil,
		TargetGUIDs = if castMeta then castMeta.TargetGUIDs else nil,
		VFXScope = castScope,
		Quality = VFXToolkit.GetVFXQuality(),
		OnPlaySFX = if entry.IsLocal then function(name: string)
			WorldAndVFXController.PlayLocalSFX(name)
		end else nil,
	})
	return true
end

function WorldAndVFXController.TriggerGojoSkillShowcase(targetUnitIdOrGuid: string?): number
	local triggered = 0
	for _, entry in pairs(unitVisuals) do
		if entry.IsLocal and not entry.IsKnockedOut then
			if targetUnitIdOrGuid == nil or entry.UnitId == targetUnitIdOrGuid or entry.GUID == targetUnitIdOrGuid then
				entry.SkillStartClock = -10
				if triggerUnitSkillShowcase(entry, nil) then
					triggered += 1
				end
			end
		end
	end
	return triggered
end

local previewGokuEntry: UnitVisualEntry? = nil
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

	-- Prefer an active local Goku unit in squad
	local gokuEntry: UnitVisualEntry? = nil
	for _, entry in pairs(unitVisuals) do
		if entry.IsLocal and not entry.IsKnockedOut and entry.UnitId == "Goku" then
			gokuEntry = entry
			break
		end
	end

	if gokuEntry then
		local realEntry = gokuEntry :: UnitVisualEntry
		local targetPos = resolveNearestEnemyTargetPos(realEntry.CurrentPos, lookFwd)
		realEntry.SkillStartClock = -10
		triggerUnitSkillShowcase(realEntry, targetPos)
		UIComponents.ShowToast("Preview: " .. GameConfig.Units.Goku.SkillName .. " [G]", "Info")
		return
	end

	-- No active Goku in squad: spawn/reuse a temporary Goku preview rig 6 studs beside the player
	if not charRoot then
		return
	end
	ensureVisualContainers()

	local rightVec = Vector3.new(charRoot.CFrame.RightVector.X, 0, charRoot.CFrame.RightVector.Z)
	rightVec = if rightVec.Magnitude < 0.01 then Vector3.new(1, 0, 0) else rightVec.Unit
	local spawnXZ = charRoot.Position + rightVec * 6.0
	local floorY = resolveFloorY(spawnXZ)
	local flatLook = Vector3.new(lookFwd.X, 0, lookFwd.Z)
	flatLook = if flatLook.Magnitude < 0.01 then Vector3.new(0, 0, -1) else flatLook.Unit
	local previewYaw = math.atan2(-flatLook.X, -flatLook.Z)

	if not previewGokuEntry or not previewGokuEntry.Model.Parent then
		local guid = "Preview_Goku"
		local startPos = Vector3.new(spawnXZ.X, floorY, spawnXZ.Z)
		local cloned, preRoot, soleY, headY, isR15, isFromAsset, isArtist, accCount, joints, animTracks, billboard, hpFill, shieldFill, statusLabel, auraFolder, auraAnim =
			buildUnitVisualInstance(guid, "Goku", "Goku", "A", true, startPos, previewYaw)
		cloned.Name = guid
		previewGokuEntry = {
			GUID = guid,
			UnitId = "Goku",
			OwnerUserId = LocalPlayer.UserId,
			IsLocal = true,
			Potential = "A",
			Model = cloned,
			RootPart = preRoot,
			SoleOffsetY = soleY,
			HeadTopOffsetY = headY,
			CachedFloorY = floorY,
			LastFloorSamplePos = startPos,
			NextFloorCheckClock = now + 0.15,
			IsCatalogR15 = isR15,
			IsFromUnitsAsset = isFromAsset,
			IsArtistModel = isArtist,
			AccessoryCount = accCount,
			Joints = joints,
			AnimTracks = animTracks,
			SmoothedJointOffsets = createEmptyJointOffsetMap(),
			CurrentPos = startPos,
			TargetPos = startPos,
			SmoothedSpeed = 0,
			FacingYaw = previewYaw,
			LastYaw = previewYaw,
			SmoothedYawVel = 0,
			PhaseOffset = 0,
			StridePhase = 0,
			AttackStartClock = -10,
			AttackTargetPos = nil,
			ComboStep = 1,
			IsBlackFlashAttack = false,
			AttackVFXFired = false,
			CurrentMotionHoverY = 0,
			CurrentMotionLungeZ = 0,
			SkillStartClock = -10,
			SkillTargetPos = nil,
			IsKnockedOut = false,
			ReviveAtClock = 0,
			LastClickCharge = 0,
			Billboard = billboard,
			HPFill = hpFill,
			ShieldFill = shieldFill,
			StatusLabel = statusLabel,
			AuraFolder = auraFolder,
			AuraAnim = auraAnim,
		}
	end

	local pEntry = previewGokuEntry :: UnitVisualEntry
	local originPos = Vector3.new(spawnXZ.X, floorY, spawnXZ.Z)
	local targetPos = resolveNearestEnemyTargetPos(originPos, flatLook)
	local toTarget = targetPos - originPos
	local yaw = if Vector3.new(toTarget.X, 0, toTarget.Z).Magnitude > 0.05
		then math.atan2(-toTarget.X, -toTarget.Z)
		else previewYaw

	pEntry.CurrentPos = originPos
	pEntry.TargetPos = originPos
	pEntry.CachedFloorY = floorY
	pEntry.FacingYaw = yaw
	pEntry.SkillStartClock = -10
	local rootCF = CFrame.new(originPos.X, floorY + pEntry.SoleOffsetY, originPos.Z) * CFrame.Angles(0, yaw, 0)
	if pEntry.RootPart then
		pEntry.RootPart.CFrame = rootCF
	else
		pEntry.Model:PivotTo(rootCF)
	end
	pEntry.CurrentMotionHoverY = 0
	pEntry.CurrentMotionLungeZ = 0
	pEntry.SmoothedSpeed = 0

	triggerUnitSkillShowcase(pEntry, targetPos)
	UIComponents.ShowToast("Preview: " .. GameConfig.Units.Goku.SkillName .. " [G]", "Info")
end

local castHistory: { [string]: { Id: string, Battle: number, Start: number } } = {}

local function effectPosition(key: unknown): Vector3?
	if type(key) ~= "string" then return nil end
	local prefix, id = string.sub(key, 1, 2), string.sub(key, 3)
	local actor = if prefix == "U:" then unitVisuals[id] elseif prefix == "E:" then enemyVisuals[id] else nil
	if not actor then return nil end
	local pos = actor.CurrentPos
	return Vector3.new(pos.X, actor.CachedFloorY, pos.Z)
end

local function onCombatEffect(payload: any)
	if type(payload) ~= "table" then return end
	if vfxFolder then
		local effect = payload
		if payload.OwnerKey or payload.Target then
			effect = table.clone(payload)
			effect.EntityGUID = payload.OwnerKey or payload.Target
			effect.Position = effectPosition(effect.EntityGUID) or payload.Position
			effect.TargetPosition = effectPosition(payload.TargetKey)
			effect.StatusKey = payload.Id or payload.StatusKey
			if type(payload.Source) == "string" and string.sub(payload.Source, 1, 2) == "U:" then
				local caster = unitVisuals[string.sub(payload.Source, 3)]
				if caster then effect.SourceUnit = caster.UnitId end
			end
			if type(payload.EndsAt) == "number" then
				effect.Duration = math.max(0, payload.EndsAt - workspace:GetServerTimeNow())
			end
		end
		CombatStatusVFX.Handle(effect, vfxFolder)
	end
	if payload.Kind ~= "CastCancelled" then return end
	local guid = payload.CasterGUID
	if type(guid) ~= "string" or type(payload.CastId) ~= "string" then return end
	UnitSkillVFXEngine.CancelCast(if type(payload.BattleId) == "number" then payload.BattleId else nil, payload.CastId)
	local last = castHistory[guid]
	if last and last.Id == payload.CastId and last.Battle == payload.BattleId then
		local entry = unitVisuals[guid]
		if entry then entry.SkillStartClock = -10 end
	end
end

local function onPlayUnitSkillEvent(payload: any)
	if type(payload) ~= "table" or type(payload.CasterGUID) ~= "string" then
		return
	end
	local entry = unitVisuals[payload.CasterGUID]
	if not entry or entry.IsKnockedOut then
		return
	end
	if payload.UnitId ~= nil and payload.UnitId ~= entry.UnitId then
		return
	end
	local elapsed = 0
	if type(payload.CastId) == "string" and type(payload.BattleId) == "number" and type(payload.StartsAt) == "number" then
		if payload.ArenaId ~= "Lobby" and payload.ArenaId ~= LocalPlayer:GetAttribute("ArenaId") then return end
		local last = castHistory[payload.CasterGUID]
		if last and (last.Battle > payload.BattleId or (last.Battle == payload.BattleId
			and (last.Id == payload.CastId or last.Start >= payload.StartsAt))) then return end
		elapsed = math.max(0, workspace:GetServerTimeNow() - payload.StartsAt)
		if type(payload.Duration) == "number" and elapsed >= payload.Duration then return end
		castHistory[payload.CasterGUID] = { Id = payload.CastId, Battle = payload.BattleId, Start = payload.StartsAt }
		entry.SkillStartClock = -10
	end
	local pos = payload.TargetPos or payload.Position
	local castMeta: { CastId: string?, BattleId: number?, StartsAt: number?, ArenaId: string?, TargetGUIDs: { string }? }? = if type(payload.CastId) == "string" then {
		CastId = payload.CastId :: string,
		BattleId = if type(payload.BattleId) == "number" then payload.BattleId :: number else nil,
		StartsAt = if type(payload.StartsAt) == "number" then payload.StartsAt :: number else nil,
		ArenaId = if type(payload.ArenaId) == "string" then payload.ArenaId :: string else nil,
		TargetGUIDs = if type(payload.TargetGUIDs) == "table" then payload.TargetGUIDs :: { string } else nil,
	} else nil
	if triggerUnitSkillShowcase(entry, if typeof(pos) == "Vector3" then pos else nil, castMeta) then
		entry.SkillStartClock -= elapsed
	end
end

local function updateUnitState(guid: string, rawState: any, ownerUserId: number)
	local entry = getOrCreateUnitVisual(guid, rawState, ownerUserId)
	if typeof(rawState.Position) == "Vector3" then
		entry.TargetPos = rawState.Position
	end

	local maxHP = math.max(1, tonumber(rawState.MaxHP) or 100)
	local curHP = math.clamp(tonumber(rawState.CurrentHP) or 0, 0, maxHP)
	local shieldHP = math.max(0, tonumber(rawState.ShieldHP) or 0)

	entry.IsKnockedOut = rawState.IsKnockedOut == true or curHP <= 0
	entry.ReviveAtClock = tonumber(rawState.ReviveAtClock) or 0

	local hpRatio = curHP / maxHP
	entry.HPFill.Size = UDim2.fromScale(hpRatio, 1)
	local shieldRatio = math.clamp(shieldHP / maxHP, 0, 1)
	entry.ShieldFill.Size = UDim2.fromScale(shieldRatio, 1)

	local clickCharge = math.clamp(math.floor(tonumber(rawState.ClickCharge) or 0), 0, 8)
	if (not entry.IsLocal) and clickCharge > entry.LastClickCharge and not entry.IsKnockedOut then
		local nowClk = os.clock()
		if (nowClk - entry.AttackStartClock) > 0.25 then
			local step = ((clickCharge - 1) % 4) + 1
			local isJJKBlackFlash = (string.sub(entry.UnitId, 1, 4) == "JJK_") and (math.random() < 0.10)
			triggerUnitAttackVisual(entry, nil, step, isJJKBlackFlash)
		end
	end
	entry.LastClickCharge = clickCharge

	if not entry.IsKnockedOut then
		entry.StatusLabel.TextColor3 = if clickCharge >= 8 then Color3.fromRGB(250, 204, 21) else Color3.fromRGB(150, 225, 255)
		entry.StatusLabel.Text = if clickCharge >= 8 then "SKILL READY" else string.format("ATK %d/8", clickCharge)
	end
end

local function onCombatStateSync(payload: any)
	if type(payload) ~= "table" then
		return
	end

	if type(payload.ServerClock) == "number" then
		serverClockOffset = payload.ServerClock - os.clock()
		for guid in castHistory do
			if not unitVisuals[guid] then castHistory[guid] = nil end
		end
	elseif type(payload.Clock) == "number" then
		serverClockOffset = payload.Clock - os.clock()
	end

	local nextFocused = if type(payload.FocusedEnemyUID) == "string" and payload.FocusedEnemyUID ~= ""
		then payload.FocusedEnemyUID
		else nil
	if nextFocused ~= focusedEnemyUID then
		focusedEnemyUID = nextFocused
		if nextFocused then
			local char = LocalPlayer.Character
			local cmdRoot = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			focusApproachOrigin = if cmdRoot then cmdRoot.Position else nil
		else
			focusApproachOrigin = nil
			for _, uEntry in pairs(unitVisuals) do
				if uEntry.IsLocal then
					uEntry.AttackTargetPos = nil
				end
			end
		end
	end

	local seenUnits: { [string]: boolean } = {}
	local seenEnemies: { [string]: boolean } = {}

	local squadSource = payload.SquadStates or payload.Units or payload.Squad or payload.MySquad
	if type(squadSource) == "table" then
		for key, item in pairs(squadSource :: { [string]: { [string]: unknown } }) do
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
				for uKey, item in pairs(playerUnits :: { [string]: { [string]: unknown } }) do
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
		for key, rawEnemy in pairs(enemySource :: { [string]: { [string]: unknown } }) do
			if type(rawEnemy) == "table" then
				local uid = tostring(rawEnemy.EnemyUID or key)
				seenEnemies[uid] = true
				local entry = getOrCreateEnemyVisual(uid, rawEnemy)
				if typeof(rawEnemy.Position) == "Vector3" then
					entry.TargetPos = rawEnemy.Position
				end
				local maxHP = math.max(1, tonumber(rawEnemy.MaxHP) or entry.MaxHP)
				local curHP = math.max(0, tonumber(rawEnemy.CurrentHP) or 0)
				if curHP < entry.LastHP then
					entry.HitFlinchClock = os.clock()
					if not payload.DamageEvents and not payload.DamageNumbers then
						local delta = entry.LastHP - curHP
						spawnDamageNumber(Vector3.new(entry.CurrentPos.X, entry.CachedFloorY + entry.SoleOffsetY, entry.CurrentPos.Z), delta, false, false, nil, false)
					end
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
		-- PlayUnitSkill owns casts. Damage sync may contain several hits for one cast.
		for _, raw in ipairs(events) do
			if type(raw) == "table" then
				local ev = raw :: { [string]: unknown }
				local pos = ev.Position or ev.TargetPos
				local isBF = ev.IsBlackFlash == true
				if type(ev.TargetEnemyUID) == "string" then
					local hitEnemy = enemyVisuals[ev.TargetEnemyUID]
					if hitEnemy then
						hitEnemy.HitFlinchClock = os.clock()
					end
				end
				if not ev.IsSkill and type(ev.AttackerUnitGUID) == "string" then
					local attacker = unitVisuals[ev.AttackerUnitGUID]
					if attacker and not attacker.IsKnockedOut then
						local step = if type(ev.ComboStep) == "number" then ev.ComboStep else nil
						triggerUnitAttackVisual(attacker, pos, step, isBF)
					end
				end
				local amount = tonumber(ev.Damage or ev.Amount) or 0
				if typeof(pos) == "Vector3" and amount > 0 then
					local color = if typeof(ev.Color) == "Color3" then ev.Color else nil
					spawnDamageNumber(pos, amount, ev.IsCrit == true, ev.IsSkill == true, color, isBF)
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

local function clearMineWorkerVisuals()
	for _, w in ipairs(mineWorkerVisuals) do
		if w.Visual and w.Visual.Model and w.Visual.Model.Parent then
			w.Visual.Model:Destroy()
		end
	end
	table.clear(mineWorkerVisuals)
end

local function rebuildMineWorkersFromPayload(payload: any)
	clearMineWorkerVisuals()
	if type(payload) ~= "table" or type(payload.Zones) ~= "table" then
		return
	end
	ensureVisualContainers()

	local nowClock = os.clock()
	for zoneIndex = 1, 3 do
		local zoneState = payload.Zones[zoneIndex] or payload.Zones[tostring(zoneIndex)]
		local zoneCfg = GameConfig.Mining.Zones[zoneIndex]
		if type(zoneState) == "table" and zoneState.Unlocked and type(zoneState.Workers) == "table" and zoneCfg then
			local nodePositions = zoneCfg.NodePositions
			local primaryOre = zoneCfg.Ores[1]
			local secondaryOre = zoneCfg.Ores[2] or primaryOre
			for wIdx, worker in ipairs(zoneState.Workers) do
				if type(worker) == "table" and type(worker.UnitId) == "string" then
					local nodeIndex = ((wIdx - 1) % #nodePositions) + 1
					local nodePos: Vector3 = nodePositions[nodeIndex]
					local angle = (wIdx - 1) * 1.15
					local spotPos = nodePos + Vector3.new(math.cos(angle) * 4.6, 0, math.sin(angle) * 4.6)
					local toNode = Vector3.new(nodePos.X - spotPos.X, 0, nodePos.Z - spotPos.Z)
					local yaw = math.atan2(-toNode.X, -toNode.Z)
					local unitDef = GameConfig.Units[worker.UnitId]
					local displayName = if unitDef then unitDef.Name else worker.UnitId
					local guidKey = string.format("MineWorker_%d_%d", zoneIndex, wIdx)
					local model, rootPart, soleOffsetY, headTopOffsetY, isR15, isFromUnitsAsset, isArtist, accCount, joints, animTracks, billboard, hpFill, shieldFill, statusLabel, auraFolder, auraAnim =
						buildUnitVisualInstance(guidKey, worker.UnitId, displayName, "A", true, spotPos, yaw)
					statusLabel.Text = "MINING ORE"
					statusLabel.TextColor3 = Color3.fromRGB(251, 191, 36)
					hpFill.Size = UDim2.fromScale(1, 1)

					local visualEntry: UnitVisualEntry = {
						GUID = guidKey,
						UnitId = worker.UnitId,
						OwnerUserId = LocalPlayer.UserId,
						IsLocal = true,
						Potential = "A",
						Model = model,
						RootPart = rootPart,
						SoleOffsetY = soleOffsetY,
						HeadTopOffsetY = headTopOffsetY,
						CachedFloorY = resolveFloorY(spotPos),
						LastFloorSamplePos = spotPos,
						NextFloorCheckClock = nowClock + 0.5,
						IsCatalogR15 = isR15,
						IsFromUnitsAsset = isFromUnitsAsset,
						IsArtistModel = isArtist,
						AccessoryCount = accCount,
						Joints = joints,
						AnimTracks = animTracks,
						SmoothedJointOffsets = createEmptyJointOffsetMap(),
						CurrentPos = spotPos,
						TargetPos = spotPos,
						SmoothedSpeed = 0,
						FacingYaw = yaw,
						LastYaw = yaw,
						SmoothedYawVel = 0,
						PhaseOffset = wIdx * 0.8,
						StridePhase = 0,
						AttackStartClock = -10,
						AttackTargetPos = nodePos,
						ComboStep = 1,
						IsBlackFlashAttack = false,
						AttackVFXFired = false,
						CurrentMotionHoverY = 0,
						CurrentMotionLungeZ = 0,
						SkillStartClock = -10,
						SkillTargetPos = nil,
						IsKnockedOut = false,
						ReviveAtClock = 0,
						LastClickCharge = 0,
						Billboard = billboard,
						HPFill = hpFill,
						ShieldFill = shieldFill,
						StatusLabel = statusLabel,
						AuraFolder = auraFolder,
						AuraAnim = auraAnim,
					}
					local oreColor = if nodeIndex % 2 == 0 then secondaryOre.Color else primaryOre.Color
					table.insert(mineWorkerVisuals, {
						ZoneIndex = zoneIndex,
						UnitId = worker.UnitId,
						NodePos = nodePos,
						OreColor = oreColor,
						Visual = visualEntry,
						NextSwingClock = nowClock + (wIdx * 0.45),
					})
				end
			end
		end
	end
end

local function onMineStateSync(payload: any)
	rebuildMineWorkersFromPayload(payload)
end

local function detectPlayerZone(pos: Vector3): string
	if LocalPlayer:GetAttribute("CombatMode") == "Tower" or pos.X < -1000 then
		return "Tower"
	end
	for zoneIndex, zoneCfg in pairs(GameConfig.Mining.Zones) do
		if (pos - zoneCfg.SpawnPosition).Magnitude < 85 then
			return "Mine_" .. tostring(zoneIndex)
		end
	end
	return "Lobby"
end

-- ============================================================================
-- WORLD STATION INTERACTION (GLOWING GROUND RINGS + PROMPT/CLICK)
-- ============================================================================
local function openStationByType(stationType: string, worldAttr: any, _stationPos: Vector3?)
	WorldAndVFXController.PlayLocalSFX("Button")
	if stationType == "Tower" or stationType == "Trial" or stationType == "PlayHub" then
		UIComponents.OpenModal("PlayHub", { Tab = "Tower" })
	elseif stationType == "Raid" then
		UIComponents.OpenModal("PlayHub", { Tab = "Raids" })
	elseif stationType == "Traits" or stationType == "TraitAltar" then
		UIComponents.OpenModal("TraitAltar")
	elseif stationType == "Banner" or stationType == "Egg" then
		UIComponents.OpenModal("WorldStation", { Station = "Banner" })
	elseif stationType == "SoulTower" then
		UIComponents.OpenModal("SoulTower")
	elseif stationType == "Evolution" then
		UIComponents.OpenModal("Evolution")
	elseif stationType == "StatReroll" then
		UIComponents.OpenModal("StatReroll")
	elseif stationType == "Craft" or stationType == "SecretExchange" then
		UIComponents.OpenModal("CraftAltar", { Category = if stationType == "SecretExchange" then "SecretExchange" else nil, Series = worldAttr })
	elseif stationType == "Forge" then
		UIComponents.OpenModal("ForgeFullscreen", { Station = "Forge" })
	elseif stationType == "ReturnLobby" then
		task.spawn(function()
			local fn = Remotes.GetFunction(Remotes.FunctionNames.MineAction)
			local ok, result = pcall(function()
				return fn:InvokeServer({ Action = "LeaveMineView" })
			end)
			if ok and type(result) == "table" and result.Message then
				UIComponents.ShowToast(result.Message, "Info")
			end
		end)
	elseif stationType == "Index" then
		UIComponents.OpenModal("Index")
	elseif stationType == "Store" then
		UIComponents.OpenModal("Store")
	elseif stationType == "Leaderboards" then
		UIComponents.OpenModal("WorldStation", { Station = "Leaderboards" })
	end
end

local function bindStationInteractable(target: Instance, stationType: string, worldAttr: any, stationPos: Vector3?)
	if target:IsA("ProximityPrompt") then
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

local function resolveStationPosition(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		return inst:GetPivot().Position
	end
	return nil
end

local function ensureStationClickDetector(part: BasePart): ClickDetector
	local existing = part:FindFirstChildOfClass("ClickDetector")
	if existing then
		return existing
	end
	local cd = Instance.new("ClickDetector")
	cd.Name = "StationClickDetector"
	cd.MaxActivationDistance = 28
	cd.Parent = part
	return cd
end

local function registerStationInstance(inst: Instance)
	local stationAttr = inst:GetAttribute("StationType")
	if type(stationAttr) ~= "string" then
		return
	end
	local worldAttr = inst:GetAttribute("Series") or inst:GetAttribute("WorldId")

	if inst:IsA("ProximityPrompt") or inst:IsA("ClickDetector") then
		local parentPos = if inst.Parent then resolveStationPosition(inst.Parent) else nil
		if inst:IsA("ProximityPrompt") then
			inst.ClickablePrompt = true
		end
		bindStationInteractable(inst, stationAttr, worldAttr, parentPos)
		return
	end

	local stationPos = resolveStationPosition(inst)
	if not stationPos then
		return
	end

	if inst:IsA("BasePart") then
		inst.CanQuery = true
		ensureStationClickDetector(inst)
		if (stationAttr == "Tower" or stationAttr == "Trial") and not connectedStationInteractables[inst] then
			connectedStationInteractables[inst] = true
			inst.CanTouch = true
			inst.Touched:Connect(function(hit: BasePart)
				local char = LocalPlayer.Character
				if char and hit and hit:IsDescendantOf(char) and LocalPlayer:GetAttribute("InFloor1Battle") ~= true then
					openStationByType(stationAttr, worldAttr, stationPos)
				end
			end)
		end
	end

	for _, child in ipairs(inst:GetDescendants()) do
		if child:IsA("ProximityPrompt") then
			child.ClickablePrompt = true
		end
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

local updateTutorialBeam: (Vector3?) -> ()

local function ensureTutorialUI()
	if not tutorialBannerFrame then
		local hudLayer = UIComponents.GetHUDLayer()

		local banner = Instance.new("Frame")
		banner.Name = "TutorialGuideRibbon"
		banner.AnchorPoint = Vector2.new(0.5, 0)
		banner.Position = UDim2.new(0.5, 0, 0, 66)
		banner.Size = UDim2.fromOffset(476, 36)
		banner.BackgroundColor3 = AnimeTheme.Colors.ShellBgBottom
		banner.BackgroundTransparency = 0.10
		banner.BorderSizePixel = 0
		banner.ZIndex = 18
		banner.Parent = hudLayer

		AnimeTheme.AddCorner(banner, UDim.new(0, 10))
		AnimeTheme.AddGradient(banner, AnimeTheme.Colors.DeepSlate, AnimeTheme.Colors.ShellBg, 90)
		AnimeTheme.AddNeonStroke(banner, AnimeTheme.Colors.Units.Light, AnimeTheme.Colors.Units.Dark, 1.6)

		local label = Instance.new("TextLabel")
		label.Name = "TutorialText"
		label.Size = UDim2.new(1, -82, 1, -4)
		label.Position = UDim2.fromOffset(12, 2)
		label.BackgroundTransparency = 1
		label.Font = UITheme.Fonts.Primary
		label.TextSize = 13
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.TextColor3 = UITheme.Palette.Text.Primary
		label.Text = ""
		label.ZIndex = 19
		label.Parent = banner
		AnimeTheme.ApplyTextConstraint(label, 10, 13)
		UIComponents.ApplyTextStroke(label, 1.4)

		local hideBtn = Instance.new("TextButton")
		hideBtn.Name = "TutorialHideBtn"
		hideBtn.AnchorPoint = Vector2.new(1, 0.5)
		hideBtn.Position = UDim2.new(1, -8, 0.5, 0)
		hideBtn.Size = UDim2.fromOffset(58, 24)
		hideBtn.BackgroundColor3 = UITheme.Palette.Surfaces.InsetDeep
		hideBtn.BorderSizePixel = 0
		hideBtn.Font = UITheme.Fonts.Primary
		hideBtn.TextSize = 11
		hideBtn.TextColor3 = UITheme.Palette.Text.Secondary
		hideBtn.Text = "Hide"
		hideBtn.ZIndex = 20
		hideBtn.Parent = banner
		AnimeTheme.AddCorner(hideBtn, UITheme.Radii.Sharp)
		hideBtn.Activated:Connect(function()
			tutorialDismissedLocally = true
			if tutorialBannerFrame then
				tutorialBannerFrame.Visible = false
			end
			updateTutorialBeam(nil)
			task.spawn(function()
				local fn = Remotes.GetFunction(Remotes.FunctionNames.RetentionAction)
				pcall(function()
					fn:InvokeServer({ Action = "DismissTutorialGuide" })
				end)
			end)
		end)

		tutorialBannerFrame = banner
		tutorialBannerLabel = label

		UIComponents.OnModalStateChanged(function(activeModalId: string?)
			if tutorialBannerFrame and tutorialBannerFrame.Parent then
				local inCombatOrMine = LocalPlayer:GetAttribute("CombatMode") == "Tower"
					or LocalPlayer:GetAttribute("ViewingMineZone") ~= nil
				tutorialBannerFrame.Visible = (activeModalId == nil) and (not inCombatOrMine) and tutorialStep > 0
			end
		end)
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

updateTutorialBeam = function(targetPos: Vector3?)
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
	if tutorialDismissedLocally then
		if tutorialBannerFrame then
			tutorialBannerFrame.Visible = false
		end
		updateTutorialBeam(nil)
		return
	end

	if LocalPlayer:GetAttribute("CombatMode") == "Tower"
		or LocalPlayer:GetAttribute("ViewingMineZone") ~= nil
		or LocalPlayer:GetAttribute("InSeason1Floor1") == true
		or LocalPlayer:GetAttribute("InFloor1Battle") == true then
		if tutorialBannerFrame then
			tutorialBannerFrame.Visible = false
		end
		updateTutorialBeam(nil)
		return
	end
	if tutorialBannerFrame then
		tutorialBannerFrame.Visible = (UIComponents.GetActiveModal() == nil)
	end

	local hasAnyUnit = false
	for _ in pairs(currentProfile.Units) do
		hasAnyUnit = true
		break
	end

	local hasEquippedSquad = #currentProfile.ActiveSquad > 0
	local highestFloor = currentProfile.HighestTowerFloor or 1
	local monstersKilled = if currentProfile.Achievements then (tonumber(currentProfile.Achievements.MonstersKilled) or 0) else 0
	local hasEnteredTower = highestFloor > 1 or monstersKilled > 0

	local action = Remotes.GetFunction(Remotes.FunctionNames.RetentionAction)
	local function observe(step: number)
		if step == lastObservedTutorialStep then
			return
		end
		lastObservedTutorialStep = step
		task.spawn(function()
			pcall(function()
				action:InvokeServer({ Action = "ObserveTutorialStep", Step = step })
			end)
		end)
	end
	if not hasAnyUnit then
		tutorialStep = 1
		ensureTutorialUI()
		if tutorialBannerLabel then
			tutorialBannerLabel.Text = "1/5: Meet your squad — Summon at the Banner Altar"
		end
		updateTutorialBeam(GameConfig.Lobby.BannerAltarPosition)
		observe(1)
	elseif not hasEquippedSquad then
		tutorialStep = 2
		ensureTutorialUI()
		if tutorialBannerLabel then
			tutorialBannerLabel.Text = "2/5: Prepare your team — Equip your squad in Inventory [B]"
		end
		updateTutorialBeam(nil)
		observe(2)
	elseif not hasEnteredTower then
		tutorialStep = 3
		ensureTutorialUI()
		if tutorialBannerLabel then
			tutorialBannerLabel.Text = "3/5: Enter the Tower — Walk through the Infinite Tower Portal"
		end
		updateTutorialBeam(GameConfig.Lobby.TowerPortalPosition)
		observe(3)
	elseif LocalPlayer:GetAttribute("InFloor1Battle") ~= true and (currentProfile.HighestTowerFloor or 0) < 1 then
		tutorialStep = 4
		ensureTutorialUI()
		if tutorialBannerLabel then
			tutorialBannerLabel.Text = "4/5: Place and battle — Deploy your squad and press Start Battle"
		end
		updateTutorialBeam(nil)
		observe(4)
	elseif (currentProfile.HighestTowerFloor or 0) < 1 then
		tutorialStep = 5
		ensureTutorialUI()
		if tutorialBannerLabel then
			tutorialBannerLabel.Text = "5/5: Clear Floor 1 — Defeat Floor 1 enemies to complete the guide"
		end
		updateTutorialBeam(nil)
		observe(5)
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
	local quality = settings.VFXQuality
	if type(quality) == "string" then
		VFXToolkit.SetVFXQuality(quality)
		CameraJuice.SetVFXQuality(quality)
	end
	CombatStatusVFX.SetVisibilityPrefs(settings.HideOtherVFX == true, settings.HideAuras == true)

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

function WorldAndVFXController.PlayLocalSFX(sfxName: string, pitchMult: number?, volScale: number?)
	if currentSettings.SFXVolume <= 0 then
		return
	end
	local assetId = SFX_IDS[sfxName]
	if type(assetId) ~= "string" or assetId == "" then
		return
	end
	local targetVol = math.clamp(currentSettings.SFXVolume, 0, 1) * (volScale or 0.6)
	local cached = residentClinkSounds[sfxName]
	if cached and cached.Parent then
		for key, other in pairs(residentClinkSounds) do
			if key ~= sfxName and other.IsPlaying then
				other:Stop()
			end
		end
		cached:Stop()
		cached.TimePosition = 0
		cached.Volume = targetVol
		cached.PlaybackSpeed = pitchMult or 1.0
		pcall(function()
			cached:Play()
		end)
		return
	end

	local sound = Instance.new("Sound")
	sound.SoundId = assetId
	sound.Volume = targetVol
	sound.PlaybackSpeed = pitchMult or 1.0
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

local CLIENT_FORMATION_RADIUS = 8.0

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
		local halfSpread = math.rad(math.min(78, 26 * (totalSlots - 1)))
		local t = (slotIndex - 1) / (totalSlots - 1)
		angle = -halfSpread + (2 * halfSpread * t)
	end

	local radius = CLIENT_FORMATION_RADIUS + math.max(0, totalSlots - 2) * 0.85
	local offset = (-flatForward * math.cos(angle) + flatRight * math.sin(angle)) * radius
	return cmdPos + offset
end

local function applyJointTransform(handle: R15JointHandle?, offsetCF: CFrame, alpha: number)
	if not handle then
		return
	end
	if handle.Motor and handle.Motor.Parent then
		if alpha >= 0.999 then
			handle.Motor.Transform = offsetCF
		else
			handle.Motor.Transform = handle.Motor.Transform:Lerp(offsetCF, alpha)
		end
	elseif handle.AnimConstraint and handle.AnimConstraint.Parent then
		handle.AnimConstraint.IsKinematic = true
		handle.AnimConstraint.Enabled = true
		if alpha >= 0.999 then
			handle.AnimConstraint.Transform = offsetCF
		else
			handle.AnimConstraint.Transform = handle.AnimConstraint.Transform:Lerp(offsetCF, alpha)
		end
	end
end

type R15PoseTransforms = UnitCombatMotion.R15PoseTransforms

local function scaleJointOffsetCF(offsetCF: CFrame, rigScale: number): CFrame
	local pos = offsetCF.Position
	if pos.X == 0 and pos.Y == 0 and pos.Z == 0 then
		return offsetCF
	end
	return CFrame.new(pos * rigScale) * (offsetCF - pos)
end

local function applySmoothedR15C0(
	entry: UnitVisualEntry,
	targetPose: R15PoseTransforms,
	baseAlpha: number,
	posScale: number,
	snapRoot: boolean
)
	local joints = entry.Joints
	if not joints then
		return
	end
	local smoothed = entry.SmoothedJointOffsets
	local hasWaist = (joints.Waist ~= nil)

	for _, jName in ipairs(UnitCombatMotion.JOINT_NAMES) do
		local handle = (joints :: { [string]: R15JointHandle? })[jName]
		local rawTarget = (targetPose :: { [string]: CFrame })[jName]
		if jName == "Root" and not hasWaist then
			rawTarget = rawTarget * targetPose.Waist
		elseif jName == "Waist" and not hasWaist then
			handle = nil
		end

		if handle then
			local motor = handle.Motor
			local ac = handle.AnimConstraint
			local isMotorActive = motor ~= nil and motor.Parent ~= nil
			local isAcActive = ac ~= nil and ac.Parent ~= nil
			if isMotorActive or isAcActive then
				local prev = smoothed[jName] or CFrame.identity
				local alpha = if (jName == "Root" and snapRoot) or baseAlpha >= 0.999 then 1 else baseAlpha
				local nextOffset = if alpha >= 0.999 then rawTarget else prev:Lerp(rawTarget, alpha)
				smoothed[jName] = nextOffset

				local finalCF = scaleJointOffsetCF(nextOffset, posScale)
				if isMotorActive then
					local m = motor :: Motor6D
					m.Transform = CFrame.identity
					m.C0 = handle.OrigC0 * finalCF
				elseif isAcActive then
					local animCon = ac :: AnimationConstraint
					animCon.IsKinematic = true
					animCon.Enabled = true
					animCon.Transform = finalCF
				end
			end
		end
	end
end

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
	applyJointTransform(joints.LeftWrist, pose.LeftWrist, baseAlpha)
	applyJointTransform(joints.RightWrist, pose.RightWrist, rightAlpha)
	applyJointTransform(joints.LeftHip, pose.LeftHip, baseAlpha)
	applyJointTransform(joints.RightHip, pose.RightHip, baseAlpha)
	applyJointTransform(joints.LeftKnee, pose.LeftKnee, baseAlpha)
	applyJointTransform(joints.RightKnee, pose.RightKnee, baseAlpha)
	applyJointTransform(joints.LeftAnkle, pose.LeftAnkle, baseAlpha)
	applyJointTransform(joints.RightAnkle, pose.RightAnkle, baseAlpha)
end

local function smootherStepSkill(u: number): number
	local c = math.clamp(u, 0, 1)
	return c * c * c * (c * (c * 6 - 15) + 10)
end

-- RenderStepped Motor6D.C0 procedural 15-joint combat & locomotion animator (bypasses stock Animator reset)
local function stepUnitMotionC0(entry: UnitVisualEntry, dtRender: number, animElapsed: number, nowClock: number)
	if not entry.Joints then
		return
	end

	local unitDef = GameConfig.Units[entry.UnitId]
	local unitScale = computeUnitWorldScale(unitDef)

	if entry.IsKnockedOut then
		entry.CurrentMotionHoverY += (0 - entry.CurrentMotionHoverY) * math.clamp(dtRender * 12, 0, 1)
		entry.CurrentMotionLungeZ += (0 - entry.CurrentMotionLungeZ) * math.clamp(dtRender * 12, 0, 1)
		applySmoothedR15C0(entry, UnitCombatMotion.IDENTITY_POSE, math.clamp(dtRender * 12, 0, 1), unitScale, false)
		return
	end

	local atkElapsed = nowClock - entry.AttackStartClock
	local isAttacking = atkElapsed >= 0 and atkElapsed <= UnitCombatMotion.ATTACK_DURATION
	if isAttacking and (not entry.AttackVFXFired) and atkElapsed >= UnitCombatMotion.STRIKE_VFX_DELAY then
		entry.AttackVFXFired = true
		if entry.IsLocal or not currentSettings.HideOtherVFX then
			ensureVisualContainers()
			local vfxParent = vfxFolder :: Folder
			local originPos = if entry.RootPart then entry.RootPart.Position else entry.CurrentPos
			local accentColor = if unitDef then unitDef.AccentColor else Color3.fromRGB(140, 215, 255)
			local targetPosForVFX = entry.AttackTargetPos
			if not targetPosForVFX and entry.IsLocal and focusedEnemyUID then
				local focusedEnemy = enemyVisuals[focusedEnemyUID]
				if focusedEnemy then
					targetPosForVFX = focusedEnemy.CurrentPos
				end
			end
			UnitCombatMotion.SpawnBasicAttackVFX(
				vfxParent,
				entry.UnitId,
				entry.ComboStep,
				originPos,
				entry.FacingYaw,
				unitScale,
				accentColor,
				entry.IsLocal,
				entry.IsBlackFlashAttack,
				targetPosForVFX
			)
		end
	end

	local safeDt = math.min(math.max(dtRender, 0), 0.05)
	local strideFreq = UnitCombatMotion.ComputeStrideFreq(entry.UnitId, entry.SmoothedSpeed)
	entry.StridePhase = (entry.StridePhase + safeDt * strideFreq) % (math.pi * 200)

	local eval = UnitCombatMotion.EvaluateUnitPose(
		entry.UnitId,
		entry.SmoothedSpeed,
		animElapsed,
		entry.PhaseOffset,
		entry.StridePhase,
		entry.SmoothedYawVel,
		isAttacking,
		atkElapsed,
		entry.ComboStep
	)

	local targetPose: R15PoseTransforms = eval.Pose
	local targetHoverY = eval.HoverY
	local targetLungeZ = eval.LungeZ
	local isSpin = eval.IsSpinAttack

	local skillElapsed = nowClock - entry.SkillStartClock
	local skillDur = UnitSkillVFXEngine.GetSkillDuration(entry.UnitId)
	local skillWeight = 0
	local isCasting = skillElapsed >= 0 and skillElapsed <= skillDur and UnitSkillVFXEngine.IsSupportedUnit(entry.UnitId)
	if isCasting then
		local enterW = smootherStepSkill(skillElapsed / 0.09)
		local exitW = 1 - smootherStepSkill((skillElapsed - (skillDur - 0.12)) / 0.12)
		skillWeight = math.clamp(enterW * exitW, 0, 1)
		local skillPose, liftY, recoilZ = UnitSkillVFXEngine.ComputeUnitSkillPose(entry.UnitId, skillElapsed, unitScale)
		targetPose = if skillWeight >= 1 then skillPose else VFXToolkit.LerpPose(eval.Pose, skillPose, skillWeight)
		local scaledLift = liftY / math.max(0.1, unitScale)
		local scaledRecoil = -recoilZ / math.max(0.1, unitScale)
		targetHoverY = eval.HoverY + (scaledLift - eval.HoverY) * skillWeight
		targetLungeZ = eval.LungeZ + (scaledRecoil - eval.LungeZ) * skillWeight
		isSpin = false
	end

	local hoverBlend = if isCasting then 1 else math.clamp(dtRender * (if isAttacking then 24 else 10), 0, 1)
	entry.CurrentMotionHoverY += (targetHoverY - entry.CurrentMotionHoverY) * hoverBlend
	entry.CurrentMotionLungeZ += (targetLungeZ - entry.CurrentMotionLungeZ) * (if isCasting then 1 else math.clamp(dtRender * 24, 0, 1))

	local poseAlpha = if isCasting then 1 else math.clamp(dtRender * (if isAttacking then 32 else 12), 0, 1)
	applySmoothedR15C0(entry, targetPose, poseAlpha, unitScale, isSpin)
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
			LeftWrist = CFrame.identity,
			RightWrist = CFrame.identity,
			LeftHip = CFrame.Angles(legSwing, 0, 0),
			RightHip = CFrame.Angles(-legSwing, 0, 0),
			LeftKnee = CFrame.Angles(-math.max(0, -sinP) * math.rad(kneeScale * amp), 0, 0),
			RightKnee = CFrame.Angles(-math.max(0, sinP) * math.rad(kneeScale * amp), 0, 0),
			LeftAnkle = CFrame.identity,
			RightAnkle = CFrame.identity,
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
		LeftWrist = CFrame.identity,
		RightWrist = CFrame.identity,
		LeftHip = CFrame.Angles(0, 0, -math.rad(if isEnemy then 2.5 else 2.0)),
		RightHip = CFrame.Angles(0, 0, math.rad(if isEnemy then 2.5 else 2.0)),
		LeftKnee = CFrame.Angles(-math.rad(if isEnemy then 4.0 else 3.0), 0, 0),
		RightKnee = CFrame.Angles(-math.rad(if isEnemy then 4.0 else 3.0), 0, 0),
		LeftAnkle = CFrame.identity,
		RightAnkle = CFrame.identity,
	}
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

local function ensureClientHighThresholdBloom()
	local existing = Lighting:FindFirstChild("SimulatorBloom") or Lighting:FindFirstChildOfClass("BloomEffect")
	local bloom: BloomEffect
	if existing and existing:IsA("BloomEffect") then
		bloom = existing
	else
		local created = Instance.new("BloomEffect")
		created.Name = "SimulatorBloom"
		created.Parent = Lighting
		bloom = created
	end
	bloom.Enabled = true
	-- Keep these identical to setupDarkFantasyLighting(): the client runs last and reuses the server bloom
	bloom.Threshold = 1.35
	bloom.Intensity = 0.28
	bloom.Size = 18
end

function WorldAndVFXController.Start()
	if isStarted then
		return
	end
	isStarted = true

	ensureClientHighThresholdBloom()

	task.spawn(function()
		local preloadTargets: { Instance } = {}
		local tempDecals: { Decal } = {}
		for _, assetId in ipairs(VFXAssets.PreloadList) do
			local d = Instance.new("Decal")
			d.Texture = assetId
			table.insert(tempDecals, d)
			table.insert(preloadTargets, d)
		end
		pcall(function()
			ContentProvider:PreloadAsync(preloadTargets)
		end)
		for _, d in ipairs(tempDecals) do
			d:Destroy()
		end
	end)

	task.spawn(function()
		VFXAssets.WarmupMeshesAsync()
		local preloadTargets: { Instance } = {}
		for meshName, _ in pairs(VFXAssets.Meshes :: { [string]: string }) do
			local meshTmpl = VFXAssets.GetMeshTemplate(meshName)
			if meshTmpl then
				table.insert(preloadTargets, meshTmpl)
			end
		end
		for _, skillMeshTmpl in ipairs(VFXAssets.ListAllSkillMeshTemplates()) do
			table.insert(preloadTargets, skillMeshTmpl)
		end
		pcall(function()
			ContentProvider:PreloadAsync(preloadTargets)
		end)
	end)

	ensureVisualContainers()
	scanStations()

	task.spawn(function()
		local fn = Remotes.GetFunction(Remotes.FunctionNames.MineAction)
		local ok, res = pcall(function()
			return fn:InvokeServer({ Action = "GetMineState" })
		end)
		if ok and type(res) == "table" and res.State then
			onMineStateSync(res.State)
		end
	end)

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
					if desc:IsA("ProximityPrompt") then
						desc.ClickablePrompt = true
					end
					bindStationInteractable(desc, sType, parent:GetAttribute("Series") or parent:GetAttribute("WorldId"), resolveStationPosition(parent))
				end
			end
		end
	end)

	Remotes.GetEvent(Remotes.EventNames.CombatStateSync).OnClientEvent:Connect(onCombatStateSync)
	Remotes.GetEvent(Remotes.EventNames.MineStateSync).OnClientEvent:Connect(onMineStateSync)
	Remotes.GetEvent(Remotes.EventNames.PlayUnitSkill).OnClientEvent:Connect(onPlayUnitSkillEvent)
	Remotes.GetEvent(Remotes.EventNames.CombatEffectSync).OnClientEvent:Connect(onCombatEffect)

	-- Sync profile via central UIComponents bus
	UIComponents.EnsureProfileSyncStarted()
	local existingProfile = UIComponents.GetProfile()
	if existingProfile then
		applyProfileData(existingProfile)
	end
	UIComponents.OnProfileChanged(applyProfileData)
	LocalPlayer:GetAttributeChangedSignal("CombatMode"):Connect(evaluateTutorialProgress)
	LocalPlayer:GetAttributeChangedSignal("ViewingMineZone"):Connect(evaluateTutorialProgress)
	LocalPlayer:GetAttributeChangedSignal("InSeason1Floor1"):Connect(evaluateTutorialProgress)
	LocalPlayer:GetAttributeChangedSignal("InFloor1Battle"):Connect(function()
		local inF1 = LocalPlayer:GetAttribute("InFloor1Battle") == true
		for _, entry in pairs(unitVisuals) do
			local show = (not inF1) and (entry.IsLocal or not currentSettings.HideOtherUnits)
			setModelVisibility(entry.Model, show)
			if entry.AuraFolder then
				setAuraVisibility(entry.AuraFolder, show and not currentSettings.HideAuras)
			end
		end
		-- Note: HUDAndSidebarUI hides Lobby sidebars & currency pills on InFloor1Battle while keeping SimulatorUIRoot.ModalLayer usable for Floor 1's [⚙ CÀI ĐẶT] button!
		if inF1 then
			pcall(function()
				local active = UIComponents.GetActiveModal()
				if active then
					UIComponents.CloseModal(active)
				end
			end)
		end
		evaluateTutorialProgress()
	end)

	-- [G] Goku preview hotkey
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if input.KeyCode == Enum.KeyCode.G then
			triggerGokuPreviewSkill()
		end
	end)

	local elapsed = 0
	local auraElapsed = 0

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

	type RimAttEntry = {
		Att: Attachment,
		AngleOffset: number,
	}
	type MartianPortalMotion = {
		SwirlPart: BasePart?,
		BaseSwirlCF: CFrame,
		SealPart: BasePart?,
		BaseSealCF: CFrame,
		FloatPart: BasePart?,
		BaseFloatCF: CFrame,
		CoreLight: PointLight?,
		RimCenter: Vector3,
		RimAtts: { RimAttEntry },
	}
	local martianPortals: { [Model]: MartianPortalMotion } = {}
	local function registerMartianPortal(inst: Instance)
		if not inst:IsA("Model") or martianPortals[inst] or inst:GetAttribute("PortalMotionBound") == true then
			return
		end
		inst:SetAttribute("PortalMotionBound", true)
		local swirl = inst:FindFirstChild("Martian_Mine_PortalMesh9", true)
		local seal = inst:FindFirstChild("Martian_Portal_Seal2D", true)
		local floatP = inst:FindFirstChild("Martian_Mine_PortalMesh10", true)
		local abyss = inst:FindFirstChild("Martian_Mine_PortalMesh8", true)
		local swirlPart = if swirl and swirl:IsA("BasePart") then swirl else nil
		local sealPart = if seal and seal:IsA("BasePart") then seal else nil
		local floatPart = if floatP and floatP:IsA("BasePart") then floatP else nil
		local abyssPart = if abyss and abyss:IsA("BasePart") then abyss else nil
		local coreLight = if abyssPart then abyssPart:FindFirstChildOfClass("PointLight") else nil
		local centerFront = if abyssPart then abyssPart:FindFirstChild("PortalFX_CenterFront") else nil
		local rimCenter = if centerFront and centerFront:IsA("Attachment")
			then Vector3.new(centerFront.Position.X, centerFront.Position.Y, 0)
			elseif swirlPart and abyssPart then Vector3.new(abyssPart.CFrame:PointToObjectSpace(swirlPart.Position).X, abyssPart.CFrame:PointToObjectSpace(swirlPart.Position).Y, 0)
			else Vector3.zero
		local rimAtts: { RimAttEntry } = {}
		if abyssPart then
			for i = 1, 6 do
				local att = abyssPart:FindFirstChild("PortalFX_Rim_" .. tostring(i))
				if att and att:IsA("Attachment") then
					table.insert(rimAtts, {
						Att = att,
						AngleOffset = (i - 1) * (math.pi * 2 / 6),
					})
				end
			end
		end
		martianPortals[inst] = {
			SwirlPart = swirlPart,
			BaseSwirlCF = if swirlPart then swirlPart.CFrame else CFrame.identity,
			SealPart = sealPart,
			BaseSealCF = if sealPart then sealPart.CFrame else CFrame.identity,
			FloatPart = floatPart,
			BaseFloatCF = if floatPart then floatPart.CFrame else CFrame.identity,
			CoreLight = coreLight,
			RimCenter = rimCenter,
			RimAtts = rimAtts,
		}
	end
	for _, tagged in ipairs(CollectionService:GetTagged("MartianMinePortal")) do
		registerMartianPortal(tagged)
	end
	local fallbackPortal = Workspace:FindFirstChild("Martian_Mine_Portal", true)
	if fallbackPortal then
		registerMartianPortal(fallbackPortal)
	end
	CollectionService:GetInstanceAddedSignal("MartianMinePortal"):Connect(registerMartianPortal)

	type ObeliskOrbitMotion = {
		Model: Model,
		BaseCenterCF: CFrame,
		PivotOffset: CFrame,
		Speed: number,
		Phase: number,
	}
	type CometOrbitMotion = {
		Anchor: BasePart,
		CenterCF: CFrame?,
		Speed: number,
		Radius: number,
		TiltCF: CFrame,
		Phase: number,
	}
	-- Solo Leveling Shadow Monarch & Mana Gate slow breathing palette (~11s smooth cycle)
	type BreathColorTarget = {
		Inst: Instance,
		Kind: string,
		Phase: number,
	}
	local MONARCH_STOP_A = Color3.fromRGB(92, 46, 208)   -- Shadow Monarch Violet
	local MONARCH_STOP_B = Color3.fromRGB(48, 86, 204)   -- Abyssal Gate Indigo
	local MONARCH_STOP_C = Color3.fromRGB(44, 146, 224)  -- System Mana Azure
	local MONARCH_STOP_D = Color3.fromRGB(98, 174, 232)  -- Pale Mana Silver-Cyan
	local GLASS_STOP_A   = Color3.fromRGB(38, 62, 148)   -- Deep Sapphire Floor Inlay
	local GLASS_STOP_B   = Color3.fromRGB(76, 48, 164)   -- Deep Amethyst Floor Inlay

	local function sampleMonarchBreath(phase: number): Color3
		local u = (phase % (math.pi * 2)) / (math.pi * 2)
		local seg = u * 4
		local idx = math.floor(seg)
		local alpha = 0.5 - 0.5 * math.cos((seg - idx) * math.pi)
		if idx == 0 then
			return MONARCH_STOP_A:Lerp(MONARCH_STOP_B, alpha)
		elseif idx == 1 then
			return MONARCH_STOP_B:Lerp(MONARCH_STOP_C, alpha)
		elseif idx == 2 then
			return MONARCH_STOP_C:Lerp(MONARCH_STOP_D, alpha)
		else
			return MONARCH_STOP_D:Lerp(MONARCH_STOP_A, alpha)
		end
	end

	local function sampleGlassBreath(phase: number): Color3
		return GLASS_STOP_A:Lerp(GLASS_STOP_B, 0.5 + 0.5 * math.sin(phase))
	end

	local function collectBreathTargets(root: Instance, outList: { BreathColorTarget }, basePhase: number)
		local idx = 0
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("BasePart") then
				if d.Material == Enum.Material.Neon or d.Material == Enum.Material.ForceField then
					idx += 1
					table.insert(outList, { Inst = d, Kind = "Part", Phase = basePhase + idx * 0.35 })
				elseif d.Material == Enum.Material.Glass and d.Name == "Summon_PlazaBase_V3Mesh5" then
					table.insert(outList, { Inst = d, Kind = "Glass", Phase = basePhase })
				end
			elseif d:IsA("PointLight") or d:IsA("SpotLight") then
				table.insert(outList, { Inst = d, Kind = "Light", Phase = basePhase + 0.55 })
			elseif d:IsA("ImageLabel") and d.Name == "CircleImage" then
				idx += 1
				table.insert(outList, { Inst = d, Kind = "Image", Phase = basePhase + idx * 1.4 })
			elseif d:IsA("Beam") or d:IsA("ParticleEmitter") or d:IsA("Trail") then
				if not string.find(d.Name, "CloudSea", 1, true) then
					table.insert(outList, { Inst = d, Kind = "Seq", Phase = basePhase + 0.9 })
				end
			end
		end
	end

	local function stepBreathTargets(list: { BreathColorTarget }, phaseT: number, updateSeqs: boolean)
		for _, bt in ipairs(list) do
			local targetInst = bt.Inst
			if targetInst.Parent then
				if bt.Kind == "Part" then
					(targetInst :: BasePart).Color = sampleMonarchBreath(phaseT + bt.Phase)
				elseif bt.Kind == "Glass" then
					(targetInst :: BasePart).Color = sampleGlassBreath(phaseT + bt.Phase)
				elseif bt.Kind == "Light" then
					(targetInst :: Light).Color = sampleMonarchBreath(phaseT + bt.Phase)
				elseif bt.Kind == "Image" then
					(targetInst :: ImageLabel).ImageColor3 = sampleMonarchBreath(phaseT + bt.Phase)
				elseif updateSeqs and bt.Kind == "Seq" then
					local c0 = sampleMonarchBreath(phaseT + bt.Phase)
					local c1 = sampleMonarchBreath(phaseT + bt.Phase + 1.55)
					if targetInst:IsA("ParticleEmitter") or targetInst:IsA("Beam") or targetInst:IsA("Trail") then
						targetInst.Color = ColorSequence.new(c0, c1)
					end
				end
			end
		end
	end

	type AltarVfxMotion = {
		MainPlate: BasePart?,
		BaseMainCF: CFrame,
		InnerPlate: BasePart?,
		BaseInnerCF: CFrame,
		CoreLight: PointLight?,
		CoreCrystal: Model?,
		BaseCoreCenterCF: CFrame,
		CorePivotOffset: CFrame,
		CoreCrystalOuter: Model?,
		BaseCoreOuterCenterCF: CFrame,
		CoreOuterPivotOffset: CFrame,
		AstroOuter: Model?,
		BaseAstroOuterCenterCF: CFrame,
		AstroOuterPivotOffset: CFrame,
		AstroOuterSpinAxis: Vector3?,
		AstroInner: Model?,
		BaseAstroInnerCenterCF: CFrame,
		AstroInnerPivotOffset: CFrame,
		PitCrystals: Model?,
		BasePitCrystalsCenterCF: CFrame,
		PitCrystalsPivotOffset: CFrame,
		ObeliskOrbits: { ObeliskOrbitMotion },
		CometOrbits: { CometOrbitMotion },
		BrazierLights: { PointLight },
		HaloLight: PointLight?,
		BreathTargets: { BreathColorTarget },
	}
	local summoningAltars: { [Model]: AltarVfxMotion } = {}

	type OrbitSpec = { read speed: number, read rad: number, read tilt: CFrame, read phase: number, read col0: Color3, read col1: Color3, read halfWidth: number?, read lifetime: number? }
	local function createOrbitComet(
		parentPart: Instance,
		name: string,
		centerCF: CFrame,
		trailTex: string,
		spec: OrbitSpec
	): CometOrbitMotion
		local existing = parentPart:FindFirstChild(name)
		if existing then
			existing:Destroy()
		end
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(0.2, 0.2, 0.2)
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
		p.CFrame = centerCF * spec.tilt * CFrame.new(spec.rad, 0, 0)

		local hw = spec.halfWidth or 0.45
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, hw, 0)
		a0.Parent = p
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -hw, 0)
		a1.Parent = p

		local tr = Instance.new("Trail")
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Texture = trailTex
		tr.TextureMode = Enum.TextureMode.Stretch
		tr.Lifetime = spec.lifetime or 0.65
		tr.MinLength = 0.08
		tr.FaceCamera = true
		tr.LightEmission = 0.9
		tr.LightInfluence = 0
		tr.Brightness = 2.4
		tr.Color = ColorSequence.new(spec.col0, spec.col1)
		tr.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 0),
		})
		tr.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(0.65, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		tr.Parent = p
		p.Parent = parentPart

		return {
			Anchor = p,
			CenterCF = centerCF,
			Speed = spec.speed,
			Radius = spec.rad,
			TiltCF = spec.tilt,
			Phase = spec.phase,
		}
	end

	local function createAltarEmitter(parentInst: Instance, props: { [string]: any })
		if parentInst:FindFirstChild(props.Name :: string) then
			return
		end
		local pe = Instance.new("ParticleEmitter")
		for k, v in pairs(props) do
			(pe :: any)[k] = v
		end
		pe.LockedToPart = props.LockedToPart == true
		pe.Parent = parentInst
	end

	local function attachSanctuaryAnimeVFX(
		inst: Model,
		mainPart: BasePart?,
		_innerPart: BasePart?,
		baseCoreCF: CFrame,
		obeliskOrbits: { ObeliskOrbitMotion }
	): { CometOrbitMotion }
		local comets: { CometOrbitMotion } = {}
		local fbFire = VFXAssets.Flipbooks.FB_Fire_1_2
		local starTex = VFXAssets.Textures.Star_1
		local sparkTex = VFXAssets.Textures.Line_2
		local circleTex = VFXAssets.Textures.Circle_24
		local trailTex = VFXAssets.Textures.Trail_18

		-- 1. Sunken Pit: expanding horizontal rune rings + fine rising mana motes
		if mainPart then
			createAltarEmitter(mainPart, {
				Name = "SanctuaryPitRings",
				Texture = circleTex,
				Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				Rate = 0.9,
				Lifetime = NumberRange.new(1.8, 2.2),
				Speed = NumberRange.new(1.6, 2.4),
				SpreadAngle = Vector2.new(0, 0),
				EmissionDirection = Enum.NormalId.Top,
				RotSpeed = NumberRange.new(-35, 35),
				LightEmission = 0.85,
				LightInfluence = 0,
				Brightness = 2.2,
				Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 4.5),
					NumberSequenceKeypoint.new(0.5, 10.5),
					NumberSequenceKeypoint.new(1, 15.0),
				}),
				Color = ColorSequence.new(MONARCH_STOP_A, MONARCH_STOP_C),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.2, 0.45),
					NumberSequenceKeypoint.new(0.75, 0.72),
					NumberSequenceKeypoint.new(1, 1),
				}),
			})
			createAltarEmitter(mainPart, {
				Name = "SanctuaryPitMotes",
				Texture = starTex,
				Rate = 10,
				Lifetime = NumberRange.new(1.6, 2.6),
				Speed = NumberRange.new(3.2, 6.2),
				SpreadAngle = Vector2.new(14, 14),
				EmissionDirection = Enum.NormalId.Top,
				Drag = 1.0,
				LightEmission = 0.9,
				LightInfluence = 0,
				Brightness = 2.4,
				Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.16),
					NumberSequenceKeypoint.new(0.35, 0.36),
					NumberSequenceKeypoint.new(1, 0.04),
				}),
				Color = ColorSequence.new(MONARCH_STOP_C, MONARCH_STOP_A),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.25, 0.15),
					NumberSequenceKeypoint.new(1, 1),
				}),
			})
			createAltarEmitter(mainPart, {
				Name = "SanctuaryPitRunes",
				Texture = VFXAssets.Textures.Symbol_3,
				Rate = 4,
				Lifetime = NumberRange.new(2.0, 2.8),
				Speed = NumberRange.new(2.0, 4.2),
				SpreadAngle = Vector2.new(14, 14),
				EmissionDirection = Enum.NormalId.Top,
				RotSpeed = NumberRange.new(-35, 35),
				Rotation = NumberRange.new(0, 360),
				LightEmission = 0.8,
				LightInfluence = 0,
				Brightness = 2.0,
				Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.35),
					NumberSequenceKeypoint.new(0.5, 1.05),
					NumberSequenceKeypoint.new(1, 0.15),
				}),
				Color = ColorSequence.new(MONARCH_STOP_A, MONARCH_STOP_C),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.25, 0.3),
					NumberSequenceKeypoint.new(1, 1),
				}),
			})
		end

		-- 2. Braziers: crisp zero-whiteout violet soul flames + golden core tongues & embers
		for i = 1, 4 do
			local brazier = inst:FindFirstChild("BrazierFX_" .. i)
			if brazier and brazier:IsA("BasePart") then
				if fbFire then
					createAltarEmitter(brazier, {
						Name = "AnimeBrazierFlameViolet",
						Texture = fbFire.Id,
						FlipbookLayout = fbFire.Layout,
						FlipbookMode = Enum.ParticleFlipbookMode.Loop,
						FlipbookFramerate = NumberRange.new(24),
						Orientation = Enum.ParticleOrientation.FacingCameraWorldUp,
						Rate = 8,
						Lifetime = NumberRange.new(0.50, 0.78),
						Speed = NumberRange.new(3.6, 5.8),
						SpreadAngle = Vector2.new(8, 8),
						EmissionDirection = Enum.NormalId.Top,
						Drag = 1.4,
						LightEmission = 0.35,
						LightInfluence = 0,
						Brightness = 1.45,
						Size = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.90),
							NumberSequenceKeypoint.new(0.35, 1.45),
							NumberSequenceKeypoint.new(1, 0.22),
						}),
						Color = ColorSequence.new(Color3.fromRGB(128, 8, 255), Color3.fromRGB(62, 0, 175)),
						Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.75),
							NumberSequenceKeypoint.new(0.2, 0.12),
							NumberSequenceKeypoint.new(0.75, 0.35),
							NumberSequenceKeypoint.new(1, 1),
						}),
					})
					createAltarEmitter(brazier, {
						Name = "AnimeBrazierFlameGoldCore",
						Texture = fbFire.Id,
						FlipbookLayout = fbFire.Layout,
						FlipbookMode = Enum.ParticleFlipbookMode.Loop,
						FlipbookFramerate = NumberRange.new(28),
						Orientation = Enum.ParticleOrientation.FacingCameraWorldUp,
						ZOffset = 0.25,
						Rate = 5,
						Lifetime = NumberRange.new(0.38, 0.58),
						Speed = NumberRange.new(2.8, 4.4),
						SpreadAngle = Vector2.new(6, 6),
						EmissionDirection = Enum.NormalId.Top,
						Drag = 1.6,
						LightEmission = 0.75,
						LightInfluence = 0,
						Brightness = 1.75,
						Size = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.42),
							NumberSequenceKeypoint.new(0.4, 0.72),
							NumberSequenceKeypoint.new(1, 0.10),
						}),
						Color = ColorSequence.new(MONARCH_STOP_C, MONARCH_STOP_B),
						Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.7),
							NumberSequenceKeypoint.new(0.25, 0.15),
							NumberSequenceKeypoint.new(1, 1),
						}),
					})
				end
				createAltarEmitter(brazier, {
					Name = "AnimeBrazierEmbers",
					Texture = starTex,
					Orientation = Enum.ParticleOrientation.VelocityParallel,
					Rate = 7,
					Lifetime = NumberRange.new(0.75, 1.35),
					Speed = NumberRange.new(5.5, 10.5),
					SpreadAngle = Vector2.new(20, 20),
					EmissionDirection = Enum.NormalId.Top,
					Drag = 2.6,
					LightEmission = 1,
					LightInfluence = 0,
					Brightness = 2.8,
					Squash = NumberSequence.new(-1.2),
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.18),
						NumberSequenceKeypoint.new(0.4, 0.28),
						NumberSequenceKeypoint.new(1, 0.04),
					}),
					Color = ColorSequence.new(MONARCH_STOP_D, MONARCH_STOP_A),
				})
			end
		end

		-- 3. Core Crystal Halo: Inward Sphere Suction + 4-pt star glints + 2 smooth 3D orbital light comets
		local haloAnchor = inst:FindFirstChild("CelestialHaloFX")
		if haloAnchor and haloAnchor:IsA("BasePart") then
			createAltarEmitter(haloAnchor, {
				Name = "CrystalManaSuction",
				Texture = sparkTex,
				Shape = Enum.ParticleEmitterShape.Sphere,
				ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
				ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
				Orientation = Enum.ParticleOrientation.VelocityParallel,
				Squash = NumberSequence.new(-1.5),
				Rate = 18,
				Lifetime = NumberRange.new(1.3, 1.7),
				Speed = NumberRange.new(6.0, 8.8),
				LightEmission = 0.85,
				LightInfluence = 0,
				Brightness = 2.4,
				LockedToPart = true,
				Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.12),
					NumberSequenceKeypoint.new(0.4, 0.28),
					NumberSequenceKeypoint.new(1, 0.04),
				}),
				Color = ColorSequence.new(MONARCH_STOP_A, MONARCH_STOP_C),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.25, 0.15),
					NumberSequenceKeypoint.new(0.8, 0.35),
					NumberSequenceKeypoint.new(1, 1),
				}),
			})
			createAltarEmitter(haloAnchor, {
				Name = "CoreCrystalStarFlares",
				Texture = starTex,
				Rate = 4,
				Lifetime = NumberRange.new(0.45, 0.85),
				Speed = NumberRange.new(0.4, 1.8),
				SpreadAngle = Vector2.new(180, 180),
				RotSpeed = NumberRange.new(0),
				LightEmission = 1,
				LightInfluence = 0,
				Brightness = 2.6,
				Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.2),
					NumberSequenceKeypoint.new(0.35, 1.8),
					NumberSequenceKeypoint.new(1, 0.02),
				}),
				Color = ColorSequence.new(MONARCH_STOP_D, MONARCH_STOP_A),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.25, 0.1),
					NumberSequenceKeypoint.new(1, 1),
				}),
			})

			-- 2 orbiting anime light trail comets circling cleanly around the suspended Celestial Crystal inside the astrolabe ring
			local cometSpecs: { OrbitSpec } = {
				{ speed = 2.6,  rad = 6.4, tilt = CFrame.Angles(math.rad(68), math.rad(16), 0),   phase = 0.0,     col0 = MONARCH_STOP_D, col1 = MONARCH_STOP_A },
				{ speed = -2.2, rad = 6.8, tilt = CFrame.Angles(math.rad(-68), math.rad(-16), 0), phase = math.pi, col0 = MONARCH_STOP_A, col1 = MONARCH_STOP_C },
			}
			for ci, cs in ipairs(cometSpecs) do
				table.insert(comets, createOrbitComet(haloAnchor, "HaloComet_" .. ci, baseCoreCF, trailTex, cs))
			end
		end

		-- 4. Showcase pedestals subtle rising mana motes
		for i = 1, 3 do
			local ped = inst:FindFirstChild("PedestalFX_" .. i)
			if ped and ped:IsA("BasePart") then
				createAltarEmitter(ped, {
					Name = "PedestalAuraMotes",
					Texture = VFXAssets.Textures.Star_3,
					Rate = 5,
					Lifetime = NumberRange.new(1.0, 1.5),
					Speed = NumberRange.new(1.8, 3.6),
					SpreadAngle = Vector2.new(20, 20),
					EmissionDirection = Enum.NormalId.Top,
					LightEmission = 0.9,
					LightInfluence = 0,
					Brightness = 2.2,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.2),
						NumberSequenceKeypoint.new(0.4, 0.52),
						NumberSequenceKeypoint.new(1, 0.06),
					}),
					Color = ColorSequence.new(
						if i == 1 then MONARCH_STOP_C else MONARCH_STOP_A,
						MONARCH_STOP_D
					),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.25, 0.2),
						NumberSequenceKeypoint.new(1, 1),
					}),
				})
			end
		end

		-- 5. Subtle crystalline shimmer on upper obelisk orbits + Chronos arcane lightning chains across floating boulders
		for _, orb in ipairs(obeliskOrbits) do
			local targetMesh = orb.Model:FindFirstChild(orb.Model.Name .. "Mesh4")
				or orb.Model:FindFirstChildWhichIsA("BasePart")
			if targetMesh then
				createAltarEmitter(targetMesh, {
					Name = "OrbitCrystalSparkles",
					Texture = starTex,
					Rate = 3,
					Lifetime = NumberRange.new(0.55, 0.95),
					Speed = NumberRange.new(0.4, 1.4),
					SpreadAngle = Vector2.new(180, 180),
					LightEmission = 1,
					LightInfluence = 0,
					Brightness = 2.4,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.14),
						NumberSequenceKeypoint.new(0.35, 0.42),
						NumberSequenceKeypoint.new(1, 0.02),
					}),
					Color = ColorSequence.new(MONARCH_STOP_A, MONARCH_STOP_C),
				})
			end
		end

		if #obeliskOrbits >= 6 and inst:FindFirstChild("Summon_ChronosMonoliths") then
			local function attachArcBeam(pA: Instance?, pB: Instance?, name: string, curve: number, c0: Color3, c1: Color3)
				if not (pA and pB and pA:IsA("BasePart") and pB:IsA("BasePart")) or inst:FindFirstChild(name) then
					return
				end
				local a0 = Instance.new("Attachment")
				a0.Name = name .. "_A0"
				a0.Parent = pA
				local a1 = Instance.new("Attachment")
				a1.Name = name .. "_A1"
				a1.Parent = pB
				local bm = Instance.new("Beam")
				bm.Name = name
				bm.Attachment0 = a0
				bm.Attachment1 = a1
				bm.Texture = trailTex
				bm.TextureMode = Enum.TextureMode.Wrap
				bm.TextureLength = 4.5
				bm.TextureSpeed = 3.2
				bm.CurveSize0 = curve
				bm.CurveSize1 = -curve
				bm.Width0 = 0.46
				bm.Width1 = 0.38
				bm.LightEmission = 0.9
				bm.LightInfluence = 0
				bm.Brightness = 2.0
				bm.FaceCamera = true
				bm.Color = ColorSequence.new(c0, c1)
				bm.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.70),
					NumberSequenceKeypoint.new(0.5, 0.25),
					NumberSequenceKeypoint.new(1, 0.70),
				})
				bm.Parent = inst
			end

			local b1 = inst:FindFirstChild("BrazierFX_1")
			local b2 = inst:FindFirstChild("BrazierFX_2")
			local hookL = inst:FindFirstChild("MonolithArcHook_L", true)
			local hookR = inst:FindFirstChild("MonolithArcHook_R", true)
			local oParts: { BasePart? } = {}
			for i = 1, 6 do
				local m = obeliskOrbits[i] and obeliskOrbits[i].Model
				oParts[i] = if m then (m:FindFirstChild(m.Name .. "Mesh2") or m:FindFirstChildWhichIsA("BasePart")) :: BasePart? else nil
			end
			local colV = MONARCH_STOP_A
			local colG = MONARCH_STOP_C
			attachArcBeam(b1, oParts[1], "ChronosArc_L0", 1.5, colV, colG)
			attachArcBeam(oParts[1], oParts[2], "ChronosArc_L1", -1.2, colV, colV)
			attachArcBeam(oParts[2], oParts[3], "ChronosArc_L2", 1.2, colV, colG)
			attachArcBeam(oParts[3], hookL, "ChronosArc_L3", -1.4, colG, colV)
			attachArcBeam(b2, oParts[4], "ChronosArc_R0", -1.5, colV, colG)
			attachArcBeam(oParts[4], oParts[5], "ChronosArc_R1", 1.2, colV, colV)
			attachArcBeam(oParts[5], oParts[6], "ChronosArc_R2", -1.2, colV, colG)
			attachArcBeam(oParts[6], hookR, "ChronosArc_R3", 1.4, colG, colV)
		end

		return comets
	end

	-- Center rotation around each kinetic sub-model's own geometry center (imported GLBs share ground WorldPivot)
	local function resolveCenteredPivot(model: Model?): (CFrame, CFrame)
		if not model then
			return CFrame.identity, CFrame.identity
		end
		local origPivot = model:GetPivot()
		local bbCF = model:GetBoundingBox()
		local centerCF = CFrame.new(bbCF.Position) * (origPivot - origPivot.Position)
		return centerCF, centerCF:Inverse() * origPivot
	end

	local function registerSummoningAltar(inst: Instance)
		if not inst:IsA("Model") or summoningAltars[inst] or inst:GetAttribute("AltarVfxBound") == true then
			return
		end
		inst:SetAttribute("AltarVfxBound", true)
		local main = inst:FindFirstChild("SummonMagicCircleVFX", true)
		local inner = inst:FindFirstChild("SummonMagicCircleInnerVFX", true)
		local mainPart = if main and main:IsA("BasePart") then main else nil
		local innerPart = if inner and inner:IsA("BasePart") then inner else nil
		local coreLight = if innerPart then innerPart:FindFirstChildOfClass("PointLight") else nil

		local coreCrystal = inst:FindFirstChild("Sanc_CoreCrystal", true)
		local coreCrystalOuter = inst:FindFirstChild("Sanc_CoreCrystal_Outer", true)
		local astroOuter = inst:FindFirstChild("Sanc_AstroOuter", true)
		local astroInner = inst:FindFirstChild("Sanc_AstroInner", true)
		local pitCrystals = inst:FindFirstChild("Sanc_PitCrystals", true)
		local coreModel = if coreCrystal and coreCrystal:IsA("Model") then coreCrystal else nil
		local coreOuterModel = if coreCrystalOuter and coreCrystalOuter:IsA("Model") then coreCrystalOuter else nil
		local outerModel = if astroOuter and astroOuter:IsA("Model") then astroOuter else nil
		local innerModel = if astroInner and astroInner:IsA("Model") then astroInner else nil
		local pitModel = if pitCrystals and pitCrystals:IsA("Model") then pitCrystals else nil

		local obeliskOrbits: { ObeliskOrbitMotion } = {}
		for i = 1, 6 do
			local orb = inst:FindFirstChild("Sanc_ObeliskOrbit_" .. i, true)
			if orb and orb:IsA("Model") then
				local orbCenterCF, orbPivotOffset = resolveCenteredPivot(orb)
				table.insert(obeliskOrbits, {
					Model = orb,
					BaseCenterCF = orbCenterCF,
					PivotOffset = orbPivotOffset,
					Speed = if i % 2 == 0 then 0.42 else -0.40,
					Phase = (i - 1) * 1.05,
				})
			end
		end

		local brazierLights: { PointLight } = {}
		for i = 1, 4 do
			local b = inst:FindFirstChild("BrazierFX_" .. i)
			local bl = if b then b:FindFirstChildOfClass("PointLight") else nil
			if bl then
				table.insert(brazierLights, bl)
			end
		end
		local haloPart = inst:FindFirstChild("CelestialHaloFX")
		local haloLight = if haloPart then haloPart:FindFirstChildOfClass("PointLight") else nil
		local baseCoreCenterCF, corePivotOffset = resolveCenteredPivot(coreModel)
		if not coreModel and haloPart and haloPart:IsA("BasePart") then
			baseCoreCenterCF = haloPart.CFrame
		end
		local baseCoreOuterCenterCF, coreOuterPivotOffset = resolveCenteredPivot(coreOuterModel)
		local baseAstroOuterCenterCF, astroOuterPivotOffset = resolveCenteredPivot(outerModel)
		local spinAxisAttr = if outerModel then outerModel:GetAttribute("SpinAxis") else nil
		local astroOuterSpinAxis = if typeof(spinAxisAttr) == "Vector3" and (spinAxisAttr :: Vector3).Magnitude > 0.01
			then (spinAxisAttr :: Vector3).Unit
			else nil
		local baseAstroInnerCenterCF, astroInnerPivotOffset = resolveCenteredPivot(innerModel)
		local basePitCrystalsCenterCF, pitCrystalsPivotOffset = resolveCenteredPivot(pitModel)

		local cometOrbits = attachSanctuaryAnimeVFX(inst, mainPart, innerPart, baseCoreCenterCF, obeliskOrbits)
		local altarBreathTargets: { BreathColorTarget } = {}
		collectBreathTargets(inst, altarBreathTargets, 0.0)

		summoningAltars[inst] = {
			MainPlate = mainPart,
			BaseMainCF = if mainPart then mainPart.CFrame else CFrame.identity,
			InnerPlate = innerPart,
			BaseInnerCF = if innerPart then innerPart.CFrame else CFrame.identity,
			CoreLight = coreLight,
			CoreCrystal = coreModel,
			BaseCoreCenterCF = baseCoreCenterCF,
			CorePivotOffset = corePivotOffset,
			CoreCrystalOuter = coreOuterModel,
			BaseCoreOuterCenterCF = baseCoreOuterCenterCF,
			CoreOuterPivotOffset = coreOuterPivotOffset,
			AstroOuter = outerModel,
			BaseAstroOuterCenterCF = baseAstroOuterCenterCF,
			AstroOuterPivotOffset = astroOuterPivotOffset,
			AstroOuterSpinAxis = astroOuterSpinAxis,
			AstroInner = innerModel,
			BaseAstroInnerCenterCF = baseAstroInnerCenterCF,
			AstroInnerPivotOffset = astroInnerPivotOffset,
			PitCrystals = pitModel,
			BasePitCrystalsCenterCF = basePitCrystalsCenterCF,
			PitCrystalsPivotOffset = pitCrystalsPivotOffset,
			ObeliskOrbits = obeliskOrbits,
			CometOrbits = cometOrbits,
			BrazierLights = brazierLights,
			HaloLight = haloLight,
			BreathTargets = altarBreathTargets,
		}
	end
	for _, tagged in ipairs(CollectionService:GetTagged("SummoningAltar")) do
		registerSummoningAltar(tagged)
	end
	local fallbackAltar = Workspace:FindFirstChild("Summoning_Altar", true)
	if fallbackAltar then
		registerSummoningAltar(fallbackAltar)
	end
	CollectionService:GetInstanceAddedSignal("SummoningAltar"):Connect(registerSummoningAltar)

	-- Tri-Altar Ascension Upgrade Rotunda: Celestial Orrery, Evolve Atom Crystal & Wings, Trait Amethyst Shards
	type RotundaRingSpec = {
		Model: Model,
		BasePivot: CFrame,
		SpinAxis: Vector3,
		Speed: number,
		BobGroup: string,
	}
	type RotundaLightSpec = {
		Light: PointLight,
		BaseBrightness: number,
		Phase: number,
		Speed: number,
	}
	type UpgradeRotundaMotion = {
		CraftCore: Model?,
		BaseCraftCoreCF: CFrame,
		EvolveCore: Model?,
		BaseEvolveCoreCF: CFrame,
		EvolveAura: Model?,
		BaseEvolveAuraCF: CFrame,
		TraitOrb: Model?,
		BaseTraitOrbCF: CFrame,
		TraitShards: Model?,
		BaseTraitShardsCF: CFrame,
		Rings: { RotundaRingSpec },
		Comets: { CometOrbitMotion },
		Lights: { RotundaLightSpec },
		BreathTargets: { BreathColorTarget },
	}
	local upgradeRotundas: { [Model]: UpgradeRotundaMotion } = {}

	local function ensurePointLight(parentPart: Instance, name: string, color: Color3, brightness: number, range: number): PointLight
		local existing = parentPart:FindFirstChild(name)
		if existing and existing:IsA("PointLight") then
			return existing
		end
		local pl = Instance.new("PointLight")
		pl.Name = name
		pl.Color = color
		pl.Brightness = brightness
		pl.Range = range
		pl.Shadows = false
		pl.Parent = parentPart
		return pl
	end

	local function registerUpgradeRotunda(inst: Instance)
		if not inst:IsA("Model") or upgradeRotundas[inst] then
			return
		end
		local vfxHosts = inst:FindFirstChild("VFX_Hosts")
		local kinFolder = inst:FindFirstChild("Upgrade_KineticSpheres")
		if not kinFolder then
			return
		end

		local function findKin(name: string): Model?
			local m = kinFolder:FindFirstChild(name, true)
			return if m and m:IsA("Model") then m else nil
		end

		local craftCore = findKin("Upg_Craft_OrreryCore")
		local evCore = findKin("Upg_Evolve_CoreCrystal")
		local evAura = findKin("Upg_Evolve_CoreAura")
		local traitOrb = findKin("Upg_Trait_CenterOrb")
		local traitShards = findKin("Upg_Trait_FloatingShards")

		local rings: { RotundaRingSpec } = {}
		local ringDefs = {
			{ name = "Upg_Craft_OrreryRing_1", speed = 1.15,  group = "Craft" },
			{ name = "Upg_Craft_OrreryRing_2", speed = -1.55, group = "Craft" },
			{ name = "Upg_Craft_OrreryRing_3", speed = 2.35,  group = "Craft" },
			{ name = "Upg_Evolve_AtomRing_1",  speed = 1.30,  group = "Evolve" },
			{ name = "Upg_Evolve_AtomRing_2",  speed = -1.30, group = "Evolve" },
		}
		for _, rd in ipairs(ringDefs) do
			local rm = findKin(rd.name)
			if rm then
				local axAttr = rm:GetAttribute("SpinAxis")
				local axis = if typeof(axAttr) == "Vector3" and (axAttr :: Vector3).Magnitude > 0.01
					then (axAttr :: Vector3).Unit
					else Vector3.yAxis
				table.insert(rings, {
					Model = rm,
					BasePivot = rm:GetPivot(),
					SpinAxis = axis,
					Speed = rd.speed,
					BobGroup = rd.group,
				})
			end
		end

		local comets: { CometOrbitMotion } = {}
		local lights: { RotundaLightSpec } = {}
		local starTex = VFXAssets.Textures.Star_1
		local sparkStarTex = VFXAssets.Textures.Star_3
		local lineTex = VFXAssets.Textures.Line_2
		local circleTex = VFXAssets.Textures.Circle_24
		local runeTex = VFXAssets.Textures.Symbol_3
		local trailTex = VFXAssets.Textures.Trail_18
		local fbFireSpec = VFXAssets.Flipbooks.FB_Fire_1_2
		local fbFireId = if type(fbFireSpec) == "table" then fbFireSpec.Id else tostring(fbFireSpec or "")

		if vfxHosts then
			-- 1. Left Wing: Craft Orrery Core Suction, Comets, Alchemy Flask Mist
			local craftFX = vfxHosts:FindFirstChild("Upg_CraftOrreryFX")
			if craftFX and craftFX:IsA("BasePart") then
				table.insert(lights, {
					Light = ensurePointLight(craftFX, "CraftOrreryLight", Color3.fromRGB(72, 224, 255), 1.85, 22),
					BaseBrightness = 1.85,
					Phase = 0.0,
					Speed = 2.6,
				})
				createAltarEmitter(craftFX, {
					Name = "OrreryManaSuction",
					Texture = lineTex,
					Shape = Enum.ParticleEmitterShape.Sphere,
					ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
					ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
					Orientation = Enum.ParticleOrientation.VelocityParallel,
					Squash = NumberSequence.new(-1.3),
					Rate = 12,
					Lifetime = NumberRange.new(1.0, 1.4),
					Speed = NumberRange.new(3.2, 5.2),
					LightEmission = 0.9,
					LightInfluence = 0,
					Brightness = 2.2,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.08),
						NumberSequenceKeypoint.new(0.45, 0.22),
						NumberSequenceKeypoint.new(1, 0.02),
					}),
					Color = ColorSequence.new(MONARCH_STOP_C, MONARCH_STOP_D),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.25, 0.2),
						NumberSequenceKeypoint.new(1, 1),
					}),
				})
				createAltarEmitter(craftFX, {
					Name = "OrreryStarSparkles",
					Texture = sparkStarTex,
					Rate = 6,
					Lifetime = NumberRange.new(0.9, 1.5),
					Speed = NumberRange.new(0.8, 2.2),
					SpreadAngle = Vector2.new(180, 180),
					LightEmission = 1,
					LightInfluence = 0,
					Brightness = 2.4,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.1),
						NumberSequenceKeypoint.new(0.4, 0.42),
						NumberSequenceKeypoint.new(1, 0.02),
					}),
					Color = ColorSequence.new(MONARCH_STOP_D, MONARCH_STOP_C),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.3, 0.1),
						NumberSequenceKeypoint.new(1, 1),
					}),
				})
				for ci, cs in ipairs({
					{ speed = 2.9,  rad = 3.55, tilt = CFrame.Angles(math.rad(62), math.rad(18), 0),   phase = 0.0,     col0 = MONARCH_STOP_C, col1 = MONARCH_STOP_D, halfWidth = 0.28, lifetime = 0.52 },
					{ speed = -2.4, rad = 3.85, tilt = CFrame.Angles(math.rad(-58), math.rad(-22), 0), phase = math.pi, col0 = MONARCH_STOP_D, col1 = MONARCH_STOP_B, halfWidth = 0.28, lifetime = 0.52 },
				}) do
					table.insert(comets, createOrbitComet(craftFX, "CraftOrreryComet_" .. ci, craftFX.CFrame, trailTex, cs))
				end
			end

			for _, flaskName in ipairs({ "Upg_CraftFlaskFX_1", "Upg_CraftFlaskFX_2" }) do
				local fl = vfxHosts:FindFirstChild(flaskName)
				if fl and fl:IsA("BasePart") then
					createAltarEmitter(fl, {
						Name = "AlchemyFlaskMist",
						Texture = circleTex,
						Rate = 4.5,
						Lifetime = NumberRange.new(1.1, 1.8),
						Speed = NumberRange.new(1.2, 2.6),
						SpreadAngle = Vector2.new(16, 16),
						EmissionDirection = Enum.NormalId.Top,
						Drag = 1.2,
						LightEmission = 0.85,
						LightInfluence = 0,
						Brightness = 2.0,
						Size = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.22),
							NumberSequenceKeypoint.new(0.5, 0.65),
							NumberSequenceKeypoint.new(1, 0.12),
						}),
						Color = ColorSequence.new(Color3.fromRGB(56, 226, 255), Color3.fromRGB(165, 243, 252)),
						Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.9),
							NumberSequenceKeypoint.new(0.3, 0.35),
							NumberSequenceKeypoint.new(1, 1),
						}),
					})
				end
			end

			-- 2. Center Evolve: Ascension Crystal Light, Starbursts, Comets, Vertical Sky Pillar
			local evFX = vfxHosts:FindFirstChild("Upg_EvolveFX")
			if evFX and evFX:IsA("BasePart") then
				table.insert(lights, {
					Light = ensurePointLight(evFX, "EvolveCoreLight", MONARCH_STOP_C, 2.25, 26),
					BaseBrightness = 2.25,
					Phase = 1.1,
					Speed = 2.2,
				})
				createAltarEmitter(evFX, {
					Name = "EvolveManaSuction",
					Texture = lineTex,
					Shape = Enum.ParticleEmitterShape.Sphere,
					ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
					ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
					Orientation = Enum.ParticleOrientation.VelocityParallel,
					Squash = NumberSequence.new(-1.4),
					Rate = 14,
					Lifetime = NumberRange.new(1.1, 1.5),
					Speed = NumberRange.new(4.2, 6.4),
					LightEmission = 0.9,
					LightInfluence = 0,
					Brightness = 2.4,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.1),
						NumberSequenceKeypoint.new(0.45, 0.26),
						NumberSequenceKeypoint.new(1, 0.03),
					}),
					Color = ColorSequence.new(MONARCH_STOP_C, MONARCH_STOP_A),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.25, 0.15),
						NumberSequenceKeypoint.new(1, 1),
					}),
				})
				createAltarEmitter(evFX, {
					Name = "EvolveStarFlares",
					Texture = starTex,
					Rate = 4.5,
					Lifetime = NumberRange.new(0.45, 0.9),
					Speed = NumberRange.new(0.5, 1.6),
					SpreadAngle = Vector2.new(180, 180),
					LightEmission = 1,
					LightInfluence = 0,
					Brightness = 2.7,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.15),
						NumberSequenceKeypoint.new(0.35, 1.45),
						NumberSequenceKeypoint.new(1, 0.02),
					}),
					Color = ColorSequence.new(MONARCH_STOP_D, MONARCH_STOP_A),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.25, 0.1),
						NumberSequenceKeypoint.new(1, 1),
					}),
				})
				for ci, cs in ipairs({
					{ speed = 2.7,  rad = 4.35, tilt = CFrame.Angles(math.rad(66), math.rad(20), 0),   phase = 0.5,             col0 = MONARCH_STOP_D, col1 = MONARCH_STOP_A, halfWidth = 0.36, lifetime = 0.58 },
					{ speed = -2.3, rad = 4.65, tilt = CFrame.Angles(math.rad(-66), math.rad(-20), 0), phase = math.pi + 0.5,   col0 = MONARCH_STOP_A, col1 = MONARCH_STOP_C, halfWidth = 0.34, lifetime = 0.58 },
				}) do
					table.insert(comets, createOrbitComet(evFX, "EvolveComet_" .. ci, evFX.CFrame, trailTex, cs))
				end
			end

			local evPitFX = vfxHosts:FindFirstChild("Upg_EvolvePitFX")
			if evPitFX and evPitFX:IsA("BasePart") then
				createAltarEmitter(evPitFX, {
					Name = "EvolveAscensionMotes",
					Texture = sparkStarTex,
					Rate = 10,
					Lifetime = NumberRange.new(1.5, 2.4),
					Speed = NumberRange.new(2.8, 5.2),
					SpreadAngle = Vector2.new(14, 14),
					EmissionDirection = Enum.NormalId.Top,
					Drag = 0.8,
					LightEmission = 0.95,
					LightInfluence = 0,
					Brightness = 2.4,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.12),
						NumberSequenceKeypoint.new(0.4, 0.35),
						NumberSequenceKeypoint.new(1, 0.04),
					}),
					Color = ColorSequence.new(MONARCH_STOP_D, MONARCH_STOP_B),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.2, 0.15),
						NumberSequenceKeypoint.new(1, 1),
					}),
				})
				if not evPitFX:FindFirstChild("EvolveSkyPillar") then
					local aBot = Instance.new("Attachment")
					aBot.Name = "EvolveSkyPillar_AttBot"
					aBot.Parent = evPitFX
					local aTop = Instance.new("Attachment")
					aTop.Name = "EvolveSkyPillar_AttTop"
					aTop.Position = Vector3.new(0, 30, 0)
					aTop.Parent = evPitFX
					local bm = Instance.new("Beam")
					bm.Name = "EvolveSkyPillar"
					bm.Attachment0 = aBot
					bm.Attachment1 = aTop
					bm.Texture = trailTex
					bm.TextureSpeed = 1.4
					bm.TextureLength = 2.2
					bm.FaceCamera = true
					bm.LightEmission = 0.9
					bm.LightInfluence = 0
					bm.Width0 = 3.0
					bm.Width1 = 0.65
					bm.Color = ColorSequence.new(MONARCH_STOP_C, MONARCH_STOP_A)
					bm.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.68),
						NumberSequenceKeypoint.new(0.45, 0.82),
						NumberSequenceKeypoint.new(1, 1),
					})
					bm.Parent = evPitFX
				end
			end

			-- 3. Right Wing: Trait / Potential Amethyst Resonance Orb + Rising Runes
			local traitFX = vfxHosts:FindFirstChild("Upg_TraitCrystalFX")
			if traitFX and traitFX:IsA("BasePart") then
				table.insert(lights, {
					Light = ensurePointLight(traitFX, "TraitOrbLight", MONARCH_STOP_A, 1.95, 24),
					BaseBrightness = 1.95,
					Phase = 2.3,
					Speed = 2.8,
				})
				createAltarEmitter(traitFX, {
					Name = "TraitOrbPulse",
					Texture = circleTex,
					Rate = 1.4,
					Lifetime = NumberRange.new(1.0, 1.4),
					Speed = NumberRange.new(0, 0.2),
					LightEmission = 0.9,
					LightInfluence = 0,
					Brightness = 2.2,
					LockedToPart = true,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.5),
						NumberSequenceKeypoint.new(0.6, 2.8),
						NumberSequenceKeypoint.new(1, 4.0),
					}),
					Color = ColorSequence.new(MONARCH_STOP_A, MONARCH_STOP_B),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.85),
						NumberSequenceKeypoint.new(0.35, 0.42),
						NumberSequenceKeypoint.new(1, 1),
					}),
				})
				createAltarEmitter(traitFX, {
					Name = "TraitOrbSparkles",
					Texture = sparkStarTex,
					Rate = 7,
					Lifetime = NumberRange.new(0.8, 1.4),
					Speed = NumberRange.new(0.6, 2.4),
					SpreadAngle = Vector2.new(180, 180),
					LightEmission = 1,
					LightInfluence = 0,
					Brightness = 2.5,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.12),
						NumberSequenceKeypoint.new(0.4, 0.45),
						NumberSequenceKeypoint.new(1, 0.02),
					}),
					Color = ColorSequence.new(MONARCH_STOP_D, MONARCH_STOP_A),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.25, 0.12),
						NumberSequenceKeypoint.new(1, 1),
					}),
				})
				for ci, cs in ipairs({
					{ speed = 3.2,  rad = 2.85, tilt = CFrame.Angles(math.rad(52), math.rad(-25), 0), phase = 1.0,             col0 = MONARCH_STOP_A, col1 = MONARCH_STOP_C, halfWidth = 0.25, lifetime = 0.48 },
					{ speed = -2.8, rad = 3.15, tilt = CFrame.Angles(math.rad(-48), math.rad(28), 0), phase = math.pi + 1.0,   col0 = MONARCH_STOP_B, col1 = MONARCH_STOP_D, halfWidth = 0.25, lifetime = 0.48 },
				}) do
					table.insert(comets, createOrbitComet(traitFX, "TraitComet_" .. ci, traitFX.CFrame, trailTex, cs))
				end
			end

			local traitPit = vfxHosts:FindFirstChild("Upg_TraitPitFX")
			if traitPit and traitPit:IsA("BasePart") then
				createAltarEmitter(traitPit, {
					Name = "TraitRuneRise",
					Texture = runeTex,
					Rate = 4.5,
					Lifetime = NumberRange.new(1.6, 2.5),
					Speed = NumberRange.new(1.8, 3.6),
					SpreadAngle = Vector2.new(28, 28),
					EmissionDirection = Enum.NormalId.Top,
					RotSpeed = NumberRange.new(-35, 35),
					Rotation = NumberRange.new(0, 360),
					LightEmission = 0.85,
					LightInfluence = 0,
					Brightness = 2.2,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.28),
						NumberSequenceKeypoint.new(0.5, 0.72),
						NumberSequenceKeypoint.new(1, 0.10),
					}),
					Color = ColorSequence.new(MONARCH_STOP_A, MONARCH_STOP_C),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.25, 0.15),
						NumberSequenceKeypoint.new(1, 1),
					}),
				})
			end

			-- 4. 4 Solo Leveling Mana Braziers (Azure-Indigo-Monarch Violet unified)
			local brazierThemes: { [string]: { light: Color3, c0: Color3, c1: Color3 } } = {
				Upg_BrazierFX_1 = { c0 = MONARCH_STOP_C, c1 = MONARCH_STOP_B, light = MONARCH_STOP_C },
				Upg_BrazierFX_2 = { c0 = MONARCH_STOP_D, c1 = MONARCH_STOP_C, light = MONARCH_STOP_D },
				Upg_BrazierFX_3 = { c0 = MONARCH_STOP_D, c1 = MONARCH_STOP_A, light = MONARCH_STOP_C },
				Upg_BrazierFX_4 = { c0 = MONARCH_STOP_A, c1 = MONARCH_STOP_B, light = MONARCH_STOP_A },
			}
			local bi = 0
			for bName, bTheme in pairs(brazierThemes) do
				bi += 1
				local bf = vfxHosts:FindFirstChild(bName)
				if bf and bf:IsA("BasePart") then
					table.insert(lights, {
						Light = ensurePointLight(bf, "BrazierLight", bTheme.light, 1.25, 12),
						BaseBrightness = 1.25,
						Phase = bi * 1.4,
						Speed = 6.2,
					})
					if fbFireId ~= "" then
						createAltarEmitter(bf, {
							Name = "RotundaBrazierFire",
							Texture = fbFireId,
							FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
							FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
							FlipbookFramerate = NumberRange.new((type(fbFireSpec) == "table" and fbFireSpec.Framerate) or 32),
							Rate = 10,
							Lifetime = NumberRange.new(0.45, 0.72),
							Speed = NumberRange.new(1.8, 3.0),
							SpreadAngle = Vector2.new(8, 8),
							EmissionDirection = Enum.NormalId.Top,
							Drag = 1.5,
							LightEmission = 0.85,
							LightInfluence = 0,
							Brightness = 2.0,
							Size = NumberSequence.new({
								NumberSequenceKeypoint.new(0, 0.35),
								NumberSequenceKeypoint.new(0.4, 0.85),
								NumberSequenceKeypoint.new(1, 0.12),
							}),
							Color = ColorSequence.new(bTheme.c0, bTheme.c1),
							Transparency = NumberSequence.new({
								NumberSequenceKeypoint.new(0, 0.8),
								NumberSequenceKeypoint.new(0.25, 0.12),
								NumberSequenceKeypoint.new(1, 1),
							}),
						})
					end
				end
			end
		end

		local rotundaBreathTargets: { BreathColorTarget } = {}
		collectBreathTargets(inst, rotundaBreathTargets, 1.4)

		upgradeRotundas[inst] = {
			CraftCore = craftCore,
			BaseCraftCoreCF = if craftCore then craftCore:GetPivot() else CFrame.identity,
			EvolveCore = evCore,
			BaseEvolveCoreCF = if evCore then evCore:GetPivot() else CFrame.identity,
			EvolveAura = evAura,
			BaseEvolveAuraCF = if evAura then evAura:GetPivot() else CFrame.identity,
			TraitOrb = traitOrb,
			BaseTraitOrbCF = if traitOrb then traitOrb:GetPivot() else CFrame.identity,
			TraitShards = traitShards,
			BaseTraitShardsCF = if traitShards then traitShards:GetPivot() else CFrame.identity,
			Rings = rings,
			Comets = comets,
			Lights = lights,
			BreathTargets = rotundaBreathTargets,
		}
	end
	for _, tagged in ipairs(CollectionService:GetTagged("UpgradeRotunda")) do
		registerUpgradeRotunda(tagged)
	end
	local fallbackRotunda = Workspace:FindFirstChild("Upgrade_Rotunda", true)
	if fallbackRotunda then
		registerUpgradeRotunda(fallbackRotunda)
	end
	CollectionService:GetInstanceAddedSignal("UpgradeRotunda"):Connect(registerUpgradeRotunda)

	-- Challenge Tower: Tower of God Monolith (Kinetic Astrolabe Halos, Shinsu Ring, Gate Sigil, Sea of Clouds & Torches)
	type ToGRingSpec = {
		Model: Model,
		BasePivot: CFrame,
		SpinAxis: Vector3,
		Speed: number,
	}
	type ToGPulseLight = {
		Light: PointLight,
		BaseBrightness: number,
		Amp: number,
		Speed: number,
		Phase: number,
	}
	type ToGMonolithMotion = {
		CoreOrb: Model?,
		BaseCoreOrbCF: CFrame,
		Rings: { ToGRingSpec },
		Comets: { CometOrbitMotion },
		PulsingLights: { ToGPulseLight },
		BreathTargets: { BreathColorTarget },
	}
	local togMonoliths: { [Model]: ToGMonolithMotion } = {}

	local function registerChallengeTowerMonolith(inst: Instance)
		if not inst:IsA("Model") or togMonoliths[inst] or inst:GetAttribute("ToGVfxBound") == true then
			return
		end
		local togModel = inst:FindFirstChild("ToG_Monolith")
		if not (togModel and togModel:IsA("Model")) then
			return
		end
		inst:SetAttribute("ToGVfxBound", true)

		local kinFolder = togModel:FindFirstChild("ToG_KineticRings")
		local vfxFolder = inst:FindFirstChild("Tower_VFX_Enhancements")

		local function findKinModel(name: string): Model?
			if not kinFolder then
				return nil
			end
			local m = kinFolder:FindFirstChild(name, true)
			return if m and m:IsA("Model") then m else nil
		end

		local coreOrb = findKinModel("ToG_Summit_CoreOrb")
		local rings: { ToGRingSpec } = {}
		local ringDefs = {
			{ name = "ToG_Summit_SunHaloRing1", speed = 0.24 },
			{ name = "ToG_Summit_SunHaloRing2", speed = -0.34 },
			{ name = "ToG_Mid_ShinsuRing",      speed = 0.42 },
			{ name = "ToG_Gate_FloatingHaloSigil", speed = 0.52 },
		}
		for _, rd in ipairs(ringDefs) do
			local rm = findKinModel(rd.name)
			if rm then
				local axAttr = rm:GetAttribute("SpinAxis")
				local axis = if typeof(axAttr) == "Vector3" and (axAttr :: Vector3).Magnitude > 0.01
					then (axAttr :: Vector3).Unit
					else Vector3.yAxis
				table.insert(rings, {
					Model = rm,
					BasePivot = rm:GetPivot(),
					SpinAxis = axis,
					Speed = rd.speed,
				})
			end
		end

		local comets: { CometOrbitMotion } = {}
		local lights: { ToGPulseLight } = {}
		local trailTex = VFXAssets.Textures.Trail_18
		local starTex = VFXAssets.Textures.Star_1
		local glintTex = VFXAssets.Textures.Star_3
		local sparkTex = VFXAssets.Textures.Line_2
		local fbFire = VFXAssets.Flipbooks.FB_Fire_1_2
		local fbSmoke = VFXAssets.Flipbooks.FB_Smoke_Ambience_4
		local smokeTex = VFXAssets.Textures.Smoke_4

		local function getHost(name: string): BasePart?
			if not vfxFolder then
				return nil
			end
			local p = vfxFolder:FindFirstChild(name)
			return if p and p:IsA("BasePart") then p else nil
		end

		-- 1. Summit Astrolabe Core: rising Solo Leveling Monarch flares, summit PointLight, and 2 monumental sky comets
		local summitHost = getHost("ToG_SummitFXHost")
		if summitHost then
			local pl = ensurePointLight(summitHost, "ToG_SummitCoreLight", MONARCH_STOP_C, 2.8, 60)
			table.insert(lights, { Light = pl, BaseBrightness = 2.8, Amp = 0.75, Speed = 2.2, Phase = 0 })

			createAltarEmitter(summitHost, {
				Name = "ToG_SummitManaAscent",
				Texture = sparkTex,
				Shape = Enum.ParticleEmitterShape.Sphere,
				ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
				Orientation = Enum.ParticleOrientation.VelocityParallel,
				Squash = NumberSequence.new(-1.35),
				Rate = 16,
				Lifetime = NumberRange.new(2.2, 3.6),
				Speed = NumberRange.new(7.5, 14.0),
				SpreadAngle = Vector2.new(24, 24),
				EmissionDirection = Enum.NormalId.Top,
				Drag = 0.6,
				LightEmission = 0.95,
				LightInfluence = 0,
				Brightness = 2.6,
				Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.4),
					NumberSequenceKeypoint.new(0.4, 1.1),
					NumberSequenceKeypoint.new(1, 0.15),
				}),
				Color = ColorSequence.new(MONARCH_STOP_D, MONARCH_STOP_A),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.25, 0.15),
					NumberSequenceKeypoint.new(0.8, 0.45),
					NumberSequenceKeypoint.new(1, 1),
				}),
			})
			createAltarEmitter(summitHost, {
				Name = "ToG_SummitStarFlares",
				Texture = starTex,
				Rate = 6,
				Lifetime = NumberRange.new(0.9, 1.6),
				Speed = NumberRange.new(1.5, 4.5),
				SpreadAngle = Vector2.new(180, 180),
				LightEmission = 1,
				LightInfluence = 0,
				Brightness = 2.8,
				Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.5),
					NumberSequenceKeypoint.new(0.4, 3.2),
					NumberSequenceKeypoint.new(1, 0.1),
				}),
				Color = ColorSequence.new(MONARCH_STOP_D, MONARCH_STOP_A),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.25, 0.1),
					NumberSequenceKeypoint.new(1, 1),
				}),
			})
			local summitComets = {
				{ speed = 0.85,  rad = 34.0, tilt = CFrame.Angles(math.rad(65), math.rad(18), 0),   phase = 0.0,     col0 = MONARCH_STOP_D, col1 = MONARCH_STOP_A, halfWidth = 1.65, lifetime = 1.15 },
				{ speed = -0.72, rad = 36.5, tilt = CFrame.Angles(math.rad(-62), math.rad(-20), 0), phase = math.pi, col0 = MONARCH_STOP_A, col1 = MONARCH_STOP_C, halfWidth = 1.55, lifetime = 1.15 },
			}
			for ci, cs in ipairs(summitComets) do
				table.insert(comets, createOrbitComet(summitHost, "ToG_SummitComet_" .. ci, summitHost.CFrame, trailTex, cs))
			end
		end

		-- 2. Mid-Shaft Shinsu Collar: flowing Monarch azure-indigo aura + 2 wide bridge-tier sky comets
		local shinsuHost = getHost("ToG_MidShinsuFXHost")
		if shinsuHost then
			local spl = ensurePointLight(shinsuHost, "ToG_MidShinsuLight", MONARCH_STOP_C, 2.2, 55)
			table.insert(lights, { Light = spl, BaseBrightness = 2.2, Amp = 0.55, Speed = 2.6, Phase = 1.2 })

			createAltarEmitter(shinsuHost, {
				Name = "ToG_MidShinsuMist",
				Texture = glintTex,
				Rate = 12,
				Lifetime = NumberRange.new(1.8, 2.8),
				Speed = NumberRange.new(4.0, 8.0),
				SpreadAngle = Vector2.new(85, 18),
				EmissionDirection = Enum.NormalId.Top,
				Drag = 0.8,
				LightEmission = 0.9,
				LightInfluence = 0,
				Brightness = 2.4,
				Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.35),
					NumberSequenceKeypoint.new(0.45, 1.35),
					NumberSequenceKeypoint.new(1, 0.12),
				}),
				Color = ColorSequence.new(MONARCH_STOP_C, MONARCH_STOP_A),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.25, 0.2),
					NumberSequenceKeypoint.new(1, 1),
				}),
			})
			local midComets = {
				{ speed = 0.92,  rad = 38.0, tilt = CFrame.Angles(math.rad(16), 0, math.rad(12)),   phase = 0.5,           col0 = MONARCH_STOP_C, col1 = MONARCH_STOP_A, halfWidth = 1.45, lifetime = 1.05 },
				{ speed = -0.82, rad = 39.5, tilt = CFrame.Angles(math.rad(-14), 0, math.rad(-14)), phase = math.pi + 0.5, col0 = MONARCH_STOP_D, col1 = MONARCH_STOP_B, halfWidth = 1.35, lifetime = 1.05 },
			}
			for ci, cs in ipairs(midComets) do
				table.insert(comets, createOrbitComet(shinsuHost, "ToG_ShinsuComet_" .. ci, shinsuHost.CFrame, trailTex, cs))
			end
		end

		-- 3. 3-Tier Sea of Clouds wrapping upper monolith heights (Y=177, 237, 322)
		for tier = 1, 3 do
			local cloudHost = getHost("TowerCloudLayer_" .. tier)
			if cloudHost then
				for _, old in ipairs(cloudHost:GetChildren()) do
					if old:IsA("ParticleEmitter") then
						old:Destroy()
					end
				end
				createAltarEmitter(cloudHost, {
					Name = "ToG_CloudSeaVolume_" .. tier,
					Texture = smokeTex,
					Shape = Enum.ParticleEmitterShape.Box,
					ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
					Rate = 7 + tier,
					Lifetime = NumberRange.new(6.8, 10.5),
					Speed = NumberRange.new(1.2, 3.0),
					SpreadAngle = Vector2.new(85, 10),
					EmissionDirection = Enum.NormalId.Top,
					Rotation = NumberRange.new(0, 360),
					RotSpeed = NumberRange.new(-10, 10),
					Drag = 0.35,
					LightEmission = 0.14,
					LightInfluence = 0.78,
					Brightness = 1.05,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 18 + tier * 2),
						NumberSequenceKeypoint.new(0.45, 34 + tier * 3),
						NumberSequenceKeypoint.new(1, 24 + tier * 2),
					}),
					Color = ColorSequence.new(Color3.fromRGB(218, 228, 248), Color3.fromRGB(165, 184, 218)),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.28, 0.56),
						NumberSequenceKeypoint.new(0.75, 0.72),
						NumberSequenceKeypoint.new(1, 1),
					}),
				})
				if fbSmoke then
					createAltarEmitter(cloudHost, {
						Name = "ToG_CloudSeaWisp_" .. tier,
						Texture = fbSmoke.Id,
						FlipbookLayout = fbSmoke.Layout,
						FlipbookMode = Enum.ParticleFlipbookMode.Loop,
						FlipbookFramerate = NumberRange.new(8),
						Shape = Enum.ParticleEmitterShape.Box,
						ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
						Rate = 4 + tier,
						Lifetime = NumberRange.new(5.5, 8.5),
						Speed = NumberRange.new(0.8, 2.2),
						SpreadAngle = Vector2.new(80, 12),
						Rotation = NumberRange.new(0, 360),
						RotSpeed = NumberRange.new(-14, 14),
						LightEmission = 0.18,
						LightInfluence = 0.72,
						Brightness = 1.1,
						Size = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 14 + tier * 2),
							NumberSequenceKeypoint.new(0.5, 26 + tier * 2),
							NumberSequenceKeypoint.new(1, 18 + tier * 2),
						}),
						Color = ColorSequence.new(Color3.fromRGB(228, 236, 255), Color3.fromRGB(182, 174, 228)),
						Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 1),
							NumberSequenceKeypoint.new(0.3, 0.68),
							NumberSequenceKeypoint.new(0.8, 0.82),
							NumberSequenceKeypoint.new(1, 1),
						}),
					})
				end
			end
		end

		-- 4. Apex Celestial Sky Beacon Beam from SpireBeaconBase (visible from entire lobby)
		local spireHost = getHost("SpireBeaconBase")
		if spireHost and not spireHost:FindFirstChild("ToG_SkyBeaconBeam") then
			local a0 = Instance.new("Attachment")
			a0.Name = "ToG_BeaconAtt0"
			a0.Position = Vector3.zero
			a0.Parent = spireHost
			local a1 = Instance.new("Attachment")
			a1.Name = "ToG_BeaconAtt1"
			a1.Position = Vector3.new(0, 210, 0)
			a1.Parent = spireHost

			local bm = Instance.new("Beam")
			bm.Name = "ToG_SkyBeaconBeam"
			bm.Attachment0 = a0
			bm.Attachment1 = a1
			bm.Texture = sparkTex
			bm.TextureSpeed = 0.45
			bm.TextureLength = 3.5
			bm.LightEmission = 0.92
			bm.LightInfluence = 0
			bm.Brightness = 2.6
			bm.FaceCamera = true
			bm.Width0 = 3.8
			bm.Width1 = 0.65
			bm.Color = ColorSequence.new(MONARCH_STOP_C, MONARCH_STOP_A)
			bm.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.25),
				NumberSequenceKeypoint.new(0.55, 0.58),
				NumberSequenceKeypoint.new(1, 1),
			})
			bm.Parent = spireHost
		end

		-- 5. Front Gate Abyssal Dust Motes, Gate Sigil Comet & Twin Brazier Flames
		local gateHaloHost = getHost("ToG_GateHaloFXHost")
		if gateHaloHost then
			createAltarEmitter(gateHaloHost, {
				Name = "ToG_GateHaloSparkles",
				Texture = glintTex,
				Rate = 7,
				Lifetime = NumberRange.new(1.1, 1.8),
				Speed = NumberRange.new(1.2, 3.0),
				SpreadAngle = Vector2.new(180, 180),
				LightEmission = 0.95,
				LightInfluence = 0,
				Brightness = 2.4,
				Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.25),
					NumberSequenceKeypoint.new(0.4, 0.95),
					NumberSequenceKeypoint.new(1, 0.08),
				}),
				Color = ColorSequence.new(MONARCH_STOP_D, MONARCH_STOP_A),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.25, 0.15),
					NumberSequenceKeypoint.new(1, 1),
				}),
			})
			table.insert(comets, createOrbitComet(
				gateHaloHost,
				"ToG_GateHaloComet",
				gateHaloHost.CFrame,
				trailTex,
				{
					speed = 1.35,
					rad = 9.5,
					tilt = CFrame.Angles(math.rad(90), 0, 0),
					phase = 0,
					col0 = MONARCH_STOP_D,
					col1 = MONARCH_STOP_A,
					halfWidth = 0.55,
					lifetime = 0.75,
				}
			))
		end

		local portalHost = getHost("PortalGateFXHost")
		if portalHost then
			local gpl = ensurePointLight(portalHost, "ToG_GateAbyssLight", MONARCH_STOP_C, 2.1, 36)
			table.insert(lights, { Light = gpl, BaseBrightness = 2.1, Amp = 0.45, Speed = 2.1, Phase = 0.6 })

			createAltarEmitter(portalHost, {
				Name = "ToG_AbyssalGateMotes",
				Texture = glintTex,
				Shape = Enum.ParticleEmitterShape.Box,
				ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
				Rate = 10,
				Lifetime = NumberRange.new(2.2, 3.6),
				Speed = NumberRange.new(1.5, 3.5),
				SpreadAngle = Vector2.new(35, 25),
				EmissionDirection = Enum.NormalId.Front,
				Drag = 0.7,
				LightEmission = 0.9,
				LightInfluence = 0,
				Brightness = 2.2,
				Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.2),
					NumberSequenceKeypoint.new(0.4, 0.62),
					NumberSequenceKeypoint.new(1, 0.05),
				}),
				Color = ColorSequence.new(MONARCH_STOP_C, MONARCH_STOP_A),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.25, 0.2),
					NumberSequenceKeypoint.new(1, 1),
				}),
			})
		end

		for ti, torchName in ipairs({ "StairTorchFlame_-1", "StairTorchFlame_1" }) do
			local torch = getHost(torchName)
			if torch then
				local tpl = ensurePointLight(torch, "ToG_TorchLight", MONARCH_STOP_D, 1.85, 28)
				table.insert(lights, { Light = tpl, BaseBrightness = 1.85, Amp = 0.48, Speed = 7.4, Phase = ti * 1.9 })
				if fbFire then
					createAltarEmitter(torch, {
						Name = "ToG_BrazierFlame",
						Texture = fbFire.Id,
						FlipbookLayout = fbFire.Layout,
						FlipbookMode = Enum.ParticleFlipbookMode.Loop,
						FlipbookFramerate = NumberRange.new(26),
						Orientation = Enum.ParticleOrientation.FacingCameraWorldUp,
						Rate = 10,
						Lifetime = NumberRange.new(0.55, 0.85),
						Speed = NumberRange.new(3.2, 5.5),
						SpreadAngle = Vector2.new(14, 14),
						EmissionDirection = Enum.NormalId.Top,
						Drag = 1.2,
						LightEmission = 0.72,
						LightInfluence = 0,
						Brightness = 2.2,
						Size = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 1.3),
							NumberSequenceKeypoint.new(0.35, 2.0),
							NumberSequenceKeypoint.new(1, 0.3),
						}),
						Color = ColorSequence.new(MONARCH_STOP_D, MONARCH_STOP_A),
						Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.55),
							NumberSequenceKeypoint.new(0.25, 0.1),
							NumberSequenceKeypoint.new(0.8, 0.45),
							NumberSequenceKeypoint.new(1, 1),
						}),
					})
				end
				createAltarEmitter(torch, {
					Name = "ToG_BrazierEmbers",
					Texture = starTex,
					Orientation = Enum.ParticleOrientation.VelocityParallel,
					Squash = NumberSequence.new(-1.1),
					Rate = 6,
					Lifetime = NumberRange.new(0.8, 1.4),
					Speed = NumberRange.new(5.0, 9.5),
					SpreadAngle = Vector2.new(20, 20),
					EmissionDirection = Enum.NormalId.Top,
					Drag = 2.2,
					LightEmission = 1,
					LightInfluence = 0,
					Brightness = 2.6,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.18),
						NumberSequenceKeypoint.new(0.45, 0.32),
						NumberSequenceKeypoint.new(1, 0.04),
					}),
					Color = ColorSequence.new(MONARCH_STOP_D, MONARCH_STOP_C),
				})
			end
		end

		for ki, kName in ipairs({ "KnightSpotHost_-1", "KnightSpotHost_1" }) do
			local kh = getHost(kName)
			if kh then
				local kpl = ensurePointLight(kh, "ToG_ColumnUplight", MONARCH_STOP_C, 1.35, 24)
				table.insert(lights, { Light = kpl, BaseBrightness = 1.35, Amp = 0.18, Speed = 1.8, Phase = ki * 1.4 })
			end
		end

		local towerBreathTargets: { BreathColorTarget } = {}
		collectBreathTargets(inst, towerBreathTargets, 2.8)
		local grandStair = Workspace:FindFirstChild("Tower_GrandStaircase", true)
		local stairM5 = if grandStair then grandStair:FindFirstChild("Tower_GrandStaircaseMesh5", true) else nil
		if stairM5 and stairM5:IsA("BasePart") then
			table.insert(towerBreathTargets, { Inst = stairM5, Kind = "Part", Phase = 2.6 })
		end

		togMonoliths[inst] = {
			CoreOrb = coreOrb,
			BaseCoreOrbCF = if coreOrb then coreOrb:GetPivot() else CFrame.identity,
			Rings = rings,
			Comets = comets,
			PulsingLights = lights,
			BreathTargets = towerBreathTargets,
		}
	end
	local initialTower = Workspace:FindFirstChild("Challenge_Tower", true)
	if initialTower then
		registerChallengeTowerMonolith(initialTower)
	end
	Workspace.DescendantAdded:Connect(function(desc: Instance)
		if desc.Name == "ToG_Monolith" and desc.Parent and desc.Parent.Name == "Challenge_Tower" then
			registerChallengeTowerMonolith(desc.Parent)
		end
	end)

	-- Environmental Landmarks VFX: Blacksmith Hearth/Chimney + North Waterfall Gorge Mist & Splash
	local forgeLights: { PointLight } = {}
	local gateLights: { PointLight } = {}
	local function setupLobbyAmbientVFX()
		local fbFire = VFXAssets.Flipbooks.FB_Fire_1_2
		local smokeTex = VFXAssets.Textures.Smoke_4
		local sparkTex = VFXAssets.Textures.Line_2

		local forge = Workspace:FindFirstChild("Blacksmith_Forge", true)
		if forge then
			local hearthHost = forge:FindFirstChild("ForgeVFXAnchorHost", true)
			if hearthHost and hearthHost:IsA("BasePart") then
				for _, pl in ipairs(hearthHost:GetChildren()) do
					if pl:IsA("PointLight") then
						table.insert(forgeLights, pl)
					end
				end
				if fbFire then
					createAltarEmitter(hearthHost, {
						Name = "ForgeHearthFire",
						Texture = fbFire.Id,
						FlipbookLayout = fbFire.Layout,
						FlipbookMode = Enum.ParticleFlipbookMode.Loop,
						FlipbookFramerate = NumberRange.new(26),
						Orientation = Enum.ParticleOrientation.FacingCameraWorldUp,
						Rate = 12,
						Lifetime = NumberRange.new(0.45, 0.72),
						Speed = NumberRange.new(3.5, 6.0),
						SpreadAngle = Vector2.new(12, 12),
						EmissionDirection = Enum.NormalId.Top,
						Drag = 1.2,
						LightEmission = 0.65,
						LightInfluence = 0,
						Brightness = 2.0,
						Size = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 1.4),
							NumberSequenceKeypoint.new(0.35, 2.2),
							NumberSequenceKeypoint.new(1, 0.35),
						}),
						Color = ColorSequence.new(Color3.fromRGB(255, 208, 74), Color3.fromRGB(232, 68, 18)),
						Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.6),
							NumberSequenceKeypoint.new(0.25, 0.1),
							NumberSequenceKeypoint.new(0.8, 0.45),
							NumberSequenceKeypoint.new(1, 1),
						}),
					})
				end
				createAltarEmitter(hearthHost, {
					Name = "ForgeAnvilSparks",
					Texture = sparkTex,
					Orientation = Enum.ParticleOrientation.VelocityParallel,
					Rate = 18,
					Lifetime = NumberRange.new(0.55, 1.05),
					Speed = NumberRange.new(8.0, 16.0),
					SpreadAngle = Vector2.new(55, 55),
					EmissionDirection = Enum.NormalId.Front,
					Acceleration = Vector3.new(0, -18, 0),
					Drag = 1.1,
					LightEmission = 1.0,
					LightInfluence = 0,
					Brightness = 2.6,
					Squash = NumberSequence.new(-0.35),
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.18),
						NumberSequenceKeypoint.new(0.5, 0.14),
						NumberSequenceKeypoint.new(1, 0.02),
					}),
					Color = ColorSequence.new(Color3.fromRGB(255, 232, 120), Color3.fromRGB(255, 102, 24)),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.05),
						NumberSequenceKeypoint.new(0.7, 0.25),
						NumberSequenceKeypoint.new(1, 1),
					}),
				})
			end
			local chimHost = forge:FindFirstChild("ForgeChimneyHost", true)
			if chimHost and chimHost:IsA("BasePart") then
				createAltarEmitter(chimHost, {
					Name = "ForgeChimneySmoke",
					Texture = smokeTex,
					Rate = 7,
					Lifetime = NumberRange.new(3.4, 5.2),
					Speed = NumberRange.new(4.5, 7.5),
					SpreadAngle = Vector2.new(16, 16),
					EmissionDirection = Enum.NormalId.Top,
					Acceleration = Vector3.new(1.8, 0.8, -1.2),
					Drag = 0.45,
					RotSpeed = NumberRange.new(-28, 28),
					LightInfluence = 0.65,
					Brightness = 0.85,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1.6),
						NumberSequenceKeypoint.new(0.45, 4.8),
						NumberSequenceKeypoint.new(1, 8.2),
					}),
					Color = ColorSequence.new(Color3.fromRGB(68, 72, 82), Color3.fromRGB(115, 122, 138)),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.85),
						NumberSequenceKeypoint.new(0.25, 0.42),
						NumberSequenceKeypoint.new(0.8, 0.72),
						NumberSequenceKeypoint.new(1, 1),
					}),
				})
			end
		end

		local wf = Workspace:FindFirstChild("North_Waterfall", true)
		if wf then
			local crestHost = wf:FindFirstChild("WaterfallCrestHost", true)
			local plungeHost = wf:FindFirstChild("WaterfallPlungeHost", true)
			if crestHost and crestHost:IsA("BasePart") then
				createAltarEmitter(crestHost, {
					Name = "WaterfallSprayDroplets",
					Texture = sparkTex,
					Orientation = Enum.ParticleOrientation.VelocityParallel,
					Rate = 34,
					Lifetime = NumberRange.new(0.95, 1.55),
					Speed = NumberRange.new(5.0, 10.5),
					SpreadAngle = Vector2.new(26, 14),
					EmissionDirection = Enum.NormalId.Front,
					Acceleration = Vector3.new(0, -34, 6),
					LightEmission = 0.35,
					LightInfluence = 0.5,
					Brightness = 1.4,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.35),
						NumberSequenceKeypoint.new(0.5, 0.52),
						NumberSequenceKeypoint.new(1, 0.15),
					}),
					Color = ColorSequence.new(Color3.fromRGB(220, 245, 255), Color3.fromRGB(130, 210, 245)),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.25),
						NumberSequenceKeypoint.new(0.75, 0.5),
						NumberSequenceKeypoint.new(1, 1),
					}),
				})
			end
			if plungeHost and plungeHost:IsA("BasePart") then
				createAltarEmitter(plungeHost, {
					Name = "WaterfallPlungeMist",
					Texture = smokeTex,
					Rate = 14,
					Lifetime = NumberRange.new(1.8, 3.0),
					Speed = NumberRange.new(4.0, 8.5),
					SpreadAngle = Vector2.new(65, 35),
					EmissionDirection = Enum.NormalId.Top,
					Drag = 1.6,
					RotSpeed = NumberRange.new(-35, 35),
					LightEmission = 0.22,
					LightInfluence = 0.65,
					Brightness = 1.15,
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 2.2),
						NumberSequenceKeypoint.new(0.4, 5.4),
						NumberSequenceKeypoint.new(1, 8.5),
					}),
					Color = ColorSequence.new(Color3.fromRGB(232, 248, 255), Color3.fromRGB(185, 228, 248)),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.78),
						NumberSequenceKeypoint.new(0.25, 0.32),
						NumberSequenceKeypoint.new(0.8, 0.68),
						NumberSequenceKeypoint.new(1, 1),
					}),
				})
			end
		end

		local trainUp = Workspace:FindFirstChild("Training_Camp_Upgrade", true)
		if trainUp then
			for _, desc in ipairs(trainUp:GetDescendants()) do
				if desc:IsA("PointLight") then
					table.insert(gateLights, desc)
				end
			end
		end
	end
	setupLobbyAmbientVFX()

	local summonBurstUntil = 0
	pcall(function()
		Remotes.GetEvent(Remotes.EventNames.GlobalSummonAnnounce).OnClientEvent:Connect(function()
			summonBurstUntil = os.clock() + 2.8
		end)
	end)

	-- Cache stylized ambient Blacksmith, Circling Birds & Villagers
	local blacksmithArm: BasePart? = nil
	local blacksmithArmCF = CFrame.identity
	local circlingBirds: { { Model: Model, Radius: number, Height: number, Speed: number, Phase: number } } = {}
	local ambientVillagers: { { Model: Model, BasePivot: CFrame, Phase: number } } = {}
	do
		local lobbyRef = Workspace:FindFirstChild("Lobby")
		if lobbyRef then
			for _, desc in ipairs(lobbyRef:GetDescendants()) do
				if desc:IsA("Model") then
					if desc:GetAttribute("IsBlacksmithSmith") then
						local arm = desc:FindFirstChild("HammerArm")
						if arm and arm:IsA("BasePart") then
							blacksmithArm = arm
							blacksmithArmCF = arm.CFrame
						end
					elseif desc:GetAttribute("IsCirclingBird") then
						table.insert(circlingBirds, {
							Model = desc,
							Radius = tonumber(desc:GetAttribute("OrbitRadius")) or 75,
							Height = tonumber(desc:GetAttribute("OrbitHeight")) or 135,
							Speed = tonumber(desc:GetAttribute("OrbitSpeed")) or 0.16,
							Phase = tonumber(desc:GetAttribute("OrbitPhase")) or 0,
						})
					elseif desc:GetAttribute("IsAmbientVillager") then
						table.insert(ambientVillagers, {
							Model = desc,
							BasePivot = desc:GetPivot(),
							Phase = #ambientVillagers * 1.37,
						})
					end
				end
			end
		end
	end

	local summonBreathPhase = 0
	local hubBreathPhase = 0
	local nextBreathSeqClock = 0

	RunService.RenderStepped:Connect(function(dtRender: number)
		auraElapsed += dtRender
		local renderNow = os.clock()
		local burstMult = if renderNow < summonBurstUntil then 3.2 else 1.0
		summonBreathPhase += dtRender * (if burstMult > 1 then 1.95 else 0.56)
		hubBreathPhase += dtRender * 0.56
		local updateBreathSeqs = renderNow >= nextBreathSeqClock
		if updateBreathSeqs then
			nextBreathSeqClock = renderNow + 0.05
		end
		for altarModel, aInfo in pairs(summoningAltars) do
			if not altarModel.Parent then
				summoningAltars[altarModel] = nil
			else
				if aInfo.MainPlate and aInfo.MainPlate.Parent then
					aInfo.MainPlate.CFrame = aInfo.BaseMainCF * CFrame.Angles(0, auraElapsed * 0.24 * burstMult, 0)
				end
				if aInfo.InnerPlate and aInfo.InnerPlate.Parent then
					local bobY = math.sin(auraElapsed * 1.9) * 0.14
					aInfo.InnerPlate.CFrame = aInfo.BaseInnerCF * CFrame.new(0, bobY, 0) * CFrame.Angles(0, -auraElapsed * 0.42 * burstMult, 0)
				end
				if aInfo.CoreLight and aInfo.CoreLight.Parent then
					aInfo.CoreLight.Brightness = (if burstMult > 1 then 4.0 else 1.75) + 0.50 * math.sin(auraElapsed * 2.4)
				end
				if aInfo.CoreCrystal and aInfo.CoreCrystal.Parent then
					local hoverY = math.sin(auraElapsed * 1.45) * 0.55
					aInfo.CoreCrystal:PivotTo(
						aInfo.BaseCoreCenterCF * CFrame.new(0, hoverY, 0) * CFrame.Angles(0, auraElapsed * 0.65 * burstMult, 0) * aInfo.CorePivotOffset
					)
				end
				if aInfo.CoreCrystalOuter and aInfo.CoreCrystalOuter.Parent then
					local hoverY = math.sin(auraElapsed * 1.45 + 0.4) * 0.55
					aInfo.CoreCrystalOuter:PivotTo(
						aInfo.BaseCoreOuterCenterCF * CFrame.new(0, hoverY, 0) * CFrame.Angles(0, -auraElapsed * 0.48 * burstMult, 0) * aInfo.CoreOuterPivotOffset
					)
				end
				if aInfo.AstroOuter and aInfo.AstroOuter.Parent then
					local spinRot = if aInfo.AstroOuterSpinAxis
						then CFrame.fromAxisAngle(aInfo.AstroOuterSpinAxis, auraElapsed * 0.46 * burstMult)
						else CFrame.Angles(0, 0, auraElapsed * 0.26)
					aInfo.AstroOuter:PivotTo(
						aInfo.BaseAstroOuterCenterCF * spinRot * aInfo.AstroOuterPivotOffset
					)
				end
				if aInfo.AstroInner and aInfo.AstroInner.Parent then
					aInfo.AstroInner:PivotTo(
						aInfo.BaseAstroInnerCenterCF * CFrame.Angles(0, 0, -auraElapsed * 0.46) * aInfo.AstroInnerPivotOffset
					)
				end
				if aInfo.PitCrystals and aInfo.PitCrystals.Parent then
					local pitBob = math.sin(auraElapsed * 1.6) * 0.24
					aInfo.PitCrystals:PivotTo(
						aInfo.BasePitCrystalsCenterCF * CFrame.new(0, pitBob, 0) * CFrame.Angles(0, auraElapsed * 0.20, 0) * aInfo.PitCrystalsPivotOffset
					)
				end
				for _, orb in ipairs(aInfo.ObeliskOrbits) do
					if orb.Model.Parent then
						local dy = math.sin(auraElapsed * 1.7 + orb.Phase) * 0.38
						orb.Model:PivotTo(
							orb.BaseCenterCF * CFrame.new(0, dy, 0) * CFrame.Angles(0, auraElapsed * orb.Speed, 0) * orb.PivotOffset
						)
					end
				end
				for _, cm in ipairs(aInfo.CometOrbits) do
					if cm.Anchor.Parent then
						local a = auraElapsed * cm.Speed + cm.Phase
						cm.Anchor.CFrame = (cm.CenterCF or aInfo.BaseCoreCenterCF) * cm.TiltCF * CFrame.new(math.cos(a) * cm.Radius, 0, math.sin(a) * cm.Radius)
					end
				end
				for bi, bl in ipairs(aInfo.BrazierLights) do
					if bl.Parent then
						bl.Brightness = 1.35 + 0.35 * math.sin(auraElapsed * 6.5 + bi * 1.6)
					end
				end
				if aInfo.HaloLight and aInfo.HaloLight.Parent then
					aInfo.HaloLight.Brightness = 1.65 + 0.45 * math.sin(auraElapsed * 2.2)
				end
				stepBreathTargets(aInfo.BreathTargets, summonBreathPhase, updateBreathSeqs)
			end
		end
		for rotModel, rInfo in pairs(upgradeRotundas) do
			if not rotModel.Parent then
				upgradeRotundas[rotModel] = nil
			else
				local bobCraft = math.sin(auraElapsed * 1.55) * 0.28
				local bobEvolve = math.sin(auraElapsed * 1.35) * 0.36
				local bobTrait = math.sin(auraElapsed * 1.65 + 1.0) * 0.30

				if rInfo.CraftCore and rInfo.CraftCore.Parent then
					rInfo.CraftCore:PivotTo(
						rInfo.BaseCraftCoreCF * CFrame.new(0, bobCraft, 0) * CFrame.Angles(math.sin(auraElapsed * 1.1) * 0.08, auraElapsed * 0.95, 0)
					)
				end
				if rInfo.EvolveCore and rInfo.EvolveCore.Parent then
					rInfo.EvolveCore:PivotTo(
						rInfo.BaseEvolveCoreCF * CFrame.new(0, bobEvolve, 0) * CFrame.Angles(0, auraElapsed * 0.72, 0)
					)
				end
				if rInfo.EvolveAura and rInfo.EvolveAura.Parent then
					local auraBob = math.sin(auraElapsed * 1.35 + 0.35) * 0.36
					rInfo.EvolveAura:PivotTo(
						rInfo.BaseEvolveAuraCF * CFrame.new(0, auraBob, 0) * CFrame.Angles(0, -auraElapsed * 0.55, 0)
					)
				end
				if rInfo.TraitOrb and rInfo.TraitOrb.Parent then
					rInfo.TraitOrb:PivotTo(
						rInfo.BaseTraitOrbCF * CFrame.new(0, bobTrait, 0) * CFrame.Angles(0, auraElapsed * 1.15, 0)
					)
				end
				if rInfo.TraitShards and rInfo.TraitShards.Parent then
					local shardBob = math.sin(auraElapsed * 1.65 + 2.2) * 0.24
					rInfo.TraitShards:PivotTo(
						rInfo.BaseTraitShardsCF
							* CFrame.new(0, shardBob, 0)
							* CFrame.Angles(math.sin(auraElapsed * 0.9) * 0.06, -auraElapsed * 0.85, math.cos(auraElapsed * 0.9) * 0.06)
					)
				end
				for _, rSpec in ipairs(rInfo.Rings) do
					if rSpec.Model.Parent then
						local rBob = if rSpec.BobGroup == "Craft" then bobCraft else bobEvolve
						rSpec.Model:PivotTo(
							rSpec.BasePivot * CFrame.new(0, rBob, 0) * CFrame.fromAxisAngle(rSpec.SpinAxis, auraElapsed * rSpec.Speed)
						)
					end
				end
				for _, cm in ipairs(rInfo.Comets) do
					if cm.Anchor.Parent and cm.CenterCF then
						local a = auraElapsed * cm.Speed + cm.Phase
						cm.Anchor.CFrame = cm.CenterCF * cm.TiltCF * CFrame.new(math.cos(a) * cm.Radius, 0, math.sin(a) * cm.Radius)
					end
				end
				for _, ls in ipairs(rInfo.Lights) do
					if ls.Light.Parent then
						ls.Light.Brightness = ls.BaseBrightness + 0.35 * math.sin(auraElapsed * ls.Speed + ls.Phase)
					end
				end
				stepBreathTargets(rInfo.BreathTargets, hubBreathPhase, updateBreathSeqs)
			end
		end
		for towerModel, tInfo in pairs(togMonoliths) do
			if not towerModel.Parent then
				togMonoliths[towerModel] = nil
			else
				if tInfo.CoreOrb and tInfo.CoreOrb.Parent then
					local orbBob = math.sin(auraElapsed * 1.4) * 1.65
					tInfo.CoreOrb:PivotTo(
						tInfo.BaseCoreOrbCF * CFrame.new(0, orbBob, 0) * CFrame.Angles(0, auraElapsed * 0.72, 0)
					)
				end
				for _, rSpec in ipairs(tInfo.Rings) do
					if rSpec.Model.Parent then
						rSpec.Model:PivotTo(
							rSpec.BasePivot * CFrame.fromAxisAngle(rSpec.SpinAxis, auraElapsed * rSpec.Speed)
						)
					end
				end
				for _, cm in ipairs(tInfo.Comets) do
					if cm.Anchor.Parent and cm.CenterCF then
						local a = auraElapsed * cm.Speed + cm.Phase
						cm.Anchor.CFrame = cm.CenterCF * cm.TiltCF * CFrame.new(math.cos(a) * cm.Radius, 0, math.sin(a) * cm.Radius)
					end
				end
				for _, ls in ipairs(tInfo.PulsingLights) do
					if ls.Light.Parent then
						ls.Light.Brightness = ls.BaseBrightness + ls.Amp * math.sin(auraElapsed * ls.Speed + ls.Phase)
					end
				end
				stepBreathTargets(tInfo.BreathTargets, hubBreathPhase, updateBreathSeqs)
			end
		end
		for _, fl in ipairs(forgeLights) do
			if fl.Parent then
				fl.Brightness = 2.25 + 0.55 * math.sin(auraElapsed * 8.2) + 0.25 * math.cos(auraElapsed * 14.5)
			end
		end
		for gi, gl in ipairs(gateLights) do
			if gl.Parent then
				gl.Brightness = 1.55 + 0.35 * math.sin(auraElapsed * 6.8 + gi * 2.1)
			end
		end
		for portalModel, pInfo in pairs(martianPortals) do
			if not portalModel.Parent then
				martianPortals[portalModel] = nil
			else
				if pInfo.SwirlPart and pInfo.SwirlPart.Parent then
					pInfo.SwirlPart.CFrame = pInfo.BaseSwirlCF * CFrame.Angles(0, 0, auraElapsed * 1.05)
				end
				if pInfo.SealPart and pInfo.SealPart.Parent then
					pInfo.SealPart.CFrame = pInfo.BaseSealCF * CFrame.Angles(0, 0, -auraElapsed * 0.24)
				end
				if pInfo.FloatPart and pInfo.FloatPart.Parent then
					local bobY = math.sin(auraElapsed * 2.0) * 0.55
					local tiltX = math.sin(auraElapsed * 0.9) * 0.025
					local tiltZ = math.cos(auraElapsed * 1.3) * 0.03
					pInfo.FloatPart.CFrame = pInfo.BaseFloatCF * CFrame.new(0, bobY, 0) * CFrame.Angles(tiltX, 0, tiltZ)
				end
				if pInfo.CoreLight and pInfo.CoreLight.Parent then
					local pulse = math.sin(auraElapsed * 2.8)
					pInfo.CoreLight.Brightness = 2.0 + 0.9 * pulse
					pInfo.CoreLight.Range = 36 + 5 * pulse
				end
				for _, rim in ipairs(pInfo.RimAtts) do
					if rim.Att.Parent then
						local a = rim.AngleOffset - auraElapsed * 0.58
						rim.Att.Position = Vector3.new(
							pInfo.RimCenter.X + 4.3 * math.cos(a),
							pInfo.RimCenter.Y + 5.1 * math.sin(a),
							0
						)
					end
				end
			end
		end
		for _, entry in pairs(unitVisuals) do
			stepUnitMotionC0(entry, dtRender, auraElapsed, renderNow)
		end
		for _, w in ipairs(mineWorkerVisuals) do
			if w.Visual and w.Visual.Model and w.Visual.Model.Parent then
				if renderNow >= w.NextSwingClock then
					w.NextSwingClock = renderNow + 1.65
					triggerUnitAttackVisual(w.Visual, w.NodePos, 1, false)
					if currentZoneId == "Mine_" .. tostring(w.ZoneIndex) then
						playMineHitVFX(w.NodePos, w.OreColor)
					end
				end
				stepUnitMotionC0(w.Visual, dtRender, auraElapsed, renderNow)
			end
		end
		if previewGokuEntry then
			local pEntry = previewGokuEntry
			if not pEntry.Model.Parent or (renderNow - pEntry.SkillStartClock) > UnitSkillVFXEngine.GetSkillDuration(pEntry.UnitId) + 0.65 then
				if pEntry.Model.Parent then
					pEntry.Model:Destroy()
				end
				previewGokuEntry = nil
			else
				stepUnitMotionC0(pEntry, dtRender, auraElapsed, renderNow)
			end
		end
		for ringModel, info in pairs(towerHaloRings) do
			if not ringModel.Parent then
				towerHaloRings[ringModel] = nil
			else
				ringModel:PivotTo(info.BasePivot * CFrame.Angles(0, auraElapsed * info.Speed, 0))
			end
		end
		if blacksmithArm and blacksmithArm.Parent then
			local swing = math.sin(auraElapsed * 4.8)
			blacksmithArm.CFrame = blacksmithArmCF * CFrame.Angles(math.rad(-25 + swing * 28), 0, 0)
		end
		for _, bird in ipairs(circlingBirds) do
			if bird.Model.Parent then
				local ang = auraElapsed * bird.Speed + bird.Phase
				local bx = math.cos(ang) * bird.Radius
				local bz = math.sin(ang) * bird.Radius
				local by = bird.Height + math.sin(auraElapsed * 1.4 + bird.Phase) * 3.5
				local nextAng = ang + 0.05
				local lookPt = Vector3.new(math.cos(nextAng) * bird.Radius, by, math.sin(nextAng) * bird.Radius)
				bird.Model:PivotTo(CFrame.lookAt(Vector3.new(bx, by, bz), lookPt) * CFrame.Angles(0, 0, math.rad(12)))
			end
		end
		for _, vil in ipairs(ambientVillagers) do
			if vil.Model.Parent then
				local bob = math.sin(auraElapsed * 1.6 + vil.Phase) * 0.08
				local yaw = math.sin(auraElapsed * 0.5 + vil.Phase) * 0.14
				vil.Model:PivotTo(vil.BasePivot * CFrame.new(0, bob, 0) * CFrame.Angles(0, yaw, 0))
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
		for _, entry in pairs(enemyVisuals) do
			stepEnemyPreAnimation(entry, dtSim, elapsed)
		end
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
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

		local activeFocusedEnemy = if focusedEnemyUID then enemyVisuals[focusedEnemyUID] else nil
		local hasActiveFocus = activeFocusedEnemy ~= nil and activeFocusedEnemy.LastHP > 0
		local isInTowerMode = (LocalPlayer:GetAttribute("CombatMode") == "Tower")

		-- Move ONLY PrimaryPart.CFrame; stay engaged right around focused/attacked enemy instead of chasing player
		-- In Tower mode, strictly preserve server-authoritative grid/BFS positions on entry.TargetPos
		for _, entry in pairs(unitVisuals) do
			local skillElapsed = nowClock - entry.SkillStartClock
			local skillDur = UnitSkillVFXEngine.GetSkillDuration(entry.UnitId)
			local isCastingSkill = (not entry.IsKnockedOut)
				and UnitSkillVFXEngine.IsSupportedUnit(entry.UnitId)
				and skillElapsed >= 0
				and skillElapsed <= skillDur

			if (not isInTowerMode) and entry.IsLocal and not entry.IsKnockedOut and isLocalCommanderAlive and root then
				local slotIdx = localSlotByGUID[entry.GUID] or 1
				local slotCount = math.max(1, totalLocalUnits)
				local atkTarget = entry.AttackTargetPos
				if hasActiveFocus and activeFocusedEnemy then
					local approachFrom = focusApproachOrigin or root.Position
					entry.TargetPos = GameConfig.ComputeCombatEngagePos(activeFocusedEnemy.CurrentPos, approachFrom, slotIdx, slotCount, entry.UnitId, isCastingSkill)
				elseif isCastingSkill and entry.SkillTargetPos then
					entry.TargetPos = GameConfig.ComputeCombatEngagePos(entry.SkillTargetPos, root.Position, slotIdx, slotCount, entry.UnitId, true)
				elseif (not focusedEnemyUID) and atkTarget and (nowClock - entry.AttackStartClock) <= 1.25 then
					entry.TargetPos = GameConfig.ComputeCombatEngagePos(atkTarget, root.Position, slotIdx, slotCount, entry.UnitId, isCastingSkill)
				else
					entry.TargetPos = computeClientFormationPos(root.Position, root.CFrame.LookVector, slotIdx, slotCount)
				end
			end

			local effectiveLerpAlpha = if isCastingSkill and GameConfig.RANGED_STANDOFF_UNITS[entry.UnitId]
				then math.clamp(dt * 15, 0, 1)
				else unitLerpAlpha

			local prevPos = entry.CurrentPos
			if (entry.CurrentPos - entry.TargetPos).Magnitude > 60 then
				entry.CurrentPos = entry.TargetPos
				prevPos = entry.TargetPos
			else
				entry.CurrentPos = entry.CurrentPos:Lerp(entry.TargetPos, effectiveLerpAlpha)
			end

			local stepDelta = entry.CurrentPos - prevPos
			local rawHorizSpeed = Vector3.new(stepDelta.X, 0, stepDelta.Z).Magnitude / math.max(dt, 1 / 240)
			if rawHorizSpeed > 120 then
				rawHorizSpeed = 0
			end
			entry.SmoothedSpeed += (rawHorizSpeed - entry.SmoothedSpeed) * math.clamp(dt * 7, 0, 1)

			local lookVec: Vector3? = nil
			local atkTarget = entry.AttackTargetPos
			local focusedEnemyEntry = if entry.IsLocal and focusedEnemyUID then enemyVisuals[focusedEnemyUID] else nil
			if isCastingSkill and entry.SkillTargetPos then
				lookVec = entry.SkillTargetPos - entry.CurrentPos
			elseif atkTarget and (nowClock - entry.AttackStartClock) <= 0.6 then
				lookVec = atkTarget - entry.CurrentPos
			elseif Vector3.new(stepDelta.X, 0, stepDelta.Z).Magnitude > 0.04 then
				lookVec = stepDelta
			elseif focusedEnemyEntry and focusedEnemyEntry.LastHP > 0 and (focusedEnemyEntry.CurrentPos - entry.CurrentPos).Magnitude <= 105 then
				lookVec = focusedEnemyEntry.CurrentPos - entry.CurrentPos
			else
				local toTarget = entry.TargetPos - entry.CurrentPos
				if Vector3.new(toTarget.X, 0, toTarget.Z).Magnitude > 0.25 then
					lookVec = toTarget
				elseif entry.IsLocal and isLocalCommanderAlive and root then
					lookVec = root.CFrame.LookVector
				end
			end
			local prevYaw = entry.FacingYaw
			if lookVec then
				local flatSq = lookVec.X * lookVec.X + lookVec.Z * lookVec.Z
				if flatSq > 0.0025 then
					local desiredYaw = math.atan2(-lookVec.X, -lookVec.Z)
					local yawDiff = math.atan2(math.sin(desiredYaw - entry.FacingYaw), math.cos(desiredYaw - entry.FacingYaw))
					local turnSpeed = if isCastingSkill then 36 elseif (atkTarget and (nowClock - entry.AttackStartClock) <= 0.6) then 18 else 9
					entry.FacingYaw += yawDiff * math.clamp(dt * turnSpeed, 0, 1)
				end
			end
			local yawStep = math.atan2(math.sin(entry.FacingYaw - prevYaw), math.cos(entry.FacingYaw - prevYaw))
			local rawYawVel = if rawHorizSpeed > 1.5 then math.clamp(yawStep / math.max(dt, 1 / 240), -6, 6) else 0
			entry.SmoothedYawVel += (rawYawVel - entry.SmoothedYawVel) * math.clamp(dt * 3, 0, 1)
			entry.LastYaw = entry.FacingYaw

			local unitScale = computeUnitWorldScale(GameConfig.Units[entry.UnitId])
			local bobY = 0
			local rotCF = CFrame.Angles(0, entry.FacingYaw, 0)
			if entry.IsKnockedOut then
				bobY = -entry.SoleOffsetY * 0.65
				rotCF = rotCF * CFrame.Angles(math.rad(85), 0, 0)
				local remain = math.max(0, entry.ReviveAtClock - serverNow)
				entry.StatusLabel.TextColor3 = Color3.fromRGB(255, 138, 138)
				entry.StatusLabel.Text = string.format("Revive %.1fs", remain)
			end

			local hoverOffsetY = if entry.IsKnockedOut then 0 else (entry.CurrentMotionHoverY * unitScale)
			local lungeOffsetZ = if entry.IsKnockedOut then 0 else (entry.CurrentMotionLungeZ * unitScale)
			local visualPos = if math.abs(lungeOffsetZ) > (if isCastingSkill then 0.001 else 0.25)
				then (CFrame.new(entry.CurrentPos) * rotCF * CFrame.new(0, 0, -lungeOffsetZ)).Position
				else entry.CurrentPos
			local floorY = resolveCachedFloorY(entry, visualPos, nowClock)
			local targetRootCF = CFrame.new(
				visualPos.X,
				floorY + entry.SoleOffsetY + bobY + hoverOffsetY,
				visualPos.Z
			)
				* rotCF
			local unitRoot = entry.RootPart or entry.Model.PrimaryPart
			if unitRoot then
				unitRoot.CFrame = targetRootCF
			else
				entry.Model:PivotTo(targetRootCF)
			end
		end

		-- Smooth Enemy/Boss interpolation + floor alignment + Dummy hit-recoil flinch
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

			local flinchCF = CFrame.identity
			if entry.EnemyId == "Lobby_TrainingDummy" then
				local ft = nowClock - entry.HitFlinchClock
				if ft >= 0 and ft <= 0.35 then
					local tiltRad = math.sin(ft * 26) * math.exp(-ft * 8.5) * math.rad(14)
					flinchCF = CFrame.Angles(-tiltRad, 0, tiltRad * 0.35)
				end
			elseif (stepDelta.X * stepDelta.X + stepDelta.Z * stepDelta.Z) > 0.0004 then
				local desiredYaw = math.atan2(-stepDelta.X, -stepDelta.Z)
				local yawDiff = math.atan2(math.sin(desiredYaw - entry.FacingYaw), math.cos(desiredYaw - entry.FacingYaw))
				entry.FacingYaw += yawDiff * math.clamp(dt * 12, 0, 1)
			end

			local floorY = resolveCachedFloorY(entry, entry.CurrentPos, nowClock)
			local bobY = if entry.Joints or entry.EnemyId == "Lobby_TrainingDummy" then 0 else math.sin(elapsed * 3.2 + entry.CurrentPos.Z) * 0.035
			local enemyCF = CFrame.new(entry.CurrentPos.X, floorY + entry.SoleOffsetY + bobY, entry.CurrentPos.Z)
				* CFrame.Angles(0, entry.FacingYaw, 0)
				* flinchCF
			local enemyRoot = entry.RootPart or entry.Model.PrimaryPart
			if enemyRoot and entry.EnemyId ~= "Lobby_TrainingDummy" then
				enemyRoot.CFrame = enemyCF
			else
				entry.Model:PivotTo(enemyCF)
			end
		end

		-- Glowing floor Target Lock ring + Highlight on currently focused enemy/dummy
		local focusEntry = if focusedEnemyUID then enemyVisuals[focusedEnemyUID] else nil
		if focusEntry and focusEntry.LastHP > 0 and focusEntry.Model.Parent then
			ensureVisualContainers()
			if not focusRingHub or not focusRingHub.Parent or not focusRingDisc or not focusRingDisc.Parent then
				if focusRingHub and focusRingHub.Parent then
					focusRingHub:Destroy()
				end
				if focusRingDisc and focusRingDisc.Parent then
					focusRingDisc:Destroy()
				end

				local hub = Instance.new("Part")
				hub.Name = "FocusedTargetHub"
				hub.Size = Vector3.new(0.2, 0.05, 0.2)
				hub.Transparency = 1
				hub.Anchored = true
				hub.CanCollide = false
				hub.CanTouch = false
				hub.CanQuery = false
				hub.CastShadow = false
				hub.Parent = vfxFolder
				focusRingHub = hub

				local disc = Instance.new("Part")
				disc.Name = "FocusedTargetRing"
				disc.Shape = Enum.PartType.Block
				disc.Size = Vector3.new(4.8, 0.04, 4.8)
				disc.Color = Color3.fromRGB(250, 204, 21)
				disc.Material = Enum.Material.SmoothPlastic
				disc.Transparency = 1
				disc.Anchored = true
				disc.CanCollide = false
				disc.CanTouch = false
				disc.CanQuery = false
				disc.CastShadow = false
				disc.Parent = vfxFolder
				local lockDecal = Instance.new("Decal")
				lockDecal.Name = "TargetLockRingDecal"
				lockDecal.Face = Enum.NormalId.Top
				lockDecal.Texture = VFXAssets.Textures.Crosshair_1
				lockDecal.Color3 = Color3.fromRGB(250, 204, 21)
				lockDecal.Transparency = 0.12
				lockDecal.Parent = disc
				focusRingDisc = disc

				local ringRadius = 2.65
				local ringCurve = ringRadius * 1.333
				local aF = Instance.new("Attachment")
				aF.CFrame = CFrame.new(0, 0, -ringRadius) * CFrame.Angles(math.rad(90), 0, 0)
				aF.Parent = hub
				local aB = Instance.new("Attachment")
				aB.CFrame = CFrame.new(0, 0, ringRadius) * CFrame.Angles(math.rad(90), 0, 0)
				aB.Parent = hub

				for _, sign in ipairs({ 1, -1 }) do
					local b = Instance.new("Beam")
					b.Name = if sign > 0 then "TargetArcA" else "TargetArcB"
					b.Attachment0 = aF
					b.Attachment1 = aB
					b.CurveSize0 = ringCurve * sign
					b.CurveSize1 = -ringCurve * sign
					b.Segments = 18
					b.FaceCamera = false
					b.Width0 = 0.24
					b.Width1 = 0.24
					b.LightEmission = 0.62
					b.LightInfluence = 0
					b.Color = ColorSequence.new(Color3.fromRGB(250, 204, 21), Color3.fromHex("#EF4444"))
					b.Transparency = NumberSequence.new(0.18)
					b.Parent = hub
				end
			end
			if focusRingHub and focusRingDisc then
				local pulse = 1 + 0.08 * math.sin(elapsed * 6.0)
				local dia = (if focusEntry.IsBoss then 6.6 else 4.8) * pulse
				local hubCF = CFrame.new(focusEntry.CurrentPos.X, focusEntry.CachedFloorY + 0.05, focusEntry.CurrentPos.Z)
					* CFrame.Angles(0, elapsed * 2.2, 0)
				focusRingHub.CFrame = hubCF
				focusRingDisc.Size = Vector3.new(dia, 0.04, dia)
				focusRingDisc.CFrame = hubCF
			end
			if not focusTargetHighlight then
				local hl = Instance.new("Highlight")
				hl.Name = "FocusedEnemyHighlight"
				hl.DepthMode = Enum.HighlightDepthMode.Occluded
				hl.FillColor = Color3.fromRGB(250, 204, 21)
				hl.FillTransparency = 0.88
				hl.OutlineColor = Color3.fromRGB(250, 204, 21)
				hl.OutlineTransparency = 0.15
				focusTargetHighlight = hl
			end
			if focusTargetHighlight and focusTargetHighlight.Adornee ~= focusEntry.Model then
				focusTargetHighlight.Adornee = focusEntry.Model
				focusTargetHighlight.Parent = focusEntry.Model
			end
		else
			if focusRingHub and focusRingHub.Parent then
				focusRingHub:Destroy()
			end
			if focusRingDisc and focusRingDisc.Parent then
				focusRingDisc:Destroy()
			end
			focusRingHub = nil
			focusRingDisc = nil
			if focusTargetHighlight and focusTargetHighlight.Parent then
				focusTargetHighlight:Destroy()
			end
			focusTargetHighlight = nil
		end

		-- Zone BGM & Tutorial beam updates (stations open strictly via click/prompt)
		if isLocalCommanderAlive and root then
			updateZoneBGM(root.Position)
			if tutorialStep == 1 or tutorialStep == 3 then
				evaluateTutorialProgress()
			end
		end
	end)
end

return WorldAndVFXController
