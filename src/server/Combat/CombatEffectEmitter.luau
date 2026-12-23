--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

export type GridCell = {
	Row: number,
	Col: number,
}

export type PassiveProcPayload = {
	Kind: "PassiveProc",
	ArenaId: string,
	BattleId: number,
	Sequence: number,
	OwnerKey: string,
	PassiveId: string,
	TargetKey: string?,
	At: number,
}

export type TelegraphPayload = {
	Kind: "Telegraph",
	ArenaId: string,
	BattleId: number,
	Sequence: number,
	CastId: string,
	SourceId: string,
	SkillId: string,
	Cells: { GridCell },
	StartsAt: number,
	ImpactAt: number,
}

export type TelegraphCancelledPayload = {
	Kind: "TelegraphCancelled",
	ArenaId: string,
	BattleId: number,
	Sequence: number,
	CastId: string,
	SourceId: string,
	SkillId: string,
	EndsAt: number,
}

local MAX_TELEGRAPH_CELLS = 60

local CombatEffectEmitter = {}

local function canSendToArena(player: Player, arenaId: string): boolean
	if not player.Parent then
		return false
	end
	return player:GetAttribute("ArenaId") == arenaId
end

local function sanitizeCells(cells: { GridCell }): { GridCell }
	local out: { GridCell } = {}
	local seen: { [string]: boolean } = {}
	for _, cell in cells do
		local r = math.floor(cell.Row)
		local c = math.floor(cell.Col)
		if r >= 1 and r <= 6 and c >= 1 and c <= 10 then
			local key = r .. ":" .. c
			if not seen[key] then
				seen[key] = true
				table.insert(out, { Row = r, Col = c })
				if #out >= MAX_TELEGRAPH_CELLS then
					break
				end
			end
		end
	end
	return out
end

function CombatEffectEmitter.PassiveProc(
	player: Player,
	arenaId: string,
	battleId: number,
	sequence: number,
	ownerKey: string,
	passiveId: string,
	targetKey: string?
)
	if not canSendToArena(player, arenaId) then
		return
	end
	local payload: PassiveProcPayload = {
		Kind = "PassiveProc",
		ArenaId = arenaId,
		BattleId = battleId,
		Sequence = sequence,
		OwnerKey = ownerKey,
		PassiveId = passiveId,
		TargetKey = targetKey,
		At = workspace:GetServerTimeNow(),
	}
	Remotes.GetEvent(Remotes.EventNames.CombatEffectSync):FireClient(player, payload)
end

function CombatEffectEmitter.Telegraph(
	player: Player,
	arenaId: string,
	battleId: number,
	sequence: number,
	castId: string,
	sourceId: string,
	skillId: string,
	cells: { GridCell },
	startsAt: number,
	impactAt: number
)
	if not canSendToArena(player, arenaId) then
		return
	end
	local safeCells = sanitizeCells(cells)
	if #safeCells == 0 then
		return
	end
	local payload: TelegraphPayload = {
		Kind = "Telegraph",
		ArenaId = arenaId,
		BattleId = battleId,
		Sequence = sequence,
		CastId = castId,
		SourceId = sourceId,
		SkillId = skillId,
		Cells = safeCells,
		StartsAt = startsAt,
		ImpactAt = impactAt,
	}
	Remotes.GetEvent(Remotes.EventNames.CombatEffectSync):FireClient(player, payload)
end

function CombatEffectEmitter.TelegraphCancelled(
	player: Player,
	arenaId: string,
	battleId: number,
	sequence: number,
	castId: string,
	sourceId: string,
	skillId: string
)
	if not canSendToArena(player, arenaId) then
		return
	end
	local payload: TelegraphCancelledPayload = {
		Kind = "TelegraphCancelled",
		ArenaId = arenaId,
		BattleId = battleId,
		Sequence = sequence,
		CastId = castId,
		SourceId = sourceId,
		SkillId = skillId,
		EndsAt = workspace:GetServerTimeNow(),
	}
	Remotes.GetEvent(Remotes.EventNames.CombatEffectSync):FireClient(player, payload)
end

return CombatEffectEmitter
