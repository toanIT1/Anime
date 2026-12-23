--!strict

-- Centralized Audio Registry for AnimeMultiverseSquad.
-- Only verified real Roblox audio IDs are populated here. Empty string = un-uploaded slot (see docs/AUDIO_REQUESTS.md).

local SoundConfig = {}

SoundConfig.CROSSFADE_SECONDS = 0.8
SoundConfig.MAX_CONCURRENT_SFX_VOICES = 12
SoundConfig.BGM_BASE_GAIN = 0.40
SoundConfig.SFX_BASE_GAIN = 0.65

SoundConfig.ZoneBGM = {
	Lobby = "",
	Mine = "",
	Forge = "",
	Summon = "",
	Tower = "",
	TowerBoss = "",
} :: { [string]: string }

SoundConfig.SFX = {
	-- Verified existing blacksmith anvil sounds
	AnvilClink1 = "rbxassetid://9113133643",
	AnvilClink2 = "rbxassetid://9125361455",
	AnvilClink3 = "rbxassetid://94770719520666",

	-- Un-uploaded UI/combat slots (tracked in docs/AUDIO_REQUESTS.md; zero fabricated IDs)
	Button = "",
	Equip = "",
	Unequip = "",
	Error = "",
	LevelUp = "",
	Hit = "",
	Crit = "",
	Skill = "",
	BossTelegraph = "",
	ChestOpen = "",
	SummonReveal = "",
} :: { [string]: string }

function SoundConfig.GetBGMId(zoneId: string): string
	return SoundConfig.ZoneBGM[zoneId] or ""
end

function SoundConfig.GetSFXId(sfxKey: string): string
	return SoundConfig.SFX[sfxKey] or ""
end

return SoundConfig
