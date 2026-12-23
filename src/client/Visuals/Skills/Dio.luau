--!strict
-- Dio — The World (2.60s, HitTimings: {0.55, 0.95, 1.35, 1.75, 2.10}, Range: 13, Domain)
-- v3 AAA Overhaul: Iconic JoJo WRYYY arch -> Bespoke Open Cloud DioClockFace + 3D Ticking/Freezing Clock Hands ->
-- 12 Sculpted 3D AAA_ThrowingKnife stiletto knives frozen mid-air -> Simultaneous Time-Resume execution blast!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 2.60
local GOLD = Color3.fromRGB(255, 206, 46)
local PALE_GOLD = Color3.fromRGB(255, 246, 178)
local AMBER = Color3.fromRGB(215, 140, 18)
local VOID = Color3.fromRGB(22, 16, 8)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Sweep the left hand across the chest with chin raised
	{
		Time = 0.18, HoverY = -0.16, LungeZ = -0.049,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.086, 0, 0),
			Root = Vector3.new(1, -15, -5),
			Waist = Vector3.new(9, -17, 10),
			Neck = Vector3.new(12, 29, -5),
			LeftHip = Vector3.new(26.257, 29.038, -13.112),
			LeftKnee = Vector3.new(-36.21, 0, 0),
			LeftAnkle = Vector3.new(10.237, -5.757, 3.661),
			RightHip = Vector3.new(24.741, 0.871, 5.946),
			RightKnee = Vector3.new(-53.226, 0, 0),
			RightAnkle = Vector3.new(27.593, 5.708, -0.48),
			LeftShoulder = Vector3.new(45.566, -23.955, 19.246),
			LeftElbow = Vector3.new(91.014, 0, 0),
			LeftWrist = Vector3.new(13, 0, 0),
			RightShoulder = Vector3.new(-9.722, 32.669, 51.267),
			RightElbow = Vector3.new(89.293, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Throw the right shoulder open before time stops
	{
		Time = 0.4, HoverY = -0.246, LungeZ = -0.111,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.123, 0, 0),
			Root = Vector3.new(5, -19, -8),
			Waist = Vector3.new(16, -10, 10),
			Neck = Vector3.new(12, 25, -3),
			LeftHip = Vector3.new(17.761, 29.186, -20.158),
			LeftKnee = Vector3.new(-21.738, 0, 0),
			LeftAnkle = Vector3.new(-1.948, -5.779, 16.184),
			RightHip = Vector3.new(24.77, 13.543, 20.102),
			RightKnee = Vector3.new(-62.159, 0, 0),
			RightAnkle = Vector3.new(31.737, 5.792, -14.524),
			LeftShoulder = Vector3.new(32.16, 12.967, -30.93),
			LeftElbow = Vector3.new(137.25, 0, 0),
			LeftWrist = Vector3.new(-13, 0, 0),
			RightShoulder = Vector3.new(-46.53, 46.418, 141.425),
			RightElbow = Vector3.new(42.646, 0, 0),
			RightWrist = Vector3.new(-18, 0, 0),
		}),
	},
	-- The World: suspend the hands at unequal heights
	{
		Time = 0.55, HoverY = -0.197, LungeZ = -0.012, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.086, 0, 0),
			Root = Vector3.new(1, 12, -7),
			Waist = Vector3.new(11, 20, 8),
			Neck = Vector3.new(11, -28, -2),
			LeftHip = Vector3.new(24.837, 1.557, -7.635),
			LeftKnee = Vector3.new(-16.527, 0, 0),
			LeftAnkle = Vector3.new(-8.682, -5.8, 13.027),
			RightHip = Vector3.new(13.914, -23.628, 30.452),
			RightKnee = Vector3.new(-43.366, 0, 0),
			RightAnkle = Vector3.new(33.923, 5.762, -17.836),
			LeftShoulder = Vector3.new(87.27, -9.404, 42.889),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-23, 0, 0),
			RightShoulder = Vector3.new(89.374, -53.124, 127.048),
			RightElbow = Vector3.new(87.654, 0, 0),
			RightWrist = Vector3.new(-16, 0, 0),
		}),
	},
	-- Hold the silhouette against the frozen arena
	{
		Time = 0.72, HoverY = -0.197, LungeZ = -0.012,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.086, 0, 0),
			Root = Vector3.new(1, 12, -7),
			Waist = Vector3.new(11, 20, 8),
			Neck = Vector3.new(10, -27, -2),
			LeftHip = Vector3.new(24.837, 1.557, -7.635),
			LeftKnee = Vector3.new(-16.527, 0, 0),
			LeftAnkle = Vector3.new(-8.682, -5.8, 13.027),
			RightHip = Vector3.new(13.914, -23.628, 30.452),
			RightKnee = Vector3.new(-43.366, 0, 0),
			RightAnkle = Vector3.new(33.923, 5.762, -17.836),
			LeftShoulder = Vector3.new(87.101, -9.684, 42.617),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-23, 0, 0),
			RightShoulder = Vector3.new(-89.17, -125.329, -51.933),
			RightElbow = Vector3.new(90.024, 0, 0),
			RightWrist = Vector3.new(-15, 0, 0),
		}),
	},
	-- Place the first row of knives with a small wrist lift
	{
		Time = 0.95, HoverY = -0.209, LungeZ = 0.074,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.123, 0, 0),
			Root = Vector3.new(-4, 9, -6),
			Waist = Vector3.new(2, 15, 7),
			Neck = Vector3.new(5, -19, -1),
			LeftHip = Vector3.new(-0.529, 9.02, -9.629),
			LeftKnee = Vector3.new(-17.955, 0, 0),
			LeftAnkle = Vector3.new(23.245, -5.772, 16.935),
			RightHip = Vector3.new(52.178, -12.84, 22.925),
			RightKnee = Vector3.new(-50.589, 0, 0),
			RightAnkle = Vector3.new(6.465, 5.702, -0.17),
			LeftShoulder = Vector3.new(23.125, -20.3, -7.449),
			LeftElbow = Vector3.new(88.607, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(64.132, 3.836, 15.088),
			RightElbow = Vector3.new(102.135, 0, 0),
			RightWrist = Vector3.new(-16, 0, 0),
		}),
	},
	-- Gesture to the next row without changing balance
	{
		Time = 1.35, HoverY = -0.221, LungeZ = 0.197,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.16, 0, 0),
			Root = Vector3.new(-6, 12, -8),
			Waist = Vector3.new(-2, 15, 6),
			Neck = Vector3.new(8, -21, 1),
			LeftHip = Vector3.new(-1.446, 6.928, -8.876),
			LeftKnee = Vector3.new(-16.527, 0, 0),
			LeftAnkle = Vector3.new(24.974, -5.747, 18.946),
			RightHip = Vector3.new(55.606, -12.066, 27.007),
			RightKnee = Vector3.new(-59.862, 0, 0),
			RightAnkle = Vector3.new(15.303, 5.711, -0.616),
			LeftShoulder = Vector3.new(32.269, -7.785, -9.706),
			LeftElbow = Vector3.new(73.931, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(69.67, 9.266, 6.292),
			RightElbow = Vector3.new(87.664, 0, 0),
			RightWrist = Vector3.new(-25, 0, 0),
		}),
	},
	-- Close the stance and gather for the time release
	{
		Time = 1.75, HoverY = -0.307, LungeZ = 0.074,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.098, 0, 0),
			Root = Vector3.new(-4, -14, -3),
			Waist = Vector3.new(2, -17, 7),
			Neck = Vector3.new(8, 28, -3),
			LeftHip = Vector3.new(0.654, 31.743, -16.032),
			LeftKnee = Vector3.new(-33.954, 0, 0),
			LeftAnkle = Vector3.new(37.767, -5.738, 19.549),
			RightHip = Vector3.new(53.615, -0.657, 2.74),
			RightKnee = Vector3.new(-48.391, 0, 0),
			RightAnkle = Vector3.new(-1.339, 5.684, 0.758),
			LeftShoulder = Vector3.new(44.233, -5.014, -10.059),
			LeftElbow = Vector3.new(142.622, 0, 0),
			LeftWrist = Vector3.new(12, 0, 0),
			RightShoulder = Vector3.new(87.293, 12.255, -32.153),
			RightElbow = Vector3.new(48.51, 0, 0),
			RightWrist = Vector3.new(19, 0, 0),
		}),
	},
	-- Time resumes with a horizontal command from both arms
	{
		Time = 2.1, HoverY = -0.246, LungeZ = 0.344, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.135, 0, 0),
			Root = Vector3.new(-4, 7, -7),
			Waist = Vector3.new(7, 11, 7),
			Neck = Vector3.new(9, -15, -1),
			LeftHip = Vector3.new(-9.34, 12.819, -9.906),
			LeftKnee = Vector3.new(-16.527, 0, 0),
			LeftAnkle = Vector3.new(30.54, -5.731, 20.034),
			RightHip = Vector3.new(50.183, -9.933, 23.222),
			RightKnee = Vector3.new(-63.142, 0, 0),
			RightAnkle = Vector3.new(20.31, 5.738, -2.281),
			LeftShoulder = Vector3.new(78.575, -17.492, -31.989),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-21, 0, 0),
			RightShoulder = Vector3.new(63.942, -23.222, 80.144),
			RightElbow = Vector3.new(71.307, 0, 0),
			RightWrist = Vector3.new(-20, 0, 0),
		}),
	},
	-- Lower only the right arm first
	{
		Time = 2.36, HoverY = -0.148, LungeZ = 0.148,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.074, 0, 0),
			Root = Vector3.new(0, 7, -4),
			Waist = Vector3.new(4, 8, 5),
			Neck = Vector3.new(7, -10, -1),
			LeftHip = Vector3.new(25.711, 9.229, -3.298),
			LeftKnee = Vector3.new(-36.564, 0, 0),
			LeftAnkle = Vector3.new(10.823, -5.748, 2.947),
			RightHip = Vector3.new(9.99, -22.372, 11.654),
			RightKnee = Vector3.new(-41.379, 0, 0),
			RightAnkle = Vector3.new(34.099, 5.763, -4.079),
			LeftShoulder = Vector3.new(38.208, -6.307, -19.875),
			LeftElbow = Vector3.new(85.399, 0, 0),
			LeftWrist = Vector3.new(-13, 0, 0),
			RightShoulder = Vector3.new(-58.961, -27.594, 20.405),
			RightElbow = Vector3.new(109.359, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.021, 0.054, 0.048, 0.01, 0, 0, 0, 0.003, 0.005, 0, 0, 0, 0, 0.009, 0.022,
	0.011, 0, 0, 0, 0, 0, 0, 0.005, 0.044, 0.067, 0.048, 0.008, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.001, 0.001,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0.001, 0.006, 0.01, 0.011, 0.009, 0.001, 0,
	0, 0.004, 0.024, 0.036, 0.031, 0.006, 0, 0, 0, 0.017, 0.044, 0.052, 0.033, 0.012, 0,
}

return {
	UnitId = "Dio",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local _origin, target, _dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end
		AAA.PlayRigTrail(ctx, scope, "LeftHand", 0.33, 0.25, 0.47, PALE_GOLD, AMBER)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 1.85, 0.30, 0.66, PALE_GOLD, GOLD)

		-- Act 1 (0.00s): Dio__ClockDial + 3D Hour/Minute Hands that FREEZE DEAD STILL at 0.55s!
		AAA.SpawnDioClockStage(scope, ctx.VFXFolder, casterFloor, 15.0 * scale, 0.55, 2.35, "Dio__ClockDial")
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 3.2 * scale, 6.8 * scale, PALE_GOLD, GOLD, 1.95)

		-- Act 2 (0.55s): Dio__StoppedTimeDome + CHROMATIC TIME RIPPLE!
		AAA.AtCastTime(ctx, scope, 0.55, function()
			AAA.EmitChromaticRing(scope, ctx.VFXFolder, Vector3.new(ctx.StartPos.X, floorY + 1.2 * scale, ctx.StartPos.Z), 30 * scale, 0.62)
			local command = AAA.GetRigPoint(ctx, "LeftHand", casterFloor + Vector3.yAxis * (3.2 * scale))
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, command, PALE_GOLD, 2.6 * scale, 0.22)
			AAA.SpawnBarrierDomeMesh(scope, ctx.VFXFolder, "Dio__StoppedTimeDome", casterFloor, 2.4 * scale, 13.5 * scale, GOLD, AMBER, 1.55, 0.25)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 2.5 * scale, 18.0 * scale, PALE_GOLD, VOID, 0.52)
		end)

		-- Act 3 (0.95, 1.35, 1.75): 12 Dio__ThrowingKnife + Dio__KnifeFan from RightHand -> Dio__KnifeStreak at 2.00s!
		local waveTimes = { 0.95, 1.35, 1.75 }
		for wIdx, wt in ipairs(waveTimes) do
			AAA.AtCastTime(ctx, scope, wt, function()
				local holdDur = math.max(0.10, 2.00 - wt)
				local throwHand = AAA.GetRigPoint(ctx, "RightHand", casterFloor + Vector3.yAxis * (3.2 * scale))
				local fanCF = CFrame.lookAt(throwHand, target + Vector3.new(0, 0.6 * scale, 0)) * CFrame.Angles(0, 0, math.rad((wIdx - 2) * 18))
				AAA.SpawnBladeClusterMesh(scope, ctx.VFXFolder, "Dio__KnifeFan", fanCF, 2.2 * scale, 4.4 * scale, 5.2 * scale, PALE_GOLD, GOLD, 0.34)
				for k = 1, 4 do
					local idx = (wIdx - 1) * 4 + k
					local ang = (idx / 12) * math.pi * 2
					local h = (1.6 + (idx % 3) * 1.45) * scale
					local ringPos = target + Vector3.new(math.cos(ang) * 7.8 * scale, h - 1.4 * scale, math.sin(ang) * 7.8 * scale)
					AAA.SpawnFlyingWeapon(scope, ctx.VFXFolder, ringPos, target + Vector3.new(0, 0.4 * scale, 0), "Knife", PALE_GOLD, GOLD, 0.85 * scale, 0.12, holdDur, "Dio__ThrowingKnife")
				end
				AAA.EmitCrossGlint(scope, ctx.VFXFolder, target + Vector3.new(0, 1.5 * scale, 0), GOLD, 3.0, 0.18)
			end)
		end

		-- Act 4 (2.02 -> 2.10s): TIME RESUMES! Dio__KnifeStreak + Dio__ResumeTimeCrack + Golden Cross Slashes!
		AAA.AtCastTime(ctx, scope, 2.02, function()
			for s = 1, 3 do
				local ang = (s / 3) * math.pi * 2
				local pStart = target + Vector3.new(math.cos(ang) * 7.8 * scale, 1.0 * scale, math.sin(ang) * 7.8 * scale)
				AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Dio__KnifeStreak", pStart, target + Vector3.new(0, 0.4 * scale, 0), 0.72 * scale, PALE_GOLD, GOLD, 0.24, nil)
			end
		end)
		AAA.AtCastTime(ctx, scope, 2.10, function()
			AAA.PlayImpactFrame(ctx, "SolarBlackSmash", nil, target)
			local baseCF = CFrame.new(target + Vector3.new(0, 1.2 * scale, 0)) * CFrame.Angles(0, flatYaw, 0)
			AAA.SpawnLightningMesh(scope, ctx.VFXFolder, "Dio__ResumeTimeCrack", baseCF * CFrame.Angles(0.28, 0, 0.20), 2.8 * scale, 10.5 * scale, PALE_GOLD, GOLD, 0.46)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, baseCF * CFrame.Angles(0, 0, math.rad(35)), 6.4 * scale, 1.05 * scale, PALE_GOLD, GOLD, VOID, 190, 0.44)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, baseCF * CFrame.Angles(0, 0, math.rad(-35)), 6.4 * scale, 1.05 * scale, PALE_GOLD, AMBER, VOID, 190, 0.44)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 10.0 * scale, PALE_GOLD, GOLD, 0.46)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.5 * scale, 16.5 * scale, GOLD, VOID, 0.50)
			AAA.PlayCameraJuice(ctx, 3, target, GOLD)
		end)
	end,
}
