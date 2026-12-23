--!strict
-- Unified dispatcher for all 26 unit passives and 26 skills. Pure CLI-compatible.

local Types = require("./CombatTypes")
local Combat = require("./CombatResolver")
local Passives1 = require("./Passives1")
local Passives2 = require("./Passives2")
local Passives3 = require("./Passives3")
local Passives4 = require("./Passives4")
local Skills1 = require("./Skills1")
local Skills2 = require("./Skills2")
local Skills3 = require("./Skills3")
local Skills4 = require("./Skills4")

local UnitPassives = {}

local BULMA_COIN_BONUS = 0.12

function UnitPassives.Install(s: Combat.State, a: Combat.Actor, spec: Types.PassiveSpec)
	Passives1.Install(s, a, spec)
	Passives2.Install(s, a, spec)
	Passives3.Install(s, a, spec)
	Passives4.Install(s, a, spec)
end

function UnitPassives.PulseSkill(s: Combat.State, cast: Combat.CastState, index: number)
	Skills1.Pulse(s, cast, index)
	Skills2.Pulse(s, cast, index)
	Skills3.Pulse(s, cast, index)
	Skills4.Pulse(s, cast, index)
end

function UnitPassives.ClearBattle(battleId: number)
	Passives3.ClearBattle(battleId)
	Passives4.ClearBattle(battleId)
	Skills3.ClearBattle(battleId)
end

-- Deployed, owned Bulma adds +12% to base TowerCoin on combat victory, once per team even if KO'd.
function UnitPassives.GetOwnedBulmaBonus(deployedOwnedUnitIds: { string }): number
	for _, unitId in deployedOwnedUnitIds do
		if unitId == "Bulma" then
			return BULMA_COIN_BONUS
		end
	end
	return 0
end

return UnitPassives
