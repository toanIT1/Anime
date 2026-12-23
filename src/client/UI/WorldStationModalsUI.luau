--!strict

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)
local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)

local UITheme = require(script.Parent.UITheme)
local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local LivingUIMotion = require(script.Parent.LivingUIMotion)
local UIComponents = require(script.Parent.UIComponents)
local PortraitAndIconRenderer = require(script.Parent.PortraitAndIconRenderer)

type StationType =
	"Banner"
	| "SoulTower"
	| "Evolution"
	| "PotentialTransfer"
	| "Craft"
	| "Forge"
	| "Mine"
	| "Tower"
	| "Leaderboards"

local STATION_TABS: { { Id: StationType, Title: string } } = {
	{ Id = "Banner", Title = "BANNER" },
	{ Id = "SoulTower", Title = "SOUL TOWER" },
	{ Id = "Evolution", Title = "EVOLUTION ALTAR" },
	{ Id = "PotentialTransfer", Title = "POTENTIAL TRANSFER" },
	{ Id = "Craft", Title = "CRAFT ALTAR" },
	{ Id = "Forge", Title = "BLACKSMITH FORGE" },
	{ Id = "Mine", Title = "CRYSTAL MINE (IDLE & 3D)" },
	{ Id = "Tower", Title = "INFINITE TOWER" },
	{ Id = "Leaderboards", Title = "GLOBAL LEADERBOARDS" },
}

local AUTO_FILTER_RARITIES: { Types.Rarity } = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }
local FORGE_SLOTS: { Types.EquipmentSlot } = { "Weapon", "Necklace" }

local TIER_VISUALS: { [number]: { Color: Color3, Bg: Color3, Tag: string } } = {
	[1] = { Color = Color3.fromHex("#38BDF8"), Bg = Color3.fromHex("#091926"), Tag = "TIER 1" },
	[2] = { Color = Color3.fromHex("#C084FC"), Bg = Color3.fromHex("#180C29"), Tag = "TIER 2" },
	[3] = { Color = Color3.fromHex("#FBBF24"), Bg = Color3.fromHex("#211607"), Tag = "TIER 3" },
}

local SLOT_ART_KEYS: { [string]: string } = {
	Weapon = "Equip_Weapon",
	Necklace = "Equip_Necklace",
}

local SLOT_STAT_TAGS: { [string]: string } = {
	Weapon = "DMG",
	Necklace = "HP",
}

local RARITY_ORDER: { [string]: number } = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythical = 6,
	Secret = 7,
	Craft = 8,
}

type ForgeTabId = "Forge" | "Enhance" | "Salvage"
type BannerTabMode = "Global" | "Selection"

type StationThemeSpec = {
	PaletteKey: string | ColorSequence,
	FlameTint: Color3,
	Speed: number,
	GlowColor: Color3,
	AccentLight: Color3,
	AccentDark: Color3,
}

local BANNER_THEMES: { [BannerTabMode]: StationThemeSpec } = {
	Global = {
		PaletteKey = "SummonGlobal",
		FlameTint = Color3.fromHex("#5CE1FF"),
		Speed = LivingUIMotion.PaletteSpeeds.SummonGlobal,
		GlowColor = Color3.fromHex("#73D0F9"),
		AccentLight = Color3.fromHex("#73D0F9"),
		AccentDark = Color3.fromHex("#6192EE"),
	},
	Selection = {
		PaletteKey = "SummonSelection",
		FlameTint = Color3.fromHex("#EA5ABC"),
		Speed = LivingUIMotion.PaletteSpeeds.SummonSelection,
		GlowColor = Color3.fromHex("#EA5ABC"),
		AccentLight = Color3.fromHex("#E19CD2"),
		AccentDark = Color3.fromHex("#EA5ABC"),
	},
}

local STATION_THEMES: { [StationType]: StationThemeSpec } = {
	Banner = BANNER_THEMES.Global,
	SoulTower = {
		PaletteKey = "FrostCyan",
		FlameTint = Color3.fromHex("#5CE1FF"),
		Speed = LivingUIMotion.PaletteSpeeds.FrostCyan,
		GlowColor = Color3.fromHex("#5CE1FF"),
		AccentLight = Color3.fromHex("#5CE1FF"),
		AccentDark = Color3.fromHex("#0E6BFF"),
	},
	Tower = {
		PaletteKey = "FrostCyan",
		FlameTint = Color3.fromHex("#5CE1FF"),
		Speed = LivingUIMotion.PaletteSpeeds.FrostCyan,
		GlowColor = Color3.fromHex("#5CE1FF"),
		AccentLight = Color3.fromHex("#5CE1FF"),
		AccentDark = Color3.fromHex("#0E6BFF"),
	},
	Evolution = {
		PaletteKey = "VioletOrbit",
		FlameTint = Color3.fromHex("#C084FC"),
		Speed = LivingUIMotion.PaletteSpeeds.VioletOrbit,
		GlowColor = Color3.fromHex("#C49BDF"),
		AccentLight = Color3.fromHex("#C49BDF"),
		AccentDark = Color3.fromHex("#521982"),
	},
	PotentialTransfer = {
		PaletteKey = "VioletOrbit",
		FlameTint = Color3.fromHex("#C084FC"),
		Speed = LivingUIMotion.PaletteSpeeds.VioletOrbit,
		GlowColor = Color3.fromHex("#C49BDF"),
		AccentLight = Color3.fromHex("#C49BDF"),
		AccentDark = Color3.fromHex("#521982"),
	},
	Forge = {
		PaletteKey = "UnitsFireGold",
		FlameTint = Color3.fromHex("#FF9B26"),
		Speed = LivingUIMotion.PaletteSpeeds.UnitsFireGold,
		GlowColor = Color3.fromHex("#F4FF3E"),
		AccentLight = Color3.fromHex("#F4FF3E"),
		AccentDark = Color3.fromHex("#BF000F"),
	},
	Mine = {
		PaletteKey = "EmeraldForge",
		FlameTint = Color3.fromHex("#4ADE80"),
		Speed = LivingUIMotion.PaletteSpeeds.EmeraldForge,
		GlowColor = Color3.fromHex("#4ADE80"),
		AccentLight = Color3.fromHex("#4ADE80"),
		AccentDark = Color3.fromHex("#15803D"),
	},
	Craft = {
		PaletteKey = "IridescentSlot",
		FlameTint = Color3.fromHex("#5CE1FF"),
		Speed = LivingUIMotion.PaletteSpeeds.IridescentSlot,
		GlowColor = Color3.fromHex("#5CE1FF"),
		AccentLight = Color3.fromHex("#338A7A"),
		AccentDark = Color3.fromHex("#3B1177"),
	},
	Leaderboards = {
		PaletteKey = "AnniversaryGold",
		FlameTint = Color3.fromHex("#FFD45A"),
		Speed = LivingUIMotion.PaletteSpeeds.AnniversaryGold,
		GlowColor = Color3.fromHex("#FAC14D"),
		AccentLight = Color3.fromHex("#FAC14D"),
		AccentDark = Color3.fromHex("#B45309"),
	},
}

local SECRET_UNIT_IDS: { string } = { "DB_Broly", "OP_Kaido", "JJK_Sukuna" }
local SECRET_CRIMSON_STROKE = Color3.fromHex("#DC2626")
local SECRET_VIGNETTE_TOP = Color3.fromHex("#450A0A")
local SECRET_VIGNETTE_BOT = Color3.fromHex("#160406")

local RARITY_DROP_PCT: { [string]: number } = {}
do
	local totalW = 0
	for _, entry in ipairs(GameConfig.Gacha.RarityWeights) do
		totalW += entry.Weight
	end
	if totalW > 0 then
		for _, entry in ipairs(GameConfig.Gacha.RarityWeights) do
			RARITY_DROP_PCT[entry.Rarity] = (entry.Weight / totalW) * 100
		end
	end
end

local WorldStationModalsUI = {}

local isInitialized = false
local isStarted = false
local controllersRef: any = nil
local modalShell: UIComponents.ModalShellHandle? = nil
local currentStation: StationType = "Banner"
local stationContainers: { [StationType]: Frame } = {}
local lastStationFingerprints: { [StationType]: string } = {}
local lastScanlineKey = ""

-- Cached dynamic data
local cachedBannerState: any = nil
local bannerSyncClock = 0
local bannerSyncInFlight = false
local bannerTimerAccum = 0
local bannerHeartbeatConn: RBXScriptConnection? = nil
local bannerCountdownLabel: TextLabel? = nil
local bannerTimerFill: Frame? = nil
local bannerBusy = false
local bannerHeroKey = ""
local selectedBannerTab: BannerTabMode = "Global"
local skipSummonAnimation = false
local bannerOverlayMode: ("None" | "Rates" | "Settings") = "None"
local BANNER_TABS_HEIGHT = 56
local BANNER_HERO_TOP = 64
local BANNER_BOTTOM_HEIGHT = 56

local selectedEvoUnitGUID: string? = nil
local selectedTransferSourceGUID: string? = nil
local selectedTransferTargetGUID: string? = nil
local selectedCraftMode: "Craft" | "Secret" = "Craft"
local selectedCraftSeries: string = "DragonBall"
local selectedSecretId: string = "DB_Broly"
local craftSearchQuery: string = ""
local selectedCraftFodders: { [string]: boolean } = {}

local selectedForgeTab: ForgeTabId = "Forge"
local selectedForgeCatalogFilter: "All" | Types.EquipmentSlot = "All"
local selectedForgeSlot: Types.EquipmentSlot = "Weapon"
local selectedForgeTier: number = 1
local forgeUpdateWorkpiece: ((slot: Types.EquipmentSlot, tier: number) -> ())? = nil
local forgeTriggerStrike: (() -> ())? = nil
local forgeFullscreenRoot: Frame? = nil
local forgeContentHost: Frame? = nil
local forgeCoinLabel: TextLabel? = nil
local forgeGemLabel: TextLabel? = nil
local forgeLvBadgeLabel: TextLabel? = nil
local forgeTabBtns: { [ForgeTabId]: UIComponents.GlossyButtonHandle } = {}
local forgeFullscreenOpen = false
local selectedEnhanceSlotFilter: "All" | Types.EquipmentSlot = "All"
local selectedEnhanceEquipGUID: string? = nil
local selectedHammerId: ("IronHammer" | "MasterHammer")? = nil
local selectedSalvageEquips: { [string]: boolean } = {}
local lastEnhanceBanner: { Outcome: string, Message: string, Time: number }? = nil

local selectedMineZone: number = 1
local cachedMineState: any = nil

local selectedCheckpoint: number = 1
local cachedLeaderboards: any = nil

local currentCutsceneFrame: Frame? = nil

-- Active Tower Gameplay Overlays (Placement Tray, Event Modal, Reward Chest)
local towerPlacementTray: Frame? = nil
local towerEventOverlay: TextButton? = nil
local towerChestOverlay: TextButton? = nil
local lastRenderedTowerPhaseKey = ""

-- Forward declare
local refreshStationContent: (station: StationType, force: boolean?) -> ()

-- ============================================================================
-- HELPERS
-- ============================================================================
local function clearChildren(container: Instance)
	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function makeLabel(
	parent: Instance,
	text: string,
	size: UDim2,
	pos: UDim2,
	textSize: number,
	color: Color3?,
	alignX: Enum.TextXAlignment?,
	font: Enum.Font?,
	strokeThick: number?,
	zIndex: number?
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size = size
	lbl.Position = pos
	lbl.BackgroundTransparency = 1
	lbl.Font = font or UITheme.Fonts.Primary
	lbl.Text = text
	lbl.TextSize = textSize
	lbl.TextColor3 = color or AnimeTheme.Colors.TextPrimary
	lbl.TextXAlignment = alignX or Enum.TextXAlignment.Left
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.ZIndex = zIndex or 56
	lbl.Parent = parent
	AnimeTheme.ApplyTextConstraint(lbl, math.max(7, math.floor(textSize * 0.65)), textSize)
	UIComponents.ApplyTextStroke(lbl, strokeThick or UITheme.Stroke.SmallThickness)
	return lbl
end

type CardVisualOpts = {
	IsRainbow: boolean?,
	IsSecret: boolean?,
	Iridescent: boolean?,
	RotatingPalette: string?,
	PhaseDeg: number?,
	EnableHoverSnap: boolean?,
	ZIndex: number?,
	SpotlightAlpha: number?,
}

local function makeCardFrame(
	parent: Instance,
	name: string,
	size: UDim2,
	pos: UDim2,
	bgColor: Color3?,
	strokeColor: Color3?,
	opts: CardVisualOpts?
): Frame
	local z = if opts and opts.ZIndex then opts.ZIndex else 54
	local isSecret = opts ~= nil and opts.IsSecret == true
	local isRainbow = (not isSecret) and opts ~= nil and opts.IsRainbow == true
	local rotPaletteKey = if (not isSecret) and (not isRainbow) and opts then opts.RotatingPalette else nil
	local isIridescent = (not isSecret) and (not isRainbow) and (rotPaletteKey == nil) and opts ~= nil and opts.Iridescent == true
	local accent = if isSecret then SECRET_CRIMSON_STROKE else (strokeColor or AnimeTheme.Colors.Divider)
	local isVivid = isSecret
		or isRainbow
		or isIridescent
		or (rotPaletteKey ~= nil)
		or (strokeColor ~= nil and strokeColor ~= AnimeTheme.Colors.Divider and strokeColor ~= UITheme.Colors.RecessedBorder and strokeColor ~= AnimeTheme.Colors.MutedBorder)

	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = if isSecret then SECRET_VIGNETTE_BOT else Color3.fromHex("#0B0D12")
	f.BackgroundTransparency = if isSecret then 0.04 else 0.05
	f.BorderSizePixel = 0
	f.ClipsDescendants = true
	f.ZIndex = z
	f.Parent = parent

	AnimeTheme.AddCorner(f, UDim.new(0, 10))

	local bgGrad = Instance.new("UIGradient")
	bgGrad.Name = "CardBgGradient"
	bgGrad.Rotation = 90
	if isSecret then
		bgGrad.Color = ColorSequence.new(SECRET_VIGNETTE_TOP, SECRET_VIGNETTE_BOT)
	else
		local topTone = if bgColor and bgColor ~= AnimeTheme.Colors.CardBg
			then bgColor:Lerp(Color3.fromHex("#0B0D12"), 0.55)
			elseif isVivid then accent:Lerp(Color3.fromHex("#11131C"), 0.88)
			else Color3.fromHex("#11131A")
		bgGrad.Color = ColorSequence.new(topTone, Color3.fromHex("#06070B"))
	end
	bgGrad.Parent = f

	if isVivid then
		local peakAlpha = if opts and opts.SpotlightAlpha then opts.SpotlightAlpha elseif isSecret then 0.76 else 0.82
		local spot = Instance.new("Frame")
		spot.Name = "RadialSpotlight"
		spot.Position = UDim2.fromScale(0, 0)
		spot.Size = UDim2.fromScale(1, 1)
		spot.BackgroundColor3 = accent
		spot.BackgroundTransparency = 0
		spot.BorderSizePixel = 0
		spot.Active = false
		spot.ZIndex = z
		spot.Parent = f
		AnimeTheme.AddCorner(spot, UDim.new(0, 10))
		local spotGrad = Instance.new("UIGradient")
		spotGrad.Rotation = 90
		spotGrad.Color = ColorSequence.new(accent:Lerp(Color3.new(1, 1, 1), if isSecret then 0.14 else 0.25), accent)
		spotGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.00, peakAlpha),
			NumberSequenceKeypoint.new(0.45, math.clamp(peakAlpha + 0.12, 0, 1)),
			NumberSequenceKeypoint.new(1.00, 1.00),
		})
		spotGrad.Parent = spot
	end

	local stroke = Instance.new("UIStroke")
	stroke.Name = "CardStroke"
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Thickness = if rotPaletteKey then 2.0 else 1.5
	stroke.Transparency = if isVivid then 0.04 else 0.32
	stroke.Parent = f

	if isSecret then
		-- Locked ominous static Blood-Crimson (never rainbow, never rotating)
		stroke.Color = SECRET_CRIMSON_STROKE
	elseif isRainbow then
		stroke.Color = Color3.new(1, 1, 1)
		local rGrad = Instance.new("UIGradient")
		rGrad.Name = "MythicStrokeGrad"
		rGrad.Rotation = 45
		rGrad.Parent = stroke
		LivingUIMotion.AttachMythicRainbow(rGrad, 54, ((opts and opts.PhaseDeg) or 0) + 115)
	elseif rotPaletteKey then
		stroke.Color = Color3.new(1, 1, 1)
		local seq = (LivingUIMotion.Palettes :: any)[rotPaletteKey]
		local spd = (LivingUIMotion.PaletteSpeeds :: any)[rotPaletteKey] or 54
		if typeof(seq) == "ColorSequence" then
			LivingUIMotion.AttachRotatingGradient(stroke, seq, spd, (opts and opts.PhaseDeg) or 0)
		end
	elseif isIridescent then
		stroke.Color = Color3.new(1, 1, 1)
		LivingUIMotion.AttachRotatingGradient(stroke, LivingUIMotion.Palettes.IridescentSlot, 50, (opts and opts.PhaseDeg) or 0)
	else
		stroke.Color = Color3.new(1, 1, 1)
		local sGrad = Instance.new("UIGradient")
		sGrad.Name = "StrokeGradient"
		sGrad.Rotation = 90
		sGrad.Color = ColorSequence.new(accent, accent:Lerp(Color3.fromHex("#181822"), 0.58))
		sGrad.Parent = stroke
	end

	if not opts or opts.EnableHoverSnap ~= false then
		AnimeTheme.AttachCardHoverSnap(f, stroke)
	end

	local sheen = Instance.new("Frame")
	sheen.Name = "TopSheen"
	sheen.Size = UDim2.new(1, -14, 0, 1)
	sheen.Position = UDim2.fromOffset(7, 1)
	sheen.BackgroundColor3 = if isSecret then SECRET_CRIMSON_STROKE else Color3.new(1, 1, 1)
	sheen.BackgroundTransparency = if isSecret then 0.55 else 0.82
	sheen.BorderSizePixel = 0
	sheen.Active = false
	sheen.ZIndex = z + 1
	sheen.Parent = f

	return f
end

local function attachSparkCTA(
	handle: UIComponents.GlossyButtonHandle,
	sparkColor: Color3?,
	isBreathing: boolean?,
	enableSheen: boolean?
): UIComponents.GlossyButtonHandle
	handle.Button.Activated:Connect(function()
		AnimeTheme.EmitSparkBurst(handle.Button, sparkColor)
	end)
	if isBreathing then
		AnimeTheme.AttachBreathingCTA(handle.Button, true)
	end
	if enableSheen == true or (enableSheen == nil and isBreathing == true) then
		local face = (handle.Button:FindFirstChild("Face") or handle.Button) :: GuiObject
		LivingUIMotion.AttachSpecularSheen(face, 3.4, 0.28)
	end
	return handle
end

local function formatPlaytime(sec: number): string
	local hrs = math.floor(sec / 3600)
	local mins = math.floor((sec % 3600) / 60)
	if hrs > 0 then
		return string.format("%dh %dm", hrs, mins)
	end
	return string.format("%dm", mins)
end

local function formatMMSS(sec: number): string
	local s = math.max(0, math.floor(sec + 0.5))
	return string.format("%02d:%02d", math.floor(s / 60), s % 60)
end

local function formatBannerCountdown(sec: number): string
	local s = math.max(0, math.floor(sec + 0.5))
	return string.format("%dm %02ds", math.floor(s / 60), s % 60)
end

local function addVerticalFade(frame: GuiObject, topT: number, botT: number)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new(topT, botT)
	g.Parent = frame
end

local function loopTween(inst: Instance, duration: number, props: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(
		inst,
		TweenInfo.new(duration, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		props
	):Play()
end

local function getEquipDisplayName(eq: Types.EquipmentInstance): string
	local tier = math.clamp(math.floor(eq.Tier or 1), 1, 3)
	local tierCfg = GameConfig.Forge.MaterialTiers[tier]
	if tierCfg and tierCfg.Templates and tierCfg.Templates[eq.Slot] then
		return tierCfg.Templates[eq.Slot].Name
	end
	return string.format("Tier %d %s", tier, eq.Slot)
end

local function findNecklaceEffectName(effectId: string?): string
	if not effectId then
		return "None"
	end
	for _, eff in ipairs(GameConfig.Forge.NecklaceEffects) do
		if eff.Id == effectId then
			return eff.Name
		end
	end
	return effectId
end

local function isRemoteSummonAttempt(): boolean
	local lp = Players.LocalPlayer
	local char = lp and lp.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return true
	end
	return (hrp.Position - GameConfig.Lobby.BannerAltarPosition).Magnitude > 32
end

local function safeInvoke(fnName: string, ...: any): (boolean, any)
	local args = { ... }
	local ok, res = pcall(function()
		local fn = Remotes.GetFunction(fnName)
		return fn:InvokeServer(table.unpack(args))
	end)
	if not ok then
		UIComponents.ShowToast("Connection error: " .. tostring(res), "Error")
		return false, nil
	end
	return true, res
end

local SECRET_CRIMSON_PALETTE = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromHex("#450A0A")),
	ColorSequenceKeypoint.new(0.5, Color3.fromHex("#DC2626")),
	ColorSequenceKeypoint.new(1.0, Color3.fromHex("#7F1D1D")),
})

local function resolveStationTheme(station: StationType): StationThemeSpec
	if station == "Banner" then
		return BANNER_THEMES[selectedBannerTab] or BANNER_THEMES.Global
	elseif station == "Craft" and selectedCraftMode == "Secret" then
		return {
			PaletteKey = SECRET_CRIMSON_PALETTE,
			FlameTint = SECRET_CRIMSON_STROKE,
			Speed = 32,
			GlowColor = SECRET_CRIMSON_STROKE,
			AccentLight = Color3.fromHex("#FCA5A5"),
			AccentDark = Color3.fromHex("#450A0A"),
		}
	end
	return STATION_THEMES[station] or STATION_THEMES.Banner
end

local function applyStationThemeToShell(station: StationType)
	local shell = modalShell
	if not shell then
		return
	end
	local isBanner = station == "Banner"
	shell.RootWrapper.Size = if isBanner then UDim2.new(0.85, 0, 0.80, 0) else UDim2.fromOffset(880, 520)
	shell.ContentArea.Position = if isBanner then UDim2.fromOffset(14, 14) else UDim2.new(0, 22, 0, 56)
	shell.ContentArea.Size = if isBanner then UDim2.new(1, -28, 1, -28) else UDim2.new(1, -44, 1, -78)
	local headerBar = shell.WindowHandle.RibbonHeader
	local blade = if headerBar then headerBar:FindFirstChild("RibbonHeader") else nil
	if blade and blade:IsA("GuiObject") then
		blade.Visible = not isBanner
	end
	local spec = resolveStationTheme(station)
	shell.WindowHandle.SetTheme(spec.PaletteKey, spec.FlameTint, spec.Speed)
end

local function countOwnedCopies(unitId: string): number
	local profile = UIComponents.GetProfile()
	if not profile or not profile.Units then
		return 0
	end
	local count = 0
	for _, u in pairs(profile.Units) do
		if u.UnitId == unitId then
			count += 1
		end
	end
	return count
end

local function buildUnitTooltipSpec(
	owner: GuiObject,
	unitId: string,
	opts: { DropRatePct: number?, FooterOverride: string?, IsMysterySecret: boolean? }?
): UIComponents.HoverTooltipSpec?
	local def = GameConfig.Units[unitId]
	if not def then
		return nil
	end
	local rVis = UITheme.GetRarityVisual(def.Rarity)
	local profile = UIComponents.GetProfile()
	local soulLv = if profile then math.max(1, math.floor(profile.SoulTowerLevel or 1)) else 1
	local lvMult = StatCalculator.GetLevelMultiplier(soulLv, "B")
	local isSecret = def.Rarity == "Secret"
	local seriesInfo = GameConfig.SeriesInfo[def.Series]
	local seriesName = if seriesInfo then seriesInfo.DisplayName else tostring(def.Series)

	local tags: { UIComponents.TooltipTag } = {
		{ Text = seriesName, Color = if seriesInfo then seriesInfo.Color else AnimeTheme.Colors.TextCyan },
		{ Text = def.SkillTarget, Color = AnimeTheme.Colors.TextGold },
	}
	local dropRate = if opts and opts.DropRatePct ~= nil then opts.DropRatePct else RARITY_DROP_PCT[def.Rarity]
	if isSecret then
		table.insert(tags, { Text = "BOSS / EXCHANGE", Color = SECRET_CRIMSON_STROKE })
	elseif dropRate then
		table.insert(tags, { Text = string.format("%.1f%% Rate", dropRate), Color = rVis.TextColor })
	end

	local passivePct = math.floor((def.PassiveValue or 0) * 100 + 0.5)
	local desc = string.format(
		"Ult: %s (%.1fx %s)\nPassive: %s (+%d%% %s)",
		def.SkillName,
		def.SkillMultiplier,
		def.SkillTarget,
		def.PassiveName,
		passivePct,
		def.PassiveType
	)

	local owned = countOwnedCopies(def.Id)
	local legPity = if profile and profile.PityCounters then (profile.PityCounters.Legendary or 0) else 0
	local mythPity = if profile and profile.PityCounters then (profile.PityCounters.Mythical or 0) else 0
	local footer = if opts and opts.FooterOverride
		then opts.FooterOverride
		elseif isSecret then string.format("Owned: %d  |  Tower Boss Chests & Secret Exchange", owned)
		else string.format(
			"Owned: %d  |  Pity: %d/%d Leg • %d/%d Myth",
			owned,
			legPity,
			GameConfig.Gacha.PityThresholds.Legendary,
			mythPity,
			GameConfig.Gacha.PityThresholds.Mythical
		)

	return {
		Owner = owner,
		Title = if opts and opts.IsMysterySecret then ("SECRET ???  •  " .. def.Name) else def.Name,
		Subtitle = string.format("%s  •  Soul Lv.%d Preview", string.upper(def.Rarity), soulLv),
		SubtitleColor = if isSecret then SECRET_CRIMSON_STROKE else rVis.TextColor,
		Description = desc,
		IconKey = if isSecret then "Achieve_Raids" else "Units",
		IconTint = if isSecret then SECRET_CRIMSON_STROKE else rVis.Stroke,
		AccentColor = if isSecret then SECRET_CRIMSON_STROKE else rVis.Stroke,
		Tags = tags,
		Stats = {
			{ Label = "DMG", Value = AnimeTheme.FormatCompact(math.floor(def.BaseDamage * lvMult + 0.5)), Color = AnimeTheme.Colors.StatDMG },
			{ Label = "HP", Value = AnimeTheme.FormatCompact(math.floor(def.BaseHP * lvMult + 0.5)), Color = AnimeTheme.Colors.StatHP },
			{ Label = "SPD", Value = tostring(def.BaseSpeed), Color = AnimeTheme.Colors.StatSPD },
		},
		FooterText = footer,
	}
end

-- ============================================================================
-- SUMMON CUTSCENE (POPUP LAYER)
-- ============================================================================
function WorldStationModalsUI.PlaySummonCutscene(unitId: string, rarity: string, potential: string)
	local popupLayer = UIComponents.GetPopupLayer()
	if currentCutsceneFrame and currentCutsceneFrame.Parent then
		currentCutsceneFrame:Destroy()
		currentCutsceneFrame = nil
	end

	local def = GameConfig.Units[unitId]
	local unitName = if def then def.Name else unitId
	local rVis = UITheme.GetRarityVisual(rarity)
	local isSecret = rarity == "Secret"
	local accentCol = if isSecret then SECRET_CRIMSON_STROKE else rVis.Stroke
	local fastSkip = skipSummonAnimation

	local overlay = Instance.new("TextButton")
	overlay.Name = "SummonCutsceneOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.fromHex("#05060A")
	overlay.BackgroundTransparency = if fastSkip then 0.28 else 0.14
	overlay.Text = ""
	overlay.AutoButtonColor = false
	overlay.ZIndex = 120
	overlay.Parent = popupLayer
	currentCutsceneFrame = overlay :: any

	-- Anime summon radial shockwave & starburst behind card
	local wave = Instance.new("ImageLabel")
	wave.Name = "SummonWaveBurst"
	wave.AnchorPoint = Vector2.new(0.5, 0.5)
	wave.Position = UDim2.fromScale(0.5, 0.5)
	wave.Size = UDim2.fromOffset(180, 180)
	wave.BackgroundTransparency = 1
	wave.Image = VFXAssets.Textures.Wave_2
	wave.ImageColor3 = accentCol
	wave.ImageTransparency = 0.18
	wave.ZIndex = 120
	wave.Parent = overlay
	TweenService:Create(wave, TweenInfo.new(if fastSkip then 0.35 else 0.65, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(720, 720),
		ImageTransparency = 1,
	}):Play()

	local starFlare = Instance.new("ImageLabel")
	starFlare.Name = "SummonStarFlare"
	starFlare.AnchorPoint = Vector2.new(0.5, 0.5)
	starFlare.Position = UDim2.fromScale(0.5, 0.5)
	starFlare.Size = UDim2.fromOffset(500, 500)
	starFlare.BackgroundTransparency = 1
	starFlare.Image = VFXAssets.Textures.Star_9
	starFlare.ImageColor3 = accentCol
	starFlare.ImageTransparency = 0.45
	starFlare.ZIndex = 121
	starFlare.Parent = overlay
	loopTween(starFlare, 1.4, { ImageTransparency = 0.72, Rotation = 18 })

	local card = Instance.new("Frame")
	card.Name = "CutsceneCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(380, 434)
	card.BackgroundColor3 = if isSecret then SECRET_VIGNETTE_BOT else Color3.new(1, 1, 1)
	card.BorderSizePixel = 0
	card.ClipsDescendants = true
	card.ZIndex = 122
	card.Parent = overlay

	AnimeTheme.AddCorner(card, UDim.new(0, 14))
	if isSecret then
		local secStroke = Instance.new("UIStroke")
		secStroke.Name = "SecretStroke"
		secStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		secStroke.LineJoinMode = Enum.LineJoinMode.Round
		secStroke.Color = SECRET_CRIMSON_STROKE
		secStroke.Thickness = 3.6
		secStroke.Parent = card
	elseif rVis.IsRainbow then
		local _, sGrad = AnimeTheme.AddNeonStroke(card, rVis.Stroke, rVis.BgBottom, 3.6)
		LivingUIMotion.AttachMythicRainbow(sGrad, 54, 115)
	else
		AnimeTheme.AddNeonStroke(card, rVis.Stroke, rVis.BgBottom, 3.6, 54)
	end

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = if isSecret
		then ColorSequence.new(SECRET_VIGNETTE_TOP, SECRET_VIGNETTE_BOT)
		else ColorSequence.new(rVis.BgTop:Lerp(AnimeTheme.Colors.DeepSlate, 0.35), AnimeTheme.Colors.ShellBg)
	grad.Parent = card

	-- Inner hero spotlight aura + ambient bokeh inside card
	local heroAura = Instance.new("ImageLabel")
	heroAura.Name = "CardHeroAura"
	heroAura.AnchorPoint = Vector2.new(0.5, 0.5)
	heroAura.Position = UDim2.new(0.5, 0, 0, 174)
	heroAura.Size = UDim2.fromOffset(270, 270)
	heroAura.BackgroundTransparency = 1
	heroAura.Image = VFXAssets.Textures.Impact_13
	heroAura.ImageColor3 = accentCol
	heroAura.ImageTransparency = 0.52
	heroAura.ZIndex = 123
	heroAura.Parent = card
	LivingUIMotion.AttachAmbientBokeh(card, accentCol, if fastSkip then 5 else 10)

	local scale = Instance.new("UIScale")
	scale.Scale = 0.45
	scale.Parent = card
	TweenService:Create(
		scale,
		TweenInfo.new(if fastSkip then 0.16 else 0.30, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1.0 }
	):Play()
	task.delay(if fastSkip then 0.08 else 0.16, function()
		if card.Parent then
			AnimeTheme.EmitSparkBurst(card, accentCol)
		end
	end)

	makeLabel(card, if isSecret then "SECRET AWAKENED!" else "SUMMONED!", UDim2.new(1, -20, 0, 34), UDim2.fromOffset(10, 14), 26, if isSecret then SECRET_CRIMSON_STROKE else UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 3.0, 125)

	local rigFrame = Instance.new("Frame")
	rigFrame.Size = UDim2.fromOffset(248, 248)
	rigFrame.AnchorPoint = Vector2.new(0.5, 0)
	rigFrame.Position = UDim2.new(0.5, 0, 0, 52)
	rigFrame.BackgroundTransparency = 1
	rigFrame.ZIndex = 124
	rigFrame.Parent = card
	PortraitAndIconRenderer.AttachFullBodyInspectorRig(rigFrame, unitId, def and def.IsEvolvedForm or false, potential)

	makeLabel(card, string.upper(unitName), UDim2.new(1, -24, 0, 34), UDim2.fromOffset(12, 304), 24, UITheme.Colors.TextWhite, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.5, 125)
	local cutRarLbl = makeLabel(card, string.upper(rarity), UDim2.new(0.5, -16, 0, 28), UDim2.fromOffset(16, 344), 18, if rVis.IsRainbow then Color3.new(1, 1, 1) else rVis.TextColor, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 2.0, 125)
	if rVis.IsRainbow and not isSecret then
		local rGrad = Instance.new("UIGradient")
		rGrad.Rotation = 0
		rGrad.Parent = cutRarLbl
		LivingUIMotion.AttachMythicRainbow(rGrad, 54, 0)
	end

	local potLbl = makeLabel(card, "POTENTIAL: " .. potential, UDim2.new(0.5, -16, 0, 28), UDim2.new(0.5, 0, 0, 344), 18, UITheme.PotentialColors[potential] or UITheme.Colors.TextWhite, Enum.TextXAlignment.Right, UITheme.Fonts.Primary, 2.0, 125)
	if potential == "S" then
		local holo = Instance.new("UIGradient")
		holo.Color = UITheme.HoloSSequence
		holo.Parent = potLbl
	end

	makeLabel(card, if fastSkip then "Quick Summon ON • Click to skip" else "Click anywhere to continue", UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 396), 13, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4, 125)

	local dismissed = false
	local function dismiss()
		if dismissed then
			return
		end
		dismissed = true
		if overlay.Parent then
			overlay:Destroy()
		end
		if currentCutsceneFrame == overlay :: any then
			currentCutsceneFrame = nil
		end
	end

	overlay.Activated:Connect(dismiss)
	task.delay(if fastSkip then 0.85 else 3.5, dismiss)
end

-- ============================================================================
-- STATION 1: HOURLY ROTATING BANNER (6 FEATURED UNITS, GEMS, PITY, AUTO-SALVAGE)
-- ============================================================================
local function executeBannerRoll(count: number)
	if bannerBusy then
		return
	end
	bannerBusy = true
	task.spawn(function()
		local ok, res = safeInvoke(Remotes.FunctionNames.RollBanner, {
			Count = count,
			IsRemoteUI = isRemoteSummonAttempt(),
		})
		bannerBusy = false
		if ok and type(res) == "table" then
			if res.Success then
				local bestResult: any = nil
				local bestOrder = 0
				for _, item in ipairs(res.Results or {}) do
					local ord = RARITY_ORDER[item.Rarity] or 1
					if ord >= bestOrder then
						bestOrder = ord
						bestResult = item
					end
				end
				if bestResult then
					WorldStationModalsUI.PlaySummonCutscene(bestResult.UnitId, bestResult.Rarity, bestResult.Potential)
				end
				if type(res.Message) == "string" then
					UIComponents.ShowToast(res.Message, "Success")
				end
			elseif type(res.Message) == "string" then
				UIComponents.ShowToast(res.Message, "Warning")
			end
		end
	end)
end

local function pickTopFeatured(featured: { any }): { any }
	local sorted = table.clone(featured)
	table.sort(sorted, function(a, b)
		local ra = RARITY_ORDER[a.Rarity] or 1
		local rb = RARITY_ORDER[b.Rarity] or 1
		if ra ~= rb then
			return ra > rb
		end
		return tostring(a.Name) < tostring(b.Name)
	end)
	local top: { any } = {}
	for i = 1, math.min(3, #sorted) do
		top[i] = sorted[i]
	end
	return top
end

local function buildHeroStageSlot(
	stage: Frame,
	slot: any,
	centerX: number,
	widthScale: number,
	heightScale: number,
	isCenter: boolean,
	phaseDeg: number,
	isMysterySecret: boolean?
)
	local isSecret = isMysterySecret == true or slot.Rarity == "Secret"
	local rVis = UITheme.GetRarityVisual(if isSecret then "Secret" else tostring(slot.Rarity))
	local isRainbow = (not isSecret) and rVis.IsRainbow
	local accent = if isSecret then SECRET_CRIMSON_STROKE else rVis.Stroke
	local baseZ = if isCenter then 60 else 57
	local labelBandH = if isCenter then 46 else 40

	local slotFrame = Instance.new("Frame")
	slotFrame.Name = "HeroSlot_" .. tostring(slot.UnitId)
	slotFrame.AnchorPoint = Vector2.new(0.5, 1)
	slotFrame.Position = UDim2.fromScale(centerX, 1)
	slotFrame.Size = UDim2.fromScale(widthScale, heightScale)
	slotFrame.BackgroundTransparency = 1
	slotFrame.ClipsDescendants = false
	slotFrame.ZIndex = baseZ
	slotFrame.Parent = stage

	-- Soft radial halo bloom behind the 3D hero (Photoshop-grade circular glow)
	local heroRadial = AnimeIcons.CreateImage(slotFrame, "Summon_RadialGlow", {
		Name = "HeroRadialAura",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.52, 0),
		Size = UDim2.fromScale(if isCenter then 1.08 else 0.96, if isCenter then 0.86 else 0.78),
		Tint = accent,
		ImageTransparency = if isSecret then 0.28 else 0.42,
		DropShadow = false,
		ShowPlaceholderTag = false,
		KeepAspectRatio = false,
		ZIndex = baseZ - 3,
	})
	loopTween(heroRadial, if isCenter then 1.8 else 2.3, { ImageTransparency = if isSecret then 0.44 else 0.62 })

	-- Grounded floor pedestal glow ring under feet
	local halo = Instance.new("Frame")
	halo.Name = "FloorHalo"
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.Position = UDim2.new(0.5, 0, 1, -labelBandH + 2)
	halo.Size = UDim2.new(if isCenter then 0.84 else 0.74, 0, 0, if isCenter then 18 else 14)
	halo.BackgroundColor3 = accent
	halo.BackgroundTransparency = if isSecret then 0.25 else 0.36
	halo.BorderSizePixel = 0
	halo.ZIndex = baseZ - 2
	halo.Parent = slotFrame
	AnimeTheme.AddCorner(halo, UDim.new(0.5, 0))
	local haloG = Instance.new("UIGradient")
	haloG.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.08),
		NumberSequenceKeypoint.new(1, 1),
	})
	haloG.Parent = halo
	loopTween(halo, 1.5, { BackgroundTransparency = 0.65 })

	-- Full-body 3D rig
	local rigHolder = Instance.new("Frame")
	rigHolder.Name = "HeroRigHolder"
	rigHolder.AnchorPoint = Vector2.new(0.5, 1)
	rigHolder.Position = if isCenter then UDim2.new(0.5, 0, 1, -labelBandH + 14) else UDim2.new(0.5, 0, 1, -labelBandH + 10)
	rigHolder.Size = if isCenter then UDim2.new(1, 0, 1, -labelBandH - 12) else UDim2.new(1, 0, 1, -labelBandH + 2)
	rigHolder.BackgroundTransparency = 1
	rigHolder.ZIndex = baseZ
	rigHolder.Parent = slotFrame
	local okRig, vfOrErr = pcall(PortraitAndIconRenderer.AttachFullBodyInspectorRig, rigHolder, slot.UnitId, false, nil)
	if okRig and typeof(vfOrErr) == "Instance" and vfOrErr:IsA("ViewportFrame") then
		local vf = vfOrErr :: ViewportFrame
		vf.ZIndex = baseZ + 1
		if isSecret then
			-- Ominous dark Blood-Crimson silhouette for Secret ??? slot (matching reference)
			vf.ImageColor3 = Color3.fromRGB(68, 10, 16)
			vf.Ambient = Color3.fromRGB(36, 4, 8)
			vf.LightColor = Color3.fromRGB(220, 38, 38)
			vf.LightDirection = Vector3.new(-0.3, -0.35, 0.85)
		else
			vf.Ambient = Color3.fromRGB(165, 168, 190):Lerp(accent, 0.22)
			vf.LightColor = Color3.fromRGB(255, 245, 230)
			vf.LightDirection = Vector3.new(-0.35, -0.4, 0.85)
		end
	end

	-- Clean floating Name + Rarity text at hero's feet (zero bulky box hiding legs)
	local textOverlay = Instance.new("Frame")
	textOverlay.Name = "FloatingHeroCaption"
	textOverlay.AnchorPoint = Vector2.new(0.5, 1)
	textOverlay.Position = UDim2.new(0.5, 0, 1, 0)
	textOverlay.Size = UDim2.new(1, 0, 0, labelBandH)
	textOverlay.BackgroundTransparency = 1
	textOverlay.ZIndex = baseZ + 4
	textOverlay.Parent = slotFrame

	local nameText = if isSecret then "???" else tostring(slot.Name)
	local nameColor = if isSecret then Color3.fromHex("#FFE4E6") else Color3.new(1, 1, 1)
	local nameLbl = makeLabel(
		textOverlay,
		nameText,
		UDim2.new(1, -4, 0, if isCenter then 24 else 20),
		UDim2.fromOffset(2, 0),
		if isCenter then 18 else 15,
		nameColor,
		Enum.TextXAlignment.Center,
		UITheme.Fonts.Primary,
		2.5,
		baseZ + 5
	)
	if isRainbow then
		local nGrad = Instance.new("UIGradient")
		nGrad.Name = "MythicNameGrad"
		nGrad.Rotation = 0
		nGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHex("#FCE7F3"))
		nGrad.Parent = nameLbl
	end

	local rarDisplay = if isSecret then "Secret" else tostring(slot.Rarity)
	local rarColor = if isSecret
		then Color3.fromHex("#EF4444")
		elseif isRainbow then Color3.new(1, 1, 1)
		else rVis.TextColor
	local rarLbl = makeLabel(
		textOverlay,
		rarDisplay,
		UDim2.new(1, -4, 0, 16),
		UDim2.fromOffset(2, if isCenter then 23 else 20),
		if isCenter then 12 else 11,
		rarColor,
		Enum.TextXAlignment.Center,
		Enum.Font.BuilderSansExtraBold,
		2.0,
		baseZ + 5
	)
	if isRainbow then
		local tGrad = Instance.new("UIGradient")
		tGrad.Name = "MythicTitleGrad"
		tGrad.Rotation = 0
		tGrad.Parent = rarLbl
		LivingUIMotion.AttachMythicRainbow(tGrad, 54, phaseDeg)
	end

	if isCenter then
		local crown = Instance.new("Frame")
		crown.Name = "BestPullTag"
		crown.AnchorPoint = Vector2.new(0.5, 0)
		crown.Position = UDim2.new(0.5, 0, 0, 2)
		crown.Size = UDim2.fromOffset(118, 22)
		crown.BackgroundColor3 = Color3.new(1, 1, 1)
		crown.BorderSizePixel = 0
		crown.ZIndex = baseZ + 5
		crown.Parent = slotFrame
		AnimeTheme.AddCorner(crown, UDim.new(0.5, 0))
		local cg = Instance.new("UIGradient")
		cg.Color = if selectedBannerTab == "Selection"
			then LivingUIMotion.Palettes.SummonSelection
			else ColorSequence.new(Color3.fromRGB(253, 224, 71), Color3.fromRGB(217, 119, 6))
		cg.Rotation = 90
		cg.Parent = crown
		local cs = Instance.new("UIStroke")
		cs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		cs.Color = if selectedBannerTab == "Selection" then Color3.fromHex("#FCE7F3") else Color3.fromRGB(254, 243, 199)
		cs.Thickness = 1.4
		cs.Parent = crown
		makeLabel(
			crown,
			if selectedBannerTab == "Selection" then "RATE-UP MYTHIC" else "BEST PULL",
			UDim2.fromScale(1, 1),
			UDim2.new(),
			11,
			if selectedBannerTab == "Selection" then Color3.new(1, 1, 1) else Color3.fromRGB(40, 22, 0),
			Enum.TextXAlignment.Center,
			Enum.Font.BuilderSansExtraBold,
			if selectedBannerTab == "Selection" then 1.6 else 0.01,
			baseZ + 6
		)
		local cScale = Instance.new("UIScale")
		cScale.Parent = crown
		loopTween(cScale, 0.9, { Scale = 1.07 })
	end

	UIComponents.BindHoverTooltip(slotFrame, function()
		return buildUnitTooltipSpec(slotFrame, tostring(slot.UnitId), {
			IsMysterySecret = isSecret,
		})
	end)
end

local function buildBannerTabs(container: Frame)
	local tabBar = Instance.new("Frame")
	tabBar.Name = "BannerTabsBar"
	tabBar.Position = UDim2.fromOffset(0, 0)
	tabBar.Size = UDim2.new(0.65, -8, 0, BANNER_TABS_HEIGHT)
	tabBar.BackgroundTransparency = 1
	tabBar.ClipsDescendants = false
	tabBar.ZIndex = 60
	tabBar.Parent = container

	local tabDefs: {
		{
			Id: BannerTabMode,
			Label: string,
			SubTag: string,
			Badge: string,
			ArtKey: string,
			BgTop: Color3,
			BgBottom: Color3,
		}
	} = {
		{
			Id = "Global",
			Label = "Global Banner",
			SubTag = "New units hourly!",
			Badge = "HOURLY",
			ArtKey = "Summon_TabGlobal",
			BgTop = Color3.fromHex("#0E4DA4"),
			BgBottom = Color3.fromHex("#07152E"),
		},
		{
			Id = "Selection",
			Label = "Selection",
			SubTag = "Mythic + Secret Rate-Up!",
			Badge = "RATE-UP",
			ArtKey = "Summon_TabSelection",
			BgTop = Color3.fromHex("#9D174D"),
			BgBottom = Color3.fromHex("#1F081E"),
		},
	}

	for i, tDef in ipairs(tabDefs) do
		local isActive = selectedBannerTab == tDef.Id
		local themeSpec = BANNER_THEMES[tDef.Id]
		local tabBtn = Instance.new("TextButton")
		tabBtn.Name = "BannerTab_" .. tDef.Id
		if i == 1 then
			tabBtn.Position = UDim2.fromOffset(0, 0)
		else
			tabBtn.AnchorPoint = Vector2.new(1, 0)
			tabBtn.Position = UDim2.fromScale(1, 0)
		end
		tabBtn.Size = UDim2.new(0.5, -5, 1, 0)
		tabBtn.BackgroundTransparency = 1
		tabBtn.BorderSizePixel = 0
		tabBtn.AutoButtonColor = false
		tabBtn.Text = ""
		tabBtn.ClipsDescendants = false
		tabBtn.ZIndex = if isActive then 62 else 60
		tabBtn.Parent = tabBar

		if isActive then
			local tabBloom = Instance.new("Frame")
			tabBloom.Name = "ActiveTabBloom"
			tabBloom.AnchorPoint = Vector2.new(0.5, 0.5)
			tabBloom.Position = UDim2.fromScale(0.5, 0.5)
			tabBloom.Size = UDim2.new(1, 6, 1, 6)
			tabBloom.BackgroundColor3 = themeSpec.GlowColor
			tabBloom.BackgroundTransparency = 0.72
			tabBloom.BorderSizePixel = 0
			tabBloom.Active = false
			tabBloom.ZIndex = tabBtn.ZIndex - 1
			tabBloom.Parent = tabBtn
			AnimeTheme.AddCorner(tabBloom, UDim.new(0, 14))
		end

		local face = Instance.new("Frame")
		face.Name = "TabArtFace"
		face.Size = UDim2.fromScale(1, 1)
		face.BackgroundColor3 = Color3.new(1, 1, 1)
		face.BackgroundTransparency = 0.02
		face.BorderSizePixel = 0
		face.ClipsDescendants = true
		face.ZIndex = tabBtn.ZIndex
		face.Parent = tabBtn
		AnimeTheme.AddCorner(face, UDim.new(0, 12))

		local fallbackGrad = Instance.new("UIGradient")
		fallbackGrad.Rotation = 18
		fallbackGrad.Color = ColorSequence.new(tDef.BgTop, tDef.BgBottom)
		fallbackGrad.Parent = face

		AnimeIcons.CreateImage(face, tDef.ArtKey, {
			Name = "TabArtBg",
			Size = UDim2.fromScale(1, 1),
			ScaleType = Enum.ScaleType.Crop,
			KeepAspectRatio = false,
			ShowPlaceholderTag = false,
			ImageTransparency = if isActive then 0.04 else 0.36,
			DropShadow = false,
			ZIndex = face.ZIndex + 1,
		})

		-- Dark readability scrim along bottom + gentle dimming if inactive
		local scrim = Instance.new("Frame")
		scrim.Name = "TabReadabilityScrim"
		scrim.Size = UDim2.fromScale(1, 1)
		scrim.BackgroundColor3 = Color3.fromHex("#05070D")
		scrim.BackgroundTransparency = 0
		scrim.BorderSizePixel = 0
		scrim.Active = false
		scrim.ZIndex = face.ZIndex + 2
		scrim.Parent = face
		local scrimGrad = Instance.new("UIGradient")
		scrimGrad.Rotation = 90
		scrimGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.00, if isActive then 0.84 else 0.56),
			NumberSequenceKeypoint.new(0.48, if isActive then 0.62 else 0.44),
			NumberSequenceKeypoint.new(1.00, if isActive then 0.24 else 0.22),
		})
		scrimGrad.Parent = scrim

		-- Top glossy glass rim
		local gloss = Instance.new("Frame")
		gloss.Name = "TabTopGloss"
		gloss.Size = UDim2.new(1, -6, 0.44, 0)
		gloss.Position = UDim2.fromOffset(3, 2)
		gloss.BackgroundColor3 = Color3.new(1, 1, 1)
		gloss.BackgroundTransparency = 0
		gloss.BorderSizePixel = 0
		gloss.Active = false
		gloss.ZIndex = face.ZIndex + 3
		gloss.Parent = face
		AnimeTheme.AddCorner(gloss, UDim.new(0, 9))
		local gg = Instance.new("UIGradient")
		gg.Rotation = 90
		gg.Transparency = NumberSequence.new(if isActive then 0.68 else 0.84, 1)
		gg.Parent = gloss

		if isActive then
			LivingUIMotion.AttachSpecularSheen(face, 3.6, 0.28)
		end

		local stroke = Instance.new("UIStroke")
		stroke.Name = "TabStroke"
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Thickness = if isActive then 2.3 else 1.4
		stroke.Transparency = if isActive then 0.02 else 0.28
		stroke.Color = if isActive then Color3.new(1, 1, 1) else Color3.fromHex("#3B455C")
		stroke.Parent = face
		if isActive then
			local pal = (LivingUIMotion.Palettes :: any)[themeSpec.PaletteKey]
			if typeof(pal) == "ColorSequence" then
				LivingUIMotion.AttachRotatingGradient(stroke, pal, themeSpec.Speed, 0)
			else
				stroke.Color = themeSpec.GlowColor
			end
		end

		-- Breakout crystal icon straddling top-center border (matches Anime Crusaders reference)
		AnimeIcons.CreateImage(tabBtn, "Summon_GemCrystal", {
			Name = "TabCrystalCrest",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, if isActive then 1 else 4),
			Size = UDim2.fromOffset(if isActive then 28 else 20, if isActive then 28 else 20),
			ImageTransparency = if isActive then 0 else 0.2,
			ShowPlaceholderTag = false,
			DropShadow = true,
			ZIndex = face.ZIndex + 8,
		})

		-- Top-right mini tag badge on tab
		local tagPill = Instance.new("Frame")
		tagPill.Name = "TabTagBadge"
		tagPill.AnchorPoint = Vector2.new(1, 0)
		tagPill.Position = UDim2.new(1, -6, 0, -4)
		tagPill.Size = UDim2.fromOffset(58, 15)
		tagPill.BackgroundColor3 = Color3.fromHex("#090B12")
		tagPill.BorderSizePixel = 0
		tagPill.ZIndex = face.ZIndex + 8
		tagPill.Parent = tabBtn
		AnimeTheme.AddCorner(tagPill, UDim.new(0.5, 0))
		AnimeTheme.AddGlassStroke(tagPill, if isActive then themeSpec.GlowColor else Color3.fromHex("#475569"), 1.2, 0.1)
		makeLabel(
			tagPill,
			tDef.Badge,
			UDim2.fromScale(1, 1),
			UDim2.new(),
			8,
			if isActive then themeSpec.AccentLight else Color3.fromHex("#CBD5E1"),
			Enum.TextXAlignment.Center,
			Enum.Font.BuilderSansExtraBold,
			1.2,
			face.ZIndex + 9
		)

		local lbl = makeLabel(
			face,
			tDef.Label,
			UDim2.new(1, -16, 0, 22),
			UDim2.new(0, 8, 0, 14),
			16,
			if isActive then Color3.new(1, 1, 1) else Color3.fromHex("#E2E8F0"),
			Enum.TextXAlignment.Center,
			Enum.Font.BuilderSansExtraBold,
			2.2,
			face.ZIndex + 5
		)
		if isActive then
			local lGrad = Instance.new("UIGradient")
			lGrad.Rotation = 90
			lGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), themeSpec.AccentLight)
			lGrad.Parent = lbl
		end

		makeLabel(
			face,
			tDef.SubTag,
			UDim2.new(1, -16, 0, 15),
			UDim2.new(0, 8, 1, -18),
			10,
			if isActive then themeSpec.AccentLight else Color3.fromHex("#CBD5E1"),
			Enum.TextXAlignment.Center,
			Enum.Font.BuilderSansBold,
			1.4,
			face.ZIndex + 5
		)

		AnimeTheme.AttachInteractiveButton(tabBtn, {
			Stroke = stroke,
			HoverScale = 1.02,
			PressScale = 0.97,
			EnableGlowSweep = false,
			SnapWhiteHover = not isActive,
			PlaySFXOnClick = false,
		})

		tabBtn.Activated:Connect(function()
			if selectedBannerTab == tDef.Id then
				return
			end
			selectedBannerTab = tDef.Id
			bannerOverlayMode = "None"
			UIComponents.HideHoverTooltip()
			applyStationThemeToShell("Banner")
			refreshStationContent("Banner", true)
		end)
	end
end

local function buildBannerHero(container: Frame, featured: { any }?)
	local themeSpec = BANNER_THEMES[selectedBannerTab] or BANNER_THEMES.Global
	local isSelection = selectedBannerTab == "Selection"
	local remSec = if cachedBannerState and type(cachedBannerState.SecondsRemaining) == "number"
		then math.max(0, cachedBannerState.SecondsRemaining - (os.clock() - bannerSyncClock))
		else 3600

	local hero = Instance.new("Frame")
	hero.Name = "BannerHeroLayer"
	hero.Position = UDim2.fromOffset(0, BANNER_HERO_TOP)
	hero.Size = UDim2.new(0.65, -8, 1, -(BANNER_HERO_TOP + BANNER_BOTTOM_HEIGHT + 8))
	hero.BackgroundColor3 = Color3.fromHex("#090B12")
	hero.BackgroundTransparency = 0.02
	hero.BorderSizePixel = 0
	hero.ClipsDescendants = true
	hero.ZIndex = 54
	hero.Parent = container
	AnimeTheme.AddCorner(hero, UDim.new(0, 14))

	local heroBg = Instance.new("UIGradient")
	heroBg.Rotation = 90
	heroBg.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, themeSpec.AccentDark:Lerp(Color3.fromHex("#0E1220"), 0.62)),
		ColorSequenceKeypoint.new(0.55, Color3.fromHex("#090C16")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("#040509")),
	})
	heroBg.Parent = hero

	-- Illustrated Anime Stage Background (AI art uploaded to Roblox)
	AnimeIcons.CreateImage(hero, if isSelection then "Summon_BgSelection" else "Summon_BgGlobal", {
		Name = "StageBackgroundArt",
		Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Crop,
		KeepAspectRatio = false,
		ShowPlaceholderTag = false,
		ImageTransparency = 0.06,
		DropShadow = false,
		ZIndex = 53,
	})

	-- Edge vignette scrim so header text, floating names, and pity bars pop crisply
	local stageScrim = Instance.new("Frame")
	stageScrim.Name = "StageEdgeVignette"
	stageScrim.Size = UDim2.fromScale(1, 1)
	stageScrim.BackgroundColor3 = Color3.fromHex("#04060B")
	stageScrim.BackgroundTransparency = 0
	stageScrim.BorderSizePixel = 0
	stageScrim.Active = false
	stageScrim.ZIndex = 54
	stageScrim.Parent = hero
	local vsGrad = Instance.new("UIGradient")
	vsGrad.Rotation = 90
	vsGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 0.34),
		NumberSequenceKeypoint.new(0.22, 0.88),
		NumberSequenceKeypoint.new(0.68, 0.90),
		NumberSequenceKeypoint.new(1.00, 0.14),
	})
	vsGrad.Parent = stageScrim

	local heroStroke = Instance.new("UIStroke")
	heroStroke.Name = "HeroBorderStroke"
	heroStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	heroStroke.LineJoinMode = Enum.LineJoinMode.Round
	heroStroke.Color = Color3.new(1, 1, 1)
	heroStroke.Thickness = 2.1
	heroStroke.Transparency = 0.05
	heroStroke.Parent = hero
	local heroPalette = (LivingUIMotion.Palettes :: any)[themeSpec.PaletteKey]
	if typeof(heroPalette) == "ColorSequence" then
		LivingUIMotion.AttachRotatingGradient(heroStroke, heroPalette, themeSpec.Speed, 0)
	end

	-- Animated ambient bokeh & center radial bloom
	LivingUIMotion.AttachAmbientBokeh(hero, themeSpec.GlowColor, 9)

	local backFlare = AnimeIcons.CreateImage(hero, "Summon_RadialGlow", {
		Name = "StageRadialBloom",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.46, 0.48),
		Size = UDim2.fromOffset(360, 320),
		Tint = themeSpec.GlowColor,
		ImageTransparency = 0.58,
		DropShadow = false,
		ShowPlaceholderTag = false,
		KeepAspectRatio = false,
		ZIndex = 55,
	})
	loopTween(backFlare, 2.4, { ImageTransparency = 0.74, Size = UDim2.fromOffset(400, 350) })

	-- Top Header Row: Left Crystal Crest + Title | Right Banner Rotation Timer + Bar
	local hdr = Instance.new("Frame")
	hdr.Name = "BannerStageHeader"
	hdr.Position = UDim2.fromOffset(14, 10)
	hdr.Size = UDim2.new(1, -28, 0, 50)
	hdr.BackgroundTransparency = 1
	hdr.ZIndex = 65
	hdr.Parent = hero

	AnimeIcons.CreateImage(hdr, "Summon_RadialGlow", {
		Name = "TitleCrystalGlow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(20, 21),
		Size = UDim2.fromOffset(58, 58),
		Tint = themeSpec.GlowColor,
		ImageTransparency = 0.35,
		DropShadow = false,
		ShowPlaceholderTag = false,
		ZIndex = 65,
	})
	AnimeIcons.CreateImage(hdr, "Summon_GemCrystal", {
		Name = "StageTitleCrystal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(20, 21),
		Size = UDim2.fromOffset(38, 38),
		DropShadow = true,
		ShowPlaceholderTag = false,
		ZIndex = 67,
	})

	local titleLbl = makeLabel(
		hdr,
		if isSelection then "Selection Banner" else "Global Banner",
		UDim2.new(0.58, -46, 0, 28),
		UDim2.fromOffset(46, 0),
		24,
		Color3.new(1, 1, 1),
		Enum.TextXAlignment.Left,
		Enum.Font.BuilderSansExtraBold,
		2.8,
		67
	)
	AnimeTheme.ApplyBoldItalicFont(titleLbl)
	local titleGrad = Instance.new("UIGradient")
	titleGrad.Rotation = 90
	titleGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), themeSpec.AccentLight)
	titleGrad.Parent = titleLbl

	makeLabel(
		hdr,
		if isSelection then "Rate-Up Active" else "Hourly Rotation",
		UDim2.new(0.58, -46, 0, 16),
		UDim2.fromOffset(48, 28),
		12,
		if isSelection then Color3.fromHex("#F9A8D4") else Color3.fromHex("#FDA4AF"),
		Enum.TextXAlignment.Left,
		Enum.Font.BuilderSansBold,
		1.8,
		67
	)

	-- Top-Right Rotation Timer + Glowing Progress Bar (matches reference)
	local timerWrap = Instance.new("Frame")
	timerWrap.Name = "BannerRotationTimerBox"
	timerWrap.AnchorPoint = Vector2.new(1, 0)
	timerWrap.Position = UDim2.new(1, 0, 0, 2)
	timerWrap.Size = UDim2.fromOffset(196, 36)
	timerWrap.BackgroundTransparency = 1
	timerWrap.ZIndex = 66
	timerWrap.Parent = hdr

	makeLabel(
		timerWrap,
		"Reset",
		UDim2.new(0.58, 0, 0, 16),
		UDim2.fromOffset(0, 0),
		11,
		Color3.fromHex("#E2E8F0"),
		Enum.TextXAlignment.Left,
		Enum.Font.BuilderSansBold,
		1.6,
		67
	)
	bannerCountdownLabel = makeLabel(
		timerWrap,
		formatBannerCountdown(remSec),
		UDim2.new(0.44, 0, 0, 16),
		UDim2.fromScale(0.56, 0),
		12,
		themeSpec.AccentLight,
		Enum.TextXAlignment.Right,
		Enum.Font.BuilderSansExtraBold,
		1.8,
		67
	)

	local rotTrack = Instance.new("Frame")
	rotTrack.Name = "RotationProgressTrack"
	rotTrack.Position = UDim2.fromOffset(0, 20)
	rotTrack.Size = UDim2.new(1, 0, 0, 9)
	rotTrack.BackgroundColor3 = Color3.fromHex("#070910")
	rotTrack.BackgroundTransparency = 0.08
	rotTrack.BorderSizePixel = 0
	rotTrack.ClipsDescendants = true
	rotTrack.ZIndex = 66
	rotTrack.Parent = timerWrap
	AnimeTheme.AddCorner(rotTrack, UDim.new(0.5, 0))
	AnimeTheme.AddGlassStroke(rotTrack, Color3.fromHex("#334155"), 1.2, 0.15)

	local rotRatio = math.clamp(remSec / 3600, 0.04, 1)
	local rotFill = Instance.new("Frame")
	rotFill.Name = "RotationProgressFill"
	rotFill.Size = UDim2.fromScale(rotRatio, 1)
	rotFill.BackgroundColor3 = Color3.new(1, 1, 1)
	rotFill.BorderSizePixel = 0
	rotFill.ZIndex = 67
	rotFill.Parent = rotTrack
	AnimeTheme.AddCorner(rotFill, UDim.new(0.5, 0))
	local rotGrad = Instance.new("UIGradient")
	rotGrad.Rotation = 0
	rotGrad.Color = ColorSequence.new(themeSpec.AccentDark, themeSpec.AccentLight)
	rotGrad.Parent = rotFill
	bannerTimerFill = rotFill

	-- FULL-WIDTH 3D HERO STAGE (leaving clean 38px bottom strip for Pity + Gem Pill)
	local stage = Instance.new("Frame")
	stage.Name = "HeroStage3D"
	stage.Position = UDim2.fromOffset(4, 34)
	stage.Size = UDim2.new(1, -8, 1, -78)
	stage.BackgroundTransparency = 1
	stage.ClipsDescendants = false
	stage.ZIndex = 56
	stage.Parent = hero

	if not featured then
		makeLabel(stage, "Syncing current hour rotation...", UDim2.fromScale(1, 1), UDim2.new(), 16, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4, 58)
		return
	end

	local sortedAll = pickTopFeatured(featured)
	local brolyDef = GameConfig.Units.DB_Broly

	if isSelection then
		local stageEntries: { { Slot: any, X: number, W: number, H: number, Center: boolean, Phase: number, Secret: boolean } } = {}
		local sukunaDef = GameConfig.Units.JJK_Sukuna
		if brolyDef then
			table.insert(stageEntries, {
				Slot = { UnitId = brolyDef.Id, Name = brolyDef.Name, Rarity = "Secret", SkillName = brolyDef.SkillName },
				X = 0.18, W = 0.28, H = 0.88, Center = false, Phase = 0, Secret = true,
			})
		end
		if sukunaDef then
			table.insert(stageEntries, {
				Slot = { UnitId = sukunaDef.Id, Name = sukunaDef.Name, Rarity = "Secret", SkillName = sukunaDef.SkillName },
				X = 0.82, W = 0.28, H = 0.88, Center = false, Phase = 0, Secret = true,
			})
		end
		if sortedAll[1] then
			table.insert(stageEntries, {
				Slot = sortedAll[1],
				X = 0.50, W = 0.36, H = 1.0, Center = true, Phase = 45, Secret = false,
			})
		end
		for _, spec in ipairs(stageEntries) do
			buildHeroStageSlot(stage, spec.Slot, spec.X, spec.W, spec.H, spec.Center, spec.Phase, spec.Secret)
		end
		return
	end

	-- Global Stage Order: [2nd] [1st Mythic Center] [3rd] [??? Secret Silhouette] (matches reference 4-slot lineup)
	local globalLayout: { { Idx: number?, X: number, W: number, H: number, Center: boolean, Phase: number, SecretDef: any? } } = {
		{ Idx = 2, X = 0.15, W = 0.26, H = 0.86, Center = false, Phase = 175 },
		{ Idx = 3, X = 0.66, W = 0.26, H = 0.86, Center = false, Phase = 290 },
		{ Idx = 1, X = 0.41, W = 0.34, H = 1.00, Center = true, Phase = 0 },
	}
	for _, spec in ipairs(globalLayout) do
		local slot = if spec.Idx then sortedAll[spec.Idx] else nil
		if slot then
			buildHeroStageSlot(stage, slot, spec.X, spec.W, spec.H, spec.Center, spec.Phase, false)
		end
	end
	if brolyDef then
		buildHeroStageSlot(
			stage,
			{ UnitId = brolyDef.Id, Name = brolyDef.Name, Rarity = "Secret", SkillName = brolyDef.SkillName },
			0.87,
			0.23,
			0.84,
			false,
			0,
			true
		)
	end
end

type BannerShopSpec = {
	Key: string,
	IsGamepass: boolean?,
	Title: string,
	Subtitle: string,
	BadgeText: string,
	ArtKey: string,
	TopHue: Color3,
	BottomHue: Color3,
	NeonColor: Color3,
	FallbackRobux: number,
	TooltipDesc: string,
}

local BANNER_SHOP_ITEMS: { BannerShopSpec } = {
	{
		Key = "DP_ResourceBundle",
		Title = "Tower Pack",
		Subtitle = "50K + 500 Gem",
		BadgeText = "BEST",
		ArtKey = "Summon_ShopPack",
		TopHue = Color3.fromHex("#F59E0B"),
		BottomHue = Color3.fromHex("#451A03"),
		NeonColor = Color3.fromHex("#FCD34D"),
		FallbackRobux = 199,
		TooltipDesc = "Instantly grants 50,000 TowerCoin and 500 Gems to summon heroes right away.",
	},
	{
		Key = "DP_LuckPotion30m",
		Title = "2x Luck (30m)",
		Subtitle = "+100% Luck",
		BadgeText = "+100%",
		ArtKey = "Summon_ShopLuck",
		TopHue = Color3.fromHex("#16A34A"),
		BottomHue = Color3.fromHex("#052E16"),
		NeonColor = Color3.fromHex("#4ADE80"),
		FallbackRobux = 99,
		TooltipDesc = "Grants +100% Summon & Drop Luck for 30 minutes. Stacks with Server Boosts.",
	},
	{
		Key = "DP_ServerBuff15m",
		Title = "Server Boost",
		Subtitle = "+50% All Luck",
		BadgeText = "2x",
		ArtKey = "Summon_ShopServer",
		TopHue = Color3.fromHex("#7C3AED"),
		BottomHue = Color3.fromHex("#2E1065"),
		NeonColor = Color3.fromHex("#C084FC"),
		FallbackRobux = 299,
		TooltipDesc = "Activates +50% Luck and +50% Damage for EVERY player in your server for 15 minutes.",
	},
	{
		Key = "DP_ShopMythicUnit",
		Title = "Mythic Goku",
		Subtitle = "Special Unit",
		BadgeText = "MYTHIC",
		ArtKey = "Summon_ShopMythic",
		TopHue = Color3.fromHex("#E11D48"),
		BottomHue = Color3.fromHex("#4C0519"),
		NeonColor = Color3.fromHex("#FB7185"),
		FallbackRobux = 799,
		TooltipDesc = "Instantly recruits Mythical Son Goku (AoE Kamehameha, +17% Limit Breaker passive).",
	},
	{
		Key = "GP_RemoteEggAndMulti",
		IsGamepass = true,
		Title = "Remote Summon",
		Subtitle = "Anywhere +10x",
		BadgeText = "PASS",
		ArtKey = "Summon_ShopRemote",
		TopHue = Color3.fromHex("#0284C7"),
		BottomHue = Color3.fromHex("#082F49"),
		NeonColor = Color3.fromHex("#5CE1FF"),
		FallbackRobux = 449,
		TooltipDesc = "Permanent Pass: Open the Summon Banner anywhere in the world & unlock 10x speed.",
	},
	{
		Key = "GP_ExtraSquadSlots",
		IsGamepass = true,
		Title = "+1 Squad Slot",
		Subtitle = "5 Units Max",
		BadgeText = "+1 SLOT",
		ArtKey = "Summon_ShopSquad",
		TopHue = Color3.fromHex("#EA580C"),
		BottomHue = Color3.fromHex("#431407"),
		NeonColor = Color3.fromHex("#FB923C"),
		FallbackRobux = 399,
		TooltipDesc = "Permanent Pass: Deploy 5 Units instead of 4 on the Tower Tactical Grid.",
	},
}

local function buildBannerQuickShop(layer: Frame, profile: Types.PlayerProfileData?, themeSpec: StationThemeSpec)
	local shopPanel = Instance.new("Frame")
	shopPanel.Name = "BannerQuickShopPanel"
	shopPanel.Position = UDim2.new(0.65, 4, 0, 0)
	shopPanel.Size = UDim2.new(0.35, -4, 1, 0)
	shopPanel.BackgroundTransparency = 1
	shopPanel.ClipsDescendants = false
	shopPanel.ZIndex = 57
	shopPanel.Parent = layer

	-- Header centered nicely (left of top-right close button) with glowing Crystal Crest
	local hdrBox = Instance.new("Frame")
	hdrBox.Name = "GemsAndBoostsHeader"
	hdrBox.Position = UDim2.fromOffset(4, 0)
	hdrBox.Size = UDim2.new(1, -34, 0, 32)
	hdrBox.BackgroundTransparency = 1
	hdrBox.ZIndex = 58
	hdrBox.Parent = shopPanel

	local hdrRow = Instance.new("Frame")
	hdrRow.AnchorPoint = Vector2.new(0.5, 0.5)
	hdrRow.Position = UDim2.fromScale(0.5, 0.5)
	hdrRow.Size = UDim2.fromOffset(172, 26)
	hdrRow.BackgroundTransparency = 1
	hdrRow.ZIndex = 58
	hdrRow.Parent = hdrBox

	AnimeIcons.CreateImage(hdrRow, "Summon_GemCrystal", {
		Name = "ShopHeaderCrystal",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 4, 0.5, 0),
		Size = UDim2.fromOffset(22, 22),
		DropShadow = true,
		ShowPlaceholderTag = false,
		ZIndex = 59,
	})

	local shopTitle = makeLabel(
		hdrRow,
		"Gems & Boosts",
		UDim2.new(1, -30, 1, 0),
		UDim2.fromOffset(30, 0),
		17,
		Color3.new(1, 1, 1),
		Enum.TextXAlignment.Left,
		Enum.Font.BuilderSansExtraBold,
		2.0,
		59
	)
	local stGrad = Instance.new("UIGradient")
	stGrad.Rotation = 90
	stGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), themeSpec.AccentLight)
	stGrad.Parent = shopTitle

	local gridWrap = Instance.new("Frame")
	gridWrap.Name = "QuickShopGrid"
	gridWrap.Position = UDim2.fromOffset(4, 34)
	gridWrap.Size = UDim2.new(1, -8, 1, -36)
	gridWrap.BackgroundTransparency = 1
	gridWrap.ClipsDescendants = false
	gridWrap.ZIndex = 57
	gridWrap.Parent = shopPanel

	local grid = Instance.new("UIGridLayout")
	grid.FillDirection = Enum.FillDirection.Horizontal
	grid.FillDirectionMaxCells = 2
	grid.CellSize = UDim2.new(0.5, -5, 0.3333, -8)
	grid.CellPadding = UDim2.fromOffset(10, 11)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = gridWrap

	local ownedGps = if profile and profile.OwnedGamepasses then profile.OwnedGamepasses else {}
	local gpCfgMap = GameConfig.Monetization.Gamepasses :: { [string]: any }
	local dpCfgMap = GameConfig.Monetization.DevProducts :: { [string]: any }

	for idx, spec in ipairs(BANNER_SHOP_ITEMS) do
		local isGp = spec.IsGamepass == true
		local isOwned = isGp and ownedGps[spec.Key] == true
		local cfg = if isGp then gpCfgMap[spec.Key] else dpCfgMap[spec.Key]
		local robux = if cfg and type(cfg.Robux) == "number" then cfg.Robux else spec.FallbackRobux

		local card = Instance.new("TextButton")
		card.Name = "ShopCard_" .. spec.Key
		card.LayoutOrder = idx
		card.BackgroundTransparency = 1
		card.BorderSizePixel = 0
		card.AutoButtonColor = false
		card.Text = ""
		card.ClipsDescendants = false
		card.ZIndex = 58
		card.Parent = gridWrap

		local face = Instance.new("Frame")
		face.Name = "CardFace"
		face.Size = UDim2.fromScale(1, 1)
		face.BackgroundColor3 = Color3.new(1, 1, 1)
		face.BackgroundTransparency = 0.02
		face.BorderSizePixel = 0
		face.ClipsDescendants = true
		face.ZIndex = 58
		face.Parent = card
		AnimeTheme.AddCorner(face, UDim.new(0, 12))

		-- Refined Dark Layered Obsidian card surface (anti-slop: restrained top accent wash, hero stage stays focal point)
		local bgGrad = Instance.new("UIGradient")
		bgGrad.Rotation = 90
		bgGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, spec.TopHue:Lerp(Color3.fromHex("#11131E"), 0.80)),
			ColorSequenceKeypoint.new(0.45, spec.BottomHue:Lerp(Color3.fromHex("#0C0E16"), 0.88)),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#08090F")),
		})
		bgGrad.Parent = face

		-- Subtle ambient icon halo centered behind icon
		AnimeIcons.CreateImage(face, "Summon_RadialGlow", {
			Name = "CardIconSpotlight",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.35, 0),
			Size = UDim2.fromOffset(102, 102),
			Tint = spec.NeonColor:Lerp(Color3.new(1, 1, 1), 0.20),
			ImageTransparency = 0.74,
			DropShadow = false,
			ShowPlaceholderTag = false,
			ZIndex = 59,
		})

		-- Top glossy glass sheen cap
		local cardGloss = Instance.new("Frame")
		cardGloss.Name = "CardTopGloss"
		cardGloss.Size = UDim2.new(1, -6, 0.40, 0)
		cardGloss.Position = UDim2.fromOffset(3, 2)
		cardGloss.BackgroundColor3 = Color3.new(1, 1, 1)
		cardGloss.BackgroundTransparency = 0
		cardGloss.BorderSizePixel = 0
		cardGloss.Active = false
		cardGloss.ZIndex = 59
		cardGloss.Parent = face
		AnimeTheme.AddCorner(cardGloss, UDim.new(0, 9))
		local cg = Instance.new("UIGradient")
		cg.Rotation = 90
		cg.Transparency = NumberSequence.new(0.72, 1)
		cg.Parent = cardGloss

		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Color = if isOwned then Color3.fromHex("#4ADE80") else spec.NeonColor
		stroke.Thickness = 1.8
		stroke.Transparency = 0.08
		stroke.Parent = face
		AnimeTheme.AttachCardHoverSnap(card, stroke)
		AnimeTheme.AttachInteractiveButton(card, {
			Stroke = stroke,
			HoverScale = 1.03,
			PressScale = 0.96,
			EnableGlowSweep = false,
			SnapWhiteHover = true,
			PlaySFXOnClick = false,
		})

		-- Protruding top-right corner value badge (+100%, MYTHIC, PASS...)
		local badge = Instance.new("Frame")
		badge.Name = "CornerBadge"
		badge.AnchorPoint = Vector2.new(1, 0)
		badge.Position = UDim2.new(1, -4, 0, -5)
		badge.Size = UDim2.fromOffset(52, 17)
		badge.BackgroundColor3 = Color3.fromHex("#090B12")
		badge.BorderSizePixel = 0
		badge.ZIndex = 64
		badge.Parent = card
		AnimeTheme.AddCorner(badge, UDim.new(0.5, 0))
		AnimeTheme.AddGlassStroke(badge, spec.NeonColor:Lerp(Color3.new(1, 1, 1), 0.25), 1.4, 0.05)
		makeLabel(
			badge,
			spec.BadgeText,
			UDim2.fromScale(1, 1),
			UDim2.new(),
			9,
			Color3.new(1, 1, 1),
			Enum.TextXAlignment.Center,
			Enum.Font.BuilderSansExtraBold,
			1.4,
			65
		)

		-- Full-color painted Art icon centered cleanly in the upper visual well
		AnimeIcons.CreateImage(face, spec.ArtKey, {
			Name = "ShopItemIcon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.35, 0),
			Size = UDim2.fromOffset(58, 58),
			Tint = Color3.new(1, 1, 1),
			DropShadow = true,
			ShowPlaceholderTag = false,
			ZIndex = 61,
		})

		makeLabel(
			face,
			spec.Title,
			UDim2.new(1, -12, 0, 18),
			UDim2.new(0, 6, 1, -68),
			14,
			Color3.new(1, 1, 1),
			Enum.TextXAlignment.Center,
			Enum.Font.BuilderSansExtraBold,
			2.0,
			61
		)
		makeLabel(
			face,
			spec.Subtitle,
			UDim2.new(1, -12, 0, 14),
			UDim2.new(0, 6, 1, -48),
			11,
			spec.NeonColor:Lerp(Color3.new(1, 1, 1), 0.45),
			Enum.TextXAlignment.Center,
			Enum.Font.BuilderSansBold,
			1.4,
			61
		)

		-- Bottom glossy Robux Price Pill
		local pricePill = Instance.new("Frame")
		pricePill.Name = "RobuxPricePill"
		pricePill.AnchorPoint = Vector2.new(0.5, 1)
		pricePill.Position = UDim2.new(0.5, 0, 1, -8)
		pricePill.Size = UDim2.new(1, -18, 0, 24)
		pricePill.BackgroundColor3 = if isOwned then Color3.fromHex("#092214") else Color3.fromHex("#06080F")
		pricePill.BackgroundTransparency = 0.06
		pricePill.BorderSizePixel = 0
		pricePill.ClipsDescendants = true
		pricePill.ZIndex = 61
		pricePill.Parent = face
		AnimeTheme.AddCorner(pricePill, UDim.new(0, 8))
		AnimeTheme.AddGlassStroke(pricePill, if isOwned then Color3.fromHex("#4ADE80") else spec.NeonColor, 1.3, 0.22)

		local pillGloss = Instance.new("Frame")
		pillGloss.Size = UDim2.new(1, -4, 0.45, 0)
		pillGloss.Position = UDim2.fromOffset(2, 1)
		pillGloss.BackgroundColor3 = Color3.new(1, 1, 1)
		pillGloss.BackgroundTransparency = 0.86
		pillGloss.BorderSizePixel = 0
		pillGloss.ZIndex = 61
		pillGloss.Parent = pricePill
		AnimeTheme.AddCorner(pillGloss, UDim.new(0, 6))

		if isOwned then
			makeLabel(pricePill, "OWNED", UDim2.fromScale(1, 1), UDim2.new(), 11, Color3.fromHex("#4ADE80"), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.6, 62)
		else
			local robuxCenter = Instance.new("Frame")
			robuxCenter.AnchorPoint = Vector2.new(0.5, 0.5)
			robuxCenter.Position = UDim2.fromScale(0.5, 0.5)
			robuxCenter.Size = UDim2.fromOffset(72, 18)
			robuxCenter.BackgroundTransparency = 1
			robuxCenter.ZIndex = 62
			robuxCenter.Parent = pricePill

			AnimeIcons.CreateImage(robuxCenter, "Summon_RobuxBadge", {
				Name = "RobuxIcon",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 10, 0.5, 0),
				Size = UDim2.fromOffset(15, 15),
				DropShadow = false,
				ShowPlaceholderTag = false,
				ZIndex = 63,
			})
			makeLabel(
				robuxCenter,
				AnimeTheme.FormatNumber(robux),
				UDim2.new(1, -28, 1, 0),
				UDim2.fromOffset(28, 0),
				12,
				Color3.new(1, 1, 1),
				Enum.TextXAlignment.Left,
				Enum.Font.BuilderSansExtraBold,
				1.6,
				63
			)
		end

		card.Activated:Connect(function()
			if isOwned then
				UIComponents.ShowToast(spec.Title .. " is already active on your account!", "Info")
				return
			end
			AnimeTheme.EmitSparkBurst(card, spec.NeonColor)
			task.spawn(function()
				local payload = if isGp
					then { Action = "PromptRobuxItem", Key = spec.Key }
					else { Action = "PromptRobuxItem", ProductKey = spec.Key }
				local ok, res = safeInvoke(Remotes.FunctionNames.RetentionAction, payload)
				if ok and type(res) == "table" and type(res.Message) == "string" then
					UIComponents.ShowToast(res.Message, if res.Success then "Success" else "Warning")
				end
			end)
		end)

		UIComponents.BindHoverTooltip(card, function(): UIComponents.HoverTooltipSpec
			return {
				Owner = card,
				Title = if cfg and cfg.Name then tostring(cfg.Name) else spec.Title,
				Subtitle = if isOwned then "OWNED PERMANENTLY" else (if isGp then "Permanent Gamepass" else "Instant Store Bundle"),
				SubtitleColor = if isOwned then Color3.fromHex("#4ADE80") else spec.NeonColor,
				Description = spec.TooltipDesc,
				IconKey = spec.ArtKey,
				IconTint = spec.NeonColor,
				AccentColor = spec.NeonColor,
				FooterText = if isOwned then "Active across all modes" else string.format("Price: %d R$ • Click to Purchase", robux),
			}
		end)
	end
end

local function buildBannerSubOverlay(layer: Frame, profile: Types.PlayerProfileData?, themeSpec: StationThemeSpec)
	if bannerOverlayMode == "None" then
		return
	end

	local veil = Instance.new("TextButton")
	veil.Name = "BannerSubOverlayVeil"
	veil.Size = UDim2.fromScale(1, 1)
	veil.BackgroundColor3 = Color3.fromHex("#040509")
	veil.BackgroundTransparency = 0.30
	veil.Text = ""
	veil.AutoButtonColor = false
	veil.ZIndex = 74
	veil.Parent = layer
	veil.Activated:Connect(function()
		bannerOverlayMode = "None"
		refreshStationContent("Banner", true)
	end)

	local panel = makeCardFrame(
		veil,
		"BannerSubOverlayPanel",
		UDim2.fromOffset(520, 356),
		UDim2.new(0.5, -260, 0.5, -178),
		Color3.fromHex("#090B12"),
		themeSpec.GlowColor,
		{ ZIndex = 76, RotatingPalette = themeSpec.PaletteKey, EnableHoverSnap = false }
	)

	makeLabel(
		panel,
		if bannerOverlayMode == "Rates" then "BANNER DROP RATES & POOL" else "SUMMON SETTINGS",
		UDim2.new(1, -60, 0, 26),
		UDim2.fromOffset(16, 12),
		18,
		Color3.new(1, 1, 1),
		Enum.TextXAlignment.Left,
		Enum.Font.BuilderSansExtraBold,
		2.0,
		78
	)

	UIComponents.CreateGlossyButton({
		Parent = panel,
		Name = "CloseSubOverlayBtn",
		Text = "X",
		Size = UDim2.fromOffset(30, 26),
		Position = UDim2.new(1, -40, 0, 12),
		TextSize = 13,
		Preset = "Red",
		ZIndex = 79,
		OnActivated = function()
			bannerOverlayMode = "None"
			refreshStationContent("Banner", true)
		end,
	})

	if bannerOverlayMode == "Rates" then
		-- Rarity odds chips row
		local oddsRow = Instance.new("Frame")
		oddsRow.Position = UDim2.fromOffset(16, 46)
		oddsRow.Size = UDim2.new(1, -32, 0, 44)
		oddsRow.BackgroundTransparency = 1
		oddsRow.ZIndex = 77
		oddsRow.Parent = panel

		local oddsList = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythical" }
		local colW = 1 / #oddsList
		for i, rar in ipairs(oddsList) do
			local rVis = UITheme.GetRarityVisual(rar)
			local chip = makeCardFrame(oddsRow, "Odds_" .. rar, UDim2.new(colW, -4, 1, 0), UDim2.new((i - 1) * colW, 2, 0, 0), Color3.fromHex("#0D1018"), rVis.Stroke, { IsRainbow = rVis.IsRainbow, PhaseDeg = i * 40, ZIndex = 78 })
			makeLabel(chip, string.upper(string.sub(rar, 1, 4)), UDim2.new(1, -4, 0, 16), UDim2.fromOffset(2, 4), 10, rVis.TextColor, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.3, 79)
			makeLabel(chip, string.format("%.1f%%", RARITY_DROP_PCT[rar] or 0), UDim2.new(1, -4, 0, 16), UDim2.fromOffset(2, 22), 12, Color3.new(1, 1, 1), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.4, 79)
		end

		local featured = if cachedBannerState and type(cachedBannerState.FeaturedUnits) == "table" then table.clone(cachedBannerState.FeaturedUnits) else {}
		table.sort(featured, function(a, b)
			return (RARITY_ORDER[a.Rarity] or 1) > (RARITY_ORDER[b.Rarity] or 1)
		end)

		local poolWrap = Instance.new("Frame")
		poolWrap.Position = UDim2.fromOffset(16, 100)
		poolWrap.Size = UDim2.new(1, -32, 0, 186)
		poolWrap.BackgroundTransparency = 1
		poolWrap.ZIndex = 77
		poolWrap.Parent = panel

		local pGrid = Instance.new("UIGridLayout")
		pGrid.FillDirection = Enum.FillDirection.Horizontal
		pGrid.FillDirectionMaxCells = 2
		pGrid.CellSize = UDim2.new(0.5, -5, 0, 56)
		pGrid.CellPadding = UDim2.fromOffset(8, 8)
		pGrid.SortOrder = Enum.SortOrder.LayoutOrder
		pGrid.Parent = poolWrap

		for idx, slot in ipairs(featured) do
			local rVis = UITheme.GetRarityVisual(slot.Rarity)
			local row = makeCardFrame(poolWrap, "PoolUnit_" .. idx, UDim2.new(), UDim2.new(), nil, rVis.Stroke, { IsRainbow = rVis.IsRainbow, PhaseDeg = idx * 55, EnableHoverSnap = true, ZIndex = 78 })
			row.LayoutOrder = idx

			local port = Instance.new("Frame")
			port.Size = UDim2.fromOffset(42, 42)
			port.Position = UDim2.fromOffset(8, 7)
			port.BackgroundTransparency = 1
			port.ZIndex = 79
			port.Parent = row
			pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, port, slot.UnitId, false)

			makeLabel(row, tostring(slot.Name), UDim2.new(1, -60, 0, 20), UDim2.fromOffset(56, 8), 13, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.6, 79)
			makeLabel(row, string.format("%s • %.1f%%", string.upper(tostring(slot.Rarity)), RARITY_DROP_PCT[slot.Rarity] or 0), UDim2.new(1, -60, 0, 16), UDim2.fromOffset(56, 30), 11, rVis.TextColor, Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 1.2, 79)

			UIComponents.BindHoverTooltip(row, function()
				return buildUnitTooltipSpec(row, tostring(slot.UnitId))
			end)
		end

		local secFooter = makeCardFrame(panel, "SecretRatesBar", UDim2.new(1, -32, 0, 44), UDim2.new(0, 16, 1, -56), nil, SECRET_CRIMSON_STROKE, { IsSecret = true, ZIndex = 78 })
		AnimeIcons.CreateImage(secFooter, "Icon_LockClosed", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(18, 18), Tint = SECRET_CRIMSON_STROKE, DropShadow = false, ZIndex = 79 })
		makeLabel(secFooter, "SECRET VAULT (Broly / Kaido / Sukuna) — Earned from Tower Boss Chests & Craft Secret Exchange", UDim2.new(1, -46, 1, 0), UDim2.fromOffset(38, 0), 11, Color3.fromHex("#FFE4E6"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 1.4, 79)
	else
		-- SETTINGS OVERLAY: Skip Summon Animation + Auto-Sell Rarity Filters + Remote Pass Status
		local skipRow = makeCardFrame(panel, "SkipAnimRow", UDim2.new(1, -32, 0, 60), UDim2.fromOffset(16, 52), Color3.fromHex("#0D1018"), themeSpec.GlowColor, { ZIndex = 77 })
		makeLabel(skipRow, "Skip Summon Animation", UDim2.new(0.68, -16, 0, 22), UDim2.fromOffset(14, 10), 15, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.6, 78)
		makeLabel(skipRow, "Instant 0.8s quick reveal instead of full 3.5s showcase.", UDim2.new(0.68, -16, 0, 16), UDim2.fromOffset(14, 34), 11, Color3.fromHex("#94A3B8"), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.1, 78)

		UIComponents.CreateGlossyButton({
			Parent = skipRow,
			Name = "ToggleSkipAnimBtn",
			Text = if skipSummonAnimation then "ON" else "OFF",
			Size = UDim2.fromOffset(96, 36),
			Position = UDim2.new(1, -110, 0.5, -18),
			TextSize = 14,
			Preset = if skipSummonAnimation then "Green" else "DarkTab",
			ZIndex = 79,
			OnActivated = function()
				skipSummonAnimation = not skipSummonAnimation
				refreshStationContent("Banner", true)
			end,
		})

		local autoCard = makeCardFrame(panel, "SettingsAutoSellCard", UDim2.new(1, -32, 0, 146), UDim2.fromOffset(16, 124), Color3.fromHex("#0D1018"), Color3.fromHex("#2D2D3A"), { ZIndex = 77 })
		makeLabel(autoCard, "Auto-Sell Rarity Filters", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(14, 10), 14, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.5, 78)
		makeLabel(autoCard, "Automatically converts checked rarities into coins/shards on roll.", UDim2.new(1, -24, 0, 16), UDim2.fromOffset(14, 34), 11, Color3.fromHex("#94A3B8"), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.1, 78)

		local autoDel = if profile and profile.AutoGacha and profile.AutoGacha.AutoDeleteRarities then profile.AutoGacha.AutoDeleteRarities else {}
		local nAuto = #AUTO_FILTER_RARITIES
		for idx, rar in ipairs(AUTO_FILTER_RARITIES) do
			local enabled = autoDel[rar] == true
			UIComponents.CreateGlossyButton({
				Parent = autoCard,
				Name = "SettingsAutoSell_" .. rar,
				Text = (if enabled then "[X] " else "") .. rar,
				Size = UDim2.new(1 / nAuto, -10, 0, 38),
				Position = UDim2.new((idx - 1) / nAuto, 5, 0, 62),
				TextSize = 11,
				Preset = if enabled then "Red" else "DarkTab",
				ZIndex = 79,
				OnActivated = function()
					local nextMap: { [Types.Rarity]: boolean } = {}
					for _, rKey in ipairs(AUTO_FILTER_RARITIES) do
						nextMap[rKey] = if rKey == rar then (not enabled) else (autoDel[rKey] == true)
					end
					safeInvoke(Remotes.FunctionNames.UpdateAutoGacha, { AutoDeleteRarities = nextMap })
				end,
			})
		end

		local hasRemote = profile ~= nil and profile.OwnedGamepasses ~= nil and profile.OwnedGamepasses.GP_RemoteEggAndMulti == true
		local remoteCard = makeCardFrame(panel, "RemoteStatusRow", UDim2.new(1, -32, 0, 58), UDim2.fromOffset(16, 282), Color3.fromHex("#0D1018"), if hasRemote then Color3.fromHex("#4ADE80") else Color3.fromHex("#38BDF8"), { ZIndex = 77 })
		AnimeIcons.CreateImage(remoteCard, "Store_RemoteSummon", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(32, 32), Tint = Color3.new(1, 1, 1), ZIndex = 78 })
		makeLabel(remoteCard, "Remote Summon & Multi-Roll Pass", UDim2.new(1, -170, 0, 20), UDim2.fromOffset(54, 10), 13, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.4, 78)
		makeLabel(remoteCard, if hasRemote then "UNLOCKED — Summon anywhere & 10x speed active" else "Locked — Walk up to Lobby Banner or buy Pass in Gems & Boosts", UDim2.new(1, -64, 0, 16), UDim2.fromOffset(54, 32), 10, if hasRemote then Color3.fromHex("#4ADE80") else Color3.fromHex("#94A3B8"), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.1, 78)
	end
end

local function buildBannerControls(container: Frame, profile: Types.PlayerProfileData?)
	local themeSpec = BANNER_THEMES[selectedBannerTab] or BANNER_THEMES.Global
	local isSelection = selectedBannerTab == "Selection"

	local layer = Instance.new("Frame")
	layer.Name = "BannerControlsLayer"
	layer.Position = UDim2.fromOffset(0, 0)
	layer.Size = UDim2.fromScale(1, 1)
	layer.BackgroundTransparency = 1
	layer.Active = false
	layer.ClipsDescendants = false
	layer.ZIndex = 56
	layer.Parent = container

	local gems = if profile and profile.Currencies then math.floor(profile.Currencies.Gems or 0) else 0
	local legPity = if profile and profile.PityCounters then (profile.PityCounters.Legendary or 0) else 0
	local mythPity = if profile and profile.PityCounters then (profile.PityCounters.Mythical or 0) else 0
	local legMax = GameConfig.Gacha.PityThresholds.Legendary
	local mythMax = GameConfig.Gacha.PityThresholds.Mythical

	-- RIGHT SIDEBAR: Full-height Gems & Boosts 2-Column Monetization Panel
	buildBannerQuickShop(layer, profile, themeSpec)

	-- STAGE BOTTOM OVERLAY STRIP: Pity Bars + Embedded Gem Pill (matches reference inside bottom of stage)
	local stageFooter = Instance.new("Frame")
	stageFooter.Name = "StageBottomPityAndGems"
	stageFooter.AnchorPoint = Vector2.new(0, 1)
	stageFooter.Position = UDim2.new(0, 12, 1, -(BANNER_BOTTOM_HEIGHT + 16))
	stageFooter.Size = UDim2.new(0.65, -32, 0, 34)
	stageFooter.BackgroundTransparency = 1
	stageFooter.ZIndex = 68
	stageFooter.Parent = layer

	local pityRow = Instance.new("Frame")
	pityRow.Name = "PityBarsRow"
	pityRow.Position = UDim2.fromOffset(0, 2)
	pityRow.Size = UDim2.new(0.73, -10, 1, -2)
	pityRow.BackgroundTransparency = 1
	pityRow.ZIndex = 68
	pityRow.Parent = stageFooter

	local function makePityBar(xScale: number, xOff: number, label: string, cur: number, maxV: number, cStart: Color3, cEnd: Color3)
		local wrap = Instance.new("Frame")
		wrap.Position = UDim2.new(xScale, xOff, 0, 0)
		wrap.Size = UDim2.new(0.5, -5, 1, 0)
		wrap.BackgroundTransparency = 1
		wrap.ZIndex = 68
		wrap.Parent = pityRow

		makeLabel(wrap, label, UDim2.new(0.62, 0, 0, 16), UDim2.fromOffset(0, 0), 11, cStart, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.8, 69)
		makeLabel(wrap, string.format("%d / %d", cur, maxV), UDim2.new(0.38, 0, 0, 16), UDim2.fromScale(0.62, 0), 11, Color3.new(1, 1, 1), Enum.TextXAlignment.Right, Enum.Font.BuilderSansExtraBold, 1.8, 69)

		local track = Instance.new("Frame")
		track.Position = UDim2.fromOffset(0, 19)
		track.Size = UDim2.new(1, 0, 0, 8)
		track.BackgroundColor3 = Color3.fromHex("#06080E")
		track.BackgroundTransparency = 0.08
		track.BorderSizePixel = 0
		track.ClipsDescendants = true
		track.ZIndex = 69
		track.Parent = wrap
		AnimeTheme.AddCorner(track, UDim.new(0.5, 0))
		AnimeTheme.AddGlassStroke(track, Color3.fromHex("#2D3548"), 1.1, 0.15)

		local ratio = math.clamp(if maxV > 0 then cur / maxV else 0, 0, 1)
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(ratio, 1)
		fill.BackgroundColor3 = Color3.new(1, 1, 1)
		fill.BorderSizePixel = 0
		fill.ZIndex = 70
		fill.Parent = track
		AnimeTheme.AddCorner(fill, UDim.new(0.5, 0))
		local fg = Instance.new("UIGradient")
		fg.Color = ColorSequence.new(cEnd, cStart)
		fg.Rotation = 0
		fg.Parent = fill
	end
	makePityBar(0, 0, "Legendary", legPity, legMax, Color3.fromHex("#FACC15"), Color3.fromHex("#D97706"))
	makePityBar(0.5, 5, "Mythical", mythPity, mythMax, Color3.fromHex("#F43F5E"), Color3.fromHex("#9F1239"))

	-- Embedded Gem Pill at bottom-right of stage (matches 4.03K pill in reference)
	local gemPill = Instance.new("Frame")
	gemPill.Name = "GemBalancePill"
	gemPill.AnchorPoint = Vector2.new(1, 0.5)
	gemPill.Position = UDim2.new(1, 0, 0.5, 0)
	gemPill.Size = UDim2.new(0.27, 0, 0, 30)
	gemPill.BackgroundColor3 = Color3.fromHex("#070910")
	gemPill.BackgroundTransparency = 0.06
	gemPill.BorderSizePixel = 0
	gemPill.ClipsDescendants = false
	gemPill.ZIndex = 68
	gemPill.Parent = stageFooter
	AnimeTheme.AddCorner(gemPill, UDim.new(0, 10))
	AnimeTheme.AddGlassStroke(gemPill, themeSpec.GlowColor, 1.5, 0.16)

	AnimeIcons.CreateImage(gemPill, "Summon_GemCrystal", {
		Name = "BannerGemIcon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -4, 0.5, 0),
		Size = UDim2.fromOffset(25, 25),
		DropShadow = true,
		ShowPlaceholderTag = false,
		ZIndex = 70,
	})
	makeLabel(
		gemPill,
		AnimeTheme.FormatNumber(gems),
		UDim2.new(1, -28, 1, 0),
		UDim2.fromOffset(24, 0),
		13,
		Color3.new(1, 1, 1),
		Enum.TextXAlignment.Center,
		Enum.Font.BuilderSansExtraBold,
		1.9,
		70
	)

	-- BOTTOM UNIFIED CONTROL DECK (Single row: Summon 1x | 3x | 10x | Auto-Sell | Rates | Settings)
	local bottomBar = Instance.new("Frame")
	bottomBar.Name = "BannerBottomControlDeck"
	bottomBar.AnchorPoint = Vector2.new(0, 1)
	bottomBar.Position = UDim2.new(0, 0, 1, 0)
	bottomBar.Size = UDim2.new(0.65, -8, 0, BANNER_BOTTOM_HEIGHT)
	bottomBar.BackgroundTransparency = 1
	bottomBar.ClipsDescendants = false
	bottomBar.ZIndex = 58
	bottomBar.Parent = layer

	local cost1 = GameConfig.Gacha.GemCostSingle
	local cost3 = cost1 * 3
	local cost10 = GameConfig.Gacha.GemCostMulti

	local function createDecoratedSummonBtn(
		rollCount: number,
		cost: number,
		posXScale: number,
		widthScale: number,
		topCol: Color3,
		midCol: Color3,
		botCol: Color3,
		rimCol: Color3,
		attachSheen: boolean
	)
		local canAfford = gems >= cost
		local btn = Instance.new("TextButton")
		btn.Name = string.format("SummonBtn_%dx", rollCount)
		btn.Position = UDim2.new(posXScale, 0, 0, 4)
		btn.Size = UDim2.new(widthScale, -5, 0, 48)
		btn.BackgroundTransparency = 1
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.ClipsDescendants = false
		btn.ZIndex = 60
		btn.Parent = bottomBar

		local activeTop = if canAfford then topCol else Color3.fromHex("#252834")
		local activeMid = if canAfford then midCol else Color3.fromHex("#1C1F29")
		local activeBot = if canAfford then botCol else Color3.fromHex("#151821")
		local activeRim = if canAfford then rimCol else Color3.fromHex("#475569")

		-- Layer 1: Outer colored bloom glow
		local outerBloom = Instance.new("Frame")
		outerBloom.Name = "OuterBloom"
		outerBloom.AnchorPoint = Vector2.new(0.5, 0.5)
		outerBloom.Position = UDim2.fromScale(0.5, 0.5)
		outerBloom.Size = UDim2.new(1, 6, 1, 6)
		outerBloom.BackgroundColor3 = activeBot
		outerBloom.BackgroundTransparency = if canAfford then 0.68 else 0.90
		outerBloom.BorderSizePixel = 0
		outerBloom.Active = false
		outerBloom.ZIndex = 59
		outerBloom.Parent = btn
		AnimeTheme.AddCorner(outerBloom, UDim.new(0, 14))

		-- Layer 2: Clipped decorated button face
		local face = Instance.new("Frame")
		face.Name = "Face"
		face.Size = UDim2.fromScale(1, 1)
		face.BackgroundColor3 = Color3.new(1, 1, 1)
		face.BackgroundTransparency = 0.01
		face.BorderSizePixel = 0
		face.ClipsDescendants = true
		face.ZIndex = 60
		face.Parent = btn
		AnimeTheme.AddCorner(face, UDim.new(0, 12))

		local faceGrad = Instance.new("UIGradient")
		faceGrad.Name = "ArtGradient"
		faceGrad.Rotation = 90
		faceGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, activeTop),
			ColorSequenceKeypoint.new(0.52, activeMid),
			ColorSequenceKeypoint.new(1.00, activeBot),
		})
		faceGrad.Parent = face

		-- Subtle decorative arcane pattern inside button
		AnimeIcons.CreateImage(face, "Chrome_HudPattern", {
			Name = "BtnArcanePattern",
			Size = UDim2.fromScale(1, 1),
			TileSize = UDim2.fromOffset(110, 110),
			ImageTransparency = if canAfford then 0.91 else 0.96,
			DropShadow = false,
			ShowPlaceholderTag = false,
			KeepAspectRatio = false,
			ZIndex = 60,
		})

		-- Dark outer contour stroke
		local contour = Instance.new("UIStroke")
		contour.Name = "BtnContour"
		contour.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		contour.LineJoinMode = Enum.LineJoinMode.Round
		contour.Color = Color3.fromHex("#05070D")
		contour.Thickness = 2.2
		contour.Transparency = 0
		contour.Parent = face

		-- Inner luminous 3D glass rim bezel
		local innerBezel = Instance.new("Frame")
		innerBezel.Name = "InnerGlassRim"
		innerBezel.Position = UDim2.fromOffset(2, 2)
		innerBezel.Size = UDim2.new(1, -4, 1, -4)
		innerBezel.BackgroundTransparency = 1
		innerBezel.BorderSizePixel = 0
		innerBezel.Active = false
		innerBezel.ZIndex = 61
		innerBezel.Parent = face
		AnimeTheme.AddCorner(innerBezel, UDim.new(0, 10))
		local rimStroke = Instance.new("UIStroke")
		rimStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		rimStroke.LineJoinMode = Enum.LineJoinMode.Round
		rimStroke.Color = activeRim:Lerp(Color3.new(1, 1, 1), 0.45)
		rimStroke.Thickness = 1.5
		rimStroke.Transparency = 0
		rimStroke.Parent = innerBezel
		local rimGrad = Instance.new("UIGradient")
		rimGrad.Rotation = 90
		rimGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.00, 0.14),
			NumberSequenceKeypoint.new(0.55, 0.55),
			NumberSequenceKeypoint.new(1.00, 0.25),
		})
		rimGrad.Parent = rimStroke

		-- Curved upper glossy specular highlight
		local topGloss = Instance.new("Frame")
		topGloss.Name = "TopSpecularArc"
		topGloss.Position = UDim2.fromOffset(4, 3)
		topGloss.Size = UDim2.new(1, -8, 0.44, 0)
		topGloss.BackgroundColor3 = Color3.new(1, 1, 1)
		topGloss.BackgroundTransparency = 0
		topGloss.BorderSizePixel = 0
		topGloss.Active = false
		topGloss.ZIndex = 61
		topGloss.Parent = face
		AnimeTheme.AddCorner(topGloss, UDim.new(0, 9))
		local tg = Instance.new("UIGradient")
		tg.Rotation = 90
		tg.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.00, if canAfford then 0.42 else 0.72),
			NumberSequenceKeypoint.new(0.55, 0.84),
			NumberSequenceKeypoint.new(1.00, 1.00),
		})
		tg.Parent = topGloss

		-- Clean summon CTA face without decorative Unicode sparkle glyphs (anti-slop)

		-- Label ("Summon 1x / 3x / 10x" kept on one line via non-breaking space)
		local lbl = makeLabel(
			face,
			string.format("Summon\194\160%dx", rollCount),
			UDim2.new(0.54, -4, 1, 0),
			UDim2.fromOffset(7, 0),
			13,
			if canAfford then Color3.new(1, 1, 1) else Color3.fromHex("#94A3B8"),
			Enum.TextXAlignment.Left,
			Enum.Font.BuilderSansExtraBold,
			2.2,
			64
		)
		AnimeTheme.ApplyBoldItalicFont(lbl)
		AnimeTheme.ApplyTextConstraint(lbl, 7, 13)

		-- Embedded dark glossy cost pill on right side
		local costWrap = Instance.new("Frame")
		costWrap.Name = "EmbeddedCostPill"
		costWrap.AnchorPoint = Vector2.new(1, 0.5)
		costWrap.Position = UDim2.new(1, -6, 0.5, 0)
		costWrap.Size = UDim2.new(0.42, -4, 0, 26)
		costWrap.BackgroundColor3 = Color3.fromHex("#06080F")
		costWrap.BackgroundTransparency = 0.12
		costWrap.BorderSizePixel = 0
		costWrap.ZIndex = 64
		costWrap.Parent = face
		AnimeTheme.AddCorner(costWrap, UDim.new(0, 8))
		AnimeTheme.AddGlassStroke(costWrap, if canAfford then activeRim else Color3.fromHex("#334155"), 1.2, 0.25)

		makeLabel(
			costWrap,
			tostring(cost),
			UDim2.new(1, -22, 1, 0),
			UDim2.fromOffset(4, 0),
			12,
			if canAfford then Color3.new(1, 1, 1) else Color3.fromHex("#F87171"),
			Enum.TextXAlignment.Center,
			Enum.Font.BuilderSansExtraBold,
			1.9,
			65
		)
		AnimeIcons.CreateImage(costWrap, "Summon_GemCrystal", {
			Name = "CostGemIcon",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -3, 0.5, 0),
			Size = UDim2.fromOffset(17, 17),
			DropShadow = false,
			ShowPlaceholderTag = false,
			ZIndex = 65,
		})

		AnimeTheme.AttachInteractiveButton(btn, {
			Stroke = rimStroke,
			HoverScale = 1.03,
			PressScale = 0.95,
			EnableGlowSweep = false,
			SnapWhiteHover = canAfford,
			PlaySFXOnClick = true,
		})

		if canAfford then
			local baseSeq = faceGrad.Color
			local hoverSeq = ColorSequence.new({
				ColorSequenceKeypoint.new(0.00, activeTop:Lerp(Color3.new(1, 1, 1), 0.16)),
				ColorSequenceKeypoint.new(0.52, activeMid:Lerp(Color3.new(1, 1, 1), 0.20)),
				ColorSequenceKeypoint.new(1.00, activeBot:Lerp(Color3.new(1, 1, 1), 0.24)),
			})
			btn.MouseEnter:Connect(function()
				faceGrad.Color = hoverSeq
				TweenService:Create(outerBloom, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					BackgroundTransparency = 0.48,
				}):Play()
			end)
			btn.MouseLeave:Connect(function()
				faceGrad.Color = baseSeq
				TweenService:Create(outerBloom, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					BackgroundTransparency = 0.72,
				}):Play()
			end)
			if attachSheen then
				AnimeTheme.AttachBreathingCTA(btn, true)
				LivingUIMotion.AttachSpecularSheen(face, 3.2, 0.28)
			end
		end

		btn.Activated:Connect(function()
			AnimeTheme.EmitSparkBurst(btn, activeRim)
			executeBannerRoll(rollCount)
		end)
	end

	if isSelection then
		createDecoratedSummonBtn(
			1, cost1, 0.000, 0.255,
			Color3.fromHex("#BE185D"), Color3.fromHex("#EC4899"), Color3.fromHex("#F9A8D4"),
			Color3.fromHex("#F472B6"), false
		)
		createDecoratedSummonBtn(
			3, cost3, 0.255, 0.255,
			Color3.fromHex("#7E22CE"), Color3.fromHex("#A855F7"), Color3.fromHex("#E879F9"),
			Color3.fromHex("#D946EF"), false
		)
		createDecoratedSummonBtn(
			10, cost10, 0.510, 0.275,
			Color3.fromHex("#B91C50"), Color3.fromHex("#EA5ABC"), Color3.fromHex("#FDBA74"),
			Color3.fromHex("#F9A8D4"), true
		)
	else
		createDecoratedSummonBtn(
			1, cost1, 0.000, 0.255,
			Color3.fromHex("#0B5ED7"), Color3.fromHex("#1D9BF0"), Color3.fromHex("#67E8F9"),
			Color3.fromHex("#5CE1FF"), false
		)
		createDecoratedSummonBtn(
			3, cost3, 0.255, 0.255,
			Color3.fromHex("#5B21B6"), Color3.fromHex("#8B5CF6"), Color3.fromHex("#D8B4FE"),
			Color3.fromHex("#C084FC"), false
		)
		createDecoratedSummonBtn(
			10, cost10, 0.510, 0.275,
			Color3.fromHex("#B45309"), Color3.fromHex("#EAB308"), Color3.fromHex("#FEF08A"),
			Color3.fromHex("#FDE047"), true
		)
	end

	-- Auto-Sell moved into Summon Settings overlay to keep bottom bar spacious & uncluttered
	local autoDel = if profile and profile.AutoGacha and profile.AutoGacha.AutoDeleteRarities then profile.AutoGacha.AutoDeleteRarities else {}
	local activeAutoSellCount = 0
	for _, rar in ipairs(AUTO_FILTER_RARITIES) do
		if autoDel[rar] == true then
			activeAutoSellCount += 1
		end
	end

	-- Shared helper for Glossy Dark-Metallic Rates & Settings buttons (matches reference bottom-right pills)
	local function createBottomUtilityBtn(name: string, posX: number, wScale: number, wOff: number, isActive: boolean, activeTop: Color3, activeBot: Color3): (TextButton, Frame)
		local uBtn = Instance.new("TextButton")
		uBtn.Name = name
		uBtn.Position = UDim2.new(posX, 0, 0, 4)
		uBtn.Size = UDim2.new(wScale, wOff, 0, 48)
		uBtn.BackgroundTransparency = 1
		uBtn.BorderSizePixel = 0
		uBtn.AutoButtonColor = false
		uBtn.Text = ""
		uBtn.ClipsDescendants = false
		uBtn.ZIndex = 60
		uBtn.Parent = bottomBar

		local face = Instance.new("Frame")
		face.Name = "Face"
		face.Size = UDim2.fromScale(1, 1)
		face.BackgroundColor3 = Color3.new(1, 1, 1)
		face.BackgroundTransparency = 0.02
		face.BorderSizePixel = 0
		face.ClipsDescendants = true
		face.ZIndex = 60
		face.Parent = uBtn
		AnimeTheme.AddCorner(face, UDim.new(0, 12))

		local fg = Instance.new("UIGradient")
		fg.Rotation = 90
		fg.Color = if isActive
			then ColorSequence.new(activeTop, activeBot)
			else ColorSequence.new(Color3.fromHex("#252B3D"), Color3.fromHex("#0E121B"))
		fg.Parent = face

		local contour = Instance.new("UIStroke")
		contour.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		contour.LineJoinMode = Enum.LineJoinMode.Round
		contour.Color = if isActive then activeBot:Lerp(Color3.new(1, 1, 1), 0.3) else Color3.fromHex("#CBD5E1")
		contour.Thickness = 1.8
		contour.Transparency = 0.12
		contour.Parent = face

		local uGloss = Instance.new("Frame")
		uGloss.Position = UDim2.fromOffset(3, 2)
		uGloss.Size = UDim2.new(1, -6, 0.44, 0)
		uGloss.BackgroundColor3 = Color3.new(1, 1, 1)
		uGloss.BackgroundTransparency = 0
		uGloss.BorderSizePixel = 0
		uGloss.Active = false
		uGloss.ZIndex = 61
		uGloss.Parent = face
		AnimeTheme.AddCorner(uGloss, UDim.new(0, 9))
		local ugg = Instance.new("UIGradient")
		ugg.Rotation = 90
		ugg.Transparency = NumberSequence.new(0.68, 1)
		ugg.Parent = uGloss

		AnimeTheme.AttachInteractiveButton(uBtn, {
			Stroke = contour,
			HoverScale = 1.04,
			PressScale = 0.95,
			EnableGlowSweep = false,
			SnapWhiteHover = true,
			PlaySFXOnClick = true,
		})
		return uBtn, face
	end

	-- Item 4: Rates Button (spacious)
	local ratesActive = bannerOverlayMode == "Rates"
	local ratesBtn, ratesFace = createBottomUtilityBtn(
		"BannerRatesBtn",
		0.785,
		0.125,
		-5,
		ratesActive,
		Color3.fromHex("#D97706"),
		Color3.fromHex("#FDE047")
	)
	local ratesLbl = makeLabel(
		ratesFace,
		"Rates",
		UDim2.new(1, -8, 1, 0),
		UDim2.fromOffset(4, 0),
		14,
		Color3.new(1, 1, 1),
		Enum.TextXAlignment.Center,
		Enum.Font.BuilderSansExtraBold,
		2.0,
		63
	)
	AnimeTheme.ApplyBoldItalicFont(ratesLbl)
	ratesBtn.Activated:Connect(function()
		AnimeTheme.EmitSparkBurst(ratesBtn, Color3.fromHex("#FACC15"))
		bannerOverlayMode = if bannerOverlayMode == "Rates" then "None" else "Rates"
		refreshStationContent("Banner", true)
	end)

	-- Item 5: Settings Gear Button (Houses Skip Anim + Auto-Sell Filters, shows active count badge)
	local settingsActive = bannerOverlayMode == "Settings"
	local settingsBtn, settingsFace = createBottomUtilityBtn(
		"BannerSettingsBtn",
		0.910,
		0.090,
		0,
		settingsActive,
		Color3.fromHex("#0284C7"),
		Color3.fromHex("#5CE1FF")
	)
	AnimeIcons.CreateImage(settingsFace, "Settings", {
		Name = "SettingsGearIcon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(24, 24),
		DropShadow = true,
		ShowPlaceholderTag = false,
		ZIndex = 63,
	})
	if activeAutoSellCount > 0 then
		local countBadge = Instance.new("Frame")
		countBadge.Name = "AutoSellActiveBadge"
		countBadge.AnchorPoint = Vector2.new(1, 0)
		countBadge.Position = UDim2.new(1, 3, 0, -4)
		countBadge.Size = UDim2.fromOffset(18, 18)
		countBadge.BackgroundColor3 = Color3.fromHex("#EF4444")
		countBadge.BorderSizePixel = 0
		countBadge.ZIndex = 66
		countBadge.Parent = settingsBtn
		AnimeTheme.AddCorner(countBadge, UDim.new(0.5, 0))
		AnimeTheme.AddGlassStroke(countBadge, Color3.fromHex("#FCA5A5"), 1.3, 0.1)
		makeLabel(countBadge, tostring(activeAutoSellCount), UDim2.fromScale(1, 1), UDim2.new(), 10, Color3.new(1, 1, 1), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.3, 67)
	end
	settingsBtn.Activated:Connect(function()
		AnimeTheme.EmitSparkBurst(settingsBtn, Color3.fromHex("#5CE1FF"))
		bannerOverlayMode = if bannerOverlayMode == "Settings" then "None" else "Settings"
		refreshStationContent("Banner", true)
	end)
	UIComponents.BindHoverTooltip(settingsBtn, function(): UIComponents.HoverTooltipSpec
		local autoStatus = if activeAutoSellCount > 0
			then string.format("Auto-Sell: %d active", activeAutoSellCount)
			else "Auto-Sell: OFF"
		return {
			Owner = settingsBtn,
			Title = "Summon Settings",
			Subtitle = string.format("%s  |  %s", if skipSummonAnimation then "Skip Anim: ON" else "Skip Anim: OFF", autoStatus),
			SubtitleColor = Color3.fromHex("#5CE1FF"),
			Description = "Toggle Skip Summon Animation, Auto-Sell Rarity filters, and Remote Pass status.",
			IconKey = "Settings",
			AccentColor = Color3.fromHex("#5CE1FF"),
			FooterText = "Click to open Summon Settings",
		}
	end)

	buildBannerSubOverlay(layer, profile, themeSpec)
end

local function buildBannerStation(container: Frame, profile: Types.PlayerProfileData?)
	local featured = if cachedBannerState and type(cachedBannerState.FeaturedUnits) == "table" then cachedBannerState.FeaturedUnits else nil
	local heroKey = selectedBannerTab .. "|loading"
	if featured then
		local ids: { string } = {}
		for _, s in ipairs(featured) do
			table.insert(ids, tostring(s.UnitId))
		end
		heroKey = selectedBannerTab .. "|" .. tostring(cachedBannerState.HourId or "") .. "|" .. table.concat(ids, ",")
	end

	local existingHero = container:FindFirstChild("BannerHeroLayer")
	if existingHero and bannerHeroKey == heroKey then
		-- Keep the live 3D stage & top tabs; only rebuild controls / quick-shop / overlays
		local oldCtrl = container:FindFirstChild("BannerControlsLayer")
		if oldCtrl then
			oldCtrl:Destroy()
		end
	else
		clearChildren(container)
		bannerCountdownLabel = nil
		bannerTimerFill = nil
		bannerHeroKey = heroKey
		buildBannerTabs(container)
		buildBannerHero(container, featured)
	end

	if not featured and not bannerSyncInFlight then
		bannerSyncInFlight = true
		task.spawn(function()
			local ok, bState = safeInvoke(Remotes.FunctionNames.GetBannerState)
			bannerSyncInFlight = false
			if ok and type(bState) == "table" then
				cachedBannerState = bState
				bannerSyncClock = os.clock()
				if modalShell and modalShell.IsOpen() and currentStation == "Banner" then
					refreshStationContent("Banner", true)
				end
			end
		end)
	end

	buildBannerControls(container, profile)
end

-- ============================================================================
-- STATION 2: SOUL TOWER (GLOBAL SHARED LEVEL 1 -> 60)
-- ============================================================================
local function buildSoulTowerStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local curLv = if profile then math.max(1, math.floor(profile.SoulTowerLevel or 1)) else 1
	local maxLv = GameConfig.ServerLimits.MaxSoulTowerLevel or 60
	local coinHave = if profile and profile.Currencies then math.floor(profile.Currencies.TowerCoin or 0) else 0

	local topCard = makeCardFrame(container, "SoulHero", UDim2.new(1, 0, 0, 126), UDim2.fromOffset(0, 0), AnimeTheme.Colors.DeepSlate, Color3.fromHex("#5CE1FF"), { EnableHoverSnap = false })
	makeLabel(topCard, "SOUL TOWER  |  GLOBAL SQUAD LEVELING", UDim2.new(1, -24, 0, 26), UDim2.fromOffset(14, 10), 18, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.9)
	makeLabel(topCard, "Upgrading Soul Tower strengthens EVERY Unit in your account simultaneously!", UDim2.new(1, -24, 0, 18), UDim2.fromOffset(14, 38), 12, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)

	local multNow = StatCalculator.GetLevelMultiplier(curLv, "A")
	local multNext = StatCalculator.GetLevelMultiplier(math.min(maxLv, curLv + 1), "A")
	makeLabel(topCard, string.format("Current Global Level: Lv. %d / %d   (%.2fx Potential Growth)", curLv, maxLv, multNow), UDim2.new(1, -24, 0, 22), UDim2.fromOffset(14, 68), 15, Color3.fromRGB(103, 232, 249), Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.6)
	if curLv < maxLv then
		makeLabel(topCard, string.format("Next Level (Lv. %d): %.2fx Multiplier  |  Applies to Tower, Evo Requirements & Mine Units", curLv + 1, multNext), UDim2.new(1, -24, 0, 18), UDim2.fromOffset(14, 94), 12, Color3.fromRGB(74, 222, 128), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)
	end

	local midPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(1, 0, 0, 188), UDim2.fromOffset(0, 136))
	makeLabel(midPanel, "KEY MILESTONES & BOSS BREAKTHROUGHS", UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 8), 14, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.6)

	local milestones = {
		{ Lv = 15, Note = "Breakthrough Lv.15: Requires 2x Saiyan Core (Tower Floor 15 Boss)" },
		{ Lv = 30, Note = "Breakthrough Lv.30: Unlocks Stage-1 Evolutions! Requires 3x Haki Crystal (Floor 30 Boss)" },
		{ Lv = 45, Note = "Breakthrough Lv.45: Unlocks Stage-2 Evo2 Awakenings! Requires 4x Cursed Finger (Floor 45 Boss)" },
		{ Lv = 60, Note = "Mastery Lv.60: Maximum Global Power unlocked for Endgame Floor 60 Boss" },
	}
	for i, m in ipairs(milestones) do
		local reached = curLv >= m.Lv
		local isTopMilestone = m.Lv == 60
		local mCard = makeCardFrame(
			midPanel,
			"Milestone_" .. tostring(m.Lv),
			UDim2.new(1, -20, 0, 30),
			UDim2.fromOffset(10, 36 + (i - 1) * 35),
			nil,
			if reached then Color3.fromHex("#4ADE80") elseif isTopMilestone then Color3.fromHex("#5CE1FF") else AnimeTheme.Colors.Divider,
			{ Iridescent = isTopMilestone, PhaseDeg = i * 45, EnableHoverSnap = true, ZIndex = 55 }
		)
		makeLabel(
			mCard,
			(if reached then "[DONE] " else "[LOCK] ") .. m.Note,
			UDim2.new(1, -18, 1, 0),
			UDim2.fromOffset(10, 0),
			12,
			if reached then Color3.fromRGB(74, 222, 128) else UITheme.Colors.TextMuted,
			Enum.TextXAlignment.Left,
			UITheme.Fonts.Secondary,
			1.4,
			57
		)
	end

	local botPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(1, 0, 1, -334), UDim2.fromOffset(0, 334))
	if curLv >= maxLv then
		makeLabel(botPanel, "SOUL TOWER AT MAXIMUM LEVEL 60!", UDim2.fromScale(1, 1), UDim2.new(), 20, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.0)
	else
		local coinNeed, matId, matNeed = GameConfig.SoulTower.GetUpgradeCost(curLv)
		local matHave = if matId and profile and profile.Materials then (profile.Materials[matId] or 0) else 0
		local okCoin = coinHave >= coinNeed
		local okMat = (matId == nil) or (matHave >= matNeed)
		local canUp = okCoin and okMat

		local reqText = string.format("Cost: %s / %s TowerCoin", AnimeTheme.FormatCompact(coinHave), AnimeTheme.FormatCompact(coinNeed))
		if matId then
			reqText ..= string.format("   +   %s: %d / %d", matId, matHave, matNeed)
		end
		makeLabel(botPanel, reqText, UDim2.new(1, -24, 0, 26), UDim2.fromOffset(12, 14), 15, if canUp then UITheme.Colors.TextGold else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.6)

		attachSparkCTA(UIComponents.CreateGlossyButton({
			Parent = botPanel,
			Text = string.format("ASCEND SOUL TOWER -> LV.%d", curLv + 1),
			Size = UDim2.new(0.6, 0, 0, 48),
			Position = UDim2.new(0.2, 0, 0, 50),
			TextSize = 17,
			Preset = if canUp then "HoloEvolve" else "DisabledGrey",
			OnActivated = function()
				local ok, res = safeInvoke(Remotes.FunctionNames.UpgradeSoulTower)
				if ok and type(res) == "table" then
					UIComponents.ShowToast(res.Message or (if res.Success then "Soul Tower upgraded!" else "Upgrade failed."), if res.Success then "Success" else "Warning")
				end
			end,
		}), AnimeTheme.Colors.Store.Neon, canUp)
	end
end

-- ============================================================================
-- STATION 3: EVOLUTION ALTAR
-- ============================================================================
local function buildEvolutionStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local soulLv = if profile then math.max(1, profile.SoulTowerLevel or 1) else 1
	local leftPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.42, -6, 1, 0), UDim2.fromOffset(0, 0))
	local rightPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.58, -6, 1, 0), UDim2.new(0.42, 6, 0, 0))

	makeLabel(leftPanel, "Evolvable Units", UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 8), 15, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.8)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -12, 1, -40)
	scroll.Position = UDim2.fromOffset(6, 34)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ZIndex = 55
	scroll.Parent = leftPanel
	AnimeTheme.StyleScrollingFrame(scroll)
	local sPad = Instance.new("UIPadding")
	sPad.PaddingTop = UDim.new(0, 6)
	sPad.PaddingLeft = UDim.new(0, 10)
	sPad.PaddingRight = UDim.new(0, 10)
	sPad.PaddingBottom = UDim.new(0, 8)
	sPad.Parent = scroll
	local listLayout = Instance.new("UIListLayout")
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, 6)
	listLayout.Parent = scroll

	local unitsList: { Types.UnitInstance } = {}
	if profile then
		for _, u in pairs(profile.Units) do
			local def = GameConfig.Units[u.UnitId]
			if def and def.EvolvesTo then
				table.insert(unitsList, u)
			end
		end
	end
	table.sort(unitsList, function(a, b)
		if a.Potential == "S" and b.Potential ~= "S" then
			return true
		elseif b.Potential == "S" and a.Potential ~= "S" then
			return false
		end
		return a.GUID < b.GUID
	end)

	if not selectedEvoUnitGUID or not (profile and profile.Units[selectedEvoUnitGUID]) then
		selectedEvoUnitGUID = if #unitsList > 0 then unitsList[1].GUID else nil
	end

	for idx, u in ipairs(unitsList) do
		local def = GameConfig.Units[u.UnitId]
		local rVis = UITheme.GetRarityVisual(def.Rarity)
		local isSel = (selectedEvoUnitGUID == u.GUID)
		local isSecret = def.Rarity == "Secret"
		local row = makeCardFrame(
			scroll,
			u.GUID,
			UDim2.new(1, -6, 0, 54),
			UDim2.new(),
			if isSel then AnimeTheme.Colors.DeepSlate else AnimeTheme.Colors.CardBg,
			if isSel then UITheme.Colors.ActiveCyanUnderline else rVis.Stroke,
			{
				IsSecret = isSecret and not isSel,
				IsRainbow = (not isSel) and (not isSecret) and rVis.IsRainbow,
				PhaseDeg = (idx - 1) * 70,
				EnableHoverSnap = true,
			}
		)
		row.LayoutOrder = idx

		local pFrame = Instance.new("Frame")
		pFrame.Size = UDim2.fromOffset(42, 42)
		pFrame.Position = UDim2.fromOffset(6, 6)
		pFrame.BackgroundTransparency = 1
		pFrame.ZIndex = 56
		pFrame.Parent = row
		PortraitAndIconRenderer.AttachUnitBustPortrait(pFrame, u.UnitId, false)

		makeLabel(row, def.Name, UDim2.new(1, -120, 0, 20), UDim2.fromOffset(54, 6), 14, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.7)
		makeLabel(row, string.format("Soul Lv.%d | Pot: %s", soulLv, u.Potential), UDim2.new(1, -120, 0, 18), UDim2.fromOffset(54, 28), 12, if u.Potential == "S" then UITheme.PotentialColors.S else UITheme.Colors.TextMuted, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)

		UIComponents.CreateGlossyButton({
			Parent = row,
			Text = if isSel then "Selected" else "Pick",
			Size = UDim2.fromOffset(68, 32),
			Position = UDim2.new(1, -74, 0.5, -16),
			TextSize = 12,
			Preset = if isSel then "Cyan" else "DarkTab",
			OnActivated = function()
				selectedEvoUnitGUID = u.GUID
				refreshStationContent("Evolution")
			end,
		})

		UIComponents.BindHoverTooltip(row, function()
			return buildUnitTooltipSpec(row, u.UnitId, {
				FooterOverride = string.format("Potential: %s  |  Evolves to %s", u.Potential, if def.EvolvesTo and GameConfig.Units[def.EvolvesTo] then GameConfig.Units[def.EvolvesTo].Name else "Awakened"),
			})
		end)
	end

	local selUnit = if profile and selectedEvoUnitGUID then profile.Units[selectedEvoUnitGUID] else nil
	local selDef = if selUnit then GameConfig.Units[selUnit.UnitId] else nil
	local evoDef = if selDef and selDef.EvolvesTo then GameConfig.Units[selDef.EvolvesTo] else nil

	if not selUnit or not selDef or not evoDef then
		local emptyLbl = makeLabel(rightPanel, "Select an evolvable Hero on the left (requires Soul Lv.30/45 + Potential S).", UDim2.new(1, -24, 0, 48), UDim2.fromOffset(12, 160), 15, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.5)
		emptyLbl.TextWrapped = true
		return
	end

	makeLabel(rightPanel, "EVOLUTION PREVIEW", UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 10), 18, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.0)

	local curPort = Instance.new("Frame")
	curPort.Size = UDim2.fromOffset(140, 150)
	curPort.Position = UDim2.fromOffset(36, 52)
	curPort.BackgroundTransparency = 1
	curPort.ZIndex = 56
	curPort.Parent = rightPanel
	PortraitAndIconRenderer.AttachFullBodyInspectorRig(curPort, selUnit.UnitId, selDef.IsEvolvedForm == true, selUnit.Potential)

	makeLabel(rightPanel, ">>>", UDim2.fromOffset(60, 40), UDim2.fromOffset(210, 110), 26, UITheme.Colors.ActiveCyanUnderline, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.5)

	local nextPort = Instance.new("Frame")
	nextPort.Size = UDim2.fromOffset(140, 150)
	nextPort.Position = UDim2.new(1, -176, 0, 52)
	nextPort.BackgroundTransparency = 1
	nextPort.ZIndex = 56
	nextPort.Parent = rightPanel
	PortraitAndIconRenderer.AttachFullBodyInspectorRig(nextPort, evoDef.Id, true, selUnit.Potential)

	makeLabel(rightPanel, selDef.Name, UDim2.fromOffset(160, 22), UDim2.fromOffset(26, 206), 14, UITheme.Colors.TextWhite, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.7)
	makeLabel(rightPanel, evoDef.Name, UDim2.fromOffset(160, 22), UDim2.new(1, -186, 0, 206), 14, Color3.fromRGB(103, 232, 249), Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.7)

	local reqSoulLv = if selDef.IsEvolvedForm then 45 else 30
	local matId = selDef.EvolutionMaterial or "SaiyanCore"
	local matNeed = selDef.EvolutionMaterialCount or 5
	local coinNeed = selDef.EvolutionCoinCost or 35000
	local matHave = if profile and profile.Materials then (profile.Materials[matId] or 0) else 0
	local coinHave = if profile and profile.Currencies then (profile.Currencies.TowerCoin or 0) else 0

	local reqBox = makeCardFrame(rightPanel, "ReqBox", UDim2.new(1, -24, 0, 110), UDim2.fromOffset(12, 238), UITheme.Colors.ModalInnerDark, UITheme.Colors.RecessedBorder, { EnableHoverSnap = false })
	local okLv = soulLv >= reqSoulLv
	local okPot = selUnit.Potential == "S"
	local okMat = matHave >= matNeed
	local okCoin = coinHave >= coinNeed

	makeLabel(reqBox, string.format("1. Soul Tower Level: %d / %d", soulLv, reqSoulLv), UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 8), 13, if okLv then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)
	makeLabel(reqBox, string.format("2. Potential: %s (Requires S)", selUnit.Potential), UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 32), 13, if okPot then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)
	makeLabel(reqBox, string.format("3. Material (%s): %d / %d", matId, matHave, matNeed), UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 56), 13, if okMat then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)
	makeLabel(reqBox, string.format("4. TowerCoin: %s / %s", UIComponents.FormatCompact(coinHave), UIComponents.FormatCompact(coinNeed)), UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 80), 13, if okCoin then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)

	local canEvo = okLv and okPot and okMat and okCoin
	attachSparkCTA(UIComponents.CreateGlossyButton({
		Parent = rightPanel,
		Text = "EVOLVE UNIT",
		Size = UDim2.new(1, -40, 0, 46),
		Position = UDim2.fromOffset(20, 358),
		TextSize = 18,
		Preset = if canEvo then "HoloEvolve" else "DisabledGrey",
		OnActivated = function()
			local ok, res = safeInvoke(Remotes.FunctionNames.EvolveUnit, selUnit.GUID)
			if ok and res then
				UIComponents.ShowToast(res.Message or (if res.Success then "Evolution complete!" else "Evolution failed."), if res.Success then "Success" else "Error")
				if res.Success and res.NewUnitId then
					WorldStationModalsUI.PlaySummonCutscene(res.NewUnitId, evoDef.Rarity, selUnit.Potential)
				end
			end
		end,
	}), AnimeTheme.Colors.Achievements.Neon, canEvo)
end

-- ============================================================================
-- STATION 4: POTENTIAL TRANSFER
-- ============================================================================
local function buildPotentialTransferStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local soulLv = if profile then math.max(1, profile.SoulTowerLevel or 1) else 1
	local leftPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.48, -6, 1, 0), UDim2.fromOffset(0, 0))
	local rightPanel = UIComponents.CreateRecessedPanel(container, UDim2.new(0.52, -6, 1, 0), UDim2.new(0.48, 6, 0, 0))

	makeLabel(leftPanel, "1. Select Source & Target Heroes", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 8), 14, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.7)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -12, 1, -40)
	scroll.Position = UDim2.fromOffset(6, 34)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ZIndex = 55
	scroll.Parent = leftPanel
	AnimeTheme.StyleScrollingFrame(scroll)
	local sPad = Instance.new("UIPadding")
	sPad.PaddingTop = UDim.new(0, 6)
	sPad.PaddingLeft = UDim.new(0, 10)
	sPad.PaddingRight = UDim.new(0, 10)
	sPad.PaddingBottom = UDim.new(0, 8)
	sPad.Parent = scroll
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = scroll

	local unlockedUnits: { Types.UnitInstance } = {}
	if profile then
		for _, u in pairs(profile.Units) do
			if not u.IsLocked then
				table.insert(unlockedUnits, u)
			end
		end
	end
	table.sort(unlockedUnits, function(a, b)
		return a.Potential > b.Potential
	end)

	for idx, u in ipairs(unlockedUnits) do
		local def = GameConfig.Units[u.UnitId]
		if def then
			local rVis = UITheme.GetRarityVisual(def.Rarity)
			local isSrc = (selectedTransferSourceGUID == u.GUID)
			local isTgt = (selectedTransferTargetGUID == u.GUID)
			local isSecret = def.Rarity == "Secret"
			local row = makeCardFrame(
				scroll,
				u.GUID,
				UDim2.new(1, -6, 0, 48),
				UDim2.new(),
				AnimeTheme.Colors.CardBg,
				if isSrc then Color3.fromRGB(250, 204, 21) elseif isTgt then Color3.fromRGB(34, 211, 238) else rVis.Stroke,
				{
					IsSecret = isSecret and not isSrc and not isTgt,
					IsRainbow = (not isSrc) and (not isTgt) and (not isSecret) and rVis.IsRainbow,
					PhaseDeg = (idx - 1) * 65,
					EnableHoverSnap = true,
				}
			)
			row.LayoutOrder = idx

			local pBox = Instance.new("Frame")
			pBox.Size = UDim2.fromOffset(38, 38)
			pBox.Position = UDim2.fromOffset(6, 5)
			pBox.BackgroundTransparency = 1
			pBox.ZIndex = 56
			pBox.Parent = row
			PortraitAndIconRenderer.AttachUnitBustPortrait(pBox, u.UnitId, false)

			makeLabel(row, string.format("%s [%s]", def.Name, def.Rarity), UDim2.new(1, -200, 0, 20), UDim2.fromOffset(50, 4), 13, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.6)
			makeLabel(row, string.format("Soul Lv.%d | Potential: %s", soulLv, u.Potential), UDim2.new(1, -200, 0, 16), UDim2.fromOffset(50, 26), 11, UITheme.PotentialColors[u.Potential] or UITheme.Colors.TextMuted, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)

			UIComponents.CreateGlossyButton({
				Parent = row,
				Text = if isSrc then "SRC*" else "Src",
				Size = UDim2.fromOffset(62, 30),
				Position = UDim2.new(1, -134, 0.5, -15),
				TextSize = 12,
				Preset = if isSrc then "Gold" else "DarkTab",
				OnActivated = function()
					if selectedTransferTargetGUID == u.GUID then
						selectedTransferTargetGUID = nil
					end
					selectedTransferSourceGUID = u.GUID
					refreshStationContent("PotentialTransfer")
				end,
			})

			UIComponents.CreateGlossyButton({
				Parent = row,
				Text = if isTgt then "TGT*" else "Tgt",
				Size = UDim2.fromOffset(62, 30),
				Position = UDim2.new(1, -68, 0.5, -15),
				TextSize = 12,
				Preset = if isTgt then "Cyan" else "DarkTab",
				OnActivated = function()
					if selectedTransferSourceGUID == u.GUID then
						selectedTransferSourceGUID = nil
					end
					selectedTransferTargetGUID = u.GUID
					refreshStationContent("PotentialTransfer")
				end,
			})
		end
	end

	makeLabel(rightPanel, "POTENTIAL TRANSFER", UDim2.new(1, -20, 0, 28), UDim2.fromOffset(10, 12), 18, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.0)
	local descLbl = makeLabel(rightPanel, "Transfer Potential from Source to Target of the same rarity (Source will be consumed).", UDim2.new(1, -24, 0, 36), UDim2.fromOffset(12, 42), 12, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4)
	descLbl.TextWrapped = true

	local srcUnit = if profile and selectedTransferSourceGUID then profile.Units[selectedTransferSourceGUID] else nil
	local tgtUnit = if profile and selectedTransferTargetGUID then profile.Units[selectedTransferTargetGUID] else nil
	local srcDef = if srcUnit then GameConfig.Units[srcUnit.UnitId] else nil
	local tgtDef = if tgtUnit then GameConfig.Units[tgtUnit.UnitId] else nil

	local srcCard = makeCardFrame(rightPanel, "SrcSlot", UDim2.new(0.44, 0, 0, 150), UDim2.fromOffset(14, 92), UITheme.Colors.ModalInnerDark, Color3.fromRGB(250, 204, 21))
	local tgtCard = makeCardFrame(rightPanel, "TgtSlot", UDim2.new(0.44, 0, 0, 150), UDim2.new(0.56, -14, 0, 92), UITheme.Colors.ModalInnerDark, Color3.fromRGB(34, 211, 238))

	makeLabel(srcCard, "SOURCE (Consume)", UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 6), 11, Color3.fromRGB(250, 204, 21), Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.5)
	if srcUnit and srcDef then
		local p = Instance.new("Frame")
		p.Size = UDim2.fromOffset(80, 80)
		p.AnchorPoint = Vector2.new(0.5, 0)
		p.Position = UDim2.new(0.5, 0, 0, 26)
		p.BackgroundTransparency = 1
		p.ZIndex = 56
		p.Parent = srcCard
		PortraitAndIconRenderer.AttachUnitBustPortrait(p, srcUnit.UnitId, false)
		makeLabel(srcCard, string.format("%s (%s)", srcDef.Name, srcUnit.Potential), UDim2.new(1, -10, 0, 22), UDim2.fromOffset(5, 114), 13, UITheme.Colors.TextWhite, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.6)
	else
		makeLabel(srcCard, "Not selected", UDim2.new(1, -10, 0, 22), UDim2.fromOffset(5, 70), 13, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4)
	end

	makeLabel(tgtCard, "TARGET (Receive)", UDim2.new(1, -10, 0, 18), UDim2.fromOffset(5, 6), 11, Color3.fromRGB(34, 211, 238), Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.5)
	if tgtUnit and tgtDef then
		local p = Instance.new("Frame")
		p.Size = UDim2.fromOffset(80, 80)
		p.AnchorPoint = Vector2.new(0.5, 0)
		p.Position = UDim2.new(0.5, 0, 0, 26)
		p.BackgroundTransparency = 1
		p.ZIndex = 56
		p.Parent = tgtCard
		PortraitAndIconRenderer.AttachUnitBustPortrait(p, tgtUnit.UnitId, false)
		makeLabel(tgtCard, string.format("%s (%s)", tgtDef.Name, tgtUnit.Potential), UDim2.new(1, -10, 0, 22), UDim2.fromOffset(5, 114), 13, UITheme.Colors.TextWhite, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.6)
	else
		makeLabel(tgtCard, "Not selected", UDim2.new(1, -10, 0, 22), UDim2.fromOffset(5, 70), 13, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4)
	end

	local sameRarity = (srcDef ~= nil and tgtDef ~= nil and srcDef.Rarity == tgtDef.Rarity)
	local costCfg = if tgtDef then GameConfig.Gacha.PotentialTransferCosts[tgtDef.Rarity] else nil
	local costText = if costCfg then string.format("Cost: %s TowerCoin + %d %s", UIComponents.FormatCompact(costCfg.TowerCoin), costCfg.MaterialCount, costCfg.MaterialId) else "Select 2 Heroes of the same rarity"
	makeLabel(rightPanel, costText, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 268), 13, if sameRarity then UITheme.Colors.TextGold else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.5)

	attachSparkCTA(UIComponents.CreateGlossyButton({
		Parent = rightPanel,
		Text = "TRANSFER POTENTIAL",
		Size = UDim2.new(1, -40, 0, 46),
		Position = UDim2.fromOffset(20, 350),
		TextSize = 16,
		Preset = if sameRarity then "Purple" else "DisabledGrey",
		OnActivated = function()
			if not srcUnit or not tgtUnit then
				UIComponents.ShowToast("Please select both a Source and a Target Hero.", "Warning")
				return
			end
			local ok, res = safeInvoke(Remotes.FunctionNames.TransferPotential, {
				SourceGUID = srcUnit.GUID,
				TargetGUID = tgtUnit.GUID,
			})
			if ok and res then
				UIComponents.ShowToast(res.Message or (if res.Success then "Potential transferred!" else "Transfer failed."), if res.Success then "Success" else "Error")
				if res.Success then
					selectedTransferSourceGUID = nil
				end
			end
		end,
	}), AnimeTheme.Colors.Index.Neon, sameRarity)
end

-- ============================================================================
-- STATION 5: CRAFT MYTHICAL & SECRET BOSS EXCHANGE
-- ============================================================================
local POTENTIAL_ORDER: { [string]: number } = {
	D = 1,
	C = 2,
	B = 3,
	A = 4,
	S = 5,
}

local function getOrderedCraftSeries(): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	local craftMap = GameConfig.CraftRecipes :: { [string]: any }
	if type(GameConfig.SeriesOrder) == "table" then
		for _, sId in ipairs(GameConfig.SeriesOrder) do
			if craftMap[sId] then
				table.insert(out, sId)
				seen[sId] = true
			end
		end
	end
	local extra: { string } = {}
	for sId in pairs(craftMap) do
		if not seen[sId] then
			table.insert(extra, sId)
		end
	end
	table.sort(extra)
	for _, sId in ipairs(extra) do
		table.insert(out, sId)
	end
	return out
end

local function getOrderedSecretIds(): { string }
	local out: { string } = {}
	local secMap = GameConfig.SecretExchange :: { [string]: any }
	local seriesIdx: { [string]: number } = {}
	if type(GameConfig.SeriesOrder) == "table" then
		for i, sId in ipairs(GameConfig.SeriesOrder) do
			seriesIdx[sId] = i
		end
	end
	for secId in pairs(secMap) do
		table.insert(out, secId)
	end
	table.sort(out, function(a, b)
		local defA = GameConfig.Units[a]
		local defB = GameConfig.Units[b]
		local idxA = if defA and seriesIdx[defA.Series] then seriesIdx[defA.Series] else 999
		local idxB = if defB and seriesIdx[defB.Series] then seriesIdx[defB.Series] else 999
		if idxA ~= idxB then
			return idxA < idxB
		end
		return a < b
	end)
	return out
end

local function makeCraftCostChip(
	parent: Instance,
	size: UDim2,
	pos: UDim2,
	iconKey: string,
	iconTint: Color3,
	titleText: string,
	valueText: string,
	isMet: boolean,
	accentCol: Color3,
	z: number
): Frame
	local chip = makeCardFrame(parent, "CostChip_" .. titleText, size, pos, Color3.fromHex("#090B12"), if isMet then Color3.fromHex("#22C55E") else Color3.fromHex("#2D2D3A"), { ZIndex = z, EnableHoverSnap = false })
	AnimeIcons.CreateImage(chip, iconKey, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(20, 20),
		Tint = iconTint,
		DropShadow = false,
		ZIndex = z + 1,
	})
	makeLabel(chip, titleText, UDim2.new(1, -38, 0, 14), UDim2.fromOffset(32, 4), 10, Color3.fromHex("#94A3B8"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 1.1, z + 1)
	makeLabel(chip, valueText, UDim2.new(1, -38, 0, 16), UDim2.fromOffset(32, 18), 12, if isMet then accentCol else Color3.fromHex("#F87171"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.4, z + 1)
	return chip
end

local function buildCraftStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local isSecretMode = selectedCraftMode == "Secret"
	local seriesInfoMap = GameConfig.SeriesInfo :: { [string]: any }
	local craftMap = GameConfig.CraftRecipes :: { [string]: any }
	local secretMap = GameConfig.SecretExchange :: { [string]: any }
	local coinHave = if profile and profile.Currencies then math.floor(profile.Currencies.TowerCoin or 0) else 0
	local matsMap = (if profile and profile.Materials then profile.Materials else {}) :: { [string]: number }

	-- TOP BAR: Mode Switch Tabs (left 54%) + Live Scalable World Search Bar (right 45%)
	local topSwitch = Instance.new("Frame")
	topSwitch.Name = "CraftTopBar"
	topSwitch.Size = UDim2.new(1, 0, 0, 36)
	topSwitch.BackgroundTransparency = 1
	topSwitch.ZIndex = 56
	topSwitch.Parent = container

	UIComponents.CreateGlossyButton({
		Parent = topSwitch,
		Name = "CraftModeTab",
		Text = "CRAFT MYTHICAL",
		Size = UDim2.new(0.27, -4, 1, 0),
		Position = UDim2.fromOffset(0, 0),
		TextSize = 13,
		Preset = if not isSecretMode then "Gold" else "DarkTab",
		ZIndex = 57,
		OnActivated = function()
			if selectedCraftMode ~= "Craft" then
				selectedCraftMode = "Craft"
				applyStationThemeToShell("Craft")
				refreshStationContent("Craft", true)
			end
		end,
	})

	UIComponents.CreateGlossyButton({
		Parent = topSwitch,
		Name = "SecretModeTab",
		Text = "SECRET EXCHANGE",
		Size = UDim2.new(0.27, -4, 1, 0),
		Position = UDim2.new(0.27, 2, 0, 0),
		TextSize = 13,
		Preset = if isSecretMode then "Red" else "DarkTab",
		ZIndex = 57,
		OnActivated = function()
			if selectedCraftMode ~= "Secret" then
				selectedCraftMode = "Secret"
				applyStationThemeToShell("Craft")
				refreshStationContent("Craft", true)
			end
		end,
	})

	-- Scalable Search Box for searching any future World / Map / Hero / Material
	local searchWrap = Instance.new("Frame")
	searchWrap.Name = "CraftWorldSearch"
	searchWrap.Position = UDim2.new(0.54, 6, 0, 1)
	searchWrap.Size = UDim2.new(0.46, -6, 0, 34)
	searchWrap.BackgroundColor3 = Color3.fromHex("#090B12")
	searchWrap.BackgroundTransparency = 0.06
	searchWrap.BorderSizePixel = 0
	searchWrap.ZIndex = 57
	searchWrap.Parent = topSwitch
	AnimeTheme.AddCorner(searchWrap, UDim.new(0, 8))
	AnimeTheme.AddGlassStroke(searchWrap, if isSecretMode then SECRET_CRIMSON_STROKE else UITheme.RarityColors.Craft.Stroke, 1.2, 0.25)

	AnimeIcons.CreateImage(searchWrap, "Icon_SearchGlass", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		Tint = Color3.fromHex("#94A3B8"),
		DropShadow = false,
		ZIndex = 58,
	})

	local searchBox = Instance.new("TextBox")
	searchBox.Name = "SearchInput"
	searchBox.Position = UDim2.fromOffset(32, 0)
	searchBox.Size = UDim2.new(1, -66, 1, 0)
	searchBox.BackgroundTransparency = 1
	searchBox.ClearTextOnFocus = false
	searchBox.Font = UITheme.Fonts.Secondary
	searchBox.TextSize = 12
	searchBox.Text = craftSearchQuery
	searchBox.PlaceholderText = "Search world, map, hero, core..."
	searchBox.PlaceholderColor3 = Color3.fromHex("#64748B")
	searchBox.TextColor3 = Color3.new(1, 1, 1)
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.ZIndex = 58
	searchBox.Parent = searchWrap

	local clearBtn = Instance.new("TextButton")
	clearBtn.AnchorPoint = Vector2.new(1, 0.5)
	clearBtn.Position = UDim2.new(1, -6, 0.5, 0)
	clearBtn.Size = UDim2.fromOffset(22, 22)
	clearBtn.BackgroundColor3 = Color3.fromHex("#181A26")
	clearBtn.BorderSizePixel = 0
	clearBtn.Text = "X"
	clearBtn.TextSize = 10
	clearBtn.Font = Enum.Font.BuilderSansExtraBold
	clearBtn.TextColor3 = Color3.fromHex("#CBD5E1")
	clearBtn.Visible = craftSearchQuery ~= ""
	clearBtn.ZIndex = 59
	clearBtn.Parent = searchWrap
	AnimeTheme.AddCorner(clearBtn, UDim.new(0, 5))

	local body = Instance.new("Frame")
	body.Name = "CraftBody"
	body.Position = UDim2.fromOffset(0, 44)
	body.Size = UDim2.new(1, 0, 1, -44)
	body.BackgroundTransparency = 1
	body.ZIndex = 54
	body.Parent = container

	-- LEFT COLUMN (29%): Vertically Scrolling World/Map Catalog (scales seamlessly to 3, 15, or 50+ maps)
	local catalogPanel = UIComponents.CreateRecessedPanel(body, UDim2.new(0.29, -6, 1, 0), UDim2.fromOffset(0, 0))
	catalogPanel.Name = "WorldCatalogPanel"

	local catHeader = makeLabel(
		catalogPanel,
		if isSecretMode then "SECRET VAULT" else "WORLD RECIPES",
		UDim2.new(1, -16, 0, 22),
		UDim2.fromOffset(10, 7),
		13,
		if isSecretMode then Color3.fromHex("#FCA5A5") else UITheme.Colors.TextGold,
		Enum.TextXAlignment.Left,
		Enum.Font.BuilderSansExtraBold,
		1.6,
		56
	)

	local catScroll = Instance.new("ScrollingFrame")
	catScroll.Name = "WorldCatalogScroll"
	catScroll.Position = UDim2.fromOffset(6, 32)
	catScroll.Size = UDim2.new(1, -12, 1, -38)
	catScroll.BackgroundTransparency = 1
	catScroll.BorderSizePixel = 0
	catScroll.ScrollBarThickness = 5
	catScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	catScroll.CanvasSize = UDim2.new()
	catScroll.ZIndex = 55
	catScroll.Parent = catalogPanel
	AnimeTheme.StyleScrollingFrame(catScroll)

	local catLayout = Instance.new("UIListLayout")
	catLayout.FillDirection = Enum.FillDirection.Vertical
	catLayout.SortOrder = Enum.SortOrder.LayoutOrder
	catLayout.Padding = UDim.new(0, 6)
	catLayout.Parent = catScroll

	-- Collect unlocked Mythicals once when in Craft mode
	local mythicals: { Types.UnitInstance } = {}
	local selectedList: { string } = {}
	if not isSecretMode then
		if profile then
			for _, u in pairs(profile.Units) do
				local def = GameConfig.Units[u.UnitId]
				if def and def.Rarity == "Mythical" and not u.IsLocked then
					table.insert(mythicals, u)
				end
			end
		end
		table.sort(mythicals, function(a, b)
			local pa = POTENTIAL_ORDER[a.Potential] or 9
			local pb = POTENTIAL_ORDER[b.Potential] or 9
			if pa ~= pb then
				return pa < pb
			end
			return a.UnitId < b.UnitId
		end)
		for guid, checked in pairs(selectedCraftFodders) do
			if checked and profile and profile.Units[guid] and not profile.Units[guid].IsLocked then
				table.insert(selectedList, guid)
			else
				selectedCraftFodders[guid] = nil
			end
		end
	end

	local function matchesQuery(haystackParts: { string }): boolean
		local q = string.lower(string.gsub(craftSearchQuery, "^%s*(.-)%s*$", "%1"))
		if q == "" then
			return true
		end
		for _, part in ipairs(haystackParts) do
			if string.find(string.lower(part), q, 1, true) then
				return true
			end
		end
		return false
	end

	local orderedSeries = getOrderedCraftSeries()
	if not craftMap[selectedCraftSeries] and orderedSeries[1] then
		selectedCraftSeries = orderedSeries[1]
	end
	local orderedSecrets = getOrderedSecretIds()
	if not secretMap[selectedSecretId] and orderedSecrets[1] then
		selectedSecretId = orderedSecrets[1]
	end

	local function populateWorldCatalog()
		clearChildren(catScroll)
		local matchCount = 0

		if isSecretMode then
			for idx, secId in ipairs(orderedSecrets) do
				local recipe = secretMap[secId]
				local def = GameConfig.Units[secId]
				if recipe and def then
					local sInfo = seriesInfoMap[def.Series]
					local worldName = if sInfo then tostring(sInfo.DisplayName) else tostring(def.Series)
					if matchesQuery({ def.Name, def.Series, worldName, tostring(recipe.MaterialId) }) then
						matchCount += 1
						local isSelected = selectedSecretId == secId
						local matHave = matsMap[recipe.MaterialId] or 0
						local isReady = matHave >= recipe.MaterialCount and coinHave >= recipe.TowerCoinCost

						local itemBtn = Instance.new("TextButton")
						itemBtn.Name = "SecretMapCard_" .. secId
						itemBtn.LayoutOrder = idx
						itemBtn.Size = UDim2.new(1, -6, 0, 56)
						itemBtn.BackgroundColor3 = if isSelected then SECRET_VIGNETTE_TOP else Color3.fromHex("#0C0E16")
						itemBtn.BackgroundTransparency = 0.04
						itemBtn.BorderSizePixel = 0
						itemBtn.AutoButtonColor = false
						itemBtn.Text = ""
						itemBtn.ZIndex = 56
						itemBtn.Parent = catScroll
						AnimeTheme.AddCorner(itemBtn, UDim.new(0, 9))

						local st = Instance.new("UIStroke")
						st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
						st.LineJoinMode = Enum.LineJoinMode.Round
						st.Color = if isSelected then SECRET_CRIMSON_STROKE elseif isReady then Color3.fromHex("#22C55E") else Color3.fromHex("#2D2D3A")
						st.Thickness = if isSelected then 1.8 else 1.2
						st.Parent = itemBtn
						AnimeTheme.AttachCardHoverSnap(itemBtn, st)

						local port = Instance.new("Frame")
						port.Position = UDim2.fromOffset(7, 8)
						port.Size = UDim2.fromOffset(40, 40)
						port.BackgroundTransparency = 1
						port.ZIndex = 57
						port.Parent = itemBtn
						pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, port, def.Id, false)

						makeLabel(itemBtn, def.Name, UDim2.new(1, -60, 0, 18), UDim2.fromOffset(54, 6), 12, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.5, 57)
						makeLabel(itemBtn, worldName, UDim2.new(1, -60, 0, 14), UDim2.fromOffset(54, 24), 10, if sInfo then sInfo.Color else Color3.fromHex("#FCA5A5"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 1.1, 57)
						makeLabel(
							itemBtn,
							if isReady then "READY TO EXCHANGE" else string.format("%d/%d %s", matHave, recipe.MaterialCount, tostring(recipe.MaterialId)),
							UDim2.new(1, -60, 0, 14),
							UDim2.fromOffset(54, 38),
							9,
							if isReady then Color3.fromHex("#4ADE80") else Color3.fromHex("#94A3B8"),
							Enum.TextXAlignment.Left,
							UITheme.Fonts.Secondary,
							1.0,
							57
						)

						itemBtn.Activated:Connect(function()
							if selectedSecretId ~= secId then
								selectedSecretId = secId
								refreshStationContent("Craft", true)
							end
						end)
					end
				end
			end
			catHeader.Text = string.format("SECRET VAULT (%d)", matchCount)
		else
			for idx, sId in ipairs(orderedSeries) do
				local recipe = craftMap[sId]
				local resDef = if recipe then GameConfig.Units[recipe.ResultUnitId] else nil
				if recipe and resDef then
					local sInfo = seriesInfoMap[sId]
					local worldName = if sInfo then tostring(sInfo.DisplayName) else sId
					if matchesQuery({ resDef.Name, sId, worldName, tostring(recipe.RequiredMaterialId) }) then
						matchCount += 1
						local isSelected = selectedCraftSeries == sId
						local matHave = matsMap[recipe.RequiredMaterialId] or 0
						local isReady = (#selectedList >= recipe.RequiredMythicalCount) and (matHave >= recipe.RequiredMaterialCount) and (coinHave >= recipe.TowerCoinCost)
						local seriesCol = if sInfo and sInfo.Color then sInfo.Color else UITheme.RarityColors.Craft.Stroke

						local itemBtn = Instance.new("TextButton")
						itemBtn.Name = "WorldRecipeCard_" .. sId
						itemBtn.LayoutOrder = idx
						itemBtn.Size = UDim2.new(1, -6, 0, 56)
						itemBtn.BackgroundColor3 = if isSelected then seriesCol:Lerp(Color3.fromHex("#0D1018"), 0.78) else Color3.fromHex("#0C0E16")
						itemBtn.BackgroundTransparency = 0.04
						itemBtn.BorderSizePixel = 0
						itemBtn.AutoButtonColor = false
						itemBtn.Text = ""
						itemBtn.ZIndex = 56
						itemBtn.Parent = catScroll
						AnimeTheme.AddCorner(itemBtn, UDim.new(0, 9))

						local st = Instance.new("UIStroke")
						st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
						st.LineJoinMode = Enum.LineJoinMode.Round
						st.Color = if isSelected then Color3.fromHex("#FACC15") elseif isReady then Color3.fromHex("#22C55E") else Color3.fromHex("#2D2D3A")
						st.Thickness = if isSelected then 1.8 else 1.2
						st.Parent = itemBtn
						AnimeTheme.AttachCardHoverSnap(itemBtn, st)

						local port = Instance.new("Frame")
						port.Position = UDim2.fromOffset(7, 8)
						port.Size = UDim2.fromOffset(40, 40)
						port.BackgroundTransparency = 1
						port.ZIndex = 57
						port.Parent = itemBtn
						pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, port, resDef.Id, false)

						makeLabel(itemBtn, resDef.Name, UDim2.new(1, -60, 0, 18), UDim2.fromOffset(54, 6), 12, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.5, 57)
						makeLabel(itemBtn, worldName, UDim2.new(1, -60, 0, 14), UDim2.fromOffset(54, 24), 10, seriesCol, Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 1.1, 57)
						makeLabel(
							itemBtn,
							if isReady then "READY TO CRAFT" else string.format("%d/%d %s", matHave, recipe.RequiredMaterialCount, tostring(recipe.RequiredMaterialId)),
							UDim2.new(1, -60, 0, 14),
							UDim2.fromOffset(54, 38),
							9,
							if isReady then Color3.fromHex("#4ADE80") else Color3.fromHex("#94A3B8"),
							Enum.TextXAlignment.Left,
							UITheme.Fonts.Secondary,
							1.0,
							57
						)

						itemBtn.Activated:Connect(function()
							if selectedCraftSeries ~= sId then
								selectedCraftSeries = sId
								refreshStationContent("Craft", true)
							end
						end)
					end
				end
			end
			catHeader.Text = string.format("WORLD RECIPES (%d)", matchCount)
		end

		if matchCount == 0 then
			makeLabel(catScroll, "No worlds match \"" .. craftSearchQuery .. "\"", UDim2.new(1, -12, 0, 44), UDim2.fromOffset(6, 12), 12, Color3.fromHex("#94A3B8"), Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.2, 57)
		end
	end

	populateWorldCatalog()

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		craftSearchQuery = searchBox.Text
		clearBtn.Visible = craftSearchQuery ~= ""
		populateWorldCatalog()
	end)
	clearBtn.Activated:Connect(function()
		craftSearchQuery = ""
		searchBox.Text = ""
		clearBtn.Visible = false
		populateWorldCatalog()
	end)

	-- SECRET EXCHANGE RIGHT PANEL (71% width): Deep Blood-Crimson Showcase for selected map's Secret Boss
	if isSecretMode then
		local recipe = secretMap[selectedSecretId]
		local def = if recipe then GameConfig.Units[selectedSecretId] else nil
		local detailPanel = makeCardFrame(
			body,
			"SecretDetailPanel",
			UDim2.new(0.71, -6, 1, 0),
			UDim2.new(0.29, 6, 0, 0),
			SECRET_VIGNETTE_BOT,
			SECRET_CRIMSON_STROKE,
			{ IsSecret = true, ZIndex = 54, EnableHoverSnap = false }
		)
		if not recipe or not def then
			makeLabel(detailPanel, "No Secret Exchange recipe configured.", UDim2.fromScale(1, 1), UDim2.new(), 14, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4, 56)
			return
		end

		local sInfo = seriesInfoMap[def.Series]
		local worldName = if sInfo then tostring(sInfo.DisplayName) else tostring(def.Series)
		local matHave = matsMap[recipe.MaterialId] or 0
		local okMat = matHave >= recipe.MaterialCount
		local okCoin = coinHave >= recipe.TowerCoinCost

		-- Crimson Radial Aura & 3D Rig Showcase
		local flare = Instance.new("ImageLabel")
		flare.AnchorPoint = Vector2.new(0.5, 0.5)
		flare.Position = UDim2.fromOffset(118, 128)
		flare.Size = UDim2.fromOffset(220, 220)
		flare.BackgroundTransparency = 1
		flare.Image = VFXAssets.Textures.Impact_13
		flare.ImageColor3 = SECRET_CRIMSON_STROKE
		flare.ImageTransparency = 0.50
		flare.ZIndex = 55
		flare.Parent = detailPanel
		LivingUIMotion.AttachAmbientBokeh(detailPanel, SECRET_CRIMSON_STROKE, 6)

		local rigSlot = makeCardFrame(detailPanel, "SecretRigShowcase", UDim2.fromOffset(204, 218), UDim2.fromOffset(16, 16), SECRET_VIGNETTE_BOT, SECRET_CRIMSON_STROKE, { IsSecret = true, ZIndex = 56, EnableHoverSnap = true })
		PortraitAndIconRenderer.AttachFullBodyInspectorRig(rigSlot, def.Id, false, "S")
		UIComponents.BindHoverTooltip(rigSlot, function()
			return buildUnitTooltipSpec(rigSlot, def.Id)
		end)

		local infoX = 236
		makeLabel(detailPanel, "SECRET BOSS EXCHANGE  •  " .. string.upper(worldName), UDim2.new(1, -infoX - 16, 0, 18), UDim2.fromOffset(infoX, 18), 11, Color3.fromHex("#FCA5A5"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.3, 57)
		makeLabel(detailPanel, string.upper(def.Name), UDim2.new(1, -infoX - 16, 0, 30), UDim2.fromOffset(infoX, 38), 24, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 2.2, 57)

		local descBox = makeCardFrame(detailPanel, "SecretSkillCard", UDim2.new(1, -infoX - 16, 0, 74), UDim2.fromOffset(infoX, 74), Color3.fromHex("#090B12"), Color3.fromHex("#3F1218"), { ZIndex = 56, EnableHoverSnap = false })
		local passPct = math.floor((def.PassiveValue or 0) * 100 + 0.5)
		makeLabel(descBox, string.format("Ult: %s (%.1fx %s)", def.SkillName, def.SkillMultiplier, def.SkillTarget), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(10, 8), 12, Color3.fromHex("#FACC15"), Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.4, 57)
		makeLabel(descBox, string.format("Passive: %s (+%d%% %s)", def.PassiveName, passPct, def.PassiveType), UDim2.new(1, -16, 0, 18), UDim2.fromOffset(10, 30), 11, Color3.fromHex("#E2E8F0"), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.2, 57)
		makeLabel(descBox, string.format("Base Stats  •  DMG %s  |  HP %s  |  SPD %.1f", AnimeTheme.FormatCompact(def.BaseDamage), AnimeTheme.FormatCompact(def.BaseHP), def.BaseSpeed), UDim2.new(1, -16, 0, 16), UDim2.fromOffset(10, 52), 10, Color3.fromHex("#94A3B8"), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.1, 57)

		-- Cost Requirement Chips
		makeCraftCostChip(detailPanel, UDim2.new(0.5, -(infoX * 0.5) - 10, 0, 44), UDim2.fromOffset(infoX, 162), "Store_MineOre", Color3.fromHex("#F87171"), tostring(recipe.MaterialId), string.format("%d / %d", matHave, recipe.MaterialCount), okMat, Color3.fromHex("#4ADE80"), 56)
		makeCraftCostChip(detailPanel, UDim2.new(0.5, -(infoX * 0.5) - 10, 0, 44), UDim2.new(0.5, infoX * 0.5 + 2, 0, 162), "Coin", Color3.fromHex("#FACC15"), "TowerCoin", string.format("%s / %s", AnimeTheme.FormatCompact(coinHave), AnimeTheme.FormatCompact(recipe.TowerCoinCost)), okCoin, Color3.fromHex("#FACC15"), 56)

		-- Drop & Progress Note Strip across bottom
		local progCard = makeCardFrame(detailPanel, "SecretSourceHint", UDim2.new(1, -32, 0, 42), UDim2.fromOffset(16, 248), Color3.fromHex("#090B12"), Color3.fromHex("#2D2D3A"), { ZIndex = 56, EnableHoverSnap = false })
		AnimeIcons.CreateImage(progCard, "Achieve_Raids", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(22, 22), Tint = SECRET_CRIMSON_STROKE, DropShadow = false, ZIndex = 57 })
		makeLabel(progCard, string.format("Also drops rarely from %s Tower Boss Chests! Exchange guarantees 1x copy immediately.", worldName), UDim2.new(1, -48, 1, 0), UDim2.fromOffset(42, 0), 11, Color3.fromHex("#CBD5E1"), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.2, 57)

		local canEx = okMat and okCoin
		attachSparkCTA(UIComponents.CreateGlossyButton({
			Parent = detailPanel,
			Name = "ExchangeSecretCTA",
			Text = "EXCHANGE SECRET HERO",
			Size = UDim2.new(1, -32, 0, 48),
			Position = UDim2.new(0, 16, 1, -60),
			TextSize = 15,
			Preset = if canEx then "Red" else "DisabledGrey",
			ZIndex = 58,
			OnActivated = function()
				local ok, res = safeInvoke(Remotes.FunctionNames.ExchangeSecretUnit, selectedSecretId)
				if ok and type(res) == "table" then
					UIComponents.ShowToast(res.Message or (if res.Success then "Secret Hero obtained!" else "Failed"), if res.Success then "Success" else "Warning")
					if res.Success and res.Unit then
						WorldStationModalsUI.PlaySummonCutscene(res.Unit.UnitId, "Secret", res.Unit.Potential)
					end
				end
			end,
		}), SECRET_CRIMSON_STROKE, canEx, canEx)
		return
	end

	-- CRAFT MYTHICAL MODE: Center Synthesis Altar (36% width) + Right Mythical Fodders Bag (35% width)
	local recipe = craftMap[selectedCraftSeries]
	local resDef = if recipe then GameConfig.Units[recipe.ResultUnitId] else nil

	local altarPanel = UIComponents.CreateRecessedPanel(body, UDim2.new(0.36, -4, 1, 0), UDim2.new(0.29, 4, 0, 0))
	altarPanel.Name = "SynthesisAltarPanel"

	local bagPanel = UIComponents.CreateRecessedPanel(body, UDim2.new(0.35, -4, 1, 0), UDim2.new(0.65, 4, 0, 0))
	bagPanel.Name = "MythicalFodderBagPanel"

	if recipe and resDef then
		local sInfo = seriesInfoMap[selectedCraftSeries]
		local worldName = if sInfo then tostring(sInfo.DisplayName) else selectedCraftSeries
		local reqFodders = recipe.RequiredMythicalCount or 4
		local curMat = matsMap[recipe.RequiredMaterialId] or 0
		local okFodder = #selectedList == reqFodders
		local okMat = curMat >= recipe.RequiredMaterialCount
		local okCoin = coinHave >= recipe.TowerCoinCost

		-- Top Craft Target Hero Stage with starburst + rainbow frame
		local stageFlare = Instance.new("ImageLabel")
		stageFlare.AnchorPoint = Vector2.new(0.5, 0.5)
		stageFlare.Position = UDim2.new(0.5, 0, 0, 74)
		stageFlare.Size = UDim2.fromOffset(146, 146)
		stageFlare.BackgroundTransparency = 1
		stageFlare.Image = VFXAssets.Textures.Star_9
		stageFlare.ImageColor3 = UITheme.RarityColors.Craft.Stroke
		stageFlare.ImageTransparency = 0.65
		stageFlare.ZIndex = 55
		stageFlare.Parent = altarPanel

		local rigSlot = AnimeTheme.CreateSlotCard(
			altarPanel,
			UDim2.fromOffset(122, 122),
			UDim2.new(0.5, -61, 0, 10),
			UITheme.RarityColors.Craft.Stroke,
			56,
			UITheme.RarityColors.Craft.BgTop,
			{ IsRainbow = true, PhaseDeg = 0, EnableHoverSnap = true }
		)
		PortraitAndIconRenderer.AttachFullBodyInspectorRig(rigSlot.Inner, resDef.Id, false, "S")
		UIComponents.BindHoverTooltip(rigSlot.Root, function()
			return buildUnitTooltipSpec(rigSlot.Root, resDef.Id)
		end)

		makeLabel(altarPanel, string.upper(resDef.Name), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 136), 15, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.8, 57)
		makeLabel(altarPanel, string.upper(worldName) .. " SYNTHESIS", UDim2.new(1, -16, 0, 14), UDim2.fromOffset(8, 156), 10, if sInfo and sInfo.Color then sInfo.Color else Color3.fromHex("#5CE1FF"), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.2, 57)

		-- 4 Visual Fodder Sacrifice Sockets ([1] [2] [3] [4])
		local sockRow = Instance.new("Frame")
		sockRow.Name = "FodderSocketsRow"
		sockRow.Position = UDim2.fromOffset(12, 176)
		sockRow.Size = UDim2.new(1, -24, 0, 48)
		sockRow.BackgroundTransparency = 1
		sockRow.ZIndex = 56
		sockRow.Parent = altarPanel

		for sIdx = 1, reqFodders do
			local guid = selectedList[sIdx]
			local pickedUnit = if guid and profile and profile.Units then profile.Units[guid] else nil
			local slotW = 1 / reqFodders
			local sockBtn = Instance.new("TextButton")
			sockBtn.Name = "FodderSocket_" .. sIdx
			sockBtn.Position = UDim2.new((sIdx - 1) * slotW, 2, 0, 0)
			sockBtn.Size = UDim2.new(slotW, -4, 1, 0)
			sockBtn.BackgroundColor3 = if pickedUnit then Color3.fromHex("#0D1B16") else Color3.fromHex("#090B12")
			sockBtn.BackgroundTransparency = 0.04
			sockBtn.BorderSizePixel = 0
			sockBtn.AutoButtonColor = false
			sockBtn.Text = ""
			sockBtn.ZIndex = 57
			sockBtn.Parent = sockRow
			AnimeTheme.AddCorner(sockBtn, UDim.new(0, 8))
			AnimeTheme.AddGlassStroke(sockBtn, if pickedUnit then Color3.fromHex("#4ADE80") else Color3.fromHex("#2D2D3A"), 1.3, 0.2)

			if pickedUnit then
				local pFrame = Instance.new("Frame")
				pFrame.AnchorPoint = Vector2.new(0.5, 0.5)
				pFrame.Position = UDim2.fromScale(0.5, 0.5)
				pFrame.Size = UDim2.fromOffset(36, 36)
				pFrame.BackgroundTransparency = 1
				pFrame.ZIndex = 58
				pFrame.Parent = sockBtn
				pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, pFrame, pickedUnit.UnitId, false)
				makeLabel(sockBtn, pickedUnit.Potential, UDim2.fromOffset(18, 14), UDim2.new(1, -20, 0, 2), 9, UITheme.PotentialColors[pickedUnit.Potential] or Color3.new(1, 1, 1), Enum.TextXAlignment.Right, Enum.Font.BuilderSansExtraBold, 1.3, 59)
				sockBtn.Activated:Connect(function()
					selectedCraftFodders[guid] = nil
					refreshStationContent("Craft")
				end)
			else
				makeLabel(sockBtn, "+", UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 6), 16, Color3.fromHex("#475569"), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.0, 58)
				makeLabel(sockBtn, "MYTH", UDim2.new(1, 0, 0, 12), UDim2.fromOffset(0, 28), 8, Color3.fromHex("#475569"), Enum.TextXAlignment.Center, Enum.Font.BuilderSansBold, 1.0, 58)
			end
		end

		-- Dual Material & Coin Chips
		makeCraftCostChip(altarPanel, UDim2.new(0.5, -14, 0, 42), UDim2.fromOffset(12, 232), "Store_MineOre", Color3.fromHex("#5CE1FF"), tostring(recipe.RequiredMaterialId), string.format("%d / %d", curMat, recipe.RequiredMaterialCount), okMat, Color3.fromHex("#4ADE80"), 56)
		makeCraftCostChip(altarPanel, UDim2.new(0.5, -14, 0, 42), UDim2.new(0.5, 2, 0, 232), "Coin", Color3.fromHex("#FACC15"), "TowerCoin", string.format("%s / %s", AnimeTheme.FormatCompact(coinHave), AnimeTheme.FormatCompact(recipe.TowerCoinCost)), okCoin, Color3.fromHex("#FACC15"), 56)

		local canCraft = okFodder and okMat and okCoin
		attachSparkCTA(UIComponents.CreateGlossyButton({
			Parent = altarPanel,
			Name = "CraftMythicalCTA",
			Text = string.format("CRAFT (%d/%d FODDER)", #selectedList, reqFodders),
			Size = UDim2.new(1, -24, 0, 44),
			Position = UDim2.new(0, 12, 1, -54),
			TextSize = 14,
			Preset = if canCraft then "Gold" else "DisabledGrey",
			ZIndex = 58,
			OnActivated = function()
				if not okFodder then
					UIComponents.ShowToast(string.format("Select exactly %d unlocked Mythical Heroes!", reqFodders), "Warning")
					return
				end
				local ok, res = safeInvoke(Remotes.FunctionNames.CraftMythicalUnit, {
					Series = selectedCraftSeries,
					FodderGUIDs = selectedList,
				})
				if ok and res then
					UIComponents.ShowToast(res.Message or (if res.Success then "Crafted Mythical Hero!" else "Crafting failed."), if res.Success then "Success" else "Error")
					if res.Success then
						selectedCraftFodders = {}
						if res.Unit then
							WorldStationModalsUI.PlaySummonCutscene(res.Unit.UnitId, "Craft", res.Unit.Potential)
						end
					end
				end
			end,
		}), AnimeTheme.Colors.Achievements.Neon, canCraft, canCraft)
	end

	-- FAR RIGHT COLUMN: Mythical Fodders Inventory Bag + Auto-Pick Button
	makeLabel(bagPanel, string.format("MYTHICAL FODDERS (%d/4)", #selectedList), UDim2.new(1, -96, 0, 22), UDim2.fromOffset(10, 7), 12, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.5, 56)

	UIComponents.CreateGlossyButton({
		Parent = bagPanel,
		Name = "AutoPickFoddersBtn",
		Text = "Auto-Pick",
		Size = UDim2.fromOffset(78, 22),
		Position = UDim2.new(1, -86, 0, 7),
		TextSize = 10,
		Preset = if #mythicals > 0 then "Cyan" else "DisabledGrey",
		ZIndex = 57,
		OnActivated = function()
			if #mythicals == 0 then
				UIComponents.ShowToast("No unlocked Mythical Heroes to pick!", "Warning")
				return
			end
			selectedCraftFodders = {}
			local pickedCount = 0
			for _, mu in ipairs(mythicals) do
				if pickedCount >= 4 then
					break
				end
				selectedCraftFodders[mu.GUID] = true
				pickedCount += 1
			end
			refreshStationContent("Craft")
		end,
	})

	local bagScroll = Instance.new("ScrollingFrame")
	bagScroll.Name = "FodderBagScroll"
	bagScroll.Position = UDim2.fromOffset(6, 34)
	bagScroll.Size = UDim2.new(1, -12, 1, -40)
	bagScroll.BackgroundTransparency = 1
	bagScroll.BorderSizePixel = 0
	bagScroll.ScrollBarThickness = 5
	bagScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	bagScroll.CanvasSize = UDim2.new()
	bagScroll.ZIndex = 55
	bagScroll.Parent = bagPanel
	AnimeTheme.StyleScrollingFrame(bagScroll)

	if #mythicals == 0 then
		local emptyCard = makeCardFrame(bagScroll, "EmptyFoddersCard", UDim2.new(1, -8, 0, 150), UDim2.fromOffset(4, 24), Color3.fromHex("#090B12"), Color3.fromHex("#2D2D3A"), { ZIndex = 56, EnableHoverSnap = false })
		AnimeIcons.CreateImage(emptyCard, "Achieve_Eggs", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 18),
			Size = UDim2.fromOffset(46, 46),
			Tint = Color3.fromHex("#64748B"),
			DropShadow = false,
			ZIndex = 57,
		})
		makeLabel(emptyCard, "No Unlocked Mythicals", UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 72), 13, Color3.fromHex("#E2E8F0"), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.4, 57)
		makeLabel(emptyCard, "Summon Mythical Heroes from the Banner or unlock them in your Units bag to use as synthesis fodder.", UDim2.new(1, -24, 0, 40), UDim2.fromOffset(12, 96), 10, Color3.fromHex("#94A3B8"), Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.0, 57)
		return
	end

	local bagGrid = Instance.new("UIGridLayout")
	bagGrid.FillDirection = Enum.FillDirection.Horizontal
	bagGrid.FillDirectionMaxCells = 2
	bagGrid.CellSize = UDim2.new(0.5, -5, 0, 74)
	bagGrid.CellPadding = UDim2.fromOffset(6, 6)
	bagGrid.SortOrder = Enum.SortOrder.LayoutOrder
	bagGrid.Parent = bagScroll

	for idx, u in ipairs(mythicals) do
		local def = GameConfig.Units[u.UnitId]
		if def then
			local isPicked = selectedCraftFodders[u.GUID] == true
			local tile = makeCardFrame(
				bagScroll,
				u.GUID,
				UDim2.new(),
				UDim2.new(),
				if isPicked then Color3.fromHex("#0D241B") else Color3.fromHex("#0C0E16"),
				if isPicked then Color3.fromHex("#4ADE80") else UITheme.RarityColors.Mythical.Stroke,
				{ IsRainbow = not isPicked, PhaseDeg = (idx - 1) * 65, EnableHoverSnap = true, ZIndex = 56 }
			)
			tile.LayoutOrder = idx

			local port = Instance.new("Frame")
			port.Position = UDim2.fromOffset(6, 10)
			port.Size = UDim2.fromOffset(38, 38)
			port.BackgroundTransparency = 1
			port.ZIndex = 57
			port.Parent = tile
			pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, port, u.UnitId, false)

			makeLabel(tile, def.Name, UDim2.new(1, -52, 0, 16), UDim2.fromOffset(48, 8), 11, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.4, 57)
			makeLabel(tile, "Pot: " .. u.Potential, UDim2.new(1, -52, 0, 14), UDim2.fromOffset(48, 26), 10, UITheme.PotentialColors[u.Potential] or Color3.fromHex("#CBD5E1"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.2, 57)
			makeLabel(tile, if isPicked then "PICKED" else "CLICK TO PICK", UDim2.new(1, -12, 0, 14), UDim2.new(0, 6, 1, -18), 9, if isPicked then Color3.fromHex("#4ADE80") else Color3.fromHex("#94A3B8"), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.1, 57)

			local hit = Instance.new("TextButton")
			hit.Size = UDim2.fromScale(1, 1)
			hit.BackgroundTransparency = 1
			hit.Text = ""
			hit.ZIndex = 60
			hit.Parent = tile
			hit.Activated:Connect(function()
				if isPicked then
					selectedCraftFodders[u.GUID] = nil
				else
					if #selectedList >= 4 then
						UIComponents.ShowToast("Already selected 4 Mythical Heroes!", "Warning")
						return
					end
					selectedCraftFodders[u.GUID] = true
				end
				refreshStationContent("Craft")
			end)
		end
	end
end

local function createSmithyPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.Anchored = true
	p.CanCollide = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local ANVIL_CLINK_IDS: { string } = {
	"rbxassetid://9113133643",
	"rbxassetid://9125361455",
	"rbxassetid://94770719520666",
}
local fallbackClinkSounds: { [number]: Sound } = {}

local function playAnvilClinkSfx(hitIndex: number)
	local idx = math.clamp(hitIndex, 1, 3)
	local sfxKey = "AnvilClink" .. tostring(idx)
	local pitch = if idx == 1 then 1.02 elseif idx == 2 then 1.06 else 0.96
	local vol = if idx == 3 then 0.50 elseif idx == 2 then 0.92 else 0.78

	local vfxCtrl = if controllersRef then controllersRef.WorldAndVFXController else nil
	if vfxCtrl and vfxCtrl.PlayLocalSFX then
		vfxCtrl.PlayLocalSFX(sfxKey, pitch, vol)
		return
	end

	for otherIdx, otherSnd in pairs(fallbackClinkSounds) do
		if otherIdx ~= idx and otherSnd.IsPlaying then
			otherSnd:Stop()
		end
	end
	local s = fallbackClinkSounds[idx]
	if not s or not s.Parent then
		s = Instance.new("Sound")
		s.Name = "FallbackAnvilClink_" .. tostring(idx)
		s.SoundId = ANVIL_CLINK_IDS[idx]
		s.Parent = SoundService
		fallbackClinkSounds[idx] = s
	end
	s:Stop()
	s.TimePosition = 0
	s.PlaybackSpeed = pitch
	s.Volume = vol * 0.65
	pcall(function()
		s:Play()
	end)
end

local function createSpriteFlameLayer(
	parent: GuiObject,
	name: string,
	pos: UDim2,
	size: UDim2,
	fbId: string,
	z: number,
	gradColors: ColorSequence
): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = name
	img.AnchorPoint = Vector2.new(0.5, 0.85)
	img.Position = pos
	img.Size = size
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.Image = fbId
	img.ImageColor3 = Color3.new(1, 1, 1)
	img.ImageTransparency = 0.04
	img.ImageRectSize = Vector2.new(256, 256)
	img.ImageRectOffset = Vector2.new(0, 0)
	img.ScaleType = Enum.ScaleType.Fit
	img.Active = false
	img.ZIndex = z
	img.Parent = parent

	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = gradColors
	g.Parent = img
	return img
end

local function buildForgeSmithyStage(parent: Frame, initSlot: Types.EquipmentSlot, initTier: number)
	task.spawn(function()
		local sounds: { Instance } = {}
		for _, id in ipairs(ANVIL_CLINK_IDS) do
			local tmp = Instance.new("Sound")
			tmp.SoundId = id
			table.insert(sounds, tmp)
		end
		pcall(function()
			ContentProvider:PreloadAsync(sounds)
		end)
		for _, tmp in ipairs(sounds) do
			tmp:Destroy()
		end
	end)

	local stage = Instance.new("Frame")
	stage.Name = "ForgeCenterStage"
	stage.Position = UDim2.new(0.28, 6, 0, 0)
	stage.Size = UDim2.new(0.44, -12, 1, 0)
	stage.BackgroundColor3 = Color3.fromHex("#130604")
	stage.BackgroundTransparency = 0
	stage.BorderSizePixel = 0
	stage.ClipsDescendants = true
	stage.ZIndex = 53
	stage.Parent = parent
	AnimeTheme.AddCorner(stage, UDim.new(0, 12))
	AnimeTheme.AddGlassStroke(stage, Color3.fromHex("#F97316"), 1.6, 0.14)

	local bgGrad = Instance.new("UIGradient")
	bgGrad.Rotation = 90
	bgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#1A0805")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#2B0D05")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#090404")),
	})
	bgGrad.Parent = stage

	-- Roaring Hearth Fire Backdrop (unobstructed directly behind close-up Anvil silhouette!)
	local hearthGlow = Instance.new("ImageLabel")
	hearthGlow.Name = "HearthHeatBloom"
	hearthGlow.AnchorPoint = Vector2.new(0.5, 0.5)
	hearthGlow.Position = UDim2.fromScale(0.50, 0.40)
	hearthGlow.Size = UDim2.fromScale(0.95, 0.78)
	hearthGlow.BackgroundTransparency = 1
	hearthGlow.Image = VFXAssets.Textures.Wave_2
	hearthGlow.ImageColor3 = Color3.fromHex("#FF6B1A")
	hearthGlow.ImageTransparency = 0.52
	hearthGlow.ZIndex = 54
	hearthGlow.Parent = stage

	local vividFireSeq = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FF9E3D")),
		ColorSequenceKeypoint.new(0.5, Color3.fromHex("#FFD966")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#FFFFFF")),
	})
	local whiteHotSeq = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFE066")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#FFFFFF")),
	})

	local fbOuterId = if VFXAssets.Flipbooks.FB_Fire_4_2 then VFXAssets.Flipbooks.FB_Fire_4_2.Id else ""
	local fbCoreId = if VFXAssets.Flipbooks.FB_Fire_1_2 then VFXAssets.Flipbooks.FB_Fire_1_2.Id else fbOuterId
	local fbSideId = if VFXAssets.Flipbooks.FB_Fire_15 then VFXAssets.Flipbooks.FB_Fire_15.Id else fbCoreId

	local animatedFlames: { { Img: ImageLabel, Offset: number, Fps: number } } = {
		{ Img = createSpriteFlameLayer(stage, "HearthFlameMain", UDim2.fromScale(0.50, 0.62), UDim2.fromScale(0.76, 0.68), fbOuterId, 54, vividFireSeq), Offset = 3, Fps = 22 },
		{ Img = createSpriteFlameLayer(stage, "HearthFlameCore", UDim2.fromScale(0.50, 0.61), UDim2.fromScale(0.52, 0.50), fbCoreId, 55, whiteHotSeq), Offset = 7, Fps = 26 },
		{ Img = createSpriteFlameLayer(stage, "HearthFlameLeft", UDim2.fromScale(0.20, 0.60), UDim2.fromScale(0.36, 0.44), fbSideId, 54, vividFireSeq), Offset = 1, Fps = 20 },
		{ Img = createSpriteFlameLayer(stage, "HearthFlameRight", UDim2.fromScale(0.80, 0.60), UDim2.fromScale(0.36, 0.44), fbSideId, 54, vividFireSeq), Offset = 10, Fps = 20 },
	}

	-- Razor-Sharp Macro First-Person Viewport (CLOSE-UP Anvil + Weapon/Necklace + Held Hammer only!)
	local vp = Instance.new("ViewportFrame")
	vp.Name = "ForgeFirstPersonViewport"
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(165, 132, 108)
	vp.LightColor = Color3.fromRGB(255, 228, 188)
	vp.LightDirection = Vector3.new(-0.35, -0.82, 0.45)
	vp.ZIndex = 56
	vp.Parent = stage

	local worldModel = Instance.new("WorldModel")
	worldModel.Name = "FirstPersonAnvilWorld"
	worldModel.Parent = vp

	local baseCamCF = CFrame.lookAt(Vector3.new(0.28, 2.18, 3.60), Vector3.new(-0.08, 1.16, 0.00))
	local cam = Instance.new("Camera")
	cam.Name = "FirstPersonCamera"
	cam.FieldOfView = 40
	cam.CFrame = baseCamCF
	cam.Parent = vp
	vp.CurrentCamera = cam

	-- Close-Up Anvil Assembly (SmoothPlastic/Metal clean crisp edges, zero muddy Brick/Slate mipmaps!)
	createSmithyPart(worldModel, "AnvilStump", Vector3.new(1.5, 2.0, 2.0), CFrame.new(0, -0.75, 0) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromHex("#472B19"), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	createSmithyPart(worldModel, "AnvilStumpCollar", Vector3.new(0.22, 2.06, 2.06), CFrame.new(0, -0.22, 0) * CFrame.Angles(0, 0, math.pi * 0.5), Color3.fromHex("#252933"), Enum.Material.Metal, Enum.PartType.Cylinder)
	createSmithyPart(worldModel, "AnvilBase", Vector3.new(2.20, 0.34, 1.35), CFrame.new(0, 0.08, 0), Color3.fromHex("#232731"), Enum.Material.Metal)
	createSmithyPart(worldModel, "AnvilWaist", Vector3.new(1.38, 0.38, 0.88), CFrame.new(0, 0.38, 0), Color3.fromHex("#1D212B"), Enum.Material.Metal)
	createSmithyPart(worldModel, "AnvilTopBody", Vector3.new(2.48, 0.46, 1.18), CFrame.new(0, 0.74, 0), Color3.fromHex("#303645"), Enum.Material.Metal)
	createSmithyPart(worldModel, "AnvilFacePlate", Vector3.new(2.38, 0.08, 1.10), CFrame.new(0, 0.99, 0), Color3.fromHex("#464F63"), Enum.Material.Metal)
	createSmithyPart(worldModel, "AnvilHorn", Vector3.new(1.05, 0.30, 0.62), CFrame.new(-1.55, 0.80, 0) * CFrame.Angles(0, 0, math.rad(7)), Color3.fromHex("#383F50"), Enum.Material.Metal)
	createSmithyPart(worldModel, "AnvilHeel", Vector3.new(0.55, 0.30, 0.88), CFrame.new(1.35, 0.80, 0), Color3.fromHex("#303645"), Enum.Material.Metal)

	-- Crisp Detailed Forged Gear Workpiece centered right on the Anvil Face Plate (Y = 1.07)
	local wpPos = Vector3.new(-0.08, 1.07, 0.02)
	local wpAngle = CFrame.Angles(0, math.rad(-14), 0)
	local wpBlade = createSmithyPart(worldModel, "SwordBladeOuter", Vector3.new(1.56, 0.07, 0.34), CFrame.new(wpPos), Color3.fromHex("#E2E8F0"), Enum.Material.Metal)
	local wpHotCore = createSmithyPart(worldModel, "SwordMoltenCore", Vector3.new(1.36, 0.09, 0.14), CFrame.new(wpPos), Color3.fromHex("#FF6B1A"), Enum.Material.Neon)
	local wpTip = createSmithyPart(worldModel, "SwordTip", Vector3.new(0.28, 0.07, 0.24), CFrame.new(wpPos), Color3.fromHex("#E2E8F0"), Enum.Material.Metal)
	local wpGuard = createSmithyPart(worldModel, "SwordCrossguard", Vector3.new(0.16, 0.14, 0.72), CFrame.new(wpPos), Color3.fromHex("#F59E0B"), Enum.Material.Metal)
	local wpGrip = createSmithyPart(worldModel, "SwordGrip", Vector3.new(0.46, 0.11, 0.16), CFrame.new(wpPos), Color3.fromHex("#4F2D19"), Enum.Material.SmoothPlastic)
	local wpPommel = createSmithyPart(worldModel, "SwordPommel", Vector3.new(0.22, 0.14, 0.24), CFrame.new(wpPos), Color3.fromHex("#F59E0B"), Enum.Material.Metal)

	local function applyWorkpieceVisual(slot: Types.EquipmentSlot, tier: number)
		local tVis = TIER_VISUALS[tier] or TIER_VISUALS[1]
		local steelTint = if tier == 3 then Color3.fromHex("#FDE68A") elseif tier == 2 then Color3.fromHex("#DDD6FE") else Color3.fromHex("#CBD5E1")
		local moltenCol = Color3.fromHex("#FF7A18"):Lerp(tVis.Color, 0.38)
		wpHotCore.Color = moltenCol
		if slot == "Necklace" then
			wpBlade.Shape = Enum.PartType.Cylinder
			wpBlade.Size = Vector3.new(0.10, 0.86, 0.86)
			wpBlade.Color = Color3.fromHex("#334155"):Lerp(tVis.Color, 0.28)
			wpBlade.CFrame = CFrame.new(wpPos.X, wpPos.Y + 0.02, wpPos.Z) * CFrame.Angles(0, 0, math.pi * 0.5)

			wpHotCore.Shape = Enum.PartType.Cylinder
			wpHotCore.Size = Vector3.new(0.14, 0.44, 0.44)
			wpHotCore.CFrame = CFrame.new(wpPos.X, wpPos.Y + 0.03, wpPos.Z) * CFrame.Angles(0, 0, math.pi * 0.5)

			wpGuard.Shape = Enum.PartType.Cylinder
			wpGuard.Size = Vector3.new(0.11, 0.64, 0.64)
			wpGuard.Color = tVis.Color
			wpGuard.CFrame = CFrame.new(wpPos.X, wpPos.Y + 0.025, wpPos.Z) * CFrame.Angles(0, 0, math.pi * 0.5)

			wpTip.Transparency = 0
			wpTip.Shape = Enum.PartType.Cylinder
			wpTip.Size = Vector3.new(0.08, 0.24, 0.24)
			wpTip.Color = Color3.fromHex("#FACC15")
			wpTip.CFrame = CFrame.new(wpPos.X, wpPos.Y + 0.01, wpPos.Z - 0.50) * CFrame.Angles(0, 0, math.pi * 0.5)

			wpGrip.Transparency = 1
			wpPommel.Transparency = 1
		else
			local cfBase = CFrame.new(wpPos) * wpAngle
			wpBlade.Shape = Enum.PartType.Block
			wpBlade.Size = Vector3.new(1.38 + (tier - 1) * 0.14, 0.08, 0.30 + (tier - 1) * 0.05)
			wpBlade.Color = steelTint
			wpBlade.CFrame = cfBase * CFrame.new(-0.18, 0, 0)

			wpHotCore.Shape = Enum.PartType.Block
			wpHotCore.Size = Vector3.new(1.22 + (tier - 1) * 0.12, 0.10, 0.12)
			wpHotCore.CFrame = cfBase * CFrame.new(-0.18, 0.01, 0)

			wpTip.Transparency = 0
			wpTip.Shape = Enum.PartType.Block
			wpTip.Size = Vector3.new(0.28, 0.08, 0.22)
			wpTip.Color = steelTint
			wpTip.CFrame = cfBase * CFrame.new(-0.96 - (tier - 1) * 0.06, 0, 0) * CFrame.Angles(0, math.rad(45), 0)

			wpGuard.Shape = Enum.PartType.Block
			wpGuard.Size = Vector3.new(0.16, 0.15, 0.68 + (tier - 1) * 0.08)
			wpGuard.Color = tVis.Color
			wpGuard.CFrame = cfBase * CFrame.new(0.54, 0.01, 0)

			wpGrip.Transparency = 0
			wpGrip.CFrame = cfBase * CFrame.new(0.84, 0, 0)

			wpPommel.Transparency = 0
			wpPommel.Color = tVis.Color
			wpPommel.CFrame = cfBase * CFrame.new(1.12, 0, 0)
		end
	end
	applyWorkpieceVisual(initSlot, initTier)

	-- First-Person AAA Master Blacksmith Forge Hammer (59 sculpted parts, exact striking tip for 0-error contact)
	local hammerModel = Instance.new("Model")
	hammerModel.Name = "FirstPersonHammer"
	hammerModel.Parent = worldModel

	local hPivot = createSmithyPart(hammerModel, "HammerPivot", Vector3.new(0.2, 0.2, 0.2), CFrame.new(), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	hPivot.Transparency = 1
	hammerModel.PrimaryPart = hPivot

	local hammerOffsets: { { Part: Part, Rel: CFrame } } = {}
	do
		local S = 0.28
		local HY = 1.48
		local basisRot = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 1, 0), Vector3.new(0, 0, -1), Vector3.new(-1, 0, 0))
		local originCF = CFrame.new(0, -0.02, -1.62 + HY * S) * basisRot

		local OBSIDIAN_IRON = Color3.fromRGB(32, 36, 46)
		local STEEL_DARK    = Color3.fromRGB(54, 60, 74)
		local STEEL_BRIGHT  = Color3.fromRGB(134, 146, 168)
		local FORGE_GOLD    = Color3.fromRGB(232, 174, 58)
		local BRONZE_WARM   = Color3.fromRGB(154, 102, 42)
		local EMBER_ORANGE  = Color3.fromRGB(255, 108, 22)
		local EMBER_CORE    = Color3.fromRGB(255, 195, 72)
		local HARDWOOD      = Color3.fromRGB(68, 38, 22)
		local LEATHER_A     = Color3.fromRGB(34, 20, 16)
		local LEATHER_B     = Color3.fromRGB(48, 28, 20)

		local function addHPart(name: string, size: Vector3, localCF: CFrame, col: Color3, mat: Enum.Material?, shape: Enum.PartType?)
			local scaledCF = CFrame.new(localCF.Position * S) * (localCF - localCF.Position)
			local relCF = originCF * scaledCF
			local p = createSmithyPart(hammerModel, name, size * S, relCF, col, mat or Enum.Material.Metal, shape)
			table.insert(hammerOffsets, { Part = p, Rel = relCF })
		end

		-- 1) Ergonomic rounded hardwood shaft + steel spine
		addHPart("HandleShaft", Vector3.new(3.7, 0.30, 0.30), CFrame.new(0, -0.35, 0) * CFrame.Angles(0, 0, math.rad(90)), HARDWOOD, Enum.Material.Wood, Enum.PartType.Cylinder)
		addHPart("ShaftSpine", Vector3.new(0.12, 1.35, 0.34), CFrame.new(0, 0.25, 0), STEEL_DARK)

		-- 2) Spiral leather grip wraps + gold collars
		for i = 0, 6 do
			local y = -1.72 + i * 0.21
			addHPart("GripWrap_" .. i, Vector3.new(0.16, 0.36, 0.36), CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90 + (if i % 2 == 0 then 6 else -6))), if i % 2 == 0 then LEATHER_A else LEATHER_B, Enum.Material.Fabric, Enum.PartType.Cylinder)
		end
		for _, gy in ipairs({ -1.86, -0.34 }) do
			addHPart("GripCollar", Vector3.new(0.12, 0.42, 0.42), CFrame.new(0, gy, 0) * CFrame.Angles(0, 0, math.rad(90)), FORGE_GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
		end

		-- 3) Sculpted pommel with glowing ember core
		addHPart("PommelNeck", Vector3.new(0.20, 0.38, 0.38), CFrame.new(0, -2.02, 0) * CFrame.Angles(0, 0, math.rad(90)), BRONZE_WARM, Enum.Material.Metal, Enum.PartType.Cylinder)
		addHPart("PommelCrown", Vector3.new(0.24, 0.54, 0.54), CFrame.new(0, -2.22, 0) * CFrame.Angles(0, 0, math.rad(90)), FORGE_GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
		addHPart("PommelSpike", Vector3.new(0.28, 0.24, 0.28), CFrame.new(0, -2.42, 0) * CFrame.Angles(0, math.rad(45), 0), STEEL_BRIGHT)
		addHPart("PommelEmber", Vector3.new(0.22, 0.22, 0.22), CFrame.new(0, -2.22, 0), EMBER_ORANGE, Enum.Material.Neon, Enum.PartType.Ball)

		-- 4) Forged neck socket + top crown finial
		addHPart("NeckRingLow", Vector3.new(0.14, 0.48, 0.48), CFrame.new(0, 0.56, 0) * CFrame.Angles(0, 0, math.rad(90)), FORGE_GOLD, Enum.Material.Metal, Enum.PartType.Cylinder)
		addHPart("NeckSocket", Vector3.new(0.54, 0.36, 0.58), CFrame.new(0, 0.78, 0), OBSIDIAN_IRON)
		addHPart("NeckGoldBand", Vector3.new(0.64, 0.12, 0.68), CFrame.new(0, 0.94, 0), FORGE_GOLD)
		addHPart("TopCrestBase", Vector3.new(0.66, 0.14, 0.66), CFrame.new(0, 2.08, 0), FORGE_GOLD)
		addHPart("TopCrestMid", Vector3.new(0.46, 0.18, 0.46), CFrame.new(0, 2.22, 0) * CFrame.Angles(0, math.rad(45), 0), STEEL_DARK)
		addHPart("TopCrestGem", Vector3.new(0.18, 0.18, 0.18), CFrame.new(0, 2.34, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0), EMBER_CORE, Enum.Material.Neon)

		-- 5) Octagonal beveled heavy blacksmith head
		addHPart("HeadOctA", Vector3.new(2.10, 0.96, 1.12), CFrame.new(0, HY, 0), OBSIDIAN_IRON)
		addHPart("HeadOctB", Vector3.new(2.06, 1.12, 0.96), CFrame.new(0, HY, 0), STEEL_DARK)
		for _, sy in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				addHPart("HeadChamfer", Vector3.new(2.04, 0.24, 0.24), CFrame.new(0, HY + sy * 0.44, sz * 0.44) * CFrame.Angles(math.rad(45), 0, 0), STEEL_DARK)
			end
		end

		-- Ornate gold binding straps + rivets
		for _, sx in ipairs({ -0.60, 0.60 }) do
			addHPart("GoldStrapA", Vector3.new(0.16, 1.02, 1.20), CFrame.new(sx, HY, 0), FORGE_GOLD)
			addHPart("GoldStrapB", Vector3.new(0.16, 1.20, 1.02), CFrame.new(sx, HY, 0), FORGE_GOLD)
			for _, rz in ipairs({ -0.60, 0.60 }) do
				for _, ry in ipairs({ -0.32, 0.32 }) do
					addHPart("Rivet", Vector3.new(0.08, 0.08, 0.08), CFrame.new(sx, HY + ry, rz), Color3.fromRGB(255, 228, 140), Enum.Material.Metal, Enum.PartType.Ball)
				end
			end
		end

		-- Molten ember rune engraving (front & back)
		for _, fz in ipairs({ -0.57, 0.57 }) do
			addHPart("RuneChannel", Vector3.new(1.06, 0.08, 0.04), CFrame.new(0, HY, fz), EMBER_ORANGE, Enum.Material.Neon)
			addHPart("RuneDiamondOuter", Vector3.new(0.38, 0.38, 0.05), CFrame.new(0, HY, fz) * CFrame.Angles(0, 0, math.rad(45)), EMBER_ORANGE, Enum.Material.Neon)
			addHPart("RuneDiamondInner", Vector3.new(0.22, 0.22, 0.07), CFrame.new(0, HY, fz) * CFrame.Angles(0, 0, math.rad(45)), EMBER_CORE, Enum.Material.Neon)
			addHPart("RuneCenterStud", Vector3.new(0.10, 0.10, 0.09), CFrame.new(0, HY, fz) * CFrame.Angles(0, 0, math.rad(45)), FORGE_GOLD)
		end

		-- Flared octagonal striking faces + molten seams
		for _, side in ipairs({ -1, 1 }) do
			addHPart("MoltenSeamA", Vector3.new(0.10, 0.92, 1.06), CFrame.new(side * 1.08, HY, 0), EMBER_ORANGE, Enum.Material.Neon)
			addHPart("MoltenSeamB", Vector3.new(0.10, 1.06, 0.92), CFrame.new(side * 1.08, HY, 0), EMBER_ORANGE, Enum.Material.Neon)
			addHPart("FaceCollarA", Vector3.new(0.22, 1.06, 1.26), CFrame.new(side * 1.24, HY, 0), STEEL_DARK)
			addHPart("FaceCollarB", Vector3.new(0.22, 1.26, 1.06), CFrame.new(side * 1.24, HY, 0), FORGE_GOLD)
			addHPart("ImpactFaceA", Vector3.new(0.14, 0.92, 1.12), CFrame.new(side * 1.40, HY, 0), STEEL_BRIGHT)
			addHPart("ImpactFaceB", Vector3.new(0.14, 1.12, 0.92), CFrame.new(side * 1.40, HY, 0), STEEL_BRIGHT)
		end
	end
	local function setHammerCF(cf: CFrame)
		hPivot.CFrame = cf
		for _, item in ipairs(hammerOffsets) do
			item.Part.CFrame = cf * item.Rel
		end
	end

	-- Solve exact ready/cocked/hit poses directly from the 3D hammer-on-item contact point
	local STRIKE_TIP_LOCAL = Vector3.new(0, -0.43, -1.62)
	local READY_ROT = CFrame.Angles(math.rad(16), math.rad(28), math.rad(-10))
	local COCKED_ROT = CFrame.Angles(math.rad(36), math.rad(24), math.rad(-6))
	local HIT_ROT = CFrame.Angles(math.rad(-12), math.rad(32), math.rad(-4))

	local contactTarget = Vector3.new(-0.22, 1.12, 0.02)
	local readyCF = CFrame.new()
	local cockedCF = CFrame.new()
	local hitCF = CFrame.new()

	local function syncContactAndHammerPoses(slot: Types.EquipmentSlot)
		if slot == "Necklace" then
			contactTarget = Vector3.new(-0.08, 1.16, 0.02)
		else
			contactTarget = Vector3.new(-0.22, 1.12, 0.02)
		end
		hitCF = CFrame.new(contactTarget - (HIT_ROT * STRIKE_TIP_LOCAL)) * HIT_ROT
		readyCF = CFrame.new(contactTarget + Vector3.new(0.48, 0.42, 0.22) - (READY_ROT * STRIKE_TIP_LOCAL)) * READY_ROT
		cockedCF = CFrame.new(contactTarget + Vector3.new(0.34, 0.78, 0.24) - (COCKED_ROT * STRIKE_TIP_LOCAL)) * COCKED_ROT
	end
	syncContactAndHammerPoses(initSlot)
	setHammerCF(readyCF)

	-- 3D Contact Flash & Flying Ember Sparks right inside WorldModel at exact contact point
	local impactFlashBall = createSmithyPart(worldModel, "ImpactContactFlash", Vector3.new(0.2, 0.14, 0.2), CFrame.new(contactTarget), Color3.fromHex("#FFF7AE"), Enum.Material.Neon, Enum.PartType.Ball)
	impactFlashBall.Transparency = 1
	local impactFlashRing = createSmithyPart(worldModel, "ImpactContactRing", Vector3.new(0.3, 0.03, 0.3), CFrame.new(contactTarget), Color3.fromHex("#FF9E2C"), Enum.Material.Neon, Enum.PartType.Cylinder)
	impactFlashRing.Transparency = 1

	local SPARK3D_COUNT = 8
	local sparks3D: { { Part: Part, Vel: Vector3 } } = {}
	for i = 1, SPARK3D_COUNT do
		local sp = createSmithyPart(worldModel, "Impact3DSpark_" .. tostring(i), Vector3.new(0.06, 0.06, 0.14), CFrame.new(contactTarget), if (i % 2 == 0) then Color3.fromHex("#FFFBEB") else Color3.fromHex("#FF8A1A"), Enum.Material.Neon)
		sp.Transparency = 1
		table.insert(sparks3D, { Part = sp, Vel = Vector3.new() })
	end

	local function projectToStageScale(worldPos: Vector3): (number, number)
		local rel = cam.CFrame:PointToObjectSpace(worldPos)
		if rel.Z >= -0.05 then
			return 0.5, 0.5
		end
		local absW = vp.AbsoluteSize.X
		local absH = vp.AbsoluteSize.Y
		local aspect = if absH > 1 then (absW / absH) else 1.36
		local tanHalfFov = math.tan(math.rad(cam.FieldOfView * 0.5))
		local u = 0.5 + (rel.X / (-rel.Z * tanHalfFov * aspect)) * 0.5
		local v = 0.5 - (rel.Y / (-rel.Z * tanHalfFov)) * 0.5
		return math.clamp(u, 0.08, 0.92), math.clamp(v, 0.08, 0.92)
	end

	-- Floating Spark Embers + Shockwave Burst VFX anchored directly to projected contact point
	LivingUIMotion.AttachAmbientBokeh(stage, Color3.fromHex("#FF8A1A"), 16)

	local impactAnchor = Instance.new("Frame")
	impactAnchor.Name = "AnvilImpactAnchor"
	impactAnchor.AnchorPoint = Vector2.new(0.5, 0.5)
	impactAnchor.Position = UDim2.fromScale(0.46, 0.51)
	impactAnchor.Size = UDim2.fromOffset(0, 0)
	impactAnchor.BackgroundTransparency = 1
	impactAnchor.ZIndex = 58
	impactAnchor.Parent = stage

	local sparkRing = Instance.new("ImageLabel")
	sparkRing.Name = "AnvilImpactWave"
	sparkRing.AnchorPoint = Vector2.new(0.5, 0.5)
	sparkRing.Position = UDim2.fromScale(0.5, 0.5)
	sparkRing.Size = UDim2.fromOffset(40, 40)
	sparkRing.BackgroundTransparency = 1
	sparkRing.Image = VFXAssets.Textures.Wave_2
	sparkRing.ImageColor3 = Color3.fromHex("#FFD147")
	sparkRing.ImageTransparency = 1
	sparkRing.ZIndex = 58
	sparkRing.Parent = impactAnchor

	local strikeStar = Instance.new("ImageLabel")
	strikeStar.Name = "AnvilStrikeStar"
	strikeStar.AnchorPoint = Vector2.new(0.5, 0.5)
	strikeStar.Position = UDim2.fromScale(0.5, 0.5)
	strikeStar.Size = UDim2.fromOffset(72, 72)
	strikeStar.BackgroundTransparency = 1
	strikeStar.Image = VFXAssets.Textures.Star_9
	strikeStar.ImageColor3 = Color3.fromHex("#FFE066")
	strikeStar.ImageTransparency = 1
	strikeStar.ZIndex = 58
	strikeStar.Parent = impactAnchor

	local camShakeAmp = 0.0
	local spark3DAge = -1.0
	local spark3DPower = 1.0
	local function playAnvilSpark(powerScale: number)
		local u, v = projectToStageScale(contactTarget)
		impactAnchor.Position = UDim2.fromScale(u, v)

		camShakeAmp = math.min(0.08, 0.045 * powerScale)
		sparkRing.Size = UDim2.fromOffset(36, 36)
		sparkRing.ImageTransparency = 0.04
		strikeStar.Size = UDim2.fromOffset(58 * powerScale, 58 * powerScale)
		strikeStar.ImageTransparency = 0.02
		strikeStar.Rotation = math.random(-40, 40)
		TweenService:Create(sparkRing, TweenInfo.new(0.28, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(190 * powerScale, 190 * powerScale),
			ImageTransparency = 1,
		}):Play()
		TweenService:Create(strikeStar, TweenInfo.new(0.22, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(165 * powerScale, 165 * powerScale),
			ImageTransparency = 1,
		}):Play()
		AnimeTheme.EmitSparkBurst(impactAnchor, Color3.fromHex("#FFD147"))

		spark3DAge = 0.0
		spark3DPower = powerScale
		impactFlashBall.CFrame = CFrame.new(contactTarget)
		impactFlashBall.Size = Vector3.new(0.24 * powerScale, 0.14, 0.24 * powerScale)
		impactFlashBall.Transparency = 0.06
		impactFlashRing.CFrame = CFrame.new(contactTarget) * CFrame.Angles(0, 0, math.pi * 0.5)
		impactFlashRing.Size = Vector3.new(0.04, 0.28 * powerScale, 0.28 * powerScale)
		impactFlashRing.Transparency = 0.08
		for i, sp in ipairs(sparks3D) do
			local ang = ((i - 1) / SPARK3D_COUNT) * math.pi * 2 + (math.random() - 0.5) * 0.45
			local spd = (2.4 + math.random() * 1.8) * math.max(1.0, powerScale * 0.85)
			local vy = 1.4 + math.random() * 1.9
			sp.Vel = Vector3.new(math.cos(ang) * spd, vy, math.sin(ang) * spd * 0.65)
			sp.Part.CFrame = CFrame.lookAt(contactTarget, contactTarget + sp.Vel)
			sp.Part.Transparency = 0.04
		end
	end

	-- Bottom status pill
	local statusBadge = Instance.new("Frame")
	statusBadge.AnchorPoint = Vector2.new(0.5, 1)
	statusBadge.Position = UDim2.new(0.5, 0, 1, -12)
	statusBadge.Size = UDim2.fromOffset(270, 26)
	statusBadge.BackgroundColor3 = Color3.fromHex("#090504")
	statusBadge.BackgroundTransparency = 0.14
	statusBadge.BorderSizePixel = 0
	statusBadge.ZIndex = 59
	statusBadge.Parent = stage
	AnimeTheme.AddCorner(statusBadge, UDim.new(0.5, 0))
	AnimeTheme.AddGlassStroke(statusBadge, Color3.fromHex("#F97316"), 1.0, 0.3)
	local tierInitCfg = GameConfig.Forge.MaterialTiers[initTier]
	local tmplInit = if tierInitCfg and tierInitCfg.Templates then tierInitCfg.Templates[initSlot] else nil
	local baseCaption = if tmplInit then string.upper(tmplInit.Name) else "ANVIL"
	local stageTag = makeLabel(statusBadge, baseCaption, UDim2.fromScale(1, 1), UDim2.new(), 10, Color3.fromHex("#FDBA74"), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.3, 60)

	-- Active 3-Strike Craft Sequence State (negative = calm idle poise; >=0 = hammering 3 metallic clinks!)
	local craftAnimClock = -1.0
	local firedHits: { [number]: boolean } = {}
	local STRIKE_DURATION = 0.44
	local TOTAL_SEQ_SEC = 1.38

	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function(dt: number)
		if not stage.Parent then
			if conn then
				conn:Disconnect()
				conn = nil
			end
			return
		end
		local now = os.clock()

		if craftAnimClock >= 0 then
			craftAnimClock += dt
			if craftAnimClock >= TOTAL_SEQ_SEC then
				craftAnimClock = -1.0
				stageTag.Text = baseCaption
				local tVis = TIER_VISUALS[selectedForgeTier] or TIER_VISUALS[1]
				wpHotCore.Color = Color3.fromHex("#FF7A18"):Lerp(tVis.Color, 0.38)
			else
				local strikeIdx = math.clamp(math.floor(craftAnimClock / STRIKE_DURATION) + 1, 1, 3)
				local localT = (craftAnimClock - (strikeIdx - 1) * STRIKE_DURATION) / STRIKE_DURATION
				local curCF: CFrame
				if localT < 0.44 then
					local u = localT / 0.44
					curCF = readyCF:Lerp(cockedCF, math.sin(u * math.pi * 0.5))
				elseif localT < 0.62 then
					local u = (localT - 0.44) / 0.18
					curCF = cockedCF:Lerp(hitCF, u * u * u)
				elseif localT < 0.70 then
					curCF = hitCF
				else
					local u = (localT - 0.70) / 0.30
					curCF = hitCF:Lerp(readyCF, u)
				end
				setHammerCF(curCF)

				-- Trigger VFX + single-strike metallic SFX on exact hitCF contact frame (localT >= 0.62)
				if localT >= 0.62 and not firedHits[strikeIdx] then
					firedHits[strikeIdx] = true
					stageTag.Text = string.format("FORGING HAMMER %d/3!", strikeIdx)
					wpHotCore.Color = Color3.fromHex("#FFFBEB")
					playAnvilSpark(if strikeIdx == 3 then 1.50 else 1.05)
					playAnvilClinkSfx(strikeIdx)
				elseif localT < 0.44 then
					local tVis = TIER_VISUALS[selectedForgeTier] or TIER_VISUALS[1]
					wpHotCore.Color = Color3.fromHex("#FF7A18"):Lerp(tVis.Color, 0.38)
				end
			end
		else
			-- Calm first-person ready breathing hover
			local breatheY = 0.025 * math.sin(now * 2.1)
			local breatheRot = math.rad(1.6) * math.sin(now * 1.6)
			setHammerCF(readyCF * CFrame.new(0, breatheY, 0) * CFrame.Angles(breatheRot, 0, 0))
		end

		-- Update 3D contact flash & arcing sparks in WorldModel
		if spark3DAge >= 0 then
			spark3DAge += dt
			local life = 0.32
			if spark3DAge >= life then
				spark3DAge = -1.0
				impactFlashBall.Transparency = 1
				impactFlashRing.Transparency = 1
				for _, sp in ipairs(sparks3D) do
					sp.Part.Transparency = 1
				end
			else
				local p = spark3DAge / life
				local ballScale = 0.24 * spark3DPower * (1 + p * 1.9)
				impactFlashBall.Size = Vector3.new(ballScale, 0.16 * (1 - p * 0.4), ballScale)
				impactFlashBall.Transparency = math.clamp(0.06 + p * 0.94, 0, 1)

				local ringDiam = (0.28 + p * 1.15) * spark3DPower
				impactFlashRing.Size = Vector3.new(0.03, ringDiam, ringDiam)
				impactFlashRing.Transparency = math.clamp(0.08 + p * 0.92, 0, 1)

				for _, sp in ipairs(sparks3D) do
					local pos = sp.Part.Position + sp.Vel * dt
					sp.Vel = Vector3.new(sp.Vel.X * 0.96, sp.Vel.Y - 9.2 * dt, sp.Vel.Z * 0.96)
					local lookDir = if sp.Vel.Magnitude > 0.05 then sp.Vel.Unit else Vector3.yAxis
					sp.Part.CFrame = CFrame.lookAt(pos, pos + lookDir)
					sp.Part.Transparency = math.clamp(0.04 + (p * p) * 0.96, 0, 1)
				end
			end
		end

		-- Smooth macro camera impact punch settle
		if camShakeAmp > 0.001 then
			camShakeAmp = math.max(0, camShakeAmp - dt * 0.28)
			local jx = (math.random() - 0.5) * camShakeAmp
			local jy = -camShakeAmp * 0.85 + (math.random() - 0.5) * camShakeAmp * 0.5
			cam.CFrame = baseCamCF * CFrame.new(jx, jy, -camShakeAmp * 0.6)
		else
			cam.CFrame = baseCamCF
		end

		-- Roaring hearth fire animation (crisp 4x4 sprite stepping + soft heat pulse)
		local pulse = 0.5 + 0.5 * math.sin(now * 7.5)
		hearthGlow.ImageTransparency = 0.46 - 0.14 * pulse
		for _, fl in ipairs(animatedFlames) do
			local fIdx = (math.floor(now * fl.Fps) + fl.Offset) % 16
			local col = fIdx % 4
			local row = math.floor(fIdx / 4)
			fl.Img.ImageRectOffset = Vector2.new(col * 256, row * 256)
		end
	end)

	stage.Destroying:Connect(function()
		if conn then
			conn:Disconnect()
			conn = nil
		end
	end)

	forgeUpdateWorkpiece = function(slot: Types.EquipmentSlot, tier: number)
		applyWorkpieceVisual(slot, tier)
		syncContactAndHammerPoses(slot)
		if craftAnimClock < 0 then
			setHammerCF(readyCF)
		end
		local tierCfg = GameConfig.Forge.MaterialTiers[tier]
		local tmpl = if tierCfg and tierCfg.Templates then tierCfg.Templates[slot] else nil
		baseCaption = if tmpl then string.upper(tmpl.Name) else "ANVIL"
		if craftAnimClock < 0 then
			stageTag.Text = baseCaption
		end
	end
	forgeTriggerStrike = function()
		craftAnimClock = 0.0
		firedHits = {}
	end
end

-- ============================================================================
-- STATION 6: BLACKSMITH FORGE (FULLSCREEN INVENTORY-STYLE HUB + 3D SMITHY)
-- ============================================================================
local function buildForgeStation(container: Frame, profile: Types.PlayerProfileData?)
	local canReuseForgeStage = (selectedForgeTab == "Forge")
		and (container:FindFirstChild("ForgeBody") ~= nil)
		and ((container:FindFirstChild("ForgeBody") :: Instance):FindFirstChild("ForgeCenterStage") ~= nil)

	local body: Frame
	if canReuseForgeStage then
		body = container:FindFirstChild("ForgeBody") :: Frame
		for _, nameToDestroy in ipairs({ "ForgeLeftCatalog", "ForgeRightInfo" }) do
			local oldSide = body:FindFirstChild(nameToDestroy)
			if oldSide then
				oldSide:Destroy()
			end
		end
	else
		forgeUpdateWorkpiece = nil
		forgeTriggerStrike = nil
		clearChildren(container)
		body = Instance.new("Frame")
		body.Name = "ForgeBody"
		body.Position = UDim2.fromOffset(0, 0)
		body.Size = UDim2.fromScale(1, 1)
		body.BackgroundTransparency = 1
		body.ZIndex = 54
		body.Parent = container
	end

	local forgeLv = if profile then math.max(1, profile.ForgeLevel or 1) else 1
	local forgeXP = if profile then math.max(0, profile.ForgeXP or 0) else 0
	local reqXP = GameConfig.Forge.GetRequiredForgeXP(forgeLv)
	local highestFloor = if profile then math.max(1, profile.HighestTowerFloor or 1) else 1
	local coinHave = if profile and profile.Currencies then math.floor(profile.Currencies.TowerCoin or 0) else 0
	local gemHave = if profile and profile.Currencies then math.floor(profile.Currencies.Gems or 0) else 0
	local mats = if profile and profile.Materials then profile.Materials else {}
	local bonusPct = math.floor((forgeLv - 1) * GameConfig.Forge.ForgeLevelStatBonusPerLevel * 100 + 0.5)

	-- Sync fullscreen TopNavBar pills & active tab highlights
	for tId, btnHandle in pairs(forgeTabBtns) do
		local pr = if selectedForgeTab == tId then UITheme.ButtonPresets.Orange else UITheme.ButtonPresets.DarkTab
		btnHandle.Gradient.Color = ColorSequence.new(pr.Top, pr.Bottom)
	end
	if forgeLvBadgeLabel then
		forgeLvBadgeLabel.Text = string.format("Lv.%d (+%d%%)", forgeLv, bonusPct)
	end
	if forgeCoinLabel then
		forgeCoinLabel.Text = if coinHave >= 1000000 then AnimeTheme.FormatCompact(coinHave) else AnimeTheme.FormatNumber(coinHave)
	end
	if forgeGemLabel then
		forgeGemLabel.Text = if gemHave >= 10000000 then AnimeTheme.FormatCompact(gemHave) else AnimeTheme.FormatNumber(gemHave)
	end

	if selectedForgeTab == "Forge" then
		-- 3-Column Fullscreen Forge: Left Catalog (28%) | Center 3D Blazing Forge + Player Hammering (44%) | Right Item & Materials (28%)
		local leftPanel = UIComponents.CreateRecessedPanel(body, UDim2.new(0.28, -4, 1, 0), UDim2.fromOffset(0, 0))
		leftPanel.Name = "ForgeLeftCatalog"

		if not canReuseForgeStage then
			buildForgeSmithyStage(body, selectedForgeSlot, selectedForgeTier)
		elseif forgeUpdateWorkpiece then
			forgeUpdateWorkpiece(selectedForgeSlot, selectedForgeTier)
		end

		local rightPanel = UIComponents.CreateRecessedPanel(body, UDim2.new(0.28, -4, 1, 0), UDim2.new(0.72, 4, 0, 0))
		rightPanel.Name = "ForgeRightInfo"

		-- Slot Filter Tabs (ALL / WEAPONS / NECKLACES)
		local filterRow = Instance.new("Frame")
		filterRow.Position = UDim2.fromOffset(8, 8)
		filterRow.Size = UDim2.new(1, -16, 0, 28)
		filterRow.BackgroundTransparency = 1
		filterRow.ZIndex = 56
		filterRow.Parent = leftPanel
		for fIdx, fMode in ipairs({ "All", "Weapon", "Necklace" } :: { "All" | Types.EquipmentSlot }) do
			UIComponents.CreateGlossyButton({
				Parent = filterRow,
				Text = if fMode == "All" then "ALL" elseif fMode == "Weapon" then "WEAPONS" else "NECKLACES",
				Size = UDim2.new(0.333, -4, 1, 0),
				Position = UDim2.new((fIdx - 1) * 0.333, (fIdx - 1) * 2, 0, 0),
				TextSize = 11,
				Preset = if selectedForgeCatalogFilter == fMode then "Orange" else "DarkTab",
				ZIndex = 57,
				OnActivated = function()
					selectedForgeCatalogFilter = fMode
					refreshStationContent("Forge", true)
				end,
			})
		end

		-- Left Scrollable Item Catalog
		local itemScroll = Instance.new("ScrollingFrame")
		itemScroll.Position = UDim2.fromOffset(6, 42)
		itemScroll.Size = UDim2.new(1, -12, 1, -48)
		itemScroll.BackgroundTransparency = 1
		itemScroll.BorderSizePixel = 0
		itemScroll.ScrollBarThickness = 5
		itemScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		itemScroll.CanvasSize = UDim2.new()
		itemScroll.ZIndex = 55
		itemScroll.Parent = leftPanel
		AnimeTheme.StyleScrollingFrame(itemScroll)

		local itemGrid = Instance.new("UIGridLayout")
		itemGrid.FillDirection = Enum.FillDirection.Horizontal
		itemGrid.FillDirectionMaxCells = 2
		itemGrid.CellSize = UDim2.new(0.5, -4, 0, 96)
		itemGrid.CellPadding = UDim2.fromOffset(6, 8)
		itemGrid.SortOrder = Enum.SortOrder.LayoutOrder
		itemGrid.Parent = itemScroll

		local itemOrder = 0
		for tier, tCfg in ipairs(GameConfig.Forge.MaterialTiers) do
			local vis = TIER_VISUALS[tier] or TIER_VISUALS[1]
			local unlocked = (forgeLv >= tCfg.RequiredForgeLevel) and (highestFloor >= tCfg.RequiredTowerFloor)
			local matsOk = coinHave >= tCfg.TowerCoinCost
			if matsOk then
				for mId, need in pairs(tCfg.CraftMaterials) do
					if (mats[mId] or 0) < need then
						matsOk = false
						break
					end
				end
			end

			for _, slot in ipairs(FORGE_SLOTS) do
				if selectedForgeCatalogFilter == "All" or selectedForgeCatalogFilter == slot then
					local tmpl = tCfg.Templates and tCfg.Templates[slot]
					if tmpl then
						itemOrder += 1
						local isSel = (selectedForgeTier == tier and selectedForgeSlot == slot)
						local scaledStat = math.floor(tmpl.BaseStat * (1 + (forgeLv - 1) * GameConfig.Forge.ForgeLevelStatBonusPerLevel) + 0.5)

						local card = Instance.new("TextButton")
						card.Name = string.format("ForgeItem_T%d_%s", tier, slot)
						card.LayoutOrder = itemOrder
						card.BackgroundColor3 = if isSel then vis.Color:Lerp(Color3.fromHex("#0D1018"), 0.78) else Color3.fromHex("#0C0E16")
						card.BackgroundTransparency = 0.04
						card.BorderSizePixel = 0
						card.AutoButtonColor = false
						card.Text = ""
						card.ZIndex = 56
						card.Parent = itemScroll
						AnimeTheme.AddCorner(card, UDim.new(0, 10))

						local st = Instance.new("UIStroke")
						st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
						st.LineJoinMode = Enum.LineJoinMode.Round
						st.Color = if isSel then Color3.fromHex("#FACC15") elseif (unlocked and matsOk) then Color3.fromHex("#22C55E") else vis.Color
						st.Thickness = if isSel then 2.0 else 1.2
						st.Transparency = if isSel then 0.02 else 0.35
						st.Parent = card
						AnimeTheme.AttachCardHoverSnap(card, st)

						local iconFrame = Instance.new("Frame")
						iconFrame.AnchorPoint = Vector2.new(0.5, 0)
						iconFrame.Position = UDim2.new(0.5, 0, 0, 8)
						iconFrame.Size = UDim2.fromOffset(42, 42)
						iconFrame.BackgroundColor3 = vis.Bg
						iconFrame.BorderSizePixel = 0
						iconFrame.ZIndex = 57
						iconFrame.Parent = card
						AnimeTheme.AddCorner(iconFrame, UDim.new(0, 8))
						AnimeTheme.AddGlassStroke(iconFrame, vis.Color, 1.2, 0.25)

						AnimeIcons.CreateImage(iconFrame, AnimeIcons.GetEquipArtKey(tmpl.EquipId, slot, tier), {
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromScale(0.5, 0.5),
							Size = UDim2.fromOffset(36, 36),
							DropShadow = false,
							ZIndex = 58,
						})

						makeLabel(card, tmpl.Name, UDim2.new(1, -10, 0, 16), UDim2.fromOffset(5, 52), 11, Color3.new(1, 1, 1), Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.4, 57)
						makeLabel(card, string.format("+%d %s", scaledStat, SLOT_STAT_TAGS[slot] or "STAT"), UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 68), 10, Color3.fromHex("#4ADE80"), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.1, 57)

						local statusText = if not unlocked
							then string.format("LOCKED (LV.%d • F%d)", tCfg.RequiredForgeLevel, tCfg.RequiredTowerFloor)
							elseif matsOk then vis.Tag .. " • READY"
							else vis.Tag
						local statusCol = if not unlocked
							then Color3.fromHex("#F87171")
							elseif matsOk then Color3.fromHex("#4ADE80")
							else vis.Color
						makeLabel(card, statusText, UDim2.new(1, -10, 0, 12), UDim2.fromOffset(5, 82), 9, statusCol, Enum.TextXAlignment.Center, Enum.Font.BuilderSansBold, 1.0, 57)

						card.Activated:Connect(function()
							selectedForgeTier = tier
							selectedForgeSlot = slot
							refreshStationContent("Forge", true)
						end)
					end
				end
			end
		end

		-- Right Panel: Selected Item Info + Required Materials + Forge Button
		local tierCfg = GameConfig.Forge.MaterialTiers[selectedForgeTier] or GameConfig.Forge.MaterialTiers[1]
		local tmpl = tierCfg.Templates[selectedForgeSlot]
		local vis = TIER_VISUALS[selectedForgeTier] or TIER_VISUALS[1]
		local unlocked = (forgeLv >= tierCfg.RequiredForgeLevel) and (highestFloor >= tierCfg.RequiredTowerFloor)
		local scaledBase = math.floor(tmpl.BaseStat * (1 + (forgeLv - 1) * GameConfig.Forge.ForgeLevelStatBonusPerLevel) + 0.5)

		local headerCard = makeCardFrame(rightPanel, "SelectedForgeItemCard", UDim2.new(1, -16, 0, 108), UDim2.fromOffset(8, 8), Color3.fromHex("#090B12"), vis.Color, { Iridescent = (selectedForgeTier == 3), ZIndex = 56, EnableHoverSnap = false })

		local iconSlot = AnimeTheme.CreateSlotCard(
			headerCard,
			UDim2.fromOffset(74, 74),
			UDim2.fromOffset(10, 17),
			vis.Color,
			57,
			vis.Bg,
			{ Iridescent = (selectedForgeTier == 3), EnableHoverSnap = false }
		)
		AnimeIcons.CreateImage(iconSlot.Inner, AnimeIcons.GetEquipArtKey(tmpl.EquipId, selectedForgeSlot, selectedForgeTier), {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(64, 64),
			DropShadow = false,
			ZIndex = 59,
		})

		makeLabel(headerCard, string.format("%s  |  +%d XP", vis.Tag, tierCfg.ForgeXP), UDim2.new(1, -100, 0, 16), UDim2.fromOffset(92, 12), 11, vis.Color, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.2, 57)
		makeLabel(headerCard, string.upper(tmpl.Name), UDim2.new(1, -100, 0, 26), UDim2.fromOffset(92, 30), 15, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.7, 57)
		makeLabel(headerCard, string.format("+%d %s", scaledBase, SLOT_STAT_TAGS[selectedForgeSlot] or "STAT"), UDim2.new(1, -100, 0, 18), UDim2.fromOffset(92, 58), 13, Color3.fromHex("#4ADE80"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.3, 57)
		makeLabel(headerCard, if selectedForgeSlot == "Necklace" then "Necklace | +Passive" else "Weapon | +0..+7", UDim2.new(1, -100, 0, 16), UDim2.fromOffset(92, 79), 11, Color3.fromHex("#CBD5E1"), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.1, 57)

		makeLabel(rightPanel, "MATERIALS", UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 124), 11, Color3.fromHex("#94A3B8"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.2, 56)

		local matListHost = Instance.new("Frame")
		matListHost.Position = UDim2.fromOffset(8, 146)
		matListHost.Size = UDim2.new(1, -16, 1, -252)
		matListHost.BackgroundTransparency = 1
		matListHost.ZIndex = 56
		matListHost.Parent = rightPanel

		local matListLayout = Instance.new("UIListLayout")
		matListLayout.FillDirection = Enum.FillDirection.Vertical
		matListLayout.Padding = UDim.new(0, 8)
		matListLayout.SortOrder = Enum.SortOrder.LayoutOrder
		matListLayout.Parent = matListHost

		local okCoin = coinHave >= tierCfg.TowerCoinCost
		local coinChip = makeCraftCostChip(matListHost, UDim2.new(1, 0, 0, 44), UDim2.new(), "Coin", Color3.fromHex("#FACC15"), "TowerCoin", string.format("%s / %s", AnimeTheme.FormatCompact(coinHave), AnimeTheme.FormatCompact(tierCfg.TowerCoinCost)), okCoin, Color3.fromHex("#FACC15"), 57)
		coinChip.LayoutOrder = 1

		local matNames: { string } = {}
		for matId in pairs(tierCfg.CraftMaterials) do
			table.insert(matNames, matId)
		end
		table.sort(matNames)

		local okMats = true
		for mIdx, matId in ipairs(matNames) do
			local need = tierCfg.CraftMaterials[matId]
			local have = mats[matId] or 0
			local met = have >= need
			if not met then
				okMats = false
			end
			local oreChip = makeCraftCostChip(matListHost, UDim2.new(1, 0, 0, 44), UDim2.new(), "Store_MineOre", vis.Color, matId, string.format("%d / %d", have, need), met, Color3.fromHex("#4ADE80"), 57)
			oreChip.LayoutOrder = mIdx + 1
		end

		if not unlocked then
			local lockBanner = makeCardFrame(rightPanel, "ForgeLockNotice", UDim2.new(1, -16, 0, 30), UDim2.new(0, 8, 1, -96), Color3.fromHex("#220A0E"), Color3.fromHex("#EF4444"), { ZIndex = 56, EnableHoverSnap = false })
			AnimeIcons.CreateImage(lockBanner, "Icon_LockClosed", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(14, 14), Tint = Color3.fromHex("#F87171"), DropShadow = false, ZIndex = 57 })
			makeLabel(lockBanner, string.format("Requires Forge Lv.%d & Floor %d", tierCfg.RequiredForgeLevel, tierCfg.RequiredTowerFloor), UDim2.new(1, -34, 1, 0), UDim2.fromOffset(28, 0), 11, Color3.fromHex("#FCA5A5"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 1.1, 57)
		end

		local canForge = unlocked and okCoin and okMats
		local ctaText = if not unlocked then "LOCKED" elseif not (okCoin and okMats) then "NEED MATERIALS" else "FORGE"
		attachSparkCTA(UIComponents.CreateGlossyButton({
			Parent = rightPanel,
			Name = "ForgeExecuteBtn",
			Text = ctaText,
			Size = UDim2.new(1, -16, 0, 48),
			Position = UDim2.new(0, 8, 1, -58),
			TextSize = 15,
			Preset = if canForge then "Orange" else "DisabledGrey",
			ZIndex = 58,
			OnActivated = function()
				local ok, res = safeInvoke(Remotes.FunctionNames.ForgeEquipment, {
					Slot = selectedForgeSlot,
					Tier = selectedForgeTier,
				})
				if ok and type(res) == "table" then
					UIComponents.ShowToast(res.Message or (if res.Success then "Gear Forged!" else "Forge failed."), if res.Success then "Success" else "Warning")
					if res.Success then
						if forgeTriggerStrike then
							forgeTriggerStrike()
						end
						if res.Equipment then
							selectedEnhanceEquipGUID = res.Equipment.GUID
						end
					end
				end
			end,
		}), AnimeTheme.Colors.Units.Neon, canForge, canForge)
		return
	end

	if selectedForgeTab == "Enhance" then
		local leftPanel = UIComponents.CreateRecessedPanel(body, UDim2.new(0.42, -6, 1, 0), UDim2.fromOffset(0, 0))
		local rightPanel = UIComponents.CreateRecessedPanel(body, UDim2.new(0.58, -6, 1, 0), UDim2.new(0.42, 6, 0, 0))

		for idx, fMode in ipairs({ "All", "Weapon", "Necklace" } :: { "All" | Types.EquipmentSlot }) do
			UIComponents.CreateGlossyButton({
				Parent = leftPanel,
				Text = fMode,
				Size = UDim2.new(0.333, -8, 0, 28),
				Position = UDim2.new((idx - 1) * 0.333, 6 + (idx - 1) * 2, 0, 8),
				TextSize = 11,
				Preset = if selectedEnhanceSlotFilter == fMode then "Cyan" else "DarkTab",
				OnActivated = function()
					selectedEnhanceSlotFilter = fMode
					refreshStationContent("Forge", true)
				end,
			})
		end

		local eqScroll = Instance.new("ScrollingFrame")
		eqScroll.Position = UDim2.fromOffset(6, 42)
		eqScroll.Size = UDim2.new(1, -12, 1, -48)
		eqScroll.BackgroundTransparency = 1
		eqScroll.BorderSizePixel = 0
		eqScroll.ScrollBarThickness = 5
		eqScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		eqScroll.CanvasSize = UDim2.new()
		eqScroll.ZIndex = 55
		eqScroll.Parent = leftPanel
		AnimeTheme.StyleScrollingFrame(eqScroll)
		local eqListLayout = Instance.new("UIListLayout")
		eqListLayout.SortOrder = Enum.SortOrder.LayoutOrder
		eqListLayout.Padding = UDim.new(0, 6)
		eqListLayout.Parent = eqScroll

		local eqList: { Types.EquipmentInstance } = {}
		if profile and profile.Equipments then
			for _, eq in pairs(profile.Equipments) do
				if selectedEnhanceSlotFilter == "All" or eq.Slot == selectedEnhanceSlotFilter then
					table.insert(eqList, eq)
				end
			end
		end
		table.sort(eqList, function(a, b)
			if (a.Tier or 1) ~= (b.Tier or 1) then
				return (a.Tier or 1) > (b.Tier or 1)
			end
			return a.EnhanceLevel > b.EnhanceLevel
		end)

		if not selectedEnhanceEquipGUID or not (profile and profile.Equipments[selectedEnhanceEquipGUID]) then
			selectedEnhanceEquipGUID = if #eqList > 0 then eqList[1].GUID else nil
		end

		for idx, eq in ipairs(eqList) do
			local tier = math.clamp(math.floor(eq.Tier or 1), 1, 3)
			local vis = TIER_VISUALS[tier] or TIER_VISUALS[1]
			local isSel = selectedEnhanceEquipGUID == eq.GUID
			local row = makeCardFrame(
				eqScroll,
				eq.GUID,
				UDim2.new(1, -6, 0, 50),
				UDim2.new(),
				if isSel then AnimeTheme.Colors.DeepSlate else AnimeTheme.Colors.CardBg,
				if isSel then Color3.new(1, 1, 1) else vis.Color,
				{ Iridescent = (tier == 3 and not isSel), PhaseDeg = (idx - 1) * 45, EnableHoverSnap = true }
			)
			row.LayoutOrder = idx
			makeLabel(row, string.format("%s (+%d)", getEquipDisplayName(eq), eq.EnhanceLevel), UDim2.new(1, -78, 0, 22), UDim2.fromOffset(8, 4), 13, vis.Color, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.5)
			makeLabel(row, string.format("%s | +%d %s", vis.Tag, math.floor(StatCalculator.GetEnhancedGearStat(eq.BonusStatValue, eq.EnhanceLevel) + 0.5), SLOT_STAT_TAGS[eq.Slot] or ""), UDim2.new(1, -78, 0, 18), UDim2.fromOffset(8, 26), 11, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.3)
			UIComponents.CreateGlossyButton({
				Parent = row,
				Text = if isSel then "Picked" else "Select",
				Size = UDim2.fromOffset(64, 30),
				Position = UDim2.new(1, -70, 0.5, -15),
				TextSize = 11,
				Preset = if isSel then "Gold" else "DarkTab",
				OnActivated = function()
					selectedEnhanceEquipGUID = eq.GUID
					refreshStationContent("Forge", true)
				end,
			})
		end

		local selEq = if profile and selectedEnhanceEquipGUID then profile.Equipments[selectedEnhanceEquipGUID] else nil
		if not selEq then
			makeLabel(rightPanel, "Forge or select a Weapon / Necklace to enhance (+0 -> +7).", UDim2.fromScale(1, 1), UDim2.new(), 14, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4)
			return
		end

		local tier = math.clamp(math.floor(selEq.Tier or 1), 1, 3)
		local vis = TIER_VISUALS[tier] or TIER_VISUALS[1]
		local curLv = math.clamp(selEq.EnhanceLevel or 0, 0, GameConfig.ServerLimits.MaxEnhanceLevel)
		local maxEnh = GameConfig.ServerLimits.MaxEnhanceLevel

		makeLabel(rightPanel, string.format("%s (+%d / +%d)", getEquipDisplayName(selEq), curLv, maxEnh), UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 10), 17, vis.Color, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.8)
		local curStat = math.floor(StatCalculator.GetEnhancedGearStat(selEq.BonusStatValue, curLv) + 0.5)
		local nextStat = if curLv < maxEnh then math.floor(StatCalculator.GetEnhancedGearStat(selEq.BonusStatValue, curLv + 1) + 0.5) else curStat
		makeLabel(rightPanel, string.format("%s: +%d  >>>  +%d  (%s)", vis.Tag, curStat, nextStat, SLOT_STAT_TAGS[selEq.Slot] or ""), UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 40), 14, Color3.fromRGB(74, 222, 128), Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.5)

		if selEq.Slot == "Necklace" then
			makeLabel(rightPanel, "Necklace Passive: " .. findNecklaceEffectName(selEq.SpecialEffectId), UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 64), 11, Color3.fromRGB(250, 204, 21), Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.3)
		end

		if lastEnhanceBanner and (os.clock() - lastEnhanceBanner.Time) < 6 then
			local outCol = if lastEnhanceBanner.Outcome == "Success" then Color3.fromRGB(74, 222, 128) elseif lastEnhanceBanner.Outcome == "Maintain" then Color3.fromRGB(250, 204, 21) else Color3.fromRGB(248, 113, 113)
			makeLabel(rightPanel, lastEnhanceBanner.Message, UDim2.new(1, -20, 0, 20), UDim2.fromOffset(10, 84), 12, outCol, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.5)
		end

		if curLv >= maxEnh then
			makeLabel(rightPanel, "MAXIMUM ENHANCEMENT +7 REACHED!", UDim2.new(1, -20, 0, 40), UDim2.fromOffset(10, 180), 18, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.8)
			return
		end

		local odds = StatCalculator.GetEnhanceOdds(curLv, selectedHammerId)
		local oddsBox = makeCardFrame(rightPanel, "OddsBox", UDim2.new(1, -24, 0, 62), UDim2.fromOffset(12, 110), UITheme.Colors.ModalInnerDark, UITheme.Colors.RecessedBorder, { EnableHoverSnap = false })
		makeLabel(oddsBox, "ENHANCEMENT ODDS (3 STRICT OUTCOMES)", UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 6), 11, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.3)
		makeLabel(
			oddsBox,
			string.format("SUCCESS (+1): %d%%   |   MAINTAIN (0): %d%%   |   FAIL (-1): %d%%", odds.Success, odds.Maintain, odds.Fail),
			UDim2.new(1, -16, 0, 26),
			UDim2.fromOffset(8, 28),
			12,
			UITheme.Colors.TextGold,
			Enum.TextXAlignment.Center,
			UITheme.Fonts.Primary,
			1.5
		)

		-- Hammer Toggle Row
		local hammerRow = Instance.new("Frame")
		hammerRow.Position = UDim2.fromOffset(12, 180)
		hammerRow.Size = UDim2.new(1, -24, 0, 32)
		hammerRow.BackgroundTransparency = 1
		hammerRow.ZIndex = 55
		hammerRow.Parent = rightPanel
		local hammerOpts: { { Id: ("IronHammer" | "MasterHammer")?, Label: string } } = {
			{ Id = nil, Label = "No Hammer" },
			{ Id = "IronHammer", Label = string.format("Iron (+10%%) [%d]", mats.IronHammer or 0) },
			{ Id = "MasterHammer", Label = string.format("Master (+20%%) [%d]", mats.MasterHammer or 0) },
		}
		for i, h in ipairs(hammerOpts) do
			UIComponents.CreateGlossyButton({
				Parent = hammerRow,
				Text = h.Label,
				Size = UDim2.new(0.333, -4, 1, 0),
				Position = UDim2.new((i - 1) * 0.333, (i - 1) * 2, 0, 0),
				TextSize = 10,
				Preset = if selectedHammerId == h.Id then "Purple" else "DarkTab",
				OnActivated = function()
					selectedHammerId = h.Id
					refreshStationContent("Forge", true)
				end,
			})
		end

		local enhCost = GameConfig.Forge.GetEnhanceCost(tier, curLv)
		if enhCost then
			local cBox = makeCardFrame(rightPanel, "EnhCosts", UDim2.new(1, -24, 0, 82), UDim2.fromOffset(12, 220), UITheme.Colors.ModalInnerDark, UITheme.Colors.RecessedBorder, { EnableHoverSnap = false })
			local okC = coinHave >= enhCost.TowerCoin
			local pHave = mats[enhCost.PrimaryOreId] or 0
			local sHave = mats[enhCost.SecondaryOreId] or 0
			local okP = pHave >= enhCost.PrimaryOreCount
			local okS = sHave >= enhCost.SecondaryOreCount
			makeLabel(cBox, string.format("TowerCoin: %s / %s", AnimeTheme.FormatCompact(coinHave), AnimeTheme.FormatCompact(enhCost.TowerCoin)), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(10, 6), 12, if okC then UITheme.Colors.TextGold else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)
			makeLabel(cBox, string.format("%s: %d / %d", enhCost.PrimaryOreId, pHave, enhCost.PrimaryOreCount), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(10, 30), 12, if okP then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)
			makeLabel(cBox, string.format("%s: %d / %d", enhCost.SecondaryOreId, sHave, enhCost.SecondaryOreCount), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(10, 54), 12, if okS then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.4)

			local canEnh = okC and okP and okS
			attachSparkCTA(UIComponents.CreateGlossyButton({
				Parent = rightPanel,
				Text = string.format("ENHANCE TO +%d", curLv + 1),
				Size = UDim2.new(1, -40, 0, 46),
				Position = UDim2.new(0, 20, 1, -56),
				TextSize = 17,
				Preset = if canEnh then "Gold" else "DisabledGrey",
				OnActivated = function()
					local ok, res = safeInvoke(Remotes.FunctionNames.EnhanceEquipment, {
						EquipGUID = selEq.GUID,
						HammerId = selectedHammerId,
					})
					if ok and type(res) == "table" then
						lastEnhanceBanner = {
							Outcome = tostring(res.Outcome or (if res.Success then "Success" else "Fail")),
							Message = tostring(res.Message or ""),
							Time = os.clock(),
						}
						UIComponents.ShowToast(lastEnhanceBanner.Message, if res.Outcome == "Success" then "Success" elseif res.Outcome == "Maintain" then "Info" else "Warning")
						refreshStationContent("Forge", true)
					end
				end,
			}), AnimeTheme.Colors.Units.Neon, canEnh)
		end
		return
	end

	-- Salvage Gear Tab
	local salvageScroll = Instance.new("ScrollingFrame")
	salvageScroll.Size = UDim2.new(1, 0, 1, -64)
	salvageScroll.BackgroundTransparency = 1
	salvageScroll.BorderSizePixel = 0
	salvageScroll.ScrollBarThickness = 5
	salvageScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	salvageScroll.CanvasSize = UDim2.new()
	salvageScroll.ZIndex = 55
	salvageScroll.Parent = body
	AnimeTheme.StyleScrollingFrame(salvageScroll)
	local sGrid = Instance.new("UIGridLayout")
	sGrid.CellSize = UDim2.fromOffset(195, 72)
	sGrid.CellPadding = UDim2.fromOffset(8, 8)
	sGrid.SortOrder = Enum.SortOrder.LayoutOrder
	sGrid.Parent = salvageScroll

	local salvageList: { Types.EquipmentInstance } = {}
	if profile and profile.Equipments then
		for _, eq in pairs(profile.Equipments) do
			if not eq.IsLocked and not eq.EquippedByUnitGUID then
				table.insert(salvageList, eq)
			end
		end
	end

	local selCount = 0
	for guid, picked in pairs(selectedSalvageEquips) do
		if picked and profile and profile.Equipments[guid] and not profile.Equipments[guid].IsLocked and not profile.Equipments[guid].EquippedByUnitGUID then
			selCount += 1
		else
			selectedSalvageEquips[guid] = nil
		end
	end

	for idx, eq in ipairs(salvageList) do
		local tier = math.clamp(math.floor(eq.Tier or 1), 1, 3)
		local vis = TIER_VISUALS[tier] or TIER_VISUALS[1]
		local isPicked = selectedSalvageEquips[eq.GUID] == true
		local card = makeCardFrame(
			salvageScroll,
			eq.GUID,
			UDim2.fromOffset(195, 72),
			UDim2.new(),
			AnimeTheme.Colors.CardBg,
			if isPicked then Color3.fromRGB(248, 113, 113) else vis.Color,
			{ Iridescent = (tier == 3 and not isPicked), PhaseDeg = (idx - 1) * 45, EnableHoverSnap = true }
		)
		card.LayoutOrder = idx
		makeLabel(card, string.format("%s (+%d)", getEquipDisplayName(eq), eq.EnhanceLevel), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 6), 12, vis.Color, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.4)
		UIComponents.CreateGlossyButton({
			Parent = card,
			Text = if isPicked then "SALVAGE*" else "PICK",
			Size = UDim2.new(1, -16, 0, 28),
			Position = UDim2.fromOffset(8, 36),
			TextSize = 11,
			Preset = if isPicked then "Red" else "DarkTab",
			OnActivated = function()
				selectedSalvageEquips[eq.GUID] = if isPicked then nil else true
				refreshStationContent("Forge", true)
			end,
		})
	end

	attachSparkCTA(UIComponents.CreateGlossyButton({
		Parent = body,
		Text = string.format("SALVAGE SELECTED (%d ITEMS)", selCount),
		Size = UDim2.new(0.5, 0, 0, 44),
		Position = UDim2.new(0.25, 0, 1, -50),
		TextSize = 15,
		Preset = if selCount > 0 then "Red" else "DisabledGrey",
		OnActivated = function()
			local guids: { string } = {}
			for g, v in pairs(selectedSalvageEquips) do
				if v then
					table.insert(guids, g)
				end
			end
			if #guids == 0 then
				return
			end
			local ok, res = safeInvoke(Remotes.FunctionNames.InventoryAction, { Action = "SalvageEquips", GUIDs = guids })
			if ok and type(res) == "table" then
				UIComponents.ShowToast(res.Message or "Salvaged gear!", if res.Success then "Success" else "Warning")
				if res.Success then
					selectedSalvageEquips = {}
				end
			end
		end,
	}), Color3.fromHex("#D5344A"), selCount > 0)
end

-- ============================================================================
-- STATION 7: MINE (3 ZONES FLOOR 1/21/41, BENCH UNITS, ONLINE/OFFLINE, 3D VIEW)
-- ============================================================================
local function buildMineStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local highestFloor = if profile then math.max(1, profile.HighestTowerFloor or 1) else 1
	local coinHave = if profile and profile.Currencies then math.floor(profile.Currencies.TowerCoin or 0) else 0

	local zoneRow = Instance.new("Frame")
	zoneRow.Size = UDim2.new(1, 0, 0, 38)
	zoneRow.BackgroundTransparency = 1
	zoneRow.ZIndex = 55
	zoneRow.Parent = container
	for z = 1, 3 do
		local zCfg = GameConfig.Mining.Zones[z]
		local isSel = selectedMineZone == z
		UIComponents.CreateGlossyButton({
			Parent = zoneRow,
			Text = zCfg.Name,
			Size = UDim2.new(0.333, -6, 1, 0),
			Position = UDim2.new((z - 1) * 0.333, (z - 1) * 3, 0, 0),
			TextSize = 12,
			Preset = if isSel then "Cyan" else "DarkTab",
			OnActivated = function()
				selectedMineZone = z
				refreshStationContent("Mine", true)
			end,
		})
	end

	local zoneCfg = GameConfig.Mining.Zones[selectedMineZone] or GameConfig.Mining.Zones[1]
	local syncedZone = if cachedMineState and cachedMineState.Zones then (cachedMineState.Zones[selectedMineZone] or cachedMineState.Zones[tostring(selectedMineZone)]) else nil
	local saveZone = if profile and profile.MineZones then profile.MineZones[selectedMineZone] else nil
	local isUnlocked = if syncedZone then syncedZone.Unlocked == true elseif saveZone then saveZone.Unlocked == true else (selectedMineZone == 1)

	local body = UIComponents.CreateRecessedPanel(container, UDim2.new(1, 0, 1, -46), UDim2.fromOffset(0, 46))

	if not isUnlocked then
		local okFloor = highestFloor >= zoneCfg.UnlockFloor
		local okCoin = coinHave >= zoneCfg.UnlockTowerCoin
		makeLabel(body, string.upper(zoneCfg.Name), UDim2.new(1, -24, 0, 32), UDim2.fromOffset(12, 70), 22, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.0)
		makeLabel(body, string.format("Requirement: Tower Floor %d (Best: Floor %d)", zoneCfg.UnlockFloor, highestFloor), UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 114), 15, if okFloor then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.5)
		makeLabel(body, string.format("Unlock Cost: %s TowerCoin (Owned: %s)", AnimeTheme.FormatCompact(zoneCfg.UnlockTowerCoin), AnimeTheme.FormatCompact(coinHave)), UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 146), 15, if okCoin then UITheme.Colors.TextGold else Color3.fromRGB(248, 113, 113), Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.5)

		local canUnl = okFloor and okCoin
		attachSparkCTA(UIComponents.CreateGlossyButton({
			Parent = body,
			Text = "UNLOCK MINE ZONE",
			Size = UDim2.fromOffset(260, 48),
			Position = UDim2.new(0.5, -130, 0, 200),
			TextSize = 16,
			Preset = if canUnl then "Green" else "DisabledGrey",
			OnActivated = function()
				local ok, res = safeInvoke(Remotes.FunctionNames.MineAction, { Action = "UnlockZone", ZoneIndex = selectedMineZone })
				if ok and type(res) == "table" then
					UIComponents.ShowToast(res.Message or "Zone updated", if res.Success then "Success" else "Warning")
				end
			end,
		}), AnimeTheme.Colors.Inventory.Neon, canUnl)
		return
	end

	-- Unlocked Zone Layout: Top Storage/Collect/Enter3D, Left Assigned Miners & Upgrades, Right Bench Heroes
	local stLv = if syncedZone then (syncedZone.StorageLevel or 1) elseif saveZone then (saveZone.StorageLevel or 1) else 1
	local spdLv = if syncedZone then (syncedZone.SpeedLevel or 1) elseif saveZone then (saveZone.SpeedLevel or 1) else 1
	local sltLv = if syncedZone then (syncedZone.SlotLevel or 1) elseif saveZone then (saveZone.SlotLevel or 1) else 1

	local storageCap = if syncedZone and syncedZone.StorageCap then syncedZone.StorageCap else GameConfig.Mining.GetZoneStorageCap(selectedMineZone, stLv)
	local slotCap = if syncedZone and syncedZone.SlotCap then syncedZone.SlotCap else GameConfig.Mining.GetZoneSlotCap(sltLv)
	local storedMap = if syncedZone and type(syncedZone.StoredOres) == "table" then syncedZone.StoredOres elseif saveZone and saveZone.StoredOres then saveZone.StoredOres else {}

	local totalStored = 0
	local oreParts: { string } = {}
	for _, oreSpec in ipairs(zoneCfg.Ores) do
		local amt = math.floor(tonumber(storedMap[oreSpec.OreId]) or 0)
		totalStored += amt
		table.insert(oreParts, string.format("%s: %d", oreSpec.OreId, amt))
	end

	local topStorage = makeCardFrame(body, "MineStorage", UDim2.new(1, -16, 0, 62), UDim2.fromOffset(8, 8), AnimeTheme.Colors.DeepSlate, zoneCfg.Ores[1].Color, { EnableHoverSnap = false })
	makeLabel(topStorage, string.format("Storage: %d / %d   (%s)", totalStored, storageCap, table.concat(oreParts, "  |  ")), UDim2.new(1, -296, 0, 24), UDim2.fromOffset(10, 8), 14, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.5)
	makeLabel(topStorage, string.format("Auto-mines online & offline! Speed: %.2fx", GameConfig.Mining.GetSpeedMultiplier(spdLv)), UDim2.new(1, -296, 0, 18), UDim2.fromOffset(10, 34), 11, Color3.fromRGB(148, 163, 184), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.3)

	attachSparkCTA(UIComponents.CreateGlossyButton({
		Parent = topStorage,
		Text = "COLLECT ORES",
		Size = UDim2.fromOffset(132, 40),
		Position = UDim2.new(1, -276, 0.5, -20),
		TextSize = 12,
		Preset = if totalStored > 0 then "Gold" else "DisabledGrey",
		OnActivated = function()
			local ok, res = safeInvoke(Remotes.FunctionNames.MineAction, { Action = "CollectMineOres", ZoneIndex = selectedMineZone })
			if ok and type(res) == "table" then
				UIComponents.ShowToast(res.Message or "Collected!", if res.Success then "Success" else "Warning")
			end
		end,
	}), Color3.fromHex("#FAC14D"), totalStored > 0)

	attachSparkCTA(UIComponents.CreateGlossyButton({
		Parent = topStorage,
		Text = "ENTER 3D MINE",
		Size = UDim2.fromOffset(132, 40),
		Position = UDim2.new(1, -138, 0.5, -20),
		TextSize = 12,
		Preset = "Cyan",
		OnActivated = function()
			local ok, res = safeInvoke(Remotes.FunctionNames.MineAction, { Action = "EnterMineView", ZoneIndex = selectedMineZone })
			if ok and type(res) == "table" then
				if res.Success then
					UIComponents.CloseModal("WorldStation")
					UIComponents.ShowToast(res.Message or "Entered 3D Mine!", "Success")
				elseif res.Message then
					UIComponents.ShowToast(res.Message, "Warning")
				end
			end
		end,
	}), Color3.fromHex("#4ADE80"), false, true)

	local leftPanel = UIComponents.CreateRecessedPanel(body, UDim2.new(0.5, -12, 1, -84), UDim2.fromOffset(8, 76))
	local rightPanel = UIComponents.CreateRecessedPanel(body, UDim2.new(0.5, -12, 1, -84), UDim2.new(0.5, 4, 0, 76))

	-- Upgrades + Assigned Workers
	local upgrades = {
		{ Key = "StorageLevel", Label = "Cap", Lv = stLv, Max = GameConfig.Mining.MaxStorageLevel },
		{ Key = "SpeedLevel", Label = "Spd", Lv = spdLv, Max = GameConfig.Mining.MaxSpeedLevel },
		{ Key = "SlotLevel", Label = "Slots", Lv = sltLv, Max = GameConfig.Mining.MaxSlotLevel },
	}
	for i, up in ipairs(upgrades) do
		local isMax = up.Lv >= up.Max
		local cost = GameConfig.Mining.GetUpgradeCost(selectedMineZone, up.Key, up.Lv)
		UIComponents.CreateGlossyButton({
			Parent = leftPanel,
			Text = if isMax then string.format("%s MAX", up.Label) else string.format("+%s Lv.%d (%s)", up.Label, up.Lv + 1, AnimeTheme.FormatCompact(cost)),
			Size = UDim2.new(0.333, -6, 0, 34),
			Position = UDim2.new((i - 1) * 0.333, 4 + (i - 1) * 2, 0, 6),
			TextSize = 10,
			Preset = if isMax then "DisabledGrey" elseif coinHave >= cost then "Green" else "DarkTab",
			OnActivated = function()
				local ok, res = safeInvoke(Remotes.FunctionNames.MineAction, { Action = "UpgradeMineStat", ZoneIndex = selectedMineZone, StatType = up.Key })
				if ok and type(res) == "table" then
					UIComponents.ShowToast(res.Message or "Upgraded!", if res.Success then "Success" else "Warning")
				end
			end,
		})
	end

	local workersList: { { GUID: string, UnitId: string } } = {}
	if syncedZone and type(syncedZone.Workers) == "table" then
		workersList = syncedZone.Workers
	elseif saveZone and profile then
		for _, guid in ipairs(saveZone.AssignedUnitGUIDs) do
			if profile.Units[guid] then
				table.insert(workersList, { GUID = guid, UnitId = profile.Units[guid].UnitId })
			end
		end
	end

	makeLabel(leftPanel, string.format("ASSIGNED MINERS (%d / %d)", #workersList, slotCap), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 46), 13, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.5)
	local wScroll = Instance.new("ScrollingFrame")
	wScroll.Position = UDim2.fromOffset(6, 70)
	wScroll.Size = UDim2.new(1, -12, 1, -76)
	wScroll.BackgroundTransparency = 1
	wScroll.BorderSizePixel = 0
	wScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	wScroll.CanvasSize = UDim2.new()
	wScroll.ZIndex = 55
	wScroll.Parent = leftPanel
	AnimeTheme.StyleScrollingFrame(wScroll)
	local wLayout = Instance.new("UIListLayout")
	wLayout.SortOrder = Enum.SortOrder.LayoutOrder
	wLayout.Padding = UDim.new(0, 5)
	wLayout.Parent = wScroll

	for idx, w in ipairs(workersList) do
		local def = GameConfig.Units[w.UnitId]
		local row = makeCardFrame(wScroll, "Miner_" .. w.GUID, UDim2.new(1, -6, 0, 42), UDim2.new(), AnimeTheme.Colors.CardBg, Color3.fromRGB(74, 222, 128))
		row.LayoutOrder = idx
		makeLabel(row, if def then def.Name else w.UnitId, UDim2.new(1, -86, 1, 0), UDim2.fromOffset(8, 0), 13, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.5)
		UIComponents.CreateGlossyButton({
			Parent = row,
			Text = "Remove",
			Size = UDim2.fromOffset(72, 28),
			Position = UDim2.new(1, -78, 0.5, -14),
			TextSize = 11,
			Preset = "Red",
			OnActivated = function()
				local ok, res = safeInvoke(Remotes.FunctionNames.MineAction, { Action = "RemoveMinerUnit", ZoneIndex = selectedMineZone, UnitGUID = w.GUID })
				if ok and type(res) == "table" and res.Message then
					UIComponents.ShowToast(res.Message, if res.Success then "Info" else "Warning")
				end
			end,
		})
	end

	-- Right: Bench Heroes Available for Mining
	makeLabel(rightPanel, "AVAILABLE BENCH HEROES (Assign to Mine)", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 8), 13, UITheme.Colors.TextCyan, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.5)
	local bScroll = Instance.new("ScrollingFrame")
	bScroll.Position = UDim2.fromOffset(6, 34)
	bScroll.Size = UDim2.new(1, -12, 1, -40)
	bScroll.BackgroundTransparency = 1
	bScroll.BorderSizePixel = 0
	bScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	bScroll.CanvasSize = UDim2.new()
	bScroll.ZIndex = 55
	bScroll.Parent = rightPanel
	AnimeTheme.StyleScrollingFrame(bScroll)
	local bLayout = Instance.new("UIListLayout")
	bLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bLayout.Padding = UDim.new(0, 5)
	bLayout.Parent = bScroll

	if profile then
		local squadSet: { [string]: boolean } = {}
		for _, g in ipairs(profile.ActiveSquad) do
			squadSet[g] = true
		end
		local assignedSet: { [string]: boolean } = {}
		for _, mz in pairs(profile.MineZones or {}) do
			for _, g in ipairs(mz.AssignedUnitGUIDs or {}) do
				assignedSet[g] = true
			end
		end
		local benchUnits: { Types.UnitInstance } = {}
		for guid, u in pairs(profile.Units) do
			if not squadSet[guid] and not assignedSet[guid] then
				table.insert(benchUnits, u)
			end
		end
		table.sort(benchUnits, function(a, b)
			local da = GameConfig.Units[a.UnitId]
			local db = GameConfig.Units[b.UnitId]
			return (if da then (RARITY_ORDER[da.Rarity] or 1) else 1) > (if db then (RARITY_ORDER[db.Rarity] or 1) else 1)
		end)
		for idx, u in ipairs(benchUnits) do
			local def = GameConfig.Units[u.UnitId]
			local rarity = if def then def.Rarity else "Common"
			local mult = GameConfig.Mining.RaritySpeedMultiplier[rarity] or 1.0
			local rVis = UITheme.GetRarityVisual(rarity)
			local isSecret = rarity == "Secret"
			local row = makeCardFrame(
				bScroll,
				"Bench_" .. u.GUID,
				UDim2.new(1, -6, 0, 44),
				UDim2.new(),
				AnimeTheme.Colors.CardBg,
				rVis.Stroke,
				{ IsSecret = isSecret, IsRainbow = (not isSecret) and rVis.IsRainbow, PhaseDeg = (idx - 1) * 65, EnableHoverSnap = true }
			)
			row.LayoutOrder = idx
			makeLabel(row, string.format("%s [%s]", if def then def.Name else u.UnitId, rarity), UDim2.new(1, -86, 0, 20), UDim2.fromOffset(8, 3), 12, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.5)
			makeLabel(row, string.format("Mining Speed: %.2fx", mult), UDim2.new(1, -86, 0, 16), UDim2.fromOffset(8, 23), 10, Color3.fromRGB(250, 204, 21), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.3)
			UIComponents.CreateGlossyButton({
				Parent = row,
				Text = "Assign",
				Size = UDim2.fromOffset(68, 28),
				Position = UDim2.new(1, -74, 0.5, -14),
				TextSize = 11,
				Preset = if #workersList < slotCap then "Green" else "DisabledGrey",
				OnActivated = function()
					local ok, res = safeInvoke(Remotes.FunctionNames.MineAction, { Action = "AssignMinerUnit", ZoneIndex = selectedMineZone, UnitGUID = u.GUID })
					if ok and type(res) == "table" and res.Message then
						UIComponents.ShowToast(res.Message, if res.Success then "Success" else "Warning")
					end
				end,
			})
		end
	end
end

-- ============================================================================
-- STATION 8: INFINITE TOWER (CHECKPOINT ENTRY LOBBY)
-- ============================================================================
local function buildTowerEntryStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local highestFloor = if profile then math.max(1, profile.HighestTowerFloor or 1) else 1
	local unlockedCPs = if profile and profile.UnlockedCheckpoints then profile.UnlockedCheckpoints else { [1] = true }
	local squadCount = if profile and profile.ActiveSquad then #profile.ActiveSquad else 0
	local maxSquad = if profile and profile.OwnedGamepasses and profile.OwnedGamepasses["GP_ExtraSquadSlot"] then 5 else 4

	-- Compact Visual Status Bar (Zero wall-of-text: clean icon pills for Record & Active Squad)
	local topStrip = Instance.new("Frame")
	topStrip.Name = "TowerStatusStrip"
	topStrip.Size = UDim2.new(1, 0, 0, 38)
	topStrip.Position = UDim2.fromOffset(0, 0)
	topStrip.BackgroundTransparency = 1
	topStrip.ZIndex = 54
	topStrip.Parent = container

	local recordPill = makeCardFrame(topStrip, "RecordPill", UDim2.fromOffset(162, 34), UDim2.fromOffset(0, 2), Color3.fromHex("#0F121C"), Color3.fromHex("#F59E0B"), { EnableHoverSnap = false, ZIndex = 55 })
	AnimeIcons.CreateImage(recordPill, "Achievements", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(18, 18), DropShadow = false, ZIndex = 56 })
	makeLabel(recordPill, string.format("BEST F%d / %d", highestFloor, GameConfig.Tower.MaxFloor), UDim2.new(1, -38, 1, 0), UDim2.fromOffset(34, 0), 13, AnimeTheme.Colors.TextGold, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.5, 56)

	local squadPill = makeCardFrame(topStrip, "SquadPill", UDim2.fromOffset(152, 34), UDim2.fromOffset(172, 2), Color3.fromHex("#0F121C"), if squadCount > 0 then Color3.fromHex("#38BDF8") else Color3.fromHex("#EF4444"), { EnableHoverSnap = false, ZIndex = 55 })
	AnimeIcons.CreateImage(squadPill, AnimeIcons.NavigationKeys.Units, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(18, 18), DropShadow = false, ZIndex = 56 })
	makeLabel(squadPill, string.format("SQUAD %d / %d", squadCount, maxSquad), UDim2.new(1, -38, 1, 0), UDim2.fromOffset(34, 0), 13, if squadCount > 0 then Color3.fromHex("#7DD3FC") else Color3.fromHex("#FCA5A5"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.5, 56)

	local modeTag = makeCardFrame(topStrip, "ModeTag", UDim2.fromOffset(146, 34), UDim2.new(1, -146, 0, 2), Color3.fromHex("#0F121C"), Color3.fromHex("#4ADE80"), { EnableHoverSnap = false, ZIndex = 55 })
	AnimeIcons.CreateImage(modeTag, "Stat_HP", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(16, 16), DropShadow = false, ZIndex = 56 })
	makeLabel(modeTag, "AUTO-HEAL", UDim2.new(1, -34, 1, 0), UDim2.fromOffset(32, 0), 12, Color3.fromHex("#86EFAC"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.3, 56)

	-- 4 Visual Realm Checkpoint Specs (Real 3D Boss Models + Distinct Realm Palettes)
	local cpMeta = {
		{
			Floor = 1,
			Range = "F1 - 15",
			Realm = "DRAGON REALM",
			BossName = "Frieza",
			ModelId = "DB_Broly",
			RewardTag = "Mine Zone 1",
			Accent = Color3.fromHex("#F59E0B"),
			UnlockHint = "Unlocked",
		},
		{
			Floor = 16,
			Range = "F16 - 30",
			Realm = "HIGH SEAS",
			BossName = "Doflamingo",
			ModelId = "OP_Kaido",
			RewardTag = "Mine Zone 2",
			Accent = Color3.fromHex("#06B6D4"),
			UnlockHint = "Clear F15",
		},
		{
			Floor = 31,
			Range = "F31 - 45",
			Realm = "CURSED SHRINE",
			BossName = "Mahoraga",
			ModelId = "JJK_Sukuna",
			RewardTag = "Tier 2 Gear",
			Accent = Color3.fromHex("#A855F7"),
			UnlockHint = "Clear F30",
		},
		{
			Floor = 46,
			Range = "F46 - 60",
			Realm = "MULTIVERSE APEX",
			BossName = "Overlord",
			ModelId = "JJK_Sukuna_Evo",
			RewardTag = "Tier 3 Gear",
			Accent = Color3.fromHex("#EF4444"),
			UnlockHint = "Clear F45",
		},
	}

	local selectedSpec = cpMeta[1]
	for _, cp in ipairs(cpMeta) do
		if cp.Floor == selectedCheckpoint then
			selectedSpec = cp
			break
		end
	end

	-- Main 2-Column Body: Left 60% = 2x2 Visual Realm Cards | Right 40% = 3D Boss Showcase & Launch CTA
	local body = Instance.new("Frame")
	body.Name = "TowerVisualBody"
	body.Position = UDim2.fromOffset(0, 46)
	body.Size = UDim2.new(1, 0, 1, -46)
	body.BackgroundTransparency = 1
	body.ZIndex = 54
	body.Parent = container

	local leftGridWrap = Instance.new("Frame")
	leftGridWrap.Name = "CheckpointCardsGrid"
	leftGridWrap.Position = UDim2.fromOffset(0, 0)
	leftGridWrap.Size = UDim2.new(0.60, -6, 1, 0)
	leftGridWrap.BackgroundTransparency = 1
	leftGridWrap.ZIndex = 55
	leftGridWrap.Parent = body

	local cpGrid = Instance.new("UIGridLayout")
	cpGrid.FillDirection = Enum.FillDirection.Horizontal
	cpGrid.FillDirectionMaxCells = 2
	cpGrid.CellSize = UDim2.new(0.5, -5, 0.5, -5)
	cpGrid.CellPadding = UDim2.fromOffset(10, 10)
	cpGrid.SortOrder = Enum.SortOrder.LayoutOrder
	cpGrid.Parent = leftGridWrap

	for idx, cp in ipairs(cpMeta) do
		local unlocked = (cp.Floor == 1) or (unlockedCPs[cp.Floor] == true)
		local isSel = (selectedCheckpoint == cp.Floor)

		local card = Instance.new("TextButton")
		card.Name = "RealmCard_" .. tostring(cp.Floor)
		card.LayoutOrder = idx
		card.BackgroundColor3 = Color3.fromHex("#0D0F18")
		card.BackgroundTransparency = 0.04
		card.BorderSizePixel = 0
		card.AutoButtonColor = false
		card.Text = ""
		card.ClipsDescendants = true
		card.ZIndex = 56
		card.Parent = leftGridWrap
		AnimeTheme.AddCorner(card, UDim.new(0, 12))

		local cardGrad = Instance.new("UIGradient")
		cardGrad.Rotation = 90
		cardGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, (if unlocked then cp.Accent else Color3.fromHex("#334155")):Lerp(Color3.fromHex("#11131E"), if isSel then 0.66 else 0.84)),
			ColorSequenceKeypoint.new(1.00, Color3.fromHex("#090B12")),
		})
		cardGrad.Parent = card

		local cStroke = Instance.new("UIStroke")
		cStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		cStroke.LineJoinMode = Enum.LineJoinMode.Round
		cStroke.Color = if not unlocked then Color3.fromHex("#334155") elseif isSel then cp.Accent:Lerp(Color3.new(1, 1, 1), 0.25) else cp.Accent
		cStroke.Thickness = if isSel then 2.4 else 1.4
		cStroke.Transparency = if not unlocked then 0.45 elseif isSel then 0.02 else 0.32
		cStroke.Parent = card

		-- Left 3D Boss Bust Thumbnail inside each Realm Card
		local thumbFrame = Instance.new("Frame")
		thumbFrame.Name = "BossThumb"
		thumbFrame.AnchorPoint = Vector2.new(0, 0.5)
		thumbFrame.Position = UDim2.new(0, 10, 0.5, 0)
		thumbFrame.Size = UDim2.fromOffset(82, 92)
		thumbFrame.BackgroundColor3 = Color3.fromHex("#070910")
		thumbFrame.BackgroundTransparency = 0.10
		thumbFrame.BorderSizePixel = 0
		thumbFrame.ClipsDescendants = true
		thumbFrame.Active = false
		thumbFrame.ZIndex = 57
		thumbFrame.Parent = card
		AnimeTheme.AddCorner(thumbFrame, UDim.new(0, 10))
		AnimeTheme.AddGlassStroke(thumbFrame, if unlocked then cp.Accent else Color3.fromHex("#334155"), 1.3, 0.25)
		pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, thumbFrame, cp.ModelId, not unlocked)

		-- Floor Badge (Top-Right of card)
		local floorPill = Instance.new("Frame")
		floorPill.AnchorPoint = Vector2.new(1, 0)
		floorPill.Position = UDim2.new(1, -10, 0, 10)
		floorPill.Size = UDim2.fromOffset(78, 22)
		floorPill.BackgroundColor3 = if not unlocked then Color3.fromHex("#1E293B") elseif isSel then cp.Accent else Color3.fromHex("#141826")
		floorPill.BorderSizePixel = 0
		floorPill.Active = false
		floorPill.ZIndex = 58
		floorPill.Parent = card
		AnimeTheme.AddCorner(floorPill, UDim.new(0, 6))
		makeLabel(
			floorPill,
			if not unlocked then "LOCKED" elseif isSel then "ACTIVE" else ("FLOOR " .. tostring(cp.Floor)),
			UDim2.fromScale(1, 1),
			UDim2.new(),
			10,
			if not unlocked then Color3.fromHex("#94A3B8") elseif isSel then Color3.fromHex("#08090F") else Color3.new(1, 1, 1),
			Enum.TextXAlignment.Center,
			Enum.Font.BuilderSansExtraBold,
			if isSel then 0.01 else 1.2,
			59
		)

		-- Right text stack inside card (concise, zero clutter)
		makeLabel(card, cp.Range, UDim2.new(1, -108, 0, 16), UDim2.fromOffset(102, 36), 11, if unlocked then cp.Accent else Color3.fromHex("#64748B"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.2, 58)
		makeLabel(card, cp.Realm, UDim2.new(1, -108, 0, 22), UDim2.fromOffset(102, 54), 15, if unlocked then Color3.new(1, 1, 1) else Color3.fromHex("#94A3B8"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.7, 58)
		makeLabel(card, "Boss: " .. cp.BossName, UDim2.new(1, -108, 0, 16), UDim2.fromOffset(102, 78), 11, Color3.fromHex("#CBD5E1"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 1.1, 58)

		-- Compact Reward Pill at bottom-right
		local rwPill = Instance.new("Frame")
		rwPill.AnchorPoint = Vector2.new(0, 1)
		rwPill.Position = UDim2.new(0, 102, 1, -12)
		rwPill.Size = UDim2.new(1, -112, 0, 24)
		rwPill.BackgroundColor3 = Color3.fromHex("#080A12")
		rwPill.BackgroundTransparency = 0.15
		rwPill.BorderSizePixel = 0
		rwPill.Active = false
		rwPill.ZIndex = 58
		rwPill.Parent = card
		AnimeTheme.AddCorner(rwPill, UDim.new(0, 6))
		AnimeTheme.AddGlassStroke(rwPill, if unlocked then cp.Accent else Color3.fromHex("#334155"), 1.0, 0.45)
		makeLabel(rwPill, if unlocked then cp.RewardTag else cp.UnlockHint, UDim2.new(1, -12, 1, 0), UDim2.fromOffset(6, 0), 10, if unlocked then Color3.fromHex("#FDE047") else Color3.fromHex("#94A3B8"), Enum.TextXAlignment.Center, Enum.Font.BuilderSansBold, 1.1, 59)

		if unlocked then
			AnimeTheme.AttachInteractiveButton(card, {
				Stroke = cStroke,
				HoverScale = 1.03,
				PressScale = 0.97,
				EnableGlowSweep = false,
				PlaySFXOnClick = true,
			})
			card.Activated:Connect(function()
				selectedCheckpoint = cp.Floor
				refreshStationContent("Tower", true)
			end)
		else
			card.Active = false
		end
	end

	-- Right 40%: Selected Stage 3D Boss Showcase & Launch Dock
	local rightDock = Instance.new("Frame")
	rightDock.Name = "TowerBossShowcaseDock"
	rightDock.Position = UDim2.new(0.60, 6, 0, 0)
	rightDock.Size = UDim2.new(0.40, -6, 1, 0)
	rightDock.BackgroundColor3 = Color3.fromHex("#0C0E17")
	rightDock.BackgroundTransparency = 0.04
	rightDock.BorderSizePixel = 0
	rightDock.ClipsDescendants = true
	rightDock.ZIndex = 55
	rightDock.Parent = body
	AnimeTheme.AddCorner(rightDock, UDim.new(0, 12))

	local dockGrad = Instance.new("UIGradient")
	dockGrad.Rotation = 90
	dockGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, selectedSpec.Accent:Lerp(Color3.fromHex("#11131E"), 0.72)),
		ColorSequenceKeypoint.new(0.55, Color3.fromHex("#0C0E17")),
		ColorSequenceKeypoint.new(1.00, Color3.fromHex("#080910")),
	})
	dockGrad.Parent = rightDock
	AnimeTheme.AddGlassStroke(rightDock, selectedSpec.Accent, 1.8, 0.15)

	-- Header Tag inside Boss Showcase
	makeLabel(rightDock, selectedSpec.Range, UDim2.new(1, -24, 0, 16), UDim2.fromOffset(12, 10), 11, selectedSpec.Accent, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.3, 57)
	makeLabel(rightDock, selectedSpec.Realm, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 26), 18, Color3.new(1, 1, 1), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.9, 57)

	-- Big 3D Boss Portrait Showcase
	local bossViewportBox = Instance.new("Frame")
	bossViewportBox.Name = "SelectedBoss3DBox"
	bossViewportBox.AnchorPoint = Vector2.new(0.5, 0)
	bossViewportBox.Position = UDim2.new(0.5, 0, 0, 56)
	bossViewportBox.Size = UDim2.new(1, -28, 1, -172)
	bossViewportBox.BackgroundColor3 = Color3.fromHex("#070810")
	bossViewportBox.BackgroundTransparency = 0.18
	bossViewportBox.BorderSizePixel = 0
	bossViewportBox.ClipsDescendants = true
	bossViewportBox.ZIndex = 56
	bossViewportBox.Parent = rightDock
	AnimeTheme.AddCorner(bossViewportBox, UDim.new(0, 10))
	AnimeTheme.AddGlassStroke(bossViewportBox, selectedSpec.Accent, 1.4, 0.32)
	pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, bossViewportBox, selectedSpec.ModelId, false)

	-- Boss Name Tag overlaid neatly at bottom of 3D box
	local bossBanner = Instance.new("Frame")
	bossBanner.AnchorPoint = Vector2.new(0, 1)
	bossBanner.Position = UDim2.fromScale(0, 1)
	bossBanner.Size = UDim2.new(1, 0, 0, 30)
	bossBanner.BackgroundColor3 = Color3.fromHex("#06070D")
	bossBanner.BackgroundTransparency = 0.22
	bossBanner.BorderSizePixel = 0
	bossBanner.ZIndex = 58
	bossBanner.Parent = bossViewportBox
	makeLabel(bossBanner, "BOSS: " .. string.upper(selectedSpec.BossName), UDim2.new(1, -12, 1, 0), UDim2.fromOffset(6, 0), 12, Color3.fromHex("#FDE047"), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.5, 59)

	-- Reward Summary Chips above CTA
	local chipRow = Instance.new("Frame")
	chipRow.AnchorPoint = Vector2.new(0.5, 1)
	chipRow.Position = UDim2.new(0.5, 0, 1, -68)
	chipRow.Size = UDim2.new(1, -24, 0, 32)
	chipRow.BackgroundTransparency = 1
	chipRow.ZIndex = 57
	chipRow.Parent = rightDock

	local c1 = makeCardFrame(chipRow, "RewardCoinChip", UDim2.new(0.49, 0, 1, 0), UDim2.fromOffset(0, 0), Color3.fromHex("#101320"), Color3.fromHex("#FACC15"), { EnableHoverSnap = false, ZIndex = 57 })
	AnimeIcons.CreateImage(c1, "Coin", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(16, 16), DropShadow = false, ZIndex = 58 })
	makeLabel(c1, "TowerCoin", UDim2.new(1, -30, 1, 0), UDim2.fromOffset(28, 0), 11, Color3.fromHex("#FDE047"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.2, 58)

	local c2 = makeCardFrame(chipRow, "RewardGearChip", UDim2.new(0.49, 0, 1, 0), UDim2.new(0.51, 0, 0, 0), Color3.fromHex("#101320"), selectedSpec.Accent, { EnableHoverSnap = false, ZIndex = 57 })
	AnimeIcons.CreateImage(c2, "Store_MineOre", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(16, 16), Tint = selectedSpec.Accent, DropShadow = false, ZIndex = 58 })
	makeLabel(c2, selectedSpec.RewardTag, UDim2.new(1, -30, 1, 0), UDim2.fromOffset(28, 0), 11, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.2, 58)

	-- Primary Launch CTA Button — Season 1 ("Tầng 1: Ngôi Làng Bỏ Hoang") is the
	-- only tower entry now. The legacy v2 arena (Action = "EnterTower") is retired,
	-- so this button always fires the PrototypeCh1 floor-1 teleport remote.
	attachSparkCTA(UIComponents.CreateGlossyButton({
		Parent = rightDock,
		Text = "VÀO TẦNG 1 — NGÔI LÀNG BỎ HOANG",
		Size = UDim2.new(1, -24, 0, 48),
		Position = UDim2.new(0, 12, 1, -58),
		TextSize = 15,
		Preset = if squadCount > 0 then "Green" else "DisabledGrey",
		ZIndex = 58,
		OnActivated = function()
			if squadCount <= 0 then
				UIComponents.ShowToast("Equip at least 1 Hero in your Squad [B] first!", "Warning")
				return
			end
			local protoRem = ReplicatedStorage:WaitForChild("PrototypeCh1Remotes", 5)
			local tp = if protoRem then protoRem:FindFirstChild("TeleportToPrototype") else nil
			if not (tp and tp:IsA("RemoteEvent")) then
				UIComponents.ShowToast("Season 1 — Tầng 1 chưa sẵn sàng. Thử lại sau giây lát!", "Warning")
				return
			end
			UIComponents.CloseModal("WorldStation")
			tp:FireServer()
		end,
	}), selectedSpec.Accent, squadCount > 0)
end

-- ============================================================================
-- STATION 9: GLOBAL LEADERBOARDS
-- ============================================================================
local function buildLeaderboardsStation(container: Frame)
	clearChildren(container)

	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, 0, 0, 34)
	topBar.BackgroundTransparency = 1
	topBar.ZIndex = 55
	topBar.Parent = container
	makeLabel(topBar, "TOP 10 GLOBAL LEADERBOARDS", UDim2.new(1, -120, 1, 0), UDim2.fromOffset(4, 0), 17, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.8)
	UIComponents.CreateGlossyButton({
		Parent = topBar,
		Text = "Refresh",
		Size = UDim2.fromOffset(104, 30),
		Position = UDim2.new(1, -106, 0, 2),
		TextSize = 13,
		Preset = "Cyan",
		OnActivated = function()
			local ok, res = safeInvoke(Remotes.FunctionNames.GetLeaderboards)
			if ok and res then
				cachedLeaderboards = res
				refreshStationContent("Leaderboards", true)
			end
		end,
	})

	local boardsCfg = {
		{ Key = "TopPower", Title = "TOP POWER", Color = Color3.fromRGB(250, 204, 21), Format = function(v: number) return UIComponents.FormatCompact(v) end },
		{ Key = "TopPlaytime", Title = "TOP PLAYTIME", Color = Color3.fromRGB(56, 189, 248), Format = function(v: number) return formatPlaytime(v) end },
		{ Key = "TopTower", Title = "TOP TOWER FLOOR", Color = Color3.fromRGB(248, 113, 113), Format = function(v: number) return "Floor " .. tostring(v) end },
	}

	for i, b in ipairs(boardsCfg) do
		local col = UIComponents.CreateRecessedPanel(container, UDim2.new(0.333, -6, 1, -40), UDim2.new((i - 1) * 0.333, (i - 1) * 3, 0, 40))
		makeLabel(col, b.Title, UDim2.new(1, -12, 0, 26), UDim2.fromOffset(6, 6), 15, b.Color, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.8)

		local entries = if cachedLeaderboards then cachedLeaderboards[b.Key] else nil
		if not entries or #entries == 0 then
			makeLabel(col, "No data yet", UDim2.new(1, -12, 0, 24), UDim2.fromOffset(6, 60), 13, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4)
		else
			for rIdx = 1, math.min(10, #entries) do
				local entry = entries[rIdx]
				local medalStroke: Color3? = if rIdx == 1
					then Color3.fromHex("#FACC15")
					elseif rIdx == 2 then Color3.fromHex("#CBD5E1")
					elseif rIdx == 3 then Color3.fromHex("#D97706")
					else nil
				local row = makeCardFrame(
					col,
					"R" .. tostring(rIdx),
					UDim2.new(1, -12, 0, 28),
					UDim2.fromOffset(6, 36 + (rIdx - 1) * 32),
					AnimeTheme.Colors.CardBg,
					medalStroke,
					{ Iridescent = (rIdx == 1), PhaseDeg = i * 90, EnableHoverSnap = true }
				)
				makeLabel(row, string.format("#%d %s", entry.Rank or rIdx, tostring(entry.Name)), UDim2.new(0.62, 0, 1, 0), UDim2.fromOffset(6, 0), 12, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.5)
				makeLabel(row, b.Format(entry.Value or 0), UDim2.new(0.38, -8, 1, 0), UDim2.new(0.62, 0, 0, 0), 12, b.Color, Enum.TextXAlignment.Right, UITheme.Fonts.Primary, 1.5)
			end
		end
	end
end

-- ============================================================================
-- ACTIVE TOWER OVERLAYS (PLACEMENT TRAY, 20 RANDOM EVENTS, REWARD CHEST)
-- ============================================================================
local function destroyTowerOverlays()
	if towerPlacementTray then
		towerPlacementTray:Destroy()
		towerPlacementTray = nil
	end
	if towerEventOverlay then
		towerEventOverlay:Destroy()
		towerEventOverlay = nil
	end
	if towerChestOverlay then
		towerChestOverlay:Destroy()
		towerChestOverlay = nil
	end
	lastRenderedTowerPhaseKey = ""
end

local function refreshTowerOverlays(state: any)
	-- The in-tower HUD owns the placement chrome (squad panel + bag) and the
	-- mystery-event chooser. Those overlays here duplicate it (and this file's
	-- event buttons post ResolveEventChoice, which the server ignores), so skip
	-- them while the HUD is live. The reward-chest overlay stays.
	local hudOwnsTowerChrome = UIComponents.GetHUDLayer():GetAttribute("TowerBattleHUD") == true
	if type(state) ~= "table" or state.InTower ~= true then
		destroyTowerOverlays()
		return
	end

	local tCtrl = if controllersRef then controllersRef.TowerTacticalController else nil
	local selectedTrayGUID = if tCtrl and tCtrl.GetSelectedTrayUnitGUID then tCtrl.GetSelectedTrayUnitGUID() else nil
	local phase = tostring(state.Phase or "Placement")

	local placeParts: { string } = {}
	if type(state.Placements) == "table" then
		for g, c in pairs(state.Placements) do
			table.insert(placeParts, string.format("%s:%d_%d", g, c.Row, c.Col))
		end
	end
	table.sort(placeParts)
	local renderKey = string.format("%s|%d|%s|%s|%s", phase, state.Floor or 1, tostring(state.ActiveEventId or ""), tostring(selectedTrayGUID or ""), table.concat(placeParts, ";"))

	if renderKey == lastRenderedTowerPhaseKey then
		return
	end
	lastRenderedTowerPhaseKey = renderKey

	if towerPlacementTray then towerPlacementTray:Destroy(); towerPlacementTray = nil end
	if towerEventOverlay then towerEventOverlay:Destroy(); towerEventOverlay = nil end
	if towerChestOverlay then towerChestOverlay:Destroy(); towerChestOverlay = nil end

	local hudLayer = UIComponents.GetHUDLayer()
	local popupLayer = UIComponents.GetPopupLayer()
	local profile = UIComponents.GetProfile()

	if phase == "Placement" and profile and not hudOwnsTowerChrome then
		local tray = AnimeTheme.CreateInnerCard(hudLayer, UDim2.fromOffset(740, 108), UDim2.new(0.5, 0, 1, -12), AnimeTheme.Colors.Profile.Neon, 30, Vector2.new(0.5, 1))
		tray.Name = "TowerPlacementTray"
		towerPlacementTray = tray

		makeLabel(tray, "TACTICAL PLACEMENT: Pick a Hero below -> Click Col 1-5 Tile to Deploy/Swap (Right-Click Tile to Remove)", UDim2.new(1, -24, 0, 18), UDim2.fromOffset(12, 4), 11, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4, 32)

		local placements = state.Placements or {}
		local squad = profile.ActiveSquad or {}
		for idx, guid in ipairs(squad) do
			local u = profile.Units[guid]
			if u then
				local def = GameConfig.Units[u.UnitId]
				local coord = placements[guid]
				local isSel = (selectedTrayGUID == guid)
				local rVis = if def then UITheme.GetRarityVisual(def.Rarity) else UITheme.RarityColors.Common
				local isSecret = def ~= nil and def.Rarity == "Secret"
				local card = makeCardFrame(
					tray,
					"Tray_" .. guid,
					UDim2.fromOffset(136, 76),
					UDim2.fromOffset(12 + (idx - 1) * 144, 24),
					if isSel then AnimeTheme.Colors.DeepSlate else AnimeTheme.Colors.CardBg,
					if isSel then Color3.fromRGB(250, 204, 21) elseif coord then Color3.fromRGB(34, 211, 238) else rVis.Stroke,
					{
						IsSecret = isSecret and not isSel and not coord,
						IsRainbow = (not isSel) and (not coord) and (not isSecret) and rVis.IsRainbow,
						PhaseDeg = (idx - 1) * 75,
						ZIndex = 48,
						EnableHoverSnap = true,
					}
				)

				local port = Instance.new("Frame")
				port.Size = UDim2.fromOffset(48, 48)
				port.Position = UDim2.fromOffset(6, 14)
				port.BackgroundTransparency = 1
				port.ZIndex = 50
				port.Parent = card
				PortraitAndIconRenderer.AttachUnitBustPortrait(port, u.UnitId, false)

				makeLabel(card, if def then def.Name else u.UnitId, UDim2.new(1, -60, 0, 18), UDim2.fromOffset(56, 8), 11, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.4, 50)
				local posText = if coord then string.format("R%d C%d", coord.Row, coord.Col) else "BENCHED"
				makeLabel(card, posText, UDim2.new(1, -60, 0, 16), UDim2.fromOffset(56, 28), 10, if coord then Color3.fromRGB(56, 189, 248) else Color3.fromRGB(250, 204, 21), Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.3, 50)

				local hitBtn = Instance.new("TextButton")
				hitBtn.Size = UDim2.fromScale(1, 1)
				hitBtn.BackgroundTransparency = 1
				hitBtn.Text = ""
				hitBtn.ZIndex = 51
				hitBtn.Parent = card
				hitBtn.MouseButton1Click:Connect(function()
					if tCtrl and tCtrl.SelectTrayUnit then
						tCtrl.SelectTrayUnit(guid)
					end
				end)
			end
		end
	elseif phase == "EventChoice" and not hudOwnsTowerChrome then
		local overlay = Instance.new("TextButton")
		overlay.Name = "TowerEventOverlay"
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.BackgroundColor3 = Color3.fromHex("#04060A")
		overlay.BackgroundTransparency = 0.45
		overlay.Text = ""
		overlay.AutoButtonColor = false
		overlay.ZIndex = 95
		overlay.Parent = popupLayer
		towerEventOverlay = overlay

		local evMeta = state.ActiveEventMeta or {}
		local opts = state.ActiveEventOptions or {}
		local cardH = math.clamp(190 + #opts * 66, 280, 480)
		local card = makeCardFrame(overlay, "EventCard", UDim2.fromOffset(560, cardH), UDim2.new(0.5, -280, 0.5, -cardH * 0.5), AnimeTheme.Colors.ShellBgBottom, Color3.fromRGB(192, 132, 252), { ZIndex = 96, RotatingPalette = "VioletOrbit", EnableHoverSnap = false })

		local catTag = string.upper(tostring(evMeta.Category or "RANDOM EVENT"))
		makeLabel(card, string.format("FLOOR %d  |  [%s]", state.Floor or 1, catTag), UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 12), 12, Color3.fromRGB(192, 132, 252), Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4, 98)
		makeLabel(card, tostring(evMeta.Name or state.ActiveEventId or "Tower Mystery"), UDim2.new(1, -24, 0, 28), UDim2.fromOffset(12, 34), 21, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.0, 98)
		local desc = makeLabel(card, tostring(evMeta.Description or "Choose how your squad resolves this encounter:"), UDim2.new(1, -36, 0, 42), UDim2.fromOffset(18, 66), 13, UITheme.Colors.TextWhite, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4, 98)
		desc.TextWrapped = true

		for i, opt in ipairs(opts) do
			local y = 116 + (i - 1) * 64
			local row = makeCardFrame(card, "Opt_" .. tostring(i), UDim2.new(1, -32, 0, 56), UDim2.fromOffset(16, y), AnimeTheme.Colors.DeepSlate, Color3.fromRGB(56, 189, 248), { ZIndex = 97, EnableHoverSnap = true })
			makeLabel(row, tostring(opt.Label or opt.OptionId), UDim2.new(1, -130, 0, 22), UDim2.fromOffset(10, 6), 13, UITheme.Colors.TextGold, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.5, 98)
			makeLabel(row, tostring(opt.Subtext or ""), UDim2.new(1, -130, 0, 18), UDim2.fromOffset(10, 30), 11, UITheme.Colors.TextWhite, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.3, 98)

			UIComponents.CreateGlossyButton({
				Parent = row,
				Text = "CHOOSE",
				Size = UDim2.fromOffset(106, 36),
				Position = UDim2.new(1, -114, 0.5, -18),
				TextSize = 13,
				Preset = "Cyan",
				ZIndex = 99,
				OnActivated = function()
					if tCtrl and tCtrl.InvokeAction then
						tCtrl.InvokeAction({ Action = "ResolveEventChoice", OptionId = opt.OptionId })
					end
				end,
			})
		end
	elseif phase == "RewardChest" and type(state.LastChestSummary) == "table" then
		local sum = state.LastChestSummary
		local overlay = Instance.new("TextButton")
		overlay.Name = "TowerChestOverlay"
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.BackgroundColor3 = Color3.fromHex("#04060A")
		overlay.BackgroundTransparency = 0.45
		overlay.Text = ""
		overlay.AutoButtonColor = false
		overlay.ZIndex = 95
		overlay.Parent = popupLayer
		towerChestOverlay = overlay

		local card = makeCardFrame(overlay, "ChestCard", UDim2.fromOffset(480, 340), UDim2.new(0.5, -240, 0.5, -170), AnimeTheme.Colors.ShellBgBottom, Color3.fromRGB(250, 204, 21), { ZIndex = 96, RotatingPalette = "AnniversaryGold", EnableHoverSnap = false })

		local headerTitle = if sum.RoomType == "Boss" then string.format("BOSS FLOOR %d CONQUERED!", sum.Floor or 15) else string.format("FLOOR %d VICTORY CHEST!", sum.Floor or 1)
		makeLabel(card, headerTitle, UDim2.new(1, -24, 0, 30), UDim2.fromOffset(12, 16), 21, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.0, 98)
		makeLabel(card, "100% Squad HP Restored", UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 48), 12, Color3.fromRGB(74, 222, 128), Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4, 98)

		local lines: { { Text: string, Color: Color3 } } = {
			{ Text = string.format("+%s TowerCoin", AnimeTheme.FormatNumber(sum.TowerCoin or 0)), Color = UITheme.Colors.TextGold },
			{ Text = string.format("+%s Gems", AnimeTheme.FormatNumber(sum.Gems or 0)), Color = Color3.fromRGB(103, 232, 249) },
		}
		if sum.MaterialId and (sum.MaterialCount or 0) > 0 then
			table.insert(lines, { Text = string.format("+%dx %s", sum.MaterialCount, tostring(sum.MaterialId)), Color = Color3.fromRGB(192, 132, 252) })
		end
		if sum.UnlockedCheckpoint then
			table.insert(lines, { Text = string.format("NEW CHECKPOINT UNLOCKED: Floor %d!", sum.UnlockedCheckpoint), Color = Color3.fromRGB(74, 222, 128) })
		end
		if sum.EligibleMineZone then
			table.insert(lines, { Text = string.format("MINE ZONE %d NOW UNLOCKABLE!", sum.EligibleMineZone), Color = Color3.fromRGB(56, 189, 248) })
		end
		if sum.SecretUnitName then
			table.insert(lines, { Text = "ULTRA-RARE SECRET DROP: " .. tostring(sum.SecretUnitName) .. "!", Color = Color3.fromRGB(244, 63, 94) })
		end

		for i, ln in ipairs(lines) do
			makeLabel(card, ln.Text, UDim2.new(1, -32, 0, 24), UDim2.fromOffset(16, 82 + (i - 1) * 28), 15, ln.Color, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.6, 98)
		end

		local nextBtnText = if sum.IsMaxFloorCleared then "COMPLETE TOWER VICTORY!" else string.format("CLAIM & ADVANCE TO FLOOR %d", (sum.Floor or 1) + 1)
		attachSparkCTA(UIComponents.CreateGlossyButton({
			Parent = card,
			Text = nextBtnText,
			Size = UDim2.new(1, -48, 0, 46),
			Position = UDim2.new(0, 24, 1, -62),
			TextSize = 15,
			Preset = "Green",
			ZIndex = 99,
			OnActivated = function()
				if tCtrl and tCtrl.InvokeAction then
					tCtrl.InvokeAction({ Action = "ClaimChestAndAdvance" })
				end
			end,
		}), AnimeTheme.Colors.Units.Neon, true)
	end
end

-- ============================================================================
-- STATION ROUTING & SHELL
-- ============================================================================
local function serializeMaterialsSig(profile: Types.PlayerProfileData?): string
	if not profile or not profile.Materials then
		return ""
	end
	local keys: { string } = {}
	for k in pairs(profile.Materials :: { [string]: number }) do
		table.insert(keys, k)
	end
	table.sort(keys)
	local parts: { string } = {}
	for _, k in ipairs(keys) do
		table.insert(parts, k .. "=" .. tostring((profile.Materials :: { [string]: number })[k] or 0))
	end
	return table.concat(parts, ",")
end

local function serializeUnitsSig(profile: Types.PlayerProfileData?): string
	if not profile or not profile.Units then
		return ""
	end
	local keys: { string } = {}
	for guid in pairs(profile.Units) do
		table.insert(keys, guid)
	end
	table.sort(keys)
	local parts: { string } = {}
	for _, guid in ipairs(keys) do
		local u = profile.Units[guid]
		table.insert(parts, string.format("%s:%s:%s:%s", guid, u.UnitId, u.Potential, if u.IsLocked then "L" else "U"))
	end
	return table.concat(parts, ";")
end

local function serializeEquipsSig(profile: Types.PlayerProfileData?): string
	if not profile or not profile.Equipments then
		return ""
	end
	local keys: { string } = {}
	for guid in pairs(profile.Equipments) do
		table.insert(keys, guid)
	end
	table.sort(keys)
	local parts: { string } = {}
	for _, guid in ipairs(keys) do
		local eq = profile.Equipments[guid]
		table.insert(parts, string.format("%s:%s:T%d:%d:%s:%s", guid, eq.Slot, eq.Tier or 1, eq.EnhanceLevel, if eq.IsLocked then "L" else "U", eq.EquippedByUnitGUID or ""))
	end
	return table.concat(parts, ";")
end

local function computeStationFingerprint(station: StationType, profile: Types.PlayerProfileData?): string
	local curr = if profile then profile.Currencies else nil
	local coins = if curr then math.floor(curr.TowerCoin or 0) else 0
	local gems = if curr then math.floor(curr.Gems or 0) else 0
	local soulLv = if profile then (profile.SoulTowerLevel or 1) else 1
	local forgeLv = if profile then (profile.ForgeLevel or 1) else 1

	if station == "Banner" then
		local legPity = if profile and profile.PityCounters then (profile.PityCounters.Legendary or 0) else 0
		local mythPity = if profile and profile.PityCounters then (profile.PityCounters.Mythical or 0) else 0
		local delParts: { string } = {}
		if profile and profile.AutoGacha and profile.AutoGacha.AutoDeleteRarities then
			for _, r in ipairs(AUTO_FILTER_RARITIES) do
				if profile.AutoGacha.AutoDeleteRarities[r] then
					table.insert(delParts, r)
				end
			end
		end
		local gpParts: { string } = {}
		if profile and profile.OwnedGamepasses then
			for k, v in pairs(profile.OwnedGamepasses) do
				if v then
					table.insert(gpParts, k)
				end
			end
			table.sort(gpParts)
		end
		local bHour = if cachedBannerState then tostring(cachedBannerState.HourId or "") else "none"
		return string.format("Banner|%s|%s|%s|%s|%d|%d|%d|%s|%s", selectedBannerTab, bannerOverlayMode, tostring(skipSummonAnimation), bHour, gems, legPity, mythPity, table.concat(delParts, ","), table.concat(gpParts, ","))
	elseif station == "SoulTower" then
		return string.format("Soul|%d|%d|%s", soulLv, coins, serializeMaterialsSig(profile))
	elseif station == "Evolution" then
		return string.format("Evo|%d|%s|%d|%s|%s", soulLv, selectedEvoUnitGUID or "", coins, serializeMaterialsSig(profile), serializeUnitsSig(profile))
	elseif station == "PotentialTransfer" then
		return string.format("Trans|%s|%s|%d|%s|%s", selectedTransferSourceGUID or "", selectedTransferTargetGUID or "", coins, serializeMaterialsSig(profile), serializeUnitsSig(profile))
	elseif station == "Craft" then
		local fKeys: { string } = {}
		for g, v in pairs(selectedCraftFodders) do
			if v then
				table.insert(fKeys, g)
			end
		end
		table.sort(fKeys)
		return string.format("Craft|%s|%s|%s|%s|%d|%s|%s", selectedCraftMode, selectedCraftSeries, selectedSecretId, table.concat(fKeys, ","), coins, serializeMaterialsSig(profile), serializeUnitsSig(profile))
	elseif station == "Forge" then
		return string.format("Forge|%s|%s|%s|%d|%s|%s|%s|%d|%d|%s|%s", selectedForgeTab, selectedForgeCatalogFilter, selectedForgeSlot, selectedForgeTier, selectedEnhanceSlotFilter, selectedEnhanceEquipGUID or "", selectedHammerId or "", forgeLv, coins, serializeMaterialsSig(profile), serializeEquipsSig(profile))
	elseif station == "Mine" then
		return string.format("Mine|%d|%d|%d|%s", selectedMineZone, coins, if profile then (profile.HighestTowerFloor or 1) else 1, serializeUnitsSig(profile))
	elseif station == "Tower" then
		return string.format("Tower|%d|%d|%d", selectedCheckpoint, if profile then (profile.HighestTowerFloor or 1) else 1, if profile and profile.ActiveSquad then #profile.ActiveSquad else 0)
	else
		return "Leaderboards|" .. (if cachedLeaderboards then "ok" else "nil")
	end
end

local function computeStationScanKey(station: StationType): string
	if station == "Banner" then
		local bHour = if cachedBannerState then tostring(cachedBannerState.HourId or "") else "none"
		return "Banner|" .. selectedBannerTab .. "|" .. bHour
	elseif station == "Craft" then
		return "Craft|" .. selectedCraftMode
	elseif station == "Forge" then
		return "Forge|" .. selectedForgeTab
	elseif station == "Mine" then
		return "Mine|" .. tostring(selectedMineZone)
	elseif station == "Leaderboards" then
		return "Leaderboards|" .. (if cachedLeaderboards then "ready" else "empty")
	end
	return station
end

refreshStationContent = function(station: StationType, force: boolean?)
	local profile = UIComponents.GetProfile()

	if station == "Forge" and forgeContentHost then
		currentStation = "Forge"
		local fp = computeStationFingerprint("Forge", profile)
		if not force and lastStationFingerprints.Forge == fp and #forgeContentHost:GetChildren() > 0 then
			return
		end
		lastStationFingerprints.Forge = fp
		UIComponents.HideHoverTooltip()
		buildForgeStation(forgeContentHost, profile)
		return
	end

	local shell = modalShell
	if not shell then
		return
	end

	currentStation = station
	applyStationThemeToShell(station)
	for _, tabInfo in ipairs(STATION_TABS) do
		if tabInfo.Id == station then
			shell.SetTitle(tabInfo.Title)
		end
		local cont = stationContainers[tabInfo.Id]
		if cont then
			cont.Visible = (tabInfo.Id == station)
		end
	end

	local targetCont = stationContainers[station]
	if not targetCont then
		return
	end

	local fp = computeStationFingerprint(station, profile)
	if not force and lastStationFingerprints[station] == fp and #targetCont:GetChildren() > 0 then
		return
	end
	lastStationFingerprints[station] = fp
	UIComponents.HideHoverTooltip()

	if station == "Banner" then
		buildBannerStation(targetCont, profile)
	elseif station == "SoulTower" then
		buildSoulTowerStation(targetCont, profile)
	elseif station == "Evolution" then
		buildEvolutionStation(targetCont, profile)
	elseif station == "PotentialTransfer" then
		buildPotentialTransferStation(targetCont, profile)
	elseif station == "Craft" then
		buildCraftStation(targetCont, profile)
	elseif station == "Mine" then
		buildMineStation(targetCont, profile)
	elseif station == "Tower" then
		buildTowerEntryStation(targetCont, profile)
	elseif station == "Leaderboards" then
		buildLeaderboardsStation(targetCont)
	end
end

local function applyOpenContext(context: any?)
	local targetStation: StationType = "Banner"
	if type(context) == "table" then
		if type(context.Station) == "string" and stationContainers[context.Station :: StationType] then
			targetStation = context.Station :: StationType
		end
		if type(context.Series) == "string" and (GameConfig.CraftRecipes :: { [string]: any })[context.Series] ~= nil then
			selectedCraftSeries = context.Series
		end
		if type(context.UnitGUID) == "string" then
			selectedEvoUnitGUID = context.UnitGUID
		end
		if type(context.EquipGUID) == "string" then
			selectedEnhanceEquipGUID = context.EquipGUID
			selectedForgeTab = "Enhance"
		end
	end

	if targetStation == "Forge" then
		task.defer(function()
			if modalShell and modalShell.IsOpen() then
				modalShell.Close()
			end
			UIComponents.OpenModal("ForgeFullscreen", context)
		end)
		return
	end

	if targetStation == "Banner" then
		if not bannerSyncInFlight then
			bannerSyncInFlight = true
			task.spawn(function()
				local ok, bState = safeInvoke(Remotes.FunctionNames.GetBannerState)
				bannerSyncInFlight = false
				if ok and type(bState) == "table" then
					cachedBannerState = bState
					bannerSyncClock = os.clock()
					if modalShell and modalShell.IsOpen() and currentStation == "Banner" then
						refreshStationContent("Banner", true)
					end
				end
			end)
		end
	elseif targetStation == "Mine" then
		task.spawn(function()
			safeInvoke(Remotes.FunctionNames.MineAction, { Action = "GetMineState" })
		end)
	elseif targetStation == "Leaderboards" then
		task.spawn(function()
			local ok, res = safeInvoke(Remotes.FunctionNames.GetLeaderboards)
			if ok and res then
				cachedLeaderboards = res
				if modalShell and modalShell.IsOpen() and currentStation == "Leaderboards" then
					refreshStationContent("Leaderboards", true)
				end
			end
		end)
	end

	refreshStationContent(targetStation, true)
end

function WorldStationModalsUI.OpenStation(stationType: string, context: any?)
	local ctx = if type(context) == "table" then table.clone(context) else {}
	ctx.Station = stationType
	if stationType == "Forge" then
		UIComponents.OpenModal("ForgeFullscreen", ctx)
		return
	end
	UIComponents.OpenModal("WorldStation", ctx)
end

local function buildForgeFullscreenHub()
	local modalLayer = UIComponents.GetModalLayer()
	local root = Instance.new("Frame")
	root.Name = "ForgeFullscreenRoot"
	root.Size = UDim2.fromScale(1, 1)
	root.Position = UDim2.fromScale(0, 0)
	root.BackgroundTransparency = 1
	root.Visible = false
	root.ZIndex = 42
	root.Parent = modalLayer
	forgeFullscreenRoot = root

	local BAR_H = 50
	local topNav = Instance.new("Frame")
	topNav.Name = "ForgeTopNavBar"
	topNav.Position = UDim2.fromOffset(0, 6)
	topNav.Size = UDim2.new(1, 0, 0, BAR_H)
	topNav.BackgroundColor3 = AnimeTheme.Colors.HeaderBg
	topNav.BackgroundTransparency = 0.04
	topNav.BorderSizePixel = 0
	topNav.ClipsDescendants = false
	topNav.ZIndex = 50
	topNav.Parent = root

	local navStroke = Instance.new("UIStroke")
	navStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	navStroke.Color = Color3.new(1, 1, 1)
	navStroke.Thickness = 1.6
	navStroke.Transparency = 0.15
	navStroke.Parent = topNav
	LivingUIMotion.AttachRotatingGradient(navStroke, LivingUIMotion.Palettes.UnitsFireGold, 54, 0)

	-- Left Group shifted cleanly past Roblox CoreGui top-left controls using live TopbarInset + UIScale
	local leftGroup = Instance.new("Frame")
	leftGroup.Name = "ForgeLeftNavGroup"
	leftGroup.Position = UDim2.fromOffset(240, 0)
	leftGroup.Size = UDim2.fromOffset(510, BAR_H)
	leftGroup.BackgroundTransparency = 1
	leftGroup.ZIndex = 52
	leftGroup.Parent = topNav

	local uiScaleRef = modalLayer:FindFirstChildOfClass("UIScale")
	local function updateForgeTopInset()
		local layerAbsX = modalLayer.AbsolutePosition.X
		local minLeftX = 225
		local okInset, topbarRect = pcall(function()
			return (GuiService :: any).TopbarInset
		end)
		if okInset and typeof(topbarRect) == "Rect" and topbarRect.Min.X > 0 then
			minLeftX = math.max(minLeftX, math.ceil(topbarRect.Min.X) + 14)
		end
		local activeScale = if uiScaleRef and uiScaleRef.Scale > 0.1 then uiScaleRef.Scale else 1
		leftGroup.Position = UDim2.fromOffset(math.max(225, math.ceil((minLeftX - layerAbsX) / activeScale)), 0)
	end
	updateForgeTopInset()
	if uiScaleRef then
		uiScaleRef:GetPropertyChangedSignal("Scale"):Connect(updateForgeTopInset)
	end
	modalLayer:GetPropertyChangedSignal("AbsolutePosition"):Connect(updateForgeTopInset)
	pcall(function()
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(updateForgeTopInset)
	end)

	makeLabel(leftGroup, "BLACKSMITH FORGE", UDim2.fromOffset(154, BAR_H), UDim2.fromOffset(0, 0), 14, Color3.fromHex("#FFD147"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 2.0, 52)

	local tabPositions = {
		{ Id = "Forge" :: ForgeTabId, Label = "FORGE", X = 160, W = 90 },
		{ Id = "Enhance" :: ForgeTabId, Label = "ENHANCE", X = 256, W = 112 },
		{ Id = "Salvage" :: ForgeTabId, Label = "SALVAGE", X = 374, W = 104 },
	}
	for _, spec in ipairs(tabPositions) do
		local tId = spec.Id
		forgeTabBtns[tId] = UIComponents.CreateGlossyButton({
			Parent = leftGroup,
			Name = "ForgeNavTab_" .. tId,
			Text = spec.Label,
			Size = UDim2.fromOffset(spec.W, 34),
			Position = UDim2.fromOffset(spec.X, 8),
			TextSize = 12,
			ZIndex = 53,
			Preset = if selectedForgeTab == tId then "Orange" else "DarkTab",
			OnActivated = function()
				selectedForgeTab = tId
				refreshStationContent("Forge", true)
			end,
		})
	end

	-- Right Currency + Forge Level Pills + Spirit Flame [X] Close Button
	local coinPill = Instance.new("Frame")
	coinPill.AnchorPoint = Vector2.new(1, 0.5)
	coinPill.Position = UDim2.new(1, -242, 0.5, 0)
	coinPill.Size = UDim2.fromOffset(112, 30)
	coinPill.BackgroundColor3 = Color3.fromHex("#090B10")
	coinPill.BorderSizePixel = 0
	coinPill.ZIndex = 52
	coinPill.Parent = topNav
	AnimeTheme.AddCorner(coinPill, UDim.new(0, 8))
	AnimeTheme.AddGlassStroke(coinPill, Color3.fromHex("#FACC15"), 1.2, 0.25)
	AnimeIcons.CreateImage(coinPill, "Coin", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0), Size = UDim2.fromOffset(16, 16), ZIndex = 53 })
	forgeCoinLabel = makeLabel(coinPill, "0", UDim2.new(1, -30, 1, 0), UDim2.fromOffset(26, 0), 12, Color3.fromHex("#FACC15"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.4, 53)

	local gemPill = Instance.new("Frame")
	gemPill.AnchorPoint = Vector2.new(1, 0.5)
	gemPill.Position = UDim2.new(1, -122, 0.5, 0)
	gemPill.Size = UDim2.fromOffset(112, 30)
	gemPill.BackgroundColor3 = Color3.fromHex("#090B10")
	gemPill.BorderSizePixel = 0
	gemPill.ZIndex = 52
	gemPill.Parent = topNav
	AnimeTheme.AddCorner(gemPill, UDim.new(0, 8))
	AnimeTheme.AddGlassStroke(gemPill, Color3.fromHex("#5CE1FF"), 1.2, 0.25)
	AnimeIcons.CreateImage(gemPill, "Store_MineOre", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0), Size = UDim2.fromOffset(16, 16), Tint = Color3.fromHex("#5CE1FF"), ZIndex = 53 })
	forgeGemLabel = makeLabel(gemPill, "0", UDim2.new(1, -30, 1, 0), UDim2.fromOffset(26, 0), 12, Color3.fromHex("#5CE1FF"), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.4, 53)

	forgeLvBadgeLabel = makeLabel(topNav, "Forge Lv.1", UDim2.fromOffset(220, BAR_H), UDim2.new(1, -364, 0, 0), 12, Color3.fromHex("#FDBA74"), Enum.TextXAlignment.Right, Enum.Font.BuilderSansExtraBold, 1.4, 52)
	if forgeLvBadgeLabel then
		forgeLvBadgeLabel.AnchorPoint = Vector2.new(1, 0)
	end

	local closeBtn = Instance.new("TextButton")
	closeBtn.Name = "ForgeCloseBtn"
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -18, 0.5, 0)
	closeBtn.Size = UDim2.fromOffset(44, 44)
	closeBtn.BackgroundTransparency = 1
	closeBtn.Text = ""
	closeBtn.AutoButtonColor = false
	closeBtn.ZIndex = 58
	closeBtn.Parent = topNav
	LivingUIMotion.CreateSpiritFlameButton(closeBtn, LivingUIMotion.Palettes.UnitsFireGold, Color3.fromHex("#FF9B26"), 58)
	closeBtn.Activated:Connect(function()
		UIComponents.CloseModal("ForgeFullscreen")
	end)

	local host = Instance.new("Frame")
	host.Name = "ForgeFullscreenContentHost"
	host.Position = UDim2.fromOffset(10, 62)
	host.Size = UDim2.new(1, -20, 1, -70)
	host.BackgroundTransparency = 1
	host.ZIndex = 43
	host.Parent = root
	forgeContentHost = host

	UIComponents.RegisterModal("ForgeFullscreen", {
		BlurSize = 18,
		Open = function(context: any?)
			forgeFullscreenOpen = true
			if type(context) == "table" and type(context.EquipGUID) == "string" then
				selectedEnhanceEquipGUID = context.EquipGUID
				selectedForgeTab = "Enhance"
			end
			if forgeFullscreenRoot then
				forgeFullscreenRoot.Visible = true
			end
			refreshStationContent("Forge", true)
		end,
		Close = function()
			forgeFullscreenOpen = false
			UIComponents.HideHoverTooltip()
			if forgeFullscreenRoot then
				forgeFullscreenRoot.Visible = false
			end
		end,
		IsOpen = function(): boolean
			return forgeFullscreenOpen
		end,
	})
end

function WorldStationModalsUI.Init(controllers: any)
	if isInitialized then
		return
	end
	isInitialized = true
	controllersRef = controllers

	buildForgeFullscreenHub()

	local shell = UIComponents.CreateModalShell({
		ModalId = "WorldStation",
		Title = "BANNER",
		GlowTheme = "Station",
		HeaderStyle = "CyanStation",
		TransitionMode = "SlideUp",
		BlurSize = 22,
		Size = UDim2.fromOffset(880, 520),
		OnOpened = function(context: any?)
			applyOpenContext(context)
		end,
		OnClosed = function()
			bannerOverlayMode = "None"
			UIComponents.HideHoverTooltip()
		end,
	})
	modalShell = shell
	shell.ContentArea.ClipsDescendants = false

	local bodyHost = Instance.new("Frame")
	bodyHost.Name = "StationBodyHost"
	bodyHost.Size = UDim2.fromScale(1, 1)
	bodyHost.Position = UDim2.fromOffset(0, 0)
	bodyHost.BackgroundTransparency = 1
	bodyHost.ClipsDescendants = false
	bodyHost.ZIndex = 53
	bodyHost.Parent = shell.ContentArea

	for _, tabInfo in ipairs(STATION_TABS) do
		local cont = Instance.new("Frame")
		cont.Name = "Container_" .. tabInfo.Id
		cont.Size = UDim2.fromScale(1, 1)
		cont.BackgroundTransparency = 1
		cont.ClipsDescendants = false
		cont.Visible = false
		cont.ZIndex = 53
		cont.Parent = bodyHost
		stationContainers[tabInfo.Id] = cont
	end
end

function WorldStationModalsUI.Start()
	if isStarted then
		return
	end
	isStarted = true

	UIComponents.EnsureProfileSyncStarted()
	UIComponents.OnProfileChanged(function()
		if forgeFullscreenOpen then
			refreshStationContent("Forge", false)
		elseif modalShell and modalShell.IsOpen() then
			refreshStationContent(currentStation, false)
		end
		local tCtrl = if controllersRef then controllersRef.TowerTacticalController else nil
		if tCtrl and tCtrl.GetState then
			lastRenderedTowerPhaseKey = ""
			refreshTowerOverlays(tCtrl.GetState())
		end
	end)

	Remotes.GetEvent(Remotes.EventNames.MineStateSync).OnClientEvent:Connect(function(payload: any)
		cachedMineState = payload
		if modalShell and modalShell.IsOpen() and currentStation == "Mine" then
			refreshStationContent("Mine", true)
		end
	end)

	local tCtrl = if controllersRef then controllersRef.TowerTacticalController else nil
	if tCtrl and tCtrl.OnStateChanged then
		tCtrl.OnStateChanged(refreshTowerOverlays)
		if tCtrl.GetState then
			refreshTowerOverlays(tCtrl.GetState())
		end
	end

	-- Centralized Heartbeat 1s accumulator for Hourly Banner rotation countdown (zero while-true loops)
	if bannerHeartbeatConn then
		bannerHeartbeatConn:Disconnect()
	end
	bannerHeartbeatConn = RunService.Heartbeat:Connect(function(dt: number)
		if not (modalShell and modalShell.IsOpen() and currentStation == "Banner") then
			return
		end
		bannerTimerAccum += dt
		if bannerTimerAccum < 1.0 then
			return
		end
		bannerTimerAccum -= 1.0
		if cachedBannerState and type(cachedBannerState.SecondsRemaining) == "number" then
			local rem = math.max(0, cachedBannerState.SecondsRemaining - (os.clock() - bannerSyncClock))
			if bannerCountdownLabel and bannerCountdownLabel.Parent then
				bannerCountdownLabel.Text = formatBannerCountdown(rem)
			end
			if bannerTimerFill and bannerTimerFill.Parent then
				bannerTimerFill.Size = UDim2.fromScale(math.clamp(rem / 3600, 0.04, 1), 1)
			end
			if rem <= 0 and not bannerSyncInFlight then
				bannerSyncInFlight = true
				cachedBannerState = nil
				task.spawn(function()
					local ok, bState = safeInvoke(Remotes.FunctionNames.GetBannerState)
					bannerSyncInFlight = false
					if ok and type(bState) == "table" then
						cachedBannerState = bState
						bannerSyncClock = os.clock()
						if modalShell and modalShell.IsOpen() and currentStation == "Banner" then
							refreshStationContent("Banner", true)
						end
					end
				end)
			end
		end
	end)
end

return WorldStationModalsUI

