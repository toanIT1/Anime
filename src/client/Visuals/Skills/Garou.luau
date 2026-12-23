--!strict
-- Garou — Flowing Counter (2.35s, HitTimings: {0.30, 1.60}, Range: 7, SelfBuff + Counter)
-- v3 AAA Overhaul: Low feline Water Stream Rock Smashing Fist martial guard -> smooth Tai-Chi deflection orbit ->
-- Explosive +3.6 stud Flowing Counter lunge + Dual Cyan & Crimson 3D AAA_SlashCrescent + Aqua AAA_HelixColumn!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 2.35
local AQUA = Color3.fromRGB(44, 208, 255)
local DEEP_BLUE = Color3.fromRGB(16, 78, 212)
local CRIMSON = Color3.fromRGB(255, 58, 92)
local CORE = Color3.fromRGB(238, 252, 255)
local INK = Color3.fromRGB(8, 16, 32)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Slide into a low open counter stance
	{
		Time = 0.15, HoverY = -0.381, LungeZ = 0.025,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.135, 0, 0),
			Root = Vector3.new(-12, 14, 8),
			Waist = Vector3.new(-7, -6, -9),
			Neck = Vector3.new(12, -8, 1),
			LeftHip = Vector3.new(68.712, 0.41, -1.264),
			LeftKnee = Vector3.new(-54.21, 0, 0),
			LeftAnkle = Vector3.new(-3.159, -5.593, -4.629),
			RightHip = Vector3.new(10.676, -31.801, 16.11),
			RightKnee = Vector3.new(-40.983, 0, 0),
			RightAnkle = Vector3.new(41.289, 5.716, -20.948),
			LeftShoulder = Vector3.new(62.723, -15.925, 1.776),
			LeftElbow = Vector3.new(95.313, 0, 0),
			LeftWrist = Vector3.new(-18, 0, 0),
			RightShoulder = Vector3.new(-16.819, -12.614, 34.006),
			RightElbow = Vector3.new(131.14, 0, 0),
			RightWrist = Vector3.new(-19, 0, 0),
		}),
	},
	-- Catch the strike with a high left palm
	{
		Time = 0.3, HoverY = -0.43, LungeZ = 0.037, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.221, 0, 0),
			Root = Vector3.new(-6, 20, 12),
			Waist = Vector3.new(-9, -10, -12),
			Neck = Vector3.new(13, -11, 3),
			LeftHip = Vector3.new(68.134, -3.959, 3.005),
			LeftKnee = Vector3.new(-62.324, 0, 0),
			LeftAnkle = Vector3.new(-1.431, -5.499, -7.787),
			RightHip = Vector3.new(-5.599, -38.171, 9.866),
			RightKnee = Vector3.new(-32.369, 0, 0),
			RightAnkle = Vector3.new(37.851, 5.637, -24.731),
			LeftShoulder = Vector3.new(90.32, -15.196, 15.211),
			LeftElbow = Vector3.new(54.75, 0, 0),
			LeftWrist = Vector3.new(-27, 0, 0),
			RightShoulder = Vector3.new(23.607, -6.18, 13.89),
			RightElbow = Vector3.new(133.481, 0, 0),
			RightWrist = Vector3.new(-12, 0, 0),
		}),
	},
	-- Follow the pressure around the body
	{
		Time = 0.62, HoverY = -0.541, LungeZ = -0.037,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.246, 0, 0),
			Root = Vector3.new(-10, 29, 11),
			Waist = Vector3.new(-4, 13, -11),
			Neck = Vector3.new(12, -36, 1),
			LeftHip = Vector3.new(74.502, -2.117, 13.985),
			LeftKnee = Vector3.new(-60.219, 0, 0),
			LeftAnkle = Vector3.new(-8.068, -5.433, -9.74),
			RightHip = Vector3.new(9.98, -45.042, 25.076),
			RightKnee = Vector3.new(-50.085, 0, 0),
			RightAnkle = Vector3.new(47.27, 5.533, -28.534),
			LeftShoulder = Vector3.new(83.774, -14.798, 10.97),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-11, 0, 0),
			RightShoulder = Vector3.new(81.463, -0.736, 66.96),
			RightElbow = Vector3.new(148.839, 0, 0),
			RightWrist = Vector3.new(-24, 0, 0),
		}),
	},
	-- Flow the right palm across and drop the left shoulder
	{
		Time = 1.05, HoverY = -0.504, LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.098, 0, 0),
			Root = Vector3.new(-10, -6, -10),
			Waist = Vector3.new(-8, -11, 8),
			Neck = Vector3.new(13, 16, -1),
			LeftHip = Vector3.new(55.587, 10.203, -23.518),
			LeftKnee = Vector3.new(-64.753, 0, 0),
			LeftAnkle = Vector3.new(17.469, -5.765, 17.546),
			RightHip = Vector3.new(42.627, 8.029, 28.643),
			RightKnee = Vector3.new(-83.063, 0, 0),
			RightAnkle = Vector3.new(49.575, 5.74, -19.453),
			LeftShoulder = Vector3.new(-17.664, 7.552, -23.697),
			LeftElbow = Vector3.new(128.06, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(102.356, 11.556, -37.427),
			RightElbow = Vector3.new(40.434, 0, 0),
			RightWrist = Vector3.new(-23, 0, 0),
		}),
	},
	-- Load the counter off the rear heel
	{
		Time = 1.43, HoverY = -0.443, LungeZ = -0.16,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.221, 0, 0),
			Root = Vector3.new(-13, -23, -11),
			Waist = Vector3.new(-10, -16, 10),
			Neck = Vector3.new(16, 34, -3),
			LeftHip = Vector3.new(53.025, 20.324, -39.445),
			LeftKnee = Vector3.new(-52.97, 0, 0),
			LeftAnkle = Vector3.new(11.044, -5.695, 22.079),
			RightHip = Vector3.new(56.007, 17.958, 7.186),
			RightKnee = Vector3.new(-80.827, 0, 0),
			RightAnkle = Vector3.new(37.356, 5.803, -12.005),
			LeftShoulder = Vector3.new(62.606, 10.189, -33.844),
			LeftElbow = Vector3.new(143.606, 0, 0),
			LeftWrist = Vector3.new(-22, 0, 0),
			RightShoulder = Vector3.new(14.829, 44.114, 35.164),
			RightElbow = Vector3.new(101.85, 0, 0),
			RightWrist = Vector3.new(-8, 0, 0),
		}),
	},
	-- Release both arms along opposing arcs
	{
		Time = 1.6, HoverY = -0.393, LungeZ = 0.836, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.184, 0, 0),
			Root = Vector3.new(-18, 18, 8),
			Waist = Vector3.new(-8, 21, -9),
			Neck = Vector3.new(20, -34, 1),
			LeftHip = Vector3.new(71.077, -2.992, 1.335),
			LeftKnee = Vector3.new(-68.609, 0, 0),
			LeftAnkle = Vector3.new(14.551, -5.689, -0.533),
			RightHip = Vector3.new(-12.743, -43.629, 7.976),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(42.09, 5.509, -29.304),
			LeftShoulder = Vector3.new(95.281, -1.524, -6.078),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-20, 0, 0),
			RightShoulder = Vector3.new(92.242, 15.39, 23.488),
			RightElbow = Vector3.new(67.518, 0, 0),
			RightWrist = Vector3.new(-15, 0, 0),
		}),
	},
	-- Continue the counter low across the line
	{
		Time = 1.77, HoverY = -0.48, LungeZ = 0.91, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.197, 0, 0),
			Root = Vector3.new(-18, 30, 9),
			Waist = Vector3.new(-13, 23, -8),
			Neck = Vector3.new(23, -42, 0),
			LeftHip = Vector3.new(75.023, -7.636, 12.355),
			LeftKnee = Vector3.new(-74.08, 0, 0),
			LeftAnkle = Vector3.new(15.525, -5.707, 0.401),
			RightHip = Vector3.new(2.752, -52.428, 20.082),
			RightKnee = Vector3.new(-31.941, 0, 0),
			RightAnkle = Vector3.new(44.237, 5.488, -29.968),
			LeftShoulder = Vector3.new(94.035, -18.644, 35.305),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(64.194, 40.399, 40.632),
			RightElbow = Vector3.new(79.802, 0, 0),
			RightWrist = Vector3.new(-16, 0, 0),
		}),
	},
	-- Circle both hands back into a measured guard
	{
		Time = 2.08, HoverY = -0.295, LungeZ = 0.418,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.074, 0, 0),
			Root = Vector3.new(-10, 8, 3),
			Waist = Vector3.new(-4, -6, -3),
			Neck = Vector3.new(11, -3, 0),
			LeftHip = Vector3.new(56.825, 4.653, -7.029),
			LeftKnee = Vector3.new(-58.406, 0, 0),
			LeftAnkle = Vector3.new(11.882, -5.697, -0.135),
			RightHip = Vector3.new(33.306, -19.289, 19.53),
			RightKnee = Vector3.new(-56.927, 0, 0),
			RightAnkle = Vector3.new(35.063, 5.803, -12.037),
			LeftShoulder = Vector3.new(30.672, -6.462, -11.443),
			LeftElbow = Vector3.new(121.326, 0, 0),
			LeftWrist = Vector3.new(-8, 0, 0),
			RightShoulder = Vector3.new(14.258, -7.303, 14.153),
			RightElbow = Vector3.new(123.29, 0, 0),
			RightWrist = Vector3.new(-7, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.033, 0.109, 0.057, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0.01, 0.04, 0.076, 0.105, 0.117, 0.108, 0.08, 0.045, 0.013, 0, 0,
	0, 0, 0, 0, 0, 0.003, 0.002, 0, 0, 0, 0, 0, 0.026, 0.112, 0.188, 0.152,
	0, 0, 0, 0, 0, 0, 0, 0.006, 0.035, 0.062, 0.069, 0.05, 0.02, 0, 0, 0,
	0.005, 0.042, 0.077, 0.087, 0.066, 0.024, 0.006, 0,
}

return {
	UnitId = "Garou",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end
		AAA.PlayRigTrail(ctx, scope, "LeftHand", 0.14, 0.84, 0.54, CORE, AQUA)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 0.63, 0.62, 0.44, CORE, AQUA)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 1.44, 0.32, 0.85, CORE, CRIMSON)

		-- Act 1 (0.00 -> 1.38): Garou__FlowingGuard martial deflection dome + Water Stream ribbons!
		AAA.SpawnBarrierDomeMesh(scope, ctx.VFXFolder, "Garou__FlowingGuard", casterFloor, 1.8 * scale, 4.6 * scale, AQUA, DEEP_BLUE, 1.38, 2.4)
		AAA.CreateBezierBeamRing(scope, ctx.VFXFolder, CFrame.new(origin + Vector3.new(0, 0.2 * scale, 0)) * CFrame.Angles(0.35, 0, 0.25), 4.6 * scale, 0.42, "Trail_20", AQUA, 6.2, 1.35)
		AAA.CreateBezierBeamRing(scope, ctx.VFXFolder, CFrame.new(origin + Vector3.new(0, 0.2 * scale, 0)) * CFrame.Angles(-0.35, 0.8, -0.25), 4.2 * scale, 0.34, "Trail_14", CORE, -7.0, 1.35)
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 2.8 * scale, 5.8 * scale, CORE, AQUA, 1.38)

		AAA.AtCastTime(ctx, scope, 0.30, function()
			local leadPalm = AAA.GetRigPoint(ctx, "LeftHand", origin + dirXZ * (1.7 * scale))
			local guardCF = CFrame.new(leadPalm) * CFrame.Angles(0, flatYaw, 0)
			AAA.SpawnWaveArcMesh(scope, ctx.VFXFolder, "Garou__WaterCounter", guardCF, 2.0 * scale, 6.4 * scale, 3.2 * scale, CORE, AQUA, 0.42)
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, leadPalm, AQUA, 2.35 * scale, 0.18)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 2.0 * scale, 9.5 * scale, AQUA, DEEP_BLUE, 0.48)
		end)

		-- Act 2 (1.48 -> 1.60s): Garou__EdgingMist lunge + Garou__FangCrosscut + Garou__CounterMarks + Garou__CounterBurst!
		AAA.AtCastTime(ctx, scope, 1.48, function()
			local handStart = AAA.GetRigPoint(ctx, "RightHand", origin)
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Garou__EdgingMist", handStart, target, 1.45 * scale, AQUA, CRIMSON, 0.36, function()
				return AAA.GetRigPoint(ctx, "RightHand", origin)
			end)
		end)
		AAA.AtCastTime(ctx, scope, 1.60, function()
			AAA.PlayImpactFrame(ctx, "DualPolaritySlash", nil, target)
			local slashCF = CFrame.new(target + Vector3.new(0, 0.8 * scale, 0)) * CFrame.Angles(0, flatYaw, 0)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, slashCF * CFrame.Angles(0, 0, math.rad(28)), 9.2 * scale, 1.45 * scale, CORE, AQUA, DEEP_BLUE, 210, 0.48, "Garou__FangCrosscut")
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, slashCF * CFrame.Angles(0, 0, math.rad(-28)), 8.6 * scale, 1.35 * scale, CORE, CRIMSON, INK, 210, 0.48, "Garou__FangCrosscut")
			AAA.SpawnWaveArcMesh(scope, ctx.VFXFolder, "Garou__WaterCounter", slashCF, 2.8 * scale, 9.2 * scale, 4.2 * scale, CORE, AQUA, 0.44)
			AAA.SpawnBladeClusterMesh(scope, ctx.VFXFolder, "Garou__CounterMarks", slashCF * CFrame.Angles(0, 0, math.rad(-22)), 3.2 * scale, 7.6 * scale, 3.8 * scale, CRIMSON, INK, 0.42)
			AAA.SpawnHelixColumn(scope, ctx.VFXFolder, targetFloor, 3.1 * scale, 8.6 * scale, CORE, AQUA, 0.44)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 8.8 * scale, CORE, AQUA, 0.44, "Garou__CounterBurst")
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.4 * scale, 14.5 * scale, AQUA, INK, 0.50)
			AAA.PlayCameraJuice(ctx, 3, target, AQUA)
		end)
	end,
}
