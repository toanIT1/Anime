--!strict
-- Muzan — Thornblood Feast (3.00s, HitTimings: {0.50, 0.90, 1.30, 1.70, 2.10, 2.55}, Range: 13, MultiHitBarrage)
-- v3 AAA Overhaul: Predatory Demon King whip choreography + Bespoke 3D Barbed AAA_KaguneWhip lashes ->
-- 5 alternating whip-strikes with 3D AAA_SlashCrescent blood tears -> Converging 4-Whip Execution Finisher!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 3.00
local BLOOD = Color3.fromRGB(220, 18, 44)
local BRIGHT_RED = Color3.fromRGB(255, 74, 96)
local CORE = Color3.fromRGB(255, 224, 228)
local INK = Color3.fromRGB(14, 4, 8)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Step forward without telegraphing the first lash
	{
		Time = 0.23, HoverY = -0.16, LungeZ = 0.172,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.098, 0, 0),
			Root = Vector3.new(-2, -8, 4),
			Waist = Vector3.new(-2, 6, -3),
			Neck = Vector3.new(1, 0, -4),
			LeftHip = Vector3.new(43.602, 16.338, -19.052),
			LeftKnee = Vector3.new(-42.012, 0, 0),
			LeftAnkle = Vector3.new(4.09, -5.699, -0.02),
			RightHip = Vector3.new(-6.909, -10.814, 10.934),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(26.515, 5.774, -16.777),
			LeftShoulder = Vector3.new(-2.938, 2.412, -13.271),
			LeftElbow = Vector3.new(115.99, 0, 0),
			LeftWrist = Vector3.new(-5, 0, 0),
			RightShoulder = Vector3.new(-19.894, -0.787, 39.372),
			RightElbow = Vector3.new(113.029, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Lead a low whip with the palm turned inward
	{
		Time = 0.5, HoverY = -0.307, LungeZ = 0.455, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.184, 0, 0),
			Root = Vector3.new(-10, -19, 7),
			Waist = Vector3.new(-8, -16, -8),
			Neck = Vector3.new(12, 28, 0),
			LeftHip = Vector3.new(60.616, 15.171, -33.184),
			LeftKnee = Vector3.new(-74.126, 0, 0),
			LeftAnkle = Vector3.new(30.45, -5.729, 1.676),
			RightHip = Vector3.new(-2.986, -2.355, 12.143),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(31.844, 5.684, -22.621),
			LeftShoulder = Vector3.new(53.877, 2.705, -20.98),
			LeftElbow = Vector3.new(102.36, 0, 0),
			LeftWrist = Vector3.new(-17, 0, 0),
			RightShoulder = Vector3.new(25.87, 43.333, 37.375),
			RightElbow = Vector3.new(77.754, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Reverse the second lash from the right shoulder
	{
		Time = 0.9, HoverY = -0.258, LungeZ = 0.566, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.16, 0, 0),
			Root = Vector3.new(-8, 22, -7),
			Waist = Vector3.new(-5, 20, 9),
			Neck = Vector3.new(10, -34, -2),
			LeftHip = Vector3.new(39.937, -3.979, 1.006),
			LeftKnee = Vector3.new(-34.663, 0, 0),
			LeftAnkle = Vector3.new(4.17, -5.803, 11.246),
			RightHip = Vector3.new(41.327, -24.419, 35.776),
			RightKnee = Vector3.new(-65.172, 0, 0),
			RightAnkle = Vector3.new(40.453, 5.802, -9.685),
			LeftShoulder = Vector3.new(34.347, -54.589, -30.4),
			LeftElbow = Vector3.new(70.051, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(65.172, -2.796, 27.925),
			RightElbow = Vector3.new(105.549, 0, 0),
			RightWrist = Vector3.new(-22, 0, 0),
		}),
	},
	-- Roll the torso deeper into a low crossing lash
	{
		Time = 1.3, HoverY = -0.48, LungeZ = 0.713, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.172, 0, 0),
			Root = Vector3.new(-19, -22, 9),
			Waist = Vector3.new(-13, -19, -11),
			Neck = Vector3.new(19, 34, 1),
			LeftHip = Vector3.new(76.067, 2.376, -40.722),
			LeftKnee = Vector3.new(-93.121, 0, 0),
			LeftAnkle = Vector3.new(39.846, -5.783, 6.116),
			RightHip = Vector3.new(52.198, 2.38, 1.813),
			RightKnee = Vector3.new(-60.17, 0, 0),
			RightAnkle = Vector3.new(28.412, 5.753, -18.494),
			LeftShoulder = Vector3.new(57.286, 10.13, -33.52),
			LeftElbow = Vector3.new(103.239, 0, 0),
			LeftWrist = Vector3.new(-16, 0, 0),
			RightShoulder = Vector3.new(57.014, 54.634, 30.701),
			RightElbow = Vector3.new(58.817, 0, 0),
			RightWrist = Vector3.new(-12, 0, 0),
		}),
	},
	-- Rise into an overhead lash without stepping
	{
		Time = 1.7, HoverY = -0.295, LungeZ = 0.713, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.135, 0, 0),
			Root = Vector3.new(-5, 10, -7),
			Waist = Vector3.new(7, 19, 8),
			Neck = Vector3.new(12, -22, -1),
			LeftHip = Vector3.new(40.746, 4.011, -7.146),
			LeftKnee = Vector3.new(-45.098, 0, 0),
			LeftAnkle = Vector3.new(9.474, -5.803, 11.292),
			RightHip = Vector3.new(34.339, -15.607, 27.742),
			RightKnee = Vector3.new(-66.894, 0, 0),
			RightAnkle = Vector3.new(41.948, 5.803, -9.833),
			LeftShoulder = Vector3.new(-1.28, -38.402, -47.124),
			LeftElbow = Vector3.new(77.106, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(21.622, 33.747, 105.59),
			RightElbow = Vector3.new(97.023, 0, 0),
			RightWrist = Vector3.new(-19, 0, 0),
		}),
	},
	-- Spread the ribs and send the swarm outward
	{
		Time = 2.1, HoverY = -0.258, LungeZ = 0.701,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.037, 0, 0),
			Root = Vector3.new(0, 2, -2),
			Waist = Vector3.new(13, -4, 3),
			Neck = Vector3.new(11, 1, -2),
			LeftHip = Vector3.new(37.466, 7.884, -14.095),
			LeftKnee = Vector3.new(-51.593, 0, 0),
			LeftAnkle = Vector3.new(14.607, -5.798, 8.429),
			RightHip = Vector3.new(25.076, -11.716, 20.019),
			RightKnee = Vector3.new(-57.175, 0, 0),
			RightAnkle = Vector3.new(33.776, 5.803, -11.419),
			LeftShoulder = Vector3.new(47.869, 11.328, -56.525),
			LeftElbow = Vector3.new(65.412, 0, 0),
			LeftWrist = Vector3.new(-16, 0, 0),
			RightShoulder = Vector3.new(52.663, -0.496, 50.321),
			RightElbow = Vector3.new(56.348, 0, 0),
			RightWrist = Vector3.new(-15, 0, 0),
		}),
	},
	-- Bring the wrists together before the final cross
	{
		Time = 2.38, HoverY = -0.455, LungeZ = 0.553,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.012, 0, 0),
			Root = Vector3.new(-12, 3, 1),
			Waist = Vector3.new(-13, 0, -1),
			Neck = Vector3.new(9, -2, -3),
			LeftHip = Vector3.new(67.245, 1.732, -15.408),
			LeftKnee = Vector3.new(-72.709, 0, 0),
			LeftAnkle = Vector3.new(17.597, -5.79, 7.014),
			RightHip = Vector3.new(51.084, -8.182, 21.686),
			RightKnee = Vector3.new(-76.964, 0, 0),
			RightAnkle = Vector3.new(38.472, 5.802, -12.13),
			LeftShoulder = Vector3.new(151.261, -39.086, 50.647),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(12, 0, 0),
			RightShoulder = Vector3.new(125.507, 45.071, -38.871),
			RightElbow = Vector3.new(32.16, 0, 0),
			RightWrist = Vector3.new(-13, 0, 0),
		}),
	},
	-- Sweep the two finishing lashes on different levels
	{
		Time = 2.55, HoverY = -0.418, LungeZ = 1.021, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.098, 0, 0),
			Root = Vector3.new(-16, 9, 7),
			Waist = Vector3.new(-5, 11, -5),
			Neck = Vector3.new(16, -16, -1),
			LeftHip = Vector3.new(72.091, -2.446, -9.07),
			LeftKnee = Vector3.new(-73.065, 0, 0),
			LeftAnkle = Vector3.new(16.984, -5.746, 2.819),
			RightHip = Vector3.new(28.827, -22.923, 21.869),
			RightKnee = Vector3.new(-55.765, 0, 0),
			RightAnkle = Vector3.new(43.357, 5.727, -20.258),
			LeftShoulder = Vector3.new(98.79, -8.942, -37.733),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-18, 0, 0),
			RightShoulder = Vector3.new(89.993, -30.191, 83.703),
			RightElbow = Vector3.new(39.338, 0, 0),
			RightWrist = Vector3.new(-18, 0, 0),
		}),
	},
	-- Settle into a quiet guard as the lashes disappear
	{
		Time = 2.79, HoverY = -0.221, LungeZ = 0.48, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.049, 0, 0),
			Root = Vector3.new(-6, 5, 2),
			Waist = Vector3.new(-3, 2, -4),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(44.319, 6.762, -10.156),
			LeftKnee = Vector3.new(-53.831, 0, 0),
			LeftAnkle = Vector3.new(16.24, -5.74, 2.382),
			RightHip = Vector3.new(23.442, -18.22, 15.889),
			RightKnee = Vector3.new(-47.128, 0, 0),
			RightAnkle = Vector3.new(30.905, 5.803, -11.259),
			LeftShoulder = Vector3.new(6.673, 9.585, -12.835),
			LeftElbow = Vector3.new(104.433, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-17.875, -16.97, 40.445),
			RightElbow = Vector3.new(127.346, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.02, 0.053, 0.07, 0.056, 0.019, 0, 0, 0, 0, 0.001, 0.008, 0.013, 0.013, 0.006, 0,
	0.002, 0.014, 0.023, 0.029, 0.032, 0.032, 0.037, 0.039, 0.036, 0.026, 0.01, 0, 0.005, 0.02, 0.032, 0.041,
	0.047, 0.05, 0.049, 0.045, 0.037, 0.025, 0.008, 0, 0.001, 0.012, 0.02, 0.026, 0.029, 0.03, 0.028, 0.024,
	0.017, 0.009, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.011, 0.018, 0.006, 0, 0, 0,
	0, 0, 0, 0, 0, 0.003, 0.044, 0.07, 0.045, 0.013, 0,
}

return {
	UnitId = "Muzan",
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

		-- Act 1 (0.00s): Dark Crimson Demon King Muzan__FeastAura + blood mist
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 3.0 * scale, 6.4 * scale, BRIGHT_RED, BLOOD, 2.25, "Muzan__FeastAura")
		AAA.SpawnSmokeSandwich(scope, ctx.VFXFolder, casterFloor + Vector3.new(0, 0.5, 0), 4.2 * scale, 6, Color3.fromRGB(48, 8, 16), 1.40)

		-- Act 2 (0.50..2.10): 5 Alternating Muzan__ThornbloodLash + Muzan__RedCrosscut + Muzan__ThornSpines!
		local whipOffsets = {
			rightXZ * (1.8 * scale) + Vector3.new(0, 1.4 * scale, 0),
			rightXZ * (-1.8 * scale) + Vector3.new(0, 1.4 * scale, 0),
			rightXZ * (1.4 * scale) + Vector3.new(0, 2.8 * scale, 0),
			rightXZ * (-1.4 * scale) + Vector3.new(0, 0.6 * scale, 0),
			rightXZ * (2.0 * scale) + Vector3.new(0, 2.0 * scale, 0),
		}
		for idx, hitT in ipairs({ 0.50, 0.90, 1.30, 1.70, 2.10 }) do
			AAA.AtCastTime(ctx, scope, hitT - 0.08, function()
				local side = if idx % 2 == 1 then -1 else 1
				local rootOffset = Vector3.new(side * 0.54, 0.20 - idx % 3 * 0.24, 0.53) * scale
				local function whipRoot(): Vector3
					return AAA.GetRigPoint(ctx, "UpperTorso", origin + whipOffsets[idx], rootOffset)
				end
				local tip = target + Vector3.new(0, (idx % 3 - 1) * 0.8 * scale, 0)
				AAA.SpawnArticulatedTendril(scope, ctx.VFXFolder, whipRoot(), tip, BLOOD, INK, 0.74 * scale, 0.40, idx * 1.4, whipRoot, "Muzan__ThornbloodLash")
			end)
			AAA.AtCastTime(ctx, scope, hitT, function()
				local slashCF = CFrame.new(target + Vector3.new(0, 0.8 * scale, 0)) * CFrame.Angles(0, flatYaw, math.rad(if idx % 2 == 1 then 36 else -36))
				AAA.SpawnArcSlash(scope, ctx.VFXFolder, slashCF, 6.2 * scale, 0.95 * scale, CORE, BLOOD, INK, 170, 0.34, "Muzan__RedCrosscut")
				if idx % 2 == 0 then
					AAA.SpawnBladeClusterMesh(scope, ctx.VFXFolder, "Muzan__ThornSpines", slashCF, 2.6 * scale, 6.2 * scale, 3.6 * scale, BRIGHT_RED, INK, 0.34)
				end
				AAA.EmitInkedBurst(scope, ctx.VFXFolder, target, "Impact_14", CORE, BRIGHT_RED, INK, 4, 4.8 * scale, 15, 0.28, 0.90)
			end)
		end

		-- Act 3 (2.45 -> 2.55s): THORNBLOOD FINISHER — 4 Converging Muzan__OverheadWhip + Muzan__RedCrosscut + Muzan__ThornSpines + Muzan__BloodImpact!
		AAA.AtCastTime(ctx, scope, 2.45, function()
			for w = 1, 4 do
				local sx = if w % 2 == 1 then 2.2 else -2.2
				local sy = if w <= 2 then 2.6 else 0.6
				local fallback = origin + rightXZ * (sx * scale) + Vector3.yAxis * (sy * scale)
				local offset = Vector3.new(sx * 0.34, sy * 0.15, 0.56) * scale
				local function whipRoot(): Vector3
					return AAA.GetRigPoint(ctx, "UpperTorso", fallback, offset)
				end
				AAA.SpawnArticulatedTendril(scope, ctx.VFXFolder, whipRoot(), target, BRIGHT_RED, INK, 0.88 * scale, 0.49, w * 1.57, whipRoot, "Muzan__OverheadWhip")
			end
		end)
		AAA.AtCastTime(ctx, scope, 2.55, function()
			AAA.PlayImpactFrame(ctx, "HDRBlackout", nil, target)
			local baseCF = CFrame.new(target + Vector3.new(0, 1.2 * scale, 0)) * CFrame.Angles(0, flatYaw, 0)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, baseCF * CFrame.Angles(0, 0, math.rad(38)), 10.5 * scale, 1.55 * scale, CORE, BRIGHT_RED, INK, 210, 0.48, "Muzan__RedCrosscut")
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, baseCF * CFrame.Angles(0, 0, math.rad(-38)), 10.5 * scale, 1.55 * scale, CORE, BLOOD, INK, 210, 0.48, "Muzan__RedCrosscut")
			AAA.SpawnBladeClusterMesh(scope, ctx.VFXFolder, "Muzan__ThornSpines", baseCF, 3.6 * scale, 8.8 * scale, 4.4 * scale, CORE, BLOOD, 0.44)
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "Muzan__BloodImpact", target + Vector3.new(0, 1.6 * scale, 0), 3.2 * scale, 12.0 * scale, BRIGHT_RED, INK, 0.54, nil)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 9.5 * scale, CORE, BLOOD, 0.45)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.5 * scale, 15.0 * scale, BLOOD, INK, 0.52)
			AAA.PlayCameraJuice(ctx, 3, target, BLOOD)
		end)
	end,
}
