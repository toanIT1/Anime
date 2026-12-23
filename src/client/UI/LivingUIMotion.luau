--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local VFXAssets = require(ReplicatedStorage.Shared.VFXAssets)

local VisualTheme = require(script.Parent.Parent.Visuals.VisualTheme)
local Motion = VisualTheme.Motion
local LivingUIMotion = {}

LivingUIMotion.Palettes = VisualTheme.Palettes

-- Calm policy: cycling gradients at 48-75 units read as glare on a dark panel and
-- cost a tween per frame per element. Slower cycles keep the accent readable.
LivingUIMotion.PaletteSpeeds = {
	UnitsFireGold = 30,
	VioletOrbit = 40,
	FrostCyan = 34,
	AnniversaryGold = 28,
	SummonGlobal = 18,
	SummonSelection = 18,
	IridescentSlot = 28,
	EmeraldForge = 30,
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

type EmberSpec = {
	Frame: Frame,
	BaseX: number,
	SwayAmt: number,
	SwayFreq: number,
	SwayPhase: number,
	Speed: number,
	Phase: number,
	Spin: number,
	SpinSpeed: number,
}

type MotionEntry = {
	Kind: "RotateGradient" | "FlowingText" | "RainbowHue" | "SheenSweep" | "ChromaSweep" | "AmbientBokeh" | "HorizontalPingPong" | "OceanWave" | "SpiritFlame" | "DualComet" | "SubtleAura" | "RarityEmbers",
	Target: Instance,
	Speed: number,
	Phase: number,
	Sat: number?,
	Val: number?,
	Interval: number?,
	Duration: number?,
	Amp: number?,
	BaseColor: Color3?,
	PeakColor: Color3?,
	FlameImg: ImageLabel?,
	CoreFlameImg: ImageLabel?,
	BaseSwirlImg: ImageLabel?,
	FlameGrad: UIGradient?,
	BaseSwirlGrad: UIGradient?,
	Orbs: { BokehOrb }?,
	Embers: { EmberSpec }?,
	StrokeRef: UIStroke?,
	Pulse: boolean?,
	PulsePhase: number?,
	Colors: { Color3 }?,
	Host: GuiObject?,
	Cleanup: (() -> ())?,
}

local entries: { MotionEntry } = {}
local heartbeatConn: RBXScriptConnection? = nil
local elapsed = 0

-- Sheen sweep travel (in normalized gradient space). Both ends sit fully outside
-- the frame, so the wrap back to -SHEEN_TRAVEL is invisible: no reset snap.
local SHEEN_DEFAULT_INTERVAL = 2.6
local SHEEN_DEFAULT_SWEEP = 1.0
local SHEEN_TRAVEL = 1.35
local COMET_PULSE_PERIOD = 2.2
local COMET_PULSE_MIN = 0.05
local COMET_PULSE_MAX = 0.28
local EMBER_FADE_IN = 0.18
local EMBER_FADE_OUT = 0.62
local EMBER_MIN_ALPHA = 0.25

-- Closed-loop palette sampler for the periodic text gradient. The last color
-- wraps back to the first, so u = 0 and u = 1 land on the same color and the
-- phase shift never shows a seam. No UIGradient.Offset.X scrolling is used.
local function sampleClosedLoop(colors: { Color3 }, u: number): Color3
	local count = #colors
	if count == 0 then
		return Motion.White
	elseif count == 1 then
		return colors[1] :: Color3
	end
	local wrapped = u % 1
	if wrapped < 0 then
		wrapped += 1
	end
	local pos = wrapped * count
	local base = math.floor(pos)
	local i0 = base % count
	local i1 = (i0 + 1) % count
	return colors[i0 + 1]:Lerp(colors[i1 + 1], pos - base)
end

-- Six evenly spaced stops sampled from the closed palette at the current phase:
-- the gradient content itself travels, so the loop has no reset frame.
local function flowingTextColorSequence(palette: { Color3 }, phase: number): ColorSequence
	local function at(t: number): Color3
		return sampleClosedLoop(palette, (t - phase) % 1)
	end
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, at(0.0)),
		ColorSequenceKeypoint.new(0.2, at(0.2)),
		ColorSequenceKeypoint.new(0.4, at(0.4)),
		ColorSequenceKeypoint.new(0.6, at(0.6)),
		ColorSequenceKeypoint.new(0.8, at(0.8)),
		ColorSequenceKeypoint.new(1.0, at(1.0)),
	})
end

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
	heartbeatConn = RunService.RenderStepped:Connect(function(dt: number)
		elapsed += dt
		local now = os.clock()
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
				if e.Kind == "RotateGradient" or e.Kind == "SubtleAura" then
					if target:IsA("UIGradient") then
						-- One-direction continuous spin: the angle accumulates per frame, so
						-- the 360 -> 0 wrap is just a modulo of the same visual state.
						e.Phase = (e.Phase + e.Speed * dt) % 360
						target.Rotation = e.Phase
					end
				elseif e.Kind == "ChromaSweep" then
					if target:IsA("UIGradient") then
						local cycle = (now * e.Speed + e.Phase) % 2.0
						target.Offset = Vector2.new(-1.0 + cycle, 0)
					end
				elseif e.Kind == "FlowingText" then
					local palette = e.Colors
					local host = e.Host
					if palette and host and target:IsA("UIGradient") and host.AbsoluteSize.X > 0 then
						-- Periodic ColorSequence phase shift: colors travel around a closed
						-- loop, no Offset.X modulo, no end-of-cycle snap or pause.
						e.Phase = (e.Phase + dt * e.Speed) % 1
						target.Offset = Vector2.zero
						target.Color = flowingTextColorSequence(palette, e.Phase)
					end
				elseif e.Kind == "RainbowHue" then
					applyRainbowAt(target, e.Speed, e.Phase, e.Sat or 0.85, e.Val or 1.0)
				elseif e.Kind == "SheenSweep" then
					if target:IsA("UIGradient") then
						local interval = e.Interval or SHEEN_DEFAULT_INTERVAL
						local duration = e.Duration or SHEEN_DEFAULT_SWEEP
						local cycle = (elapsed + e.Phase) % interval
						if cycle <= duration then
							local a = cycle / duration
							-- Smoothstep in-out: gentle start and stop instead of a hard slide.
							local eased = a * a * (3 - 2 * a)
							target.Offset = Vector2.new(-SHEEN_TRAVEL + 2 * SHEEN_TRAVEL * eased, 0)
						else
							-- Parked fully outside the clipped frame, fully transparent.
							target.Offset = Vector2.new(-SHEEN_TRAVEL, 0)
						end
					end
				elseif e.Kind == "DualComet" then
					if target:IsA("UIGradient") then
						-- Two symmetric bright heads chase each other around the border.
						e.Phase = (e.Phase + e.Speed * dt) % 360
						target.Rotation = e.Phase
						local strokeRef = e.StrokeRef
						if e.Pulse == true and strokeRef and strokeRef.Parent then
							local pulse = 0.5 + 0.5 * math.sin(elapsed * (math.pi * 2 / COMET_PULSE_PERIOD) + (e.PulsePhase or 0))
							strokeRef.Transparency = COMET_PULSE_MIN + (COMET_PULSE_MAX - COMET_PULSE_MIN) * pulse
						end
					end
				elseif e.Kind == "RarityEmbers" and e.Embers then
					local layer = target
					local layerReady = true
					if layer:IsA("GuiObject") then
						layerReady = layer.AbsoluteSize.Y > 0
					end
					if layerReady then
						for _, ember in ipairs(e.Embers) do
							local frame = ember.Frame
							if frame.Parent then
								local rise = (ember.Phase + elapsed * ember.Speed) % 1
								local sway = math.sin(elapsed * ember.SwayFreq + ember.SwayPhase) * ember.SwayAmt
								frame.Position = UDim2.fromScale(ember.BaseX + sway, 1 - rise)
								frame.Rotation = ember.Spin + elapsed * ember.SpinSpeed
								local alpha
								if rise < EMBER_FADE_IN then
									-- Fade in from the bottom edge: invisible -> steady ember.
									alpha = 1 - (1 - EMBER_MIN_ALPHA) * (rise / EMBER_FADE_IN)
								elseif rise > EMBER_FADE_OUT then
									-- Melt away before touching the top edge.
									alpha = EMBER_MIN_ALPHA + (1 - EMBER_MIN_ALPHA) * ((rise - EMBER_FADE_OUT) / (1 - EMBER_FADE_OUT))
								else
									alpha = EMBER_MIN_ALPHA
								end
								frame.BackgroundTransparency = math.clamp(alpha, 0, 1)
							end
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

local CALM_STATIC_BORDER = ColorSequence.new({
	ColorSequenceKeypoint.new(0.00, Motion.SteelDark),
	ColorSequenceKeypoint.new(1.00, Motion.SteelLight),
})

function LivingUIMotion.AttachChromaSweep(
	parent: Instance,
	colorSeq: ColorSequence?,
	_speed: number?,
	_phase: number?,
	rotationDeg: number?
): UIGradient
	if parent:IsA("UIStroke") then
		parent.Color = Motion.White
	end
	local existing = parent:FindFirstChild("ChromaSweepGradient")
	local grad: UIGradient
	if existing and existing:IsA("UIGradient") then
		grad = existing
	else
		grad = Instance.new("UIGradient")
		grad.Name = "ChromaSweepGradient"
		grad.Parent = parent
	end

	local resolved = if (not colorSeq or colorSeq == LivingUIMotion.Palettes.IridescentChroma or colorSeq == LivingUIMotion.Palettes.IridescentSlot)
		then CALM_STATIC_BORDER
		else colorSeq
	grad.Color = resolved
	grad.Rotation = rotationDeg or 0
	grad.Offset = Vector2.new(0, 0)
	return grad
end

function LivingUIMotion.AttachRotatingGradient(
	parent: Instance,
	colorSeq: ColorSequence,
	_degPerSec: number?,
	_phaseDeg: number?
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

	local resolved = if (colorSeq == LivingUIMotion.Palettes.IridescentChroma or colorSeq == LivingUIMotion.Palettes.IridescentSlot)
		then CALM_STATIC_BORDER
		else colorSeq
	grad.Color = resolved
	grad.Rotation = 45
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
			Kind = "RainbowHue" :: "RainbowHue",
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
			Kind = "HorizontalPingPong" :: "HorizontalPingPong",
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
			Kind = "OceanWave" :: "OceanWave",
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
	local hotTip = baseColor:Lerp(Motion.FlameTip, 0.58)
	local mid = baseColor:Lerp(Motion.White, 0.18)
	local richBase = baseColor:Lerp(Motion.FlameBase, 0.18)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, hotTip),
		ColorSequenceKeypoint.new(0.45, mid),
		ColorSequenceKeypoint.new(1.00, richBase),
	})
end

local function applySpiritFlamePalette(entry: MotionEntry, paletteOrColor: ColorSequence | Color3, accentColor: Color3?)
	local col = accentColor or (if typeof(paletteOrColor) == "Color3" then paletteOrColor :: Color3 else Motion.Alert)
	entry.BaseColor = col

	local host = entry.Target
	if host and host:IsA("GuiObject") then
		local disc = host:FindFirstChild("CloseDisc")
		if disc and disc:IsA("Frame") then
			local stroke = disc:FindFirstChild("CloseRingStroke")
			if stroke and stroke:IsA("UIStroke") then
				stroke.Color = col:Lerp(Motion.Alert, 0.35)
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
	local col = accentColor or (if typeof(paletteOrColor) == "Color3" then paletteOrColor :: Color3 else Motion.Alert)
	local hoverBg = Motion.Hover

	-- Minimal ghost close disc: borderless transparent hit-target, gentle hover wash only.
	local disc = Instance.new("Frame")
	disc.Name = "CloseDisc"
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.Size = UDim2.fromOffset(34, 34)
	disc.BackgroundColor3 = hoverBg
	disc.BackgroundTransparency = 1
	disc.BorderSizePixel = 0
	disc.Active = false
	disc.ZIndex = z + 1
	disc.Parent = host

	local discCorner = Instance.new("UICorner")
	discCorner.CornerRadius = UDim.new(0, 8)
	discCorner.Parent = disc

	-- Crisp centered borderless "X"
	local xLbl = Instance.new("TextLabel")
	xLbl.Name = "XLabel"
	xLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	xLbl.Position = UDim2.fromScale(0.5, 0.5)
	xLbl.Size = UDim2.fromOffset(24, 24)
	xLbl.BackgroundTransparency = 1
	xLbl.Font = Enum.Font.BuilderSansExtraBold
	xLbl.TextSize = 18
	xLbl.TextColor3 = Motion.White
	xLbl.TextStrokeTransparency = 1
	xLbl.Text = "X"
	xLbl.Active = false
	xLbl.ZIndex = z + 3
	xLbl.Parent = disc

	if host:IsA("GuiButton") then
		host.MouseEnter:Connect(function()
			TweenService:Create(disc, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundTransparency = 0.62,
			}):Play()
		end)
		host.MouseLeave:Connect(function()
			TweenService:Create(disc, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				BackgroundTransparency = 1,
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
	clip.BackgroundColor3 = Motion.White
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
		Kind = "SheenSweep" :: "SheenSweep",
		Target = grad,
		Speed = 0,
		Phase = math.random() * 1.5,
		Interval = intervalSec or 3.5,
		Duration = durationSec or 0.28,
	})
	ensureLoop()
	return clip
end

-- ============================================================================
-- Đợt 2.6 motion helpers: rotating stroke, flowing text gradient, sheen sweep.
-- Every helper registers into the single shared RenderStepped pass above and
-- returns cleanup() so a unit swap or a grid rebuild stops the work instead of
-- leaking a motion entry for an instance that is about to be destroyed.
-- ============================================================================

local ROTATING_STROKE_DEFAULT_DEG = 50 -- one revolution every 7.2 s
local FLOWING_TEXT_DEFAULT_CYCLES = 1 / 2.6 -- ~2.6 s per closed multi-hue color loop
local FLOWING_TEXT_DEFAULT_ROTATION = 18
local SHEEN_REST_PEAK_ALPHA = 0.76
local SHEEN_HOVER_PEAK_ALPHA = 0.62

local function removeEntry(entry: MotionEntry)
	local idx = table.find(entries, entry)
	if idx then
		table.remove(entries, idx)
	end
end

-- A closed caller sequence repeats its first color at the last stop; drop the
-- duplicate so the loop does not dwell twice on the same color.
local function paletteFromSequence(colorSeq: ColorSequence): { Color3 }
	local palette: { Color3 } = {}
	for _, keypoint in ipairs(colorSeq.Keypoints) do
		table.insert(palette, keypoint.Value)
	end
	if #palette > 1 and palette[#palette] == palette[1] then
		table.remove(palette)
	end
	return palette
end

-- Registers one entry and wires auto-removal when its host is destroyed.
-- The returned cleanup() is safe to call twice.
local function attachTrackedEntry(entry: MotionEntry, host: Instance): () -> ()
	table.insert(entries, entry)
	ensureLoop()
	local cleaned = false
	local conn: RBXScriptConnection? = nil
	local function cleanup()
		if cleaned then
			return
		end
		cleaned = true
		if conn then
			conn:Disconnect()
		end
		removeEntry(entry)
	end
	entry.Cleanup = cleanup
	conn = host.Destroying:Connect(cleanup)
	return cleanup
end

local function buildSheenTransparency(peakAlpha: number): NumberSequence
	-- 0.00 and 1.00 are always fully invisible, so the band can enter/leave the
	-- frame without a hard edge and the parked position never shows.
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 1.0),
		NumberSequenceKeypoint.new(0.35, 1.0),
		NumberSequenceKeypoint.new(0.50, peakAlpha),
		NumberSequenceKeypoint.new(0.65, 1.0),
		NumberSequenceKeypoint.new(1.00, 1.0),
	})
end

function LivingUIMotion.AttachRotatingStroke(
	stroke: UIStroke,
	colorSeq: ColorSequence,
	degPerSec: number?
): () -> ()
	local gradName = "LivingRotatingStrokeGrad"
	local existing = stroke:FindFirstChild(gradName)
	local grad: UIGradient
	if existing and existing:IsA("UIGradient") then
		grad = existing
	else
		grad = Instance.new("UIGradient")
		grad.Name = gradName
		grad.Parent = stroke
	end

	local speed = degPerSec or ROTATING_STROKE_DEFAULT_DEG
	local running = findEntry(grad, "RotateGradient")
	if running then
		running.Speed = speed
		grad.Color = colorSeq
		return running.Cleanup or function() end
	end

	-- White = UITheme.Palette.Text.Primary. UITheme cannot be required from this
	-- module (UITheme -> AnimeTheme -> LivingUIMotion would require recursively),
	-- so the neutral tint the gradient multiplies against stays literal.
	local originalColor = stroke.Color
	stroke.Color = Motion.White
	grad.Color = colorSeq
	grad.Rotation = 0

	local cleanup = attachTrackedEntry({
		Kind = "RotateGradient",
		Target = grad,
		Speed = speed,
		Phase = 0,
	}, stroke)

	return function()
		cleanup()
		if grad.Parent then
			grad:Destroy()
		end
		if stroke.Parent then
			stroke.Color = originalColor
		end
	end
end

function LivingUIMotion.AttachFlowingTextGradient(
	label: TextLabel,
	colorSeq: ColorSequence,
	rotation: number?,
	speed: number?
): () -> ()
	local gradName = "LivingFlowingTextGrad"
	local existing = label:FindFirstChild(gradName)
	local grad: UIGradient
	if existing and existing:IsA("UIGradient") then
		grad = existing
	else
		grad = Instance.new("UIGradient")
		grad.Name = gradName
		grad.Parent = label
	end

	local palette = paletteFromSequence(colorSeq)
	local flowSpeed = speed or FLOWING_TEXT_DEFAULT_CYCLES
	local resolvedRotation = rotation or FLOWING_TEXT_DEFAULT_ROTATION
	local running = findEntry(grad, "FlowingText")
	if running then
		running.Speed = flowSpeed
		running.Colors = palette
		running.Host = label
		grad.Rotation = resolvedRotation
		grad.Offset = Vector2.zero
		grad.Color = colorSeq
		return running.Cleanup or function() end
	end

	-- White = UITheme.Palette.Text.Primary; see AttachRotatingStroke note.
	local originalColor = label.TextColor3
	label.TextColor3 = Motion.White
	grad.Color = colorSeq
	grad.Rotation = resolvedRotation
	grad.Offset = Vector2.zero

	local cleanup = attachTrackedEntry({
		Kind = "FlowingText",
		Target = grad,
		Speed = flowSpeed,
		Phase = math.random(), -- random start keeps labels out of lockstep
		Colors = palette,
		Host = label,
	}, label)

	return function()
		cleanup()
		if grad.Parent then
			grad:Destroy()
		end
		if label.Parent then
			label.TextColor3 = originalColor
		end
	end
end

function LivingUIMotion.AttachSheenSweep(
	target: GuiObject,
	cornerRadius: UDim,
	intervalSec: number?,
	sweepSec: number?
): () -> ()
	local stale = target:FindFirstChild("LivingSheenOverlay")
	if stale then
		stale:Destroy()
	end
	target.ClipsDescendants = true

	local overlay = Instance.new("Frame")
	overlay.Name = "LivingSheenOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Motion.White
	overlay.BackgroundTransparency = 0
	overlay.BorderSizePixel = 0
	overlay.Active = false
	overlay.ClipsDescendants = true
	overlay.ZIndex = target.ZIndex + 2
	overlay.Parent = target

	local corner = Instance.new("UICorner")
	corner.CornerRadius = cornerRadius
	corner.Parent = overlay

	local grad = Instance.new("UIGradient")
	grad.Name = "LivingSheenGrad"
	grad.Rotation = 30
	grad.Offset = Vector2.new(-SHEEN_TRAVEL, 0)
	grad.Transparency = buildSheenTransparency(SHEEN_REST_PEAK_ALPHA)
	grad.Parent = overlay

	local interval = intervalSec or SHEEN_DEFAULT_INTERVAL
	local cleanup = attachTrackedEntry({
		Kind = "SheenSweep",
		Target = grad,
		Speed = 0,
		Phase = math.random() * interval,
		Interval = interval,
		Duration = sweepSec or SHEEN_DEFAULT_SWEEP,
	}, overlay)

	-- Hover brightens the band slightly without touching the animation clock.
	-- Any GuiObject fires MouseEnter/MouseLeave; the badge is a Frame, not a button.
	local enterConn: RBXScriptConnection? = nil
	local leaveConn: RBXScriptConnection? = nil
	enterConn = target.MouseEnter:Connect(function()
		if grad.Parent then
			grad.Transparency = buildSheenTransparency(SHEEN_HOVER_PEAK_ALPHA)
		end
	end)
	leaveConn = target.MouseLeave:Connect(function()
		if grad.Parent then
			grad.Transparency = buildSheenTransparency(SHEEN_REST_PEAK_ALPHA)
		end
	end)

	return function()
		cleanup()
		if enterConn then
			enterConn:Disconnect()
		end
		if leaveConn then
			leaveConn:Disconnect()
		end
		if overlay.Parent then
			overlay:Destroy()
		end
	end
end

-- ============================================================================
-- Đợt 2.7 top-tier anime helpers: dual-comet border, subtle aura wash and
-- floating rarity embers. All register into the same shared RenderStepped pass
-- above; the ember pool is allocated once in the attach call, never per frame.
-- ============================================================================

local COMET_STROKE_DEFAULT_DEG = 55
local AURA_DEFAULT_DEG = 12
local AURA_BACKGROUND_TRANSPARENCY = 0.86
local EMBER_DEFAULT_COUNT = 7
local EMBER_SIZE_MIN = 3
local EMBER_SIZE_MAX = 6

function LivingUIMotion.AttachDualCometStroke(
	stroke: UIStroke,
	baseColor: Color3,
	peakColor: Color3,
	degPerSec: number?,
	pulseGlow: boolean?
): () -> ()
	local gradName = "LivingDualCometGrad"
	local existing = stroke:FindFirstChild(gradName)
	local grad: UIGradient
	if existing and existing:IsA("UIGradient") then
		grad = existing
	else
		grad = Instance.new("UIGradient")
		grad.Name = gradName
		grad.Parent = stroke
	end

	local speed = degPerSec or COMET_STROKE_DEFAULT_DEG
	local cometColor = ColorSequence.new({
		ColorSequenceKeypoint.new(0.00, baseColor),
		ColorSequenceKeypoint.new(0.25, peakColor),
		ColorSequenceKeypoint.new(0.50, baseColor),
		ColorSequenceKeypoint.new(0.75, peakColor),
		ColorSequenceKeypoint.new(1.00, baseColor),
	})

	local running = findEntry(grad, "DualComet")
	if running then
		running.Speed = speed
		running.Pulse = pulseGlow == true
		running.StrokeRef = stroke
		grad.Color = cometColor
		return running.Cleanup or function() end
	end

	-- White = UITheme.Palette.Text.Primary; see AttachRotatingStroke note.
	local originalColor = stroke.Color
	local originalTransparency = stroke.Transparency
	stroke.Color = Motion.White
	grad.Color = cometColor
	grad.Rotation = 0

	local cleanup = attachTrackedEntry({
		Kind = "DualComet",
		Target = grad,
		Speed = speed,
		Phase = 0,
		BaseColor = baseColor,
		PeakColor = peakColor,
		StrokeRef = stroke,
		Pulse = pulseGlow == true,
		PulsePhase = math.random() * math.pi * 2,
	}, stroke)

	return function()
		cleanup()
		if grad.Parent then
			grad:Destroy()
		end
		if stroke.Parent then
			stroke.Color = originalColor
			stroke.Transparency = originalTransparency
		end
	end
end

function LivingUIMotion.AttachSubtleAura(
	container: GuiObject,
	primaryColor: Color3,
	secondaryColor: Color3,
	degPerSec: number?
): () -> ()
	local stale = container:FindFirstChild("LivingSubtleAura")
	if stale then
		stale:Destroy()
	end
	container.ClipsDescendants = true

	-- Oversized wash so the rotating two-tone gradient always fills the frame;
	-- the container clips it and the gradient alpha fades the border out.
	local wash = Instance.new("Frame")
	wash.Name = "LivingSubtleAura"
	wash.AnchorPoint = Vector2.new(0.5, 0.5)
	wash.Position = UDim2.fromScale(0.5, 0.5)
	wash.Size = UDim2.fromScale(1.6, 1.6)
	wash.BackgroundColor3 = Motion.White
	wash.BackgroundTransparency = AURA_BACKGROUND_TRANSPARENCY
	wash.BorderSizePixel = 0
	wash.Active = false
	wash.ZIndex = container.ZIndex
	wash.Parent = container

	local containerCorner = container:FindFirstChildOfClass("UICorner")
	if containerCorner then
		containerCorner:Clone().Parent = wash
	end

	local grad = Instance.new("UIGradient")
	grad.Name = "LivingSubtleAuraGrad"
	grad.Color = ColorSequence.new(primaryColor, secondaryColor)
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.00, 1.0),
		NumberSequenceKeypoint.new(0.22, 0.0),
		NumberSequenceKeypoint.new(0.50, 0.0),
		NumberSequenceKeypoint.new(0.78, 0.0),
		NumberSequenceKeypoint.new(1.00, 1.0),
	})
	grad.Rotation = 0
	grad.Parent = wash

	local cleanup = attachTrackedEntry({
		Kind = "SubtleAura",
		Target = grad,
		Speed = degPerSec or AURA_DEFAULT_DEG,
		Phase = 0,
		BaseColor = primaryColor,
		PeakColor = secondaryColor,
		Host = container,
	}, wash)

	return function()
		cleanup()
		if wash.Parent then
			wash:Destroy()
		end
	end
end

function LivingUIMotion.AttachRarityEmbers(
	container: GuiObject,
	colors: { Color3 },
	count: number?
): () -> ()
	local stale = container:FindFirstChild("LivingRarityEmbers")
	if stale then
		stale:Destroy()
	end

	local total = math.clamp(math.floor(count or EMBER_DEFAULT_COUNT), 1, 12)
	local palette = if #colors > 0 then colors else { Motion.White }

	-- Clipped FX layer: above the panel background, below text whose ZIndex is higher.
	local layer = Instance.new("Frame")
	layer.Name = "LivingRarityEmbers"
	layer.Size = UDim2.fromScale(1, 1)
	layer.BackgroundTransparency = 1
	layer.BorderSizePixel = 0
	layer.Active = false
	layer.ClipsDescendants = true
	layer.ZIndex = container.ZIndex + 1
	layer.Parent = container

	local embers: { EmberSpec } = {}
	for i = 1, total do
		local size = EMBER_SIZE_MIN + math.random() * (EMBER_SIZE_MAX - EMBER_SIZE_MIN)
		local ember = Instance.new("Frame")
		ember.Name = "RarityEmber_" .. tostring(i)
		ember.AnchorPoint = Vector2.new(0.5, 0.5)
		ember.Size = UDim2.fromOffset(size, size)
		ember.BackgroundColor3 = palette[(i - 1) % #palette + 1]
		ember.BackgroundTransparency = 1
		ember.BorderSizePixel = 0
		ember.Rotation = 45
		ember.ZIndex = layer.ZIndex
		ember.Parent = layer
		table.insert(embers, {
			Frame = ember,
			BaseX = 0.08 + ((i - 0.5) / total) * 0.84 + (math.random() - 0.5) * 0.05,
			SwayAmt = 0.012 + math.random() * 0.016,
			SwayFreq = 0.7 + math.random() * 0.9,
			SwayPhase = math.random() * math.pi * 2,
			Speed = 0.055 + math.random() * 0.05, -- one slow climb every 9-18 s
			Phase = (i - 1) / total + math.random() * 0.15,
			Spin = 45,
			SpinSpeed = 12 + math.random() * 16,
		})
	end

	local cleanup = attachTrackedEntry({
		Kind = "RarityEmbers",
		Target = layer,
		Speed = 0,
		Phase = 0,
		Embers = embers,
		Colors = palette,
		Host = container,
	}, layer)

	return function()
		cleanup()
		if layer.Parent then
			layer:Destroy()
		end
	end
end

function LivingUIMotion.PlayHorizontalScanline(container: Frame, glowColor: Color3?)
	if not container.Parent then
		return
	end
	local col = glowColor or Motion.Glow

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
		ColorSequenceKeypoint.new(0.5, Motion.White),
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
	local col = tintColor or Motion.Tint
	local existing = canvas:FindFirstChild("AmbientBokehLayer")
	if existing and existing:IsA("Frame") then
		for _, ch in ipairs(existing:GetChildren()) do
			if ch:IsA("Frame") then
				ch.BackgroundColor3 = col
				local core = ch:FindFirstChild("Core")
				if core and core:IsA("Frame") then
					core.BackgroundColor3 = col:Lerp(Motion.White, 0.35)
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
		Kind = "AmbientBokeh" :: "AmbientBokeh",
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

	local plumColor = Motion.Plum
	local blackColor = Motion.Black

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
