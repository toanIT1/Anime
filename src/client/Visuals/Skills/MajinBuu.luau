--!strict
-- MajinBuu — Elastic Cataclysm (2.50s, HitTimings: {0.60, 1.25, 1.95}, Range: 7, CircleAoE)
-- v3 AAA Overhaul: Chaotic elastic gravity pull -> high cannonball slam bounce ->
-- Screaming Angry Explosion Pink Plasma Dome + Rising Magenta AAA_HelixColumn + Steam Puffs!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 2.50
local PINK = Color3.fromRGB(255, 108, 198)
local MAGENTA = Color3.fromRGB(242, 42, 168)
local CORE = Color3.fromRGB(255, 232, 248)
local STEAM = Color3.fromRGB(246, 224, 238)
local INK = Color3.fromRGB(36, 8, 28)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Pull the hands toward the belly as the knees buckle out
	{
		Time = 0.23, HoverY = -0.516, LungeZ = -0.049,
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(-13, -4, 3),
			Waist = Vector3.new(-12, 6, -4),
			Neck = Vector3.new(8, -2, 1),
			LeftHip = Vector3.new(69.73, -4.458, -26.501),
			LeftKnee = Vector3.new(-78.073, 0, 0),
			LeftAnkle = Vector3.new(19.904, -5.795, 14.124),
			RightHip = Vector3.new(42.253, -3.083, 21.683),
			RightKnee = Vector3.new(-72.242, 0, 0),
			RightAnkle = Vector3.new(42.742, 5.712, -21.156),
			LeftShoulder = Vector3.new(40.526, -20.982, -0.065),
			LeftElbow = Vector3.new(85.484, 0, 0),
			LeftWrist = Vector3.new(12, 0, 0),
			RightShoulder = Vector3.new(34.916, 18.168, 7.854),
			RightElbow = Vector3.new(100.588, 0, 0),
			RightWrist = Vector3.new(-12, 0, 0),
		}),
	},
	-- Stretch high before springing outward
	{
		Time = 0.45, HoverY = 0.652, LungeZ = 0.16,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.037, 0, 0),
			Root = Vector3.new(9, -6, -4),
			Waist = Vector3.new(13, 9, 3),
			Neck = Vector3.new(13, -3, 0),
			LeftHip = Vector3.new(46.047, 2.425, -24.681),
			LeftKnee = Vector3.new(-85.672, 0, 0),
			LeftAnkle = Vector3.new(42.856, -10.28, 20.002),
			RightHip = Vector3.new(28.042, 4.88, 25.09),
			RightKnee = Vector3.new(-82.074, 0, 0),
			RightAnkle = Vector3.new(56.78, 4.903, -21.057),
			LeftShoulder = Vector3.new(49.958, -10.106, -44.433),
			LeftElbow = Vector3.new(76.28, 0, 0),
			LeftWrist = Vector3.new(-14, 0, 0),
			RightShoulder = Vector3.new(17.966, 18.323, 89.272),
			RightElbow = Vector3.new(77.838, 0, 0),
			RightWrist = Vector3.new(-17, 0, 0),
		}),
	},
	-- First elastic snap opens at the top of the jump
	{
		Time = 0.6, HoverY = 0.848, LungeZ = 0.295, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.037, 0, 0),
			Root = Vector3.new(-5, 7, -5),
			Waist = Vector3.new(8, 3, 6),
			Neck = Vector3.new(10, -8, -2),
			LeftHip = Vector3.new(57.207, -3.461, -15.374),
			LeftKnee = Vector3.new(-80.111, 0, 0),
			LeftAnkle = Vector3.new(39.286, -4.556, 20.722),
			RightHip = Vector3.new(32.115, -9.352, 34.04),
			RightKnee = Vector3.new(-73.881, 0, 0),
			RightAnkle = Vector3.new(63.189, 9.576, -24.219),
			LeftShoulder = Vector3.new(78.171, -18.115, -47.46),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-21, 0, 0),
			RightShoulder = Vector3.new(66.392, -5.681, 71.971),
			RightElbow = Vector3.new(39.483, 0, 0),
			RightWrist = Vector3.new(-22, 0, 0),
		}),
	},
	-- Compress into a two-foot bounce
	{
		Time = 0.86, HoverY = -0.676, LungeZ = 0.393, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(-20, 2, 0),
			Waist = Vector3.new(-17, 0, -1),
			Neck = Vector3.new(12, -2, 0),
			LeftHip = Vector3.new(81.717, -7.242, -20.379),
			LeftKnee = Vector3.new(-88.525, 0, 0),
			LeftAnkle = Vector3.new(24.92, -5.778, 16.351),
			RightHip = Vector3.new(55.741, -0.175, 30.556),
			RightKnee = Vector3.new(-89.307, 0, 0),
			RightAnkle = Vector3.new(52.176, 5.66, -23.746),
			LeftShoulder = Vector3.new(60.532, -14.525, -3.312),
			LeftElbow = Vector3.new(74.607, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(55.677, 11.458, 8.959),
			RightElbow = Vector3.new(90.629, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Cock the right arm in a broad circular windup
	{
		Time = 1.07, HoverY = -0.381, LungeZ = 0.271,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.197, 0, 0),
			Root = Vector3.new(-3, -29, -10),
			Waist = Vector3.new(4, -24, 12),
			Neck = Vector3.new(8, 45, -3),
			LeftHip = Vector3.new(35.334, 31.25, -36.679),
			LeftKnee = Vector3.new(-43.266, 0, 0),
			LeftAnkle = Vector3.new(10.423, -5.691, 22.251),
			RightHip = Vector3.new(47.748, 23.355, 5.42),
			RightKnee = Vector3.new(-76.729, 0, 0),
			RightAnkle = Vector3.new(32.121, 5.803, -11.992),
			LeftShoulder = Vector3.new(90.856, 64.005, -108.424),
			LeftElbow = Vector3.new(147.114, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-39.337, 63.34, 150.821),
			RightElbow = Vector3.new(44.143, 0, 0),
			RightWrist = Vector3.new(20, 0, 0),
		}),
	},
	-- Elastic punch sweeps across with a long follow-through
	{
		Time = 1.25, HoverY = -0.369, LungeZ = 0.861, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.209, 0, 0),
			Root = Vector3.new(-12, 24, 10),
			Waist = Vector3.new(-8, 26, -10),
			Neck = Vector3.new(17, -39, 1),
			LeftHip = Vector3.new(66.747, -12.915, 1.67),
			LeftKnee = Vector3.new(-62.029, 0, 0),
			LeftAnkle = Vector3.new(6.931, -5.771, 4.802),
			RightHip = Vector3.new(-8.278, -45.798, 11.925),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(30.6, 5.516, -29.093),
			LeftShoulder = Vector3.new(88.59, -10.573, 12.46),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(82.307, 4.167, 41.098),
			RightElbow = Vector3.new(76.435, 0, 0),
			RightWrist = Vector3.new(-16, 0, 0),
		}),
	},
	-- Recoil folds both shoulders inward
	{
		Time = 1.52, HoverY = -0.566, LungeZ = 0.639,
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(-15, 4, 2),
			Waist = Vector3.new(-16, 0, -3),
			Neck = Vector3.new(13, -3, 0),
			LeftHip = Vector3.new(76.837, -6.258, -17.243),
			LeftKnee = Vector3.new(-76.016, 0, 0),
			LeftAnkle = Vector3.new(13.2, -5.801, 12.578),
			RightHip = Vector3.new(47.556, -7.067, 27.853),
			RightKnee = Vector3.new(-80.262, 0, 0),
			RightAnkle = Vector3.new(47.485, 5.723, -20.518),
			LeftShoulder = Vector3.new(83.446, -59.213, -11.133),
			LeftElbow = Vector3.new(67.857, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(60.358, 53.847, 34.733),
			RightElbow = Vector3.new(82.074, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Raise both hooves for the last body slam
	{
		Time = 1.76, HoverY = 0.775, LungeZ = 0.689,
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(7, 2, -3),
			Waist = Vector3.new(10, -4, 3),
			Neck = Vector3.new(10, 1, 0),
			LeftHip = Vector3.new(39.9, 4.992, -15.094),
			LeftKnee = Vector3.new(-62.749, 0, 0),
			LeftAnkle = Vector3.new(28.652, -8.519, 12.754),
			RightHip = Vector3.new(25.447, -5.874, 26.652),
			RightKnee = Vector3.new(-76.797, 0, 0),
			RightAnkle = Vector3.new(58.635, 8.556, -20.031),
			LeftShoulder = Vector3.new(60.789, -12.496, -44.746),
			LeftElbow = Vector3.new(88.637, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(65.685, 18.635, 39.825),
			RightElbow = Vector3.new(80.788, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Drop the torso and arms into the ground wave
	{
		Time = 1.95, HoverY = -0.824, LungeZ = 0.885, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.025, 0, 0),
			Root = Vector3.new(-28, -2, 4),
			Waist = Vector3.new(-23, 4, -5),
			Neck = Vector3.new(-5, -3, 0),
			LeftHip = Vector3.new(93.806, -19.925, -25.748),
			LeftKnee = Vector3.new(-100.913, 0, 0),
			LeftAnkle = Vector3.new(30.154, -5.673, 23.136),
			RightHip = Vector3.new(66.179, 1.825, 27.859),
			RightKnee = Vector3.new(-95.82, 0, 0),
			RightAnkle = Vector3.new(55.278, 5.576, -27.061),
			LeftShoulder = Vector3.new(75.118, -9.558, -5.973),
			LeftElbow = Vector3.new(30.661, 0, 0),
			LeftWrist = Vector3.new(-16, 0, 0),
			RightShoulder = Vector3.new(72.145, 9.456, 11.292),
			RightElbow = Vector3.new(41.11, 0, 0),
			RightWrist = Vector3.new(-16, 0, 0),
		}),
	},
	-- Reinflate gradually after the hard landing
	{
		Time = 2.22, HoverY = -0.307, LungeZ = 0.357, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.037, 0, 0),
			Root = Vector3.new(-8, 2, -2),
			Waist = Vector3.new(-8, 2, 3),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(51.746, 8.466, -13.012),
			LeftKnee = Vector3.new(-55.977, 0, 0),
			LeftAnkle = Vector3.new(12.72, -5.781, 5.85),
			RightHip = Vector3.new(37.196, -10.588, 19.517),
			RightKnee = Vector3.new(-64.408, 0, 0),
			RightAnkle = Vector3.new(36.804, 5.803, -9.867),
			LeftShoulder = Vector3.new(12.955, 16.677, -15.894),
			LeftElbow = Vector3.new(100.824, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(5.196, -38.23, 11.296),
			RightElbow = Vector3.new(108.429, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.025, 0.097, 0.147, 0.124, 0.051, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.038, 0.061, 0.038, 0,
	0, 0.01, 0.082, 0.17, 0.212, 0.107, 0, 0, 0.034, 0.083, 0.091, 0.055, 0.01, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.001, 0.019, 0.025, 0.022, 0.013,
	0.002, 0, 0, 0, 0, 0.031, 0.069, 0.089, 0.078, 0.04, 0.012, 0,
}

return {
	UnitId = "MajinBuu",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, _dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end
		AAA.PlayRigTrail(ctx, scope, "RightHand", 1.07, 0.35, 0.78, CORE, MAGENTA)
		AAA.PlayRigTrail(ctx, scope, "LeftHand", 1.74, 0.30, 0.46, CORE, PINK)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 1.74, 0.30, 0.46, CORE, PINK)

		-- Act 1 (0.00 -> 0.60): MajinBuu__BubblegumCharge + Suction + Slam #1 (MajinBuu__BouncePressure + MajinBuu__LandingFissures)!
		AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 12.5 * scale, 2.0 * scale, PINK, INK, 0.58)
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 3.4 * scale, 6.4 * scale, CORE, PINK, 1.35)
		local function chargeOrbPos(): Vector3
			return AAA.GetRigPoint(ctx, "Hands", origin + Vector3.yAxis * (1.2 * scale))
		end
		AAA.SpawnOrbitalCharge(scope, ctx.VFXFolder, chargeOrbPos(), chargeOrbPos(), 0.45 * scale, 1.15 * scale, CORE, PINK, 0.58, chargeOrbPos, "MajinBuu__BubblegumCharge")
		AAA.AtCastTime(ctx, scope, 0.60, function()
			AAA.SpawnWaveArcMesh(scope, ctx.VFXFolder, "MajinBuu__BouncePressure", CFrame.new(target + Vector3.new(0, 0.8 * scale, 0)) * CFrame.Angles(0, flatYaw, 0), 2.4 * scale, 9.4 * scale, 2.8 * scale, CORE, PINK, 0.42)
			AAA.SpawnFloorCrackMesh(scope, ctx.VFXFolder, "MajinBuu__LandingFissures", targetFloor, 6.8 * scale, flatYaw, INK, PINK, 0.85)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 7.2 * scale, CORE, PINK, 0.38)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.0 * scale, 11.5 * scale, PINK, INK, 0.44)
			AAA.SpawnSmokeSandwich(scope, ctx.VFXFolder, targetFloor + Vector3.new(0, 1.0, 0), 4.5 * scale, 7, STEAM, 0.65)
		end)

		-- Act 2 (1.12 -> 1.25s): High Cannonball MajinBuu__ElasticFist + MajinBuu__BouncePressure + MajinBuu__LandingFissures!
		AAA.AtCastTime(ctx, scope, 1.12, function()
			local fist = AAA.GetRigPoint(ctx, "RightHand", casterFloor + Vector3.yAxis * (2.5 * scale))
			AAA.SpawnTitanFist(scope, ctx.VFXFolder, fist, target, PINK, MAGENTA, 0.68 * scale, 0.13, Enum.Material.SmoothPlastic, "MajinBuu__ElasticFist")
		end)
		AAA.AtCastTime(ctx, scope, 1.25, function()
			AAA.SpawnWaveArcMesh(scope, ctx.VFXFolder, "MajinBuu__BouncePressure", CFrame.new(target + Vector3.new(0, 1.0 * scale, 0)) * CFrame.Angles(0, flatYaw, 0), 3.0 * scale, 11.4 * scale, 3.6 * scale, CORE, MAGENTA, 0.46)
			AAA.SpawnFloorCrackMesh(scope, ctx.VFXFolder, "MajinBuu__LandingFissures", targetFloor, 8.6 * scale, flatYaw + 0.6, INK, MAGENTA, 0.95)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 8.8 * scale, CORE, MAGENTA, 0.42)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.5 * scale, 14.0 * scale, MAGENTA, INK, 0.48)
			AAA.EmitInkedBurst(scope, ctx.VFXFolder, target, "Blast_12", CORE, PINK, INK, 4, 6.8 * scale, 14, 0.36, 0.92)
		end)

		-- Act 3 (1.95s): ANGRY EXPLOSION!! MajinBuu__ExplosionDome + MajinBuu__AngryColumn + MajinBuu__LandingFissures!
		AAA.AtCastTime(ctx, scope, 1.95, function()
			AAA.PlayImpactFrame(ctx, "FourteenFrameStrobe", nil, target)
			AAA.SpawnBarrierDomeMesh(scope, ctx.VFXFolder, "MajinBuu__ExplosionDome", targetFloor, 3.2 * scale, 12.6 * scale, MAGENTA, PINK, 0.60, 2.2)
			AAA.SpawnFloorCrackMesh(scope, ctx.VFXFolder, "MajinBuu__LandingFissures", targetFloor, 12.0 * scale, flatYaw - 0.4, INK, MAGENTA, 1.10)
			AAA.SpawnSmokeSandwich(scope, ctx.VFXFolder, targetFloor + Vector3.yAxis * scale, 4.2 * scale, 6, STEAM, 0.53)
			AAA.SpawnHelixColumn(scope, ctx.VFXFolder, targetFloor, 5.4 * scale, 19.5 * scale, CORE, PINK, 0.62, "MajinBuu__AngryColumn")
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target + Vector3.new(0, 1.5 * scale, 0), 11.2 * scale, CORE, MAGENTA, 0.50)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 3.0 * scale, 19.0 * scale, PINK, INK, 0.55)
			AAA.PlayCameraJuice(ctx, 3, target, MAGENTA)
		end)
	end,
}
