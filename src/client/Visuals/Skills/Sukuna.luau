--!strict
-- Sukuna — Malevolent Shrine (3.80s, HitTimings: {0.80, 1.15, 1.50, 1.85, 2.20, 2.55, 3.15}, Range: 13, Domain)
-- v3 AAA Overhaul: Enmaten Domain Hand Sign -> Bespoke 3,764-tri 2-Tier Sculpted AAA_MalevolentShrine Pagoda ->
-- 6 Escalating 3D AAA_SlashCrescent Cleave & Dismantle Waves -> Final World-Splitting Crimson Cross Slash!

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local AAA = require(script.Parent.AAAVFXPrimitives)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

local DUR = 3.80
local DEFAULT_DOMAIN_RADIUS = 20
local CRIMSON = Color3.fromRGB(235, 26, 48)
local HOT_RED = Color3.fromRGB(255, 92, 108)
local CORE = Color3.fromRGB(255, 236, 238)
local OBSIDIAN = Color3.fromRGB(14, 6, 10)

local KF: { VFXToolkit.PoseKeyframe } = {
	{ Time = 0, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
	-- Relax the shoulders as the hands begin the shrine seal
	{
		Time = 0.23, HoverY = -0.135, LungeZ = -0.025,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.049, 0, 0),
			Root = Vector3.new(0, -6, -2),
			Waist = Vector3.new(3, 6, 2),
			Neck = Vector3.new(-6, 0, -3),
			LeftHip = Vector3.new(28.76, 20.269, -10.493),
			LeftKnee = Vector3.new(-36.58, 0, 0),
			LeftAnkle = Vector3.new(9.138, -5.728, 1.61),
			RightHip = Vector3.new(18.913, -8.901, 7.268),
			RightKnee = Vector3.new(-44.669, 0, 0),
			RightAnkle = Vector3.new(26.524, 5.735, -2.056),
			LeftShoulder = Vector3.new(13.703, -20.011, -2.771),
			LeftElbow = Vector3.new(109.59, 0, 0),
			LeftWrist = Vector3.new(13, 0, 0),
			RightShoulder = Vector3.new(11.786, 18.564, 3.61),
			RightElbow = Vector3.new(114.829, 0, 0),
			RightWrist = Vector3.new(-16, 0, 0),
		}),
	},
	-- Press the hand seal into a compact silhouette
	{
		Time = 0.53, HoverY = -0.283, LungeZ = -0.135,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.025, 0, 0),
			Root = Vector3.new(-5, -3, -1),
			Waist = Vector3.new(-5, 3, 1),
			Neck = Vector3.new(-9, 0, -4),
			LeftHip = Vector3.new(46.542, 7.644, -21.424),
			LeftKnee = Vector3.new(-45.413, 0, 0),
			LeftAnkle = Vector3.new(4.319, -5.803, 11.776),
			RightHip = Vector3.new(29.004, -5.298, 21.983),
			RightKnee = Vector3.new(-53.971, 0, 0),
			RightAnkle = Vector3.new(30.748, 5.768, -17.262),
			LeftShoulder = Vector3.new(87.486, -58.393, 12.556),
			LeftElbow = Vector3.new(83.26, 0, 0),
			LeftWrist = Vector3.new(18, 0, 0),
			RightShoulder = Vector3.new(90.591, 59.674, -11.915),
			RightElbow = Vector3.new(80.1, 0, 0),
			RightWrist = Vector3.new(-18, 0, 0),
		}),
	},
	-- Open the shrine with a small rise through the chest
	{
		Time = 0.8, HoverY = -0.209, LungeZ = -0.061, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.012, 0, 0),
			Root = Vector3.new(4, 0, 1),
			Waist = Vector3.new(7, 0, -1),
			Neck = Vector3.new(9, -2, 0),
			LeftHip = Vector3.new(32.296, 6.384, -19.977),
			LeftKnee = Vector3.new(-38.724, 0, 0),
			LeftAnkle = Vector3.new(3.167, -5.803, 11.433),
			RightHip = Vector3.new(9.392, -12.578, 20.031),
			RightKnee = Vector3.new(-38.132, 0, 0),
			RightAnkle = Vector3.new(26.013, 5.764, -17.654),
			LeftShoulder = Vector3.new(79.188, -64.471, 6.411),
			LeftElbow = Vector3.new(75.731, 0, 0),
			LeftWrist = Vector3.new(20, 0, 0),
			RightShoulder = Vector3.new(82.724, 64.531, -8.813),
			RightElbow = Vector3.new(71.408, 0, 0),
			RightWrist = Vector3.new(-20, 0, 0),
		}),
	},
	-- Unseal the right hand into the first Dismantle
	{
		Time = 1.15, HoverY = -0.234, LungeZ = 0.074,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.086, 0, 0),
			Root = Vector3.new(-3, 8, -5),
			Waist = Vector3.new(-4, 13, 4),
			Neck = Vector3.new(7, -18, -1),
			LeftHip = Vector3.new(32.808, 3.443, -12.173),
			LeftKnee = Vector3.new(-31.066, 0, 0),
			LeftAnkle = Vector3.new(1.498, -5.794, 14.26),
			RightHip = Vector3.new(15.674, -20.036, 28.058),
			RightKnee = Vector3.new(-45.054, 0, 0),
			RightAnkle = Vector3.new(36.452, 5.756, -18.308),
			LeftShoulder = Vector3.new(60.018, -31.019, 28.013),
			LeftElbow = Vector3.new(77.054, 0, 0),
			LeftWrist = Vector3.new(7, 0, 0),
			RightShoulder = Vector3.new(68.964, 5.77, 23.502),
			RightElbow = Vector3.new(95.126, 0, 0),
			RightWrist = Vector3.new(-25, 0, 0),
		}),
	},
	-- Draw the first cut back along the reverse diagonal
	{
		Time = 1.5, HoverY = -0.258, LungeZ = 0.184, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(0.037, 0, 0),
			Root = Vector3.new(-9, 13, -1),
			Waist = Vector3.new(-5, 16, 0),
			Neck = Vector3.new(11, -22, 0),
			LeftHip = Vector3.new(43.41, -2.786, -11.329),
			LeftKnee = Vector3.new(-43.431, 0, 0),
			LeftAnkle = Vector3.new(9.329, -5.796, 13.947),
			RightHip = Vector3.new(11.581, -29.336, 25.28),
			RightKnee = Vector3.new(-34.112, 0, 0),
			RightAnkle = Vector3.new(35.307, 5.707, -21.396),
			LeftShoulder = Vector3.new(47.473, -36.665, 17.258),
			LeftElbow = Vector3.new(72.463, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(66.352, 7.504, 12.974),
			RightElbow = Vector3.new(89.944, 0, 0),
			RightWrist = Vector3.new(-12, 0, 0),
		}),
	},
	-- Send a second cut from the off hand
	{
		Time = 1.85, HoverY = -0.307, LungeZ = 0.221, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.111, 0, 0),
			Root = Vector3.new(-8, -12, 5),
			Waist = Vector3.new(-6, -12, -7),
			Neck = Vector3.new(10, 21, 1),
			LeftHip = Vector3.new(61.79, 11.931, -26.375),
			LeftKnee = Vector3.new(-65.899, 0, 0),
			LeftAnkle = Vector3.new(16.349, -5.71, 0.595),
			RightHip = Vector3.new(4.223, -6.448, 11.672),
			RightKnee = Vector3.new(-29.227, 0, 0),
			RightAnkle = Vector3.new(34.196, 5.75, -18.734),
			LeftShoulder = Vector3.new(65.694, -2.499, -18.061),
			LeftElbow = Vector3.new(96.525, 0, 0),
			LeftWrist = Vector3.new(-20, 0, 0),
			RightShoulder = Vector3.new(52.479, 31.836, -13.844),
			RightElbow = Vector3.new(69.155, 0, 0),
			RightWrist = Vector3.new(8, 0, 0),
		}),
	},
	-- Cross the right wrist just ahead of the sternum
	{
		Time = 2.2, HoverY = -0.283, LungeZ = 0.258, Ease = "Through",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.061, 0, 0),
			Root = Vector3.new(-6, 14, 2),
			Waist = Vector3.new(-7, 19, -1),
			Neck = Vector3.new(10, -27, -3),
			LeftHip = Vector3.new(52.233, 1.044, -2.567),
			LeftKnee = Vector3.new(-49.83, 0, 0),
			LeftAnkle = Vector3.new(3.491, -5.708, 0.476),
			RightHip = Vector3.new(-14.3, -35.318, 8.291),
			RightKnee = Vector3.new(-16.527, 0, 0),
			RightAnkle = Vector3.new(35.621, 5.732, -19.969),
			LeftShoulder = Vector3.new(76.994, -28.847, 34.398),
			LeftElbow = Vector3.new(50.049, 0, 0),
			LeftWrist = Vector3.new(-7, 0, 0),
			RightShoulder = Vector3.new(66.85, 56.514, 33.623),
			RightElbow = Vector3.new(83.298, 0, 0),
			RightWrist = Vector3.new(-20, 0, 0),
		}),
	},
	-- Drop both hands and coil for Cleave
	{
		Time = 2.55, HoverY = -0.48, LungeZ = 0.098,
		Pose = VFXToolkit.BuildPoseFromDeg({
			Root = Vector3.new(-10, -16, -6),
			Waist = Vector3.new(-15, -14, 8),
			Neck = Vector3.new(15, 29, -4),
			LeftHip = Vector3.new(54.434, 14.383, -33.162),
			LeftKnee = Vector3.new(-72.278, 0, 0),
			LeftAnkle = Vector3.new(27.482, -5.774, 16.707),
			RightHip = Vector3.new(38.283, 12.579, 22.406),
			RightKnee = Vector3.new(-73.105, 0, 0),
			RightAnkle = Vector3.new(44.228, 5.687, -22.477),
			LeftShoulder = Vector3.new(27.079, 95.717, -18.615),
			LeftElbow = Vector3.new(138.16, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(50.489, 44.48, 14.497),
			RightElbow = Vector3.new(84.507, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	-- Draw both fists across the chest at different heights
	{
		Time = 2.94, HoverY = -0.393, LungeZ = 0.307,
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.049, 0, 0),
			Root = Vector3.new(-8, 7, 3),
			Waist = Vector3.new(-11, 9, -3),
			Neck = Vector3.new(13, -13, 0),
			LeftHip = Vector3.new(62.274, 2.483, -9.787),
			LeftKnee = Vector3.new(-67.953, 0, 0),
			LeftAnkle = Vector3.new(14.033, -5.73, 1.731),
			RightHip = Vector3.new(-4.203, -27.262, 13.112),
			RightKnee = Vector3.new(-31.431, 0, 0),
			RightAnkle = Vector3.new(44.046, 5.726, -20.328),
			LeftShoulder = Vector3.new(137.237, -33.904, 59.296),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(11, 0, 0),
			RightShoulder = Vector3.new(130.36, 64.834, -20.454),
			RightElbow = Vector3.new(57.85, 0, 0),
			RightWrist = Vector3.new(-13, 0, 0),
		}),
	},
	-- Collapse the shrine with a broad crossing release
	{
		Time = 3.15, HoverY = -0.393, LungeZ = 0.787, Ease = "Accelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.148, 0, 0),
			Root = Vector3.new(-15, 5, 6),
			Waist = Vector3.new(-8, 6, -6),
			Neck = Vector3.new(18, -9, -1),
			LeftHip = Vector3.new(69.489, 1.078, -11.975),
			LeftKnee = Vector3.new(-72.376, 0, 0),
			LeftAnkle = Vector3.new(18.412, -5.728, 1.634),
			RightHip = Vector3.new(10.511, -24.228, 17.534),
			RightKnee = Vector3.new(-35.336, 0, 0),
			RightAnkle = Vector3.new(40.224, 5.663, -23.586),
			LeftShoulder = Vector3.new(97.457, -6.512, -45.939),
			LeftElbow = Vector3.new(17.489, 0, 0),
			LeftWrist = Vector3.new(-20, 0, 0),
			RightShoulder = Vector3.new(88.627, -11.538, 69.787),
			RightElbow = Vector3.new(39.637, 0, 0),
			RightWrist = Vector3.new(-23, 0, 0),
		}),
	},
	-- Look through the empty space as the arms fall
	{
		Time = 3.42, HoverY = -0.197, LungeZ = 0.393, Ease = "Decelerate",
		Pose = VFXToolkit.BuildPoseFromDeg({
			RootPos = Vector3.new(-0.074, 0, 0),
			Root = Vector3.new(-4, 3, 3),
			Waist = Vector3.new(0, 3, -4),
			Neck = Vector3.new(0, 0, 0),
			LeftHip = Vector3.new(42.867, 8.773, -10.726),
			LeftKnee = Vector3.new(-51.336, 0, 0),
			LeftAnkle = Vector3.new(13.619, -5.703, 0.211),
			RightHip = Vector3.new(19.859, -16.849, 14.1),
			RightKnee = Vector3.new(-41.812, 0, 0),
			RightAnkle = Vector3.new(26.688, 5.803, -11.739),
			LeftShoulder = Vector3.new(15.958, 16.786, -19.831),
			LeftElbow = Vector3.new(91.109, 0, 0),
			LeftWrist = Vector3.new(0, 0, 0),
			RightShoulder = Vector3.new(-15.212, -22.9, 47.03),
			RightElbow = Vector3.new(108.287, 0, 0),
			RightWrist = Vector3.new(0, 0, 0),
		}),
	},
	{ Time = DUR, Pose = VFXToolkit.NeutralPose(), HoverY = 0, LungeZ = 0 },
}

-- Baked sole correction at 30 Hz, in unscaled studs.
local FLOOR_LIFT = {
	0, 0.018, 0.042, 0.049, 0.037, 0.01, 0, 0, 0, 0, 0, 0.003, 0.003, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.002,
	0.007, 0.01, 0.012, 0.012, 0.01, 0.006, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 0, 0, 0, 0, 0.026, 0.074, 0.104, 0.101, 0.069, 0.028, 0, 0, 0, 0, 0.011,
	0.037, 0.064, 0.079, 0.076, 0.057, 0.029, 0.004, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0.012, 0.015, 0.012, 0.005, 0, 0, 0, 0, 0, 0.004, 0.025, 0.048, 0.064, 0.069, 0.062, 0.048,
	0.028, 0.011, 0,
}

return {
	UnitId = "Sukuna",
	Duration = DUR,
	ComputePose = function(_id: string, elapsed: number, dur: number, rigScale: number): (VFXToolkit.R15SkillPose, number, number)
		return VFXToolkit.EvaluatePoseTimeline(KF, elapsed, dur, rigScale, FLOOR_LIFT)
	end,
	PlayVFX = function(ctx: AAA.SkillContext)
		local _origin, _target, dirXZ, flatYaw, floorY, scale, scope = AAA.ResolveAim(ctx)
		local rawTarget = if typeof(ctx.TargetPos) == "Vector3" then ctx.TargetPos :: Vector3 else ctx.StartPos
		local flatDelta = Vector3.new(rawTarget.X - ctx.StartPos.X, 0, rawTarget.Z - ctx.StartPos.Z)
		if flatDelta.Magnitude <= 0.05 then
			local look = CFrame.Angles(0, ctx.FacingYaw, 0).LookVector
			local flatLook = Vector3.new(look.X, 0, look.Z)
			dirXZ = if flatLook.Magnitude > 1e-4 then flatLook.Unit else Vector3.new(0, 0, -1)
			flatYaw = math.atan2(-dirXZ.X, -dirXZ.Z)
		end

		local unitCfg = GameConfig.Units.Sukuna
		local baseRadius = if unitCfg and unitCfg.Skill and unitCfg.Skill.Radius
			then unitCfg.Skill.Radius
			else DEFAULT_DOMAIN_RADIUS
		local domainR = baseRadius * scale
		local casterFloor = Vector3.new(ctx.StartPos.X, floorY, ctx.StartPos.Z)
		local domainCenter = casterFloor + Vector3.new(0, 2.2 * scale, 0)
		-- Place sculpted 4-part Malevolent Shrine right behind Sukuna at the heart of his 360° AoE domain
		local shrineFloor = casterFloor - dirXZ * (8.5 * scale)

		if ctx.OnPlaySFX then ctx.OnPlaySFX("Skill") end
		AAA.PlayRigTrail(ctx, scope, "RightHand", 1.05, 0.45, 0.44, CORE, CRIMSON)
		AAA.PlayRigTrail(ctx, scope, "LeftHand", 1.69, 0.29, 0.48, CORE, CRIMSON)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 2.03, 0.33, 0.49, CORE, CRIMSON)
		AAA.PlayRigTrail(ctx, scope, "LeftHand", 2.91, 0.43, 0.81, CORE, CRIMSON)
		AAA.PlayRigTrail(ctx, scope, "RightHand", 2.91, 0.43, 0.81, CORE, CRIMSON)

		-- Act 1 (0.00s): 360° Domain Expansion — Floor sigil matches exact R20 AoE perimeter around Sukuna
		AAA.SpawnFloorSigilMesh(scope, ctx.VFXFolder, "Sukuna__DomainFloorSigil", casterFloor, domainR, HOT_RED, CRIMSON, 3.60, 0.28)
		AAA.SpawnEnergyAura(scope, ctx.VFXFolder, casterFloor, 3.4 * scale, 6.4 * scale, HOT_RED, CRIMSON, 1.15)
		AAA.SpawnFlipbookAt(scope, ctx.VFXFolder, casterFloor + Vector3.new(0, 1.8 * scale, 0), "FB_Smoke_Ambience_3", ColorSequence.new(CRIMSON, OBSIDIAN), 9.5 * scale, 1.15, nil, 0.28)
		AAA.AtCastTime(ctx, scope, 0.68, function()
			local seal = AAA.GetRigPoint(ctx, "Hands", casterFloor + Vector3.yAxis * (3.1 * scale))
			AAA.EmitCrossGlint(scope, ctx.VFXFolder, seal, CORE, 1.95 * scale, 0.18)
		end)
		AAA.AtCastTime(ctx, scope, 0.22, function()
			AAA.SpawnMalevolentShrine(scope, ctx.VFXFolder, shrineFloor, flatYaw, scale * 0.98, 3.45, "Sukuna__MalevolentShrine")
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 3.0 * scale, domainR, CRIMSON, OBSIDIAN, 0.72)
		end)

		-- Act 2 (0.80..2.55): 6 Escalating 360° Omnidirectional Dismantle & Cleave Waves across the entire R20 domain
		local slashTilts = {
			CFrame.Angles(0.34, 0.18, 0.40),
			CFrame.Angles(-0.28, -0.35, -0.48),
			CFrame.Angles(0.40, 0.52, -0.26),
			CFrame.Angles(-0.34, -0.44, 0.52),
			CFrame.Angles(0.24, 0.28, -0.42),
			CFrame.Angles(-0.42, -0.22, 0.34),
		}
		local slashFlipbooks = { "FB_Slashes_2", "FB_Slashes_3", "FB_Slashes_7", "FB_Slashes_2", "FB_Slashes_3", "FB_Slashes_7" }
		for idx, hitT in ipairs({ 0.80, 1.15, 1.50, 1.85, 2.20, 2.55 }) do
			AAA.AtCastTime(ctx, scope, hitT, function()
				local baseAng = flatYaw + idx * 0.88
				for k = 0, 2 do
					local ang = baseAng + k * (math.pi * 2 / 3)
					local ringDist = (0.38 + ((k + idx) % 3) * 0.19) * domainR
					local h = (1.7 + ((k + idx) % 3) * 1.15) * scale
					local slashPos = casterFloor + Vector3.new(math.cos(ang) * ringDist, h, math.sin(ang) * ringDist)
					local slashCF = CFrame.new(slashPos) * CFrame.Angles(0, ang + math.pi * 0.5, 0) * slashTilts[((idx + k - 1) % 6) + 1]
					AAA.SpawnArcSlash(scope, ctx.VFXFolder, slashCF, (5.2 + idx * 0.45) * scale, 0.78 * scale, CORE, CRIMSON, OBSIDIAN, 175, 0.30, "Sukuna__DismantleArc")
					local fbName = if (k + idx) % 3 == 0 then "FB_Bursts_3" else slashFlipbooks[((idx + k - 1) % 6) + 1]
					AAA.SpawnFlipbookAt(scope, ctx.VFXFolder, slashPos, fbName, ColorSequence.new(CORE, CRIMSON), (7.6 + idx * 0.55) * scale, 0.34, nil, 0.88)
				end
				for q = 0, 1 do
					local qAng = baseAng + 0.52 + q * math.pi
					local qDist = (0.48 + (idx % 2) * 0.22) * domainR
					local qPos = casterFloor + Vector3.new(math.cos(qAng) * qDist, (2.2 + q * 0.8) * scale, math.sin(qAng) * qDist)
					local qCF = CFrame.new(qPos) * CFrame.Angles(0, qAng, 0) * slashTilts[idx]
					AAA.SpawnBladeClusterMesh(scope, ctx.VFXFolder, "Sukuna__CleaveCross", qCF, 4.2 * scale, 9.2 * scale, 2.8 * scale, CORE, CRIMSON, 0.34)
				end
				AAA.SpawnCutLines(scope, ctx.VFXFolder, domainCenter, 10, domainR * 1.85, if idx % 2 == 0 then CORE else CRIMSON, OBSIDIAN, 0.34)
				if idx % 2 == 0 then
					AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, domainR * 0.22, domainR, HOT_RED, OBSIDIAN, 0.38)
				end
			end)
		end

		-- Act 3 (3.15s): WORLD-CUTTING 360° DOMAIN COLLAPSE FINALE — Full R20 AoE crimson blender + central 3D basalt rupture!
		AAA.AtCastTime(ctx, scope, 3.15, function()
			AAA.PlayImpactFrame(ctx, "OneBitManga", nil, domainCenter)
			for s = 0, 3 do
				local ang = flatYaw + s * (math.pi * 0.5)
				local ringPos = casterFloor + Vector3.new(math.cos(ang) * domainR * 0.45, (2.6 + (s % 2) * 1.1) * scale, math.sin(ang) * domainR * 0.45)
				local tilt = if s % 2 == 0 then math.rad(28) else math.rad(-28)
				local arcCF = CFrame.new(ringPos) * CFrame.Angles(0, ang + math.pi * 0.5, 0) * CFrame.Angles(0, 0, tilt)
				AAA.SpawnArcSlash(scope, ctx.VFXFolder, arcCF, 11.2 * scale, 1.45 * scale, CORE, if s % 2 == 0 then CRIMSON else HOT_RED, OBSIDIAN, 210, 0.52, "Sukuna__DismantleArc")
			end
			for c = 0, 1 do
				local cAng = flatYaw + math.rad(45) + c * math.pi
				local cPos = casterFloor + Vector3.new(math.cos(cAng) * domainR * 0.42, 2.4 * scale, math.sin(cAng) * domainR * 0.42)
				local cCF = CFrame.new(cPos) * CFrame.Angles(0, cAng, math.rad(16))
				AAA.SpawnBladeClusterMesh(scope, ctx.VFXFolder, "Sukuna__CleaveCross", cCF, 5.4 * scale, 11.8 * scale, 3.8 * scale, CORE, OBSIDIAN, 0.48)
			end
			AAA.SpawnFloorCrackMesh(scope, ctx.VFXFolder, "Sukuna__DomainRupture", casterFloor, domainR * 0.44, flatYaw, OBSIDIAN, CRIMSON, 0.95)
			AAA.SpawnFlipbookAt(scope, ctx.VFXFolder, domainCenter + Vector3.new(0, 1.0 * scale, 0), "FB_Slashes_3", ColorSequence.new(CORE, CRIMSON), domainR * 0.90, 0.48, nil, 0.92)
			AAA.SpawnFlipbookAt(scope, ctx.VFXFolder, casterFloor + Vector3.new(0, 0.35 * scale, 0), "FB_Cracks_3", ColorSequence.new(HOT_RED, CRIMSON), domainR * 0.95, 0.65, nil, 0.85)
			for b = 0, 2 do
				local bAng = flatYaw + b * (math.pi * 2 / 3)
				local bPos = casterFloor + Vector3.new(math.cos(bAng) * domainR * 0.62, 2.2 * scale, math.sin(bAng) * domainR * 0.62)
				AAA.SpawnFlipbookAt(scope, ctx.VFXFolder, bPos, "FB_Bursts_3", ColorSequence.new(CORE, HOT_RED), 10.5 * scale, 0.42, nil, 0.88)
			end
			AAA.SpawnCutLines(scope, ctx.VFXFolder, domainCenter, 16, domainR * 2.0, CORE, OBSIDIAN, 0.50)
			AAA.SpawnGroundShockwave(scope, ctx.VFXFolder, casterFloor, 3.5 * scale, domainR * 1.04, CRIMSON, OBSIDIAN, 0.58)
			AAA.PlayCameraJuice(ctx, 3, domainCenter, CRIMSON)
		end)
	end,
}
