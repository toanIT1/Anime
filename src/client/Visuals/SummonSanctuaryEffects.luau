--!strict
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

type PartState = { part: BasePart, cframe: CFrame }
type ModelState = { model: Model, pivot: CFrame }

local SummonSanctuaryEffects = {}

local function collect(sanctuary: Instance): ({ PartState }, { ModelState })
	local parts: { PartState } = {}
	local models: { ModelState } = {}
	for _, child in sanctuary:GetChildren() do
		if child:IsA("Model") then
			local model = child :: Model
			if model.Name:match("^Summon_Crystal_Pylon") then
				for _, desc in model:GetDescendants() do
					if desc:IsA("BasePart") then
						local part = desc :: BasePart
						if part.Name:find("Crystal", 1, true) or part.Name:find("Ring", 1, true) then
							table.insert(parts, { part = part, cframe = part.CFrame })
						end
					end
				end
			elseif model.Name:match("^Floating_Crystal_Rock") then
				table.insert(models, { model = model, pivot = model:GetPivot() })
			end
		end
	end
	return parts, models
end

function SummonSanctuaryEffects.Start(): () -> ()
	local parts: { PartState }, models: { ModelState } = {}, {}
	local scanned = false
	local t = 0
	local connection: RBXScriptConnection? = nil
	connection = RunService.Heartbeat:Connect(function(dt: number)
		t += dt
		if not scanned then
			local sanctuary = Workspace:FindFirstChild("SummonSanctuary")
			if sanctuary then
				parts, models = collect(sanctuary)
				scanned = true
			end
		end
		for idx, state in ipairs(parts) do
			if state.part.Parent then
				local bob = math.sin(t * 1.8 + idx) * 0.45
				local pos = state.cframe.Position + Vector3.new(0, bob, 0)
				state.part.CFrame = CFrame.new(pos) * CFrame.Angles(0, t * 0.7, 0) * state.cframe.Rotation
			end
		end
		for idx, state in ipairs(models) do
			if state.model.Parent then
				local bob = math.sin(t * 1.2 + idx * 1.3) * 0.9
				local pos = state.pivot.Position + Vector3.new(0, bob, 0)
				state.model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, t * 0.25, 0) * state.pivot.Rotation)
			end
		end
	end)
	return function()
		if connection then
			connection:Disconnect()
			connection = nil
		end
	end
end

return SummonSanctuaryEffects
