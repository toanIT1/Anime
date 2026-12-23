--!strict
-- Client VFX Renderer, TRUE HOLLOW Expanding Boss Shockwave Ring, Bandit Mage/Cleanse VFX,
-- Live R15 UnitCombatMotion + R6 Motor6D Combat Animator, Sunset Lighting & Interactive Controls.
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ProtoConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PrototypeCh1"):WaitForChild("ProtoConfig"))
local UnitCombatMotion: any = nil
pcall(function() UnitCombatMotion = require(script.Parent.Parent:WaitForChild("Visuals"):WaitForChild("UnitCombatMotion")) end)
local Roster26Skills: any = nil
pcall(function()
	local visuals = script.Parent.Parent:WaitForChild("Visuals")
	local skills = visuals:WaitForChild("Skills")
	Roster26Skills = require(skills:WaitForChild("Roster26Skills"))
end)

local ProtoEventsClient = {}

export type ClientCallbacks = {
	MoveUnitToCell: (unitUid: string, col: number, row: number) -> (),
	DeployBagUnit: ((unitGuid: string, col: number, row: number) -> ())?,
	PlaceBarricade: ((col: number, row: number) -> ())?,
	RemoveBarricade: ((col: number, row: number) -> ())?,
	CastHotbarDrop: (slotIndex: number, col: number, row: number) -> (),
	TransferEnergyTether: (sourceUid: string, targetUid: string) -> (),
	PlaceTargetFlag: (enemyUid: string) -> (),
	SubmitKeyQTEResult: (qteId: string, success: boolean) -> (),
	ClickEvolutionTarget: (unitUid: string) -> (),
	ReportShockwaveDodge: () -> (),
	OnShowLocalBanner: (text: string, style: string) -> (),
	OnSelectionChanged: ((unitUid: string?) -> ())?,
	OnBagPlacementChanged: ((bagUnit: ProtoConfig.BagUnitEntry?) -> ())?,
	OnBarricadeModeChanged: ((armed: boolean) -> ())?,
	OnFlagModeChanged: ((armed: boolean) -> ())?,
	OnAimingSlotChanged: ((slotIndex: number?) -> ())?,
	OnQTEProgress: ((stepIndex: number, wrongFlash: boolean) -> ())?,
	OnQTEClosed: (() -> ())?,
}

local callbacks: ClientCallbacks
local latestState: { [string]: any }? = nil
local selectedAllyUid: string? = nil; local draggingAllyUid: string? = nil; local flagModeArmed = false
local placingBagUnit: ProtoConfig.BagUnitEntry? = nil
local barricadeModeArmed = false
local liveTetherBeamPart: Part? = nil; local cachedHotbarIds: { string } = {}; local aimingSlot: number? = nil
local aimAreaPart: Part? = nil; local hoverPart: Part? = nil
local activeQTE: { Id: string, Keys: { string }, Step: number, Deadline: number }? = nil
local activeStatusVFX: { [string]: { [string]: Instance } } = {}

-- ============================================================================
-- 1. UNIVERSAL LIVE R15 (UnitCombatMotion) + R6 Motor6D + FALLBACK ANIMATOR
-- ============================================================================
type JointHandle = { Motor: Motor6D?, OrigC0: CFrame, AnimConstraint: AnimationConstraint? }
type RigAnimEntry = {
	IsR15: boolean, Joints: { [string]: JointHandle }, JointCount: number, CreatedAt: number, SmoothedOffsets: { [string]: CFrame },
	LastAttackNonce: number, LocalAttackStart: number, LocalAttackKind: string, ComboStep: number,
	LastHitNonce: number, LocalHitStart: number, StridePhase: number, LastRootPos: Vector3?,
	SmoothedSpeed: number, Seed: number, HitFlashUntil: number, Highlight: Highlight?,
}
local rigAnimCache: { [Model]: RigAnimEntry } = {}

local JOINT_ALIASES: { [string]: string } = {
	["Right Shoulder"] = "RightShoulder",
	["Left Shoulder"] = "LeftShoulder",
	["RootJoint"] = "Root",
	["Right Hip"] = "RightHip",
	["Left Hip"] = "LeftHip",
}

local function scanRigJoints(model: Model, entry: RigAnimEntry)
	local count = 0
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") then
			local normName = JOINT_ALIASES[d.Name] or d.Name
			if not entry.Joints[normName] then
				entry.Joints[normName] = { Motor = d, OrigC0 = d.C0, AnimConstraint = nil }
			end
			if normName ~= d.Name and not entry.Joints[d.Name] then
				entry.Joints[d.Name] = entry.Joints[normName]
			end
			count += 1
			if normName == "Waist" or normName == "LeftElbow" or normName == "RightUpperArm" then entry.IsR15 = true end
		elseif d:IsA("AnimationConstraint") then
			d.IsKinematic = true; d.Enabled = true
			local normName = JOINT_ALIASES[d.Name] or d.Name
			if not entry.Joints[normName] then
				entry.Joints[normName] = { Motor = nil, OrigC0 = CFrame.identity, AnimConstraint = d }
			end
			count += 1
			entry.IsR15 = true
		end
	end
	entry.JointCount = count
end

local function getRigAnimEntry(model: Model, now: number): RigAnimEntry
	local entry = rigAnimCache[model]
	if entry then
		if entry.JointCount == 0 or (now - entry.CreatedAt < 1.5 and entry.JointCount < 5) then
			scanRigJoints(model, entry)
		end
		return entry
	end
	local hrp = model.PrimaryPart
	entry = {
		IsR15 = false, Joints = {}, JointCount = 0, CreatedAt = now, SmoothedOffsets = {},
		LastAttackNonce = tonumber(model:GetAttribute("AttackNonce")) or 0, LocalAttackStart = -10, LocalAttackKind = "Attack", ComboStep = 1,
		LastHitNonce = tonumber(model:GetAttribute("HitNonce")) or 0, LocalHitStart = -10,
		StridePhase = 0, LastRootPos = if hrp then hrp.Position else nil, SmoothedSpeed = 0, Seed = math.random() * 6.28, HitFlashUntil = 0, Highlight = nil,
	}
	scanRigJoints(model, entry)
	rigAnimCache[model] = entry
	model.AncestryChanged:Connect(function(_, p) if not p then rigAnimCache[model] = nil end end)
	return entry
end

local function resolveMotionUnitId(rawUnitId: string, style: string): string
	if UnitCombatMotion and type(UnitCombatMotion.GetAttackStyle) == "function" then
		local ok, known = pcall(UnitCombatMotion.GetAttackStyle, rawUnitId)
		if ok and known then return rawUnitId end
	end
	local low = string.lower(rawUnitId)
	if style == "Blade" or string.find(low, "zoro") or string.find(low, "tanjiro") or string.find(low, "ichigo") or string.find(low, "shanks") then return "OP_Zoro" end
	if style == "Ranged" or string.find(low, "gojo") or string.find(low, "naruto") then return "JJK_Gojo" end
	return "DB_Goku"
end

local function applyJointOffset(h: JointHandle?, cf: CFrame)
	if not h then return end
	if h.Motor and h.Motor.Parent then h.Motor.Transform = CFrame.identity; h.Motor.C0 = h.OrigC0 * cf
	elseif h.AnimConstraint and h.AnimConstraint.Parent then h.AnimConstraint.IsKinematic = true; h.AnimConstraint.Enabled = true; h.AnimConstraint.Transform = cf end
end

local lastAnimT = os.clock()
local function stepUnitMotor6DAnimations(now: number, mapRoot: Instance)
	local dt = math.clamp(now - lastAnimT, 0.001, 0.05); lastAnimT = now
	local dyn = mapRoot:FindFirstChild("DynamicEntities"); if not dyn then return end
	for _, model in ipairs(dyn:GetChildren()) do
		if not model:IsA("Model") or not model:GetAttribute("UnitUid") then continue end
		local e = getRigAnimEntry(model, now); local j = e.Joints
		local state = tostring(model:GetAttribute("AnimState") or "Idle")
		local atkNonce = tonumber(model:GetAttribute("AttackNonce")) or 0
		local hitNonce = tonumber(model:GetAttribute("HitNonce")) or 0
		local style = tostring(model:GetAttribute("AttackStyle") or "Martial")

		if atkNonce > e.LastAttackNonce then
			e.LastAttackNonce = atkNonce; e.LocalAttackStart = now; e.LocalAttackKind = state
			e.ComboStep = math.clamp(tonumber(model:GetAttribute("AttackSeq")) or ((e.ComboStep % 4) + 1), 1, 4)
		end
		if hitNonce > e.LastHitNonce then
			e.LastHitNonce = hitNonce; e.LocalHitStart = now; e.HitFlashUntil = now + 0.11
			if not e.Highlight or not e.Highlight.Parent then
				local hl = Instance.new("Highlight"); hl.FillColor = Color3.new(1, 1, 1); hl.FillTransparency = 0.25; hl.OutlineTransparency = 0.6; hl.Parent = model; e.Highlight = hl
			end
		end
		if e.Highlight and e.Highlight.Parent and now > e.HitFlashUntil then e.Highlight:Destroy(); e.Highlight = nil end

		local hrp = model.PrimaryPart; local instSpeed = 0
		if hrp then
			if e.LastRootPos then instSpeed = (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(e.LastRootPos.X, 0, e.LastRootPos.Z)).Magnitude / dt end
			e.LastRootPos = hrp.Position
		end
		if state == "Walk" then instSpeed = math.max(instSpeed, 10) end
		e.SmoothedSpeed += (instSpeed - e.SmoothedSpeed) * math.clamp(dt * 12, 0, 1)
		local atkAge = now - e.LocalAttackStart; local hitAge = now - e.LocalHitStart

		-- Zero-joint mesh fallback: crisp forward lunge + pitch punch on PrimaryPart so NO unit ever freezes
		if next(j) == nil then
			if hrp and atkAge >= 0 and atkAge < 0.36 then
				local punch = math.sin((atkAge / 0.36) * math.pi)
				hrp.CFrame = hrp.CFrame * CFrame.new(0, 0.12 * punch, -0.35 * punch) * CFrame.Angles(math.rad(-14 * punch), 0, 0)
			end
			continue
		end

		if e.IsR15 and UnitCombatMotion and type(UnitCombatMotion.EvaluateUnitPose) == "function" then
			local rawId = tostring(model:GetAttribute("UnitTemplateId") or model:GetAttribute("UnitId") or "DB_Goku")
			local uId = resolveMotionUnitId(rawId, style)
			local isAtk = atkAge >= 0 and atkAge <= (UnitCombatMotion.ATTACK_DURATION or 0.38)
			local sf = if type(UnitCombatMotion.ComputeStrideFreq) == "function" then UnitCombatMotion.ComputeStrideFreq(uId, e.SmoothedSpeed) else 9.0
			e.StridePhase = (e.StridePhase + dt * sf) % (math.pi * 200)
			local eval = UnitCombatMotion.EvaluateUnitPose(uId, e.SmoothedSpeed, now, e.Seed, e.StridePhase, 0, isAtk, atkAge, e.ComboStep)
			if eval and eval.Pose then
				local ba = math.clamp(dt * (if isAtk then 24 else 14), 0, 1)
				local flinch = if hitAge >= 0 and hitAge < 0.10 then CFrame.Angles(math.rad(-14 * (1 - hitAge / 0.10)), 0, 0) else CFrame.identity
				for _, jName in ipairs(UnitCombatMotion.JOINT_NAMES) do
					local h = j[jName]
					if h then
						local tgt = eval.Pose[jName] or CFrame.identity
						if jName == "Waist" or jName == "Root" then tgt = tgt * flinch end
						local nxt = (e.SmoothedOffsets[jName] or CFrame.identity):Lerp(tgt, ba)
						e.SmoothedOffsets[jName] = nxt; applyJointOffset(h, nxt)
					end
				end
			end
			continue
		end

		local t = now + e.Seed
		local rootT, neckT, lShT, rShT, lHipT, rHipT = CFrame.identity, CFrame.identity, CFrame.identity, CFrame.identity, CFrame.identity, CFrame.identity
		if e.LocalAttackKind == "Slam" and atkAge >= 0 and atkAge < 1.15 then
			if atkAge < 0.65 then local a = atkAge / 0.65; rootT = CFrame.new(0, 1.45 * a, 0) * CFrame.Angles(math.rad(18 * a), 0, 0); rShT = CFrame.Angles(math.rad(145 * a), 0, math.rad(14 * a)); lShT = CFrame.Angles(math.rad(138 * a), 0, math.rad(-14 * a))
			elseif atkAge < 0.90 then local a = (atkAge - 0.65) / 0.25; rootT = CFrame.new(0, 1.45 * (1 - a), -0.65 * a) * CFrame.Angles(math.rad(18 - 44 * a), 0, 0); rShT = CFrame.Angles(math.rad(145 - 245 * a), 0, 0); lShT = CFrame.Angles(math.rad(138 - 220 * a), 0, 0)
			else local a = (atkAge - 0.90) / 0.25; rootT = CFrame.Angles(math.rad(-26 * (1 - a)), 0, 0); rShT = CFrame.Angles(math.rad(-100 * (1 - a)), 0, 0); lShT = CFrame.Angles(math.rad(-82 * (1 - a)), 0, 0) end
		elseif (e.LocalAttackKind == "Ult" or e.LocalAttackKind == "Skill") and atkAge >= 0 and atkAge < 0.68 then
			local a = math.sin(math.clamp(atkAge / 0.68, 0, 1) * math.pi); rootT = CFrame.new(0, 0.35 * a, -0.35 * a) * CFrame.Angles(math.rad(-12 * a), 0, 0); lShT = CFrame.Angles(math.rad(115 * a), 0, math.rad(-22 * a)); rShT = CFrame.Angles(math.rad(115 * a), 0, math.rad(22 * a))
		elseif atkAge >= 0 and atkAge < 0.42 then
			if atkAge < 0.13 then local a = atkAge / 0.13; rootT = CFrame.Angles(0, math.rad(-28 * a), 0); rShT = CFrame.Angles(math.rad(if style == "Ranged" then 88 * a else 124 * a), 0, math.rad(14 * a)); lShT = CFrame.Angles(math.rad(if style == "Ranged" then 88 * a else -32 * a), 0, 0)
			elseif atkAge < 0.24 then local a = (atkAge - 0.13) / 0.11; rootT = CFrame.new(0, 0, -0.5 * a) * CFrame.Angles(math.rad(-12 * a), math.rad(-28 + 68 * a), 0); rShT = CFrame.Angles(math.rad(if style == "Ranged" then 88 else (124 - 195 * a)), 0, 0); lShT = CFrame.Angles(math.rad(if style == "Ranged" then 88 else (-32 + 62 * a)), 0, 0)
			else local a = (atkAge - 0.24) / 0.18; rootT = CFrame.new(0, 0, -0.5 * (1 - a)) * CFrame.Angles(math.rad(-12 * (1 - a)), math.rad(40 * (1 - a)), 0); rShT = CFrame.Angles(math.rad(if style == "Ranged" then 88 * (1 - a) else (-71 * (1 - a))), 0, 0); lShT = CFrame.Angles(math.rad(if style == "Ranged" then 88 * (1 - a) else (30 * (1 - a))), 0, 0) end
		elseif state == "Walk" or e.SmoothedSpeed > 1.2 then
			local sw = math.sin(t * 10.5); rootT = CFrame.new(0, math.abs(sw) * 0.18, 0) * CFrame.Angles(math.rad(-9), 0, 0); lHipT = CFrame.Angles(math.rad(36 * sw), 0, 0); rHipT = CFrame.Angles(math.rad(-36 * sw), 0, 0); lShT = CFrame.Angles(math.rad(-30 * sw), 0, 0); rShT = CFrame.Angles(math.rad(30 * sw), 0, 0)
		else
			local br = math.sin(t * 3.1); rootT = CFrame.new(0, br * 0.08, 0) * CFrame.Angles(math.rad(br * 2.5), 0, 0); neckT = CFrame.Angles(math.rad(-br * 3.0), 0, 0); lShT = CFrame.Angles(math.rad(14 + br * 4), 0, math.rad(-8)); rShT = CFrame.Angles(math.rad(22 - br * 5), 0, math.rad(8))
		end
		if hitAge >= 0 and hitAge < 0.12 then local f = math.sin((hitAge / 0.12) * math.pi); rootT = rootT * CFrame.new(0, 0, 0.32 * f) * CFrame.Angles(math.rad(14 * f), 0, 0) end
		applyJointOffset(j.Root, rootT); applyJointOffset(j.Neck, neckT); applyJointOffset(j.LeftShoulder, lShT); applyJointOffset(j.RightShoulder, rShT); applyJointOffset(j.LeftHip, lHipT); applyJointOffset(j.RightHip, rHipT)
	end
end

-- ============================================================================
-- 2. CLIENT FLOOR LIGHTING (FLOOR 1 SUNSET | FLOOR 2 SUNLIT PLAINS | FLOOR 3 CRIMSON NIGHT)
-- ============================================================================
local lightingApplied = false; local appliedLightingFloor = 0; local lightingSnapshot: any = nil
local PROTO_FX_NAMES = { "ProtoCh1_Atm", "ProtoCh1_Bloom", "ProtoCh1_CC" }
local function applyFloorLighting(floorNum: number)
	local targetFloor = math.clamp(math.floor(floorNum), 1, 3)
	if lightingApplied and appliedLightingFloor == targetFloor then return end
	if not lightingApplied then
		lightingSnapshot = {
			ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness,
			Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
			FogStart = Lighting.FogStart, FogEnd = Lighting.FogEnd, FogColor = Lighting.FogColor,
			ColorShift_Top = Lighting.ColorShift_Top,
		}
		lightingApplied = true
	end
	appliedLightingFloor = targetFloor
	for _, n in ipairs(PROTO_FX_NAMES) do local x = Lighting:FindFirstChild(n); if x then x:Destroy() end end
	if targetFloor == 2 then
		-- Bright, wide-open Sunlit Golden Plains daytime lighting (Floor 2)
		Lighting.ClockTime = 10.6
		Lighting.Brightness = 2.7
		Lighting.Ambient = Color3.fromRGB(134, 140, 150)
		Lighting.OutdoorAmbient = Color3.fromRGB(164, 180, 204)
		Lighting.ColorShift_Top = Color3.fromRGB(255, 248, 226)
		Lighting.FogStart = 180
		Lighting.FogEnd = 650
		Lighting.FogColor = Color3.fromRGB(205, 230, 252)
		local bl = Instance.new("BloomEffect"); bl.Name = "ProtoCh1_Bloom"; bl.Intensity = 0.16; bl.Threshold = 1.18; bl.Size = 14; bl.Parent = Lighting
	elseif targetFloor == 3 then
		-- Fiery Crimson Night Bandit Fortress lighting (Floor 3 — high unit readability!)
		Lighting.ClockTime = 21.0
		Lighting.Brightness = 1.45
		Lighting.Ambient = Color3.fromRGB(115, 76, 68)
		Lighting.OutdoorAmbient = Color3.fromRGB(92, 62, 58)
		Lighting.ColorShift_Top = Color3.fromRGB(255, 118, 72)
		Lighting.FogStart = 180
		Lighting.FogEnd = 460
		Lighting.FogColor = Color3.fromRGB(48, 22, 24)
		local bl = Instance.new("BloomEffect"); bl.Name = "ProtoCh1_Bloom"; bl.Intensity = 0.30; bl.Threshold = 1.02; bl.Size = 18; bl.Parent = Lighting
	else
		-- Warm Sunset Ruined Village lighting (Floor 1)
		Lighting.ClockTime = 17.2
		Lighting.Brightness = 2.4
		Lighting.Ambient = Color3.fromRGB(98, 76, 68)
		Lighting.OutdoorAmbient = Color3.fromRGB(132, 98, 82)
		Lighting.ColorShift_Top = Color3.fromRGB(255, 198, 146)
		Lighting.FogStart = 200
		Lighting.FogEnd = 600
		Lighting.FogColor = Color3.fromRGB(192, 138, 108)
		local bl = Instance.new("BloomEffect"); bl.Name = "ProtoCh1_Bloom"; bl.Intensity = 0.26; bl.Threshold = 1.05; bl.Size = 18; bl.Parent = Lighting
	end
end
function ProtoEventsClient.RestoreOriginalLighting()
	if not lightingApplied then return end; lightingApplied = false; appliedLightingFloor = 0
	for _, n in ipairs(PROTO_FX_NAMES) do local x = Lighting:FindFirstChild(n); if x then x:Destroy() end end
	if lightingSnapshot then
		Lighting.ClockTime = lightingSnapshot.ClockTime; Lighting.Brightness = lightingSnapshot.Brightness
		Lighting.Ambient = lightingSnapshot.Ambient; Lighting.OutdoorAmbient = lightingSnapshot.OutdoorAmbient
		Lighting.FogStart = lightingSnapshot.FogStart; Lighting.FogEnd = lightingSnapshot.FogEnd; Lighting.FogColor = lightingSnapshot.FogColor
		Lighting.ColorShift_Top = lightingSnapshot.ColorShift_Top
	end
end

-- ============================================================================
-- 3. PHASE 3: TRUE HOLLOW EXPANDING BOSS SHOCKWAVE RING + MAGE & CLEANSE VFX
-- ============================================================================
local function mkFXPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	col: Color3,
	mat: Enum.Material,
	tr: number?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = col
	p.Material = mat
	p.Transparency = tr or 0
	if shape then p.Shape = shape end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function createFXFolder(name: string, life: number): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = Workspace
	Debris:AddItem(f, life)
	task.delay(life, function()
		if f and f.Parent then f:Destroy() end
	end)
	return f
end

local function spawnFloatingText(pos: Vector3, text: string, col: Color3, textSz: number, strokeTr: number?, riseY: number?, life: number?, bbWidth: number?)
	local a = mkFXPart(Workspace, "FloatTextAnchor", Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos), col, Enum.Material.SmoothPlastic, 1)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(bbWidth or 210, math.max(36, textSz + 18))
	bb.AlwaysOnTop = true
	bb.Parent = a
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = Font.fromEnum(Enum.Font.GothamBlack)
	lbl.TextSize = textSz
	lbl.TextColor3 = col
	lbl.TextStrokeColor3 = Color3.fromRGB(10, 8, 14)
	lbl.TextStrokeTransparency = if strokeTr ~= nil then strokeTr else 0.15
	lbl.Text = text
	lbl.Parent = bb
	local dur = life or 0.95
	TweenService:Create(a, TweenInfo.new(dur, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Position = pos + Vector3.new(0, riseY or 3.2, 0) }):Play()
	TweenService:Create(lbl, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(a, dur + 0.1)
end

-- Crisp Dual-Polarity Impact Burst (Hot Core + Colored Glow + Outrunning LE=0 Dark Ink Spark Needles!)
local function spawnDualPolarityHit(pos: Vector3, col: Color3, scale: number)
	local f = createFXFolder("DualPolarityHit", 0.45)
	local ink = Color3.fromRGB(14, 10, 20)
	local core = mkFXPart(f, "HitCore", Vector3.one * (0.9 * scale), CFrame.new(pos), Color3.new(1, 1, 1), Enum.Material.Neon, 0, Enum.PartType.Ball)
	local glow = mkFXPart(f, "HitGlow", Vector3.one * (1.6 * scale), CFrame.new(pos), col, Enum.Material.Neon, 0.28, Enum.PartType.Ball)
	TweenService:Create(core, TweenInfo.new(0.14, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * (2.3 * scale), Transparency = 1 }):Play()
	TweenService:Create(glow, TweenInfo.new(0.22, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * (3.6 * scale), Transparency = 1 }):Play()

	for ni = 1, 6 do
		local ang = (ni / 6) * math.pi * 2 + (math.random() - 0.5) * 0.45
		local pitch = math.rad(math.random(-42, 42))
		local nDir = (CFrame.Angles(0, ang, 0) * CFrame.Angles(pitch, 0, 0)).LookVector
		local isInk = (ni % 2 == 0)
		local p0 = pos + nDir * (0.35 * scale)
		local p1 = pos + nDir * ((if isInk then 3.8 else 2.9) * scale)
		local nCF = CFrame.lookAt(p0, p1)
		local needle = mkFXPart(
			f,
			if isInk then "InkNeedle" else "GlowNeedle",
			Vector3.new(0.10 * scale, 0.10 * scale, 1.35 * scale),
			nCF,
			if isInk then ink else col,
			if isInk then Enum.Material.SmoothPlastic else Enum.Material.Neon,
			if isInk then 0.05 else 0.08
		)
		TweenService:Create(needle, TweenInfo.new(if isInk then 0.28 else 0.20, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			CFrame = CFrame.lookAt(p1, p1 + nDir),
			Size = Vector3.new(0.03, 0.03, 0.45 * scale),
			Transparency = 1,
		}):Play()
	end
end

-- AAA Elemental Drop 1: FireBomb (Descending Meteor Core -> 3-Tier Fire Vortex Pillar + Molten Magma 3x3 Ring + Rising Ember Shower)
local function renderFireBombAAA(pos: Vector3)
	local f = createFXFolder("AAA_FireBomb", 1.55)
	local gY = 0.58
	local groundPos = Vector3.new(pos.X, gY, pos.Z)
	local skyPos = groundPos + Vector3.new(-6, 26, -3)
	local cHot = Color3.fromRGB(255, 245, 185)
	local cFire = Color3.fromRGB(255, 108, 28)
	local cCrim = Color3.fromRGB(168, 24, 18)
	local cInk = Color3.fromRGB(22, 12, 12)

	-- Beat 1: Descending Meteor Core
	local meteor = mkFXPart(f, "MeteorCore", Vector3.one * 2.6, CFrame.new(skyPos), cHot, Enum.Material.Neon, 0, Enum.PartType.Ball)
	local shell = mkFXPart(f, "MeteorShell", Vector3.one * 3.8, CFrame.new(skyPos), cFire, Enum.Material.Neon, 0.22, Enum.PartType.Ball)
	TweenService:Create(meteor, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { Position = groundPos + Vector3.new(0, 1.2, 0) }):Play()
	TweenService:Create(shell, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { Position = groundPos + Vector3.new(0, 1.2, 0) }):Play()

	-- Beat 2 & 3: Towering 3-Tier Fire Vortex Pillar + Glowing Molten Magma 3x3 Ring + Rising Ember Shower
	task.delay(0.18, function()
		if not f.Parent then return end
		if meteor.Parent then meteor:Destroy() end
		if shell.Parent then shell:Destroy() end

		local pilCF = CFrame.new(groundPos + Vector3.new(0, 8.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
		local corePil = mkFXPart(f, "FirePillarCore", Vector3.new(17.0, 2.2, 2.2), pilCF, cHot, Enum.Material.Neon, 0.04, Enum.PartType.Cylinder)
		local midPil = mkFXPart(f, "FirePillarMid", Vector3.new(16.5, 5.4, 5.4), pilCF, cFire, Enum.Material.Neon, 0.26, Enum.PartType.Cylinder)
		local inkPil = mkFXPart(f, "FirePillarInk", Vector3.new(15.0, 7.6, 7.6), pilCF, cInk, Enum.Material.SmoothPlastic, 0.45, Enum.PartType.Cylinder)
		TweenService:Create(corePil, TweenInfo.new(0.50, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(21.0, 0.2, 0.2), Transparency = 1 }):Play()
		TweenService:Create(midPil, TweenInfo.new(0.62, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(20.0, 9.8, 9.8), Transparency = 1 }):Play()
		TweenService:Create(inkPil, TweenInfo.new(0.68, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(18.0, 12.2, 12.2), Transparency = 1 }):Play()

		-- Molten Magma 3x3 Segmented Hollow Ring (Radius ~9 studs)
		for ri = 1, 16 do
			local ang = (ri / 16) * math.pi * 2
			local r0 = 2.4; local r1 = 9.2
			local seg = mkFXPart(f, "MagmaRingSeg", Vector3.new(1.8, 0.55, 0.9), CFrame.new(groundPos + Vector3.new(math.cos(ang) * r0, 0.28, math.sin(ang) * r0)) * CFrame.Angles(0, -ang + math.pi * 0.5, 0), if ri % 2 == 0 then cFire else cCrim, Enum.Material.Neon, 0.08)
			TweenService:Create(seg, TweenInfo.new(0.55, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				CFrame = CFrame.new(groundPos + Vector3.new(math.cos(ang) * r1, 0.18, math.sin(ang) * r1)) * CFrame.Angles(0, -ang + math.pi * 0.5, 0),
				Size = Vector3.new(3.8, 0.22, 0.45),
				Transparency = 1,
			}):Play()
		end

		local emberAnchor = mkFXPart(f, "FireEmbers", Vector3.one * 0.2, CFrame.new(groundPos + Vector3.new(0, 1.0, 0)), cFire, Enum.Material.SmoothPlastic, 1)
		local peHot = Instance.new("ParticleEmitter")
		peHot.Color = ColorSequence.new(cHot, cFire); peHot.Size = NumberSequence.new(0.9, 0.1); peHot.LightEmission = 0.9; peHot.Rate = 0
		peHot.Lifetime = NumberRange.new(0.45, 0.9); peHot.Speed = NumberRange.new(12, 26); peHot.SpreadAngle = Vector2.new(55, 55); peHot.Acceleration = Vector3.new(0, 14, 0); peHot.Parent = emberAnchor
		peHot:Emit(28)

		local peSmoke = Instance.new("ParticleEmitter")
		peSmoke.Color = ColorSequence.new(Color3.fromRGB(36, 22, 22), cInk); peSmoke.Size = NumberSequence.new(1.8, 4.4); peSmoke.LightEmission = 0; peSmoke.Rate = 0
		peSmoke.Lifetime = NumberRange.new(0.55, 0.95); peSmoke.Speed = NumberRange.new(6, 15); peSmoke.SpreadAngle = Vector2.new(75, 75); peSmoke.Acceleration = Vector3.new(0, 8, 0); peSmoke.Parent = emberAnchor
		peSmoke:Emit(14)
	end)
end

-- AAA Elemental Drop 2: FrostBomb (Instant 3x3 Crystalline Ice Starburst + 7 Jagged 3D Translucent Ice Spikes + Frost Mist & Glitter Shards)
local function renderFrostBombAAA(pos: Vector3)
	local f = createFXFolder("AAA_FrostBomb", 1.45)
	local groundPos = Vector3.new(pos.X, 0.58, pos.Z)
	local cWhite = Color3.fromRGB(224, 247, 255)
	local cIce = Color3.fromRGB(56, 189, 248)
	local cDeep = Color3.fromRGB(12, 74, 110)

	-- Instant 3x3 Crystalline Ice Starburst (6 radiating frost rays + ring)
	for ri = 1, 6 do
		local ang = (ri / 6) * math.pi
		local ray = mkFXPart(f, "IceStarRay", Vector3.new(0.55, 0.12, 2.2), CFrame.new(groundPos + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, ang, 0), cWhite, Enum.Material.Neon, 0.05)
		TweenService:Create(ray, TweenInfo.new(0.32, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.45, 0.10, 18.2) }):Play()
		task.delay(0.55, function()
			if ray.Parent then TweenService:Create(ray, TweenInfo.new(0.45, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play() end
		end)
	end

	-- 7 Jagged 3D Translucent Ice Spikes erupting upward
	for si = 1, 7 do
		local isCenter = (si == 1)
		local ang = ((si - 1) / 6) * math.pi * 2
		local r = if isCenter then 0 else (4.2 + (si % 2) * 2.2)
		local h = if isCenter then 8.2 else (4.4 + (si % 3) * 1.4)
		local tilt = if isCenter then 0 else math.rad(16 + (si % 2) * 8)
		local baseCF = CFrame.new(groundPos + Vector3.new(math.cos(ang) * r, -1.5, math.sin(ang) * r)) * CFrame.Angles(0, -ang, tilt)
		local upCF = CFrame.new(groundPos + Vector3.new(math.cos(ang) * r, h * 0.44, math.sin(ang) * r)) * CFrame.Angles(0, -ang, tilt)
		local spike = mkFXPart(f, "IceSpike_" .. tostring(si), Vector3.new(1.35, h, 1.35), baseCF, cIce, Enum.Material.Glass, 0.24)
		local core = mkFXPart(f, "IceSpikeCore_" .. tostring(si), Vector3.new(0.45, h * 0.92, 0.45), baseCF, cWhite, Enum.Material.Neon, 0.12)
		TweenService:Create(spike, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { CFrame = upCF }):Play()
		TweenService:Create(core, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { CFrame = upCF }):Play()
		task.delay(0.68, function()
			if spike.Parent then TweenService:Create(spike, TweenInfo.new(0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1, CFrame = baseCF }):Play() end
			if core.Parent then TweenService:Create(core, TweenInfo.new(0.38, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1, CFrame = baseCF }):Play() end
		end)
	end

	-- Frost Mist & Glitter Shards
	local mistAnchor = mkFXPart(f, "FrostMist", Vector3.one * 0.2, CFrame.new(groundPos + Vector3.new(0, 1.4, 0)), cIce, Enum.Material.SmoothPlastic, 1)
	local peShards = Instance.new("ParticleEmitter")
	peShards.Color = ColorSequence.new(cWhite, cIce); peShards.Size = NumberSequence.new(0.65, 0.1); peShards.LightEmission = 0.85; peShards.Rate = 0
	peShards.Lifetime = NumberRange.new(0.45, 0.85); peShards.Speed = NumberRange.new(10, 22); peShards.SpreadAngle = Vector2.new(160, 160); peShards.Drag = 2.8; peShards.Parent = mistAnchor
	peShards:Emit(28)

	local peMist = Instance.new("ParticleEmitter")
	peMist.Color = ColorSequence.new(cIce, cDeep); peMist.Size = NumberSequence.new(2.2, 4.8); peMist.LightEmission = 0.2; peMist.Rate = 0
	peMist.Lifetime = NumberRange.new(0.55, 0.95); peMist.Speed = NumberRange.new(4, 10); peMist.SpreadAngle = Vector2.new(180, 45); peMist.Drag = 3.2; peMist.Parent = mistAnchor
	peMist:Emit(16)
end

-- AAA Elemental Drop 3: EnergyOrb (Radiant Emerald-Gold Healing Sanctuary Dome + Dual Counter-Rotating Rune Rings + Rising Luminous Motes)
local function renderEnergyOrbAAA(pos: Vector3)
	local f = createFXFolder("AAA_EnergyOrb", 1.55)
	local groundPos = Vector3.new(pos.X, 0.62, pos.Z)
	local cMint = Color3.fromRGB(236, 253, 245)
	local cEmer = Color3.fromRGB(74, 222, 128)
	local cGold = Color3.fromRGB(250, 204, 21)

	-- Radiant Emerald-Gold Sanctuary Dome
	local dome = mkFXPart(f, "SanctuaryDome", Vector3.one * 3.5, CFrame.new(groundPos + Vector3.new(0, 1.5, 0)), cEmer, Enum.Material.ForceField, 0.18, Enum.PartType.Ball)
	local inner = mkFXPart(f, "SanctuaryGlow", Vector3.one * 2.8, CFrame.new(groundPos + Vector3.new(0, 1.5, 0)), cGold, Enum.Material.Neon, 0.62, Enum.PartType.Ball)
	TweenService:Create(dome, TweenInfo.new(0.85, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 22.0, Transparency = 1 }):Play()
	TweenService:Create(inner, TweenInfo.new(0.72, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 18.0, Transparency = 1 }):Play()

	-- Dual Counter-Rotating Segmented Rune Rings
	local outerSegs: { Part } = {}; local innerSegs: { Part } = {}
	for i = 1, 12 do
		outerSegs[i] = mkFXPart(f, "RuneOut", Vector3.new(2.2, 0.22, 0.35), CFrame.new(groundPos), cEmer, Enum.Material.Neon, 0.08)
		innerSegs[i] = mkFXPart(f, "RuneIn", Vector3.new(1.5, 0.22, 0.30), CFrame.new(groundPos), cGold, Enum.Material.Neon, 0.08)
	end
	local sT = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - sT) / 0.95, 0, 1)
		local rOut = 3.0 + 7.5 * (1 - math.pow(2, -7 * a))
		local rIn = 2.0 + 5.2 * (1 - math.pow(2, -7 * a))
		local fade = if a > 0.65 then (a - 0.65) / 0.35 else 0
		for i = 1, 12 do
			local ang1 = (i / 12) * math.pi * 2 + a * 2.4
			local ang2 = (i / 12) * math.pi * 2 - a * 3.1
			if outerSegs[i].Parent then
				outerSegs[i].CFrame = CFrame.new(groundPos + Vector3.new(math.cos(ang1) * rOut, 0.35 + a * 2.2, math.sin(ang1) * rOut)) * CFrame.Angles(0, -ang1 + math.pi * 0.5, 0)
				outerSegs[i].Transparency = 0.08 + fade * 0.92
			end
			if innerSegs[i].Parent then
				innerSegs[i].CFrame = CFrame.new(groundPos + Vector3.new(math.cos(ang2) * rIn, 0.75 + a * 3.0, math.sin(ang2) * rIn)) * CFrame.Angles(0, -ang2 + math.pi * 0.5, 0)
				innerSegs[i].Transparency = 0.08 + fade * 0.92
			end
		end
		if a >= 1 then conn:Disconnect() end
	end)

	-- Rising Luminous Motes
	local moteAnchor = mkFXPart(f, "HealMotes", Vector3.one * 0.2, CFrame.new(groundPos + Vector3.new(0, 1.0, 0)), cMint, Enum.Material.SmoothPlastic, 1)
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(cMint, cGold); pe.Size = NumberSequence.new(0.75, 0.08); pe.LightEmission = 0.95; pe.Rate = 0
	pe.Lifetime = NumberRange.new(0.55, 1.05); pe.Speed = NumberRange.new(6, 14); pe.SpreadAngle = Vector2.new(85, 85); pe.Acceleration = Vector3.new(0, 10, 0); pe.Parent = moteAnchor
	pe:Emit(30)
end

-- Helper for jagged multi-segment lightning used by ThunderScroll
local function spawnDropLightningBolt(f: Folder, pStart: Vector3, pEnd: Vector3, segs: number, jitter: number, width: number, cCore: Color3, cGlow: Color3, dur: number)
	local pts: { Vector3 } = { pStart }
	for i = 2, segs do
		local base = pStart:Lerp(pEnd, (i - 1) / segs)
		pts[i] = base + Vector3.new((math.random() * 2 - 1) * jitter, (math.random() * 2 - 1) * jitter * 0.35, (math.random() * 2 - 1) * jitter)
	end
	pts[segs + 1] = pEnd
	for i = 1, segs do
		local a, b = pts[i], pts[i + 1]
		local d = b - a
		local len = math.max(0.2, d.Magnitude)
		local cf = CFrame.lookAt(a + d * 0.5, b)
		local core = mkFXPart(f, "BoltCore", Vector3.new(width * 0.45, width * 0.45, len + 0.14), cf, cCore, Enum.Material.Neon, 0)
		local glow = mkFXPart(f, "BoltGlow", Vector3.new(width, width, len + 0.18), cf, cGlow, Enum.Material.Neon, 0.32)
		TweenService:Create(core, TweenInfo.new(dur * 0.78, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.04, 0.04, len), Transparency = 1 }):Play()
		TweenService:Create(glow, TweenInfo.new(dur, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.08, 0.08, len), Transparency = 1 }):Play()
	end
end

-- AAA Elemental Drop 4: ThunderScroll (Multi-Segment Jagged Forked Zigzag Lightning Bolts + Electric Ground Arc Cage + Spark Burst)
local function renderThunderScrollAAA(pos: Vector3)
	local f = createFXFolder("AAA_ThunderScroll", 1.15)
	local groundPos = Vector3.new(pos.X, 0.62, pos.Z)
	local cWhite = Color3.new(1, 1, 1)
	local cGold = Color3.fromRGB(255, 224, 72)
	local cCyan = Color3.fromRGB(88, 214, 255)

	local strikeOffsets = { Vector3.zero, Vector3.new(4.2, 0, 2.8), Vector3.new(-4.2, 0, -2.8) }
	for bi, off in ipairs(strikeOffsets) do
		task.delay((bi - 1) * 0.04, function()
			if not f.Parent then return end
			local tgt = groundPos + off
			local top = tgt + Vector3.new((math.random() - 0.5) * 4, 30, (math.random() - 0.5) * 4)
			spawnDropLightningBolt(f, top, tgt, 9, 1.5, 0.85, cWhite, cGold, 0.38)
			-- Forked sub-branch
			local mid = top:Lerp(tgt, 0.45)
			spawnDropLightningBolt(f, mid, tgt + Vector3.new((math.random() - 0.5) * 6, 0, (math.random() - 0.5) * 6), 5, 1.1, 0.42, cWhite, cCyan, 0.32)
		end)
	end

	-- Electric Ground Arc Cage (6 perimeter arcs connecting ground nodes)
	for ci = 1, 6 do
		local a1 = (ci / 6) * math.pi * 2
		local a2 = ((ci + 1) / 6) * math.pi * 2
		local p1 = groundPos + Vector3.new(math.cos(a1) * 7.8, 0.8, math.sin(a1) * 7.8)
		local p2 = groundPos + Vector3.new(math.cos(a2) * 7.8, 0.8, math.sin(a2) * 7.8)
		spawnDropLightningBolt(f, p1, p2, 4, 0.75, 0.36, cWhite, cGold, 0.48)
		spawnDropLightningBolt(f, groundPos + Vector3.new(0, 0.8, 0), p1, 3, 0.65, 0.28, cWhite, cCyan, 0.42)
	end

	local sparkAnchor = mkFXPart(f, "ThunderSparks", Vector3.one * 0.2, CFrame.new(groundPos + Vector3.new(0, 1.2, 0)), cGold, Enum.Material.SmoothPlastic, 1)
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(cWhite, cGold); pe.Size = NumberSequence.new(0.75, 0.08); pe.LightEmission = 0.95; pe.Rate = 0
	pe.Lifetime = NumberRange.new(0.28, 0.6); pe.Speed = NumberRange.new(16, 34); pe.SpreadAngle = Vector2.new(180, 180); pe.Drag = 2.6; pe.Orientation = Enum.ParticleOrientation.VelocityParallel; pe.Parent = sparkAnchor
	pe:Emit(30)
end

-- AAA Elemental Drop 5: VortexOrb (Pitch-Black Singularity Core LE=0 + Glowing Neon-Violet Photon Halo + Tilted Accretion Ring + Inward Spiraling Gravity Streaks)
local function renderVortexOrbAAA(pos: Vector3)
	local f = createFXFolder("AAA_VortexOrb", 1.35)
	local center = Vector3.new(pos.X, 2.8, pos.Z)
	local cVoid = Color3.fromRGB(6, 4, 12)
	local cViol = Color3.fromRGB(168, 85, 247)
	local cPale = Color3.fromRGB(232, 213, 255)

	-- Pitch-Black Singularity Core (LE=0 SmoothPlastic!) + Neon-Violet Photon Halo
	local core = mkFXPart(f, "SingularityCore", Vector3.one * 3.8, CFrame.new(center), cVoid, Enum.Material.SmoothPlastic, 0, Enum.PartType.Ball)
	local halo = mkFXPart(f, "PhotonHalo", Vector3.one * 4.8, CFrame.new(center), cViol, Enum.Material.Neon, 0.38, Enum.PartType.Ball)
	task.delay(0.55, function()
		if core.Parent then TweenService:Create(core, TweenInfo.new(0.32, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), { Size = Vector3.one * 0.25, Transparency = 1 }):Play() end
		if halo.Parent then TweenService:Create(halo, TweenInfo.new(0.36, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.one * 8.5, Transparency = 1 }):Play() end
	end)

	-- Tilted Rotating Accretion Ring
	local tiltCF = CFrame.new(center) * CFrame.Angles(math.rad(22), 0, math.rad(-16))
	local accSegs: { Part } = {}
	for i = 1, 14 do
		accSegs[i] = mkFXPart(f, "AccretionSeg", Vector3.new(1.6, 0.24, 0.65), tiltCF, if i % 2 == 0 then cViol else cPale, Enum.Material.Neon, 0.12)
	end
	local sT = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - sT) / 0.85, 0, 1)
		local r = 7.2 * (1 - a * 0.55)
		local fade = if a > 0.68 then (a - 0.68) / 0.32 else 0
		for i = 1, 14 do
			local ang = (i / 14) * math.pi * 2 + a * 6.5
			if accSegs[i].Parent then
				accSegs[i].CFrame = tiltCF * CFrame.new(math.cos(ang) * r, 0, math.sin(ang) * r) * CFrame.Angles(0, -ang + math.pi * 0.5, 0)
				accSegs[i].Transparency = 0.12 + fade * 0.88
			end
		end
		if a >= 1 then conn:Disconnect() end
	end)

	-- 10 Inward Spiraling Gravity Streaks pulling from outer perimeter into singularity
	for gi = 1, 10 do
		task.delay((gi - 1) * 0.045, function()
			if not f.Parent then return end
			local ang = (gi / 10) * math.pi * 2
			local startP = center + Vector3.new(math.cos(ang) * 13.5, (gi % 3 - 1) * 1.8, math.sin(ang) * 13.5)
			local streak = mkFXPart(f, "GravityStreak", Vector3.new(0.24, 0.24, 3.8), CFrame.lookAt(startP, center), if gi % 2 == 0 then cViol else cVoid, if gi % 2 == 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic, 0.08)
			TweenService:Create(streak, TweenInfo.new(0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.In), {
				CFrame = CFrame.lookAt(center, startP) * CFrame.Angles(0, math.pi, 0),
				Size = Vector3.new(0.08, 0.08, 0.8),
				Transparency = 1,
			}):Play()
		end)
	end
end

-- TRUE HOLLOW EXPANDING RING (32 Outer Crimson Segments + 32 Trailing Echo Segments — ZERO Solid Disc!)
local function renderBossShockwave(origin: Vector3, maxRadius: number, duration: number)
	local folder = Instance.new("Folder"); folder.Name = "HollowBossShockwaveRing"; folder.Parent = Workspace
	local SEG_COUNT = 32
	local outerSegs: { Part } = {}; local innerSegs: { Part } = {}
	for i = 1, SEG_COUNT do
		local o = mkFXPart(folder, "OuterSeg_" .. tostring(i), Vector3.one, CFrame.new(origin), Color3.fromRGB(255, 38, 46), Enum.Material.Neon, 0.06)
		outerSegs[i] = o
		local inn = mkFXPart(folder, "EchoSeg_" .. tostring(i), Vector3.one, CFrame.new(origin), Color3.fromRGB(255, 118, 42), Enum.Material.Neon, 0.48)
		innerSegs[i] = inn
	end

	local startT = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startT
		local alpha = math.clamp(elapsed / math.max(0.1, duration), 0, 1)
		local radius = 2.0 + (maxRadius - 2.0) * alpha
		local echoRadius = math.max(1.2, radius - 1.3)
		local fade = if alpha > 0.85 then (alpha - 0.85) / 0.15 else 0
		local chordOut = (2 * math.pi * radius / SEG_COUNT) + 0.18
		local chordIn = (2 * math.pi * echoRadius / SEG_COUNT) + 0.14

		for i = 1, SEG_COUNT do
			local ang = (i / SEG_COUNT) * math.pi * 2
			local ca, sa = math.cos(ang), math.sin(ang)
			local rot = CFrame.Angles(0, -ang + math.pi * 0.5, 0)
			local o = outerSegs[i]
			o.Size = Vector3.new(chordOut, 1.25, 0.85)
			o.CFrame = CFrame.new(origin.X + ca * radius, 0.65, origin.Z + sa * radius) * rot
			o.Transparency = 0.06 + fade * 0.94

			local inn = innerSegs[i]
			inn.Size = Vector3.new(chordIn, 0.65, 0.55)
			inn.CFrame = CFrame.new(origin.X + ca * echoRadius, 0.45, origin.Z + sa * echoRadius) * rot
			inn.Transparency = 0.48 + fade * 0.52
		end
		if alpha >= 1 then conn:Disconnect(); folder:Destroy() end
	end)
end

local function clearAllyStatusVFX(uid: string, kind: string)
	local m = activeStatusVFX[uid]
	if m and m[kind] then m[kind]:Destroy(); m[kind] = nil end
end

local function renderMageStatusCast(pl: { [string]: any })
	local kind = tostring(pl.Kind or "Freeze"); local orig = pl.Origin; local tgt = pl.Target; local uid = tostring(pl.TargetUid or ""); local dur = tonumber(pl.Duration) or 3.0
	local col = if kind == "Freeze" then Color3.fromRGB(88, 214, 255) elseif kind == "Burn" then Color3.fromRGB(255, 118, 36) else Color3.fromRGB(250, 204, 21)
	if typeof(orig) == "Vector3" and typeof(tgt) == "Vector3" then
		local orb = mkFXPart(Workspace, "MageStatusOrb", Vector3.new(1.3, 1.3, 1.3), CFrame.new(orig), col, Enum.Material.Neon, 0, Enum.PartType.Ball)
		TweenService:Create(orb, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = tgt }):Play()
		Debris:AddItem(orb, 0.32)
	end
	if uid ~= "" then
		local map = Workspace:FindFirstChild(ProtoConfig.WORKSPACE_FOLDER)
		local dyn = map and map:FindFirstChild("DynamicEntities")
		local model = dyn and dyn:FindFirstChild(uid)
		if model and model:IsA("Model") and model.PrimaryPart then
			clearAllyStatusVFX(uid, kind)
			activeStatusVFX[uid] = activeStatusVFX[uid] or {}
			local fx = Instance.new("Part"); fx.Name = "StatusVFX_" .. kind; fx.Anchored = false; fx.Massless = true; fx.CanCollide = false; fx.CanQuery = false; fx.CanTouch = false; fx.CastShadow = false
			if kind == "Freeze" then
				fx.Size = Vector3.new(3.6, 5.2, 3.6); fx.Color = Color3.fromRGB(110, 224, 255); fx.Material = Enum.Material.Glass; fx.Transparency = 0.42
				fx.CFrame = model.PrimaryPart.CFrame; fx.Parent = model
			else
				fx.Size = Vector3.new(2.2, 2.2, 2.2); fx.Transparency = 1; fx.CFrame = model.PrimaryPart.CFrame; fx.Parent = model
				local pe = Instance.new("ParticleEmitter"); pe.Color = ColorSequence.new(Color3.new(1, 1, 1), col)
				pe.Size = NumberSequence.new(0.7, 0.1); pe.LightEmission = 0.9; pe.Lifetime = NumberRange.new(0.35, 0.7); pe.Rate = 24; pe.Speed = NumberRange.new(2, 5); pe.SpreadAngle = Vector2.new(45, 45); pe.Parent = fx
			end
			local w = Instance.new("WeldConstraint"); w.Part0 = model.PrimaryPart; w.Part1 = fx; w.Parent = fx
			activeStatusVFX[uid][kind] = fx
			task.delay(dur, function() if activeStatusVFX[uid] and activeStatusVFX[uid][kind] == fx then fx:Destroy(); activeStatusVFX[uid][kind] = nil end end)
		end
	end
end

local function renderAllyCleanse(pl: { [string]: any })
	local kind = tostring(pl.Kind or "Freeze"); local uid = tostring(pl.TargetUid or ""); local pos = pl.Position
	local col = if typeof(pl.Color) == "Color3" then pl.Color else Color3.fromRGB(72, 238, 124)
	if uid ~= "" then clearAllyStatusVFX(uid, kind) end
	if typeof(pos) == "Vector3" then
		spawnFloatingText(pos + Vector3.new(0, 1.2, 0), tostring(pl.Text or "GIẢI HIỆU ỨNG!"), col, 18)
		local ring = mkFXPart(Workspace, "CleanseRing", Vector3.new(0.25, 2.5, 2.5), CFrame.new(pos - Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), col, Enum.Material.Neon, 0.15, Enum.PartType.Cylinder)
		TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.25, 9.5, 9.5), CFrame = CFrame.new(pos + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Transparency = 1 }):Play()
		Debris:AddItem(ring, 0.5)
	end
end

local function tryPlayRoster26Skill(pl: { [string]: any }): boolean
	if not (Roster26Skills and type(Roster26Skills.Play) == "function") then
		return false
	end
	local unitId = tostring(pl.UnitId or pl.UnitName or pl.CasterId or "")
	if unitId == "" then
		return false
	end
	local origin = if typeof(pl.Origin) == "Vector3" then pl.Origin elseif typeof(pl.Position) == "Vector3" then pl.Position else nil
	local target = if typeof(pl.Target) == "Vector3" then pl.Target elseif origin then origin + Vector3.new(8, 0, 0) else nil
	if not origin or not target then
		return false
	end
	local ok, played = pcall(Roster26Skills.Play, unitId, {
		Origin = origin,
		Target = target,
		FacingDir = if typeof(pl.FacingDir) == "Vector3" then pl.FacingDir else nil,
		SkillName = if type(pl.SkillName) == "string" then pl.SkillName else nil,
		Color = if typeof(pl.Color) == "Color3" then pl.Color else nil,
		AccentColor = if typeof(pl.AccentColor) == "Color3" then pl.AccentColor else nil,
		IsOnePunch = pl.IsOnePunch == true,
	})
	return ok and played == true
end

function ProtoEventsClient.HandleVFXEvent(ev: string, pl: { [string]: any })
	if ev == "BossShockwave" and typeof(pl.Origin) == "Vector3" then
		renderBossShockwave(pl.Origin, tonumber(pl.MaxRadius) or 38, tonumber(pl.Duration) or 1.65)
	elseif ev == "MageStatusCast" then renderMageStatusCast(pl)
	elseif ev == "AllyCleanse" then renderAllyCleanse(pl)
	elseif ev == "UnitCanonSkill" then
		if not tryPlayRoster26Skill(pl) then
			local target = if typeof(pl.Target) == "Vector3" then pl.Target elseif typeof(pl.Origin) == "Vector3" then pl.Origin else nil
			if target then
				local col = if typeof(pl.Color) == "Color3" then pl.Color else Color3.fromRGB(255, 204, 68)
				spawnDualPolarityHit(target, col, 2.2)
			end
		end
	elseif ev == "DamageNumber" and typeof(pl.Position) == "Vector3" then
		local kind = tostring(pl.Kind or "")
		local amt = tostring(pl.Amount or 0)
		if kind == "Immortal" then
			spawnFloatingText(pl.Position + Vector3.new(0, 0.8, 0), "BẤT TỬ", Color3.fromRGB(255, 215, 72), 20, 0.04, 3.8, 1.15, 190)
			local f = createFXFolder("ImmortalShimmer", 0.55)
			local ring = mkFXPart(f, "GoldShimmer", Vector3.new(0.20, 2.6, 2.6), CFrame.new(pl.Position - Vector3.new(0, 1.4, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 215, 72), Enum.Material.Neon, 0.14, Enum.PartType.Cylinder)
			TweenService:Create(ring, TweenInfo.new(0.48, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.08, 7.6, 7.6), CFrame = CFrame.new(pl.Position + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Transparency = 1 }):Play()
		elseif kind == "OnePunch" then
			spawnFloatingText(pl.Position + Vector3.new(0, 1.4, 0), "ONE PUNCH! KO!", Color3.fromRGB(255, 72, 54), 28, 0, 5.2, 1.35, 320)
			spawnDualPolarityHit(pl.Position, Color3.fromRGB(255, 214, 48), 2.4)
		elseif kind == "Thorns" then
			spawnFloatingText(pl.Position + Vector3.new(0, 0.5, 0), "⚡-" .. amt, Color3.fromRGB(255, 146, 52), 16, 0.08, 2.8, 0.90, 170)
			spawnDualPolarityHit(pl.Position, Color3.fromRGB(255, 146, 52), 0.78)
		elseif kind == "Heal" then
			spawnFloatingText(pl.Position + Vector3.new(0, 0.5, 0), "+" .. amt, Color3.fromRGB(72, 240, 128), 16, 0.12, 3.0, 0.95, 160)
		elseif kind == "Crit" then
			spawnFloatingText(pl.Position, amt, Color3.fromRGB(255, 218, 68), 18, 0.08, 3.6, 1.0, 180)
		else
			spawnFloatingText(pl.Position, amt, Color3.new(1, 1, 1), 14, 0.20, 3.0, 0.92, 160)
		end
	elseif ev == "BasicAttackStrike" and typeof(pl.Origin) == "Vector3" and typeof(pl.Target) == "Vector3" then
		local col = if typeof(pl.Color) == "Color3" then pl.Color else Color3.fromRGB(255, 212, 88)
		local style = tostring(pl.Style or "Martial")
		if style == "Ranged" then
			local f = createFXFolder("BasicRanged", 0.40)
			local bolt = mkFXPart(f, "BoltCore", Vector3.one * 0.95, CFrame.new(pl.Origin), Color3.new(1, 1, 1), Enum.Material.Neon, 0, Enum.PartType.Ball)
			local aura = mkFXPart(f, "BoltAura", Vector3.one * 1.45, CFrame.new(pl.Origin), col, Enum.Material.Neon, 0.30, Enum.PartType.Ball)
			TweenService:Create(bolt, TweenInfo.new(0.15, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Position = pl.Target, Size = Vector3.one * 0.4, Transparency = 1 }):Play()
			TweenService:Create(aura, TweenInfo.new(0.17, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Position = pl.Target, Size = Vector3.one * 2.1, Transparency = 1 }):Play()
			task.delay(0.12, function() spawnDualPolarityHit(pl.Target, col, 0.95) end)
		elseif style == "Blade" then
			local f = createFXFolder("BasicBlade", 0.36)
			local mid = pl.Origin:Lerp(pl.Target, 0.65)
			local sCF = CFrame.lookAt(mid, pl.Target) * CFrame.Angles(0, math.rad(math.random(-25, 25)), math.rad(math.random(-55, 55)))
			local slashCore = mkFXPart(f, "BladeCore", Vector3.new(0.14, 0.42, 5.2), sCF, Color3.new(1, 1, 1), Enum.Material.Neon, 0.02)
			local slashMid = mkFXPart(f, "BladeMid", Vector3.new(0.28, 0.78, 5.6), sCF, col, Enum.Material.Neon, 0.22)
			local slashInk = mkFXPart(f, "BladeInk", Vector3.new(0.36, 0.96, 5.9), sCF * CFrame.new(0, 0, 0.22), Color3.fromRGB(16, 12, 22), Enum.Material.SmoothPlastic, 0.32)
			TweenService:Create(slashCore, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.05, 0.9, 6.8), Transparency = 1 }):Play()
			TweenService:Create(slashMid, TweenInfo.new(0.22, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.09, 1.45, 7.2), Transparency = 1 }):Play()
			TweenService:Create(slashInk, TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.12, 1.65, 7.5), Transparency = 1 }):Play()
			spawnDualPolarityHit(pl.Target, col, 1.0)
		else
			-- Crisp Martial punch impact ring + Dual-Polarity Anime Burst
			local f = createFXFolder("BasicMartial", 0.36)
			local ring = mkFXPart(f, "PunchRing", Vector3.new(0.16, 1.4, 1.4), CFrame.lookAt(pl.Target, pl.Origin) * CFrame.Angles(0, math.rad(90), 0), col, Enum.Material.Neon, 0.08, Enum.PartType.Cylinder)
			TweenService:Create(ring, TweenInfo.new(0.22, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.05, 4.8, 4.8), Transparency = 1 }):Play()
			spawnDualPolarityHit(pl.Target, col, 1.05)
		end
	elseif (ev == "Slash" or ev == "Projectile" or ev == "UltimateBurst") and typeof(pl.Origin) == "Vector3" and typeof(pl.Target) == "Vector3" then
		if ev == "UltimateBurst" and tryPlayRoster26Skill(pl) then
			return
		end
		local col = if typeof(pl.Color) == "Color3" then pl.Color else Color3.fromRGB(255, 196, 68)
		local f = createFXFolder("CombatBurst_" .. ev, 0.45)
		local sz = if ev == "UltimateBurst" then 2.8 else 1.1
		local core = mkFXPart(f, "Core", Vector3.one * (sz * 0.6), CFrame.new(pl.Origin), Color3.new(1, 1, 1), Enum.Material.Neon, 0, Enum.PartType.Ball)
		local mid = mkFXPart(f, "Mid", Vector3.one * sz, CFrame.new(pl.Origin), col, Enum.Material.Neon, 0.24, Enum.PartType.Ball)
		TweenService:Create(core, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Position = pl.Target, Transparency = 1 }):Play()
		TweenService:Create(mid, TweenInfo.new(0.22, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Position = pl.Target, Size = Vector3.one * (sz * 2.2), Transparency = 1 }):Play()
		task.delay(0.14, function()
			spawnDualPolarityHit(pl.Target, col, if ev == "UltimateBurst" then 2.0 else 1.0)
		end)
	elseif ev == "CastFireBomb" and typeof(pl.Position) == "Vector3" then
		renderFireBombAAA(pl.Position)
	elseif ev == "CastFrostBomb" and typeof(pl.Position) == "Vector3" then
		renderFrostBombAAA(pl.Position)
	elseif ev == "CastEnergyOrb" and typeof(pl.Position) == "Vector3" then
		renderEnergyOrbAAA(pl.Position)
	elseif ev == "DropCast" and typeof(pl.Position) == "Vector3" then
		local dropId = tostring(pl.DropId or "")
		if dropId == "FireBomb" then
			renderFireBombAAA(pl.Position)
		elseif dropId == "FrostBomb" then
			renderFrostBombAAA(pl.Position)
		elseif dropId == "EnergyOrb" then
			renderEnergyOrbAAA(pl.Position)
		elseif dropId == "ThunderScroll" then
			renderThunderScrollAAA(pl.Position)
		elseif dropId == "VortexOrb" then
			renderVortexOrbAAA(pl.Position)
		end
	elseif (ev == "BarricadeBuild" or ev == "BarricadeRepair") and typeof(pl.Position) == "Vector3" then
		local col = if ev == "BarricadeRepair" then Color3.fromRGB(72, 238, 124) else Color3.fromRGB(248, 206, 76)
		local ring = mkFXPart(Workspace, "BarricadeRing", Vector3.new(0.24, 2.4, 2.4), CFrame.new(pl.Position - Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, 0, math.rad(90)), col, Enum.Material.Neon, 0.15, Enum.PartType.Cylinder)
		TweenService:Create(ring, TweenInfo.new(0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.14, 8.8, 8.8), CFrame = CFrame.new(pl.Position + Vector3.new(0, 1.8, 0)) * CFrame.Angles(0, 0, math.rad(90)), Transparency = 1 }):Play()
		Debris:AddItem(ring, 0.46)
		spawnFloatingText(pl.Position + Vector3.new(0, 2.2, 0), if ev == "BarricadeRepair" then "🔧 SỬA 100%!" else "🛡 DỰNG RÀO!", col, 16)
	elseif ev == "BarricadeBreak" and typeof(pl.Position) == "Vector3" then
		for si = 1, 6 do
			local ang = (si / 6) * math.pi * 2
			local spl = mkFXPart(Workspace, "Splinter", Vector3.new(0.45, 0.35, 1.8), CFrame.new(pl.Position) * CFrame.Angles(math.rad(si * 25), ang, 0), Color3.fromRGB(112, 74, 42), Enum.Material.WoodPlanks, 0)
			local endPos = pl.Position + Vector3.new(math.cos(ang) * 4.5, 1.2 + (si % 2) * 1.4, math.sin(ang) * 4.5)
			TweenService:Create(spl, TweenInfo.new(0.48, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = CFrame.new(endPos) * CFrame.Angles(math.rad(140), ang + 1.5, math.rad(65)), Transparency = 1 }):Play()
			Debris:AddItem(spl, 0.52)
		end
	elseif ev == "StructureBurned" and typeof(pl.Position) == "Vector3" then
		local pos = pl.Position
		local blast = mkFXPart(Workspace, "BurnBlast", Vector3.new(3.5, 3.5, 3.5), CFrame.new(pos), Color3.fromRGB(255, 118, 28), Enum.Material.Neon, 0.15, Enum.PartType.Ball)
		TweenService:Create(blast, TweenInfo.new(0.55, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(22, 22, 22), Transparency = 1 }):Play()
		Debris:AddItem(blast, 0.6)
		local ring = mkFXPart(Workspace, "BurnRing", Vector3.new(0.3, 4, 4), CFrame.new(pos.X, 0.8, pos.Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 206, 64), Enum.Material.Neon, 0.1, Enum.PartType.Cylinder)
		TweenService:Create(ring, TweenInfo.new(0.65, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = Vector3.new(0.15, 28, 28), Transparency = 1 }):Play()
		Debris:AddItem(ring, 0.7)
		for ei = 1, 8 do
			local ang = (ei / 8) * math.pi * 2
			local ember = mkFXPart(Workspace, "BurnEmber", Vector3.new(0.9, 0.9, 0.9), CFrame.new(pos), if ei % 2 == 0 then Color3.fromRGB(255, 214, 68) else Color3.fromRGB(255, 76, 26), Enum.Material.Neon, 0, Enum.PartType.Ball)
			TweenService:Create(ember, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = pos + Vector3.new(math.cos(ang) * 9, 8 + (ei % 3) * 3, math.sin(ang) * 9), Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1 }):Play()
			Debris:AddItem(ember, 0.8)
		end
		spawnFloatingText(pos + Vector3.new(0, 5.5, 0), "🔥 ĐỐT CHÁY! +75 VÀNG", Color3.fromRGB(255, 186, 56), 19)
	elseif ev == "EnergyTether" and typeof(pl.From) == "Vector3" and typeof(pl.To) == "Vector3" then
		local dist = (pl.To - pl.From).Magnitude
		local beam = mkFXPart(Workspace, "TetherBeam", Vector3.new(0.45, 0.45, dist), CFrame.lookAt((pl.From + pl.To) * 0.5, pl.To), Color3.fromRGB(88, 224, 255), Enum.Material.Neon, 0)
		TweenService:Create(beam, TweenInfo.new(0.35, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
		Debris:AddItem(beam, 0.4)
	end
end

-- ============================================================================
-- 4. ELEVATED 3x3 ELEMENTAL AIMING RETICLE (Y = 0.55..0.62) & RAY-PLANE CAST
-- ============================================================================
local BOARD_PLANE_Y = ProtoConfig.MAP_ORIGIN.Y + 0.50
type AimReticleParts = {
	Folder: Folder,
	FillPad: Part,
	RimN: Part, RimS: Part, RimE: Part, RimW: Part,
	CellN: Part, CellS: Part, CellE: Part, CellW: Part,
	CrossX: Part, CrossZ: Part,
	LabelAnchor: Part, LabelStroke: UIStroke, LabelText: TextLabel,
}
local aimReticle: AimReticleParts? = nil
local lastAimCol = 5; local lastAimRow = 3

local function destroyAimReticle()
	if aimReticle and aimReticle.Folder then aimReticle.Folder:Destroy() end
	aimReticle = nil
end

local function ensureAimReticle(): AimReticleParts
	if aimReticle and aimReticle.Folder and aimReticle.Folder.Parent == Workspace then return aimReticle end
	destroyAimReticle()
	local f = Instance.new("Folder"); f.Name = "ProtoCh1_AimReticle"; f.Parent = Workspace
	local function mkP(nm: string, tr: number): Part
		local p = Instance.new("Part"); p.Name = nm; p.Material = Enum.Material.Neon; p.Transparency = tr
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; p.Parent = f
		return p
	end
	local anchor = mkP("LabelAnchor", 1); anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromOffset(250, 32); bb.StudsOffset = Vector3.new(0, 2.0, 0); bb.AlwaysOnTop = true; bb.Parent = anchor
	local pill = Instance.new("Frame"); pill.Size = UDim2.fromScale(1, 1); pill.BackgroundColor3 = Color3.fromRGB(14, 18, 28); pill.BackgroundTransparency = 0.14; pill.BorderSizePixel = 0; pill.Parent = bb
	local cr = Instance.new("UICorner"); cr.CornerRadius = UDim.new(0, 7); cr.Parent = pill
	local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(255, 118, 36); st.Thickness = 1.8; st.Parent = pill
	local lbl = Instance.new("TextLabel"); lbl.Size = UDim2.new(1, -12, 1, 0); lbl.Position = UDim2.fromOffset(6, 0); lbl.BackgroundTransparency = 1
	lbl.FontFace = Font.fromEnum(Enum.Font.GothamBlack); lbl.TextSize = 12; lbl.TextColor3 = Color3.new(1, 1, 1); lbl.TextStrokeTransparency = 0.3; lbl.Parent = pill

	aimReticle = {
		Folder = f, FillPad = mkP("AoEFillPad", 0.72),
		RimN = mkP("RimN", 0.08), RimS = mkP("RimS", 0.08), RimE = mkP("RimE", 0.08), RimW = mkP("RimW", 0.08),
		CellN = mkP("CellN", 0.12), CellS = mkP("CellS", 0.12), CellE = mkP("CellE", 0.12), CellW = mkP("CellW", 0.12),
		CrossX = mkP("CrossX", 0.10), CrossZ = mkP("CrossZ", 0.10),
		LabelAnchor = anchor, LabelStroke = st, LabelText = lbl,
	}
	return aimReticle :: AimReticleParts
end

-- Analytic Ray-Plane intersection against Y = BOARD_PLANE_Y (0.50) using ViewportPointToRay (ZERO dead spots!)
local function raycastBoardPlane(): (Vector3?, number?, number?)
	local cam = Workspace.CurrentCamera; if not cam then return nil, nil, nil end
	local mp = UserInputService:GetMouseLocation()
	local r = cam:ViewportPointToRay(mp.X, mp.Y)
	if math.abs(r.Direction.Y) < 1e-4 then return nil, nil, nil end
	local t = (BOARD_PLANE_Y - r.Origin.Y) / r.Direction.Y
	if t <= 0 or t > 400 then return nil, nil, nil end
	local hitPos = r.Origin + r.Direction * t
	local c, row = ProtoConfig.WorldToCell(hitPos)
	return hitPos, c, row
end

local function resolveAimCell(): (number, number)
	local hitPos, c, row = raycastBoardPlane()
	if c and row then
		lastAimCol = c; lastAimRow = row; return c, row
	end
	if hitPos then
		-- Clamp smoothly if cursor is within 6 studs of board edge while aiming
		local halfW = ProtoConfig.BOARD_WIDTH * 0.5 + 6
		local halfD = ProtoConfig.BOARD_DEPTH * 0.5 + 6
		local lx = hitPos.X - ProtoConfig.MAP_ORIGIN.X
		local lz = hitPos.Z - ProtoConfig.MAP_ORIGIN.Z
		if math.abs(lx) <= halfW and math.abs(lz) <= halfD then
			local cc = math.clamp(math.floor(lx / ProtoConfig.CELL_PITCH + ProtoConfig.GRID_COLS * 0.5) + 1, 1, ProtoConfig.GRID_COLS)
			local cr = math.clamp(math.floor(lz / ProtoConfig.CELL_PITCH + ProtoConfig.GRID_ROWS * 0.5) + 1, 1, ProtoConfig.GRID_ROWS)
			lastAimCol = cc; lastAimRow = cr; return cc, cr
		end
	end
	return lastAimCol, lastAimRow
end

local function updateAimReticle(now: number)
	if not aimingSlot or not latestState or latestState.InArena ~= true then
		destroyAimReticle(); return
	end
	local dropId = cachedHotbarIds[aimingSlot]
	local def = if dropId then ProtoConfig.BattleDrops[dropId] else nil
	if not def then destroyAimReticle(); return end

	local ret = ensureAimReticle()
	local col, row = resolveAimCell()
	local isHeal = (dropId == "EnergyOrb")
	local isAllyZone = (ProtoConfig.GetCellZone(col) == "Ally")
	local colColor = def.Color
	local pulse = 0.5 + 0.5 * math.sin(now * 6.5)

	local centerPos: Vector3
	local areaW: number; local areaD: number
	if isHeal then
		-- Full Ally Zone (Cols 1..3 = 18 x 36 studs)
		local cAlly = ProtoConfig.CellToWorld(2, 3)
		centerPos = Vector3.new(cAlly.X, 0, ProtoConfig.MAP_ORIGIN.Z)
		areaW = ProtoConfig.CELL_PITCH * 3; areaD = ProtoConfig.BOARD_DEPTH
	else
		local cw = ProtoConfig.CellToWorld(col, row)
		centerPos = Vector3.new(cw.X, 0, cw.Z)
		local span = (def.AoERadiusCells * 2 + 1) * ProtoConfig.CELL_PITCH -- 18 studs for 3x3
		areaW = span; areaD = span
	end

	-- 1) Translucent AoE Fill Pad at Y = 0.55 (cleanly ABOVE tile top 0.50!)
	ret.FillPad.Color = colColor; ret.FillPad.Transparency = 0.76 - pulse * 0.08
	ret.FillPad.Size = Vector3.new(areaW, 0.06, areaD)
	ret.FillPad.CFrame = CFrame.new(centerPos.X, 0.55, centerPos.Z)

	-- 2) 4 Bright Glowing Perimeter Frame Bars at Y = 0.60
	local rimThick = 0.36; local rimH = 0.14; local rimTr = 0.04 + (1 - pulse) * 0.12
	local hw, hd = areaW * 0.5, areaD * 0.5
	for _, rp in ipairs({
		{ ret.RimN, Vector3.new(areaW + rimThick, rimH, rimThick), Vector3.new(centerPos.X, 0.60, centerPos.Z - hd) },
		{ ret.RimS, Vector3.new(areaW + rimThick, rimH, rimThick), Vector3.new(centerPos.X, 0.60, centerPos.Z + hd) },
		{ ret.RimE, Vector3.new(rimThick, rimH, areaD + rimThick), Vector3.new(centerPos.X + hw, 0.60, centerPos.Z) },
		{ ret.RimW, Vector3.new(rimThick, rimH, areaD + rimThick), Vector3.new(centerPos.X - hw, 0.60, centerPos.Z) },
	}) do
		local p = rp[1] :: Part; p.Color = colColor; p.Transparency = rimTr; p.Size = rp[2] :: Vector3; p.CFrame = CFrame.new(rp[3] :: Vector3)
	end

	-- 3) Center Target Cell Outline & Crosshair at Y = 0.62
	local cellW = ProtoConfig.CellToWorld(col, row)
	local cx, cz = cellW.X, cellW.Z
	local cs = 5.8; local ch = 2.9; local cCol = colColor:Lerp(Color3.new(1, 1, 1), 0.45)
	for _, cp in ipairs({
		{ ret.CellN, Vector3.new(cs, 0.12, 0.22), Vector3.new(cx, 0.62, cz - ch) },
		{ ret.CellS, Vector3.new(cs, 0.12, 0.22), Vector3.new(cx, 0.62, cz + ch) },
		{ ret.CellE, Vector3.new(0.22, 0.12, cs), Vector3.new(cx + ch, 0.62, cz) },
		{ ret.CellW, Vector3.new(0.22, 0.12, cs), Vector3.new(cx - ch, 0.62, cz) },
		{ ret.CrossX, Vector3.new(2.8, 0.12, 0.26), Vector3.new(cx, 0.63, cz) },
		{ ret.CrossZ, Vector3.new(0.26, 0.12, 2.8), Vector3.new(cx, 0.63, cz) },
	}) do
		local p = cp[1] :: Part; p.Color = cCol; p.Size = cp[2] :: Vector3; p.CFrame = CFrame.new(cp[3] :: Vector3)
	end

	-- 4) Dynamic Floating Label (Offense vs Team Cleanse!)
	ret.LabelAnchor.CFrame = CFrame.new(cx, 2.6, cz)
	ret.LabelStroke.Color = colColor
	if dropId == "FireBomb" then
		ret.LabelText.Text = if isAllyZone then "✨ GIẢI BĂNG TEAM MÌNH! (+15% ATK)" else "🔥 NÉM LỬA (3x3) — CLICK TRÁI!"
	elseif dropId == "FrostBomb" then
		ret.LabelText.Text = if isAllyZone then "✨ DẬP CHÁY TEAM MÌNH! (+KHIÊN)" else "❄ NÉM BĂNG (3x3) — CLICK TRÁI!"
	elseif dropId == "ThunderScroll" then
		ret.LabelText.Text = "⚡ GIÁNG SÉT 3x3 (+CHOÁNG 1.5s) — CLICK TRÁI!"
	elseif dropId == "VortexOrb" then
		ret.LabelText.Text = "🌀 HÚT GOM QUÁI 5x5 (+160 DMG) — CLICK TRÁI!"
	else
		ret.LabelText.Text = "✚ HỒI MÁU + GIẢI CHOÁNG — CLICK TRÁI!"
	end
end

-- ============================================================================
-- 4B. BAG UNIT PLACEMENT MODE (PULSING CYAN ALLY ZONE + HOVER CELL AT Y = 0.56)
-- ============================================================================
type PlaceOverlayParts = {
	Folder: Folder,
	ZonePad: Part,
	CellPad: Part,
	RimN: Part, RimS: Part, RimE: Part, RimW: Part,
	LabelAnchor: Part, LabelText: TextLabel,
}
local placeOverlay: PlaceOverlayParts? = nil
local lastPlaceCol = 2; local lastPlaceRow = 3

local function destroyPlaceOverlay()
	if placeOverlay and placeOverlay.Folder then placeOverlay.Folder:Destroy() end
	placeOverlay = nil
end

local function ensurePlaceOverlay(): PlaceOverlayParts
	if placeOverlay and placeOverlay.Folder and placeOverlay.Folder.Parent == Workspace then return placeOverlay end
	destroyPlaceOverlay()
	local f = Instance.new("Folder"); f.Name = "ProtoCh1_BagPlaceOverlay"; f.Parent = Workspace
	local function mkP(nm: string, tr: number): Part
		local p = Instance.new("Part"); p.Name = nm; p.Material = Enum.Material.Neon; p.Color = Color3.fromRGB(72, 224, 255)
		p.Transparency = tr; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; p.Parent = f
		return p
	end
	local anchor = mkP("LabelAnchor", 1); anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromOffset(230, 30); bb.StudsOffset = Vector3.new(0, 2.0, 0); bb.AlwaysOnTop = true; bb.Parent = anchor
	local pill = Instance.new("Frame"); pill.Size = UDim2.fromScale(1, 1); pill.BackgroundColor3 = Color3.fromRGB(14, 22, 34); pill.BackgroundTransparency = 0.12; pill.BorderSizePixel = 0; pill.Parent = bb
	local cr = Instance.new("UICorner"); cr.CornerRadius = UDim.new(0, 7); cr.Parent = pill
	local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(72, 224, 255); st.Thickness = 1.8; st.Parent = pill
	local lbl = Instance.new("TextLabel"); lbl.Size = UDim2.new(1, -10, 1, 0); lbl.Position = UDim2.fromOffset(5, 0); lbl.BackgroundTransparency = 1
	lbl.FontFace = Font.fromEnum(Enum.Font.GothamBlack); lbl.TextSize = 12; lbl.TextColor3 = Color3.fromRGB(224, 250, 255); lbl.TextStrokeTransparency = 0.3; lbl.Parent = pill
	placeOverlay = {
		Folder = f, ZonePad = mkP("AllyZoneGlow", 0.84), CellPad = mkP("HoverCellPad", 0.66),
		RimN = mkP("RimN", 0.08), RimS = mkP("RimS", 0.08), RimE = mkP("RimE", 0.08), RimW = mkP("RimW", 0.08),
		LabelAnchor = anchor, LabelText = lbl,
	}
	return placeOverlay :: PlaceOverlayParts
end

local function resolveAllyPlaceCell(): (number, number)
	local hitPos, c, row = raycastBoardPlane()
	if c and row and c >= 1 and c <= 3 then
		lastPlaceCol = c; lastPlaceRow = row; return c, row
	end
	if hitPos then
		local lx = hitPos.X - ProtoConfig.MAP_ORIGIN.X
		local lz = hitPos.Z - ProtoConfig.MAP_ORIGIN.Z
		local cc = math.clamp(math.floor(lx / ProtoConfig.CELL_PITCH + ProtoConfig.GRID_COLS * 0.5) + 1, 1, 3)
		local cr = math.clamp(math.floor(lz / ProtoConfig.CELL_PITCH + ProtoConfig.GRID_ROWS * 0.5) + 1, 1, ProtoConfig.GRID_ROWS)
		lastPlaceCol = cc; lastPlaceRow = cr; return cc, cr
	end
	return lastPlaceCol, lastPlaceRow
end

local function updateBagPlaceOverlay(now: number)
	if not placingBagUnit or not latestState or latestState.InArena ~= true or latestState.Phase ~= "Prep" then
		destroyPlaceOverlay(); return
	end
	local ov = ensurePlaceOverlay()
	local col, row = resolveAllyPlaceCell()
	local pulse = 0.5 + 0.5 * math.sin(now * 6.0)

	-- Subtle glowing highlight over all Cyan Ally tiles (Cols 1..3)
	local zCenter = ProtoConfig.CellToWorld(2, 3)
	ov.ZonePad.Size = Vector3.new(ProtoConfig.CELL_PITCH * 3, 0.05, ProtoConfig.BOARD_DEPTH)
	ov.ZonePad.CFrame = CFrame.new(zCenter.X, 0.54, ProtoConfig.MAP_ORIGIN.Z)
	ov.ZonePad.Transparency = 0.88 - pulse * 0.08

	-- Crisp pulsing hovered Cyan cell frame at Y = 0.58
	local cw = ProtoConfig.CellToWorld(col, row)
	local cx, cz = cw.X, cw.Z
	ov.CellPad.Size = Vector3.new(5.7, 0.06, 5.7)
	ov.CellPad.CFrame = CFrame.new(cx, 0.57, cz)
	ov.CellPad.Transparency = 0.72 - pulse * 0.14
	local cs, ch = 5.9, 2.95
	for _, rp in ipairs({
		{ ov.RimN, Vector3.new(cs, 0.14, 0.28), Vector3.new(cx, 0.60, cz - ch) },
		{ ov.RimS, Vector3.new(cs, 0.14, 0.28), Vector3.new(cx, 0.60, cz + ch) },
		{ ov.RimE, Vector3.new(0.28, 0.14, cs), Vector3.new(cx + ch, 0.60, cz) },
		{ ov.RimW, Vector3.new(0.28, 0.14, cs), Vector3.new(cx - ch, 0.60, cz) },
	}) do
		local p = rp[1] :: Part; p.Size = rp[2] :: Vector3; p.CFrame = CFrame.new(rp[3] :: Vector3)
		p.Color = Color3.fromRGB(96, 232, 255); p.Transparency = 0.05 + (1 - pulse) * 0.15
	end
	ov.LabelAnchor.CFrame = CFrame.new(cx, 2.5, cz)
	ov.LabelText.Text = string.format("✨ ĐẶT %s [C%d, R%d] — CLICK!", string.upper(placingBagUnit.Name), col, row)
end

function ProtoEventsClient.CancelBagUnitPlacement()
	if placingBagUnit ~= nil then
		placingBagUnit = nil; destroyPlaceOverlay()
		if callbacks and callbacks.OnBagPlacementChanged then callbacks.OnBagPlacementChanged(nil) end
	end
end

function ProtoEventsClient.BeginBagUnitPlacement(bagUnit: ProtoConfig.BagUnitEntry?)
	if not bagUnit or not latestState or latestState.InArena ~= true or latestState.Phase ~= "Prep" then
		ProtoEventsClient.CancelBagUnitPlacement(); return
	end
	ProtoEventsClient.CancelBarricadePlacement()
	selectedAllyUid = nil
	if callbacks and callbacks.OnSelectionChanged then callbacks.OnSelectionChanged(nil) end
	placingBagUnit = bagUnit
	if callbacks and callbacks.OnBagPlacementChanged then callbacks.OnBagPlacementChanged(bagUnit) end
	updateBagPlaceOverlay(os.clock())
end

-- ============================================================================
-- 4C. FLOOR 2 BARRICADE PLACEMENT MODE (COLS 2..5 PREVIEW GHOST + REMOVE)
-- ============================================================================
type BarricadeOverlayParts = {
	Folder: Folder,
	ZonePad: Part,
	GhostBox: Part,
	RimN: Part, RimS: Part, RimE: Part, RimW: Part,
	LabelAnchor: Part, LabelStroke: UIStroke, LabelText: TextLabel,
}
local barOverlay: BarricadeOverlayParts? = nil
local lastBarCol = 4; local lastBarRow = 3

local function destroyBarricadeOverlay()
	if barOverlay and barOverlay.Folder then barOverlay.Folder:Destroy() end
	barOverlay = nil
end

local function ensureBarricadeOverlay(): BarricadeOverlayParts
	if barOverlay and barOverlay.Folder and barOverlay.Folder.Parent == Workspace then return barOverlay end
	destroyBarricadeOverlay()
	local f = Instance.new("Folder"); f.Name = "ProtoCh1_BarricadeOverlay"; f.Parent = Workspace
	local function mkP(nm: string, tr: number): Part
		local p = Instance.new("Part"); p.Name = nm; p.Material = Enum.Material.Neon; p.Color = Color3.fromRGB(72, 232, 138)
		p.Transparency = tr; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; p.Parent = f
		return p
	end
	local anchor = mkP("LabelAnchor", 1); anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromOffset(250, 32); bb.StudsOffset = Vector3.new(0, 3.6, 0); bb.AlwaysOnTop = true; bb.Parent = anchor
	local pill = Instance.new("Frame"); pill.Size = UDim2.fromScale(1, 1); pill.BackgroundColor3 = Color3.fromRGB(14, 22, 32); pill.BackgroundTransparency = 0.10; pill.BorderSizePixel = 0; pill.Parent = bb
	local cr = Instance.new("UICorner"); cr.CornerRadius = UDim.new(0, 7); cr.Parent = pill
	local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(72, 232, 138); st.Thickness = 1.8; st.Parent = pill
	local lbl = Instance.new("TextLabel"); lbl.Size = UDim2.new(1, -10, 1, 0); lbl.Position = UDim2.fromOffset(5, 0); lbl.BackgroundTransparency = 1
	lbl.FontFace = Font.fromEnum(Enum.Font.GothamBlack); lbl.TextSize = 12; lbl.TextColor3 = Color3.new(1, 1, 1); lbl.TextStrokeTransparency = 0.3; lbl.Parent = pill
	barOverlay = {
		Folder = f, ZonePad = mkP("BarricadeZoneGlow", 0.86), GhostBox = mkP("BarricadeGhost", 0.52),
		RimN = mkP("RimN", 0.08), RimS = mkP("RimS", 0.08), RimE = mkP("RimE", 0.08), RimW = mkP("RimW", 0.08),
		LabelAnchor = anchor, LabelStroke = st, LabelText = lbl,
	}
	return barOverlay :: BarricadeOverlayParts
end

local function hasBarricadeAtCell(col: number, row: number): boolean
	if not latestState or typeof(latestState.Barricades) ~= "table" then return false end
	for _, b in ipairs(latestState.Barricades) do
		if b.Col == col and b.Row == row then return true end
	end
	return false
end

local function resolveBarricadeCell(): (number, number)
	local hitPos, c, row = raycastBoardPlane()
	if c and row and c >= 2 and c <= 5 then
		lastBarCol = c; lastBarRow = row; return c, row
	end
	if hitPos then
		local lx = hitPos.X - ProtoConfig.MAP_ORIGIN.X
		local lz = hitPos.Z - ProtoConfig.MAP_ORIGIN.Z
		local cc = math.clamp(math.floor(lx / ProtoConfig.CELL_PITCH + ProtoConfig.GRID_COLS * 0.5) + 1, 2, 5)
		local cr = math.clamp(math.floor(lz / ProtoConfig.CELL_PITCH + ProtoConfig.GRID_ROWS * 0.5) + 1, 1, ProtoConfig.GRID_ROWS)
		lastBarCol = cc; lastBarRow = cr; return cc, cr
	end
	return lastBarCol, lastBarRow
end

local function updateBarricadeOverlay(now: number)
	if not barricadeModeArmed or not latestState or latestState.InArena ~= true or latestState.Phase ~= "Prep" or (latestState.MaxBarricades or 0) <= 0 then
		destroyBarricadeOverlay(); return
	end
	local ov = ensureBarricadeOverlay()
	local col, row = resolveBarricadeCell()
	local pulse = 0.5 + 0.5 * math.sin(now * 6.0)
	local hasExisting = hasBarricadeAtCell(col, row)
	local colTint = if hasExisting then Color3.fromRGB(248, 118, 72) else Color3.fromRGB(72, 236, 144)

	-- Highlight valid Cols 2..5 (4 columns = 24 studs wide, centered between Col 3 & Col 4)
	local c3 = ProtoConfig.CellToWorld(3, 3); local c4 = ProtoConfig.CellToWorld(4, 3)
	ov.ZonePad.Size = Vector3.new(ProtoConfig.CELL_PITCH * 4, 0.05, ProtoConfig.BOARD_DEPTH)
	ov.ZonePad.CFrame = CFrame.new((c3.X + c4.X) * 0.5, 0.54, ProtoConfig.MAP_ORIGIN.Z)
	ov.ZonePad.Color = Color3.fromRGB(244, 198, 86); ov.ZonePad.Transparency = 0.89 - pulse * 0.06

	local cw = ProtoConfig.CellToWorld(col, row)
	local cx, cz = cw.X, cw.Z
	ov.GhostBox.Size = Vector3.new(2.5, 3.1, 4.8)
	ov.GhostBox.CFrame = CFrame.new(cx, 1.65, cz)
	ov.GhostBox.Color = colTint; ov.GhostBox.Transparency = 0.56 - pulse * 0.12

	local cs, ch = 5.9, 2.95
	for _, rp in ipairs({
		{ ov.RimN, Vector3.new(cs, 0.14, 0.28), Vector3.new(cx, 0.60, cz - ch) },
		{ ov.RimS, Vector3.new(cs, 0.14, 0.28), Vector3.new(cx, 0.60, cz + ch) },
		{ ov.RimE, Vector3.new(0.28, 0.14, cs), Vector3.new(cx + ch, 0.60, cz) },
		{ ov.RimW, Vector3.new(0.28, 0.14, cs), Vector3.new(cx - ch, 0.60, cz) },
	}) do
		local p = rp[1] :: Part; p.Size = rp[2] :: Vector3; p.CFrame = CFrame.new(rp[3] :: Vector3)
		p.Color = colTint; p.Transparency = 0.05 + (1 - pulse) * 0.15
	end
	ov.LabelAnchor.CFrame = CFrame.new(cx, 2.2, cz)
	ov.LabelStroke.Color = colTint
	if hasExisting then
		ov.LabelText.Text = string.format("🔨 CLICK DỠ VẬT CẢN [C%d, R%d]", col, row)
	else
		ov.LabelText.Text = string.format("🛡 DỰNG VẬT CẢN [C%d, R%d] — CLICK!", col, row)
	end
end

function ProtoEventsClient.CancelBarricadePlacement()
	if barricadeModeArmed then
		barricadeModeArmed = false; destroyBarricadeOverlay()
		if callbacks and callbacks.OnBarricadeModeChanged then callbacks.OnBarricadeModeChanged(false) end
	end
end

function ProtoEventsClient.BeginBarricadePlacement()
	if not latestState or latestState.InArena ~= true or latestState.Phase ~= "Prep" or (latestState.MaxBarricades or 0) <= 0 then
		ProtoEventsClient.CancelBarricadePlacement(); return
	end
	ProtoEventsClient.CancelBagUnitPlacement()
	selectedAllyUid = nil
	if callbacks and callbacks.OnSelectionChanged then callbacks.OnSelectionChanged(nil) end
	barricadeModeArmed = true
	if callbacks and callbacks.OnBarricadeModeChanged then callbacks.OnBarricadeModeChanged(true) end
	updateBarricadeOverlay(os.clock())
end

function ProtoEventsClient.ToggleBarricadeMode()
	if barricadeModeArmed then ProtoEventsClient.CancelBarricadePlacement() else ProtoEventsClient.BeginBarricadePlacement() end
end

-- ============================================================================
-- 5. PHASE 3: CLEAN 3D WORLD TUTORIAL GUIDES (ZERO COLLIDING TEXT BILLBOARDS!)
-- ============================================================================
local tutActive = false; local tutStep = 0; local tutTarget = ""
local tutGuideFolder: Folder? = nil
local tutAnchorA: Part? = nil; local tutAnchorB: Part? = nil; local tutBeam: Beam? = nil
local tutChevronShaft: Part? = nil; local tutChevronL: Part? = nil; local tutChevronR: Part? = nil
local tutRingPart: Part? = nil; local tutRingInner: Part? = nil

local function destroyTutorialGuides()
	if tutGuideFolder then tutGuideFolder:Destroy() end
	tutGuideFolder = nil; tutAnchorA = nil; tutAnchorB = nil; tutBeam = nil
	tutChevronShaft = nil; tutChevronL = nil; tutChevronR = nil
	tutRingPart = nil; tutRingInner = nil
end

local function ensureTutorialFolder(): Folder
	if tutGuideFolder and tutGuideFolder.Parent == Workspace then return tutGuideFolder end
	destroyTutorialGuides()
	local f = Instance.new("Folder"); f.Name = "ProtoCh1_TutorialWorldGuides"; f.Parent = Workspace; tutGuideFolder = f
	return f
end

local function mkGuideNeon(parent: Folder, nm: string, sz: Vector3, col: Color3): Part
	local p = Instance.new("Part"); p.Name = nm; p.Size = sz; p.Color = col; p.Material = Enum.Material.Neon
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false; p.Parent = parent
	return p
end

local function setTutorialGuideModes(wantBeam: boolean, wantChevron: boolean, wantRing: boolean)
	local f = ensureTutorialFolder()
	if wantBeam then
		if not tutBeam then
			local function mkAnchor(nm: string): (Part, Attachment)
				local p = Instance.new("Part"); p.Name = nm; p.Size = Vector3.new(0.2, 0.2, 0.2); p.Transparency = 1
				p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Parent = f
				local a = Instance.new("Attachment"); a.Parent = p
				return p, a
			end
			local pA, aA = mkAnchor("GuideStart"); local pB, aB = mkAnchor("GuideEnd")
			tutAnchorA = pA; tutAnchorB = pB
			local bm = Instance.new("Beam"); bm.Name = "WorldGuideBeam"; bm.Attachment0 = aA; bm.Attachment1 = aB
			bm.Width0 = 0.85; bm.Width1 = 0.85; bm.FaceCamera = true; bm.LightEmission = 1; bm.LightInfluence = 0
			bm.TextureMode = Enum.TextureMode.Wrap; bm.TextureSpeed = 2.6; bm.Segments = 18; bm.Parent = f
			tutBeam = bm
		end
		if tutBeam then tutBeam.Enabled = true end
	elseif tutBeam then
		tutBeam.Enabled = false
	end

	if wantChevron then
		if not tutChevronShaft then
			tutChevronShaft = mkGuideNeon(f, "ChevronShaft", Vector3.new(0.45, 2.2, 0.45), Color3.fromRGB(96, 232, 255))
			tutChevronL = mkGuideNeon(f, "ChevronL", Vector3.new(0.45, 1.6, 0.45), Color3.fromRGB(255, 224, 86))
			tutChevronR = mkGuideNeon(f, "ChevronR", Vector3.new(0.45, 1.6, 0.45), Color3.fromRGB(255, 224, 86))
		end
		if tutChevronShaft then tutChevronShaft.Transparency = 0 end
		if tutChevronL then tutChevronL.Transparency = 0 end
		if tutChevronR then tutChevronR.Transparency = 0 end
	else
		if tutChevronShaft then tutChevronShaft.Transparency = 1 end
		if tutChevronL then tutChevronL.Transparency = 1 end
		if tutChevronR then tutChevronR.Transparency = 1 end
	end

	if wantRing then
		if not tutRingPart then
			local ring = mkGuideNeon(f, "GuideTargetRing", Vector3.new(0.18, 6.0, 6.0), Color3.fromRGB(255, 196, 56))
			ring.Shape = Enum.PartType.Cylinder; ring.Transparency = 0.52
			tutRingPart = ring
			local inner = mkGuideNeon(f, "GuideTargetRingInner", Vector3.new(0.22, 4.4, 4.4), Color3.fromRGB(16, 20, 32))
			inner.Shape = Enum.PartType.Cylinder; inner.Material = Enum.Material.SmoothPlastic; inner.Transparency = 0.72
			tutRingInner = inner
		end
	else
		if tutRingPart then tutRingPart.Transparency = 1 end
		if tutRingInner then tutRingInner.Transparency = 1 end
	end
end

local function positionChevron(pos: Vector3, now: number, shaftCol: Color3, wingCol: Color3)
	local spin = CFrame.Angles(0, now * 2.4, 0)
	local ctr = CFrame.new(pos) * spin
	if tutChevronShaft then tutChevronShaft.Color = shaftCol; tutChevronShaft.CFrame = ctr * CFrame.new(0, 1.1, 0) end
	if tutChevronL then tutChevronL.Color = wingCol; tutChevronL.CFrame = ctr * CFrame.new(-0.55, -0.1, 0) * CFrame.Angles(0, 0, math.rad(42)) end
	if tutChevronR then tutChevronR.Color = wingCol; tutChevronR.CFrame = ctr * CFrame.new(0.55, -0.1, 0) * CFrame.Angles(0, 0, math.rad(-42)) end
end

local function positionGroundRing(posXZ: Vector3, yPos: number, radius: number, now: number, col: Color3)
	local pulse = 1.0 + 0.12 * math.sin(now * 6.5)
	local diam = radius * 2 * pulse
	if tutRingPart then
		tutRingPart.Color = col
		tutRingPart.Size = Vector3.new(0.16, diam, diam)
		tutRingPart.Transparency = 0.42 + 0.14 * math.sin(now * 6.5)
		tutRingPart.CFrame = CFrame.new(posXZ.X, yPos, posXZ.Z) * CFrame.Angles(0, 0, math.rad(90))
	end
	if tutRingInner then
		tutRingInner.Size = Vector3.new(0.18, diam * 0.74, diam * 0.74)
		tutRingInner.Transparency = 0.78
		tutRingInner.CFrame = CFrame.new(posXZ.X, yPos + 0.02, posXZ.Z) * CFrame.Angles(0, 0, math.rad(90))
	end
end

local function updateTutorialWorldGuides(now: number, mapRoot: Instance)
	if not latestState or latestState.InArena ~= true then
		destroyTutorialGuides(); return
	end

	-- Floor 3 RaidBurn Phase: ALWAYS show 3D floor beam + bouncing flame chevron + ring to nearest unburned Bandit Structure!
	if latestState.Phase == "RaidBurn" and typeof(latestState.UnburnedStructurePositions) == "table" and #latestState.UnburnedStructurePositions > 0 then
		local lp = Players.LocalPlayer
		local hrp = lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			local bestPos: Vector3? = nil
			local bestDist = math.huge
			for _, item in ipairs(latestState.UnburnedStructurePositions) do
				if typeof(item) == "table" and typeof(item.Position) == "Vector3" then
					local d = (item.Position - hrp.Position).Magnitude
					if d < bestDist then bestDist = d; bestPos = item.Position end
				end
			end
			if bestPos then
				setTutorialGuideModes(true, true, true)
				if tutAnchorA and tutAnchorB and tutBeam then
					tutAnchorA.Position = Vector3.new(hrp.Position.X, 0.9, hrp.Position.Z)
					tutAnchorB.Position = Vector3.new(bestPos.X, 0.9, bestPos.Z)
					tutBeam.Color = ColorSequence.new(Color3.fromRGB(255, 214, 62), Color3.fromRGB(255, 76, 26))
					tutBeam.CurveSize0 = 0; tutBeam.CurveSize1 = 0; tutBeam.Width0 = 1.25; tutBeam.Width1 = 1.25
				end
				local bounce = math.sin(now * 7.2) * 0.85
				positionChevron(Vector3.new(bestPos.X, bestPos.Y + 10.5 + bounce, bestPos.Z), now, Color3.fromRGB(255, 86, 28), Color3.fromRGB(255, 224, 72))
				positionGroundRing(bestPos, 0.50, 7.2, now, Color3.fromRGB(255, 112, 36))
				return
			end
		end
	end

	if not tutActive then
		destroyTutorialGuides(); return
	end

	-- Step 3 (Prep): Bouncing 3D glowing cyan-gold downward chevron above Cyan tile (Col 2, Row 3)
	if tutTarget == "CyanGridTile" and latestState.Phase == "Prep" then
		setTutorialGuideModes(false, true, false)
		local tilePos = ProtoConfig.CellToWorld(2, 3)
		local yBase = 4.6 + math.sin(now * 6.8) * 0.75
		positionChevron(Vector3.new(tilePos.X, yBase, tilePos.Z), now, Color3.fromRGB(96, 232, 255), Color3.fromRGB(255, 224, 86))
		return
	end

	if latestState.Phase ~= "Combat" then destroyTutorialGuides(); return end
	local dyn = mapRoot:FindFirstChild("DynamicEntities")
	if not dyn then destroyTutorialGuides(); return end

	-- Step 5 (Armed Flag): 3D bouncing Red-Gold Chevron above nearest living Enemy + pulsing Target Ring
	if tutTarget == "FlagButton" and flagModeArmed then
		local lp = Players.LocalPlayer
		local hrp = lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
		local refPos = if hrp and hrp:IsA("BasePart") then hrp.Position else ProtoConfig.MAP_ORIGIN
		local bestEnemyPos: Vector3? = nil
		local bestDist = math.huge
		for _, m in ipairs(dyn:GetChildren()) do
			if m:IsA("Model") and m:GetAttribute("Team") == "Enemy" and m.PrimaryPart then
				local p = m.PrimaryPart.Position
				local d = (p - refPos).Magnitude
				if d < bestDist then bestDist = d; bestEnemyPos = p end
			end
		end
		if not bestEnemyPos then destroyTutorialGuides(); return end
		setTutorialGuideModes(false, true, true)
		local bounce = math.sin(now * 7.2) * 0.7
		positionChevron(Vector3.new(bestEnemyPos.X, bestEnemyPos.Y + 5.5 + bounce, bestEnemyPos.Z), now, Color3.fromRGB(255, 72, 62), Color3.fromRGB(255, 212, 68))
		positionGroundRing(bestEnemyPos, 0.55, 3.0, now, Color3.fromRGB(255, 86, 62))
		return
	end

	-- Step 7: Sleek glowing golden Beam arcing between Ally 1 and Ally 2 (ZERO text clutter!)
	if tutTarget == "DragTether" then
		local allies: { Vector3 } = {}
		for _, m in ipairs(dyn:GetChildren()) do
			if m:IsA("Model") and m:GetAttribute("Team") == "Ally" and m.PrimaryPart then
				table.insert(allies, m.PrimaryPart.Position)
				if #allies >= 2 then break end
			end
		end
		if #allies < 2 then destroyTutorialGuides(); return end
		setTutorialGuideModes(true, false, false)
		if tutAnchorA and tutAnchorB and tutBeam then
			tutAnchorA.Position = allies[1] + Vector3.new(0, 1.2, 0)
			tutAnchorB.Position = allies[2] + Vector3.new(0, 1.2, 0)
			tutBeam.Color = ColorSequence.new(Color3.fromRGB(255, 224, 76), Color3.fromRGB(88, 232, 255))
			tutBeam.CurveSize0 = 3.0; tutBeam.CurveSize1 = -3.0; tutBeam.Width0 = 0.9; tutBeam.Width1 = 0.9
		end
		return
	end

	-- Step 8: 3D golden floor Beam from Player's feet + bouncing Gold-Orange Chevron + pulsing Pickup Ring (Radius = 4.5)
	if tutTarget == "WorldDrop" or string.sub(tutTarget, 1, 10) == "WorldDrop:" then
		local wantDropId = string.match(tutTarget, "^WorldDrop:(.+)$")
		local dropPos: Vector3? = nil
		local fallbackPos: Vector3? = nil
		for _, ch in ipairs(dyn:GetChildren()) do
			if ch:IsA("Model") and string.sub(ch.Name, 1, 5) == "Drop_" then
				local p = ch.PrimaryPart or ch:FindFirstChildWhichIsA("BasePart", true)
				if p and p:IsA("BasePart") then
					if not fallbackPos then fallbackPos = p.Position end
					if wantDropId and (ch:GetAttribute("DropId") == wantDropId or string.find(ch.Name, "Drop_" .. wantDropId, 1, true)) then
						dropPos = p.Position; break
					end
				end
			end
		end
		dropPos = dropPos or fallbackPos
		local lp = Players.LocalPlayer
		local hrp = lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
		if not dropPos or not (hrp and hrp:IsA("BasePart")) then destroyTutorialGuides(); return end
		setTutorialGuideModes(true, true, true)
		if tutAnchorA and tutAnchorB and tutBeam then
			tutAnchorA.Position = Vector3.new(hrp.Position.X, 0.85, hrp.Position.Z)
			tutAnchorB.Position = Vector3.new(dropPos.X, 0.85, dropPos.Z)
			tutBeam.Color = ColorSequence.new(Color3.fromRGB(255, 228, 72), Color3.fromRGB(255, 138, 36))
			tutBeam.CurveSize0 = 0; tutBeam.CurveSize1 = 0; tutBeam.Width0 = 1.15; tutBeam.Width1 = 1.15
		end
		local bounce = math.sin(now * 7.2) * 0.7
		positionChevron(Vector3.new(dropPos.X, dropPos.Y + 4.2 + bounce, dropPos.Z), now, Color3.fromRGB(255, 148, 36), Color3.fromRGB(255, 228, 86))
		positionGroundRing(dropPos, 0.45, ProtoConfig.DROP_PICKUP_RADIUS or 4.5, now, Color3.fromRGB(255, 206, 56))
		return
	end

	destroyTutorialGuides()
end

function ProtoEventsClient.SetTutorialState(data: { [string]: any })
	tutActive = data.Active == true
	tutStep = tonumber(data.Step) or 0
	tutTarget = tostring(data.Target or data.Highlight or "")
	if not tutActive then destroyTutorialGuides() end
end

function ProtoEventsClient.UpdateState(st: { [string]: any })
	latestState = st
	if st.InArena == true then
		applyFloorLighting(tonumber(st.Floor) or 1)
	else
		ProtoEventsClient.RestoreOriginalLighting(); destroyAimReticle(); ProtoEventsClient.CancelBagUnitPlacement(); ProtoEventsClient.CancelBarricadePlacement(); destroyTutorialGuides()
	end
	if st.Phase ~= "Combat" and aimingSlot ~= nil then aimingSlot = nil; destroyAimReticle(); if callbacks.OnAimingSlotChanged then callbacks.OnAimingSlotChanged(nil) end end
	if st.Phase ~= "Prep" and placingBagUnit ~= nil then ProtoEventsClient.CancelBagUnitPlacement() end
	if (st.Phase ~= "Prep" or (st.MaxBarricades or 0) <= 0) and barricadeModeArmed then ProtoEventsClient.CancelBarricadePlacement() end
end
function ProtoEventsClient.UpdateHotbar(slots: { string })
	table.clear(cachedHotbarIds); for i, v in ipairs(slots) do cachedHotbarIds[i] = tostring(v) end
	if aimingSlot and not cachedHotbarIds[aimingSlot] then aimingSlot = nil; destroyAimReticle(); if callbacks.OnAimingSlotChanged then callbacks.OnAimingSlotChanged(nil) end end
end
function ProtoEventsClient.SelectUnitByUid(uid: string?) selectedAllyUid = uid; if callbacks.OnSelectionChanged then callbacks.OnSelectionChanged(uid) end end
function ProtoEventsClient.ToggleFlagMode() flagModeArmed = not flagModeArmed; if callbacks.OnFlagModeChanged then callbacks.OnFlagModeChanged(flagModeArmed) end end
function ProtoEventsClient.ToggleAimSlot(idx: number)
	if not cachedHotbarIds[idx] then return end
	aimingSlot = if aimingSlot == idx then nil else idx
	if callbacks.OnAimingSlotChanged then callbacks.OnAimingSlotChanged(aimingSlot) end
	if aimingSlot then updateAimReticle(os.clock()) else destroyAimReticle() end
end
function ProtoEventsClient.StartKeyQTE(id: string, keys: { string }, dur: number) activeQTE = { Id = id, Keys = keys, Step = 1, Deadline = os.clock() + dur } end
function ProtoEventsClient.IsQTEActive(): boolean return activeQTE ~= nil end
function ProtoEventsClient.SetEvolutionState(_d: any) end
function ProtoEventsClient.TriggerEvolutionClickFromHUD() end

local function raycastArena(): (Instance?, Vector3?)
	local cam = Workspace.CurrentCamera; if not cam then return nil, nil end
	local mp = UserInputService:GetMouseLocation()
	local r = cam:ViewportPointToRay(mp.X, mp.Y)
	local map = Workspace:FindFirstChild(ProtoConfig.WORKSPACE_FOLDER); if not map then return nil, nil end
	local p = RaycastParams.new(); p.FilterType = Enum.RaycastFilterType.Include; p.FilterDescendantsInstances = { map }
	local res = Workspace:Raycast(r.Origin, r.Direction * 240, p)
	return if res then res.Instance else nil, if res then res.Position else nil
end

local function findUnitModelFromHit(inst: Instance?): Model?
	local cur = inst
	while cur and cur ~= Workspace do
		if cur:IsA("Model") and cur:GetAttribute("UnitUid") then return cur end
		cur = cur.Parent
	end
	return nil
end

function ProtoEventsClient.Init(cbs: ClientCallbacks)
	callbacks = cbs
	UserInputService.InputBegan:Connect(function(inp: InputObject, gp: boolean)
		if gp or not latestState or latestState.InArena ~= true then return end
		if inp.UserInputType == Enum.UserInputType.Keyboard then
			if inp.KeyCode == Enum.KeyCode.Space then callbacks.ReportShockwaveDodge(); return end
			if activeQTE then
				local expected = activeQTE.Keys[activeQTE.Step]
				if inp.KeyCode.Name == expected then
					activeQTE.Step += 1
					if callbacks.OnQTEProgress then callbacks.OnQTEProgress(activeQTE.Step, false) end
					if activeQTE.Step > #activeQTE.Keys then
						local id = activeQTE.Id; activeQTE = nil
						if callbacks.OnQTEClosed then callbacks.OnQTEClosed() end
						callbacks.SubmitKeyQTEResult(id, true)
					end
				elseif inp.KeyCode == Enum.KeyCode.Q or inp.KeyCode == Enum.KeyCode.E or inp.KeyCode == Enum.KeyCode.R then
					if callbacks.OnQTEProgress then callbacks.OnQTEProgress(activeQTE.Step, true) end
				end
				return
			end
			if inp.KeyCode == Enum.KeyCode.One then ProtoEventsClient.ToggleAimSlot(1)
			elseif inp.KeyCode == Enum.KeyCode.Two then ProtoEventsClient.ToggleAimSlot(2)
			elseif inp.KeyCode == Enum.KeyCode.Three then ProtoEventsClient.ToggleAimSlot(3)
			elseif inp.KeyCode == Enum.KeyCode.Escape then
				if barricadeModeArmed then ProtoEventsClient.CancelBarricadePlacement()
				elseif placingBagUnit ~= nil then ProtoEventsClient.CancelBagUnitPlacement()
				elseif aimingSlot ~= nil then aimingSlot = nil; destroyAimReticle(); if callbacks.OnAimingSlotChanged then callbacks.OnAimingSlotChanged(nil) end end
			end
		elseif inp.UserInputType == Enum.UserInputType.MouseButton1 then
			if barricadeModeArmed and latestState.Phase == "Prep" then
				local c, r = resolveBarricadeCell()
				if hasBarricadeAtCell(c, r) then
					if callbacks.RemoveBarricade then callbacks.RemoveBarricade(c, r) end
				else
					if callbacks.PlaceBarricade then callbacks.PlaceBarricade(c, r) end
				end
				return
			end
			if placingBagUnit ~= nil and latestState.Phase == "Prep" then
				local c, r = resolveAllyPlaceCell()
				local guid = placingBagUnit.GUID
				ProtoEventsClient.CancelBagUnitPlacement()
				if callbacks.DeployBagUnit then callbacks.DeployBagUnit(guid, c, r) end
				return
			end
			if aimingSlot then
				local c, r = resolveAimCell()
				local slot = aimingSlot; aimingSlot = nil; destroyAimReticle()
				if callbacks.OnAimingSlotChanged then callbacks.OnAimingSlotChanged(nil) end
				callbacks.CastHotbarDrop(slot, c, r); return
			end
			local hit, pos = raycastArena()
			local um = findUnitModelFromHit(hit)
			if um then
				local team = tostring(um:GetAttribute("Team")); local uid = tostring(um:GetAttribute("UnitUid"))
				if team == "Ally" then
					if latestState.Phase == "Prep" then ProtoEventsClient.SelectUnitByUid(uid)
					elseif latestState.Phase == "Combat" then draggingAllyUid = uid end
					return
				elseif team == "Enemy" and flagModeArmed and latestState.Phase == "Combat" then
					flagModeArmed = false; if callbacks.OnFlagModeChanged then callbacks.OnFlagModeChanged(false) end
					callbacks.PlaceTargetFlag(uid); return
				end
			end
			if latestState.Phase == "Prep" and selectedAllyUid and pos then
				local c, r = ProtoConfig.WorldToCell(pos)
				if c and r and ProtoConfig.GetCellZone(c) == "Ally" then
					callbacks.MoveUnitToCell(selectedAllyUid, c, r)
					ProtoEventsClient.SelectUnitByUid(nil)
				end
			end
		elseif inp.UserInputType == Enum.UserInputType.MouseButton2 then
			if barricadeModeArmed then ProtoEventsClient.CancelBarricadePlacement(); return end
			if placingBagUnit ~= nil then ProtoEventsClient.CancelBagUnitPlacement(); return end
			if aimingSlot ~= nil then
				aimingSlot = nil; destroyAimReticle(); if callbacks.OnAimingSlotChanged then callbacks.OnAimingSlotChanged(nil) end; return
			end
			if latestState.Phase == "Combat" then
				local hit = raycastArena()
				local um = findUnitModelFromHit(hit)
				if um and tostring(um:GetAttribute("Team")) == "Enemy" then callbacks.PlaceTargetFlag(tostring(um:GetAttribute("UnitUid"))) end
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(inp: InputObject)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 and draggingAllyUid then
			local src = draggingAllyUid; draggingAllyUid = nil
			local hit = raycastArena(); local um = findUnitModelFromHit(hit)
			if um and tostring(um:GetAttribute("Team")) == "Ally" then
				local tgt = tostring(um:GetAttribute("UnitUid"))
				if tgt ~= src then callbacks.TransferEnergyTether(src, tgt) end
			end
		end
	end)

	local cachedMapRef: Instance? = nil
	local cachedWindmillHubs: { BasePart } = {}
	RunService.RenderStepped:Connect(function(dt: number)
		local map = Workspace:FindFirstChild(ProtoConfig.WORKSPACE_FOLDER)
		if map ~= cachedMapRef then
			cachedMapRef = map
			table.clear(cachedWindmillHubs)
			if map then
				for _, d in ipairs(map:GetDescendants()) do
					if d:IsA("BasePart") and d:GetAttribute("SpinWindmillHub") == true then
						table.insert(cachedWindmillHubs, d)
					end
				end
			end
		end
		if map and latestState and latestState.InArena == true then
			local now = os.clock()
			for _, hub in ipairs(cachedWindmillHubs) do
				if hub and hub.Parent then
					hub.CFrame = hub.CFrame * CFrame.Angles(0, 0, dt * 0.75)
				end
			end
			stepUnitMotor6DAnimations(now, map)
			if aimingSlot ~= nil then updateAimReticle(now) end
			if placingBagUnit ~= nil then updateBagPlaceOverlay(now) end
			if barricadeModeArmed then updateBarricadeOverlay(now) end
			updateTutorialWorldGuides(now, map)
		end
	end)
end

return ProtoEventsClient