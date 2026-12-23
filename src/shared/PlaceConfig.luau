--!strict
-- Shared place-routing configuration for Dual-Place architecture:
--   1. Lobby Place (Hub, Summon, Forge, Mine, Co-op Raid Room Matchmaking)
--   2. Dedicated Combat Sub-Place (13 Atelier Arenas in ServerStorage, isolated ReserveServer per match)
-- Set COMBAT_PLACE_ID below (or via Workspace/ReplicatedStorage Attribute "CombatPlaceId")
-- after creating the Combat Sub-Place in Roblox Studio Asset Manager -> Places -> Add New Place.
-- In Studio Playtest (or when COMBAT_PLACE_ID == 0), games seamlessly fall back to local arena spawning.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

export type ServerRole = "Lobby" | "Combat"

local PlaceConfig = {}

PlaceConfig.UNIVERSE_ID = 10779814279
PlaceConfig.LOBBY_PLACE_ID = 134993137906040
PlaceConfig.COMBAT_PLACE_ID = 105644681964027 -- Combat Sub-Place in Universe 10779814279

PlaceConfig.TICKET_MEMORY_STORE_NAME = "AMS_MatchTickets_v1"
PlaceConfig.TICKET_TTL_SECONDS = 180
PlaceConfig.PARTY_ARRIVAL_WAIT_SECONDS = 8
PlaceConfig.COMBAT_IDLE_SHUTDOWN_SECONDS = 45
PlaceConfig.ARENA_TEMPLATE_SPACING = 2400

local function readPositiveIntAttr(container: Instance, attrName: string): number?
	local raw = container:GetAttribute(attrName)
	if type(raw) == "number" and raw > 0 and raw == math.floor(raw) and raw < math.huge then
		return raw
	end
	return nil
end

function PlaceConfig.GetLobbyPlaceId(): number
	return readPositiveIntAttr(ReplicatedStorage, "LobbyPlaceId")
		or readPositiveIntAttr(Workspace, "LobbyPlaceId")
		or PlaceConfig.LOBBY_PLACE_ID
end

function PlaceConfig.GetCombatPlaceId(): number
	return readPositiveIntAttr(ReplicatedStorage, "CombatPlaceId")
		or readPositiveIntAttr(Workspace, "CombatPlaceId")
		or PlaceConfig.COMBAT_PLACE_ID
end

function PlaceConfig.IsCombatServer(): boolean
	local roleAttr = Workspace:GetAttribute("ServerRole") or ReplicatedStorage:GetAttribute("ServerRole")
	if roleAttr == "Combat" then
		return true
	end
	if roleAttr == "Lobby" then
		return false
	end

	local combatId = PlaceConfig.GetCombatPlaceId()
	local lobbyId = PlaceConfig.GetLobbyPlaceId()
	if game.PlaceId > 0 and combatId > 0 and combatId ~= lobbyId and game.PlaceId == combatId then
		return true
	end
	return false
end

function PlaceConfig.GetServerRole(): ServerRole
	return if PlaceConfig.IsCombatServer() then "Combat" else "Lobby"
end

function PlaceConfig.ShouldUseCrossServerMatch(): boolean
	if RunService:IsStudio() then
		return false
	end
	if PlaceConfig.IsCombatServer() then
		return false
	end
	local combatId = PlaceConfig.GetCombatPlaceId()
	local lobbyId = PlaceConfig.GetLobbyPlaceId()
	return combatId > 0 and combatId ~= lobbyId
end

function PlaceConfig.ShouldTeleportBackToLobby(): boolean
	if RunService:IsStudio() then
		return false
	end
	if not PlaceConfig.IsCombatServer() then
		return false
	end
	local lobbyId = PlaceConfig.GetLobbyPlaceId()
	return lobbyId > 0 and lobbyId ~= game.PlaceId
end

return PlaceConfig
