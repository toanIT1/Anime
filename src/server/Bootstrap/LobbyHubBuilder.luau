--!strict

local CentralTowerBuilder = require(script.Parent.CentralTowerBuilder)
local WestVillageBuilder = require(script.Parent.WestVillageBuilder)
local AltarTrainingBuilder = require(script.Parent.AltarTrainingBuilder)
local EastForgeBuilder = require(script.Parent.EastForgeBuilder)
local SouthEastMarketBuilder = require(script.Parent.SouthEastMarketBuilder)
local LobbyDetailEnhancer = require(script.Parent.LobbyDetailEnhancer)

local LobbyHubBuilder = {}

LobbyHubBuilder.THEME_VERSION = 14

function LobbyHubBuilder.BuildIfMissing(_workspace: Workspace)
	-- Old lobby disabled; keep function for MockWorldBuilder caller compatibility.
	return
end

return LobbyHubBuilder
