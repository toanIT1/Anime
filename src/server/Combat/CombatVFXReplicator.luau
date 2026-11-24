--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local CombatVFXReplicator = {}

local BROADCAST_RADIUS = 220

export type UnitSkillBroadcastPayload = {
	OwnerUserId: number,
	CasterGUID: string,
	UnitId: string,
	OriginPos: Vector3,
	TargetPos: Vector3,
	SkillName: string,
}

function CombatVFXReplicator.BroadcastUnitSkill(payload: UnitSkillBroadcastPayload)
	local remote = Remotes.GetEvent(Remotes.EventNames.PlayUnitSkill)
	local origin = payload.OriginPos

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
