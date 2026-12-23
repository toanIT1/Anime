--!strict
-- Zoro — Three-Sword Crossing / Onigiri (2.00s, HitTimings: {0.55, 0.95, 1.45}, Range: 7, DashThrough)
-- v3 AAA Overhaul: Iconic Onigiri crossed-chest samurai crouch -> Blitz Dash-Through (+4.6 studs) ripping arms wide ->
-- Emerald Tatsumaki corridor cut -> Delayed Triple-Sword 3D AAA_SlashCrescent Purgatory Detonation!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 2.00
local EMERALD = Color3.fromRGB(36, 232, 118)
local LIME = Color3.fromRGB(142, 255, 178)
local CORE = Color3.fromRGB(238, 255, 246)
local INK = Color3.fromRGB(6, 18, 12)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Set the scabbard hand and angle the blade hand low
	{
		Time = 0.19, HoverY = -0.283, LungeZ = -0.16,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.135, 0, 0),
			Root = Vector3.new(-5, -13, -5),
			Waist = Vector3.new(-6, -20, 9),
			Neck = Vector3.new(7, 29, -3),
			LeftHip = Vector3.new(40.497, 17.608, -27.42),
			LeftKnee = Vector3.new(-37.158, 0, 0),
			LeftAnkle = Vector3.new(2.154, -5.781, 16.013),
			RightHip = Vector3.new(35.4, 5.83, 16.552),
			RightKnee = Vector3.new(-61.605, 0, 0),
			RightAnkle = Vector3.new(31.317, 5.798, -13.368),
			LeftShoulder = Vector3.new(-39.83, 19.03, -10.781),
			LeftElbow = Vector3.new(130.811, 0, 0),
			LeftWrist = Vector3.new(-17, 0, 0),
			RightShoulder = Vector3.new(39.91, 23.804, -5.223),
			RightElbow = Vector3.new(77.217, 0, 0),
			RightWrist = Vector3.new(-8, 0, 0),
		}),
	},
	-- Cross both sword lines in front of the chest
	{
		Time = 0.39, HoverY = -0.467, LungeZ = -0.074,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.123, 0, 0),
			Root = Vector3.new(-8, -20, -4),
			Waist = Vector3.new(-9, -17, 6),
			Neck = Vector3.new(12, 31, -2),
			LeftHip = Vector3.new(54.151, 12.022, -39.472),
			LeftKnee = Vector3.new(-66.362, 0, 0),
			LeftAnkle = Vector3.new(18.995, -5.736, 19.727),
			RightHip = Vector3.new(45.742, 13.422, 11.456),
			RightKnee = Vector3.new(-77.007, 0, 0),
			RightAnkle = Vector3.new(39.529, 5.78, -16.114),
			LeftShoulder = Vector3.new(94.268, -54.39, -4.51),
			LeftElbow = Vector3.new(78.835, 0, 0),
			LeftWrist = Vector3.new(12, 0, 0),
			RightShoulder = Vector3.new(147.788, 21.949, -70.696),
			RightElbow = Vector3.new(17.488, 0, 0),
			RightWrist = Vector3.new(-16, 0, 0),
		}),
	},
	-- Onigiri opens two blades from the crossed guard
	{
		Time = 0.55, HoverY = -0.332, LungeZ = 1.033, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.086, 0, 0),
			Root = Vector3.new(-14, 15, 5),
			Waist = Vector3.new(-8, 14, -9),
			Neck = Vector3.new(17, -24, 1),
			LeftHip = Vector3.new(62.793, -2.368, -3.365),
			LeftKnee = Vector3.new(-60.844, 0, 0),
			LeftAnkle = Vector3.new(11.759, -5.745, 2.73),
			RightHip = Vector3.new(-7.297, -37.2, 8.869),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(35.725, 5.695, -22.063),
			LeftShoulder = Vector3.new(101.31, -3.674, -18.882),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-18, 0, 0),
			RightShoulder = Vector3.new(101.595, -10.587, 106.252),
			RightElbow = Vector3.new(24.971, 0, 0),
			RightWrist = Vector3.new(16, 0, 0),
		}),
	},
	-- Re-chamber the right blade behind the shoulder
	{
		Time = 0.74, HoverY = -0.307, LungeZ = 1.008, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.148, 0, 0),
			Root = Vector3.new(-6, -19, -8),
			Waist = Vector3.new(-3, -27, 9),
			Neck = Vector3.new(7, 39, -3),
			LeftHip = Vector3.new(42.229, 25.478, -27.49),
			LeftKnee = Vector3.new(-50.45, 0, 0),
			LeftAnkle = Vector3.new(15.3, -5.799, 13.182),
			RightHip = Vector3.new(31.055, 8.961, 11.981),
			RightKnee = Vector3.new(-67.14, 0, 0),
			RightAnkle = Vector3.new(41.796, 5.799, -8.687),
			LeftShoulder = Vector3.new(-43.635, 124.893, 33.9),
			LeftElbow = Vector3.new(107.673, 0, 0),
			LeftWrist = Vector3.new(-10, 0, 0),
			RightShoulder = Vector3.new(66.644, 50.206, 54.679),
			RightElbow = Vector3.new(82.917, 0, 0),
			RightWrist = Vector3.new(19, 0, 0),
		}),
	},
	-- Cut low across the opposite hip
	{
		Time = 0.95, HoverY = -0.43, LungeZ = 1.66, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.123, 0, 0),
			Root = Vector3.new(-20, 27, 10),
			Waist = Vector3.new(-8, 21, -9),
			Neck = Vector3.new(19, -39, 2),
			LeftHip = Vector3.new(74.935, -9.953, 7.715),
			LeftKnee = Vector3.new(-68.716, 0, 0),
			LeftAnkle = Vector3.new(12.856, -5.756, 3.526),
			RightHip = Vector3.new(13.355, -47.014, 22.131),
			RightKnee = Vector3.new(-39.092, 0, 0),
			RightAnkle = Vector3.new(44.645, 5.609, -25.85),
			LeftShoulder = Vector3.new(73.103, -45.865, -22.099),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-16, 0, 0),
			RightShoulder = Vector3.new(62.17, 43.024, 39.54),
			RightElbow = Vector3.new(74.797, 0, 0),
			RightWrist = Vector3.new(-15, 0, 0),
		}),
	},
	-- Draw both blades back along different paths
	{
		Time = 1.21, HoverY = -0.357, LungeZ = 1.475,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.16, 0, 0),
			Root = Vector3.new(-6, -17, -7),
			Waist = Vector3.new(5, -26, 8),
			Neck = Vector3.new(8, 40, -2),
			LeftHip = Vector3.new(48.141, 20.201, -29.263),
			LeftKnee = Vector3.new(-54.396, 0, 0),
			LeftAnkle = Vector3.new(12.949, -5.798, 13.471),
			RightHip = Vector3.new(36.411, 7.66, 11.25),
			RightKnee = Vector3.new(-72.646, 0, 0),
			RightAnkle = Vector3.new(42.115, 5.798, -8.391),
			LeftShoulder = Vector3.new(82.061, 9.266, 176.62),
			LeftElbow = Vector3.new(120.155, 0, 0),
			LeftWrist = Vector3.new(15, 0, 0),
			RightShoulder = Vector3.new(0.251, 23.321, 118.717),
			RightElbow = Vector3.new(95.23, 0, 0),
			RightWrist = Vector3.new(-12, 0, 0),
		}),
	},
	-- Final three-sword crossing travels down the center
	{
		Time = 1.45, HoverY = -0.43, LungeZ = 2.103, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.025, 0, 0),
			Root = Vector3.new(-19, 4, 1),
			Waist = Vector3.new(-12, 4, -3),
			Neck = Vector3.new(22, -6, 1),
			LeftHip = Vector3.new(69.517, 1.706, -15.015),
			LeftKnee = Vector3.new(-71.999, 0, 0),
			LeftAnkle = Vector3.new(21.537, -5.799, 8.575),
			RightHip = Vector3.new(26.269, -18.4, 23.926),
			RightKnee = Vector3.new(-54.097, 0, 0),
			RightAnkle = Vector3.new(48.988, 5.711, -21.218),
			LeftShoulder = Vector3.new(125.267, -55.709, 22.555),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-16, 0, 0),
			RightShoulder = Vector3.new(106.927, 65.268, 1.789),
			RightElbow = Vector3.new(17.488, 0, 0),
			RightWrist = Vector3.new(-16, 0, 0),
		}),
	},
	-- Spread the blades into a balanced stop
	{
		Time = 1.65, HoverY = -0.381, LungeZ = 2.066, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.037, 0, 0),
			Root = Vector3.new(-12, 5, 5),
			Waist = Vector3.new(-5, -4, -5),
			Neck = Vector3.new(13, -2, 0),
			LeftHip = Vector3.new(63.142, -2.105, -15.635),
			LeftKnee = Vector3.new(-69.903, 0, 0),
			LeftAnkle = Vector3.new(18.869, -5.794, 7.593),
			RightHip = Vector3.new(14.245, -21.885, 17.606),
			RightKnee = Vector3.new(-44.17, 0, 0),
			RightAnkle = Vector3.new(42.529, 5.725, -20.409),
			LeftShoulder = Vector3.new(45.645, 34.186, -37.63),
			LeftElbow = Vector3.new(85.049, 0, 0),
			LeftWrist = Vector3.new(-12, 0, 0),
			RightShoulder = Vector3.new(10.66, -15.883, 56.508),
			RightElbow = Vector3.new(91.058, 0, 0),
			RightWrist = Vector3.new(12, 0, 0),
		}),
	},
	-- Bring the rear foot and lower the points
	{
		Time = 1.83, HoverY = -0.172, LungeZ = 1.008,
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(-4, 2, 2),
			Waist = Vector3.new(-3, -4, -1),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(39.811, 9.116, -12.502),
			LeftKnee = Vector3.new(-46.252, 0, 0),
			LeftAnkle = Vector3.new(11.594, -5.75, 3.099),
			RightHip = Vector3.new(16.039, -16.895, 11.892),
			RightKnee = Vector3.new(-38.994, 0, 0),
			RightAnkle = Vector3.new(27.77, 5.803, -9.983),
			LeftShoulder = Vector3.new(-8.472, 26.028, -11.569),
			LeftElbow = Vector3.new(108.31, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-4.926, -16.61, 11.606),
			RightElbow = Vector3.new(98.485, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.023, 0.075, 0.079, 0.032, 0, 0, 0, 0, 0.002, 0, 0, 0, 0.033, 0.108, 0.158,
	0.092, 0.047, 0.102, 0.088, 0.046, 0.007, 0, 0, 0.013, 0.041, 0.067, 0.071, 0.032, 0, 0.008, 0.053,
	0.089, 0.083, 0.041, 0.001, 0, 0, 0, 0.008, 0.022, 0.031, 0.029, 0.008, 0, 0, 0, 0,
	0, 0, 0, 0, 0.002, 0, 0, 0, 0.003, 0.046, 0.046, 0.014, 0,
}

return {
	UnitId = "Zoro",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, _dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end
		AAA.PlayRigTrail(ctx, scope, "LeftHand", 0.36, 0.33, 1.45, CORE, EMERALD)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 0.36, 0.33, 1.45, CORE, LIME)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 0.77, 0.28, 1.85, CORE, EMERALD)
		AAA.PlayRigTrail(ctx, scope, "LeftHand", 1.24, 0.32, 1.72, CORE, LIME)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 1.24, 0.32, 1.72, CORE, EMERALD)

		-- Act 1 (0.00s): King of Hell Emerald-Obsidian AAA_AuraCrown + Eye Glint!
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 3.0 * scale, 6.4 * scale, LIME, EMERALD, 0.72)
		AAA.AtCastTime(ctx, scope, 0.32, function()
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, origin + Vector3.new(0, 1.6 * scale, 0), EMERALD, 3.6, 0.22)
		end)

		-- Act 2 (0.55s): ONIGIRI BLITZ — Zoro__OnigiriCrescent + Zoro__SwordWake!
		AAA.AtCastTime(ctx, scope, 0.55, function()
			local grip = AAA.GetRigPoint(ctx, "Hands", origin)
			local slashCF = CFrame.new(target + Vector3.new(0, 0.9 * scale, 0)) * CFrame.Angles(0, flatYaw, 0)
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Zoro__SwordWake", grip, target + Vector3.new(0, 0.9 * scale, 0), 1.65 * scale, LIME, EMERALD, 0.34, nil)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, slashCF * CFrame.Angles(0, 0, math.rad(34)), 8.2 * scale, 1.25 * scale, CORE, EMERALD, INK, 200, 0.40, "Zoro__OnigiriCrescent")
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, slashCF * CFrame.Angles(0, 0, math.rad(-34)), 8.2 * scale, 1.25 * scale, CORE, LIME, INK, 200, 0.40, "Zoro__OnigiriCrescent")
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.0 * scale, 11.0 * scale, EMERALD, INK, 0.40)
		end)

		-- Act 3 (0.95s): Emerald Tatsumaki — Zoro__BladeVortex + Zoro__ReverseCut + Zoro__SwordWake!
		AAA.AtCastTime(ctx, scope, 0.95, function()
			local grip = AAA.GetRigPoint(ctx, "RightHand", origin)
			local vortCF = CFrame.new(target + Vector3.new(0, 1.4 * scale, 0)) * CFrame.Angles(0.18, flatYaw, 0)
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Zoro__SwordWake", grip, target + Vector3.new(0, 1.2 * scale, 0), 1.85 * scale, CORE, EMERALD, 0.36, nil)
			AAA.SpawnWaveArcMesh(scope, ctx.VFXFolder, "Zoro__BladeVortex", vortCF, 3.0 * scale, 11.0 * scale, 3.2 * scale, LIME, EMERALD, 0.48)
			AAA.SpawnHelixColumn(scope, ctx.VFXFolder, targetFloor, 4.0 * scale, 15.0 * scale, LIME, EMERALD, 0.52)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, vortCF, 9.0 * scale, 1.35 * scale, CORE, EMERALD, INK, 220, 0.42, "Zoro__ReverseCut")
		end)

		-- Act 4 (1.45s): TRIPLE-SWORD PURGATORY — OnigiriCrescent + ReverseCut + ThreeSwordCross + SeveredFragments!
		AAA.AtCastTime(ctx, scope, 1.45, function()
			AAA.PlayImpactFrame(ctx, "DualPolaritySlash", nil, target)
			local baseCF = CFrame.new(target + Vector3.new(0, 1.2 * scale, 0)) * CFrame.Angles(0, flatYaw, 0)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, baseCF * CFrame.Angles(0, 0, math.rad(38)), 10.6 * scale, 1.60 * scale, CORE, EMERALD, INK, 220, 0.48, "Zoro__OnigiriCrescent")
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, baseCF * CFrame.Angles(0, 0, math.rad(-38)), 10.6 * scale, 1.60 * scale, CORE, LIME, INK, 220, 0.48, "Zoro__ReverseCut")
			scope.Delay(0.04, function()
				AAA.SpawnArcSlash(scope, ctx.VFXFolder, baseCF, 7.1 * scale, 0.69 * scale, CORE, EMERALD, INK, 188, 0.31, "Zoro__OnigiriCrescent")
			end)
			AAA.SpawnBladeClusterMesh(scope, ctx.VFXFolder, "Zoro__ThreeSwordCross", baseCF, 3.8 * scale, 10.2 * scale, 4.5 * scale, CORE, EMERALD, 0.46)
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Zoro__SeveredFragments", target + Vector3.new(0, 1.6 * scale, 0), 3.0 * scale, 12.0 * scale, LIME, INK, 0.52, nil)
			AAA.SpawnCutLines(scope, ctx.VFXFolder, target + Vector3.new(0, 1.5 * scale, 0), 14, 22 * scale, LIME, INK, 0.44)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 9.6 * scale, CORE, EMERALD, 0.44)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.5 * scale, 15.5 * scale, EMERALD, INK, 0.50)
			AAA.PlayCameraJuice(ctx, 3, target, EMERALD)
		end)
	end,
}
