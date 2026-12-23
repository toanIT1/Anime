--!strict
-- Akainu — Meteor Volcano (2.75s, HitTimings: {0.85, 1.45, 2.05}, Range: 24, CircleAoE)
-- v3 AAA Overhaul: Admiral Ryusei Kazan alternating skyward volcanic punches ->
-- 3 Sky-Raining Molten CrackedLava Meteors + Giant 3D AAA_TitanFist Magma Fists -> Volcanic Crater & Lava Helix Geyser!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 2.75
local MAGMA = Color3.fromRGB(255, 78, 18)
local LAVA_CORE = Color3.fromRGB(255, 214, 72)
local CRIMSON = Color3.fromRGB(185, 24, 14)
local ASH = Color3.fromRGB(48, 36, 34)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Anchor the wide stance and haul the right fist down
	{
		Time = 0.28, HoverY = -0.418, LungeZ = -0.148,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.184, 0, 0),
			Root = Vector3.new(-11, -15, -9),
			Waist = Vector3.new(-17, -19, 11),
			Neck = Vector3.new(20, 26, -3),
			LeftHip = Vector3.new(52.258, 15.537, -31.919),
			LeftKnee = Vector3.new(-51.753, 0, 0),
			LeftAnkle = Vector3.new(9.087, -5.742, 19.307),
			RightHip = Vector3.new(49.537, 11.815, 15.093),
			RightKnee = Vector3.new(-78.202, 0, 0),
			RightAnkle = Vector3.new(39.09, 5.799, -13.128),
			LeftShoulder = Vector3.new(-8.188, 71.011, -33.842),
			LeftElbow = Vector3.new(110.994, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(29.095, 41.354, 23.818),
			RightElbow = Vector3.new(72.505, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Open the chest and wind the first volcano shot
	{
		Time = 0.68, HoverY = -0.492, LungeZ = -0.123,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.184, 0, 0),
			Root = Vector3.new(5, -20, -9),
			Waist = Vector3.new(12, -18, 8),
			Neck = Vector3.new(12, 26, -2),
			LeftHip = Vector3.new(36.549, 19.281, -31.256),
			LeftKnee = Vector3.new(-56.16, 0, 0),
			LeftAnkle = Vector3.new(12.328, -5.722, 20.546),
			RightHip = Vector3.new(38.052, 19.399, 16.768),
			RightKnee = Vector3.new(-87.846, 0, 0),
			RightAnkle = Vector3.new(43.725, 5.791, -14.734),
			LeftShoulder = Vector3.new(-97.19, 56.377, 63.893),
			LeftElbow = Vector3.new(111.946, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(19.391, 62.312, 56.792),
			RightElbow = Vector3.new(86.714, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Right fist erupts upward and off-axis
	{
		Time = 0.85, HoverY = -0.197, LungeZ = 0.061, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.135, 0, 0),
			Root = Vector3.new(5, 12, -5),
			Waist = Vector3.new(13, 20, 11),
			Neck = Vector3.new(18, -24, -3),
			LeftHip = Vector3.new(19.551, -0.571, -12.064),
			LeftKnee = Vector3.new(-16.9, 0, 0),
			LeftAnkle = Vector3.new(-6.811, -5.787, 15.213),
			RightHip = Vector3.new(3.107, -27.212, 23.955),
			RightKnee = Vector3.new(-37.364, 0, 0),
			RightAnkle = Vector3.new(33.579, 5.774, -16.774),
			LeftShoulder = Vector3.new(-26.775, -20.408, -70.161),
			LeftElbow = Vector3.new(96.997, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(51.763, 20.349, 93.845),
			RightElbow = Vector3.new(100.653, 0, 0),
			RightWrist = Vector3.new(9, 0, 0),
		}),
	},
	-- Catch the weight through the right leg and reset left
	{
		Time = 1.13, HoverY = -0.443, LungeZ = 0.049, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.184, 0, 0),
			Root = Vector3.new(-8, 19, -6),
			Waist = Vector3.new(-10, 19, 8),
			Neck = Vector3.new(13, -30, 1),
			LeftHip = Vector3.new(53.527, -7.844, -6.278),
			LeftKnee = Vector3.new(-48.766, 0, 0),
			LeftAnkle = Vector3.new(4.617, -5.751, 18.633),
			RightHip = Vector3.new(32.018, -23.704, 38.558),
			RightKnee = Vector3.new(-70.971, 0, 0),
			RightAnkle = Vector3.new(53.564, 5.744, -19.175),
			LeftShoulder = Vector3.new(39.828, -53.864, -22.923),
			LeftElbow = Vector3.new(72.19, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(50.23, -81.111, 55.35),
			RightElbow = Vector3.new(127.049, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Left fist fires on a lower angle
	{
		Time = 1.45, HoverY = -0.271, LungeZ = 0.16, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.16, 0, 0),
			Root = Vector3.new(-3, -15, 6),
			Waist = Vector3.new(8, -19, -8),
			Neck = Vector3.new(16, 29, 1),
			LeftHip = Vector3.new(44.686, 13.65, -33.543),
			LeftKnee = Vector3.new(-64.315, 0, 0),
			LeftAnkle = Vector3.new(26.676, -5.804, 10.64),
			RightHip = Vector3.new(7.445, -1.003, 17.219),
			RightKnee = Vector3.new(-22.75, 0, 0),
			RightAnkle = Vector3.new(20.214, 5.655, -23.971),
			LeftShoulder = Vector3.new(68.231, -20.223, -80.457),
			LeftElbow = Vector3.new(89.184, 0, 0),
			LeftWrist = Vector3.new(10, 0, 0),
			RightShoulder = Vector3.new(-11.142, 33.251, 56.678),
			RightElbow = Vector3.new(82.93, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Walk into the last molten punch
	{
		Time = 1.76, HoverY = -0.467, LungeZ = 0.332,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.111, 0, 0),
			Root = Vector3.new(-7, -13, 6),
			Waist = Vector3.new(-9, -17, -2),
			Neck = Vector3.new(11, 23, 0),
			LeftHip = Vector3.new(67.044, 7.184, -29.664),
			LeftKnee = Vector3.new(-84.355, 0, 0),
			LeftAnkle = Vector3.new(27.701, -5.737, 2.171),
			RightHip = Vector3.new(7.585, -4.564, 13.991),
			RightKnee = Vector3.new(-45.774, 0, 0),
			RightAnkle = Vector3.new(46.631, 5.705, -21.547),
			LeftShoulder = Vector3.new(27.383, 46.175, -33.73),
			LeftElbow = Vector3.new(142.163, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-9.032, 26.147, 42.707),
			RightElbow = Vector3.new(106.604, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Magma fist drives directly from the braced shoulder
	{
		Time = 2.05, HoverY = -0.443, LungeZ = 0.873, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.221, 0, 0),
			Root = Vector3.new(-17, 24, 8),
			Waist = Vector3.new(-11, 24, -9),
			Neck = Vector3.new(18, -40, 0),
			LeftHip = Vector3.new(73.18, -3.899, 7.645),
			LeftKnee = Vector3.new(-69.61, 0, 0),
			LeftAnkle = Vector3.new(11.826, -5.665, -1.688),
			RightHip = Vector3.new(-12.739, -49.769, 10.364),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(40.042, 5.428, -31.722),
			LeftShoulder = Vector3.new(37.953, -49.803, -20.681),
			LeftElbow = Vector3.new(67.764, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(84.247, 5.714, 44.609),
			RightElbow = Vector3.new(82.886, 0, 0),
			RightWrist = Vector3.new(-13, 0, 0),
		}),
	},
	-- Drag the shoulder out of the strike
	{
		Time = 2.32, HoverY = -0.381, LungeZ = 0.615, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.16, 0, 0),
			Root = Vector3.new(-9, 13, 5),
			Waist = Vector3.new(-6, 12, -6),
			Neck = Vector3.new(11, -20, 0),
			LeftHip = Vector3.new(62.691, 0.044, -3.776),
			LeftKnee = Vector3.new(-67.663, 0, 0),
			LeftAnkle = Vector3.new(13.778, -5.685, -0.737),
			RightHip = Vector3.new(16.85, -27.339, 23.826),
			RightKnee = Vector3.new(-47.267, 0, 0),
			RightAnkle = Vector3.new(40.411, 5.685, -22.574),
			LeftShoulder = Vector3.new(33.243, -17.759, -3.51),
			LeftElbow = Vector3.new(80.694, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(22.078, -20.385, 20.649),
			RightElbow = Vector3.new(120.227, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Settle into the wide base again
	{
		Time = 2.56, HoverY = -0.172, LungeZ = 0.209,
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(0, 4, 0),
			Waist = Vector3.new(0, 3, 1),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(29.506, 10.42, -7.487),
			LeftKnee = Vector3.new(-48.203, 0, 0),
			LeftAnkle = Vector3.new(19.365, -5.725, 1.445),
			RightHip = Vector3.new(5.865, -20.094, 8.599),
			RightKnee = Vector3.new(-37.845, 0, 0),
			RightAnkle = Vector3.new(32.969, 5.787, -6.581),
			LeftShoulder = Vector3.new(-51.274, -19.39, -63.04),
			LeftElbow = Vector3.new(96.073, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-58.261, 13.837, 51.278),
			RightElbow = Vector3.new(94.42, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.02, 0.061, 0.099, 0.116, 0.093, 0.044, 0.002, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0.02, 0.059, 0.082, 0.046, 0, 0.004, 0.007, 0.004, 0, 0,
	0, 0, 0, 0, 0, 0.004, 0.014, 0.023, 0.029, 0.029, 0.02, 0.001, 0, 0, 0, 0.007,
	0.011, 0.008, 0, 0, 0, 0, 0, 0, 0.001, 0.006, 0.008, 0.008, 0.005, 0, 0, 0,
	0.003, 0.007, 0.004, 0, 0, 0, 0, 0, 0.002, 0.01, 0.007, 0, 0, 0, 0.001, 0.037,
	0.055, 0.025, 0.006, 0,
}

return {
	UnitId = "Akainu",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local rightXZ = Vector3.new(-dirXZ.Z, 0, dirXZ.X)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end

		-- Act 1 (0.00s): Volcanic Magma Aura + rising ash smoke
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 3.6 * scale, 7.2 * scale, LAVA_CORE, MAGMA, 2.20)
		AAA.SpawnSmokeSandwich(scope, ctx.VFXFolder, casterFloor + Vector3.new(0, 0.8, 0), 4.5 * scale, 8, ASH, 1.50)

		-- Wave 1 (0.45 -> 0.85): Akainu__MeteorCore + Akainu__VolcanicFist + Akainu__Fissure + Akainu__CinderFragments
		AAA.AtCastTime(ctx, scope, 0.45, function()
			local land1 = targetFloor - rightXZ * (3.8 * scale) + Vector3.new(0, 0.6 * scale, 0)
			local sky1 = land1 - dirXZ * (12 * scale) + Vector3.new(0, 26 * scale, 0)
			AAA.SpawnFlyingWeapon(scope, ctx.VFXFolder, sky1, land1, "Meteor", LAVA_CORE, MAGMA, 1.25 * scale, 0.38, 0, "Akainu__MeteorCore")
		end)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 0.67, 0.25, 0.62, LAVA_CORE, MAGMA)
		AAA.PlayRigTrail(ctx, scope, "LeftHand", 1.26, 0.26, 0.62, LAVA_CORE, CRIMSON)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 1.83, 0.30, 0.76, LAVA_CORE, MAGMA)
		AAA.AtCastTime(ctx, scope, 0.85, function()
			local fist = AAA.GetRigPoint(ctx, "RightHand", origin + Vector3.yAxis * (2.5 * scale))
			AAA.SpawnTitanFist(scope, ctx.VFXFolder, fist, fist + Vector3.yAxis * (12 * scale), MAGMA, LAVA_CORE, 0.61 * scale, 0.20, Enum.Material.CrackedLava, "Akainu__VolcanicFist")
			local p1 = targetFloor - rightXZ * (3.8 * scale)
			AAA.SpawnFloorCrackMesh(scope, ctx.VFXFolder, "Akainu__Fissure", p1, 6.2 * scale, flatYaw + 0.3, ASH, MAGMA, 1.10)
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Akainu__CinderFragments", p1 + Vector3.new(0, 1.2 * scale, 0), 2.4 * scale, 8.5 * scale, LAVA_CORE, ASH, 0.52, nil, Enum.Material.CrackedLava)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, p1 + Vector3.new(0, 1.2 * scale, 0), 7.5 * scale, LAVA_CORE, MAGMA, 0.44)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, p1, 2.2 * scale, 11.5 * scale, MAGMA, ASH, 0.48)
			AAA.SpawnSmokeSandwich(scope, ctx.VFXFolder, p1 + Vector3.new(0, 1.5 * scale, 0), 4.8 * scale, 7, ASH, 0.85)
		end)

		-- Wave 2 (1.05 -> 1.45): Second Akainu__MeteorCore + Akainu__VolcanicFist right-flank!
		AAA.AtCastTime(ctx, scope, 1.05, function()
			local land2 = targetFloor + rightXZ * (3.8 * scale) + Vector3.new(0, 0.6 * scale, 0)
			local sky2 = land2 - dirXZ * (10 * scale) + Vector3.new(0, 28 * scale, 0)
			AAA.SpawnFlyingWeapon(scope, ctx.VFXFolder, sky2, land2, "Meteor", LAVA_CORE, CRIMSON, 1.35 * scale, 0.38, 0, "Akainu__MeteorCore")
		end)
		AAA.AtCastTime(ctx, scope, 1.45, function()
			local fist = AAA.GetRigPoint(ctx, "LeftHand", origin + Vector3.yAxis * (2.5 * scale))
			AAA.SpawnTitanFist(scope, ctx.VFXFolder, fist, fist + Vector3.yAxis * (13 * scale), CRIMSON, MAGMA, 0.63 * scale, 0.21, Enum.Material.CrackedLava, "Akainu__VolcanicFist")
			local p2 = targetFloor + rightXZ * (3.8 * scale)
			AAA.SpawnFloorCrackMesh(scope, ctx.VFXFolder, "Akainu__Fissure", p2, 6.8 * scale, flatYaw - 0.5, ASH, CRIMSON, 1.15)
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Akainu__CinderFragments", p2 + Vector3.new(0, 1.2 * scale, 0), 2.8 * scale, 9.2 * scale, LAVA_CORE, CRIMSON, 0.56, nil, Enum.Material.CrackedLava)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, p2 + Vector3.new(0, 1.2 * scale, 0), 8.2 * scale, LAVA_CORE, CRIMSON, 0.46)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, p2, 2.4 * scale, 12.5 * scale, MAGMA, ASH, 0.50)
			AAA.SpawnSmokeSandwich(scope, ctx.VFXFolder, p2 + Vector3.new(0, 1.5 * scale, 0), 5.2 * scale, 7, ASH, 0.85)
		end)

		-- Wave 3 (1.94 -> 2.05): GIANT DAI FUNKA Akainu__VolcanicFist + Akainu__ImpactCaldera + Akainu__MagmaGeyser!
		AAA.AtCastTime(ctx, scope, 1.94, function()
			local fist = AAA.GetRigPoint(ctx, "RightHand", origin + dirXZ * (2.0 * scale))
			AAA.SpawnTitanFist(scope, ctx.VFXFolder, fist, target + Vector3.new(0, 1.0 * scale, 0), MAGMA, LAVA_CORE, 1.05 * scale, 0.18, Enum.Material.CrackedLava, "Akainu__VolcanicFist")
		end)
		AAA.AtCastTime(ctx, scope, 2.05, function()
			AAA.PlayImpactFrame(ctx, "SolarBlackSmash", function()
				AAA.SpawnCraterSlabs(scope, ctx.VFXFolder, targetFloor, 11.5 * scale, 12, Color3.fromRGB(46, 26, 22), MAGMA, 1.15, "Akainu__ImpactCaldera")
				AAA.SpawnFloorCrackMesh(scope, ctx.VFXFolder, "Akainu__Fissure", targetFloor, 11.2 * scale, flatYaw, ASH, MAGMA, 1.30)
			end, target)
			AAA.SpawnHelixColumn(scope, ctx.VFXFolder, targetFloor, 4.8 * scale, 19.0 * scale, LAVA_CORE, MAGMA, 0.68, "Akainu__MagmaGeyser")
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Akainu__CinderFragments", target + Vector3.new(0, 1.6 * scale, 0), 3.6 * scale, 13.5 * scale, LAVA_CORE, ASH, 0.65, nil, Enum.Material.CrackedLava)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target + Vector3.new(0, 1.5 * scale, 0), 10.5 * scale, LAVA_CORE, CRIMSON, 0.52)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 3.0 * scale, 17.5 * scale, MAGMA, ASH, 0.58)
			AAA.PlayCameraJuice(ctx, 3, target, MAGMA)
		end)
	end,
}
