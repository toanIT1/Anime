--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)
local VFXToolkit = require(script.Parent.Parent.VFXToolkit)

export type SkillContext = {
	UnitId: string,
	UnitModel: Model?,
	VFXFolder: Folder,
	ResolveFloorY: ((Vector3) -> number)?,
	StartPos: Vector3,
	FacingYaw: number,
	TargetPos: Vector3?,
	EnemyPositions: { Vector3 }?,
	RigScale: number,
	SoleOffsetY: number,
	HeadTopOffsetY: number,
	IsLocal: boolean?,
	OnPlaySFX: ((string) -> ())?,
}

export type SkillModuleSpec = {
	UnitId: string,
	Duration: number,
	ComputePose: (unitId: string, elapsed: number, dur: number, rigScale: number) -> (VFXToolkit.R15SkillPose, number, number),
	PlayVFX: (ctx: SkillContext) -> (),
}

local MIHAWK_DURATION = 2.80

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function lerpNum(a: number, b: number, alpha: number): number
	return a + (b - a) * clamp01(alpha)
end

local function easeOutCubic(t: number): number
	local inv = 1 - clamp01(t)
	return 1 - inv * inv * inv
end

local function computeEntryExitWeights(elapsed: number, totalDur: number): (number, number)
	local dur = math.max(0.1, totalDur)
	local t = math.clamp(elapsed, 0, dur)
	local entryWin = math.min(0.20, dur * 0.22)
	local entryAlpha = if entryWin > 0.01 and t < entryWin then VFXToolkit.SmootherStep(t / entryWin) else 1
	local exitWin = math.min(0.32, dur * 0.25)
	local exitStart = math.max(entryWin, dur - exitWin)
	local exitAlpha = if t > exitStart and dur > exitStart then VFXToolkit.SmootherStep((t - exitStart) / (dur - exitStart)) else 0
	return entryAlpha, exitAlpha
end

local function finalizePose(
	pose: VFXToolkit.R15SkillPose,
	hoverY: number,
	lungeZ: number,
	elapsed: number,
	dur: number,
	rigScale: number
): (VFXToolkit.R15SkillPose, number, number)
	local scale = math.max(0.25, rigScale)
	local neutral = VFXToolkit.NeutralPose()
	local entryAlpha, exitAlpha = computeEntryExitWeights(elapsed, dur)
	local outPose = pose
	local outHover = hoverY
	local outLunge = lungeZ
	if entryAlpha < 1 then
		outPose = VFXToolkit.LerpPose(neutral, outPose, entryAlpha)
		outHover *= entryAlpha
		outLunge *= entryAlpha
	end
	if exitAlpha > 0 then
		outPose = VFXToolkit.LerpPose(outPose, neutral, exitAlpha)
		outHover *= (1 - exitAlpha)
		outLunge *= (1 - exitAlpha)
	end
	return outPose, outHover * scale, outLunge * scale
end

-- ============================================================================
-- OP_Mihawk: Blue-Black Tornado Slash (Duration = 2.80s)
-- ============================================================================
local function computeMihawkPose(
	_unitId: string,
	elapsed: number,
	dur: number,
	rigScale: number
): (VFXToolkit.R15SkillPose, number, number)
	local safeDur = math.max(0.1, dur)
	local rawT = math.clamp(elapsed, 0, safeDur)
	local t = rawT * (MIHAWK_DURATION / safeDur)

	local poseRaise = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.15, 0),
		Root = Vector3.new(8, -14, 0),
		Waist = Vector3.new(12, -20, 0),
		Neck = Vector3.new(-8, 18, 0),
		RightShoulder = Vector3.new(168, -12, 16),
		RightElbow = Vector3.new(22, 0, 0),
		RightWrist = Vector3.new(18, 0, -10),
		LeftShoulder = Vector3.new(162, 18, -14),
		LeftElbow = Vector3.new(28, 0, 0),
		LeftWrist = Vector3.new(14, 0, 10),
		LeftHip = Vector3.new(24, 6, -8),
		LeftKnee = Vector3.new(-30, 0, 0),
		RightHip = Vector3.new(-18, -8, 8),
		RightKnee = Vector3.new(-20, 0, 0),
	})

	local poseCleave = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.42, 0),
		Root = Vector3.new(-16, 16, 0),
		Waist = Vector3.new(-22, 26, 0),
		Neck = Vector3.new(16, -24, 0),
		RightShoulder = Vector3.new(34, 18, -18),
		RightElbow = Vector3.new(16, 0, 0),
		RightWrist = Vector3.new(-28, 0, 12),
		LeftShoulder = Vector3.new(30, -12, 14),
		LeftElbow = Vector3.new(22, 0, 0),
		LeftHip = Vector3.new(44, 10, -8),
		LeftKnee = Vector3.new(-54, 0, 0),
		RightHip = Vector3.new(-26, -10, 8),
		RightKnee = Vector3.new(-24, 0, 0),
	})

	local poseFollow = VFXToolkit.BuildPoseFromDeg({
		RootPos = Vector3.new(0, -0.18, 0),
		Root = Vector3.new(-4, 24, 0),
		Waist = Vector3.new(-6, 32, 0),
		Neck = Vector3.new(4, -30, 0),
		RightShoulder = Vector3.new(64, 42, -34),
		RightElbow = Vector3.new(14, 0, 0),
		RightWrist = Vector3.new(0, -16, -18),
		LeftShoulder = Vector3.new(24, -14, -22),
		LeftElbow = Vector3.new(48, 0, 0),
		LeftHip = Vector3.new(26, 8, -6),
		LeftKnee = Vector3.new(-30, 0, 0),
		RightHip = Vector3.new(-14, -8, 6),
		RightKnee = Vector3.new(-16, 0, 0),
	})

	local pose: VFXToolkit.R15SkillPose
	local hoverY = 0
	local lungeZ = 0
	if t <= 0.44 then
		local a = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0, 0.44))
		pose = VFXToolkit.LerpPose(VFXToolkit.NeutralPose(), poseRaise, a)
		hoverY = 0.65 * a
		lungeZ = 1.2 * a
	elseif t <= 0.72 then
		local a = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.44, 0.72))
		pose = VFXToolkit.LerpPose(poseRaise, poseCleave, a)
		hoverY = lerpNum(0.65, 0, a)
		lungeZ = lerpNum(1.2, -2.6, a)
	elseif t <= 1.25 then
		local a = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 0.72, 1.15))
		pose = VFXToolkit.LerpPose(poseCleave, poseFollow, a)
		lungeZ = lerpNum(-2.6, -1.8, a)
	else
		local a = VFXToolkit.SmootherStep(VFXToolkit.SubProgress(t, 1.85, MIHAWK_DURATION))
		pose = VFXToolkit.LerpPose(poseFollow, VFXToolkit.NeutralPose(), a)
		lungeZ = lerpNum(-1.8, 0, a)
	end

	return finalizePose(pose, hoverY, lungeZ, rawT, safeDur, rigScale)
end

local function sampleRigOrigin(ctx: SkillContext): (Vector3, Vector3, Vector3)
	local basePos = ctx.StartPos
	local yaw = ctx.FacingYaw
	if ctx.UnitModel and ctx.UnitModel.Parent then
		local rp = ctx.UnitModel:FindFirstChild("HumanoidRootPart") or ctx.UnitModel.PrimaryPart
		if rp and rp:IsA("BasePart") then
			basePos = rp.Position
			local lv = rp.CFrame.LookVector
			if lv.X * lv.X + lv.Z * lv.Z > 0.0004 then
				yaw = math.atan2(-lv.X, -lv.Z)
			end
		end
	end
	local yawCF = CFrame.Angles(0, yaw, 0)
	local rawFwd = yawCF.LookVector
	local flatFwd = Vector3.new(rawFwd.X, 0, rawFwd.Z)
	flatFwd = if flatFwd.Magnitude > 0.01 then flatFwd.Unit else Vector3.new(0, 0, -1)
	local flatRight = Vector3.new(-flatFwd.Z, 0, flatFwd.X)
	return basePos, flatFwd, flatRight
end

local function playMihawkVFX(ctx: SkillContext)
	if not ctx.VFXFolder or not ctx.VFXFolder.Parent then
		return
	end
	if ctx.OnPlaySFX then
		ctx.OnPlaySFX("Skill")
	end

	local folder = Instance.new("Folder")
	folder.Name = "OP_Mihawk_BlueBlackTornadoVFX"
	folder.Parent = ctx.VFXFolder

	local scaleUnit = math.max(0.25, ctx.RigScale or 1)
	local initPos, initFwd, _ = sampleRigOrigin(ctx)

	local rawTarget = ctx.TargetPos
	if not rawTarget and ctx.EnemyPositions and ctx.EnemyPositions[1] then
		rawTarget = ctx.EnemyPositions[1]
	end
	local targetXZ: Vector3
	if rawTarget then
		local delta = Vector3.new(rawTarget.X - initPos.X, 0, rawTarget.Z - initPos.Z)
		if delta.Magnitude < 2.0 then
			targetXZ = initPos + initFwd * (18 * scaleUnit)
		elseif delta.Magnitude > 54 then
			targetXZ = initPos + delta.Unit * 54
		else
			targetXZ = Vector3.new(rawTarget.X, initPos.Y, rawTarget.Z)
		end
	else
		targetXZ = initPos + initFwd * (18 * scaleUnit)
	end
	local targetFloorY = VFXToolkit.ResolveFloorY(targetXZ, ctx.ResolveFloorY)
	local targetGround = Vector3.new(targetXZ.X, targetFloorY, targetXZ.Z)

	local deepAzure = Color3.fromRGB(37, 99, 235) -- #2563EB
	local electricBlue = Color3.fromRGB(96, 165, 250)
	local inkBlack = Color3.fromRGB(8, 4, 12) -- #08040C
	local pureWhite = Color3.new(1, 1, 1)

	local cleaveFired = false
	local vortexSpawned = false
	local vortexCleaned = false
	local whiteBurstFired = false

	-- Inverted-cone vortex handles
	local vortexBaseCone: BasePart? = nil
	local vortexMidCone: BasePart? = nil
	local vortexTopCrown: BasePart? = nil
	local vortexDarkCore: BasePart? = nil
	local groundCrackPlate: Part? = nil
	local groundGlowPlate: Part? = nil
	local helixHolder: Part? = nil

	type HelixSpiral = {
		Nodes: { Attachment },
		Beams: { Beam },
		SegParts: { Part },
		DirSign: number,
		Phase: number,
		IsWhite: boolean,
	}
	local spirals: { HelixSpiral } = {}
	local SPIRAL_NODES = 12

	local startClk = os.clock()
	local conn: RBXScriptConnection? = nil
	local cleaned = false

	local function teardown()
		if cleaned then
			return
		end
		cleaned = true
		if conn and conn.Connected then
			conn:Disconnect()
		end
		conn = nil
		if folder.Parent then
			folder:Destroy()
		end
	end

	task.delay(MIHAWK_DURATION + 0.85, teardown)

	conn = RunService.RenderStepped:Connect(function()
		if cleaned or not folder.Parent then
			teardown()
			return
		end
		local elapsed = os.clock() - startClk
		local curPos, curFwd, _ = sampleRigOrigin(ctx)
		local floorY = VFXToolkit.ResolveFloorY(curPos, ctx.ResolveFloorY)
		local aimFlat = Vector3.new(targetGround.X - curPos.X, 0, targetGround.Z - curPos.Z)
		local aimDir = if aimFlat.Magnitude > 0.05 then aimFlat.Unit else curFwd

		-- ACT 1 (0.46s): Towering Vertical Crescent Cleave (#FFFFFF core, #2563EB azure rim, #08040C ink wake) + Horizontal Shock Ring
		if not cleaveFired and elapsed >= 0.46 then
			cleaveFired = true
			local cleaveOrigin = Vector3.new(curPos.X, math.max(floorY + 3.2 * scaleUnit, curPos.Y + 1.4 * scaleUnit), curPos.Z) + aimDir * (2.2 * scaleUnit)
			local cleaveRange = math.max(20 * scaleUnit, aimFlat.Magnitude + 6 * scaleUnit)

			VFXToolkit.SpawnSlashWave3D(folder, cleaveOrigin, aimDir, {
				WideWave = true,
				Color = deepAzure,
				RimColor = pureWhite,
				Width = 18.5 * scaleUnit,
				Range = cleaveRange,
				RollDeg = 90, -- Towering vertical crescent cleave
				TravelSec = 0.46,
				TextureId = VFXAssets.Textures.Beam_SlashRibbon,
				WithSpaceTear = true,
			})

			-- Crisp horizontal shock ring expanding from the cleave
			local ringPos = Vector3.new(curPos.X, floorY + 0.35 * scaleUnit, curPos.Z) + aimDir * (2.6 * scaleUnit)
			VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_ShockRing",
				Vector3.new(4.2 * scaleUnit, 0.36 * scaleUnit, 4.2 * scaleUnit),
				CFrame.new(ringPos),
				deepAzure,
				Enum.Material.Neon,
				0.06,
				0.42,
				{
					Size = Vector3.new(26 * scaleUnit, 0.16 * scaleUnit, 26 * scaleUnit),
					CFrame = CFrame.new(ringPos) * CFrame.Angles(0, math.rad(75), 0),
					Transparency = 1,
				}
			)
			VFXToolkit.SpawnVFXMesh(
				folder,
				"Mesh_ShockRing",
				Vector3.new(3.0 * scaleUnit, 0.28 * scaleUnit, 3.0 * scaleUnit),
				CFrame.new(ringPos + Vector3.new(0, 0.14 * scaleUnit, 0)),
				pureWhite,
				Enum.Material.Neon,
				0.02,
				0.34,
				{
					Size = Vector3.new(20 * scaleUnit, 0.12 * scaleUnit, 20 * scaleUnit),
					Transparency = 1,
				}
			)
			VFXToolkit.SpawnSakugaHitFlash(folder, cleaveOrigin + aimDir * (2.5 * scaleUnit), deepAzure, 1.85 * scaleUnit)
		end

		-- ACT 2 (0.85-2.20s): Expanding Inverted-Cone 3D Tornado (narrow base, 2.6x wide top) + 4 Counter-Rotating Helical Spirals + Swirling Cracked Ground Decal
		if elapsed >= 0.85 and elapsed <= 2.22 then
			if not vortexSpawned then
				vortexSpawned = true

				-- Black-cracked swirling ground decals under the tornado base
				groundCrackPlate = VFXToolkit.SpawnDecalPlate(
					folder,
					"MihawkBlackCrackedGround",
					VFXAssets.Textures.Ground_CraterCrack,
					targetGround + Vector3.new(0, 0.06, 0),
					24 * scaleUnit,
					inkBlack,
					0.04,
					1.65,
					0
				)
				groundGlowPlate = VFXToolkit.SpawnDecalPlate(
					folder,
					"MihawkAzureSwirlFissure",
					VFXAssets.Textures.Ground_EnergyFissureGlow or VFXAssets.Textures.Ground_CraterCrack,
					targetGround + Vector3.new(0, 0.09, 0),
					22 * scaleUnit,
					deepAzure,
					0.06,
					1.55,
					30
				)

				-- Stacked inverted-cone 3D tornado (narrow base -> 2.6x wide top)
				vortexBaseCone = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_VortexTornado",
					Vector3.new(3.2 * scaleUnit, 9.0 * scaleUnit, 3.2 * scaleUnit),
					CFrame.new(targetGround + Vector3.new(0, 4.5 * scaleUnit, 0)),
					deepAzure,
					Enum.Material.Neon,
					0.12
				)
				vortexMidCone = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_VortexTornado",
					Vector3.new(5.6 * scaleUnit, 11.0 * scaleUnit, 5.6 * scaleUnit),
					CFrame.new(targetGround + Vector3.new(0, 11.5 * scaleUnit, 0)),
					electricBlue,
					Enum.Material.Neon,
					0.16
				)
				vortexTopCrown = VFXToolkit.SpawnVFXMesh(
					folder,
					"Mesh_VortexTornado",
					Vector3.new(8.4 * scaleUnit, 9.5 * scaleUnit, 8.4 * scaleUnit),
					CFrame.new(targetGround + Vector3.new(0, 18.0 * scaleUnit, 0)),
					deepAzure,
					Enum.Material.Neon,
					0.14
				)
				vortexDarkCore = VFXToolkit.MakeSafePart(
					folder,
					"MihawkInvertedInkFunnel",
					Enum.PartType.Cylinder,
					Vector3.new(20 * scaleUnit, 2.1 * scaleUnit, 2.1 * scaleUnit),
					CFrame.new(targetGround + Vector3.new(0, 10 * scaleUnit, 0)) * CFrame.Angles(0, 0, math.pi * 0.5),
					inkBlack,
					Enum.Material.SmoothPlastic,
					0.06
				)

				-- 4 counter-rotating #2563EB & #FFFFFF helical 3D ribbon + Neon bar spirals wrapping the inverted cone
				local holder = VFXToolkit.MakeSafePart(
					folder,
					"MihawkHelixHolder",
					Enum.PartType.Block,
					Vector3.new(0.1, 0.1, 0.1),
					CFrame.identity,
					deepAzure,
					Enum.Material.SmoothPlastic,
					1
				)
				helixHolder = holder
				for hIdx = 1, 4 do
					local isWhite = (hIdx % 2 == 0)
					local dirSign = if isWhite then -1 else 1
					local phase = ((hIdx - 1) / 4) * math.pi * 2
					local nodes: { Attachment } = {}
					local hBeams: { Beam } = {}
					local segParts: { Part } = {}
					for nIdx = 1, SPIRAL_NODES do
						local att = Instance.new("Attachment")
						att.Name = string.format("MihawkSpiral_%d_%d", hIdx, nIdx)
						att.WorldPosition = targetGround
						att.Parent = holder
						table.insert(nodes, att)
					end
					local col = if isWhite then pureWhite else deepAzure
					local colSeq = if isWhite then ColorSequence.new(pureWhite, electricBlue) else ColorSequence.new(deepAzure, inkBlack)
					for sIdx = 1, SPIRAL_NODES - 1 do
						local bm = Instance.new("Beam")
						bm.Attachment0 = nodes[sIdx]
						bm.Attachment1 = nodes[sIdx + 1]
						bm.Texture = VFXAssets.Textures.Beam_EnergySpiral
						bm.TextureMode = Enum.TextureMode.Wrap
						bm.TextureLength = 7
						bm.TextureSpeed = 7.5 * dirSign
						bm.Width0 = (if isWhite then 0.95 else 1.45) * scaleUnit
						bm.Width1 = (if isWhite then 1.35 else 2.15) * scaleUnit
						bm.FaceCamera = true
						bm.Segments = 3
						bm.LightEmission = 0.92
						bm.Brightness = 4.4
						bm.LightInfluence = 0
						bm.Color = colSeq
						bm.Transparency = NumberSequence.new(0.06)
						bm.Parent = holder
						table.insert(hBeams, bm)

						local bar = VFXToolkit.MakeSafePart(
							folder,
							string.format("MihawkHelixBar_%d_%d", hIdx, sIdx),
							Enum.PartType.Block,
							Vector3.new(0.28 * scaleUnit, 0.28 * scaleUnit, 1.0),
							CFrame.new(targetGround),
							col,
							Enum.Material.Neon,
							if isWhite then 0.04 else 0.14
						)
						table.insert(segParts, bar)
					end
					table.insert(spirals, {
						Nodes = nodes,
						Beams = hBeams,
						SegParts = segParts,
						DirSign = dirSign,
						Phase = phase,
						IsWhite = isWhite,
					})
				end

				VFXToolkit.SpawnLightningArcs(folder, targetGround + Vector3.new(0, 1.0, 0), targetGround + Vector3.new(0, 22 * scaleUnit, 0), {
					ArcCount = 3,
					Color = deepAzure,
					CoreColor = pureWhite,
					Width = 1.25 * scaleUnit,
					Jitter = 3.2 * scaleUnit,
					LifeSec = 0.45,
					Segments = 8,
					IsBlackCore = true,
				})
			end

			local age = elapsed - 0.85
			local growU = easeOutCubic(VFXToolkit.SubProgress(elapsed, 0.85, 1.22))
			local fadeU = VFXToolkit.SubProgress(elapsed, 1.98, 2.22)
			local baseR = lerpNum(1.8, 3.8, growU) * scaleUnit
			local topR = baseR * 2.6 -- Narrow at base, 2.6x wide at top
			local totalH = lerpNum(6.0, 24.5, growU) * scaleUnit
			local spin = age * 12.5

			if vortexBaseCone and vortexBaseCone.Parent then
				local bH = totalH * 0.42
				vortexBaseCone.Size = Vector3.new(baseR * 2.0, bH, baseR * 2.0)
				vortexBaseCone.CFrame = CFrame.new(targetGround + Vector3.new(0, bH * 0.5, 0)) * CFrame.Angles(0, spin, 0)
				vortexBaseCone.Transparency = lerpNum(0.12, 1, fadeU)
			end
			if vortexMidCone and vortexMidCone.Parent then
				local mH = totalH * 0.48
				local mDia = lerpNum(baseR, topR, 0.56) * 2.0
				vortexMidCone.Size = Vector3.new(mDia, mH, mDia)
				vortexMidCone.CFrame = CFrame.new(targetGround + Vector3.new(0, totalH * 0.46, 0)) * CFrame.Angles(0, -spin * 1.15, 0)
				vortexMidCone.Transparency = lerpNum(0.16, 1, fadeU)
			end
			if vortexTopCrown and vortexTopCrown.Parent then
				local tH = totalH * 0.42
				vortexTopCrown.Size = Vector3.new(topR * 2.0, tH, topR * 2.0)
				vortexTopCrown.CFrame = CFrame.new(targetGround + Vector3.new(0, totalH * 0.78, 0)) * CFrame.Angles(0, spin * 1.3, 0)
				vortexTopCrown.Transparency = lerpNum(0.14, 1, fadeU)
			end
			if vortexDarkCore and vortexDarkCore.Parent then
				vortexDarkCore.Size = Vector3.new(totalH * 0.96, baseR * 1.15, baseR * 1.15)
				vortexDarkCore.CFrame = CFrame.new(targetGround + Vector3.new(0, totalH * 0.48, 0)) * CFrame.Angles(0, spin * 0.7, math.pi * 0.5)
				vortexDarkCore.Transparency = lerpNum(0.06, 1, fadeU)
			end
			if groundCrackPlate and groundCrackPlate.Parent then
				groundCrackPlate.CFrame = CFrame.new(targetGround + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, age * 2.2, 0)
			end
			if groundGlowPlate and groundGlowPlate.Parent then
				groundGlowPlate.CFrame = CFrame.new(targetGround + Vector3.new(0, 0.09, 0)) * CFrame.Angles(0, -age * 3.4, 0)
			end

			-- Update 4 counter-rotating helical 3D spirals along inverted cone profile (baseR -> 2.6 * baseR)
			for _, sp in ipairs(spirals) do
				local pts: { Vector3 } = table.create(SPIRAL_NODES)
				for nIdx, att in ipairs(sp.Nodes) do
					local frac = (nIdx - 1) / (SPIRAL_NODES - 1)
					local curR = lerpNum(baseR * 0.95, topR * 1.08, frac)
					local ang = sp.Phase + frac * math.pi * 3.6 * sp.DirSign + age * 11.5 * sp.DirSign
					local wPos = targetGround + Vector3.new(math.cos(ang) * curR, frac * totalH + 0.35 * scaleUnit, math.sin(ang) * curR)
					pts[nIdx] = wPos
					if att.Parent then
						att.WorldPosition = wPos
					end
				end
				local barThick = (if sp.IsWhite then 0.24 else 0.36) * scaleUnit
				for sIdx, bar in ipairs(sp.SegParts) do
					if bar.Parent then
						local pA = pts[sIdx]
						local pB = pts[sIdx + 1]
						local sVec = pB - pA
						local sLen = sVec.Magnitude
						if sLen > 0.02 then
							bar.Size = Vector3.new(barThick, barThick, sLen + barThick * 0.4)
							bar.CFrame = CFrame.lookAt((pA + pB) * 0.5, pB)
							bar.Transparency = lerpNum(if sp.IsWhite then 0.04 else 0.14, 1, fadeU)
						end
					end
				end
				for _, bm in ipairs(sp.Beams) do
					if bm.Parent then
						bm.Transparency = NumberSequence.new(lerpNum(0.06, 1, fadeU))
					end
				end
			end
		elseif vortexSpawned and not vortexCleaned then
			vortexCleaned = true
			if vortexBaseCone and vortexBaseCone.Parent then vortexBaseCone.Transparency = 1 end
			if vortexMidCone and vortexMidCone.Parent then vortexMidCone.Transparency = 1 end
			if vortexTopCrown and vortexTopCrown.Parent then vortexTopCrown.Transparency = 1 end
			if vortexDarkCore and vortexDarkCore.Parent then vortexDarkCore.Transparency = 1 end
			for _, sp in ipairs(spirals) do
				for _, bm in ipairs(sp.Beams) do
					if bm.Parent then bm.Enabled = false end
				end
				for _, bar in ipairs(sp.SegParts) do
					if bar.Parent then bar.Transparency = 1 end
				end
			end
			if helixHolder and helixHolder.Parent then
				helixHolder:Destroy()
			end
		end

		-- Climax (2.10s): Crisp White Burst + Sakuga Impact Burst Finale
		if not whiteBurstFired and elapsed >= 2.10 then
			whiteBurstFired = true
			VFXToolkit.SpawnSakugaHitFlash(folder, targetGround + Vector3.new(0, 6.0 * scaleUnit, 0), pureWhite, 2.5 * scaleUnit)
			VFXToolkit.SpawnSakugaImpactBurst(folder, targetGround, 14.5 * scaleUnit, deepAzure, inkBlack)
			local burstSphere = VFXToolkit.MakeSafePart(
				folder,
				"MihawkFinalWhiteBurst",
				Enum.PartType.Ball,
				Vector3.new(5 * scaleUnit, 5 * scaleUnit, 5 * scaleUnit),
				CFrame.new(targetGround + Vector3.new(0, 5.5 * scaleUnit, 0)),
				pureWhite,
				Enum.Material.Neon,
				0.0
			)
			TweenService:Create(burstSphere, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(28 * scaleUnit, 28 * scaleUnit, 28 * scaleUnit),
				Transparency = 1,
			}):Play()
		end
	end)
end

local OP_Mihawk: SkillModuleSpec = {
	UnitId = "OP_Mihawk",
	Duration = MIHAWK_DURATION,
	ComputePose = computeMihawkPose,
	PlayVFX = playMihawkVFX,
}

return OP_Mihawk
