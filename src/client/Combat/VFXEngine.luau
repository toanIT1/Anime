--!strict

local Workspace = game:GetService("Workspace")

local VFXEngine = {}

local MAX_CULL_DISTANCE = 240
local currentVFXQuality = "High"
local cachedVFXFolder: Folder? = nil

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

function VFXEngine.SpawnCoreBeam(
	_originPos: Vector3,
	_targetPos: Vector3,
	_innerWidth: number,
	_outerWidth: number,
	_coreColor: Color3,
	_shellColor: Color3,
	_duration: number
): Model?
	return nil
end

function VFXEngine.SpawnCrescentSlash(
	_originCF: CFrame,
	_targetPos: Vector3,
	_radius: number,
	_thickness: number,
	_coreColor: Color3,
	_edgeColor: Color3,
	_speed: number,
	_duration: number
): Model?
	return nil
end

function VFXEngine.SpawnShockwaveRing(
	_centerCF: CFrame,
	_startRadius: number,
	_endRadius: number,
	_thickness: number,
	_color: Color3,
	_duration: number,
	_segmentCount: number?
): Model?
	return nil
end

function VFXEngine.SpawnMagicSeal(_centerCF: CFrame, _radius: number, _color: Color3, _duration: number): Model?
	return nil
end

function VFXEngine.SpawnJaggedLightning(
	_startPos: Vector3,
	_endPos: Vector3,
	_segments: number,
	_jitterAmp: number,
	_thickness: number,
	_coreColor: Color3,
	_outerColor: Color3?,
	_duration: number
): Model?
	return nil
end

function VFXEngine.SpawnImpactStar(
	_position: Vector3,
	_size: number,
	_coreColor: Color3,
	_accentColor: Color3,
	_duration: number
): Model?
	return nil
end

function VFXEngine.SpawnAnimeSmoke(
	_position: Vector3,
	_count: number,
	_spreadRadius: number,
	_puffSize: number,
	_color: Color3,
	_duration: number
): Model?
	return nil
end

function VFXEngine.SpawnFlameAura(
	_targetPart: BasePart,
	_primaryColor: Color3,
	_secondaryColor: Color3,
	_duration: number
)
	return
end

function VFXEngine.SpawnR15Afterimage(_model: Model, _tintColor: Color3, _duration: number): Model?
	return nil
end

function VFXEngine.SpawnGroundCrack(
	_centerPos: Vector3,
	_radius: number,
	_count: number,
	_glowColor: Color3?,
	_duration: number
): Model?
	return nil
end

return VFXEngine
