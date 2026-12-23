# Archetype Manual — Beams & Lasers

**Proven Benchmarks:** `#04` (Crimson Pierce), `#13 B9/B11/B13/B14` (Corkscrew Drill, Sonic Cannon, Orbital Sky-Fall, Twin-Ring Lance), `#15` (`Celestial` 4-Arm Cross), `#18A` (`Aurora` Elastic Dipole), `#25` (`Nebula Beam` Sweeping Trench Carver), `#36` (Orbital Satellite Laser), `#41` (`Deku Smash` Air Tunnel), `#50 S03/S08/S12/S18/S24` (Depth-Ring Beam, Stepped Pillar, Solar-Rune Flame Beam, 3-Node Y-Truss, `30:1` Vacuum Railgun), `#60H` (Razor Star-Hop Pillar), `#64 C14` (Scrolling Code Beam).

---

## 1. Core Engineering Signature

An amateur beam is a single neon cylinder that turns on and fades out. A **AAA Roblox anime beam** has **three coupled spatial zones** plus **perspective foreshortening cues**:

1. **Muzzle Zone (Newton's 3rd Law Recoil, `#25`, `#13 A4`):** Hot focal eye (`Z=+3, LTP=true`) + 2–3 counter-spinning halo collars + **`60°` backward recoil fan** (`-LookVector, VelocityParallel, Drag=4.5, Rate=90–140`) so the blast visibly pushes back on the caster.
2. **Shaft Zone (4-Layer Helical Coaxial Stack + Depth Ticks):**
   - `L1` Inner Core `Beam` (`FaceCamera=true, W0=2.4..3.2, B=12..14, LE=1, Wrap, TexSpd=4.5`).
   - `L2` 2× Mid Sheath `Beam`s (`W=5.5..7.0, B=6..7, TexSpd=±6.0`).
   - `L3` Outer Atmospheric Envelope (`W=10.5..13.5, B=3..4, Tr=0.35..0.65`) or UV-scrolling hollow cylinder `MeshPart`.
   - `L4` `2–3` Helical `Beam`s (`CurveSize0/1 = ±R * sin(ωt + 2πk/3)`) OR **alternating Neon / Matte-Black corkscrew coils (`#13 B9`)** OR **`10–15` coaxial depth-tick rings (`#50 S03`)** for razor 3D foreshortening.
3. **Impact Head Zone (2-Stage Evolution + Live Trench Carving, `#25`):**
   - `0–1.0s`: Star-cone impact flare (`Scale 1 -> 6×` in `0.65s`, `Tr 0.25 -> 1`).
   - `1.0s+`: `2–3` tilted parabolic orbital arcs (`R=16–24, tilt 45°–75°`) + distance-sampled ground trench berms (`Δd >= 2.8` studs).

---

## 2. Exact 6-Beat Timing Schedule

| Beat | Window | Mechanics |
| :--- | :--- | :--- |
| **0. Reticle / Aim** | `-300 .. -100ms` | Floor aim wedge (`FCam=false`) or mirror rune circle (`#25`, `#50 S03/S12`). |
| **1. Elastic Inhale / Gather** | `450 – 1,400ms` | Radial dipole `Beam`s swell `CurveSize 1× -> 2.1×` (`Sine InOut`, `#18A`) OR `25+` Bezier cloud-spined trails collapse inward (`#50 S24`). |
| **2. Compression Vacuum** | `167 – 750ms` | **Mandatory silent pinch:** `167ms` empty breath (`#41`), `0.55×` core shrink, or `30:1` silent `2.2`-stud pinpoint dot (`#50 S24`). |
| **3. Ignition Snap** | `0 .. +120ms` | `80–120ms` pilot link -> `Expo.Out` shaft snap (`CS -> 0, W × 1.8, B -> 14`) + optional `67–95ms` HDR Blackout or 1-Bit Manga impact frame. |
| **4. Sustained Sweep / Fire** | `400 – 3,500ms` | Continuous raycast aiming, helical coil phase rotation, live `Δd >= 2.8` berm stamping (suppressed mid-air!), `PointLight` bounce (`Range=40–60`). |
| **5. 5-Step Staggered Shutdown** | `+0 .. +3,500ms` | (1) Stop trench carving & hard-cut core flare (`0ms`) -> (2) Shrink beam width to `15%` (`160–400ms Quad.In`) -> (3) Kill recoil & helical coils (`+350ms`) -> (4) Echo rings / cooling rune (`+800ms`) -> (5) Nebula/soot smoke & sinking berms last (`+2.0–4.0s`). |

---

## 3. Production `--!strict` Luau Blueprint (`SweepingHelicalBeam`)

```luau
--!strict
-- Production AAA Sweeping Helical Beam + Newton Recoil + Depth Rings + Live Trench Carver
-- Synthesized from #13 B9, #18A, #25, #50 S03/S12/S24, #60H

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

export type BeamTheme = {
	CoreColor: Color3,
	MidColor: Color3,
	RimColor: Color3,
	BermColor: Color3,
	CoreWidth: number,
	BeamTexture: string,
	RingTexture: string,
	SparkTexture: string,
	SmokeTexture: string,
}

export type BeamHandle = {
	UpdateAim: (self: BeamHandle, originCF: CFrame, targetPos: Vector3) -> (),
	Stop: (self: BeamHandle) -> (),
}

local SweepingHelicalBeam = {}

local function createInvisibleAnchor(name: string, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.Parent = parent
	return p
end

local function stampTrenchBermPair(
	folder: Instance,
	hitPos: Vector3,
	tangent: Vector3,
	normal: Vector3,
	bermColor: Color3,
	seamColor: Color3
)
	local side = tangent:Cross(normal)
	if side.Magnitude < 0.01 then
		side = Vector3.xAxis
	else
		side = side.Unit
	end

	-- Flanking tilted Slate berms (LE=0 physical grounding)
	for _, sign in { -1, 1 } do
		local slab = Instance.new("Part")
		slab.Name = "VFX_TrenchBerm"
		slab.Material = Enum.Material.Slate
		slab.Color = bermColor
		slab.Anchored = true
		slab.CanCollide = false
		slab.CanQuery = false
		slab.Size = Vector3.new(2.2 + math.random() * 1.4, 1.8 + math.random() * 1.2, 3.2 + math.random() * 1.5)
		local finalPos = hitPos + side * (sign * 3.4) + normal * 0.35
		local look = CFrame.lookAt(finalPos, finalPos + tangent, normal) * CFrame.Angles(0, 0, math.rad(-sign * 38))
		slab.CFrame = look * CFrame.new(0, -1.8, 0)
		slab.Parent = folder

		TweenService:Create(
			slab,
			TweenInfo.new(0.08, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ CFrame = look }
		):Play()

		task.delay(3.6, function()
			if not slab.Parent then
				return
			end
			TweenService:Create(
				slab,
				TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ CFrame = look * CFrame.new(0, -2.4, 0), Transparency = 1 }
			):Play()
			Debris:AddItem(slab, 0.5)
		end)
	end

	-- Molten / plasma floor gouge glow patch
	local seam = Instance.new("Part")
	seam.Name = "VFX_TrenchSeam"
	seam.Material = Enum.Material.Neon
	seam.Color = seamColor
	seam.Anchored = true
	seam.CanCollide = false
	seam.CanQuery = false
	seam.Size = Vector3.new(2.6, 0.12, 3.4)
	seam.CFrame = CFrame.lookAt(hitPos + normal * 0.08, hitPos + normal * 0.08 + tangent, normal)
	seam.Parent = folder

	task.delay(1.8, function()
		if not seam.Parent then
			return
		end
		TweenService:Create(
			seam,
			TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Transparency = 1, Size = Vector3.new(0.4, 0.08, 3.4) }
		):Play()
		Debris:AddItem(seam, 1.2)
	end)
end

-- Spawns coaxial depth-tick rings along the beam path (#50 S03 foreshortening boost)
local function spawnPerspectiveDepthRings(
	folder: Instance,
	originPos: Vector3,
	endPos: Vector3,
	theme: BeamTheme,
	ringCount: number
)
	local dist = (endPos - originPos).Magnitude
	if dist < 4 then
		return
	end
	local lookCF = CFrame.lookAt(originPos, endPos)
	for i = 1, ringCount do
		local alpha = i / (ringCount + 1)
		task.delay(alpha * 0.16, function()
			if not folder.Parent then
				return
			end
			local ringPart = createInvisibleAnchor("VFX_DepthRing", folder)
			ringPart.CFrame = lookCF * CFrame.new(0, 0, -dist * alpha)

			local pe = Instance.new("ParticleEmitter")
			pe.Texture = theme.RingTexture
			pe.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			pe.EmissionDirection = Enum.NormalId.Front
			pe.LockedToPart = true
			pe.Speed = NumberRange.new(0.01)
			pe.Rate = 0
			pe.Lifetime = NumberRange.new(0.42)
			pe.LightEmission = 1
			pe.LightInfluence = 0
			pe.Brightness = 6
			pe.Color = ColorSequence.new(theme.CoreColor, theme.MidColor)
			local peak = theme.CoreWidth * (1.8 + 1.4 * alpha)
			pe.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, theme.CoreWidth * 0.4),
				NumberSequenceKeypoint.new(0.35, peak),
				NumberSequenceKeypoint.new(1, peak * 1.15),
			})
			pe.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.08),
				NumberSequenceKeypoint.new(1, 1),
			})
			pe.Parent = ringPart
			pe:Emit(1)
			Debris:AddItem(ringPart, 0.55)
		end)
	end
end

function SweepingHelicalBeam.Start(
	originCF: CFrame,
	initialTarget: Vector3,
	theme: BeamTheme,
	rayParams: RaycastParams?
): BeamHandle
	local root = Instance.new("Folder")
	root.Name = "VFX_SweepingHelicalBeam"
	root.Parent = workspace

	local muzzlePart = createInvisibleAnchor("Muzzle", root)
	local impactPart = createInvisibleAnchor("Impact", root)
	muzzlePart.CFrame = originCF
	impactPart.CFrame = CFrame.new(initialTarget)

	local att0 = Instance.new("Attachment")
	att0.Parent = muzzlePart
	local att1 = Instance.new("Attachment")
	att1.Parent = impactPart

	-- L1 Core + L2 Sheath + L3 Outer Envelope Beams
	local function makeBeam(name: string, w0: number, w1: number, col: ColorSequence, bri: number, le: number, tspd: number, tr: number): Beam
		local b = Instance.new("Beam")
		b.Name = name
		b.Attachment0 = att0
		b.Attachment1 = att1
		b.FaceCamera = true
		b.Texture = theme.BeamTexture
		b.TextureMode = Enum.TextureMode.Wrap
		b.TextureLength = 8
		b.TextureSpeed = tspd
		b.Width0 = 0.08
		b.Width1 = 0.08
		b.Color = col
		b.Brightness = bri
		b.LightEmission = le
		b.LightInfluence = 0
		b.Transparency = NumberSequence.new(tr)
		b.Segments = 20
		b.Parent = root

		TweenService:Create(
			b,
			TweenInfo.new(0.11, Enum.EasingStyle.Expo, Enum.EasingDirection.Out),
			{ Width0 = w0, Width1 = w1 }
		):Play()
		return b
	end

	local coreBeam = makeBeam("Core", theme.CoreWidth, theme.CoreWidth * 1.15, ColorSequence.new(theme.CoreColor), 14, 1, 4.5, 0)
	local sheathBeam = makeBeam("Sheath", theme.CoreWidth * 2.1, theme.CoreWidth * 2.4, ColorSequence.new(theme.MidColor), 7, 1, -6.0, 0.18)
	local outerBeam = makeBeam("Outer", theme.CoreWidth * 3.8, theme.CoreWidth * 4.4, ColorSequence.new(theme.RimColor), 3.5, 0.85, 3.2, 0.48)

	-- L4: 3 Helical Orbiting Beams
	local helices: { Beam } = {}
	for k = 1, 3 do
		local h = makeBeam("Helix_" .. tostring(k), theme.CoreWidth * 0.55, theme.CoreWidth * 0.35, ColorSequence.new(theme.CoreColor, theme.MidColor), 9, 1, 5.5, 0.1)
		table.insert(helices, h)
	end

	-- Muzzle Newton's 3rd Law Backward Recoil Fan (-LookVector = Back)
	local recoilSparks = Instance.new("ParticleEmitter")
	recoilSparks.Name = "MuzzleRecoil"
	recoilSparks.Texture = theme.SparkTexture
	recoilSparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	recoilSparks.EmissionDirection = Enum.NormalId.Back
	recoilSparks.SpreadAngle = Vector2.new(32, 32)
	recoilSparks.Speed = NumberRange.new(45, 95)
	recoilSparks.Drag = 4.5
	recoilSparks.Lifetime = NumberRange.new(0.22, 0.42)
	recoilSparks.Rate = 110
	recoilSparks.Squash = NumberSequence.new(-2.4)
	recoilSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(1, 0),
	})
	recoilSparks.Color = ColorSequence.new(theme.CoreColor, theme.MidColor)
	recoilSparks.LightEmission = 1
	recoilSparks.LightInfluence = 0
	recoilSparks.Brightness = 8
	recoilSparks.Parent = muzzlePart

	-- Impact Nebula / Soot Smoke + PointLight
	local impactSmoke = Instance.new("ParticleEmitter")
	impactSmoke.Name = "ImpactSmoke"
	impactSmoke.Texture = theme.SmokeTexture
	impactSmoke.Speed = NumberRange.new(4, 14)
	impactSmoke.SpreadAngle = Vector2.new(85, 85)
	impactSmoke.Drag = 3.5
	impactSmoke.Acceleration = Vector3.new(0, 6, 0)
	impactSmoke.Lifetime = NumberRange.new(1.2, 2.2)
	impactSmoke.Rate = 32
	impactSmoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.5),
		NumberSequenceKeypoint.new(1, 9.5),
	})
	impactSmoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	impactSmoke.Color = ColorSequence.new(theme.RimColor, theme.BermColor)
	impactSmoke.LightEmission = 0.25
	impactSmoke.LightInfluence = 0.2
	impactSmoke.ZOffset = -1
	impactSmoke.Parent = impactPart

	local impactLight = Instance.new("PointLight")
	impactLight.Color = theme.MidColor
	impactLight.Range = 46
	impactLight.Brightness = 6
	impactLight.Parent = impactPart

	spawnPerspectiveDepthRings(root, originCF.Position, initialTarget, theme, 9)

	local active = true
	local lastHitPos: Vector3? = nil
	local startTime = os.clock()
	local currentOrigin = originCF
	local currentTarget = initialTarget

	local conn = RunService.RenderStepped:Connect(function()
		if not active then
			return
		end
		local t = os.clock() - startTime
		local aimDir = currentTarget - currentOrigin.Position
		local maxDist = math.max(aimDir.Magnitude, 1)
		local unitDir = aimDir.Unit

		local endPos = currentTarget
		local hitNormal = Vector3.yAxis
		local grounded = false

		local result = workspace:Raycast(currentOrigin.Position, unitDir * maxDist, rayParams)
		if result then
			endPos = result.Position
			hitNormal = result.Normal
			grounded = true
		end

		muzzlePart.CFrame = CFrame.lookAt(currentOrigin.Position, endPos)
		impactPart.CFrame = CFrame.new(endPos)

		-- Animate 3-phase helical curves
		local helixAmp = theme.CoreWidth * 2.4
		for k, h in helices do
			local phase = t * 9 + (k - 1) * (2 * math.pi / 3)
			h.CurveSize0 = math.sin(phase) * helixAmp
			h.CurveSize1 = -math.cos(phase) * helixAmp
		end

		-- Distance-sampled trench carving (suppressed mid-air!)
		if grounded then
			if lastHitPos == nil then
				lastHitPos = endPos
			else
				local delta = endPos - lastHitPos
				if delta.Magnitude >= 2.8 then
					stampTrenchBermPair(root, endPos, delta.Unit, hitNormal, theme.BermColor, theme.MidColor)
					lastHitPos = endPos
				end
			end
		else
			lastHitPos = nil
		end
	end)

	local handle: BeamHandle = {
		UpdateAim = function(_, newOrigin: CFrame, newTarget: Vector3)
			currentOrigin = newOrigin
			currentTarget = newTarget
		end,
		Stop = function(_)
			if not active then
				return
			end
			active = false
			conn:Disconnect()

			-- 5-Step Staggered Shutdown (#25, #50 S12)
			recoilSparks.Enabled = false
			local shrinkInfo = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			for _, b in { coreBeam, sheathBeam, outerBeam } do
				TweenService:Create(b, shrinkInfo, { Width0 = 0, Width1 = 0 }):Play()
			end
			for _, h in helices do
				TweenService:Create(h, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Width0 = 0, Width1 = 0 }):Play()
			end
			TweenService:Create(impactLight, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()

			task.delay(0.35, function()
				impactSmoke.Enabled = false
			end)
			Debris:AddItem(root, 4.4)
		end,
	}

	return handle
end

return SweepingHelicalBeam
```

---

## 4. How to Mutate & Hybridize for Unseen Effects

- **Mutation 1 — Alternating Neon/Black Corkscrew Drill (`#13 B9`):** Replace the 3 smooth helical `Beam`s with `6` alternating `SmoothPlastic RGB(4,8,6)` / `Neon` tilted rings spaced `dist = 4 + (i-1)*5.2`, `roll = i * 45°`, expanding `+14` studs and `+210°` roll on fire. Prevents Bloom merger and reads like a piercing plasma railgun.
- **Mutation 2 — `30:1` Vacuum Railgun (`#50 S24`):** Prepend `28` Bezier cloud-spined trails converging from `80` studs into a `2.2`-stud silent dot held for `600ms`, then fire a razor `CoreWidth = 0.6` beam surrounded by `2` open Mach-cone domes and a cumulus cloud sleeve (`LE = 0.30`) for bright daylight readability.
- **Mutation 3 — Stepped `15fps` Sky Pillar / Orbital Code Laser (`#50 S08`, `#64 C14`):** Rotate the beam vertically (`Y = +140 -> ground`), wrap it in a tapered hollow frustum scrolling monospace `SurfaceGui` / `Texture` (`OffsetStudsU += 4.5*dt`), collapse the beam in `160ms` while keeping the hollow code cylinder alive for `+2.4s`, then burst into `140` slow bokeh particles.
- **Hybrid Recipe (Beam × Portal × Ground Crater):** Pair with [Projectiles, Portals & Barrages](./projectiles_portals_and_barrages.md) (`5` sky portals converging via depth-tick beams) + [Ground Shockwaves, Craters & Debris](./ground_shockwaves_craters_debris.md) (mid-flash concealed crater on touchdown).
