--!strict
-- Vegeta — Final Flash (2.55s, HitTimings: {1.05, 1.30, 1.55, 1.80, 2.10}, Range: 28, Line)
-- v3 AAA Overhaul: Iconic Prince of Saiyans wide horizontal dual-palm charge -> forward double-palm clamp ->
-- Super Vegeta AAA_AuraCrown + Golden 3D AAA_HelixVortex Final Flash beam + Solar Crater!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 2.55
local GOLD = Color3.fromRGB(255, 206, 36)
local SOLAR = Color3.fromRGB(255, 146, 22)
local CORE = Color3.fromRGB(255, 252, 214)
local INK = Color3.fromRGB(26, 14, 4)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Sink into the heel line with palms open
	{
		Time = 0.23, HoverY = -0.357, LungeZ = -0.074,
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(-3, 0, 2),
			Waist = Vector3.new(5, 5, -1),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(51.254, 0.624, -21.752),
			LeftKnee = Vector3.new(-59.652, 0, 0),
			LeftAnkle = Vector3.new(11.272, -5.803, 11.992),
			RightHip = Vector3.new(25.604, -8.892, 22.505),
			RightKnee = Vector3.new(-57.248, 0, 0),
			RightAnkle = Vector3.new(35.201, 5.741, -19.377),
			LeftShoulder = Vector3.new(22.803, 41.747, -36.881),
			LeftElbow = Vector3.new(100.532, 0, 0),
			LeftWrist = Vector3.new(-17, 0, 0),
			RightShoulder = Vector3.new(44.104, -61.771, 59.9),
			RightElbow = Vector3.new(101.313, 0, 0),
			RightWrist = Vector3.new(-18, 0, 0),
		}),
	},
	-- Split the charge along a high diagonal
	{
		Time = 0.57, HoverY = 0.516, LungeZ = -0.098,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.135, 0, 0),
			Root = Vector3.new(6, -5, -11),
			Waist = Vector3.new(10, 10, 10),
			Neck = Vector3.new(8, -5, -5),
			LeftHip = Vector3.new(56.207, 19.555, -12.976),
			LeftKnee = Vector3.new(-93.582, 0, 0),
			LeftAnkle = Vector3.new(43.782, -13.56, 3.622),
			RightHip = Vector3.new(14.215, -6.971, 19.63),
			RightKnee = Vector3.new(-51.975, 0, 0),
			RightAnkle = Vector3.new(34.441, 9.508, -4.892),
			LeftShoulder = Vector3.new(54.238, -1.065, -68.672),
			LeftElbow = Vector3.new(26.063, 0, 0),
			LeftWrist = Vector3.new(-18, 0, 0),
			RightShoulder = Vector3.new(58.252, 9.29, 86.399),
			RightElbow = Vector3.new(17.488, 0, 0),
			RightWrist = Vector3.new(-16, 0, 0),
		}),
	},
	-- Pull both shoulders inward before the flash
	{
		Time = 0.83, HoverY = 0.836, LungeZ = -0.197, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.049, 0, 0),
			Root = Vector3.new(7, 0, -4),
			Waist = Vector3.new(3, 0, 4),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(60.42, 10.748, -13.093),
			LeftKnee = Vector3.new(-97.994, 0, 0),
			LeftAnkle = Vector3.new(43.378, -11.491, 2.669),
			RightHip = Vector3.new(6.458, -15.036, 12.26),
			RightKnee = Vector3.new(-41.525, 0, 0),
			RightAnkle = Vector3.new(30.542, 11.749, -4.789),
			LeftShoulder = Vector3.new(32.012, -57.642, -31.472),
			LeftElbow = Vector3.new(91.98, 0, 0),
			LeftWrist = Vector3.new(-9, 0, 0),
			RightShoulder = Vector3.new(44.939, 63.417, 35.199),
			RightElbow = Vector3.new(80.609, 0, 0),
			RightWrist = Vector3.new(-6, 0, 0),
		}),
	},
	-- Flash with palms locked and chin tucked
	{
		Time = 1.05, HoverY = 0.689, LungeZ = 0.098, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.012, 0, 0),
			Root = Vector3.new(-6, 0, -2),
			Waist = Vector3.new(-12, 0, 2),
			Neck = Vector3.new(12, 0, 0),
			LeftHip = Vector3.new(74.351, 8.976, -14.637),
			LeftKnee = Vector3.new(-99.421, 0, 0),
			LeftAnkle = Vector3.new(44.09, -11.485, 2.698),
			RightHip = Vector3.new(17.692, -15.033, 9.666),
			RightKnee = Vector3.new(-38.795, 0, 0),
			RightAnkle = Vector3.new(28.96, 11.749, -4.658),
			LeftShoulder = Vector3.new(129.738, -56.557, 32.05),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-24, 0, 0),
			RightShoulder = Vector3.new(129.363, 56.56, -31.615),
			RightElbow = Vector3.new(17.488, 0, 0),
			RightWrist = Vector3.new(-26, 0, 0),
		}),
	},
	-- Kick back against the beam
	{
		Time = 1.23, HoverY = 0.516, LungeZ = -0.295, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.049, 0, 0),
			Root = Vector3.new(6, 0, -3),
			Waist = Vector3.new(-6, 0, 4),
			Neck = Vector3.new(5, 0, -2),
			LeftHip = Vector3.new(61.919, 9.815, -13.705),
			LeftKnee = Vector3.new(-98.678, 0, 0),
			LeftAnkle = Vector3.new(43.653, -11.493, 2.66),
			RightHip = Vector3.new(6.536, -15.227, 11.002),
			RightKnee = Vector3.new(-40.142, 0, 0),
			RightAnkle = Vector3.new(29.79, 11.749, -4.735),
			LeftShoulder = Vector3.new(67.638, -17.127, 20.796),
			LeftElbow = Vector3.new(58.9, 0, 0),
			LeftWrist = Vector3.new(-18, 0, 0),
			RightShoulder = Vector3.new(63.569, 16.766, -20.962),
			RightElbow = Vector3.new(59.017, 0, 0),
			RightWrist = Vector3.new(-18, 0, 0),
		}),
	},
	-- Recenter against sustained thrust
	{
		Time = 1.71, HoverY = 0.602, LungeZ = -0.234,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.012, 0, 0),
			Root = Vector3.new(3, 0, -2),
			Waist = Vector3.new(-11, 0, 3),
			Neck = Vector3.new(6, 0, 0),
			LeftHip = Vector3.new(65.399, 8.88, -14.338),
			LeftKnee = Vector3.new(-99.364, 0, 0),
			LeftAnkle = Vector3.new(43.942, -11.492, 2.661),
			RightHip = Vector3.new(8.593, -15.355, 9.732),
			RightKnee = Vector3.new(-38.718, 0, 0),
			RightAnkle = Vector3.new(29.01, 11.749, -4.684),
			LeftShoulder = Vector3.new(108.215, -60.703, 22.593),
			LeftElbow = Vector3.new(33.673, 0, 0),
			LeftWrist = Vector3.new(-20, 0, 0),
			RightShoulder = Vector3.new(107.615, 57.815, -22.665),
			RightElbow = Vector3.new(31.892, 0, 0),
			RightWrist = Vector3.new(-21, 0, 0),
		}),
	},
	-- Step down into the final pressure pulse
	{
		Time = 2.1, HoverY = -0.357, LungeZ = 0.037,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.074, 0, 0),
			Root = Vector3.new(-7, 4, 2),
			Waist = Vector3.new(-10, -4, -2),
			Neck = Vector3.new(13, 0, 0),
			LeftHip = Vector3.new(61.176, 7.656, -9.847),
			LeftKnee = Vector3.new(-53.608, 0, 0),
			LeftAnkle = Vector3.new(0.259, -5.661, -1.838),
			RightHip = Vector3.new(14.073, -18.997, 18.699),
			RightKnee = Vector3.new(-49.349, 0, 0),
			RightAnkle = Vector3.new(43.644, 5.763, -17.755),
			LeftShoulder = Vector3.new(115.283, -59.313, 22.981),
			LeftElbow = Vector3.new(31.548, 0, 0),
			LeftWrist = Vector3.new(-20, 0, 0),
			RightShoulder = Vector3.new(117.37, 56.656, -25.881),
			RightElbow = Vector3.new(28.194, 0, 0),
			RightWrist = Vector3.new(-20, 0, 0),
		}),
	},
	-- Release with a left-foot catch
	{
		Time = 2.32, HoverY = -0.221, LungeZ = 0.074,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.086, 0, 0),
			Root = Vector3.new(-5, 4, 2),
			Waist = Vector3.new(-3, -3, -2),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(45.84, 9.55, -8.108),
			LeftKnee = Vector3.new(-51.642, 0, 0),
			LeftAnkle = Vector3.new(11.668, -5.665, -1.656),
			RightHip = Vector3.new(20.963, -17.691, 14.839),
			RightKnee = Vector3.new(-46.401, 0, 0),
			RightAnkle = Vector3.new(31.523, 5.804, -11.112),
			LeftShoulder = Vector3.new(-5.396, 15.032, -12.47),
			LeftElbow = Vector3.new(118.904, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-1.819, -9.602, 12.812),
			RightElbow = Vector3.new(123.69, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.022, 0.074, 0.106, 0.088, 0.034, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0.003, 0.041, 0.07, 0.065, 0.025, 0.006, 0,
}

return {
	UnitId = "Vegeta",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, dirXZ, _yaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local rightXZ = Vector3.new(-dirXZ.Z, 0, dirXZ.X)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local leftPalm = origin - rightXZ * (1.6 * scale)
		local rightPalm = origin + rightXZ * (1.6 * scale)
		local mergeFallback = origin + dirXZ * (2.2 * scale)
		local endPos = AAA.GetLineEnd(ctx, origin, dirXZ)
		local function mergePoint(): Vector3
			return AAA.GetRigPoint(ctx, "Hands", mergeFallback) + dirXZ * (0.18 * scale)
		end
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end

		-- Act 1 (0.00 -> 0.78): Super Vegeta Aura + Vegeta__LeftPalmStar & Vegeta__RightPalmStar!
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 3.8 * scale, 8.2 * scale, CORE, GOLD, 1.15)
		AAA.AtCastTime(ctx, scope, 0.27, function()
			local left = AAA.GetRigPoint(ctx, "LeftHand", leftPalm)
			local right = AAA.GetRigPoint(ctx, "RightHand", rightPalm)
			AAA.SpawnOrbitalCharge(scope, ctx.VFXFolder, left, left, 0.30 * scale, 0.74 * scale, CORE, GOLD, 0.48, function()
				return AAA.GetRigPoint(ctx, "LeftHand", leftPalm)
			end, "Vegeta__LeftPalmStar", "Vegeta__FlashCollar")
			AAA.SpawnOrbitalCharge(scope, ctx.VFXFolder, right, right, 0.32 * scale, 0.82 * scale, CORE, SOLAR, 0.48, function()
				return AAA.GetRigPoint(ctx, "RightHand", rightPalm)
			end, "Vegeta__RightPalmStar", "Vegeta__FlashCollar")
		end)
		AAA.SpawnFlipbookAt(scope, ctx.VFXFolder, origin + Vector3.new(0, 1.2 * scale, 0), "FB_Lightning_2", ColorSequence.new(CORE, GOLD), 5.7 * scale, 0.86, nil, 0.75)

		-- Act 2 (0.78s): Twin orbs fuse into blazing golden singularity between Vegeta's clamped palms!
		AAA.AtCastTime(ctx, scope, 0.78, function()
			local mergePos = mergePoint()
			AAA.SpawnOrbitalCharge(scope, ctx.VFXFolder, mergePos, mergePos, 0.74 * scale, 1.06 * scale, CORE, GOLD, 0.26, mergePoint, "Vegeta__RightPalmStar", "Vegeta__FlashCollar")
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, mergePos, CORE, 2.6 * scale, 0.19)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 11.0 * scale, 2.0 * scale, GOLD, INK, 0.28, "Vegeta__FlashCollar")
		end)

		-- Act 3 (1.05s): FINAL FLASH!! Vegeta__FinalFlashJet + Vegeta__SolarCoil + Vegeta__FlashCollar!
		AAA.AtCastTime(ctx, scope, 1.05, function()
			local mergePos = mergePoint()
			AAA.PlayImpactFrame(ctx, "ComplementaryFlip", nil, mergePos)
			AAA.SpawnBeamAssembly(
				scope,
				ctx.VFXFolder,
				mergePos,
				endPos,
				1.55 * scale,
				3.0 * scale,
				CORE,
				GOLD,
				SOLAR,
				2,
				1.11,
				mergePoint,
				"Vegeta__SolarCoil",
				"Vegeta__FlashCollar",
				"Vegeta__FinalFlashJet"
			)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 2.8 * scale, 15.0 * scale, GOLD, INK, 0.48, "Vegeta__FlashCollar")
			AAA.PlayCameraJuice(ctx, 2, mergePos, GOLD)
		end)

		for idx, hitT in ipairs({ 1.30, 1.55, 1.80 }) do
			AAA.AtCastTime(ctx, scope, hitT, function()
				local pt = origin + dirXZ * ((18 + idx * 5.0) * scale)
				AAA.SpawnImpactCrown(scope, ctx.VFXFolder, pt, 5.8 * scale, CORE, GOLD, 0.32, nil, "Vegeta__FlashCollar")
			end)
		end

		-- Act 4 (2.10s): Solar Cataclysm Finisher — Vegeta__FinalFlashCrater + Vegeta__FlashCollar!
		AAA.AtCastTime(ctx, scope, 2.10, function()
			local targetFloor = Vector3.new(target.X, floorY, target.Z)
			AAA.PlayImpactFrame(ctx, "SolarBlackSmash", function()
				AAA.SpawnCraterSlabs(scope, ctx.VFXFolder, targetFloor, 11.0 * scale, 12, Color3.fromRGB(54, 42, 30), GOLD, 1.10, "Vegeta__FinalFlashCrater")
			end, target)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 10.5 * scale, CORE, SOLAR, 0.48, nil, "Vegeta__FlashCollar")
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 3.0 * scale, 17.0 * scale, GOLD, INK, 0.52, "Vegeta__FlashCollar")
			AAA.PlayCameraJuice(ctx, 3, target, GOLD)
		end)
	end,
}
