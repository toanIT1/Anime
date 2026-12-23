--!strict

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)

local MineEventVisuals = {}

local LocalPlayer = Players.LocalPlayer
local activeCleanupFolder: Folder? = nil
local activeEventId = 0
local activeShakeAmp = 0
local activeShakeEnd = 0
local shakeConn: RBXScriptConnection? = nil
local activeCC: ColorCorrectionEffect? = nil
local statusBannerToastFn: ((string, string) -> ())? = nil
local sharedCamBound = false
local SHARED_CAM_BIND_NAME = "MineMoonSharedCutsceneCamera"
local preloadedMineAssets = false

local function preloadMineEventAssetsAsync()
	if preloadedMineAssets then
		return
	end
	preloadedMineAssets = true
	task.spawn(function()
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local folder = if assets then assets:FindFirstChild("MineEventAssets") else nil
		if not folder then
			return
		end
		pcall(function()
			ContentProvider:PreloadAsync(folder:GetDescendants())
		end)
	end)
end

local function stopSharedCutsceneCamera()
	if sharedCamBound then
		sharedCamBound = false
		pcall(function()
			RunService:UnbindFromRenderStep(SHARED_CAM_BIND_NAME)
		end)
	end
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = 70
		local char = LocalPlayer.Character
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if hum then
			cam.CameraSubject = hum
		end
	end
end

local function isLocalPlayerStillOnMars(): boolean
	local char = LocalPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not root then
		return false
	end
	local p = root.Position
	return p.X >= -1328 and p.X <= 1328
		and p.Z >= 10852 and p.Z <= 13152
		and p.Y >= -80 and p.Y <= 620
end

local function getVfxRoot(): Folder
	local existing = Workspace:FindFirstChild("ClientMineEventVFX")
	if existing and existing:IsA("Folder") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "ClientMineEventVFX"
	f.Parent = Workspace
	activeCleanupFolder = f
	return f
end

local function clearCurrentVfx()
	stopSharedCutsceneCamera()
	if activeCC and activeCC.Parent then
		activeCC:Destroy()
	end
	activeCC = nil
	activeShakeAmp = 0
	if activeCleanupFolder and activeCleanupFolder.Parent then
		activeCleanupFolder:ClearAllChildren()
	end
end

local function ensureShakeLoop()
	if shakeConn then
		return
	end
	shakeConn = RunService.RenderStepped:Connect(function()
		if sharedCamBound then
			return
		end
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local now = os.clock()
		if now < activeShakeEnd and activeShakeAmp > 0.02 then
			local remain = math.clamp((activeShakeEnd - now) / 1.4, 0, 1)
			local amp = activeShakeAmp * remain
			local ox = (math.random() * 2 - 1) * amp
			local oy = (math.random() * 2 - 1) * amp
			local oz = (math.random() * 2 - 1) * amp * 0.5
			cam.CFrame = cam.CFrame * CFrame.new(ox, oy, oz) * CFrame.Angles(oy * 0.004, ox * 0.004, 0)
		end
	end)
end

local function triggerCameraShake(amplitude: number, duration: number)
	ensureShakeLoop()
	activeShakeAmp = math.max(activeShakeAmp, amplitude)
	activeShakeEnd = math.max(activeShakeEnd, os.clock() + duration)
end

local function makeAnchoredInvisiblePart(name: string, size: Vector3, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function cloneAssetModel(assetName: string, scale: number, parent: Instance): (Model?, BasePart?)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = if assets then assets:FindFirstChild("MineEventAssets") else nil
	local tmpl = if folder then folder:FindFirstChild(assetName) else nil
	if not tmpl or not tmpl:IsA("Model") then
		return nil, nil
	end
	local clone = tmpl:Clone()
	clone:ScaleTo(math.max(0.05, clone:GetScale() * scale))
	local mainPart: BasePart? = nil
	for _, d in ipairs(clone:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
			d.Massless = true
			if not mainPart then
				mainPart = d
			end
		end
	end
	if mainPart then
		clone.PrimaryPart = mainPart
	end
	clone.Parent = parent
	return clone, mainPart
end

local function waitFrames(count: number)
	for _ = 1, count do
		RunService.RenderStepped:Wait()
	end
end

local function groundBelow(pos: Vector3, ignore: Instance?): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	if ignore then
		params.FilterDescendantsInstances = { ignore }
	end
	local hit = Workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -1600, 0), params)
	return if hit then hit.Position else pos
end

-- The moon visibly breaks apart instead of blinking out; chunks carry fiery arcs.
local function spawnMoonShatter(
	root: Folder,
	epicenter: Vector3,
	flightDir: Vector3,
	moonDiameter: number,
	isGround: boolean,
	eventId: number
)
	if activeEventId ~= eventId then
		return
	end
	local rng = Random.new()
	local radius = moonDiameter * 0.5
	for i = 1, 18 do
		local shard = Instance.new("Part")
		shard.Name = "MoonShard"
		shard.Shape = if i % 3 == 0 then Enum.PartType.Ball else Enum.PartType.Block
		shard.Material = if i % 4 == 0 then Enum.Material.Neon else Enum.Material.Slate
		shard.Color = if i % 4 == 0 then Color3.fromRGB(255, 178, 96) else Color3.fromRGB(208, 202, 192)
		shard.Anchored = false
		shard.CanCollide = false
		shard.CanQuery = false
		shard.CastShadow = false
		local s = moonDiameter * rng:NextNumber(0.08, 0.24)
		shard.Size = Vector3.new(s, s * rng:NextNumber(0.7, 1.3), s * rng:NextNumber(0.7, 1.3))
		local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.4, 1), rng:NextNumber(-1, 1)).Unit
		shard.CFrame = CFrame.new(epicenter + dir * radius * rng:NextNumber(0.1, 0.9))
			* CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6))
		shard.Parent = root

		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, shard.Size.Y * 0.4, 0)
		a0.Parent = shard
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -shard.Size.Y * 0.4, 0)
		a1.Parent = shard
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.Lifetime = 0.7
		trail.MinLength = 0.15
		trail.Color = ColorSequence.new(Color3.fromRGB(255, 214, 140), Color3.fromRGB(214, 64, 26))
		trail.WidthScale = NumberSequence.new(0.6, 0)
		trail.Transparency = NumberSequence.new(0.05, 1)
		trail.Parent = shard

		local kick = if isGround then 155 else 95
		local up = if isGround then 120 else 45
		shard.AssemblyLinearVelocity = dir * rng:NextNumber(kick * 0.55, kick)
			- flightDir * rng:NextNumber(20, 70)
			+ Vector3.new(0, rng:NextNumber(up * 0.4, up), 0)
		shard.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
		Debris:AddItem(shard, 3.2)
	end
end

-- Concentric neon shells: the macro fireball anchor, peeled back as it expands.
local function spawnBlastShell(
	root: Folder,
	pos: Vector3,
	from: number,
	to: number,
	color: Color3,
	transparency: number,
	life: number,
	yScale: number?
)
	local ys = yScale or 1
	local shell = Instance.new("Part")
	shell.Name = "BlastShell"
	shell.Shape = Enum.PartType.Ball
	shell.Material = Enum.Material.Neon
	shell.Color = color
	shell.Anchored = true
	shell.CanCollide = false
	shell.CanQuery = false
	shell.CastShadow = false
	shell.Transparency = transparency
	shell.Size = Vector3.new(from, from * ys, from)
	shell.CFrame = CFrame.new(pos)
	shell.Parent = root
	TweenService:Create(shell, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(to, to * ys, to),
		Transparency = 1,
	}):Play()
	Debris:AddItem(shell, life + 0.15)
end

local function runImpactFrameAndDome(
	root: Folder,
	epicenter: Vector3,
	outcome: string,
	moonDiameter: number,
	craterRadius: number,
	eventId: number,
	flightDir: Vector3?
)
	if activeEventId ~= eventId then
		return
	end

	local cam = Workspace.CurrentCamera
	local isNear = cam ~= nil and (cam.CFrame.Position - epicenter).Magnitude <= 1500
	local isGround = outcome ~= "Airburst"
	local dir = if flightDir and flightDir.Magnitude > 0.01 then flightDir.Unit else Vector3.yAxis
	-- Airbursts detonate in the air: the ground rings have to be fired at the floor under them.
	local groundPos = if isGround then epicenter else groundBelow(epicenter)

	-- Beat 3: Double-Inversion Impact Frame (conceals Moon swap + Crater spawn!)
	if isNear then
		if activeCC and activeCC.Parent then
			activeCC:Destroy()
		end
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "MineMoonImpactCC"
		cc.Parent = Lighting
		activeCC = cc

		-- 4f High-Key Lilac -> 4f Pitch-Black Inverted -> 10f Whiteout Snap
		cc.Saturation = -0.85
		cc.Contrast = 2.1
		cc.Brightness = 0.28
		cc.TintColor = Color3.fromRGB(246, 204, 251)
		waitFrames(4)
		if activeEventId ~= eventId then
			cc:Destroy()
			return
		end

		cc.Saturation = -1
		cc.Contrast = 3.6
		cc.Brightness = -0.22
		cc.TintColor = Color3.fromRGB(235, 220, 240)
		waitFrames(4)
		if activeEventId ~= eventId then
			cc:Destroy()
			return
		end

		cc.Saturation = 0
		cc.Contrast = 0
		cc.Brightness = 0.85
		cc.TintColor = Color3.new(1, 1, 1)

		task.delay(0.18, function()
			if cc.Parent then
				TweenService:Create(cc, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Brightness = 0,
					Contrast = 0,
					Saturation = 0,
					TintColor = Color3.new(1, 1, 1),
				}):Play()
				Debris:AddItem(cc, 0.6)
			end
		end)
	end

	triggerCameraShake(if isGround then 6.8 else 5.0, 1.9)

	-- The moon itself breaks apart: fiery shards peel off along the flight path before the dome swallows them.
	spawnMoonShatter(root, epicenter, dir, moonDiameter, isGround, eventId)

	-- Beat 4: Multi-Layer Volumetric Fireball + Mushroom Plume + Supersonic Multi-Ring Shockwaves (zero plastic balls)
	local lightHost = makeAnchoredInvisiblePart("ExplosionLightHost", Vector3.new(2, 2, 2), CFrame.new(epicenter + Vector3.new(0, 18, 0)), root)
	local flashLight = Instance.new("PointLight")
	flashLight.Color = Color3.fromRGB(255, 162, 58)
	flashLight.Brightness = 24
	flashLight.Range = if isGround then 660 else 540
	flashLight.Parent = lightHost
	TweenService:Create(flashLight, TweenInfo.new(2.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
		Range = 90,
	}):Play()

	-- Secondary detonation beat: the expanding fireball re-ignites, which reads as a far bigger blast.
	local secondHost = makeAnchoredInvisiblePart("ExplosionLightHost2", Vector3.new(2, 2, 2), CFrame.new(epicenter + Vector3.new(0, 30, 0)), root)
	local secondLight = Instance.new("PointLight")
	secondLight.Color = Color3.fromRGB(255, 206, 128)
	secondLight.Brightness = 0
	secondLight.Range = 420
	secondLight.Parent = secondHost
	task.delay(0.34, function()
		if activeEventId ~= eventId or not secondHost.Parent then
			return
		end
		secondLight.Brightness = 16
		TweenService:Create(secondLight, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Brightness = 0,
			Range = 120,
		}):Play()
	end)
	Debris:AddItem(secondHost, 2.0)

	-- Macro shells: white core -> molten body -> dark ember envelope. Ground impact = dome, airburst = flat pancake.
	local shellY = if isGround then 0.72 else 0.5
	spawnBlastShell(root, epicenter, moonDiameter * 0.3, moonDiameter * 1.9, Color3.fromRGB(255, 252, 236), 0.3, 0.22, shellY)
	spawnBlastShell(root, epicenter, moonDiameter * 0.45, moonDiameter * 2.6, Color3.fromRGB(255, 176, 68), 0.52, 0.55, shellY)
	spawnBlastShell(root, epicenter, moonDiameter * 0.55, moonDiameter * 3.2, Color3.fromRGB(178, 74, 30), 0.84, 0.9, shellY)

	local burstHost = makeAnchoredInvisiblePart("ExplosionBurstHost", Vector3.new(12, 12, 12), CFrame.new(epicenter), root)

	-- Split-second optical ignition flash particle (fades in 0.24s, never lingers as a ball)
	local glareFlash = Instance.new("ParticleEmitter")
	glareFlash.Texture = VFXAssets.Textures.Blast_1
	glareFlash.Color = ColorSequence.new(Color3.fromRGB(255, 252, 232), Color3.fromRGB(255, 168, 64))
	glareFlash.Size = NumberSequence.new(20, moonDiameter * 2.1)
	glareFlash.Transparency = NumberSequence.new(0.1, 1)
	glareFlash.Speed = NumberRange.new(0.05)
	glareFlash.Lifetime = NumberRange.new(0.3)
	glareFlash.LightEmission = 1
	glareFlash.LightInfluence = 0
	glareFlash.Brightness = 8
	glareFlash.Rate = 0
	glareFlash.Parent = burstHost
	glareFlash:Emit(3)

	-- Inner Volumetric Molten Fireball (rich billowing Smoke_1 fire core + mushroom glow)
	local fireBurst = Instance.new("ParticleEmitter")
	fireBurst.Texture = VFXAssets.Textures.Smoke_1
	fireBurst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 178)),
		ColorSequenceKeypoint.new(0.32, Color3.fromRGB(255, 112, 22)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(168, 36, 12)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(54, 18, 12)),
	})
	fireBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, moonDiameter * 0.34),
		NumberSequenceKeypoint.new(0.35, moonDiameter * 1.18),
		NumberSequenceKeypoint.new(1, moonDiameter * 1.62),
	})
	fireBurst.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.16),
		NumberSequenceKeypoint.new(0.55, 0.34),
		NumberSequenceKeypoint.new(1, 1),
	})
	fireBurst.Speed = NumberRange.new(62, 176)
	fireBurst.SpreadAngle = Vector2.new(180, 180)
	fireBurst.Drag = 1.9
	fireBurst.RotSpeed = NumberRange.new(-85, 85)
	fireBurst.Acceleration = Vector3.new(0, 30, 0)
	fireBurst.Lifetime = NumberRange.new(1.15, 2.05)
	fireBurst.LightEmission = 0.95
	fireBurst.LightInfluence = 0
	fireBurst.Brightness = 6.4
	fireBurst.Rate = 0
	fireBurst.Parent = burstHost
	fireBurst:Emit(96)

	-- Dark Volumetric Mushroom Ash & Soot Cloud (LE=0 for deep contrast & realism)
	local sootBurst = Instance.new("ParticleEmitter")
	sootBurst.Texture = VFXAssets.Textures.Smoke_1
	sootBurst.Color = ColorSequence.new(Color3.fromRGB(48, 34, 32), Color3.fromRGB(20, 16, 18))
	sootBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, moonDiameter * 0.42),
		NumberSequenceKeypoint.new(0.45, moonDiameter * 1.35),
		NumberSequenceKeypoint.new(1, moonDiameter * 2.05),
	})
	sootBurst.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.58, 0.44),
		NumberSequenceKeypoint.new(1, 1),
	})
	sootBurst.Speed = NumberRange.new(68, 190)
	sootBurst.SpreadAngle = Vector2.new(180, 180)
	sootBurst.Drag = 1.85
	sootBurst.RotSpeed = NumberRange.new(-50, 50)
	sootBurst.Acceleration = Vector3.new(0, 34, 0)
	sootBurst.Lifetime = NumberRange.new(2.2, 4.0)
	sootBurst.LightEmission = 0
	sootBurst.LightInfluence = 0.4
	sootBurst.ZOffset = -1.6
	sootBurst.Rate = 0
	sootBurst.Parent = burstHost
	sootBurst:Emit(124)

	-- Plume: a ground impact towers a mushroom column; an airburst pancakes outward and hammers a down-column to the floor.
	local plumeHost = makeAnchoredInvisiblePart("MushroomPlumeHost", Vector3.new(18, 8, 18), CFrame.new(epicenter), root)
	local groundHost = makeAnchoredInvisiblePart("GroundSurgeHost", Vector3.new(6, 6, 6), CFrame.new(groundPos), root)

	if isGround then
		local mushroomRise = Instance.new("ParticleEmitter")
		mushroomRise.Texture = VFXAssets.Textures.Smoke_1
		mushroomRise.EmissionDirection = Enum.NormalId.Top
		mushroomRise.SpreadAngle = Vector2.new(34, 34)
		mushroomRise.Speed = NumberRange.new(120, 230)
		mushroomRise.Drag = 1.6
		mushroomRise.RotSpeed = NumberRange.new(-48, 48)
		mushroomRise.Acceleration = Vector3.new(0, 26, 0)
		mushroomRise.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 148, 42)),
			ColorSequenceKeypoint.new(0.32, Color3.fromRGB(82, 42, 34)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(26, 22, 24)),
		})
		mushroomRise.Size = NumberSequence.new(moonDiameter * 0.44, moonDiameter * 1.8)
		mushroomRise.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18),
			NumberSequenceKeypoint.new(0.65, 0.4),
			NumberSequenceKeypoint.new(1, 1),
		})
		mushroomRise.Lifetime = NumberRange.new(2.6, 4.2)
		mushroomRise.LightEmission = 0.28
		mushroomRise.LightInfluence = 0.45
		mushroomRise.Rate = 0
		mushroomRise.Parent = plumeHost
		mushroomRise:Emit(64)
	else
		local downColumn = Instance.new("ParticleEmitter")
		downColumn.Texture = VFXAssets.Textures.Smoke_1
		downColumn.EmissionDirection = Enum.NormalId.Bottom
		downColumn.SpreadAngle = Vector2.new(30, 30)
		downColumn.Speed = NumberRange.new(150, 265)
		downColumn.Drag = 1.5
		downColumn.RotSpeed = NumberRange.new(-55, 55)
		downColumn.Acceleration = Vector3.new(0, -30, 0)
		downColumn.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 150)),
			ColorSequenceKeypoint.new(0.3, Color3.fromRGB(255, 128, 40)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(34, 26, 26)),
		})
		downColumn.Size = NumberSequence.new(moonDiameter * 0.5, moonDiameter * 1.95)
		downColumn.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.16),
			NumberSequenceKeypoint.new(0.6, 0.38),
			NumberSequenceKeypoint.new(1, 1),
		})
		downColumn.Lifetime = NumberRange.new(1.9, 3.0)
		downColumn.LightEmission = 0.4
		downColumn.LightInfluence = 0.4
		downColumn.Rate = 0
		downColumn.Parent = plumeHost
		downColumn:Emit(56)

		-- Flat airburst pancake: the whole cloud is pressed into a horizontal disc.
		local pancake = Instance.new("ParticleEmitter")
		pancake.Texture = VFXAssets.Textures.Smoke_1
		pancake.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		pancake.EmissionDirection = Enum.NormalId.Top
		pancake.Speed = NumberRange.new(0.05)
		pancake.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 176, 88)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(96, 54, 44)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 26, 28)),
		})
		pancake.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, moonDiameter * 0.6),
			NumberSequenceKeypoint.new(0.55, moonDiameter * 2.6),
			NumberSequenceKeypoint.new(1, moonDiameter * 3.4),
		})
		pancake.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.28),
			NumberSequenceKeypoint.new(0.6, 0.5),
			NumberSequenceKeypoint.new(1, 1),
		})
		pancake.Lifetime = NumberRange.new(1.6)
		pancake.LightEmission = 0.2
		pancake.LightInfluence = 0.4
		pancake.Rate = 0
		pancake.Parent = plumeHost
		pancake:Emit(2)

		-- Broad mushroom cap blooming above the airburst point.
		local cap = Instance.new("ParticleEmitter")
		cap.Texture = VFXAssets.Textures.Smoke_1
		cap.EmissionDirection = Enum.NormalId.Top
		cap.SpreadAngle = Vector2.new(72, 72)
		cap.Speed = NumberRange.new(45, 115)
		cap.Drag = 1.7
		cap.Color = ColorSequence.new(Color3.fromRGB(70, 46, 40), Color3.fromRGB(24, 20, 22))
		cap.Size = NumberSequence.new(moonDiameter * 0.6, moonDiameter * 2.2)
		cap.Transparency = NumberSequence.new(0.24, 1)
		cap.Lifetime = NumberRange.new(2.4, 3.6)
		cap.LightEmission = 0
		cap.LightInfluence = 0.45
		cap.Rate = 0
		cap.Parent = plumeHost
		cap:Emit(34)
	end

	-- Supersonic Radial Wind Shear + Sweeping Valley Ground Dust Surge
	local windStreaks = Instance.new("ParticleEmitter")
	windStreaks.Texture = VFXAssets.Textures.Line_1
	windStreaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	windStreaks.Color = ColorSequence.new(Color3.fromRGB(255, 248, 212), Color3.fromRGB(255, 138, 48))
	windStreaks.Size = NumberSequence.new(14, 1.5)
	windStreaks.Squash = NumberSequence.new(-2.8)
	windStreaks.Speed = NumberRange.new(280, 520)
	windStreaks.SpreadAngle = Vector2.new(180, 180)
	windStreaks.Drag = 2.6
	windStreaks.Lifetime = NumberRange.new(0.55, 1.15)
	windStreaks.LightEmission = 1
	windStreaks.LightInfluence = 0
	windStreaks.Brightness = 6
	windStreaks.Rate = 0
	windStreaks.Parent = burstHost
	windStreaks:Emit(120)

	local dustWall = Instance.new("ParticleEmitter")
	dustWall.Texture = VFXAssets.Textures.Smoke_1
	dustWall.EmissionDirection = Enum.NormalId.Top
	dustWall.SpreadAngle = Vector2.new(88, 88)
	dustWall.Speed = NumberRange.new(135, 300)
	dustWall.Drag = 1.55
	dustWall.Color = ColorSequence.new(Color3.fromRGB(168, 112, 82), Color3.fromRGB(92, 64, 52))
	dustWall.Size = NumberSequence.new(moonDiameter * 0.32, moonDiameter * 1.15)
	dustWall.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28),
		NumberSequenceKeypoint.new(0.6, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	dustWall.Lifetime = NumberRange.new(1.8, 3.2)
	dustWall.LightEmission = 0
	dustWall.LightInfluence = 0.5
	dustWall.Rate = 0
	dustWall.Parent = groundHost
	dustWall:Emit(94)

	-- Multi-Ring 3D & Valley-Sweeping Supersonic Shockwaves (16-segment Beam Rings)
	local function spawnExpandingShockwaveRing(tiltCF: CFrame, maxR: number, duration: number, startW: number, endW: number, c0: Color3, c1: Color3, delaySec: number)
		task.delay(delaySec, function()
			if activeEventId ~= eventId then
				return
			end
			local ringHost = makeAnchoredInvisiblePart("ShockwaveRingHost", Vector3.new(2, 2, 2), CFrame.new(groundPos) * tiltCF, root)
			local segCount = 28
			local atts: { Attachment } = {}
			for s = 1, segCount do
				local a = Instance.new("Attachment")
				a.Parent = ringHost
				table.insert(atts, a)
			end
			local beams: { Beam } = {}
			for s = 1, segCount do
				local b = Instance.new("Beam")
				b.Attachment0 = atts[s]
				b.Attachment1 = atts[if s == segCount then 1 else s + 1]
				b.FaceCamera = true
				b.Texture = VFXAssets.Textures.Wave_1
				b.TextureMode = Enum.TextureMode.Stretch
				b.LightEmission = 1
				b.LightInfluence = 0
				b.Color = ColorSequence.new(c0, c1)
				b.Width0 = startW
				b.Width1 = startW
				b.Parent = ringHost
				table.insert(beams, b)
			end

			local t0 = os.clock()
			local rConn: RBXScriptConnection
			rConn = RunService.RenderStepped:Connect(function()
				if activeEventId ~= eventId or not ringHost.Parent then
					rConn:Disconnect()
					return
				end
				local p = math.clamp((os.clock() - t0) / duration, 0, 1)
				local eased = 1 - (1 - p) ^ 2.6
				local r = 14 + (maxR - 14) * eased
				local curW = startW + (endW - startW) * p
				local curTr = 0.08 + 0.92 * (p ^ 1.5)

				for s = 1, segCount do
					local ang = (s - 1) * (math.pi * 2 / segCount)
					atts[s].Position = Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r)
				end
				local trSeq = NumberSequence.new(curTr)
				for _, b in ipairs(beams) do
					b.Width0 = curW
					b.Width1 = curW
					b.Transparency = trSeq
				end
				if p >= 1 then
					rConn:Disconnect()
					ringHost:Destroy()
				end
			end)
		end)
	end

	-- Primary sweeping ground shockwave across the Mars valley + double condensation waves + 3D sky wave
	local shockMaxR = if isGround then 820 else 660
	local skyLift = epicenter.Y - groundPos.Y
	local skyTiltA = CFrame.new(0, skyLift * 0.72, 0) * CFrame.Angles(math.rad(34), math.rad(18), 0)
	local skyTiltB = CFrame.new(0, skyLift * 0.55, 0) * CFrame.Angles(math.rad(-28), math.rad(55), 0)

	-- Ground plane: primary pressure front, condensation double wave, low skirt and a long delayed echo.
	spawnExpandingShockwaveRing(CFrame.identity, shockMaxR, 2.1, 52, 7, Color3.fromRGB(255, 252, 232), Color3.fromRGB(255, 198, 112), 0)
	spawnExpandingShockwaveRing(CFrame.identity, shockMaxR * 0.82, 1.75, 36, 5, Color3.fromRGB(255, 240, 190), Color3.fromRGB(255, 118, 36), 0.16)
	spawnExpandingShockwaveRing(CFrame.new(0, 14, 0), shockMaxR * 0.62, 1.45, 28, 4, Color3.fromRGB(255, 246, 216), Color3.fromRGB(255, 150, 58), 0.09)
	spawnExpandingShockwaveRing(CFrame.identity, shockMaxR * 1.18, 3.2, 46, 5, Color3.fromRGB(255, 226, 186), Color3.fromRGB(190, 96, 48), 0.5)

	-- 3D sky waves + a vertical curtain wall climbing through the valley.
	spawnExpandingShockwaveRing(skyTiltA, shockMaxR * 0.9, 1.95, 40, 4, Color3.fromRGB(255, 248, 224), Color3.fromRGB(255, 168, 72), 0.05)
	spawnExpandingShockwaveRing(skyTiltB, shockMaxR * 0.8, 1.75, 34, 4, Color3.fromRGB(255, 248, 224), Color3.fromRGB(255, 142, 52), 0.12)
	spawnExpandingShockwaveRing(CFrame.Angles(math.rad(90), 0, 0), shockMaxR * 0.58, 1.7, 30, 4, Color3.fromRGB(255, 250, 230), Color3.fromRGB(255, 132, 44), 0.2)

	-- Second detonation beat: fresh shell + ring punched out of the middle of the blast.
	task.delay(0.3, function()
		if activeEventId ~= eventId then
			return
		end
		spawnBlastShell(root, epicenter, moonDiameter * 0.5, moonDiameter * 2.4, Color3.fromRGB(255, 232, 190), 0.5, 0.35, shellY)
		spawnExpandingShockwaveRing(CFrame.identity, shockMaxR * 0.55, 1.35, 32, 4, Color3.fromRGB(255, 248, 214), Color3.fromRGB(255, 120, 40), 0)
	end)

	-- Rolling ground surge: a flat, ground-hugging pressure front that races out across the valley floor.
	local function emitGroundSurge(speedMin: number, speedMax: number, count: number, lifeMin: number, lifeMax: number)
		local surge = Instance.new("ParticleEmitter")
		surge.Texture = VFXAssets.Textures.Smoke_1
		surge.EmissionDirection = Enum.NormalId.Top
		surge.SpreadAngle = Vector2.new(180, 7)
		surge.Speed = NumberRange.new(speedMin, speedMax)
		surge.Drag = 1.25
		surge.Acceleration = Vector3.new(0, 26, 0)
		surge.RotSpeed = NumberRange.new(-22, 22)
		surge.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(196, 154, 122)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(132, 106, 90)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(86, 76, 72)),
		})
		surge.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, moonDiameter * 0.22),
			NumberSequenceKeypoint.new(0.5, moonDiameter * 0.62),
			NumberSequenceKeypoint.new(1, moonDiameter * 1.2),
		})
		surge.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.4),
			NumberSequenceKeypoint.new(0.55, 0.62),
			NumberSequenceKeypoint.new(1, 1),
		})
		surge.Lifetime = NumberRange.new(lifeMin, lifeMax)
		surge.LightEmission = 0
		surge.LightInfluence = 0.35
		surge.Rate = 0
		surge.Parent = groundHost
		surge:Emit(count)
	end
	emitGroundSurge(210, 430, 150, 1.5, 2.8)
	task.delay(0.28, function()
		if activeEventId == eventId then
			emitGroundSurge(300, 560, 110, 1.2, 2.2)
		end
	end)

	-- Ember fallout: burning debris keeps raining out of the cloud over the whole valley.
	local emberRain = Instance.new("ParticleEmitter")
	emberRain.Texture = VFXAssets.Textures.Star_1
	emberRain.Color = ColorSequence.new(Color3.fromRGB(255, 228, 158), Color3.fromRGB(255, 92, 26))
	emberRain.Size = NumberSequence.new(5.5, 0.8)
	emberRain.Speed = NumberRange.new(70, 170)
	emberRain.SpreadAngle = Vector2.new(180, 180)
	emberRain.Drag = 0.7
	emberRain.Acceleration = Vector3.new(0, -130, 0)
	emberRain.Lifetime = NumberRange.new(2.6, 4.6)
	emberRain.LightEmission = 1
	emberRain.LightInfluence = 0
	emberRain.Brightness = 3.5
	emberRain.Rate = 0
	emberRain.Parent = burstHost
	task.delay(0.35, function()
		if activeEventId == eventId then
			emberRain:Emit(150)
		end
	end)

	-- Crisp radial ground wave decals
	for i = 1, 4 do
		task.delay((i - 1) * 0.1, function()
			if not burstHost.Parent then
				return
			end
			local ring = Instance.new("ParticleEmitter")
			ring.Texture = VFXAssets.Textures.Wave_1
			ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			ring.EmissionDirection = Enum.NormalId.Top
			ring.Speed = NumberRange.new(0.05)
			ring.Lifetime = NumberRange.new(0.75 + i * 0.18)
			ring.LightEmission = 0.95
			ring.LightInfluence = 0
			ring.Brightness = 5
			ring.Color = ColorSequence.new(Color3.fromRGB(255, 242, 192), Color3.fromRGB(255, 112, 38))
			local endSize = if isGround then craterRadius * (4.6 + i * 1.1) else moonDiameter * (3.4 + i * 0.8)
			ring.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 18),
				NumberSequenceKeypoint.new(0.32, endSize * 0.72),
				NumberSequenceKeypoint.new(1, endSize),
			})
			ring.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.18),
				NumberSequenceKeypoint.new(1, 1),
			})
			ring.Rate = 0
			ring.Parent = groundHost
			ring:Emit(1)
		end)
	end

	-- Ballistic Trail-Anchored Basalt Debris Monoliths
	local monolithCount = if isGround then 28 else 16
	for _ = 1, monolithCount do
		local rock = Instance.new("Part")
		rock.Name = "ExplosionMonolith"
		rock.Material = Enum.Material.Basalt
		rock.Color = Color3.fromRGB(54, 42, 40)
		rock.Anchored = false
		rock.CanCollide = false
		rock.CanQuery = false
		rock.Size = Vector3.new(math.random(5, 11), math.random(6, 14), math.random(5, 11))
		local ang = math.random() * math.pi * 2
		local radial = Vector3.new(math.cos(ang), 0, math.sin(ang))
		rock.CFrame = CFrame.new(epicenter + radial * math.random(8, 28) + Vector3.new(0, 8, 0))
			* CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		rock.Parent = root

		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, rock.Size.Y * 0.4, 0)
		a0.Parent = rock
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -rock.Size.Y * 0.4, 0)
		a1.Parent = rock
		local tr = Instance.new("Trail")
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.LightEmission = 0.85
		tr.LightInfluence = 0
		tr.Lifetime = 0.55
		tr.MinLength = 0.1
		tr.Color = ColorSequence.new(Color3.fromRGB(255, 168, 64), Color3.fromRGB(80, 42, 34))
		tr.WidthScale = NumberSequence.new(0.35, 0)
		tr.Transparency = NumberSequence.new(0.15, 1)
		tr.Parent = rock

		rock.AssemblyLinearVelocity = radial * math.random(70, 190) + Vector3.new(0, math.random(110, 210), 0)
		rock.AssemblyAngularVelocity = Vector3.new(math.random(-6, 6), math.random(-6, 6), math.random(-6, 6))
		Debris:AddItem(rock, 3.0)
	end

	Debris:AddItem(lightHost, 2.4)
	Debris:AddItem(burstHost, 6.0)
	Debris:AddItem(plumeHost, 5.0)
	Debris:AddItem(groundHost, 5.0)
end

local function spawnBallisticMeteoriteTrajectories(root: Folder, meteorites: { any }, eventId: number, initialScatterElapsed: number?)
	local offsetElapsed = math.max(0, initialScatterElapsed or 0)
	for _, spec in ipairs(meteorites) do
		local flightDur: number = tonumber(spec.FlightDuration) or 5.5
		local nodeName: string = tostring(spec.NodeName or "")
		local activeFolder = Workspace:FindFirstChild("MineEventActive")
		local metsFolder = if activeFolder then activeFolder:FindFirstChild("Meteorites") else nil
		local alreadyOnServer = if metsFolder and nodeName ~= "" then metsFolder:FindFirstChild(nodeName) else nil

		if not alreadyOnServer then
		local metModel, mainPart = cloneAssetModel(spec.TemplateName, spec.Scale, root)
		if metModel and mainPart then
			local oreColor: Color3 = if typeof(spec.OreColor) == "Color3" then spec.OreColor else Color3.fromRGB(255, 148, 56)
			local startPos: Vector3 = spec.StartPos
			local landingPos: Vector3 = spec.LandingPos
			local finalCF: CFrame = if typeof(spec.FinalCFrame) == "CFrame" then spec.FinalCFrame else CFrame.new(landingPos)
			local finalPos = finalCF.Position
			local radius: number = tonumber(spec.HorizRadius) or 16

			local function waitAndSwapToServerNode()
				if nodeName == "" then
					Debris:AddItem(metModel, 1.5)
					return
				end
				local deadline = os.clock() + 16
				local swapConn: RBXScriptConnection
				swapConn = RunService.Heartbeat:Connect(function()
					if activeEventId ~= eventId or not metModel.Parent or os.clock() >= deadline then
						swapConn:Disconnect()
						if metModel.Parent then
							metModel:Destroy()
						end
						return
					end
					local act = Workspace:FindFirstChild("MineEventActive")
					local mf = if act then act:FindFirstChild("Meteorites") else nil
					if mf and mf:FindFirstChild(nodeName) then
						swapConn:Disconnect()
						-- Wait 1 render frame so the replicated server node renders before removing client proxy
						RunService.RenderStepped:Wait()
						if metModel.Parent then
							metModel:Destroy()
						end
					end
				end)
			end

			if offsetElapsed >= flightDur then
				metModel:PivotTo(finalCF)
				waitAndSwapToServerNode()
			else
			local distXZ = Vector2.new(finalPos.X - startPos.X, finalPos.Z - startPos.Z).Magnitude
			local arcHeight = math.clamp(distXZ * 0.34 + 35, 45, 160)

			-- Glowing shooting-star shell & trail during scatter flight
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(0, radius * 0.45, 0)
			a0.Parent = mainPart
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(0, -radius * 0.45, 0)
			a1.Parent = mainPart

			local tr = Instance.new("Trail")
			tr.Attachment0 = a0
			tr.Attachment1 = a1
			tr.LightEmission = 0.9
			tr.LightInfluence = 0
			tr.Lifetime = 1.25
			tr.MinLength = 0.1
			tr.Color = ColorSequence.new(Color3.fromRGB(255, 232, 152), oreColor)
			tr.WidthScale = NumberSequence.new(0.75, 0)
			tr.Transparency = NumberSequence.new(0.1, 1)
			tr.Parent = mainPart

			local fireEm = Instance.new("ParticleEmitter")
			fireEm.Texture = VFXAssets.Textures.Smoke_1
			fireEm.Color = ColorSequence.new(Color3.fromRGB(255, 178, 62), Color3.fromRGB(36, 24, 24))
			fireEm.Size = NumberSequence.new(radius * 0.45, radius * 0.85)
			fireEm.Transparency = NumberSequence.new(0.25, 1)
			fireEm.Speed = NumberRange.new(2, 8)
			fireEm.Rate = 34
			fireEm.Lifetime = NumberRange.new(0.7, 1.2)
			fireEm.LightEmission = 0.55
			fireEm.Parent = mainPart

			local spinAxis = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
			local startClock = os.clock() - offsetElapsed
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function()
				if activeEventId ~= eventId or not metModel.Parent then
					conn:Disconnect()
					return
				end
				local t = math.clamp((os.clock() - startClock) / flightDur, 0, 1)
				local pos = startPos:Lerp(finalPos, t) + Vector3.new(0, 4 * arcHeight * t * (1 - t), 0)
				local spinRot = CFrame.fromAxisAngle(spinAxis, t * 8.0)
				local settleRotAlpha = math.clamp((t - 0.72) / 0.28, 0, 1)
				local smoothRot = settleRotAlpha * settleRotAlpha * (3 - 2 * settleRotAlpha)
				local rotCF = spinRot:Lerp(finalCF.Rotation, smoothRot)
				metModel:PivotTo(CFrame.new(pos) * rotCF)

				if t >= 1 then
					conn:Disconnect()
					metModel:PivotTo(finalCF)
					fireEm.Enabled = false
					tr.Enabled = false

					-- Ground dust & impact ring on landing
					local impPart = makeAnchoredInvisiblePart("MetLandImp", Vector3.new(1, 1, 1), CFrame.new(landingPos + Vector3.new(0, 0.2, 0)), root)
					local ring = Instance.new("ParticleEmitter")
					ring.Texture = VFXAssets.Textures.Circle_1
					ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
					ring.EmissionDirection = Enum.NormalId.Top
					ring.Speed = NumberRange.new(0.02)
					ring.Lifetime = NumberRange.new(0.55)
					ring.LightEmission = 0.85
					ring.Brightness = 4
					ring.Color = ColorSequence.new(Color3.fromRGB(255, 224, 148), oreColor)
					ring.Size = NumberSequence.new(radius * 0.5, radius * 2.6)
					ring.Transparency = NumberSequence.new(0.15, 1)
					ring.Rate = 0
					ring.Parent = impPart
					ring:Emit(1)

					local dust = Instance.new("ParticleEmitter")
					dust.Texture = VFXAssets.Textures.Smoke_1
					dust.Color = ColorSequence.new(Color3.fromRGB(142, 92, 68), Color3.fromRGB(52, 36, 32))
					dust.Size = NumberSequence.new(radius * 0.3, radius * 0.9)
					dust.Transparency = NumberSequence.new(0.3, 1)
					dust.Speed = NumberRange.new(10, 26)
					dust.SpreadAngle = Vector2.new(80, 80)
					dust.Drag = 3.2
					dust.Lifetime = NumberRange.new(0.8, 1.4)
					dust.LightEmission = 0
					dust.Rate = 0
					dust.Parent = impPart
					dust:Emit(12)

					Debris:AddItem(impPart, 1.6)
					waitAndSwapToServerNode()
				end
			end)
			end
		end
		end
	end
end

local function startSharedCutsceneCamera(payload: any, eventId: number, initialElapsed: number)
	stopSharedCutsceneCamera()

	local startPos: Vector3 = payload.StartPos
	local targetPos: Vector3 = payload.TargetPos
	local groundY: number = tonumber(payload.GroundY) or targetPos.Y
	local fallDur: number = tonumber(payload.FallDuration) or 10.0
	local totalDur: number = tonumber(payload.TotalDuration) or 17.0
	local outcome: string = tostring(payload.Outcome or "GroundImpact")
	local camWatchPos: Vector3 = if typeof(payload.CamWatchPos) == "Vector3"
		then payload.CamWatchPos
		else Vector3.new(-390, groundY + 210, 11790)
	local camWidePos: Vector3 = if typeof(payload.CamWidePos) == "Vector3"
		then payload.CamWidePos
		else Vector3.new(-390, groundY + 270, 11710)

	local groundFocus = Vector3.new(targetPos.X, groundY + 14, targetPos.Z)
	local flightDir = (targetPos - startPos).Unit
	local moonDiamCam: number = tonumber(payload.MoonDiameter) or 122
	local camStartPos = camWatchPos + Vector3.new(0, 52, 0)
	local startClock = os.clock() - initialElapsed

	sharedCamBound = true
	RunService:BindToRenderStep(SHARED_CAM_BIND_NAME, Enum.RenderPriority.Camera.Value + 50, function()
		if activeEventId ~= eventId or not isLocalPlayerStillOnMars() then
			stopSharedCutsceneCamera()
			return
		end

		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end

		local elapsed = os.clock() - startClock
		if elapsed >= totalDur + 0.5 then
			stopSharedCutsceneCamera()
			return
		end

		cam.CameraType = Enum.CameraType.Scriptable

		local camPos: Vector3
		local lookPos: Vector3
		local fov: number

		if elapsed < fallDur then
			-- Act 1: 3/4 wide side-profile framing Moon + forward flame cone + long trailing smoke plume
			local a1 = math.clamp(elapsed / fallDur, 0, 1)
			local smoothA1 = a1 * a1 * (3 - 2 * a1)
			local eased = a1 ^ 1.35
			local moonPos = startPos:Lerp(targetPos, eased)
			camPos = camStartPos:Lerp(camWatchPos, smoothA1)
			local wakeOffset = -flightDir * (moonDiamCam * 1.45 * (1 - a1 * 0.55))
			local settleBias = math.clamp((a1 - 0.85) / 0.15, 0, 1) * 0.30
			lookPos = (moonPos + wakeOffset):Lerp(targetPos, settleBias)
			fov = 74 - 8 * a1
		elseif elapsed < fallDur + 2.8 then
			-- Act 2: Impact / Airburst explosion climax + FOV shockwave punch
			local post = elapsed - fallDur
			local a2 = math.clamp(post / 2.8, 0, 1)
			local smoothA2 = a2 * a2 * (3 - 2 * a2)
			camPos = camWatchPos:Lerp(camWidePos, smoothA2 * 0.65)
			lookPos = targetPos + Vector3.new(0, if outcome == "GroundImpact" then 28 else 0, 0)
			local punch = math.exp(-post * 1.9) * 22
			fov = 70 + punch
		else
			-- Act 3: Panoramic Mars valley sweep watching meteorites scatter & land
			local a3 = math.clamp((elapsed - (fallDur + 2.8)) / math.max(1, totalDur - (fallDur + 2.8)), 0, 1)
			local smoothA3 = a3 * a3 * (3 - 2 * a3)
			local baseFrom = camWatchPos:Lerp(camWidePos, 0.65)
			local rel = camWidePos - groundFocus
			local panYaw = math.rad(14 * smoothA3)
			local cosY, sinY = math.cos(panYaw), math.sin(panYaw)
			local pannedWide = groundFocus + Vector3.new(rel.X * cosY - rel.Z * sinY, rel.Y, rel.X * sinY + rel.Z * cosY)
			camPos = baseFrom:Lerp(pannedWide, math.min(1, smoothA3 * 1.4))
			lookPos = targetPos:Lerp(groundFocus, 0.85)
			fov = 70
		end

		local cf = CFrame.lookAt(camPos, lookPos)
		local now = os.clock()
		if now < activeShakeEnd and activeShakeAmp > 0.02 then
			local remain = math.clamp((activeShakeEnd - now) / 1.4, 0, 1)
			local amp = activeShakeAmp * remain
			local ox = (math.random() * 2 - 1) * amp
			local oy = (math.random() * 2 - 1) * amp
			cf = cf * CFrame.new(ox, oy, 0) * CFrame.Angles(oy * 0.004, ox * 0.004, 0)
		end

		cam.CFrame = cf
		cam.FieldOfView = fov
	end)
end

local function playMoonFallCutscene(payload: any, initialElapsed: number)
	clearCurrentVfx()
	preloadMineEventAssetsAsync()
	activeEventId = tonumber(payload.EventId) or (activeEventId + 1)
	local thisId = activeEventId
	local root = getVfxRoot()

	local startPos: Vector3 = payload.StartPos
	local targetPos: Vector3 = payload.TargetPos
	local fallDur: number = tonumber(payload.FallDuration) or 10.0
	local moonDiam: number = tonumber(payload.MoonDiameter) or 122
	local craterRadius: number = tonumber(payload.CraterRadius) or 75
	local outcome: string = tostring(payload.Outcome or "GroundImpact")

	-- Camera stays with the player; the cutscene only spawns VFX around it.

	if initialElapsed >= fallDur then
		if type(payload.Meteorites) == "table" then
			spawnBallisticMeteoriteTrajectories(root, payload.Meteorites, thisId, initialElapsed - fallDur)
		end
		return
	end

	local moonModel, moonMain = cloneAssetModel("Moon_Roblox", 1.0, root)
	if not moonModel or not moonMain then
		return
	end

	-- The asset ships at its native size; scale the rock to the diameter the server carved.
	local _, moonNative = moonModel:GetBoundingBox()
	local moonNativeDiameter = (moonNative.X + moonNative.Y + moonNative.Z) / 3
	if moonNativeDiameter > 1 then
		-- ScaleTo is absolute, so multiply the asset's own scale (native models are pre-scaled).
		moonModel:ScaleTo(math.max(0.05, moonModel:GetScale() * (moonDiam / moonNativeDiameter)))
	end

	local flightDir = (targetPos - startPos).Unit
	local moonRadius = moonDiam * 0.5
	local lookForwardRot = CFrame.lookAt(startPos, targetPos).Rotation

	-- Using lookForwardRot cleanly: Front = -Z (+flightDir forward), Back = +Z (-flightDir backward!)
	local reentryRig = makeAnchoredInvisiblePart("ReentrySheathRig", Vector3.new(2, 2, 2), CFrame.new(startPos) * lookForwardRot, root)
	local noseHost = makeAnchoredInvisiblePart("BowNoseHost", Vector3.new(4, 4, 4), CFrame.new(startPos) * lookForwardRot, root)
	local fireOriginHost = makeAnchoredInvisiblePart("FireOriginHost", Vector3.new(moonDiam * 0.48, moonDiam * 0.48, 4), CFrame.new(startPos) * lookForwardRot, root)
	local fireTailHost = makeAnchoredInvisiblePart("FireConeHost", Vector3.new(moonDiam * 0.92, moonDiam * 0.92, 4), CFrame.new(startPos) * lookForwardRot, root)
	local smokeHost = makeAnchoredInvisiblePart("TrailingSmokeHost", Vector3.new(moonDiam * 0.36, moonDiam * 0.36, 4), CFrame.new(startPos) * lookForwardRot, root)

	-- Nose-only intense thermal illumination (illuminates leading rocky craters molten gold-orange; rear rock stays dark)
	local noseLight = Instance.new("PointLight")
	noseLight.Color = Color3.fromRGB(255, 148, 36)
	noseLight.Brightness = 22.0
	noseLight.Range = moonDiam * 1.95
	noseLight.Parent = noseHost

	local rimHeatHost = makeAnchoredInvisiblePart("RimHeatLightHost", Vector3.new(2, 2, 2), CFrame.new(startPos) * lookForwardRot, root)
	local rimHeatLight = Instance.new("PointLight")
	rimHeatLight.Color = Color3.fromRGB(255, 214, 96)
	rimHeatLight.Brightness = 12.0
	rimHeatLight.Range = moonDiam * 1.35
	rimHeatLight.Parent = rimHeatHost

	-- Optional soft central fiery glow core inside the comet tail (zero hard rectangular stripes/planks)
	local coreTailRig = makeAnchoredInvisiblePart("CoreTailGlowRig", Vector3.new(2, 2, 2), CFrame.new(startPos) * lookForwardRot, root)
	local ctA0 = Instance.new("Attachment")
	ctA0.Position = Vector3.new(0, 0, moonRadius * 0.55)
	ctA0.Parent = coreTailRig
	local ctA1 = Instance.new("Attachment")
	ctA1.Position = Vector3.new(0, 0, moonRadius * 6.8)
	ctA1.Parent = coreTailRig
	local coreGlowBeam = Instance.new("Beam")
	coreGlowBeam.Attachment0 = ctA0
	coreGlowBeam.Attachment1 = ctA1
	coreGlowBeam.FaceCamera = true
	coreGlowBeam.Texture = VFXAssets.Textures.Blast_1
	coreGlowBeam.TextureMode = Enum.TextureMode.Stretch
	coreGlowBeam.LightEmission = 1
	coreGlowBeam.LightInfluence = 0
	coreGlowBeam.Width0 = moonDiam * 0.72
	coreGlowBeam.Width1 = moonDiam * 0.08
	coreGlowBeam.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 228, 128)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 108, 22)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(145, 28, 8)),
	})
	coreGlowBeam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.35, 0.58),
		NumberSequenceKeypoint.new(1, 1),
	})
	coreGlowBeam.Parent = coreTailRig

	-- Smooth volumetric flame shroud originating at leading nose center & flowing strictly BACKWARD (Back = -flightDir)
	local noseFlameWrap = Instance.new("ParticleEmitter")
	noseFlameWrap.Texture = VFXAssets.Textures.Smoke_1
	noseFlameWrap.EmissionDirection = Enum.NormalId.Back
	noseFlameWrap.SpreadAngle = Vector2.new(26, 26)
	noseFlameWrap.RotSpeed = NumberRange.new(-55, 55)
	noseFlameWrap.Speed = NumberRange.new(145, 195)
	noseFlameWrap.Drag = 0.35
	noseFlameWrap.Lifetime = NumberRange.new(1.05, 1.50)
	noseFlameWrap.LightEmission = 0.88
	noseFlameWrap.LightInfluence = 0
	noseFlameWrap.Brightness = 4.4
	noseFlameWrap.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 248, 192)),
		ColorSequenceKeypoint.new(0.28, Color3.fromRGB(255, 142, 28)),
		ColorSequenceKeypoint.new(0.70, Color3.fromRGB(235, 68, 14)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(115, 22, 8)),
	})
	noseFlameWrap.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, moonDiam * 0.42),
		NumberSequenceKeypoint.new(0.24, moonDiam * 0.98),
		NumberSequenceKeypoint.new(1, moonDiam * 0.14),
	})
	noseFlameWrap.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.42),
		NumberSequenceKeypoint.new(0.22, 0.28),
		NumberSequenceKeypoint.new(0.72, 0.46),
		NumberSequenceKeypoint.new(1, 1),
	})
	noseFlameWrap.Rate = 185
	noseFlameWrap.Parent = fireOriginHost

	-- Dense tapering fiery comet tail core flowing straight backward into pointed apex (Back = -flightDir)
	local firePlume = Instance.new("ParticleEmitter")
	firePlume.Texture = VFXAssets.Textures.Smoke_1
	firePlume.Shape = Enum.ParticleEmitterShape.Disc
	firePlume.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	firePlume.ShapePartial = 0.72
	firePlume.EmissionDirection = Enum.NormalId.Back
	firePlume.SpreadAngle = Vector2.new(4, 4)
	firePlume.RotSpeed = NumberRange.new(-45, 45)
	firePlume.Speed = NumberRange.new(205, 285)
	firePlume.Drag = 0.38
	firePlume.Lifetime = NumberRange.new(1.10, 1.65)
	firePlume.LightEmission = 0.90
	firePlume.LightInfluence = 0
	firePlume.Brightness = 4.6
	firePlume.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 234, 138)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 96, 18)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(142, 28, 10)),
	})
	firePlume.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, moonDiam * 0.72),
		NumberSequenceKeypoint.new(0.35, moonDiam * 0.44),
		NumberSequenceKeypoint.new(1, moonDiam * 0.08),
	})
	firePlume.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.34),
		NumberSequenceKeypoint.new(0.55, 0.46),
		NumberSequenceKeypoint.new(1, 1),
	})
	firePlume.Rate = 220
	firePlume.Parent = fireTailHost

	-- Volumetric billowing smoke plume originating strictly BEHIND the fire tail (z = +5.2R along -flightDir, Ref 3 & Ref 4)
	local sootWake = Instance.new("ParticleEmitter")
	sootWake.Texture = VFXAssets.Textures.Smoke_1
	sootWake.EmissionDirection = Enum.NormalId.Back
	sootWake.SpreadAngle = Vector2.new(10, 10)
	sootWake.RotSpeed = NumberRange.new(-35, 35)
	sootWake.Speed = NumberRange.new(165, 245)
	sootWake.Drag = 0.58
	sootWake.Lifetime = NumberRange.new(2.0, 3.4)
	sootWake.LightEmission = 0
	sootWake.LightInfluence = 0.45
	sootWake.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(132, 56, 28)),
		ColorSequenceKeypoint.new(0.22, Color3.fromRGB(48, 40, 42)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(78, 74, 80)),
	})
	sootWake.Size = NumberSequence.new(moonDiam * 0.36, moonDiam * 1.55)
	sootWake.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.76),
		NumberSequenceKeypoint.new(0.20, 0.36),
		NumberSequenceKeypoint.new(0.72, 0.54),
		NumberSequenceKeypoint.new(1, 1),
	})
	sootWake.ZOffset = -1.5
	sootWake.Rate = 145
	sootWake.Parent = smokeHost

	local sparkWake = Instance.new("ParticleEmitter")
	sparkWake.Texture = VFXAssets.Textures.Line_1
	sparkWake.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparkWake.EmissionDirection = Enum.NormalId.Back
	sparkWake.SpreadAngle = Vector2.new(14, 14)
	sparkWake.Speed = NumberRange.new(190, 290)
	sparkWake.Drag = 1.6
	sparkWake.Squash = NumberSequence.new(-2.4)
	sparkWake.Lifetime = NumberRange.new(0.45, 0.90)
	sparkWake.LightEmission = 1
	sparkWake.LightInfluence = 0
	sparkWake.Brightness = 5.5
	sparkWake.Color = ColorSequence.new(Color3.fromRGB(255, 224, 132), Color3.fromRGB(255, 92, 24))
	sparkWake.Size = NumberSequence.new(4.2, 1.0)
	sparkWake.Rate = 65
	sparkWake.Parent = smokeHost

	local startClock = os.clock() - initialElapsed
	local fallConn: RBXScriptConnection
	fallConn = RunService.RenderStepped:Connect(function()
		if activeEventId ~= thisId or not moonModel.Parent then
			fallConn:Disconnect()
			return
		end

		local elapsed = os.clock() - startClock
		local alpha = math.clamp(elapsed / fallDur, 0, 1)
		local eased = alpha ^ 1.35
		local curPos = startPos:Lerp(targetPos, eased)

		local tumble = CFrame.Angles(elapsed * 0.65, elapsed * 0.95, elapsed * 0.35)
		moonModel:PivotTo(CFrame.new(curPos) * tumble)

		reentryRig.CFrame = CFrame.new(curPos) * lookForwardRot
		coreTailRig.CFrame = CFrame.new(curPos) * lookForwardRot
		noseHost.CFrame = CFrame.new(curPos + flightDir * (moonRadius * 1.12)) * lookForwardRot
		rimHeatHost.CFrame = CFrame.new(curPos + flightDir * (moonRadius * 0.88)) * lookForwardRot
		fireOriginHost.CFrame = CFrame.new(curPos + flightDir * (moonRadius * 0.96)) * lookForwardRot
		fireTailHost.CFrame = CFrame.new(curPos - flightDir * (moonRadius * 0.25)) * lookForwardRot
		smokeHost.CFrame = CFrame.new(curPos - flightDir * (moonRadius * 5.2)) * lookForwardRot

		noseLight.Brightness = 18.0 + 12.0 * alpha
		rimHeatLight.Brightness = 10.0 + 10.0 * alpha

		if alpha > 0.6 then
			triggerCameraShake(0.35 + (alpha - 0.6) * 1.6, 0.15)
		end

		if alpha >= 1 then
			fallConn:Disconnect()
			noseFlameWrap.Enabled = false
			firePlume.Enabled = false
			sootWake.Enabled = false
			sparkWake.Enabled = false
			noseLight.Enabled = false
			rimHeatLight.Enabled = false
			coreGlowBeam.Enabled = false
			moonModel:Destroy()
			reentryRig:Destroy()
			coreTailRig:Destroy()
			Debris:AddItem(noseHost, 1.0)
			Debris:AddItem(rimHeatHost, 0.5)
			Debris:AddItem(fireOriginHost, 2.0)
			Debris:AddItem(fireTailHost, 2.2)
			Debris:AddItem(smokeHost, 4.0)

			task.spawn(function()
				runImpactFrameAndDome(root, targetPos, outcome, moonDiam, craterRadius, thisId, flightDir)
			end)

			if type(payload.Meteorites) == "table" then
				spawnBallisticMeteoriteTrajectories(root, payload.Meteorites, thisId)
			end
		end
	end)
end

local function playMeteoriteBrokenVFX(payload: any)
	local root = getVfxRoot()
	local pos = payload.Position
	if typeof(pos) ~= "Vector3" then
		return
	end
	local col = if typeof(payload.OreColor) == "Color3" then payload.OreColor else Color3.fromRGB(255, 198, 72)
	local radius = tonumber(payload.HorizRadius) or 16

	local host = makeAnchoredInvisiblePart("MeteorBreakVFX", Vector3.new(4, 4, 4), CFrame.new(pos + Vector3.new(0, 2, 0)), root)
	local ring = Instance.new("ParticleEmitter")
	ring.Texture = VFXAssets.Textures.Circle_1
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.EmissionDirection = Enum.NormalId.Top
	ring.Speed = NumberRange.new(0.02)
	ring.Lifetime = NumberRange.new(0.45)
	ring.LightEmission = 0.9
	ring.Brightness = 5
	ring.Color = ColorSequence.new(Color3.new(1, 1, 1), col)
	ring.Size = NumberSequence.new(4, radius * 2.8)
	ring.Transparency = NumberSequence.new(0.1, 1)
	ring.Rate = 0
	ring.Parent = host
	ring:Emit(1)

	local shards = Instance.new("ParticleEmitter")
	shards.Texture = VFXAssets.Textures.Star_1
	shards.Color = ColorSequence.new(Color3.new(1, 1, 1), col)
	shards.Size = NumberSequence.new(1.8, 0.1)
	shards.Speed = NumberRange.new(22, 48)
	shards.SpreadAngle = Vector2.new(180, 180)
	shards.Drag = 3.5
	shards.Acceleration = Vector3.new(0, -24, 0)
	shards.Lifetime = NumberRange.new(0.5, 0.9)
	shards.LightEmission = 0.95
	shards.Brightness = 5
	shards.Rate = 0
	shards.Parent = host
	shards:Emit(24)

	Debris:AddItem(host, 1.4)
	if statusBannerToastFn and type(payload.OreName) == "string" then
		statusBannerToastFn(string.format("%s shattered! Bonus ores collected!", payload.OreName), "Success")
	end
end

function MineEventVisuals.SetToastCallback(fn: (string, string) -> ())
	statusBannerToastFn = fn
end

function MineEventVisuals.HandleServerEvent(payload: any)
	if type(payload) ~= "table" then
		return
	end
	local phase = payload.Phase
	if phase == "StartCutscene" then
		if statusBannerToastFn then
			statusBannerToastFn("MOON FALL INCOMING! Watch the sky — move freely!", "Info")
		end
		playMoonFallCutscene(payload, 0)
	elseif phase == "SyncState" then
		local elapsed = tonumber(payload.Elapsed) or 0
		local totalDur = tonumber(payload.TotalDuration) or 17.0
		if elapsed < totalDur then
			playMoonFallCutscene(payload, elapsed)
		end
	elseif phase == "UnlockZone" then
		stopSharedCutsceneCamera()
		if statusBannerToastFn then
			statusBannerToastFn("Meteorites landed! Approach meteorites so your Squad mines them!", "Success")
		end
	elseif phase == "MeteoriteBroken" then
		playMeteoriteBrokenVFX(payload)
	elseif phase == "AllCleared" then
		if statusBannerToastFn then
			local sec = tonumber(payload.RespawnSeconds) or 10
			statusBannerToastFn(string.format("All meteorites mined! Next Moon Fall in %ds!", sec), "Info")
		end
	end
end

return MineEventVisuals
