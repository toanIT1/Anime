--!strict
-- Goku — Super Kamehameha (3.50s, HitTimings: {1.35, 1.65, 1.95, 2.25, 2.55, 2.95}, Range: 7, Line)
-- v3 AAA Overhaul: True planted martial-arts horse stance -> iconic right-hip cupped Kamehameha charge ->
-- full-body double-palm thrust -> Super Saiyan AAA_AuraCrown + spinning AAA_HelixVortex Kamehameha beam!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 3.50
local GOLD = Color3.fromRGB(255, 206, 48)
local CYAN = Color3.fromRGB(56, 198, 255)
local DEEP_BLUE = Color3.fromRGB(16, 78, 220)
local CORE = Color3.fromRGB(246, 252, 255)
local INK = Color3.fromRGB(10, 16, 36)

-- Verified R15 axis law: -X = lean forward; -Y = twist right (right hip back); HoverY = -0.42 plants feet in deep crouch!
local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Sink through the lead heel
	{
		Time = 0.19, HoverY = -0.283, LungeZ = 0.012,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.16, 0, 0),
			Root = Vector3.new(-6, -10, 4),
			Waist = Vector3.new(-10, -8, -3),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(51.517, 9.77, -27.967),
			LeftKnee = Vector3.new(-62.373, 0, 0),
			LeftAnkle = Vector3.new(19.302, -5.798, 8.331),
			RightHip = Vector3.new(18.787, -3.052, 19.215),
			RightKnee = Vector3.new(-34.847, 0, 0),
			RightAnkle = Vector3.new(23.053, 5.673, -23.136),
			LeftShoulder = Vector3.new(-52.276, -9.232, -44.58),
			LeftElbow = Vector3.new(100.94, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-46.487, 34.148, 71.608),
			RightElbow = Vector3.new(88.67, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Power rises out of the stance
	{
		Time = 0.43, HoverY = -0.381, LungeZ = -0.037,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.012, 0, 0),
			Root = Vector3.new(4, 0, 0),
			Waist = Vector3.new(16, 0, 0),
			Neck = Vector3.new(13, 0, 0),
			LeftHip = Vector3.new(44.181, 2.185, -20.509),
			LeftKnee = Vector3.new(-61.891, 0, 0),
			LeftAnkle = Vector3.new(13.553, -5.803, 12.009),
			RightHip = Vector3.new(19.255, -7.324, 25.484),
			RightKnee = Vector3.new(-60.659, 0, 0),
			RightAnkle = Vector3.new(38.093, 5.722, -20.586),
			LeftShoulder = Vector3.new(-49.647, 14.761, -41.172),
			LeftElbow = Vector3.new(103.876, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-54.247, -18.678, 39.883),
			RightElbow = Vector3.new(101.377, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Scoop both hands toward the rear hip
	{
		Time = 0.8, HoverY = -0.418, LungeZ = -0.209,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.16, 0, 0),
			Root = Vector3.new(-5, -25, -4),
			Waist = Vector3.new(-4, -15, 6),
			Neck = Vector3.new(10, 34, 0),
			LeftHip = Vector3.new(49.934, 17.364, -42.24),
			LeftKnee = Vector3.new(-56.243, 0, 0),
			LeftAnkle = Vector3.new(11.254, -5.734, 19.837),
			RightHip = Vector3.new(48.25, 16.283, 5.112),
			RightKnee = Vector3.new(-74.2, 0, 0),
			RightAnkle = Vector3.new(31.916, 5.799, -13.127),
			LeftShoulder = Vector3.new(37.336, -31.555, 21.723),
			LeftElbow = Vector3.new(77.317, 0, 0),
			LeftWrist = Vector3.new(18, 0, 0),
			RightShoulder = Vector3.new(7.012, 56.946, 26.285),
			RightElbow = Vector3.new(82.098, 0, 0),
			RightWrist = Vector3.new(-22, 0, 0),
		}),
	},
	-- Compress the charge
	{
		Time = 1.18, HoverY = -0.48, LungeZ = -0.283,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.197, 0, 0),
			Root = Vector3.new(-6, -28, -5),
			Waist = Vector3.new(-7, -14, 8),
			Neck = Vector3.new(9, 36, -3),
			LeftHip = Vector3.new(53.132, 16.037, -46.154),
			LeftKnee = Vector3.new(-58.905, 0, 0),
			LeftAnkle = Vector3.new(10.221, -5.703, 21.657),
			RightHip = Vector3.new(56.745, 17.864, -0.183),
			RightKnee = Vector3.new(-80.281, 0, 0),
			RightAnkle = Vector3.new(31.016, 5.803, -11.701),
			LeftShoulder = Vector3.new(41.857, -39.278, 27.035),
			LeftElbow = Vector3.new(64.798, 0, 0),
			LeftWrist = Vector3.new(18, 0, 0),
			RightShoulder = Vector3.new(-0.157, 57.687, 30.099),
			RightElbow = Vector3.new(83.161, 0, 0),
			RightWrist = Vector3.new(-24, 0, 0),
		}),
	},
	-- Lead heel takes the load
	{
		Time = 1.28, HoverY = -0.443, LungeZ = -0.037, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.049, 0, 0),
			Root = Vector3.new(-9, -12, -1),
			Waist = Vector3.new(-5, -12, 3),
			Neck = Vector3.new(10, 20, 0),
			LeftHip = Vector3.new(57.663, 6.043, -32.803),
			LeftKnee = Vector3.new(-68.807, 0, 0),
			LeftAnkle = Vector3.new(19.432, -5.779, 16.164),
			RightHip = Vector3.new(39.548, 4.983, 17.62),
			RightKnee = Vector3.new(-70.056, 0, 0),
			RightAnkle = Vector3.new(39.607, 5.752, -18.576),
			LeftShoulder = Vector3.new(43.767, -31.185, 15.929),
			LeftElbow = Vector3.new(85.288, 0, 0),
			LeftWrist = Vector3.new(12, 0, 0),
			RightShoulder = Vector3.new(41.54, 38.888, -15.268),
			RightElbow = Vector3.new(74.485, 0, 0),
			RightWrist = Vector3.new(-14, 0, 0),
		}),
	},
	-- Drive both palms into the wave
	{
		Time = 1.35, HoverY = -0.406, LungeZ = 0.369, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.148, 0, 0),
			Root = Vector3.new(-11, 4, 4),
			Waist = Vector3.new(-9, 2, -4),
			Neck = Vector3.new(16, -6, 1),
			LeftHip = Vector3.new(65.366, 5.322, -10.971),
			LeftKnee = Vector3.new(-73.428, 0, 0),
			LeftAnkle = Vector3.new(19.901, -5.68, -0.989),
			RightHip = Vector3.new(-6.111, -26.258, 13.67),
			RightKnee = Vector3.new(-22.064, 0, 0),
			RightAnkle = Vector3.new(39.649, 5.661, -23.692),
			LeftShoulder = Vector3.new(128.008, -52.153, 38.022),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-22, 0, 0),
			RightShoulder = Vector3.new(103.132, 57.127, -14.508),
			RightElbow = Vector3.new(32.746, 0, 0),
			RightWrist = Vector3.new(-23, 0, 0),
		}),
	},
	-- Catch the recoil without lifting the heels
	{
		Time = 1.51, HoverY = -0.467, LungeZ = 0.209,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.061, 0, 0),
			Root = Vector3.new(-6, 2, 3),
			Waist = Vector3.new(-10, 0, -5),
			Neck = Vector3.new(13, -4, 1),
			LeftHip = Vector3.new(66.839, 4.209, -14.195),
			LeftKnee = Vector3.new(-74.131, 0, 0),
			LeftAnkle = Vector3.new(14.155, -5.71, 0.605),
			RightHip = Vector3.new(8.619, -18.299, 18.148),
			RightKnee = Vector3.new(-52.511, 0, 0),
			RightAnkle = Vector3.new(51.03, 5.731, -20.033),
			LeftShoulder = Vector3.new(80.925, -16.014, 22.65),
			LeftElbow = Vector3.new(48.464, 0, 0),
			LeftWrist = Vector3.new(-18, 0, 0),
			RightShoulder = Vector3.new(81.598, 18.443, -20.326),
			RightElbow = Vector3.new(45.275, 0, 0),
			RightWrist = Vector3.new(-19, 0, 0),
		}),
	},
	-- Press forward on the lead leg
	{
		Time = 2.18, HoverY = -0.393, LungeZ = 0.418,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.148, 0, 0),
			Root = Vector3.new(-10, 8, 4),
			Waist = Vector3.new(-8, -5, -5),
			Neck = Vector3.new(16, -4, 0),
			LeftHip = Vector3.new(62.419, 3.483, -7.572),
			LeftKnee = Vector3.new(-72.081, 0, 0),
			LeftAnkle = Vector3.new(19.966, -5.686, -0.676),
			RightHip = Vector3.new(-12.998, -31.362, 11.034),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(38.904, 5.643, -24.466),
			LeftShoulder = Vector3.new(121.886, -52.203, 35.344),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-19, 0, 0),
			RightShoulder = Vector3.new(110.98, 55.247, -25.059),
			RightElbow = Vector3.new(25.038, 0, 0),
			RightWrist = Vector3.new(-18, 0, 0),
		}),
	},
	-- Draw the elbows in for the last pulse
	{
		Time = 2.78, HoverY = -0.443, LungeZ = 0.271,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.086, 0, 0),
			Root = Vector3.new(-10, 3, 2),
			Waist = Vector3.new(-6, -3, -3),
			Neck = Vector3.new(12, 0, 1),
			LeftHip = Vector3.new(67.562, 5.851, -12.199),
			LeftKnee = Vector3.new(-72.692, 0, 0),
			LeftAnkle = Vector3.new(15.912, -5.704, 0.265),
			RightHip = Vector3.new(7.807, -20.963, 19.133),
			RightKnee = Vector3.new(-45.29, 0, 0),
			RightAnkle = Vector3.new(49.148, 5.708, -21.37),
			LeftShoulder = Vector3.new(73.754, -19.553, 20.383),
			LeftElbow = Vector3.new(59.159, 0, 0),
			LeftWrist = Vector3.new(-18, 0, 0),
			RightShoulder = Vector3.new(77.278, 19.769, -21.69),
			RightElbow = Vector3.new(49.715, 0, 0),
			RightWrist = Vector3.new(-16, 0, 0),
		}),
	},
	-- Final heel-to-palm extension
	{
		Time = 2.95, HoverY = -0.393, LungeZ = 0.516, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.172, 0, 0),
			Root = Vector3.new(-12, 5, 3),
			Waist = Vector3.new(-11, -5, -2),
			Neck = Vector3.new(16, 0, 0),
			LeftHip = Vector3.new(61.183, 6.196, -9.451),
			LeftKnee = Vector3.new(-74.127, 0, 0),
			LeftAnkle = Vector3.new(25.602, -5.693, -0.337),
			RightHip = Vector3.new(-11.251, -29.602, 13.629),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(40.454, 5.61, -25.823),
			LeftShoulder = Vector3.new(132.867, -55.946, 34.994),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-21, 0, 0),
			RightShoulder = Vector3.new(124.302, 51.165, -31.651),
			RightElbow = Vector3.new(17.488, 0, 0),
			RightWrist = Vector3.new(-21, 0, 0),
		}),
	},
	-- Unbrace one hand at a time
	{
		Time = 3.23, HoverY = -0.246, LungeZ = 0.221,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.098, 0, 0),
			Root = Vector3.new(-6, 4, 0),
			Waist = Vector3.new(-1, 1, -4),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(45.665, 10.94, -6.715),
			LeftKnee = Vector3.new(-54.558, 0, 0),
			LeftAnkle = Vector3.new(15.491, -5.672, -1.338),
			RightHip = Vector3.new(20.138, -17.154, 18.161),
			RightKnee = Vector3.new(-48.295, 0, 0),
			RightAnkle = Vector3.new(35.903, 5.799, -13.194),
			LeftShoulder = Vector3.new(11.891, -24.365, -1.552),
			LeftElbow = Vector3.new(100.346, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(42.193, 16.229, 5.281),
			RightElbow = Vector3.new(95.424, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.025, 0.085, 0.093, 0.04, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0.005, 0.016, 0.023, 0.022, 0.014, 0.003, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0.007, 0.006, 0.073, 0.064, 0, 0, 0.006, 0, 0, 0, 0,
	0, 0, 0, 0, 0.001, 0.004, 0.005, 0.004, 0.001, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.016, 0.013, 0,
	0, 0, 0, 0.017, 0.052, 0.073, 0.069, 0.037, 0.012, 0,
}

return {
	UnitId = "Goku",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, dirXZ, _yaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local rightXZ = Vector3.new(-dirXZ.Z, 0, dirXZ.X)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		-- Exact cupped-right-hip orb position during charge -> hands-forward muzzle on release!
		local hipChargePos = origin + rightXZ * (1.8 * scale) - dirXZ * (0.4 * scale) + Vector3.new(0, -0.45 * scale, 0)
		local muzzleFallback = origin + dirXZ * (2.3 * scale)
		local endPos = AAA.GetLineEnd(ctx, origin, dirXZ)
		local targetImpact = Vector3.new(target.X, origin.Y, target.Z)
		local function chargeCenter(): Vector3
			return AAA.GetRigPoint(ctx, "Hands", hipChargePos, Vector3.yAxis * (0.10 * scale))
		end
		local function muzzle(): Vector3
			return AAA.GetRigPoint(ctx, "Hands", muzzleFallback) + dirXZ * (0.24 * scale)
		end
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end

		-- Act 1 (0.00 -> 1.35): Goku__SaiyanAura flames + crackling lightning + Goku__PressureCollar ground ring
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 3.6 * scale, 7.8 * scale, CORE, GOLD, 1.45, "Goku__SaiyanAura")
		AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 2.2 * scale, 11.0 * scale, GOLD, INK, 0.55, "Goku__PressureCollar")
		AAA.SpawnFlipbookAt(scope, ctx.VFXFolder, origin + Vector3.new(0, 0.8 * scale, 0), "FB_Lightning_2", ColorSequence.new(CORE, GOLD), 9.5 * scale, 1.25, nil, 0.94)

		-- Act 2 (0.55 -> 1.35): Goku__KiCharge charging right at Goku's cupped right hip!
		AAA.AtCastTime(ctx, scope, 0.55, function()
			local charge = chargeCenter()
			AAA.SpawnOrbitalCharge(scope, ctx.VFXFolder, charge, charge, 0.36 * scale, 0.88 * scale, CORE, CYAN, 0.75, chargeCenter, "Goku__KiCharge", "Goku__PressureCollar")
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, charge, CORE, 2.1 * scale, 0.19)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 10.5 * scale, 2.0 * scale, CYAN, DEEP_BLUE, 0.72, "Goku__PressureCollar")
		end)

		-- Act 3 (1.35s): SUPER KAMEHAMEHA — Goku__KamehamehaCore + Goku__BeamVortex + Goku__PressureCollar!
		AAA.AtCastTime(ctx, scope, 1.35, function()
			local muzzlePos = muzzle()
			AAA.PlayImpactFrame(ctx, "ComplementaryFlip", nil, muzzlePos)
			AAA.SpawnBeamAssembly(
				scope,
				ctx.VFXFolder,
				muzzlePos,
				endPos,
				1.25 * scale,
				2.85 * scale,
				CORE,
				CYAN,
				DEEP_BLUE,
				2,
				1.72,
				muzzle,
				"Goku__BeamVortex",
				"Goku__PressureCollar",
				"Goku__KamehamehaCore"
			)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 2.5 * scale, 14.0 * scale, CYAN, INK, 0.50, "Goku__PressureCollar")
			AAA.PlayCameraJuice(ctx, 2, muzzlePos, CYAN)
		end)

		-- Sustained hit pulse bursts at 1.65, 1.95, 2.25, 2.55 anchored along target -> beam line
		for idx, hitT in ipairs({ 1.65, 1.95, 2.25, 2.55 }) do
			AAA.AtCastTime(ctx, scope, hitT, function()
				local hitPt = targetImpact:Lerp(endPos, (idx - 1) * 0.14)
				AAA.SpawnImpactCrown(scope, ctx.VFXFolder, hitPt, 5.2 * scale, CORE, CYAN, 0.34, nil, "Goku__PressureCollar")
				AAA.EmitInkedBurst(scope, ctx.VFXFolder, hitPt, "Blast_12", CORE, CYAN, DEEP_BLUE, 2, 4.6 * scale, 8, 0.30, 0.80)
			end)
		end

		-- Act 4 (2.95s): Final Super Kamehameha Overdrive Detonation + Goku__OverdriveCrater right on target impact!
		AAA.AtCastTime(ctx, scope, 2.95, function()
			local blastPos = targetImpact
			local blastFloor = Vector3.new(blastPos.X, floorY, blastPos.Z)
			AAA.PlayImpactFrame(ctx, "SolarBlackSmash", function()
				AAA.SpawnCraterSlabs(scope, ctx.VFXFolder, blastFloor, 9.2 * scale, 10, Color3.fromRGB(48, 52, 66), CYAN, 1.05, "Goku__OverdriveCrater")
			end, blastPos)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, blastPos, 8.8 * scale, CORE, GOLD, 0.52, nil, "Goku__PressureCollar")
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, blastFloor, 2.8 * scale, 14.5 * scale, CYAN, INK, 0.55, "Goku__PressureCollar")
			AAA.PlayCameraJuice(ctx, 3, blastPos, CYAN)
		end)
	end,
}
