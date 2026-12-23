--!strict
-- Standalone Auto-Running Server Entrypoint for PrototypeCh1 (Season 1 — Floor 1)
-- Creates:
--   1. `ReplicatedStorage.PrototypeCh1Remotes` (`TeleportToPrototype` RemoteEvent & `EnterFloor1Server` BindableEvent)
--   2. `Workspace.PrototypeCh1TestMap`
--   3. Direct Server Auto-Binder on Central Tower Portals (`TowerDoorPortalTrigger`, `TrialPortal`, `TowerPortal`, `Floor1Portal = true`)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ProtoConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PrototypeCh1"):WaitForChild("ProtoConfig"))
local ProtoMapBuilder = require(script.Parent:WaitForChild("ProtoMapBuilder"))
local ProtoGridEngine = require(script.Parent:WaitForChild("ProtoGridEngine"))

local existingRemotes = ReplicatedStorage:FindFirstChild(ProtoConfig.REMOTES_FOLDER)
if existingRemotes then existingRemotes:Destroy() end
local remotesFolder = Instance.new("Folder"); remotesFolder.Name = ProtoConfig.REMOTES_FOLDER; remotesFolder.Parent = ReplicatedStorage

local function createRemoteEvent(name: string): RemoteEvent
	local re = Instance.new("RemoteEvent"); re.Name = name; re.Parent = remotesFolder; return re
end

local reTeleport = createRemoteEvent(ProtoConfig.Remotes.TeleportToPrototype)
local reReturnLobby = createRemoteEvent(ProtoConfig.Remotes.ReturnToLobby)
local reStartRound = createRemoteEvent(ProtoConfig.Remotes.StartRound)
local reEnterFloor = createRemoteEvent(ProtoConfig.Remotes.EnterFloor)
local rePlaceBarricade = createRemoteEvent(ProtoConfig.Remotes.PlaceBarricade)
local reRepairBarricade = createRemoteEvent(ProtoConfig.Remotes.RepairBarricade)
local reRemoveBarricade = createRemoteEvent(ProtoConfig.Remotes.RemoveBarricade)
local reOpenFloorSelector = createRemoteEvent(ProtoConfig.Remotes.OpenFloorSelector)
local reBurnStructure = createRemoteEvent(ProtoConfig.Remotes.BurnStructure)
local reSkipBurnPhase = createRemoteEvent(ProtoConfig.Remotes.SkipBurnPhase)
local reReset = createRemoteEvent(ProtoConfig.Remotes.ResetPrototype)
local reToggleAuto = createRemoteEvent(ProtoConfig.Remotes.ToggleAutoMode)
local reMoveUnit = createRemoteEvent(ProtoConfig.Remotes.MoveUnitToCell)
local reSelectBuff = createRemoteEvent(ProtoConfig.Remotes.SelectPreBossBuff)
local reManualBuff = createRemoteEvent(ProtoConfig.Remotes.TriggerManualBuff)
local reTransferEnergy = createRemoteEvent(ProtoConfig.Remotes.TransferEnergyTether)
local rePlaceFlag = createRemoteEvent(ProtoConfig.Remotes.PlaceTargetFlag)
local reSubmitQTE = createRemoteEvent(ProtoConfig.Remotes.SubmitKeyQTEResult)
local reClickEvo = createRemoteEvent(ProtoConfig.Remotes.ClickEvolutionTarget)
local reReportDodge = createRemoteEvent(ProtoConfig.Remotes.ReportShockwaveDodge)
local reCastHotbarDrop = createRemoteEvent(ProtoConfig.Remotes.CastHotbarDrop)
local reSkipTutorial = createRemoteEvent(ProtoConfig.Remotes.SkipTutorial)
local reNotifyTutorialUI = createRemoteEvent(ProtoConfig.Remotes.NotifyTutorialUIEvent)
local reDeployBagUnit = createRemoteEvent(ProtoConfig.Remotes.DeployBagUnit)
local reRecallUnit = createRemoteEvent(ProtoConfig.Remotes.RecallDeployedUnit)
local reRequestUnitBag = createRemoteEvent(ProtoConfig.Remotes.RequestUnitBag)

-- Server-Side Handoff API (`EnterFloor1Server`)
local beEnterServer = Instance.new("BindableEvent"); beEnterServer.Name = "EnterFloor1Server"; beEnterServer.Parent = remotesFolder

local reStateSync = createRemoteEvent(ProtoConfig.Remotes.StateSync)
local reVFXEvent = createRemoteEvent(ProtoConfig.Remotes.VFXEvent)
local reOfferBuffs = createRemoteEvent(ProtoConfig.Remotes.OfferPreBossBuffs)
local reStartKeyQTE = createRemoteEvent(ProtoConfig.Remotes.StartKeyQTE)
local reUpdateEvoBar = createRemoteEvent(ProtoConfig.Remotes.UpdateEvolutionBar)
local reShowBanner = createRemoteEvent(ProtoConfig.Remotes.ShowBanner)
local reUpdateGold = createRemoteEvent(ProtoConfig.Remotes.UpdateGold)
local reSyncHotbar = createRemoteEvent(ProtoConfig.Remotes.SyncHotbar)
local reUpdateCombo = createRemoteEvent(ProtoConfig.Remotes.UpdateComboCounter)
local reShowUltiCutIn = createRemoteEvent(ProtoConfig.Remotes.ShowUltiCutIn)
local reSyncTutorial = createRemoteEvent(ProtoConfig.Remotes.SyncTutorial)
local reSyncUnitBag = createRemoteEvent(ProtoConfig.Remotes.SyncUnitBag)

local mapHandles = ProtoMapBuilder.BuildMap()
ProtoGridEngine.Init(mapHandles, {
	StateSync = reStateSync, VFXEvent = reVFXEvent, OfferPreBossBuffs = reOfferBuffs, StartKeyQTE = reStartKeyQTE,
	UpdateEvolutionBar = reUpdateEvoBar, ShowBanner = reShowBanner, UpdateGold = reUpdateGold, SyncHotbar = reSyncHotbar,
	UpdateComboCounter = reUpdateCombo, ShowUltiCutIn = reShowUltiCutIn, SyncTutorial = reSyncTutorial, SyncUnitBag = reSyncUnitBag,
	OpenFloorSelector = reOpenFloorSelector,
})

local lastPortalEntryByPlayer: { [Player]: number } = {}
local function openFloorSelectorForPlayer(player: Player)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or not player.Parent then return end
	if player:GetAttribute("InFloor1Battle") == true then return end
	local now = os.clock()
	if (now - (lastPortalEntryByPlayer[player] or 0)) < 1.5 then return end
	lastPortalEntryByPlayer[player] = now
	reOpenFloorSelector:FireClient(player, ProtoGridEngine.GetFloorSelectorData(player))
end

reTeleport.OnServerEvent:Connect(function(player: Player) openFloorSelectorForPlayer(player) end)
beEnterServer.Event:Connect(function(player: any)
	if typeof(player) == "Instance" and player:IsA("Player") then openFloorSelectorForPlayer(player) end
end)
reOpenFloorSelector.OnServerEvent:Connect(function(player: Player)
	if typeof(player) == "Instance" and player:IsA("Player") and player.Parent then
		reOpenFloorSelector:FireClient(player, ProtoGridEngine.GetFloorSelectorData(player))
	end
end)
reBurnStructure.OnServerEvent:Connect(function(player: Player, structureId: any) ProtoGridEngine.BurnStructure(player, structureId) end)
reSkipBurnPhase.OnServerEvent:Connect(function(player: Player) ProtoGridEngine.SkipBurnPhase(player) end)
reReturnLobby.OnServerEvent:Connect(function(player: Player)
	lastPortalEntryByPlayer[player] = os.clock()
	ProtoGridEngine.ReturnToLobby(player)
end)
reStartRound.OnServerEvent:Connect(function(player: Player) ProtoGridEngine.StartRound(player) end)
reEnterFloor.OnServerEvent:Connect(function(player: Player, floorNum: any) ProtoGridEngine.EnterFloor(player, floorNum) end)
rePlaceBarricade.OnServerEvent:Connect(function(player: Player, col: any, row: any) ProtoGridEngine.PlaceBarricade(player, col, row) end)
reRepairBarricade.OnServerEvent:Connect(function(player: Player, barricadeId: any) ProtoGridEngine.RepairBarricade(player, barricadeId) end)
reRemoveBarricade.OnServerEvent:Connect(function(player: Player, col: any, row: any) ProtoGridEngine.RemoveBarricade(player, col, row) end)
reReset.OnServerEvent:Connect(function(player: Player) ProtoGridEngine.ResetPrototype(player) end)
reToggleAuto.OnServerEvent:Connect(function(player: Player) ProtoGridEngine.ToggleAutoMode(player) end)
reMoveUnit.OnServerEvent:Connect(function(player: Player, unitUid: any, col: any, row: any) ProtoGridEngine.MoveUnitToCell(player, unitUid, col, row) end)
reSelectBuff.OnServerEvent:Connect(function(player: Player, buffId: any) ProtoGridEngine.SelectPreBossBuff(player, buffId) end)
reManualBuff.OnServerEvent:Connect(function(player: Player) ProtoGridEngine.TriggerManualBuff(player) end)
reTransferEnergy.OnServerEvent:Connect(function(player: Player, sourceUid: any, targetUid: any) ProtoGridEngine.TransferEnergyTether(player, sourceUid, targetUid) end)
rePlaceFlag.OnServerEvent:Connect(function(player: Player, enemyUid: any) ProtoGridEngine.PlaceTargetFlag(player, enemyUid) end)
reSubmitQTE.OnServerEvent:Connect(function(player: Player, qteId: any, success: any) ProtoGridEngine.SubmitKeyQTEResult(player, qteId, success) end)
reClickEvo.OnServerEvent:Connect(function(player: Player, unitUid: any) ProtoGridEngine.ClickEvolutionTarget(player, unitUid) end)
reReportDodge.OnServerEvent:Connect(function(player: Player) ProtoGridEngine.ReportShockwaveDodge(player) end)
reCastHotbarDrop.OnServerEvent:Connect(function(player: Player, slotIndex: any, targetCol: any, targetRow: any) ProtoGridEngine.CastHotbarDrop(player, slotIndex, targetCol, targetRow) end)
reSkipTutorial.OnServerEvent:Connect(function(player: Player) ProtoGridEngine.SkipTutorial(player) end)
reNotifyTutorialUI.OnServerEvent:Connect(function(player: Player, eventName: any) ProtoGridEngine.NotifyTutorialUIEvent(player, eventName) end)
reDeployBagUnit.OnServerEvent:Connect(function(player: Player, unitGuid: any, col: any, row: any) ProtoGridEngine.DeployBagUnit(player, unitGuid, col, row) end)
reRecallUnit.OnServerEvent:Connect(function(player: Player, unitGuid: any) ProtoGridEngine.RecallDeployedUnit(player, unitGuid) end)
reRequestUnitBag.OnServerEvent:Connect(function(player: Player) ProtoGridEngine.PushUnitBagToPlayer(player) end)

-- Direct Server Auto-Binder on Central Tower Portals (Existing + Newly Added Workspace Descendants)
local boundPortals: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function bindTriggerPart(part: BasePart)
	if boundPortals[part] then return end
	boundPortals[part] = true
	part.CanTouch = true
	part.Touched:Connect(function(hit: BasePart)
		local char = hit and hit.Parent
		if not char then return end
		local plr = Players:GetPlayerFromCharacter(char)
		if plr then openFloorSelectorForPlayer(plr) end
	end)
end

local function bindPortalPrompt(prompt: ProximityPrompt)
	if boundPortals[prompt] then return end
	boundPortals[prompt] = true
	prompt.ActionText = "Chọn Tầng — Season 1: New World"
	prompt.Triggered:Connect(function(plr: Player) openFloorSelectorForPlayer(plr) end)
end

local function bindPortalClick(cd: ClickDetector)
	if boundPortals[cd] then return end
	boundPortals[cd] = true
	cd.MouseClick:Connect(function(plr: Player) openFloorSelectorForPlayer(plr) end)
end

local function isExcludedChallengeTower(inst: Instance): boolean
	return inst.Name == "ChallengeTowerPrompt" or inst:FindFirstAncestor("ChallengeTower") ~= nil
end

local function isCentralTowerPortal(inst: Instance): boolean
	if isExcludedChallengeTower(inst) then
		return false
	end
	if inst:GetAttribute("Floor1Portal") == true then return true end
	local n = inst.Name
	return n == "TrialPortal" or n == "TowerPortal" or n == "TowerDoorPortalTrigger" or n == "TowerEntryThresholdRing"
end

local function bindTowerPortalInstance(inst: Instance)
	if not isCentralTowerPortal(inst) then return end
	if inst:IsA("BasePart") then bindTriggerPart(inst)
	elseif inst:IsA("ProximityPrompt") then bindPortalPrompt(inst)
	elseif inst:IsA("ClickDetector") then bindPortalClick(inst)
	elseif inst:IsA("Model") and inst.PrimaryPart then bindTriggerPart(inst.PrimaryPart) end
	for _, desc in ipairs(inst:GetDescendants()) do
		if isExcludedChallengeTower(desc) then continue end
		if desc:IsA("ProximityPrompt") then bindPortalPrompt(desc)
		elseif desc:IsA("ClickDetector") then bindPortalClick(desc)
		elseif desc:IsA("BasePart") and (desc.Name == "RingTrigger" or desc.Name == "TowerDoorPortalTrigger" or desc.Name == "TowerEntryThresholdRing") then bindTriggerPart(desc) end
	end
end

for _, desc in ipairs(Workspace:GetDescendants()) do bindTowerPortalInstance(desc) end
Workspace.DescendantAdded:Connect(function(desc: Instance)
	if isExcludedChallengeTower(desc) then return end
	if isCentralTowerPortal(desc) then
		bindTowerPortalInstance(desc)
	elseif desc:IsA("ProximityPrompt") or desc:IsA("ClickDetector") or (desc:IsA("BasePart") and desc.Name == "RingTrigger") then
		local cur = desc.Parent
		while cur and cur ~= Workspace do
			if isCentralTowerPortal(cur) then
				if desc:IsA("ProximityPrompt") then bindPortalPrompt(desc)
				elseif desc:IsA("ClickDetector") then bindPortalClick(desc)
				elseif desc:IsA("BasePart") then bindTriggerPart(desc) end
				break
			end
			cur = cur.Parent
		end
	end
end)

Players.PlayerAdded:Connect(function(player: Player)
	task.delay(0.8, function() if player.Parent then ProtoGridEngine.PushStateToPlayer(player) end end)
end)
Players.PlayerRemoving:Connect(function(player: Player)
	lastPortalEntryByPlayer[player] = nil
	ProtoGridEngine.HandlePlayerRemoving(player)
end)