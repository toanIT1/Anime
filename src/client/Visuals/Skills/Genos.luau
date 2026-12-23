--!strict
-- Genos — Spiral Incinerator (1.60s, HitTimings: {0.45, 0.75, 1.05, 1.30}, Range: 28, Cone)
-- v3 AAA Overhaul: Cyborg interlocked dual-arm cannon stance -> Mechanical recoil pulses ->
-- Roaring Solar-Orange 3D AAA_HelixVortex Incinerator Beam + Hollow Exhaust Rings + Scorched Ash Clouds!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 1.60
local FIRE = Color3.fromRGB(255, 112, 22)
local SOLAR = Color3.fromRGB(255, 204, 52)
local CORE = Color3.fromRGB(255, 250, 224)
local ASH = Color3.fromRGB(44, 38, 36)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Drop shoulders and deploy the forearms
	{
		Time = 0.12, HoverY = -0.148, LungeZ = 0.037, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.049, 0, 0),
			Root = Vector3.new(-3, 6, 0),
			Waist = Vector3.new(-2, -8, 2),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(33.884, 10.252, -3.652),
			LeftKnee = Vector3.new(-40.99, 0, 0),
			LeftAnkle = Vector3.new(10.378, -5.662, -1.796),
			RightHip = Vector3.new(15.644, -20.913, 11.607),
			RightKnee = Vector3.new(-39.881, 0, 0),
			RightAnkle = Vector3.new(28.774, 5.787, -6.619),
			LeftShoulder = Vector3.new(-15.757, -2.521, -37.798),
			LeftElbow = Vector3.new(119.138, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-17.757, -5.676, 40.969),
			RightElbow = Vector3.new(119.649, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Seat the arm housings against each other
	{
		Time = 0.31, HoverY = -0.369, LungeZ = 0.148,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.148, 0, 0),
			Root = Vector3.new(-5, 6, 3),
			Waist = Vector3.new(-8, -7, -5),
			Neck = Vector3.new(11, 0, 1),
			LeftHip = Vector3.new(59.997, 6.8, -7.921),
			LeftKnee = Vector3.new(-61.165, 0, 0),
			LeftAnkle = Vector3.new(6.814, -5.624, -3.422),
			RightHip = Vector3.new(3.395, -23.499, 18.373),
			RightKnee = Vector3.new(-39.098, 0, 0),
			RightAnkle = Vector3.new(41.827, 5.708, -21.377),
			LeftShoulder = Vector3.new(57.081, -19.69, 10.516),
			LeftElbow = Vector3.new(83.665, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(61.921, 21.674, -12.091),
			RightElbow = Vector3.new(74.094, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Reactor discharge from both arm housings
	{
		Time = 0.45, HoverY = -0.43, LungeZ = 0.32, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.123, 0, 0),
			Root = Vector3.new(-7, 4, 4),
			Waist = Vector3.new(-10, -4, -4),
			Neck = Vector3.new(12, 0, -1),
			LeftHip = Vector3.new(64.106, 4.344, -11.789),
			LeftKnee = Vector3.new(-74.636, 0, 0),
			LeftAnkle = Vector3.new(18.352, -5.687, -0.617),
			RightHip = Vector3.new(-2.701, -23.962, 15.668),
			RightKnee = Vector3.new(-34.299, 0, 0),
			RightAnkle = Vector3.new(44.708, 5.681, -22.756),
			LeftShoulder = Vector3.new(96.645, -60.864, 9.011),
			LeftElbow = Vector3.new(33.555, 0, 0),
			LeftWrist = Vector3.new(-6, 0, 0),
			RightShoulder = Vector3.new(107.093, 57.722, -19.767),
			RightElbow = Vector3.new(22.448, 0, 0),
			RightWrist = Vector3.new(-7, 0, 0),
		}),
	},
	-- Brace the first thruster recoil
	{
		Time = 0.54, HoverY = -0.467, LungeZ = -0.074, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(4, 1, -1),
			Waist = Vector3.new(-12, 0, 1),
			Neck = Vector3.new(8, 0, -2),
			LeftHip = Vector3.new(56.775, 8.739, -13.055),
			LeftKnee = Vector3.new(-57.977, 0, 0),
			LeftAnkle = Vector3.new(-1.917, -5.696, -0.189),
			RightHip = Vector3.new(16.958, -11.211, 21.357),
			RightKnee = Vector3.new(-71.162, 0, 0),
			RightAnkle = Vector3.new(51.623, 5.788, -15.178),
			LeftShoulder = Vector3.new(69.905, -16.834, 13.144),
			LeftElbow = Vector3.new(52.669, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(63.769, 16.721, -9.95),
			RightElbow = Vector3.new(63.728, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Drive back into the stream
	{
		Time = 0.84, HoverY = -0.406, LungeZ = 0.184,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.111, 0, 0),
			Root = Vector3.new(-7, 7, 3),
			Waist = Vector3.new(-6, -6, -4),
			Neck = Vector3.new(10, 0, 0),
			LeftHip = Vector3.new(63.949, 4.886, -7.984),
			LeftKnee = Vector3.new(-65.6, 0, 0),
			LeftAnkle = Vector3.new(9.087, -5.662, -1.826),
			RightHip = Vector3.new(5.185, -24.661, 18.427),
			RightKnee = Vector3.new(-42.648, 0, 0),
			RightAnkle = Vector3.new(45.628, 5.711, -21.206),
			LeftShoulder = Vector3.new(95.228, -59.854, 11.66),
			LeftElbow = Vector3.new(34.924, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(95.837, 60.079, -12.118),
			RightElbow = Vector3.new(31.981, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Servos correct the second recoil
	{
		Time = 1.14, HoverY = -0.418, LungeZ = 0.037,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.061, 0, 0),
			Root = Vector3.new(-3, 3, 2),
			Waist = Vector3.new(-10, -3, -3),
			Neck = Vector3.new(10, 0, 0),
			LeftHip = Vector3.new(62.017, 6.721, -11.822),
			LeftKnee = Vector3.new(-61.178, 0, 0),
			LeftAnkle = Vector3.new(3.101, -5.671, -1.381),
			RightHip = Vector3.new(13.595, -16.735, 19.401),
			RightKnee = Vector3.new(-57.172, 0, 0),
			RightAnkle = Vector3.new(47.807, 5.761, -17.877),
			LeftShoulder = Vector3.new(83.063, -59.814, 1.794),
			LeftElbow = Vector3.new(43.651, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(92.821, 60.525, -10.303),
			RightElbow = Vector3.new(34.825, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Vent the reactor, right housing releases first
	{
		Time = 1.3, HoverY = -0.357, LungeZ = -0.172, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.012, 0, 0),
			Root = Vector3.new(3, -4, -2),
			Waist = Vector3.new(-3, -5, 5),
			Neck = Vector3.new(4, 10, -3),
			LeftHip = Vector3.new(47.797, 15.187, -14.277),
			LeftKnee = Vector3.new(-38.416, 0, 0),
			LeftAnkle = Vector3.new(-10.841, -5.694, -0.275),
			RightHip = Vector3.new(20.402, -6.235, 18.508),
			RightKnee = Vector3.new(-65.787, 0, 0),
			RightAnkle = Vector3.new(43.514, 5.802, -12.419),
			LeftShoulder = Vector3.new(45.83, -12.918, -3.693),
			LeftElbow = Vector3.new(86.52, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(42.749, 15.754, -1.797),
			RightElbow = Vector3.new(67.732, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.03, 0.021, 0, 0, 0, 0.008, 0.007, 0, 0, 0, 0, 0, 0, 0.023, 0.012,
	0, 0, 0, 0.002, 0.01, 0.012, 0.006, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0.017, 0.06, 0.098, 0.109, 0.088, 0.042, 0.013,
	0,
}

return {
	UnitId = "Genos",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		local muzzleFallback = origin + dirXZ * (2.2 * scale)
		local endPos = AAA.GetLineEnd(ctx, origin, dirXZ)
		local function muzzle(): Vector3
			return AAA.GetRigPoint(ctx, "Hands", muzzleFallback) + dirXZ * (0.15 * scale)
		end
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end

		-- Act 1 (0.00 -> 0.42): Genos__TwinNozzleCharge on LeftHand & RightHand!
		AAA.AtCastTime(ctx, scope, 0.15, function()
			local left = AAA.GetRigPoint(ctx, "LeftHand", muzzleFallback)
			local right = AAA.GetRigPoint(ctx, "RightHand", muzzleFallback)
			AAA.SpawnOrbitalCharge(scope, ctx.VFXFolder, left, left, 0.24 * scale, 0.60 * scale, CORE, SOLAR, 0.27, function()
				return AAA.GetRigPoint(ctx, "LeftHand", muzzleFallback)
			end, "Genos__TwinNozzleCharge")
			AAA.SpawnOrbitalCharge(scope, ctx.VFXFolder, right, right, 0.24 * scale, 0.60 * scale, CORE, FIRE, 0.27, function()
				return AAA.GetRigPoint(ctx, "RightHand", muzzleFallback)
			end, "Genos__TwinNozzleCharge")
		end)
		AAA.SpawnSmokeSandwich(scope, ctx.VFXFolder, casterFloor + Vector3.new(0, 0.6, 0), 3.2 * scale, 6, ASH, 0.55)

		-- Act 2 (0.45s): SPIRAL INCINERATION — Genos__IncineratorJet + Genos__TurbineSpiral + Genos__ExhaustCollar!
		AAA.AtCastTime(ctx, scope, 0.45, function()
			local start = muzzle()
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, start, SOLAR, 2.3 * scale, 0.14)
			AAA.SpawnBeamAssembly(
				scope,
				ctx.VFXFolder,
				start,
				endPos,
				0.92 * scale,
				1.95 * scale,
				CORE,
				FIRE,
				ASH,
				2,
				0.88,
				muzzle,
				"Genos__TurbineSpiral",
				"Genos__ExhaustCollar",
				"Genos__IncineratorJet"
			)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 2.4 * scale, 12.5 * scale, SOLAR, ASH, 0.42, "Genos__ExhaustCollar")
			AAA.PlayCameraJuice(ctx, 2, start, FIRE)
		end)

		for idx, hitT in ipairs({ 0.75, 1.05 }) do
			AAA.AtCastTime(ctx, scope, hitT, function()
				local pt = origin + dirXZ * ((14 + idx * 6.5) * scale)
				local ptFloor = Vector3.new(pt.X, floorY, pt.Z)
				AAA.SpawnFloorCrackMesh(scope, ctx.VFXFolder, "Genos__ScorchFissures", ptFloor, 5.2 * scale, flatYaw, ASH, FIRE, 0.85)
				AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Genos__OverheatFins", pt, 2.2 * scale, 6.8 * scale, SOLAR, ASH, 0.42, nil)
				AAA.SpawnImpactCrown(scope, ctx.VFXFolder, pt, 6.2 * scale, CORE, FIRE, 0.30, nil, "Genos__ExhaustCollar")
				AAA.SpawnSmokeSandwich(scope, ctx.VFXFolder, Vector3.new(pt.X, floorY + 1.0, pt.Z), 4.6 * scale, 6, ASH, 0.60)
			end)
		end

		-- Act 3 (1.30s): Incinerator Overheat Detonation — Genos__ScorchFissures + Genos__OverheatFins + Genos__ExhaustCollar!
		AAA.AtCastTime(ctx, scope, 1.30, function()
			AAA.SpawnFloorCrackMesh(scope, ctx.VFXFolder, "Genos__ScorchFissures", targetFloor, 8.8 * scale, flatYaw, ASH, SOLAR, 1.05)
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Genos__OverheatFins", target + Vector3.new(0, 1.2 * scale, 0), 3.0 * scale, 10.2 * scale, CORE, FIRE, 0.52, nil)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 9.8 * scale, CORE, SOLAR, 0.44, nil, "Genos__ExhaustCollar")
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.6 * scale, 15.5 * scale, FIRE, ASH, 0.48, "Genos__ExhaustCollar")
			AAA.SpawnSmokeSandwich(scope, ctx.VFXFolder, targetFloor + Vector3.new(0, 1.4, 0), 6.2 * scale, 10, ASH, 0.85)
			AAA.PlayCameraJuice(ctx, 3, target, FIRE)
		end)
	end,
}
