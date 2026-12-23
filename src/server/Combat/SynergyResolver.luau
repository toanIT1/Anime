--!strict

local Types = require("./CombatTypes")

local Combat = require("./CombatResolver")
local Status = require("./StatusEffectSystem")
local Passive = require("./PassiveEngine")
export type Member = { UnitId: string, Series: Types.AnimeSeries, Role: Types.Role? }
local SynergyResolver = {}

function SynergyResolver.Resolve(deployed: { Member }): Types.TeamSynergy
	local result: Types.TeamSynergy = { SeriesCounts = {}, RoleCounts = {}, ActiveKeys = {} }
	local seen: { [string]: boolean } = {}
	for _, member in deployed do
		if seen[member.UnitId] then
			continue
		end
		seen[member.UnitId] = true
		local series, role = member.Series, member.Role
		result.SeriesCounts[series] = (result.SeriesCounts[series] or 0) + 1
		if role then
			result.RoleCounts[role] = (result.RoleCounts[role] or 0) + 1
		end
	end
	for series, count in result.SeriesCounts do
		if count >= 2 then
			table.insert(result.ActiveKeys, "Series:" .. series .. ":" .. math.min(count, 4))
		end
	end
	for role, count in result.RoleCounts do
		if count >= 2 then
			table.insert(result.ActiveKeys, "Role:" .. role .. ":2")
		end
	end
	table.sort(result.ActiveKeys)
	return result
end

function SynergyResolver.Install(s: Combat.State, result: Types.TeamSynergy)
	local function role(id: Types.Role): boolean
		return (result.RoleCounts[id] or 0) >= 2
	end
	local function give(source: string, target: string, id: Types.StatusId, value: number, seconds: number)
		Status.Apply(
			s.Status,
			{
				Id = id,
				Source = source,
				Key = id,
				Target = target,
				Stacks = 1,
				Magnitude = value,
				SnapshotATK = 0,
				StartsAt = s.Now,
				EndsAt = s.Now + seconds,
			},
			s.Now
		)
	end
	local function shield(source: string, a: Combat.Actor, pct: number, seconds: number)
		give(source, a.Key, "Shield", math.round(a.MaxHP * pct), seconds)
	end
	local function once(owner: string, key: string, target: string?): boolean
		return Passive.Ready(s.Passive, owner, key, target, s.Now, math.huge)
	end
	local function opening(a: Combat.Actor)
		local tier = if a.Series then result.SeriesCounts[a.Series] or 0 else 0
		if a.Series == "DragonBall" and tier >= 2 then
			Combat.Charge(s, a.Key, if tier >= 4 then 2 else 1)
			if tier >= 3 then
				give(a.Key, a.Key, "Haste", if tier >= 4 then 0.16 else 0.12, if tier >= 4 then 8 else 6)
			end
		elseif a.Series == "OnePiece" and tier >= 2 then
			shield(a.Key, a, if tier >= 4 then 0.15 elseif tier == 3 then 0.12 else 0.08, if tier >= 3 then 8 else 6)
			a.ControlResist = if tier >= 4 then 0.25 elseif tier == 3 then 0.15 else 0
		elseif a.Series == "Multiverse" and tier >= 2 then
			a.CritBonus = if tier >= 4 then 0.10 elseif tier == 3 then 0.08 else 0.05
		end
		if a.Role == "Vanguard" and role("Vanguard") then
			for _, key in s.Keys do
				local ally = s.Actors[key]
				if ally.Side == "Unit" and math.abs(a.X - ally.X - 6.5) < 0.1 and once("team", "cover", key) then
					give(a.Key, key, "DamageReduction", 0.15, 6)
				end
			end
		end
	end
	local first: { [string]: string } = {}
	local marks: { [string]: { Id: string, Time: number } } = {}
	local hooks: { Types.PassiveHook } =
		{ "OnBattleStart", "OnSkillCast", "OnHitLanded", "OnKill", "OnDamageTaken", "OnEnemyStatusApplied" }
	Passive.Register(
		s.Passive,
		"team",
		{ Id = "Synergy", Name = "Synergy", Description = "", Hooks = hooks },
		function(_, hook, c)
			if hook == "OnBattleStart" then
				if once("team", "open", nil) then
					for _, key in s.Keys do
						local ally = s.Actors[key]
						if ally.Side == "Unit" then
							opening(ally)
						end
					end
				end
				return
			end
			local source = s.Actors[c.Source]
			local target = s.Actors[c.Target]
			if not source or not target then
				return
			end
			if target.Side == "Unit" then
				if hook == "OnKill" and (result.SeriesCounts.OnePiece or 0) >= 4 and once("team", "ko", nil) then
					for _, key in s.Keys do
						local ally = s.Actors[key]
						if ally.Side == "Unit" then
							Combat.Heal(s, target.Key, key, ally.MaxHP * 0.1)
						end
					end
				elseif hook == "OnDamageTaken" and c.Stage == "After" and target.HP > 0 then
					local hp = target.HP / target.MaxHP
					if
						target.Role == "Bruiser"
						and role("Bruiser")
						and hp < 0.5
						and once(target.Key, "survive", nil)
					then
						shield(target.Key, target, 0.12, 5)
						give(target.Key, target.Key, "Unstoppable", 0, 1.2)
					end
					if
						role("Support")
						and hp < 0.4
						and (c.HealthBefore or 0) >= 0.4
						and Passive.Ready(s.Passive, "team", "support", nil, s.Now, 12)
					then
						Status.Cleanse(s.Status, target.Key, 1)
						Combat.Heal(s, target.Key, target.Key, target.MaxHP * 0.1)
					end
				end
			end
			if source.Side ~= "Unit" then
				return
			end
			local tier = if source.Series then result.SeriesCounts[source.Series] or 0 else 0
			if hook == "OnSkillCast" and source.Series == "DragonBall" and tier >= 4 and once("team", "cast", nil) then
				for _, key in s.Keys do
					local ally = s.Actors[key]
					if ally.Side == "Unit" then
						shield(source.Key, ally, 0.08, 5)
					end
				end
			elseif hook == "OnKill" and source.Series == "Multiverse" and tier >= 3 then
				if tier >= 4 then
					if Passive.Ready(s.Passive, source.Key, "kill", nil, s.Now, 3) then
						Combat.Heal(s, source.Key, source.Key, source.MaxHP * 0.08)
						Combat.Charge(s, source.Key, 1)
					end
				else
					Combat.Heal(s, source.Key, source.Key, source.MaxHP * 0.05)
				end
			elseif hook == "OnEnemyStatusApplied" and source.Role == "Controller" and role("Controller") then
				if
					(c.StatusId == "Stun" or c.StatusId == "TimeStop" or c.StatusId == "Freeze")
					and Passive.Ready(s.Passive, "team", "control", target.Key, s.Now, 8)
				then
					local control = Status.Get(s.Status, target.Key, c.StatusId)
					if control then
						control.SlowAfter = true
					end
				end
			elseif hook == "OnHitLanded" and target.Side == "Enemy" then
				if source.Series == "JujutsuKaisen" and tier >= 2 then
					if c.Stage == "Before" and Status.Debuffed(s.Status, target.Key) then
						c.Modifiers.Multiplier *= if tier >= 4 then 1.18 elseif tier == 3 then 1.14 else 1.08
					elseif
						c.Stage == "After"
						and c.Kind == "Skill"
						and tier >= 3
						and once(source.Key, "firstSkill", nil)
					then
						give(source.Key, target.Key, "Mark", 0.08, if tier >= 4 then 6 else 4)
						if tier >= 4 then
							give(source.Key, target.Key, "ArmorShred", 0.2, 4)
						end
					end
				end
				if source.Role == "Assassin" and role("Assassin") then
					local other = first[target.Key]
					if not other and c.Stage == "After" then
						local deepest = target.X
						for _, key in s.Keys do
							local e = s.Actors[key]
							if e.Side == "Enemy" and e.HP > 0 then
								deepest = math.max(deepest, e.X)
							end
						end
						if target.X >= deepest then
							first[target.Key] = source.UnitId or source.Key
							give(source.Key, target.Key, "Mark", 0.08, 5)
						end
					elseif
						other
						and other ~= (source.UnitId or source.Key)
						and c.Stage == "Before"
						and once("team", "assassin", target.Key)
					then
						c.Modifiers.Flat += source.Attack * 0.6
					end
				elseif source.Role == "Marksman" and role("Marksman") and c.Stage == "After" then
					local prev = marks[target.Key]
					local id = source.UnitId or source.Key
					if
						prev
						and prev.Id ~= id
						and s.Now - prev.Time <= 1.5
						and Passive.Ready(s.Passive, "team", "marks", target.Key, s.Now, 5)
					then
						give(source.Key, target.Key, "ArmorShred", 0.15, 4)
					end
					marks[target.Key] = { Id = id, Time = s.Now }
				end
			end
		end
	)
end

return SynergyResolver
