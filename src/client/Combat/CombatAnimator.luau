--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local SkillRegistry = require(ReplicatedStorage.Shared.SkillRegistry)

local CombatFolder = script.Parent
local R15RigController = require(CombatFolder.R15RigController)
local VFXEngine = require(CombatFolder.VFXEngine)
local CameraJuice = require(CombatFolder.CameraJuice)

local CombatAnimator = {}

function CombatAnimator.IsUnitCasting(model: Model): boolean
	return R15RigController.IsCasting(model)
end

function CombatAnimator.CancelUnitSkill(model: Model)
	R15RigController.CancelActiveSkill(model)
end

local function isTokenAlive(model: Model, token: number): boolean
	return model.Parent ~= nil and R15RigController.GetCurrentToken(model) == token
end

-- Spawns the DB_Goku Super Kamehameha 3D procedural VFX timeline (0.05s -> 1.05s)
local function playKamehamehaVFX(
	model: Model,
	token: number,
	skillData: SkillRegistry.UnitSkillData,
	targetPos: Vector3
)
	local palette = skillData.Palette
	local coreColor = palette.Core
	local blueColor = palette.Primary
	local deepBlue = palette.Secondary
	local vfxFolder = VFXEngine.GetTempFolder()

	local rigScale = R15RigController.GetScale(model)
	-- Scale charge sphere proportionally around 2.2 studs at full preview size (or crisp visible minimum on compact squad rigs)
	local visualScale = math.clamp(rigScale, 0.55, 1.4)
	local chargeTargetSize = 2.2 * visualScale

	-- 0.05s -> 0.42s: Charge Phase VFX
	task.delay(0.05, function()
		if not isTokenAlive(model, token) then
			return
		end

		local chargeModel = Instance.new("Model")
		chargeModel.Name = "VFX_KamehamehaCharge"
		chargeModel.Parent = vfxFolder

		local initPos = R15RigController.GetHandsMidpoint(model)
		local coreSphere = Instance.new("Part")
		coreSphere.Name = "ChargeCoreSphere"
		coreSphere.Shape = Enum.PartType.Ball
		coreSphere.Size = Vector3.new(0.45, 0.45, 0.45)
		coreSphere.Position = initPos
		coreSphere.Color = coreColor:Lerp(blueColor, 0.45)
		coreSphere.Material = Enum.Material.Neon
		coreSphere.Transparency = 0.28
		coreSphere.Anchored = true
		coreSphere.CanCollide = false
		coreSphere.CanQuery = false
		coreSphere.CanTouch = false
		coreSphere.CastShadow = false
		coreSphere.Parent = chargeModel

		local outerShell = Instance.new("Part")
		outerShell.Name = "ChargeOuterSphere"
		outerShell.Shape = Enum.PartType.Ball
		outerShell.Size = Vector3.new(0.7, 0.7, 0.7)
		outerShell.Position = initPos
		outerShell.Color = blueColor
		outerShell.Material = Enum.Material.Neon
		outerShell.Transparency = 0.48
		outerShell.Anchored = true
		outerShell.CanCollide = false
		outerShell.CanQuery = false
		outerShell.CanTouch = false
		outerShell.CastShadow = false
		outerShell.Parent = chargeModel

		local pointLight = Instance.new("PointLight")
		pointLight.Color = blueColor
		pointLight.Range = 20
		pointLight.Brightness = 1.4
		pointLight.Shadows = false
		pointLight.Parent = coreSphere

		-- Ground shockwave ring + subtle crack around Goku's feet during charge gather
		local footPos = R15RigController.GetFootGroundPosition(model)
		VFXEngine.SpawnShockwaveRing(
			CFrame.new(footPos + Vector3.new(0, 0.15, 0)),
			1.5 * visualScale,
			8.5 * visualScale,
			0.32 * visualScale,
			blueColor,
			0.38,
			14
		)
		VFXEngine.SpawnGroundCrack(footPos, 4.2 * visualScale, 6, blueColor, 0.85)

		-- 24 thin inward-sucking Neon energy rays converging into the hands
		local rayCount = math.max(8, math.floor(24 * VFXEngine.GetQualityScale() + 0.5))
		for r = 1, rayCount do
			local theta = math.random() * math.pi * 2
			local phi = (math.random() - 0.5) * math.pi * 0.85
			local dist = (4.5 + math.random() * 4.5) * visualScale
			local dirVec = Vector3.new(math.cos(theta) * math.cos(phi), math.sin(phi), math.sin(theta) * math.cos(phi))
			local startPos = initPos + dirVec * dist

			local ray = Instance.new("Part")
			ray.Name = "SuckInRay_" .. tostring(r)
			ray.Size = Vector3.new(0.11 * visualScale, 0.11 * visualScale, (1.8 + math.random() * 1.4) * visualScale)
			ray.CFrame = CFrame.lookAt(startPos, initPos)
			ray.Color = if r % 3 == 0 then coreColor else blueColor
			ray.Material = Enum.Material.Neon
			ray.Transparency = 0.15
			ray.Anchored = true
			ray.CanCollide = false
			ray.CanQuery = false
			ray.CanTouch = false
			ray.CastShadow = false
			ray.Parent = chargeModel

			local rayDelay = ((r - 1) / rayCount) * 0.14
			task.delay(rayDelay, function()
				if not ray.Parent then
					return
				end
				local curHands = R15RigController.GetHandsMidpoint(model)
				TweenService:Create(ray, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					CFrame = CFrame.lookAt(curHands, startPos),
					Size = Vector3.new(0.04, 0.04, 0.35),
					Transparency = 1,
				}):Play()
			end)
		end

		-- Track hands midpoint + pulse energy ball every frame from 0.05s -> 0.43s
		local chargeStart = os.clock()
		local chargeConn: RBXScriptConnection
		chargeConn = RunService.Heartbeat:Connect(function()
			if not chargeModel.Parent or not isTokenAlive(model, token) then
				chargeConn:Disconnect()
				return
			end
			local t = math.clamp((os.clock() - chargeStart) / 0.38, 0, 1)
			local handsPos = R15RigController.GetHandsMidpoint(model)
			local pulse = 1 + 0.14 * math.sin((os.clock() - chargeStart) * 34)
			local curCore = (0.45 + (chargeTargetSize * 0.68 - 0.45) * t) * pulse
			local curShell = (0.7 + (chargeTargetSize - 0.7) * t) * pulse

			coreSphere.Position = handsPos
			coreSphere.Size = Vector3.new(curCore, curCore, curCore)
			outerShell.Position = handsPos
			outerShell.Size = Vector3.new(curShell, curShell, curShell)

			if t >= 1 then
				chargeConn:Disconnect()
			end
		end)

		Debris:AddItem(chargeModel, 0.41)
	end)

	-- 0.44s -> 0.88s: Fire & Sustain Beam + Sliding Shockwave Rings + Hip Wind Streams
	task.delay(0.44, function()
		if not isTokenAlive(model, token) then
			return
		end

		local handOrigin = R15RigController.GetHandsMidpoint(model)
		local toTarget = targetPos - handOrigin
		local beamDir = if toTarget.Magnitude > 0.5 then toTarget.Unit else Vector3.new(0, 0, -1)
		local beamTarget = if toTarget.Magnitude >= 8 then targetPos else handOrigin + beamDir * 28
		local beamCF = CFrame.lookAt(handOrigin, beamTarget)

		-- Dual-layer Core Beam: InnerCore = 1.8 studs (#FFFFFF), OuterShell = 3.2 studs (#0EA5E9)
		VFXEngine.SpawnCoreBeam(
			handOrigin,
			beamTarget,
			1.8 * visualScale,
			3.2 * visualScale,
			coreColor,
			blueColor,
			0.46
		)

		-- Camera juice (Tier 1)
		CameraJuice.TriggerForTier(skillData.Tier, handOrigin, model, blueColor)

		-- 5 layered ShockwaveRings sliding forward along the beam shaft
		for i = 1, 5 do
			local delayOffset = (i - 1) * 0.065
			task.delay(delayOffset, function()
				if not isTokenAlive(model, token) then
					return
				end
				local ringDist = (2.5 + (i - 1) * 4.5) * visualScale
				local ringPos = handOrigin + beamDir * math.min(ringDist, (beamTarget - handOrigin).Magnitude * 0.8)
				local ringCF = CFrame.lookAt(ringPos, ringPos + beamDir) * CFrame.Angles(math.rad(90), 0, 0)
				VFXEngine.SpawnShockwaveRing(
					ringCF,
					1.6 * visualScale,
					(5.5 + i * 0.9) * visualScale,
					0.36 * visualScale,
					if i % 2 == 0 then deepBlue else blueColor,
					0.30,
					14
				)
			end)
		end

		-- 2 white wind Beam streams whipping backward past Goku's hips
		local windModel = Instance.new("Model")
		windModel.Name = "VFX_KamehamehaWindStreams"
		windModel.Parent = vfxFolder

		local hipCenter = handOrigin - beamDir * (1.1 * visualScale)
		for _, side in ipairs({ -1, 1 }) do
			local sideOffset = beamCF.RightVector * (side * 1.45 * visualScale)
			local p0 = Instance.new("Part")
			p0.Name = "WindStart_" .. tostring(side)
			p0.Size = Vector3.new(0.2, 0.2, 0.2)
			p0.CFrame = CFrame.new(hipCenter + sideOffset + beamDir * (2.2 * visualScale))
			p0.Transparency = 1
			p0.Anchored = true
			p0.CanCollide = false
			p0.CanQuery = false
			p0.CanTouch = false
			p0.Parent = windModel

			local p1 = Instance.new("Part")
			p1.Name = "WindEnd_" .. tostring(side)
			p1.Size = Vector3.new(0.2, 0.2, 0.2)
			p1.CFrame = CFrame.new(hipCenter + sideOffset * 2.2 - beamDir * (7.5 * visualScale) + Vector3.new(0, 1.1, 0))
			p1.Transparency = 1
			p1.Anchored = true
			p1.CanCollide = false
			p1.CanQuery = false
			p1.CanTouch = false
			p1.Parent = windModel

			local a0 = Instance.new("Attachment")
			a0.Parent = p0
			local a1 = Instance.new("Attachment")
			a1.Parent = p1

			local beam = Instance.new("Beam")
			beam.Attachment0 = a0
			beam.Attachment1 = a1
			beam.FaceCamera = true
			beam.LightEmission = 0.62
			beam.Segments = 14
			beam.CurveSize0 = 2.4 * side
			beam.CurveSize1 = -1.8 * side
			beam.Width0 = 0.95 * visualScale
			beam.Width1 = 0.15 * visualScale
			beam.Color = ColorSequence.new(coreColor:Lerp(blueColor, 0.35), blueColor)
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.85),
				NumberSequenceKeypoint.new(0.25, 0.32),
				NumberSequenceKeypoint.new(1, 1.0),
			})
			beam.Parent = p0
		end
		Debris:AddItem(windModel, 0.45)

		-- 0.48s (0.04s after fire): Massive Impact Explosion at TargetPos
		task.delay(0.04, function()
			if not VFXEngine.IsWithinCameraRange(beamTarget) then
				return
			end

			local impactModel = Instance.new("Model")
			impactModel.Name = "VFX_KamehamehaImpact"
			impactModel.Parent = vfxFolder

			-- 13-stud translucent blue-cyan impact dome (no opaque white flashbang)
			local innerBlast = Instance.new("Part")
			innerBlast.Name = "ImpactBlastInner"
			innerBlast.Shape = Enum.PartType.Ball
			innerBlast.Size = Vector3.new(2.6, 2.6, 2.6)
			innerBlast.Position = beamTarget
			innerBlast.Color = coreColor:Lerp(blueColor, 0.45)
			innerBlast.Material = Enum.Material.Neon
			innerBlast.Transparency = 0.42
			innerBlast.Anchored = true
			innerBlast.CanCollide = false
			innerBlast.CanQuery = false
			innerBlast.CanTouch = false
			innerBlast.CastShadow = false
			innerBlast.Parent = impactModel

			local outerBlast = Instance.new("Part")
			outerBlast.Name = "ImpactBlastOuter"
			outerBlast.Shape = Enum.PartType.Ball
			outerBlast.Size = Vector3.new(3.4, 3.4, 3.4)
			outerBlast.Position = beamTarget
			outerBlast.Color = blueColor
			outerBlast.Material = Enum.Material.Neon
			outerBlast.Transparency = 0.48
			outerBlast.Anchored = true
			outerBlast.CanCollide = false
			outerBlast.CanQuery = false
			outerBlast.CanTouch = false
			outerBlast.CastShadow = false
			outerBlast.Parent = impactModel

			local blastGrow = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			TweenService:Create(innerBlast, blastGrow, { Size = Vector3.new(8.5, 8.5, 8.5) }):Play()
			TweenService:Create(outerBlast, blastGrow, { Size = Vector3.new(13.0, 13.0, 13.0) }):Play()

			task.delay(0.20, function()
				if not impactModel.Parent then
					return
				end
				local blastFade = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				TweenService:Create(innerBlast, blastFade, { Size = Vector3.new(10.5, 10.5, 10.5), Transparency = 1 }):Play()
				TweenService:Create(outerBlast, blastFade, { Size = Vector3.new(15.0, 15.0, 15.0), Transparency = 1 }):Play()
			end)

			-- 18-stud Ground Shockwave Ring + ImpactStar + AnimeSmoke + Scattering Spark Bars
			VFXEngine.SpawnShockwaveRing(CFrame.new(beamTarget + Vector3.new(0, 0.25, 0)), 2.5, 18.0, 0.72, blueColor, 0.42, 14)
			VFXEngine.SpawnImpactStar(beamTarget, 10.5, coreColor:Lerp(blueColor, 0.45), blueColor, 0.36)
			VFXEngine.SpawnAnimeSmoke(beamTarget, 8, 7.5, 3.4, Color3.fromRGB(205, 220, 245), 0.55)
			VFXEngine.SpawnGroundCrack(beamTarget, 7.5, 8, blueColor, 1.05)

			local sparkCount = math.max(5, math.floor(12 * VFXEngine.GetQualityScale() + 0.5))
			for s = 1, sparkCount do
				local ang = (s - 1) * ((math.pi * 2) / sparkCount) + math.random() * 0.3
				local pitch = 0.2 + math.random() * 0.75
				local sDir = Vector3.new(math.cos(ang) * math.cos(pitch), math.sin(pitch), math.sin(ang) * math.cos(pitch)).Unit
				local spark = Instance.new("Part")
				spark.Name = "ImpactSpark_" .. tostring(s)
				spark.Size = Vector3.new(0.28, 0.28, 2.2)
				spark.CFrame = CFrame.lookAt(beamTarget + sDir * 2.0, beamTarget + sDir * 8.0)
				spark.Color = if s % 2 == 0 then coreColor:Lerp(blueColor, 0.35) else blueColor
				spark.Material = Enum.Material.Neon
				spark.Transparency = 0.25
				spark.Anchored = true
				spark.CanCollide = false
				spark.CanQuery = false
				spark.CanTouch = false
				spark.CastShadow = false
				spark.Parent = impactModel

				TweenService:Create(spark, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					CFrame = CFrame.lookAt(beamTarget + sDir * (9.0 + math.random() * 5.0), beamTarget + sDir * 18.0),
					Size = Vector3.new(0.08, 0.08, 0.5),
					Transparency = 1,
				}):Play()
			end

			Debris:AddItem(impactModel, 0.52)
		end)
	end)
end

function CombatAnimator.PlayUnitSkill(
	model: Model,
	unitId: string,
	targetPos: Vector3,
	onLockLocomotion: ((boolean) -> ())?
)
	if not model or not model.Parent then
		return
	end

	local skillData = SkillRegistry.Get(unitId)
	if not skillData then
		return
	end

	-- Cancel any overlapping skill animation on this rig cleanly
	R15RigController.CancelActiveSkill(model)
	local token = R15RigController.NextCastToken(model)
	R15RigController.ResetTransforms(model)

	if onLockLocomotion then
		onLockLocomotion(true)
	end

	-- Schedule Keyframe Poses
	for _, kf in ipairs(skillData.Keyframes) do
		task.delay(kf.Time, function()
			if not isTokenAlive(model, token) then
				return
			end
			R15RigController.TweenPose(model, kf.Pose, kf.Duration, kf.EasingStyle, kf.EasingDirection)

			-- Optional Micro-Recoil Vibration loop during Sustain phase (+/- 0.07 studs every 0.04s)
			if kf.MicroShakeAmp and kf.MicroShakeAmp > 0 then
				local amp = kf.MicroShakeAmp
				local stepDt = kf.MicroShakeFreq or 0.04
				local steps = math.max(1, math.floor(kf.Duration / stepDt))
				local rec = R15RigController.InspectRig(model)
				local rigScale = R15RigController.GetScale(model)
				task.spawn(function()
					for st = 1, steps do
						if not isTokenAlive(model, token) then
							return
						end
						if rec then
							local sign = if st % 2 == 0 then 1 else -1
							local jitterPos = Vector3.new(0, sign * amp * 0.5 * rigScale, sign * amp * rigScale)
							for _, jName in ipairs({ "Waist", "RightShoulder", "LeftShoulder" }) do
								local motor = rec.Motors[jName]
								local baseC0 = rec.DefaultC0[jName]
								local poseOffset = kf.Pose[jName]
								if motor and motor.Parent and baseC0 and poseOffset then
									local scaledPose = CFrame.new(poseOffset.Position * rigScale) * (poseOffset - poseOffset.Position)
									motor.C0 = baseC0 * scaledPose * CFrame.new(jitterPos)
								end
							end
						end
						task.wait(stepDt)
					end
				end)
			end
		end)
	end

	-- Schedule Character VFX Preset
	if skillData.VFXPreset == "DB_Goku_Kamehameha" then
		playKamehamehaVFX(model, token, skillData, targetPos)
	end

	-- Final Guarantee Cleanup & Unlock Locomotion
	task.delay(skillData.Duration + 0.02, function()
		if not model.Parent then
			return
		end
		if R15RigController.GetCurrentToken(model) == token then
			R15RigController.SetCasting(model, false)
			R15RigController.RestoreDefaultC0(model, 0.06)
			if onLockLocomotion then
				onLockLocomotion(false)
			end
		end
	end)
end

return CombatAnimator
