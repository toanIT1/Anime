--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TacticalRoster = require(ReplicatedStorage.Shared.TacticalRoster)
local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)
local ClientVisuals = script.Parent.Parent
local UnitSkillVFXEngine = require(ClientVisuals.UnitSkillVFXEngine)
local VFXToolkit = require(ClientVisuals.VFXToolkit)

local PACK_UNITS = { "Gojo", "Goku", "Aizen", "Muzan", "Sukuna", "Saitama" }
local MASKS = { "OrbitFilament", "BeamLattice", "MirrorShard", "ThornVein", "CutSeal", "PressureRidge" }
local SkillPack8B = {}

function SkillPack8B.Run(): { Passed: number, Failed: number, Errors: { string } }
	local passed, failed = 0, 0
	local errors: { string } = {}
	local function check(cond: boolean, msg: string)
		if cond then passed += 1 else failed += 1; table.insert(errors, msg) end
	end

	for _, maskKey in ipairs(MASKS) do
		local tex = VFXAssets.GetMaskTexture(maskKey)
		check(type(tex) == "string" and tex ~= "", "Mask fallback empty: " .. maskKey)
	end

	local tmp = Instance.new("Folder")
	tmp.Name = "SkillPack8B_QA"
	tmp.Parent = workspace

	for _, uid in ipairs(PACK_UNITS) do
		check(UnitSkillVFXEngine.IsSupportedUnit(uid), "Unit not registered: " .. uid)
		local expectedDur = TacticalRoster[uid].Skill.Duration
		local gotDur = UnitSkillVFXEngine.GetSkillDuration(uid)
		check(math.abs(gotDur - expectedDur) < 0.001, "Duration mismatch for " .. uid)
		local pose, hy, lz = UnitSkillVFXEngine.ComputeGojoSkillPose(uid, gotDur * 0.5, 1.0)
		check(pose ~= nil and hy == hy and lz == lz, "Invalid pose for " .. uid)
		local scope = VFXToolkit.CreateVisualScope("QA_8B_" .. uid)
		UnitSkillVFXEngine.PlayGojoSkillVFX({
			UnitId = uid,
			VFXFolder = tmp,
			StartPos = Vector3.zero,
			FacingYaw = 0,
			TargetPos = Vector3.new(0, 0, -10),
			RigScale = 1.0,
			SoleOffsetY = 2.5,
			HeadTopOffsetY = 2.5,
			IsLocal = false,
			VFXScope = scope,
			CastId = "qa8b_" .. uid,
			BattleId = 802,
		})
		scope.Cancel()
		check(scope.GetCount() == 0, "Scope leak for " .. uid)
	end

	-- Cumulative 26/26 roster check
	local registered = UnitSkillVFXEngine.GetRegisteredUnitIds()
	check(#registered == 26, "Expected 26/26 registered skills, got " .. tostring(#registered))
	for uid in pairs(TacticalRoster) do
		check(UnitSkillVFXEngine.IsSupportedUnit(uid), "Missing cumulative skill: " .. uid)
	end

	tmp:Destroy()
	return { Passed = passed, Failed = failed, Errors = errors }
end

return SkillPack8B
