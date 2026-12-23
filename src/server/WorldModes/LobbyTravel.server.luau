--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local Remotes = require(Shared.Remotes)
local destinations = require(Shared.GameConfig).LobbyTravel

local function travel(player: Player, id: unknown): string
	if not Remotes.CheckRateLimit(player, "LobbyTravel", 1, 1.5) then
		return "Please wait a moment."
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0
		or root.Anchored or humanoid.Sit or player:GetAttribute("InFloor1Battle") == true then
		return "You can't travel right now."
	end
	local p = root.Position
	-- The five lobby islands (Plaza, Summon North, Forge West, Trials East, Upgrade South) and connecting bridges.
	local x = math.abs(p.X - 360)
	if p.Y < 128 or p.Y > 480 or not ((x < 1150 and math.abs(p.Z) < 360)
		or (x < 310 and math.abs(p.Z) < 1150)) then
		return "Return to the lobby first."
	end
	for _, stop in destinations do
		if stop.Id ~= id then continue end
		local zone = workspace:FindFirstChild(stop.Zone)
		if not zone then break end
		local params = RaycastParams.new()
		params.RespectCanCollide = true
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = {zone}
		local hit = workspace:Raycast(stop.Point + Vector3.yAxis * 6, -Vector3.yAxis * 10, params)
		if not hit or hit.Normal.Y < 0.9 or math.abs(hit.Position.Y - stop.Point.Y) > 1 then break end
		local target = hit.Position + Vector3.yAxis * math.max(3.5, humanoid.HipHeight + root.Size.Y / 2 + 0.5)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		character:PivotTo(CFrame.lookAt(target, target + stop.Face))
		return ""
	end
	return "Destination unavailable."
end

Remotes.GetFunction(Remotes.FunctionNames.LobbyTravel).OnServerInvoke = travel
