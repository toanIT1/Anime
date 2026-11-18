--!strict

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

local ClientRoot = script.Parent.Parent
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
	LeftHip: R15JointHandle?,
	RightHip: R15JointHandle?,
	LeftKnee: R15JointHandle?,
	RightKnee: R15JointHandle?,
}

type UnitVisualEntry = {
	GUID: string,
	UnitId: string,
	OwnerUserId: number,
	IsLocal: boolean,
	Potential: Types.RankTier,
	Model: Model,
	IsCatalogR15: boolean,
	AccessoryCount: number,
	Joints: R15JointMap?,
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
}

type EnemyVisualEntry = {
	EnemyUID: string,
	EnemyId: string,
	WorldId: Types.WorldId,
	IsBoss: boolean,
	Model: Model,
	CurrentPos: Vector3,
	TargetPos: Vector3,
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

local function setModelVisibility(model: Model, visible: boolean)
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			if desc.Name == "HumanoidRootPart" then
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

local function createThienMenhChiTuAura(model: Model): Folder
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	local auraFolder = Instance.new("Folder")
	auraFolder.Name = "ThienMenhChiTuAura"
	auraFolder.Parent = model

	if not root then
		return auraFolder
	end

	local cloudOffsets = {
		{ Offset = Vector3.new(0, 4.9, 0), Size = Vector3.new(2.6, 1.0, 2.2), Color = Color3.fromRGB(255, 250, 224) },
		{ Offset = Vector3.new(-1.1, 4.7, 0.2), Size = Vector3.new(1.8, 0.85, 1.7), Color = Color3.fromRGB(255, 232, 145) },
		{ Offset = Vector3.new(1.1, 4.7, -0.2), Size = Vector3.new(1.8, 0.85, 1.7), Color = Color3.fromRGB(255, 232, 145) },
	}

	local mainCloud: Part? = nil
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

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = puff
		weld.Parent = puff

		if i == 1 then
			mainCloud = puff
		end
	end

	local cloudPart = mainCloud :: Part
	local topAttach = Instance.new("Attachment")
	topAttach.Name = "SunbeamTop"
	topAttach.Position = Vector3.new(0, -0.2, 0)
	topAttach.Parent = cloudPart

	local bottomAttach = Instance.new("Attachment")
	bottomAttach.Name = "SunbeamBottom"
	bottomAttach.Position = Vector3.new(0, -1.0, 0)
	bottomAttach.Parent = root

	local sunBeam = Instance.new("Beam")
	sunBeam.Name = "GoldenSunbeam"
	sunBeam.Attachment0 = topAttach
	sunBeam.Attachment1 = bottomAttach
	sunBeam.Width0 = 2.4
	sunBeam.Width1 = 3.4
	sunBeam.FaceCamera = true
	sunBeam.LightEmission = 1
	sunBeam.Color = ColorSequence.new(Color3.fromRGB(255, 238, 130), Color3.fromRGB(255, 195, 55))
	sunBeam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.6, 0.45),
		NumberSequenceKeypoint.new(1, 0.9),
	})
	sunBeam.Parent = auraFolder

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "S_RankSparkles"
	sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 240, 140), Color3.fromRGB(255, 190, 40))
	sparkles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkles.Lifetime = NumberRange.new(0.8, 1.4)
	sparkles.Rate = 14
	sparkles.Speed = NumberRange.new(1.5, 3.0)
	sparkles.EmissionDirection = Enum.NormalId.Bottom
	sparkles.LightEmission = 1
	sparkles.Parent = cloudPart

	setAuraVisibility(auraFolder, not currentSettings.HideAuras)
	return auraFolder
end

local function createFallbackBlockyRig(name: string, primaryColor: Color3, accentColor: Color3, scale: number, isBoss: boolean): Model
	local model = Instance.new("Model")
	model.Name = name

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1) * scale
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CFrame = CFrame.new(0, 3 * scale, 0)
	root.Parent = model

	local function addLimb(partName: string, size: Vector3, offset: Vector3, color: Color3, material: Enum.Material?)
		local p = Instance.new("Part")
		p.Name = partName
		p.Size = size * scale
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = false
		p.CanCollide = false
		p.CFrame = root.CFrame * CFrame.new(offset * scale)
		p.Parent = model

		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = p
		w.Parent = p
	end

	addLimb("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 0, 0), primaryColor)
	addLimb("Head", Vector3.new(1.4, 1.4, 1.4), Vector3.new(0, 1.7, 0), if isBoss then accentColor else Color3.fromRGB(255, 224, 196))
	addLimb("LeftArm", Vector3.new(0.85, 1.9, 0.85), Vector3.new(-1.45, 0, 0), accentColor)
	addLimb("RightArm", Vector3.new(0.85, 1.9, 0.85), Vector3.new(1.45, 0, 0), accentColor)
	addLimb("LeftLeg", Vector3.new(0.9, 1.9, 0.9), Vector3.new(-0.5, -1.95, 0), Color3.fromRGB(36, 40, 52))
	addLimb("RightLeg", Vector3.new(0.9, 1.9, 0.9), Vector3.new(0.5, -1.95, 0), Color3.fromRGB(36, 40, 52))

	if isBoss then
		addLimb("BossCrown", Vector3.new(1.8, 0.7, 1.8), Vector3.new(0, 2.7, 0), Color3.fromRGB(255, 200, 60), Enum.Material.Neon)
	end

	model.PrimaryPart = root
	return model
end

local function createOverheadHUD(model: Model, displayName: string, nameColor: Color3, isUnit: boolean): (BillboardGui, Frame, Frame, TextLabel)
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	local gui = Instance.new("BillboardGui")
	gui.Name = "OverheadHUD"
	gui.Size = if isUnit then UDim2.fromOffset(156, 60) else UDim2.fromOffset(172, 52)
	gui.StudsOffset = if isUnit then Vector3.new(0, 4.3, 0) else Vector3.new(0, 4.9, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 120
	gui.Adornee = anchor
	gui.Parent = model

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = UITheme.Colors.ModalBody
	bg.BackgroundTransparency = 0.16
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bg

	local bgStroke = Instance.new("UIStroke")
	bgStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bgStroke.Color = UITheme.Stroke.TextDark
	bgStroke.Thickness = 2
	bgStroke.Parent = bg

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "NameLabel"
	nameLabel.Size = UDim2.new(1, -10, 0.38, 0)
	nameLabel.Position = UDim2.fromOffset(5, 2)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = UITheme.Fonts.Primary
	nameLabel.TextScaled = true
	nameLabel.TextColor3 = nameColor
	nameLabel.Text = displayName
	nameLabel.Parent = bg
	UIComponents.ApplyTextStroke(nameLabel, 2.2)

	local hpTrack = Instance.new("Frame")
	hpTrack.Name = "HPTrack"
	hpTrack.Size = UDim2.new(1, -12, 0.22, 0)
	hpTrack.Position = UDim2.new(0, 6, 0.42, 0)
	hpTrack.BackgroundColor3 = UITheme.Colors.ModalInnerDark
	hpTrack.BorderSizePixel = 0
	hpTrack.Parent = bg

	local hpCorner = Instance.new("UICorner")
	hpCorner.CornerRadius = UDim.new(1, 0)
	hpCorner.Parent = hpTrack

	local trackStroke = Instance.new("UIStroke")
	trackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	trackStroke.Color = UITheme.Stroke.TextDark
	trackStroke.Thickness = 1.5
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
	statusLabel.Size = UDim2.new(1, -10, 0.30, 0)
	statusLabel.Position = UDim2.new(0, 5, 0.67, 0)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = UITheme.Fonts.Primary
	statusLabel.TextScaled = true
	statusLabel.TextColor3 = Color3.fromRGB(240, 246, 255)
	statusLabel.Text = ""
	statusLabel.Parent = bg
	UIComponents.ApplyTextStroke(statusLabel, 1.9)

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
	anchor.Position = position + Vector3.new((math.random() - 0.5) * 2.5, 2.5, (math.random() - 0.5) * 2.5)
	anchor.Parent = vfxFolder

	local gui = Instance.new("BillboardGui")
	gui.Size = if isCrit or isSkill then UDim2.fromOffset(145, 48) else UDim2.fromOffset(105, 36)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 120
	gui.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = UITheme.Fonts.Primary
	label.TextScaled = true

	local stroke = UIComponents.ApplyTextStroke(label, if isCrit or isSkill then 3.0 else 2.4)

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

	local endPos = anchor.Position + Vector3.new(0, 3.8, 0)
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
			if type(unitDef.CharacterKey) == "string" then
				local byKey = unitsFolderAsset:FindFirstChild(unitDef.CharacterKey)
				if byKey and byKey:IsA("Model") then
					return byKey, true
				end
			end
			local byName = unitsFolderAsset:FindFirstChild(unitDef.Name)
			if byName and byName:IsA("Model") then
				return byName, true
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
	{ Key = "LeftHip", MotorName = "LeftHip", LimbName = "LeftUpperLeg" },
	{ Key = "RightHip", MotorName = "RightHip", LimbName = "RightUpperLeg" },
	{ Key = "LeftKnee", MotorName = "LeftKnee", LimbName = "LeftLowerLeg" },
	{ Key = "RightKnee", MotorName = "RightKnee", LimbName = "RightLowerLeg" },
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
		LeftHip = nil,
		RightHip = nil,
		LeftKnee = nil,
		RightKnee = nil,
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

local function ensureClientAccessoryWelds(model: Model)
	for _, desc in ipairs(model:GetChildren()) do
		if desc:IsA("Accessory") then
			local handle = desc:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				local hasWeld = false
				for _, child in ipairs(handle:GetChildren()) do
					if (child:IsA("Weld") or child:IsA("Motor6D") or child:IsA("WeldConstraint")) and child.Part0 and child.Part1 then
						hasWeld = true
						break
					end
				end
				if not hasWeld then
					local accAtt = handle:FindFirstChildOfClass("Attachment")
					local targetPart: BasePart? = nil
					local targetAtt: Attachment? = nil
					if accAtt then
						for _, mDesc in ipairs(model:GetDescendants()) do
							if mDesc:IsA("Attachment") and mDesc.Name == accAtt.Name and not mDesc:IsDescendantOf(desc) then
								local p = mDesc.Parent
								if p and p:IsA("BasePart") then
									targetPart = p
									targetAtt = mDesc
									break
								end
							end
						end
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
					else
						local fallback = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Head") or model.PrimaryPart
						if fallback and fallback:IsA("BasePart") then
							handle.CFrame = fallback.CFrame
							local w = Instance.new("Weld")
							w.Name = "AccessoryWeld"
							w.Part0 = handle
							w.Part1 = fallback
							w.Parent = handle
						end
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
		LeftHip = if leftLeg then makeR6Motor("LeftHip", torso, leftLeg, Vector3.new(0, leftLeg.Size.Y * 0.45, 0)) else nil,
		RightHip = if rightLeg then makeR6Motor("RightHip", torso, rightLeg, Vector3.new(0, rightLeg.Size.Y * 0.45, 0)) else nil,
		LeftKnee = nil,
		RightKnee = nil,
	}
end

local function prepareUnitModelForWorld(
	model: Model,
	startPos: Vector3,
	facingYaw: number
): R15JointMap?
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
			animator:Destroy()
		end
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.AutoRotate = false
		hum.PlatformStand = true
	end

	ensureClientAccessoryWelds(model)

	local joints = extractR15Joints(model)
	if not joints and root then
		joints = setupR6BlockyJoints(model, root)
	end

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

	model:PivotTo(CFrame.new(startPos) * CFrame.Angles(0, facingYaw, 0))
	return joints
end

local function buildUnitVisualInstance(
	guid: string,
	unitId: string,
	displayName: string,
	potential: Types.RankTier,
	isLocal: boolean,
	startPos: Vector3,
	facingYaw: number
): (Model, boolean, number, R15JointMap?, BillboardGui, Frame, Frame, TextLabel, Folder?)
	local unitDef = GameConfig.Units[unitId]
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
	local accCount = countModelAccessories(clonedModel)
	local joints = prepareUnitModelForWorld(clonedModel, startPos, facingYaw)

	clonedModel.Name = "Unit_" .. guid
	clonedModel.Parent = unitsFolder

	local titlePrefix = if potential == "S" then "[S] " else ""
	local nameColor = if potential == "S" then UITheme.Colors.TextGold else UITheme.Colors.TextWhite
	local billboard, hpFill, shieldFill, statusLabel = createOverheadHUD(clonedModel, titlePrefix .. displayName, nameColor, true)

	local auraFolder: Folder? = nil
	if potential == "S" then
		auraFolder = createThienMenhChiTuAura(clonedModel)
	end

	if not isLocal and currentSettings.HideOtherUnits then
		setModelVisibility(clonedModel, false)
	end

	return clonedModel, isR15, accCount, joints, billboard, hpFill, shieldFill, statusLabel, auraFolder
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

	local model, isCatalogR15, accCount, joints, billboard, hpFill, shieldFill, statusLabel, auraFolder =
		buildUnitVisualInstance(guid, unitId, displayName, potential, isLocal, startPos, 0)

	local entry: UnitVisualEntry = {
		GUID = guid,
		UnitId = unitId,
		OwnerUserId = ownerUserId,
		IsLocal = isLocal,
		Potential = potential,
		Model = model,
		IsCatalogR15 = isCatalogR15,
		AccessoryCount = accCount,
		Joints = joints,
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
			local template = findUnitAssetTemplate(entry.UnitId)
			local templateAccCount = if template then countModelAccessories(template) else 0
			if (not entry.IsCatalogR15) or (templateAccCount > entry.AccessoryCount) then
				local oldStatusText = entry.StatusLabel.Text
				local oldStatusColor = entry.StatusLabel.TextColor3
				local oldHPSize = entry.HPFill.Size
				local oldShieldSize = entry.ShieldFill.Size
				if entry.Model and entry.Model.Parent then
					entry.Model:Destroy()
				end
				local displayName = if unitDef then unitDef.Name else entry.UnitId
				local model, isR15, accCount, joints, billboard, hpFill, shieldFill, statusLabel, auraFolder =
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
				entry.IsCatalogR15 = isR15
				entry.AccessoryCount = accCount
				entry.Joints = joints
				entry.Billboard = billboard
				entry.HPFill = hpFill
				entry.ShieldFill = shieldFill
				entry.StatusLabel = statusLabel
				entry.AuraFolder = auraFolder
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

	local model: Model? = nil
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local enemyModels = if assets then assets:FindFirstChild("EnemyModels") else nil
	local template = if enemyModels then enemyModels:FindFirstChild(enemyId) else nil
	if template and template:IsA("Model") then
		model = template:Clone()
	else
		local scale = if isBoss then 2.1 else 1.15
		model = createFallbackBlockyRig(enemyUID, color, Color3.fromRGB(38, 32, 46), scale, isBoss)
	end

	local realModel = model :: Model
	realModel.Name = "Enemy_" .. enemyUID
	local startPos: Vector3 = if typeof(rawEnemy.Position) == "Vector3" then rawEnemy.Position else Vector3.new(0, 5, 0)
	realModel:PivotTo(CFrame.new(startPos))
	realModel.Parent = enemiesFolder

	local billboard, hpFill, _, hpLabel = createOverheadHUD(
		realModel,
		displayName,
		if isBoss then UITheme.Colors.TextGold else Color3.fromRGB(255, 142, 142),
		false
	)

	local maxHP = math.max(1, tonumber(rawEnemy.MaxHP) or 100)
	local curHP = math.max(0, tonumber(rawEnemy.CurrentHP) or maxHP)

	local entry: EnemyVisualEntry = {
		EnemyUID = enemyUID,
		EnemyId = enemyId,
		WorldId = worldId,
		IsBoss = isBoss,
		Model = realModel,
		CurrentPos = startPos,
		TargetPos = startPos,
		LastHP = curHP,
		MaxHP = maxHP,
		Billboard = billboard,
		HPFill = hpFill,
		HPLabel = hpLabel,
	}
	enemyVisuals[enemyUID] = entry
	return entry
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
			entry.AttackStartClock = nowClk
		end
	elseif clickCharge < entry.LastClickCharge and entry.LastClickCharge >= reqClicks - 1 and not entry.IsKnockedOut then
		local skillColor = if def then def.AccentColor else Color3.fromRGB(120, 210, 255)
		local targetType: Types.SkillTargetType = if def then def.SkillTarget else "Single"
		local radius = if def then def.SkillAoERadius else 12
		playSkillExplosionVFX(entry.CurrentPos, targetType, radius, skillColor, entry.IsLocal)
		entry.AttackStartClock = os.clock()
		if entry.IsLocal then
			WorldAndVFXController.PlayLocalSFX("Skill")
		end
	end
	entry.LastClickCharge = clickCharge

	if not entry.IsKnockedOut then
		local remaining = math.max(0, reqClicks - clickCharge)
		entry.StatusLabel.TextColor3 = Color3.fromRGB(165, 225, 255)
		entry.StatusLabel.Text = string.format("Skill: %d Clicks", remaining)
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
					spawnDamageNumber(entry.CurrentPos, delta, false, false, nil)
				end
				entry.LastHP = curHP
				entry.MaxHP = maxHP
				entry.HPFill.Size = UDim2.fromScale(math.clamp(curHP / maxHP, 0, 1), 1)
				entry.HPLabel.Text = string.format("%s / %s", formatCompact(curHP), formatCompact(maxHP))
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
						attacker.AttackStartClock = os.clock()
						if typeof(pos) == "Vector3" then
							attacker.AttackTargetPos = pos
						end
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
						caster.AttackStartClock = os.clock()
						if typeof(pos) == "Vector3" then
							caster.AttackTargetPos = pos
						end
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
	if (pos - GameConfig.DungeonArenas.Trial).Magnitude < 95 then
		return "Trial"
	elseif (pos - GameConfig.DungeonArenas.Raid).Magnitude < 110 then
		return "Raid"
	elseif pos.Z > 400 and math.abs(pos.X) < 120 then
		return "MiningZone"
	elseif pos.X > 250 and pos.X < 620 then
		return "DragonBall"
	elseif pos.X > 750 and pos.X < 1120 then
		return "OnePiece"
	elseif pos.X > 1250 and pos.X < 1620 then
		return "JujutsuKaisen"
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
		if currentZoneId == "MiningZone" then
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
		banner.Position = UDim2.fromScale(0.5, 0.088)
		banner.Size = UDim2.fromOffset(380, 34)
		banner.BackgroundColor3 = UITheme.Colors.CapsuleBg
		banner.BackgroundTransparency = 0.08
		banner.BorderSizePixel = 0
		banner.ZIndex = 18
		banner.Parent = hudLayer

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UITheme.Corners.Pill
		corner.Parent = banner

		local stroke = Instance.new("UIStroke")
		stroke.Color = UITheme.Colors.TextGoldWarm
		stroke.Thickness = 2
		stroke.Parent = banner

		local label = Instance.new("TextLabel")
		label.Name = "TutorialText"
		label.Size = UDim2.new(1, -24, 1, -4)
		label.Position = UDim2.fromOffset(12, 2)
		label.BackgroundTransparency = 1
		label.Font = UITheme.Fonts.Primary
		label.TextSize = 15
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.TextColor3 = Color3.fromRGB(255, 248, 214)
		label.Text = ""
		label.ZIndex = 19
		label.Parent = banner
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
	local hasKilled = (currentProfile.Achievements and currentProfile.Achievements.MonstersKilled > 0)

	if not hasAnyUnit then
		tutorialStep = 1
		ensureTutorialUI()
		if tutorialBannerLabel then
			tutorialBannerLabel.Text = "Bước 1/3: Tới Trụ Trứng mở Unit đầu tiên!"
		end
		local char = LocalPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local targetPos = GameConfig.Gacha.Eggs.DragonBall.Position
		if root and root.Position.X < 200 then
			targetPos = Vector3.new(0, 5, -46)
		end
		updateTutorialBeam(targetPos)
	elseif not hasEquippedSquad then
		tutorialStep = 2
		ensureTutorialUI()
		if tutorialBannerLabel then
			tutorialBannerLabel.Text = "Bước 2/3: Mở Túi Unit và lắp Unit vào Đội Hình!"
		end
		updateTutorialBeam(nil)
	elseif not (tutorialHasClickedAttack or hasKilled) then
		tutorialStep = 3
		ensureTutorialUI()
		if tutorialBannerLabel then
			tutorialBannerLabel.Text = "Bước 3/3: Tới bãi quái và Click để tấn công!"
		end
		local targetPos = GameConfig.Worlds.DragonBall.MobZones[1]
		for _, enemy in pairs(enemyVisuals) do
			targetPos = enemy.CurrentPos
			break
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
local CLIENT_FORMATION_RADIUS = 7.5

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

	local radius = CLIENT_FORMATION_RADIUS + math.max(0, totalSlots - 3) * 1.25
	local offset = (-flatForward * math.cos(angle) + flatRight * math.sin(angle)) * radius
	return cmdPos + offset
end

local function applyJointC0(handle: R15JointHandle?, offsetCF: CFrame, alpha: number)
	if not handle then
		return
	end
	local targetC0 = handle.OrigC0 * offsetCF
	if alpha >= 0.999 then
		handle.Motor.C0 = targetC0
	else
		handle.Motor.C0 = handle.Motor.C0:Lerp(targetC0, alpha)
	end
end

-- Unified Motor6D C0 animation for BOTH R15 and R6 Blocky Unit visuals (Idle / Walk-Run / Attack Slash)
local function stepUnitRigAnimation(entry: UnitVisualEntry, dt: number, elapsed: number, nowClock: number)
	local joints = entry.Joints
	if not joints then
		local root = entry.Model.PrimaryPart
		joints = extractR15Joints(entry.Model)
		if not joints and root then
			joints = setupR6BlockyJoints(entry.Model, root)
		end
		entry.Joints = joints
		if not joints then
			return
		end
	end

	local animAlpha = math.clamp(dt * 18, 0, 1)
	if entry.IsKnockedOut then
		applyJointC0(joints.Root, CFrame.identity, animAlpha)
		applyJointC0(joints.Waist, CFrame.identity, animAlpha)
		applyJointC0(joints.Neck, CFrame.identity, animAlpha)
		applyJointC0(joints.LeftShoulder, CFrame.identity, animAlpha)
		applyJointC0(joints.RightShoulder, CFrame.identity, animAlpha)
		applyJointC0(joints.LeftElbow, CFrame.identity, animAlpha)
		applyJointC0(joints.RightElbow, CFrame.identity, animAlpha)
		applyJointC0(joints.LeftHip, CFrame.identity, animAlpha)
		applyJointC0(joints.RightHip, CFrame.identity, animAlpha)
		applyJointC0(joints.LeftKnee, CFrame.identity, animAlpha)
		applyJointC0(joints.RightKnee, CFrame.identity, animAlpha)
		return
	end

	local atkElapsed = nowClock - entry.AttackStartClock
	local isAttacking = atkElapsed >= 0 and atkElapsed <= ATTACK_ANIM_DURATION
	local isRunning = entry.SmoothedSpeed >= 0.8
	local hasWaist = (joints.Waist ~= nil)

	local rootCF = CFrame.identity
	local waistCF = CFrame.identity
	local neckCF = CFrame.identity
	local lShoulderCF = CFrame.identity
	local rShoulderCF = CFrame.identity
	local lElbowCF = CFrame.identity
	local rElbowCF = CFrame.identity
	local lHipCF = CFrame.identity
	local rHipCF = CFrame.identity
	local lKneeCF = CFrame.identity
	local rKneeCF = CFrame.identity

	if isRunning then
		local freq = math.clamp(8.5 + entry.SmoothedSpeed * 0.30, 9.5, 16.0)
		local phase = elapsed * freq + entry.PhaseOffset
		local sinP = math.sin(phase)
		local cosP = math.cos(phase)
		local amp = math.clamp(entry.SmoothedSpeed / 14, 0.50, 1.15)
		local armSwing = sinP * math.rad(54 * amp)
		local legSwing = sinP * math.rad(48 * amp)

		-- Forward lean + stride bounce
		rootCF = CFrame.new(0, math.abs(cosP) * 0.14 * amp, 0) * CFrame.Angles(-math.rad(8 * amp), 0, 0)
		waistCF = CFrame.Angles(-math.rad(5 * amp), -sinP * math.rad(8 * amp), 0)
		neckCF = CFrame.Angles(math.rad(9 * amp), sinP * math.rad(5 * amp), 0)

		-- Alternating opposite-phase arm & leg swing
		lShoulderCF = CFrame.Angles(-armSwing, 0, -math.rad(6))
		rShoulderCF = CFrame.Angles(armSwing, 0, math.rad(6))
		lElbowCF = CFrame.Angles(math.rad(26) + math.max(0, -sinP) * math.rad(28 * amp), 0, 0)
		rElbowCF = CFrame.Angles(math.rad(26) + math.max(0, sinP) * math.rad(28 * amp), 0, 0)
		lHipCF = CFrame.Angles(legSwing, 0, 0)
		rHipCF = CFrame.Angles(-legSwing, 0, 0)
		lKneeCF = CFrame.Angles(-math.max(0, -sinP) * math.rad(42 * amp), 0, 0)
		rKneeCF = CFrame.Angles(-math.max(0, sinP) * math.rad(42 * amp), 0, 0)
	else
		-- Idle (SmoothedSpeed < 0.8): rhythmic breathing bob + gentle arm sway
		local breath = math.sin(elapsed * 2.6 + entry.PhaseOffset)
		local sway = math.cos(elapsed * 1.3 + entry.PhaseOffset)

		rootCF = CFrame.new(0, breath * 0.045, 0)
		waistCF = CFrame.new(0, breath * 0.04, 0)
			* CFrame.Angles(-math.rad(2.0) + breath * math.rad(2.8), sway * math.rad(2.5), 0)
		neckCF = CFrame.Angles(-breath * math.rad(2.0), -sway * math.rad(2.0), 0)
		lShoulderCF = CFrame.Angles(breath * math.rad(6.0), 0, -math.rad(6.0 + breath * 1.8))
		rShoulderCF = CFrame.Angles(-breath * math.rad(6.0), 0, math.rad(6.0 + breath * 1.8))
		lElbowCF = CFrame.Angles(math.rad(14 + breath * 3.0), 0, 0)
		rElbowCF = CFrame.Angles(math.rad(14 - breath * 3.0), 0, 0)
		lHipCF = CFrame.Angles(0, 0, -math.rad(2.0))
		rHipCF = CFrame.Angles(0, 0, math.rad(2.0))
		lKneeCF = CFrame.Angles(-math.rad(3.0), 0, 0)
		rKneeCF = CFrame.Angles(-math.rad(3.0), 0, 0)
	end

	if isAttacking then
		-- 0.25s decisive forward slash on RightShoulder (+ RightElbow on R15)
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

		local slashAlpha = math.clamp(dt * 38, 0, 1)
		rShoulderCF = CFrame.Angles(rPitch, rYaw, rRoll)
		rElbowCF = CFrame.Angles(elbowBend, 0, 0)
		waistCF = waistCF * CFrame.Angles(-math.rad(10), waistTurn, 0)

		if hasWaist then
			applyJointC0(joints.Root, rootCF, animAlpha)
			applyJointC0(joints.Waist, waistCF, slashAlpha)
		else
			applyJointC0(joints.Root, rootCF * waistCF, slashAlpha)
		end
		applyJointC0(joints.Neck, neckCF, animAlpha)
		applyJointC0(joints.LeftShoulder, lShoulderCF, animAlpha)
		applyJointC0(joints.RightShoulder, rShoulderCF, slashAlpha)
		applyJointC0(joints.LeftElbow, lElbowCF, animAlpha)
		applyJointC0(joints.RightElbow, rElbowCF, slashAlpha)
		applyJointC0(joints.LeftHip, lHipCF, animAlpha)
		applyJointC0(joints.RightHip, rHipCF, animAlpha)
		applyJointC0(joints.LeftKnee, lKneeCF, animAlpha)
		applyJointC0(joints.RightKnee, rKneeCF, animAlpha)
		return
	end

	if hasWaist then
		applyJointC0(joints.Root, rootCF, animAlpha)
		applyJointC0(joints.Waist, waistCF, animAlpha)
	else
		applyJointC0(joints.Root, rootCF * waistCF, animAlpha)
	end
	applyJointC0(joints.Neck, neckCF, animAlpha)
	applyJointC0(joints.LeftShoulder, lShoulderCF, animAlpha)
	applyJointC0(joints.RightShoulder, rShoulderCF, animAlpha)
	applyJointC0(joints.LeftElbow, lElbowCF, animAlpha)
	applyJointC0(joints.RightElbow, rElbowCF, animAlpha)
	applyJointC0(joints.LeftHip, lHipCF, animAlpha)
	applyJointC0(joints.RightHip, rHipCF, animAlpha)
	applyJointC0(joints.LeftKnee, lKneeCF, animAlpha)
	applyJointC0(joints.RightKnee, rKneeCF, animAlpha)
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

	-- Sync profile via central UIComponents bus
	UIComponents.EnsureProfileSyncStarted()
	local existingProfile = UIComponents.GetProfile()
	if existingProfile then
		applyProfileData(existingProfile)
	end
	UIComponents.OnProfileChanged(applyProfileData)

	-- Track click-to-attack for Tutorial Step 3
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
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
	local ringCheckAccum = 0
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

		-- 60 FPS Kinematic CFrame Unit interpolation + Unified R15/R6 Motor6D animations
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
					if flatAtk.Magnitude > 3.5 and flatAtk.Magnitude <= 30 then
						formPos = formPos + flatAtk.Unit * math.min(2.6, flatAtk.Magnitude - 3.0)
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

			local bobY = if entry.IsKnockedOut then -0.8 else 0
			local rotCF = CFrame.Angles(0, entry.FacingYaw, 0)
			if entry.IsKnockedOut then
				rotCF = rotCF * CFrame.Angles(math.rad(85), 0, 0)
				local remain = math.max(0, entry.ReviveAtClock - serverNow)
				entry.StatusLabel.TextColor3 = Color3.fromRGB(255, 130, 130)
				entry.StatusLabel.Text = string.format("Hồi sinh: %.1fs", remain)
			end

			entry.Model:PivotTo(CFrame.new(entry.CurrentPos + Vector3.new(0, bobY, 0)) * rotCF)
			stepUnitRigAnimation(entry, dt, elapsed, nowClock)
		end

		-- Smooth Enemy/Boss interpolation
		for _, entry in pairs(enemyVisuals) do
			entry.CurrentPos = entry.CurrentPos:Lerp(entry.TargetPos, enemyLerpAlpha)
			local bobY = math.sin(elapsed * 3.2 + entry.CurrentPos.Z) * 0.15
			entry.Model:PivotTo(CFrame.new(entry.CurrentPos + Vector3.new(0, bobY, 0)))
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
