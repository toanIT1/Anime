--!strict
-- Additional local artwork. Authoritative hit times and targeting stay in the combat system.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Art = require(ReplicatedStorage.Shared.CastArt)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Assets = require(ReplicatedStorage.Shared.VFXAssets)
local Toolkit = require(script.Parent.VFXToolkit)
local AAA = require(script.Parent.Skills.AAAVFXPrimitives)

local Layers = {}
type Scope = Toolkit.VisualScope
type Context = AAA.SkillContext
type Point = () -> Vector3
local WHITE = Color3.new(1, 1, 1)
local SMOOTH = Enum.Material.SmoothPlastic
local ORIGIN = Vector3.zero
-- Short-lived particles can expire before the renderer has resolved a new atlas,
-- even when ContentProvider already reports success. Keep one tiny, stationary
-- sample per atlas inside the visual rig. The model owns all resident instances.
function Layers.Reside(owner: Instance, uid: string, point: Vector3)
	local score = Art[uid]
	local key = "CastResident_" .. uid
	if not score or owner:FindFirstChild(key) then
		return
	end
	local group = Instance.new("Folder")
	group.Name = key
	group.Archivable = false
	group.Parent = owner
	local frame = CFrame.new(point)
	local host =
		Toolkit.MakeSafePart(group, "Resident", Enum.PartType.Block, Vector3.one * 0.08, frame, WHITE, SMOOTH, 1)
	for _, id in score.Images do
		local d = Instance.new("Decal")
		d.Texture = id
		d.Transparency = 0.99
		d.Parent = host
	end
	for role in score.Sheets do
		local emitter = Toolkit.SpawnFlipbookBurst(host, uid .. "__" .. role, {
			Count = 1,
			Size = 0.08,
			Speed = 0,
			LockedToPart = true,
			Lifetime = 15,
			Mode = Enum.ParticleFlipbookMode.Loop,
		})
		if emitter then
			emitter.Name = "ResidentAtlas"
			emitter.Rate = 0
			emitter.TimeScale = 0
			emitter.Transparency = NumberSequence.new(0.99)
		end
	end
	task.spawn(function()
		for _, mesh in score.Meshes do
			if not group.Parent then
				return
			end
			local dim = mesh.Size
			local size = dim * (0.08 / math.max(dim.X, dim.Y, dim.Z))
			local part = Assets.CreateMeshPart(mesh.Key, nil, size, frame, WHITE, SMOOTH, 0.99, true)
			if part then
				if not group.Parent then
					part:Destroy()
					return
				end
				if owner:IsA("Model") then
					part.CFrame = owner:GetPivot()
				end
				part.Name = "ResidentMesh"
				part.Parent = group
			end
		end
	end)
end

local function animate(scope: Scope, item: Instance, duration: number, step: (number) -> ())
	local start = os.clock()
	local conn: RBXScriptConnection
	step(0)
	conn = RunService.Heartbeat:Connect(function()
		if scope.Cancelled or not item.Parent then
			conn:Disconnect()
			return
		end
		local t = math.min(1, (os.clock() - start) / duration)
		step(t)
		if t >= 1 then
			conn:Disconnect()
		end
	end)
	scope.AddConnection(conn)
end

local function mount(scope: Scope, folder: Folder, name: string, pos: Vector3, life: number): BasePart
	local part =
		Toolkit.MakeSafePart(folder, name, Enum.PartType.Block, Vector3.one * 0.1, CFrame.new(pos), WHITE, SMOOTH, 1)
	AAA.TrackPart(scope, part, life + 0.08)
	return part
end

local function ink(
	scope: Scope,
	folder: Folder,
	uid: string,
	role: string,
	pos: Vector3,
	size: number,
	follow: Point?,
	lifetime: number?
)
	local sheet = Art[uid].Sheets[role]
	if not sheet then
		return
	end
	local life = lifetime or 16 / sheet.Fps
	local key = uid .. "__" .. role
	local part = mount(scope, folder, key, pos, life)
	local em = Toolkit.SpawnFlipbookBurst(part, key, {
		Count = 1,
		Color = WHITE,
		Speed = 0,
		Size = size,
		Lifetime = life,
		LockedToPart = follow ~= nil,
		ZOffset = 0.12,
		Rotation = NumberRange.new(0),
	})
	if follow and em then
		local resolve = follow
		animate(scope, part, life, function(_t)
			part.CFrame = CFrame.new(resolve())
		end)
	end
end

local function brush(
	scope: Scope,
	folder: Folder,
	mesh: Art.Mesh,
	frame: CFrame,
	diameter: number,
	life: number,
	spin: number,
	motion: string,
	follow: Point?,
	stretch: number?
)
	local scale = diameter / math.max(mesh.Size.X, mesh.Size.Y, mesh.Size.Z)
	local extent = mesh.Size * scale
	if stretch then
		extent = Vector3.new(extent.X, extent.Y, stretch)
	end
	local part = Assets.CreateMeshPart(mesh.Key, folder, extent, frame, WHITE, SMOOTH, 1, false)
	if not part then
		return
	end
	AAA.TrackPart(scope, part, life + 0.04)
	local ground = motion == "Ground"
	local charging = motion == "Gather"
	local forward = motion == "Jet"
	local tilt = frame.Rotation
	local center = mesh.Center / mesh.Size
	animate(scope, part, life, function(t)
		local rise = 1 - (1 - t) ^ 3
		local dissolve =
			Toolkit.SmootherStep((t - (if charging then 0.77 else 0.42)) / (if charging then 0.23 else 0.58))
		local origin = if follow then follow() else frame.Position
		local angle = spin * (if charging then t else rise)
		local rot = if forward then CFrame.Angles(0, 0, angle) else CFrame.Angles(0, angle, 0)
		local factor = if charging then (0.44 + 0.61 * rise) * (1 - dissolve * 0.48) else 0.23 + 0.77 * rise
		local size = extent * factor
		if forward then
			size = Vector3.new(
				extent.X * (1 - 0.8 * dissolve),
				extent.Y * (1 - 0.8 * dissolve),
				extent.Z * math.min(1, rise * 2)
			)
			origin += frame.LookVector * size.Z * 0.5
		elseif ground then
			size = Vector3.new(size.X, extent.Y * (0.12 + 0.88 * math.sin(math.pi * rise ^ 0.52)), size.Z)
			origin += Vector3.yAxis * (size.Y * (0.41 - 0.22 * dissolve))
		end
		local offset = if ground then Vector3.new(center.X, 0, center.Z) else center
		part.Size = size
		part.CFrame = CFrame.new(origin) * tilt * rot * CFrame.new(offset * size)
		part.Transparency = math.clamp(0.13 + 0.87 * dissolve + (if charging then 0.52 * (1 - rise) else 0), 0, 1)
	end)
end

local function imprint(
	scope: Scope,
	folder: Folder,
	imageId: string?,
	frame: CFrame,
	diameter: number,
	color: Color3,
	life: number,
	spin: number
)
	if not imageId then
		return
	end
	local pad = mount(scope, folder, "CastImprint", frame.Position, life)
	local mark = Instance.new("Decal")
	mark.Face = Enum.NormalId.Top
	mark.Color3 = color
	mark.Texture = imageId
	mark.Parent = pad
	animate(scope, pad, life, function(t)
		local open = 1 - (1 - t) ^ 6
		local width = diameter * (0.58 + 0.42 * open)
		pad.Size = Vector3.new(width, 0.04, width)
		pad.CFrame = frame * CFrame.new(0, 0.045, 0) * CFrame.Angles(0, t * spin, 0)
		mark.Transparency = 0.28 + 0.72 * math.max(1 - open, Toolkit.SmootherStep((t - 0.53) / 0.47))
	end)
end

local function accents(
	scope: Scope,
	folder: Folder,
	imageId: string?,
	pos: Vector3,
	color: Color3,
	size: number,
	count: number,
	life: number
)
	if not imageId then
		return
	end
	local flying = count > 1
	local part = Toolkit.EmitSpriteBurst(folder, pos, imageId, count, {
		Name = if flying then "CastFragments" else "CastGlint",
		Color = ColorSequence.new(WHITE, color),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, size * 0.36),
			NumberSequenceKeypoint.new(0.18, size),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Lifetime = NumberRange.new(life * 0.83, life),
		Drag = 1.6,
		Speed = if flying then NumberRange.new(4, 12) else NumberRange.new(0),
		SpreadAngle = Vector2.new(180, 180),
		RotSpeed = NumberRange.new(-110, 110),
		Acceleration = if flying then -Vector3.yAxis * 16 else ORIGIN,
		LightEmission = 0.26,
		Brightness = 1.2,
	})
	scope.AddInstance(part)
end

local function flash(scope: Scope, parent: BasePart, color: Color3, size: number)
	local light = Toolkit.TrySpawnLight(parent, color, 0.86, math.clamp(size, 4, 16), 0.23, scope)
	if light then
		local tween = TweenService:Create(light, TweenInfo.new(0.21, Enum.EasingStyle.Quad), { Brightness = 0 })
		scope.AddTween(tween)
		tween:Play()
	end
end

local function streak(
	scope: Scope,
	folder: Folder,
	id: string?,
	start: Vector3,
	finish: Vector3,
	color: Color3,
	width: number,
	life: number,
	curl: number
)
	local delta = finish - start
	if not id or delta.Magnitude < 0.12 then
		return
	end
	local host = mount(scope, folder, "CastStroke", start, life)
	local a = Instance.new("Attachment")
	local b = Instance.new("Attachment")
	a.Parent = host
	b.Parent = host
	b.Position = delta
	local beam = Instance.new("Beam")
	beam.Attachment0 = a
	beam.Attachment1 = b
	beam.Texture = id
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = math.max(3, delta.Magnitude * 0.56)
	beam.TextureSpeed = 2.1
	beam.Segments = 22
	beam.CurveSize0 = curl
	beam.CurveSize1 = -curl * 0.52
	beam.FaceCamera = true
	beam.LightInfluence = 0
	beam.LightEmission = 0.31
	beam.Color = ColorSequence.new(WHITE, color)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(0.35, 0.15),
		NumberSequenceKeypoint.new(1, 0.92),
	})
	beam.Parent = host
	animate(scope, host, life, function(t)
		b.Position = delta * math.min(1, t * 5)
		beam.Width0 = width * (1 - t) ^ 2
		beam.Width1 = beam.Width0 * 1.42
	end)
end

-- Use the applying unit's ink while retaining each status colour for team readability.
local statusMotion: { [string]: { number } } = {
	Stun = { 4, 4.2, 2.7, 0.27 },
	Freeze = { 2, 1.8, 4.1, 0.08 },
	TimeStop = { 1, 2.3, 4.6, -0.13 },
	Burn = { 2, 1.0, 3.5, 1.35 },
	Bleed = { 4, 1.8, 2.6, -0.6 },
	BloodPoison = { 7, 2.1, 3.2, -1.3 },
	Slow = { 6, 0.08, 3.6, -0.46 },
	ArmorShred = { 4, 2.3, 4.2, 0.62 },
	Blind = { 1, 3.7, 2.8, -0.68 },
	Mark = { 7, 3.4, 2.8, 0.35 },
	AntiHeal = { 2, 2.5, 3.2, -0.92 },
	Shield = { 7, 2.2, 5.2, 0.76 },
	Taunt = { 7, 3.9, 2.6, 0.83 },
	DamageReduction = { 2, 1.5, 4.5, 0.51 },
	Haste = { 2, 1.2, 4, 1.86 },
	Invulnerable = { 1, 2.2, 5, 1.07 },
	Unstoppable = { 7, 2, 4, 0.55 },
}

function Layers.Status(
	scope: Scope,
	folder: Folder,
	uid: string,
	status: string,
	pos: Vector3,
	color: Color3,
	duration: number
)
	local score, pattern = Art[uid], statusMotion[status]
	if not score or not pattern then
		return
	end
	local point = pos + Vector3.yAxis * pattern[2]
	local life = math.min(1.16, duration)
	brush(
		scope,
		folder,
		score.Meshes[pattern[1]],
		CFrame.new(point),
		pattern[3],
		life,
		pattern[4],
		if pattern[1] == 6 then "Ground" else "Proc",
		nil
	)
	if status == "Mark" or status == "Stun" or status == "Blind" then
		accents(scope, folder, score.Images.Glint, point, color, 2.68, 1, life)
	else
		imprint(scope, folder, score.Images.Seal, CFrame.new(pos), 4.1, color, life, pattern[4])
	end
end

function Layers.Passive(scope: Scope, folder: Folder, uid: string, pos: Vector3, target: Vector3?)
	local score = Art[uid]
	if not score then
		return
	end
	local point = pos + Vector3.yAxis * 2.55
	local focus = if target then target + Vector3.yAxis * 2.1 else point
	local towards = focus - point
	local frame = if towards.Magnitude > 0.1 then CFrame.lookAt(point, focus) else CFrame.new(point)
	brush(scope, folder, score.Meshes[7], frame, 4.5, 0.6, score.Spin * 0.45, "Proc", nil)
	ink(scope, folder, uid, "Resonance", focus, 5.5, nil)
	accents(scope, folder, score.Images.Mote, focus, score.Colors[3], 0.43, 4, 0.46)
	if uid == "Gon" and target then
		local distance = (target - pos).Magnitude
		if distance <= 7 then
			brush(scope, folder, score.Meshes[4], CFrame.new(focus), 4, 0.32, 0.3, "Impact", nil)
		elseif distance <= 13 then
			streak(scope, folder, score.Images.Flow, point, focus, score.Colors[2], 1.4, 0.32, 3)
			streak(scope, folder, score.Images.Flow, point, focus, score.Colors[3], 1.4, 0.32, -3)
		else
			brush(scope, folder, score.Meshes[3], frame, 3, 0.37, 1.7, "Jet", nil, distance)
		end
	end
end

local function formFrame(pos: Vector3, yaw: number): CFrame
	return CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
end

-- Use the visual snapshot for a local preview. Live dynamic hits may update the lock via the server.
local function jump(points: { Vector3 }?, seen: { [number]: boolean }, last: Vector3, origin: Vector3): Vector3
	if not points then
		return last
	end
	for pass = 1, 2 do
		local best, closest = 0, 0
		local distance, nearest = 13.001, 13.001
		local center = if pass == 1 then last else origin
		for i, position in points do
			local dx, dz = position.X - center.X, position.Z - center.Z
			local d = math.sqrt(dx * dx + dz * dz)
			if d < nearest then
				closest, nearest = i, d
			end
			if not seen[i] and d < distance then
				best, distance = i, d
			end
		end
		if closest > 0 then
			if best == 0 then
				table.clear(seen)
				best = closest
			end
			seen[best] = true
			local nextPoint = points[best]
			return Vector3.new(nextPoint.X, last.Y, nextPoint.Z)
		end
	end
	return last
end

function Layers.Play(ctx: Context)
	local uid = ctx.UnitId
	local score = Art[uid]
	local def = GameConfig.Units[uid]
	local skill = if def then def.Skill else nil
	if not score or not skill then
		return
	end
	local origin, lock, direction, yaw, floorY, scale, scope = AAA.ResolveAim(ctx)
	local folder = ctx.VFXFolder
	local meshes, images, colors = score.Meshes, score.Images, score.Colors
	local hitTimes = skill.HitTimings
	local first, last = hitTimes[1], hitTimes[#hitTimes]
	local spin = score.Spin
	local pickup = score.Pickup
	local startClock = ctx.StartsAt
	local elapsed = if startClock then math.max(0, workspace:GetServerTimeNow() - startClock) else 0
	local function schedule(at: number, fn: () -> ())
		if at + 0.12 >= elapsed then
			AAA.AtCastTime(ctx, scope, at, fn)
		end
	end
	local function source()
		return AAA.GetRigPoint(ctx, score.Anchor, origin + direction * scale)
	end
	local function floorAt(pos: Vector3): CFrame
		local y = if ctx.ResolveFloorY then ctx.ResolveFloorY(pos) else floorY
		return formFrame(Vector3.new(pos.X, y, pos.Z), yaw)
	end
	local floorFrame = formFrame(Vector3.new(origin.X, floorY, origin.Z), yaw)
	local castLength = if uid == "Garou" then 15 else skill.Length or (lock - origin).Magnitude
	local lineEnd = origin + direction * castLength
	local beam = images.BeamCore ~= nil
	local chargeLife = math.max(0.14, first - pickup + 0.06)
	if elapsed < first then
		imprint(
			scope,
			folder,
			images.Seal,
			floorFrame,
			(if uid == "Sukuna" then 22 else 8) * scale,
			colors[2],
			math.max(0.2, first + 0.3 - elapsed),
			spin * 0.52
		)
	end
	schedule(pickup, function()
		local point = source()
		local life = if uid == "Gojo" then 1.26 else chargeLife
		brush(scope, folder, meshes[1], formFrame(point, yaw), 2.76 * scale, life, spin * 1.45, "Gather", source)
		ink(scope, folder, uid, "Gathering", point, 5 * scale, source, life)
		if uid ~= "Gojo" then
			local follow = if uid == "Goku" or uid == "Sukuna" or uid == "Garou" or uid == "Dio" then nil else source
			local focus = if follow then point else origin
			local span = if uid == "Sukuna" then last - pickup else life + 0.12
			local width = if uid == "Sukuna" then 9 elseif follow then 3.86 else 6
			brush(scope, folder, meshes[2], formFrame(focus, yaw), width * scale, span, -spin * 0.92, "Gather", follow)
		end
	end)
	schedule(first - 0.066, function()
		local p = source()
		accents(scope, folder, images.Glint, p, colors[4], 3.9 * scale, 1, 0.19)
		if score.Anchor == "Hands" then
			local left = AAA.GetRigPoint(ctx, "LeftHand", p)
			local right = AAA.GetRigPoint(ctx, "RightHand", p)
			streak(scope, folder, images.Wake, left, right, colors[3], 1.35 * scale, 0.27, 1.7)
		else
			AAA.PlayRigTrail(ctx, scope, score.Anchor, first - 0.066, 0.28, 0.49, colors[4], colors[2])
		end
	end)
	if uid == "Gojo" then
		local function red()
			return AAA.GetRigPoint(ctx, "RightHand", origin + direction * scale)
		end
		schedule(first, function()
			brush(
				scope,
				folder,
				meshes[2],
				formFrame(red(), yaw),
				2.85 * scale,
				hitTimes[2] - first,
				-spin * 1.68,
				"Gather",
				red
			)
		end)
		schedule(hitTimes[2], function()
			accents(scope, folder, images.EtchedGlass, red(), WHITE, 6 * scale, 1, 0.54)
			imprint(scope, folder, images.Seal, floorAt(lock), 26, colors[4], 0.7, -0.17)
		end)
	end
	local previous = lock
	local seen: { [number]: boolean } = {}
	for i, beat in score.Beats do
		local at = hitTimes[i]
		if not at then
			break
		end
		schedule(at, function()
			local final = i == #hitTimes
			local place = beat.At
			local p = lock
			local start = source()
			local c = colors[beat.Color]
			local dia = beat.Diameter * scale
			if uid == "Muzan" and not final and ctx.WeakestEnemyAt then
				local current = ctx.WeakestEnemyAt(origin, 18)
				if not current then
					return
				end
				p = Vector3.new(current.X, lock.Y, current.Z)
			elseif place == "self" or place == "allies" then
				p = origin
			elseif place == "cone" then
				p = origin + direction * castLength * 0.58
			elseif place == "chain" then
				if i > 1 then
					start = previous
				end
				p = if final then previous else jump(ctx.EnemyPositions, seen, previous, origin)
				previous = p
			elseif place == "path" or place == "return" then
				p = origin:Lerp(lineEnd, 0.57)
				if place == "return" then
					start = lineEnd
				end
			end
			local landing = if place == "path" then lineEnd elseif place == "return" then origin else p
			if uid == "Gojo" and final then
				start = AAA.GetRigPoint(ctx, "RightHand", start)
			end
			local release = if uid == "Gojo"
					or uid == "Garou"
					or uid == "ZeroTwo"
					or uid == "Saitama"
				then final
				else i == 1
			if release then
				local run = if place == "line"
						or place == "path"
						or place == "cone"
					then castLength
					else (landing - start).Magnitude
				if (place == "line" or place == "path" or place == "cone" or beam) and run > 0.3 then
					local width = if beam then math.min(7, (skill.Width or 5) * 0.82) else math.min(9, dia * 0.65)
					local life = if beam then last - first + 0.13 else 0.39
					brush(scope, folder, meshes[3], formFrame(start, yaw), width, life, spin * 2.7, "Jet", nil, run)
				else
					brush(scope, folder, meshes[3], formFrame(p, yaw), dia * 0.7, 0.45, spin, "Release", nil)
				end
			end
			if not beam then
				local finish = if place == "line"
					then lineEnd
					elseif place == "self" then origin + Vector3.yAxis * 3 * scale
					else landing
				streak(
					scope,
					folder,
					images.Flow,
					start,
					finish,
					c,
					dia * 0.18,
					0.26,
					spin * (if i % 2 == 1 then 1 else -1)
				)
			end
			local frame = formFrame(p, yaw) * CFrame.Angles(0, 0, math.rad(beat.Roll))
			brush(scope, folder, meshes[4], frame, dia * 0.55, 0.31, spin * 0.44, "Pulse", nil)
			local group = if place == "all"
				then ctx.EnemyPositions
				elseif place == "allies" then ctx.AllyPositions
				else nil
			if (uid == "Bulma" or (uid == "Sakura" and final)) and ctx.AllyPositions then
				for _, ally in ctx.AllyPositions do
					local d = ally - p
					if d.X * d.X + d.Z * d.Z <= 13 * 13 then
						accents(scope, folder, images.Glint, Vector3.new(ally.X, p.Y, ally.Z), c, 3.1 * scale, 1, 0.47)
					end
				end
			end
			if group and #group > 0 then
				for _, point in group do
					ink(scope, folder, uid, beat.Role, Vector3.new(point.X, p.Y, point.Z), dia, nil)
				end
			else
				ink(scope, folder, uid, beat.Role, p, dia, nil)
			end
			if final then
				brush(scope, folder, meshes[5], formFrame(p, yaw), dia * 0.87, 0.56, -spin * 0.78, "Climax", nil)
				local floor = floorAt(p)
				local span = if uid == "Sukuna" then 39 * scale else dia * 0.94
				brush(scope, folder, meshes[6], floor, span, 0.81, spin * 0.055, "Ground", nil)
				imprint(scope, folder, images.Aftermark, floor, span, c, 0.96, 0)
				accents(scope, folder, images.Mote, p, colors[3], 0.56 * scale, 7, 0.68)
				flash(scope, mount(scope, folder, "CastRim", p, 0.25), c, dia)
				scope.Delay(0.14, function()
					ink(scope, folder, uid, "Fallout", floor.Position + Vector3.yAxis * 1.2 * scale, dia, nil)
				end)
			end
		end)
	end
end

return Layers
