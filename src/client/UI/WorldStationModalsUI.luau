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
local ItemCatalog = require(ReplicatedStorage.Shared.ItemCatalog)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)
local Workspace = game:GetService("Workspace")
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
	| "Craft"
	| "Forge"
	| "Tower"

local STATION_TABS: { { Id: StationType, Title: string } } = {
	{ Id = "Banner", Title = "BANNER" },
	{ Id = "SoulTower", Title = "SOUL TOWER" },
	{ Id = "Evolution", Title = "EVOLUTION ALTAR" },
	{ Id = "Craft", Title = "CRAFT ALTAR" },
	{ Id = "Forge", Title = "BLACKSMITH FORGE" },
	{ Id = "Tower", Title = "INFINITE TOWER" },
}

local AUTO_FILTER_RARITIES: { Types.Rarity } = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }
local FORGE_SLOTS: { Types.EquipmentSlot } = { "Weapon", "Necklace", "Relic" }

local TIER_VISUALS: { [number]: { Color: Color3, Bg: Color3, Tag: string } } = {
	[1] = { Color = AnimeTheme.Colors.AccentCyan, Bg = UITheme.Palette.Surfaces.Panel, Tag = "TIER 1" },
	[2] = { Color = AnimeTheme.Colors.AccentViolet, Bg = UITheme.Palette.Surfaces.Panel, Tag = "TIER 2" },
	[3] = { Color = UITheme.Palette.Accents.Bronze.Base, Bg = UITheme.Palette.Surfaces.Inset, Tag = "TIER 3" },
}

local SLOT_ART_KEYS: { [string]: string } = {
	Weapon = "Equip_Weapon",
	Necklace = "Equip_Necklace",
	-- TODO_ICON: Equip_Relic
	Relic = "Item_HakiCrystal",
}

local SLOT_STAT_TAGS: { [string]: string } = {
	Weapon = "DMG",
	Necklace = "HP",
	Relic = "HP",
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
		FlameTint = AnimeTheme.Colors.TextCyan,
		Speed = LivingUIMotion.PaletteSpeeds.SummonGlobal,
		GlowColor = UITheme.Palette.Accents.Cyan.Base,
		AccentLight = UITheme.Palette.Accents.Cyan.Base,
		AccentDark = UITheme.Palette.Accents.Blue.Base,
	},
	Selection = {
		PaletteKey = "SummonSelection",
		FlameTint = UITheme.Palette.Accents.Magenta.Base,
		Speed = LivingUIMotion.PaletteSpeeds.SummonSelection,
		GlowColor = UITheme.Palette.Accents.Magenta.Base,
		AccentLight = UITheme.Palette.Accents.Magenta.Light,
		AccentDark = UITheme.Palette.Accents.Magenta.Base,
	},
}

local STATION_THEMES: { [string]: StationThemeSpec } = {
	Banner = BANNER_THEMES.Global,
	SoulTower = {
		PaletteKey = "FrostCyan",
		FlameTint = AnimeTheme.Colors.TextCyan,
		Speed = LivingUIMotion.PaletteSpeeds.FrostCyan,
		GlowColor = AnimeTheme.Colors.TextCyan,
		AccentLight = AnimeTheme.Colors.TextCyan,
		AccentDark = UITheme.Palette.Accents.Blue.Base,
	},
	Tower = {
		PaletteKey = "FrostCyan",
		FlameTint = AnimeTheme.Colors.TextCyan,
		Speed = LivingUIMotion.PaletteSpeeds.FrostCyan,
		GlowColor = AnimeTheme.Colors.TextCyan,
		AccentLight = AnimeTheme.Colors.TextCyan,
		AccentDark = UITheme.Palette.Accents.Blue.Base,
	},
	Evolution = {
		PaletteKey = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, UITheme.Palette.Accents.Purple.Base),
			ColorSequenceKeypoint.new(0.55, UITheme.Palette.Accents.Purple.Base),
			ColorSequenceKeypoint.new(1.0, AnimeTheme.Colors.AccentGold),
		}),
		FlameTint = AnimeTheme.Colors.AccentViolet,
		Speed = LivingUIMotion.PaletteSpeeds.VioletOrbit,
		GlowColor = UITheme.Palette.Accents.Purple.Light,
		AccentLight = UITheme.Palette.Accents.Purple.Light,
		AccentDark = UITheme.Palette.Accents.Purple.Dark,
	},
	PotentialTransfer = {
		PaletteKey = "VioletOrbit",
		FlameTint = AnimeTheme.Colors.AccentViolet,
		Speed = LivingUIMotion.PaletteSpeeds.VioletOrbit,
		GlowColor = UITheme.Palette.Accents.Purple.Light,
		AccentLight = UITheme.Palette.Accents.Purple.Light,
		AccentDark = UITheme.Palette.Accents.Purple.Dark,
	},
	Forge = {
		PaletteKey = "UnitsFireGold",
		FlameTint = UITheme.Palette.Accents.Bronze.Base,
		Speed = LivingUIMotion.PaletteSpeeds.UnitsFireGold,
		GlowColor = UITheme.Palette.Accents.Gold.Base,
		AccentLight = UITheme.Palette.Accents.Gold.Base,
		AccentDark = UITheme.Palette.Accents.Red.Dark,
	},
	Mine = {
		PaletteKey = "EmeraldForge",
		FlameTint = AnimeTheme.Colors.TextGreen,
		Speed = LivingUIMotion.PaletteSpeeds.EmeraldForge,
		GlowColor = AnimeTheme.Colors.TextGreen,
		AccentLight = AnimeTheme.Colors.TextGreen,
		AccentDark = UITheme.Palette.Accents.Green.Dark,
	},
	Craft = {
		PaletteKey = "IridescentSlot",
		FlameTint = AnimeTheme.Colors.TextCyan,
		Speed = LivingUIMotion.PaletteSpeeds.IridescentSlot,
		GlowColor = AnimeTheme.Colors.TextCyan,
		AccentLight = UITheme.Palette.Accents.Teal.Dark,
		AccentDark = UITheme.Palette.Accents.Purple.Dark,
	},
	Leaderboards = {
		PaletteKey = "AnniversaryGold",
		FlameTint = UITheme.Palette.Accents.Gold.Base,
		Speed = LivingUIMotion.PaletteSpeeds.AnniversaryGold,
		GlowColor = AnimeTheme.Colors.TextGold,
		AccentLight = AnimeTheme.Colors.TextGold,
		AccentDark = UITheme.Palette.Accents.Bronze.Dark,
	},
}

local SECRET_UNIT_IDS: { string } = { "Sukuna", "Saitama" }
local SECRET_CRIMSON_STROKE = UITheme.Palette.Accents.Magenta.Dark
local SECRET_VIGNETTE_TOP = UITheme.Palette.Surfaces.Inset
local SECRET_VIGNETTE_BOT = UITheme.Palette.Surfaces.InsetDeep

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
local selectedEvoInspectMode: boolean = false
local selectedTransferSourceGUID: string? = nil
local selectedTransferTargetGUID: string? = nil
local selectedCraftMode: "Craft" | "Secret" = "Craft"
local selectedCraftSeries: string = "DragonBall"
local selectedSecretId: string = "Sukuna"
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
	f.BackgroundColor3 = if isSecret then SECRET_VIGNETTE_BOT else UITheme.Palette.Surfaces.InsetDeep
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
			then bgColor:Lerp(UITheme.Palette.Surfaces.InsetDeep, 0.55)
			elseif isVivid then accent:Lerp(UITheme.Palette.Surfaces.Shell, 0.88)
			else UITheme.Palette.Surfaces.Shell
		bgGrad.Color = ColorSequence.new(topTone, UITheme.Palette.Surfaces.Void)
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
		sGrad.Color = ColorSequence.new(accent, accent:Lerp(UITheme.Palette.Surfaces.Panel, 0.58))
		sGrad.Parent = stroke
	end

	if not opts or opts.EnableHoverSnap ~= false then
		AnimeTheme.AttachCardHoverSnap(f, stroke)
	end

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
	-- Edit-Mode UI preview runs without a LocalPlayer; treat it as standing at the altar.
	if not lp then
		return false
	end
	local char = lp and lp.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if not hrp then
		return true
	end
	return (hrp.Position - GameConfig.Lobby.BannerAltarPosition).Magnitude > 48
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
	ColorSequenceKeypoint.new(0.0, UITheme.Palette.Surfaces.Inset),
	ColorSequenceKeypoint.new(0.5, UITheme.Palette.Accents.Magenta.Dark),
	ColorSequenceKeypoint.new(1.0, UITheme.Palette.Accents.Red.Dark),
})

local SECRET_VAULT_PALETTE = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, UITheme.Palette.Surfaces.Divider),
	ColorSequenceKeypoint.new(0.5, UITheme.Palette.Accents.Magenta.Dark),
	ColorSequenceKeypoint.new(1.0, UITheme.Palette.Accents.Red.Dark),
})

local function resolveStationTheme(station: StationType): StationThemeSpec
	if station == "Banner" then
		return BANNER_THEMES[selectedBannerTab] or BANNER_THEMES.Global
	elseif station == "Craft" and selectedCraftMode == "Secret" then
		return {
			PaletteKey = SECRET_VAULT_PALETTE,
			FlameTint = UITheme.Palette.Accents.Red.Base,
			Speed = 28,
			GlowColor = UITheme.Palette.Accents.Magenta.Dark,
			AccentLight = UITheme.Palette.Accents.Red.Light,
			AccentDark = UITheme.Palette.Surfaces.Card,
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
	-- Banner content clears the raised M BANNER ribbon (ribbon lifted to y=-32, 58px tall).
	shell.ContentArea.Position = if isBanner then UDim2.fromOffset(14, 30) else UDim2.new(0, 22, 0, 56)
	shell.ContentArea.Size = if isBanner then UDim2.new(1, -28, 1, -44) else UDim2.new(1, -44, 1, -78)
	-- WindowHandle.Header is the HeaderBar frame; RibbonHeader is the ribbon blade inside it.
	local headerBar = shell.WindowHandle.Header
	-- The M BANNER ribbon blade stays visible on every station (it now sits above the tabs);
	-- only the horizontal hairline hides while Banner is open.
	local hairline = if headerBar then headerBar:FindFirstChild("HeaderHairline") else nil
	if hairline and hairline:IsA("GuiObject") then
		hairline.Visible = not isBanner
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
	local seriesInfo = (GameConfig.SeriesInfo :: { [string]: { DisplayName: string, Color: Color3 } })[def.Series]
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
function WorldStationModalsUI.PlaySummonCutscene(unitId: string, rarity: string, potential: string, pullCount: number?)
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
	overlay.BackgroundColor3 = UITheme.Palette.Surfaces.Void
	overlay.BackgroundTransparency = if fastSkip then 0.28 else 0.14
	overlay.Text = ""
	overlay.AutoButtonColor = false
	overlay.ZIndex = 120
	overlay.Parent = popupLayer
	currentCutsceneFrame = overlay :: any
	AnimeTheme.AddRibbon(overlay, "Summon", UDim2.fromOffset(16,66), 214, UITheme.Palette.Accents.Gold.Dark, 125)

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
	if pullCount and pullCount > 1 then
		makeLabel(card, string.format("HIGHLIGHT OF %dX SUMMON", pullCount), UDim2.new(1, -20, 0, 16), UDim2.fromOffset(10, 44), 10, UITheme.Palette.Accents.Cyan.Light, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.4, 125)
	end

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
				for _, item in ipairs((res.Results or {}) :: { {Rarity: string, UnitId: string, Potential: string} }) do
					local ord = RARITY_ORDER[item.Rarity] or 1
					if ord >= bestOrder then
						bestOrder = ord
						bestResult = item
					end
				end
				if bestResult then
					WorldStationModalsUI.PlaySummonCutscene(bestResult.UnitId, bestResult.Rarity, bestResult.Potential, #(res.Results or {}))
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
			vf.ImageColor3 = UITheme.Palette.Surfaces.Panel
			vf.Ambient = UITheme.Palette.Surfaces.InsetDeep
			vf.LightColor = UITheme.Palette.Accents.Magenta.Dark
			vf.LightDirection = Vector3.new(-0.3, -0.35, 0.85)
		else
			vf.Ambient = UITheme.Palette.Accents.Silver.Dark:Lerp(accent, 0.14)
			vf.LightColor = UITheme.Palette.Accents.Silver.Base
			vf.LightDirection = Vector3.new(-0.35, -0.45, 0.85)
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
	local nameColor = if isSecret then UITheme.Palette.Text.Primary else Color3.new(1, 1, 1)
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
		nGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), UITheme.Palette.Accents.Silver.Light)
		nGrad.Parent = nameLbl
	end

	local rarDisplay = if isSecret then "SECRET" else string.upper(tostring(slot.Rarity))
	local dropPct = RARITY_DROP_PCT[tostring(slot.Rarity)]
	local captionText = if isSecret
		then "SECRET • BOSS"
		elseif dropPct then string.format("%s • %.1f%%", rarDisplay, dropPct)
		else rarDisplay
	local rarColor = if isSecret
		then UITheme.Palette.Accents.Magenta.Base
		elseif isRainbow then Color3.new(1, 1, 1)
		else rVis.TextColor
	local rarLbl = makeLabel(
		textOverlay,
		captionText,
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
			else ColorSequence.new(UITheme.Palette.Accents.Gold.Base, UITheme.Palette.Accents.Gold.Dark)
		cg.Rotation = 90
		cg.Parent = crown
		local cs = Instance.new("UIStroke")
		cs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		cs.Color = if selectedBannerTab == "Selection" then UITheme.Palette.Accents.Silver.Light else UITheme.Palette.Accents.Gold.Light
		cs.Thickness = 1.4
		cs.Parent = crown
		makeLabel(
			crown,
			if selectedBannerTab == "Selection" then "RATE-UP MYTHIC" else "BEST PULL",
			UDim2.fromScale(1, 1),
			UDim2.new(),
			11,
			if selectedBannerTab == "Selection" then Color3.new(1, 1, 1) else UITheme.Palette.Surfaces.InsetDeep,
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
			BgTop = UITheme.Palette.Accents.Blue.Dark,
			BgBottom = UITheme.Palette.Surfaces.ShellTop,
		},
		{
			Id = "Selection",
			Label = "Selection",
			SubTag = "Mythic + Secret Rate-Up!",
			Badge = "RATE-UP",
			ArtKey = "Summon_TabSelection",
			BgTop = UITheme.Palette.Accents.Magenta.Dark,
			BgBottom = UITheme.Palette.Surfaces.Panel,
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
		scrim.BackgroundColor3 = UITheme.Palette.Surfaces.Void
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

		if isActive then
			LivingUIMotion.AttachSpecularSheen(face, 3.6, 0.28)
		end

		local stroke = Instance.new("UIStroke")
		stroke.Name = "TabStroke"
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Thickness = if isActive then 2.3 else 1.4
		stroke.Transparency = if isActive then 0.02 else 0.28
		stroke.Color = if isActive then Color3.new(1, 1, 1) else UITheme.Palette.Surfaces.Edge
		stroke.Parent = face
		if isActive then
			local pal = (LivingUIMotion.Palettes :: any)[themeSpec.PaletteKey]
			if typeof(pal) == "ColorSequence" then
				LivingUIMotion.AttachRotatingGradient(stroke, pal, themeSpec.Speed, 0)
			else
				stroke.Color = themeSpec.GlowColor
			end
		end

		-- Clean inside-tab crystal icon (never clipped over modal top edge)
		AnimeIcons.CreateImage(face, "Summon_GemCrystal", {
			Name = "TabCrystalCrest",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 14, 0.5, 0),
			Size = UDim2.fromOffset(22, 22),
			ImageTransparency = if isActive then 0 else 0.35,
			ShowPlaceholderTag = false,
			DropShadow = false,
			ZIndex = face.ZIndex + 6,
		})

		-- Clean inside top-right mini tag badge on tab
		local tagPill = Instance.new("Frame")
		tagPill.Name = "TabTagBadge"
		tagPill.AnchorPoint = Vector2.new(1, 0.5)
		tagPill.Position = UDim2.new(1, -10, 0.5, 0)
		tagPill.Size = UDim2.fromOffset(58, 18)
		tagPill.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
		tagPill.BackgroundTransparency = 0.2
		tagPill.BorderSizePixel = 0
		tagPill.ZIndex = face.ZIndex + 6
		tagPill.Parent = face
		AnimeTheme.AddCorner(tagPill, UDim.new(0, 6))
		AnimeTheme.AddGlassStroke(tagPill, if isActive then themeSpec.GlowColor else UITheme.Palette.Surfaces.Edge, 1.0, 0.35)
		makeLabel(
			tagPill,
			tDef.Badge,
			UDim2.fromScale(1, 1),
			UDim2.new(),
			9,
			if isActive then themeSpec.AccentLight else AnimeTheme.Colors.TextSoft,
			Enum.TextXAlignment.Center,
			Enum.Font.BuilderSansExtraBold,
			0,
			face.ZIndex + 7
		)

		local lbl = makeLabel(
			face,
			tDef.Label,
			UDim2.new(1, -118, 0, 22),
			UDim2.new(0, 44, 0, 6),
			15,
			if isActive then UITheme.Palette.Text.Primary else AnimeTheme.Colors.TextSecondary,
			Enum.TextXAlignment.Left,
			Enum.Font.BuilderSansExtraBold,
			0,
			face.ZIndex + 5
		)

		makeLabel(
			face,
			tDef.SubTag,
			UDim2.new(1, -118, 0, 15),
			UDim2.new(0, 44, 1, -20),
			11,
			if isActive then themeSpec.AccentLight else AnimeTheme.Colors.TextSoft,
			Enum.TextXAlignment.Left,
			Enum.Font.BuilderSansBold,
			0,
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
	hero.BackgroundColor3 = AnimeTheme.Colors.Ink
	hero.BackgroundTransparency = 0.02
	hero.BorderSizePixel = 0
	hero.ClipsDescendants = true
	hero.ZIndex = 54
	hero.Parent = container
	AnimeTheme.AddCorner(hero, UDim.new(0, 14))

	local heroBg = Instance.new("UIGradient")
	heroBg.Rotation = 90
	heroBg.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, themeSpec.AccentDark:Lerp(UITheme.Palette.Surfaces.Panel, 0.62)),
		ColorSequenceKeypoint.new(0.55, UITheme.Palette.Surfaces.Inset),
		ColorSequenceKeypoint.new(1, UITheme.Palette.Surfaces.Void),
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
	stageScrim.BackgroundColor3 = UITheme.Palette.Surfaces.Void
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

	-- Same header furniture as the forge bar: accent rule between crest and text column,
	-- plus a hairline that closes the header off from the hero stage below.
	AnimeTheme.AddHeaderAccent(hdr, themeSpec.AccentLight, {
		Height = 36,
		Offset = 4,
		X = 40,
		ZIndex = 66,
		Hairline = true,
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
		if isSelection then UITheme.Palette.Accents.Magenta.Light else UITheme.Palette.Accents.Red.Light,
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
		AnimeTheme.Colors.TextSecondary,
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
	rotTrack.BackgroundColor3 = UITheme.Palette.Surfaces.InsetDeep
	rotTrack.BackgroundTransparency = 0.08
	rotTrack.BorderSizePixel = 0
	rotTrack.ClipsDescendants = true
	rotTrack.ZIndex = 66
	rotTrack.Parent = timerWrap
	AnimeTheme.AddCorner(rotTrack, UDim.new(0.5, 0))
	local rotStroke = AnimeTheme.AddGlassStroke(rotTrack, Color3.new(1, 1, 1), 1.4, 0.18)
	LivingUIMotion.AttachChromaSweep(rotStroke, LivingUIMotion.Palettes.IridescentChroma, 0.72, 0, 12)

	local rotRatio = math.clamp(remSec / 3600, 0.04, 1)
	local rotFill = Instance.new("Frame")
	rotFill.Name = "RotationProgressFill"
	rotFill.Size = UDim2.fromScale(rotRatio, 1)
	rotFill.BackgroundColor3 = Color3.new(1, 1, 1)
	rotFill.BorderSizePixel = 0
	rotFill.ZIndex = 67
	rotFill.Parent = rotTrack
	AnimeTheme.AddCorner(rotFill, UDim.new(0.5, 0))
	LivingUIMotion.AttachChromaSweep(rotFill, LivingUIMotion.Palettes.IridescentChroma, 0.90, 0.2, 0)
	bannerTimerFill = rotFill

	-- FULL-WIDTH 3D HERO STAGE (docked above frosted Pity + Gem Footer)
	local stage = Instance.new("Frame")
	stage.Name = "HeroStage3D"
	stage.Position = UDim2.fromOffset(4, 52)
	stage.Size = UDim2.new(1, -8, 1, -104)
	stage.BackgroundTransparency = 1
	stage.ClipsDescendants = false
	stage.ZIndex = 56
	stage.Parent = hero

	if not featured then
		makeLabel(stage, "Syncing current hour rotation...", UDim2.fromScale(1, 1), UDim2.new(), 16, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4, 58)
		return
	end

	local sortedAll = pickTopFeatured(featured)
	local brolyDef = GameConfig.Units.Saitama

	if isSelection then
		local stageEntries: { { Slot: any, X: number, W: number, H: number, Center: boolean, Phase: number, Secret: boolean } } = {}
		local sukunaDef = GameConfig.Units.Sukuna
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
		TopHue = UITheme.Palette.Accents.Bronze.Base,
		BottomHue = UITheme.Palette.Surfaces.Panel,
		NeonColor = UITheme.Palette.Accents.Gold.Base,
		FallbackRobux = 199,
		TooltipDesc = "Instantly grants 50,000 TowerCoin and 500 Gems to summon heroes right away.",
	},
	{
		Key = "DP_LuckPotion30m",
		Title = "2x Luck (30m)",
		Subtitle = "+100% Luck",
		BadgeText = "+100%",
		ArtKey = "Item_LuckPotion_30m",
		TopHue = UITheme.Palette.Accents.Green.Dark,
		BottomHue = UITheme.Palette.Surfaces.Panel,
		NeonColor = AnimeTheme.Colors.TextGreen,
		FallbackRobux = 99,
		TooltipDesc = "Grants +100% Summon & Drop Luck for 30 minutes. Stacks with Server Boosts.",
	},
	{
		Key = "DP_ServerBuff15m",
		Title = "Server Boost",
		Subtitle = "+50% Luck & DMG",
		BadgeText = "+50%",
		ArtKey = "Profile_GlobalDmg",
		TopHue = UITheme.Palette.Accents.Purple.Base,
		BottomHue = UITheme.Palette.Surfaces.Divider,
		NeonColor = AnimeTheme.Colors.AccentViolet,
		FallbackRobux = 299,
		TooltipDesc = "Activates +50% Luck and +50% Damage for EVERY player in your server for 15 minutes.",
	},
	{
		Key = "DP_ShopMythicUnit",
		Title = "Mythic Goku",
		Subtitle = "Special Unit",
		BadgeText = "MYTHIC",
		ArtKey = "Units",
		TopHue = UITheme.Palette.Accents.Magenta.Dark,
		BottomHue = UITheme.Palette.Surfaces.Panel,
		NeonColor = UITheme.Palette.Accents.Magenta.Base,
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
		TopHue = UITheme.Palette.Accents.Cyan.Dark,
		BottomHue = UITheme.Palette.Surfaces.CardHover,
		NeonColor = AnimeTheme.Colors.TextCyan,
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
		TopHue = UITheme.Palette.Accents.Red.Base,
		BottomHue = UITheme.Palette.Surfaces.Panel,
		NeonColor = UITheme.Palette.Accents.Bronze.Base,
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

	-- Header centered cleanly left of top-right modal [X] button
	local hdrBox = Instance.new("Frame")
	hdrBox.Name = "GemsAndBoostsHeader"
	hdrBox.Position = UDim2.fromOffset(4, 2)
	hdrBox.Size = UDim2.new(1, -52, 0, 32)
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
	gridWrap.Position = UDim2.fromOffset(4, 40)
	gridWrap.Size = UDim2.new(1, -10, 1, -42)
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
		face.BackgroundColor3 = UITheme.Palette.Surfaces.Card
		face.BackgroundTransparency = 0.20
		face.BorderSizePixel = 0
		face.ClipsDescendants = true
		face.ZIndex = 58
		face.Parent = card
		AnimeTheme.AddCorner(face, UDim.new(0, 10))

		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.LineJoinMode = Enum.LineJoinMode.Round
		stroke.Color = if isOwned then UITheme.Palette.Accents.Green.Base else UITheme.StrokePresets.Hairline.Color
		stroke.Thickness = 1.0
		stroke.Transparency = if isOwned then 0.35 else 0.45
		stroke.Parent = face
		AnimeTheme.AttachCardHoverSnap(card, stroke)
		AnimeTheme.AttachInteractiveButton(card, {
			Stroke = stroke,
			HoverScale = 1.02,
			PressScale = 0.97,
			EnableGlowSweep = false,
			SnapWhiteHover = false,
			PlaySFXOnClick = false,
		})

		-- Clean inside top-right corner value pill (never protruding over border)
		local badge = Instance.new("Frame")
		badge.Name = "CornerBadge"
		badge.AnchorPoint = Vector2.new(1, 0)
		badge.Position = UDim2.new(1, -6, 0, 6)
		badge.Size = UDim2.fromOffset(48, 16)
		badge.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
		badge.BackgroundTransparency = 0.15
		badge.BorderSizePixel = 0
		badge.ZIndex = 64
		badge.Parent = face
		AnimeTheme.AddCorner(badge, UDim.new(0, 5))
		AnimeTheme.AddGlassStroke(badge, UITheme.Palette.Surfaces.Edge, 1.0, 0.45)
		makeLabel(
			badge,
			spec.BadgeText,
			UDim2.fromScale(1, 1),
			UDim2.new(),
			9,
			UITheme.Palette.Text.Secondary,
			Enum.TextXAlignment.Center,
			Enum.Font.BuilderSansExtraBold,
			0,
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
		pricePill.BackgroundColor3 = if isOwned then UITheme.Palette.Surfaces.Shell else UITheme.Palette.Surfaces.Void
		pricePill.BackgroundTransparency = 0.06
		pricePill.BorderSizePixel = 0
		pricePill.ClipsDescendants = true
		pricePill.ZIndex = 61
		pricePill.Parent = face
		AnimeTheme.AddCorner(pricePill, UDim.new(0, 8))
		AnimeTheme.AddGlassStroke(pricePill, if isOwned then AnimeTheme.Colors.TextGreen else spec.NeonColor, 1.3, 0.22)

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
			makeLabel(pricePill, "OWNED", UDim2.fromScale(1, 1), UDim2.new(), 11, AnimeTheme.Colors.TextGreen, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.6, 62)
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
				SubtitleColor = if isOwned then AnimeTheme.Colors.TextGreen else spec.NeonColor,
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
	veil.BackgroundColor3 = UITheme.Palette.Surfaces.Void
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
		AnimeTheme.Colors.Ink,
		themeSpec.GlowColor,
		{ ZIndex = 76, RotatingPalette = if type(themeSpec.PaletteKey) == "string" then themeSpec.PaletteKey else nil, EnableHoverSnap = false }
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
			local chip = makeCardFrame(oddsRow, "Odds_" .. rar, UDim2.new(colW, -4, 1, 0), UDim2.new((i - 1) * colW, 2, 0, 0), AnimeTheme.Colors.InkRaised, rVis.Stroke, { IsRainbow = rVis.IsRainbow, PhaseDeg = i * 40, ZIndex = 78 })
			makeLabel(chip, string.upper(string.sub(rar, 1, 4)), UDim2.new(1, -4, 0, 16), UDim2.fromOffset(2, 4), 10, rVis.TextColor, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.3, 79)
			makeLabel(chip, string.format("%.1f%%", RARITY_DROP_PCT[rar] or 0), UDim2.new(1, -4, 0, 16), UDim2.fromOffset(2, 22), 12, Color3.new(1, 1, 1), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.4, 79)
		end

		local featured: { { UnitId: string, Name: string, Rarity: string } } = if cachedBannerState and type(cachedBannerState.FeaturedUnits) == "table" then table.clone(cachedBannerState.FeaturedUnits) else {}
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
		makeLabel(secFooter, "SECRET VAULT (Broly / Kaido / Sukuna) — Earned from Tower Boss Chests & Craft Secret Exchange", UDim2.new(1, -46, 1, 0), UDim2.fromOffset(38, 0), 11, UITheme.Palette.Text.Primary, Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 1.4, 79)
	else
		-- SETTINGS OVERLAY: Skip Summon Animation + Auto-Sell Rarity Filters + Remote Pass Status
		local skipRow = makeCardFrame(panel, "SkipAnimRow", UDim2.new(1, -32, 0, 60), UDim2.fromOffset(16, 52), AnimeTheme.Colors.InkRaised, themeSpec.GlowColor, { ZIndex = 77 })
		makeLabel(skipRow, "Skip Summon Animation", UDim2.new(0.68, -16, 0, 22), UDim2.fromOffset(14, 10), 15, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.6, 78)
		makeLabel(skipRow, "Instant 0.8s quick reveal instead of full 3.5s showcase.", UDim2.new(0.68, -16, 0, 16), UDim2.fromOffset(14, 34), 11, AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.1, 78)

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

		local autoCard = makeCardFrame(panel, "SettingsAutoSellCard", UDim2.new(1, -32, 0, 146), UDim2.fromOffset(16, 124), AnimeTheme.Colors.InkRaised, AnimeTheme.Colors.Divider, { ZIndex = 77 })
		makeLabel(autoCard, "Auto-Sell Rarity Filters", UDim2.new(1, -24, 0, 22), UDim2.fromOffset(14, 10), 14, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.5, 78)
		makeLabel(autoCard, "Automatically converts checked rarities into coins/shards on roll.", UDim2.new(1, -24, 0, 16), UDim2.fromOffset(14, 34), 11, AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.1, 78)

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
					safeInvoke(Remotes.FunctionNames.SetAutoGachaConfig, { AutoDeleteRarities = nextMap })
				end,
			})
		end

		local hasRemote = profile ~= nil and profile.OwnedGamepasses ~= nil and profile.OwnedGamepasses.GP_RemoteEggAndMulti == true
		local remoteCard = makeCardFrame(panel, "RemoteStatusRow", UDim2.new(1, -32, 0, 58), UDim2.fromOffset(16, 282), AnimeTheme.Colors.InkRaised, if hasRemote then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.AccentCyan, { ZIndex = 77 })
		AnimeIcons.CreateImage(remoteCard, "Store_RemoteSummon", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(32, 32), Tint = Color3.new(1, 1, 1), ZIndex = 78 })
		makeLabel(remoteCard, "Remote Summon & Multi-Roll Pass", UDim2.new(1, -170, 0, 20), UDim2.fromOffset(54, 10), 13, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.4, 78)
		makeLabel(remoteCard, if hasRemote then "UNLOCKED — Summon anywhere & 10x speed active" else "Locked — Walk up to Lobby Banner or buy Pass in Gems & Boosts", UDim2.new(1, -64, 0, 16), UDim2.fromOffset(54, 32), 10, if hasRemote then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.1, 78)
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

	-- STAGE BOTTOM FROSTED FOOTER BAR: Pity Bars + Embedded Gem Pill (clean separation from Hero Captions)
	local stageFooter = Instance.new("Frame")
	stageFooter.Name = "StageBottomPityAndGems"
	stageFooter.AnchorPoint = Vector2.new(0, 1)
	stageFooter.Position = UDim2.new(0, 4, 1, -(BANNER_BOTTOM_HEIGHT + 10))
	stageFooter.Size = UDim2.new(0.65, -16, 0, 42)
	stageFooter.BackgroundColor3 = UITheme.Palette.Surfaces.InsetDeep
	stageFooter.BackgroundTransparency = 0.16
	stageFooter.BorderSizePixel = 0
	stageFooter.ZIndex = 68
	stageFooter.Parent = layer
	AnimeTheme.AddCorner(stageFooter, UDim.new(0, 10))
	AnimeTheme.AddGlassStroke(stageFooter, themeSpec.GlowColor, 1.1, 0.55)

	local pityRow = Instance.new("Frame")
	pityRow.Name = "PityBarsRow"
	pityRow.Position = UDim2.fromOffset(10, 5)
	pityRow.Size = UDim2.new(0.73, -16, 1, -10)
	pityRow.BackgroundTransparency = 1
	pityRow.ZIndex = 68
	pityRow.Parent = stageFooter

	local function makePityBar(xScale: number, xOff: number, label: string, cur: number, maxV: number, cStart: Color3, cEnd: Color3)
		local wrap = Instance.new("Frame")
		wrap.Position = UDim2.new(xScale, xOff, 0, 0)
		wrap.Size = UDim2.new(0.5, -10, 1, 0)
		wrap.BackgroundTransparency = 1
		wrap.ZIndex = 68
		wrap.Parent = pityRow

		makeLabel(wrap, label, UDim2.new(0.62, 0, 0, 16), UDim2.fromOffset(0, 0), 11, cStart, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.8, 69)
		makeLabel(wrap, string.format("%d / %d", cur, maxV), UDim2.new(0.38, 0, 0, 16), UDim2.fromScale(0.62, 0), 11, Color3.new(1, 1, 1), Enum.TextXAlignment.Right, Enum.Font.BuilderSansExtraBold, 1.8, 69)

		local track = Instance.new("Frame")
		track.Position = UDim2.fromOffset(0, 19)
		track.Size = UDim2.new(1, 0, 0, 8)
		track.BackgroundColor3 = UITheme.Palette.Surfaces.Void
		track.BackgroundTransparency = 0.08
		track.BorderSizePixel = 0
		track.ClipsDescendants = true
		track.ZIndex = 69
		track.Parent = wrap
		AnimeTheme.AddCorner(track, UDim.new(0.5, 0))
		AnimeTheme.AddGlassStroke(track, UITheme.Palette.Surfaces.Divider, 1.1, 0.15)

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
	makePityBar(0, 0, "Legendary", legPity, legMax, AnimeTheme.Colors.AccentGold, UITheme.Palette.Accents.Gold.Dark)
	makePityBar(0.5, 10, "Mythical", mythPity, mythMax, AnimeTheme.Colors.Rarity.Mythical.Main, UITheme.Palette.Accents.Red.Dark)

	local gemPill = Instance.new("Frame")
	gemPill.Name = "GemBalancePill"
	gemPill.AnchorPoint = Vector2.new(1, 0.5)
	gemPill.Position = UDim2.new(1, -8, 0.5, 0)
	gemPill.Size = UDim2.new(0.26, -6, 0, 28)
	gemPill.BackgroundColor3 = UITheme.Palette.Surfaces.Void
	gemPill.BackgroundTransparency = 0.06
	gemPill.BorderSizePixel = 0
	gemPill.ClipsDescendants = false
	gemPill.ZIndex = 69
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

		local isHeroPull = (rollCount == 10)
		local activeRim = if not canAfford
			then UITheme.Palette.Surfaces.Edge
			elseif isHeroPull then UITheme.Palette.Accents.Gold.Base
			else rimCol

		-- Clean frosted glass button face (zero Vista gloss, zero cartoon black text stroke)
		local face = Instance.new("Frame")
		face.Name = "Face"
		face.Size = UDim2.fromScale(1, 1)
		face.BackgroundColor3 = if not canAfford
			then UITheme.Palette.Surfaces.Inset
			elseif isHeroPull then UITheme.Palette.Accents.Gold.Base
			else UITheme.Palette.Surfaces.Card
		face.BackgroundTransparency = if not canAfford then 0.35 elseif isHeroPull then 0.04 else 0.16
		face.BorderSizePixel = 0
		face.ClipsDescendants = true
		face.ZIndex = 60
		face.Parent = btn
		AnimeTheme.AddCorner(face, UDim.new(0, 10))

		if isHeroPull and canAfford then
			local heroGrad = Instance.new("UIGradient")
			heroGrad.Rotation = 90
			heroGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.00, UITheme.Palette.Accents.Gold.Light),
				ColorSequenceKeypoint.new(1.00, UITheme.Palette.Accents.Gold.Base),
			})
			heroGrad.Parent = face
		end

		local rimStroke = Instance.new("UIStroke")
		rimStroke.Name = "BtnContour"
		rimStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		rimStroke.LineJoinMode = Enum.LineJoinMode.Round
		rimStroke.Color = activeRim
		rimStroke.Thickness = if isHeroPull then 1.2 else 1.0
		rimStroke.Transparency = if not canAfford then 0.65 elseif isHeroPull then 0.15 else 0.40
		rimStroke.Parent = face

		-- Upright crisp label ("Summon 1x / 3x / 10x")
		local lblColor = if not canAfford
			then UITheme.Palette.Text.Muted
			elseif isHeroPull then UITheme.Palette.Text.OnAccent
			else UITheme.Palette.Text.Primary
		local lbl = makeLabel(
			face,
			string.format("Summon\194\160%dx", rollCount),
			UDim2.new(0.54, -4, 1, 0),
			UDim2.fromOffset(10, 0),
			13,
			lblColor,
			Enum.TextXAlignment.Left,
			Enum.Font.BuilderSansExtraBold,
			0,
			64
		)
		AnimeTheme.ApplyTextConstraint(lbl, 9, 13)

		-- Clean embedded dark cost pill on right side
		local costWrap = Instance.new("Frame")
		costWrap.Name = "EmbeddedCostPill"
		costWrap.AnchorPoint = Vector2.new(1, 0.5)
		costWrap.Position = UDim2.new(1, -6, 0.5, 0)
		costWrap.Size = UDim2.new(0.42, -4, 0, 26)
		costWrap.BackgroundColor3 = UITheme.Palette.Surfaces.InsetDeep
		costWrap.BackgroundTransparency = 0.12
		costWrap.BorderSizePixel = 0
		costWrap.ZIndex = 64
		costWrap.Parent = face
		AnimeTheme.AddCorner(costWrap, UDim.new(0, 7))
		AnimeTheme.AddGlassStroke(costWrap, UITheme.Palette.Surfaces.Edge, 1.0, 0.45)

		makeLabel(
			costWrap,
			tostring(cost),
			UDim2.new(1, -22, 1, 0),
			UDim2.fromOffset(4, 0),
			12,
			if canAfford then UITheme.Palette.Text.Primary else AnimeTheme.Colors.TextRed,
			Enum.TextXAlignment.Center,
			Enum.Font.BuilderSansExtraBold,
			0,
			65
		)
		AnimeIcons.CreateImage(costWrap, "Summon_GemCrystal", {
			Name = "CostGemIcon",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -3, 0.5, 0),
			Size = UDim2.fromOffset(16, 16),
			DropShadow = false,
			ShowPlaceholderTag = false,
			ZIndex = 65,
		})

		AnimeTheme.AttachInteractiveButton(btn, {
			Stroke = rimStroke,
			HoverScale = 1.02,
			PressScale = 0.96,
			EnableGlowSweep = false,
			SnapWhiteHover = false,
			PlaySFXOnClick = true,
		})

		if canAfford and not isHeroPull then
			btn.MouseEnter:Connect(function()
				face.BackgroundColor3 = UITheme.Palette.Surfaces.CardHover
			end)
			btn.MouseLeave:Connect(function()
				face.BackgroundColor3 = UITheme.Palette.Surfaces.Card
			end)
		end

		btn.Activated:Connect(function()
			AnimeTheme.EmitSparkBurst(btn, activeRim)
			executeBannerRoll(rollCount)
		end)
	end

	if isSelection then
		createDecoratedSummonBtn(
			1, cost1, 0.000, 0.220,
			UITheme.Palette.Accents.Magenta.Dark, UITheme.Palette.Accents.Magenta.Base, UITheme.Palette.Accents.Magenta.Light,
			UITheme.Palette.Accents.Magenta.Base, false
		)
		createDecoratedSummonBtn(
			3, cost3, 0.220, 0.220,
			UITheme.Palette.Accents.Purple.Dark, UITheme.Palette.Accents.Purple.Base, UITheme.Palette.Accents.Magenta.Light,
			UITheme.Palette.Accents.Purple.Base, false
		)
		createDecoratedSummonBtn(
			10, cost10, 0.440, 0.245,
			UITheme.Palette.Accents.Magenta.Dark, UITheme.Palette.Accents.Magenta.Base, UITheme.Palette.Accents.Gold.Base,
			UITheme.Palette.Accents.Magenta.Light, true
		)
	else
		createDecoratedSummonBtn(
			1, cost1, 0.000, 0.220,
			UITheme.Palette.Accents.Blue.Dark, UITheme.Palette.Accents.Blue.Base, UITheme.Palette.Accents.Cyan.Base,
			AnimeTheme.Colors.TextCyan, false
		)
		createDecoratedSummonBtn(
			3, cost3, 0.220, 0.220,
			UITheme.Palette.Accents.Purple.Dark, UITheme.Palette.Accents.Purple.Base, UITheme.Palette.Accents.Purple.Light,
			AnimeTheme.Colors.AccentViolet, false
		)
		createDecoratedSummonBtn(
			10, cost10, 0.440, 0.245,
			UITheme.Palette.Accents.Bronze.Dark, UITheme.Palette.Accents.Bronze.Base, UITheme.Palette.Accents.Bronze.Light,
			UITheme.Palette.Accents.Gold.Base, true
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

	-- Clean frosted glass utility buttons (Skip / Rates / Settings — zero Vista gloss or italic)
	local function createBottomUtilityBtn(name: string, posX: number, wScale: number, wOff: number, isActive: boolean, activeTop: Color3, _activeBot: Color3): (TextButton, Frame)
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
		face.BackgroundColor3 = if isActive then activeTop else UITheme.Palette.Surfaces.Card
		face.BackgroundTransparency = if isActive then 0.14 else 0.18
		face.BorderSizePixel = 0
		face.ClipsDescendants = true
		face.ZIndex = 60
		face.Parent = uBtn
		AnimeTheme.AddCorner(face, UDim.new(0, 10))

		local contour = Instance.new("UIStroke")
		contour.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		contour.LineJoinMode = Enum.LineJoinMode.Round
		contour.Color = if isActive then activeTop else UITheme.StrokePresets.Hairline.Color
		contour.Thickness = 1.0
		contour.Transparency = if isActive then 0.18 else 0.42
		contour.Parent = face

		AnimeTheme.AttachInteractiveButton(uBtn, {
			Stroke = contour,
			HoverScale = 1.02,
			PressScale = 0.96,
			EnableGlowSweep = false,
			SnapWhiteHover = false,
			PlaySFXOnClick = true,
		})
		return uBtn, face
	end

	-- Item 4: Quick Skip Toggle Pill (1-click instant cutscene toggle)
	local skipBtn, skipFace = createBottomUtilityBtn(
		"BannerQuickSkipBtn",
		0.685,
		0.110,
		-5,
		skipSummonAnimation,
		UITheme.Palette.Accents.Green.Dark,
		UITheme.Palette.Accents.Green.Base
	)
	makeLabel(
		skipFace,
		if skipSummonAnimation then "Skip ON" else "Skip",
		UDim2.new(1, -6, 1, 0),
		UDim2.fromOffset(3, 0),
		12,
		if skipSummonAnimation then UITheme.Palette.Text.Primary else UITheme.Palette.Text.Secondary,
		Enum.TextXAlignment.Center,
		Enum.Font.BuilderSansExtraBold,
		0,
		63
	)
	skipBtn.Activated:Connect(function()
		skipSummonAnimation = not skipSummonAnimation
		AnimeTheme.EmitSparkBurst(skipBtn, AnimeTheme.Colors.TextGreen)
		refreshStationContent("Banner", true)
	end)

	-- Item 5: Rates Button
	local ratesActive = bannerOverlayMode == "Rates"
	local ratesBtn, ratesFace = createBottomUtilityBtn(
		"BannerRatesBtn",
		0.795,
		0.115,
		-5,
		ratesActive,
		UITheme.Palette.Accents.Gold.Dark,
		UITheme.Palette.Accents.Gold.Base
	)
	makeLabel(
		ratesFace,
		"Rates",
		UDim2.new(1, -8, 1, 0),
		UDim2.fromOffset(4, 0),
		13,
		UITheme.Palette.Text.Primary,
		Enum.TextXAlignment.Center,
		Enum.Font.BuilderSansExtraBold,
		0,
		63
	)
	ratesBtn.Activated:Connect(function()
		AnimeTheme.EmitSparkBurst(ratesBtn, AnimeTheme.Colors.AccentGold)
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
		UITheme.Palette.Accents.Cyan.Dark,
		AnimeTheme.Colors.TextCyan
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
		countBadge.BackgroundColor3 = UITheme.Palette.Accents.Red.Base
		countBadge.BorderSizePixel = 0
		countBadge.ZIndex = 66
		countBadge.Parent = settingsBtn
		AnimeTheme.AddCorner(countBadge, UDim.new(0.5, 0))
		AnimeTheme.AddGlassStroke(countBadge, UITheme.Palette.Accents.Red.Light, 1.3, 0.1)
		makeLabel(countBadge, tostring(activeAutoSellCount), UDim2.fromScale(1, 1), UDim2.new(), 10, Color3.new(1, 1, 1), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.3, 67)
	end
	settingsBtn.Activated:Connect(function()
		AnimeTheme.EmitSparkBurst(settingsBtn, AnimeTheme.Colors.TextCyan)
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
			SubtitleColor = AnimeTheme.Colors.TextCyan,
			Description = "Toggle Skip Summon Animation, Auto-Sell Rarity filters, and Remote Pass status.",
			IconKey = "Settings",
			AccentColor = AnimeTheme.Colors.TextCyan,
			FooterText = "Click to open Summon Settings",
		}
	end)

	buildBannerSubOverlay(layer, profile, themeSpec)
end

local function buildBannerStation(container: Frame, profile: Types.PlayerProfileData?)
	local featured: { { UnitId: string, Name: string, Rarity: string } }? = if cachedBannerState and type(cachedBannerState.FeaturedUnits) == "table" then cachedBannerState.FeaturedUnits else nil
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
-- SHARED UPGRADE STATION VISUAL HELPERS (SOUL TOWER / EVOLUTION / CRAFT)
-- ============================================================================
local MAT_ART_KEYS: { [string]: string } = {
	CopperOre = "Item_CopperOre",
	IronOre = "Item_IronOre",
	MythrilOre = "Item_MythrilOre",
	CobaltOre = "Item_CobaltOre",
	CelestialOre = "Item_CelestialOre",
	VoidCrystal = "Item_VoidCrystal",
	SaiyanCore = "Item_SaiyanCore",
	HakiCrystal = "Item_HakiCrystal",
	CursedFinger = "Item_CursedFinger",
	IronHammer = "Item_IronHammer",
	MasterHammer = "Item_MasterHammer",
}

local MAT_DISPLAY_NAMES: { [string]: string } = {
	CopperOre = "Copper Ore",
	IronOre = "Iron Ore",
	MythrilOre = "Mythril Ore",
	CobaltOre = "Cobalt Ore",
	CelestialOre = "Celestial Ore",
	VoidCrystal = "Void Crystal",
	SaiyanCore = "Saiyan Core",
	HakiCrystal = "Haki Crystal",
	CursedFinger = "Cursed Finger",
	IronHammer = "Iron Hammer",
	MasterHammer = "Master Hammer",
}

local function resolveMaterialArtKey(matId: string?): string
	if matId and MAT_ART_KEYS[matId] then
		return MAT_ART_KEYS[matId]
	end
	return "Store_MineOre"
end

local function formatMaterialName(matId: string?): string
	if not matId then
		return "Material"
	end
	return MAT_DISPLAY_NAMES[matId] or matId
end

local function makeDiamondDivider(parent: Instance, pos: UDim2, size: UDim2, color: Color3?, zIndex: number?): Frame
	local z = zIndex or 56
	local col = color or AnimeTheme.Colors.SlateEdge
	local wrap = Instance.new("Frame")
	wrap.Name = "DiamondDivider"
	wrap.Position = pos
	wrap.Size = size
	wrap.BackgroundTransparency = 1
	wrap.ZIndex = z
	wrap.Parent = parent

	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, 0.5)
	line.Size = UDim2.new(1, -10, 0, 1)
	line.BackgroundColor3 = col
	line.BackgroundTransparency = 0.25
	line.BorderSizePixel = 0
	line.ZIndex = z
	line.Parent = wrap

	for _, xAnchor in ipairs({ 0, 1 }) do
		local d = Instance.new("Frame")
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.Position = UDim2.new(xAnchor, if xAnchor == 0 then 3 else -3, 0.5, 0)
		d.Size = UDim2.fromOffset(4, 4)
		d.Rotation = 45
		d.BackgroundColor3 = col
		d.BackgroundTransparency = 0.1
		d.BorderSizePixel = 0
		d.ZIndex = z + 1
		d.Parent = wrap
	end
	return wrap
end

local function makeProgressMiniBar(parent: Instance, pos: UDim2, size: UDim2, ratio: number, fillColor: Color3, zIndex: number?): Frame
	local z = zIndex or 57
	local track = Instance.new("Frame")
	track.Name = "MiniProgressTrack"
	track.Position = pos
	track.Size = size
	track.BackgroundColor3 = AnimeTheme.Colors.InkDeep
	track.BorderSizePixel = 0
	track.ZIndex = z
	track.Parent = parent
	AnimeTheme.AddCorner(track, UDim.new(0.5, 0))
	AnimeTheme.AddGlassStroke(track, UITheme.Palette.Surfaces.Divider, 1, 0.25)

	local clamped = math.clamp(ratio, 0, 1)
	if clamped > 0 then
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(math.max(0.05, clamped), 1)
		fill.BackgroundColor3 = fillColor
		fill.BorderSizePixel = 0
		fill.ZIndex = z + 1
		fill.Parent = track
		AnimeTheme.AddCorner(fill, UDim.new(0.5, 0))
	end
	return track
end

local function makeRequirementTile(
	parent: Instance,
	name: string,
	size: UDim2,
	pos: UDim2,
	iconKey: string,
	iconTint: Color3?,
	titleText: string,
	valueText: string,
	isMet: boolean,
	accentCol: Color3,
	z: number
): Frame
	local strokeCol = if isMet then UITheme.Palette.Accents.Green.Base else UITheme.Palette.Accents.Magenta.Dark
	local bgCol = if isMet then UITheme.Palette.Surfaces.Inset else UITheme.Palette.Surfaces.Inset
	local tile = makeCardFrame(parent, name, size, pos, bgCol, strokeCol, { ZIndex = z, EnableHoverSnap = false, SpotlightAlpha = 0.88 })

	AnimeIcons.CreateImage(tile, iconKey, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(22, 22),
		Tint = iconTint,
		DropShadow = false,
		ZIndex = z + 1,
	})

	makeLabel(tile, titleText, UDim2.new(1, -56, 0, 14), UDim2.fromOffset(34, 5), 10, AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 1.1, z + 1)
	makeLabel(tile, valueText, UDim2.new(1, -56, 0, 17), UDim2.fromOffset(34, 19), 12, if isMet then accentCol else UITheme.Palette.Accents.Red.Light, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.4, z + 1)

	local statusPill = Instance.new("Frame")
	statusPill.AnchorPoint = Vector2.new(1, 0.5)
	statusPill.Position = UDim2.new(1, -7, 0.5, 0)
	statusPill.Size = UDim2.fromOffset(18, 18)
	statusPill.BackgroundColor3 = if isMet then UITheme.Palette.Surfaces.Divider else UITheme.Palette.Surfaces.Card
	statusPill.BorderSizePixel = 0
	statusPill.ZIndex = z + 2
	statusPill.Parent = tile
	AnimeTheme.AddCorner(statusPill, UDim.new(0.5, 0))
	AnimeTheme.AddGlassStroke(statusPill, strokeCol, 1.1, 0.1)
	makeLabel(statusPill, if isMet then "✓" else "!", UDim2.fromScale(1, 1), UDim2.new(), 11, if isMet then AnimeTheme.Colors.TextGreen else UITheme.Palette.Accents.Red.Light, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.2, z + 3)

	return tile
end

-- ============================================================================
-- STATION 2: SOUL TOWER (GLOBAL SHARED BASE LEVEL 1 -> 60)
-- ============================================================================
local cachedSoulCrystalAssets: {
	Crystal: Model?,
	Aura: Model?,
	Ring1: Model?,
	Ring2: Model?,
	Shards: Model?,
	RunePlate: BasePart?,
} = {}

local function cloneSanitizedAsset(src: Instance): Instance
	local c = src:Clone()
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("ParticleEmitter") or d:IsA("PointLight") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CastShadow = false
		end
	end
	if c:IsA("BasePart") then
		c.Anchored = true
		c.CanCollide = false
		c.CastShadow = false
	end
	return c
end

local function ensureSoulCrystalCache()
	if cachedSoulCrystalAssets.Crystal then
		return
	end
	local ks = Workspace:FindFirstChild("Upgrade_KineticSpheres", true)
	if ks then
		local crys = ks:FindFirstChild("Upg_Evolve_CoreCrystal")
		local aura = ks:FindFirstChild("Upg_Evolve_CoreAura")
		local r1 = ks:FindFirstChild("Upg_Evolve_AtomRing_1")
		local r2 = ks:FindFirstChild("Upg_Evolve_AtomRing_2")
		local shards = ks:FindFirstChild("Upg_Trait_FloatingShards")
		if crys and crys:IsA("Model") then
			cachedSoulCrystalAssets.Crystal = cloneSanitizedAsset(crys) :: Model
		end
		if aura and aura:IsA("Model") then
			cachedSoulCrystalAssets.Aura = cloneSanitizedAsset(aura) :: Model
		end
		if r1 and r1:IsA("Model") then
			cachedSoulCrystalAssets.Ring1 = cloneSanitizedAsset(r1) :: Model
		end
		if r2 and r2:IsA("Model") then
			cachedSoulCrystalAssets.Ring2 = cloneSanitizedAsset(r2) :: Model
		end
		if shards and shards:IsA("Model") then
			cachedSoulCrystalAssets.Shards = cloneSanitizedAsset(shards) :: Model
		end
	end
	local rot = Workspace:FindFirstChild("Upgrade_Rotunda", true)
	if rot then
		local plate = rot:FindFirstChild("Upgrade_PlazaBase_V1Mesh5", true)
		if plate and plate:IsA("BasePart") then
			cachedSoulCrystalAssets.RunePlate = cloneSanitizedAsset(plate) :: BasePart
		end
	end
end

-- The station shell only toggles Visible when a modal opens/closes, so an instance
-- still being in the tree says nothing about whether the player can see it.
local function isOnScreen(obj: Instance): boolean
	local cur: Instance? = obj
	while cur do
		if cur:IsA("GuiObject") then
			if not cur.Visible then
				return false
			end
		elseif cur:IsA("LayerCollector") and not cur.Enabled then
			return false
		end
		cur = cur.Parent
	end
	return true
end

local function buildSoulCrystalViewport(parent: Instance, isMaxed: boolean, zIndex: number): ViewportFrame
	ensureSoulCrystalCache()

	local vp = Instance.new("ViewportFrame")
	vp.Name = "SoulCrystalViewport"
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Ambient = UITheme.Palette.Accents.Purple.Dark
	vp.LightColor = UITheme.Palette.Accents.Silver.Light
	vp.LightDirection = Vector3.new(-0.55, -0.68, -0.48)
	vp.ZIndex = zIndex
	vp.Parent = parent

	local worldModel = Instance.new("WorldModel")
	worldModel.Parent = vp

	local cam = Instance.new("Camera")
	cam.FieldOfView = 32
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 1.75, 18.6), Vector3.new(0, -0.35, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam

	local coreCol = if isMaxed then UITheme.Palette.Accents.Bronze.Base else UITheme.Palette.Accents.Blue.Base
	local facetCol = if isMaxed then UITheme.Palette.Accents.Gold.Base else AnimeTheme.Colors.AccentCyan
	local innerNeonCol = if isMaxed then UITheme.Palette.Text.Primary else UITheme.Palette.Accents.Cyan.Light
	local auraCol = if isMaxed then UITheme.Palette.Accents.Bronze.Base else AnimeTheme.Colors.TextCyan
	local metalCol = AnimeTheme.Colors.TextDim

	local function makePart(name: string, size: Vector3, color: Color3, mat: Enum.Material, shape: Enum.PartType?, trans: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = mat
		p.Shape = shape or Enum.PartType.Block
		p.Transparency = trans or 0
		p.Anchored = true
		p.CanCollide = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = worldModel
		return p
	end

	-- Stepped dark basalt & metallic pedestal beneath crystal
	local base1 = makePart("Base1", Vector3.new(0.55, 6.2, 6.2), UITheme.Palette.Surfaces.Panel, Enum.Material.Basalt, Enum.PartType.Cylinder)
	base1.CFrame = CFrame.new(0, -3.55, 0) * CFrame.Angles(0, 0, math.rad(90))
	local base2 = makePart("Base2", Vector3.new(0.42, 4.7, 4.7), UITheme.Palette.Surfaces.PanelRaised, Enum.Material.Slate, Enum.PartType.Cylinder)
	base2.CFrame = CFrame.new(0, -3.12, 0) * CFrame.Angles(0, 0, math.rad(90))
	local baseGlow = makePart("BaseGlow", Vector3.new(0.14, 3.85, 3.85), auraCol, Enum.Material.Neon, Enum.PartType.Cylinder, 0.25)
	baseGlow.CFrame = CFrame.new(0, -2.90, 0) * CFrame.Angles(0, 0, math.rad(90))

	if cachedSoulCrystalAssets.RunePlate then
		local plate = cloneSanitizedAsset(cachedSoulCrystalAssets.RunePlate) :: BasePart
		plate.Size = Vector3.new(4.3, 0.14, 4.3)
		plate.Color = metalCol
		plate.Material = Enum.Material.Metal
		plate.CFrame = CFrame.new(0, -2.82, 0)
		plate.Parent = worldModel
	end

	-- Assemble sculpted Blender Soul Crystal + Aura + Dual Atom Rings + Shards (with CornerWedge fallback)
	local crystalModel: Model? = nil
	local auraModel: Model? = nil
	local ring1Model: Model? = nil
	local ring2Model: Model? = nil
	local shardsModel: Model? = nil
	local fallbackParts: { { Part: BasePart, LocalCF: CFrame } }? = nil

	if cachedSoulCrystalAssets.Crystal then
		local cm = cloneSanitizedAsset(cachedSoulCrystalAssets.Crystal) :: Model
		for _, d in ipairs(cm:GetDescendants()) do
			if d:IsA("BasePart") then
				if d.Name == "Upg_Evolve_CoreCrystalMesh" then
					-- Inner crystal heart + base cluster: luminous neon cyan/gold
					d.Material = Enum.Material.Neon
					d.Color = innerNeonCol
					d.Transparency = 0.05
				else
					-- Main faceted crystal spire: rich glassy crystal catching light & shadow across every Blender facet
					d.Material = Enum.Material.Glass
					d.Color = coreCol
					d.Reflectance = 0.45
					d.Transparency = 0.14
				end
			end
		end
		cm.Parent = worldModel
		crystalModel = cm

		if cachedSoulCrystalAssets.Aura then
			local am = cloneSanitizedAsset(cachedSoulCrystalAssets.Aura) :: Model
			for _, d in ipairs(am:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Material = Enum.Material.ForceField
					d.Color = auraCol
					d.Transparency = 0.35
				end
			end
			am.Parent = worldModel
			auraModel = am
		end

		if cachedSoulCrystalAssets.Ring1 then
			local r1 = cloneSanitizedAsset(cachedSoulCrystalAssets.Ring1) :: Model
			for _, d in ipairs(r1:GetDescendants()) do
				if d:IsA("BasePart") then
					if d.Material == Enum.Material.Neon then
						d.Color = auraCol
					else
						d.Color = metalCol
						d.Material = Enum.Material.Metal
					end
				end
			end
			r1.Parent = worldModel
			ring1Model = r1
		end

		if cachedSoulCrystalAssets.Ring2 then
			local r2 = cloneSanitizedAsset(cachedSoulCrystalAssets.Ring2) :: Model
			for _, d in ipairs(r2:GetDescendants()) do
				if d:IsA("BasePart") then
					if d.Material == Enum.Material.Neon then
						d.Color = facetCol
					else
						d.Color = metalCol
						d.Material = Enum.Material.Metal
					end
				end
			end
			r2.Parent = worldModel
			ring2Model = r2
		end

		if cachedSoulCrystalAssets.Shards then
			local sh = cloneSanitizedAsset(cachedSoulCrystalAssets.Shards) :: Model
			for _, d in ipairs(sh:GetDescendants()) do
				if d:IsA("BasePart") then
					if d.Material == Enum.Material.Neon then
						d.Color = innerNeonCol
					else
						d.Material = Enum.Material.Glass
						d.Color = facetCol
						d.Reflectance = 0.4
						d.Transparency = 0.15
					end
				end
			end
			sh.Parent = worldModel
			shardsModel = sh
		end
	else
		-- True 8-CornerWedgePart octagonal bipyramid fallback (converges to a single sharp point top & bottom)
		local fbList: { { Part: BasePart, LocalCF: CFrame } } = {}
		local halfW = 0.62
		local tipH = 2.05
		for q = 0, 3 do
			local yaw = math.rad(q * 90)
			local topCW = Instance.new("CornerWedgePart")
			topCW.Name = "FallbackTop_" .. q
			topCW.Size = Vector3.new(halfW, tipH, halfW)
			topCW.Color = facetCol
			topCW.Material = Enum.Material.Glass
			topCW.Reflectance = 0.4
			topCW.Transparency = 0.18
			topCW.Anchored = true
			topCW.CanCollide = false
			topCW.Parent = worldModel
			table.insert(fbList, { Part = topCW, LocalCF = CFrame.Angles(0, yaw, 0) * CFrame.new(halfW * 0.5, tipH * 0.5, -halfW * 0.5) })

			local botCW = Instance.new("CornerWedgePart")
			botCW.Name = "FallbackBot_" .. q
			botCW.Size = Vector3.new(halfW, tipH * 0.85, halfW)
			botCW.Color = coreCol
			botCW.Material = Enum.Material.Neon
			botCW.Transparency = 0.15
			botCW.Anchored = true
			botCW.CanCollide = false
			botCW.Parent = worldModel
			table.insert(fbList, { Part = botCW, LocalCF = CFrame.Angles(0, yaw, math.rad(180)) * CFrame.new(halfW * 0.5, tipH * 0.425, -halfW * 0.5) })
		end
		fallbackParts = fbList
	end

	local t0 = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		if not vp.Parent or not vp:IsDescendantOf(game) then
			if conn then
				conn:Disconnect()
				conn = nil
			end
			return
		end
		-- This loop is built once and outlives every close, so it used to keep
		-- repositioning the crystal + rings + shards 60x per second while the
		-- station was hidden. Suspending on real visibility removes that work.
		if not isOnScreen(vp) then
			return
		end
		local elapsed = os.clock() - t0
		local bobY = 0.65 + math.sin(elapsed * 1.8) * 0.22
		local spin = elapsed * 0.55

		if crystalModel then
			crystalModel:PivotTo(CFrame.new(0, bobY - 0.35, 0) * CFrame.Angles(0, spin, 0))
		end
		if auraModel then
			auraModel:PivotTo(CFrame.new(0, bobY + 0.15, 0) * CFrame.Angles(0, spin, 0))
		end
		if ring1Model then
			ring1Model:PivotTo(CFrame.new(0, bobY + 0.15, 0) * CFrame.Angles(math.rad(14), spin * 1.15, math.rad(-10)))
		end
		if ring2Model then
			ring2Model:PivotTo(CFrame.new(0, bobY + 0.15, 0) * CFrame.Angles(math.rad(-16), -spin * 0.9, math.rad(12)))
		end
		if shardsModel then
			shardsModel:PivotTo(CFrame.new(0, bobY + 0.35, 0) * CFrame.Angles(0, -spin * 0.45, 0))
		end
		if fallbackParts then
			local rootCF = CFrame.new(0, bobY, 0) * CFrame.Angles(0, spin, 0)
			for _, item in ipairs(fallbackParts) do
				item.Part.CFrame = rootCF * item.LocalCF
			end
		end
	end)

	vp.Destroying:Connect(function()
		if conn then
			conn:Disconnect()
			conn = nil
		end
	end)

	return vp
end

local function buildSoulTowerStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local curLv = if profile then math.max(1, math.floor(profile.SoulTowerLevel or 1)) else 1
	local maxLv = GameConfig.ServerLimits.MaxSoulTowerLevel or 60
	local nextLv = math.min(maxLv, curLv + 1)
	local isMaxed = curLv >= maxLv
	local coinHave = if profile and profile.Currencies then math.floor(profile.Currencies.TowerCoin or 0) else 0
	local cyan = AnimeTheme.Colors.TextCyan
	local gold = UITheme.Colors.TextGold
	local green = AnimeTheme.Colors.TextGreen
	local stageAccent = if isMaxed then gold else cyan

	-- LEFT PANE (56%): 3D Animated Soul Crystal Sanctuary (Visual, Minimal Text)
	local stageCard = makeCardFrame(
		container,
		"SoulSanctuaryStage",
		UDim2.new(0.56, -5, 1, 0),
		UDim2.fromOffset(0, 0),
		UITheme.Palette.Surfaces.Inset,
		stageAccent,
		{ EnableHoverSnap = false, ZIndex = 54, SpotlightAlpha = 0.84 }
	)

	-- Soft floor/core arcane rings & subtle bokeh behind 3D Viewport
	for rIdx, ringSpec in ipairs({ { Size = 210, Trans = 0.68 }, { Size = 295, Trans = 0.82 } }) do
		local ring = Instance.new("Frame")
		ring.Name = "SanctuaryHalo_" .. rIdx
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.48)
		ring.Size = UDim2.fromOffset(ringSpec.Size, ringSpec.Size)
		ring.BackgroundTransparency = 1
		ring.BorderSizePixel = 0
		ring.ZIndex = 54
		ring.Parent = stageCard
		AnimeTheme.AddCorner(ring, UDim.new(0.5, 0))
		AnimeTheme.AddGlassStroke(ring, stageAccent, 1.5, ringSpec.Trans)
	end
	LivingUIMotion.AttachAmbientBokeh(stageCard, stageAccent, 7)
	buildSoulCrystalViewport(stageCard, isMaxed, 56)

	-- Minimal Corner Badges inside Stage
	local syncTag = makeCardFrame(stageCard, "GlobalSyncBadge", UDim2.fromOffset(146, 26), UDim2.fromOffset(12, 12), UITheme.Palette.Surfaces.Panel, stageAccent, { EnableHoverSnap = false, ZIndex = 58 })
	AnimeIcons.CreateImage(syncTag, "Summon_GemCrystal", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0), Size = UDim2.fromOffset(15, 15), DropShadow = false, ZIndex = 59 })
	makeLabel(syncTag, "ALL UNITS SYNC", UDim2.new(1, -28, 1, 0), UDim2.fromOffset(24, 0), 10, UITheme.Palette.Accents.Silver.Light, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.2, 59)

	local lvBadge = makeCardFrame(stageCard, "StageLevelBadge", UDim2.fromOffset(102, 26), UDim2.new(1, -114, 0, 12), UITheme.Palette.Surfaces.Panel, stageAccent, { EnableHoverSnap = false, ZIndex = 58 })
	makeLabel(lvBadge, string.format("LV. %d / %d", curLv, maxLv), UDim2.fromScale(1, 1), UDim2.new(), 11, stageAccent, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.3, 59)

	-- Sleek Bottom Progress Track
	local botStageBar = makeCardFrame(stageCard, "StageFooterBar", UDim2.new(1, -24, 0, 48), UDim2.new(0, 12, 1, -60), UITheme.Palette.Surfaces.Inset, UITheme.Palette.Surfaces.Edge, { EnableHoverSnap = false, ZIndex = 58 })
	makeLabel(botStageBar, "SHARED BASE LEVEL", UDim2.new(0.5, -10, 0, 16), UDim2.fromOffset(12, 6), 10, AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.1, 59)
	makeLabel(botStageBar, "OWNED & NEW UNITS", UDim2.new(0.5, -10, 0, 16), UDim2.new(0.5, 0, 0, 6), 10, if isMaxed then gold else cyan, Enum.TextXAlignment.Right, Enum.Font.BuilderSansExtraBold, 1.1, 59)
	makeProgressMiniBar(botStageBar, UDim2.fromOffset(12, 28), UDim2.new(1, -24, 0, 8), math.clamp(curLv / maxLv, 0, 1), stageAccent, 59)

	-- RIGHT PANE (44%): Minimalist Ascension Console
	local console = makeCardFrame(container, "AscensionConsole", UDim2.new(0.44, -5, 1, 0), UDim2.new(0.56, 5, 0, 0), UITheme.Palette.Surfaces.Inset, stageAccent, { EnableHoverSnap = false, ZIndex = 54, SpotlightAlpha = 0.88 })

	-- Center Hero Level Ring
	local outerRing = Instance.new("Frame")
	outerRing.Name = "AscendOuterRing"
	outerRing.AnchorPoint = Vector2.new(0.5, 0)
	outerRing.Position = UDim2.new(0.5, 0, 0, 24)
	outerRing.Size = UDim2.fromOffset(92, 92)
	outerRing.BackgroundColor3 = UITheme.Palette.Surfaces.Shell
	outerRing.BorderSizePixel = 0
	outerRing.ZIndex = 56
	outerRing.Parent = console
	AnimeTheme.AddCorner(outerRing, UDim.new(0.5, 0))
	AnimeTheme.AddGlassStroke(outerRing, stageAccent, 2.6, 0.04)

	local innerRing = Instance.new("Frame")
	innerRing.AnchorPoint = Vector2.new(0.5, 0.5)
	innerRing.Position = UDim2.fromScale(0.5, 0.5)
	innerRing.Size = UDim2.fromOffset(76, 76)
	innerRing.BackgroundTransparency = 1
	innerRing.BorderSizePixel = 0
	innerRing.ZIndex = 57
	innerRing.Parent = outerRing
	AnimeTheme.AddCorner(innerRing, UDim.new(0.5, 0))
	AnimeTheme.AddGlassStroke(innerRing, stageAccent, 1.2, 0.55)

	makeLabel(outerRing, "LV", UDim2.new(1, 0, 0, 14), UDim2.fromOffset(0, 14), 10, stageAccent, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.2, 58)
	makeLabel(outerRing, tostring(curLv), UDim2.new(1, 0, 0, 38), UDim2.fromOffset(0, 29), 30, Color3.new(1, 1, 1), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 2.2, 58)

	makeLabel(console, "UNIT BASE LEVEL", UDim2.new(1, -24, 0, 16), UDim2.fromOffset(12, 128), 11, AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.2, 56)
	local jumpStr = if isMaxed then "LV. 60  •  MAXED" else string.format("LV. %d   >>>   LV. %d", curLv, nextLv)
	makeLabel(console, jumpStr, UDim2.new(1, -24, 0, 30), UDim2.fromOffset(12, 146), 22, if isMaxed then gold else green, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 2.0, 56)

	makeDiamondDivider(console, UDim2.fromOffset(18, 190), UDim2.new(1, -36, 0, 4), stageAccent, 56)

	if isMaxed then
		local maxSeal = makeCardFrame(console, "SoulMaxedSeal", UDim2.new(1, -28, 0, 142), UDim2.fromOffset(14, 214), UITheme.Palette.Surfaces.InsetDeep, gold, { Iridescent = true, EnableHoverSnap = false, ZIndex = 55 })
		AnimeIcons.CreateImage(maxSeal, "Summon_GemCrystal", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 16), Size = UDim2.fromOffset(44, 44), DropShadow = false, ZIndex = 57 })
		makeLabel(maxSeal, "MAX POWER REACHED", UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 68), 15, gold, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.7, 57)
		makeLabel(maxSeal, "All Units start at Lv. 60", UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 94), 11, AnimeTheme.Colors.TextSecondary, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.2, 57)
	else
		local coinNeed, matId, matNeed = GameConfig.SoulTower.GetUpgradeCost(curLv)
		local matHave = if matId and profile and profile.Materials then (profile.Materials[matId] or 0) else 0
		local okCoin = coinHave >= coinNeed
		local okMat = (matId == nil) or (matHave >= matNeed)
		local canUp = okCoin and okMat

		makeLabel(console, "UPGRADE COST", UDim2.new(1, -28, 0, 16), UDim2.fromOffset(14, 210), 10, AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.2, 56)

		makeRequirementTile(
			console,
			"SoulCoinReq",
			UDim2.new(1, -28, 0, 52),
			UDim2.fromOffset(14, 232),
			"Coin",
			nil,
			"TowerCoin",
			string.format("%s / %s", AnimeTheme.FormatCompact(coinHave), AnimeTheme.FormatCompact(coinNeed)),
			okCoin,
			gold,
			56
		)

		if matId then
			makeRequirementTile(
				console,
				"SoulMatReq",
				UDim2.new(1, -28, 0, 52),
				UDim2.fromOffset(14, 294),
				resolveMaterialArtKey(matId),
				nil,
				formatMaterialName(matId),
				string.format("%d / %d", matHave, matNeed),
				okMat,
				green,
				56
			)
		end

		attachSparkCTA(UIComponents.CreateGlossyButton({
			Parent = console,
			Name = "UpgradeSoulTowerCTA",
			Text = string.format("ASCEND  •  LV. %d", nextLv),
			Size = UDim2.new(1, -28, 0, 52),
			Position = UDim2.new(0, 14, 1, -64),
			TextSize = 16,
			Preset = if canUp then "Cyan" else "DisabledGrey",
			ZIndex = 57,
			OnActivated = function()
				local ok, res = safeInvoke(Remotes.FunctionNames.UpgradeSoulTower)
				if ok and type(res) == "table" then
					UIComponents.ShowToast(res.Message or (if res.Success then "Soul Tower upgraded!" else "Upgrade failed."), if res.Success then "Success" else "Warning")
				end
			end,
		}), cyan, canUp, canUp)
	end
end

-- ============================================================================
-- STATION 3: EVOLUTION ALTAR
-- ============================================================================
local function buildEvolutionStation(container: Frame, profile: Types.PlayerProfileData?)
	clearChildren(container)

	local soulLv = if profile then math.max(1, profile.SoulTowerLevel or 1) else 1
	local violet = UITheme.Palette.Accents.Purple.Base
	local gold = UITheme.Colors.TextGold
	local green = AnimeTheme.Colors.TextGreen
	local cyan = AnimeTheme.Colors.TextCyan

	local unitsList: { Types.UnitInstance } = {}
	if profile and profile.Units then
		for _, u in pairs(profile.Units) do
			local def = GameConfig.Units[u.UnitId]
			if def and def.EvolvesTo then
				table.insert(unitsList, u)
			end
		end
	end
	table.sort(unitsList, function(a: Types.UnitInstance, b: Types.UnitInstance)
		if a.Potential == "S" and b.Potential ~= "S" then
			return true
		elseif b.Potential == "S" and a.Potential ~= "S" then
			return false
		end
		return a.GUID < b.GUID
	end)

	if not selectedEvoUnitGUID or not (profile and profile.Units and profile.Units[selectedEvoUnitGUID]) then
		selectedEvoUnitGUID = if #unitsList > 0 then unitsList[1].GUID else nil
		selectedEvoInspectMode = false
	end

	-- LEFT COLUMN (32%): Evolvable Units Roster
	local leftPanel = makeCardFrame(container, "EvolvableRosterPanel", UDim2.new(0.32, -5, 1, 0), UDim2.fromOffset(0, 0), UITheme.Palette.Surfaces.Inset, UITheme.Palette.Accents.Purple.Dark, { EnableHoverSnap = false, ZIndex = 54 })
	-- Header row: shared accent rule + hairline, same furniture as Forge/Banner/Tower.
	local leftHeader = Instance.new("Frame")
	leftHeader.Name = "EvoRosterHeader"
	leftHeader.Size = UDim2.new(1, 0, 0, 28)
	leftHeader.BackgroundTransparency = 1
	leftHeader.ZIndex = 55
	leftHeader.Parent = leftPanel
	AnimeTheme.AddHeaderAccent(leftHeader, violet, {
		X = 0,
		Offset = 5,
		Height = 18,
		ZIndex = 55,
		Hairline = true,
	})
	AnimeIcons.CreateImage(leftHeader, "Summon_GemCrystal", {
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.fromOffset(16, 16),
		DropShadow = false,
		ZIndex = 56,
	})
	local rosterTitle = makeLabel(leftHeader, string.format("EVOLVABLE UNITS (%d)", #unitsList), UDim2.new(1, -36, 0, 20), UDim2.fromOffset(32, 4), 12, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.5, 56)
	AnimeTheme.ApplyBoldItalicFont(rosterTitle)

	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = UDim2.new(1, -10, 1, -38)
	scroll.Position = UDim2.fromOffset(5, 32)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 4
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.ZIndex = 55
	scroll.Parent = leftPanel
	AnimeTheme.StyleScrollingFrame(scroll)
	local sPad = Instance.new("UIPadding")
	sPad.PaddingTop = UDim.new(0, 3)
	sPad.PaddingLeft = UDim.new(0, 4)
	sPad.PaddingRight = UDim.new(0, 4)
	sPad.PaddingBottom = UDim.new(0, 6)
	sPad.Parent = scroll
	local listLayout = Instance.new("UIListLayout")
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, 6)
	listLayout.Parent = scroll

	local matMap = (if profile and profile.Materials then profile.Materials else {}) :: { [string]: number }
	local coinHave = if profile and profile.Currencies then math.floor(profile.Currencies.TowerCoin or 0) else 0

	for idx, u in ipairs(unitsList) do
		local def = GameConfig.Units[u.UnitId]
		local rVis = UITheme.GetRarityVisual(def.Rarity)
		local isSel = (selectedEvoUnitGUID == u.GUID)
		local isSecret = def.Rarity == "Secret"
		local reqLv = if def.IsEvolvedForm then 45 else 30
		local mId = def.EvolutionMaterial or "SaiyanCore"
		local mNeed = def.EvolutionMaterialCount or 5
		local cNeed = def.EvolutionCoinCost or 35000
		local isReady = (soulLv >= reqLv) and (u.Potential == "S") and ((matMap[mId] or 0) >= mNeed) and (coinHave >= cNeed)

		local row = makeCardFrame(
			scroll,
			u.GUID,
			UDim2.new(1, -2, 0, 56),
			UDim2.new(),
			if isSel then UITheme.Palette.Surfaces.Card else UITheme.Palette.Surfaces.Inset,
			if isSel then Color3.new(1, 1, 1) else rVis.Stroke,
			{
				IsSecret = isSecret and not isSel,
				IsRainbow = (not isSel) and (not isSecret) and rVis.IsRainbow,
				PhaseDeg = (idx - 1) * 70,
				EnableHoverSnap = true,
				ZIndex = 56,
			}
		)
		row.LayoutOrder = idx

		local pFrame = Instance.new("Frame")
		pFrame.Position = UDim2.fromOffset(6, 7)
		pFrame.Size = UDim2.fromOffset(42, 42)
		pFrame.BackgroundTransparency = 1
		pFrame.ZIndex = 57
		pFrame.Parent = row
		PortraitAndIconRenderer.AttachUnitBustPortrait(pFrame, u.UnitId, false)

		makeLabel(row, def.Name, UDim2.new(1, -92, 0, 18), UDim2.fromOffset(54, 7), 13, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.6, 57)
		makeLabel(row, string.format("Lv. %d", soulLv), UDim2.new(1, -110, 0, 14), UDim2.fromOffset(54, 29), 10, AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.2, 57)

		-- Potential letter pill
		local potCol = UITheme.PotentialColors[u.Potential] or AnimeTheme.Colors.TextSoft
		local potPill = makeCardFrame(row, "PotBadge", UDim2.fromOffset(22, 20), UDim2.new(1, -28, 0, 6), UITheme.Palette.Surfaces.Inset, potCol, { EnableHoverSnap = false, ZIndex = 57 })
		makeLabel(potPill, u.Potential, UDim2.fromScale(1, 1), UDim2.new(), 11, potCol, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.3, 58)

		if isReady then
			local readyPill = makeCardFrame(row, "ReadyPill", UDim2.fromOffset(48, 16), UDim2.new(1, -54, 1, -21), UITheme.Palette.Surfaces.Shell, green, { EnableHoverSnap = false, ZIndex = 57 })
			makeLabel(readyPill, "READY", UDim2.fromScale(1, 1), UDim2.new(), 8, green, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.1, 58)
		end

		local hit = Instance.new("TextButton")
		hit.Size = UDim2.fromScale(1, 1)
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.ZIndex = 60
		hit.Parent = row
		hit.Activated:Connect(function()
			if selectedEvoUnitGUID ~= u.GUID then
				selectedEvoUnitGUID = u.GUID
				selectedEvoInspectMode = false
				refreshStationContent("Evolution", true)
			end
		end)

		UIComponents.BindHoverTooltip(row, function()
			return buildUnitTooltipSpec(row, u.UnitId, {
				FooterOverride = string.format("Potential: %s  |  Evolves to %s", u.Potential, if def.EvolvesTo and GameConfig.Units[def.EvolvesTo] then GameConfig.Units[def.EvolvesTo].Name else "Awakened"),
			})
		end)
	end

	-- RIGHT PANE (68%): Awakening Stage + Stat/Requirement Console
	local rightHost = Instance.new("Frame")
	rightHost.Name = "EvoRightHost"
	rightHost.Position = UDim2.new(0.32, 5, 0, 0)
	rightHost.Size = UDim2.new(0.68, -5, 1, 0)
	rightHost.BackgroundTransparency = 1
	rightHost.ZIndex = 54
	rightHost.Parent = container

	local selUnit = if profile and profile.Units and selectedEvoUnitGUID then profile.Units[selectedEvoUnitGUID] else nil
	local selDef = if selUnit then GameConfig.Units[selUnit.UnitId] else nil
	local evoDef = if selDef and selDef.EvolvesTo then GameConfig.Units[selDef.EvolvesTo] else nil

	if not profile or not selUnit or not selDef or not evoDef then
		local emptyStage = makeCardFrame(rightHost, "EvoEmptyStage", UDim2.fromScale(1, 1), UDim2.new(), UITheme.Palette.Surfaces.Inset, violet, { EnableHoverSnap = false, ZIndex = 54, SpotlightAlpha = 0.82 })
		local emptyRing = Instance.new("ImageLabel")
		emptyRing.AnchorPoint = Vector2.new(0.5, 0.5)
		emptyRing.Position = UDim2.fromScale(0.5, 0.42)
		emptyRing.Size = UDim2.fromOffset(170, 170)
		emptyRing.BackgroundTransparency = 1
		emptyRing.Image = VFXAssets.Textures.Circle_30
		emptyRing.ImageColor3 = violet
		emptyRing.ImageTransparency = 0.62
		emptyRing.ZIndex = 55
		emptyRing.Parent = emptyStage

		AnimeIcons.CreateImage(emptyStage, "Achieve_Trial", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.42),
			Size = UDim2.fromOffset(64, 64),
			DropShadow = false,
			ZIndex = 56,
		})
		makeLabel(emptyStage, "EVOLUTION SANCTUARY", UDim2.new(1, -40, 0, 24), UDim2.new(0, 20, 0.65, 0), 18, gold, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.8, 56)
		local msg = makeLabel(emptyStage, "No evolvable Heroes currently in your roster.\nUnits with Awakening forms require Soul Tower Lv.30+ (Stage 1) or Lv.45+ (Stage 2) and Potential S.", UDim2.new(1, -60, 0, 44), UDim2.new(0, 30, 0.65, 28), 12, AnimeTheme.Colors.TextSoft, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.3, 56)
		msg.TextWrapped = true
		return
	end

	-- TOP TRANSFORMATION STAGE (228px)
	local stageCard = makeCardFrame(rightHost, "EvoStageCard", UDim2.new(1, 0, 0, 228), UDim2.fromOffset(0, 0), UITheme.Palette.Surfaces.Shell, violet, { EnableHoverSnap = false, ZIndex = 54, SpotlightAlpha = 0.78 })
	AnimeIcons.CreateImage(stageCard, "Summon_RadialGlow", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.70, 0.46),
		Size = UDim2.fromOffset(290, 240),
		Tint = violet,
		ImageTransparency = 0.44,
		DropShadow = false,
		ZIndex = 54,
	})
	local floorArc = Instance.new("ImageLabel")
	floorArc.AnchorPoint = Vector2.new(0.5, 0.5)
	floorArc.Position = UDim2.fromScale(0.58, 0.78)
	floorArc.Size = UDim2.fromOffset(330, 96)
	floorArc.BackgroundTransparency = 1
	floorArc.Image = VFXAssets.Textures.Circle_30
	floorArc.ImageColor3 = cyan
	floorArc.ImageTransparency = 0.58
	floorArc.ZIndex = 55
	floorArc.Parent = stageCard
	LivingUIMotion.AttachAmbientBokeh(stageCard, gold, 6)

	-- Current Unit Card (left, smaller)
	makeLabel(stageCard, "CURRENT UNIT", UDim2.fromOffset(132, 16), UDim2.fromOffset(18, 12), 10, AnimeTheme.Colors.TextSoft, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.2, 57)
	local curBox = makeCardFrame(stageCard, "CurrentUnitBox", UDim2.fromOffset(132, 148), UDim2.fromOffset(18, 32), UITheme.Palette.Surfaces.Inset, AnimeTheme.Colors.SlateMuted, { EnableHoverSnap = false, ZIndex = 56 })
	local curPotCol = UITheme.PotentialColors[selUnit.Potential] or Color3.new(1, 1, 1)
	local curPotChip = makeCardFrame(curBox, "CurPot", UDim2.fromOffset(22, 20), UDim2.new(1, -26, 0, 5), AnimeTheme.Colors.Ink, curPotCol, { EnableHoverSnap = false, ZIndex = 58 })
	makeLabel(curPotChip, selUnit.Potential, UDim2.fromScale(1, 1), UDim2.new(), 11, curPotCol, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.3, 59)

	local curPort = Instance.new("Frame")
	curPort.Position = UDim2.fromOffset(12, 8)
	curPort.Size = UDim2.fromOffset(108, 102)
	curPort.BackgroundTransparency = 1
	curPort.ZIndex = 57
	curPort.Parent = curBox
	PortraitAndIconRenderer.AttachFullBodyInspectorRig(curPort, selUnit.UnitId, selDef.IsEvolvedForm == true, selUnit.Potential)
	makeLabel(curBox, selDef.Name, UDim2.new(1, -10, 0, 17), UDim2.fromOffset(5, 110), 12, Color3.new(1, 1, 1), Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.6, 58)
	makeLabel(curBox, "Lv. " .. tostring(soulLv), UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 128), 10, AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.2, 58)

	-- Glowing Energy Chevron Bridge
	local chevLbl = makeLabel(stageCard, ">>>", UDim2.fromOffset(64, 38), UDim2.fromOffset(162, 86), 28, cyan, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 2.2, 58)
	local chevGrad = Instance.new("UIGradient")
	chevGrad.Color = ColorSequence.new(violet, cyan)
	chevGrad.Parent = chevLbl

	-- Dominant Evolved Preview (right, larger ~20% + floor aura + 5-star track)
	local nextPort = Instance.new("Frame")
	nextPort.AnchorPoint = Vector2.new(0.5, 0)
	nextPort.Position = UDim2.new(0.71, 0, 0, 6)
	nextPort.Size = UDim2.fromOffset(154, 152)
	nextPort.BackgroundTransparency = 1
	nextPort.ZIndex = 57
	nextPort.Parent = stageCard
	PortraitAndIconRenderer.AttachFullBodyInspectorRig(nextPort, evoDef.Id, true, selUnit.Potential)

	makeLabel(stageCard, "★★★★★", UDim2.fromOffset(180, 16), UDim2.new(0.71, -90, 0, 152), 13, gold, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.8, 59)
	makeLabel(stageCard, string.upper(evoDef.Name) .. " AWAKENED", UDim2.new(0.52, 0, 0, 22), UDim2.new(0.45, 0, 0, 172), 16, Color3.new(1, 1, 1), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 2.0, 59)
	makeLabel(stageCard, string.format("✦ %s [EVOLVED] ✦", string.upper(evoDef.Rarity)), UDim2.new(0.52, 0, 0, 16), UDim2.new(0.45, 0, 0, 196), 10, cyan, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.4, 59)

	-- Optional Preview Inspector Overlay when user clicks PREVIEW button
	if selectedEvoInspectMode then
		local inspectOverlay = makeCardFrame(stageCard, "EvoSkillInspectOverlay", UDim2.new(0.52, -12, 1, -18), UDim2.fromOffset(10, 9), UITheme.Palette.Surfaces.InsetDeep, cyan, { EnableHoverSnap = false, ZIndex = 65 })
		makeLabel(inspectOverlay, "AWAKENED ABILITIES", UDim2.new(1, -16, 0, 18), UDim2.fromOffset(10, 8), 11, gold, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.4, 66)
		makeDiamondDivider(inspectOverlay, UDim2.fromOffset(8, 28), UDim2.new(1, -16, 0, 4), cyan, 66)
		makeLabel(inspectOverlay, "Ult: " .. evoDef.SkillName, UDim2.new(1, -16, 0, 18), UDim2.fromOffset(10, 36), 12, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.4, 66)
		makeLabel(inspectOverlay, string.format("%.2fx %s  •  Duration %.1fs", evoDef.SkillMultiplier, evoDef.SkillTarget, evoDef.SkillDuration or 0), UDim2.new(1, -16, 0, 16), UDim2.fromOffset(10, 56), 10, cyan, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.1, 66)
		local passPct = math.floor((evoDef.PassiveValue or 0) * 100 + 0.5)
		makeLabel(inspectOverlay, string.format("Passive: %s (+%d%% %s)", evoDef.PassiveName, passPct, evoDef.PassiveType), UDim2.new(1, -16, 0, 16), UDim2.fromOffset(10, 78), 10, AnimeTheme.Colors.TextSecondary, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.1, 66)
		makeLabel(inspectOverlay, string.format("Crit Rate: %d%%  |  Crit DMG: %.2fx  |  SPD: %.1f", math.floor(evoDef.CritRate * 100 + 0.5), evoDef.CritDamage, evoDef.BaseSpeed), UDim2.new(1, -16, 0, 16), UDim2.fromOffset(10, 100), 10, AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.1, 66)
		makeLabel(inspectOverlay, "Click PREVIEW again to return", UDim2.new(1, -16, 0, 16), UDim2.new(0, 10, 1, -24), 9, AnimeTheme.Colors.TextFaint, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.0, 66)
	end

	-- BOTTOM SPLIT (206px tall)
	local curStats = StatCalculator.CalculateUnitFinalStats(selUnit, profile)
	local evoSimUnit = table.clone(selUnit)
	evoSimUnit.UnitId = evoDef.Id
	evoSimUnit.IsEvolved = true
	local evoStats = StatCalculator.CalculateUnitFinalStats(evoSimUnit, profile)
	local dHP = evoStats.MaxHP - curStats.MaxHP
	local dDMG = evoStats.Damage - curStats.Damage

	-- Bottom-Left: STAT & RANK PREVIEW
	local statCard = makeCardFrame(rightHost, "StatDeltaPreviewCard", UDim2.new(0.47, -4, 1, -236), UDim2.fromOffset(0, 236), AnimeTheme.Colors.InkDeep, AnimeTheme.Colors.SlateMuted, { EnableHoverSnap = false, ZIndex = 54 })
	local statHdr = Instance.new("Frame")
	statHdr.Name = "StatPreviewHeader"
	statHdr.Size = UDim2.new(1, 0, 0, 24)
	statHdr.BackgroundTransparency = 1
	statHdr.ZIndex = 55
	statHdr.Parent = statCard
	AnimeTheme.AddHeaderAccent(statHdr, AnimeTheme.Colors.AccentCyan, {
		X = 6,
		Offset = 3,
		Height = 16,
		ZIndex = 55,
	})
	local statPreviewTitle = makeLabel(statHdr, "STAT & RANK PREVIEW", UDim2.new(1, -30, 1, 0), UDim2.fromOffset(18, 0), 11, AnimeTheme.Colors.TextSecondary, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.4, 56)
	AnimeTheme.ApplyBoldItalicFont(statPreviewTitle)

	local rankRow = Instance.new("Frame")
	rankRow.Position = UDim2.fromOffset(10, 28)
	rankRow.Size = UDim2.new(1, -20, 0, 24)
	rankRow.BackgroundTransparency = 1
	rankRow.ZIndex = 56
	rankRow.Parent = statCard
	local evoRarityVis = UITheme.GetRarityVisual(evoDef.Rarity)
	local fromBadge = makeCardFrame(rankRow, "FromStage", UDim2.fromOffset(70, 20), UDim2.new(0.5, -86, 0, 2), UITheme.Palette.Surfaces.Panel, AnimeTheme.Colors.TextFaint, { EnableHoverSnap = false, ZIndex = 56 })
	makeLabel(fromBadge, string.upper(selDef.Rarity), UDim2.fromScale(1, 1), UDim2.new(), 9, AnimeTheme.Colors.TextSoft, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.1, 57)
	makeLabel(rankRow, "->", UDim2.fromOffset(20, 20), UDim2.new(0.5, -10, 0, 2), 12, gold, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.3, 57)
	local toBadge = makeCardFrame(rankRow, "ToStage", UDim2.fromOffset(76, 20), UDim2.new(0.5, 14, 0, 2), UITheme.Palette.Surfaces.Inset, evoRarityVis.Stroke, { EnableHoverSnap = false, ZIndex = 56 })
	makeLabel(toBadge, "AWAKENED", UDim2.fromScale(1, 1), UDim2.new(), 9, gold, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.1, 57)

	makeDiamondDivider(statCard, UDim2.fromOffset(10, 56), UDim2.new(1, -20, 0, 4), AnimeTheme.Colors.SlateMuted, 56)

	local function buildDeltaRow(yOff: number, iconKey: string, labelTxt: string, v0: number, v1: number, delta: number)
		AnimeIcons.CreateImage(statCard, iconKey, { Position = UDim2.fromOffset(12, yOff + 2), Size = UDim2.fromOffset(16, 16), DropShadow = false, ZIndex = 56 })
		makeLabel(statCard, labelTxt, UDim2.fromOffset(38, 20), UDim2.fromOffset(32, yOff), 11, AnimeTheme.Colors.TextSoft, Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 1.2, 56)
		makeLabel(statCard, string.format("%s -> %s", AnimeTheme.FormatCompact(v0), AnimeTheme.FormatCompact(v1)), UDim2.new(1, -138, 0, 20), UDim2.fromOffset(70, yOff), 11, Color3.new(1, 1, 1), Enum.TextXAlignment.Right, Enum.Font.BuilderSansExtraBold, 1.3, 56)
		local dStr = if delta >= 0 then string.format("(+%s) ▲", AnimeTheme.FormatCompact(delta)) else tostring(delta)
		makeLabel(statCard, dStr, UDim2.fromOffset(62, 20), UDim2.new(1, -68, 0, yOff), 10, if delta >= 0 then green else AnimeTheme.Colors.TextRed, Enum.TextXAlignment.Right, Enum.Font.BuilderSansExtraBold, 1.2, 56)
	end

	buildDeltaRow(68, "Stat_HP", "HP", curStats.MaxHP, evoStats.MaxHP, dHP)
	buildDeltaRow(98, "Stat_DMG", "DMG", curStats.Damage, evoStats.Damage, dDMG)

	makeDiamondDivider(statCard, UDim2.fromOffset(10, 128), UDim2.new(1, -20, 0, 4), AnimeTheme.Colors.SlateMuted, 56)

	local skillBanner = makeCardFrame(statCard, "NewSkillBanner", UDim2.new(1, -20, 0, 52), UDim2.new(0, 10, 1, -62), UITheme.Palette.Surfaces.InsetDeep, gold, { EnableHoverSnap = false, ZIndex = 56 })
	makeLabel(skillBanner, "★ NEW SKILL UNLOCKED ★", UDim2.new(1, -10, 0, 16), UDim2.fromOffset(5, 6), 9, gold, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.2, 57)
	makeLabel(skillBanner, string.upper(evoDef.SkillName), UDim2.new(1, -12, 0, 22), UDim2.fromOffset(6, 23), 13, Color3.new(1, 1, 1), Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.6, 57)

	-- Bottom-Right: 2x2 Requirement Grid + Dual CTA
	local reqHost = Instance.new("Frame")
	reqHost.Name = "EvoReqAndCTA"
	reqHost.Position = UDim2.new(0.47, 4, 0, 236)
	reqHost.Size = UDim2.new(0.53, -4, 1, -236)
	reqHost.BackgroundTransparency = 1
	reqHost.ZIndex = 54
	reqHost.Parent = rightHost

	local reqSoulLv = if selDef.IsEvolvedForm then 45 else 30
	local matId = selDef.EvolutionMaterial or "SaiyanCore"
	local matNeed = selDef.EvolutionMaterialCount or 5
	local coinNeed = selDef.EvolutionCoinCost or 35000
	local matHave = matMap[matId] or 0

	local okLv = soulLv >= reqSoulLv
	local okPot = selUnit.Potential == "S"
	local okMat = matHave >= matNeed
	local okCoin = coinHave >= coinNeed

	makeRequirementTile(reqHost, "ReqSoulLv", UDim2.new(0.5, -3, 0, 44), UDim2.fromOffset(0, 0), "Profile_BestFloor", nil, "Soul Tower", string.format("Lv.%d/%d", soulLv, reqSoulLv), okLv, green, 56)
	makeRequirementTile(reqHost, "ReqPotential", UDim2.new(0.5, -3, 0, 44), UDim2.new(0.5, 3, 0, 0), "Profile_LuckBonus", nil, "Potential", string.format("%s (Req S)", selUnit.Potential), okPot, gold, 56)
	makeRequirementTile(reqHost, "ReqMaterial", UDim2.new(0.5, -3, 0, 44), UDim2.fromOffset(0, 50), resolveMaterialArtKey(matId), nil, formatMaterialName(matId), string.format("%d/%d", matHave, matNeed), okMat, green, 56)
	makeRequirementTile(reqHost, "ReqCoin", UDim2.new(0.5, -3, 0, 44), UDim2.new(0.5, 3, 0, 50), "Coin", nil, "TowerCoin", string.format("%s/%s", AnimeTheme.FormatCompact(coinHave), AnimeTheme.FormatCompact(coinNeed)), okCoin, gold, 56)

	local canEvo = okLv and okPot and okMat and okCoin
	attachSparkCTA(UIComponents.CreateGlossyButton({
		Parent = reqHost,
		Name = "EvolveUnitCTA",
		Text = "EVOLVE UNIT",
		Size = UDim2.new(0.64, -3, 0, 46),
		Position = UDim2.new(0, 0, 1, -48),
		TextSize = 15,
		Preset = if canEvo then "Gold" else "DisabledGrey",
		ZIndex = 57,
		OnActivated = function()
			local ok, res = safeInvoke(Remotes.FunctionNames.EvolveUnit, selUnit.GUID)
			if ok and res then
				UIComponents.ShowToast(res.Message or (if res.Success then "Evolution complete!" else "Evolution failed."), if res.Success then "Success" else "Error")
				if res.Success and res.NewUnitId then
					WorldStationModalsUI.PlaySummonCutscene(res.NewUnitId, evoDef.Rarity, selUnit.Potential)
				end
			end
		end,
	}), gold, canEvo, canEvo)

	UIComponents.CreateGlossyButton({
		Parent = reqHost,
		Name = "EvoPreviewToggleBtn",
		Text = if selectedEvoInspectMode then "CLOSE" else "PREVIEW",
		Size = UDim2.new(0.36, -3, 0, 46),
		Position = UDim2.new(0.64, 3, 1, -48),
		TextSize = 12,
		Preset = if selectedEvoInspectMode then "Cyan" else "DarkTab",
		ZIndex = 57,
		OnActivated = function()
			selectedEvoInspectMode = not selectedEvoInspectMode
			refreshStationContent("Evolution", true)
		end,
	})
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
	local chip = makeCardFrame(parent, "CostChip_" .. titleText, size, pos, AnimeTheme.Colors.Ink, if isMet then UITheme.Palette.Accents.Green.Base else AnimeTheme.Colors.Divider, { ZIndex = z, EnableHoverSnap = false })
	AnimeIcons.CreateImage(chip, iconKey, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(20, 20),
		Tint = iconTint,
		DropShadow = false,
		ZIndex = z + 1,
	})
	makeLabel(chip, titleText, UDim2.new(1, -38, 0, 14), UDim2.fromOffset(32, 4), 10, AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 1.1, z + 1)
	makeLabel(chip, valueText, UDim2.new(1, -38, 0, 16), UDim2.fromOffset(32, 18), 12, if isMet then accentCol else AnimeTheme.Colors.TextRed, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.4, z + 1)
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
	local green = AnimeTheme.Colors.TextGreen
	local gold = UITheme.Colors.TextGold
	local cyan = AnimeTheme.Colors.TextCyan
	local vaultStroke = UITheme.Palette.Accents.Red.Dark
	local vaultRose = UITheme.Palette.Accents.Magenta.Dark
	local vaultRoseText = UITheme.Palette.Accents.Red.Light
	local vaultPanelBg = UITheme.Palette.Surfaces.InsetDeep

	-- TOP BAR: Segmented Mode Tabs + Search Bar
	local topSwitch = Instance.new("Frame")
	topSwitch.Name = "CraftTopBar"
	topSwitch.Size = UDim2.new(1, 0, 0, 38)
	topSwitch.BackgroundTransparency = 1
	topSwitch.ZIndex = 56
	topSwitch.Parent = container

	UIComponents.CreateGlossyButton({
		Parent = topSwitch,
		Name = "CraftModeTab",
		Text = "CRAFT MYTHICAL",
		Size = UDim2.fromOffset(176, 36),
		Position = UDim2.fromOffset(0, 1),
		TextSize = 12,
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

	local secretTabHandle = UIComponents.CreateGlossyButton({
		Parent = topSwitch,
		Name = "SecretModeTab",
		Text = "SECRET EXCHANGE",
		Size = UDim2.fromOffset(176, 36),
		Position = UDim2.fromOffset(182, 1),
		TextSize = 12,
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
	if isSecretMode and secretTabHandle.Gradient then
		secretTabHandle.Gradient.Color = ColorSequence.new(UITheme.Palette.Accents.Red.Dark, UITheme.Palette.Accents.Magenta.Dark)
	end

	local searchWrap = Instance.new("Frame")
	searchWrap.Name = "CraftWorldSearch"
	searchWrap.Position = UDim2.fromOffset(366, 2)
	searchWrap.Size = UDim2.new(1, -366, 0, 34)
	searchWrap.BackgroundColor3 = AnimeTheme.Colors.Ink
	searchWrap.BackgroundTransparency = 0.05
	searchWrap.BorderSizePixel = 0
	searchWrap.ZIndex = 57
	searchWrap.Parent = topSwitch
	AnimeTheme.AddCorner(searchWrap, UDim.new(0, 9))
	AnimeTheme.AddGlassStroke(searchWrap, if isSecretMode then vaultStroke else AnimeTheme.Colors.AccentCyan, 1.3, 0.22)

	AnimeIcons.CreateImage(searchWrap, "Icon_SearchGlass", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(16, 16),
		Tint = AnimeTheme.Colors.TextDim,
		DropShadow = false,
		ZIndex = 58,
	})

	local searchBox = Instance.new("TextBox")
	searchBox.Name = "SearchInput"
	searchBox.Position = UDim2.fromOffset(32, 0)
	searchBox.Size = UDim2.new(1, -64, 1, 0)
	searchBox.BackgroundTransparency = 1
	searchBox.ClearTextOnFocus = false
	searchBox.Font = UITheme.Fonts.Secondary
	searchBox.TextSize = 12
	searchBox.Text = craftSearchQuery
	searchBox.PlaceholderText = if isSecretMode then "Search secret hero, world, core..." else "Search world, map, hero, core..."
	searchBox.PlaceholderColor3 = AnimeTheme.Colors.TextFaint
	searchBox.TextColor3 = Color3.new(1, 1, 1)
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.ZIndex = 58
	searchBox.Parent = searchWrap

	local clearBtn = Instance.new("TextButton")
	clearBtn.AnchorPoint = Vector2.new(1, 0.5)
	clearBtn.Position = UDim2.new(1, -6, 0.5, 0)
	clearBtn.Size = UDim2.fromOffset(22, 22)
	clearBtn.BackgroundColor3 = UITheme.Palette.Surfaces.ShellTop
	clearBtn.BorderSizePixel = 0
	clearBtn.Text = "X"
	clearBtn.TextSize = 10
	clearBtn.Font = Enum.Font.BuilderSansExtraBold
	clearBtn.TextColor3 = AnimeTheme.Colors.TextSoft
	clearBtn.Visible = craftSearchQuery ~= ""
	clearBtn.ZIndex = 59
	clearBtn.Parent = searchWrap
	AnimeTheme.AddCorner(clearBtn, UDim.new(0, 5))

	local body = Instance.new("Frame")
	body.Name = "CraftBody"
	body.Position = UDim2.fromOffset(0, 46)
	body.Size = UDim2.new(1, 0, 1, -46)
	body.BackgroundTransparency = 1
	body.ZIndex = 54
	body.Parent = container

	-- LEFT COLUMN (31%): Catalog with Progress Bars & Ready/Lock Indicators
	local catalogPanel = makeCardFrame(
		body,
		"WorldCatalogPanel",
		UDim2.new(0.31, -5, 1, 0),
		UDim2.fromOffset(0, 0),
		if isSecretMode then vaultPanelBg else AnimeTheme.Colors.InkDeep,
		if isSecretMode then vaultStroke else UITheme.Palette.Surfaces.Divider,
		{ EnableHoverSnap = false, ZIndex = 54, SpotlightAlpha = 0.92 }
	)

	local catHeader = Instance.new("Frame")
	catHeader.Name = "CraftCatalogHeader"
	catHeader.Position = UDim2.fromOffset(0, 4)
	catHeader.Size = UDim2.new(1, 0, 0, 24)
	catHeader.BackgroundTransparency = 1
	catHeader.ZIndex = 56
	catHeader.Parent = catalogPanel
	AnimeTheme.AddHeaderAccent(catHeader, if isSecretMode then vaultRoseText else gold, {
		X = 8,
		Offset = 2,
		Height = 20,
		ZIndex = 56,
		Hairline = true,
	})
	local catTitle = makeLabel(
		catHeader,
		if isSecretMode then "SECRET VAULT" else "WORLD RECIPES",
		UDim2.new(1, -30, 0, 20),
		UDim2.fromOffset(18, 2),
		12,
		if isSecretMode then vaultRoseText else gold,
		Enum.TextXAlignment.Left,
		Enum.Font.BuilderSansExtraBold,
		1.5,
		57
	)
	AnimeTheme.ApplyBoldItalicFont(catTitle)

	local catScroll = Instance.new("ScrollingFrame")
	catScroll.Name = "WorldCatalogScroll"
	catScroll.Position = UDim2.fromOffset(6, 31)
	catScroll.Size = UDim2.new(1, -12, 1, -37)
	catScroll.BackgroundTransparency = 1
	catScroll.BorderSizePixel = 0
	catScroll.ScrollBarThickness = 4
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
		if profile and profile.Units then
			for _, u in pairs(profile.Units) do
				local def = GameConfig.Units[u.UnitId]
				if def and def.Rarity == "Mythical" and not u.IsLocked then
					table.insert(mythicals, u)
				end
			end
		end
		table.sort(mythicals, function(a: Types.UnitInstance, b: Types.UnitInstance)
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
		local q = string.lower((string.gsub(craftSearchQuery, "^%s*(.-)%s*$", "%1")))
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
						local matRatio = math.clamp(matHave / math.max(1, recipe.MaterialCount), 0, 1)
						local coinRatio = math.clamp(coinHave / math.max(1, recipe.TowerCoinCost), 0, 1)
						local totalRatio = (matRatio + coinRatio) * 0.5
						local pct = math.floor(totalRatio * 100 + 0.5)
						local isReady = matHave >= recipe.MaterialCount and coinHave >= recipe.TowerCoinCost

						local itemBtn = Instance.new("TextButton")
						itemBtn.Name = "SecretMapCard_" .. secId
						itemBtn.LayoutOrder = idx
						itemBtn.Size = UDim2.new(1, -2, 0, 68)
						itemBtn.BackgroundColor3 = if isSelected then UITheme.Palette.Surfaces.Panel else UITheme.Palette.Surfaces.InsetDeep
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
						st.Color = if isSelected then vaultRose elseif isReady then green else UITheme.Palette.Surfaces.CardHover
						st.Thickness = if isSelected then 1.8 else 1.2
						st.Parent = itemBtn
						AnimeTheme.AttachCardHover(itemBtn, st)

						local port = Instance.new("Frame")
						port.Position = UDim2.fromOffset(7, 13)
						port.Size = UDim2.fromOffset(42, 42)
						port.BackgroundTransparency = 1
						port.ZIndex = 57
						port.Parent = itemBtn
						pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, port, def.Id, false)

						makeLabel(itemBtn, def.Name .. " - " .. worldName, UDim2.new(1, -60, 0, 16), UDim2.fromOffset(55, 7), 11, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.4, 57)
						makeProgressMiniBar(itemBtn, UDim2.fromOffset(55, 29), UDim2.new(1, -82, 0, 6), totalRatio, if isReady then green else vaultRose, 57)
						if not isReady then
							AnimeIcons.CreateImage(itemBtn, "Icon_LockClosed", {
								AnchorPoint = Vector2.new(1, 0.5),
								Position = UDim2.new(1, -7, 0, 32),
								Size = UDim2.fromOffset(14, 14),
								DropShadow = false,
								ZIndex = 58,
							})
						end
						makeLabel(
							itemBtn,
							if isReady then "READY TO EXCHANGE • 100%" else string.format("PROGRESS: %d/%d (%d%%)", matHave, recipe.MaterialCount, pct),
							UDim2.new(1, -62, 0, 14),
							UDim2.fromOffset(55, 43),
							9,
							if isReady then green else AnimeTheme.Colors.TextSoft,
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
			catTitle.Text = string.format("SECRET VAULT (%d)", matchCount)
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
						local matRatio = math.clamp(matHave / math.max(1, recipe.RequiredMaterialCount), 0, 1)
						local isReady = (#selectedList >= recipe.RequiredMythicalCount) and (matHave >= recipe.RequiredMaterialCount) and (coinHave >= recipe.TowerCoinCost)
						local seriesCol: Color3 = if sInfo and typeof(sInfo.Color) == "Color3" then sInfo.Color else cyan

						local itemBtn = Instance.new("TextButton")
						itemBtn.Name = "WorldRecipeCard_" .. sId
						itemBtn.LayoutOrder = idx
						itemBtn.Size = UDim2.new(1, -2, 0, 68)
						itemBtn.BackgroundColor3 = if isSelected then seriesCol:Lerp(AnimeTheme.Colors.InkRaised, 0.78) else AnimeTheme.Colors.InkCard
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
						st.Color = if isSelected then gold elseif isReady then green else AnimeTheme.Colors.SlateMuted
						st.Thickness = if isSelected then 1.9 else 1.2
						st.Parent = itemBtn
						AnimeTheme.AttachCardHover(itemBtn, st)

						local port = Instance.new("Frame")
						port.Position = UDim2.fromOffset(7, 13)
						port.Size = UDim2.fromOffset(42, 42)
						port.BackgroundTransparency = 1
						port.ZIndex = 57
						port.Parent = itemBtn
						pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, port, resDef.Id, false)

						makeLabel(itemBtn, resDef.Name .. " - " .. worldName, UDim2.new(1, -60, 0, 16), UDim2.fromOffset(55, 7), 11, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.4, 57)
						makeProgressMiniBar(itemBtn, UDim2.fromOffset(55, 29), UDim2.new(1, -65, 0, 6), matRatio, if isReady then green else seriesCol, 57)
						makeLabel(
							itemBtn,
							if isReady then "READY TO CRAFT • 100%" else string.format("%s: %d/%d", formatMaterialName(recipe.RequiredMaterialId), matHave, recipe.RequiredMaterialCount),
							UDim2.new(1, -60, 0, 14),
							UDim2.fromOffset(55, 43),
							9,
							if isReady then green else AnimeTheme.Colors.TextDim,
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
			catTitle.Text = string.format("WORLD RECIPES (%d)", matchCount)
		end

		if matchCount == 0 then
			local emptyTip = if not isSecretMode and #orderedSeries == 0
				then "No world craft recipes configured yet.\nTry SECRET EXCHANGE tab!"
				else ("No matches for \"" .. craftSearchQuery .. "\"")
			local l = makeLabel(catScroll, emptyTip, UDim2.new(1, -12, 0, 56), UDim2.fromOffset(6, 18), 11, AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.2, 57)
			l.TextWrapped = true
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

	-- RIGHT PANEL (69%): SECRET VAULT OR MYTHICAL SYNTHESIS STAGE
	local detailPanelSize = UDim2.new(0.69, -5, 1, 0)
	local detailPanelPos = UDim2.new(0.31, 5, 0, 0)

	if isSecretMode then
		local recipe = secretMap[selectedSecretId]
		local def = if recipe then GameConfig.Units[selectedSecretId] else nil
		local detailPanel = makeCardFrame(
			body,
			"SecretDetailPanel",
			detailPanelSize,
			detailPanelPos,
			vaultPanelBg,
			vaultStroke,
			{ ZIndex = 54, EnableHoverSnap = false, SpotlightAlpha = 0.90 }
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

		-- Soft Muted Wine-Rose Radial Spotlight & Concentric Rings (no harsh bright-red burst)
		AnimeIcons.CreateImage(detailPanel, "Summon_RadialGlow", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(142, 152),
			Size = UDim2.fromOffset(250, 200),
			Tint = vaultRose,
			ImageTransparency = 0.72,
			DropShadow = false,
			ZIndex = 54,
		})
		for rIdx, ringSpec in ipairs({ { Size = 148, Trans = 0.65 }, { Size = 198, Trans = 0.82 } }) do
			local haloRing = Instance.new("Frame")
			haloRing.Name = "SecretStageHalo_" .. rIdx
			haloRing.AnchorPoint = Vector2.new(0.5, 0.5)
			haloRing.Position = UDim2.fromOffset(142, 152)
			haloRing.Size = UDim2.fromOffset(ringSpec.Size, ringSpec.Size)
			haloRing.BackgroundTransparency = 1
			haloRing.BorderSizePixel = 0
			haloRing.ZIndex = 55
			haloRing.Parent = detailPanel
			AnimeTheme.AddCorner(haloRing, UDim.new(0.5, 0))
			AnimeTheme.AddGlassStroke(haloRing, vaultRose, 1.3, ringSpec.Trans)
		end
		LivingUIMotion.AttachAmbientBokeh(detailPanel, vaultRose, 5)

		-- Top-Left Bold Title + Secret Boss Pill
		makeLabel(detailPanel, string.upper(def.Name), UDim2.fromOffset(248, 30), UDim2.fromOffset(18, 12), 24, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 2.2, 58)
		local bossTag = makeCardFrame(detailPanel, "SecretBossBadge", UDim2.fromOffset(172, 20), UDim2.fromOffset(18, 44), UITheme.Palette.Surfaces.Panel, vaultStroke, { EnableHoverSnap = false, ZIndex = 58 })
		makeLabel(bossTag, "★ SECRET BOSS HERO ★", UDim2.fromScale(1, 1), UDim2.new(), 9, vaultRoseText, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.2, 59)

		-- Center-Left Large 3D Rig Showcase (clears cost chips cleanly above y=246)
		local rigHolder = Instance.new("Frame")
		rigHolder.Name = "SecretHeroShowcase"
		rigHolder.Position = UDim2.fromOffset(24, 62)
		rigHolder.Size = UDim2.fromOffset(236, 182)
		rigHolder.BackgroundTransparency = 1
		rigHolder.ZIndex = 57
		rigHolder.Parent = detailPanel
		PortraitAndIconRenderer.AttachFullBodyInspectorRig(rigHolder, def.Id, false, "S")
		UIComponents.BindHoverTooltip(rigHolder, function()
			return buildUnitTooltipSpec(rigHolder, def.Id)
		end)

		-- Floating Right Base Stats Card (Base DMG, Base HP, Base SPD only — no Ult/Passive clutter)
		local statsCard = makeCardFrame(detailPanel, "SecretBaseStatsCard", UDim2.new(1, -290, 0, 174), UDim2.fromOffset(274, 34), UITheme.Palette.Surfaces.Inset, UITheme.Palette.Surfaces.Divider, { EnableHoverSnap = false, ZIndex = 57, SpotlightAlpha = 0.90 })
		local baseStatHdr = Instance.new("Frame")
		baseStatHdr.Name = "SecretBaseStatsHeader"
		baseStatHdr.Position = UDim2.fromOffset(0, 4)
		baseStatHdr.Size = UDim2.new(1, 0, 0, 22)
		baseStatHdr.BackgroundTransparency = 1
		baseStatHdr.ZIndex = 58
		baseStatHdr.Parent = statsCard
		AnimeTheme.AddHeaderAccent(baseStatHdr, vaultRoseText, {
			X = 10,
			Offset = 2,
			Height = 18,
			ZIndex = 58,
		})
		local baseStatTitle = makeLabel(baseStatHdr, "BASE STATS", UDim2.new(1, -30, 0, 18), UDim2.fromOffset(20, 2), 11, AnimeTheme.Colors.TextSoft, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.3, 59)
		AnimeTheme.ApplyBoldItalicFont(baseStatTitle)
		makeDiamondDivider(statsCard, UDim2.fromOffset(12, 30), UDim2.new(1, -24, 0, 4), vaultStroke, 58)

		local statRows = {
			{ Icon = "Stat_DMG", Title = "BASE DMG", Val = AnimeTheme.FormatCompact(def.BaseDamage), Col = UITheme.Palette.Accents.Red.Light },
			{ Icon = "Stat_HP", Title = "BASE HP", Val = AnimeTheme.FormatCompact(def.BaseHP), Col = Color3.new(1, 1, 1) },
			{ Icon = "Stat_SPD", Title = "BASE SPD", Val = string.format("%.0f", def.BaseSpeed), Col = UITheme.Palette.Accents.Blue.Light },
		}
		for rIdx, sr in ipairs(statRows) do
			local rowY = 42 + (rIdx - 1) * 42
			local rowWell = makeCardFrame(statsCard, "StatRow_" .. sr.Title, UDim2.new(1, -24, 0, 35), UDim2.fromOffset(12, rowY), UITheme.Palette.Surfaces.Shell, UITheme.Palette.Surfaces.CardHover, { EnableHoverSnap = false, ZIndex = 58 })
			AnimeIcons.CreateImage(rowWell, sr.Icon, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(18, 18), DropShadow = false, ZIndex = 59 })
			makeLabel(rowWell, sr.Title, UDim2.new(0.5, -16, 1, 0), UDim2.fromOffset(34, 0), 11, AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.2, 59)
			makeLabel(rowWell, sr.Val, UDim2.new(0.5, -12, 1, 0), UDim2.new(0.5, 0, 0, 0), 16, sr.Col, Enum.TextXAlignment.Right, Enum.Font.BuilderSansExtraBold, 1.6, 59)
		end

		-- Cost Requirement Chips
		makeRequirementTile(
			detailPanel,
			"SecretMatChip",
			UDim2.new(0.5, -19, 0, 44),
			UDim2.fromOffset(16, 250),
			resolveMaterialArtKey(recipe.MaterialId),
			nil,
			formatMaterialName(recipe.MaterialId),
			string.format("%d/%d", matHave, recipe.MaterialCount),
			okMat,
			green,
			58
		)
		makeRequirementTile(
			detailPanel,
			"SecretCoinChip",
			UDim2.new(0.5, -19, 0, 44),
			UDim2.new(0.5, 3, 0, 250),
			"Coin",
			nil,
			"TowerCoin",
			string.format("%s/%s", AnimeTheme.FormatCompact(coinHave), AnimeTheme.FormatCompact(recipe.TowerCoinCost)),
			okCoin,
			gold,
			58
		)

		-- Drop Hint Strip
		local progCard = makeCardFrame(detailPanel, "SecretSourceHint", UDim2.new(1, -32, 0, 26), UDim2.fromOffset(16, 302), UITheme.Palette.Surfaces.InsetDeep, UITheme.Palette.Surfaces.CardHover, { ZIndex = 57, EnableHoverSnap = false })
		makeLabel(progCard, string.format("Also drops rarely from %s Tower Boss Chests!", worldName), UDim2.new(1, -16, 1, 0), UDim2.fromOffset(8, 0), 10, AnimeTheme.Colors.TextSoft, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.1, 58)

		local canEx = okMat and okCoin
		local exCTA = attachSparkCTA(UIComponents.CreateGlossyButton({
			Parent = detailPanel,
			Name = "ExchangeSecretCTA",
			Text = "EXCHANGE SECRET HERO",
			Size = UDim2.new(1, -32, 0, 46),
			Position = UDim2.new(0, 16, 1, -56),
			TextSize = 15,
			Preset = if canEx then "Red" else "DisabledGrey",
			ZIndex = 59,
			OnActivated = function()
				local ok, res = safeInvoke(Remotes.FunctionNames.ExchangeSecretUnit, selectedSecretId)
				if ok and type(res) == "table" then
					UIComponents.ShowToast(res.Message or (if res.Success then "Secret Hero obtained!" else "Failed"), if res.Success then "Success" else "Warning")
					if res.Success and res.Unit then
						WorldStationModalsUI.PlaySummonCutscene(res.Unit.UnitId, "Secret", res.Unit.Potential)
					end
				end
			end,
		}), vaultRose, canEx, canEx)
		if canEx and exCTA.Gradient then
			exCTA.Gradient.Color = ColorSequence.new(UITheme.Palette.Accents.Red.Dark, UITheme.Palette.Accents.Magenta.Dark)
		end
		return
	end

	-- CRAFT MYTHICAL MODE: Unified Right Synthesis Stage (Top Alchemy Ring + Bottom Fodder Bag)
	local recipe = craftMap[selectedCraftSeries]
	local resDef = if recipe then GameConfig.Units[recipe.ResultUnitId] else nil

	local rightStage = makeCardFrame(body, "SynthesisAltarPanel", detailPanelSize, detailPanelPos, AnimeTheme.Colors.InkDeep, AnimeTheme.Colors.AccentCyan, { EnableHoverSnap = false, ZIndex = 54, SpotlightAlpha = 0.86 })

	-- Empty State when no CraftRecipes configured (never render an empty dead box!)
	if not recipe or not resDef then
		local emptyRing = Instance.new("ImageLabel")
		emptyRing.AnchorPoint = Vector2.new(0.5, 0.5)
		emptyRing.Position = UDim2.fromScale(0.5, 0.34)
		emptyRing.Size = UDim2.fromOffset(170, 170)
		emptyRing.BackgroundTransparency = 1
		emptyRing.Image = VFXAssets.Textures.Circle_30
		emptyRing.ImageColor3 = cyan
		emptyRing.ImageTransparency = 0.62
		emptyRing.ZIndex = 55
		emptyRing.Parent = rightStage

		AnimeIcons.CreateImage(rightStage, "Summon_ShopMythic", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.34),
			Size = UDim2.fromOffset(64, 64),
			DropShadow = false,
			ZIndex = 56,
		})
		makeLabel(rightStage, "MYTHICAL SYNTHESIS ALTAR", UDim2.new(1, -32, 0, 22), UDim2.new(0, 16, 0.58, 0), 17, gold, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.8, 56)
		local hint = makeLabel(
			rightStage,
			string.format("No Craft Recipes are configured in GameConfig yet.\nUnlocked Mythical Fodders Ready in Bag: %d", #mythicals),
			UDim2.new(1, -48, 0, 36),
			UDim2.new(0, 24, 0.58, 26),
			11,
			AnimeTheme.Colors.TextSoft,
			Enum.TextXAlignment.Center,
			UITheme.Fonts.Secondary,
			1.2,
			56
		)
		hint.TextWrapped = true

		UIComponents.CreateGlossyButton({
			Parent = rightStage,
			Name = "JumpSecretVaultBtn",
			Text = "OPEN SECRET EXCHANGE (SUKUNA / SAITAMA)",
			Size = UDim2.new(0.68, 0, 0, 42),
			Position = UDim2.new(0.16, 0, 1, -60),
			TextSize = 12,
			Preset = "Red",
			ZIndex = 58,
			OnActivated = function()
				selectedCraftMode = "Secret"
				applyStationThemeToShell("Craft")
				refreshStationContent("Craft", true)
			end,
		})
		return
	end

	local sInfo = seriesInfoMap[selectedCraftSeries]
	local worldName = if sInfo then tostring(sInfo.DisplayName) else selectedCraftSeries
	local reqFodders = recipe.RequiredMythicalCount or 4
	local curMat = matsMap[recipe.RequiredMaterialId] or 0
	local okFodder = #selectedList == reqFodders
	local okMat = curMat >= recipe.RequiredMaterialCount
	local okCoin = coinHave >= recipe.TowerCoinCost

	-- Top Orbital Synthesis Ring (Target Hero centered + 4 Sacrifice Sockets flanking)
	AnimeIcons.CreateImage(rightStage, "Summon_RadialGlow", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 82),
		Size = UDim2.fromOffset(210, 170),
		Tint = cyan,
		ImageTransparency = 0.50,
		DropShadow = false,
		ZIndex = 54,
	})
	for rIdx, ringSpec in ipairs({ { Size = 128, Trans = 0.45 }, { Size = 166, Trans = 0.72 } }) do
		local ringBg = Instance.new("Frame")
		ringBg.Name = "SynthesisOrbitalRing_" .. rIdx
		ringBg.AnchorPoint = Vector2.new(0.5, 0.5)
		ringBg.Position = UDim2.new(0.5, 0, 0, 74)
		ringBg.Size = UDim2.fromOffset(ringSpec.Size, ringSpec.Size)
		ringBg.BackgroundTransparency = 1
		ringBg.BorderSizePixel = 0
		ringBg.ZIndex = 55
		ringBg.Parent = rightStage
		AnimeTheme.AddCorner(ringBg, UDim.new(0.5, 0))
		AnimeTheme.AddGlassStroke(ringBg, cyan, 1.6, ringSpec.Trans)
	end

	local rigSlot = AnimeTheme.CreateSlotCard(
		rightStage,
		UDim2.fromOffset(108, 108),
		UDim2.new(0.5, -54, 0, 18),
		UITheme.RarityColors.Craft.Stroke,
		57,
		UITheme.RarityColors.Craft.BgTop,
		{ IsRainbow = true, PhaseDeg = 0, EnableHoverSnap = true }
	)
	PortraitAndIconRenderer.AttachFullBodyInspectorRig(rigSlot.Inner, resDef.Id, false, "S")
	UIComponents.BindHoverTooltip(rigSlot.Root, function()
		return buildUnitTooltipSpec(rigSlot.Root, resDef.Id)
	end)

	makeLabel(rightStage, string.upper(resDef.Name), UDim2.new(0.5, 0, 0, 20), UDim2.new(0.25, 0, 0, 130), 15, gold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 1.8, 58)
	makeLabel(rightStage, string.upper(worldName) .. " SYNTHESIS", UDim2.new(0.5, 0, 0, 14), UDim2.new(0.25, 0, 0, 150), 10, if sInfo and sInfo.Color then sInfo.Color else cyan, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.2, 58)

	-- 4 Orbital Fodder Sockets flanking the central ring (2 left, 2 right)
	local orbitalPos = {
		UDim2.fromOffset(32, 24),
		UDim2.fromOffset(32, 92),
		UDim2.new(1, -92, 0, 24),
		UDim2.new(1, -92, 0, 92),
	}
	for sIdx = 1, reqFodders do
		local pos = orbitalPos[sIdx] or UDim2.fromOffset(32 + (sIdx - 1) * 64, 24)
		local guid = selectedList[sIdx]
		local pickedUnit = if guid and profile and profile.Units then profile.Units[guid] else nil
		local sockBtn = Instance.new("TextButton")
		sockBtn.Name = "FodderSocket_" .. sIdx
		sockBtn.Position = pos
		sockBtn.Size = UDim2.fromOffset(60, 56)
		sockBtn.BackgroundColor3 = if pickedUnit then UITheme.Palette.Surfaces.Inset else AnimeTheme.Colors.Ink
		sockBtn.BackgroundTransparency = 0.04
		sockBtn.BorderSizePixel = 0
		sockBtn.AutoButtonColor = false
		sockBtn.Text = ""
		sockBtn.ZIndex = 57
		sockBtn.Parent = rightStage
		AnimeTheme.AddCorner(sockBtn, UDim.new(0, 9))
		AnimeTheme.AddGlassStroke(sockBtn, if pickedUnit then green else UITheme.Palette.Surfaces.Divider, 1.4, 0.15)

		if pickedUnit then
			local pFrame = Instance.new("Frame")
			pFrame.AnchorPoint = Vector2.new(0.5, 0.5)
			pFrame.Position = UDim2.fromScale(0.5, 0.5)
			pFrame.Size = UDim2.fromOffset(40, 40)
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
			makeLabel(sockBtn, "+", UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 8), 16, AnimeTheme.Colors.TextFaint, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.0, 58)
			makeLabel(sockBtn, "MYTH", UDim2.new(1, 0, 0, 12), UDim2.fromOffset(0, 32), 8, AnimeTheme.Colors.TextFaint, Enum.TextXAlignment.Center, Enum.Font.BuilderSansBold, 1.0, 58)
		end
	end

	-- Mid Cost Chips
	makeRequirementTile(rightStage, "CraftMatChip", UDim2.new(0.5, -16, 0, 42), UDim2.fromOffset(12, 170), resolveMaterialArtKey(recipe.RequiredMaterialId), nil, formatMaterialName(recipe.RequiredMaterialId), string.format("%d/%d", curMat, recipe.RequiredMaterialCount), okMat, green, 57)
	makeRequirementTile(rightStage, "CraftCoinChip", UDim2.new(0.5, -16, 0, 42), UDim2.new(0.5, 4, 0, 170), "Coin", nil, "TowerCoin", string.format("%s/%s", AnimeTheme.FormatCompact(coinHave), AnimeTheme.FormatCompact(recipe.TowerCoinCost)), okCoin, gold, 57)

	-- Bottom Horizontal Mythical Fodder Tray + Full Non-Truncating Auto-Pick Button
	local trayCard = makeCardFrame(rightStage, "FodderTrayCard", UDim2.new(1, -24, 0, 114), UDim2.fromOffset(12, 220), UITheme.Palette.Surfaces.InsetDeep, UITheme.Palette.Surfaces.Divider, { EnableHoverSnap = false, ZIndex = 56 })
	makeLabel(trayCard, string.format("MYTHICAL FODDERS (%d/%d)", #selectedList, reqFodders), UDim2.new(1, -118, 0, 20), UDim2.fromOffset(10, 5), 11, gold, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.4, 57)

	UIComponents.CreateGlossyButton({
		Parent = trayCard,
		Name = "AutoPickFoddersBtn",
		Text = "AUTO-PICK",
		Size = UDim2.fromOffset(96, 22),
		Position = UDim2.new(1, -104, 0, 4),
		TextSize = 10,
		Preset = if #mythicals > 0 then "Cyan" else "DisabledGrey",
		ZIndex = 58,
		OnActivated = function()
			if #mythicals == 0 then
				UIComponents.ShowToast("No unlocked Mythical Heroes to pick!", "Warning")
				return
			end
			selectedCraftFodders = {}
			local pickedCount = 0
			for _, mu in ipairs(mythicals) do
				if pickedCount >= reqFodders then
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
	bagScroll.Position = UDim2.fromOffset(6, 30)
	bagScroll.Size = UDim2.new(1, -12, 1, -34)
	bagScroll.BackgroundTransparency = 1
	bagScroll.BorderSizePixel = 0
	bagScroll.ScrollBarThickness = 4
	bagScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	bagScroll.CanvasSize = UDim2.new()
	bagScroll.ZIndex = 57
	bagScroll.Parent = trayCard
	AnimeTheme.StyleScrollingFrame(bagScroll)

	if #mythicals == 0 then
		makeLabel(bagScroll, "No unlocked Mythical Heroes available in bag. Summon Mythicals or unlock them in Units tab.", UDim2.new(1, -16, 1, -6), UDim2.fromOffset(8, 2), 11, AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.2, 58).TextWrapped = true
	else
		local bagLayout = Instance.new("UIListLayout")
		bagLayout.FillDirection = Enum.FillDirection.Horizontal
		bagLayout.SortOrder = Enum.SortOrder.LayoutOrder
		bagLayout.Padding = UDim.new(0, 6)
		bagLayout.Parent = bagScroll

		for idx, u in ipairs(mythicals) do
			local def = GameConfig.Units[u.UnitId]
			if def then
				local isPicked = selectedCraftFodders[u.GUID] == true
				local tile = makeCardFrame(
					bagScroll,
					u.GUID,
					UDim2.fromOffset(108, 72),
					UDim2.new(),
					if isPicked then UITheme.Palette.Surfaces.Panel else AnimeTheme.Colors.InkCard,
					if isPicked then green else UITheme.RarityColors.Mythical.Stroke,
					{ IsRainbow = not isPicked, PhaseDeg = (idx - 1) * 65, EnableHoverSnap = true, ZIndex = 58 }
				)
				tile.LayoutOrder = idx

				local port = Instance.new("Frame")
				port.Position = UDim2.fromOffset(6, 10)
				port.Size = UDim2.fromOffset(36, 36)
				port.BackgroundTransparency = 1
				port.ZIndex = 59
				port.Parent = tile
				pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, port, u.UnitId, false)

				makeLabel(tile, def.Name, UDim2.new(1, -48, 0, 16), UDim2.fromOffset(45, 7), 10, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 1.3, 59)
				makeLabel(tile, "Pot: " .. u.Potential, UDim2.new(1, -48, 0, 14), UDim2.fromOffset(45, 24), 9, UITheme.PotentialColors[u.Potential] or AnimeTheme.Colors.TextSoft, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.1, 59)
				makeLabel(tile, if isPicked then "✓ PICKED" else "PICK", UDim2.new(1, -10, 0, 14), UDim2.new(0, 5, 1, -17), 9, if isPicked then green else AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.1, 59)

				local hit = Instance.new("TextButton")
				hit.Size = UDim2.fromScale(1, 1)
				hit.BackgroundTransparency = 1
				hit.Text = ""
				hit.ZIndex = 62
				hit.Parent = tile
				hit.Activated:Connect(function()
					if isPicked then
						selectedCraftFodders[u.GUID] = nil
					else
						if #selectedList >= reqFodders then
							UIComponents.ShowToast(string.format("Already selected %d Mythical Heroes!", reqFodders), "Warning")
							return
						end
						selectedCraftFodders[u.GUID] = true
					end
					refreshStationContent("Craft")
				end)
			end
		end
	end

	local canCraft = okFodder and okMat and okCoin
	attachSparkCTA(UIComponents.CreateGlossyButton({
		Parent = rightStage,
		Name = "CraftMythicalCTA",
		Text = string.format("CRAFT MYTHICAL HERO (%d/%d FODDER)", #selectedList, reqFodders),
		Size = UDim2.new(1, -24, 0, 44),
		Position = UDim2.new(0, 12, 1, -54),
		TextSize = 14,
		Preset = if canCraft then "Gold" else "DisabledGrey",
		ZIndex = 59,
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
	}), gold, canCraft, canCraft)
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

local ANVIL_CLINK_IDS: { string } = VFXAssets.AnvilClinkSoundIds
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
	stage.BackgroundColor3 = Color3.new(1, 1, 1)
	stage.BackgroundTransparency = 0.08
	stage.BorderSizePixel = 0
	stage.ClipsDescendants = true
	stage.ZIndex = 53
	stage.Parent = parent
	AnimeTheme.AddCorner(stage, UDim.new(0, 12))
	AnimeTheme.AddGlassStroke(stage, UITheme.Palette.Accents.Gold.Base, 1.0, 0.55)

	local bgGrad = Instance.new("UIGradient")
	bgGrad.Rotation = 90
	bgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, UITheme.Palette.Surfaces.PanelRaised),
		ColorSequenceKeypoint.new(0.50, UITheme.Palette.Surfaces.Shell),
		ColorSequenceKeypoint.new(1.0, UITheme.Palette.Surfaces.InsetDeep),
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
	hearthGlow.ImageColor3 = UITheme.Palette.Accents.Red.Base
	hearthGlow.ImageTransparency = 0.52
	hearthGlow.ZIndex = 54
	hearthGlow.Parent = stage

	local vividFireSeq = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, UITheme.Palette.Accents.Bronze.Base),
		ColorSequenceKeypoint.new(0.5, UITheme.Palette.Accents.Gold.Base),
		ColorSequenceKeypoint.new(1.0, UITheme.Palette.Text.Bright),
	})
	local whiteHotSeq = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, UITheme.Palette.Accents.Gold.Base),
		ColorSequenceKeypoint.new(1.0, UITheme.Palette.Text.Bright),
	})

	local outer = VFXAssets.GetFlipbook("FB_Fire_4_2")
	local core = VFXAssets.GetFlipbook("FB_Fire_1_2")
	local side = VFXAssets.GetFlipbook("FB_Fire_15")
	local fbOuterId = if outer then outer.Id else ""
	local fbCoreId = if core then core.Id else fbOuterId
	local fbSideId = if side then side.Id else fbCoreId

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
	vp.Ambient = UITheme.Palette.Accents.Bronze.Base
	vp.LightColor = UITheme.Palette.Accents.Gold.Light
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
	createSmithyPart(worldModel, "AnvilStump", Vector3.new(1.5, 2.0, 2.0), CFrame.new(0, -0.75, 0) * CFrame.Angles(0, 0, math.pi * 0.5), UITheme.Palette.Surfaces.PanelRaised, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	createSmithyPart(worldModel, "AnvilStumpCollar", Vector3.new(0.22, 2.06, 2.06), CFrame.new(0, -0.22, 0) * CFrame.Angles(0, 0, math.pi * 0.5), UITheme.Palette.Surfaces.CardHover, Enum.Material.Metal, Enum.PartType.Cylinder)
	createSmithyPart(worldModel, "AnvilBase", Vector3.new(2.20, 0.34, 1.35), CFrame.new(0, 0.08, 0), UITheme.Palette.Surfaces.PanelRaised, Enum.Material.Metal)
	createSmithyPart(worldModel, "AnvilWaist", Vector3.new(1.38, 0.38, 0.88), CFrame.new(0, 0.38, 0), UITheme.Palette.Surfaces.Card, Enum.Material.Metal)
	createSmithyPart(worldModel, "AnvilTopBody", Vector3.new(2.48, 0.46, 1.18), CFrame.new(0, 0.74, 0), UITheme.Palette.Surfaces.Divider, Enum.Material.Metal)
	createSmithyPart(worldModel, "AnvilFacePlate", Vector3.new(2.38, 0.08, 1.10), CFrame.new(0, 0.99, 0), UITheme.Palette.Surfaces.Edge, Enum.Material.Metal)
	createSmithyPart(worldModel, "AnvilHorn", Vector3.new(1.05, 0.30, 0.62), CFrame.new(-1.55, 0.80, 0) * CFrame.Angles(0, 0, math.rad(7)), UITheme.Palette.Surfaces.Edge, Enum.Material.Metal)
	createSmithyPart(worldModel, "AnvilHeel", Vector3.new(0.55, 0.30, 0.88), CFrame.new(1.35, 0.80, 0), UITheme.Palette.Surfaces.Divider, Enum.Material.Metal)

	-- Crisp Detailed Forged Gear Workpiece centered right on the Anvil Face Plate (Y = 1.07)
	local wpPos = Vector3.new(-0.08, 1.07, 0.02)
	local wpAngle = CFrame.Angles(0, math.rad(-14), 0)
	local wpBlade = createSmithyPart(worldModel, "SwordBladeOuter", Vector3.new(1.56, 0.07, 0.34), CFrame.new(wpPos), AnimeTheme.Colors.TextSecondary, Enum.Material.Metal)
	local wpHotCore = createSmithyPart(worldModel, "SwordMoltenCore", Vector3.new(1.36, 0.09, 0.14), CFrame.new(wpPos), UITheme.Palette.Accents.Red.Base, Enum.Material.Neon)
	local wpTip = createSmithyPart(worldModel, "SwordTip", Vector3.new(0.28, 0.07, 0.24), CFrame.new(wpPos), AnimeTheme.Colors.TextSecondary, Enum.Material.Metal)
	local wpGuard = createSmithyPart(worldModel, "SwordCrossguard", Vector3.new(0.16, 0.14, 0.72), CFrame.new(wpPos), UITheme.Palette.Accents.Bronze.Base, Enum.Material.Metal)
	local wpGrip = createSmithyPart(worldModel, "SwordGrip", Vector3.new(0.46, 0.11, 0.16), CFrame.new(wpPos), UITheme.Palette.Accents.Bronze.Dark, Enum.Material.SmoothPlastic)
	local wpPommel = createSmithyPart(worldModel, "SwordPommel", Vector3.new(0.22, 0.14, 0.24), CFrame.new(wpPos), UITheme.Palette.Accents.Bronze.Base, Enum.Material.Metal)

	local function applyWorkpieceVisual(slot: Types.EquipmentSlot, tier: number)
		local tVis = TIER_VISUALS[tier] or TIER_VISUALS[1]
		local steelTint = if tier == 3 then UITheme.Palette.Accents.Bronze.Light elseif tier == 2 then UITheme.Palette.Accents.Purple.Light else AnimeTheme.Colors.TextSoft
		local moltenCol = UITheme.Palette.Accents.Red.Base:Lerp(tVis.Color, 0.38)
		wpHotCore.Color = moltenCol
		if slot == "Necklace" then
			wpBlade.Shape = Enum.PartType.Cylinder
			wpBlade.Size = Vector3.new(0.10, 0.86, 0.86)
			wpBlade.Color = AnimeTheme.Colors.SlateEdge:Lerp(tVis.Color, 0.28)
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
			wpTip.Color = AnimeTheme.Colors.AccentGold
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

		local OBSIDIAN_IRON = UITheme.Palette.Surfaces.PanelRaised
		local STEEL_DARK    = UITheme.Palette.Surfaces.Divider
		local STEEL_BRIGHT  = UITheme.Palette.Accents.Silver.Dark
		local FORGE_GOLD    = UITheme.Palette.Accents.Bronze.Base
		local BRONZE_WARM   = UITheme.Palette.Accents.Gold.Dark
		local EMBER_ORANGE  = UITheme.Palette.Accents.Red.Base
		local EMBER_CORE    = UITheme.Palette.Accents.Gold.Base
		local HARDWOOD      = UITheme.Palette.Surfaces.Card
		local LEATHER_A     = UITheme.Palette.Surfaces.Inset
		local LEATHER_B     = UITheme.Palette.Surfaces.Panel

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
					addHPart("Rivet", Vector3.new(0.08, 0.08, 0.08), CFrame.new(sx, HY + ry, rz), UITheme.Palette.Accents.Bronze.Light, Enum.Material.Metal, Enum.PartType.Ball)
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
	local impactFlashBall = createSmithyPart(worldModel, "ImpactContactFlash", Vector3.new(0.2, 0.14, 0.2), CFrame.new(contactTarget), UITheme.Palette.Accents.Gold.Light, Enum.Material.Neon, Enum.PartType.Ball)
	impactFlashBall.Transparency = 1
	local impactFlashRing = createSmithyPart(worldModel, "ImpactContactRing", Vector3.new(0.3, 0.03, 0.3), CFrame.new(contactTarget), UITheme.Palette.Accents.Bronze.Base, Enum.Material.Neon, Enum.PartType.Cylinder)
	impactFlashRing.Transparency = 1

	local SPARK3D_COUNT = 8
	local sparks3D: { { Part: Part, Vel: Vector3 } } = {}
	for i = 1, SPARK3D_COUNT do
		local sp = createSmithyPart(worldModel, "Impact3DSpark_" .. tostring(i), Vector3.new(0.06, 0.06, 0.14), CFrame.new(contactTarget), if (i % 2 == 0) then UITheme.Palette.Text.Primary else UITheme.Palette.Accents.Bronze.Base, Enum.Material.Neon)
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
	LivingUIMotion.AttachAmbientBokeh(stage, UITheme.Palette.Accents.Bronze.Base, 16)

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
	sparkRing.ImageColor3 = UITheme.Palette.Accents.Gold.Base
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
	strikeStar.ImageColor3 = UITheme.Palette.Accents.Gold.Base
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
		AnimeTheme.EmitSparkBurst(impactAnchor, UITheme.Palette.Accents.Gold.Base)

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
	statusBadge.BackgroundColor3 = UITheme.Palette.Surfaces.Void
	statusBadge.BackgroundTransparency = 0.14
	statusBadge.BorderSizePixel = 0
	statusBadge.ZIndex = 59
	statusBadge.Parent = stage
	AnimeTheme.AddCorner(statusBadge, UDim.new(0.5, 0))
	AnimeTheme.AddGlassStroke(statusBadge, UITheme.Palette.Accents.Red.Base, 1.0, 0.3)
	local tierInitCfg = GameConfig.Forge.MaterialTiers[initTier]
	local tmplInit = if tierInitCfg and tierInitCfg.Templates then tierInitCfg.Templates[initSlot] else nil
	local baseCaption = if tmplInit then string.upper(tmplInit.Name) else "ANVIL"
	local stageTag = makeLabel(statusBadge, baseCaption, UDim2.fromScale(1, 1), UDim2.new(), 10, UITheme.Palette.Accents.Gold.Base, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.3, 60)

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
		-- Same as the soul crystal: the hammer viewport outlives the modal, so it
		-- used to re-pose 60 of its 84 parts every frame with the forge closed.
		if not isOnScreen(stage) then
			return
		end
		local now = os.clock()

		if craftAnimClock >= 0 then
			craftAnimClock += dt
			if craftAnimClock >= TOTAL_SEQ_SEC then
				craftAnimClock = -1.0
				stageTag.Text = baseCaption
				local tVis = TIER_VISUALS[selectedForgeTier] or TIER_VISUALS[1]
				wpHotCore.Color = UITheme.Palette.Accents.Red.Base:Lerp(tVis.Color, 0.38)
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
					wpHotCore.Color = UITheme.Palette.Text.Primary
					playAnvilSpark(if strikeIdx == 3 then 1.50 else 1.05)
					playAnvilClinkSfx(strikeIdx)
				elseif localT < 0.44 then
					local tVis = TIER_VISUALS[selectedForgeTier] or TIER_VISUALS[1]
					wpHotCore.Color = UITheme.Palette.Accents.Red.Base:Lerp(tVis.Color, 0.38)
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
		local pr = if selectedForgeTab == tId then UITheme.ButtonPresets.Gold else UITheme.ButtonPresets.DarkTab
		btnHandle.Gradient.Color = ColorSequence.new(pr.Top, pr.Bottom)
		if btnHandle.Label then
			btnHandle.Label.TextColor3 = pr.TextColor
		end
	end
	if forgeLvBadgeLabel then
		forgeLvBadgeLabel.Text = string.format("Lv.%d (+%d%%)", forgeLv, bonusPct)
	end
	if forgeCoinLabel then
		forgeCoinLabel.Text = if coinHave >= 1000000 then AnimeTheme.FormatCompact(coinHave) else AnimeTheme.FormatNumber(coinHave)
	end
	if forgeGemLabel then
		forgeGemLabel.Text = if gemHave >= 1000000 then AnimeTheme.FormatCompact(gemHave) else AnimeTheme.FormatNumber(gemHave)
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

		-- Slot Filter Tabs (ALL / WEAPONS / NECKLACES / RELICS)
		local filterRow = Instance.new("Frame")
		filterRow.Position = UDim2.fromOffset(8, 8)
		filterRow.Size = UDim2.new(1, -16, 0, 28)
		filterRow.BackgroundTransparency = 1
		filterRow.ZIndex = 56
		filterRow.Parent = leftPanel
		for fIdx, fMode in ipairs({ "All", "Weapon", "Necklace", "Relic" } :: { "All" | Types.EquipmentSlot }) do
			UIComponents.CreateGlossyButton({
				Parent = filterRow,
				Text = if fMode == "All" then "ALL" elseif fMode == "Weapon" then "WEAPONS" elseif fMode == "Necklace" then "NECKLACES" else "RELICS",
				Size = UDim2.new(0.25, -3, 1, 0),
				Position = UDim2.new((fIdx - 1) * 0.25, (fIdx - 1) * 2, 0, 0),
				TextSize = 10,
				Preset = if selectedForgeCatalogFilter == fMode then "Gold" else "DarkTab",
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
				for mId, need in pairs(tCfg.CraftMaterials :: { [string]: number }) do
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
						card.BackgroundColor3 = if isSel then UITheme.Palette.Surfaces.CardHover else UITheme.Palette.Surfaces.Card
						card.BackgroundTransparency = if isSel then 0.10 else 0.24
						card.BorderSizePixel = 0
						card.AutoButtonColor = false
						card.Text = ""
						card.ZIndex = 56
						card.Parent = itemScroll
						AnimeTheme.AddCorner(card, UDim.new(0, 10))

						local st = Instance.new("UIStroke")
						st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
						st.LineJoinMode = Enum.LineJoinMode.Round
						st.Color = if isSel then UITheme.Palette.Accents.Gold.Base else UITheme.StrokePresets.Hairline.Color
						st.Thickness = if isSel then 1.5 else 1.0
						st.Transparency = if isSel then 0.10 else 0.45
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
						makeLabel(card, string.format("+%d %s", scaledStat, SLOT_STAT_TAGS[slot] or "STAT"), UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 68), 10, AnimeTheme.Colors.TextGreen, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.1, 57)

						local statusText = if not unlocked
							then string.format("LOCKED (LV.%d • F%d)", tCfg.RequiredForgeLevel, tCfg.RequiredTowerFloor)
							elseif matsOk then vis.Tag .. " • READY"
							else vis.Tag
						local statusCol = if not unlocked
							then AnimeTheme.Colors.TextRed
							elseif matsOk then AnimeTheme.Colors.TextGreen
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

		local headerCard = makeCardFrame(rightPanel, "SelectedForgeItemCard", UDim2.new(1, -16, 0, 108), UDim2.fromOffset(8, 8), AnimeTheme.Colors.Ink, vis.Color, { Iridescent = (selectedForgeTier == 3), ZIndex = 56, EnableHoverSnap = false })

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
		makeLabel(headerCard, string.format("+%d %s", scaledBase, SLOT_STAT_TAGS[selectedForgeSlot] or "STAT"), UDim2.new(1, -100, 0, 18), UDim2.fromOffset(92, 58), 13, AnimeTheme.Colors.TextGreen, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.3, 57)
		makeLabel(headerCard, if selectedForgeSlot == "Necklace" then "Necklace | +Passive" else "Weapon | +0..+7", UDim2.new(1, -100, 0, 16), UDim2.fromOffset(92, 79), 11, AnimeTheme.Colors.TextSoft, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.1, 57)

		makeLabel(rightPanel, "MATERIALS", UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 124), 11, AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.2, 56)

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
		local coinChip = makeCraftCostChip(matListHost, UDim2.new(1, 0, 0, 44), UDim2.new(), "Coin", AnimeTheme.Colors.AccentGold, "Tower Coins", string.format("%s / %s", AnimeTheme.FormatCompact(coinHave), AnimeTheme.FormatCompact(tierCfg.TowerCoinCost)), okCoin, AnimeTheme.Colors.AccentGold, 57)
		coinChip.LayoutOrder = 1

		local matNames: { string } = {}
		for matId in pairs(tierCfg.CraftMaterials :: { [string]: number }) do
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
			local catDef = ItemCatalog.Get(matId)
			local matDisplayName = if catDef then catDef.Name else string.gsub(matId, "(%l)(%u)", "%1 %2")
			local matIconKey = if catDef then catDef.IconKey else ("Item_" .. matId)
			local oreChip = makeCraftCostChip(matListHost, UDim2.new(1, 0, 0, 44), UDim2.new(), matIconKey, vis.Color, matDisplayName, string.format("%s / %s", AnimeTheme.FormatCompact(have), AnimeTheme.FormatCompact(need)), met, AnimeTheme.Colors.TextGreen, 57)
			oreChip.LayoutOrder = mIdx + 1
		end

		local bonusCard = makeCardFrame(rightPanel, "ForgeMasterySummary", UDim2.new(1, -16, 0, 74), UDim2.new(0, 8, 1, -142), UITheme.Palette.Surfaces.Inset, UITheme.StrokePresets.Hairline.Color, { ZIndex = 56, EnableHoverSnap = false })
		local lvBonusPct = math.floor((forgeLv - 1) * GameConfig.Forge.ForgeLevelStatBonusPerLevel * 100 + 0.5)
		makeLabel(bonusCard, "SMITHY MASTERY", UDim2.new(1, -20, 0, 16), UDim2.fromOffset(10, 8), 10, UITheme.Palette.Text.Muted, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 0, 57)
		makeLabel(bonusCard, string.format("Forge Lv.%d   •   +%d%% Forged Base Stat", forgeLv, lvBonusPct), UDim2.new(1, -20, 0, 20), UDim2.fromOffset(10, 26), 12, UITheme.Palette.Accents.Gold.Light, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 0, 57)
		makeLabel(bonusCard, string.format("Forging grants +%d Forge XP & supports +0 → +7 Enhance.", tierCfg.ForgeXP), UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 48), 11, UITheme.Palette.Text.Secondary, Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 0, 57)

		if not unlocked then
			local lockBanner = makeCardFrame(rightPanel, "ForgeLockNotice", UDim2.new(1, -16, 0, 30), UDim2.new(0, 8, 1, -176), UITheme.Palette.Surfaces.Inset, UITheme.Palette.Accents.Red.Base, { ZIndex = 56, EnableHoverSnap = false })
			AnimeIcons.CreateImage(lockBanner, "Icon_LockClosed", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(14, 14), Tint = AnimeTheme.Colors.TextRed, DropShadow = false, ZIndex = 57 })
			makeLabel(lockBanner, string.format("Requires Forge Lv.%d & Floor %d", tierCfg.RequiredForgeLevel, tierCfg.RequiredTowerFloor), UDim2.new(1, -34, 1, 0), UDim2.fromOffset(28, 0), 11, UITheme.Palette.Accents.Red.Light, Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 0, 57)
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
			Preset = if canForge then "Gold" else "DisabledGrey",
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

		for idx, fMode in ipairs({ "All", "Weapon", "Necklace", "Relic" } :: { "All" | Types.EquipmentSlot }) do
			UIComponents.CreateGlossyButton({
				Parent = leftPanel,
				Text = if fMode == "All" then "ALL" elseif fMode == "Weapon" then "WEAPONS" elseif fMode == "Necklace" then "NECKLACES" else "RELICS",
				Size = UDim2.new(0.25, -6, 0, 28),
				Position = UDim2.new((idx - 1) * 0.25, 6 + (idx - 1) * 2, 0, 8),
				TextSize = 10,
				Preset = if selectedEnhanceSlotFilter == fMode then "Gold" else "DarkTab",
				OnActivated = function()
					selectedEnhanceSlotFilter = fMode
					refreshStationContent("Forge", true)
				end,
			})
		end

		local eqScroll = Instance.new("ScrollingFrame")
		eqScroll.Position = UDim2.fromOffset(8, 44)
		eqScroll.Size = UDim2.new(1, -16, 1, -52)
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
		table.sort(eqList, function(a: Types.EquipmentInstance, b: Types.EquipmentInstance)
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
			local row = Instance.new("TextButton")
			row.Name = eq.GUID
			row.LayoutOrder = idx
			row.Size = UDim2.new(1, -6, 0, 56)
			row.BackgroundColor3 = if isSel then UITheme.Palette.Surfaces.CardHover else UITheme.Palette.Surfaces.Card
			row.BackgroundTransparency = if isSel then 0.10 else 0.24
			row.BorderSizePixel = 0
			row.AutoButtonColor = false
			row.Text = ""
			row.ZIndex = 56
			row.Parent = eqScroll
			AnimeTheme.AddCorner(row, UDim.new(0, 10))
			local rowStroke = Instance.new("UIStroke")
			rowStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			rowStroke.Color = if isSel then UITheme.Palette.Accents.Gold.Base else UITheme.StrokePresets.Hairline.Color
			rowStroke.Thickness = if isSel then 1.4 else 1.0
			rowStroke.Transparency = if isSel then 0.12 else 0.45
			rowStroke.Parent = row

			local iconWell = Instance.new("Frame")
			iconWell.AnchorPoint = Vector2.new(0, 0.5)
			iconWell.Position = UDim2.new(0, 8, 0.5, 0)
			iconWell.Size = UDim2.fromOffset(40, 40)
			iconWell.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
			iconWell.BorderSizePixel = 0
			iconWell.ZIndex = 57
			iconWell.Parent = row
			AnimeTheme.AddCorner(iconWell, UDim.new(0, 8))
			AnimeTheme.AddGlassStroke(iconWell, vis.Color, 1.0, 0.45)
			AnimeIcons.CreateImage(iconWell, AnimeIcons.GetEquipArtKey(eq.EquipId, eq.Slot, tier), {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(32, 32),
				DropShadow = false,
				ZIndex = 58,
			})

			makeLabel(row, string.format("%s (+%d)", getEquipDisplayName(eq), eq.EnhanceLevel), UDim2.new(1, -132, 0, 20), UDim2.fromOffset(56, 8), 13, UITheme.Palette.Text.Primary, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 0, 57)
			makeLabel(row, string.format("%s  •  +%s %s", vis.Tag, AnimeTheme.FormatNumber(math.floor(StatCalculator.GetEnhancedGearStat(eq.BonusStatValue, eq.EnhanceLevel) + 0.5)), SLOT_STAT_TAGS[eq.Slot] or ""), UDim2.new(1, -132, 0, 16), UDim2.fromOffset(56, 30), 11, UITheme.Palette.Text.Secondary, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 0, 57)

			local pickTag = makeLabel(row, if isSel then "SELECTED" else "SELECT", UDim2.fromOffset(68, 26), UDim2.new(1, -76, 0.5, -13), 10, if isSel then UITheme.Palette.Accents.Gold.Light else UITheme.Palette.Text.Muted, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 0, 57)
			pickTag.BackgroundTransparency = if isSel then 0.2 else 0.45
			pickTag.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
			AnimeTheme.AddCorner(pickTag, UDim.new(0, 6))

			row.Activated:Connect(function()
				selectedEnhanceEquipGUID = eq.GUID
				refreshStationContent("Forge", true)
			end)
		end

		local selEq = if profile and selectedEnhanceEquipGUID then profile.Equipments[selectedEnhanceEquipGUID] else nil
		if not selEq then
			makeLabel(rightPanel, "Forge or select a Weapon, Necklace, or Relic to enhance (+0 → +7).", UDim2.fromScale(1, 1), UDim2.new(), 14, UITheme.Colors.TextMuted, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 0)
			return
		end

		local tier = math.clamp(math.floor(selEq.Tier or 1), 1, 3)
		local vis = TIER_VISUALS[tier] or TIER_VISUALS[1]
		local curLv = math.clamp(selEq.EnhanceLevel or 0, 0, GameConfig.ServerLimits.MaxEnhanceLevel)
		local maxEnh = GameConfig.ServerLimits.MaxEnhanceLevel
		local curStat = math.floor(StatCalculator.GetEnhancedGearStat(selEq.BonusStatValue, curLv) + 0.5)
		local nextStat = if curLv < maxEnh then math.floor(StatCalculator.GetEnhancedGearStat(selEq.BonusStatValue, curLv + 1) + 0.5) else curStat
		local statTag = SLOT_STAT_TAGS[selEq.Slot] or "STAT"

		-- Rich Inspector Hero Card (eliminates giant empty black panel)
		local heroCard = makeCardFrame(rightPanel, "EnhanceHeroCard", UDim2.new(1, -24, 0, 124), UDim2.fromOffset(12, 12), UITheme.Palette.Surfaces.Card, UITheme.StrokePresets.Hairline.Color, { ZIndex = 56, EnableHoverSnap = false })
		local heroSlot = Instance.new("Frame")
		heroSlot.Position = UDim2.fromOffset(14, 16)
		heroSlot.Size = UDim2.fromOffset(92, 92)
		heroSlot.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
		heroSlot.BorderSizePixel = 0
		heroSlot.ZIndex = 57
		heroSlot.Parent = heroCard
		AnimeTheme.AddCorner(heroSlot, UDim.new(0, 10))
		AnimeTheme.AddGlassStroke(heroSlot, vis.Color, 1.2, 0.30)
		AnimeIcons.CreateImage(heroSlot, AnimeIcons.GetEquipArtKey(selEq.EquipId, selEq.Slot, tier), {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(72, 72),
			DropShadow = false,
			ZIndex = 58,
		})

		makeLabel(heroCard, string.format("%s  •  %s", vis.Tag, string.upper(selEq.Slot)), UDim2.new(1, -130, 0, 16), UDim2.fromOffset(120, 16), 11, vis.Color, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 0, 57)
		makeLabel(heroCard, string.format("%s (+%d / +%d)", getEquipDisplayName(selEq), curLv, maxEnh), UDim2.new(1, -130, 0, 26), UDim2.fromOffset(120, 34), 18, UITheme.Palette.Text.Primary, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 0, 57)
		makeLabel(heroCard, if curLv < maxEnh then string.format("+%s %s   →   +%s %s", AnimeTheme.FormatNumber(curStat), statTag, AnimeTheme.FormatNumber(nextStat), statTag) else string.format("+%s %s (Maxed)", AnimeTheme.FormatNumber(curStat), statTag), UDim2.new(1, -130, 0, 20), UDim2.fromOffset(120, 62), 14, UITheme.Palette.Accents.Green.Light, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 0, 57)
		local passiveInfo = if selEq.Slot == "Necklace" then ("Passive: " .. findNecklaceEffectName(selEq.SpecialEffectId)) else "Forged Combat Equipment"
		makeLabel(heroCard, passiveInfo, UDim2.new(1, -130, 0, 18), UDim2.fromOffset(120, 88), 12, UITheme.Palette.Text.Secondary, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 0, 57)

		-- Enhance Rank Progress Bar (+0..+7)
		local rankCard = makeCardFrame(rightPanel, "EnhanceProgressCard", UDim2.new(1, -24, 0, 58), UDim2.fromOffset(12, 146), UITheme.Palette.Surfaces.Inset, UITheme.StrokePresets.Hairline.Color, { ZIndex = 56, EnableHoverSnap = false })
		makeLabel(rankCard, "ENHANCEMENT LEVEL", UDim2.new(0.5, -14, 0, 16), UDim2.fromOffset(14, 10), 10, UITheme.Palette.Text.Muted, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 0, 57)
		makeLabel(rankCard, string.format("+%d / +%d", curLv, maxEnh), UDim2.new(0.5, -14, 0, 16), UDim2.new(0.5, 0, 0, 10), 12, UITheme.Palette.Accents.Gold.Light, Enum.TextXAlignment.Right, Enum.Font.BuilderSansExtraBold, 0, 57)
		local pTrack = Instance.new("Frame")
		pTrack.Position = UDim2.fromOffset(14, 34)
		pTrack.Size = UDim2.new(1, -28, 0, 10)
		pTrack.BackgroundColor3 = UITheme.Palette.Surfaces.Track
		pTrack.BorderSizePixel = 0
		pTrack.ClipsDescendants = true
		pTrack.ZIndex = 57
		pTrack.Parent = rankCard
		AnimeTheme.AddCorner(pTrack, UDim.new(1, 0))
		local pFill = Instance.new("Frame")
		pFill.Size = UDim2.fromScale(math.clamp(curLv / math.max(1, maxEnh), 0, 1), 1)
		pFill.BackgroundColor3 = if curLv >= maxEnh then UITheme.Palette.Accents.Green.Base else UITheme.Palette.Accents.Gold.Base
		pFill.BorderSizePixel = 0
		pFill.ZIndex = 58
		pFill.Parent = pTrack
		AnimeTheme.AddCorner(pFill, UDim.new(1, 0))

		if lastEnhanceBanner and (os.clock() - lastEnhanceBanner.Time) < 6 then
			local outCol = if lastEnhanceBanner.Outcome == "Success" then AnimeTheme.Colors.TextGreen elseif lastEnhanceBanner.Outcome == "Maintain" then UITheme.Palette.Accents.Gold.Light else AnimeTheme.Colors.TextRed
			makeLabel(rightPanel, lastEnhanceBanner.Message, UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 210), 12, outCol, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 0, 57)
		end

		if curLv >= maxEnh then
			local maxCard = makeCardFrame(rightPanel, "MaxEnhCard", UDim2.new(1, -24, 0, 130), UDim2.fromOffset(12, 222), UITheme.Palette.Surfaces.Card, UITheme.Palette.Accents.Gold.Base, { ZIndex = 56, EnableHoverSnap = false })
			makeLabel(maxCard, "MAX ENHANCEMENT REACHED", UDim2.new(1, -28, 0, 24), UDim2.fromOffset(14, 18), 16, UITheme.Palette.Accents.Gold.Light, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 0, 57)
			makeLabel(maxCard, string.format("This %s is perfected at +%d with +%s %s. Equip it on a Squad Unit in Inventory or select another piece to upgrade.", string.lower(selEq.Slot), maxEnh, AnimeTheme.FormatNumber(curStat), statTag), UDim2.new(1, -28, 0, 42), UDim2.fromOffset(14, 46), 12, UITheme.Palette.Text.Secondary, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 0, 57)
			UIComponents.CreateGlossyButton({
				Parent = maxCard,
				Text = "Equip in Inventory",
				Size = UDim2.fromOffset(180, 34),
				Position = UDim2.fromOffset(14, 86),
				TextSize = 12,
				Preset = "Gold",
				ZIndex = 58,
				OnActivated = function()
					UIComponents.OpenModal("Inventory", "Units")
				end,
			})
			return
		end

		local hammerId = selectedHammerId
		local hammers = GameConfig.Forge.Hammers
		local bonus = if hammerId == "IronHammer" then hammers.IronHammer.SuccessBonus elseif hammerId == "MasterHammer" then hammers.MasterHammer.SuccessBonus else 0
		local odds = StatCalculator.GetEnhanceOdds(curLv, bonus)
		local oddsBox = makeCardFrame(rightPanel, "OddsBox", UDim2.new(1, -24, 0, 56), UDim2.fromOffset(12, 232), UITheme.Palette.Surfaces.Inset, UITheme.StrokePresets.Hairline.Color, { EnableHoverSnap = false })
		makeLabel(oddsBox, "ENHANCEMENT ODDS", UDim2.new(1, -16, 0, 16), UDim2.fromOffset(10, 6), 10, UITheme.Palette.Text.Muted, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 0)
		makeLabel(
			oddsBox,
			string.format("SUCCESS (+1): %d%%   •   MAINTAIN (0): %d%%   •   FAIL (-1): %d%%", odds.Success, odds.Maintain, odds.Fail),
			UDim2.new(1, -20, 0, 24),
			UDim2.fromOffset(10, 24),
			12,
			UITheme.Palette.Accents.Gold.Light,
			Enum.TextXAlignment.Left,
			UITheme.Fonts.Primary,
			0
		)

		-- Hammer Toggle Row
		local hammerRow = Instance.new("Frame")
		hammerRow.Position = UDim2.fromOffset(12, 296)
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
				Preset = if selectedHammerId == h.Id then "Gold" else "DarkTab",
				OnActivated = function()
					selectedHammerId = h.Id
					refreshStationContent("Forge", true)
				end,
			})
		end

		local enhCost = GameConfig.Forge.GetEnhanceCost(tier, curLv)
		if enhCost then
			local cBox = makeCardFrame(rightPanel, "EnhCosts", UDim2.new(1, -24, 0, 82), UDim2.fromOffset(12, 336), UITheme.Palette.Surfaces.Inset, UITheme.StrokePresets.Hairline.Color, { EnableHoverSnap = false })
			local okC = coinHave >= enhCost.TowerCoin
			local pHave = mats[enhCost.PrimaryOreId] or 0
			local sHave = mats[enhCost.SecondaryOreId] or 0
			local okP = pHave >= enhCost.PrimaryOreCount
			local okS = sHave >= enhCost.SecondaryOreCount
			local pDef = ItemCatalog.Get(enhCost.PrimaryOreId)
			local sDef = ItemCatalog.Get(enhCost.SecondaryOreId)
			local pName = if pDef then pDef.Name else string.gsub(enhCost.PrimaryOreId, "(%l)(%u)", "%1 %2")
			local sName = if sDef then sDef.Name else string.gsub(enhCost.SecondaryOreId, "(%l)(%u)", "%1 %2")
			makeLabel(cBox, string.format("Tower Coins: %s / %s", AnimeTheme.FormatCompact(coinHave), AnimeTheme.FormatCompact(enhCost.TowerCoin)), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(12, 6), 12, if okC then UITheme.Colors.TextGold else AnimeTheme.Colors.TextRed, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 0)
			makeLabel(cBox, string.format("%s: %s / %s", pName, AnimeTheme.FormatCompact(pHave), AnimeTheme.FormatCompact(enhCost.PrimaryOreCount)), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(12, 30), 12, if okP then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.TextRed, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 0)
			makeLabel(cBox, string.format("%s: %s / %s", sName, AnimeTheme.FormatCompact(sHave), AnimeTheme.FormatCompact(enhCost.SecondaryOreCount)), UDim2.new(1, -16, 0, 20), UDim2.fromOffset(12, 54), 12, if okS then AnimeTheme.Colors.TextGreen else AnimeTheme.Colors.TextRed, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 0)

			local canEnh = okC and okP and okS
			attachSparkCTA(UIComponents.CreateGlossyButton({
				Parent = rightPanel,
				Text = string.format("ENHANCE TO +%d", curLv + 1),
				Size = UDim2.new(1, -24, 0, 44),
				Position = UDim2.new(0, 12, 1, -54),
				TextSize = 15,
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

	-- Salvage Gear Tab (contained inside proper Frosted Glass panel with icons, sorting, quick-select & payout preview)
	local salvageShell = UIComponents.CreateRecessedPanel(body, UDim2.new(1, 0, 1, 0), UDim2.fromOffset(0, 0))
	salvageShell.Name = "ForgeSalvagePanel"

	local salvageList: { Types.EquipmentInstance } = {}
	if profile and profile.Equipments then
		for _, eq in pairs(profile.Equipments) do
			if not eq.IsLocked and not eq.EquippedByUnitGUID then
				table.insert(salvageList, eq)
			end
		end
	end
	table.sort(salvageList, function(a: Types.EquipmentInstance, b: Types.EquipmentInstance)
		if (a.Tier or 1) ~= (b.Tier or 1) then
			return (a.Tier or 1) < (b.Tier or 1)
		end
		if a.EnhanceLevel ~= b.EnhanceLevel then
			return a.EnhanceLevel < b.EnhanceLevel
		end
		return a.Slot < b.Slot
	end)

	local selCount = 0
	local totalEstCoins = 0
	local totalEstOres = 0
	for guid, picked in pairs(selectedSalvageEquips) do
		local eq = if profile and profile.Equipments then profile.Equipments[guid] else nil
		if picked and eq and not eq.IsLocked and not eq.EquippedByUnitGUID then
			selCount += 1
			local tCfg = GameConfig.Forge.MaterialTiers[eq.Tier or 1] or GameConfig.Forge.MaterialTiers[1]
			totalEstCoins += math.floor((tCfg.TowerCoinCost or 1500) * 0.35 * (1 + eq.EnhanceLevel * 0.25))
			totalEstOres += 2 + (eq.EnhanceLevel or 0) * 2
		else
			selectedSalvageEquips[guid] = nil
		end
	end

	-- Top Toolbar
	local toolBar = Instance.new("Frame")
	toolBar.Position = UDim2.fromOffset(14, 12)
	toolBar.Size = UDim2.new(1, -28, 0, 34)
	toolBar.BackgroundTransparency = 1
	toolBar.ZIndex = 56
	toolBar.Parent = salvageShell

	makeLabel(toolBar, string.format("SALVAGE GEAR  (%d Unlocked / Unequipped)", #salvageList), UDim2.new(0.5, 0, 1, 0), UDim2.new(), 14, UITheme.Palette.Text.Primary, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 0, 57)

	UIComponents.CreateGlossyButton({
		Parent = toolBar,
		Text = "Select +0",
		Size = UDim2.fromOffset(96, 30),
		Position = UDim2.new(1, -304, 0, 2),
		TextSize = 11,
		Preset = "DarkTab",
		ZIndex = 57,
		OnActivated = function()
			for _, eq in ipairs(salvageList) do
				if eq.EnhanceLevel == 0 then
					selectedSalvageEquips[eq.GUID] = true
				end
			end
			refreshStationContent("Forge", true)
		end,
	})
	UIComponents.CreateGlossyButton({
		Parent = toolBar,
		Text = "Select Tier 1",
		Size = UDim2.fromOffset(104, 30),
		Position = UDim2.new(1, -200, 0, 2),
		TextSize = 11,
		Preset = "DarkTab",
		ZIndex = 57,
		OnActivated = function()
			for _, eq in ipairs(salvageList) do
				if (eq.Tier or 1) == 1 then
					selectedSalvageEquips[eq.GUID] = true
				end
			end
			refreshStationContent("Forge", true)
		end,
	})
	UIComponents.CreateGlossyButton({
		Parent = toolBar,
		Text = "Clear",
		Size = UDim2.fromOffset(88, 30),
		Position = UDim2.new(1, -88, 0, 2),
		TextSize = 11,
		Preset = "DarkTab",
		ZIndex = 57,
		OnActivated = function()
			selectedSalvageEquips = {}
			refreshStationContent("Forge", true)
		end,
	})

	local salvageScroll = Instance.new("ScrollingFrame")
	salvageScroll.Position = UDim2.fromOffset(14, 54)
	salvageScroll.Size = UDim2.new(1, -28, 1, -124)
	salvageScroll.BackgroundTransparency = 1
	salvageScroll.BorderSizePixel = 0
	salvageScroll.ScrollBarThickness = 5
	salvageScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	salvageScroll.CanvasSize = UDim2.new()
	salvageScroll.ZIndex = 55
	salvageScroll.Parent = salvageShell
	AnimeTheme.StyleScrollingFrame(salvageScroll)
	local sGrid = Instance.new("UIGridLayout")
	sGrid.CellSize = UDim2.fromOffset(224, 68)
	sGrid.CellPadding = UDim2.fromOffset(10, 10)
	sGrid.SortOrder = Enum.SortOrder.LayoutOrder
	sGrid.Parent = salvageScroll

	for idx, eq in ipairs(salvageList) do
		local tier = math.clamp(math.floor(eq.Tier or 1), 1, 3)
		local vis = TIER_VISUALS[tier] or TIER_VISUALS[1]
		local isPicked = selectedSalvageEquips[eq.GUID] == true
		local card = Instance.new("TextButton")
		card.Name = eq.GUID
		card.LayoutOrder = idx
		card.Size = UDim2.fromOffset(224, 68)
		card.BackgroundColor3 = if isPicked then UITheme.TintedSurface(UITheme.Palette.Accents.Red, 0.25) else UITheme.Palette.Surfaces.Card
		card.BackgroundTransparency = if isPicked then 0.12 else 0.22
		card.BorderSizePixel = 0
		card.AutoButtonColor = false
		card.Text = ""
		card.ZIndex = 56
		card.Parent = salvageScroll
		AnimeTheme.AddCorner(card, UDim.new(0, 10))
		local cStroke = Instance.new("UIStroke")
		cStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		cStroke.Color = if isPicked then UITheme.Palette.Accents.Red.Base else UITheme.StrokePresets.Hairline.Color
		cStroke.Thickness = if isPicked then 1.5 else 1.0
		cStroke.Transparency = if isPicked then 0.12 else 0.45
		cStroke.Parent = card

		local iWell = Instance.new("Frame")
		iWell.AnchorPoint = Vector2.new(0, 0.5)
		iWell.Position = UDim2.new(0, 10, 0.5, 0)
		iWell.Size = UDim2.fromOffset(44, 44)
		iWell.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
		iWell.BorderSizePixel = 0
		iWell.ZIndex = 57
		iWell.Parent = card
		AnimeTheme.AddCorner(iWell, UDim.new(0, 8))
		AnimeTheme.AddGlassStroke(iWell, vis.Color, 1.0, 0.45)
		AnimeIcons.CreateImage(iWell, AnimeIcons.GetEquipArtKey(eq.EquipId, eq.Slot, tier), {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(34, 34),
			DropShadow = false,
			ZIndex = 58,
		})

		makeLabel(card, string.format("%s (+%d)", getEquipDisplayName(eq), eq.EnhanceLevel), UDim2.new(1, -68, 0, 18), UDim2.fromOffset(62, 10), 12, UITheme.Palette.Text.Primary, Enum.TextXAlignment.Left, UITheme.Fonts.Primary, 0, 57)
		local statNum = math.floor(StatCalculator.GetEnhancedGearStat(eq.BonusStatValue, eq.EnhanceLevel) + 0.5)
		makeLabel(card, string.format("%s  •  +%s %s", vis.Tag, AnimeTheme.FormatNumber(statNum), SLOT_STAT_TAGS[eq.Slot] or ""), UDim2.new(1, -68, 0, 16), UDim2.fromOffset(62, 30), 11, UITheme.Palette.Text.Secondary, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 0, 57)
		makeLabel(card, if isPicked then "MARKED FOR SALVAGE" else "Click to select", UDim2.new(1, -68, 0, 14), UDim2.fromOffset(62, 48), 10, if isPicked then UITheme.Palette.Accents.Red.Light else UITheme.Palette.Text.Muted, Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 0, 57)

		card.Activated:Connect(function()
			selectedSalvageEquips[eq.GUID] = if isPicked then nil else true
			refreshStationContent("Forge", true)
		end)
	end

	-- Bottom Footer Bar inside Salvage Glass Panel
	local salvageFooter = Instance.new("Frame")
	salvageFooter.AnchorPoint = Vector2.new(0, 1)
	salvageFooter.Position = UDim2.new(0, 14, 1, -12)
	salvageFooter.Size = UDim2.new(1, -28, 0, 46)
	salvageFooter.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
	salvageFooter.BackgroundTransparency = 0.20
	salvageFooter.BorderSizePixel = 0
	salvageFooter.ZIndex = 56
	salvageFooter.Parent = salvageShell
	AnimeTheme.AddCorner(salvageFooter, UDim.new(0, 10))
	AnimeTheme.AddGlassStroke(salvageFooter, UITheme.StrokePresets.Hairline.Color, 1.0, 0.45)

	local estText = if selCount > 0
		then string.format("Selected: %d items   •   Est. Return: +%s Coins, +%d Ores", selCount, AnimeTheme.FormatCompact(totalEstCoins), totalEstOres)
		else "Click any unlocked equipment card above to queue for salvage."
	makeLabel(salvageFooter, estText, UDim2.new(1, -264, 1, 0), UDim2.fromOffset(14, 0), 12, if selCount > 0 then UITheme.Palette.Accents.Gold.Light else UITheme.Palette.Text.Secondary, Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 0, 57)

	attachSparkCTA(UIComponents.CreateGlossyButton({
		Parent = salvageFooter,
		Text = string.format("SALVAGE (%d)", selCount),
		Size = UDim2.fromOffset(230, 34),
		Position = UDim2.new(1, -238, 0.5, -17),
		TextSize = 13,
		Preset = if selCount > 0 then "Red" else "DisabledGrey",
		ZIndex = 58,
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
	}), UITheme.Palette.Accents.Red.Base, selCount > 0)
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

	-- Flat status row (icon + value, no chip boxes). Research: top TDs show run status as
	-- glyph + number; the three 9px-rounded chips here were the loudest thing above the
	-- checkpoint cards, which are the actual content.
	local topStrip = Instance.new("Frame")
	topStrip.Name = "TowerStatusStrip"
	topStrip.Size = UDim2.new(1, 0, 0, 34)
	topStrip.Position = UDim2.fromOffset(0, 0)
	topStrip.BackgroundTransparency = 1
	topStrip.ZIndex = 54
	topStrip.Parent = container
	AnimeTheme.AddHeaderAccent(topStrip, AnimeTheme.Colors.AccentGold, {
		Height = 16,
		Offset = 9,
		X = 0,
		ZIndex = 55,
		Hairline = true,
	})

	local function makeStatusReadout(hostName: string, iconName: string, width: number, x: number?, anchorRight: boolean?, iconColor: Color3?, text: string, textColor: Color3)
		local host = Instance.new("Frame")
		host.Name = hostName
		host.Size = UDim2.fromOffset(width, 34)
		host.Position = if anchorRight then UDim2.new(1, 0, 0, 0) else UDim2.fromOffset(x or 0, 0)
		host.AnchorPoint = if anchorRight then Vector2.new(1, 0) else Vector2.new(0, 0)
		host.BackgroundTransparency = 1
		host.ZIndex = 55
		host.Parent = topStrip
		AnimeIcons.CreateImage(host, iconName, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			Size = UDim2.fromOffset(18, 18),
			Tint = iconColor,
			DropShadow = false,
			ZIndex = 56,
		})
		makeLabel(host, text, UDim2.new(1, -24, 1, 0), UDim2.fromOffset(24, 0), 12, textColor, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.5, 56)
		return host
	end

	makeStatusReadout(
		"RecordReadout",
		"Achievements",
		150,
		14,
		false,
		nil,
		string.format("BEST F%d / %d", highestFloor, GameConfig.Tower.MaxFloor),
		AnimeTheme.Colors.TextGold
	)
	makeStatusReadout(
		"SquadReadout",
		AnimeIcons.NavigationKeys.Units,
		146,
		168,
		false,
		if squadCount > 0 then AnimeTheme.Colors.AccentCyan else AnimeTheme.Colors.TextRed,
		string.format("SQUAD %d / %d", squadCount, maxSquad),
		if squadCount > 0 then UITheme.Palette.Accents.Blue.Light else UITheme.Palette.Accents.Red.Light
	)
	makeStatusReadout(
		"ModeReadout",
		"Stat_HP",
		128,
		nil,
		true,
		AnimeTheme.Colors.TextGreen,
		"AUTO-HEAL",
		UITheme.Palette.Accents.Green.Light
	)

	-- 4 Visual Realm Checkpoint Specs (Real 3D Boss Models + Distinct Realm Palettes)
	local cpMeta = {
		{
			Floor = 1,
			Range = "F1 - 15",
			Realm = "DRAGON REALM",
			BossName = "TBD",
			ModelId = "Goku",
			RewardTag = "Mine Zone 1",
			Accent = UITheme.Palette.Accents.Bronze.Base,
			UnlockHint = "Unlocked",
		},
		{
			Floor = 16,
			Range = "F16 - 30",
			Realm = "HIGH SEAS",
			BossName = "TBD",
			ModelId = "Luffy",
			RewardTag = "Mine Zone 2",
			Accent = UITheme.Palette.Accents.Cyan.Dark,
			UnlockHint = "Clear F15",
		},
		{
			Floor = 31,
			Range = "F31 - 45",
			Realm = "CURSED SHRINE",
			BossName = "TBD",
			ModelId = "Gojo",
			RewardTag = "Tier 2 Gear",
			Accent = UITheme.Palette.Accents.Purple.Base,
			UnlockHint = "Clear F30",
		},
		{
			Floor = 46,
			Range = "F46 - 60",
			Realm = "MULTIVERSE APEX",
			BossName = "TBD",
			ModelId = "Sukuna",
			RewardTag = "Tier 3 Gear",
			Accent = UITheme.Palette.Accents.Red.Base,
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
		card.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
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
			ColorSequenceKeypoint.new(0.00, (if unlocked then cp.Accent else AnimeTheme.Colors.SlateEdge):Lerp(UITheme.Palette.Surfaces.Panel, if isSel then 0.66 else 0.84)),
			ColorSequenceKeypoint.new(1.00, AnimeTheme.Colors.Ink),
		})
		cardGrad.Parent = card

		local cStroke = Instance.new("UIStroke")
		cStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		cStroke.LineJoinMode = Enum.LineJoinMode.Round
		cStroke.Color = if not unlocked then AnimeTheme.Colors.SlateEdge elseif isSel then cp.Accent:Lerp(Color3.new(1, 1, 1), 0.25) else cp.Accent
		cStroke.Thickness = if isSel then 2.4 else 1.4
		cStroke.Transparency = if not unlocked then 0.45 elseif isSel then 0.02 else 0.32
		cStroke.Parent = card
		-- Cards were clickable but completely static (`AutoButtonColor = false`, no handlers).
		-- Unlocked cards now use the shared hover/press motion (scale + stroke snap + sweep).
		if unlocked then
			AnimeTheme.AttachCardHover(card, cStroke)
		end

		-- Left 3D Boss Bust Thumbnail inside each Realm Card
		local thumbFrame = Instance.new("Frame")
		thumbFrame.Name = "BossThumb"
		thumbFrame.AnchorPoint = Vector2.new(0, 0.5)
		thumbFrame.Position = UDim2.new(0, 10, 0.5, 0)
		thumbFrame.Size = UDim2.fromOffset(82, 92)
		thumbFrame.BackgroundColor3 = UITheme.Palette.Surfaces.InsetDeep
		thumbFrame.BackgroundTransparency = 0.10
		thumbFrame.BorderSizePixel = 0
		thumbFrame.ClipsDescendants = true
		thumbFrame.Active = false
		thumbFrame.ZIndex = 57
		thumbFrame.Parent = card
		AnimeTheme.AddCorner(thumbFrame, UDim.new(0, 10))
		AnimeTheme.AddGlassStroke(thumbFrame, if unlocked then cp.Accent else AnimeTheme.Colors.SlateEdge, 1.3, 0.25)
		pcall(PortraitAndIconRenderer.AttachUnitBustPortrait, thumbFrame, cp.ModelId, not unlocked)

		-- Floor Badge (Top-Right of card)
		local floorPill = Instance.new("Frame")
		floorPill.AnchorPoint = Vector2.new(1, 0)
		floorPill.Position = UDim2.new(1, -10, 0, 10)
		floorPill.Size = UDim2.fromOffset(78, 22)
		floorPill.BackgroundColor3 = if not unlocked then UITheme.Palette.Surfaces.CardHover elseif isSel then cp.Accent else UITheme.Palette.Surfaces.ShellTop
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
			if not unlocked then AnimeTheme.Colors.TextDim elseif isSel then UITheme.Palette.Surfaces.InsetDeep else Color3.new(1, 1, 1),
			Enum.TextXAlignment.Center,
			Enum.Font.BuilderSansExtraBold,
			if isSel then 0.01 else 1.2,
			59
		)

		-- Right text stack inside card (concise, zero clutter)
		makeLabel(card, cp.Range, UDim2.new(1, -108, 0, 16), UDim2.fromOffset(102, 36), 11, if unlocked then cp.Accent else AnimeTheme.Colors.TextFaint, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.2, 58)
		makeLabel(card, cp.Realm, UDim2.new(1, -108, 0, 22), UDim2.fromOffset(102, 54), 15, if unlocked then Color3.new(1, 1, 1) else AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.7, 58)
		makeLabel(card, "Boss: " .. cp.BossName, UDim2.new(1, -108, 0, 16), UDim2.fromOffset(102, 78), 11, AnimeTheme.Colors.TextSoft, Enum.TextXAlignment.Left, Enum.Font.BuilderSansBold, 1.1, 58)

		-- Compact Reward Pill at bottom-right
		local rwPill = Instance.new("Frame")
		rwPill.AnchorPoint = Vector2.new(0, 1)
		rwPill.Position = UDim2.new(0, 102, 1, -12)
		rwPill.Size = UDim2.new(1, -112, 0, 24)
		rwPill.BackgroundColor3 = UITheme.Palette.Surfaces.InsetDeep
		rwPill.BackgroundTransparency = 0.15
		rwPill.BorderSizePixel = 0
		rwPill.Active = false
		rwPill.ZIndex = 58
		rwPill.Parent = card
		AnimeTheme.AddCorner(rwPill, UDim.new(0, 6))
		AnimeTheme.AddGlassStroke(rwPill, if unlocked then cp.Accent else AnimeTheme.Colors.SlateEdge, 1.0, 0.45)
		makeLabel(rwPill, if unlocked then cp.RewardTag else cp.UnlockHint, UDim2.new(1, -12, 1, 0), UDim2.fromOffset(6, 0), 10, if unlocked then UITheme.Palette.Accents.Gold.Base else AnimeTheme.Colors.TextDim, Enum.TextXAlignment.Center, Enum.Font.BuilderSansBold, 1.1, 59)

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
	rightDock.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
	rightDock.BackgroundTransparency = 0.04
	rightDock.BorderSizePixel = 0
	rightDock.ClipsDescendants = true
	rightDock.ZIndex = 55
	rightDock.Parent = body
	AnimeTheme.AddCorner(rightDock, UDim.new(0, 12))

	local dockGrad = Instance.new("UIGradient")
	dockGrad.Rotation = 90
	dockGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, selectedSpec.Accent:Lerp(UITheme.Palette.Surfaces.Panel, 0.72)),
		ColorSequenceKeypoint.new(0.55, UITheme.Palette.Surfaces.Inset),
		ColorSequenceKeypoint.new(1.00, UITheme.Palette.Surfaces.InsetDeep),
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
	bossViewportBox.BackgroundColor3 = UITheme.Palette.Surfaces.Void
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
	bossBanner.BackgroundColor3 = UITheme.Palette.Surfaces.Void
	bossBanner.BackgroundTransparency = 0.22
	bossBanner.BorderSizePixel = 0
	bossBanner.ZIndex = 58
	bossBanner.Parent = bossViewportBox
	makeLabel(bossBanner, "BOSS: " .. string.upper(selectedSpec.BossName), UDim2.new(1, -12, 1, 0), UDim2.fromOffset(6, 0), 12, UITheme.Palette.Accents.Gold.Base, Enum.TextXAlignment.Center, Enum.Font.BuilderSansExtraBold, 1.5, 59)

	-- Reward Summary Chips above CTA
	local chipRow = Instance.new("Frame")
	chipRow.AnchorPoint = Vector2.new(0.5, 1)
	chipRow.Position = UDim2.new(0.5, 0, 1, -68)
	chipRow.Size = UDim2.new(1, -24, 0, 32)
	chipRow.BackgroundTransparency = 1
	chipRow.ZIndex = 57
	chipRow.Parent = rightDock

	local c1 = makeCardFrame(chipRow, "RewardCoinChip", UDim2.new(0.49, 0, 1, 0), UDim2.fromOffset(0, 0), UITheme.Palette.Surfaces.Panel, AnimeTheme.Colors.AccentGold, { EnableHoverSnap = false, ZIndex = 57 })
	AnimeIcons.CreateImage(c1, "Coin", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(16, 16), DropShadow = false, ZIndex = 58 })
	makeLabel(c1, "TowerCoin", UDim2.new(1, -30, 1, 0), UDim2.fromOffset(28, 0), 11, UITheme.Palette.Accents.Gold.Base, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.2, 58)

	local c2 = makeCardFrame(chipRow, "RewardGearChip", UDim2.new(0.49, 0, 1, 0), UDim2.new(0.51, 0, 0, 0), UITheme.Palette.Surfaces.Panel, selectedSpec.Accent, { EnableHoverSnap = false, ZIndex = 57 })
	AnimeIcons.CreateImage(c2, "Store_MineOre", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(16, 16), Tint = selectedSpec.Accent, DropShadow = false, ZIndex = 58 })
	makeLabel(c2, selectedSpec.RewardTag, UDim2.new(1, -30, 1, 0), UDim2.fromOffset(28, 0), 11, Color3.new(1, 1, 1), Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 1.2, 58)

	-- Primary Launch CTA Button
	attachSparkCTA(UIComponents.CreateGlossyButton({
		Parent = rightDock,
		Text = string.format("START FLOOR %d", selectedCheckpoint),
		Size = UDim2.new(1, -24, 0, 48),
		Position = UDim2.new(0, 12, 1, -58),
		TextSize = 17,
		Preset = if (selectedCheckpoint or 1) == 1 or squadCount > 0 then "Green" else "DisabledGrey",
		ZIndex = 58,
		OnActivated = function()
			if (selectedCheckpoint or 1) == 1 then
				local protoRem = ReplicatedStorage:FindFirstChild("PrototypeCh1Remotes")
				local tp = if protoRem then protoRem:FindFirstChild("TeleportToPrototype") else nil
				if tp and tp:IsA("RemoteEvent") then
					UIComponents.CloseModal("WorldStation")
					tp:FireServer()
					return
				end
			end
			if squadCount <= 0 then
				UIComponents.ShowToast("Equip at least 1 Hero in your Squad [B] first!", "Warning")
				return
			end
			local ok, res = safeInvoke(Remotes.FunctionNames.TowerAction, {
				Action = "EnterTower",
				Checkpoint = selectedCheckpoint,
			})
			if ok and type(res) == "table" then
				if res.Success then
					UIComponents.CloseModal("WorldStation")
				elseif res.Message then
					UIComponents.ShowToast(res.Message, "Warning")
				end
			end
		end,
	}), selectedSpec.Accent, squadCount > 0)
end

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
	if type(state) ~= "table" or state.InTower ~= true then
		destroyTowerOverlays()
		return
	end

	local tCtrl = if controllersRef then controllersRef.TowerTacticalController else nil
	local selectedTrayGUID = if tCtrl and tCtrl.GetSelectedTrayUnitGUID then tCtrl.GetSelectedTrayUnitGUID() else nil
	local phase = tostring(state.Phase or "Placement")

	local placeParts: { string } = {}
	if type(state.Placements) == "table" then
		for g, c in pairs(state.Placements :: { [string]: { Row: number, Col: number } }) do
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

	if phase == "Placement" and profile then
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
					if isSel then UITheme.Palette.Accents.Bronze.Base elseif coord then UITheme.Palette.Accents.Cyan.Base else rVis.Stroke,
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
				makeLabel(card, posText, UDim2.new(1, -60, 0, 16), UDim2.fromOffset(56, 28), 10, if coord then UITheme.Palette.Accents.Cyan.Base else UITheme.Palette.Accents.Bronze.Base, Enum.TextXAlignment.Left, UITheme.Fonts.Secondary, 1.3, 50)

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
	elseif phase == "EventChoice" then
		local overlay = Instance.new("TextButton")
		overlay.Name = "TowerEventOverlay"
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.BackgroundColor3 = UITheme.Palette.Surfaces.Void
		overlay.BackgroundTransparency = 0.45
		overlay.Text = ""
		overlay.AutoButtonColor = false
		overlay.ZIndex = 95
		overlay.Parent = popupLayer
		towerEventOverlay = overlay

		local evMeta = state.ActiveEventMeta or {}
		local opts: { { Label: string?, OptionId: string, Subtext: string? } } = state.ActiveEventOptions or {}
		local cardH = math.clamp(190 + #opts * 66, 280, 480)
		local card = makeCardFrame(overlay, "EventCard", UDim2.fromOffset(560, cardH), UDim2.new(0.5, -280, 0.5, -cardH * 0.5), AnimeTheme.Colors.ShellBgBottom, UITheme.Palette.Accents.Purple.Base, { ZIndex = 96, RotatingPalette = "VioletOrbit", EnableHoverSnap = false })
		card.ClipsDescendants = false
		AnimeTheme.AddRibbon(card, "Encounter", UDim2.fromOffset(-8,-34), 215, UITheme.Palette.Accents.Gold.Dark, 100)

		local catTag = string.upper(tostring(evMeta.Category or "RANDOM EVENT"))
		makeLabel(card, string.format("FLOOR %d  |  [%s]", state.Floor or 1, catTag), UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 12), 12, UITheme.Palette.Accents.Purple.Base, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4, 98)
		makeLabel(card, tostring(evMeta.Name or state.ActiveEventId or "Tower Mystery"), UDim2.new(1, -24, 0, 28), UDim2.fromOffset(12, 34), 21, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.0, 98)
		local desc = makeLabel(card, tostring(evMeta.Description or "Choose how your squad resolves this encounter:"), UDim2.new(1, -36, 0, 42), UDim2.fromOffset(18, 66), 13, UITheme.Colors.TextWhite, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4, 98)
		desc.TextWrapped = true

		for i, opt in ipairs(opts) do
			local y = 116 + (i - 1) * 64
			local row = makeCardFrame(card, "Opt_" .. tostring(i), UDim2.new(1, -32, 0, 56), UDim2.fromOffset(16, y), AnimeTheme.Colors.DeepSlate, UITheme.Palette.Accents.Cyan.Base, { ZIndex = 97, EnableHoverSnap = true })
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
		overlay.BackgroundColor3 = UITheme.Palette.Surfaces.Void
		overlay.BackgroundTransparency = 0.45
		overlay.Text = ""
		overlay.AutoButtonColor = false
		overlay.ZIndex = 95
		overlay.Parent = popupLayer
		towerChestOverlay = overlay

		local card = makeCardFrame(overlay, "ChestCard", UDim2.fromOffset(480, 340), UDim2.new(0.5, -240, 0.5, -170), AnimeTheme.Colors.ShellBgBottom, UITheme.Palette.Accents.Bronze.Base, { ZIndex = 96, RotatingPalette = "AnniversaryGold", EnableHoverSnap = false })
		card.ClipsDescendants = false
		AnimeTheme.AddRibbon(card, "Rewards", UDim2.fromOffset(-8,-34), 215, UITheme.Palette.Accents.Gold.Dark, 100)

		local headerTitle = if sum.RoomType == "Boss" then string.format("BOSS FLOOR %d CONQUERED!", sum.Floor or 15) else string.format("FLOOR %d VICTORY CHEST!", sum.Floor or 1)
		makeLabel(card, headerTitle, UDim2.new(1, -24, 0, 30), UDim2.fromOffset(12, 16), 21, UITheme.Colors.TextGold, Enum.TextXAlignment.Center, UITheme.Fonts.Primary, 2.0, 98)
		makeLabel(card, "100% Squad HP Restored", UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 48), 12, AnimeTheme.Colors.TextGreen, Enum.TextXAlignment.Center, UITheme.Fonts.Secondary, 1.4, 98)

		local lines: { { Text: string, Color: Color3 } } = {
			{ Text = string.format("+%s TowerCoin", AnimeTheme.FormatNumber(sum.TowerCoin or 0)), Color = UITheme.Colors.TextGold },
			{ Text = string.format("+%s Gems", AnimeTheme.FormatNumber(sum.Gems or 0)), Color = UITheme.Palette.Accents.Cyan.Base },
		}
		if sum.MaterialId and (sum.MaterialCount or 0) > 0 then
			table.insert(lines, { Text = string.format("+%dx %s", sum.MaterialCount, tostring(sum.MaterialId)), Color = UITheme.Palette.Accents.Purple.Base })
		end
		if sum.UnlockedCheckpoint then
			table.insert(lines, { Text = string.format("NEW CHECKPOINT UNLOCKED: Floor %d!", sum.UnlockedCheckpoint), Color = AnimeTheme.Colors.TextGreen })
		end
		if sum.EligibleMineZone then
			table.insert(lines, { Text = string.format("MINE ZONE %d NOW UNLOCKABLE!", sum.EligibleMineZone), Color = UITheme.Palette.Accents.Cyan.Base })
		end
		if sum.SecretUnitName then
			table.insert(lines, { Text = "ULTRA-RARE SECRET DROP: " .. tostring(sum.SecretUnitName) .. "!", Color = UITheme.Palette.Accents.Red.Base })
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
		return string.format("Evo|%d|%s|%s|%d|%s|%s", soulLv, selectedEvoUnitGUID or "", tostring(selectedEvoInspectMode), coins, serializeMaterialsSig(profile), serializeUnitsSig(profile))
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
	else
		return string.format("Tower|%d|%d|%d", selectedCheckpoint, if profile then (profile.HighestTowerFloor or 1) else 1, if profile and profile.ActiveSquad then #profile.ActiveSquad else 0)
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
			local displayTitle = if station == "Craft" and selectedCraftMode == "Secret" then "SECRET VAULT" else tabInfo.Title
			shell.SetTitle(displayTitle)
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
	elseif station == "Craft" then
		buildCraftStation(targetCont, profile)
	elseif station == "Tower" then
		buildTowerEntryStation(targetCont, profile)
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
		if context.CraftMode == "Craft" or context.CraftMode == "Secret" then
			selectedCraftMode = context.CraftMode
			applyStationThemeToShell("Craft")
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
	end

	refreshStationContent(targetStation, true)
end

function WorldStationModalsUI.OpenStation(stationType: string, context: any?)
	local ctx = if type(context) == "table" then table.clone(context) else {}
	ctx.Station = stationType
	if stationType == "Forge" then
		UIComponents.OpenModal("ForgeFullscreen", ctx)
		return
	elseif stationType == "SoulTower" then
		UIComponents.OpenModal("SoulTower", ctx)
		return
	elseif stationType == "Craft" or stationType == "SecretExchange" then
		UIComponents.OpenModal("CraftAltar", ctx)
		return
	elseif stationType == "Tower" or stationType == "Raid" or stationType == "PlayHub" then
		UIComponents.OpenModal("PlayHub", { Tab = if stationType == "Raid" then "Raids" else "Tower" })
		return
	elseif stationType == "Traits" or stationType == "TraitAltar" then
		UIComponents.OpenModal("TraitAltar", ctx)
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
	navStroke.Color = UITheme.Palette.Accents.Gold.Dark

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

	local titleBar = Instance.new("Frame")
	titleBar.Name = "ForgeTitleHeader"
	titleBar.Position = UDim2.fromOffset(0, 2)
	titleBar.Size = UDim2.fromOffset(224, 46)
	titleBar.BackgroundTransparency = 1
	titleBar.ZIndex = 53
	titleBar.Parent = leftGroup
	local forgeRibbonBanner = AnimeIcons.CreateImage(titleBar, "Chrome_RibbonBanner", {
		Name = "RibbonBanner",
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Fit,
		DropShadow = false,
		ZIndex = 53,
	})
	local forgeRibbonGrad = Instance.new("UIGradient")
	forgeRibbonGrad.Rotation = UITheme.Gradients.RibbonGold.Rotation
	forgeRibbonGrad.Color = UITheme.Gradients.RibbonGold.Color
	forgeRibbonGrad.Parent = forgeRibbonBanner
	AnimeIcons.CreateImage(titleBar, "Chrome_RibbonEmblem", {
		Name = "RibbonMEmblem",
		Position = UDim2.fromScale(0, 0),
		Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Fit,
		DropShadow = false,
		ZIndex = 56,
	})
	local forgeTitleLbl = makeLabel(titleBar, "BLACKSMITH", UDim2.fromScale(0.64, 0.64), UDim2.fromScale(0.285, 0.16), 16, UITheme.Palette.Text.Primary, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 0, 57)
	forgeTitleLbl.TextScaled = true
	AnimeTheme.ApplyTextConstraint(forgeTitleLbl, 10, 16)
	AnimeTheme.ApplyTextStroke(forgeTitleLbl, 1.1, AnimeTheme.Colors.Ink)

	local tabPositions = {
		{ Id = "Forge" :: ForgeTabId, Label = "FORGE", X = 232, W = 86 },
		{ Id = "Enhance" :: ForgeTabId, Label = "ENHANCE", X = 324, W = 100 },
		{ Id = "Salvage" :: ForgeTabId, Label = "SALVAGE", X = 430, W = 94 },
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
			Preset = if selectedForgeTab == tId then "Gold" else "DarkTab",
			OnActivated = function()
				selectedForgeTab = tId
				refreshStationContent("Forge", true)
			end,
		})
	end

	-- Right Currency + Forge Level Pills + Close Button
	local coinPill = Instance.new("Frame")
	coinPill.AnchorPoint = Vector2.new(1, 0.5)
	coinPill.Position = UDim2.new(1, -242, 0.5, 0)
	coinPill.Size = UDim2.fromOffset(112, 30)
	coinPill.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
	coinPill.BackgroundTransparency = 0.16
	coinPill.BorderSizePixel = 0
	coinPill.ZIndex = 52
	coinPill.Parent = topNav
	AnimeTheme.AddCorner(coinPill, UDim.new(0, 8))
	AnimeTheme.AddGlassStroke(coinPill, UITheme.StrokePresets.Hairline.Color, 1.0, 0.45)
	AnimeIcons.CreateImage(coinPill, "Coin", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0), Size = UDim2.fromOffset(16, 16), ZIndex = 53 })
	forgeCoinLabel = makeLabel(coinPill, "0", UDim2.new(1, -30, 1, 0), UDim2.fromOffset(26, 0), 12, AnimeTheme.Colors.AccentGold, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 0, 53)

	local gemPill = Instance.new("Frame")
	gemPill.AnchorPoint = Vector2.new(1, 0.5)
	gemPill.Position = UDim2.new(1, -122, 0.5, 0)
	gemPill.Size = UDim2.fromOffset(112, 30)
	gemPill.BackgroundColor3 = UITheme.Palette.Surfaces.Inset
	gemPill.BackgroundTransparency = 0.16
	gemPill.BorderSizePixel = 0
	gemPill.ZIndex = 52
	gemPill.Parent = topNav
	AnimeTheme.AddCorner(gemPill, UDim.new(0, 8))
	AnimeTheme.AddGlassStroke(gemPill, UITheme.StrokePresets.Hairline.Color, 1.0, 0.45)
	AnimeIcons.CreateImage(gemPill, "Summon_GemCrystal", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0), Size = UDim2.fromOffset(16, 16), ZIndex = 53 })
	forgeGemLabel = makeLabel(gemPill, "0", UDim2.new(1, -30, 1, 0), UDim2.fromOffset(26, 0), 12, AnimeTheme.Colors.TextCyan, Enum.TextXAlignment.Left, Enum.Font.BuilderSansExtraBold, 0, 53)

	forgeLvBadgeLabel = makeLabel(topNav, "Forge Lv.1", UDim2.fromOffset(220, BAR_H), UDim2.new(1, -364, 0, 0), 12, UITheme.Palette.Accents.Gold.Base, Enum.TextXAlignment.Right, Enum.Font.BuilderSansExtraBold, 1.4, 52)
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
	LivingUIMotion.CreateSpiritFlameButton(closeBtn, LivingUIMotion.Palettes.UnitsFireGold, UITheme.Palette.Accents.Bronze.Base, 58)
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
