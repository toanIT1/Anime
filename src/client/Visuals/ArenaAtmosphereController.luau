--!strict
-- Client-side Arena Visual Materializer, Lighting, Atmosphere, and Ambient Prop Motion
-- Supports:
--   1. Sculpted Blender 13-Arena Pack (decodes ONLY the active arena's Zstd/Base64 chunks via
--      EditableMesh -> CreateDataModelContentAsync -> MeshPart, caching Grain/Patina EditableImages once).
--   2. Atelier Part-based 13-Arena Pack (Horizon/Glow/Daylight lighting + Float/Roll/Spin/Flicker).
-- Zero per-frame tree scans; gracefully reveals fallback floor colliders if Mesh/Image APIs are disabled.

local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local ACTIVE_BLENDER_FOLDER_NAME = "ActiveBlenderArenas"

type MotionEntry = {
	Model: Model,
	Home: CFrame,
	Axis: string,
	Rate: number,
}

type SavedAtmosphere = {
	Instance: Atmosphere,
	Density: number,
	Haze: number,
	Glare: number,
	Color: Color3,
	Decay: Color3,
	Offset: number,
}

type SavedPostToggle = {
	Effect: PostEffect,
	WasEnabled: boolean,
}

type LightingSnapshot = {
	ClockTime: number,
	ColorShiftTop: Color3,
	ColorShiftBottom: Color3,
	EnvironmentDiffuseScale: number,
	EnvironmentSpecularScale: number,
	GeographicLatitude: number,
	ShadowSoftness: number,
	GlobalShadows: boolean,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	Brightness: number,
	ExposureCompensation: number,
	FogColor: Color3,
	FogStart: number,
	FogEnd: number,
	SavedAtmosphere: SavedAtmosphere?,
	DisabledPostEffects: { SavedPostToggle },
}

local ArenaAtmosphereController = {}

local started = false
local activeArena: Model? = nil
local targetArenaId: string? = nil
local savedLighting: LightingSnapshot? = nil
local createdEffects: { Instance } = {}
local motions: { MotionEntry } = {}
local flashes: { BasePart } = {}
local cachedTextures: { [string]: EditableImage } = {}
local activeBlenderVisuals: Model? = nil
local buildGeneration = 0
local heartbeatConn: RBXScriptConnection? = nil
local connections: { RBXScriptConnection } = {}
local arenaAncestryConn: RBXScriptConnection? = nil
local elapsed = 0
local tickAccum = 0
local flickerAccum = 0
local rng = Random.new()

local function decodeZstdBase64(val: StringValue): buffer
	return EncodingService:DecompressBuffer(
		EncodingService:Base64Decode(buffer.fromstring(val.Value)),
		Enum.CompressionAlgorithm.Zstd
	)
end

local function ensureBlenderTextures(activeRoot: Folder): boolean
	for _, texName in ipairs({ "Patina", "Grain" }) do
		if cachedTextures[texName] then
			continue
		end
		local valInst = activeRoot:WaitForChild(texName, 10)
		if not valInst or not valInst:IsA("StringValue") then
			return false
		end
		local ok, texOrErr = pcall(function(): EditableImage
			local tex = assert(AssetService:CreateEditableImage({ Size = Vector2.new(1024, 1024) }), "EditableImage budget")
			tex:WritePixelsBuffer(Vector2.zero, tex.Size, decodeZstdBase64(valInst))
			return tex
		end)
		if not ok or not texOrErr then
			warn("[ArenaAtmosphereController] EditableImage decode failed for " .. texName .. ": " .. tostring(texOrErr))
			return false
		end
		cachedTextures[texName] = texOrErr
	end
	return true
end

local function decodeBlenderChunk(chunk: StringValue, originOffset: CFrame): MeshPart?
	local bytes = decodeZstdBase64(chunk)
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		return nil
	end
	local ok, partOrErr = pcall(function(): MeshPart
		local nv = buffer.readu32(bytes, 0)
		local nf = buffer.readu32(bytes, 4)
		local vert: { number } = table.create(nv)
		local uv: { number } = table.create(nv)
		local colors: { [number]: number } = {}
		local normals: { [number]: number } = {}
		local offset = 8
		for i = 1, nv do
			vert[i] = mesh:AddVertex(
				Vector3.new(
					buffer.readf32(bytes, offset),
					buffer.readf32(bytes, offset + 4),
					buffer.readf32(bytes, offset + 8)
				)
			)
			uv[i] = mesh:AddUV(
				Vector2.new(buffer.readu16(bytes, offset + 12) / 65535, buffer.readu16(bytes, offset + 14) / 65535)
			)
			offset += 16
		end
		for _ = 1, nf do
			local i = 1 + buffer.readu16(bytes, offset)
			local j = 1 + buffer.readu16(bytes, offset + 2)
			local k = 1 + buffer.readu16(bytes, offset + 4)
			local face = mesh:AddTriangle(vert[i], vert[j], vert[k])
			mesh:SetFaceUVs(face, { uv[i], uv[j], uv[k] })
			local cid = buffer.readu32(bytes, offset + 6) % 16777216
			local color = colors[cid]
			if not color then
				color = mesh:AddColor(
					Color3.fromRGB(
						buffer.readu8(bytes, offset + 6),
						buffer.readu8(bytes, offset + 7),
						buffer.readu8(bytes, offset + 8)
					),
					1
				)
				colors[cid] = color
			end
			mesh:SetFaceColors(face, { color, color, color })
			local key = math.floor(buffer.readu32(bytes, offset + 8) / 256)
			local normal = normals[key]
			if not normal then
				local dir = Vector3.new(
					buffer.readi8(bytes, offset + 9),
					buffer.readi8(bytes, offset + 10),
					buffer.readi8(bytes, offset + 11)
				)
				normal = mesh:AddNormal(if dir.Magnitude > 0 then dir.Unit else Vector3.yAxis)
				normals[key] = normal
			end
			mesh:SetFaceNormals(face, { normal, normal, normal })
			offset += 12
		end

		local result, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
		mesh:Destroy()
		assert(result == Enum.CreateContentResult.Success, "CreateDataModelContentAsync failed: " .. tostring(result))

		local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
		local kindAttr = chunk:GetAttribute("Kind")
		local kind = if type(kindAttr) == "string" then kindAttr else "Paint"
		local layerAttr = chunk:GetAttribute("Layer")
		local layer = if type(layerAttr) == "string" then layerAttr else "Arena"
		part.Name = layer .. "_" .. kind
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Color = Color3.new(1, 1, 1)
		part.DoubleSided = true
		part.CastShadow = kind ~= "Light" and kind ~= "Air" and kind ~= "Water" and layer ~= "Heavens"
		part.Material = if kind == "Light"
			then Enum.Material.Neon
			elseif kind == "Gold" then Enum.Material.Metal
			else Enum.Material.SmoothPlastic
		if kind ~= "Light" and kind ~= "Air" then
			local tex = cachedTextures[if kind == "Atlas" then "Patina" else "Grain"]
			if tex then
				part.TextureContent = Content.fromObject(tex)
			end
		end
		local offsetAttr = chunk:GetAttribute("Offset")
		local localOffset = if typeof(offsetAttr) == "Vector3" then offsetAttr :: Vector3 else Vector3.zero
		part.CFrame = originOffset * CFrame.new(localOffset)
		return part
	end)
	if not ok then
		pcall(function()
			mesh:Destroy()
		end)
		warn("[ArenaAtmosphereController] Chunk decode failed for " .. chunk.Name .. ": " .. tostring(partOrErr))
		return nil
	end
	return partOrErr
end

local function revealFallbackColliders(arena: Model)
	for _, desc in ipairs(arena:GetDescendants()) do
		if desc:IsA("BasePart") and (desc.Name == "Floor" or desc.Name == "Balcony" or desc.Name == "Dais" or desc.Name == "Step") then
			desc.Transparency = 0
			desc.Material = Enum.Material.SmoothPlastic
		end
	end
end

local function snapshotLighting(): LightingSnapshot
	local disabled: { SavedPostToggle } = {}
	local existingAtm: SavedAtmosphere? = nil
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Atmosphere") and not existingAtm then
			existingAtm = {
				Instance = child,
				Density = child.Density,
				Haze = child.Haze,
				Glare = child.Glare,
				Color = child.Color,
				Decay = child.Decay,
				Offset = child.Offset,
			}
		elseif child:IsA("PostEffect") and child.Enabled then
			table.insert(disabled, {
				Effect = child,
				WasEnabled = true,
			})
			child.Enabled = false
		end
	end

	return {
		ClockTime = Lighting.ClockTime,
		ColorShiftTop = Lighting.ColorShift_Top,
		ColorShiftBottom = Lighting.ColorShift_Bottom,
		EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
		EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
		GeographicLatitude = Lighting.GeographicLatitude,
		ShadowSoftness = Lighting.ShadowSoftness,
		GlobalShadows = Lighting.GlobalShadows,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		Brightness = Lighting.Brightness,
		ExposureCompensation = Lighting.ExposureCompensation,
		FogColor = Lighting.FogColor,
		FogStart = Lighting.FogStart,
		FogEnd = Lighting.FogEnd,
		SavedAtmosphere = existingAtm,
		DisabledPostEffects = disabled,
	}
end

local function leaveArena()
	buildGeneration += 1
	if activeBlenderVisuals then
		if activeBlenderVisuals.Parent then
			activeBlenderVisuals:Destroy()
		end
		activeBlenderVisuals = nil
	end
	if not activeArena then
		return
	end
	activeArena = nil

	if heartbeatConn then
		heartbeatConn:Disconnect()
		heartbeatConn = nil
	end
	if arenaAncestryConn then
		arenaAncestryConn:Disconnect()
		arenaAncestryConn = nil
	end

	for _, entry in ipairs(motions) do
		if entry.Model.Parent then
			entry.Model:PivotTo(entry.Home)
		end
	end
	table.clear(motions)

	for _, part in ipairs(flashes) do
		if part.Parent then
			part.LocalTransparencyModifier = 0
		end
	end
	table.clear(flashes)

	for _, eff in ipairs(createdEffects) do
		if eff.Parent then
			eff:Destroy()
		end
	end
	table.clear(createdEffects)

	local snap = savedLighting
	savedLighting = nil
	if snap then
		Lighting.ClockTime = snap.ClockTime
		Lighting.ColorShift_Top = snap.ColorShiftTop
		Lighting.ColorShift_Bottom = snap.ColorShiftBottom
		Lighting.EnvironmentDiffuseScale = snap.EnvironmentDiffuseScale
		Lighting.EnvironmentSpecularScale = snap.EnvironmentSpecularScale
		Lighting.GeographicLatitude = snap.GeographicLatitude
		Lighting.ShadowSoftness = snap.ShadowSoftness
		Lighting.GlobalShadows = snap.GlobalShadows
		Lighting.Ambient = snap.Ambient
		Lighting.OutdoorAmbient = snap.OutdoorAmbient
		Lighting.Brightness = snap.Brightness
		Lighting.ExposureCompensation = snap.ExposureCompensation
		Lighting.FogColor = snap.FogColor
		Lighting.FogStart = snap.FogStart
		Lighting.FogEnd = snap.FogEnd

		local atm = snap.SavedAtmosphere
		if atm and atm.Instance.Parent then
			atm.Instance.Density = atm.Density
			atm.Instance.Haze = atm.Haze
			atm.Instance.Glare = atm.Glare
			atm.Instance.Color = atm.Color
			atm.Instance.Decay = atm.Decay
			atm.Instance.Offset = atm.Offset
		end
		for _, toggle in ipairs(snap.DisabledPostEffects) do
			if toggle.Effect.Parent then
				toggle.Effect.Enabled = toggle.WasEnabled
			end
		end
	end
end

local function stepMotion(dt: number)
	if not activeArena or not activeArena.Parent then
		leaveArena()
		return
	end
	tickAccum += dt
	if tickAccum < 1 / 24 then
		return
	end
	elapsed += tickAccum
	flickerAccum += tickAccum
	tickAccum = 0

	if flickerAccum >= 0.13 then
		flickerAccum = 0
		local pulse = math.sin(elapsed * 2.93) > 0.83
		for _, part in ipairs(flashes) do
			if part.Parent then
				if part.Name == "LED" then
					part.LocalTransparencyModifier = if rng:NextNumber() < 0.05 then 0.8 else 0
				else
					part.LocalTransparencyModifier = if pulse then 0 else 0.82
				end
			end
		end
	end

	for _, entry in ipairs(motions) do
		if entry.Model.Parent then
			local phase = elapsed * entry.Rate
			local delta = if entry.Axis == "Float"
				then CFrame.new(0, math.sin(phase) * 0.9, 0)
				elseif entry.Axis == "Roll" then CFrame.Angles(phase, 0, 0)
				else CFrame.Angles(0, phase, 0)
			entry.Model:PivotTo(entry.Home * delta)
		end
	end
end

local function applyBlenderLighting(day: boolean, hour: number, color: Color3, order: number)
	Lighting.ClockTime = hour
	Lighting.GeographicLatitude = -12
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.37
	Lighting.Brightness = if day then 2.47 else 2.15
	Lighting.Ambient = if day then Color3.fromRGB(133, 131, 152) else Color3.fromRGB(130, 133, 173):Lerp(color, 0.19)
	Lighting.OutdoorAmbient = if day
		then Color3.fromRGB(156, 161, 183)
		else Color3.fromRGB(163, 168, 200):Lerp(color, 0.23)
	Lighting.ColorShift_Top = if day then Color3.fromRGB(255, 231, 187) else Color3.fromRGB(255, 204, 176)
	Lighting.ColorShift_Bottom = Color3.fromRGB(139, 169, 208)
	Lighting.EnvironmentDiffuseScale = if day then 0.47 else 0.22
	Lighting.EnvironmentSpecularScale = 0.26
	Lighting.ExposureCompensation = if day then -0.025 else 0.32
	if order == 12 or order == 5 then
		Lighting.Brightness = 1.65
		Lighting.Ambient = Color3.fromRGB(99, 99, 126)
		Lighting.OutdoorAmbient = Color3.fromRGB(125, 131, 153)
		Lighting.ExposureCompensation = if order == 5 then -0.56 else -0.41
	elseif day then
		Lighting.Brightness = 2.24
		Lighting.ExposureCompensation = -0.19
	end

	local haze = Lighting:FindFirstChildOfClass("Atmosphere")
	if not haze then
		local newHaze = Instance.new("Atmosphere")
		newHaze.Parent = Lighting
		table.insert(createdEffects, newHaze)
		haze = newHaze
	end
	if haze then
		haze.Density = if day then 0.336 else 0.337
		haze.Haze = if day then 1.46 else 2.18
		haze.Offset = 0
		haze.Glare = if day then 0.19 else 0.04
		haze.Color = if day
			then Color3.fromRGB(232, 222, 224):Lerp(color, 0.22)
			else color:Lerp(Color3.fromRGB(150, 163, 207), 0.32)
		haze.Decay = if day then Color3.fromRGB(133, 165, 205) else color
	end

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "__ArenaBloom"
	bloom.Intensity = 0.25
	bloom.Size = 27
	bloom.Threshold = 1.32
	bloom.Parent = Lighting
	table.insert(createdEffects, bloom)

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "__ArenaColorCorrection"
	grade.Contrast = if day then 0.012 else 0.027
	grade.Saturation = if day then -0.04 else -0.013
	grade.Brightness = 0.014
	grade.Parent = Lighting
	table.insert(createdEffects, grade)
end

local function materializeBlenderVisualsAsync(arena: Model, gen: number)
	local activeRoot = ReplicatedStorage:WaitForChild(ACTIVE_BLENDER_FOLDER_NAME, 12)
	if not activeRoot or not activeRoot:IsA("Folder") or gen ~= buildGeneration or not arena.Parent then
		if arena.Parent and gen == buildGeneration then
			revealFallbackColliders(arena)
		end
		return
	end
	local bundle = activeRoot:WaitForChild(arena.Name, 12)
	if not bundle or not bundle:IsA("Folder") or gen ~= buildGeneration or not arena.Parent then
		if arena.Parent and gen == buildGeneration then
			revealFallbackColliders(arena)
		end
		return
	end
	if not ensureBlenderTextures(activeRoot) then
		if arena.Parent and gen == buildGeneration then
			warn("[ArenaAtmosphereController] Enable Game Settings -> Security -> Allow Mesh / Image APIs for Blender arenas.")
			revealFallbackColliders(arena)
		end
		return
	end
	if gen ~= buildGeneration or not arena.Parent then
		return
	end

	local originAttr = arena:GetAttribute("ArenaOrigin")
	local origin = if typeof(originAttr) == "Vector3" then originAttr :: Vector3 else Vector3.zero
	local originCF = CFrame.new(origin)
	local meshesFolder = bundle:FindFirstChild("Meshes")
	if not meshesFolder then
		revealFallbackColliders(arena)
		return
	end

	local stage = Instance.new("Model")
	stage.Name = "__BlenderVisuals"
	local layers: { [string]: Model } = {}
	local builtCount = 0
	local chunks = meshesFolder:GetChildren()

	for i, chunk in ipairs(chunks) do
		if gen ~= buildGeneration or not arena.Parent then
			stage:Destroy()
			return
		end
		if not chunk:IsA("StringValue") then
			continue
		end
		local part = decodeBlenderChunk(chunk, originCF)
		if part then
			local tagAttr = chunk:GetAttribute("Layer")
			local tag = if type(tagAttr) == "string" then tagAttr else "Arena"
			local layerModel = layers[tag]
			if not layerModel then
				layerModel = Instance.new("Model")
				layerModel.Name = tag
				layerModel.Parent = stage
				layers[tag] = layerModel
			end

			local copies = chunk:GetChildren()
			if #copies > 0 then
				for _, copy in ipairs(copies) do
					if not copy:IsA("CFrameValue") then
						continue
					end
					local q = part:Clone()
					local dimsAttr = copy:GetAttribute("Dimensions")
					if typeof(dimsAttr) == "Vector3" then
						local dims = dimsAttr :: Vector3
						q.Size = if dims.X < 0 then part.Size * -dims.X else dims
					end
					q.CFrame = originCF * copy.Value
					local tintAttr = copy:GetAttribute("Tint")
					if typeof(tintAttr) == "Color3" then
						q.Color = tintAttr :: Color3
					end
					q.Parent = layerModel
					builtCount += 1
				end
				part:Destroy()
			else
				part.Parent = layerModel
				builtCount += 1
			end
		end
		if i % 2 == 0 then
			task.wait()
		end
	end

	if gen ~= buildGeneration or not arena.Parent then
		stage:Destroy()
		return
	end
	if builtCount == 0 then
		stage:Destroy()
		revealFallbackColliders(arena)
		return
	end

	stage.Parent = arena
	activeBlenderVisuals = stage

	for tag, layerModel in pairs(layers) do
		local mode = string.match(tag, "^(%a+)_")
		if mode == "Float" or mode == "Spin" or mode == "Roll" or mode == "Drift" then
			table.insert(motions, {
				Model = layerModel,
				Home = layerModel:GetPivot(),
				Axis = mode,
				Rate = if mode == "Float"
					then 1.3
					elseif mode == "Roll" then 0.34
					elseif mode == "Drift" then 0.017
					else 0.064,
			})
		end
	end
	if (#motions > 0 or #flashes > 0) and not heartbeatConn then
		heartbeatConn = RunService.Heartbeat:Connect(stepMotion)
	end
end

local function enterArena(arena: Model)
	if activeArena == arena then
		return
	end
	leaveArena()

	if arena:GetAttribute("BlenderArena") == true then
		local day = arena:GetAttribute("BlenderDay") == true
		local hourAttr = arena:GetAttribute("BlenderHour")
		local hour = if type(hourAttr) == "number" then hourAttr else 14
		local toneAttr = arena:GetAttribute("BlenderTone")
		local tone = if typeof(toneAttr) == "Color3" then toneAttr :: Color3 else Color3.fromRGB(163, 215, 255)
		local orderAttr = arena:GetAttribute("BlenderOrder")
		local order = if type(orderAttr) == "number" then orderAttr else 1

		savedLighting = snapshotLighting()
		activeArena = arena
		elapsed = 0
		tickAccum = 0
		flickerAccum = 0

		applyBlenderLighting(day, hour, tone, order)

		arenaAncestryConn = arena.AncestryChanged:Connect(function(_, newParent)
			if newParent == nil then
				leaveArena()
			end
		end)

		local gen = buildGeneration
		task.spawn(materializeBlenderVisualsAsync, arena, gen)
		return
	end

	local toneAttr = arena:GetAttribute("Horizon")
	if typeof(toneAttr) ~= "Color3" then
		return
	end
	local tone = toneAttr :: Color3
	local glowAttr = arena:GetAttribute("Glow")
	local glow = if typeof(glowAttr) == "Color3" then glowAttr :: Color3 else tone
	local daylight = arena:GetAttribute("Daylight") == true
	local hourAttr = arena:GetAttribute("Hour")
	local hour = if type(hourAttr) == "number" then hourAttr else 14
	local orderAttr = arena:GetAttribute("Order")
	local order = if type(orderAttr) == "number" then orderAttr else 1

	savedLighting = snapshotLighting()
	activeArena = arena
	elapsed = 0
	tickAccum = 0
	flickerAccum = 0

	Lighting.ClockTime = hour
	Lighting.GeographicLatitude = -12
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.36
	Lighting.EnvironmentDiffuseScale = if daylight then 0.48 else 0.33
	Lighting.EnvironmentSpecularScale = if order == 3 or order == 10 or order == 13 then 0.53 else 0.22
	Lighting.Brightness = if daylight then 2.52 else 1.68
	Lighting.ExposureCompensation = if daylight then -0.06 else 0.09
	Lighting.Ambient = if daylight
		then Color3.fromRGB(126, 126, 151)
		else tone:Lerp(Color3.fromRGB(118, 122, 151), 0.61)
	Lighting.OutdoorAmbient = if daylight
		then Color3.fromRGB(155, 158, 181)
		else tone:Lerp(Color3.fromRGB(148, 151, 184), 0.61)
	Lighting.ColorShift_Top = if daylight
		then Color3.fromRGB(255, 231, 187)
		else glow:Lerp(Color3.fromRGB(188, 171, 212), 0.56)
	Lighting.ColorShift_Bottom = if daylight then Color3.fromRGB(140, 153, 194) else tone:Lerp(glow, 0.28)
	Lighting.FogColor = tone
	Lighting.FogEnd = 835
	Lighting.FogStart = 144

	local haze = Lighting:FindFirstChildOfClass("Atmosphere")
	if not haze then
		local newHaze = Instance.new("Atmosphere")
		newHaze.Parent = Lighting
		table.insert(createdEffects, newHaze)
		haze = newHaze
	end
	if haze then
		haze.Density = if daylight then 0.397 elseif order == 9 then 0.46 else 0.36
		haze.Haze = if daylight then 1.83 else 2.27
		haze.Offset = 0
		haze.Glare = if daylight then 0.21 else 0.03
		haze.Color = if daylight then tone:Lerp(Color3.fromRGB(232, 222, 224), 0.79) else tone:Lerp(glow, 0.16)
		haze.Decay = if daylight then Color3.fromRGB(139, 160, 208) else tone
	end

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "__ArenaBloom"
	bloom.Intensity = if daylight then 0.2 else 0.24
	bloom.Size = 28
	bloom.Threshold = if daylight then 1.55 else 1.31
	bloom.Parent = Lighting
	table.insert(createdEffects, bloom)

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "__ArenaColorCorrection"
	grade.TintColor = Color3.new(1, 1, 1):Lerp(tone, 0.095)
	grade.Contrast = if daylight then 0.012 else 0.04
	grade.Brightness = 0.02
	grade.Saturation = if daylight then -0.092 else -0.025
	grade.Parent = Lighting
	table.insert(createdEffects, grade)

	-- Collect motion groups & flickering neon parts once on entry
	for _, group in ipairs(arena:GetChildren()) do
		if group:IsA("Model") then
			local axis = group:GetAttribute("Motion")
			local rate = group:GetAttribute("Rate")
			if type(axis) == "string" and type(rate) == "number" then
				table.insert(motions, {
					Model = group,
					Home = group:GetPivot(),
					Axis = axis,
					Rate = rate,
				})
			end
		end
	end
	for _, item in ipairs(arena:GetDescendants()) do
		if item:IsA("BasePart") and (item.Name == "Discharge" or item.Name == "LED" or item.Name == "Flash") then
			table.insert(flashes, item)
		end
	end

	arenaAncestryConn = arena.AncestryChanged:Connect(function(_, newParent)
		if newParent == nil then
			leaveArena()
		end
	end)

	if #motions > 0 or #flashes > 0 then
		heartbeatConn = RunService.Heartbeat:Connect(stepMotion)
	end
end

local function findArenaById(arenaId: string): Model?
	for _, folderName in ipairs({ "TowerArenas", "RaidArenas" }) do
		local folder = Workspace:FindFirstChild(folderName)
		if folder then
			local found = folder:FindFirstChild(arenaId)
			if found and found:IsA("Model") then
				return found
			end
		end
	end
	return nil
end

local function refreshTargetArena()
	if not targetArenaId then
		leaveArena()
		return
	end
	local model = findArenaById(targetArenaId)
	if model then
		enterArena(model)
	end
end

local function watchArenaFolder(folder: Instance)
	table.insert(connections, folder.ChildAdded:Connect(function(child: Instance)
		if targetArenaId and child.Name == targetArenaId and child:IsA("Model") then
			enterArena(child)
		end
	end))
	table.insert(connections, folder.ChildRemoved:Connect(function(child: Instance)
		if child == activeArena then
			leaveArena()
		end
	end))
end

local function onStatePayload(inArena: boolean, arenaIdRaw: unknown)
	if not inArena then
		targetArenaId = nil
		leaveArena()
		return
	end
	if type(arenaIdRaw) == "string" and #arenaIdRaw > 0 then
		targetArenaId = arenaIdRaw
		refreshTargetArena()
	end
end

function ArenaAtmosphereController.Init(_controllers: { [string]: unknown })
	-- No pre-start dependencies required
end

function ArenaAtmosphereController.Start()
	if started then
		return
	end
	started = true

	for _, folderName in ipairs({ "TowerArenas", "RaidArenas" }) do
		local existing = Workspace:FindFirstChild(folderName)
		if existing then
			watchArenaFolder(existing)
		end
	end
	table.insert(connections, Workspace.ChildAdded:Connect(function(child: Instance)
		if child.Name == "TowerArenas" or child.Name == "RaidArenas" then
			watchArenaFolder(child)
			refreshTargetArena()
		end
	end))

	table.insert(connections, Remotes.GetEvent(Remotes.EventNames.TowerStateSync).OnClientEvent:Connect(function(payload: unknown)
		if type(payload) ~= "table" then
			return
		end
		local tbl = payload :: { [string]: unknown }
		onStatePayload(tbl.InTower == true, tbl.ArenaId)
	end))

	table.insert(connections, Remotes.GetEvent(Remotes.EventNames.RaidStateSync).OnClientEvent:Connect(function(payload: unknown)
		if type(payload) ~= "table" then
			return
		end
		local tbl = payload :: { [string]: unknown }
		onStatePayload(tbl.InRaid == true, tbl.ArenaId)
	end))

	local localPlayer = Players.LocalPlayer
	if localPlayer then
		local existingArenaId = localPlayer:GetAttribute("ArenaId")
		local mode = localPlayer:GetAttribute("CombatMode")
		if (mode == "Tower" or mode == "Raid") and type(existingArenaId) == "string" then
			onStatePayload(true, existingArenaId)
		end
	end
end

function ArenaAtmosphereController.Destroy()
	leaveArena()
	for _, tex in pairs(cachedTextures) do
		tex:Destroy()
	end
	table.clear(cachedTextures)
	for _, conn in ipairs(connections) do
		conn:Disconnect()
	end
	table.clear(connections)
	started = false
end

return ArenaAtmosphereController
