--!strict
-- Modular Unit Skill VFX folder registry.
-- Individual unit skill modules (up to all 50 units) are placed here as sibling
-- ModuleScripts and auto-registered by UnitSkillVFXEngine.
-- Each child ModuleScript should return a table (or array of tables):
-- {
--     UnitId = "DB_Vegeta" | UnitIds = { "DB_Vegeta", "DB_Vegeta_Evo" },
--     Duration = 3.40,
--     ComputePose = function(unitId, elapsed, dur, rigScale) -> (R15SkillPose, hoverY, lungeZ),
--     PlayVFX = function(ctx) -> (),
-- }

local SkillsRegistry: { [string]: any } = {}

return SkillsRegistry
