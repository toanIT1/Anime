--!strict
-- Aizen — Shattered Reflection / Hado #90 Kurohitsugi (3.20s, HitTimings: {0.70, 1.65, 2.55}, Range: 26, Global)
-- v3 AAA Overhaul: Regal Kyoka Suigetsu palm command -> Levitating skyward Kurohitsugi summons ->
-- Bespoke Towering Gothic AAA_KurohitsugiBox Monolith + AnimeMagicCircle + Piercing Cross Beams + Shatter Implosion!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 3.20
local VIOLET = Color3.fromRGB(154, 62, 255)
local LAVENDER = Color3.fromRGB(224, 182, 255)
local SILVER = Color3.fromRGB(235, 242, 255)
local OBSIDIAN = Color3.fromRGB(16, 8, 30)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Palm turns over with a quiet step into the reflection
	{
		Time = 0.28, HoverY = -0.135, LungeZ = 0.074,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.074, 0, 0),
			Root = Vector3.new(2, 9, 3),
			Waist = Vector3.new(4, -13, -2),
			Neck = Vector3.new(3, 3, -4),
			LeftHip = Vector3.new(30.451, 6.052, -4.955),
			LeftKnee = Vector3.new(-44.424, 0, 0),
			LeftAnkle = Vector3.new(12.409, -5.65, -2.342),
			RightHip = Vector3.new(1.283, -25.296, 6.25),
			RightKnee = Vector3.new(-28.302, 0, 0),
			RightAnkle = Vector3.new(24.7, 5.795, -7.874),
			LeftShoulder = Vector3.new(-7.656, 6.905, -13.351),
			LeftElbow = Vector3.new(125.055, 0, 0),
			LeftWrist = Vector3.new(17, 0, 0),
			RightShoulder = Vector3.new(-45.641, 3.394, 35.551),
			RightElbow = Vector3.new(110.31, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Break the reflection at arm’s length
	{
		Time = 0.7, HoverY = -0.221, LungeZ = 0.221, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.111, 0, 0),
			Root = Vector3.new(-6, -12, 4),
			Waist = Vector3.new(-7, -14, -4),
			Neck = Vector3.new(8, 19, -2),
			LeftHip = Vector3.new(53.287, 16.162, -24.151),
			LeftKnee = Vector3.new(-54.739, 0, 0),
			LeftAnkle = Vector3.new(12.054, -5.71, 0.567),
			RightHip = Vector3.new(-3.426, -7.387, 11.61),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(27.347, 5.76, -17.944),
			LeftShoulder = Vector3.new(72.634, -8.525, -6.3),
			LeftElbow = Vector3.new(87.441, 0, 0),
			LeftWrist = Vector3.new(-21, 0, 0),
			RightShoulder = Vector3.new(-5.505, 34.949, 38.896),
			RightElbow = Vector3.new(96.865, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Fold the left hand into the chest, open the right low
	{
		Time = 1.03, HoverY = -0.16, LungeZ = 0.086,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.012, 0, 0),
			Root = Vector3.new(2, -8, -1),
			Waist = Vector3.new(4, -2, 1),
			Neck = Vector3.new(2, 8, -4),
			LeftHip = Vector3.new(31.801, 20.167, -14.617),
			LeftKnee = Vector3.new(-25.254, 0, 0),
			LeftAnkle = Vector3.new(-6.497, -5.742, 2.563),
			RightHip = Vector3.new(-4.222, -9.601, 13.982),
			RightKnee = Vector3.new(-26.108, 0, 0),
			RightAnkle = Vector3.new(29.948, 5.799, -13.152),
			LeftShoulder = Vector3.new(6.421, -26.615, 3.711),
			LeftElbow = Vector3.new(121.959, 0, 0),
			LeftWrist = Vector3.new(11, 0, 0),
			RightShoulder = Vector3.new(-24.881, -9.747, 51.859),
			RightElbow = Vector3.new(113.337, 0, 0),
			RightWrist = Vector3.new(12, 0, 0),
		}),
	},
	-- Raise the right palm as though lifting the coffin
	{
		Time = 1.41, HoverY = -0.209, LungeZ = 0.037,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.111, 0, 0),
			Root = Vector3.new(2, -12, -5),
			Waist = Vector3.new(10, 5, 3),
			Neck = Vector3.new(7, 7, 1),
			LeftHip = Vector3.new(30.544, 24.121, -15.647),
			LeftKnee = Vector3.new(-22.511, 0, 0),
			LeftAnkle = Vector3.new(-8.882, -5.78, 5.699),
			RightHip = Vector3.new(7.764, -2.428, 16.128),
			RightKnee = Vector3.new(-47.845, 0, 0),
			RightAnkle = Vector3.new(39.287, 5.803, -10.142),
			LeftShoulder = Vector3.new(-25.958, -2.03, -9.314),
			LeftElbow = Vector3.new(119.451, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(65.589, 15.619, 8.913),
			RightElbow = Vector3.new(72.612, 0, 0),
			RightWrist = Vector3.new(-23, 0, 0),
		}),
	},
	-- Kurohitsugi locks on the held palm
	{
		Time = 1.65, HoverY = -0.221, LungeZ = 0.184, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.074, 0, 0),
			Root = Vector3.new(-5, 12, -4),
			Waist = Vector3.new(0, 14, 3),
			Neck = Vector3.new(7, -21, -1),
			LeftHip = Vector3.new(38.569, 4.813, -2.067),
			LeftKnee = Vector3.new(-23.747, 0, 0),
			LeftAnkle = Vector3.new(-9.824, -5.763, 4.081),
			RightHip = Vector3.new(-7.26, -32.328, 12.786),
			RightKnee = Vector3.new(-21.722, 0, 0),
			RightAnkle = Vector3.new(36.644, 5.791, -14.723),
			LeftShoulder = Vector3.new(-5.599, -36.052, -38.785),
			LeftElbow = Vector3.new(97.927, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(79.011, 9.015, 9.115),
			RightElbow = Vector3.new(82.835, 0, 0),
			RightWrist = Vector3.new(-25, 0, 0),
		}),
	},
	-- Rotate the wrist inward while the coffin seals
	{
		Time = 2.1, HoverY = -0.197, LungeZ = 0.172,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.049, 0, 0),
			Root = Vector3.new(-4, 9, -3),
			Waist = Vector3.new(-3, 12, 3),
			Neck = Vector3.new(6, -18, -2),
			LeftHip = Vector3.new(36.582, 6.924, -3.988),
			LeftKnee = Vector3.new(-22.906, 0, 0),
			LeftAnkle = Vector3.new(-9.629, -5.752, 3.24),
			RightHip = Vector3.new(-10.174, -29.473, 11.213),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(32.594, 5.791, -14.667),
			LeftShoulder = Vector3.new(13.63, -19.448, -9.223),
			LeftElbow = Vector3.new(103.162, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(66.011, 7.933, 5.329),
			RightElbow = Vector3.new(100.013, 0, 0),
			RightWrist = Vector3.new(10, 0, 0),
		}),
	},
	-- Cut downward to collapse the coffin
	{
		Time = 2.55, HoverY = -0.332, LungeZ = 0.406, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.074, 0, 0),
			Root = Vector3.new(-9, 15, -4),
			Waist = Vector3.new(-11, 14, 4),
			Neck = Vector3.new(13, -24, 0),
			LeftHip = Vector3.new(52.446, 1.734, -1.937),
			LeftKnee = Vector3.new(-51.61, 0, 0),
			LeftAnkle = Vector3.new(8.306, -5.786, 6.504),
			RightHip = Vector3.new(-14.806, -38.436, 9.9),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(41.99, 5.753, -18.491),
			LeftShoulder = Vector3.new(10.907, -34.387, -39.333),
			LeftElbow = Vector3.new(89.906, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(53.509, 3.606, 14.21),
			RightElbow = Vector3.new(69.949, 0, 0),
			RightWrist = Vector3.new(-15, 0, 0),
		}),
	},
	-- Reclaim a loose silhouette before the dust clears
	{
		Time = 2.87, HoverY = -0.148, LungeZ = 0.148,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.049, 0, 0),
			Root = Vector3.new(0, 9, -3),
			Waist = Vector3.new(1, 4, 1),
			Neck = Vector3.new(2, -11, 0),
			LeftHip = Vector3.new(27.047, 7.291, -2.733),
			LeftKnee = Vector3.new(-38.15, 0, 0),
			LeftAnkle = Vector3.new(11.144, -5.736, 2.114),
			RightHip = Vector3.new(8.348, -24.675, 11.3),
			RightKnee = Vector3.new(-39.154, 0, 0),
			RightAnkle = Vector3.new(33.33, 5.773, -5.052),
			LeftShoulder = Vector3.new(-47.633, -29.371, -64.303),
			LeftElbow = Vector3.new(88.866, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-11.72, -0.943, 11.28),
			RightElbow = Vector3.new(126.774, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.018, 0.038, 0.05, 0.052, 0.038, 0.014, 0, 0, 0, 0, 0.002, 0.001, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0.002, 0.004, 0.001, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.003, 0.013, 0.02,
	0.019, 0.003, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0.001, 0.003, 0.004, 0.004, 0.003, 0, 0, 0, 0, 0,
	0.016, 0.028, 0.028, 0.015, 0, 0, 0, 0, 0, 0.014, 0.033, 0.047, 0.05, 0.044, 0.027, 0.011,
	0,
}

return {
	UnitId = "Aizen",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local _origin, target, _dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end
		AAA.PlayRigTrail(ctx, scope, "LeftHand", 0.55, 0.22, 0.31, SILVER, VIOLET)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 2.38, 0.30, 0.74, LAVENDER, VIOLET)

		-- Act 1 (0.00 -> 0.70): Spiritual Pressure Aura + Aizen__MirrorSeal + Aizen__ReflectionShard
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 3.2 * scale, 6.8 * scale, LAVENDER, VIOLET, 1.55)
		AAA.SpawnFloorSigilMesh(scope, ctx.VFXFolder, "Aizen__MirrorSeal", casterFloor, 7.2 * scale, SILVER, VIOLET, 2.55, 0.65)
		AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Aizen__ReflectionShard", target + Vector3.new(0, 2.2 * scale, 0), 5.6 * scale, 11.5 * scale, SILVER, VIOLET, 1.15, 0.70, Enum.Material.Glass)

		-- Act 2 (0.70s): Shattered Reflection Hypnosis Wave!
		AAA.AtCastTime(ctx, scope, 0.70, function()
			local hand = AAA.GetRigPoint(ctx, "LeftHand", casterFloor + Vector3.yAxis * (3.2 * scale))
			AAA.EmitChromaticRing(scope, ctx.VFXFolder, hand, 8.0 * scale, 0.35)
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Aizen__ReflectionShard", hand, 1.6 * scale, 4.4 * scale, SILVER, VIOLET, 0.36, nil, Enum.Material.Glass)
			AAA.SpawnCutLines(scope, ctx.VFXFolder, target + Vector3.new(0, 1.8 * scale, 0), 10, 18 * scale, SILVER, OBSIDIAN, 0.45)
			AAA.SpawnFloorSigilMesh(scope, ctx.VFXFolder, "Aizen__MirrorSeal", targetFloor, 9.2 * scale, LAVENDER, VIOLET, 2.20, -0.75)
		end)

		-- Act 3 (1.59 -> 2.55): HADO #90 KUROHITSUGI — Aizen__KurohitsugiCoffin + Aizen__CoffinLock + Aizen__VoidCompression!
		AAA.AtCastTime(ctx, scope, 1.59, function()
			AAA.SpawnKurohitsugiMonolith(
				scope,
				ctx.VFXFolder,
				targetFloor,
				scale * 0.87,
				1.48,
				0.96,
				"Aizen__KurohitsugiCoffin",
				"Aizen__CoffinLock",
				"Aizen__CollapseSplinters"
			)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.5 * scale, 14.5 * scale, VIOLET, OBSIDIAN, 0.55)
		end)
		AAA.AtCastTime(ctx, scope, 1.65, function()
			local compCF = CFrame.new(targetFloor + Vector3.new(0, 3.2 * scale, 0)) * CFrame.Angles(0, flatYaw, 0)
			AAA.SpawnWaveArcMesh(scope, ctx.VFXFolder, "Aizen__VoidCompression", compCF, 9.5 * scale, 2.4 * scale, 0, LAVENDER, VIOLET, 0.75)
		end)

		-- Act 4 (2.55s): Gravity Crush Implosion + Aizen__VoidCompression + Aizen__CollapseSplinters!
		AAA.AtCastTime(ctx, scope, 2.55, function()
			AAA.PlayImpactFrame(ctx, "FourteenFrameStrobe", nil, target + Vector3.new(0, 3.5 * scale, 0))
			local blastCF = CFrame.new(targetFloor + Vector3.new(0, 2.2 * scale, 0)) * CFrame.Angles(0, flatYaw, 0)
			AAA.SpawnWaveArcMesh(scope, ctx.VFXFolder, "Aizen__VoidCompression", blastCF, 3.2 * scale, 13.5 * scale, 2.0 * scale, SILVER, VIOLET, 0.52)
			AAA.SpawnHelixColumn(scope, ctx.VFXFolder, targetFloor, 5.2 * scale, 22.0 * scale, LAVENDER, VIOLET, 0.65)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 3.0 * scale, 18.0 * scale, LAVENDER, OBSIDIAN, 0.58)
			AAA.PlayCameraJuice(ctx, 3, target, VIOLET)
		end)
	end,
}
