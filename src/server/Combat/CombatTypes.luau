--!strict
-- Type-only bridge so relative CLI requires do not evaluate Roblox paths.

if not script then
	return {}
end

local Types = require(game:GetService("ReplicatedStorage").Shared.Types)

export type AnimeSeries = Types.AnimeSeries
export type BattleSummary = Types.BattleSummary
export type PassiveHook = Types.PassiveHook
export type PassiveSpec = Types.PassiveSpec
export type Role = Types.Role
export type SkillHit = Types.SkillHit
export type SkillSpec = Types.SkillSpec
export type SkillShape = Types.SkillShape
export type StatusId = Types.StatusId
export type TargetPriority = Types.TargetPriority
export type TeamSynergy = Types.TeamSynergy
export type UnitMetrics = Types.UnitMetrics
export type RankTier = Types.RankTier
export type TowerRoomType = Types.TowerRoomType

return {}
