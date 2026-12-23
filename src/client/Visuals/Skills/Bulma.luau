--!strict
-- Bulma — Capsule Rescue (1.20s, HitTimings: {0.35, 0.85}, Range: 26, AllyAoE)
-- v3 AAA Overhaul: Energetic Capsule Corp pod toss -> Classic DBZ POOF smoke ->
-- Futuristic Holographic Shield Dome + Cyan AnimeMagicCircle Tech Grid + Rising Emerald Healing Glints!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 1.20
local CYAN = Color3.fromRGB(56, 224, 255)
local MINT = Color3.fromRGB(82, 255, 192)
local CORE = Color3.fromRGB(238, 254, 255)
local PUFF = Color3.fromRGB(236, 244, 252)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Reach to the capsule belt with the left hand steady
	{
		Time = 0.13, HoverY = -0.16, LungeZ = -0.037,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.16, 0, 0),
			Root = Vector3.new(-3, -9, -5),
			Waist = Vector3.new(-5, -13, 5),
			Neck = Vector3.new(-9, 19, -2),
			LeftHip = Vector3.new(30.768, 22.77, -12.814),
			LeftKnee = Vector3.new(-35.242, 0, 0),
			LeftAnkle = Vector3.new(8.315, -5.775, 5.252),
			RightHip = Vector3.new(25.777, -5.751, 5.503),
			RightKnee = Vector3.new(-51.591, 0, 0),
			RightAnkle = Vector3.new(29.3, 5.666, 1.643),
			LeftShoulder = Vector3.new(-22.298, 25.637, -2.411),
			LeftElbow = Vector3.new(139.771, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-8.572, 33.701, 36.256),
			RightElbow = Vector3.new(99.463, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Bring the capsule above the shoulder
	{
		Time = 0.24, HoverY = -0.172, LungeZ = -0.184,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.148, 0, 0),
			Root = Vector3.new(4, -19, -7),
			Waist = Vector3.new(4, -17, 8),
			Neck = Vector3.new(6, 29, -4),
			LeftHip = Vector3.new(29.54, 31.002, -17.416),
			LeftKnee = Vector3.new(-16.527, 0, 0),
			LeftAnkle = Vector3.new(-15.81, -5.779, 5.642),
			RightHip = Vector3.new(17.122, 7.06, 13.401),
			RightKnee = Vector3.new(-55.15, 0, 0),
			RightAnkle = Vector3.new(34.04, 5.789, -6.775),
			LeftShoulder = Vector3.new(-57.005, 62.809, 30.685),
			LeftElbow = Vector3.new(129.026, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(86.199, 75.926, 17.445),
			RightElbow = Vector3.new(67.534, 0, 0),
			RightWrist = Vector3.new(23, 0, 0),
		}),
	},
	-- Toss the capsule along a high arc
	{
		Time = 0.35, HoverY = -0.197, LungeZ = 0.418, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.123, 0, 0),
			Root = Vector3.new(-6, 16, 7),
			Waist = Vector3.new(-6, 16, -7),
			Neck = Vector3.new(10, -27, 1),
			LeftHip = Vector3.new(47.17, -3.511, -4.096),
			LeftKnee = Vector3.new(-50.229, 0, 0),
			LeftAnkle = Vector3.new(8.737, -5.701, 0.079),
			RightHip = Vector3.new(-20.456, -36.571, 2.387),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(37.6, 5.695, -22.055),
			LeftShoulder = Vector3.new(37.918, -15.965, -5.3),
			LeftElbow = Vector3.new(82.852, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(86.776, 9.717, 24.45),
			RightElbow = Vector3.new(81.969, 0, 0),
			RightWrist = Vector3.new(-21, 0, 0),
		}),
	},
	-- Let the wrist fall after the toss
	{
		Time = 0.5, HoverY = -0.209, LungeZ = 0.418, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.135, 0, 0),
			Root = Vector3.new(-5, 12, 7),
			Waist = Vector3.new(-6, 12, -6),
			Neck = Vector3.new(5, -20, 0),
			LeftHip = Vector3.new(47.43, -0.776, -6.978),
			LeftKnee = Vector3.new(-53.87, 0, 0),
			LeftAnkle = Vector3.new(11.508, -5.694, -0.261),
			RightHip = Vector3.new(-19.288, -32.571, 4.182),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(36.894, 5.697, -21.956),
			LeftShoulder = Vector3.new(25.488, -13.819, -10.138),
			LeftElbow = Vector3.new(95.63, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(53.95, -1.96, 19.556),
			RightElbow = Vector3.new(107.656, 0, 0),
			RightWrist = Vector3.new(-20, 0, 0),
		}),
	},
	-- Open the free hand toward the rescued squad
	{
		Time = 0.68, HoverY = -0.184, LungeZ = 0.295,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.074, 0, 0),
			Root = Vector3.new(0, 8, 3),
			Waist = Vector3.new(4, 3, -4),
			Neck = Vector3.new(4, -11, -2),
			LeftHip = Vector3.new(39.788, 4.433, -8.327),
			LeftKnee = Vector3.new(-43.186, 0, 0),
			LeftAnkle = Vector3.new(3.964, -5.711, 0.612),
			RightHip = Vector3.new(-18.14, -28.092, 7.71),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(33.731, 5.751, -18.648),
			LeftShoulder = Vector3.new(44.228, 0.683, -26.957),
			LeftElbow = Vector3.new(74.737, 0, 0),
			LeftWrist = Vector3.new(-16, 0, 0),
			RightShoulder = Vector3.new(-5.045, 1.462, 10.488),
			RightElbow = Vector3.new(129.505, 0, 0),
			RightWrist = Vector3.new(-8, 0, 0),
		}),
	},
	-- Point to the deployment as the rescue wave answers
	{
		Time = 0.85, HoverY = -0.197, LungeZ = 0.221,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.123, 0, 0),
			Root = Vector3.new(-1, 5, 5),
			Waist = Vector3.new(-2, -8, -4),
			Neck = Vector3.new(7, 2, 0),
			LeftHip = Vector3.new(44.203, 6.226, -10.348),
			LeftKnee = Vector3.new(-45.955, 0, 0),
			LeftAnkle = Vector3.new(3.817, -5.669, -1.5),
			RightHip = Vector3.new(-14.173, -24.456, 8.457),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(30.84, 5.745, -19.083),
			LeftShoulder = Vector3.new(53.449, 6.399, -38.63),
			LeftElbow = Vector3.new(82.93, 0, 0),
			LeftWrist = Vector3.new(-18, 0, 0),
			RightShoulder = Vector3.new(-24.424, 8.96, 34.023),
			RightElbow = Vector3.new(119.322, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Let the pointing hand fall into a relaxed stop
	{
		Time = 1.02, HoverY = -0.098, LungeZ = 0.074,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.037, 0, 0),
			Root = Vector3.new(1, 3, 2),
			Waist = Vector3.new(0, -4, -1),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(26.787, 11.672, -7.346),
			LeftKnee = Vector3.new(-37.498, 0, 0),
			LeftAnkle = Vector3.new(10.729, -5.682, -0.875),
			RightHip = Vector3.new(2.389, -19.458, 5.225),
			RightKnee = Vector3.new(-25.067, 0, 0),
			RightAnkle = Vector3.new(21.781, 5.783, -6.051),
			LeftShoulder = Vector3.new(-13.857, 14.45, -13.161),
			LeftElbow = Vector3.new(111.853, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-53.05, 18.736, 56.989),
			RightElbow = Vector3.new(92.991, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.026, 0.054, 0.005, 0, 0, 0, 0, 0, 0.017, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0.005, 0.035, 0.034, 0.012, 0,
}

return {
	UnitId = "Bulma",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, _target, dirXZ, _yaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local deployFloor = casterFloor + dirXZ * (6.5 * scale)
		local deployPos = Vector3.new(deployFloor.X, floorY + 0.8 * scale, deployFloor.Z)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end

		-- Act 1 (0.22 -> 0.35): Bulma__RescueCapsule + Bulma__CapsuleContrail arced from RightHand!
		AAA.AtCastTime(ctx, scope, 0.22, function()
			local hand = AAA.GetRigPoint(ctx, "RightHand", origin + dirXZ * scale + Vector3.yAxis * scale)
			AAA.SpawnFlyingWeapon(scope, ctx.VFXFolder, hand, deployPos, "Capsule", CYAN, CORE, 0.58 * scale, 0.13, 0, "Bulma__RescueCapsule")
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Bulma__CapsuleContrail", hand, deployPos, 0.95 * scale, CORE, CYAN, 0.28, nil)
		end)

		-- Act 2 (0.35s): Capsule POOF + Bulma__DeploymentGrid + Bulma__RescuePulse + Bulma__SignalBeacons!
		AAA.AtCastTime(ctx, scope, 0.35, function()
			AAA.SpawnSmokeSandwich(scope, ctx.VFXFolder, deployPos + Vector3.new(0, 0.8 * scale, 0), 4.6 * scale, 10, PUFF, 0.65)
			AAA.SpawnFloorSigilMesh(scope, ctx.VFXFolder, "Bulma__DeploymentGrid", deployFloor, 7.4 * scale, CORE, CYAN, 0.90, 0.90)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, deployFloor, 2.0 * scale, 12.5 * scale, CYAN, Color3.fromRGB(16, 48, 68), 0.45, "Bulma__RescuePulse")
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Bulma__SignalBeacons", deployPos + Vector3.new(0, 1.0 * scale, 0), 2.8 * scale, 6.4 * scale, MINT, CYAN, 0.55, nil)
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, deployPos + Vector3.new(0, 1.4 * scale, 0), MINT, 3.8, 0.25)
		end)

		-- Act 3 (0.85s): Bulma__ShieldRibs Protective Energy Dome + Bulma__RescuePulse + Bulma__SignalBeacons!
		AAA.AtCastTime(ctx, scope, 0.85, function()
			AAA.SpawnBarrierDomeMesh(scope, ctx.VFXFolder, "Bulma__ShieldRibs", deployFloor, 2.4 * scale, 9.8 * scale, CYAN, MINT, 0.64, 1.6)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, deployFloor, 2.5 * scale, 14.5 * scale, MINT, Color3.fromRGB(14, 52, 46), 0.48, "Bulma__RescuePulse")
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Bulma__SignalBeacons", deployPos + Vector3.new(0, 2.0 * scale, 0), 3.6 * scale, 9.2 * scale, CORE, MINT, 0.54, nil)
			AAA.EmitInkedBurst(scope, ctx.VFXFolder, deployPos + Vector3.new(0, 2.2 * scale, 0), "Star_10", CORE, MINT, CYAN, 14, 1.8 * scale, 16, 0.55, 1.0)
			AAA.EmitInkedBurst(scope, ctx.VFXFolder, deployPos + Vector3.new(0, 1.4 * scale, 0), "Circle_19", CORE, CYAN, MINT, 18, 1.0 * scale, 14, 0.58, 1.0)
		end)
	end,
}
