--!strict
-- Shared station and battle controls. The modal layer already carries a desktop UIScale.
local TweenService = game:GetService("TweenService")
local UI = require(script.Parent.UIComponents)
local Theme = require(script.Parent.UITheme)
local Icons = require(script.Parent.AnimeIcons)
local Art = require(script.Parent.AnimeArtManifest)
local Motion = require(script.Parent.LivingUIMotion)

local View = {}
local M, P, G = Theme.Metrics, Theme.Palette, Theme.Gradients
local T, S, A = P.Text, P.Surfaces, P.Accents
local F, E = Theme.Typography.Scale, Theme.Effects
local full = UDim2.fromScale(1, 1)
type Accent = Theme.AccentSpec

-- Stop active motion synchronously, including on instances with deferred Destroying signals.
local running: { [Instance]: () -> () } = {}
local function stop(target: Instance)
	local cancel = running[target]
	if cancel then
		running[target] = nil
		cancel()
	end
end

function View.release(parent: GuiObject)
	for object in running do
		if object == parent or object:IsDescendantOf(parent) then
			stop(object)
		end
	end
end

function View.clear(parent: GuiObject)
	View.release(parent)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

function View.animate(target: Instance, goals: { [string]: any }, duration: number?)
	stop(target)
	local timing = E.Motion
	local tween = TweenService:Create(
		target,
		TweenInfo.new(duration or timing.Select, timing.EasingStyle, timing.EasingDirection),
		goals
	)
	local function cancel()
		tween:Cancel()
		tween:Destroy()
	end
	running[target] = cancel
	tween.Completed:Once(function()
		if running[target] == cancel then
			running[target] = nil
		end
		tween:Destroy()
	end)
	tween:Play()
end

function View.reveal(host: GuiObject)
	local scale = host:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Scale = 1 / E.SelectedScale
	scale.Parent = host
	View.animate(scale, { Scale = 1 }, E.Motion.TabSwitch)
end

function View.row(height: number): UDim2
	return UDim2.new(1, 0, 0, height)
end

function View.part(count: number, height: number?): UDim2
	return UDim2.new(1 / count, -math.ceil(M.ListGap * (count - 1) / count), if height then 0 else 1, height or 0)
end

function View.pad(host: GuiObject, x: number, y: number): UIPadding
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, x)
	pad.PaddingRight = pad.PaddingLeft
	pad.PaddingTop = UDim.new(0, y)
	pad.PaddingBottom = pad.PaddingTop
	pad.Parent = host
	return pad
end

function View.layout(host: GuiObject, horizontal: boolean?, gap: number?): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	layout.VerticalAlignment = if horizontal then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, gap or M.ListGap)
	layout.Parent = host
	return layout
end

function View.frame(parent: GuiObject, size: UDim2): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	f.ZIndex = parent.ZIndex + 1
	f.Parent = parent
	return f
end

function View.stack(parent: GuiObject, size: UDim2, horizontal: boolean?, gap: number?): Frame
	local f = View.frame(parent, size)
	View.layout(f, horizontal, gap)
	if size.Y == UDim.new() then
		f.AutomaticSize = Enum.AutomaticSize.Y
	end
	return f
end

function View.skin(host: GuiObject, fill: Color3, edge: Color3?, radius: UDim?): UIStroke
	host.BackgroundTransparency = 0
	host.BackgroundColor3 = fill
	host.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius or Theme.Radii.Row
	corner.Parent = host
	local preset = if edge then Theme.StrokePresets.Inset else Theme.StrokePresets.Hairline
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Thickness = preset.Thickness
	stroke.Color = edge or preset.Color
	stroke.Transparency = preset.Transparency
	stroke.Parent = host
	return stroke
end

-- Precision-etched glass border gradient: restrained top bevel, never glaring white.
function View.glassRim(
	stroke: UIStroke,
	topColor: Color3,
	bottomColor: Color3,
	topAlpha: number?,
	bottomAlpha: number?,
	rotation: number?
): UIGradient
	stroke.Color = T.Bright
	stroke.Transparency = 0
	local existing = stroke:FindFirstChild("GlassRimGradient")
	if existing then
		existing:Destroy()
	end
	local grad = Instance.new("UIGradient")
	grad.Name = "GlassRimGradient"
	grad.Rotation = rotation or 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, topColor),
		ColorSequenceKeypoint.new(0.45, topColor:Lerp(bottomColor, 0.55)),
		ColorSequenceKeypoint.new(1, bottomColor),
	})
	local hi = topAlpha or 0.56
	local lo = bottomAlpha or 0.82
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, hi),
		NumberSequenceKeypoint.new(0.42, (hi + lo) * 0.56),
		NumberSequenceKeypoint.new(1, lo),
	})
	grad.Parent = stroke
	return grad
end

-- Whisper-subtle 1px top-edge catchlight reserved for the outer modal glass slab only.
local function addTopCatchlight(parent: GuiObject, alpha: number?, zOffset: number?): Frame
	local line = Instance.new("Frame")
	line.Name = "GlassTopCatchlight"
	line.Position = UDim2.fromOffset(14, 1)
	line.Size = UDim2.new(1, -28, 0, 1)
	line.BackgroundColor3 = T.Bright
	line.BackgroundTransparency = 0
	line.BorderSizePixel = 0
	line.Active = false
	line.ZIndex = parent.ZIndex + (zOffset or 2)
	line.Parent = parent
	local peak = alpha or 0.74
	local fade = Instance.new("UIGradient")
	fade.Rotation = 0
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.22, peak),
		NumberSequenceKeypoint.new(0.78, peak),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = line
	return line
end

function View.gradient(host: GuiObject, spec: { read Color: ColorSequence, read Rotation: number }): UIGradient
	local grad = Instance.new("UIGradient")
	grad.Rotation = spec.Rotation
	grad.Color = spec.Color
	grad.Parent = host
	return grad
end

function View.card(parent: GuiObject, accent: Accent?, gap: number?): Frame
	local panel = View.stack(parent, View.row(0), false, gap)
	local stroke = View.skin(panel, T.Bright, nil, Theme.Radii.Panel)
	panel.BackgroundTransparency = 0.28
	local grad = Instance.new("UIGradient")
	grad.Rotation = 115
	if accent then
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Theme.TintedSurface(accent, 0.34)),
			ColorSequenceKeypoint.new(0.55, S.Glass),
			ColorSequenceKeypoint.new(1, S.InsetDeep),
		})
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.55, 0.20),
			NumberSequenceKeypoint.new(1, 0.10),
		})
		stroke.Thickness = 1.25
		View.glassRim(stroke, T.Bright:Lerp(accent.Light, 0.55), accent.Dark, 0.34, 0.72, 115)
	else
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, S.CardHover),
			ColorSequenceKeypoint.new(0.5, S.Glass),
			ColorSequenceKeypoint.new(1, S.InsetDeep),
		})
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.10),
			NumberSequenceKeypoint.new(0.55, 0.24),
			NumberSequenceKeypoint.new(1, 0.14),
		})
		stroke.Thickness = 1.1
		View.glassRim(stroke, S.Edge:Lerp(T.Bright, 0.28), S.Divider, 0.52, 0.82, 115)
	end
	grad.Parent = panel
	View.pad(panel, M.CardPadding, M.CardPadding)
	return panel
end

function View.scroll(parent: GuiObject, size: UDim2, accent: Accent, horizontal: boolean?): ScrollingFrame
	local page = Instance.new("ScrollingFrame")
	page.Size = size
	page.BackgroundTransparency = 1
	page.BorderSizePixel = 0
	page.CanvasSize = UDim2.new()
	page.AutomaticCanvasSize = if horizontal then Enum.AutomaticSize.X else Enum.AutomaticSize.Y
	page.ScrollingDirection = if horizontal then Enum.ScrollingDirection.X else Enum.ScrollingDirection.Y
	page.ScrollBarThickness = M.ScrollbarWidth
	page.ScrollBarImageColor3 = accent.Base
	page.ZIndex = parent.ZIndex + 1
	page.Parent = parent
	local pad = View.pad(page, M.StrokeHeavy, M.StrokeHeavy)
	if horizontal then
		pad.PaddingBottom = UDim.new(0, M.ContentInset)
	else
		pad.PaddingRight = UDim.new(0, M.ContentInset)
		pad.PaddingBottom = UDim.new(0, M.ListGap)
	end
	View.layout(page, horizontal)
	return page
end

-- Only bounded titles, values and actions scale. Descriptions always flow with content.
function View.label(
	parent: GuiObject,
	text: string,
	size: UDim2,
	style: string?,
	color: Color3?,
	align: Enum.TextXAlignment?
): TextLabel
	local step = F[style or "Body"]
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = size
	label.Text = text
	label.Font = step.Font
	label.TextSize = step.Size
	label.TextColor3 = color or T.Primary
	label.TextXAlignment = align or Enum.TextXAlignment.Left
	label.TextScaled = true
	label.ZIndex = parent.ZIndex + 1
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = step.Size
	cap.Parent = label
	label.Parent = parent
	return label
end

function View.unitName(label: TextLabel, rarity: string, detail: boolean?)
	local grad = View.gradient(label, Theme.RarityNameGradient(rarity))
	UI.ApplyTextStroke(label, if detail then F.H1.Stroke else F.H3.Stroke, Theme.StrokePresets.TextOutline.Color)
	if
		detail
		or rarity == "Epic"
		or rarity == "Legendary"
		or rarity == "Mythical"
		or rarity == "Secret"
		or rarity == "Craft"
	then
		grad.Offset = Vector2.new(0, -0.28)
		local tween = TweenService:Create(
			grad,
			TweenInfo.new(E.Motion.Sheen, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1, true),
			{ Offset = Vector2.new(0, 0.28) }
		)
		running[grad] = function()
			tween:Cancel()
			tween:Destroy()
		end
		tween:Play()
	end
end

function View.copy(parent: GuiObject, text: string, color: Color3?, style: string?): TextLabel
	local step = F[style or "Body"]
	local label = View.label(parent, text, View.row(0), style, color or T.Secondary)
	label.TextScaled = false
	label.TextWrapped = true
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.LineHeight = step.LineHeight
	return label
end

function View.icon(parent: GuiObject, key: string, side: number): ImageLabel
	return Icons.CreateImage(parent, if Art.GetImageId(key) then key else "Achievements", {
		Size = UDim2.fromOffset(side, side),
		ZIndex = parent.ZIndex + 1,
		DropShadow = false,
	})
end

function View.heading(parent: GuiObject, key: string, title: string, meta: string, color: Color3?): TextLabel
	local row = View.stack(parent, View.row(M.HeaderHeight), true)
	local emblem = View.frame(row, UDim2.fromOffset(M.RowHeight, M.RowHeight))
	Icons.CreateImage(emblem, "Summon_RadialGlow", {
		Size = UDim2.fromScale(1.36, 1.36),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Tint = color or T.Secondary,
		ImageTransparency = 0.54,
		ZIndex = emblem.ZIndex,
	})
	View.icon(emblem, key, M.RowHeight)
	local info = View.stack(row, UDim2.new(1, -M.RowHeight - M.ListGap, 1, 0), false, M.StrokeStrong)
	View.label(info, meta, View.row(20), "Caption", color or T.Muted)
	return View.label(info, title, View.row(32), "H2")
end

function View.stat(parent: GuiObject, key: string, name: string, value: string, color: Color3?): TextLabel
	local row = View.stack(parent, View.row(M.TabHeight), true)
	View.icon(row, key, M.PillHeight)
	View.label(row, name, UDim2.new(0.56, -M.PillHeight - M.ListGap, 1, 0), "Body", T.Secondary)
	return View.label(
		row,
		value,
		UDim2.new(0.44, -M.ListGap, 1, 0),
		"Price",
		color or T.Primary,
		Enum.TextXAlignment.Right
	)
end

function View.bar(parent: GuiObject, size: UDim2, spec: { read Color: ColorSequence, read Rotation: number }): Frame
	local track = View.frame(parent, size)
	local stroke = View.skin(track, S.Void, nil, Theme.Radii.Pill)
	track.BackgroundTransparency = 0.42
	stroke.Thickness = 1
	View.glassRim(stroke, T.Bright, S.Edge, 0.62, 0.86, 90)
	local fill = View.frame(track, UDim2.fromScale(0, 1))
	fill.BackgroundColor3 = T.Bright
	fill.BackgroundTransparency = 0.06
	local corner = Instance.new("UICorner")
	corner.CornerRadius = Theme.Radii.Pill
	corner.Parent = fill
	View.gradient(fill, spec)
	return fill
end

function View.search(parent: GuiObject, placeholder: string): TextBox
	local row = View.stack(parent, View.row(M.ButtonHeight), true)
	local stroke = View.skin(row, S.Inset, nil, Theme.Radii.Chip)
	row.BackgroundTransparency = 0.34
	stroke.Thickness = 1
	View.glassRim(stroke, S.Edge:Lerp(T.Bright, 0.3), S.Divider, 0.46, 0.78, 105)
	View.pad(row, M.ContentInset, 0)
	View.icon(row, "Icon_SearchGlass", 24)
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, -24 - M.ListGap, 1, 0)
	box.BackgroundTransparency = 1
	box.ClearTextOnFocus = false
	box.Text = ""
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextColor3 = T.Primary
	box.PlaceholderColor3 = T.Muted
	box.PlaceholderText = placeholder
	box.Font = F.Body.Font
	box.TextSize = F.Body.Size
	box.ZIndex = row.ZIndex + 1
	box.Parent = row
	return box
end

function View.hit(parent: GuiObject, size: UDim2, action: (() -> ())?): TextButton
	local btn = Instance.new("TextButton")
	btn.Size = size
	btn.Active = action ~= nil
	btn.Selectable = action ~= nil
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.BackgroundTransparency = 1
	btn.ZIndex = parent.ZIndex + 1
	btn.Parent = parent
	if not action then
		return btn
	end
	btn.Activated:Connect(function()
		if btn.Parent and btn.Active then
			action()
		end
	end)
	return btn
end

-- Animate the face, leaving the hit area and auto-layout measurements unchanged.
local function feedback(btn: TextButton, update: (number, number) -> ())
	local function respond(value: number, seconds: number)
		if btn.Parent and btn.Active then
			update(value, seconds)
		end
	end
	btn.MouseEnter:Connect(function()
		respond(E.HoverScale, E.Motion.Hover)
	end)
	btn.MouseLeave:Connect(function()
		respond(1, E.Motion.Leave)
	end)
	btn.MouseButton1Down:Connect(function()
		respond(E.PressScale, E.Motion.Press)
	end)
	btn.MouseButton1Up:Connect(function()
		respond(1, E.Motion.Select)
	end)
end

-- Keep art behind a separate content layer so layout never measures the backdrop.
function View.banner(
	parent: GuiObject,
	size: UDim2,
	accent: Accent,
	art: string,
	action: (() -> ())?,
	centered: boolean?
): TextButton
	local button = View.hit(parent, size, action)
	local edge = View.skin(button, T.Bright, nil, Theme.Radii.Card)
	button.BackgroundTransparency = 0.22
	View.gradient(button, Theme.TintedBandGradient(accent, 0.48))
	edge.Thickness = 1.2
	View.glassRim(edge, accent.Base:Lerp(S.Edge, 0.35), accent.Dark, 0.34, 0.72, 115)
	button.ClipsDescendants = true
	local scene = Icons.CreateImage(button, art, {
		Size = full,
		ScaleType = Enum.ScaleType.Crop,
		KeepAspectRatio = false,
		ImageTransparency = 0.26,
		ZIndex = button.ZIndex,
	})
	local mask = View.frame(button, full)
	mask.BackgroundColor3 = S.Void
	mask.BackgroundTransparency = 0.20
	local fade = Instance.new("UIGradient")
	fade.Rotation = if centered then 90 else 0
	fade.Transparency = if centered
		then NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.68),
			NumberSequenceKeypoint.new(0.45, 0.36),
			NumberSequenceKeypoint.new(1, 0.14),
		})
		else NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14),
			NumberSequenceKeypoint.new(0.42, 0.44),
			NumberSequenceKeypoint.new(0.76, 0.90),
			NumberSequenceKeypoint.new(1, 1.00),
		})
	fade.Parent = mask
	for _, layer in { scene, mask } do
		local corner = Instance.new("UICorner")
		corner.CornerRadius = Theme.Radii.Card
		corner.Parent = layer
	end
	if not action then
		return button
	end
	feedback(button, function(value, seconds)
		View.animate(scene, { ImageTransparency = if value > 1 then 0.10 else 0.26 }, seconds)
		View.animate(edge, { Thickness = if value > 1 then 2.0 else 1.2 }, seconds)
	end)
	return button
end

function View.option(parent: GuiObject, height: number, selected: Accent?, action: () -> ()): TextButton
	local btn = View.hit(parent, View.row(height), action)
	local stroke = View.skin(btn, T.Bright, nil, Theme.Radii.Chip)
	local restAlpha = if selected then 0.18 else 0.42
	btn.BackgroundTransparency = restAlpha
	local grad = Instance.new("UIGradient")
	grad.Rotation = 100
	if selected then
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Theme.TintedSurface(selected, 0.48)),
			ColorSequenceKeypoint.new(1, Theme.TintedSurface(selected, 0.20)),
		})
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.04),
			NumberSequenceKeypoint.new(1, 0.16),
		})
		stroke.Thickness = 1.4
		View.glassRim(stroke, selected.Light, selected.Dark, 0.18, 0.58, 100)
	else
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, S.Panel),
			ColorSequenceKeypoint.new(1, S.Inset),
		})
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.06),
			NumberSequenceKeypoint.new(1, 0.22),
		})
		stroke.Thickness = 1
		View.glassRim(stroke, S.Edge:Lerp(T.Bright, 0.22), S.Divider, 0.56, 0.84, 100)
	end
	grad.Parent = btn
	View.pad(btn, M.ContentInset, 0)
	View.layout(btn, true)
	feedback(btn, function(value, seconds)
		local targetAlpha = if value > 1
			then math.max(0.08, restAlpha - 0.16)
			elseif value < 1 then math.min(0.60, restAlpha + 0.08)
			else restAlpha
		View.animate(btn, { BackgroundTransparency = targetAlpha }, seconds)
	end)
	return btn
end

export type Button = { Button: TextButton, Label: TextLabel, Set: (boolean, Accent?, string?) -> () }

-- Architectural smoked-glass buttons & tabs: crisp 8px bevels, zero milky jelly
-- gloss and zero cartoon text outlines. Contrast comes purely from fill/text pairing.
function View.button(
	parent: GuiObject,
	text: string,
	size: UDim2,
	action: () -> (),
	accent: Accent?,
	primary: boolean?,
	enabled: boolean?
): Button
	local btn = View.hit(parent, size, action)
	btn.Name = text
	local face = View.frame(btn, full)
	face.Name = "GlassButtonFace"
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.ClipsDescendants = true
	face.ZIndex = btn.ZIndex + 1

	local stroke = View.skin(face, T.Bright, nil, Theme.Radii.Chip)
	local fillGrad = Instance.new("UIGradient")
	fillGrad.Name = "GlassFillGradient"
	fillGrad.Rotation = 90
	fillGrad.Parent = face

	local scale = Instance.new("UIScale")
	scale.Parent = face
	local restAlpha = 0.28
	feedback(btn, function(value, seconds)
		View.animate(scale, { Scale = value }, seconds)
		local hoverAlpha = if value > 1
			then math.max(0.02, restAlpha - 0.14)
			elseif value < 1 then math.min(0.56, restAlpha + 0.08)
			else restAlpha
		View.animate(face, { BackgroundTransparency = hoverAlpha }, seconds)
	end)

	local label = View.label(
		face,
		text,
		UDim2.new(1, -M.PanelPadding, 1, -M.ListGap),
		if primary then "H3" else "Body",
		nil,
		Enum.TextXAlignment.Center
	)
	label.Position = UDim2.fromOffset(M.ListGap, M.ListGap / 2)
	label.TextStrokeTransparency = 1
	label.ZIndex = face.ZIndex + 4

	local function set(on: boolean, tint: Accent?, caption: string?)
		btn.Active = on
		btn.Selectable = on
		if not on then
			stop(scale)
			scale.Scale = 1
		end
		if caption then
			label.Text = caption
		end
		local gold = tint == A.Gold
		if not on then
			fillGrad.Color = G.Inset.Color
			fillGrad.Rotation = 90
			restAlpha = 0.56
			stroke.Thickness = 1
			View.glassRim(stroke, S.Edge, S.Divider, 0.72, 0.88, 90)
			label.TextColor3 = T.Muted
		elseif not tint then
			-- Neutral smoked-glass tab / secondary button (e.g. Back, inactive tabs)
			fillGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, S.Panel),
				ColorSequenceKeypoint.new(1, S.InsetDeep),
			})
			fillGrad.Rotation = 90
			restAlpha = 0.28
			stroke.Thickness = 1
			View.glassRim(stroke, S.Edge:Lerp(T.Bright, 0.2), S.Divider, 0.48, 0.82, 90)
			label.TextColor3 = T.Secondary
		else
			-- Clean rich solid fill for all colored buttons & active tabs (zero muddy tint / zero bottom stripe)
			if gold then
				fillGrad.Color = G.TabActiveStarRail.Color
				fillGrad.Rotation = G.TabActiveStarRail.Rotation
				label.TextColor3 = T.OnAccent
			else
				fillGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, tint.Base:Lerp(tint.Dark, 0.16)),
					ColorSequenceKeypoint.new(1, tint.Dark:Lerp(S.Void, 0.14)),
				})
				fillGrad.Rotation = 90
				label.TextColor3 = T.Bright
			end
			restAlpha = 0.04
			stroke.Thickness = if primary then 1.25 else 1.1
			View.glassRim(stroke, tint.Light, tint.Dark, 0.28, 0.66, 90)
		end
		face.BackgroundTransparency = restAlpha
		if primary and on and not running[face] then
			running[face] = Motion.AttachSheenSweep(face, Theme.Radii.Chip, E.Motion.Sheen)
		elseif not on then
			stop(face)
		end
	end
	set(enabled ~= false, accent)
	return { Button = btn, Label = label, Set = set }
end

-- Keep both panes mounted when rotating the device, preserving search and scroll.
function View.split(root: Frame, parent: GuiObject, size: UDim2, share: number, portraitShare: number): (Frame, Frame)
	local pair = View.frame(parent, size)
	local layout = View.layout(pair, true, M.CardGap)
	local left = View.stack(pair, full)
	local right = View.stack(pair, full)
	local function fit()
		if root.Size.X.Offset < 660 and root.Size.Y.Offset >= 390 then
			layout.FillDirection = Enum.FillDirection.Vertical
			left.Size = UDim2.new(1, 0, portraitShare, -M.CardGap / 2)
			right.Size = UDim2.new(1, 0, 1 - portraitShare, -M.CardGap / 2)
		else
			layout.FillDirection = Enum.FillDirection.Horizontal
			left.Size = UDim2.new(share, -M.CardGap / 2, 1, 0)
			right.Size = UDim2.new(1 - share, -M.CardGap / 2, 1, 0)
		end
	end
	root:GetPropertyChangedSignal("Size"):Connect(fit)
	fit()
	return left, right
end

function View.modal(id: string, title: string, accent: Accent, mount: (Frame, any) -> () -> ()): UI.ModalShellHandle
	local layer = UI.GetModalLayer()
	local layerScale = layer:FindFirstChildOfClass("UIScale")
	local modal: UI.ModalShellHandle
	local resize: RBXScriptConnection?
	local cleanup: (() -> ())?
	local function close()
		if resize then
			resize:Disconnect()
			resize = nil
		end
		if cleanup then
			cleanup()
			cleanup = nil
		end
		View.clear(modal.ContentArea)
	end
	modal = UI.CreateModalShell({
		ModalId = id,
		Title = title,
		GlowTheme = "Station",
		TransitionMode = "Instant",
		OnClosed = close,
		OnOpened = function(context)
			close()
			UI.SetModalVisualBackdrop(24, 0.64)
			local root = View.stack(modal.ContentArea, full)
			local function fit()
				local vp = layer.AbsoluteSize
				if vp.X <= 0 or vp.Y <= 0 or not root.Parent then
					return
				end
				local portrait = vp.Y > vp.X
				local scale = math.clamp(
					if portrait then math.min(vp.X / 420, vp.Y / 820) else math.min(vp.X / 1140, vp.Y / 700),
					0.76,
					1.6
				)
				-- The shared ribbon sits 32 units above the shell. Clear the currency rail and Roblox controls.
				local above = 32 + math.max(M.RowHeight, math.ceil(M.HeaderHeight / scale))
				local below = M.PanelPadding
				local w = math.min(1100, math.floor(vp.X / scale) - M.ModalPadding * 2)
				local h = math.min(if portrait then 820 else 640, math.floor(vp.Y / scale) - above - below)
				local inset = if w < 720 then M.ContentInset else M.PanelPadding
				local top = M.ButtonHeight
				local window = modal.RootWrapper
				modal.WindowHandle.Scale.Scale = scale / (if layerScale then layerScale.Scale else 1)
				window.Size = UDim2.fromOffset(w, h)
				window.Position = UDim2.new(0.5, 0, 0.5, (above - below) * 0.5 * modal.WindowHandle.Scale.Scale)
				modal.ContentArea.Position = UDim2.fromOffset(inset, top)
				root.Size = UDim2.fromOffset(w - inset * 2, h - top - inset)
				modal.ContentArea.Size = root.Size
			end
			fit()
			resize = layer:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
			local unmount = mount(root, context)
			if not root.Parent then
				unmount()
				return
			end
			cleanup = unmount
			View.reveal(root)
		end,
	})
	modal.WindowHandle.SetTheme(Theme.AccentGradient(accent).Color)
	-- Frosted liquid-glass modal chassis over the live blurred 3D lobby
	local outerRing = modal.RootWrapper:FindFirstChild("OuterObsidianRing")
	if outerRing and outerRing:IsA("Frame") then
		outerRing.BackgroundColor3 = T.Bright
		outerRing.BackgroundTransparency = 0
		local ringCorner = outerRing:FindFirstChildOfClass("UICorner")
		if ringCorner then
			ringCorner.CornerRadius = Theme.Radii.Modal
		end
		local shellGrad = Instance.new("UIGradient")
		shellGrad.Name = "FrostedGlassGradient"
		shellGrad.Rotation = 130
		shellGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, S.ShellTop),
			ColorSequenceKeypoint.new(0.5, S.Shell),
			ColorSequenceKeypoint.new(1, S.Void),
		})
		shellGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.22),
			NumberSequenceKeypoint.new(0.5, 0.30),
			NumberSequenceKeypoint.new(1, 0.20),
		})
		shellGrad.Parent = outerRing

		local specular = Instance.new("Frame")
		specular.Name = "GlassSpecularWash"
		specular.Size = full
		specular.BackgroundColor3 = T.Bright
		specular.BackgroundTransparency = 0
		specular.BorderSizePixel = 0
		specular.Active = false
		specular.ZIndex = outerRing.ZIndex + 1
		specular.Parent = outerRing
		local specCorner = Instance.new("UICorner")
		specCorner.CornerRadius = Theme.Radii.Modal
		specCorner.Parent = specular
		local specGrad = Instance.new("UIGradient")
		specGrad.Rotation = 132
		specGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.91),
			NumberSequenceKeypoint.new(0.28, 0.97),
			NumberSequenceKeypoint.new(0.55, 1.00),
			NumberSequenceKeypoint.new(1, 0.97),
		})
		specGrad.Parent = specular

		addTopCatchlight(outerRing, 0.72, 2)

		local perimeter = outerRing:FindFirstChild("PerimeterStroke")
		if perimeter and perimeter:IsA("UIStroke") then
			perimeter.Thickness = 1.25
			View.glassRim(perimeter, S.Edge:Lerp(T.Bright, 0.45), accent.Base:Lerp(S.Edge, 0.6), 0.38, 0.66, 135)
		end
	end
	local outerBloom = modal.RootWrapper:FindFirstChild("OuterBloom")
	if outerBloom and outerBloom:IsA("Frame") then
		outerBloom.Size = UDim2.new(1, 10, 1, 10)
		outerBloom.BackgroundTransparency = 0.68
		local bloomCorner = outerBloom:FindFirstChildOfClass("UICorner")
		if bloomCorner then
			bloomCorner.CornerRadius = UDim.new(0, 20)
		end
	end
	local headerHairline = modal.WindowHandle.Header:FindFirstChild("HeaderHairline")
	if headerHairline and headerHairline:IsA("Frame") then
		headerHairline.BackgroundColor3 = T.Bright
		headerHairline.BackgroundTransparency = 0
		local hairGrad = Instance.new("UIGradient")
		hairGrad.Rotation = 0
		hairGrad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.18, 0.78),
			NumberSequenceKeypoint.new(0.82, 0.78),
			NumberSequenceKeypoint.new(1, 1),
		})
		hairGrad.Parent = headerHairline
	end
	modal.WindowHandle.Header.Size = View.row(M.TabHeight)
	modal.WindowHandle.RibbonHeader.Size = UDim2.fromOffset(276, M.HeaderHeight)
	modal.TitleLabel.TextTruncate = Enum.TextTruncate.None
	modal.TitleLabel.TextScaled = true
	modal.CloseButton.Position = UDim2.new(1, -M.ListGap, 0.5, 0)
	modal.CloseButton.Size = UDim2.fromOffset(M.TabHeight - 6, M.TabHeight - 6)
	modal.CloseButton.BackgroundColor3 = S.CardHover
	modal.CloseButton.BackgroundTransparency = 1
	local closeCorner = modal.CloseButton:FindFirstChildOfClass("UICorner")
	if closeCorner then
		closeCorner.CornerRadius = Theme.Radii.Chip
	end
	local closeStroke = modal.CloseButton:FindFirstChildOfClass("UIStroke")
	if closeStroke then
		closeStroke:Destroy()
	end
	local glyph = modal.CloseButton:FindFirstChild("CloseXLabel")
	if glyph and glyph:IsA("TextLabel") then
		glyph.Font = F.Body.Font
		glyph.TextSize = F.H3.Size
		glyph.TextColor3 = T.Secondary
	end
	return modal
end

return View
