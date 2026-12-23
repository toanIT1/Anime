--!strict
-- KanekiKen — Ravenous Bloom (2.15s, HitTimings: {0.55, 1.05, 1.65}, Range: 13, CircleAoE)
-- v3 AAA Overhaul: Iconic Kaneki finger-crack stance -> Serrated 3D Rinkaku AAA_KaguneWhip sweeps ->
-- 6-Tentacle Radial Crimson Spider-Lily Kakuja Bloom erupting around Target!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 2.15
local CRIMSON = Color3.fromRGB(224, 22, 46)
local SCARLET = Color3.fromRGB(255, 76, 98)
local CORE = Color3.fromRGB(255, 228, 232)
local OBSIDIAN = Color3.fromRGB(16, 4, 10)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Hide the eyes behind the right wrist
	{
		Time = 0.2, HoverY = -0.32, LungeZ = -0.086,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.123, 0, 0),
			Root = Vector3.new(-10, -9, -7),
			Waist = Vector3.new(-17, -14, 10),
			Neck = Vector3.new(-17, 19, -5),
			LeftHip = Vector3.new(16.858, 24.798, -16.282),
			LeftKnee = Vector3.new(-43.348, 0, 0),
			LeftAnkle = Vector3.new(36.262, -5.758, 18.139),
			RightHip = Vector3.new(62.87, -2.216, 6.555),
			RightKnee = Vector3.new(-46.316, 0, 0),
			RightAnkle = Vector3.new(-6.331, 5.631, 3.134),
			LeftShoulder = Vector3.new(-24.381, 48.524, -25.05),
			LeftElbow = Vector3.new(120.938, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(99.115, 13.75, -36.013),
			RightElbow = Vector3.new(76.458, 0, 0),
			RightWrist = Vector3.new(20, 0, 0),
		}),
	},
	-- Fold toward the floor to let the kagune rise behind
	{
		Time = 0.39, HoverY = -0.553, LungeZ = -0.074,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.123, 0, 0),
			Root = Vector3.new(-17, -7, -8),
			Waist = Vector3.new(-24, -11, 8),
			Neck = Vector3.new(-7, 15, -3),
			LeftHip = Vector3.new(35.764, 19.187, -22.88),
			LeftKnee = Vector3.new(-69.802, 0, 0),
			LeftAnkle = Vector3.new(50.969, -5.717, 20.853),
			RightHip = Vector3.new(87.111, -0.597, 7.862),
			RightKnee = Vector3.new(-72.258, 0, 0),
			RightAnkle = Vector3.new(2.403, 5.623, 3.476),
			LeftShoulder = Vector3.new(52.714, 61.93, -31.66),
			LeftElbow = Vector3.new(120.855, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(66.407, 19.046, -4.26),
			RightElbow = Vector3.new(90.477, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- First tendril launch opens the shoulders from the crouch
	{
		Time = 0.55, HoverY = -0.381, LungeZ = 0.221, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.049, 0, 0),
			Root = Vector3.new(-10, 12, -3),
			Waist = Vector3.new(1, 17, 6),
			Neck = Vector3.new(12, -23, -3),
			LeftHip = Vector3.new(50.898, -2.842, -11.605),
			LeftKnee = Vector3.new(-57.756, 0, 0),
			LeftAnkle = Vector3.new(16.981, -5.784, 15.659),
			RightHip = Vector3.new(21.011, -23.867, 32.349),
			RightKnee = Vector3.new(-52.961, 0, 0),
			RightAnkle = Vector3.new(46.537, 5.676, -23.019),
			LeftShoulder = Vector3.new(84.51, -15.781, -3.88),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-12, 0, 0),
			RightShoulder = Vector3.new(92.351, -31.707, 110.945),
			RightElbow = Vector3.new(87.284, 0, 0),
			RightWrist = Vector3.new(-19, 0, 0),
		}),
	},
	-- Gather the tendrils by pulling the right arm in
	{
		Time = 0.81, HoverY = -0.467, LungeZ = 0.135,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.172, 0, 0),
			Root = Vector3.new(-10, -23, 10),
			Waist = Vector3.new(-17, -25, -11),
			Neck = Vector3.new(17, 41, -2),
			LeftHip = Vector3.new(62.524, 2.875, -46.342),
			LeftKnee = Vector3.new(-88.199, 0, 0),
			LeftAnkle = Vector3.new(37.894, -5.798, 13.457),
			RightHip = Vector3.new(30.304, 7.714, 10.336),
			RightKnee = Vector3.new(-47.471, 0, 0),
			RightAnkle = Vector3.new(30.003, 5.598, -26.261),
			LeftShoulder = Vector3.new(-48.586, 155.807, 34.998),
			LeftElbow = Vector3.new(109.952, 0, 0),
			LeftWrist = Vector3.new(-10, 0, 0),
			RightShoulder = Vector3.new(113.886, 41.554, -52.177),
			RightElbow = Vector3.new(17.488, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Follow the lash with a low right shoulder
	{
		Time = 1.05, HoverY = -0.541, LungeZ = 0.676, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.16, 0, 0),
			Root = Vector3.new(-20, 23, 10),
			Waist = Vector3.new(-14, 24, -12),
			Neck = Vector3.new(22, -36, 0),
			LeftHip = Vector3.new(83.841, -3.948, 7.251),
			LeftKnee = Vector3.new(-76.359, 0, 0),
			LeftAnkle = Vector3.new(10.787, -5.674, -1.237),
			RightHip = Vector3.new(3.443, -46.036, 17.243),
			RightKnee = Vector3.new(-35.854, 0, 0),
			RightAnkle = Vector3.new(49.179, 5.516, -29.1),
			LeftShoulder = Vector3.new(59.473, -44.554, -12.535),
			LeftElbow = Vector3.new(46.501, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(88.881, 13.086, 34.42),
			RightElbow = Vector3.new(83.018, 0, 0),
			RightWrist = Vector3.new(-18, 0, 0),
		}),
	},
	-- Curl inward as the distant tendrils wind up
	{
		Time = 1.35, HoverY = -0.652, LungeZ = 0.504,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.098, 0, 0),
			Root = Vector3.new(-15, 2, 6),
			Waist = Vector3.new(-17, -2, -6),
			Neck = Vector3.new(-4, 0, -2),
			LeftHip = Vector3.new(87.138, -2.525, -14.741),
			LeftKnee = Vector3.new(-91.988, 0, 0),
			LeftAnkle = Vector3.new(20.166, -5.729, 1.696),
			RightHip = Vector3.new(41.691, -10.618, 23.283),
			RightKnee = Vector3.new(-81.639, 0, 0),
			RightAnkle = Vector3.new(54.616, 5.712, -21.169),
			LeftShoulder = Vector3.new(62.048, -21.221, 2.322),
			LeftElbow = Vector3.new(96.136, 0, 0),
			LeftWrist = Vector3.new(13, 0, 0),
			RightShoulder = Vector3.new(62.275, 22.857, -6.105),
			RightElbow = Vector3.new(90.162, 0, 0),
			RightWrist = Vector3.new(-13, 0, 0),
		}),
	},
	-- Ravenous Bloom unfolds the arms and ribs upward
	{
		Time = 1.65, HoverY = -0.307, LungeZ = 0.553, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.074, 0, 0),
			Root = Vector3.new(-1, 4, 6),
			Waist = Vector3.new(17, -6, -8),
			Neck = Vector3.new(15, 4, 0),
			LeftHip = Vector3.new(51.823, 0.77, -15.767),
			LeftKnee = Vector3.new(-62.283, 0, 0),
			LeftAnkle = Vector3.new(12.193, -5.756, 3.536),
			RightHip = Vector3.new(12.935, -17.98, 15.074),
			RightKnee = Vector3.new(-46.036, 0, 0),
			RightAnkle = Vector3.new(34.033, 5.774, -16.746),
			LeftShoulder = Vector3.new(51.147, 5.962, -59.271),
			LeftElbow = Vector3.new(56.82, 0, 0),
			LeftWrist = Vector3.new(-15, 0, 0),
			RightShoulder = Vector3.new(55.58, 7.325, 65.019),
			RightElbow = Vector3.new(31.833, 0, 0),
			RightWrist = Vector3.new(-18, 0, 0),
		}),
	},
	-- Close the shoulders around the left hand again
	{
		Time = 1.9, HoverY = -0.271, LungeZ = 0.271, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.049, 0, 0),
			Root = Vector3.new(-5, 7, 2),
			Waist = Vector3.new(-8, -10, 2),
			Neck = Vector3.new(-8, 2, -3),
			LeftHip = Vector3.new(40.767, 6.789, -6.96),
			LeftKnee = Vector3.new(-62.693, 0, 0),
			LeftAnkle = Vector3.new(27.424, -5.706, 0.335),
			RightHip = Vector3.new(12.311, -22.796, 11.084),
			RightKnee = Vector3.new(-46.662, 0, 0),
			RightAnkle = Vector3.new(40.221, 5.802, -9.48),
			LeftShoulder = Vector3.new(36.991, -18.42, -7.37),
			LeftElbow = Vector3.new(114.622, 0, 0),
			LeftWrist = Vector3.new(15, 0, 0),
			RightShoulder = Vector3.new(-19.214, 9.57, 29.197),
			RightElbow = Vector3.new(99.362, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.024, 0.082, 0.098, 0.053, 0, 0, 0, 0, 0, 0, 0, 0, 0.049, 0.153, 0.229,
	0.144, 0, 0, 0.009, 0.021, 0.019, 0.005, 0, 0, 0, 0.009, 0.037, 0.067, 0.087, 0.08, 0.032,
	0, 0, 0.031, 0.065, 0.079, 0.064, 0.029, 0, 0, 0, 0, 0, 0, 0, 0.004, 0.005,
	0.003, 0, 0, 0.002, 0.003, 0, 0, 0, 0, 0, 0, 0.022, 0.061, 0.08, 0.065, 0.024,
	0.006, 0,
}

return {
	UnitId = "KanekiKen",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local rightXZ = Vector3.new(-dirXZ.Z, 0, dirXZ.X)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		local function flank(side: number): Vector3
			local offset = Vector3.new(side * (0.51 * scale), -0.31 * scale, 0.56 * scale)
			return AAA.GetRigPoint(ctx, "UpperTorso", origin + rightXZ * (side * 0.8 * scale), offset)
		end
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end

		-- Act 1 (0.00s): Crimson-Obsidian Kakuja AAA_AuraCrown + Finger-Crack glint!
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 3.0 * scale, 6.2 * scale, SCARLET, OBSIDIAN, 1.50)
		AAA.AtCastTime(ctx, scope, 0.32, function()
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, origin + Vector3.new(0, 1.5 * scale, 0), CRIMSON, 3.2, 0.20)
		end)

		-- Act 2 (0.55s): Twin KanekiKen__UkakuKagune Sweeps + KanekiKen__KaguneBarbs + KanekiKen__InkAfterstroke!
		AAA.AtCastTime(ctx, scope, 0.46, function()
			AAA.SpawnArticulatedTendril(scope, ctx.VFXFolder, flank(1), target, CRIMSON, OBSIDIAN, 0.69 * scale, 0.46, 0.4, function() return flank(1) end, "KanekiKen__UkakuKagune")
			AAA.SpawnArticulatedTendril(scope, ctx.VFXFolder, flank(-1), target, SCARLET, OBSIDIAN, 0.64 * scale, 0.47, 2.2, function() return flank(-1) end, "KanekiKen__UkakuKagune")
		end)
		AAA.AtCastTime(ctx, scope, 0.55, function()
			local slashCF = CFrame.new(target + Vector3.new(0, 0.8 * scale, 0)) * CFrame.Angles(0, flatYaw, math.rad(30))
			AAA.SpawnBladeClusterMesh(scope, ctx.VFXFolder, "KanekiKen__KaguneBarbs", CFrame.lookAt(flank(1), target), 2.4 * scale, 5.2 * scale, 4.6 * scale, SCARLET, OBSIDIAN, 0.36)
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "KanekiKen__InkAfterstroke", flank(-1), target, 1.35 * scale, CRIMSON, OBSIDIAN, 0.36, nil)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, slashCF, 7.2 * scale, 1.15 * scale, CORE, CRIMSON, OBSIDIAN, 190, 0.38)
		end)

		-- Act 3 (1.05s): Triple Converging Kagune Strikes (UkakuKagune + RinkakuLash + RavenousBloom)!
		AAA.AtCastTime(ctx, scope, 0.96, function()
			for i = -1, 1 do
				local tip = target + rightXZ * (i * 0.55 * scale)
				local lashKey = if i == 0 then "KanekiKen__RinkakuLash" else "KanekiKen__UkakuKagune"
				AAA.SpawnArticulatedTendril(scope, ctx.VFXFolder, flank(i), tip, CRIMSON, OBSIDIAN, 0.74 * scale, 0.46, i * 1.3 + 1.0, function() return flank(i) end, lashKey)
			end
		end)
		AAA.AtCastTime(ctx, scope, 1.05, function()
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 7.4 * scale, CORE, CRIMSON, 0.36, "KanekiKen__RavenousBloom")
			AAA.SpawnBladeClusterMesh(scope, ctx.VFXFolder, "KanekiKen__KaguneBarbs", CFrame.new(target + Vector3.new(0, 1.0 * scale, 0)) * CFrame.Angles(0, flatYaw, math.rad(-25)), 2.8 * scale, 6.4 * scale, 3.6 * scale, CRIMSON, OBSIDIAN, 0.36)
			AAA.SpawnCutLines(scope, ctx.VFXFolder, target + Vector3.new(0, 1.2 * scale, 0), 10, 18 * scale, SCARLET, OBSIDIAN, 0.36)
		end)

		-- Act 4 (1.65s): RAVENOUS BLOOM — 6 Radial KanekiKen__RinkakuLash + KanekiKen__RavenousBloom + KanekiKen__RedFragments!
		AAA.AtCastTime(ctx, scope, 1.65, function()
			AAA.PlayImpactFrame(ctx, "HDRBlackout", nil, target)
			for i = 1, 6 do
				local ang = (i / 6) * math.pi * 2
				local tip = targetFloor + Vector3.new(math.cos(ang) * 11.5 * scale, 7.5 * scale, math.sin(ang) * 11.5 * scale)
				AAA.SpawnArticulatedTendril(scope, ctx.VFXFolder, targetFloor + Vector3.new(0, 0.6 * scale, 0), tip, if i % 2 == 0 then CRIMSON else SCARLET, OBSIDIAN, 1.35 * scale, 0.62, i * 1.05, nil, "KanekiKen__RinkakuLash")
			end
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "KanekiKen__InkAfterstroke", flank(0), target, 1.85 * scale, SCARLET, OBSIDIAN, 0.42, nil)
			AAA.SpawnShardBurstMesh(scope, ctx.VFXFolder, "KanekiKen__RedFragments", target + Vector3.new(0, 1.6 * scale, 0), 3.0 * scale, 12.2 * scale, SCARLET, OBSIDIAN, 0.56, nil)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 10.2 * scale, CORE, CRIMSON, 0.48, "KanekiKen__RavenousBloom")
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.5 * scale, 15.5 * scale, CRIMSON, OBSIDIAN, 0.52)
			AAA.PlayCameraJuice(ctx, 3, target, CRIMSON)
		end)
	end,
}
