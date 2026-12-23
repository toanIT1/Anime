--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)

local LivingUIMotion = {}

-- Exact pixel-measured ColorSequence presets (1207-frame Anime Crusaders audit)
LivingUIMotion.Palettes = {
	UnitsFireGold = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromHex("#BF000F")),
		ColorSequenceKeypoint.new(0.25, Color3.fromHex("#E67E22")),
		ColorSequenceKeypoint.new(0.50, Color3.fromHex("#F4FF3E")),
		ColorSequenceKeypoint.new(0.75, Color3.fromHex("#E67E22")),
		ColorSequenceKeypoint.new(1.00, Color3.fromHex("#BF000F")),
	}),
	VioletOrbit = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromHex("#521982")),
		ColorSequenceKeypoint.new(0.50, Color3.fromHex("#C49BDF")),
		ColorSequenceKeypoint.new(1.00, Color3.fromHex("#521982")),
	}),
	FrostCyan = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromHex("#0E6BFF")),
		ColorSequenceKeypoint.new(0.25, Color3.fromHex("#5CE1FF")),
		ColorSequenceKeypoint.new(0.50, Color3.fromHex("#D5E8F6")),
		ColorSequenceKeypoint.new(0.75, Color3.fromHex("#38BDF8")),
		ColorSequenceKeypoint.new(1.00, Color3.fromHex("#0E6BFF")),
	}),
	AnniversaryGold = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromHex("#B45309")),
		ColorSequenceKeypoint.new(0.25, Color3.fromHex("#FAC14D")),
		ColorSequenceKeypoint.new(0.50, Color3.fromHex("#FFF3C4")),
		ColorSequenceKeypoint.new(0.75, Color3.fromHex("#E6A82E")),
		ColorSequenceKeypoint.new(1.00, Color3.fromHex("#B45309")),
	}),
	SummonGlobal = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromHex("#6192EE")),
		ColorSequenceKeypoint.new(0.50, Color3.fromHex("#73D0F9")),
		ColorSequenceKeypoint.new(1.00, Color3.fromHex("#9199EA")),
	}),
	SummonSelection = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromHex("#E19CD2")),
		ColorSequenceKeypoint.new(0.50, Color3.fromHex("#EA5ABC")),
		ColorSequenceKeypoint.new(1.00, Color3.fromHex("#E68767")),
	}),
	IridescentSlot = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromHex("#2B8D52")),
		ColorSequenceKeypoint.new(0.35, Color3.fromHex("#338A7A")),
		ColorSequenceKeypoint.new(0.70, Color3.fromHex("#1E4B74")),
		ColorSequenceKeypoint.new(1.00, Color3.fromHex("#3B1177")),
	}),
	EmeraldForge = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, Color3.fromHex("#15803D")),
		ColorSequenceKeypoint.new(0.35, Color3.fromHex("#4ADE80")),
		ColorSequenceKeypoint.new(0.70, Color3.fromHex("#2DD4BF")),
		ColorSequenceKeypoint.new(1.00, Color3.fromHex("#15803D")),
	}),
}

LivingUIMotion.PaletteSpeeds = {
	UnitsFireGold = 54,
	VioletOrbit = 75,
	FrostCyan = 60,
	AnniversaryGold = 48,
	SummonGlobal = 24,
	SummonSelection = 24,
	IridescentSlot = 50,
	EmeraldForge = 54,
}

type BokehOrb = {
	Frame: Frame,
	BaseX: number,
	BaseY: number,
	AmpX: number,
	AmpY: number,
	FreqX: number,
	FreqY: number,
	Phase: number,
}

type MotionEntry = {
	Kind: "RotateGradient" | "RainbowHue" | "SheenSweep" | "AmbientBokeh" | "HorizontalPingPong" | "OceanWave" | "SpiritFlame",
	Target: Instance,
	Speed: number,
	Phase: number,
	Sat: number?,
	Val: number?,
	Interval: number?,
	Duration: number?,
	Amp: number?,
	BaseColor: Color3?,
	FlameImg: ImageLabel?,
	CoreFlameImg: ImageLabel?,
	BaseSwirlImg: ImageLabel?,
	FlameGrad: UIGradient?,
	BaseSwirlGrad: UIGradient?,
	Orbs: { BokehOrb }?,
}

local entries: { MotionEntry } = {}
local heartbeatConn: RBXScriptConnection? = nil
local elapsed = 0

local function isTargetVisible(inst: Instance): boolean
	if not inst:IsDescendantOf(game) then
		return false
	end
	local cur: Instance? = inst
	while cur do
		if cur:IsA("GuiObject") and not cur.Visible then
			return false
		elseif cur:IsA("LayerCollector") and not cur.Enabled then
			return false
		end
		cur = cur.Parent
	end
	return true
end

local function applyRainbowAt(target: Instance, speed: number, phase: number, sat: number, val: number)
	local h1 = ((elapsed * speed + phase) % 360) / 360
	local h2 = ((elapsed * speed + phase + 50) % 360) / 360
	local c1 = Color3.fromHSV(h1, sat, val)
	local c2 = Color3.fromHSV(h2, sat, val)
	if target:IsA("UIGradient") then
		target.Color = ColorSequence.new(c1, c2)
	elseif target:IsA("UIStroke") then
		target.Color = c1
	elseif target:IsA("TextLabel") or target:IsA("TextButton") then
		target.TextColor3 = c1
	end
end

local function ensureLoop()
	if heartbeatConn then
		return
	end
	heartbeatConn = RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		local count = #entries
		if count == 0 then
			if heartbeatConn then
				heartbeatConn:Disconnect()
				heartbeatConn = nil
			end
			return
		end

		for i = count, 1, -1 do
			local e = entries[i]
			local target = e.Target
			if not target or not target.Parent then
				table.remove(entries, i)
			elseif isTargetVisible(target) then
				if e.Kind == "RotateGradient" then
					if target:IsA("UIGradient") then
						target.Rotation = (elapsed * e.Speed + e.Phase) % 360
					end
				elseif e.Kind == "RainbowHue" then
					applyRainbowAt(target, e.Speed, e.Phase, e.Sat or 0.85, e.Val or 1.0)
				elseif e.Kind == "SheenSweep" then
					if target:IsA("UIGradient") then
						local interval = e.Interval or 3.5
						local duration = e.Duration or 0.28
						local cycle = (elapsed + e.Phase) % interval
						if cycle <= duration then
							local alpha = cycle / duration
							target.Offset = Vector2.new(-1.25 + alpha * 2.5, 0)
						else
							target.Offset = Vector2.new(-1.5, 0)
						end
					end
				elseif e.Kind == "HorizontalPingPong" then
					if target:IsA("UIGradient") then
						local amp = e.Amp or 0.30
						local t = elapsed * e.Speed + e.Phase
						target.Rotation = math.sin(t * 0.65) * 18
						target.Offset = Vector2.new(math.sin(t) * amp, math.cos(t * 0.8) * 0.14)
					end
				elseif e.Kind == "OceanWave" then
					if target:IsA("GuiObject") then
						local t = elapsed * e.Speed + e.Phase
						target.Position = UDim2.fromScale(0.5 + math.sin(t) * 0.22, 0.72 + math.cos(t * 1.25) * 0.10)
						target.Rotation = math.sin(t * 0.85) * 8
					end
				elseif e.Kind == "SpiritFlame" then
					local t = elapsed + e.Phase
					local frameIdx1 = math.floor(t * 18) % 12 -- active rich flame frames (0..11 of 4x4 256px sheet)
					local frameIdx2 = (frameIdx1 + 5) % 12
					local frameIdx3 = (frameIdx1 + 2) % 12
					if e.FlameImg and e.FlameImg.Parent then
						local col1 = frameIdx1 % 4
						local row1 = math.floor(frameIdx1 / 4)
						e.FlameImg.ImageRectOffset = Vector2.new(col1 * 256, row1 * 256)
						e.FlameImg.Rotation = math.sin(t * 4.2) * 4.0
					end
					if e.CoreFlameImg and e.CoreFlameImg.Parent then
						local col2 = frameIdx2 % 4
						local row2 = math.floor(frameIdx2 / 4)
						e.CoreFlameImg.ImageRectOffset = Vector2.new(col2 * 256, row2 * 256)
						e.CoreFlameImg.Rotation = math.cos(t * 5.0) * 4.5
					end
					if e.BaseSwirlImg and e.BaseSwirlImg.Parent then
						local col3 = frameIdx3 % 4
						local row3 = math.floor(frameIdx3 / 4)
						e.BaseSwirlImg.ImageRectOffset = Vector2.new(col3 * 256, row3 * 256)
						e.BaseSwirlImg.Rotation = (t * 36) % 360
					end
					if e.FlameGrad and e.FlameGrad.Parent then
						e.FlameGrad.Offset = Vector2.new(0, math.sin(t * 4.8) * 0.12)
					end
				elseif e.Kind == "AmbientBokeh" and e.Orbs then
					for _, orb in ipairs(e.Orbs) do
						local f = orb.Frame
						if f.Parent then
							local nx = orb.BaseX + math.sin(elapsed * orb.FreqX + orb.Phase) * orb.AmpX
							local ny = orb.BaseY + math.cos(elapsed * orb.FreqY + orb.Phase * 1.3) * orb.AmpY
							f.Position = UDim2.fromScale(nx, ny)
						end
					end
				end
			end
		end
	end)
end

local function findEntry(target: Instance, kind: string): MotionEntry?
	for _, e in ipairs(entries) do
		if e.Target == target and e.Kind == kind then
			return e
		end
	end
	return nil
end

function LivingUIMotion.AttachRotatingGradient(
	parent: Instance,
	colorSeq: ColorSequence,
	degPerSec: number?,
	phaseDeg: number?
): UIGradient
	local existing = parent:FindFirstChild("LivingRotGradient")
	local grad: UIGradient
	if existing and existing:IsA("UIGradient") then
		grad = existing
	else
		grad = Instance.new("UIGradient")
		grad.Name = "LivingRotGradient"
		grad.Parent = parent
	end

	local speed = degPerSec or 54
	local phase = phaseDeg or 0
	grad.Color = colorSeq
	grad.Rotation = (elapsed * speed + phase) % 360

	local entry = findEntry(grad, "RotateGradient")
	if entry then
		entry.Speed = speed
		entry.Phase = phase
	else
		table.insert(entries, {
			Kind = "RotateGradient",
			Target = grad,
			Speed = speed,
			Phase = phase,
		})
	end
	ensureLoop()
	return grad
end

function LivingUIMotion.SetRotatingGradientPalette(
	parent: Instance,
	colorSeq: ColorSequence,
	degPerSec: number?
)
	local existing = parent:FindFirstChild("LivingRotGradient")
	if existing and existing:IsA("UIGradient") then
		existing.Color = colorSeq
		if degPerSec ~= nil then
			local entry = findEntry(existing, "RotateGradient")
			if entry then
				entry.Speed = degPerSec
			end
		end
		return
	end
	LivingUIMotion.AttachRotatingGradient(parent, colorSeq, degPerSec or 54, 0)
end

function LivingUIMotion.AttachMythicRainbow(
	gradient: UIGradient,
	degPerSec: number?,
	phaseDeg: number?
)
	local speed = degPerSec or 54
	local phase = phaseDeg or 0
	local entry = findEntry(gradient, "RainbowHue")
	if entry then
		entry.Speed = speed
		entry.Phase = phase
		entry.Sat = 0.85
		entry.Val = 1.0
	else
		table.insert(entries, {
			Kind = "RainbowHue",
			Target = gradient,
			Speed = speed,
			Phase = phase,
			Sat = 0.85,
			Val = 1.0,
		})
	end
	applyRainbowAt(gradient, speed, phase, 0.85, 1.0)
	ensureLoop()
end

function LivingUIMotion.AttachHorizontalPingPong(
	gradient: UIGradient,
	speedRadPerSec: number?,
	amp: number?,
	phase: number?
)
	local speed = speedRadPerSec or 2.2
	local ampVal = amp or 0.52
	local phaseVal = phase or 0
	local entry = findEntry(gradient, "HorizontalPingPong")
	if entry then
		entry.Speed = speed
		entry.Amp = ampVal
		entry.Phase = phaseVal
	else
		table.insert(entries, {
			Kind = "HorizontalPingPong",
			Target = gradient,
			Speed = speed,
			Amp = ampVal,
			Phase = phaseVal,
		})
	end
	local t = elapsed * speed + phaseVal
	gradient.Rotation = math.sin(t * 0.65) * 18
	gradient.Offset = Vector2.new(math.sin(t) * ampVal, math.cos(t * 0.8) * 0.14)
	ensureLoop()
end

function LivingUIMotion.AttachOceanWave(waveFrame: GuiObject, speedRadPerSec: number?, phase: number?)
	local speed = speedRadPerSec or 1.4
	local phaseVal = phase or 0
	local entry = findEntry(waveFrame, "OceanWave")
	if entry then
		entry.Speed = speed
		entry.Phase = phaseVal
	else
		table.insert(entries, {
			Kind = "OceanWave",
			Target = waveFrame,
			Speed = speed,
			Phase = phaseVal,
		})
	end
	local t = elapsed * speed + phaseVal
	waveFrame.Position = UDim2.fromScale(0.5 + math.sin(t) * 0.22, 0.72 + math.cos(t * 1.25) * 0.10)
	waveFrame.Rotation = math.sin(t * 0.85) * 8
	ensureLoop()
end

local function buildFlameColorSeq(baseColor: Color3): ColorSequence
	local hotTip = baseColor:Lerp(Color3.fromHex("#FFF8DC"), 0.58)
	local mid = baseColor:Lerp(Color3.new(1, 1, 1), 0.18)
	local richBase = baseColor:Lerp(Color3.fromHex("#3B1008"), 0.18)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, hotTip),
		ColorSequenceKeypoint.new(0.45, mid),
		ColorSequenceKeypoint.new(1.00, richBase),
	})
end

local function applySpiritFlamePalette(entry: MotionEntry, paletteOrColor: ColorSequence | Color3, accentColor: Color3?)
	local col = accentColor or (if typeof(paletteOrColor) == "Color3" then paletteOrColor :: Color3 else Color3.fromHex("#F87171"))
	entry.BaseColor = col

	local host = entry.Target
	if host and host:IsA("GuiObject") then
		local disc = host:FindFirstChild("CloseDisc")
		if disc and disc:IsA("Frame") then
			local stroke = disc:FindFirstChild("CloseRingStroke")
			if stroke and stroke:IsA("UIStroke") then
				stroke.Color = col:Lerp(Color3.fromHex("#F87171"), 0.35)
			end
		end
	end
end

function LivingUIMotion.SetFlameTheme(host: GuiObject, paletteOrColor: ColorSequence | Color3, accentColor: Color3?)
	local entry = findEntry(host, "SpiritFlame")
	if not entry then
		return
	end
	applySpiritFlamePalette(entry, paletteOrColor, accentColor)
end

function LivingUIMotion.SetFlameColor(host: GuiObject, baseColor: Color3)
	LivingUIMotion.SetFlameTheme(host, baseColor, baseColor)
end

function LivingUIMotion.CreateSpiritFlameButton(
	host: GuiObject,
	paletteOrColor: ColorSequence | Color3,
	accentColor: Color3?,
	baseZIndex: number?
)
	local existing = findEntry(host, "SpiritFlame")
	if existing then
		applySpiritFlamePalette(existing, paletteOrColor, accentColor)
		return
	end

	local z = baseZIndex or host.ZIndex
	local col = accentColor or (if typeof(paletteOrColor) == "Color3" then paletteOrColor :: Color3 else Color3.fromHex("#F87171"))
	local restBg = Color3.fromHex("#161722")
	local hoverBg = Color3.fromHex("#DC2626")
	local restRing = col:Lerp(Color3.fromHex("#F87171"), 0.35)

	-- Clean AAA Obsidian-Glass Circular Close Disc (zero noisy flipbook blob, 44px+ hit target on host)
	local disc = Instance.new("Frame")
	disc.Name = "CloseDisc"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromOffset(38, 38)
	disc.BackgroundColor3 = restBg
	disc.BackgroundTransparency = 0.05
	disc.BorderSizePixel = 0
	disc.Active = false
	disc.ZIndex = z + 1
	disc.Parent = host

	local discCorner = Instance.new("UICorner")
	discCorner.CornerRadius = UDim.new(0.5, 0)
	discCorner.Parent = disc

	local discGrad = Instance.new("UIGradient")
	discGrad.Rotation = 90
	discGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHex("#B4B8C8"))
	discGrad.Parent = disc

	local ringStroke = Instance.new("UIStroke")
	ringStroke.Name = "CloseRingStroke"
	ringStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ringStroke.LineJoinMode = Enum.LineJoinMode.Round
	ringStroke.Thickness = 1.8
	ringStroke.Color = restRing
	ringStroke.Transparency = 0.12
	ringStroke.Parent = disc

	-- Crisp centered white "X"
	local xLbl = Instance.new("TextLabel")
	xLbl.Name = "XLabel"
	xLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	xLbl.Position = UDim2.fromScale(0.50, 0.49)
	xLbl.Size = UDim2.fromOffset(24, 24)
	xLbl.BackgroundTransparency = 1
	xLbl.Font = Enum.Font.BuilderSansExtraBold
	xLbl.TextSize = 18
	xLbl.TextColor3 = Color3.new(1, 1, 1)
	xLbl.Text = "X"
	xLbl.Active = false
	xLbl.ZIndex = z + 3
	xLbl.Parent = disc
	local xs = Instance.new("UIStroke")
	xs.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	xs.LineJoinMode = Enum.LineJoinMode.Round
	xs.Thickness = 1.6
	xs.Color = Color3.fromHex("#08080C")
	xs.Transparency = 0.15
	xs.Parent = xLbl

	if host:IsA("GuiButton") then
		host.MouseEnter:Connect(function()
			TweenService:Create(disc, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundColor3 = hoverBg,
			}):Play()
			TweenService:Create(ringStroke, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Color = Color3.fromHex("#FCA5A5"),
				Thickness = 2.0,
			}):Play()
		end)
		host.MouseLeave:Connect(function()
			local currentEntry = findEntry(host, "SpiritFlame")
			local currentRing = if currentEntry and currentEntry.BaseColor
				then currentEntry.BaseColor:Lerp(Color3.fromHex("#F87171"), 0.35)
				else restRing
			TweenService:Create(disc, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundColor3 = restBg,
			}):Play()
			TweenService:Create(ringStroke, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Color = currentRing,
				Thickness = 1.8,
			}):Play()
		end)
	end

	local entry: MotionEntry = {
		Kind = "SpiritFlame",
		Target = host,
		Speed = 0,
		Phase = 0,
		BaseColor = col,
	}
	applySpiritFlamePalette(entry, paletteOrColor, accentColor)
	table.insert(entries, entry)
end

function LivingUIMotion.AttachSpecularSheen(
	button: GuiObject,
	intervalSec: number?,
	durationSec: number?
): Frame
	local existing = button:FindFirstChild("SheenOverlay")
	if existing and existing:IsA("Frame") then
		local existingGrad = existing:FindFirstChildOfClass("UIGradient")
		if existingGrad then
			local entry = findEntry(existingGrad, "SheenSweep")
			if entry then
				entry.Interval = intervalSec or 3.5
				entry.Duration = durationSec or 0.28
			end
		end
		return existing
	end

	local clip = Instance.new("Frame")
	clip.Name = "SheenOverlay"
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundColor3 = Color3.new(1, 1, 1)
	clip.BackgroundTransparency = 0
	clip.BorderSizePixel = 0
	clip.Active = false
	clip.ClipsDescendants = true
	clip.ZIndex = button.ZIndex + 3
	clip.Parent = button

	local corner = button:FindFirstChildOfClass("UICorner")
	if not corner then
		local face = button:FindFirstChild("Face")
		if face then
			corner = face:FindFirstChildOfClass("UICorner")
		end
	end
	if corner then
		corner:Clone().Parent = clip
	end

	local grad = Instance.new("UIGradient")
	grad.Name = "SheenGradient"
	grad.Rotation = 28
	grad.Offset = Vector2.new(-1.5, 0)
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 1.0),
		NumberSequenceKeypoint.new(0.36, 1.0),
		NumberSequenceKeypoint.new(0.50, 0.48),
		NumberSequenceKeypoint.new(0.64, 1.0),
		NumberSequenceKeypoint.new(1.00, 1.0),
	})
	grad.Parent = clip

	table.insert(entries, {
		Kind = "SheenSweep",
		Target = grad,
		Speed = 0,
		Phase = math.random() * 1.5,
		Interval = intervalSec or 3.5,
		Duration = durationSec or 0.28,
	})
	ensureLoop()
	return clip
end

function LivingUIMotion.PlayHorizontalScanline(container: Frame, glowColor: Color3?)
	if not container.Parent then
		return
	end
	local col = glowColor or Color3.fromHex("#38BDF8")

	-- Wrap in a clipped overlay when container allows breakout chrome so beam never spills out
	local host: Frame = container
	local cleanupTarget: Instance? = nil
	if not container.ClipsDescendants then
		local mask = Instance.new("Frame")
		mask.Name = "ScanlineMask"
		mask.Size = UDim2.fromScale(1, 1)
		mask.BackgroundTransparency = 1
		mask.BorderSizePixel = 0
		mask.Active = false
		mask.ClipsDescendants = true
		mask.ZIndex = container.ZIndex + 20
		mask.Parent = container
		local c = container:FindFirstChildOfClass("UICorner")
		if c then
			c:Clone().Parent = mask
		end
		host = mask
		cleanupTarget = mask
	end

	local beam = Instance.new("Frame")
	beam.Name = "ScanlineBeam"
	beam.Size = UDim2.new(1, 0, 0, 14)
	beam.Position = UDim2.fromScale(0, 0)
	beam.BackgroundColor3 = col
	beam.BackgroundTransparency = 0
	beam.BorderSizePixel = 0
	beam.Active = false
	beam.ZIndex = host.ZIndex + 2
	beam.Parent = host

	local targetToDestroy: Instance = cleanupTarget or beam

	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, col),
		ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1.0, col),
	})
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.0),
		NumberSequenceKeypoint.new(0.5, 0.05),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	grad.Parent = beam

	local tw = TweenService:Create(beam, TweenInfo.new(0.20, Enum.EasingStyle.Linear), {
		Position = UDim2.fromScale(0, 1),
	})
	tw.Completed:Once(function()
		if targetToDestroy.Parent then
			targetToDestroy:Destroy()
		end
	end)
	tw:Play()
end

function LivingUIMotion.AttachAmbientBokeh(canvas: Frame, tintColor: Color3?, count: number?): Frame
	local col = tintColor or Color3.fromHex("#C9972E")
	local existing = canvas:FindFirstChild("AmbientBokehLayer")
	if existing and existing:IsA("Frame") then
		for _, ch in ipairs(existing:GetChildren()) do
			if ch:IsA("Frame") then
				ch.BackgroundColor3 = col
				local core = ch:FindFirstChild("Core")
				if core and core:IsA("Frame") then
					core.BackgroundColor3 = col:Lerp(Color3.new(1, 1, 1), 0.35)
				end
			end
		end
		return existing
	end

	local layer = Instance.new("Frame")
	layer.Name = "AmbientBokehLayer"
	layer.Size = UDim2.fromScale(1, 1)
	layer.BackgroundTransparency = 1
	layer.BorderSizePixel = 0
	layer.Active = false
	layer.ClipsDescendants = true
	layer.ZIndex = canvas.ZIndex + 1
	layer.Parent = canvas

	local corner = canvas:FindFirstChildOfClass("UICorner")
	if corner then
		corner:Clone().Parent = layer
	end

	local orbCount = math.clamp(count or 8, 6, 10)
	local orbs: { BokehOrb } = {}
	for i = 1, orbCount do
		local diameter = 38 + ((i * 23) % 58)
		local bx = ((i * 0.37) % 0.84) + 0.08
		local by = ((i * 0.29 + 0.13) % 0.80) + 0.10
		local alpha = 0.80 + ((i % 4) * 0.03) -- 0.80..0.89 soft atmospheric glow

		local orb = Instance.new("Frame")
		orb.Name = "BokehOrb_" .. tostring(i)
		orb.AnchorPoint = Vector2.new(0.5, 0.5)
		orb.Position = UDim2.fromScale(bx, by)
		orb.Size = UDim2.fromOffset(diameter * 1.4, diameter * 0.85)
		orb.Rotation = -25 + (i % 3) * 18
		orb.BackgroundColor3 = col
		orb.BackgroundTransparency = 0
		orb.BorderSizePixel = 0
		orb.Active = false
		orb.ZIndex = layer.ZIndex
		orb.Parent = layer

		local oc = Instance.new("UICorner")
		oc.CornerRadius = UDim.new(0.5, 0)
		oc.Parent = orb

		local og = Instance.new("UIGradient")
		og.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.00, 1.00),
			NumberSequenceKeypoint.new(0.50, math.clamp(alpha + 0.06, 0.88, 0.94)),
			NumberSequenceKeypoint.new(1.00, 1.00),
		})
		og.Parent = orb

		table.insert(orbs, {
			Frame = orb,
			BaseX = bx,
			BaseY = by,
			AmpX = 0.025 + (i % 3) * 0.012,
			AmpY = 0.030 + ((i + 1) % 3) * 0.014,
			FreqX = 0.22 + (i % 4) * 0.07,
			FreqY = 0.18 + ((i + 2) % 4) * 0.06,
			Phase = i * 1.17,
		})
	end

	table.insert(entries, {
		Kind = "AmbientBokeh",
		Target = layer,
		Speed = 1,
		Phase = 0,
		Orbs = orbs,
	})
	ensureLoop()
	return layer
end

function LivingUIMotion.OpenVerticalSlit(band: Frame, targetHeightScale: number)
	local widthScale = band.Size.X.Scale
	local widthOffset = band.Size.X.Offset
	if widthScale == 0 and widthOffset == 0 then
		widthScale = 1
	end
	band.ClipsDescendants = true
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromScale(0.5, 0.5)
	band.Size = UDim2.new(widthScale, widthOffset, 0.02, 0)
	band.Visible = true
	TweenService:Create(band, TweenInfo.new(0.23, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.new(widthScale, widthOffset, targetHeightScale, 0),
	}):Play()
end

function LivingUIMotion.CloseVerticalSlit(band: Frame, onDone: (() -> ())?)
	local widthScale = band.Size.X.Scale
	local widthOffset = band.Size.X.Offset
	if widthScale == 0 and widthOffset == 0 then
		widthScale = 1
	end
	band.ClipsDescendants = true
	local tw = TweenService:Create(band, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Size = UDim2.new(widthScale, widthOffset, 0.003, 0),
	})
	tw.Completed:Once(function()
		task.delay(0.03, function()
			if band.Parent then
				band.Visible = false
			end
			if onDone then
				onDone()
			end
		end)
	end)
	tw:Play()
end

local diamondTransitionActive = false

function LivingUIMotion.PlaySteppedDiamondTransition(rootGui: ScreenGui, onMidpoint: () -> ())
	if diamondTransitionActive then
		pcall(onMidpoint)
		return
	end
	diamondTransitionActive = true

	local existing = rootGui:FindFirstChild("SteppedDiamondTransition")
	if existing then
		existing:Destroy()
	end

	local cols = 12
	local rows = 7
	local cam = Workspace.CurrentCamera
	local vp = if cam and cam.ViewportSize.X > 0 and cam.ViewportSize.Y > 0
		then cam.ViewportSize
		else Vector2.new(1920, 1080)
	local tilePx = math.ceil(math.max(vp.X / cols, vp.Y / rows) * 1.58)
	local fullTileSize = UDim2.fromOffset(tilePx, tilePx)

	local overlay = Instance.new("Frame")
	overlay.Name = "SteppedDiamondTransition"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundTransparency = 1
	overlay.BorderSizePixel = 0
	overlay.Active = true
	overlay.ClipsDescendants = true
	overlay.ZIndex = 200
	overlay.Parent = rootGui

	local plumTiles: { { Frame: Frame, Col: number, Row: number } } = {}
	local blackTiles: { { Frame: Frame, Col: number, Row: number } } = {}

	local plumColor = Color3.fromHex("#221833")
	local blackColor = Color3.fromHex("#040307")

	for row = 1, rows do
		for col = 1, cols do
			local pos = UDim2.fromScale((col - 0.5) / cols, (row - 0.5) / rows)

			local t1 = Instance.new("Frame")
			t1.Name = "Plum_" .. col .. "_" .. row
			t1.AnchorPoint = Vector2.new(0.5, 0.5)
			t1.Position = pos
			t1.Size = UDim2.fromOffset(0, 0)
			t1.Rotation = 45
			t1.BackgroundColor3 = plumColor
			t1.BorderSizePixel = 0
			t1.ZIndex = 201
			t1.Parent = overlay
			table.insert(plumTiles, { Frame = t1, Col = col, Row = row })

			local t2 = Instance.new("Frame")
			t2.Name = "Black_" .. col .. "_" .. row
			t2.AnchorPoint = Vector2.new(0.5, 0.5)
			t2.Position = pos
			t2.Size = UDim2.fromOffset(0, 0)
			t2.Rotation = 45
			t2.BackgroundColor3 = blackColor
			t2.BorderSizePixel = 0
			t2.ZIndex = 202
			t2.Parent = overlay
			table.insert(blackTiles, { Frame = t2, Col = col, Row = row })
		end
	end

	-- Phase 1: 0.55s diagonal wipe-in (Layer 1 plum leads, Layer 2 black trails 0.22s)
	local wipeInInfo = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for i = 1, #plumTiles do
		local p = plumTiles[i]
		local b = blackTiles[i]
		local diagDelay = ((p.Col - 1) + (p.Row - 1)) * 0.018
		task.delay(diagDelay, function()
			if p.Frame.Parent then
				TweenService:Create(p.Frame, wipeInInfo, { Size = fullTileSize }):Play()
			end
		end)
		task.delay(diagDelay + 0.22, function()
			if b.Frame.Parent then
				TweenService:Create(b.Frame, wipeInInfo, { Size = fullTileSize }):Play()
			end
		end)
	end

	-- Phase 2: 0.15s blackout hold invoking onMidpoint(), then Phase 3: 0.68s center-out iris reveal
	task.delay(0.55, function()
		pcall(onMidpoint)
		task.delay(0.15, function()
			local irisOutInfo = TweenInfo.new(0.20, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			local maxDelay = 0
			for i = 1, #plumTiles do
				local p = plumTiles[i]
				local b = blackTiles[i]
				local dx = p.Col - (cols + 1) * 0.5
				local dy = p.Row - (rows + 1) * 0.5
				local dist = math.sqrt(dx * dx + dy * dy)
				local delayBlack = dist * 0.040
				local delayPlum = delayBlack + 0.22
				if delayPlum > maxDelay then
					maxDelay = delayPlum
				end
				task.delay(delayBlack, function()
					if b.Frame.Parent then
						TweenService:Create(b.Frame, irisOutInfo, { Size = UDim2.fromOffset(0, 0) }):Play()
					end
				end)
				task.delay(delayPlum, function()
					if p.Frame.Parent then
						TweenService:Create(p.Frame, irisOutInfo, { Size = UDim2.fromOffset(0, 0) }):Play()
					end
				end)
			end

			task.delay(math.max(0.68, maxDelay + 0.22), function()
				if overlay.Parent then
					overlay:Destroy()
				end
				diamondTransitionActive = false
			end)
		end)
	end)
end

return LivingUIMotion

