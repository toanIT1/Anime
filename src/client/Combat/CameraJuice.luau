--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CameraJuice = {}

local currentQuality = "High"
local activeHighlights = 0
local MAX_HIGHLIGHTS = 24

function CameraJuice.SetVFXQuality(quality: string)
	if quality == "Low" or quality == "Medium" or quality == "High" then
		currentQuality = quality
	end
end

local function qualityShakeScale(): number
	if currentQuality == "Low" then
		return 0.35
	elseif currentQuality == "Medium" then
		return 0.70
	end
	return 1.0
end

local SHAKE_PRE_KEY = "CameraJuice_ShakePre"
local SHAKE_POST_KEY = "CameraJuice_ShakePost"
local activeShakeEnd = 0
local activeShakeAmp = 0
local activeShakeDur = 0.25
local shakeBound = false
local lastAppliedOffset = CFrame.identity

local function unbindShakeLoop()
	if lastAppliedOffset ~= CFrame.identity then
		local cam = Workspace.CurrentCamera
		if cam then
			cam.CFrame = cam.CFrame * lastAppliedOffset:Inverse()
		end
		lastAppliedOffset = CFrame.identity
	end
	if shakeBound then
		shakeBound = false
		pcall(function()
			RunService:UnbindFromRenderStep(SHAKE_PRE_KEY)
		end)
		pcall(function()
			RunService:UnbindFromRenderStep(SHAKE_POST_KEY)
		end)
	end
end

local function ensureShakeLoop()
	if shakeBound or not RunService:IsRunning() then
		return
	end
	shakeBound = true
	pcall(function()
		RunService:UnbindFromRenderStep(SHAKE_PRE_KEY)
	end)
	pcall(function()
		RunService:UnbindFromRenderStep(SHAKE_POST_KEY)
	end)
	RunService:BindToRenderStep(SHAKE_PRE_KEY, Enum.RenderPriority.Camera.Value - 1, function()
		local cam = Workspace.CurrentCamera
		if cam and lastAppliedOffset ~= CFrame.identity then
			cam.CFrame = cam.CFrame * lastAppliedOffset:Inverse()
			lastAppliedOffset = CFrame.identity
		end
	end)
	RunService:BindToRenderStep(SHAKE_POST_KEY, Enum.RenderPriority.Camera.Value + 1, function()
		local cam = Workspace.CurrentCamera
		local now = os.clock()
		if not cam or not RunService:IsRunning() or now >= activeShakeEnd or activeShakeAmp <= 0.001 then
			unbindShakeLoop()
			return
		end
		local remain = math.clamp((activeShakeEnd - now) / math.max(0.01, activeShakeDur), 0, 1)
		local amp = activeShakeAmp * remain
		local offset = Vector3.new(
			(math.random() * 2 - 1) * amp,
			(math.random() * 2 - 1) * amp,
			(math.random() * 2 - 1) * amp * 0.4
		)
		local offsetCF = CFrame.new(offset)
		cam.CFrame = cam.CFrame * offsetCF
		lastAppliedOffset = offsetCF
	end)
end

local function applyCameraShake(epicenter: Vector3, maxAmp: number, maxRange: number, duration: number)
	if not RunService:IsRunning() then
		return
	end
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
	local amp = math.min(maxAmp, 0.30) * atten * qualityShakeScale()
	if amp <= 0.005 then
		return
	end
	if amp > activeShakeAmp or os.clock() >= activeShakeEnd then
		activeShakeAmp = amp
		activeShakeDur = duration
		activeShakeEnd = os.clock() + duration
	end
end

local function applyHighlightFlash(model: Model?, flashColor: Color3, duration: number)
	if not model or not model.Parent or activeHighlights >= MAX_HIGHLIGHTS then
		return
	end
	activeHighlights += 1
	local hl = Instance.new("Highlight")
	hl.Name = "SkillImpactFlash"
	hl.FillColor = flashColor
	hl.OutlineColor = flashColor
	hl.FillTransparency = 0.86
	hl.OutlineTransparency = 0.25
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = model

	local released = false
	hl.Destroying:Connect(function()
		if not released then
			released = true
			activeHighlights = math.max(0, activeHighlights - 1)
		end
	end)

	TweenService:Create(hl, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()
	Debris:AddItem(hl, duration + 0.05)
end

-- Tier 1: Light camera shake (0.15 < 35 studs), no hitstop
function CameraJuice.PlayTier1(epicenter: Vector3)
	applyCameraShake(epicenter, 0.15, 35, 0.24)
end

-- Tier 2: Subtle shake (<= 0.24) + caster/target Highlight rim flash
function CameraJuice.PlayTier2(epicenter: Vector3, modelToHighlight: Model?, flashColor: Color3?)
	applyCameraShake(epicenter, 0.24, 70, 0.26)
	if modelToHighlight then
		applyHighlightFlash(modelToHighlight, flashColor or Color3.fromRGB(118, 224, 255), 0.14)
	end
end

-- Tier 3: Brief shake (<= 0.30) + 0.055s hitstop, zero FOV zoom
function CameraJuice.PlayTier3(
	epicenter: Vector3,
	modelToHighlight: Model?,
	flashColor: Color3?,
	onHitstopResume: (() -> ())?
)
	applyCameraShake(epicenter, 0.30, 110, 0.32)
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
