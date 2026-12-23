--!strict
-- Chopper — Monster Point Rally (1.45s, HitTimings: {0.45, 0.95}, Range: 13, CircleAoE)
-- v3 AAA Overhaul: Rumble Ball Amber-Rose Surge -> Monster Point Roar Shockwave ->
-- Giant Overhead Double-Fist AAA_TitanFist Slam + Sculpted AAA_CraterRim + Iconic Drum Island SakuraPetal Snowstorm!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 1.45
local AMBER = Color3.fromRGB(255, 168, 52)
local SAKURA = Color3.fromRGB(255, 146, 198)
local MINT = Color3.fromRGB(110, 255, 198)
local CORE = Color3.fromRGB(255, 246, 232)
local EARTH = Color3.fromRGB(68, 42, 26)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Gather both hooves in front of the chest
	{
		Time = 0.17, HoverY = -0.301, LungeZ = 0,
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(-7, 1, 4),
			Waist = Vector3.new(-9, -3, -4),
			Neck = Vector3.new(9, 2, 0),
			LeftHip = Vector3.new(40.116, -4.07, -32.717),
			LeftKnee = Vector3.new(-35.471, 0, 0),
			LeftAnkle = Vector3.new(0.795, -5.619, 25.47),
			RightHip = Vector3.new(9.927, -16.643, 28.991),
			RightKnee = Vector3.new(-16.08, 0, 0),
			RightAnkle = Vector3.new(14.875, 5.42, -31.928),
			LeftShoulder = Vector3.new(58.648, -30.126, 22.354),
			LeftElbow = Vector3.new(94.463, 0, 0),
			LeftWrist = Vector3.new(-17, 0, 0),
			RightShoulder = Vector3.new(64.191, 28.499, -25.212),
			RightElbow = Vector3.new(89.017, 0, 0),
			RightWrist = Vector3.new(-19, 0, 0),
		}),
	},
	-- Drop the head as Monster Point loads
	{
		Time = 0.32, HoverY = -0.614, LungeZ = -0.105,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.026, 0, 0),
			Root = Vector3.new(-21, -2, 0),
			Waist = Vector3.new(-16, 4, 2),
			Neck = Vector3.new(11, -4, 0),
			LeftHip = Vector3.new(69.578, -13.974, -33.722),
			LeftKnee = Vector3.new(-64.862, 0, 0),
			LeftAnkle = Vector3.new(10.076, -5.464, 30.666),
			RightHip = Vector3.new(48.057, 4.961, 37.81),
			RightKnee = Vector3.new(-66.399, 0, 0),
			RightAnkle = Vector3.new(36.269, 5.255, -36.105),
			LeftShoulder = Vector3.new(52.765, -26.005, 0.118),
			LeftElbow = Vector3.new(92.368, 0, 0),
			LeftWrist = Vector3.new(9, 0, 0),
			RightShoulder = Vector3.new(42.636, 19.972, 5.224),
			RightElbow = Vector3.new(104.914, 0, 0),
			RightWrist = Vector3.new(8, 0, 0),
		}),
	},
	-- Rally roar throws both shoulders back
	{
		Time = 0.45, HoverY = 0.118, LungeZ = 0.131, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.013, 0, 0),
			Root = Vector3.new(9, 4, -3),
			Waist = Vector3.new(18, -4, 3),
			Neck = Vector3.new(16, 0, -2),
			LeftHip = Vector3.new(28.853, -3.888, -24.192),
			LeftKnee = Vector3.new(-44.526, 0, 0),
			LeftAnkle = Vector3.new(7.116, -9.509, 23.825),
			RightHip = Vector3.new(7.868, -12.403, 33.399),
			RightKnee = Vector3.new(-31.985, 0, 0),
			RightAnkle = Vector3.new(20.492, 12.574, -26.874),
			LeftShoulder = Vector3.new(42.948, -0.065, -58.644),
			LeftElbow = Vector3.new(60.205, 0, 0),
			LeftWrist = Vector3.new(-12, 0, 0),
			RightShoulder = Vector3.new(49.98, 14.469, 63.452),
			RightElbow = Vector3.new(46.206, 0, 0),
			RightWrist = Vector3.new(-11, 0, 0),
		}),
	},
	-- Chamber both hooves above the head
	{
		Time = 0.68, HoverY = 0.575, LungeZ = 0.327, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.026, 0, 0),
			Root = Vector3.new(7, -3, -4),
			Waist = Vector3.new(9, 3, 3),
			Neck = Vector3.new(-10, -1, 0),
			LeftHip = Vector3.new(62.645, -15.781, -24.508),
			LeftKnee = Vector3.new(-89.253, 0, 0),
			LeftAnkle = Vector3.new(27.603, -6.515, 29.351),
			RightHip = Vector3.new(26.305, 10.033, 37.495),
			RightKnee = Vector3.new(-79.651, 0, 0),
			RightAnkle = Vector3.new(55.066, 2.815, -34.469),
			LeftShoulder = Vector3.new(26.536, -41.596, -91.686),
			LeftElbow = Vector3.new(77.435, 0, 0),
			LeftWrist = Vector3.new(13, 0, 0),
			RightShoulder = Vector3.new(28.296, 40.569, 95.33),
			RightElbow = Vector3.new(75.575, 0, 0),
			RightWrist = Vector3.new(11, 0, 0),
		}),
	},
	-- Two-hoof slam drives all of the weight downward
	{
		Time = 0.95, HoverY = -0.797, LungeZ = 0.68, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.013, 0, 0),
			Root = Vector3.new(-27, 3, -2),
			Waist = Vector3.new(-25, -3, 1),
			Neck = Vector3.new(-10, 0, 1),
			LeftHip = Vector3.new(81.63, -19.407, -28.765),
			LeftKnee = Vector3.new(-81.312, 0, 0),
			LeftAnkle = Vector3.new(20.064, -5.331, 34.269),
			RightHip = Vector3.new(62.417, 13.952, 43.732),
			RightKnee = Vector3.new(-85.207, 0, 0),
			RightAnkle = Vector3.new(41.921, 5.131, -38.859),
			LeftShoulder = Vector3.new(89.365, -26.273, 12.585),
			LeftElbow = Vector3.new(16.956, 0, 0),
			LeftWrist = Vector3.new(-12, 0, 0),
			RightShoulder = Vector3.new(89.482, 25.335, -11.769),
			RightElbow = Vector3.new(16.956, 0, 0),
			RightWrist = Vector3.new(-13, 0, 0),
		}),
	},
	-- Rebound into the knees, hands still on the strike line
	{
		Time = 1.07, HoverY = -0.706, LungeZ = 0.641, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(-24, 0, 0),
			Waist = Vector3.new(-19, 0, 1),
			Neck = Vector3.new(1, 0, 1),
			LeftHip = Vector3.new(76.537, -17.709, -31.323),
			LeftKnee = Vector3.new(-76.437, 0, 0),
			LeftAnkle = Vector3.new(17.303, -5.43, 31.656),
			RightHip = Vector3.new(59.485, 10.73, 38.483),
			RightKnee = Vector3.new(-77.379, 0, 0),
			RightAnkle = Vector3.new(36.226, 5.241, -36.427),
			LeftShoulder = Vector3.new(68.441, -27.38, 5.536),
			LeftElbow = Vector3.new(43.503, 0, 0),
			LeftWrist = Vector3.new(-10, 0, 0),
			RightShoulder = Vector3.new(68.39, 25.438, -6.071),
			RightElbow = Vector3.new(41.978, 0, 0),
			RightWrist = Vector3.new(-11, 0, 0),
		}),
	},
	-- Set the hooves beside the body as the rally ends
	{
		Time = 1.25, HoverY = -0.235, LungeZ = 0.314,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.026, 0, 0),
			Root = Vector3.new(-6, 2, 1),
			Waist = Vector3.new(-2, -3, 0),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(37.802, 3.863, -21.679),
			LeftKnee = Vector3.new(-53.525, 0, 0),
			LeftAnkle = Vector3.new(22.129, -5.784, 15.639),
			RightHip = Vector3.new(13.071, -16.416, 22.971),
			RightKnee = Vector3.new(-36.349, 0, 0),
			RightAnkle = Vector3.new(31.072, 5.703, -21.663),
			LeftShoulder = Vector3.new(-12.24, 21.419, -10.476),
			LeftElbow = Vector3.new(108.341, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-7.985, -14.478, 10.645),
			RightElbow = Vector3.new(105.188, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.009, 0.004, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0.005, 0.01, 0.002, 0,
}

return {
	UnitId = "Chopper",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, _target, _dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end

		-- Act 1 (0.00 -> 0.44): Rumble Ball (Chopper__RumbleBall) golden-amber surge + Monster Aura!
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 3.2 * scale, 6.8 * scale, AMBER, SAKURA, 0.92)
		local function hooves(): Vector3
			return AAA.GetRigPoint(ctx, "Hands", origin + Vector3.yAxis * (0.5 * scale))
		end
		AAA.AtCastTime(ctx, scope, 0.13, function()
			local start = hooves()
			AAA.SpawnOrbitalCharge(scope, ctx.VFXFolder, start, start, 0.30 * scale, 0.58 * scale, CORE, AMBER, 0.30, hooves, "Chopper__RumbleBall")
		end)
		AAA.PlayRigTrail(ctx, scope, "LeftHand", 0.23, 0.28, 0.55, CORE, AMBER)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 0.23, 0.28, 0.55, CORE, AMBER)

		-- Act 2 (0.45s): Monster Point Roar Shockwave (Chopper__RoarPressure + Chopper__RallySeal)!
		AAA.AtCastTime(ctx, scope, 0.45, function()
			local roarCF = CFrame.new(origin + Vector3.new(0, 1.4 * scale, 0)) * CFrame.Angles(0, flatYaw, 0)
			AAA.SpawnWaveArcMesh(scope, ctx.VFXFolder, "Chopper__RoarPressure", roarCF, 2.2 * scale, 7.4 * scale, 3.8 * scale, CORE, AMBER, 0.38)
			AAA.SpawnFloorSigilMesh(scope, ctx.VFXFolder, "Chopper__RallySeal", casterFloor, 6.8 * scale, CORE, SAKURA, 0.95, 0.85)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, origin + Vector3.new(0, 1.4 * scale, 0), 5.4 * scale, CORE, AMBER, 0.32)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 2.2 * scale, 11.5 * scale, AMBER, EARTH, 0.40)
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, origin + Vector3.new(0, 2.5 * scale, 0), AMBER, 2.1 * scale, 0.20)
		end)

		-- Act 3 (0.26 -> 0.45s): Giant Chopper__MonsterHoof crashing from Hands to casterFloor!
		AAA.AtCastTime(ctx, scope, 0.26, function()
			AAA.SpawnTitanFist(
				scope,
				ctx.VFXFolder,
				hooves(),
				casterFloor + Vector3.new(0, 1.2 * scale, 0),
				AMBER,
				SAKURA,
				0.72 * scale,
				0.19,
				Enum.Material.Neon,
				"Chopper__MonsterHoof"
			)
		end)

		-- Act 4 (0.45s): Chopper__DrumCrater!
		AAA.AtCastTime(ctx, scope, 0.45, function()
			AAA.PlayImpactFrame(ctx, "SolarBlackSmash", nil, origin)
			AAA.SpawnCraterSlabs(scope, ctx.VFXFolder, casterFloor, 6.8 * scale, 10, EARTH, AMBER, 0.95, "Chopper__DrumCrater")
			AAA.PlayCameraJuice(ctx, 2, origin, AMBER)
		end)

		-- Team recovery. CastLayers places the individual pulses on living allies.
		AAA.AtCastTime(ctx, scope, 0.95, function()
			AAA.SpawnFloorSigilMesh(scope, ctx.VFXFolder, "Chopper__RallySeal", casterFloor, 8.8 * scale, CORE, MINT, 0.88, -0.95)
			AAA.SpawnPetalBurstMesh(scope, ctx.VFXFolder, "Chopper__SakuraFlurry", casterFloor + Vector3.new(0, 2.0 * scale, 0), 3.4 * scale, 10.5 * scale, CORE, SAKURA, 0.88)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, origin, 10.2 * scale, CORE, SAKURA, 0.46)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 2.4 * scale, 15.0 * scale, SAKURA, EARTH, 0.52)
			AAA.SpawnSakuraPetalStorm(scope, ctx.VFXFolder, casterFloor + Vector3.new(0, 2.8 * scale, 0), 9.5 * scale, 48, CORE, SAKURA, 0.95)
			AAA.EmitInkedBurst(scope, ctx.VFXFolder, casterFloor + Vector3.new(0, 2.0 * scale, 0), "Star_10", CORE, MINT, SAKURA, 14, 2.0 * scale, 18, 0.55, 1.0)
		end)
	end,
}
