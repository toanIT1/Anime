# Archetype Manual — Domains, Body Auras & Summons

**Proven Benchmarks:** `#01` (`Thunder Dragon` Cubic-Bézier Rig), `#03` (`Death Dragon` Matte-Black + `Motor6D` Jaw + Backlit `LE=0.65` Crimson Mist), `#13 B1/B4/B13` (Oni Crest, Briar Meadow Wither, Kitsune Awakening), `#18C` (`Cosmos` 85/15 3-Hue Nebula), `#22A` (`Chaotic Aura` Anti-Salmon `LE=0.35`), `#28` & `#30` (`Z = -1.75` Silhouette Body Auras), `#32` (Futuristic HUD), `#34` (`Pyronado` Waist-Flat Orbital Buff), `#39` (`Water Power` Shell-Breaching Parallax), `#40A` (`Gear 5th` Cloud Aura), `#42` (`Math Effect` Grid Domain), `#43` (`Space-Time Pierce` Dual-Reality Pocket Dimension), `#50 S15/S21` (Blood Horror Domain, `50ms` Airlock Swap), `#51` (`Kaisel` Transformation Aura), `#54` (`Idle Death Gamble` Zero-Skybox White-Dome Shatter + Contoured Liquid Aura), `#59A` (Velvet Barrier), `#64 C01/C15` (Galaxy Domain, Live Luau Hacker Terminal).

---

## 1. Core Engineering Signatures (3 Sub-Classes)

### A. Silhouette-Preserving Body Auras (`#28`, `#30`, `#40A`, `#51`, `#54`)
- **The Negative-`ZOffset` Stencil Law (`#28`, `#30`):** Put 6 limb `Box` flipbooks (`Grid4x4 Loop 24–30fps, LockedToPart=true`) at **`ZOffset = -1.75` (`-1.5 .. -2.0`)**. The avatar's dark unlit limbs act as a razor stencil mask in front of the fire! Place **exactly ONE** foreground accent (`Z = +1.5` eye glint or sparse `Rate = 2–3` contour whips `#40A`).
- **Shoulder V-Wings & Waist Visibility (`#28`, `#34`):** Mount twin angled `±35°–45°` `Beam` wings behind the torso (`Z = -2.5`), and keep combat orbital buffs flat (`~1` stud height at waist `Y + 2.5`) so the player's combat animations stay `100%` readable.
- **Daylight Transformation Liquid (`#54`):** Keep `LE = 1` strictly on the tight inner core (`~11%`), rendering outer dark-contoured painterly liquid flipbooks at **`LE = 0.15–0.35`**.

### B. Multiplayer-Safe Domain Expansions (`#39`, `#42`, `#43`, `#50 S21`, `#54`, `#64 C15`)
- **Method 1 — Zero-Skybox White-Dome Swallow (`#54`):** Scale an **inverted-normal `Neon` white sphere** (`SpecialMesh Scale = (-1,1,1)`, `CastShadow = false`) from `Size 2 -> 240` (`0.35s Expo.Out`). Never mutates global `Lighting.Sky`, so outsiders see a massive sphere while insiders are instantly inside the domain! Shatter into `16–24` tumbling `Neon` shards (`0.45s Quad.Out`) to unveil the arena.
- **Method 2 — `50ms` (3-Frame) Optical Airlock Swap (`#50 S21`, `#43`):** Fill the local player's viewport with `33ms` of portal hue -> **`50ms` exact solid `#000000` `ScreenGui` (`IgnoreGuiInset=true, DisplayOrder=999`)** -> swap local `Lighting.Sky` + `Ambient = (0,0,0)` on Frame 1 of black -> snap off.
- **Method 3 — Dual-Reality Spectator Projection (`#43`):** While insiders fight inside a client-local void, external spectators see a live **3D Dual-Portal Tether** (`OriginDome <-> Beam <-> TargetDome`) synchronized to the finale blast!
- **Shell-Breaching Parallax & Velvet Clamping (`#39`, `#59A`):** Clamp continuous barrier domes below `L = 220` (`Core = 0%`), mask the floor seam with a fuzzy basal contact torus (`Life = 0.5s`) + rotating floor sigil, and let **`15–25%` of `LE = 0.55–0.65` bubbles/motes breach outside** the `ForceField` dome from a wider `24×5×24` `Box` emitter for cinematic 3D parallax.

### C. Summons & Entity Manifestations (`#01`, `#03`, `#13 B1/B4/B13`)
- **Rigged Shadow Summon (`#03` Death Dragon):** `74.5%` matte `SmoothPlastic/Fabric #070709` (`CastShadow=false`), `25%` backlit crimson mist at **`LE = 0.65, Z = -0.5`**, `0.5%` `#FFF` almond eyes (`Neon`). Animate jaw opening via `Motor6D` (`-60°`, `0.38s Quint.Out` at `+0.25s`).
- **Energy -> Matter Growth -> Organic Wither (`#13 B4`):** Flash `250ms` neon spiral wind -> pop `3–4` helical 3D props & flora (`Back.Out 0.25s`, staggered `0–180ms`) -> hold `1.4s` living sustain -> **desaturate props to dead olive `#4E4C2C` while shedding `LE = 0` leaves** as they retract.

---

## 2. Production `--!strict` Luau Blueprint (`DomainAndAuraSystem`)

```luau
--!strict
-- Production AAA Negative-Z Silhouette Body Aura + Zero-Skybox White-Dome Domain + Live Code Floor
-- Synthesized from #28, #39, #43, #50 S21, #54, #64 C15

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

export type AuraConfig = {
	FlameFlipbookTex: string,
	GlintTex: string,
	CoreColor: Color3,
	RimColor: Color3,
	LightColor: Color3,
	ZDepth: number?, -- defaults to -1.75 (silhouette stencil behind limbs!)
}

local DomainAndAura = {}

-- 1. Silhouette-Preserving Body Aura (#28, #30): ZOffset = -1.75 turns dark limbs into crisp stencil!
function DomainAndAura.ApplySilhouetteBodyAura(character: Model, cfg: AuraConfig): () -> ()
	local created: { Instance } = {}
	local zDepth = cfg.ZDepth or -1.75
	local limbNames = {
		"Torso", "UpperTorso", "LowerTorso",
		"Left Arm", "Right Arm", "LeftUpperArm", "RightUpperArm",
		"Left Leg", "Right Leg", "LeftUpperLeg", "RightUpperLeg",
	}

	for _, name in limbNames do
		local limb = character:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			local pe = Instance.new("ParticleEmitter")
			pe.Name = "VFX_SilhouetteAura"
			pe.Texture = cfg.FlameFlipbookTex
			pe.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			pe.FlipbookMode = Enum.ParticleFlipbookMode.Loop
			pe.FlipbookFramerate = NumberRange.new(26)
			pe.Shape = Enum.ParticleEmitterShape.Box
			pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
			pe.LockedToPart = true
			pe.ZOffset = zDepth
			pe.Rate = 48
			pe.Lifetime = NumberRange.new(0.25, 0.42)
			pe.Speed = NumberRange.new(0.4, 1.5)
			pe.LightEmission = 1
			pe.LightInfluence = 0
			pe.Brightness = 8
			pe.Color = ColorSequence.new(cfg.CoreColor, cfg.RimColor)
			pe.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.65),
				NumberSequenceKeypoint.new(0.45, 1.15),
				NumberSequenceKeypoint.new(1, 0.15),
			})
			pe.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.15, 0),
				NumberSequenceKeypoint.new(0.75, 0.2),
				NumberSequenceKeypoint.new(1, 1),
			})
			pe.Parent = limb
			table.insert(created, pe)
		end
	end

	-- Exactly ONE foreground focal glint (+1.5 ZOffset) on Head
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local glintAtt = Instance.new("Attachment")
		glintAtt.Position = Vector3.new(0, 0.15, -0.55)
		glintAtt.Parent = head
		table.insert(created, glintAtt)

		local glint = Instance.new("ParticleEmitter")
		glint.Texture = cfg.GlintTex
		glint.LockedToPart = true
		glint.ZOffset = 1.5
		glint.Rate = 10
		glint.Lifetime = NumberRange.new(0.18, 0.24)
		glint.Speed = NumberRange.new(0)
		glint.LightEmission = 1
		glint.LightInfluence = 0
		glint.Brightness = 12
		glint.Color = ColorSequence.new(Color3.new(1, 1, 1))
		glint.Size = NumberSequence.new(1.25, 0.2)
		glint.Parent = glintAtt
		table.insert(created, glint)
	end

	local hrp = character:FindFirstChild("HumanoidRootPart")
	local pl: PointLight? = nil
	if hrp and hrp:IsA("BasePart") then
		local light = Instance.new("PointLight")
		light.Color = cfg.LightColor
		light.Range = 16
		light.Brightness = 2.4
		light.Parent = hrp
		pl = light
		table.insert(created, light)
	end

	-- Staggered deactivation (#28): Eye glint -> limb flames -> PointLight
	return function()
		for _, inst in created do
			if inst:IsA("ParticleEmitter") then
				inst.Enabled = false
			end
		end
		if pl and pl.Parent then
			TweenService:Create(pl, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
		end
		task.delay(0.65, function()
			for _, inst in created do
				if inst.Parent then
					inst:Destroy()
				end
			end
		end)
	end
end

-- 2. Multiplayer-Safe Zero-Skybox White-Dome Swallow & 3D Shard Shatter (#54)
function DomainAndAura.PlayWhiteDomeExpandAndShatter(
	center: Vector3,
	maxDiameter: number,
	holdDuration: number,
	shardCount: number,
	onRevealArena: () -> ()
)
	local folder = Instance.new("Folder")
	folder.Name = "VFX_WhiteDomeDomain"
	folder.Parent = workspace

	-- Inverted-normal Neon white sphere (never mutates global Lighting.Sky!)
	local dome = Instance.new("Part")
	dome.Name = "InvertedWhiteDome"
	dome.Anchored = true
	dome.CanCollide = false
	dome.CanQuery = false
	dome.CastShadow = false
	dome.Material = Enum.Material.Neon
	dome.Color = Color3.new(1, 1, 1)
	dome.Size = Vector3.new(2, 2, 2)
	dome.CFrame = CFrame.new(center)
	dome.Parent = folder

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.new(-1, 1, 1) -- Flips normals inward!
	mesh.Parent = dome

	TweenService:Create(
		dome,
		TweenInfo.new(0.35, Enum.EasingStyle.Expo, Enum.EasingDirection.Out),
		{ Size = Vector3.new(maxDiameter, maxDiameter, maxDiameter) }
	):Play()

	task.delay(0.35 + holdDuration, function()
		dome:Destroy()
		onRevealArena()

		-- Shatter into 16-24 tumbling Neon white polygonal shards (0.45s Quad.Out)
		for _ = 1, shardCount do
			local dir = Vector3.new(math.random() * 2 - 1, math.random() * 1.2 - 0.1, math.random() * 2 - 1).Unit
			local shard = Instance.new("Part")
			shard.Name = "VFX_DomainShard"
			shard.Anchored = true
			shard.CanCollide = false
			shard.CanQuery = false
			shard.CastShadow = false
			shard.Material = Enum.Material.Neon
			shard.Color = Color3.new(1, 1, 1)
			local startSz = Vector3.new(2.2 + math.random() * 3.5, 2.8 + math.random() * 4.5, 0.35)
			shard.Size = startSz
			shard.CFrame = CFrame.new(center + dir * (6 + math.random() * 6))
				* CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
			shard.Parent = folder

			local endCF = CFrame.new(center + dir * (44 + math.random() * 28))
				* CFrame.Angles(math.random() * 8 - 4, math.random() * 8 - 4, math.random() * 8 - 4)
			TweenService:Create(
				shard,
				TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ CFrame = endCF, Size = startSz * 0.4, Transparency = 1 }
			):Play()
		end
		Debris:AddItem(folder, 0.65)
	end)
end

-- 3. Exact 50ms (3f) Optical Airlock Local Sky Swap (#50 S21)
function DomainAndAura.ExecuteAirlockSkySwap(portalColor: Color3, newSky: Sky?, onSwap: () -> ())
	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		onSwap()
		return
	end
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		onSwap()
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "VFX_AirlockSwap"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 999
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = portalColor
	frame.Parent = gui

	task.spawn(function()
		task.wait(0.033) -- 2f saturated portal wash
		frame.BackgroundColor3 = Color3.new(0, 0, 0) -- Exact 50ms optical airlock
		if newSky then
			for _, old in Lighting:GetChildren() do
				if old:IsA("Sky") then
					old:Destroy()
				end
			end
			newSky:Clone().Parent = Lighting
		end
		Lighting.Ambient = Color3.new(0, 0, 0)
		onSwap()
		task.wait(0.050) -- 3f pitch-black buffer
		gui:Destroy()
	end)
end

-- 4. Diegetic Live-Code SurfaceGui Floor Domain (#64 C15, #42)
function DomainAndAura.SpawnLiveCodeFloor(
	center: Vector3,
	radius: number,
	codeLines: { string },
	textColor: Color3,
	duration: number
): Part
	local plate = Instance.new("Part")
	plate.Name = "VFX_LiveCodeDomainFloor"
	plate.Anchored = true
	plate.CanCollide = false
	plate.CanQuery = false
	plate.Transparency = 1
	plate.Size = Vector3.new(radius * 2, 0.1, radius * 2)
	plate.CFrame = CFrame.new(center + Vector3.new(0, 0.08, 0))
	plate.Parent = workspace

	local sgui = Instance.new("SurfaceGui")
	sgui.Face = Enum.NormalId.Top
	sgui.LightInfluence = 0
	sgui.Brightness = 2.6
	sgui.PixelsPerStud = 35
	sgui.Parent = plate

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Code
	label.TextColor3 = textColor
	label.TextSize = 24
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.TextWrapped = true
	label.Text = ""
	label.Parent = sgui

	task.spawn(function()
		local buffer: { string } = {}
		local idx = 1
		local stopAt = os.clock() + duration
		while plate.Parent and os.clock() < stopAt do
			table.insert(buffer, codeLines[((idx - 1) % #codeLines) + 1])
			if #buffer > 14 then
				table.remove(buffer, 1)
			end
			label.Text = table.concat(buffer, "\n")
			idx += 1
			task.wait(0.22)
		end
		if plate.Parent then
			TweenService:Create(label, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1 }):Play()
			Debris:AddItem(plate, 0.55)
		end
	end)

	return plate
end

return DomainAndAura
```

---

## 3. How to Mutate & Hybridize for Unseen Effects

- **Mutation 1 — Horror Dread Domain (`#50 S15`):** Clamp all particles to **`LE <= 0.20` (`hot = 0%`)** over deep `#940A0C` crimson vortex strands (`12–16` Bezier `Beam`s) plunging into a `#0A0A0C` pit, and emit `FacingCamera` word sprites (`"RUN" / "BEHIND" / "DEATH"`, `LE = 0.08, Size = (3, 14)`) drifting past the camera lens.
- **Mutation 2 — Shell-Breaching Sanctuary Dome (`#39`, `#59A`):** Pair a velvet-clamped `ForceField` hemisphere (`Core = 0%`, fuzzy basal contact ring hiding the floor seam) with a wider `24×5×24` `Box` emitter spawning `LE = 0.55` glossy bubbles, cherry petals, or floating embers that visibly drift **outside** the shell.
- **Mutation 3 — `85/15` Cosmos Nebula Sanctuary (`#18C`):** Layer an 8-pt core star (`Z = +3`) directly over a `#000021` `LE = 0` floor gravity pit, surrounded by `85%` deep cobalt/lavender clouds + `15%` warm rose-peach highlights + zero-shader `RGB`-offset chromatic rings.
- **Hybrid Recipe (Domain × Projectile Barrage × Impact Strobe):** Open with `PlayWhiteDomeExpandAndShatter`, reveal `SpawnLiveCodeFloor` + `4` orbital `SurfaceGui` hardpoint reticles (`#32`), and unleash a Gate-of-Babylon lance salvo from [Projectiles, Portals & Barrages](./projectiles_portals_and_barrages.md).
