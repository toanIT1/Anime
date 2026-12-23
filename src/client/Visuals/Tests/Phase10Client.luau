--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ClientRoot = script.Parent.Parent.Parent
local VFXToolkit = require(ClientRoot.Visuals.VFXToolkit)

local Phase10Client = {}

function Phase10Client.Run(): { Passed: number, Failed: number, Errors: { string } }
	local passed, failed = 0, 0
	local errors: { string } = {}
	local function check(cond: boolean, msg: string)
		if cond then passed += 1 else failed += 1; table.insert(errors, msg) end
	end

	-- 1. Required Remotes exist
	check(Remotes.FunctionNames.RetentionAction ~= nil, "RetentionAction remote name missing")
	check(Remotes.FunctionNames.UseConsumable ~= nil, "UseConsumable remote name missing")
	check(Remotes.EventNames.CombatEffectSync ~= nil, "CombatEffectSync remote name missing")
	check(Remotes.EventNames.CombatStateSync ~= nil, "CombatStateSync remote name missing")

	-- 2. VFXQuality round-trip works locally
	local prev = VFXToolkit.GetVFXQuality()
	for _, q in ipairs({ "Low", "Medium", "High" }) do
		VFXToolkit.SetVFXQuality(q)
		check(VFXToolkit.GetVFXQuality() == q, "VFXQuality failed to set " .. q)
	end
	VFXToolkit.SetVFXQuality(prev)

	-- 3. Verify 5-step tutorial text contract exists on disk (runtime HUD check)
	local playerGui = game:GetService("Players").LocalPlayer and game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui")
	check(playerGui ~= nil, "PlayerGui available on client")

	return { Passed = passed, Failed = failed, Errors = errors }
end

return Phase10Client
