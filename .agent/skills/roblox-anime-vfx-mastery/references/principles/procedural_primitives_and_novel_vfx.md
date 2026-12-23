# Procedural Primitives, Novel VFX Synthesis & Master Asset Checklist

This manual empowers an AI agent to **invent brand-new, never-before-seen Roblox VFX from scratch (Tier C)** — even inside a blank baseplate with **zero custom Blender meshes and zero bespoke flipbooks** — and provides the exact prioritized asset checklist distilled across all 70 analyzed videos (`#01–#73`).

---

## 1. Zero-Asset Procedural Primitives Library

Every technique below works with Roblox's built-in instances (`Part`, `SpecialMesh`, `Beam`, `Trail`, `ParticleEmitter`, `SurfaceGui`, `Highlight`) and at most 1–2 universal alpha cards (soft circle glow, crisp 4-pt star `rbxassetid://12588490862`, or blank white `Beam`/`Trail`):

| # | Procedural Technique | Exact Construction | Visual Result & Proven Source |
| :--- | :--- | :--- | :--- |
| **1** | **Zero-Asset Orthogonal `+` Starburst Flare** | 2 `ParticleEmitter`s on 1 `Attachment` using a single soft circle dot (`LE=1, B=12..15, LTP=true, Life=0.11..0.16s, Em(1)`): Emitter A `Squash = -2.8..-3.5`, Emitter B `Squash = +2.8..+3.5` (or tilted `Rot = 30° / 120°` `#22B`). | Razor anime cross-glint (`#13 B10`, `#15`, `#22B`). |
| **2** | **Zero-Shader RGB-Offset Chromatic Ring** | 3 synced `LE=1, B=2.2, LTP=true` ring emitters (`Tr: 1 -> 0.72 @ 0.25 -> 1`): **Red `(255,32,48)` @ `0.95×`**, **Green `(32,255,96)` @ `1.00×`**, **Blue `(32,96,255)` @ `1.05×`**. | Instant chromatic-aberration time-stop / parry ripple without custom shaders (`#18B/C`). |
| **3** | **Exact Bézier `(4/3)R` Half-Circle Ring Cage** | `Att0 = (-R,0,0)`, `Att1 = (+R,0,0)`, `Orientation = (0,0,90)`, `c = (4/3) * R`. Spawn 2 `Beam`s (`sign ∈ {+1, -1}`): `CurveSize0 = sign*c`, `CurveSize1 = -sign*c`, `TextureMode = Wrap`, `Segments = 20`. | Smooth scrolling circular chain, rune band, or halo from 2 `Beam`s (`#19`). |
| **4** | **Shaderless Gargantua Relativistic Black Hole** | 1 matte `#000008` `Ball` + 1 world-horizontal XZ accretion disk (`FaceCamera=false`) intersected by 1 `FacingCamera` double photon ring (`r=1.00` + `r=0.58` + `#000243` gap, `Z=+0.6`) + `Sphere/Surface/Inward` fast needles & slow orbs. | Accurate Interstellar lensing from `0°` eye-level to `60°+` overhead (`#44`). |
| **5** | **Parametric `CFrame + Trail` Spiral Morphing** | 1–6 tiny `Neon` `Ball`s (`Size=0.4`) + `Trail(MinLength=0.05, WidthScale 1->0.72->0.22->0)` driven in `RenderStepped`: Lissajous (`sin θ, sin 2θ`), Conical Helix, Inverted Tornado, or Geodesic Cage. Lock **`N_coils = (ω * Lifetime) / (2π) ≈ 3.0`**. | Zero-mesh tornadoes, drills, ribbons, and cosmic cages (`#67`, `#68`). |
| **6** | **Universal Horizontal-Envelope Bar Array** | `20–28` vertical `Beam`s spaced across width `W`, half-height `H/2 * sin(πu)^p * (1 ± jitter)`. `Jitter=0.35, p=1.2` -> **Audio Equalizer Wave** (`#60G`); `Jitter=0.08, p=2.2` -> **Optical Diffraction Comb** (`#60H`). | Sci-fi soundwaves, cyber frequency shields, optical starbursts. |
| **7** | **Camera-Frustum 3D Bloom Border & Glass Shatter** | Parent invisible `Part`s / jagged shards to `workspace.CurrentCamera` at `zDepth = 4.5..5.2`, computing `halfH = math.tan(math.rad(cam.FieldOfView * 0.5)) * zDepth`, `halfW = halfH * (vp.X / vp.Y)`. Keep center `52%` clear! | Real `BloomEffect` screen borders behind `CoreGui` (`#13 B8`) and `Neon -> Glass` lens-shatter (`#13 B3b`). |
| **8** | **Zero-Skybox White-Domain Sphere & Inverted Backdrop** | `Part` with `SpecialMesh(MeshType = Sphere, Scale = Vector3.new(-1, 1, 1))` scaled `1 -> 240..800` (`Neon` `#FFF` or `#000`, `CastShadow = false`). | Multiplayer-safe local domain swallow (`#54`) or `4f/4f/17f` impact backdrop (`#66`) without touching `Lighting.Sky`! |
| **9** | **Beaded Whip / Cloud-Spined Ribbon** | Attach **both** a `Trail` AND a `Speed = 0, LTP = false` emitter to a Bezier-moving node (`#13 B10`, `#50 S24`). | Luminous beaded whips, daylight cumulus-wrapped suction ribbons, blossom vines. |
| **10** | **Diegetic `SurfaceGui` Holography & Live Code** | World-space `SurfaceGui(LightInfluence = 0, Brightness = 2.5–4.5, PixelsPerStud = 35)` displaying `Font.Code`, spinning `UIStroke` reticles, or math formulas on anchored transparent `Part`s. | Zero-mesh futuristic consoles (`#32`), math domains (`#42`), live Luau hacker arenas (`#64 C15`), hitbox telegraphs (`#69`). |
| **11** | **Pure-`ParticleEmitter` `EmitDelay` Orchestrator** | Author `EmitCount` and `EmitDelay` attributes on emitters inside one rig, driven by a 20-line generic runner (`#20`). | Zero-Tween deterministic hourglass strikes, explosions, and combat hit profiles (`#20`, `#27`). |
| **12** | **3D World-Space Cut-Lines (`Beam`)** | `3–6` `FaceCamera = true` `Beam`s spanning `origin ± (45..65) * randUnitDir`, `W0 = 0.14, W1 = 0.04`, `#FFF`, `B = 6–8`, `Quad.In` width -> `0` in `0.20s`. | Instant anime speed-cuts that work in multiplayer 3D perspective (`#05`). |

---

## 2. How to Invent a Never-Before-Seen VFX (Step-by-Step Worked Recipe)

Suppose the user asks for something completely unseen: **"Liquid Mercury Gravity Violin — draws an orbiting metallic treble-clef cage, bows a 5-line shockwave staff that freezes time, then shatters into mercury needles."**

1. **Extract 3 Novel Ingredients:**
   - *Material/Color:* Reflective chrome-silver core `#F2F7FF`, steel-cobalt mid `#4B6C9E` (`LE = 0.45`), pitch-black oil-ink shadow `#080A10` (`LE = 0`), `5%` crimson bridge spark `#FF1E4D` at the bow-string contact.
   - *Kinematics:* Smooth bowing sweep (`Cubic.Out`) -> `180ms` dead-silent compression + `RGB`-offset time-freeze ring -> razor shatter (`Drag = 6.5` mercury needles).
   - *Primitives (Zero custom meshes needed!):*
     - **L1 Core:** `Zero-Asset +` flare (`Sq = ±3.2`) + `PointLight(#88B8FF, B=5, R=28)`.
     - **L2 Silhouette:** 5 curved `FaceCamera = false` `Beam` staves (`CS0 = ±11, CS1 = ∓9`, `#13 B2`) + parametric `CFrame + Trail` Lissajous treble-sweep (`#67`) + `Sphere + Surface` mercury orb (`Unlit-HDR LE=0, B=8`, `#73B`).
     - **L3 Dark Contrast:** `1.3×` ink-backing clone (`#13 B12`) on burst needles + `LE = 0` `#080A10` inner sphere core (`#46`).
     - **L4 Accents:** Zero-shader `RGB`-offset chromatic freeze ring (`#18C`) + `EnvelopeBarArray` (`p = 1.2, Jitter = 0.35`, `#60G`) vibrating like violin strings!
     - **L5 Grounding:** `Disc + Volume + P = 0` razor ground ring (`Size.Y = 0.135`, `#73B`) + `12` tilted dark basalt wedges popped during a `67ms` `CC(Sat=-1, C=-10)` -> `33ms` `C=+10` dual-polarity snap (`#58`).
2. **Wire the 6-Beat Timeline & 4-Tier Dissipation:** Telegraph (`150ms` crimson floor stroke) -> Bow charge (`650ms`) -> Silence pinch (`200ms`, `Sphere P: 1 -> 0`) -> Dual-polarity snap (`83ms`) + shatter -> Staggered decay (`flares 180ms -> staves 450ms -> RGB ring 700ms -> mercury droplets & dark slabs 1.8–2.6s`).

---

## 3. Production `--!strict` Novel Procedural Synthesizers

```luau
--!strict
-- Zero-Asset Procedural Primitives for Tier C Novel VFX Synthesis
-- Combines #13 B10, #18C, #19, #60G/H, #67

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local ProceduralVfx = {}

-- 1. Zero-Asset Orthogonal (+) Cross-Starburst (#13 B10, #15)
function ProceduralVfx.EmitCrossStarburst(
	parent: Attachment,
	glowDotTex: string,
	color: Color3,
	peakSize: number,
	life: number?
)
	local dur = life or 0.14
	for _, sq in { -3.0, 3.0 } do
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = glowDotTex
		pe.LockedToPart = true
		pe.Speed = NumberRange.new(0)
		pe.Rate = 0
		pe.Lifetime = NumberRange.new(dur)
		pe.LightEmission = 1
		pe.LightInfluence = 0
		pe.Brightness = 14
		pe.Squash = NumberSequence.new(sq)
		pe.Color = ColorSequence.new(color)
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, peakSize * 0.15),
			NumberSequenceKeypoint.new(0.35, peakSize),
			NumberSequenceKeypoint.new(1, 0),
		})
		pe.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.7, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		pe.ZOffset = 2.5
		pe.Parent = parent
		pe:Emit(1)
		Debris:AddItem(pe, dur + 0.1)
	end
end

-- 2. Zero-Shader RGB-Offset Chromatic Shockwave Ring (#18B/C)
function ProceduralVfx.EmitChromaticRing(parent: Attachment, ringTex: string, peakSize: number, duration: number)
	local channels = {
		{ Color = Color3.fromRGB(255, 32, 48), Mult = 0.95 },
		{ Color = Color3.fromRGB(32, 255, 96), Mult = 1.00 },
		{ Color = Color3.fromRGB(32, 96, 255), Mult = 1.05 },
	}
	for _, ch in channels do
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = ringTex
		pe.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		pe.EmissionDirection = Enum.NormalId.Top
		pe.LockedToPart = true
		pe.Speed = NumberRange.new(0.01)
		pe.Rate = 0
		pe.Lifetime = NumberRange.new(duration)
		pe.LightEmission = 1
		pe.LightInfluence = 0
		pe.Brightness = 2.2
		pe.Color = ColorSequence.new(ch.Color)
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, peakSize * 0.12 * ch.Mult),
			NumberSequenceKeypoint.new(1, peakSize * ch.Mult),
		})
		pe.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.68),
			NumberSequenceKeypoint.new(1, 1),
		})
		pe.Parent = parent
		pe:Emit(1)
		Debris:AddItem(pe, duration + 0.15)
	end
end

-- 3. Exact Bezier (4/3)*R Scrolling Circular Beam Ring (#19)
function ProceduralVfx.CreateBezierBeamRing(
	parent: BasePart,
	radius: number,
	width: number,
	textureId: string,
	color: Color3,
	textureSpeed: number
): { Instance }
	local curve = (4 / 3) * radius
	local att0 = Instance.new("Attachment")
	att0.Position = Vector3.new(-radius, 0, 0)
	att0.Orientation = Vector3.new(0, 0, 90)
	att0.Parent = parent

	local att1 = Instance.new("Attachment")
	att1.Position = Vector3.new(radius, 0, 0)
	att1.Orientation = Vector3.new(0, 0, 90)
	att1.Parent = parent

	local created: { Instance } = { att0, att1 }
	for _, sign in { 1, -1 } do
		local beam = Instance.new("Beam")
		beam.Attachment0 = att0
		beam.Attachment1 = att1
		beam.CurveSize0 = sign * curve
		beam.CurveSize1 = -sign * curve
		beam.Segments = 20
		beam.Width0 = width
		beam.Width1 = width
		beam.Texture = textureId
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = 2.2
		beam.TextureSpeed = textureSpeed
		beam.Color = ColorSequence.new(color)
		beam.LightEmission = 0.85
		beam.LightInfluence = 0
		beam.Brightness = 4
		beam.FaceCamera = false
		beam.Parent = parent
		table.insert(created, beam)
	end
	return created
end

-- 4. Universal Horizontal-Envelope Vertical Bar Array (#60G Audio Wave / #60H Diffraction Comb)
function ProceduralVfx.SpawnEnvelopeBarArray(
	originCF: CFrame,
	barCount: number,
	totalWidth: number,
	maxHeight: number,
	exponent: number, -- 1.2 for audio equalizer, 2.2 for sharp diffraction comb
	jitter: number, -- 0.35 for audio wave, 0.08 for optical comb
	color: Color3,
	duration: number
)
	local host = Instance.new("Part")
	host.Name = "VFX_EnvelopeBarArray"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.Transparency = 1
	host.Size = Vector3.new(1, 1, 1)
	host.CFrame = originCF
	host.Parent = workspace

	for i = 0, barCount - 1 do
		local u = i / math.max(barCount - 1, 1)
		local x = (u - 0.5) * totalWidth
		local env = math.sin(math.pi * u) ^ exponent
		local halfH = math.max(0.4, maxHeight * 0.5 * env * (1 + (math.random() * 2 - 1) * jitter))

		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(x, -halfH, 0)
		a0.Parent = host

		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(x, halfH, 0)
		a1.Parent = host

		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Brightness = 6
		beam.Color = ColorSequence.new(color)
		beam.Width0 = 0.08
		beam.Width1 = 0.08
		beam.Parent = host

		local peakW = math.max(0.18, (totalWidth / barCount) * 0.42)
		TweenService:Create(
			beam,
			TweenInfo.new(duration * 0.3, Enum.EasingStyle.Expo, Enum.EasingDirection.Out),
			{ Width0 = peakW, Width1 = peakW }
		):Play()

		task.delay(duration * 0.35, function()
			if not host.Parent then
				return
			end
			local collapse = TweenInfo.new(duration * 0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			TweenService:Create(beam, collapse, { Width0 = 0, Width1 = 0 }):Play()
			TweenService:Create(a0, collapse, { Position = Vector3.new(x, -0.05, 0) }):Play()
			TweenService:Create(a1, collapse, { Position = Vector3.new(x, 0.05, 0) }):Play()
		end)
	end

	Debris:AddItem(host, duration + 0.1)
end

-- 5. Parametric CFrame + Trail Spiral Driver (#67, #68)
export type SpiralMode = "ConicalHelix" | "InvertedTornado" | "Lissajous" | "GeodesicCage"

function ProceduralVfx.StartParametricSpiral(
	origin: Vector3,
	mode: SpiralMode,
	headCount: number,
	omega: number,
	rBot: number,
	rTop: number,
	height: number,
	trailLife: number,
	duration: number,
	color: Color3
)
	local folder = Instance.new("Folder")
	folder.Name = "VFX_ParametricSpiral"
	folder.Parent = workspace

	local heads: { Part } = {}
	for i = 1, headCount do
		local head = Instance.new("Part")
		head.Shape = Enum.PartType.Ball
		head.Material = Enum.Material.Neon
		head.Color = color
		head.Size = Vector3.new(0.4, 0.4, 0.4)
		head.Anchored = true
		head.CanCollide = false
		head.CanQuery = false
		head.Parent = folder

		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0.16, 0)
		a0.Parent = head
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -0.16, 0)
		a1.Parent = head

		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.FaceCamera = true
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.Brightness = 5
		trail.Lifetime = trailLife
		trail.MinLength = 0.05
		trail.TextureMode = Enum.TextureMode.Stretch
		trail.Color = ColorSequence.new(color)
		trail.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.0),
			NumberSequenceKeypoint.new(0.35, 0.72),
			NumberSequenceKeypoint.new(0.8, 0.22),
			NumberSequenceKeypoint.new(1, 0),
		})
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.65, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.Parent = head
		table.insert(heads, head)
	end

	local startTime = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startTime
		if elapsed >= duration then
			conn:Disconnect()
			for _, h in heads do
				h.Transparency = 1
				local tr = h:FindFirstChildOfClass("Trail")
				if tr then
					tr.Enabled = false
				end
			end
			Debris:AddItem(folder, trailLife + 0.15)
			return
		end

		local u = (elapsed % math.max(duration * 0.5, 0.6)) / math.max(duration * 0.5, 0.6)
		for i, head in heads do
			local phase = (i - 1) * (2 * math.pi / headCount)
			local theta = omega * elapsed + phase
			local pos: Vector3
			if mode == "Lissajous" then
				pos = origin + Vector3.new(rBot * math.sin(theta), height * 0.5, rTop * math.sin(2 * theta))
			elseif mode == "GeodesicCage" then
				local tilt = CFrame.Angles(math.rad(35 + i * 25), math.rad(i * 60), 0)
				local localPos = Vector3.new(rBot * math.cos(theta), 0, rBot * math.sin(theta))
				pos = origin + Vector3.new(0, height * 0.5, 0) + (tilt:VectorToWorldSpace(localPos))
			elseif mode == "InvertedTornado" then
				local r = rTop + (rBot - rTop) * u
				pos = origin + Vector3.new(r * math.cos(theta), height * u, r * math.sin(theta))
			else
				local r = rBot + (rTop - rBot) * u
				pos = origin + Vector3.new(r * math.cos(theta), height * u, r * math.sin(theta))
			end
			head.CFrame = CFrame.new(pos)
		end
	end)
end

return ProceduralVfx
```

---

## 4. Distilled Master Asset Checklist (Across All 70 Studied Videos `#01–#73`)

If a studio builds **just these 10 UV meshes and 15 flipbooks** (plus 6 basic 1:1 sprites), an agent can assemble **> 95% of all AAA Roblox anime VFX archetypes and novel hybrids**.

### Top 10 Essential UV-Mapped 3D VFX Meshes (Prioritized by Frequency)

| Rank | UV Mesh Asset | Frequency (`#01–#73`) | UV Mapping & Studio Settings | Primary Uses |
| :---: | :--- | :---: | :--- | :--- |
| **1** | **Shockwave Torus / Mach Ring / Wind Hoop** | **55+** | Radial or circumferential wrap UV, `DoubleSided = true`, beveled cross-section. | Ground blasts, coaxial Mach tunnels, portal depth ticks, Neon/Black drill coils. |
| **2** | **Hemisphere / Inverted-Normals Sky & Impact Dome** | **42+** | Spherical UV (`DoubleSided = true`) + inverted-normal copy (`Scale = (-1,1,1)`). | Impact shock domes, `ForceField` barriers, zero-skybox white domains (`#54`), `800`-stud strobe backdrops (`#66`). |
| **3** | **Beveled Crater Slab / Trench Berm / Faceted Crystal Wedge** | **37+** | Low-poly beveled wedge + baked dark crevice albedo (`Slate` / `Basalt` / `Glass`). | Radial craters (`12–26` wedges), distance-sampled beam trenches, glacier walls (`1.04×` neon shell). |
| **4** | **Curved Tapered Crescent / Slash-Arc Ribbon** | **35+** | `180°–330°` arc-length UV gradient, `DoubleSided = true`, `CastShadow = true` for cel daylight. | Sword M1 combos, 7-axis dome cages, claw rakes, boomerang blades, `85/15` shadow arcs. |
| **5** | **Tapered Spike / 9-Cone Radial Starburst Fan / 3D Lance** | **24+** | Axial 2-stop UV (`80/20` distal aberration `#43`). | Orbital spears, radial nuke spike fans, matte-black ink cones (`#13 A8`), diamond kunai. |
| **6** | **Sculpted Cutout Plasma Shell & Fractured Glass Shards** | **23+** | Concentric `1.00 / 1.04 / 1.08×` cutout hemispheres + angular glass shard cluster. | Counter-rotating nuke domes (`#66`), `Neon -> Glass` camera-frustum shatter (`#13 B3b`, `#54`). |
| **7** | **Open Hollow Cylinder / Tapered Frustum / Speed Cone** | **20+** | Seamless vertical V-axis UV wrap (`DoubleSided = true`), `OffsetStudsU/V` scrolling. | Flame/beam sheaths, Mach air-cannon frustums (`#41`), scrolling code walls (`#64 C14`). |
| **8** | **Planar Polar Disc / 3-Tomoe Pinwheel / Halo Reticle** | **17+** | Polar radial UV (`DoubleSided = true`), `40%` hollow center options. | Pyronado, 300 RPM fire-wheels (`#35`), Gargantua accretion saucer (`#44`), 6-petal satellite iris (`#36`). |
| **9** | **Inverted-Cone Tornado / Twisted Spiral Funnel** | **16+** | Diagonal helical wrap UV (`DoubleSided = true`), counter-rotating nested pairs. | Cyclones, Raigo funnel (`#57`), portal vortices (`#50 S03`), flared wind bowls. |
| **10** | **3D Helical Ribbon / Corkscrew Coil / Scalloped Blast Skirt** | **10+** | Ribbon-length UV + sinusoidal skirt rim (`DoubleSided = true`). | Megumin blast skirt (`#02`), helical thorn vines (`#13 B4`), spiral flame cones (`#13 A4`). |

### Top 15 Essential `4×4` (and `8×8`) Flipbook Sprite Sheets (Prioritized by Frequency)

| Rank | Flipbook Asset | Layout & Mode | Core Engine Parameters | Primary Uses |
| :---: | :--- | :--- | :--- | :--- |
| **1** | **Volumetric Ink / Cel Billow Smoke & Flat-Bottom Dome Clouds** | `4×4` / `8×8` `OneShot` | `15–24fps`, `LE = 0` (soot/ink/ash) or `0.15–0.45` (mist), `Drag = 3–6`, `FCWU` for ground domes. | Universal grounding, `80/20` smoke sandwiches, daylight contrast (`56+` videos). |
| **2** | **Jagged Branched Lightning & Floor Spiderweb** | `4×4` / `8×8` `OneShot` | `24–36fps`, `LE = 1 B = 7–14` (plasma) AND `LE = 0` (`#07090E` ink thunder), `VPerp` floor webs. | Sky bolts, stepped-leader storms, Black Flash / Haki crackles (`29+` videos). |
| **3** | **Curl-Noise / Voronoi Hollow-Erosion Fire** | `8×8` / `4×4` `OneShot` | `24–48fps`, **`LE = 0.45–0.60`**, `B = 2.5–4`, `B=0` (`#F9D714`), `Rot = (0, 360)`. Hue-rotates to Divine Gold! | Fireballs, fire nests, solar beams, celestial mandalas (`26+` videos). |
| **4** | **Anime Cel-Outlined Flame / Plasma Wisp** | `4×4` `Loop` / `OneShot` | `24–30fps`, `2–4px` black border: `LE=0, LI=0` (daylight cel) OR `LE=1, Z=-1.75` (body auras). | Hinokami cel ribbons, `Z=-1.75` body auras, domain flames (`20+` videos). |
| **5** | **Spoked Radial Shockwave Wheel / 32-Spoke Pinwheel** | `4×4` `OneShot` | `VPerp Top Spd=0.01`, pair `LE=0` back (`Z=-0.8`) + `LE=0.9` bright front, `RotSpd = ±30°/s`. | Ground craters, pinwheel irises, floor vortex sweeps (`18+` videos). |
| **6** | **Curling Black Ink Flame / Brush-Slash / Splinters** | `4×4` `OneShot` | `18–24fps`, **`LE = 0, LI = 0`**, `Z = +0.5..+1.0` to bite across bright cores. | Cursed cores, black-hole cuts, oni/demon ink wakes (`15+` videos). |
| **7** | **Explosion Core & Full-Viewport Energy Wash** | `4×4` / `8×8` `OneShot` | `24–30fps`, `LE = 1, B = 6–10`, `Size 12–22` (burst) or `80–120` (climax wash `#47`). | Nuke peaks, dual-orb fusion ignition, impact core blooms (`12+` videos). |
| **8** | **Circular Plasma / Portal Fire Ring** | `4×4` `Loop` | `18–22fps`, **`Rate = 0, Life = 99999, Emit(1)`** (zero-blink!), `Z = -1/0/+1` dark-core stack. | Continuous dark-core portals, nebula beam muzzles (`12+` videos). |
| **9** | **Slash Brush-Cutout Erosion Mask** | `4×4` (`6–8f`) `OneShot` | `24–30fps`, frayed ignition -> solid mid -> inner-to-outer cutout dissolve. | Daylight M1 sword arcs (`#63`), anime crescent sweeps (`10+` videos). |
| **10** | **Crack-Web / Voronoi Fracture & Blood Splatter** | `4×4` `OneShot` | `24fps`, `LE = 0.6` (Block Break) or **`LE = 0`** (subtractive blood cuts `#27`), stacked decals. | Shield breaks, true-damage slashes, cooling magma/frost fissures (`9+` videos). |
| **11** | **Hard-Alpha Cel Water Splash & Wave Curl** | `4×4` `OneShot` | `20–30fps`, zero feather! Foam `LE = 1` + ocean `LE = 0..0.2`, `FCWU` geysers. | Hydro domes, anchor whirlpools, cel-water bursts (`8+` videos). |
| **12** | **Jagged Energy Pillar / Beam Column** | `4×4` `Loop` | **Exact `15fps` (`66.7ms` step)**, `FCWU`, `LE = 0.9`, `Bri = 7`. | Stepped sky pillars (`#50 S08`), sapphire domino geysers (`#50 S11`). |
| **13** | **`2×2` Wing-Flap Butterfly / Petal / Ink-Chip Tumble** | `2×2` / `4×4` `Loop` | `12–18fps`, `LE = 0.45` (crisp silhouette), `Drag = 2.8–4.5`, `Emit(14–250)`. | Semantic aftermath swarms, organic wither leaves, paper/cyber confetti (`8+` videos). |
| **14** | **Dark-Contoured Painterly Liquid-Flame** | `4×4` / `8×8` `Loop` | `24–30fps`, baked dark border, **`LE = 0.15–0.35`** (`1.3:1.8:1` daylight discipline). | Daylight transformation/domain auras (`#54` Idle Death Gamble). |
| **15** | **Dimensional Segmented-Dash & Cel-Voronoi Sphere** | `4×4` `OneShot` | `24fps`, `LE = 0.65–1.0, B = 5`, `Rot = 42°` dash breakup (`#70`) or fractured cyan spheres (`#60G`). | Space-time slash dissolution, shatter explosions (`6+` videos). |

> **6 Companion Zero-Flipbook 1:1 Sprites (Universal Glue):** (1) Crisp 4-Pt Star `rbxassetid://12588490862`; (2) Soft Radial Glow Dot; (3) Hard `1px` Cel Ring / `40%`-Hollow Astrolabe; (4) Tapered Speed-Needle; (5) 16-Pt Pre-Flash Impact Starburst (`Life = 33–50ms`); (6) Hollow Edge-Lit Twin-Rail `Trail` Strip (`15%` bright edge bars at `V = 0.05 / 0.95`, `FaceCamera = false`, `#59D`).
