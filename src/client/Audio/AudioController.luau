--!strict

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local SoundConfig = require(ReplicatedStorage.Shared.SoundConfig)
local Types = require(ReplicatedStorage.Shared.Types)

local AudioController = {}

local initialized = false
local started = false
local bgmVolume = 0.5
local sfxVolume = 0.75
local currentZoneId = ""
local activeBgm: Sound? = nil
local fadingBgm: Sound? = nil
local sfxVoices: { Sound } = {}
local preloadedSounds: { [string]: Sound } = {}

local function getMaxVoices(): number
	return SoundConfig.MAX_CONCURRENT_SFX_VOICES
end

local function pruneStoppedVoices()
	local idx = 1
	while idx <= #sfxVoices do
		local s = sfxVoices[idx]
		if not s.Parent or not s.IsPlaying then
			if s.Parent then
				s:Destroy()
			end
			table.remove(sfxVoices, idx)
		else
			idx += 1
		end
	end
end

function AudioController.Init(_controllers: { [string]: any }?)
	if initialized then
		return
	end
	initialized = true
	task.spawn(function()
		local toPreload: { Instance } = {}
		for key, assetId in pairs(SoundConfig.SFX) do
			if assetId ~= "" then
				local snd = Instance.new("Sound")
				snd.Name = "Preload_" .. key
				snd.SoundId = assetId
				snd.Parent = SoundService
				preloadedSounds[key] = snd
				table.insert(toPreload, snd)
			end
		end
		if #toPreload > 0 then
			pcall(function()
				ContentProvider:PreloadAsync(toPreload)
			end)
		end
	end)
end

function AudioController.Start()
	if started then
		return
	end
	started = true
end

function AudioController.ApplySettings(settings: Types.PlayerSettings)
	bgmVolume = math.clamp(settings.BGMVolume or 0, 0, 1)
	sfxVolume = math.clamp(settings.SFXVolume or 0, 0, 1)
	if activeBgm then
		activeBgm.Volume = if bgmVolume <= 0.001 then 0 else (bgmVolume * SoundConfig.BGM_BASE_GAIN)
	end
	if sfxVolume <= 0.001 then
		for _, v in ipairs(sfxVoices) do
			v.Volume = 0
		end
	end
end

function AudioController.GetVolumes(): (number, number)
	return bgmVolume, sfxVolume
end

function AudioController.GetActiveVoiceCount(): number
	pruneStoppedVoices()
	return #sfxVoices
end

function AudioController.SetZoneBGM(zoneId: string)
	if zoneId == currentZoneId then
		return
	end
	currentZoneId = zoneId
	local assetId = SoundConfig.GetBGMId(zoneId)
	local crossfadeDur = SoundConfig.CROSSFADE_SECONDS

	if fadingBgm then
		fadingBgm:Stop()
		fadingBgm:Destroy()
		fadingBgm = nil
	end

	if activeBgm then
		local old = activeBgm
		fadingBgm = old
		activeBgm = nil
		local tw = TweenService:Create(old, TweenInfo.new(crossfadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Volume = 0,
		})
		tw:Play()
		task.delay(crossfadeDur + 0.05, function()
			if old.Parent then
				old:Stop()
				old:Destroy()
			end
			if fadingBgm == old then
				fadingBgm = nil
			end
		end)
	end

	if assetId == "" then
		return
	end

	local nextBgm = Instance.new("Sound")
	nextBgm.Name = "ZoneBGM_" .. zoneId
	nextBgm.SoundId = assetId
	nextBgm.Looped = true
	nextBgm.Volume = 0
	nextBgm.Parent = SoundService
	nextBgm:Play()
	activeBgm = nextBgm

	local targetVol = if bgmVolume <= 0.001 then 0 else (bgmVolume * SoundConfig.BGM_BASE_GAIN)
	TweenService:Create(nextBgm, TweenInfo.new(crossfadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Volume = targetVol,
	}):Play()
end

function AudioController.PlaySFX(sfxKey: string, pitchMult: number?, volScale: number?): boolean
	if sfxVolume <= 0.001 then
		return false
	end
	local assetId = SoundConfig.GetSFXId(sfxKey)
	if assetId == "" then
		return false
	end
	pruneStoppedVoices()
	if #sfxVoices >= getMaxVoices() then
		local oldest = table.remove(sfxVoices, 1)
		if oldest then
			oldest:Stop()
			oldest:Destroy()
		end
	end

	local snd = Instance.new("Sound")
	snd.Name = "SFX_" .. sfxKey
	snd.SoundId = assetId
	snd.PlaybackSpeed = math.clamp(pitchMult or 1.0, 0.5, 2.0)
	snd.Volume = math.clamp(sfxVolume * SoundConfig.SFX_BASE_GAIN * (volScale or 1.0), 0, 2.0)
	snd.Parent = SoundService
	table.insert(sfxVoices, snd)

	snd.Ended:Connect(function()
		if snd.Parent then
			snd:Destroy()
		end
	end)
	snd:Play()
	return true
end

return AudioController
