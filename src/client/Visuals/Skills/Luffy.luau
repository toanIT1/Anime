--!strict
-- Luffy — Haki Gatling (1.90s, HitTimings: {0.45, 0.65, 0.85, 1.05, 1.45}, Range: 13, Cone)
-- v3 AAA Overhaul: Gear Second deep crouch steam burst -> rapid alternating Gatling punch flurry with
-- Armament Haki 3D AAA_TitanFist strikes -> Colossal Gear 3 Elephant Gun AAA_TitanFist + Sculpted Crater!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 1.90
local HAKI_BLACK = Color3.fromRGB(24, 10, 16)
local HAKI_RED = Color3.fromRGB(240, 38, 56)
local GOLD = Color3.fromRGB(255, 196, 56)
local STEAM = Color3.fromRGB(255, 224, 230)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Drop under the shoulders into Gear Second
	{
		Time = 0.16, HoverY = -0.566, LungeZ = -0.148,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.025, 0, 0),
			Root = Vector3.new(-20, -8, -4),
			Waist = Vector3.new(-10, -9, 5),
			Neck = Vector3.new(19, 15, -2),
			LeftHip = Vector3.new(77.507, 1.662, -28.901),
			LeftKnee = Vector3.new(-76.622, 0, 0),
			LeftAnkle = Vector3.new(17.251, -5.791, 14.703),
			RightHip = Vector3.new(59.467, 7.755, 21.232),
			RightKnee = Vector3.new(-83.312, 0, 0),
			RightAnkle = Vector3.new(42.903, 5.729, -20.123),
			LeftShoulder = Vector3.new(-0.054, 21.911, -37.255),
			LeftElbow = Vector3.new(104.847, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(32.142, 38.826, 10.929),
			RightElbow = Vector3.new(49.381, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Load the right fist behind the hip
	{
		Time = 0.31, HoverY = -0.48, LungeZ = -0.197,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.123, 0, 0),
			Root = Vector3.new(-9, -20, -7),
			Waist = Vector3.new(-8, -17, 8),
			Neck = Vector3.new(12, 31, -3),
			LeftHip = Vector3.new(56.969, 13.764, -37.679),
			LeftKnee = Vector3.new(-62.821, 0, 0),
			LeftAnkle = Vector3.new(13.332, -5.754, 18.465),
			RightHip = Vector3.new(53.239, 16.207, 10.688),
			RightKnee = Vector3.new(-80.868, 0, 0),
			RightAnkle = Vector3.new(36.522, 5.788, -15.186),
			LeftShoulder = Vector3.new(42.657, 35.374, -38.087),
			LeftElbow = Vector3.new(152.507, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-11.255, 27.705, 48.087),
			RightElbow = Vector3.new(101.816, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Gatling: right straight
	{
		Time = 0.45, HoverY = -0.357, LungeZ = 0.418, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.172, 0, 0),
			Root = Vector3.new(-10, 19, 6),
			Waist = Vector3.new(-9, 21, -7),
			Neck = Vector3.new(14, -34, 1),
			LeftHip = Vector3.new(60.881, -2.682, 1.762),
			LeftKnee = Vector3.new(-65.884, 0, 0),
			LeftAnkle = Vector3.new(14.222, -5.665, -1.686),
			RightHip = Vector3.new(-18.74, -42.128, 5.819),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(40.047, 5.601, -26.157),
			LeftShoulder = Vector3.new(27.57, -48.786, -26.184),
			LeftElbow = Vector3.new(88.137, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(78.952, 4.5, 35.96),
			RightElbow = Vector3.new(72.075, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Elastic retraction loads the opposite shoulder
	{
		Time = 0.55, HoverY = -0.381, LungeZ = 0.369, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.098, 0, 0),
			Root = Vector3.new(-8, 1, 0),
			Waist = Vector3.new(-9, 0, 0),
			Neck = Vector3.new(12, 0, 1),
			LeftHip = Vector3.new(58.628, 9.424, -12.682),
			LeftKnee = Vector3.new(-68.562, 0, 0),
			LeftAnkle = Vector3.new(18.924, -5.718, 1.043),
			RightHip = Vector3.new(-2.799, -21.857, 18.185),
			RightKnee = Vector3.new(-30.107, 0, 0),
			RightAnkle = Vector3.new(43.236, 5.699, -21.871),
			LeftShoulder = Vector3.new(-1.778, -5.159, -37.801),
			LeftElbow = Vector3.new(122.435, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(40.029, 7.603, 9.963),
			RightElbow = Vector3.new(101.805, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Gatling: left rising straight
	{
		Time = 0.65, HoverY = -0.332, LungeZ = 0.529, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.098, 0, 0),
			Root = Vector3.new(-10, -18, -6),
			Waist = Vector3.new(-7, -21, 7),
			Neck = Vector3.new(13, 35, -1),
			LeftHip = Vector3.new(47.141, 23.14, -29.184),
			LeftKnee = Vector3.new(-60.52, 0, 0),
			LeftAnkle = Vector3.new(25.353, -5.801, 12.561),
			RightHip = Vector3.new(46.98, 7.877, 7.107),
			RightKnee = Vector3.new(-69.379, 0, 0),
			RightAnkle = Vector3.new(32.279, 5.794, -7.623),
			LeftShoulder = Vector3.new(79.272, -4.978, -37.748),
			LeftElbow = Vector3.new(83.389, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(18.321, 49.009, 28.347),
			RightElbow = Vector3.new(77.247, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Gatling: right body shot
	{
		Time = 0.85, HoverY = -0.48, LungeZ = 0.59, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.16, 0, 0),
			Root = Vector3.new(-14, 17, 8),
			Waist = Vector3.new(-12, 23, -9),
			Neck = Vector3.new(19, -34, 1),
			LeftHip = Vector3.new(73.593, -3.468, -0.038),
			LeftKnee = Vector3.new(-77.972, 0, 0),
			LeftAnkle = Vector3.new(17.649, -5.685, -0.701),
			RightHip = Vector3.new(39.539, -24.283, 30.84),
			RightKnee = Vector3.new(-67.708, 0, 0),
			RightAnkle = Vector3.new(42.684, 5.716, -20.899),
			LeftShoulder = Vector3.new(43.458, -44.882, -21.789),
			LeftElbow = Vector3.new(83.392, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(74.028, 3.594, 31.162),
			RightElbow = Vector3.new(70.741, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Gatling: snap the left palm across
	{
		Time = 1.05, HoverY = -0.307, LungeZ = 0.676, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.123, 0, 0),
			Root = Vector3.new(-8, -20, -7),
			Waist = Vector3.new(-8, -22, 7),
			Neck = Vector3.new(14, 36, -2),
			LeftHip = Vector3.new(43.427, 26.138, -28.929),
			LeftKnee = Vector3.new(-55.155, 0, 0),
			LeftAnkle = Vector3.new(21.622, -5.8, 12.958),
			RightHip = Vector3.new(47.266, 9.559, 5.307),
			RightKnee = Vector3.new(-68.173, 0, 0),
			RightAnkle = Vector3.new(28.667, 5.783, -6.014),
			LeftShoulder = Vector3.new(73.64, -1.683, -29.416),
			LeftElbow = Vector3.new(75.332, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(14.476, 39.748, 42.963),
			RightElbow = Vector3.new(96.52, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Swing the right fist high and far back for the finisher
	{
		Time = 1.26, HoverY = -0.369, LungeZ = 0.467,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.123, 0, 0),
			Root = Vector3.new(-8, -25, -8),
			Waist = Vector3.new(-6, -24, 9),
			Neck = Vector3.new(10, 39, -2),
			LeftHip = Vector3.new(52.402, 26.082, -35.369),
			LeftKnee = Vector3.new(-59.82, 0, 0),
			LeftAnkle = Vector3.new(17.839, -5.802, 12.307),
			RightHip = Vector3.new(50.726, 14.426, 2.17),
			RightKnee = Vector3.new(-74.506, 0, 0),
			RightAnkle = Vector3.new(31.672, 5.79, -6.99),
			LeftShoulder = Vector3.new(43.736, 36.717, -40.165),
			LeftElbow = Vector3.new(143.906, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-23.637, 4.22, 120.842),
			RightElbow = Vector3.new(107.124, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Elephant Gun whips through the long axis
	{
		Time = 1.45, HoverY = -0.381, LungeZ = 1.119, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.221, 0, 0),
			Root = Vector3.new(-18, 23, 9),
			Waist = Vector3.new(-14, 23, -10),
			Neck = Vector3.new(22, -39, 1),
			LeftHip = Vector3.new(70.27, -4.009, 6.86),
			LeftKnee = Vector3.new(-64.507, 0, 0),
			LeftAnkle = Vector3.new(10.471, -5.646, -2.53),
			RightHip = Vector3.new(-2.949, -46.206, 12.419),
			RightKnee = Vector3.new(-17.524, 0, 0),
			RightAnkle = Vector3.new(34.022, 5.567, -27.374),
			LeftShoulder = Vector3.new(37.697, -43.387, -25.364),
			LeftElbow = Vector3.new(83.18, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(102.541, 20.195, 39.112),
			RightElbow = Vector3.new(50.271, 0, 0),
			RightWrist = Vector3.new(-12, 0, 0),
		}),
	},
	-- Let the arm recoil as the rear foot gathers
	{
		Time = 1.63, HoverY = -0.332, LungeZ = 0.787, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.123, 0, 0),
			Root = Vector3.new(-10, 15, 4),
			Waist = Vector3.new(-6, 8, -6),
			Neck = Vector3.new(12, -23, 0),
			LeftHip = Vector3.new(58.697, -0.762, -2.33),
			LeftKnee = Vector3.new(-62.202, 0, 0),
			LeftAnkle = Vector3.new(13.229, -5.713, 0.739),
			RightHip = Vector3.new(28.53, -25.862, 25.691),
			RightKnee = Vector3.new(-54.521, 0, 0),
			RightAnkle = Vector3.new(37.924, 5.763, -17.691),
			LeftShoulder = Vector3.new(25.547, -20.711, -3.679),
			LeftElbow = Vector3.new(92.089, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(28.638, -27.242, 26.912),
			RightElbow = Vector3.new(133.718, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.038, 0.148, 0.106, 0.006, 0, 0, 0, 0, 0, 0.01, 0.101, 0.182, 0.082, 0, 0,
	0, 0.057, 0.112, 0.055, 0.008, 0.037, 0.05, 0.048, 0.033, 0.005, 0.007, 0.038, 0.056, 0.058, 0.043, 0.011,
	0, 0, 0, 0, 0, 0, 0, 0.023, 0.098, 0.181, 0.217, 0.121, 0.019, 0.041, 0.031, 0.01,
	0, 0, 0, 0.023, 0.064, 0.089, 0.082, 0.043, 0.013, 0,
}

return {
	UnitId = "Luffy",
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

		-- Act 1 (0.00s): Luffy__GearSecondPressure + Gear Second Crimson Steam + Haki Aura!
		AAA.SpawnWaveArcMesh(scope, ctx.VFXFolder, "Luffy__GearSecondPressure", CFrame.new(casterFloor + Vector3.new(0, 1.2 * scale, 0)) * CFrame.Angles(0, flatYaw, 0), 2.2 * scale, 7.6 * scale, 2.2 * scale, STEAM, HAKI_RED, 0.45)
		AAA.SpawnSmokeSandwich(scope, ctx.VFXFolder, casterFloor + Vector3.new(0, 0.9, 0), 2.8 * scale, 5, STEAM, 0.55)
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 3.0 * scale, 6.2 * scale, HAKI_RED, HAKI_BLACK, 1.30)

		-- Act 2 (0.45..1.05): 4 Rapid Luffy__GatlingFist + Luffy__ArmamentWake + Luffy__KnuckleImpact!
		local offsets = {
			rightXZ * (1.8 * scale) + Vector3.new(0, 0.8 * scale, 0),
			rightXZ * (-1.8 * scale) + Vector3.new(0, 1.4 * scale, 0),
			rightXZ * (2.2 * scale) + Vector3.new(0, -0.4 * scale, 0),
			rightXZ * (-2.2 * scale) + Vector3.new(0, 0.6 * scale, 0),
		}
		for idx, hitT in ipairs({ 0.45, 0.65, 0.85, 1.05 }) do
			local limb: AAA.Emitter = if idx % 2 == 1 then "RightHand" else "LeftHand"
			AAA.PlayRigTrail(ctx, scope, limb, hitT - 0.10, 0.16, 0.32, GOLD, HAKI_RED)
			AAA.AtCastTime(ctx, scope, hitT - 0.035, function()
				local sPos = AAA.GetRigPoint(ctx, limb, origin + offsets[idx] + dirXZ * (1.2 * scale))
				local ePos = target + offsets[idx] * 0.45
				AAA.SpawnTitanFist(scope, ctx.VFXFolder, sPos, ePos, HAKI_BLACK, HAKI_RED, 0.48 * scale, 0.095, Enum.Material.SmoothPlastic, "Luffy__GatlingFist")
				AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Luffy__ArmamentWake", sPos, ePos, 1.15 * scale, HAKI_RED, HAKI_BLACK, 0.22, nil)
			end)
			AAA.AtCastTime(ctx, scope, hitT, function()
				AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target + offsets[idx] * 0.4, 4.6 * scale, GOLD, HAKI_RED, 0.26, "Luffy__KnuckleImpact")
				AAA.EmitInkedBurst(scope, ctx.VFXFolder, target, "Impact_14", GOLD, HAKI_RED, HAKI_BLACK, 4, 4.4 * scale, 16, 0.24, 0.90)
			end)
		end

		-- Act 3 (1.36 -> 1.45): GIANT GEAR 3 Luffy__ElephantGun + Luffy__HakiCrater + Luffy__KnuckleImpact!
		AAA.PlayRigTrail(ctx, scope, "RightHand", 1.29, 0.28, 0.58, GOLD, HAKI_RED)
		AAA.AtCastTime(ctx, scope, 1.36, function()
			local hand = AAA.GetRigPoint(ctx, "RightHand", origin + dirXZ * (1.5 * scale))
			AAA.SpawnTitanFist(scope, ctx.VFXFolder, hand, target + Vector3.new(0, 0.6 * scale, 0), HAKI_BLACK, HAKI_RED, 1.18 * scale, 0.12, Enum.Material.SmoothPlastic, "Luffy__ElephantGun")
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Luffy__ArmamentWake", hand, target + Vector3.new(0, 0.6 * scale, 0), 2.4 * scale, GOLD, HAKI_RED, 0.30, nil)
			AAA.SpawnWaveArcMesh(scope, ctx.VFXFolder, "Luffy__GearSecondPressure", CFrame.new(hand) * CFrame.Angles(0, flatYaw, 0), 2.4 * scale, 8.6 * scale, 3.8 * scale, STEAM, HAKI_RED, 0.36)
		end)
		AAA.AtCastTime(ctx, scope, 1.45, function()
			AAA.PlayImpactFrame(ctx, "SolarBlackSmash", function()
				AAA.SpawnCraterSlabs(scope, ctx.VFXFolder, targetFloor, 9.8 * scale, 10, Color3.fromRGB(58, 52, 48), HAKI_RED, 0.85, "Luffy__HakiCrater")
			end, target)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 9.5 * scale, GOLD, HAKI_RED, 0.44, "Luffy__KnuckleImpact")
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.5 * scale, 15.0 * scale, HAKI_RED, HAKI_BLACK, 0.48)
			AAA.SpawnFlipbookAt(scope, ctx.VFXFolder, target + Vector3.new(0, 1.2 * scale, 0), "FB_Lightning_2", ColorSequence.new(HAKI_RED, HAKI_BLACK), 11.5 * scale, 0.48, nil, 0.92)
			AAA.PlayCameraJuice(ctx, 3, target, HAKI_RED)
		end)
	end,
}
