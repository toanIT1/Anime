--!strict

local AnimeTheme = require(script.Parent.AnimeTheme)

local AnimeIcons = {}

-- 1-Line PNG Icon Upgrade Table:
-- Paste real "rbxassetid://ID" strings here to swap any Luau vector icon automatically.
AnimeIcons.CustomAssetIds = {
	Store        = "",
	Units        = "",
	Index        = "",
	Achievements = "",
	Settings     = "",
	Coin         = "",
	Skill        = "",
	Sprint       = "",
	Teleport     = "",
	Gifts        = "",
	AutoClick    = "",
	EquipBest    = "",
	Weapon       = "",
	Armor        = "",
	Boots        = "",
	Necklace     = "",
} :: { [string]: string }

local function tryAttachCustomImage(parent: Frame, key: string, c0: Color3, c1: Color3): boolean
	local id = AnimeIcons.CustomAssetIds[key]
	if id and id ~= "" then
		local img = Instance.new("ImageLabel")
		img.Name = "CustomIcon_" .. key
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.ScaleType = Enum.ScaleType.Fit
		img.Image = id
		img.ZIndex = (parent.ZIndex or 18) + 1
		img.Parent = parent
		AnimeTheme.AddGradient(img, c0, c1, 45)
		return true
	end
	return false
end

local function part(
	parent: Instance,
	size: UDim2,
	pos: UDim2,
	color: Color3,
	rot: number?,
	zOffset: number?,
	corner: UDim?
): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = color
	f.Rotation = rot or 0
	f.BorderSizePixel = 0
	f.ZIndex = (if parent:IsA("GuiObject") then parent.ZIndex else 18) + (zOffset or 1)
	f.Parent = parent
	if corner then
		AnimeTheme.AddCorner(f, corner)
	end
	AnimeTheme.AddStroke(f, 1.4, AnimeTheme.Colors.StrokeBlack, 0)
	return f
end

-- 1. STORE BASKET (Pink-Gold Neon Banner Icon)
function AnimeIcons.DrawStoreBasket(parent: Frame)
	if tryAttachCustomImage(parent, "Store", Color3.fromHex("#F472B6"), Color3.fromHex("#FDE047")) then return end
	part(parent, UDim2.fromScale(0.11, 0.36), UDim2.fromScale(0.32, 0.28), Color3.fromHex("#FDE047"), 28, 1, UDim.new(1, 0))
	part(parent, UDim2.fromScale(0.11, 0.36), UDim2.fromScale(0.68, 0.28), Color3.fromHex("#FDE047"), -28, 1, UDim.new(1, 0))
	local rim = part(parent, UDim2.fromScale(0.92, 0.17), UDim2.fromScale(0.50, 0.42), Color3.fromHex("#F472B6"), 0, 3, UDim.new(0, 4))
	AnimeTheme.AddGradient(rim, Color3.fromHex("#F472B6"), Color3.fromHex("#FDE047"), 0)
	local body = part(parent, UDim2.fromScale(0.78, 0.44), UDim2.fromScale(0.50, 0.68), Color3.fromHex("#EC4899"), 0, 2, UDim.new(0, 6))
	AnimeTheme.AddGradient(body, Color3.fromHex("#F472B6"), Color3.fromHex("#F59E0B"), 45)
	for _, xPos in ipairs({ 0.34, 0.50, 0.66 }) do
		part(parent, UDim2.fromScale(0.08, 0.24), UDim2.fromScale(xPos, 0.68), Color3.fromHex("#1F0B16"), 0, 4, UDim.new(1, 0))
	end
end

-- 2. UNITS WARRIOR STAR (Gold Neon Square)
function AnimeIcons.DrawUnitsStar(parent: Frame)
	if tryAttachCustomImage(parent, "Units", Color3.fromHex("#FEF08A"), Color3.fromHex("#D97706")) then return end
	for _, deg in ipairs({ 0, 90 }) do
		local blade = part(parent, UDim2.fromScale(0.24, 0.88), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#FDE047"), deg, 2, UDim.new(0, 4))
		AnimeTheme.AddGradient(blade, Color3.fromHex("#FEF08A"), Color3.fromHex("#CA8A04"), 90)
	end
	for _, deg in ipairs({ 45, 135 }) do
		local sub = part(parent, UDim2.fromScale(0.20, 0.64), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#F59E0B"), deg, 1, UDim.new(0, 3))
		AnimeTheme.AddGradient(sub, Color3.fromHex("#FBBF24"), Color3.fromHex("#92400E"), 45)
	end
	local core = part(parent, UDim2.fromScale(0.32, 0.32), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#FFFBEB"), 45, 3, UDim.new(0, 3))
	AnimeTheme.AddGradient(core, Color3.fromHex("#FFFFFF"), Color3.fromHex("#F59E0B"), 45)
end

-- 3. INDEX OPEN GRIMOIRE (Cyan/Purple Neon Square)
function AnimeIcons.DrawIndexBook(parent: Frame)
	if tryAttachCustomImage(parent, "Index", Color3.fromHex("#7DD3FC"), Color3.fromHex("#C084FC")) then return end
	part(parent, UDim2.fromScale(0.90, 0.58), UDim2.fromScale(0.5, 0.56), Color3.fromHex("#1E3A8A"), 0, 1, UDim.new(0, 5))
	local leftPage = part(parent, UDim2.fromScale(0.40, 0.52), UDim2.fromScale(0.30, 0.50), Color3.fromHex("#E0F2FE"), -8, 2, UDim.new(0, 4))
	AnimeTheme.AddGradient(leftPage, Color3.fromHex("#FFFFFF"), Color3.fromHex("#7DD3FC"), 90)
	local rightPage = part(parent, UDim2.fromScale(0.40, 0.52), UDim2.fromScale(0.70, 0.50), Color3.fromHex("#BAE6FD"), 8, 2, UDim.new(0, 4))
	AnimeTheme.AddGradient(rightPage, Color3.fromHex("#F0F9FF"), Color3.fromHex("#38BDF8"), 90)
	part(parent, UDim2.fromScale(0.16, 0.16), UDim2.fromScale(0.30, 0.50), Color3.fromHex("#A855F7"), 45, 3, UDim.new(0, 2))
	part(parent, UDim2.fromScale(0.16, 0.16), UDim2.fromScale(0.70, 0.50), Color3.fromHex("#38BDF8"), 0, 3, UDim.new(1, 0))
end

-- 4. ACHIEVEMENTS SCROLL (Orange-Gold Neon Square)
function AnimeIcons.DrawAchieveScroll(parent: Frame)
	if tryAttachCustomImage(parent, "Achievements", Color3.fromHex("#FDE047"), Color3.fromHex("#EA580C")) then return end
	local paper = part(parent, UDim2.fromScale(0.56, 0.62), UDim2.fromScale(0.5, 0.50), Color3.fromHex("#FB923C"), -8, 2, UDim.new(0, 4))
	AnimeTheme.AddGradient(paper, Color3.fromHex("#FDE047"), Color3.fromHex("#EA580C"), 90)
	part(parent, UDim2.fromScale(0.76, 0.16), UDim2.fromScale(0.46, 0.22), Color3.fromHex("#F59E0B"), -8, 3, UDim.new(1, 0))
	part(parent, UDim2.fromScale(0.76, 0.16), UDim2.fromScale(0.54, 0.78), Color3.fromHex("#DC2626"), -8, 3, UDim.new(1, 0))
	part(parent, UDim2.fromScale(0.11, 0.24), UDim2.fromScale(0.49, 0.44), Color3.fromHex("#FFFBEB"), -8, 4, UDim.new(0, 2))
	part(parent, UDim2.fromScale(0.11, 0.11), UDim2.fromScale(0.52, 0.62), Color3.fromHex("#FFFBEB"), -8, 4, UDim.new(1, 0))
end

-- 5. SETTINGS GEAR (Green Neon Square)
function AnimeIcons.DrawGear(parent: Frame)
	if tryAttachCustomImage(parent, "Settings", Color3.fromHex("#86EFAC"), Color3.fromHex("#16A34A")) then return end
	for _, deg in ipairs({ 0, 45, 90, 135 }) do
		part(parent, UDim2.fromScale(0.19, 0.86), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#86EFAC"), deg, 1, UDim.new(0, 3))
	end
	local disc = part(parent, UDim2.fromScale(0.60, 0.60), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#DCFCE7"), 0, 2, UDim.new(1, 0))
	AnimeTheme.AddGradient(disc, Color3.fromHex("#FFFFFF"), Color3.fromHex("#22C55E"), 45)
	part(parent, UDim2.fromScale(0.26, 0.26), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#081D11"), 0, 3, UDim.new(1, 0))
end

-- 6. GOLD COIN (TopCoinPill)
function AnimeIcons.DrawGoldCoin(parent: Frame)
	if tryAttachCustomImage(parent, "Coin", Color3.fromHex("#FEF08A"), Color3.fromHex("#D97706")) then return end
	local coin = part(parent, UDim2.fromScale(0.92, 0.92), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#FBBF24"), 0, 1, UDim.new(1, 0))
	AnimeTheme.AddGradient(coin, Color3.fromHex("#FEF08A"), Color3.fromHex("#D97706"), 45)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.TextSize = 14
	lbl.TextColor3 = Color3.fromHex("#78350F")
	lbl.Text = "G"
	lbl.ZIndex = coin.ZIndex + 1
	lbl.Parent = coin
end

-- 7. COMMANDER SKILL BURST
function AnimeIcons.DrawSkillBurst(parent: Frame)
	if tryAttachCustomImage(parent, "Skill", Color3.fromHex("#FEF08A"), Color3.fromHex("#EA580C")) then return end
	for _, deg in ipairs({ 0, 45, 90, 135 }) do
		part(parent, UDim2.fromScale(0.20, 0.84), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#FDE047"), deg, 1, UDim.new(1, 0))
	end
	part(parent, UDim2.fromScale(0.36, 0.36), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#FFFFFF"), 0, 2, UDim.new(1, 0))
end

-- 8. SPRINT LIGHTNING BOLT
function AnimeIcons.DrawSprintBolt(parent: Frame)
	if tryAttachCustomImage(parent, "Sprint", Color3.fromHex("#FFFFFF"), Color3.fromHex("#4ADE80")) then return end
	part(parent, UDim2.fromScale(0.22, 0.48), UDim2.fromScale(0.55, 0.33), Color3.fromHex("#FFFFFF"), 24, 2, UDim.new(0, 2))
	part(parent, UDim2.fromScale(0.38, 0.14), UDim2.fromScale(0.50, 0.50), Color3.fromHex("#FEF08A"), -10, 3, UDim.new(0, 2))
	part(parent, UDim2.fromScale(0.22, 0.48), UDim2.fromScale(0.45, 0.67), Color3.fromHex("#FFFFFF"), 24, 2, UDim.new(0, 2))
end

-- 9. AUTO-CLICK TARGET CROSSHAIR
function AnimeIcons.DrawAutoClick(parent: Frame)
	if tryAttachCustomImage(parent, "AutoClick", Color3.fromHex("#7DD3FC"), Color3.fromHex("#0284C7")) then return end
	part(parent, UDim2.fromScale(0.76, 0.76), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#081722"), 0, 1, UDim.new(1, 0))
	part(parent, UDim2.fromScale(0.14, 0.86), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#38BDF8"), 0, 2, UDim.new(1, 0))
	part(parent, UDim2.fromScale(0.86, 0.14), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#38BDF8"), 0, 2, UDim.new(1, 0))
	part(parent, UDim2.fromScale(0.30, 0.30), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#FDE047"), 45, 3, UDim.new(1, 0))
end

-- 10. TELEPORT VORTEX MINI ICON
function AnimeIcons.DrawTeleportPortal(parent: Frame)
	if tryAttachCustomImage(parent, "Teleport", Color3.fromHex("#5EEAD4"), Color3.fromHex("#0D9488")) then return end
	local r = part(parent, UDim2.fromScale(0.84, 0.84), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#0F766E"), 0, 1, UDim.new(1, 0))
	AnimeTheme.AddStroke(r, 1.8, Color3.fromHex("#5EEAD4"), 0)
	part(parent, UDim2.fromScale(0.48, 0.48), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#2DD4BF"), 45, 2, UDim.new(1, 0))
	part(parent, UDim2.fromScale(0.20, 0.20), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#FFFFFF"), 0, 3, UDim.new(1, 0))
end

-- 11. GIFT BOX MINI ICON
function AnimeIcons.DrawGiftBox(parent: Frame)
	if tryAttachCustomImage(parent, "Gifts", Color3.fromHex("#FDE047"), Color3.fromHex("#EA580C")) then return end
	part(parent, UDim2.fromScale(0.72, 0.54), UDim2.fromScale(0.5, 0.62), Color3.fromHex("#FBBF24"), 0, 1, UDim.new(0, 4))
	part(parent, UDim2.fromScale(0.84, 0.22), UDim2.fromScale(0.5, 0.34), Color3.fromHex("#FDE047"), 0, 2, UDim.new(0, 3))
	part(parent, UDim2.fromScale(0.16, 0.64), UDim2.fromScale(0.5, 0.58), Color3.fromHex("#EC4899"), 0, 3, UDim.new(0, 2))
end

-- 12. GEAR SLOT VECTOR ART (Weapon / Armor / Boots / Necklace)
function AnimeIcons.DrawGearSlotIcon(parent: Frame, slot: string)
	if tryAttachCustomImage(parent, slot, Color3.fromHex("#7DD3FC"), Color3.fromHex("#38BDF8")) then return end
	if slot == "Weapon" then
		local blade = part(parent, UDim2.fromScale(0.16, 0.76), UDim2.fromScale(0.52, 0.46), Color3.fromHex("#E2E8F0"), 42, 2, UDim.new(0, 3))
		AnimeTheme.AddGradient(blade, Color3.fromHex("#FFFFFF"), Color3.fromHex("#38BDF8"), 90)
		part(parent, UDim2.fromScale(0.44, 0.12), UDim2.fromScale(0.36, 0.64), Color3.fromHex("#FBBF24"), 42, 3, UDim.new(0, 2))
		part(parent, UDim2.fromScale(0.12, 0.26), UDim2.fromScale(0.28, 0.72), Color3.fromHex("#78350F"), 42, 1, UDim.new(0, 2))
	elseif slot == "Armor" then
		local chest = part(parent, UDim2.fromScale(0.62, 0.66), UDim2.fromScale(0.5, 0.52), Color3.fromHex("#3B82F6"), 0, 1, UDim.new(0, 6))
		AnimeTheme.AddGradient(chest, Color3.fromHex("#7DD3FC"), Color3.fromHex("#1D4ED8"), 90)
		part(parent, UDim2.fromScale(0.84, 0.24), UDim2.fromScale(0.5, 0.30), Color3.fromHex("#60A5FA"), 0, 2, UDim.new(0, 4))
		part(parent, UDim2.fromScale(0.26, 0.26), UDim2.fromScale(0.5, 0.50), Color3.fromHex("#FDE047"), 45, 3, UDim.new(0, 2))
	elseif slot == "Boots" then
		part(parent, UDim2.fromScale(0.28, 0.64), UDim2.fromScale(0.40, 0.48), Color3.fromHex("#2DD4BF"), 0, 1, UDim.new(0, 4))
		part(parent, UDim2.fromScale(0.58, 0.24), UDim2.fromScale(0.54, 0.70), Color3.fromHex("#0F766E"), 0, 2, UDim.new(0, 4))
		part(parent, UDim2.fromScale(0.24, 0.14), UDim2.fromScale(0.36, 0.26), Color3.fromHex("#FDE047"), 0, 3, UDim.new(1, 0))
	else
		-- Necklace
		local ring = part(parent, UDim2.fromScale(0.64, 0.54), UDim2.fromScale(0.5, 0.38), Color3.fromHex("#0A0D16"), 0, 1, UDim.new(1, 0))
		AnimeTheme.AddStroke(ring, 2.0, Color3.fromHex("#FBBF24"), 0)
		local gem = part(parent, UDim2.fromScale(0.34, 0.34), UDim2.fromScale(0.5, 0.68), Color3.fromHex("#EC4899"), 45, 2, UDim.new(0, 3))
		AnimeTheme.AddGradient(gem, Color3.fromHex("#F472B6"), Color3.fromHex("#9D174D"), 45)
	end
end

-- 13. STORE VERTICAL CARD ART (Gamepasses)
function AnimeIcons.DrawStoreCardArt(parent: Frame, artType: string)
	if artType == "SquadSlots" then
		part(parent, UDim2.fromScale(0.26, 0.50), UDim2.fromScale(0.30, 0.52), Color3.fromHex("#38BDF8"), -10, 1, UDim.new(0, 6))
		part(parent, UDim2.fromScale(0.26, 0.50), UDim2.fromScale(0.70, 0.52), Color3.fromHex("#F59E0B"), 10, 1, UDim.new(0, 6))
		part(parent, UDim2.fromScale(0.32, 0.60), UDim2.fromScale(0.50, 0.48), Color3.fromHex("#4ADE80"), 0, 2, UDim.new(0, 7))
		local badge = Instance.new("TextLabel")
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = UDim2.fromScale(0.74, 0.74)
		badge.Size = UDim2.fromOffset(36, 22)
		badge.BackgroundTransparency = 1
		badge.Font = Enum.Font.FredokaOne
		badge.TextSize = 20
		badge.TextColor3 = Color3.fromHex("#FDE047")
		badge.Text = "+2"
		badge.ZIndex = (parent.ZIndex or 48) + 5
		badge.Parent = parent
		AnimeTheme.ApplyTextStroke(badge, 2.0)
	elseif artType == "RemoteSummon" then
		local cap = part(parent, UDim2.fromScale(0.44, 0.72), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#C084FC"), 28, 2, UDim.new(1, 0))
		AnimeTheme.AddGradient(cap, Color3.fromHex("#A855F7"), Color3.fromHex("#FBBF24"), 90)
		part(parent, UDim2.fromScale(0.48, 0.10), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#FFFFFF"), 28, 3, UDim.new(0, 2))
	elseif artType == "Teleport" then
		local r1 = part(parent, UDim2.fromScale(0.68, 0.68), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#0284C7"), 0, 1, UDim.new(1, 0))
		AnimeTheme.AddStroke(r1, 2.5, Color3.fromHex("#7DD3FC"), 0)
		part(parent, UDim2.fromScale(0.40, 0.40), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#38BDF8"), 45, 2, UDim.new(1, 0))
		part(parent, UDim2.fromScale(0.18, 0.18), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#FFFFFF"), 0, 3, UDim.new(1, 0))
	elseif artType == "MineOre" then
		part(parent, UDim2.fromScale(0.14, 0.70), UDim2.fromScale(0.44, 0.54), Color3.fromHex("#92400E"), -35, 1, UDim.new(0, 2))
		part(parent, UDim2.fromScale(0.58, 0.14), UDim2.fromScale(0.36, 0.34), Color3.fromHex("#38BDF8"), -35, 2, UDim.new(0, 4))
		part(parent, UDim2.fromScale(0.30, 0.30), UDim2.fromScale(0.68, 0.66), Color3.fromHex("#F87171"), 45, 3, UDim.new(0, 2))
		local badge = Instance.new("TextLabel")
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = UDim2.fromScale(0.76, 0.28)
		badge.Size = UDim2.fromOffset(32, 20)
		badge.BackgroundTransparency = 1
		badge.Font = Enum.Font.FredokaOne
		badge.TextSize = 18
		badge.TextColor3 = Color3.fromHex("#4ADE80")
		badge.Text = "x2"
		badge.ZIndex = (parent.ZIndex or 48) + 5
		badge.Parent = parent
		AnimeTheme.ApplyTextStroke(badge, 1.8)
	end
end

-- 14. STORE BOOST & ITEM CARD ART
function AnimeIcons.DrawBoostCardArt(parent: Frame, productKey: string)
	if productKey == "DP_ShopMythicUnit" then
		AnimeIcons.DrawUnitsStar(parent)
	elseif productKey == "DP_LuckPotion30m" then
		part(parent, UDim2.fromScale(0.28, 0.16), UDim2.fromScale(0.5, 0.24), Color3.fromHex("#92400E"), 0, 2, UDim.new(0, 2))
		local flask = part(parent, UDim2.fromScale(0.58, 0.56), UDim2.fromScale(0.5, 0.62), Color3.fromHex("#22C55E"), 0, 1, UDim.new(1, 0))
		AnimeTheme.AddGradient(flask, Color3.fromHex("#86EFAC"), Color3.fromHex("#15803D"), 45)
	elseif productKey == "DP_DamagePotion30m" then
		part(parent, UDim2.fromScale(0.28, 0.16), UDim2.fromScale(0.5, 0.24), Color3.fromHex("#92400E"), 0, 2, UDim.new(0, 2))
		local flask = part(parent, UDim2.fromScale(0.58, 0.56), UDim2.fromScale(0.5, 0.62), Color3.fromHex("#EF4444"), 0, 1, UDim.new(1, 0))
		AnimeTheme.AddGradient(flask, Color3.fromHex("#FB923C"), Color3.fromHex("#B91C1C"), 45)
	elseif productKey == "DP_InstantRevive" then
		part(parent, UDim2.fromScale(0.24, 0.70), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#38BDF8"), 0, 2, UDim.new(0, 3))
		part(parent, UDim2.fromScale(0.70, 0.24), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#4ADE80"), 0, 2, UDim.new(0, 3))
	elseif productKey == "DP_ServerBuff15m" then
		local core = part(parent, UDim2.fromScale(0.68, 0.68), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#A855F7"), 45, 1, UDim.new(0, 8))
		AnimeTheme.AddGradient(core, Color3.fromHex("#E879F9"), Color3.fromHex("#6B21A8"), 45)
		part(parent, UDim2.fromScale(0.30, 0.30), UDim2.fromScale(0.5, 0.5), Color3.fromHex("#FDE047"), 0, 2, UDim.new(1, 0))
	elseif productKey == "DP_ResourceBundle" then
		AnimeIcons.DrawGoldCoin(parent)
	else
		-- Protection Hammer
		part(parent, UDim2.fromScale(0.14, 0.68), UDim2.fromScale(0.50, 0.58), Color3.fromHex("#92400E"), -20, 1, UDim.new(0, 2))
		local head = part(parent, UDim2.fromScale(0.58, 0.26), UDim2.fromScale(0.46, 0.30), Color3.fromHex("#60A5FA"), -20, 2, UDim.new(0, 4))
		AnimeTheme.AddGradient(head, Color3.fromHex("#BAE6FD"), Color3.fromHex("#2563EB"), 90)
	end
end

return AnimeIcons
