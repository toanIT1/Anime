--!strict

local CentralTowerBuilder = require(script.Parent.CentralTowerBuilder)
local WestVillageBuilder = require(script.Parent.WestVillageBuilder)
local AltarTrainingBuilder = require(script.Parent.AltarTrainingBuilder)
local EastForgeBuilder = require(script.Parent.EastForgeBuilder)
local SouthEastMarketBuilder = require(script.Parent.SouthEastMarketBuilder)

local LobbyHubBuilder = {}

LobbyHubBuilder.THEME_VERSION = 13

function LobbyHubBuilder.BuildIfMissing(workspace: Workspace)
	local lobby = workspace:FindFirstChild("Lobby")
	if not lobby then
		local folder = Instance.new("Folder")
		folder.Name = "Lobby"
		folder.Parent = workspace
		lobby = folder
	end

	local realLobby = lobby :: Instance
	if realLobby:GetAttribute("LobbyThemeVersion") == LobbyHubBuilder.THEME_VERSION then
		-- Always ensure async Catalog R15 Station Hero NPCs hydrate at runtime even when Edit-built Lobby is cached
		AltarTrainingBuilder.SpawnStationNPCs(realLobby)
		EastForgeBuilder.SpawnStationNPCs(realLobby)
		return
	end

	for _, child in ipairs(realLobby:GetChildren()) do
		child:Destroy()
	end
	realLobby:SetAttribute("LobbyThemeVersion", LobbyHubBuilder.THEME_VERSION)

	-- Build all 7 zones of the Dark Fantasy Manhwa Village Hub
	CentralTowerBuilder.Build(realLobby)
	WestVillageBuilder.Build(realLobby)
	AltarTrainingBuilder.Build(realLobby)
	EastForgeBuilder.Build(realLobby)
	SouthEastMarketBuilder.Build(realLobby)
end

return LobbyHubBuilder
