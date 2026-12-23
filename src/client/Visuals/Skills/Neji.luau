--!strict
-- Neji — Eight Trigrams Sixty-Four Palms + Kaiten (1.50s, HitTimings: {0.30, 0.55, 0.80, 1.10}, Range: 7, MultiHitBarrage)
-- v3 AAA Overhaul: Hyuga Gentle Fist Stance -> Custom Open Cloud BaguaMandala Glowing on Arena Floor ->
-- Alternating 2 / 16 / 64 Palms Precision Chakra Thrusts -> Kaiten 360° Revolving Heaven Cyan Vortex Dome!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 1.50
local CYAN = Color3.fromRGB(72, 224, 255)
local SKY = Color3.fromRGB(142, 242, 255)
local CORE = Color3.fromRGB(242, 254, 255)
local INK = Color3.fromRGB(12, 28, 52)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Set Gentle Fist with one palm high and one low
	{
		Time = 0.14, HoverY = -0.295, LungeZ = 0.025,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.16, 0, 0),
			Root = Vector3.new(-5, 15, 4),
			Waist = Vector3.new(-4, 19, -4),
			Neck = Vector3.new(4, -29, 0),
			LeftHip = Vector3.new(52.83, 2.726, 0.688),
			LeftKnee = Vector3.new(-40.617, 0, 0),
			LeftAnkle = Vector3.new(-7.811, -5.577, -5.203),
			RightHip = Vector3.new(-1.37, -33.464, 15.112),
			RightKnee = Vector3.new(-28.18, 0, 0),
			RightAnkle = Vector3.new(34.288, 5.717, -20.853),
			LeftShoulder = Vector3.new(100.165, -10.103, 36.306),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-28, 0, 0),
			RightShoulder = Vector3.new(-29.713, -40.975, -8.234),
			RightElbow = Vector3.new(138.105, 0, 0),
			RightWrist = Vector3.new(-12, 0, 0),
		}),
	},
	-- First palm: left at the centerline
	{
		Time = 0.3, HoverY = -0.307, LungeZ = 0.418, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.197, 0, 0),
			Root = Vector3.new(-7, -16, 4),
			Waist = Vector3.new(-6, -15, -5),
			Neck = Vector3.new(8, 27, 1),
			LeftHip = Vector3.new(56.058, 18.211, -27.587),
			LeftKnee = Vector3.new(-70.077, 0, 0),
			LeftAnkle = Vector3.new(26.934, -5.705, 0.291),
			RightHip = Vector3.new(-5.686, -5.389, 16.164),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(31.703, 5.677, -22.948),
			LeftShoulder = Vector3.new(62.686, -4.742, -9.846),
			LeftElbow = Vector3.new(83.217, 0, 0),
			LeftWrist = Vector3.new(-28, 0, 0),
			RightShoulder = Vector3.new(15.636, 44.816, 34.126),
			RightElbow = Vector3.new(95.704, 0, 0),
			RightWrist = Vector3.new(-12, 0, 0),
		}),
	},
	-- Slide the palms past each other
	{
		Time = 0.42, HoverY = -0.283, LungeZ = 0.393, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.037, 0, 0),
			Root = Vector3.new(-4, 0, 0),
			Waist = Vector3.new(-4, 0, 1),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(47.536, 10.003, -13.92),
			LeftKnee = Vector3.new(-57.889, 0, 0),
			LeftAnkle = Vector3.new(15.422, -5.753, 3.357),
			RightHip = Vector3.new(-14.26, -21.981, 12.703),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(36.377, 5.747, -18.958),
			LeftShoulder = Vector3.new(39.204, -22.261, 3.434),
			LeftElbow = Vector3.new(95.003, 0, 0),
			LeftWrist = Vector3.new(-20, 0, 0),
			RightShoulder = Vector3.new(61.859, 17.89, -12.854),
			RightElbow = Vector3.new(89.087, 0, 0),
			RightWrist = Vector3.new(-22, 0, 0),
		}),
	},
	-- Second palm: right across the center
	{
		Time = 0.55, HoverY = -0.307, LungeZ = 0.48, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.111, 0, 0),
			Root = Vector3.new(-8, 18, -5),
			Waist = Vector3.new(-6, 16, 5),
			Neck = Vector3.new(10, -28, -1),
			LeftHip = Vector3.new(47.941, -0.768, -0.431),
			LeftKnee = Vector3.new(-47.295, 0, 0),
			LeftAnkle = Vector3.new(7.907, -5.798, 8.288),
			RightHip = Vector3.new(39.398, -21.931, 32.477),
			RightKnee = Vector3.new(-67.353, 0, 0),
			RightAnkle = Vector3.new(42.146, 5.804, -10.865),
			LeftShoulder = Vector3.new(25.323, -51.692, -21.778),
			LeftElbow = Vector3.new(83.052, 0, 0),
			LeftWrist = Vector3.new(-14, 0, 0),
			RightShoulder = Vector3.new(70.573, 6.421, 11.783),
			RightElbow = Vector3.new(85.556, 0, 0),
			RightWrist = Vector3.new(-30, 0, 0),
		}),
	},
	-- Third palm splits high and low
	{
		Time = 0.8, HoverY = -0.357, LungeZ = 0.59,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.037, 0, 0),
			Root = Vector3.new(-12, -5, 4),
			Waist = Vector3.new(-7, -14, -4),
			Neck = Vector3.new(13, 18, 0),
			LeftHip = Vector3.new(60.67, 5.473, -23.238),
			LeftKnee = Vector3.new(-71.733, 0, 0),
			LeftAnkle = Vector3.new(24.554, -5.788, 6.642),
			RightHip = Vector3.new(41.696, -7.15, 13.098),
			RightKnee = Vector3.new(-61.697, 0, 0),
			RightAnkle = Vector3.new(32.144, 5.801, -12.757),
			LeftShoulder = Vector3.new(87.488, -13.083, 2.146),
			LeftElbow = Vector3.new(72.133, 0, 0),
			LeftWrist = Vector3.new(-25, 0, 0),
			RightShoulder = Vector3.new(67.074, 30.047, -26.577),
			RightElbow = Vector3.new(55.582, 0, 0),
			RightWrist = Vector3.new(-14, 0, 0),
		}),
	},
	-- Gather into the first turn of Kaiten
	{
		Time = 0.98, HoverY = -0.295, LungeZ = 0.504, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(-4, -72, -1),
			Waist = Vector3.new(-3, -18, 3),
			Neck = Vector3.new(7, -4, 0),
			LeftHip = Vector3.new(70.654, 68.723, -90.456),
			LeftKnee = Vector3.new(-50.845, 0, 0),
			LeftAnkle = Vector3.new(34.708, -5.713, 21.1),
			RightHip = Vector3.new(64.006, 41.754, -40.064),
			RightKnee = Vector3.new(-53.152, 0, 0),
			RightAnkle = Vector3.new(14.376, 5.804, -10.799),
			LeftShoulder = Vector3.new(-4.869, 174.593, -6.754),
			LeftElbow = Vector3.new(143.077, 0, 0),
			LeftWrist = Vector3.new(-14, 0, 0),
			RightShoulder = Vector3.new(100.865, 15.389, -61.031),
			RightElbow = Vector3.new(17.488, 0, 0),
			RightWrist = Vector3.new(-20, 0, 0),
		}),
	},
	-- Kaiten opens both palms through the turn
	{
		Time = 1.1, HoverY = 0.221, LungeZ = 0.504, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(2, -174, 5),
			Waist = Vector3.new(3, -8, -5),
			Neck = Vector3.new(2, -9, 0),
			LeftHip = Vector3.new(-45.147, 159.013, -29.846),
			LeftKnee = Vector3.new(-69.321, 0, 0),
			LeftAnkle = Vector3.new(103.864, -47.374, 79.911),
			RightHip = Vector3.new(-8.466, 162.486, 38.359),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(-41.733, -52.122, -55.012),
			LeftShoulder = Vector3.new(131.757, 24.026, -97.214),
			LeftElbow = Vector3.new(68.632, 0, 0),
			LeftWrist = Vector3.new(-12, 0, 0),
			RightShoulder = Vector3.new(146.444, -42.343, 69.284),
			RightElbow = Vector3.new(76.488, 0, 0),
			RightWrist = Vector3.new(-17, 0, 0),
		}),
	},
	-- Bring the right foot toward the landing
	{
		Time = 1.23, HoverY = 0.123, LungeZ = 0.406, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.025, 0, 0),
			Root = Vector3.new(-4, 82, -5),
			Waist = Vector3.new(-2, -9, 6),
			Neck = Vector3.new(3, -9, 0),
			LeftHip = Vector3.new(92.637, -12.046, 63.301),
			LeftKnee = Vector3.new(-70.197, 0, 0),
			LeftAnkle = Vector3.new(-4.122, -136.192, -20.107),
			RightHip = Vector3.new(4.361, -102.824, 24.005),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(68.326, -121.365, 45.979),
			LeftShoulder = Vector3.new(-13.326, 157.581, 23.621),
			LeftElbow = Vector3.new(116.646, 0, 0),
			LeftWrist = Vector3.new(-14, 0, 0),
			RightShoulder = Vector3.new(16.141, -33.438, 10.621),
			RightElbow = Vector3.new(108.981, 0, 0),
			RightWrist = Vector3.new(-18, 0, 0),
		}),
	},
	-- Catch the rotation with the lead knee
	{
		Time = 1.37, HoverY = -0.271, LungeZ = 0.234, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.049, 0, 0),
			Root = Vector3.new(-7, 6, 4),
			Waist = Vector3.new(-6, -6, -4),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(44.974, 6.148, -8.848),
			LeftKnee = Vector3.new(-64.35, 0, 0),
			LeftAnkle = Vector3.new(27.116, -5.7, 0.025),
			RightHip = Vector3.new(14.906, -22.183, 9.007),
			RightKnee = Vector3.new(-46.4, 0, 0),
			RightAnkle = Vector3.new(38.642, 5.8, -8.97),
			LeftShoulder = Vector3.new(28.294, -4.241, -12.758),
			LeftElbow = Vector3.new(124.203, 0, 0),
			LeftWrist = Vector3.new(-8, 0, 0),
			RightShoulder = Vector3.new(14.808, -4.296, 13.589),
			RightElbow = Vector3.new(120.624, 0, 0),
			RightWrist = Vector3.new(-7, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.031, 0.088, 0.029, 0, 0, 0.013, 0.036, 0.037, 0, 0, 0, 0, 0, 0.037, 0.05,
	0.019, 0, 0, 0, 0, 0, 0, 0, 0, 0.003, 0.046, 0.097, 0.119, 0.054, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.013, 0.064, 0.021, 0,
}

return {
	UnitId = "Neji",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, _dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		local baguaCenter = casterFloor:Lerp(targetFloor, 0.55)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end
		AAA.PlayRigTrail(ctx, scope, "LeftHand", 0.20, 0.21, 0.32, CORE, CYAN)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 0.44, 0.28, 0.31, CORE, SKY)
		AAA.PlayRigTrail(ctx, scope, "LeftHand", 0.88, 0.36, 0.58, CORE, CYAN)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 0.88, 0.36, 0.58, CORE, SKY)

		-- SHOWSTOPPER (0.00 -> 1.48s): Neji__BaguaFloor 3D Trigram Sigil + BaguaMandala Glowing Under Arena!
		AAA.SpawnFloorSigilMesh(scope, ctx.VFXFolder, "Neji__BaguaFloor", baguaCenter, 8.6 * scale, CORE, CYAN, 1.46, 0.72)
		AAA.SpawnMagicSeal(scope, ctx.VFXFolder, baguaCenter, 8.2 * scale, "BaguaMandala", CORE, CYAN, 1.44)
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 2.4 * scale, 5.2 * scale, SKY, CYAN, 0.65)

		-- Act 2 (0.30s): Two Palms — Neji__PalmSlipstream + Neji__GentlePalmBurst!
		AAA.AtCastTime(ctx, scope, 0.30, function()
			local palm = AAA.GetRigPoint(ctx, "LeftHand", origin)
			local scf = CFrame.new(target + Vector3.new(0, 1.0 * scale, 0)) * CFrame.Angles(0.08, flatYaw, math.rad(16))
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Neji__PalmSlipstream", palm, target + Vector3.new(0, 1.0 * scale, 0), 1.2 * scale, CORE, CYAN, 0.28, nil)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, scf, 6.8 * scale, 1.15 * scale, CORE, CYAN, INK, 195, 0.28)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target + Vector3.new(0, 1.0 * scale, 0), 5.6 * scale, CORE, SKY, 0.24, "Neji__GentlePalmBurst")
		end)

		-- Act 3 (0.55s): Sixteen Palms — Neji__PalmSlipstream + Neji__TrigramSparks!
		AAA.AtCastTime(ctx, scope, 0.55, function()
			local palm = AAA.GetRigPoint(ctx, "RightHand", origin)
			local scf = CFrame.new(target + Vector3.new(0, 1.2 * scale, 0)) * CFrame.Angles(-0.10, flatYaw, math.rad(-22))
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Neji__PalmSlipstream", palm, target + Vector3.new(0, 1.2 * scale, 0), 1.35 * scale, CORE, SKY, 0.28, nil)
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Neji__TrigramSparks", target + Vector3.new(0, 1.2 * scale, 0), 1.8 * scale, 6.6 * scale, CORE, CYAN, 0.34, nil)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, scf, 7.6 * scale, 1.25 * scale, CORE, SKY, INK, 205, 0.30)
			AAA.SpawnCutLines(scope, ctx.VFXFolder, target + Vector3.new(0, 1.2 * scale, 0), 8, 14 * scale, CYAN, INK, 0.30)
		end)

		-- Act 4 (0.80s): Sixty-Four Palms — Dual-Palm Slipstream + GentlePalmBurst + TrigramSparks!
		AAA.AtCastTime(ctx, scope, 0.80, function()
			local palm = AAA.GetRigPoint(ctx, "Hands", origin)
			local baseCF = CFrame.new(target + Vector3.new(0, 1.2 * scale, 0)) * CFrame.Angles(0, flatYaw, 0)
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Neji__PalmSlipstream", palm, target + Vector3.new(0, 1.2 * scale, 0), 1.65 * scale, CORE, CYAN, 0.30, nil)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, baseCF * CFrame.Angles(0, 0, math.rad(38)), 8.4 * scale, 1.35 * scale, CORE, CYAN, INK, 215, 0.32)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, baseCF * CFrame.Angles(0, 0, math.rad(-38)), 8.4 * scale, 1.35 * scale, CORE, SKY, INK, 215, 0.32)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 7.6 * scale, CORE, CYAN, 0.32, "Neji__GentlePalmBurst")
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Neji__TrigramSparks", target + Vector3.new(0, 1.4 * scale, 0), 2.4 * scale, 8.2 * scale, CORE, SKY, 0.36, nil)
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, target + Vector3.new(0, 1.4 * scale, 0), CYAN, 4.4, 0.22)
		end)

		-- Act 5 (1.10s): KAITEN!! Neji__KaitenRibs 360° Spinning Dome + Neji__RotationWake + Neji__GentlePalmBurst!
		AAA.AtCastTime(ctx, scope, 1.10, function()
			AAA.PlayImpactFrame(ctx, "DualPolaritySlash", nil, target)
			local pivot = AAA.GetRigPoint(ctx, "UpperTorso", casterFloor)
			local pivotFloor = Vector3.new(pivot.X, floorY, pivot.Z)
			AAA.SpawnBarrierDomeMesh(scope, ctx.VFXFolder, "Neji__KaitenRibs", pivotFloor, 2.2 * scale, 7.8 * scale, CYAN, SKY, 0.48, 8.5)
			AAA.SpawnWaveArcMesh(scope, ctx.VFXFolder, "Neji__RotationWake", CFrame.new(pivotFloor + Vector3.new(0, 1.4 * scale, 0)) * CFrame.Angles(0, flatYaw, 0), 2.8 * scale, 10.6 * scale, 2.8 * scale, CORE, CYAN, 0.44)
			AAA.CreateBezierBeamRing(scope, ctx.VFXFolder, CFrame.new(pivot), 4.7 * scale, 0.23 * scale, "Trail_20", SKY, 10, 0.35)
			AAA.SpawnHelixColumn(scope, ctx.VFXFolder, targetFloor, 4.2 * scale, 13.5 * scale, CORE, CYAN, 0.46)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 9.6 * scale, CORE, SKY, 0.42, "Neji__GentlePalmBurst")
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Neji__TrigramSparks", target + Vector3.new(0, 1.5 * scale, 0), 3.0 * scale, 10.5 * scale, CORE, CYAN, 0.44, nil)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.4 * scale, 14.8 * scale, CYAN, INK, 0.46)
			AAA.PlayCameraJuice(ctx, 2, target, CYAN)
		end)
	end,
}
