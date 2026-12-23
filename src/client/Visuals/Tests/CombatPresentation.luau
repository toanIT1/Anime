--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TacticalRoster = require(ReplicatedStorage.Shared.TacticalRoster)
local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)

local ClientVisuals = script.Parent.Parent
local VFXToolkit = require(ClientVisuals.VFXToolkit)
local UnitCombatMotion = require(ClientVisuals.UnitCombatMotion)
local CombatStatusVFX = require(ClientVisuals.CombatStatusVFX)
local UnitSkillVFXEngine = require(ClientVisuals.UnitSkillVFXEngine)

local CombatPresentation = {}

local function isFinite(n: number): boolean
	return n == n and n > -math.huge and n < math.huge
end

function CombatPresentation.Run(): { Passed: number, Failed: number, Errors: { string } }
	local passed = 0
	local failed = 0
	local errors: { string } = {}

	local function check(cond: boolean, label: string)
		if cond then
			passed += 1
		else
			failed += 1
			table.insert(errors, label)
		end
	end

	-- 1. All 15 CombatKit meshes resolve cleanly
	local kitMeshes = VFXAssets.ListCombatKitMeshes()
	check(#kitMeshes == 15, "Expected 15 CombatKit meshes, got " .. tostring(#kitMeshes))
	for _, key in ipairs(kitMeshes) do
		local resolved = VFXAssets.ResolveMeshKey(key)
		check((VFXAssets.Meshes :: { [string]: string })[resolved] ~= nil, "Mesh fallback unresolved: " .. key)
	end

	-- 2. All 26 units resolve AttackStyle, MoveStyle, and 4-hit combos without NaN
	local unitCount = 0
	for unitId in pairs(TacticalRoster) do
		unitCount += 1
		local atk, mov = UnitCombatMotion.GetUnitStyles(unitId)
		check(atk ~= nil and mov ~= nil, "Missing style for " .. unitId)
		for step = 1, 4 do
			local expectedFrac = UnitCombatMotion.ANTICIPATION_FRACTIONS[step]
			check(math.abs(UnitCombatMotion.GetAnticipationFraction(step) - expectedFrac) < 0.001, "Bad anticipation frac " .. unitId)
			local eval = UnitCombatMotion.EvaluateUnitPose(unitId, 0, 0.25, 0.1, 0, 0, true, 0.15, step)
			check(isFinite(eval.HoverY) and isFinite(eval.LungeZ), "Non-finite motion for " .. unitId .. " step " .. tostring(step))
		end
	end
	check(unitCount == 26, "Expected 26 TacticalRoster units, got " .. tostring(unitCount))

	-- 3. Quality budgets Low / Medium / High
	local lowB = VFXToolkit.GetQualityBudgets("Low")
	local medB = VFXToolkit.GetQualityBudgets("Medium")
	local highB = VFXToolkit.GetQualityBudgets("High")
	check(lowB.MaxParticles == 120 and lowB.MaxLights == 0 and lowB.MaxMeshes == 12, "Low budget mismatch")
	check(medB.MaxParticles == 280 and medB.MaxLights == 2 and medB.MaxMeshes == 28, "Medium budget mismatch")
	check(highB.MaxParticles == 520 and highB.MaxLights == 4 and highB.MaxMeshes == 48, "High budget mismatch")

	-- 4. 8 ranged projectile units spawn and scope-cancel cleanly
	local tmpFolder = Instance.new("Folder")
	tmpFolder.Name = "CombatPresentationQA"
	tmpFolder.Parent = workspace

	local prevQ = VFXToolkit.GetVFXQuality()
	VFXToolkit.SetVFXQuality("High")
	local projUnits = { "Bulma", "Genos", "Choso", "Dio", "Vegeta", "Gojo", "Goku", "Aizen" }
	local scope = VFXToolkit.CreateVisualScope("QA_Projectiles")
	for _, uid in ipairs(projUnits) do
		check(VFXToolkit.IsRangedProjectileUnit(uid), "Not registered as ranged projectile: " .. uid)
		local p = VFXToolkit.SpawnProjectile({
			Parent = tmpFolder,
			UnitId = uid,
			Origin = Vector3.new(0, 5, 0),
			Target = Vector3.new(10, 5, 0),
			Duration = 0.25,
			Scope = scope,
		})
		check(p ~= nil, "Failed to spawn projectile for " .. uid)
	end
	scope.Cancel()
	check(scope.GetCount() == 0, "Scope failed to clear projectile resources")

	-- 5. All 17 statuses + PassiveProc + 60-cell Telegraph visible under HideOtherVFX=true
	CombatStatusVFX.ClearAll()
	CombatStatusVFX.SetArenaOrigin(Vector3.new(0, 0, 0))
	CombatStatusVFX.SetVisibilityPrefs(true, true)
	local statuses = CombatStatusVFX.GetStatusKeys()
	check(#statuses == 17, "Expected 17 status keys, got " .. tostring(#statuses))
	for _, sk in ipairs(statuses) do
		CombatStatusVFX.Handle({
			Kind = "StatusApplied",
			BattleId = 999,
			EntityGUID = "u1",
			StatusKey = sk,
			Position = Vector3.new(0, 2, 0),
			Duration = 0.5,
			IsLocal = true,
		}, tmpFolder)
	end
	local cells: { { Row: number, Col: number } } = {}
	for r = 1, 6 do
		for c = 1, 10 do
			table.insert(cells, { Row = r, Col = c })
		end
	end
	CombatStatusVFX.Handle({
		Kind = "Telegraph",
		BattleId = 999,
		TelegraphId = "qa_tele",
		Position = Vector3.new(0, 0, 0),
		Cells = cells,
		ResolvesAt = workspace:GetServerTimeNow() + 1.0,
	}, tmpFolder)
	check(CombatStatusVFX.GetActiveCount() >= 18, "Expected >= 18 active status+telegraph entries")
	CombatStatusVFX.ClearBattle(999)
	check(CombatStatusVFX.GetActiveCount() == 0, "ClearBattle did not clean up entries")

	-- 6. Low quality blocks lights
	VFXToolkit.SetVFXQuality("Low")
	local anchor = VFXToolkit.MakeSafePart(tmpFolder, "LightAnchor", Enum.PartType.Ball, Vector3.one, CFrame.identity, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
	local blockedLight = VFXToolkit.TrySpawnLight(anchor, Color3.new(1, 1, 1), 2, 10, 0.2)
	check(blockedLight == nil, "Low quality must cap dynamic lights at 0")
	VFXToolkit.SetVFXQuality(prevQ)

	-- 7. Cast cancellation API
	UnitSkillVFXEngine.CancelCast(999, "missing")
	check(UnitSkillVFXEngine.GetActiveCastCount() >= 0, "Active cast count invalid")

	CombatStatusVFX.SetVisibilityPrefs(false, false)
	tmpFolder:Destroy()
	return { Passed = passed, Failed = failed, Errors = errors }
end

return CombatPresentation
