--!strict
-- Choso — Piercing Blood / Convergence (1.50s, HitTimings: {0.60, 1.05}, Range: 26, Line)
-- v3 AAA Overhaul: Iconic clasped-palm Convergence blood orb -> Mach-1 Razor Blood Jet with
-- 5 Hollow AAA_MachRing Sonic Boom Collars -> Poisoned Supernova Blood-Spike Detonation!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 1.50
local BLOOD = Color3.fromRGB(214, 16, 42)
local SCARLET = Color3.fromRGB(255, 62, 86)
local CORE = Color3.fromRGB(255, 224, 228)
local DARK_BLOOD = Color3.fromRGB(32, 4, 10)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Cross the hands low for Convergence
	{
		Time = 0.2, HoverY = -0.209, LungeZ = -0.074,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.111, 0, 0),
			Root = Vector3.new(-1, -8, -2),
			Waist = Vector3.new(-4, -5, 4),
			Neck = Vector3.new(-5, 9, 0),
			LeftHip = Vector3.new(2.843, 24.374, -15.806),
			LeftKnee = Vector3.new(-30.202, 0, 0),
			LeftAnkle = Vector3.new(29.379, -5.773, 16.81),
			RightHip = Vector3.new(39.495, -7.072, 4.956),
			RightKnee = Vector3.new(-23.931, 0, 0),
			RightAnkle = Vector3.new(-14.182, 5.65, 2.352),
			LeftShoulder = Vector3.new(14.504, -37.226, 5.831),
			LeftElbow = Vector3.new(98.501, 0, 0),
			LeftWrist = Vector3.new(11, 0, 0),
			RightShoulder = Vector3.new(54.668, 36.961, -34.039),
			RightElbow = Vector3.new(62.785, 0, 0),
			RightWrist = Vector3.new(-13, 0, 0),
		}),
	},
	-- Compress blood between the wrists
	{
		Time = 0.47, HoverY = -0.381, LungeZ = -0.197,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.111, 0, 0),
			Root = Vector3.new(-2, -9, -5),
			Waist = Vector3.new(-7, -3, 6),
			Neck = Vector3.new(0, 12, -1),
			LeftHip = Vector3.new(19.908, 20.723, -20.082),
			LeftKnee = Vector3.new(-57.343, 0, 0),
			LeftAnkle = Vector3.new(39.83, -5.768, 17.271),
			RightHip = Vector3.new(58.529, -3.543, 6.58),
			RightKnee = Vector3.new(-45.785, 0, 0),
			RightAnkle = Vector3.new(-10.385, 5.61, 3.979),
			LeftShoulder = Vector3.new(65.383, -52.9, -1.719),
			LeftElbow = Vector3.new(90.809, 0, 0),
			LeftWrist = Vector3.new(16, 0, 0),
			RightShoulder = Vector3.new(123.888, 52.91, -42.662),
			RightElbow = Vector3.new(45.665, 0, 0),
			RightWrist = Vector3.new(-20, 0, 0),
		}),
	},
	-- Piercing Blood snaps through clasped wrists
	{
		Time = 0.6, HoverY = -0.307, LungeZ = 0.246, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.148, 0, 0),
			Root = Vector3.new(-9, 6, -5),
			Waist = Vector3.new(-8, -6, 5),
			Neck = Vector3.new(13, 0, -1),
			LeftHip = Vector3.new(1.659, 13.334, -12.92),
			LeftKnee = Vector3.new(-24.5, 0, 0),
			LeftAnkle = Vector3.new(32.742, -5.725, 20.364),
			RightHip = Vector3.new(60.208, -9.248, 20.913),
			RightKnee = Vector3.new(-66.182, 0, 0),
			RightAnkle = Vector3.new(17.755, 5.712, -0.671),
			LeftShoulder = Vector3.new(99.612, -10.73, 27.584),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(9, 0, 0),
			RightShoulder = Vector3.new(100.977, 8.272, -26.735),
			RightElbow = Vector3.new(17.488, 0, 0),
			RightWrist = Vector3.new(-14, 0, 0),
		}),
	},
	-- Catch the recoil through bent wrists
	{
		Time = 0.75, HoverY = -0.344, LungeZ = 0.025, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.098, 0, 0),
			Root = Vector3.new(-2, -5, -4),
			Waist = Vector3.new(-10, 4, 4),
			Neck = Vector3.new(8, 0, 0),
			LeftHip = Vector3.new(8.525, 20.053, -16.911),
			LeftKnee = Vector3.new(-46.187, 0, 0),
			LeftAnkle = Vector3.new(40.251, -5.757, 18.219),
			RightHip = Vector3.new(56.642, -4.414, 11.056),
			RightKnee = Vector3.new(-56.514, 0, 0),
			RightAnkle = Vector3.new(2.685, 5.681, 0.921),
			LeftShoulder = Vector3.new(91.902, -9.887, 27.69),
			LeftElbow = Vector3.new(26.333, 0, 0),
			LeftWrist = Vector3.new(11, 0, 0),
			RightShoulder = Vector3.new(95.301, 9.742, -28.535),
			RightElbow = Vector3.new(26.121, 0, 0),
			RightWrist = Vector3.new(-20, 0, 0),
		}),
	},
	-- Pull the wrists across the centerline
	{
		Time = 0.94, HoverY = -0.357, LungeZ = -0.049,
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(-4, 5, 0),
			Waist = Vector3.new(-8, -5, 0),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(22.343, 7.077, -16.508),
			LeftKnee = Vector3.new(-60.668, 0, 0),
			LeftAnkle = Vector3.new(43.275, -5.796, 13.857),
			RightHip = Vector3.new(57.701, -10.85, 19.174),
			RightKnee = Vector3.new(-53.476, 0, 0),
			RightAnkle = Vector3.new(1.427, 5.743, -2.616),
			LeftShoulder = Vector3.new(133.131, -46.291, 45.142),
			LeftElbow = Vector3.new(48.824, 0, 0),
			LeftWrist = Vector3.new(15, 0, 0),
			RightShoulder = Vector3.new(125.154, 43.649, -43.361),
			RightElbow = Vector3.new(37.75, 0, 0),
			RightWrist = Vector3.new(-14, 0, 0),
		}),
	},
	-- Rip both hands outward for Supernova
	{
		Time = 1.05, HoverY = -0.258, LungeZ = 0.086, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.098, 0, 0),
			Root = Vector3.new(5, 3, -5),
			Waist = Vector3.new(9, 0, 4),
			Neck = Vector3.new(5, -3, 0),
			LeftHip = Vector3.new(-4.879, 13.293, -12.497),
			LeftKnee = Vector3.new(-31.597, 0, 0),
			LeftAnkle = Vector3.new(32.106, -5.77, 17.146),
			RightHip = Vector3.new(44.35, -9.674, 18.469),
			RightKnee = Vector3.new(-53.295, 0, 0),
			RightAnkle = Vector3.new(6.313, 5.708, -0.47),
			LeftShoulder = Vector3.new(51.604, 12.924, -65.206),
			LeftElbow = Vector3.new(62.116, 0, 0),
			LeftWrist = Vector3.new(-17, 0, 0),
			RightShoulder = Vector3.new(51.976, -23.224, 73.802),
			RightElbow = Vector3.new(58.08, 0, 0),
			RightWrist = Vector3.new(-22, 0, 0),
		}),
	},
	-- Drop the weight into the back heel
	{
		Time = 1.24, HoverY = -0.234, LungeZ = -0.061,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.037, 0, 0),
			Root = Vector3.new(-3, -4, -1),
			Waist = Vector3.new(0, 4, 1),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(42.582, 16.285, -13.051),
			LeftKnee = Vector3.new(-52.343, 0, 0),
			LeftAnkle = Vector3.new(14.424, -5.713, 0.739),
			RightHip = Vector3.new(28.931, -10.132, 8.291),
			RightKnee = Vector3.new(-57.034, 0, 0),
			RightAnkle = Vector3.new(31.895, 5.739, -2.311),
			LeftShoulder = Vector3.new(0.14, 32.823, -16.372),
			LeftElbow = Vector3.new(109.078, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-14.523, -24.326, 50.981),
			RightElbow = Vector3.new(114.637, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.021, 0.061, 0.069, 0.036, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0.012, 0.021, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0.019, 0.059, 0.049, 0.005, 0, 0, 0.01, 0.046, 0.072, 0.071, 0.039, 0.012, 0,
}

return {
	UnitId = "Choso",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, dirXZ, _yaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		local muzzleFallback = origin + dirXZ * (2.3 * scale)
		local endPos = AAA.GetLineEnd(ctx, origin, dirXZ)
		local function muzzle(): Vector3
			return AAA.GetRigPoint(ctx, "Hands", muzzleFallback) + dirXZ * (0.12 * scale)
		end
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end

		-- Act 1 (0.00 -> 0.58): Choso__ConvergenceBead + Choso__SonicCollar between clasped Hands!
		AAA.AtCastTime(ctx, scope, 0.18, function()
			local start = muzzle()
			AAA.SpawnOrbitalCharge(scope, ctx.VFXFolder, start, start, 0.48 * scale, 0.24 * scale, SCARLET, BLOOD, 0.40, muzzle, "Choso__ConvergenceBead", "Choso__SonicCollar")
		end)
		AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 8.5 * scale, 1.6 * scale, BLOOD, DARK_BLOOD, 0.52, "Choso__SonicCollar")
		AAA.AtCastTime(ctx, scope, 0.46, function()
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, muzzle(), SCARLET, 1.85 * scale, 0.14)
		end)

		-- Act 2 (0.60s): MACH-1 PIERCING BLOOD — Choso__PiercingJet + Choso__ConvergenceFilaments + Choso__SonicCollar!
		AAA.AtCastTime(ctx, scope, 0.60, function()
			local start = muzzle()
			AAA.SpawnBeamAssembly(
				scope,
				ctx.VFXFolder,
				start,
				endPos,
				0.26 * scale,
				0.72 * scale,
				CORE,
				BLOOD,
				DARK_BLOOD,
				2,
				0.42,
				muzzle,
				"Choso__ConvergenceFilaments",
				"Choso__SonicCollar",
				"Choso__PiercingJet"
			)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 2.0 * scale, 11.5 * scale, BLOOD, DARK_BLOOD, 0.38, "Choso__SonicCollar")
			AAA.PlayCameraJuice(ctx, 1, start, BLOOD)
		end)

		-- Act 3 (1.05s): BLOOD POISON SUPERNOVA — Choso__BloodSpikes + Choso__PoisonSplinters!
		AAA.AtCastTime(ctx, scope, 1.05, function()
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 9.2 * scale, CORE, BLOOD, 0.42, "Choso__BloodSpikes", "Choso__SonicCollar")
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Choso__PoisonSplinters", target + Vector3.new(0, 1.0 * scale, 0), 2.4 * scale, 10.5 * scale, SCARLET, DARK_BLOOD, 0.48, nil)
			AAA.SpawnCutLines(scope, ctx.VFXFolder, target + Vector3.new(0, 1.2 * scale, 0), 14, 20 * scale, SCARLET, DARK_BLOOD, 0.40)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.2 * scale, 14.0 * scale, BLOOD, DARK_BLOOD, 0.46, "Choso__SonicCollar")
			AAA.EmitInkedBurst(scope, ctx.VFXFolder, target, "Impact_14", CORE, SCARLET, DARK_BLOOD, 6, 6.2 * scale, 18, 0.34, 0.90)
			AAA.PlayCameraJuice(ctx, 2, target, BLOOD)
		end)
	end,
}
