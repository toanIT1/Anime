--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Resolver = require(script.Parent.CombatResolver)
local Status = require(script.Parent.StatusEffectSystem)

local CombatVFXReplicator = {}

local BROADCAST_RADIUS = 220

export type UnitSkillBroadcastPayload = {
	OwnerUserId: number,
	CasterGUID: string,
	UnitId: string,
	OriginPos: Vector3,
	TargetPos: Vector3,
	SkillName: string,
	ArenaId: string?,
	BattleId: number?,
	CastId: string?,
	SkillId: string?,
	StartsAt: number?,
	Duration: number?,
	HitTimings: { number }?,
}

function CombatVFXReplicator.Cancel(player: Player, arena: string, battle: number, sequence: number, cast: Resolver.CastState)
	if player:GetAttribute("ArenaId") ~= arena then return end
	Remotes.GetEvent(Remotes.EventNames.CombatEffectSync):FireClient(player,{
		Kind="CastCancelled",ArenaId=arena,BattleId=battle,Sequence=sequence,CastId=cast.CastId,
		CasterGUID=string.sub(cast.Source,3),EndsAt=workspace:GetServerTimeNow(),
	})
end

function CombatVFXReplicator.Status(player: Player, arena: string, battle: number, sequence: number, r: Status.StatusRecord, reason: string)
	if player:GetAttribute("ArenaId") ~= arena then
		return
	end
	local offset = workspace:GetServerTimeNow() - os.clock()
	Remotes.GetEvent(Remotes.EventNames.CombatEffectSync):FireClient(player, {
		Kind = if reason == "Added" then "StatusAdded" elseif reason == "Updated" then "StatusUpdated" else "StatusRemoved",
		ArenaId = arena, BattleId = battle, Sequence = sequence,
		Source = r.Source, Target = r.Target, Key = r.Key, Id = r.Id,
		StartsAt = r.StartsAt + offset, EndsAt = r.EndsAt + offset, Stacks = r.Stacks, Magnitude = r.Magnitude,
	})
end

function CombatVFXReplicator.BroadcastUnitSkill(payload: UnitSkillBroadcastPayload)
	local remote = Remotes.GetEvent(Remotes.EventNames.PlayUnitSkill)
	local origin = payload.OriginPos
	if payload.ArenaId and payload.ArenaId ~= "Lobby" then
		local owner = Players:GetPlayerByUserId(payload.OwnerUserId)
		if owner and owner:GetAttribute("ArenaId") == payload.ArenaId then
			remote:FireClient(owner, payload)
		end
		return
	end

	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.UserId == payload.OwnerUserId then
			remote:FireClient(plr, payload)
		else
			local char = plr.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if hrp and hrp:IsA("BasePart") then
				if (hrp.Position - origin).Magnitude <= BROADCAST_RADIUS then
					remote:FireClient(plr, payload)
				end
			end
		end
	end
end

return CombatVFXReplicator
