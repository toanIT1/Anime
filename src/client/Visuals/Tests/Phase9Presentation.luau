--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EquipmentCatalog = require(ReplicatedStorage.Shared.EquipmentCatalog)
local SoundConfig = require(ReplicatedStorage.Shared.SoundConfig)
local TacticalRoster = require(ReplicatedStorage.Shared.TacticalRoster)

local ClientRoot = script.Parent.Parent.Parent
local AnimeArtManifest = require(ClientRoot.UI.AnimeArtManifest)
local AudioController = require(ClientRoot.Audio.AudioController)

local Phase9Presentation = {}

function Phase9Presentation.Run(): { Passed: number, Failed: number, Errors: { string } }
	local passed, failed = 0, 0
	local errors: { string } = {}
	local function check(cond: boolean, msg: string)
		if cond then passed += 1 else failed += 1; table.insert(errors, msg) end
	end

	-- 1. All 26 units have non-empty English Passive & Skill descriptions (never "+0% Tactical")
	local count = 0
	for unitId, def in pairs(TacticalRoster) do
		count += 1
		local pDesc = def.Passive and def.Passive.Description or ""
		local sDesc = def.Skill and def.Skill.Description or ""
		check(type(pDesc) == "string" and #pDesc > 10 and not string.find(pDesc, "0%% Tactical"), "Bad passive desc: " .. unitId)
		check(type(sDesc) == "string" and #sDesc > 10, "Bad skill desc: " .. unitId)
	end
	check(count == 26, "Expected 26 TacticalRoster units, got " .. tostring(count))

	-- 2. AnimeArtManifest.GetEquipArtKey resolves Weapon, Necklace, Relic for Tiers 1..3
	for _, slot in ipairs({ "Weapon", "Necklace", "Relic" }) do
		for tier = 1, 3 do
			local artKey = AnimeArtManifest.GetEquipArtKey(nil, slot, tier)
			check(type(artKey) == "string" and artKey ~= "", "Missing art key for " .. slot .. " T" .. tostring(tier))
			check(AnimeArtManifest.Assets[artKey] ~= nil, "Unregistered art key: " .. artKey)
		end
	end

	-- 3. EquipmentCatalog covers 18 items & 6 sets
	local itemCount = 0
	for _ in pairs(EquipmentCatalog.Items) do itemCount += 1 end
	local setCount = 0
	for _ in pairs(EquipmentCatalog.Sets) do setCount += 1 end
	check(itemCount == 18, "Expected 18 equipment items, got " .. tostring(itemCount))
	check(setCount == 6, "Expected 6 equipment sets, got " .. tostring(setCount))

	-- 4. AudioConfig & AudioController invariants
	check(SoundConfig.CROSSFADE_SECONDS == 0.8, "Expected 0.8s BGM crossfade")
	check(SoundConfig.MAX_CONCURRENT_SFX_VOICES == 12, "Expected 12 max SFX voices")
	check(SoundConfig.GetSFXId("AnvilClink1") ~= "", "AnvilClink1 missing")
	check(SoundConfig.GetSFXId("AnvilClink2") ~= "", "AnvilClink2 missing")
	check(SoundConfig.GetSFXId("AnvilClink3") ~= "", "AnvilClink3 missing")
	check(AudioController.GetActiveVoiceCount() <= 12, "Active SFX voice cap exceeded")

	return { Passed = passed, Failed = failed, Errors = errors }
end

return Phase9Presentation
