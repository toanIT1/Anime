--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)

local VFXToolkit = {}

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
}

export type EnergyBeamHandle = {
	Root: Folder,
	Update: (self: EnergyBeamHandle, muzzlePos: Vector3, endPos: Vector3, elapsed: number, dt: number?) -> (),
	Destroy: (self: EnergyBeamHandle, fadeSec: number?) -> (),
}

export type SakugaCardOptions = {
	Name: string?,
	Color: Color3?,
	DeepRimColor: Color3?,
	CrossPlanes: boolean?,
	Brightness: number?,
	StartScale: number?,
	EndScale: number?,
	SpinDegPerSec: number?,
	TravelOffset: Vector3?,
	LifeSec: number?,
	StartTransparency: number?,
}

export type CameraJuiceTier = "Charge" | "Release" | "Impact"

export type CameraJuiceOptions = {
	Epicenter: Vector3?,
	Tier: CameraJuiceTier?,
	Intensity: number?,
	Duration: number?,
	FovPunch: number?,
	HitstopSec: number?,
	IsLocal: boolean?,
}

local MAX_POINT_LIGHT_BRIGHTNESS = 3.2
local MAX_LIGHT_EMISSION = 0.95
local DEFAULT_ENERGY_BRIGHTNESS = 4.5
local MIN_HIGHLIGHT_FILL_TRANSPARENCY = 0.45

local function applyMeshShellTexture(part: BasePart, texId: string?)
	if not texId or not part:IsA("MeshPart") then
		return
	end
	if part.Material == Enum.Material.Neon then
		return
	end
	pcall(function()
		(part :: MeshPart).TextureID = texId
	end)
end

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
	rigScale: number?
): (R15SkillPose, number, number)
	local scale = rigScale or 1
	local neutral = VFXToolkit.NeutralPose()
	if #keyframes == 0 then
		return neutral, 0, 0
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
				local segAlpha = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, kfA.Time, kfB.Time))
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

	-- Smooth 0.22s entry and 0.32s exit blending so R15 limbs never pop or hitch
	local entryWindow = math.min(0.22, totalDur * 0.25)
	if entryWindow > 0.01 and t < entryWindow then
		local entryAlpha = VFXToolkit.SmootherStep(t / entryWindow)
		pose = VFXToolkit.LerpPose(neutral, pose, entryAlpha)
		hoverY *= entryAlpha
		lungeZ *= entryAlpha
	end

	local exitStart = math.max(entryWindow, totalDur - math.min(0.32, totalDur * 0.28))
	if t > exitStart and totalDur > exitStart then
		local exitAlpha = VFXToolkit.SmootherStep((t - exitStart) / (totalDur - exitStart))
		pose = VFXToolkit.LerpPose(pose, neutral, exitAlpha)
		hoverY *= (1 - exitAlpha)
		lungeZ *= (1 - exitAlpha)
	end

	return pose, hoverY * scale, lungeZ * scale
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

local function makeSafeLight(parent: Instance, color: Color3, range: number, brightness: number): PointLight
	local pl = Instance.new("PointLight")
	pl.Color = color
	pl.Range = math.clamp(range, 4, 45)
	pl.Brightness = math.min(brightness, MAX_POINT_LIGHT_BRIGHTNESS)
	pl.Shadows = false
	pl.Parent = parent
	return pl
end

type ProceduralChildSpec = {
	Part: BasePart,
	LocalOffset: Vector3,
	LocalRot: CFrame,
	SizeRatio: Vector3,
	BaseTrans: number,
}

local function makeSafeWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material or Enum.Material.Neon
	w.Transparency = transparency or 0
	w.Anchored = true
	w.CanCollide = false
	w.CanTouch = false
	w.CanQuery = false
	w.CastShadow = false
	w.Massless = true
	w.Parent = parent
	return w
end

local function buildProceduralMeshFallback(
	parent: Instance,
	meshName: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	trans: number,
	hybridMesh: MeshPart?
): BasePart
	local initTrans = clamp01(trans)
	local isRocky = (meshName == "Mesh_CraterBowl" or meshName == "Mesh_DebrisRock")
	local energyMat = if (not isRocky and mat == Enum.Material.ForceField) then Enum.Material.Neon else mat
	local root = VFXToolkit.MakeSafePart(
		parent,
		meshName .. "_Procedural3D",
		Enum.PartType.Block,
		size,
		cf,
		color,
		energyMat,
		initTrans
	)
	-- Zero-scale SpecialMesh hides the bounding container while keeping root.Transparency live for tweens
	local hideMesh = Instance.new("SpecialMesh")
	hideMesh.MeshType = Enum.MeshType.Brick
	hideMesh.Scale = Vector3.zero
	hideMesh.Parent = root

	local children: { ProceduralChildSpec } = {}
	local white = Color3.new(1, 1, 1)
	local brightTint = color:Lerp(white, 0.45)
	local darkCore = Color3.fromRGB(9, 5, 20)
	local coreTrans = math.min(0.80, math.max(0, initTrans - 0.16))
	local outerTrans = initTrans
	local softTrans = math.min(0.84, initTrans + 0.20)
	local auraShellTrans = math.clamp(initTrans + 0.24, 0.28, 0.78)

	local function addPart(
		name: string,
		shape: Enum.PartType,
		localOff: Vector3,
		localRot: CFrame,
		sizeRatio: Vector3,
		col: Color3,
		childMat: Enum.Material,
		baseTrans: number
	)
		local p = VFXToolkit.MakeSafePart(root, name, shape, Vector3.one, cf, col, childMat, baseTrans)
		table.insert(children, {
			Part = p,
			LocalOffset = localOff,
			LocalRot = localRot,
			SizeRatio = sizeRatio,
			BaseTrans = clamp01(baseTrans),
		})
	end

	local function addWedge(
		name: string,
		localOff: Vector3,
		localRot: CFrame,
		sizeRatio: Vector3,
		col: Color3,
		childMat: Enum.Material,
		baseTrans: number
	)
		local w = makeSafeWedge(root, name, Vector3.one, cf, col, childMat, baseTrans)
		table.insert(children, {
			Part = w,
			LocalOffset = localOff,
			LocalRot = localRot,
			SizeRatio = sizeRatio,
			BaseTrans = clamp01(baseTrans),
		})
	end

	local function addPolygonalRing(
		prefix: string,
		segCount: number,
		radius: number,
		ringY: number,
		thickness: number,
		height: number,
		tiltCF: CFrame,
		col: Color3,
		ringMat: Enum.Material,
		baseTrans: number,
		alongZ: boolean?
	)
		local chord = (2 * math.pi * radius / segCount) * 1.14
		for i = 1, segCount do
			local ang = ((i - 1) / segCount) * math.pi * 2
			local ca = math.cos(ang)
			local sa = math.sin(ang)
			if alongZ then
				local pLocal = tiltCF * Vector3.new(ca * radius, sa * radius, ringY)
				local segRot = tiltCF * CFrame.Angles(0, 0, ang)
				addPart(
					prefix .. "_" .. tostring(i),
					Enum.PartType.Block,
					pLocal,
					segRot,
					Vector3.new(thickness, chord, height),
					col,
					ringMat,
					baseTrans
				)
			else
				local pLocal = tiltCF * Vector3.new(ca * radius, ringY, sa * radius)
				local segRot = tiltCF * CFrame.Angles(0, -ang, 0)
				addPart(
					prefix .. "_" .. tostring(i),
					Enum.PartType.Block,
					pLocal,
					segRot,
					Vector3.new(thickness, height, chord),
					col,
					ringMat,
					baseTrans
				)
			end
		end
	end

	if meshName == "Mesh_ShockRing" then
		-- 12-segment 3D polygonal torus ring (Neon outer + #FFFFFF Neon inner core rim)
		addPolygonalRing("ShockOuter", 12, 0.46, 0, 0.11, 0.92, CFrame.identity, color, Enum.Material.Neon, outerTrans, false)
		addPolygonalRing("ShockCore", 12, 0.39, 0, 0.055, 0.60, CFrame.identity, white, Enum.Material.Neon, coreTrans, false)
	elseif meshName == "Mesh_SlashCrescent" or meshName == "Mesh_SlashWaveWide" then
		-- 10-segment tapered parabolic 3D crescent blade (respects ink-black SmoothPlastic wakes cleanly)
		local isInkWake = (mat == Enum.Material.SmoothPlastic and color.R < 0.14 and color.G < 0.14 and color.B < 0.14)
		local segs = 10
		for i = 1, segs do
			local u = -1 + ((i - 0.5) / segs) * 2
			local taper = math.max(0.22, 1 - u * u * 0.80)
			local x = u * 0.48
			local z = -0.36 * (1 - u * u) + 0.12
			local yaw = math.atan2(0.72 * u, 0.48)
			local segRot = CFrame.Angles(0, -yaw, math.rad(90))
			addWedge(
				"SlashOuter_" .. tostring(i),
				Vector3.new(x, 0, z),
				segRot,
				Vector3.new(math.max(0.42, 0.92 * taper), 0.14, 0.28 * taper),
				color,
				if isInkWake then Enum.Material.SmoothPlastic else Enum.Material.Neon,
				outerTrans
			)
			if not isInkWake then
				addWedge(
					"SlashCore_" .. tostring(i),
					Vector3.new(x, 0, z - 0.045 * taper),
					segRot,
					Vector3.new(math.max(0.28, 0.62 * taper), 0.075, 0.15 * taper),
					white,
					Enum.Material.Neon,
					coreTrans
				)
			end
		end
		if not isInkWake then
			for fIdx, fu in ipairs({ -0.68, -0.24, 0.24, 0.68 }) do
				local fz = -0.36 * (1 - fu * fu) + 0.26
				local fyaw = math.atan2(0.72 * fu, 0.48)
				addWedge(
					"SlashSparkFin_" .. tostring(fIdx),
					Vector3.new(fu * 0.44, 0, fz),
					CFrame.Angles(math.rad(-12), -fyaw, math.rad(90)),
					Vector3.new(0.45, 0.05, 0.24),
					brightTint,
					Enum.Material.Neon,
					softTrans
				)
			end
		end
	elseif meshName == "Mesh_RazorDisc" then
		-- Flattened Cylinder disc with #FFFFFF Neon core + 12 angled WedgePart saw-teeth around the rim
		addPart("DiscOuter", Enum.PartType.Cylinder, Vector3.zero, CFrame.Angles(0, 0, math.pi * 0.5), Vector3.new(0.72, 0.84, 0.84), color, Enum.Material.Neon, outerTrans)
		addPart("DiscCore", Enum.PartType.Cylinder, Vector3.zero, CFrame.Angles(0, 0, math.pi * 0.5), Vector3.new(0.98, 0.50, 0.50), white, Enum.Material.Neon, coreTrans)
		for i = 1, 12 do
			local ang = ((i - 1) / 12) * math.pi * 2
			local r = 0.46
			local toothRot = CFrame.Angles(0, -ang + math.rad(28), math.rad(90))
			addWedge(
				"SawTooth_" .. tostring(i),
				Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r),
				toothRot,
				Vector3.new(0.76, 0.13, 0.18),
				if i % 2 == 0 then brightTint else color,
				Enum.Material.Neon,
				outerTrans
			)
		end
	elseif meshName == "Mesh_WindCone" or meshName == "Mesh_VortexTornado" then
		-- 4 stacked counter-tilted 3D polygonal spiral rings expanding base->top + inner translucent vortex column
		local isAlongZ = (meshName == "Mesh_WindCone")
		for rIdx = 1, 4 do
			local frac = (rIdx - 1) / 3
			local axisPos = -0.38 + frac * 0.76
			local ringR = 0.18 + frac * 0.30
			local sign = if rIdx % 2 == 1 then 1 else -1
			local tilt = if isAlongZ
				then CFrame.Angles(math.rad(12 * sign), math.rad(10 * -sign), rIdx * 0.55)
				else CFrame.Angles(math.rad(13 * sign), rIdx * 0.55, math.rad(11 * -sign))
			local col = if rIdx % 2 == 1 then color else brightTint
			addPolygonalRing("VortexRing" .. tostring(rIdx), 6, ringR, axisPos, 0.08, 0.11, tilt, col, Enum.Material.Neon, outerTrans, isAlongZ)
		end
		if isAlongZ then
			addPart("VortexColumn", Enum.PartType.Cylinder, Vector3.zero, CFrame.Angles(0, math.pi * 0.5, 0), Vector3.new(0.94, 0.40, 0.40), color, Enum.Material.Neon, auraShellTrans)
			addPart("VortexCore", Enum.PartType.Cylinder, Vector3.zero, CFrame.Angles(0, math.pi * 0.5, 0), Vector3.new(0.88, 0.18, 0.18), white, Enum.Material.Neon, coreTrans)
		else
			addPart("VortexColumn", Enum.PartType.Cylinder, Vector3.zero, CFrame.Angles(0, 0, math.pi * 0.5), Vector3.new(0.96, 0.38, 0.38), color, Enum.Material.Neon, auraShellTrans)
			addPart("VortexCore", Enum.PartType.Cylinder, Vector3.zero, CFrame.Angles(0, 0, math.pi * 0.5), Vector3.new(0.90, 0.17, 0.17), white, Enum.Material.Neon, coreTrans)
		end
	elseif meshName == "Mesh_SwirlSphere" or meshName == "Mesh_HalfDome" then
		-- Dual-layer core (#FFFFFF Neon inner + saturated Neon outer aura shell) + 2 intersecting 3D orbital rings
		local yShift = if meshName == "Mesh_HalfDome" then -0.06 else 0
		addPart("SphereInnerCore", Enum.PartType.Ball, Vector3.new(0, yShift, 0), CFrame.identity, Vector3.new(0.54, 0.54, 0.54), white, Enum.Material.Neon, coreTrans)
		addPart("SphereOuterShell", Enum.PartType.Ball, Vector3.zero, CFrame.identity, Vector3.new(0.92, 0.92, 0.92), color, Enum.Material.Neon, auraShellTrans)
		local ringTiltA = if meshName == "Mesh_HalfDome" then CFrame.Angles(math.rad(14), 0, math.rad(10)) else CFrame.Angles(math.rad(36), 0, math.rad(22))
		local ringTiltB = if meshName == "Mesh_HalfDome" then CFrame.Angles(math.rad(-14), math.rad(55), math.rad(-10)) else CFrame.Angles(math.rad(-34), math.rad(60), math.rad(-26))
		local ringYOffset = if meshName == "Mesh_HalfDome" then -0.24 else 0
		addPolygonalRing("OrbRingA", 8, 0.48, ringYOffset, 0.065, 0.08, ringTiltA, color, Enum.Material.Neon, outerTrans, false)
		addPolygonalRing("OrbRingB", 8, 0.44, ringYOffset * 0.4, 0.05, 0.06, ringTiltB, brightTint, Enum.Material.Neon, coreTrans, false)
	elseif meshName == "Mesh_DragonHead" then
		-- Articulated 3D dragon head: upper snout, lower jaw, 4 WedgePart fangs, 2 #FFFFFF Neon eyes, 2 swept-back horns, whisker fins
		addPart("DragonCranium", Enum.PartType.Block, Vector3.new(0, 0.10, 0.12), CFrame.identity, Vector3.new(0.54, 0.42, 0.48), color, energyMat, outerTrans)
		addWedge("DragonUpperSnout", Vector3.new(0, 0.12, -0.26), CFrame.identity, Vector3.new(0.42, 0.28, 0.48), color, energyMat, outerTrans)
		addWedge("DragonLowerJaw", Vector3.new(0, -0.18, -0.18), CFrame.Angles(math.rad(18), 0, math.pi), Vector3.new(0.34, 0.18, 0.44), color:Lerp(darkCore, 0.25), energyMat, outerTrans)
		addPart("DragonMouthCore", Enum.PartType.Ball, Vector3.new(0, -0.02, -0.08), CFrame.identity, Vector3.new(0.24, 0.20, 0.30), white, Enum.Material.Neon, coreTrans)
		-- 4 sharp WedgePart fangs (2 upper, 2 lower)
		for _, side in ipairs({ -1, 1 }) do
			addWedge("UpperFang_" .. tostring(side), Vector3.new(0.14 * side, -0.02, -0.34), CFrame.Angles(math.rad(165), 0, 0), Vector3.new(0.06, 0.18, 0.08), white, Enum.Material.Neon, coreTrans)
			addWedge("LowerFang_" .. tostring(side), Vector3.new(0.11 * side, -0.10, -0.26), CFrame.Angles(math.rad(-15), 0, 0), Vector3.new(0.055, 0.15, 0.07), white, Enum.Material.Neon, coreTrans)
			-- 2 glowing #FFFFFF Neon eyes
			addWedge("DragonEye_" .. tostring(side), Vector3.new(0.22 * side, 0.19, -0.02), CFrame.Angles(0, math.rad(-18 * side), math.rad(15 * side)), Vector3.new(0.11, 0.09, 0.18), white, Enum.Material.Neon, coreTrans)
			-- 2 swept-back horns
			addWedge("DragonHorn_" .. tostring(side), Vector3.new(0.24 * side, 0.36, 0.34), CFrame.Angles(math.rad(-42), math.rad(16 * side), math.rad(-22 * side)), Vector3.new(0.10, 0.46, 0.14), brightTint, Enum.Material.Neon, outerTrans)
			-- 2 whisker fins
			addWedge("DragonWhisker_" .. tostring(side), Vector3.new(0.38 * side, 0.02, -0.10), CFrame.Angles(math.rad(12), math.rad(55 * side), math.rad(-70 * side)), Vector3.new(0.06, 0.40, 0.12), brightTint, Enum.Material.Neon, softTrans)
		end
	elseif meshName == "Mesh_GiantFist" or meshName == "Mesh_GiantPalm" then
		-- Sculpted 3D gauntlet/hand: palm, 4 segmented finger blocks, thumb, knuckle plates, wrist aura ring
		local isPalm = (meshName == "Mesh_GiantPalm")
		addPart("HandPalm", Enum.PartType.Block, Vector3.new(0, 0, 0.04), CFrame.identity, Vector3.new(0.64, 0.42, 0.56), color, energyMat, outerTrans)
		addPart("HandCore", Enum.PartType.Block, Vector3.new(0, 0, 0.04), CFrame.identity, Vector3.new(0.42, 0.24, 0.38), white, Enum.Material.Neon, coreTrans)
		for fIdx = 1, 4 do
			local fx = -0.24 + (fIdx - 1) * 0.16
			local fingerLen = if fIdx == 2 or fIdx == 3 then 0.36 else 0.30
			if isPalm then
				addPart("Finger_" .. tostring(fIdx), Enum.PartType.Block, Vector3.new(fx, 0.04, -0.34), CFrame.Angles(math.rad(6), math.rad((fIdx - 2.5) * -6), 0), Vector3.new(0.12, 0.16, fingerLen), color, energyMat, outerTrans)
				addWedge("Knuckle_" .. tostring(fIdx), Vector3.new(fx, 0.18, -0.18), CFrame.identity, Vector3.new(0.13, 0.12, 0.14), brightTint, Enum.Material.Neon, coreTrans)
			else
				addPart("Finger_" .. tostring(fIdx), Enum.PartType.Block, Vector3.new(fx, -0.06, -0.28), CFrame.Angles(math.rad(-75), 0, 0), Vector3.new(0.13, 0.30, 0.18), color, energyMat, outerTrans)
				addWedge("Knuckle_" .. tostring(fIdx), Vector3.new(fx, 0.14, -0.25), CFrame.Angles(math.rad(-25), 0, 0), Vector3.new(0.14, 0.14, 0.16), brightTint, Enum.Material.Neon, coreTrans)
			end
		end
		addPart("Thumb", Enum.PartType.Block, Vector3.new(-0.36, -0.06, -0.06), CFrame.Angles(0, math.rad(28), math.rad(-24)), Vector3.new(0.16, 0.18, 0.32), color, energyMat, outerTrans)
		addPolygonalRing("WristAura", 6, 0.38, 0.38, 0.07, 0.12, CFrame.identity, brightTint, Enum.Material.Neon, coreTrans, true)
	elseif meshName == "Mesh_EnergyBlade" or meshName == "Mesh_InvertedSpear" then
		-- 3D double-edged tapered WedgePart blade with #FFFFFF Neon core, fuller groove, crossguard, and hilt
		addWedge("BladeEdgeFront", Vector3.new(0, 0.16, -0.07), CFrame.identity, Vector3.new(0.16, 0.68, 0.14), color, Enum.Material.Neon, outerTrans)
		addWedge("BladeEdgeBack", Vector3.new(0, 0.16, 0.07), CFrame.Angles(0, math.pi, 0), Vector3.new(0.16, 0.68, 0.14), color, Enum.Material.Neon, outerTrans)
		addPart("BladeWhiteCore", Enum.PartType.Block, Vector3.new(0, 0.12, 0), CFrame.identity, Vector3.new(0.08, 0.62, 0.09), white, Enum.Material.Neon, coreTrans)
		addPart("BladeFuller", Enum.PartType.Block, Vector3.new(0, 0.06, 0), CFrame.identity, Vector3.new(0.19, 0.44, 0.035), darkCore, Enum.Material.SmoothPlastic, outerTrans)
		addPart("Crossguard", Enum.PartType.Block, Vector3.new(0, -0.20, 0), CFrame.identity, Vector3.new(0.24, 0.07, 0.42), brightTint, Enum.Material.Neon, outerTrans)
		addPart("Hilt", Enum.PartType.Cylinder, Vector3.new(0, -0.36, 0), CFrame.Angles(0, 0, math.pi * 0.5), Vector3.new(0.26, 0.11, 0.11), darkCore, Enum.Material.SmoothPlastic, outerTrans)
		if meshName == "Mesh_InvertedSpear" then
			-- Iconic reverse-barbed tine for Inverted Spear of Heaven
			addWedge("ReverseTine", Vector3.new(0, 0.02, -0.20), CFrame.Angles(math.rad(-140), 0, 0), Vector3.new(0.12, 0.34, 0.14), brightTint, Enum.Material.Neon, coreTrans)
		end
	elseif meshName == "Mesh_CursedSpike" then
		-- Cluster of 5 sharp asymmetric 3D WedgePart spikes (dark #090514 core + glowing colored Neon vein ribs)
		local spikeSpecs = {
			{ Off = Vector3.new(0, 0.04, 0), Rot = CFrame.identity, Sz = Vector3.new(0.28, 0.96, 0.28) },
			{ Off = Vector3.new(0.22, -0.10, 0.10), Rot = CFrame.Angles(math.rad(14), math.rad(35), math.rad(-20)), Sz = Vector3.new(0.20, 0.68, 0.20) },
			{ Off = Vector3.new(-0.22, -0.12, -0.08), Rot = CFrame.Angles(math.rad(-16), math.rad(-40), math.rad(22)), Sz = Vector3.new(0.19, 0.62, 0.19) },
			{ Off = Vector3.new(0.08, -0.16, -0.22), Rot = CFrame.Angles(math.rad(-24), math.rad(15), math.rad(-10)), Sz = Vector3.new(0.17, 0.56, 0.17) },
			{ Off = Vector3.new(-0.10, -0.18, 0.22), Rot = CFrame.Angles(math.rad(24), math.rad(-20), math.rad(12)), Sz = Vector3.new(0.16, 0.52, 0.16) },
		}
		for idx, sp in ipairs(spikeSpecs) do
			addWedge("CursedSpikeCore_" .. tostring(idx), sp.Off, sp.Rot, sp.Sz, darkCore, Enum.Material.SmoothPlastic, outerTrans)
			addWedge("CursedSpikeVein_" .. tostring(idx), sp.Off + Vector3.new(0, 0.02, 0), sp.Rot, Vector3.new(sp.Sz.X * 1.12, sp.Sz.Y * 0.92, sp.Sz.Z * 0.32), color, Enum.Material.Neon, coreTrans)
		end
	elseif meshName == "Mesh_ShrineTorii" then
		-- 3D Malevolent Shrine gate: 2 dark pillars, curved double WedgePart lintel roof, crimson Neon rib trim, horn accents
		local shrineDark = Color3.fromRGB(24, 14, 22)
		local crimsonNeon = if color.R > 0.3 then color else Color3.fromRGB(220, 38, 38)
		for _, side in ipairs({ -1, 1 }) do
			addPart("ToriiPillar_" .. tostring(side), Enum.PartType.Cylinder, Vector3.new(0.28 * side, -0.06, 0), CFrame.Angles(0, 0, math.pi * 0.5), Vector3.new(0.84, 0.14, 0.14), shrineDark, Enum.Material.Slate, outerTrans)
			addPart("ToriiPillarTrim_" .. tostring(side), Enum.PartType.Block, Vector3.new(0.28 * side, 0.16, 0), CFrame.identity, Vector3.new(0.17, 0.05, 0.17), crimsonNeon, Enum.Material.Neon, coreTrans)
			addWedge("ToriiRoofWing_" .. tostring(side), Vector3.new(0.32 * side, 0.36, 0), CFrame.Angles(0, if side > 0 then math.rad(90) else math.rad(-90), math.rad(14 * side)), Vector3.new(0.22, 0.16, 0.42), shrineDark, Enum.Material.Slate, outerTrans)
			addWedge("ToriiHorn_" .. tostring(side), Vector3.new(0.46 * side, 0.44, 0), CFrame.Angles(0, if side > 0 then math.rad(90) else math.rad(-90), math.rad(34 * side)), Vector3.new(0.10, 0.22, 0.18), crimsonNeon, Enum.Material.Neon, coreTrans)
		end
		addPart("ToriiNukiBeam", Enum.PartType.Block, Vector3.new(0, 0.18, 0), CFrame.identity, Vector3.new(0.82, 0.08, 0.12), shrineDark, Enum.Material.Slate, outerTrans)
		addPart("ToriiKasagiMain", Enum.PartType.Block, Vector3.new(0, 0.34, 0), CFrame.identity, Vector3.new(0.94, 0.12, 0.20), shrineDark, Enum.Material.Slate, outerTrans)
		addPart("ToriiCrimsonRib", Enum.PartType.Block, Vector3.new(0, 0.41, 0), CFrame.identity, Vector3.new(0.98, 0.045, 0.23), crimsonNeon, Enum.Material.Neon, coreTrans)
		addPart("ToriiCenterCrest", Enum.PartType.Block, Vector3.new(0, 0.26, 0), CFrame.identity, Vector3.new(0.12, 0.18, 0.14), crimsonNeon, Enum.Material.Neon, coreTrans)
	elseif meshName == "Mesh_DharmaWheel" then
		-- 8-spoke 3D golden Neon wheel with outer octagonal rim and glowing central hub
		local goldCol = if color == white then Color3.fromRGB(250, 204, 21) else color
		addPart("DharmaHub", Enum.PartType.Cylinder, Vector3.zero, CFrame.Angles(0, 0, math.pi * 0.5), Vector3.new(0.85, 0.22, 0.22), white, Enum.Material.Neon, coreTrans)
		addPolygonalRing("DharmaRim", 8, 0.44, 0, 0.075, 0.72, CFrame.identity, goldCol, Enum.Material.Neon, outerTrans, false)
		for i = 1, 8 do
			local ang = ((i - 1) / 8) * math.pi * 2
			addPart("DharmaSpoke_" .. tostring(i), Enum.PartType.Block, Vector3.new(math.cos(ang) * 0.22, 0, math.sin(ang) * 0.22), CFrame.Angles(0, -ang, 0), Vector3.new(0.42, 0.52, 0.055), goldCol, Enum.Material.Neon, outerTrans)
			addPart("DharmaKnob_" .. tostring(i), Enum.PartType.Ball, Vector3.new(math.cos(ang) * 0.49, 0, math.sin(ang) * 0.49), CFrame.identity, Vector3.new(0.11, 0.85, 0.11), brightTint, Enum.Material.Neon, coreTrans)
		end
	elseif meshName == "Mesh_FlameBow" then
		-- 3D curved 7-segment recurve flame bow with glowing string
		for i = 1, 7 do
			local u = -1 + ((i - 1) / 6) * 2
			local y = u * 0.46
			local z = -0.26 * (1 - u * u) + 0.10
			local pitch = math.atan2(0.52 * u, 0.46)
			local segW = math.max(0.06, 0.11 * (1 - math.abs(u) * 0.35))
			addPart("BowLimb_" .. tostring(i), Enum.PartType.Block, Vector3.new(0, y, z), CFrame.Angles(-pitch, 0, 0), Vector3.new(segW, 0.19, segW * 1.15), color, Enum.Material.Neon, outerTrans)
		end
		addPart("BowString", Enum.PartType.Block, Vector3.new(0, 0, 0.11), CFrame.identity, Vector3.new(0.03, 0.92, 0.03), white, Enum.Material.Neon, coreTrans)
		addPart("BowGripCore", Enum.PartType.Ball, Vector3.new(0, 0, -0.16), CFrame.identity, Vector3.new(0.16, 0.16, 0.16), white, Enum.Material.Neon, coreTrans)
	elseif meshName == "Mesh_FlameArrow" then
		-- 3D barbed arrowhead + shaft + 4 fletching fins
		addPart("ArrowShaft", Enum.PartType.Cylinder, Vector3.new(0, 0, 0.06), CFrame.Angles(0, math.pi * 0.5, 0), Vector3.new(0.84, 0.09, 0.09), white, Enum.Material.Neon, coreTrans)
		addWedge("ArrowHeadTop", Vector3.new(0, 0.06, -0.38), CFrame.Angles(0, 0, 0), Vector3.new(0.12, 0.14, 0.28), color, Enum.Material.Neon, outerTrans)
		addWedge("ArrowHeadBot", Vector3.new(0, -0.06, -0.38), CFrame.Angles(0, 0, math.pi), Vector3.new(0.12, 0.14, 0.28), color, Enum.Material.Neon, outerTrans)
		for fIdx = 1, 4 do
			local roll = (fIdx - 1) * (math.pi * 0.5) + math.pi * 0.25
			addWedge("ArrowFletch_" .. tostring(fIdx), Vector3.new(math.cos(roll) * 0.09, math.sin(roll) * 0.09, 0.36), CFrame.Angles(0, math.pi, roll), Vector3.new(0.04, 0.18, 0.24), brightTint, Enum.Material.Neon, outerTrans)
		end
	elseif meshName == "Mesh_EnergyWingPair" then
		-- Left & right swept 3D multi-feather WedgePart energy wings
		addPart("WingCenterCrest", Enum.PartType.Ball, Vector3.zero, CFrame.identity, Vector3.new(0.16, 0.20, 0.16), white, Enum.Material.Neon, coreTrans)
		for _, side in ipairs({ -1, 1 }) do
			for fIdx = 1, 5 do
				local frac = (fIdx - 1) / 4
				local fx = side * (0.14 + frac * 0.32)
				local fy = 0.22 - frac * 0.42
				local fz = 0.05 + frac * 0.12
				local fLen = 0.46 - frac * 0.14
				local isInner = (fIdx <= 2)
				addWedge(
					string.format("WingFeather_%d_%d", side, fIdx),
					Vector3.new(fx, fy, fz),
					CFrame.Angles(math.rad(-12 - frac * 10), math.rad(16 * side), math.rad(side * (-28 - frac * 22))),
					Vector3.new(0.07, fLen, 0.18),
					if isInner then brightTint else color,
					Enum.Material.Neon,
					if isInner then coreTrans else outerTrans
				)
			end
		end
	elseif meshName == "Mesh_CraterBowl" then
		-- 10-segment tilted WedgePart jagged rock crater ring
		local rockMat = if mat == Enum.Material.Neon then Enum.Material.Slate else mat
		for i = 1, 10 do
			local ang = ((i - 1) / 10) * math.pi * 2
			local r = 0.42
			addWedge(
				"CraterRimRock_" .. tostring(i),
				Vector3.new(math.cos(ang) * r, 0.05, math.sin(ang) * r),
				CFrame.Angles(0, -ang + math.pi * 0.5, 0) * CFrame.Angles(math.rad(-28), 0, 0),
				Vector3.new(0.28, 0.85, 0.24),
				color,
				rockMat,
				outerTrans
			)
		end
		addPart("CraterFloor", Enum.PartType.Cylinder, Vector3.new(0, -0.35, 0), CFrame.Angles(0, 0, math.pi * 0.5), Vector3.new(0.22, 0.78, 0.78), color:Lerp(darkCore, 0.35), rockMat, softTrans)
	elseif meshName == "Mesh_DebrisRock" then
		-- Multi-faceted 3D boulder
		local rockMat = if mat == Enum.Material.Neon then Enum.Material.Slate else mat
		addPart("RockBody", Enum.PartType.Block, Vector3.zero, CFrame.Angles(0.25, 0.4, 0.15), Vector3.new(0.72, 0.68, 0.70), color, rockMat, outerTrans)
		addWedge("RockFacetA", Vector3.new(0.18, 0.22, 0.10), CFrame.Angles(0.3, 0.8, -0.4), Vector3.new(0.56, 0.52, 0.54), color:Lerp(darkCore, 0.15), rockMat, outerTrans)
		addWedge("RockFacetB", Vector3.new(-0.18, -0.14, -0.12), CFrame.Angles(-0.5, -0.9, 0.35), Vector3.new(0.54, 0.48, 0.56), color:Lerp(white, 0.10), rockMat, outerTrans)
		addWedge("RockFacetC", Vector3.new(0.06, -0.18, 0.20), CFrame.Angles(0.7, 2.2, 0.2), Vector3.new(0.48, 0.46, 0.50), color, rockMat, outerTrans)
	elseif meshName == "Mesh_EnergyTube" then
		-- Dual-layer concentric energy cylinder along Z
		addPart("TubeOuter", Enum.PartType.Cylinder, Vector3.zero, CFrame.Angles(0, math.pi * 0.5, 0), Vector3.new(1.0, 0.96, 0.96), color, energyMat, auraShellTrans)
		addPart("TubeCore", Enum.PartType.Cylinder, Vector3.zero, CFrame.Angles(0, math.pi * 0.5, 0), Vector3.new(1.0, 0.54, 0.54), white, Enum.Material.Neon, coreTrans)
	elseif meshName == "Mesh_SpaceTear" then
		-- Jagged dark dimensional rift with glowing fracture ribs
		for i = 1, 5 do
			local u = -1 + ((i - 1) / 4) * 2
			local taper = math.max(0.25, 1 - math.abs(u) * 0.75)
			addWedge("TearCore_" .. tostring(i), Vector3.new(u * 0.38, 0, (i % 2 == 0 and 0.08 or -0.08)), CFrame.Angles(0, math.rad(14 * u), math.rad(90)), Vector3.new(0.26 * taper, 0.24, 0.85 * taper), darkCore, Enum.Material.SmoothPlastic, outerTrans)
			addWedge("TearRim_" .. tostring(i), Vector3.new(u * 0.38, 0, (i % 2 == 0 and 0.12 or -0.12)), CFrame.Angles(0, math.rad(-16 * u), math.rad(90)), Vector3.new(0.32 * taper, 0.10, 0.96 * taper), color, Enum.Material.Neon, coreTrans)
		end
	elseif meshName == "Mesh_ThunderCloud" then
		-- Clustered dark storm cloud puffs with internal glowing lightning core wedges
		local stormCol = color:Lerp(Color3.fromRGB(28, 32, 46), 0.65)
		local puffOffsets = {
			Vector3.new(0, 0.08, 0),
			Vector3.new(-0.28, -0.04, 0.08),
			Vector3.new(0.28, -0.02, -0.06),
			Vector3.new(0.08, -0.06, 0.24),
			Vector3.new(-0.10, -0.05, -0.24),
		}
		for idx, off in ipairs(puffOffsets) do
			addPart("CloudPuff_" .. tostring(idx), Enum.PartType.Ball, off, CFrame.identity, Vector3.new(0.48, 0.42, 0.48), stormCol, Enum.Material.SmoothPlastic, outerTrans)
		end
		for j = 1, 3 do
			local ang = (j - 1) * (math.pi * 2 / 3)
			addWedge("CloudBoltCore_" .. tostring(j), Vector3.new(math.cos(ang) * 0.16, -0.12, math.sin(ang) * 0.16), CFrame.Angles(math.rad(15), ang, math.rad(20)), Vector3.new(0.09, 0.38, 0.12), brightTint, Enum.Material.Neon, coreTrans)
		end
	elseif meshName == "Mesh_StrawDoll" then
		-- Stylized 3D straw effigy with glowing cursed nail pins
		local strawCol = Color3.fromRGB(194, 158, 92)
		addPart("DollTorso", Enum.PartType.Cylinder, Vector3.new(0, -0.02, 0), CFrame.Angles(0, 0, math.pi * 0.5), Vector3.new(0.46, 0.24, 0.24), strawCol, Enum.Material.Fabric, outerTrans)
		addPart("DollHead", Enum.PartType.Ball, Vector3.new(0, 0.32, 0), CFrame.identity, Vector3.new(0.28, 0.28, 0.28), strawCol, Enum.Material.Fabric, outerTrans)
		addPart("DollArms", Enum.PartType.Cylinder, Vector3.new(0, 0.10, 0), CFrame.identity, Vector3.new(0.76, 0.13, 0.13), strawCol, Enum.Material.Fabric, outerTrans)
		addPart("DollLegL", Enum.PartType.Cylinder, Vector3.new(-0.12, -0.34, 0), CFrame.Angles(0, 0, math.rad(82)), Vector3.new(0.32, 0.12, 0.12), strawCol, Enum.Material.Fabric, outerTrans)
		addPart("DollLegR", Enum.PartType.Cylinder, Vector3.new(0.12, -0.34, 0), CFrame.Angles(0, 0, math.rad(98)), Vector3.new(0.32, 0.12, 0.12), strawCol, Enum.Material.Fabric, outerTrans)
		addWedge("CursedNailA", Vector3.new(0, 0.06, -0.16), CFrame.Angles(math.rad(85), 0, 0), Vector3.new(0.06, 0.34, 0.06), color, Enum.Material.Neon, coreTrans)
		addWedge("CursedNailB", Vector3.new(0.08, -0.04, -0.14), CFrame.Angles(math.rad(75), math.rad(18), 0), Vector3.new(0.05, 0.28, 0.05), brightTint, Enum.Material.Neon, coreTrans)
	else
		-- Generic layered energy construct (never a plain single sphere)
		addPart("EnergyCore", Enum.PartType.Ball, Vector3.zero, CFrame.identity, Vector3.new(0.52, 0.52, 0.52), white, Enum.Material.Neon, coreTrans)
		addPart("EnergyShell", Enum.PartType.Ball, Vector3.zero, CFrame.identity, Vector3.new(0.90, 0.90, 0.90), color, Enum.Material.Neon, auraShellTrans)
		addPolygonalRing("EnergyRingA", 8, 0.48, 0, 0.06, 0.07, CFrame.Angles(math.rad(35), 0, math.rad(20)), color, Enum.Material.Neon, outerTrans, false)
		addPolygonalRing("EnergyRingB", 8, 0.45, 0, 0.05, 0.06, CFrame.Angles(math.rad(-35), math.rad(65), math.rad(-20)), brightTint, Enum.Material.Neon, coreTrans, false)
	end

	-- Attach hybrid MeshPart shell (stripped of dark baked textures, rendered in Neon) when available
	if hybridMesh then
		hybridMesh.Name = meshName .. "_HybridShell"
		hybridMesh.Parent = root
		table.insert(children, {
			Part = hybridMesh,
			LocalOffset = Vector3.zero,
			LocalRot = CFrame.identity,
			SizeRatio = Vector3.one,
			BaseTrans = clamp01(hybridMesh.Transparency),
		})
	end

	local function syncCFrame()
		local curCF = root.CFrame
		local curSize = root.Size
		for _, spec in ipairs(children) do
			local cp = spec.Part
			if cp.Parent then
				cp.CFrame = curCF
					* CFrame.new(
						spec.LocalOffset.X * curSize.X,
						spec.LocalOffset.Y * curSize.Y,
						spec.LocalOffset.Z * curSize.Z
					)
					* spec.LocalRot
			end
		end
	end

	local function syncSizeAndCFrame()
		local curCF = root.CFrame
		local curSize = root.Size
		for _, spec in ipairs(children) do
			local cp = spec.Part
			if cp.Parent then
				cp.Size = Vector3.new(
					math.max(0.05, spec.SizeRatio.X * curSize.X),
					math.max(0.05, spec.SizeRatio.Y * curSize.Y),
					math.max(0.05, spec.SizeRatio.Z * curSize.Z)
				)
				cp.CFrame = curCF
					* CFrame.new(
						spec.LocalOffset.X * curSize.X,
						spec.LocalOffset.Y * curSize.Y,
						spec.LocalOffset.Z * curSize.Z
					)
					* spec.LocalRot
			end
		end
	end

	local function syncTransparency()
		local rt = clamp01(root.Transparency)
		for _, spec in ipairs(children) do
			local cp = spec.Part
			if cp.Parent then
				if initTrans >= 0.99 then
					cp.Transparency = rt
				elseif rt >= initTrans then
					local fadeT = clamp01((rt - initTrans) / math.max(0.01, 1 - initTrans))
					cp.Transparency = spec.BaseTrans + (1 - spec.BaseTrans) * fadeT
				else
					local inT = clamp01(rt / math.max(0.01, initTrans))
					cp.Transparency = spec.BaseTrans * inT
				end
			end
		end
	end

	syncSizeAndCFrame()
	syncTransparency()

	root:GetPropertyChangedSignal("CFrame"):Connect(syncCFrame)
	root:GetPropertyChangedSignal("Size"):Connect(syncSizeAndCFrame)
	root:GetPropertyChangedSignal("Transparency"):Connect(syncTransparency)

	return root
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
	local isRocky = (meshName == "Mesh_CraterBowl" or meshName == "Mesh_DebrisRock")
	local mat = material or (if isRocky then Enum.Material.Slate else Enum.Material.Neon)
	local trans = transparency or 0.25
	local isInkDark = (mat == Enum.Material.SmoothPlastic and color.R < 0.14 and color.G < 0.14 and color.B < 0.14)

	-- Always build the multi-part 3D procedural sculpture; attach stripped Neon MeshPart as hybrid shell when available
	local hybridMesh: MeshPart? = nil
	if not isRocky and not isInkDark then
		local shellTrans = math.clamp(trans + 0.18, 0.15, 0.75)
		local mesh = VFXAssets.CreateMeshPart(meshName, nil, size, cf, color, Enum.Material.Neon, shellTrans, false)
		if mesh then
			pcall(function()
				mesh.TextureID = ""
			end)
			mesh.Material = Enum.Material.Neon
			mesh.Color = color
			mesh.Transparency = shellTrans
			hybridMesh = mesh
		end
	end

	local part: BasePart = buildProceduralMeshFallback(parent, meshName, size, cf, color, mat, trans, hybridMesh)

	if tweenDur and tweenDur > 0 and tweenGoal then
		TweenService:Create(part, TweenInfo.new(tweenDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), tweenGoal):Play()
		Debris:AddItem(part, tweenDur + 0.06)
	end

	return part
end

local function createSelfLitFaceImage(
	part: BasePart,
	face: Enum.NormalId,
	textureId: string,
	color: Color3,
	transparency: number,
	brightness: number
): ImageLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(512, 512)
	gui.LightInfluence = 0
	gui.Brightness = brightness
	gui.AlwaysOnTop = false
	gui.ClipsDescendants = false
	gui.Parent = part

	local img = Instance.new("ImageLabel")
	img.Size = UDim2.fromScale(1, 1)
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.Image = textureId
	img.ImageColor3 = color
	img.ImageTransparency = clamp01(transparency)
	img.Parent = gui
	return img
end

function VFXToolkit.SpawnDecalPlate(
	parent: Instance,
	name: string,
	textureId: string,
	centerPos: Vector3,
	diameter: number,
	color: Color3,
	transparency: number,
	lifeSec: number,
	rotDegY: number?
): Part
	local yaw = math.rad(rotDegY or 0)
	local plate = VFXToolkit.MakeSafePart(
		parent,
		name,
		Enum.PartType.Block,
		Vector3.new(diameter, 0.05, diameter),
		CFrame.new(centerPos) * CFrame.Angles(0, yaw, 0),
		color,
		Enum.Material.SmoothPlastic,
		1
	)

	local isEarthyMark = (
		textureId == VFXAssets.Textures.Ground_ScorchMark
		or textureId == VFXAssets.Textures.Ground_CraterCrack
	)
	local startTrans = clamp01(transparency)

	if isEarthyMark then
		local decal = Instance.new("Decal")
		decal.Face = Enum.NormalId.Top
		decal.Texture = textureId
		decal.Color3 = color
		decal.Transparency = startTrans
		decal.Parent = plate

		if lifeSec > 0 then
			local fadeDur = math.min(0.35, lifeSec * 0.4)
			task.delay(math.max(0.02, lifeSec - fadeDur), function()
				if decal.Parent then
					TweenService:Create(decal, TweenInfo.new(fadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
					}):Play()
				end
			end)
			Debris:AddItem(plate, lifeSec + 0.06)
		end
	else
		local img = createSelfLitFaceImage(plate, Enum.NormalId.Top, textureId, color, startTrans, 3.2)
		if lifeSec > 0 then
			local fadeDur = math.min(0.35, lifeSec * 0.4)
			task.delay(math.max(0.02, lifeSec - fadeDur), function()
				if img.Parent then
					TweenService:Create(img, TweenInfo.new(fadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						ImageTransparency = 1,
					}):Play()
				end
			end)
			Debris:AddItem(plate, lifeSec + 0.06)
		end
	end

	return plate
end

function VFXToolkit.SpawnSakugaCard3D(
	parent: Instance,
	cf: CFrame,
	textureId: string,
	sizeX: number,
	sizeY: number,
	options: SakugaCardOptions?
): Model
	local opts = options or {} :: SakugaCardOptions
	local cardGroup = Instance.new("Model")
	cardGroup.Name = opts.Name or "SakugaCard3D"
	if not parent.Parent then
		return cardGroup
	end

	local color = opts.Color or Color3.new(1, 1, 1)
	local deepRimColor = opts.DeepRimColor
	local crossPlanes = opts.CrossPlanes == true
	local brightness = opts.Brightness or 3.6
	local startScale = opts.StartScale or 1.0
	local endScale = opts.EndScale or startScale
	local spinRadPerSec = math.rad(opts.SpinDegPerSec or 0)
	local travelOffset = opts.TravelOffset or Vector3.zero
	local lifeSec = math.max(0.08, opts.LifeSec or 0.85)
	local startTrans = clamp01(opts.StartTransparency or 0.02)

	type CardEntry = {
		Part: Part,
		RotOffset: CFrame,
		WidthScale: number,
		FrontImg: ImageLabel,
		BackImg: ImageLabel,
		BaseTrans: number,
	}
	local cards: { CardEntry } = {}
	local planeRots = if crossPlanes then { CFrame.identity, CFrame.Angles(0, math.pi * 0.5, 0) } else { CFrame.identity }

	for idx, planeRot in ipairs(planeRots) do
		local mainPart = VFXToolkit.MakeSafePart(
			cardGroup,
			"SakugaCardMain_" .. tostring(idx),
			Enum.PartType.Block,
			Vector3.new(sizeX * startScale, sizeY * startScale, 0.06),
			cf * planeRot,
			color,
			Enum.Material.SmoothPlastic,
			1
		)
		local frontImg = createSelfLitFaceImage(mainPart, Enum.NormalId.Front, textureId, color, startTrans, brightness)
		local backImg = createSelfLitFaceImage(mainPart, Enum.NormalId.Back, textureId, color, startTrans, brightness)
		table.insert(cards, {
			Part = mainPart,
			RotOffset = planeRot,
			WidthScale = 1.0,
			FrontImg = frontImg,
			BackImg = backImg,
			BaseTrans = startTrans,
		})
		if idx == 1 then
			cardGroup.PrimaryPart = mainPart
		end

		if deepRimColor then
			local rimTrans = math.min(0.92, startTrans + 0.08)
			local rimPart = VFXToolkit.MakeSafePart(
				cardGroup,
				"SakugaCardRim_" .. tostring(idx),
				Enum.PartType.Block,
				Vector3.new(sizeX * 1.06 * startScale, sizeY * 1.06 * startScale, 0.02),
				cf * planeRot,
				deepRimColor,
				Enum.Material.SmoothPlastic,
				1
			)
			local rimFront = createSelfLitFaceImage(rimPart, Enum.NormalId.Front, textureId, deepRimColor, rimTrans, 1.6)
			local rimBack = createSelfLitFaceImage(rimPart, Enum.NormalId.Back, textureId, deepRimColor, rimTrans, 1.6)
			table.insert(cards, {
				Part = rimPart,
				RotOffset = planeRot,
				WidthScale = 1.06,
				FrontImg = rimFront,
				BackImg = rimBack,
				BaseTrans = rimTrans,
			})
		end
	end

	-- 3D multi-ray Neon impact star (6 intersecting dual-layer WedgePart spikes: #FFFFFF core + colored outer spikes)
	type StarSpikeEntry = {
		Part: WedgePart,
		LocalRot: CFrame,
		BaseLen: number,
		BaseWidth: number,
		BaseDepth: number,
		BaseTrans: number,
	}
	local starSpikes: { StarSpikeEntry } = {}
	local starRadius = math.clamp(math.min(sizeX, sizeY) * 0.36, 1.15, 9.5)
	local spikeOuterTrans = math.min(0.84, startTrans + 0.16)
	local spikeCoreTrans = math.min(0.76, startTrans + 0.04)
	for rIdx = 1, 6 do
		local ang = ((rIdx - 1) / 6) * math.pi * 2
		local isMajor = (rIdx % 2 == 1)
		local lenScale = if isMajor then 1.0 else 0.72
		local pitchTilt = math.rad(if isMajor then 14 else -16)
		local yawTilt = math.rad(if isMajor then 12 else -12)
		local rayRot = CFrame.Angles(0, 0, ang) * CFrame.Angles(pitchTilt, yawTilt, 0)

		local outerLen = starRadius * lenScale
		local outerW = math.max(0.14, starRadius * (if isMajor then 0.17 else 0.13))
		local outerD = math.max(0.12, starRadius * 0.14)
		local outerSpike = makeSafeWedge(
			cardGroup,
			"SakugaStarOuter_" .. tostring(rIdx),
			Vector3.new(outerW * startScale, outerLen * startScale, outerD * startScale),
			cf * rayRot * CFrame.new(0, outerLen * 0.5 * startScale, 0),
			color,
			Enum.Material.Neon,
			spikeOuterTrans
		)
		table.insert(starSpikes, {
			Part = outerSpike,
			LocalRot = rayRot,
			BaseLen = outerLen,
			BaseWidth = outerW,
			BaseDepth = outerD,
			BaseTrans = spikeOuterTrans,
		})

		local coreLen = outerLen * 0.76
		local coreW = math.max(0.08, outerW * 0.52)
		local coreD = math.max(0.08, outerD * 0.62)
		local coreSpike = makeSafeWedge(
			cardGroup,
			"SakugaStarCore_" .. tostring(rIdx),
			Vector3.new(coreW * startScale, coreLen * startScale, coreD * startScale),
			cf * rayRot * CFrame.new(0, coreLen * 0.5 * startScale, 0),
			Color3.new(1, 1, 1),
			Enum.Material.Neon,
			spikeCoreTrans
		)
		table.insert(starSpikes, {
			Part = coreSpike,
			LocalRot = rayRot,
			BaseLen = coreLen,
			BaseWidth = coreW,
			BaseDepth = coreD,
			BaseTrans = spikeCoreTrans,
		})
	end

	cardGroup.Parent = parent

	local elapsed = 0
	local fadeStart = lifeSec * 0.62
	local connSig = if RunService:IsClient() then RunService.RenderStepped else RunService.Heartbeat
	local conn: RBXScriptConnection
	conn = connSig:Connect(function(dt: number)
		if not cardGroup.Parent or not parent.Parent then
			conn:Disconnect()
			return
		end
		elapsed += dt
		local alpha = clamp01(elapsed / lifeSec)
		local moveAlpha = VFXToolkit.SmootherStep(alpha)
		local curScale = startScale + (endScale - startScale) * moveAlpha
		local curOffset = travelOffset * moveAlpha
		local spinRot = if spinRadPerSec ~= 0
			then (if crossPlanes then CFrame.Angles(0, spinRadPerSec * elapsed, 0) else CFrame.Angles(0, 0, spinRadPerSec * elapsed))
			else CFrame.identity
		local baseCF = CFrame.new(cf.Position + curOffset) * cf.Rotation * spinRot
		local fadeAlpha = VFXToolkit.SubProgress(elapsed, fadeStart, lifeSec)

		for _, entry in ipairs(cards) do
			if entry.Part.Parent then
				entry.Part.Size = Vector3.new(
					sizeX * entry.WidthScale * curScale,
					sizeY * entry.WidthScale * curScale,
					entry.Part.Size.Z
				)
				entry.Part.CFrame = baseCF * entry.RotOffset
				local tVal = entry.BaseTrans + (1 - entry.BaseTrans) * fadeAlpha
				entry.FrontImg.ImageTransparency = tVal
				entry.BackImg.ImageTransparency = tVal
			end
		end

		local starFade = VFXToolkit.SubProgress(elapsed, lifeSec * 0.48, lifeSec)
		for _, sp in ipairs(starSpikes) do
			if sp.Part.Parent then
				local sLen = math.max(0.08, sp.BaseLen * curScale)
				local sW = math.max(0.06, sp.BaseWidth * curScale * (1 - starFade * 0.35))
				local sD = math.max(0.06, sp.BaseDepth * curScale * (1 - starFade * 0.35))
				sp.Part.Size = Vector3.new(sW, sLen, sD)
				sp.Part.CFrame = baseCF * sp.LocalRot * CFrame.new(0, sLen * 0.5, 0)
				sp.Part.Transparency = sp.BaseTrans + (1 - sp.BaseTrans) * starFade
			end
		end

		if elapsed >= lifeSec then
			conn:Disconnect()
		end
	end)

	Debris:AddItem(cardGroup, lifeSec + 0.06)
	return cardGroup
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

	Debris:AddItem(anchor, em.Lifetime.Max + delaySec + 0.15)
	return anchor, em
end

function VFXToolkit.SpawnLightningArcs(
	parent: Instance,
	startPos: Vector3,
	endPos: Vector3,
	options: {
		ArcCount: number?,
		Color: Color3?,
		CoreColor: Color3?,
		Width: number?,
		Jitter: number?,
		LifeSec: number?,
		Segments: number?,
		IsBlackCore: boolean?,
	}?
)
	if not parent.Parent then
		return
	end
	local opts = options or {}
	local totalVec = endPos - startPos
	if totalVec.Magnitude < 0.08 then
		return
	end
	local arcCount = opts.ArcCount or 2
	local color = opts.Color or Color3.fromRGB(56, 189, 248)
	local coreColor = opts.CoreColor or color:Lerp(Color3.new(1, 1, 1), 0.45)
	local width = opts.Width or 0.95
	local jitter = opts.Jitter or 1.4
	local lifeSec = opts.LifeSec or 0.16
	local segs = opts.Segments or 10
	local isBlack = opts.IsBlackCore == true
	local hCol, sCol, vCol = color:ToHSV()
	local isHakiDark = isBlack
		or (vCol < 0.30)
		or (sCol > 0.45 and (hCol <= 0.055 or hCol >= 0.89))
		or (sCol > 0.40 and hCol >= 0.72 and hCol <= 0.89)

	local dirUnit = totalVec.Unit
	local upRef = if math.abs(dirUnit.Y) < 0.92 then Vector3.yAxis else Vector3.xAxis
	local rightBasis = dirUnit:Cross(upRef).Unit
	local upBasis = rightBasis:Cross(dirUnit).Unit

	for i = 1, arcCount do
		local anchor = VFXToolkit.MakeSafePart(
			parent,
			"LightningArc_" .. tostring(i),
			Enum.PartType.Ball,
			Vector3.new(0.15, 0.15, 0.15),
			CFrame.new(startPos),
			color,
			Enum.Material.SmoothPlastic,
			1
		)
		local offA = if i == 1
			then Vector3.zero
			else Vector3.new((math.random() - 0.5) * jitter * 0.5, (math.random() - 0.5) * jitter * 0.5, (math.random() - 0.5) * jitter * 0.5)
		local offB = if i == 1
			then Vector3.zero
			else Vector3.new((math.random() - 0.5) * jitter * 0.8, (math.random() - 0.5) * jitter * 0.8, (math.random() - 0.5) * jitter * 0.8)

		local pStart = startPos + offA
		local pEnd = endPos + offB

		local a0 = Instance.new("Attachment")
		a0.WorldPosition = pStart
		a0.Parent = anchor
		local a1 = Instance.new("Attachment")
		a1.WorldPosition = pEnd
		a1.Parent = anchor

		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Texture = if isBlack then VFXAssets.Textures.Beam_BlackLightningCore else VFXAssets.Textures.Beam_LightningJagged
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1
		beam.Segments = math.max(8, segs)
		beam.FaceCamera = true
		beam.CurveSize0 = (math.random() * 2 - 1) * jitter
		beam.CurveSize1 = (math.random() * 2 - 1) * jitter
		beam.LightEmission = if isBlack then 0 else math.min(0.82, MAX_LIGHT_EMISSION)
		beam.Brightness = if isBlack then 1 else DEFAULT_ENERGY_BRIGHTNESS + 0.5
		beam.LightInfluence = 0
		beam.Width0 = width
		beam.Width1 = width * 0.72
		beam.Color = ColorSequence.new(coreColor, color)
		beam.Transparency = NumberSequence.new(0.06)
		beam.Parent = anchor

		-- True 3D tapered zig-zag lightning bolt (1.25x thick base -> 0.25x razor WedgePart tip + #05020A Haki core)
		if i <= 6 then
			local boltSegs = math.clamp(if opts.Segments then opts.Segments else math.random(6, 9), 6, 9)
			local pts: { Vector3 } = table.create(boltSegs + 1)
			pts[1] = pStart
			pts[boltSegs + 1] = pEnd
			local ampScale = math.max(0.35, jitter * 0.70)
			for k = 2, boltSegs do
				local frac = (k - 1) / boltSegs
				local env = math.sin(frac * math.pi)
				local jRight = (math.random() * 2 - 1) * ampScale * env
				local jUp = (math.random() * 2 - 1) * ampScale * env
				pts[k] = pStart:Lerp(pEnd, frac) + rightBasis * jRight + upBasis * jUp
			end

			local hakiCrimson = Color3.fromRGB(255, 30, 60)
			local hakiJetBlack = Color3.fromRGB(5, 2, 10)
			local outerCol = if isHakiDark and (vCol < 0.25 or (sCol < 0.12 and vCol > 0.85)) then hakiCrimson else color
			local innerCol = if isHakiDark then hakiJetBlack else coreColor
			local innerMat = if isHakiDark then Enum.Material.SmoothPlastic else Enum.Material.Neon
			local baseThick = math.clamp(width * 0.28, 0.12, 0.56)
			local segTI = TweenInfo.new(lifeSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

			for sIdx = 1, boltSegs do
				local pA = pts[sIdx]
				local pB = pts[sIdx + 1]
				local segVec = pB - pA
				local segLen = segVec.Magnitude
				if segLen > 0.02 then
					local mid = (pA + pB) * 0.5
					local segCF = CFrame.lookAt(mid, pB)
					local progress = (sIdx - 1) / math.max(1, boltSegs - 1)
					local taperMult = 1.25 - 1.00 * progress -- 1.25x base -> 0.25x tip
					local outerThick = math.max(0.05, baseThick * taperMult)
					local innerThick = math.max(0.035, outerThick * 0.58)

					if sIdx == boltSegs then
						-- Final segment: razor-sharp WedgePart lightning tip (0.25x width)
						local tipCF = segCF * CFrame.Angles(math.rad(-90), 0, 0)
						local outerTip = makeSafeWedge(
							anchor,
							"Bolt3DTipOuter_" .. tostring(sIdx),
							Vector3.new(outerThick * 1.15, segLen, outerThick * 1.15),
							tipCF,
							outerCol,
							Enum.Material.Neon,
							0.08
						)
						TweenService:Create(outerTip, segTI, {
							Size = Vector3.new(0.02, segLen, 0.02),
							Transparency = 1,
						}):Play()

						local innerTip = makeSafeWedge(
							anchor,
							"Bolt3DTipCore_" .. tostring(sIdx),
							Vector3.new(innerThick * 1.05, segLen * 0.94, innerThick * 1.05),
							tipCF,
							innerCol,
							innerMat,
							0.0
						)
						TweenService:Create(innerTip, segTI, {
							Size = Vector3.new(0.015, segLen * 0.94, 0.015),
							Transparency = 1,
						}):Play()
					else
						local outerBar = VFXToolkit.MakeSafePart(
							anchor,
							"Bolt3DOuter_" .. tostring(sIdx),
							Enum.PartType.Block,
							Vector3.new(outerThick, outerThick, segLen + outerThick * 0.35),
							segCF,
							outerCol,
							Enum.Material.Neon,
							if isHakiDark then 0.08 else 0.14
						)
						TweenService:Create(outerBar, segTI, {
							Size = Vector3.new(0.02, 0.02, segLen),
							Transparency = 1,
						}):Play()

						local innerBar = VFXToolkit.MakeSafePart(
							anchor,
							"Bolt3DCore_" .. tostring(sIdx),
							Enum.PartType.Block,
							Vector3.new(innerThick, innerThick, segLen + outerThick * 0.22),
							segCF,
							innerCol,
							innerMat,
							0.0
						)
						TweenService:Create(innerBar, segTI, {
							Size = Vector3.new(0.015, 0.015, segLen),
							Transparency = 1,
						}):Play()
					end
				end
			end
		end

		local nv = Instance.new("NumberValue")
		nv.Value = 0.06
		nv.Parent = anchor
		nv:GetPropertyChangedSignal("Value"):Connect(function()
			if beam.Parent then
				beam.Transparency = NumberSequence.new(nv.Value)
			end
		end)
		TweenService:Create(nv, TweenInfo.new(lifeSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Value = 1,
		}):Play()
		Debris:AddItem(anchor, lifeSec + 0.05)
	end
end

function VFXToolkit.SpawnSlashWave3D(
	parent: Instance,
	originPos: Vector3,
	dir: Vector3,
	options: {
		WideWave: boolean?,
		Color: Color3?,
		RimColor: Color3?,
		Width: number?,
		Range: number?,
		RollDeg: number?,
		TravelSec: number?,
		TextureId: string?,
		WithSpaceTear: boolean?,
	}?
)
	if not parent.Parent then
		return
	end
	local opts = options or {}
	local cleanDir = if dir.Magnitude > 0.05 then dir.Unit else Vector3.new(0, 0, -1)
	local color = opts.Color or Color3.fromRGB(220, 38, 38)
	local rimColor = opts.RimColor or color:Lerp(Color3.new(1, 1, 1), 0.45)
	local width = opts.Width or 9.0
	local range = opts.Range or 24.0
	local travelSec = math.max(opts.TravelSec or 0.42, 0.45)
	local rollRad = math.rad(opts.RollDeg or 0)

	local folder = Instance.new("Folder")
	folder.Name = "SlashWave3D"
	folder.Parent = parent

	local baseCF = CFrame.lookAt(originPos, originPos + cleanDir) * CFrame.Angles(0, 0, rollRad)
	local targetCF = baseCF * CFrame.new(0, 0, -range)
	local slashTex = opts.TextureId or VFXAssets.Textures.Ptc_CrescentSlash2D

	-- 3-layer Sakuga contrast crescent: #FFFFFF Neon Razor Core -> Color Neon Rim -> Ink-Black #08040C SmoothPlastic Wake
	local outerThick = math.max(0.35, width * 0.08)
	local outerMesh = VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_SlashCrescent",
		Vector3.new(width, outerThick, width * 0.58),
		baseCF,
		color,
		Enum.Material.Neon,
		0.08
	)

	local innerThick = math.max(0.22, width * 0.05)
	local innerMesh = VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_SlashCrescent",
		Vector3.new(width * 0.82, innerThick, width * 0.46),
		baseCF * CFrame.new(0, 0, -0.18),
		Color3.new(1, 1, 1),
		Enum.Material.Neon,
		0.02
	)

	local inkWakeThick = math.max(0.28, width * 0.07)
	local inkWakeMesh = VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_SlashCrescent",
		Vector3.new(width * 0.95, inkWakeThick, width * 0.56),
		baseCF * CFrame.new(0, 0, 0.42),
		Color3.fromRGB(8, 4, 12),
		Enum.Material.SmoothPlastic,
		0.04
	)

	-- Crisp dual-tone highlight rim
	local hl = Instance.new("Highlight")
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.FillColor = color
	hl.FillTransparency = math.max(0.55, MIN_HIGHLIGHT_FILL_TRANSPARENCY)
	hl.OutlineColor = rimColor
	hl.OutlineTransparency = 0.08
	hl.Parent = outerMesh

	-- Two crisp self-lit 3D Sakuga slash texture cards lying flat along the slash plane
	local cardCF = baseCF * CFrame.Angles(math.rad(-90), 0, 0)
	VFXToolkit.SpawnSakugaCard3D(folder, cardCF, slashTex, width, width * 0.62, {
		Name = "SlashCardOuter",
		Color = color,
		DeepRimColor = rimColor,
		Brightness = DEFAULT_ENERGY_BRIGHTNESS,
		StartScale = 1.0,
		EndScale = 1.38,
		TravelOffset = cleanDir * range,
		LifeSec = travelSec,
		StartTransparency = 0.04,
	})
	VFXToolkit.SpawnSakugaCard3D(
		folder,
		(baseCF * CFrame.new(0, 0.05, -0.18)) * CFrame.Angles(math.rad(-90), 0, 0),
		VFXAssets.Textures.Ptc_CrescentSlash2D,
		width * 0.90,
		width * 0.52,
		{
			Name = "SlashCardCore",
			Color = rimColor,
			Brightness = DEFAULT_ENERGY_BRIGHTNESS,
			StartScale = 1.0,
			EndScale = 1.32,
			TravelOffset = cleanDir * range,
			LifeSec = travelSec * 0.92,
			StartTransparency = 0.10,
		}
	)

	-- Scrolling slash ribbon Beam trailing cleanly behind the razor crest
	local aL = Instance.new("Attachment")
	aL.Position = Vector3.new(-width * 0.48, 0, 0.25)
	aL.Parent = outerMesh
	local aR = Instance.new("Attachment")
	aR.Position = Vector3.new(width * 0.48, 0, 0.25)
	aR.Parent = outerMesh
	local ribbon = Instance.new("Beam")
	ribbon.Attachment0 = aL
	ribbon.Attachment1 = aR
	ribbon.Texture = opts.TextureId or VFXAssets.Textures.Beam_SlashRibbon
	ribbon.TextureMode = Enum.TextureMode.Stretch
	ribbon.LightEmission = math.min(0.92, MAX_LIGHT_EMISSION)
	ribbon.Brightness = DEFAULT_ENERGY_BRIGHTNESS
	ribbon.LightInfluence = 0
	ribbon.Width0 = width * 0.34
	ribbon.Width1 = width * 0.34
	ribbon.Color = ColorSequence.new(rimColor, color)
	ribbon.Transparency = NumberSequence.new(0.10)
	ribbon.Parent = outerMesh

	makeSafeLight(outerMesh, color, 20, 2.4)

	local waveTI = TweenInfo.new(travelSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(outerMesh, waveTI, {
		CFrame = targetCF,
		Size = Vector3.new(width * 1.38, math.max(0.24, width * 0.06), width * 0.72),
		Transparency = 1,
	}):Play()
	TweenService:Create(innerMesh, waveTI, {
		CFrame = targetCF * CFrame.new(0, 0, -0.22),
		Size = Vector3.new(width * 1.15, math.max(0.16, width * 0.04), width * 0.60),
		Transparency = 1,
	}):Play()
	TweenService:Create(inkWakeMesh, waveTI, {
		CFrame = targetCF * CFrame.new(0, 0, 0.56),
		Size = Vector3.new(width * 1.30, math.max(0.18, width * 0.05), width * 0.68),
		Transparency = 1,
	}):Play()
	TweenService:Create(hl, waveTI, {
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()

	-- 2 trailing 3D zig-zag lightning arcs streaking along left and right slash wings
	local wingSpan = width * 0.42
	for _, sideSign in ipairs({ -1, 1 }) do
		local wingStart = (baseCF * CFrame.new(wingSpan * sideSign, 0, 0.2)).Position
		local wingEnd = (targetCF * CFrame.new(wingSpan * 1.25 * sideSign, 0, 0.2)).Position
		VFXToolkit.SpawnLightningArcs(folder, wingStart, wingEnd, {
			ArcCount = 1,
			Color = color,
			CoreColor = Color3.new(1, 1, 1),
			Width = math.clamp(width * 0.09, 0.45, 1.35),
			Jitter = math.clamp(width * 0.16, 0.75, 2.4),
			LifeSec = math.min(0.32, travelSec * 0.75),
			Segments = 8,
		})
	end

	-- Continuous ground trench of 3D upturned WedgePart slate rocks + glowing ground fissure line when within 8 studs of floor
	local flatDir = Vector3.new(cleanDir.X, 0, cleanDir.Z)
	flatDir = if flatDir.Magnitude > 0.05 then flatDir.Unit else Vector3.new(0, 0, -1)
	local perpDir = Vector3.new(-flatDir.Z, 0, flatDir.X)
	local initFloorY = VFXToolkit.ResolveFloorY(originPos)
	if originPos.Y - initFloorY <= 8.0 and originPos.Y - initFloorY >= -2.0 then
		local fissureStart = Vector3.new(originPos.X, initFloorY + 0.08, originPos.Z)
		local fissureEnd = Vector3.new(targetCF.Position.X, VFXToolkit.ResolveFloorY(targetCF.Position) + 0.08, targetCF.Position.Z)
		local fissureVec = fissureEnd - fissureStart
		local fissureLen = math.max(1.5, fissureVec.Magnitude)
		local fissureCF = CFrame.lookAt(fissureStart, fissureEnd)

		local fissureOuter = VFXToolkit.MakeSafePart(
			folder,
			"SlashGroundFissureOuter",
			Enum.PartType.Block,
			Vector3.new(math.clamp(width * 0.12, 0.45, 1.45), 0.12, 0.5),
			fissureCF * CFrame.new(0, 0, -0.25),
			color,
			Enum.Material.Neon,
			0.06
		)
		local fissureCore = VFXToolkit.MakeSafePart(
			folder,
			"SlashGroundFissureCore",
			Enum.PartType.Block,
			Vector3.new(math.clamp(width * 0.055, 0.22, 0.70), 0.16, 0.5),
			fissureCF * CFrame.new(0, 0.02, -0.25),
			Color3.new(1, 1, 1),
			Enum.Material.Neon,
			0.02
		)
		TweenService:Create(fissureOuter, TweenInfo.new(travelSec * 0.82, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(math.clamp(width * 0.14, 0.50, 1.55), 0.12, fissureLen),
			CFrame = fissureCF * CFrame.new(0, 0, -fissureLen * 0.5),
		}):Play()
		TweenService:Create(fissureCore, TweenInfo.new(travelSec * 0.82, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(math.clamp(width * 0.06, 0.24, 0.75), 0.16, fissureLen),
			CFrame = fissureCF * CFrame.new(0, 0.02, -fissureLen * 0.5),
		}):Play()
		task.delay(travelSec * 0.85, function()
			if fissureOuter.Parent then
				TweenService:Create(fissureOuter, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
			end
			if fissureCore.Parent then
				TweenService:Create(fissureCore, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
			end
		end)

		local trenchSteps = math.clamp(math.floor(range / 5.5), 4, 6)
		for stepIdx = 1, trenchSteps do
			local frac = (stepIdx - 0.5) / trenchSteps
			task.delay(frac * travelSec * 0.72, function()
				if not folder.Parent then
					return
				end
				local samplePos = originPos:Lerp(targetCF.Position, frac)
				local fY = VFXToolkit.ResolveFloorY(samplePos)
				if samplePos.Y - fY > 8.0 or samplePos.Y - fY < -2.0 then
					return
				end
				for _, sideSign in ipairs({ -1, 1 }) do
					local lateral = perpDir * (sideSign * (math.clamp(width * 0.16, 0.85, 2.6) + math.random() * 0.45))
					local slabW = math.clamp(width * 0.11, 0.55, 1.6)
					local slabH = math.clamp(width * 0.15, 0.75, 2.2)
					local slabD = math.clamp(width * 0.16, 0.80, 2.3)
					local sPos = Vector3.new(samplePos.X, fY, samplePos.Z) + lateral
					local outLook = CFrame.lookAt(sPos, sPos + perpDir * sideSign)
					local startCF = outLook * CFrame.new(0, -slabH * 0.35, 0) * CFrame.Angles(math.rad(-26), math.rad((math.random() - 0.5) * 22), 0)
					local endCF = outLook * CFrame.new(0, slabH * 0.28, 0) * CFrame.Angles(math.rad(-34), math.rad((math.random() - 0.5) * 22), 0)
					local shade = math.random(58, 90)
					local slab = makeSafeWedge(
						folder,
						string.format("SlashTrenchRock_%d_%d", stepIdx, sideSign),
						Vector3.new(slabW, slabH, slabD),
						startCF,
						Color3.fromRGB(shade, shade - 4, shade - 8),
						Enum.Material.Slate,
						0.04
					)
					TweenService:Create(slab, TweenInfo.new(0.11, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
						CFrame = endCF,
					}):Play()
					task.delay(0.45, function()
						if slab.Parent then
							TweenService:Create(slab, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
								CFrame = startCF,
								Transparency = 1,
							}):Play()
						end
					end)
				end
			end)
		end
	end

	VFXToolkit.EmitSpriteBurst(folder, originPos + cleanDir * 2.5, VFXAssets.Textures.Ptc_CrescentSlash2D, 6, {
		Color = ColorSequence.new(rimColor, color),
		Size = NumberSequence.new(width * 0.35, width * 0.55),
		Speed = NumberRange.new(range * 0.55, range * 0.95),
		Lifetime = NumberRange.new(0.20, 0.34),
		SpreadAngle = Vector2.new(25, 25),
		LightEmission = 0.90,
		Brightness = DEFAULT_ENERGY_BRIGHTNESS,
	})
	VFXToolkit.EmitSpriteBurst(folder, originPos + cleanDir * 1.5, VFXAssets.Textures.Ptc_SparkStreak, 6, {
		Color = ColorSequence.new(rimColor, color),
		Size = NumberSequence.new(width * 0.14, 0),
		Speed = NumberRange.new(range * 0.75, range * 1.25),
		Lifetime = NumberRange.new(0.16, 0.28),
		SpreadAngle = Vector2.new(22, 22),
		LightEmission = 0.92,
		Brightness = DEFAULT_ENERGY_BRIGHTNESS,
	})

	if opts.WithSpaceTear then
		VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_SpaceTear",
			Vector3.new(width * 0.85, 0.45, width * 0.25),
			baseCF * CFrame.new(0, 0, -range * 0.45),
			color,
			Enum.Material.Neon,
			0.25,
			travelSec * 1.1,
			{
				Size = Vector3.new(width * 1.25, 0.15, width * 0.12),
				Transparency = 1,
			}
		)
	end

	Debris:AddItem(folder, travelSec + 0.95)
end

local function spawnParabolicRockArc(
	parent: Instance,
	groundPos: Vector3,
	angle: number,
	dist: number,
	rockSize: Vector3,
	rockColor: Color3?
)
	if not parent.Parent then
		return
	end
	local gravity = 52
	local vy = 16 + math.random() * 14
	local minRestY = groundPos.Y + rockSize.Y * 0.35
	local startY = minRestY + 0.25
	-- Analytic flight time until y(t) returns to minRestY
	local totalT = (vy + math.sqrt(vy * vy + 2 * gravity * (startY - minRestY))) / gravity
	local horizSpeed = math.max(2, dist) / math.max(0.25, totalT)
	local dirX = math.cos(angle)
	local dirZ = math.sin(angle)
	local startX = groundPos.X + dirX * 1.15
	local startZ = groundPos.Z + dirZ * 1.15

	local baseRot = CFrame.Angles(math.random() * 3, math.random() * 3, math.random() * 3)
	local spinRate = Vector3.new(
		(math.random() - 0.5) * 14,
		(math.random() - 0.5) * 14,
		(math.random() - 0.5) * 14
	)

	local rock = VFXToolkit.SpawnVFXMesh(
		parent,
		"Mesh_DebrisRock",
		rockSize,
		CFrame.new(startX, startY, startZ) * baseRot,
		rockColor or Color3.fromRGB(78, 72, 68),
		Enum.Material.Slate,
		0.05
	)

	local elapsed = 0
	local landed = false
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt: number)
		if not rock.Parent or not parent.Parent then
			conn:Disconnect()
			return
		end
		elapsed += dt
		local t = math.min(elapsed, totalT)
		local y = startY + vy * t - 0.5 * gravity * t * t
		local clampedY = math.max(minRestY, y)
		local x = startX + dirX * horizSpeed * t
		local z = startZ + dirZ * horizSpeed * t
		local spinCF = CFrame.Angles(spinRate.X * t, spinRate.Y * t, spinRate.Z * t)
		rock.CFrame = CFrame.new(x, clampedY, z) * baseRot * spinCF

		if elapsed >= totalT and not landed then
			landed = true
			conn:Disconnect()
			task.delay(0.22, function()
				if rock.Parent then
					TweenService:Create(rock, TweenInfo.new(0.40, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Transparency = 1,
					}):Play()
				end
			end)
		end
	end)
	Debris:AddItem(rock, totalT + 0.72)
end

function VFXToolkit.SpawnSakugaHitFlash(parent: Instance, pos: Vector3, color: Color3?, scale: number?)
	if not parent.Parent then
		return
	end
	local s = math.max(0.4, scale or 1.0)
	local col = color or Color3.fromRGB(165, 243, 252)
	local hot = col:Lerp(Color3.new(1, 1, 1), 0.55)
	local impactFlashTex = VFXAssets.Textures.Ptc_AnimeImpactFlash or VFXAssets.Textures.Ptc_ImpactStarBurst
	local muzzleFlareTex = VFXAssets.Textures.Ptc_MuzzleFlareSpikes or VFXAssets.Textures.Ptc_ImpactStarBurst
	local windRingTex = VFXAssets.Textures.Ptc_WindPressureRing or VFXAssets.Textures.Ptc_ShockRingSharp

	VFXToolkit.EmitSpriteBurst(parent, pos, impactFlashTex, 1, {
		Name = "SakugaHitFlashCore",
		Color = ColorSequence.new(hot, col),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, s * 1.4),
			NumberSequenceKeypoint.new(0.45, s * 4.2),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Speed = NumberRange.new(0, 1),
		Lifetime = NumberRange.new(0.14, 0.16),
		SpreadAngle = Vector2.zero,
		LightEmission = 0.78,
		Brightness = 3.8,
		RotSpeed = NumberRange.new(-180, 180),
	})

	VFXToolkit.EmitSpriteBurst(parent, pos, muzzleFlareTex, 2, {
		Name = "SakugaHitFlareSpikes",
		Color = ColorSequence.new(col, hot),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, s * 1.2),
			NumberSequenceKeypoint.new(0.5, s * 3.6),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Speed = NumberRange.new(2, 6),
		Lifetime = NumberRange.new(0.13, 0.16),
		SpreadAngle = Vector2.new(180, 180),
		LightEmission = 0.78,
		Brightness = 3.8,
		RotSpeed = NumberRange.new(-320, 320),
	})

	VFXToolkit.EmitSpriteBurst(parent, pos, windRingTex, 1, {
		Name = "SakugaHitPressureRing",
		Color = ColorSequence.new(hot, col),
		Size = NumberSequence.new(s * 0.9, s * 4.5),
		Speed = NumberRange.new(0, 1),
		Lifetime = NumberRange.new(0.15, 0.17),
		SpreadAngle = Vector2.zero,
		LightEmission = 0.90,
		Brightness = DEFAULT_ENERGY_BRIGHTNESS,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})

	-- Physical 3D 6-ray dual-layer WedgePart impact star (#FFFFFF Neon core + col Neon outer) + fast 3D polygonal Mesh_ShockRing over 0.22s
	local flashDur = 0.22
	local flashTI = TweenInfo.new(flashDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local baseRot = CFrame.new(pos) * CFrame.Angles(math.random() * 0.6, math.random() * math.pi, math.random() * 0.6)
	local starFolder = Instance.new("Folder")
	starFolder.Name = "SakugaHitFlash3DStar"
	starFolder.Parent = parent

	for rIdx = 1, 6 do
		local ang = ((rIdx - 1) / 6) * math.pi * 2
		local isMajor = (rIdx % 2 == 1)
		local rayRot = baseRot
			* CFrame.Angles(0, 0, ang)
			* CFrame.Angles(math.rad(if isMajor then 20 else -22), math.rad(if isMajor then 15 else -15), 0)
		local startLen = s * (if isMajor then 1.05 else 0.78)
		local endLen = s * (if isMajor then 3.85 else 2.75)
		local outerW = math.max(0.14, s * (if isMajor then 0.34 else 0.24))

		local outerSpike = makeSafeWedge(
			starFolder,
			"HitStarOuter_" .. tostring(rIdx),
			Vector3.new(outerW, startLen, outerW * 0.85),
			rayRot * CFrame.new(0, startLen * 0.5, 0),
			col,
			Enum.Material.Neon,
			0.06
		)
		TweenService:Create(outerSpike, flashTI, {
			Size = Vector3.new(outerW * 0.25, endLen, outerW * 0.25),
			CFrame = rayRot * CFrame.new(0, endLen * 0.5, 0),
			Transparency = 1,
		}):Play()

		local coreStartLen = startLen * 0.78
		local coreEndLen = endLen * 0.80
		local coreW = math.max(0.08, outerW * 0.50)
		local coreSpike = makeSafeWedge(
			starFolder,
			"HitStarCore_" .. tostring(rIdx),
			Vector3.new(coreW, coreStartLen, coreW * 0.85),
			rayRot * CFrame.new(0, coreStartLen * 0.5, 0),
			Color3.new(1, 1, 1),
			Enum.Material.Neon,
			0.0
		)
		TweenService:Create(coreSpike, flashTI, {
			Size = Vector3.new(coreW * 0.20, coreEndLen, coreW * 0.20),
			CFrame = rayRot * CFrame.new(0, coreEndLen * 0.5, 0),
			Transparency = 1,
		}):Play()
	end

	local ringRot = CFrame.new(pos) * CFrame.Angles(math.rad(math.random(-25, 25)), math.random() * math.pi, math.rad(math.random(-25, 25)))
	VFXToolkit.SpawnVFXMesh(
		starFolder,
		"Mesh_ShockRing",
		Vector3.new(s * 1.15, math.max(0.18, s * 0.16), s * 1.15),
		ringRot,
		col,
		Enum.Material.Neon,
		0.06,
		flashDur,
		{
			Size = Vector3.new(s * 5.2, math.max(0.08, s * 0.08), s * 5.2),
			CFrame = ringRot * CFrame.Angles(0, math.rad(45), 0),
			Transparency = 1,
		}
	)
	Debris:AddItem(starFolder, flashDur + 0.08)
end

function VFXToolkit.SpawnSakugaImpactBurst(
	parent: Instance,
	pos: Vector3,
	radius: number,
	primaryColor: Color3,
	darkColor: Color3?
)
	if not parent.Parent then
		return
	end
	local r = math.max(4, radius)
	local primary = primaryColor or Color3.fromRGB(255, 30, 60)
	local dark = darkColor or Color3.fromRGB(8, 4, 12)
	local white = Color3.new(1, 1, 1)

	local folder = Instance.new("Folder")
	folder.Name = "SakugaImpactBurst"
	folder.Parent = parent

	-- Phase 1 (0.00s - 0.10s): Blazing White Impact Flash Dome + 14-18 Vertical Skyward Speedline Pillars + 12-16 Dark Slate Boulders
	local flashDome = VFXToolkit.MakeSafePart(
		folder,
		"SakugaWhiteImpactDome",
		Enum.PartType.Ball,
		Vector3.new(r * 0.55, r * 0.55, r * 0.55),
		CFrame.new(pos + Vector3.new(0, r * 0.18, 0)),
		white,
		Enum.Material.Neon,
		0.0
	)
	TweenService:Create(flashDome, TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(r * 1.85, r * 1.55, r * 1.85),
		CFrame = CFrame.new(pos + Vector3.new(0, r * 0.45, 0)),
		Transparency = 0.25,
	}):Play()
	task.delay(0.10, function()
		if flashDome.Parent then
			TweenService:Create(flashDome, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(r * 2.35, r * 1.95, r * 2.35),
				Transparency = 1,
			}):Play()
		end
	end)

	local speedlineCount = math.random(14, 18)
	for i = 1, speedlineCount do
		local ang = ((i - 1) / speedlineCount) * math.pi * 2 + (math.random() - 0.5) * 0.24
		local distR = r * (0.14 + math.random() * 0.72)
		local rayH = r * (1.6 + math.random() * 1.0) -- 1.6x - 2.6x radius skyward
		local rayW = math.clamp(r * (0.045 + math.random() * 0.04), 0.22, 1.15)
		local basePt = pos + Vector3.new(math.cos(ang) * distR, 0, math.sin(ang) * distR)
		local yaw = CFrame.Angles(0, ang, math.rad((math.random() - 0.5) * 7))
		local startH = rayH * 0.18

		local ray = makeSafeWedge(
			folder,
			"SakugaSkySpeedline_" .. tostring(i),
			Vector3.new(rayW, startH, rayW * 0.9),
			CFrame.new(basePt + Vector3.new(0, startH * 0.5, 0)) * yaw,
			white,
			Enum.Material.Neon,
			0.02
		)
		TweenService:Create(ray, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(rayW, rayH, rayW * 0.9),
			CFrame = CFrame.new(basePt + Vector3.new(0, rayH * 0.5, 0)) * yaw,
		}):Play()
		task.delay(0.10, function()
			if ray.Parent then
				TweenService:Create(ray, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Size = Vector3.new(0.04, rayH * 1.18, 0.04),
					CFrame = CFrame.new(basePt + Vector3.new(0, rayH * 0.65, 0)) * yaw,
					Transparency = 1,
				}):Play()
			end
		end)
	end

	-- Dense ring of 12-16 dark Slate WedgePart crater boulders
	local boulderCount = math.random(12, 16)
	for bIdx = 1, boulderCount do
		local ang = ((bIdx - 1) / boulderCount) * math.pi * 2 + (math.random() - 0.5) * 0.18
		local dirXZ = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local bW = math.clamp(r * (0.14 + math.random() * 0.09), 0.85, 3.2)
		local bH = math.clamp(r * (0.20 + math.random() * 0.14), 1.10, 4.2)
		local bD = math.clamp(r * (0.14 + math.random() * 0.08), 0.75, 2.8)
		local startDist = r * 0.25
		local endDist = r * (0.68 + math.random() * 0.30)
		local pitchOut = math.rad(-28 - math.random() * 20)
		local rollJit = math.rad((math.random() - 0.5) * 28)
		local shade = math.random(34, 58)
		local rockCol = Color3.fromRGB(shade, shade - 2, shade + 4)

		local startCF = CFrame.lookAt(pos + dirXZ * startDist + Vector3.new(0, bH * 0.10, 0), pos + dirXZ * (startDist + 4) + Vector3.new(0, bH * 0.10, 0))
			* CFrame.Angles(pitchOut, 0, rollJit)
		local endCF = CFrame.lookAt(pos + dirXZ * endDist + Vector3.new(0, bH * 0.32, 0), pos + dirXZ * (endDist + 4) + Vector3.new(0, bH * 0.32, 0))
			* CFrame.Angles(pitchOut, 0, rollJit)
		local sinkCF = CFrame.lookAt(pos + dirXZ * (endDist + 0.5) + Vector3.new(0, -bH * 0.40, 0), pos + dirXZ * (endDist + 4) + Vector3.new(0, -bH * 0.40, 0))
			* CFrame.Angles(pitchOut, 0, rollJit)

		local boulder = makeSafeWedge(
			folder,
			"SakugaCraterBoulder_" .. tostring(bIdx),
			Vector3.new(bW * 0.5, bH * 0.4, bD * 0.5),
			startCF,
			rockCol,
			Enum.Material.Slate,
			0.02
		)
		TweenService:Create(boulder, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = Vector3.new(bW, bH, bD),
			CFrame = endCF,
		}):Play()
		task.delay(0.75, function()
			if boulder.Parent then
				TweenService:Create(boulder, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					CFrame = sinkCF,
					Transparency = 1,
				}):Play()
			end
		end)
	end

	-- Flash light
	local flashAnchor = VFXToolkit.MakeSafePart(folder, "SakugaBurstLightHub", Enum.PartType.Ball, Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos + Vector3.new(0, 2.5, 0)), primary, Enum.Material.SmoothPlastic, 1)
	local pl = makeSafeLight(flashAnchor, primary, math.clamp(r * 2.6, 18, 44), 3.0)
	TweenService:Create(pl, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
	}):Play()

	-- Phase 2 (0.10s - 0.65s): 3-5 Jagged Dual-Layer Mesh_CursedSpike Energy Pillars + 6 Radiating Ground Haki Lightning Arcs
	task.delay(0.10, function()
		if not folder.Parent then
			return
		end
		local spikeCount = math.random(4, 5)
		for spIdx = 1, spikeCount do
			local ang = ((spIdx - 1) / spikeCount) * math.pi * 2 + (math.random() - 0.5) * 0.45
			local offsetR = if spIdx == 1 then r * 0.08 else r * (0.28 + math.random() * 0.34)
			local pillarH = r * (if spIdx == 1 then 2.05 else (1.35 + math.random() * 0.55))
			local pillarW = r * (if spIdx == 1 then 0.48 else (0.32 + math.random() * 0.14))
			local tiltX = if spIdx == 1 then math.rad((math.random() - 0.5) * 8) else math.rad(14 + math.random() * 14)
			local baseP = pos + Vector3.new(math.cos(ang) * offsetR, 0, math.sin(ang) * offsetR)
			local pillarRot = CFrame.Angles(0, -ang + math.pi * 0.5, 0) * CFrame.Angles(tiltX, 0, 0)
			local startSz = Vector3.new(pillarW * 0.5, pillarH * 0.20, pillarW * 0.5)
			local peakSz = Vector3.new(pillarW, pillarH, pillarW)
			local startCF = CFrame.new(baseP + Vector3.new(0, startSz.Y * 0.4, 0)) * pillarRot
			local peakCF = CFrame.new(baseP + Vector3.new(0, peakSz.Y * 0.45, 0)) * pillarRot

			-- Dual-layer Mesh_CursedSpike pillar (#08040C dark core + primaryColor Neon ribs)
			local spikePillar = VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_CursedSpike",
				startSz,
				startCF,
				primary,
				Enum.Material.Neon,
				0.06
			)
			-- Extra central dark #08040C contrast monolith core
			local darkMonolith = makeSafeWedge(
				folder,
				"SakugaSpikeDarkCore_" .. tostring(spIdx),
				Vector3.new(pillarW * 0.38, startSz.Y * 0.92, pillarW * 0.38),
				startCF,
				dark,
				Enum.Material.SmoothPlastic,
				0.02
			)
			TweenService:Create(spikePillar, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Size = peakSz,
				CFrame = peakCF,
			}):Play()
			TweenService:Create(darkMonolith, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Size = Vector3.new(pillarW * 0.44, pillarH * 0.90, pillarW * 0.44),
				CFrame = peakCF,
			}):Play()

			task.delay(0.32, function()
				local fadeTI = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				if spikePillar.Parent then
					TweenService:Create(spikePillar, fadeTI, {
						Size = Vector3.new(pillarW * 0.18, pillarH * 0.65, pillarW * 0.18),
						Transparency = 1,
					}):Play()
				end
				if darkMonolith.Parent then
					TweenService:Create(darkMonolith, fadeTI, {
						Size = Vector3.new(pillarW * 0.12, pillarH * 0.60, pillarW * 0.12),
						Transparency = 1,
					}):Play()
				end
			end)
		end

		-- 6 radiating ground Haki lightning arcs
		for boltIdx = 1, 6 do
			local ang = ((boltIdx - 1) / 6) * math.pi * 2 + (math.random() - 0.5) * 0.32
			local boltDist = r * (1.25 + math.random() * 0.55)
			local bStart = pos + Vector3.new(math.cos(ang) * (r * 0.15), 0.9, math.sin(ang) * (r * 0.15))
			local bEnd = pos + Vector3.new(math.cos(ang) * boltDist, 0.25 + math.random() * 1.4, math.sin(ang) * boltDist)
			VFXToolkit.SpawnLightningArcs(folder, bStart, bEnd, {
				ArcCount = 1,
				Color = primary,
				CoreColor = white,
				Width = math.clamp(r * 0.13, 0.75, 1.85),
				Jitter = r * 0.22,
				LifeSec = 0.36,
				Segments = 8,
				IsBlackCore = true,
			})
		end
	end)

	Debris:AddItem(folder, 1.35)
end

function VFXToolkit.SpawnCleanGroundImpact(
	parent: Instance,
	pos: Vector3,
	options: {
		Radius: number?,
		PrimaryColor: Color3?,
		SecondaryColor: Color3?,
		LifeSec: number?,
		RockCount: number?,
		WithCrater: boolean?,
		WithScorch: boolean?,
	}?
)
	if not parent.Parent then
		return
	end
	local opts = options or {}
	local radius = opts.Radius or 10
	local primary = opts.PrimaryColor or Color3.fromRGB(56, 189, 248)
	local secondary = opts.SecondaryColor or primary:Lerp(Color3.new(1, 1, 1), 0.35)
	local lifeSec = opts.LifeSec or 1.45
	local rockCount = opts.RockCount or 7

	local folder = Instance.new("Folder")
	folder.Name = "CleanGroundImpact"
	folder.Parent = parent

	if opts.WithScorch ~= false then
		VFXToolkit.SpawnDecalPlate(
			folder,
			"GroundScorchDecal",
			VFXAssets.Textures.Ground_ScorchMark,
			pos + Vector3.new(0, 0.04, 0),
			radius * 1.65,
			Color3.new(1, 1, 1),
			0.08,
			lifeSec + 0.35,
			math.random(0, 360)
		)
	end

	if opts.WithCrater ~= false then
		local crackYaw = math.random(0, 360)
		local fissureTex = VFXAssets.Textures.Ground_EnergyFissureGlow or VFXAssets.Textures.Ground_CraterCrack
		VFXToolkit.SpawnDecalPlate(
			folder,
			"GroundCraterCrackDecal",
			VFXAssets.Textures.Ground_CraterCrack,
			pos + Vector3.new(0, 0.07, 0),
			radius * 1.95,
			Color3.new(1, 1, 1),
			0.05,
			lifeSec + 0.35,
			crackYaw
		)
		VFXToolkit.SpawnDecalPlate(
			folder,
			"GroundEnergyFissureGlowDecal",
			fissureTex,
			pos + Vector3.new(0, 0.09, 0),
			radius * 1.95,
			primary,
			0.02,
			lifeSec,
			crackYaw
		)
		VFXToolkit.SpawnDecalPlate(
			folder,
			"GroundEnergyFissureCoreDecal",
			fissureTex,
			pos + Vector3.new(0, 0.11, 0),
			radius * 1.60,
			secondary,
			0.18,
			lifeSec * 0.85,
			crackYaw
		)
		VFXToolkit.SpawnVFXMesh(
			folder,
			"Mesh_CraterBowl",
			Vector3.new(radius * 1.5, radius * 0.22, radius * 1.5),
			CFrame.new(pos + Vector3.new(0, 0.14, 0)),
			Color3.fromRGB(55, 58, 66),
			Enum.Material.Slate,
			0.25,
			lifeSec + 0.2,
			{ Transparency = 1 }
		)
	end

	-- Dual-layer 3D expanding shockwave ring (outer primary Neon + inner #FFFFFF Neon core)
	VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_ShockRing",
		Vector3.new(radius * 0.45, 0.42, radius * 0.45),
		CFrame.new(pos + Vector3.new(0, 0.24, 0)),
		primary,
		Enum.Material.Neon,
		0.10,
		0.44,
		{
			Size = Vector3.new(radius * 2.55, 0.16, radius * 2.55),
			Transparency = 1,
		}
	)
	VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_ShockRing",
		Vector3.new(radius * 0.34, 0.32, radius * 0.34),
		CFrame.new(pos + Vector3.new(0, 0.32, 0)),
		Color3.new(1, 1, 1),
		Enum.Material.Neon,
		0.04,
		0.34,
		{
			Size = Vector3.new(radius * 2.05, 0.12, radius * 2.05),
			Transparency = 1,
		}
	)

	-- Ground crack Neon star (8 radiating dual-layer WedgePart fissure rays flush along floor)
	if radius >= 9 then
		-- Sakuga vertical white speedline rays on heavy ground impacts
		for vIdx = 1, 8 do
			local vAng = ((vIdx - 1) / 8) * math.pi * 2 + (math.random() - 0.5) * 0.3
			local vDist = radius * (0.20 + math.random() * 0.55)
			local vH = radius * (1.45 + math.random() * 0.85)
			local vW = math.clamp(radius * 0.045, 0.18, 0.75)
			local vPt = pos + Vector3.new(math.cos(vAng) * vDist, 0, math.sin(vAng) * vDist)
			local vRay = makeSafeWedge(
				folder,
				"ImpactVerticalSpeedline_" .. tostring(vIdx),
				Vector3.new(vW, vH * 0.2, vW * 0.8),
				CFrame.new(vPt + Vector3.new(0, vH * 0.1, 0)) * CFrame.Angles(0, vAng, 0),
				Color3.new(1, 1, 1),
				Enum.Material.Neon,
				0.04
			)
			TweenService:Create(vRay, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(vW, vH, vW * 0.8),
				CFrame = CFrame.new(vPt + Vector3.new(0, vH * 0.5, 0)) * CFrame.Angles(0, vAng, 0),
			}):Play()
			task.delay(0.10, function()
				if vRay.Parent then
					TweenService:Create(vRay, TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Size = Vector3.new(0.04, vH * 1.15, 0.04),
						Transparency = 1,
					}):Play()
				end
			end)
		end
	end
	local starRayCount = 8
	for sIdx = 1, starRayCount do
		local ang = ((sIdx - 1) / starRayCount) * math.pi * 2 + (math.random() - 0.5) * 0.25
		local rayLen = radius * (if sIdx % 2 == 1 then 1.05 else 0.72) * (0.85 + math.random() * 0.30)
		local rayW = math.clamp(radius * 0.085, 0.22, 0.95)
		local dirXZ = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local baseRayCF = CFrame.lookAt(pos + Vector3.new(0, 0.10, 0), pos + Vector3.new(0, 0.10, 0) + dirXZ)
			* CFrame.Angles(math.rad(-90), 0, 0)

		local outerRay = makeSafeWedge(
			folder,
			"GroundCrackRayOuter_" .. tostring(sIdx),
			Vector3.new(rayW, 0.25, 0.16),
			baseRayCF * CFrame.new(0, 0.12, 0),
			primary,
			Enum.Material.Neon,
			0.08
		)
		local coreRay = makeSafeWedge(
			folder,
			"GroundCrackRayCore_" .. tostring(sIdx),
			Vector3.new(rayW * 0.48, 0.20, 0.20),
			baseRayCF * CFrame.new(0, 0.10, 0.02),
			Color3.new(1, 1, 1),
			Enum.Material.Neon,
			0.02
		)
		TweenService:Create(outerRay, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(rayW, rayLen, 0.16),
			CFrame = baseRayCF * CFrame.new(0, rayLen * 0.5, 0),
		}):Play()
		TweenService:Create(coreRay, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(rayW * 0.48, rayLen * 0.78, 0.20),
			CFrame = baseRayCF * CFrame.new(0, rayLen * 0.39, 0.02),
		}):Play()
		task.delay(math.max(0.20, lifeSec * 0.45), function()
			local fadeT = math.max(0.25, lifeSec * 0.45)
			if outerRay.Parent then
				TweenService:Create(outerRay, TweenInfo.new(fadeT, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Transparency = 1,
				}):Play()
			end
			if coreRay.Parent then
				TweenService:Create(coreRay, TweenInfo.new(fadeT, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Transparency = 1,
				}):Play()
			end
		end)
	end

	-- 3D ring of 10-14 tilted WedgePart ground rocks (Enum.Material.Slate) bursting outward
	local ringRockCount = math.clamp(math.max(10, rockCount + 4), 10, 14)
	for i = 1, ringRockCount do
		local ang = ((i - 1) / ringRockCount) * math.pi * 2 + (math.random() - 0.5) * 0.20
		local dirXZ = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local rockW = math.clamp(radius * (0.14 + math.random() * 0.08), 0.75, 2.8)
		local rockH = math.clamp(radius * (0.18 + math.random() * 0.12), 0.95, 3.6)
		local rockD = math.clamp(radius * (0.12 + math.random() * 0.07), 0.65, 2.4)
		local startR = radius * 0.26
		local endR = radius * (0.68 + math.random() * 0.24)
		local pitchOut = math.rad(-26 - math.random() * 20)
		local rollJit = math.rad((math.random() - 0.5) * 26)
		local shade = math.random(58, 92)
		local rockCol = Color3.fromRGB(shade, shade - 4, shade - 8)

		local startCF = CFrame.lookAt(pos + dirXZ * startR + Vector3.new(0, rockH * 0.12, 0), pos + dirXZ * (startR + 4) + Vector3.new(0, rockH * 0.12, 0))
			* CFrame.Angles(pitchOut, 0, rollJit)
		local endCF = CFrame.lookAt(pos + dirXZ * endR + Vector3.new(0, rockH * 0.28, 0), pos + dirXZ * (endR + 4) + Vector3.new(0, rockH * 0.28, 0))
			* CFrame.Angles(pitchOut, 0, rollJit)
		local sinkCF = CFrame.lookAt(pos + dirXZ * (endR + 0.4) + Vector3.new(0, -rockH * 0.35, 0), pos + dirXZ * (endR + 4) + Vector3.new(0, -rockH * 0.35, 0))
			* CFrame.Angles(pitchOut, 0, rollJit)

		local rimRock = makeSafeWedge(
			folder,
			"GroundRingRock_" .. tostring(i),
			Vector3.new(rockW * 0.5, rockH * 0.4, rockD * 0.5),
			startCF,
			rockCol,
			Enum.Material.Slate,
			0.04
		)
		TweenService:Create(rimRock, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = Vector3.new(rockW, rockH, rockD),
			CFrame = endCF,
		}):Play()
		task.delay(math.max(0.45, lifeSec * 0.72), function()
			if rimRock.Parent then
				TweenService:Create(rimRock, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					CFrame = sinkCF,
					Transparency = 1,
				}):Play()
			end
		end)
	end

	-- Flying rotating debris cubes launching outward on ballistic arcs
	local cubeCount = math.clamp(math.floor(rockCount * 0.9) + 2, 6, 10)
	type FlyingCube = {
		Part: Part,
		Pos: Vector3,
		Vel: Vector3,
		RotVel: Vector3,
		Age: number,
		Life: number,
	}
	local cubes: { FlyingCube } = {}
	for cIdx = 1, cubeCount do
		local cAng = ((cIdx - 1) / cubeCount) * math.pi * 2 + (math.random() - 0.5) * 0.5
		local cDir = Vector3.new(math.cos(cAng), 0, math.sin(cAng))
		local cSz = math.clamp(radius * (0.045 + math.random() * 0.04), 0.38, 1.05)
		local startPt = pos + cDir * (radius * 0.22) + Vector3.new(0, 0.45, 0)
		local shade = math.random(52, 86)
		local cube = VFXToolkit.MakeSafePart(
			folder,
			"DebrisCube_" .. tostring(cIdx),
			Enum.PartType.Block,
			Vector3.new(cSz, cSz * (0.8 + math.random() * 0.4), cSz * (0.8 + math.random() * 0.4)),
			CFrame.new(startPt) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6),
			Color3.fromRGB(shade, shade - 3, shade - 6),
			Enum.Material.Slate,
			0.04
		)
		table.insert(cubes, {
			Part = cube,
			Pos = startPt,
			Vel = cDir * (radius * (1.2 + math.random() * 1.1)) + Vector3.new(0, 14 + math.random() * 14, 0),
			RotVel = Vector3.new((math.random() - 0.5) * 16, (math.random() - 0.5) * 16, (math.random() - 0.5) * 16),
			Age = 0,
			Life = 0.65 + math.random() * 0.35,
		})
	end
	local cubeConn: RBXScriptConnection
	cubeConn = RunService.Heartbeat:Connect(function(dt: number)
		local stepDt = math.min(dt, 0.05)
		for idx = #cubes, 1, -1 do
			local cb = cubes[idx]
			cb.Age += stepDt
			local a = cb.Age / cb.Life
			if a >= 1 or not cb.Part.Parent or not folder.Parent then
				if cb.Part.Parent then
					cb.Part:Destroy()
				end
				table.remove(cubes, idx)
			else
				cb.Vel += Vector3.new(0, -48, 0) * stepDt
				cb.Pos += cb.Vel * stepDt
				if cb.Pos.Y < pos.Y + 0.18 then
					cb.Pos = Vector3.new(cb.Pos.X, pos.Y + 0.18, cb.Pos.Z)
					cb.Vel = Vector3.new(cb.Vel.X * 0.65, math.abs(cb.Vel.Y) * 0.28, cb.Vel.Z * 0.65)
				end
				local r = cb.RotVel * cb.Age
				cb.Part.CFrame = CFrame.new(cb.Pos) * CFrame.Angles(r.X, r.Y, r.Z)
				if a > 0.65 then
					cb.Part.Transparency = clamp01((a - 0.65) / 0.35)
				end
			end
		end
		if #cubes == 0 then
			cubeConn:Disconnect()
		end
	end)

	VFXToolkit.EmitSpriteBurst(folder, pos + Vector3.new(0, 0.5, 0), VFXAssets.Textures.Ptc_ShockRingDust, 8, {
		Color = ColorSequence.new(secondary, Color3.fromRGB(205, 210, 220)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, radius * 0.4),
			NumberSequenceKeypoint.new(0.6, radius * 1.2),
			NumberSequenceKeypoint.new(1, radius * 1.65),
		}),
		Speed = NumberRange.new(6, 18),
		Lifetime = NumberRange.new(0.35, 0.62),
		SpreadAngle = Vector2.new(85, 85),
		LightEmission = 0.35,
	})

	VFXToolkit.EmitSpriteBurst(folder, pos + Vector3.new(0, 0.8, 0), VFXAssets.Textures.Ptc_ImpactStarBurst, 10, {
		Color = ColorSequence.new(secondary, primary),
		Size = NumberSequence.new(radius * 0.32, 0),
		Speed = NumberRange.new(14, 34),
		Lifetime = NumberRange.new(0.22, 0.42),
		SpreadAngle = Vector2.new(160, 160),
		LightEmission = 0.78,
		Brightness = 3.5,
	})

	-- Tumbling ground debris chunks flying in stepped parabolic gravity arcs
	for i = 1, rockCount do
		local ang = (i / math.max(1, rockCount)) * math.pi * 2 + (math.random() - 0.5) * 0.45
		local dist = radius * (0.45 + math.random() * 0.75)
		local rockSize = Vector3.new(0.75, 1.05, 0.65) * (0.55 + math.random() * 0.75)
		spawnParabolicRockArc(folder, pos, ang, dist, rockSize, Color3.fromRGB(78, 72, 68))
	end

	local lightCarrier = VFXToolkit.MakeSafePart(
		folder,
		"ImpactLightAnchor",
		Enum.PartType.Ball,
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.new(pos + Vector3.new(0, 1.5, 0)),
		primary,
		Enum.Material.SmoothPlastic,
		1
	)
	local pl = makeSafeLight(lightCarrier, primary, math.clamp(radius * 2.4, 14, 38), 1.45)
	TweenService:Create(pl, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
	}):Play()

	Debris:AddItem(folder, math.max(lifeSec + 0.55, 2.15))
end

function VFXToolkit.SpawnAnimeDetonation(
	parent: Instance,
	groundPos: Vector3,
	options: {
		Radius: number?,
		PrimaryColor: Color3?,
		SecondaryColor: Color3?,
		LifeSec: number?,
		RockCount: number?,
		LightningCount: number?,
		PlumeHeight: number?,
	}?
)
	if not parent.Parent then
		return
	end
	local opts = options or {}
	local radius = math.max(4, opts.Radius or 12)
	local primary = opts.PrimaryColor or Color3.fromRGB(56, 189, 248)
	local secondary = opts.SecondaryColor or primary:Lerp(Color3.new(1, 1, 1), 0.42)
	local lifeSec = opts.LifeSec or 1.65
	local rockCount = opts.RockCount or 8
	local lightningCount = opts.LightningCount or 6
	local plumeHeight = opts.PlumeHeight or (radius * 1.9)

	local folder = Instance.new("Folder")
	folder.Name = "AnimeDetonation"
	folder.Parent = parent

	-- 1. Dual Sculpted Pressure Domes (Mesh_HalfDome, flush bottom rim on groundPos)
	local innerH0 = radius * 0.22
	local innerH1 = radius * 1.05
	local innerDomeCol = primary:Lerp(secondary, 0.45)
	VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_HalfDome",
		Vector3.new(radius * 0.5, innerH0, radius * 0.5),
		CFrame.new(groundPos + Vector3.new(0, innerH0 * 0.5, 0)),
		innerDomeCol,
		Enum.Material.Neon,
		0.12,
		0.28,
		{
			Size = Vector3.new(radius * 2.3, innerH1, radius * 2.3),
			CFrame = CFrame.new(groundPos + Vector3.new(0, innerH1 * 0.5, 0)),
			Transparency = 1,
		}
	)

	local outerH0 = radius * 0.30
	local outerH1 = radius * 1.45
	local outerDome = VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_HalfDome",
		Vector3.new(radius * 0.70, outerH0, radius * 0.70),
		CFrame.new(groundPos + Vector3.new(0, outerH0 * 0.5, 0)),
		primary,
		Enum.Material.ForceField,
		0.14
	)
	applyMeshShellTexture(outerDome, VFXAssets.Textures.FX_MeshEnergyShell)
	local domeHL = Instance.new("Highlight")
	domeHL.DepthMode = Enum.HighlightDepthMode.Occluded
	domeHL.FillColor = primary
	domeHL.FillTransparency = math.max(0.90, MIN_HIGHLIGHT_FILL_TRANSPARENCY)
	domeHL.OutlineColor = primary:Lerp(secondary, 0.5)
	domeHL.OutlineTransparency = 0.04
	domeHL.Parent = outerDome
	TweenService:Create(outerDome, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(radius * 3.1, outerH1, radius * 3.1),
		CFrame = CFrame.new(groundPos + Vector3.new(0, outerH1 * 0.5, 0)),
		Transparency = 1,
	}):Play()
	TweenService:Create(domeHL, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()
	Debris:AddItem(outerDome, 0.34)

	-- 2. Rising Plasma-Smoke Plume (spinning Mesh_VortexTornado + dark-contrast base smoke + crown)
	local plumeW0 = radius * 0.65
	local plumeH0 = plumeHeight * 0.32
	local plume = VFXToolkit.SpawnVFXMesh(
		folder,
		"Mesh_VortexTornado",
		Vector3.new(plumeW0, plumeH0, plumeW0),
		CFrame.new(groundPos + Vector3.new(0, plumeH0 * 0.5, 0)),
		primary,
		Enum.Material.ForceField,
		0.16
	)
	applyMeshShellTexture(plume, VFXAssets.Textures.FX_MeshEnergyShell)
	local plumeHL = Instance.new("Highlight")
	plumeHL.DepthMode = Enum.HighlightDepthMode.Occluded
	plumeHL.FillColor = primary
	plumeHL.FillTransparency = math.max(0.90, MIN_HIGHLIGHT_FILL_TRANSPARENCY)
	plumeHL.OutlineColor = secondary
	plumeHL.OutlineTransparency = 0.08
	plumeHL.Parent = plume

	local plumeLife = math.min(0.85, lifeSec * 0.65)
	local plumeSpin = 0
	local plumeConn: RBXScriptConnection
	plumeConn = RunService.Heartbeat:Connect(function(dt: number)
		if not plume.Parent or not folder.Parent then
			plumeConn:Disconnect()
			return
		end
		plumeSpin += dt
		local pAlpha = clamp01(plumeSpin / plumeLife)
		local eAlpha = VFXToolkit.SmootherStep(pAlpha)
		local curH = plumeH0 + (plumeHeight - plumeH0) * eAlpha
		local curW = plumeW0 + (radius * 1.15 - plumeW0) * eAlpha
		plume.Size = Vector3.new(curW, curH, curW)
		plume.CFrame = CFrame.new(groundPos + Vector3.new(0, curH * 0.5, 0)) * CFrame.Angles(0, plumeSpin * 8.5, 0)
		plume.Transparency = 0.16 + 0.84 * eAlpha
		plumeHL.OutlineTransparency = 0.08 + 0.92 * eAlpha
		if pAlpha >= 1 then
			plumeConn:Disconnect()
		end
	end)
	Debris:AddItem(plume, plumeLife + 0.08)

	VFXToolkit.EmitSpriteBurst(folder, groundPos + Vector3.new(0, radius * 0.25, 0), VFXAssets.Textures.Ptc_AnimeSmokeCloud, 14, {
		Name = "DetonationDarkBaseContrastSmoke",
		Color = ColorSequence.new(Color3.fromRGB(34, 46, 72), Color3.fromRGB(20, 24, 34)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, radius * 0.55),
			NumberSequenceKeypoint.new(0.5, radius * 1.25),
			NumberSequenceKeypoint.new(1, radius * 1.70),
		}),
		Speed = NumberRange.new(10, 24),
		Lifetime = NumberRange.new(0.45, 0.85),
		SpreadAngle = Vector2.new(85, 85),
		LightEmission = 0.05,
		Brightness = 1.0,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.65, 0.30),
			NumberSequenceKeypoint.new(1, 1),
		}),
	})

	VFXToolkit.EmitSpriteBurst(folder, groundPos + Vector3.new(0, plumeHeight * 0.62, 0), VFXAssets.Textures.Ptc_AnimeSmokeCloud, 12, {
		Name = "DetonationPlumeCrown",
		Color = ColorSequence.new(secondary, Color3.fromRGB(145, 160, 185)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, radius * 0.45),
			NumberSequenceKeypoint.new(0.55, radius * 1.15),
			NumberSequenceKeypoint.new(1, radius * 1.45),
		}),
		Speed = NumberRange.new(8, 22),
		Lifetime = NumberRange.new(0.45, 0.85),
		SpreadAngle = Vector2.new(95, 95),
		LightEmission = 0.35,
	})

	-- 3. Triple Ground Shockwave Sweep
	for ringIdx = 1, 2 do
		local delaySec = (ringIdx - 1) * 0.09
		task.delay(delaySec, function()
			if not folder.Parent then
				return
			end
			local col = if ringIdx == 1 then secondary else primary
			VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_ShockRing",
				Vector3.new(radius * 0.40, 0.28, radius * 0.40),
				CFrame.new(groundPos + Vector3.new(0, 0.08, 0)),
				col,
				Enum.Material.Neon,
				0.10,
				0.42,
				{
					Size = Vector3.new(radius * 2.4, 0.14, radius * 2.4),
					Transparency = 1,
				}
			)
		end)
	end
	VFXToolkit.EmitSpriteBurst(folder, groundPos + Vector3.new(0, 0.12, 0), VFXAssets.Textures.Ptc_WindPressureRing or VFXAssets.Textures.Ptc_ShockRingSharp, 3, {
		Name = "DetonationWindSweep",
		Color = ColorSequence.new(secondary, primary),
		Size = NumberSequence.new(radius * 0.55, radius * 2.4),
		Speed = NumberRange.new(0, 2),
		Lifetime = NumberRange.new(0.28, 0.40),
		SpreadAngle = Vector2.new(10, 10),
		LightEmission = 0.78,
		Brightness = 3.6,
	})
	VFXToolkit.EmitSpriteBurst(folder, groundPos + Vector3.new(0, 0.10, 0), VFXAssets.Textures.Ptc_HakiWaveRing, 2, {
		Name = "DetonationHakiSweep",
		Color = ColorSequence.new(primary, secondary),
		Size = NumberSequence.new(radius * 0.65, radius * 2.4),
		Speed = NumberRange.new(0, 1),
		Lifetime = NumberRange.new(0.32, 0.45),
		SpreadAngle = Vector2.new(8, 8),
		LightEmission = 0.76,
		Brightness = 3.4,
	})

	-- 4. Manga Impact Rays + Ground Lightning
	VFXToolkit.EmitSpriteBurst(folder, groundPos + Vector3.new(0, radius * 0.25, 0), VFXAssets.Textures.Ptc_AnimeImpactFlash or VFXAssets.Textures.Ptc_ImpactStarBurst, 2, {
		Name = "DetonationImpactFlash",
		Color = ColorSequence.new(secondary, primary),
		Size = NumberSequence.new(radius * 0.65, radius * 1.9),
		Speed = NumberRange.new(0, 2),
		Lifetime = NumberRange.new(0.18, 0.26),
		SpreadAngle = Vector2.zero,
		LightEmission = 0.78,
		Brightness = 4.0,
	})
	VFXToolkit.EmitSpriteBurst(folder, groundPos + Vector3.new(0, radius * 0.28, 0), VFXAssets.Textures.Ptc_SpeedLines, 6, {
		Name = "DetonationSpeedRays",
		Color = ColorSequence.new(secondary, primary),
		Size = NumberSequence.new(radius * 0.45, radius * 1.25),
		Speed = NumberRange.new(12, 28),
		Lifetime = NumberRange.new(0.20, 0.34),
		SpreadAngle = Vector2.new(140, 140),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		LightEmission = 0.78,
		Brightness = 3.6,
	})
	VFXToolkit.EmitSpriteBurst(folder, groundPos + Vector3.new(0, radius * 0.25, 0), VFXAssets.Textures.Ptc_SparkStreak, 14, {
		Name = "DetonationSparkRays",
		Color = ColorSequence.new(secondary, primary),
		Size = NumberSequence.new(radius * 0.26, 0),
		Speed = NumberRange.new(26, 56),
		Lifetime = NumberRange.new(0.22, 0.42),
		SpreadAngle = Vector2.new(150, 150),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		LightEmission = 0.78,
		Brightness = 3.8,
	})
	for boltIdx = 1, lightningCount do
		local ang = ((boltIdx - 1) / math.max(1, lightningCount)) * math.pi * 2 + (math.random() - 0.5) * 0.4
		local boltDist = radius * (0.9 + math.random() * 0.55)
		local bStart = groundPos + Vector3.new(math.cos(ang) * 1.2, 0.35, math.sin(ang) * 1.2)
		local bEnd = groundPos + Vector3.new(math.cos(ang) * boltDist, 0.25 + math.random() * 1.2, math.sin(ang) * boltDist)
		VFXToolkit.SpawnLightningArcs(folder, bStart, bEnd, {
			ArcCount = 1,
			Color = primary,
			CoreColor = secondary,
			Width = math.clamp(radius * 0.12, 0.55, 1.4),
			Jitter = radius * 0.16,
			LifeSec = 0.26,
			Segments = 8,
		})
	end

	-- 5. Deep Glowing Crater & Parabolic Boulders
	VFXToolkit.SpawnCleanGroundImpact(folder, groundPos, {
		Radius = radius,
		PrimaryColor = primary,
		SecondaryColor = secondary,
		LifeSec = lifeSec,
		RockCount = rockCount,
		WithCrater = true,
		WithScorch = true,
	})

	Debris:AddItem(folder, math.max(lifeSec + 0.65, 2.35))
end

function VFXToolkit.SpawnEnergyBeam3Layer(
	parent: Instance,
	muzzlePos: Vector3,
	endPos: Vector3,
	options: {
		CoreRadius: number?,
		JacketRadius: number?,
		CoreColor: Color3?,
		JacketColor: Color3?,
		FlowTexture: string?,
		SpiralTexture: string?,
		LightRange: number?,
		LightBrightness: number?,
		RingInterval: number?,
		ResolveFloorY: ((Vector3) -> number)?,
		HelixColor: Color3?,
		LightningColor: Color3?,
		WithGroundTrench: boolean?,
		WithImpactGrind: boolean?,
	}?
): EnergyBeamHandle
	local opts = options or {}
	local coreR = opts.CoreRadius or 1.45
	local jacketR = opts.JacketRadius or 2.55
	local coreColor = opts.CoreColor or Color3.fromRGB(150, 245, 255)
	local jacketColor = opts.JacketColor or Color3.fromRGB(0, 145, 255)
	local h, s, v = jacketColor:ToHSV()
	local deepRimColor = Color3.fromHSV(h, math.min(1, s * 1.15 + 0.12), math.clamp(v * 0.48, 0.18, 0.58))
	local helixColor = opts.HelixColor or coreColor
	local lightningColor = opts.LightningColor or jacketColor:Lerp(Color3.new(1, 1, 1), 0.35)
	local defaultCanonFlow = VFXAssets.Textures.Beam_KameCorePlasma or VFXAssets.Textures.Beam_EnergyFlow
	local explicitFlow = opts.FlowTexture
	local useDualCanonLayer = (explicitFlow == nil) or (explicitFlow == VFXAssets.Textures.Beam_EnergyFlow)
	local spiralTex = opts.SpiralTexture or VFXAssets.Textures.Beam_EnergySpiral
	local galaxyTex = VFXAssets.Textures.Beam_GalaxyStream or spiralTex
	local ringInterval = opts.RingInterval or 0.11
	local floorResolver = opts.ResolveFloorY
	local withGroundTrench = opts.WithGroundTrench ~= false
	local withImpactGrind = opts.WithImpactGrind ~= false

	local beamFolder = Instance.new("Folder")
	beamFolder.Name = "EnergyBeam6Layer"
	beamFolder.Parent = parent

	local function computeBeamFrame(mPos: Vector3, ePos: Vector3)
		local aim = ePos - mPos
		local totalLen = math.clamp(aim.Magnitude, 4, 120)
		local dir = if aim.Magnitude > 0.05 then aim.Unit else Vector3.new(0, 0, -1)
		local sEnd = mPos + dir * totalLen
		local tStart = mPos + dir * 0.50
		local cOffset = math.min(totalLen * 0.45, jacketR * 1.15 + 1.0)
		local cStart = mPos + dir * cOffset
		local cLen = math.max(1.5, (sEnd - cStart).Magnitude)
		local look = CFrame.lookAt(mPos, sEnd)
		return totalLen, dir, sEnd, tStart, cStart, cLen, look
	end

	local _, initDir, initEnd, initThroat, initCylStart, initCylLen, initLook = computeBeamFrame(muzzlePos, endPos)
	local cylMid = (initCylStart + initEnd) * 0.5
	local initCylCF = CFrame.lookAt(cylMid, initEnd)

	-- Tapered Palm-to-Beam Funnel (NO body-swallowing BeamMuzzleOrb!)
	local palmCoreDia = math.min(1.4, coreR * 0.95)
	local palmCore = VFXToolkit.MakeSafePart(
		beamFolder,
		"PalmSparkCore",
		Enum.PartType.Ball,
		Vector3.new(palmCoreDia, palmCoreDia, palmCoreDia),
		CFrame.new(initThroat),
		coreColor,
		Enum.Material.Neon,
		0.25
	)

	local flareEmitter = Instance.new("ParticleEmitter")
	flareEmitter.Name = "PalmMuzzleFlare"
	flareEmitter.Texture = VFXAssets.Textures.Ptc_MuzzleFlareSpikes or VFXAssets.Textures.Ptc_ImpactStarBurst
	flareEmitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, coreColor),
		ColorSequenceKeypoint.new(0.45, jacketColor),
		ColorSequenceKeypoint.new(1, deepRimColor),
	})
	flareEmitter.LightEmission = math.min(0.80, MAX_LIGHT_EMISSION)
	flareEmitter.Brightness = 3.8
	flareEmitter.LightInfluence = 0
	flareEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, math.max(1.6, coreR * 2.2)),
		NumberSequenceKeypoint.new(0.55, math.max(1.1, coreR * 1.4)),
		NumberSequenceKeypoint.new(1, 0),
	})
	flareEmitter.Speed = NumberRange.new(6, 16)
	flareEmitter.Lifetime = NumberRange.new(0.14, 0.24)
	flareEmitter.SpreadAngle = Vector2.new(25, 25)
	flareEmitter.RotSpeed = NumberRange.new(-360, 360)
	flareEmitter.Rotation = NumberRange.new(0, 360)
	flareEmitter.EmissionDirection = Enum.NormalId.Front
	flareEmitter.Rate = 24
	flareEmitter.Parent = palmCore
	flareEmitter:Emit(8)

	local throatMid = (initThroat + initCylStart) * 0.5
	local throatLen = math.max(0.8, (initCylStart - initThroat).Magnitude)
	local throatCone = VFXToolkit.SpawnVFXMesh(
		beamFolder,
		"Mesh_WindCone",
		Vector3.new(jacketR * 2.05, jacketR * 2.05, throatLen),
		CFrame.lookAt(throatMid, throatMid - initDir),
		jacketColor,
		Enum.Material.ForceField,
		0.14
	)
	local throatHL = Instance.new("Highlight")
	throatHL.DepthMode = Enum.HighlightDepthMode.Occluded
	throatHL.FillColor = jacketColor
	throatHL.FillTransparency = math.max(0.90, MIN_HIGHLIGHT_FILL_TRANSPARENCY)
	throatHL.OutlineColor = deepRimColor:Lerp(jacketColor, 0.5)
	throatHL.OutlineTransparency = 0.06
	throatHL.Parent = throatCone

	local recoilPos = muzzlePos + initDir * 0.90
	local recoilCone = VFXToolkit.SpawnVFXMesh(
		beamFolder,
		"Mesh_WindCone",
		Vector3.new(jacketR * 2.15, jacketR * 2.15, jacketR * 1.75),
		CFrame.lookAt(recoilPos, recoilPos + initDir),
		jacketColor,
		Enum.Material.ForceField,
		0.22
	)
	local shellTex = VFXAssets.Textures.FX_MeshEnergyShell
	applyMeshShellTexture(throatCone, shellTex)
	applyMeshShellTexture(recoilCone, shellTex)

	-- Layer 1: Inner #FFFFFF Neon high-intensity cylinder core (Transparency = 0)
	local CYL_Z_ROT = CFrame.Angles(0, math.pi * 0.5, 0)
	local slimCoreDia = math.max(0.55, coreR * 1.15)
	local midPlasmaDia = slimCoreDia * 1.45
	local outerSheathDia = math.max(slimCoreDia * 1.9, jacketR * 1.9)

	local innerTube = VFXToolkit.MakeSafePart(
		beamFolder,
		"BeamWhiteNeonCoreCyl",
		Enum.PartType.Cylinder,
		Vector3.new(initCylLen, slimCoreDia, slimCoreDia),
		initCylCF * CYL_Z_ROT,
		Color3.new(1, 1, 1),
		Enum.Material.Neon,
		0
	)

	-- Layer 2A: Middle primary-color Neon plasma cylinder (1.45x width)
	local midPlasmaCyl = VFXToolkit.MakeSafePart(
		beamFolder,
		"BeamMidPlasmaCyl",
		Enum.PartType.Cylinder,
		Vector3.new(initCylLen, midPlasmaDia, midPlasmaDia),
		initCylCF * CYL_Z_ROT,
		jacketColor,
		Enum.Material.Neon,
		0.32
	)

	-- Layer 2B: Translucent Sculpted Outer Aura Sheath (1.9x width, ForceField + FX_MeshEnergyShell)
	local outerTube = VFXToolkit.SpawnVFXMesh(
		beamFolder,
		"Mesh_EnergyTube",
		Vector3.new(outerSheathDia, outerSheathDia, initCylLen),
		initCylCF,
		jacketColor,
		Enum.Material.ForceField,
		0.14
	)
	applyMeshShellTexture(outerTube, shellTex)
	local hl = Instance.new("Highlight")
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.FillColor = jacketColor
	hl.FillTransparency = math.max(0.92, MIN_HIGHLIGHT_FILL_TRANSPARENCY)
	hl.OutlineColor = deepRimColor:Lerp(jacketColor, 0.5)
	hl.OutlineTransparency = 0.04
	hl.Parent = outerTube

	-- 8-ray 3D muzzle burst star at origin (alternating #FFFFFF core + primary Neon WedgePart rays)
	type MuzzleStarRay = {
		Part: WedgePart,
		Angle: number,
		LenMult: number,
		BaseWidth: number,
	}
	local muzzleStarRays: { MuzzleStarRay } = {}
	for rayIdx = 1, 8 do
		local rAng = ((rayIdx - 1) / 8) * math.pi * 2
		local isMajor = (rayIdx % 2 == 1)
		local rLen = math.max(2.0, jacketR * (if isMajor then 2.35 else 1.65))
		local rWidth = math.max(0.24, coreR * (if isMajor then 0.42 else 0.30))
		local rayPart = makeSafeWedge(
			beamFolder,
			"MuzzleBurstRay_" .. tostring(rayIdx),
			Vector3.new(rWidth, rLen, rWidth * 0.85),
			CFrame.lookAt(initThroat, initEnd) * CFrame.Angles(0, 0, rAng) * CFrame.Angles(math.rad(-14), 0, 0) * CFrame.new(0, rLen * 0.5, 0),
			if isMajor then Color3.new(1, 1, 1) else jacketColor,
			Enum.Material.Neon,
			if isMajor then 0.04 else 0.14
		)
		table.insert(muzzleStarRays, {
			Part = rayPart,
			Angle = rAng,
			LenMult = if isMajor then 2.35 else 1.65,
			BaseWidth = rWidth,
		})
	end

	-- Layer 2C: 4-Plane High-Speed Scrolling Plasma Stream (0, 45, 90, 135 deg) from throatStart -> safeEnd
	local anchorStart = VFXToolkit.MakeSafePart(
		beamFolder,
		"BeamStreamStart",
		Enum.PartType.Ball,
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.lookAt(initThroat, initEnd),
		jacketColor,
		Enum.Material.SmoothPlastic,
		1
	)
	local anchorEnd = VFXToolkit.MakeSafePart(
		beamFolder,
		"BeamStreamEnd",
		Enum.PartType.Ball,
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.lookAt(initEnd, initEnd + initDir),
		jacketColor,
		Enum.Material.SmoothPlastic,
		1
	)

	local streamTrans = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.0),
		NumberSequenceKeypoint.new(0.85, 0.0),
		NumberSequenceKeypoint.new(1, 0.22),
	})
	local streamColorSeq = ColorSequence.new({
		ColorSequenceKeypoint.new(0, coreColor),
		ColorSequenceKeypoint.new(0.35, jacketColor),
		ColorSequenceKeypoint.new(1, deepRimColor),
	})
	local flowBeams: { Beam } = {}
	for planeIdx, deg in ipairs({ 0, 45, 90, 135 }) do
		local rotCF = CFrame.Angles(0, 0, math.rad(deg))
		local a0 = Instance.new("Attachment")
		a0.CFrame = rotCF
		a0.Parent = anchorStart
		local a1 = Instance.new("Attachment")
		a1.CFrame = rotCF
		a1.Parent = anchorEnd

		local planeTex = if useDualCanonLayer
			then (if (planeIdx % 2 == 1) then defaultCanonFlow else VFXAssets.Textures.Beam_EnergyFlow)
			else (explicitFlow or defaultCanonFlow)

		local b = Instance.new("Beam")
		b.Name = "PlasmaStreamPlane_" .. tostring(planeIdx)
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Texture = planeTex
		b.TextureMode = Enum.TextureMode.Wrap
		b.TextureLength = 10
		b.TextureSpeed = 6.8
		b.Width0 = coreR * 1.25
		b.Width1 = jacketR * 2.35
		b.Segments = 10
		b.Brightness = 3.8
		b.LightEmission = math.min(0.78, MAX_LIGHT_EMISSION)
		b.LightInfluence = 0
		b.Color = streamColorSeq
		b.Transparency = streamTrans
		b.Parent = anchorStart
		table.insert(flowBeams, b)
	end

	-- Layer 4: True 3D External Double-Helix Coils (Ribbon Beams + volumetric 3D Neon segment bars)
	local helixHolder = VFXToolkit.MakeSafePart(
		beamFolder,
		"HelixWorldHolder",
		Enum.PartType.Block,
		Vector3.new(0.1, 0.1, 0.1),
		CFrame.identity,
		helixColor,
		Enum.Material.SmoothPlastic,
		1
	)
	local HELIX_NODES = 12
	local helixRadius = jacketR * 1.48
	local helixSegThick = math.clamp(jacketR * 0.16, 0.16, 0.48)
	local helixChains: { { Nodes: { Attachment }, Beams: { Beam }, SegParts: { Part } } } = {}
	for hIdx = 1, 2 do
		local phase = (hIdx - 1) * math.pi
		local nodes: { Attachment } = {}
		local hBeams: { Beam } = {}
		local segParts: { Part } = {}
		local nodePositions: { Vector3 } = table.create(HELIX_NODES)
		for nIdx = 1, HELIX_NODES do
			local frac = (nIdx - 1) / (HELIX_NODES - 1)
			local ang = nIdx * 1.05 + phase
			local baseP = initCylStart:Lerp(initEnd, frac)
			local offset = (initLook.RightVector * math.cos(ang) + initLook.UpVector * math.sin(ang)) * helixRadius
			local worldP = baseP + offset
			nodePositions[nIdx] = worldP
			local att = Instance.new("Attachment")
			att.Name = string.format("Helix%d_Node%d", hIdx, nIdx)
			att.WorldPosition = worldP
			att.Parent = helixHolder
			table.insert(nodes, att)
		end
		local isBrightHelix = (hIdx == 1)
		local helixWidth = jacketR * (if isBrightHelix then 0.62 else 0.58)
		local helixColSeq = if isBrightHelix
			then ColorSequence.new(helixColor, jacketColor)
			else ColorSequence.new(jacketColor, deepRimColor)
		local segCol = if isBrightHelix then Color3.new(1, 1, 1):Lerp(helixColor, 0.45) else jacketColor
		for segIdx = 1, HELIX_NODES - 1 do
			local hb = Instance.new("Beam")
			hb.Name = string.format("Helix%d_Seg%d", hIdx, segIdx)
			hb.Attachment0 = nodes[segIdx]
			hb.Attachment1 = nodes[segIdx + 1]
			hb.Texture = if isBrightHelix then spiralTex else galaxyTex
			hb.TextureMode = Enum.TextureMode.Wrap
			hb.TextureLength = 6
			hb.TextureSpeed = 6.2
			hb.Width0 = helixWidth
			hb.Width1 = helixWidth
			hb.FaceCamera = true
			hb.Segments = 3
			hb.Brightness = if isBrightHelix then 3.8 else 2.6
			hb.LightEmission = if isBrightHelix then math.min(0.80, MAX_LIGHT_EMISSION) else 0.28
			hb.LightInfluence = 0
			hb.Color = helixColSeq
			hb.Transparency = NumberSequence.new(0.04)
			hb.Parent = helixHolder
			table.insert(hBeams, hb)

			local pA = nodePositions[segIdx]
			local pB = nodePositions[segIdx + 1]
			local sVec = pB - pA
			local sLen = math.max(0.2, sVec.Magnitude)
			local sCF = if sVec.Magnitude > 0.02 then CFrame.lookAt((pA + pB) * 0.5, pB) else CFrame.new(pA)
			local segBar = VFXToolkit.MakeSafePart(
				beamFolder,
				string.format("Helix3DBar_%d_%d", hIdx, segIdx),
				Enum.PartType.Block,
				Vector3.new(helixSegThick, helixSegThick, sLen + helixSegThick * 0.45),
				sCF,
				segCol,
				Enum.Material.Neon,
				if isBrightHelix then 0.10 else 0.22
			)
			table.insert(segParts, segBar)
		end
		table.insert(helixChains, { Nodes = nodes, Beams = hBeams, SegParts = segParts })
	end

	-- Layer 5: 3 Live 3D Jagged Beam Lightning Chains (5 segments / 6 nodes each)
	local LIGHTNING_NODES = 6
	local lightningChains: { { Nodes: { Attachment }, Beams: { Beam } } } = {}
	local function updateLightningChains(cStart: Vector3, sEnd: Vector3, rVec: Vector3, uVec: Vector3)
		for cIdx, chain in ipairs(lightningChains) do
			local basePhase = cIdx * 2.1 + math.random() * 1.8
			for nIdx = 1, LIGHTNING_NODES do
				local frac = (nIdx - 1) / (LIGHTNING_NODES - 1)
				local p = cStart:Lerp(sEnd, frac)
				local radScale = if nIdx == 1 or nIdx == LIGHTNING_NODES
					then jacketR * 1.15
					else jacketR * (1.25 + math.random() * 0.60)
				local a = basePhase + frac * 6.5 + (math.random() - 0.5) * 1.6
				chain.Nodes[nIdx].WorldPosition = p + (rVec * math.cos(a) + uVec * math.sin(a)) * radScale
			end
		end
	end
	for cIdx = 1, 3 do
		local nodes: { Attachment } = {}
		local lBeams: { Beam } = {}
		for nIdx = 1, LIGHTNING_NODES do
			local att = Instance.new("Attachment")
			att.Name = string.format("Bolt%d_Node%d", cIdx, nIdx)
			att.Parent = helixHolder
			table.insert(nodes, att)
		end
		for segIdx = 1, LIGHTNING_NODES - 1 do
			local lb = Instance.new("Beam")
			lb.Name = string.format("Bolt%d_Seg%d", cIdx, segIdx)
			lb.Attachment0 = nodes[segIdx]
			lb.Attachment1 = nodes[segIdx + 1]
			lb.Texture = VFXAssets.Textures.Beam_LightningJagged
			lb.TextureMode = Enum.TextureMode.Stretch
			lb.TextureLength = 1
			lb.Width0 = math.max(0.50, jacketR * 0.34)
			lb.Width1 = math.max(0.30, jacketR * 0.18)
			lb.FaceCamera = true
			lb.Segments = 4
			lb.Brightness = 4.0
			lb.LightEmission = math.min(0.82, MAX_LIGHT_EMISSION)
			lb.LightInfluence = 0
			lb.Color = ColorSequence.new(coreColor, lightningColor)
			lb.Transparency = NumberSequence.new(0.05)
			lb.Parent = helixHolder
			table.insert(lBeams, lb)
		end
		table.insert(lightningChains, { Nodes = nodes, Beams = lBeams })
	end
	updateLightningChains(initCylStart, initEnd, initLook.RightVector, initLook.UpVector)

	-- Layer 6: Impact Grind Zone at safeEnd
	local grindAnchor: Part? = nil
	local grindCone: BasePart? = nil
	local grindEmitters: { ParticleEmitter } = {}
	if withImpactGrind then
		local gAnchor = VFXToolkit.MakeSafePart(
			beamFolder,
			"ImpactGrindAnchor",
			Enum.PartType.Ball,
			Vector3.new(0.25, 0.25, 0.25),
			CFrame.lookAt(initEnd, initEnd - initDir),
			jacketColor,
			Enum.Material.SmoothPlastic,
			1
		)
		grindAnchor = gAnchor

		local gConePos = initEnd - initDir * (jacketR * 0.55)
		grindCone = VFXToolkit.SpawnVFXMesh(
			beamFolder,
			"Mesh_WindCone",
			Vector3.new(jacketR * 2.7, jacketR * 2.7, jacketR * 2.1),
			CFrame.lookAt(gConePos, gConePos - initDir),
			jacketColor,
			Enum.Material.ForceField,
			0.16
		)
		if grindCone then
			applyMeshShellTexture(grindCone, shellTex)
		end

		local sparkEm = Instance.new("ParticleEmitter")
		sparkEm.Name = "GrindSparkSpray"
		sparkEm.Texture = VFXAssets.Textures.Ptc_SparkStreak
		sparkEm.Color = ColorSequence.new(coreColor, jacketColor)
		sparkEm.LightEmission = math.min(0.78, MAX_LIGHT_EMISSION)
		sparkEm.Brightness = 3.8
		sparkEm.LightInfluence = 0
		sparkEm.Size = NumberSequence.new(jacketR * 0.45, 0)
		sparkEm.Speed = NumberRange.new(28, 56)
		sparkEm.Lifetime = NumberRange.new(0.18, 0.34)
		sparkEm.SpreadAngle = Vector2.new(85, 85)
		sparkEm.Orientation = Enum.ParticleOrientation.VelocityParallel
		sparkEm.EmissionDirection = Enum.NormalId.Front
		sparkEm.Rate = 32
		sparkEm.Parent = gAnchor
		sparkEm:Emit(10)
		table.insert(grindEmitters, sparkEm)

		local smokeEm = Instance.new("ParticleEmitter")
		smokeEm.Name = "GrindSmokePlume"
		smokeEm.Texture = VFXAssets.Textures.Ptc_AnimeSmokeCloud
		smokeEm.Color = ColorSequence.new(deepRimColor:Lerp(Color3.fromRGB(60, 72, 95), 0.5), Color3.fromRGB(28, 32, 44))
		smokeEm.LightEmission = 0.08
		smokeEm.Brightness = 1.15
		smokeEm.LightInfluence = 0
		smokeEm.Size = NumberSequence.new(jacketR * 0.9, jacketR * 2.4)
		smokeEm.Speed = NumberRange.new(10, 22)
		smokeEm.Lifetime = NumberRange.new(0.32, 0.58)
		smokeEm.SpreadAngle = Vector2.new(95, 95)
		smokeEm.EmissionDirection = Enum.NormalId.Front
		smokeEm.Rate = 18
		smokeEm.Parent = gAnchor
		smokeEm:Emit(6)
		table.insert(grindEmitters, smokeEm)

		local flashEm = Instance.new("ParticleEmitter")
		flashEm.Name = "GrindImpactFlash"
		flashEm.Texture = VFXAssets.Textures.Ptc_ImpactStarBurst
		flashEm.Color = ColorSequence.new(coreColor, jacketColor)
		flashEm.LightEmission = math.min(0.78, MAX_LIGHT_EMISSION)
		flashEm.Brightness = 3.8
		flashEm.LightInfluence = 0
		flashEm.Size = NumberSequence.new(jacketR * 1.4, 0)
		flashEm.Speed = NumberRange.new(4, 14)
		flashEm.Lifetime = NumberRange.new(0.14, 0.24)
		flashEm.SpreadAngle = Vector2.new(180, 180)
		flashEm.Rate = 14
		flashEm.Parent = gAnchor
		flashEm:Emit(4)
		table.insert(grindEmitters, flashEm)
	end

	-- Gentle beam illumination (Brightness <= 1.65, Shadows = false)
	local lights: { PointLight } = {}
	for _, frac in ipairs({ 0.15, 0.5, 0.85 }) do
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(0, 0, (frac - 0.5) * initCylLen)
		att.Parent = outerTube
		table.insert(lights, makeSafeLight(att, jacketColor, opts.LightRange or 22, opts.LightBrightness or 1.25))
	end

	local nextRingClock = 0
	local nextLightningClock = 0
	local nextTrenchClock = 0
	local ringColorToggle = false
	local destroyed = false

	local function spawnTravelShockRing(tPos: Vector3, ePos: Vector3, dirUnit: Vector3)
		local span = (ePos - tPos).Magnitude
		if not beamFolder.Parent or span < 3 then
			return
		end
		ringColorToggle = not ringColorToggle
		local ringCol = if ringColorToggle then jacketColor else deepRimColor
		local ringStart = CFrame.lookAt(tPos + dirUnit * 0.8, tPos + dirUnit * 8) * CFrame.Angles(math.rad(90), 0, 0)
		local ringEnd = CFrame.lookAt(ePos, ePos + dirUnit) * CFrame.Angles(math.rad(90), 0, 0)
		local startDia = jacketR * 1.5
		local endDia = jacketR * 3.1
		local tTime = math.max(0.07, span / 130)
		local rMesh = VFXToolkit.SpawnVFXMesh(
			beamFolder,
			"Mesh_ShockRing",
			Vector3.new(startDia, 0.20, startDia),
			ringStart,
			ringCol,
			Enum.Material.Neon,
			0.08
		)
		TweenService:Create(rMesh, TweenInfo.new(tTime, Enum.EasingStyle.Linear, Enum.EasingDirection.Out), {
			CFrame = ringEnd,
			Size = Vector3.new(endDia, 0.16, endDia),
			Transparency = 1,
		}):Play()
		Debris:AddItem(rMesh, tTime + 0.05)

		-- Dual inner polygonal 3D shockwave ring sliding rapidly along the beam shaft
		local polyRing = buildProceduralMeshFallback(
			beamFolder,
			"Mesh_ShockRing",
			Vector3.new(startDia * 0.88, 0.22, startDia * 0.88),
			ringStart,
			if ringColorToggle then Color3.new(1, 1, 1) else jacketColor,
			Enum.Material.Neon,
			0.08
		)
		TweenService:Create(polyRing, TweenInfo.new(tTime, Enum.EasingStyle.Linear, Enum.EasingDirection.Out), {
			CFrame = ringEnd * CFrame.Angles(0, math.rad(45), 0),
			Size = Vector3.new(endDia * 0.94, 0.18, endDia * 0.94),
			Transparency = 1,
		}):Play()
		Debris:AddItem(polyRing, tTime + 0.05)

		-- Forward-travelling WindPressureRing & recoil ring oriented strictly perpendicular to beam axis
		local ringOrigin = tPos + dirUnit * 1.2
		local pressureRingTex = VFXAssets.Textures.Ptc_WindPressureRing or VFXAssets.Textures.Ptc_ShockRingSharp
		VFXToolkit.EmitSpriteBurst(beamFolder, ringOrigin, pressureRingTex, 1, {
			Name = "BeamTravelWindRing",
			Color = ColorSequence.new(coreColor, jacketColor),
			Size = NumberSequence.new(jacketR * 1.3, jacketR * 3.0),
			Speed = NumberRange.new(55, 72),
			Lifetime = NumberRange.new(math.min(0.28, tTime + 0.06), math.min(0.36, tTime + 0.10)),
			SpreadAngle = Vector2.new(3, 3),
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			LightEmission = 0.78,
			Brightness = 3.5,
			AnchorCFrame = CFrame.lookAt(ringOrigin, ringOrigin + dirUnit),
			EmissionDirection = Enum.NormalId.Front,
		})

		local recoilRingPos = tPos + dirUnit * 0.45
		VFXToolkit.EmitSpriteBurst(beamFolder, recoilRingPos, pressureRingTex, 1, {
			Name = "BeamRecoilWindRing",
			Color = ColorSequence.new(jacketColor, deepRimColor),
			Size = NumberSequence.new(jacketR * 1.1, jacketR * 3.6),
			Speed = NumberRange.new(10, 18),
			Lifetime = NumberRange.new(0.18, 0.25),
			SpreadAngle = Vector2.new(8, 8),
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			LightEmission = 0.76,
			Brightness = 3.4,
			AnchorCFrame = CFrame.lookAt(recoilRingPos, recoilRingPos - dirUnit),
			EmissionDirection = Enum.NormalId.Front,
		})
	end

	local function stampGroundTrenchSample(cStart: Vector3, sEnd: Vector3, dirUnit: Vector3)
		if not beamFolder.Parent then
			return
		end
		local frac = 0.22 + math.random() * 0.73
		local samplePos = cStart:Lerp(sEnd, frac)
		local floorY = VFXToolkit.ResolveFloorY(samplePos, floorResolver)
		local heightAbove = samplePos.Y - floorY
		if heightAbove < -2.0 or heightAbove > 14.0 then
			return
		end
		local groundP = Vector3.new(samplePos.X, floorY + 0.04, samplePos.Z)
		local beamYawDeg = math.deg(math.atan2(dirUnit.X, dirUnit.Z))
		local useTrench = math.random() < 0.65
		VFXToolkit.SpawnDecalPlate(
			beamFolder,
			if useTrench then "BeamGroundTrench" else "BeamGroundScorch",
			if useTrench then VFXAssets.Textures.Ground_LinearTrench else VFXAssets.Textures.Ground_ScorchMark,
			groundP,
			jacketR * 2.8,
			Color3.new(1, 1, 1),
			0.18,
			1.25,
			if useTrench then beamYawDeg else math.random(0, 360)
		)
		VFXToolkit.EmitSpriteBurst(beamFolder, groundP + Vector3.new(0, 0.35, 0), VFXAssets.Textures.Ptc_AnimeSmokeCloud, 3, {
			Name = "BeamTrenchDust",
			Color = ColorSequence.new(Color3.fromRGB(220, 224, 232), Color3.fromRGB(165, 170, 180)),
			Size = NumberSequence.new(jacketR * 0.55, jacketR * 1.45),
			Speed = NumberRange.new(8, 16),
			Lifetime = NumberRange.new(0.28, 0.48),
			SpreadAngle = Vector2.new(75, 75),
			LightEmission = 0.22,
		})
		-- 3D upturned WedgePart ground trench rocks flanking left and right edges of the beam
		local flatDir = Vector3.new(dirUnit.X, 0, dirUnit.Z)
		flatDir = if flatDir.Magnitude > 0.05 then flatDir.Unit else Vector3.new(0, 0, -1)
		local perpDir = Vector3.new(-flatDir.Z, 0, flatDir.X)
		for _, sideSign in ipairs({ -1, 1 }) do
			local lateralOff = perpDir * (sideSign * (jacketR * (0.95 + math.random() * 0.55)))
			local slabW = math.clamp(jacketR * (0.38 + math.random() * 0.18), 0.65, 2.2)
			local slabH = math.clamp(jacketR * (0.48 + math.random() * 0.22), 0.85, 2.6)
			local slabD = math.clamp(jacketR * (0.55 + math.random() * 0.25), 0.95, 3.0)
			local slabPos = Vector3.new(samplePos.X, floorY, samplePos.Z) + lateralOff
			local outLook = CFrame.lookAt(slabPos, slabPos + perpDir * sideSign)
			local startSlabCF = outLook * CFrame.new(0, -slabH * 0.35, 0) * CFrame.Angles(math.rad(-28), math.rad((math.random() - 0.5) * 20), 0)
			local raisedSlabCF = outLook * CFrame.new(0, slabH * 0.28, 0) * CFrame.Angles(math.rad(-34), math.rad((math.random() - 0.5) * 20), 0)
			local shade = math.random(56, 86)
			local trenchRock = makeSafeWedge(
				beamFolder,
				"BeamTrenchRock_" .. tostring(sideSign),
				Vector3.new(slabW, slabH, slabD),
				startSlabCF,
				Color3.fromRGB(shade, shade - 4, shade - 8),
				Enum.Material.Slate,
				0.04
			)
			TweenService:Create(trenchRock, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				CFrame = raisedSlabCF,
			}):Play()
			task.delay(0.72, function()
				if trenchRock.Parent then
					TweenService:Create(trenchRock, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						CFrame = startSlabCF,
						Transparency = 1,
					}):Play()
				end
			end)
			Debris:AddItem(trenchRock, 1.15)
		end

		local chunkCount = math.random(1, 2)
		for _ = 1, chunkCount do
			local sideSign = if math.random() < 0.5 then -1 else 1
			local perp = Vector3.new(-dirUnit.Z, 0, dirUnit.X)
			local kickDir = if perp.Magnitude > 0.05 then (perp.Unit * sideSign) else Vector3.new(1, 0, 0)
			local ang = math.atan2(kickDir.Z, kickDir.X) + (math.random() - 0.5) * 0.6
			local chunkSz = Vector3.new(0.55, 0.65, 0.50) * (0.65 + math.random() * 0.55)
			spawnParabolicRockArc(beamFolder, Vector3.new(samplePos.X, floorY, samplePos.Z), ang, jacketR * (1.4 + math.random() * 1.3), chunkSz, Color3.fromRGB(78, 72, 68))
		end
	end

	local handle: EnergyBeamHandle
	handle = {
		Root = beamFolder,
		Update = function(_self: EnergyBeamHandle, curMuzzle: Vector3, curEnd: Vector3, elapsed: number, _dt: number?)
			if destroyed or not beamFolder.Parent then
				return
			end
			local _, dUnit, sEnd, tStart, cStart, cLen, baseLook = computeBeamFrame(curMuzzle, curEnd)
			local cMid = (cStart + sEnd) * 0.5
			local cylCF = CFrame.lookAt(cMid, sEnd)
			local rVec = baseLook.RightVector
			local uVec = baseLook.UpVector

			local corePulse = 1 + math.sin(elapsed * 40) * 0.08
			local streamPulse = 1 + math.sin(elapsed * 44) * 0.09
			local jPulse = 1 + math.cos(elapsed * 32) * 0.07

			if palmCore.Parent then
				local pDia = palmCoreDia * corePulse
				palmCore.CFrame = CFrame.lookAt(tStart, sEnd)
				palmCore.Size = Vector3.new(pDia, pDia, pDia)
			end
			if throatCone.Parent then
				local tMid = (tStart + cStart) * 0.5
				local tLen = math.max(0.8, (cStart - tStart).Magnitude)
				throatCone.CFrame = CFrame.lookAt(tMid, tMid - dUnit) * CFrame.Angles(0, 0, elapsed * 14)
				throatCone.Size = Vector3.new(jacketR * 2.05 * jPulse, jacketR * 2.05 * jPulse, tLen)
			end
			if recoilCone.Parent then
				local rPos = curMuzzle + dUnit * 0.90
				local rScale = 1 + math.sin(elapsed * 26) * 0.12
				recoilCone.CFrame = CFrame.lookAt(rPos, rPos + dUnit) * CFrame.Angles(0, 0, -elapsed * 10)
				recoilCone.Size = Vector3.new(jacketR * 2.15 * rScale, jacketR * 2.15 * rScale, jacketR * 1.75)
			end
			if innerTube.Parent then
				local cDia = slimCoreDia * corePulse
				innerTube.CFrame = cylCF * CYL_Z_ROT
				innerTube.Size = Vector3.new(cLen, cDia, cDia)
			end
			if midPlasmaCyl.Parent then
				local mDia = midPlasmaDia * streamPulse
				midPlasmaCyl.CFrame = cylCF * CYL_Z_ROT
				midPlasmaCyl.Size = Vector3.new(cLen, mDia, mDia)
			end
			if outerTube.Parent then
				local jDia = outerSheathDia * jPulse
				outerTube.CFrame = cylCF
				outerTube.Size = Vector3.new(jDia, jDia, cLen)
			end
			local muzzleLookCF = CFrame.lookAt(tStart, sEnd)
			local starSpin = elapsed * 6.5
			for idx, ray in ipairs(muzzleStarRays) do
				if ray.Part.Parent then
					local rayPulse = 0.86 + 0.22 * math.sin(elapsed * 34 + idx * 0.8)
					local curLen = math.max(1.4, jacketR * ray.LenMult * rayPulse)
					local curW = ray.BaseWidth * (0.9 + 0.15 * corePulse)
					ray.Part.Size = Vector3.new(curW, curLen, curW * 0.85)
					ray.Part.CFrame = muzzleLookCF
						* CFrame.Angles(0, 0, ray.Angle + starSpin)
						* CFrame.Angles(math.rad(-14), 0, 0)
						* CFrame.new(0, curLen * 0.5, 0)
				end
			end
			if anchorStart.Parent then
				anchorStart.CFrame = CFrame.lookAt(tStart, sEnd) * CFrame.Angles(0, 0, elapsed * 3.5)
			end
			if anchorEnd.Parent then
				anchorEnd.CFrame = CFrame.lookAt(sEnd, sEnd + dUnit) * CFrame.Angles(0, 0, -elapsed * 3.5)
			end
			for _, b in ipairs(flowBeams) do
				if b.Parent then
					b.Width0 = coreR * 1.25 * streamPulse
					b.Width1 = jacketR * 2.35 * streamPulse
				end
			end

			-- Layer 4: Orbit 2 external double-helix coils (Beams + 3D Neon bars) strictly outside jacket
			for hIdx, chain in ipairs(helixChains) do
				local phase = (hIdx - 1) * math.pi
				local curPositions: { Vector3 } = table.create(HELIX_NODES)
				for nIdx, att in ipairs(chain.Nodes) do
					local frac = (nIdx - 1) / (HELIX_NODES - 1)
					local ang = nIdx * 1.05 - elapsed * 18.0 + phase
					local baseP = cStart:Lerp(sEnd, frac)
					local off = (rVec * math.cos(ang) + uVec * math.sin(ang)) * helixRadius
					local wPos = baseP + off
					curPositions[nIdx] = wPos
					if att.Parent then
						att.WorldPosition = wPos
					end
				end
				for segIdx, segBar in ipairs(chain.SegParts) do
					if segBar.Parent then
						local pA = curPositions[segIdx]
						local pB = curPositions[segIdx + 1]
						if pA and pB then
							local sVec = pB - pA
							local sLen = sVec.Magnitude
							if sLen > 0.02 then
								local tThick = helixSegThick * (0.9 + 0.14 * jPulse)
								segBar.Size = Vector3.new(tThick, tThick, sLen + tThick * 0.45)
								segBar.CFrame = CFrame.lookAt((pA + pB) * 0.5, pB)
							end
						end
					end
				end
			end

			-- Layer 5: Re-jitter 3D jagged lightning every 0.05s + launch pressure rings every RingInterval
			if elapsed >= nextLightningClock then
				nextLightningClock = elapsed + 0.05
				updateLightningChains(cStart, sEnd, rVec, uVec)
			end
			if elapsed >= nextRingClock then
				nextRingClock = elapsed + ringInterval
				spawnTravelShockRing(tStart, sEnd, dUnit)
			end

			-- Layer 6: Impact grind cone + continuous trench & parabolic debris
			if grindAnchor and grindAnchor.Parent then
				grindAnchor.CFrame = CFrame.lookAt(sEnd, sEnd - dUnit)
			end
			if grindCone and grindCone.Parent then
				local gPos = sEnd - dUnit * (jacketR * 0.55)
				grindCone.CFrame = CFrame.lookAt(gPos, gPos - dUnit) * CFrame.Angles(0, 0, -elapsed * 16)
				grindCone.Size = Vector3.new(jacketR * 2.7 * jPulse, jacketR * 2.7 * jPulse, jacketR * 2.1)
			end
			if withGroundTrench and elapsed >= nextTrenchClock then
				nextTrenchClock = elapsed + 0.15
				stampGroundTrenchSample(cStart, sEnd, dUnit)
			end
		end,
		Destroy = function(_self: EnergyBeamHandle, fadeSec: number?)
			if destroyed then
				return
			end
			destroyed = true
			local fDur = fadeSec or 0.24
			local ti = TweenInfo.new(fDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			if flareEmitter.Parent then
				flareEmitter.Enabled = false
			end
			for _, em in ipairs(grindEmitters) do
				if em.Parent then
					em.Enabled = false
				end
			end
			if innerTube.Parent then
				TweenService:Create(innerTube, ti, {
					Size = Vector3.new(innerTube.Size.X, 0.08, 0.08),
					Transparency = 1,
				}):Play()
			end
			if midPlasmaCyl.Parent then
				TweenService:Create(midPlasmaCyl, ti, {
					Size = Vector3.new(midPlasmaCyl.Size.X, 0.10, 0.10),
					Transparency = 1,
				}):Play()
			end
			if outerTube.Parent then
				TweenService:Create(outerTube, ti, {
					Size = Vector3.new(0.10, 0.10, outerTube.Size.Z),
					Transparency = 1,
				}):Play()
			end
			for _, ray in ipairs(muzzleStarRays) do
				if ray.Part.Parent then
					TweenService:Create(ray.Part, ti, {
						Size = Vector3.new(0.05, 0.15, 0.05),
						Transparency = 1,
					}):Play()
				end
			end
			if palmCore.Parent then
				TweenService:Create(palmCore, ti, {
					Size = Vector3.new(0.1, 0.1, 0.1),
					Transparency = 1,
				}):Play()
			end
			if throatCone.Parent then
				TweenService:Create(throatCone, ti, {
					Size = Vector3.new(0.2, 0.2, throatCone.Size.Z),
					Transparency = 1,
				}):Play()
			end
			if recoilCone.Parent then
				TweenService:Create(recoilCone, ti, {
					Size = Vector3.new(0.2, 0.2, 0.2),
					Transparency = 1,
				}):Play()
			end
			if grindCone and grindCone.Parent then
				TweenService:Create(grindCone, ti, {
					Size = Vector3.new(0.2, 0.2, 0.2),
					Transparency = 1,
				}):Play()
			end
			if hl.Parent then
				TweenService:Create(hl, ti, {
					FillTransparency = 1,
					OutlineTransparency = 1,
				}):Play()
			end
			if throatHL.Parent then
				TweenService:Create(throatHL, ti, {
					FillTransparency = 1,
					OutlineTransparency = 1,
				}):Play()
			end
			for _, pl in ipairs(lights) do
				if pl.Parent then
					TweenService:Create(pl, ti, { Brightness = 0 }):Play()
				end
			end
			for _, bm in ipairs(flowBeams) do
				if bm.Parent then
					bm.Enabled = false
				end
			end
			for _, chain in ipairs(helixChains) do
				for _, hb in ipairs(chain.Beams) do
					if hb.Parent then
						hb.Enabled = false
					end
				end
				for _, segBar in ipairs(chain.SegParts) do
					if segBar.Parent then
						TweenService:Create(segBar, ti, {
							Size = Vector3.new(0.04, 0.04, segBar.Size.Z),
							Transparency = 1,
						}):Play()
					end
				end
			end
			for _, chain in ipairs(lightningChains) do
				for _, lb in ipairs(chain.Beams) do
					if lb.Parent then
						lb.Enabled = false
					end
				end
			end
			Debris:AddItem(beamFolder, fDur + 0.65)
		end,
	}

	return handle
end

-- ============================================================================
-- TIERED CAMERA JUICE (CHARGE TREMOR / RELEASE FOV PUNCH / IMPACT HITSTOP)
-- ============================================================================
local activeJuiceConn: RBXScriptConnection? = nil
local activeJuiceEnd = 0
local activeJuiceDur = 0.01
local activeJuiceAmp = 0
local activeJuiceHitstopEnd = 0
local activeJuiceHitstopCF: CFrame? = nil
local activeJuiceBaseFov: number? = nil
local activeJuiceFovToken = 0

function VFXToolkit.CameraJuice(options: CameraJuiceOptions?)
	if not RunService:IsClient() then
		return
	end
	local opts = options or {} :: CameraJuiceOptions
	if opts.IsLocal == false then
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if opts.Epicenter and (cam.CFrame.Position - opts.Epicenter).Magnitude > 190 then
		return
	end

	local tier: CameraJuiceTier = opts.Tier or "Release"
	local intensity = math.clamp(opts.Intensity or 1.0, 0.25, 2.0)
	local now = os.clock()

	local amp: number
	local dur: number
	local fovDelta: number
	local hitstopSec = 0

	if tier == "Charge" then
		amp = math.min(0.14 * intensity, 0.22)
		dur = math.clamp(opts.Duration or 0.38, 0.12, 0.75)
		fovDelta = opts.FovPunch or (-2.6 * intensity)
	elseif tier == "Impact" then
		amp = math.min(0.30 * intensity, 0.36)
		dur = math.clamp(opts.Duration or 0.34, 0.14, 0.55)
		fovDelta = opts.FovPunch or (6.8 * intensity)
		hitstopSec = math.clamp(opts.HitstopSec or 0.055, 0.03, 0.085)
	else
		-- Release FOV punch
		amp = math.min(0.22 * intensity, 0.30)
		dur = math.clamp(opts.Duration or 0.28, 0.12, 0.50)
		fovDelta = opts.FovPunch or (7.5 * intensity)
	end

	if amp >= activeJuiceAmp or now >= activeJuiceEnd then
		activeJuiceAmp = amp
		activeJuiceDur = dur
		activeJuiceEnd = now + dur + hitstopSec
	end
	if hitstopSec > 0 then
		activeJuiceHitstopEnd = now + hitstopSec
		activeJuiceHitstopCF = cam.CFrame
	end

	if not activeJuiceConn or not activeJuiceConn.Connected then
		activeJuiceConn = RunService.RenderStepped:Connect(function()
			local curCam = Workspace.CurrentCamera
			local clk = os.clock()
			if not curCam or clk >= activeJuiceEnd then
				activeJuiceAmp = 0
				activeJuiceHitstopCF = nil
				if activeJuiceConn then
					activeJuiceConn:Disconnect()
					activeJuiceConn = nil
				end
				return
			end
			if clk < activeJuiceHitstopEnd and activeJuiceHitstopCF then
				curCam.CFrame = activeJuiceHitstopCF
				return
			end
			activeJuiceHitstopCF = nil
			local remain = clamp01((activeJuiceEnd - clk) / math.max(0.01, activeJuiceDur))
			local curAmp = activeJuiceAmp * (remain * remain)
			local ox = (math.random() * 2 - 1) * curAmp
			local oy = (math.random() * 2 - 1) * curAmp * 0.82
			local oz = (math.random() * 2 - 1) * curAmp * 0.32
			curCam.CFrame = curCam.CFrame * CFrame.new(ox, oy, oz) * CFrame.Angles(oy * 0.014, ox * 0.014, 0)
		end)
	end

	-- Smooth non-destructive FOV punch + guaranteed restore to original base FOV
	if math.abs(fovDelta) > 0.2 then
		if activeJuiceBaseFov == nil then
			activeJuiceBaseFov = cam.FieldOfView
		end
		local baseFov = activeJuiceBaseFov or 70
		activeJuiceFovToken += 1
		local myToken = activeJuiceFovToken
		local peakFov = math.clamp(baseFov + fovDelta, 48, 92)

		if tier == "Impact" and hitstopSec > 0 then
			local pinchFov = math.clamp(baseFov - 4.5 * intensity, 48, 88)
			TweenService:Create(cam, TweenInfo.new(hitstopSec, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				FieldOfView = pinchFov,
			}):Play()
			task.delay(hitstopSec, function()
				local c = Workspace.CurrentCamera
				if c and activeJuiceFovToken == myToken then
					TweenService:Create(c, TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						FieldOfView = peakFov,
					}):Play()
					task.delay(0.065, function()
						local c2 = Workspace.CurrentCamera
						if c2 and activeJuiceFovToken == myToken then
							local tw = TweenService:Create(c2, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
								FieldOfView = baseFov,
							})
							tw:Play()
							tw.Completed:Once(function()
								if activeJuiceFovToken == myToken then
									activeJuiceBaseFov = nil
								end
							end)
						end
					end)
				end
			end)
		else
			local punchIn = if tier == "Charge" then dur * 0.45 else 0.065
			local recoverOut = if tier == "Charge" then dur * 0.55 else 0.26
			TweenService:Create(cam, TweenInfo.new(punchIn, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				FieldOfView = peakFov,
			}):Play()
			task.delay(punchIn + 0.01, function()
				local c = Workspace.CurrentCamera
				if c and activeJuiceFovToken == myToken then
					local tw = TweenService:Create(c, TweenInfo.new(recoverOut, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						FieldOfView = baseFov,
					})
					tw:Play()
					tw.Completed:Once(function()
						if activeJuiceFovToken == myToken then
							activeJuiceBaseFov = nil
						end
					end)
				end
			end)
		end
	end
end

-- Aliases preserving backward & upgraded API names
VFXToolkit.CreateEnergyBeam = VFXToolkit.SpawnEnergyBeam3Layer
VFXToolkit.SpawnGroundImpact = VFXToolkit.SpawnCleanGroundImpact

return VFXToolkit
