--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local Types = require(Shared.Types)
local Config = require(Shared.GameConfig)
local GridPathfinder = require(Shared.GridPathfinder)
local Combat = require(script.Parent.CombatResolver)
local Status = require(script.Parent.StatusEffectSystem)
local VFX = require(script.Parent.CombatVFXReplicator)
local EffectEmitter = require(script.Parent.CombatEffectEmitter)
local UnitPassives = require(script.Parent.UnitPassives)
local EquipmentEffects = require(script.Parent.EquipmentEffects)
local TraitEffects = require(script.Parent.TraitEffects)
local BossPatterns = require(script.Parent.BossPatterns)
local TowerCurves = require(Shared.TowerCurves)

local Battle = {}
export type Runtime = {
	State: Combat.State,
	Enemies: { [string]: Types.EnemyRuntimeState },
	Player: Player,
	ArenaId: string,
	Origin: Vector3,
	BlockedMap: { [string]: boolean },
	BossRuntimes: { [string]: BossPatterns.BossRuntime },
	ArchetypeRuntimes: { [string]: BossPatterns.ArchetypeRuntime },
	BossCallbacks: BossPatterns.Callbacks,
	BusyEnemies: { [string]: boolean },
}

local function makeActor(
	key: string,
	side: "Unit" | "Enemy",
	id: string,
	hp: number,
	maxHP: number,
	pos: Vector3
): Combat.Actor
	return {
		Key = key,
		Side = side,
		UnitId = id,
		IsBoss = false,
		IsDummy = false,
		HP = hp,
		MaxHP = maxHP,
		ShieldHP = 0,
		Armor = 0,
		Attack = 0,
		Speed = 20,
		CritRate = 0,
		CritDamage = 1,
		Charge = 0,
		Threshold = 8,
		X = pos.X,
		Z = pos.Z,
	}
end

local function effect(
	s: Combat.State,
	cast: Combat.CastState,
	target: string,
	id: Types.StatusId,
	duration: number,
	atk: number
)
	Status.Apply(
		s.Status,
		{
			Id = id,
			Key = id,
			Source = cast.Source,
			Target = target,
			Magnitude = 0,
			Stacks = 1,
			StartsAt = s.Now,
			EndsAt = s.Now + duration,
			SnapshotATK = atk,
		},
		s.Now
	)
end

local function collectEquippedRefs(profile: Types.PlayerProfileData?, unitGUID: string): { EquipmentEffects.EquippedItemRef }
	local out: { EquipmentEffects.EquippedItemRef } = {}
	if not profile then
		return out
	end
	local unit = profile.Units[unitGUID]
	if not unit or not unit.EquippedGear then
		return out
	end
	local equips = profile.Equipments
	for _, guid in { unit.EquippedGear.Weapon, unit.EquippedGear.Necklace, unit.EquippedGear.Relic } do
		if guid and equips[guid] then
			table.insert(out, { GUID = guid, EquipId = equips[guid].EquipId })
		end
	end
	return out
end

function Battle.Clear(runtime: Runtime)
	for _, br in runtime.BossRuntimes do
		BossPatterns.CancelBoss(br, runtime.BossCallbacks)
	end
	table.clear(runtime.BossRuntimes)
	table.clear(runtime.ArchetypeRuntimes)
	table.clear(runtime.BusyEnemies)
	local bid = runtime.State.BattleId
	Combat.Clear(runtime.State)
	UnitPassives.ClearBattle(bid)
	EquipmentEffects.ClearBattle(bid)
	TraitEffects.ClearBattle(bid)
end

function Battle.StepEnemyPatterns(runtime: Runtime, now: number)
	local s = runtime.State
	if s.Closed then
		return
	end
	s.Now = now
	for key, br in runtime.BossRuntimes do
		local boss = s.Actors[key]
		if boss then
			s.Adapter.Read(boss)
			runtime.BusyEnemies[key] = BossPatterns.StepBoss(s, boss, br, runtime.BossCallbacks)
		end
	end
	for key, ar in runtime.ArchetypeRuntimes do
		local enemy = s.Actors[key]
		if enemy then
			s.Adapter.Read(enemy)
			BossPatterns.OnArchetypeTick(s, enemy, ar, runtime.BossCallbacks)
		end
	end
end

function Battle.IsEnemyBusy(runtime: Runtime, enemyUID: string): boolean
	return runtime.BusyEnemies["E:" .. enemyUID] == true
end

function Battle.OnEnemyBasicHit(runtime: Runtime, enemyUID: string, unitGUID: string)
	local key = "E:" .. enemyUID
	local ar = runtime.ArchetypeRuntimes[key]
	if not ar then
		return
	end
	local enemy = runtime.State.Actors[key]
	local target = runtime.State.Actors["U:" .. unitGUID]
	if enemy and target then
		BossPatterns.OnArchetypeBasicHit(runtime.State, enemy, target, ar)
	end
end

function Battle.Start(
	services: Types.ServiceRegistry,
	player: Player,
	arena: string,
	origin: Vector3,
	id: number,
	units: { [string]: Types.UnitCombatRuntimeState },
	threshold: number,
	blockedMap: { [string]: boolean }?,
	profile: Types.PlayerProfileData?
): Runtime
	local actors: { [string]: Combat.Actor } = {}
	local enemies: { [string]: Types.EnemyRuntimeState } = {}
	local blocked = blockedMap or {}
	local rng = Random.new()

	for guid, u in units do
		if u.IsMining or u.IsKnockedOut or u.CurrentHP <= 0 then
			continue
		end
		local a = makeActor("U:" .. guid, "Unit", u.UnitId, u.CurrentHP, u.MaxHP, u.Position)
		local def = Config.Units[u.UnitId]
		if def then
			a.Series = def.Series
			a.Role = def.Role
		end
		a.Threshold = threshold
		a.Charge = u.AttackCounter
		actors[a.Key] = a
	end

	for _, e in services.EnemyAIService.GetEnemiesInRadius(arena, origin, 500) do
		local a = makeActor("E:" .. e.EnemyUID, "Enemy", e.EnemyId, e.CurrentHP, e.MaxHP, e.Position)
		if e.BossFloor ~= nil then
			a.IsBoss = true
		elseif e.IsBoss then
			for _, boss in Config.Tower.Bosses do
				if boss.BossId == e.EnemyId then
					a.IsBoss = true
					break
				end
			end
		end
		a.Armor = e.Armor or 0
		a.IsDummy = e.IsTrainingDummy == true
		actors[a.Key] = a
		enemies[a.Key] = e
	end

	local s: Combat.State
	local sequence = 0
	local adapter: Combat.Adapter = {
		Random = function()
			return rng:NextNumber()
		end,
		Charge = function(a, charge)
			if a.Side == "Unit" then
				local u = units[string.sub(a.Key, 3)]
				if u then
					u.AttackCounter = charge
				end
			end
		end,
		Cancelled = function(c)
			sequence += 1
			VFX.Cancel(player, arena, id, sequence, c)
		end,
		Read = function(a)
			local e = enemies[a.Key]
			if e then
				a.HP = e.CurrentHP
				a.X = e.Position.X
				a.Z = e.Position.Z
			else
				local u = units[string.sub(a.Key, 3)]
				if u then
					a.HP = u.CurrentHP
					a.Charge = u.AttackCounter
					a.X = u.Position.X
					a.Z = u.Position.Z
				end
			end
		end,
		Shield = function(a, value)
			if a.Side == "Unit" then
				local u = units[string.sub(a.Key, 3)]
				if u then
					u.ShieldHP = value
				end
			end
		end,
		Commit = function(a, hp, _source)
			local e = enemies[a.Key]
			if e then
				if hp < e.CurrentHP then
					services.EnemyAIService.ApplyDamageToEnemy(player, e.EnemyUID, e.CurrentHP - hp)
				else
					e.CurrentHP = hp
				end
			else
				local guid = string.sub(a.Key, 3)
				local u = units[guid]
				if u then
					u.CurrentHP = hp
					if hp == 0 then
						services.SkillAndReviveService.KnockOutUnit(player, guid)
					end
				end
			end
		end,
		Changed = function(r, reason)
			local e = enemies[r.Target]
			if e then
				if r.Id == "Stun" or r.Id == "Freeze" or r.Id == "TimeStop" then
					e.StunUntilClock = 0
					for _, v in s.Status.Active do
						if v.Target == r.Target and (v.Id == "Stun" or v.Id == "Freeze" or v.Id == "TimeStop") then
							e.StunUntilClock = math.max(e.StunUntilClock, v.EndsAt)
						end
					end
				elseif r.Id == "Slow" then
					e.SlowUntilClock = if reason == "Added" or reason == "Updated" then r.EndsAt else 0
				end
			end
			sequence += 1
			VFX.Status(player, arena, id, sequence, r, reason)
		end,
		Move = function(a, targetX, targetZ)
			if a.IsBoss then
				return
			end
			local rows = Config.Tower.Grid.Rows
			local cols = Config.Tower.Grid.Cols
			local dest = Vector3.new(targetX, origin.Y, targetZ)
			local r, c = GridPathfinder.WorldToGrid(origin, dest)
			r = math.clamp(r, 1, rows)
			c = math.clamp(c, 1, cols)
			if blocked[GridPathfinder.CellKey(r, c)] then
				return
			end
			local snapped = GridPathfinder.GridToWorld(origin, r, c)
			a.X = snapped.X
			a.Z = snapped.Z
			local e = enemies[a.Key]
			if e then
				e.Position = Vector3.new(snapped.X, e.Position.Y, snapped.Z)
				e.GridRow = r
				e.GridCol = c
			else
				local u = units[string.sub(a.Key, 3)]
				if u then
					u.Position = Vector3.new(snapped.X, u.Position.Y, snapped.Z)
					u.GridRow = r
					u.GridCol = c
				end
			end
		end,
		Pulse = function(cast, index)
			UnitPassives.PulseSkill(s, cast, index)
		end,
		OnOverheal = function(src, overheal)
			EquipmentEffects.HandleOverheal(s, src, overheal)
			TraitEffects.HandleOverheal(s, src, overheal)
		end,
		OnHealAlly = function(src, target, amount)
			EquipmentEffects.HandleHealAlly(s, src, target, amount)
		end,
		OnShieldBreak = function(victim, sourceKey)
			EquipmentEffects.HandleShieldBreak(s, victim, sourceKey)
		end,
		OnProc = function(ownerKey, passiveId, targetKey)
			sequence += 1
			EffectEmitter.PassiveProc(player, arena, id, sequence, ownerKey, passiveId, targetKey)
		end,
		Hit = function(c, b, hit, index)
			local a = actors[c.Source]
			local def = Config.Units[a.UnitId or ""]
			if not def then
				return
			end
			local q = Combat.Request(c.Source, b.Key, "Skill", c.SnapshotATK * hit.Multiplier, c.CastId .. ":" .. index)
			q.CastId = c.CastId
			q.HitIndex = index
			q.IsCrit = rng:NextNumber() < a.CritRate
			local result = Combat.ApplyDamage(s, q)
			local e = enemies[b.Key]
			if e and result.HPRemoved > 0 then
				services.CombatService.PushDamageNumber(
					player,
					e.Position,
					result.HPRemoved,
					q.IsCrit,
					true,
					e.EnemyUID,
					false
				)
			end
			if not def.Skill and result.Applied and not result.Killed then
				if def.SkillStunSec and def.SkillStunSec > 0 then
					effect(s, c, b.Key, "Stun", def.SkillStunSec, c.SnapshotATK)
				end
				if def.SkillBleedSec and def.SkillBleedPercent and def.SkillBleedPercent > 0 then
					effect(s, c, b.Key, "Bleed", def.SkillBleedSec, c.SnapshotATK * def.SkillBleedPercent / 0.09)
				end
			end
			if not def.Skill and def.SkillHealPercent and def.SkillHealPercent > 0 and index == 1 and not c.Healed then
				c.Healed = true
				for _, key in s.Keys do
					local ally = actors[key]
					if ally.Side == a.Side then
						Combat.Heal(s, c.Source, key, ally.MaxHP * def.SkillHealPercent)
					end
				end
			end
		end,
	}

	s = Combat.New(id, os.clock(), actors, adapter)

	local bossRuntimes: { [string]: BossPatterns.BossRuntime } = {}
	local archetypeRuntimes: { [string]: BossPatterns.ArchetypeRuntime } = {}
	local busyEnemies: { [string]: boolean } = {}
	local nowClock = s.Now

	for key, e in enemies do
		if e.BossFloor ~= nil then
			local br = BossPatterns.NewBossRuntime(key, e.BossFloor, e.EnemyId, nowClock)
			if br then
				bossRuntimes[key] = br
			end
		elseif e.Archetype ~= nil then
			archetypeRuntimes[key] = BossPatterns.NewArchetypeRuntime(key, e.Archetype, nowClock)
		end
	end

	local bossCallbacks: BossPatterns.Callbacks = {
		OriginX = origin.X,
		OriginZ = origin.Z,
		TileSize = Config.Tower.Grid.TileSize,
		Rows = Config.Tower.Grid.Rows,
		Cols = Config.Tower.Grid.Cols,
		WorldToGrid = function(x: number, z: number): (number, number)
			return GridPathfinder.WorldToGrid(origin, Vector3.new(x, origin.Y, z))
		end,
		GridToWorld = function(r: number, c: number): (number, number)
			local pos = GridPathfinder.GridToWorld(origin, r, c)
			return pos.X, pos.Z
		end,
		IsBlocked = function(r: number, c: number): boolean
			return blocked[GridPathfinder.CellKey(r, c)] == true
		end,
		OnTelegraph = function(tg)
			sequence += 1
			local offset = workspace:GetServerTimeNow() - os.clock()
			EffectEmitter.Telegraph(
				player, arena, id, sequence,
				tg.CastId, tg.SourceId, tg.SkillId, tg.Cells,
				tg.StartsAt + offset, tg.ImpactAt + offset
			)
		end,
		OnTelegraphCancelled = function(tg)
			sequence += 1
			EffectEmitter.TelegraphCancelled(player, arena, id, sequence, tg.CastId, tg.SourceId, tg.SkillId)
		end,
		OnSummonAdd = function(bossKey, archId, row, col, hpMult, dmgMult)
			local bossEnemy = enemies[bossKey]
			if not bossEnemy or not bossEnemy.BossFloor then
				return nil
			end
			local normHP, normDmg = TowerCurves.GetFloorEnemyStats(bossEnemy.BossFloor, "Monster")
			local cfg = BossPatterns.GetArchetypeConfig(archId)
			local pos = GridPathfinder.GridToWorld(origin, row, col)
			local spawnHP = math.max(10, math.floor(normHP * hpMult * cfg.HPMult + 0.5))
			local spawnDmg = math.max(1, math.floor(normDmg * dmgMult * cfg.DamageMult + 0.5))
			local addUID = services.EnemyAIService.SpawnCustomEnemy(
				arena, archId, pos, spawnHP, spawnDmg, bossEnemy.Series, false, cfg.MoveSpeed,
				{ Archetype = archId, SummonerUID = bossEnemy.EnemyUID, RewardEligible = false, Armor = cfg.Armor }
			)
			local addKey = "E:" .. addUID
			local spawnedList = services.EnemyAIService.GetEnemiesInRadius(arena, pos, 5)
			local addState: Types.EnemyRuntimeState? = nil
			for _, candidate in spawnedList do
				if candidate.EnemyUID == addUID then
					addState = candidate
					break
				end
			end
			if addState then
				enemies[addKey] = addState
				local addActor = makeActor(addKey, "Enemy", addState.EnemyId, addState.CurrentHP, addState.MaxHP, addState.Position)
				addActor.Armor = cfg.Armor
				actors[addKey] = addActor
				table.insert(s.Keys, addKey)
				table.sort(s.Keys)
				archetypeRuntimes[addKey] = BossPatterns.NewArchetypeRuntime(addKey, archId, s.Now)
			end
			return addKey
		end,
		OnClearAdds = function(_bossKey, addKeys)
			for _, addKey in addKeys do
				local addState = enemies[addKey]
				if addState then
					addState.CurrentHP = 0
					services.EnemyAIService.RemoveEnemy(addState.EnemyUID)
					enemies[addKey] = nil
				end
				local a = actors[addKey]
				if a then
					a.HP = 0
				end
				archetypeRuntimes[addKey] = nil
			end
		end,
	}

	-- Install all unit passives & equipped item/set effects
	for _, key in s.Keys do
		local a = actors[key]
		if a.Side ~= "Unit" then
			continue
		end
		local def = Config.Units[a.UnitId or ""]
		if def and def.Passive then
			UnitPassives.Install(s, a, def.Passive)
		end
		local guid = string.sub(a.Key, 3)
		local refs = collectEquippedRefs(profile, guid)
		if #refs > 0 then
			EquipmentEffects.Install(s, a, refs)
		end
		local unitData = if profile then profile.Units[guid] else nil
		if unitData and type(unitData.Traits) == "table" and #unitData.Traits > 0 then
			TraitEffects.Install(s, a, unitData.Traits)
		end
	end

	return {
		State = s,
		Enemies = enemies,
		Player = player,
		ArenaId = arena,
		Origin = origin,
		BlockedMap = blocked,
		BossRuntimes = bossRuntimes,
		ArchetypeRuntimes = archetypeRuntimes,
		BossCallbacks = bossCallbacks,
		BusyEnemies = busyEnemies,
	}
end

local SELF_CENTERED_SKILLS: { [string]: boolean } = {
	Skill_Chopper = true,
	Skill_KanekiKen = true,
	Skill_Dio = true,
	Skill_MajinBuu = true,
	Skill_Muzan = true,
	Skill_Sukuna = true,
}

function Battle.Cast(
	runtime: Runtime,
	u: Types.UnitCombatRuntimeState,
	target: Types.EnemyRuntimeState,
	scale: number,
	now: number
): boolean
	local def = Config.Units[u.UnitId]
	local source = "U:" .. u.GUID
	local s = runtime.State
	local duration = Config.GetUnitSkillDuration(u.UnitId)
	local spec: Types.SkillSpec
	if def.Skill then
		spec = table.clone(def.Skill)
	else
		local legacy: Types.SkillSpec = {
			Id = def.Id,
			Name = def.SkillName,
			Description = "",
			Shape = if def.SkillTarget == "Single" then "Single" else "CircleAoE",
			Duration = duration,
			HitTimings = { duration / 2 },
			Hits = { { Multiplier = def.SkillMultiplier } },
			Radius = math.max(10, def.SkillAoERadius),
		}
		spec = legacy
	end
	if spec.Radius then
		spec.Radius *= scale
	end
	if spec.Width then
		spec.Width *= scale
	end

	local targetKey: string? = "E:" .. target.EnemyUID
	local targetPos = target.Position
	if spec.Shape == "AllyAoE" then
		local ally = Combat.Select(s, source, "LowestHPAlly", nil, nil)
		if ally then
			targetKey = ally.Key
			targetPos = Vector3.new(ally.X, u.Position.Y, ally.Z)
		else
			targetKey = source
			targetPos = u.Position
		end
	elseif (spec.Shape == "SelfBuff" and spec.Id ~= "Skill_Garou") or SELF_CENTERED_SKILLS[spec.Id] then
		targetKey = source
		targetPos = u.Position
	end

	local castId = Combat.BeginCast(s, source, targetKey, spec, now)
	if not castId then
		return false
	end
	VFX.BroadcastUnitSkill({
		OwnerUserId = runtime.Player.UserId,
		CasterGUID = u.GUID,
		UnitId = u.UnitId,
		OriginPos = u.Position,
		TargetPos = targetPos,
		SkillName = spec.Name,
		ArenaId = runtime.ArenaId,
		BattleId = s.BattleId,
		CastId = castId,
		SkillId = spec.Id,
		StartsAt = workspace:GetServerTimeNow(),
		Duration = spec.Duration,
		HitTimings = spec.HitTimings,
	})
	return true
end

return Battle
