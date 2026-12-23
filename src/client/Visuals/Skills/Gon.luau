--!strict
-- Gon — Jajanken Breaker / Rock! (1.60s, HitTimings: {0.90}, Range: 7, Line)
-- v3 AAA Overhaul: Iconic Low Jajanken Rock Cupped-Fist Nen Charge ("Saisho wa Guu...") ->
-- Blazing Golden-Amber Enhancer Aura + Intense Glint -> Explosive Full-Body Rock Straight Launching
-- Colossal Golden Nen AAA_TitanFist + Atmospheric Shock Corridor + Sculpted AAA_CraterRim!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 1.60
local GOLD = Color3.fromRGB(255, 198, 42)
local AMBER = Color3.fromRGB(255, 114, 18)
local CORE = Color3.fromRGB(255, 250, 218)
local INK = Color3.fromRGB(48, 22, 6)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Rock: seat the right fist low
	{
		Time = 0.24, HoverY = -0.295, LungeZ = -0.172,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.135, 0, 0),
			Root = Vector3.new(-7, -18, -7),
			Waist = Vector3.new(-9, -13, 8),
			Neck = Vector3.new(11, 28, -1),
			LeftHip = Vector3.new(42.263, 22.222, -30.32),
			LeftKnee = Vector3.new(-38.186, 0, 0),
			LeftAnkle = Vector3.new(3.529, -5.774, 16.743),
			RightHip = Vector3.new(40.279, 11.694, 14.059),
			RightKnee = Vector3.new(-63.939, 0, 0),
			RightAnkle = Vector3.new(30.402, 5.798, -13.406),
			LeftShoulder = Vector3.new(31.527, 31.131, -28.059),
			LeftElbow = Vector3.new(138.996, 0, 0),
			LeftWrist = Vector3.new(-10, 0, 0),
			RightShoulder = Vector3.new(6.199, 39.504, 35.482),
			RightElbow = Vector3.new(87.795, 0, 0),
			RightWrist = Vector3.new(-15, 0, 0),
		}),
	},
	-- Lower the center as the fist charges
	{
		Time = 0.48, HoverY = -0.455, LungeZ = -0.332,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.184, 0, 0),
			Root = Vector3.new(-10, -23, -7),
			Waist = Vector3.new(-6, -14, 8),
			Neck = Vector3.new(12, 35, -3),
			LeftHip = Vector3.new(57.11, 15.05, -40.926),
			LeftKnee = Vector3.new(-54.296, 0, 0),
			LeftAnkle = Vector3.new(5.702, -5.74, 19.47),
			RightHip = Vector3.new(59.177, 15.302, 3.87),
			RightKnee = Vector3.new(-78.725, 0, 0),
			RightAnkle = Vector3.new(29.886, 5.804, -11.244),
			LeftShoulder = Vector3.new(46.369, 15.137, -30.193),
			LeftElbow = Vector3.new(139.74, 0, 0),
			LeftWrist = Vector3.new(-5, 0, 0),
			RightShoulder = Vector3.new(0.881, 44.558, 37.086),
			RightElbow = Vector3.new(80.118, 0, 0),
			RightWrist = Vector3.new(-12, 0, 0),
		}),
	},
	-- Tighten the coil without moving the feet
	{
		Time = 0.73, HoverY = -0.504, LungeZ = -0.295,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.246, 0, 0),
			Root = Vector3.new(-7, -26, -8),
			Waist = Vector3.new(-7, -14, 7),
			Neck = Vector3.new(12, 35, -3),
			LeftHip = Vector3.new(52.284, 16.692, -43.435),
			LeftKnee = Vector3.new(-55.88, 0, 0),
			LeftAnkle = Vector3.new(7.877, -5.68, 22.822),
			RightHip = Vector3.new(59.569, 17.762, 1.039),
			RightKnee = Vector3.new(-85.57, 0, 0),
			RightAnkle = Vector3.new(33.614, 5.803, -10.024),
			LeftShoulder = Vector3.new(31.242, 37.933, -28.861),
			LeftElbow = Vector3.new(145.281, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-4.617, 37.04, 49.016),
			RightElbow = Vector3.new(107.698, 0, 0),
			RightWrist = Vector3.new(-17, 0, 0),
		}),
	},
	-- Plant the lead foot as the rear heel loads
	{
		Time = 0.84, HoverY = -0.443, LungeZ = 0.037, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(-9, -6, 2),
			Waist = Vector3.new(-10, -14, 0),
			Neck = Vector3.new(14, 20, -1),
			LeftHip = Vector3.new(70.439, 6.97, -21.797),
			LeftKnee = Vector3.new(-67.167, 0, 0),
			LeftAnkle = Vector3.new(7.434, -5.731, 1.808),
			RightHip = Vector3.new(24.038, -7.629, 14.82),
			RightKnee = Vector3.new(-63.372, 0, 0),
			RightAnkle = Vector3.new(49.059, 5.787, -15.269),
			LeftShoulder = Vector3.new(31.087, 28.644, -28.758),
			LeftElbow = Vector3.new(140.816, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(25.236, 36.127, 25.324),
			RightElbow = Vector3.new(110.306, 0, 0),
			RightWrist = Vector3.new(-9, 0, 0),
		}),
	},
	-- Jajanken breaks the line
	{
		Time = 0.9, HoverY = -0.406, LungeZ = 0.848, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.184, 0, 0),
			Root = Vector3.new(-18, 23, 6),
			Waist = Vector3.new(-10, 22, -8),
			Neck = Vector3.new(18, -38, 2),
			LeftHip = Vector3.new(70.662, -1.141, 7.876),
			LeftKnee = Vector3.new(-63.23, 0, 0),
			LeftAnkle = Vector3.new(8.845, -5.646, -2.524),
			RightHip = Vector3.new(-14.741, -49.261, 7.774),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(43.659, 5.499, -29.611),
			LeftShoulder = Vector3.new(24.027, -45.608, -27.713),
			LeftElbow = Vector3.new(87.718, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(88.293, 12.011, 40.88),
			RightElbow = Vector3.new(73.449, 0, 0),
			RightWrist = Vector3.new(-10, 0, 0),
		}),
	},
	-- Carry the punch across the body
	{
		Time = 1.04, HoverY = -0.455, LungeZ = 1.021, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.184, 0, 0),
			Root = Vector3.new(-20, 25, 7),
			Waist = Vector3.new(-12, 21, -7),
			Neck = Vector3.new(16, -39, 2),
			LeftHip = Vector3.new(73.274, -3.413, 8.803),
			LeftKnee = Vector3.new(-72.907, 0, 0),
			LeftAnkle = Vector3.new(17.987, -5.687, -0.601),
			RightHip = Vector3.new(-10.19, -50.938, 9.491),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(41.206, 5.504, -29.463),
			LeftShoulder = Vector3.new(19.24, -39.634, -35.465),
			LeftElbow = Vector3.new(85.26, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(47.292, 40.33, 73.705),
			RightElbow = Vector3.new(80.193, 0, 0),
			RightWrist = Vector3.new(-10, 0, 0),
		}),
	},
	-- Open the guard as the front knee catches
	{
		Time = 1.31, HoverY = -0.246, LungeZ = 0.529,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.061, 0, 0),
			Root = Vector3.new(-5, 6, 3),
			Waist = Vector3.new(-6, 4, -3),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(46.876, 6.036, -8.991),
			LeftKnee = Vector3.new(-57.227, 0, 0),
			LeftAnkle = Vector3.new(16.031, -5.704, 0.267),
			RightHip = Vector3.new(18.84, -20.461, 13.596),
			RightKnee = Vector3.new(-47.467, 0, 0),
			RightAnkle = Vector3.new(34.472, 5.804, -10.768),
			LeftShoulder = Vector3.new(34.007, -13.601, -6.927),
			LeftElbow = Vector3.new(110.939, 0, 0),
			LeftWrist = Vector3.new(-8, 0, 0),
			RightShoulder = Vector3.new(11.419, -2.086, 12.397),
			RightElbow = Vector3.new(133.766, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.021, 0.061, 0.086, 0.076, 0.035, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0.014, 0.055, 0.018, 0.041, 0, 0, 0, 0, 0,
	0, 0, 0.031, 0.061, 0.058, 0.027, 0, 0, 0, 0.003, 0.034, 0.065, 0.078, 0.068, 0.036, 0.012,
	0,
}

return {
	UnitId = "Gon",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		local rightXZ = dirXZ:Cross(Vector3.yAxis)
		if rightXZ.Magnitude > 0.01 then
			rightXZ = rightXZ.Unit
		else
			rightXZ = Vector3.new(1, 0, 0)
		end
		local hipFistPos = origin - dirXZ * (0.45 * scale) + rightXZ * (1.25 * scale) - Vector3.new(0, 0.45 * scale, 0)
		local function rightFist(): Vector3
			return AAA.GetRigPoint(ctx, "RightHand", hipFistPos, Vector3.new(0, -0.08 * scale, 0))
		end
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end

		-- Act 1 (0.00 -> 0.84): Gon__NenFlare Aura + Gon__NenCharge Orb at RightHand!
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 3.0 * scale, 6.6 * scale, GOLD, AMBER, 0.88, "Gon__NenFlare")
		AAA.AtCastTime(ctx, scope, 0.22, function()
			local hand = rightFist()
			AAA.SpawnOrbitalCharge(scope, ctx.VFXFolder, hand, hand, 0.34 * scale, 1.02 * scale, CORE, GOLD, 0.62, rightFist, "Gon__NenCharge")
		end)
		AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 10.5 * scale, 2.0 * scale, GOLD, INK, 0.72)
		AAA.AtCastTime(ctx, scope, 0.68, function()
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, rightFist(), GOLD, 2.65 * scale, 0.20)
		end)

		-- Act 2 (0.76 -> 0.90): RightHand punch trail
		AAA.PlayRigTrail(ctx, scope, "RightHand", 0.76, 0.27, 0.45, CORE, GOLD)

		-- Act 3 (0.90s): JAN-KEN-GUU!! Gon__JajankenFist + Gon__AirCorridor + Gon__RockImpact + Gon__GroundFracture!
		AAA.AtCastTime(ctx, scope, 0.90, function()
			local punchStart = rightFist()
			AAA.SpawnTitanFist(scope, ctx.VFXFolder, punchStart, target + dirXZ * (2.5 * scale), GOLD, AMBER, 0.78 * scale, 0.14, Enum.Material.Neon, "Gon__JajankenFist")
			AAA.PlayImpactFrame(ctx, "SolarBlackSmash", nil, target)
			AAA.SpawnAtmosphericShockCone(scope, ctx.VFXFolder, punchStart, dirXZ, 22 * scale, GOLD, AMBER, 0.62, nil, nil, "Gon__AirCorridor")
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 11.0 * scale, CORE, GOLD, 0.48, "Gon__RockImpact")
			AAA.SpawnFloorCrackMesh(scope, ctx.VFXFolder, "Gon__GroundFracture", targetFloor, 8.2 * scale, flatYaw, INK, GOLD, 0.95)
			AAA.SpawnCraterSlabs(scope, ctx.VFXFolder, targetFloor, 7.2 * scale, 10, INK, AMBER, 0.95)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.5 * scale, 15.8 * scale, GOLD, INK, 0.50)
			AAA.PlayCameraJuice(ctx, 3, target, GOLD)
		end)
	end,
}
