# Timing, Impact Frames & Camera Choreography

Distilled from 70 frame-audited Roblox VFX showcases (`Videos #01–#73`, 30–60fps). Great VFX rarely fails because of texture quality; it fails because of **flat pacing, missing silence beats, smoothly tweened impact frames, and simultaneous fade-outs**.

---

## 1. The 6-Beat Monotonic Timing Curve

Every impactful anime skill follows an asymmetric energy envelope where **Climax luminance or physical footprint strictly exceeds Charge** (`#50 S07` failed at `4/10` specifically because Charge `2.6%` > Impact `0.8%`):

| Beat | Window (ms) | Target Bright Area (`hi`) | Perceptual Purpose | Representative Sources |
| :--- | :--- | :--- | :--- | :--- |
| **0. Telegraph / Cue** | `100–300ms` | `1–3%` | Fair gameplay readability & directional anticipation (opposite-hue arcs, hairline black strips, `150ms` `SurfaceGui` floor hitbox). | `#10`, `#13 A2/A8`, `#41`, `#69` |
| **1. Anticipation / Charge** | `250–1,400ms` | `4–8%` | Gather kinetic energy: inward suction (`ShapeInOut=Inward`), `CurveSize 1× -> 2.1×` elastic dipole inhale, or `0.55×` sphere pinch. | `#17`, `#18A`, `#50 S24`, `#60B` |
| **2. Compression / Silence Vacuum** | `120–550ms` | **`< 0.3%`** | **The 2–3× Punch Multiplier.** Collapse visual noise to a tiny pinpoint dot, `1:12` vertical black slit, 4-pt glint, or `167–500ms` empty breath right before detonation. | `#02`, `#04`, `#12`, `#13 B12`, `#15`, `#41`, `#43`, `#50 S24`, `#66` |
| **3. Impact Frame / Hitstop** | `33–250ms` | `20–95%` (brief spike) | Discrete `RenderStepped` luminance/chroma inversion (`1–15f` @ 60fps). Masks heavy geometry spawns (`60ms` crater pop) or camera cuts (`83ms` whip-cut). | `#01`, `#07`, `#15`, `#21`, `#22B`, `#42`, `#47`, `#51`, `#58`, `#61`, `#64`, `#66` |
| **4. Climax & Sustain** | `200–3,500ms` | `15–50%` (or `>= 2.5×` scale) | Primary payload: multi-axis silhouette release, Newton's-3rd-law opposite recoil (`-LookVector`), FOV rubber-band, micro-shake. | `#01`, `#11`, `#25`, `#36`, `#50 S10/S18`, `#60H` |
| **5. Staggered Dissipation** | `600–4,500ms` | `4% -> 1% -> 0%` | 4-tier sequential peel-back leaving semantic aftermath (scars, craters, high-`Drag` bokeh, bare runes). | Universal (`#01–#73`) |

### Timing Exceptions & Metronome Rules
- **M1 Hit-Sparks (`#71`):** Use **`0ms` anticipation** (instant 100% starburst at `t = 0`), then **shrink inward for `50ms` (`3f`, `Size 3.8 -> 1.6 -> 0.9`)** before exploding outward at `+50ms`.
- **M1 Sword Combos (`#63`, `#58`):** Lock swing cadence to **`375ms`–`740ms`** with **`<= 40%` active slash duty cycle** (`217–300ms` slash life) and subdivide into double-time (`167ms`) delayed ruptures on finishers.
- **2Hz Spam Safety (`#26`):** On rapid repeatable skills, clear all `hi > 220` glare within **`< 283ms`** so consecutive casts never stack into blinding whiteout.
- **Torque-Grind Melee (`#53`):** Hold a `500–800ms` vibrating contact grind before releasing the knockback dome so impacts feel heavy rather than slap-like.
- **Multi-Act Ultimate Pacing (`#36`, `#43`, `#47`):** Never run an ultimate at 100% loudness for 8 seconds straight. Structure as **Quiet -> Loud -> Quiet Valley (`hot < 1%` for `0.5–2.3s`, e.g., `#47` bubble valley or `#43` `500ms` silent hold) -> Loudest**.
- **Scale-Jump Smash-Cuts (`#64 C04`, `#50 S21`):** Use a **`33–50ms` (`2–3f`) pure `#000000` black airlock** whenever cutting across drastic camera scales (ground -> orbital satellite) or swapping `Lighting.Sky` / `Ambient`.

---

## 2. Complete Impact-Frame & Strobe Catalog (All 10 Proven Recipes)

**Golden Rules for Impact Frames:**
1. **ALWAYS client-only.** Never mutate `Lighting` on the server or affect distant unrelated players.
2. **NEVER smoothly tween impact frames.** Step discrete `ColorCorrectionEffect` states via `RunService.RenderStepped:Wait()`.
3. **ALWAYS guard cleanup.** Restore original `Lighting` / `ExposureCompensation` / `Camera.FieldOfView` even if the skill cancels mid-cast.
4. **Respect the `<= 150ms` hold rule** on single extreme flashes (stroboscopic sequences may span `167–550ms` only when alternating polarities at `12–15Hz`).

| # | Recipe Name | Source | Exact Timing (`@ 60fps`) | Engine Mechanism & Exact Parameters | Best Use Case |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **1** | **Negative-Sat `180°` Complementary Flip** | `#15` | `66.7ms` (`4f`) hammer OR `4× 33.3ms` (`15Hz`) strobe | `CC(Sat = -3.2, Con = +1.0, Bri = -0.40)`. Math: `RGB' = Y + (1+S)(RGB-Y)`. Flips Red -> Cyan, Gold -> Cobalt while `#FFF` and `#000` remain **100% invariant**. | Heavy elemental slams, celestial strobes, ricochet impacts. |
| **2** | **1-Bit Inverted Manga + Early Live VFX Overlap** | `#21` | `1f` dip (`16.7ms`) -> `6–9f` (`100–150ms`), spawn VFX `-2.5f` (`42ms`) early | `1f`: `CC(Bri=-0.22, Con=0.15)` -> `CC(Sat=-1, Con=-8, Bri=+0.32)`. Dark floor becomes white paper; live bright bolts spawned early slash as **pure black ink** before snapping to color! | Thunderclap dash, iaijutsu draw, railgun shot. |
| **3** | **Live-3D Dual-Polarity Neg -> Pos 1-Bit** | `#07`, `#58` | `50–67ms` Neg -> `33–60ms` Pos (`ΔRGB = 215`) | Single `CC(Sat=-1)`: Phase A `Con=-10..-45, Bri=+0.12..+0.25`; Phase B `Con=+10..+45, Bri=-0.05..-0.25` (plus optional `Highlight` `#FFF`/`#000`/Crimson on rigs, floor `L < 125`). | Anime sword finishers, anime multi-hit convergence. |
| **4** | **Positive 1-Bit Asymmetric Strobe** | `#22B` | `~550ms` (`{11,2,4,2,2,2,1,3,2,3,1}f`) | Odd entries: `CC(Sat=-1, Con=+12, Bri=-0.20)`; even entries reset `0,0,0`. Keeps dark arena crushed while glowing weapons pop razor white. | Gate-of-Babylon lance barrages, high-hit-count ultimates. |
| **5** | **14-Frame Live 3D 1-Bit Strobe w/ 1f Color Breath** | `#47` | `233ms`: `2B -> 4W -> 2B -> 1W -> 1N -> 4W` | `B`: `Sat=-1, Con=+50, Bri=-0.35`; `W`: `Sat=-1, Con=-50, Bri=+0.45`; `N`: `0,0,0` (1-frame color breath resets eye fatigue before final blast). | Dual-polarity fusion ultimates (Hollow Purple). |
| **6** | **4-Polarity Tri-Chromatic Strobe** | `#51` | `267ms` (`4 × 66.7ms` discrete steps) | Complementary Green (`Tint=(110,255,110), Con=-3.5, Sat=1.8`) -> `+10` B/W -> Hyper-Magenta (`(238,105,255), Con=1.6, Sat=0.85`) -> `-8` Neg B/W. | Boss awakenings, transformation pillars. |
| **7** | **HDR Blackout Impact** | `#13 B14b` | `95–120ms` (`6f`) -> `100ms Quad.Out` recovery | `CC(Bri=-0.70, Con=4.2, Sat=-0.85)` + `Lighting.ExposureCompensation -= 2.6`. Floor crushes to `#000` while `Neon`/`B >= 12` spears clip pure `#FFF` (`CoreGui` unaffected). | Piercing energy lances, cursed finisher thrusts. |
| **8** | **Two-Beat Solar-Black Crush** | `#38` | `50ms` Whiteout -> `60ms` Solar-Black -> `100ms` `Quad.Out` | Beat 1: `Bri=+0.85, Con=+0.25, Sat=-0.35`. Beat 2: `Tint=(255,235,30), Con=2.2, Sat=1.8, Bri=-0.08` (starves Blue to `1–6` for stark `#FDFE0A` / `#000` punch). | Concussive air-pressure / Nen fists, solar smashes. |
| **9** | **Channel-Kill `TintColor` Strobe & Progressive `B`-Recovery** | `#60D/G/H` | `15Hz` (`33.3ms` ON/OFF) or `100ms -> 83ms -> 480ms` blackout | On `#000830` blue arena: `Tint=(255,0,255)` (`G=0`) flips Cyan <-> Magenta; `Tint=(255,115,5)` (`B=0`) turns floor `#000` & Cyan -> Emerald. For multi-hit crescendo (`#60H`): start ONE `2.0s Linear` `Tint` tween `(255,195,10) -> White` while each hit spikes `Bri +0.36 -> -0.75` (`Amber -> Gold -> Cream -> White`). | Elemental duels, multi-star combo finishers without cone fatigue. |
| **10** | **Zero-CC World-Space & Sprite-Localized Strobes** | `#42`, `#64 C06/C10`, `#66` | `67ms #FFF -> 33.3ms #FFEE00` (`#42`) OR `9f` Canary (`#64 C06`) OR `4f/4f/17f` Double-Inversion (`#66`) | **Zero global `CC` (keeps HUD/nametags clean!):** `BillboardGui` starburst swap (`#42`), camera-locked `Neon` plane `2.2` studs ahead (`15f` W/B + `1px` wireframe, `#64 C10`), or `800`-stud inverted `SpecialMesh` sphere (`Scale=(-1,1,1)`) swapping Black Dome/Fan -> White Dome -> `17f` Whiteout mesh-swap curtain (`#66`). | Cutscenes with UI overlays, multiplayer-safe domains, heavy nuke swaps. |

### Mid-Flash Geometry Concealment (`#61`, `#50 S06`, `#66`)
Hide abrupt mesh spawns, crater pops, or camera teleports **inside** the impact window so the eye never catches static geometry popping in:
- **`#61` Crater Mask:** Fire `100ms` `CC(Sat=-1, Con=2.0, Bri=-0.05)` at `t = 0`; tween 12 buried basalt crater wedges upward in `60ms` (`Back.Out`) during frames 1–4; release monochrome at `+100ms`.
- **`#50 S06` `83ms` Whip-Cut Bridge:** Run 5 frames of `CC(Sat=-1, Con=50)` with `Bri = {+0.20, +0.65, 0, +0.45, -0.45}` and teleport `Camera.CFrame` on Frame 5 (`Bri = -0.45`, `70%` black).
- **`#66` `17f` Whiteout Mesh Swap:** Hold `283ms` full whiteout (`Y = 249`) to delete Act 2–3 geometry and mount Act 4's multi-shell cutout dome seamlessly.

---

## 3. Production `--!strict` Client Impact & Camera Controller

```luau
--!strict
-- Client-only ImpactFrame & Camera Choreography Router
-- Consolidates proven patterns from #07, #15, #21, #38, #47, #51, #58, #60D/G/H, #61

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

export type ImpactStep = {
	Frames: number, -- exact @60fps frame count (1f = 16.67ms)
	Brightness: number,
	Contrast: number,
	Saturation: number,
	TintColor: Color3?,
	OnEnter: (() -> ())?,
}

local ImpactAndCamera = {}

local function stepFrames(frameCount: number)
	for _ = 1, frameCount do
		RunService.RenderStepped:Wait()
	end
end

-- Runs an arbitrary discrete ColorCorrection impact sequence with guaranteed cleanup.
function ImpactAndCamera.RunImpactSequence(steps: { ImpactStep }, onFinish: (() -> ())?)
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "VFX_ImpactFrameCC"
	cc.Parent = Lighting

	local ok, err = pcall(function()
		for _, step in steps do
			cc.Brightness = step.Brightness
			cc.Contrast = step.Contrast
			cc.Saturation = step.Saturation
			cc.TintColor = step.TintColor or Color3.new(1, 1, 1)
			if step.OnEnter then
				step.OnEnter()
			end
			stepFrames(math.max(1, step.Frames))
		end
	end)

	cc:Destroy()
	if onFinish then
		onFinish()
	end
	if not ok then
		warn("[ImpactAndCamera] Sequence error:", err)
	end
end

-- Preset A (#21): 1f pre-dip -> 1-Bit Inverted Manga with 2.5f early live VFX spawn
function ImpactAndCamera.PlayOneBitMangaWithEarlyVFX(totalFrames: number, onEarlyVFX: () -> ())
	local preFrames = math.max(1, math.floor(totalFrames - 3))
	ImpactAndCamera.RunImpactSequence({
		{ Frames = 1, Brightness = -0.22, Contrast = 0.15, Saturation = 0 },
		{ Frames = preFrames, Brightness = 0.32, Contrast = -8, Saturation = -1 },
		{ Frames = 3, Brightness = 0.32, Contrast = -8, Saturation = -1, OnEnter = onEarlyVFX },
	})
end

-- Preset B (#15): Negative-Saturation 180-deg Complementary Hue-Flip Hammer (4f = 66.7ms)
function ImpactAndCamera.PlayComplementaryFlipHammer()
	ImpactAndCamera.RunImpactSequence({
		{ Frames = 4, Brightness = -0.40, Contrast = 1.0, Saturation = -3.2 },
	})
end

-- Preset C (#58): Live-3D Dual-Polarity Neg -> Pos 1-Bit (50ms -> 33ms, floor L < 125)
function ImpactAndCamera.PlayDualPolarityLiveOneBit()
	ImpactAndCamera.RunImpactSequence({
		{ Frames = 3, Brightness = 0.12, Contrast = -10, Saturation = -1 },
		{ Frames = 2, Brightness = -0.05, Contrast = 10, Saturation = -1 },
	})
end

-- Preset D (#47): 14-Frame Asymmetric 1-Bit Strobe (2B->4W->2B->1W->1N->4W)
function ImpactAndCamera.PlayFourteenFrameStrobe(onRelease: (() -> ())?)
	local B = { Brightness = -0.35, Contrast = 50, Saturation = -1 }
	local W = { Brightness = 0.45, Contrast = -50, Saturation = -1 }
	local N = { Brightness = 0, Contrast = 0, Saturation = 0 }
	ImpactAndCamera.RunImpactSequence({
		{ Frames = 2, Brightness = B.Brightness, Contrast = B.Contrast, Saturation = B.Saturation },
		{ Frames = 4, Brightness = W.Brightness, Contrast = W.Contrast, Saturation = W.Saturation },
		{ Frames = 2, Brightness = B.Brightness, Contrast = B.Contrast, Saturation = B.Saturation },
		{ Frames = 1, Brightness = W.Brightness, Contrast = W.Contrast, Saturation = W.Saturation },
		{ Frames = 1, Brightness = N.Brightness, Contrast = N.Contrast, Saturation = N.Saturation },
		{ Frames = 4, Brightness = W.Brightness, Contrast = W.Contrast, Saturation = W.Saturation },
	}, onRelease)
end

-- Preset E (#38): Two-Beat Solar-Black Air Smash (50ms whiteout -> 60ms blue-crush -> 100ms recovery)
function ImpactAndCamera.PlaySolarBlackSmash()
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "VFX_SolarSmashCC"
	cc.Brightness = 0.85
	cc.Contrast = 0.25
	cc.Saturation = -0.35
	cc.Parent = Lighting

	task.spawn(function()
		stepFrames(3) -- 50ms whiteout
		cc.TintColor = Color3.fromRGB(255, 235, 30)
		cc.Contrast = 2.2
		cc.Saturation = 1.8
		cc.Brightness = -0.08
		stepFrames(4) -- ~67ms blue-starved solar-black
		local recover = TweenService:Create(cc, TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Brightness = 0,
			Contrast = 0,
			Saturation = 0,
			TintColor = Color3.new(1, 1, 1),
		})
		recover:Play()
		recover.Completed:Wait()
		cc:Destroy()
	end)
end

-- Camera FOV Rubber-Band (#07, #21): Charge narrow -> Explosive wide -> Quint.Out settle
function ImpactAndCamera.PlayFovKick(camera: Camera, kickDelta: number, snapDuration: number, settleDuration: number)
	local baseFov = camera.FieldOfView
	local targetFov = math.clamp(baseFov + kickDelta, 48, 118)
	local kickTween = TweenService:Create(
		camera,
		TweenInfo.new(snapDuration, Enum.EasingStyle.Expo, Enum.EasingDirection.Out),
		{ FieldOfView = targetFov }
	)
	local settleTween = TweenService:Create(
		camera,
		TweenInfo.new(settleDuration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ FieldOfView = baseFov }
	)
	kickTween:Play()
	kickTween.Completed:Connect(function()
		settleTween:Play()
	end)
end

-- Damped High-Frequency Micro Camera Shake (non-destructive CFrame offset on BindToRenderStep)
function ImpactAndCamera.PlayMicroShake(camera: Camera, amplitude: number, rollDeg: number, duration: number)
	local tag = "VFX_MicroShake_" .. tostring(math.floor(os.clock() * 10000))
	local startTime = os.clock()
	local seedX = math.random() * 100
	local seedY = math.random() * 100
	local seedR = math.random() * 100

	RunService:BindToRenderStep(tag, Enum.RenderPriority.Camera.Value + 5, function()
		local elapsed = os.clock() - startTime
		local alpha = elapsed / duration
		if alpha >= 1 then
			RunService:UnbindFromRenderStep(tag)
			return
		end
		local decay = (1 - alpha) ^ 2
		local t = elapsed * 42
		local ox = (math.noise(t, seedX) * 2) * amplitude * decay
		local oy = (math.noise(t, seedY) * 2) * amplitude * decay
		local rz = math.rad((math.noise(t, seedR) * 2) * rollDeg * decay)
		camera.CFrame = camera.CFrame * CFrame.new(ox, oy, 0) * CFrame.Angles(0, 0, rz)
	end)
end

return ImpactAndCamera
```

---

## 4. Camera Choreography Rules

- **Anticipation Pull-In (`#07`):** Narrow `FieldOfView` by `-6°` to `-10°` (`70 -> 62`) during the Compression/Silence beat so the climax kick (`62 -> 82..118`) has double the visual expansion range.
- **Distance-Attenuated Micro-Shake:** Scale shake `amplitude` by `math.clamp(1 - dist / maxRadius, 0, 1)^2` so distant observers never get motion sick. Keep M1 melee shakes subtle (`amplitude = 0.25–0.5`, `roll = 1–2°`, `0.12–0.18s`); reserve `amplitude = 1.2–2.5`, `roll = 4–8°`, `0.25–0.55s` for ultimates (`#50 S10/S14`, `#41`).
- **Frustum Grazing (`#50 S18`, `#13 B8`, `#39`):** Letting `15–25%` of low-opacity haze, bubbles, or a `Trans = 0.55–0.75` amber jet brush past the camera lens creates extreme 3D depth without blinding the player. Keep the central `52%` of the viewport clear on camera-space shatter/border rigs (`#13 B3b/B8`).

---

## 5. The 4-Tier Staggered Dissipation Schedule

Never let a skill "blink out" all at once. Use this exact decay ladder (and invert Tier 2 vs Tier 4 for Cursed/Void skills so black wounds outlive neon glow):

1. **Tier 1 (`50–250ms`) — Peak Energy Cutoff:** 16-pt starbursts, white cores, 3D cut-lines (`0.15–0.28s`), impact frames, muzzle glints.
2. **Tier 2 (`250–750ms`) — Kinetic Geometry Peel:** Crescents, beam columns, lightning webs, coaxial Mach hoops, inner flash domes. Cutting fire/beam early unveils hidden runes or impaled props (`#50 S09/S12/S18`).
3. **Tier 3 (`0.7–1.8s`) — Thermal & Physical Ground Settle:**
   - **2-Layer Cooling Decals (`#11`, `#12`, `#13 A1`, `#29`, `#40C`, `#58`):** Emissive `SurfaceGui` lava/frost/lightning veins cool and vanish `0.5–0.9s` **before** the underlying `LE = 0` black crack/scorch `Decal`.
   - **Crater & Slab Sink:** Pop slabs upward in `60–140ms` (`Back.Out`), hold `1.4–3.8s`, then sink downward (`Quad.In`, `0.35–0.80s`) before `Destroy()`.
4. **Tier 4 (`1.2–3.5s+`) — Atmospheric Tail & Signature Residue:** High-`Drag` (`4.0–6.5`) bokeh sparks, 6-pt drifting snowflakes (`#12`, `#56`, `#65`), charcoal soot (`#35`, `#40C`), bare counter-rotating portal rings (`#13 A5`, `#60F`), persistent black spatial scars (`#23`, `#43`), lingering crimson eyes (`#13 B13`), or high-arc ballistic rocks raining back into frame (`Vy = 55–95`).
