# Archetype Manual — Projectiles, Portals & Barrages

**Proven Benchmarks:** `#13 A5/B2` (`Dimensional Portal` Skeleton Collapse, `Music Prism` Tri-Hue Ricochet), `#22B` (`Holy Piercings` Gate-of-Babylon Mach-Hoop Lances), `#44` (`Blackhole` Shaderless Gargantua Lensing + Budgeted Physics), `#46` (`Purple Flipbook` Zero-Blink `Z=-1/0/+1` Dark-Core Portal), `#50 S03/S14/S22` (`5-Portal` Mirror & Butterflies, Golden Pinball Bumper Web, Triple Cryo-Spears), `#59C` (`3-Ring Z-Staggered Emerald Portal Barrage`), `#64 C02/C13` (`Counter-Rotating Broken Rings`, `Stacked Double-Ring Batteries`), `#65` (`Ice Blitz` Vortex-Disc + Ground-Anchor Stem), `#70` (`Raiden Eye` `ZOffset` Dark-Iris + `Squash` Closure), `#72` (`Arrow Rain` Zero-Raycast `θ/τ` 3-Tier Volley).

---

## 1. Core Engineering Signatures

1. **Zero-Raycast Calibrated Vertical Volley (`#72` Arrow Rain):** Never run 30 raycasts per second for arrow/spear rain! Anchor sky portal at height `H = 16–20` above radius `R = 5.85`:
   - `spreadDeg = math.deg(math.atan2(0.92 * R, H))` (`≈ 18°`)
   - `flightTime τ = H / Speed` (`18 / 160 = 0.1125s`) -> clamp arrow `Lifetime = NumberRange.new(0.96 * τ, 1.04 * τ)` so arrows terminate **flush on the ground with zero underground clipping!**
   - Start floor `Disc` ripples & ricochets at **`+τ`**, and on `Stop()`, kill sky portal first and keep floor ripples running **`+τ + 0.04s`** so the final arrows land cleanly. Keep the floor magic circle **`2.5×` dimmer** (`T = 0.48, LE = 0.65, B = 1.4`) than impact ripples (`B = 2.8`).
2. **Mach-Hoop Lance Volley (`#22B`, `#59C`):** Give fast projectiles instant speed readability by parking `3–4` world-locked `VelocityPerpendicular` Mach rings along their flight path (`15% / 45% / 75%` distance) via `task.delay(travel * frac)` + `3` Z-staggered barrel rings (`1.0× / 0.78× / 0.52×` at `ΔZ = ±0.4`).
3. **Portal Construction & Skeleton Collapse (`#13 A5`, `#46`, `#64 C02`):**
   - **Zero-Blink Continuous Loop (`#46`):** `Rate = 0, Lifetime = 99999, FlipbookMode = Loop, Emit(1)` across `Z = -1` (outer corona `LE=0.85`), `Z = 0` (fire ring `LE=1`), and `Z = +1` (dark core stencil `LE=0 #1B001C`).
   - **Skeleton Shutdown (`#13 A5`):** Kill dark void, swirl disc, core star, and `PointLight` **FIRST**, emitting collapse sparks while the **bare neon outer rings linger solo for `+280ms`** before snapping shut (`Quad.In 0.20s`).
   - **Counter-Rotating Broken Rings (`#64 C02`):** Offset `3` segmented rings by `ΔY = 0.05` spinning `+90°/s` vs `-135°/s` so flat portals read rich from gameplay angles.
4. **Shaderless Gargantua Black Hole + FPS-Safe Physics (`#44`):**
   - Intersect 1 world-horizontal XZ accretion disk (`FaceCamera=false`) with 1 `FacingCamera` **Double Photon Ring (`r=1.00` + `r=0.58` + `#000243` gap, `Z=+0.6`)** + `#000008` Event Horizon ball + dual-speed `Sphere/Surface/Inward` suction (`10:1` fast needles `Spd 65..90` + slow orbs `Spd 26..42`) + `Z = -3.5 LE = 0` dark halo.
   - **Physics Budget:** Poll `workspace:GetPartBoundsInRadius` at **`4Hz (0.25s)`**, hard-cap **`<= 30` unanchored non-colliding bodies (`Mass < 80`)**, apply `pull = clamp(1800/d², 25, 160)`, `swirl = clamp(950/d, 35, 110)`, `clampY = -dy * 14`.
5. **Dimensional Eye / Seal `Squash` Closure (`#70`):** Stack `Z = -0.25` smoke halo, **`Z = -0.15 LE = 0` `#0E0C1A` dark iris mask**, `Z = 0` eye frame, `Z = +0.12` spinning crest, `Z = +0.25` lightning, and `Z = +0.40` `33ms` swap flash; collapse all layers together via **`Squash: 0 -> 0 (t=0.76) -> 2.2 (t=0.92) -> 2.8 (t=1.0)`** into a razor slash + `Grid4x4` segmented-dash dissolution!

---

## 2. Production `--!strict` Luau Blueprint (`PortalVolleyAndSingularity`)

```luau
--!strict
-- Production AAA Zero-Raycast Arrow/Spear Volley + Mach-Hoop Lance + FPS-Safe Gargantua Black Hole
-- Synthesized from #22B, #44, #46, #70, #72

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

export type VolleyPalette = {
	CoreColor: Color3,
	MidColor: Color3,
	CircleColor: Color3,
}

export type VolleyAssets = {
	PortalCoreTex: string,
	RingTex: string,
	ArrowTex: string,
	MagicCircleTex: string,
	SparkTex: string,
}

export type ActiveHandle = {
	Stop: (self: ActiveHandle) -> (),
}

local PortalsAndBarrages = {}

-- 1. #72: Height-Calibrated Zero-Raycast 3-Tier Vertical Volley (Zero underground arrow clipping!)
function PortalsAndBarrages.StartVerticalVolley(
	groundCenter: Vector3,
	radius: number,
	skyHeight: number,
	arrowSpeed: number,
	fireRate: number,
	palette: VolleyPalette,
	assets: VolleyAssets
): ActiveHandle
	local folder = Instance.new("Folder")
	folder.Name = "VFX_VerticalVolleyAoE"
	folder.Parent = workspace

	local tau = skyHeight / math.max(arrowSpeed, 10) -- Exact flight time!
	local spreadDeg = math.deg(math.atan2(0.92 * radius, skyHeight))

	-- Tier 1: Sky Portal (Y + skyHeight)
	local skyPart = Instance.new("Part")
	skyPart.Anchored = true
	skyPart.CanCollide = false
	skyPart.CanQuery = false
	skyPart.Transparency = 1
	skyPart.Size = Vector3.new(1, 1, 1)
	skyPart.CFrame = CFrame.new(groundCenter + Vector3.new(0, skyHeight, 0))
	skyPart.Parent = folder

	local portalCore = Instance.new("ParticleEmitter")
	portalCore.Texture = assets.PortalCoreTex
	portalCore.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	portalCore.EmissionDirection = Enum.NormalId.Bottom
	portalCore.LockedToPart = true
	portalCore.Speed = NumberRange.new(0.01)
	portalCore.Rate = 6
	portalCore.Lifetime = NumberRange.new(0.6, 0.9)
	portalCore.RotSpeed = NumberRange.new(-35, 35)
	portalCore.LightEmission = 1
	portalCore.LightInfluence = 0
	portalCore.Brightness = 4.5
	portalCore.Color = ColorSequence.new(palette.CoreColor, palette.MidColor)
	portalCore.Size = NumberSequence.new(3.4, 4.5)
	portalCore.Parent = skyPart

	for idx, rotSpd in { 85, -110 } do
		local ring = Instance.new("ParticleEmitter")
		ring.Name = "PortalRing_" .. tostring(idx)
		ring.Texture = assets.RingTex
		ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		ring.EmissionDirection = Enum.NormalId.Bottom
		ring.LockedToPart = true
		ring.Speed = NumberRange.new(0.01)
		ring.Rate = 5
		ring.Lifetime = NumberRange.new(0.9)
		ring.RotSpeed = NumberRange.new(rotSpd)
		ring.LightEmission = 0.85
		ring.LightInfluence = 0
		ring.Brightness = 2.4
		ring.Color = ColorSequence.new(palette.MidColor)
		ring.Size = NumberSequence.new(4.6, 5.8)
		ring.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		ring.Parent = skyPart
	end

	-- Tier 2: Plunge Arrows calibrated to [0.96*tau, 1.04*tau]
	local arrows = Instance.new("ParticleEmitter")
	arrows.Texture = assets.ArrowTex
	arrows.Orientation = Enum.ParticleOrientation.VelocityParallel
	arrows.EmissionDirection = Enum.NormalId.Bottom
	arrows.SpreadAngle = Vector2.new(spreadDeg, spreadDeg)
	arrows.Speed = NumberRange.new(arrowSpeed * 0.96, arrowSpeed * 1.04)
	arrows.Lifetime = NumberRange.new(tau * 0.96, tau * 1.04)
	arrows.Rate = fireRate
	arrows.Squash = NumberSequence.new(-1.85)
	arrows.Size = NumberSequence.new(0.55)
	arrows.LightEmission = 1
	arrows.LightInfluence = 0
	arrows.Brightness = 4.0
	arrows.Color = ColorSequence.new(palette.CoreColor, palette.MidColor)
	arrows.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.88, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	arrows.Parent = skyPart

	-- Tier 3: Ground Target Disc (2.5x dimmer magic circle + +tau synced ripples & ricochets!)
	local gndPart = Instance.new("Part")
	gndPart.Anchored = true
	gndPart.CanCollide = false
	gndPart.CanQuery = false
	gndPart.Transparency = 1
	gndPart.Size = Vector3.new(radius * 2, 0.1, radius * 2)
	gndPart.CFrame = CFrame.new(groundCenter + Vector3.new(0, 0.06, 0))
	gndPart.Parent = folder

	local circle = Instance.new("ParticleEmitter")
	circle.Texture = assets.MagicCircleTex
	circle.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	circle.EmissionDirection = Enum.NormalId.Top
	circle.LockedToPart = true
	circle.Speed = NumberRange.new(0.01)
	circle.Rate = 0
	circle.Lifetime = NumberRange.new(99999)
	circle.RotSpeed = NumberRange.new(25)
	circle.LightEmission = 0.65
	circle.LightInfluence = 0
	circle.Brightness = 1.4 -- 2.5x dimmer than impact ripples so hits pop!
	circle.Color = ColorSequence.new(palette.CircleColor)
	circle.Size = NumberSequence.new(radius * 1.95)
	circle.Transparency = NumberSequence.new(0.48)
	circle.Parent = gndPart
	circle:Emit(1)

	local ripples = Instance.new("ParticleEmitter")
	ripples.Texture = assets.RingTex
	ripples.Shape = Enum.ParticleEmitterShape.Disc
	ripples.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	ripples.ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut
	ripples.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ripples.EmissionDirection = Enum.NormalId.Top
	ripples.Speed = NumberRange.new(0.05)
	ripples.Rate = fireRate * 0.9
	ripples.Lifetime = NumberRange.new(0.25, 0.38)
	ripples.LightEmission = 0.9
	ripples.LightInfluence = 0
	ripples.Brightness = 2.8
	ripples.Color = ColorSequence.new(palette.CoreColor, palette.MidColor)
	ripples.Size = NumberSequence.new(0.2, 2.6)
	ripples.Transparency = NumberSequence.new(0.15, 1)
	ripples.Enabled = false
	ripples.Parent = gndPart

	local ricochet = Instance.new("ParticleEmitter")
	ricochet.Texture = assets.SparkTex
	ricochet.Shape = Enum.ParticleEmitterShape.Disc
	ricochet.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	ricochet.Orientation = Enum.ParticleOrientation.VelocityParallel
	ricochet.EmissionDirection = Enum.NormalId.Top
	ricochet.SpreadAngle = Vector2.new(38, 38)
	ricochet.Speed = NumberRange.new(26, 44)
	ricochet.Drag = 6.5
	ricochet.Squash = NumberSequence.new(-1.5)
	ricochet.Rate = fireRate * 1.35
	ricochet.Lifetime = NumberRange.new(0.15, 0.24)
	ricochet.LightEmission = 1
	ricochet.LightInfluence = 0
	ricochet.Brightness = 3.5
	ricochet.Color = ColorSequence.new(palette.CoreColor, palette.MidColor)
	ricochet.Size = NumberSequence.new(0.45, 0.05)
	ricochet.Enabled = false
	ricochet.Parent = gndPart

	-- Synchronize ground arrival with exact flight time +tau!
	local active = true
	task.delay(tau, function()
		if active and gndPart.Parent then
			ripples.Enabled = true
			ricochet.Enabled = true
		end
	end)

	return {
		Stop = function(_)
			if not active then
				return
			end
			active = false
			-- Kill sky emitters first; hold floor ripples +tau + 0.04s so last arrows land!
			arrows.Enabled = false
			portalCore.Enabled = false
			for _, child in skyPart:GetChildren() do
				if child:IsA("ParticleEmitter") then
					child.Enabled = false
				end
			end
			task.delay(tau + 0.04, function()
				ripples.Enabled = false
				ricochet.Enabled = false
				circle:Clear()
				Debris:AddItem(folder, 0.85)
			end)
		end,
	}
end

-- 2. #22B: Gate-of-Babylon Mach-Hoop Lance Projectile (parks 3 world-locked VelocityPerpendicular hoops!)
function PortalsAndBarrages.FireMachHoopLance(
	origin: Vector3,
	target: Vector3,
	speed: number,
	coreColor: Color3,
	midColor: Color3,
	ringTex: string,
	onImpact: ((hitPos: Vector3) -> ())?
)
	local folder = Instance.new("Folder")
	folder.Name = "VFX_MachLance"
	folder.Parent = workspace

	local dist = math.max((target - origin).Magnitude, 1)
	local travelTime = dist / math.max(speed, 20)
	local lookCF = CFrame.lookAt(origin, target)

	local lance = Instance.new("Part")
	lance.Material = Enum.Material.Neon
	lance.Color = coreColor
	lance.Anchored = true
	lance.CanCollide = false
	lance.CanQuery = false
	lance.Size = Vector3.new(0.35, 0.35, 10)
	lance.CFrame = lookCF
	lance.Parent = folder

	local move = TweenService:Create(
		lance,
		TweenInfo.new(travelTime, Enum.EasingStyle.Linear),
		{ CFrame = CFrame.lookAt(target, target + lookCF.LookVector) }
	)
	move:Play()

	-- Park 3 stationary Mach hoops along trajectory at 15%, 45%, 75%
	for _, frac in { 0.15, 0.45, 0.75 } do
		task.delay(travelTime * frac, function()
			if not folder.Parent then
				return
			end
			local hoopPart = Instance.new("Part")
			hoopPart.Anchored = true
			hoopPart.CanCollide = false
			hoopPart.CanQuery = false
			hoopPart.Transparency = 1
			hoopPart.Size = Vector3.new(0.5, 0.5, 0.5)
			hoopPart.CFrame = lookCF * CFrame.new(0, 0, -dist * frac)
			hoopPart.Parent = folder

			local hoop = Instance.new("ParticleEmitter")
			hoop.Texture = ringTex
			hoop.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
			hoop.EmissionDirection = Enum.NormalId.Front
			hoop.LockedToPart = true
			hoop.Speed = NumberRange.new(0.01)
			hoop.Rate = 0
			hoop.Lifetime = NumberRange.new(0.45)
			hoop.LightEmission = 1
			hoop.LightInfluence = 0
			hoop.Brightness = 6
			hoop.Color = ColorSequence.new(coreColor, midColor)
			hoop.Size = NumberSequence.new(0.8, 5.2)
			hoop.Transparency = NumberSequence.new(0.1, 1)
			hoop.Parent = hoopPart
			hoop:Emit(1)
		end)
	end

	move.Completed:Connect(function()
		lance.Transparency = 1
		if onImpact then
			onImpact(target)
		end
		Debris:AddItem(folder, 0.65)
	end)
end

-- 3. #44: Shaderless Gargantua Black Hole + 4Hz <=30-Body FPS-Safe Orbital Physics
function PortalsAndBarrages.SpawnBlackHole(
	center: Vector3,
	suctionRadius: number,
	duration: number,
	doubleRingTex: string,
	needleTex: string,
	orbTex: string,
	haloTex: string,
	enablePhysicsPull: boolean
)
	local folder = Instance.new("Folder")
	folder.Name = "VFX_GargantuaBlackHole"
	folder.Parent = workspace

	-- Event Horizon Ball (#000008 matte)
	local core = Instance.new("Part")
	core.Shape = Enum.PartType.Ball
	core.Material = Enum.Material.SmoothPlastic
	core.Color = Color3.fromRGB(0, 0, 8)
	core.Reflectance = 0
	core.CastShadow = false
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.Size = Vector3.new(6.5, 6.5, 6.5)
	core.CFrame = CFrame.new(center)
	core.Parent = folder

	-- FacingCamera Concentric Double Photon Ring (r=1.00 + r=0.58 + gap)
	local photonRing = Instance.new("ParticleEmitter")
	photonRing.Texture = doubleRingTex
	photonRing.LockedToPart = true
	photonRing.Speed = NumberRange.new(0)
	photonRing.Rate = 8
	photonRing.Lifetime = NumberRange.new(0.6)
	photonRing.Size = NumberSequence.new(13.5)
	photonRing.ZOffset = 0.6
	photonRing.LightEmission = 1
	photonRing.LightInfluence = 0
	photonRing.Brightness = 7
	photonRing.Color = ColorSequence.new(Color3.fromRGB(255, 249, 255), Color3.fromRGB(105, 94, 254))
	photonRing.Parent = core

	-- World-Horizontal XZ Accretion Disk (intersects FacingCamera ring -> shaderless 360-deg lensing!)
	local xzDisk = Instance.new("ParticleEmitter")
	xzDisk.Texture = doubleRingTex
	xzDisk.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	xzDisk.EmissionDirection = Enum.NormalId.Top
	xzDisk.LockedToPart = true
	xzDisk.Speed = NumberRange.new(0.01)
	xzDisk.Rate = 6
	xzDisk.Lifetime = NumberRange.new(1.1)
	xzDisk.RotSpeed = NumberRange.new(120)
	xzDisk.Size = NumberSequence.new(26)
	xzDisk.LightEmission = 0.9
	xzDisk.LightInfluence = 0
	xzDisk.Brightness = 5
	xzDisk.Color = ColorSequence.new(Color3.fromRGB(255, 254, 255), Color3.fromRGB(110, 87, 253))
	xzDisk.Parent = core

	-- Z = -3.5 LE=0 Deep Cosmic Dark Halo
	local darkHalo = Instance.new("ParticleEmitter")
	darkHalo.Texture = haloTex
	darkHalo.LockedToPart = true
	darkHalo.Speed = NumberRange.new(0)
	darkHalo.Rate = 4
	darkHalo.Lifetime = NumberRange.new(2.6, 3.4)
	darkHalo.RotSpeed = NumberRange.new(18, 30)
	darkHalo.Size = NumberSequence.new(30)
	darkHalo.ZOffset = -3.5
	darkHalo.LightEmission = 0
	darkHalo.LightInfluence = 0
	darkHalo.Color = ColorSequence.new(Color3.fromRGB(0, 2, 48))
	darkHalo.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(1, 1) })
	darkHalo.Parent = core

	-- Dual-Speed Inward Suction Shell (Sphere + Surface + Inward)
	local shell = Instance.new("Part")
	shell.Anchored = true
	shell.CanCollide = false
	shell.CanQuery = false
	shell.Transparency = 1
	shell.Size = Vector3.new(suctionRadius * 2, suctionRadius * 2, suctionRadius * 2)
	shell.CFrame = CFrame.new(center)
	shell.Parent = folder

	local fastNeedles = Instance.new("ParticleEmitter")
	fastNeedles.Texture = needleTex
	fastNeedles.Shape = Enum.ParticleEmitterShape.Sphere
	fastNeedles.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	fastNeedles.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	fastNeedles.Orientation = Enum.ParticleOrientation.VelocityParallel
	fastNeedles.Squash = NumberSequence.new(-2.4)
	fastNeedles.Speed = NumberRange.new(65, 90)
	fastNeedles.Lifetime = NumberRange.new(0.24, 0.34)
	fastNeedles.Rate = 55
	fastNeedles.LightEmission = 1
	fastNeedles.LightInfluence = 0
	fastNeedles.Brightness = 6
	fastNeedles.Color = ColorSequence.new(Color3.fromRGB(48, 68, 255), Color3.fromRGB(255, 251, 255))
	fastNeedles.Size = NumberSequence.new(0.6, 0.15)
	fastNeedles.Parent = shell

	local slowOrbs = Instance.new("ParticleEmitter")
	slowOrbs.Texture = orbTex
	slowOrbs.Shape = Enum.ParticleEmitterShape.Sphere
	slowOrbs.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	slowOrbs.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	slowOrbs.Speed = NumberRange.new(26, 42)
	slowOrbs.Lifetime = NumberRange.new(0.55, 0.85)
	slowOrbs.Rate = 28
	slowOrbs.LightEmission = 1
	slowOrbs.LightInfluence = 0
	slowOrbs.Brightness = 5
	slowOrbs.Color = ColorSequence.new(Color3.fromRGB(105, 94, 254), Color3.fromRGB(255, 249, 255))
	slowOrbs.Size = NumberSequence.new(1.8, 0.2)
	slowOrbs.Parent = shell

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(75, 72, 255)
	pl.Brightness = 6
	pl.Range = 55
	pl.Parent = core

	-- Budgeted 4Hz <= 30-body orbital vortex physics
	local tracked: { BasePart } = {}
	local physConn: RBXScriptConnection? = nil
	if enablePhysicsPull then
		local overlapParams = OverlapParams.new()
		overlapParams.FilterType = Enum.RaycastFilterType.Exclude
		overlapParams.FilterDescendantsInstances = { folder }

		local lastScan = 0
		physConn = RunService.Heartbeat:Connect(function(dt: number)
			local now = os.clock()
			if now - lastScan >= 0.25 then
				lastScan = now
				table.clear(tracked)
				for _, part in workspace:GetPartBoundsInRadius(center, suctionRadius, overlapParams) do
					if not part.Anchored and part.AssemblyMass < 80 then
						table.insert(tracked, part)
						if #tracked >= 30 then
							break
						end
					end
				end
			end

			for _, part in tracked do
				if part.Parent and not part.Anchored then
					local off = center - part.Position
					local d = math.max(off.Magnitude, 3.5)
					local radial = off / d
					local tangent = Vector3.yAxis:Cross(radial)
					tangent = if tangent.Magnitude > 0.01 then tangent.Unit else Vector3.xAxis
					local pull = math.clamp(1800 / (d * d), 25, 160)
					local swirl = math.clamp(950 / d, 35, 110)
					local clampY = (center.Y - part.Position.Y) * 14
					local curV = part.AssemblyLinearVelocity
					local nextV = curV + (radial * pull + tangent * swirl + Vector3.new(0, clampY, 0)) * dt
					part.AssemblyLinearVelocity = curV:Lerp(nextV, 0.85)
				end
			end
		end)
	end

	task.delay(duration, function()
		if physConn then
			physConn:Disconnect()
		end
		fastNeedles.Enabled = false
		slowOrbs.Enabled = false
		photonRing.Enabled = false
		xzDisk.Enabled = false
		darkHalo.Enabled = false
		TweenService:Create(pl, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
		TweenService:Create(core, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.new(0.1, 0.1, 0.1), Transparency = 1 }):Play()
		Debris:AddItem(folder, 1.4)
	end)
end

return PortalsAndBarrages
```

---

## 3. How to Mutate & Hybridize for Unseen Effects

- **Mutation 1 — Golden Pinball Bumper Web (`#50 S14`):** Fire a fast ricocheting projectile between `5–8` `ForceField` barrier spheres (`Size 6 -> 18`, `Tr 0.45 -> 1`), spawning a `40–80ms` bounce `Beam` at every deflection and leaving `4–6` glowing `Cylinder/Surface` star-constellation circles on the ground last.
- **Mutation 2 — Horizontal Vortex-Disc Projectile + Ground-Anchor Stem (`#65`):** Replace spherical fireballs with a flat `8°`-tilted 3-ring horizontal vortex disc (`RotSpeed = 480°/s`) cruising at chest height while shedding 6-pt snowflakes, and on target detonation fire a raycasted vertical ground-anchor `Beam` (`W0 = 1.8 -> 0`) connecting the aerial crown down into the floor!
- **Mutation 3 — Stacked Double-Ring Octahedron Batteries (`#64 C13`):** Pair two horizontal rune rings offset by `ΔY = 2.5` studs enclosing a bobbing `Glass/Neon` 8-face octahedron (`Tr = 0.25`) as turret nodes firing bursts that detonate into `LE = 0.1` pale-grey smoke pierced by dark ink ribbons.
- **Hybrid Recipe (Portal × Slash × Black Hole):** Open `SpawnBlackHole` to pull targets together (`1.2s`), close it via `Raiden Eye` `Squash 0 -> +2.8` dimensional closure (`#70`), and trigger `StartVerticalVolley` raining `45°` spatial rift blades from [Slashes & Weapon Arcs](./slashes_and_weapon_arcs.md).
