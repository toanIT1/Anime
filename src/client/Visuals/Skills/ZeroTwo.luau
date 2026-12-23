--!strict
-- ZeroTwo — Partner Dive / Strelizia Lance (1.45s, HitTimings: {0.40, 1.00}, Range: 26, Single)
-- v3 AAA Overhaul: Crimson Partner Link AnimeMagicCircle -> Bespoke 3D Spiral-Fluted AAA_AnimeLance Throw ->
-- Rose-Crimson Impale Detonation + Bespoke Open Cloud SakuraPetal Storm!

local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 1.45
local ROSE = Color3.fromRGB(255, 56, 118)
local PINK = Color3.fromRGB(255, 148, 196)
local CORE = Color3.fromRGB(255, 240, 246)
local INK = Color3.fromRGB(36, 8, 22)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Turn into a narrow lancer’s guard
	{
		Time = 0.15, HoverY = -0.283, LungeZ = -0.037,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.148, 0, 0),
			Root = Vector3.new(-9, -18, -9),
			Waist = Vector3.new(-8, -17, 8),
			Neck = Vector3.new(13, 30, -3),
			LeftHip = Vector3.new(49.66, 26.825, -24.558),
			LeftKnee = Vector3.new(-34.073, 0, 0),
			LeftAnkle = Vector3.new(-4.683, -5.793, 7.522),
			RightHip = Vector3.new(28.55, 7.271, 13.001),
			RightKnee = Vector3.new(-62.641, 0, 0),
			RightAnkle = Vector3.new(42.792, 5.799, -8.607),
			LeftShoulder = Vector3.new(54.082, 15.891, -33.701),
			LeftElbow = Vector3.new(134.189, 0, 0),
			LeftWrist = Vector3.new(-11, 0, 0),
			RightShoulder = Vector3.new(84.788, 48.135, -33.362),
			RightElbow = Vector3.new(42.65, 0, 0),
			RightWrist = Vector3.new(12, 0, 0),
		}),
	},
	-- Spring off the lead foot and draw the lance back
	{
		Time = 0.3, HoverY = 0.59, LungeZ = 0.492,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.086, 0, 0),
			Root = Vector3.new(-11, -23, -11),
			Waist = Vector3.new(1, -15, 10),
			Neck = Vector3.new(7, 33, -2),
			LeftHip = Vector3.new(89.951, 9.783, -40.239),
			LeftKnee = Vector3.new(-108.777, 0, 0),
			LeftAnkle = Vector3.new(43.016, -20.751, 8.071),
			RightHip = Vector3.new(50.883, 21.145, 12.529),
			RightKnee = Vector3.new(-99.747, 0, 0),
			RightAnkle = Vector3.new(68.849, -2.035, -19.868),
			LeftShoulder = Vector3.new(67.101, 6.26, -42.35),
			LeftElbow = Vector3.new(130.494, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(91.306, 59.768, 3.161),
			RightElbow = Vector3.new(64.445, 0, 0),
			RightWrist = Vector3.new(12, 0, 0),
		}),
	},
	-- Partner Dive sets the lance along a forward diagonal
	{
		Time = 0.4, HoverY = 0.971, LungeZ = 1.242, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.025, 0, 0),
			Root = Vector3.new(-21, 8, 9),
			Waist = Vector3.new(-12, 9, -8),
			Neck = Vector3.new(19, -14, -1),
			LeftHip = Vector3.new(84.389, -6.511, -10.036),
			LeftKnee = Vector3.new(-98.588, 0, 0),
			LeftAnkle = Vector3.new(47.13, -6.826, 8.118),
			RightHip = Vector3.new(26.498, -23.831, 29.824),
			RightKnee = Vector3.new(-89.249, 0, 0),
			RightAnkle = Vector3.new(99.295, 6.659, -35.455),
			LeftShoulder = Vector3.new(108.925, -12.231, 30.185),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-11, 0, 0),
			RightShoulder = Vector3.new(99.508, 14.973, 0.191),
			RightElbow = Vector3.new(54.719, 0, 0),
			RightWrist = Vector3.new(-11, 0, 0),
		}),
	},
	-- Drag the trailing leg through the flight path
	{
		Time = 0.57, HoverY = 0.984, LungeZ = 1.611, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.049, 0, 0),
			Root = Vector3.new(-19, 12, 7),
			Waist = Vector3.new(-10, 8, -7),
			Neck = Vector3.new(18, -15, 0),
			LeftHip = Vector3.new(105.014, -3.51, -3.347),
			LeftKnee = Vector3.new(-107.865, 0, 0),
			LeftAnkle = Vector3.new(33.35, -5.764, 4.388),
			RightHip = Vector3.new(40.288, -18.815, 34.143),
			RightKnee = Vector3.new(-98.889, 0, 0),
			RightAnkle = Vector3.new(93.632, 9.677, -30.797),
			LeftShoulder = Vector3.new(74.746, -16.982, 8.743),
			LeftElbow = Vector3.new(55.881, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(75.443, 10.457, 12.802),
			RightElbow = Vector3.new(85.622, 0, 0),
			RightWrist = Vector3.new(-7, 0, 0),
		}),
	},
	-- Raise the hand line and chamber the front knee
	{
		Time = 0.81, HoverY = 0.738, LungeZ = 1.82,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.111, 0, 0),
			Root = Vector3.new(3, -17, -11),
			Waist = Vector3.new(3, -15, 9),
			Neck = Vector3.new(-2, 25, -1),
			LeftHip = Vector3.new(81.231, 13.279, -31.973),
			LeftKnee = Vector3.new(-108.284, 0, 0),
			LeftAnkle = Vector3.new(37.16, -18.582, 5.561),
			RightHip = Vector3.new(31.093, 15.148, 22.075),
			RightKnee = Vector3.new(-86.273, 0, 0),
			RightAnkle = Vector3.new(61.611, 0.899, -17.867),
			LeftShoulder = Vector3.new(37.426, 33.181, -41.051),
			LeftElbow = Vector3.new(142.291, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-18.918, 104.53, 129.54),
			RightElbow = Vector3.new(30.613, 0, 0),
			RightWrist = Vector3.new(16, 0, 0),
		}),
	},
	-- Cross-cut on touchdown
	{
		Time = 1, HoverY = -0.443, LungeZ = 2.152, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.123, 0, 0),
			Root = Vector3.new(-17, 24, 9),
			Waist = Vector3.new(-12, 21, -11),
			Neck = Vector3.new(19, -37, 1),
			LeftHip = Vector3.new(73.765, -7.055, 5.937),
			LeftKnee = Vector3.new(-71.023, 0, 0),
			LeftAnkle = Vector3.new(13.163, -5.718, 1.022),
			RightHip = Vector3.new(3.134, -45.394, 15.751),
			RightKnee = Vector3.new(-33.285, 0, 0),
			RightAnkle = Vector3.new(44.121, 5.61, -25.816),
			LeftShoulder = Vector3.new(92.789, -0.958, 0.552),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-14, 0, 0),
			RightShoulder = Vector3.new(65.53, 53.958, 45.804),
			RightElbow = Vector3.new(69.112, 0, 0),
			RightWrist = Vector3.new(-17, 0, 0),
		}),
	},
	-- Bring the rear step under the shoulders
	{
		Time = 1.22, HoverY = -0.209, LungeZ = 1.131,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.074, 0, 0),
			Root = Vector3.new(-8, 8, 4),
			Waist = Vector3.new(-4, 7, -5),
			Neck = Vector3.new(7, -13, 1),
			LeftHip = Vector3.new(48.393, 4.396, -7.55),
			LeftKnee = Vector3.new(-51.01, 0, 0),
			LeftAnkle = Vector3.new(11.046, -5.701, 0.081),
			RightHip = Vector3.new(18.591, -23.042, 14.516),
			RightKnee = Vector3.new(-39.74, 0, 0),
			RightAnkle = Vector3.new(29.854, 5.801, -12.796),
			LeftShoulder = Vector3.new(21.546, -4.446, -11.25),
			LeftElbow = Vector3.new(91.573, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(16.545, -3.505, 14.339),
			RightElbow = Vector3.new(123.115, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.029, 0.085, 0.044, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0.007, 0.023, 0.019, 0, 0, 0, 0.002, 0.038, 0.066, 0.062, 0.024, 0.006, 0,
}

return {
	UnitId = "ZeroTwo",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local origin, target, dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local targetFloor = Vector3.new(target.X, floorY, target.Z)
		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end

		-- Act 1 (0.00 -> 0.40): Rose-Pink Strelizia Aura + ZeroTwo__PartnerSeal Target Seal!
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 2.8 * scale, 5.8 * scale, PINK, ROSE, 0.92)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 0.30, 0.28, 1.12, CORE, ROSE)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 0.78, 0.24, 1.85, CORE, PINK)
		AAA.AtCastTime(ctx, scope, 0.40, function()
			AAA.SpawnFloorSigilMesh(scope, ctx.VFXFolder, "ZeroTwo__PartnerSeal", targetFloor, 8.2 * scale, CORE, ROSE, 1.05, 0.90)
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, target + Vector3.new(0, 1.5 * scale, 0), ROSE, 3.8, 0.24)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 9.0 * scale, 2.0 * scale, PINK, INK, 0.45)
		end)

		-- Act 2 (0.80 -> 1.00): ZeroTwo__StreliziaLance + ZeroTwo__LanceSlipstream from RightHand!
		AAA.AtCastTime(ctx, scope, 0.80, function()
			local launchPos = AAA.GetRigPoint(ctx, "RightHand", origin + dirXZ * (2.5 * scale) + Vector3.yAxis * (1.8 * scale))
			local impactPt = target + Vector3.new(0, 0.6 * scale, 0)
			AAA.SpawnFlyingWeapon(scope, ctx.VFXFolder, launchPos, impactPt, "Lance", ROSE, PINK, 1.45 * scale, 0.20, 0, "ZeroTwo__StreliziaLance")
			AAA.SpawnStreamMesh(scope, ctx.VFXFolder, "ZeroTwo__LanceSlipstream", launchPos, impactPt, 1.85 * scale, CORE, PINK, 0.34, nil)
			for i = 1, 3 do
				scope.Delay(i * 0.05, function()
					local mp = launchPos:Lerp(target, i * 0.28)
					AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, Vector3.new(mp.X, floorY, mp.Z), 1.4 * scale, 4.8 * scale, PINK, INK, 0.28)
				end)
			end
		end)

		-- Act 3 (1.00s): STRELIZIA IMPALE FINISHER — ZeroTwo__RoseCrosscut + ZeroTwo__ImpaleBurst + ZeroTwo__RosetteFragments!
		AAA.AtCastTime(ctx, scope, 1.00, function()
			AAA.PlayImpactFrame(ctx, "DualPolaritySlash", nil, target)
			local baseCF = CFrame.new(target + Vector3.new(0, 1.2 * scale, 0)) * CFrame.Angles(0, flatYaw, 0)
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, baseCF * CFrame.Angles(0, 0, math.rad(36)), 9.0 * scale, 1.35 * scale, CORE, ROSE, INK, 200, 0.42, "ZeroTwo__RoseCrosscut")
			AAA.SpawnArcSlash(scope, ctx.VFXFolder, baseCF * CFrame.Angles(0, 0, math.rad(-36)), 9.0 * scale, 1.35 * scale, CORE, PINK, INK, 200, 0.42, "ZeroTwo__RoseCrosscut")
			AAA.SpawnImpactCrown(scope, ctx.VFXFolder, target, 9.2 * scale, CORE, ROSE, 0.44, "ZeroTwo__ImpaleBurst")
			AAA.SpawnPetalBurstMesh(scope, ctx.VFXFolder, "ZeroTwo__RosetteFragments", target + Vector3.new(0, 1.8 * scale, 0), 3.0 * scale, 10.2 * scale, CORE, ROSE, 0.65)
			AAA.EmitInkedBurst(scope, ctx.VFXFolder, target + Vector3.yAxis * (1.2 * scale), "Line_18", CORE, ROSE, INK, 3, 3.5 * scale, 12, 0.35, 0.75)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, targetFloor, 2.2 * scale, 14.0 * scale, ROSE, INK, 0.46)
			AAA.PlayCameraJuice(ctx, 2, target, ROSE)
		end)
	end,
}
