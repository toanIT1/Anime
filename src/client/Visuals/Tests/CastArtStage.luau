--!strict
-- Studio-only playback fixture. Uses neutral, unadorned R15 mannequins on a client-local floor.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")

local Art = require(ReplicatedStorage.Shared.CastArt)
local Roster = require(ReplicatedStorage.Shared.TacticalRoster)
local Assets = require(ReplicatedStorage.Shared.VFXAssets)
local Engine = require(script.Parent.Parent.UnitSkillVFXEngine)
local Layers = require(script.Parent.Parent.CastLayers)
local Status = require(script.Parent.Parent.CombatStatusVFX)
local Toolkit = require(script.Parent.Parent.VFXToolkit)

local Stage = {}
local floor = Vector3.new(0, 724, 0)
local battleId = 260026
local fixture: Folder? = nil
local rig: Model? = nil
local original: { [ScreenGui]: boolean } = {}
local oldCamera: CFrame? = nil
local oldFocus = CFrame.identity
local oldType = Enum.CameraType.Custom
local oldFov = 70
local oldClock = 12
local counter = 0
local function mannequin(color: Color3): Model
	local desc = Instance.new("HumanoidDescription")
	local model = Players:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
	desc:Destroy()
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			child.Color = color
			child.CanCollide = false
			child.CanTouch = false
			child.CanQuery = false
			child.Anchored = child.Name == "HumanoidRootPart"
		elseif child:IsA("Decal") or child:IsA("Animator") or child:IsA("BaseScript") then
			child:Destroy()
		elseif child:IsA("Humanoid") then
			child.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			child.EvaluateStateMachine = false
		end
	end
	return model
end

function Stage.Stop()
	if not fixture then
		return
	end
	Engine.CancelBattle(battleId)
	Status.ClearBattle(battleId)
	RunService:UnbindFromRenderStep("CastArtCamera")
	if oldCamera and workspace.CurrentCamera then
		workspace.CurrentCamera.CFrame = oldCamera
		workspace.CurrentCamera.FieldOfView = oldFov
		workspace.CurrentCamera.Focus = oldFocus
		workspace.CurrentCamera.CameraType = oldType
	end
	for gui, enabled in original do
		if gui.Parent then
			gui.Enabled = enabled
		end
	end
	table.clear(original)
	Lighting.ClockTime = oldClock
	if fixture then
		fixture:Destroy()
	end
	fixture = nil
	rig = nil
end

function Stage.Start(units: { string }): { string }
	assert(RunService:IsStudio() and RunService:IsRunning() and RunService:IsClient(), "Only in Studio client tests")
	Stage.Stop()
	local camera = assert(workspace.CurrentCamera, "No active camera")
	oldCamera = camera.CFrame
	oldFocus = camera.Focus
	oldType = camera.CameraType
	oldFov = camera.FieldOfView
	oldClock = Lighting.ClockTime
	local root = Instance.new("Folder")
	root.Name = "LocalCastInspection"
	root.Parent = workspace
	fixture = root
	local caster = mannequin(Color3.fromRGB(95, 135, 168))
	caster.Parent = root
	caster:PivotTo(CFrame.new(floor + Vector3.yAxis * 3))
	rig = caster
	local target = caster:Clone()
	target.Name = "Target"
	for _, v in target:GetDescendants() do
		if v:IsA("BasePart") then
			v.Color = Color3.fromRGB(191, 112, 74)
		end
	end
	target.Parent = root
	target:PivotTo(CFrame.new(floor + Vector3.new(0, 3, -15)) * CFrame.Angles(0, math.pi, 0))
	for x = -5, 5 do
		for z = -7, 4 do
			local shade = if (x + z) % 2 == 0 then Color3.fromRGB(62, 78, 83) else Color3.fromRGB(69, 86, 90)
			Toolkit.MakeSafePart(
				root,
				"Tile",
				Enum.PartType.Block,
				Vector3.new(7.98, 0.5, 7.98),
				CFrame.new(floor + Vector3.new(x * 8, -0.25, z * 8)),
				shade,
				Enum.Material.Slate,
				0
			)
		end
	end
	for _, item in Players.LocalPlayer.PlayerGui:GetChildren() do
		if item:IsA("ScreenGui") then
			original[item] = item.Enabled
			item.Enabled = false
		end
	end
	local targets: { Instance } = {}
	local failures: { string } = {}
	for _, uid in units do
		local score = assert(Art[uid], uid)
		Layers.Reside(caster, uid, caster:GetPivot().Position)
		assert(
			#score.Beats > 0 and score.Sheets.Resonance and score.Sheets.Gathering and score.Sheets.Fallout,
			uid .. " incomplete sheets"
		)
		for _, beat in score.Beats do
			assert(score.Sheets[beat.Role], uid .. beat.Role)
		end
		for _, mesh in score.Meshes do
			local m = Assets.GetMeshTemplate(mesh.Key)
			if not m then
				local part = Assets.CreateMeshPart(mesh.Key, nil, nil, nil, nil, nil, nil, true)
				if part then
					part:Destroy()
				end
				m = Assets.GetMeshTemplate(mesh.Key)
			end
			if m and m.MeshId == mesh.Id and m.TextureID == mesh.Surface then
				table.insert(targets, m)
			else
				table.insert(failures, mesh.Key)
			end
		end
		for _, id in score.Images do
			local d = Instance.new("Decal")
			d.Texture = id
			table.insert(targets, d)
		end
		for _, sheet in score.Sheets do
			local pe = Instance.new("ParticleEmitter")
			pe.Texture = sheet.Id
			table.insert(targets, pe)
		end
	end
	ContentProvider:PreloadAsync(targets, function(id, status)
		if status ~= Enum.AssetFetchStatus.Success then
			table.insert(failures, tostring(id) .. " " .. tostring(status))
		end
	end)
	for _, item in targets do
		if not item:IsA("MeshPart") then
			item:Destroy()
		end
	end
	Stage.Camera("game", true)
	return failures
end

function Stage.Camera(view: string, day: boolean, extent: number?)
	local offset = if view == "close"
		then Vector3.new(14, 6, 8)
		elseif view == "side" then Vector3.new(30, 9, 1)
		else Vector3.new(27, 25, 18)
	local focus = floor + Vector3.new(0, 2.6, if view == "close" then -4 else -8)
	if extent then
		focus = floor - Vector3.zAxis * 8
		offset = Vector3.new(0, extent * 2.85, extent * 0.55)
	end
	local cf = CFrame.lookAt(focus + offset, focus)
	RunService:UnbindFromRenderStep("CastArtCamera")
	RunService:BindToRenderStep("CastArtCamera", Enum.RenderPriority.Last.Value + 1, function()
		local camera = workspace.CurrentCamera
		if camera then
			camera.CameraType = Enum.CameraType.Scriptable
			camera.Focus = CFrame.new(focus)
			camera.CFrame = cf
			camera.FieldOfView = 43
		end
		Lighting.ClockTime = if day then 14 else 23
	end)
end

function Stage.Play(uid: string, lane: number?, cancelAfter: number?, distance: number?): number
	local root = assert(fixture, "Stage.Start required")
	local base = assert(rig, "No rig")
	local offset = Vector3.xAxis * (lane or 0)
	local model = if lane and lane ~= 0 then base:Clone() else base
	model.Parent = root
	local pos = floor + offset + Vector3.yAxis * 3
	local target = pos - Vector3.zAxis * (distance or 15)
	local scope = Toolkit.CreateVisualScope("ArtCheck_" .. uid)
	if model ~= base then
		scope.AddInstance(model)
	end
	local joints: { [string]: Motor6D | AnimationConstraint } = {}
	for _, obj in model:GetDescendants() do
		if obj:IsA("Motor6D") or obj:IsA("AnimationConstraint") then
			joints[obj.Name] = obj
		end
	end
	local duration = Engine.GetSkillDuration(uid)
	counter += 1
	local castId = tostring(counter)
	local start = os.clock()
	local function place(t: number)
		local pose, lift, lunge = Engine.ComputeUnitSkillPose(uid, math.min(t, duration), 1)
		local angles: { [string]: CFrame } = pose :: { [string]: CFrame }
		model:PivotTo(CFrame.new(pos + Vector3.new(0, lift, lunge)))
		for name, j in joints do
			j.Transform = angles[name] or CFrame.identity
		end
	end
	place(0)
	scope.AddConnection(RunService.PreSimulation:Connect(function()
		place(os.clock() - start)
	end))
	Engine.PlayUnitSkillVFX({
		UnitId = uid,
		UnitModel = model,
		VFXFolder = root,
		StartPos = pos,
		FacingYaw = 0,
		TargetPos = target,
		ResolveFloorY = function(_p)
			return floor.Y
		end,
		EnemyPositions = { target, target + Vector3.xAxis * 6, target - Vector3.xAxis * 6, target + Vector3.zAxis * 6 },
		AllyPositions = { pos, pos + Vector3.xAxis * 7 },
		IsLocal = false,
		RigScale = 1,
		SoleOffsetY = 3,
		HeadTopOffsetY = 2.5,
		BattleId = battleId,
		CastId = castId,
		StartsAt = workspace:GetServerTimeNow(),
		VFXScope = scope,
	})
	if cancelAfter then
		scope.Delay(cancelAfter, function()
			Engine.CancelCast(battleId, castId)
		end)
	end
	return duration
end

function Stage.Proc(uid: string)
	Status.Handle({
		Kind = "PassiveProc",
		BattleId = battleId,
		EntityGUID = uid,
		PassiveId = "Passive_" .. uid,
		Position = floor,
		TargetPosition = floor - Vector3.zAxis * 7,
	}, assert(fixture, "Stage.Start required"))
end

-- Studio guides use base stats. The resolver still owns target selection and damage.
function Stage.Inspect(uid: string)
	local def = assert(Roster[uid], uid)
	local skill = def.Skill
	local failures = Stage.Start({ uid })
	if #failures > 0 then
		warn(table.concat(failures, ", "))
	end
	local root = assert(fixture, "Stage.Start required")
	local range = def.AttackRangeStuds
	local distance = math.min(range, skill.Length or range)
	local origin = floor + Vector3.yAxis * 0.08
	local aim = origin - Vector3.zAxis * distance
	local target = root:FindFirstChild("Target")
	if target and target:IsA("Model") then
		target:PivotTo(CFrame.new(aim + Vector3.yAxis * 2.92) * CFrame.Angles(0, math.pi, 0))
	end
	local gold = Color3.fromRGB(255, 177, 45)
	local green = Color3.fromRGB(74, 255, 155)
	local function edge(a: Vector3, b: Vector3, color: Color3)
		Toolkit.MakeSafePart(
			root,
			"RangeGuide",
			Enum.PartType.Block,
			Vector3.new(if a.Y < origin.Y then 0.32 else 0.14, 0.06, (a - b).Magnitude + 0.03),
			CFrame.lookAt((a + b) / 2, b),
			color,
			Enum.Material.Neon,
			0.12
		)
	end
	local function arc(center: Vector3, radius: number, degrees: number, color: Color3)
		local count = math.ceil(degrees / 5)
		local last = center
		for i = 0, count do
			local angle = math.rad(degrees * (i / count - 0.5))
			local point = center + Vector3.new(math.sin(angle), 0, -math.cos(angle)) * radius
			if i > 0 or degrees < 360 then
				edge(last, point, color)
			end
			last = point
		end
		if degrees < 360 then
			edge(last, center, color)
		end
	end
	arc(origin - Vector3.yAxis * 0.04, range, 360, Color3.fromRGB(50, 192, 255))
	local length = skill.Length or 0
	local radius = skill.Radius or 0
	local centered = uid == "Sakura" or uid == "Akainu" or uid == "Killua" or skill.Shape == "AllyAoE"
	if skill.AngleDeg then
		arc(origin, length, skill.AngleDeg, gold)
	elseif skill.Width then
		local side = Vector3.xAxis * skill.Width / 2
		local tip = origin - Vector3.zAxis * length
		edge(origin - side, origin + side, gold)
		edge(origin - side, tip - side, gold)
		edge(origin + side, tip + side, gold)
		edge(tip - side, tip + side, gold)
	elseif radius > 0 then
		arc(if centered then aim else origin, radius, 360, if skill.Shape == "AllyAoE" then green else gold)
	elseif skill.Shape ~= "Global" then
		arc(aim, 1.6, 360, gold)
	end
	if uid == "Gojo" or uid == "Sakura" then
		arc(aim + Vector3.yAxis * 0.05, 13, 360, if uid == "Sakura" then green else Color3.fromRGB(211, 125, 255))
	end
	Stage.Camera("game", true, math.max(range + 8, length - 8, radius + 8, distance + math.max(radius, 13) - 8))
	print(uid, range, def.Geometry, skill.Description, def.Passive.Name, def.Passive.Description)
	Stage.Proc(uid)
	task.wait(1.2)
	if fixture == root then
		Stage.Play(uid, nil, nil, distance)
	end
end

function Stage.Counts(): { number }
	local art, particles = 0, 0
	for _, o in assert(fixture, "Stage.Start required"):GetDescendants() do
		if o:IsA("MeshPart") and string.find(o.Name, "__", 1, true) then
			art += 1
		end
		if o:IsA("ParticleEmitter") and o.Name ~= "ResidentAtlas" then
			particles += 1
		end
	end
	return { Engine.GetActiveCastCount(), Status.GetActiveCount(), art, particles }
end
return Stage
