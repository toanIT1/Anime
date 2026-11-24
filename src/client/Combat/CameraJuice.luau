--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CameraJuice = {}

local activeShakeEnd = 0
local activeShakeAmp = 0
local activeShakeDur = 0.25
local shakeBound = false

local function ensureShakeLoop()
	if shakeBound then
		return
	end
	shakeBound = true
	RunService.RenderStepped:Connect(function()
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		local now = os.clock()
		if now < activeShakeEnd and activeShakeAmp > 0.001 then
			local remain = math.clamp((activeShakeEnd - now) / math.max(0.01, activeShakeDur), 0, 1)
			local amp = activeShakeAmp * remain
			local offset = Vector3.new(
				(math.random() * 2 - 1) * amp,
				(math.random() * 2 - 1) * amp,
				(math.random() * 2 - 1) * amp * 0.4
			)
			cam.CFrame = cam.CFrame * CFrame.new(offset)
		end
	end)
end

local function applyCameraShake(epicenter: Vector3, maxAmp: number, maxRange: number, duration: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local dist = (cam.CFrame.Position - epicenter).Magnitude
	if dist > maxRange then
		return
	end
	ensureShakeLoop()
	local atten = 1 - (dist / maxRange) * 0.45
	local amp = maxAmp * atten
	if amp > activeShakeAmp or os.clock() >= activeShakeEnd then
		activeShakeAmp = amp
		activeShakeDur = duration
		activeShakeEnd = os.clock() + duration
	end
end

local function applyHighlightFlash(model: Model?, flashColor: Color3, duration: number)
	if not model or not model.Parent then
		return
	end
	local hl = Instance.new("Highlight")
	hl.Name = "SkillImpactFlash"
	hl.FillColor = flashColor
	hl.OutlineColor = Color3.new(1, 1, 1)
	hl.FillTransparency = 0.25
	hl.OutlineTransparency = 0.1
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = model

	TweenService:Create(hl, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()
	Debris:AddItem(hl, duration + 0.05)
end

local function applyFOVKick(deltaFov: number, inDur: number, outDur: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local baseFov = cam.FieldOfView
	local targetFov = math.clamp(baseFov + deltaFov, 45, 95)
	TweenService:Create(cam, TweenInfo.new(inDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FieldOfView = targetFov,
	}):Play()
	task.delay(inDur, function()
		if cam.Parent then
			TweenService:Create(cam, TweenInfo.new(outDur, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				FieldOfView = baseFov,
			}):Play()
		end
	end)
end

-- Tier 1: Light camera shake (0.15 < 35 studs), no hitstop
function CameraJuice.PlayTier1(epicenter: Vector3)
	applyCameraShake(epicenter, 0.15, 35, 0.24)
end

-- Tier 2: Moderate shake (0.40-0.65) + caster/target Highlight flash
function CameraJuice.PlayTier2(epicenter: Vector3, modelToHighlight: Model?, flashColor: Color3?)
	applyCameraShake(epicenter, 0.52, 70, 0.30)
	if modelToHighlight then
		applyHighlightFlash(modelToHighlight, flashColor or Color3.fromRGB(118, 224, 255), 0.14)
	end
end

-- Tier 3: Strong shake (0.85-1.05) + 0.055s hitstop + +/-5 deg FOV kick
function CameraJuice.PlayTier3(
	epicenter: Vector3,
	modelToHighlight: Model?,
	flashColor: Color3?,
	onHitstopResume: (() -> ())?
)
	applyCameraShake(epicenter, 0.95, 110, 0.40)
	applyFOVKick(5, 0.08, 0.24)
	if modelToHighlight then
		applyHighlightFlash(modelToHighlight, flashColor or Color3.fromRGB(255, 224, 96), 0.18)
	end
	if onHitstopResume then
		task.delay(0.055, onHitstopResume)
	end
end

function CameraJuice.TriggerForTier(tier: number, epicenter: Vector3, casterModel: Model?, accentColor: Color3?)
	if tier >= 3 then
		CameraJuice.PlayTier3(epicenter, casterModel, accentColor, nil)
	elseif tier == 2 then
		CameraJuice.PlayTier2(epicenter, casterModel, accentColor)
	else
		CameraJuice.PlayTier1(epicenter)
	end
end

return CameraJuice
