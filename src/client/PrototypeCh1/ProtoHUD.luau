--!strict
-- Season 1 Tower Arena — Cyber-Tactical Anime HUD
-- Top-Center Beveled Cyan-Glow Stage Bar, Top-Right Minimal Utility Pill,
-- Mid-Left 2-Unit Squad Panel with Signature M Brand Mark, Bottom-Right Slanted Tactical Command Dock,
-- Passive Active Buffs Inspector Drawer ([◆ BUFF • N]), & Glassmorphic TÚI TƯỚNG Modal.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ProtoConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PrototypeCh1"):WaitForChild("ProtoConfig"))
local GameConfig: any = nil
pcall(function()
	local sharedFolder = ReplicatedStorage:FindFirstChild("Shared")
	local gc = sharedFolder and sharedFolder:FindFirstChild("GameConfig")
	if gc and gc:IsA("ModuleScript") then GameConfig = require(gc) end
end)

local PortraitRenderer: any = nil
local UIComponents: any = nil
local AnimeArtManifest: any = nil
pcall(function()
	local uiFolder = script.Parent and script.Parent.Parent and script.Parent.Parent:FindFirstChild("UI")
	if uiFolder then
		local pr = uiFolder:FindFirstChild("PortraitAndIconRenderer")
		if pr and pr:IsA("ModuleScript") then PortraitRenderer = require(pr) end
		local uic = uiFolder:FindFirstChild("UIComponents")
		if uic and uic:IsA("ModuleScript") then UIComponents = require(uic) end
		local aam = uiFolder:FindFirstChild("AnimeArtManifest")
		if aam and aam:IsA("ModuleScript") then AnimeArtManifest = require(aam) end
	end
end)

local ProtoHUD = {}

export type HUDCallbacks = {
	OnToggleArena: () -> (), OnStartRound: () -> (), OnReset: () -> (), OnToggleAuto: () -> (),
	OnToggleTargetFlag: () -> (), OnSelectBuff: (buffId: string) -> (),
	OnReturnLobby: () -> (), OnSelectHeroForMove: ((unitUid: string) -> ())?,
	OnClickEvoButton: (() -> ())?, OnClickHotbarSlot: ((slotIndex: number) -> ())?, OnSkipTutorial: (() -> ())?,
	OnTutorialUIEvent: ((eventName: string) -> ())?,
	OnRequestUnitBag: (() -> ())?, OnSelectBagUnitForPlace: ((bagUnit: ProtoConfig.BagUnitEntry) -> ())?,
	OnCancelBagPlacement: (() -> ())?, OnRecallUnit: ((unitGuid: string) -> ())?,
	OnEnterFloor: ((floorNum: number) -> ())?,
	OnOpenFloorSelector: (() -> ())?,
	OnSkipBurnPhase: (() -> ())?,
	OnToggleBarricadeMode: (() -> ())?,
	OnCancelBarricadeMode: (() -> ())?,
}

local THEME = {
	Surface = Color3.fromRGB(10, 15, 24),
	SurfaceElevated = Color3.fromRGB(16, 22, 34),
	GlassBg = Color3.fromRGB(11, 16, 26),
	Border = Color3.fromRGB(82, 112, 140),
	BorderGold = Color3.fromRGB(244, 206, 108),
	BorderCyan = Color3.fromRGB(72, 232, 255),
	Text = Color3.fromRGB(245, 249, 255),
	TextMuted = Color3.fromRGB(157, 176, 201),
	Primary = Color3.fromRGB(48, 224, 146),
	Cyan = Color3.fromRGB(72, 232, 255),
	Warning = Color3.fromRGB(255, 184, 77),
	Danger = Color3.fromRGB(255, 104, 104),
	Purple = Color3.fromRGB(200, 155, 255),
	Gold = Color3.fromRGB(244, 206, 108),
	RadiusSmall = UDim.new(0, 6),
	RadiusPanel = UDim.new(0, 8),
}
local RARITY_STYLE: { [string]: { Border: Color3, Top: Color3, Bot: Color3, BadgeBg: Color3, Order: number } } = {
	UR = { Border = Color3.fromRGB(245, 196, 81), Top = Color3.fromRGB(98, 46, 146), Bot = Color3.fromRGB(24, 18, 40), BadgeBg = Color3.fromRGB(245, 196, 81), Order = 4 },
	SSR = { Border = Color3.fromRGB(245, 196, 81), Top = Color3.fromRGB(108, 76, 22), Bot = Color3.fromRGB(30, 24, 16), BadgeBg = Color3.fromRGB(245, 196, 81), Order = 3 },
	SR = { Border = Color3.fromRGB(245, 196, 81), Top = Color3.fromRGB(34, 62, 108), Bot = Color3.fromRGB(16, 24, 40), BadgeBg = Color3.fromRGB(245, 196, 81), Order = 2 },
	R = { Border = Color3.fromRGB(82, 200, 255), Top = Color3.fromRGB(26, 44, 66), Bot = Color3.fromRGB(13, 20, 32), BadgeBg = Color3.fromRGB(82, 200, 255), Order = 1 },
}

local FONT_BLACK = Font.fromEnum(Enum.Font.GothamBlack)
local FONT_BOLD = Font.fromEnum(Enum.Font.GothamBold)
local FONT_MEDIUM = Font.fromEnum(Enum.Font.GothamMedium)

local callbacks: HUDCallbacks
local screenGui: ScreenGui
local arenaRoot: Frame
local topRightStrip: Frame
local topRightTooltip: Frame; local topRightTooltipLbl: TextLabel
local stageFloorLbl: TextLabel; local stageWaveLbl: TextLabel; local phaseClockPill: Frame; local phaseClockStroke: UIStroke; local phaseClockLbl: TextLabel; local stageSubTechLbl: TextLabel
local tutorialStrip: Frame; local tutorialStroke: UIStroke; local tutorialStepBadgeLbl: TextLabel; local tutorialPausedPill: TextLabel; local tutorialTextLbl: TextLabel
local tutorialArrowFrame: Frame; local tutorialArrowLbl: TextLabel; local bossSlamCallout: Frame
local spotlightHalo: Frame; local spotlightStroke: UIStroke
local tetherGuideLayer: Frame; local tetherRing1: Frame; local tetherRing2: Frame; local tetherBar: Frame; local tetherOrb: Frame; local tetherPill: Frame
local elementalLegendStrip: Frame
local tutorialActiveFlag = false; local tutorialStepNum = 0; local tutorialHighlightTarget = ""; local tutorialPausedFlag = false
local firstBagDeployBtn: TextButton? = nil; local firstBagActionBtn: TextButton? = nil

local bossBarFrame: Frame; local bossHPFill: Frame; local bossHPText: TextLabel
local qteFrame: Frame; local qteTitleLbl: TextLabel; local qteKeysContainer: Frame; local qteTimerFill: Frame
local qteKeycapLabels: { { Frame: Frame, Stroke: UIStroke, Label: TextLabel } } = {}
local qteEndTime = 0; local qteDuration = 4.5
local bannerFrame: Frame; local bannerStroke: UIStroke; local bannerLbl: TextLabel; local bannerToken = 0

type UnitCardUI = {
	Btn: TextButton, Stroke: UIStroke, StrokeGrad: UIGradient?, BaseBorderColor: Color3, NameLbl: TextLabel, SubLbl: TextLabel,
	TileBadge: TextLabel, RarityLbl: TextLabel, ImmortalBadge: TextLabel, HPFill: GuiObject, EnergyFill: GuiObject, Uid: string,
}
local midLeftContainer: Frame; local squadHeaderLbl: TextLabel; local midLeftUnitsFrame: Frame
local prepUnitCards: { [string]: UnitCardUI } = {}; local currentSelectedUid: string? = nil

-- Unified Bottom-Right Cyber-Tactical Command Dock
local bottomRightDock: Frame; local combatTray: Frame
local btnUnitBag: TextButton; local btnUnitBagSubLbl: TextLabel
local placementBanner: Frame; local placementBannerLbl: TextLabel

type HotbarSlotUI = {
	Btn: TextButton, Stroke: UIStroke, IconContainer: Frame, Ribbon: TextLabel, EmptyLbl: TextLabel, CurrentDropId: string?,
}
local hotbarSlotsUI: { HotbarSlotUI } = {}; local tooltipBar: Frame; local tooltipLbl: TextLabel
local cachedHotbarIds: { string } = {}; local activeAimingSlot: number? = nil; local hoveredSlot: number? = nil

local btnBuff: TextButton; local btnBuffStroke: UIStroke; local btnBuffCountLbl: TextLabel
local btnFlag: TextButton; local btnFlagStroke: UIStroke; local btnFlagLbl: TextLabel
local btnAuto: TextButton; local btnAutoStroke: UIStroke; local btnAutoStateLbl: TextLabel
local btnStart: TextButton; local btnStartStroke: UIStroke; local btnStartJuicyImg: ImageLabel; local btnStartGlow: ImageLabel; local btnStartGrad: UIGradient; local btnStartSheenGrad: UIGradient; local btnStartFlare: Frame; local btnStartMainLbl: TextLabel; local btnStartSubLbl: TextLabel
local flagArmedFlag = false
local btnBuildBarricade: TextButton; local btnBuildBarricadeStroke: UIStroke; local btnBuildBarricadeSubLbl: TextLabel
local barricadeModeArmedFlag = false

-- Glassmorphic Active Buffs Drawer
local activeBuffsDrawer: Frame; local activeBuffsTitleLbl: TextLabel; local activeBuffsScroll: ScrollingFrame; local activeBuffsEmptyLbl: TextLabel
local cachedActiveBuffIds: { string } = {}; local cachedActiveBuffSig = ""; local buffDrawerOpen = false

-- 2-Column Cyber-Tactical Glassmorphism TÚI TƯỚNG Modal & Live Inspector (grouped in single table to conserve Luau local registers)
local bagModalOverlay: Frame; local bagHeaderLbl: TextLabel; local bagScrollGrid: ScrollingFrame
local BAG: any = {
	ModalScale = nil :: UIScale?,
	FilterBtns = {} :: { [string]: any },
	SortBtn = nil :: TextButton?,
	SortLbl = nil :: TextLabel?,
	InspectorCard = nil :: Frame?,
	InspectorStroke = nil :: UIStroke?,
	InspectorStrokeGrad = nil :: UIGradient?,
	InspectorTopGlow = nil :: Frame?,
	PortraitHost = nil :: Frame?,
	NameLbl = nil :: TextLabel?,
	RarityBadge = nil :: TextLabel?,
	RarityGrad = nil :: UIGradient?,
	LvLbl = nil :: TextLabel?,
	RolePill = nil :: TextLabel?,
	ImmortalPill = nil :: TextLabel?,
	RecallBtn = nil :: TextButton?,
	EmptyLbl = nil :: TextLabel?,
	Content = nil :: Frame?,
	StatSegs = { HP = {}, ATK = {}, NRG = {} },
	CtaBtn = nil :: TextButton?,
	CtaLbl = nil :: TextLabel?,
	CtaStroke = nil :: UIStroke?,
	CardRefs = {} :: { [string]: any },
	SelectedGuid = nil :: string?,
	LastClickGuid = nil :: string?,
	LastClickTime = 0,
}
local cachedBagUnits: { ProtoConfig.BagUnitEntry } = {}
local cachedMaxDeploy = ProtoConfig.MAX_DEPLOY_UNITS
local activeBagFilter = "ALL" -- "ALL" | "Attack" | "Support" | "Deployed"
local activeBagSort = "Rarity" -- "Rarity" | "Level"

local guideModalOverlay: Frame; local guideTabButtons: { { Btn: TextButton, Stroke: UIStroke } } = {}; local guideTabPages: { Frame } = {}; local activeGuideTab = 1
local comboWrapper: Frame; local comboPunchScale: UIScale; local comboStroke: UIStroke; local comboHitsLbl: TextLabel; local comboTierLbl: TextLabel; local comboBonusLbl: TextLabel
local cutInBanner: Frame; local cutInAccentBar: Frame; local cutInStroke: UIStroke; local cutInTitleLbl: TextLabel; local cutInToken = 0
local buffModalOverlay: Frame; local buffCardsContainer: Frame; local buffModalPanelScale: UIScale? = nil
local summaryOverlay: Frame; local summaryCard: Frame; local summaryTitle: TextLabel; local summaryStats: TextLabel; local btnNextFloor: TextButton
local floorSelectorOverlay: Frame; local floorSelectorBadges: { [number]: TextLabel } = {}
local raidBurnStrip: Frame; local raidBurnStatusLbl: TextLabel
local latestFloorNum = 1; local latestPhase = "Prep"; local latestUnburnedStructures: { { Id: string, Name: string, Position: Vector3 } } = {}
local cachedGold = 0

local function addCorner(p: GuiObject, r: UDim) local c = Instance.new("UICorner"); c.CornerRadius = r; c.Parent = p end
local function addStroke(p: GuiObject, col: Color3?, thick: number?, trans: number?): UIStroke
	local s = Instance.new("UIStroke"); s.Color = col or THEME.Border; s.Thickness = thick or 1.4; s.Transparency = if trans ~= nil then trans else 0.16; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p; return s
end
local function addGrad(g: GuiObject, topC: Color3, botC: Color3, rot: number?): UIGradient
	local gr = Instance.new("UIGradient"); gr.Rotation = rot or 90; gr.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, topC), ColorSequenceKeypoint.new(1, botC) }); gr.Parent = g; return gr
end
local panelScales: { UIScale } = {}
local function attachScale(g: GuiObject)
	local s = Instance.new("UIScale"); s.Scale = 1; s.Parent = g; table.insert(panelScales, s)
end
local function updateScale()
	local cam = Workspace.CurrentCamera; if not cam or cam.ViewportSize.Y <= 0 then return end
	local vp = cam.ViewportSize
	local sc = math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.72, 1.05)
	for _, s in ipairs(panelScales) do if s.Parent then s.Scale = sc end end
	if buffModalPanelScale and buffModalPanelScale.Parent then
		buffModalPanelScale.Scale = math.clamp(math.min((vp.X - 24) / 812, (vp.Y - 18) / 448), 0.52, 1.05)
	end
	if BAG.ModalScale and BAG.ModalScale.Parent then
		BAG.ModalScale.Scale = math.clamp(math.min((vp.X - 36) / 720, (vp.Y - 118) / 442), 0.54, 1.02)
	end
end

local function mkPartUI(parent: Instance, sz: UDim2, pos: UDim2, col: Color3, rot: number?, trans: number?, corner: UDim?, z: number?): Frame
	local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.Size = sz; f.Position = pos
	f.BackgroundColor3 = col; f.BackgroundTransparency = trans or 0; f.BorderSizePixel = 0
	if rot then f.Rotation = rot end; if z then f.ZIndex = z end
	if corner then addCorner(f, corner) end; f.Parent = parent; return f
end

-- ============================================================================
-- AAA 2D PAINTED ART REGISTRY & 5-LAYER CYBER-GLASS METALLIC CHROME SYSTEM
-- ============================================================================
local CHROME_IDS = {
	BrandM = "rbxassetid://97034973264891",
	RibbonBanner = "rbxassetid://122807837992689",
	HudPattern = "rbxassetid://73814510178920",
	RadialGlow = "rbxassetid://128172340111730",
	InnerCard = "rbxassetid://90017499793814",
	ModalPanel = "rbxassetid://96997664398552",
	BtnJuicy = "rbxassetid://120020604136785",
	ProgressTrack = "rbxassetid://71057250960984",
	ProgressFill = "rbxassetid://94923557228430",
	SettingsAtlas = "rbxassetid://108829549285733",
}

local BUFF_SCENE_BANNERS: { [string]: string } = {
	WarlordFury = "Banner_CrimsonArena",
	AegisBlessing = "Banner_AstralCitadel",
	ThunderTempo = "Banner_SaiyanCrater",
	BloodSiphon = "Banner_ShibuyaShrine",
	ExecutionerEdge = "Banner_EclipseNexus",
	StormSeal = "Banner_MythrilStorm",
}

local BUFF_MANIFEST_KEYS: { [string]: string } = {
	WarlordFury = "Proto_Buff_WarlordFury",
	AegisBlessing = "Proto_Buff_AegisBlessing",
	ThunderTempo = "Proto_Buff_ThunderTempo",
	BloodSiphon = "Proto_Buff_BloodSiphon",
	ExecutionerEdge = "Proto_Buff_ExecutionerEdge",
	StormSeal = "Proto_Buff_StormSeal",
}

local DROP_MANIFEST_KEYS: { [string]: string } = {
	FireBomb = "Proto_Drop_FireBomb",
	FrostBomb = "Proto_Drop_FrostBomb",
	EnergyOrb = "Proto_Drop_EnergyOrb",
	ThunderScroll = "Proto_Drop_ThunderScroll",
	VortexOrb = "Proto_Drop_VortexOrb",
}

local function resolveManifestId(key: string, fallbackId: string): string
	if AnimeArtManifest and type(AnimeArtManifest.GetImageId) == "function" then
		local ok, id = pcall(AnimeArtManifest.GetImageId, key)
		if ok and typeof(id) == "string" and id ~= "" then
			return id
		end
	end
	return fallbackId
end

local function applyArtToImage(img: ImageLabel, manifestKey: string, fallbackId: string?)
	img.ImageRectOffset = Vector2.zero
	img.ImageRectSize = Vector2.zero
	if AnimeArtManifest and type(AnimeArtManifest.GetEntry) == "function" then
		local okE, entry = pcall(AnimeArtManifest.GetEntry, manifestKey)
		local okId, resolvedId = pcall(AnimeArtManifest.GetImageId, manifestKey)
		if okId and typeof(resolvedId) == "string" and resolvedId ~= "" then
			img.Image = resolvedId
			if okE and typeof(entry) == "table" and entry.Id == resolvedId then
				if typeof(entry.ImageRectOffset) == "Vector2" then img.ImageRectOffset = entry.ImageRectOffset end
				if typeof(entry.ImageRectSize) == "Vector2" then img.ImageRectSize = entry.ImageRectSize end
			end
			return
		end
	end
	if fallbackId then img.Image = fallbackId end
end

local function isBespokeUIArtOverride(manifestKey: string): boolean
	if not (AnimeArtManifest and type(AnimeArtManifest.GetEntry) == "function" and type(AnimeArtManifest.GetImageId) == "function") then
		return false
	end
	local okE, entry = pcall(AnimeArtManifest.GetEntry, manifestKey)
	local okId, resolvedId = pcall(AnimeArtManifest.GetImageId, manifestKey)
	return okE and okId and typeof(entry) == "table" and typeof(resolvedId) == "string" and resolvedId ~= "" and entry.Id ~= resolvedId
end

local function addRadialGlow(parent: Instance, col: Color3, sz: UDim2, pos: UDim2, trans: number, z: number): ImageLabel
	local g = Instance.new("ImageLabel")
	g.Name = "AmbientRadialGlow"
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Position = pos
	g.Size = sz
	g.BackgroundTransparency = 1
	g.Image = resolveManifestId("Summon_RadialGlow", CHROME_IDS.RadialGlow)
	g.ImageColor3 = col
	g.ImageTransparency = trans
	g.ScaleType = Enum.ScaleType.Fit
	g.ZIndex = z
	g.Parent = parent
	return g
end

type CyberGlassOpts = {
	AccentColor: Color3?,
	BorderTop: Color3?,
	BorderMid: Color3?,
	BorderBot: Color3?,
	StrokeThickness: number?,
	StrokeTransparency: number?,
	BgTop: Color3?,
	BgMid: Color3?,
	BgBot: Color3?,
	BgTransparency: number?,
	CornerRadius: UDim?,
	PatternTransparency: number?,
	SheenTransparency: number?,
	SkipFullScaleChildren: boolean?,
	AddBrackets: boolean?,
	BracketColor: Color3?,
	ZBase: number?,
}

local function applyCyberGlassChrome(frame: GuiObject, opts: CyberGlassOpts?): (UIStroke, UIGradient)
	local o: CyberGlassOpts = opts or {}
	local accent = o.AccentColor or THEME.BorderCyan
	local zBase = o.ZBase or (frame.ZIndex + 1)

	-- Layer 1: Rich 3-stop Deep Sapphire-Obsidian Gradient Fill
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BackgroundTransparency = if o.BgTransparency ~= nil then o.BgTransparency else 0.12
	frame.BorderSizePixel = 0
	if o.CornerRadius then addCorner(frame, o.CornerRadius) end

	local bgGrad = Instance.new("UIGradient")
	bgGrad.Name = "SapphireGlassGradient"
	bgGrad.Rotation = 90
	bgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, o.BgTop or Color3.fromRGB(24, 36, 58)),
		ColorSequenceKeypoint.new(0.46, o.BgMid or Color3.fromRGB(12, 18, 32)),
		ColorSequenceKeypoint.new(1, o.BgBot or Color3.fromRGB(7, 10, 19)),
	})
	bgGrad.Parent = frame

	-- Layer 4: Directional Metallic Gradient UIStroke (bright specular corners -> steel mid -> glowing edge)
	local stroke = addStroke(frame, Color3.new(1, 1, 1), o.StrokeThickness or 1.5, if o.StrokeTransparency ~= nil then o.StrokeTransparency else 0.14)
	local stGrad = Instance.new("UIGradient")
	stGrad.Name = "MetallicStrokeGradient"
	stGrad.Rotation = 38
	stGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, o.BorderTop or accent:Lerp(Color3.new(1, 1, 1), 0.35)),
		ColorSequenceKeypoint.new(0.48, o.BorderMid or accent:Lerp(Color3.fromRGB(36, 52, 78), 0.55)),
		ColorSequenceKeypoint.new(1, o.BorderBot or accent),
	})
	stGrad.Parent = stroke

	if not o.SkipFullScaleChildren then
		-- Layer 2: Micro-Tech Pattern Texture Overlay (Chrome_HudPattern)
		local pat = Instance.new("ImageLabel")
		pat.Name = "MicroTechPattern"
		pat.Size = UDim2.fromScale(1, 1)
		pat.BackgroundTransparency = 1
		pat.Image = resolveManifestId("Chrome_HudPattern", CHROME_IDS.HudPattern)
		pat.ScaleType = Enum.ScaleType.Tile
		pat.TileSize = UDim2.fromOffset(96, 96)
		pat.ImageColor3 = accent:Lerp(Color3.fromRGB(140, 224, 255), 0.5)
		pat.ImageTransparency = if o.PatternTransparency ~= nil then o.PatternTransparency else 0.90
		pat.ZIndex = zBase
		pat.Parent = frame

		-- Layer 3: Top Specular Glass Sheen (1px beveled light catch + subtle upper glass reflection)
		local sheen = Instance.new("Frame")
		sheen.Name = "TopSpecularSheen"
		sheen.AnchorPoint = Vector2.new(0.5, 0)
		sheen.Position = UDim2.new(0.5, 0, 0, 1)
		sheen.Size = UDim2.new(1, -12, 0, 1)
		sheen.BackgroundColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.72)
		sheen.BackgroundTransparency = 0
		sheen.BorderSizePixel = 0
		sheen.ZIndex = zBase + 1
		sheen.Parent = frame
		local shGrad = Instance.new("UIGradient")
		shGrad.Rotation = 0
		local shPeak = if o.SheenTransparency ~= nil then o.SheenTransparency else 0.34
		shGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.22, shPeak + 0.18),
			NumberSequenceKeypoint.new(0.5, shPeak),
			NumberSequenceKeypoint.new(0.78, shPeak + 0.18),
			NumberSequenceKeypoint.new(1, 1),
		})
		shGrad.Parent = sheen

		local glassWash = Instance.new("Frame")
		glassWash.Name = "TopGlassReflection"
		glassWash.Size = UDim2.new(1, 0, 0, 14)
		glassWash.BackgroundColor3 = Color3.fromRGB(190, 226, 255)
		glassWash.BackgroundTransparency = 0.92
		glassWash.BorderSizePixel = 0
		glassWash.ZIndex = zBase
		glassWash.Parent = frame
		local gwGrad = Instance.new("UIGradient")
		gwGrad.Rotation = 90
		gwGrad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		gwGrad.Parent = glassWash

		-- Optional clean inset cyber L-brackets (zero floating rotated sticks!)
		if o.AddBrackets then
			local bCol = o.BracketColor or accent
			for _, cSpec in ipairs({
				{ ax = 0, ay = 0, px = UDim2.fromOffset(3, 3) },
				{ ax = 1, ay = 0, px = UDim2.new(1, -3, 0, 3) },
				{ ax = 0, ay = 1, px = UDim2.new(0, 3, 1, -3) },
				{ ax = 1, ay = 1, px = UDim2.new(1, -3, 1, -3) },
			}) do
				local hBar = Instance.new("Frame"); hBar.AnchorPoint = Vector2.new(cSpec.ax, cSpec.ay); hBar.Position = cSpec.px; hBar.Size = UDim2.fromOffset(9, 2); hBar.BackgroundColor3 = bCol; hBar.BackgroundTransparency = 0.14; hBar.BorderSizePixel = 0; hBar.ZIndex = zBase + 2; hBar.Parent = frame
				local vBar = Instance.new("Frame"); vBar.AnchorPoint = Vector2.new(cSpec.ax, cSpec.ay); vBar.Position = cSpec.px; vBar.Size = UDim2.fromOffset(2, 9); vBar.BackgroundColor3 = bCol; vBar.BackgroundTransparency = 0.14; vBar.BorderSizePixel = 0; vBar.ZIndex = zBase + 2; vBar.Parent = frame
			end
		end
	end

	return stroke, stGrad
end

local function mountPaintedDockIcon(parent: Frame, manifestKey: string, glowCol: Color3, zBase: number): ImageLabel
	for _, c in ipairs(parent:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	addRadialGlow(parent, glowCol, UDim2.fromOffset(38, 38), UDim2.fromScale(0.5, 0.5), 0.72, zBase)
	local img = Instance.new("ImageLabel")
	img.Name = "Painted2DIcon"
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.Size = UDim2.fromScale(1, 1)
	img.BackgroundTransparency = 1
	img.ScaleType = Enum.ScaleType.Fit
	img.ZIndex = zBase + 1
	img.Parent = parent
	applyArtToImage(img, manifestKey, nil)
	return img
end

local function mountDropPaintedIcon(parent: Frame, dropId: string, col: Color3, zBase: number)
	for _, c in ipairs(parent:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	addRadialGlow(parent, col, UDim2.fromOffset(36, 36), UDim2.fromScale(0.5, 0.5), 0.66, zBase)
	local img = Instance.new("ImageLabel")
	img.Name = "Drop2DIcon"
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.Size = UDim2.fromScale(0.96, 0.96)
	img.BackgroundTransparency = 1
	img.ScaleType = Enum.ScaleType.Fit
	img.ZIndex = zBase + 1
	img.Parent = parent
	local key = DROP_MANIFEST_KEYS[dropId] or "Proto_Drop_EnergyOrb"
	applyArtToImage(img, key, nil)
end

local function buildHamburgerIcon(parent: Frame, col: Color3)
	for _, yScale in ipairs({ 0.26, 0.50, 0.74 }) do
		mkPartUI(parent, UDim2.fromOffset(15, 2), UDim2.fromScale(0.5, yScale), col, 0, 0, UDim.new(1, 0), 4)
	end
end

-- ============================================================================
-- AAA 2D ILLUSTRATED TAROT BUFF ARTWORK & ACTIVE BUFFS DRAWER
-- ============================================================================
local BUFF_CARD_META: { [string]: { Pill: string, Stat: string } } = {
	WarlordFury = { Pill = "ATK+", Stat = "+35% ATK" },
	AegisBlessing = { Pill = "HP+", Stat = "+40% HP + FULL HEAL" },
	ThunderTempo = { Pill = "SPD+", Stat = "+35% TỐC ĐÁNH" },
	BloodSiphon = { Pill = "LIFE", Stat = "+22% HÚT MÁU" },
	ExecutionerEdge = { Pill = "CRIT", Stat = "+35% CRIT x2" },
	StormSeal = { Pill = "ZAP", Stat = "280 SÉT / 3s" },
}

local function mount2DBuffArt(container: GuiObject, buffId: string, col: Color3, isFullCard: boolean, zBase: number)
	for _, c in ipairs(container:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local manifestKey = BUFF_MANIFEST_KEYS[buffId] or "Proto_Buff_WarlordFury"
	if isBespokeUIArtOverride(manifestKey) then
		-- Full-bleed bespoke 2D painted Tarot illustration (when bulk-imported into ReplicatedStorage.UIArt)
		local fullImg = Instance.new("ImageLabel")
		fullImg.Name = "BespokeBuffPainting"
		fullImg.Size = UDim2.fromScale(1, 1)
		fullImg.BackgroundTransparency = 1
		fullImg.ScaleType = Enum.ScaleType.Crop
		fullImg.ZIndex = zBase
		fullImg.Parent = container
		applyArtToImage(fullImg, manifestKey, nil)
		return
	end

	-- 2D Painted Cel-Shaded Anime Scene Backdrop (Crop-filled) + Luminous Radial Backlight + Painted 2D Focal Anime Emblem
	local sceneKey = BUFF_SCENE_BANNERS[buffId] or "Banner_CrimsonArena"
	local bgImg = Instance.new("ImageLabel")
	bgImg.Name = "BuffSceneBackdrop"
	bgImg.Size = UDim2.fromScale(1, 1)
	bgImg.BackgroundTransparency = 1
	bgImg.ScaleType = Enum.ScaleType.Crop
	bgImg.ImageColor3 = col:Lerp(Color3.new(1, 1, 1), 0.62)
	bgImg.ImageTransparency = 0.08
	bgImg.ZIndex = zBase
	bgImg.Parent = container
	applyArtToImage(bgImg, sceneKey, nil)

	-- Soft color atmosphere tint + glowing radial spotlight behind focal 2D emblem
	local tint = Instance.new("Frame")
	tint.Size = UDim2.fromScale(1, 1)
	tint.BackgroundColor3 = col:Lerp(Color3.fromRGB(10, 14, 24), 0.72)
	tint.BackgroundTransparency = 0.42
	tint.BorderSizePixel = 0
	tint.ZIndex = zBase + 1
	tint.Parent = container

	addRadialGlow(
		container,
		col:Lerp(THEME.Gold, 0.25),
		if isFullCard then UDim2.fromOffset(170, 170) else UDim2.fromOffset(56, 56),
		UDim2.fromScale(0.5, if isFullCard then 0.46 else 0.5),
		if isFullCard then 0.32 else 0.40,
		zBase + 2
	)

	local focal = Instance.new("ImageLabel")
	focal.Name = "BuffFocal2DArt"
	focal.AnchorPoint = Vector2.new(0.5, 0.5)
	focal.Position = UDim2.fromScale(0.5, if isFullCard then 0.45 else 0.5)
	focal.Size = if isFullCard then UDim2.fromOffset(102, 102) else UDim2.fromOffset(36, 36)
	focal.BackgroundTransparency = 1
	focal.ScaleType = Enum.ScaleType.Fit
	focal.ZIndex = zBase + 3
	focal.Parent = container
	applyArtToImage(focal, manifestKey, nil)
end

local function updateBuffButtonHighlights()
	local count = #cachedActiveBuffIds
	local hasAny = count >= 1
	local goldBright = Color3.fromRGB(255, 232, 134)
	local goldBase = Color3.fromRGB(234, 185, 73)
	if btnBuff and btnBuffStroke then
		btnBuffStroke.Color = if buffDrawerOpen or hasAny then goldBright else goldBase
		btnBuffStroke.Thickness = if buffDrawerOpen then 2.1 else 1.5
		btnBuffStroke.Transparency = if buffDrawerOpen then 0 else (if hasAny then 0.04 else 0.14)
	end
	if btnBuffCountLbl then
		btnBuffCountLbl.Text = string.format("• %d", count)
		btnBuffCountLbl.TextColor3 = if buffDrawerOpen or hasAny then Color3.fromRGB(255, 228, 126) else Color3.fromRGB(198, 178, 128)
	end
end

local function refreshActiveBuffsDrawer()
	local count = #cachedActiveBuffIds
	updateBuffButtonHighlights()
	if activeBuffsTitleLbl then
		activeBuffsTitleLbl.Text = string.format("◆ BUFF ĐÃ CHỌN (%d)", count)
	end
	if not activeBuffsScroll then return end

	for _, ch in ipairs(activeBuffsScroll:GetChildren()) do
		if ch:IsA("GuiObject") and ch ~= activeBuffsEmptyLbl then ch:Destroy() end
	end

	if count == 0 then
		if activeBuffsEmptyLbl then activeBuffsEmptyLbl.Visible = true end
		activeBuffsScroll.Size = UDim2.new(1, 0, 0, 56)
		activeBuffsScroll.CanvasSize = UDim2.fromOffset(0, 56)
		return
	end

	if activeBuffsEmptyLbl then activeBuffsEmptyLbl.Visible = false end
	local validCount = 0
	for idx, buffId in ipairs(cachedActiveBuffIds) do
		local def = ProtoConfig.Buffs[buffId]
		if not def then continue end
		validCount += 1
		local col = if typeof(def.Color) == "Color3" then def.Color else THEME.Gold
		local meta = BUFF_CARD_META[buffId]

		local row = Instance.new("Frame")
		row.Name = "ActiveBuffRow_" .. tostring(idx) .. "_" .. buffId
		row.LayoutOrder = idx
		row.Size = UDim2.new(1, -18, 0, 56)
		row.ClipsDescendants = true
		row.ZIndex = 36
		row.Parent = activeBuffsScroll
		applyCyberGlassChrome(row, {
			AccentColor = col,
			BorderTop = col:Lerp(THEME.Gold, 0.35),
			BorderBot = col,
			StrokeThickness = 1.2,
			StrokeTransparency = 0.24,
			CornerRadius = UDim.new(0, 7),
			PatternTransparency = 0.93,
			ZBase = 36,
		})

		-- Category color side-bar (3px)
		local sideBar = Instance.new("Frame")
		sideBar.Position = UDim2.fromOffset(0, 6)
		sideBar.Size = UDim2.new(0, 3, 1, -12)
		sideBar.BackgroundColor3 = col
		sideBar.BorderSizePixel = 0
		sideBar.ZIndex = 38
		sideBar.Parent = row
		addCorner(sideBar, UDim.new(1, 0))

		-- 46x46 Rounded Gold-Framed Real 2D Painted Illustration Thumbnail
		local thumb = Instance.new("Frame")
		thumb.Name = "Buff2DThumbnail"
		thumb.AnchorPoint = Vector2.new(0, 0.5)
		thumb.Position = UDim2.new(0, 8, 0.5, 0)
		thumb.Size = UDim2.fromOffset(44, 44)
		thumb.BackgroundColor3 = Color3.fromRGB(10, 14, 24)
		thumb.BorderSizePixel = 0
		thumb.ClipsDescendants = true
		thumb.ZIndex = 38
		thumb.Parent = row
		addCorner(thumb, UDim.new(0, 7))
		addStroke(thumb, Color3.fromRGB(244, 206, 108), 1.3, 0.10)
		mount2DBuffArt(thumb, buffId, col, false, 39)

		-- Bold gold Title
		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.fromOffset(60, 7)
		titleLbl.Size = UDim2.new(1, -118, 0, 18)
		titleLbl.BackgroundTransparency = 1
		titleLbl.FontFace = FONT_BLACK
		titleLbl.TextSize = 12
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.TextColor3 = Color3.fromRGB(245, 212, 118)
		titleLbl.Text = def.Title
		titleLbl.ZIndex = 39
		titleLbl.Parent = row

		-- Compact category tag pill
		local catChip = Instance.new("TextLabel")
		catChip.AnchorPoint = Vector2.new(1, 0)
		catChip.Position = UDim2.new(1, -8, 0, 8)
		catChip.Size = UDim2.fromOffset(44, 15)
		catChip.BackgroundColor3 = col:Lerp(Color3.fromRGB(10, 14, 24), 0.72)
		catChip.BorderSizePixel = 0
		catChip.FontFace = FONT_BLACK
		catChip.TextSize = 9
		catChip.TextColor3 = col:Lerp(Color3.new(1, 1, 1), 0.40)
		catChip.Text = if meta then meta.Pill else def.Badge
		catChip.ZIndex = 39
		catChip.Parent = row
		addCorner(catChip, UDim.new(1, 0))
		addStroke(catChip, col, 1.0, 0.28)

		-- Crisp readable EffectText (#CBD5E1)
		local effLbl = Instance.new("TextLabel")
		effLbl.Position = UDim2.fromOffset(60, 27)
		effLbl.Size = UDim2.new(1, -68, 0, 22)
		effLbl.BackgroundTransparency = 1
		effLbl.FontFace = FONT_MEDIUM
		effLbl.TextSize = 11
		effLbl.TextXAlignment = Enum.TextXAlignment.Left
		effLbl.TextTruncate = Enum.TextTruncate.AtEnd
		effLbl.TextColor3 = Color3.fromRGB(210, 222, 236)
		effLbl.Text = def.EffectText
		effLbl.ZIndex = 39
		effLbl.Parent = row
	end

	if validCount == 0 then
		if activeBuffsEmptyLbl then activeBuffsEmptyLbl.Visible = true end
		activeBuffsScroll.Size = UDim2.new(1, 0, 0, 56)
		activeBuffsScroll.CanvasSize = UDim2.fromOffset(0, 56)
	else
		local contentH = 14 + validCount * 56 + math.max(0, validCount - 1) * 6
		activeBuffsScroll.Size = UDim2.new(1, 0, 0, math.min(248, contentH))
		activeBuffsScroll.CanvasSize = UDim2.fromOffset(0, contentH)
	end
end

function ProtoHUD.SetBuffDrawerVisible(vis: boolean)
	buffDrawerOpen = vis
	if activeBuffsDrawer then
		if vis then
			refreshActiveBuffsDrawer()
			activeBuffsDrawer.Position = UDim2.new(1, -12, 1, -64)
			activeBuffsDrawer.Visible = true
			TweenService:Create(activeBuffsDrawer, TweenInfo.new(0.20, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Position = UDim2.new(1, -12, 1, -76),
			}):Play()
		else
			activeBuffsDrawer.Visible = false
		end
	end
	updateBuffButtonHighlights()
end
function ProtoHUD.ToggleBuffDrawer() ProtoHUD.SetBuffDrawerVisible(not buffDrawerOpen) end
function ProtoHUD.IsBuffDrawerVisible(): boolean return buffDrawerOpen and activeBuffsDrawer ~= nil and activeBuffsDrawer.Visible end

-- ============================================================================
-- 2-COLUMN CYBER-TACTICAL GLASSMORPHISM TÚI TƯỚNG MODAL & LIVE INSPECTOR
-- ============================================================================
function BAG.AddSoftTopBloom(parent: Instance, col: Color3, heightScale: number, topTrans: number, z: number): Frame
	local bloom = Instance.new("Frame")
	bloom.Name = "SoftTopBloom"
	bloom.Size = UDim2.new(1, 0, heightScale, 0)
	bloom.Position = UDim2.fromOffset(0, 0)
	bloom.BackgroundColor3 = col
	bloom.BackgroundTransparency = 0
	bloom.BorderSizePixel = 0
	bloom.ZIndex = z
	bloom.Parent = parent
	addCorner(bloom, UDim.new(0, 8))
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, topTrans),
		NumberSequenceKeypoint.new(0.45, math.min(0.92, topTrans + 0.24)),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = bloom
	return bloom
end

function BAG.ComputeStats(entry: ProtoConfig.BagUnitEntry): (number, number, number)
	local unitId = tostring(entry.UnitId or "")
	local isImmortal = (entry.IsImmortal == true) or (string.lower(unitId) == "saitama")
	if isImmortal then
		return 6, 6, 6
	end

	local hpVal: number? = nil
	local atkVal: number? = nil
	local nrgScore: number? = nil

	if GameConfig and typeof(GameConfig.Units) == "table" then
		local gDef = GameConfig.Units[unitId]
		if typeof(gDef) == "table" then
			hpVal = tonumber(gDef.BaseHP)
			atkVal = tonumber(gDef.BaseDamage)
			local spd = tonumber(gDef.BaseSpeed) or 18
			local mult = tonumber(gDef.SkillMultiplier) or 1.6
			nrgScore = spd * 0.5 + mult * 8.0
		end
	end
	if (not hpVal or not atkVal) and ProtoConfig.Allies and ProtoConfig.Allies[unitId] then
		local aDef = ProtoConfig.Allies[unitId]
		hpVal = hpVal or aDef.MaxHP
		atkVal = atkVal or (aDef.ATK * 2.2)
		nrgScore = nrgScore or ((aDef.EnergyPerHit or 18) + (aDef.UltMult or 2.2) * 5)
	end

	local rarOrder = (RARITY_STYLE[entry.Rarity] and RARITY_STYLE[entry.Rarity].Order) or 1
	local lvBonus = math.floor(math.max(0, (entry.Level or 1) - 1) / 15)

	local hpSegs = if hpVal
		then math.clamp(math.round(1.5 + (hpVal / 460)) + lvBonus, 2, 6)
		else math.clamp(2 + rarOrder, 2, 6)
	local atkSegs = if atkVal
		then math.clamp(math.round(1.4 + (atkVal / 105)) + lvBonus, 2, 6)
		else math.clamp(2 + rarOrder, 2, 6)
	local nrgSegs = if nrgScore
		then math.clamp(math.round(1.2 + (nrgScore / 11.5)), 2, 6)
		else math.clamp(2 + math.min(rarOrder, 3), 2, 6)

	if string.lower(unitId) == "luffy" then
		hpSegs = math.max(hpSegs, 5); atkSegs = math.max(atkSegs, 4); nrgSegs = math.max(nrgSegs, 4)
	elseif string.lower(unitId) == "gon" then
		hpSegs = math.clamp(hpSegs, 3, 4); atkSegs = math.clamp(atkSegs, 4, 5); nrgSegs = math.clamp(nrgSegs, 3, 4)
	end

	return hpSegs, atkSegs, nrgSegs
end

function BAG.UpdateCardHighlights()
	for guid, ref in pairs(BAG.CardRefs) do
		local isSel = (BAG.SelectedGuid ~= nil and guid == BAG.SelectedGuid)
		local col = ref.RarityCol
		ref.Stroke.Thickness = if isSel then 2.4 else 1.3
		ref.Stroke.Transparency = if isSel then 0 else 0.24
		ref.StrokeGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, col:Lerp(Color3.new(1, 1, 1), if isSel then 0.50 else 0.22)),
			ColorSequenceKeypoint.new(0.48, if isSel then col else col:Lerp(Color3.fromRGB(36, 52, 78), 0.56)),
			ColorSequenceKeypoint.new(1, col),
		})
	end
end

function BAG.RefreshInspector(selectedEntry: ProtoConfig.BagUnitEntry?, deployedCount: number)
	if not BAG.InspectorCard then return end
	firstBagDeployBtn = nil
	firstBagActionBtn = nil

	if not selectedEntry then
		if BAG.Content then BAG.Content.Visible = false end
		if BAG.EmptyLbl then BAG.EmptyLbl.Visible = true end
		BAG.InspectorStroke.Color = Color3.new(1, 1, 1)
		BAG.InspectorStrokeGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(92, 134, 168)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(44, 62, 86)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(72, 112, 146)),
		})
		BAG.InspectorTopGlow.BackgroundColor3 = THEME.BorderCyan
		BAG.InspectorTopGlow.Visible = false
		return
	end

	if BAG.Content then BAG.Content.Visible = true end
	if BAG.EmptyLbl then BAG.EmptyLbl.Visible = false end

	local rar = tostring(selectedEntry.Rarity or "SR")
	local rst = RARITY_STYLE[rar] or RARITY_STYLE.SR
	local isImmortal = (selectedEntry.IsImmortal == true) or (string.lower(tostring(selectedEntry.UnitId or "")) == "saitama")
	local isGold = isImmortal or (rar == "UR" or rar == "SSR" or rar == "SR")
	local accentCol = if isImmortal then Color3.fromRGB(255, 206, 76) elseif isGold then Color3.fromRGB(242, 194, 78) else Color3.fromRGB(76, 200, 255)

	BAG.InspectorStroke.Thickness = 1.8
	BAG.InspectorStroke.Transparency = 0.04
	BAG.InspectorStrokeGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, accentCol:Lerp(Color3.new(1, 1, 1), 0.44)),
		ColorSequenceKeypoint.new(0.48, accentCol:Lerp(Color3.fromRGB(48, 62, 88), 0.42)),
		ColorSequenceKeypoint.new(1, accentCol),
	})
	BAG.InspectorTopGlow.BackgroundColor3 = accentCol
	BAG.InspectorTopGlow.Visible = true

	-- Rebuild 3D Bust Portrait inside Top Showcase
	for _, ch in ipairs(BAG.PortraitHost:GetChildren()) do
		if ch:IsA("GuiObject") then ch:Destroy() end
	end
	if PortraitRenderer and type(PortraitRenderer.AttachUnitBustPortrait) == "function" then
		pcall(PortraitRenderer.AttachUnitBustPortrait, BAG.PortraitHost, selectedEntry.UnitId, false)
	end

	-- Identity Header
	BAG.NameLbl.Text = string.upper(tostring(selectedEntry.Name or selectedEntry.UnitId))
	BAG.RarityBadge.Text = rar
	BAG.RarityBadge.TextColor3 = Color3.fromRGB(12, 15, 22)
	BAG.RarityGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rst.BadgeBg:Lerp(Color3.new(1, 1, 1), 0.24)),
		ColorSequenceKeypoint.new(1, rst.BadgeBg:Lerp(Color3.fromRGB(0, 0, 0), 0.16)),
	})
	BAG.LvLbl.Text = string.format("LV.%02d", math.max(1, tonumber(selectedEntry.Level) or 1))
	BAG.RolePill.Text = if selectedEntry.Role == "Support" then "HỖ TRỢ" else "TẤN CÔNG"
	BAG.ImmortalPill.Visible = isImmortal
	BAG.RecallBtn.Visible = (selectedEntry.IsDeployed == true) and (deployedCount > 1) and (not isImmortal)

	-- 6-Segment LED Stat Bars (MÁU / CÔNG / NỘ)
	local hpSegs, atkSegs, nrgSegs = BAG.ComputeStats(selectedEntry)
	local unlitCol = Color3.fromRGB(37, 50, 68)
	local hpLit = if isImmortal then Color3.fromRGB(255, 214, 88) else Color3.fromRGB(50, 238, 142)
	local atkLit = if isImmortal then Color3.fromRGB(255, 214, 88) else Color3.fromRGB(247, 185, 62)
	local nrgLit = if isImmortal then Color3.fromRGB(255, 214, 88) else Color3.fromRGB(56, 210, 255)

	for i = 1, 6 do
		local fHp = BAG.StatSegs.HP[i]
		if fHp then
			local lit = (i <= hpSegs)
			fHp.BackgroundColor3 = if lit then hpLit else unlitCol
			fHp.BackgroundTransparency = if lit then 0 else 0.25
		end
		local fAtk = BAG.StatSegs.ATK[i]
		if fAtk then
			local lit = (i <= atkSegs)
			fAtk.BackgroundColor3 = if lit then atkLit else unlitCol
			fAtk.BackgroundTransparency = if lit then 0 else 0.25
		end
		local fNrg = BAG.StatSegs.NRG[i]
		if fNrg then
			local lit = (i <= nrgSegs)
			fNrg.BackgroundColor3 = if lit then nrgLit else unlitCol
			fNrg.BackgroundTransparency = if lit then 0 else 0.25
		end
	end

	-- Bottom Hero Cyan CTA ("ĐỔI VỊ TRÍ" if deployed, "ĐẶT RA SÂN" if undeployed)
	BAG.CtaBtn.Active = true
	BAG.CtaLbl.Text = if selectedEntry.IsDeployed then "ĐỔI VỊ TRÍ" else "ĐẶT RA SÂN"
	BAG.CtaStroke.Color = Color3.fromRGB(88, 234, 255)
	firstBagActionBtn = BAG.CtaBtn
	if not selectedEntry.IsDeployed then
		firstBagDeployBtn = BAG.CtaBtn
	end
end

function BAG.LaunchPlacement(entry: ProtoConfig.BagUnitEntry)
	if callbacks.OnTutorialUIEvent then callbacks.OnTutorialUIEvent("SelectedBagUnit") end
	ProtoHUD.SetBagVisible(false)
	if callbacks.OnSelectBagUnitForPlace then
		callbacks.OnSelectBagUnitForPlace(entry)
	end
end

local function refreshBagGrid()
	if not bagScrollGrid or not bagHeaderLbl then return end
	local deployedCount = 0
	for _, u in ipairs(cachedBagUnits) do if u.IsDeployed then deployedCount += 1 end end
	bagHeaderLbl.Text = string.format('<font color="#F4F9FF">TÚI TƯỚNG</font>  <font color="#F4C860">[ %d / %d ]</font>', deployedCount, cachedMaxDeploy)
	if btnUnitBagSubLbl then btnUnitBagSubLbl.Text = string.format("• %d/%d", deployedCount, cachedMaxDeploy) end

	for key, fb in pairs(BAG.FilterBtns) do
		local sel = (key == activeBagFilter)
		fb.Btn.BackgroundColor3 = Color3.new(1, 1, 1)
		fb.Btn.BackgroundTransparency = if sel then 0.06 else 0.24
		fb.Grad.Color = if sel
			then ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 108, 136)), ColorSequenceKeypoint.new(1, Color3.fromRGB(13, 58, 78)) })
			else ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(22, 33, 50)), ColorSequenceKeypoint.new(1, Color3.fromRGB(14, 22, 36)) })
		fb.Label.TextColor3 = if sel then Color3.fromRGB(246, 252, 255) else Color3.fromRGB(178, 198, 222)
		fb.Stroke.Color = if sel then Color3.fromRGB(82, 228, 255) else Color3.fromRGB(68, 92, 122)
		fb.Stroke.Thickness = if sel then 1.5 else 1.0
		fb.Stroke.Transparency = if sel then 0.04 else 0.28
		fb.Underline.Visible = sel
	end
	if BAG.SortLbl then
		BAG.SortLbl.Text = if activeBagSort == "Rarity" then "Độ hiếm" else "Cấp độ"
	end

	table.clear(BAG.CardRefs)
	for _, ch in ipairs(bagScrollGrid:GetChildren()) do
		if ch:IsA("GuiObject") then ch:Destroy() end
	end

	local filtered: { ProtoConfig.BagUnitEntry } = {}
	for _, entry in ipairs(cachedBagUnits) do
		local keep = (activeBagFilter == "ALL")
			or (activeBagFilter == "Attack" and entry.Role == "Attack")
			or (activeBagFilter == "Support" and entry.Role == "Support")
			or (activeBagFilter == "Deployed" and entry.IsDeployed)
		if keep then table.insert(filtered, entry) end
	end

	table.sort(filtered, function(a, b)
		if a.IsDeployed ~= b.IsDeployed then return a.IsDeployed end
		if activeBagSort == "Rarity" then
			local ra = (RARITY_STYLE[a.Rarity] and RARITY_STYLE[a.Rarity].Order) or 1
			local rb = (RARITY_STYLE[b.Rarity] and RARITY_STYLE[b.Rarity].Order) or 1
			if ra ~= rb then return ra > rb end
			return a.Level > b.Level
		else
			if a.Level ~= b.Level then return a.Level > b.Level end
			local ra = (RARITY_STYLE[a.Rarity] and RARITY_STYLE[a.Rarity].Order) or 1
			local rb = (RARITY_STYLE[b.Rarity] and RARITY_STYLE[b.Rarity].Order) or 1
			return ra > rb
		end
	end)

	-- Maintain valid BAG.SelectedGuid (auto-select first filtered unit when empty or filtered out)
	local selectedEntry: ProtoConfig.BagUnitEntry? = nil
	for _, entry in ipairs(filtered) do
		if BAG.SelectedGuid and entry.GUID == BAG.SelectedGuid then
			selectedEntry = entry
			break
		end
	end
	if not selectedEntry and #filtered > 0 then
		selectedEntry = filtered[1]
		BAG.SelectedGuid = selectedEntry.GUID
	elseif #filtered == 0 then
		BAG.SelectedGuid = nil
	end

	for idx, u in ipairs(filtered) do
		local rar = tostring(u.Rarity or "R")
		local rst = RARITY_STYLE[rar] or RARITY_STYLE.R
		local isImmortal = (u.IsImmortal == true) or (string.lower(tostring(u.UnitId or "")) == "saitama")
		local isGold = isImmortal or (rar == "UR" or rar == "SSR" or rar == "SR")
		local cardAccent = if isImmortal then Color3.fromRGB(255, 206, 76) elseif isGold then Color3.fromRGB(242, 194, 78) else Color3.fromRGB(76, 200, 255)
		local isSel = (selectedEntry ~= nil and u.GUID == selectedEntry.GUID)

		local cardBtn = Instance.new("TextButton")
		cardBtn.Name = "BagCard_" .. u.GUID
		cardBtn.LayoutOrder = idx
		cardBtn.Text = ""
		cardBtn.AutoButtonColor = false
		cardBtn.ClipsDescendants = true
		cardBtn.ZIndex = 38
		cardBtn.Parent = bagScrollGrid
		local cStroke, cStrokeGrad = applyCyberGlassChrome(cardBtn, {
			AccentColor = cardAccent,
			BorderTop = cardAccent:Lerp(Color3.new(1, 1, 1), if isSel then 0.50 else 0.22),
			BorderMid = if isSel then cardAccent else cardAccent:Lerp(Color3.fromRGB(36, 52, 78), 0.56),
			BorderBot = cardAccent,
			StrokeThickness = if isSel then 2.4 else 1.3,
			StrokeTransparency = if isSel then 0 else 0.24,
			BgTop = cardAccent:Lerp(Color3.fromRGB(16, 24, 40), 0.80),
			BgMid = Color3.fromRGB(12, 19, 32),
			BgBot = Color3.fromRGB(8, 13, 24),
			BgTransparency = 0.08,
			CornerRadius = UDim.new(0, 8),
			PatternTransparency = 0.93,
			ZBase = 38,
		})
		local cardScale = Instance.new("UIScale"); cardScale.Scale = 1; cardScale.Parent = cardBtn
		BAG.CardRefs[u.GUID] = { Btn = cardBtn, Stroke = cStroke, StrokeGrad = cStrokeGrad, RarityCol = cardAccent, IsImmortal = isImmortal }

		-- Smooth velvety top rarity bloom (clean anime glass depth, zero spiky star artifacts)
		BAG.AddSoftTopBloom(cardBtn, cardAccent, 0.56, 0.62, 39)

		-- Top-Left Rarity Badge + Gold Star(s) underneath
		local rBadge = Instance.new("TextLabel")
		rBadge.Position = UDim2.fromOffset(6, 6); rBadge.Size = UDim2.fromOffset(28, 15)
		rBadge.BackgroundColor3 = Color3.new(1, 1, 1); rBadge.BorderSizePixel = 0
		rBadge.FontFace = FONT_BLACK; rBadge.TextSize = 9; rBadge.TextColor3 = Color3.fromRGB(12, 15, 22)
		rBadge.Text = rar; rBadge.ZIndex = 43; rBadge.Parent = cardBtn
		addCorner(rBadge, UDim.new(0, 4))
		addGrad(rBadge, rst.BadgeBg:Lerp(Color3.new(1, 1, 1), 0.22), rst.BadgeBg:Lerp(Color3.fromRGB(0, 0, 0), 0.14), 90)

		local starLbl = Instance.new("TextLabel")
		starLbl.Position = UDim2.fromOffset(7, 22); starLbl.Size = UDim2.fromOffset(52, 11)
		starLbl.BackgroundTransparency = 1; starLbl.FontFace = FONT_BOLD; starLbl.TextSize = 9
		starLbl.TextXAlignment = Enum.TextXAlignment.Left; starLbl.TextColor3 = Color3.fromRGB(255, 214, 92)
		starLbl.Text = string.rep("★", math.clamp(u.Stars or 1, 1, 5)); starLbl.ZIndex = 43; starLbl.Parent = cardBtn

		-- Top-Right Level Tag ("LV.01")
		local lvLbl = Instance.new("TextLabel")
		lvLbl.AnchorPoint = Vector2.new(1, 0); lvLbl.Position = UDim2.new(1, -6, 0, 6); lvLbl.Size = UDim2.fromOffset(44, 15)
		lvLbl.BackgroundTransparency = 1; lvLbl.FontFace = FONT_BOLD; lvLbl.TextSize = 10
		lvLbl.TextXAlignment = Enum.TextXAlignment.Right; lvLbl.TextColor3 = Color3.fromRGB(220, 232, 248)
		lvLbl.Text = string.format("LV.%02d", math.max(1, tonumber(u.Level) or 1)); lvLbl.ZIndex = 43; lvLbl.Parent = cardBtn

		-- Center 3D Bust Portrait (Y = 16..94) + Smooth Bottom Vignette Fade
		local pBox = Instance.new("Frame")
		pBox.AnchorPoint = Vector2.new(0.5, 0); pBox.Position = UDim2.new(0.5, 0, 0, 14); pBox.Size = UDim2.fromOffset(102, 82)
		pBox.BackgroundTransparency = 1; pBox.ClipsDescendants = true; pBox.ZIndex = 40; pBox.Parent = cardBtn
		if PortraitRenderer and type(PortraitRenderer.AttachUnitBustPortrait) == "function" then
			pcall(PortraitRenderer.AttachUnitBustPortrait, pBox, u.UnitId, false)
		end

		local pVig = Instance.new("Frame")
		pVig.AnchorPoint = Vector2.new(0, 1); pVig.Position = UDim2.new(0, 0, 0, 102); pVig.Size = UDim2.new(1, 0, 0, 30)
		pVig.BackgroundColor3 = Color3.fromRGB(9, 14, 25); pVig.BorderSizePixel = 0; pVig.ZIndex = 42; pVig.Parent = cardBtn
		local pvGrad = Instance.new("UIGradient"); pvGrad.Rotation = 90
		pvGrad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.05) })
		pvGrad.Parent = pVig

		if isImmortal then
			local immPill = Instance.new("TextLabel")
			immPill.AnchorPoint = Vector2.new(1, 0); immPill.Position = UDim2.new(1, -5, 0, 22); immPill.Size = UDim2.fromOffset(48, 13)
			immPill.BackgroundColor3 = Color3.fromRGB(36, 24, 8); immPill.BorderSizePixel = 0
			immPill.FontFace = FONT_BLACK; immPill.TextSize = 8; immPill.TextColor3 = Color3.fromRGB(255, 220, 108)
			immPill.Text = "∞ BẤT TỬ"; immPill.ZIndex = 44; immPill.Parent = cardBtn
			addCorner(immPill, UDim.new(1, 0)); addStroke(immPill, Color3.fromRGB(244, 198, 78), 0.9, 0.12)
		end

		-- Bold Uppercase Unit Name (Y = 93)
		local nLbl = Instance.new("TextLabel")
		nLbl.Position = UDim2.fromOffset(6, 93); nLbl.Size = UDim2.new(1, -12, 0, 18)
		nLbl.BackgroundTransparency = 1; nLbl.FontFace = FONT_BLACK; nLbl.TextSize = 13
		nLbl.TextTruncate = Enum.TextTruncate.AtEnd; nLbl.TextColor3 = Color3.fromRGB(246, 250, 255)
		nLbl.TextStrokeColor3 = Color3.fromRGB(6, 10, 18); nLbl.TextStrokeTransparency = 0.35
		nLbl.Text = string.upper(u.Name); nLbl.ZIndex = 43; nLbl.Parent = cardBtn

		-- Bottom Status Pill (Y = 115, 22px tall)
		local statusPill = Instance.new("Frame")
		statusPill.AnchorPoint = Vector2.new(0.5, 1); statusPill.Position = UDim2.new(0.5, 0, 1, -7); statusPill.Size = UDim2.new(1, -16, 0, 22)
		statusPill.BorderSizePixel = 0; statusPill.ZIndex = 43; statusPill.Parent = cardBtn
		addCorner(statusPill, UDim.new(0, 5))
		local stLbl = Instance.new("TextLabel")
		stLbl.Size = UDim2.fromScale(1, 1); stLbl.BackgroundTransparency = 1; stLbl.FontFace = FONT_BLACK; stLbl.TextSize = 9; stLbl.ZIndex = 44; stLbl.Parent = statusPill
		if u.IsDeployed then
			statusPill.BackgroundColor3 = Color3.fromRGB(18, 61, 47)
			addStroke(statusPill, Color3.fromRGB(59, 224, 146), 1.2, 0.08)
			addGrad(statusPill, Color3.fromRGB(24, 86, 64), Color3.fromRGB(14, 48, 38), 90)
			stLbl.TextColor3 = Color3.fromRGB(214, 255, 236)
			stLbl.Text = "✓ ĐANG RA TRẬN"
		else
			statusPill.BackgroundColor3 = Color3.fromRGB(21, 40, 62)
			addStroke(statusPill, Color3.fromRGB(74, 200, 255), 1.2, 0.10)
			addGrad(statusPill, Color3.fromRGB(26, 56, 86), Color3.fromRGB(15, 32, 52), 90)
			stLbl.TextColor3 = Color3.fromRGB(204, 240, 255)
			stLbl.Text = "+ RA TRẬN"
		end

		cardBtn.MouseEnter:Connect(function()
			if BAG.SelectedGuid ~= u.GUID then
				cStroke.Transparency = 0.04
				cStroke.Thickness = 1.8
			end
		end)
		cardBtn.MouseLeave:Connect(function()
			if BAG.SelectedGuid ~= u.GUID then
				cStroke.Transparency = 0.24
				cStroke.Thickness = 1.3
			end
		end)
		cardBtn.Activated:Connect(function()
			local now = os.clock()
			local isDouble = (BAG.LastClickGuid == u.GUID and (now - BAG.LastClickTime) <= 0.36)
			BAG.LastClickGuid = u.GUID
			BAG.LastClickTime = now

			BAG.SelectedGuid = u.GUID
			BAG.UpdateCardHighlights()
			BAG.RefreshInspector(u, deployedCount)
			cardScale.Scale = 0.96
			TweenService:Create(cardScale, TweenInfo.new(0.16, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()

			if isDouble then
				BAG.LaunchPlacement(u)
			end
		end)
	end

	-- Pad grid with symmetrical Empty Ghost Slots ([ ◇ + ]) up to at least 6 slots (3x2)
	local totalSlots = math.max(6, math.ceil(#filtered / 3) * 3)
	for gIdx = #filtered + 1, totalSlots do
		local ghost = Instance.new("Frame")
		ghost.Name = "GhostSlot_" .. tostring(gIdx)
		ghost.LayoutOrder = gIdx
		ghost.BackgroundColor3 = Color3.fromRGB(14, 22, 36)
		ghost.BackgroundTransparency = 0.45
		ghost.BorderSizePixel = 0
		ghost.ZIndex = 38
		ghost.Parent = bagScrollGrid
		addCorner(ghost, UDim.new(0, 8))
		addStroke(ghost, Color3.fromRGB(51, 70, 94), 1.1, 0.34)

		-- Subtle recessed inner hairline frame matching mockup's dashed-bevel look
		local innerBox = Instance.new("Frame")
		innerBox.AnchorPoint = Vector2.new(0.5, 0.5); innerBox.Position = UDim2.fromScale(0.5, 0.5)
		innerBox.Size = UDim2.new(1, -10, 1, -10); innerBox.BackgroundTransparency = 1; innerBox.ZIndex = 39; innerBox.Parent = ghost
		addCorner(innerBox, UDim.new(0, 6))
		addStroke(innerBox, Color3.fromRGB(76, 102, 134), 1.0, 0.68)

		-- Centered crisp geometric Diamond-Plus ([ ◇ + ])
		local dia = mkPartUI(ghost, UDim2.fromOffset(22, 22), UDim2.fromScale(0.5, 0.5), Color3.new(1, 1, 1), 45, 1, UDim.new(0, 2), 40)
		addStroke(dia, Color3.fromRGB(108, 134, 166), 1.2, 0.44)
		mkPartUI(ghost, UDim2.fromOffset(10, 2), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(122, 148, 180), 0, 0.46, UDim.new(1, 0), 41)
		mkPartUI(ghost, UDim2.fromOffset(2, 10), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(122, 148, 180), 0, 0.46, UDim.new(1, 0), 41)
	end

	BAG.RefreshInspector(selectedEntry, deployedCount)

	local rows = math.max(2, math.ceil(totalSlots / 3))
	bagScrollGrid.CanvasSize = UDim2.fromOffset(0, rows * 154 + 6)
end

function ProtoHUD.UpdateUnitBag(ownedUnits: { ProtoConfig.BagUnitEntry }, maxDeploy: number)
	cachedBagUnits = ownedUnits
	cachedMaxDeploy = maxDeploy or ProtoConfig.MAX_DEPLOY_UNITS
	refreshBagGrid()
end

function ProtoHUD.SetBagVisible(vis: boolean)
	if not bagModalOverlay then return end
	if vis then
		ProtoHUD.SetBuffDrawerVisible(false)
		BAG.SelectedGuid = nil
		updateScale()
		if BAG.ModalScale then
			local tgtScale = BAG.ModalScale.Scale
			BAG.ModalScale.Scale = tgtScale * 0.94
			TweenService:Create(BAG.ModalScale, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Scale = tgtScale }):Play()
		end
	end
	bagModalOverlay.Visible = vis
	if vis then
		if callbacks.OnRequestUnitBag then callbacks.OnRequestUnitBag() end
		if callbacks.OnTutorialUIEvent then callbacks.OnTutorialUIEvent("OpenedBag") end
		refreshBagGrid()
	end
end
function ProtoHUD.ToggleBag() if bagModalOverlay then ProtoHUD.SetBagVisible(not bagModalOverlay.Visible) end end
function ProtoHUD.IsBagVisible(): boolean return bagModalOverlay ~= nil and bagModalOverlay.Visible end

function ProtoHUD.SetBagPlacementMode(bagUnit: ProtoConfig.BagUnitEntry?)
	if not placementBanner then return end
	if bagUnit then
		placementBannerLbl.Text = string.format("ĐANG ĐẶT: %s — Click ô Xanh (Cột 1–3) để đặt hoặc đè lên Tướng cũ để đổi | Chuột phải / ESC hủy", string.upper(bagUnit.Name))
		placementBanner.Visible = true
	elseif not barricadeModeArmedFlag then
		placementBanner.Visible = false
	end
end

function ProtoHUD.SetBarricadeModeArmed(armed: boolean)
	barricadeModeArmedFlag = armed
	if btnBuildBarricade and btnBuildBarricadeStroke then
		btnBuildBarricade.BackgroundColor3 = if armed then Color3.fromRGB(14, 56, 78) else Color3.fromRGB(20, 28, 42)
		btnBuildBarricadeStroke.Color = if armed then THEME.BorderCyan else Color3.fromRGB(232, 184, 82)
		btnBuildBarricadeStroke.Thickness = if armed then 2.0 else 1.4
		if btnBuildBarricadeSubLbl then
			btnBuildBarricadeSubLbl.TextColor3 = if armed then THEME.BorderCyan else Color3.fromRGB(168, 224, 198)
		end
	end
	if placementBanner then
		if armed then
			placementBannerLbl.Text = "🛡 ĐẶT RÀO TANK (6,000 HP): Click ô Cột 2–5 để đặt hoặc di dời Rào Tank | Chuột phải / ESC hủy"
			placementBanner.Visible = true
		else
			placementBanner.Visible = false
		end
	end
end

-- ============================================================================
-- HOTBAR, QTE, COMBO, GUIDE & BUFF MODALS
-- ============================================================================
local function updateElementalLegendVisibility()
	if not elementalLegendStrip then return end
	local inCombatDock = combatTray and combatTray.Visible == true
	local isDropTutorial = tutorialActiveFlag and (string.sub(tutorialHighlightTarget, 1, 9) == "WorldDrop" or string.sub(tutorialHighlightTarget, 1, 10) == "HotbarSlot")
	local isHotbarFocus = (hoveredSlot ~= nil) or (activeAimingSlot ~= nil)
	elementalLegendStrip.Visible = inCombatDock and (isDropTutorial or isHotbarFocus)
	if tooltipBar then
		tooltipBar.Position = UDim2.new(1, -12, 1, if elementalLegendStrip.Visible then -108 else -76)
	end
end

local function updateTooltip()
	if not tooltipBar then return end
	local idx = activeAimingSlot or hoveredSlot
	local dropId = if idx then cachedHotbarIds[idx] else nil
	local def = if dropId then ProtoConfig.BattleDrops[dropId] else nil
	if def then tooltipLbl.Text = def.Tooltip; tooltipBar.Visible = true else tooltipBar.Visible = false end
	updateElementalLegendVisibility()
end

local function refreshHotbarVisuals()
	for i = 1, ProtoConfig.MAX_HOTBAR_SLOTS do
		local ui = hotbarSlotsUI[i]; if not ui then continue end
		local dropId = cachedHotbarIds[i]
		local def = if dropId then ProtoConfig.BattleDrops[dropId] else nil
		local isAim = (activeAimingSlot == i and def ~= nil)
		if def then
			ui.EmptyLbl.Visible = false; ui.IconContainer.Visible = true; ui.Ribbon.Visible = true
			if ui.CurrentDropId ~= dropId then
				ui.CurrentDropId = dropId
				mountDropPaintedIcon(ui.IconContainer, dropId, def.Color, 23)
			end
			ui.Ribbon.Text = def.Name; ui.Ribbon.BackgroundColor3 = def.Color:Lerp(Color3.fromRGB(12, 16, 26), 0.42); ui.Ribbon.TextColor3 = Color3.new(1, 1, 1)
			ui.Btn.BackgroundColor3 = def.Color:Lerp(Color3.fromRGB(12, 18, 30), if isAim then 0.56 else 0.82)
			ui.Stroke.Color = def.Color; ui.Stroke.Thickness = if isAim then 2.6 else 1.8; ui.Stroke.Transparency = 0.04
		else
			ui.CurrentDropId = nil; ui.EmptyLbl.Visible = true; ui.IconContainer.Visible = false; ui.Ribbon.Visible = false
			ui.Btn.BackgroundColor3 = Color3.fromRGB(14, 20, 32); ui.Stroke.Color = THEME.Border; ui.Stroke.Thickness = 1.1; ui.Stroke.Transparency = 0.42
		end
	end
	updateTooltip()
end

function ProtoHUD.SetSelectedUnit(uid: string?)
	currentSelectedUid = uid
	for _, card in pairs(prepUnitCards) do
		local sel = (uid ~= nil and card.Uid == uid)
		local targetCol = if sel then Color3.fromRGB(255, 226, 118) else card.BaseBorderColor
		if card.StrokeGrad then
			card.StrokeGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, targetCol:Lerp(Color3.new(1, 1, 1), if sel then 0.45 else 0.30)),
				ColorSequenceKeypoint.new(0.48, targetCol:Lerp(Color3.fromRGB(36, 52, 78), if sel then 0.25 else 0.52)),
				ColorSequenceKeypoint.new(1, targetCol),
			})
		else
			card.Stroke.Color = targetCol
		end
		card.Stroke.Thickness = if sel then 2.2 else 1.5
		card.Stroke.Transparency = if sel then 0 else 0.14
	end
end
function ProtoHUD.SetFlagModeArmed(armed: boolean)
	flagArmedFlag = armed
	if btnFlag then
		btnFlag.BackgroundColor3 = if armed then Color3.fromRGB(26, 98, 168) else Color3.fromRGB(18, 30, 48)
	end
	if btnFlagStroke then
		btnFlagStroke.Color = if armed then THEME.BorderCyan else Color3.fromRGB(88, 174, 248)
		btnFlagStroke.Thickness = if armed then 2.0 else 1.3
	end
end
function ProtoHUD.UpdateGold(gold: number, _delta: number) cachedGold = gold end
function ProtoHUD.UpdateHotbar(slots: { string })
	table.clear(cachedHotbarIds)
	for i = 1, math.min(ProtoConfig.MAX_HOTBAR_SLOTS, #slots) do cachedHotbarIds[i] = tostring(slots[i]) end
	if activeAimingSlot and not cachedHotbarIds[activeAimingSlot] then activeAimingSlot = nil end
	refreshHotbarVisuals()
end
function ProtoHUD.SetAimingSlot(slotIndex: number?) activeAimingSlot = slotIndex; refreshHotbarVisuals() end

function ProtoHUD.ShowKeyQTE(keys: { string }, duration: number, context: string)
	if not qteFrame then return end
	for _, ch in ipairs(qteKeysContainer:GetChildren()) do if ch:IsA("GuiObject") then ch:Destroy() end end
	table.clear(qteKeycapLabels)
	qteTitleLbl.Text = if context == "BossUltimate" then "PHÁ CHIÊU CUỐI BOSS — BẤM [Q -> E -> R]!" else "KẾT ẤN BÀN PHÍM!"
	qteDuration = duration; qteEndTime = os.clock() + duration
	for i, k in ipairs(keys) do
		local cap = Instance.new("Frame"); cap.LayoutOrder = i; cap.Size = UDim2.fromOffset(52, 46)
		cap.BackgroundColor3 = if i == 1 then Color3.fromRGB(36, 52, 78) else THEME.SurfaceElevated; cap.BorderSizePixel = 0; cap.Parent = qteKeysContainer
		addCorner(cap, THEME.RadiusSmall); local st = addStroke(cap, if i == 1 then THEME.Gold else THEME.Border, if i == 1 then 2.4 else 1.4)
		local lbl = Instance.new("TextLabel"); lbl.Size = UDim2.fromScale(1, 1); lbl.BackgroundTransparency = 1; lbl.FontFace = FONT_BLACK; lbl.TextSize = 24
		lbl.TextColor3 = if i == 1 then THEME.Gold else THEME.Text; lbl.Text = k; lbl.Parent = cap
		table.insert(qteKeycapLabels, { Frame = cap, Stroke = st, Label = lbl })
	end
	qteTimerFill.Size = UDim2.fromScale(1, 1); qteFrame.Visible = true
end
function ProtoHUD.UpdateKeyQTEProgress(step: number, wrong: boolean)
	for i, cap in ipairs(qteKeycapLabels) do
		if i < step then cap.Frame.BackgroundColor3 = Color3.fromRGB(20, 88, 52); cap.Stroke.Color = THEME.Primary
		elseif i == step then cap.Frame.BackgroundColor3 = if wrong then Color3.fromRGB(130, 26, 32) else Color3.fromRGB(36, 52, 78); cap.Stroke.Color = if wrong then THEME.Danger else THEME.Gold end
	end
end
function ProtoHUD.HideKeyQTE() if qteFrame then qteFrame.Visible = false end; qteEndTime = 0 end
function ProtoHUD.UpdateEvolutionBar(_d: any) end

function ProtoHUD.UpdateComboCounter(hits: number, tierLabel: string, bonusText: string)
	if not comboWrapper then return end
	if hits <= 0 then comboWrapper.Visible = false; return end
	local col = if hits >= 50 then Color3.fromRGB(255, 86, 86) elseif hits >= 30 then Color3.fromRGB(255, 184, 52) elseif hits >= 15 then Color3.fromRGB(88, 214, 255) else THEME.Text
	comboWrapper.Visible = true; comboHitsLbl.Text = string.format("%d HIT!", hits); comboHitsLbl.TextColor3 = col
	comboStroke.Color = if hits >= 15 then col else THEME.BorderGold
	comboTierLbl.Text = if tierLabel ~= "" then tierLabel else "COMBO"; comboBonusLbl.Text = if bonusText ~= "" then bonusText else "15 HIT -> +10% CRIT"
	comboPunchScale.Scale = 1.24; TweenService:Create(comboPunchScale, TweenInfo.new(0.22, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
end

function ProtoHUD.ShowUltiCutIn(unitName: string, ultName: string, accentColor: Color3?)
	if not cutInBanner then return end; cutInToken += 1; local tok = cutInToken
	local col = if typeof(accentColor) == "Color3" then accentColor else THEME.Cyan
	cutInAccentBar.BackgroundColor3 = col; cutInStroke.Color = col; cutInTitleLbl.Text = string.format("%s — %s!", string.upper(unitName), string.upper(ultName))
	cutInBanner.Visible = true; cutInBanner.Position = UDim2.new(0, -340, 0, 62)
	TweenService:Create(cutInBanner, TweenInfo.new(0.14, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Position = UDim2.new(0, 14, 0, 62) }):Play()
	task.delay(0.75, function() if cutInToken == tok and cutInBanner then cutInBanner.Visible = false end end)
end

function ProtoHUD.SetGuideTab(tabIndex: number)
	activeGuideTab = math.clamp(tabIndex, 1, 3)
	for i, tb in ipairs(guideTabButtons) do
		local sel = (i == activeGuideTab)
		tb.Btn.BackgroundColor3 = if sel then Color3.fromRGB(40, 52, 74) else THEME.SurfaceElevated
		tb.Btn.TextColor3 = if sel then THEME.BorderGold else THEME.TextMuted; tb.Stroke.Color = if sel then THEME.BorderGold else THEME.Border
	end
	for i, pg in ipairs(guideTabPages) do pg.Visible = (i == activeGuideTab) end
end
function ProtoHUD.SetGuideVisible(vis: boolean) if guideModalOverlay then guideModalOverlay.Visible = vis; if vis then ProtoHUD.SetGuideTab(activeGuideTab) end end end
function ProtoHUD.ToggleGuide() if guideModalOverlay then ProtoHUD.SetGuideVisible(not guideModalOverlay.Visible) end end
function ProtoHUD.IsGuideVisible(): boolean return guideModalOverlay ~= nil and guideModalOverlay.Visible end

function ProtoHUD.UpdateTutorial(data: { [string]: any })
	if not tutorialStrip then return end
	local active = data.Active == true; tutorialActiveFlag = active
	tutorialStepNum = tonumber(data.Step) or 0
	tutorialHighlightTarget = tostring(data.Target or data.Highlight or "")
	tutorialPausedFlag = data.TutorialPaused == true
	tutorialStrip.Visible = active
	if tutorialPausedPill then tutorialPausedPill.Visible = tutorialPausedFlag end
	if not active then
		tutorialArrowFrame.Visible = false; bossSlamCallout.Visible = false
		if spotlightHalo then spotlightHalo.Visible = false end
		if tetherGuideLayer then tetherGuideLayer.Visible = false end
		updateElementalLegendVisibility()
		return
	end
	local tot = tonumber(data.TotalSteps) or 9
	if tutorialStepBadgeLbl then
		tutorialStepBadgeLbl.Text = if tot <= 1 and typeof(data.Title) == "string" then data.Title else string.format("HƯỚNG DẪN %d/%d", math.max(1, tutorialStepNum), tot)
	end
	tutorialTextLbl.Text = tostring(data.Body or data.Title or "")
	updateElementalLegendVisibility()
end

function ProtoHUD.ShowBanner(text: string, style: string?)
	if not bannerFrame then return end; bannerToken += 1; local tok = bannerToken
	bannerLbl.Text = text
	bannerStroke.Color = if style == "Success" then THEME.Primary elseif style == "Warning" then THEME.Warning elseif style == "Danger" then THEME.Danger else THEME.Cyan
	bannerFrame.Visible = true
	task.delay(3.0, function() if bannerToken == tok and bannerFrame then bannerFrame.Visible = false end end)
end

function ProtoHUD.ShowBuffChoices(cards: { any })
	if not buffModalOverlay then return end
	ProtoHUD.SetBuffDrawerVisible(false)
	for _, ch in ipairs(buffCardsContainer:GetChildren()) do if ch:IsA("GuiObject") then ch:Destroy() end end

	local popInfo = TweenInfo.new(0.24, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
	local hoverInfo = TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)

	for i, card in ipairs(cards) do
		local col = if typeof(card.Color) == "Color3" then card.Color else THEME.Cyan
		local buffId = tostring(card.Id or "")
		local meta = BUFF_CARD_META[buffId] or { Pill = tostring(card.Badge or "BUFF"), Stat = tostring(card.Badge or "BUFF") }
		local restStrokeColor = col:Lerp(THEME.Gold, 0.42)

		local wrap = Instance.new("Frame")
		wrap.Name = "BuffCardSlot_" .. tostring(i)
		wrap.LayoutOrder = i
		wrap.Size = UDim2.fromOffset(252, 356)
		wrap.BackgroundTransparency = 1
		wrap.Parent = buffCardsContainer

		local cardBtn = Instance.new("TextButton")
		cardBtn.Name = "BuffCard_" .. buffId
		cardBtn.AnchorPoint = Vector2.new(0.5, 0.5)
		cardBtn.Position = UDim2.new(0.5, 0, 0.5, 24)
		cardBtn.Size = UDim2.fromOffset(252, 356)
		cardBtn.Text = ""
		cardBtn.AutoButtonColor = false
		cardBtn.ClipsDescendants = true
		cardBtn.ZIndex = 32
		cardBtn.Parent = wrap
		local cStroke, cStrokeGrad = applyCyberGlassChrome(cardBtn, {
			AccentColor = restStrokeColor,
			BorderTop = Color3.fromRGB(255, 228, 128),
			BorderMid = col:Lerp(Color3.fromRGB(48, 60, 86), 0.45),
			BorderBot = restStrokeColor,
			StrokeThickness = 1.8,
			StrokeTransparency = 0.08,
			BgTop = Color3.fromRGB(18, 25, 42),
			BgMid = Color3.fromRGB(10, 14, 26),
			BgBot = Color3.fromRGB(6, 9, 17),
			BgTransparency = 0.04,
			CornerRadius = UDim.new(0, 12),
			PatternTransparency = 0.92,
			ZBase = 32,
		})
		local cScale = Instance.new("UIScale"); cScale.Scale = 0.84; cScale.Parent = cardBtn

		-- Top 54% Full-Color 2D Painted Anime Tarot Art Window (190px tall)
		local artWindow = Instance.new("Frame")
		artWindow.Name = "Tarot2DArtWindow"
		artWindow.Position = UDim2.fromOffset(0, 0)
		artWindow.Size = UDim2.new(1, 0, 0, 190)
		artWindow.BackgroundColor3 = Color3.fromRGB(8, 12, 22)
		artWindow.BorderSizePixel = 0
		artWindow.ClipsDescendants = true
		artWindow.ZIndex = 33
		artWindow.Parent = cardBtn
		mount2DBuffArt(artWindow, buffId, col, true, 33)

		-- Smooth dark-velvet bottom vignette blending the 2D painting into the dark info block
		local artVignette = Instance.new("Frame")
		artVignette.Name = "ArtBottomVignette"
		artVignette.AnchorPoint = Vector2.new(0, 1)
		artVignette.Position = UDim2.fromScale(0, 1)
		artVignette.Size = UDim2.new(1, 0, 0, 74)
		artVignette.BackgroundColor3 = Color3.fromRGB(9, 13, 24)
		artVignette.BorderSizePixel = 0
		artVignette.ZIndex = 37
		artVignette.Parent = artWindow
		local vigGrad = Instance.new("UIGradient")
		vigGrad.Rotation = 90
		vigGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.0),
			NumberSequenceKeypoint.new(0.45, 0.35),
			NumberSequenceKeypoint.new(1, 0.0),
		})
		vigGrad.Parent = artVignette

		-- 9-Slice Metallic Chrome_InnerCard Frame Trim Overlay
		local chromeTrim = Instance.new("ImageLabel")
		chromeTrim.Name = "MetallicCardFrame"
		chromeTrim.Size = UDim2.fromScale(1, 1)
		chromeTrim.BackgroundTransparency = 1
		chromeTrim.Image = resolveManifestId("Chrome_InnerCard", CHROME_IDS.InnerCard)
		chromeTrim.ScaleType = Enum.ScaleType.Slice
		chromeTrim.SliceCenter = Rect.new(56, 56, 200, 200)
		chromeTrim.SliceScale = 0.16
		chromeTrim.ImageColor3 = col:Lerp(THEME.Gold, 0.55)
		chromeTrim.ImageTransparency = 0.62
		chromeTrim.ZIndex = 38
		chromeTrim.Parent = cardBtn

		-- Luminous 3px top accent rim
		local topEdge = Instance.new("Frame")
		topEdge.Size = UDim2.new(1, 0, 0, 3)
		topEdge.BackgroundColor3 = Color3.new(1, 1, 1)
		topEdge.BorderSizePixel = 0
		topEdge.ZIndex = 39
		topEdge.Parent = cardBtn
		local topGrad = Instance.new("UIGradient")
		topGrad.Rotation = 0
		topGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, col),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 244, 198)),
			ColorSequenceKeypoint.new(1, col),
		})
		topGrad.Parent = topEdge

		-- Category badge pill anchored cleanly in top-left corner of the painting
		local catPill = Instance.new("TextLabel")
		catPill.Position = UDim2.fromOffset(10, 10)
		catPill.Size = UDim2.fromOffset(0, 20)
		catPill.AutomaticSize = Enum.AutomaticSize.X
		catPill.BackgroundColor3 = Color3.fromRGB(9, 13, 24)
		catPill.BackgroundTransparency = 0.14
		catPill.BorderSizePixel = 0
		catPill.FontFace = FONT_BLACK
		catPill.TextSize = 10
		catPill.TextColor3 = col:Lerp(Color3.new(1, 1, 1), 0.40)
		catPill.Text = meta.Pill
		catPill.ZIndex = 40
		catPill.Parent = cardBtn
		addCorner(catPill, UDim.new(1, 0))
		addStroke(catPill, col:Lerp(THEME.Gold, 0.25), 1.1, 0.18)
		local catPad = Instance.new("UIPadding")
		catPad.PaddingLeft = UDim.new(0, 10)
		catPad.PaddingRight = UDim.new(0, 10)
		catPad.Parent = catPill

		-- Bold champagne-gold Title sitting seamlessly on the vignette transition
		local title = Instance.new("TextLabel")
		title.Position = UDim2.fromOffset(14, 166)
		title.Size = UDim2.new(1, -28, 0, 24)
		title.BackgroundTransparency = 1
		title.FontFace = FONT_BLACK
		title.TextSize = 17
		title.TextTruncate = Enum.TextTruncate.AtEnd
		title.TextColor3 = Color3.fromRGB(255, 242, 204)
		title.TextStrokeColor3 = Color3.fromRGB(6, 8, 16)
		title.TextStrokeTransparency = 0.28
		title.Text = tostring(card.Title or "")
		title.ZIndex = 40
		title.Parent = cardBtn

		-- Prominent Glowing Stat Pill
		local statPill = Instance.new("Frame")
		statPill.AnchorPoint = Vector2.new(0.5, 0)
		statPill.Position = UDim2.new(0.5, 0, 0, 196)
		statPill.Size = UDim2.new(1, -28, 0, 30)
		statPill.BackgroundColor3 = col:Lerp(Color3.fromRGB(11, 17, 30), 0.72)
		statPill.BorderSizePixel = 0
		statPill.ZIndex = 39
		statPill.Parent = cardBtn
		addCorner(statPill, UDim.new(0, 7))
		addStroke(statPill, col:Lerp(THEME.Gold, 0.30), 1.3, 0.14)
		local statLbl = Instance.new("TextLabel")
		statLbl.Size = UDim2.new(1, -10, 1, 0)
		statLbl.Position = UDim2.fromOffset(5, 0)
		statLbl.BackgroundTransparency = 1
		statLbl.FontFace = FONT_BLACK
		statLbl.TextSize = 13
		statLbl.TextTruncate = Enum.TextTruncate.AtEnd
		statLbl.TextColor3 = col:Lerp(Color3.new(1, 1, 1), 0.48)
		statLbl.Text = meta.Stat
		statLbl.ZIndex = 40
		statLbl.Parent = statPill

		-- Crisp Description
		local desc = Instance.new("TextLabel")
		desc.Position = UDim2.fromOffset(16, 234)
		desc.Size = UDim2.new(1, -32, 0, 52)
		desc.BackgroundTransparency = 1
		desc.FontFace = FONT_MEDIUM
		desc.TextSize = 12
		desc.TextWrapped = true
		desc.TextYAlignment = Enum.TextYAlignment.Top
		desc.TextColor3 = Color3.fromRGB(206, 218, 234)
		desc.Text = tostring(card.EffectText or "")
		desc.ZIndex = 39
		desc.Parent = cardBtn

		-- Glossy 9-Slice Chrome_BtnJuicy "CHỌN THẺ" CTA (44px touch target)
		local cta = Instance.new("Frame")
		cta.AnchorPoint = Vector2.new(0.5, 1)
		cta.Position = UDim2.new(0.5, 0, 1, -14)
		cta.Size = UDim2.new(1, -28, 0, 44)
		cta.BackgroundColor3 = Color3.new(1, 1, 1)
		cta.BorderSizePixel = 0
		cta.ClipsDescendants = true
		cta.ZIndex = 39
		cta.Parent = cardBtn
		addCorner(cta, UDim.new(0, 8))
		addGrad(cta, col:Lerp(Color3.fromRGB(255, 224, 128), 0.22), col:Lerp(Color3.fromRGB(10, 14, 24), 0.46), 90)
		local ctaStroke = addStroke(cta, Color3.fromRGB(245, 206, 98), 1.5, 0.08)

		local ctaJuicy = Instance.new("ImageLabel")
		ctaJuicy.Size = UDim2.fromScale(1, 1)
		ctaJuicy.BackgroundTransparency = 1
		ctaJuicy.Image = resolveManifestId("Chrome_BtnJuicy", CHROME_IDS.BtnJuicy)
		ctaJuicy.ScaleType = Enum.ScaleType.Slice
		ctaJuicy.SliceCenter = Rect.new(74, 0, 438, 160)
		ctaJuicy.SliceScale = 0.22
		ctaJuicy.ImageColor3 = col:Lerp(Color3.new(1, 1, 1), 0.35)
		ctaJuicy.ImageTransparency = 0.42
		ctaJuicy.ZIndex = 40
		ctaJuicy.Parent = cta

		local ctaLbl = Instance.new("TextLabel")
		ctaLbl.Size = UDim2.fromScale(1, 1)
		ctaLbl.BackgroundTransparency = 1
		ctaLbl.FontFace = FONT_BLACK
		ctaLbl.TextSize = 14
		ctaLbl.TextColor3 = Color3.new(1, 1, 1)
		ctaLbl.TextStrokeTransparency = 0.38
		ctaLbl.Text = "CHỌN THẺ"
		ctaLbl.ZIndex = 41
		ctaLbl.Parent = cta

		-- Staggered 0.07s pop-in animation (Exponential Out)
		task.delay((i - 1) * 0.07, function()
			if not cardBtn.Parent then return end
			TweenService:Create(cScale, popInfo, { Scale = 1.0 }):Play()
			TweenService:Create(cardBtn, popInfo, { Position = UDim2.fromScale(0.5, 0.5) }):Play()
		end)

		-- Smooth hover lift (Y - 10px, UIScale 1.0 -> 1.05, radiant gold border glow)
		cardBtn.MouseEnter:Connect(function()
			TweenService:Create(cScale, hoverInfo, { Scale = 1.05 }):Play()
			TweenService:Create(cardBtn, hoverInfo, { Position = UDim2.new(0.5, 0, 0.5, -10) }):Play()
			cStrokeGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 244, 178)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 214, 86)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 244, 178)),
			})
			cStroke.Thickness = 2.4
			cStroke.Transparency = 0
			chromeTrim.ImageTransparency = 0.36
			ctaStroke.Color = Color3.fromRGB(255, 240, 158)
			ctaStroke.Thickness = 2.0
		end)
		cardBtn.MouseLeave:Connect(function()
			TweenService:Create(cScale, hoverInfo, { Scale = 1.0 }):Play()
			TweenService:Create(cardBtn, hoverInfo, { Position = UDim2.fromScale(0.5, 0.5) }):Play()
			cStrokeGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 228, 128)),
				ColorSequenceKeypoint.new(0.48, col:Lerp(Color3.fromRGB(48, 60, 86), 0.45)),
				ColorSequenceKeypoint.new(1, restStrokeColor),
			})
			cStroke.Thickness = 1.8
			cStroke.Transparency = 0.08
			chromeTrim.ImageTransparency = 0.62
			ctaStroke.Color = Color3.fromRGB(245, 206, 98)
			ctaStroke.Thickness = 1.5
		end)
		cardBtn.Activated:Connect(function()
			buffModalOverlay.Visible = false
			callbacks.OnSelectBuff(buffId)
		end)
	end
	updateScale()
	buffModalOverlay.Visible = true
end

-- ============================================================================
-- BUILD PIXEL-PERFECT MOCKUP HUD
-- ============================================================================
function ProtoHUD.SetFloorSelectorVisible(vis: boolean)
	if floorSelectorOverlay then floorSelectorOverlay.Visible = vis end
end
function ProtoHUD.IsFloorSelectorVisible(): boolean
	return floorSelectorOverlay ~= nil and floorSelectorOverlay.Visible
end
function ProtoHUD.ShowFloorSelector(data: { [string]: any }?)
	if not floorSelectorOverlay then return end
	local cleared = if data and typeof(data.ClearedFloors) == "table" then data.ClearedFloors else {}
	for f = 1, 3 do
		local badge = floorSelectorBadges[f]
		if badge then
			badge.Visible = (cleared[f] == true or cleared[tostring(f)] == true)
		end
	end
	floorSelectorOverlay.Visible = true
end

function ProtoHUD.Build(cbs: HUDCallbacks)
	callbacks = cbs
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local old = playerGui:FindFirstChild("PrototypeCh1HUD"); if old then old:Destroy() end
	table.clear(prepUnitCards); table.clear(hotbarSlotsUI); table.clear(guideTabButtons); table.clear(guideTabPages); table.clear(BAG.FilterBtns); table.clear(BAG.CardRefs); table.clear(panelScales)
	table.clear(cachedActiveBuffIds); cachedActiveBuffSig = ""; buffDrawerOpen = false

	screenGui = Instance.new("ScreenGui"); screenGui.Name = "PrototypeCh1HUD"; screenGui.IgnoreGuiInset = true; screenGui.ResetOnSpawn = false; screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; screenGui.DisplayOrder = 40; screenGui.Parent = playerGui
	local rootLayer = Instance.new("Frame"); rootLayer.Size = UDim2.fromScale(1, 1); rootLayer.BackgroundTransparency = 1; rootLayer.Parent = screenGui
	if Workspace.CurrentCamera then Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale) end

	arenaRoot = Instance.new("Frame"); arenaRoot.Name = "InArenaHUD"; arenaRoot.Size = UDim2.fromScale(1, 1); arenaRoot.BackgroundTransparency = 1; arenaRoot.Visible = false; arenaRoot.Parent = rootLayer

	-- 1) TOP-CENTER AAA CYBER-GLASS STAGE BAR (5-LAYER METALLIC GLASS + INSET L-BRACKETS, ZERO FLOATING STICKS!)
	local stageBarWrap = Instance.new("Frame"); stageBarWrap.Name = "TopStageBarWrap"; stageBarWrap.AnchorPoint = Vector2.new(0.5, 0); stageBarWrap.Position = UDim2.new(0.5, 0, 0, 5); stageBarWrap.Size = UDim2.fromOffset(528, 62); stageBarWrap.BackgroundTransparency = 1; stageBarWrap.ZIndex = 20; stageBarWrap.Parent = arenaRoot; attachScale(stageBarWrap)

	local stageBar = Instance.new("Frame"); stageBar.Name = "TopStageBar"; stageBar.AnchorPoint = Vector2.new(0.5, 0); stageBar.Position = UDim2.new(0.5, 0, 0, 0); stageBar.Size = UDim2.fromOffset(520, 46); stageBar.ClipsDescendants = true; stageBar.ZIndex = 20; stageBar.Parent = stageBarWrap
	applyCyberGlassChrome(stageBar, {
		AccentColor = THEME.BorderCyan,
		BorderTop = Color3.fromRGB(142, 244, 255),
		BorderMid = Color3.fromRGB(48, 86, 118),
		BorderBot = Color3.fromRGB(72, 232, 255),
		StrokeThickness = 1.5,
		StrokeTransparency = 0.14,
		CornerRadius = UDim.new(0, 7),
		PatternTransparency = 0.89,
		AddBrackets = true,
		BracketColor = Color3.fromRGB(108, 238, 255),
		ZBase = 20,
	})
	-- Soft cyan ambient bloom behind centered wave readout
	addRadialGlow(stageBar, Color3.fromRGB(72, 224, 255), UDim2.fromOffset(176, 84), UDim2.new(0.5, -2, 0.5, 0), 0.76, 21)
	-- Crisp 2px centered cyan-emerald bottom highlight bar
	local botGlow = mkPartUI(stageBar, UDim2.fromOffset(118, 2), UDim2.new(0.5, 0, 1, -1), Color3.new(1, 1, 1), 0, 0.04, UDim.new(1, 0), 24)
	addGrad(botGlow, THEME.Primary, THEME.BorderCyan, 0)

	-- Compartment A (Left Wing Pill): Beveled gold-gradient Floor Selector pill ("FLOOR 01 • TẦNG 1")
	local floorPillBtn = Instance.new("TextButton"); floorPillBtn.Name = "FloorWingPill"; floorPillBtn.Position = UDim2.fromOffset(14, 9); floorPillBtn.Size = UDim2.fromOffset(150, 28); floorPillBtn.Text = ""; floorPillBtn.AutoButtonColor = false; floorPillBtn.ClipsDescendants = true; floorPillBtn.ZIndex = 22; floorPillBtn.Parent = stageBar
	local fpStroke = applyCyberGlassChrome(floorPillBtn, {
		AccentColor = THEME.BorderGold,
		BorderTop = Color3.fromRGB(255, 232, 146),
		BorderMid = Color3.fromRGB(132, 98, 38),
		BorderBot = Color3.fromRGB(232, 184, 82),
		StrokeThickness = 1.2,
		StrokeTransparency = 0.10,
		BgTop = Color3.fromRGB(42, 34, 22),
		BgMid = Color3.fromRGB(22, 20, 20),
		BgBot = Color3.fromRGB(13, 13, 16),
		BgTransparency = 0.08,
		CornerRadius = UDim.new(0, 5),
		PatternTransparency = 0.94,
		ZBase = 22,
	})
	mkPartUI(floorPillBtn, UDim2.fromOffset(2, 16), UDim2.new(0, 5, 0.5, 0), Color3.fromRGB(255, 224, 122), 0, 0.05, UDim.new(1, 0), 24)
	stageFloorLbl = Instance.new("TextLabel"); stageFloorLbl.Position = UDim2.fromOffset(9, 0); stageFloorLbl.Size = UDim2.new(1, -13, 1, 0); stageFloorLbl.BackgroundTransparency = 1
	stageFloorLbl.FontFace = FONT_BLACK; stageFloorLbl.TextSize = 11; stageFloorLbl.TextColor3 = Color3.fromRGB(255, 224, 128); stageFloorLbl.Text = "FLOOR 01 • TẦNG 1"; stageFloorLbl.ZIndex = 24; stageFloorLbl.Parent = floorPillBtn
	floorPillBtn.MouseEnter:Connect(function() fpStroke.Thickness = 1.8; fpStroke.Transparency = 0 end)
	floorPillBtn.MouseLeave:Connect(function() fpStroke.Thickness = 1.2; fpStroke.Transparency = 0.10 end)
	floorPillBtn.Activated:Connect(function() if callbacks.OnOpenFloorSelector then callbacks.OnOpenFloorSelector() else ProtoHUD.ShowFloorSelector(nil) end end)

	-- Compartment B (Center Wave Readout): Bold RichText "ĐỢT 01 / 05" + glowing emerald-cyan progress underline
	local waveBox = Instance.new("Frame"); waveBox.Name = "CenterWaveReadout"; waveBox.AnchorPoint = Vector2.new(0.5, 0.5); waveBox.Position = UDim2.new(0.5, -2, 0.48, 0); waveBox.Size = UDim2.fromOffset(152, 32); waveBox.BackgroundTransparency = 1; waveBox.ZIndex = 23; waveBox.Parent = stageBar
	stageWaveLbl = Instance.new("TextLabel"); stageWaveLbl.Size = UDim2.new(1, 0, 0, 26); stageWaveLbl.Position = UDim2.fromOffset(0, 0); stageWaveLbl.BackgroundTransparency = 1
	stageWaveLbl.RichText = true; stageWaveLbl.FontFace = FONT_BLACK; stageWaveLbl.TextSize = 18; stageWaveLbl.TextColor3 = Color3.fromRGB(246, 250, 255); stageWaveLbl.TextStrokeColor3 = Color3.fromRGB(6, 10, 20); stageWaveLbl.TextStrokeTransparency = 0.45
	stageWaveLbl.Text = '<font color="#F4F8FF">ĐỢT 01</font> <font color="#F4C254">/ 05</font>'; stageWaveLbl.ZIndex = 24; stageWaveLbl.Parent = waveBox
	local waveLine = mkPartUI(waveBox, UDim2.fromOffset(70, 2), UDim2.new(0.5, 0, 1, -2), Color3.new(1, 1, 1), 0, 0, UDim.new(1, 0), 24)
	addGrad(waveLine, Color3.fromRGB(74, 230, 162), THEME.BorderCyan, 0)

	-- Compartment C (Right Wing Pill): Beveled emerald-glass phase & timer pill ("[ CHUẨN BỊ ]  ⏱ 00:06")
	phaseClockPill = Instance.new("Frame"); phaseClockPill.Name = "PhaseClockWingPill"; phaseClockPill.AnchorPoint = Vector2.new(1, 0); phaseClockPill.Position = UDim2.new(1, -14, 0, 9); phaseClockPill.Size = UDim2.fromOffset(170, 28)
	phaseClockPill.BackgroundColor3 = Color3.fromRGB(14, 38, 34); phaseClockPill.BackgroundTransparency = 0.08; phaseClockPill.BorderSizePixel = 0; phaseClockPill.ClipsDescendants = true; phaseClockPill.ZIndex = 22; phaseClockPill.Parent = stageBar
	addCorner(phaseClockPill, UDim.new(0, 5)); phaseClockStroke = addStroke(phaseClockPill, Color3.fromRGB(74, 230, 162), 1.3, 0.08)
	addGrad(phaseClockPill, Color3.fromRGB(22, 54, 48), Color3.fromRGB(10, 24, 24), 90)
	mkPartUI(phaseClockPill, UDim2.new(1, -12, 0, 1), UDim2.new(0.5, 0, 0, 1), Color3.fromRGB(186, 255, 224), 0, 0.52, nil, 23)
	phaseClockLbl = Instance.new("TextLabel"); phaseClockLbl.Position = UDim2.fromOffset(6, 0); phaseClockLbl.Size = UDim2.new(1, -12, 1, 0); phaseClockLbl.BackgroundTransparency = 1
	phaseClockLbl.FontFace = FONT_BOLD; phaseClockLbl.TextSize = 11; phaseClockLbl.TextColor3 = Color3.fromRGB(104, 252, 180); phaseClockLbl.Text = "[ CHUẨN BỊ ]  ⏱ 00:00"; phaseClockLbl.ZIndex = 24; phaseClockLbl.Parent = phaseClockPill

	-- Micro-tech subtitle directly beneath the bar (Y = 48)
	stageSubTechLbl = Instance.new("TextLabel"); stageSubTechLbl.Name = "StageSubTechLabel"; stageSubTechLbl.AnchorPoint = Vector2.new(0.5, 0); stageSubTechLbl.Position = UDim2.new(0.5, 92, 0, 48); stageSubTechLbl.Size = UDim2.fromOffset(200, 12)
	stageSubTechLbl.BackgroundTransparency = 1; stageSubTechLbl.FontFace = FONT_BOLD; stageSubTechLbl.TextSize = 8; stageSubTechLbl.TextXAlignment = Enum.TextXAlignment.Left
	stageSubTechLbl.TextColor3 = Color3.fromRGB(178, 212, 232); stageSubTechLbl.TextTransparency = 0.16; stageSubTechLbl.TextStrokeColor3 = Color3.fromRGB(6, 10, 18); stageSubTechLbl.TextStrokeTransparency = 0.45; stageSubTechLbl.Text = "STAGE 01 // OPERATIONAL READY"; stageSubTechLbl.ZIndex = 21; stageSubTechLbl.Parent = stageBarWrap

	-- 2) TOP-RIGHT AAA CYBER-GLASS UTILITY PILL (ZERO FLOATING STICKS + REAL 2D SETTINGS ICON!)
	local trWrap = Instance.new("Frame"); trWrap.Name = "TopRightUtilityWrap"; trWrap.AnchorPoint = Vector2.new(1, 0); trWrap.Position = UDim2.new(1, -10, 0, 6); trWrap.Size = UDim2.fromOffset(0, 56); trWrap.AutomaticSize = Enum.AutomaticSize.X; trWrap.BackgroundTransparency = 1; trWrap.ZIndex = 22; trWrap.Parent = arenaRoot; attachScale(trWrap)

	topRightStrip = Instance.new("Frame"); topRightStrip.Name = "TopRightUtilityStrip"; topRightStrip.Position = UDim2.fromOffset(0, 0); topRightStrip.Size = UDim2.fromOffset(0, 36); topRightStrip.AutomaticSize = Enum.AutomaticSize.X; topRightStrip.ZIndex = 22; topRightStrip.Parent = trWrap
	applyCyberGlassChrome(topRightStrip, {
		AccentColor = THEME.BorderCyan,
		BorderTop = Color3.fromRGB(132, 224, 255),
		BorderMid = Color3.fromRGB(54, 78, 108),
		BorderBot = Color3.fromRGB(72, 206, 245),
		StrokeThickness = 1.4,
		StrokeTransparency = 0.18,
		CornerRadius = UDim.new(0, 7),
		SkipFullScaleChildren = true,
		ZBase = 22,
	})

	local trInner = Instance.new("Frame"); trInner.Size = UDim2.fromOffset(0, 36); trInner.AutomaticSize = Enum.AutomaticSize.X; trInner.BackgroundTransparency = 1; trInner.ZIndex = 23; trInner.Parent = topRightStrip
	local trPad = Instance.new("UIPadding"); trPad.PaddingLeft = UDim.new(0, 6); trPad.PaddingRight = UDim.new(0, 6); trPad.Parent = trInner
	local trL = Instance.new("UIListLayout"); trL.FillDirection = Enum.FillDirection.Horizontal; trL.HorizontalAlignment = Enum.HorizontalAlignment.Right; trL.VerticalAlignment = Enum.VerticalAlignment.Center; trL.Padding = UDim.new(0, 5); trL.SortOrder = Enum.SortOrder.LayoutOrder; trL.Parent = trInner

	topRightTooltip = Instance.new("Frame"); topRightTooltip.Name = "UtilityHoverTooltip"; topRightTooltip.AnchorPoint = Vector2.new(1, 0); topRightTooltip.Position = UDim2.new(1, 0, 0, 40); topRightTooltip.Size = UDim2.fromOffset(0, 19); topRightTooltip.AutomaticSize = Enum.AutomaticSize.X
	topRightTooltip.Visible = false; topRightTooltip.ZIndex = 25; topRightTooltip.Parent = trWrap
	applyCyberGlassChrome(topRightTooltip, { AccentColor = THEME.BorderCyan, StrokeThickness = 1.1, CornerRadius = UDim.new(0, 4), SkipFullScaleChildren = true, ZBase = 25 })
	local ttPad = Instance.new("UIPadding"); ttPad.PaddingLeft = UDim.new(0, 8); ttPad.PaddingRight = UDim.new(0, 8); ttPad.Parent = topRightTooltip
	topRightTooltipLbl = Instance.new("TextLabel"); topRightTooltipLbl.Size = UDim2.fromOffset(0, 19); topRightTooltipLbl.AutomaticSize = Enum.AutomaticSize.X; topRightTooltipLbl.BackgroundTransparency = 1; topRightTooltipLbl.FontFace = FONT_BOLD; topRightTooltipLbl.TextSize = 10; topRightTooltipLbl.TextColor3 = Color3.fromRGB(224, 244, 255); topRightTooltipLbl.Text = ""; topRightTooltipLbl.ZIndex = 26; topRightTooltipLbl.Parent = topRightTooltip

	local function mkTopIconBtn(ord: number, name: string, w: number, mode: string, hoverBg: Color3, hoverStroke: Color3, tipText: string, fn: () -> ()): TextButton
		local b = Instance.new("TextButton"); b.Name = name; b.LayoutOrder = ord; b.Size = UDim2.fromOffset(w, 26)
		b.BackgroundColor3 = Color3.fromRGB(16, 24, 40); b.BackgroundTransparency = 0.35; b.BorderSizePixel = 0; b.Text = ""; b.AutoButtonColor = false; b.ZIndex = 23; b.Parent = trInner
		addCorner(b, UDim.new(0, 5)); local st = addStroke(b, Color3.fromRGB(84, 118, 152), 1.0, 0.50)
		if mode == "Settings" then
			local sImg = Instance.new("ImageLabel"); sImg.AnchorPoint = Vector2.new(0.5, 0.5); sImg.Position = UDim2.fromScale(0.5, 0.5); sImg.Size = UDim2.fromOffset(20, 20); sImg.BackgroundTransparency = 1; sImg.ScaleType = Enum.ScaleType.Fit; sImg.ZIndex = 24; sImg.Parent = b
			applyArtToImage(sImg, "Settings", CHROME_IDS.SettingsAtlas)
		elseif mode == "Guide" then
			local ic = Instance.new("Frame"); ic.AnchorPoint = Vector2.new(0.5, 0.5); ic.Position = UDim2.fromScale(0.5, 0.5); ic.Size = UDim2.fromOffset(18, 16); ic.BackgroundTransparency = 1; ic.ZIndex = 24; ic.Parent = b
			buildHamburgerIcon(ic, Color3.fromRGB(232, 244, 255))
		else
			local lbl = Instance.new("TextLabel"); lbl.Size = UDim2.fromScale(1, 1); lbl.BackgroundTransparency = 1; lbl.FontFace = FONT_BLACK; lbl.TextSize = 14; lbl.TextColor3 = Color3.fromRGB(255, 168, 168); lbl.Text = "🚪"; lbl.ZIndex = 24; lbl.Parent = b
		end
		local hInfo = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		b.MouseEnter:Connect(function()
			TweenService:Create(b, hInfo, { BackgroundColor3 = hoverBg, BackgroundTransparency = 0.08 }):Play()
			st.Color = hoverStroke; st.Transparency = 0.06
			topRightTooltipLbl.Text = tipText; topRightTooltip.Visible = true
		end)
		b.MouseLeave:Connect(function()
			TweenService:Create(b, hInfo, { BackgroundColor3 = Color3.fromRGB(16, 24, 40), BackgroundTransparency = 0.35 }):Play()
			st.Color = Color3.fromRGB(84, 118, 152); st.Transparency = 0.50
			if topRightTooltipLbl.Text == tipText then topRightTooltip.Visible = false end
		end)
		b.Activated:Connect(fn)
		return b
	end
	mkTopIconBtn(1, "GuideBtn", 34, "Guide", Color3.fromRGB(18, 48, 72), THEME.BorderCyan, "Hướng dẫn [H]", function() ProtoHUD.ToggleGuide() end)
	mkTopIconBtn(2, "SettingsBtn", 34, "Settings", Color3.fromRGB(24, 42, 66), THEME.BorderCyan, "Cài đặt", function()
		if UIComponents and type(UIComponents.ToggleModal) == "function" then pcall(UIComponents.ToggleModal, "Settings") end
	end)
	mkTopIconBtn(3, "LeaveLobbyBtn", 36, "Leave", Color3.fromRGB(72, 20, 28), Color3.fromRGB(255, 118, 118), "Rời sảnh", function() callbacks.OnReturnLobby() end)

	-- Slim Boss HP Bar (Wave 5 ONLY: Y = 62, cleanly below TopStageBar)
	bossBarFrame = Instance.new("Frame"); bossBarFrame.Name = "TopBossHPBar"; bossBarFrame.AnchorPoint = Vector2.new(0.5, 0); bossBarFrame.Position = UDim2.new(0.5, 0, 0, 62); bossBarFrame.Size = UDim2.fromOffset(386, 26); bossBarFrame.ClipsDescendants = true; bossBarFrame.Visible = false; bossBarFrame.ZIndex = 20; bossBarFrame.Parent = arenaRoot; attachScale(bossBarFrame)
	applyCyberGlassChrome(bossBarFrame, { AccentColor = Color3.fromRGB(255, 108, 92), BorderTop = THEME.BorderGold, BorderBot = Color3.fromRGB(239, 68, 68), StrokeThickness = 1.5, CornerRadius = UDim.new(0, 6), ZBase = 20 })
	local bTrack = Instance.new("Frame"); bTrack.Position = UDim2.fromOffset(4, 4); bTrack.Size = UDim2.new(1, -8, 1, -8); bTrack.BackgroundColor3 = Color3.fromRGB(16, 10, 14); bTrack.BorderSizePixel = 0; bTrack.ClipsDescendants = true; bTrack.ZIndex = 22; bTrack.Parent = bossBarFrame; addCorner(bTrack, UDim.new(0, 4))
	bossHPFill = Instance.new("Frame"); bossHPFill.Size = UDim2.fromScale(1, 1); bossHPFill.BackgroundColor3 = Color3.new(1, 1, 1); bossHPFill.BorderSizePixel = 0; bossHPFill.ZIndex = 23; bossHPFill.Parent = bTrack
	addGrad(bossHPFill, Color3.fromRGB(255, 72, 72), Color3.fromRGB(168, 20, 32), 0)
	bossHPText = Instance.new("TextLabel"); bossHPText.Size = UDim2.fromScale(1, 1); bossHPText.BackgroundTransparency = 1; bossHPText.FontFace = FONT_BLACK; bossHPText.TextSize = 12; bossHPText.TextColor3 = Color3.new(1, 1, 1); bossHPText.TextStrokeTransparency = 0.28; bossHPText.ZIndex = 24; bossHPText.Parent = bTrack

	-- TOP-LEFT AAA GOLD-GLASS TUTORIAL CARD (Y = 62: CLEANLY BELOW COREGUI & ABOVE MID-LEFT SQUAD!)
	tutorialStrip = Instance.new("Frame"); tutorialStrip.Name = "NoviceTutorialStrip"; tutorialStrip.AnchorPoint = Vector2.new(0, 0); tutorialStrip.Position = UDim2.new(0, 14, 0, 62); tutorialStrip.Size = UDim2.fromOffset(326, 74); tutorialStrip.ClipsDescendants = true; tutorialStrip.Visible = false; tutorialStrip.ZIndex = 24; tutorialStrip.Parent = arenaRoot; attachScale(tutorialStrip)
	tutorialStroke = applyCyberGlassChrome(tutorialStrip, {
		AccentColor = THEME.BorderGold,
		BorderTop = Color3.fromRGB(255, 236, 148),
		BorderMid = Color3.fromRGB(142, 108, 44),
		BorderBot = Color3.fromRGB(244, 206, 108),
		StrokeThickness = 1.6,
		StrokeTransparency = 0.08,
		CornerRadius = UDim.new(0, 8),
		PatternTransparency = 0.90,
		ZBase = 24,
	})
	addRadialGlow(tutorialStrip, Color3.fromRGB(255, 214, 88), UDim2.fromOffset(118, 54), UDim2.fromOffset(66, 16), 0.78, 25)
	-- Top header row (22px): Metallic Gold Step Pill + Paused Pill + Skip Button
	tutorialStepBadgeLbl = Instance.new("TextLabel"); tutorialStepBadgeLbl.Position = UDim2.fromOffset(8, 6); tutorialStepBadgeLbl.Size = UDim2.fromOffset(118, 20)
	tutorialStepBadgeLbl.BackgroundColor3 = Color3.new(1, 1, 1); tutorialStepBadgeLbl.BorderSizePixel = 0; tutorialStepBadgeLbl.FontFace = FONT_BLACK; tutorialStepBadgeLbl.TextSize = 11; tutorialStepBadgeLbl.TextColor3 = Color3.fromRGB(16, 14, 18); tutorialStepBadgeLbl.Text = "HƯỚNG DẪN 1/9"; tutorialStepBadgeLbl.ZIndex = 26; tutorialStepBadgeLbl.Parent = tutorialStrip
	addCorner(tutorialStepBadgeLbl, UDim.new(0, 5)); addGrad(tutorialStepBadgeLbl, Color3.fromRGB(255, 232, 128), Color3.fromRGB(224, 166, 46), 90)
	tutorialPausedPill = Instance.new("TextLabel"); tutorialPausedPill.Position = UDim2.fromOffset(132, 6); tutorialPausedPill.Size = UDim2.fromOffset(92, 20)
	tutorialPausedPill.BackgroundColor3 = Color3.fromRGB(18, 72, 108); tutorialPausedPill.BorderSizePixel = 0; tutorialPausedPill.FontFace = FONT_BLACK; tutorialPausedPill.TextSize = 10; tutorialPausedPill.TextColor3 = Color3.fromRGB(224, 248, 255); tutorialPausedPill.Text = "⏸ TẠM DỪNG"; tutorialPausedPill.Visible = false; tutorialPausedPill.ZIndex = 26; tutorialPausedPill.Parent = tutorialStrip
	addCorner(tutorialPausedPill, UDim.new(0, 4)); addStroke(tutorialPausedPill, THEME.BorderCyan, 1.0, 0.25)
	local btnSkip = Instance.new("TextButton"); btnSkip.AnchorPoint = Vector2.new(1, 0); btnSkip.Position = UDim2.new(1, -8, 0, 6); btnSkip.Size = UDim2.fromOffset(58, 20); btnSkip.BackgroundColor3 = Color3.fromRGB(20, 28, 44); btnSkip.BorderSizePixel = 0; btnSkip.FontFace = FONT_BOLD; btnSkip.TextSize = 10; btnSkip.TextColor3 = Color3.fromRGB(192, 208, 230); btnSkip.Text = "Bỏ qua"; btnSkip.ZIndex = 26; btnSkip.Parent = tutorialStrip; addCorner(btnSkip, UDim.new(0, 4)); addStroke(btnSkip, THEME.Border, 1.0, 0.25)
	btnSkip.Activated:Connect(function()
		tutorialActiveFlag = false; tutorialPausedFlag = false; tutorialStrip.Visible = false; tutorialArrowFrame.Visible = false; bossSlamCallout.Visible = false
		if spotlightHalo then spotlightHalo.Visible = false end
		if tetherGuideLayer then tetherGuideLayer.Visible = false end
		updateElementalLegendVisibility()
		if callbacks.OnSkipTutorial then callbacks.OnSkipTutorial() end
	end)
	-- Body (42px): Crisp 13px bright white wrapped text
	tutorialTextLbl = Instance.new("TextLabel"); tutorialTextLbl.Position = UDim2.fromOffset(10, 30); tutorialTextLbl.Size = UDim2.new(1, -20, 0, 40); tutorialTextLbl.BackgroundTransparency = 1; tutorialTextLbl.FontFace = FONT_BOLD; tutorialTextLbl.TextSize = 13; tutorialTextLbl.TextWrapped = true; tutorialTextLbl.TextXAlignment = Enum.TextXAlignment.Left; tutorialTextLbl.TextYAlignment = Enum.TextYAlignment.Top; tutorialTextLbl.TextColor3 = Color3.fromRGB(245, 249, 255); tutorialTextLbl.TextStrokeTransparency = 0.34; tutorialTextLbl.Text = ""; tutorialTextLbl.ZIndex = 26; tutorialTextLbl.Parent = tutorialStrip

	-- PIXEL-EXACT GOLDEN SPOTLIGHT HALO & AAA GLASS BOUNCING POINTER ARROW (NO UIScale -> 1:1 Screen Pixels!)
	spotlightHalo = Instance.new("Frame"); spotlightHalo.Name = "TutorialSpotlightHalo"; spotlightHalo.BackgroundTransparency = 1; spotlightHalo.BorderSizePixel = 0; spotlightHalo.Visible = false; spotlightHalo.ZIndex = 48; spotlightHalo.Parent = arenaRoot
	addCorner(spotlightHalo, UDim.new(0, 8)); spotlightStroke = addStroke(spotlightHalo, Color3.fromRGB(255, 224, 72), 2.8, 0)

	tutorialArrowFrame = Instance.new("Frame"); tutorialArrowFrame.Name = "TutorialBouncingArrow"; tutorialArrowFrame.AnchorPoint = Vector2.new(0.5, 1); tutorialArrowFrame.Size = UDim2.fromOffset(162, 54); tutorialArrowFrame.BackgroundTransparency = 1; tutorialArrowFrame.Visible = false; tutorialArrowFrame.ZIndex = 49; tutorialArrowFrame.Parent = arenaRoot
	local arrowPill = Instance.new("Frame"); arrowPill.AnchorPoint = Vector2.new(0.5, 0); arrowPill.Position = UDim2.new(0.5, 0, 0, 0); arrowPill.Size = UDim2.fromOffset(156, 30); arrowPill.ClipsDescendants = true; arrowPill.ZIndex = 49; arrowPill.Parent = tutorialArrowFrame
	applyCyberGlassChrome(arrowPill, {
		AccentColor = THEME.BorderGold,
		BorderTop = Color3.fromRGB(255, 242, 168),
		BorderBot = Color3.fromRGB(244, 194, 66),
		StrokeThickness = 1.8,
		StrokeTransparency = 0.02,
		BgTop = Color3.fromRGB(48, 36, 16),
		BgMid = Color3.fromRGB(24, 18, 12),
		BgBot = Color3.fromRGB(14, 11, 10),
		BgTransparency = 0.04,
		CornerRadius = UDim.new(0, 7),
		PatternTransparency = 0.92,
		ZBase = 49,
	})
	tutorialArrowLbl = Instance.new("TextLabel"); tutorialArrowLbl.Size = UDim2.fromScale(1, 1); tutorialArrowLbl.BackgroundTransparency = 1; tutorialArrowLbl.FontFace = FONT_BLACK; tutorialArrowLbl.TextSize = 13; tutorialArrowLbl.TextColor3 = Color3.fromRGB(255, 242, 166); tutorialArrowLbl.TextStrokeColor3 = Color3.fromRGB(10, 8, 6); tutorialArrowLbl.TextStrokeTransparency = 0.25; tutorialArrowLbl.Text = "BẤM VÀO ĐÂY!"; tutorialArrowLbl.ZIndex = 51; tutorialArrowLbl.Parent = arrowPill
	-- Crisp drop-shadowed downward pointer chevron
	mkPartUI(tutorialArrowFrame, UDim2.fromOffset(12, 14), UDim2.new(0.5, 1, 0, 37), Color3.fromRGB(8, 10, 16), 0, 0.35, UDim.new(0, 2), 48)
	mkPartUI(tutorialArrowFrame, UDim2.fromOffset(17, 17), UDim2.new(0.5, 1, 0, 44), Color3.fromRGB(8, 10, 16), 45, 0.35, UDim.new(0, 2), 48)
	mkPartUI(tutorialArrowFrame, UDim2.fromOffset(10, 14), UDim2.new(0.5, 0, 0, 35), Color3.fromRGB(255, 218, 86), 0, 0, UDim.new(0, 2), 49)
	mkPartUI(tutorialArrowFrame, UDim2.fromOffset(15, 15), UDim2.new(0.5, 0, 0, 43), Color3.fromRGB(255, 236, 134), 45, 0, UDim.new(0, 2), 49)
	mkPartUI(tutorialArrowFrame, UDim2.fromOffset(18, 5), UDim2.new(0.5, 0, 0, 39), Color3.fromRGB(255, 224, 104), 0, 0, UDim.new(0, 2), 50)

	-- 2D SCREEN-SPACE ANIMATED ENERGY TETHER DRAG GUIDE (STEP 6)
	tetherGuideLayer = Instance.new("Frame"); tetherGuideLayer.Name = "TutorialTetherDragOverlay"; tetherGuideLayer.Size = UDim2.fromScale(1, 1); tetherGuideLayer.BackgroundTransparency = 1; tetherGuideLayer.Visible = false; tetherGuideLayer.ZIndex = 47; tetherGuideLayer.Parent = arenaRoot
	local function mkTetherRing(nm: string, col: Color3, tagText: string): Frame
		local r = Instance.new("Frame"); r.Name = nm; r.AnchorPoint = Vector2.new(0.5, 0.5); r.Size = UDim2.fromOffset(38, 38); r.BackgroundColor3 = col; r.BackgroundTransparency = 0.82; r.BorderSizePixel = 0; r.ZIndex = 48; r.Parent = tetherGuideLayer
		addCorner(r, UDim.new(1, 0)); addStroke(r, col, 2.5, 0.05)
		local tag = Instance.new("TextLabel"); tag.AnchorPoint = Vector2.new(0.5, 0); tag.Position = UDim2.new(0.5, 0, 1, 4); tag.Size = UDim2.fromOffset(64, 18); tag.BackgroundColor3 = Color3.fromRGB(12, 16, 26); tag.BackgroundTransparency = 0.16; tag.BorderSizePixel = 0
		tag.FontFace = FONT_BLACK; tag.TextSize = 10; tag.TextColor3 = col:Lerp(Color3.new(1, 1, 1), 0.35); tag.Text = tagText; tag.ZIndex = 49; tag.Parent = r
		addCorner(tag, UDim.new(0, 5)); addStroke(tag, col, 1.0, 0.3)
		return r
	end
	tetherRing1 = mkTetherRing("TetherRing1", THEME.Gold, "Tướng 1")
	tetherRing2 = mkTetherRing("TetherRing2", THEME.Cyan, "Tướng 2")
	tetherBar = Instance.new("Frame"); tetherBar.Name = "TetherGuideBar"; tetherBar.AnchorPoint = Vector2.new(0.5, 0.5); tetherBar.Size = UDim2.fromOffset(100, 5); tetherBar.BackgroundColor3 = Color3.new(1, 1, 1); tetherBar.BackgroundTransparency = 0.18; tetherBar.BorderSizePixel = 0; tetherBar.ZIndex = 47; tetherBar.Parent = tetherGuideLayer
	addCorner(tetherBar, UDim.new(1, 0)); addGrad(tetherBar, THEME.Gold, THEME.Cyan, 0)
	tetherOrb = Instance.new("Frame"); tetherOrb.Name = "TetherDragOrb"; tetherOrb.AnchorPoint = Vector2.new(0.5, 0.5); tetherOrb.Size = UDim2.fromOffset(22, 22); tetherOrb.BackgroundColor3 = Color3.fromRGB(255, 252, 224); tetherOrb.BorderSizePixel = 0; tetherOrb.ZIndex = 50; tetherOrb.Parent = tetherGuideLayer
	addCorner(tetherOrb, UDim.new(1, 0)); addStroke(tetherOrb, THEME.Gold, 3.0, 0)
	tetherPill = Instance.new("Frame"); tetherPill.Name = "TetherDragPill"; tetherPill.AnchorPoint = Vector2.new(0.5, 1); tetherPill.Size = UDim2.fromOffset(252, 28); tetherPill.BackgroundColor3 = Color3.fromRGB(14, 19, 32); tetherPill.BackgroundTransparency = 0.06; tetherPill.BorderSizePixel = 0; tetherPill.ZIndex = 50; tetherPill.Parent = tetherGuideLayer
	addCorner(tetherPill, UDim.new(0, 8)); addStroke(tetherPill, THEME.Gold, 1.8, 0.08)
	local tetherPillLbl = Instance.new("TextLabel"); tetherPillLbl.Size = UDim2.fromScale(1, 1); tetherPillLbl.BackgroundTransparency = 1; tetherPillLbl.FontFace = FONT_BLACK; tetherPillLbl.TextSize = 12; tetherPillLbl.TextColor3 = Color3.fromRGB(255, 240, 152); tetherPillLbl.Text = "GIỮ CHUỘT KÉO TỪ ĐÂY → SANG ĐÂY"; tetherPillLbl.ZIndex = 51; tetherPillLbl.Parent = tetherPill

	bossSlamCallout = Instance.new("Frame"); bossSlamCallout.Name = "BossSlamSpaceCallout"; bossSlamCallout.AnchorPoint = Vector2.new(0.5, 1); bossSlamCallout.Position = UDim2.new(0.5, 0, 1, -104); bossSlamCallout.Size = UDim2.fromOffset(346, 38); bossSlamCallout.BackgroundColor3 = Color3.fromRGB(142, 22, 26); bossSlamCallout.BackgroundTransparency = 0.14; bossSlamCallout.BorderSizePixel = 0; bossSlamCallout.Visible = false; bossSlamCallout.ZIndex = 35; bossSlamCallout.Parent = arenaRoot
	addCorner(bossSlamCallout, UDim.new(0, 8)); addStroke(bossSlamCallout, THEME.Gold, 2.2, 0); attachScale(bossSlamCallout)
	local bscL = Instance.new("TextLabel"); bscL.Size = UDim2.fromScale(1, 1); bscL.BackgroundTransparency = 1; bscL.FontFace = FONT_BLACK; bscL.TextSize = 16; bscL.TextColor3 = Color3.new(1, 1, 1); bscL.TextStrokeTransparency = 0.2; bscL.Text = "▲ BẤM [SPACE] NHẢY QUA VÒNG ĐỎ! ▲"; bscL.Parent = bossSlamCallout

	-- 3) MID-LEFT 2-UNIT SQUAD PANEL WITH SIGNATURE M BRAND MARK (ZERO STRAY STICKS + LAYERED GOLD GLASS!)
	midLeftContainer = Instance.new("Frame"); midLeftContainer.Name = "MidLeftDeployedSquad"; midLeftContainer.AnchorPoint = Vector2.new(0, 0.5); midLeftContainer.Position = UDim2.new(0, 14, 0.48, 0); midLeftContainer.Size = UDim2.fromOffset(214, 182); midLeftContainer.BackgroundTransparency = 1; midLeftContainer.Parent = arenaRoot; attachScale(midLeftContainer)
	local sqHdr = Instance.new("Frame"); sqHdr.Name = "SquadHeaderStrip"; sqHdr.Size = UDim2.fromOffset(208, 30); sqHdr.ClipsDescendants = true; sqHdr.ZIndex = 20; sqHdr.Parent = midLeftContainer
	applyCyberGlassChrome(sqHdr, {
		AccentColor = THEME.BorderGold,
		BorderTop = Color3.fromRGB(255, 232, 146),
		BorderMid = Color3.fromRGB(142, 108, 46),
		BorderBot = Color3.fromRGB(234, 185, 73),
		StrokeThickness = 1.4,
		StrokeTransparency = 0.10,
		CornerRadius = UDim.new(0, 6),
		PatternTransparency = 0.91,
		ZBase = 20,
	})
	-- Subtle warm golden radial backlight behind signature M emblem
	addRadialGlow(sqHdr, Color3.fromRGB(255, 214, 96), UDim2.fromOffset(52, 46), UDim2.fromOffset(20, 15), 0.72, 21)
	-- Signature M Brand Mark (MANDATORY: rbxassetid://97034973264891)
	local sqBrandMClip = Instance.new("Frame"); sqBrandMClip.Name = "BrandMEmblemClip"; sqBrandMClip.Position = UDim2.fromOffset(6, 3); sqBrandMClip.Size = UDim2.fromOffset(30, 24); sqBrandMClip.BackgroundTransparency = 1; sqBrandMClip.ClipsDescendants = true; sqBrandMClip.ZIndex = 23; sqBrandMClip.Parent = sqHdr
	local sqBrandM = Instance.new("ImageLabel"); sqBrandM.Name = "BrandMEmblem"; sqBrandM.Image = CHROME_IDS.BrandM; sqBrandM.ScaleType = Enum.ScaleType.Fit
	sqBrandM.BackgroundTransparency = 1; sqBrandM.Size = UDim2.fromOffset(122, 24); sqBrandM.Position = UDim2.fromOffset(-1, 0); sqBrandM.ZIndex = 23; sqBrandM.Parent = sqBrandMClip
	squadHeaderLbl = Instance.new("TextLabel"); squadHeaderLbl.Position = UDim2.fromOffset(40, 0); squadHeaderLbl.Size = UDim2.new(1, -46, 1, 0); squadHeaderLbl.BackgroundTransparency = 1
	squadHeaderLbl.FontFace = FONT_BLACK; squadHeaderLbl.TextSize = 11; squadHeaderLbl.TextXAlignment = Enum.TextXAlignment.Left; squadHeaderLbl.TextColor3 = Color3.fromRGB(255, 224, 128); squadHeaderLbl.Text = "ĐỘI HÌNH • 02 / 02"; squadHeaderLbl.ZIndex = 23; squadHeaderLbl.Parent = sqHdr

	midLeftUnitsFrame = Instance.new("Frame"); midLeftUnitsFrame.Position = UDim2.fromOffset(0, 36); midLeftUnitsFrame.Size = UDim2.fromOffset(214, 146); midLeftUnitsFrame.BackgroundTransparency = 1; midLeftUnitsFrame.Parent = midLeftContainer
	local ul = Instance.new("UIListLayout"); ul.FillDirection = Enum.FillDirection.Vertical; ul.Padding = UDim.new(0, 8); ul.SortOrder = Enum.SortOrder.LayoutOrder; ul.Parent = midLeftUnitsFrame

	-- 4) ELEMENTAL LEGEND & TOOLTIP (DOCKED CLEANLY ABOVE BOTTOM-RIGHT COMMAND DOCK DURING COMBAT)
	elementalLegendStrip = Instance.new("Frame"); elementalLegendStrip.Name = "ElementalLegendStrip"; elementalLegendStrip.AnchorPoint = Vector2.new(1, 1); elementalLegendStrip.Position = UDim2.new(1, -12, 1, -76); elementalLegendStrip.Size = UDim2.fromOffset(0, 26); elementalLegendStrip.AutomaticSize = Enum.AutomaticSize.X
	elementalLegendStrip.Visible = false; elementalLegendStrip.ZIndex = 25; elementalLegendStrip.Parent = arenaRoot; attachScale(elementalLegendStrip)
	applyCyberGlassChrome(elementalLegendStrip, { AccentColor = THEME.BorderGold, StrokeThickness = 1.2, CornerRadius = UDim.new(0, 6), SkipFullScaleChildren = true, ZBase = 25 })
	local elPad = Instance.new("UIPadding"); elPad.PaddingLeft = UDim.new(0, 10); elPad.PaddingRight = UDim.new(0, 10); elPad.Parent = elementalLegendStrip
	local elLayout = Instance.new("UIListLayout"); elLayout.FillDirection = Enum.FillDirection.Horizontal; elLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center; elLayout.VerticalAlignment = Enum.VerticalAlignment.Center; elLayout.Padding = UDim.new(0, 10); elLayout.SortOrder = Enum.SortOrder.LayoutOrder; elLayout.Parent = elementalLegendStrip
	for idx, item in ipairs({
		{ Text = "🔥 LỬA: Đốt địch • Giải Băng", Col = Color3.fromRGB(255, 152, 76) },
		{ Text = "❄ BĂNG: Đóng băng • Dập Cháy", Col = Color3.fromRGB(118, 224, 255) },
		{ Text = "💚 HỒI: Hồi HP/Mana • Giải Choáng", Col = Color3.fromRGB(98, 242, 146) },
	}) do
		local chip = Instance.new("TextLabel"); chip.LayoutOrder = idx; chip.Size = UDim2.fromOffset(0, 20); chip.AutomaticSize = Enum.AutomaticSize.X; chip.BackgroundTransparency = 1
		chip.FontFace = FONT_BOLD; chip.TextSize = 10; chip.TextColor3 = item.Col; chip.Text = item.Text; chip.ZIndex = 26; chip.Parent = elementalLegendStrip
	end

	tooltipBar = Instance.new("Frame"); tooltipBar.Name = "HotbarTooltip"; tooltipBar.AnchorPoint = Vector2.new(1, 1); tooltipBar.Position = UDim2.new(1, -12, 1, -76); tooltipBar.Size = UDim2.fromOffset(420, 26); tooltipBar.ClipsDescendants = true; tooltipBar.Visible = false; tooltipBar.ZIndex = 26; tooltipBar.Parent = arenaRoot; attachScale(tooltipBar)
	applyCyberGlassChrome(tooltipBar, { AccentColor = THEME.BorderCyan, StrokeThickness = 1.2, CornerRadius = THEME.RadiusSmall, PatternTransparency = 0.93, ZBase = 26 })
	tooltipLbl = Instance.new("TextLabel"); tooltipLbl.Size = UDim2.new(1, -14, 1, 0); tooltipLbl.Position = UDim2.fromOffset(7, 0); tooltipLbl.BackgroundTransparency = 1; tooltipLbl.FontFace = FONT_BOLD; tooltipLbl.TextSize = 11; tooltipLbl.TextColor3 = THEME.Text; tooltipLbl.TextTruncate = Enum.TextTruncate.AtEnd; tooltipLbl.ZIndex = 28; tooltipLbl.Parent = tooltipBar

	-- 5) BOTTOM-RIGHT AAA CYBER-GLASS TACTICAL COMMAND DOCK (REAL 2D PAINTED ICONS + ANIMATED JUICY CTA!)
	bottomRightDock = Instance.new("Frame"); bottomRightDock.Name = "BottomRightCommandDock"; bottomRightDock.AnchorPoint = Vector2.new(1, 1); bottomRightDock.Position = UDim2.new(1, -12, 1, -10); bottomRightDock.Size = UDim2.fromOffset(0, 60); bottomRightDock.AutomaticSize = Enum.AutomaticSize.X; bottomRightDock.ZIndex = 20; bottomRightDock.Parent = arenaRoot; attachScale(bottomRightDock)
	applyCyberGlassChrome(bottomRightDock, {
		AccentColor = THEME.BorderCyan,
		BorderTop = Color3.fromRGB(132, 238, 255),
		BorderMid = Color3.fromRGB(48, 86, 122),
		BorderBot = Color3.fromRGB(72, 224, 255),
		StrokeThickness = 1.5,
		StrokeTransparency = 0.16,
		CornerRadius = UDim.new(0, 9),
		SkipFullScaleChildren = true,
		ZBase = 20,
	})

	-- Clean glowing neon-cyan left accent pill (fixed offset -> zero AutomaticSize cycle!)
	local leftBevelGlow = Instance.new("Frame"); leftBevelGlow.Name = "LeftCyanBevelGlow"; leftBevelGlow.Position = UDim2.fromOffset(1, 8); leftBevelGlow.Size = UDim2.fromOffset(3, 44); leftBevelGlow.BackgroundColor3 = Color3.fromRGB(86, 238, 255); leftBevelGlow.BorderSizePixel = 0; leftBevelGlow.ZIndex = 22; leftBevelGlow.Parent = bottomRightDock
	addCorner(leftBevelGlow, UDim.new(1, 0))

	local dockRow = Instance.new("Frame"); dockRow.Name = "DockButtonsRow"; dockRow.Size = UDim2.fromOffset(0, 60); dockRow.AutomaticSize = Enum.AutomaticSize.X; dockRow.BackgroundTransparency = 1; dockRow.ZIndex = 21; dockRow.Parent = bottomRightDock
	local dockPad = Instance.new("UIPadding"); dockPad.PaddingLeft = UDim.new(0, 10); dockPad.PaddingRight = UDim.new(0, 8); dockPad.Parent = dockRow
	local dockLayout = Instance.new("UIListLayout"); dockLayout.FillDirection = Enum.FillDirection.Horizontal; dockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right; dockLayout.VerticalAlignment = Enum.VerticalAlignment.Center; dockLayout.Padding = UDim.new(0, 8); dockLayout.SortOrder = Enum.SortOrder.LayoutOrder; dockLayout.Parent = dockRow

	-- Module 1: Combat Elemental Mini-Tray (Combat Phase ONLY — 5 Real 2D Painted Elemental Drop Icons + 2D Painted Flag Icon!)
	combatTray = Instance.new("Frame"); combatTray.Name = "CombatElementalTray"; combatTray.LayoutOrder = 1; combatTray.Size = UDim2.fromOffset(0, 48); combatTray.AutomaticSize = Enum.AutomaticSize.X; combatTray.BackgroundTransparency = 1; combatTray.Visible = false; combatTray.ZIndex = 21; combatTray.Parent = dockRow
	local ctLayout = Instance.new("UIListLayout"); ctLayout.FillDirection = Enum.FillDirection.Horizontal; ctLayout.VerticalAlignment = Enum.VerticalAlignment.Center; ctLayout.Padding = UDim.new(0, 6); ctLayout.SortOrder = Enum.SortOrder.LayoutOrder; ctLayout.Parent = combatTray

	for sIdx = 1, ProtoConfig.MAX_HOTBAR_SLOTS do
		local sb = Instance.new("TextButton"); sb.Name = "HotbarSlot_" .. tostring(sIdx); sb.LayoutOrder = sIdx; sb.Size = UDim2.fromOffset(50, 48)
		sb.BackgroundColor3 = Color3.fromRGB(14, 20, 32); sb.BorderSizePixel = 0; sb.Text = ""; sb.AutoButtonColor = false; sb.ClipsDescendants = true; sb.ZIndex = 22; sb.Parent = combatTray
		addCorner(sb, UDim.new(0, 6)); local ss = addStroke(sb, THEME.Border, 1.1, 0.42); addGrad(sb, Color3.fromRGB(22, 32, 50), Color3.fromRGB(10, 15, 26), 90)
		local kl = Instance.new("TextLabel"); kl.Position = UDim2.fromOffset(2, 2); kl.Size = UDim2.fromOffset(14, 13); kl.BackgroundColor3 = Color3.fromRGB(18, 26, 42); kl.BorderSizePixel = 0; kl.FontFace = FONT_BLACK; kl.TextSize = 8; kl.TextColor3 = THEME.Gold; kl.Text = tostring(sIdx); kl.ZIndex = 26; kl.Parent = sb; addCorner(kl, UDim.new(0, 3)); addStroke(kl, THEME.BorderGold, 0.8, 0.45)
		local icBox = Instance.new("Frame"); icBox.Name = "ElementIcon"; icBox.AnchorPoint = Vector2.new(0.5, 0); icBox.Position = UDim2.new(0.5, 0, 0, 3); icBox.Size = UDim2.fromOffset(30, 30); icBox.BackgroundTransparency = 1; icBox.Visible = false; icBox.ZIndex = 23; icBox.Parent = sb
		local rib = Instance.new("TextLabel"); rib.AnchorPoint = Vector2.new(0.5, 1); rib.Position = UDim2.new(0.5, 0, 1, -2); rib.Size = UDim2.new(1, -4, 0, 13); rib.BackgroundColor3 = THEME.SurfaceElevated; rib.BorderSizePixel = 0; rib.FontFace = FONT_BLACK; rib.TextSize = 8; rib.TextColor3 = Color3.new(1, 1, 1); rib.Visible = false; rib.ZIndex = 26; rib.Parent = sb; addCorner(rib, UDim.new(0, 3))
		local em = Instance.new("TextLabel"); em.Position = UDim2.fromOffset(2, 16); em.Size = UDim2.new(1, -4, 0, 22); em.BackgroundTransparency = 1; em.FontFace = FONT_BOLD; em.TextSize = 9; em.TextColor3 = Color3.fromRGB(108, 126, 150); em.Text = "—"; em.ZIndex = 23; em.Parent = sb
		sb.MouseEnter:Connect(function() hoveredSlot = sIdx; updateTooltip() end)
		sb.MouseLeave:Connect(function() if hoveredSlot == sIdx then hoveredSlot = nil; updateTooltip() end end)
		sb.Activated:Connect(function() if callbacks.OnClickHotbarSlot then callbacks.OnClickHotbarSlot(sIdx) end end)
		hotbarSlotsUI[sIdx] = { Btn = sb, Stroke = ss, IconContainer = icBox, Ribbon = rib, EmptyLbl = em, CurrentDropId = nil }
	end

	btnFlag = Instance.new("TextButton"); btnFlag.Name = "TargetFlagBtn"; btnFlag.LayoutOrder = 4; btnFlag.Size = UDim2.fromOffset(50, 48); btnFlag.Text = ""; btnFlag.AutoButtonColor = false; btnFlag.ClipsDescendants = true; btnFlag.ZIndex = 22; btnFlag.Parent = combatTray
	btnFlagStroke = applyCyberGlassChrome(btnFlag, {
		AccentColor = Color3.fromRGB(92, 182, 255),
		BorderTop = Color3.fromRGB(168, 224, 255),
		BorderBot = Color3.fromRGB(88, 174, 248),
		StrokeThickness = 1.3,
		StrokeTransparency = 0.14,
		BgTop = Color3.fromRGB(26, 46, 76),
		BgMid = Color3.fromRGB(16, 28, 48),
		BgBot = Color3.fromRGB(10, 18, 32),
		CornerRadius = UDim.new(0, 6),
		PatternTransparency = 0.92,
		ZBase = 22,
	})
	local flagIc = Instance.new("Frame"); flagIc.AnchorPoint = Vector2.new(0.5, 0); flagIc.Position = UDim2.new(0.5, 0, 0, 3); flagIc.Size = UDim2.fromOffset(24, 24); flagIc.BackgroundTransparency = 1; flagIc.ZIndex = 24; flagIc.Parent = btnFlag
	mountPaintedDockIcon(flagIc, "Proto_Hud_Flag", Color3.fromRGB(255, 112, 92), 24)
	btnFlagLbl = Instance.new("TextLabel"); btnFlagLbl.Position = UDim2.fromOffset(2, 28); btnFlagLbl.Size = UDim2.new(1, -4, 0, 17); btnFlagLbl.BackgroundTransparency = 1; btnFlagLbl.FontFace = FONT_BLACK; btnFlagLbl.TextSize = 9; btnFlagLbl.TextWrapped = true; btnFlagLbl.TextColor3 = Color3.fromRGB(224, 244, 255); btnFlagLbl.Text = "CỜ"; btnFlagLbl.ZIndex = 24; btnFlagLbl.Parent = btnFlag
	btnFlag.Activated:Connect(function() if btnFlag.Active then callbacks.OnToggleTargetFlag() end end)

	local ctDiv = Instance.new("Frame"); ctDiv.LayoutOrder = 5; ctDiv.Size = UDim2.fromOffset(1, 34); ctDiv.BackgroundColor3 = THEME.BorderCyan; ctDiv.BackgroundTransparency = 0.62; ctDiv.BorderSizePixel = 0; ctDiv.ZIndex = 22; ctDiv.Parent = combatTray

	-- Module 2: Floor 2 Tank Barricade Button (Floor 2 Prep ONLY!)
	btnBuildBarricade = Instance.new("TextButton"); btnBuildBarricade.Name = "BarricadeBuildBtn"; btnBuildBarricade.LayoutOrder = 2; btnBuildBarricade.Size = UDim2.fromOffset(92, 48); btnBuildBarricade.Text = ""; btnBuildBarricade.AutoButtonColor = false; btnBuildBarricade.ClipsDescendants = true; btnBuildBarricade.Visible = false; btnBuildBarricade.ZIndex = 22; btnBuildBarricade.Parent = dockRow
	btnBuildBarricadeStroke = applyCyberGlassChrome(btnBuildBarricade, {
		AccentColor = THEME.BorderGold,
		BorderTop = Color3.fromRGB(255, 228, 128),
		BorderBot = Color3.fromRGB(232, 184, 82),
		StrokeThickness = 1.4,
		CornerRadius = UDim.new(0, 6),
		PatternTransparency = 0.92,
		ZBase = 22,
	})
	local barMain = Instance.new("TextLabel"); barMain.Position = UDim2.fromOffset(8, 7); barMain.Size = UDim2.new(1, -16, 0, 16); barMain.BackgroundTransparency = 1; barMain.FontFace = FONT_BLACK; barMain.TextSize = 11; barMain.TextColor3 = Color3.fromRGB(245, 204, 108); barMain.Text = "🛡 RÀO"; barMain.ZIndex = 24; barMain.Parent = btnBuildBarricade
	btnBuildBarricadeSubLbl = Instance.new("TextLabel"); btnBuildBarricadeSubLbl.Position = UDim2.fromOffset(8, 25); btnBuildBarricadeSubLbl.Size = UDim2.new(1, -16, 0, 14); btnBuildBarricadeSubLbl.BackgroundTransparency = 1; btnBuildBarricadeSubLbl.FontFace = FONT_BOLD; btnBuildBarricadeSubLbl.TextSize = 10; btnBuildBarricadeSubLbl.TextColor3 = Color3.fromRGB(168, 224, 198); btnBuildBarricadeSubLbl.Text = "• 0/1"; btnBuildBarricadeSubLbl.ZIndex = 24; btnBuildBarricadeSubLbl.Parent = btnBuildBarricade
	btnBuildBarricade.Activated:Connect(function() if callbacks.OnToggleBarricadeMode then callbacks.OnToggleBarricadeMode() end end)

	-- Module 3: [TÚI TƯỚNG • 2/2] (Prep Phase ONLY, 128 x 48, Real 2D Painted Pack Icon!)
	btnUnitBag = Instance.new("TextButton"); btnUnitBag.Name = "OpenUnitBagBtn"; btnUnitBag.LayoutOrder = 3; btnUnitBag.Size = UDim2.fromOffset(128, 48); btnUnitBag.Text = ""; btnUnitBag.AutoButtonColor = false; btnUnitBag.ClipsDescendants = true; btnUnitBag.ZIndex = 22; btnUnitBag.Parent = dockRow
	local bagStroke = applyCyberGlassChrome(btnUnitBag, {
		AccentColor = Color3.fromRGB(196, 174, 112),
		BorderTop = Color3.fromRGB(246, 220, 146),
		BorderMid = Color3.fromRGB(96, 108, 126),
		BorderBot = Color3.fromRGB(186, 162, 104),
		StrokeThickness = 1.4,
		StrokeTransparency = 0.12,
		BgTop = Color3.fromRGB(32, 42, 60),
		BgMid = Color3.fromRGB(18, 24, 38),
		BgBot = Color3.fromRGB(11, 15, 26),
		CornerRadius = UDim.new(0, 7),
		PatternTransparency = 0.91,
		ZBase = 22,
	})
	local bagSlot = Instance.new("Frame"); bagSlot.Position = UDim2.fromOffset(8, 9); bagSlot.Size = UDim2.fromOffset(30, 30); bagSlot.BackgroundColor3 = Color3.fromRGB(12, 18, 30); bagSlot.BackgroundTransparency = 0.25; bagSlot.BorderSizePixel = 0; bagSlot.ClipsDescendants = true; bagSlot.ZIndex = 24; bagSlot.Parent = btnUnitBag
	addCorner(bagSlot, UDim.new(0, 6)); addStroke(bagSlot, Color3.fromRGB(196, 174, 112), 1.0, 0.35)
	mountPaintedDockIcon(bagSlot, "Proto_Hud_Bag", Color3.fromRGB(244, 206, 108), 24)
	local bagTxt = Instance.new("TextLabel"); bagTxt.Position = UDim2.fromOffset(44, 7); bagTxt.Size = UDim2.new(1, -48, 0, 16); bagTxt.BackgroundTransparency = 1; bagTxt.FontFace = FONT_BLACK; bagTxt.TextSize = 11; bagTxt.TextXAlignment = Enum.TextXAlignment.Left; bagTxt.TextColor3 = Color3.fromRGB(246, 250, 255); bagTxt.Text = "TÚI TƯỚNG"; bagTxt.ZIndex = 24; bagTxt.Parent = btnUnitBag
	btnUnitBagSubLbl = Instance.new("TextLabel"); btnUnitBagSubLbl.Position = UDim2.fromOffset(44, 25); btnUnitBagSubLbl.Size = UDim2.new(1, -48, 0, 15); btnUnitBagSubLbl.BackgroundTransparency = 1; btnUnitBagSubLbl.FontFace = FONT_BOLD; btnUnitBagSubLbl.TextSize = 10; btnUnitBagSubLbl.TextXAlignment = Enum.TextXAlignment.Left; btnUnitBagSubLbl.TextColor3 = Color3.fromRGB(178, 198, 220); btnUnitBagSubLbl.Text = "• 2/2"; btnUnitBagSubLbl.ZIndex = 24; btnUnitBagSubLbl.Parent = btnUnitBag
	btnUnitBag.MouseEnter:Connect(function() bagStroke.Thickness = 2.0; bagStroke.Transparency = 0 end)
	btnUnitBag.MouseLeave:Connect(function() bagStroke.Thickness = 1.4; bagStroke.Transparency = 0.12 end)
	btnUnitBag.Activated:Connect(function() ProtoHUD.ToggleBag() end)

	-- Module 4: [◆ BUFF • 0] (ALWAYS visible & clickable in Prep AND Combat, 100 x 48, Real 2D Painted Relic Crystal Icon — toggles ActiveBuffsDrawer ONLY!)
	btnBuff = Instance.new("TextButton"); btnBuff.Name = "ActiveBuffsViewerBtn"; btnBuff.LayoutOrder = 4; btnBuff.Size = UDim2.fromOffset(100, 48); btnBuff.Text = ""; btnBuff.AutoButtonColor = false; btnBuff.Active = true; btnBuff.ClipsDescendants = true; btnBuff.ZIndex = 22; btnBuff.Parent = dockRow
	btnBuffStroke = applyCyberGlassChrome(btnBuff, {
		AccentColor = Color3.fromRGB(244, 206, 108),
		BorderTop = Color3.fromRGB(255, 236, 152),
		BorderMid = Color3.fromRGB(142, 106, 44),
		BorderBot = Color3.fromRGB(234, 185, 73),
		StrokeThickness = 1.5,
		StrokeTransparency = 0.10,
		BgTop = Color3.fromRGB(46, 38, 24),
		BgMid = Color3.fromRGB(24, 20, 18),
		BgBot = Color3.fromRGB(14, 12, 14),
		CornerRadius = UDim.new(0, 7),
		PatternTransparency = 0.91,
		ZBase = 22,
	})
	local buffSlot = Instance.new("Frame"); buffSlot.Position = UDim2.fromOffset(8, 9); buffSlot.Size = UDim2.fromOffset(30, 30); buffSlot.BackgroundColor3 = Color3.fromRGB(20, 16, 14); buffSlot.BackgroundTransparency = 0.22; buffSlot.BorderSizePixel = 0; buffSlot.ClipsDescendants = true; buffSlot.ZIndex = 24; buffSlot.Parent = btnBuff
	addCorner(buffSlot, UDim.new(0, 6)); addStroke(buffSlot, Color3.fromRGB(244, 206, 108), 1.0, 0.25)
	mountPaintedDockIcon(buffSlot, "Proto_Hud_Buff", Color3.fromRGB(255, 214, 88), 24)
	local buffTitleLbl = Instance.new("TextLabel"); buffTitleLbl.Position = UDim2.fromOffset(44, 7); buffTitleLbl.Size = UDim2.new(1, -48, 0, 16); buffTitleLbl.BackgroundTransparency = 1; buffTitleLbl.FontFace = FONT_BLACK; buffTitleLbl.TextSize = 12; buffTitleLbl.TextXAlignment = Enum.TextXAlignment.Left; buffTitleLbl.TextColor3 = Color3.fromRGB(255, 224, 132); buffTitleLbl.Text = "BUFF"; buffTitleLbl.ZIndex = 24; buffTitleLbl.Parent = btnBuff
	btnBuffCountLbl = Instance.new("TextLabel"); btnBuffCountLbl.Position = UDim2.fromOffset(44, 25); btnBuffCountLbl.Size = UDim2.new(1, -48, 0, 15); btnBuffCountLbl.BackgroundTransparency = 1; btnBuffCountLbl.FontFace = FONT_BOLD; btnBuffCountLbl.TextSize = 11; btnBuffCountLbl.TextXAlignment = Enum.TextXAlignment.Left; btnBuffCountLbl.TextColor3 = Color3.fromRGB(206, 186, 136); btnBuffCountLbl.Text = "• 0"; btnBuffCountLbl.ZIndex = 24; btnBuffCountLbl.Parent = btnBuff
	btnBuff.MouseEnter:Connect(function() btnBuffStroke.Thickness = 2.1; btnBuffStroke.Transparency = 0 end)
	btnBuff.MouseLeave:Connect(function() updateBuffButtonHighlights() end)
	btnBuff.Activated:Connect(function() ProtoHUD.ToggleBuffDrawer() end)

	-- Module 5: [AUTO • BẬT] (102 x 48, Real 2D Painted Crossed Energy Blades Icon!)
	btnAuto = Instance.new("TextButton"); btnAuto.Name = "AutoToggleBtn"; btnAuto.LayoutOrder = 5; btnAuto.Size = UDim2.fromOffset(102, 48); btnAuto.Text = ""; btnAuto.AutoButtonColor = false; btnAuto.ClipsDescendants = true; btnAuto.ZIndex = 22; btnAuto.Parent = dockRow
	btnAutoStroke = applyCyberGlassChrome(btnAuto, {
		AccentColor = Color3.fromRGB(72, 214, 255),
		BorderTop = Color3.fromRGB(152, 244, 255),
		BorderMid = Color3.fromRGB(48, 96, 134),
		BorderBot = Color3.fromRGB(72, 214, 255),
		StrokeThickness = 1.5,
		StrokeTransparency = 0.10,
		BgTop = Color3.fromRGB(24, 52, 82),
		BgMid = Color3.fromRGB(14, 30, 50),
		BgBot = Color3.fromRGB(9, 18, 32),
		CornerRadius = UDim.new(0, 7),
		PatternTransparency = 0.90,
		ZBase = 22,
	})
	local autoSlot = Instance.new("Frame"); autoSlot.Position = UDim2.fromOffset(8, 9); autoSlot.Size = UDim2.fromOffset(30, 30); autoSlot.BackgroundColor3 = Color3.fromRGB(10, 22, 38); autoSlot.BackgroundTransparency = 0.22; autoSlot.BorderSizePixel = 0; autoSlot.ClipsDescendants = true; autoSlot.ZIndex = 24; autoSlot.Parent = btnAuto
	addCorner(autoSlot, UDim.new(0, 6)); addStroke(autoSlot, Color3.fromRGB(72, 214, 255), 1.0, 0.25)
	mountPaintedDockIcon(autoSlot, "Proto_Hud_Auto", Color3.fromRGB(72, 224, 255), 24)
	local autoTitleLbl = Instance.new("TextLabel"); autoTitleLbl.Position = UDim2.fromOffset(44, 7); autoTitleLbl.Size = UDim2.new(1, -48, 0, 16); autoTitleLbl.BackgroundTransparency = 1; autoTitleLbl.FontFace = FONT_BLACK; autoTitleLbl.TextSize = 12; autoTitleLbl.TextXAlignment = Enum.TextXAlignment.Left; autoTitleLbl.TextColor3 = Color3.fromRGB(236, 250, 255); autoTitleLbl.Text = "AUTO"; autoTitleLbl.ZIndex = 24; autoTitleLbl.Parent = btnAuto
	btnAutoStateLbl = Instance.new("TextLabel"); btnAutoStateLbl.Position = UDim2.fromOffset(44, 25); btnAutoStateLbl.Size = UDim2.new(1, -48, 0, 15); btnAutoStateLbl.BackgroundTransparency = 1; btnAutoStateLbl.FontFace = FONT_BOLD; btnAutoStateLbl.TextSize = 11; btnAutoStateLbl.TextXAlignment = Enum.TextXAlignment.Left; btnAutoStateLbl.TextColor3 = Color3.fromRGB(92, 232, 255); btnAutoStateLbl.Text = "• BẬT"; btnAutoStateLbl.ZIndex = 24; btnAutoStateLbl.Parent = btnAuto
	btnAuto.Activated:Connect(function() callbacks.OnToggleAuto() end)

	-- Module 6: [▶ BẮT ĐẦU] AAA Hero Primary CTA (9-Slice Chrome_BtnJuicy + Specular Rim + Animated Diagonal Sheen Sweep + Hover Bounce!)
	btnStart = Instance.new("TextButton"); btnStart.Name = "StartWaveBtn"; btnStart.LayoutOrder = 6; btnStart.Size = UDim2.fromOffset(182, 48)
	btnStart.BackgroundColor3 = Color3.new(1, 1, 1); btnStart.BorderSizePixel = 0; btnStart.Text = ""; btnStart.AutoButtonColor = false; btnStart.ClipsDescendants = true; btnStart.ZIndex = 22; btnStart.Parent = dockRow
	addCorner(btnStart, UDim.new(0, 8)); btnStartStroke = addStroke(btnStart, Color3.fromRGB(118, 255, 198), 1.8, 0.04)
	btnStartGrad = addGrad(btnStart, Color3.fromRGB(32, 214, 128), Color3.fromRGB(12, 108, 76), 15)
	local startHoverScale = Instance.new("UIScale"); startHoverScale.Scale = 1; startHoverScale.Parent = btnStart

	-- 9-Slice Glossy Chrome_BtnJuicy overlay
	btnStartJuicyImg = Instance.new("ImageLabel"); btnStartJuicyImg.Name = "JuicyBtnChrome"; btnStartJuicyImg.Size = UDim2.fromScale(1, 1); btnStartJuicyImg.BackgroundTransparency = 1
	btnStartJuicyImg.Image = resolveManifestId("Chrome_BtnJuicy", CHROME_IDS.BtnJuicy); btnStartJuicyImg.ScaleType = Enum.ScaleType.Slice; btnStartJuicyImg.SliceCenter = Rect.new(74, 0, 438, 160); btnStartJuicyImg.SliceScale = 0.22
	btnStartJuicyImg.ImageColor3 = Color3.fromRGB(92, 255, 186); btnStartJuicyImg.ImageTransparency = 0.44; btnStartJuicyImg.ZIndex = 23; btnStartJuicyImg.Parent = btnStart

	-- Top 1px bright mint specular rim + soft mint radial bloom
	mkPartUI(btnStart, UDim2.new(1, -16, 0, 1), UDim2.new(0.5, 0, 0, 1), Color3.fromRGB(220, 255, 240), 0, 0.24, nil, 25)
	btnStartGlow = addRadialGlow(btnStart, Color3.fromRGB(116, 255, 206), UDim2.fromOffset(82, 62), UDim2.new(1, -18, 0.5, 0), 0.62, 23)

	-- Animated subtle diagonal light-sheen sweep (slides cleanly every 3.0s)
	local sheenSweep = Instance.new("Frame"); sheenSweep.Name = "AnimatedLightSheen"; sheenSweep.Size = UDim2.fromScale(1, 1); sheenSweep.BackgroundColor3 = Color3.fromRGB(230, 255, 245); sheenSweep.BackgroundTransparency = 0.58; sheenSweep.BorderSizePixel = 0; sheenSweep.ZIndex = 24; sheenSweep.Parent = btnStart
	btnStartSheenGrad = Instance.new("UIGradient"); btnStartSheenGrad.Rotation = 24; btnStartSheenGrad.Offset = Vector2.new(-1.2, 0)
	btnStartSheenGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.38, 1),
		NumberSequenceKeypoint.new(0.50, 0.20),
		NumberSequenceKeypoint.new(0.62, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	btnStartSheenGrad.Parent = sheenSweep

	-- Crisp 4-point diamond flare on right edge
	btnStartFlare = Instance.new("Frame"); btnStartFlare.Name = "RightEdgeFlare"; btnStartFlare.AnchorPoint = Vector2.new(1, 0.5); btnStartFlare.Position = UDim2.new(1, -6, 0.5, 0); btnStartFlare.Size = UDim2.fromOffset(26, 26); btnStartFlare.BackgroundTransparency = 1; btnStartFlare.ZIndex = 25; btnStartFlare.Parent = btnStart
	mkPartUI(btnStartFlare, UDim2.fromOffset(22, 2), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(224, 255, 246), 0, 0.14, UDim.new(1, 0), 25)
	mkPartUI(btnStartFlare, UDim2.fromOffset(2, 22), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(224, 255, 246), 0, 0.14, UDim.new(1, 0), 25)
	mkPartUI(btnStartFlare, UDim2.fromOffset(6, 6), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(246, 255, 252), 45, 0.04, UDim.new(0, 1), 26)

	btnStartMainLbl = Instance.new("TextLabel"); btnStartMainLbl.Position = UDim2.fromOffset(8, 5); btnStartMainLbl.Size = UDim2.new(1, -18, 0, 23); btnStartMainLbl.BackgroundTransparency = 1; btnStartMainLbl.FontFace = FONT_BLACK; btnStartMainLbl.TextSize = 17; btnStartMainLbl.TextColor3 = Color3.new(1, 1, 1); btnStartMainLbl.TextStrokeColor3 = Color3.fromRGB(6, 36, 24); btnStartMainLbl.TextStrokeTransparency = 0.36; btnStartMainLbl.Text = "▶ BẮT ĐẦU"; btnStartMainLbl.ZIndex = 26; btnStartMainLbl.Parent = btnStart
	btnStartSubLbl = Instance.new("TextLabel"); btnStartSubLbl.Position = UDim2.fromOffset(8, 29); btnStartSubLbl.Size = UDim2.new(1, -18, 0, 13); btnStartSubLbl.BackgroundTransparency = 1; btnStartSubLbl.FontFace = FONT_BOLD; btnStartSubLbl.TextSize = 8; btnStartSubLbl.TextColor3 = Color3.fromRGB(196, 255, 230); btnStartSubLbl.Text = "START BATTLE // DEPLOYMENT"; btnStartSubLbl.ZIndex = 26; btnStartSubLbl.Parent = btnStart

	local ctaAnim = TweenInfo.new(0.16, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
	btnStart.MouseEnter:Connect(function()
		if btnStart.Active then TweenService:Create(startHoverScale, ctaAnim, { Scale = 1.04 }):Play() end
	end)
	btnStart.MouseLeave:Connect(function()
		TweenService:Create(startHoverScale, ctaAnim, { Scale = 1.0 }):Play()
	end)
	btnStart.MouseButton1Down:Connect(function()
		if btnStart.Active then TweenService:Create(startHoverScale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.97 }):Play() end
	end)
	btnStart.MouseButton1Up:Connect(function()
		TweenService:Create(startHoverScale, ctaAnim, { Scale = 1.0 }):Play()
	end)
	btnStart.Activated:Connect(function()
		if not btnStart.Active then return end
		if latestPhase == "Prep" then
			callbacks.OnStartRound()
		elseif latestPhase == "Combat" then
			callbacks.OnReset()
		end
	end)

	-- 5B) AAA ACTIVE BUFFS INSPECTOR DRAWER (ANCHORED CLEANLY ABOVE BOTTOM-RIGHT COMMAND DOCK)
	activeBuffsDrawer = Instance.new("Frame")
	activeBuffsDrawer.Name = "ActiveBuffsDrawer"
	activeBuffsDrawer.AnchorPoint = Vector2.new(1, 1)
	activeBuffsDrawer.Position = UDim2.new(1, -12, 1, -78)
	activeBuffsDrawer.Size = UDim2.fromOffset(368, 0)
	activeBuffsDrawer.AutomaticSize = Enum.AutomaticSize.Y
	activeBuffsDrawer.ClipsDescendants = true
	activeBuffsDrawer.Visible = false
	activeBuffsDrawer.ZIndex = 34
	activeBuffsDrawer.Parent = arenaRoot
	applyCyberGlassChrome(activeBuffsDrawer, {
		AccentColor = THEME.BorderGold,
		BorderTop = Color3.fromRGB(255, 236, 148),
		BorderMid = Color3.fromRGB(132, 102, 46),
		BorderBot = Color3.fromRGB(234, 185, 73),
		StrokeThickness = 1.5,
		StrokeTransparency = 0.08,
		CornerRadius = UDim.new(0, 9),
		SkipFullScaleChildren = true,
		ZBase = 34,
	})
	attachScale(activeBuffsDrawer)
	local drawerConstraint = Instance.new("UISizeConstraint")
	drawerConstraint.MaxSize = Vector2.new(384, 304)
	drawerConstraint.Parent = activeBuffsDrawer
	local drawerLayout = Instance.new("UIListLayout")
	drawerLayout.FillDirection = Enum.FillDirection.Vertical
	drawerLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	drawerLayout.SortOrder = Enum.SortOrder.LayoutOrder
	drawerLayout.Parent = activeBuffsDrawer

	-- Thin glowing cyan-gold top trim bar
	local drawerTopTrim = Instance.new("Frame")
	drawerTopTrim.Name = "TopCyanTrim"
	drawerTopTrim.LayoutOrder = 0
	drawerTopTrim.Size = UDim2.new(1, 0, 0, 2)
	drawerTopTrim.BackgroundColor3 = Color3.new(1, 1, 1)
	drawerTopTrim.BorderSizePixel = 0
	drawerTopTrim.ZIndex = 36
	drawerTopTrim.Parent = activeBuffsDrawer
	local trimGrad = Instance.new("UIGradient")
	trimGrad.Rotation = 0
	trimGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, THEME.BorderCyan),
		ColorSequenceKeypoint.new(0.5, THEME.BorderGold),
		ColorSequenceKeypoint.new(1, THEME.BorderCyan),
	})
	trimGrad.Parent = drawerTopTrim

	local drawerHeader = Instance.new("Frame")
	drawerHeader.Name = "Header"
	drawerHeader.LayoutOrder = 1
	drawerHeader.Size = UDim2.new(1, 0, 0, 32)
	drawerHeader.BackgroundTransparency = 1
	drawerHeader.ZIndex = 35
	drawerHeader.Parent = activeBuffsDrawer
	activeBuffsTitleLbl = Instance.new("TextLabel")
	activeBuffsTitleLbl.Position = UDim2.fromOffset(12, 0)
	activeBuffsTitleLbl.Size = UDim2.new(1, -48, 1, 0)
	activeBuffsTitleLbl.BackgroundTransparency = 1
	activeBuffsTitleLbl.FontFace = FONT_BLACK
	activeBuffsTitleLbl.TextSize = 12
	activeBuffsTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	activeBuffsTitleLbl.TextColor3 = Color3.fromRGB(245, 204, 108)
	activeBuffsTitleLbl.Text = "◆ BUFF ĐÃ CHỌN (0)"
	activeBuffsTitleLbl.ZIndex = 36
	activeBuffsTitleLbl.Parent = drawerHeader
	local btnCloseDrawer = Instance.new("TextButton")
	btnCloseDrawer.Name = "CloseBuffDrawerBtn"
	btnCloseDrawer.AnchorPoint = Vector2.new(1, 0.5)
	btnCloseDrawer.Position = UDim2.new(1, -8, 0.5, 0)
	btnCloseDrawer.Size = UDim2.fromOffset(24, 22)
	btnCloseDrawer.BackgroundColor3 = Color3.fromRGB(46, 22, 28)
	btnCloseDrawer.BorderSizePixel = 0
	btnCloseDrawer.FontFace = FONT_BLACK
	btnCloseDrawer.TextSize = 12
	btnCloseDrawer.TextColor3 = THEME.Text
	btnCloseDrawer.Text = "X"
	btnCloseDrawer.AutoButtonColor = false
	btnCloseDrawer.ZIndex = 36
	btnCloseDrawer.Parent = drawerHeader
	addCorner(btnCloseDrawer, UDim.new(0, 5))
	addStroke(btnCloseDrawer, Color3.fromRGB(239, 92, 92), 1.0, 0.28)
	btnCloseDrawer.Activated:Connect(function() ProtoHUD.SetBuffDrawerVisible(false) end)

	local drawerDivWrap = Instance.new("Frame")
	drawerDivWrap.LayoutOrder = 2
	drawerDivWrap.Size = UDim2.new(1, 0, 0, 1)
	drawerDivWrap.BackgroundTransparency = 1
	drawerDivWrap.ZIndex = 35
	drawerDivWrap.Parent = activeBuffsDrawer
	local drawerDiv = Instance.new("Frame")
	drawerDiv.AnchorPoint = Vector2.new(0.5, 0.5)
	drawerDiv.Position = UDim2.fromScale(0.5, 0.5)
	drawerDiv.Size = UDim2.new(1, -20, 0, 1)
	drawerDiv.BackgroundColor3 = Color3.fromRGB(234, 185, 73)
	drawerDiv.BackgroundTransparency = 0.65
	drawerDiv.BorderSizePixel = 0
	drawerDiv.ZIndex = 35
	drawerDiv.Parent = drawerDivWrap

	activeBuffsScroll = Instance.new("ScrollingFrame")
	activeBuffsScroll.Name = "ActiveBuffsList"
	activeBuffsScroll.LayoutOrder = 3
	activeBuffsScroll.Size = UDim2.new(1, 0, 0, 56)
	activeBuffsScroll.BackgroundTransparency = 1
	activeBuffsScroll.BorderSizePixel = 0
	activeBuffsScroll.ScrollBarThickness = 4
	activeBuffsScroll.ScrollBarImageColor3 = Color3.fromRGB(234, 185, 73)
	activeBuffsScroll.CanvasSize = UDim2.fromOffset(0, 56)
	activeBuffsScroll.ClipsDescendants = true
	activeBuffsScroll.ZIndex = 35
	activeBuffsScroll.Parent = activeBuffsDrawer
	local dScrollPad = Instance.new("UIPadding")
	dScrollPad.PaddingTop = UDim.new(0, 7)
	dScrollPad.PaddingBottom = UDim.new(0, 7)
	dScrollPad.Parent = activeBuffsScroll
	local dScrollLayout = Instance.new("UIListLayout")
	dScrollLayout.FillDirection = Enum.FillDirection.Vertical
	dScrollLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	dScrollLayout.Padding = UDim.new(0, 6)
	dScrollLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dScrollLayout.Parent = activeBuffsScroll

	activeBuffsEmptyLbl = Instance.new("TextLabel")
	activeBuffsEmptyLbl.Name = "EmptyStateLbl"
	activeBuffsEmptyLbl.LayoutOrder = 1
	activeBuffsEmptyLbl.Size = UDim2.new(1, -24, 0, 42)
	activeBuffsEmptyLbl.BackgroundTransparency = 1
	activeBuffsEmptyLbl.FontFace = FONT_MEDIUM
	activeBuffsEmptyLbl.TextSize = 11
	activeBuffsEmptyLbl.TextWrapped = true
	activeBuffsEmptyLbl.TextColor3 = Color3.fromRGB(160, 178, 202)
	activeBuffsEmptyLbl.Text = "Chưa có thẻ Buff nào • Vượt Đợt 2 & 4 để chọn thẻ cường hóa!"
	activeBuffsEmptyLbl.ZIndex = 36
	activeBuffsEmptyLbl.Parent = activeBuffsScroll

	-- FLOOR 3 RAID BURN PHASE BOTTOM-LEFT/CENTER BAR (HỎA CÔNG + SKIP-WAIT CTA)
	raidBurnStrip = Instance.new("Frame"); raidBurnStrip.Name = "Floor3RaidBurnStrip"; raidBurnStrip.AnchorPoint = Vector2.new(0, 1); raidBurnStrip.Position = UDim2.new(0, 14, 1, -12); raidBurnStrip.Size = UDim2.fromOffset(0, 48); raidBurnStrip.AutomaticSize = Enum.AutomaticSize.X
	raidBurnStrip.BackgroundColor3 = Color3.fromRGB(28, 14, 14); raidBurnStrip.BackgroundTransparency = 0.08; raidBurnStrip.BorderSizePixel = 0; raidBurnStrip.Visible = false; raidBurnStrip.ZIndex = 24; raidBurnStrip.Parent = arenaRoot
	addCorner(raidBurnStrip, UDim.new(0, 8)); addStroke(raidBurnStrip, Color3.fromRGB(255, 138, 42), 1.8, 0.08); addGrad(raidBurnStrip, Color3.fromRGB(48, 20, 16), Color3.fromRGB(22, 12, 14)); attachScale(raidBurnStrip)
	local rbPad = Instance.new("UIPadding"); rbPad.PaddingLeft = UDim.new(0, 12); rbPad.PaddingRight = UDim.new(0, 8); rbPad.Parent = raidBurnStrip
	local rbL = Instance.new("UIListLayout"); rbL.FillDirection = Enum.FillDirection.Horizontal; rbL.HorizontalAlignment = Enum.HorizontalAlignment.Center; rbL.VerticalAlignment = Enum.VerticalAlignment.Center; rbL.Padding = UDim.new(0, 10); rbL.SortOrder = Enum.SortOrder.LayoutOrder; rbL.Parent = raidBurnStrip
	raidBurnStatusLbl = Instance.new("TextLabel"); raidBurnStatusLbl.LayoutOrder = 1; raidBurnStatusLbl.Size = UDim2.fromOffset(0, 30); raidBurnStatusLbl.AutomaticSize = Enum.AutomaticSize.X; raidBurnStatusLbl.BackgroundTransparency = 1
	raidBurnStatusLbl.FontFace = FONT_BLACK; raidBurnStatusLbl.TextSize = 13; raidBurnStatusLbl.TextColor3 = Color3.fromRGB(255, 224, 118); raidBurnStatusLbl.Text = "🔥 HỎA CÔNG: Đốt căn cứ địch [E] (0/4) • Còn 22s"; raidBurnStatusLbl.Parent = raidBurnStrip
	local btnSkipBurn = Instance.new("TextButton"); btnSkipBurn.Name = "SkipBurnPhaseBtn"; btnSkipBurn.LayoutOrder = 2; btnSkipBurn.Size = UDim2.fromOffset(132, 32)
	btnSkipBurn.BackgroundColor3 = Color3.fromRGB(34, 178, 86); btnSkipBurn.BorderSizePixel = 0; btnSkipBurn.FontFace = FONT_BLACK; btnSkipBurn.TextSize = 12; btnSkipBurn.TextColor3 = Color3.new(1, 1, 1); btnSkipBurn.Text = "▶ VÀO ĐỢT TIẾP"; btnSkipBurn.AutoButtonColor = false; btnSkipBurn.Parent = raidBurnStrip
	addCorner(btnSkipBurn, UDim.new(0, 6)); addStroke(btnSkipBurn, THEME.Gold, 1.4, 0.1); addGrad(btnSkipBurn, Color3.fromRGB(56, 218, 114), Color3.fromRGB(22, 136, 58))
	btnSkipBurn.Activated:Connect(function() if callbacks.OnSkipBurnPhase then callbacks.OnSkipBurnPhase() end end)

	-- BAG PLACEMENT MODE SLIM BOTTOM BANNER
	placementBanner = Instance.new("Frame"); placementBanner.Name = "BagPlacementBanner"; placementBanner.AnchorPoint = Vector2.new(0.5, 1); placementBanner.Position = UDim2.new(0.5, 0, 1, -76); placementBanner.Size = UDim2.fromOffset(560, 34); placementBanner.BackgroundColor3 = Color3.fromRGB(14, 26, 40); placementBanner.BackgroundTransparency = 0.08; placementBanner.BorderSizePixel = 0; placementBanner.Visible = false; placementBanner.ZIndex = 34; placementBanner.Parent = arenaRoot
	addCorner(placementBanner, UDim.new(0, 8)); addStroke(placementBanner, THEME.BorderCyan, 1.8, 0.06); attachScale(placementBanner)
	placementBannerLbl = Instance.new("TextLabel"); placementBannerLbl.Position = UDim2.fromOffset(12, 0); placementBannerLbl.Size = UDim2.new(1, -76, 1, 0); placementBannerLbl.BackgroundTransparency = 1; placementBannerLbl.FontFace = FONT_BOLD; placementBannerLbl.TextSize = 12; placementBannerLbl.TextXAlignment = Enum.TextXAlignment.Left; placementBannerLbl.TextTruncate = Enum.TextTruncate.AtEnd; placementBannerLbl.TextColor3 = Color3.fromRGB(220, 248, 255); placementBannerLbl.Parent = placementBanner
	local cancelPlaceBtn = Instance.new("TextButton"); cancelPlaceBtn.AnchorPoint = Vector2.new(1, 0.5); cancelPlaceBtn.Position = UDim2.new(1, -6, 0.5, 0); cancelPlaceBtn.Size = UDim2.fromOffset(58, 22); cancelPlaceBtn.BackgroundColor3 = Color3.fromRGB(146, 36, 42); cancelPlaceBtn.BorderSizePixel = 0; cancelPlaceBtn.FontFace = FONT_BOLD; cancelPlaceBtn.TextSize = 11; cancelPlaceBtn.TextColor3 = Color3.new(1, 1, 1); cancelPlaceBtn.Text = "Hủy"; cancelPlaceBtn.Parent = placementBanner; addCorner(cancelPlaceBtn, UDim.new(0, 5))
	cancelPlaceBtn.Activated:Connect(function()
		if callbacks.OnCancelBagPlacement then callbacks.OnCancelBagPlacement() end
		if callbacks.OnCancelBarricadeMode then callbacks.OnCancelBarricadeMode() end
	end)

	-- 6) 2-COLUMN CYBER-TACTICAL GLASSMORPHISM TÚI TƯỚNG MODAL (704x434, 3x2 GRID + LIVE RIGHT INSPECTOR!)
	bagModalOverlay = Instance.new("Frame"); bagModalOverlay.Name = "UnitBagModalOverlay"; bagModalOverlay.Size = UDim2.fromScale(1, 1)
	bagModalOverlay.BackgroundColor3 = Color3.fromRGB(5, 9, 16); bagModalOverlay.BackgroundTransparency = 0.44; bagModalOverlay.Visible = false; bagModalOverlay.Active = true; bagModalOverlay.ZIndex = 35; bagModalOverlay.Parent = arenaRoot

	local bagPanel = Instance.new("Frame"); bagPanel.Name = "UnitBagGlassModal"; bagPanel.AnchorPoint = Vector2.new(0.5, 0.5); bagPanel.Position = UDim2.new(0.5, 0, 0.495, 0); bagPanel.Size = UDim2.fromOffset(704, 434)
	bagPanel.ClipsDescendants = true; bagPanel.ZIndex = 36; bagPanel.Parent = bagModalOverlay
	applyCyberGlassChrome(bagPanel, {
		AccentColor = THEME.BorderCyan,
		BorderTop = Color3.fromRGB(128, 232, 255),
		BorderMid = Color3.fromRGB(66, 90, 116),
		BorderBot = Color3.fromRGB(116, 226, 255),
		StrokeThickness = 1.6,
		StrokeTransparency = 0.08,
		BgTop = Color3.fromRGB(16, 26, 40),
		BgMid = Color3.fromRGB(10, 17, 28),
		BgBot = Color3.fromRGB(8, 13, 22),
		BgTransparency = 0.16,
		CornerRadius = UDim.new(0, 10),
		PatternTransparency = 0.92,
		SheenTransparency = 0.28,
		ZBase = 36,
	})
	BAG.ModalScale = Instance.new("UIScale"); BAG.ModalScale.Scale = 1; BAG.ModalScale.Parent = bagPanel

	-- Crisp Luminous Cyan L-Brackets at Top-Left & Bottom-Right Corners
	for _, cSpec in ipairs({
		{ ax = 0, ay = 0, px = UDim2.fromOffset(2, 2) },
		{ ax = 1, ay = 1, px = UDim2.new(1, -2, 1, -2) },
	}) do
		local hL = Instance.new("Frame"); hL.AnchorPoint = Vector2.new(cSpec.ax, cSpec.ay); hL.Position = cSpec.px; hL.Size = UDim2.fromOffset(16, 2); hL.BackgroundColor3 = Color3.fromRGB(88, 232, 255); hL.BorderSizePixel = 0; hL.ZIndex = 44; hL.Parent = bagPanel
		local vL = Instance.new("Frame"); vL.AnchorPoint = Vector2.new(cSpec.ax, cSpec.ay); vL.Position = cSpec.px; vL.Size = UDim2.fromOffset(2, 16); vL.BackgroundColor3 = Color3.fromRGB(88, 232, 255); vL.BorderSizePixel = 0; vL.ZIndex = 44; vL.Parent = bagPanel
	end

	-- HEADER BAR (Height = 46): Recessed slate gradient + Cyan Diamond + Signature M Emblem + RichText Title + Crimson Close [✕]
	local bh = Instance.new("Frame"); bh.Name = "BagHeaderBar"; bh.Size = UDim2.new(1, 0, 0, 46); bh.BackgroundColor3 = Color3.new(1, 1, 1); bh.BackgroundTransparency = 0.34; bh.BorderSizePixel = 0; bh.ZIndex = 38; bh.Parent = bagPanel
	addGrad(bh, Color3.fromRGB(28, 42, 62), Color3.fromRGB(16, 26, 40), 90)
	local bhDiv = Instance.new("Frame"); bhDiv.Position = UDim2.fromOffset(0, 45); bhDiv.Size = UDim2.new(1, 0, 0, 1); bhDiv.BackgroundColor3 = Color3.fromRGB(102, 198, 236); bhDiv.BackgroundTransparency = 0.42; bhDiv.BorderSizePixel = 0; bhDiv.ZIndex = 40; bhDiv.Parent = bagPanel

	-- Glowing Cyan Diamond-in-Diamond Emblem (X = 16)
	local diaBox = Instance.new("Frame"); diaBox.Name = "HeaderCyanDiamond"; diaBox.Position = UDim2.fromOffset(16, 11); diaBox.Size = UDim2.fromOffset(24, 24); diaBox.BackgroundTransparency = 1; diaBox.ZIndex = 40; diaBox.Parent = bh
	local diaOuter = mkPartUI(diaBox, UDim2.fromOffset(15, 15), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(20, 56, 76), 45, 0.16, UDim.new(0, 2), 40)
	addStroke(diaOuter, Color3.fromRGB(96, 240, 255), 1.6, 0.02)
	mkPartUI(diaBox, UDim2.fromOffset(7, 7), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(168, 250, 255), 45, 0, UDim.new(0, 1), 41)

	-- Signature White M Brand Mark beside the cyan diamond (preserving game's signature M brand identity!)
	local bagBrandMClip = Instance.new("Frame"); bagBrandMClip.Name = "BagBrandMEmblem"; bagBrandMClip.Position = UDim2.fromOffset(44, 11); bagBrandMClip.Size = UDim2.fromOffset(28, 24); bagBrandMClip.BackgroundTransparency = 1; bagBrandMClip.ClipsDescendants = true; bagBrandMClip.ZIndex = 40; bagBrandMClip.Parent = bh
	local bagBrandM = Instance.new("ImageLabel"); bagBrandM.Image = CHROME_IDS.BrandM; bagBrandM.ScaleType = Enum.ScaleType.Fit; bagBrandM.BackgroundTransparency = 1; bagBrandM.Size = UDim2.fromOffset(122, 24); bagBrandM.Position = UDim2.fromOffset(-1, 0); bagBrandM.ZIndex = 41; bagBrandM.Parent = bagBrandMClip

	bagHeaderLbl = Instance.new("TextLabel"); bagHeaderLbl.Name = "BagHeaderTitle"; bagHeaderLbl.Position = UDim2.fromOffset(78, 0); bagHeaderLbl.Size = UDim2.new(1, -152, 1, 0)
	bagHeaderLbl.BackgroundTransparency = 1; bagHeaderLbl.RichText = true; bagHeaderLbl.FontFace = FONT_BLACK; bagHeaderLbl.TextSize = 18; bagHeaderLbl.TextXAlignment = Enum.TextXAlignment.Left
	bagHeaderLbl.TextColor3 = Color3.fromRGB(244, 249, 255); bagHeaderLbl.Text = '<font color="#F4F9FF">TÚI TƯỚNG</font>  <font color="#F4C860">[ 2 / 2 ]</font>'; bagHeaderLbl.ZIndex = 41; bagHeaderLbl.Parent = bh

	-- Sleek Dark Crimson-Obsidian Close Button (48 x 30) with Geometric Vector X
	local bClose = Instance.new("TextButton"); bClose.Name = "CloseUnitBagBtn"; bClose.AnchorPoint = Vector2.new(1, 0.5); bClose.Position = UDim2.new(1, -12, 0.5, 0); bClose.Size = UDim2.fromOffset(48, 30)
	bClose.BackgroundColor3 = Color3.fromRGB(46, 22, 30); bClose.BorderSizePixel = 0; bClose.Text = ""; bClose.AutoButtonColor = false; bClose.ZIndex = 42; bClose.Parent = bh
	addCorner(bClose, UDim.new(0, 6)); local bCloseStroke = addStroke(bClose, Color3.fromRGB(224, 108, 98), 1.4, 0.10)
	addGrad(bClose, Color3.fromRGB(64, 28, 38), Color3.fromRGB(36, 16, 24), 90)
	mkPartUI(bClose, UDim2.fromOffset(14, 2), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(246, 250, 255), 45, 0, UDim.new(1, 0), 43)
	mkPartUI(bClose, UDim2.fromOffset(14, 2), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(246, 250, 255), -45, 0, UDim.new(1, 0), 43)
	bClose.MouseEnter:Connect(function() bCloseStroke.Color = Color3.fromRGB(255, 146, 138); bCloseStroke.Transparency = 0; bClose.BackgroundColor3 = Color3.fromRGB(78, 30, 42) end)
	bClose.MouseLeave:Connect(function() bCloseStroke.Color = Color3.fromRGB(224, 108, 98); bCloseStroke.Transparency = 0.10; bClose.BackgroundColor3 = Color3.fromRGB(46, 22, 30) end)
	bClose.Activated:Connect(function() ProtoHUD.SetBagVisible(false) end)

	-- FILTER & SORT SUB-BAR (Y = 54, Height = 32, Padding Left/Right = 16)
	local fBar = Instance.new("Frame"); fBar.Name = "FilterSortSubBar"; fBar.Position = UDim2.fromOffset(16, 54); fBar.Size = UDim2.new(1, -32, 0, 32); fBar.BackgroundTransparency = 1; fBar.ZIndex = 39; fBar.Parent = bagPanel
	local fLeft = Instance.new("Frame"); fLeft.Size = UDim2.new(1, -120, 1, 0); fLeft.BackgroundTransparency = 1; fLeft.ZIndex = 39; fLeft.Parent = fBar
	local flL = Instance.new("UIListLayout"); flL.FillDirection = Enum.FillDirection.Horizontal; flL.VerticalAlignment = Enum.VerticalAlignment.Center; flL.Padding = UDim.new(0, 8); flL.SortOrder = Enum.SortOrder.LayoutOrder; flL.Parent = fLeft
	for fi, spec in ipairs({ { Key = "ALL", Label = "TẤT CẢ", W = 82 }, { Key = "Attack", Label = "TẤN CÔNG", W = 94 }, { Key = "Support", Label = "HỖ TRỢ", W = 82 }, { Key = "Deployed", Label = "ĐÃ ĐẶT", W = 82 } }) do
		local fb = Instance.new("TextButton"); fb.Name = "FilterTab_" .. spec.Key; fb.LayoutOrder = fi; fb.Size = UDim2.fromOffset(spec.W, 26)
		fb.BackgroundColor3 = Color3.new(1, 1, 1); fb.BackgroundTransparency = 0.24; fb.BorderSizePixel = 0; fb.ClipsDescendants = true
		fb.Text = ""; fb.AutoButtonColor = false; fb.ZIndex = 40; fb.Parent = fLeft
		addCorner(fb, UDim.new(0, 6))
		local fGrad = addGrad(fb, Color3.fromRGB(22, 33, 50), Color3.fromRGB(14, 22, 36), 90)
		local fst = addStroke(fb, Color3.fromRGB(68, 92, 122), 1.0, 0.28)
		local fLbl = Instance.new("TextLabel"); fLbl.Size = UDim2.fromScale(1, 1); fLbl.BackgroundTransparency = 1
		fLbl.FontFace = FONT_BOLD; fLbl.TextSize = 11; fLbl.TextColor3 = Color3.fromRGB(178, 198, 222); fLbl.Text = spec.Label; fLbl.ZIndex = 43; fLbl.Parent = fb
		local fUnder = mkPartUI(fb, UDim2.new(1, -12, 0, 2), UDim2.new(0.5, 0, 1, -1), Color3.fromRGB(116, 242, 255), 0, 0.02, UDim.new(1, 0), 42)
		fUnder.Visible = false
		BAG.FilterBtns[spec.Key] = { Btn = fb, Label = fLbl, Stroke = fst, Underline = fUnder, Grad = fGrad }
		fb.MouseEnter:Connect(function() if activeBagFilter ~= spec.Key then fLbl.TextColor3 = Color3.fromRGB(232, 244, 255); fst.Transparency = 0.08 end end)
		fb.MouseLeave:Connect(function() if activeBagFilter ~= spec.Key then fLbl.TextColor3 = Color3.fromRGB(178, 198, 222); fst.Transparency = 0.28 end end)
		fb.Activated:Connect(function() activeBagFilter = spec.Key; refreshBagGrid() end)
	end

	BAG.SortBtn = Instance.new("TextButton"); BAG.SortBtn.Name = "BagSortPill"; BAG.SortBtn.AnchorPoint = Vector2.new(1, 0.5); BAG.SortBtn.Position = UDim2.new(1, 0, 0.5, 0); BAG.SortBtn.Size = UDim2.fromOffset(108, 26)
	BAG.SortBtn.BackgroundColor3 = Color3.fromRGB(20, 30, 46); BAG.SortBtn.BackgroundTransparency = 0.14; BAG.SortBtn.BorderSizePixel = 0
	BAG.SortBtn.Text = ""; BAG.SortBtn.AutoButtonColor = false; BAG.SortBtn.ZIndex = 40; BAG.SortBtn.Parent = fBar
	addCorner(BAG.SortBtn, UDim.new(0, 6)); local sortSt = addStroke(BAG.SortBtn, Color3.fromRGB(78, 106, 134), 1.1, 0.24)
	local sLbl = Instance.new("TextLabel"); sLbl.Position = UDim2.fromOffset(12, 0); sLbl.Size = UDim2.new(1, -30, 1, 0); sLbl.BackgroundTransparency = 1
	sLbl.FontFace = FONT_BOLD; sLbl.TextSize = 11; sLbl.TextXAlignment = Enum.TextXAlignment.Left; sLbl.TextColor3 = Color3.fromRGB(232, 214, 168); sLbl.Text = "Độ hiếm"; sLbl.ZIndex = 42; sLbl.Parent = BAG.SortBtn
	BAG.SortLbl = sLbl
	-- Crisp geometric downward chevron (avoids Unicode tofu box!)
	mkPartUI(BAG.SortBtn, UDim2.fromOffset(6, 1.5), UDim2.new(1, -16, 0.5, 0), Color3.fromRGB(232, 214, 168), 45, 0.08, UDim.new(1, 0), 42)
	mkPartUI(BAG.SortBtn, UDim2.fromOffset(6, 1.5), UDim2.new(1, -12, 0.5, 0), Color3.fromRGB(232, 214, 168), -45, 0.08, UDim.new(1, 0), 42)
	BAG.SortBtn.MouseEnter:Connect(function() sortSt.Color = THEME.BorderGold; sortSt.Transparency = 0.08 end)
	BAG.SortBtn.MouseLeave:Connect(function() sortSt.Color = Color3.fromRGB(78, 106, 134); sortSt.Transparency = 0.24 end)
	BAG.SortBtn.Activated:Connect(function() activeBagSort = if activeBagSort == "Rarity" then "Level" else "Rarity"; refreshBagGrid() end)

	-- TWO-COLUMN SPLIT CONTENT AREA (Y = 94, Height = 304)
	-- LEFT COLUMN: 3-Column Unit Grid + Symmetrical Ghost Slots (446 x 304)
	bagScrollGrid = Instance.new("ScrollingFrame"); bagScrollGrid.Name = "BagUnitGrid"; bagScrollGrid.Position = UDim2.fromOffset(16, 94); bagScrollGrid.Size = UDim2.fromOffset(446, 304)
	bagScrollGrid.BackgroundTransparency = 1; bagScrollGrid.BorderSizePixel = 0; bagScrollGrid.ClipsDescendants = true; bagScrollGrid.ScrollBarThickness = 4; bagScrollGrid.ScrollBarImageColor3 = THEME.BorderCyan; bagScrollGrid.CanvasSize = UDim2.fromOffset(0, 314); bagScrollGrid.ZIndex = 38; bagScrollGrid.Parent = bagPanel
	local bGrid = Instance.new("UIGridLayout"); bGrid.CellSize = UDim2.fromOffset(138, 144); bGrid.CellPadding = UDim2.fromOffset(10, 10); bGrid.SortOrder = Enum.SortOrder.LayoutOrder; bGrid.Parent = bagScrollGrid
	local bPad = Instance.new("UIPadding"); bPad.PaddingTop = UDim.new(0, 2); bPad.PaddingLeft = UDim.new(0, 2); bPad.Parent = bagScrollGrid

	-- RIGHT COLUMN: Live Selected Unit Inspector (212 x 304, right-aligned at X = 1, -16)
	do
		local inspCard = Instance.new("Frame"); inspCard.Name = "BagUnitInspector"; inspCard.AnchorPoint = Vector2.new(1, 0); inspCard.Position = UDim2.new(1, -16, 0, 94); inspCard.Size = UDim2.fromOffset(212, 304)
		inspCard.ClipsDescendants = true; inspCard.ZIndex = 38; inspCard.Parent = bagPanel
		local iSt, iStGrad = applyCyberGlassChrome(inspCard, {
			AccentColor = Color3.fromRGB(242, 194, 78),
			BorderTop = Color3.fromRGB(255, 234, 148),
			BorderMid = Color3.fromRGB(132, 102, 46),
			BorderBot = Color3.fromRGB(242, 194, 78),
			StrokeThickness = 1.8,
			StrokeTransparency = 0.04,
			BgTop = Color3.fromRGB(20, 30, 48),
			BgMid = Color3.fromRGB(11, 18, 30),
			BgBot = Color3.fromRGB(8, 12, 22),
			BgTransparency = 0.06,
			CornerRadius = UDim.new(0, 10),
			PatternTransparency = 0.91,
			ZBase = 38,
		})
		BAG.InspectorCard = inspCard; BAG.InspectorStroke = iSt; BAG.InspectorStrokeGrad = iStGrad
		BAG.InspectorTopGlow = BAG.AddSoftTopBloom(inspCard, Color3.fromRGB(242, 194, 78), 0.52, 0.56, 39)

		local emp = Instance.new("TextLabel"); emp.Size = UDim2.new(1, -24, 1, 0); emp.Position = UDim2.fromOffset(12, 0)
		emp.BackgroundTransparency = 1; emp.FontFace = FONT_MEDIUM; emp.TextSize = 12; emp.TextWrapped = true
		emp.TextColor3 = Color3.fromRGB(148, 168, 192); emp.Text = "Chưa có Tướng phù hợp bộ lọc này"; emp.Visible = false; emp.ZIndex = 42; emp.Parent = inspCard
		BAG.EmptyLbl = emp

		local content = Instance.new("Frame"); content.Name = "InspectorContent"; content.Size = UDim2.fromScale(1, 1); content.BackgroundTransparency = 1; content.ZIndex = 40; content.Parent = inspCard
		BAG.Content = content

		-- Top Portrait Showcase (Height = 148)
		local pHost = Instance.new("Frame"); pHost.Name = "InspectorPortrait"; pHost.Position = UDim2.fromOffset(4, 4); pHost.Size = UDim2.new(1, -8, 0, 144)
		pHost.BackgroundTransparency = 1; pHost.ClipsDescendants = true; pHost.ZIndex = 40; pHost.Parent = content
		BAG.PortraitHost = pHost

		local inspVig = Instance.new("Frame"); inspVig.AnchorPoint = Vector2.new(0, 1); inspVig.Position = UDim2.new(0, 0, 0, 152); inspVig.Size = UDim2.new(1, 0, 0, 52)
		inspVig.BackgroundColor3 = Color3.fromRGB(10, 16, 28); inspVig.BorderSizePixel = 0; inspVig.ZIndex = 42; inspVig.Parent = content
		local ivGrad = Instance.new("UIGradient"); ivGrad.Rotation = 90
		ivGrad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 0.25), NumberSequenceKeypoint.new(1, 0) })
		ivGrad.Parent = inspVig

		-- Top-Right optional Saitama Immortal Tag / Deployed Recall Button
		local imm = Instance.new("TextLabel"); imm.AnchorPoint = Vector2.new(1, 0); imm.Position = UDim2.new(1, -8, 0, 8); imm.Size = UDim2.fromOffset(64, 18)
		imm.BackgroundColor3 = Color3.fromRGB(38, 26, 8); imm.BorderSizePixel = 0; imm.FontFace = FONT_BLACK; imm.TextSize = 9; imm.TextColor3 = Color3.fromRGB(255, 224, 118); imm.Text = "∞ BẤT TỬ"; imm.Visible = false; imm.ZIndex = 44; imm.Parent = content
		addCorner(imm, UDim.new(1, 0)); addStroke(imm, Color3.fromRGB(244, 198, 78), 1.0, 0.08)
		BAG.ImmortalPill = imm

		local rec = Instance.new("TextButton"); rec.Name = "InspectorRecallBtn"; rec.AnchorPoint = Vector2.new(1, 0); rec.Position = UDim2.new(1, -8, 0, 8); rec.Size = UDim2.fromOffset(52, 19)
		rec.BackgroundColor3 = Color3.fromRGB(44, 20, 28); rec.BackgroundTransparency = 0.14; rec.BorderSizePixel = 0
		rec.FontFace = FONT_BOLD; rec.TextSize = 9; rec.TextColor3 = Color3.fromRGB(255, 192, 186); rec.Text = "Thu hồi"; rec.AutoButtonColor = false; rec.Visible = false; rec.ZIndex = 44; rec.Parent = content
		addCorner(rec, UDim.new(0, 5)); addStroke(rec, Color3.fromRGB(224, 98, 92), 1.0, 0.22)
		rec.Activated:Connect(function()
			if BAG.SelectedGuid and callbacks.OnRecallUnit then callbacks.OnRecallUnit(BAG.SelectedGuid) end
		end)
		BAG.RecallBtn = rec

		-- Identity Header (Y = 148)
		local nm = Instance.new("TextLabel"); nm.Position = UDim2.fromOffset(12, 146); nm.Size = UDim2.new(1, -62, 0, 22)
		nm.BackgroundTransparency = 1; nm.FontFace = FONT_BLACK; nm.TextSize = 18; nm.TextXAlignment = Enum.TextXAlignment.Left; nm.TextTruncate = Enum.TextTruncate.AtEnd
		nm.TextColor3 = Color3.fromRGB(246, 250, 255); nm.TextStrokeColor3 = Color3.fromRGB(6, 10, 18); nm.TextStrokeTransparency = 0.35; nm.Text = "LUFFY"; nm.ZIndex = 43; nm.Parent = content
		BAG.NameLbl = nm

		local rB = Instance.new("TextLabel"); rB.AnchorPoint = Vector2.new(1, 0); rB.Position = UDim2.new(1, -12, 0, 149); rB.Size = UDim2.fromOffset(34, 18)
		rB.BackgroundColor3 = Color3.new(1, 1, 1); rB.BorderSizePixel = 0; rB.FontFace = FONT_BLACK; rB.TextSize = 10; rB.TextColor3 = Color3.fromRGB(12, 15, 22); rB.Text = "SR"; rB.ZIndex = 43; rB.Parent = content
		addCorner(rB, UDim.new(0, 4))
		BAG.RarityBadge = rB
		BAG.RarityGrad = addGrad(rB, Color3.fromRGB(255, 220, 118), Color3.fromRGB(218, 166, 48), 90)

		-- Sub-Row (Y = 171): "LV.01" + Role Pill ("TẤN CÔNG" / "HỖ TRỢ")
		local lv = Instance.new("TextLabel"); lv.Position = UDim2.fromOffset(12, 171); lv.Size = UDim2.fromOffset(42, 16)
		lv.BackgroundTransparency = 1; lv.FontFace = FONT_BOLD; lv.TextSize = 11; lv.TextXAlignment = Enum.TextXAlignment.Left; lv.TextColor3 = Color3.fromRGB(184, 203, 224); lv.Text = "LV.01"; lv.ZIndex = 43; lv.Parent = content
		BAG.LvLbl = lv

		local role = Instance.new("TextLabel"); role.Position = UDim2.fromOffset(56, 171); role.Size = UDim2.fromOffset(66, 16)
		role.BackgroundColor3 = Color3.fromRGB(24, 34, 52); role.BorderSizePixel = 0; role.FontFace = FONT_BOLD; role.TextSize = 9; role.TextColor3 = Color3.fromRGB(220, 232, 248); role.Text = "TẤN CÔNG"; role.ZIndex = 43; role.Parent = content
		addCorner(role, UDim.new(0, 4)); addStroke(role, Color3.fromRGB(84, 104, 132), 1.0, 0.30)
		BAG.RolePill = role

		-- 3 Segmented Cyber LED Stat Bars (Y = 196, 6 discrete segments per row: MÁU / CÔNG / NỘ)
		table.clear(BAG.StatSegs.HP); table.clear(BAG.StatSegs.ATK); table.clear(BAG.StatSegs.NRG)
		for rIdx, spec in ipairs({
			{ Key = "HP", Label = "MÁU", Col = Color3.fromRGB(50, 238, 142) },
			{ Key = "ATK", Label = "CÔNG", Col = Color3.fromRGB(247, 185, 62) },
			{ Key = "NRG", Label = "NỘ", Col = Color3.fromRGB(56, 210, 255) },
		}) do
			local yOff = 196 + (rIdx - 1) * 18
			local lbl = Instance.new("TextLabel"); lbl.Position = UDim2.fromOffset(12, yOff); lbl.Size = UDim2.fromOffset(38, 14)
			lbl.BackgroundTransparency = 1; lbl.FontFace = FONT_BOLD; lbl.TextSize = 10; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.TextColor3 = Color3.fromRGB(154, 176, 200); lbl.Text = spec.Label; lbl.ZIndex = 43; lbl.Parent = content
			local segRow = Instance.new("Frame"); segRow.Position = UDim2.fromOffset(52, yOff + 4); segRow.Size = UDim2.fromOffset(148, 7); segRow.BackgroundTransparency = 1; segRow.ZIndex = 43; segRow.Parent = content
			local sLayout = Instance.new("UIListLayout"); sLayout.FillDirection = Enum.FillDirection.Horizontal; sLayout.VerticalAlignment = Enum.VerticalAlignment.Center; sLayout.Padding = UDim.new(0, 3); sLayout.SortOrder = Enum.SortOrder.LayoutOrder; sLayout.Parent = segRow
			local bucket = BAG.StatSegs[spec.Key]
			for si = 1, 6 do
				local seg = Instance.new("Frame"); seg.LayoutOrder = si; seg.Size = UDim2.fromOffset(21, 6); seg.BackgroundColor3 = spec.Col; seg.BorderSizePixel = 0; seg.ZIndex = 43; seg.Parent = segRow
				addCorner(seg, UDim.new(0, 2))
				bucket[si] = seg
			end
		end

		-- Bottom Hero Glowing Cyber-Cyan CTA Button ("ĐỔI VỊ TRÍ" / "ĐẶT RA SÂN")
		local cta = Instance.new("TextButton"); cta.Name = "InspectorActionBtn"; cta.AnchorPoint = Vector2.new(0.5, 1); cta.Position = UDim2.new(0.5, 0, 1, -10); cta.Size = UDim2.new(1, -20, 0, 38)
		cta.BackgroundColor3 = Color3.new(1, 1, 1); cta.BorderSizePixel = 0; cta.Text = ""; cta.AutoButtonColor = false; cta.ClipsDescendants = true; cta.ZIndex = 43; cta.Parent = content
		addCorner(cta, UDim.new(0, 8))
		local cSt = addStroke(cta, Color3.fromRGB(102, 238, 255), 1.8, 0.04)
		addGrad(cta, Color3.fromRGB(28, 140, 164), Color3.fromRGB(14, 78, 100), 90)
		local inspCtaScale = Instance.new("UIScale"); inspCtaScale.Scale = 1; inspCtaScale.Parent = cta

		-- Crisp top specular highlight + subtle cyan cyber side accent ticks (matches mockup 1:1!)
		mkPartUI(cta, UDim2.new(1, -16, 0, 1), UDim2.new(0.5, 0, 0, 1), Color3.fromRGB(224, 252, 255), 0, 0.18, nil, 45)
		mkPartUI(cta, UDim2.fromOffset(2, 14), UDim2.new(0, 5, 0.5, 0), Color3.fromRGB(132, 246, 255), 0, 0.24, UDim.new(1, 0), 45)
		mkPartUI(cta, UDim2.fromOffset(2, 14), UDim2.new(1, -5, 0.5, 0), Color3.fromRGB(132, 246, 255), 0, 0.24, UDim.new(1, 0), 45)

		local cLbl = Instance.new("TextLabel"); cLbl.Size = UDim2.fromScale(1, 1); cLbl.BackgroundTransparency = 1
		cLbl.FontFace = FONT_BLACK; cLbl.TextSize = 15; cLbl.TextColor3 = Color3.fromRGB(246, 252, 255)
		cLbl.TextStrokeColor3 = Color3.fromRGB(6, 28, 38); cLbl.TextStrokeTransparency = 0.36; cLbl.Text = "ĐỔI VỊ TRÍ"; cLbl.ZIndex = 46; cLbl.Parent = cta

		BAG.CtaBtn = cta; BAG.CtaLbl = cLbl; BAG.CtaStroke = cSt

		local inspCtaInfo = TweenInfo.new(0.14, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
		cta.MouseEnter:Connect(function()
			TweenService:Create(inspCtaScale, inspCtaInfo, { Scale = 1.03 }):Play()
			cSt.Thickness = 2.1; cSt.Transparency = 0
		end)
		cta.MouseLeave:Connect(function()
			TweenService:Create(inspCtaScale, inspCtaInfo, { Scale = 1.0 }):Play()
			cSt.Thickness = 1.6; cSt.Transparency = 0.04
		end)
		cta.Activated:Connect(function()
			if not BAG.SelectedGuid then return end
			for _, entry in ipairs(cachedBagUnits) do
				if entry.GUID == BAG.SelectedGuid then
					BAG.LaunchPlacement(entry)
					return
				end
			end
		end)
	end

	-- FOOTER HINT BAR (Y = 1, -28, Height = 28)
	local footer = Instance.new("Frame"); footer.Name = "BagFooterHint"; footer.AnchorPoint = Vector2.new(0, 1); footer.Position = UDim2.new(0, 16, 1, -4); footer.Size = UDim2.new(1, -32, 0, 26); footer.BackgroundTransparency = 1; footer.ZIndex = 40; footer.Parent = bagPanel
	local fIcon = Instance.new("TextLabel"); fIcon.Position = UDim2.fromOffset(0, 5); fIcon.Size = UDim2.fromOffset(15, 15); fIcon.BackgroundTransparency = 1; fIcon.FontFace = FONT_BOLD; fIcon.TextSize = 11; fIcon.TextColor3 = Color3.fromRGB(143, 166, 192); fIcon.Text = "i"; fIcon.ZIndex = 41; fIcon.Parent = footer
	addCorner(fIcon, UDim.new(1, 0)); addStroke(fIcon, Color3.fromRGB(143, 166, 192), 1.0, 0.30)
	local fTxt = Instance.new("TextLabel"); fTxt.Position = UDim2.fromOffset(22, 0); fTxt.Size = UDim2.new(1, -22, 1, 0); fTxt.BackgroundTransparency = 1; fTxt.FontFace = FONT_MEDIUM; fTxt.TextSize = 11; fTxt.TextXAlignment = Enum.TextXAlignment.Left; fTxt.TextColor3 = Color3.fromRGB(143, 166, 192); fTxt.Text = "Chọn tướng → Nhấn ô Xanh trên sân để đặt quân"; fTxt.ZIndex = 41; fTxt.Parent = footer

	-- QTE, Banner, Combo, Ulti Cut-In, Guide, Buff & Summary overlays
	qteFrame = Instance.new("Frame"); qteFrame.AnchorPoint = Vector2.new(0.5, 0); qteFrame.Position = UDim2.new(0.5, 0, 0, 114); qteFrame.Size = UDim2.fromOffset(320, 86); qteFrame.BackgroundColor3 = THEME.Surface; qteFrame.BackgroundTransparency = 0.12; qteFrame.BorderSizePixel = 0; qteFrame.Visible = false; qteFrame.ZIndex = 24; qteFrame.Parent = arenaRoot; addCorner(qteFrame, THEME.RadiusPanel); addStroke(qteFrame, THEME.Gold, 1.8); attachScale(qteFrame)
	qteTitleLbl = Instance.new("TextLabel"); qteTitleLbl.Position = UDim2.fromOffset(10, 6); qteTitleLbl.Size = UDim2.new(1, -20, 0, 20); qteTitleLbl.BackgroundTransparency = 1; qteTitleLbl.FontFace = FONT_BLACK; qteTitleLbl.TextSize = 13; qteTitleLbl.TextColor3 = THEME.Gold; qteTitleLbl.Parent = qteFrame
	qteKeysContainer = Instance.new("Frame"); qteKeysContainer.Position = UDim2.fromOffset(10, 30); qteKeysContainer.Size = UDim2.new(1, -20, 0, 48); qteKeysContainer.BackgroundTransparency = 1; qteKeysContainer.Parent = qteFrame
	local ql = Instance.new("UIListLayout"); ql.FillDirection = Enum.FillDirection.Horizontal; ql.HorizontalAlignment = Enum.HorizontalAlignment.Center; ql.VerticalAlignment = Enum.VerticalAlignment.Center; ql.Padding = UDim.new(0, 12); ql.Parent = qteKeysContainer
	local qTr = Instance.new("Frame"); qTr.AnchorPoint = Vector2.new(0.5, 1); qTr.Position = UDim2.new(0.5, 0, 1, -6); qTr.Size = UDim2.new(1, -24, 0, 7); qTr.BackgroundColor3 = Color3.fromRGB(28, 34, 46); qTr.BorderSizePixel = 0; qTr.Parent = qteFrame
	qteTimerFill = Instance.new("Frame"); qteTimerFill.Size = UDim2.fromScale(1, 1); qteTimerFill.BackgroundColor3 = THEME.Gold; qteTimerFill.BorderSizePixel = 0; qteTimerFill.Parent = qTr

	bannerFrame = Instance.new("Frame"); bannerFrame.AnchorPoint = Vector2.new(0.5, 1); bannerFrame.Position = UDim2.new(0.5, 0, 1, -118); bannerFrame.Size = UDim2.fromOffset(480, 28); bannerFrame.BackgroundColor3 = THEME.Surface; bannerFrame.BackgroundTransparency = 0.14; bannerFrame.BorderSizePixel = 0; bannerFrame.Visible = false; bannerFrame.ZIndex = 18; bannerFrame.Parent = arenaRoot; addCorner(bannerFrame, THEME.RadiusSmall); bannerStroke = addStroke(bannerFrame, THEME.BorderGold, 1.3); attachScale(bannerFrame)
	bannerLbl = Instance.new("TextLabel"); bannerLbl.Size = UDim2.new(1, -16, 1, 0); bannerLbl.Position = UDim2.fromOffset(8, 0); bannerLbl.BackgroundTransparency = 1; bannerLbl.FontFace = FONT_BOLD; bannerLbl.TextSize = 12; bannerLbl.TextColor3 = THEME.Text; bannerLbl.TextTruncate = Enum.TextTruncate.AtEnd; bannerLbl.Parent = bannerFrame

	comboWrapper = Instance.new("Frame"); comboWrapper.AnchorPoint = Vector2.new(1, 0.5); comboWrapper.Position = UDim2.new(1, -14, 0.44, 0); comboWrapper.Size = UDim2.fromOffset(154, 70); comboWrapper.BackgroundTransparency = 1; comboWrapper.Visible = false; comboWrapper.Parent = arenaRoot; attachScale(comboWrapper)
	local ccCard = Instance.new("Frame"); ccCard.Size = UDim2.fromScale(1, 1); ccCard.ClipsDescendants = true; ccCard.ZIndex = 20; ccCard.Parent = comboWrapper; comboStroke = applyCyberGlassChrome(ccCard, { AccentColor = THEME.BorderGold, StrokeThickness = 1.6, CornerRadius = THEME.RadiusPanel, PatternTransparency = 0.91, ZBase = 20 }); comboPunchScale = Instance.new("UIScale"); comboPunchScale.Parent = ccCard
	comboHitsLbl = Instance.new("TextLabel"); comboHitsLbl.Position = UDim2.fromOffset(8, 4); comboHitsLbl.Size = UDim2.new(1, -16, 0, 28); comboHitsLbl.BackgroundTransparency = 1; comboHitsLbl.FontFace = FONT_BLACK; comboHitsLbl.TextSize = 22; comboHitsLbl.TextColor3 = THEME.Text; comboHitsLbl.ZIndex = 23; comboHitsLbl.Parent = ccCard
	comboTierLbl = Instance.new("TextLabel"); comboTierLbl.Position = UDim2.fromOffset(8, 32); comboTierLbl.Size = UDim2.new(1, -16, 0, 15); comboTierLbl.BackgroundTransparency = 1; comboTierLbl.FontFace = FONT_BOLD; comboTierLbl.TextSize = 11; comboTierLbl.TextColor3 = THEME.Gold; comboTierLbl.ZIndex = 23; comboTierLbl.Parent = ccCard
	comboBonusLbl = Instance.new("TextLabel"); comboBonusLbl.Position = UDim2.fromOffset(8, 48); comboBonusLbl.Size = UDim2.new(1, -16, 0, 14); comboBonusLbl.BackgroundTransparency = 1; comboBonusLbl.FontFace = FONT_MEDIUM; comboBonusLbl.TextSize = 9; comboBonusLbl.TextColor3 = THEME.TextMuted; comboBonusLbl.ZIndex = 23; comboBonusLbl.Parent = ccCard

	cutInBanner = Instance.new("Frame"); cutInBanner.Position = UDim2.new(0, -340, 0, 62); cutInBanner.Size = UDim2.fromOffset(300, 34); cutInBanner.BackgroundColor3 = THEME.Surface; cutInBanner.BackgroundTransparency = 0.08; cutInBanner.BorderSizePixel = 0; cutInBanner.Visible = false; cutInBanner.Parent = arenaRoot; addCorner(cutInBanner, THEME.RadiusSmall); cutInStroke = addStroke(cutInBanner, THEME.Cyan, 1.6); attachScale(cutInBanner)
	cutInAccentBar = Instance.new("Frame"); cutInAccentBar.Size = UDim2.new(0, 6, 1, 0); cutInAccentBar.BackgroundColor3 = THEME.Cyan; cutInAccentBar.BorderSizePixel = 0; cutInAccentBar.Parent = cutInBanner
	cutInTitleLbl = Instance.new("TextLabel"); cutInTitleLbl.Position = UDim2.fromOffset(14, 0); cutInTitleLbl.Size = UDim2.new(1, -20, 1, 0); cutInTitleLbl.BackgroundTransparency = 1; cutInTitleLbl.FontFace = FONT_BLACK; cutInTitleLbl.TextSize = 13; cutInTitleLbl.TextXAlignment = Enum.TextXAlignment.Left; cutInTitleLbl.TextColor3 = THEME.Text; cutInTitleLbl.Parent = cutInBanner

	guideModalOverlay = Instance.new("Frame"); guideModalOverlay.Size = UDim2.fromScale(1, 1); guideModalOverlay.BackgroundColor3 = Color3.fromRGB(6, 8, 14); guideModalOverlay.BackgroundTransparency = 0.35; guideModalOverlay.Visible = false; guideModalOverlay.Active = true; guideModalOverlay.ZIndex = 36; guideModalOverlay.Parent = arenaRoot
	local gPanel = Instance.new("Frame"); gPanel.AnchorPoint = Vector2.new(0.5, 0.5); gPanel.Position = UDim2.fromScale(0.5, 0.5); gPanel.Size = UDim2.fromOffset(640, 380); gPanel.BackgroundColor3 = THEME.Surface; gPanel.BackgroundTransparency = 0.06; gPanel.BorderSizePixel = 0; gPanel.Parent = guideModalOverlay; addCorner(gPanel, THEME.RadiusPanel); addStroke(gPanel, THEME.BorderGold, 1.5); attachScale(gPanel)
	local gTitle = Instance.new("TextLabel"); gTitle.Position = UDim2.fromOffset(16, 12); gTitle.Size = UDim2.new(1, -60, 0, 24); gTitle.BackgroundTransparency = 1; gTitle.FontFace = FONT_BLACK; gTitle.TextSize = 15; gTitle.TextXAlignment = Enum.TextXAlignment.Left; gTitle.TextColor3 = THEME.BorderGold; gTitle.Text = "CẨM NANG CHIẾN ĐẤU — TẦNG 1: NGÔI LÀNG BỎ HOANG"; gTitle.Parent = gPanel
	local gClose = Instance.new("TextButton"); gClose.AnchorPoint = Vector2.new(1, 0); gClose.Position = UDim2.new(1, -12, 0, 10); gClose.Size = UDim2.fromOffset(28, 26); gClose.BackgroundColor3 = THEME.SurfaceElevated; gClose.BorderSizePixel = 0; gClose.FontFace = FONT_BOLD; gClose.TextSize = 13; gClose.TextColor3 = THEME.Text; gClose.Text = "X"; gClose.Parent = gPanel; addCorner(gClose, THEME.RadiusSmall); gClose.Activated:Connect(function() ProtoHUD.SetGuideVisible(false) end)
	local tabBar = Instance.new("Frame"); tabBar.Position = UDim2.fromOffset(16, 44); tabBar.Size = UDim2.new(1, -32, 0, 28); tabBar.BackgroundTransparency = 1; tabBar.Parent = gPanel
	local tbl = Instance.new("UIListLayout"); tbl.FillDirection = Enum.FillDirection.Horizontal; tbl.Padding = UDim.new(0, 8); tbl.Parent = tabBar
	for ti, tName in ipairs({ "1. Cơ Bản & Túi Tướng", "2. Giải Trạng Thái (Lửa/Băng/Hồi)", "3. Tầng 2–3" }) do
		local tb = Instance.new("TextButton"); tb.LayoutOrder = ti; tb.Size = UDim2.fromOffset(196, 26); tb.BackgroundColor3 = THEME.SurfaceElevated; tb.BorderSizePixel = 0; tb.FontFace = FONT_BOLD; tb.TextSize = 11; tb.TextColor3 = THEME.TextMuted; tb.Text = tName; tb.Parent = tabBar; addCorner(tb, THEME.RadiusSmall); local ts = addStroke(tb, THEME.Border, 1.0)
		table.insert(guideTabButtons, { Btn = tb, Stroke = ts }); tb.Activated:Connect(function() ProtoHUD.SetGuideTab(ti) end)
	end
	local gBody = Instance.new("Frame"); gBody.Position = UDim2.fromOffset(16, 80); gBody.Size = UDim2.new(1, -32, 1, -94); gBody.BackgroundTransparency = 1; gBody.Parent = gPanel
	local function mkPage(): Frame local p = Instance.new("Frame"); p.Size = UDim2.fromScale(1, 1); p.BackgroundTransparency = 1; p.Visible = false; p.Parent = gBody; local l = Instance.new("UIListLayout"); l.Padding = UDim.new(0, 7); l.Parent = p; table.insert(guideTabPages, p); return p end
	local function addRow(pg: Frame, ord: number, bTxt: string, col: Color3, title: string, body: string)
		local r = Instance.new("Frame"); r.LayoutOrder = ord; r.Size = UDim2.new(1, 0, 0, 52); r.BackgroundColor3 = THEME.SurfaceElevated; r.BorderSizePixel = 0; r.Parent = pg; addCorner(r, THEME.RadiusSmall)
		local b = Instance.new("TextLabel"); b.Position = UDim2.fromOffset(8, 8); b.Size = UDim2.fromOffset(68, 36); b.BackgroundColor3 = col; b.BorderSizePixel = 0; b.FontFace = FONT_BLACK; b.TextSize = 10; b.TextColor3 = Color3.fromRGB(12, 16, 24); b.Text = bTxt; b.Parent = r; addCorner(b, UDim.new(0, 5))
		local t = Instance.new("TextLabel"); t.Position = UDim2.fromOffset(86, 5); t.Size = UDim2.new(1, -94, 0, 17); t.BackgroundTransparency = 1; t.FontFace = FONT_BOLD; t.TextSize = 12; t.TextXAlignment = Enum.TextXAlignment.Left; t.TextColor3 = THEME.Text; t.Text = title; t.Parent = r
		local d = Instance.new("TextLabel"); d.Position = UDim2.fromOffset(86, 23); d.Size = UDim2.new(1, -94, 0, 26); d.BackgroundTransparency = 1; d.FontFace = FONT_MEDIUM; d.TextSize = 10; d.TextXAlignment = Enum.TextXAlignment.Left; d.TextWrapped = true; d.TextColor3 = THEME.TextMuted; d.Text = body; d.Parent = r
	end
	local p1 = mkPage()
	addRow(p1, 1, "TÚI TƯỚNG", THEME.Gold, "Chọn & Đặt Tướng Tự Do (Tối đa 2 Tướng)", "Bấm [TÚI TƯỚNG] ở góc dưới phải -> bấm [BẤM ĐỂ ĐẶT] -> Click ô Xanh (Cột 1–3) để đặt hoặc đổi Tướng!")
	addRow(p1, 2, "TETHER", THEME.Cyan, "Kéo Dây Energy & Cờ Mục Tiêu", "Giữ chuột trái kéo giữa 2 Tướng để truyền 100 Energy xả Ulti! Chuột phải vào địch để dồn hỏa lực.")
	addRow(p1, 3, "BOSS Đ5", Color3.fromRGB(255, 76, 76), "Đợt 5 — Vua Đạo Tặc: [SPACE] & [Q/E/R]", "Bấm [SPACE] nhảy qua Vòng Sóng Đỏ nhận +25% Tốc Đánh! Bấm [Q -> E -> R] phá Chiêu Cuối Boss.")
	local p2 = mkPage()
	addRow(p2, 1, "LỬA", Color3.fromRGB(255, 118, 36), "LỬA — Đốt Địch 3x3 | Giải Băng Team!", "Ném lên địch gây 320 DMG + Cháy 4s. Ném lên Tướng bị đóng băng để GIẢI BĂNG +15% ATK!")
	addRow(p2, 2, "BĂNG", Color3.fromRGB(88, 214, 255), "BĂNG — Đóng Băng Địch | Dập Cháy Team!", "Ném lên địch đóng băng 2.5s (+25% DMG). Ném lên Tướng đang cháy để DẬP CHÁY +Khiên 15% HP!")
	addRow(p2, 3, "HỒI MÁU", Color3.fromRGB(72, 238, 124), "HỒI MÁU — Hồi HP/Energy | Giải Choáng!", "Hồi +22% HP, +35 Energy, +20% ATK (5s) và lập tức GIẢI CHOÁNG từ Pháp Sư Sét!")
	local p3 = mkPage()
	addRow(p3, 1, "TẦNG 2–3", THEME.Purple, "Mở Khóa Ở Tầng 2–3", "Cuộn Ấn Lôi, Cầu Trọng Lực và hệ thống 4 Phản Ứng Nguyên Tố sẽ mở khóa từ Tầng 2–3!")
	ProtoHUD.SetGuideTab(1)

	buffModalOverlay = Instance.new("Frame"); buffModalOverlay.Name = "TarotBuffModalOverlay"; buffModalOverlay.Size = UDim2.fromScale(1, 1); buffModalOverlay.BackgroundColor3 = Color3.fromRGB(5, 8, 16); buffModalOverlay.BackgroundTransparency = 0.22; buffModalOverlay.Visible = false; buffModalOverlay.Active = true; buffModalOverlay.ZIndex = 30; buffModalOverlay.Parent = arenaRoot
	local bPanel = Instance.new("Frame"); bPanel.Name = "TarotBuffPanel"; bPanel.AnchorPoint = Vector2.new(0.5, 0.5); bPanel.Position = UDim2.new(0.5, 0, 0.5, 0); bPanel.Size = UDim2.fromOffset(804, 438)
	bPanel.BackgroundTransparency = 1; bPanel.BorderSizePixel = 0; bPanel.ZIndex = 31; bPanel.Parent = buffModalOverlay
	buffModalPanelScale = Instance.new("UIScale"); buffModalPanelScale.Scale = 1; buffModalPanelScale.Parent = bPanel

	-- Floating Gold Crest Header
	local crestHdr = Instance.new("Frame"); crestHdr.Name = "TarotCrestHeader"; crestHdr.AnchorPoint = Vector2.new(0.5, 0); crestHdr.Position = UDim2.new(0.5, 0, 0, 2); crestHdr.Size = UDim2.new(1, 0, 0, 62); crestHdr.BackgroundTransparency = 1; crestHdr.ZIndex = 31; crestHdr.Parent = bPanel
	mkPartUI(crestHdr, UDim2.fromOffset(118, 1), UDim2.new(0.5, -310, 0, 19), Color3.fromRGB(235, 188, 62), 0, 0.35, nil, 31)
	mkPartUI(crestHdr, UDim2.fromOffset(118, 1), UDim2.new(0.5, 310, 0, 19), Color3.fromRGB(235, 188, 62), 0, 0.35, nil, 31)
	mkPartUI(crestHdr, UDim2.fromOffset(7, 7), UDim2.new(0.5, -248, 0, 19), Color3.fromRGB(255, 214, 88), 45, 0, UDim.new(0, 1), 32)
	mkPartUI(crestHdr, UDim2.fromOffset(7, 7), UDim2.new(0.5, 248, 0, 19), Color3.fromRGB(255, 214, 88), 45, 0, UDim.new(0, 1), 32)
	local bTitle = Instance.new("TextLabel"); bTitle.Position = UDim2.fromOffset(0, 2); bTitle.Size = UDim2.new(1, 0, 0, 34); bTitle.BackgroundTransparency = 1; bTitle.FontFace = FONT_BLACK; bTitle.TextSize = 23; bTitle.TextColor3 = Color3.fromRGB(255, 214, 88); bTitle.TextStrokeTransparency = 0.30; bTitle.Text = "CHỌN 1 THẺ CƯỜNG HÓA CHIẾN THUẬT"; bTitle.ZIndex = 32; bTitle.Parent = crestHdr
	local bSub = Instance.new("TextLabel"); bSub.Position = UDim2.fromOffset(0, 38); bSub.Size = UDim2.new(1, 0, 0, 20); bSub.BackgroundTransparency = 1; bSub.FontFace = FONT_MEDIUM; bSub.TextSize = 13; bSub.TextColor3 = Color3.fromRGB(203, 213, 225); bSub.Text = "Hiệu lực cộng dồn vĩnh viễn suốt Tầng"; bSub.ZIndex = 32; bSub.Parent = crestHdr

	buffCardsContainer = Instance.new("Frame"); buffCardsContainer.Position = UDim2.fromOffset(0, 72); buffCardsContainer.Size = UDim2.new(1, 0, 0, 364); buffCardsContainer.BackgroundTransparency = 1; buffCardsContainer.ZIndex = 31; buffCardsContainer.Parent = bPanel
	local bcl = Instance.new("UIListLayout"); bcl.FillDirection = Enum.FillDirection.Horizontal; bcl.HorizontalAlignment = Enum.HorizontalAlignment.Center; bcl.VerticalAlignment = Enum.VerticalAlignment.Center; bcl.Padding = UDim.new(0, 18); bcl.SortOrder = Enum.SortOrder.LayoutOrder; bcl.Parent = buffCardsContainer

	summaryOverlay = Instance.new("Frame"); summaryOverlay.Size = UDim2.fromScale(1, 1); summaryOverlay.BackgroundColor3 = Color3.fromRGB(8, 10, 16); summaryOverlay.BackgroundTransparency = 0.35; summaryOverlay.Visible = false; summaryOverlay.Active = true; summaryOverlay.ZIndex = 32; summaryOverlay.Parent = arenaRoot
	summaryCard = Instance.new("Frame"); summaryCard.AnchorPoint = Vector2.new(0.5, 0.5); summaryCard.Position = UDim2.fromScale(0.5, 0.5); summaryCard.Size = UDim2.fromOffset(460, 286); summaryCard.BackgroundColor3 = THEME.Surface; summaryCard.BackgroundTransparency = 0.08; summaryCard.BorderSizePixel = 0; summaryCard.Parent = summaryOverlay; addCorner(summaryCard, THEME.RadiusPanel); addStroke(summaryCard, THEME.BorderGold, 1.5); attachScale(summaryCard)
	summaryTitle = Instance.new("TextLabel"); summaryTitle.Position = UDim2.fromOffset(16, 18); summaryTitle.Size = UDim2.new(1, -32, 0, 34); summaryTitle.BackgroundTransparency = 1; summaryTitle.FontFace = FONT_BLACK; summaryTitle.TextSize = 22; summaryTitle.TextColor3 = THEME.Primary; summaryTitle.Parent = summaryCard
	summaryStats = Instance.new("TextLabel"); summaryStats.Position = UDim2.fromOffset(24, 62); summaryStats.Size = UDim2.new(1, -48, 0, 118); summaryStats.BackgroundColor3 = THEME.SurfaceElevated; summaryStats.BorderSizePixel = 0; summaryStats.FontFace = FONT_MEDIUM; summaryStats.TextSize = 13; summaryStats.TextWrapped = true; summaryStats.TextColor3 = THEME.Text; summaryStats.Parent = summaryCard; addCorner(summaryStats, THEME.RadiusSmall)
	btnNextFloor = Instance.new("TextButton"); btnNextFloor.Name = "NextFloor2Btn"; btnNextFloor.Position = UDim2.new(0, 24, 1, -112); btnNextFloor.Size = UDim2.new(1, -48, 0, 44); btnNextFloor.BackgroundColor3 = Color3.fromRGB(238, 178, 38); btnNextFloor.BorderSizePixel = 0; btnNextFloor.FontFace = FONT_BLACK; btnNextFloor.TextSize = 15; btnNextFloor.TextColor3 = Color3.fromRGB(16, 18, 26); btnNextFloor.Text = "▶ TIẾP TẦNG 2: BẢO VỆ LÀNG"; btnNextFloor.Visible = false; btnNextFloor.AutoButtonColor = false; btnNextFloor.Parent = summaryCard
	addCorner(btnNextFloor, UDim.new(0, 8)); addStroke(btnNextFloor, Color3.fromRGB(255, 242, 168), 2.0, 0.05); addGrad(btnNextFloor, Color3.fromRGB(255, 224, 92), Color3.fromRGB(218, 152, 28))
	btnNextFloor.Activated:Connect(function()
		summaryOverlay.Visible = false
		local targetNext = if latestFloorNum == 1 then 2 elseif latestFloorNum == 2 then 3 else 1
		if callbacks.OnEnterFloor then callbacks.OnEnterFloor(targetNext) end
	end)
	local btnRep = Instance.new("TextButton"); btnRep.Position = UDim2.new(0, 24, 1, -58); btnRep.Size = UDim2.fromOffset(198, 42); btnRep.BackgroundColor3 = THEME.Primary; btnRep.BorderSizePixel = 0; btnRep.FontFace = FONT_BOLD; btnRep.TextSize = 14; btnRep.TextColor3 = Color3.new(1, 1, 1); btnRep.Text = "CHƠI LẠI (5 ĐỢT)"; btnRep.Parent = summaryCard; addCorner(btnRep, THEME.RadiusSmall); btnRep.Activated:Connect(function() callbacks.OnReset() end)
	local btnLob = Instance.new("TextButton"); btnLob.AnchorPoint = Vector2.new(1, 0); btnLob.Position = UDim2.new(1, -24, 1, -58); btnLob.Size = UDim2.fromOffset(190, 42); btnLob.BackgroundColor3 = THEME.SurfaceElevated; btnLob.BorderSizePixel = 0; btnLob.FontFace = FONT_BOLD; btnLob.TextSize = 14; btnLob.TextColor3 = THEME.Text; btnLob.Text = "RỜI SẢNH"; btnLob.Parent = summaryCard; addCorner(btnLob, THEME.RadiusSmall); btnLob.Activated:Connect(function() callbacks.OnReturnLobby() end)

	-- =========================================================================
	-- SEASON 1 FLOOR SELECTOR MODAL (PARENTED TO rootLayer AT ZIndex=60 — WORKS IN LOBBY & ARENA!)
	-- =========================================================================
	table.clear(floorSelectorBadges)
	floorSelectorOverlay = Instance.new("Frame"); floorSelectorOverlay.Name = "Season1FloorSelectorOverlay"; floorSelectorOverlay.Size = UDim2.fromScale(1, 1)
	floorSelectorOverlay.BackgroundColor3 = Color3.fromRGB(5, 8, 15); floorSelectorOverlay.BackgroundTransparency = 0.28; floorSelectorOverlay.Visible = false; floorSelectorOverlay.Active = true; floorSelectorOverlay.ZIndex = 60; floorSelectorOverlay.Parent = rootLayer

	local fsPanel = Instance.new("Frame"); fsPanel.Name = "FloorSelectorModal"; fsPanel.AnchorPoint = Vector2.new(0.5, 0.5); fsPanel.Position = UDim2.new(0.5, 0, 0.52, 0); fsPanel.Size = UDim2.fromOffset(828, 462)
	fsPanel.BackgroundColor3 = Color3.fromRGB(13, 19, 30); fsPanel.BackgroundTransparency = 0.06; fsPanel.BorderSizePixel = 0; fsPanel.ClipsDescendants = false; fsPanel.ZIndex = 61; fsPanel.Parent = floorSelectorOverlay
	addCorner(fsPanel, UDim.new(0, 14)); addStroke(fsPanel, THEME.BorderGold, 2.0, 0.12); addGrad(fsPanel, Color3.fromRGB(20, 28, 44), Color3.fromRGB(10, 14, 24)); attachScale(fsPanel)

	-- Breakout M Emblem + Slanted Gold Ribbon Header (exact match to M INVENTORY / M STORE)
	local fsRib = Instance.new("Frame"); fsRib.Name = "RibbonHeader"; fsRib.Position = UDim2.new(0, -10, 0, -26); fsRib.Size = UDim2.fromOffset(374, 62); fsRib.BackgroundTransparency = 1; fsRib.ZIndex = 65; fsRib.Parent = fsPanel
	local fsBanner = Instance.new("ImageLabel"); fsBanner.Name = "RibbonBanner"; fsBanner.Image = "rbxassetid://122807837992689"; fsBanner.ScaleType = Enum.ScaleType.Fit; fsBanner.BackgroundTransparency = 1; fsBanner.Size = UDim2.fromScale(1, 1); fsBanner.ZIndex = 66; fsBanner.Parent = fsRib
	addGrad(fsBanner, Color3.fromRGB(255, 220, 92), Color3.fromRGB(214, 152, 34), 12)
	local fsEmblem = Instance.new("ImageLabel"); fsEmblem.Name = "RibbonMEmblem"; fsEmblem.Image = "rbxassetid://97034973264891"; fsEmblem.ScaleType = Enum.ScaleType.Fit; fsEmblem.BackgroundTransparency = 1; fsEmblem.Size = UDim2.fromScale(1, 1); fsEmblem.ZIndex = 68; fsEmblem.Parent = fsRib
	local fsHdrTxt = Instance.new("TextLabel"); fsHdrTxt.Position = UDim2.fromScale(0.24, 0.21); fsHdrTxt.Size = UDim2.fromScale(0.71, 0.56); fsHdrTxt.BackgroundTransparency = 1; fsHdrTxt.Font = Enum.Font.BuilderSansExtraBold; fsHdrTxt.TextSize = 20; fsHdrTxt.TextScaled = true; fsHdrTxt.TextXAlignment = Enum.TextXAlignment.Left; fsHdrTxt.TextColor3 = Color3.new(1, 1, 1); fsHdrTxt.Text = "CHỌN TẦNG — SEASON 1"; fsHdrTxt.ZIndex = 69; fsHdrTxt.Parent = fsRib
	local fsHdrC = Instance.new("UITextSizeConstraint"); fsHdrC.MinTextSize = 14; fsHdrC.MaxTextSize = 20; fsHdrC.Parent = fsHdrTxt
	local fsHdrSt = Instance.new("UIStroke"); fsHdrSt.Color = Color3.fromHex("#0A0C14"); fsHdrSt.Thickness = 2.0; fsHdrSt.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual; fsHdrSt.Parent = fsHdrTxt

	local fsClose = Instance.new("TextButton"); fsClose.Name = "FloorSelectorCloseBtn"; fsClose.AnchorPoint = Vector2.new(1, 0); fsClose.Position = UDim2.new(1, -14, 0, 12); fsClose.Size = UDim2.fromOffset(32, 30)
	fsClose.BackgroundColor3 = Color3.fromRGB(54, 24, 30); fsClose.BorderSizePixel = 0; fsClose.FontFace = FONT_BLACK; fsClose.TextSize = 15; fsClose.TextColor3 = Color3.new(1, 1, 1); fsClose.Text = "X"; fsClose.ZIndex = 66; fsClose.Parent = fsPanel
	addCorner(fsClose, UDim.new(0, 7)); addStroke(fsClose, Color3.fromRGB(239, 92, 92), 1.4, 0.2)
	fsClose.Activated:Connect(function() ProtoHUD.SetFloorSelectorVisible(false) end)

	local fsSub = Instance.new("TextLabel"); fsSub.Position = UDim2.fromOffset(22, 46); fsSub.Size = UDim2.new(1, -44, 0, 22); fsSub.BackgroundTransparency = 1; fsSub.FontFace = FONT_MEDIUM; fsSub.TextSize = 13; fsSub.TextXAlignment = Enum.TextXAlignment.Left; fsSub.TextColor3 = Color3.fromRGB(190, 208, 232); fsSub.Text = "SEASON 1: NEW WORLD — Chọn chiến trường trong Tháp Trung Tâm để tham chiến (5 Đợt / Tầng)"; fsSub.ZIndex = 62; fsSub.Parent = fsPanel
	mkPartUI(fsPanel, UDim2.new(1, -32, 0, 1), UDim2.new(0.5, 0, 0, 74), THEME.BorderGold, 0, 0.65, nil, 62)

	local fsCardsRow = Instance.new("Frame"); fsCardsRow.Position = UDim2.fromOffset(22, 86); fsCardsRow.Size = UDim2.new(1, -44, 0, 354); fsCardsRow.BackgroundTransparency = 1; fsCardsRow.ZIndex = 62; fsCardsRow.Parent = fsPanel
	local fsRowL = Instance.new("UIListLayout"); fsRowL.FillDirection = Enum.FillDirection.Horizontal; fsRowL.HorizontalAlignment = Enum.HorizontalAlignment.Center; fsRowL.VerticalAlignment = Enum.VerticalAlignment.Center; fsRowL.Padding = UDim.new(0, 16); fsRowL.SortOrder = Enum.SortOrder.LayoutOrder; fsRowL.Parent = fsCardsRow

	local floorCardSpecs = {
		{
			Floor = 1, Tag = "TẦNG 1 • HOÀNG HÔN", Title = "NGÔI LÀNG BỎ HOANG", Env = "Thung Lũng Hoàng Hôn & Thác Nước",
			Glyph = "🏚", Accent = Color3.fromRGB(242, 152, 54), TopTint = Color3.fromRGB(68, 38, 18),
			Bullets = "• Hướng dẫn cơ bản & Chiến thuật\n• Buff Lửa / Băng / Hồi Máu\n• Boss Đợt 5: Vua Đạo Tặc",
			Reward = "+400 Vàng",
		},
		{
			Floor = 2, Tag = "TẦNG 2 • ĐỒNG BẰNG", Title = "PHẢN CÔNG & BẢO VỆ LÀNG", Env = "Làng Đồng Bằng • Cối Xay Gió",
			Glyph = "🛡", Accent = Color3.fromRGB(64, 218, 128), TopTint = Color3.fromRGB(20, 58, 42),
			Bullets = "• Đặt 1 Rào Tank 6,000 HP chặn địch\n• Hồi +10% HP giữa mỗi đợt\n• Boss Đợt 5: Thủ Lĩnh Công Thành",
			Reward = "+650 Vàng",
		},
		{
			Floor = 3, Tag = "TẦNG 3 • ĐÊM ĐỎ RỰC", Title = "DOANH TRẠI ĐẠO TẶC", Env = "Pháo Đài Hỏa Ngục • Trùm Cuối Ch.1",
			Glyph = "🔥", Accent = Color3.fromRGB(248, 68, 58), TopTint = Color3.fromRGB(66, 18, 22),
			Bullets = "• Cơ chế Hỏa Công: Đốt 4 Căn Cứ [E]\n• Giảm tiếp viện & HP Trùm Cuối\n• Trùm Cuối Ch.1: Vua Đạo Tặc",
			Reward = "+1000 Vàng",
		},
	}

	for _, sp in ipairs(floorCardSpecs) do
		local wrap = Instance.new("Frame"); wrap.LayoutOrder = sp.Floor; wrap.Size = UDim2.fromOffset(250, 344); wrap.BackgroundTransparency = 1; wrap.ZIndex = 63; wrap.Parent = fsCardsRow
		local card = Instance.new("TextButton"); card.Name = "FloorCard_" .. tostring(sp.Floor); card.AnchorPoint = Vector2.new(0.5, 0.5); card.Position = UDim2.fromScale(0.5, 0.5); card.Size = UDim2.fromOffset(250, 336)
		card.BackgroundColor3 = Color3.fromRGB(16, 22, 34); card.BorderSizePixel = 0; card.Text = ""; card.AutoButtonColor = false; card.ClipsDescendants = true; card.ZIndex = 63; card.Parent = wrap
		addCorner(card, UDim.new(0, 14)); local cStroke = addStroke(card, sp.Accent, 1.8, 0.22); addGrad(card, Color3.fromRGB(22, 30, 46), Color3.fromRGB(11, 15, 24))

		local topBar = Instance.new("Frame"); topBar.Size = UDim2.new(1, 0, 0, 4); topBar.BackgroundColor3 = sp.Accent; topBar.BorderSizePixel = 0; topBar.ZIndex = 65; topBar.Parent = card
		local heroBand = Instance.new("Frame"); heroBand.Position = UDim2.fromOffset(0, 4); heroBand.Size = UDim2.new(1, 0, 0, 102); heroBand.BackgroundColor3 = sp.TopTint; heroBand.BackgroundTransparency = 0.22; heroBand.BorderSizePixel = 0; heroBand.ZIndex = 64; heroBand.Parent = card
		addGrad(heroBand, sp.TopTint, Color3.fromRGB(14, 20, 32))

		local med = Instance.new("Frame"); med.AnchorPoint = Vector2.new(0.5, 0.5); med.Position = UDim2.fromScale(0.5, 0.52); med.Size = UDim2.fromOffset(62, 62); med.BackgroundColor3 = Color3.fromRGB(14, 18, 28); med.BorderSizePixel = 0; med.ZIndex = 65; med.Parent = heroBand
		addCorner(med, UDim.new(1, 0)); addStroke(med, sp.Accent, 2.2, 0.08)
		local glyphL = Instance.new("TextLabel"); glyphL.Size = UDim2.fromScale(1, 1); glyphL.BackgroundTransparency = 1; glyphL.FontFace = FONT_BLACK; glyphL.TextSize = 30; glyphL.TextColor3 = Color3.new(1, 1, 1); glyphL.Text = sp.Glyph; glyphL.ZIndex = 66; glyphL.Parent = med

		local clearedBadge = Instance.new("TextLabel"); clearedBadge.Name = "ClearedBadge"; clearedBadge.AnchorPoint = Vector2.new(1, 0); clearedBadge.Position = UDim2.new(1, -10, 0, 10); clearedBadge.Size = UDim2.fromOffset(82, 20)
		clearedBadge.BackgroundColor3 = Color3.fromRGB(22, 134, 68); clearedBadge.BorderSizePixel = 0; clearedBadge.FontFace = FONT_BLACK; clearedBadge.TextSize = 10; clearedBadge.TextColor3 = Color3.fromRGB(232, 255, 240); clearedBadge.Text = "✓ ĐÃ VƯỢT"; clearedBadge.Visible = false; clearedBadge.ZIndex = 67; clearedBadge.Parent = card
		addCorner(clearedBadge, UDim.new(1, 0)); addStroke(clearedBadge, Color3.fromRGB(116, 255, 168), 1.0, 0.2)
		floorSelectorBadges[sp.Floor] = clearedBadge

		local tagPill = Instance.new("TextLabel"); tagPill.AnchorPoint = Vector2.new(0.5, 0); tagPill.Position = UDim2.new(0.5, 0, 0, 114); tagPill.Size = UDim2.fromOffset(174, 20)
		tagPill.BackgroundColor3 = sp.TopTint; tagPill.BackgroundTransparency = 0.25; tagPill.BorderSizePixel = 0; tagPill.FontFace = FONT_BLACK; tagPill.TextSize = 10; tagPill.TextColor3 = sp.Accent; tagPill.Text = sp.Tag; tagPill.ZIndex = 65; tagPill.Parent = card
		addCorner(tagPill, UDim.new(1, 0)); addStroke(tagPill, sp.Accent, 1.0, 0.35)

		local titleL = Instance.new("TextLabel"); titleL.Position = UDim2.fromOffset(12, 140); titleL.Size = UDim2.new(1, -24, 0, 22); titleL.BackgroundTransparency = 1; titleL.FontFace = FONT_BLACK; titleL.TextSize = 14; titleL.TextColor3 = Color3.new(1, 1, 1); titleL.Text = sp.Title; titleL.TextTruncate = Enum.TextTruncate.AtEnd; titleL.ZIndex = 65; titleL.Parent = card
		local envL = Instance.new("TextLabel"); envL.Position = UDim2.fromOffset(12, 162); envL.Size = UDim2.new(1, -24, 0, 16); envL.BackgroundTransparency = 1; envL.FontFace = FONT_BOLD; envL.TextSize = 11; envL.TextColor3 = THEME.Gold; envL.Text = sp.Env; envL.TextTruncate = Enum.TextTruncate.AtEnd; envL.ZIndex = 65; envL.Parent = card
		local bulL = Instance.new("TextLabel"); bulL.Position = UDim2.fromOffset(14, 184); bulL.Size = UDim2.new(1, -28, 0, 72); bulL.BackgroundTransparency = 1; bulL.FontFace = FONT_MEDIUM; bulL.TextSize = 11; bulL.TextWrapped = true; bulL.TextXAlignment = Enum.TextXAlignment.Left; bulL.TextYAlignment = Enum.TextYAlignment.Top; bulL.TextColor3 = Color3.fromRGB(204, 218, 236); bulL.Text = sp.Bullets; bulL.ZIndex = 65; bulL.Parent = card
		local rewL = Instance.new("TextLabel"); rewL.Position = UDim2.fromOffset(14, 260); rewL.Size = UDim2.new(1, -28, 0, 18); rewL.BackgroundTransparency = 1; rewL.FontFace = FONT_BLACK; rewL.TextSize = 12; rewL.TextColor3 = THEME.Gold; rewL.Text = "Thưởng Vượt Tầng: " .. sp.Reward; rewL.ZIndex = 65; rewL.Parent = card

		local cta = Instance.new("Frame"); cta.AnchorPoint = Vector2.new(0.5, 1); cta.Position = UDim2.new(0.5, 0, 1, -12); cta.Size = UDim2.new(1, -24, 0, 38); cta.BackgroundColor3 = sp.Accent; cta.BorderSizePixel = 0; cta.ZIndex = 65; cta.Parent = card
		addCorner(cta, UDim.new(0, 9)); addStroke(cta, Color3.new(1, 1, 1), 1.2, 0.55); addGrad(cta, sp.Accent:Lerp(Color3.new(1, 1, 1), 0.16), sp.Accent:Lerp(Color3.new(0, 0, 0), 0.25))
		local ctaL = Instance.new("TextLabel"); ctaL.Size = UDim2.fromScale(1, 1); ctaL.BackgroundTransparency = 1; ctaL.FontFace = FONT_BLACK; ctaL.TextSize = 14; ctaL.TextColor3 = Color3.fromRGB(12, 14, 22); ctaL.Text = "▶ VÀO TẦNG " .. tostring(sp.Floor); ctaL.ZIndex = 66; ctaL.Parent = cta

		local hTween = TweenInfo.new(0.16, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out)
		card.MouseEnter:Connect(function()
			TweenService:Create(card, hTween, { Position = UDim2.new(0.5, 0, 0.5, -5) }):Play()
			cStroke.Color = THEME.Gold; cStroke.Transparency = 0
		end)
		card.MouseLeave:Connect(function()
			TweenService:Create(card, hTween, { Position = UDim2.fromScale(0.5, 0.5) }):Play()
			cStroke.Color = sp.Accent; cStroke.Transparency = 0.22
		end)
		card.Activated:Connect(function()
			ProtoHUD.SetFloorSelectorVisible(false)
			if callbacks.OnEnterFloor then callbacks.OnEnterFloor(sp.Floor) end
		end)
	end

	local function resolveTutorialTargetGui(targetKey: string): GuiObject?
		if targetKey == "BagButton" then return if btnUnitBag and btnUnitBag.Visible then btnUnitBag else nil
		elseif targetKey == "BarricadeBuildBtn" then return if btnBuildBarricade and btnBuildBarricade.Visible then btnBuildBarricade else nil
		elseif targetKey == "BagFirstDeployBtn" then
			if bagModalOverlay and bagModalOverlay.Visible then
				if firstBagDeployBtn and firstBagDeployBtn.Parent then return firstBagDeployBtn end
				if firstBagActionBtn and firstBagActionBtn.Parent then return firstBagActionBtn end
			end
			return if btnUnitBag and btnUnitBag.Visible then btnUnitBag else nil
		elseif targetKey == "StartButton" then return if btnStart and btnStart.Visible then btnStart else nil
		elseif targetKey == "FlagButton" then return if combatTray and combatTray.Visible and btnFlag then btnFlag else nil
		elseif targetKey == "HotbarSlot1" then return if combatTray and combatTray.Visible and hotbarSlotsUI[1] then hotbarSlotsUI[1].Btn else nil
		elseif targetKey == "BossKeyQTE" then return if qteFrame and qteFrame.Visible then qteFrame else nil
		else
			local slotStr = string.match(targetKey, "^HotbarSlot:(%d+)$")
			if slotStr then
				local sIdx = tonumber(slotStr) or 1
				return if combatTray and combatTray.Visible and hotbarSlotsUI[sIdx] then hotbarSlotsUI[sIdx].Btn else nil
			end
		end
		return nil
	end

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		-- Animated subtle diagonal light-sheen sweep on Hero ▶ BẮT ĐẦU CTA every 3.0s
		if btnStartSheenGrad and btnStart and btnStart.Visible and latestPhase == "Prep" then
			local cycle = now % 3.0
			if cycle < 0.85 then
				local t = cycle / 0.85
				btnStartSheenGrad.Offset = Vector2.new(-1.15 + t * 2.30, 0)
			else
				btnStartSheenGrad.Offset = Vector2.new(1.25, 0)
			end
		end
		if qteFrame and qteFrame.Visible and qteEndTime > 0 then
			local left = math.max(0, qteEndTime - now)
			qteTimerFill.Size = UDim2.fromScale(math.clamp(left / math.max(0.1, qteDuration), 0, 1), 1)
			if left <= 0 then qteFrame.Visible = false end
		end
		if latestPhase == "RaidBurn" and arenaRoot and arenaRoot.Visible and #latestUnburnedStructures > 0 then
			spotlightHalo.Visible = false; bossSlamCallout.Visible = false; tetherGuideLayer.Visible = false
			local cam = Workspace.CurrentCamera
			local lp = Players.LocalPlayer
			local hrp = lp and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
			if cam then
				local vp = cam.ViewportSize
				local refPos = if hrp and hrp:IsA("BasePart") then hrp.Position else ProtoConfig.MAP_ORIGIN
				local bestPos: Vector3? = nil; local bestDist = math.huge
				for _, item in ipairs(latestUnburnedStructures) do
					if typeof(item) == "table" and typeof(item.Position) == "Vector3" then
						local d = (item.Position - refPos).Magnitude
						if d < bestDist then bestDist = d; bestPos = item.Position end
					end
				end
				if bestPos then
					local sp, _ = cam:WorldToViewportPoint(bestPos + Vector3.new(0, 7.2, 0))
					local px = if sp.Z > 0 then sp.X else (vp.X - sp.X)
					local py = if sp.Z > 0 then sp.Y else (vp.Y - sp.Y)
					local bounceY = math.floor(math.sin(now * 7.2) * 7)
					tutorialArrowFrame.Visible = true
					tutorialArrowFrame.Position = UDim2.fromOffset(math.clamp(px, 94, math.max(94, vp.X - 94)), math.clamp(py - 8 + bounceY, 118, math.max(118, vp.Y - 120)))
					tutorialArrowLbl.Text = "🔥 CHẠY TỚI ĐỐT [E]!"
				else
					tutorialArrowFrame.Visible = false
				end
			end
		elseif tutorialActiveFlag and tutorialStrip and tutorialStrip.Visible then
			local pulse = 0.5 + 0.5 * math.sin(now * 6.0); local bounceY = math.floor(math.sin(now * 7.2) * 7)
			tutorialStroke.Color = THEME.BorderGold:Lerp(Color3.fromRGB(255, 248, 164), pulse)
			bossSlamCallout.Visible = (tutorialHighlightTarget == "BossSlamSpace" or tutorialHighlightTarget == "BossSlam")
			if bossSlamCallout.Visible then bossSlamCallout.Position = UDim2.new(0.5, 0, 1, -104 + math.floor(bounceY * 0.5)) end

			local cam = Workspace.CurrentCamera
			local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
			local mapRoot = Workspace:FindFirstChild("PrototypeCh1TestMap")
			local dyn = if mapRoot then mapRoot:FindFirstChild("DynamicEntities") else nil

			-- Step 7: 2D Screen-Space Animated Drag Overlay (Ally 1 -> Ally 2)
			if tutorialHighlightTarget == "DragTether" and cam and dyn then
				local allyPositions: { Vector3 } = {}
				for _, m in ipairs(dyn:GetChildren()) do
					if m:IsA("Model") and m:GetAttribute("Team") == "Ally" and m.PrimaryPart then
						table.insert(allyPositions, m.PrimaryPart.Position + Vector3.new(0, 2.2, 0))
						if #allyPositions >= 2 then break end
					end
				end
				if #allyPositions >= 2 then
					local sp1, on1 = cam:WorldToViewportPoint(allyPositions[1])
					local sp2, on2 = cam:WorldToViewportPoint(allyPositions[2])
					if on1 and on2 and sp1.Z > 0 and sp2.Z > 0 then
						tetherGuideLayer.Visible = true
						local ringSz = math.floor(36 + pulse * 8)
						tetherRing1.Size = UDim2.fromOffset(ringSz, ringSz)
						tetherRing2.Size = UDim2.fromOffset(ringSz, ringSz)
						tetherRing1.Position = UDim2.fromOffset(sp1.X, sp1.Y)
						tetherRing2.Position = UDim2.fromOffset(sp2.X, sp2.Y)
						local dx, dy = sp2.X - sp1.X, sp2.Y - sp1.Y
						local dist = math.max(8, math.sqrt(dx * dx + dy * dy))
						local midX, midY = (sp1.X + sp2.X) * 0.5, (sp1.Y + sp2.Y) * 0.5
						tetherBar.Position = UDim2.fromOffset(midX, midY)
						tetherBar.Size = UDim2.fromOffset(dist, 5)
						tetherBar.Rotation = math.deg(math.atan2(dy, dx))
						local alpha = (now % 1.2) / 1.2
						local eased = alpha * alpha * (3 - 2 * alpha)
						tetherOrb.Position = UDim2.fromOffset(sp1.X + dx * eased, sp1.Y + dy * eased)
						tetherPill.Position = UDim2.fromOffset(math.clamp(midX, 136, math.max(136, vp.X - 136)), math.clamp(math.min(sp1.Y, sp2.Y) - 24, 68, math.max(68, vp.Y - 120)))
					else
						tetherGuideLayer.Visible = false
					end
				else
					tetherGuideLayer.Visible = false
				end
			else
				tetherGuideLayer.Visible = false
			end

			-- Step 5 Armed: Point 2D arrow directly at nearest living Enemy on screen
			if tutorialHighlightTarget == "FlagButton" and flagArmedFlag and cam and dyn then
				spotlightHalo.Visible = false
				local enemyPos: Vector3? = nil
				for _, m in ipairs(dyn:GetChildren()) do
					if m:IsA("Model") and m:GetAttribute("Team") == "Enemy" and m.PrimaryPart then
						enemyPos = m.PrimaryPart.Position + Vector3.new(0, 4.8, 0)
						break
					end
				end
				if enemyPos then
					local sp, _ = cam:WorldToViewportPoint(enemyPos)
					local px = if sp.Z > 0 then sp.X else (vp.X - sp.X)
					local py = if sp.Z > 0 then sp.Y else (vp.Y - sp.Y)
					tutorialArrowFrame.Visible = true
					tutorialArrowFrame.Position = UDim2.fromOffset(math.clamp(px, 86, math.max(86, vp.X - 86)), math.clamp(py - 8 + bounceY, 72, math.max(72, vp.Y - 110)))
					tutorialArrowLbl.Text = "CLICK QUÁI NÀY!"
				else
					tutorialArrowFrame.Visible = false
				end
			-- Step 8 WorldDrop (supports "WorldDrop" and "WorldDrop:<DropId>"): Point 2D arrow directly at dropped Elemental Orb
			elseif (tutorialHighlightTarget == "WorldDrop" or string.sub(tutorialHighlightTarget, 1, 10) == "WorldDrop:") and cam and dyn then
				spotlightHalo.Visible = false
				local wantDropId = string.match(tutorialHighlightTarget, "^WorldDrop:(.+)$")
				local dropPos: Vector3? = nil
				local fallbackPos: Vector3? = nil
				for _, ch in ipairs(dyn:GetChildren()) do
					if ch:IsA("Model") and string.sub(ch.Name, 1, 5) == "Drop_" then
						local p = ch.PrimaryPart or ch:FindFirstChildWhichIsA("BasePart", true)
						if p and p:IsA("BasePart") then
							local pos = p.Position + Vector3.new(0, 2.8, 0)
							if not fallbackPos then fallbackPos = pos end
							if wantDropId and (ch:GetAttribute("DropId") == wantDropId or string.find(ch.Name, "Drop_" .. wantDropId, 1, true)) then
								dropPos = pos; break
							end
						end
					end
				end
				dropPos = dropPos or fallbackPos
				if dropPos then
					local sp, _ = cam:WorldToViewportPoint(dropPos)
					local px = if sp.Z > 0 then sp.X else (vp.X - sp.X)
					local py = if sp.Z > 0 then sp.Y else (vp.Y - sp.Y)
					tutorialArrowFrame.Visible = true
					tutorialArrowFrame.Position = UDim2.fromOffset(math.clamp(px, 90, math.max(90, vp.X - 90)), math.clamp(py - 10 + bounceY, 74, math.max(74, vp.Y - 120)))
					tutorialArrowLbl.Text = "NHẶT BUFF [E]!"
				else
					tutorialArrowFrame.Visible = false
				end
			else
				local targetGui = resolveTutorialTargetGui(tutorialHighlightTarget)
				if targetGui and targetGui.AbsoluteSize.X > 4 and targetGui.AbsoluteSize.Y > 4 then
					local inset = GuiService:GetGuiInset()
					local absPos = targetGui.AbsolutePosition + inset
					local absSz = targetGui.AbsoluteSize
					local centerX = absPos.X + absSz.X * 0.5
					local topY = absPos.Y
					spotlightHalo.Visible = true
					spotlightHalo.Position = UDim2.fromOffset(absPos.X - 4, absPos.Y - 4)
					spotlightHalo.Size = UDim2.fromOffset(absSz.X + 8, absSz.Y + 8)
					spotlightStroke.Thickness = 2.6 + pulse * 1.4
					spotlightStroke.Color = Color3.fromRGB(255, 212, 56):Lerp(Color3.fromRGB(255, 250, 180), pulse)
					tutorialArrowFrame.Visible = true
					tutorialArrowFrame.Position = UDim2.fromOffset(math.clamp(centerX, 82, math.max(82, vp.X - 82)), topY - 10 + bounceY)
					local hotbarSlotMatch = string.match(tutorialHighlightTarget, "^HotbarSlot:(%d+)$")
					tutorialArrowLbl.Text = if tutorialHighlightTarget == "BossKeyQTE" then "BẤM ĐÚNG 3 PHÍM!" elseif tutorialHighlightTarget == "BarricadeBuildBtn" then "BẤM ĐẶT RÀO!" elseif hotbarSlotMatch then ("BẤM [" .. hotbarSlotMatch .. "] XÀI!") elseif tutorialHighlightTarget == "FlagButton" then "BẤM [CỜ]!" elseif tutorialHighlightTarget == "HotbarSlot1" then "BẤM [1] XÀI!" elseif tutorialHighlightTarget == "StartButton" then "BẤM BẮT ĐẦU!" else "BẤM VÀO ĐÂY!"
				else
					spotlightHalo.Visible = false
					tutorialArrowFrame.Visible = false
				end
			end
		else
			spotlightHalo.Visible = false; tutorialArrowFrame.Visible = false; bossSlamCallout.Visible = false; tetherGuideLayer.Visible = false
		end
	end)
	updateScale()
end

function ProtoHUD.Render(state: { [string]: any })
	if not screenGui then return end
	local inArena = state.InArena == true; local isCombat = state.Phase == "Combat"; local isPrep = state.Phase == "Prep"
	if typeof(state.Gold) == "number" then cachedGold = state.Gold end
	arenaRoot.Visible = inArena
	if not inArena then
		ProtoHUD.SetGuideVisible(false); ProtoHUD.SetBagVisible(false); ProtoHUD.SetBagPlacementMode(nil); ProtoHUD.SetBuffDrawerVisible(false)
		if comboWrapper then comboWrapper.Visible = false end
		return
	end

	local floorNum = tonumber(state.Floor) or 1
	latestFloorNum = floorNum
	latestPhase = tostring(state.Phase or "Prep")
	latestUnburnedStructures = if typeof(state.UnburnedStructurePositions) == "table" then state.UnburnedStructurePositions else {}
	local isRaidBurn = (state.Phase == "RaidBurn")
	local totalR = state.TotalRounds or ProtoConfig.TOTAL_ROUNDS
	local roundNum = tonumber(state.Round) or 1

	-- Top-Center Cyber-Tactical Stage Bar live updates
	stageFloorLbl.Text = string.format("FLOOR %02d • TẦNG %d", floorNum, floorNum)
	stageWaveLbl.Text = string.format('<font color="#F4F8FF">ĐỢT %02d</font> <font color="#F4C254">/ %02d</font>', roundNum, totalR)

	local phaseTag = if isPrep then "CHUẨN BỊ" elseif isCombat then "CHIẾN ĐẤU" elseif isRaidBurn then "HỎA CÔNG" elseif state.Phase == "BuffSelect" then "CHỌN BUFF" elseif state.Phase == "Victory" then "CHIẾN THẮNG" else "THẤT THỦ"
	local pBg, pStroke, pTextCol
	if isPrep then
		pBg = Color3.fromRGB(15, 36, 32); pStroke = Color3.fromRGB(74, 230, 162); pTextCol = Color3.fromRGB(88, 242, 168)
	elseif isCombat then
		pBg = Color3.fromRGB(38, 26, 12); pStroke = Color3.fromRGB(255, 184, 77); pTextCol = Color3.fromRGB(255, 196, 102)
	elseif state.Phase == "BuffSelect" then
		pBg = Color3.fromRGB(29, 20, 46); pStroke = Color3.fromRGB(200, 155, 255); pTextCol = Color3.fromRGB(214, 178, 255)
	elseif isRaidBurn then
		pBg = Color3.fromRGB(43, 18, 20); pStroke = Color3.fromRGB(255, 118, 102); pTextCol = Color3.fromRGB(255, 134, 118)
	elseif state.Phase == "Victory" then
		pBg = Color3.fromRGB(14, 41, 32); pStroke = Color3.fromRGB(72, 232, 162); pTextCol = Color3.fromRGB(100, 255, 188)
	else
		pBg = Color3.fromRGB(43, 16, 20); pStroke = Color3.fromRGB(239, 68, 68); pTextCol = Color3.fromRGB(255, 128, 128)
	end
	phaseClockPill.BackgroundColor3 = pBg
	phaseClockStroke.Color = pStroke
	phaseClockLbl.TextColor3 = pTextCol

	local sec = if isRaidBurn then (tonumber(state.BurnTimeLeft) or 0) elseif isPrep and (state.AutoAdvanceLeft or 0) > 0 then state.AutoAdvanceLeft else (state.ElapsedSec or 0)
	if state.TutorialPaused == true then
		phaseClockLbl.Text = string.format("[ %s ]  ⏸", phaseTag)
	else
		phaseClockLbl.Text = string.format("[ %s ]  ⏱ %02d:%02d", phaseTag, math.floor(sec / 60), sec % 60)
	end

	local techStatus = if isPrep then "OPERATIONAL READY" elseif isCombat then "COMBAT ENGAGED" elseif state.Phase == "BuffSelect" then "TACTICAL AUGMENT" elseif isRaidBurn then "RAID ARSON ACTIVE" elseif state.Phase == "Victory" then "SECTOR CLEARED" else "SQUAD DOWN"
	stageSubTechLbl.Text = string.format("STAGE %02d // %s", floorNum, techStatus)

	-- Unified Bottom-Right Dock visibility & morphing (Prep vs Combat vs RaidBurn)
	btnUnitBag.Visible = isPrep
	combatTray.Visible = isCombat
	btnBuff.Visible = true
	btnBuff.Active = true
	if raidBurnStrip then
		raidBurnStrip.Visible = isRaidBurn
		if isRaidBurn and raidBurnStatusLbl then
			local bCnt = tonumber(state.BurnedCount) or 0
			local bTot = tonumber(state.TotalBurnStructures) or 4
			local bSec = tonumber(state.BurnTimeLeft) or 0
			raidBurnStatusLbl.Text = string.format("🔥 HỎA CÔNG: Đốt căn cứ địch [E] (%d/%d) • Còn %ds", bCnt, bTot, bSec)
		end
	end
	local maxBars = tonumber(state.MaxBarricades) or 0
	local barCount = tonumber(state.BarricadeCount) or (if typeof(state.Barricades) == "table" then #state.Barricades else 0)
	local barHP = tonumber(state.BarricadeHP)
	if not barHP and typeof(state.Barricades) == "table" and state.Barricades[1] and typeof(state.Barricades[1]) == "table" then
		barHP = tonumber(state.Barricades[1].HP)
	end
	local displayBarHP = math.max(0, math.floor(barHP or 6000))
	if btnBuildBarricade then
		btnBuildBarricade.Visible = isPrep and maxBars > 0
		if btnBuildBarricadeSubLbl then
			btnBuildBarricadeSubLbl.Text = if barCount >= 1 then string.format("• %d HP", displayBarHP) else "• 0/1"
		end
	end
	updateElementalLegendVisibility()
	if not isPrep then ProtoHUD.SetBagVisible(false); ProtoHUD.SetBagPlacementMode(nil); ProtoHUD.SetBarricadeModeArmed(false) end

	-- Sync Active Buffs viewer badge & drawer ([◆ BUFF • N])
	local rawBuffs = if typeof(state.ActiveBuffIds) == "table" then state.ActiveBuffIds elseif typeof(state.ActiveBuffs) == "table" then state.ActiveBuffs else nil
	local nextBuffIds: { string } = {}
	if rawBuffs then
		for _, entry in ipairs(rawBuffs) do
			if typeof(entry) == "string" then
				table.insert(nextBuffIds, entry)
			elseif typeof(entry) == "table" and typeof(entry.Id) == "string" then
				table.insert(nextBuffIds, entry.Id)
			end
		end
	end
	local nextSig = table.concat(nextBuffIds, "|")
	if nextSig ~= cachedActiveBuffSig or #nextBuffIds ~= #cachedActiveBuffIds then
		cachedActiveBuffSig = nextSig
		cachedActiveBuffIds = nextBuffIds
		refreshActiveBuffsDrawer()
	end

	-- Mid-Left Deployed Squad Panel (M  ĐỘI HÌNH • 02 / 02)
	local allyCount = 0
	if typeof(state.Units) == "table" then
		local seen: { [string]: boolean } = {}
		for _, u in ipairs(state.Units) do
			if u.Team == "Ally" then
				allyCount += 1; local key = tostring(u.DefId or u.Uid); seen[key] = true; local unitId = tostring(u.UnitId or u.DefId)
				local rar = tostring(u.Rarity or "SR"); local rst = RARITY_STYLE[rar] or RARITY_STYLE.SR
				local isGoldRarity = (rar == "UR" or rar == "SSR" or rar == "SR")
				local cardBorderCol = if isGoldRarity then Color3.fromRGB(245, 196, 81) else Color3.fromRGB(82, 200, 255)
				local isImmortal = (u.IsImmortal == true) or (string.lower(unitId) == "saitama")
				local card = prepUnitCards[key]
				if not card then
					local btn = Instance.new("TextButton"); btn.Name = "UnitCard_" .. key; btn.LayoutOrder = allyCount; btn.Size = UDim2.fromOffset(208, 66)
					btn.Text = ""; btn.AutoButtonColor = false; btn.ClipsDescendants = true; btn.ZIndex = 20; btn.Parent = midLeftUnitsFrame
					local st, stGrad = applyCyberGlassChrome(btn, {
						AccentColor = cardBorderCol,
						BorderTop = cardBorderCol:Lerp(Color3.new(1, 1, 1), 0.30),
						BorderMid = cardBorderCol:Lerp(Color3.fromRGB(36, 52, 78), 0.52),
						BorderBot = cardBorderCol,
						StrokeThickness = 1.5,
						StrokeTransparency = 0.14,
						CornerRadius = UDim.new(0, 7),
						PatternTransparency = 0.91,
						ZBase = 20,
					})

					-- Subtle 9-Slice Metallic Chrome_InnerCard Frame Overlay
					local cardTrim = Instance.new("ImageLabel"); cardTrim.Name = "MetallicCardTrim"; cardTrim.Size = UDim2.fromScale(1, 1); cardTrim.BackgroundTransparency = 1
					cardTrim.Image = resolveManifestId("Chrome_InnerCard", CHROME_IDS.InnerCard); cardTrim.ScaleType = Enum.ScaleType.Slice; cardTrim.SliceCenter = Rect.new(56, 56, 200, 200); cardTrim.SliceScale = 0.16
					cardTrim.ImageColor3 = cardBorderCol; cardTrim.ImageTransparency = 0.68; cardTrim.ZIndex = 21; cardTrim.Parent = btn

					-- Glowing 3px left accent bar
					local accentBar = Instance.new("Frame"); accentBar.Position = UDim2.fromOffset(0, 6); accentBar.Size = UDim2.new(0, 3, 1, -12); accentBar.BackgroundColor3 = cardBorderCol; accentBar.BorderSizePixel = 0; accentBar.ZIndex = 23; accentBar.Parent = btn
					addCorner(accentBar, UDim.new(1, 0))

					-- Left Bust Portrait (54x54) with soft rarity radial backlight + Metallic Rarity Chip (24x14)
					local pBox = Instance.new("Frame"); pBox.Position = UDim2.fromOffset(6, 6); pBox.Size = UDim2.fromOffset(54, 54); pBox.BackgroundColor3 = Color3.fromRGB(10, 14, 24); pBox.BorderSizePixel = 0; pBox.ClipsDescendants = true; pBox.ZIndex = 22; pBox.Parent = btn
					addCorner(pBox, UDim.new(0, 6)); addStroke(pBox, cardBorderCol, 1.3, 0.14)
					addRadialGlow(pBox, cardBorderCol, UDim2.fromOffset(62, 62), UDim2.fromScale(0.5, 0.5), 0.62, 22)
					if PortraitRenderer and type(PortraitRenderer.AttachUnitBustPortrait) == "function" then pcall(PortraitRenderer.AttachUnitBustPortrait, pBox, unitId, false) end
					local rLbl = Instance.new("TextLabel"); rLbl.Position = UDim2.fromOffset(2, 2); rLbl.Size = UDim2.fromOffset(25, 14); rLbl.BackgroundColor3 = Color3.new(1, 1, 1); rLbl.BorderSizePixel = 0; rLbl.FontFace = FONT_BLACK; rLbl.TextSize = 9; rLbl.TextColor3 = Color3.fromRGB(12, 14, 20); rLbl.Text = rar; rLbl.ZIndex = 26; rLbl.Parent = pBox; addCorner(rLbl, UDim.new(0, 3))
					addGrad(rLbl, rst.BadgeBg:Lerp(Color3.new(1, 1, 1), 0.25), rst.BadgeBg:Lerp(Color3.fromRGB(0, 0, 0), 0.15), 90)

					-- Top-right Info Block (X = 68)
					local nLbl = Instance.new("TextLabel"); nLbl.Position = UDim2.fromOffset(68, 5); nLbl.Size = UDim2.new(1, -122, 0, 17); nLbl.BackgroundTransparency = 1; nLbl.FontFace = FONT_BLACK; nLbl.TextSize = 14; nLbl.TextXAlignment = Enum.TextXAlignment.Left; nLbl.TextTruncate = Enum.TextTruncate.AtEnd; nLbl.TextColor3 = Color3.fromRGB(246, 250, 255); nLbl.ZIndex = 24; nLbl.Parent = btn
					local tBadge = Instance.new("TextLabel"); tBadge.AnchorPoint = Vector2.new(1, 0); tBadge.Position = UDim2.new(1, -6, 0, 6); tBadge.Size = UDim2.fromOffset(44, 15); tBadge.BackgroundColor3 = Color3.fromRGB(18, 34, 54); tBadge.BackgroundTransparency = 0.12; tBadge.BorderSizePixel = 0; tBadge.FontFace = FONT_BOLD; tBadge.TextSize = 9; tBadge.TextColor3 = Color3.fromRGB(132, 224, 255); tBadge.ZIndex = 24; tBadge.Parent = btn
					addCorner(tBadge, UDim.new(0, 4)); addStroke(tBadge, Color3.fromRGB(72, 184, 232), 0.9, 0.30)

					local subLbl = Instance.new("TextLabel"); subLbl.Position = UDim2.fromOffset(68, 22); subLbl.Size = UDim2.new(1, -76, 0, 12); subLbl.BackgroundTransparency = 1; subLbl.FontFace = FONT_BOLD; subLbl.TextSize = 10; subLbl.TextXAlignment = Enum.TextXAlignment.Left; subLbl.TextTruncate = Enum.TextTruncate.AtEnd; subLbl.TextColor3 = Color3.fromRGB(164, 186, 212); subLbl.ZIndex = 24; subLbl.Parent = btn
					local immBadge = Instance.new("TextLabel"); immBadge.Name = "ImmortalBadge"; immBadge.AnchorPoint = Vector2.new(1, 0); immBadge.Position = UDim2.new(1, -6, 0, 22); immBadge.Size = UDim2.fromOffset(56, 13); immBadge.BackgroundColor3 = Color3.fromRGB(34, 24, 8); immBadge.BorderSizePixel = 0; immBadge.FontFace = FONT_BLACK; immBadge.TextSize = 8; immBadge.TextColor3 = Color3.fromRGB(255, 222, 118); immBadge.Text = "∞ BẤT TỬ"; immBadge.Visible = false; immBadge.ZIndex = 25; immBadge.Parent = btn; addCorner(immBadge, UDim.new(1, 0)); addStroke(immBadge, Color3.fromRGB(244, 198, 78), 1.0, 0.10)

					-- Glossy Luminous Emerald HP Bar (Y = 38, H = 9)
					local hpIc = Instance.new("TextLabel"); hpIc.Position = UDim2.fromOffset(68, 36); hpIc.Size = UDim2.fromOffset(11, 11); hpIc.BackgroundTransparency = 1; hpIc.FontFace = FONT_BLACK; hpIc.TextSize = 10; hpIc.TextColor3 = Color3.fromRGB(62, 244, 156); hpIc.Text = "♥"; hpIc.ZIndex = 24; hpIc.Parent = btn
					local hpTr = Instance.new("Frame"); hpTr.Position = UDim2.fromOffset(81, 38); hpTr.Size = UDim2.new(1, -88, 0, 9); hpTr.BackgroundColor3 = Color3.fromRGB(9, 15, 25); hpTr.BorderSizePixel = 0; hpTr.ClipsDescendants = true; hpTr.ZIndex = 24; hpTr.Parent = btn
					addCorner(hpTr, UDim.new(0, 4)); addStroke(hpTr, Color3.fromRGB(40, 82, 86), 1.0, 0.25)
					local hpF = Instance.new("Frame"); hpF.Size = UDim2.fromScale(1, 1); hpF.BackgroundColor3 = Color3.new(1, 1, 1); hpF.BorderSizePixel = 0; hpF.ZIndex = 25; hpF.Parent = hpTr
					addCorner(hpF, UDim.new(0, 4))
					local hpGrad = Instance.new("UIGradient"); hpGrad.Rotation = 0
					hpGrad.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(16, 178, 102)),
						ColorSequenceKeypoint.new(0.65, Color3.fromRGB(42, 232, 144)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(132, 255, 198)),
					}); hpGrad.Parent = hpF
					mkPartUI(hpF, UDim2.new(1, -4, 0, 2), UDim2.new(0.5, 0, 0, 2), Color3.fromRGB(224, 255, 240), 0, 0.45, UDim.new(1, 0), 26)

					-- Glossy Luminous Electric-Cyan Energy Bar (Y = 50, H = 7)
					local enIc = Instance.new("TextLabel"); enIc.Position = UDim2.fromOffset(68, 48); enIc.Size = UDim2.fromOffset(11, 11); enIc.BackgroundTransparency = 1; enIc.FontFace = FONT_BLACK; enIc.TextSize = 10; enIc.TextColor3 = Color3.fromRGB(78, 236, 255); enIc.Text = "⚡"; enIc.ZIndex = 24; enIc.Parent = btn
					local enTr = Instance.new("Frame"); enTr.Position = UDim2.fromOffset(81, 50); enTr.Size = UDim2.new(1, -88, 0, 7); enTr.BackgroundColor3 = Color3.fromRGB(9, 15, 25); enTr.BorderSizePixel = 0; enTr.ClipsDescendants = true; enTr.ZIndex = 24; enTr.Parent = btn
					addCorner(enTr, UDim.new(0, 3)); addStroke(enTr, Color3.fromRGB(34, 72, 106), 1.0, 0.25)
					local enF = Instance.new("Frame"); enF.Size = UDim2.fromScale(0.45, 1); enF.BackgroundColor3 = Color3.new(1, 1, 1); enF.BorderSizePixel = 0; enF.ZIndex = 25; enF.Parent = enTr
					addCorner(enF, UDim.new(0, 3))
					local enGrad = Instance.new("UIGradient"); enGrad.Rotation = 0
					enGrad.Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(16, 134, 242)),
						ColorSequenceKeypoint.new(0.65, Color3.fromRGB(54, 206, 255)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(152, 246, 255)),
					}); enGrad.Parent = enF
					mkPartUI(enF, UDim2.new(1, -4, 0, 1), UDim2.new(0.5, 0, 0, 1), Color3.fromRGB(224, 248, 255), 0, 0.42, UDim.new(1, 0), 26)

					card = { Btn = btn, Stroke = st, StrokeGrad = stGrad, BaseBorderColor = cardBorderCol, NameLbl = nLbl, SubLbl = subLbl, TileBadge = tBadge, RarityLbl = rLbl, ImmortalBadge = immBadge, HPFill = hpF, EnergyFill = enF, Uid = u.Uid }
					prepUnitCards[key] = card
					btn.Activated:Connect(function() if prepUnitCards[key] and callbacks.OnSelectHeroForMove then callbacks.OnSelectHeroForMove(prepUnitCards[key].Uid) end end)
				end
				card.Uid = u.Uid; card.NameLbl.Text = string.upper(tostring(u.Name or u.DefId)); card.TileBadge.Text = string.format("C%d,R%d", u.Col, u.Row)
				card.ImmortalBadge.Visible = isImmortal
				card.SubLbl.Size = if isImmortal then UDim2.new(1, -134, 0, 12) else UDim2.new(1, -76, 0, 12)
				if u.Frozen then
					card.SubLbl.Text = "❄ ĐÓNG BĂNG!"; card.SubLbl.TextColor3 = Color3.fromRGB(118, 228, 255)
				elseif u.Burning then
					card.SubLbl.Text = "🔥 ĐANG CHÁY!"; card.SubLbl.TextColor3 = Color3.fromRGB(255, 148, 68)
				elseif u.Stunned then
					card.SubLbl.Text = "⚡ CHOÁNG!"; card.SubLbl.TextColor3 = Color3.fromRGB(255, 224, 92)
				else
					card.SubLbl.Text = string.format("LV. %02d", math.max(1, tonumber(u.Level) or 1))
					card.SubLbl.TextColor3 = Color3.fromRGB(157, 176, 201)
				end
				card.HPFill.Size = UDim2.fromScale(math.clamp((u.HP or 0) / math.max(1, u.MaxHP or 1), 0, 1), 1)
				card.EnergyFill.Size = UDim2.fromScale(math.clamp((u.Energy or 0) / math.max(1, u.MaxEnergy or 100), 0, 1), 1)
			end
		end
		for k, c in pairs(prepUnitCards) do if not seen[k] then c.Btn:Destroy(); prepUnitCards[k] = nil end end
		ProtoHUD.SetSelectedUnit(currentSelectedUid)
	end
	squadHeaderLbl.Text = string.format("ĐỘI HÌNH • %02d / %02d", allyCount, cachedMaxDeploy)
	btnUnitBagSubLbl.Text = string.format("• %d/%d", allyCount, cachedMaxDeploy)

	local showBoss = state.BossAlive == true and roundNum == totalR
	bossBarFrame.Visible = showBoss
	if showBoss then
		local hp, mhp = state.BossHP or 0, math.max(1, state.BossMaxHP or 15500)
		TweenService:Create(bossHPFill, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = UDim2.fromScale(math.clamp(hp / mhp, 0, 1), 1) }):Play()
		bossHPText.Text = string.format("%s — %d / %d", tostring(state.BossName or "VUA ĐẠO TẶC"), hp, mhp)
	end

	local autoOn = state.AutoMode == true
	btnAuto.BackgroundColor3 = Color3.new(1, 1, 1)
	local autoBgGrad = btnAuto:FindFirstChild("SapphireGlassGradient") :: UIGradient?
	if autoBgGrad then
		if autoOn then
			autoBgGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 52, 82)),
				ColorSequenceKeypoint.new(0.55, Color3.fromRGB(14, 30, 50)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(9, 18, 32)),
			})
		else
			autoBgGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 34, 46)),
				ColorSequenceKeypoint.new(0.55, Color3.fromRGB(17, 21, 30)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(11, 14, 21)),
			})
		end
	end
	local autoStGrad = btnAutoStroke:FindFirstChild("MetallicStrokeGradient") :: UIGradient?
	if autoStGrad then
		if autoOn then
			autoStGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(152, 244, 255)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(48, 96, 134)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(72, 214, 255)),
			})
		else
			autoStGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(118, 136, 162)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(58, 70, 90)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(84, 100, 124)),
			})
		end
	else
		btnAutoStroke.Color = if autoOn then Color3.fromRGB(72, 214, 255) else Color3.fromRGB(74, 90, 112)
	end
	btnAutoStroke.Transparency = if autoOn then 0.08 else 0.30
	btnAutoStateLbl.Text = if autoOn then "• BẬT" else "• TẮT"
	btnAutoStateLbl.TextColor3 = if autoOn then Color3.fromRGB(92, 232, 255) else Color3.fromRGB(148, 163, 184)

	local flagIn = tonumber(state.FlagReadyIn) or 0
	btnFlag.Active = isCombat and flagIn <= 0.05
	btnFlagLbl.Text = if not isCombat then "CỜ" elseif flagArmedFlag then "CHỌN" elseif btnFlag.Active then "CỜ" else string.format("%ds", math.ceil(flagIn))

	-- Hero Start CTA morphs cleanly between Prep ([▶ BẮT ĐẦU]) and Combat ([RESET / • ĐANG CHIẾN •])
	if isPrep then
		btnStart.Visible = true
		btnStart.Active = true
		btnStart.Size = UDim2.fromOffset(182, 48)
		btnStartStroke.Color = Color3.fromRGB(118, 255, 198)
		btnStartGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(32, 214, 128)), ColorSequenceKeypoint.new(1, Color3.fromRGB(12, 108, 76)) })
		if btnStartJuicyImg then
			btnStartJuicyImg.ImageColor3 = Color3.fromRGB(92, 255, 186)
			btnStartJuicyImg.ImageTransparency = 0.44
		end
		if btnStartGlow then btnStartGlow.Visible = true end
		btnStartFlare.Visible = true
		btnStartMainLbl.Text = "▶ BẮT ĐẦU"
		btnStartMainLbl.TextSize = 17
		btnStartMainLbl.TextColor3 = Color3.new(1, 1, 1)
		btnStartSubLbl.TextColor3 = Color3.fromRGB(196, 255, 230)
		btnStartSubLbl.Text = if (state.AutoAdvanceLeft or 0) > 0 then string.format("TỰ ĐỘNG SAU %ds", state.AutoAdvanceLeft) else "START BATTLE // DEPLOYMENT"
	elseif isCombat then
		btnStart.Visible = true
		btnStart.Active = true
		btnStart.Size = UDim2.fromOffset(106, 48)
		btnStartStroke.Color = Color3.fromRGB(255, 110, 118)
		btnStartGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(72, 24, 34)), ColorSequenceKeypoint.new(1, Color3.fromRGB(32, 12, 18)) })
		if btnStartJuicyImg then
			btnStartJuicyImg.ImageColor3 = Color3.fromRGB(255, 96, 114)
			btnStartJuicyImg.ImageTransparency = 0.62
		end
		if btnStartGlow then btnStartGlow.Visible = false end
		btnStartFlare.Visible = false
		btnStartMainLbl.Text = "RESET"
		btnStartMainLbl.TextSize = 14
		btnStartMainLbl.TextColor3 = Color3.fromRGB(255, 232, 234)
		btnStartSubLbl.TextColor3 = Color3.fromRGB(255, 166, 172)
		btnStartSubLbl.Text = "• ĐANG CHIẾN •"
	else
		btnStart.Visible = true
		btnStart.Active = false
		btnStart.Size = UDim2.fromOffset(110, 48)
		btnStartStroke.Color = Color3.fromRGB(84, 106, 134)
		btnStartGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 38, 56)), ColorSequenceKeypoint.new(1, Color3.fromRGB(14, 20, 30)) })
		if btnStartJuicyImg then
			btnStartJuicyImg.ImageColor3 = Color3.fromRGB(120, 152, 192)
			btnStartJuicyImg.ImageTransparency = 0.78
		end
		if btnStartGlow then btnStartGlow.Visible = false end
		btnStartFlare.Visible = false
		btnStartMainLbl.Text = if isRaidBurn then "HỎA CÔNG" else "ĐANG CHIẾN"
		btnStartMainLbl.TextSize = 12
		btnStartMainLbl.TextColor3 = Color3.fromRGB(186, 204, 224)
		btnStartSubLbl.TextColor3 = Color3.fromRGB(132, 152, 176)
		btnStartSubLbl.Text = "STANDBY"
	end

	if state.Phase ~= "BuffSelect" then buffModalOverlay.Visible = false end
	local isEnd = state.Phase == "Victory" or state.Phase == "Defeat"; summaryOverlay.Visible = isEnd
	if isEnd then
		local showNextFloor = (state.Phase == "Victory" and (floorNum == 1 or floorNum == 2))
		if btnNextFloor then
			btnNextFloor.Visible = showNextFloor
			if floorNum == 1 then
				btnNextFloor.Text = "▶ TIẾP TẦNG 2: LÀNG ĐỒNG BẰNG"
			elseif floorNum == 2 then
				btnNextFloor.Text = "▶ TIẾP TẦNG 3: DOANH TRẠI ĐẠO TẶC"
			end
		end
		if summaryCard then summaryCard.Size = UDim2.fromOffset(460, if showNextFloor then 338 else 286) end
		if state.Phase == "Victory" and floorNum == 3 then
			summaryTitle.Text = "HOÀN THÀNH CHƯƠNG 1 — NEW WORLD!"
			summaryTitle.TextColor3 = THEME.Gold
		elseif state.Phase == "Victory" then
			summaryTitle.Text = string.format("HOÀN THÀNH TẦNG %d!", floorNum)
			summaryTitle.TextColor3 = THEME.Primary
		else
			summaryTitle.Text = "ĐỘI HÌNH THẤT THỦ!"
			summaryTitle.TextColor3 = THEME.Danger
		end
		summaryStats.Text = string.format("Tầng: %s\nĐợt Đã Vượt: %d / %d\nVàng Thưởng: %d\nThời Gian: %ds", tostring(state.FloorName or ("Tầng " .. tostring(floorNum))), state.RoundsCleared or 0, totalR, cachedGold, state.ElapsedSec or 0)
	end
end

return ProtoHUD
