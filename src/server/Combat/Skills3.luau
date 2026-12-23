--!strict
local Combat = require("./CombatResolver")
local Passive = require("./PassiveEngine")
local R = require("./RuleSupport")
local Passives3 = require("./Passives3")

type Actor = Combat.Actor
type State = Combat.State
type CastState = Combat.CastState

local S = {}

-- Per-cast transient state (cleared on battle teardown).
local chainState: { [string]: { Visited: { [string]: boolean }, LastX: number, LastZ: number, LastTarget: string? } } = {}
local garouGuardStart: { [string]: { Until: number, Prevented: number } } = {}

function S.ClearBattle(_battleId: number)
	table.clear(chainState)
	table.clear(garouGuardStart)
end

local function containedEnemies(s: State, cast: CastState, source: Actor): { Actor }
	local out: { Actor } = {}
	for _, key in s.Keys do
		local e = s.Actors[key]
		if e and e.Side ~= source.Side and e.HP > 0 and Combat.Contains(cast, source, e) then
			table.insert(out, e)
		end
	end
	table.sort(out, function(a: Actor, b: Actor): boolean
		return a.Key < b.Key
	end)
	return out
end

-- Killua: Thunder Circuit — MultiHitBarrage chain R13.
-- Hits 1-4: 0.75x jump to nearest unvisited enemy in R13 (reset visited when exhausted).
-- Hit 5: 1.3x + Stun 0.7s on last target.
local function thunderCircuit(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	local st = chainState[cast.CastId]
	if not st then
		st = { Visited = {}, LastX = cast.AimX, LastZ = cast.AimZ, LastTarget = cast.Target }
		chainState[cast.CastId] = st
	end
	if index == 5 then
		local last = if st.LastTarget then s.Actors[st.LastTarget] else nil
		if last and last.HP > 0 then
			local res = R.Strike(s, cast, last, index, 1.3)
			if res.Applied and last.HP > 0 then
				R.Give(s, source, last, "Stun", 0, 0.7, "ThunderCircuitStun", 1)
			end
		end
		chainState[cast.CastId] = nil
		return
	end
	local pool = R.List(s, "Enemy", st.LastX, st.LastZ, 13)
	if #pool == 0 then
		pool = R.List(s, "Enemy", cast.OriginX, cast.OriginZ, 13)
	end
	if #pool == 0 then
		return
	end
	local pick: Actor? = nil
	for _, e in pool do
		if not st.Visited[e.Key] then
			pick = e
			break
		end
	end
	if not pick then
		table.clear(st.Visited)
		pick = pool[1]
	end
	st.Visited[pick.Key] = true
	st.LastX = pick.X
	st.LastZ = pick.Z
	st.LastTarget = pick.Key
	R.Strike(s, cast, pick, index, 0.75)
end

-- KanekiKen: Ravenous Bloom — CircleAoE self R15.
-- Hit 1: 0.9x + pull 1 tile. Hit 2: 1.1x. Hit 3: 2.0x + heal 20% of hit 3 HP dmg (cap 25% MaxHP).
local function ravenousBloom(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	local mult = if index == 1 then 0.9 elseif index == 2 then 1.1 else 2.0
	local totalHP = 0
	for _, t in R.List(s, "Enemy", cast.OriginX, cast.OriginZ, 15) do
		local res = R.Strike(s, cast, t, index, mult)
		if index == 1 and res.Applied and t.HP > 0 then
			R.Move(s, t, cast.OriginX, cast.OriginZ, -1)
		end
		if index == 3 and res.Applied then
			totalHP += res.HPRemoved
		end
	end
	if index == 3 and totalHP > 0 then
		Combat.Heal(s, source.Key, source.Key, math.min(totalHP * 0.20, source.MaxHP * 0.25))
	end
end

-- Dio: The World — Domain self R20.
-- Hit 1: TimeStop 1.55s. Hits 2-4: 0.9x (stored by StatusEffectSystem/Resolver during TimeStop, or immediate if resisted).
-- Hit 5: 2.1x.
local function theWorld(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	local targets = R.List(s, "Enemy", cast.OriginX, cast.OriginZ, 20)
	if index == 1 then
		for _, t in targets do
			R.Give(s, source, t, "TimeStop", 0, 1.55, "TheWorldTimeStop", 1)
		end
		return
	end
	local mult = if index == 5 then 2.1 else 0.9
	for _, t in targets do
		R.Strike(s, cast, t, index, mult)
	end
end

-- Vegeta: Final Flash — Line 42 x 9.
-- Hits 1-4: 0.8x (hit 1 shreds 20% Armor 4s). Hit 5: 2.0x.
local function finalFlash(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	local mult = if index == 5 then 2.0 else 0.8
	for _, t in containedEnemies(s, cast, source) do
		local res = R.Strike(s, cast, t, index, mult)
		if index == 1 and res.Applied and t.HP > 0 then
			R.Give(s, source, t, "ArmorShred", 0.20, 4, "FinalFlashShred", 1)
		end
	end
end

-- Akainu: Meteor Volcano — CircleAoE target R16.
-- Hits 1-3: 1.3x, 1.4x, 1.9x. Final eruption creates 5-cell magma pool for 5s.
local function meteorVolcano(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	local mult = if index == 1 then 1.3 elseif index == 2 then 1.4 else 1.9
	for _, t in R.List(s, "Enemy", cast.AimX, cast.AimZ, 16) do
		R.Strike(s, cast, t, index, mult)
	end
	if index == 3 then
		Passives3.AddAkainuMagmaPool(s, source, cast.AimX, cast.AimZ, 5)
	end
end

-- Garou: Flowing Counter — SelfBuff then Cone 15 x 110 deg.
-- Hit 1: 55% DR + Unstoppable for 1.3s.
-- Hit 2: Counter for 3.6x + min(2 * prevented, 2 * SnapshotATK).
local function flowingCounter(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	if index == 1 then
		R.Give(s, source, source, "DamageReduction", 0.55, 1.3, "FlowingCounterDR", 1)
		R.Give(s, source, source, "Unstoppable", 1, 1.3, "FlowingCounterUnstop", 1)
		local record = { Until = s.Now + 1.3, Prevented = 0 }
		garouGuardStart[cast.CastId] = record
		Passive.Register(s.Passive, source.Key, {
			Id = "FlowingGuard_" .. cast.CastId,
			Name = "Flowing Guard",
			Description = "",
			Hooks = { "OnDamageTaken" },
		}, function(_owner, hook, c)
			if hook == "OnDamageTaken" and c.Stage == "After" and c.Target == source.Key and c.Result then
				if s.Now <= record.Until then
					record.Prevented += c.Result.Prevented
				end
			end
		end)
		return
	end
	local record = garouGuardStart[cast.CastId]
	local bonus = if record then math.min(record.Prevented * 2, cast.SnapshotATK * 2) else 0
	garouGuardStart[cast.CastId] = nil
	local coneSpec: typeof(cast.Spec) = {
		Id = cast.Spec.Id,
		Name = cast.Spec.Name,
		Description = cast.Spec.Description,
		Shape = "Cone",
		Duration = cast.Spec.Duration,
		HitTimings = cast.Spec.HitTimings,
		Hits = cast.Spec.Hits,
		Length = 15,
		AngleDeg = 110,
	}
	local coneCast: CastState = table.clone(cast)
	coneCast.Spec = coneSpec
	for _, t in containedEnemies(s, coneCast, source) do
		R.Strike(s, cast, t, index, 3.6, bonus)
	end
end

-- MajinBuu: Elastic Cataclysm — CircleAoE self R16.
-- Hit 1: Pull 1 tile + 0.9x. Hit 2: 1.2x. Hit 3: 2.1x + Shield allies in R16 for 12% MaxHP (5s).
local function elasticCataclysm(s: State, cast: CastState, index: number)
	local source = s.Actors[cast.Source]
	if not source then
		return
	end
	local mult = if index == 1 then 0.9 elseif index == 2 then 1.2 else 2.1
	for _, t in R.List(s, "Enemy", cast.OriginX, cast.OriginZ, 16) do
		if index == 1 then
			R.Move(s, t, cast.OriginX, cast.OriginZ, -1)
		end
		R.Strike(s, cast, t, index, mult)
	end
	if index == 3 then
		for _, a in R.List(s, "Unit", cast.OriginX, cast.OriginZ, 16) do
			R.Give(s, source, a, "Shield", math.round(a.MaxHP * 0.12), 5, "BuuShield", 1)
		end
	end
end

local PULSES: { [string]: (State, CastState, number) -> () } = {
	Skill_Killua = thunderCircuit,
	Skill_KanekiKen = ravenousBloom,
	Skill_Dio = theWorld,
	Skill_Vegeta = finalFlash,
	Skill_Akainu = meteorVolcano,
	Skill_Garou = flowingCounter,
	Skill_MajinBuu = elasticCataclysm,
}

function S.Pulse(s: State, cast: CastState, index: number)
	local fn = PULSES[cast.SkillId]
	if fn then
		fn(s, cast, index)
	end
end

return S
