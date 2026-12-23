--!strict

-- TowerCameraController: Isometric Top-Down Camera (52 deg pitch) for Tactical Grid Tower runs.
-- Supports smooth scroll-wheel zoom and automatically restores default Roblox camera on exit.

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local TowerCameraController = {}

local active = false
local focusOrigin = Vector3.zero
local zoomDistance = 46
local MIN_ZOOM = 34
local MAX_ZOOM = 64
local PITCH_RAD = math.rad(52)

local renderConn: RBXScriptConnection? = nil
local inputConn: RBXScriptConnection? = nil

function TowerCameraController.Enable(arenaOrigin: Vector3)
	focusOrigin = arenaOrigin
	active = true
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
	end
end

function TowerCameraController.Disable()
	active = false
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
	end
end

function TowerCameraController.Init(_controllers: any)
	-- No pre-init dependencies
end

function TowerCameraController.Start()
	if inputConn then
		inputConn:Disconnect()
	end
	inputConn = UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
		if not active or gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			zoomDistance = math.clamp(zoomDistance - input.Position.Z * 4, MIN_ZOOM, MAX_ZOOM)
		end
	end)

	if renderConn then
		renderConn:Disconnect()
	end
	renderConn = RunService.RenderStepped:Connect(function()
		if not active then
			return
		end
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		if cam.CameraType ~= Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Scriptable
		end
		local height = math.sin(PITCH_RAD) * zoomDistance
		local backZ = math.cos(PITCH_RAD) * zoomDistance
		local camPos = focusOrigin + Vector3.new(0, height, backZ)
		cam.CFrame = CFrame.lookAt(camPos, focusOrigin + Vector3.new(0, 1.5, 0))
	end)
end

return TowerCameraController
