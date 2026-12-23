--!strict
-- Saitama — Serious Punch (3.60s, HitTimings: {2.30, 2.85}, Range: 7, Cone)
-- v3 AAA Overhaul: Deadpan step -> DEEP PLANTED BOXER WINDUP COIL (2.15s pure tension!) ->
-- Explosive piston-straight Serious Punch lunge + 3D AAA_TitanFist + Hollow AAA_MachRing Sky-Splitting Shock Cone!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 3.60
local WHITE = Color3.fromRGB(255, 252, 240)
local GOLD = Color3.fromRGB(255, 212, 72)
local CRIMSON = Color3.fromRGB(235, 52, 48)
local DUST = Color3.fromRGB(218, 212, 204)
local INK = Color3.fromRGB(16, 12, 14)

-- Verified R15 axis law: -X = lean forward, -Y = coil right shoulder back, +Y = snap right fist forward!
local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Minimal head turn, hands still loose
	{
		Time = 0.34, HoverY = -0.037, LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.037, 0, 0),
			Root = Vector3.new(1, -7, -1),
			Waist = Vector3.new(2, -10, 3),
			Neck = Vector3.new(-1, 15, -2),
			LeftHip = Vector3.new(15.524, 22.706, -6.999),
			LeftKnee = Vector3.new(-16.527, 0, 0),
			LeftAnkle = Vector3.new(1.02, -5.726, 1.487),
			RightHip = Vector3.new(5.961, -9.278, 4.709),
			RightKnee = Vector3.new(-22.587, 0, 0),
			RightAnkle = Vector3.new(16.149, 5.741, -2.464),
			LeftShoulder = Vector3.new(-74.755, -16.839, -44.999),
			LeftElbow = Vector3.new(86.851, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-52.472, 35.105, 68.195),
			RightElbow = Vector3.new(79.895, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Step forward while the right shoulder stays back
	{
		Time = 0.93, HoverY = -0.184, LungeZ = 0.148,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.037, 0, 0),
			Root = Vector3.new(-3, -12, 2),
			Waist = Vector3.new(-5, -20, -4),
			Neck = Vector3.new(3, 27, 0),
			LeftHip = Vector3.new(45.638, 18.864, -22.462),
			LeftKnee = Vector3.new(-42.99, 0, 0),
			LeftAnkle = Vector3.new(4.399, -5.737, 2.194),
			RightHip = Vector3.new(-3.969, -6.508, 11.587),
			RightKnee = Vector3.new(-18.095, 0, 0),
			RightAnkle = Vector3.new(26.425, 5.789, -14.972),
			LeftShoulder = Vector3.new(-55.744, 25.144, 17.134),
			LeftElbow = Vector3.new(136.386, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-24.398, 17.057, 55.109),
			RightElbow = Vector3.new(105.318, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Raise the lead guard and lower the rear hip
	{
		Time = 1.57, HoverY = -0.32, LungeZ = 0.061,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.049, 0, 0),
			Root = Vector3.new(-8, -18, -3),
			Waist = Vector3.new(-5, -26, 7),
			Neck = Vector3.new(9, 37, -4),
			LeftHip = Vector3.new(58.781, 19.646, -29.95),
			LeftKnee = Vector3.new(-54.407, 0, 0),
			LeftAnkle = Vector3.new(7.227, -5.777, 5.38),
			RightHip = Vector3.new(22.649, 4.711, 12.358),
			RightKnee = Vector3.new(-56.705, 0, 0),
			RightAnkle = Vector3.new(42.595, 5.801, -12.708),
			LeftShoulder = Vector3.new(91.047, 46.949, -99.178),
			LeftElbow = Vector3.new(147.067, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-11.044, 33.003, 48.499),
			RightElbow = Vector3.new(101.324, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Hold the coil before the sudden release
	{
		Time = 2.1, HoverY = -0.393, LungeZ = -0.061,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.172, 0, 0),
			Root = Vector3.new(-8, -24, -7),
			Waist = Vector3.new(-4, -29, 9),
			Neck = Vector3.new(10, 43, -4),
			LeftHip = Vector3.new(60.226, 21.782, -36.466),
			LeftKnee = Vector3.new(-52.925, 0, 0),
			LeftAnkle = Vector3.new(3.193, -5.802, 9.741),
			RightHip = Vector3.new(35.098, 12.422, 6.67),
			RightKnee = Vector3.new(-73.657, 0, 0),
			RightAnkle = Vector3.new(46.267, 5.796, -8.052),
			LeftShoulder = Vector3.new(90.069, 42.421, -98.401),
			LeftElbow = Vector3.new(156.139, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-3.703, 37.647, 52.078),
			RightElbow = Vector3.new(102.703, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Front heel catches the falling mass
	{
		Time = 2.23, HoverY = -0.381, LungeZ = 0.184, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.049, 0, 0),
			Root = Vector3.new(-15, -3, 0),
			Waist = Vector3.new(-10, -18, 4),
			Neck = Vector3.new(17, 19, -1),
			LeftHip = Vector3.new(70.781, 11.751, -15.768),
			LeftKnee = Vector3.new(-45.586, 0, 0),
			LeftAnkle = Vector3.new(-8.355, -5.674, -1.274),
			RightHip = Vector3.new(18.025, -13.06, 20.437),
			RightKnee = Vector3.new(-46.071, 0, 0),
			RightAnkle = Vector3.new(44.862, 5.722, -20.58),
			LeftShoulder = Vector3.new(46.691, 12.573, -32.329),
			LeftElbow = Vector3.new(143.321, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(9.986, 24.951, 30.995),
			RightElbow = Vector3.new(121.752, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Serious Punch: one straight line from heel to fist
	{
		Time = 2.3, HoverY = -0.406, LungeZ = 0.885, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.258, 0, 0),
			Root = Vector3.new(-18, 23, 9),
			Waist = Vector3.new(-13, 28, -11),
			Neck = Vector3.new(22, -43, 0),
			LeftHip = Vector3.new(72.291, -2.348, 7.987),
			LeftKnee = Vector3.new(-64.238, 0, 0),
			LeftAnkle = Vector3.new(7.818, -5.603, -4.255),
			RightHip = Vector3.new(-14.46, -49.195, 8.36),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(41.635, 5.414, -32.107),
			LeftShoulder = Vector3.new(38.111, -50.303, -18.228),
			LeftElbow = Vector3.new(72.999, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(95.24, 15.647, 52.209),
			RightElbow = Vector3.new(69.645, 0, 0),
			RightWrist = Vector3.new(-8, 0, 0),
		}),
	},
	-- Let the shoulder follow the fist, keep the eyes level
	{
		Time = 2.46, HoverY = -0.492, LungeZ = 1.143, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.258, 0, 0),
			Root = Vector3.new(-21, 29, 11),
			Waist = Vector3.new(-16, 24, -10),
			Neck = Vector3.new(25, -42, 0),
			LeftHip = Vector3.new(76.691, -6.922, 12.407),
			LeftKnee = Vector3.new(-78.433, 0, 0),
			LeftAnkle = Vector3.new(20.457, -5.677, -1.128),
			RightHip = Vector3.new(-16.157, -56.05, 6.313),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(42.1, 5.33, -34.294),
			LeftShoulder = Vector3.new(42.415, -50.695, -20.006),
			LeftElbow = Vector3.new(59.755, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(48.943, 37.398, 84.874),
			RightElbow = Vector3.new(73.904, 0, 0),
			RightWrist = Vector3.new(-11, 0, 0),
		}),
	},
	-- Shock front arrives as the punching arm drops
	{
		Time = 2.85, HoverY = -0.258, LungeZ = 0.898,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.209, 0, 0),
			Root = Vector3.new(-8, 13, 5),
			Waist = Vector3.new(-6, 14, -6),
			Neck = Vector3.new(9, -22, 1),
			LeftHip = Vector3.new(53.526, 1.525, -2.84),
			LeftKnee = Vector3.new(-53.012, 0, 0),
			LeftAnkle = Vector3.new(7.253, -5.651, -2.275),
			RightHip = Vector3.new(4.124, -31.128, 17.032),
			RightKnee = Vector3.new(-24.294, 0, 0),
			RightAnkle = Vector3.new(28.19, 5.701, -21.746),
			LeftShoulder = Vector3.new(-15.876, -49.828, -62.681),
			LeftElbow = Vector3.new(97.99, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(26.761, 0.496, 12.87),
			RightElbow = Vector3.new(104.599, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Gather the rear foot and return to a loose stance
	{
		Time = 3.19, HoverY = -0.123, LungeZ = 0.418,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.049, 0, 0),
			Root = Vector3.new(-2, 5, 0),
			Waist = Vector3.new(1, 5, -2),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(31.603, 10.661, -4.912),
			LeftKnee = Vector3.new(-34.87, 0, 0),
			LeftAnkle = Vector3.new(5.702, -5.684, -0.786),
			RightHip = Vector3.new(17.092, -19.123, 13.55),
			RightKnee = Vector3.new(-36.96, 0, 0),
			RightAnkle = Vector3.new(23.452, 5.797, -8.116),
			LeftShoulder = Vector3.new(-47.393, -27.103, -62.286),
			LeftElbow = Vector3.new(90.121, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-42.821, 13.381, 49.669),
			RightElbow = Vector3.new(106.655, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.017, 0.028, 0.028, 0.026, 0.02, 0.01, 0.001, 0, 0, 0, 0, 0, 0, 0, 0,
	0.002, 0.006, 0.008, 0.009, 0.009, 0.006, 0.002, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0.005, 0.011, 0.015, 0.017, 0.017, 0.014, 0.01, 0.005, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0.023, 0.033, 0, 0.004, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.003,
	0.004, 0.001, 0, 0, 0, 0, 0, 0, 0, 0.005, 0.012, 0.013, 0.007, 0, 0, 0,
	0, 0, 0, 0.007, 0.022, 0.035, 0.043, 0.046, 0.042, 0.036, 0.024, 0.011, 0,
}

return {
	UnitId = "Saitama",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, _target, dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local rightXZ = Vector3.new(-dirXZ.Z, 0, dirXZ.X)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local cockedFistPos = origin + rightXZ * (1.8 * scale) - dirXZ * (1.2 * scale)
		local impactOrigin = origin + dirXZ * (6.2 * scale)
		local impactFloor = Vector3.new(impactOrigin.X, floorY, impactOrigin.Z)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end
		AAA.PlayRigTrail(ctx, scope, "RightHand", 2.21, 0.26, 0.56, WHITE, CRIMSON)

		-- Act 1 (1.05 -> 2.15): Pure kinetic air pressure — inward Saitama__DelayedShockCollar vacuum + fist glint!
		AAA.AtCastTime(ctx, scope, 1.05, function()
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 12.0 * scale, 1.8 * scale, WHITE, INK, 1.05, "Saitama__DelayedShockCollar")
			AAA.SpawnSmokeSandwich(scope, ctx.VFXFolder, casterFloor + Vector3.new(0, 0.6, 0), 3.2 * scale, 6, DUST, 0.95)
		end)
		AAA.AtCastTime(ctx, scope, 1.85, function()
			local fist = AAA.GetRigPoint(ctx, "RightHand", cockedFistPos)
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, fist, WHITE, 1.75 * scale, 0.16)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, fist, 2.2 * scale, WHITE, GOLD, 0.25, nil, "Saitama__DelayedShockCollar")
		end)

		-- Act 2 (2.30s): SERIOUS PUNCH — SeriousPunchFront + PunchPressureCone + DelayedShockCollar + CraterRim + RuptureLines + GravelEjecta!
		AAA.AtCastTime(ctx, scope, 2.30, function()
			local fist = AAA.GetRigPoint(ctx, "RightHand", impactOrigin - dirXZ * (2.0 * scale))
			AAA.PlayImpactFrame(ctx, "SolarBlackSmash", function()
				AAA.SpawnCraterSlabs(scope, ctx.VFXFolder, impactFloor, 10.5 * scale, 12, Color3.fromRGB(72, 68, 64), GOLD, 1.15, "Saitama__CraterRim")
				AAA.SpawnFloorCrackMesh(scope, ctx.VFXFolder, "Saitama__RuptureLines", impactFloor, 12.5 * scale, flatYaw, INK, GOLD, 1.25)
			end, impactOrigin)
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, fist, WHITE, 3.0 * scale, 0.13)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, Vector3.new(fist.X, floorY, fist.Z), 0.8 * scale, 9.1 * scale, WHITE, INK, 0.30, "Saitama__DelayedShockCollar")
			AAA.SpawnAtmosphericShockCone(
				scope,
				ctx.VFXFolder,
				fist,
				dirXZ,
				40 * scale,
				WHITE,
				DUST,
				0.95,
				"Saitama__DelayedShockCollar",
				"Saitama__PunchPressureCone",
				"Saitama__SeriousPunchFront"
			)
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Saitama__GravelEjecta", impactFloor + Vector3.new(0, 1.6 * scale, 0), 3.6 * scale, 15.0 * scale, Color3.fromRGB(92, 86, 78), INK, 0.72, nil, Enum.Material.Basalt)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, impactFloor, 2.5 * scale, 17.0 * scale, WHITE, INK, 0.55, "Saitama__DelayedShockCollar")
			AAA.PlayCameraJuice(ctx, 3, impactOrigin, GOLD)
		end)

		-- Act 3 (2.85s): Secondary Continental Aftershock Wave!
		AAA.AtCastTime(ctx, scope, 2.85, function()
			local farPos = impactOrigin + dirXZ * (16 * scale)
			local farFloor = Vector3.new(farPos.X, floorY, farPos.Z)
			AAA.SpawnWaveArcMesh(scope, ctx.VFXFolder, "Saitama__PunchPressureCone", CFrame.new(farPos) * CFrame.Angles(0, flatYaw, 0), 4.5 * scale, 16.5 * scale, 10 * scale, WHITE, GOLD, 0.56)
			AAA.SpawnFloorCrackMesh(scope, ctx.VFXFolder, "Saitama__RuptureLines", farFloor, 14.0 * scale, flatYaw + 0.2, INK, WHITE, 1.00)
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Saitama__GravelEjecta", farFloor + Vector3.new(0, 2.0 * scale, 0), 4.2 * scale, 16.5 * scale, Color3.fromRGB(84, 78, 72), INK, 0.65, nil, Enum.Material.Basalt)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, farPos, 11.5 * scale, WHITE, GOLD, 0.52, nil, "Saitama__DelayedShockCollar")
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, farFloor, 4.0 * scale, 20.0 * scale, GOLD, INK, 0.58, "Saitama__DelayedShockCollar")
			AAA.SpawnCutLines(scope, ctx.VFXFolder, farPos, 12, 28 * scale, WHITE, INK, 0.42)
		end)
	end,
}
