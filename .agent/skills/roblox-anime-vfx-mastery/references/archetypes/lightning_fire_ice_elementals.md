# Archetype Manual — Lightning, Fire & Ice Elementals

**Proven Benchmarks:**
- **Lightning:** `#01` (`Thunder Dragon` 5-Stage Chromatic Pillar), `#20` (Pure-`EmitDelay` Hourglass Day/Night), `#21` (`Thunderclap And Flash` Dual-Tempo Thermal Rails), `#33` (3-Stage Storm-Cobalt Stepped Bolt), `#40B/C` (`Kaminari` Daylight Ink-Pairing), `#45` (`Lightning Storm` 1f Violet Tint Snap), `#48` (PvP Cel-Storm `hi < 3.4%`), `#49` (`Dark Thunder` `+220ms` Ink Flip + Constellation Brake), `#57` (`Raigo` Stepped-Leader Storm), `#61` (Orbital Strike `100ms` B&W Crater Mask + 3-Hue Split).
- **Fire:** `#06` (Daylight Molten), `#07` (`Hinokami` Cel-Ink), `#11` (Flame Pillar + Fire Fist Recoil), `#13 A2/A4/B8/B14` (Mega Sun Ring, `80/20` Smoke Sandwich), `#29` (Dual-Site Volcanic Pillar), `#35` (300 RPM Boomerang Fire-Wheels), `#55` (Fireball `33ms` Starburst + `0–360°` FB), `#60C` (`LE = 0.50` Curl-Noise Fire Microscopy).
- **Ice & Snow:** `#12` (`Frigid Rush` Daylight Cobalt + 2-Layer Snowflake), `#15` (`Subzero` 6-Act + Apex-Detach Star Rain), `#56` (`Snowball` Parabolic Lob + Ground Frost Patch), `#65` (`Ice Blitz` Overcast Vortex-Disc + Ground-Anchor Stem), `#69` (`Ice Eruption` `150ms` Telegraph + `1.04×` Dual-Beat `Neon` Glacier Shells).

---

## 1. Kinematic Elemental Differentiation Law (`#52–#56`, `#62`)

Elemental identity is **70% Kinematics + Silhouette + Aftermath and only 30% Hue**. Never make "blue fire" by changing a fire `ColorSequence` to cyan:

| Element | Signature Motion / Trajectory | Primary Silhouette | Mandatory Dark Contrast | Signature Aftermath (Tier 3–4) |
| :--- | :--- | :--- | :--- | :--- |
| **Lightning** | Instant stepped-leader polyline (`50ms` reveal, `+83ms` re-jitter) + `1.8–3.2s` quiet troughs (`#33`, `#57`). | Sky aperture -> vertical conduit -> floor starburst/dome + forked horizontal `Beam`s. | `LE = 0` ink torus (`#48`), `+220ms` `39%` ink web (`#49`), `25–35` parabolic matte rocks (`#20`), `12`-wedge basalt crater (`#61`). | Cooling ground web (`60ms` glow -> `550ms` char `#13 A1`), `Drag = 5.5` floating constellation orbs (`#49`), cooler mint arches (`#61`). |
| **Fire** | High-buoyancy curling plumes (`Acc = (0, +6..+14, 0)`, `Drag = 3–6`), boomerang wheels (`1,800°/s` `#35`), or `33ms` starburst -> inside-out curl erosion (`#55`, `#60C`). | `Grid8x8` Voronoi-eroding curl flipbooks (`LE = 0.45–0.60`, `B = 0`, `Rot = 0..360`), never linear fade. | `LE = 0` `#181212` charcoal soot (`80% Z=-1 / 20% Z=+2`, `2×` core life), basalt chunks, `LE = 0` scorch decal. | Emissive magma cracks cool `0.65s` BEFORE `LE = 0` black crack decal (`+1.5s`), rising embers, persistent Burn DoT (`#55`). |
| **Ice / Cryo** | Staggered cascading glacier waves (`60–80ms` row pop `Back.Out`, `#69`), parabolic snowball lob (`4h·a·(1-a)` `#56`), or horizontal spinning vortex-disc (`#65`). | Faceted crystal `MeshPart`s (`Glass/Ice` + baked `#172847` crevices + **`1.04×` dual-beat `Neon` shell**), 6-pt snowflakes, razor `VP` needles. | Baked `#172847` crevices, `#2A4D6E` frosted shadow decals, overcast `#5B84D6` violet-blue midtones, ground-anchor stem (`#65`). | **`+1.00s` sublimation re-flash** (`#69`) -> back-to-front melt -> drifting 6-pt snowflakes (`Acc = (0,-4,0)`) + frost patch decal (`2.6s`). |

---

## 2. Three Pillar Blueprints Summarized

1. **Sky-to-Ground Stepped-Leader Lightning (`#33`, `#48`, `#49`, `#61`):**
   - `-700..-180ms`: Overhead storm cloud (`Y + 35, LE = 0, LI = 1`) + `VPerp` sky aperture ring (`Size 3 -> 20`).
   - `0..+50ms`: `10`-segment `Neon` stepped bolt (`jitter = ±4.5 * sin(tπ)`, revealed `3` segments/frame) + internal cloud `PointLight` (`67ms` `B 8 -> 0`) + optional `100ms` `CC(Sat=-1)` masking crater pop (`#61`).
   - `+83..+220ms`: Re-jitter bolt (`W -> 1.6`), then either snap to `0.15` filament (`#48`) OR hard-cut bolts at **`+220ms`** to unleash `LE = 0` black ink lightning + `Drag = 5.5` hovering white constellation orbs (`#49`).
2. **Curl-Erosion `LE = 0.50` Fireball & Boomerang Fire-Wheel (`#55`, `#60C`, `#35`):**
   - Impact `0..33ms` (`2f`): `Emit(1)` 16-pt starburst (`Z = +2, B = 10, Life = 0.05s`).
   - `+33ms`: `Emit(2)` `Grid8x8 OneShot` Voronoi curl-fire (`Rotation = (0, 360), LE = 0.50, B = 3.5, B = 0 ColorSequence #F9D714 -> #F2B00D -> #B21A09 -> #380502`) + Fresnel shock sphere (`Scale 3 -> 11.5, 0.38s`) + `LE = 0` charcoal soot (`Z = -1`, `2×` life).
3. **Telegraphed Glacier Eruption Wave (`#69`):**
   - `-150..0ms`: `12×32` cyan `SurfaceGui UIStroke` floor lane outline (snaps off cleanly at `t = 0`).
   - `0..+417ms`: `4–5` rows cascade forward (`65ms` step, `heightScale = 0.65 + 0.75 * sin(0.85πα)`, forward pitch `-(25 + 28α)°`, `0.14s Back.Out`) wrapped in **`1.04× Neon` overflash shells** that fade `0 -> 1` (`0.34s Sine.Out`) to unveil baked dark-sapphire crystal crevices!
   - **`+1.00s` Beat 2 Sublimation Re-Flash:** Re-ignite `1.04×` `Neon` shells `1 -> 0` (`0.16s Quad.Out`) right before rows melt back-to-front (`0.28s Quad.In`), leaving cold `#4C66A9` vapor (`LE = 0.35`).

---

## 3. Production `--!strict` Luau Blueprint (`ElementalTriadRig`)

```luau
--!strict
-- Production AAA Elemental Triad: Stepped-Leader Dark Thunder + Curl Fireball + Telegraph Glacier Wave
-- Synthesized from #33, #48, #49, #55, #60C, #61, #69

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local ElementalTriad = {}

-- 1. Stepped-Leader Sky Lightning + +220ms Dark-Thunder Ink Flip & Constellation Brake (#33, #48, #49)
function ElementalTriad.CastSteppedDarkLightning(
	hitPos: Vector3,
	skyHeight: number,
	ringTex: string,
	inkBoltTex: string,
	orbTex: string
)
	local folder = Instance.new("Folder")
	folder.Name = "VFX_SteppedDarkLightning"
	folder.Parent = workspace

	local topPos = hitPos + Vector3.new(math.random(-6, 6), skyHeight, math.random(-6, 6))

	-- Phase 1 (-180ms): Sky Aperture Ring + Internal Cloud PointLight
	local skyHost = Instance.new("Part")
	skyHost.Anchored = true
	skyHost.CanCollide = false
	skyHost.CanQuery = false
	skyHost.Transparency = 1
	skyHost.Size = Vector3.new(1, 1, 1)
	skyHost.CFrame = CFrame.new(topPos)
	skyHost.Parent = folder

	local aperture = Instance.new("ParticleEmitter")
	aperture.Texture = ringTex
	aperture.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	aperture.EmissionDirection = Enum.NormalId.Bottom
	aperture.Speed = NumberRange.new(0.01)
	aperture.Lifetime = NumberRange.new(0.24)
	aperture.LightEmission = 1
	aperture.LightInfluence = 0
	aperture.Brightness = 6
	aperture.Color = ColorSequence.new(Color3.fromRGB(151, 187, 250), Color3.fromRGB(74, 92, 157))
	aperture.Size = NumberSequence.new(3, 22)
	aperture.Transparency = NumberSequence.new(0.1, 1)
	aperture.Rate = 0
	aperture.Parent = skyHost
	aperture:Emit(1)

	local cloudLight = Instance.new("PointLight")
	cloudLight.Color = Color3.fromRGB(190, 210, 255)
	cloudLight.Range = 45
	cloudLight.Brightness = 8
	cloudLight.Parent = skyHost
	TweenService:Create(cloudLight, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()

	local function buildBoltSegments(jitterAmp: number, width: number): { Part }
		local segCount = 10
		local pts: { Vector3 } = {}
		for i = 0, segCount do
			local t = i / segCount
			local base = topPos:Lerp(hitPos, t)
			local env = math.sin(t * math.pi)
			local jx = (math.random() * 2 - 1) * jitterAmp * env
			local jz = (math.random() * 2 - 1) * jitterAmp * env
			pts[i + 1] = base + Vector3.new(jx, 0, jz)
		end

		local parts: { Part } = {}
		for i = 1, segCount do
			local p0 = pts[i]
			local p1 = pts[i + 1]
			local dist = (p1 - p0).Magnitude
			local seg = Instance.new("Part")
			seg.Anchored = true
			seg.CanCollide = false
			seg.CanQuery = false
			seg.CastShadow = false
			seg.Material = Enum.Material.Neon
			seg.Color = Color3.fromRGB(219, 254, 254)
			seg.Size = Vector3.new(width, width, dist)
			seg.CFrame = CFrame.lookAt((p0 + p1) * 0.5, p1)
			seg.Transparency = 1
			seg.Parent = folder
			table.insert(parts, seg)
		end
		return parts
	end

	task.spawn(function()
		task.wait(0.12)
		-- Phase 2 (50ms): Reveal 3 segments per frame (stepped-leader descent!)
		local bolt1 = buildBoltSegments(4.5, 1.4)
		for i = 1, #bolt1, 3 do
			for j = i, math.min(i + 2, #bolt1) do
				bolt1[j].Transparency = 0
			end
			RunService.RenderStepped:Wait()
		end

		-- Touchdown Ground PointLight
		local gndHost = Instance.new("Part")
		gndHost.Anchored = true
		gndHost.CanCollide = false
		gndHost.CanQuery = false
		gndHost.Transparency = 1
		gndHost.Size = Vector3.new(1, 1, 1)
		gndHost.CFrame = CFrame.new(hitPos + Vector3.new(0, 0.5, 0))
		gndHost.Parent = folder

		local gndLight = Instance.new("PointLight")
		gndLight.Color = Color3.fromRGB(65, 158, 252)
		gndLight.Range = 42
		gndLight.Brightness = 12
		gndLight.Parent = gndHost
		TweenService:Create(gndLight, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()

		-- Phase 3 (+83ms): Re-branch with wider jitter
		task.wait(0.083)
		for _, s in bolt1 do
			s:Destroy()
		end
		local bolt2 = buildBoltSegments(5.4, 1.8)
		for _, s in bolt2 do
			s.Transparency = 0
		end

		-- Phase 4 (+220ms Post-Blaze Luminance Inversion #49): Hard-cut bolts -> LE=0 ink + Drag=5.5 constellation orbs!
		task.wait(0.137)
		for _, s in bolt2 do
			s:Destroy()
		end

		local inkWeb = Instance.new("ParticleEmitter")
		inkWeb.Texture = inkBoltTex
		inkWeb.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		inkWeb.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		inkWeb.FlipbookFramerate = NumberRange.new(26)
		inkWeb.Rotation = NumberRange.new(0, 360)
		inkWeb.Speed = NumberRange.new(4, 14)
		inkWeb.Drag = 4
		inkWeb.Lifetime = NumberRange.new(0.45, 0.65)
		inkWeb.LightEmission = 0
		inkWeb.LightInfluence = 0
		inkWeb.Color = ColorSequence.new(Color3.fromRGB(7, 9, 14))
		inkWeb.Size = NumberSequence.new(8, 16)
		inkWeb.ZOffset = 0.6
		inkWeb.Rate = 0
		inkWeb.Parent = gndHost
		inkWeb:Emit(10)

		-- Drag=5.5 mid-air braking white constellation orbs (#49)
		local orbs = Instance.new("ParticleEmitter")
		orbs.Texture = orbTex
		orbs.SpreadAngle = Vector2.new(120, 120)
		orbs.EmissionDirection = Enum.NormalId.Top
		orbs.Speed = NumberRange.new(22, 48)
		orbs.Drag = 5.5
		orbs.Lifetime = NumberRange.new(0.55, 0.85)
		orbs.LightEmission = 1
		orbs.LightInfluence = 0
		orbs.Brightness = 7
		orbs.Color = ColorSequence.new(Color3.fromRGB(242, 254, 255), Color3.fromRGB(97, 127, 208))
		orbs.Size = NumberSequence.new(1.1, 0)
		orbs.ZOffset = 1.2
		orbs.Rate = 0
		orbs.Parent = gndHost
		orbs:Emit(28)

		Debris:AddItem(folder, 1.8)
	end)
end

-- 2. Curl-Erosion Fireball Impact (#55 + #60C): 33ms 16-pt Starburst -> Rot(0,360) LE=0.50 Curl Fire -> Soot
function ElementalTriad.DetonateCurlFireball(
	impactPos: Vector3,
	starburstTex: string,
	curlFireFlipbookTex: string,
	sootTex: string
)
	local host = Instance.new("Part")
	host.Name = "VFX_CurlFireballImpact"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.Transparency = 1
	host.Size = Vector3.new(1, 1, 1)
	host.CFrame = CFrame.new(impactPos)
	host.Parent = workspace

	-- Layer 1 (33ms = 2f): 16-pt Starburst Pre-Flash (#55)
	local burst = Instance.new("ParticleEmitter")
	burst.Texture = starburstTex
	burst.LockedToPart = true
	burst.Speed = NumberRange.new(0)
	burst.Lifetime = NumberRange.new(0.05)
	burst.LightEmission = 1
	burst.LightInfluence = 0
	burst.Brightness = 10
	burst.Color = ColorSequence.new(Color3.fromRGB(254, 253, 203))
	burst.Size = NumberSequence.new(0.5, 9.5)
	burst.ZOffset = 2
	burst.Rate = 0
	burst.Parent = host
	burst:Emit(1)

	-- Layer 2 (+33ms): LE=0.50 B=0 Curl-Erosion Fire Flipbook w/ Rot=(0,360) (#60C + #55)
	task.delay(2 / 60, function()
		if not host.Parent then
			return
		end
		local fire = Instance.new("ParticleEmitter")
		fire.Texture = curlFireFlipbookTex
		fire.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
		fire.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
		fire.FlipbookFramerate = NumberRange.new(28)
		fire.Rotation = NumberRange.new(0, 360)
		fire.RotSpeed = NumberRange.new(-40, 40)
		fire.Speed = NumberRange.new(4, 12)
		fire.Drag = 4
		fire.Acceleration = Vector3.new(0, 8, 0)
		fire.Lifetime = NumberRange.new(0.55, 0.85)
		fire.LightEmission = 0.50 -- Preserves dark Voronoi pockets inside overlapping flames!
		fire.LightInfluence = 0
		fire.Brightness = 3.5
		fire.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(249, 215, 20)), -- B=0 Lock!
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(242, 176, 13)),
			ColorSequenceKeypoint.new(0.85, Color3.fromRGB(178, 26, 9)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(56, 5, 2)),
		})
		fire.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 5.0),
			NumberSequenceKeypoint.new(0.55, 10.5),
			NumberSequenceKeypoint.new(1, 7.0),
		})
		fire.ZOffset = 1
		fire.Rate = 0
		fire.Parent = host
		fire:Emit(4)

		-- Layer 3: Fresnel Shock Dome (3 -> 11.5 in 0.38s)
		local dome = Instance.new("Part")
		dome.Shape = Enum.PartType.Ball
		dome.Material = Enum.Material.ForceField
		dome.Color = Color3.fromRGB(220, 175, 140)
		dome.Anchored = true
		dome.CanCollide = false
		dome.CanQuery = false
		dome.Size = Vector3.new(3, 3, 3)
		dome.Transparency = 0.55
		dome.CFrame = CFrame.new(impactPos)
		dome.Parent = host
		TweenService:Create(
			dome,
			TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(11.5, 11.5, 11.5), Transparency = 1 }
		):Play()

		-- Layer 4: Longest-Tail LE=0 Charcoal Soot (#55)
		local soot = Instance.new("ParticleEmitter")
		soot.Texture = sootTex
		soot.Speed = NumberRange.new(8, 20)
		soot.SpreadAngle = Vector2.new(90, 90)
		soot.Drag = 3.5
		soot.Acceleration = Vector3.new(0, 5, 0)
		soot.Lifetime = NumberRange.new(1.1, 1.6)
		soot.LightEmission = 0
		soot.LightInfluence = 0.25
		soot.Color = ColorSequence.new(Color3.fromRGB(22, 16, 16))
		soot.Size = NumberSequence.new(3.0, 8.5)
		soot.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		soot.ZOffset = -1
		soot.Rate = 0
		soot.Parent = host
		soot:Emit(16)
	end)

	Debris:AddItem(host, 2.0)
end

-- 3. Telegraph Glacier Eruption Wave w/ 1.04x Dual-Beat Neon Overflash Shells (#69)
function ElementalTriad.CastTelegraphGlacierWave(
	originCF: CFrame,
	rowCount: number,
	laneLength: number,
	laneWidth: number,
	holdDuration: number,
	crystalTemplate: MeshPart?, -- Optional faceted glacier mesh; falls back to WedgePart
	mistTexture: string
)
	local folder = Instance.new("Folder")
	folder.Name = "VFX_GlacierWave"
	folder.Parent = workspace

	-- Phase 1 (-150ms): Geometric Cyan SurfaceGui Hitbox Lane Outline
	local lane = Instance.new("Part")
	lane.Anchored = true
	lane.CanCollide = false
	lane.CanQuery = false
	lane.Transparency = 1
	lane.Size = Vector3.new(laneWidth, 0.1, laneLength)
	lane.CFrame = originCF * CFrame.new(0, 0.08, -laneLength * 0.5)
	lane.Parent = folder

	local sgui = Instance.new("SurfaceGui")
	sgui.Face = Enum.NormalId.Top
	sgui.LightInfluence = 0
	sgui.Brightness = 3
	sgui.Parent = lane

	local outline = Instance.new("Frame")
	outline.Size = UDim2.fromScale(1, 1)
	outline.BackgroundTransparency = 0.88
	outline.BackgroundColor3 = Color3.fromRGB(160, 245, 255)
	outline.Parent = sgui

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 5
	stroke.Color = Color3.fromRGB(160, 245, 255)
	stroke.Transparency = 1
	stroke.Parent = outline
	TweenService:Create(stroke, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 0.1 }):Play()

	task.spawn(function()
		task.wait(0.15) -- Exact 150ms telegraph snap-off!
		lane:Destroy()

		local spawnedRows: { { Crystal: BasePart, Shell: BasePart, RestCF: CFrame, Height: number } } = {}

		-- Phase 2: Cascade crystal rows (65ms stagger, Back.Out surge inside 1.04x Neon shell)
		for r = 1, rowCount do
			local alpha = (r - 1) / math.max(rowCount - 1, 1)
			local hScale = 0.65 + 0.75 * math.sin(alpha * 0.85 * math.pi)
			local crystalH = 14 * hScale
			local pitchDeg = -(25 + 28 * alpha)
			local zDist = 4 + alpha * (laneLength - 6)

			local baseCF = originCF * CFrame.new((math.random() - 0.5) * (laneWidth * 0.25), crystalH * 0.32, -zDist)
				* CFrame.Angles(math.rad(pitchDeg), math.rad((math.random() - 0.5) * 24), 0)
			local buriedCF = baseCF * CFrame.new(0, -crystalH, 0)

			local crystal: BasePart
			if crystalTemplate then
				crystal = crystalTemplate:Clone()
			else
				local w = Instance.new("WedgePart")
				crystal = w
			end
			crystal.Anchored = true
			crystal.CanCollide = false
			crystal.CanQuery = false
			crystal.Material = Enum.Material.Glass
			crystal.Color = Color3.fromRGB(76, 118, 198) -- Dark sapphire crevices hold contrast in daylight!
			crystal.Transparency = 0.18
			crystal.Size = Vector3.new(laneWidth * 0.48, crystalH, laneWidth * 0.42)
			crystal.CFrame = buriedCF
			crystal.Parent = folder

			-- 1.04x Dual-Beat Neon Overflash Shell (Beat 1 spawn fade -> Beat 2 +1.0s sublimation re-flash!)
			local shell = crystal:Clone()
			shell.Name = "NeonOverflashShell"
			shell.Material = Enum.Material.Neon
			shell.Color = Color3.fromRGB(235, 253, 255)
			shell.Transparency = 0
			shell.Size = crystal.Size * 1.04
			shell.CFrame = buriedCF
			shell.Parent = folder

			local popInfo = TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			TweenService:Create(crystal, popInfo, { CFrame = baseCF }):Play()
			TweenService:Create(shell, popInfo, { CFrame = baseCF }):Play()

			-- Phase 3 (+80ms): Fade Neon shell 0 -> 1 unveiling fractured sapphire ice
			task.delay(0.08, function()
				if shell.Parent then
					TweenService:Create(shell, TweenInfo.new(0.34, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
				end
			end)

			table.insert(spawnedRows, { Crystal = crystal, Shell = shell, RestCF = baseCF, Height = crystalH })
			task.wait(0.065)
		end

		-- Phase 4 (+holdDuration ~1.0s): Stage-2 Sublimation Re-Flash + Back-to-Front Melt!
		task.wait(holdDuration)
		for _, entry in spawnedRows do
			if entry.Shell.Parent then
				TweenService:Create(entry.Shell, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 0 }):Play()
			end
			task.delay(0.18, function()
				local sinkInfo = TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				local sinkCF = entry.RestCF * CFrame.new(0, -entry.Height * 1.15, 0)
				if entry.Crystal.Parent then
					TweenService:Create(entry.Crystal, sinkInfo, { CFrame = sinkCF, Transparency = 1 }):Play()
				end
				if entry.Shell.Parent then
					TweenService:Create(entry.Shell, sinkInfo, { CFrame = sinkCF, Transparency = 1 }):Play()
				end
			end)
			task.wait(0.055)
		end

		-- Phase 5: Lingering Cold Mist
		local mistHost = Instance.new("Part")
		mistHost.Anchored = true
		mistHost.CanCollide = false
		mistHost.Transparency = 1
		mistHost.Size = Vector3.new(laneWidth, 2, laneLength)
		mistHost.CFrame = originCF * CFrame.new(0, 1.5, -laneLength * 0.5)
		mistHost.Parent = folder

		local mist = Instance.new("ParticleEmitter")
		mist.Texture = mistTexture
		mist.Shape = Enum.ParticleEmitterShape.Box
		mist.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		mist.Speed = NumberRange.new(2, 6)
		mist.Lifetime = NumberRange.new(1.1, 1.6)
		mist.LightEmission = 0.35
		mist.Color = ColorSequence.new(Color3.fromRGB(175, 225, 255), Color3.fromRGB(76, 102, 169))
		mist.Size = NumberSequence.new(4, 11)
		mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.65), NumberSequenceKeypoint.new(1, 1) })
		mist.Rate = 0
		mist.Parent = mistHost
		mist:Emit(24)

		Debris:AddItem(folder, 2.1)
	end)
end

return ElementalTriad
```

---

## 4. How to Mutate & Hybridize for Unseen Effects

- **Mutation 1 — Raigo Stepped-Leader Storm Cloud (`#57`):** Hold a smoked-indigo core (`#080B18` ball + `Z = +2` `#192652` dark smoke veil so core luma stays `~54`, never dead black) under a `25°` whirlpool anvil, firing `3–4` far-canopy strokes (`3–6R`, `55–95ms` gaps) separated by `1.8–3.2s` calm troughs.
- **Mutation 2 — 300 RPM Twin Boomerang Fire-Wheels (`#35`):** Launch two upright `3-tomoe` discs (`X = ±4.5, Y = R`, spinning `+1,800°/s`) out on `Quad.Out (0.625s)` and back on `Quad.In (0.72s)`, carving `FaceCamera = false` floor scorch trails (`Y = 0.06`) that outlive the wheels by `+250ms` and `LE = 0` `#353942` charcoal smoke outliving glow by `+500ms`.
- **Mutation 3 — Magma-Bone / Obsidian-Crystal Eruption (`#69` mutation):** Feed `CastTelegraphGlacierWave` charred `Basalt` wedges + glowing `#FF6A00` `1.04×` lava shells to invent a **Volcanic Spike Eruption**, or bone-ivory pillars + `#32E370` necro-fire shells for a **Necromancer Bone Cage**!
- **Hybrid Recipe (Lightning × Ice × Fire Elemental Clash):** Combine `ElementalTriad.CastSteppedDarkLightning` with [Timing & Impact Frames](../principles/timing_impact_frames_camera.md) `TintColor` channel-kill strobes (`#60D`: Cyan vs Fire factions hijacked at `15Hz` on a dark-navy arena) so pure `#FFFFFF` appears **only** at the fusion seam!
