--!strict
-- Visuals are client-only. Other worlds retain their own lighting and atmosphere.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local AstralReach = {}
local zones = { "SpawnPlaza", "SummonSanctuary", "ChallengeTower", "ForgeIsland", "UpgradeIsland" }
local amber = Color3.fromRGB(255, 231, 187)
local foliageDistance: { [string]: number } = {
	Grass = 200,
	Bentgrass = 178,
	Fescue = 179,
	MeadowMix = 164,
	Verge = 182,
	Sprigs = 154,
	Iris = 280,
	Lotus = 280,
	Poppy = 280,
	Ivy = 380,
}

local function lightLobby(): () -> ()
	local clock, latitude = Lighting.ClockTime, Lighting.GeographicLatitude
	local brightness, exposure = Lighting.Brightness, Lighting.ExposureCompensation
	local ambient, outdoor = Lighting.Ambient, Lighting.OutdoorAmbient
	local top, bottom = Lighting.ColorShift_Top, Lighting.ColorShift_Bottom
	local specular, diffuse = Lighting.EnvironmentSpecularScale, Lighting.EnvironmentDiffuseScale
	local softness = Lighting.ShadowSoftness
	local fogStart, fogEnd, fogColor = Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor
	local haze = Lighting:FindFirstChild("SpawnPlazaAtmosphere")
	local correction = Lighting:FindFirstChild("SpawnPlazaColorCorrection")
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	local restore = {} :: { () -> () }

	Lighting.ClockTime = 16.25
	Lighting.GeographicLatitude = -12
	Lighting.Brightness = 2.52
	Lighting.ExposureCompensation = -0.06
	Lighting.Ambient = Color3.fromRGB(126, 126, 151)
	Lighting.OutdoorAmbient = Color3.fromRGB(155, 158, 181)
	Lighting.ColorShift_Top = amber
	Lighting.ColorShift_Bottom = Color3.fromRGB(140, 153, 194)
	Lighting.EnvironmentSpecularScale = 0.22
	Lighting.EnvironmentDiffuseScale = 0.48
	Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = 930, 4360, Color3.fromRGB(171, 203, 226)
	Lighting.ShadowSoftness = 0.36
	if haze and haze:IsA("Atmosphere") then
		local density, amount, glare = haze.Density, haze.Haze, haze.Glare
		local color, decay, offset = haze.Color, haze.Decay, haze.Offset
		haze.Density = 0.397
		haze.Offset = 0
		haze.Haze = 1.83
		haze.Glare = 0.21
		haze.Color = Color3.fromRGB(232, 222, 224)
		haze.Decay = Color3.fromRGB(139, 160, 208)
		table.insert(restore, function()
			haze.Density, haze.Haze, haze.Glare = density, amount, glare
			haze.Color, haze.Decay, haze.Offset = color, decay, offset
		end)
	end
	if correction and correction:IsA("ColorCorrectionEffect") then
		local tint, contrast, saturation, bias =
			correction.TintColor, correction.Contrast, correction.Saturation, correction.Brightness
		correction.TintColor = Color3.fromRGB(255, 248, 245)
		correction.Contrast = 0.012
		correction.Saturation = -0.092
		correction.Brightness = 0.02
		table.insert(restore, function()
			correction.TintColor, correction.Contrast = tint, contrast
			correction.Saturation, correction.Brightness = saturation, bias
		end)
	end
	if bloom then
		local strength, threshold, size = bloom.Intensity, bloom.Threshold, bloom.Size
		bloom.Intensity = 0.2
		bloom.Threshold = 1.55
		bloom.Size = 28
		table.insert(restore, function()
			bloom.Intensity, bloom.Threshold, bloom.Size = strength, threshold, size
		end)
	end

	return function()
		Lighting.ClockTime, Lighting.GeographicLatitude = clock, latitude
		Lighting.Brightness, Lighting.ExposureCompensation = brightness, exposure
		Lighting.Ambient, Lighting.OutdoorAmbient = ambient, outdoor
		Lighting.ColorShift_Top, Lighting.ColorShift_Bottom = top, bottom
		Lighting.EnvironmentSpecularScale, Lighting.EnvironmentDiffuseScale = specular, diffuse
		Lighting.ShadowSoftness = softness
		Lighting.FogStart, Lighting.FogEnd, Lighting.FogColor = fogStart, fogEnd, fogColor
		for _, reset in restore do
			reset()
		end
	end
end

function AstralReach.Start()
	local restore: (() -> ())? = nil
	local centers = {} :: { Vector3 }
	local foliage = {} :: { { part: MeshPart, position: Vector3, distance: number, hidden: boolean } }
	local lastCamera: Vector3? = nil
	local nextCheck = 0
	local moving = {} :: { { part: MeshPart, base: CFrame, spin: number, wheel: number, bob: number } }
	for _, name in zones do
		local root = workspace:WaitForChild(name, 10)
		if not root or not root:GetAttribute("AstralReach") then
			continue
		end
		local center = root:GetAttribute("Center")
		if typeof(center) == "Vector3" then
			table.insert(centers, center)
		end
		for _, item in root:GetDescendants() do
			if item:IsA("MeshPart") then
				local distance = foliageDistance[item.Name]
				if distance then
					table.insert(
						foliage,
						{ part = item, position = item.Position, distance = distance, hidden = false }
					)
					continue
				end
				local spin = tonumber(item:GetAttribute("OrbitSpeed"))
				local wheel = tonumber(item:GetAttribute("WheelSpeed"))
				local bob = tonumber(item:GetAttribute("FloatSpeed"))
				if spin or wheel or bob then
					table.insert(
						moving,
						{ part = item, base = item.CFrame, spin = spin or 0, wheel = wheel or 0, bob = bob or 0 }
					)
				end
			end
		end
	end

	local function leave()
		if restore then
			restore()
			restore = nil
			lastCamera = nil
		end
	end

	local frameAfter: number? = nil
	local firstArrival = true
	local connection = RunService.Heartbeat:Connect(function()
		local character = Players.LocalPlayer.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local inside = false
		if root and root:IsA("BasePart") then
			for _, center in centers do
				if (root.Position - center).Magnitude < 460 and math.abs(root.Position.Y - center.Y) < 280 then
					inside = true
					break
				end
			end
		end
		if not inside then
			leave()
			return
		end
		if not restore then
			restore = lightLobby()
		end
		local camera = workspace.CurrentCamera
		local subject = if camera then camera.CameraSubject else nil
		if
			firstArrival
			and camera
			and root
			and root:IsA("BasePart")
			and subject
			and subject:IsA("Humanoid")
			and subject.FloorMaterial ~= Enum.Material.Air
		then
			firstArrival = false
			local player = Players.LocalPlayer
			-- Frame the rings once. Leave first-person and custom cameras alone.
			if
				camera.CameraType == Enum.CameraType.Custom
				and player.CameraMode == Enum.CameraMode.Classic
				and (root.Position - Vector3.new(360, 143, 96)).Magnitude < 12
				and player.CameraMaxZoomDistance >= 20
				and player.CameraMinZoomDistance < 20
			then
				local minimum = player.CameraMinZoomDistance
				player.CameraMinZoomDistance = 20
				-- The default camera resets its pitch as it picks up the new zoom.
				frameAfter = time() + 0.35
				RunService.RenderStepped:Once(function()
					player.CameraMinZoomDistance = minimum
				end)
			end
		end
		local t = time()
		if camera and frameAfter and t >= frameAfter then
			frameAfter = nil
			if
				camera.CameraType == Enum.CameraType.Custom
				and camera.CFrame.LookVector.Z < -0.95
				and (camera.Focus.Position - Vector3.new(360, 145, 96)).Magnitude < 8
			then
				camera.CFrame = CFrame.new(camera.CFrame.Position) * CFrame.Angles(math.rad(1.3), 0, 0)
			end
		end
		if camera and t >= nextCheck then
			nextCheck = t + 0.25
			local eye = camera.CFrame.Position
			if not lastCamera or (eye - lastCamera).Magnitude > 5 then
				lastCamera = eye
				for _, patch in foliage do
					local hidden = (eye - patch.position).Magnitude > patch.distance + (if patch.hidden then 0 else 12)
					if hidden ~= patch.hidden then
						patch.hidden = hidden
						patch.part.LocalTransparencyModifier = if hidden then 1 else 0
					end
				end
			end
		end
		for _, state in moving do
			if camera and state.part.Parent and (state.base.Position - camera.CFrame.Position).Magnitude < 580 then
				local rise = math.sin(t * state.bob) * 1.08
				local turn = if state.bob > 0 then t * 0.45 else t * state.spin
				if state.part.Name == "Orbit2" and state.wheel > 0 then
					turn = 0.2 * math.sin(turn)
				end
				state.part.CFrame = CFrame.new(state.base.Position + Vector3.yAxis * rise)
					* CFrame.Angles(0, turn, 0)
					* state.base.Rotation
					* CFrame.Angles(0, 0, t * state.wheel)
			end
		end
	end)
	script.Destroying:Once(function()
		connection:Disconnect()
		leave()
		for _, patch in foliage do
			patch.part.LocalTransparencyModifier = 0
		end
	end)
end

return AstralReach
