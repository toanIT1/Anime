# Archetype Manual — Ground Shockwaves, Craters & Debris

**Proven Benchmarks:** `#01` (`Thunder Dragon` Anchored Crater + Crack Decal), `#04` (4B **Pre-Explosion Rubble `200ms` Early**), `#06` (Daylight Dust Ring + Scorch Decal), `#11` & `#12` & `#13 A1` (2-Layer Cooling Lava/Snowflake/Lightning Decals), `#13 A8/B13` (Client `"VFXDebris"` Cubes + High-Arc Ballistic Rock Rain), `#15` (`Storm Burst` `GlobalWind` Shards + 32-Spoke Pinwheel), `#17` (`Hollow Purple` Stepped Trench + `Trail`-Anchored Monolithic Cubes), `#25` & `#37` (Distance-Sampled Trench Berms), `#33` (Dual-Ring Inner/Outer Crater), `#38` & `#41` (Concrete V-Canyon Wedges & Raycast-Matched Studs Slabs), `#50 S04/S18` (`24` Dark `Refl=0.15` Slabs + `270°` Basalt Canyon), `#61` (`100ms` B&W Mid-Flash Crater Concealment), `#73B` (`Size.Y = 0.135` Razor `Disc` Shockwave Ring).

---

## 1. Core Engineering Signatures

Ground destruction is what turns a "floating Roblox particle toy" into a heavyweight anime impact. Follow six strict engineering laws:

1. **Client-Only Debris & `"VFXDebris"` CollisionGroup (`#01`, `#13 A8`, `#17`):** NEVER spawn cosmetic rubble on the server and NEVER overlap unanchored `CanCollide = true` crater wedges (they explode physics!).
   - **Crater Slabs / Berms:** `Anchored = true, CanCollide = false, CanQuery = false`. Tween up from buried `Y - 6` in **`60–140ms` (`Back.Out`)**, hold **`1.4–3.8s`**, then sink cleanly (`Quad.In`, `0.35–0.80s`) before `Destroy()`.
   - **Dynamic Tumbling Cubes (`8–20` max):** Spawn client-side in non-player-colliding `CollisionGroup = "VFXDebris"`, launch with `AssemblyLinearVelocity` + `AssemblyAngularVelocity`, then shrink (`0.35s`) before `Debris:AddItem`.
2. **Mid-Flash Concealment OR Pre-Flash Telegraph (`#04`, `#61`):** Never pop static crater slabs in flat daylight frames! Either:
   - Hide the `60ms Back.Out` crater rise **inside a `100ms` `CC(Sat=-1)` impact flash** (`#61`), OR
   - Pop rubble slabs **`200ms` BEFORE** the white explosion dome ignites (`#04 4B`) to sell upward seismic pressure!
3. **Dual-Ring & Material-Matched Arena Coupling (`#33`, `#41`):**
   - **Dual-Ring Crater (`#33`):** Inner ring (`R = 5.5, N = 13, tilt = 40°–55°`) + Outer ring (`R = 11.5, N = 11, tilt = 15°–28°`) reading dramatically denser than a single circle.
   - **Floor Sampling (`#41`):** Raycast downward and copy the hit part's `Color` and `Material` (or use dark `Slate/Basalt #141820, Reflectance = 0.12` for `> 10:1` contrast against bright spells `#50 S04`).
4. **`Trail`-Anchored Monolithic Debris (`#17`):** Attach thin white `Trail`s (`Att0/1 = ±0.4Y, RGB(235,240,248), LE = 0.65, Life = 0.45s, WidthScale 0.28 -> 0`) to giant hurled `5×9×5` rubble monoliths (`Vy = 55–90`) so flying debris paints crisp kinetic motion arcs across the sky!
5. **2-Layer Decoupled Cooling Ground Fissures (`#11`, `#12`, `#13 A1`, `#29`, `#40C`, `#58`):**
   - **Bottom (`Y + 0.02`):** `LE = 0` matte black crack / scorch / frosted shadow `Decal` (`Tr = 0.08`, holds `2.0–4.5s`).
   - **Top (`Y + 0.05`):** Emissive `SurfaceGui(LI = 0, Brightness = 4–6)` lava / cyan / frost veins that cool (`#FFF08C -> #DC2800`) and vanish **`0.5–0.9s` BEFORE** the black scar fades!
6. **Multi-Ring Shockwave Stack (`#15`, `#73B`):** Combine (a) 2–3 staggered (`60ms`) `VelocityPerpendicular` floor rings (`Size 2 -> 34..52, Quart.Out`), (b) an engine-native **`Disc + Volume + ShapePartial = 0` razor ground ring at `Size = (2R, 0.135, 2R)`** (`#73B`), and (c) a `32`-spoke pinwheel wheel (`LE = 0` dark back `Z = -0.8` + `LE = 0.9` bright front `Z = 0`, `#15`).

---

## 2. Production `--!strict` Luau Blueprint (`CraterAndShockwaveKit`)

```luau
--!strict
-- Production AAA Dual-Ring Basalt Crater + Trail-Anchored Monoliths + 2-Layer Cooling Fissure + Razor Ring
-- Synthesized from #11, #13 B13, #17, #33, #41, #50 S04, #61, #73B

local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

export type CraterOptions = {
	InnerRadius: number,
	InnerCount: number,
	OuterRadius: number,
	OuterCount: number,
	HoldDuration: number,
	MatchFloorMaterial: boolean,
	FallbackColor: Color3,
	FallbackMaterial: Enum.Material,
}

local GroundDestruction = {}

local function raycastGround(pos: Vector3, rayParams: RaycastParams?): (Vector3, Vector3, BasePart?)
	local res = workspace:Raycast(pos + Vector3.new(0, 8, 0), Vector3.new(0, -40, 0), rayParams)
	if res then
		return res.Position, res.Normal, res.Instance
	end
	return pos, Vector3.yAxis, nil
end

-- 1. #33 + #61 + #41: Dual-Ring Raycast-Grounded Crater (Anchored, CanCollide=false, Back.Out -> Hold -> Quad.In)
function GroundDestruction.SpawnDualRingCrater(
	epicenter: Vector3,
	opts: CraterOptions,
	rayParams: RaycastParams?
): Folder
	local folder = Instance.new("Folder")
	folder.Name = "VFX_DualRingCrater"
	folder.Parent = workspace

	local gndPos, gndNormal, hitPart = raycastGround(epicenter, rayParams)
	local slabColor = if opts.MatchFloorMaterial and hitPart then hitPart.Color else opts.FallbackColor
	local slabMat = if opts.MatchFloorMaterial and hitPart then hitPart.Material else opts.FallbackMaterial

	local rings = {
		{ Radius = opts.InnerRadius, Count = opts.InnerCount, TiltMin = 40, TiltMax = 55, Scale = 1.0 },
		{ Radius = opts.OuterRadius, Count = opts.OuterCount, TiltMin = 15, TiltMax = 28, Scale = 1.45 },
	}

	local upBasis = CFrame.lookAt(gndPos, gndPos + Vector3.zAxis, gndNormal)

	for _, ring in rings do
		local circumference = 2 * math.pi * ring.Radius
		local slabW = (circumference / math.max(ring.Count, 1)) * 1.12

		for i = 1, ring.Count do
			local angle = (i - 1) * (2 * math.pi / ring.Count) + (math.random() - 0.5) * 0.14
			local localOff = Vector3.new(math.cos(angle) * ring.Radius, 0, math.sin(angle) * ring.Radius)
			local worldPt = (upBasis * CFrame.new(localOff)).Position

			local tiltDeg = -(ring.TiltMin + math.random() * (ring.TiltMax - ring.TiltMin))
			local slabH = (2.6 + math.random() * 1.8) * ring.Scale
			local slabD = (3.4 + math.random() * 2.0) * ring.Scale

			local lookOut = CFrame.lookAt(worldPt, gndPos, gndNormal)
				* CFrame.Angles(math.rad(tiltDeg), 0, math.rad((math.random() - 0.5) * 14))
			local restCF = lookOut * CFrame.new(0, slabH * 0.22, 0)
			local buriedCF = restCF * CFrame.new(0, -slabH * 1.4, 0)

			local slab = Instance.new("Part")
			slab.Name = "CraterSlab"
			slab.Material = slabMat
			slab.Color = slabColor
			slab.Reflectance = 0.12 -- Subtle dark specular edge (#50 S04)
			slab.Anchored = true
			slab.CanCollide = false
			slab.CanQuery = false
			slab.Size = Vector3.new(slabW, slabH, slabD)
			slab.CFrame = buriedCF
			slab.Parent = folder

			-- Rapid 85ms Back.Out pop (conceals cleanly inside 100ms B&W impact flash #61!)
			TweenService:Create(
				slab,
				TweenInfo.new(0.085, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ CFrame = restCF }
			):Play()

			-- Staggered sink-out
			task.delay(opts.HoldDuration + math.random() * 0.35, function()
				if not slab.Parent then
					return
				end
				TweenService:Create(
					slab,
					TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ CFrame = buriedCF, Transparency = 1 }
				):Play()
			end)
		end
	end

	Debris:AddItem(folder, opts.HoldDuration + 1.25)
	return folder
end

-- 2. #17 + #13 B13: Client-Side Trail-Anchored Monolithic Debris & High-Arc Rock Rain
function GroundDestruction.LaunchTrailAnchoredMonoliths(
	epicenter: Vector3,
	count: number,
	debrisColor: Color3,
	trailColor: Color3,
	collisionGroup: string? -- Set to non-player-colliding "VFXDebris" if registered
)
	local folder = Instance.new("Folder")
	folder.Name = "VFX_TrailMonoliths"
	folder.Parent = workspace

	for _ = 1, math.min(count, 16) do
		local cube = Instance.new("Part")
		cube.Name = "DebrisMonolith"
		cube.Material = Enum.Material.Slate
		cube.Color = debrisColor
		cube.Anchored = false
		cube.CanCollide = true
		cube.CanQuery = false
		if collisionGroup then
			pcall(function()
				cube.CollisionGroup = collisionGroup
			end)
		end
		local sx = 2.2 + math.random() * 3.4
		local sy = 3.0 + math.random() * 4.5
		local sz = 2.0 + math.random() * 3.0
		cube.Size = Vector3.new(sx, sy, sz)

		local angle = math.random() * math.pi * 2
		local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
		cube.CFrame = CFrame.new(epicenter + radial * (2 + math.random() * 5) + Vector3.new(0, 2.5, 0))
			* CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		cube.Parent = folder

		-- Thin luminous Trail anchored to monolith edges (#17)
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, sy * 0.4, 0)
		a0.Parent = cube
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -sy * 0.4, 0)
		a1.Parent = cube

		local tr = Instance.new("Trail")
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.LightEmission = 0.65
		tr.LightInfluence = 0
		tr.Lifetime = 0.45
		tr.MinLength = 0.08
		tr.Color = ColorSequence.new(trailColor)
		tr.WidthScale = NumberSequence.new(0.28, 0)
		tr.Transparency = NumberSequence.new(0.2, 1)
		tr.Parent = cube

		-- Ballistic high-arc launch so rocks rain back into frame during Tier 4 aftermath!
		local horizSpd = 18 + math.random() * 26
		local vertSpd = 52 + math.random() * 38
		cube.AssemblyLinearVelocity = radial * horizSpd + Vector3.new(0, vertSpd, 0)
		cube.AssemblyAngularVelocity = Vector3.new(
			(math.random() * 2 - 1) * 7,
			(math.random() * 2 - 1) * 7,
			(math.random() * 2 - 1) * 7
		)

		task.delay(1.85 + math.random() * 0.4, function()
			if cube.Parent then
				tr.Enabled = false
				TweenService:Create(
					cube,
					TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ Size = Vector3.new(0.1, 0.1, 0.1), Transparency = 1 }
				):Play()
			end
		end)
	end

	Debris:AddItem(folder, 2.75)
end

-- 3. #11 + #12 + #29 + #58: 2-Layer Decoupled Cooling Ground Fissure (Glow cools 0.9s BEFORE black crack!)
function GroundDestruction.SpawnTwoLayerCoolingFissure(
	epicenter: Vector3,
	diameter: number,
	darkCrackTex: string,
	glowVeinTex: string,
	hotColor: Color3,
	coolColor: Color3,
	rayParams: RaycastParams?
)
	local gndPos, gndNormal = raycastGround(epicenter, rayParams)
	local folder = Instance.new("Folder")
	folder.Name = "VFX_CoolingFissure"
	folder.Parent = workspace

	local baseCF = CFrame.lookAt(gndPos, gndPos + Vector3.zAxis, gndNormal)

	-- Bottom Layer (Y + 0.02): Persistent LE=0 Matte-Black Crack Decal (lives 2.6s)
	local darkPlate = Instance.new("Part")
	darkPlate.Anchored = true
	darkPlate.CanCollide = false
	darkPlate.CanQuery = false
	darkPlate.Transparency = 1
	darkPlate.Size = Vector3.new(diameter, 0.05, diameter)
	darkPlate.CFrame = baseCF * CFrame.new(0, 0.02, 0)
	darkPlate.Parent = folder

	local darkDecal = Instance.new("Decal")
	darkDecal.Face = Enum.NormalId.Top
	darkDecal.Texture = darkCrackTex
	darkDecal.Color3 = Color3.fromRGB(9, 8, 12)
	darkDecal.Transparency = 0.08
	darkDecal.Parent = darkPlate

	-- Top Layer (Y + 0.05): Emissive SurfaceGui Veins (cools hot -> cool -> fades in 1.15s!)
	local glowPlate = Instance.new("Part")
	glowPlate.Anchored = true
	glowPlate.CanCollide = false
	glowPlate.CanQuery = false
	glowPlate.Transparency = 1
	glowPlate.Size = Vector3.new(diameter, 0.05, diameter)
	glowPlate.CFrame = baseCF * CFrame.new(0, 0.05, 0)
	glowPlate.Parent = folder

	local sgui = Instance.new("SurfaceGui")
	sgui.Face = Enum.NormalId.Top
	sgui.LightInfluence = 0
	sgui.Brightness = 5.0
	sgui.Parent = glowPlate

	local img = Instance.new("ImageLabel")
	img.Size = UDim2.fromScale(1, 1)
	img.BackgroundTransparency = 1
	img.Image = glowVeinTex
	img.ImageColor3 = hotColor
	img.ImageTransparency = 0
	img.Parent = sgui

	-- Phase A (0 -> 0.55s): Thermal color cooling hotColor -> coolColor
	TweenService:Create(
		img,
		TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ ImageColor3 = coolColor }
	):Play()

	-- Phase B (+0.55s -> +1.15s): Glow veins extinguish while black crack remains razor crisp!
	task.delay(0.55, function()
		if img.Parent then
			TweenService:Create(
				img,
				TweenInfo.new(0.60, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ ImageTransparency = 1 }
			):Play()
		end
	end)

	-- Phase C (+2.05s -> +2.75s): Matte-black crack scar fades LAST (+0.90s solo linger!)
	task.delay(2.05, function()
		if darkDecal.Parent then
			TweenService:Create(
				darkDecal,
				TweenInfo.new(0.70, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Transparency = 1 }
			):Play()
		end
	end)

	Debris:AddItem(folder, 2.95)
end

-- 4. #15 + #73B: Staggered Multi-Ring Ground Shockwave + Expanding Razor Disc Ring
function GroundDestruction.EmitGroundShockwave(
	epicenter: Vector3,
	maxDiameter: number,
	ringTex: string,
	starTex: string,
	coreColor: Color3,
	midColor: Color3,
	rayParams: RaycastParams?
)
	local gndPos = raycastGround(epicenter, rayParams)
	local folder = Instance.new("Folder")
	folder.Name = "VFX_GroundShockwave"
	folder.Parent = workspace

	-- 3 Staggered VelocityPerpendicular Floor Ripples (60ms cadence)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.CFrame = CFrame.new(gndPos + Vector3.new(0, 0.14, 0))
	anchor.Parent = folder

	for i = 1, 3 do
		task.delay((i - 1) * 0.06, function()
			if not anchor.Parent then
				return
			end
			local pe = Instance.new("ParticleEmitter")
			pe.Texture = ringTex
			pe.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			pe.EmissionDirection = Enum.NormalId.Top
			pe.LockedToPart = true
			pe.Speed = NumberRange.new(0.01)
			pe.Rate = 0
			pe.Lifetime = NumberRange.new(0.38 + i * 0.12)
			pe.LightEmission = 0.9
			pe.LightInfluence = 0
			pe.Brightness = 5
			pe.Color = ColorSequence.new(coreColor, midColor)
			pe.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 2.5),
				NumberSequenceKeypoint.new(0.35, maxDiameter * (0.65 + i * 0.12)),
				NumberSequenceKeypoint.new(1, maxDiameter * (0.85 + i * 0.15)),
			})
			pe.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.08),
				NumberSequenceKeypoint.new(1, 1),
			})
			pe.Parent = anchor
			pe:Emit(1)
		end)
	end

	-- Engine-Native Razor Ground Ring (#73B: Disc + Volume + ShapePartial = 0 + Size.Y = 0.135)
	local discHost = Instance.new("Part")
	discHost.Anchored = true
	discHost.CanCollide = false
	discHost.CanQuery = false
	discHost.Transparency = 1
	discHost.Size = Vector3.new(4, 0.135, 4)
	discHost.CFrame = CFrame.new(gndPos + Vector3.new(0, 0.069, 0))
	discHost.Parent = folder

	local razorRing = Instance.new("ParticleEmitter")
	razorRing.Texture = starTex
	razorRing.Shape = Enum.ParticleEmitterShape.Disc
	razorRing.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	razorRing.ShapePartial = 0
	razorRing.EmissionDirection = Enum.NormalId.Top
	razorRing.LockedToPart = true
	razorRing.Speed = NumberRange.new(0)
	razorRing.Rate = 240
	razorRing.Lifetime = NumberRange.new(0.28, 0.42)
	razorRing.LightEmission = 0
	razorRing.LightInfluence = 0
	razorRing.Brightness = 10 -- Unlit-HDR alpha sparkle ring
	razorRing.Color = ColorSequence.new(coreColor)
	razorRing.Size = NumberSequence.new(0.9, 0)
	razorRing.Parent = discHost

	TweenService:Create(
		discHost,
		TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Size = Vector3.new(maxDiameter, 0.135, maxDiameter) }
	):Play()

	task.delay(0.42, function()
		razorRing.Enabled = false
	end)
	Debris:AddItem(folder, 1.35)
end

return GroundDestruction
```

---

## 3. How to Mutate & Hybridize for Unseen Effects

- **Mutation 1 — V-Canyon Concrete Displacement (`#38`, `#41`):** Replace radial ring placement with two parallel rows along `-LookVector` (`x = ±(8 + z * tan(θ) * 0.72)`), tilted outward `±25°–40°` to cleave a dramatic directional shockwave canyon.
- **Mutation 2 — `GlobalWind` Shards & Pinwheel Iris (`#15` Storm Burst):** Set `WindAffectsDrag = true` (`Drag = 1.8`) on `40` `LE = 0, Z = +1.2` anti-whiteout matte shards and `VP` needles over a 32-spoke pinwheel crater so arena wind bends the entire debris wake organically.
- **Mutation 3 — Living Nature / Crystal / Bone Grounding (`#13 B4`, `#69`):** Swap `Slate` crater slabs for upward-popping emerald thorn vines + flowers (desaturating to dead olive `#4E4C2C` while shedding `LE = 0` leaves on retract) or tilted `Glass/Ice` shards inside `1.04×` transient `Neon` shells.
- **Hybrid Recipe (Ground Destruction × Any Archetype):** Every beam, melee finisher, meteor, elemental strike, or domain slam can call `SpawnDualRingCrater` (concealed inside a `100ms` impact flash) + `SpawnTwoLayerCoolingFissure` + `EmitGroundShockwave` in 3 lines to instantly upgrade floating VFX into AAA arena-coupled destruction!
