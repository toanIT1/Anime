--!strict
-- MrSatan — Champion's Challenge (1.10s, HitTimings: {0.30, 0.70}, Range: 7, Cone)
-- v3 AAA Overhaul: Boastful Championship Double-Biceps Flex + Golden Spotlight Glints ->
-- Theatrical Flying Dynamite Kick -> Rolling Hercule Haymaker + Over-the-Top Golden Starburst & Cartoon Smoke Puff!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 1.10
local GOLD = Color3.fromRGB(255, 214, 48)
local CRIMSON = Color3.fromRGB(238, 56, 56)
local CORE = Color3.fromRGB(255, 250, 218)
local SMOKE = Color3.fromRGB(238, 234, 224)
local INK = Color3.fromRGB(40, 22, 10)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Set the feet too wide and cock a showman’s fist
	{
		Time = 0.13, HoverY = -0.283, LungeZ = -0.074,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.086, 0, 0),
			Root = Vector3.new(-4, -13, -4),
			Waist = Vector3.new(11, -17, 9),
			Neck = Vector3.new(10, 26, -5),
			LeftHip = Vector3.new(40.481, 17.09, -27.685),
			LeftKnee = Vector3.new(-43.727, 0, 0),
			LeftAnkle = Vector3.new(8.011, -5.786, 15.35),
			RightHip = Vector3.new(30.296, 5.198, 18.392),
			RightKnee = Vector3.new(-58.434, 0, 0),
			RightAnkle = Vector3.new(32.406, 5.783, -15.711),
			LeftShoulder = Vector3.new(-62.631, 59.819, 31.15),
			LeftElbow = Vector3.new(133.866, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(47.727, 57.347, 36.849),
			RightElbow = Vector3.new(83.891, 0, 0),
			RightWrist = Vector3.new(14, 0, 0),
		}),
	},
	-- Present the champion to the crowd, chin and fist high
	{
		Time = 0.3, HoverY = -0.197, LungeZ = 0.111, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.098, 0, 0),
			Root = Vector3.new(2, 9, -5),
			Waist = Vector3.new(14, 13, 8),
			Neck = Vector3.new(15, -16, -5),
			LeftHip = Vector3.new(23.412, 2.643, -12.242),
			LeftKnee = Vector3.new(-23.864, 0, 0),
			LeftAnkle = Vector3.new(-1.051, -5.791, 14.636),
			RightHip = Vector3.new(4.835, -24.301, 25.039),
			RightKnee = Vector3.new(-35.938, 0, 0),
			RightAnkle = Vector3.new(33.332, 5.76, -17.99),
			LeftShoulder = Vector3.new(-27.125, -31.972, -45.848),
			LeftElbow = Vector3.new(104.108, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(65.224, 4.154, 19.066),
			RightElbow = Vector3.new(88.785, 0, 0),
			RightWrist = Vector3.new(-13, 0, 0),
		}),
	},
	-- Break the show pose and prepare the awkward haymaker
	{
		Time = 0.52, HoverY = -0.357, LungeZ = -0.16,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.184, 0, 0),
			Root = Vector3.new(-2, -27, -9),
			Waist = Vector3.new(-4, -26, 11),
			Neck = Vector3.new(10, 41, -5),
			LeftHip = Vector3.new(35.991, 29.598, -34.917),
			LeftKnee = Vector3.new(-40.586, 0, 0),
			LeftAnkle = Vector3.new(6.593, -5.728, 20.21),
			RightHip = Vector3.new(42.494, 21.673, 9.002),
			RightKnee = Vector3.new(-73.742, 0, 0),
			RightAnkle = Vector3.new(33.102, 5.8, -13),
			LeftShoulder = Vector3.new(-64.842, 101.904, 55.186),
			LeftElbow = Vector3.new(161.437, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-41.211, 48.332, 141.031),
			RightElbow = Vector3.new(72.724, 0, 0),
			RightWrist = Vector3.new(17, 0, 0),
		}),
	},
	-- Haymaker crosses too far and pulls the stance after it
	{
		Time = 0.7, HoverY = -0.381, LungeZ = 0.676, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.209, 0, 0),
			Root = Vector3.new(-17, 28, 12),
			Waist = Vector3.new(-13, 29, -14),
			Neck = Vector3.new(19, -46, 4),
			LeftHip = Vector3.new(70.9, -9.993, 9.412),
			LeftKnee = Vector3.new(-64.667, 0, 0),
			LeftAnkle = Vector3.new(8.992, -5.685, -0.733),
			RightHip = Vector3.new(-19.053, -51.681, 0.957),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(39.507, 5.499, -29.629),
			LeftShoulder = Vector3.new(78.617, -52.103, 7.275),
			LeftElbow = Vector3.new(45.568, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(38.356, 51.436, 98.691),
			RightElbow = Vector3.new(67.101, 0, 0),
			RightWrist = Vector3.new(-16, 0, 0),
		}),
	},
	-- Stumble through the follow-through before the catch
	{
		Time = 0.83, HoverY = -0.443, LungeZ = 0.799, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.234, 0, 0),
			Root = Vector3.new(-18, 27, 15),
			Waist = Vector3.new(-12, 22, -12),
			Neck = Vector3.new(21, -36, 4),
			LeftHip = Vector3.new(75.258, -12.075, 8.315),
			LeftKnee = Vector3.new(-77.233, 0, 0),
			LeftAnkle = Vector3.new(18.147, -5.695, -0.233),
			RightHip = Vector3.new(7.65, -47.271, 17.626),
			RightKnee = Vector3.new(-33.683, 0, 0),
			RightAnkle = Vector3.new(37.8, 5.541, -28.262),
			LeftShoulder = Vector3.new(102.516, -6.476, 9.113),
			LeftElbow = Vector3.new(32.24, 0, 0),
			LeftWrist = Vector3.new(-9, 0, 0),
			RightShoulder = Vector3.new(62.374, 29.864, 15.818),
			RightElbow = Vector3.new(87.845, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Regain the upright guard with the shoulders still uneven
	{
		Time = 0.96, HoverY = -0.271, LungeZ = 0.406,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.098, 0, 0),
			Root = Vector3.new(-7, 10, 7),
			Waist = Vector3.new(-5, 2, -6),
			Neck = Vector3.new(10, -8, 1),
			LeftHip = Vector3.new(52.128, -0.529, -8.921),
			LeftKnee = Vector3.new(-63.186, 0, 0),
			LeftAnkle = Vector3.new(18.288, -5.716, 0.945),
			RightHip = Vector3.new(20.56, -24.517, 15.245),
			RightKnee = Vector3.new(-45.003, 0, 0),
			RightAnkle = Vector3.new(31.24, 5.793, -14.442),
			LeftShoulder = Vector3.new(20.152, -2.287, -14.526),
			LeftElbow = Vector3.new(99.635, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(21.546, -0.369, 11.448),
			RightElbow = Vector3.new(127.429, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.033, 0.082, 0.012, 0, 0.023, 0.022, 0.007, 0, 0, 0, 0.041, 0.078, 0.065, 0.019, 0,
	0, 0.042, 0.126, 0.19, 0.145, 0, 0, 0, 0, 0, 0.002, 0.019, 0, 0, 0.03, 0.068,
	0.02, 0,
}

return {
	UnitId = "MrSatan",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, _dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end
		AAA.PlayRigTrail(ctx, scope, "RightHand", 0.55, 0.26, 0.33, GOLD, CRIMSON)

		-- Act 1 (0.00 -> 0.26): Boastful Championship Spotlight Flex + MrSatan__BoastGleam!
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 2.8 * scale, 5.4 * scale, GOLD, CRIMSON, 0.56)
		AAA.AtCastTime(ctx, scope, 0.24, function()
			local glove = AAA.GetRigPoint(ctx, "RightHand", origin + Vector3.yAxis * (1.5 * scale))
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, glove, GOLD, 2.7 * scale, 0.20)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, glove, 3.6 * scale, CORE, GOLD, 0.24, "MrSatan__BoastGleam", "MrSatan__ArenaPressure")
		end)
		AAA.EmitInkedBurst(scope, ctx.VFXFolder, origin + Vector3.new(0, 1.4 * scale, 0), "Star_10", CORE, GOLD, INK, 12, 1.8 * scale, 16, 0.42, 1.0)

		-- Act 2 (0.30s): DYNAMITE KICK — MrSatan__HaymakerArc + MrSatan__StumbleWake + MrSatan__ArenaPressure!
		AAA.AtCastTime(ctx, scope, 0.30, function()
			local foot = AAA.GetRigPoint(ctx, "RightFoot", origin)
			local scf = CFrame.new(target + Vector3.new(0, 1.3 * scale, 0)) * CFrame.Angles(0.16, flatYaw, math.rad(14))
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, scf, 7.6 * scale, 1.30 * scale, CORE, GOLD, INK, 200, 0.34, "MrSatan__HaymakerArc")
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "MrSatan__StumbleWake", foot, target, 1.4 * scale, GOLD, CRIMSON, 0.30, nil)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target + Vector3.new(0, 1.0 * scale, 0), 6.2 * scale, CORE, CRIMSON, 0.30, "MrSatan__BoastGleam", "MrSatan__ArenaPressure")
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 1.8 * scale, 9.6 * scale, GOLD, INK, 0.34, "MrSatan__ArenaPressure")
		end)

		-- Act 3 (0.58 -> 0.70s): CHAMPION HAYMAKER — MrSatan__ChampionGlove + MrSatan__HaymakerArc + MrSatan__ConfettiChunks!
		AAA.AtCastTime(ctx, scope, 0.58, function()
			local glove = AAA.GetRigPoint(ctx, "RightHand", origin + Vector3.yAxis * (1.2 * scale))
			AAA.SpawnTitanFist(scope, ctx.VFXFolder, glove, target, CRIMSON, GOLD, 0.68 * scale, 0.12, Enum.Material.SmoothPlastic, "MrSatan__ChampionGlove", "MrSatan__ArenaPressure")
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "MrSatan__StumbleWake", glove, target, 1.65 * scale, CORE, GOLD, 0.26, nil)
		end)
		AAA.AtCastTime(ctx, scope, 0.70, function()
			AAA.PlayImpactFrame(ctx, "OneBitManga", nil, target)
			local scf = CFrame.new(target + Vector3.new(0, 1.2 * scale, 0)) * CFrame.Angles(0.08, flatYaw, math.rad(-18))
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, scf, 8.8 * scale, 1.45 * scale, CORE, GOLD, INK, 210, 0.38, "MrSatan__HaymakerArc")
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 9.8 * scale, CORE, GOLD, 0.42, "MrSatan__BoastGleam", "MrSatan__ArenaPressure")
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "MrSatan__ConfettiChunks", target + Vector3.new(0, 1.8 * scale, 0), 2.8 * scale, 10.6 * scale, GOLD, CRIMSON, 0.54, nil)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.2 * scale, 13.5 * scale, GOLD, INK, 0.42, "MrSatan__ArenaPressure")
			AAA.SpawnSmokeSandwich(scope, ctx.VFXFolder, target + Vector3.new(0, 0.6 * scale, 0), 5.2 * scale, 10, SMOKE, 0.58)
			AAA.EmitInkedBurst(scope, ctx.VFXFolder, target + Vector3.new(0, 1.6 * scale, 0), "Star_10", CORE, GOLD, CRIMSON, 18, 2.4 * scale, 22, 0.48, 1.0)
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, target + Vector3.new(0, 1.4 * scale, 0), GOLD, 5.4, 0.28)
			AAA.PlayCameraJuice(ctx, 2, target, GOLD)
		end)
	end,
}
