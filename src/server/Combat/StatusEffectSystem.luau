--!strict
local Types = require("./CombatTypes")
type Id = Types.StatusId
export type StatusRecord = {
	Id: Id,
	Key: string,
	Source: string,
	Target: string,
	Stacks: number,
	Magnitude: number,
	StartsAt: number,
	EndsAt: number,
	NextTick: number?,
	SnapshotATK: number,
	SlowAfter: boolean?,
	Channel: ("Move" | "Attack")?,
}
export type Subject = { MaxHP: number, IsBoss: boolean, IsEnemy: boolean, ControlResist: number?, SlowScale: number? }
type Chain = { Limit: number, ImmuneUntil: number, LastEnd: number }
export type State = {
	Active: { StatusRecord },
	Chains: { [string]: Chain },
	Lookup: (string) -> Subject?,
	Changed: (StatusRecord, string) -> (),
}
local Status = {}
local ticks: { [string]: number } = { Burn = 0.12, Bleed = 0.09, BloodPoison = 0.08 }
local caps: { [string]: number } = { Burn = 3, Bleed = 4, BloodPoison = 2 }
local limits: { [string]: number } =
	{ Slow = 0.5, DamageReduction = 0.65, Haste = 0.6, ArmorShred = 0.45, AntiHeal = 0.8 }
local defaults: { [string]: number } = { Slow = 0.2, Blind = 0.4, Mark = 0.08, Freeze = 0.15 }
local priority: { Id } = {
	"TimeStop",
	"Freeze",
	"Stun",
	"Taunt",
	"Blind",
	"AntiHeal",
	"BloodPoison",
	"Burn",
	"Bleed",
	"Slow",
	"ArmorShred",
	"Mark",
}

function Status.New(lookup: (string) -> Subject?, changed: (StatusRecord, string) -> ()): State
	return { Active = {}, Chains = {}, Lookup = lookup, Changed = changed }
end

local function hard(id: Id): boolean
	return id == "Stun" or id == "Freeze" or id == "TimeStop"
end

function Status.Get(s: State, target: string, id: Id): StatusRecord?
	for _, r in s.Active do
		if r.Target == target and r.Id == id and not (id == "Mark" and string.sub(r.Key, 1, 7) == "Cleave:") then
			return r
		end
	end
	return nil
end

function Status.Value(s: State, target: string, id: Id, channel: string?): number
	local amount = 0
	for _, r in s.Active do
		if r.Target ~= target then
			continue
		end
		if id == "AntiHeal" and r.Id == "BloodPoison" then
			amount += 0.1 * r.Stacks
		elseif r.Id == id and (not channel or not r.Channel or r.Channel == channel) then
			if id == "Mark" and r.Key ~= "Mark" then
				continue
			end
			amount += r.Magnitude
		end
	end
	return math.min(amount, limits[id] or math.huge)
end

local function identity(r: StatusRecord): string
	local id = r.Id
	if id == "Shield" then
		return id .. ":" .. #r.Source .. ":" .. r.Source .. ":" .. r.Key
	end
	if id == "Mark" and r.Key == "Cleave" then
		return "Cleave:" .. r.Source
	end
	if id == "ArmorShred" and r.Key == "Cleave" then
		return "CleaveShred:" .. r.Source
	end
	if ticks[id] or id == "ArmorShred" or id == "Haste" or id == "DamageReduction" then
		return id .. ":" .. r.Source
	end
	return id
end

function Status.Apply(s: State, record: StatusRecord, now: number): boolean
	local target, id = record.Target, record.Id
	local subject = s.Lookup(target)
	if
		not subject
		or not (
			now == now
			and now > -math.huge
			and now < math.huge
			and record.EndsAt > now
			and record.EndsAt < math.huge
			and record.Magnitude >= 0
			and record.Magnitude < math.huge
			and record.SnapshotATK >= 0
			and record.SnapshotATK < math.huge
		)
	then
		return false
	end
	if (hard(id) or id == "Taunt" or id == "Slow") and Status.Get(s, target, "Unstoppable") then
		return false
	end
	local key = identity(record)
	local old: StatusRecord? = nil
	for _, v in s.Active do
		if v.Target == target and v.Key == key then
			old = v
			break
		end
	end
	if not old and #s.Active >= 512 then
		return false
	end
	if old and id == "TimeStop" then
		return false
	end
	local r = table.clone(record)
	r.Key = key
	r.StartsAt = now
	r.NextTick = nil
	if r.Magnitude == 0 then
		r.Magnitude = defaults[id] or 0
	end
	if id == "Slow" and subject.SlowScale then
		r.Magnitude *= subject.SlowScale
	end
	local cap = caps[id] or (if id == "Mark" and record.Key == "Cleave" then 4 else 1)
	local stacks = math.floor(record.Stacks)
	if stacks ~= stacks or stacks == math.huge or stacks == -math.huge then
		stacks = 1
	end
	r.Stacks = math.clamp(stacks, 1, cap)
	if ticks[id] then
		r.NextTick = now + 1
	end
	if id == "Shield" then
		local remaining = math.floor(subject.MaxHP * 0.4)
			- Status.Value(s, target, "Shield")
			+ (if old then old.Magnitude else 0)
		r.Magnitude = math.min(remaining, math.round(r.Magnitude))
		if r.Magnitude <= 0 then
			return false
		end
	end
	if hard(id) and subject.ControlResist then
		r.EndsAt = now + (r.EndsAt - now) * (1 - subject.ControlResist)
	end
	if hard(id) and subject.IsEnemy then
		local chain = s.Chains[target]
		if chain and now < chain.ImmuneUntil and (subject.IsBoss or (chain.LastEnd >= chain.Limit and now >= chain.Limit)) then
			return false
		end
		if not chain or now > chain.LastEnd or now >= chain.ImmuneUntil then
			local limit = now + (if subject.IsBoss then math.min(0.6, (r.EndsAt - now) * 0.25) else 2.5)
			chain = { Limit = limit, ImmuneUntil = limit + (if subject.IsBoss then 4 else 1), LastEnd = now }
			s.Chains[target] = chain
		end
		r.EndsAt = math.min(r.EndsAt, chain.Limit)
		chain.LastEnd = math.max(chain.LastEnd, r.EndsAt)
	end
	if old then
		if cap > 1 then
			r.Stacks = math.min(cap, old.Stacks + r.Stacks)
			r.NextTick = old.NextTick
			r.EndsAt = math.max(old.EndsAt, r.EndsAt)
		elseif id == "Shield" then
			r.Magnitude = math.max(old.Magnitude, r.Magnitude)
			r.EndsAt = math.max(old.EndsAt, r.EndsAt)
		elseif old.Magnitude > r.Magnitude or (old.Magnitude == r.Magnitude and old.EndsAt >= r.EndsAt) then
			return false
		end
		if old.SlowAfter ~= nil then
			r.SlowAfter = old.SlowAfter
		end
		s.Active[assert(table.find(s.Active, old))] = r
	else
		table.insert(s.Active, r)
	end
	s.Changed(r, if old then "Updated" else "Added")
	return true
end

function Status.Remove(s: State, target: string, key: string, reason: string): boolean
	for i, r in s.Active do
		if r.Target == target and r.Key == key then
			table.remove(s.Active, i)
			s.Changed(r, reason)
			return true
		end
	end
	return false
end

function Status.Debuffed(s: State, target: string): boolean
	for _, r in s.Active do
		if r.Target == target and table.find(priority, r.Id) then
			return true
		end
	end
	return false
end

local function earlier(a: StatusRecord, b: StatusRecord): boolean
	if a.EndsAt ~= b.EndsAt then
		return a.EndsAt < b.EndsAt
	end
	if a.Source ~= b.Source then
		return a.Source < b.Source
	end
	return a.Key < b.Key
end

function Status.Absorb(s: State, target: string, damage: number): number
	local left = damage
	while left > 0 do
		local best: StatusRecord? = nil
		for _, r in s.Active do
			if r.Id == "Shield" and r.Target == target and (not best or earlier(r, best)) then
				best = r
			end
		end
		if not best then
			break
		end
		local spent = math.min(left, best.Magnitude)
		best.Magnitude -= spent
		left -= spent
		if best.Magnitude <= 0 then
			Status.Remove(s, target, best.Key, "Spent")
		else
			s.Changed(best, "Updated")
		end
	end
	return damage - left
end

function Status.Cleanse(s: State, target: string, count: number): number
	local n = 0
	for _, id in priority do
		while n < count do
			local best: StatusRecord? = nil
			for _, r in s.Active do
				if r.Target == target and r.Id == id and (not best or earlier(r, best)) then
					best = r
				end
			end
			if not best then
				break
			end
			Status.Remove(s, target, best.Key, "Cleansed")
			n += 1
		end
	end
	return n
end

function Status.ClearTarget(s: State, target: string)
	s.Chains[target] = nil
	for i = #s.Active, 1, -1 do
		local r = s.Active[i]
		if r.Target == target then
			table.remove(s.Active, i)
			s.Changed(r, "Discarded")
		end
	end
end

-- Re-select after callbacks. A tick may kill its target and remove other pending effects.
function Status.Step(s: State, now: number, emit: (StatusRecord, number, number) -> ()): boolean
	for _ = 1, 256 do
		local best: StatusRecord? = nil
		local due = math.huge
		local ticking = false
		for _, r in s.Active do
			local tickAt = r.NextTick or math.huge
			local at = math.min(tickAt, r.EndsAt)
			if at > now or at > due then
				continue
			end
			local isTick = tickAt <= r.EndsAt
			if best and at == due then
				if ticking ~= isTick then
					if ticking then
						continue
					end
				elseif
					r.Source > best.Source
					or (
						r.Source == best.Source
						and (r.Target > best.Target or (r.Target == best.Target and r.Key >= best.Key))
					)
				then
					continue
				end
			end
			best = r
			due = at
			ticking = isTick
		end
		if not best then
			return true
		end
		if ticking then
			best.NextTick = due + 1
			emit(best, best.SnapshotATK * ticks[best.Id] * best.Stacks, due)
		else
			Status.Remove(s, best.Target, best.Key, "Expired")
		end
	end
	return false
end

function Status.Clear(s: State)
	table.clear(s.Active)
	table.clear(s.Chains)
end
return Status
