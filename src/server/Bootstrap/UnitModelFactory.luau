--!strict

local InsertService = game:GetService("InsertService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage.Shared.GameConfig)

export type CatalogUnitPreset = {
	Name: string,
	UnitId: string?,
	SkinRGB: { number },
	AssetIds: { number },
}

type PreparedPresetAssets = {
	Description: HumanoidDescription,
	Accessories: { Accessory },
	FallbackShirt: Shirt?,
	FallbackPants: Pants?,
	FallbackTShirt: ShirtGraphic?,
	FallbackFace: Decal?,
}

local UnitModelFactory = {}

local MAX_BUILD_WORKERS = 4

local CHARACTER_CATALOG_DATA: { CatalogUnitPreset } = {
	{ Name = "Son Goku", UnitId = "DB_Goku", SkinRGB = { 255, 204, 153 }, AssetIds = { 131362493245084, 132901309709437, 94461657872694 } },
	{ Name = "Vegeta", UnitId = "DB_Vegeta", SkinRGB = { 255, 204, 153 }, AssetIds = { 108176791692422, 73230193471729, 107235436522609 } },
	{ Name = "Son Gohan", UnitId = "DB_Gohan", SkinRGB = { 255, 204, 153 }, AssetIds = { 131362493245084, 102232748534434, 91598505119339 } },
	{ Name = "Trunks", UnitId = "DB_Trunks", SkinRGB = { 255, 204, 153 }, AssetIds = { 126220863912942, 128552236223067, 129946225691611 } },
	{ Name = "Piccolo", UnitId = "DB_Piccolo", SkinRGB = { 102, 187, 106 }, AssetIds = { 127092871579933, 135634490479169, 213628503382372, 121942042996443 } },
	{ Name = "Krillin", UnitId = "DB_Krillin", SkinRGB = { 255, 204, 153 }, AssetIds = { 16704291356, 15472884607, 91150074551788 } },
	{ Name = "Tien Shinhan", UnitId = "DB_Tien", SkinRGB = { 255, 204, 153 }, AssetIds = { 16590184179, 16590190398, 108699213357749 } },
	{ Name = "Master Roshi", UnitId = nil, SkinRGB = { 245, 195, 145 }, AssetIds = { 6997100471, 14216967417, 75884664222506, 114468664451448 } },
	{ Name = "Broly", UnitId = "DB_Broly", SkinRGB = { 255, 204, 153 }, AssetIds = { 119284361688111, 16191062721, 14865845244 } },
	{ Name = "Monkey D. Luffy", UnitId = "OP_Luffy", SkinRGB = { 255, 204, 153 }, AssetIds = { 103122348273293, 104262918579849 } },
	{ Name = "Roronoa Zoro", UnitId = "OP_Zoro", SkinRGB = { 245, 195, 145 }, AssetIds = { 18561646965, 71662185816542, 86679763362151 } },
	{ Name = "Vinsmoke Sanji", UnitId = "OP_Sanji", SkinRGB = { 255, 204, 153 }, AssetIds = { 119655471606101, 136922368797356 } },
	{ Name = "Nami", UnitId = "OP_Nami", SkinRGB = { 255, 214, 175 }, AssetIds = { 127061763584158, 109862948955908, 77350794502562, 18518477368 } },
	{ Name = "Usopp", UnitId = "OP_Usopp", SkinRGB = { 224, 172, 125 }, AssetIds = { 120387942418889, 103917820901756, 77870049670507, 138106302641337 } },
	{ Name = "Tony Tony Chopper", UnitId = "OP_Chopper", SkinRGB = { 185, 130, 85 }, AssetIds = { 78619547532018 } },
	{ Name = "Nico Robin", UnitId = nil, SkinRGB = { 255, 214, 175 }, AssetIds = { 86777475620295, 91356810170877, 18337971179, 100554321791710 } },
	{ Name = "Portgas D. Ace", UnitId = nil, SkinRGB = { 245, 195, 145 }, AssetIds = { 135302946703024, 72786991308365, 7491680066, 125431749434982, 11747630338 } },
	{ Name = "Shanks", UnitId = "OP_Shanks", SkinRGB = { 245, 195, 145 }, AssetIds = { 72065311144372, 128121119314134, 18204352896 } },
}

local DISABLED_HUMANOID_STATES: { Enum.HumanoidStateType } = {
	Enum.HumanoidStateType.FallingDown,
	Enum.HumanoidStateType.Ragdoll,
	Enum.HumanoidStateType.GettingUp,
	Enum.HumanoidStateType.Seated,
	Enum.HumanoidStateType.Swimming,
	Enum.HumanoidStateType.Climbing,
	Enum.HumanoidStateType.Dead,
}

local assetTypeCache: { [number]: number } = {}
local stagingWorldModel: WorldModel? = nil
local buildStarted = false

local function ensureUnitsAssetFolder(): Folder
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		local folder = Instance.new("Folder")
		folder.Name = "Assets"
		folder.Parent = ReplicatedStorage
		assets = folder
	end

	local realAssets = assets :: Instance
	local units = realAssets:FindFirstChild("Units")
	if not units then
		local folder = Instance.new("Folder")
		folder.Name = "Units"
		folder.Parent = realAssets
		units = folder
	end

	return units :: Folder
end

local function ensureStagingWorldModel(): WorldModel
	if stagingWorldModel and stagingWorldModel.Parent then
		return stagingWorldModel
	end
	local existing = ServerStorage:FindFirstChild("_UnitRigStagingWorldModel")
	if existing and existing:IsA("WorldModel") then
		stagingWorldModel = existing
		return existing
	end
	local wm = Instance.new("WorldModel")
	wm.Name = "_UnitRigStagingWorldModel"
	wm.Parent = ServerStorage
	stagingWorldModel = wm
	return wm
end

local function fetchAssetTypeId(assetId: number): number?
	local cached = assetTypeCache[assetId]
	if cached then
		return cached
	end

	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfo(assetId, Enum.InfoType.Asset)
	end)
	if ok and type(info) == "table" and type(info.AssetTypeId) == "number" then
		assetTypeCache[assetId] = info.AssetTypeId
		return info.AssetTypeId
	end

	return nil
end

local function loadCatalogContainer(assetId: number): Instance?
	for attempt = 1, 2 do
		local ok, loaded = pcall(function()
			return InsertService:LoadAsset(assetId)
		end)
		if ok and typeof(loaded) == "Instance" then
			return loaded
		end
		if attempt == 1 then
			task.wait(0.2)
		end
	end
	return nil
end

local function preparePresetAssets(preset: CatalogUnitPreset): PreparedPresetAssets
	local desc = Instance.new("HumanoidDescription")

	-- Force Blocky R15 proportions (0 = classic default blocky body parts)
	desc.Head = 0
	desc.Torso = 0
	desc.LeftArm = 0
	desc.RightArm = 0
	desc.LeftLeg = 0
	desc.RightLeg = 0

	local r = preset.SkinRGB[1] or 255
	local g = preset.SkinRGB[2] or 204
	local b = preset.SkinRGB[3] or 153
	local skinColor = Color3.fromRGB(r, g, b)
	desc.HeadColor = skinColor
	desc.TorsoColor = skinColor
	desc.LeftArmColor = skinColor
	desc.RightArmColor = skinColor
	desc.LeftLegColor = skinColor
	desc.RightLegColor = skinColor

	local accessories: { Accessory } = {}
	local fallbackShirt: Shirt? = nil
	local fallbackPants: Pants? = nil
	local fallbackTShirt: ShirtGraphic? = nil
	local fallbackFace: Decal? = nil

	for _, assetId in ipairs(preset.AssetIds) do
		local container = loadCatalogContainer(assetId)
		if container then
			local foundAnyAccessory = false
			for _, inst in ipairs(container:GetDescendants()) do
				if inst:IsA("Accessory") and inst:FindFirstAncestorWhichIsA("Accessory") == nil then
					table.insert(accessories, inst:Clone())
					foundAnyAccessory = true
				end
			end

			if not foundAnyAccessory then
				local shirt = container:FindFirstChildWhichIsA("Shirt", true)
				local pants = container:FindFirstChildWhichIsA("Pants", true)
				local tshirt = container:FindFirstChildWhichIsA("ShirtGraphic", true)
				local decal = container:FindFirstChildWhichIsA("Decal", true)
				local headMesh = container:FindFirstChildWhichIsA("SpecialMesh", true)

				if shirt then
					desc.Shirt = assetId
					if fallbackShirt then
						fallbackShirt:Destroy()
					end
					fallbackShirt = shirt:Clone()
				elseif pants then
					desc.Pants = assetId
					if fallbackPants then
						fallbackPants:Destroy()
					end
					fallbackPants = pants:Clone()
				elseif tshirt then
					desc.GraphicTShirt = assetId
					if fallbackTShirt then
						fallbackTShirt:Destroy()
					end
					fallbackTShirt = tshirt:Clone()
				elseif decal then
					desc.Face = assetId
					if fallbackFace then
						fallbackFace:Destroy()
					end
					fallbackFace = decal:Clone()
				elseif headMesh then
					desc.Head = assetId
				end
			end

			container:Destroy()
		else
			-- Fallback to MarketplaceService type check if LoadAsset returned nil
			local assetTypeId = fetchAssetTypeId(assetId)
			local idStr = tostring(assetId)
			if assetTypeId == 11 then
				desc.Shirt = assetId
			elseif assetTypeId == 12 then
				desc.Pants = assetId
			elseif assetTypeId == 18 then
				desc.Face = assetId
			elseif assetTypeId == 2 then
				desc.GraphicTShirt = assetId
			elseif assetTypeId == 17 then
				desc.Head = assetId
			elseif assetTypeId == 41 then
				desc.HairAccessory = if desc.HairAccessory == "" then idStr else desc.HairAccessory .. "," .. idStr
			elseif assetTypeId == 8 then
				desc.HatAccessory = if desc.HatAccessory == "" then idStr else desc.HatAccessory .. "," .. idStr
			elseif assetTypeId == 42 then
				desc.FaceAccessory = if desc.FaceAccessory == "" then idStr else desc.FaceAccessory .. "," .. idStr
			elseif assetTypeId == 43 then
				desc.NeckAccessory = if desc.NeckAccessory == "" then idStr else desc.NeckAccessory .. "," .. idStr
			elseif assetTypeId == 44 then
				desc.ShouldersAccessory = if desc.ShouldersAccessory == "" then idStr else desc.ShouldersAccessory .. "," .. idStr
			elseif assetTypeId == 45 then
				desc.FrontAccessory = if desc.FrontAccessory == "" then idStr else desc.FrontAccessory .. "," .. idStr
			elseif assetTypeId == 46 then
				desc.BackAccessory = if desc.BackAccessory == "" then idStr else desc.BackAccessory .. "," .. idStr
			elseif assetTypeId == 47 then
				desc.WaistAccessory = if desc.WaistAccessory == "" then idStr else desc.WaistAccessory .. "," .. idStr
			end
		end
	end

	return {
		Description = desc,
		Accessories = accessories,
		FallbackShirt = fallbackShirt,
		FallbackPants = fallbackPants,
		FallbackTShirt = fallbackTShirt,
		FallbackFace = fallbackFace,
	}
end

local function findMatchingRigAttachment(model: Model, targetAccessory: Accessory, attachmentName: string): (BasePart?, Attachment?)
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("Attachment") and desc.Name == attachmentName and not desc:IsDescendantOf(targetAccessory) then
			local parentPart = desc.Parent
			if parentPart and parentPart:IsA("BasePart") then
				return parentPart, desc
			end
		end
	end
	return nil, nil
end

local function hasValidRigJoint(model: Model, handle: BasePart, accessory: Accessory): boolean
	for _, child in ipairs(handle:GetChildren()) do
		if child:IsA("Weld") or child:IsA("Motor6D") then
			local p0 = child.Part0
			local p1 = child.Part1
			if p0 and p1 then
				if (p0 == handle and p1:IsDescendantOf(model) and not p1:IsDescendantOf(accessory))
					or (p1 == handle and p0:IsDescendantOf(model) and not p0:IsDescendantOf(accessory))
				then
					return true
				end
			end
		elseif child:IsA("WeldConstraint") then
			local p0 = child.Part0
			local p1 = child.Part1
			if p0 and p1 then
				if (p0 == handle and p1:IsDescendantOf(model) and not p1:IsDescendantOf(accessory))
					or (p1 == handle and p0:IsDescendantOf(model) and not p0:IsDescendantOf(accessory))
				then
					return true
				end
			end
		end
	end
	return false
end

local function ensureAccessoryWelded(model: Model, accessory: Accessory)
	local handleInst = accessory:FindFirstChild("Handle")
	if not handleInst or not handleInst:IsA("BasePart") then
		return
	end
	local handle = handleInst :: BasePart

	-- If Humanoid:AddAccessory already created a live weld, make sure Handle CFrame is aligned too
	local existingWeld = handle:FindFirstChild("AccessoryWeld")
	if existingWeld and existingWeld:IsA("Weld") and existingWeld.Part0 and existingWeld.Part1 then
		local p0 = existingWeld.Part0
		local p1 = existingWeld.Part1
		if p0 == handle and p1:IsDescendantOf(model) then
			handle.CFrame = p1.CFrame * existingWeld.C1 * existingWeld.C0:Inverse()
			return
		elseif p1 == handle and p0:IsDescendantOf(model) then
			handle.CFrame = p0.CFrame * existingWeld.C0 * existingWeld.C1:Inverse()
			return
		end
	end

	if hasValidRigJoint(model, handle, accessory) then
		return
	end

	local accAtt = handle:FindFirstChildOfClass("Attachment")
	if accAtt then
		local bodyPart, bodyAtt = findMatchingRigAttachment(model, accessory, accAtt.Name)
		if bodyPart and bodyAtt then
			handle.CFrame = bodyPart.CFrame * bodyAtt.CFrame * accAtt.CFrame:Inverse()
			local weld = Instance.new("Weld")
			weld.Name = "AccessoryWeld"
			weld.Part0 = handle
			weld.Part1 = bodyPart
			weld.C0 = accAtt.CFrame
			weld.C1 = bodyAtt.CFrame
			weld.Parent = handle
			return
		end
	end

	-- Fallback for WrapLayer 3D Bodysuits or custom accessories without standard named Attachment
	local fallbackTarget = model:FindFirstChild("UpperTorso")
		or model:FindFirstChild("Head")
		or model:FindFirstChild("HumanoidRootPart")
	if fallbackTarget and fallbackTarget:IsA("BasePart") then
		handle.CFrame = fallbackTarget.CFrame
		local weld = Instance.new("Weld")
		weld.Name = "AccessoryWeld"
		weld.Part0 = handle
		weld.Part1 = fallbackTarget
		weld.C0 = CFrame.identity
		weld.C1 = CFrame.identity
		weld.Parent = handle
	end
end

local function cleanupPreparedFallbacks(prepared: PreparedPresetAssets)
	if prepared.FallbackShirt then
		prepared.FallbackShirt:Destroy()
		prepared.FallbackShirt = nil
	end
	if prepared.FallbackPants then
		prepared.FallbackPants:Destroy()
		prepared.FallbackPants = nil
	end
	if prepared.FallbackTShirt then
		prepared.FallbackTShirt:Destroy()
		prepared.FallbackTShirt = nil
	end
	if prepared.FallbackFace then
		prepared.FallbackFace:Destroy()
		prepared.FallbackFace = nil
	end
end

local function applyFallback2DClothingIfMissing(model: Model, prepared: PreparedPresetAssets)
	if prepared.FallbackShirt then
		if model:FindFirstChildOfClass("Shirt") == nil then
			prepared.FallbackShirt.Parent = model
			prepared.FallbackShirt = nil
		end
	end
	if prepared.FallbackPants then
		if model:FindFirstChildOfClass("Pants") == nil then
			prepared.FallbackPants.Parent = model
			prepared.FallbackPants = nil
		end
	end
	if prepared.FallbackTShirt then
		if model:FindFirstChildOfClass("ShirtGraphic") == nil then
			prepared.FallbackTShirt.Parent = model
			prepared.FallbackTShirt = nil
		end
	end
	if prepared.FallbackFace then
		local head = model:FindFirstChild("Head")
		if head and head:IsA("BasePart") and head:FindFirstChildOfClass("Decal") == nil then
			prepared.FallbackFace.Parent = head
			prepared.FallbackFace = nil
		end
	end
	cleanupPreparedFallbacks(prepared)
end

local function configureR15Physics(model: Model, modelKey: string, preset: CatalogUnitPreset)
	model.Name = modelKey

	local hrp = model:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		model.PrimaryPart = hrp
		hrp.Transparency = 1
	end

	local defaultAnimate = model:FindFirstChild("Animate")
	if defaultAnimate then
		defaultAnimate:Destroy()
	end

	local accessoryCount = 0
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("Accessory") then
			accessoryCount += 1
		elseif desc:IsA("BasePart") then
			desc.Anchored = false
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
			desc.Massless = true
		elseif desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("Sound") then
			desc:Destroy()
		end
	end

	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.AutoRotate = false
		hum.PlatformStand = true
		for _, stateType in ipairs(DISABLED_HUMANOID_STATES) do
			pcall(function()
				hum:SetStateEnabled(stateType, false)
			end)
		end
	end

	model:SetAttribute("IsCatalogR15", true)
	model:SetAttribute("IsArtistModel", true)
	model:SetAttribute("CatalogName", preset.Name)
	model:SetAttribute("UnitId", modelKey)
	model:SetAttribute("AccessoryCount", accessoryCount)
end

local function resolveModelKey(preset: CatalogUnitPreset): string
	if preset.UnitId and GameConfig.Units[preset.UnitId] then
		return preset.UnitId
	end
	for unitId, def in pairs(GameConfig.Units) do
		if def.Name == preset.Name then
			return unitId
		end
	end
	return preset.Name
end

local function buildPresetIntoFolder(preset: CatalogUnitPreset, targetFolder: Folder): Model?
	local modelKey = resolveModelKey(preset)
	local existing = targetFolder:FindFirstChild(modelKey)
	if existing and existing:IsA("Model") and (existing:GetAttribute("AccessoryCount") or 0) > 0 then
		return existing
	end

	local prepared = preparePresetAssets(preset)
	local ok, result = pcall(function()
		return Players:CreateHumanoidModelFromDescription(prepared.Description, Enum.HumanoidRigType.R15)
	end)
	prepared.Description:Destroy()

	if not ok or typeof(result) ~= "Instance" or not result:IsA("Model") then
		for _, acc in ipairs(prepared.Accessories) do
			acc:Destroy()
		end
		cleanupPreparedFallbacks(prepared)
		warn(string.format("[UnitModelFactory] Failed to build R15 model for %s (%s): %s", modelKey, preset.Name, tostring(result)))
		return nil
	end

	local model = result :: Model
	applyFallback2DClothingIfMissing(model, prepared)

	-- Stage inside WorldModel so Humanoid:AddAccessory resolves Attachments & WrapLayers cleanly
	model.Parent = ensureStagingWorldModel()
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	for _, accessory in ipairs(prepared.Accessories) do
		if humanoid then
			local addOk = pcall(function()
				humanoid:AddAccessory(accessory)
			end)
			if not addOk or accessory.Parent ~= model then
				accessory.Parent = model
			end
		else
			accessory.Parent = model
		end
		ensureAccessoryWelded(model, accessory)
	end

	configureR15Physics(model, modelKey, preset)

	if existing then
		existing:Destroy()
	end
	model.Parent = targetFolder
	return model
end

function UnitModelFactory.GetCatalogData(): { CatalogUnitPreset }
	local linked = GameConfig.UnitCatalogAppearances
	if linked and linked.Presets then
		return linked.Presets
	end
	return CHARACTER_CATALOG_DATA
end

function UnitModelFactory.BuildAll()
	if buildStarted then
		return
	end
	buildStarted = true

	local unitsFolder = ensureUnitsAssetFolder()
	local presets = UnitModelFactory.GetCatalogData()
	local nextIndex = 1
	local builtCount = 0
	local finishedWorkers = 0

	for _ = 1, MAX_BUILD_WORKERS do
		task.spawn(function()
			while true do
				local idx = nextIndex
				if idx > #presets then
					break
				end
				nextIndex += 1

				local preset = presets[idx]
				local built = buildPresetIntoFolder(preset, unitsFolder)
				if built then
					builtCount += 1
				end
			end
			finishedWorkers += 1
			if finishedWorkers == MAX_BUILD_WORKERS then
				print(string.format("[UnitModelFactory] Built %d/%d Catalog R15 Unit models into ReplicatedStorage.Assets.Units.", builtCount, #presets))
			end
		end)
	end
end

return UnitModelFactory
