--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

type SpinState = { part: BasePart, cframe: CFrame, rate: number }
type BobState = { part: BasePart, cframe: CFrame }

local ForgeIslandEffects = {}

local function collect(shrine: Instance): ({ SpinState }, { BobState })
	local rings: { SpinState } = {}
	local crystals: { BobState } = {}
	for _, desc in shrine:GetDescendants() do
		if desc:IsA("BasePart") then
			local part = desc :: BasePart
			if part.Name:find("RingA", 1, true) then
				table.insert(rings, { part = part, cframe = part.CFrame, rate = 0.55 })
			elseif part.Name:find("RingB", 1, true) then
				table.insert(rings, { part = part, cframe = part.CFrame, rate = -0.42 })
			elseif part.Name:find("Crystal", 1, true) then
				table.insert(crystals, { part = part, cframe = part.CFrame })
			end
		end
	end
	return rings, crystals
end

function ForgeIslandEffects.Start(): () -> ()
	local rings: { SpinState }, crystals: { BobState } = {}, {}
	local scanned = false
	local padsBound = false
	local t = 0
	local lastTeleport = 0
	local connections: { RBXScriptConnection } = {}

	local function tryBindPads()
		local forge = Workspace:FindFirstChild("ForgeIsland")
		local plaza = Workspace:FindFirstChild("SpawnPlaza")
		if not forge or not plaza then
			return
		end
		local toSpawn = forge:FindFirstChild("ForgeTeleportPad_ToSpawn")
		local toForge = plaza:FindFirstChild("ForgeTeleportPad_ToForge")
		if not (toSpawn and toSpawn:IsA("BasePart") and toForge and toForge:IsA("BasePart")) then
			return
		end
		local padToSpawn = toSpawn :: BasePart
		local padToForge = toForge :: BasePart

		local function targetFor(pad: BasePart, fallbackPad: BasePart): CFrame
			local attr = pad:GetAttribute("TargetCFrame")
			if typeof(attr) == "CFrame" then
				return attr :: CFrame
			end
			return CFrame.new(fallbackPad.Position + Vector3.new(0, 4, 0))
		end

		local function onTouch(hit: BasePart, target: CFrame)
			local character = Players.LocalPlayer.Character
			if not character then
				return
			end
			if hit ~= character:FindFirstChild("HumanoidRootPart") then
				return
			end
			local now = os.clock()
			if now - lastTeleport < 1.5 then
				return
			end
			lastTeleport = now
			character:PivotTo(target)
		end

		table.insert(connections, padToSpawn.Touched:Connect(function(hit: BasePart)
			onTouch(hit, targetFor(padToSpawn, padToForge))
		end))
		table.insert(connections, padToForge.Touched:Connect(function(hit: BasePart)
			onTouch(hit, targetFor(padToForge, padToSpawn))
		end))
		padsBound = true
	end

	local connection: RBXScriptConnection? = nil
	connection = RunService.Heartbeat:Connect(function(dt: number)
		t += dt
		if not scanned then
			local forge = Workspace:FindFirstChild("ForgeIsland")
			if forge then
				local shrine = forge:FindFirstChild("Trait_Reroll_Shrine")
				if shrine then
					rings, crystals = collect(shrine)
					scanned = true
				end
			end
		end
		if not padsBound then
			tryBindPads()
		end
		for _, state in rings do
			if state.part.Parent then
				state.part.CFrame = state.cframe * CFrame.Angles(0, t * state.rate, 0)
			end
		end
		for idx, state in crystals do
			if state.part.Parent then
				local bob = math.sin(t * 1.8 + idx) * 0.35
				local pos = state.cframe.Position + Vector3.new(0, bob, 0)
				state.part.CFrame = CFrame.new(pos) * CFrame.Angles(0, t * 0.5, 0) * state.cframe.Rotation
			end
		end
	end)

	return function()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		for _, c in connections do
			c:Disconnect()
		end
		table.clear(connections)
	end
end

return ForgeIslandEffects
