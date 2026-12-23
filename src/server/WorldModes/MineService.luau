--!strict

-- MineService: Idle AFK Unit Mining (Online + Offline 24/7 with 8h-16h Storage Cap)
-- Features:
--   * 4 Mine Zones unlocked by Tower HighestClearedFloor (0 / 10 / 20 / 30), 4 slots each (4 -> 16 total)
--   * Exclusive unit lock: units assigned to Mine cannot be deployed in ActiveSquad / Tower
--   * Formula: MiningPower = BaseRarity * StarMult(1*..5*) * WorldBonus(+50%) * MineLevelMult
--   * Produces TowerCoin + Ores (Copper/Iron/Mythril/Celestial) + ExpEssence
--   * Upgrades: MineLevel (yield mult) & StorageLevel (8h -> 16h cap)
--   * MineBoostPotion: 2x mining speed for 30 minutes
--   * Visualizes assigned units mining inside the 3D MiningZone folder

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Types = require(ReplicatedStorage.Shared.Types)
local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatCalculator = require(ReplicatedStorage.Shared.StatCalculator)

local MineService = {}

local registry: Types.ServiceRegistry? = nil
local started = false

local function getMaxStorageCapSeconds(storageLevel: number): number
	local upgrades = GameConfig.IdleMine.StorageLevelUpgrades
	local clamped = math.clamp(math.floor(storageLevel or 1), 1, #upgrades)
	local cfg = upgrades[clamped]
	return (if cfg then cfg.CapHours else 8) * 3600
end

local function getUnlockedZoneCount(profile: Types.PlayerProfileData): number
	local cleared = if profile.TowerProgress then (profile.TowerProgress.HighestClearedFloor or 0) else 0
	local count = 1
	for idx, z in ipairs(GameConfig.IdleMine.Zones) do
		if cleared >= z.RequiredClearedFloor then
			count = math.max(count, idx)
		end
	end
	return count
end

local function isUnitInActiveSquad(profile: Types.PlayerProfileData, unitGUID: string): boolean
	for _, guid in ipairs(profile.ActiveSquad) do
		if guid == unitGUID then
			return true
		end
	end
	return false
end

local function computePendingRewards(profile: Types.PlayerProfileData, nowUnix: number)
	local mineState = profile.MineState
	if not mineState then
		return {
			ElapsedSeconds = 0,
			CapSeconds = 8 * 3600,
			FillRatio = 0,
			TowerCoin = 0,
			ExpEssence = 0,
			Ores = {} :: { [string]: number },
			TotalPower = 0,
			BoostRemainingSec = 0,
		}
	end

	local capSec = getMaxStorageCapSeconds(mineState.StorageLevel)
	local lastCollect = if mineState.LastCollectUnix > 0 then mineState.LastCollectUnix else nowUnix
	local rawElapsed = math.max(0, nowUnix - lastCollect)
	local effectiveSec = math.min(rawElapsed, capSec)
	local hours = effectiveSec / 3600

	local boostRemain = math.max(0, (mineState.MineBoostExpiresUnix or 0) - nowUnix)
	local boostMult = if boostRemain > 0 then 2.0 else 1.0

	local totalCoin = 0
	local totalExp = 0
	local totalPower = 0
	local ores: { [string]: number } = {}

	for zoneIdx, guidList in pairs(mineState.AssignedUnits) do
		local zoneCfg = GameConfig.IdleMine.Zones[zoneIdx]
		if zoneCfg and type(guidList) == "table" then
			local zonePower = 0
			for _, guid in ipairs(guidList) do
				local unit = profile.Units[guid]
				if unit then
					zonePower += StatCalculator.CalculateUnitMiningPower(unit, zoneIdx, mineState.MineLevel)
				end
			end
			totalPower += zonePower
			if zonePower > 0 and hours > 0 then
				totalCoin += zonePower * zoneCfg.BaseTowerCoinPerPowerHr * hours * boostMult
				totalExp += zonePower * zoneCfg.BaseExpPerPowerHr * hours * boostMult
				local oreAmt = zonePower * zoneCfg.BaseOrePerPowerHr * hours * boostMult
				ores[zoneCfg.PrimaryOreId] = (ores[zoneCfg.PrimaryOreId] or 0) + oreAmt
			end
		end
	end

	local roundedOres: { [string]: number } = {}
	for oreId, amt in pairs(ores) do
		local floored = math.floor(amt)
		if floored > 0 then
			roundedOres[oreId] = floored
		end
	end

	return {
		ElapsedSeconds = effectiveSec,
		CapSeconds = capSec,
		FillRatio = if capSec > 0 then math.clamp(effectiveSec / capSec, 0, 1) else 0,
		TowerCoin = math.floor(totalCoin),
		ExpEssence = math.floor(totalExp),
		Ores = roundedOres,
		TotalPower = math.floor(totalPower + 0.5),
		BoostRemainingSec = boostRemain,
	}
end

-- Visualize player's assigned units inside 3D MiningZone so players can visit and watch them mine
local function rebuild3DMinersForPlayer(player: Player, profile: Types.PlayerProfileData)
	local folder = Workspace:FindFirstChild("IdleMineVisuals") :: Folder?
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "IdleMineVisuals"
		f.Parent = Workspace
		folder = f
	end
	local playerFolderName = "Miners_" .. tostring(player.UserId)
	local existing = (folder :: Folder):FindFirstChild(playerFolderName)
	if existing then
		existing:Destroy()
	end

	local mineState = profile.MineState
	if not mineState then
		return
	end

	local pFolder = Instance.new("Folder")
	pFolder.Name = playerFolderName
	pFolder.Parent = folder

	local templatesFolder = ReplicatedStorage:FindFirstChild("UnitModels")

	for zoneIdx, guidList in pairs(mineState.AssignedUnits) do
		local zoneCfg = GameConfig.IdleMine.Zones[zoneIdx]
		if zoneCfg and type(guidList) == "table" then
			for slotIdx, guid in ipairs(guidList) do
				local unit = profile.Units[guid]
				if unit then
					local angle = ((slotIdx - 1) / math.max(1, zoneCfg.MaxSlotsInZone)) * math.pi * 2
					local offset = Vector3.new(math.cos(angle) * 10, 0, math.sin(angle) * 10)
					local spawnPos = zoneCfg.Center + offset

					local template = if templatesFolder then templatesFolder:FindFirstChild(unit.UnitId) else nil
					local clone: Model
					if template and template:IsA("Model") then
						clone = template:Clone()
					else
						local fallback = Instance.new("Model")
						fallback.Name = unit.UnitId
						local part = Instance.new("Part")
						part.Name = "HumanoidRootPart"
						part.Size = Vector3.new(2.5, 4.5, 2.5)
						part.Anchored = true
						part.CanCollide = false
						local def = GameConfig.Units[unit.UnitId]
						part.Color = if def then def.PrimaryColor else Color3.fromRGB(120, 180, 255)
						part.Parent = fallback
						fallback.PrimaryPart = part
						clone = fallback
					end

					clone.Name = guid
					for _, desc in ipairs(clone:GetDescendants()) do
						if desc:IsA("BasePart") then
							desc.Anchored = true
							desc.CanCollide = false
						end
					end
					clone:PivotTo(CFrame.lookAt(spawnPos, zoneCfg.Center))

					-- Floating label showing Stars & Mining status
					local primary = clone.PrimaryPart or clone:FindFirstChild("HumanoidRootPart")
					if primary and primary:IsA("BasePart") then
						local bb = Instance.new("BillboardGui")
						bb.Size = UDim2.fromOffset(140, 36)
						bb.StudsOffset = Vector3.new(0, 4.2, 0)
						bb.AlwaysOnTop = true
						bb.Parent = primary

						local lbl = Instance.new("TextLabel")
						lbl.Size = UDim2.fromScale(1, 1)
						lbl.BackgroundTransparency = 1
						lbl.Font = Enum.Font.GothamBold
						lbl.TextScaled = true
						lbl.TextColor3 = Color3.fromRGB(255, 232, 128)
						lbl.TextStrokeTransparency = 0.25
						local def = GameConfig.Units[unit.UnitId]
						local unitName = if def then def.Name else unit.UnitId
						lbl.Text = string.format("%s (%d★) Mining", unitName, unit.Stars or 1)
						lbl.Parent = bb
					end

					clone.Parent = pFolder
				end
			end
		end
	end
end

local function buildMineSnapshot(profile: Types.PlayerProfileData)
	local nowUnix = os.time()
	local pending = computePendingRewards(profile, nowUnix)
	local mineState = profile.MineState
	return {
		UnlockedZones = getUnlockedZoneCount(profile),
		MineLevel = if mineState then mineState.MineLevel else 1,
		StorageLevel = if mineState then mineState.StorageLevel else 1,
		AssignedUnits = if mineState then mineState.AssignedUnits else {},
		Pending = pending,
	}
end

local function syncMineToClient(player: Player, profile: Types.PlayerProfileData)
	if player.Parent ~= Players then
		return
	end
	Remotes.GetEvent(Remotes.EventNames.MineIdleSync):FireClient(player, buildMineSnapshot(profile))
end

local function handleMineIdleAction(player: Player, payload: any)
	local services = registry
	if not services then
		return { Success = false, Message = "MineService not initialized." }
	end
	if not Remotes.CheckRateLimit(player, "MineIdleAction", 12, 1.0) then
		return { Success = false, Message = "Slow down!" }
	end
	if not Remotes.Validators.IsTable(payload) or not Remotes.Validators.IsNonEmptyString(payload.Action, 32) then
		return { Success = false, Message = "Invalid MineIdleAction payload." }
	end

	local action = payload.Action :: string
	local nowUnix = os.time()

	if action == "GetStatus" then
		local profile = services.ProfileManager.GetProfileData(player)
		if not profile then
			return { Success = false, Message = "Profile not loaded." }
		end
		return { Success = true, Message = "OK", Data = buildMineSnapshot(profile) }
	end

	if action == "AssignUnit" then
		local zoneIndex = math.floor(tonumber(payload.ZoneIndex) or 0)
		local unitGUID = payload.UnitGUID
		if not Remotes.Validators.IsNonEmptyString(unitGUID, 128) or not GameConfig.IdleMine.Zones[zoneIndex] then
			return { Success = false, Message = "Invalid ZoneIndex or UnitGUID." }
		end
		local guidStr = unitGUID :: string
		local failMsg = "Failed to assign unit."
		local ok = services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
			local unlocked = getUnlockedZoneCount(data)
			if zoneIndex > unlocked then
				failMsg = string.format("Unlock Zone %d by clearing Tower Floor %d!", zoneIndex, GameConfig.IdleMine.Zones[zoneIndex].RequiredClearedFloor)
				return false
			end
			local unit = data.Units[guidStr]
			if not unit then
				failMsg = "Unit not found."
				return false
			end
			if isUnitInActiveSquad(data, guidStr) then
				failMsg = "Remove this unit from your Active Squad before sending it to the Mine."
				return false
			end
			if unit.AssignedMineZone ~= nil then
				failMsg = "Unit is already assigned to a Mine zone."
				return false
			end
			local mineState = data.MineState
			if not mineState then
				failMsg = "MineState missing."
				return false
			end
			local zoneList = mineState.AssignedUnits[zoneIndex]
			if not zoneList then
				zoneList = {}
				mineState.AssignedUnits[zoneIndex] = zoneList
			end
			local maxSlots = GameConfig.IdleMine.Zones[zoneIndex].MaxSlotsInZone
			if #zoneList >= maxSlots then
				failMsg = string.format("Zone %d is full (%d/%d slots).", zoneIndex, #zoneList, maxSlots)
				return false
			end
			-- If this is the first miner being placed, reset timestamp cleanly
			local totalAssigned = 0
			for _, list in pairs(mineState.AssignedUnits) do
				totalAssigned += #list
			end
			if totalAssigned == 0 then
				mineState.LastCollectUnix = nowUnix
			end
			table.insert(zoneList, guidStr)
			unit.AssignedMineZone = zoneIndex
			return true
		end, nil)
		if not ok then
			return { Success = false, Message = failMsg }
		end
		local updated = services.ProfileManager.GetProfileData(player)
		if updated then
			rebuild3DMinersForPlayer(player, updated)
			syncMineToClient(player, updated)
		end
		return { Success = true, Message = "Unit assigned to Mine!" }
	end

	if action == "UnassignUnit" then
		local unitGUID = payload.UnitGUID
		if not Remotes.Validators.IsNonEmptyString(unitGUID, 128) then
			return { Success = false, Message = "Invalid UnitGUID." }
		end
		local guidStr = unitGUID :: string
		local failMsg = "Unit is not in the Mine."
		local ok = services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
			local unit = data.Units[guidStr]
			local mineState = data.MineState
			if not unit or not mineState or unit.AssignedMineZone == nil then
				return false
			end
			local zIdx = unit.AssignedMineZone
			local list = mineState.AssignedUnits[zIdx]
			if list then
				for i = #list, 1, -1 do
					if list[i] == guidStr then
						table.remove(list, i)
					end
				end
			end
			unit.AssignedMineZone = nil
			return true
		end, nil)
		if not ok then
			return { Success = false, Message = failMsg }
		end
		local updated = services.ProfileManager.GetProfileData(player)
		if updated then
			rebuild3DMinersForPlayer(player, updated)
			syncMineToClient(player, updated)
		end
		return { Success = true, Message = "Unit recalled from Mine!" }
	end

	if action == "Collect" then
		local collectedSummary: any = nil
		local failMsg = "Nothing to collect yet."
		local ok = services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
			local mineState = data.MineState
			if not mineState then
				return false
			end
			local pending = computePendingRewards(data, nowUnix)
			local hasOre = false
			for _, amt in pairs(pending.Ores) do
				if amt > 0 then
					hasOre = true
					break
				end
			end
			if pending.TowerCoin <= 0 and pending.ExpEssence <= 0 and not hasOre then
				failMsg = "Mine storage has no resources ready yet."
				return false
			end
			data.Currencies.TowerCoin = (data.Currencies.TowerCoin or data.Currencies.Gold or 0) + pending.TowerCoin
			data.Currencies.Gold = data.Currencies.TowerCoin
			data.Currencies.ExpEssence = (data.Currencies.ExpEssence or 0) + pending.ExpEssence
			for oreId, amt in pairs(pending.Ores) do
				data.Materials[oreId] = (data.Materials[oreId] or 0) + amt
			end
			mineState.LastCollectUnix = nowUnix
			collectedSummary = pending
			return true
		end, nil)
		if not ok then
			return { Success = false, Message = failMsg }
		end
		local updated = services.ProfileManager.GetProfileData(player)
		if updated then
			syncMineToClient(player, updated)
		end
		return {
			Success = true,
			Message = string.format("Collected +%d TowerCoin & +%d EXP Essence!", collectedSummary.TowerCoin, collectedSummary.ExpEssence),
			Data = collectedSummary,
		}
	end

	if action == "UpgradeMine" or action == "UpgradeStorage" then
		local isMine = (action == "UpgradeMine")
		local failMsg = "Cannot upgrade."
		local newLv = 1
		local ok = services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
			local mineState = data.MineState
			if not mineState then
				return false
			end
			local tableCfg = if isMine then GameConfig.IdleMine.MineLevelUpgrades else GameConfig.IdleMine.StorageLevelUpgrades
			local curLv = if isMine then mineState.MineLevel else mineState.StorageLevel
			if curLv >= #tableCfg then
				failMsg = "Already at maximum level!"
				return false
			end
			local nextCfg = tableCfg[curLv + 1]
			local coin = data.Currencies.TowerCoin or data.Currencies.Gold or 0
			if coin < nextCfg.TowerCoinCost then
				failMsg = string.format("Requires %d TowerCoin.", nextCfg.TowerCoinCost)
				return false
			end
			if nextCfg.OreCount > 0 and (data.Materials[nextCfg.OreId] or 0) < nextCfg.OreCount then
				failMsg = string.format("Requires %dx %s.", nextCfg.OreCount, nextCfg.OreId)
				return false
			end
			data.Currencies.TowerCoin = coin - nextCfg.TowerCoinCost
			data.Currencies.Gold = data.Currencies.TowerCoin
			if nextCfg.OreCount > 0 then
				data.Materials[nextCfg.OreId] = (data.Materials[nextCfg.OreId] or 0) - nextCfg.OreCount
			end
			if isMine then
				mineState.MineLevel = curLv + 1
				newLv = mineState.MineLevel
			else
				mineState.StorageLevel = curLv + 1
				newLv = mineState.StorageLevel
			end
			return true
		end, nil)
		if not ok then
			return { Success = false, Message = failMsg }
		end
		local updated = services.ProfileManager.GetProfileData(player)
		if updated then
			syncMineToClient(player, updated)
		end
		return {
			Success = true,
			Message = string.format("%s upgraded to Level %d!", if isMine then "Mine" else "Storage", newLv),
		}
	end

	if action == "UseMineBoost" then
		local failMsg = "You need 1 MineBoostPotion."
		local ok = services.ProfileManager.MutateProfile(player, function(data: Types.PlayerProfileData): boolean
			local owned = data.Materials["MineBoostPotion"] or 0
			if owned < 1 or not data.MineState then
				return false
			end
			data.Materials["MineBoostPotion"] = owned - 1
			local baseStart = math.max(nowUnix, data.MineState.MineBoostExpiresUnix or 0)
			data.MineState.MineBoostExpiresUnix = baseStart + 1800 -- +30 minutes
			return true
		end, nil)
		if not ok then
			return { Success = false, Message = failMsg }
		end
		local updated = services.ProfileManager.GetProfileData(player)
		if updated then
			syncMineToClient(player, updated)
		end
		return { Success = true, Message = "Mine Boost active (2x speed for 30 minutes)!" }
	end

	return { Success = false, Message = "Unsupported MineIdleAction." }
end

function MineService.Init(serviceRegistry: Types.ServiceRegistry)
	registry = serviceRegistry
end

function MineService.Start()
	if started then
		return
	end
	started = true

	Remotes.GetFunction(Remotes.FunctionNames.MineIdleAction).OnServerInvoke = handleMineIdleAction

	-- Keep legacy remote stubs safe so old prompts never error
	Remotes.GetFunction(Remotes.FunctionNames.MineOreNode).OnServerInvoke = function()
		return { Success = false, Message = "Assign units in the Idle Mine menu to mine automatically!" }
	end
	Remotes.GetFunction(Remotes.FunctionNames.UnlockMineZone).OnServerInvoke = function()
		return { Success = false, Message = "Clear Tower Boss floors (10, 20, 30) to unlock new Mine zones!" }
	end
	Remotes.GetFunction(Remotes.FunctionNames.UpgradePickaxe).OnServerInvoke = function()
		return { Success = false, Message = "Upgrade Mine Level & Storage Level in the Idle Mine menu!" }
	end

	Players.PlayerAdded:Connect(function(player: Player)
		task.delay(2.5, function()
			local svc = registry
			if not svc or player.Parent ~= Players then
				return
			end
			local profile = svc.ProfileManager.GetProfileData(player)
			if profile then
				rebuild3DMinersForPlayer(player, profile)
				syncMineToClient(player, profile)
			end
		end)
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		local folder = Workspace:FindFirstChild("IdleMineVisuals")
		if folder then
			local existing = folder:FindFirstChild("Miners_" .. tostring(player.UserId))
			if existing then
				existing:Destroy()
			end
		end
	end)
end

return MineService
