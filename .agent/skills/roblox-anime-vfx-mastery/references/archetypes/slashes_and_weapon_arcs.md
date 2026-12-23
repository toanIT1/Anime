# Archetype Manual — Slashes & Weapon Arcs

**Proven Benchmarks:** `#04` (Crimson Haki Crescents), `#05` (`BLUE DASHES` 3D Cut-Lines), `#06` (`Molten Slashes` Daylight Combo), `#07` (`Hinokami V2` Cel-Ink Trails), `#10` (`Purple Claws` 3-Trench Crimson -> Violet), `#13 A4/A8/B3a/B5/B12` (Sun Breathing, Emerald Yoru, `85/15` Ocean Arcs, Orthogonal Blitz), `#23` (3-Claw Spatial Scars), `#24` (`GOLDEN SLASHES` `33ms` Ink-Lead), `#26` (Vertical Plasma Black-Hole Wheel), `#31` (`Onigiri` Dash-Cut), `#37` (Boomerang Flaming Blades), `#58` (`Cyber Slash Combo` `375/167ms` Convergence), `#59D` (`FaceCamera=false` Twin-Rail Trail), `#63` (Daylight 4-Hit Orthogonal M1 Matrix).

---

## 1. Core Engineering Signature

Slashes fail when they look like **flat translucent bananas spinning on the same horizontal plane**. AAA Roblox slashes obey five laws:

1. **Orthogonal 4-Hit Plane Matrix & `<= 40%` Duty Cycle (`#63`):** Never repeat swing angles! Rotate every consecutive M1 hit across distinct planes (`0°` horizontal -> `+45°` rising diagonal -> `-15°` low spin -> `90°` vertical finisher at `1.65×` scale and `1.91×` screen area) with active slash duration `217–300ms` inside a `~740ms` cadence.
2. **3-State Painterly Erosion (`#63`, `#24`):** Replace uniform `Transparency 0 -> 1` fade with:
   - `0–50ms (3f)`: Frayed brush ignition (or `33ms` `LE=0` black sumi-ink pre-lead before gold ignites `#24`).
   - `50–117ms (4f)`: Solid cel crescent (`B <= 166` `#FEFCA6` in daylight + `CastShadow = true` to anchor 3D tilt!).
   - `117–260ms`: Inner-to-outer brush-cutout erosion (`6–8f` mask swap or tail -> tip wipe exposing black calligraphy) + `1–2` detached speed-ribbons offset `+0.3..+0.8` studs.
3. **`85/15` Shadow Crescent Pairing (`#13 B3a/B5`, `#04`):** Pair an `85%`-width matte dark crescent (`SmoothPlastic RGB(3,8,28), DoubleSided=true`) with a razor `10–15%` inset `Neon` spine so slashes remain sharp on **both** night and daylight skies.
4. **2Hz-Safe Spectral Cooling (`#26`):** On spammable slash waves, clear `hi > 220` glare within `< 283ms` while cooling the crescent across `Cyan -> Cobalt -> Royal Violet -> Dark Teal -> LE=0 Grey Steam`.
5. **Two-Material Persistent Spatial Scars (`#23`, `#13 A8`, `#43`):** Don't let heavy slashes vanish at `300ms`. Leave co-located `Beam` pairs: a `1.1s` cooling `LE=1` glow slit layered over a `2.2s` `LE=0` pitch-black spatial rift (`Z = -0.35`) that hangs alone for `+1.1s` after the glow dies!

---

## 2. Exact Timing & Sub-Archetype Matrix

| Sub-Archetype | Source | Active Window | Dark Anchor Mechanism | Signature Payoff |
| :--- | :--- | :--- | :--- | :--- |
| **Daylight M1 Cel Combo** | `#63` | `233–300ms` (`740ms` beat) | `CastShadow=true` + contrasting `#C81822` katana + H4 `LE=0` floor dust | Orthogonal `0° -> 45° -> -15° -> 90°` (`1.65×` finisher). |
| **Sumi-Ink Cel Cleave** | `#24` | `33ms` ink lead + `130ms` gold | `SmoothPlastic #040203` arc spawns `2f` early & lingers `520ms` | Tail -> tip gold wipe unveils bare ink calligraphy. |
| **3-Claw Spatial Rift** | `#10`, `#23` | `100ms` crimson telegraph -> `2.2s` scars | `LE=0` black cracks (`yOff = -2.2, 0, +2.2`) outlive crimson glow `+1.1s` | `100ms` Crimson -> Violet flip (`#10`) or vertical sky needles (`#23`). |
| **Black-Hole Sawblade** | `#26` | `283ms` hot -> `1.58s` steam | `Z=+0.5 LE=0` void core + `-25°` black ink needles vs `+65°` laser | 2Hz spam-safe spectral cooling (`Cyan->Violet->Steam`). |
| **Dash-Cut / Blitz** | `#05`, `#13 B5`, `#31` | `180–350ms` dash -> `+1.0s` delayed cut | `3–6` `100`-stud 3D cut-lines (`W=0.14`) + `5–6` staggered vertical crescents | `0.02s` stagger orthogonal multi-cut (`#13 B5`) or `B&W` flash (`#31`). |
| **Twin-Rail 3D Trail** | `#59D` | `Life = 0.45–0.55s` (`12–16` studs) | `FaceCamera = false` preserves 3D blade banking/twist | `15%` bright rails (`V=0.05/0.95`) + `15%` alpha hollow center. |

---

## 3. Production `--!strict` Luau Blueprint (`CelSlashAndSpatialRift`)

```luau
--!strict
-- Production AAA Orthogonal 4-Hit Cel Slash Combo + Ink-Lead + Two-Material Spatial Rift Scars
-- Synthesized from #23, #24, #59D, #63

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

export type SlashHitSpec = {
	TiltDeg: Vector3,
	StartYawDeg: number,
	SweepDeg: number,
	Scale: number,
	Duration: number,
	EmitFloorDust: boolean,
}

export type SlashPalette = {
	CelCore: Color3, -- Daylight cel-clamped (e.g. #FEFA84, B <= 166)
	CelMid: Color3, -- e.g. #EAC855 or rose-magenta #F24979
	DarkInk: Color3, -- LE=0 ink #050206
	RiftGlowStart: Color3,
	RiftGlowMid: Color3,
	RiftGlowEnd: Color3,
}

local SlashController = {}

-- Exact 4-Hit Orthogonal Plane Matrix (#63): never repeat swing plane!
SlashController.M1_SPECS = {
	[1] = { TiltDeg = Vector3.new(0, 0, 0), StartYawDeg = 45, SweepDeg = -95, Scale = 1.00, Duration = 0.24, EmitFloorDust = false },
	[2] = { TiltDeg = Vector3.new(12, 0, 44), StartYawDeg = -50, SweepDeg = 100, Scale = 1.05, Duration = 0.24, EmitFloorDust = false },
	[3] = { TiltDeg = Vector3.new(-15, 0, -14), StartYawDeg = 70, SweepDeg = -135, Scale = 1.15, Duration = 0.26, EmitFloorDust = false },
	[4] = { TiltDeg = Vector3.new(0, 0, 90), StartYawDeg = -55, SweepDeg = 110, Scale = 1.65, Duration = 0.30, EmitFloorDust = true },
}

-- Attaches a 3D banking Hollow Twin-Rail Trail to any sword blade (#59D)
function SlashController.AttachHollowTwinRailTrail(
	bladePart: BasePart,
	twinRailTex: string,
	halfWidth: number,
	coreColor: Color3,
	midColor: Color3,
	rimColor: Color3
): Trail
	local a0 = Instance.new("Attachment")
	a0.Name = "TrailTop"
	a0.Position = Vector3.new(0, halfWidth, 0)
	a0.Parent = bladePart

	local a1 = Instance.new("Attachment")
	a1.Name = "TrailBottom"
	a1.Position = Vector3.new(0, -halfWidth, 0)
	a1.Parent = bladePart

	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Texture = twinRailTex
	trail.TextureMode = Enum.TextureMode.Stretch
	trail.FaceCamera = false -- Preserves true 3D blade banking and twist!
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Brightness = 7
	trail.Lifetime = 0.48
	trail.MinLength = 0.05
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, coreColor),
		ColorSequenceKeypoint.new(0.45, midColor),
		ColorSequenceKeypoint.new(1, rimColor),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.65, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.8, 0.45),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.Parent = bladePart
	return trail
end

-- Executes a single M1 slash with 33ms Ink-Lead (#24) + 3-State Painterly Erosion (#63)
function SlashController.PlayCelSlash(
	rootCFrame: CFrame,
	hitIndex: number,
	crescentTemplate: MeshPart,
	brushMaskFrames: { string }, -- 6-8 progressive erosion texture IDs (empty = material alpha fallback)
	palette: SlashPalette,
	dustTexture: string?
)
	local spec = SlashController.M1_SPECS[((hitIndex - 1) % 4) + 1]
	local folder = Instance.new("Folder")
	folder.Name = "VFX_CelSlash_" .. tostring(hitIndex)
	folder.Parent = workspace

	local planeTilt = CFrame.Angles(
		math.rad(spec.TiltDeg.X),
		math.rad(spec.TiltDeg.Y),
		math.rad(spec.TiltDeg.Z)
	)
	local pivotCF = rootCFrame * CFrame.new(0, 0.2, -1.8) * planeTilt

	-- Layer A (T = 0ms): 33ms Ink-Lead Dark Silhouette Crescent (#24, #13 B3a)
	local inkMesh = crescentTemplate:Clone()
	inkMesh.Name = "InkLeadCrescent"
	inkMesh.Anchored = true
	inkMesh.CanCollide = false
	inkMesh.CanQuery = false
	inkMesh.DoubleSided = true
	inkMesh.CastShadow = true -- Grounds 3D swing tilt on daylight arena floor (#63)
	inkMesh.Material = Enum.Material.SmoothPlastic
	inkMesh.Color = palette.DarkInk
	inkMesh.Size = crescentTemplate.Size * (spec.Scale * 1.06)
	inkMesh.Transparency = 0.08
	inkMesh.CFrame = pivotCF * CFrame.Angles(0, math.rad(spec.StartYawDeg), 0)
	inkMesh.Parent = folder

	local inkDuration = spec.Duration * 1.85
	local inkStart = os.clock()
	local inkConn: RBXScriptConnection
	inkConn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - inkStart) / inkDuration, 0, 1)
		local eased = 1 - (1 - a) ^ 3 -- Cubic Out
		local yaw = spec.StartYawDeg + spec.SweepDeg * eased
		inkMesh.CFrame = pivotCF * CFrame.Angles(0, math.rad(yaw), 0)
		if a > 0.45 then
			local t = (a - 0.45) / 0.55
			inkMesh.Transparency = 0.08 + 0.92 * (t ^ 1.5)
		end
		if a >= 1 then
			inkConn:Disconnect()
			inkMesh:Destroy()
		end
	end)

	-- Layer B (T = +33ms = 2f @ 60fps): Cel-Clamped Hero Crescent w/ 3-State Brush Erosion (#24, #63)
	task.delay(2 / 60, function()
		if not folder.Parent then
			return
		end
		local celMesh = crescentTemplate:Clone()
		celMesh.Name = "HeroCelCrescent"
		celMesh.Anchored = true
		celMesh.CanCollide = false
		celMesh.CanQuery = false
		celMesh.DoubleSided = true
		celMesh.CastShadow = false
		celMesh.Material = Enum.Material.Neon
		celMesh.Color = palette.CelCore
		celMesh.Size = crescentTemplate.Size * spec.Scale
		celMesh.Transparency = 0
		celMesh.CFrame = pivotCF * CFrame.Angles(0, math.rad(spec.StartYawDeg + spec.SweepDeg * 0.08), 0)
		celMesh.Parent = folder

		local frameCount = #brushMaskFrames
		local celStart = os.clock()
		local celConn: RBXScriptConnection
		celConn = RunService.RenderStepped:Connect(function()
			local a = math.clamp((os.clock() - celStart) / spec.Duration, 0, 1)
			local eased = 1 - (1 - a) ^ 3
			local yaw = spec.StartYawDeg + spec.SweepDeg * (0.08 + 0.92 * eased)
			celMesh.CFrame = pivotCF * CFrame.Angles(0, math.rad(yaw), 0)
			celMesh.Color = palette.CelCore:Lerp(palette.CelMid, math.clamp(a * 1.4, 0, 1))

			if frameCount > 0 then
				local idx = math.clamp(math.floor(a * frameCount) + 1, 1, frameCount)
				celMesh.TextureID = brushMaskFrames[idx]
			end

			-- Hold solid through 55% of swing, then erode rapidly
			if a > 0.55 then
				local t = (a - 0.55) / 0.45
				celMesh.Transparency = t ^ 1.6
			end

			if a >= 1 then
				celConn:Disconnect()
				celMesh:Destroy()
			end
		end)
	end)

	-- Finisher Ground Dust Coupling (#63 Hit 4)
	if spec.EmitFloorDust and dustTexture then
		task.delay(2 / 60, function()
			if not folder.Parent then
				return
			end
			local dustPart = Instance.new("Part")
			dustPart.Anchored = true
			dustPart.CanCollide = false
			dustPart.CanQuery = false
			dustPart.Transparency = 1
			dustPart.Size = Vector3.new(2, 0.2, 2)
			dustPart.CFrame = rootCFrame * CFrame.new(0, -2.7, -2.5)
			dustPart.Parent = folder

			local dust = Instance.new("ParticleEmitter")
			dust.Texture = dustTexture
			dust.Color = ColorSequence.new(Color3.fromRGB(216, 223, 230), Color3.fromRGB(84, 95, 118))
			dust.LightEmission = 0
			dust.LightInfluence = 0.5
			dust.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 2.4),
				NumberSequenceKeypoint.new(1, 6.4),
			})
			dust.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.55),
				NumberSequenceKeypoint.new(0.45, 0.72),
				NumberSequenceKeypoint.new(1, 1),
			})
			dust.SpreadAngle = Vector2.new(85, 18)
			dust.Speed = NumberRange.new(12, 24)
			dust.Drag = 4.2
			dust.Lifetime = NumberRange.new(0.50, 0.65)
			dust.Rate = 0
			dust.Parent = dustPart
			dust:Emit(14)
		end)
	end

	Debris:AddItem(folder, inkDuration + 0.85)
end

-- Spawns 3 parallel Two-Material Spatial Rift Scars (#23): LE=0 black wounds outlive glow by +1.1s!
function SlashController.SpawnSpatialRiftScars(centerCF: CFrame, palette: SlashPalette, scarTexture: string)
	local host = Instance.new("Part")
	host.Name = "VFX_SpatialRiftScars"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.Transparency = 1
	host.Size = Vector3.new(1, 1, 1)
	host.CFrame = centerCF
	host.Parent = workspace

	local offsets = { -2.2, 0, 2.2 }
	local lengths = { 10, 14, 11 }
	local glowBeams: { Beam } = {}
	local crackBeams: { Beam } = {}

	for i = 1, 3 do
		local halfL = lengths[i] * 0.5
		local yOff = offsets[i]

		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(-halfL, yOff, 0)
		a0.Parent = host
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(halfL, yOff, 0)
		a1.Parent = host

		-- Persistent LE=0 Black Void Crack (2.2s lifetime)
		local crack = Instance.new("Beam")
		crack.Attachment0 = a0
		crack.Attachment1 = a1
		crack.FaceCamera = true
		crack.Texture = scarTexture
		crack.LightEmission = 0
		crack.LightInfluence = 0
		crack.Color = ColorSequence.new(palette.DarkInk)
		crack.Width0 = 0.55
		crack.Width1 = 0.55
		crack.ZOffset = -0.35
		crack.Parent = host
		table.insert(crackBeams, crack)

		-- Cooling LE=1 Energy Slit (1.1s lifetime — vanishes 1.1s BEFORE black crack!)
		local glow = Instance.new("Beam")
		glow.Attachment0 = a0
		glow.Attachment1 = a1
		glow.FaceCamera = true
		glow.Texture = scarTexture
		glow.LightEmission = 1
		glow.LightInfluence = 0
		glow.Brightness = 6
		glow.Color = ColorSequence.new(palette.RiftGlowStart)
		glow.Width0 = 0.85
		glow.Width1 = 0.85
		glow.ZOffset = 0.1
		glow.Parent = host
		table.insert(glowBeams, glow)
	end

	local startTime = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startTime
		local ga = math.clamp(elapsed / 1.1, 0, 1)

		local gCol = if ga < 0.35
			then palette.RiftGlowStart:Lerp(palette.RiftGlowMid, ga / 0.35)
			else palette.RiftGlowMid:Lerp(palette.RiftGlowEnd, (ga - 0.35) / 0.65)
		local gW = 0.85 * (1 - 0.85 * ga)
		local gTr = math.clamp((ga - 0.45) / 0.55, 0, 1)

		for _, g in glowBeams do
			g.Color = ColorSequence.new(gCol)
			g.Width0 = gW
			g.Width1 = gW
			g.Brightness = 6 * (1 - ga)
			g.Transparency = NumberSequence.new(gTr)
		end

		local ca = math.clamp((elapsed - 1.65) / 0.55, 0, 1)
		for _, c in crackBeams do
			c.Transparency = NumberSequence.new(ca)
		end

		if elapsed >= 2.25 then
			conn:Disconnect()
			host:Destroy()
		end
	end)
end

return SlashController
```

---

## 4. How to Mutate & Hybridize for Unseen Effects

- **Mutation 1 — Cyber Chromatic Convergence Combo (`#58`):** Assign **3 distinct hues** to Hits 1–3 (`Gold`, `Ice-Cyan`, `Neon-Magenta`) on a strict `375ms` metronome, fire a live-3D `50ms` Neg -> `33ms` Pos 1-bit impact frame right before Hit 4 converges all 3 hues simultaneously (plus square `RotSpeed = 0` cyber pixel-sparks), then walk 3 double-time (`167ms`) Voronoi ground ruptures outward.
- **Mutation 2 — Sawblade Black-Hole Vortex Slash (`#26`):** Replace the swinging crescent with a stationary vertical vortex wheel hosting a `Z = +0.5 LE = 0` black-hole core, sliced asymmetrically by a `+65°` laser `Beam` on one side and `-25°` matte-black `LE = 0` ink needles on the opposite side; cool `Cyan -> Cobalt -> Violet -> Teal -> LE = 0 Steam`.
- **Mutation 3 — Parallel Ground Trench Claw Rake (`#10`):** Lay 3 `FaceCamera = false` `Beam` curtains (`X = -2.4 / 0 / +2.4`, staggered `0 / 20 / 40ms`) tilted `15°` upward; flash `#FF1E4D` Crimson for `110ms`, then snap-flip to `#E9C2FF -> #A855F7` Violet, leaving 3 black trench scars.
- **Hybrid Recipe (Slash × Dash × 1-Bit Manga):** Combine `SlashController.SpawnSpatialRiftScars` with [Timing & Impact Frames](../principles/timing_impact_frames_camera.md) (`PlayOneBitMangaWithEarlyVFX`) + `4` `100`-stud 3D cut-lines (`Beam W0=0.14`) and `5` staggered (`20ms`) vertical crescents along the dash corridor (`#05`, `#13 B5`, `#21`).
