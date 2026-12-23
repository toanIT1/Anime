--!strict
-- Gojo — Hollow Purple (3.40s, HitTimings: {0.90, 1.70, 2.55}, Range: 28, Line)
-- v3 AAA Overhaul: Proven R15 levitating cross-leg + cruciform Blue/Red + finger-flick choreography,
-- AnimeMagicCircle infinity seal, hollow AAA_MachRing orbital gyros, spinning 3D AAA_HelixVortex Hollow Purple!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 3.40
local BLUE = Color3.fromRGB(36, 148, 255)
local RED = Color3.fromRGB(255, 44, 82)
local PURPLE = Color3.fromRGB(172, 66, 255)
local CORE = Color3.fromRGB(255, 248, 255)
local VOID = Color3.fromRGB(12, 4, 22)

-- Verified R15 axis law: -X = lean forward, +X = arch back; Neck +X = look up; Elbows +X; Knees -X!
local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Peel upward off one heel
	{
		Time = 0.24, HoverY = 0.369, LungeZ = -0.025,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.037, 0, 0),
			Root = Vector3.new(4, -12, -6),
			Waist = Vector3.new(-2, -6, 8),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(59.785, 18.104, -22.756),
			LeftKnee = Vector3.new(-97.704, 0, 0),
			LeftAnkle = Vector3.new(48.515, -16.505, 4.685),
			RightHip = Vector3.new(14.762, -1.465, 12.069),
			RightKnee = Vector3.new(-47.845, 0, 0),
			RightAnkle = Vector3.new(29.884, 6.362, -4.192),
			LeftShoulder = Vector3.new(-63.888, 17.276, -42.037),
			LeftElbow = Vector3.new(124.098, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-31.932, 45.922, 61.347),
			RightElbow = Vector3.new(94.702, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Carve Blue upward with the left palm
	{
		Time = 0.51, HoverY = 1.832, LungeZ = -0.123, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.037, 0, 0),
			Root = Vector3.new(2, -10, -8),
			Waist = Vector3.new(-2, -10, 8),
			Neck = Vector3.new(-4, 12, -3),
			LeftHip = Vector3.new(78.441, 33.613, -19.269),
			LeftKnee = Vector3.new(-107.227, 0, 0),
			LeftAnkle = Vector3.new(41.766, -18.733, -17.147),
			RightHip = Vector3.new(40.204, -5.11, 4.411),
			RightKnee = Vector3.new(-101.314, 0, 0),
			RightAnkle = Vector3.new(71.135, 8.348, 4.927),
			LeftShoulder = Vector3.new(79.634, 10.405, -106.114),
			LeftElbow = Vector3.new(38.831, 0, 0),
			LeftWrist = Vector3.new(-18, 0, 0),
			RightShoulder = Vector3.new(3.349, 46.093, 16.229),
			RightElbow = Vector3.new(99.372, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Open the right hand to raise Red
	{
		Time = 0.9, HoverY = 2.189, LungeZ = -0.135,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.074, 0, 0),
			Root = Vector3.new(5, 8, -6),
			Waist = Vector3.new(6, -9, 4),
			Neck = Vector3.new(1, 0, -4),
			LeftHip = Vector3.new(73.903, 29.018, -1.797),
			LeftKnee = Vector3.new(-104.254, 0, 0),
			LeftAnkle = Vector3.new(35.294, -11.337, -19.367),
			RightHip = Vector3.new(32.07, -21.262, 13.383),
			RightKnee = Vector3.new(-96.44, 0, 0),
			RightAnkle = Vector3.new(75.194, 16.086, 2.968),
			LeftShoulder = Vector3.new(56.628, 22.493, -72.2),
			LeftElbow = Vector3.new(59.377, 0, 0),
			LeftWrist = Vector3.new(-15, 0, 0),
			RightShoulder = Vector3.new(65.343, 6.771, 82.264),
			RightElbow = Vector3.new(35.221, 0, 0),
			RightWrist = Vector3.new(-21, 0, 0),
		}),
	},
	-- Orbit both palms into the centerline
	{
		Time = 1.35, HoverY = 2.238, LungeZ = -0.098, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.025, 0, 0),
			Root = Vector3.new(3, 5, -3),
			Waist = Vector3.new(1, -3, 0),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(78.073, 27.349, -6.153),
			LeftKnee = Vector3.new(-106.542, 0, 0),
			LeftAnkle = Vector3.new(36.702, -12.644, -19.762),
			RightHip = Vector3.new(33.182, -20.197, 8.976),
			RightKnee = Vector3.new(-95.32, 0, 0),
			RightAnkle = Vector3.new(73.221, 14.818, 3.441),
			LeftShoulder = Vector3.new(34.5, -38.133, -75.564),
			LeftElbow = Vector3.new(84.566, 0, 0),
			LeftWrist = Vector3.new(-8, 0, 0),
			RightShoulder = Vector3.new(28.845, 39.927, 84.412),
			RightElbow = Vector3.new(88.026, 0, 0),
			RightWrist = Vector3.new(-5, 0, 0),
		}),
	},
	-- Compress Purple at eye level
	{
		Time = 1.7, HoverY = 2.336, LungeZ = 0.012, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(2, 0, -3),
			Waist = Vector3.new(-4, 0, 2),
			Neck = Vector3.new(-8, 0, 0),
			LeftHip = Vector3.new(79.877, 28.022, -11.163),
			LeftKnee = Vector3.new(-107.742, 0, 0),
			LeftAnkle = Vector3.new(38.545, -14.704, -19.38),
			RightHip = Vector3.new(35.449, -16.061, 6.217),
			RightKnee = Vector3.new(-96.325, 0, 0),
			RightAnkle = Vector3.new(71.918, 12.684, 4.087),
			LeftShoulder = Vector3.new(106.438, -63.283, 16.969),
			LeftElbow = Vector3.new(50.363, 0, 0),
			LeftWrist = Vector3.new(14, 0, 0),
			RightShoulder = Vector3.new(122.255, 67.028, -25.451),
			RightElbow = Vector3.new(41.196, 0, 0),
			RightWrist = Vector3.new(-14, 0, 0),
		}),
	},
	-- Let the left arm drop before the flick
	{
		Time = 2.05, HoverY = 2.25, LungeZ = -0.061,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.049, 0, 0),
			Root = Vector3.new(3, -14, -7),
			Waist = Vector3.new(-4, -13, 7),
			Neck = Vector3.new(3, 25, -6),
			LeftHip = Vector3.new(78.569, 33.272, -23.648),
			LeftKnee = Vector3.new(-108.487, 0, 0),
			LeftAnkle = Vector3.new(43.328, -20.399, -16.656),
			RightHip = Vector3.new(40.149, -2.692, 1.335),
			RightKnee = Vector3.new(-101.412, 0, 0),
			RightAnkle = Vector3.new(69.733, 6.578, 5.039),
			LeftShoulder = Vector3.new(-66.108, 26.794, -5.229),
			LeftElbow = Vector3.new(123.133, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(102.87, 6.818, -35.088),
			RightElbow = Vector3.new(17.488, 0, 0),
			RightWrist = Vector3.new(-22, 0, 0),
		}),
	},
	-- Cock the wrist past the cheek
	{
		Time = 2.43, HoverY = 2.25, LungeZ = -0.221,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.086, 0, 0),
			Root = Vector3.new(2, -14, -7),
			Waist = Vector3.new(-4, -12, 6),
			Neck = Vector3.new(3, 26, -6),
			LeftHip = Vector3.new(79.715, 33.048, -23.876),
			LeftKnee = Vector3.new(-108.65, 0, 0),
			LeftAnkle = Vector3.new(43.423, -20.401, -16.676),
			RightHip = Vector3.new(41.091, -2.761, 1.073),
			RightKnee = Vector3.new(-101.273, 0, 0),
			RightAnkle = Vector3.new(69.601, 6.578, 5.04),
			LeftShoulder = Vector3.new(-72.166, 21.382, -3.647),
			LeftElbow = Vector3.new(117.328, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(88.567, 17.015, -31.62),
			RightElbow = Vector3.new(79.265, 0, 0),
			RightWrist = Vector3.new(28, 0, 0),
		}),
	},
	-- Flick through the projectile
	{
		Time = 2.55, HoverY = 2.189, LungeZ = 0.184, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.025, 0, 0),
			Root = Vector3.new(-5, 11, -3),
			Waist = Vector3.new(-7, 12, -3),
			Neck = Vector3.new(7, -21, 2),
			LeftHip = Vector3.new(84.185, 27.639, -0.125),
			LeftKnee = Vector3.new(-104.375, 0, 0),
			LeftAnkle = Vector3.new(34.715, -10.113, -19.67),
			RightHip = Vector3.new(40.832, -23.927, 13.457),
			RightKnee = Vector3.new(-95.155, 0, 0),
			RightAnkle = Vector3.new(75.249, 17.365, 2.558),
			LeftShoulder = Vector3.new(-15.794, -14.469, -41.994),
			LeftElbow = Vector3.new(93.889, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(90.226, 16, 2.599),
			RightElbow = Vector3.new(63.63, 0, 0),
			RightWrist = Vector3.new(-29, 0, 0),
		}),
	},
	-- Follow the projectile as the hand unfolds
	{
		Time = 2.77, HoverY = 1.857, LungeZ = 0.184, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.025, 0, 0),
			Root = Vector3.new(-4, 7, -2),
			Waist = Vector3.new(-1, 7, -4),
			Neck = Vector3.new(7, -12, 3),
			LeftHip = Vector3.new(73.396, 7.163, -7.809),
			LeftKnee = Vector3.new(-97.8, 0, 0),
			LeftAnkle = Vector3.new(40.572, -8.461, 2.023),
			RightHip = Vector3.new(13.873, -22.234, 11.398),
			RightKnee = Vector3.new(-37.337, 0, 0),
			RightAnkle = Vector3.new(30.503, 14.886, -5.432),
			LeftShoulder = Vector3.new(-38.144, -23.193, -61.349),
			LeftElbow = Vector3.new(104.494, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(74.662, 16.179, -3.731),
			RightElbow = Vector3.new(70.576, 0, 0),
			RightWrist = Vector3.new(-12, 0, 0),
		}),
	},
	-- Land on the lead foot, let the rear knee settle
	{
		Time = 3.12, HoverY = -0.258, LungeZ = 0.037,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.061, 0, 0),
			Root = Vector3.new(-3, 3, 4),
			Waist = Vector3.new(-1, -3, -3),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(46.792, 6.727, -12.608),
			LeftKnee = Vector3.new(-60.33, 0, 0),
			LeftAnkle = Vector3.new(17.725, -5.713, 0.773),
			RightHip = Vector3.new(22.249, -17.007, 12.026),
			RightKnee = Vector3.new(-51.082, 0, 0),
			RightAnkle = Vector3.new(32.256, 5.802, -9.533),
			LeftShoulder = Vector3.new(-44.192, -11.378, -57.735),
			LeftElbow = Vector3.new(104.826, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(11.066, 3.621, 11.026),
			RightElbow = Vector3.new(109.187, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.012, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0.03, 0.067, 0.085, 0.075, 0.039, 0.012, 0,
}

return {
	UnitId = "Gojo",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local rightXZ = Vector3.new(-dirXZ.Z, 0, dirXZ.X)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local blueFallback = origin - rightXZ * (2.1 * scale) + Vector3.yAxis * (2.2 * scale)
		local redFallback = origin + rightXZ * (2.1 * scale) + Vector3.yAxis * (2.2 * scale)
		local mergeFallback = origin + dirXZ * (2.2 * scale) + Vector3.yAxis * (2.0 * scale)
		local separation = dirXZ * (0.22 * scale)
		local function bluePoint(): Vector3
			return AAA.GetRigPoint(ctx, "LeftHand", blueFallback) + separation
		end
		local function redPoint(): Vector3
			return AAA.GetRigPoint(ctx, "RightHand", redFallback) + separation
		end
		local function mergePoint(): Vector3
			return AAA.GetRigPoint(ctx, "Hands", mergeFallback) + separation
		end
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end

		-- Act 1 (0.00 -> 0.90): Gojo__InfinitySeal floor mandala + Gojo__LapseBlue on LeftHand!
		AAA.SpawnFloorSigilMesh(scope, ctx.VFXFolder, "Gojo__InfinitySeal", casterFloor, 6.4 * scale, CORE, BLUE, 2.50, 0.85)
		AAA.AtCastTime(ctx, scope, 0.44, function()
			local blue = bluePoint()
			AAA.SpawnOrbitalCharge(scope, ctx.VFXFolder, blue, blue, 0.47 * scale, 0.82 * scale, CORE, BLUE, 1.24, bluePoint, "Gojo__LapseBlue")
		end)

		-- Act 2 (0.90 -> 1.70): Gojo__ReversalRed on RightHand colliding with Lapse Blue!
		AAA.AtCastTime(ctx, scope, 0.90, function()
			local red = redPoint()
			AAA.SpawnOrbitalCharge(scope, ctx.VFXFolder, red, red, 0.45 * scale, 0.88 * scale, CORE, RED, 0.77, redPoint, "Gojo__ReversalRed")
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, Vector3.new(target.X, floorY, target.Z), 11.5 * scale, 2.0 * scale, BLUE, VOID, 0.39)
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, red, RED, 2.4 * scale, 0.19)
		end)

		-- Act 3 (1.70s): Gojo__PurpleSingularity fusion + Gojo__SpaceFracture!
		AAA.AtCastTime(ctx, scope, 1.70, function()
			local merge = mergePoint()
			AAA.EmitChromaticRing(scope, ctx.VFXFolder, merge, 8.2 * scale, 0.37)
			AAA.SpawnOrbitalCharge(scope, ctx.VFXFolder, merge, merge, 0.68 * scale, 1.35 * scale, PURPLE, VOID, 0.83, redPoint, "Gojo__PurpleSingularity")
			AAA.SpawnLightningMesh(scope, ctx.VFXFolder, "Gojo__SpaceFracture", CFrame.new(merge) * CFrame.Angles(0.35, flatYaw, 0.25), 1.8 * scale, 5.4 * scale, CORE, PURPLE, 0.42)
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, merge, CORE, 2.9 * scale, 0.19)
		end)

		-- Act 4 (2.55s): HOLLOW PURPLE — Gojo__PurpleSingularity + Gojo__PurpleWake + Gojo__SpaceFracture!
		AAA.AtCastTime(ctx, scope, 2.55, function()
			local start = redPoint()
			local endPos = AAA.GetLineEnd(ctx, Vector3.new(origin.X, start.Y, origin.Z), dirXZ)
			local targetFloor = Vector3.new(target.X, floorY, target.Z)
			AAA.PlayImpactFrame(ctx, "ComplementaryFlip", nil, start)
			AAA.SpawnOrbitalCharge(scope, ctx.VFXFolder, start, endPos, 1.32 * scale, 2.15 * scale, CORE, PURPLE, 0.34, nil, "Gojo__PurpleSingularity")
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Gojo__PurpleWake", start, endPos, 2.8 * scale, PURPLE, VOID, 0.44, nil)
			AAA.SpawnHelicalTrail(scope, ctx.VFXFolder, CFrame.lookAt(start, endPos), (endPos - start).Magnitude, 1.2 * scale, 2.0 * scale, 1.35, PURPLE, VOID, 0.29, 0.32 * scale)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.7 * scale, 13.5 * scale, PURPLE, VOID, 0.43)
			scope.Delay(0.15, function()
				AAA.SpawnLightningMesh(scope, ctx.VFXFolder, "Gojo__SpaceFracture", CFrame.new(target + Vector3.yAxis * (1.8 * scale)) * CFrame.Angles(0.24, flatYaw, -0.30), 3.4 * scale, 12.0 * scale, CORE, PURPLE, 0.46)
				AAA.SpawnCraterSlabs(scope, ctx.VFXFolder, targetFloor, 8.8 * scale, 8, Color3.fromRGB(36, 24, 52), PURPLE, 0.95)
				AAA.SpawnCutLines(scope, ctx.VFXFolder, target + Vector3.yAxis * scale, 8, 16 * scale, PURPLE, VOID, 0.32)
			end)
			AAA.PlayCameraJuice(ctx, 3, start, PURPLE)
		end)
	end,
}
