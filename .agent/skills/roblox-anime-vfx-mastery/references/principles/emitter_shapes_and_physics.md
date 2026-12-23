# Roblox ParticleEmitter Shapes & Engine Physics

Complete engine-level manual synthesized from live Studio verification in **Video `#73` (Parts A & B)** plus empirical physics tuning across `Videos #01–#72`. Mastering native `EmitterShape`, `Orientation`, `Squash`, `Drag`, `ZOffset`, `GlobalWind`, and flipbook looping replaces 60%+ of custom Blender meshes with zero-overhead procedural Roblox primitives.

---

## 1. Unified 4-Shape Engine Kernel (`Video #73` Live Proof)

All four `Enum.ParticleEmitterShape` modes were verified in Roblox Studio using a `25×25×25` calibration cube (`Speed = 0, Rate = 100, Lifetime = 5, LockedToPart = true` -> `N_ss = 500` probes, `EmissionDirection = Top`, crisp 4-pt star `rbxassetid://12588490862`, `LE = 0, LI = 0, Brightness = 10`).

| `Shape` | `ShapeStyle = Surface` | `ShapeStyle = Volume` | `ShapePartial p ∈ [0, 1]` Math (`Dir = Top`, half-extents `Rx, Ry, Rz`) | Anisotropic Flat `Part.Size.Y ≈ 0.135` |
| :--- | :--- | :--- | :--- | :--- |
| **`Box`** | **Single flat rectangle on `EmissionDirection` face ONLY** (`y = +Ry`; 5 other faces empty!). | Full 3D rectangular prism `[-Rx,Rx] × [-Ry,Ry] × [-Rz,Rz]`. | *(Hidden / N/A)* | Flat rectangular ground carpet (`#39` bubble box, `#60A` rain). |
| **`Cylinder`** | **Open hollow lateral tube** (zero top/bottom caps; Fresnel limb brightening at grazing angles). | Solid tapered cylinder, frustum, or cone. | **Opposite-end axial taper:** `u = (y + Ry) / (2Ry)`, **`r(u) = R * (p + (1 - p) * u)`**. `p=1` = tube, `p=0.5` = frustum, `p=0` = inverted cone w/ apex singularity at `y = -Ry`. | Flared crater bowl (`P=0`) -> flat starburst disc at `Size = (0.001, 25, 25)` rotated `-90°`. |
| **`Disc`** | **0-thickness 2D circular disc / donut** pinned to `+Ry` (`Dir` face). | **3D extruded solid cylinder / thick pipe** spanning `y ∈ [-Ry, +Ry]`. | **Concentric inner hole:** **`r_in = (1 - p) * R`**, emitting across `[r_in, R]`. `p=1` = solid fill, `p=0` = outer perimeter ring. | **`Disc + Volume + P = 0` at `Size = (2R, 0.135, 2R)`** -> **razor-sharp continuous 2D glowing ground ring** (`6.37` particles/stud!). |
| **`Sphere`** | **Hollow ellipsoid shell** (`Fresnel rim-bright`: `I(ρ) ∝ 1 / sqrt(1 - (ρ/R)²)`). | **Solid 3D ellipsoid** (`Chord core-bright`: `I(ρ) ∝ 2 * sqrt(R² - ρ²)`). | **Polar cap from `Dir` pole:** **`θ_max = π * p`**. `p=1` = full sphere, **`p=0.5` = ground-flush upper hemisphere (`0%` underground waste!)**, `p=0` = single North Pole point `(0, +Ry, 0)` (NOT center!). | **True anisotropic oblate ellipsoid `(x/Rx)² + (y/Ry)² + (z/Rz)² <= 1`** (saucer dome / galaxy disc — does NOT clamp to `min(X,Y,Z)`!). |

### Five Critical Engine Laws Proven in `#73`
1. **Linear Washout Law (`τ_flush = Lifetime`):** Switching `Shape`, `ShapeStyle`, or `ShapePartial` at runtime flushes old particles linearly over `Lifetime`: `N_old(t) = N_ss * max(0, 1 - dt / L)`. Flipping `Disc + Volume` from `P = 1 -> 0` creates a natural **hollowing-pillar transition beat** over `Lifetime` without extra emitters!
2. **Surface -> Volume Rate Compensation:** Switching `Surface` to `Volume` dilutes visual surface density `2–25×`. Compensate `Rate` automatically using:
   `compensatedRate = baseRate * math.clamp(partHeight / (3 * avgParticleSize), 1.5, 4.0)`
3. **Dual-Layer Orb on ONE `Part` (`#73B`):** Pair **`Sphere + Volume`** (bright core-weighted, short `Lifetime`, `B = 12`) + **`Sphere + Surface`** (Fresnel rim-weighted, longer `Lifetime`, `B = 9`) inside one `Part` for instant volumetric energy orbs (Hollow Purple, Spirit Bomb, Plasma Sphere) with zero meshes.
4. **Alpha-Blended Singularity Compression (`#73B`):** Collapsing `Sphere + Surface` from `P = 1 -> 0` under **`LE = 0, LI = 0, Brightness = 10`** packs 500 stars onto 1 point with **zero additive flashbang** (`Core = 0.01–0.19%`), then snapping `P = 1` + `:Emit()` unleashes a clean detonation.
5. **ShapeInOut Directionality:**
   - `Outward`: Explosion radial shells, cylinder flare bursts (`#13 A2`, `#34`).
   - `Inward`: Black-hole suction (`Sphere + Surface + Inward`, `#44`, `#50 S19`), charge implosions.
   - `InAndOut`: Bidirectional energy fields, ground disc ripples (`#72`), volumetric meadow fog (`#13 B4`).

---

## 2. `Orientation` Modes & `Squash` Axis Law

| `Enum.ParticleOrientation` | Visual Behavior | Canonical VFX Uses |
| :--- | :--- | :--- |
| **`FacingCamera`** | Always faces camera on all axes. | 4-pt stars (`RotSpeed = 0` for architectural divine stars `#15`), bokeh, explosion cores, smoke puffs, horror words (`#50 S15`). |
| **`FacingCameraWorldUp`** | Rotates around world `+Y` only; stays vertically upright. | **Mandatory** for flat-bottomed cel ground domes (`#13 A7`), camera-edge fire borders (`#13 B8`), upright magma/water geysers (`#13 B6`), vertical beam columns (`#50 S11`). |
| **`VelocityParallel`** | Aligns particle local axis parallel to its 3D velocity vector (requires `Speed > 0.01`). | Speed-needles, sparks, bursts, arrow volleys, wind-shear darts (`#06`, `#15`, `#71`, `#72`). |
| **`VelocityPerpendicular`** | Faces perpendicular to motion vector (emit from `Top` with `Speed = 0.01–0.05` for flat ground planes!). | Floor shockwave rings, spinning floor runes/mandalas, Mach-cone velocity hoops, spoked crater wheels (`#12`, `#13 A1`, `#17`, `#20`, `#72`). |

### Exact `Squash` Sign Semantics (Prevent Pancake Bugs!)
- **`Squash < 0`:** Stretches particle **horizontally (local X)** and narrows **vertically (local Y)**.
- **`Squash > 0`:** Stretches particle **vertically (local Y)** and narrows **horizontally (local X)**.
- **FacingCamera `+` Cross-Flare (Zero-Asset, `#13 B10`, `#15`):** Place two emitters with one round glow sprite — Emitter A at `Squash = -2.8..-3.5` (wide horizontal anamorphic bar) and Emitter B at `Squash = +2.8..+3.5` (tall vertical needle).
- **Perpendicular Slash Closure (`#70` Raiden Eye):** Keyframe `Squash` over lifetime `0 -> 0 (t=0.76) -> +2.2 (t=0.92) -> +2.8 (t=1.0)` on an eye/crest to crush it into a razor closing dimensional slit instead of passively fading!
- **VelocityParallel Streak Alignment (`#06`, `#13`, `#71`):** Always verify needle texture orientation against `VelocityParallel`! For a symmetric circle or horizontal-painted streak at `Rotation = 0°`, **negative `Squash` (`-1.8..-3.8`)** stretches along velocity into a needle while positive `Squash` flattens it into a pancake. If your texture is painted tall vertically (or rotated `90°`), flip the sign accordingly (`+1.5..+3.5`).

---

## 3. Physics Tuning: `Drag`, `Acceleration`, `RotSpeed`, `ZOffset`, `LockedToPart`

| Property | Low Range | Medium Range | High / Extreme Range |
| :--- | :--- | :--- | :--- |
| **`Drag`** | `0 – 1.5`: Free ballistic travel, arrows (`#72`), wide nebula drift (`#39`). | `2.5 – 4.5`: Standard anime smoke, ink curls, snowflakes, spark deceleration (`#03`, `#62`). | **`5.0 – 8.0` (Anime "Air-Brake" Crunch!):** Compresses Fire Fist punches (`#11`), halts constellation orbs mid-air (`#49`), freezes dash bokeh (`#05`, `#21`), turns hit-sparks snappy (`#71`). |
| **`Acceleration`** | `(0, 0, 0)`: Weightless space/magic. | `(0, +3..+12, 0)`: Rising embers, heat plumes, buoyant fireflies (`#11`, `#28`, `#62`). | `(0, -18..-85, 0)`: Falling snow/droplets (`-14..-28`), heavy gravity basalt rocks (`-45..-85`, `#11`, `#20`, `#21`). |
| **`RotSpeed`** | `0`: **Lock `0` on divine 4-pt stars (`#13 B10`, `#15`)** and upright diamonds so they feel architectural. | `±25 – ±120°/s`: Slow galaxy discs, floor mandalas (`+55` outer vs `-22` inner), smoke billow (`#60F`). | `±180 – ±420°/s`: Shards, ink chips (`#71`), fast vortex rings, tornadoes (`#17`, `#27`). |
| **`ZOffset`** | `-3.5 .. -1.5`: **Silhouette Body Auras (`-1.75`, `#28`)**, void halos (`-3.5`, `#44`), soot beds (`-1.5`, `#06`), ink backing (`core - 1.5`). | `-0.25 .. +0.25`: Dark-cavity iris mask (`-0.15`, `#70`), concentric portal layers (`-1 / 0 / +1`, `#46`). | **`+0.5 .. +3.0`:** Foreground `LE=0` black eclipse core (`+0.5..+1.0`, `#26`, `#60E`), anti-whiteout shards (`+1.2`, `#15`), focal eye glint (`+1.5`, `#28`), starburst core (`+2..+5`, `#27`). |
| **`LockedToPart`** | `false` (World-space trails/wakes): Smoke wakes, falling snowflakes, projectile contrails, Mach-cone tunnels (`#17`, `#56`, `#65`). | — | `true` (Rig/Origin-pinned): Body auras (`#28`), portal rings (`#46`), weapon charge cores, camera-frustum borders (`#13 B8`), hit-spark burst core (`#71`). |

### `GlobalWind` Environmental Coupling (`#15` Storm Burst)
Set **`WindAffectsDrag = true`** with `Drag = 1.8–3.2` on `VelocityParallel` needles (`Sq = -2.8`), `LE = 0` shards (`Z = +1.2`), and mist while driving `workspace.GlobalWind` (`35–85 studs/s`) + `Terrain.Decoration = true`. Particles automatically bend and streamline with live grass and arena weather with zero Lua per-particle math!

---

## 4. Flipbook Mastery & Zero-Blink Looping (`#46`, `#55`, `#60C`)

| Property | Burst / One-Shot (`Fire, Smoke, Lightning, Slash`) | Continuous Portal / Aura Loop (`#46` Zero-Blink Fix!) |
| :--- | :--- | :--- |
| **`FlipbookLayout`** | `Grid4x4` (16f) or `Grid8x8` (64f) (`Grid2x2` for butterflies `#50 S03`). | `Grid4x4` (16f @ `18–30fps`). |
| **`FlipbookMode`** | `OneShot` (erosion completes cleanly at `t = 1` with zero linear opacity ghost!). | **`Loop`** |
| **`FlipbookFramerate`** | Matches `16 / Lifetime` (`18–36fps`, or exact **`15fps`** for stepped energy pillars `#50 S08`). | `18–24fps` (outer corona `18fps`, inner fire ring `22fps` for non-harmonic shimmer). |
| **`FlipbookStartRandom`** | `false` for ordered curl-erosion fire (`#60C`); `true` for varied smoke/static horror words (`#50 S15`). | `false` |
| **Emission Setup** | `Rate = 0`, call `emitter:Emit(count)` (plus `Rotation = NumberRange.new(0, 360)` so 1 sheet looks unique every cast `#55`!). | **NEVER `Rate = 1, Life = 1` (causes 1f blink!).** Set **`Rate = 0, Lifetime = NumberRange.new(99999), Speed = 0, LockedToPart = true`**, call **`emitter:Emit(1)`** once, and clean up via `emitter:Clear()`. |

---

## 5. Production `--!strict` EmitterShape & Physics Primitives

```luau
--!strict
-- Engine-Proven EmitterShape Primitives & Zero-Blink Flipbook Utilities (#46, #73A/B)

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ShapePrimitives = {}

-- Rate compensation when switching Surface -> Volume (#73A)
function ShapePrimitives.ComputeCompensatedRate(
	baseRate: number,
	style: Enum.ParticleEmitterShapeStyle,
	partHeight: number,
	avgParticleSize: number
): number
	if style == Enum.ParticleEmitterShapeStyle.Surface then
		return baseRate
	end
	local factor = math.clamp(partHeight / math.max(3 * avgParticleSize, 0.5), 1.5, 4.0)
	return math.round(baseRate * factor)
end

-- #73B: Razor-sharp 2D glowing ground ring using Disc + Volume + ShapePartial = 0 + ultra-flat Size.Y = 0.135
function ShapePrimitives.CreateRazorGroundRing(
	parent: Instance,
	groundPosition: Vector3,
	radius: number,
	textureId: string,
	color: Color3,
	rate: number?
): (Part, ParticleEmitter)
	local host = Instance.new("Part")
	host.Name = "VFX_RazorGroundRing"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.Transparency = 1
	host.Size = Vector3.new(radius * 2, 0.135, radius * 2)
	host.CFrame = CFrame.new(groundPosition + Vector3.new(0, 0.069, 0))
	host.Parent = parent

	local pe = Instance.new("ParticleEmitter")
	pe.Texture = textureId
	pe.Shape = Enum.ParticleEmitterShape.Disc
	pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	pe.ShapePartial = 0
	pe.EmissionDirection = Enum.NormalId.Top
	pe.LockedToPart = true
	pe.Speed = NumberRange.new(0)
	pe.Lifetime = NumberRange.new(0.6, 0.9)
	pe.Rate = rate or 220
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(0.4, 1.0),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 0
	pe.LightInfluence = 0
	pe.Brightness = 10 -- Unlit-HDR alpha glow: zero additive whiteout
	pe.Parent = host

	return host, pe
end

-- #73B: Zero-waste ground hemisphere dome (Sphere + Surface + ShapePartial = 0.5, Dir = Top)
function ShapePrimitives.CreateGroundHemisphereDome(
	parent: Instance,
	groundPosition: Vector3,
	radiusXZ: number,
	heightY: number,
	textureId: string,
	color: Color3
): (Part, ParticleEmitter)
	local host = Instance.new("Part")
	host.Name = "VFX_GroundHemisphere"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.Transparency = 1
	host.Size = Vector3.new(radiusXZ * 2, heightY * 2, radiusXZ * 2)
	host.CFrame = CFrame.new(groundPosition) -- Upper half sits cleanly on ground; lower half unemitted!
	host.Parent = parent

	local pe = Instance.new("ParticleEmitter")
	pe.Texture = textureId
	pe.Shape = Enum.ParticleEmitterShape.Sphere
	pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	pe.ShapePartial = 0.5
	pe.EmissionDirection = Enum.NormalId.Top
	pe.LockedToPart = true
	pe.Speed = NumberRange.new(0)
	pe.Rate = 180
	pe.Lifetime = NumberRange.new(0.8, 1.2)
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 0
	pe.LightInfluence = 0
	pe.Brightness = 9
	pe.Parent = host

	return host, pe
end

-- #73B: Dual-Emitter Volumetric Energy Orb on 1 Part (Volume core + Surface Fresnel shell)
function ShapePrimitives.CreateDualLayerOrb(
	parent: Instance,
	position: Vector3,
	diameter: number,
	textureId: string,
	coreColor: Color3,
	rimColor: Color3
): (Part, ParticleEmitter, ParticleEmitter)
	local host = Instance.new("Part")
	host.Name = "VFX_DualLayerOrb"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.Transparency = 1
	host.Size = Vector3.new(diameter, diameter, diameter)
	host.CFrame = CFrame.new(position)
	host.Parent = parent

	local volCore = Instance.new("ParticleEmitter")
	volCore.Name = "VolumeCore"
	volCore.Texture = textureId
	volCore.Shape = Enum.ParticleEmitterShape.Sphere
	volCore.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	volCore.ShapePartial = 1
	volCore.LockedToPart = true
	volCore.Speed = NumberRange.new(0)
	volCore.Rate = 140
	volCore.Lifetime = NumberRange.new(0.45, 0.65)
	volCore.Color = ColorSequence.new(coreColor)
	volCore.LightEmission = 0
	volCore.LightInfluence = 0
	volCore.Brightness = 12
	volCore.Parent = host

	local surfRim = Instance.new("ParticleEmitter")
	surfRim.Name = "SurfaceFresnelShell"
	surfRim.Texture = textureId
	surfRim.Shape = Enum.ParticleEmitterShape.Sphere
	surfRim.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	surfRim.ShapePartial = 1
	surfRim.LockedToPart = true
	surfRim.Speed = NumberRange.new(0)
	surfRim.Rate = 180
	surfRim.Lifetime = NumberRange.new(0.9, 1.3)
	surfRim.Color = ColorSequence.new(rimColor)
	surfRim.LightEmission = 0
	surfRim.LightInfluence = 0
	surfRim.Brightness = 9
	surfRim.Parent = host

	return host, volCore, surfRim
end

-- #73B: Smoothly morphs ShapePartial (e.g., Sphere 1 -> 0 singularity collapse, or Disc 1 -> 0 hollowing beat)
function ShapePrimitives.TweenShapePartial(
	emitter: ParticleEmitter,
	fromVal: number,
	toVal: number,
	duration: number,
	onComplete: (() -> ())?
): RBXScriptConnection
	local startTime = os.clock()
	emitter.ShapePartial = fromVal
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local alpha = math.clamp((os.clock() - startTime) / duration, 0, 1)
		local eased = 1 - (1 - alpha) ^ 3 -- Cubic Out
		emitter.ShapePartial = fromVal + (toVal - fromVal) * eased
		if alpha >= 1 then
			conn:Disconnect()
			if onComplete then
				onComplete()
			end
		end
	end)
	return conn
end

-- #73B: Live Anisotropic Part.Size Squash-and-Stretch Slam (Quint Out)
function ShapePrimitives.SlamSquashPart(
	host: Part,
	groundY: number,
	targetDiameterXZ: number,
	targetHeightY: number,
	duration: number
): Tween
	local tween = TweenService:Create(
		host,
		TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(targetDiameterXZ, targetHeightY, targetDiameterXZ),
			Position = Vector3.new(host.Position.X, groundY + targetHeightY * 0.5, host.Position.Z),
		}
	)
	tween:Play()
	return tween
end

-- #46: Zero-Blink Continuous Flipbook Portal/Aura Emitter (Rate=0, Life=99999, Loop, Emit(1))
function ShapePrimitives.SpawnZeroBlinkLoopFlipbook(
	parent: Instance,
	textureId: string,
	layout: Enum.ParticleFlipbookLayout,
	fps: number,
	size: number,
	zOffset: number,
	color: ColorSequence,
	lightEmission: number,
	brightness: number
): ParticleEmitter
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = textureId
	pe.FlipbookLayout = layout
	pe.FlipbookMode = Enum.ParticleFlipbookMode.Loop
	pe.FlipbookFramerate = NumberRange.new(fps)
	pe.LockedToPart = true
	pe.Speed = NumberRange.new(0)
	pe.Rate = 0
	pe.Lifetime = NumberRange.new(99999)
	pe.Size = NumberSequence.new(size)
	pe.ZOffset = zOffset
	pe.Color = color
	pe.LightEmission = lightEmission
	pe.LightInfluence = 0
	pe.Brightness = brightness
	pe.Parent = parent
	pe:Emit(1)
	return pe
end

return ShapePrimitives
```
