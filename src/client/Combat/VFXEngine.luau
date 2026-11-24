--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local VFXEngine = {}

local MAX_CULL_DISTANCE = 240
local currentVFXQuality = "High"
local cachedVFXFolder: Folder? = nil

local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TEX_SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local TEX_WHITE_CIRCLE = "rbxasset://textures/whiteCircle.png"

function VFXEngine.SetVFXQuality(quality: string)
	if quality == "Low" or quality == "Medium" or quality == "High" then
		currentVFXQuality = quality
	end
end

function VFXEngine.GetQualityScale(): number
	if currentVFXQuality == "Low" then
		return 0.35
	elseif currentVFXQuality == "Medium" then
		return 0.70
	end
	return 1.0
end

function VFXEngine.IsWithinCameraRange(worldPos: Vector3): boolean
	local cam = Workspace.CurrentCamera
	if not cam then
		return true
	end
	return (cam.CFrame.Position - worldPos).Magnitude <= MAX_CULL_DISTANCE
end

function VFXEngine.GetTempFolder(): Folder
	if cachedVFXFolder and cachedVFXFolder.Parent == Workspace then
		return cachedVFXFolder
	end
	local existing = Workspace:FindFirstChild("VFX_Temp")
	if existing and existing:IsA("Folder") then
		cachedVFXFolder = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "VFX_Temp"
	folder.Parent = Workspace
	cachedVFXFolder = folder
	return folder
end

local function makeVFXPart(
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	shape: Enum.PartType?,
	parent: Instance
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.Neon
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function makeVFXWedge(
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparency: number?,
	parent: Instance
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material or Enum.Material.Neon
	w.Transparency = transparency or 0
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.CastShadow = false
	w.Parent = parent
	return w
end

-- 1. SpawnCoreBeam: Dual-layer Cylinder laser/energy beam with glowing caps & shrink-out
function VFXEngine.SpawnCoreBeam(
	originPos: Vector3,
	targetPos: Vector3,
	innerWidth: number,
	outerWidth: number,
	coreColor: Color3,
	shellColor: Color3,
	duration: number
): Model?
	if not VFXEngine.IsWithinCameraRange(originPos) and not VFXEngine.IsWithinCameraRange(targetPos) then
		return nil
	end

	local folder = VFXEngine.GetTempFolder()
	local beamModel = Instance.new("Model")
	beamModel.Name = "VFX_CoreBeam"
	beamModel.Parent = folder

	local delta = targetPos - originPos
	local len = math.max(1.0, delta.Magnitude)
	local mid = (originPos + targetPos) * 0.5
	local lookCF = CFrame.lookAt(mid, targetPos)
	local cylCF = lookCF * CFrame.Angles(0, math.rad(90), 0)

	local innerCore = makeVFXPart(
		"InnerCore",
		Vector3.new(len, innerWidth, innerWidth),
		cylCF,
		coreColor,
		Enum.Material.Neon,
		0.02,
		Enum.PartType.Cylinder,
		beamModel
	)

	local outerShell = makeVFXPart(
		"OuterShell",
		Vector3.new(len + 0.4, outerWidth, outerWidth),
		cylCF,
		shellColor,
		Enum.Material.Neon,
		0.35,
		Enum.PartType.Cylinder,
		beamModel
	)

	local muzzleSphere = makeVFXPart(
		"MuzzleSphere",
		Vector3.new(outerWidth * 1.45, outerWidth * 1.45, outerWidth * 1.45),
		CFrame.new(originPos),
		coreColor,
		Enum.Material.Neon,
		0.08,
		Enum.PartType.Ball,
		beamModel
	)
	local muzzleAura = makeVFXPart(
		"MuzzleAura",
		Vector3.new(outerWidth * 2.05, outerWidth * 2.05, outerWidth * 2.05),
		CFrame.new(originPos),
		shellColor,
		Enum.Material.Neon,
		0.48,
		Enum.PartType.Ball,
		beamModel
	)
	local impactCap = makeVFXPart(
		"ImpactCap",
		Vector3.new(outerWidth * 1.7, outerWidth * 1.7, outerWidth * 1.7),
		CFrame.new(targetPos),
		coreColor,
		Enum.Material.Neon,
		0.15,
		Enum.PartType.Ball,
		beamModel
	)

	local light = Instance.new("PointLight")
	light.Color = shellColor
	light.Range = math.clamp(outerWidth * 6, 12, 36)
	light.Brightness = 3.2
	light.Parent = muzzleSphere

	-- Subtle widen punch-in then shrink-out at tail of sustain
	TweenService:Create(outerShell, TweenInfo.new(0.08, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = Vector3.new(len + 0.4, outerWidth * 1.15, outerWidth * 1.15),
	}):Play()

	local shrinkDelay = math.max(0.05, duration - 0.14)
	task.delay(shrinkDelay, function()
		if not beamModel.Parent then
			return
		end
		local fadeInfo = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(innerCore, fadeInfo, { Size = Vector3.new(len, 0.05, 0.05), Transparency = 1 }):Play()
		TweenService:Create(outerShell, fadeInfo, { Size = Vector3.new(len, 0.08, 0.08), Transparency = 1 }):Play()
		TweenService:Create(muzzleSphere, fadeInfo, { Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1 }):Play()
		TweenService:Create(muzzleAura, fadeInfo, { Size = Vector3.new(0.3, 0.3, 0.3), Transparency = 1 }):Play()
		TweenService:Create(impactCap, fadeInfo, { Size = Vector3.new(0.3, 0.3, 0.3), Transparency = 1 }):Play()
	end)

	Debris:AddItem(beamModel, duration + 0.06)
	return beamModel
end

-- 2. SpawnCrescentSlash: 7-wedge curved 3D blade projectile flying toward targetPos
function VFXEngine.SpawnCrescentSlash(
	originCF: CFrame,
	targetPos: Vector3,
	radius: number,
	thickness: number,
	coreColor: Color3,
	edgeColor: Color3,
	speed: number,
	duration: number
): Model?
	if not VFXEngine.IsWithinCameraRange(originCF.Position) then
		return nil
	end

	local folder = VFXEngine.GetTempFolder()
	local slashModel = Instance.new("Model")
	slashModel.Name = "VFX_CrescentSlash"
	slashModel.Parent = folder

	local dir = targetPos - originCF.Position
	local flatDir = if dir.Magnitude > 0.05 then dir.Unit else originCF.LookVector
	local flyCF = CFrame.lookAt(originCF.Position, originCF.Position + flatDir)

	local segCount = if VFXEngine.GetQualityScale() < 0.5 then 5 else 7
	local arcSpan = math.rad(130)
	local wedgeParts: { WedgePart } = {}

	local anchor = makeVFXPart(
		"SlashAnchor",
		Vector3.new(0.4, 0.4, 0.4),
		flyCF,
		coreColor,
		Enum.Material.Neon,
		1,
		nil,
		slashModel
	)
	slashModel.PrimaryPart = anchor

	for i = 1, segCount do
		local t = ((i - 1) / math.max(1, segCount - 1)) - 0.5
		local ang = t * arcSpan
		local segLen = (arcSpan * radius) / segCount + 0.2
		local localCF = CFrame.new(math.sin(ang) * radius * 0.85, 0, -math.cos(ang) * radius * 0.55)
			* CFrame.Angles(0, -ang, 0)
		local segWedge = makeVFXWedge(
			"SlashWedge_" .. tostring(i),
			Vector3.new(thickness, radius * 0.42, segLen),
			flyCF * localCF * CFrame.Angles(math.rad(90), 0, 0),
			if i % 2 == 0 then coreColor else edgeColor,
			Enum.Material.Neon,
			0.12,
			slashModel
		)
		table.insert(wedgeParts, segWedge)
	end

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(-radius * 0.65, 0, 0)
	a0.Parent = anchor
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(radius * 0.65, 0, 0)
	a1.Parent = anchor

	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Texture = TEX_WHITE_CIRCLE
	trail.LightEmission = 1
	trail.Lifetime = 0.24
	trail.Color = ColorSequence.new(coreColor, edgeColor)
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	trail.Parent = anchor

	local startTime = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt: number)
		if not slashModel.Parent then
			conn:Disconnect()
			return
		end
		local elapsed = os.clock() - startTime
		if elapsed >= duration then
			conn:Disconnect()
			return
		end
		local stepMove = flatDir * (speed * dt)
		anchor.CFrame = anchor.CFrame + stepMove
		local fadeAlpha = math.clamp(elapsed / duration, 0, 1)
		for _, w in ipairs(wedgeParts) do
			w.CFrame = w.CFrame + stepMove
			w.Transparency = 0.12 + 0.88 * (fadeAlpha * fadeAlpha)
		end
	end)

	Debris:AddItem(slashModel, duration + 0.08)
	return slashModel
end

-- 3. SpawnShockwaveRing: 14-segment 3D polygon ring expanding smoothly & fading out
function VFXEngine.SpawnShockwaveRing(
	centerCF: CFrame,
	startRadius: number,
	endRadius: number,
	thickness: number,
	color: Color3,
	duration: number,
	segmentCount: number?
): Model?
	if not VFXEngine.IsWithinCameraRange(centerCF.Position) then
		return nil
	end

	local folder = VFXEngine.GetTempFolder()
	local ringModel = Instance.new("Model")
	ringModel.Name = "VFX_ShockwaveRing"
	ringModel.Parent = folder

	local qScale = VFXEngine.GetQualityScale()
	local baseSegs = segmentCount or 14
	local segs = math.max(8, math.floor(baseSegs * qScale + 0.5))
	local segParts: { Part } = {}

	local function buildSegLen(r: number): number
		return 2 * r * math.sin(math.pi / segs) + thickness * 0.28
	end

	local initLen = buildSegLen(startRadius)
	for i = 1, segs do
		local ang = (i - 1) * ((math.pi * 2) / segs)
		local localPos = Vector3.new(math.cos(ang) * startRadius, 0, math.sin(ang) * startRadius)
		local tangent = Vector3.new(-math.sin(ang), 0, math.cos(ang))
		local segCF = centerCF * CFrame.lookAt(localPos, localPos + tangent)
		local seg = makeVFXPart(
			"RingSeg_" .. tostring(i),
			Vector3.new(thickness, thickness * 0.7, initLen),
			segCF,
			color,
			Enum.Material.Neon,
			0.12,
			nil,
			ringModel
		)
		table.insert(segParts, seg)
	end

	local safeDur = math.max(0.05, duration)
	local startTime = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		if not ringModel.Parent then
			conn:Disconnect()
			return
		end
		local t = math.clamp((os.clock() - startTime) / safeDur, 0, 1)
		local eased = 1 - (1 - t) * (1 - t) * (1 - t)
		local curR = startRadius + (endRadius - startRadius) * eased
		local curThick = math.max(0.06, thickness * (1 - 0.65 * eased))
		local curLen = buildSegLen(curR)
		local alpha = 0.12 + 0.88 * (t * t)

		for i, seg in ipairs(segParts) do
			local ang = (i - 1) * ((math.pi * 2) / segs)
			local localPos = Vector3.new(math.cos(ang) * curR, 0, math.sin(ang) * curR)
			local tangent = Vector3.new(-math.sin(ang), 0, math.cos(ang))
			seg.CFrame = centerCF * CFrame.lookAt(localPos, localPos + tangent)
			seg.Size = Vector3.new(curThick, curThick * 0.7, curLen)
			seg.Transparency = alpha
		end

		if t >= 1 then
			conn:Disconnect()
		end
	end)

	Debris:AddItem(ringModel, safeDur + 0.05)
	return ringModel
end

-- 4. SpawnMagicSeal: Concentric 3D neon polygon rings + inscribed rotating geometric star
function VFXEngine.SpawnMagicSeal(centerCF: CFrame, radius: number, color: Color3, duration: number): Model?
	if not VFXEngine.IsWithinCameraRange(centerCF.Position) then
		return nil
	end

	local folder = VFXEngine.GetTempFolder()
	local sealModel = Instance.new("Model")
	sealModel.Name = "VFX_MagicSeal"
	sealModel.Parent = folder

	local qScale = VFXEngine.GetQualityScale()
	local outerSegs = math.max(8, math.floor(14 * qScale + 0.5))
	local innerSegs = math.max(6, math.floor(10 * qScale + 0.5))

	type SealPartInfo = { Part: Part, LocalCF: CFrame }
	local sealParts: { SealPartInfo } = {}

	local function addRing(segs: number, r: number, thick: number)
		local len = 2 * r * math.sin(math.pi / segs) + 0.15
		for i = 1, segs do
			local ang = (i - 1) * ((math.pi * 2) / segs)
			local lp = Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r)
			local tan = Vector3.new(-math.sin(ang), 0, math.cos(ang))
			local lcf = CFrame.lookAt(lp, lp + tan)
			local p = makeVFXPart("SealRing_" .. tostring(i), Vector3.new(thick, thick * 0.5, len), centerCF * lcf, color, Enum.Material.Neon, 0.18, nil, sealModel)
			table.insert(sealParts, { Part = p, LocalCF = lcf })
		end
	end

	addRing(outerSegs, radius, 0.28)
	addRing(innerSegs, radius * 0.68, 0.22)

	-- Inscribed 6-point hexagram (2 triangles)
	for tri = 0, 1 do
		local rotOff = tri * (math.pi / 3)
		for edge = 0, 2 do
			local a1 = rotOff + edge * (math.pi * 2 / 3)
			local a2 = rotOff + (edge + 1) * (math.pi * 2 / 3)
			local p1 = Vector3.new(math.cos(a1) * radius * 0.94, 0, math.sin(a1) * radius * 0.94)
			local p2 = Vector3.new(math.cos(a2) * radius * 0.94, 0, math.sin(a2) * radius * 0.94)
			local mid = (p1 + p2) * 0.5
			local lcf = CFrame.lookAt(mid, p2)
			local bar = makeVFXPart("SealStarBar", Vector3.new(0.22, 0.14, (p2 - p1).Magnitude), centerCF * lcf, color, Enum.Material.Neon, 0.2, nil, sealModel)
			table.insert(sealParts, { Part = bar, LocalCF = lcf })
		end
	end

	local safeDur = math.max(0.08, duration)
	local startTime = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		if not sealModel.Parent then
			conn:Disconnect()
			return
		end
		local elapsed = os.clock() - startTime
		local t = math.clamp(elapsed / safeDur, 0, 1)
		local spinCF = centerCF * CFrame.Angles(0, elapsed * 2.2, 0)
		local fade = if t > 0.72 then (t - 0.72) / 0.28 else 0
		for _, item in ipairs(sealParts) do
			item.Part.CFrame = spinCF * item.LocalCF
			item.Part.Transparency = 0.18 + 0.82 * fade
		end
		if t >= 1 then
			conn:Disconnect()
		end
	end)

	Debris:AddItem(sealModel, safeDur + 0.05)
	return sealModel
end

-- 5. SpawnJaggedLightning: Midpoint-displacement 3D lightning bolt (optional dual-layer glow)
function VFXEngine.SpawnJaggedLightning(
	startPos: Vector3,
	endPos: Vector3,
	segments: number,
	jitterAmp: number,
	thickness: number,
	coreColor: Color3,
	outerColor: Color3?,
	duration: number
): Model?
	if not VFXEngine.IsWithinCameraRange(startPos) and not VFXEngine.IsWithinCameraRange(endPos) then
		return nil
	end

	local folder = VFXEngine.GetTempFolder()
	local boltModel = Instance.new("Model")
	boltModel.Name = "VFX_JaggedLightning"
	boltModel.Parent = folder

	local count = math.max(3, math.floor(segments * VFXEngine.GetQualityScale() + 0.5))
	local pts: { Vector3 } = { startPos }
	local dir = endPos - startPos
	local look = CFrame.lookAt(startPos, if dir.Magnitude > 0.01 then endPos else startPos + Vector3.zAxis)
	local right = look.RightVector
	local up = look.UpVector

	for i = 1, count - 1 do
		local frac = i / count
		local envelope = math.sin(frac * math.pi)
		local jx = (math.random() * 2 - 1) * jitterAmp * envelope
		local jy = (math.random() * 2 - 1) * jitterAmp * envelope
		table.insert(pts, startPos + dir * frac + right * jx + up * jy)
	end
	table.insert(pts, endPos)

	local parts: { Part } = {}
	for i = 1, #pts - 1 do
		local a = pts[i]
		local b = pts[i + 1]
		local segDelta = b - a
		if segDelta.Magnitude > 0.02 then
			local segCF = CFrame.lookAt((a + b) * 0.5, b)
			local core = makeVFXPart(
				"BoltCore_" .. tostring(i),
				Vector3.new(thickness, thickness, segDelta.Magnitude + thickness * 0.25),
				segCF,
				coreColor,
				Enum.Material.Neon,
				0.05,
				nil,
				boltModel
			)
			table.insert(parts, core)

			if outerColor then
				local shell = makeVFXPart(
					"BoltShell_" .. tostring(i),
					Vector3.new(thickness * 2.1, thickness * 2.1, segDelta.Magnitude + thickness * 0.35),
					segCF,
					outerColor,
					Enum.Material.Neon,
					0.55,
					nil,
					boltModel
				)
				table.insert(parts, shell)
			end
		end
	end

	local fadeInfo = TweenInfo.new(math.max(0.05, duration), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, p in ipairs(parts) do
		TweenService:Create(p, fadeInfo, { Transparency = 1 }):Play()
	end

	Debris:AddItem(boltModel, duration + 0.05)
	return boltModel
end

-- 6. SpawnImpactStar: 6-point 3D intersecting Neon wedge star + expanding flash core
function VFXEngine.SpawnImpactStar(
	position: Vector3,
	size: number,
	coreColor: Color3,
	accentColor: Color3,
	duration: number
): Model?
	if not VFXEngine.IsWithinCameraRange(position) then
		return nil
	end

	local folder = VFXEngine.GetTempFolder()
	local starModel = Instance.new("Model")
	starModel.Name = "VFX_ImpactStar"
	starModel.Parent = folder

	local coreBall = makeVFXPart(
		"ImpactCoreBall",
		Vector3.new(size * 0.32, size * 0.32, size * 0.32),
		CFrame.new(position),
		coreColor,
		Enum.Material.Neon,
		0.05,
		Enum.PartType.Ball,
		starModel
	)
	local fadeInfo = TweenInfo.new(math.max(0.08, duration), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(coreBall, fadeInfo, {
		Size = Vector3.new(size * 0.72, size * 0.72, size * 0.72),
		Transparency = 1,
	}):Play()

	local rays = if VFXEngine.GetQualityScale() < 0.5 then 4 else 6
	for i = 1, rays do
		local yaw = (i - 1) * ((math.pi * 2) / rays)
		local pitch = (if i % 2 == 0 then 0.35 else -0.35)
		local dirCF = CFrame.new(position) * CFrame.Angles(pitch, yaw, 0)
		local ray = makeVFXWedge(
			"StarRay_" .. tostring(i),
			Vector3.new(size * 0.16, size * 0.18, size * 0.45),
			dirCF * CFrame.new(0, 0, -size * 0.25),
			if i % 2 == 0 then coreColor else accentColor,
			Enum.Material.Neon,
			0.08,
			starModel
		)
		TweenService:Create(ray, fadeInfo, {
			CFrame = dirCF * CFrame.new(0, 0, -size * 0.75),
			Size = Vector3.new(size * 0.05, size * 0.06, size * 0.95),
			Transparency = 1,
		}):Play()
	end

	Debris:AddItem(starModel, duration + 0.06)
	return starModel
end

-- 7. SpawnAnimeSmoke: Stylized expanding 3D SmoothPlastic cloud spheres
function VFXEngine.SpawnAnimeSmoke(
	position: Vector3,
	count: number,
	spreadRadius: number,
	puffSize: number,
	color: Color3,
	duration: number
): Model?
	if not VFXEngine.IsWithinCameraRange(position) then
		return nil
	end

	local folder = VFXEngine.GetTempFolder()
	local smokeModel = Instance.new("Model")
	smokeModel.Name = "VFX_AnimeSmoke"
	smokeModel.Parent = folder

	local actualCount = math.max(3, math.floor(count * VFXEngine.GetQualityScale() + 0.5))
	local safeDur = math.max(0.15, duration)
	local tweenInfo = TweenInfo.new(safeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	for i = 1, actualCount do
		local ang = (i - 1) * ((math.pi * 2) / actualCount) + math.random() * 0.45
		local dist = spreadRadius * (0.45 + math.random() * 0.65)
		local startDiam = puffSize * (0.45 + math.random() * 0.3)
		local endDiam = puffSize * (1.25 + math.random() * 0.45)
		local puff = makeVFXPart(
			"SmokePuff_" .. tostring(i),
			Vector3.new(startDiam, startDiam, startDiam),
			CFrame.new(position + Vector3.new(math.cos(ang) * 0.6, 0.3, math.sin(ang) * 0.6)),
			color,
			Enum.Material.SmoothPlastic,
			0.18,
			Enum.PartType.Ball,
			smokeModel
		)
		local endPos = position + Vector3.new(math.cos(ang) * dist, 1.4 + math.random() * (spreadRadius * 0.35), math.sin(ang) * dist)
		TweenService:Create(puff, tweenInfo, {
			Position = endPos,
			Size = Vector3.new(endDiam, endDiam, endDiam),
			Transparency = 1,
		}):Play()
	end

	Debris:AddItem(smokeModel, safeDur + 0.06)
	return smokeModel
end

-- 8. SpawnFlameAura: Built-in ParticleEmitter + 3D rising Neon flame wisps attached around targetPart
function VFXEngine.SpawnFlameAura(
	targetPart: BasePart,
	primaryColor: Color3,
	secondaryColor: Color3,
	duration: number
)
	if not targetPart or not targetPart.Parent or not VFXEngine.IsWithinCameraRange(targetPart.Position) then
		return
	end

	local smokeEmitter = Instance.new("ParticleEmitter")
	smokeEmitter.Name = "AuraFlameParticles"
	smokeEmitter.Texture = TEX_SMOKE
	smokeEmitter.Color = ColorSequence.new(primaryColor, secondaryColor)
	smokeEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4),
		NumberSequenceKeypoint.new(0.5, 2.2),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	smokeEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	smokeEmitter.LightEmission = 1
	smokeEmitter.Lifetime = NumberRange.new(0.35, 0.55)
	smokeEmitter.Rate = math.floor(24 * VFXEngine.GetQualityScale())
	smokeEmitter.Speed = NumberRange.new(4, 9)
	smokeEmitter.SpreadAngle = Vector2.new(25, 25)
	smokeEmitter.Parent = targetPart

	local sparkEmitter = Instance.new("ParticleEmitter")
	sparkEmitter.Name = "AuraSparkParticles"
	sparkEmitter.Texture = TEX_SPARKLES
	sparkEmitter.Color = ColorSequence.new(Color3.new(1, 1, 1), primaryColor)
	sparkEmitter.Size = NumberSequence.new(0.45, 0)
	sparkEmitter.LightEmission = 1
	sparkEmitter.Lifetime = NumberRange.new(0.3, 0.5)
	sparkEmitter.Rate = math.floor(18 * VFXEngine.GetQualityScale())
	sparkEmitter.Speed = NumberRange.new(6, 12)
	sparkEmitter.SpreadAngle = Vector2.new(40, 40)
	sparkEmitter.Parent = targetPart

	task.delay(duration, function()
		if smokeEmitter.Parent then
			smokeEmitter.Enabled = false
		end
		if sparkEmitter.Parent then
			sparkEmitter.Enabled = false
		end
	end)
	Debris:AddItem(smokeEmitter, duration + 0.65)
	Debris:AddItem(sparkEmitter, duration + 0.65)
end

-- 9. SpawnR15Afterimage: Solid Neon silhouette clone fading out smoothly
function VFXEngine.SpawnR15Afterimage(model: Model, tintColor: Color3, duration: number): Model?
	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") and not VFXEngine.IsWithinCameraRange(root.Position) then
		return nil
	end

	local folder = VFXEngine.GetTempFolder()
	local ghost = Instance.new("Model")
	ghost.Name = "VFX_R15Afterimage"
	ghost.Parent = folder

	local safeDur = math.max(0.08, duration)
	local fadeInfo = TweenInfo.new(safeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" and desc.Transparency < 0.95 then
			local clonePart = Instance.new("Part")
			clonePart.Name = desc.Name .. "_Ghost"
			clonePart.Size = desc.Size
			clonePart.CFrame = desc.CFrame
			clonePart.Color = tintColor
			clonePart.Material = Enum.Material.Neon
			clonePart.Transparency = 0.45
			clonePart.Anchored = true
			clonePart.CanCollide = false
			clonePart.CanQuery = false
			clonePart.CanTouch = false
			clonePart.CastShadow = false
			clonePart.Parent = ghost

			TweenService:Create(clonePart, fadeInfo, { Transparency = 1 }):Play()
		end
	end

	Debris:AddItem(ghost, safeDur + 0.05)
	return ghost
end

-- 10. SpawnGroundCrack: Radial Slate wedges + optional Neon fissure glow strips
function VFXEngine.SpawnGroundCrack(
	centerPos: Vector3,
	radius: number,
	count: number,
	glowColor: Color3?,
	duration: number
): Model?
	if not VFXEngine.IsWithinCameraRange(centerPos) then
		return nil
	end

	local folder = VFXEngine.GetTempFolder()
	local crackModel = Instance.new("Model")
	crackModel.Name = "VFX_GroundCrack"
	crackModel.Parent = folder

	local actualCount = math.max(4, math.floor(count * VFXEngine.GetQualityScale() + 0.5))
	local safeDur = math.max(0.25, duration)
	local fadeDelay = safeDur * 0.65
	local fadeInfo = TweenInfo.new(math.max(0.1, safeDur - fadeDelay), Enum.EasingStyle.Quad, Enum.EasingDirection.In)

	local parts: { BasePart } = {}
	for i = 1, actualCount do
		local ang = (i - 1) * ((math.pi * 2) / actualCount) + (math.random() - 0.5) * 0.25
		local dist = radius * (0.45 + math.random() * 0.35)
		local p = Vector3.new(centerPos.X + math.cos(ang) * dist, centerPos.Y + 0.18, centerPos.Z + math.sin(ang) * dist)
		local look = CFrame.lookAt(p, centerPos + Vector3.new(0, 0.18, 0))

		local slab = makeVFXWedge(
			"CrackSlab_" .. tostring(i),
			Vector3.new(1.1 + math.random() * 0.7, 0.75 + math.random() * 0.4, 2.2 + math.random() * 1.2),
			look * CFrame.Angles(math.rad(16), 0, math.rad((math.random() - 0.5) * 18)),
			Color3.fromRGB(68, 64, 72),
			Enum.Material.Slate,
			0.05,
			crackModel
		)
		table.insert(parts, slab)

		if glowColor then
			local fissure = makeVFXPart(
				"CrackGlow_" .. tostring(i),
				Vector3.new(0.22, 0.14, radius * 0.75),
				CFrame.lookAt(centerPos + Vector3.new(math.cos(ang) * (radius * 0.42), 0.08, math.sin(ang) * (radius * 0.42)), centerPos + Vector3.new(0, 0.08, 0)),
				glowColor,
				Enum.Material.Neon,
				0.2,
				nil,
				crackModel
			)
			table.insert(parts, fissure)
		end
	end

	task.delay(fadeDelay, function()
		if not crackModel.Parent then
			return
		end
		for _, part in ipairs(parts) do
			TweenService:Create(part, fadeInfo, { Transparency = 1 }):Play()
		end
	end)

	Debris:AddItem(crackModel, safeDur + 0.06)
	return crackModel
end

return VFXEngine
