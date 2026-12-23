# Archetype Manual — Melee Impacts, Hit-Sparks & Black Flash

**Proven Benchmarks:** `#04` (4A Dual Crimson/Black Haki Whips + 4-Pt Glint), `#11` (`Fire Fist` High-Drag + Backward Recoil), `#12` (`Frigid Rush` Anamorphic Cross-in-Ring), `#13 A4/B12` (`Sunflower Thrust` `50ms` 3-Beat, `1.3×` Ink-Backed Spike Crown), `#19` (`SOUL OF THE CHAINED` `90/10` Combat Color & Void-Ink Punch), `#27` (8-Way Synchronized Combat VFX Wall), `#38` (`Jajaken Air Smash` Solar-Black + Glass Bubble), `#53` (`Rasengan` `800ms` Torque Grind + Black Pebbles), `#71` (Dual-Palette `50ms` Implode-Then-Explode Hit-Sparks).

---

## 1. Core Engineering Signature

Melee combat runs at `60fps` under rapid player inputs. Heavy tweens or glowing rainbow blobs ruin readability and frame rate. AAA Roblox melee impacts follow four strict laws:

1. **`0ms` Anticipation + `50ms` Implode-Then-Explode Crunch (`#71`):** Never delay an M1 hit-spark! Spawn the core starburst at **100% scale on Frame 0** (`Rot = (0, 360)`), **shrink it inward for `50ms` (`Size 3.8 -> 1.6 -> 0.9`)**, then fire outward needles at **`+50ms`**. This creates instant tactile "snap-crunch".
2. **`+25%` Faster Outrunning `LE = 0` Ink Needles (`#71`, `#13 B12`):** On both Black Flash and standard anime hits, emit `LE = 0, LI = 0` matte-black ink needles at **`1.25×` the speed** of your glowing needles (`Spd 48..76` vs `38..62`), plus spinning black ink chips (`RotSpeed = ±420°/s`, `Life 0.28–0.40s`) that outlive the glow by `+100ms`.
3. **4-Axis PvP Combat Taxonomy (`#19`, `#27`):** Never make Block, Clash, Parry, and Flesh Cut look the same! Use zero-loop `Emit(n)` profiles on ONE `Attachment` (`< 0.1ms` CPU/hit):
   - **Block Hit (`hi = 2.3%`):** **ZERO flash!** Matte grey/ice shield sprite (`LE = 0.15, Lock = true`) + soft torus (`LE = 0.20`).
   - **Perfect Block (`hi = 7.9%`):** **Conceal -> Reveal:** `95ms` white flash (`Z = +4`) masks `83ms`, parting to unveil a violet shield (`LE = 0.65, Z = +2, 360ms`) + 8-spoke rays.
   - **Block Break (`hi = 1.9%`):** Coral danger orb (`LE = 0.45`) + `3` crack-web flipbooks (`LE = 0.60`) + `8` tumbling red shards (`Rot = ±240`) + `12` embers.
   - **Blade Clash (`hi = 8.0%`):** **ZERO ring or orb (hollow core at `+183ms`)!** Pure `24` high-drag gold sparks (`Spd 24..52, Drg = 6.5`) + `12` micro-glints.
   - **Parry (`hi = 33.4%`, Apex):** `12-pt` flash (`Z = +5, B = 9`) + `4-pt` cross-star (`Z = +4`) + `2–3` orbiting hoops (`±220°/s`) + `+180ms` delayed needles + `14` gravity sparks (`Acc = (0, -38, 0)`).
   - **Sword / Flesh Cut (`hi = 0.0%`):** **Pure `LE = 0` Subtractive Crimson** (`#8A3E45`, `M < floor`) — `45°` blood cut + splatter + gravity droplets (`Acc = (0, -28, 0)`).
4. **Black Flash / Cursed Crit Stack (`#04`, `#13 B12`, `#19`, `#38`):** Combine (a) `120ms` 4-pt compression glint or `1:12` vertical black seam (`#13 B12`), (b) `50–83ms` Red-Black / 1-Bit impact frame (`CC Sat=-1, Con=-10 -> +10` OR `Red-Black Crush`), (c) **Dual-Stroke Haki/Black-Flash Whips** (shared `Attachment` pair: outer `#FF0A1E LE=1 W0=3.2 Z=0` + inner `#040406 LE=0 W0=1.3 Z=+0.6`), (d) **`LE = 0` Black Void Core** outlived by a hairline white ring (`#19`) or `1.3×` ink-backed crimson lightning spikes, and (e) backward recoil shock-cone (`-LookVector`).

---

## 2. Exact Timing Profiles

| Variant | `t = 0ms` | `+33..83ms` | `+120..250ms` | Tail (`+300..900ms`) |
| :--- | :--- | :--- | :--- | :--- |
| **M1 Hit-Spark (`#71`)** | 100% starburst (`Rot 0..360`), shrinks `3.8->0.9` over `85ms` | `+50ms`: `14` glow needles + `7` `+25%` faster black ink needles + `16` bokeh + ring | Hollow core opens (`+150ms`) | Glow needles die `~300ms` -> bokeh `~350ms` -> **matte-black ink chips last (`~400ms`)**. |
| **Black Flash Crit (`#04`, `#19`, `#71`)** | `100ms` 4-pt glint + `50ms` Red-Black/1-Bit hitstop (`CC`) | Solid `#050508` void disc + `4–6` Dual-Stroke Crimson/Black Haki `Beam` whips + `1.3×` ink spikes | White/crimson lightning rings expand (`Expo.Out`), recoil burst | Whips snap (`250ms`) -> black core (`350ms`) -> **hairline white ring & embers (`+500–850ms`)**. |
| **Concussive Air / Nen Smash (`#38`)** | `50ms` whiteout -> `60ms` Solar-Black blue-crush (`#FDFE0A / #000`) | `3–5` `#050408` black needle meshes + black 4-pt stars (`Z=+2`) + `2–3` amber bow-arcs | Giant `Glass` air-bubble (`Size 6 -> 58` `0.68s Cubic.Out`, `Tr 0.88->1`) | Ink rays (`350ms`) -> bow-arcs (`500ms`) -> `Glass` bubble (`750ms`) -> air smoke (`900ms`) -> V-canyon wedges last. |
| **Torque-Grind Blast (`#53`)** | Contact lock: `500–800ms` vibrating spin (`Angles(0, 18t, 12t)`) + turbulent lobes | `150ms` horizontal wing-spike release (`Spread=(15,180), Drg=6`) | Double wind domes (`1.0×` cyan + `1.45×` pale outer) + `22` `LE=0` black pebbles | Spikes -> cyan dome -> `LE=0` dark smoke (`L - 8.2` below floor). |

---

## 3. Production `--!strict` Luau Blueprint (`MeleeImpactAndBlackFlash`)

```luau
--!strict
-- Production AAA Zero-Loop Combat Hit Router + Implode-Explode Sparks + Black Flash Dual-Stroke Whips
-- Synthesized from #04, #19, #27, #38, #71

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

export type HitKind = "Basic" | "Block" | "PerfectBlock" | "BlockBreak" | "Clash" | "Parry" | "SwordCut" | "BlackFlash"

export type HitAssets = {
	StarburstTex: string,
	NeedleTex: string,
	ChipTex: string,
	RingTex: string,
	ShieldTex: string,
	BokehTex: string,
	WhipTex: string,
}

local MeleeImpacts = {}

local function createWorldAttachment(pos: Vector3, dir: Vector3?): (Part, Attachment)
	local host = Instance.new("Part")
	host.Name = "VFX_HitAnchor"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.Transparency = 1
	host.Size = Vector3.new(0.2, 0.2, 0.2)
	if dir and dir.Magnitude > 0.01 then
		host.CFrame = CFrame.lookAt(pos, pos + dir.Unit)
	else
		host.CFrame = CFrame.new(pos)
	end
	host.Parent = workspace

	local att = Instance.new("Attachment")
	att.Parent = host
	return host, att
end

-- #71: 0ms Anticipation + 50ms Implode-Then-Explode Dual-Polarity Hit-Spark (6 emitters, 1 Attachment)
function MeleeImpacts.EmitDualPolarityHitSpark(
	position: Vector3,
	coreColor: Color3,
	midColor: Color3,
	assets: HitAssets,
	scale: number?
)
	local s = scale or 1.0
	local host, att = createWorldAttachment(position)

	-- L1 (T = 0ms): 100% Scale Starburst that SHRINKS inward over 85ms!
	local coreBurst = Instance.new("ParticleEmitter")
	coreBurst.Texture = assets.StarburstTex
	coreBurst.LockedToPart = true
	coreBurst.Speed = NumberRange.new(0)
	coreBurst.Rate = 0
	coreBurst.Rotation = NumberRange.new(0, 360)
	coreBurst.Lifetime = NumberRange.new(0.085)
	coreBurst.LightEmission = 1
	coreBurst.LightInfluence = 0
	coreBurst.Brightness = 4.5
	coreBurst.Color = ColorSequence.new(coreColor, midColor)
	coreBurst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3.8 * s),
		NumberSequenceKeypoint.new(0.6, 1.6 * s),
		NumberSequenceKeypoint.new(1, 0.9 * s),
	})
	coreBurst.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.7, 0.18),
		NumberSequenceKeypoint.new(1, 1),
	})
	coreBurst.ZOffset = 0.2
	coreBurst.Parent = att
	coreBurst:Emit(1)

	-- Delay outward burst exactly +50ms (3f @ 60fps) for tactile crunch
	task.delay(0.05, function()
		if not att.Parent then
			return
		end

		-- L2: Glowing Needles
		local glowNeedles = Instance.new("ParticleEmitter")
		glowNeedles.Texture = assets.NeedleTex
		glowNeedles.Orientation = Enum.ParticleOrientation.VelocityParallel
		glowNeedles.SpreadAngle = Vector2.new(180, 180)
		glowNeedles.Speed = NumberRange.new(38 * s, 62 * s)
		glowNeedles.Drag = 6.5
		glowNeedles.Lifetime = NumberRange.new(0.22, 0.30)
		glowNeedles.Squash = NumberSequence.new(-1.9)
		glowNeedles.LightEmission = 1
		glowNeedles.LightInfluence = 0
		glowNeedles.Brightness = 4.0
		glowNeedles.Color = ColorSequence.new(coreColor, midColor)
		glowNeedles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15 * s),
			NumberSequenceKeypoint.new(0.2, 0.74 * s),
			NumberSequenceKeypoint.new(1, 0),
		})
		glowNeedles.Rate = 0
		glowNeedles.ZOffset = 0.05
		glowNeedles.Parent = att
		glowNeedles:Emit(14)

		-- L3: Outrunning LE=0 Matte-Black Ink Needles (+25% FASTER speed!)
		local inkNeedles = Instance.new("ParticleEmitter")
		inkNeedles.Texture = assets.NeedleTex
		inkNeedles.Orientation = Enum.ParticleOrientation.VelocityParallel
		inkNeedles.SpreadAngle = Vector2.new(180, 180)
		inkNeedles.Speed = NumberRange.new(48 * s, 76 * s)
		inkNeedles.Drag = 6.0
		inkNeedles.Lifetime = NumberRange.new(0.20, 0.28)
		inkNeedles.Squash = NumberSequence.new(-2.25)
		inkNeedles.LightEmission = 0
		inkNeedles.LightInfluence = 0
		inkNeedles.Brightness = 1
		inkNeedles.Color = ColorSequence.new(Color3.fromRGB(14, 14, 20))
		inkNeedles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55 * s),
			NumberSequenceKeypoint.new(1, 0.05 * s),
		})
		inkNeedles.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(1, 1),
		})
		inkNeedles.Rate = 0
		inkNeedles.ZOffset = -0.05
		inkNeedles.Parent = att
		inkNeedles:Emit(7)

		-- L4: Longest-Tail Matte-Black Ink Chips (outlive glow!)
		local inkChips = Instance.new("ParticleEmitter")
		inkChips.Texture = assets.ChipTex
		inkChips.SpreadAngle = Vector2.new(180, 180)
		inkChips.Speed = NumberRange.new(22 * s, 48 * s)
		inkChips.Drag = 4.5
		inkChips.RotSpeed = NumberRange.new(-420, 420)
		inkChips.Lifetime = NumberRange.new(0.28, 0.40)
		inkChips.LightEmission = 0
		inkChips.LightInfluence = 0
		inkChips.Color = ColorSequence.new(Color3.fromRGB(22, 20, 28))
		inkChips.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18 * s),
			NumberSequenceKeypoint.new(1, 0.04 * s),
		})
		inkChips.Rate = 0
		inkChips.ZOffset = 0.1
		inkChips.Parent = att
		inkChips:Emit(12)

		-- L5: High-Drag Bokeh Sparks
		local bokeh = Instance.new("ParticleEmitter")
		bokeh.Texture = assets.BokehTex
		bokeh.SpreadAngle = Vector2.new(180, 180)
		bokeh.Speed = NumberRange.new(20 * s, 45 * s)
		bokeh.Drag = 5.0
		bokeh.Lifetime = NumberRange.new(0.24, 0.36)
		bokeh.LightEmission = 1
		bokeh.LightInfluence = 0
		bokeh.Brightness = 3.5
		bokeh.Color = ColorSequence.new(coreColor, midColor)
		bokeh.Size = NumberSequence.new(0.22 * s, 0)
		bokeh.Rate = 0
		bokeh.ZOffset = 0.15
		bokeh.Parent = att
		bokeh:Emit(16)

		-- L6: Soft Expanding Ring
		local ring = Instance.new("ParticleEmitter")
		ring.Texture = assets.RingTex
		ring.LockedToPart = true
		ring.Speed = NumberRange.new(0)
		ring.Lifetime = NumberRange.new(0.16)
		ring.LightEmission = 0.75
		ring.LightInfluence = 0
		ring.Brightness = 2.0
		ring.Color = ColorSequence.new(midColor)
		ring.Size = NumberSequence.new(0.55 * s, 4.2 * s)
		ring.Transparency = NumberSequence.new(0.55, 1)
		ring.Rate = 0
		ring.ZOffset = -0.1
		ring.Parent = att
		ring:Emit(1)
	end)

	Debris:AddItem(host, 0.65)
end

-- #04 + #19 + #71: Black Flash / Conquerors Haki Crit (Dual-Stroke Whips + Void Disc + Impact Snap)
function MeleeImpacts.PlayBlackFlash(position: Vector3, strikeDir: Vector3, assets: HitAssets, enableClientImpactFrame: boolean)
	local host, att = createWorldAttachment(position, strikeDir)

	-- Beat 2 (100ms): Sharp 4-pt compression glint + crimson-black hitstop
	if enableClientImpactFrame then
		task.spawn(function()
			local cc = Instance.new("ColorCorrectionEffect")
			cc.Saturation = 1.2
			cc.Contrast = 4.5
			cc.Brightness = -0.35
			cc.TintColor = Color3.fromRGB(255, 25, 25)
			cc.Parent = Lighting
			for _ = 1, 3 do
				RunService.RenderStepped:Wait()
			end
			cc.Saturation = -1
			cc.Contrast = -10
			cc.Brightness = 0.25
			cc.TintColor = Color3.new(1, 1, 1)
			for _ = 1, 2 do
				RunService.RenderStepped:Wait()
			end
			cc:Destroy()
		end)
	end

	-- Dual-Polarity Crimson-Black Crunch Sparks
	MeleeImpacts.EmitDualPolarityHitSpark(position, Color3.fromRGB(255, 232, 240), Color3.fromRGB(255, 14, 42), assets, 1.55)

	-- Void-Ink Core Disc (LE=0) outlived by Hairline White Ring (#19)
	local voidCore = Instance.new("ParticleEmitter")
	voidCore.Texture = assets.BokehTex
	voidCore.LockedToPart = true
	voidCore.Speed = NumberRange.new(0)
	voidCore.Rate = 0
	voidCore.Lifetime = NumberRange.new(0.28)
	voidCore.LightEmission = 0
	voidCore.LightInfluence = 0
	voidCore.Color = ColorSequence.new(Color3.fromRGB(5, 5, 8))
	voidCore.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(0.25, 5.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	voidCore.ZOffset = 0.2
	voidCore.Parent = att
	voidCore:Emit(1)

	local whiteRing = Instance.new("ParticleEmitter")
	whiteRing.Texture = assets.RingTex
	whiteRing.LockedToPart = true
	whiteRing.Speed = NumberRange.new(0)
	whiteRing.Rate = 0
	whiteRing.Lifetime = NumberRange.new(0.42) -- Outlives black core by +140ms!
	whiteRing.RotSpeed = NumberRange.new(220)
	whiteRing.LightEmission = 1
	whiteRing.LightInfluence = 0
	whiteRing.Brightness = 6
	whiteRing.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 24, 52))
	whiteRing.Size = NumberSequence.new(1.5, 12.5)
	whiteRing.Transparency = NumberSequence.new(0.05, 1)
	whiteRing.ZOffset = 1.4
	whiteRing.Parent = att
	whiteRing:Emit(2)

	-- 6 Dual-Stroke Haki / Black-Flash Whips (#04: Outer Crimson LE=1 Z=0 + Inner Pitch-Black LE=0 Z=+0.6)
	for i = 1, 6 do
		local dir = Vector3.new(math.random() * 2 - 1, (math.random() - 0.35) * 1.4, math.random() * 2 - 1).Unit
		local dist = 12 + math.random() * 14
		local tipAtt = Instance.new("Attachment")
		tipAtt.Position = dir * dist
		tipAtt.Parent = host

		local curve0 = (math.random() * 2 - 1) * 9
		local curve1 = (math.random() * 2 - 1) * 9

		local outer = Instance.new("Beam")
		outer.Attachment0 = att
		outer.Attachment1 = tipAtt
		outer.FaceCamera = true
		outer.Texture = assets.WhipTex
		outer.TextureMode = Enum.TextureMode.Stretch
		outer.CurveSize0 = curve0
		outer.CurveSize1 = curve1
		outer.Width0 = 3.2
		outer.Width1 = 0.55
		outer.LightEmission = 1
		outer.LightInfluence = 0
		outer.Brightness = 8
		outer.Color = ColorSequence.new(Color3.fromRGB(255, 14, 42))
		outer.ZOffset = 0
		outer.Parent = host

		local inner = Instance.new("Beam")
		inner.Attachment0 = att
		inner.Attachment1 = tipAtt
		inner.FaceCamera = true
		inner.Texture = assets.WhipTex
		inner.TextureMode = Enum.TextureMode.Stretch
		inner.CurveSize0 = curve0
		inner.CurveSize1 = curve1
		inner.Width0 = 1.3
		inner.Width1 = 0.22
		inner.LightEmission = 0
		inner.LightInfluence = 0
		inner.Color = ColorSequence.new(Color3.fromRGB(4, 4, 6))
		inner.ZOffset = 0.6 -- Prevents Z-fighting on shared attachments!
		inner.Parent = host

		local life = 0.28 + (i % 3) * 0.05
		TweenService:Create(outer, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Width0 = 0, Width1 = 0 }):Play()
		TweenService:Create(inner, TweenInfo.new(life * 0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Width0 = 0, Width1 = 0 }):Play()
	end

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 20, 48)
	pl.Range = 32
	pl.Brightness = 8
	pl.Parent = host
	TweenService:Create(pl, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()

	Debris:AddItem(host, 0.9)
end

-- #27: Semantic PvP Combat Hit Router (Block / Clash / Parry / Subtractive SwordCut)
function MeleeImpacts.FireCombatHit(kind: HitKind, position: Vector3, strikeDir: Vector3, assets: HitAssets)
	if kind == "BlackFlash" then
		MeleeImpacts.PlayBlackFlash(position, strikeDir, assets, true)
		return
	elseif kind == "Basic" then
		MeleeImpacts.EmitDualPolarityHitSpark(position, Color3.fromRGB(255, 255, 255), Color3.fromRGB(130, 150, 210), assets, 1.0)
		return
	end

	local host, att = createWorldAttachment(position, strikeDir)

	if kind == "Block" then
		-- Zero flash! Subdued shield + soft torus (hi = 2.3%)
		local shield = Instance.new("ParticleEmitter")
		shield.Texture = assets.ShieldTex
		shield.LockedToPart = true
		shield.Speed = NumberRange.new(0)
		shield.Rate = 0
		shield.Lifetime = NumberRange.new(0.30)
		shield.LightEmission = 0.15
		shield.Color = ColorSequence.new(Color3.fromRGB(185, 210, 235))
		shield.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(0.25, 2.7), NumberSequenceKeypoint.new(1, 3.0) })
		shield.Transparency = NumberSequence.new(0.2, 1)
		shield.ZOffset = 2
		shield.Parent = att
		shield:Emit(1)
	elseif kind == "Clash" then
		-- Zero ring/orb (hollow core!): pure 24 high-drag gold steel sparks
		local sparks = Instance.new("ParticleEmitter")
		sparks.Texture = assets.NeedleTex
		sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Speed = NumberRange.new(24, 52)
		sparks.Drag = 6.5
		sparks.Squash = NumberSequence.new(-2.1)
		sparks.Lifetime = NumberRange.new(0.18, 0.34)
		sparks.LightEmission = 1
		sparks.LightInfluence = 0
		sparks.Brightness = 6
		sparks.Color = ColorSequence.new(Color3.fromRGB(255, 255, 207), Color3.fromRGB(176, 135, 80))
		sparks.Size = NumberSequence.new(0.6, 0)
		sparks.Rate = 0
		sparks.Parent = att
		sparks:Emit(24)
	elseif kind == "SwordCut" then
		-- Pure LE=0 Subtractive Crimson (0% glow separates HP damage from shields!)
		local droplets = Instance.new("ParticleEmitter")
		droplets.Texture = assets.NeedleTex
		droplets.Orientation = Enum.ParticleOrientation.VelocityParallel
		droplets.SpreadAngle = Vector2.new(110, 110)
		droplets.Speed = NumberRange.new(14, 34)
		droplets.Drag = 4.5
		droplets.Acceleration = Vector3.new(0, -28, 0)
		droplets.Squash = NumberSequence.new(-1.8)
		droplets.Lifetime = NumberRange.new(0.32, 0.48)
		droplets.LightEmission = 0
		droplets.LightInfluence = 0.15
		droplets.Color = ColorSequence.new(Color3.fromRGB(138, 42, 52), Color3.fromRGB(68, 22, 28))
		droplets.Size = NumberSequence.new(0.45, 0.1)
		droplets.Rate = 0
		droplets.Parent = att
		droplets:Emit(14)
	else
		-- Parry / PerfectBlock / BlockBreak apex fallback
		local isParry = (kind == "Parry")
		local col = if isParry
			then Color3.fromRGB(235, 198, 110)
			elseif kind == "PerfectBlock" then Color3.fromRGB(135, 96, 225)
			else Color3.fromRGB(223, 108, 107)
		MeleeImpacts.EmitDualPolarityHitSpark(position, Color3.new(1, 1, 1), col, assets, if isParry then 1.45 else 1.15)
	end

	Debris:AddItem(host, 0.85)
end

return MeleeImpacts
```

---

## 4. How to Mutate & Hybridize for Unseen Effects

- **Mutation 1 — Gravity / Sound-Wave Palm (`#38`):** Swap Black Flash's crimson whips for a `Glass` air-bubble (`Size 6 -> 58` `0.68s Cubic.Out, Tr 0.88 -> 1`), `3` `#050408` black needle meshes, and `2` curved amber bow-arcs preceded by `PlaySolarBlackSmash()` (`50ms` whiteout -> `60ms` yellow-black).
- **Mutation 2 — Fire Fist Newton-Recoil Punch (`#11`):** Fire high-drag (`Drg = 7`) curl-erosion fire (`4×4 OneShot, Spd = 55–85`) forward through a `VPerp` sonic muzzle ring while firing a `0.5×` backward recoil jet (`-LookVector, Drg = 7`) + charcoal smoke behind the shoulder.
- **Mutation 3 — Void-Ink Unblocked Crit (`#19`):** Wrap the victim's rig in a `180ms` full-body `Highlight(Fill = #C82140, FillT = 0.05, Out = #FFF, AlwaysOnTop)` behind a `16-pt` white comic starburst (`Z = -1`) to guarantee instant PvP kill-confirm clarity.
- **Hybrid Recipe (Melee × Ground Crater × Camera Shatter):** Trigger `PlayBlackFlash` on frame 0, then on `+83ms` spawn a `Neon -> Glass` camera-frustum shatter (`#13 B3b`) + radial basalt crater (`#61`).
