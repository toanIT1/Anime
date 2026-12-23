# Color, Luminance, Bloom & Dark-Contrast Science

Distilled from pixel-level RGB, luminance, and `BloomEffect` diagnostics across `Videos #01–#73`. In Roblox's HDR lighting pipeline, amateur VFX fails from **uncontrolled additive whiteout**, **salmon-clipped reds**, **muddy olive yellows**, and **daylight invisibility**.

---

## 1. High-Threshold Bloom & Luminance Budgets

Roblox `BloomEffect` triggers whenever a surface or particle's HDR radiance (`RGB * Brightness`, accumulated under `LightEmission > 0`) exceeds `Bloom.Threshold`.

### Studio `Lighting.BloomEffect` Baseline
- **Night / Dark Arena (`L_bg < 60`):** `Threshold = 0.85–1.10`, `Intensity = 0.6–1.2`, `Size = 24–36`.
- **Daylight / Overcast Arena (`L_bg >= 110`):** `Threshold = 1.20–1.50`, `Intensity = 0.15–0.45`, `Size = 20–28` (`#06`, `#24`, `#63`, `#65`).

### Bright-Pixel (`> 240` Luma) Area Budgets
| VFX Tier | Target `hi > 240` Screen Area | Reference Proof |
| :--- | :--- | :--- |
| **Idle UI / Velvet Barrier / Horror Dread** | **`0.0%`** (strictly clamped below white) | `#32`, `#50 S15`, `#59A` |
| **Body Aura / Ambient Loop / Arrow Rain** | `0.2% – 3.0%` | `#28`, `#39`, `#60F-II`, `#72` |
| **PvP Block / Basic Hit / Parry Hierarchy** | Block `2.3%` -> Perfect Block `7.9%` -> Basic `23%` (small ROI) -> Parry `33%` (peak ROI) | `#27` |
| **Standard Skill Climax (AAA Discipline)** | `0.9% – 12.0%` (crisp core, saturated midtone) | `#17` (`0.9%` vs `#16`'s muddy `25.2%`), `#48` (`< 3.4%`), `#61` (`11.6%`) |
| **Ultimate / Nuke Peak** | `15% – 50%` **ONLY** when sliced by `>= 14%` dark-rim wedges or `Z=+1.2` `LE=0` shards | `#15`, `#36`, `#50 S10` (`14.2%` `#462E7D` wedges), `#66` |
| **Impact Frame / Swap Curtain (`33–283ms`)** | `60% – 98%` (transient only!) | `#21`, `#47`, `#54`, `#66` |

---

## 2. Four Mathematical Color Laws

### Law 1 — Zero-Third-Channel Lock (`3rd-Channel Lock`, `#60A–H`)
When `10–12` additive particles stack, even a tiny `0.15` value in the opposing RGB channel sums to `1.8`, clipping the entire cluster to featureless white.
- **Fix:** Force the 3rd channel to **`0` (or `<= 4/255`)**:
  - **Electric Cyan (`R = 0`):** `#18E4E6` -> `#0BA5F4` -> `#0235BF` (`0%` white at 10+ overlaps, `#60A`).
  - **Molten Fire / Solar (`B = 0`):** `#F9D714` -> `#F2B00D` -> `#B21A09` (`#60B/C`).
  - **Divine Gold (`B = 0..87` + `G/R >= 0.82`):** `#FBEF57` -> `#E4D316` -> `#8C740D` (`0.3%` white at **`12×` overlap**, `#60F-II`).
  - **Cyber Magenta (`G = 0`):** `#DE18F8` / `#FD61EA` -> `#990D8F` (`#60G`, `#50 S21`).
  - **Toxic Acid (`B = 4`):** `#ECFC04` -> `#3AD01C` -> `#1E5B15` (`#59B`, `#50 S08`).
- **Payoff:** Because `0 + 0 + 0 = 0`, pure `#FFFFFF` stays mathematically reserved for **cross-element fusion** (`#60D`) or razor 4-pt glints!

### Law 2 — Anti-Salmon Crimson Cap (`#03`, `#07`, `#22A`, `#27`, `#29`, `#50 S15`)
Overlapping `LE = 1.0` red rapidly clips R past 1.0 while bleeding G/B into **pastel pink / salmon**.
- Clamp crimson/blood/cursed smoke & aura rays to **`LE = 0.20–0.65`** (`#22A`: `LE = 0.25–0.45`, `#03`: `LE = 0.65`, `#50 S15` horror: `LE = 0.05–0.20`).
- Keep `LE = 1.0` strictly on razor white-pink cores (`#FFE8F0`) or hairline edges, and pair with `LE = 0` pitch-black ink slashes.
- On demonic crimson cuts (`#23`), shift hot shoulders toward **rose-magenta `RGB(242, 73, 121)`** instead of orange so blood/demon energy never reads as fire.

### Law 3 — Thermal Shadow Hue-Shift vs Divine Gold `G/R >= 0.82` (`#50 S02/S12`, `#60F`)
Never create a `ColorSequence` by linearly multiplying a bright yellow by `0.5` — equal `R == G` darkens into sickly **olive mud (`#ADAD5C`)** (`#50 S02` rated `5.5/10`).
- **Thermal Fire / Solar (`#50 S12`, `#60C`):** Shift hue aggressively toward red as brightness falls (`#FFFB4A [G/R=0.98]` -> `#FA9E2E [0.63]` -> `#B21A09 [0.15]` -> `#380502`), targeting a crisp **`1:1:1` Core : Mid : Rim** area balance.
- **Divine / Celestial Gold (`#24`, `#50 S09`, `#60F`):** Lock **`G / R >= 0.82`** down into antique bronze (`#FBEF57 [0.95]` -> `#E4D316 [0.93]` -> `#8C740D [0.83]` or `#FDF8CB` -> `#C8A95F` -> `#5B461C`), preserving regal gold without turning orange or olive.

### Law 4 — 95/5 Contact Accent & 90/10 Semantic Combat Economy (`#13`, `#19`, `#27`, `#43`)
- **95/5 Contact Accent:** Reserve `3–10%` of an opposing/bridge hue **strictly at impact contact or focal landmarks** (`#FF8818` steel clash inside `#1EA8FF` ocean slash `#13 B3a`; `#FF1166` eyes inside cyan Kitsune `#13 B13`; `#A54DEF` distal `15–20%` spear tips on cyan `#43`; `#C84BFF` plasma inside molten slam `#06`). Never do equal `33/33/33` three-hue splits.
- **90/10 Semantic Combat Economy (`#19`, `#27`):** Keep base M1 impacts 90% achromatic black/white (`#050824` / `#FDFDFD`) so gameplay-critical states read in `< 50ms`: **Block** = low-glare grey/ice shield (`hi=2.3%`), **Perfect Block** = violet reveal (`7.9%`), **Block Break** = coral crack web (`1.9%`), **Blade Clash** = hollow gold spark spray (`8%`), **Parry** = apex gold cross-star (`33%`), **Flesh/Sword Cut** = `LE = 0` subtractive crimson (`0%` glow!).

---

## 3. The 5 Dark-Contrast Anchor Roles (Zero-Emission Law)

Additive glow has **zero structural weight** without an `LE = 0` dark counterpart. Deploy at least one of these 5 proven roles on every skill:

| Role | Name | Exact Roblox Setup | Proven Sources |
| :--- | :--- | :--- | :--- |
| **Role 1** | **`1.3×` Ink-Backing Clone** | Clone your bright spike/flame `ParticleEmitter`: set `Color = RGB(4,5,10)`, `LE = 0`, `LI = 0`, `Brightness = 1`, `ZOffset = core.Z - 1.5`, `Size` keypoints `× 1.35`, `Speed × 1.28`. Emit both simultaneously for instant MAPPA/Trigger cel-ink borders. | `#13 B12` |
| **Role 2** | **Alternating Black Bloom-Dividers** | Interleave odd `SmoothPlastic RGB(4,8,6)` rings/coils between even `Neon` coils (`40%` dark spacing) so consecutive rings never merge into a blurred blob. | `#13 B9`, `#40B` |
| **Role 3** | **`85/15` Matte Body + Neon Spine / Outrunning Ink** | Make `85%` of a crescent/blade `SmoothPlastic RGB(3,8,28)` (`DoubleSided=true`) with a `10–15%` inset `Neon` spine; on hit-sparks, fire `LE=0` matte-black needles **`+25%` faster** than glow needles so dark silhouettes frame the burst perimeter. | `#13 B3a/B5`, `#71` |
| **Role 4** | **Foreground Eclipse Stencil / Dark Cavity Backing** | Place an `LE = 0, LI = 0` black disc at `Z = +0.5..+1.0` in front of an additive ring (`#26`, `#46`, `#52`, `#60E`) for black-hole/cursed cores, OR place `#141224 LE=0` at `Z = -0.15` behind an additive crest (`#70`) to punch through noisy backgrounds. | `#26`, `#46`, `#52`, `#60E`, `#70` |
| **Role 5** | **`80/20` Smoke Sandwich & `Z=+1.2` Anti-Whiteout Shards** | Cradle bright fire (`Z = +1`) with `LE = 0` cel black smoke (`80%` behind at `Z = -1`, `20%` curling in front at `Z = +2`, `Lifetime = 2×` core!). During `> 70%` whiteouts, fire `LE = 0` dark shards at `Z = +1.2..+1.5` directly across the bloom. | `#13 B14a`, `#15`, `#18B`, `#20`, `#36` |

---

## 4. Daylight Contrast Bracketing (`L_bg > 120`)

Bright midday/overcast skies destroy additive pastel effects (`#50 S22` had only `0.18%` rim visibility vs `#50 S20`'s `33.1%`). Whenever `ClockTime` is between `7` and `17`, apply **Daylight Bracketing**:
1. **Cel-Clamping (`#24`, `#63`):** Cap broad cel arcs at `B <= 166` (`#FEFCA6`, `#FDF8CB`) with `Bloom.Threshold >= 1.2`; never wash whole crescents to `#FFFFFF`.
2. **Pre-Inked `LE=0, LI=0` Sprites (`#07`, `#13 A2`, `#64 C03`):** Bake `2–6px` `#000000` ink borders onto sprites/beams and disable `LightEmission` and `LightInfluence` so sunlight cannot wash out saturated cel flat fills.
3. **Daylight Inversion (`#31`, `#40B/C`, `#50 S20`):** Flip hero geometry dark! Use matte `#202455` hoops, `#151D24` interleaved ink rings, or expanding `LE = 0` dark shock shells that actively pull bright sky luminance downward (`L 168 -> 114`).
4. **Parabolic Matte Rock Halo (`#20`, `#53`):** Eject `22–35` `LE = 0` charcoal rocks/pebbles (`RGB(26, 26, 30)`..`(35, 42, 54)`). Verified by `#20`'s Day/Night A/B test: `< 0.5%` pixel area delivers `90%` of daylight silhouette scale!
5. **Baked Dark Crevices + `CastShadow = true` (`#63`, `#69`):** Give daylight ice/crystal meshes baked `#172847` dark crevices under a `1.04×` transient `Neon` shell, and enable `CastShadow = true` on solid cel slashes to anchor 3D tilt onto the ground.
6. **Low-`LE` Contoured Liquid/Fog (`#12`, `#54`, `#65`):** Keep daytime frost/emerald painterly flipbooks at `LE = 0.15–0.35` with dark borders, reserving `LE = 1.0` exclusively for narrow high-`Squash` `#FFF` spikes.

---

## 5. Master Elemental & Custom-Theme Palette Transfer Table

Use this lookup to transfer exact AAA luminance discipline into **any** elemental or custom theme:

| Theme / Element | Hot Core (`LE=1` or Unlit-HDR) | Saturated Midtone (`LE` & `B`) | Dark Anchor (`LE=0`) | Bridge / Contact Accent (`<= 8%`) | Verified Sources |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Solar / Thermal Fire** | `#FFFB4A` / `#FEFDCB` (`B=74` max, `B=6..10`) | `#FA9E2E` -> `#FF5B0D` (`LE=0.50–0.85, B=3..5`) | `#181212` soot + `#380502` char | `#C84BFF` plasma (`#06`) or `#38BDF8` telegraph (`#13 A2`) | `#06`, `#11`, `#50 S12`, `#55`, `#60C` |
| **Cel-Shaded Anime Fire** | `#FFF8C4` (`LE=0, LI=0, B=1.6..2.0`) | `#FF6A00` -> `#FF1C0A` (`LE=0, LI=0`, 3px black rim) | `#0A0608` cel-ink smoke | `#FF1F8F` Blood Art (`LE=0.65`) | `#07`, `#13 A2/A4` |
| **Divine / Holy Gold** | `#FBEF57` / `#FDF8CB` (`B=5..8`) | `#E4D316` -> `#C8A95F` (`G/R >= 0.82`, `LE=0.85`) | `#040203` sumi ink + `#8C740D` bronze | `#CDDEFF` cool silver crescent (`#60H`) | `#24`, `#50 S09`, `#60F/H` |
| **Storm / Orbital Lightning** | `#F1FCFE` / `#BDFDFD` (`B=8..14`) | `#506CAC` storm cobalt OR `#29A3E8` (`LE=0.85`) | `#141820` basalt + `#18181E` ink torus | `#D587FC` violet streamer (`#61`) or `#3C99AB` cooling arch | `#20`, `#33`, `#48`, `#57`, `#61` |
| **Dark Thunder / Cursed Ink** | `#DBFEFE` / `#F2FEFF` (`B=8..12`) | `#419EFC` -> `#243061` (`LE=0.85`) | `#07090E` (`39%` ink web!) + `#050508` | `#FFE066` gold rail (`#21`) | `#01`, `#49`, `#64 C03` |
| **Daylight Cryo / Glacier** | `#E4FCFF` / `#F9FFFF` (`B=4..8`, spikes only) | `#5B84D6` -> `#00B4FF` (`LE=0.35–0.85`) | `#172847` crevices + `#2A4D6E` frosted shadow | `#FFFFFF` 6-pt snowflakes (`LE=0.85`) | `#12`, `#56`, `#65`, `#69` |
| **Hydro / Deep Ocean** | `#CCF6FF` / `#95FDFF` (ration `<= 2%`) | `#1EA8FF` -> `#0F70F5` (`LE=0.55–0.70` bubbles!) | `#03081C` navy `85%` crescent + `#020B24` | `#FF8818` `5%` steel clash spark | `#13 B3a/B6`, `#39` |
| **Crimson Haki / Demon Blood** | `#FFE8F0` / `#FFF` (razor core only) | `#FF0E2A` / `#C91822` (**`LE=0.25–0.65`!**) | `#050508` void + `#5A000C` rim | `#F24979` rose-magenta shoulder (`#23`) | `#03`, `#04`, `#22A`, `#23`, `#50 S15` |
| **Hollow Purple / Cosmic Void** | `#FDFBFD` / `#FFF9FF` (`<= 2%` disciplined) | `#A855F7` -> `#695EFE` -> `#3044FF` (`LE=0.85`) | `#050208` / `#000011` event horizon + `#000243` | `#FF88B8` `15%` warm rose nebula (`#18C`) | `#17`, `#18C`, `#25`, `#44`, `#46`, `#47`, `#52` |
| **Toxic Acid / Emerald Wind** | `#ECFC04` (`B=4` acid!) OR `#E8FFF0` | `#3AD01C` / `#32E370` -> `#147056` (`LE=0.5–0.9`) | `#05180E` / `#0C1410` (`Z=+1.2` shards) | `#5CB87D` painterly dark-bordered liquid (`#54`) | `#13 A8/B9`, `#15`, `#18B`, `#50 S08`, `#54`, `#59B` |
| **Cyber-Tech / Holo Matrix** | `#EBF6FE` / `#FFFBFF` (salvo/boot only!) | `#23D8FF` (`R=0`) & `#DE18F8` (`G=0`, `LE=0.85`) | `#05030D` blackout + `#163852` standby slate | `#FDF3AA` amber glitch bolts (`#58`) | `#32`, `#58`, `#60G`, `#64 C11/14/15` |
| **Compressed Air / Monochrome** | `#F3F4FA` (`LE=0.6–0.9`) | `#968298` / `#DCE4F0` (`LE=0.25–0.45`, `Glass` ball) | `#050408` ink rays + `#788091` matte stripes | `#52956E` emerald telegraph (`#41`) or `#FDA50A` bow-arcs (`#38`) | `#38`, `#40A`, `#41`, `#50 S24` |

### Transfer Recipe for Brand-New Unseen Themes
To derive a palette for **any arbitrary concept** (e.g., *Porcelain Sakura-Bone*, *Liquid Mercury*, *Honeycomb Clockwork*):
1. Pick **1 Primary Midtone Hue** (set its weakest RGB channel to `0–15` if high-overlap additive).
2. Derive **Hot Core** by raising luminance to `0.90–0.98` while keeping `15–25%` tint of the primary hue (avoid sterile `#FFFFFF` except on `1–2%` glints).
3. Derive **Dark Anchor** by dropping luminance to `0.02–0.12` at `LE = 0` (`SmoothPlastic` / `Slate` / dark ink particle) shifted `15–30°` cooler (or bronze `G/R >= 0.82` for gold).
4. Pick **1 Bridge/Contact Accent** (`<= 8%` area) `120–180°` away on the color wheel, applied exclusively to contact sparks, focal eyes, or a `150ms` telegraph flip.

---

## 6. Production `--!strict` Palette & `1.3×` Ink-Backing Helper

```luau
--!strict
-- Universal 3-Tier Theme & 1.3x Ink-Backing Generator (#13 B12, #60, #73)

export type VfxTheme = {
	Core: Color3,
	Mid: Color3,
	Rim: Color3,
	DarkAnchor: Color3,
	ContactAccent: Color3,
	MidLightEmission: number, -- clamp 0.25..0.65 for crimson/blood, 0.45..0.60 for curl fire, 0.85..1.0 for plasma
	CoreBrightness: number,
}

local PaletteTools = {}

-- Generates a 3-stop ColorSequence obeying thermal/value hierarchy without muddy linear grey.
function PaletteTools.BuildEnergySequence(theme: VfxTheme): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0.0, theme.Core),
		ColorSequenceKeypoint.new(0.35, theme.Mid),
		ColorSequenceKeypoint.new(1.0, theme.Rim),
	})
end

-- Role 1 (#13 B12): Clones any ParticleEmitter into an instant 1.3x matte-black cel-ink outline.
function PaletteTools.AttachInkBackingClone(
	coreEmitter: ParticleEmitter,
	inkColor: Color3?,
	sizeMultiplier: number?,
	speedMultiplier: number?
): ParticleEmitter
	local sMult = sizeMultiplier or 1.35
	local vMult = speedMultiplier or 1.28

	local ink = coreEmitter:Clone()
	ink.Name = coreEmitter.Name .. "_InkBacking"
	ink.Color = ColorSequence.new(inkColor or Color3.fromRGB(5, 5, 10))
	ink.LightEmission = 0
	ink.LightInfluence = 0
	ink.Brightness = 1
	ink.ZOffset = coreEmitter.ZOffset - 1.5
	ink.Speed = NumberRange.new(coreEmitter.Speed.Min * vMult, coreEmitter.Speed.Max * vMult)

	local scaledKeypoints: { NumberSequenceKeypoint } = {}
	for _, kp in coreEmitter.Size.Keypoints do
		table.insert(
			scaledKeypoints,
			NumberSequenceKeypoint.new(kp.Time, kp.Value * sMult, kp.Envelope * sMult)
		)
	end
	ink.Size = NumberSequence.new(scaledKeypoints)
	ink.Parent = coreEmitter.Parent
	return ink
end

-- Unlit-HDR Alpha Configuration (#73): glowing core past Bloom.Threshold with zero additive whiteout.
function PaletteTools.ConfigureUnlitHdrSparkle(emitter: ParticleEmitter, color: Color3, brightness: number?)
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0
	emitter.LightInfluence = 0
	emitter.Brightness = brightness or 10
end

return PaletteTools
```
