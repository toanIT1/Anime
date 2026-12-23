---
name: roblox-anime-vfx-mastery
description: >-
  AAA Roblox Studio anime combat VFX engineering, procedural synthesis, and visual QA system distilled from 70 frame-audited showcase breakdowns (Videos #01–#73).
  Use this skill whenever the user asks to design, build, script, upgrade, debug, or polish Roblox VFX, anime skills, combat effects, beams, lasers, slashes, Black Flash, melee impacts, domain expansions, transformation auras, summons, explosions, meteors, nukes, elemental magic (fire, lightning, ice, water, wind, void, gravity, cosmic, cyber), portals, projectile barrages, ground shockwaves, craters, debris, impact frames, ParticleEmitter shapes, Beams, Trails, or brand-new unseen effects in Roblox Studio — including Vietnamese prompts such as "hiệu ứng", "chiêu thức", "kỹ năng Roblox VFX", "làm VFX anime", "đòn đánh", "chém kiếm", "lãnh địa", "bùng nổ", "sét", "lửa", "băng", "hào quang", or "impact frame".
---

# Roblox Anime VFX Mastery

Production engineering manual for building AAA anime combat VFX in Roblox Studio using `--!strict` Luau, `task.*` concurrency, perceptual luminance discipline, and Studio-authored VFX templates. Distilled from 70 pixel-audited 30–60fps showcases (`Videos #01–#73`; native playlist gaps `#08`, `#09`, `#14`).

---

## HARD ASSET RULE (PLUGIN VFX WAREHOUSE ONLY — `VFX Studio` & `Flipdeck`)

All new or rebuilt combat skills MUST source **100% of their meshes, textures, and flipbooks** from the user's pre-installed Roblox Studio plugins (**`VFX Studio`** & **`Flipdeck`**) and store/drive them via **`ReplicatedStorage.Assets.StudioVFX.<UnitId>`**:

- **EXCLUSIVE PLUGIN ASSET SOURCES:**
  - **VFX Studio Plugin:** `C:\Users\ASUS\AppData\Local\Roblox\3208442801\InstalledPlugins\135581141962270\36372145307849\Plugin.rbxm`
  - **Flipdeck Plugin:** `C:\Users\ASUS\AppData\Local\Roblox\3208442801\InstalledPlugins\84974299259759\29710369045012\Plugin.rbxm`
  - **In-Studio Template Folder:** `ReplicatedStorage.Assets.StudioVFX.<UnitId>` (and shared `BasicBladeSlash`, etc.).
- **MANDATORY WORKFLOW:**
  1. Inspect `ReplicatedStorage.Assets.StudioVFX` in the connected Roblox Studio (`list_roblox_studios` + `search_game_tree` + `inspect_instance`).
  2. When a unit template is not yet in `ReplicatedStorage.Assets.StudioVFX.<UnitId>`, extract verified `rbxassetid://` (`MeshId`, `Texture`, `Flipbook`) directly from the local `VFX Studio` / `Flipdeck` `Plugin.rbxm` files and construct/save clean templates inside `ReplicatedStorage.Assets.StudioVFX.<UnitId>` (or directly drive user-inserted templates already there).
  3. Execute the exact frame-by-frame machine specification and ordered `PHASE 1..N` build steps provided by the Director/Prompt Architect.
- **STRICTLY FORBIDDEN:**
  - **NEVER** use any legacy `VFXAssets.Meshes` or `VFXAssets.Textures` (`Detail_*`, `Canon_*`, `Ptc_*`, `Beam_*`) when creating or rebuilding skills.
  - **NEVER** auto-create or generate custom meshes (`generate_mesh`, `generate_texture`, Python `.obj` generators, etc.).
- **MISSING ASSET STOP RULE (3 FIXED OPTIONS):** If a required Mesh, Texture, or Flipbook does NOT exist in `VFX Studio`, `Flipdeck`, or `ReplicatedStorage.Assets.StudioVFX`, **STOP immediately**, notify the user which exact asset is missing, and present **3 fixed options**:
  1. Combine/recolor the closest existing mesh(es) from `VFX Studio` + `Flipdeck`;
  2. Pause and wait for the user to insert/import the new asset into Studio;
  3. Substitute with Roblox-native meshless VFX (`Beam` / `Trail` / `ParticleEmitter`) — **never** auto-generate a custom mesh.
- **ENGINE SAFETY & QUALITY RULES (ALWAYS ENFORCED):** Keep all engine safety & quality invariants on cloned/driven Studio VFX templates — accurate `Motor6D` pose timing, `Anchored = true`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `CastShadow = false`, `Massless = true`, `Enum.EasingStyle.Exponential` (NEVER `Expo`), `ResolveFloorY` grounding, and deterministic cleanup (`folder:Destroy()`).

---

## 1. When to Activate & 3-Tier Execution Routing

Activate this skill for **every** Roblox Studio VFX task — cloning a canonical anime skill, fusing multiple mechanics into a multi-act ultimate, or inventing a brand-new unseen effect from scratch. Always classify the request into one of three tiers **before** writing Luau:

### Tier A — Direct Archetype Match
- **When:** Request matches one canonical class (Beam/Laser, Slash/Arc, Melee/Black Flash, Domain/Aura/Summon, Explosion/Meteor/Nuke, Lightning/Fire/Ice, Projectile/Portal/Barrage, Ground Shockwave/Crater/Debris).
- **Read:**
  1. The single matching blueprint in `./references/archetypes/`.
  2. `./references/principles/color_bloom_dark_contrast.md` when re-theming or targeting daylight arenas.
- **Execute:** Deploy the `--!strict` module skeleton, tune palette/scale/markers to the user's rig and map lighting, and run the Closed-Loop Visual QA Checklist (Section 7).

### Tier B — Hybrid Composition
- **When:** Compound skill spans 2+ archetypes (e.g., *Domain Expansion -> Portal Laser Barrage -> Glacier Crater Shatter*).
- **Read:**
  1. Each relevant archetype blueprint.
  2. `./references/principles/timing_impact_frames_camera.md`.
  3. `./references/principles/color_bloom_dark_contrast.md`.
- **Execute:**
  - Stitch sub-systems onto one master 6-beat timeline so climax peaks never fight each other.
  - Enforce **one** shared client `ColorCorrectionEffect` router, **one** unified 3-tier palette + dark anchor, and Roblox's **<= 31 active `Highlight`** cap.
  - Use a `33–50ms` pure-black airlock or `17f` whiteout curtain across drastic scale/sky swaps.

### Tier C — Novel Unseen VFX Synthesis
- **When:** Brand-new concept, material, or mechanic with no existing blueprint or custom meshes/textures (e.g., *Origami Clockwork Guillotine*, *Liquid Mercury Violin Slash*, *Porcelain Sakura Singularity*).
- **Read:**
  1. `./references/principles/procedural_primitives_and_novel_vfx.md`
  2. `./references/principles/emitter_shapes_and_physics.md`
  3. `./references/principles/timing_impact_frames_camera.md`
  4. `./references/principles/color_bloom_dark_contrast.md`
- **Execute:** Follow the **Universal 5-Step Novel VFX Design Protocol** (Section 2) using Roblox's native `EmitterShape` volumes/shells, multi-strand `Beam`s, parametric `Trail`s, `SurfaceGui`s, and unlit-HDR alpha particles.

### Architecture Invariants (All Tiers)
- **Client-side VFX rendering:** The server validates cooldowns/hitboxes and fires one minimal `RemoteEvent` (`originCF`, `targetPos`, `moveId`, `seed`). Clients render all particles, meshes, lighting snaps, camera shakes, and `"VFXDebris"` rocks.
- **Modern `--!strict` Luau only:** Use `task.wait`, `task.delay`, `task.spawn`, `RunService.RenderStepped` / `Heartbeat`, and guaranteed teardown (`Debris:AddItem` after max particle lifetime).
- **Marker-driven animation sync:** Bind rig skill beats to `AnimationTrack:GetMarkerReachedSignal(...)` rather than blind timers whenever an animation exists (`#06`).

### Quick Archetype Routing Matrix
| User Prompt / Skill Concept | Primary Tier & Blueprint | Companion Principle(s) |
| :--- | :--- | :--- |
| Laser, railgun, Kamehameha, plasma pillar, beam sweep | Tier A -> `archetypes/beams_and_lasers.md` | `color_bloom_dark_contrast.md` |
| Sword M1 combo, katana slash, claw rake, anime cut-lines | Tier A -> `archetypes/slashes_and_weapon_arcs.md` | `timing_impact_frames_camera.md` |
| Hit-sparks, parry/block/clash, Black Flash, Haki punch | Tier A -> `archetypes/melee_impacts_and_blackflash.md` | `color_bloom_dark_contrast.md` |
| Domain expansion, transformation aura, dragon/spirit summon | Tier A -> `archetypes/domains_auras_and_summons.md` | `timing_impact_frames_camera.md` |
| Meteor shower, orbital nuke, Hollow Purple, explosion | Tier A -> `archetypes/explosions_meteors_and_nukes.md` | `timing_impact_frames_camera.md` |
| Sky lightning, fireball, fire-wheels, glacier wave, blizzard | Tier A -> `archetypes/lightning_fire_ice_elementals.md` | `color_bloom_dark_contrast.md` |
| Arrow rain, Gate of Babylon, portals, black hole, Raiden eye | Tier A -> `archetypes/projectiles_portals_and_barrages.md` | `emitter_shapes_and_physics.md` |
| Ground slam, basalt craters, trench berms, cooling cracks | Tier A -> `archetypes/ground_shockwaves_craters_debris.md` | `emitter_shapes_and_physics.md` |
| Multi-act compound ultimate combining 2+ classes above | Tier B -> Combine matching archetypes on 1 timeline | `timing_impact_frames_camera.md` |
| Never-before-seen concept or zero custom textures/meshes | Tier C -> `principles/procedural_primitives_and_novel_vfx.md` | All 4 `principles/` manuals |

---

## 2. Universal 5-Step Novel VFX Design Protocol

Run this 5-step pipeline for every **Tier C** unseen effect and every **Tier B** redesign:

### Step 1 — Concept -> Kinematic Identity (70% Motion, 30% Hue)
- Elemental and thematic identity comes primarily from **kinematics, silhouette shape, and aftermath** — never just recoloring fire (`#52–#56`, `#62`).
- Select a core physical law:
  - *Snapping Tension:* Whips, bowstrings, elastic dipoles (`#18A`).
  - *Ballistic Arc:* Parabolic lobs `4h·a·(1-a)` (`#56`), off-screen mortar rain (`#60B`).
  - *Torque Grind:* `500–800ms` vibrating contact swell before knockback (`#53`).
  - *Geometric Lattice:* Counter-rotating rings, `SurfaceGui` equations/code, `EnvelopeBarArray` (`#42`, `#60G`, `#64`).
  - *Organic Growth -> Wither:* `250ms` neon spark -> staggered `Back.Out` growth -> desaturate & shed (`#13 B4`).
  - *Void Inversion:* Bright surge snapping to `LE = 0` black pupil/scars outliving glow (`#49`, `#52`, `#60E`).

### Step 2 — Shape Language & 3-Scale Silhouette Hierarchy
- Layer **three distinct physical scales** in every effect so it reads cleanly from both close-up and arena range:
  - *Macro Anchor (`18–80` studs):* Dome, beam column, slab crater, domain shell.
  - *Meso Gesture (`4–16` studs):* Tapered crescents, coaxial Mach hoops, helical ribbons, crystal wedges.
  - *Micro Texture (`0.15–1.5` studs):* Speed-needles, spinning ink chips, 4-pt stars (`Rot = 0`), high-`Drag` bokeh.
- Assign distinct orientations so layers never collapse into flat billboard soup:
  - `FacingCamera`: Stars, bokeh, bursts, smoke.
  - `FacingCameraWorldUp`: Ground flames, upright geysers, flat-bottom cel domes (`#13 A7/B6/B8`).
  - `VelocityParallel`: Speed-needles, sparks, wind-shear darts (`Sq < 0` on 0°-rotated sprites).
  - `VelocityPerpendicular`: Floor shock rings (`Speed = 0.01–0.05`), Mach hoops, spinning runes.
  - `Beam/Trail (FaceCamera = false)`: 3D staves (`#13 B2`), ground trenches (`#10`), banked twin rails (`#59D`).

### Step 3 — 6-Beat Monotonic Timing Graph
Enforce strictly rising visual energy (**never** let Charge outshine Climax, `#50 S07`):

| Beat | Window | Bright Budget (`hi`) | Role & Proven Technique |
| :--- | :--- | :--- | :--- |
| **0. Telegraph** | `100–300ms` | `1–3%` | Opposite-hue cue (`Cyan -> Crimson`), hairline black strips, or `150ms` `SurfaceGui UIStroke` floor hitbox (`#10`, `#69`). |
| **1. Charge** | `250–1,400ms` | `4–8%` | Inward `ShapeInOut = Inward` suction, `CurveSize 1× -> 2.1×` dipole inhale, or `0.55×` pinch (`#17`, `#18A`). |
| **2. Compression / Silence** | `120–550ms` | **`< 0.3%`** | **2–3× Punch Multiplier:** `<0.3%` pinpoint dot (`#66`, `#50 S24`), `167ms` breath gap (`#41`), `1:12` black slit (`#13 B12`), or `500ms` silent hold (`#43`). *(M1 hits use `0ms` delay + `50ms` implode shrink `3.8 -> 0.9`, `#71`.)* |
| **3. Impact Frame** | `33–250ms` | `20–95%` (brief) | Discrete `RenderStepped` client `ColorCorrectionEffect` snap (`Neg-Sat S=-3.2`, `1-Bit C=±10`, `4f/4f/17f`, or `TintColor` channel kill). Conceals `60ms` crater pop (`#61`) or `83ms` camera cuts (`#50 S06`). |
| **4. Climax & Recoil** | `200–3,500ms` | `15–50%` (or `>= 2.5×` scale) | Multi-axis payload + `-LookVector` Newton recoil + `FOV` rubber-band (`70 -> 62 -> 82..118 -> 70`) + damped micro-shake. |
| **5. Dissipation** | `600–4,500ms` | `4% -> 0%` | Strict 4-tier staggered peel-back (see Step 5). |

### Step 4 — Universal 5-Layer Stack Assembly
Populate every layer in Section 3. When no custom mesh or flipbook exists, substitute directly from Roblox's zero-asset procedural primitives (`./references/principles/procedural_primitives_and_novel_vfx.md`):

| Missing Bespoke Asset | Zero-Asset Procedural Substitution | Reference |
| :--- | :--- | :--- |
| Cross-starburst / katana glint | 2× `ParticleEmitter` on 1 glow dot: `Squash = -3.0` + `Squash = +3.0` (`B=14, Life=0.14s`) | `#13 B10`, `#15` |
| Glowing floor shockwave ring | `Disc + Volume + ShapePartial = 0` on flat `Part.Size = (2R, 0.135, 2R)` (`Unlit-HDR B=10`) | `#73B` |
| Ground hemisphere barrier | `Sphere + Surface + ShapePartial = 0.5, Dir = Top` (`0%` underground particle waste) | `#73B` |
| Tornado, helix, or drill mesh | Parametric `CFrame + Trail (MinLength = 0.05, N_coils = ωL / 2π ≈ 3)` | `#67`, `#68` |
| Chromatic time-freeze ripple | 3 synced `LE = 1` rings: Red `@ 0.95×`, Green `@ 1.00×`, Blue `@ 1.05×` | `#18B/C` |
| Circular chain / rune halo | 2× `Beam` half-circles with exact Bézier constant `CurveSize = ±(4/3) * R` | `#19` |
| Audio wave / optical comb | `20–28` vertical `Beam`s scaled by `sin(πu)^p * (1 ± jitter)` | `#60G/H` |
| Local domain swallow | Inverted-normal `SpecialMesh (Sphere, Scale = (-1,1,1))` (`Size 2 -> 240`, zero `Sky` edit) | `#54`, `#66` |

#### Impact-Frame Decision Router (Beat 3 — Always Client-Only, Discrete `RenderStepped` Frames)
| Desired Aesthetic | Exact Client Recipe | Hold |
| :--- | :--- | :--- |
| **180° Complementary Slam** (`#15`) | `CC(Sat = -3.2, Con = +1.0, Bri = -0.40)` (`#FFF` & `#000` stay invariant!) | `66.7ms` (`4f`) or `15Hz` |
| **1-Bit Manga Dash + Early Bolts** (`#21`) | `1f` dip `Bri=-0.22` -> `CC(Sat=-1, Con=-8, Bri=+0.32)`, spawn live VFX `2.5f` early | `100–150ms` (`6–9f`) |
| **Live-3D Dual-Polarity Slash** (`#07`, `#58`) | `CC(Sat = -1)`: `Con = -10` (`50ms`) -> `Con = +10` (`33ms`, floor `L < 125`) | `83–120ms` |
| **Mid-Flash Crater Concealment** (`#61`) | `CC(Sat = -1, Con = 2.0, Bri = -0.05)` while popping buried slabs `Back.Out` in `60ms` | `100ms` (`6f`) |
| **Zero-CC HUD-Safe Comic Burst** (`#42`) | `BillboardGui` starburst `#FFFFFF` (`67ms`) -> `#FFEE00` (`33.3ms`) | `100ms` (`6f`) |
| **HDR Piercing Lance Blackout** (`#13 B14b`) | `CC(Bri=-0.70, Con=4.2, Sat=-0.85)` + `ExposureCompensation -= 2.6` | `95ms` (`6f`) |
| **Heavy Nuke Mesh Swap** (`#66`) | `4f` Lilac+BlackDome -> `4f` Black+WhiteDome -> `17f` Whiteout swap curtain | `417ms` (`25f`) |

### Step 5 — 4-Tier Staggered Dissipation Order
Peel layers sequentially so every skill leaves a memorable afterimage:
1. **Tier 1 (`50–250ms`):** Impact flashes, 16-pt starbursts, white cores, razor cut-lines.
2. **Tier 2 (`250–750ms`):** Primary crescents, beam columns, lightning webs, Mach hoops. Cutting fire/beam early unveils hidden runes or impaled props (`#50 S09/S12/S18`).
3. **Tier 3 (`0.7–1.8s`):** Cooling ground seams (`SurfaceGui` glow dies `0.5–0.9s` **before** `LE = 0` black cracks), sinking crater slabs (`Quad.In`), rolling ash/mist.
4. **Tier 4 (`1.2–3.5s+`):** High-`Drag` (`4.0–6.5`) bokeh embers, drifting 6-pt snowflakes, ink chips, bare portal rings, lingering crimson eyes, or high-arc ballistic rocks raining back into frame. *(For Cursed/Void skills, invert Tier 2/4 so `LE = 0` black scars/void cores outlive neon glow by `+0.8–1.1s`, `#23`, `#60E`.)*

---

## 3. Universal 5-Layer Stack Law

Every production Roblox VFX — from a 6-emitter M1 hit-spark to an orbital nuke — must populate all five perceptual layers:

| Layer | Role | Roblox Engine Primitives | Failure Mode If Omitted |
| :--- | :--- | :--- | :--- |
| **L1 — Hot Core** | Focal energy peak (`1–5%` screen area) | `Neon` core, 4-pt glint (`Size 0->pk->0`), `LE=1 B=6..14`, **Unlit-HDR** (`LE=0, LI=0, B=8..12`), or 3rd-Channel-Locked core (`#F9D714`, `#18E4E6`). | Starved dim effect (`<0.5%`) OR flat white smear (`>25%`). |
| **L2 — Primary Silhouette & Motion** | Readable form, trajectory & volume | Tapered crescent `MeshPart`, helical `Beam`, `FaceCamera=false` `Trail`, `Grid4x4`/`8x8` eroding flipbook (`LE=0.45–0.85`), `EmitterShape` shell. | Unreadable floating smoke puff with unclear hitbox. |
| **L3 — Dark-Ink / Negative-Space Contrast** | Depth separation, bloom slicing & daylight survival | (1) `1.3×` ink-backing clone (`Z-1.5, LE=0`); (2) matte-black Bloom-dividers; (3) `85/15` dark body + neon spine / `+25%` faster black needles; (4) `Z=+1 LE=0` black pupil or `Z=-0.15` dark cavity mask; (5) `80/20` `2×`-life soot sandwich. | Additive pastel mush; washes out completely against daylight skies (`L > 120`). |
| **L4 — High-Speed Accents** | Kinetic velocity, parallax & crunch | `VelocityParallel` needles (`Drag = 4..7`), `VPerp` coaxial Mach hoops, `Beam` 3D cut-lines (`W=0.14`), `Rot = 0` architectural stars, `Drag = 5..6.5` bokeh. | Weightless, robotic, toy-like feel. |
| **L5 — World Grounding** | Anchors VFX physically into the 3D arena | `Raycast`-aligned `VPerp` rings, 2-layer cooling fissures, client `Slate/Basalt` crater slabs (`CollisionGroup="VFXDebris"`), vertical ground-anchor `Beam` stem, `CastShadow=true` cel arcs, `PointLight` bounce. | Effect floats detached like a pasted 2D overlay. |

---

## 4. Color, Value, Luminance & High-Threshold Bloom Transfer Law

Translate **any arbitrary theme** into a glare-free Roblox palette using five quantitative laws:

1. **3-Tier Value Split + 95/5 Contact Accent:**
   - Allocate **Hot Core (`1–5%`) -> Saturated Midtone (`25–45%`) -> Dark Anchor (`20–50%`, `LE = 0`)**.
   - Inject `3–10%` opposing/complementary hue **strictly at contact seams or focal landmarks** (`#FF8818` spark inside `#1EA8FF` ocean slash; `#FF1166` eyes inside cyan Kitsune). Never split 3 hues 33/33/33.
   - Use **90/10 Semantic Combat Economy** (`#19`, `#27`) in PvP melee: achromatic neutral hits, reserving vivid single hues exclusively for Block, Perfect Block, Block Break, Clash, Parry, and `LE = 0` subtractive Flesh Cut.
2. **Zero-Third-Channel Lock (`#60A–H`):**
   - Lock the opposing RGB channel to `0` (`R=0` Cyan `#18E4E6`, `B=0` Fire/Gold `#F9D714`/`#FBEF57`, `G=0` Magenta `#DE18F8`, `B=4` Toxic Acid `#ECFC04`). Because `0 + 0 + 0 = 0`, even `12×` stacked clusters stay glare-free (`WhiteCore = 0.3%`, `#60F-II`).
3. **Anti-Salmon Crimson & Divine Gold Rules:**
   - **Crimson / Blood / Cursed Smoke:** Clamp overlapping plumes to **`LE = 0.20–0.65`** (horror `LE <= 0.20`) so red never clips to pastel pink; push demonic shoulders to rose-magenta `(242, 73, 121)`.
   - **Never linearly darken yellow** (turns olive `#ADAD5C`). Red-shift **Fire** shadows (`G/R: 0.73 -> 0.15`); lock **Divine Gold** at **`G/R >= 0.82`** down into antique bronze (`#8C740D`).
4. **High-Threshold Bloom & Unlit-HDR Discipline:**
   - Keep `BloomEffect.Threshold = 1.0–1.5` (`1.2+` in daylight), `Intensity = 0.25–1.2`, `Size = 20–36`.
   - Use **Unlit-HDR Alpha** (`LE = 0, LI = 0, Brightness = 6–12`) on dense particle fields (`100–500` sparkles/pinpoints) so cores glow cleanly via alpha compositing with zero additive whiteout (`#73`).
5. **Daylight Contrast Bracketing (`L_bg > 120`):**
   - Against midday/overcast skies, combine at least two of: Cel-Clamping (`B <= 166` `#FEFCA6`), `LE = 0, LI = 0` pre-inked sprites, `25–35` parabolic `LE = 0` matte rocks (`#20`), exterior dark rims + interior `Z=+1.5` black ink (`#18B`), subtractive dark shock shells (`#50 S20`), or `CastShadow = true` cel meshes (`#63`).

### Quick Elemental Palette Transfer Table (Full Matrix in `color_bloom_dark_contrast.md`)
| Theme | Hot Core (`1–5%`) | Midtone (`LE` Rule) | Dark Anchor (`LE = 0`) | Contact Accent (`<= 8%`) |
| :--- | :--- | :--- | :--- | :--- |
| **Thermal Fire** | `#FFFB4A` (`B=0` lock) | `#FA9E2E -> #FF5B0D` (`LE=0.50–0.85`) | `#181212` soot + `#380502` | `#C84BFF` plasma (`#06`) |
| **Divine Gold** | `#FBEF57` / `#FDF8CB` | `#E4D316 -> #8C740D` (`G/R >= 0.82`) | `#040203` sumi ink | `#CDDEFF` cool silver (`#60H`) |
| **Storm Lightning** | `#F1FCFE` / `#BDFDFD` | `#506CAC` / `#29A3E8` (`LE=0.85`) | `#141820` basalt + `#07090E` ink | `#D587FC` violet wire (`#61`) |
| **Daylight Cryo** | `#E4FCFF` (spikes only) | `#5B84D6 -> #00B4FF` (`LE=0.35–0.85`) | `#172847` ice crevices | `#FFFFFF` 6-pt snowflakes |
| **Crimson / Haki** | `#FFE8F0` (razor core) | `#FF0E2A / #C91822` (**`LE=0.25–0.65`**) | `#050508` void + `#5A000C` | `#F24979` rose shoulder (`#23`) |
| **Void / Cosmic** | `#FDFBFD` (`<= 2%` cap) | `#A855F7 -> #695EFE` (`LE=0.85`) | `#050208` / `#000011` horizon | `#FF88B8` `15%` nebula (`#18C`) |
| **Toxic / Emerald** | `#ECFC04` (`B=4` acid) | `#3AD01C / #32E370` (`LE=0.50–0.90`) | `#05180E` / `#0C1410` shards | `#5CB87D` cel liquid (`#54`) |
| **Cyber Matrix** | `#EBF6FE` (salvo only) | `#23D8FF` (`R=0`) & `#DE18F8` (`G=0`) | `#05030D` blackout | `#FDF3AA` glitch bolts (`#58`) |

---

## 5. Quick Engine-Law Reference (`Video #73` & Studio Traps)

| Engine Primitive | Exact Studio Rule |
| :--- | :--- |
| **`Box + Surface`** | Emits **ONLY on the single face matching `EmissionDirection`** — never all 6 faces (`#73A`). |
| **`Cylinder + ShapePartial`** | Tapers the **opposite end** from `EmissionDirection`: `r(u) = R * (p + (1-p)*u)` (`p=0` = inverted cone apex). |
| **`Disc + Volume + P = 0`** | Carves inner hole `r_in = (1-p)*R`; squashing to `Part.Size = (2R, 0.135, 2R)` yields a razor 2D ground ring (`#73B`). |
| **`Sphere + ShapePartial`** | Polar cap `θ_max = π·p` from `Dir` pole (`P=0.5, Dir=Top` = ground-flush dome w/ **0% underground waste**; `P=0` = North Pole `(0, +Ry, 0)`). Non-uniform `Part.Size` scales anisotropically into an oblate saucer! |
| **Continuous Loop Flipbook** | **NEVER `Rate = 1, Lifetime = 1`** (1f blink bug `#46`). Use `Rate = 0, Lifetime = 99999, FlipbookMode = Loop, Emit(1)`, teardown via `:Clear()`. |
| **Body Aura Depth Mask** | Mount limb flipbooks at **`ZOffset = -1.75`** (`-1.5..-2.0`) so dark avatar limbs silhouette sharply in front of fire (`#28`). |

### Canonical Client-Side Dispatch & Guaranteed-Cleanup Contract (`--!strict`)
Every VFX module must follow this leak-free client dispatch pattern so interrupted skills or rapid 2Hz casts never orphan `ColorCorrectionEffect`s, `PointLight`s, or `RenderStepped` loops:

```luau
--!strict
-- Canonical Client VFX Runner Pattern (distance-culled, deterministic cleanup)

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

export type SkillPayload = {
	MoveId: string,
	OriginCF: CFrame,
	TargetPos: Vector3,
	Caster: Model?,
	Seed: number,
}

local MAX_RENDER_DISTANCE = 260
local MAX_IMPACT_FRAME_DISTANCE = 95

local function shouldPlayClientVfx(origin: Vector3): (boolean, boolean)
	local cam = workspace.CurrentCamera
	if not cam then
		return false, false
	end
	local dist = (cam.CFrame.Position - origin).Magnitude
	return dist <= MAX_RENDER_DISTANCE, dist <= MAX_IMPACT_FRAME_DISTANCE
end

local function createIsolatedVfxRoot(moveId: string, lifetimeCeiling: number): Folder
	local root = Instance.new("Folder")
	root.Name = "VFX_" .. moveId
	root.Parent = workspace
	Debris:AddItem(root, lifetimeCeiling)
	return root
end

local function onVfxRemoteReceived(payload: SkillPayload, registry: { [string]: (Folder, SkillPayload, boolean) -> () })
	local canRender, canRunImpactFrame = shouldPlayClientVfx(payload.OriginCF.Position)
	if not canRender then
		return
	end
	local handler = registry[payload.MoveId]
	if not handler then
		return
	end
	local root = createIsolatedVfxRoot(payload.MoveId, 8.0)
	local ok, err = pcall(handler, root, payload, canRunImpactFrame)
	if not ok then
		warn("[VFXRouter] Failed move", payload.MoveId, err)
		root:Destroy()
	end
end

return {
	OnVfxRemoteReceived = onVfxRemoteReceived,
	LocalPlayer = Players.LocalPlayer,
}
```

---

## 6. Hard Forbidden Amateur Anti-Patterns

Reject and fix immediately if any of these appear in code or viewport capture:

1. **Static Crossed X-Cards / Billboard Soup:** Never fake volume with intersecting static decals or `FacingCamera` floor clouds. Use `MeshPart` shells, `FacingCameraWorldUp` ground domes, `VelocityPerpendicular` rings, and multi-axis `Beam`/`Trail`s.
2. **Opaque Plastic Cylinders & Uniform `Transparency 0 -> 1` "Plastic Bananas":** Wrap beams in `3–4` nested `Beam`/sheath layers with recoil; give slashes 3-state brush erosion + detached speed-ribbons (`#63`).
3. **Muddy Grey Smoke Blobs & `LE = 1` Ink/Dust:** Additive `(0,0,0)` deletes black outlines! Lock ink, soot, blood, and cel outlines to `LE = 0` (`LI = 0` for cel-ink; `LE = 0.1–0.25` for cold vapor) using crisp `4×4`/`8×8` curl/ink flipbooks.
4. **Full-Screen Glare / `ColorCorrectionEffect` Washout:** Never clip `> 25%` bright pixels during normal skills (`#16` vs `#17`), never smoothly tween impact frames (`#51`), never hold extreme `CC` `> 150ms`, never run `Lighting` FX on the server, and always guarantee `CC`/`Highlight` teardown.
5. **Simultaneous Flat Fade-Out & Single-Layer Cracks:** Always stagger decay across 4 tiers and decouple emissive `SurfaceGui` lava/frost veins (`0.3–1.1s`) from `LE = 0` black crack decals (`1.5–4.5s`).
6. **Color-Only Reskins & Physics Blunders:** Never reskin fire into ice by editing only `ColorSequence` (swap contrail `LE`, ejecta buoyancy/shape, and footprint `#62`); never spawn cosmetic debris on the server, leave craters `CanCollide = true`, call live `Terrain:FillBall()`, exceed 31 `Highlight`s, or use legacy `wait()`/`spawn()`/`delay()`.

---

## 7. Visual Closed-Loop Verification Checklist

Verify every implementation inside Roblox Studio (Play/Run Mode + Direct3D11 `screen_capture` / `video_capture` via MCP when available):

1. **Zero Console Errors:** Check `get_console_output` — zero Luau runtime errors, zero missing texture warnings, zero leaked `Workspace` / `Lighting` / `CurrentCamera` instances after completion.
2. **4-Beat Frame Capture Audit:** Inspect captures at (a) Telegraph / Compression Pinch, (b) Impact Frame / Climax Peak, (c) Mid-Sustain Silhouette, and (d) Late Aftermath (`+1.0–2.0s`).
3. **Luminance & Dual-Lighting Gate:** Confirm readable silhouette at `100ms` glance, disciplined core budget (`1–8%` standard moves), and intact `LE = 0` dark contrast under **both** night (`ClockTime = 0`) and bright daylight (`ClockTime = 13–14`).
4. **Grounding & Aftermath Gate:** Verify floor rings sit flush (`Y + 0.04..0.15`), craters raycast-align and sink smoothly, `Trail.MinLength <= 0.08` curves without kinks, and dissipation staggers cleanly across 3–4 tiers.
5. **2Hz Spam & Leak Gate:** Fire the skill 3× rapidly — verify zero lingering `ColorCorrectionEffect`, `PointLight`, `RenderStepped` connections, or uncapped physics debris (`<= 30` active bodies in `"VFXDebris"`).

---

## 8. Progressive-Disclosure Reference Index

Load **only** the manuals required by your routing tier (Section 1):

### Foundational Principles (`./references/principles/`)
- [Timing, Impact Frames & Camera Choreography](./references/principles/timing_impact_frames_camera.md) — Exact ms 6-beat curves, silence vacuums, all 10 impact-frame & strobe recipes (`Neg-Sat`, `1-Bit Manga + Early FX`, `14f` & `4-Polarity` strobes, `4f/4f/17f` double-inversion, `50ms` airlock, `TintColor` hijacks), FOV rubber-band, and 4-tier dissipation.
- [Color, Luminance, Bloom & Dark-Contrast Science](./references/principles/color_bloom_dark_contrast.md) — Luminance budgets, 3rd-Channel Lock math, Anti-Salmon crimson cap, Divine Gold `G/R >= 0.82` rule, all 5 dark-anchor roles, daylight bracketing, and elemental + custom-theme palette transfer tables.
- [Roblox ParticleEmitter Shapes & Engine Physics](./references/principles/emitter_shapes_and_physics.md) — Complete Video `#73` engine mastery (`Box`/`Cylinder`/`Disc`/`Sphere`, `ShapeStyle`, `ShapePartial`, anisotropic `Part.Size` squashing, Unlit-HDR `LE=0, LI=0, B=10`), `Orientation` & `Squash` axis laws, `Drag`/`ZOffset`/`GlobalWind`, and zero-blink flipbooks.
- [Procedural Primitives, Novel VFX Synthesis & Master Asset Checklist](./references/principles/procedural_primitives_and_novel_vfx.md) — Building brand-new unseen VFX with zero custom assets (procedural `+` flares, `RGB`-offset rings, shaderless Gargantua black holes, Bézier `(4/3)R` cages, parametric `CFrame+Trail` spirals, `EnvelopeBarArray`, camera-frustum rigs) **plus the distilled Top 10 Essential UV Meshes & Top 15 Essential 4×4 Flipbooks checklist**.

### Production Archetype Blueprints (`./references/archetypes/`)
Each manual includes exact beat timings, 5-layer stacks, `--!strict` Luau blueprints, and a **"How to Mutate & Hybridize for Unseen Effects"** guide:
- [Beams & Lasers](./references/archetypes/beams_and_lasers.md) — Multi-layer helical shafts, Newton-recoil muzzles, live trench carving, elastic dipole inhale, `30:1` vacuum railguns, perspective depth rings, and scrolling code pillars.
- [Slashes & Weapon Arcs](./references/archetypes/slashes_and_weapon_arcs.md) — Orthogonal 4-hit M1 plane matrices, 3-state brush erosion, `33ms` ink-lead cel slashes, `85/15` shadow crescents, black-hole cooling wheels, twin-rail `FaceCamera = false` trails, and persistent spatial rift scars.
- [Melee Impacts, Hit-Sparks & Black Flash](./references/archetypes/melee_impacts_and_blackflash.md) — `0ms` implode-then-explode dual-polarity hit-sparks, 8-state PvP hit taxonomy (`Basic` -> `Block` -> `Parry` -> `SwordCut`), `90/10` combat color, dual Haki whips, Black Flash crunches, and `800ms` torque-grind blasts.
- [Domains, Body Auras & Summons](./references/archetypes/domains_auras_and_summons.md) — `Z = -1.75` silhouette body auras, `50ms` airlock & zero-skybox white-dome domains, dual-reality pocket dimensions, diegetic `SurfaceGui` HUD/live-code floors, rigged shadow summons, and shell-breaching sanctuaries.
- [Explosions, Meteors & Orbital Nukes](./references/archetypes/explosions_meteors_and_nukes.md) — 4–5 act orbital satellite nukes, `467ms` silence + counter-rotating cutout mesh domes, scalloped skirts, 3-swap modular meteor rain, off-screen mortar fire nests, and dual-orb fusion ultimates.
- [Lightning, Fire & Ice Elementals](./references/archetypes/lightning_fire_ice_elementals.md) — Stepped-leader sky lightning, pure-`EmitDelay` hourglass strikes, `+220ms` dark-thunder inversion, `LE = 0.50` curl fire, 300 RPM fire-wheels, telegraph glacier waves (`1.04×` dual-beat shells), and overcast ice blitz.
- [Projectiles, Portals & Barrages](./references/archetypes/projectiles_portals_and_barrages.md) — Gate-of-Babylon Mach-hoop lances, zero-raycast `θ/τ` arrow rain volleys, Z-staggered 3-ring portals, skeleton-collapse gates, shaderless Gargantua black holes, pinball webs, and Raiden dimensional eye slashes.
- [Ground Shockwaves, Craters & Debris](./references/archetypes/ground_shockwaves_craters_debris.md) — Mid-flash concealed basalt craters, dual-ring & V-canyon slab displacement, distance-sampled trench berms, `Trail`-anchored monoliths, 2-layer cooling magma/frost fissures, `Size.Y = 0.135` razor shockwave rings, and `GlobalWind` debris.

### Source Evidence Index
- [Complete Analyzed Video Catalog (#01–#73)](./references/video_catalog.md) — Compact lookup table of all 70 studied showcase videos (noting native gaps `#08`, `#09`, `#14`), standout techniques, and cross-references to principle/archetype manuals.
