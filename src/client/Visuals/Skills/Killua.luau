--!strict
-- Killua — Thunder Circuit / Godspeed (1.75s, HitTimings: {0.25, 0.50, 0.75, 1.00, 1.35}, Range: 7, MultiHitBarrage)
-- v3 AAA Overhaul: Low assassin predator crouch -> 4 ultra-fast Godspeed zigzag claw blitzes ->
-- Aerial Thunderbolt Sky-Drop + Vertical Electric AAA_HelixColumn Lightning Bolt!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 1.75
local BOLT = Color3.fromRGB(72, 224, 255)
local ELECTRIC = Color3.fromRGB(132, 188, 255)
local CORE = Color3.fromRGB(246, 252, 255)
local INK = Color3.fromRGB(12, 22, 48)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Compress into a runner’s start
	{
		Time = 0.11, HoverY = -0.332, LungeZ = -0.061,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.086, 0, 0),
			Root = Vector3.new(-18, -14, -4),
			Waist = Vector3.new(-13, -17, 6),
			Neck = Vector3.new(23, 26, -3),
			LeftHip = Vector3.new(72.723, 19.617, -24.791),
			LeftKnee = Vector3.new(-52.827, 0, 0),
			LeftAnkle = Vector3.new(2.229, -5.678, -1.076),
			RightHip = Vector3.new(36.898, 2.92, 15.283),
			RightKnee = Vector3.new(-57.639, 0, 0),
			RightAnkle = Vector3.new(39.089, 5.782, -15.916),
			LeftShoulder = Vector3.new(21.154, 33.129, -21.148),
			LeftElbow = Vector3.new(135.329, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-4.244, 28.072, 38.095),
			RightElbow = Vector3.new(102.203, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Flash step: right hand hooks across the front
	{
		Time = 0.25, HoverY = 0.246, LungeZ = 0.996, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.344, 0, 0),
			Root = Vector3.new(-19, 26, 16),
			Waist = Vector3.new(-11, 24, -13),
			Neck = Vector3.new(18, -39, 0),
			LeftHip = Vector3.new(94.865, -16.135, 9.37),
			LeftKnee = Vector3.new(-77.612, 0, 0),
			LeftAnkle = Vector3.new(12.559, 1.527, 9.895),
			RightHip = Vector3.new(21.538, -43.776, 19.943),
			RightKnee = Vector3.new(-62.235, 0, 0),
			RightAnkle = Vector3.new(74.349, 17.005, -26.095),
			LeftShoulder = Vector3.new(48.538, -49.923, -21.636),
			LeftElbow = Vector3.new(82.561, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(90.802, 7.361, 38.532),
			RightElbow = Vector3.new(86.944, 0, 0),
			RightWrist = Vector3.new(-13, 0, 0),
		}),
	},
	-- Skid and switch hips under the next line
	{
		Time = 0.38, HoverY = -0.393, LungeZ = 0.799, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.148, 0, 0),
			Root = Vector3.new(-12, 5, -13),
			Waist = Vector3.new(-6, -12, 9),
			Neck = Vector3.new(14, 6, 4),
			LeftHip = Vector3.new(40.166, 11.233, -9.411),
			LeftKnee = Vector3.new(-52.956, 0, 0),
			LeftAnkle = Vector3.new(23.843, -5.776, 16.538),
			RightHip = Vector3.new(54.222, 4.069, 32.885),
			RightKnee = Vector3.new(-81.966, 0, 0),
			RightAnkle = Vector3.new(40.3, 5.798, -13.487),
			LeftShoulder = Vector3.new(22.353, -5.148, -8.705),
			LeftElbow = Vector3.new(108.854, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-19.96, 1.369, 38.76),
			RightElbow = Vector3.new(112.366, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Second flash travels off the opposite leg
	{
		Time = 0.5, HoverY = 0.234, LungeZ = 1.242, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.393, 0, 0),
			Root = Vector3.new(-16, -28, -11),
			Waist = Vector3.new(-12, -22, 11),
			Neck = Vector3.new(19, 42, 0),
			LeftHip = Vector3.new(43.566, 35.581, -34.595),
			LeftKnee = Vector3.new(-76.82, 0, 0),
			LeftAnkle = Vector3.new(69.643, -19.336, 21.635),
			RightHip = Vector3.new(86.385, 11.401, -9.949),
			RightKnee = Vector3.new(-66.314, 0, 0),
			RightAnkle = Vector3.new(6.485, -2.044, -7.842),
			LeftShoulder = Vector3.new(89.869, -5.905, -51.98),
			LeftElbow = Vector3.new(87.556, 0, 0),
			LeftWrist = Vector3.new(-10, 0, 0),
			RightShoulder = Vector3.new(33.704, 48.237, 28.021),
			RightElbow = Vector3.new(76.597, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Cut low on the right and keep the off hand high
	{
		Time = 0.75, HoverY = -0.504, LungeZ = 1.23,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.271, 0, 0),
			Root = Vector3.new(-21, 23, 14),
			Waist = Vector3.new(-12, 17, -11),
			Neck = Vector3.new(22, -34, 0),
			LeftHip = Vector3.new(83.102, -10.487, 5.456),
			LeftKnee = Vector3.new(-79.266, 0, 0),
			LeftAnkle = Vector3.new(15.913, -5.731, 1.838),
			RightHip = Vector3.new(10.482, -44.627, 21.732),
			RightKnee = Vector3.new(-33.769, 0, 0),
			RightAnkle = Vector3.new(40.212, 5.426, -31.757),
			LeftShoulder = Vector3.new(85.348, -18.501, 18.317),
			LeftElbow = Vector3.new(64.373, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(64.5, -10.707, 33.162),
			RightElbow = Vector3.new(102.775, 0, 0),
			RightWrist = Vector3.new(-12, 0, 0),
		}),
	},
	-- Kick off the low plant into an airborne cross
	{
		Time = 1, HoverY = 0.713, LungeZ = 1.377, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.295, 0, 0),
			Root = Vector3.new(-13, -14, -12),
			Waist = Vector3.new(-9, -6, 10),
			Neck = Vector3.new(16, 17, 3),
			LeftHip = Vector3.new(54.279, 17.455, -29.451),
			LeftKnee = Vector3.new(-105.088, 0, 0),
			LeftAnkle = Vector3.new(77.763, -13.116, 22.186),
			RightHip = Vector3.new(92.355, 13.963, 3.06),
			RightKnee = Vector3.new(-87.753, 0, 0),
			RightAnkle = Vector3.new(20.045, 3.965, -9.042),
			LeftShoulder = Vector3.new(86.643, -10.242, -3.517),
			LeftElbow = Vector3.new(78.985, 0, 0),
			LeftWrist = Vector3.new(-13, 0, 0),
			RightShoulder = Vector3.new(105.953, 11.824, -32.129),
			RightElbow = Vector3.new(17.488, 0, 0),
			RightWrist = Vector3.new(-12, 0, 0),
		}),
	},
	-- Draw the right hand back on the way down
	{
		Time = 1.15, HoverY = 0.209, LungeZ = 1.18, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.111, 0, 0),
			Root = Vector3.new(-7, -13, -6),
			Waist = Vector3.new(-10, -14, 8),
			Neck = Vector3.new(15, 23, 0),
			LeftHip = Vector3.new(60.074, 20.463, -22.951),
			LeftKnee = Vector3.new(-66.833, 0, 0),
			LeftAnkle = Vector3.new(29.238, -16.684, 6.023),
			RightHip = Vector3.new(47.949, 8.424, 14.393),
			RightKnee = Vector3.new(-91.316, 0, 0),
			RightAnkle = Vector3.new(61.673, 3.174, -15.166),
			LeftShoulder = Vector3.new(18.147, 7.211, -15.798),
			LeftElbow = Vector3.new(131.649, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(20.747, 32.531, 37.519),
			RightElbow = Vector3.new(112.486, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Thunder Circuit ends in a cross-body claw
	{
		Time = 1.35, HoverY = -0.418, LungeZ = 1.316, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.234, 0, 0),
			Root = Vector3.new(-16, 25, 9),
			Waist = Vector3.new(-12, 23, -10),
			Neck = Vector3.new(20, -39, 1),
			LeftHip = Vector3.new(71.82, -6.153, 7.609),
			LeftKnee = Vector3.new(-66.612, 0, 0),
			LeftAnkle = Vector3.new(9.327, -5.68, -0.969),
			RightHip = Vector3.new(11.539, -43.946, 23.5),
			RightKnee = Vector3.new(-37.134, 0, 0),
			RightAnkle = Vector3.new(40.778, 5.574, -27.132),
			LeftShoulder = Vector3.new(66.605, -15.401, 11.695),
			LeftElbow = Vector3.new(66.227, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(93.127, 14.782, 25.91),
			RightElbow = Vector3.new(69.597, 0, 0),
			RightWrist = Vector3.new(-16, 0, 0),
		}),
	},
	-- Dig in the toes, then let the speed collapse
	{
		Time = 1.56, HoverY = -0.283, LungeZ = 0.885,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.086, 0, 0),
			Root = Vector3.new(-11, 9, 3),
			Waist = Vector3.new(-6, 7, -4),
			Neck = Vector3.new(10, -15, 0),
			LeftHip = Vector3.new(54.308, 3.952, -6.474),
			LeftKnee = Vector3.new(-60.16, 0, 0),
			LeftAnkle = Vector3.new(17.048, -5.713, 0.771),
			RightHip = Vector3.new(30.648, -21.016, 19.907),
			RightKnee = Vector3.new(-53.745, 0, 0),
			RightAnkle = Vector3.new(35.693, 5.799, -13.08),
			LeftShoulder = Vector3.new(43.46, -16.78, -1.226),
			LeftElbow = Vector3.new(102.398, 0, 0),
			LeftWrist = Vector3.new(-8, 0, 0),
			RightShoulder = Vector3.new(18.734, -11.753, 17.168),
			RightElbow = Vector3.new(115.463, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.047, 0.081, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0.059, 0.101, 0.032, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.02, 0.024, 0.006, 0, 0,
	0.007, 0.059, 0.081, 0.032, 0.006, 0,
}

return {
	UnitId = "Killua",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, _dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end
		AAA.PlayRigTrail(ctx, scope, "RightHand", 0.14, 0.21, 0.38, CORE, BOLT)
		AAA.PlayRigTrail(ctx, scope, "LeftHand", 0.40, 0.23, 0.45, CORE, ELECTRIC)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 0.65, 0.26, 0.42, CORE, BOLT)
		AAA.PlayRigTrail(ctx, scope, "LeftHand", 0.89, 0.24, 0.41, CORE, ELECTRIC)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 1.20, 0.26, 0.61, CORE, BOLT)

		-- Act 1 (0.00s): Killua__CircuitRing floor sigil + Killua__GodspeedArc + Electric Aura!
		AAA.SpawnFloorSigilMesh(scope, ctx.VFXFolder, "Killua__CircuitRing", casterFloor:Lerp(targetFloor, 0.45), 7.6 * scale, CORE, BOLT, 1.55, 1.45)
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 2.8 * scale, 5.8 * scale, CORE, BOLT, 1.15)
		AAA.SpawnLightningMesh(scope, ctx.VFXFolder, "Killua__GodspeedArc", CFrame.new(origin + Vector3.new(0, 1.0 * scale, 0)) * CFrame.Angles(0.22, flatYaw, 0.15), 2.2 * scale, 5.6 * scale, CORE, BOLT, 0.42)
		AAA.SpawnFlipbookAt(scope, ctx.VFXFolder, origin + Vector3.new(0, 1.0 * scale, 0), "FB_Lightning_2", ColorSequence.new(CORE, BOLT), 8.5 * scale, 1.05, nil, 0.96)

		-- Act 2 (0.25..1.00): 4 Rapid Zigzag Killua__ThunderClaw + Killua__StepAfterimage + Killua__GodspeedArc!
		local tilts = { 34, -34, 52, -48 }
		for idx, hitT in ipairs({ 0.25, 0.50, 0.75, 1.00 }) do
			AAA.AtCastTime(ctx, scope, hitT, function()
				local limb: AAA.Emitter = if idx % 2 == 1 then "RightHand" else "LeftHand"
				local spark = AAA.GetRigPoint(ctx, limb, origin)
				local slashCF = CFrame.new(target + Vector3.new(0, (0.6 + (idx % 2) * 0.9) * scale, 0)) * CFrame.Angles(0, flatYaw, math.rad(tilts[idx]))
				AAA.SpawnArcSlash(scope, ctx.VFXFolder, slashCF, 6.4 * scale, 0.85 * scale, CORE, BOLT, INK, 175, 0.28, "Killua__ThunderClaw")
				AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "Killua__StepAfterimage", spark, target + Vector3.new(0, 0.8 * scale, 0), 1.35 * scale, CORE, ELECTRIC, 0.24, nil)
				AAA.SpawnLightningMesh(scope, ctx.VFXFolder, "Killua__GodspeedArc", slashCF, 1.8 * scale, 5.2 * scale, CORE, ELECTRIC, 0.26)
				AAA.SpawnCutLines(scope, ctx.VFXFolder, target + Vector3.new(0, 1.2 * scale, 0), 6, 14 * scale, CORE, ELECTRIC, 0.26)
				AAA.EmitCrossGlint(scope, ctx.VFXFolder, spark, BOLT, 1.65 * scale, 0.12)
			end)
		end

		-- Act 3 (1.35s): THUNDERBOLT FINISHER — Killua__BoltSpiral + Killua__FinalDischarge + Killua__GodspeedArc!
		AAA.AtCastTime(ctx, scope, 1.35, function()
			AAA.PlayImpactFrame(ctx, "ComplementaryFlip", nil, target)
			AAA.SpawnHelixColumn(scope, ctx.VFXFolder, targetFloor, 3.8 * scale, 22.0 * scale, CORE, BOLT, 0.52, "Killua__BoltSpiral")
			AAA.SpawnLightningMesh(scope, ctx.VFXFolder, "Killua__GodspeedArc", CFrame.new(target + Vector3.new(0, 1.8 * scale, 0)) * CFrame.Angles(0.32, flatYaw, -0.25), 3.4 * scale, 11.2 * scale, CORE, BOLT, 0.44)
			AAA.SpawnFlipbookAt(scope, ctx.VFXFolder, target + Vector3.new(0, 4.5 * scale, 0), "FB_Lightning_7", ColorSequence.new(CORE, BOLT), 14.5 * scale, 0.52, nil, 0.96)
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 8.8 * scale, CORE, BOLT, 0.42, "Killua__FinalDischarge")
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.2 * scale, 14.0 * scale, BOLT, INK, 0.48)
			AAA.PlayCameraJuice(ctx, 3, target, BOLT)
		end)
	end,
}
