--!strict

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local VillageBuildUtils = require(script.Parent.VillageBuildUtils)
local LobbyHubBuilder = require(script.Parent.LobbyHubBuilder)

local MockWorldBuilder = {}

local isBuilt = false
local WORLD_LAYOUT_VERSION = 13

local COLOR_SKIN = Color3.fromRGB(255, 224, 196)
local createPart = VillageBuildUtils.CreatePart

-- ============================================================================
-- DARK FANTASY MANHWA TWILIGHT LIGHTING SETUP
-- ============================================================================
local function setupDarkFantasyLighting()
	Lighting.ClockTime = 17.95
	Lighting.Brightness = 1.35
	Lighting.ExposureCompensation = -0.10
	Lighting.Ambient = Color3.fromRGB(70, 76, 96)
	Lighting.OutdoorAmbient = Color3.fromRGB(112, 126, 158)
	Lighting.ColorShift_Top = Color3.fromRGB(168, 188, 232)
	Lighting.ColorShift_Bottom = Color3.fromRGB(48, 54, 76)
	Lighting.EnvironmentDiffuseScale = 0.72
	Lighting.EnvironmentSpecularScale = 0.30
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.28

	-- Remove stray Roblox template post-processing effects sitting directly inside Workspace or duplicate Skies in Lighting
	for _, strayName in ipairs({ "Bloom", "Blur", "ColorCorrection", "SunRays" }) do
		local stray = Workspace:FindFirstChild(strayName)
		if stray and stray:IsA("PostEffect") then
			stray:Destroy()
		end
	end

	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("Sky") and child.Name ~= "DarkFantasySky" then
			child:Destroy()
		elseif child:IsA("SunRaysEffect") or child:IsA("BlurEffect") then
			child:Destroy()
		end
	end

	local sky = Lighting:FindFirstChild("DarkFantasySky")
	if not sky or not sky:IsA("Sky") then
		local newSky = Instance.new("Sky")
		newSky.Name = "DarkFantasySky"
		newSky.Parent = Lighting
		sky = newSky
	end
	local realSky = sky :: Sky
	realSky.CelestialBodiesShown = true
	realSky.MoonAngularSize = 14
	realSky.SunAngularSize = 10
	realSky.StarCount = 2600

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		local newAtm = Instance.new("Atmosphere")
		newAtm.Name = "DarkFantasyAtmosphere"
		newAtm.Parent = Lighting
		atmosphere = newAtm
	end
	local realAtm = atmosphere :: Atmosphere
	realAtm.Density = 0.16
	realAtm.Offset = 0.10
	realAtm.Color = Color3.fromRGB(68, 82, 114)
	realAtm.Decay = Color3.fromRGB(44, 52, 76)
	realAtm.Haze = 1.15
	realAtm.Glare = 0.08

	local cc = Lighting:FindFirstChild("SimulatorColorCorrection") or Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if not cc or not cc:IsA("ColorCorrectionEffect") then
		local newCC = Instance.new("ColorCorrectionEffect")
		newCC.Name = "SimulatorColorCorrection"
		newCC.Parent = Lighting
		cc = newCC
	end
	local realCC = cc :: ColorCorrectionEffect
	realCC.Enabled = true
	realCC.Saturation = 0.08
	realCC.Contrast = 0.05
	realCC.Brightness = 0
	realCC.TintColor = Color3.fromRGB(240, 244, 255)

	local bloom = Lighting:FindFirstChild("SimulatorBloom") or Lighting:FindFirstChildOfClass("BloomEffect")
	if not bloom or not bloom:IsA("BloomEffect") then
		local newBloom = Instance.new("BloomEffect")
		newBloom.Name = "SimulatorBloom"
		newBloom.Parent = Lighting
		bloom = newBloom
	end
	local realBloom = bloom :: BloomEffect
	realBloom.Enabled = true
	realBloom.Intensity = 0.12
	realBloom.Size = 12
	realBloom.Threshold = 2.40

	local dof = Lighting:FindFirstChild("SimulatorDOF") or Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if not dof or not dof:IsA("DepthOfFieldEffect") then
		local newDOF = Instance.new("DepthOfFieldEffect")
		newDOF.Name = "SimulatorDOF"
		newDOF.Parent = Lighting
		dof = newDOF
	end
	local realDOF = dof :: DepthOfFieldEffect
	realDOF.Enabled = false
end

-- ============================================================================
-- DUNGEON ARENAS (TRIAL & RAID)
-- ============================================================================
local function buildDungeonArenasIfMissing()
	local arenas = Workspace:FindFirstChild("DungeonArenas")
	if not arenas then
		local folder = Instance.new("Folder")
		folder.Name = "DungeonArenas"
		folder.Parent = Workspace
		arenas = folder
	end
	local realArenas = arenas :: Instance

	if not realArenas:FindFirstChild("Trial") then
		local trialModel = Instance.new("Model")
		trialModel.Name = "Trial"
		local pos = GameConfig.DungeonArenas.Trial
		local floor = createPart({
			Name = "TrialFloor",
			Size = Vector3.new(116, 4, 116),
			Position = pos - Vector3.new(0, 5, 0),
			Color = Color3.fromRGB(58, 76, 112),
			Parent = trialModel,
		})
		createPart({
			Name = "TrialRing",
			Size = Vector3.new(0.18, 86, 86),
			CFrame = CFrame.new(pos.X, pos.Y - 2.9, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(72, 198, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.65,
			CanCollide = false,
			Shape = Enum.PartType.Cylinder,
			Parent = trialModel,
		})
		for i = 1, 8 do
			local ang = (i - 1) * (math.pi * 2 / 8)
			local px = pos.X + math.cos(ang) * 52
			local pz = pos.Z + math.sin(ang) * 52
			createPart({
				Name = "TrialPillar_" .. tostring(i),
				Size = Vector3.new(4, 18, 4),
				Position = Vector3.new(px, pos.Y + 6, pz),
				Color = Color3.fromRGB(72, 198, 255),
				Material = Enum.Material.Neon,
				Parent = trialModel,
			})
		end
		trialModel.PrimaryPart = floor
		trialModel.Parent = realArenas
	end

	if not realArenas:FindFirstChild("Raid") then
		local raidModel = Instance.new("Model")
		raidModel.Name = "Raid"
		local pos = GameConfig.DungeonArenas.Raid
		local floor = createPart({
			Name = "RaidFloor",
			Size = Vector3.new(132, 4, 132),
			Position = pos - Vector3.new(0, 5, 0),
			Color = Color3.fromRGB(68, 42, 56),
			Parent = raidModel,
		})
		createPart({
			Name = "RaidRing",
			Size = Vector3.new(0.18, 96, 96),
			CFrame = CFrame.new(pos.X, pos.Y - 2.9, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(248, 72, 92),
			Material = Enum.Material.Neon,
			Transparency = 0.60,
			CanCollide = false,
			Shape = Enum.PartType.Cylinder,
			Parent = raidModel,
		})
		for i = 1, 8 do
			local ang = (i - 1) * (math.pi * 2 / 8)
			local px = pos.X + math.cos(ang) * 58
			local pz = pos.Z + math.sin(ang) * 58
			createPart({
				Name = "RaidPillar_" .. tostring(i),
				Size = Vector3.new(4.5, 20, 4.5),
				Position = Vector3.new(px, pos.Y + 7, pz),
				Color = Color3.fromRGB(248, 72, 92),
				Material = Enum.Material.Neon,
				Parent = raidModel,
			})
		end
		raidModel.PrimaryPart = floor
		raidModel.Parent = realArenas
	end
end

-- ============================================================================
-- 45 DETAILED BLOCKY R6 ANIME UNIT RIGS
-- ============================================================================
type UnitVisualStyle = {
	SkinColor: Color3?,
	TorsoColor: Color3?,
	LegColor: Color3?,
	ArmColor: Color3?,
	BeltColor: Color3?,
	HairColor: Color3,
	HairStyle: string, -- "SpikyGoku"|"TallVegeta"|"SweptBang"|"ShortCut"|"Bob"|"WavyLong"|"Bald"|"SpikyWild"|"StarSpiky"
	HairNeon: boolean?,
	Headgear: string?, -- "StrawHat"|"LawHat"|"ChopperHat"|"Turban"|"Blindfold"|"Glasses"|"PandaEars"|"PirateHat"|"Horns"|"Bandana"|"None"
	EyeStyle: string?, -- "Fierce"|"Crimson"|"Cyan"|"Gold"|"Purple"|"Glasses"|"Blindfold"|"Dots"|"ThirdEye"|"Scar"
	BackAccessory: string?, -- "BackSword"|"Cape"|"WhiteScarf"|"ShadowSpikes"|"RikaCrown"
	BackColor: Color3?,
	Weapon: string?, -- "SpiritSword"|"Katana"|"TripleKatana"|"Nodachi"|"Saber"|"Club"|"Staff"|"Hammer"|"Cleaver"|"Spear"|"Orb"|"Slingshot"|"IfritFlame"
	WeaponColor: Color3?,
	WeaponNeon: boolean?,
	Scale: number?,
}

local UNIT_STYLES: { [string]: UnitVisualStyle } = {
	-- Dragon Ball (15)
	DB_Krillin = {
		HairColor = Color3.fromRGB(255, 224, 196), HairStyle = "Bald", EyeStyle = "Dots",
		TorsoColor = Color3.fromRGB(238, 114, 38), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(238, 114, 38),
		BeltColor = Color3.fromRGB(36, 78, 178),
	},
	DB_Yamcha = {
		HairColor = Color3.fromRGB(28, 28, 36), HairStyle = "SweptBang", EyeStyle = "Scar",
		TorsoColor = Color3.fromRGB(232, 108, 44), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(232, 108, 44),
		BeltColor = Color3.fromRGB(48, 88, 184),
	},
	DB_Tien = {
		HairColor = COLOR_SKIN, HairStyle = "Bald", EyeStyle = "ThirdEye",
		TorsoColor = Color3.fromRGB(64, 152, 92), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(52, 128, 78),
		BeltColor = Color3.fromRGB(238, 206, 92),
	},
	DB_Piccolo = {
		SkinColor = Color3.fromRGB(92, 186, 98), HairColor = Color3.fromRGB(240, 242, 248), HairStyle = "Bald",
		Headgear = "Turban", EyeStyle = "Fierce", BackAccessory = "Cape", BackColor = Color3.fromRGB(238, 240, 248),
		TorsoColor = Color3.fromRGB(116, 62, 168), ArmColor = Color3.fromRGB(92, 186, 98), LegColor = Color3.fromRGB(116, 62, 168),
		BeltColor = Color3.fromRGB(214, 64, 72),
	},
	DB_Gohan = {
		HairColor = Color3.fromRGB(26, 28, 36), HairStyle = "SweptBang", EyeStyle = "Fierce",
		BackAccessory = "Cape", BackColor = Color3.fromRGB(238, 240, 248),
		TorsoColor = Color3.fromRGB(112, 66, 178), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(112, 66, 178),
		BeltColor = Color3.fromRGB(218, 62, 68),
	},
	DB_Gohan_Evo = {
		HairColor = Color3.fromRGB(232, 238, 248), HairStyle = "SpikyGoku", HairNeon = true, EyeStyle = "Crimson",
		TorsoColor = Color3.fromRGB(108, 62, 172), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(92, 52, 148),
		BeltColor = Color3.fromRGB(228, 56, 78), Weapon = "Orb", WeaponColor = Color3.fromRGB(235, 62, 96), WeaponNeon = true,
	},
	DB_Trunks = {
		HairColor = Color3.fromRGB(186, 152, 238), HairStyle = "SweptBang", EyeStyle = "Fierce",
		BackAccessory = "BackSword", BackColor = Color3.fromRGB(212, 56, 56),
		TorsoColor = Color3.fromRGB(68, 118, 212), ArmColor = Color3.fromRGB(68, 118, 212), LegColor = Color3.fromRGB(42, 46, 58),
		BeltColor = Color3.fromRGB(212, 176, 72),
	},
	DB_Trunks_Evo = {
		HairColor = Color3.fromRGB(255, 224, 72), HairStyle = "TallVegeta", HairNeon = true, EyeStyle = "Cyan",
		TorsoColor = Color3.fromRGB(72, 132, 228), ArmColor = Color3.fromRGB(72, 132, 228), LegColor = Color3.fromRGB(42, 46, 58),
		BeltColor = Color3.fromRGB(255, 214, 72), Weapon = "SpiritSword", WeaponColor = Color3.fromRGB(72, 218, 255), WeaponNeon = true,
	},
	DB_Vegeta = {
		HairColor = Color3.fromRGB(24, 26, 34), HairStyle = "TallVegeta", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(238, 242, 248), ArmColor = Color3.fromRGB(42, 78, 178), LegColor = Color3.fromRGB(42, 78, 178),
		BeltColor = Color3.fromRGB(245, 198, 62),
	},
	DB_Vegeta_Evo = {
		HairColor = Color3.fromRGB(158, 64, 224), HairStyle = "TallVegeta", HairNeon = true, EyeStyle = "Purple",
		TorsoColor = Color3.fromRGB(58, 52, 98), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(46, 42, 82),
		BeltColor = Color3.fromRGB(255, 198, 72), Weapon = "Orb", WeaponColor = Color3.fromRGB(178, 68, 245), WeaponNeon = true,
	},
	DB_Goku = {
		HairColor = Color3.fromRGB(24, 24, 30), HairStyle = "SpikyGoku", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(238, 114, 38), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(238, 114, 38),
		BeltColor = Color3.fromRGB(32, 82, 198),
	},
	DB_Goku_Evo = {
		HairColor = Color3.fromRGB(224, 234, 248), HairStyle = "SpikyGoku", HairNeon = true, EyeStyle = "Cyan",
		TorsoColor = Color3.fromRGB(242, 216, 188), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(36, 72, 168),
		BeltColor = Color3.fromRGB(108, 206, 255), Weapon = "Orb", WeaponColor = Color3.fromRGB(115, 206, 255), WeaponNeon = true,
	},
	DB_Broly = {
		HairColor = Color3.fromRGB(28, 36, 32), HairStyle = "SpikyWild", EyeStyle = "Fierce", Scale = 1.15,
		TorsoColor = Color3.fromRGB(245, 210, 178), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(122, 56, 152),
		BeltColor = Color3.fromRGB(68, 212, 92),
	},
	DB_Broly_Evo = {
		HairColor = Color3.fromRGB(108, 255, 86), HairStyle = "SpikyWild", HairNeon = true, EyeStyle = "Cyan", Scale = 1.2,
		TorsoColor = Color3.fromRGB(245, 210, 178), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(98, 42, 138),
		BeltColor = Color3.fromRGB(52, 238, 108), Weapon = "Orb", WeaponColor = Color3.fromRGB(92, 255, 112), WeaponNeon = true,
	},
	DB_Vegito_Craft = {
		HairColor = Color3.fromRGB(48, 188, 255), HairStyle = "SpikyGoku", HairNeon = true, EyeStyle = "Cyan", Scale = 1.15,
		TorsoColor = Color3.fromRGB(36, 86, 198), ArmColor = Color3.fromRGB(238, 114, 38), LegColor = Color3.fromRGB(36, 86, 198),
		BeltColor = Color3.fromRGB(255, 212, 68), Weapon = "SpiritSword", WeaponColor = Color3.fromRGB(64, 208, 255), WeaponNeon = true,
	},

	-- One Piece (15)
	OP_Usopp = {
		HairColor = Color3.fromRGB(28, 28, 34), HairStyle = "SpikyWild", Headgear = "Glasses", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(146, 118, 72), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(108, 86, 56),
		BeltColor = Color3.fromRGB(255, 168, 52), Weapon = "Slingshot", WeaponColor = Color3.fromRGB(132, 82, 42),
	},
	OP_Chopper = {
		SkinColor = Color3.fromRGB(218, 168, 118), HairColor = Color3.fromRGB(238, 124, 166), HairStyle = "Bald",
		Headgear = "ChopperHat", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(110, 198, 255), ArmColor = Color3.fromRGB(218, 168, 118), LegColor = Color3.fromRGB(162, 68, 78),
		BeltColor = Color3.fromRGB(240, 224, 120),
	},
	OP_Nami = {
		HairColor = Color3.fromRGB(245, 138, 56), HairStyle = "WavyLong", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(72, 168, 232), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(48, 82, 152),
		BeltColor = Color3.fromRGB(255, 216, 72), Weapon = "Staff", WeaponColor = Color3.fromRGB(92, 198, 255), WeaponNeon = true,
	},
	OP_Sanji = {
		HairColor = Color3.fromRGB(248, 218, 78), HairStyle = "SweptBang", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(34, 38, 52), ArmColor = Color3.fromRGB(34, 38, 52), LegColor = Color3.fromRGB(30, 34, 46),
		BeltColor = Color3.fromRGB(232, 192, 56), Weapon = "IfritFlame", WeaponColor = Color3.fromRGB(82, 198, 255), WeaponNeon = true,
	},
	OP_Law = {
		HairColor = Color3.fromRGB(28, 30, 38), HairStyle = "ShortCut", Headgear = "LawHat", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(228, 198, 64), ArmColor = Color3.fromRGB(36, 38, 48), LegColor = Color3.fromRGB(48, 62, 108),
		BeltColor = Color3.fromRGB(92, 224, 245), Weapon = "Nodachi", WeaponColor = Color3.fromRGB(212, 218, 232),
	},
	OP_Law_Evo = {
		HairColor = Color3.fromRGB(28, 30, 38), HairStyle = "ShortCut", Headgear = "LawHat", EyeStyle = "Cyan",
		TorsoColor = Color3.fromRGB(240, 212, 72), ArmColor = Color3.fromRGB(32, 34, 44), LegColor = Color3.fromRGB(42, 54, 96),
		BeltColor = Color3.fromRGB(115, 245, 255), Weapon = "Nodachi", WeaponColor = Color3.fromRGB(115, 245, 255), WeaponNeon = true,
	},
	OP_Zoro = {
		HairColor = Color3.fromRGB(54, 178, 86), HairStyle = "ShortCut", EyeStyle = "Scar",
		TorsoColor = Color3.fromRGB(36, 98, 56), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(32, 36, 44),
		BeltColor = Color3.fromRGB(198, 52, 62), Weapon = "TripleKatana", WeaponColor = Color3.fromRGB(186, 128, 245),
	},
	OP_Zoro_Evo = {
		HairColor = Color3.fromRGB(48, 218, 98), HairStyle = "ShortCut", Headgear = "Bandana", EyeStyle = "Scar",
		TorsoColor = Color3.fromRGB(28, 72, 46), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(28, 30, 38),
		BeltColor = Color3.fromRGB(186, 82, 245), Weapon = "TripleKatana", WeaponColor = Color3.fromRGB(186, 82, 245), WeaponNeon = true,
	},
	OP_Shanks = {
		HairColor = Color3.fromRGB(204, 42, 52), HairStyle = "SweptBang", EyeStyle = "Scar",
		BackAccessory = "Cape", BackColor = Color3.fromRGB(32, 34, 44),
		TorsoColor = Color3.fromRGB(238, 240, 248), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(68, 56, 48),
		BeltColor = Color3.fromRGB(198, 46, 56), Weapon = "Saber", WeaponColor = Color3.fromRGB(232, 236, 245),
	},
	OP_Shanks_Evo = {
		HairColor = Color3.fromRGB(232, 38, 48), HairStyle = "SweptBang", EyeStyle = "Crimson",
		BackAccessory = "Cape", BackColor = Color3.fromRGB(128, 22, 34),
		TorsoColor = Color3.fromRGB(238, 240, 248), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(48, 38, 34),
		BeltColor = Color3.fromRGB(255, 86, 86), Weapon = "Saber", WeaponColor = Color3.fromRGB(255, 78, 86), WeaponNeon = true,
	},
	OP_Luffy = {
		HairColor = Color3.fromRGB(24, 24, 30), HairStyle = "ShortCut", Headgear = "StrawHat", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(224, 52, 56), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(52, 92, 178),
		BeltColor = Color3.fromRGB(248, 212, 72),
	},
	OP_Luffy_Evo = {
		HairColor = Color3.fromRGB(248, 248, 255), HairStyle = "SpikyWild", HairNeon = true, EyeStyle = "Crimson",
		BackAccessory = "WhiteScarf", BackColor = Color3.fromRGB(248, 248, 255),
		TorsoColor = Color3.fromRGB(242, 244, 252), ArmColor = Color3.fromRGB(248, 248, 255), LegColor = Color3.fromRGB(238, 240, 250),
		BeltColor = Color3.fromRGB(168, 86, 232),
	},
	OP_Kaido = {
		HairColor = Color3.fromRGB(24, 26, 36), HairStyle = "SpikyWild", Headgear = "Horns", EyeStyle = "Fierce", Scale = 1.2,
		BackAccessory = "Cape", BackColor = Color3.fromRGB(142, 86, 198),
		TorsoColor = Color3.fromRGB(236, 198, 172), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(48, 52, 78),
		BeltColor = Color3.fromRGB(240, 186, 72), Weapon = "Club", WeaponColor = Color3.fromRGB(78, 84, 98),
	},
	OP_Kaido_Evo = {
		HairColor = Color3.fromRGB(255, 112, 42), HairStyle = "SpikyWild", HairNeon = true, Headgear = "Horns", EyeStyle = "Gold", Scale = 1.24,
		BackAccessory = "Cape", BackColor = Color3.fromRGB(238, 78, 38),
		TorsoColor = Color3.fromRGB(255, 128, 56), ArmColor = Color3.fromRGB(255, 152, 76), LegColor = Color3.fromRGB(58, 38, 42),
		BeltColor = Color3.fromRGB(255, 216, 78), Weapon = "Club", WeaponColor = Color3.fromRGB(255, 118, 42), WeaponNeon = true,
	},
	OP_Roger_Craft = {
		HairColor = Color3.fromRGB(26, 28, 34), HairStyle = "ShortCut", Headgear = "PirateHat", EyeStyle = "Fierce", Scale = 1.15,
		BackAccessory = "Cape", BackColor = Color3.fromRGB(212, 46, 52),
		TorsoColor = Color3.fromRGB(204, 48, 54), ArmColor = Color3.fromRGB(212, 46, 52), LegColor = Color3.fromRGB(36, 38, 48),
		BeltColor = Color3.fromRGB(255, 206, 72), Weapon = "Saber", WeaponColor = Color3.fromRGB(255, 212, 82), WeaponNeon = true,
	},

	-- Jujutsu Kaisen (15)
	JJK_Miwa = {
		HairColor = Color3.fromRGB(118, 196, 245), HairStyle = "WavyLong", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(32, 44, 72), ArmColor = Color3.fromRGB(32, 44, 72), LegColor = Color3.fromRGB(28, 38, 62),
		BeltColor = Color3.fromRGB(214, 232, 255), Weapon = "Katana", WeaponColor = Color3.fromRGB(220, 232, 245),
	},
	JJK_Panda = {
		SkinColor = Color3.fromRGB(242, 242, 248), HairColor = Color3.fromRGB(32, 34, 42), HairStyle = "Bald",
		Headgear = "PandaEars", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(238, 238, 244), ArmColor = Color3.fromRGB(32, 34, 42), LegColor = Color3.fromRGB(32, 34, 42),
		BeltColor = Color3.fromRGB(212, 62, 72),
	},
	JJK_Nobara = {
		HairColor = Color3.fromRGB(168, 92, 62), HairStyle = "Bob", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(34, 38, 62), ArmColor = Color3.fromRGB(34, 38, 62), LegColor = Color3.fromRGB(34, 38, 62),
		BeltColor = Color3.fromRGB(142, 92, 56), Weapon = "Hammer", WeaponColor = Color3.fromRGB(148, 92, 52),
	},
	JJK_Nanami = {
		HairColor = Color3.fromRGB(232, 206, 108), HairStyle = "SweptBang", Headgear = "Glasses", EyeStyle = "Glasses",
		TorsoColor = Color3.fromRGB(214, 192, 118), ArmColor = Color3.fromRGB(214, 192, 118), LegColor = Color3.fromRGB(186, 166, 102),
		BeltColor = Color3.fromRGB(68, 138, 212), Weapon = "Cleaver", WeaponColor = Color3.fromRGB(226, 228, 238),
	},
	JJK_Megumi = {
		HairColor = Color3.fromRGB(26, 30, 48), HairStyle = "StarSpiky", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(34, 40, 64), ArmColor = Color3.fromRGB(34, 40, 64), LegColor = Color3.fromRGB(28, 32, 52),
		BeltColor = Color3.fromRGB(98, 66, 178),
	},
	JJK_Megumi_Evo = {
		HairColor = Color3.fromRGB(22, 24, 42), HairStyle = "StarSpiky", EyeStyle = "Purple",
		BackAccessory = "ShadowSpikes", BackColor = Color3.fromRGB(132, 92, 232),
		TorsoColor = Color3.fromRGB(24, 28, 48), ArmColor = Color3.fromRGB(24, 28, 48), LegColor = Color3.fromRGB(20, 22, 38),
		BeltColor = Color3.fromRGB(132, 92, 232), Weapon = "Orb", WeaponColor = Color3.fromRGB(132, 92, 232), WeaponNeon = true,
	},
	JJK_Yuji = {
		HairColor = Color3.fromRGB(242, 132, 148), HairStyle = "SpikyGoku", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(32, 36, 52), ArmColor = Color3.fromRGB(32, 36, 52), LegColor = Color3.fromRGB(30, 32, 46),
		BeltColor = Color3.fromRGB(224, 68, 82), Weapon = "Orb", WeaponColor = Color3.fromRGB(224, 62, 86), WeaponNeon = true,
	},
	JJK_Yuji_Evo = {
		HairColor = Color3.fromRGB(248, 148, 168), HairStyle = "SpikyGoku", HairNeon = true, EyeStyle = "Crimson",
		TorsoColor = Color3.fromRGB(36, 28, 44), ArmColor = Color3.fromRGB(224, 62, 82), LegColor = Color3.fromRGB(28, 24, 38),
		BeltColor = Color3.fromRGB(255, 86, 118), Weapon = "Orb", WeaponColor = Color3.fromRGB(255, 62, 92), WeaponNeon = true,
	},
	JJK_Yuta = {
		HairColor = Color3.fromRGB(32, 36, 52), HairStyle = "SweptBang", EyeStyle = "Fierce",
		TorsoColor = Color3.fromRGB(238, 240, 248), ArmColor = Color3.fromRGB(238, 240, 248), LegColor = Color3.fromRGB(28, 32, 46),
		BeltColor = Color3.fromRGB(168, 72, 232), Weapon = "Katana", WeaponColor = Color3.fromRGB(192, 118, 255), WeaponNeon = true,
	},
	JJK_Yuta_Evo = {
		HairColor = Color3.fromRGB(24, 28, 44), HairStyle = "SweptBang", EyeStyle = "Purple",
		BackAccessory = "RikaCrown", BackColor = Color3.fromRGB(198, 92, 255),
		TorsoColor = Color3.fromRGB(255, 255, 255), ArmColor = Color3.fromRGB(255, 255, 255), LegColor = Color3.fromRGB(28, 30, 44),
		BeltColor = Color3.fromRGB(198, 92, 255), Weapon = "Katana", WeaponColor = Color3.fromRGB(218, 112, 255), WeaponNeon = true,
	},
	JJK_Gojo = {
		HairColor = Color3.fromRGB(238, 244, 255), HairStyle = "TallVegeta", Headgear = "Blindfold", EyeStyle = "Blindfold",
		TorsoColor = Color3.fromRGB(26, 32, 48), ArmColor = Color3.fromRGB(26, 32, 48), LegColor = Color3.fromRGB(22, 26, 40),
		BeltColor = Color3.fromRGB(82, 182, 255), Weapon = "Orb", WeaponColor = Color3.fromRGB(86, 198, 255), WeaponNeon = true,
	},
	JJK_Gojo_Evo = {
		HairColor = Color3.fromRGB(245, 248, 255), HairStyle = "TallVegeta", HairNeon = true, EyeStyle = "Cyan",
		TorsoColor = Color3.fromRGB(28, 36, 56), ArmColor = Color3.fromRGB(28, 36, 56), LegColor = Color3.fromRGB(24, 28, 44),
		BeltColor = Color3.fromRGB(192, 92, 255), Weapon = "Orb", WeaponColor = Color3.fromRGB(192, 82, 255), WeaponNeon = true,
	},
	JJK_Sukuna = {
		HairColor = Color3.fromRGB(238, 124, 142), HairStyle = "SpikyWild", EyeStyle = "Crimson",
		TorsoColor = Color3.fromRGB(238, 234, 236), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(32, 28, 38),
		BeltColor = Color3.fromRGB(188, 38, 52), Weapon = "Orb", WeaponColor = Color3.fromRGB(245, 56, 82), WeaponNeon = true,
	},
	JJK_Sukuna_Evo = {
		HairColor = Color3.fromRGB(245, 132, 152), HairStyle = "SpikyWild", EyeStyle = "Crimson", Scale = 1.2,
		BackAccessory = "ShadowSpikes", BackColor = Color3.fromRGB(224, 38, 58),
		TorsoColor = Color3.fromRGB(178, 32, 48), ArmColor = Color3.fromRGB(238, 206, 184), LegColor = Color3.fromRGB(28, 24, 32),
		BeltColor = Color3.fromRGB(255, 168, 68), Weapon = "SpiritSword", WeaponColor = Color3.fromRGB(255, 92, 62), WeaponNeon = true,
	},
	JJK_Toji_Craft = {
		HairColor = Color3.fromRGB(26, 28, 36), HairStyle = "SweptBang", EyeStyle = "Scar", Scale = 1.15,
		BackAccessory = "WhiteScarf", BackColor = Color3.fromRGB(142, 118, 168),
		TorsoColor = Color3.fromRGB(36, 38, 46), ArmColor = COLOR_SKIN, LegColor = Color3.fromRGB(218, 220, 228),
		BeltColor = Color3.fromRGB(168, 224, 255), Weapon = "Spear", WeaponColor = Color3.fromRGB(186, 232, 255), WeaponNeon = true,
	},
}

local function weldPartToRoot(part: BasePart, root: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = part
end

local function addWeldedPart(
	parentInstance: Instance,
	root: BasePart,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = createPart({
		Name = name,
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material,
		Anchored = false,
		CanCollide = false,
		CastShadow = false,
		Shape = shape,
		Parent = parentInstance,
	})
	weldPartToRoot(p, root)
	return p
end

local function addFaceDetails(model: Model, headPart: BasePart, headCenter: CFrame, scale: number, eyeStyle: string)
	if eyeStyle == "Blindfold" then
		return
	end

	local faceFolder = Instance.new("Folder")
	faceFolder.Name = "FaceDetails"
	faceFolder.Parent = model

	local zFront = -0.71 * scale
	local eyeColor = Color3.fromRGB(20, 22, 30)
	local eyeMat = Enum.Material.SmoothPlastic
	if eyeStyle == "Crimson" then
		eyeColor = Color3.fromRGB(248, 52, 72)
		eyeMat = Enum.Material.Neon
	elseif eyeStyle == "Cyan" then
		eyeColor = Color3.fromRGB(72, 218, 255)
		eyeMat = Enum.Material.Neon
	elseif eyeStyle == "Gold" then
		eyeColor = Color3.fromRGB(255, 212, 56)
		eyeMat = Enum.Material.Neon
	elseif eyeStyle == "Purple" then
		eyeColor = Color3.fromRGB(186, 82, 255)
		eyeMat = Enum.Material.Neon
	end

	-- Crisp anime eyes + brows on -Z face welded to Head
	for _, side in ipairs({ -1, 1 }) do
		addWeldedPart(
			faceFolder,
			headPart,
			if side < 0 then "LeftEye" else "RightEye",
			Vector3.new(0.24, 0.18, 0.04) * scale,
			headCenter * CFrame.new(side * 0.28 * scale, 0.05 * scale, zFront),
			eyeColor,
			eyeMat
		)
		addWeldedPart(
			faceFolder,
			headPart,
			if side < 0 then "LeftBrow" else "RightBrow",
			Vector3.new(0.30, 0.07, 0.04) * scale,
			headCenter * CFrame.new(side * 0.28 * scale, 0.21 * scale, zFront) * CFrame.Angles(0, 0, math.rad(side * -12)),
			Color3.fromRGB(24, 26, 34)
		)
	end

	if eyeStyle == "Dots" then
		for row = 0, 2 do
			for _, side in ipairs({ -1, 1 }) do
				addWeldedPart(
					faceFolder,
					headPart,
					string.format("ForeheadDot_%d_%d", row, side),
					Vector3.new(0.08, 0.08, 0.04) * scale,
					headCenter * CFrame.new(side * 0.14 * scale, (0.30 + row * 0.13) * scale, zFront),
					Color3.fromRGB(128, 64, 42)
				)
			end
		end
	elseif eyeStyle == "ThirdEye" then
		addWeldedPart(
			faceFolder,
			headPart,
			"ThirdEye",
			Vector3.new(0.14, 0.24, 0.04) * scale,
			headCenter * CFrame.new(0, 0.36 * scale, zFront),
			Color3.fromRGB(36, 36, 44)
		)
	elseif eyeStyle == "Scar" then
		addWeldedPart(
			faceFolder,
			headPart,
			"EyeScar",
			Vector3.new(0.06, 0.42, 0.04) * scale,
			headCenter * CFrame.new(-0.28 * scale, 0.04 * scale, zFront - 0.01 * scale) * CFrame.Angles(0, 0, math.rad(12)),
			Color3.fromRGB(178, 48, 56)
		)
	end
end

local function addHairAndHeadgear(model: Model, headPart: BasePart, headCenter: CFrame, scale: number, style: UnitVisualStyle)
	local hairColor = style.HairColor
	local hairMat = if style.HairNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local hairStyle = style.HairStyle

	-- Required HairOrCrown base part welded to Head
	local crownSize = if hairStyle == "Bald" then Vector3.new(0.2, 0.1, 0.2) else Vector3.new(1.52, 0.52, 1.52)
	local crownPos = if hairStyle == "Bald" then Vector3.new(0, 0.68 * scale, 0) else Vector3.new(0, 0.68 * scale, 0.05 * scale)
	local crownColor = if hairStyle == "Bald" then (style.SkinColor or COLOR_SKIN) else hairColor
	addWeldedPart(model, headPart, "HairOrCrown", crownSize * scale, headCenter * CFrame.new(crownPos), crownColor, hairMat)

	if hairStyle == "SpikyGoku" or hairStyle == "SpikyWild" then
		local spikes = {
			{ Offset = Vector3.new(-0.72, 0.55, 0.05), Size = Vector3.new(0.95, 0.45, 0.72), Rot = Vector3.new(0, 0, 28) },
			{ Offset = Vector3.new(0.76, 0.45, 0.05), Size = Vector3.new(0.95, 0.45, 0.72), Rot = Vector3.new(0, 0, -24) },
			{ Offset = Vector3.new(-0.42, 0.92, 0.12), Size = Vector3.new(0.68, 0.78, 0.68), Rot = Vector3.new(-10, 0, 20) },
			{ Offset = Vector3.new(0.42, 0.96, 0.12), Size = Vector3.new(0.68, 0.85, 0.68), Rot = Vector3.new(-10, 0, -18) },
			{ Offset = Vector3.new(0.0, 1.05, 0.18), Size = Vector3.new(0.64, 0.95, 0.66), Rot = Vector3.new(-15, 0, 0) },
			{ Offset = Vector3.new(0, 0.25, 0.72), Size = Vector3.new(1.36, 0.95, 0.35), Rot = Vector3.new(0, 0, 0) },
		}
		for i, sp in ipairs(spikes) do
			addWeldedPart(
				model,
				headPart,
				"HairSpike_" .. tostring(i),
				sp.Size * scale,
				headCenter * CFrame.new(sp.Offset * scale) * CFrame.Angles(math.rad(sp.Rot.X), math.rad(sp.Rot.Y), math.rad(sp.Rot.Z)),
				hairColor,
				hairMat
			)
		end
	elseif hairStyle == "TallVegeta" or hairStyle == "StarSpiky" then
		local tallSpikes = {
			{ Offset = Vector3.new(0, 1.15, 0.08), Size = Vector3.new(0.85, 1.15, 0.85), Rot = Vector3.new(-8, 0, 0) },
			{ Offset = Vector3.new(-0.46, 0.96, 0.08), Size = Vector3.new(0.55, 0.9, 0.65), Rot = Vector3.new(0, 0, 22) },
			{ Offset = Vector3.new(0.46, 0.96, 0.08), Size = Vector3.new(0.55, 0.9, 0.65), Rot = Vector3.new(0, 0, -22) },
			{ Offset = Vector3.new(0, 0.30, 0.70), Size = Vector3.new(1.34, 0.9, 0.35), Rot = Vector3.new(0, 0, 0) },
		}
		for i, sp in ipairs(tallSpikes) do
			addWeldedPart(
				model,
				headPart,
				"TallSpike_" .. tostring(i),
				sp.Size * scale,
				headCenter * CFrame.new(sp.Offset * scale) * CFrame.Angles(math.rad(sp.Rot.X), math.rad(sp.Rot.Y), math.rad(sp.Rot.Z)),
				hairColor,
				hairMat
			)
		end
	elseif hairStyle == "SweptBang" or hairStyle == "Bob" or hairStyle == "WavyLong" then
		addWeldedPart(model, headPart, "HairBack", Vector3.new(1.48, if hairStyle == "WavyLong" then 1.85 else 1.2, 0.42) * scale, headCenter * CFrame.new(0, if hairStyle == "WavyLong" then -0.25 * scale else 0.1 * scale, 0.66 * scale), hairColor, hairMat)
		addWeldedPart(model, headPart, "HairBangL", Vector3.new(0.55, 0.55, 0.25) * scale, headCenter * CFrame.new(-0.42 * scale, 0.42 * scale, -0.68 * scale) * CFrame.Angles(0, 0, math.rad(16)), hairColor, hairMat)
		addWeldedPart(model, headPart, "HairBangR", Vector3.new(0.55, 0.55, 0.25) * scale, headCenter * CFrame.new(0.42 * scale, 0.42 * scale, -0.68 * scale) * CFrame.Angles(0, 0, math.rad(-16)), hairColor, hairMat)
	elseif hairStyle == "ShortCut" then
		addWeldedPart(model, headPart, "HairBackShort", Vector3.new(1.44, 0.9, 0.35) * scale, headCenter * CFrame.new(0, 0.2 * scale, 0.68 * scale), hairColor, hairMat)
	end

	-- Signature Headgear welded to Head
	local hg = style.Headgear
	if hg == "StrawHat" then
		addWeldedPart(model, headPart, "StrawBrim", Vector3.new(0.14, 2.55, 2.55) * scale, headCenter * CFrame.new(0, 0.56 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(245, 212, 82), nil, Enum.PartType.Cylinder)
		addWeldedPart(model, headPart, "StrawBand", Vector3.new(0.24, 1.56, 1.56) * scale, headCenter * CFrame.new(0, 0.72 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(218, 42, 52), nil, Enum.PartType.Cylinder)
		addWeldedPart(model, headPart, "StrawDome", Vector3.new(0.52, 1.48, 1.48) * scale, headCenter * CFrame.new(0, 0.98 * scale, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(245, 212, 82), nil, Enum.PartType.Cylinder)
	elseif hg == "LawHat" then
		addWeldedPart(model, headPart, "LawHatDome", Vector3.new(1.64, 0.95, 1.64) * scale, headCenter * CFrame.new(0, 0.72 * scale, 0), Color3.fromRGB(242, 244, 250))
		addWeldedPart(model, headPart, "LawHatRim", Vector3.new(1.74, 0.32, 1.74) * scale, headCenter * CFrame.new(0, 0.42 * scale, 0), Color3.fromRGB(32, 34, 42))
	elseif hg == "ChopperHat" then
		addWeldedPart(model, headPart, "ChopperHatBody", Vector3.new(1.62, 1.1, 1.62) * scale, headCenter * CFrame.new(0, 0.8 * scale, 0), Color3.fromRGB(238, 124, 166))
		addWeldedPart(model, headPart, "ChopperBrim", Vector3.new(1.9, 0.24, 1.9) * scale, headCenter * CFrame.new(0, 0.48 * scale, 0), Color3.fromRGB(110, 198, 255))
		for _, side in ipairs({ -1, 1 }) do
			addWeldedPart(model, headPart, "Antler_" .. tostring(side), Vector3.new(0.75, 0.22, 0.22) * scale, headCenter * CFrame.new(side * 1.05 * scale, 0.48 * scale, 0) * CFrame.Angles(0, 0, math.rad(side * 25)), Color3.fromRGB(112, 74, 46))
		end
	elseif hg == "Turban" then
		addWeldedPart(model, headPart, "NamekTurban", Vector3.new(1.68, 0.72, 1.68) * scale, headCenter * CFrame.new(0, 0.65 * scale, 0), Color3.fromRGB(242, 244, 250))
		for _, side in ipairs({ -1, 1 }) do
			addWeldedPart(model, headPart, "Antenna_" .. tostring(side), Vector3.new(0.14, 0.55, 0.14) * scale, headCenter * CFrame.new(side * 0.32 * scale, 0.45 * scale, -0.78 * scale) * CFrame.Angles(math.rad(-28), 0, math.rad(side * -14)), Color3.fromRGB(92, 186, 98))
		end
	elseif hg == "Blindfold" then
		addWeldedPart(model, headPart, "GojoBlindfold", Vector3.new(1.48, 0.44, 1.48) * scale, headCenter * CFrame.new(0, 0.1 * scale, 0), Color3.fromRGB(20, 22, 28))
	elseif hg == "Glasses" then
		addWeldedPart(model, headPart, "ShadeL", Vector3.new(0.45, 0.24, 0.08) * scale, headCenter * CFrame.new(-0.32 * scale, 0.08 * scale, -0.73 * scale), Color3.fromRGB(48, 138, 122))
		addWeldedPart(model, headPart, "ShadeR", Vector3.new(0.45, 0.24, 0.08) * scale, headCenter * CFrame.new(0.32 * scale, 0.08 * scale, -0.73 * scale), Color3.fromRGB(48, 138, 122))
	elseif hg == "PandaEars" then
		for _, side in ipairs({ -1, 1 }) do
			addWeldedPart(model, headPart, "PandaEar_" .. tostring(side), Vector3.new(0.46, 0.46, 0.28) * scale, headCenter * CFrame.new(side * 0.62 * scale, 0.75 * scale, 0), Color3.fromRGB(32, 34, 42))
		end
	elseif hg == "Horns" then
		for _, side in ipairs({ -1, 1 }) do
			addWeldedPart(model, headPart, "Horn_" .. tostring(side), Vector3.new(0.28, 1.1, 0.28) * scale, headCenter * CFrame.new(side * 0.68 * scale, 0.85 * scale, -0.1 * scale) * CFrame.Angles(math.rad(15), 0, math.rad(side * -28)), Color3.fromRGB(238, 228, 198))
		end
	elseif hg == "PirateHat" then
		addWeldedPart(model, headPart, "BicorneBase", Vector3.new(2.2, 0.85, 1.45) * scale, headCenter * CFrame.new(0, 0.75 * scale, 0), Color3.fromRGB(26, 28, 36))
		addWeldedPart(model, headPart, "BicorneGold", Vector3.new(2.26, 0.16, 0.2) * scale, headCenter * CFrame.new(0, 0.95 * scale, -0.68 * scale), Color3.fromRGB(255, 206, 72))
	elseif hg == "Bandana" then
		addWeldedPart(model, headPart, "ZoroBandana", Vector3.new(1.48, 0.45, 1.48) * scale, headCenter * CFrame.new(0, 0.46 * scale, 0), Color3.fromRGB(28, 32, 38))
	end
end

local function addBackAndWeapon(
	model: Model,
	torsoPart: BasePart,
	rightArmPart: BasePart,
	rightLegPart: BasePart,
	torsoCF: CFrame,
	rightArmCF: CFrame,
	rightLegCF: CFrame,
	scale: number,
	style: UnitVisualStyle
)
	local back = style.BackAccessory
	local backColor = style.BackColor or Color3.fromRGB(240, 240, 248)
	if back == "BackSword" then
		addWeldedPart(model, torsoPart, "BackSheath", Vector3.new(0.22, 3.2, 0.26) * scale, torsoCF * CFrame.new(0, 0.2 * scale, 0.66 * scale) * CFrame.Angles(0, 0, math.rad(-35)), backColor)
		addWeldedPart(model, torsoPart, "BackHilt", Vector3.new(0.65, 0.22, 0.28) * scale, torsoCF * CFrame.new(0.75 * scale, 1.25 * scale, 0.66 * scale) * CFrame.Angles(0, 0, math.rad(-35)), Color3.fromRGB(255, 206, 72))
	elseif back == "Cape" then
		addWeldedPart(model, torsoPart, "CapeBody", Vector3.new(2.2, 2.8, 0.2) * scale, torsoCF * CFrame.new(0, -0.2 * scale, 0.66 * scale) * CFrame.Angles(math.rad(8), 0, 0), backColor)
		addWeldedPart(model, torsoPart, "CapeShoulder", Vector3.new(2.7, 0.45, 1.15) * scale, torsoCF * CFrame.new(0, 0.95 * scale, 0.1 * scale), backColor)
	elseif back == "WhiteScarf" then
		addWeldedPart(model, torsoPart, "HagoromoScarf", Vector3.new(2.8, 0.55, 1.65) * scale, torsoCF * CFrame.new(0, 0.85 * scale, 0.35 * scale), backColor, Enum.Material.Neon)
	elseif back == "ShadowSpikes" or back == "RikaCrown" then
		for i = -1, 1 do
			addWeldedPart(model, torsoPart, "AuraSpike_" .. tostring(i + 2), Vector3.new(0.32, 2.2, 0.32) * scale, torsoCF * CFrame.new(i * 0.75 * scale, 0.7 * scale, 0.75 * scale) * CFrame.Angles(math.rad(-14), 0, math.rad(i * -22)), backColor, Enum.Material.Neon)
		end
	end

	local wep = style.Weapon
	if not wep then
		return
	end
	local wepColor = style.WeaponColor or Color3.fromRGB(220, 228, 240)
	local wepMat = if style.WeaponNeon then Enum.Material.Neon else Enum.Material.Metal

	if wep == "SpiritSword" or wep == "Katana" or wep == "Nodachi" or wep == "Saber" or wep == "TripleKatana" then
		local len = if wep == "Nodachi" then 4.2 elseif wep == "SpiritSword" then 3.6 else 3.0
		addWeldedPart(model, rightArmPart, "WeaponBlade", Vector3.new(0.16, 0.24, len) * scale, rightArmCF * CFrame.new(0, -0.85 * scale, -(len * 0.5 + 0.2) * scale), wepColor, wepMat)
		addWeldedPart(model, rightArmPart, "WeaponGuard", Vector3.new(0.45, 0.45, 0.14) * scale, rightArmCF * CFrame.new(0, -0.85 * scale, -0.35 * scale), Color3.fromRGB(255, 204, 62))
		if wep == "TripleKatana" then
			addWeldedPart(model, torsoPart, "HipKatana1", Vector3.new(0.16, 0.18, 2.8) * scale, torsoCF * CFrame.new(-1.05 * scale, -0.6 * scale, 0.1 * scale) * CFrame.Angles(math.rad(-16), 0, 0), wepColor, wepMat)
			addWeldedPart(model, torsoPart, "HipKatana2", Vector3.new(0.16, 0.18, 2.8) * scale, torsoCF * CFrame.new(-1.05 * scale, -0.85 * scale, 0.1 * scale) * CFrame.Angles(math.rad(-22), 0, 0), wepColor, wepMat)
		end
	elseif wep == "Club" then
		addWeldedPart(model, rightArmPart, "KanaboShaft", Vector3.new(0.55, 0.55, 4.4) * scale, rightArmCF * CFrame.new(0, -0.85 * scale, -2.0 * scale), wepColor, wepMat)
	elseif wep == "Staff" then
		addWeldedPart(model, rightArmPart, "ClimaStaff", Vector3.new(0.18, 3.8, 0.18) * scale, rightArmCF * CFrame.new(0, -0.4 * scale, -0.55 * scale), wepColor, wepMat)
	elseif wep == "Hammer" then
		addWeldedPart(model, rightArmPart, "HammerHandle", Vector3.new(0.16, 0.16, 1.8) * scale, rightArmCF * CFrame.new(0, -0.85 * scale, -0.8 * scale), wepColor)
		addWeldedPart(model, rightArmPart, "HammerHead", Vector3.new(0.62, 0.62, 0.95) * scale, rightArmCF * CFrame.new(0, -0.85 * scale, -1.65 * scale), Color3.fromRGB(186, 118, 68))
	elseif wep == "Cleaver" then
		addWeldedPart(model, rightArmPart, "CleaverBlade", Vector3.new(0.14, 0.58, 2.3) * scale, rightArmCF * CFrame.new(0, -0.85 * scale, -1.2 * scale), wepColor)
	elseif wep == "Spear" then
		addWeldedPart(model, rightArmPart, "InvertedSpear", Vector3.new(0.22, 0.45, 2.8) * scale, rightArmCF * CFrame.new(0, -0.85 * scale, -1.3 * scale), wepColor, wepMat)
	elseif wep == "Slingshot" then
		addWeldedPart(model, rightArmPart, "KabutoStaff", Vector3.new(0.18, 3.2, 0.18) * scale, rightArmCF * CFrame.new(0, -0.3 * scale, -0.55 * scale), wepColor)
		addWeldedPart(model, rightArmPart, "KabutoFork", Vector3.new(0.85, 0.75, 0.2) * scale, rightArmCF * CFrame.new(0, 1.35 * scale, -0.55 * scale), wepColor)
	elseif wep == "Orb" then
		addWeldedPart(model, rightArmPart, "EnergyOrb", Vector3.new(0.85, 0.85, 0.85) * scale, rightArmCF * CFrame.new(0, -1.25 * scale, -0.35 * scale), wepColor, Enum.Material.Neon, Enum.PartType.Ball)
	elseif wep == "IfritFlame" then
		addWeldedPart(model, rightLegPart, "IfritGlow", Vector3.new(1.15, 1.4, 1.15) * scale, rightLegCF * CFrame.new(0, -0.3 * scale, 0), wepColor, Enum.Material.Neon)
	end
end

local function buildBlockyUnitRig(unitDef: Types.UnitDefinition, parent: Instance): Model
	local style: UnitVisualStyle = UNIT_STYLES[unitDef.Id] or {
		HairColor = unitDef.AccentColor,
		HairStyle = "SpikyGoku",
		HairNeon = unitDef.IsEvolvedForm or unitDef.Rarity == "Craft",
		EyeStyle = "Fierce",
	}

	local scale = style.Scale or (if unitDef.Rarity == "Secret" or unitDef.Rarity == "Craft" then 1.15 else 1.0)

	local model = Instance.new("Model")
	model.Name = unitDef.Id
	model:SetAttribute("UnitId", unitDef.Id)
	model:SetAttribute("Rarity", unitDef.Rarity)
	model:SetAttribute("WorldId", unitDef.WorldId)
	model:SetAttribute("IsEvolvedForm", unitDef.IsEvolvedForm)

	local rootCF = CFrame.new(0, 3 * scale, 0)
	local root = createPart({
		Name = "HumanoidRootPart",
		Size = Vector3.new(2, 2, 1) * scale,
		CFrame = rootCF,
		Color = unitDef.PrimaryColor,
		Transparency = 1,
		Anchored = true,
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	local torsoCF = CFrame.new(0, 3 * scale, 0)
	local torso = addWeldedPart(model, root, "Torso", Vector3.new(2, 2, 1) * scale, torsoCF, style.TorsoColor or unitDef.PrimaryColor)

	-- Belt / Sash detail inside OutfitDetails folder welded to Torso
	local outfitFolder = Instance.new("Folder")
	outfitFolder.Name = "OutfitDetails"
	outfitFolder.Parent = model
	addWeldedPart(outfitFolder, torso, "WaistSash", Vector3.new(2.08, 0.36, 1.08) * scale, CFrame.new(0, 2.22 * scale, 0), style.BeltColor or unitDef.AccentColor)

	local headCF = CFrame.new(0, 4.7 * scale, 0)
	local head = addWeldedPart(model, root, "Head", Vector3.new(1.4, 1.4, 1.4) * scale, headCF, style.SkinColor or COLOR_SKIN)

	local rightArmCF = CFrame.new(1.45 * scale, 3 * scale, 0)
	local rightLegCF = CFrame.new(0.5 * scale, 1.05 * scale, 0)

	local _leftArm = addWeldedPart(model, root, "LeftArm", Vector3.new(0.85, 1.9, 0.85) * scale, CFrame.new(-1.45 * scale, 3 * scale, 0), style.ArmColor or unitDef.AccentColor)
	local rightArm = addWeldedPart(model, root, "RightArm", Vector3.new(0.85, 1.9, 0.85) * scale, rightArmCF, style.ArmColor or unitDef.AccentColor)
	local _leftLeg = addWeldedPart(model, root, "LeftLeg", Vector3.new(0.9, 1.9, 0.9) * scale, CFrame.new(-0.5 * scale, 1.05 * scale, 0), style.LegColor or Color3.fromRGB(36, 40, 52))
	local rightLeg = addWeldedPart(model, root, "RightLeg", Vector3.new(0.9, 1.9, 0.9) * scale, rightLegCF, style.LegColor or Color3.fromRGB(36, 40, 52))

	addFaceDetails(model, head, headCF, scale, style.EyeStyle or "Fierce")
	addHairAndHeadgear(model, head, headCF, scale, style)
	addBackAndWeapon(model, torso, rightArm, rightLeg, torsoCF, rightArmCF, rightLegCF, scale, style)

	local headAttach = Instance.new("Attachment")
	headAttach.Name = "AuraAttachment"
	headAttach.Position = Vector3.new(0, 1.2 * scale, 0)
	headAttach.Parent = head

	model.PrimaryPart = root
	model.Parent = parent
	return model
end

local function buildAssetsIfMissing()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		local folder = Instance.new("Folder")
		folder.Name = "Assets"
		folder.Parent = ReplicatedStorage
		assets = folder
	end
	local realAssets = assets :: Instance

	local unitModels = realAssets:FindFirstChild("UnitModels")
	if not unitModels then
		local folder = Instance.new("Folder")
		folder.Name = "UnitModels"
		folder.Parent = realAssets
		unitModels = folder
	end
	local realUnitModels = unitModels :: Instance

	for unitId, unitDef in pairs(GameConfig.Units) do
		if not realUnitModels:FindFirstChild(unitId) then
			buildBlockyUnitRig(unitDef, realUnitModels)
		end
	end
end

-- ============================================================================
-- LIFECYCLE EXPORTS
-- ============================================================================
function MockWorldBuilder.BuildIfMissing()
	if isBuilt then
		return
	end
	isBuilt = true

	if Workspace:GetAttribute("WorldLayoutVersion") ~= WORLD_LAYOUT_VERSION then
		for _, folderName in ipairs({ "Lobby", "DungeonArenas" }) do
			local oldFolder = Workspace:FindFirstChild(folderName)
			if oldFolder then
				oldFolder:Destroy()
			end
		end
		Workspace:SetAttribute("WorldLayoutVersion", WORLD_LAYOUT_VERSION)
	end

	-- Always ensure deprecated open-world/mining/enemy folders are purged
	for _, removedName in ipairs({ "DragonBall", "OnePiece", "JujutsuKaisen", "MiningZone", "Enemies", "Mobs", "Bosses", "ClientEnemyVisuals" }) do
		local stale = Workspace:FindFirstChild(removedName)
		if stale then
			stale:Destroy()
		end
	end

	-- Remove any legacy EnemyModels container in ReplicatedStorage.Assets until rebuilt
	local existingAssets = ReplicatedStorage:FindFirstChild("Assets")
	if existingAssets then
		local oldEnemyModels = existingAssets:FindFirstChild("EnemyModels")
		if oldEnemyModels then
			oldEnemyModels:Destroy()
		end
	end

	-- Remove Studio template Baseplate & root SpawnLocation so players spawn cleanly on South Main Road
	local templateBaseplate = Workspace:FindFirstChild("Baseplate")
	if templateBaseplate and templateBaseplate:IsA("BasePart") then
		templateBaseplate:Destroy()
	end
	local templateSpawn = Workspace:FindFirstChild("SpawnLocation")
	if templateSpawn and templateSpawn:IsA("SpawnLocation") then
		templateSpawn:Destroy()
	end

	setupDarkFantasyLighting()
	LobbyHubBuilder.BuildIfMissing(Workspace)
	buildDungeonArenasIfMissing()
	buildAssetsIfMissing()
end

function MockWorldBuilder.Init(_services: any)
	MockWorldBuilder.BuildIfMissing()
end

function MockWorldBuilder.Start()
	MockWorldBuilder.BuildIfMissing()
end

return MockWorldBuilder
