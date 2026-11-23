--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

local AnimeTheme = require(script.Parent.AnimeTheme)
local AnimeIcons = require(script.Parent.AnimeIcons)
local UIComponents = require(script.Parent.UIComponents)

type WorldBadgeSpec = {
	WorldId: Types.WorldId,
	ShortName: string,
	Color: Color3,
}

type GamepassBadgeSpec = {
	Key: string,
	ShortName: string,
	Color: Color3,
}

type StatTileRef = {
	ValueLabel: TextLabel,
	SubLabel: TextLabel?,
}

local WORLD_BADGES: { WorldBadgeSpec } = {
	{ WorldId = "DragonBall", ShortName = "Dragon Ball", Color = Color3.fromHex("#4ADE80") },
	{ WorldId = "OnePiece", ShortName = "One Piece", Color = Color3.fromHex("#38BDF8") },
	{ WorldId = "JujutsuKaisen", ShortName = "Jujutsu Kaisen", Color = Color3.fromHex("#C084FC") },
}

local GAMEPASS_BADGES: { GamepassBadgeSpec } = {
	{ Key = "GP_ExtraSquadSlots", ShortName = "+2 Squad", Color = Color3.fromHex("#38BDF8") },
	{ Key = "GP_RemoteEggAndMulti", ShortName = "Remote Egg", Color = Color3.fromHex("#A855F7") },
	{ Key = "GP_LuckyMiner", ShortName = "Lucky Miner", Color = Color3.fromHex("#F97316") },
	{ Key = "GP_FastTeleportVIP", ShortName = "Teleport VIP", Color = Color3.fromHex("#2DD4BF") },
	{ Key = "GP_AutoClick", ShortName = "Auto-Click", Color = Color3.fromHex("#FBBF24") },
}

local CURRENCY_DISPLAY: { { Key: string, Label: string, ArtKey: string, Color: Color3 } } = {
	{ Key = "Gold", Label = "Gold", ArtKey = "Coin", Color = Color3.fromHex("#FBBF24") },
	{ Key = "Gems", Label = "Gems", ArtKey = "Store_RobuxIcon", Color = Color3.fromHex("#38BDF8") },
	{ Key = "ExpEssence", Label = "EXP Essence", ArtKey = "Stat_HP", Color = Color3.fromHex("#4ADE80") },
	{ Key = "TrialShards", Label = "Trial Shards", ArtKey = "Achieve_Trial", Color = Color3.fromHex("#FB923C") },
	{ Key = "RaidShards", Label = "Raid Shards", ArtKey = "Stat_DMG", Color = Color3.fromHex("#EC4899") },
	{ Key = "RaidTickets", Label = "Raid Tickets", ArtKey = "Achieve_Raids", Color = Color3.fromHex("#F87171") },
}

local ProfileModalUI = {}

local initialized = false
local started = false
local localPlayer = Players.LocalPlayer

local modalShell: UIComponents.ModalShellHandle? = nil
local avatarImg: ImageLabel? = nil
local displayNameLabel: TextLabel? = nil
local subIdentityLabel: TextLabel? = nil
local worldBadgeRefs: { [string]: { Frame: Frame, Label: TextLabel, Spec: WorldBadgeSpec } } = {}
local gpBadgeRefs: { [string]: { Frame: Frame, Label: TextLabel, Spec: GamepassBadgeSpec } } = {}

-- Section 1: Squad & Power
local powerTile: StatTileRef? = nil
local dmgTile: StatTileRef? = nil
local hpTile: StatTileRef? = nil
local spdTile: StatTileRef? = nil
local squadSummaryLabel: TextLabel? = nil
local teamRosterFrame: Frame? = nil
local lastTeamSig = ""

-- Section 2: Multipliers
local luckBonusTile: StatTileRef? = nil
local globalDmgTile: StatTileRef? = nil
local eggSpeedTile: StatTileRef? = nil
local rareOreTile: StatTileRef? = nil
local unitBagTile: StatTileRef? = nil
local equipBagTile: StatTileRef? = nil

-- Section 3: Records & Currencies
local playtimeTile: StatTileRef? = nil
local killsTile: StatTileRef? = nil
local trialTile: StatTileRef? = nil
local raidsTile: StatTileRef? = nil
local eggsTile: StatTileRef? = nil
local indexTile: StatTileRef? = nil
local streakTile: StatTileRef? = nil
local achieveTile: StatTileRef? = nil
local currencyValueLabels: { [string]: TextLabel } = {}

local basePlaytimeSeconds = 0
local playtimeSyncedClock = os.clock()

local function formatPlaytime(totalSeconds: number): string
	local sec = math.max(0, math.floor(totalSeconds + 0.5))
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	if h > 0 then
		return string.format("%dh %dm %ds", h, m, s)
	elseif m > 0 then
		return string.format("%dm %ds", m, s)
	end
	return string.format("%ds", s)
end

local function makeConstrainedLabel(
	parent: Instance,
	text: string,
	pos: UDim2,
	size: UDim2,
	font: Enum.Font,
	maxTextSize: number,
	minTextSize: number,
	color: Color3,
	xAlign: Enum.TextXAlignment,
	zIndex: number,
	strokeThickness: number?
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Position = pos
	lbl.Size = size
	lbl.BackgroundTransparency = 1
	lbl.Font = font
	lbl.TextSize = maxTextSize
	lbl.TextScaled = true
	lbl.TextXAlignment = xAlign
	lbl.TextColor3 = color
	lbl.Text = text
	lbl.ZIndex = zIndex
	lbl.Parent = parent

	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = minTextSize
	constraint.MaxTextSize = maxTextSize
	constraint.Parent = lbl

	if strokeThickness and strokeThickness > 0 then
		AnimeTheme.ApplyTextStroke(lbl, strokeThickness)
	end
	return lbl
end

local function createStatTile(parent: Instance, layoutOrder: number, labelText: string, accent: Color3): StatTileRef
	local card = AnimeTheme.CreateInnerCard(parent, UDim2.fromOffset(100, 48), UDim2.fromOffset(0, 0), accent, 49)
	card.LayoutOrder = layoutOrder
	local chrome = card:FindFirstChild("ChromeFrame")
	if chrome and chrome:IsA("ImageLabel") then
		chrome.SliceScale = 0.22
	end

	makeConstrainedLabel(
		card,
		labelText,
		UDim2.fromOffset(9, 6),
		UDim2.new(1, -18, 0, 14),
		Enum.Font.GothamBold,
		10,
		7,
		AnimeTheme.Colors.TextSecondary,
		Enum.TextXAlignment.Left,
		51,
		nil
	)

	local valLbl = makeConstrainedLabel(
		card,
		"--",
		UDim2.fromOffset(9, 21),
		UDim2.new(1, -18, 0, 21),
		Enum.Font.FredokaOne,
		14,
		9,
		accent,
		Enum.TextXAlignment.Left,
		51,
		1.5
	)

	return {
		ValueLabel = valLbl,
	}
end

local function makeSectionHeader(parent: Instance, layoutOrder: number, title: string, accent: Color3): Frame
	local sec = AnimeTheme.CreateInnerCard(parent, UDim2.new(1, 0, 0, 10), UDim2.fromOffset(0, 0), AnimeTheme.Colors.Divider, 47)
	sec.AutomaticSize = Enum.AutomaticSize.Y
	sec.LayoutOrder = layoutOrder
	local secChrome = sec:FindFirstChild("ChromeFrame")
	if secChrome and secChrome:IsA("ImageLabel") then
		secChrome.SliceScale = 0.32
	end

	-- Keep ChromeFrame outside UIListLayout flow so 9-slice frame stays a pure background
	local bodyHolder = Instance.new("Frame")
	bodyHolder.Name = "SectionBody"
	bodyHolder.Size = UDim2.new(1, 0, 0, 0)
	bodyHolder.AutomaticSize = Enum.AutomaticSize.Y
	bodyHolder.BackgroundTransparency = 1
	bodyHolder.ZIndex = 48
	bodyHolder.Parent = sec

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = bodyHolder

	local vLayout = Instance.new("UIListLayout")
	vLayout.FillDirection = Enum.FillDirection.Vertical
	vLayout.Padding = UDim.new(0, 6)
	vLayout.SortOrder = Enum.SortOrder.LayoutOrder
	vLayout.Parent = bodyHolder

	local titleLbl = makeConstrainedLabel(
		bodyHolder,
		title,
		UDim2.fromOffset(0, 0),
		UDim2.new(1, 0, 0, 18),
		Enum.Font.FredokaOne,
		13,
		9,
		accent,
		Enum.TextXAlignment.Left,
		49,
		1.5
	)
	titleLbl.LayoutOrder = 1

	return bodyHolder
end

local function refreshTeamRoster(profile: Types.PlayerProfileData)
	local container = teamRosterFrame
	if not container then
		return
	end

	local parts: { string } = {}
	for _, guid in ipairs(profile.ActiveSquad or {}) do
		local u = if profile.Units then profile.Units[guid] else nil
		if u then
			table.insert(parts, string.format("%s:%d:%s", u.UnitId, u.Level, u.Potential))
		end
	end
	local sig = table.concat(parts, "|")
	if lastTeamSig == sig then
		return
	end
	lastTeamSig = sig

	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIGridLayout") then
			child:Destroy()
		end
	end

	local idx = 0
	for _, guid in ipairs(profile.ActiveSquad or {}) do
		local u = if profile.Units then profile.Units[guid] else nil
		if u then
			idx += 1
			local def = GameConfig.Units[u.UnitId]
			local rarity = if def then def.Rarity else "Common"
			local rSpec = AnimeTheme.Colors.Rarity[rarity] or AnimeTheme.Colors.Rarity.Common
			local potColor = AnimeTheme.Colors.Potential[u.Potential] or AnimeTheme.Colors.TextGold

			local pill = AnimeTheme.CreateInnerCard(container, UDim2.fromOffset(120, 24), UDim2.fromOffset(0, 0), rSpec.Main, 49)
			pill.LayoutOrder = idx
			local chrome = pill:FindFirstChild("ChromeFrame")
			if chrome and chrome:IsA("ImageLabel") then
				chrome.SliceScale = 0.22
			end

			makeConstrainedLabel(
				pill,
				string.format("[%s] %s", u.Potential, if def then def.Name else u.UnitId),
				UDim2.fromOffset(6, 0),
				UDim2.new(1, -46, 1, 0),
				Enum.Font.FredokaOne,
				11,
				7,
				AnimeTheme.Colors.TextPrimary,
				Enum.TextXAlignment.Left,
				51,
				1.3
			)

			makeConstrainedLabel(
				pill,
				"Lv." .. tostring(u.Level),
				UDim2.new(1, -40, 0, 0),
				UDim2.fromOffset(34, 24),
				Enum.Font.GothamBold,
				10,
				7,
				potColor,
				Enum.TextXAlignment.Right,
				51,
				nil
			)
		end
	end

	if idx == 0 then
		local emptyPill = AnimeTheme.CreateInnerCard(container, UDim2.fromOffset(220, 24), UDim2.fromOffset(0, 0), AnimeTheme.Colors.MutedBorder, 49)
		makeConstrainedLabel(
			emptyPill,
			"No Units Equipped (Open Units -> Equip Best)",
			UDim2.fromOffset(6, 0),
			UDim2.new(1, -12, 1, 0),
			Enum.Font.GothamBold,
			10,
			7,
			AnimeTheme.Colors.TextMuted,
			Enum.TextXAlignment.Center,
			51,
			nil
		)
	end
end

local function refreshProfile()
	if not modalShell or not modalShell.IsOpen() then
		return
	end
	local profile = UIComponents.GetProfile()
	if not profile then
		return
	end

	-- Header: Pickaxe, Worlds, Gamepasses
	local pickLv = math.max(1, profile.PickaxeLevel or 1)
	local pickDef = GameConfig.Mining.Pickaxes[pickLv] or GameConfig.Mining.Pickaxes[1]
	if displayNameLabel then
		displayNameLabel.Text = localPlayer.DisplayName
	end
	if subIdentityLabel then
		subIdentityLabel.Text = string.format("@%s  |  Lv.%d %s", localPlayer.Name, pickLv, pickDef.Name)
	end

	local unlockedWorlds = profile.UnlockedWorlds or {}
	for _, entry in pairs(worldBadgeRefs) do
		local unlocked = (unlockedWorlds[entry.Spec.WorldId] == true)
		local chrome = entry.Frame:FindFirstChild("ChromeFrame")
		if chrome and chrome:IsA("ImageLabel") then
			chrome.ImageColor3 = if unlocked then entry.Spec.Color else AnimeTheme.Colors.MutedBorder
		end
		entry.Label.TextColor3 = if unlocked then entry.Spec.Color else AnimeTheme.Colors.TextMuted
	end

	local ownedGP = profile.OwnedGamepasses or {}
	for _, entry in pairs(gpBadgeRefs) do
		local owned = (ownedGP[entry.Spec.Key] == true)
		local chrome = entry.Frame:FindFirstChild("ChromeFrame")
		if chrome and chrome:IsA("ImageLabel") then
			chrome.ImageColor3 = if owned then entry.Spec.Color else AnimeTheme.Colors.MutedBorder
		end
		entry.Label.TextColor3 = if owned then entry.Spec.Color else AnimeTheme.Colors.TextMuted
	end

	-- Active Timed Buffs
	local activeBuffs = UIComponents.GetActiveBuffs()
	local luckBuffVal = math.max(0, activeBuffs.LuckBuff or 0)
	local dmgBuffVal = math.max(0, activeBuffs.DamageBuff or 0)

	-- Section 1: Squad Aggregated Stats via StatCalculator.CalculateUnitFinalStats
	local totalPower = 0
	local totalDMG = 0
	local totalHP = 0
	local sumSPD = 0
	local eqCount = 0
	for _, guid in ipairs(profile.ActiveSquad or {}) do
		local unit = if profile.Units then profile.Units[guid] else nil
		if unit then
			eqCount += 1
			local stats = StatCalculator.CalculateUnitFinalStats(unit, profile, dmgBuffVal)
			local critFactor = 1 + stats.CritRate * (stats.CritDamage - 1)
			local unitPower = (stats.Damage * critFactor * 4.0) + (stats.MaxHP * 0.45) + (stats.Speed * 8.0)
			totalPower += math.floor(unitPower)
			totalDMG += stats.Damage
			totalHP += stats.MaxHP
			sumSPD += stats.Speed
		end
	end
	local avgSPD = if eqCount > 0 then (sumSPD / eqCount) else 0

	local maxSlots = GameConfig.ServerLimits.DefaultSquadSlots or 2
	if ownedGP.GP_ExtraSquadSlots == true then
		maxSlots += (GameConfig.ServerLimits.GamepassExtraSquadSlots or 2)
	end
	local ach = StatCalculator.GetAchievementBonuses(profile)
	local idxBonuses = StatCalculator.GetIndexBonuses(profile)
	maxSlots += (ach.ExtraSquadSlots or 0)

	local cmdSkillId = profile.EquippedCommanderSkill or "HealShield"
	local cmdSkillCfg = (GameConfig.CommanderSkills :: { [string]: any })[cmdSkillId]
	local cmdSkillName = if cmdSkillCfg then cmdSkillCfg.Name else cmdSkillId
	local cmdSkillLv = if profile.CommanderSkillLevels then (profile.CommanderSkillLevels[cmdSkillId] or 1) else 1

	if powerTile then powerTile.ValueLabel.Text = AnimeTheme.FormatCompact(totalPower) end
	if dmgTile then dmgTile.ValueLabel.Text = AnimeTheme.FormatCompact(totalDMG) end
	if hpTile then hpTile.ValueLabel.Text = AnimeTheme.FormatCompact(totalHP) end
	if spdTile then spdTile.ValueLabel.Text = string.format("%.1f", avgSPD) end
	if squadSummaryLabel then
		squadSummaryLabel.Text = string.format("Squad Slots: %d / %d  |  Commander Skill: %s (Lv.%d)", eqCount, maxSlots, cmdSkillName, cmdSkillLv)
	end
	refreshTeamRoster(profile)

	-- Section 2: Multipliers & Bonuses
	local totalLuckPct = math.floor((ach.LuckBonus + luckBuffVal) * 100 + 0.5)
	local totalGlobalDmgPct = math.floor((idxBonuses.DamagePct + ach.DamagePct + dmgBuffVal) * 100 + 0.5)
	local totalEggSpdPct = math.floor((ach.EggSpeedBonus or 0) * 100 + 0.5)
	local rareOrePct = math.floor((pickDef.RareBonus or 0) * 100 + 0.5)
	local luckyMult = if ownedGP.GP_LuckyMiner == true then " (2x Pass)" else ""
	local remoteEggTag = if ownedGP.GP_RemoteEggAndMulti == true then " + 3x Multi" else ""

	local ownedUnitCount = 0
	for _ in pairs(profile.Units or {}) do ownedUnitCount += 1 end
	local maxUnitCap = (GameConfig.ServerLimits.DefaultUnitBagCapacity or 150) + (ach.ExtraUnitBagSlots or 0)
	local ownedEquipCount = 0
	for _ in pairs(profile.Equipments or {}) do ownedEquipCount += 1 end
	local maxEquipCap = GameConfig.ServerLimits.DefaultEquipBagCapacity or 100

	if luckBonusTile then luckBonusTile.ValueLabel.Text = string.format("+%d%%", totalLuckPct) end
	if globalDmgTile then globalDmgTile.ValueLabel.Text = string.format("+%d%%", totalGlobalDmgPct) end
	if eggSpeedTile then eggSpeedTile.ValueLabel.Text = string.format("+%d%%%s", totalEggSpdPct, remoteEggTag) end
	if rareOreTile then rareOreTile.ValueLabel.Text = string.format("+%d%%%s", rareOrePct, luckyMult) end
	if unitBagTile then unitBagTile.ValueLabel.Text = string.format("%d / %d", ownedUnitCount, maxUnitCap) end
	if equipBagTile then equipBagTile.ValueLabel.Text = string.format("%d / %d", ownedEquipCount, maxEquipCap) end

	-- Section 3: Lifetime Records, Index Counts & Currencies
	local achs = profile.Achievements
	basePlaytimeSeconds = if achs then (achs.PlaytimeSeconds or 0) else 0
	playtimeSyncedClock = os.clock()
	if playtimeTile then playtimeTile.ValueLabel.Text = formatPlaytime(basePlaytimeSeconds) end
	if killsTile then killsTile.ValueLabel.Text = AnimeTheme.FormatNumber(if achs then (achs.MonstersKilled or 0) else 0) end
	if trialTile then trialTile.ValueLabel.Text = "Wave " .. tostring(if achs then (achs.HighestTrialWave or 0) else 0) end
	if raidsTile then raidsTile.ValueLabel.Text = AnimeTheme.FormatNumber(if achs then (achs.TotalRaidsCleared or 0) else 0) end
	if eggsTile then eggsTile.ValueLabel.Text = AnimeTheme.FormatNumber(if achs then (achs.TotalEggsOpened or 0) else 0) end

	-- Index Progress (discovered / total + per-world)
	local discoveredMap = profile.DiscoveredIndex or {}
	local wCounts: { [string]: { disc: number, tot: number } } = {
		DragonBall = { disc = 0, tot = 0 },
		OnePiece = { disc = 0, tot = 0 },
		JujutsuKaisen = { disc = 0, tot = 0 },
	}
	local totalDisc, totalBase = 0, 0
	local seenIds: { [string]: boolean } = {}
	for _, def in pairs(GameConfig.Units) do
		if def.IsBaseIndexUnit == true and wCounts[def.WorldId] and not seenIds[def.Id] then
			seenIds[def.Id] = true
			wCounts[def.WorldId].tot += 1
			totalBase += 1
			if discoveredMap[def.Id] == true then
				wCounts[def.WorldId].disc += 1
				totalDisc += 1
			end
		end
	end
	if indexTile then
		indexTile.ValueLabel.Text = string.format(
			"%d/%d (%d|%d|%d)",
			totalDisc,
			totalBase,
			wCounts.DragonBall.disc,
			wCounts.OnePiece.disc,
			wCounts.JujutsuKaisen.disc
		)
	end

	local streak = if profile.DailyTracking then (profile.DailyTracking.LoginStreak or 0) else 0
	if streakTile then
		streakTile.ValueLabel.Text = string.format("%d %s", streak, if streak == 1 then "Day" else "Days")
	end

	local claimedSum, totalTiers = 0, 0
	local claimedMap = if achs and achs.ClaimedTiers then achs.ClaimedTiers else {}
	for branchKey, bCfg in pairs(GameConfig.Achievements :: { [string]: any }) do
		if type(bCfg) == "table" and type(bCfg.Tiers) == "table" then
			local maxB = #bCfg.Tiers
			totalTiers += maxB
			claimedSum += math.min(maxB, tonumber((claimedMap :: { [string]: number })[branchKey]) or 0)
		end
	end
	if achieveTile then
		achieveTile.ValueLabel.Text = string.format("%d / %d Tiers", claimedSum, totalTiers)
	end

	local currs = (profile.Currencies or {}) :: { [string]: number }
	for _, spec in ipairs(CURRENCY_DISPLAY) do
		local lbl = currencyValueLabels[spec.Key]
		if lbl then
			lbl.Text = AnimeTheme.FormatCompact(math.max(0, math.floor(tonumber(currs[spec.Key]) or 0)))
		end
	end
end

function ProfileModalUI.Init(_controllers: any)
	if initialized then
		return
	end
	initialized = true

	local shell = UIComponents.CreateModalShell({
		ModalId = "Profile",
		Title = "PROFILE",
		GlowTheme = "Profile",
		Size = UDim2.fromOffset(820, 485),
		OnOpened = function()
			refreshProfile()
		end,
	})
	modalShell = shell

	-- Header Banner Card (Avatar, Identity, Pickaxe, Unlocked Worlds, Gamepasses)
	local header = AnimeTheme.CreateInnerCard(
		shell.ContentArea,
		UDim2.new(1, 0, 0, 102),
		UDim2.fromOffset(0, 0),
		AnimeTheme.Colors.Profile.Neon,
		46
	)

	local avatarHolder = Instance.new("Frame")
	avatarHolder.Name = "AvatarFrame"
	avatarHolder.Position = UDim2.fromOffset(12, 13)
	avatarHolder.Size = UDim2.fromOffset(76, 76)
	avatarHolder.BackgroundColor3 = AnimeTheme.Colors.SlotBg
	avatarHolder.BorderSizePixel = 0
	avatarHolder.ZIndex = 48
	avatarHolder.Parent = header
	AnimeTheme.AddCorner(avatarHolder, UDim.new(1, 0))
	local avStroke = Instance.new("UIStroke")
	avStroke.Color = AnimeTheme.Colors.Units.Neon
	avStroke.Thickness = 2.4
	avStroke.Parent = avatarHolder

	local avImg = Instance.new("ImageLabel")
	avImg.Name = "PlayerHeadshot"
	avImg.Size = UDim2.fromScale(1, 1)
	avImg.BackgroundTransparency = 1
	avImg.BorderSizePixel = 0
	avImg.ZIndex = 49
	avImg.Parent = avatarHolder
	AnimeTheme.AddCorner(avImg, UDim.new(1, 0))
	avatarImg = avImg

	task.spawn(function()
		local ok, thumb = pcall(function()
			return Players:GetUserThumbnailAsync(localPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
		end)
		if ok and type(thumb) == "string" and thumb ~= "" and avatarImg then
			avatarImg.Image = thumb
		end
	end)

	displayNameLabel = makeConstrainedLabel(
		header,
		localPlayer.DisplayName,
		UDim2.fromOffset(98, 12),
		UDim2.fromOffset(252, 26),
		Enum.Font.FredokaOne,
		20,
		12,
		AnimeTheme.Colors.TextPrimary,
		Enum.TextXAlignment.Left,
		48,
		1.8
	)

	subIdentityLabel = makeConstrainedLabel(
		header,
		string.format("@%s  |  Lv.1 Stone Pickaxe", localPlayer.Name),
		UDim2.fromOffset(98, 40),
		UDim2.fromOffset(252, 20),
		Enum.Font.GothamBold,
		12,
		9,
		AnimeTheme.Colors.TextGold,
		Enum.TextXAlignment.Left,
		48,
		1.2
	)

	-- Worlds Badge Row (Right Top of Header)
	makeConstrainedLabel(
		header,
		"WORLDS:",
		UDim2.fromOffset(358, 12),
		UDim2.fromOffset(58, 22),
		Enum.Font.FredokaOne,
		11,
		8,
		AnimeTheme.Colors.TextSecondary,
		Enum.TextXAlignment.Left,
		48,
		1.2
	)
	local worldsGrid = Instance.new("Frame")
	worldsGrid.Position = UDim2.fromOffset(418, 11)
	worldsGrid.Size = UDim2.new(1, -428, 0, 24)
	worldsGrid.BackgroundTransparency = 1
	worldsGrid.ZIndex = 48
	worldsGrid.Parent = header
	local wgLayout = Instance.new("UIGridLayout")
	wgLayout.CellSize = UDim2.new(0.324, 0, 1, 0)
	wgLayout.CellPadding = UDim2.fromOffset(4, 0)
	wgLayout.SortOrder = Enum.SortOrder.LayoutOrder
	wgLayout.Parent = worldsGrid

	for idx, spec in ipairs(WORLD_BADGES) do
		local badge = AnimeTheme.CreateInnerCard(worldsGrid, UDim2.fromOffset(100, 24), UDim2.fromOffset(0, 0), AnimeTheme.Colors.MutedBorder, 49)
		badge.LayoutOrder = idx
		local chrome = badge:FindFirstChild("ChromeFrame")
		if chrome and chrome:IsA("ImageLabel") then
			chrome.SliceScale = 0.22
		end
		local lbl = makeConstrainedLabel(
			badge,
			spec.ShortName,
			UDim2.fromOffset(4, 0),
			UDim2.new(1, -8, 1, 0),
			Enum.Font.GothamBold,
			10,
			7,
			AnimeTheme.Colors.TextMuted,
			Enum.TextXAlignment.Center,
			50,
			nil
		)
		worldBadgeRefs[spec.WorldId] = { Frame = badge, Label = lbl, Spec = spec }
	end

	-- Gamepasses Badge Grid (Right Bottom of Header)
	makeConstrainedLabel(
		header,
		"PASSES:",
		UDim2.fromOffset(358, 42),
		UDim2.fromOffset(58, 22),
		Enum.Font.FredokaOne,
		11,
		8,
		AnimeTheme.Colors.TextSecondary,
		Enum.TextXAlignment.Left,
		48,
		1.2
	)
	local gpGrid = Instance.new("Frame")
	gpGrid.Position = UDim2.fromOffset(418, 40)
	gpGrid.Size = UDim2.new(1, -428, 0, 52)
	gpGrid.BackgroundTransparency = 1
	gpGrid.ZIndex = 48
	gpGrid.Parent = header
	local gpLayout = Instance.new("UIGridLayout")
	gpLayout.CellSize = UDim2.new(0.324, 0, 0, 23)
	gpLayout.CellPadding = UDim2.fromOffset(4, 4)
	gpLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gpLayout.Parent = gpGrid

	for idx, spec in ipairs(GAMEPASS_BADGES) do
		local badge = AnimeTheme.CreateInnerCard(gpGrid, UDim2.fromOffset(100, 23), UDim2.fromOffset(0, 0), AnimeTheme.Colors.MutedBorder, 49)
		badge.LayoutOrder = idx
		local chrome = badge:FindFirstChild("ChromeFrame")
		if chrome and chrome:IsA("ImageLabel") then
			chrome.SliceScale = 0.22
		end
		local lbl = makeConstrainedLabel(
			badge,
			spec.ShortName,
			UDim2.fromOffset(4, 0),
			UDim2.new(1, -8, 1, 0),
			Enum.Font.GothamBold,
			10,
			7,
			AnimeTheme.Colors.TextMuted,
			Enum.TextXAlignment.Center,
			50,
			nil
		)
		gpBadgeRefs[spec.Key] = { Frame = badge, Label = lbl, Spec = spec }
	end

	-- Scrollable Dashboard Body
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "ProfileDashboardScroll"
	scroll.Position = UDim2.fromOffset(0, 110)
	scroll.Size = UDim2.new(1, 0, 1, -110)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 46
	scroll.Parent = shell.ContentArea
	AnimeTheme.StyleScrollingFrame(scroll)

	local bodyListLayout = Instance.new("UIListLayout")
	bodyListLayout.FillDirection = Enum.FillDirection.Vertical
	bodyListLayout.Padding = UDim.new(0, 8)
	bodyListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bodyListLayout.Parent = scroll

	local scrollPad = Instance.new("UIPadding")
	scrollPad.PaddingRight = UDim.new(0, 8)
	scrollPad.PaddingBottom = UDim.new(0, 8)
	scrollPad.Parent = scroll

	-- SECTION 1: Squad Power & Active Team
	local sec1 = makeSectionHeader(scroll, 1, "TOTAL SQUAD POWER & ACTIVE TEAM", AnimeTheme.Colors.Units.Neon)
	local s1Grid = Instance.new("Frame")
	s1Grid.LayoutOrder = 2
	s1Grid.Size = UDim2.new(1, 0, 0, 50)
	s1Grid.BackgroundTransparency = 1
	s1Grid.ZIndex = 48
	s1Grid.Parent = sec1
	local s1Layout = Instance.new("UIGridLayout")
	s1Layout.CellSize = UDim2.new(0.244, 0, 0, 48)
	s1Layout.CellPadding = UDim2.fromOffset(6, 0)
	s1Layout.SortOrder = Enum.SortOrder.LayoutOrder
	s1Layout.Parent = s1Grid

	powerTile = createStatTile(s1Grid, 1, "TOTAL SQUAD POWER", AnimeTheme.Colors.TextGold)
	dmgTile = createStatTile(s1Grid, 2, "TOTAL SQUAD DMG", AnimeTheme.Colors.StatDMG)
	hpTile = createStatTile(s1Grid, 3, "TOTAL SQUAD HP", AnimeTheme.Colors.StatHP)
	spdTile = createStatTile(s1Grid, 4, "AVG SQUAD SPD", AnimeTheme.Colors.StatSPD)

	squadSummaryLabel = makeConstrainedLabel(
		sec1,
		"Squad Slots: 0 / 2  |  Commander Skill: --",
		UDim2.fromOffset(0, 0),
		UDim2.new(1, 0, 0, 18),
		Enum.Font.GothamBold,
		11,
		8,
		AnimeTheme.Colors.TextCyan,
		Enum.TextXAlignment.Left,
		49,
		1.2
	)
	squadSummaryLabel.LayoutOrder = 3

	local teamFrame = Instance.new("Frame")
	teamFrame.LayoutOrder = 4
	teamFrame.Size = UDim2.new(1, 0, 0, 10)
	teamFrame.AutomaticSize = Enum.AutomaticSize.Y
	teamFrame.BackgroundTransparency = 1
	teamFrame.ZIndex = 48
	teamFrame.Parent = sec1
	teamRosterFrame = teamFrame

	local teamLayout = Instance.new("UIGridLayout")
	teamLayout.CellSize = UDim2.new(0.326, 0, 0, 24)
	teamLayout.CellPadding = UDim2.fromOffset(6, 4)
	teamLayout.SortOrder = Enum.SortOrder.LayoutOrder
	teamLayout.Parent = teamFrame

	-- SECTION 2: Multipliers & Bonuses
	local sec2 = makeSectionHeader(scroll, 2, "MULTIPLIERS & BONUSES", AnimeTheme.Colors.Settings.Neon)
	local s2Grid = Instance.new("Frame")
	s2Grid.LayoutOrder = 2
	s2Grid.Size = UDim2.new(1, 0, 0, 102)
	s2Grid.BackgroundTransparency = 1
	s2Grid.ZIndex = 48
	s2Grid.Parent = sec2
	local s2Layout = Instance.new("UIGridLayout")
	s2Layout.CellSize = UDim2.new(0.326, 0, 0, 48)
	s2Layout.CellPadding = UDim2.fromOffset(6, 6)
	s2Layout.SortOrder = Enum.SortOrder.LayoutOrder
	s2Layout.Parent = s2Grid

	luckBonusTile = createStatTile(s2Grid, 1, "TOTAL GACHA LUCK", AnimeTheme.Colors.TextGreen)
	globalDmgTile = createStatTile(s2Grid, 2, "GLOBAL SQUAD DMG %", AnimeTheme.Colors.ActionOrange.Light)
	eggSpeedTile = createStatTile(s2Grid, 3, "EGG HATCH SPEED", AnimeTheme.Colors.Index.Neon)
	rareOreTile = createStatTile(s2Grid, 4, "RARE ORE DROP", AnimeTheme.Colors.Inventory.Neon)
	unitBagTile = createStatTile(s2Grid, 5, "UNIT BAG CAPACITY", AnimeTheme.Colors.Units.Neon)
	equipBagTile = createStatTile(s2Grid, 6, "EQUIPMENT BAG", AnimeTheme.Colors.Equipment.Neon)

	-- SECTION 3: Lifetime Records & All Currencies
	local sec3 = makeSectionHeader(scroll, 3, "LIFETIME RECORDS & CURRENCIES", AnimeTheme.Colors.Profile.Neon)
	local s3Grid = Instance.new("Frame")
	s3Grid.LayoutOrder = 2
	s3Grid.Size = UDim2.new(1, 0, 0, 102)
	s3Grid.BackgroundTransparency = 1
	s3Grid.ZIndex = 48
	s3Grid.Parent = sec3
	local s3Layout = Instance.new("UIGridLayout")
	s3Layout.CellSize = UDim2.new(0.244, 0, 0, 48)
	s3Layout.CellPadding = UDim2.fromOffset(6, 6)
	s3Layout.SortOrder = Enum.SortOrder.LayoutOrder
	s3Layout.Parent = s3Grid

	playtimeTile = createStatTile(s3Grid, 1, "PLAYTIME", AnimeTheme.Colors.TextCyan)
	killsTile = createStatTile(s3Grid, 2, "MONSTERS KILLED", AnimeTheme.Colors.StatDMG)
	trialTile = createStatTile(s3Grid, 3, "HIGHEST TRIAL WAVE", AnimeTheme.Colors.ActionOrange.Light)
	raidsTile = createStatTile(s3Grid, 4, "RAIDS CLEARED", AnimeTheme.Colors.TextPink)
	eggsTile = createStatTile(s3Grid, 5, "EGGS OPENED", AnimeTheme.Colors.TextGold)
	indexTile = createStatTile(s3Grid, 6, "INDEX DISCOVERED", AnimeTheme.Colors.Index.Neon)
	streakTile = createStatTile(s3Grid, 7, "LOGIN STREAK", AnimeTheme.Colors.TextGreen)
	achieveTile = createStatTile(s3Grid, 8, "ACHIEVEMENTS", AnimeTheme.Colors.Units.Neon)

	local currGrid = Instance.new("Frame")
	currGrid.LayoutOrder = 3
	currGrid.Size = UDim2.new(1, 0, 0, 52)
	currGrid.BackgroundTransparency = 1
	currGrid.ZIndex = 48
	currGrid.Parent = sec3
	local cLayout = Instance.new("UIGridLayout")
	cLayout.CellSize = UDim2.new(0.16, 0, 0, 50)
	cLayout.CellPadding = UDim2.fromOffset(5, 0)
	cLayout.SortOrder = Enum.SortOrder.LayoutOrder
	cLayout.Parent = currGrid

	for idx, spec in ipairs(CURRENCY_DISPLAY) do
		local card = AnimeTheme.CreateInnerCard(currGrid, UDim2.fromOffset(100, 50), UDim2.fromOffset(0, 0), spec.Color, 49)
		card.LayoutOrder = idx
		local cChrome = card:FindFirstChild("ChromeFrame")
		if cChrome and cChrome:IsA("ImageLabel") then
			cChrome.SliceScale = 0.22
		end

		AnimeIcons.CreateImage(card, spec.ArtKey, {
			Name = "CurrIconAI",
			Position = UDim2.fromOffset(7, 7),
			Size = UDim2.fromOffset(18, 18),
			DropShadow = false,
			ZIndex = 51,
		})

		makeConstrainedLabel(
			card,
			spec.Label,
			UDim2.fromOffset(27, 7),
			UDim2.new(1, -33, 0, 16),
			Enum.Font.GothamBold,
			9,
			7,
			AnimeTheme.Colors.TextSecondary,
			Enum.TextXAlignment.Left,
			51,
			nil
		)

		local vLbl = makeConstrainedLabel(
			card,
			"0",
			UDim2.fromOffset(7, 25),
			UDim2.new(1, -14, 0, 18),
			Enum.Font.FredokaOne,
			13,
			8,
			spec.Color,
			Enum.TextXAlignment.Center,
			51,
			1.4
		)
		currencyValueLabels[spec.Key] = vLbl
	end
end

function ProfileModalUI.Start()
	if started then
		return
	end
	started = true

	UIComponents.EnsureProfileSyncStarted()
	UIComponents.OnProfileChanged(function()
		if modalShell and modalShell.IsOpen() then
			refreshProfile()
		end
	end)
	UIComponents.OnBuffsChanged(function()
		if modalShell and modalShell.IsOpen() then
			refreshProfile()
		end
	end)

	-- Live 1-second Playtime clock update in-place while Profile modal is open
	task.spawn(function()
		while true do
			task.wait(1.0)
			if modalShell and modalShell.IsOpen() and playtimeTile then
				local liveSec = basePlaytimeSeconds + math.max(0, math.floor(os.clock() - playtimeSyncedClock))
				playtimeTile.ValueLabel.Text = formatPlaytime(liveSec)
			end
		end
	end)
end

return ProfileModalUI
