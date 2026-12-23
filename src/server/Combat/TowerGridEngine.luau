--!strict

-- TowerGridEngine: Server-authoritative 8x6 Tactical Grid Auto-Battler Engine
-- Supports:
--   * BFS wall-aware pathfinding
--   * 4 AI Roles: Tank (chokepoint/taunt), Fighter (flank), Ranged (shoot over walls), Assassin (backline leap)
--   * 100% Auto Combat + Energy-based Auto Skills + x1/x2 Speed + 60s/90s Timer + 15s Sudden Death

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TowerConfig = require(ReplicatedStorage.Shared.TowerConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TowerArenaBuilder = require(script.Parent.Parent.Bootstrap.TowerArenaBuilder)

local TowerGridEngine = {}

export type GridActor = {
	ActorId: string,
	OwnerUserId: number?, -- nil for enemies
	UnitOrMonsterId: string,
	Name: string,
	Team: "Ally" | "Enemy",
	Role: TowerConfig.CombatRole,
	IsBoss: boolean,
	Col: number,
	Row: number,
	MaxHP: number,
	HP: number,
	Shield: number,
	Damage: number,
	CritRate: number,
	CritDamage: number,
	AttackInterval: number,
	MoveInterval: number,
	RangeCells: number,
	SkillMultiplier: number,
	SkillAoECells: number,
	LifestealPct: number,
	ThornsPct: number,
	AssassinExecPct: number,
	BossDamagePct: number,
	EnergyGainMult: number,
	Energy: number,
	AttackTimer: number,
	MoveTimer: number,
	DidOpeningLeap: boolean,
	Model: Model?,
}

export type BattleContext = {
	ArenaId: string,
	ArenaOrigin: Vector3,
	ArenaFolder: Folder,
	Cols: number,
	Rows: number,
	WallSet: { [string]: boolean },
	Actors: { GridActor },
	TimeLimitSec: number,
	ElapsedSec: number,
	SpeedMult: number,
	HealReductionPct: number,
	Players: { Player },
}

local function cellKey(c: number, r: number): string
	return string.format("%d_%d", c, r)
end

local function chebyshevDist(c1: number, r1: number, c2: number, r2: number): number
	return math.max(math.abs(c1 - c2), math.abs(r1 - r2))
end

local function isCellBlocked(ctx: BattleContext, c: number, r: number, ignoreActor: GridActor?): boolean
	if c < 1 or c > ctx.Cols or r < 1 or r > ctx.Rows then
		return true
	end
	if ctx.WallSet[cellKey(c, r)] then
		return true
	end
	for _, a in ipairs(ctx.Actors) do
		if a ~= ignoreActor and a.HP > 0 and a.Col == c and a.Row == r then
			return true
		end
	end
	return false
end

-- BFS next step toward target cell (col, row) avoiding walls and occupied tiles
local function findNextStepBFS(ctx: BattleContext, actor: GridActor, targetCol: number, targetRow: number): (number?, number?)
	local startKey = cellKey(actor.Col, actor.Row)
	local queue: { { c: number, r: number, firstC: number?, firstR: number? } } = {
		{ c = actor.Col, r = actor.Row, firstC = nil, firstR = nil },
	}
	local visited: { [string]: boolean } = { [startKey] = true }
	local dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }

	local head = 1
	local bestStepC: number? = nil
	local bestStepR: number? = nil
	local bestDist = chebyshevDist(actor.Col, actor.Row, targetCol, targetRow)

	while head <= #queue do
		local cur = queue[head]
		head += 1

		for _, d in ipairs(dirs) do
			local nc = cur.c + d[1]
			local nr = cur.r + d[2]
			local k = cellKey(nc, nr)
			if not visited[k] and nc >= 1 and nc <= ctx.Cols and nr >= 1 and nr <= ctx.Rows then
				visited[k] = true
				local firstC = cur.firstC or nc
				local firstR = cur.firstR or nr

				if nc == targetCol and nr == targetRow then
					return firstC, firstR
				end

				if not isCellBlocked(ctx, nc, nr, actor) then
					local dist = chebyshevDist(nc, nr, targetCol, targetRow)
					if dist < bestDist then
						bestDist = dist
						bestStepC = firstC
						bestStepR = firstR
					end
					table.insert(queue, { c = nc, r = nr, firstC = firstC, firstR = firstR })
				end
			end
		end
	end

	return bestStepC, bestStepR
end

-- Role-based Target Priority:
--   * Assassin prefers Ranged / lowest HP backline
--   * Others prefer nearby Tanks (chokepoint taunt) or nearest enemy
local function pickTarget(ctx: BattleContext, actor: GridActor): GridActor?
	local bestTarget: GridActor? = nil
	local bestScore = math.huge

	for _, other in ipairs(ctx.Actors) do
		if other.Team ~= actor.Team and other.HP > 0 then
			local dist = chebyshevDist(actor.Col, actor.Row, other.Col, other.Row)
			local score = dist * 10
			if actor.Role == "Assassin" then
				if other.Role == "Ranged" then
					score -= 35
				end
				score += (other.HP / math.max(1, other.MaxHP)) * 12
			else
				-- Tank taunt bias within 2 cells
				if other.Role == "Tank" and dist <= 2 then
					score -= 22
				end
			end
			if score < bestScore then
				bestScore = score
				bestTarget = other
			end
		end
	end

	return bestTarget
end

local function tryAssassinOpeningLeap(ctx: BattleContext, actor: GridActor, target: GridActor)
	if actor.DidOpeningLeap or actor.Role ~= "Assassin" then
		return
	end
	actor.DidOpeningLeap = true
	-- Leap to an open cell adjacent to the backline target (ignoring walls!)
	local offsets = { { -1, 0 }, { 1, 0 }, { 0, 1 }, { 0, -1 }, { -1, 1 }, { 1, -1 } }
	for _, off in ipairs(offsets) do
		local lc = target.Col + off[1]
		local lr = target.Row + off[2]
		if not isCellBlocked(ctx, lc, lr, actor) then
			actor.Col = lc
			actor.Row = lr
			return
		end
	end
end

local function isSaitamaActor(actor: GridActor): boolean
	if string.lower(actor.UnitOrMonsterId or "") == "saitama" then
		return true
	end
	return string.find(string.lower(actor.Name or ""), "saitama", 1, true) ~= nil
end

local function applyDamage(ctx: BattleContext, attacker: GridActor, defender: GridActor, rawDamage: number, isSkill: boolean)
	if defender.HP <= 0 then
		return
	end
	-- Saitama Canon Immortality
	if defender.Team == "Ally" and isSaitamaActor(defender) then
		defender.HP = defender.MaxHP
		return
	end
	-- Saitama One-Punch Lethal Execution on Skill
	if isSkill and attacker.Team == "Ally" and isSaitamaActor(attacker) then
		defender.Shield = 0
		defender.HP = 0
	else
		local dmg = rawDamage
		if attacker.Role == "Assassin" and attacker.AssassinExecPct > 0 and (defender.HP / math.max(1, defender.MaxHP)) < 0.5 then
			dmg *= (1 + attacker.AssassinExecPct)
		end
		if defender.IsBoss and attacker.BossDamagePct > 0 then
			dmg *= (1 + attacker.BossDamagePct)
		end
		local isCrit = math.random() < attacker.CritRate
		if isCrit then
			dmg *= attacker.CritDamage
		end
		dmg = math.max(1, math.floor(dmg + 0.5))

		local absorbed = math.min(defender.Shield, dmg)
		defender.Shield -= absorbed
		local hpDmg = dmg - absorbed
		defender.HP = math.max(0, defender.HP - hpDmg)

		-- Lifesteal
		if attacker.LifestealPct > 0 and hpDmg > 0 then
			local heal = math.floor(hpDmg * attacker.LifestealPct * (1 - ctx.HealReductionPct))
			if heal > 0 then
				attacker.HP = math.min(attacker.MaxHP, attacker.HP + heal)
			end
		end

		-- Tank Thorns reflection
		if defender.Role == "Tank" and defender.ThornsPct > 0 and hpDmg > 0 and attacker.HP > 0 and not (attacker.Team == "Ally" and isSaitamaActor(attacker)) then
			local reflect = math.max(1, math.floor(hpDmg * defender.ThornsPct))
			attacker.HP = math.max(0, attacker.HP - reflect)
		end

		-- Defender gains energy when hit
		defender.Energy = math.min(100, defender.Energy + 12 * defender.EnergyGainMult)
	end

	-- Broadcast skill VFX for Anime Units
	if isSkill and attacker.Team == "Ally" then
		local targetPos = TowerArenaBuilder.CellToWorld(ctx.ArenaOrigin, defender.Col, defender.Row)
		local ev = Remotes.GetEvent(Remotes.EventNames.PlayUnitSkill)
		for _, p in ipairs(ctx.Players) do
			if p.Parent then
				ev:FireClient(p, {
					CasterGUID = attacker.ActorId,
					UnitOrSkillId = attacker.UnitOrMonsterId,
					TargetPos = targetPos,
					TargetType = if attacker.SkillAoECells > 0 then "AoE" else "Single",
					Timestamp = os.clock(),
				})
			end
		end
	end
end

-- Step one simulation tick (dt in seconds). Returns "Running" | "Victory" | "Defeat"
function TowerGridEngine.Step(ctx: BattleContext, dt: number): string
	local scaledDt = dt * ctx.SpeedMult
	ctx.ElapsedSec += scaledDt

	local remaining = ctx.TimeLimitSec - ctx.ElapsedSec
	local suddenDeathMult = if remaining <= TowerConfig.Rules.SuddenDeathThresholdSec
		then TowerConfig.Rules.SuddenDeathDamageMult
		else 1.0

	local alliesAlive = 0
	local enemiesAlive = 0

	for _, actor in ipairs(ctx.Actors) do
		if actor.HP > 0 then
			if actor.Team == "Ally" then
				alliesAlive += 1
			else
				enemiesAlive += 1
			end
		end
	end

	if enemiesAlive == 0 then
		return "Victory"
	end
	if alliesAlive == 0 or ctx.ElapsedSec >= ctx.TimeLimitSec then
		return "Defeat"
	end

	for _, actor in ipairs(ctx.Actors) do
		if actor.HP > 0 then
			local target = pickTarget(ctx, actor)
			if target then
				if not actor.DidOpeningLeap and actor.Role == "Assassin" then
					tryAssassinOpeningLeap(ctx, actor, target)
				end

				local dist = chebyshevDist(actor.Col, actor.Row, target.Col, target.Row)
				if dist <= actor.RangeCells then
					actor.AttackTimer += scaledDt
					if actor.AttackTimer >= actor.AttackInterval then
						actor.AttackTimer -= actor.AttackInterval
						if actor.Energy >= 100 then
							actor.Energy = 0
							local skillDmg = actor.Damage * actor.SkillMultiplier * suddenDeathMult
							if actor.SkillAoECells > 0 then
								for _, other in ipairs(ctx.Actors) do
									if other.Team ~= actor.Team and other.HP > 0
										and chebyshevDist(target.Col, target.Row, other.Col, other.Row) <= actor.SkillAoECells
									then
										applyDamage(ctx, actor, other, skillDmg, true)
									end
								end
							else
								applyDamage(ctx, actor, target, skillDmg, true)
							end
						else
							actor.Energy = math.min(100, actor.Energy + 22 * actor.EnergyGainMult)
							applyDamage(ctx, actor, target, actor.Damage * suddenDeathMult, false)
						end
					end
				else
					actor.MoveTimer += scaledDt
					if actor.MoveTimer >= actor.MoveInterval then
						actor.MoveTimer -= actor.MoveInterval
						local nextC, nextR = findNextStepBFS(ctx, actor, target.Col, target.Row)
						if nextC and nextR and not isCellBlocked(ctx, nextC, nextR, actor) then
							actor.Col = nextC
							actor.Row = nextR
						end
					end
				end

				-- Sync 3D model position & overhead HP bar
				local myPos = TowerArenaBuilder.CellToWorld(ctx.ArenaOrigin, actor.Col, actor.Row)
				local targetPos = TowerArenaBuilder.CellToWorld(ctx.ArenaOrigin, target.Col, target.Row)
				TowerArenaBuilder.UpdateActorVisual(actor.Model, myPos, targetPos, actor.HP / math.max(1, actor.MaxHP), actor.HP > 0)
			end
		else
			if actor.Model and actor.Model.Parent then
				actor.Model:Destroy()
				actor.Model = nil
			end
		end
	end

	return "Running"
end

return TowerGridEngine
