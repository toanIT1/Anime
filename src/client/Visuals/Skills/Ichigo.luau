--!strict
-- Ichigo — Getsuga Break (2.10s, HitTimings: {0.65, 1.35}, Range: 13, Line)
-- v3 AAA Overhaul: Bankai two-handed high-right Zanpakuto charge -> Sweeping Getsuga Tensho 3D Crescent Wave ->
-- Reverse Rising Cross-Getsuga Break + Obsidian-Crimson Spiritual Helix Blast!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 2.10
local CRIMSON = Color3.fromRGB(238, 28, 56)
local HOT_RED = Color3.fromRGB(255, 88, 108)
local CORE = Color3.fromRGB(255, 236, 240)
local BANKAI_BLACK = Color3.fromRGB(14, 6, 12)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Draw the grip behind the right shoulder
	{
		Time = 0.23, HoverY = -0.258, LungeZ = -0.16,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.111, 0, 0),
			Root = Vector3.new(-4, -19, -7),
			Waist = Vector3.new(-3, -23, 9),
			Neck = Vector3.new(7, 35, -2),
			LeftHip = Vector3.new(41.354, 29.689, -21.469),
			LeftKnee = Vector3.new(-20.759, 0, 0),
			LeftAnkle = Vector3.new(-14.05, -5.774, 5.146),
			RightHip = Vector3.new(28.062, 8.23, 11.74),
			RightKnee = Vector3.new(-62.049, 0, 0),
			RightAnkle = Vector3.new(37.86, 5.798, -8.435),
			LeftShoulder = Vector3.new(72.314, -13.471, 40.255),
			LeftElbow = Vector3.new(91.727, 0, 0),
			LeftWrist = Vector3.new(14, 0, 0),
			RightShoulder = Vector3.new(81.458, 62.026, 30.281),
			RightElbow = Vector3.new(82.014, 0, 0),
			RightWrist = Vector3.new(23, 0, 0),
		}),
	},
	-- Load the blade high with the hands together
	{
		Time = 0.48, HoverY = -0.295, LungeZ = -0.197,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.184, 0, 0),
			Root = Vector3.new(5, -22, -8),
			Waist = Vector3.new(7, -26, 10),
			Neck = Vector3.new(1, 40, -2),
			LeftHip = Vector3.new(29.528, 32.734, -19.91),
			LeftKnee = Vector3.new(-16.527, 0, 0),
			LeftAnkle = Vector3.new(-17.007, -5.794, 7.556),
			RightHip = Vector3.new(24.554, 11.829, 11.564),
			RightKnee = Vector3.new(-71.227, 0, 0),
			RightAnkle = Vector3.new(41.23, 5.783, -6.063),
			LeftShoulder = Vector3.new(1.326, 11.698, 121.353),
			LeftElbow = Vector3.new(71.642, 0, 0),
			LeftWrist = Vector3.new(18, 0, 0),
			RightShoulder = Vector3.new(6.692, 117.994, 113.527),
			RightElbow = Vector3.new(19.391, 0, 0),
			RightWrist = Vector3.new(24, 0, 0),
		}),
	},
	-- The blade breaks over the lead shoulder
	{
		Time = 0.65, HoverY = -0.406, LungeZ = 0.664, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.184, 0, 0),
			Root = Vector3.new(-16, 21, 11),
			Waist = Vector3.new(-10, 23, -9),
			Neck = Vector3.new(21, -37, 0),
			LeftHip = Vector3.new(73.411, -6.245, 3.702),
			LeftKnee = Vector3.new(-65.433, 0, 0),
			LeftAnkle = Vector3.new(6.673, -5.667, -1.571),
			RightHip = Vector3.new(-17.591, -44.25, 1.137),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(40.655, 5.577, -27.051),
			LeftShoulder = Vector3.new(150.816, -42.953, 56.518),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-14, 0, 0),
			RightShoulder = Vector3.new(79.685, 55.106, 30.653),
			RightElbow = Vector3.new(65.022, 0, 0),
			RightWrist = Vector3.new(-16, 0, 0),
		}),
	},
	-- Follow through low without breaking the grip
	{
		Time = 0.84, HoverY = -0.418, LungeZ = 0.775, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.209, 0, 0),
			Root = Vector3.new(-13, 23, 10),
			Waist = Vector3.new(-7, 22, -7),
			Neck = Vector3.new(17, -38, 2),
			LeftHip = Vector3.new(70.065, -7.153, 4.817),
			LeftKnee = Vector3.new(-70.593, 0, 0),
			LeftAnkle = Vector3.new(12.292, -5.675, -1.21),
			RightHip = Vector3.new(-16.224, -45.371, 3.662),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(37.072, 5.584, -26.795),
			LeftShoulder = Vector3.new(85.252, -21.134, 24.456),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-19, 0, 0),
			RightShoulder = Vector3.new(85.249, 11.867, -26.648),
			RightElbow = Vector3.new(17.488, 0, 0),
			RightWrist = Vector3.new(-18, 0, 0),
		}),
	},
	-- Reverse the grip through the low side
	{
		Time = 1.11, HoverY = -0.492, LungeZ = 0.652,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.074, 0, 0),
			Root = Vector3.new(-8, 12, 4),
			Waist = Vector3.new(-3, 20, -6),
			Neck = Vector3.new(9, -28, 1),
			LeftHip = Vector3.new(69.914, -2.092, -5.985),
			LeftKnee = Vector3.new(-73.456, 0, 0),
			LeftAnkle = Vector3.new(11.497, -5.739, 2.354),
			RightHip = Vector3.new(26.735, -22.697, 24.746),
			RightKnee = Vector3.new(-67.867, 0, 0),
			RightAnkle = Vector3.new(50.452, 5.753, -18.514),
			LeftShoulder = Vector3.new(80.224, -23.94, 39.06),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-9, 0, 0),
			RightShoulder = Vector3.new(46.794, 24.759, -15.338),
			RightElbow = Vector3.new(69.886, 0, 0),
			RightWrist = Vector3.new(-12, 0, 0),
		}),
	},
	-- Reverse Getsuga cuts up through the horizon
	{
		Time = 1.35, HoverY = -0.172, LungeZ = 1.082, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.086, 0, 0),
			Root = Vector3.new(-7, -22, -11),
			Waist = Vector3.new(8, -28, 13),
			Neck = Vector3.new(5, 41, -2),
			LeftHip = Vector3.new(15.819, 37.883, -12.569),
			LeftKnee = Vector3.new(-26.208, 0, 0),
			LeftAnkle = Vector3.new(14.847, -5.799, 13.275),
			RightHip = Vector3.new(45.918, 13.568, 6.425),
			RightKnee = Vector3.new(-51.272, 0, 0),
			RightAnkle = Vector3.new(11.516, 5.776, -5.32),
			LeftShoulder = Vector3.new(7.68, 48.22, 106.353),
			LeftElbow = Vector3.new(40.503, 0, 0),
			LeftWrist = Vector3.new(12, 0, 0),
			RightShoulder = Vector3.new(146.154, 48.827, -43.282),
			RightElbow = Vector3.new(17.488, 0, 0),
			RightWrist = Vector3.new(16, 0, 0),
		}),
	},
	-- Keep the grip high as the step lands
	{
		Time = 1.55, HoverY = -0.295, LungeZ = 1.07, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.123, 0, 0),
			Root = Vector3.new(4, -24, -9),
			Waist = Vector3.new(11, -23, 11),
			Neck = Vector3.new(0, 40, -2),
			LeftHip = Vector3.new(15.912, 35.432, -18.862),
			LeftKnee = Vector3.new(-44.256, 0, 0),
			LeftAnkle = Vector3.new(22.919, -5.788, 15.154),
			RightHip = Vector3.new(45.781, 15.791, 4.669),
			RightKnee = Vector3.new(-68.044, 0, 0),
			RightAnkle = Vector3.new(17.996, 5.768, -4.504),
			LeftShoulder = Vector3.new(-9.01, 44.8, 115.103),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(8, 0, 0),
			RightShoulder = Vector3.new(-11.96, 112.363, 122.46),
			RightElbow = Vector3.new(17.488, 0, 0),
			RightWrist = Vector3.new(15, 0, 0),
		}),
	},
	-- Lower the blade into guard
	{
		Time = 1.81, HoverY = -0.209, LungeZ = 0.553,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.049, 0, 0),
			Root = Vector3.new(0, -9, -3),
			Waist = Vector3.new(2, -8, 3),
			Neck = Vector3.new(2, 14, -1),
			LeftHip = Vector3.new(28.802, 21.101, -15.505),
			LeftKnee = Vector3.new(-48.444, 0, 0),
			LeftAnkle = Vector3.new(21.026, -5.787, 6.583),
			RightHip = Vector3.new(27.947, -2.761, 11.511),
			RightKnee = Vector3.new(-55.999, 0, 0),
			RightAnkle = Vector3.new(28.731, 5.782, -5.927),
			LeftShoulder = Vector3.new(42.242, -31.951, 34.642),
			LeftElbow = Vector3.new(72.435, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(38.693, 34.18, -15.96),
			RightElbow = Vector3.new(85.81, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.021, 0.06, 0.082, 0.068, 0.025, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0.04, 0.098, 0.12, 0.041, 0, 0, 0, 0, 0, 0, 0, 0, 0.021, 0.046, 0.044, 0.019,
	0, 0, 0, 0.011, 0.044, 0.083, 0.113, 0.115, 0.054, 0, 0, 0, 0, 0, 0, 0,
	0, 0.003, 0.012, 0.011, 0.001, 0, 0, 0, 0, 0.026, 0.053, 0.065, 0.058, 0.033, 0.012, 0,
}

return {
	UnitId = "Ichigo",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end
		AAA.PlayRigTrail(ctx, scope, "RightHand", 0.47, 0.34, 1.55, HOT_RED, BANKAI_BLACK)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 1.12, 0.32, 1.83, CORE, CRIMSON)

		-- Act 1 (0.00s): Pitch-Black & Crimson Ichigo__BankaiAura!
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 3.4 * scale, 7.2 * scale, CRIMSON, BANKAI_BLACK, 1.45, "Ichigo__BankaiAura")
		AAA.SpawnFlipbookAt(scope, ctx.VFXFolder, origin + Vector3.new(0, 1.2 * scale, 0), "FB_Lightning_2", ColorSequence.new(CRIMSON, BANKAI_BLACK), 9.5 * scale, 0.75, nil, 0.90)

		-- Act 2 (0.65s): OUTWARD GETSUGA TENSHO — Ichigo__GetsugaCrescent + Ichigo__BlackEdgeWake + Ichigo__GroundSlice + Ichigo__ReishiSplinters!
		AAA.AtCastTime(ctx, scope, 0.65, function()
			local grip = AAA.GetRigPoint(ctx, "Hands", origin + dirXZ * (1.6 * scale))
			local midPos = grip + dirXZ * (4.1 * scale)
			local slashCF = CFrame.new(midPos + Vector3.new(0, 1.0 * scale, 0)) * CFrame.Angles(0, flatYaw, math.rad(28))
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, slashCF, 6.4 * scale, 1.10 * scale, HOT_RED, BANKAI_BLACK, CRIMSON, 168, 0.42, "Ichigo__GetsugaCrescent")
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Ichigo__BlackEdgeWake", grip, target, 1.9 * scale, CRIMSON, BANKAI_BLACK, 0.40, nil)
			AAA.SpawnFloorCrackMesh(scope, ctx.VFXFolder, "Ichigo__GroundSlice", casterFloor:Lerp(targetFloor, 0.65), 6.2 * scale, flatYaw, BANKAI_BLACK, CRIMSON, 0.90)
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Ichigo__ReishiSplinters", target + Vector3.new(0, 1.2 * scale, 0), 2.2 * scale, 7.8 * scale, HOT_RED, BANKAI_BLACK, 0.44, nil)
			AAA.SpawnCutLines(scope, ctx.VFXFolder, target + Vector3.new(0, 1.2 * scale, 0), 10, 20 * scale, CRIMSON, BANKAI_BLACK, 0.42)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 7.2 * scale, CORE, CRIMSON, 0.38)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.4 * scale, 13.5 * scale, CRIMSON, BANKAI_BLACK, 0.46)
		end)

		-- Act 3 (1.35s): GETSUGA BREAK FINISHER — Ichigo__GetsugaCrescent + Ichigo__ReverseGetsuga + Ichigo__GroundSlice + Ichigo__ReishiSplinters!
		AAA.AtCastTime(ctx, scope, 1.35, function()
			AAA.PlayImpactFrame(ctx, "OneBitManga", nil, target)
			local grip = AAA.GetRigPoint(ctx, "Hands", origin + dirXZ * (1.6 * scale))
			local baseCF = CFrame.new(target + Vector3.new(0, 1.4 * scale, 0)) * CFrame.Angles(0, flatYaw, 0)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, baseCF * CFrame.Angles(0, 0, math.rad(-32)), 11.8 * scale, 1.80 * scale, CORE, CRIMSON, BANKAI_BLACK, 220, 0.54, "Ichigo__GetsugaCrescent")
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, baseCF * CFrame.Angles(0, 0, math.rad(72)), 11.2 * scale, 1.70 * scale, HOT_RED, BANKAI_BLACK, CRIMSON, 210, 0.54, "Ichigo__GetsugaCrescent")
			AAA.SpawnWaveArcMesh(scope, ctx.VFXFolder, "Ichigo__ReverseGetsuga", baseCF * CFrame.Angles(0.18, 0, math.rad(-20)), 3.2 * scale, 12.2 * scale, 5.2 * scale, HOT_RED, BANKAI_BLACK, 0.50)
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Ichigo__BlackEdgeWake", grip, target + dirXZ * (3.0 * scale), 2.4 * scale, HOT_RED, BANKAI_BLACK, 0.46, nil)
			AAA.SpawnFloorCrackMesh(scope, ctx.VFXFolder, "Ichigo__GroundSlice", targetFloor, 9.6 * scale, flatYaw, BANKAI_BLACK, HOT_RED, 1.05)
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Ichigo__ReishiSplinters", target + Vector3.new(0, 1.8 * scale, 0), 3.4 * scale, 12.8 * scale, CORE, BANKAI_BLACK, 0.56, nil)
			AAA.SpawnHelixColumn(scope, ctx.VFXFolder, targetFloor, 4.6 * scale, 18.0 * scale, CRIMSON, BANKAI_BLACK, 0.62)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 10.2 * scale, CORE, CRIMSON, 0.48)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.8 * scale, 17.0 * scale, CRIMSON, BANKAI_BLACK, 0.54)
			AAA.PlayCameraJuice(ctx, 3, target, CRIMSON)
		end)
	end,
}
