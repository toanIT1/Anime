--!strict
-- Season 1 Floor 1 Production HUD — Ornate Golden-Winged Crest, Top-Right 3-Button Strip,
-- Mid-Left ĐỘI HÌNH (X/2), Bottom-Left Golden TÚI TƯỚNG (Prep) / Bottom-Center Elemental Dock (Combat),
-- Bottom-Right AUTO + BẮT ĐẦU!, and Glassmorphism TÚI TƯỚNG Modal (4-Column UR/SSR/SR/R Grid).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ProtoConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PrototypeCh1"):WaitForChild("ProtoConfig"))

local PortraitRenderer: any = nil
local UIComponents: any = nil
pcall(function()
	local uiFolder = script.Parent and script.Parent.Parent and script.Parent.Parent:FindFirstChild("UI")
	if uiFolder then
		local pr = uiFolder:FindFirstChild("PortraitAndIconRenderer")
		if pr and pr:IsA("ModuleScript") then PortraitRenderer = require(pr) end
		local uic = uiFolder:FindFirstChild("UIComponents")
		if uic and uic:IsA("ModuleScript") then UIComponents = require(uic) end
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
	Surface = Color3.fromRGB(16, 22, 32), SurfaceElevated = Color3.fromRGB(24, 32, 46),
	GlassBg = Color3.fromRGB(16, 24, 34),
	Border = Color3.fromRGB(86, 102, 126), BorderGold = Color3.fromRGB(238, 198, 104),
	BorderCyan = Color3.fromRGB(96, 218, 255),
	Text = Color3.fromRGB(246, 248, 255), TextMuted = Color3.fromRGB(178, 192, 214),
	Primary = Color3.fromRGB(34, 197, 94), Cyan = Color3.fromRGB(56, 189, 248), Warning = Color3.fromRGB(245, 158, 11),
	Danger = Color3.fromRGB(239, 68, 68), Purple = Color3.fromRGB(168, 85, 247), Gold = Color3.fromRGB(255, 218, 88),
	RadiusSmall = UDim.new(0, 6), RadiusPanel = UDim.new(0, 10),
}
local RARITY_STYLE: { [string]: { Border: Color3, Top: Color3, Bot: Color3, BadgeBg: Color3, Order: number } } = {
	UR = { Border = Color3.fromRGB(255, 210, 86), Top = Color3.fromRGB(116, 52, 168), Bot = Color3.fromRGB(34, 24, 52), BadgeBg = Color3.fromRGB(186, 98, 255), Order = 4 },
	SSR = { Border = Color3.fromRGB(255, 198, 56), Top = Color3.fromRGB(122, 86, 24), Bot = Color3.fromRGB(38, 30, 18), BadgeBg = Color3.fromRGB(245, 178, 36), Order = 3 },
	SR = { Border = Color3.fromRGB(116, 178, 255), Top = Color3.fromRGB(34, 68, 122), Bot = Color3.fromRGB(18, 28, 46), BadgeBg = Color3.fromRGB(76, 148, 248), Order = 2 },
	R = { Border = Color3.fromRGB(120, 152, 188), Top = Color3.fromRGB(36, 48, 66), Bot = Color3.fromRGB(18, 24, 34), BadgeBg = Color3.fromRGB(98, 126, 158), Order = 1 },
}

local FONT_BLACK = Font.fromEnum(Enum.Font.GothamBlack)
local FONT_BOLD = Font.fromEnum(Enum.Font.GothamBold)
local FONT_MEDIUM = Font.fromEnum(Enum.Font.GothamMedium)

local callbacks: HUDCallbacks
local screenGui: ScreenGui
local arenaRoot: Frame
local topRightStrip: Frame
local stageTitleLbl: TextLabel; local phaseBadgeLbl: TextLabel; local clockChipLbl: TextLabel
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
	Btn: TextButton, Stroke: UIStroke, NameLbl: TextLabel, StarsLbl: TextLabel,
	TileBadge: TextLabel, RarityLbl: TextLabel, ImmortalBadge: TextLabel, HPFill: Frame, EnergyFill: Frame, Uid: string,
}
local midLeftContainer: Frame; local squadHeaderLbl: TextLabel; local midLeftUnitsFrame: Frame
local prepUnitCards: { [string]: UnitCardUI } = {}; local currentSelectedUid: string? = nil

-- Bottom-Left Golden TÚI TƯỚNG + Active Buffs Button (Prep) + Bottom-Center Elemental Dock (Combat)
local btnUnitBag: TextButton; local btnUnitBagSubLbl: TextLabel
local prepBuffBtn: TextButton; local prepBuffStroke: UIStroke; local prepBuffLbl: TextLabel
local placementBanner: Frame; local placementBannerLbl: TextLabel

type HotbarSlotUI = {
	Btn: TextButton, Stroke: UIStroke, IconContainer: Frame, Ribbon: TextLabel, EmptyLbl: TextLabel, CurrentDropId: string?,
}
local combatDock: Frame; local hotbarSlotsUI: { HotbarSlotUI } = {}; local tooltipBar: Frame; local tooltipLbl: TextLabel
local cachedHotbarIds: { string } = {}; local activeAimingSlot: number? = nil; local hoveredSlot: number? = nil

local btnBuff: TextButton; local btnBuffStroke: UIStroke; local btnBuffLbl: TextLabel
local btnFlag: TextButton; local btnFlagLbl: TextLabel
local btnAuto: TextButton; local btnAutoLbl: TextLabel; local btnStart: TextButton; local btnStartSubLbl: TextLabel
local flagArmedFlag = false
local barricadePrepBar: Frame; local btnBuildBarricade: TextButton; local btnBuildBarricadeStroke: UIStroke; local btnBuildBarricadeLbl: TextLabel
local barricadeModeArmedFlag = false

-- Glassmorphic Active Buffs Drawer
local activeBuffsDrawer: Frame; local activeBuffsTitleLbl: TextLabel; local activeBuffsScroll: ScrollingFrame; local activeBuffsEmptyLbl: TextLabel
local cachedActiveBuffIds: { string } = {}; local cachedActiveBuffSig = ""; local buffDrawerOpen = false

-- Glassmorphism TÚI TƯỚNG Modal
local bagModalOverlay: Frame; local bagHeaderLbl: TextLabel; local bagScrollGrid: ScrollingFrame
local bagFilterBtns: { [string]: { Btn: TextButton, Stroke: UIStroke } } = {}
local bagSortBtn: TextButton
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
local function addGrad(g: GuiObject, topC: Color3, botC: Color3, rot: number?)
	local gr = Instance.new("UIGradient"); gr.Rotation = rot or 90; gr.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, topC), ColorSequenceKeypoint.new(1, botC) }); gr.Parent = g
end
local panelScales: { UIScale } = {}
local function attachScale(g: GuiObject)
	local s = Instance.new("UIScale"); s.Scale = 1; s.Parent = g; table.insert(panelScales, s)
end
local function updateScale()
	local cam = Workspace.CurrentCamera; if not cam or cam.ViewportSize.Y <= 0 then return end
	local vp = cam.ViewportSize
	local sc = math.clamp(math.min(vp.X / 1180, vp.Y / 680), 0.72, 1.05)
	for _, s in ipairs(panelScales) do if s.Parent then s.Scale = sc end end
	if buffModalPanelScale and buffModalPanelScale.Parent then
		buffModalPanelScale.Scale = math.clamp(math.min((vp.X - 24) / 812, (vp.Y - 18) / 448), 0.52, 1.05)
	end
end

local function mkPartUI(parent: Instance, sz: UDim2, pos: UDim2, col: Color3, rot: number?, trans: number?, corner: UDim?, z: number?): Frame
	local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0.5); f.Size = sz; f.Position = pos
	f.BackgroundColor3 = col; f.BackgroundTransparency = trans or 0; f.BorderSizePixel = 0
	if rot then f.Rotation = rot end; if z then f.ZIndex = z end
	if corner then addCorner(f, corner) end; f.Parent = parent; return f
end

-- ============================================================================
-- MULTI-LAYERED VECTOR ICONS (LỬA / BĂNG / HỒI MÁU / BACKPACK / TACTICAL)
-- ============================================================================
local function buildFireIcon(parent: Frame)
	for _, c in ipairs(parent:GetChildren()) do c:Destroy() end
	mkPartUI(parent, UDim2.fromOffset(42, 42), UDim2.fromScale(0.5, 0.54), Color3.fromRGB(255, 72, 18), 0, 0.62, UDim.new(1, 0), 2)
	local outer = mkPartUI(parent, UDim2.fromOffset(26, 28), UDim2.fromScale(0.5, 0.60), Color3.fromRGB(238, 62, 18), 0, 0, UDim.new(1, 0), 3)
	addGrad(outer, Color3.fromRGB(255, 110, 26), Color3.fromRGB(196, 32, 14))
	mkPartUI(parent, UDim2.fromOffset(12, 22), UDim2.fromScale(0.32, 0.44), Color3.fromRGB(242, 74, 20), -22, 0, UDim.new(1, 0), 3)
	mkPartUI(parent, UDim2.fromOffset(13, 26), UDim2.fromScale(0.50, 0.36), Color3.fromRGB(255, 98, 22), 0, 0, UDim.new(1, 0), 4)
	mkPartUI(parent, UDim2.fromOffset(11, 21), UDim2.fromScale(0.68, 0.46), Color3.fromRGB(238, 66, 18), 24, 0, UDim.new(1, 0), 3)
	local mid = mkPartUI(parent, UDim2.fromOffset(17, 21), UDim2.fromScale(0.5, 0.58), Color3.fromRGB(255, 152, 28), 0, 0, UDim.new(1, 0), 5)
	addGrad(mid, Color3.fromRGB(255, 204, 56), Color3.fromRGB(255, 116, 20))
	mkPartUI(parent, UDim2.fromOffset(10, 13), UDim2.fromScale(0.5, 0.64), Color3.fromRGB(255, 246, 168), 0, 0, UDim.new(1, 0), 6)
	for _, em in ipairs({ { 0.16, 0.24, 3 }, { 0.84, 0.22, 3 }, { 0.24, 0.12, 2 }, { 0.76, 0.14, 2 } }) do
		mkPartUI(parent, UDim2.fromOffset(em[3], em[3]), UDim2.fromScale(em[1], em[2]), Color3.fromRGB(255, 224, 96), 0, 0.05, UDim.new(1, 0), 7)
	end
end

local function buildIceIcon(parent: Frame)
	for _, c in ipairs(parent:GetChildren()) do c:Destroy() end
	mkPartUI(parent, UDim2.fromOffset(42, 42), UDim2.fromScale(0.5, 0.52), Color3.fromRGB(64, 198, 255), 0, 0.62, UDim.new(1, 0), 2)
	local ring = mkPartUI(parent, UDim2.fromOffset(34, 34), UDim2.fromScale(0.5, 0.52), Color3.new(1, 1, 1), 0, 1, UDim.new(1, 0), 3)
	addStroke(ring, Color3.fromRGB(168, 238, 255), 1.3, 0.35)
	for _, sh in ipairs({
		{ x = 0.25, y = 0.58, w = 8, h = 18, rot = -36, c1 = Color3.fromRGB(34, 122, 208), c2 = Color3.fromRGB(88, 214, 255), z = 4 },
		{ x = 0.75, y = 0.58, w = 8, h = 18, rot = 36, c1 = Color3.fromRGB(34, 122, 208), c2 = Color3.fromRGB(88, 214, 255), z = 4 },
		{ x = 0.36, y = 0.50, w = 9, h = 23, rot = -16, c1 = Color3.fromRGB(58, 178, 245), c2 = Color3.fromRGB(178, 244, 255), z = 5 },
		{ x = 0.64, y = 0.50, w = 9, h = 23, rot = 16, c1 = Color3.fromRGB(48, 162, 238), c2 = Color3.fromRGB(164, 238, 255), z = 5 },
		{ x = 0.50, y = 0.46, w = 11, h = 30, rot = 0, c1 = Color3.fromRGB(88, 214, 255), c2 = Color3.fromRGB(232, 252, 255), z = 6 },
	}) do
		local p = mkPartUI(parent, UDim2.fromOffset(sh.w, sh.h), UDim2.fromScale(sh.x, sh.y), sh.c1, sh.rot, 0, UDim.new(0, 3), sh.z)
		addGrad(p, sh.c2, sh.c1); addStroke(p, Color3.fromRGB(224, 250, 255), 0.9, 0.25)
	end
end

local function buildHealIcon(parent: Frame)
	for _, c in ipairs(parent:GetChildren()) do c:Destroy() end
	mkPartUI(parent, UDim2.fromOffset(42, 42), UDim2.fromScale(0.5, 0.52), Color3.fromRGB(42, 232, 118), 0, 0.62, UDim.new(1, 0), 2)
	local ch = mkPartUI(parent, UDim2.fromOffset(30, 10), UDim2.fromScale(0.46, 0.48), Color3.fromRGB(48, 228, 118), 0, 0, UDim.new(0, 4), 4); addStroke(ch, Color3.fromRGB(168, 255, 200), 1.0, 0.15)
	local cv = mkPartUI(parent, UDim2.fromOffset(10, 30), UDim2.fromScale(0.46, 0.48), Color3.fromRGB(48, 228, 118), 0, 0, UDim.new(0, 4), 4); addStroke(cv, Color3.fromRGB(168, 255, 200), 1.0, 0.15)
	mkPartUI(parent, UDim2.fromOffset(24, 5), UDim2.fromScale(0.46, 0.48), Color3.fromRGB(196, 255, 218), 0, 0.1, UDim.new(0, 2), 5)
	mkPartUI(parent, UDim2.fromOffset(5, 24), UDim2.fromScale(0.46, 0.48), Color3.fromRGB(196, 255, 218), 0, 0.1, UDim.new(0, 2), 5)
	local flask = mkPartUI(parent, UDim2.fromOffset(14, 14), UDim2.fromScale(0.75, 0.72), Color3.fromRGB(32, 68, 56), 0, 0.1, UDim.new(1, 0), 6); addStroke(flask, Color3.fromRGB(205, 245, 230), 1.2, 0.15)
	mkPartUI(parent, UDim2.fromOffset(10, 7), UDim2.fromScale(0.75, 0.77), Color3.fromRGB(92, 255, 138), 0, 0, UDim.new(1, 0), 7)
end

local function buildLightningIcon(parent: Frame)
	for _, c in ipairs(parent:GetChildren()) do c:Destroy() end
	mkPartUI(parent, UDim2.fromOffset(40, 40), UDim2.fromScale(0.5, 0.52), Color3.fromRGB(255, 212, 48), 0, 0.64, UDim.new(1, 0), 2)
	local ring = mkPartUI(parent, UDim2.fromOffset(32, 32), UDim2.fromScale(0.5, 0.52), Color3.new(1, 1, 1), 0, 1, UDim.new(1, 0), 3)
	addStroke(ring, Color3.fromRGB(255, 232, 118), 1.3, 0.3)
	mkPartUI(parent, UDim2.fromOffset(8, 17), UDim2.fromScale(0.46, 0.34), Color3.fromRGB(255, 224, 62), 22, 0, UDim.new(0, 2), 4)
	mkPartUI(parent, UDim2.fromOffset(16, 6), UDim2.fromScale(0.50, 0.48), Color3.fromRGB(255, 244, 138), -8, 0, UDim.new(0, 2), 5)
	mkPartUI(parent, UDim2.fromOffset(8, 18), UDim2.fromScale(0.54, 0.66), Color3.fromRGB(255, 206, 42), 24, 0, UDim.new(0, 2), 4)
	mkPartUI(parent, UDim2.fromOffset(5, 12), UDim2.fromScale(0.50, 0.50), Color3.fromRGB(255, 252, 212), 20, 0, UDim.new(0, 2), 6)
end

local function buildVortexIcon(parent: Frame)
	for _, c in ipairs(parent:GetChildren()) do c:Destroy() end
	mkPartUI(parent, UDim2.fromOffset(40, 40), UDim2.fromScale(0.5, 0.52), Color3.fromRGB(142, 62, 245), 0, 0.60, UDim.new(1, 0), 2)
	local r1 = mkPartUI(parent, UDim2.fromOffset(34, 20), UDim2.fromScale(0.5, 0.52), Color3.new(1, 1, 1), -24, 1, UDim.new(1, 0), 3)
	addStroke(r1, Color3.fromRGB(196, 132, 255), 2.0, 0.08)
	local r2 = mkPartUI(parent, UDim2.fromOffset(28, 16), UDim2.fromScale(0.5, 0.52), Color3.new(1, 1, 1), 32, 1, UDim.new(1, 0), 4)
	addStroke(r2, Color3.fromRGB(122, 202, 255), 1.6, 0.16)
	local core = mkPartUI(parent, UDim2.fromOffset(15, 15), UDim2.fromScale(0.5, 0.52), Color3.fromRGB(28, 12, 54), 0, 0, UDim.new(1, 0), 5)
	addStroke(core, Color3.fromRGB(218, 162, 255), 1.8, 0)
end

local function buildBackpackIcon(parent: Frame, mainCol: Color3)
	local body = mkPartUI(parent, UDim2.fromOffset(22, 22), UDim2.fromScale(0.5, 0.58), mainCol, 0, 0, UDim.new(0, 5), 3)
	addStroke(body, Color3.fromRGB(255, 236, 168), 1.4, 0.1)
	local handle = mkPartUI(parent, UDim2.fromOffset(12, 8), UDim2.fromScale(0.5, 0.20), Color3.new(1, 1, 1), 0, 1, UDim.new(0, 4), 2)
	addStroke(handle, Color3.fromRGB(255, 232, 146), 1.8, 0.05)
	local flap = mkPartUI(parent, UDim2.fromOffset(20, 9), UDim2.fromScale(0.5, 0.42), mainCol:Lerp(Color3.new(1, 1, 1), 0.25), 0, 0, UDim.new(0, 4), 4)
	addStroke(flap, Color3.fromRGB(255, 236, 168), 1.0, 0.2)
	mkPartUI(parent, UDim2.fromOffset(6, 5), UDim2.fromScale(0.5, 0.56), Color3.fromRGB(255, 232, 128), 0, 0, UDim.new(0, 1), 5) -- Clasp
end

local function buildTacticalIcon(parent: Frame, kind: string, accent: Color3)
	local hi = accent:Lerp(Color3.new(1, 1, 1), 0.45)
	if kind == "AUTO" then
		for _, rot in ipairs({ 42, -42 }) do
			mkPartUI(parent, UDim2.fromOffset(3, 18), UDim2.fromScale(0.5, 0.48), hi, rot, 0, UDim.new(0, 1), 3)
			mkPartUI(parent, UDim2.fromOffset(8, 2), UDim2.fromScale(0.5 + (if rot > 0 then -0.18 else 0.18), 0.70), accent, rot, 0, UDim.new(0, 1), 4)
		end
	elseif kind == "BUFF" then
		mkPartUI(parent, UDim2.fromOffset(12, 12), UDim2.fromScale(0.5, 0.46), hi, 45, 0, UDim.new(0, 2), 3)
		mkPartUI(parent, UDim2.fromOffset(18, 4), UDim2.fromScale(0.5, 0.46), accent, 0, 0, UDim.new(1, 0), 4)
		mkPartUI(parent, UDim2.fromOffset(4, 18), UDim2.fromScale(0.5, 0.46), accent, 0, 0, UDim.new(1, 0), 4)
	elseif kind == "FLAG" then
		mkPartUI(parent, UDim2.fromOffset(2, 19), UDim2.fromScale(0.28, 0.50), Color3.fromRGB(224, 232, 244), 0, 0, UDim.new(0, 1), 4)
		mkPartUI(parent, UDim2.fromOffset(4, 4), UDim2.fromScale(0.28, 0.12), THEME.Gold, 0, 0, UDim.new(1, 0), 5)
		local p1 = mkPartUI(parent, UDim2.fromOffset(11, 8), UDim2.fromScale(0.56, 0.30), hi, -4, 0, UDim.new(0, 2), 3); addGrad(p1, hi, accent)
		mkPartUI(parent, UDim2.fromOffset(7, 6), UDim2.fromScale(0.76, 0.35), accent, 6, 0, UDim.new(0, 2), 3)
	elseif kind == "RESET" then
		local r = mkPartUI(parent, UDim2.fromOffset(16, 16), UDim2.fromScale(0.5, 0.52), Color3.new(1, 1, 1), 0, 1, UDim.new(1, 0), 3); addStroke(r, hi, 2.2, 0)
		mkPartUI(parent, UDim2.fromOffset(6, 6), UDim2.fromScale(0.76, 0.24), Color3.fromRGB(68, 20, 24), 0, 0, nil, 4)
		mkPartUI(parent, UDim2.fromOffset(7, 3), UDim2.fromScale(0.70, 0.22), hi, 35, 0, UDim.new(0, 1), 5)
		mkPartUI(parent, UDim2.fromOffset(3, 7), UDim2.fromScale(0.76, 0.26), hi, 35, 0, UDim.new(0, 1), 5)
	end
end

-- ============================================================================
-- BESPOKE TAROT BUFF MEDALLION ARTWORK & ACTIVE BUFFS DRAWER
-- ============================================================================
local BUFF_CARD_META: { [string]: { Pill: string, Stat: string } } = {
	WarlordFury = { Pill = "ATK+", Stat = "+35% ATK" },
	AegisBlessing = { Pill = "HP+", Stat = "+40% HP + FULL HEAL" },
	ThunderTempo = { Pill = "SPD+", Stat = "+35% TỐC ĐÁNH" },
	BloodSiphon = { Pill = "LIFE", Stat = "+22% HÚT MÁU" },
	ExecutionerEdge = { Pill = "CRIT", Stat = "+35% CRIT x2" },
	StormSeal = { Pill = "ZAP", Stat = "280 SÉT / 3s" },
}

local function buildBuffEmblem(parent: Frame, buffId: string, col: Color3, scale: number, zBase: number)
	for _, c in ipairs(parent:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local function px(v: number): number
		return math.max(1, math.floor(v * scale + 0.5))
	end
	local gold = Color3.fromRGB(255, 214, 88)
	local goldBright = Color3.fromRGB(255, 242, 182)
	local whiteCore = Color3.fromRGB(250, 252, 255)
	local strokeW = math.max(0.9, 1.4 * scale)

	-- Soft inner category aura bloom
	mkPartUI(parent, UDim2.fromOffset(px(40), px(40)), UDim2.fromScale(0.5, 0.5), col, 0, 0.80, UDim.new(1, 0), zBase)

	if buffId == "WarlordFury" then
		-- Crossed crimson-gold twin blades + diamond pommel flare
		for _, spec in ipairs({ { rot = -42, sx = -1 }, { rot = 42, sx = 1 } }) do
			local blade = mkPartUI(parent, UDim2.fromOffset(px(5), px(38)), UDim2.fromScale(0.5, 0.48), Color3.fromRGB(239, 68, 68), spec.rot, 0, UDim.new(0, px(2)), zBase + 2)
			addGrad(blade, Color3.fromRGB(255, 178, 128), Color3.fromRGB(214, 34, 42), 90)
			mkPartUI(parent, UDim2.fromOffset(px(2), px(30)), UDim2.fromScale(0.5, 0.45), whiteCore, spec.rot, 0.22, UDim.new(0, px(1)), zBase + 3)
			local guard = mkPartUI(parent, UDim2.fromOffset(px(14), px(3)), UDim2.fromScale(0.5 + spec.sx * 0.16, 0.65), gold, spec.rot, 0, UDim.new(0, px(1)), zBase + 4)
			addGrad(guard, goldBright, Color3.fromRGB(206, 148, 34), 0)
			mkPartUI(parent, UDim2.fromOffset(px(3), px(9)), UDim2.fromScale(0.5 + spec.sx * 0.23, 0.72), Color3.fromRGB(132, 32, 42), spec.rot, 0, UDim.new(0, px(1)), zBase + 2)
			mkPartUI(parent, UDim2.fromOffset(px(5), px(5)), UDim2.fromScale(0.5 + spec.sx * 0.29, 0.78), gold, 0, 0, UDim.new(1, 0), zBase + 4)
		end
		-- Central diamond pommel flare
		local dOuter = mkPartUI(parent, UDim2.fromOffset(px(12), px(12)), UDim2.fromScale(0.5, 0.47), gold, 45, 0, UDim.new(0, px(2)), zBase + 5)
		addStroke(dOuter, goldBright, math.max(0.8, 1.0 * scale), 0.15)
		mkPartUI(parent, UDim2.fromOffset(px(6), px(6)), UDim2.fromScale(0.5, 0.47), whiteCore, 45, 0, UDim.new(0, px(1)), zBase + 6)
	elseif buffId == "AegisBlessing" then
		-- Layered royal-cyan chevron shield + golden cross inlay
		local topPlate = mkPartUI(parent, UDim2.fromOffset(px(30), px(21)), UDim2.fromScale(0.5, 0.39), Color3.fromRGB(48, 168, 242), 0, 0, UDim.new(0, px(4)), zBase + 2)
		addGrad(topPlate, Color3.fromRGB(116, 224, 255), Color3.fromRGB(22, 92, 168), 90)
		addStroke(topPlate, Color3.fromRGB(186, 244, 255), strokeW, 0.12)
		local botChev = mkPartUI(parent, UDim2.fromOffset(px(21), px(21)), UDim2.fromScale(0.5, 0.56), Color3.fromRGB(28, 112, 188), 45, 0, UDim.new(0, px(3)), zBase + 1)
		addStroke(botChev, Color3.fromRGB(152, 234, 255), strokeW, 0.18)
		mkPartUI(parent, UDim2.fromOffset(px(22), px(15)), UDim2.fromScale(0.5, 0.40), Color3.fromRGB(14, 38, 78), 0, 0, UDim.new(0, px(3)), zBase + 3)
		mkPartUI(parent, UDim2.fromOffset(px(15), px(15)), UDim2.fromScale(0.5, 0.54), Color3.fromRGB(14, 38, 78), 45, 0, UDim.new(0, px(2)), zBase + 3)
		-- Golden cross inlay
		mkPartUI(parent, UDim2.fromOffset(px(4), px(27)), UDim2.fromScale(0.5, 0.49), gold, 0, 0, UDim.new(0, px(1)), zBase + 4)
		mkPartUI(parent, UDim2.fromOffset(px(20), px(4)), UDim2.fromScale(0.5, 0.43), gold, 0, 0, UDim.new(0, px(1)), zBase + 4)
		mkPartUI(parent, UDim2.fromOffset(px(8), px(8)), UDim2.fromScale(0.5, 0.43), goldBright, 45, 0, UDim.new(0, px(1)), zBase + 5)
	elseif buffId == "ThunderTempo" then
		-- Twin speed-streaks + multi-segment jagged golden lightning bolt
		mkPartUI(parent, UDim2.fromOffset(px(15), px(2)), UDim2.fromScale(0.22, 0.36), goldBright, -26, 0.25, UDim.new(1, 0), zBase + 1)
		mkPartUI(parent, UDim2.fromOffset(px(10), px(2)), UDim2.fromScale(0.20, 0.54), gold, -26, 0.35, UDim.new(1, 0), zBase + 1)
		mkPartUI(parent, UDim2.fromOffset(px(14), px(2)), UDim2.fromScale(0.79, 0.44), goldBright, -26, 0.25, UDim.new(1, 0), zBase + 1)
		mkPartUI(parent, UDim2.fromOffset(px(10), px(2)), UDim2.fromScale(0.80, 0.63), gold, -26, 0.35, UDim.new(1, 0), zBase + 1)
		local seg1 = mkPartUI(parent, UDim2.fromOffset(px(8), px(20)), UDim2.fromScale(0.47, 0.30), gold, 24, 0, UDim.new(0, px(2)), zBase + 3)
		addGrad(seg1, goldBright, Color3.fromRGB(245, 178, 28), 90)
		mkPartUI(parent, UDim2.fromOffset(px(19), px(6)), UDim2.fromScale(0.51, 0.48), goldBright, -10, 0, UDim.new(0, px(2)), zBase + 4)
		local seg3 = mkPartUI(parent, UDim2.fromOffset(px(8), px(21)), UDim2.fromScale(0.54, 0.67), Color3.fromRGB(248, 192, 34), 26, 0, UDim.new(0, px(2)), zBase + 3)
		addGrad(seg3, goldBright, Color3.fromRGB(228, 146, 18), 90)
		mkPartUI(parent, UDim2.fromOffset(px(3), px(14)), UDim2.fromScale(0.48, 0.32), whiteCore, 24, 0.08, UDim.new(0, px(1)), zBase + 5)
		mkPartUI(parent, UDim2.fromOffset(px(3), px(14)), UDim2.fromScale(0.54, 0.65), whiteCore, 26, 0.08, UDim.new(0, px(1)), zBase + 5)
		mkPartUI(parent, UDim2.fromOffset(px(4), px(4)), UDim2.fromScale(0.72, 0.24), goldBright, 45, 0, UDim.new(0, px(1)), zBase + 5)
		mkPartUI(parent, UDim2.fromOffset(px(4), px(4)), UDim2.fromScale(0.28, 0.74), goldBright, 45, 0, UDim.new(0, px(1)), zBase + 5)
	elseif buffId == "BloodSiphon" then
		-- Crimson faceted teardrop crystal + orbiting scarlet crescent
		local orbit = mkPartUI(parent, UDim2.fromOffset(px(42), px(20)), UDim2.fromScale(0.5, 0.54), Color3.new(1, 1, 1), -26, 1, UDim.new(1, 0), zBase + 2)
		addStroke(orbit, Color3.fromRGB(255, 78, 118), math.max(1.0, 1.8 * scale), 0.10)
		mkPartUI(parent, UDim2.fromOffset(px(5), px(5)), UDim2.fromScale(0.79, 0.36), Color3.fromRGB(255, 148, 174), 0, 0, UDim.new(1, 0), zBase + 6)
		local peak = mkPartUI(parent, UDim2.fromOffset(px(15), px(15)), UDim2.fromScale(0.5, 0.39), Color3.fromRGB(232, 32, 76), 45, 0, UDim.new(0, px(2)), zBase + 3)
		addGrad(peak, Color3.fromRGB(255, 84, 120), Color3.fromRGB(186, 18, 52), 90)
		local bulb = mkPartUI(parent, UDim2.fromOffset(px(22), px(22)), UDim2.fromScale(0.5, 0.56), Color3.fromRGB(225, 29, 72), 0, 0, UDim.new(1, 0), zBase + 3)
		addGrad(bulb, Color3.fromRGB(255, 68, 108), Color3.fromRGB(142, 12, 42), 90)
		mkPartUI(parent, UDim2.fromOffset(px(9), px(18)), UDim2.fromScale(0.5, 0.50), Color3.fromRGB(255, 112, 146), 0, 0.42, UDim.new(1, 0), zBase + 4)
		mkPartUI(parent, UDim2.fromOffset(px(4), px(10)), UDim2.fromScale(0.42, 0.47), Color3.fromRGB(255, 224, 232), 14, 0.12, UDim.new(1, 0), zBase + 5)
	elseif buffId == "ExecutionerEdge" then
		-- Violet-gold 4-point crosshair star + diagonal crit slash
		local ring = mkPartUI(parent, UDim2.fromOffset(px(34), px(34)), UDim2.fromScale(0.5, 0.5), Color3.new(1, 1, 1), 0, 1, UDim.new(1, 0), zBase + 1)
		addStroke(ring, Color3.fromRGB(196, 134, 255), strokeW, 0.25)
		mkPartUI(parent, UDim2.fromOffset(px(5), px(38)), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(188, 110, 255), 0, 0, UDim.new(1, 0), zBase + 2)
		mkPartUI(parent, UDim2.fromOffset(px(38), px(5)), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(188, 110, 255), 0, 0, UDim.new(1, 0), zBase + 2)
		local core = mkPartUI(parent, UDim2.fromOffset(px(14), px(14)), UDim2.fromScale(0.5, 0.5), gold, 45, 0, UDim.new(0, px(2)), zBase + 3)
		addStroke(core, goldBright, math.max(0.8, 1.0 * scale), 0.15)
		mkPartUI(parent, UDim2.fromOffset(px(7), px(7)), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(48, 18, 86), 45, 0, UDim.new(0, px(1)), zBase + 4)
		mkPartUI(parent, UDim2.fromOffset(px(44), px(5)), UDim2.fromScale(0.5, 0.5), gold, -38, 0.22, UDim.new(1, 0), zBase + 5)
		mkPartUI(parent, UDim2.fromOffset(px(46), px(2)), UDim2.fromScale(0.5, 0.5), whiteCore, -38, 0, UDim.new(1, 0), zBase + 6)
	elseif buffId == "StormSeal" then
		-- Cyan concentric rune ring + central 3-node storm trident
		local outerR = mkPartUI(parent, UDim2.fromOffset(px(42), px(42)), UDim2.fromScale(0.5, 0.5), Color3.new(1, 1, 1), 0, 1, UDim.new(1, 0), zBase + 1)
		addStroke(outerR, Color3.fromRGB(48, 224, 255), math.max(1.0, 1.6 * scale), 0.12)
		local runeSq = mkPartUI(parent, UDim2.fromOffset(px(28), px(28)), UDim2.fromScale(0.5, 0.5), Color3.new(1, 1, 1), 45, 1, UDim.new(0, px(3)), zBase + 1)
		addStroke(runeSq, Color3.fromRGB(132, 242, 255), math.max(0.8, 1.1 * scale), 0.35)
		mkPartUI(parent, UDim2.fromOffset(px(3), px(31)), UDim2.fromScale(0.5, 0.52), Color3.fromRGB(142, 244, 255), 0, 0, UDim.new(1, 0), zBase + 3)
		mkPartUI(parent, UDim2.fromOffset(px(20), px(3)), UDim2.fromScale(0.5, 0.52), Color3.fromRGB(56, 218, 255), 0, 0, UDim.new(1, 0), zBase + 3)
		mkPartUI(parent, UDim2.fromOffset(px(3), px(14)), UDim2.fromScale(0.34, 0.40), Color3.fromRGB(96, 232, 255), -10, 0, UDim.new(1, 0), zBase + 3)
		mkPartUI(parent, UDim2.fromOffset(px(3), px(14)), UDim2.fromScale(0.66, 0.40), Color3.fromRGB(96, 232, 255), 10, 0, UDim.new(1, 0), zBase + 3)
		local topNode = mkPartUI(parent, UDim2.fromOffset(px(6), px(6)), UDim2.fromScale(0.5, 0.25), whiteCore, 0, 0, UDim.new(1, 0), zBase + 5)
		addStroke(topNode, Color3.fromRGB(56, 224, 255), math.max(0.8, 1.0 * scale), 0.1)
		mkPartUI(parent, UDim2.fromOffset(px(5), px(5)), UDim2.fromScale(0.32, 0.30), Color3.fromRGB(196, 252, 255), 0, 0, UDim.new(1, 0), zBase + 5)
		mkPartUI(parent, UDim2.fromOffset(px(5), px(5)), UDim2.fromScale(0.68, 0.30), Color3.fromRGB(196, 252, 255), 0, 0, UDim.new(1, 0), zBase + 5)
	else
		-- Clean fallback 4-point arcane star
		mkPartUI(parent, UDim2.fromOffset(px(6), px(32)), UDim2.fromScale(0.5, 0.5), gold, 0, 0, UDim.new(1, 0), zBase + 2)
		mkPartUI(parent, UDim2.fromOffset(px(32), px(6)), UDim2.fromScale(0.5, 0.5), gold, 0, 0, UDim.new(1, 0), zBase + 2)
		mkPartUI(parent, UDim2.fromOffset(px(12), px(12)), UDim2.fromScale(0.5, 0.5), whiteCore, 45, 0, UDim.new(0, px(2)), zBase + 3)
	end
end

local function buildBuffMedallion(parent: GuiObject, buffId: string, col: Color3, diameter: number, pos: UDim2, zBase: number): Frame
	local scale = diameter / 78
	local outer = Instance.new("Frame")
	outer.Name = "MedallionBezel"
	outer.AnchorPoint = Vector2.new(0.5, 0.5)
	outer.Position = pos
	outer.Size = UDim2.fromOffset(diameter, diameter)
	outer.BackgroundColor3 = Color3.fromRGB(17, 24, 38)
	outer.BorderSizePixel = 0
	outer.ZIndex = zBase
	outer.Parent = parent
	addCorner(outer, UDim.new(1, 0))
	addGrad(outer, Color3.fromRGB(36, 46, 68), Color3.fromRGB(12, 16, 28), 90)
	addStroke(outer, Color3.fromRGB(242, 200, 84), math.max(1.2, 2.0 * scale), 0.06)

	local innerSize = math.max(18, math.floor(diameter * 0.84 + 0.5))
	local inner = Instance.new("Frame")
	inner.Name = "MedallionRecess"
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.fromOffset(innerSize, innerSize)
	inner.BackgroundColor3 = Color3.fromRGB(9, 13, 24)
	inner.BorderSizePixel = 0
	inner.ClipsDescendants = true
	inner.ZIndex = zBase + 1
	inner.Parent = outer
	addCorner(inner, UDim.new(1, 0))
	addGrad(inner, Color3.fromRGB(16, 23, 38), Color3.fromRGB(7, 10, 18), 90)
	addStroke(inner, col:Lerp(THEME.Gold, 0.25), math.max(0.9, 1.2 * scale), 0.28)

	buildBuffEmblem(inner, buffId, col, scale, zBase + 2)
	return outer
end

local function updateBuffButtonHighlights()
	local goldBright = Color3.fromRGB(255, 224, 106)
	local goldHair = Color3.fromRGB(235, 188, 62)
	if btnBuff and btnBuffStroke then
		btnBuff.BackgroundColor3 = if buffDrawerOpen then Color3.fromRGB(64, 48, 16) else Color3.fromRGB(26, 28, 38)
		btnBuffStroke.Color = if buffDrawerOpen then goldBright else goldHair
		btnBuffStroke.Thickness = if buffDrawerOpen then 2.2 else 1.5
		btnBuffStroke.Transparency = if buffDrawerOpen then 0 else 0.12
	end
	if prepBuffBtn and prepBuffStroke then
		prepBuffBtn.BackgroundColor3 = if buffDrawerOpen then Color3.fromRGB(54, 42, 16) else Color3.fromRGB(17, 23, 36)
		prepBuffStroke.Color = if buffDrawerOpen then goldBright else goldHair
		prepBuffStroke.Thickness = if buffDrawerOpen then 2.2 else 1.5
		prepBuffStroke.Transparency = if buffDrawerOpen then 0 else 0.12
	end
end

local function refreshActiveBuffsDrawer()
	local count = #cachedActiveBuffIds
	local badgeTxt = string.format("BUFF (%d)", count)
	if btnBuffLbl then btnBuffLbl.Text = badgeTxt end
	if prepBuffLbl then prepBuffLbl.Text = badgeTxt end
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
		row.Size = UDim2.new(1, -20, 0, 52)
		row.BackgroundColor3 = Color3.fromRGB(18, 26, 42)
		row.BackgroundTransparency = 0.08
		row.BorderSizePixel = 0
		row.ZIndex = 36
		row.Parent = activeBuffsScroll
		addCorner(row, UDim.new(0, 8))
		addStroke(row, col:Lerp(THEME.Border, 0.55), 1.0, 0.40)

		-- Category color side-bar (4px)
		local sideBar = Instance.new("Frame")
		sideBar.Position = UDim2.fromOffset(0, 5)
		sideBar.Size = UDim2.new(0, 4, 1, -10)
		sideBar.BackgroundColor3 = col
		sideBar.BorderSizePixel = 0
		sideBar.ZIndex = 37
		sideBar.Parent = row
		addCorner(sideBar, UDim.new(0, 2))

		-- Sculpted 36x36 emblem medallion matching Tarot buff art
		buildBuffMedallion(row, buffId, col, 36, UDim2.new(0, 30, 0.5, 0), 37)

		-- Bold gold Title
		local titleLbl = Instance.new("TextLabel")
		titleLbl.Position = UDim2.fromOffset(56, 6)
		titleLbl.Size = UDim2.new(1, -122, 0, 18)
		titleLbl.BackgroundTransparency = 1
		titleLbl.FontFace = FONT_BLACK
		titleLbl.TextSize = 13
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.TextColor3 = Color3.fromRGB(255, 214, 88)
		titleLbl.Text = def.Title
		titleLbl.ZIndex = 37
		titleLbl.Parent = row

		-- Compact category tag pill
		local catChip = Instance.new("TextLabel")
		catChip.AnchorPoint = Vector2.new(1, 0)
		catChip.Position = UDim2.new(1, -8, 0, 7)
		catChip.Size = UDim2.fromOffset(48, 16)
		catChip.BackgroundColor3 = col:Lerp(Color3.fromRGB(10, 14, 24), 0.74)
		catChip.BorderSizePixel = 0
		catChip.FontFace = FONT_BLACK
		catChip.TextSize = 9
		catChip.TextColor3 = col:Lerp(Color3.new(1, 1, 1), 0.35)
		catChip.Text = if meta then meta.Pill else def.Badge
		catChip.ZIndex = 37
		catChip.Parent = row
		addCorner(catChip, UDim.new(1, 0))
		addStroke(catChip, col, 1.0, 0.35)

		-- Crisp readable EffectText (#CBD5E1)
		local effLbl = Instance.new("TextLabel")
		effLbl.Position = UDim2.fromOffset(56, 25)
		effLbl.Size = UDim2.new(1, -64, 0, 22)
		effLbl.BackgroundTransparency = 1
		effLbl.FontFace = FONT_MEDIUM
		effLbl.TextSize = 11
		effLbl.TextXAlignment = Enum.TextXAlignment.Left
		effLbl.TextTruncate = Enum.TextTruncate.AtEnd
		effLbl.TextColor3 = Color3.fromRGB(203, 213, 225)
		effLbl.Text = def.EffectText
		effLbl.ZIndex = 37
		effLbl.Parent = row
	end

	if validCount == 0 then
		if activeBuffsEmptyLbl then activeBuffsEmptyLbl.Visible = true end
		activeBuffsScroll.Size = UDim2.new(1, 0, 0, 56)
		activeBuffsScroll.CanvasSize = UDim2.fromOffset(0, 56)
	else
		local contentH = 16 + validCount * 52 + math.max(0, validCount - 1) * 6
		activeBuffsScroll.Size = UDim2.new(1, 0, 0, math.min(206, contentH))
		activeBuffsScroll.CanvasSize = UDim2.fromOffset(0, contentH)
	end
end

function ProtoHUD.SetBuffDrawerVisible(vis: boolean)
	buffDrawerOpen = vis
	if activeBuffsDrawer then
		if vis then
			refreshActiveBuffsDrawer()
			activeBuffsDrawer.Position = UDim2.new(0.5, 0, 1, -84)
			activeBuffsDrawer.Visible = true
			TweenService:Create(activeBuffsDrawer, TweenInfo.new(0.20, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
				Position = UDim2.new(0.5, 0, 1, -96),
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
-- TÚI TƯỚNG GLASSMORPHISM MODAL RENDERING
-- ============================================================================
local function refreshBagGrid()
	if not bagScrollGrid or not bagHeaderLbl then return end
	local deployedCount = 0
	for _, u in ipairs(cachedBagUnits) do if u.IsDeployed then deployedCount += 1 end end
	bagHeaderLbl.Text = string.format("TÚI TƯỚNG (%d/%d)", deployedCount, cachedMaxDeploy)
	if btnUnitBagSubLbl then btnUnitBagSubLbl.Text = string.format("(%d/%d)", deployedCount, cachedMaxDeploy) end

	for key, fb in pairs(bagFilterBtns) do
		local sel = (key == activeBagFilter)
		fb.Btn.BackgroundColor3 = if sel then Color3.fromRGB(26, 98, 134) else Color3.fromRGB(22, 30, 44)
		fb.Btn.TextColor3 = if sel then Color3.fromRGB(232, 250, 255) else THEME.TextMuted
		fb.Stroke.Color = if sel then THEME.BorderCyan else THEME.Border
		fb.Stroke.Thickness = if sel then 1.8 else 1.0
	end
	if bagSortBtn then
		bagSortBtn.Text = if activeBagSort == "Rarity" then "Sắp xếp: Độ hiếm ▼" else "Sắp xếp: Cấp độ ▼"
	end

	firstBagDeployBtn = nil; firstBagActionBtn = nil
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

	for idx, u in ipairs(filtered) do
		local rst = RARITY_STYLE[u.Rarity] or RARITY_STYLE.R
		local card = Instance.new("Frame"); card.Name = "BagCard_" .. u.GUID; card.LayoutOrder = idx
		card.BackgroundColor3 = rst.Bot; card.BorderSizePixel = 0; card.Parent = bagScrollGrid
		addCorner(card, UDim.new(0, 10)); addStroke(card, if u.IsDeployed then THEME.Primary else rst.Border, if u.IsDeployed then 2.2 else 1.6, 0.08)
		addGrad(card, rst.Top, rst.Bot)

		local rBadge = Instance.new("TextLabel"); rBadge.Position = UDim2.fromOffset(6, 5); rBadge.Size = UDim2.fromOffset(34, 16); rBadge.BackgroundColor3 = rst.BadgeBg; rBadge.BorderSizePixel = 0
		rBadge.FontFace = FONT_BLACK; rBadge.TextSize = 10; rBadge.TextColor3 = Color3.fromRGB(14, 16, 22); rBadge.Text = u.Rarity; rBadge.ZIndex = 4; rBadge.Parent = card; addCorner(rBadge, UDim.new(0, 4))

		local lvLbl = Instance.new("TextLabel"); lvLbl.AnchorPoint = Vector2.new(1, 0); lvLbl.Position = UDim2.new(1, -6, 0, 5); lvLbl.Size = UDim2.fromOffset(48, 16); lvLbl.BackgroundTransparency = 1
		lvLbl.FontFace = FONT_BOLD; lvLbl.TextSize = 11; lvLbl.TextXAlignment = Enum.TextXAlignment.Right; lvLbl.TextColor3 = Color3.fromRGB(224, 238, 255); lvLbl.Text = string.format("Lv.%d", u.Level); lvLbl.ZIndex = 4; lvLbl.Parent = card

		local starLbl = Instance.new("TextLabel"); starLbl.Position = UDim2.fromOffset(6, 21); starLbl.Size = UDim2.new(1, -12, 0, 12); starLbl.BackgroundTransparency = 1
		starLbl.FontFace = FONT_BOLD; starLbl.TextSize = 9; starLbl.TextXAlignment = Enum.TextXAlignment.Left; starLbl.TextColor3 = THEME.Gold; starLbl.Text = string.rep("★", math.clamp(u.Stars, 1, 5)); starLbl.ZIndex = 4; starLbl.Parent = card

		local isImmortal = ((u :: any).IsImmortal == true) or (string.lower(tostring(u.UnitId or "")) == "saitama")

		local pBox = Instance.new("Frame"); pBox.AnchorPoint = Vector2.new(0.5, 0); pBox.Position = UDim2.new(0.5, 0, 0, if isImmortal then 23 else 26); pBox.Size = UDim2.fromOffset(if isImmortal then 68 else 72, if isImmortal then 68 else 72)
		pBox.BackgroundColor3 = Color3.fromRGB(12, 16, 24); pBox.BorderSizePixel = 0; pBox.ClipsDescendants = true; pBox.Parent = card; addCorner(pBox, UDim.new(0, 8)); addStroke(pBox, if isImmortal then Color3.fromRGB(255, 214, 88) else rst.Border, if isImmortal then 1.5 else 1.2, 0.18)
		if PortraitRenderer and type(PortraitRenderer.AttachUnitBustPortrait) == "function" then pcall(PortraitRenderer.AttachUnitBustPortrait, pBox, u.UnitId, false) end

		if isImmortal then
			local immPill = Instance.new("TextLabel")
			immPill.Name = "ImmortalBadge"
			immPill.AnchorPoint = Vector2.new(0.5, 1)
			immPill.Position = UDim2.new(0.5, 0, 0, 99)
			immPill.Size = UDim2.fromOffset(68, 15)
			immPill.BackgroundColor3 = Color3.fromRGB(31, 22, 8)
			immPill.BorderSizePixel = 0
			immPill.FontFace = FONT_BLACK
			immPill.TextSize = 9
			immPill.TextColor3 = Color3.fromRGB(255, 214, 88)
			immPill.Text = "∞ BẤT TỬ"
			immPill.ZIndex = 6
			immPill.Parent = card
			addCorner(immPill, UDim.new(1, 0))
			addStroke(immPill, Color3.fromRGB(235, 188, 62), 1.0, 0.12)
		end

		local nLbl = Instance.new("TextLabel"); nLbl.Position = UDim2.fromOffset(6, 100); nLbl.Size = UDim2.new(1, -12, 0, 17); nLbl.BackgroundTransparency = 1
		nLbl.FontFace = FONT_BLACK; nLbl.TextSize = 12; nLbl.TextTruncate = Enum.TextTruncate.AtEnd; nLbl.TextColor3 = THEME.Text; nLbl.Text = string.upper(u.Name); nLbl.Parent = card

		local actBtn = Instance.new("TextButton"); actBtn.AnchorPoint = Vector2.new(0.5, 1); actBtn.Position = UDim2.new(0.5, 0, 1, -6); actBtn.Size = UDim2.new(1, -14, 0, 24)
		actBtn.BorderSizePixel = 0; actBtn.FontFace = FONT_BLACK; actBtn.TextSize = 10; actBtn.AutoButtonColor = false; actBtn.Parent = card; addCorner(actBtn, UDim.new(0, 6))
		if not firstBagActionBtn then firstBagActionBtn = actBtn end
		if u.IsDeployed then
			actBtn.BackgroundColor3 = Color3.fromRGB(22, 148, 76); actBtn.TextColor3 = Color3.new(1, 1, 1); actBtn.Text = "✓ ĐANG RA TRẬN"
			addStroke(actBtn, Color3.fromRGB(118, 255, 168), 1.2, 0.15)
			actBtn.Activated:Connect(function() if callbacks.OnRecallUnit then callbacks.OnRecallUnit(u.GUID) end end)
		else
			if not firstBagDeployBtn then firstBagDeployBtn = actBtn end
			actBtn.BackgroundColor3 = Color3.fromRGB(24, 62, 92); actBtn.TextColor3 = Color3.fromRGB(214, 246, 255); actBtn.Text = "[ BẤM ĐỂ ĐẶT ]"
			addStroke(actBtn, THEME.BorderCyan, 1.2, 0.15)
			actBtn.Activated:Connect(function()
				if callbacks.OnTutorialUIEvent then callbacks.OnTutorialUIEvent("SelectedBagUnit") end
				ProtoHUD.SetBagVisible(false)
				if callbacks.OnSelectBagUnitForPlace then callbacks.OnSelectBagUnitForPlace(u) end
			end)
		end
	end

	local rows = math.max(1, math.ceil(#filtered / 4))
	bagScrollGrid.CanvasSize = UDim2.fromOffset(0, rows * 158 + 12)
end

function ProtoHUD.UpdateUnitBag(ownedUnits: { ProtoConfig.BagUnitEntry }, maxDeploy: number)
	cachedBagUnits = ownedUnits
	cachedMaxDeploy = maxDeploy or ProtoConfig.MAX_DEPLOY_UNITS
	refreshBagGrid()
end

function ProtoHUD.SetBagVisible(vis: boolean)
	if not bagModalOverlay then return end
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
		btnBuildBarricade.BackgroundColor3 = if armed then Color3.fromRGB(16, 72, 98) else Color3.fromRGB(22, 32, 50)
		btnBuildBarricadeStroke.Color = if armed then Color3.fromRGB(96, 226, 255) else THEME.BorderGold
		btnBuildBarricadeStroke.Thickness = if armed then 2.4 else 1.5
		if btnBuildBarricadeLbl then
			btnBuildBarricadeLbl.TextColor3 = if armed then Color3.fromRGB(255, 232, 124) else THEME.Gold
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
	local inCombatDock = combatDock and combatDock.Visible == true
	local isDropTutorial = tutorialActiveFlag and (string.sub(tutorialHighlightTarget, 1, 9) == "WorldDrop" or string.sub(tutorialHighlightTarget, 1, 10) == "HotbarSlot")
	local isHotbarFocus = (hoveredSlot ~= nil) or (activeAimingSlot ~= nil)
	elementalLegendStrip.Visible = inCombatDock and (isDropTutorial or isHotbarFocus)
	if tooltipBar then
		tooltipBar.Position = UDim2.new(0.5, 0, 1, if elementalLegendStrip.Visible then -124 else -94)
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
				if dropId == "FireBomb" then buildFireIcon(ui.IconContainer)
				elseif dropId == "FrostBomb" then buildIceIcon(ui.IconContainer)
				elseif dropId == "ThunderScroll" then buildLightningIcon(ui.IconContainer)
				elseif dropId == "VortexOrb" then buildVortexIcon(ui.IconContainer)
				else buildHealIcon(ui.IconContainer) end
			end
			ui.Ribbon.Text = def.Name; ui.Ribbon.BackgroundColor3 = def.Color:Lerp(Color3.fromRGB(16, 20, 28), 0.38); ui.Ribbon.TextColor3 = Color3.new(1, 1, 1)
			ui.Btn.BackgroundColor3 = def.Color:Lerp(Color3.fromRGB(12, 16, 24), if isAim then 0.52 else 0.80)
			ui.Stroke.Color = def.Color; ui.Stroke.Thickness = if isAim then 2.8 else 2.0; ui.Stroke.Transparency = 0
		else
			ui.CurrentDropId = nil; ui.EmptyLbl.Visible = true; ui.IconContainer.Visible = false; ui.Ribbon.Visible = false
			ui.Btn.BackgroundColor3 = Color3.fromRGB(14, 18, 26); ui.Stroke.Color = THEME.Border; ui.Stroke.Thickness = 1.1; ui.Stroke.Transparency = 0.45
		end
	end
	updateTooltip()
end

function ProtoHUD.SetSelectedUnit(uid: string?)
	currentSelectedUid = uid
	for _, card in pairs(prepUnitCards) do
		local sel = (uid ~= nil and card.Uid == uid)
		card.Stroke.Color = if sel then THEME.Gold else THEME.Border
		card.Stroke.Thickness = if sel then 2.4 else 1.4
		card.Btn.BackgroundColor3 = if sel then Color3.fromRGB(46, 40, 20) else THEME.SurfaceElevated
	end
end
function ProtoHUD.SetFlagModeArmed(armed: boolean) flagArmedFlag = armed; if btnFlag then btnFlag.BackgroundColor3 = if armed then Color3.fromRGB(36, 118, 224) else Color3.fromRGB(22, 34, 54) end end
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
		local restStrokeColor = col:Lerp(THEME.Gold, 0.35)

		local wrap = Instance.new("Frame")
		wrap.Name = "BuffCardSlot_" .. tostring(i)
		wrap.LayoutOrder = i
		wrap.Size = UDim2.fromOffset(248, 342)
		wrap.BackgroundTransparency = 1
		wrap.Parent = buffCardsContainer

		local cardBtn = Instance.new("TextButton")
		cardBtn.Name = "BuffCard_" .. buffId
		cardBtn.AnchorPoint = Vector2.new(0.5, 0.5)
		cardBtn.Position = UDim2.new(0.5, 0, 0.5, 24)
		cardBtn.Size = UDim2.fromOffset(248, 342)
		cardBtn.BackgroundColor3 = Color3.new(1, 1, 1)
		cardBtn.BorderSizePixel = 0
		cardBtn.Text = ""
		cardBtn.AutoButtonColor = false
		cardBtn.ClipsDescendants = true
		cardBtn.ZIndex = 32
		cardBtn.Parent = wrap
		addCorner(cardBtn, UDim.new(0, 12))
		addGrad(cardBtn, Color3.fromRGB(14, 21, 36), Color3.fromRGB(8, 12, 21), 90)
		local cStroke = addStroke(cardBtn, restStrokeColor, 1.6, 0.16)
		local cScale = Instance.new("UIScale"); cScale.Scale = 0.84; cScale.Parent = cardBtn

		-- Inner beveled double-ring Tarot hairline frame + 4 corner gold diamond pips
		local innerFrame = Instance.new("Frame")
		innerFrame.Name = "TarotInnerBevel"
		innerFrame.AnchorPoint = Vector2.new(0.5, 0.5)
		innerFrame.Position = UDim2.fromScale(0.5, 0.5)
		innerFrame.Size = UDim2.new(1, -10, 1, -10)
		innerFrame.BackgroundTransparency = 1
		innerFrame.BorderSizePixel = 0
		innerFrame.ZIndex = 33
		innerFrame.Parent = cardBtn
		addCorner(innerFrame, UDim.new(0, 8))
		local innerStroke = addStroke(innerFrame, Color3.fromRGB(235, 188, 62), 1.0, 0.72)

		for _, pt in ipairs({
			UDim2.new(0, 10, 0, 11),
			UDim2.new(1, -10, 0, 11),
			UDim2.new(0, 10, 1, -11),
			UDim2.new(1, -10, 1, -11),
		}) do
			mkPartUI(cardBtn, UDim2.fromOffset(5, 5), pt, Color3.fromRGB(244, 202, 86), 45, 0.25, UDim.new(0, 1), 35)
		end

		-- Luminous 3px top accent edge
		local topEdge = Instance.new("Frame")
		topEdge.Size = UDim2.new(1, 0, 0, 3)
		topEdge.BackgroundColor3 = Color3.new(1, 1, 1)
		topEdge.BorderSizePixel = 0
		topEdge.ZIndex = 36
		topEdge.Parent = cardBtn
		local topGrad = Instance.new("UIGradient")
		topGrad.Rotation = 0
		topGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, col),
			ColorSequenceKeypoint.new(0.5, col:Lerp(Color3.new(1, 1, 1), 0.45)),
			ColorSequenceKeypoint.new(1, col),
		})
		topGrad.Parent = topEdge

		-- Soft top-half category aura wash (BackgroundTransparency = 0.86 with vertical fade)
		local auraWash = Instance.new("Frame")
		auraWash.Name = "CategoryAuraWash"
		auraWash.Position = UDim2.fromOffset(0, 3)
		auraWash.Size = UDim2.new(1, 0, 0, 162)
		auraWash.BackgroundColor3 = col
		auraWash.BackgroundTransparency = 0.86
		auraWash.BorderSizePixel = 0
		auraWash.ZIndex = 32
		auraWash.Parent = cardBtn
		local washGrad = Instance.new("UIGradient")
		washGrad.Rotation = 90
		washGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.0),
			NumberSequenceKeypoint.new(0.55, 0.55),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		washGrad.Parent = auraWash

		-- Soft ambient medallion halo behind sculpted bezel
		mkPartUI(cardBtn, UDim2.fromOffset(92, 92), UDim2.new(0.5, 0, 0, 62), col, 0, 0.88, UDim.new(1, 0), 33)

		-- Custom Sculpted Emblem Medallion (78 x 78) with bespoke geometric vector art
		buildBuffMedallion(cardBtn, buffId, col, 78, UDim2.new(0.5, 0, 0, 62), 34)

		-- Translucent category pill (ATK+, HP+, SPD+, LIFE, CRIT, ZAP)
		local catPill = Instance.new("TextLabel")
		catPill.AnchorPoint = Vector2.new(0.5, 0)
		catPill.Position = UDim2.new(0.5, 0, 0, 110)
		catPill.Size = UDim2.fromOffset(0, 20)
		catPill.AutomaticSize = Enum.AutomaticSize.X
		catPill.BackgroundColor3 = col:Lerp(Color3.fromRGB(10, 14, 24), 0.78)
		catPill.BackgroundTransparency = 0.12
		catPill.BorderSizePixel = 0
		catPill.FontFace = FONT_BLACK
		catPill.TextSize = 10
		catPill.TextColor3 = col:Lerp(Color3.new(1, 1, 1), 0.36)
		catPill.Text = meta.Pill
		catPill.ZIndex = 36
		catPill.Parent = cardBtn
		addCorner(catPill, UDim.new(1, 0))
		addStroke(catPill, col, 1.0, 0.34)
		local catPad = Instance.new("UIPadding")
		catPad.PaddingLeft = UDim.new(0, 11)
		catPad.PaddingRight = UDim.new(0, 11)
		catPad.Parent = catPill

		-- Bold white/gold Title
		local title = Instance.new("TextLabel")
		title.Position = UDim2.fromOffset(14, 136)
		title.Size = UDim2.new(1, -28, 0, 24)
		title.BackgroundTransparency = 1
		title.FontFace = FONT_BLACK
		title.TextSize = 17
		title.TextTruncate = Enum.TextTruncate.AtEnd
		title.TextColor3 = Color3.fromRGB(255, 244, 212)
		title.Text = tostring(card.Title or "")
		title.ZIndex = 36
		title.Parent = cardBtn

		-- Prominent glowing Stat Pill
		local statPill = Instance.new("Frame")
		statPill.AnchorPoint = Vector2.new(0.5, 0)
		statPill.Position = UDim2.new(0.5, 0, 0, 166)
		statPill.Size = UDim2.new(1, -28, 0, 32)
		statPill.BackgroundColor3 = col:Lerp(Color3.fromRGB(13, 19, 32), 0.74)
		statPill.BorderSizePixel = 0
		statPill.ZIndex = 36
		statPill.Parent = cardBtn
		addCorner(statPill, UDim.new(0, 8))
		addStroke(statPill, col:Lerp(THEME.Gold, 0.25), 1.3, 0.16)
		local statLbl = Instance.new("TextLabel")
		statLbl.Size = UDim2.new(1, -10, 1, 0)
		statLbl.Position = UDim2.fromOffset(5, 0)
		statLbl.BackgroundTransparency = 1
		statLbl.FontFace = FONT_BLACK
		statLbl.TextSize = 14
		statLbl.TextTruncate = Enum.TextTruncate.AtEnd
		statLbl.TextColor3 = col:Lerp(Color3.new(1, 1, 1), 0.42)
		statLbl.Text = meta.Stat
		statLbl.ZIndex = 37
		statLbl.Parent = statPill

		-- Short clean description
		local desc = Instance.new("TextLabel")
		desc.Position = UDim2.fromOffset(18, 206)
		desc.Size = UDim2.new(1, -36, 0, 58)
		desc.BackgroundTransparency = 1
		desc.FontFace = FONT_MEDIUM
		desc.TextSize = 12
		desc.TextWrapped = true
		desc.TextYAlignment = Enum.TextYAlignment.Top
		desc.TextColor3 = Color3.fromRGB(203, 213, 225)
		desc.Text = tostring(card.EffectText or "")
		desc.ZIndex = 36
		desc.Parent = cardBtn

		-- Gold-trimmed "CHỌN THẺ" CTA button (44px min touch target)
		local cta = Instance.new("Frame")
		cta.AnchorPoint = Vector2.new(0.5, 1)
		cta.Position = UDim2.new(0.5, 0, 1, -14)
		cta.Size = UDim2.new(1, -28, 0, 44)
		cta.BackgroundColor3 = Color3.new(1, 1, 1)
		cta.BorderSizePixel = 0
		cta.ZIndex = 36
		cta.Parent = cardBtn
		addCorner(cta, UDim.new(0, 8))
		addGrad(cta, col:Lerp(Color3.fromRGB(255, 224, 128), 0.18), col:Lerp(Color3.fromRGB(10, 14, 24), 0.48), 90)
		local ctaStroke = addStroke(cta, Color3.fromRGB(245, 204, 86), 1.5, 0.10)
		local ctaLbl = Instance.new("TextLabel")
		ctaLbl.Size = UDim2.fromScale(1, 1)
		ctaLbl.BackgroundTransparency = 1
		ctaLbl.FontFace = FONT_BLACK
		ctaLbl.TextSize = 14
		ctaLbl.TextColor3 = Color3.new(1, 1, 1)
		ctaLbl.TextStrokeTransparency = 0.42
		ctaLbl.Text = "CHỌN THẺ"
		ctaLbl.ZIndex = 37
		ctaLbl.Parent = cta

		-- Staggered 0.07s pop-in animation (Exponential Out)
		task.delay((i - 1) * 0.07, function()
			if not cardBtn.Parent then return end
			TweenService:Create(cScale, popInfo, { Scale = 1.0 }):Play()
			TweenService:Create(cardBtn, popInfo, { Position = UDim2.fromScale(0.5, 0.5) }):Play()
		end)

		-- Smooth hover lift (Y - 10px, UIScale 1.0 -> 1.05, brighter gold border glow)
		cardBtn.MouseEnter:Connect(function()
			TweenService:Create(cScale, hoverInfo, { Scale = 1.05 }):Play()
			TweenService:Create(cardBtn, hoverInfo, { Position = UDim2.new(0.5, 0, 0.5, -10) }):Play()
			cStroke.Color = Color3.fromRGB(255, 222, 92)
			cStroke.Thickness = 2.4
			cStroke.Transparency = 0
			innerStroke.Transparency = 0.32
			ctaStroke.Color = Color3.fromRGB(255, 238, 152)
			ctaStroke.Thickness = 2.0
		end)
		cardBtn.MouseLeave:Connect(function()
			TweenService:Create(cScale, hoverInfo, { Scale = 1.0 }):Play()
			TweenService:Create(cardBtn, hoverInfo, { Position = UDim2.fromScale(0.5, 0.5) }):Play()
			cStroke.Color = restStrokeColor
			cStroke.Thickness = 1.6
			cStroke.Transparency = 0.16
			innerStroke.Transparency = 0.72
			ctaStroke.Color = Color3.fromRGB(245, 204, 86)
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
	table.clear(prepUnitCards); table.clear(hotbarSlotsUI); table.clear(guideTabButtons); table.clear(guideTabPages); table.clear(bagFilterBtns); table.clear(panelScales)
	table.clear(cachedActiveBuffIds); cachedActiveBuffSig = ""; buffDrawerOpen = false

	screenGui = Instance.new("ScreenGui"); screenGui.Name = "PrototypeCh1HUD"; screenGui.IgnoreGuiInset = true; screenGui.ResetOnSpawn = false; screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; screenGui.DisplayOrder = 40; screenGui.Parent = playerGui
	local rootLayer = Instance.new("Frame"); rootLayer.Size = UDim2.fromScale(1, 1); rootLayer.BackgroundTransparency = 1; rootLayer.Parent = screenGui
	if Workspace.CurrentCamera then Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale) end

	arenaRoot = Instance.new("Frame"); arenaRoot.Name = "InArenaHUD"; arenaRoot.Size = UDim2.fromScale(1, 1); arenaRoot.BackgroundTransparency = 1; arenaRoot.Visible = false; arenaRoot.Parent = rootLayer

	-- 1) TOP-CENTER COMPACT STAGE BAR (SLEEK OBSIDIAN-GLASS PILL AT Y = 8!)
	local stageBar = Instance.new("Frame"); stageBar.Name = "TopStageBar"; stageBar.AnchorPoint = Vector2.new(0.5, 0); stageBar.Position = UDim2.new(0.5, 0, 0, 8); stageBar.Size = UDim2.fromOffset(0, 40); stageBar.AutomaticSize = Enum.AutomaticSize.X
	stageBar.BackgroundColor3 = Color3.fromRGB(13, 18, 28); stageBar.BackgroundTransparency = 0.08; stageBar.BorderSizePixel = 0; stageBar.ZIndex = 20; stageBar.Parent = arenaRoot
	addCorner(stageBar, UDim.new(0, 10)); addStroke(stageBar, Color3.fromRGB(244, 198, 86), 1.5, 0.15); addGrad(stageBar, Color3.fromRGB(22, 30, 46), Color3.fromRGB(11, 15, 24), 90); attachScale(stageBar)
	local sbConstraint = Instance.new("UISizeConstraint"); sbConstraint.MinSize = Vector2.new(300, 40); sbConstraint.MaxSize = Vector2.new(380, 40); sbConstraint.Parent = stageBar
	local sbPad = Instance.new("UIPadding"); sbPad.PaddingLeft = UDim.new(0, 14); sbPad.PaddingRight = UDim.new(0, 12); sbPad.Parent = stageBar
	local sbLayout = Instance.new("UIListLayout"); sbLayout.FillDirection = Enum.FillDirection.Horizontal; sbLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center; sbLayout.VerticalAlignment = Enum.VerticalAlignment.Center; sbLayout.Padding = UDim.new(0, 9); sbLayout.SortOrder = Enum.SortOrder.LayoutOrder; sbLayout.Parent = stageBar

	local diamondWrap = Instance.new("Frame"); diamondWrap.LayoutOrder = 1; diamondWrap.Size = UDim2.fromOffset(12, 12); diamondWrap.BackgroundTransparency = 1; diamondWrap.Parent = stageBar
	mkPartUI(diamondWrap, UDim2.fromOffset(8, 8), UDim2.fromScale(0.5, 0.5), THEME.Gold, 45, 0, UDim.new(0, 2), 21)

	stageTitleLbl = Instance.new("TextLabel"); stageTitleLbl.LayoutOrder = 2; stageTitleLbl.Size = UDim2.fromOffset(0, 24); stageTitleLbl.AutomaticSize = Enum.AutomaticSize.X; stageTitleLbl.BackgroundTransparency = 1
	stageTitleLbl.FontFace = FONT_BLACK; stageTitleLbl.TextSize = 14; stageTitleLbl.TextColor3 = THEME.Gold; stageTitleLbl.Text = "TẦNG 1 • ĐỢT 1/5"; stageTitleLbl.ZIndex = 21; stageTitleLbl.Parent = stageBar

	local divider = Instance.new("Frame"); divider.LayoutOrder = 3; divider.Size = UDim2.fromOffset(1, 18); divider.BackgroundColor3 = Color3.new(1, 1, 1); divider.BackgroundTransparency = 0.80; divider.BorderSizePixel = 0; divider.ZIndex = 21; divider.Parent = stageBar

	phaseBadgeLbl = Instance.new("TextLabel"); phaseBadgeLbl.LayoutOrder = 4; phaseBadgeLbl.Size = UDim2.fromOffset(0, 22); phaseBadgeLbl.AutomaticSize = Enum.AutomaticSize.X
	phaseBadgeLbl.BackgroundColor3 = Color3.fromRGB(22, 128, 178); phaseBadgeLbl.BackgroundTransparency = 0.14; phaseBadgeLbl.BorderSizePixel = 0; phaseBadgeLbl.FontFace = FONT_BLACK; phaseBadgeLbl.TextSize = 11; phaseBadgeLbl.TextColor3 = Color3.fromRGB(240, 248, 255); phaseBadgeLbl.Text = "CHUẨN BỊ"; phaseBadgeLbl.ZIndex = 21; phaseBadgeLbl.Parent = stageBar
	addCorner(phaseBadgeLbl, UDim.new(1, 0)); addStroke(phaseBadgeLbl, THEME.BorderCyan, 1.0, 0.35)
	local pbPad = Instance.new("UIPadding"); pbPad.PaddingLeft = UDim.new(0, 9); pbPad.PaddingRight = UDim.new(0, 9); pbPad.Parent = phaseBadgeLbl

	clockChipLbl = Instance.new("TextLabel"); clockChipLbl.LayoutOrder = 5; clockChipLbl.Size = UDim2.fromOffset(48, 22); clockChipLbl.BackgroundColor3 = Color3.fromRGB(20, 26, 40); clockChipLbl.BackgroundTransparency = 0.18; clockChipLbl.BorderSizePixel = 0
	clockChipLbl.FontFace = FONT_BOLD; clockChipLbl.TextSize = 12; clockChipLbl.TextColor3 = THEME.Gold; clockChipLbl.Text = "00:00"; clockChipLbl.ZIndex = 21; clockChipLbl.Parent = stageBar
	addCorner(clockChipLbl, UDim.new(1, 0)); addStroke(clockChipLbl, THEME.BorderGold, 1.0, 0.35)

	-- 2) TOP-RIGHT UTILITY STRIP (FLUSH TO TOP-RIGHT CORNER AT Y = 8, ZERO CLIPPING!)
	topRightStrip = Instance.new("Frame"); topRightStrip.Name = "TopRightUtilityStrip"; topRightStrip.AnchorPoint = Vector2.new(1, 0); topRightStrip.Position = UDim2.new(1, -10, 0, 8); topRightStrip.Size = UDim2.fromOffset(0, 32); topRightStrip.AutomaticSize = Enum.AutomaticSize.X; topRightStrip.BackgroundTransparency = 1; topRightStrip.ZIndex = 22; topRightStrip.Parent = arenaRoot; attachScale(topRightStrip)
	local trL = Instance.new("UIListLayout"); trL.FillDirection = Enum.FillDirection.Horizontal; trL.HorizontalAlignment = Enum.HorizontalAlignment.Right; trL.VerticalAlignment = Enum.VerticalAlignment.Center; trL.Padding = UDim.new(0, 6); trL.SortOrder = Enum.SortOrder.LayoutOrder; trL.Parent = topRightStrip
	local function mkTopPill(ord: number, w: number, text: string, bgC: Color3, strC: Color3, fn: () -> ())
		local b = Instance.new("TextButton"); b.LayoutOrder = ord; b.Size = UDim2.fromOffset(w, 30); b.BackgroundColor3 = bgC; b.BackgroundTransparency = 0.12; b.BorderSizePixel = 0; b.Text = ""; b.AutoButtonColor = false; b.Parent = topRightStrip
		addCorner(b, UDim.new(0, 8)); local st = addStroke(b, strC, 1.2, 0.25)
		local lbl = Instance.new("TextLabel"); lbl.Size = UDim2.fromScale(1, 1); lbl.BackgroundTransparency = 1; lbl.FontFace = FONT_BOLD; lbl.TextSize = 11; lbl.TextColor3 = Color3.fromRGB(242, 246, 255); lbl.Text = text; lbl.ZIndex = 4; lbl.Parent = b
		local hInfo = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		b.MouseEnter:Connect(function()
			TweenService:Create(b, hInfo, { BackgroundColor3 = bgC:Lerp(Color3.new(1, 1, 1), 0.14), BackgroundTransparency = 0.04 }):Play()
			st.Transparency = 0.05
		end)
		b.MouseLeave:Connect(function()
			TweenService:Create(b, hInfo, { BackgroundColor3 = bgC, BackgroundTransparency = 0.12 }):Play()
			st.Transparency = 0.25
		end)
		b.Activated:Connect(fn)
	end
	mkTopPill(1, 74, "🗺 TẦNG", Color3.fromRGB(48, 36, 14), THEME.BorderGold, function()
		if callbacks.OnOpenFloorSelector then callbacks.OnOpenFloorSelector() else ProtoHUD.ShowFloorSelector(nil) end
	end)
	mkTopPill(2, 96, "? Hướng dẫn", Color3.fromRGB(16, 36, 54), THEME.BorderCyan, function() ProtoHUD.ToggleGuide() end)
	mkTopPill(3, 84, "⚙ Cài đặt", Color3.fromRGB(22, 28, 40), THEME.Border, function()
		if UIComponents and type(UIComponents.ToggleModal) == "function" then pcall(UIComponents.ToggleModal, "Settings") end
	end)
	mkTopPill(4, 72, "🚪 Rời", Color3.fromRGB(54, 18, 22), Color3.fromRGB(248, 118, 112), function() callbacks.OnReturnLobby() end)

	-- Slim Boss HP Bar (Wave 5 ONLY: Y = 56, directly below TopStageBar)
	bossBarFrame = Instance.new("Frame"); bossBarFrame.Name = "TopBossHPBar"; bossBarFrame.AnchorPoint = Vector2.new(0.5, 0); bossBarFrame.Position = UDim2.new(0.5, 0, 0, 56); bossBarFrame.Size = UDim2.fromOffset(350, 24); bossBarFrame.BackgroundColor3 = THEME.Surface; bossBarFrame.BackgroundTransparency = 0.12; bossBarFrame.BorderSizePixel = 0; bossBarFrame.Visible = false; bossBarFrame.Parent = arenaRoot; addCorner(bossBarFrame, UDim.new(0, 6)); addStroke(bossBarFrame, THEME.BorderGold, 1.5, 0.08); attachScale(bossBarFrame)
	local bTrack = Instance.new("Frame"); bTrack.Position = UDim2.fromOffset(3, 3); bTrack.Size = UDim2.new(1, -6, 1, -6); bTrack.BackgroundColor3 = Color3.fromRGB(16, 10, 12); bTrack.BorderSizePixel = 0; bTrack.ClipsDescendants = true; bTrack.Parent = bossBarFrame; addCorner(bTrack, UDim.new(0, 4))
	bossHPFill = Instance.new("Frame"); bossHPFill.Size = UDim2.fromScale(1, 1); bossHPFill.BackgroundColor3 = Color3.fromRGB(220, 38, 38); bossHPFill.BorderSizePixel = 0; bossHPFill.Parent = bTrack
	bossHPText = Instance.new("TextLabel"); bossHPText.Size = UDim2.fromScale(1, 1); bossHPText.BackgroundTransparency = 1; bossHPText.FontFace = FONT_BOLD; bossHPText.TextSize = 12; bossHPText.TextColor3 = Color3.new(1, 1, 1); bossHPText.TextStrokeTransparency = 0.3; bossHPText.ZIndex = 2; bossHPText.Parent = bTrack

	-- PHASE 3: TOP-LEFT DOCKED TUTORIAL CARD (ZERO CENTER SCREEN CLUTTER! 100% CLEAR ARENA!)
	tutorialStrip = Instance.new("Frame"); tutorialStrip.Name = "NoviceTutorialStrip"; tutorialStrip.AnchorPoint = Vector2.new(0, 0); tutorialStrip.Position = UDim2.new(0, 14, 0, 58); tutorialStrip.Size = UDim2.fromOffset(330, 74)
	tutorialStrip.BackgroundColor3 = Color3.fromRGB(16, 22, 34); tutorialStrip.BackgroundTransparency = 0.08; tutorialStrip.BorderSizePixel = 0; tutorialStrip.Visible = false; tutorialStrip.ZIndex = 24; tutorialStrip.Parent = arenaRoot
	addCorner(tutorialStrip, UDim.new(0, 10)); tutorialStroke = addStroke(tutorialStrip, THEME.Gold, 1.8, 0.06); attachScale(tutorialStrip)
	-- Top header row (22px): Step Pill + Paused Pill + Skip Button
	tutorialStepBadgeLbl = Instance.new("TextLabel"); tutorialStepBadgeLbl.Position = UDim2.fromOffset(8, 6); tutorialStepBadgeLbl.Size = UDim2.fromOffset(116, 20)
	tutorialStepBadgeLbl.BackgroundColor3 = THEME.Gold; tutorialStepBadgeLbl.BorderSizePixel = 0; tutorialStepBadgeLbl.FontFace = FONT_BLACK; tutorialStepBadgeLbl.TextSize = 11; tutorialStepBadgeLbl.TextColor3 = Color3.fromRGB(16, 18, 26); tutorialStepBadgeLbl.Text = "HƯỚNG DẪN 1/9"; tutorialStepBadgeLbl.Parent = tutorialStrip
	addCorner(tutorialStepBadgeLbl, UDim.new(0, 5))
	tutorialPausedPill = Instance.new("TextLabel"); tutorialPausedPill.Position = UDim2.fromOffset(130, 6); tutorialPausedPill.Size = UDim2.fromOffset(92, 20)
	tutorialPausedPill.BackgroundColor3 = Color3.fromRGB(22, 92, 134); tutorialPausedPill.BorderSizePixel = 0; tutorialPausedPill.FontFace = FONT_BLACK; tutorialPausedPill.TextSize = 10; tutorialPausedPill.TextColor3 = Color3.fromRGB(224, 248, 255); tutorialPausedPill.Text = "⏸ TẠM DỪNG"; tutorialPausedPill.Visible = false; tutorialPausedPill.Parent = tutorialStrip
	addCorner(tutorialPausedPill, UDim.new(0, 5)); addStroke(tutorialPausedPill, THEME.BorderCyan, 1.0, 0.2)
	local btnSkip = Instance.new("TextButton"); btnSkip.AnchorPoint = Vector2.new(1, 0); btnSkip.Position = UDim2.new(1, -8, 0, 6); btnSkip.Size = UDim2.fromOffset(58, 20); btnSkip.BackgroundColor3 = THEME.SurfaceElevated; btnSkip.BorderSizePixel = 0; btnSkip.FontFace = FONT_BOLD; btnSkip.TextSize = 10; btnSkip.TextColor3 = THEME.TextMuted; btnSkip.Text = "Bỏ qua"; btnSkip.Parent = tutorialStrip; addCorner(btnSkip, UDim.new(0, 5)); addStroke(btnSkip, THEME.Border, 1.0, 0.25)
	btnSkip.Activated:Connect(function()
		tutorialActiveFlag = false; tutorialPausedFlag = false; tutorialStrip.Visible = false; tutorialArrowFrame.Visible = false; bossSlamCallout.Visible = false
		if spotlightHalo then spotlightHalo.Visible = false end
		if tetherGuideLayer then tetherGuideLayer.Visible = false end
		updateElementalLegendVisibility()
		if callbacks.OnSkipTutorial then callbacks.OnSkipTutorial() end
	end)
	-- Body (44px): Crisp 14px bright white wrapped text
	tutorialTextLbl = Instance.new("TextLabel"); tutorialTextLbl.Position = UDim2.fromOffset(10, 28); tutorialTextLbl.Size = UDim2.new(1, -20, 0, 42); tutorialTextLbl.BackgroundTransparency = 1; tutorialTextLbl.FontFace = FONT_BOLD; tutorialTextLbl.TextSize = 14; tutorialTextLbl.TextWrapped = true; tutorialTextLbl.TextXAlignment = Enum.TextXAlignment.Left; tutorialTextLbl.TextYAlignment = Enum.TextYAlignment.Top; tutorialTextLbl.TextColor3 = Color3.new(1, 1, 1); tutorialTextLbl.TextStrokeTransparency = 0.25; tutorialTextLbl.Text = ""; tutorialTextLbl.Parent = tutorialStrip

	-- PIXEL-EXACT GOLDEN SPOTLIGHT HALO & BOUNCING POINTER ARROW (NO UIScale -> 1:1 Screen Pixels!)
	spotlightHalo = Instance.new("Frame"); spotlightHalo.Name = "TutorialSpotlightHalo"; spotlightHalo.BackgroundTransparency = 1; spotlightHalo.BorderSizePixel = 0; spotlightHalo.Visible = false; spotlightHalo.ZIndex = 48; spotlightHalo.Parent = arenaRoot
	addCorner(spotlightHalo, UDim.new(0, 10)); spotlightStroke = addStroke(spotlightHalo, Color3.fromRGB(255, 224, 72), 3.2, 0)

	tutorialArrowFrame = Instance.new("Frame"); tutorialArrowFrame.Name = "TutorialBouncingArrow"; tutorialArrowFrame.AnchorPoint = Vector2.new(0.5, 1); tutorialArrowFrame.Size = UDim2.fromOffset(156, 52); tutorialArrowFrame.BackgroundTransparency = 1; tutorialArrowFrame.Visible = false; tutorialArrowFrame.ZIndex = 49; tutorialArrowFrame.Parent = arenaRoot
	local arrowPill = Instance.new("Frame"); arrowPill.AnchorPoint = Vector2.new(0.5, 0); arrowPill.Position = UDim2.new(0.5, 0, 0, 0); arrowPill.Size = UDim2.fromOffset(152, 28); arrowPill.BackgroundColor3 = Color3.fromRGB(36, 26, 8); arrowPill.BackgroundTransparency = 0.04; arrowPill.BorderSizePixel = 0; arrowPill.ZIndex = 49; arrowPill.Parent = tutorialArrowFrame
	addCorner(arrowPill, UDim.new(0, 7)); addStroke(arrowPill, Color3.fromRGB(255, 224, 86), 2.2, 0)
	tutorialArrowLbl = Instance.new("TextLabel"); tutorialArrowLbl.Size = UDim2.fromScale(1, 1); tutorialArrowLbl.BackgroundTransparency = 1; tutorialArrowLbl.FontFace = FONT_BLACK; tutorialArrowLbl.TextSize = 13; tutorialArrowLbl.TextColor3 = Color3.fromRGB(255, 240, 148); tutorialArrowLbl.TextStrokeTransparency = 0.2; tutorialArrowLbl.Text = "BẤM VÀO ĐÂY!"; tutorialArrowLbl.ZIndex = 50; tutorialArrowLbl.Parent = arrowPill
	mkPartUI(tutorialArrowFrame, UDim2.fromOffset(10, 14), UDim2.new(0.5, 0, 0, 34), Color3.fromRGB(255, 214, 68), 0, 0, UDim.new(0, 2), 49)
	mkPartUI(tutorialArrowFrame, UDim2.fromOffset(15, 15), UDim2.new(0.5, 0, 0, 42), Color3.fromRGB(255, 232, 112), 45, 0, UDim.new(0, 2), 49)
	mkPartUI(tutorialArrowFrame, UDim2.fromOffset(20, 6), UDim2.new(0.5, 0, 0, 38), Color3.fromRGB(255, 214, 68), 0, 0, UDim.new(0, 2), 50)

	-- 2D SCREEN-SPACE ANIMATED ENERGY TETHER DRAG GUIDE (STEP 7)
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
	addCorner(bossSlamCallout, UDim.new(0, 9)); addStroke(bossSlamCallout, THEME.Gold, 2.4, 0); attachScale(bossSlamCallout)
	local bscL = Instance.new("TextLabel"); bscL.Size = UDim2.fromScale(1, 1); bscL.BackgroundTransparency = 1; bscL.FontFace = FONT_BLACK; bscL.TextSize = 16; bscL.TextColor3 = Color3.new(1, 1, 1); bscL.TextStrokeTransparency = 0.2; bscL.Text = "▲ BẤM [SPACE] NHẢY QUA VÒNG ĐỎ! ▲"; bscL.Parent = bossSlamCallout

	-- 3) MID-LEFT DEPLOYED SQUAD PANEL (ĐỘI HÌNH (X/2))
	midLeftContainer = Instance.new("Frame"); midLeftContainer.Name = "MidLeftDeployedSquad"; midLeftContainer.AnchorPoint = Vector2.new(0, 0.5); midLeftContainer.Position = UDim2.new(0, 14, 0.48, 0); midLeftContainer.Size = UDim2.fromOffset(178, 166); midLeftContainer.BackgroundTransparency = 1; midLeftContainer.Parent = arenaRoot; attachScale(midLeftContainer)
	local sqHdr = Instance.new("Frame"); sqHdr.Size = UDim2.fromOffset(174, 24); sqHdr.BackgroundColor3 = THEME.Surface; sqHdr.BackgroundTransparency = 0.14; sqHdr.BorderSizePixel = 0; sqHdr.Parent = midLeftContainer; addCorner(sqHdr, UDim.new(0, 6)); addStroke(sqHdr, THEME.BorderGold, 1.3, 0.2)
	squadHeaderLbl = Instance.new("TextLabel"); squadHeaderLbl.Size = UDim2.fromScale(1, 1); squadHeaderLbl.BackgroundTransparency = 1; squadHeaderLbl.FontFace = FONT_BLACK; squadHeaderLbl.TextSize = 12; squadHeaderLbl.TextColor3 = THEME.Gold; squadHeaderLbl.Text = "ĐỘI HÌNH (2/2)"; squadHeaderLbl.Parent = sqHdr
	midLeftUnitsFrame = Instance.new("Frame"); midLeftUnitsFrame.Position = UDim2.fromOffset(0, 30); midLeftUnitsFrame.Size = UDim2.fromOffset(178, 136); midLeftUnitsFrame.BackgroundTransparency = 1; midLeftUnitsFrame.Parent = midLeftContainer
	local ul = Instance.new("UIListLayout"); ul.FillDirection = Enum.FillDirection.Vertical; ul.Padding = UDim.new(0, 8); ul.SortOrder = Enum.SortOrder.LayoutOrder; ul.Parent = midLeftUnitsFrame

	-- 4) BOTTOM-LEFT PREP CLUSTER: GOLDEN TÚI TƯỚNG (Prep) + [✦ BUFF (N)] ACTIVE BUFFS BUTTON (Prep/RaidBurn)
	local blCluster = Instance.new("Frame"); blCluster.Name = "BottomLeftPrepCluster"; blCluster.AnchorPoint = Vector2.new(0, 1); blCluster.Position = UDim2.new(0, 14, 1, -12); blCluster.Size = UDim2.fromOffset(0, 54); blCluster.AutomaticSize = Enum.AutomaticSize.X; blCluster.BackgroundTransparency = 1; blCluster.ZIndex = 18; blCluster.Parent = arenaRoot; attachScale(blCluster)
	local blLayout = Instance.new("UIListLayout"); blLayout.FillDirection = Enum.FillDirection.Horizontal; blLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left; blLayout.VerticalAlignment = Enum.VerticalAlignment.Center; blLayout.Padding = UDim.new(0, 8); blLayout.SortOrder = Enum.SortOrder.LayoutOrder; blLayout.Parent = blCluster

	btnUnitBag = Instance.new("TextButton"); btnUnitBag.Name = "OpenUnitBagBtn"; btnUnitBag.LayoutOrder = 1; btnUnitBag.Size = UDim2.fromOffset(168, 54)
	btnUnitBag.BackgroundColor3 = Color3.fromRGB(196, 142, 34); btnUnitBag.BorderSizePixel = 0; btnUnitBag.Text = ""; btnUnitBag.AutoButtonColor = false; btnUnitBag.ZIndex = 18; btnUnitBag.Parent = blCluster
	addCorner(btnUnitBag, UDim.new(0, 10)); addStroke(btnUnitBag, Color3.fromRGB(255, 232, 134), 2.2, 0.04); addGrad(btnUnitBag, Color3.fromRGB(238, 184, 62), Color3.fromRGB(142, 92, 18))
	local bagIc = Instance.new("Frame"); bagIc.Position = UDim2.fromOffset(10, 11); bagIc.Size = UDim2.fromOffset(32, 32); bagIc.BackgroundTransparency = 1; bagIc.Parent = btnUnitBag
	buildBackpackIcon(bagIc, Color3.fromRGB(142, 78, 22))
	local bagTxt = Instance.new("TextLabel"); bagTxt.Position = UDim2.fromOffset(48, 8); bagTxt.Size = UDim2.new(1, -54, 0, 20); bagTxt.BackgroundTransparency = 1; bagTxt.FontFace = FONT_BLACK; bagTxt.TextSize = 15; bagTxt.TextXAlignment = Enum.TextXAlignment.Left; bagTxt.TextColor3 = Color3.new(1, 1, 1); bagTxt.TextStrokeTransparency = 0.35; bagTxt.Text = "TÚI TƯỚNG"; bagTxt.Parent = btnUnitBag
	btnUnitBagSubLbl = Instance.new("TextLabel"); btnUnitBagSubLbl.Position = UDim2.fromOffset(48, 28); btnUnitBagSubLbl.Size = UDim2.new(1, -54, 0, 18); btnUnitBagSubLbl.BackgroundTransparency = 1; btnUnitBagSubLbl.FontFace = FONT_BOLD; btnUnitBagSubLbl.TextSize = 12; btnUnitBagSubLbl.TextXAlignment = Enum.TextXAlignment.Left; btnUnitBagSubLbl.TextColor3 = Color3.fromRGB(255, 246, 198); btnUnitBagSubLbl.Text = "(2/2)"; btnUnitBagSubLbl.Parent = btnUnitBag
	btnUnitBag.Activated:Connect(function() ProtoHUD.ToggleBag() end)

	prepBuffBtn = Instance.new("TextButton"); prepBuffBtn.Name = "PrepActiveBuffsBtn"; prepBuffBtn.LayoutOrder = 2; prepBuffBtn.Size = UDim2.fromOffset(116, 54)
	prepBuffBtn.BackgroundColor3 = Color3.fromRGB(17, 23, 36); prepBuffBtn.BorderSizePixel = 0; prepBuffBtn.Text = ""; prepBuffBtn.AutoButtonColor = false; prepBuffBtn.ZIndex = 18; prepBuffBtn.Parent = blCluster
	addCorner(prepBuffBtn, UDim.new(0, 10)); prepBuffStroke = addStroke(prepBuffBtn, Color3.fromRGB(235, 188, 62), 1.5, 0.12); addGrad(prepBuffBtn, Color3.fromRGB(28, 36, 56), Color3.fromRGB(13, 19, 32), 90)
	local pBuffIc = Instance.new("Frame"); pBuffIc.AnchorPoint = Vector2.new(0, 0.5); pBuffIc.Position = UDim2.new(0, 8, 0.5, 0); pBuffIc.Size = UDim2.fromOffset(22, 22); pBuffIc.BackgroundTransparency = 1; pBuffIc.Parent = prepBuffBtn
	buildTacticalIcon(pBuffIc, "BUFF", Color3.fromRGB(255, 214, 88))
	prepBuffLbl = Instance.new("TextLabel"); prepBuffLbl.Position = UDim2.fromOffset(32, 0); prepBuffLbl.Size = UDim2.new(1, -38, 1, 0); prepBuffLbl.BackgroundTransparency = 1; prepBuffLbl.FontFace = FONT_BLACK; prepBuffLbl.TextSize = 12; prepBuffLbl.TextXAlignment = Enum.TextXAlignment.Left; prepBuffLbl.TextColor3 = Color3.fromRGB(255, 214, 88); prepBuffLbl.Text = "BUFF (0)"; prepBuffLbl.Parent = prepBuffBtn
	prepBuffBtn.Activated:Connect(function() ProtoHUD.ToggleBuffDrawer() end)

	-- 4B) BOTTOM-CENTER ELEMENTAL HOTBAR + TACTICAL DOCK (COMBAT PHASE ONLY!)
	elementalLegendStrip = Instance.new("Frame"); elementalLegendStrip.Name = "ElementalLegendStrip"; elementalLegendStrip.AnchorPoint = Vector2.new(0.5, 1); elementalLegendStrip.Position = UDim2.new(0.5, 0, 1, -92); elementalLegendStrip.Size = UDim2.fromOffset(0, 28); elementalLegendStrip.AutomaticSize = Enum.AutomaticSize.X
	elementalLegendStrip.BackgroundColor3 = Color3.fromRGB(12, 16, 26); elementalLegendStrip.BackgroundTransparency = 0.08; elementalLegendStrip.BorderSizePixel = 0; elementalLegendStrip.Visible = false; elementalLegendStrip.ZIndex = 25; elementalLegendStrip.Parent = arenaRoot
	addCorner(elementalLegendStrip, UDim.new(0, 8)); addStroke(elementalLegendStrip, THEME.BorderGold, 1.2, 0.25); attachScale(elementalLegendStrip)
	local elPad = Instance.new("UIPadding"); elPad.PaddingLeft = UDim.new(0, 10); elPad.PaddingRight = UDim.new(0, 10); elPad.Parent = elementalLegendStrip
	local elLayout = Instance.new("UIListLayout"); elLayout.FillDirection = Enum.FillDirection.Horizontal; elLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center; elLayout.VerticalAlignment = Enum.VerticalAlignment.Center; elLayout.Padding = UDim.new(0, 10); elLayout.SortOrder = Enum.SortOrder.LayoutOrder; elLayout.Parent = elementalLegendStrip
	for idx, item in ipairs({
		{ Text = "🔥 LỬA: Đốt địch 3x3 • Giải Băng team", Col = Color3.fromRGB(255, 152, 76) },
		{ Text = "❄ BĂNG: Đóng băng địch • Dập Cháy team", Col = Color3.fromRGB(118, 224, 255) },
		{ Text = "💚 HỒI: Hồi HP/Mana • Giải Choáng team", Col = Color3.fromRGB(98, 242, 146) },
	}) do
		local chip = Instance.new("TextLabel"); chip.LayoutOrder = idx; chip.Size = UDim2.fromOffset(0, 22); chip.AutomaticSize = Enum.AutomaticSize.X; chip.BackgroundTransparency = 1
		chip.FontFace = FONT_BOLD; chip.TextSize = 11; chip.TextColor3 = item.Col; chip.Text = item.Text; chip.ZIndex = 26; chip.Parent = elementalLegendStrip
	end

	tooltipBar = Instance.new("Frame"); tooltipBar.Name = "HotbarTooltip"; tooltipBar.AnchorPoint = Vector2.new(0.5, 1); tooltipBar.Position = UDim2.new(0.5, 0, 1, -94); tooltipBar.Size = UDim2.fromOffset(460, 26); tooltipBar.BackgroundColor3 = Color3.fromRGB(14, 18, 26); tooltipBar.BackgroundTransparency = 0.08; tooltipBar.BorderSizePixel = 0; tooltipBar.Visible = false; tooltipBar.ZIndex = 26; tooltipBar.Parent = arenaRoot
	addCorner(tooltipBar, THEME.RadiusSmall); addStroke(tooltipBar, THEME.BorderGold, 1.2, 0.15); attachScale(tooltipBar)
	tooltipLbl = Instance.new("TextLabel"); tooltipLbl.Size = UDim2.new(1, -14, 1, 0); tooltipLbl.Position = UDim2.fromOffset(7, 0); tooltipLbl.BackgroundTransparency = 1; tooltipLbl.FontFace = FONT_BOLD; tooltipLbl.TextSize = 11; tooltipLbl.TextColor3 = THEME.Text; tooltipLbl.TextTruncate = Enum.TextTruncate.AtEnd; tooltipLbl.Parent = tooltipBar

	combatDock = Instance.new("Frame"); combatDock.Name = "CombatElementalDock"; combatDock.AnchorPoint = Vector2.new(0.5, 1); combatDock.Position = UDim2.new(0.5, 0, 1, -12); combatDock.Size = UDim2.fromOffset(458, 74)
	combatDock.BackgroundColor3 = THEME.Surface; combatDock.BackgroundTransparency = 0.14; combatDock.BorderSizePixel = 0; combatDock.Visible = false; combatDock.Parent = arenaRoot
	addCorner(combatDock, THEME.RadiusPanel); addStroke(combatDock, THEME.Border, 1.6, 0.12); addGrad(combatDock, Color3.fromRGB(24, 30, 42), Color3.fromRGB(14, 18, 26)); attachScale(combatDock)
	local dl = Instance.new("UIListLayout"); dl.FillDirection = Enum.FillDirection.Horizontal; dl.HorizontalAlignment = Enum.HorizontalAlignment.Center; dl.VerticalAlignment = Enum.VerticalAlignment.Center; dl.Padding = UDim.new(0, 7); dl.SortOrder = Enum.SortOrder.LayoutOrder; dl.Parent = combatDock

	for sIdx = 1, ProtoConfig.MAX_HOTBAR_SLOTS do
		local sb = Instance.new("TextButton"); sb.Name = "HotbarSlot_" .. tostring(sIdx); sb.LayoutOrder = sIdx; sb.Size = UDim2.fromOffset(68, 60)
		sb.BackgroundColor3 = Color3.fromRGB(14, 18, 26); sb.BorderSizePixel = 0; sb.Text = ""; sb.AutoButtonColor = false; sb.Parent = combatDock
		addCorner(sb, UDim.new(0, 8)); local ss = addStroke(sb, THEME.Border, 1.1, 0.45)
		local kl = Instance.new("TextLabel"); kl.Position = UDim2.fromOffset(3, 3); kl.Size = UDim2.fromOffset(15, 14); kl.BackgroundColor3 = Color3.fromRGB(26, 34, 48); kl.BorderSizePixel = 0; kl.FontFace = FONT_BLACK; kl.TextSize = 9; kl.TextColor3 = THEME.Gold; kl.Text = tostring(sIdx); kl.ZIndex = 10; kl.Parent = sb; addCorner(kl, UDim.new(0, 4))
		local icBox = Instance.new("Frame"); icBox.Name = "ElementIcon"; icBox.AnchorPoint = Vector2.new(0.5, 0); icBox.Position = UDim2.new(0.5, 0, 0, 2); icBox.Size = UDim2.fromOffset(42, 42); icBox.BackgroundTransparency = 1; icBox.Visible = false; icBox.ZIndex = 2; icBox.Parent = sb
		local rib = Instance.new("TextLabel"); rib.AnchorPoint = Vector2.new(0.5, 1); rib.Position = UDim2.new(0.5, 0, 1, -2); rib.Size = UDim2.new(1, -6, 0, 15); rib.BackgroundColor3 = THEME.SurfaceElevated; rib.BorderSizePixel = 0; rib.FontFace = FONT_BLACK; rib.TextSize = 10; rib.TextColor3 = Color3.new(1, 1, 1); rib.Visible = false; rib.ZIndex = 10; rib.Parent = sb; addCorner(rib, UDim.new(0, 4))
		local em = Instance.new("TextLabel"); em.Position = UDim2.fromOffset(4, 18); em.Size = UDim2.new(1, -8, 0, 36); em.BackgroundTransparency = 1; em.FontFace = FONT_BOLD; em.TextSize = 10; em.TextWrapped = true; em.TextColor3 = THEME.TextMuted; em.Text = "Ô trống"; em.Parent = sb
		sb.MouseEnter:Connect(function() hoveredSlot = sIdx; updateTooltip() end)
		sb.MouseLeave:Connect(function() if hoveredSlot == sIdx then hoveredSlot = nil; updateTooltip() end end)
		sb.Activated:Connect(function() if callbacks.OnClickHotbarSlot then callbacks.OnClickHotbarSlot(sIdx) end end)
		hotbarSlotsUI[sIdx] = { Btn = sb, Stroke = ss, IconContainer = icBox, Ribbon = rib, EmptyLbl = em, CurrentDropId = nil }
	end
	local div = Instance.new("Frame"); div.LayoutOrder = 4; div.Size = UDim2.fromOffset(2, 52); div.BackgroundColor3 = THEME.Border; div.BackgroundTransparency = 0.35; div.BorderSizePixel = 0; div.Parent = combatDock
	local function mkSqBtn(ord: number, iconKind: string, lblTxt: string, topC: Color3, botC: Color3, borderC: Color3, fn: () -> (), widthOpt: number?): (TextButton, TextLabel, UIStroke)
		local b = Instance.new("TextButton"); b.LayoutOrder = ord; b.Size = UDim2.fromOffset(widthOpt or 58, 60); b.BackgroundColor3 = topC; b.BorderSizePixel = 0; b.Text = ""; b.AutoButtonColor = false; b.Parent = combatDock
		addCorner(b, UDim.new(0, 8)); local st = addStroke(b, borderC, 1.5, 0.12); addGrad(b, topC, botC)
		local icFrame = Instance.new("Frame"); icFrame.AnchorPoint = Vector2.new(0.5, 0); icFrame.Position = UDim2.new(0.5, 0, 0, 6); icFrame.Size = UDim2.fromOffset(24, 24); icFrame.BackgroundTransparency = 1; icFrame.Parent = b
		buildTacticalIcon(icFrame, iconKind, borderC)
		local lb = Instance.new("TextLabel"); lb.Position = UDim2.fromOffset(2, 33); lb.Size = UDim2.new(1, -4, 0, 24); lb.BackgroundTransparency = 1; lb.FontFace = FONT_BLACK; lb.TextSize = 9; lb.TextWrapped = true; lb.TextColor3 = THEME.Text; lb.Text = lblTxt; lb.Parent = b
		b.Activated:Connect(function() if b.Active then fn() end end)
		return b, lb, st
	end
	btnBuff, btnBuffLbl, btnBuffStroke = mkSqBtn(5, "BUFF", "BUFF (0)", Color3.fromRGB(36, 30, 18), Color3.fromRGB(16, 19, 30), Color3.fromRGB(235, 188, 62), function() ProtoHUD.ToggleBuffDrawer() end, 74)
	btnBuff.Name = "ActiveBuffsViewerBtn"
	btnBuff.Active = true
	btnBuffLbl.TextColor3 = Color3.fromRGB(255, 214, 88)
	btnBuffLbl.TextSize = 10
	btnFlag, btnFlagLbl = mkSqBtn(6, "FLAG", "CỜ", Color3.fromRGB(26, 48, 86), Color3.fromRGB(16, 28, 52), Color3.fromRGB(92, 168, 255), function() callbacks.OnToggleTargetFlag() end)
	mkSqBtn(7, "RESET", "RESET", Color3.fromRGB(88, 26, 32), Color3.fromRGB(48, 14, 18), THEME.Danger, function() callbacks.OnReset() end)

	-- 4C) GLASSMORPHIC ACTIVE BUFFS DRAWER (ANCHORED DIRECTLY ABOVE combatDock)
	activeBuffsDrawer = Instance.new("Frame")
	activeBuffsDrawer.Name = "ActiveBuffsDrawer"
	activeBuffsDrawer.AnchorPoint = Vector2.new(0.5, 1)
	activeBuffsDrawer.Position = UDim2.new(0.5, 0, 1, -96)
	activeBuffsDrawer.Size = UDim2.fromOffset(446, 0)
	activeBuffsDrawer.AutomaticSize = Enum.AutomaticSize.Y
	activeBuffsDrawer.BackgroundColor3 = Color3.fromRGB(13, 19, 32)
	activeBuffsDrawer.BackgroundTransparency = 0.08
	activeBuffsDrawer.BorderSizePixel = 0
	activeBuffsDrawer.Visible = false
	activeBuffsDrawer.ZIndex = 34
	activeBuffsDrawer.Parent = arenaRoot
	addCorner(activeBuffsDrawer, UDim.new(0, 12))
	addStroke(activeBuffsDrawer, Color3.fromRGB(235, 188, 62), 1.4, 0.10)
	addGrad(activeBuffsDrawer, Color3.fromRGB(18, 26, 44), Color3.fromRGB(11, 16, 28), 90)
	attachScale(activeBuffsDrawer)
	local drawerConstraint = Instance.new("UISizeConstraint")
	drawerConstraint.MaxSize = Vector2.new(446, 260)
	drawerConstraint.Parent = activeBuffsDrawer
	local drawerLayout = Instance.new("UIListLayout")
	drawerLayout.FillDirection = Enum.FillDirection.Vertical
	drawerLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	drawerLayout.SortOrder = Enum.SortOrder.LayoutOrder
	drawerLayout.Parent = activeBuffsDrawer

	local drawerHeader = Instance.new("Frame")
	drawerHeader.Name = "Header"
	drawerHeader.LayoutOrder = 1
	drawerHeader.Size = UDim2.new(1, 0, 0, 38)
	drawerHeader.BackgroundTransparency = 1
	drawerHeader.ZIndex = 35
	drawerHeader.Parent = activeBuffsDrawer
	activeBuffsTitleLbl = Instance.new("TextLabel")
	activeBuffsTitleLbl.Position = UDim2.fromOffset(14, 0)
	activeBuffsTitleLbl.Size = UDim2.new(1, -56, 1, 0)
	activeBuffsTitleLbl.BackgroundTransparency = 1
	activeBuffsTitleLbl.FontFace = FONT_BLACK
	activeBuffsTitleLbl.TextSize = 13
	activeBuffsTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	activeBuffsTitleLbl.TextColor3 = Color3.fromRGB(255, 214, 88)
	activeBuffsTitleLbl.Text = "◆ BUFF ĐÃ CHỌN (0)"
	activeBuffsTitleLbl.ZIndex = 36
	activeBuffsTitleLbl.Parent = drawerHeader
	local btnCloseDrawer = Instance.new("TextButton")
	btnCloseDrawer.Name = "CloseBuffDrawerBtn"
	btnCloseDrawer.AnchorPoint = Vector2.new(1, 0.5)
	btnCloseDrawer.Position = UDim2.new(1, -8, 0.5, 0)
	btnCloseDrawer.Size = UDim2.fromOffset(30, 26)
	btnCloseDrawer.BackgroundColor3 = Color3.fromRGB(46, 24, 30)
	btnCloseDrawer.BorderSizePixel = 0
	btnCloseDrawer.FontFace = FONT_BLACK
	btnCloseDrawer.TextSize = 13
	btnCloseDrawer.TextColor3 = THEME.Text
	btnCloseDrawer.Text = "X"
	btnCloseDrawer.AutoButtonColor = false
	btnCloseDrawer.ZIndex = 36
	btnCloseDrawer.Parent = drawerHeader
	addCorner(btnCloseDrawer, UDim.new(0, 6))
	addStroke(btnCloseDrawer, Color3.fromRGB(239, 92, 92), 1.0, 0.30)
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
	drawerDiv.Size = UDim2.new(1, -24, 0, 1)
	drawerDiv.BackgroundColor3 = Color3.fromRGB(235, 188, 62)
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
	activeBuffsScroll.ScrollBarImageColor3 = Color3.fromRGB(235, 188, 62)
	activeBuffsScroll.CanvasSize = UDim2.fromOffset(0, 56)
	activeBuffsScroll.ClipsDescendants = true
	activeBuffsScroll.ZIndex = 35
	activeBuffsScroll.Parent = activeBuffsDrawer
	local dScrollPad = Instance.new("UIPadding")
	dScrollPad.PaddingTop = UDim.new(0, 8)
	dScrollPad.PaddingBottom = UDim.new(0, 8)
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
	activeBuffsEmptyLbl.Size = UDim2.new(1, -28, 0, 40)
	activeBuffsEmptyLbl.BackgroundTransparency = 1
	activeBuffsEmptyLbl.FontFace = FONT_MEDIUM
	activeBuffsEmptyLbl.TextSize = 12
	activeBuffsEmptyLbl.TextWrapped = true
	activeBuffsEmptyLbl.TextColor3 = Color3.fromRGB(148, 163, 184)
	activeBuffsEmptyLbl.Text = "Chưa chọn thẻ Buff nào • Vượt Đợt 2 & 4 để chọn Buff!"
	activeBuffsEmptyLbl.ZIndex = 36
	activeBuffsEmptyLbl.Parent = activeBuffsScroll

	-- 5) BOTTOM-RIGHT GLOSSY ACTION CLUSTER ([⚔ AUTO: BẬT] 114x54 + [▶ BẮT ĐẦU! (START)] 174x54)
	local brCluster = Instance.new("Frame"); brCluster.Name = "BottomRightActionCluster"; brCluster.AnchorPoint = Vector2.new(1, 1); brCluster.Position = UDim2.new(1, -14, 1, -12); brCluster.Size = UDim2.fromOffset(298, 54); brCluster.BackgroundTransparency = 1; brCluster.Parent = arenaRoot; attachScale(brCluster)
	local brL = Instance.new("UIListLayout"); brL.FillDirection = Enum.FillDirection.Horizontal; brL.HorizontalAlignment = Enum.HorizontalAlignment.Right; brL.VerticalAlignment = Enum.VerticalAlignment.Center; brL.Padding = UDim.new(0, 10); brL.SortOrder = Enum.SortOrder.LayoutOrder; brL.Parent = brCluster

	btnAuto = Instance.new("TextButton"); btnAuto.Name = "AutoToggleBtn"; btnAuto.LayoutOrder = 1; btnAuto.Size = UDim2.fromOffset(114, 54); btnAuto.BackgroundColor3 = Color3.fromRGB(24, 104, 142); btnAuto.BorderSizePixel = 0; btnAuto.Text = ""; btnAuto.AutoButtonColor = false; btnAuto.Parent = brCluster
	addCorner(btnAuto, UDim.new(0, 10)); addStroke(btnAuto, THEME.BorderCyan, 1.8, 0.08); addGrad(btnAuto, Color3.fromRGB(36, 146, 194), Color3.fromRGB(16, 66, 98))
	local autoIc = Instance.new("Frame"); autoIc.Position = UDim2.fromOffset(8, 15); autoIc.Size = UDim2.fromOffset(24, 24); autoIc.BackgroundTransparency = 1; autoIc.Parent = btnAuto; buildTacticalIcon(autoIc, "AUTO", THEME.BorderCyan)
	btnAutoLbl = Instance.new("TextLabel"); btnAutoLbl.Position = UDim2.fromOffset(36, 4); btnAutoLbl.Size = UDim2.new(1, -40, 1, -8); btnAutoLbl.BackgroundTransparency = 1; btnAutoLbl.FontFace = FONT_BLACK; btnAutoLbl.TextSize = 13; btnAutoLbl.TextWrapped = true; btnAutoLbl.TextColor3 = Color3.new(1, 1, 1); btnAutoLbl.Text = "AUTO:\nBẬT"; btnAutoLbl.Parent = btnAuto
	btnAuto.Activated:Connect(function() callbacks.OnToggleAuto() end)

	btnStart = Instance.new("TextButton"); btnStart.Name = "StartWaveBtn"; btnStart.LayoutOrder = 2; btnStart.Size = UDim2.fromOffset(174, 54); btnStart.BackgroundColor3 = Color3.fromRGB(34, 197, 94); btnStart.BorderSizePixel = 0; btnStart.Text = ""; btnStart.AutoButtonColor = false; btnStart.Parent = brCluster
	addCorner(btnStart, UDim.new(0, 10)); addStroke(btnStart, THEME.Gold, 2.2, 0.04); addGrad(btnStart, Color3.fromRGB(62, 232, 122), Color3.fromRGB(20, 144, 62))
	local stMain = Instance.new("TextLabel"); stMain.Position = UDim2.fromOffset(8, 6); stMain.Size = UDim2.new(1, -16, 0, 24); stMain.BackgroundTransparency = 1; stMain.FontFace = FONT_BLACK; stMain.TextSize = 18; stMain.TextColor3 = Color3.new(1, 1, 1); stMain.TextStrokeTransparency = 0.3; stMain.Text = "▶ BẮT ĐẦU!"; stMain.Parent = btnStart
	btnStartSubLbl = Instance.new("TextLabel"); btnStartSubLbl.Position = UDim2.fromOffset(8, 30); btnStartSubLbl.Size = UDim2.new(1, -16, 0, 16); btnStartSubLbl.BackgroundTransparency = 1; btnStartSubLbl.FontFace = FONT_BOLD; btnStartSubLbl.TextSize = 11; btnStartSubLbl.TextColor3 = Color3.fromRGB(224, 255, 232); btnStartSubLbl.Text = "(START)"; btnStartSubLbl.Parent = btnStart
	btnStart.Activated:Connect(function() if btnStart.Active then callbacks.OnStartRound() end end)

	-- FLOOR 2 SINGLE TANK BASTION PREP BAR (6,000 HP, UNREPAIRABLE — BOTTOM-CENTER)
	barricadePrepBar = Instance.new("Frame"); barricadePrepBar.Name = "Floor2BarricadePrepBar"; barricadePrepBar.AnchorPoint = Vector2.new(0.5, 1); barricadePrepBar.Position = UDim2.new(0.5, 0, 1, -12); barricadePrepBar.Size = UDim2.fromOffset(0, 54); barricadePrepBar.AutomaticSize = Enum.AutomaticSize.X
	barricadePrepBar.BackgroundColor3 = Color3.fromRGB(13, 19, 32); barricadePrepBar.BackgroundTransparency = 0.10; barricadePrepBar.BorderSizePixel = 0; barricadePrepBar.Visible = false; barricadePrepBar.ZIndex = 20; barricadePrepBar.Parent = arenaRoot
	addCorner(barricadePrepBar, UDim.new(0, 12)); addStroke(barricadePrepBar, THEME.BorderGold, 1.5, 0.16); attachScale(barricadePrepBar)
	local bpPad = Instance.new("UIPadding"); bpPad.PaddingLeft = UDim.new(0, 6); bpPad.PaddingRight = UDim.new(0, 6); bpPad.Parent = barricadePrepBar
	local bpLayout = Instance.new("UIListLayout"); bpLayout.FillDirection = Enum.FillDirection.Horizontal; bpLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center; bpLayout.VerticalAlignment = Enum.VerticalAlignment.Center; bpLayout.Padding = UDim.new(0, 8); bpLayout.SortOrder = Enum.SortOrder.LayoutOrder; bpLayout.Parent = barricadePrepBar

	btnBuildBarricade = Instance.new("TextButton"); btnBuildBarricade.Name = "BarricadeBuildBtn"; btnBuildBarricade.LayoutOrder = 1; btnBuildBarricade.Size = UDim2.fromOffset(0, 44); btnBuildBarricade.AutomaticSize = Enum.AutomaticSize.X
	btnBuildBarricade.BackgroundColor3 = Color3.fromRGB(22, 32, 50); btnBuildBarricade.BorderSizePixel = 0; btnBuildBarricade.Text = ""; btnBuildBarricade.AutoButtonColor = false; btnBuildBarricade.Parent = barricadePrepBar
	addCorner(btnBuildBarricade, UDim.new(0, 8)); btnBuildBarricadeStroke = addStroke(btnBuildBarricade, THEME.BorderGold, 1.5, 0.12)
	local bbbConstraint = Instance.new("UISizeConstraint"); bbbConstraint.MinSize = Vector2.new(214, 44); bbbConstraint.Parent = btnBuildBarricade
	local bbbPad = Instance.new("UIPadding"); bbbPad.PaddingLeft = UDim.new(0, 14); bbbPad.PaddingRight = UDim.new(0, 14); bbbPad.Parent = btnBuildBarricade
	btnBuildBarricadeLbl = Instance.new("TextLabel"); btnBuildBarricadeLbl.Size = UDim2.fromOffset(0, 44); btnBuildBarricadeLbl.AutomaticSize = Enum.AutomaticSize.X; btnBuildBarricadeLbl.BackgroundTransparency = 1; btnBuildBarricadeLbl.FontFace = FONT_BLACK; btnBuildBarricadeLbl.TextSize = 13; btnBuildBarricadeLbl.TextColor3 = THEME.Gold; btnBuildBarricadeLbl.Text = "🛡 ĐẶT RÀO TANK (0/1)"; btnBuildBarricadeLbl.Parent = btnBuildBarricade
	btnBuildBarricade.Activated:Connect(function() if callbacks.OnToggleBarricadeMode then callbacks.OnToggleBarricadeMode() end end)

	-- FLOOR 3 RAID BURN PHASE BOTTOM-CENTER BAR (HỎA CÔNG + SKIP-WAIT CTA)
	raidBurnStrip = Instance.new("Frame"); raidBurnStrip.Name = "Floor3RaidBurnStrip"; raidBurnStrip.AnchorPoint = Vector2.new(0.5, 1); raidBurnStrip.Position = UDim2.new(0.5, 0, 1, -16); raidBurnStrip.Size = UDim2.fromOffset(0, 50); raidBurnStrip.AutomaticSize = Enum.AutomaticSize.X
	raidBurnStrip.BackgroundColor3 = Color3.fromRGB(28, 14, 14); raidBurnStrip.BackgroundTransparency = 0.08; raidBurnStrip.BorderSizePixel = 0; raidBurnStrip.Visible = false; raidBurnStrip.ZIndex = 24; raidBurnStrip.Parent = arenaRoot
	addCorner(raidBurnStrip, UDim.new(0, 10)); addStroke(raidBurnStrip, Color3.fromRGB(255, 138, 42), 2.0, 0.08); addGrad(raidBurnStrip, Color3.fromRGB(48, 20, 16), Color3.fromRGB(22, 12, 14)); attachScale(raidBurnStrip)
	local rbPad = Instance.new("UIPadding"); rbPad.PaddingLeft = UDim.new(0, 14); rbPad.PaddingRight = UDim.new(0, 10); rbPad.Parent = raidBurnStrip
	local rbL = Instance.new("UIListLayout"); rbL.FillDirection = Enum.FillDirection.Horizontal; rbL.HorizontalAlignment = Enum.HorizontalAlignment.Center; rbL.VerticalAlignment = Enum.VerticalAlignment.Center; rbL.Padding = UDim.new(0, 12); rbL.SortOrder = Enum.SortOrder.LayoutOrder; rbL.Parent = raidBurnStrip
	raidBurnStatusLbl = Instance.new("TextLabel"); raidBurnStatusLbl.LayoutOrder = 1; raidBurnStatusLbl.Size = UDim2.fromOffset(0, 32); raidBurnStatusLbl.AutomaticSize = Enum.AutomaticSize.X; raidBurnStatusLbl.BackgroundTransparency = 1
	raidBurnStatusLbl.FontFace = FONT_BLACK; raidBurnStatusLbl.TextSize = 14; raidBurnStatusLbl.TextColor3 = Color3.fromRGB(255, 224, 118); raidBurnStatusLbl.Text = "🔥 HỎA CÔNG: Đốt căn cứ địch [E] (0/4) • Còn 22s"; raidBurnStatusLbl.Parent = raidBurnStrip
	local btnSkipBurn = Instance.new("TextButton"); btnSkipBurn.Name = "SkipBurnPhaseBtn"; btnSkipBurn.LayoutOrder = 2; btnSkipBurn.Size = UDim2.fromOffset(142, 34)
	btnSkipBurn.BackgroundColor3 = Color3.fromRGB(34, 178, 86); btnSkipBurn.BorderSizePixel = 0; btnSkipBurn.FontFace = FONT_BLACK; btnSkipBurn.TextSize = 13; btnSkipBurn.TextColor3 = Color3.new(1, 1, 1); btnSkipBurn.Text = "▶ VÀO ĐỢT TIẾP"; btnSkipBurn.AutoButtonColor = false; btnSkipBurn.Parent = raidBurnStrip
	addCorner(btnSkipBurn, UDim.new(0, 8)); addStroke(btnSkipBurn, THEME.Gold, 1.5, 0.1); addGrad(btnSkipBurn, Color3.fromRGB(56, 218, 114), Color3.fromRGB(22, 136, 58))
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

	-- 6) CENTER GLASSMORPHISM TÚI TƯỚNG MODAL (664x412, 4-COLUMN UR/SSR/SR/R GRID!)
	bagModalOverlay = Instance.new("Frame"); bagModalOverlay.Name = "UnitBagModalOverlay"; bagModalOverlay.Size = UDim2.fromScale(1, 1); bagModalOverlay.BackgroundColor3 = Color3.fromRGB(6, 10, 16); bagModalOverlay.BackgroundTransparency = 0.42; bagModalOverlay.Visible = false; bagModalOverlay.Active = true; bagModalOverlay.ZIndex = 35; bagModalOverlay.Parent = arenaRoot
	local bagPanel = Instance.new("Frame"); bagPanel.Name = "UnitBagGlassModal"; bagPanel.AnchorPoint = Vector2.new(0.5, 0.5); bagPanel.Position = UDim2.new(0.5, 0, 0.52, 0); bagPanel.Size = UDim2.fromOffset(664, 412)
	bagPanel.BackgroundColor3 = THEME.GlassBg; bagPanel.BackgroundTransparency = 0.08; bagPanel.BorderSizePixel = 0; bagPanel.ClipsDescendants = false; bagPanel.Parent = bagModalOverlay
	addCorner(bagPanel, UDim.new(0, 14)); addStroke(bagPanel, THEME.BorderCyan, 2.0, 0.10); addGrad(bagPanel, Color3.fromRGB(22, 34, 48), Color3.fromRGB(12, 18, 28)); attachScale(bagPanel)

	-- Breakout M Emblem + Slanted Gold Ribbon Header (pixel-identical to M INVENTORY / M STORE)
	local ribbonHeader = Instance.new("Frame"); ribbonHeader.Name = "RibbonHeader"; ribbonHeader.Position = UDim2.new(0, -10, 0, -24); ribbonHeader.Size = UDim2.fromOffset(296, 58); ribbonHeader.BackgroundTransparency = 1; ribbonHeader.ZIndex = 40; ribbonHeader.Parent = bagPanel
	local ribbonBanner = Instance.new("ImageLabel"); ribbonBanner.Name = "RibbonBanner"; ribbonBanner.Image = "rbxassetid://122807837992689"; ribbonBanner.ScaleType = Enum.ScaleType.Fit; ribbonBanner.BackgroundTransparency = 1; ribbonBanner.Position = UDim2.fromOffset(0, 0); ribbonBanner.Size = UDim2.fromScale(1, 1); ribbonBanner.ZIndex = 41; ribbonBanner.Parent = ribbonHeader
	addGrad(ribbonBanner, Color3.fromRGB(255, 220, 92), Color3.fromRGB(214, 152, 34), 12)
	local ribbonMEmblem = Instance.new("ImageLabel"); ribbonMEmblem.Name = "RibbonMEmblem"; ribbonMEmblem.Image = "rbxassetid://97034973264891"; ribbonMEmblem.ScaleType = Enum.ScaleType.Fit; ribbonMEmblem.BackgroundTransparency = 1; ribbonMEmblem.Position = UDim2.fromOffset(0, 0); ribbonMEmblem.Size = UDim2.fromScale(1, 1); ribbonMEmblem.ZIndex = 43; ribbonMEmblem.Parent = ribbonHeader
	bagHeaderLbl = Instance.new("TextLabel"); bagHeaderLbl.Position = UDim2.fromScale(0.285, 0.20); bagHeaderLbl.Size = UDim2.fromScale(0.64, 0.56); bagHeaderLbl.BackgroundTransparency = 1; bagHeaderLbl.Font = Enum.Font.BuilderSansExtraBold; bagHeaderLbl.TextSize = 20; bagHeaderLbl.TextScaled = true; bagHeaderLbl.TextXAlignment = Enum.TextXAlignment.Left; bagHeaderLbl.TextColor3 = Color3.new(1, 1, 1); bagHeaderLbl.Text = "TÚI TƯỚNG (2/2)"; bagHeaderLbl.ZIndex = 44; bagHeaderLbl.Parent = ribbonHeader
	local bagHdrSizeC = Instance.new("UITextSizeConstraint"); bagHdrSizeC.MinTextSize = 14; bagHdrSizeC.MaxTextSize = 20; bagHdrSizeC.Parent = bagHeaderLbl
	local bagHdrStroke = Instance.new("UIStroke"); bagHdrStroke.Color = Color3.fromHex("#0A0C14"); bagHdrStroke.Thickness = 2.0; bagHdrStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual; bagHdrStroke.Parent = bagHeaderLbl

	-- Header close button & hairline divider
	local bh = Instance.new("Frame"); bh.Size = UDim2.new(1, 0, 0, 44); bh.BackgroundTransparency = 1; bh.Parent = bagPanel
	local bClose = Instance.new("TextButton"); bClose.AnchorPoint = Vector2.new(1, 0.5); bClose.Position = UDim2.new(1, -12, 0.5, 0); bClose.Size = UDim2.fromOffset(30, 28); bClose.BackgroundColor3 = Color3.fromRGB(48, 32, 38); bClose.BorderSizePixel = 0; bClose.FontFace = FONT_BLACK; bClose.TextSize = 14; bClose.TextColor3 = THEME.Text; bClose.Text = "X"; bClose.Parent = bh; addCorner(bClose, UDim.new(0, 6)); addStroke(bClose, Color3.fromRGB(239, 92, 92), 1.2, 0.3)
	bClose.Activated:Connect(function() ProtoHUD.SetBagVisible(false) end)
	mkPartUI(bagPanel, UDim2.new(1, -24, 0, 1), UDim2.new(0.5, 0, 0, 44), THEME.BorderCyan, 0, 0.65, nil, 2)

	-- Filter & Sort Bar (34px)
	local fBar = Instance.new("Frame"); fBar.Position = UDim2.fromOffset(14, 50); fBar.Size = UDim2.new(1, -28, 0, 32); fBar.BackgroundTransparency = 1; fBar.Parent = bagPanel
	local fLeft = Instance.new("Frame"); fLeft.Size = UDim2.new(1, -156, 1, 0); fLeft.BackgroundTransparency = 1; fLeft.Parent = fBar
	local flL = Instance.new("UIListLayout"); flL.FillDirection = Enum.FillDirection.Horizontal; flL.VerticalAlignment = Enum.VerticalAlignment.Center; flL.Padding = UDim.new(0, 8); flL.Parent = fLeft
	for fi, spec in ipairs({ { Key = "ALL", Label = "TẤT CẢ", W = 82 }, { Key = "Attack", Label = "TẤN CÔNG", W = 94 }, { Key = "Support", Label = "HỖ TRỢ", W = 82 }, { Key = "Deployed", Label = "ĐÃ ĐẶT", W = 82 } }) do
		local fb = Instance.new("TextButton"); fb.LayoutOrder = fi; fb.Size = UDim2.fromOffset(spec.W, 26); fb.BackgroundColor3 = Color3.fromRGB(22, 30, 44); fb.BorderSizePixel = 0; fb.FontFace = FONT_BOLD; fb.TextSize = 11; fb.TextColor3 = THEME.TextMuted; fb.Text = spec.Label; fb.AutoButtonColor = false; fb.Parent = fLeft
		addCorner(fb, UDim.new(1, 0)); local fst = addStroke(fb, THEME.Border, 1.0, 0.2)
		bagFilterBtns[spec.Key] = { Btn = fb, Stroke = fst }
		fb.Activated:Connect(function() activeBagFilter = spec.Key; refreshBagGrid() end)
	end
	bagSortBtn = Instance.new("TextButton"); bagSortBtn.AnchorPoint = Vector2.new(1, 0.5); bagSortBtn.Position = UDim2.new(1, 0, 0.5, 0); bagSortBtn.Size = UDim2.fromOffset(148, 26); bagSortBtn.BackgroundColor3 = Color3.fromRGB(22, 32, 46); bagSortBtn.BorderSizePixel = 0; bagSortBtn.FontFace = FONT_BOLD; bagSortBtn.TextSize = 11; bagSortBtn.TextColor3 = THEME.BorderGold; bagSortBtn.Text = "Sắp xếp: Độ hiếm ▼"; bagSortBtn.AutoButtonColor = false; bagSortBtn.Parent = fBar
	addCorner(bagSortBtn, UDim.new(1, 0)); addStroke(bagSortBtn, THEME.BorderGold, 1.1, 0.25)
	bagSortBtn.Activated:Connect(function() activeBagSort = if activeBagSort == "Rarity" then "Level" else "Rarity"; refreshBagGrid() end)

	-- 4-Column Owned Unit Card Grid (CellSize = 146x148, CellPadding = 10x10)
	bagScrollGrid = Instance.new("ScrollingFrame"); bagScrollGrid.Position = UDim2.fromOffset(14, 88); bagScrollGrid.Size = UDim2.new(1, -28, 1, -124); bagScrollGrid.BackgroundTransparency = 1; bagScrollGrid.BorderSizePixel = 0; bagScrollGrid.ClipsDescendants = true; bagScrollGrid.ScrollBarThickness = 5; bagScrollGrid.ScrollBarImageColor3 = THEME.BorderCyan; bagScrollGrid.CanvasSize = UDim2.fromOffset(0, 320); bagScrollGrid.Parent = bagPanel
	local bGrid = Instance.new("UIGridLayout"); bGrid.CellSize = UDim2.fromOffset(146, 148); bGrid.CellPadding = UDim2.fromOffset(10, 10); bGrid.SortOrder = Enum.SortOrder.LayoutOrder; bGrid.Parent = bagScrollGrid
	local bPad = Instance.new("UIPadding"); bPad.PaddingTop = UDim.new(0, 4); bPad.PaddingLeft = UDim.new(0, 2); bPad.Parent = bagScrollGrid

	-- Footer Hint Strip (28px)
	local footer = Instance.new("Frame"); footer.AnchorPoint = Vector2.new(0.5, 1); footer.Position = UDim2.new(0.5, 0, 1, -6); footer.Size = UDim2.new(1, -24, 0, 26); footer.BackgroundColor3 = Color3.fromRGB(12, 20, 30); footer.BackgroundTransparency = 0.25; footer.BorderSizePixel = 0; footer.Parent = bagPanel; addCorner(footer, UDim.new(0, 6))
	local fTxt = Instance.new("TextLabel"); fTxt.Size = UDim2.fromScale(1, 1); fTxt.BackgroundTransparency = 1; fTxt.FontFace = FONT_MEDIUM; fTxt.TextSize = 11; fTxt.TextColor3 = Color3.fromRGB(186, 224, 246); fTxt.Text = "💡 Bấm vào Tướng → Click ô Xanh trên bàn cờ để đặt quân (tối đa 2 Tướng ở Tầng 1)"; fTxt.Parent = footer

	-- QTE, Banner, Combo, Ulti Cut-In, Guide, Buff & Summary overlays
	qteFrame = Instance.new("Frame"); qteFrame.AnchorPoint = Vector2.new(0.5, 0); qteFrame.Position = UDim2.new(0.5, 0, 0, 114); qteFrame.Size = UDim2.fromOffset(320, 86); qteFrame.BackgroundColor3 = THEME.Surface; qteFrame.BackgroundTransparency = 0.12; qteFrame.BorderSizePixel = 0; qteFrame.Visible = false; qteFrame.ZIndex = 24; qteFrame.Parent = arenaRoot; addCorner(qteFrame, THEME.RadiusPanel); addStroke(qteFrame, THEME.Gold, 1.8); attachScale(qteFrame)
	qteTitleLbl = Instance.new("TextLabel"); qteTitleLbl.Position = UDim2.fromOffset(10, 6); qteTitleLbl.Size = UDim2.new(1, -20, 0, 20); qteTitleLbl.BackgroundTransparency = 1; qteTitleLbl.FontFace = FONT_BLACK; qteTitleLbl.TextSize = 13; qteTitleLbl.TextColor3 = THEME.Gold; qteTitleLbl.Parent = qteFrame
	qteKeysContainer = Instance.new("Frame"); qteKeysContainer.Position = UDim2.fromOffset(10, 30); qteKeysContainer.Size = UDim2.new(1, -20, 0, 48); qteKeysContainer.BackgroundTransparency = 1; qteKeysContainer.Parent = qteFrame
	local ql = Instance.new("UIListLayout"); ql.FillDirection = Enum.FillDirection.Horizontal; ql.HorizontalAlignment = Enum.HorizontalAlignment.Center; ql.VerticalAlignment = Enum.VerticalAlignment.Center; ql.Padding = UDim.new(0, 12); ql.Parent = qteKeysContainer
	local qTr = Instance.new("Frame"); qTr.AnchorPoint = Vector2.new(0.5, 1); qTr.Position = UDim2.new(0.5, 0, 1, -6); qTr.Size = UDim2.new(1, -24, 0, 7); qTr.BackgroundColor3 = Color3.fromRGB(28, 34, 46); qTr.BorderSizePixel = 0; qTr.Parent = qteFrame
	qteTimerFill = Instance.new("Frame"); qteTimerFill.Size = UDim2.fromScale(1, 1); qteTimerFill.BackgroundColor3 = THEME.Gold; qteTimerFill.BorderSizePixel = 0; qteTimerFill.Parent = qTr

	bannerFrame = Instance.new("Frame"); bannerFrame.AnchorPoint = Vector2.new(0.5, 1); bannerFrame.Position = UDim2.new(0.5, 0, 1, -118); bannerFrame.Size = UDim2.fromOffset(480, 28); bannerFrame.BackgroundColor3 = THEME.Surface; bannerFrame.BackgroundTransparency = 0.14; bannerFrame.BorderSizePixel = 0; bannerFrame.Visible = false; bannerFrame.ZIndex = 18; bannerFrame.Parent = arenaRoot; addCorner(bannerFrame, THEME.RadiusSmall); bannerStroke = addStroke(bannerFrame, THEME.BorderGold, 1.3); attachScale(bannerFrame)
	bannerLbl = Instance.new("TextLabel"); bannerLbl.Size = UDim2.new(1, -16, 1, 0); bannerLbl.Position = UDim2.fromOffset(8, 0); bannerLbl.BackgroundTransparency = 1; bannerLbl.FontFace = FONT_BOLD; bannerLbl.TextSize = 12; bannerLbl.TextColor3 = THEME.Text; bannerLbl.TextTruncate = Enum.TextTruncate.AtEnd; bannerLbl.Parent = bannerFrame

	comboWrapper = Instance.new("Frame"); comboWrapper.AnchorPoint = Vector2.new(1, 0.5); comboWrapper.Position = UDim2.new(1, -14, 0.44, 0); comboWrapper.Size = UDim2.fromOffset(152, 68); comboWrapper.BackgroundTransparency = 1; comboWrapper.Visible = false; comboWrapper.Parent = arenaRoot; attachScale(comboWrapper)
	local ccCard = Instance.new("Frame"); ccCard.Size = UDim2.fromScale(1, 1); ccCard.BackgroundColor3 = THEME.Surface; ccCard.BackgroundTransparency = 0.14; ccCard.BorderSizePixel = 0; ccCard.Parent = comboWrapper; addCorner(ccCard, THEME.RadiusPanel); comboStroke = addStroke(ccCard, THEME.BorderGold, 1.6); comboPunchScale = Instance.new("UIScale"); comboPunchScale.Parent = ccCard
	comboHitsLbl = Instance.new("TextLabel"); comboHitsLbl.Position = UDim2.fromOffset(8, 4); comboHitsLbl.Size = UDim2.new(1, -16, 0, 28); comboHitsLbl.BackgroundTransparency = 1; comboHitsLbl.FontFace = FONT_BLACK; comboHitsLbl.TextSize = 22; comboHitsLbl.TextColor3 = THEME.Text; comboHitsLbl.Parent = ccCard
	comboTierLbl = Instance.new("TextLabel"); comboTierLbl.Position = UDim2.fromOffset(8, 32); comboTierLbl.Size = UDim2.new(1, -16, 0, 15); comboTierLbl.BackgroundTransparency = 1; comboTierLbl.FontFace = FONT_BOLD; comboTierLbl.TextSize = 11; comboTierLbl.TextColor3 = THEME.Gold; comboTierLbl.Parent = ccCard
	comboBonusLbl = Instance.new("TextLabel"); comboBonusLbl.Position = UDim2.fromOffset(8, 48); comboBonusLbl.Size = UDim2.new(1, -16, 0, 14); comboBonusLbl.BackgroundTransparency = 1; comboBonusLbl.FontFace = FONT_MEDIUM; comboBonusLbl.TextSize = 9; comboBonusLbl.TextColor3 = THEME.TextMuted; comboBonusLbl.Parent = ccCard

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
	addRow(p1, 1, "TÚI TƯỚNG", THEME.Gold, "Chọn & Đặt Tướng Tự Do (Tối đa 2 Tướng)", "Bấm [TÚI TƯỚNG] ở góc dưới trái -> bấm [BẤM ĐỂ ĐẶT] -> Click ô Xanh (Cột 1–3) để đặt hoặc đổi Tướng!")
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
		elseif targetKey == "BarricadeBuildBtn" then return if barricadePrepBar and barricadePrepBar.Visible and btnBuildBarricade then btnBuildBarricade else nil
		elseif targetKey == "BagFirstDeployBtn" then
			if bagModalOverlay and bagModalOverlay.Visible then
				if firstBagDeployBtn and firstBagDeployBtn.Parent then return firstBagDeployBtn end
				if firstBagActionBtn and firstBagActionBtn.Parent then return firstBagActionBtn end
			end
			return if btnUnitBag and btnUnitBag.Visible then btnUnitBag else nil
		elseif targetKey == "StartButton" then return if btnStart and btnStart.Visible then btnStart else nil
		elseif targetKey == "FlagButton" then return if combatDock and combatDock.Visible and btnFlag then btnFlag else nil
		elseif targetKey == "HotbarSlot1" then return if combatDock and combatDock.Visible and hotbarSlotsUI[1] then hotbarSlotsUI[1].Btn else nil
		elseif targetKey == "BossKeyQTE" then return if qteFrame and qteFrame.Visible then qteFrame else nil
		else
			local slotStr = string.match(targetKey, "^HotbarSlot:(%d+)$")
			if slotStr then
				local sIdx = tonumber(slotStr) or 1
				return if combatDock and combatDock.Visible and hotbarSlotsUI[sIdx] then hotbarSlotsUI[sIdx].Btn else nil
			end
		end
		return nil
	end

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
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
	stageTitleLbl.Text = string.format("TẦNG %d • ĐỢT %d/%d", floorNum, state.Round or 1, totalR)
	phaseBadgeLbl.Text = if isPrep then "CHUẨN BỊ" elseif isCombat then "CHIẾN ĐẤU" elseif isRaidBurn then "HỎA CÔNG" elseif state.Phase == "BuffSelect" then "CHỌN BUFF" elseif state.Phase == "Victory" then "CHIẾN THẮNG" else "THẤT THỦ"
	phaseBadgeLbl.BackgroundColor3 = if isPrep then Color3.fromRGB(22, 128, 178) elseif isCombat then Color3.fromRGB(186, 108, 18) elseif isRaidBurn then Color3.fromRGB(214, 72, 24) elseif state.Phase == "BuffSelect" then THEME.Purple elseif state.Phase == "Victory" then THEME.Primary else THEME.Danger

	local sec = if isRaidBurn then (tonumber(state.BurnTimeLeft) or 0) elseif isPrep and (state.AutoAdvanceLeft or 0) > 0 then state.AutoAdvanceLeft else (state.ElapsedSec or 0)
	if state.TutorialPaused == true then
		clockChipLbl.Size = UDim2.fromOffset(30, 22); clockChipLbl.Text = "⏸"
	else
		clockChipLbl.Size = UDim2.fromOffset(48, 22); clockChipLbl.Text = string.format("%02d:%02d", math.floor(sec / 60), sec % 60)
	end

	-- Prep vs Combat vs RaidBurn visibility swap (100% clean!)
	btnUnitBag.Visible = isPrep
	if prepBuffBtn then prepBuffBtn.Visible = not isCombat end
	combatDock.Visible = isCombat
	btnStart.Visible = isPrep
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
	if barricadePrepBar then
		barricadePrepBar.Visible = isPrep and maxBars > 0
		if btnBuildBarricadeLbl then
			if barCount >= 1 then
				btnBuildBarricadeLbl.Text = "🛡 RÀO TANK (1/1 • " .. tostring(displayBarHP) .. " HP)"
			else
				btnBuildBarricadeLbl.Text = "🛡 ĐẶT RÀO TANK (0/1)"
			end
		end
	end
	updateElementalLegendVisibility()
	if not isPrep then ProtoHUD.SetBagVisible(false); ProtoHUD.SetBagPlacementMode(nil); ProtoHUD.SetBarricadeModeArmed(false) end

	-- Sync Active Buffs viewer badge & drawer ([✦ BUFF (N)])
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

	-- Mid-Left Deployed Squad Panel (ĐỘI HÌNH (X/2))
	local allyCount = 0
	if typeof(state.Units) == "table" then
		local seen: { [string]: boolean } = {}
		for _, u in ipairs(state.Units) do
			if u.Team == "Ally" then
				allyCount += 1; local key = tostring(u.DefId or u.Uid); seen[key] = true; local unitId = tostring(u.UnitId or u.DefId)
				local rar = tostring(u.Rarity or "SR"); local rst = RARITY_STYLE[rar] or RARITY_STYLE.SR
				local isImmortal = (u.IsImmortal == true) or (string.lower(unitId) == "saitama")
				local card = prepUnitCards[key]
				if not card then
					local btn = Instance.new("TextButton"); btn.Name = "UnitCard_" .. key; btn.LayoutOrder = allyCount; btn.Size = UDim2.fromOffset(174, 60)
					btn.BackgroundColor3 = THEME.SurfaceElevated; btn.BackgroundTransparency = 0.08; btn.BorderSizePixel = 0; btn.Text = ""; btn.AutoButtonColor = false; btn.Parent = midLeftUnitsFrame
					addCorner(btn, UDim.new(0, 8)); local st = addStroke(btn, THEME.Border, 1.4, 0.15)
					local pBox = Instance.new("Frame"); pBox.Position = UDim2.fromOffset(5, 6); pBox.Size = UDim2.fromOffset(48, 48); pBox.BackgroundColor3 = Color3.fromRGB(12, 16, 24); pBox.BorderSizePixel = 0; pBox.ClipsDescendants = true; pBox.Parent = btn; addCorner(pBox, THEME.RadiusSmall); addStroke(pBox, rst.Border, 1.4, 0.12)
					if PortraitRenderer and type(PortraitRenderer.AttachUnitBustPortrait) == "function" then pcall(PortraitRenderer.AttachUnitBustPortrait, pBox, unitId, false) end
					local rLbl = Instance.new("TextLabel"); rLbl.Position = UDim2.fromOffset(2, 2); rLbl.Size = UDim2.fromOffset(24, 12); rLbl.BackgroundColor3 = rst.BadgeBg; rLbl.BorderSizePixel = 0; rLbl.FontFace = FONT_BLACK; rLbl.TextSize = 8; rLbl.TextColor3 = Color3.fromRGB(12, 14, 20); rLbl.Text = rar; rLbl.ZIndex = 5; rLbl.Parent = pBox; addCorner(rLbl, UDim.new(0, 3))
					local nLbl = Instance.new("TextLabel"); nLbl.Position = UDim2.fromOffset(59, 4); nLbl.Size = UDim2.new(1, -100, 0, 16); nLbl.BackgroundTransparency = 1; nLbl.FontFace = FONT_BLACK; nLbl.TextSize = 12; nLbl.TextXAlignment = Enum.TextXAlignment.Left; nLbl.TextTruncate = Enum.TextTruncate.AtEnd; nLbl.TextColor3 = THEME.Text; nLbl.Parent = btn
					local tBadge = Instance.new("TextLabel"); tBadge.AnchorPoint = Vector2.new(1, 0); tBadge.Position = UDim2.new(1, -4, 0, 4); tBadge.Size = UDim2.fromOffset(36, 15); tBadge.BackgroundColor3 = Color3.fromRGB(22, 46, 68); tBadge.BorderSizePixel = 0; tBadge.FontFace = FONT_BOLD; tBadge.TextSize = 9; tBadge.TextColor3 = THEME.Cyan; tBadge.Parent = btn; addCorner(tBadge, UDim.new(0, 4))
					local sLbl = Instance.new("TextLabel"); sLbl.Position = UDim2.fromOffset(59, 20); sLbl.Size = UDim2.new(1, -64, 0, 12); sLbl.BackgroundTransparency = 1; sLbl.FontFace = FONT_BOLD; sLbl.TextSize = 9; sLbl.TextXAlignment = Enum.TextXAlignment.Left; sLbl.TextTruncate = Enum.TextTruncate.AtEnd; sLbl.TextColor3 = THEME.Gold; sLbl.Parent = btn
					local immBadge = Instance.new("TextLabel"); immBadge.Name = "ImmortalBadge"; immBadge.AnchorPoint = Vector2.new(1, 0); immBadge.Position = UDim2.new(1, -4, 0, 20); immBadge.Size = UDim2.fromOffset(58, 14); immBadge.BackgroundColor3 = Color3.fromRGB(31, 22, 8); immBadge.BorderSizePixel = 0; immBadge.FontFace = FONT_BLACK; immBadge.TextSize = 8; immBadge.TextColor3 = Color3.fromRGB(255, 214, 88); immBadge.Text = "∞ BẤT TỬ"; immBadge.Visible = false; immBadge.ZIndex = 4; immBadge.Parent = btn; addCorner(immBadge, UDim.new(1, 0)); addStroke(immBadge, Color3.fromRGB(235, 188, 62), 1.0, 0.14)
					local hpTr = Instance.new("Frame"); hpTr.Position = UDim2.fromOffset(59, 36); hpTr.Size = UDim2.new(1, -65, 0, 8); hpTr.BackgroundColor3 = Color3.fromRGB(16, 22, 32); hpTr.BorderSizePixel = 0; hpTr.Parent = btn; addCorner(hpTr, UDim.new(0, 3))
					local hpF = Instance.new("Frame"); hpF.Size = UDim2.fromScale(1, 1); hpF.BackgroundColor3 = THEME.Primary; hpF.BorderSizePixel = 0; hpF.Parent = hpTr; addCorner(hpF, UDim.new(0, 3))
					local enTr = Instance.new("Frame"); enTr.Position = UDim2.fromOffset(59, 47); enTr.Size = UDim2.new(1, -65, 0, 6); enTr.BackgroundColor3 = Color3.fromRGB(14, 20, 32); enTr.BorderSizePixel = 0; enTr.Parent = btn; addCorner(enTr, UDim.new(0, 3))
					local enF = Instance.new("Frame"); enF.Size = UDim2.fromScale(0.45, 1); enF.BackgroundColor3 = THEME.Cyan; enF.BorderSizePixel = 0; enF.Parent = enTr; addCorner(enF, UDim.new(0, 3))
					card = { Btn = btn, Stroke = st, NameLbl = nLbl, StarsLbl = sLbl, TileBadge = tBadge, RarityLbl = rLbl, ImmortalBadge = immBadge, HPFill = hpF, EnergyFill = enF, Uid = u.Uid }
					prepUnitCards[key] = card
					btn.Activated:Connect(function() if prepUnitCards[key] and callbacks.OnSelectHeroForMove then callbacks.OnSelectHeroForMove(prepUnitCards[key].Uid) end end)
				end
				card.Uid = u.Uid; card.NameLbl.Text = string.upper(tostring(u.Name or u.DefId)); card.TileBadge.Text = string.format("C%d,R%d", u.Col, u.Row)
				card.ImmortalBadge.Visible = isImmortal
				card.StarsLbl.Size = if isImmortal then UDim2.new(1, -124, 0, 12) else UDim2.new(1, -64, 0, 12)
				local stTxt = string.rep("★", math.clamp(u.Stars or 1, 1, 5))
				if u.Frozen then stTxt = "❄ ĐÓNG BĂNG!" elseif u.Burning then stTxt = "🔥 ĐANG CHÁY!" elseif u.Stunned then stTxt = "⚡ CHOÁNG!" end
				card.StarsLbl.Text = stTxt
				card.HPFill.Size = UDim2.fromScale(math.clamp((u.HP or 0) / math.max(1, u.MaxHP or 1), 0, 1), 1)
				card.EnergyFill.Size = UDim2.fromScale(math.clamp((u.Energy or 0) / math.max(1, u.MaxEnergy or 100), 0, 1), 1)
			end
		end
		for k, c in pairs(prepUnitCards) do if not seen[k] then c.Btn:Destroy(); prepUnitCards[k] = nil end end
		ProtoHUD.SetSelectedUnit(currentSelectedUid)
	end
	squadHeaderLbl.Text = string.format("ĐỘI HÌNH (%d/%d)", allyCount, cachedMaxDeploy)
	btnUnitBagSubLbl.Text = string.format("(%d/%d)", allyCount, cachedMaxDeploy)

	local showBoss = state.BossAlive == true and (state.Round or 1) == totalR
	bossBarFrame.Visible = showBoss
	if showBoss then
		local hp, mhp = state.BossHP or 0, math.max(1, state.BossMaxHP or 15500)
		TweenService:Create(bossHPFill, TweenInfo.new(0.18, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), { Size = UDim2.fromScale(math.clamp(hp / mhp, 0, 1), 1) }):Play()
		bossHPText.Text = string.format("%s — %d / %d", tostring(state.BossName or "VUA ĐẠO TẶC"), hp, mhp)
	end

	btnAutoLbl.Text = if state.AutoMode == true then "AUTO:\nBẬT" else "AUTO:\nTẮT"
	local flagIn = tonumber(state.FlagReadyIn) or 0
	btnBuff.Active = true
	btnFlag.Active = isCombat and flagIn <= 0.05; btnFlagLbl.Text = if not isCombat then "CỜ" elseif flagArmedFlag then "CHỌN\nĐỊCH" elseif btnFlag.Active then "CỜ" else string.format("CỜ\n%ds", math.ceil(flagIn))
	btnStart.Active = isPrep
	btnStartSubLbl.Text = if isPrep and (state.AutoAdvanceLeft or 0) > 0 then string.format("(TỰ ĐỘNG %ds)", state.AutoAdvanceLeft) else "(START)"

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
