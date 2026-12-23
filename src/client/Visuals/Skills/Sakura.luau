--!strict
-- Sakura — Cherry Blossom Impact / SHANNARO! (1.40s, HitTimings: {0.65, 1.00}, Range: 7, CircleAoE)
-- v3 AAA Overhaul: Chakra-Enhanced Fist Charge -> Soaring Kunoichi Leap -> SHANNARO Ground-Shattering
-- AAA_TitanFist + Sculpted AAA_CraterRim -> Byakugou Emerald AnimeMagicCircle Healing Bloom & SakuraPetal Storm!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 1.40
local CHERRY = Color3.fromRGB(255, 118, 176)
local ROSE = Color3.fromRGB(255, 62, 132)
local EMERALD = Color3.fromRGB(64, 244, 168)
local CORE = Color3.fromRGB(255, 242, 248)
local EARTH = Color3.fromRGB(72, 58, 52)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Chamber the right fist with the left hand out
	{
		Time = 0.18, HoverY = -0.32, LungeZ = -0.148,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.123, 0, 0),
			Root = Vector3.new(-10, -18, -7),
			Waist = Vector3.new(-11, -16, 8),
			Neck = Vector3.new(17, 30, -1),
			LeftHip = Vector3.new(57.308, 23.66, -27.457),
			LeftKnee = Vector3.new(-37.61, 0, 0),
			LeftAnkle = Vector3.new(-6.811, -5.78, 5.784),
			RightHip = Vector3.new(35.672, 7.238, 9.949),
			RightKnee = Vector3.new(-66.862, 0, 0),
			RightAnkle = Vector3.new(41.013, 5.798, -8.327),
			LeftShoulder = Vector3.new(67.413, 8.953, -40.641),
			LeftElbow = Vector3.new(132.77, 0, 0),
			LeftWrist = Vector3.new(-18, 0, 0),
			RightShoulder = Vector3.new(8.039, 32.037, 40.812),
			RightElbow = Vector3.new(106.575, 0, 0),
			RightWrist = Vector3.new(-10, 0, 0),
		}),
	},
	-- Spring high and raise the striking hand
	{
		Time = 0.4, HoverY = 1.119, LungeZ = 0.418, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.148, 0, 0),
			Root = Vector3.new(6, -20, -15),
			Waist = Vector3.new(10, -19, 13),
			Neck = Vector3.new(-6, 33, -3),
			LeftHip = Vector3.new(61.505, 16.878, -30.559),
			LeftKnee = Vector3.new(-101.251, 0, 0),
			LeftAnkle = Vector3.new(46.189, -17.485, 15.907),
			RightHip = Vector3.new(27.069, 22.38, 28.455),
			RightKnee = Vector3.new(-102.95, 0, 0),
			RightAnkle = Vector3.new(76.17, -1.121, -21.725),
			LeftShoulder = Vector3.new(-8.214, 125.472, -19.573),
			LeftElbow = Vector3.new(113.983, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(24.932, 114.013, 93.972),
			RightElbow = Vector3.new(17.488, 0, 0),
			RightWrist = Vector3.new(12, 0, 0),
		}),
	},
	-- Fold over the raised fist before falling
	{
		Time = 0.53, HoverY = 1.07, LungeZ = 0.664,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.037, 0, 0),
			Root = Vector3.new(-11, -8, 8),
			Waist = Vector3.new(-6, -9, -2),
			Neck = Vector3.new(-11, 15, 0),
			LeftHip = Vector3.new(84.578, -7.946, -26.381),
			LeftKnee = Vector3.new(-87.641, 0, 0),
			LeftAnkle = Vector3.new(26.846, -13.768, 9.158),
			RightHip = Vector3.new(36.345, -7.887, 7.636),
			RightKnee = Vector3.new(-76.867, 0, 0),
			RightAnkle = Vector3.new(63.466, 5.163, -16.052),
			LeftShoulder = Vector3.new(20.272, 61.482, -79.216),
			LeftElbow = Vector3.new(110.408, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(110.795, 64.776, 22.489),
			RightElbow = Vector3.new(52.285, 0, 0),
			RightWrist = Vector3.new(10, 0, 0),
		}),
	},
	-- Ground strike: knuckle meets the floor before the torso stops
	{
		Time = 0.65, HoverY = -0.885, LungeZ = 1.193, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.184, 0, 0),
			Root = Vector3.new(-36, 13, 12),
			Waist = Vector3.new(-30, 17, -14),
			Neck = Vector3.new(-11, -23, 4),
			LeftHip = Vector3.new(122.392, -0.545, 0.794),
			LeftKnee = Vector3.new(-100.093, 0, 0),
			LeftAnkle = Vector3.new(12.477, -5.664, -1.727),
			RightHip = Vector3.new(53.317, -22.138, 40.572),
			RightKnee = Vector3.new(-86.818, 0, 0),
			RightAnkle = Vector3.new(68.824, 5.349, -33.822),
			LeftShoulder = Vector3.new(48.308, -18.25, -24.232),
			LeftElbow = Vector3.new(111.68, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(70.354, 19.394, 22.207),
			RightElbow = Vector3.new(73.25, 0, 0),
			RightWrist = Vector3.new(-8, 0, 0),
		}),
	},
	-- Let the legs absorb the impact and keep the fist low
	{
		Time = 0.77, HoverY = -0.984, LungeZ = 1.266, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.197, 0, 0),
			Root = Vector3.new(-31, 14, 11),
			Waist = Vector3.new(-29, 14, -14),
			Neck = Vector3.new(-8, -25, 4),
			LeftHip = Vector3.new(122.438, -1, 0.952),
			LeftKnee = Vector3.new(-109.406, 0, 0),
			LeftAnkle = Vector3.new(16.826, -5.672, -1.331),
			RightHip = Vector3.new(45.4, -22.962, 43.057),
			RightKnee = Vector3.new(-88.824, 0, 0),
			RightAnkle = Vector3.new(73.657, 5.182, -37.76),
			LeftShoulder = Vector3.new(49.224, -23.97, -22.17),
			LeftElbow = Vector3.new(100.761, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(60.586, 23.456, 18.613),
			RightElbow = Vector3.new(69.843, 0, 0),
			RightWrist = Vector3.new(-5, 0, 0),
		}),
	},
	-- Peel the right hand off the crater as the ring expands
	{
		Time = 1, HoverY = -0.48, LungeZ = 1.045,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.16, 0, 0),
			Root = Vector3.new(-19, 10, 7),
			Waist = Vector3.new(-12, 8, -7),
			Neck = Vector3.new(12, -15, 1),
			LeftHip = Vector3.new(79.79, 0.171, -5.588),
			LeftKnee = Vector3.new(-76.291, 0, 0),
			LeftAnkle = Vector3.new(15.345, -5.683, -0.828),
			RightHip = Vector3.new(35.981, -21.755, 26.079),
			RightKnee = Vector3.new(-63.069, 0, 0),
			RightAnkle = Vector3.new(46.716, 5.7, -21.823),
			LeftShoulder = Vector3.new(67.256, -16.777, 4.449),
			LeftElbow = Vector3.new(93.885, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(28.243, -5.356, 16.755),
			RightElbow = Vector3.new(117.466, 0, 0),
			RightWrist = Vector3.new(-9, 0, 0),
		}),
	},
	-- Reset behind the lead fist
	{
		Time = 1.2, HoverY = -0.234, LungeZ = 0.504,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.037, 0, 0),
			Root = Vector3.new(-7, 5, 3),
			Waist = Vector3.new(-4, 4, -3),
			Neck = Vector3.new(7, -8, 0),
			LeftHip = Vector3.new(47.386, 5.584, -11.129),
			LeftKnee = Vector3.new(-55.722, 0, 0),
			LeftAnkle = Vector3.new(16.098, -5.743, 2.571),
			RightHip = Vector3.new(29.76, -17.537, 15.722),
			RightKnee = Vector3.new(-50.293, 0, 0),
			RightAnkle = Vector3.new(28.541, 5.803, -10.151),
			LeftShoulder = Vector3.new(33.105, -12.76, -7.282),
			LeftElbow = Vector3.new(112.087, 0, 0),
			LeftWrist = Vector3.new(-8, 0, 0),
			RightShoulder = Vector3.new(6.233, -18.094, 14.464),
			RightElbow = Vector3.new(130.895, 0, 0),
			RightWrist = Vector3.new(-7, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.026, 0.091, 0.089, 0.026, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0.004, 0, 0, 0, 0, 0.038, 0.073, 0.05, 0.014, 0,
}

return {
	UnitId = "Sakura",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, _dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end

		-- Act 1 (0.00 -> 0.46): Blazing Cherry-Pink Chakra Aura + Sakura__FistCompression at RightHand!
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 2.8 * scale, 5.8 * scale, CHERRY, ROSE, 0.56)
		local function fist(): Vector3
			return AAA.GetRigPoint(ctx, "RightHand", origin + Vector3.yAxis * scale)
		end
		AAA.AtCastTime(ctx, scope, 0.14, function()
			local hand = fist()
			AAA.SpawnOrbitalCharge(scope, ctx.VFXFolder, hand, hand, 0.30 * scale, 0.82 * scale, CORE, ROSE, 0.43, fist, "Sakura__FistCompression")
		end)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 0.43, 0.27, 0.84, CORE, CHERRY)

		-- Act 2 (0.48 -> 0.65): SHANNARO Giant Sakura__ChakraFist crashing straight into targetFloor!
		AAA.AtCastTime(ctx, scope, 0.48, function()
			AAA.SpawnTitanFist(
				scope,
				ctx.VFXFolder,
				fist(),
				targetFloor + Vector3.new(0, 1.1 * scale, 0),
				ROSE,
				CHERRY,
				0.68 * scale,
				0.17,
				Enum.Material.Neon,
				"Sakura__ChakraFist"
			)
		end)

		-- Act 3 (0.65s): Sakura__BlossomGroundBreak + Sakura__ImpactFracture + Sakura__PetalFlurry!
		AAA.AtCastTime(ctx, scope, 0.65, function()
			AAA.PlayImpactFrame(ctx, "SolarBlackSmash", nil, target)
			AAA.SpawnCraterSlabs(scope, ctx.VFXFolder, targetFloor, 7.6 * scale, 12, EARTH, ROSE, 0.92, "Sakura__BlossomGroundBreak")
			AAA.SpawnFloorCrackMesh(scope, ctx.VFXFolder, "Sakura__ImpactFracture", targetFloor, 9.2 * scale, flatYaw, EARTH, ROSE, 0.96)
			AAA.SpawnPetalBurstMesh(scope, ctx.VFXFolder, "Sakura__PetalFlurry", targetFloor + Vector3.new(0, 2.2 * scale, 0), 3.4 * scale, 10.6 * scale, CORE, CHERRY, 0.86)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, targetFloor + Vector3.new(0, 1.2 * scale, 0), 10.6 * scale, CORE, ROSE, 0.46)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.4 * scale, 15.5 * scale, CHERRY, EARTH, 0.52)
			AAA.SpawnSakuraPetalStorm(scope, ctx.VFXFolder, targetFloor + Vector3.new(0, 2.4 * scale, 0), 9.2 * scale, 52, CORE, CHERRY, 0.90)
			AAA.PlayCameraJuice(ctx, 3, target, ROSE)
		end)

		-- Act 4 (1.00s): BYAKUGOU EMERALD Sakura__MedicalSeal + Sakura__PetalFlurry!
		AAA.AtCastTime(ctx, scope, 1.00, function()
			AAA.SpawnFloorSigilMesh(scope, ctx.VFXFolder, "Sakura__MedicalSeal", targetFloor, 10.6 * scale, CORE, EMERALD, 0.72, 0.95)
			AAA.SpawnPetalBurstMesh(scope, ctx.VFXFolder, "Sakura__PetalFlurry", targetFloor + Vector3.new(0, 2.6 * scale, 0), 4.0 * scale, 11.4 * scale, CORE, EMERALD, 0.65)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.2 * scale, 14.5 * scale, EMERALD, Color3.fromRGB(16, 56, 38), 0.46)
			AAA.EmitInkedBurst(scope, ctx.VFXFolder, targetFloor + Vector3.new(0, 2.0 * scale, 0), "Star_10", CORE, EMERALD, CHERRY, 16, 2.0 * scale, 18, 0.48, 1.0)
		end)
	end,
}
