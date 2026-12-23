--!strict
local Types = require("./CombatTypes")
type Hook = Types.PassiveHook
export type DamageResult = {
	Applied: boolean,
	Absorbed: number,
	HPRemoved: number,
	Prevented: number,
	Stored: number,
	Killed: boolean,
	Rescued: boolean,
}
export type Modifiers = {
	Multiplier: number,
	Flat: number,
	RescueHP: number,
	Accuracy: number,
	CritBonus: number,
	BypassShield: boolean?,
	BypassReduction: boolean?,
	Cancel: boolean?,
	CritRateBonus: number?,
	TrueDamage: boolean?,
}
export type Context = {
	BattleId: number,
	Source: string,
	Target: string,
	RootId: string,
	Depth: number,
	Kind: string,
	Stage: "Before" | "After",
	Time: number,
	Result: DamageResult?,
	Modifiers: Modifiers,
	HealthBefore: number?,
	HealthAfter: number?,
	StatusId: Types.StatusId?,
	Amount: number?,
	IsPhysical: boolean?,
	IsRanged: boolean?,
	IsCrit: boolean?,
	CastId: string?,
	HitIndex: number?,
	DotId: string?,
}
type Handler = (string, Hook, Context) -> ()
type Entry = { Owner: string, Id: string, Handler: Handler }
export type State = {
	BattleId: number,
	Hooks: { [Hook]: { Entry } },
	Cooldowns: { [string]: number },
	Counters: { [string]: number },
	Running: { [string]: boolean },
	GuardTrips: number,
}
local Passive = {}
function Passive.New(battleId: number): State
	return { BattleId = battleId, Hooks = {}, Cooldowns = {}, Counters = {}, Running = {}, GuardTrips = 0 }
end
local function token(owner: string, key: string, target: string?): string
	return #owner .. ":" .. owner .. #key .. ":" .. key .. (target or "")
end
function Passive.Ready(s: State, owner: string, key: string, target: string?, now: number, duration: number): boolean
	local k = token(owner, key, target)
	if now < (s.Cooldowns[k] or -math.huge) then
		return false
	end
	s.Cooldowns[k] = now + duration
	return true
end
function Passive.Count(s: State, owner: string, key: string, target: string?, delta: number): number
	local k = token(owner, key, target)
	local n = (s.Counters[k] or 0) + delta
	s.Counters[k] = n
	return n
end
function Passive.Register(s: State, owner: string, spec: Types.PassiveSpec, handler: Handler)
	for _, hook in spec.Hooks do
		local entries = s.Hooks[hook] or {}
		s.Hooks[hook] = entries
		local index = #entries + 1
		for i, entry in entries do
			if entry.Owner == owner and entry.Id == spec.Id then
				index = 0
				break
			end
			if entry.Owner > owner or (entry.Owner == owner and entry.Id > spec.Id) then
				index = i
				break
			end
		end
		if index > 0 then
			table.insert(entries, index, { Owner = owner, Id = spec.Id, Handler = handler })
		end
	end
end
function Passive.Dispatch(s: State, hook: Hook, context: Context)
	local entries = s.Hooks[hook]
	if not entries or context.BattleId ~= s.BattleId then
		return
	end
	if context.Depth > 3 then
		s.GuardTrips += 1
		return
	end
	for _, entry in entries do
		local key = token(entry.Owner, entry.Id, token(context.RootId, context.Target, nil))
		if s.Running[key] then
			s.GuardTrips += 1
			continue
		end
		s.Running[key] = true
		-- pcall so a throwing handler cannot leave its re-entry key set
		local ok, err = pcall(entry.Handler, entry.Owner, hook, context)
		s.Running[key] = nil
		if not ok then
			error(err, 0)
		end
	end
end
function Passive.Clear(s: State)
	table.clear(s.Hooks)
	table.clear(s.Running)
	table.clear(s.Cooldowns)
	table.clear(s.Counters)
	s.BattleId = -1
end
return Passive
