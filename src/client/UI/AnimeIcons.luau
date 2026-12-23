--!strict

local AnimeArtManifest = require(script.Parent.AnimeArtManifest)
local VisualTheme = require(script.Parent.Parent.Visuals.VisualTheme)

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

-- Full-color cel-shaded assets: preserve native vibrant artwork (never flatten with monochrome tint/gradient).
-- Neutral silver-white 9-slice frames (Frame_*, Chrome_* except UnitPedestal) & FX overlays stay tintable.
local TINTABLE_CHROME_KEYS: { [string]: boolean } = {
	Frame_HudStoreBanner = true,
	Frame_HudSquareBtn = true,
	Frame_CollapseBtn = true,
	Frame_CoinPill = true,
	Chrome_ModalPanel = true,
	Chrome_InnerCard = true,
	Chrome_RibbonBanner = true,
	Chrome_FlameClose = true,
	Chrome_HudPattern = true,
	Chrome_BtnJuicy = true,
	Chrome_TabPill = true,
	Chrome_SlotFrame = true,
	Chrome_ToggleTrack = true,
	Chrome_ToggleKnob = true,
	Chrome_ProgressTrack = true,
	Chrome_ProgressFill = true,
	Summon_RadialGlow = true,
}

local function isFullColorArt(artKey: string): boolean
	return TINTABLE_CHROME_KEYS[artKey] ~= true
end

-- Legacy monochrome gradient map cleared now that all icons use full-color cel-shaded art.
local DEFAULT_ICON_GRADIENTS: { [string]: ColorSequence } = {}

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
	local isFullColor = isFullColorArt(artKey)
	local hasDefaultGrad = DEFAULT_ICON_GRADIENTS[artKey] ~= nil
	if not isFullColor and opts and opts.Tint then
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
		img.BackgroundColor3 = VisualTheme.Portrait.OutlineDark
		img.BackgroundTransparency = if allowTag then 0.85 else 1
		if allowTag then
			local tag = Instance.new("TextLabel")
			tag.Name = "PendingArtTag"
			tag.Size = UDim2.fromScale(1, 1)
			tag.BackgroundTransparency = 1
			tag.Font = Enum.Font.BuilderSansBold
			tag.Text = "[" .. artKey .. "]"
			tag.TextSize = 9
			tag.TextColor3 = VisualTheme.Portrait.Ambient
			tag.TextTransparency = 0.45
			tag.TextTruncate = Enum.TextTruncate.AtEnd
			tag.ZIndex = z + 1
			tag.Parent = img
		end
	end

	if not isFullColor and opts and opts.Gradient and #opts.Gradient >= 2 then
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
		shadow.ImageColor3 = VisualTheme.Portrait.OutlineDark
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
		and (string.sub(artKey, 1, 7) ~= "Banner_")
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
		if isFullColorArt(artKey) then
			img.ImageColor3 = Color3.new(1, 1, 1)
		end
		applyDefaultIconGradient(img, artKey)
		if existingTag then
			existingTag:Destroy()
		end
	else
		img.Image = ""
		img.BackgroundColor3 = VisualTheme.Portrait.OutlineDark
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
