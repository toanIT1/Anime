# Archetype Manual — Explosions, Meteors & Orbital Nukes

**Proven Benchmarks:** `#02` (`Megumin Explosion` Scalloped Skirt & 4 Stacked Runes), `#15` (`Hellfire` Ricochet + `66.7ms` Neg-Sat Cyan Flip), `#17` & `#47` (`Hollow Purple` Optical Venn Merge, Quiet Bubble Valley & 14f Strobe), `#29` (`Volcanic Pillar` Dual-Site Thermal Inversion), `#36` & `#64 C04` (`5-Act Orbital Satellite Nuke` + Mid-Climax Midday Sky Flip), `#50 S18` (`Triple Y-Truss + 250ms Trojan-Horse Rune Reveal`), `#60B` (`Fire Nest` Off-Screen Mortar Meteors), `#62` (`Dual-Element Modular Meteor Rain` 3-Swap Reskin), `#66` (`Mesh Explosion` `467ms` Silence + `4f/4f/17f` Double-Inversion + Cutout Shells).

---

## 1. Core Engineering Signatures

1. **The Silence-Before-Nuke Rule (`#02`, `#66`, `#47`):** Never detonate a nuclear ultimate directly off a loud charge! Drop total bright coverage from `~25%` down to a **`~2`-stud `< 0.3%` glowing pinpoint bead for `350–500ms`** (`#02`: `500ms`, `#66`: `467ms`). In `#47`, precede the final birth with a `2.3s` quiet glossy-bubble valley (`hot = 0.3%`) so the ultimate has true **Quiet -> Loud -> Quiet -> Loudest** dynamic range.
2. **4f / 4f / 17f In-Engine Double-Inversion & Whiteout Curtain (`#66`):**
   - `4f` (`66.7ms`): Lilac backdrop (`#FFF4FE`) + matte-black `#312733` dome + `7–9` 3D black radial sunburst cones.
   - `4f` (`66.7ms`): Pitch-black `#000000` void + `#FFF Neon` dome & white rays (`CC Sat=-1, Con=3.5`).
   - `17f` (`283ms`): Full whiteout curtain (`Y = 249`) that **silently swaps in Act 4's multi-shell cutout mesh dome**! Use a second brief whiteout curtain (`~0.8–1.2s`) at shutdown to cleanly delete heavy nuke meshes without pop-out.
3. **Counter-Rotating Cutout Mesh Dome (`#66`, `#02`):** Replace static smooth nuke spheres with **4 concentric shells** expanding on `Quad.Out`:
   - `L1 Core` (`2r × r`, `Neon #FDF2F5`)
   - `L2 Mid Cutout Shell` (`2.08r × 1.04r`, `Neon #FFD889`, spinning `+36°/s`)
   - `L3 Outer Cutout Shell` (`2.16r × 1.08r`, `Neon #F87053`, counter-spinning `-24°/s`)
   - `L4 Matte Dark Crater Skirt` (`2.28r × 0.24r`, `SmoothPlastic #32232E, LE=0`) + scalloped blast skirt (`#02`).
4. **3-Swap Modular Meteor Rain (`#62`):** Keep **4 invariant layers** across all elements (`Linear 0.50s` `62°` slanted flight, 4-pt nose glint, `VPerp` floor ring `1.5 -> 11.5`, `VP` spiky crown `Emit(12)`) and swap **only 3 physical layers** to authentically reskin any element:
   - **Swap 1 — Contrail `LE`:** Ice (`LE = 0.15` pale frost mist) vs Fire (`LE = 0` `#241C1A` charcoal soot + embers).
   - **Swap 2 — Ejecta Shape & Buoyancy:** Ice (6-pt snowflakes `Acc = (0, -14, 0)` falling) vs Fire (rising embers `Acc = (0, +10, 0)` + flame smoke).
   - **Swap 3 — Ground Footprint & Decay:** Ice (frost cracks `1.20s`) vs Fire (`LE = 0` dark scorch + cooling magma veins `1.50s`).
5. **Optical Venn-Diagram Fusion (`#17`):** When merging two orbs (e.g., Red + Blue -> Hollow Purple), never jump-cut the color! Drive a midpoint vortex emitter continuously by **`overlap = math.clamp(1 - dist / ((Ra + Rb) * 0.55), 0, 1)`**, pinch to `0.55×`, then explode `3.2×` in `200ms` (`Back/Expo.Out`).
6. **Mid-Climax Daylight Sky-Snap (`#36`, `#64 C04`):** After holding a dark void sky through Acts 1–4, snap back to bright midday blue (`#0077FF`) in **1 frame** while the volcanic pillar is still burning — radial wedge fins flip crisp white and `LE = 0` black soot hangs dramatically against blue sky!

---

## 2. Production `--!strict` Luau Blueprint (`CutoutNukeAndMeteorRain`)

```luau
--!strict
-- Production AAA Double-Inversion Cutout Nuke + 3-Swap Modular Meteor Rain
-- Synthesized from #02, #36, #60B, #62, #66

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

export type MeteorProfile = {
	CoreColor: Color3,
	MidColor: Color3,
	ContrailColor: Color3,
	ContrailLE: number, -- 0.15 for ice mist, 0 for fire soot
	EjectaTex: string,
	EjectaAccelY: number, -- -14 for falling snowflakes, +10 for rising embers
	FootprintColor: Color3,
	FootprintLife: number, -- 1.2s ice, 1.5s fire scorch
	HasDarkScorch: boolean,
}

export type MeteorAssets = {
	GlintTex: string,
	SmokeTex: string,
	RingTex: string,
	SpikeTex: string,
	FootprintTex: string,
}

local ExplosionsAndMeteors = {}

local function waitFrames(count: number)
	for _ = 1, count do
		RunService.RenderStepped:Wait()
	end
end

-- 1. #66: 4f/4f/17f In-Engine Double-Inversion + 4-Shell Counter-Rotating Cutout Dome
function ExplosionsAndMeteors.TriggerCutoutMeshNuke(
	epicenter: Vector3,
	maxRadius: number,
	cutoutDomeTemplate: MeshPart?, -- Optional Blender cutout hemisphere; falls back to Sphere Part
	emberTexture: string,
	enableClientCC: boolean
)
	local folder = Instance.new("Folder")
	folder.Name = "VFX_CutoutMeshNuke"
	folder.Parent = workspace

	-- Beat 2 (467ms): Compression-Silence Pinpoint Bead (< 0.3% bright)
	local bead = Instance.new("Part")
	bead.Shape = Enum.PartType.Ball
	bead.Material = Enum.Material.Neon
	bead.Color = Color3.fromRGB(254, 245, 252)
	bead.Anchored = true
	bead.CanCollide = false
	bead.CanQuery = false
	bead.Size = Vector3.new(2.2, 2.2, 2.2)
	bead.CFrame = CFrame.new(epicenter + Vector3.new(0, 3, 0))
	bead.Parent = folder

	task.spawn(function()
		TweenService:Create(
			bead,
			TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Size = Vector3.new(1.1, 1.1, 1.1) }
		):Play()
		task.wait(0.467)
		bead:Destroy()

		-- Beat 3: Exact 4f High-Key -> 4f Inverted Dark -> 17f Whiteout Swap Curtain
		local cc: ColorCorrectionEffect? = nil
		local backdrop: Part? = nil
		if enableClientCC then
			local c = Instance.new("ColorCorrectionEffect")
			c.Parent = Lighting
			cc = c

			local bg = Instance.new("Part")
			bg.Anchored = true
			bg.CanCollide = false
			bg.CanQuery = false
			bg.CastShadow = false
			bg.Material = Enum.Material.Neon
			bg.Color = Color3.fromRGB(255, 244, 254)
			bg.Size = Vector3.new(800, 800, 800)
			bg.CFrame = CFrame.new(epicenter)
			local sm = Instance.new("SpecialMesh")
			sm.MeshType = Enum.MeshType.Sphere
			sm.Scale = Vector3.new(-1, 1, 1)
			sm.Parent = bg
			bg.Parent = folder
			backdrop = bg

			-- Phase 1 (4f = 66.7ms): Lilac sky + matte-black silhouette dome
			local blackDome = Instance.new("Part")
			blackDome.Shape = Enum.PartType.Ball
			blackDome.Material = Enum.Material.SmoothPlastic
			blackDome.Color = Color3.fromRGB(49, 39, 51)
			blackDome.Anchored = true
			blackDome.CanCollide = false
			blackDome.Size = Vector3.new(maxRadius * 0.9, maxRadius * 0.9, maxRadius * 0.9)
			blackDome.CFrame = CFrame.new(epicenter)
			blackDome.Parent = folder

			c.Saturation = -0.85
			c.Contrast = 2.1
			c.Brightness = 0.28
			c.TintColor = Color3.fromRGB(246, 204, 251)
			waitFrames(4)

			-- Phase 2 (4f = 66.7ms): Pitch-black void + white neon dome
			bg.Color = Color3.new(0, 0, 0)
			blackDome.Material = Enum.Material.Neon
			blackDome.Color = Color3.new(1, 1, 1)
			c.Saturation = -1
			c.Contrast = 3.6
			c.Brightness = -0.18
			c.TintColor = Color3.fromRGB(235, 220, 240)
			waitFrames(4)

			-- Phase 3 (17f = 283ms): Nuclear whiteout conceals Act 4 dome spawn!
			blackDome:Destroy()
			bg.Color = Color3.new(1, 1, 1)
			c.Saturation = 0
			c.Contrast = 0
			c.Brightness = 1.0
			c.TintColor = Color3.new(1, 1, 1)
		end

		-- Mount Act 4: 4 Concentric Counter-Rotating Cutout Shells + Dark Crater Skirt
		local function makeShell(name: string, mat: Enum.Material, col: Color3, tr: number): BasePart
			local s: BasePart
			if cutoutDomeTemplate then
				s = cutoutDomeTemplate:Clone()
				if s:IsA("MeshPart") then
					s.DoubleSided = true
				end
			else
				local p = Instance.new("Part")
				p.Shape = Enum.PartType.Ball
				s = p
			end
			s.Name = name
			s.Anchored = true
			s.CanCollide = false
			s.CanQuery = false
			s.CastShadow = false
			s.Material = mat
			s.Color = col
			s.Transparency = tr
			s.Size = Vector3.new(4, 2, 4)
			s.CFrame = CFrame.new(epicenter)
			s.Parent = folder
			return s
		end

		local coreShell = makeShell("CoreShell", Enum.Material.Neon, Color3.fromRGB(253, 242, 245), 0.05)
		local midShell = makeShell("MidCutout", Enum.Material.Neon, Color3.fromRGB(255, 216, 137), 0.12)
		local outerShell = makeShell("OuterCutout", Enum.Material.Neon, Color3.fromRGB(248, 112, 83), 0.22)
		local darkSkirt = makeShell("MatteCraterSkirt", Enum.Material.SmoothPlastic, Color3.fromRGB(50, 35, 46), 0.05)

		local emberHost = Instance.new("Part")
		emberHost.Anchored = true
		emberHost.CanCollide = false
		emberHost.CanQuery = false
		emberHost.Transparency = 1
		emberHost.Size = Vector3.new(maxRadius * 1.4, 2, maxRadius * 1.4)
		emberHost.CFrame = CFrame.new(epicenter + Vector3.new(0, 1, 0))
		emberHost.Parent = folder

		local embers = Instance.new("ParticleEmitter")
		embers.Texture = emberTexture
		embers.Shape = Enum.ParticleEmitterShape.Disc
		embers.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		embers.Speed = NumberRange.new(10, 22)
		embers.Acceleration = Vector3.new(0, 14, 0)
		embers.Rate = 45
		embers.Lifetime = NumberRange.new(1.2, 2.2)
		embers.LightEmission = 1
		embers.LightInfluence = 0
		embers.Brightness = 8
		embers.Color = ColorSequence.new(Color3.fromRGB(255, 232, 165), Color3.fromRGB(248, 92, 45))
		embers.Size = NumberSequence.new(0.45, 0)
		embers.Parent = emberHost

		if cc and backdrop then
			waitFrames(17)
			backdrop:Destroy()
			TweenService:Create(cc, TweenInfo.new(0.48, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Brightness = 0,
				TintColor = Color3.new(1, 1, 1),
			}):Play()
			Debris:AddItem(cc, 0.55)
		end

		-- Drive counter-rotating cutout shell expansion over 1.35s (Quad.Out)
		local expandStart = os.clock()
		local expandDur = 1.35
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			local elapsed = os.clock() - expandStart
			local a = math.clamp(elapsed / expandDur, 0, 1)
			local eased = 1 - (1 - a) ^ 2
			local r = 4 + (maxRadius - 4) * eased

			coreShell.Size = Vector3.new(2 * r, r, 2 * r)
			midShell.Size = Vector3.new(2.08 * r, 1.04 * r, 2.08 * r)
			outerShell.Size = Vector3.new(2.16 * r, 1.08 * r, 2.16 * r)
			darkSkirt.Size = Vector3.new(2.28 * r, 0.24 * r, 2.28 * r)

			midShell.CFrame = CFrame.new(epicenter) * CFrame.Angles(0, math.rad(elapsed * 36), 0)
			outerShell.CFrame = CFrame.new(epicenter) * CFrame.Angles(0, math.rad(-elapsed * 24), 0)

			if a > 0.65 then
				local fade = (a - 0.65) / 0.35
				coreShell.Transparency = 0.05 + 0.95 * fade
				midShell.Transparency = 0.12 + 0.88 * fade
				outerShell.Transparency = 0.22 + 0.78 * fade
				darkSkirt.Transparency = 0.05 + 0.95 * (fade ^ 1.4)
			end

			if a >= 1 then
				conn:Disconnect()
				coreShell:Destroy()
				midShell:Destroy()
				outerShell:Destroy()
				darkSkirt:Destroy()
				embers.Enabled = false
				Debris:AddItem(folder, 2.4)
			end
		end)
	end)
end

-- 2. #62: 3-Swap Modular Meteor Rain (4 Invariant Layers + 3 Swapped Elemental Physics Layers)
function ExplosionsAndMeteors.SpawnMeteorRain(
	center: Vector3,
	radius: number,
	duration: number,
	profile: MeteorProfile,
	assets: MeteorAssets
)
	local folder = Instance.new("Folder")
	folder.Name = "VFX_ModularMeteorRain"
	folder.Parent = workspace

	task.spawn(function()
		local endTime = os.clock() + duration
		while os.clock() < endTime do
			local angle = math.random() * math.pi * 2
			local dist = math.sqrt(math.random()) * radius
			local hitPos = center + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
			local startPos = hitPos + Vector3.new(25, 50, -10) -- ~62-degree slant
			local flightTime = 0.46 + math.random() * 0.08

			local meteor = Instance.new("Part")
			meteor.Shape = Enum.PartType.Ball
			meteor.Material = Enum.Material.Neon
			meteor.Color = profile.CoreColor
			meteor.Anchored = true
			meteor.CanCollide = false
			meteor.CanQuery = false
			meteor.Size = Vector3.new(2.0, 2.0, 2.0)
			meteor.CFrame = CFrame.lookAt(startPos, hitPos)
			meteor.Parent = folder

			-- Invariant L2: 4-pt nose glint
			local glint = Instance.new("ParticleEmitter")
			glint.Texture = assets.GlintTex
			glint.LockedToPart = true
			glint.Rate = 24
			glint.Lifetime = NumberRange.new(0.08)
			glint.Speed = NumberRange.new(0)
			glint.LightEmission = 1
			glint.LightInfluence = 0
			glint.Brightness = 5
			glint.Color = ColorSequence.new(profile.CoreColor)
			glint.Size = NumberSequence.new(2.4, 0.4)
			glint.Parent = meteor

			-- Swap 1: Contrail LE & Color (Ice frost mist LE=0.15 vs Fire soot LE=0)
			local contrail = Instance.new("ParticleEmitter")
			contrail.Texture = assets.SmokeTex
			contrail.LockedToPart = false
			contrail.Rate = 52
			contrail.Lifetime = NumberRange.new(0.7, 1.0)
			contrail.Speed = NumberRange.new(1, 4)
			contrail.Drag = 3
			contrail.LightEmission = profile.ContrailLE
			contrail.LightInfluence = if profile.ContrailLE == 0 then 0.25 else 0.1
			contrail.Color = ColorSequence.new(profile.ContrailColor)
			contrail.Size = NumberSequence.new(1.2, 3.2)
			contrail.Transparency = NumberSequence.new(0.4, 1)
			contrail.Parent = meteor

			local move = TweenService:Create(
				meteor,
				TweenInfo.new(flightTime, Enum.EasingStyle.Linear),
				{ CFrame = CFrame.lookAt(hitPos, hitPos + (hitPos - startPos).Unit) }
			)
			move:Play()

			move.Completed:Connect(function()
				glint.Enabled = false
				contrail.Enabled = false
				meteor.Transparency = 1

				local imp = Instance.new("Part")
				imp.Anchored = true
				imp.CanCollide = false
				imp.CanQuery = false
				imp.Transparency = 1
				imp.Size = Vector3.new(0.5, 0.5, 0.5)
				imp.CFrame = CFrame.new(hitPos + Vector3.new(0, 0.08, 0))
				imp.Parent = folder

				-- Invariant L4: Ground Shock Ring
				local ring = Instance.new("ParticleEmitter")
				ring.Texture = assets.RingTex
				ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
				ring.EmissionDirection = Enum.NormalId.Top
				ring.Speed = NumberRange.new(0.01)
				ring.Lifetime = NumberRange.new(0.25)
				ring.LightEmission = 0.85
				ring.LightInfluence = 0
				ring.Brightness = 4
				ring.Color = ColorSequence.new(profile.CoreColor, profile.MidColor)
				ring.Size = NumberSequence.new(1.5, 11.5)
				ring.Transparency = NumberSequence.new(0.15, 1)
				ring.Rate = 0
				ring.Parent = imp
				ring:Emit(1)

				-- Invariant L5: Spiky Impact Crown
				local crown = Instance.new("ParticleEmitter")
				crown.Texture = assets.SpikeTex
				crown.Orientation = Enum.ParticleOrientation.VelocityParallel
				crown.EmissionDirection = Enum.NormalId.Top
				crown.SpreadAngle = Vector2.new(68, 68)
				crown.Speed = NumberRange.new(12, 26)
				crown.Drag = 4
				crown.Squash = NumberSequence.new(-1.3)
				crown.Lifetime = NumberRange.new(0.18, 0.26)
				crown.LightEmission = 1
				crown.LightInfluence = 0
				crown.Brightness = 4
				crown.Color = ColorSequence.new(profile.CoreColor, profile.MidColor)
				crown.Size = NumberSequence.new(2.4, 0.6)
				crown.Rate = 0
				crown.Parent = imp
				crown:Emit(12)

				-- Swap 2: Elemental Ejecta (Snowflakes Acc=-14 vs Rising Embers Acc=+10)
				local ejecta = Instance.new("ParticleEmitter")
				ejecta.Texture = profile.EjectaTex
				ejecta.EmissionDirection = Enum.NormalId.Top
				ejecta.SpreadAngle = Vector2.new(80, 80)
				ejecta.Speed = NumberRange.new(14, 28)
				ejecta.Drag = 4.2
				ejecta.Acceleration = Vector3.new(0, profile.EjectaAccelY, 0)
				ejecta.RotSpeed = NumberRange.new(-110, 110)
				ejecta.Lifetime = NumberRange.new(0.45, 0.75)
				ejecta.LightEmission = 0.9
				ejecta.LightInfluence = 0
				ejecta.Color = ColorSequence.new(profile.CoreColor, profile.MidColor)
				ejecta.Size = NumberSequence.new(if profile.EjectaAccelY < 0 then 1.2 else 0.35, 0.05)
				ejecta.Rate = 0
				ejecta.Parent = imp
				ejecta:Emit(14)

				-- Swap 3: Ground Footprint + Optional LE=0 Dark Scorch Underlay
				if profile.HasDarkScorch then
					local scorch = Instance.new("ParticleEmitter")
					scorch.Texture = assets.FootprintTex
					scorch.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
					scorch.EmissionDirection = Enum.NormalId.Top
					scorch.Speed = NumberRange.new(0.01)
					scorch.Lifetime = NumberRange.new(profile.FootprintLife + 0.45)
					scorch.LightEmission = 0
					scorch.LightInfluence = 0
					scorch.Color = ColorSequence.new(Color3.fromRGB(24, 18, 18))
					scorch.Size = NumberSequence.new(9.5)
					scorch.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.7, 0.25), NumberSequenceKeypoint.new(1, 1) })
					scorch.ZOffset = -0.5
					scorch.Rate = 0
					scorch.Parent = imp
					scorch:Emit(1)
				end

				local fp = Instance.new("ParticleEmitter")
				fp.Texture = assets.FootprintTex
				fp.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
				fp.EmissionDirection = Enum.NormalId.Top
				fp.Speed = NumberRange.new(0.01)
				fp.Lifetime = NumberRange.new(profile.FootprintLife)
				fp.LightEmission = 0.8
				fp.LightInfluence = 0
				fp.Color = ColorSequence.new(profile.FootprintColor)
				fp.Size = NumberSequence.new(9.0)
				fp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.55, 0.35), NumberSequenceKeypoint.new(1, 1) })
				fp.Rate = 0
				fp.Parent = imp
				fp:Emit(1)

				Debris:AddItem(meteor, 1.1)
				Debris:AddItem(imp, profile.FootprintLife + 0.65)
			end)

			task.wait(0.24 + math.random() * 0.14) -- 3.0-3.5 meteors/sec cadence
		end
		Debris:AddItem(folder, 3.0)
	end)
end

return ExplosionsAndMeteors
```

---

## 3. How to Mutate & Hybridize for Unseen Effects

- **Mutation 1 — Off-Screen Mortar Volley (`#60B` Fire Nest):** Launch `14–18` meteors **upward off the top of the screen** (`Vy = +82..100, g = -185`, dragging `2.2s` `Trail`s) so they hang out of frame for `~1s` before carpeting the ground in `450ms` bursts with `2.2s` trailing fire curtains lingering longest.
- **Mutation 2 — `250ms` Trojan-Horse Rune Reveal (`#50 S18`):** Hide `3` interlocking rotating golden 3D rune spheres (`Trans = 0.25, LE = 0.5`) *inside* a swirling firestorm (`Life = 0.25s`). At climax cutoff, disable the fire emitters so the flames peel away in `250ms` unveiling the spinning celestial mechanism inside.
- **Mutation 3 — Prismatic Dandelion Firework (`#68`):** Follow a `4.0s` conical rainbow spiral with a `15°`-tilted ring of `32` high-drag (`Drg = 4.5`) discrete orbs over a low-`LE` (`0.25`) dark-sapphire smoke cavity, then trigger 3 staggered complementary off-center `VP` dandelion pops at `+0.55s` and `+1.15s`.
- **Hybrid Recipe (Nuke × Dual-Orb Fusion × Orbital Sky-Swap):** Lead with Optical Venn Merge (`#17`) + `2.0s` quiet bubble valley (`#47`), execute a `33ms` black smash-cut to a `TrussPart` satellite (`#36`), fire `TriggerCutoutMeshNuke`, and snap back to bright midday sky mid-pillar while ragdolling basalt debris (`#36`, `#61`).
