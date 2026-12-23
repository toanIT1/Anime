--!strict
-- Sanji — Sky Step Flambé / Diable Jambe (1.35s, HitTimings: {0.35, 0.90}, Range: 7, DashThrough)
-- v3 AAA Overhaul: Hands-in-pockets Black-Leg style -> Aerial Diable Jambe High Roundhouse Kick ->
-- Sky-Walk Concassé Heel Drop + Blazing Flame AAA_SlashCrescent & Rising Fire AAA_HelixColumn!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 1.35
local FLAME = Color3.fromRGB(255, 118, 24)
local GOLD = Color3.fromRGB(255, 208, 62)
local CORE = Color3.fromRGB(255, 248, 212)
local INK = Color3.fromRGB(36, 12, 6)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Hands stay low as the support foot turns in
	{
		Time = 0.13, HoverY = -0.32, LungeZ = -0.135,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.209, 0, 0),
			Root = Vector3.new(-10, -27, 5),
			Waist = Vector3.new(-6, -19, -5),
			Neck = Vector3.new(10, 40, 0),
			LeftHip = Vector3.new(75.169, 16.857, -39.646),
			LeftKnee = Vector3.new(-61.788, 0, 0),
			LeftAnkle = Vector3.new(6.559, -5.611, -3.92),
			RightHip = Vector3.new(31.096, 11.204, 5.221),
			RightKnee = Vector3.new(-44.651, 0, 0),
			RightAnkle = Vector3.new(26.114, 5.753, -18.485),
			LeftShoulder = Vector3.new(-89.971, 45.613, 31.565),
			LeftElbow = Vector3.new(104.733, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(31.156, 58.685, 19.457),
			RightElbow = Vector3.new(56.674, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Chamber the right knee across the body
	{
		Time = 0.26, HoverY = 0.529, LungeZ = 0.393, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.16, 0, 0),
			Root = Vector3.new(4, -31, 18),
			Waist = Vector3.new(-3, -20, -12),
			Neck = Vector3.new(8, 41, -4),
			LeftHip = Vector3.new(30.23, 34.672, -49.005),
			LeftKnee = Vector3.new(-61.501, 0, 0),
			LeftAnkle = Vector3.new(51.509, -25.016, 16.391),
			RightHip = Vector3.new(71.755, -46.014, -24.372),
			RightKnee = Vector3.new(-87.456, 0, 0),
			RightAnkle = Vector3.new(10.465, 3.288, 28.529),
			LeftShoulder = Vector3.new(-103.349, 23.666, 28.534),
			LeftElbow = Vector3.new(109.028, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(8.298, 64.078, 31.073),
			RightElbow = Vector3.new(65.598, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Flambé: whip the right heel up and out
	{
		Time = 0.35, HoverY = 1.119, LungeZ = 0.984, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.049, 0, 0),
			Root = Vector3.new(7, 22, 24),
			Waist = Vector3.new(4, -12, -15),
			Neck = Vector3.new(-2, -7, -6),
			LeftHip = Vector3.new(20.993, -28.094, -38.534),
			LeftKnee = Vector3.new(-101.617, 0, 0),
			LeftAnkle = Vector3.new(74.802, 2.185, 22.98),
			RightHip = Vector3.new(74.325, -4.485, 32.626),
			RightKnee = Vector3.new(-39.282, 0, 0),
			RightAnkle = Vector3.new(-36.199, 15.096, -26.746),
			LeftShoulder = Vector3.new(-37.073, -17.229, -45.604),
			LeftElbow = Vector3.new(124.567, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-71.375, -2.594, 17.761),
			RightElbow = Vector3.new(111.133, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Fold the striking leg across the follow-through
	{
		Time = 0.49, HoverY = 1.414, LungeZ = 1.34, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.037, 0, 0),
			Root = Vector3.new(4, 55, 14),
			Waist = Vector3.new(-4, -17, -10),
			Neck = Vector3.new(4, -32, -1),
			LeftHip = Vector3.new(86.776, -45, 33.41),
			LeftKnee = Vector3.new(-112.255, 0, 0),
			LeftAnkle = Vector3.new(43.958, 15.998, 26.522),
			RightHip = Vector3.new(92.229, 1.839, 71.408),
			RightKnee = Vector3.new(-131.625, 0, 0),
			RightAnkle = Vector3.new(37.321, 35.61, -6.383),
			LeftShoulder = Vector3.new(-13.979, -43.062, -57.459),
			LeftElbow = Vector3.new(100.94, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-82.55, -2.267, -6.761),
			RightElbow = Vector3.new(119.603, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Sky step lifts the knee toward the shoulder
	{
		Time = 0.68, HoverY = 2.016, LungeZ = 1.537,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.086, 0, 0),
			Root = Vector3.new(7, -13, -13),
			Waist = Vector3.new(-5, 6, 10),
			Neck = Vector3.new(0, 8, 0),
			LeftHip = Vector3.new(2.892, 24.988, -12.768),
			LeftKnee = Vector3.new(-61.069, 0, 0),
			LeftAnkle = Vector3.new(63.118, -11.896, 24.904),
			RightHip = Vector3.new(13.289, -155.898, -56.635),
			RightKnee = Vector3.new(-114.509, 0, 0),
			RightAnkle = Vector3.new(-43.103, 3.661, 132.334),
			LeftShoulder = Vector3.new(-59.87, 11.629, -24.638),
			LeftElbow = Vector3.new(121.131, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-35.262, 0.163, 42.778),
			RightElbow = Vector3.new(127.528, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Concassé: heel chops down on the way past
	{
		Time = 0.9, HoverY = 0.775, LungeZ = 2.422, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.037, 0, 0),
			Root = Vector3.new(-16, 16, -11),
			Waist = Vector3.new(-5, 14, 8),
			Neck = Vector3.new(17, -27, 0),
			LeftHip = Vector3.new(39.416, 2.896, -4.458),
			LeftKnee = Vector3.new(-89.981, 0, 0),
			LeftAnkle = Vector3.new(77.841, -0.705, 20.961),
			RightHip = Vector3.new(91.745, 7.321, 31.943),
			RightKnee = Vector3.new(-74.983, 0, 0),
			RightAnkle = Vector3.new(13.655, 18.412, -4.163),
			LeftShoulder = Vector3.new(24.625, -45.197, -17.887),
			LeftElbow = Vector3.new(88.78, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-78.002, -43.317, -11.042),
			RightElbow = Vector3.new(126.587, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Land over the right heel and keep the hands composed
	{
		Time = 1.03, HoverY = -0.393, LungeZ = 2.127, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.184, 0, 0),
			Root = Vector3.new(-10, 14, -8),
			Waist = Vector3.new(-10, -5, 6),
			Neck = Vector3.new(14, -8, 0),
			LeftHip = Vector3.new(28.452, 2.138, -7.525),
			LeftKnee = Vector3.new(-54.256, 0, 0),
			LeftAnkle = Vector3.new(36.468, -5.773, 16.797),
			RightHip = Vector3.new(66.218, -7.426, 30.738),
			RightKnee = Vector3.new(-81.05, 0, 0),
			RightAnkle = Vector3.new(29.101, 5.734, -2.036),
			LeftShoulder = Vector3.new(-0.354, -14.932, -37.071),
			LeftElbow = Vector3.new(104.911, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-24.445, -14.521, 28.678),
			RightElbow = Vector3.new(122.974, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Step out of the chop
	{
		Time = 1.19, HoverY = -0.135, LungeZ = 1.057,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.086, 0, 0),
			Root = Vector3.new(1, 6, -3),
			Waist = Vector3.new(-4, -4, 3),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(18.958, 8.473, -8.178),
			LeftKnee = Vector3.new(-35.751, 0, 0),
			LeftAnkle = Vector3.new(16.189, -5.794, 7.699),
			RightHip = Vector3.new(32.179, -16.475, 17.016),
			RightKnee = Vector3.new(-44.51, 0, 0),
			RightAnkle = Vector3.new(14.11, 5.747, -2.887),
			LeftShoulder = Vector3.new(-33.15, -0.198, -35.926),
			LeftElbow = Vector3.new(111.813, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-41.617, -6.191, 31.51),
			RightElbow = Vector3.new(112.826, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.045, 0.126, 0.025, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0.008, 0.004, 0, 0, 0.013, 0.052, 0.029, 0.006, 0,
}

return {
	UnitId = "Sanji",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local _origin, target, _dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end

		-- Act 1 (0.00s): Diable Jambe Sanji__IgnitedFootAura!
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 2.8 * scale, 5.8 * scale, GOLD, FLAME, 0.72, "Sanji__IgnitedFootAura")
		AAA.PlayRigTrail(ctx, scope, "RightFoot", 0.21, 0.28, 0.72, CORE, FLAME)
		AAA.PlayRigTrail(ctx, scope, "RightFoot", 0.63, 0.35, 1.06, GOLD, FLAME)

		-- Act 2 (0.35s): Sky-Step Roundhouse — Sanji__FlambeCrescent + Sanji__HeelFireRibbon + Sanji__KickImpact!
		AAA.AtCastTime(ctx, scope, 0.35, function()
			local heel = AAA.GetRigPoint(ctx, "RightFoot", casterFloor + Vector3.yAxis * (3.1 * scale))
			local scf = CFrame.new(heel:Lerp(target, 0.40)) * CFrame.Angles(0.18, flatYaw, math.rad(16))
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Sanji__HeelFireRibbon", heel, target + Vector3.new(0, 1.0 * scale, 0), 1.35 * scale, GOLD, FLAME, 0.32, nil)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, scf, 4.2 * scale, 0.80 * scale, CORE, FLAME, INK, 168, 0.30, "Sanji__FlambeCrescent")
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target + Vector3.new(0, 1.2 * scale, 0), 5.8 * scale, CORE, GOLD, 0.30, "Sanji__KickImpact")
		end)

		-- Act 3 (0.90s): DIABLE JAMBE CONCASSÉ — Sanji__ConcasseChop + Sanji__HeelFireRibbon + Sanji__FlameAftercoil + Sanji__KickImpact!
		AAA.AtCastTime(ctx, scope, 0.90, function()
			AAA.PlayImpactFrame(ctx, "SolarBlackSmash", nil, target)
			local heel = AAA.GetRigPoint(ctx, "RightFoot", casterFloor + Vector3.yAxis * (4.2 * scale))
			local baseCF = CFrame.new(target + Vector3.new(0, 1.2 * scale, 0)) * CFrame.Angles(0, flatYaw, 0)
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Sanji__HeelFireRibbon", heel, targetFloor + Vector3.new(0, 0.6 * scale, 0), 1.65 * scale, CORE, FLAME, 0.36, nil)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, baseCF * CFrame.Angles(0, 0, math.rad(78)), 5.8 * scale, 1.12 * scale, CORE, FLAME, INK, 164, 0.36, "Sanji__ConcasseChop")
			AAA.SpawnHelixColumn(scope, ctx.VFXFolder, targetFloor, 3.8 * scale, 15.5 * scale, GOLD, FLAME, 0.48, "Sanji__FlameAftercoil")
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 8.8 * scale, CORE, FLAME, 0.40, "Sanji__KickImpact")
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.4 * scale, 13.5 * scale, FLAME, INK, 0.44)
			AAA.PlayCameraJuice(ctx, 2, target, FLAME)
		end)
	end,
}
