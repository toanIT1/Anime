--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local SkillAndReviveService = {}

local services: Types.ServiceRegistry
local started = false

function SkillAndReviveService.TriggerUnitUltimate(
	player: Player,
	unitGUID: string,
	targetEnemyUID: string?,
	_targetPos: Vector3?,
	_tempSoulLevels: number?,
	_runHPPct: number?,
	_runSpeedPct: number?,
	_runCritBonus: number?,
	_aoeScaleMult: number?
)
	services.CombatService.CastUltimate(player, unitGUID, targetEnemyUID)
end

function SkillAndReviveService.KnockOutUnit(player: Player, unitGUID: string)
	local squadStates = services.CombatService.GetSquadRuntimeStates(player)
	if not squadStates then
		return
	end

	local state = squadStates[unitGUID]
	if not state or state.IsKnockedOut then
		return
	end

	-- In Tower mode, knocked-out units stay down until floor ends (100% HP auto-restored on clear)
	state.IsKnockedOut = true
	state.CurrentHP = 0
	state.ShieldHP = 0
	state.AttackCounter = 0
end

function SkillAndReviveService.InstantReviveAllUnits(player: Player)
	local squadStates = services.CombatService.GetSquadRuntimeStates(player)
	if not squadStates then
		return
	end

	for _, state in pairs(squadStates) do
		state.IsKnockedOut = false
		state.CurrentHP = state.MaxHP
		state.ShieldHP = 0
		state.AttackCounter = 0
	end
end

function SkillAndReviveService.Init(registry: Types.ServiceRegistry)
	services = registry
end

function SkillAndReviveService.Start()
	if started then
		return
	end
	started = true
end

return SkillAndReviveService
