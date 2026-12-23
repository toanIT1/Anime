--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local ProtoConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PrototypeCh1"):WaitForChild("ProtoConfig"))
local ProtoEventsClient = require(script.Parent:WaitForChild("ProtoEventsClient"))
local ProtoHUD = require(script.Parent:WaitForChild("ProtoHUD"))

local remotesFolder = ReplicatedStorage:WaitForChild(ProtoConfig.REMOTES_FOLDER)
local reTeleport = remotesFolder:WaitForChild(ProtoConfig.Remotes.TeleportToPrototype) :: RemoteEvent
local reReturnLobby = remotesFolder:WaitForChild(ProtoConfig.Remotes.ReturnToLobby) :: RemoteEvent
local reStartRound = remotesFolder:WaitForChild(ProtoConfig.Remotes.StartRound) :: RemoteEvent
local reEnterFloor = remotesFolder:WaitForChild(ProtoConfig.Remotes.EnterFloor) :: RemoteEvent
local rePlaceBarricade = remotesFolder:WaitForChild(ProtoConfig.Remotes.PlaceBarricade) :: RemoteEvent
local reRemoveBarricade = remotesFolder:WaitForChild(ProtoConfig.Remotes.RemoveBarricade) :: RemoteEvent
local reOpenFloorSelector = remotesFolder:WaitForChild(ProtoConfig.Remotes.OpenFloorSelector) :: RemoteEvent
local reBurnStructure = remotesFolder:WaitForChild(ProtoConfig.Remotes.BurnStructure) :: RemoteEvent
local reSkipBurnPhase = remotesFolder:WaitForChild(ProtoConfig.Remotes.SkipBurnPhase) :: RemoteEvent
local reReset = remotesFolder:WaitForChild(ProtoConfig.Remotes.ResetPrototype) :: RemoteEvent
local reToggleAuto = remotesFolder:WaitForChild(ProtoConfig.Remotes.ToggleAutoMode) :: RemoteEvent
local reMoveUnit = remotesFolder:WaitForChild(ProtoConfig.Remotes.MoveUnitToCell) :: RemoteEvent
local reCastHotbarDrop = remotesFolder:WaitForChild(ProtoConfig.Remotes.CastHotbarDrop) :: RemoteEvent
local reSelectBuff = remotesFolder:WaitForChild(ProtoConfig.Remotes.SelectPreBossBuff) :: RemoteEvent
local reTransferEnergy = remotesFolder:WaitForChild(ProtoConfig.Remotes.TransferEnergyTether) :: RemoteEvent
local rePlaceFlag = remotesFolder:WaitForChild(ProtoConfig.Remotes.PlaceTargetFlag) :: RemoteEvent
local reSubmitQTE = remotesFolder:WaitForChild(ProtoConfig.Remotes.SubmitKeyQTEResult) :: RemoteEvent
local reClickEvo = remotesFolder:WaitForChild(ProtoConfig.Remotes.ClickEvolutionTarget) :: RemoteEvent
local reReportDodge = remotesFolder:WaitForChild(ProtoConfig.Remotes.ReportShockwaveDodge) :: RemoteEvent
local reSkipTutorial = remotesFolder:WaitForChild(ProtoConfig.Remotes.SkipTutorial) :: RemoteEvent
local reNotifyTutorialUI = remotesFolder:WaitForChild(ProtoConfig.Remotes.NotifyTutorialUIEvent) :: RemoteEvent
local reDeployBagUnit = remotesFolder:WaitForChild(ProtoConfig.Remotes.DeployBagUnit) :: RemoteEvent
local reRecallUnit = remotesFolder:WaitForChild(ProtoConfig.Remotes.RecallDeployedUnit) :: RemoteEvent
local reRequestUnitBag = remotesFolder:WaitForChild(ProtoConfig.Remotes.RequestUnitBag) :: RemoteEvent

local reStateSync = remotesFolder:WaitForChild(ProtoConfig.Remotes.StateSync) :: RemoteEvent
local reVFXEvent = remotesFolder:WaitForChild(ProtoConfig.Remotes.VFXEvent) :: RemoteEvent
local reOfferBuffs = remotesFolder:WaitForChild(ProtoConfig.Remotes.OfferPreBossBuffs) :: RemoteEvent
local reStartKeyQTE = remotesFolder:WaitForChild(ProtoConfig.Remotes.StartKeyQTE) :: RemoteEvent
local reUpdateEvoBar = remotesFolder:WaitForChild(ProtoConfig.Remotes.UpdateEvolutionBar) :: RemoteEvent
local reShowBanner = remotesFolder:WaitForChild(ProtoConfig.Remotes.ShowBanner) :: RemoteEvent
local reUpdateGold = remotesFolder:WaitForChild(ProtoConfig.Remotes.UpdateGold) :: RemoteEvent
local reSyncHotbar = remotesFolder:WaitForChild(ProtoConfig.Remotes.SyncHotbar) :: RemoteEvent
local reUpdateComboCounter = remotesFolder:WaitForChild(ProtoConfig.Remotes.UpdateComboCounter) :: RemoteEvent
local reShowUltiCutIn = remotesFolder:WaitForChild(ProtoConfig.Remotes.ShowUltiCutIn) :: RemoteEvent
local reSyncTutorial = remotesFolder:WaitForChild(ProtoConfig.Remotes.SyncTutorial) :: RemoteEvent
local reSyncUnitBag = remotesFolder:WaitForChild(ProtoConfig.Remotes.SyncUnitBag) :: RemoteEvent

local isInArena = false

ProtoHUD.Build({
	OnToggleArena = function()
		if isInArena then
			ProtoHUD.SetGuideVisible(false)
			ProtoHUD.SetBuffDrawerVisible(false)
			ProtoEventsClient.RestoreOriginalLighting()
			reReturnLobby:FireServer()
		else
			reTeleport:FireServer()
		end
	end,
	OnStartRound = function() reStartRound:FireServer() end,
	OnReset = function() reReset:FireServer() end,
	OnToggleAuto = function() reToggleAuto:FireServer() end,
	OnToggleTargetFlag = function() ProtoEventsClient.ToggleFlagMode() end,
	OnSelectBuff = function(buffId: string) reSelectBuff:FireServer(buffId) end,
	OnReturnLobby = function()
		ProtoHUD.SetGuideVisible(false)
		ProtoHUD.SetBuffDrawerVisible(false)
		ProtoEventsClient.RestoreOriginalLighting()
		reReturnLobby:FireServer()
	end,
	OnSelectHeroForMove = function(unitUid: string) ProtoEventsClient.SelectUnitByUid(unitUid) end,
	OnClickEvoButton = function() ProtoEventsClient.TriggerEvolutionClickFromHUD() end,
	OnClickHotbarSlot = function(slotIndex: number) ProtoEventsClient.ToggleAimSlot(slotIndex) end,
	OnSkipTutorial = function() reSkipTutorial:FireServer() end,
	OnTutorialUIEvent = function(eventName: string) reNotifyTutorialUI:FireServer(eventName) end,
	OnRequestUnitBag = function() reRequestUnitBag:FireServer() end,
	OnSelectBagUnitForPlace = function(bagUnit: ProtoConfig.BagUnitEntry) ProtoEventsClient.BeginBagUnitPlacement(bagUnit) end,
	OnCancelBagPlacement = function() ProtoEventsClient.CancelBagUnitPlacement() end,
	OnRecallUnit = function(unitGuid: string) reRecallUnit:FireServer(unitGuid) end,
	OnEnterFloor = function(floorNum: number) reEnterFloor:FireServer(floorNum) end,
	OnOpenFloorSelector = function() reOpenFloorSelector:FireServer() end,
	OnSkipBurnPhase = function() reSkipBurnPhase:FireServer() end,
	OnToggleBarricadeMode = function() ProtoEventsClient.ToggleBarricadeMode() end,
	OnCancelBarricadeMode = function() ProtoEventsClient.CancelBarricadePlacement() end,
})

ProtoEventsClient.Init({
	MoveUnitToCell = function(unitUid: string, col: number, row: number) reMoveUnit:FireServer(unitUid, col, row) end,
	DeployBagUnit = function(unitGuid: string, col: number, row: number) reDeployBagUnit:FireServer(unitGuid, col, row) end,
	PlaceBarricade = function(col: number, row: number) rePlaceBarricade:FireServer(col, row) end,
	RemoveBarricade = function(col: number, row: number) reRemoveBarricade:FireServer(col, row) end,
	CastHotbarDrop = function(slotIndex: number, col: number, row: number) reCastHotbarDrop:FireServer(slotIndex, col, row) end,
	TransferEnergyTether = function(sourceUid: string, targetUid: string) reTransferEnergy:FireServer(sourceUid, targetUid) end,
	PlaceTargetFlag = function(enemyUid: string) rePlaceFlag:FireServer(enemyUid) end,
	SubmitKeyQTEResult = function(qteId: string, success: boolean) reSubmitQTE:FireServer(qteId, success) end,
	ClickEvolutionTarget = function(unitUid: string) reClickEvo:FireServer(unitUid) end,
	ReportShockwaveDodge = function() reReportDodge:FireServer() end,
	OnShowLocalBanner = function(text: string, style: string) ProtoHUD.ShowBanner(text, style) end,
	OnSelectionChanged = function(unitUid: string?) ProtoHUD.SetSelectedUnit(unitUid) end,
	OnBagPlacementChanged = function(bagUnit: ProtoConfig.BagUnitEntry?) ProtoHUD.SetBagPlacementMode(bagUnit) end,
	OnBarricadeModeChanged = function(armed: boolean) ProtoHUD.SetBarricadeModeArmed(armed) end,
	OnFlagModeChanged = function(armed: boolean) ProtoHUD.SetFlagModeArmed(armed) end,
	OnAimingSlotChanged = function(slotIndex: number?) ProtoHUD.SetAimingSlot(slotIndex) end,
	OnQTEProgress = function(stepIndex: number, wrongFlash: boolean) ProtoHUD.UpdateKeyQTEProgress(stepIndex, wrongFlash) end,
	OnQTEClosed = function() ProtoHUD.HideKeyQTE() end,
})

reStateSync.OnClientEvent:Connect(function(snapshot: any)
	if typeof(snapshot) == "table" then
		isInArena = snapshot.InArena == true
		ProtoEventsClient.UpdateState(snapshot)
		ProtoHUD.Render(snapshot)
	end
end)
reVFXEvent.OnClientEvent:Connect(function(eventType: any, payload: any)
	if typeof(eventType) == "string" then ProtoEventsClient.HandleVFXEvent(eventType, payload) end
end)
reOfferBuffs.OnClientEvent:Connect(function(cards: any) if typeof(cards) == "table" then ProtoHUD.ShowBuffChoices(cards) end end)
reStartKeyQTE.OnClientEvent:Connect(function(qteId: any, keys: any, duration: any, context: any)
	if typeof(qteId) == "string" and typeof(keys) == "table" and typeof(duration) == "number" then
		ProtoEventsClient.StartKeyQTE(qteId, keys, duration)
		ProtoHUD.ShowKeyQTE(keys, duration, if typeof(context) == "string" then context else "SupportSlash")
	end
end)
reUpdateEvoBar.OnClientEvent:Connect(function(data: any) if typeof(data) == "table" then ProtoEventsClient.SetEvolutionState(data); ProtoHUD.UpdateEvolutionBar(data) end end)
reShowBanner.OnClientEvent:Connect(function(text: any, style: any) if typeof(text) == "string" then ProtoHUD.ShowBanner(text, if typeof(style) == "string" then style else "Info") end end)
reUpdateGold.OnClientEvent:Connect(function(total: any, delta: any) if typeof(total) == "number" then ProtoHUD.UpdateGold(total, if typeof(delta) == "number" then delta else 0) end end)
reSyncHotbar.OnClientEvent:Connect(function(slots: any) if typeof(slots) == "table" then ProtoEventsClient.UpdateHotbar(slots); ProtoHUD.UpdateHotbar(slots) end end)
reUpdateComboCounter.OnClientEvent:Connect(function(hits: any, tierLabel: any, bonusText: any)
	if typeof(hits) == "number" then
		ProtoHUD.UpdateComboCounter(hits, if typeof(tierLabel) == "string" then tierLabel else "", if typeof(bonusText) == "string" then bonusText else "")
	end
end)
reShowUltiCutIn.OnClientEvent:Connect(function(unitName: any, ultName: any, accentColor: any)
	if typeof(unitName) == "string" and typeof(ultName) == "string" then ProtoHUD.ShowUltiCutIn(unitName, ultName, if typeof(accentColor) == "Color3" then accentColor else nil) end
end)
reSyncTutorial.OnClientEvent:Connect(function(data: any) if typeof(data) == "table" then ProtoHUD.UpdateTutorial(data); ProtoEventsClient.SetTutorialState(data) end end)
reSyncUnitBag.OnClientEvent:Connect(function(ownedUnits: any, maxDeploy: any)
	if typeof(ownedUnits) == "table" then
		ProtoHUD.UpdateUnitBag(ownedUnits, if typeof(maxDeploy) == "number" then maxDeploy else ProtoConfig.MAX_DEPLOY_UNITS)
	end
end)
reOpenFloorSelector.OnClientEvent:Connect(function(data: any)
	ProtoHUD.ShowFloorSelector(if typeof(data) == "table" then data else nil)
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed or input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	if input.KeyCode == Enum.KeyCode.Escape and ProtoHUD.IsFloorSelectorVisible() then
		ProtoHUD.SetFloorSelectorVisible(false)
		return
	end
	if not isInArena then return end
	if input.KeyCode == Enum.KeyCode.H and not ProtoEventsClient.IsQTEActive() then ProtoHUD.ToggleGuide()
	elseif input.KeyCode == Enum.KeyCode.Escape then
		if ProtoHUD.IsBuffDrawerVisible() then ProtoHUD.SetBuffDrawerVisible(false)
		elseif ProtoHUD.IsBagVisible() then ProtoHUD.SetBagVisible(false)
		elseif ProtoHUD.IsGuideVisible() then ProtoHUD.SetGuideVisible(false) end
	end
end)
script.Destroying:Connect(function() ProtoEventsClient.RestoreOriginalLighting() end)