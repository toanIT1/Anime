--!strict

local AnimeArtManifest = require(script.Parent.AnimeArtManifest)

export type ImageOpts = {
	Name: string?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	Tint: Color3?,
	Gradient: { Color3 }?,
	GradientRotation: number?,
	DropShadow: boolean?,
	ZIndex: number?,
	UseSlice: boolean?,
	TileSize: UDim2?,
	ImageTransparency: number?,
	ScaleType: Enum.ScaleType?,
	ShowPlaceholderTag: boolean?,
	KeepAspectRatio: boolean?,
}

local AnimeIcons = {}

-- Full-color painted RPG assets: always preserve original vibrant artwork (never flatten with monochrome tint)
local FULL_COLOR_ART_KEYS: { [string]: boolean } = {
	Store_SquadSlots = true,
	Store_RemoteSummon = true,
	Store_MineOre = true,
	Store_RobuxIcon = true,
	Equip_Weapon = true,
	Equip_Necklace = true,
	Summon_GemCrystal = true,
	Summon_ShopPack = true,
	Summon_ShopLuck = true,
	Summon_ShopServer = true,
	Summon_ShopMythic = true,
	Summon_ShopRemote = true,
	Summon_ShopSquad = true,
	Summon_RobuxBadge = true,
	Equip_Wep_T1_IronBlade = true,
	Equip_Neck_T1_CopperCharm = true,
	Equip_Wep_T2_MythrilCleaver = true,
	Equip_Neck_T2_MythrilPendant = true,
	Equip_Wep_T3_CelestialEdge = true,
	Equip_Neck_T3_VoidHeart = true,
}

-- Rich 3-stop diagonal (135 deg) metallic & gemstone gradients for vector icons (eliminates flat white/monochrome look)
local DEFAULT_ICON_GRADIENTS: { [string]: ColorSequence } = {
	Coin = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFBEB")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#FACC15")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#B45309")),
	}),
	Store = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FEF08A")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#FB7185")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#BE123C")),
	}),
	Nav_Inventory = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FEF9C3")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#F59E0B")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#B45309")),
	}),
	Settings = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#E0F2FE")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#38BDF8")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#0369A1")),
	}),
	Nav_Profile = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#F3E8FF")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#A855F7")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#6D28D9")),
	}),
	Sprint = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#D1FAE5")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#34D399")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#047857")),
	}),
	Units = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FEF08A")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#F59E0B")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#C2410C")),
	}),
	Index = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#F3E8FF")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#C084FC")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#7E22CE")),
	}),
	Achievements = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FEF9C3")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#FACC15")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#D97706")),
	}),
	Skill = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FED7AA")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#F97316")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#DC2626")),
	}),
	Teleport = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#CFFAFE")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#22D3EE")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#2563EB")),
	}),
	Store_Teleport = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#CFFAFE")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#22D3EE")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#2563EB")),
	}),
	AutoClick = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#BAE6FD")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#38BDF8")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#4F46E5")),
	}),
	Store_AutoClick = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#BAE6FD")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#38BDF8")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#4F46E5")),
	}),
	Store_PotentialReset = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FEF08A")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#38BDF8")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#8B5CF6")),
	}),
	Stat_DMG = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FECACA")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#EF4444")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#991B1B")),
	}),
	Stat_HP = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#BBF7D0")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#22C55E")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#15803D")),
	}),
	Stat_SPD = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#CFFAFE")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#22D3EE")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#0284C7")),
	}),
	Icon_LockClosed = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FEF08A")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#EAB308")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#92400E")),
	}),
	Icon_IndexLocked = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#E2E8F0")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#94A3B8")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#475569")),
	}),
	Icon_SearchGlass = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#E0F2FE")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#38BDF8")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#0369A1")),
	}),
	Icon_ArrowLeft = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
		ColorSequenceKeypoint.new(0.50, Color3.fromHex("#CBD5E1")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#64748B")),
	}),
	Icon_ArrowRight = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
		ColorSequenceKeypoint.new(0.50, Color3.fromHex("#CBD5E1")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#64748B")),
	}),
	Achieve_Online = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#BAE6FD")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#38BDF8")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#0284C7")),
	}),
	Achieve_Kills = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FECACA")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#F87171")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#B91C1C")),
	}),
	Achieve_Trial = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FEF08A")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#FACC15")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#B45309")),
	}),
	Achieve_Eggs = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#F5D0FE")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#E879F9")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#9333EA")),
	}),
	Achieve_Raids = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FED7AA")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#FB923C")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#C2410C")),
	}),
	Equip_Armor = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#E0F2FE")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#60A5FA")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#1D4ED8")),
	}),
	Equip_Boots = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, Color3.fromHex("#A7F3D0")),
		ColorSequenceKeypoint.new(0.45, Color3.fromHex("#34D399")),
		ColorSequenceKeypoint.new(1.0, Color3.fromHex("#047857")),
	}),
}

local function applyDefaultIconGradient(img: ImageLabel, artKey: string)
	local existing = img:FindFirstChild("AutoIconGradient")
	local seq = DEFAULT_ICON_GRADIENTS[artKey]
	if seq and not img:FindFirstChild("ArtGradient") then
		local g: UIGradient
		if existing and existing:IsA("UIGradient") then
			g = existing
		else
			g = Instance.new("UIGradient")
			g.Name = "AutoIconGradient"
			g.Parent = img
		end
		g.Rotation = 135
		g.Color = seq
	elseif existing then
		existing:Destroy()
	end
end

AnimeIcons.NavigationKeys = {
	Store = "Store",
	Units = "Units",
	Index = "Index",
	Achievements = "Achievements",
	Settings = "Settings",
	Teleport = "Teleport",
	AutoClick = "AutoClick",
	Inventory = "Nav_Inventory",
	Profile = "Nav_Profile",
}

local bootSummaryWarned = false

local function maybeEmitSummaryWarn()
	if bootSummaryWarned then
		return
	end
	bootSummaryWarned = true
	task.defer(function()
		local total, missing = AnimeArtManifest.CountTotalAndMissing()
		if missing > 0 then
			warn(string.format(
				"[AnimeIcons] %d/%d AI UI art assets not yet linked in AnimeArtManifest / ReplicatedStorage.UIArt (see assets/ui_art/UPLOAD_GUIDE.md).",
				missing,
				total
			))
		end
	end)
end

local function applySliceOrScale(img: ImageLabel, artKey: string, opts: ImageOpts?)
	local entry = AnimeArtManifest.GetEntry(artKey)
	if entry then
		img.ImageRectOffset = entry.ImageRectOffset or Vector2.zero
		img.ImageRectSize = entry.ImageRectSize or Vector2.zero
	else
		img.ImageRectOffset = Vector2.zero
		img.ImageRectSize = Vector2.zero
	end
	if opts and opts.TileSize then
		img.ScaleType = Enum.ScaleType.Tile
		img.TileSize = opts.TileSize
	elseif opts and opts.UseSlice == true and entry and entry.SliceCenter then
		img.ScaleType = Enum.ScaleType.Slice
		img.SliceCenter = entry.SliceCenter
		img.SliceScale = entry.SliceScale or 0.5
	elseif opts and opts.ScaleType then
		img.ScaleType = opts.ScaleType
	else
		img.ScaleType = Enum.ScaleType.Fit
	end
end

function AnimeIcons.CreateImage(parent: Instance, artKey: string, opts: ImageOpts?): ImageLabel
	local imageId = AnimeArtManifest.GetImageId(artKey)
	local z = if opts and opts.ZIndex then opts.ZIndex else 10
	local pos = if opts and opts.Position then opts.Position else UDim2.fromScale(0, 0)
	local size = if opts and opts.Size then opts.Size else UDim2.fromScale(1, 1)
	local anchor = if opts and opts.AnchorPoint then opts.AnchorPoint else Vector2.new(0, 0)

	local img = Instance.new("ImageLabel")
	img.Name = if opts and opts.Name then opts.Name else ("AIArt_" .. artKey)
	img.Size = size
	img.Position = pos
	img.AnchorPoint = anchor
	img.BorderSizePixel = 0
	img.ZIndex = z
	local isFullColor = FULL_COLOR_ART_KEYS[artKey] == true
	local hasDefaultGrad = DEFAULT_ICON_GRADIENTS[artKey] ~= nil
	if isFullColor then
		img.ImageColor3 = Color3.new(1, 1, 1)
	elseif opts and opts.Tint then
		img.ImageColor3 = opts.Tint
	else
		img.ImageColor3 = Color3.new(1, 1, 1)
	end
	img.ImageTransparency = if opts and opts.ImageTransparency then opts.ImageTransparency else 0
	applySliceOrScale(img, artKey, opts)

	if imageId then
		img.Image = imageId
		img.BackgroundTransparency = 1
		if hasDefaultGrad and (not opts or not opts.Gradient) and (not opts or not opts.Tint) then
			applyDefaultIconGradient(img, artKey)
		end
	else
		maybeEmitSummaryWarn()
		local allowTag = if opts and opts.ShowPlaceholderTag ~= nil then opts.ShowPlaceholderTag else true
		img.Image = ""
		img.BackgroundColor3 = Color3.fromHex("#080A11")
		img.BackgroundTransparency = if allowTag then 0.85 else 1
		if allowTag then
			local tag = Instance.new("TextLabel")
			tag.Name = "PendingArtTag"
			tag.Size = UDim2.fromScale(1, 1)
			tag.BackgroundTransparency = 1
			tag.Font = Enum.Font.BuilderSansBold
			tag.Text = "[" .. artKey .. "]"
			tag.TextSize = 9
			tag.TextColor3 = Color3.fromHex("#94A3B8")
			tag.TextTransparency = 0.45
			tag.TextTruncate = Enum.TextTruncate.AtEnd
			tag.ZIndex = z + 1
			tag.Parent = img
		end
	end

	if opts and opts.Gradient and #opts.Gradient >= 2 then
		local grad = Instance.new("UIGradient")
		grad.Name = "ArtGradient"
		grad.Rotation = opts.GradientRotation or 90
		if #opts.Gradient == 2 then
			grad.Color = ColorSequence.new(opts.Gradient[1], opts.Gradient[2])
		else
			local kps: { ColorSequenceKeypoint } = {}
			local denom = math.max(1, #opts.Gradient - 1)
			for i, col in ipairs(opts.Gradient) do
				table.insert(kps, ColorSequenceKeypoint.new((i - 1) / denom, col))
			end
			grad.Color = ColorSequence.new(kps)
		end
		grad.Parent = img
	end

	if opts and opts.DropShadow == true then
		local shadow = Instance.new("ImageLabel")
		shadow.Name = img.Name .. "_Shadow"
		shadow.Size = size
		shadow.Position = UDim2.new(pos.X.Scale, pos.X.Offset, pos.Y.Scale, pos.Y.Offset + 3)
		shadow.AnchorPoint = anchor
		shadow.BackgroundTransparency = 1
		shadow.BorderSizePixel = 0
		shadow.Image = imageId or ""
		shadow.ImageColor3 = Color3.fromHex("#08080C")
		shadow.ImageTransparency = 0.45
		shadow.ZIndex = math.max(1, z - 1)
		applySliceOrScale(shadow, artKey, opts)
		if imageId then
			shadow.Parent = parent
		end
	end

	-- Keep crisp 1:1 proportions across PC/mobile for square icon artwork
	local isIconArt = (string.sub(artKey, 1, 7) ~= "Chrome_")
		and (string.sub(artKey, 1, 6) ~= "Frame_")
		and (not opts or (opts.UseSlice ~= true and opts.TileSize == nil and opts.ScaleType ~= Enum.ScaleType.Stretch))
	local wantRatio = if opts and opts.KeepAspectRatio ~= nil then opts.KeepAspectRatio else isIconArt
	if wantRatio then
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.AspectRatio = 1
		ratio.Parent = img
	end

	img.Parent = parent
	return img
end

function AnimeIcons.SetImageKey(img: ImageLabel, artKey: string, useSlice: boolean?)
	local imageId = AnimeArtManifest.GetImageId(artKey)
	local existingTag = img:FindFirstChild("PendingArtTag")
	if imageId then
		img.Image = imageId
		img.BackgroundTransparency = 1
		if FULL_COLOR_ART_KEYS[artKey] then
			img.ImageColor3 = Color3.new(1, 1, 1)
		end
		applyDefaultIconGradient(img, artKey)
		if existingTag then
			existingTag:Destroy()
		end
	else
		img.Image = ""
		img.BackgroundColor3 = Color3.fromHex("#080A11")
		img.BackgroundTransparency = 0.85
		if existingTag and existingTag:IsA("TextLabel") then
			existingTag.Text = "[" .. artKey .. "]"
		end
	end

	local entry = AnimeArtManifest.GetEntry(artKey)
	if entry then
		img.ImageRectOffset = entry.ImageRectOffset or Vector2.zero
		img.ImageRectSize = entry.ImageRectSize or Vector2.zero
	else
		img.ImageRectOffset = Vector2.zero
		img.ImageRectSize = Vector2.zero
	end
	if useSlice == true and entry and entry.SliceCenter then
		img.ScaleType = Enum.ScaleType.Slice
		img.SliceCenter = entry.SliceCenter
		img.SliceScale = entry.SliceScale or 0.5
	elseif img.ScaleType ~= Enum.ScaleType.Tile then
		img.ScaleType = Enum.ScaleType.Fit
	end
end

function AnimeIcons.GetEquipArtKey(equipId: string?, slot: string?, tier: number?): string
	return AnimeArtManifest.GetEquipArtKey(equipId, slot, tier)
end

return AnimeIcons

