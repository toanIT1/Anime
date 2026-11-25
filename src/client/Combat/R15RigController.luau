--!strict

local TweenService = game:GetService("TweenService")

local R15RigController = {}

export type RigRecord = {
	Model: Model,
	Motors: { [string]: Motor6D },
	DefaultC0: { [string]: CFrame },
	AnimConstraints: { [string]: AnimationConstraint },
	Attachments: { [string]: Attachment },
	ActiveTweens: { Tween },
	ActiveToken: number,
	IsCasting: boolean,
}

local R15_JOINT_NAMES: { string } = {
	"Root",
	"Waist",
	"Neck",
	"LeftShoulder",
	"LeftElbow",
	"LeftWrist",
	"RightShoulder",
	"RightElbow",
	"RightWrist",
	"LeftHip",
	"LeftKnee",
	"LeftAnkle",
	"RightHip",
	"RightKnee",
	"RightAnkle",
}

local R15_ATTACHMENT_NAMES: { string } = {
	"RootRigAttachment",
	"WaistCenterAttachment",
	"FaceFrontAttachment",
	"LeftGripAttachment",
	"RightGripAttachment",
	"LeftFootAttachment",
	"RightFootAttachment",
}

-- Weak-key table so destroyed unit models do not leak memory
local rigCache: { [Model]: RigRecord } = setmetatable({}, { __mode = "k" }) :: any

local function isValidR15JointName(name: string): boolean
	for _, jName in ipairs(R15_JOINT_NAMES) do
		if jName == name then
			return true
		end
	end
	return false
end

local function isValidAttachmentName(name: string): boolean
	for _, aName in ipairs(R15_ATTACHMENT_NAMES) do
		if aName == name then
			return true
		end
	end
	return false
end

function R15RigController.InspectRig(model: Model): RigRecord?
	if not model or not model:IsA("Model") then
		return nil
	end

	local existing = rigCache[model]
	if existing then
		return existing
	end

	local motors: { [string]: Motor6D } = {}
	local defaultC0: { [string]: CFrame } = {}
	local animConstraints: { [string]: AnimationConstraint } = {}
	local attachments: { [string]: Attachment } = {}

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("Motor6D") then
			local mName = desc.Name
			if isValidR15JointName(mName) and not motors[mName] then
				motors[mName] = desc
				defaultC0[mName] = desc.C0
			elseif mName == "RootJoint" and not motors.Root then
				motors.Root = desc
				defaultC0.Root = desc.C0
			elseif mName == "Left Shoulder" and not motors.LeftShoulder then
				motors.LeftShoulder = desc
				defaultC0.LeftShoulder = desc.C0
			elseif mName == "Right Shoulder" and not motors.RightShoulder then
				motors.RightShoulder = desc
				defaultC0.RightShoulder = desc.C0
			elseif mName == "Left Hip" and not motors.LeftHip then
				motors.LeftHip = desc
				defaultC0.LeftHip = desc.C0
			elseif mName == "Right Hip" and not motors.RightHip then
				motors.RightHip = desc
				defaultC0.RightHip = desc.C0
			end
		elseif desc:IsA("AnimationConstraint") then
			local acName = desc.Name
			if isValidR15JointName(acName) and not animConstraints[acName] then
				desc.IsKinematic = true
				desc.Enabled = true
				animConstraints[acName] = desc
			end
		elseif desc:IsA("Attachment") then
			if isValidAttachmentName(desc.Name) and not attachments[desc.Name] then
				attachments[desc.Name] = desc
			end
		end
	end

	local record: RigRecord = {
		Model = model,
		Motors = motors,
		DefaultC0 = defaultC0,
		AnimConstraints = animConstraints,
		Attachments = attachments,
		ActiveTweens = {},
		ActiveToken = 0,
		IsCasting = false,
	}
	rigCache[model] = record
	return record
end

function R15RigController.GetScale(model: Model): number
	local ok, scale = pcall(function()
		return model:GetScale()
	end)
	if ok and type(scale) == "number" and scale > 0 then
		return math.clamp(scale, 0.15, 3.0)
	end
	return 1.0
end

function R15RigController.GetAttachmentWorldPos(model: Model, attachmentName: string): Vector3?
	local rec = R15RigController.InspectRig(model)
	if not rec then
		return nil
	end
	local att = rec.Attachments[attachmentName]
	if att and att.Parent then
		return att.WorldPosition
	end
	return nil
end

function R15RigController.GetHandsMidpoint(model: Model): Vector3
	local rec = R15RigController.InspectRig(model)
	if rec then
		local rGrip = rec.Attachments.RightGripAttachment
		local lGrip = rec.Attachments.LeftGripAttachment
		if rGrip and lGrip and rGrip.Parent and lGrip.Parent then
			return (rGrip.WorldPosition + lGrip.WorldPosition) * 0.5
		elseif rGrip and rGrip.Parent then
			return rGrip.WorldPosition
		elseif lGrip and lGrip.Parent then
			return lGrip.WorldPosition
		end
	end

	local rHand = model:FindFirstChild("RightHand", true) or model:FindFirstChild("Right Arm", true)
	local lHand = model:FindFirstChild("LeftHand", true) or model:FindFirstChild("Left Arm", true)
	if rHand and rHand:IsA("BasePart") and lHand and lHand:IsA("BasePart") then
		return (rHand.Position + lHand.Position) * 0.5
	end

	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position + root.CFrame.LookVector * (1.2 * R15RigController.GetScale(model))
	end
	return model:GetPivot().Position
end

function R15RigController.GetFootGroundPosition(model: Model): Vector3
	local rec = R15RigController.InspectRig(model)
	local scale = R15RigController.GetScale(model)
	if rec then
		local lFoot = rec.Attachments.LeftFootAttachment
		local rFoot = rec.Attachments.RightFootAttachment
		if lFoot and rFoot and lFoot.Parent and rFoot.Parent then
			return Vector3.new(
				(lFoot.WorldPosition.X + rFoot.WorldPosition.X) * 0.5,
				math.min(lFoot.WorldPosition.Y, rFoot.WorldPosition.Y),
				(lFoot.WorldPosition.Z + rFoot.WorldPosition.Z) * 0.5
			)
		elseif lFoot and lFoot.Parent then
			return lFoot.WorldPosition
		elseif rFoot and rFoot.Parent then
			return rFoot.WorldPosition
		end
	end

	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position - Vector3.new(0, 2.7 * scale, 0)
	end
	return model:GetPivot().Position - Vector3.new(0, 2.5 * scale, 0)
end

function R15RigController.ResetTransforms(model: Model)
	local rec = R15RigController.InspectRig(model)
	if not rec then
		return
	end
	for _, motor in pairs(rec.Motors) do
		if motor and motor.Parent then
			motor.Transform = CFrame.identity
		end
	end
	for _, ac in pairs(rec.AnimConstraints) do
		if ac and ac.Parent then
			ac.Transform = CFrame.identity
		end
	end
end

local function cancelTweens(rec: RigRecord)
	for _, tw in ipairs(rec.ActiveTweens) do
		pcall(function()
			tw:Cancel()
		end)
	end
	table.clear(rec.ActiveTweens)
end

local function scaleOffsetCF(offsetCF: CFrame, rigScale: number): CFrame
	local pos = offsetCF.Position * rigScale
	local rot = offsetCF - offsetCF.Position
	return CFrame.new(pos) * rot
end

function R15RigController.TweenPose(
	model: Model,
	pose: { [string]: CFrame },
	duration: number,
	easingStyle: Enum.EasingStyle,
	easingDirection: Enum.EasingDirection
)
	local rec = R15RigController.InspectRig(model)
	if not rec then
		return
	end

	cancelTweens(rec)
	R15RigController.ResetTransforms(model)

	local scale = R15RigController.GetScale(model)
	local safeDuration = math.max(0.01, duration)
	local tweenInfo = TweenInfo.new(safeDuration, easingStyle, easingDirection)

	for jointName, offsetCF in pairs(pose) do
		local motor = rec.Motors[jointName]
		local baseC0 = rec.DefaultC0[jointName]
		local ac = rec.AnimConstraints[jointName]
		local scaledOffset = scaleOffsetCF(offsetCF, scale)
		if motor and motor.Parent and baseC0 then
			local targetC0 = baseC0 * scaledOffset
			local ok, tw = pcall(function()
				return TweenService:Create(motor, tweenInfo, { C0 = targetC0 })
			end)
			if ok and tw then
				table.insert(rec.ActiveTweens, tw)
				tw:Play()
			else
				motor.C0 = targetC0
			end
		elseif ac and ac.Parent then
			ac.IsKinematic = true
			ac.Enabled = true
			local ok, tw = pcall(function()
				return TweenService:Create(ac, tweenInfo, { Transform = scaledOffset })
			end)
			if ok and tw then
				table.insert(rec.ActiveTweens, tw)
				tw:Play()
			else
				ac.Transform = scaledOffset
			end
		end
	end
end

function R15RigController.ApplyPoseInstant(model: Model, pose: { [string]: CFrame })
	local rec = R15RigController.InspectRig(model)
	if not rec then
		return
	end

	cancelTweens(rec)
	R15RigController.ResetTransforms(model)

	local scale = R15RigController.GetScale(model)
	for jointName, offsetCF in pairs(pose) do
		local motor = rec.Motors[jointName]
		local baseC0 = rec.DefaultC0[jointName]
		local ac = rec.AnimConstraints[jointName]
		local scaledOffset = scaleOffsetCF(offsetCF, scale)
		if motor and motor.Parent and baseC0 then
			motor.C0 = baseC0 * scaledOffset
		elseif ac and ac.Parent then
			ac.IsKinematic = true
			ac.Enabled = true
			ac.Transform = scaledOffset
		end
	end
end

function R15RigController.RestoreDefaultC0(model: Model, tweenDuration: number?)
	local rec = R15RigController.InspectRig(model)
	if not rec then
		return
	end

	cancelTweens(rec)

	local dur = tweenDuration or 0
	if dur <= 0.01 then
		R15RigController.ResetTransforms(model)
		for jointName, baseC0 in pairs(rec.DefaultC0) do
			local motor = rec.Motors[jointName]
			if motor and motor.Parent then
				motor.C0 = baseC0
			end
		end
		return
	end

	local tweenInfo = TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	for jointName, baseC0 in pairs(rec.DefaultC0) do
		local motor = rec.Motors[jointName]
		if motor and motor.Parent then
			motor.Transform = CFrame.identity
			local ok, tw = pcall(function()
				return TweenService:Create(motor, tweenInfo, { C0 = baseC0 })
			end)
			if ok and tw then
				table.insert(rec.ActiveTweens, tw)
				tw:Play()
			else
				motor.C0 = baseC0
			end
		end
	end
	for _, ac in pairs(rec.AnimConstraints) do
		if ac and ac.Parent then
			local ok, tw = pcall(function()
				return TweenService:Create(ac, tweenInfo, { Transform = CFrame.identity })
			end)
			if ok and tw then
				table.insert(rec.ActiveTweens, tw)
				tw:Play()
			else
				ac.Transform = CFrame.identity
			end
		end
	end
end

function R15RigController.NextCastToken(model: Model): number
	local rec = R15RigController.InspectRig(model)
	if not rec then
		return 1
	end
	rec.ActiveToken += 1
	rec.IsCasting = true
	return rec.ActiveToken
end

function R15RigController.GetCurrentToken(model: Model): number
	local rec = rigCache[model]
	return if rec then rec.ActiveToken else 0
end

function R15RigController.SetCasting(model: Model, casting: boolean)
	local rec = rigCache[model]
	if rec then
		rec.IsCasting = casting
	end
end

function R15RigController.IsCasting(model: Model): boolean
	local rec = rigCache[model]
	return rec ~= nil and rec.IsCasting == true
end

function R15RigController.CancelActiveSkill(model: Model)
	local rec = rigCache[model]
	if not rec then
		return
	end
	rec.ActiveToken += 1
	rec.IsCasting = false
	cancelTweens(rec)
	R15RigController.RestoreDefaultC0(model, 0)
end

return R15RigController
