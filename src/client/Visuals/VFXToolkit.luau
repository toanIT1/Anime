--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)

local VFXToolkit = {}

local currentVFXQuality: "Low" | "Medium" | "High" = "High"

export type QualityBudgets = {
	MaxParticles: number,
	MaxLights: number,
	MaxMeshes: number,
	ParticleScale: number,
}

local QUALITY_BUDGETS: { [string]: QualityBudgets } = {
	Low = { MaxParticles = 120, MaxLights = 0, MaxMeshes = 12, ParticleScale = 0.35 },
	Medium = { MaxParticles = 280, MaxLights = 2, MaxMeshes = 28, ParticleScale = 0.70 },
	High = { MaxParticles = 520, MaxLights = 4, MaxMeshes = 48, ParticleScale = 1.0 },
}

local activeLights = 0
local activeMeshes = 0

export type VisualScope = {
	OwnerKey: string,
	Cancelled: boolean,
	AddInstance: (inst: Instance) -> (),
	AddTween: (tween: Tween) -> (),
	AddConnection: (conn: RBXScriptConnection) -> (),
	Delay: (seconds: number, fn: () -> ()) -> (),
	Cancel: () -> (),
	GetCount: () -> number,
}

export type ProjectileOptions = {
	Parent: Folder,
	UnitId: string,
	Origin: Vector3,
	Target: Vector3,
	Duration: number?,
	Color: Color3?,
	AccentColor: Color3?,
	RigScale: number?,
	Scope: VisualScope?,
	OnImpact: ((Vector3) -> ())?,
}

local PROJECTILE_STYLES: { [string]: { Speed: number, ArcHeight: number, Radius: number, Length: number, Color: Color3, Accent: Color3 } } = {
	Bulma = { Speed = 72, ArcHeight = 0.8, Radius = 0.42, Length = 1.5, Color = Color3.fromRGB(74, 202, 255), Accent = Color3.fromRGB(220, 248, 255) },
	Genos = { Speed = 84, ArcHeight = 0.2, Radius = 0.52, Length = 2.4, Color = Color3.fromRGB(255, 118, 52), Accent = Color3.fromRGB(255, 232, 130) },
	Choso = { Speed = 110, ArcHeight = 0.0, Radius = 0.28, Length = 3.2, Color = Color3.fromRGB(190, 32, 68), Accent = Color3.fromRGB(255, 92, 128) },
	Dio = { Speed = 96, ArcHeight = 0.4, Radius = 0.20, Length = 1.8, Color = Color3.fromRGB(255, 212, 74), Accent = Color3.fromRGB(255, 245, 200) },
	Vegeta = { Speed = 80, ArcHeight = 1.2, Radius = 0.58, Length = 1.8, Color = Color3.fromRGB(94, 156, 255), Accent = Color3.fromRGB(205, 130, 255) },
	Gojo = { Speed = 76, ArcHeight = 0.3, Radius = 0.62, Length = 1.4, Color = Color3.fromRGB(107, 190, 255), Accent = Color3.fromRGB(255, 86, 118) },
	Goku = { Speed = 82, ArcHeight = 0.9, Radius = 0.55, Length = 1.6, Color = Color3.fromRGB(255, 184, 62), Accent = Color3.fromRGB(255, 248, 196) },
	Aizen = { Speed = 92, ArcHeight = 0.1, Radius = 0.34, Length = 2.8, Color = Color3.fromRGB(177, 117, 255), Accent = Color3.fromRGB(240, 224, 255) },
}

function VFXToolkit.SetVFXQuality(quality: string)
	if quality == "Low" or quality == "Medium" or quality == "High" then
		currentVFXQuality = quality
	end
end

function VFXToolkit.GetVFXQuality(): "Low" | "Medium" | "High"
	return currentVFXQuality
end

function VFXToolkit.GetQualityBudgets(quality: string?): QualityBudgets
	local key = if quality == "Low" or quality == "Medium" or quality == "High" then quality else currentVFXQuality
	return QUALITY_BUDGETS[key] or QUALITY_BUDGETS.High
end

function VFXToolkit.GetQualityScale(): number
	return VFXToolkit.GetQualityBudgets().ParticleScale
end

function VFXToolkit.GetActiveBudgetUsage(): (number, number)
	return activeLights, activeMeshes
end

function VFXToolkit.IsRangedProjectileUnit(unitId: string): boolean
	return PROJECTILE_STYLES[unitId] ~= nil
end

function VFXToolkit.CreateVisualScope(ownerKey: string): VisualScope
	local instances: { Instance } = {}
	local tweens: { Tween } = {}
	local conns: { RBXScriptConnection } = {}
	local threads: { thread } = {}
	local scope: VisualScope

	scope = {
		OwnerKey = ownerKey,
		Cancelled = false,
		AddInstance = function(inst: Instance)
			if scope.Cancelled then
				if inst.Parent then
					inst:Destroy()
				end
				return
			end
			table.insert(instances, inst)
		end,
		AddTween = function(tween: Tween)
			if scope.Cancelled then
				tween:Cancel()
				return
			end
			table.insert(tweens, tween)
		end,
		AddConnection = function(conn: RBXScriptConnection)
			if scope.Cancelled then
				conn:Disconnect()
				return
			end
			table.insert(conns, conn)
		end,
		Delay = function(seconds: number, fn: () -> ())
			if scope.Cancelled then
				return
			end
			local thr = task.delay(math.max(0, seconds), function()
				if not scope.Cancelled then
					fn()
				end
			end)
			table.insert(threads, thr)
		end,
		Cancel = function()
			if scope.Cancelled then
				return
			end
			scope.Cancelled = true
			for _, thr in ipairs(threads) do
				pcall(task.cancel, thr)
			end
			table.clear(threads)
			for _, conn in ipairs(conns) do
				conn:Disconnect()
			end
			table.clear(conns)
			for _, tw in ipairs(tweens) do
				pcall(function()
					tw:Cancel()
				end)
			end
			table.clear(tweens)
			for _, inst in ipairs(instances) do
				if inst.Parent then
					inst:Destroy()
				end
			end
			table.clear(instances)
		end,
		GetCount = function(): number
			return #instances + #tweens + #conns + #threads
		end,
	}
	return scope
end

export type R15SkillPose = {
	Root: CFrame,
	Waist: CFrame,
	Neck: CFrame,
	LeftShoulder: CFrame,
	RightShoulder: CFrame,
	LeftElbow: CFrame,
	RightElbow: CFrame,
	LeftWrist: CFrame,
	RightWrist: CFrame,
	LeftHip: CFrame,
	RightHip: CFrame,
	LeftKnee: CFrame,
	RightKnee: CFrame,
	LeftAnkle: CFrame,
	RightAnkle: CFrame,
}

export type PoseDegSpec = {
	RootPos: Vector3?,
	Root: Vector3?,
	Waist: Vector3?,
	Neck: Vector3?,
	LeftShoulderPos: Vector3?,
	LeftShoulder: Vector3?,
	RightShoulderPos: Vector3?,
	RightShoulder: Vector3?,
	LeftElbow: Vector3?,
	RightElbow: Vector3?,
	LeftWrist: Vector3?,
	RightWrist: Vector3?,
	LeftHip: Vector3?,
	RightHip: Vector3?,
	LeftKnee: Vector3?,
	RightKnee: Vector3?,
	LeftAnkle: Vector3?,
	RightAnkle: Vector3?,
}

export type PoseKeyframe = {
	Time: number,
	Pose: R15SkillPose,
	HoverY: number?,
	LungeZ: number?,
	Ease: ("Through" | "Accelerate" | "Decelerate")?,
}


local MAX_LIGHT_EMISSION = 1.0

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

function VFXToolkit.SmootherStep(t: number): number
	local c = clamp01(t)
	return c * c * c * (c * (c * 6 - 15) + 10)
end

function VFXToolkit.SubProgress(elapsed: number, tStart: number, tEnd: number): number
	if tEnd <= tStart then
		return if elapsed >= tEnd then 1 else 0
	end
	return clamp01((elapsed - tStart) / (tEnd - tStart))
end

local function radCF(deg: Vector3?): CFrame
	if not deg then
		return CFrame.identity
	end
	return CFrame.Angles(math.rad(deg.X), math.rad(deg.Y), math.rad(deg.Z))
end

local PROP_ANCESTOR_KEYWORDS = { "dummy", "trainingdummy", "npc", "enemy", "unit", "decor", "prop" }
local FLOOR_PART_KEYWORDS = {
	"floor",
	"ground",
	"terrain",
	"baseplate",
	"platform",
	"slab",
	"road",
	"path",
	"plaza",
	"tile",
	"courtyard",
	"yard",
	"stone",
	"rock",
	"cliff",
	"deck",
	"bridge",
	"step",
	"stair",
	"pedestal",
}
local EXCLUDE_CONTAINER_NAMES = {
	"ClientVFX",
	"ClientUnitVisuals",
	"ClientEnemyVisuals",
	"CombatVFX",
	"Units",
	"Enemies",
}

local floorRaycastParams = RaycastParams.new()
floorRaycastParams.FilterType = Enum.RaycastFilterType.Exclude
floorRaycastParams.RespectCanCollide = true

local function matchesAnyKeyword(nameStr: string, keywords: { string }): boolean
	local lower = string.lower(nameStr)
	for _, kw in ipairs(keywords) do
		if string.find(lower, kw, 1, true) then
			return true
		end
	end
	return false
end

local function findPropAncestorModel(inst: Instance): Model?
	local cur: Instance? = inst.Parent
	while cur and cur ~= Workspace do
		if cur:IsA("Model") and matchesAnyKeyword(cur.Name, PROP_ANCESTOR_KEYWORDS) then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

local function isValidFloorHit(hitInstance: Instance, hitNormal: Vector3): (boolean, Instance?)
	if hitInstance:IsA("Terrain") then
		return true, nil
	end
	if hitNormal.Y < 0.70 or not hitInstance:IsA("BasePart") then
		return false, hitInstance
	end
	local propModel = findPropAncestorModel(hitInstance)
	if propModel then
		return false, propModel
	end
	if matchesAnyKeyword(hitInstance.Name, FLOOR_PART_KEYWORDS) then
		return true, nil
	end
	if math.max(hitInstance.Size.X, hitInstance.Size.Z) >= 6.0 then
		return true, nil
	end
	return false, hitInstance
end

function VFXToolkit.ResolveFloorY(pos: Vector3, resolverFn: ((Vector3) -> number)?): number
	if resolverFn then
		return resolverFn(pos)
	end

	local filter: { Instance } = {}
	local localPlayer = Players.LocalPlayer
	if localPlayer and localPlayer.Character then
		table.insert(filter, localPlayer.Character)
	end
	for _, containerName in ipairs(EXCLUDE_CONTAINER_NAMES) do
		local container = Workspace:FindFirstChild(containerName)
		if container then
			table.insert(filter, container)
		end
	end
	floorRaycastParams.FilterDescendantsInstances = filter

	local curY = pos.Y + 4.0
	local bottomY = pos.Y - 60.0
	for _ = 1, 6 do
		local span = curY - bottomY
		if span <= 0.1 then
			break
		end
		local result = Workspace:Raycast(Vector3.new(pos.X, curY, pos.Z), Vector3.new(0, -span, 0), floorRaycastParams)
		if not result then
			break
		end
		local valid, rejectTarget = isValidFloorHit(result.Instance, result.Normal)
		if valid then
			return result.Position.Y
		end
		if rejectTarget then
			table.insert(filter, rejectTarget)
			floorRaycastParams.FilterDescendantsInstances = filter
		end
		curY = result.Position.Y - 0.15
	end

	local char = if localPlayer then localPlayer.Character else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position.Y - 3.0
	end
	return pos.Y - 3.0
end

function VFXToolkit.NeutralPose(): R15SkillPose
	return {
		Root = CFrame.identity,
		Waist = CFrame.identity,
		Neck = CFrame.identity,
		LeftShoulder = CFrame.Angles(0, 0, math.rad(-6)),
		RightShoulder = CFrame.Angles(0, 0, math.rad(6)),
		LeftElbow = CFrame.Angles(math.rad(14), 0, 0),
		RightElbow = CFrame.Angles(math.rad(14), 0, 0),
		LeftWrist = CFrame.identity,
		RightWrist = CFrame.identity,
		LeftHip = CFrame.Angles(0, 0, math.rad(-2)),
		RightHip = CFrame.Angles(0, 0, math.rad(2)),
		LeftKnee = CFrame.Angles(math.rad(-3), 0, 0),
		RightKnee = CFrame.Angles(math.rad(-3), 0, 0),
		LeftAnkle = CFrame.identity,
		RightAnkle = CFrame.identity,
	}
end

function VFXToolkit.BuildPoseFromDeg(spec: PoseDegSpec): R15SkillPose
	local lShRot = spec.LeftShoulder or Vector3.new(0, 0, -6)
	local rShRot = spec.RightShoulder or Vector3.new(0, 0, 6)
	local lElRot = spec.LeftElbow or Vector3.new(14, 0, 0)
	local rElRot = spec.RightElbow or Vector3.new(14, 0, 0)
	local lHipRot = spec.LeftHip or Vector3.new(0, 0, -2)
	local rHipRot = spec.RightHip or Vector3.new(0, 0, 2)
	local lKneeRot = spec.LeftKnee or Vector3.new(-3, 0, 0)
	local rKneeRot = spec.RightKnee or Vector3.new(-3, 0, 0)

	local rootCF = radCF(spec.Root)
	if spec.RootPos then
		rootCF = CFrame.new(spec.RootPos) * rootCF
	end
	local lShCF = radCF(lShRot)
	if spec.LeftShoulderPos then
		lShCF = CFrame.new(spec.LeftShoulderPos) * lShCF
	end
	local rShCF = radCF(rShRot)
	if spec.RightShoulderPos then
		rShCF = CFrame.new(spec.RightShoulderPos) * rShCF
	end

	return {
		Root = rootCF,
		Waist = radCF(spec.Waist),
		Neck = radCF(spec.Neck),
		LeftShoulder = lShCF,
		RightShoulder = rShCF,
		LeftElbow = radCF(lElRot),
		RightElbow = radCF(rElRot),
		LeftWrist = radCF(spec.LeftWrist),
		RightWrist = radCF(spec.RightWrist),
		LeftHip = radCF(lHipRot),
		RightHip = radCF(rHipRot),
		LeftKnee = radCF(lKneeRot),
		RightKnee = radCF(rKneeRot),
		LeftAnkle = radCF(spec.LeftAnkle),
		RightAnkle = radCF(spec.RightAnkle),
	}
end

function VFXToolkit.LerpPose(poseA: R15SkillPose, poseB: R15SkillPose, alpha: number): R15SkillPose
	local a = clamp01(alpha)
	return {
		Root = poseA.Root:Lerp(poseB.Root, a),
		Waist = poseA.Waist:Lerp(poseB.Waist, a),
		Neck = poseA.Neck:Lerp(poseB.Neck, a),
		LeftShoulder = poseA.LeftShoulder:Lerp(poseB.LeftShoulder, a),
		RightShoulder = poseA.RightShoulder:Lerp(poseB.RightShoulder, a),
		LeftElbow = poseA.LeftElbow:Lerp(poseB.LeftElbow, a),
		RightElbow = poseA.RightElbow:Lerp(poseB.RightElbow, a),
		LeftWrist = poseA.LeftWrist:Lerp(poseB.LeftWrist, a),
		RightWrist = poseA.RightWrist:Lerp(poseB.RightWrist, a),
		LeftHip = poseA.LeftHip:Lerp(poseB.LeftHip, a),
		RightHip = poseA.RightHip:Lerp(poseB.RightHip, a),
		LeftKnee = poseA.LeftKnee:Lerp(poseB.LeftKnee, a),
		RightKnee = poseA.RightKnee:Lerp(poseB.RightKnee, a),
		LeftAnkle = poseA.LeftAnkle:Lerp(poseB.LeftAnkle, a),
		RightAnkle = poseA.RightAnkle:Lerp(poseB.RightAnkle, a),
	}
end

function VFXToolkit.EvaluatePoseTimeline(
	keyframes: { PoseKeyframe },
	elapsed: number,
	totalDur: number,
	rigScale: number?,
	floorLift: { number }?
): (R15SkillPose, number, number)
	local scale = rigScale or 1
	if #keyframes == 0 then
		return VFXToolkit.NeutralPose(), 0, 0
	end

	local t = math.clamp(elapsed, 0, totalDur)
	local pose = keyframes[1].Pose
	local hoverY = keyframes[1].HoverY or 0
	local lungeZ = keyframes[1].LungeZ or 0

	if #keyframes == 1 then
		pose = keyframes[1].Pose
	elseif t <= keyframes[1].Time then
		pose = keyframes[1].Pose
		hoverY = keyframes[1].HoverY or 0
		lungeZ = keyframes[1].LungeZ or 0
	elseif t >= keyframes[#keyframes].Time then
		local last = keyframes[#keyframes]
		pose = last.Pose
		hoverY = last.HoverY or 0
		lungeZ = last.LungeZ or 0
	else
		for i = 1, #keyframes - 1 do
			local kfA = keyframes[i]
			local kfB = keyframes[i + 1]
			if t >= kfA.Time and t <= kfB.Time then
				local u = VFXToolkit.SubProgress(t, kfA.Time, kfB.Time)
				local ease = kfB.Ease
				local segAlpha = if ease == "Through" then u
					elseif ease == "Accelerate" then u * u
					elseif ease == "Decelerate" then 1 - (1 - u) * (1 - u)
					else VFXToolkit.SmootherStep(u)
				pose = VFXToolkit.LerpPose(kfA.Pose, kfB.Pose, segAlpha)
				local hA = kfA.HoverY or 0
				local hB = kfB.HoverY or 0
				hoverY = hA + (hB - hA) * segAlpha
				local lA = kfA.LungeZ or 0
				local lB = kfB.LungeZ or 0
				lungeZ = lA + (lB - lA) * segAlpha
				break
			end
		end
	end

	if floorLift and #floorLift > 0 then
		local sample = math.min(t * 30, #floorLift - 1)
		local index = math.floor(sample) + 1
		local lift = floorLift[index]
		local nextLift = floorLift[index + 1] or lift
		local span = math.min(1, totalDur * 30 - (index - 1))
		local alpha = if span > 0 then (sample % 1) / span else 0
		hoverY += lift + (nextLift - lift) * alpha
	end
	-- Negate lungeZ: skill keyframes author +LungeZ for forward lunge, while callers expect +recoilZ backward.
	return pose, hoverY * scale, -lungeZ * scale
end

function VFXToolkit.MakeSafePart(
	parent: Instance,
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function scheduleCleanup(inst: Instance, lifetime: number, scope: VisualScope?)
	if lifetime <= 0 then
		return
	end
	if RunService:IsRunning() then
		Debris:AddItem(inst, lifetime)
	elseif scope then
		scope.Delay(lifetime, function()
			if inst.Parent then
				inst:Destroy()
			end
		end)
	else
		task.delay(lifetime, function()
			if inst.Parent then
				inst:Destroy()
			end
		end)
	end
end

function VFXToolkit.SpawnVFXMesh(
	parent: Instance,
	meshName: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	tweenDur: number?,
	tweenGoal: { [string]: any }?
): BasePart
	local mat = material or Enum.Material.SmoothPlastic
	local trans = transparency or 0.25
	local mesh = VFXAssets.CreateMeshPart(meshName, parent, size, cf, color, mat, trans, false)
	local part: BasePart
	if mesh then
		part = mesh
	else
		part = VFXToolkit.MakeSafePart(parent, meshName .. "_Fallback", Enum.PartType.Ball, size, cf, color, mat, trans)
	end

	if tweenDur and tweenDur > 0 and tweenGoal then
		TweenService:Create(part, TweenInfo.new(tweenDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), tweenGoal):Play()
		scheduleCleanup(part, tweenDur + 0.06, nil)
	end

	return part
end

function VFXToolkit.EmitSpriteBurst(
	parent: Instance,
	pos: Vector3,
	textureId: string,
	count: number,
	config: {
		Name: string?,
		Color: Color3 | ColorSequence?,
		Size: NumberSequence?,
		Speed: NumberRange?,
		Lifetime: NumberRange?,
		SpreadAngle: Vector2?,
		LightEmission: number?,
		Brightness: number?,
		Drag: number?,
		Acceleration: Vector3?,
		Orientation: Enum.ParticleOrientation?,
		RotSpeed: NumberRange?,
		Rotation: NumberRange?,
		ZOffset: number?,
		Squash: NumberSequence?,
		Transparency: NumberSequence?,
		EmitDelay: number?,
		AnchorCFrame: CFrame?,
		EmissionDirection: Enum.NormalId?,
	}
): (Part, ParticleEmitter)
	local anchor = VFXToolkit.MakeSafePart(
		parent,
		config.Name or "SpriteBurstAnchor",
		Enum.PartType.Ball,
		Vector3.new(0.2, 0.2, 0.2),
		config.AnchorCFrame or CFrame.new(pos),
		Color3.new(1, 1, 1),
		Enum.Material.SmoothPlastic,
		1
	)
	local resolvedEmission = math.min(config.LightEmission or 0.50, MAX_LIGHT_EMISSION)
	local em = Instance.new("ParticleEmitter")
	em.Texture = textureId
	em.Enabled = false
	em.LightEmission = resolvedEmission
	em.Brightness = config.Brightness or (if resolvedEmission >= 0.40 then 3.2 else 1.25)
	em.LightInfluence = 0
	if config.EmissionDirection then
		em.EmissionDirection = config.EmissionDirection
	end
	if typeof(config.Color) == "Color3" then
		em.Color = ColorSequence.new(config.Color :: Color3)
	elseif config.Color then
		em.Color = config.Color :: ColorSequence
	else
		em.Color = ColorSequence.new(Color3.new(1, 1, 1))
	end
	em.Size = config.Size or NumberSequence.new(1.5, 0)
	em.Speed = config.Speed or NumberRange.new(10, 22)
	em.Lifetime = config.Lifetime or NumberRange.new(0.28, 0.50)
	em.SpreadAngle = config.SpreadAngle or Vector2.new(180, 180)
	em.Drag = config.Drag or 4
	em.Acceleration = config.Acceleration or Vector3.zero
	em.Orientation = config.Orientation or Enum.ParticleOrientation.FacingCamera
	em.RotSpeed = config.RotSpeed or NumberRange.new(-120, 120)
	em.Rotation = config.Rotation or NumberRange.new(0, 360)
	em.ZOffset = config.ZOffset or 0.5
	em.Squash = config.Squash or NumberSequence.new(0)
	em.Transparency = config.Transparency or NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.0),
		NumberSequenceKeypoint.new(0.55, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	em.Parent = anchor

	local emitCount = math.max(1, math.floor(count))
	local delaySec = config.EmitDelay or 0
	if delaySec > 0 then
		task.delay(delaySec, function()
			if em.Parent then
				em:Emit(emitCount)
			end
		end)
	else
		em:Emit(emitCount)
	end

	scheduleCleanup(anchor, em.Lifetime.Max + delaySec + 0.15, nil)
	return anchor, em
end

export type ApplyFlipbookOverrides = {
	Framerate: number?,
	Mode: Enum.ParticleFlipbookMode?,
	LightEmission: number?,
	Brightness: number?,
	Color: ColorSequence?,
	Orientation: Enum.ParticleOrientation?,
	StartRandom: boolean?,
}

export type FlipbookBurstOptions = {
	Count: number?,
	Size: (NumberSequence | number)?,
	Lifetime: (NumberRange | number)?,
	Color: (ColorSequence | Color3)?,
	Speed: (NumberRange | number)?,
	Rotation: NumberRange?,
	LightEmission: number?,
	Brightness: number?,
	ZOffset: number?,
	Orientation: Enum.ParticleOrientation?,
	Mode: Enum.ParticleFlipbookMode?,
	Framerate: number?,
	Squash: NumberSequence?,
	LockedToPart: boolean?,
	Offset: Vector3?,
	EmitDelay: number?,
}

function VFXToolkit.ApplyFlipbook(
	emitter: ParticleEmitter,
	flipbookKey: string,
	overrides: ApplyFlipbookOverrides?
): boolean
	local def = VFXAssets.GetFlipbook(flipbookKey)
	if not def then
		return false
	end

	local fps = if overrides and overrides.Framerate ~= nil then overrides.Framerate else def.Framerate
	emitter.Texture = def.Id
	emitter.FlipbookLayout = def.Layout
	emitter.FlipbookMode = if overrides and overrides.Mode then overrides.Mode else def.Mode
	emitter.FlipbookFramerate = NumberRange.new(fps, fps)
	emitter.FlipbookStartRandom = if overrides and overrides.StartRandom == true then true else false
	emitter.LightInfluence = 0

	if overrides and overrides.LightEmission ~= nil then
		emitter.LightEmission = overrides.LightEmission
	elseif def.LightEmission ~= nil then
		emitter.LightEmission = def.LightEmission
	end

	if overrides and overrides.Brightness ~= nil then
		emitter.Brightness = overrides.Brightness
	elseif def.Brightness ~= nil then
		emitter.Brightness = def.Brightness
	end

	if overrides and overrides.Color then
		emitter.Color = overrides.Color
	end

	if overrides and overrides.Orientation then
		emitter.Orientation = overrides.Orientation
	elseif def.Orientation then
		emitter.Orientation = def.Orientation
	end

	return true
end

function VFXToolkit.SpawnFlipbookBurst(
	parent: Instance,
	flipbookKey: string,
	opts: FlipbookBurstOptions?
): ParticleEmitter?
	if not VFXAssets.GetFlipbook(flipbookKey) then
		return nil
	end

	local mountTarget: Instance = parent
	if parent:IsA("BasePart") then
		local att = Instance.new("Attachment")
		att.Name = "FlipbookBurstAtt_" .. flipbookKey
		att.Position = if opts and opts.Offset then opts.Offset else Vector3.zero
		att.Parent = parent
		mountTarget = att
	end

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "FB_" .. flipbookKey
	emitter.Enabled = false

	local colorSeq: ColorSequence? = nil
	if opts and opts.Color ~= nil then
		if typeof(opts.Color) == "Color3" then
			colorSeq = ColorSequence.new(opts.Color :: Color3)
		else
			colorSeq = opts.Color :: ColorSequence
		end
	end

	local applied = VFXToolkit.ApplyFlipbook(emitter, flipbookKey, {
		Framerate = if opts then opts.Framerate else nil,
		Mode = if opts then opts.Mode else nil,
		LightEmission = if opts then opts.LightEmission else nil,
		Brightness = if opts then opts.Brightness else nil,
		Color = colorSeq,
		Orientation = if opts then opts.Orientation else nil,
	})
	if not applied then
		emitter:Destroy()
		return nil
	end

	if opts and opts.Size ~= nil then
		if typeof(opts.Size) == "number" then
			emitter.Size = NumberSequence.new(opts.Size :: number)
		else
			emitter.Size = opts.Size :: NumberSequence
		end
	else
		emitter.Size = NumberSequence.new(4)
	end

	if opts and opts.Lifetime ~= nil then
		if typeof(opts.Lifetime) == "number" then
			local lNum = opts.Lifetime :: number
			emitter.Lifetime = NumberRange.new(lNum, lNum)
		else
			emitter.Lifetime = opts.Lifetime :: NumberRange
		end
	else
		emitter.Lifetime = NumberRange.new(0.45, 0.55)
	end

	if opts and opts.Speed ~= nil then
		if typeof(opts.Speed) == "number" then
			local sNum = opts.Speed :: number
			emitter.Speed = NumberRange.new(sNum, sNum)
		else
			emitter.Speed = opts.Speed :: NumberRange
		end
	else
		emitter.Speed = NumberRange.new(0.1)
	end

	if opts and opts.Rotation then
		emitter.Rotation = opts.Rotation
	end
	if opts and opts.ZOffset ~= nil then
		emitter.ZOffset = opts.ZOffset
	end
	if opts and opts.Squash then
		emitter.Squash = opts.Squash
	end
	if opts and opts.LockedToPart ~= nil then
		emitter.LockedToPart = opts.LockedToPart
	end

	emitter.Parent = mountTarget

	local count = if opts and opts.Count ~= nil then math.max(1, math.floor(opts.Count)) else 1
	local emitDelay = if opts and opts.EmitDelay ~= nil then opts.EmitDelay else 0
	if emitDelay > 0 then
		task.delay(emitDelay, function()
			if emitter.Parent then
				emitter:Emit(count)
			end
		end)
	else
		emitter:Emit(count)
	end

	return emitter
end

function VFXToolkit.TrySpawnLight(
	parent: Instance,
	color: Color3,
	brightness: number,
	range: number,
	lifetime: number?,
	scope: VisualScope?
): PointLight?
	local budget = VFXToolkit.GetQualityBudgets()
	if activeLights >= budget.MaxLights then
		return nil
	end
	activeLights += 1
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Shadows = false
	light.Parent = parent

	local released = false
	local function releaseLight()
		if not released then
			released = true
			activeLights = math.max(0, activeLights - 1)
		end
	end
	light.Destroying:Connect(releaseLight)
	if scope then
		scope.AddInstance(light)
	end
	if lifetime and lifetime > 0 then
		scheduleCleanup(light, lifetime, scope)
	end
	return light
end

function VFXToolkit.SpawnManagedMesh(
	parent: Instance,
	meshName: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	tweenDur: number?,
	tweenGoal: { [string]: any }?,
	scope: VisualScope?
): BasePart?
	local budget = VFXToolkit.GetQualityBudgets()
	if activeMeshes >= budget.MaxMeshes then
		return nil
	end
	activeMeshes += 1
	local part = VFXToolkit.SpawnVFXMesh(parent, meshName, size, cf, color, material, transparency, tweenDur, tweenGoal)
	local released = false
	part.Destroying:Connect(function()
		if not released then
			released = true
			activeMeshes = math.max(0, activeMeshes - 1)
		end
	end)
	if scope then
		scope.AddInstance(part)
		if tweenDur and tweenDur > 0 then
			scheduleCleanup(part, tweenDur + 0.06, scope)
		end
	end
	return part
end

function VFXToolkit.SpawnProjectile(opts: ProjectileOptions): BasePart?
	local style = PROJECTILE_STYLES[opts.UnitId] or PROJECTILE_STYLES.Goku
	local scale = opts.RigScale or 1.0
	local delta = opts.Target - opts.Origin
	local dist = delta.Magnitude
	local dur = opts.Duration or math.clamp(dist / style.Speed, 0.12, 0.55)
	local mainColor = opts.Color or style.Color
	local accentColor = opts.AccentColor or style.Accent

	local proj = VFXToolkit.MakeSafePart(
		opts.Parent,
		"Proj_" .. opts.UnitId,
		if style.Length > style.Radius * 2.2 then Enum.PartType.Cylinder else Enum.PartType.Ball,
		if style.Length > style.Radius * 2.2
			then Vector3.new(style.Length * scale, style.Radius * 2 * scale, style.Radius * 2 * scale)
			else Vector3.new(style.Radius * 2 * scale, style.Radius * 2 * scale, style.Radius * 2 * scale),
		CFrame.new(opts.Origin),
		mainColor,
		Enum.Material.Neon,
		0.08
	)

	local att0 = Instance.new("Attachment")
	att0.Position = Vector3.new(0, style.Radius * 0.65 * scale, 0)
	att0.Parent = proj
	local att1 = Instance.new("Attachment")
	att1.Position = Vector3.new(0, -style.Radius * 0.65 * scale, 0)
	att1.Parent = proj

	local trail = Instance.new("Trail")
	trail.Attachment0 = att0
	trail.Attachment1 = att1
	trail.Lifetime = 0.16
	trail.MinLength = 0.05
	trail.Color = ColorSequence.new(accentColor, mainColor)
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.LightEmission = 0.9
	trail.Parent = proj

	if opts.Scope then
		opts.Scope.AddInstance(proj)
	end

	local startClock = os.clock()
	local conn: RBXScriptConnection? = nil
	local function finish(hitPos: Vector3)
		if conn then
			conn:Disconnect()
			conn = nil
		end
		if proj.Parent then
			local burst = VFXToolkit.SpawnManagedMesh(
				opts.Parent,
				"ShockwaveTorus",
				Vector3.new(1.0, 0.25, 1.0) * scale,
				CFrame.new(hitPos),
				accentColor,
				Enum.Material.Neon,
				0.2,
				0.18,
				{ Size = Vector3.new(3.4, 0.2, 3.4) * scale, Transparency = 1 },
				opts.Scope
			)
			if not burst then
				-- Budget reached: skip extra mesh silently
				local _ = 0
			end
			proj:Destroy()
		end
		if opts.OnImpact then
			opts.OnImpact(hitPos)
		end
	end

	conn = RunService.Heartbeat:Connect(function()
		if opts.Scope and opts.Scope.Cancelled then
			if conn then
				conn:Disconnect()
				conn = nil
			end
			if proj.Parent then
				proj:Destroy()
			end
			return
		end
		local alpha = math.clamp((os.clock() - startClock) / math.max(0.05, dur), 0, 1)
		local arcY = 4.0 * style.ArcHeight * scale * alpha * (1 - alpha)
		local pos = opts.Origin:Lerp(opts.Target, alpha) + Vector3.new(0, arcY, 0)
		local nextAlpha = math.min(1, alpha + 0.05)
		local nextArcY = 4.0 * style.ArcHeight * scale * nextAlpha * (1 - nextAlpha)
		local nextPos = opts.Origin:Lerp(opts.Target, nextAlpha) + Vector3.new(0, nextArcY, 0)
		if (nextPos - pos).Magnitude > 0.001 then
			proj.CFrame = CFrame.lookAt(pos, nextPos)
		else
			proj.CFrame = CFrame.new(pos)
		end
		if alpha >= 1 then
			finish(opts.Target)
		end
	end)
	if opts.Scope and conn then
		opts.Scope.AddConnection(conn)
	end
	scheduleCleanup(proj, dur + 0.35, opts.Scope)
	return proj
end

return VFXToolkit
