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
	img.ImageColor3 = if opts and opts.Tint then opts.Tint else Color3.new(1, 1, 1)
	img.ImageTransparency = if opts and opts.ImageTransparency then opts.ImageTransparency else 0
	applySliceOrScale(img, artKey, opts)

	if imageId then
		img.Image = imageId
		img.BackgroundTransparency = 1
	else
		maybeEmitSummaryWarn()
		img.Image = ""
		img.BackgroundColor3 = Color3.fromHex("#080A11")
		img.BackgroundTransparency = 0.85

		local allowTag = if opts and opts.ShowPlaceholderTag ~= nil then opts.ShowPlaceholderTag else true
		if allowTag then
			local tag = Instance.new("TextLabel")
			tag.Name = "PendingArtTag"
			tag.Size = UDim2.fromScale(1, 1)
			tag.BackgroundTransparency = 1
			tag.Font = Enum.Font.GothamBold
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

return AnimeIcons
