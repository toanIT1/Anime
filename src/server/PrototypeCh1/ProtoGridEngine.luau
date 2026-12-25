--!strict
-- Season 1 — Floor 1 Official Tactical Engine
-- Real 2-Unit Squad, Articulated Motor6D Bandits/Mages/Boss, Dual-Purpose Cleanse/Offense Drops,
-- 3D Runic Pillar Ground Pickups ([E] + Walk), Strict 1-Unit-Per-Cell Lock & 5-Wave Pacing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local ProtoConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PrototypeCh1"):WaitForChild("ProtoConfig"))
local ProtoMapBuilder = require(script.Parent:WaitForChild("ProtoMapBuilder"))
local VillageArchKit = require(script.Parent:WaitForChild("VillageArchKit"))

local GameConfig: any = nil
pcall(function()
	local gc = ReplicatedStorage:FindFirstChild("Shared") and ReplicatedStorage.Shared:FindFirstChild("GameConfig")
	if gc and gc:IsA("ModuleScript") then GameConfig = require(gc) end
end)
local ProfileManager: any = nil
pcall(function()
	local pm = ServerScriptService:FindFirstChild("Server") and ServerScriptService.Server:FindFirstChild("Data") and ServerScriptService.Server.Data:FindFirstChild("ProfileManager")
	if pm and pm:IsA("ModuleScript") then ProfileManager = require(pm) end
end)

local ProtoGridEngine = {}
local FLOOR_TOP_Y = 0.02

export type EngineRemotes = {
	StateSync: RemoteEvent, VFXEvent: RemoteEvent, OfferPreBossBuffs: RemoteEvent, StartKeyQTE: RemoteEvent,
	UpdateEvolutionBar: RemoteEvent, ShowBanner: RemoteEvent, UpdateGold: RemoteEvent, SyncHotbar: RemoteEvent,
	UpdateComboCounter: RemoteEvent, ShowUltiCutIn: RemoteEvent, SyncTutorial: RemoteEvent, SyncUnitBag: RemoteEvent,
	OpenFloorSelector: RemoteEvent,
}
type DeployedAllySpec = {
	SlotKey: string, UnitId: string, Name: string, Rarity: "UR" | "SSR" | "SR" | "R", Role: "Attack" | "Support",
	Stars: number, Level: number, MaxHP: number, ATK: number, Range: number,
	AtkInterval: number, MoveSpeed: number, DefaultCol: number, DefaultRow: number, EnergyPerHit: number, MaxEnergy: number,
	UltName: string, UltMult: number, UltShape: string, SplashRadius: number?, PrimaryColor: Color3, AccentColor: Color3,
	IsImmortal: boolean, SkillTarget: string, SkillAoERadiusCells: number,
	SkillStunSec: number?, SkillHealPercent: number?, SkillSelfHealOnly: boolean?,
	SkillBleedPercent: number?, SkillBleedSec: number?, SkillBurnDps: number?, SkillBurnSec: number?,
}
type UnitRuntime = {
	Uid: string, DefId: string, UnitId: string, Team: "Ally" | "Enemy", Name: string, Rarity: "UR" | "SSR" | "SR" | "R", Stars: number, Level: number,
	Col: number, Row: number, ReservedCol: number?, ReservedRow: number?, WorldPos: Vector3, TargetPos: Vector3, FacingPos: Vector3,
	HP: number, MaxHP: number, Shield: number, ShieldUntil: number, ATK: number, AtkBonusUntil: number, Range: number,
	AtkInterval: number, MoveSpeed: number, AttackTimer: number, MoveTimer: number, LungeAlpha: number,
	StunnedUntil: number, BurnUntil: number, BurnDps: number, BurnTickAccum: number, FrozenUntil: number, VulnerableMult: number,
	StatusCastType: ("Freeze" | "Burn" | "Stun")?, StatusCastTimer: number, StatusCastInterval: number,
	Scale: number, RootYOffset: number, Energy: number, MaxEnergy: number, EnergyPerHit: number,
	UltName: string?, UltMult: number, UltShape: string?, SplashRadius: number?, IsBoss: boolean, BossState: string,
	PrimaryColor: Color3, AccentColor: Color3, Model: Model, HPFill: Frame?, EnergyFill: Frame?, LastAnimState: string,
	IsImmortal: boolean, LastImmortalPopupAt: number,
	SkillTarget: string, SkillAoERadiusCells: number,
	SkillStunSec: number?, SkillHealPercent: number?, SkillSelfHealOnly: boolean?,
	SkillBleedPercent: number?, SkillBleedSec: number?, SkillBurnDps: number?, SkillBurnSec: number?,
}
type GroundDropRuntime = {
	Id: string, DropId: string, WorldPos: Vector3, Model: Model, CorePart: BasePart, RingPivot: BasePart?,
	DespawnAt: number, SpinAngle: number,
}
type ShockwaveRuntime = { Origin: Vector3, Elapsed: number, Duration: number, MaxRadius: number, ResolvedPlayers: { [Player]: boolean } }
type BarricadeRuntime = {
	Id: string, Col: number, Row: number, HP: number, MaxHP: number,
	Model: Model, HPFill: Frame, HPLabel: TextLabel,
}

local mapHandles: ProtoMapBuilder.MapHandles
local remotes: EngineRemotes
local activePlayers: { [Player]: CFrame } = {}
local playerDodgeWindow: { [Player]: number } = {}
local phase: ProtoConfig.PhaseType = "Prep"
local currentFloor = 1
local currentRound = 1; local roundsCleared = 0; local autoMode = true; local autoAdvanceTimer = 0
local totalGold = 0; local runStartTime = 0
local deployedRoster: { DeployedAllySpec } = {}; local allyLayout: { [string]: { Col: number, Row: number } } = {}; local allyCarryoverHP: { [string]: number } = {}
local ownedBagByPlayer: { [Player]: { { Spec: DeployedAllySpec } } } = {}
local activeBuffs: { [string]: boolean } = {}; local selectedBuffOrder: { string } = {}; local offeredBuffIds: { string } = {}
local units: { UnitRuntime } = {}; local groundDrops: { GroundDropRuntime } = {}; local playerHotbar: { string } = {}
local barricades: { BarricadeRuntime } = {}; local barricadeByCell: { [string]: BarricadeRuntime } = {}; local carriedBarricadeHP: number? = nil
local shockwaves: { ShockwaveRuntime } = {}; local cellOccupancy: { [string]: string } = {}
local dropSpawnTimer = 6.0; local fullHotbarHintUntil = 0
local dodgeBuffUntil = 0; local orbAtkUntil = 0; local tetherCooldownUntil = 0; local flagCooldownUntil = 0
local focusedEnemyUid: string? = nil; local focusedEnemyUntil = 0; local stormSealTimer = 3.0
local bossSpecialToken = 0; local bossSpecialBusy = false; local bossNextSpecialType: "Shockwave" | "QTE" = "Shockwave"; local bossNextSpecialAt = 0; local bossFirstSlamTriggered = false
local activeQTE: { Id: string, Keys: { string }, Deadline: number, Duration: number, Context: string }? = nil
local comboHits = 0; local comboExpiresAt = 0; local uidCounter = 0; local syncAccum = 0
local tutorialEnabled = true; local tutorialStep = 1; local tutorialSubStep = ""
local floor2MiniTutActive = false; local floor2BarricadeTutDone = false
local floor3BurnTutActive = false; local floor3BurnTutDone = false
local clearedFloorsByPlayer: { [Player]: { [number]: boolean } } = {}
local burnedStructures: { [string]: boolean } = {}
local burnedCount = 0
local burnPhaseTimer = 0
local tutorialPaused = false; local waveCombatElapsed = 0; local tutorialCompletedSteps: { [number]: boolean } = {}
local TOTAL_TUTORIAL_STEPS = 9
local elementalTutQueue: { string } = { "FireBomb", "FrostBomb", "EnergyOrb" }
local elementalTutIndex = 0
local elementalTutStage: "None" | "Pickup" | "Use" = "None"
local elementalTutSlotIndex = 0
local elementalTutSpawnToken = 0

local applyDamage: (attacker: UnitRuntime?, target: UnitRuntime, rawDmg: number, isCrit: boolean, dmgKindOverride: string?) -> ()

local TUTORIAL_STEPS: { [number]: { Title: string, Body: string, Target: string } } = {
	[1] = { Title = "HƯỚNG DẪN 1/9", Body = "Bấm vào [TÚI TƯỚNG] ở góc dưới-phải để mở kho tướng!", Target = "BagButton" },
	[2] = { Title = "HƯỚNG DẪN 2/9", Body = "Bấm nút [BẤM ĐỂ ĐẶT] trên 1 Tướng để chọn mang ra trận!", Target = "BagFirstDeployBtn" },
	[3] = { Title = "HƯỚNG DẪN 3/9", Body = "Click vào 1 ô Xanh phát sáng trên bàn cờ để đặt Tướng xuống!", Target = "CyanGridTile" },
	[4] = { Title = "HƯỚNG DẪN 4/9", Body = "Đội hình đã sẵn sàng! Bấm [BẮT ĐẦU!] để vào Đợt 1!", Target = "StartButton" },
	[5] = { Title = "HƯỚNG DẪN 5/9", Body = "Địch đang tiến tới! Bấm nút [CỜ] rồi click vào 1 con Quái để cả đội dồn hỏa lực!", Target = "FlagButton" },
	[6] = { Title = "HƯỚNG DẪN 6/9", Body = "Giữ chuột trái kéo dây từ Tướng 1 sang Tướng 2 để dồn Energy xả Chiêu Cuối ngay!", Target = "DragTether" },
	[7] = { Title = "HƯỚNG DẪN 7/9", Body = "Buff LỬA đã rơi! Chạy theo mũi tên tới nhặt [E]!", Target = "WorldDrop:FireBomb" },
	[8] = { Title = "HƯỚNG DẪN 8/9", Body = "SK BOSS 1/2 — SÓNG ĐẬP ĐẤT: Bấm [SPACE] nhảy qua vòng đỏ! Né được: +25% Tốc Đánh | Thất bại: Bị hất văng!", Target = "BossSlamSpace" },
	[9] = { Title = "HƯỚNG DẪN 9/9", Body = "SK BOSS 2/2 — PHÁ CHIÊU QTE: Bấm đúng 3 phím [Q/E/R] trước khi hết giờ! Thắng: -950 HP + Choáng Boss | Thất bại: Cả đội mất 120 HP!", Target = "BossKeyQTE" },
}

local function nextUid(p: string): string uidCounter += 1; return p .. "_" .. tostring(uidCounter) end
local function getFloorDef(): ProtoConfig.FloorDef return ProtoConfig.Floors[currentFloor] or ProtoConfig.Floors[1] end
local function getFloorRounds(): { [number]: ProtoConfig.RoundDef } return getFloorDef().Rounds end
local function hasBuff(id: string): boolean return activeBuffs[id] == true end
local function cellKey(c: number, r: number): string return tostring(c) .. "_" .. tostring(r) end
local function cellDistance(c1: number, r1: number, c2: number, r2: number): number return math.max(math.abs(c1 - c2), math.abs(r1 - r2)) end
local function unitWorldFloorPos(col: number, row: number): Vector3 local w = ProtoConfig.CellToWorld(col, row); return Vector3.new(w.X, FLOOR_TOP_Y, w.Z) end

local function broadcastBanner(text: string, style: string) for p in pairs(activePlayers) do if p.Parent then remotes.ShowBanner:FireClient(p, text, style) end end end
local function broadcastVFX(ev: string, pl: { [string]: any }) for p in pairs(activePlayers) do if p.Parent then remotes.VFXEvent:FireClient(p, ev, pl) end end end
local function broadcastGold(delta: number) totalGold += delta; for p in pairs(activePlayers) do if p.Parent then remotes.UpdateGold:FireClient(p, totalGold, delta) end end end
local function syncHotbarToAll() local cp = table.clone(playerHotbar); for p in pairs(activePlayers) do if p.Parent then remotes.SyncHotbar:FireClient(p, cp) end end end

local function getClearedFloors(player: Player?): { [number]: boolean }
	local out: { [number]: boolean } = { [1] = false, [2] = false, [3] = false }
	if not player then return out end
	local cached = clearedFloorsByPlayer[player]
	if cached then
		for f, v in pairs(cached) do if v then out[f] = true end end
	end
	if ProfileManager and type(ProfileManager.GetProfile) == "function" then
		pcall(function()
			local prof = ProfileManager.GetProfile(player)
			local highest = if prof and type(prof.TowerProgress) == "table" then (tonumber(prof.TowerProgress.HighestClearedFloor) or 0) else 0
			for f = 1, math.min(3, math.floor(highest)) do out[f] = true end
		end)
	end
	return out
end

function ProtoGridEngine.GetFloorSelectorData(player: Player): { [string]: any }
	return {
		ClearedFloors = getClearedFloors(player),
		CurrentFloor = currentFloor,
	}
end

local function removeRaidTorch(player: Player)
	local char = player.Character
	if not char then return end
	local existing = char:FindFirstChild("ProtoRaidTorch")
	if existing then existing:Destroy() end
end

local function removeAllRaidTorches()
	for p in pairs(activePlayers) do
		if p.Parent then removeRaidTorch(p) end
	end
end

local function equipRaidTorch(player: Player)
	local char = player.Character
	if not char then return end
	removeRaidTorch(player)
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")
	if not (hand and hand:IsA("BasePart")) then return end

	local torch = Instance.new("Model"); torch.Name = "ProtoRaidTorch"; torch.Parent = char
	local handle = Instance.new("Part"); handle.Name = "TorchHandle"; handle.Size = Vector3.new(0.28, 2.2, 0.28)
	handle.Color = Color3.fromRGB(86, 54, 30); handle.Material = Enum.Material.Wood
	handle.Anchored = false; handle.CanCollide = false; handle.CanQuery = false; handle.CanTouch = false; handle.Massless = true
	handle.CFrame = hand.CFrame * CFrame.new(0, -0.35, -0.95) * CFrame.Angles(math.rad(-62), 0, 0)
	handle.Parent = torch
	local w1 = Instance.new("WeldConstraint"); w1.Part0 = hand; w1.Part1 = handle; w1.Parent = handle

	local head = Instance.new("Part"); head.Name = "TorchFlameHead"; head.Shape = Enum.PartType.Ball; head.Size = Vector3.new(0.75, 0.75, 0.75)
	head.Color = Color3.fromRGB(255, 146, 36); head.Material = Enum.Material.Neon
	head.Anchored = false; head.CanCollide = false; head.CanQuery = false; head.CanTouch = false; head.Massless = true
	head.CFrame = handle.CFrame * CFrame.new(0, 1.25, 0)
	head.Parent = torch
	local w2 = Instance.new("WeldConstraint"); w2.Part0 = handle; w2.Part1 = head; w2.Parent = head

	local fire = Instance.new("Fire"); fire.Size = 4.2; fire.Heat = 8; fire.Color = Color3.fromRGB(255, 162, 46); fire.SecondaryColor = Color3.fromRGB(232, 44, 18); fire.Parent = head
	local pl = Instance.new("PointLight"); pl.Color = Color3.fromRGB(255, 142, 46); pl.Brightness = 2.6; pl.Range = 20; pl.Shadows = false; pl.Parent = head
end

local function setBurnPromptsEnabled(enabled: boolean)
	if not mapHandles or not mapHandles.SupplyTents then return end
	for id, model in pairs(mapHandles.SupplyTents) do
		if model and model.Parent then
			local pr = model:FindFirstChild("BurnStructurePrompt", true)
			if pr and pr:IsA("ProximityPrompt") then
				pr.Enabled = enabled and (burnedStructures[id] ~= true)
			end
		end
	end
end

local function getUnburnedStructurePositions(): { { Id: string, Name: string, Position: Vector3 } }
	local out = {}
	for _, spec in ipairs(ProtoConfig.FLOOR3_BURN_STRUCTURES) do
		if burnedStructures[spec.Id] ~= true then
			table.insert(out, { Id = spec.Id, Name = spec.Name, Position = spec.Position })
		end
	end
	return out
end

local function bindBurnableStructurePrompts()
	if not mapHandles or not mapHandles.SupplyTents then return end
	for id, model in pairs(mapHandles.SupplyTents) do
		if model and model.Parent then
			local pr = model:FindFirstChild("BurnStructurePrompt", true)
			if pr and pr:IsA("ProximityPrompt") then
				pr.Enabled = false
				pr.Triggered:Connect(function(plr: Player)
					ProtoGridEngine.BurnStructure(plr, id)
				end)
			end
		end
	end
end

local function clearBarricades()
	for _, b in ipairs(barricades) do
		if b.Model then b.Model:Destroy() end
	end
	table.clear(barricades)
	table.clear(barricadeByCell)
	carriedBarricadeHP = nil
end

local function ensureBarricadeSmokeEmitter(model: Model)
	if model:FindFirstChild("BarricadeSmokeEmitter", true) then return end
	local host = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not host then return end
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "BarricadeSmokeEmitter"
	pe.Color = ColorSequence.new(Color3.fromRGB(62, 56, 52), Color3.fromRGB(28, 24, 24))
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.42),
		NumberSequenceKeypoint.new(0.65, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.85), NumberSequenceKeypoint.new(1, 2.8) })
	pe.Lifetime = NumberRange.new(1.1, 2.0)
	pe.Rate = 14
	pe.Speed = NumberRange.new(2.2, 4.4)
	pe.SpreadAngle = Vector2.new(22, 22)
	pe.Enabled = false
	pe.Parent = host
end

local function updateBarricadeVisuals(b: BarricadeRuntime)
	local ratio = math.clamp(b.HP / math.max(1, b.MaxHP), 0, 1)
	local isHealthy = ratio > 0.65
	local isWorn = (not isHealthy) and (ratio >= 0.30)
	local isCritical = ratio < 0.30
	if b.HPFill then
		b.HPFill.Size = UDim2.fromScale(ratio, 1)
		b.HPFill.BackgroundColor3 = if isHealthy then Color3.fromRGB(56, 212, 126) elseif isWorn then Color3.fromRGB(245, 178, 36) else Color3.fromRGB(239, 68, 68)
	end
	if b.HPLabel then
		b.HPLabel.Text = string.format("🛡 RÀO TANK • %d/%d", math.max(0, math.floor(b.HP)), b.MaxHP)
	end
	if b.Model then
		b.Model:SetAttribute("BarricadeCritical", isCritical)
		local timberCol = if isHealthy then Color3.fromRGB(132, 92, 54) elseif isWorn then Color3.fromRGB(76, 52, 32) else Color3.fromRGB(38, 28, 24)
		local crestCol = if isHealthy then Color3.fromRGB(72, 182, 255) elseif isWorn then Color3.fromRGB(168, 134, 64) else Color3.fromRGB(186, 44, 44)
		for _, d in ipairs(b.Model:GetDescendants()) do
			if d:IsA("BasePart") and d:GetAttribute("BarricadeTimber") == true then
				d.Color = timberCol
			elseif d:IsA("BasePart") and (d:GetAttribute("BarricadeCrest") == true or string.find(d.Name, "Crest") ~= nil) then
				d.Color = crestCol
			elseif (d:IsA("ParticleEmitter") or d:IsA("Smoke")) and d.Name == "BarricadeSmokeEmitter" then
				d.Enabled = not isHealthy
			end
		end
	end
end

local function damageBarricade(b: BarricadeRuntime, rawDmg: number, attacker: UnitRuntime?)
	if b.HP <= 0 then return end
	local dmg = math.max(1, math.floor(rawDmg + 0.5))
	b.HP = math.max(0, b.HP - dmg)
	updateBarricadeVisuals(b)
	local pos = unitWorldFloorPos(b.Col, b.Row)
	broadcastVFX("DamageNumber", { Position = pos + Vector3.new(0, 3.6, 0), Amount = dmg, Kind = "Damage" })
	if attacker and attacker.Team == "Enemy" and attacker.HP > 0 then
		local thornsDmg = math.max(12, math.floor(rawDmg * ProtoConfig.BARRICADE_THORNS_PCT))
		applyDamage(nil, attacker, thornsDmg, false, "Thorns")
	end
	if b.HP <= 0 then
		local now = os.clock()
		local bCol, bRow = b.Col, b.Row
		local k = cellKey(bCol, bRow)
		if barricadeByCell[k] == b then barricadeByCell[k] = nil end
		carriedBarricadeHP = nil
		if b.Model then b.Model:Destroy() end
		for i = #barricades, 1, -1 do
			if barricades[i] == b then table.remove(barricades, i); break end
		end
		for _, e in ipairs(units) do
			if e.Team == "Enemy" and e.HP > 0 and cellDistance(e.Col, e.Row, bCol, bRow) <= 1 then
				e.StunnedUntil = math.max(e.StunnedUntil, now + ProtoConfig.BARRICADE_SHATTER_STUN_SEC)
			end
		end
		broadcastVFX("BarricadeBreak", { Position = pos + Vector3.new(0, 1.5, 0) })
		broadcastBanner("🛡 RÀO TANK ĐÃ VỠ! Choáng địch xung quanh 1.2s (Dựng mới ở Đợt sau)!", "Warning")
	end
end

local function setUnitAnim(u: UnitRuntime, stateName: string, forceNonce: boolean?)
	if u.Model and (u.LastAnimState ~= stateName or forceNonce) then
		u.LastAnimState = stateName; u.Model:SetAttribute("AnimState", stateName)
		if forceNonce then
			u.Model:SetAttribute("AttackNonce", (tonumber(u.Model:GetAttribute("AttackNonce")) or 0) + 1)
			u.Model:SetAttribute("AttackSeq", ((tonumber(u.Model:GetAttribute("AttackSeq")) or 0) % 4) + 1)
			u.Model:SetAttribute("AnimStamp", os.clock())
		end
	end
end

local function rebuildCellOccupancy() table.clear(cellOccupancy); for _, u in ipairs(units) do if u.HP > 0 then cellOccupancy[cellKey(u.Col, u.Row)] = u.Uid end end end
local function getOccupant(c: number, r: number, ignoreUid: string?): string?
	local k = cellKey(c, r)
	local bar = barricadeByCell[k]
	if bar and bar.HP > 0 then
		return "BARRICADE_" .. bar.Id
	end
	local occ = cellOccupancy[k]
	if occ and occ ~= ignoreUid then
		for _, u in ipairs(units) do if u.Uid == occ and u.HP > 0 and u.Col == c and u.Row == r then return occ end end
		cellOccupancy[k] = nil
	end
	for _, u in ipairs(units) do
		if u.HP > 0 and u.Uid ~= ignoreUid and ((u.Col == c and u.Row == r) or (u.ReservedCol == c and u.ReservedRow == r)) then cellOccupancy[k] = u.Uid; return u.Uid end
	end
	return nil
end
local function findNearestFreeCell(prefCol: number, prefRow: number, zoneFilter: string?, ignoreUid: string?): (number, number)
	if ProtoConfig.IsValidCell(prefCol, prefRow) and (not zoneFilter or ProtoConfig.GetCellZone(prefCol) == zoneFilter) and getOccupant(prefCol, prefRow, ignoreUid) == nil then return prefCol, prefRow end
	local bc, br, bd = prefCol, prefRow, math.huge
	for c = 1, ProtoConfig.GRID_COLS do
		if zoneFilter and ProtoConfig.GetCellZone(c) ~= zoneFilter then continue end
		for r = 1, ProtoConfig.GRID_ROWS do
			if getOccupant(c, r, ignoreUid) == nil then local d = math.abs(c - prefCol) + math.abs(r - prefRow); if d < bd then bd = d; bc = c; br = r end end
		end
	end
	return bc, br
end
local function enforceOccupancyInvariant()
	local seen: { [string]: boolean } = {}
	for _, u in ipairs(units) do
		if u.HP <= 0 then continue end
		local k = cellKey(u.Col, u.Row)
		if seen[k] then
			local nc, nr = findNearestFreeCell(u.Col, u.Row, if phase == "Prep" and u.Team == "Ally" then "Ally" else nil, u.Uid)
			u.Col = nc; u.Row = nr; u.TargetPos = unitWorldFloorPos(nc, nr); u.WorldPos = u.TargetPos
			if u.Model.PrimaryPart then local p = Vector3.new(u.WorldPos.X, FLOOR_TOP_Y + u.RootYOffset, u.WorldPos.Z); u.Model:PivotTo(CFrame.lookAt(p, p + (if u.Team == "Ally" then Vector3.new(10, 0, 0) else Vector3.new(-10, 0, 0)))) end
			k = cellKey(nc, nr)
		end
		seen[k] = true
	end
	rebuildCellOccupancy()
end

local function getComboTier(hits: number): (string, string)
	for _, t in ipairs(ProtoConfig.ComboCounter.Tiers) do if hits >= t.MinHits then return t.Label, t.BonusText end end
	return "", ""
end
local function broadcastCombo() local l, b = getComboTier(comboHits); for p in pairs(activePlayers) do if p.Parent then remotes.UpdateComboCounter:FireClient(p, comboHits, l, b) end end end
local function syncTutorialToAll()
	local pl: { [string]: any }
	if currentFloor == 2 then
		if floor2MiniTutActive and not floor2BarricadeTutDone then
			pl = {
				Active = true, Step = 1, TotalSteps = 1,
				Title = "TẦNG 2 — RÀO TANK",
				Body = "Bấm [🛡 ĐẶT RÀO TANK] → Click ô Cột 2–5 để hút dame & phản đòn địch (1 rào duy nhất, không sửa được)!",
				Target = "BarricadeBuildBtn", Highlight = "BarricadeBuildBtn", TutorialPaused = false,
			}
		else
			pl = { Active = false, Step = 0, TotalSteps = 1, TutorialPaused = false, Target = "" }
		end
		for p in pairs(activePlayers) do if p.Parent then remotes.SyncTutorial:FireClient(p, pl) end end
		return
	elseif currentFloor == 3 then
		if floor3BurnTutActive and phase == "RaidBurn" then
			pl = {
				Active = true, Step = 1, TotalSteps = 1,
				Title = "TẦNG 3 — HỎA CÔNG",
				Body = "Chạy theo mũi tên tới căn cứ địch bấm [E] để ĐỐT (+75 Vàng & làm yếu Vua Đạo Tặc)!",
				Target = "BurnStructure", Highlight = "BurnStructure", TutorialPaused = false,
			}
		else
			pl = { Active = false, Step = 0, TotalSteps = 1, TutorialPaused = false, Target = "" }
		end
		for p in pairs(activePlayers) do if p.Parent then remotes.SyncTutorial:FireClient(p, pl) end end
		return
	end
	if not tutorialEnabled or tutorialStep < 1 or tutorialStep > TOTAL_TUTORIAL_STEPS then
		pl = { Active = false, Step = 0, TotalSteps = TOTAL_TUTORIAL_STEPS, TutorialPaused = false, Target = "" }
	else
		local def = TUTORIAL_STEPS[tutorialStep]
		local body = def.Body; local target = def.Target
		if tutorialStep == 7 then
			local slotIdx = math.clamp(elementalTutSlotIndex, 1, ProtoConfig.MAX_HOTBAR_SLOTS)
			if tutorialSubStep == "Pickup_FireBomb" then
				body = "Buff LỬA đã rơi! Chạy theo mũi tên tới nhặt [E]!"
				target = "WorldDrop:FireBomb"
			elseif tutorialSubStep == "Use_FireBomb" then
				body = string.format("🔥 LỬA: Bấm ô [%d] → Click Quái đốt 3x3 (hoặc phe mình để Giải Băng)!", slotIdx)
				target = "HotbarSlot:" .. tostring(slotIdx)
			elseif tutorialSubStep == "Pickup_FrostBomb" then
				body = "Buff BĂNG đã rơi! Chạy tới nhặt [E]!"
				target = "WorldDrop:FrostBomb"
			elseif tutorialSubStep == "Use_FrostBomb" then
				body = string.format("❄ BĂNG: Bấm ô [%d] → Click Quái đóng băng (hoặc phe mình để Dập Cháy + Khiên)!", slotIdx)
				target = "HotbarSlot:" .. tostring(slotIdx)
			elseif tutorialSubStep == "Pickup_EnergyOrb" then
				body = "Buff HỒI MÁU đã rơi! Chạy tới nhặt [E]!"
				target = "WorldDrop:EnergyOrb"
			elseif tutorialSubStep == "Use_EnergyOrb" then
				body = string.format("💚 HỒI MÁU: Bấm ô [%d] → Hồi HP + Energy + Giải Choáng toàn đội!", slotIdx)
				target = "HotbarSlot:" .. tostring(slotIdx)
			end
		end
		pl = { Active = true, Step = tutorialStep, TotalSteps = TOTAL_TUTORIAL_STEPS, Title = def.Title, Body = body, Target = target, Highlight = target, TutorialPaused = tutorialPaused }
	end
	for p in pairs(activePlayers) do if p.Parent then remotes.SyncTutorial:FireClient(p, pl) end end
end
local function setTutorialStep(step: number, pauseCombat: boolean?, subStep: string?)
	if not tutorialEnabled or tutorialCompletedSteps[step] then return end
	tutorialStep = step; tutorialSubStep = subStep or ""
	if pauseCombat ~= nil then tutorialPaused = pauseCombat end
	syncTutorialToAll()
end
local function completeTutorialStep(step: number, bonusGold: number?, nextStep: number?, unpause: boolean?)
	if not tutorialEnabled or tutorialCompletedSteps[step] then return end
	tutorialCompletedSteps[step] = true
	if unpause then tutorialPaused = false end
	if bonusGold and bonusGold > 0 then broadcastGold(bonusGold); broadcastBanner(string.format("HOÀN THÀNH BƯỚC %d/%d! (+%d VÀNG)", step, TOTAL_TUTORIAL_STEPS, bonusGold), "Success") end
	if tutorialStep == step then tutorialStep = nextStep or 0; tutorialSubStep = ""; syncTutorialToAll() end
end

local function groundModelToFloorY(model: Model, targetPosXZ: Vector3, floorTopY: number, lookAtPos: Vector3): number
	local root = model.PrimaryPart; if not root then return 2.5 end
	local flatLook = Vector3.new(lookAtPos.X, targetPosXZ.Y, lookAtPos.Z)
	if (flatLook - targetPosXZ).Magnitude < 0.05 then flatLook = targetPosXZ + Vector3.new(10, 0, 0) end
	model:PivotTo(CFrame.lookAt(Vector3.new(targetPosXZ.X, floorTopY + 3.0, targetPosXZ.Z), Vector3.new(flatLook.X, floorTopY + 3.0, flatLook.Z)))
	local minY = math.huge
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Name ~= "ContactShadow" and desc.Name ~= "FootDisc" and desc.Transparency < 1 and not desc:FindFirstAncestorOfClass("Accessory") then
			local cf = desc.CFrame
			local extY = math.abs(cf.RightVector.Y) * desc.Size.X * 0.5 + math.abs(cf.UpVector.Y) * desc.Size.Y * 0.5 + math.abs(cf.LookVector.Y) * desc.Size.Z * 0.5
			local bot = cf.Position.Y - extY; if bot < minY then minY = bot end
		end
	end
	if minY == math.huge then minY = root.Position.Y - 2.5 end
	local exactRootYOffset = (root.Position.Y + (floorTopY - minY)) - floorTopY
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum and hum.HipHeight > 0.5 then
		local minStandY = hum.HipHeight + root.Size.Y * 0.5 - 0.15
		if exactRootYOffset < minStandY then exactRootYOffset = minStandY end
	end
	model:PivotTo(CFrame.lookAt(Vector3.new(targetPosXZ.X, floorTopY + exactRootYOffset, targetPosXZ.Z), Vector3.new(flatLook.X, floorTopY + exactRootYOffset, flatLook.Z)))
	return exactRootYOffset
end

type CanonSkillSpec = {
	SkillName: string,
	SkillMultiplier: number,
	SkillTarget: string,
	SkillAoERadiusCells: number,
	UltShape: string,
	SkillStunSec: number?,
	SkillHealPercent: number?,
	SkillSelfHealOnly: boolean?,
	SkillBleedPercent: number?,
	SkillBleedSec: number?,
	SkillBurnDps: number?,
	SkillBurnSec: number?,
	PrimaryColor: Color3,
	AccentColor: Color3,
}

local function isSaitamaUnit(unitId: string?, name: string?): boolean
	local uLow = string.lower(unitId or "")
	if uLow == "saitama" or string.find(uLow, "saitama", 1, true) ~= nil then
		return true
	end
	local nLow = string.lower(name or "")
	return string.find(nLow, "saitama", 1, true) ~= nil
end

local CANON_SKILL_FALLBACKS: { [string]: CanonSkillSpec } = {
	-- 26 Live Units Canon Skill Table
	saitama = { SkillName = "Đấm Nghiêm Túc (ONE PUNCH)", SkillMultiplier = 999, SkillTarget = "Line", SkillAoERadiusCells = 1, UltShape = "Line3", PrimaryColor = Color3.fromRGB(255, 214, 48), AccentColor = Color3.fromRGB(238, 36, 36) },
	gojo = { SkillName = "Hollow Purple", SkillMultiplier = 3.6, SkillTarget = "AoE", SkillAoERadiusCells = 2, UltShape = "AoE3x3", SkillStunSec = 1.2, PrimaryColor = Color3.fromRGB(54, 152, 245), AccentColor = Color3.fromRGB(186, 78, 255) },
	sukuna = { SkillName = "Malevolent Shrine", SkillMultiplier = 3.8, SkillTarget = "AoE", SkillAoERadiusCells = 2, UltShape = "AoE3x3", SkillBleedPercent = 0.35, SkillBleedSec = 4.0, PrimaryColor = Color3.fromRGB(188, 38, 52), AccentColor = Color3.fromRGB(255, 86, 108) },
	goku = { SkillName = "Kamehameha", SkillMultiplier = 3.2, SkillTarget = "Line", SkillAoERadiusCells = 1, UltShape = "Line3", PrimaryColor = Color3.fromRGB(238, 114, 38), AccentColor = Color3.fromRGB(82, 182, 255) },
	vegeta = { SkillName = "Final Flash", SkillMultiplier = 3.1, SkillTarget = "Line", SkillAoERadiusCells = 1, UltShape = "Line3", PrimaryColor = Color3.fromRGB(48, 86, 188), AccentColor = Color3.fromRGB(255, 214, 72) },
	luffy = { SkillName = "Red Roc", SkillMultiplier = 3.2, SkillTarget = "AoE", SkillAoERadiusCells = 1, UltShape = "Cleave2", SkillBurnDps = 55, SkillBurnSec = 3.5, PrimaryColor = Color3.fromRGB(238, 62, 62), AccentColor = Color3.fromRGB(255, 168, 52) },
	zoro = { SkillName = "Three Thousand Worlds", SkillMultiplier = 3.1, SkillTarget = "AoE", SkillAoERadiusCells = 1, UltShape = "Cleave2", SkillBleedPercent = 0.25, SkillBleedSec = 3.5, PrimaryColor = Color3.fromRGB(54, 178, 86), AccentColor = Color3.fromRGB(154, 72, 212) },
	sanji = { SkillName = "Ifrit Jambe", SkillMultiplier = 3.0, SkillTarget = "Single", SkillAoERadiusCells = 1, UltShape = "Cleave2", SkillBurnDps = 60, SkillBurnSec = 3.5, PrimaryColor = Color3.fromRGB(38, 44, 62), AccentColor = Color3.fromRGB(82, 186, 255) },
	chopper = { SkillName = "Rumble Guard Heal", SkillMultiplier = 2.0, SkillTarget = "AoE", SkillAoERadiusCells = 1, UltShape = "AoE2", SkillHealPercent = 0.18, PrimaryColor = Color3.fromRGB(238, 124, 166), AccentColor = Color3.fromRGB(110, 198, 255) },
	akainu = { SkillName = "Dai Funka", SkillMultiplier = 3.4, SkillTarget = "AoE", SkillAoERadiusCells = 2, UltShape = "AoE3x3", SkillBurnDps = 85, SkillBurnSec = 4.5, PrimaryColor = Color3.fromRGB(220, 48, 24), AccentColor = Color3.fromRGB(255, 138, 32) },
	naruto = { SkillName = "Rasenshuriken", SkillMultiplier = 3.2, SkillTarget = "AoE", SkillAoERadiusCells = 2, UltShape = "AoE3x3", PrimaryColor = Color3.fromRGB(255, 148, 36), AccentColor = Color3.fromRGB(98, 214, 255) },
	sasuke = { SkillName = "Indra's Arrow", SkillMultiplier = 3.3, SkillTarget = "Line", SkillAoERadiusCells = 1, UltShape = "Line3", PrimaryColor = Color3.fromRGB(74, 52, 152), AccentColor = Color3.fromRGB(156, 118, 255) },
	sakura = { SkillName = "Byakugou Cherry Blossom", SkillMultiplier = 2.2, SkillTarget = "AoE", SkillAoERadiusCells = 1, UltShape = "AoE2", SkillHealPercent = 0.14, PrimaryColor = Color3.fromRGB(245, 112, 156), AccentColor = Color3.fromRGB(255, 198, 224) },
	neji = { SkillName = "Eight Trigrams 64 Palms", SkillMultiplier = 2.7, SkillTarget = "AoE", SkillAoERadiusCells = 1, UltShape = "Cleave2", SkillStunSec = 0.9, PrimaryColor = Color3.fromRGB(224, 232, 248), AccentColor = Color3.fromRGB(122, 214, 255) },
	ichigo = { SkillName = "Getsuga Tenshou", SkillMultiplier = 3.2, SkillTarget = "Line", SkillAoERadiusCells = 1, UltShape = "Line3", PrimaryColor = Color3.fromRGB(36, 36, 46), AccentColor = Color3.fromRGB(238, 56, 72) },
	aizen = { SkillName = "Kurohitsugi", SkillMultiplier = 3.5, SkillTarget = "AoE", SkillAoERadiusCells = 2, UltShape = "AoE3x3", SkillStunSec = 1.4, PrimaryColor = Color3.fromRGB(92, 48, 168), AccentColor = Color3.fromRGB(196, 128, 255) },
	tanjiro = { SkillName = "Hinokami Kagura", SkillMultiplier = 3.0, SkillTarget = "AoE", SkillAoERadiusCells = 1, UltShape = "Cleave2", SkillBurnDps = 50, SkillBurnSec = 3.0, PrimaryColor = Color3.fromRGB(42, 168, 128), AccentColor = Color3.fromRGB(255, 112, 36) },
	muzan = { SkillName = "Black Blood Brambles", SkillMultiplier = 3.5, SkillTarget = "AoE", SkillAoERadiusCells = 2, UltShape = "AoE3x3", SkillBleedPercent = 0.32, SkillBleedSec = 4.0, PrimaryColor = Color3.fromRGB(142, 22, 42), AccentColor = Color3.fromRGB(255, 62, 92) },
	dio = { SkillName = "ZA WARUDO", SkillMultiplier = 3.3, SkillTarget = "AoE", SkillAoERadiusCells = 2, UltShape = "AoE3x3", SkillStunSec = 2.0, PrimaryColor = Color3.fromRGB(248, 208, 48), AccentColor = Color3.fromRGB(168, 92, 255) },
	killua = { SkillName = "Godspeed Thunderbolt", SkillMultiplier = 3.0, SkillTarget = "Line", SkillAoERadiusCells = 1, UltShape = "Line3", SkillStunSec = 1.5, PrimaryColor = Color3.fromRGB(224, 236, 255), AccentColor = Color3.fromRGB(72, 214, 255) },
	gon = { SkillName = "Jajanken: Rock", SkillMultiplier = 3.1, SkillTarget = "Single", SkillAoERadiusCells = 1, UltShape = "Cleave2", PrimaryColor = Color3.fromRGB(52, 186, 88), AccentColor = Color3.fromRGB(255, 204, 48) },
	genos = { SkillName = "Incineration Cannon", SkillMultiplier = 3.0, SkillTarget = "Line", SkillAoERadiusCells = 1, UltShape = "Line3", SkillBurnDps = 75, SkillBurnSec = 4.0, PrimaryColor = Color3.fromRGB(255, 168, 36), AccentColor = Color3.fromRGB(255, 86, 28) },
	majinbuu = { SkillName = "Candy Beam & Regen", SkillMultiplier = 2.8, SkillTarget = "AoE", SkillAoERadiusCells = 1, UltShape = "AoE2", SkillHealPercent = 0.15, SkillSelfHealOnly = true, PrimaryColor = Color3.fromRGB(248, 128, 178), AccentColor = Color3.fromRGB(255, 204, 232) },
	mrsatan = { SkillName = "Dynamite Kick", SkillMultiplier = 2.1, SkillTarget = "Single", SkillAoERadiusCells = 1, UltShape = "Cleave2", SkillStunSec = 0.8, PrimaryColor = Color3.fromRGB(196, 62, 46), AccentColor = Color3.fromRGB(248, 206, 72) },
	kanekiken = { SkillName = "Centipede Kagune", SkillMultiplier = 3.2, SkillTarget = "AoE", SkillAoERadiusCells = 1, UltShape = "Cleave2", SkillBleedPercent = 0.28, SkillBleedSec = 3.5, PrimaryColor = Color3.fromRGB(28, 28, 36), AccentColor = Color3.fromRGB(228, 34, 52) },
	choso = { SkillName = "Piercing Blood", SkillMultiplier = 3.0, SkillTarget = "Line", SkillAoERadiusCells = 1, UltShape = "Line3", SkillBleedPercent = 0.30, SkillBleedSec = 4.0, PrimaryColor = Color3.fromRGB(152, 24, 42), AccentColor = Color3.fromRGB(238, 46, 72) },
	garou = { SkillName = "Water Stream Rock Smashing Fist", SkillMultiplier = 3.4, SkillTarget = "AoE", SkillAoERadiusCells = 1, UltShape = "Cleave2", PrimaryColor = Color3.fromRGB(36, 98, 224), AccentColor = Color3.fromRGB(118, 224, 255) },
	zerotwo = { SkillName = "Strelizia Crimson Lance", SkillMultiplier = 3.2, SkillTarget = "Line", SkillAoERadiusCells = 1, UltShape = "Line3", PrimaryColor = Color3.fromRGB(245, 78, 128), AccentColor = Color3.fromRGB(255, 192, 214) },
	bulma = { SkillName = "Capsule Corp Orbital Drone", SkillMultiplier = 2.3, SkillTarget = "AoE", SkillAoERadiusCells = 1, UltShape = "AoE2", SkillHealPercent = 0.12, PrimaryColor = Color3.fromRGB(56, 206, 218), AccentColor = Color3.fromRGB(255, 214, 72) },
	-- Extended Multiverse Roster Fallbacks
	deku = { SkillName = "United States of Smash", SkillMultiplier = 3.2, SkillTarget = "AoE", SkillAoERadiusCells = 1, UltShape = "Cleave2", PrimaryColor = Color3.fromRGB(36, 178, 122), AccentColor = Color3.fromRGB(118, 248, 212) },
	yuta = { SkillName = "Pure Love Beam", SkillMultiplier = 3.4, SkillTarget = "Line", SkillAoERadiusCells = 1, UltShape = "Line3", SkillHealPercent = 0.06, PrimaryColor = Color3.fromRGB(238, 240, 248), AccentColor = Color3.fromRGB(168, 72, 232) },
	shanks = { SkillName = "Divine Departure", SkillMultiplier = 3.5, SkillTarget = "AoE", SkillAoERadiusCells = 2, UltShape = "AoE3x3", SkillStunSec = 1.0, PrimaryColor = Color3.fromRGB(198, 46, 56), AccentColor = Color3.fromRGB(255, 86, 86) },
	law = { SkillName = "Room: Gamma Knife", SkillMultiplier = 3.1, SkillTarget = "AoE", SkillAoERadiusCells = 2, UltShape = "AoE3x3", PrimaryColor = Color3.fromRGB(228, 198, 64), AccentColor = Color3.fromRGB(92, 224, 245) },
	kaido = { SkillName = "Thunder Bagua", SkillMultiplier = 3.6, SkillTarget = "AoE", SkillAoERadiusCells = 2, UltShape = "AoE3x3", PrimaryColor = Color3.fromRGB(82, 128, 212), AccentColor = Color3.fromRGB(168, 85, 247) },
	broly = { SkillName = "Omega Blaster", SkillMultiplier = 3.6, SkillTarget = "AoE", SkillAoERadiusCells = 2, UltShape = "AoE3x3", PrimaryColor = Color3.fromRGB(68, 212, 92), AccentColor = Color3.fromRGB(180, 255, 118) },
	yuji = { SkillName = "Black Flash", SkillMultiplier = 3.3, SkillTarget = "Single", SkillAoERadiusCells = 1, UltShape = "Cleave2", PrimaryColor = Color3.fromRGB(224, 78, 92), AccentColor = Color3.fromRGB(255, 198, 212) },
	megumi = { SkillName = "Chimera Shadow Garden", SkillMultiplier = 3.1, SkillTarget = "AoE", SkillAoERadiusCells = 2, UltShape = "AoE3x3", PrimaryColor = Color3.fromRGB(36, 42, 66), AccentColor = Color3.fromRGB(98, 66, 178) },
	piccolo = { SkillName = "Special Beam Cannon", SkillMultiplier = 3.0, SkillTarget = "Line", SkillAoERadiusCells = 1, UltShape = "Line3", PrimaryColor = Color3.fromRGB(92, 186, 98), AccentColor = Color3.fromRGB(142, 82, 188) },
	gohan = { SkillName = "Father-Son Kamehameha", SkillMultiplier = 3.2, SkillTarget = "Line", SkillAoERadiusCells = 1, UltShape = "Line3", PrimaryColor = Color3.fromRGB(122, 74, 190), AccentColor = Color3.fromRGB(255, 224, 96) },
	trunks = { SkillName = "Burning Attack", SkillMultiplier = 3.1, SkillTarget = "Line", SkillAoERadiusCells = 1, UltShape = "Line3", PrimaryColor = Color3.fromRGB(78, 128, 214), AccentColor = Color3.fromRGB(186, 152, 238) },
	toji = { SkillName = "Inverted Spear Blitz", SkillMultiplier = 3.6, SkillTarget = "AoE", SkillAoERadiusCells = 2, UltShape = "AoE3x3", SkillBleedPercent = 0.35, SkillBleedSec = 4.0, PrimaryColor = Color3.fromRGB(48, 52, 64), AccentColor = Color3.fromRGB(168, 224, 255) },
	vegito = { SkillName = "Final Kamehameha", SkillMultiplier = 3.6, SkillTarget = "Line", SkillAoERadiusCells = 2, UltShape = "Line3", PrimaryColor = Color3.fromRGB(48, 168, 255), AccentColor = Color3.fromRGB(255, 212, 68) },
	roger = { SkillName = "Pirate King Kamusari", SkillMultiplier = 3.7, SkillTarget = "AoE", SkillAoERadiusCells = 2, UltShape = "AoE3x3", SkillStunSec = 1.2, PrimaryColor = Color3.fromRGB(212, 54, 54), AccentColor = Color3.fromRGB(255, 206, 72) },
}

local function lookupCanonFallback(unitId: string, name: string?): CanonSkillSpec?
	local key = string.lower(unitId)
	if CANON_SKILL_FALLBACKS[key] then return CANON_SKILL_FALLBACKS[key] end
	local stripped = key
	stripped = string.gsub(stripped, "^[a-z]+_", "")
	stripped = string.gsub(stripped, "_evo2?$", "")
	stripped = string.gsub(stripped, "_craft$", "")
	stripped = string.gsub(stripped, "[%s_%-]", "")
	if CANON_SKILL_FALLBACKS[stripped] then return CANON_SKILL_FALLBACKS[stripped] end
	if name then
		local nClean = string.gsub(string.lower(name), "[%s_%-%.%(%)]", "")
		if CANON_SKILL_FALLBACKS[nClean] then return CANON_SKILL_FALLBACKS[nClean] end
		for k, spec in pairs(CANON_SKILL_FALLBACKS) do
			if string.find(nClean, k, 1, true) ~= nil then return spec end
		end
	end
	return nil
end

local function mapRarity(rawRarity: any): "UR" | "SSR" | "SR" | "R"
	local r = string.upper(tostring(rawRarity or ""))
	if r == "SECRET" or r == "MYTHICAL" or r == "UR" then return "UR"
	elseif r == "LEGENDARY" or r == "SSR" then return "SSR"
	elseif r == "EPIC" or r == "SR" then return "SR" end
	return "R"
end

local function mapRole(combatRole: any): "Attack" | "Support"
	local r = string.lower(tostring(combatRole or ""))
	if r == "tank" or r == "support" or r == "healer" then return "Support" end
	return "Attack"
end

local function makeFallbackRoster(): { DeployedAllySpec }
	local out: { DeployedAllySpec } = {}
	for i, fid in ipairs({ "Goku", "Luffy" }) do
		local def = ProtoConfig.Allies[fid]; local sp = ProtoConfig.FLOOR1_DEFAULT_SPAWNS[i] or { Col = 2, Row = i * 2 }
		local canon = lookupCanonFallback(def.Id, def.Name)
		table.insert(out, {
			SlotKey = "Preset_" .. def.Id, UnitId = def.Id, Name = def.Name, Rarity = if fid == "Goku" then "UR" else "SSR", Role = "Attack",
			Stars = def.Stars, Level = 10, MaxHP = def.MaxHP, ATK = def.ATK, Range = def.Range, AtkInterval = def.AtkInterval, MoveSpeed = def.MoveSpeed,
			DefaultCol = sp.Col, DefaultRow = sp.Row, EnergyPerHit = def.EnergyPerHit, MaxEnergy = def.MaxEnergy,
			UltName = if canon then canon.SkillName else def.UltName,
			UltMult = def.UltMult, UltShape = def.UltShape, SplashRadius = def.SplashRadius,
			PrimaryColor = if canon then canon.PrimaryColor else def.AccentColor,
			AccentColor = def.AccentColor,
			IsImmortal = isSaitamaUnit(def.Id, def.Name),
			SkillTarget = if canon then canon.SkillTarget else "AoE",
			SkillAoERadiusCells = if canon then canon.SkillAoERadiusCells else 1,
			SkillStunSec = if canon then canon.SkillStunSec else nil,
			SkillHealPercent = if canon then canon.SkillHealPercent else nil,
			SkillSelfHealOnly = if canon then canon.SkillSelfHealOnly else nil,
			SkillBleedPercent = if canon then canon.SkillBleedPercent else nil,
			SkillBleedSec = if canon then canon.SkillBleedSec else nil,
			SkillBurnDps = if canon then canon.SkillBurnDps else nil,
			SkillBurnSec = if canon then canon.SkillBurnSec else nil,
		})
	end
	return out
end

local function buildSpecFromRealUnit(idx: number, uInst: any, guidOverride: string?): DeployedAllySpec?
	if type(uInst) ~= "table" or type(uInst.UnitId) ~= "string" then return nil end
	local uId = uInst.UnitId; local uDef = if GameConfig and GameConfig.Units then GameConfig.Units[uId] else nil
	local resolvedName = if uDef and type(uDef.Name) == "string" then uDef.Name else uId
	local canon = lookupCanonFallback(uId, resolvedName)
	local immortal = isSaitamaUnit(uId, resolvedName)
	local stars = math.clamp(tonumber(uInst.Stars) or 1, 1, 5); local level = math.clamp(tonumber(uInst.Level) or 1, 1, 99)
	local sp = ProtoConfig.FLOOR1_DEFAULT_SPAWNS[math.clamp(idx, 1, 2)] or { Col = 2, Row = 2 }
	local role = if uDef then uDef.CombatRole else "Fighter"
	local rng = if uDef and type(uDef.AttackRangeCells) == "number" then math.clamp(uDef.AttackRangeCells, 1, 4) elseif role == "Ranged" then 4 elseif role == "Assassin" then 2 else 1
	local maxHP = math.clamp(math.floor(1940 + (if role == "Tank" then 240 elseif role == "Ranged" then -140 else 0) + (stars - 1) * 75 + math.min(level, 30) * 8), 1850, 2380)
	local atk = math.clamp(math.floor(78 + (if role == "Ranged" or role == "Assassin" then 8 elseif role == "Tank" then -6 else 0) + (stars - 1) * 4 + math.min(level, 30) * 0.45), 75, 98)
	local slotKey = guidOverride or (if type(uInst.GUID) == "string" and uInst.GUID ~= "" then uInst.GUID else ("Slot_" .. tostring(idx) .. "_" .. uId))

	local skillName = if immortal then "Đấm Nghiêm Túc (ONE PUNCH)"
		elseif uDef and type(uDef.SkillName) == "string" and uDef.SkillName ~= "" then uDef.SkillName
		elseif canon then canon.SkillName
		else "Tuyệt Kỹ"
	local rawMult = if uDef and type(uDef.SkillMultiplier) == "number" then uDef.SkillMultiplier elseif canon then canon.SkillMultiplier else 2.55
	local ultMult = if immortal then 999 else math.clamp(rawMult, 1.85, 5.20)
	local skillTarget = if uDef and type(uDef.SkillTarget) == "string" and uDef.SkillTarget ~= "" then uDef.SkillTarget elseif canon then canon.SkillTarget else "AoE"
	local rawRadius = if uDef and type(uDef.SkillAoERadius) == "number" then uDef.SkillAoERadius else nil
	local aoeCells = if rawRadius then (if rawRadius <= 4 then math.max(1, math.floor(rawRadius)) elseif rawRadius >= 36 then 2 else 1) elseif canon then canon.SkillAoERadiusCells else 1
	local ultShape = if immortal then "Line3"
		elseif canon then canon.UltShape
		elseif skillTarget == "AoE" then "AoE3x3"
		elseif rng >= 3 or skillTarget == "Line" then "Line3"
		else "Cleave2"

	local stunSec: number? = if uDef and type(uDef.SkillStunSec) == "number" and uDef.SkillStunSec > 0 then uDef.SkillStunSec elseif canon then canon.SkillStunSec else nil
	local defHeal = if uDef and type(uDef.SkillHealPercent) == "number" and uDef.SkillHealPercent > 0 then uDef.SkillHealPercent else 0
	local canonHeal = if canon and canon.SkillHealPercent then canon.SkillHealPercent else 0
	local healPct: number? = if math.max(defHeal, canonHeal) > 0 then math.max(defHeal, canonHeal) else nil
	local selfHealOnly: boolean? = if uDef and uDef.SkillSelfHealOnly ~= nil then (uDef.SkillSelfHealOnly == true) elseif canon then canon.SkillSelfHealOnly else nil
	local bleedPct: number? = if uDef and type(uDef.SkillBleedPercent) == "number" and uDef.SkillBleedPercent > 0 then uDef.SkillBleedPercent elseif canon then canon.SkillBleedPercent else nil
	local bleedSec: number? = if uDef and type(uDef.SkillBleedSec) == "number" and uDef.SkillBleedSec > 0 then uDef.SkillBleedSec elseif canon then canon.SkillBleedSec else nil
	local burnDps: number? = if uDef and type(uDef.SkillBurnDps) == "number" and uDef.SkillBurnDps > 0 then uDef.SkillBurnDps elseif canon then canon.SkillBurnDps else nil
	local burnSec: number? = if uDef and type(uDef.SkillBurnSec) == "number" and uDef.SkillBurnSec > 0 then uDef.SkillBurnSec elseif canon then canon.SkillBurnSec else nil

	local primaryColor = if uDef and typeof(uDef.PrimaryColor) == "Color3" then uDef.PrimaryColor
		elseif canon then canon.PrimaryColor
		else Color3.fromRGB(56, 189, 248)
	local accentColor = if uDef and typeof(uDef.AccentColor) == "Color3" then uDef.AccentColor
		elseif canon then canon.AccentColor
		elseif uDef and typeof(uDef.PrimaryColor) == "Color3" then uDef.PrimaryColor
		else Color3.fromRGB(56, 189, 248)

	return {
		SlotKey = slotKey, UnitId = uId,
		Name = resolvedName,
		Rarity = mapRarity(if uDef then uDef.Rarity else nil),
		Role = mapRole(role),
		Stars = stars, Level = level,
		MaxHP = maxHP, ATK = atk, Range = rng, AtkInterval = if role == "Assassin" then 0.90 elseif role == "Ranged" then 1.12 else 1.00,
		MoveSpeed = 1.12, DefaultCol = sp.Col, DefaultRow = sp.Row, EnergyPerHit = 18, MaxEnergy = 100,
		UltName = skillName,
		UltMult = ultMult, UltShape = ultShape,
		SplashRadius = if role == "Fighter" then 1 else nil,
		PrimaryColor = primaryColor,
		AccentColor = accentColor,
		IsImmortal = immortal,
		SkillTarget = skillTarget,
		SkillAoERadiusCells = aoeCells,
		SkillStunSec = stunSec,
		SkillHealPercent = healPct,
		SkillSelfHealOnly = selfHealOnly,
		SkillBleedPercent = bleedPct,
		SkillBleedSec = bleedSec,
		SkillBurnDps = burnDps,
		SkillBurnSec = burnSec,
	}
end

local function buildOwnedBagForPlayer(player: Player): { { Spec: DeployedAllySpec } }
	local bag: { { Spec: DeployedAllySpec } } = {}
	local seenGuid: { [string]: boolean } = {}
	if ProfileManager and type(ProfileManager.GetProfileData) == "function" then
		local ok, prof = pcall(ProfileManager.GetProfileData, player)
		if ok and type(prof) == "table" and type(prof.Units) == "table" then
			if type(prof.ActiveSquad) == "table" then
				for _, guid in ipairs(prof.ActiveSquad) do
					if type(guid) == "string" and not seenGuid[guid] and prof.Units[guid] then
						local sp = buildSpecFromRealUnit(#bag + 1, prof.Units[guid], guid)
						if sp then seenGuid[guid] = true; table.insert(bag, { Spec = sp }) end
					end
				end
			end
			for guid, uInst in pairs(prof.Units) do
				local gStr = tostring(guid)
				if not seenGuid[gStr] then
					local sp = buildSpecFromRealUnit(#bag + 1, uInst, gStr)
					if sp then seenGuid[gStr] = true; table.insert(bag, { Spec = sp }) end
				end
			end
		end
	end
	if #bag == 0 then
		-- Fallback 4 starter presets if profile is unavailable/empty
		local presets = {
			{ GUID = "Preset_Goku", UnitId = "DB_Goku", Stars = 4, Level = 20 },
			{ GUID = "Preset_Luffy", UnitId = "OP_Luffy", Stars = 3, Level = 15 },
			{ GUID = "Preset_Zoro", UnitId = "OP_Zoro", Stars = 3, Level = 14 },
			{ GUID = "Preset_Gon", UnitId = "HxH_Gon", Stars = 2, Level = 10 },
		}
		for i, pr in ipairs(presets) do
			local sp = buildSpecFromRealUnit(i, pr, pr.GUID)
			if sp then table.insert(bag, { Spec = sp }) end
		end
	end
	ownedBagByPlayer[player] = bag
	return bag
end

local function resolvePlayerSquad(player: Player): { DeployedAllySpec }
	local bag = buildOwnedBagForPlayer(player)
	local res: { DeployedAllySpec } = {}
	for i = 1, math.min(ProtoConfig.MAX_DEPLOY_UNITS, #bag) do
		local sp = table.clone(bag[i].Spec)
		local defCell = ProtoConfig.FLOOR1_DEFAULT_SPAWNS[i] or { Col = 2, Row = i * 2 }
		sp.DefaultCol = defCell.Col; sp.DefaultRow = defCell.Row
		table.insert(res, sp)
	end
	if #res == 0 then return makeFallbackRoster() end
	return res
end

function ProtoGridEngine.PushUnitBagToPlayer(player: Player)
	if not player.Parent then return end
	local bag = ownedBagByPlayer[player] or buildOwnedBagForPlayer(player)
	local deployedPosByKey: { [string]: { Col: number, Row: number } } = {}
	for _, u in ipairs(units) do
		if u.Team == "Ally" and u.HP > 0 then deployedPosByKey[u.DefId] = { Col = u.Col, Row = u.Row } end
	end
	local payload: { ProtoConfig.BagUnitEntry } = {}
	for _, entry in ipairs(bag) do
		local sp = entry.Spec
		local dPos = deployedPosByKey[sp.SlotKey]
		table.insert(payload, {
			GUID = sp.SlotKey, UnitId = sp.UnitId, Name = sp.Name, Rarity = sp.Rarity, Role = sp.Role,
			Level = sp.Level, Stars = sp.Stars, AccentColor = sp.AccentColor,
			IsDeployed = dPos ~= nil, Col = if dPos then dPos.Col else nil, Row = if dPos then dPos.Row else nil,
			IsImmortal = sp.IsImmortal == true,
		})
	end
	remotes.SyncUnitBag:FireClient(player, payload, ProtoConfig.MAX_DEPLOY_UNITS)
end

local function pushUnitBagToAll()
	for p in pairs(activePlayers) do if p.Parent then ProtoGridEngine.PushUnitBagToPlayer(p) end end
end

local function attachUnitHUDAndShadow(model: Model, root: BasePart, displayName: string, team: "Ally" | "Enemy", stars: number, scale: number, rootYOffset: number): (Frame, Frame?)
	local sh = Instance.new("Part"); sh.Name = "ContactShadow"; sh.Shape = Enum.PartType.Cylinder; sh.Size = Vector3.new(0.04, 3.6 * scale, 3.6 * scale)
	sh.Color = Color3.fromRGB(16, 12, 10); sh.Transparency = 0.48; sh.Anchored = false; sh.Massless = true; sh.CanCollide = false; sh.CanQuery = false; sh.CastShadow = false
	sh.CFrame = root.CFrame * CFrame.new(0, -rootYOffset + 0.03, 0) * CFrame.Angles(0, 0, math.rad(90)); sh.Parent = model
	local wSh = Instance.new("WeldConstraint"); wSh.Part0 = root; wSh.Part1 = sh; wSh.Parent = sh

	local dc = Instance.new("Part"); dc.Name = "FootDisc"; dc.Shape = Enum.PartType.Cylinder; dc.Size = Vector3.new(0.03, 2.75 * scale, 2.75 * scale)
	dc.Color = if team == "Ally" then ProtoConfig.ZONE_COLORS.Ally else ProtoConfig.ZONE_COLORS.Enemy; dc.Material = Enum.Material.Neon; dc.Transparency = 0.68
	dc.Anchored = false; dc.Massless = true; dc.CanCollide = false; dc.CanQuery = false; dc.CastShadow = false
	dc.CFrame = root.CFrame * CFrame.new(0, -rootYOffset + 0.05, 0) * CFrame.Angles(0, 0, math.rad(90)); dc.Parent = model
	local wDc = Instance.new("WeldConstraint"); wDc.Part0 = root; wDc.Part1 = dc; wDc.Parent = dc

	local headOff = 3.2 * scale
	local okB, bCF, bSz = pcall(function() return model:GetBoundingBox() end)
	if okB and typeof(bCF) == "CFrame" and typeof(bSz) == "Vector3" then headOff = math.clamp((bCF.Position.Y + bSz.Y * 0.5) - root.Position.Y + 0.8, 2.3, 6.2) end

	local bb = Instance.new("BillboardGui"); bb.Name = "UnitHUD"; bb.Size = if scale > 1.3 then UDim2.fromScale(4.6, 1.28) else UDim2.fromScale(3.3, 0.98)
	bb.StudsOffset = Vector3.new(0, headOff, 0); bb.LightInfluence = 0; bb.MaxDistance = 85; bb.Parent = root
	local box = Instance.new("Frame"); box.Size = UDim2.fromScale(1, 1); box.BackgroundColor3 = Color3.fromRGB(16, 20, 28); box.BackgroundTransparency = 0.22; box.BorderSizePixel = 0; box.Parent = bb
	local c1 = Instance.new("UICorner"); c1.CornerRadius = UDim.new(0, 4); c1.Parent = box
	local st = Instance.new("UIStroke"); st.Color = if scale > 1.3 then Color3.fromRGB(235, 194, 88) else Color3.fromRGB(78, 92, 116); st.Thickness = 1.0; st.Parent = box
	local nl = Instance.new("TextLabel"); nl.Size = UDim2.new(1, -6, 0.45, 0); nl.Position = UDim2.fromOffset(3, 1); nl.BackgroundTransparency = 1
	nl.FontFace = Font.fromEnum(Enum.Font.GothamBold); nl.TextScaled = true; nl.TextColor3 = if scale > 1.3 then Color3.fromRGB(255, 212, 92) else Color3.fromRGB(244, 246, 255)
	nl.Text = if team == "Ally" then (string.rep("★", math.clamp(stars, 1, 5)) .. " " .. displayName) else displayName; nl.Parent = box
	local hpT = Instance.new("Frame"); hpT.Position = UDim2.fromScale(0.05, 0.50); hpT.Size = UDim2.fromScale(0.90, if team == "Ally" then 0.20 else 0.34); hpT.BackgroundColor3 = Color3.fromRGB(28, 34, 46); hpT.BorderSizePixel = 0; hpT.Parent = box
	local hpF = Instance.new("Frame"); hpF.Size = UDim2.fromScale(1, 1); hpF.BackgroundColor3 = if team == "Ally" then Color3.fromRGB(34, 197, 94) else Color3.fromRGB(239, 68, 68); hpF.BorderSizePixel = 0; hpF.Parent = hpT
	local enF: Frame? = nil
	if team == "Ally" then
		local enT = Instance.new("Frame"); enT.Position = UDim2.fromScale(0.05, 0.76); enT.Size = UDim2.fromScale(0.90, 0.16); enT.BackgroundColor3 = Color3.fromRGB(16, 26, 40); enT.BorderSizePixel = 0; enT.Parent = box
		local ef = Instance.new("Frame"); ef.Size = UDim2.fromScale(0.45, 1); ef.BackgroundColor3 = Color3.fromRGB(56, 189, 248); ef.BorderSizePixel = 0; ef.Parent = enT; enF = ef
	end
	return hpF, enF
end

local function buildArticulatedRig(uid: string, defId: string, name: string, team: "Ally" | "Enemy", stars: number, scale: number, accent: Color3, floorPos: Vector3, facingPos: Vector3): (Model, Frame, Frame?, number)
	local m = Instance.new("Model"); m.Name = uid
	m:SetAttribute("UnitUid", uid); m:SetAttribute("Team", team); m:SetAttribute("DefId", defId); m:SetAttribute("UnitId", defId); m:SetAttribute("UnitTemplateId", defId)
	local isMage = (defId == "BanditIceMage" or defId == "BanditFireMage" or defId == "BanditStormMage")
	local isBossRig = (defId == "Boss_BanditKing" or defId == "Boss_SiegeCaptain")
	m:SetAttribute("AnimState", "Idle"); m:SetAttribute("AttackStyle", if defId == "BanditArcher" or isMage then "Ranged" elseif isBossRig then "Boss" else "Melee")
	m:SetAttribute("AttackNonce", 0); m:SetAttribute("AttackSeq", 0); m:SetAttribute("HitNonce", 0)
	local s = scale

	local root = Instance.new("Part"); root.Name = "HumanoidRootPart"; root.Size = Vector3.new(2.0 * s, 2.0 * s, 1.1 * s)
	root.Transparency = 1; root.Anchored = true; root.CanCollide = false; root.CanQuery = true; root.CanTouch = false
	root.CFrame = CFrame.new(floorPos + Vector3.new(0, 3.0 * s, 0)); root.Parent = m; m.PrimaryPart = root

	local function mkLimb(nm: string, sz: Vector3, col: Color3, mat: Enum.Material?): Part
		local p = Instance.new("Part"); p.Name = nm; p.Size = sz; p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic
		p.Anchored = false; p.Massless = true; p.CanCollide = false; p.CanQuery = true; p.CanTouch = false; p.Parent = m; return p
	end
	local function mkJoint(nm: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame)
		local j = Instance.new("Motor6D"); j.Name = nm; j.Part0 = p0; j.Part1 = p1; j.C0 = c0; j.C1 = c1; j.Parent = p0
	end
	local function weldProp(parentPart: BasePart, nm: string, sz: Vector3, localCF: CFrame, col: Color3, mat: Enum.Material?, shp: Enum.PartType?): Part
		local p = Instance.new("Part"); p.Name = nm; p.Size = sz; if shp then p.Shape = shp end
		p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic; p.Anchored = false; p.Massless = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.CFrame = parentPart.CFrame * localCF; p.Parent = m
		local w = Instance.new("WeldConstraint"); w.Part0 = parentPart; w.Part1 = p; w.Parent = p; return p
	end

	local skin = Color3.fromRGB(224, 178, 142); local torsoCol = Color3.fromRGB(110, 72, 46); local legCol = Color3.fromRGB(54, 46, 40); local armCol = skin
	if defId == "BanditShield" then torsoCol = Color3.fromRGB(72, 74, 82); armCol = Color3.fromRGB(88, 62, 44)
	elseif defId == "BanditArcher" then torsoCol = Color3.fromRGB(68, 84, 52); armCol = Color3.fromRGB(62, 76, 48)
	elseif defId == "BanditBerserker" then torsoCol = Color3.fromRGB(122, 34, 36)
	elseif defId == "BanditIceMage" then torsoCol = Color3.fromRGB(28, 72, 118); legCol = Color3.fromRGB(22, 48, 82); armCol = torsoCol
	elseif defId == "BanditFireMage" then torsoCol = Color3.fromRGB(132, 38, 22); legCol = Color3.fromRGB(74, 24, 18); armCol = torsoCol
	elseif defId == "BanditStormMage" then torsoCol = Color3.fromRGB(68, 34, 112); legCol = Color3.fromRGB(42, 22, 72); armCol = torsoCol
	elseif defId == "Boss_BanditKing" then torsoCol = Color3.fromRGB(42, 36, 42); legCol = Color3.fromRGB(32, 28, 34); armCol = Color3.fromRGB(58, 44, 48)
	elseif defId == "Boss_SiegeCaptain" then torsoCol = Color3.fromRGB(68, 44, 34); legCol = Color3.fromRGB(42, 34, 32); armCol = Color3.fromRGB(92, 62, 42) end

	local torso = mkLimb("Torso", Vector3.new(2.0, 2.0, 1.0) * s, torsoCol, if defId == "BanditShield" or isBossRig then Enum.Material.Metal else Enum.Material.SmoothPlastic)
	local head = mkLimb("Head", Vector3.new(1.22, 1.22, 1.22) * s, skin)
	local lArm = mkLimb("LeftArm", Vector3.new(0.84, 1.9, 0.84) * s, armCol)
	local rArm = mkLimb("RightArm", Vector3.new(0.84, 1.9, 0.84) * s, armCol)
	local lLeg = mkLimb("LeftLeg", Vector3.new(0.9, 1.95, 0.94) * s, legCol)
	local rLeg = mkLimb("RightLeg", Vector3.new(0.9, 1.95, 0.94) * s, legCol)

	mkJoint("Root", root, torso, CFrame.new(), CFrame.new())
	mkJoint("Neck", torso, head, CFrame.new(0, 1.0 * s, 0), CFrame.new(0, -0.61 * s, 0))
	mkJoint("LeftShoulder", torso, lArm, CFrame.new(-1.42 * s, 0.72 * s, 0), CFrame.new(0, 0.72 * s, 0))
	mkJoint("RightShoulder", torso, rArm, CFrame.new(1.42 * s, 0.72 * s, 0), CFrame.new(0, 0.72 * s, 0))
	mkJoint("LeftHip", torso, lLeg, CFrame.new(-0.5 * s, -1.0 * s, 0), CFrame.new(0, 0.975 * s, 0))
	mkJoint("RightHip", torso, rLeg, CFrame.new(0.5 * s, -1.0 * s, 0), CFrame.new(0, 0.975 * s, 0))

	torso.CFrame = root.CFrame; head.CFrame = torso.CFrame * CFrame.new(0, 1.61 * s, 0)
	lArm.CFrame = torso.CFrame * CFrame.new(-1.42 * s, 0, 0); rArm.CFrame = torso.CFrame * CFrame.new(1.42 * s, 0, 0)
	lLeg.CFrame = torso.CFrame * CFrame.new(-0.5 * s, -1.975 * s, 0); rLeg.CFrame = torso.CFrame * CFrame.new(0.5 * s, -1.975 * s, 0)

	local eyeCol = if defId == "Boss_BanditKing" then Color3.fromRGB(255, 42, 42) elseif defId == "Boss_SiegeCaptain" then Color3.fromRGB(255, 168, 38) elseif isMage then accent else Color3.fromRGB(22, 20, 24)
	local eyeMat = if isBossRig or isMage then Enum.Material.Neon else Enum.Material.SmoothPlastic
	weldProp(head, "EyeL", Vector3.new(0.2, 0.16, 0.08) * s, CFrame.new(-0.26 * s, 0.08 * s, -0.61 * s), eyeCol, eyeMat)
	weldProp(head, "EyeR", Vector3.new(0.2, 0.16, 0.08) * s, CFrame.new(0.26 * s, 0.08 * s, -0.61 * s), eyeCol, eyeMat)
	weldProp(lLeg, "BootL", Vector3.new(0.96, 0.65, 1.06) * s, CFrame.new(0, -0.66 * s, -0.05 * s), Color3.fromRGB(34, 28, 26))
	weldProp(rLeg, "BootR", Vector3.new(0.96, 0.65, 1.06) * s, CFrame.new(0, -0.66 * s, -0.05 * s), Color3.fromRGB(34, 28, 26))

	if defId == "BanditScout" then
		weldProp(torso, "ChestStrap", Vector3.new(0.32, 2.25, 1.08) * s, CFrame.Angles(0, 0, math.rad(32)), Color3.fromRGB(64, 42, 28))
		weldProp(head, "Bandana", Vector3.new(1.32, 0.34, 1.32) * s, CFrame.new(0, 0.36 * s, 0), Color3.fromRGB(178, 32, 32), Enum.Material.Fabric)
		weldProp(rArm, "AxeShaft", Vector3.new(0.18, 0.18, 2.6) * s, CFrame.new(0, -0.85 * s, -1.1 * s), Color3.fromRGB(96, 64, 38), Enum.Material.Wood)
		weldProp(rArm, "AxeHead", Vector3.new(0.14, 0.95, 0.78) * s, CFrame.new(0, -0.65 * s, -2.25 * s), Color3.fromRGB(168, 174, 182), Enum.Material.Metal)
	elseif defId == "BanditShield" then
		weldProp(torso, "PauldronL", Vector3.new(1.0, 0.8, 1.15) * s, CFrame.new(-1.35 * s, 0.78 * s, 0), Color3.fromRGB(82, 86, 94), Enum.Material.Metal)
		weldProp(torso, "PauldronR", Vector3.new(1.0, 0.8, 1.15) * s, CFrame.new(1.35 * s, 0.78 * s, 0), Color3.fromRGB(82, 86, 94), Enum.Material.Metal)
		weldProp(lArm, "RoundShield", Vector3.new(0.28, 2.35, 2.35) * s, CFrame.new(-0.55 * s, -0.1 * s, -0.45 * s), Color3.fromRGB(116, 78, 46), Enum.Material.Wood, Enum.PartType.Cylinder)
		weldProp(rArm, "AxeShaft", Vector3.new(0.2, 0.2, 2.8) * s, CFrame.new(0, -0.85 * s, -1.2 * s), Color3.fromRGB(86, 56, 34), Enum.Material.Wood)
		weldProp(rArm, "AxeBlade", Vector3.new(0.16, 1.15, 0.9) * s, CFrame.new(0, -0.62 * s, -2.4 * s), Color3.fromRGB(174, 180, 188), Enum.Material.Metal)
	elseif defId == "BanditBerserker" then
		weldProp(head, "HornL", Vector3.new(0.22, 0.75, 0.22) * s, CFrame.new(-0.55 * s, 0.65 * s, 0) * CFrame.Angles(0, 0, math.rad(28)), Color3.fromRGB(224, 214, 192))
		weldProp(head, "HornR", Vector3.new(0.22, 0.75, 0.22) * s, CFrame.new(0.55 * s, 0.65 * s, 0) * CFrame.Angles(0, 0, math.rad(-28)), Color3.fromRGB(224, 214, 192))
		weldProp(rArm, "CleaverR", Vector3.new(0.18, 1.1, 2.6) * s, CFrame.new(0, -0.82 * s, -1.5 * s), Color3.fromRGB(172, 178, 186), Enum.Material.Metal)
		weldProp(lArm, "CleaverL", Vector3.new(0.18, 1.1, 2.6) * s, CFrame.new(0, -0.82 * s, -1.5 * s), Color3.fromRGB(172, 178, 186), Enum.Material.Metal)
	elseif isMage then
		weldProp(head, "MageHoodTop", Vector3.new(1.52, 0.48, 1.56) * s, CFrame.new(0, 0.56 * s, 0.08 * s), torsoCol, Enum.Material.Fabric)
		weldProp(head, "MageHoodBack", Vector3.new(1.52, 1.35, 0.42) * s, CFrame.new(0, 0.06 * s, 0.68 * s), torsoCol, Enum.Material.Fabric)
		weldProp(torso, "MageMantle", Vector3.new(2.45, 0.65, 1.32) * s, CFrame.new(0, 0.78 * s, 0), accent:Lerp(torsoCol, 0.55), Enum.Material.Fabric)
		weldProp(torso, "RobeSkirt", Vector3.new(2.15, 1.35, 1.18) * s, CFrame.new(0, -1.35 * s, 0), torsoCol, Enum.Material.Fabric)
		weldProp(rArm, "StaffShaft", Vector3.new(0.22, 4.4, 0.22) * s, CFrame.new(0, -0.25 * s, -0.75 * s) * CFrame.Angles(math.rad(16), 0, 0), Color3.fromRGB(68, 46, 30), Enum.Material.Wood)
		local orb = weldProp(rArm, "StaffOrb", Vector3.new(0.88, 0.88, 0.88) * s, CFrame.new(0, 1.85 * s, -1.35 * s), accent, Enum.Material.Neon, Enum.PartType.Ball)
		local pl = Instance.new("PointLight"); pl.Color = accent; pl.Brightness = 1.8; pl.Range = 9; pl.Parent = orb
	elseif defId == "Boss_BanditKing" then
		weldProp(head, "IronCrown", Vector3.new(1.42, 0.36, 1.42) * s, CFrame.new(0, 0.56 * s, 0), Color3.fromRGB(64, 66, 74), Enum.Material.Metal)
		weldProp(head, "CrownHornL", Vector3.new(0.26, 0.95, 0.26) * s, CFrame.new(-0.72 * s, 0.92 * s, 0) * CFrame.Angles(0, 0, math.rad(32)), Color3.fromRGB(224, 212, 184))
		weldProp(head, "CrownHornR", Vector3.new(0.26, 0.95, 0.26) * s, CFrame.new(0.72 * s, 0.92 * s, 0) * CFrame.Angles(0, 0, math.rad(-32)), Color3.fromRGB(224, 212, 184))
		weldProp(torso, "BossPauldronL", Vector3.new(1.25, 0.95, 1.35) * s, CFrame.new(-1.55 * s, 0.85 * s, 0), Color3.fromRGB(56, 58, 66), Enum.Material.Metal)
		weldProp(torso, "BossPauldronR", Vector3.new(1.25, 0.95, 1.35) * s, CFrame.new(1.55 * s, 0.85 * s, 0), Color3.fromRGB(56, 58, 66), Enum.Material.Metal)
		weldProp(torso, "WarCape", Vector3.new(2.25, 2.95, 0.18) * s, CFrame.new(0, -0.35 * s, 0.68 * s) * CFrame.Angles(math.rad(12), 0, 0), Color3.fromRGB(168, 22, 30), Enum.Material.Fabric)
		weldProp(rArm, "BossAxeShaft", Vector3.new(0.28, 0.28, 4.4) * s, CFrame.new(0, -0.88 * s, -1.8 * s), Color3.fromRGB(56, 40, 32), Enum.Material.Wood)
		weldProp(rArm, "BossAxeBlade", Vector3.new(0.22, 1.75, 1.45) * s, CFrame.new(0, -0.68 * s, -3.55 * s), Color3.fromRGB(255, 58, 66), Enum.Material.Neon)
	elseif defId == "Boss_SiegeCaptain" then
		weldProp(head, "SiegeHelm", Vector3.new(1.48, 0.72, 1.48) * s, CFrame.new(0, 0.42 * s, 0), Color3.fromRGB(82, 68, 56), Enum.Material.Metal)
		weldProp(head, "HelmCrest", Vector3.new(0.26, 0.92, 1.35) * s, CFrame.new(0, 0.92 * s, 0), Color3.fromRGB(245, 118, 32), Enum.Material.Neon)
		weldProp(torso, "SiegePauldronL", Vector3.new(1.38, 1.05, 1.42) * s, CFrame.new(-1.58 * s, 0.86 * s, 0), Color3.fromRGB(98, 72, 52), Enum.Material.Metal)
		weldProp(torso, "SiegePauldronR", Vector3.new(1.38, 1.05, 1.42) * s, CFrame.new(1.58 * s, 0.86 * s, 0), Color3.fromRGB(98, 72, 52), Enum.Material.Metal)
		weldProp(torso, "SiegeCape", Vector3.new(2.35, 3.05, 0.18) * s, CFrame.new(0, -0.35 * s, 0.68 * s) * CFrame.Angles(math.rad(12), 0, 0), Color3.fromRGB(196, 74, 24), Enum.Material.Fabric)
		weldProp(lArm, "SiegeTowerShield", Vector3.new(0.36, 3.1, 2.2) * s, CFrame.new(-0.62 * s, -0.25 * s, -0.45 * s), Color3.fromRGB(76, 62, 52), Enum.Material.Metal)
		weldProp(rArm, "WarhammerShaft", Vector3.new(0.30, 0.30, 4.6) * s, CFrame.new(0, -0.88 * s, -1.9 * s), Color3.fromRGB(64, 44, 28), Enum.Material.Wood)
		weldProp(rArm, "WarhammerHead", Vector3.new(1.55, 1.25, 1.15) * s, CFrame.new(0, -0.78 * s, -3.75 * s), Color3.fromRGB(255, 134, 34), Enum.Material.Neon)
	elseif defId == "Boss_BanditKing_Ch1Final" then
		weldProp(head, "ImperialCrown", Vector3.new(1.52, 0.45, 1.52) * s, CFrame.new(0, 0.58 * s, 0), Color3.fromRGB(242, 188, 56), Enum.Material.Metal)
		weldProp(head, "CrownGem", Vector3.new(0.34, 0.46, 0.24) * s, CFrame.new(0, 0.64 * s, -0.78 * s), Color3.fromRGB(255, 42, 42), Enum.Material.Neon)
		weldProp(head, "CrownHornL", Vector3.new(0.30, 1.15, 0.30) * s, CFrame.new(-0.78 * s, 1.02 * s, 0) * CFrame.Angles(0, 0, math.rad(34)), Color3.fromRGB(240, 224, 192))
		weldProp(head, "CrownHornR", Vector3.new(0.30, 1.15, 0.30) * s, CFrame.new(0.78 * s, 1.02 * s, 0) * CFrame.Angles(0, 0, math.rad(-34)), Color3.fromRGB(240, 224, 192))
		weldProp(torso, "KingPauldronL", Vector3.new(1.45, 1.05, 1.48) * s, CFrame.new(-1.62 * s, 0.90 * s, 0), Color3.fromRGB(48, 38, 42), Enum.Material.Metal)
		weldProp(torso, "KingPauldronR", Vector3.new(1.45, 1.05, 1.48) * s, CFrame.new(1.62 * s, 0.90 * s, 0), Color3.fromRGB(48, 38, 42), Enum.Material.Metal)
		weldProp(torso, "KingCape", Vector3.new(2.55, 3.25, 0.22) * s, CFrame.new(0, -0.38 * s, 0.72 * s) * CFrame.Angles(math.rad(14), 0, 0), Color3.fromRGB(192, 20, 28), Enum.Material.Fabric)
		weldProp(rArm, "KingGreataxeShaft", Vector3.new(0.32, 0.32, 5.0) * s, CFrame.new(0, -0.88 * s, -2.0 * s), Color3.fromRGB(44, 34, 30), Enum.Material.Wood)
		local axeBlade = weldProp(rArm, "KingGreataxeBlade", Vector3.new(0.26, 2.05, 1.65) * s, CFrame.new(0, -0.68 * s, -4.0 * s), Color3.fromRGB(255, 42, 42), Enum.Material.Neon)
		local bpl = Instance.new("PointLight"); bpl.Color = Color3.fromRGB(255, 58, 42); bpl.Brightness = 2.4; bpl.Range = 16; bpl.Shadows = false; bpl.Parent = axeBlade
	end

	m.Parent = mapHandles.DynamicFolder
	local ry = groundModelToFloorY(m, floorPos, FLOOR_TOP_Y, facingPos)
	local hf, ef = attachUnitHUDAndShadow(m, root, name, team, stars, scale, ry)
	return m, hf, ef, ry
end

local function tryCloneRealUnitModel(uid: string, spec: DeployedAllySpec, floorPos: Vector3, facingPos: Vector3): (Model?, Frame?, Frame?, number)
	local unitsF = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Units")
	local tmpl = if unitsF then unitsF:FindFirstChild(spec.UnitId) else nil
	if not (tmpl and tmpl:IsA("Model")) then return nil, nil, nil, 2.75 end
	local ok, cloned = pcall(function() return tmpl:Clone() end)
	if not ok or not cloned or not cloned:IsA("Model") then return nil, nil, nil, 2.75 end

	local styleStr = if spec.Range >= 3 then "Ranged" else "Martial"
	local uidLow = string.lower(spec.UnitId)
	if string.find(uidLow, "zoro") or string.find(uidLow, "trunks") or string.find(uidLow, "shanks") or string.find(uidLow, "roger") or string.find(uidLow, "law") or string.find(uidLow, "yuta") or string.find(uidLow, "miwa") or string.find(uidLow, "toji") or string.find(uidLow, "tanjiro") or string.find(uidLow, "ichigo") or string.find(uidLow, "nanami") or string.find(uidLow, "kaido") then
		styleStr = "Blade"
	end
	cloned.Name = uid; cloned:SetAttribute("UnitUid", uid); cloned:SetAttribute("Team", "Ally")
	cloned:SetAttribute("DefId", spec.SlotKey); cloned:SetAttribute("UnitId", spec.UnitId); cloned:SetAttribute("UnitTemplateId", spec.UnitId)
	cloned:SetAttribute("IsImmortal", spec.IsImmortal == true)
	cloned:SetAttribute("AnimState", "Idle"); cloned:SetAttribute("AttackStyle", styleStr)
	cloned:SetAttribute("AttackNonce", 0); cloned:SetAttribute("AttackSeq", 0); cloned:SetAttribute("HitNonce", 0)

	local root = cloned:FindFirstChild("HumanoidRootPart") or cloned.PrimaryPart or cloned:FindFirstChildWhichIsA("BasePart", true)
	if not (root and root:IsA("BasePart")) then cloned:Destroy(); return nil, nil, nil, 2.75 end
	cloned.PrimaryPart = root; root.PivotOffset = CFrame.identity
	if root.Name == "HumanoidRootPart" then root.Transparency = 1 end

	local animScr = cloned:FindFirstChild("Animate"); if animScr then animScr:Destroy() end
	local hum = cloned:FindFirstChildOfClass("Humanoid")
	if hum then
		local animator = hum:FindFirstChildOfClass("Animator")
		if animator then
			for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do pcall(function() tr:Stop(0) end) end
			animator:Destroy()
		end
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None; hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.AutoRotate = false; hum.WalkSpeed = 0; hum.JumpPower = 0; hum.PlatformStand = true
		for _, st in ipairs({
			Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.GettingUp,
			Enum.HumanoidStateType.Seated, Enum.HumanoidStateType.Swimming, Enum.HumanoidStateType.Climbing,
			Enum.HumanoidStateType.Dead, Enum.HumanoidStateType.Physics,
		}) do
			pcall(function() hum:SetStateEnabled(st, false) end)
		end
	end
	-- 1) Pre-parenting deterministic lock: anchor ALL parts, zero velocities & transforms BEFORE parenting to Workspace
	for _, d in ipairs(cloned:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("BillboardGui") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			local isR = (d == root)
			d.Anchored = true
			d.Massless = not isR
			d.CanCollide = false
			d.CanQuery = isR
			d.CanTouch = false
			d.AssemblyLinearVelocity = Vector3.zero
			d.AssemblyAngularVelocity = Vector3.zero
		elseif d:IsA("Motor6D") then
			d.Enabled = true
			d.Transform = CFrame.identity
		elseif d:IsA("RigidConstraint") or d:IsA("Weld") or d:IsA("WeldConstraint") then
			d.Enabled = true
		elseif d:IsA("AnimationConstraint") then
			d.IsKinematic = true
			d.Enabled = true
			d.Transform = CFrame.identity
		end
	end

	if hum then
		pcall(function() hum:BuildRigFromAttachments() end)
	end

	-- Snap & verify every Accessory Handle while still anchored & unparented (respecting RigidConstraint Layered Clothing)
	local headLimb = cloned:FindFirstChild("Head")
	local torsoLimb = cloned:FindFirstChild("UpperTorso") or cloned:FindFirstChild("Torso") or root
	for _, acc in ipairs(cloned:GetDescendants()) do
		if acc:IsA("Accessory") then
			local handle = acc:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				handle.Anchored = true
				handle.Massless = true
				handle.CanCollide = false
				handle.CanQuery = false
				handle.CanTouch = false
				handle.AssemblyLinearVelocity = Vector3.zero
				handle.AssemblyAngularVelocity = Vector3.zero
				local rc = handle:FindFirstChildWhichIsA("RigidConstraint") or acc:FindFirstChildWhichIsA("RigidConstraint", true)
				local accWeld = handle:FindFirstChild("AccessoryWeld") or handle:FindFirstChildWhichIsA("Weld")
				if rc and rc:IsA("RigidConstraint") and rc.Attachment0 and rc.Attachment1 and rc.Attachment0.Parent and rc.Attachment1.Parent then
					rc.Enabled = true
					local a0, a1 = rc.Attachment0, rc.Attachment1
					if a1:IsDescendantOf(handle) then
						handle.CFrame = a0.WorldCFrame * a1.CFrame:Inverse()
					elseif a0:IsDescendantOf(handle) then
						handle.CFrame = a1.WorldCFrame * a0.CFrame:Inverse()
					end
				elseif accWeld and accWeld:IsA("Weld") and accWeld.Part0 and accWeld.Part1 then
					accWeld.Enabled = true
					if accWeld.Part1 == handle then
						handle.CFrame = accWeld.Part0.CFrame * accWeld.C0 * accWeld.C1:Inverse()
					elseif accWeld.Part0 == handle then
						handle.CFrame = accWeld.Part1.CFrame * accWeld.C1 * accWeld.C0:Inverse()
					end
				else
					local matchedHost: BasePart? = nil
					local handleAtt = handle:FindFirstChildWhichIsA("Attachment")
					if handleAtt then
						for _, limb in ipairs({ headLimb, torsoLimb, root }) do
							if limb and limb:IsA("BasePart") then
								local hostAtt = limb:FindFirstChild(handleAtt.Name)
								if hostAtt and hostAtt:IsA("Attachment") then
									handle.CFrame = hostAtt.WorldCFrame * handleAtt.CFrame:Inverse()
									matchedHost = limb
									break
								end
							end
						end
					end
					local host: BasePart = matchedHost or (if acc.AccessoryType == Enum.AccessoryType.Hat or acc.AccessoryType == Enum.AccessoryType.Hair or acc.AccessoryType == Enum.AccessoryType.Face then (if headLimb and headLimb:IsA("BasePart") then headLimb else root) else (if torsoLimb and torsoLimb:IsA("BasePart") then torsoLimb else root))
					local bw = Instance.new("WeldConstraint")
					bw.Name = "ProtoBackupAccessoryWeld"
					bw.Part0 = host
					bw.Part1 = handle
					bw.Enabled = true
					bw.Parent = handle
				end
				-- Lock any extra child parts inside the Accessory directly to Handle
				for _, sub in ipairs(acc:GetDescendants()) do
					if sub:IsA("BasePart") and sub ~= handle then
						sub.Anchored = true
						sub.Massless = true
						sub.CanCollide = false
						sub.CanQuery = false
						sub.CanTouch = false
						if not sub:FindFirstChildWhichIsA("WeldConstraint") and not sub:FindFirstChildWhichIsA("Weld") and not sub:FindFirstChildWhichIsA("RigidConstraint") then
							local sw = Instance.new("WeldConstraint"); sw.Name = "ProtoAccessorySubWeld"; sw.Part0 = handle; sw.Part1 = sub; sw.Enabled = true; sw.Parent = sub
						end
					end
				end
			end
		end
	end

	-- Exact grounded pivot at target MAP_ORIGIN grid cell BEFORE parenting to Workspace so clients never see a single drifted frame
	local ry = groundModelToFloorY(cloned, floorPos, FLOOR_TOP_Y, facingPos)

	-- 2) Parent assembled, grounded rig to Workspace
	cloned.Parent = mapHandles.DynamicFolder

	-- Refine exact foot-to-floor grounding once parented
	ry = groundModelToFloorY(cloned, floorPos, FLOOR_TOP_Y, facingPos)

	-- 3) Post-parenting loose-part audit (skipping parts joined via RigidConstraint, Weld, WeldConstraint, or Motor6D)
	local connectedSet: { [BasePart]: boolean } = { [root] = true }
	for _, cp in ipairs(root:GetConnectedParts(true)) do connectedSet[cp] = true end
	local constrainedParts: { [BasePart]: boolean } = {}
	for _, desc in ipairs(cloned:GetDescendants()) do
		if desc:IsA("RigidConstraint") then
			desc.Enabled = true
			if desc.Attachment0 and desc.Attachment0.Parent and desc.Attachment0.Parent:IsA("BasePart") then constrainedParts[desc.Attachment0.Parent] = true end
			if desc.Attachment1 and desc.Attachment1.Parent and desc.Attachment1.Parent:IsA("BasePart") then constrainedParts[desc.Attachment1.Parent] = true end
		elseif desc:IsA("Weld") or desc:IsA("WeldConstraint") or desc:IsA("Motor6D") then
			desc.Enabled = true
			if desc.Part0 then constrainedParts[desc.Part0] = true end
			if desc.Part1 then constrainedParts[desc.Part1] = true end
		end
	end
	for _, d in ipairs(cloned:GetDescendants()) do
		if d:IsA("BasePart") and not connectedSet[d] and not constrainedParts[d] and d.Name ~= "ContactShadow" and d.Name ~= "FootDisc" then
			local nm = string.lower(d.Name)
			local host: BasePart = if string.find(nm, "head") or string.find(nm, "hair") or string.find(nm, "hat") or string.find(nm, "mask") then (if headLimb and headLimb:IsA("BasePart") then headLimb else root) else (if torsoLimb and torsoLimb:IsA("BasePart") then torsoLimb else root)
			local lw = Instance.new("WeldConstraint"); lw.Name = "ProtoLockLoosePart"; lw.Part0 = host; lw.Part1 = d; lw.Enabled = true; lw.Parent = d
		end
	end

	-- Finally release non-root anchors cleanly with zero velocity on every BasePart
	for _, d in ipairs(cloned:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = (d == root)
			d.AssemblyLinearVelocity = Vector3.zero
			d.AssemblyAngularVelocity = Vector3.zero
		end
	end
	task.defer(function()
		if not cloned.Parent then return end
		for _, d in ipairs(cloned:GetDescendants()) do
			if d:IsA("BasePart") then
				d.AssemblyLinearVelocity = Vector3.zero
				d.AssemblyAngularVelocity = Vector3.zero
			end
		end
	end)

	local hf, ef = attachUnitHUDAndShadow(cloned, root, spec.Name, "Ally", spec.Stars, 1.0, ry)
	return cloned, hf, ef, ry
end

local function updateUnitVisuals(u: UnitRuntime)
	if u.HPFill then u.HPFill.Size = UDim2.fromScale(math.clamp(u.HP / math.max(1, u.MaxHP), 0, 1), 1) end
	if u.EnergyFill then
		local r = math.clamp(u.Energy / math.max(1, u.MaxEnergy), 0, 1)
		u.EnergyFill.Size = UDim2.fromScale(r, 1)
		u.EnergyFill.BackgroundColor3 = if r >= 0.85 then Color3.fromRGB(250, 204, 21) else Color3.fromRGB(56, 189, 248)
	end
end

local function clearUnits() for _, u in ipairs(units) do if u.Model then u.Model:Destroy() end end table.clear(units); table.clear(cellOccupancy) end
local function clearGroundDrops() for _, d in ipairs(groundDrops) do if d.Model then d.Model:Destroy() end end table.clear(groundDrops) end

local function spawnAllyUnit(spec: DeployedAllySpec, col: number, row: number)
	local uid = nextUid("Ally_" .. spec.UnitId)
	col, row = findNearestFreeCell(col, row, "Ally", uid)
	local maxHP = if hasBuff("AegisBlessing") then math.floor(spec.MaxHP * 1.4 + 0.5) else spec.MaxHP
	local hp = if spec.IsImmortal then maxHP else math.min(maxHP, allyCarryoverHP[spec.SlotKey] or maxHP)
	if hp <= 0 then hp = math.floor(maxHP * 0.5) end
	local wPos = unitWorldFloorPos(col, row); local lookE = wPos + Vector3.new(10, 0, 0)
	local m, hf, ef, ry = tryCloneRealUnitModel(uid, spec, wPos, lookE)
	if not m or not hf then
		m, hf, ef, ry = buildArticulatedRig(uid, spec.UnitId, spec.Name, "Ally", spec.Stars, 1.0, spec.AccentColor, wPos, lookE)
		if m then m:SetAttribute("IsImmortal", spec.IsImmortal == true) end
	end
	local u: UnitRuntime = {
		Uid = uid, DefId = spec.SlotKey, UnitId = spec.UnitId, Team = "Ally", Name = spec.Name, Rarity = spec.Rarity, Stars = spec.Stars, Level = spec.Level,
		Col = col, Row = row, WorldPos = wPos, TargetPos = wPos, FacingPos = lookE, HP = hp, MaxHP = maxHP, Shield = 0, ShieldUntil = 0,
		ATK = spec.ATK, AtkBonusUntil = 0, Range = spec.Range, AtkInterval = spec.AtkInterval, MoveSpeed = spec.MoveSpeed,
		AttackTimer = 0.2, MoveTimer = 0, LungeAlpha = 0, StunnedUntil = 0, BurnUntil = 0, BurnDps = 0, BurnTickAccum = 0,
		FrozenUntil = 0, VulnerableMult = 1.0, StatusCastType = nil, StatusCastTimer = 0, StatusCastInterval = 0,
		Scale = 1.0, RootYOffset = ry, Energy = 45, MaxEnergy = spec.MaxEnergy, EnergyPerHit = spec.EnergyPerHit,
		UltName = spec.UltName, UltMult = spec.UltMult, UltShape = spec.UltShape, SplashRadius = spec.SplashRadius,
		IsBoss = false, BossState = "Normal", PrimaryColor = spec.PrimaryColor, AccentColor = spec.AccentColor,
		Model = m, HPFill = hf, EnergyFill = ef, LastAnimState = "Idle",
		IsImmortal = spec.IsImmortal == true, LastImmortalPopupAt = 0,
		SkillTarget = spec.SkillTarget, SkillAoERadiusCells = spec.SkillAoERadiusCells,
		SkillStunSec = spec.SkillStunSec, SkillHealPercent = spec.SkillHealPercent, SkillSelfHealOnly = spec.SkillSelfHealOnly,
		SkillBleedPercent = spec.SkillBleedPercent, SkillBleedSec = spec.SkillBleedSec,
		SkillBurnDps = spec.SkillBurnDps, SkillBurnSec = spec.SkillBurnSec,
	}
	updateUnitVisuals(u); table.insert(units, u); cellOccupancy[cellKey(col, row)] = uid
end

local function spawnEnemyUnit(defId: string, col: number, row: number)
	local def = ProtoConfig.Enemies[defId]; if not def then return end
	local uid = nextUid("Enemy_" .. defId); col, row = findNearestFreeCell(col, row, nil, uid)
	local wPos = unitWorldFloorPos(col, row); local lookW = wPos + Vector3.new(-10, 0, 0)
	local m, hf, _, ry = buildArticulatedRig(uid, def.Id, def.Name, "Enemy", 0, def.Scale, def.AccentColor, wPos, lookW)
	local u: UnitRuntime = {
		Uid = uid, DefId = def.Id, UnitId = def.Id, Team = "Enemy", Name = def.Name, Rarity = "R", Stars = 0, Level = 1, Col = col, Row = row,
		WorldPos = wPos, TargetPos = wPos, FacingPos = lookW, HP = def.MaxHP, MaxHP = def.MaxHP, Shield = 0, ShieldUntil = 0,
		ATK = def.ATK, AtkBonusUntil = 0, Range = def.Range, AtkInterval = def.AtkInterval, MoveSpeed = def.MoveSpeed,
		AttackTimer = 0.35, MoveTimer = 0, LungeAlpha = 0, StunnedUntil = 0, BurnUntil = 0, BurnDps = 0, BurnTickAccum = 0,
		FrozenUntil = 0, VulnerableMult = 1.0, StatusCastType = def.StatusCastType, StatusCastTimer = if def.StatusCastInterval then 4.5 else 0,
		StatusCastInterval = def.StatusCastInterval or 10.5, Scale = def.Scale, RootYOffset = ry, Energy = 0, MaxEnergy = 100, EnergyPerHit = 0,
		UltMult = 1, IsBoss = def.IsBoss == true, BossState = "Normal", PrimaryColor = def.AccentColor, AccentColor = def.AccentColor,
		Model = m, HPFill = hf, EnergyFill = nil, LastAnimState = "Idle",
		IsImmortal = false, LastImmortalPopupAt = 0, SkillTarget = "Single", SkillAoERadiusCells = 0,
	}
	updateUnitVisuals(u); table.insert(units, u); cellOccupancy[cellKey(col, row)] = uid
end

local function pickupDropById(dropRuntimeId: string, _player: Player)
	local now = os.clock()
	for i = #groundDrops, 1, -1 do
		local d = groundDrops[i]
		if d.Id == dropRuntimeId then
			if #playerHotbar < ProtoConfig.MAX_HOTBAR_SLOTS then
				table.insert(playerHotbar, d.DropId)
				d.Model:Destroy(); table.remove(groundDrops, i); syncHotbarToAll()
				local def = ProtoConfig.BattleDrops[d.DropId]
				if def then broadcastBanner(string.format("NHẶT [%s] vào Túi [%d/3] — Nhấn [%d] để ngắm ném!", def.Name, #playerHotbar, #playerHotbar), "Success") end
				if tutorialEnabled and not tutorialCompletedSteps[7] and elementalTutIndex >= 1 and elementalTutIndex <= #elementalTutQueue then
					local expectedDropId = elementalTutQueue[elementalTutIndex]
					if d.DropId == expectedDropId and elementalTutStage == "Pickup" then
						elementalTutSlotIndex = #playerHotbar
						elementalTutStage = "Use"
						setTutorialStep(7, true, "Use_" .. expectedDropId)
						ProtoGridEngine.PushStateToAll()
					end
				end
			elseif now >= fullHotbarHintUntil then
				fullHotbarHintUntil = now + 2.5; broadcastBanner("TÚI ĐẦY (3/3)! Nhấn [1]/[2]/[3] để ném!", "Warning")
			end
			break
		end
	end
end

local function pickSmartDropId(now: number): string
	local needed: string? = nil
	for _, u in ipairs(units) do
		if u.Team == "Ally" and u.HP > 0 then
			if now < u.FrozenUntil then needed = "FireBomb"; break
			elseif now < u.BurnUntil then needed = "FrostBomb"; break
			elseif now < u.StunnedUntil then needed = "EnergyOrb"; break end
		end
	end
	if needed then
		local hasIt = false
		for _, id in ipairs(playerHotbar) do if id == needed then hasIt = true; break end end
		for _, gd in ipairs(groundDrops) do if gd.DropId == needed then hasIt = true; break end end
		if not hasIt and math.random() <= 0.75 then return needed end
	end
	local pool = if currentFloor == 3 then ProtoConfig.FLOOR3_DROP_POOL elseif currentFloor == 2 then ProtoConfig.FLOOR2_DROP_POOL else ProtoConfig.FLOOR1_DROP_POOL
	return pool[math.random(1, #pool)]
end

local function spawnBattleDrop(preferredPos: Vector3?, forceDropId: string?)
	if #groundDrops >= ProtoConfig.DROP_MAX_ON_GROUND then return end
	local now = os.clock(); local dropId = forceDropId or pickSmartDropId(now)
	local def = ProtoConfig.BattleDrops[dropId]; if not def then return end
	local pos = preferredPos or ProtoConfig.DROP_CORRIDOR_POINTS[math.random(1, #ProtoConfig.DROP_CORRIDOR_POINTS)]
	local dropUid = nextUid("Drop_" .. dropId); local m = Instance.new("Model"); m.Name = dropUid; m:SetAttribute("DropId", dropId)
	local col = def.Color

	local ringPivot = Instance.new("Part"); ringPivot.Name = "RingPivot"; ringPivot.Size = Vector3.new(0.2, 0.1, 0.2)
	ringPivot.Position = Vector3.new(pos.X, FLOOR_TOP_Y + 0.08, pos.Z); ringPivot.Transparency = 1; ringPivot.Anchored = true; ringPivot.CanCollide = false; ringPivot.CanQuery = false; ringPivot.Parent = m
	local function addRingSegs(count: number, rad: number, thick: number, trans: number)
		local segLen = (2 * math.pi * rad / count) * 0.82
		for si = 1, count do
			local a = (si / count) * math.pi * 2
			local sp = Instance.new("Part"); sp.Name = "RuneSeg"; sp.Size = Vector3.new(segLen, 0.08, thick)
			sp.Color = col; sp.Material = Enum.Material.Neon; sp.Transparency = trans
			sp.Anchored = false; sp.Massless = true; sp.CanCollide = false; sp.CanQuery = false; sp.CastShadow = false
			sp.CFrame = CFrame.new(pos.X + math.cos(a) * rad, FLOOR_TOP_Y + 0.08, pos.Z + math.sin(a) * rad) * CFrame.Angles(0, -a + math.pi * 0.5, 0); sp.Parent = m
			local w = Instance.new("WeldConstraint"); w.Part0 = ringPivot; w.Part1 = sp; w.Parent = sp
		end
	end
	addRingSegs(16, 3.2, 0.24, 0.12); addRingSegs(12, 2.35, 0.16, 0.28)

	local pillar = Instance.new("Part"); pillar.Name = "LightPillar"; pillar.Shape = Enum.PartType.Cylinder
	pillar.Size = Vector3.new(26, 2.8, 2.8); pillar.Color = col; pillar.Material = Enum.Material.Neon; pillar.Transparency = 0.80
	pillar.Anchored = true; pillar.CanCollide = false; pillar.CanQuery = false; pillar.CastShadow = false
	pillar.CFrame = CFrame.new(pos.X, FLOOR_TOP_Y + 13.0, pos.Z) * CFrame.Angles(0, 0, math.rad(90)); pillar.Parent = m

	local core = Instance.new("Part"); core.Name = "DropCore"; core.Anchored = true; core.CanCollide = false; core.CanQuery = false; core.CastShadow = false
	core.Position = Vector3.new(pos.X, FLOOR_TOP_Y + 2.8, pos.Z); core.Parent = m; m.PrimaryPart = core
	local function addShard(nm: string, sz: Vector3, lCF: CFrame, sCol: Color3, mat: Enum.Material, shp: Enum.PartType?, trans: number?)
		local p = Instance.new("Part"); p.Name = nm; p.Size = sz; if shp then p.Shape = shp end
		p.Color = sCol; p.Material = mat; p.Transparency = trans or 0; p.Anchored = false; p.Massless = true; p.CanCollide = false; p.CanQuery = false; p.CastShadow = false
		p.CFrame = core.CFrame * lCF; p.Parent = m
		local w = Instance.new("WeldConstraint"); w.Part0 = core; w.Part1 = p; w.Parent = p
	end
	if dropId == "FireBomb" then
		core.Shape = Enum.PartType.Ball; core.Size = Vector3.new(1.55, 1.55, 1.55); core.Color = Color3.fromRGB(255, 242, 130); core.Material = Enum.Material.Neon
		addShard("FireShell", Vector3.new(2.2, 2.2, 2.2), CFrame.identity, Color3.fromRGB(255, 108, 24), Enum.Material.Neon, Enum.PartType.Ball, 0.38)
	elseif dropId == "FrostBomb" then
		core.Shape = Enum.PartType.Block; core.Size = Vector3.new(0.85, 2.25, 0.85); core.Color = Color3.fromRGB(190, 245, 255); core.Material = Enum.Material.Neon
		for ci = 1, 6 do
			local a = (ci / 6) * math.pi * 2
			addShard("IceShard_" .. tostring(ci), Vector3.new(0.45, 1.55 + (ci % 2) * 0.45, 0.45), CFrame.new(math.cos(a) * 0.62, -0.1, math.sin(a) * 0.62) * CFrame.Angles(math.sin(a) * 0.45, a, -math.cos(a) * 0.45), Color3.fromRGB(88, 214, 255), Enum.Material.Glass, nil, 0.22)
		end
	elseif dropId == "ThunderScroll" then
		core.Shape = Enum.PartType.Cylinder; core.Size = Vector3.new(2.1, 0.85, 0.85); core.Color = Color3.fromRGB(255, 224, 72); core.Material = Enum.Material.Neon
		addShard("ScrollBand", Vector3.new(0.45, 0.96, 0.96), CFrame.identity, Color3.fromRGB(168, 42, 42), Enum.Material.Fabric, Enum.PartType.Cylinder, 0)
		addShard("BoltA", Vector3.new(0.32, 1.85, 0.32), CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0, math.rad(28)), Color3.fromRGB(255, 252, 184), Enum.Material.Neon, nil, 0.08)
	elseif dropId == "VortexOrb" then
		core.Shape = Enum.PartType.Ball; core.Size = Vector3.new(1.55, 1.55, 1.55); core.Color = Color3.fromRGB(48, 18, 92); core.Material = Enum.Material.Neon
		addShard("VortexRingA", Vector3.new(0.18, 2.55, 2.55), CFrame.Angles(math.rad(35), 0, math.rad(90)), Color3.fromRGB(186, 112, 255), Enum.Material.Neon, Enum.PartType.Cylinder, 0.22)
		addShard("VortexRingB", Vector3.new(0.18, 2.35, 2.35), CFrame.Angles(math.rad(-35), math.rad(45), math.rad(90)), Color3.fromRGB(122, 72, 255), Enum.Material.Neon, Enum.PartType.Cylinder, 0.30)
	else
		core.Shape = Enum.PartType.Block; core.Size = Vector3.new(1.25, 2.15, 1.25); core.Color = Color3.fromRGB(112, 255, 162); core.Material = Enum.Material.Neon
		addShard("HealCrossH", Vector3.new(1.9, 0.55, 0.55), CFrame.identity, Color3.fromRGB(220, 255, 232), Enum.Material.Neon, nil, 0.05)
		addShard("HealCrossV", Vector3.new(0.55, 1.9, 0.55), CFrame.identity, Color3.fromRGB(220, 255, 232), Enum.Material.Neon, nil, 0.05)
	end

	local pl = Instance.new("PointLight"); pl.Color = col; pl.Brightness = 2.6; pl.Range = 14; pl.Parent = core
	local pe = Instance.new("ParticleEmitter"); pe.Color = ColorSequence.new(Color3.new(1, 1, 1), col)
	pe.Size = NumberSequence.new(0.42, 0.05); pe.LightEmission = 0.92; pe.Lifetime = NumberRange.new(0.6, 1.15); pe.Rate = 20; pe.Speed = NumberRange.new(2.2, 4.8); pe.SpreadAngle = Vector2.new(42, 42); pe.Parent = core

	local bb = Instance.new("BillboardGui"); bb.Name = "DropLabel"; bb.Size = UDim2.fromOffset(108, 46); bb.StudsOffset = Vector3.new(0, 2.6, 0); bb.AlwaysOnTop = true; bb.MaxDistance = 75; bb.Parent = core
	local pill = Instance.new("Frame"); pill.Size = UDim2.fromScale(1, 1); pill.BackgroundColor3 = Color3.fromRGB(16, 20, 28); pill.BackgroundTransparency = 0.14; pill.BorderSizePixel = 0; pill.Parent = bb
	local cr = Instance.new("UICorner"); cr.CornerRadius = UDim.new(0, 8); cr.Parent = pill
	local st = Instance.new("UIStroke"); st.Color = col; st.Thickness = 1.8; st.Parent = pill
	local glyph = if dropId == "FireBomb" then "🔥 " elseif dropId == "FrostBomb" then "❄ " elseif dropId == "ThunderScroll" then "⚡ " elseif dropId == "VortexOrb" then "🌀 " else "✚ "
	local t1 = Instance.new("TextLabel"); t1.Position = UDim2.fromOffset(2, 3); t1.Size = UDim2.new(1, -4, 0, 22); t1.BackgroundTransparency = 1; t1.FontFace = Font.fromEnum(Enum.Font.GothamBlack); t1.TextSize = 14; t1.TextColor3 = col; t1.Text = glyph .. def.Name; t1.Parent = pill
	local t2 = Instance.new("TextLabel"); t2.Position = UDim2.fromOffset(2, 24); t2.Size = UDim2.new(1, -4, 0, 18); t2.BackgroundTransparency = 1; t2.FontFace = Font.fromEnum(Enum.Font.GothamBold); t2.TextSize = 12; t2.TextColor3 = Color3.new(1, 1, 1); t2.Text = "[E]"; t2.Parent = pill

	local prompt = Instance.new("ProximityPrompt"); prompt.ActionText = "Nhặt " .. def.Name; prompt.ObjectText = def.Name; prompt.KeyboardKeyCode = Enum.KeyCode.E; prompt.MaxActivationDistance = 9; prompt.HoldDuration = 0; prompt.RequiresLineOfSight = false; prompt.Parent = core
	prompt.Triggered:Connect(function(plr: Player) pickupDropById(dropUid, plr) end)

	m.Parent = mapHandles.DynamicFolder
	table.insert(groundDrops, { Id = dropUid, DropId = dropId, WorldPos = pos, Model = m, CorePart = core, RingPivot = ringPivot, DespawnAt = now + ProtoConfig.DROP_DESPAWN_SECONDS, SpinAngle = math.random() * 6.28 })
end

local function resetDefaultLayout() table.clear(allyLayout); for _, s in ipairs(deployedRoster) do allyLayout[s.SlotKey] = { Col = s.DefaultCol, Row = s.DefaultRow } end end
local function resetBossScheduler() bossSpecialToken += 1; bossSpecialBusy = false; bossNextSpecialType = "Shockwave"; bossNextSpecialAt = os.clock() + ProtoConfig.BOSS_FIRST_SHOCKWAVE_DELAY; bossFirstSlamTriggered = false end

local function setupRound(roundNum: number, resetAlliesHP: boolean)
	currentRound = roundNum; phase = "Prep"; clearUnits(); clearGroundDrops(); table.clear(shockwaves); activeQTE = nil
	if resetAlliesHP then table.clear(allyCarryoverHP) end
	local isFloor2RestHeal = (currentFloor == 2 and not resetAlliesHP and roundNum > 1)
	if isFloor2RestHeal then
		for _, spec in ipairs(deployedRoster) do
			local savedHP = allyCarryoverHP[spec.SlotKey]
			if savedHP and savedHP > 0 then
				local maxHP = if hasBuff("AegisBlessing") then math.floor(spec.MaxHP * 1.4 + 0.5) else spec.MaxHP
				allyCarryoverHP[spec.SlotKey] = math.min(maxHP, math.floor(savedHP + maxHP * ProtoConfig.FLOOR2_BETWEEN_WAVE_HEAL_PCT + 0.5))
			end
		end
	end
	for _, spec in ipairs(deployedRoster) do
		local slot = allyLayout[spec.SlotKey] or { Col = spec.DefaultCol, Row = spec.DefaultRow }
		spawnAllyUnit(spec, slot.Col, slot.Row)
	end
	if isFloor2RestHeal then
		for _, u in ipairs(units) do
			if u.Team == "Ally" and u.HP > 0 then
				broadcastVFX("AllyCleanse", { Kind = "Heal", Position = u.WorldPos + Vector3.new(0, 2.8, 0), TargetUid = u.Uid, Text = "+10% HP!", Color = Color3.fromRGB(72, 238, 124) })
			end
		end
	end
	local rDef = getFloorRounds()[roundNum]
	local spawnList = rDef.Enemies
	local removedEscorts = 0
	if currentFloor == 3 and roundNum >= 2 and burnedCount > 0 then
		local nonBossIndices: { number } = {}
		for idx, sp in ipairs(rDef.Enemies) do
			local ed = ProtoConfig.Enemies[sp.EnemyId]
			if ed and not ed.IsBoss then table.insert(nonBossIndices, idx) end
		end
		local dropCount = math.min(burnedCount, math.max(0, #nonBossIndices - 2))
		local skipSet: { [number]: boolean } = {}
		for k = 1, dropCount do
			skipSet[nonBossIndices[#nonBossIndices - k + 1]] = true
			removedEscorts += 1
		end
		local filtered: { ProtoConfig.EnemySpawn } = {}
		for idx, sp in ipairs(rDef.Enemies) do
			if not skipSet[idx] then table.insert(filtered, sp) end
		end
		spawnList = filtered
	end
	for _, sp in ipairs(spawnList) do spawnEnemyUnit(sp.EnemyId, sp.Col, sp.Row) end
	if currentFloor == 3 and roundNum == ProtoConfig.TOTAL_ROUNDS and burnedCount > 0 then
		local hpReductionPct = math.min(0.24, burnedCount * 0.06)
		for _, u in ipairs(units) do
			if u.IsBoss and u.HP > 0 then
				u.MaxHP = math.max(1000, math.floor(u.MaxHP * (1 - hpReductionPct) + 0.5))
				u.HP = u.MaxHP
				updateUnitVisuals(u)
			end
		end
		broadcastBanner(string.format("🔥 HỎA CÔNG HIỆU QUẢ! Đốt %d/4 căn cứ → Vua Đạo Tặc giảm -%d%% HP & mất %d hộ vệ!", burnedCount, math.floor(hpReductionPct * 100), removedEscorts), "Success")
	elseif currentFloor == 3 and removedEscorts > 0 then
		broadcastBanner(string.format("🔥 HỎA CÔNG HIỆU QUẢ! Địch mất %d quân tiếp viện nhờ đốt %d/4 căn cứ!", removedEscorts, burnedCount), "Success")
	end
	enforceOccupancyInvariant(); dropSpawnTimer = 5.5
	if roundNum == ProtoConfig.TOTAL_ROUNDS then resetBossScheduler() end
end

local function buildSnapshot(player: Player?): { [string]: any }
	local floorDef = getFloorDef()
	local rDef = getFloorRounds()[currentRound]; local now = os.clock()
	local allyAlive, enemyAlive = 0, 0; local bossAlive, bossHP, bossMaxHP = false, 0, 0
	local list = {}; local alliesSnap = {}
	for _, u in ipairs(units) do
		if u.HP > 0 then
			if u.Team == "Ally" then allyAlive += 1 else enemyAlive += 1 end
			if u.IsBoss then bossAlive = true; bossHP = u.HP; bossMaxHP = u.MaxHP end
			local entry = {
				Uid = u.Uid, DefId = u.DefId, UnitId = u.UnitId, Team = u.Team, Name = u.Name, Rarity = u.Rarity, Stars = u.Stars, Level = u.Level,
				Col = u.Col, Row = u.Row, HP = u.HP, MaxHP = u.MaxHP, ATK = u.ATK, Energy = u.Energy, MaxEnergy = u.MaxEnergy,
				AccentColor = u.AccentColor, IsImmortal = u.IsImmortal == true,
				Frozen = now < u.FrozenUntil, Burning = now < u.BurnUntil, Stunned = now < u.StunnedUntil,
			}
			table.insert(list, entry)
			if u.Team == "Ally" then
				table.insert(alliesSnap, entry)
			end
		end
	end
	local barricadesSnap = {}; local damagedCount = 0
	for _, b in ipairs(barricades) do
		if b.HP > 0 then
			if b.HP < b.MaxHP then damagedCount += 1 end
			table.insert(barricadesSnap, { Id = b.Id, Col = b.Col, Row = b.Row, HP = b.HP, MaxHP = b.MaxHP })
		end
	end
	local bTitles = {}
	local activeBuffIds = {}
	for _, id in ipairs(selectedBuffOrder) do
		if activeBuffs[id] and ProtoConfig.Buffs[id] then
			table.insert(bTitles, ProtoConfig.Buffs[id].Title)
			table.insert(activeBuffIds, id)
		end
	end
	local maxBars = rDef.MaxBarricades or 0
	local firstBar = barricades[1]
	return {
		InArena = if player then activePlayers[player] ~= nil else true, Phase = phase,
		Floor = currentFloor, FloorName = floorDef.Title, BossName = floorDef.BossName,
		Round = currentRound, TotalRounds = ProtoConfig.TOTAL_ROUNDS,
		RoundTitle = rDef.Title, Objective = rDef.Objective, AutoMode = autoMode, AutoAdvanceLeft = if autoAdvanceTimer > 0 then math.ceil(autoAdvanceTimer) else 0,
		Gold = totalGold, AllyAlive = allyAlive, EnemyAlive = enemyAlive, BossAlive = bossAlive, BossHP = bossHP, BossMaxHP = bossMaxHP,
		MaxBarricades = maxBars, Barricades = barricadesSnap, BarricadeCount = #barricadesSnap, DamagedBarricadeCount = damagedCount,
		BarricadeHP = if firstBar and firstBar.HP > 0 then math.floor(firstBar.HP) else 0,
		BarricadeMaxHP = ProtoConfig.BARRICADE_MAX_HP,
		CanRepairBarricade = false,
		BurnedCount = burnedCount, TotalBurnStructures = #ProtoConfig.FLOOR3_BURN_STRUCTURES,
		BurnTimeLeft = if phase == "RaidBurn" then math.ceil(math.max(0, burnPhaseTimer)) else 0,
		UnburnedStructurePositions = if currentFloor == 3 then getUnburnedStructurePositions() else {},
		ClearedFloors = getClearedFloors(player),
		ManualBuffReadyIn = 0, TetherReadyIn = math.max(0, tetherCooldownUntil - now), FlagReadyIn = math.max(0, flagCooldownUntil - now),
		GroundDropsCount = #groundDrops, HotbarCount = #playerHotbar, ActiveQTE = activeQTE ~= nil,
		ActiveBuffs = bTitles, ActiveBuffIds = activeBuffIds, ActiveBuffCount = #activeBuffIds,
		TutorialPaused = tutorialPaused,
		ElapsedSec = if runStartTime > 0 then math.floor(now - runStartTime) else 0, RoundsCleared = roundsCleared,
		Allies = alliesSnap, Units = list,
	}
end

function ProtoGridEngine.PushStateToAll() for p in pairs(activePlayers) do if p.Parent then remotes.StateSync:FireClient(p, buildSnapshot(p)) end end end
function ProtoGridEngine.PushStateToPlayer(p: Player) if p.Parent then remotes.StateSync:FireClient(p, buildSnapshot(p)) end end

local function finalizeUnitDeath(target: UnitRuntime)
	local tk = cellKey(target.Col, target.Row); if cellOccupancy[tk] == target.Uid then cellOccupancy[tk] = nil end
	target.ReservedCol = nil; target.ReservedRow = nil
	if target.Model then target.Model:Destroy() end
	local rDef = getFloorRounds()[currentRound]
	if target.Team == "Enemy" and not target.IsBoss and phase == "Combat" and rDef and rDef.DropsEnabled and math.random() <= ProtoConfig.DROP_ENEMY_DEATH_CHANCE then
		spawnBattleDrop(target.WorldPos, nil)
	end
end

applyDamage = function(attacker: UnitRuntime?, target: UnitRuntime, rawDmg: number, isCrit: boolean, dmgKindOverride: string?)
	if target.HP <= 0 then return end
	local now = os.clock()
	if target.Team == "Ally" and target.IsImmortal then
		target.HP = target.MaxHP
		updateUnitVisuals(target)
		if now - target.LastImmortalPopupAt >= 0.75 then
			target.LastImmortalPopupAt = now
			broadcastVFX("DamageNumber", { Position = target.WorldPos + Vector3.new(0, 4.2, 0), Amount = 0, Kind = "Immortal", Text = "BẤT TỬ" })
		end
		return
	end
	local mult = 1.0
	if target.Team == "Enemy" and focusedEnemyUid == target.Uid and now < focusedEnemyUntil then mult += ProtoConfig.EVENT_2_TACTICAL_DRAG.TargetFlagBonusDmgPct end
	if target.Team == "Enemy" and now < target.FrozenUntil then mult *= target.VulnerableMult end
	local dmg = math.max(1, math.floor(rawDmg * mult + 0.5))
	if target.Shield > 0 and now < target.ShieldUntil then local abs = math.min(target.Shield, dmg); target.Shield -= abs; dmg -= abs end
	if dmg <= 0 then return end
	if target.Team == "Enemy" and (not attacker or attacker.Team == "Ally") then comboHits += 1; comboExpiresAt = now + 4.0; broadcastCombo() end
	target.HP = math.max(0, target.HP - dmg); updateUnitVisuals(target)
	if target.Model then target.Model:SetAttribute("HitStamp", now); target.Model:SetAttribute("HitNonce", (tonumber(target.Model:GetAttribute("HitNonce")) or 0) + 1) end
	broadcastVFX("DamageNumber", { Position = target.WorldPos + Vector3.new(0, 4, 0), Amount = dmg, Kind = dmgKindOverride or (if isCrit then "Crit" else "Damage") })
	if attacker and attacker.Team == "Ally" and attacker.HP > 0 and hasBuff("BloodSiphon") then
		attacker.HP = math.min(attacker.MaxHP, attacker.HP + math.max(1, math.floor(rawDmg * 0.22 + 0.5))); updateUnitVisuals(attacker)
	end
	if target.HP <= 0 then
		finalizeUnitDeath(target)
	end
end

local function castAllyUltimate(caster: UnitRuntime, primary: UnitRuntime, now: number)
	caster.Energy = 0; caster.LungeAlpha = 1.0; updateUnitVisuals(caster); setUnitAnim(caster, "Ult", true)
	local delta = primary.WorldPos - caster.WorldPos
	local facingDir = if delta.Magnitude > 0.05 then delta.Unit else Vector3.new(1, 0, 0)

	-- SAITAMA CANON GOD-MODE: Đấm Nghiêm Túc (ONE PUNCH)
	if caster.IsImmortal then
		for p in pairs(activePlayers) do
			if p.Parent then
				remotes.ShowUltiCutIn:FireClient(p, caster.Name, "ĐẤM NGHIÊM TÚC (ONE PUNCH)!", Color3.fromRGB(255, 68, 48))
			end
		end
		broadcastVFX("UnitCanonSkill", {
			UnitId = "Saitama",
			SkillKey = "SeriousPunch",
			SkillName = "Đấm Nghiêm Túc (ONE PUNCH)",
			Origin = caster.WorldPos + Vector3.new(0, 2.8, 0),
			Target = primary.WorldPos + Vector3.new(0, 2.6, 0),
			FacingDir = facingDir,
			Color = Color3.fromRGB(255, 214, 48),
			AccentColor = Color3.fromRGB(238, 36, 36),
			Shape = "Line3",
			IsOnePunch = true,
		})
		local victims: { UnitRuntime } = {}
		for _, e in ipairs(units) do
			if e.Team == "Enemy" and e.HP > 0 then
				if e == primary or (e.Row == primary.Row and e.Col >= primary.Col and e.Col <= primary.Col + 1) then
					table.insert(victims, e)
				end
			end
		end
		for _, e in ipairs(victims) do
			if e.HP > 0 then
				e.Shield = 0; e.ShieldUntil = 0
				e.HP = 0; updateUnitVisuals(e)
				comboHits += 1; comboExpiresAt = now + 4.0; broadcastCombo()
				if e.Model then
					e.Model:SetAttribute("HitStamp", now)
					e.Model:SetAttribute("HitNonce", (tonumber(e.Model:GetAttribute("HitNonce")) or 0) + 1)
				end
				broadcastVFX("DamageNumber", {
					Position = e.WorldPos + Vector3.new(0, 4.4, 0),
					Amount = 999999999,
					Kind = "OnePunch",
					Text = "ONE PUNCH! KO!",
				})
				finalizeUnitDeath(e)
			end
		end
		return
	end

	for p in pairs(activePlayers) do if p.Parent then remotes.ShowUltiCutIn:FireClient(p, caster.Name, caster.UltName or "ULT", caster.AccentColor) end end
	broadcastVFX("UnitCanonSkill", {
		UnitId = caster.UnitId,
		SkillName = caster.UltName or "Tuyệt Kỹ",
		Origin = caster.WorldPos + Vector3.new(0, 2.8, 0),
		Target = primary.WorldPos + Vector3.new(0, 2.4, 0),
		FacingDir = facingDir,
		Color = caster.PrimaryColor,
		AccentColor = caster.AccentColor,
		Shape = caster.UltShape or "Cleave2",
	})
	local dmg = caster.ATK * (1 + (if hasBuff("WarlordFury") then 0.35 else 0) + (if now < orbAtkUntil then 0.20 else 0) + (if now < caster.AtkBonusUntil then 0.15 else 0)) * caster.UltMult
	local aoeRad = math.max(1, caster.SkillAoERadiusCells)
	local hitEnemies: { UnitRuntime } = {}
	for _, e in ipairs(units) do
		if e.Team == "Enemy" and e.HP > 0 then
			local inArea = false
			if e == primary then
				inArea = true
			elseif caster.UltShape == "Line3" then
				inArea = (e.Row == primary.Row and e.Col >= math.min(caster.Col, primary.Col) and e.Col <= math.max(caster.Col, primary.Col) + 2) or cellDistance(e.Col, e.Row, primary.Col, primary.Row) <= 1
			elseif caster.UltShape == "AoE3x3" then
				inArea = cellDistance(e.Col, e.Row, primary.Col, primary.Row) <= aoeRad
			else
				inArea = cellDistance(e.Col, e.Row, primary.Col, primary.Row) <= 1
			end
			if inArea then table.insert(hitEnemies, e) end
		end
	end
	for _, e in ipairs(hitEnemies) do
		if e.HP > 0 then
			if caster.SkillStunSec and caster.SkillStunSec > 0 then
				e.StunnedUntil = math.max(e.StunnedUntil, now + caster.SkillStunSec)
			end
			if caster.SkillBurnDps and caster.SkillBurnDps > 0 then
				e.BurnDps = math.max(e.BurnDps, caster.SkillBurnDps)
				e.BurnUntil = math.max(e.BurnUntil, now + (caster.SkillBurnSec or 3.5))
			end
			if caster.SkillBleedPercent and caster.SkillBleedPercent > 0 then
				local bleedDps = math.max(25, math.floor(caster.ATK * caster.SkillBleedPercent * 1.4 + 0.5))
				e.BurnDps = math.max(e.BurnDps, bleedDps)
				e.BurnUntil = math.max(e.BurnUntil, now + (caster.SkillBleedSec or 3.5))
			end
			applyDamage(caster, e, dmg, true)
		end
	end
	if caster.SkillHealPercent and caster.SkillHealPercent > 0 then
		if caster.SkillSelfHealOnly then
			local healAmt = math.max(1, math.floor(caster.MaxHP * caster.SkillHealPercent + 0.5))
			caster.HP = math.min(caster.MaxHP, caster.HP + healAmt); updateUnitVisuals(caster)
			broadcastVFX("DamageNumber", { Position = caster.WorldPos + Vector3.new(0, 4.2, 0), Amount = healAmt, Kind = "Heal", Text = "+" .. tostring(healAmt) })
			broadcastVFX("AllyCleanse", { Kind = "Heal", Position = caster.WorldPos + Vector3.new(0, 3.0, 0), TargetUid = caster.Uid, Text = "+" .. tostring(healAmt) .. " HP", Color = Color3.fromRGB(72, 238, 124) })
		else
			for _, a in ipairs(units) do
				if a.Team == "Ally" and a.HP > 0 then
					local healAmt = math.max(1, math.floor(a.MaxHP * caster.SkillHealPercent + 0.5))
					a.HP = math.min(a.MaxHP, a.HP + healAmt); updateUnitVisuals(a)
					broadcastVFX("DamageNumber", { Position = a.WorldPos + Vector3.new(0, 4.2, 0), Amount = healAmt, Kind = "Heal", Text = "+" .. tostring(healAmt) })
					broadcastVFX("AllyCleanse", { Kind = "Heal", Position = a.WorldPos + Vector3.new(0, 3.0, 0), TargetUid = a.Uid, Text = "+" .. tostring(healAmt) .. " HP", Color = Color3.fromRGB(72, 238, 124) })
				end
			end
		end
	end
end

local function playBossSlam(boss: UnitRuntime)
	local tok = bossSpecialToken; boss.BossState = "Slamming"; setUnitAnim(boss, "Slam", true)
	if not bossFirstSlamTriggered then bossFirstSlamTriggered = true; setTutorialStep(8, false) end
	local origin = Vector3.new(boss.WorldPos.X, FLOOR_TOP_Y, boss.WorldPos.Z)
	broadcastVFX("BossSlamTelegraph", { Origin = origin, MaxRadius = 38, WindupSec = ProtoConfig.BOSS_SLAM_WINDUP_SEC })
	broadcastBanner(string.upper(boss.Name) .. " ĐANG ĐẬP ĐẤT — CHUẨN BỊ NHẢY [SPACE]!", "Danger")
	task.delay(ProtoConfig.BOSS_SLAM_WINDUP_SEC + ProtoConfig.BOSS_SLAM_IMPACT_SEC, function()
		if tok ~= bossSpecialToken or phase ~= "Combat" or boss.HP <= 0 then return end
		table.insert(shockwaves, { Origin = origin, Elapsed = 0, Duration = ProtoConfig.BOSS_SHOCKWAVE_DURATION, MaxRadius = 38, ResolvedPlayers = {} })
		broadcastVFX("BossShockwave", { Origin = origin, MaxRadius = 38, Duration = ProtoConfig.BOSS_SHOCKWAVE_DURATION })
		broadcastBanner("BẤM [SPACE] NHẢY QUA VÒNG SÓNG ĐỎ!", "Warning")
		boss.BossState = "Normal"; setUnitAnim(boss, "Idle", false)
	end)
end

local function triggerBossQTE()
	local keys = { "Q", "E", "R" }; local id = nextUid("QTE"); local dur = ProtoConfig.BOSS_QTE_TIME_LIMIT
	activeQTE = { Id = id, Keys = keys, Deadline = os.clock() + dur, Duration = dur, Context = "BossUltimate" }
	if tutorialEnabled and not tutorialCompletedSteps[9] then setTutorialStep(9, false) end
	for p in pairs(activePlayers) do if p.Parent then remotes.StartKeyQTE:FireClient(p, id, keys, dur, "BossUltimate") end end
	broadcastBanner("BOSS TỤ CHIÊU CUỐI! Bấm [Q -> E -> R] để PHÁ CHIÊU!", "Danger")
end

local function finishRaidBurnPhase()
	if phase ~= "RaidBurn" then return end
	burnPhaseTimer = 0
	removeAllRaidTorches()
	setBurnPromptsEnabled(false)
	floor3BurnTutActive = false
	setupRound(currentRound + 1, false)
	if autoMode then autoAdvanceTimer = 3.0 end
	syncTutorialToAll()
	broadcastBanner(string.format("CHUẨN BỊ ĐỢT %d/%d: %s!", currentRound, ProtoConfig.TOTAL_ROUNDS, getFloorRounds()[currentRound].Title), "Info")
	ProtoGridEngine.PushStateToAll()
end

local function enterRaidBurnPhase()
	phase = "RaidBurn"
	burnPhaseTimer = ProtoConfig.FLOOR3_BURN_PHASE_SECONDS
	autoAdvanceTimer = 0
	for p in pairs(activePlayers) do
		if p.Parent then equipRaidTorch(p) end
	end
	setBurnPromptsEnabled(true)
	if not floor3BurnTutDone then
		floor3BurnTutActive = true
		syncTutorialToAll()
	end
	broadcastBanner(string.format("🔥 GIAI ĐOẠN HỎA CÔNG (%ds): Chạy tới đốt căn cứ địch [E] (+%d Vàng & làm yếu Vua Đạo Tặc)!", ProtoConfig.FLOOR3_BURN_PHASE_SECONDS, ProtoConfig.FLOOR3_BURN_GOLD_REWARD), "Warning")
	ProtoGridEngine.PushStateToAll()
end

function ProtoGridEngine.BurnStructure(_player: Player, structureId: any)
	if currentFloor ~= 3 or phase ~= "RaidBurn" or typeof(structureId) ~= "string" then return end
	if burnedStructures[structureId] == true then return end
	local model = mapHandles and mapHandles.SupplyTents and mapHandles.SupplyTents[structureId]
	if not (model and model.Parent) then return end

	burnedStructures[structureId] = true
	burnedCount += 1
	floor3BurnTutActive = false
	floor3BurnTutDone = true

	local pr = model:FindFirstChild("BurnStructurePrompt", true)
	if pr and pr:IsA("ProximityPrompt") then pr.Enabled = false end

	local anchorPos = if model.PrimaryPart then model.PrimaryPart.Position else ProtoConfig.MAP_ORIGIN
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d:GetAttribute("BurnablePart") == true then
			d.Color = Color3.fromRGB(36, 30, 30)
			d.Material = Enum.Material.Slate
		elseif d:IsA("ParticleEmitter") and (d.Name == "BurnFireEmitter" or d.Name == "BurnSmokeEmitter") then
			d.Enabled = true
		elseif (d:IsA("Fire") or d:IsA("Smoke")) and (d.Name == "BurnFireEmitter" or d.Name == "BurnSmokeEmitter") then
			d.Enabled = true
		elseif d:IsA("PointLight") and d.Name == "BurnLight" then
			d.Enabled = true
		elseif d:IsA("TextLabel") and d.Name == "StatusLabel" then
			d.Text = "🔥 ĐÃ BỊ ĐỐT CHÁY!"
			d.TextColor3 = Color3.fromRGB(255, 118, 48)
		elseif d:IsA("BasePart") and d.Name == "BurnFireAnchor" then
			anchorPos = d.Position
		end
	end

	broadcastGold(ProtoConfig.FLOOR3_BURN_GOLD_REWARD)
	broadcastVFX("StructureBurned", { Position = anchorPos, StructureId = structureId })
	broadcastBanner(string.format("🔥 ĐÃ ĐỐT CĂN CỨ ĐỊCH (%d/%d)! (+%d VÀNG — Quân tiếp viện & Vua Đạo Tặc suy yếu!)", burnedCount, #ProtoConfig.FLOOR3_BURN_STRUCTURES, ProtoConfig.FLOOR3_BURN_GOLD_REWARD), "Success")
	syncTutorialToAll()
	ProtoGridEngine.PushStateToAll()

	if burnedCount >= #ProtoConfig.FLOOR3_BURN_STRUCTURES then
		task.delay(1.5, function()
			if phase == "RaidBurn" and currentFloor == 3 then
				finishRaidBurnPhase()
			end
		end)
	end
end

function ProtoGridEngine.SkipBurnPhase(_player: Player)
	if phase == "RaidBurn" then
		finishRaidBurnPhase()
	end
end

local function handleRoundVictory()
	local floorDef = getFloorDef()
	local rDef = getFloorRounds()[currentRound]; roundsCleared = math.max(roundsCleared, currentRound)
	clearGroundDrops(); table.clear(shockwaves); resetBossScheduler(); activeQTE = nil; comboHits = 0; broadcastCombo(); tutorialPaused = false
	if currentRound >= ProtoConfig.TOTAL_ROUNDS then
		phase = "Victory"; completeTutorialStep(8, nil, 0, true); completeTutorialStep(9, nil, 0, true)
		removeAllRaidTorches(); setBurnPromptsEnabled(false)
		local reward = floorDef.ClearGoldReward; broadcastGold(reward)
		for p in pairs(activePlayers) do
			if p.Parent then
				if not clearedFloorsByPlayer[p] then clearedFloorsByPlayer[p] = {} end
				clearedFloorsByPlayer[p][currentFloor] = true
				if ProfileManager then
					pcall(function()
						if type(ProfileManager.AddCurrency) == "function" then ProfileManager.AddCurrency(p, "Gold", reward) end
						if type(ProfileManager.MutateProfile) == "function" then
							ProfileManager.MutateProfile(p, function(d: any) d.CompletedTutorial = true; if type(d.TowerProgress) == "table" then d.TowerProgress.HighestClearedFloor = math.max(tonumber(d.TowerProgress.HighestClearedFloor) or 0, currentFloor) end; return true end, "TowerProgress")
						end
					end)
				end
			end
		end
		if currentFloor == 1 then
			broadcastBanner(string.format("HOÀN THÀNH TẦNG 1! — BẠN ĐÃ SẴN SÀNG CHO TẦNG 2 (+%d VÀNG)", reward), "Success")
		elseif currentFloor == 2 then
			broadcastBanner(string.format("HOÀN THÀNH TẦNG 2! — BẢO VỆ LÀNG THÀNH CÔNG! MỞ KHÓA TẦNG 3 (+%d VÀNG)", reward), "Success")
		else
			broadcastBanner(string.format("HOÀN THÀNH CHƯƠNG 1 — NEW WORLD! ĐÃ HẠ VUA ĐẠO TẶC (+%d VÀNG)", reward), "Success")
		end
		ProtoGridEngine.PushStateToAll(); return
	end

	if rDef.TriggersBuffSelectAfter then
		for _, u in ipairs(units) do
			if u.Team == "Ally" then
				allyCarryoverHP[u.DefId] = if u.IsImmortal then u.MaxHP elseif currentFloor == 2 then u.HP else math.min(u.MaxHP, math.floor(u.HP + u.MaxHP * 0.35))
			end
		end
		phase = "BuffSelect"; table.clear(offeredBuffIds)
		local pool = table.clone(ProtoConfig.BuffOrder); local cards = {}
		for _ = 1, 3 do
			local idx = math.random(1, #pool); local bid = table.remove(pool, idx)
			if bid and ProtoConfig.Buffs[bid] then table.insert(offeredBuffIds, bid); table.insert(cards, ProtoConfig.Buffs[bid]) end
		end
		if currentFloor == 1 and currentRound == 2 then setTutorialStep(4) end
		for p in pairs(activePlayers) do if p.Parent then remotes.OfferPreBossBuffs:FireClient(p, cards) end end
		ProtoGridEngine.PushStateToAll(); return
	end

	for _, u in ipairs(units) do
		if u.Team == "Ally" then
			allyCarryoverHP[u.DefId] = if u.IsImmortal then u.MaxHP elseif currentFloor == 2 then u.HP else math.min(u.MaxHP, math.floor(u.HP + u.MaxHP * 0.38))
		end
	end
	if currentFloor == 3 and burnedCount < #ProtoConfig.FLOOR3_BURN_STRUCTURES then
		enterRaidBurnPhase()
		return
	end
	setupRound(currentRound + 1, false)
	if currentFloor == 2 then
		if barricades[1] and barricades[1].HP > 0 then
			broadcastBanner(string.format("NGHỈ GIỮA ĐỢT: +10%% HP toàn đội! Rào Tank còn %d/%d HP (dời ô tự do trước khi Bắt Đầu)!", math.floor(barricades[1].HP), barricades[1].MaxHP), "Success")
		else
			broadcastBanner("NGHỈ GIỮA ĐỢT: +10% HP toàn đội! Bạn đã hồi 1 Rào Tank mới (6,000 HP) — đặt lên Cột 2–5!", "Success")
		end
	else
		broadcastBanner(string.format("HOÀN THÀNH ĐỢT %d/%d! CHUẨN BỊ %s", currentRound - 1, ProtoConfig.TOTAL_ROUNDS, getFloorRounds()[currentRound].Title), "Success")
	end
	if autoMode then autoAdvanceTimer = if currentFloor == 2 then 5.0 else 2.5 end
	ProtoGridEngine.PushStateToAll()
end

local function ensureElementalTutDropActive()
	if not tutorialEnabled or tutorialCompletedSteps[7] then return end
	if phase ~= "Combat" or currentRound < 2 or currentRound >= ProtoConfig.TOTAL_ROUNDS then return end
	if not tutorialCompletedSteps[6] then return end
	if elementalTutIndex < 1 then
		elementalTutIndex = 1
	end
	if elementalTutIndex > #elementalTutQueue then
		completeTutorialStep(7, 75, 0, true)
		return
	end
	local wantDropId = elementalTutQueue[elementalTutIndex]
	-- Check if already in hotbar
	for sIdx, id in ipairs(playerHotbar) do
		if id == wantDropId then
			if elementalTutStage ~= "Use" or tutorialStep ~= 7 then
				elementalTutSlotIndex = sIdx
				elementalTutStage = "Use"
				setTutorialStep(7, true, "Use_" .. wantDropId)
				ProtoGridEngine.PushStateToAll()
			end
			return
		end
	end
	-- Check if already on ground
	local onGround = false
	for _, gd in ipairs(groundDrops) do
		if gd.DropId == wantDropId then onGround = true; break end
	end
	if not onGround then
		-- Free up a ground slot if capped so tutorial orb always spawns
		if #groundDrops >= ProtoConfig.DROP_MAX_ON_GROUND then
			local oldest = table.remove(groundDrops, 1)
			if oldest and oldest.Model then oldest.Model:Destroy() end
		end
		spawnBattleDrop(unitWorldFloorPos(4, 3), wantDropId)
	end
	if elementalTutStage ~= "Pickup" or tutorialStep ~= 7 or tutorialSubStep ~= ("Pickup_" .. wantDropId) then
		elementalTutStage = "Pickup"
		setTutorialStep(7, false, "Pickup_" .. wantDropId)
		ProtoGridEngine.PushStateToAll()
	end
end

local function stepCombat(dt: number, now: number)
	if tutorialPaused then
		-- Freeze ALL combat timers, enemy/ally movement & attacks while teaching!
		for _, u in ipairs(units) do if u.HP > 0 then setUnitAnim(u, "Idle", false) end end
		return
	end
	waveCombatElapsed += dt
	-- Phase 2: Freeze-and-Teach timed combat triggers (Floor 1 only)
	if currentFloor == 1 and tutorialEnabled then
		if currentRound == 1 and not tutorialCompletedSteps[5] and tutorialStep ~= 5 and waveCombatElapsed >= 2.0 then
			flagCooldownUntil = 0; setTutorialStep(5, true); ProtoGridEngine.PushStateToAll(); return
		elseif currentRound == 2 and not tutorialCompletedSteps[6] and tutorialStep ~= 6 and waveCombatElapsed >= 4.0 then
			tetherCooldownUntil = 0; setTutorialStep(6, true); ProtoGridEngine.PushStateToAll(); return
		elseif currentRound >= 2 and currentRound < ProtoConfig.TOTAL_ROUNDS and tutorialCompletedSteps[6] and not tutorialCompletedSteps[7] and waveCombatElapsed >= 1.5 then
			ensureElementalTutDropActive()
		end
	end

	-- Pulse critical Barricade HP bar (< 30% HP)
	for _, b in ipairs(barricades) do
		if b.HP > 0 and b.HPFill and (b.HP / math.max(1, b.MaxHP)) < 0.30 then
			local pulse = 0.5 + 0.5 * math.sin(now * 9.0)
			b.HPFill.BackgroundColor3 = Color3.fromRGB(239, 44, 44):Lerp(Color3.fromRGB(255, 132, 132), pulse)
		end
	end

	local rDef = getFloorRounds()[currentRound]
	if comboHits > 0 and now >= comboExpiresAt then comboHits = 0; broadcastCombo() end

	if hasBuff("StormSeal") then
		stormSealTimer -= dt
		if stormSealTimer <= 0 then
			stormSealTimer = 3.0
			for _, u in ipairs(units) do if u.Team == "Enemy" and u.HP > 0 then applyDamage(nil, u, 280, false); break end end
		end
	end

	if activeQTE and now > activeQTE.Deadline then
		activeQTE = nil; bossSpecialBusy = false; bossNextSpecialType = "Shockwave"; bossNextSpecialAt = now + ProtoConfig.BOSS_SPECIAL_MIN_GAP_SEC
		for _, a in ipairs(units) do
			if a.Team == "Ally" and a.HP > 0 then
				if a.IsImmortal then
					a.HP = a.MaxHP
				else
					applyDamage(nil, a, 120, false)
				end
			end
		end
		completeTutorialStep(9, 0, 0, true)
	end

	if rDef.DropsEnabled then
		dropSpawnTimer -= dt
		if dropSpawnTimer <= 0 then dropSpawnTimer = ProtoConfig.DROP_SPAWN_INTERVAL; spawnBattleDrop(nil, nil) end
	end

	for i = #groundDrops, 1, -1 do
		local d = groundDrops[i]
		if now >= d.DespawnAt then
			d.Model:Destroy(); table.remove(groundDrops, i)
			if tutorialEnabled and not tutorialCompletedSteps[7] and elementalTutStage == "Pickup" and elementalTutQueue[elementalTutIndex] == d.DropId then
				ensureElementalTutDropActive()
			end
			continue
		end
		d.CorePart.CFrame = CFrame.new(d.WorldPos.X, FLOOR_TOP_Y + 2.8 + math.sin(now * 3.0 + d.SpinAngle) * 0.32, d.WorldPos.Z) * CFrame.Angles(0, now * 1.4 + d.SpinAngle, 0)
		if d.RingPivot then d.RingPivot.CFrame = CFrame.new(d.WorldPos.X, FLOOR_TOP_Y + 0.08, d.WorldPos.Z) * CFrame.Angles(0, now * 0.75 + d.SpinAngle, 0) end
		for p in pairs(activePlayers) do
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") and (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(d.WorldPos.X, 0, d.WorldPos.Z)).Magnitude <= ProtoConfig.DROP_PICKUP_RADIUS then
				pickupDropById(d.Id, p); break
			end
		end
	end

	for i = #shockwaves, 1, -1 do
		local sw = shockwaves[i]; sw.Elapsed += dt
		local rad = 2 + (sw.MaxRadius - 2) * math.clamp(sw.Elapsed / sw.Duration, 0, 1)
		for p in pairs(activePlayers) do
			if not sw.ResolvedPlayers[p] then
				local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if hrp and hrp:IsA("BasePart") and hum then
					local flat = Vector3.new(hrp.Position.X - sw.Origin.X, 0, hrp.Position.Z - sw.Origin.Z)
					if math.abs(flat.Magnitude - rad) < 2.2 then
						sw.ResolvedPlayers[p] = true
						if hrp.Position.Y >= 3.0 or hum:GetState() == Enum.HumanoidStateType.Jumping or (playerDodgeWindow[p] or 0) > now then
							dodgeBuffUntil = now + 5.0; completeTutorialStep(8, 50, 0, true); broadcastBanner("PERFECT DODGE! +25% Tốc Đánh (5s)!", "Success")
						else
							hrp.AssemblyLinearVelocity = (if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(-1, 0, 0)) * 26 + Vector3.new(0, 10, 0)
							completeTutorialStep(8, 0, 0, true)
							broadcastBanner("TRÚNG SÓNG XUNG KÍCH! Nhấn [SPACE] nhảy qua vòng đỏ!", "Danger")
						end
					end
				end
			end
		end
		if sw.Elapsed >= sw.Duration then
			table.remove(shockwaves, i)
			completeTutorialStep(8, 0, 0, true)
			if currentRound == ProtoConfig.TOTAL_ROUNDS then bossSpecialBusy = false; bossNextSpecialType = "QTE"; bossNextSpecialAt = now + ProtoConfig.BOSS_SPECIAL_MIN_GAP_SEC end
		end
	end

	if currentRound == ProtoConfig.TOTAL_ROUNDS and not bossSpecialBusy and not activeQTE and #shockwaves == 0 and now >= bossNextSpecialAt then
		for _, u in ipairs(units) do
			if u.IsBoss and u.HP > 0 and now >= u.StunnedUntil and u.BossState == "Normal" then
				bossSpecialBusy = true; if bossNextSpecialType == "Shockwave" then playBossSlam(u) else triggerBossQTE() end; break
			end
		end
	end

	local allyAtkBase = 1 + (if hasBuff("WarlordFury") then 0.35 else 0) + (if now < orbAtkUntil then 0.20 else 0)
	local allySpdM = 1 + (if hasBuff("ThunderTempo") then 0.35 else 0) + (if now < dodgeBuffUntil then 0.25 else 0)
	local allyAlive, enemyAlive = 0, 0

	for _, u in ipairs(units) do
		if u.HP <= 0 then continue end
		if u.Team == "Ally" then allyAlive += 1 else enemyAlive += 1 end
		if u.BossState == "Slamming" then continue end

		u.WorldPos = u.WorldPos:Lerp(u.TargetPos, math.clamp(dt * 9.5, 0, 1))
		local isMoving = (u.WorldPos - u.TargetPos).Magnitude > 0.18
		u.LungeAlpha = math.max(0, u.LungeAlpha - dt * 5.0)
		if u.Model.PrimaryPart then
			local dir = Vector3.new(u.FacingPos.X - u.WorldPos.X, 0, u.FacingPos.Z - u.WorldPos.Z)
			if dir.Magnitude < 0.05 then dir = if u.Team == "Ally" then Vector3.new(1, 0, 0) else Vector3.new(-1, 0, 0) end
			local p = Vector3.new(u.WorldPos.X, FLOOR_TOP_Y + u.RootYOffset, u.WorldPos.Z) + dir.Unit * (math.sin(u.LungeAlpha * math.pi) * 1.05)
			u.Model:PivotTo(CFrame.lookAt(p, p + dir.Unit * 6))
		end
		if isMoving then setUnitAnim(u, "Walk", false) elseif u.LastAnimState == "Walk" then setUnitAnim(u, "Idle", false) end

		-- Saitama 100% Immortality: strip all DoTs/CC and keep full HP
		if u.IsImmortal then
			u.HP = u.MaxHP
			u.BurnUntil = 0; u.BurnDps = 0; u.BurnTickAccum = 0
			u.FrozenUntil = 0; u.StunnedUntil = 0
		else
			if now < u.BurnUntil and u.BurnDps > 0 then
				u.BurnTickAccum += dt
				if u.BurnTickAccum >= 1.0 then u.BurnTickAccum -= 1.0; applyDamage(nil, u, u.BurnDps, false); if u.HP <= 0 then continue end end
			end
			if now < u.FrozenUntil or now < u.StunnedUntil then continue end
		end

		if u.Team == "Enemy" and u.StatusCastType then
			u.StatusCastTimer -= dt
			if u.StatusCastTimer <= 0 then
				u.StatusCastTimer = u.StatusCastInterval
				local aliveAllies: { UnitRuntime } = {}
				for _, a in ipairs(units) do
					if a.Team == "Ally" and a.HP > 0 and not a.IsImmortal then
						table.insert(aliveAllies, a)
					end
				end
				if #aliveAllies > 0 then
					local victim = aliveAllies[math.random(1, #aliveAllies)]
					setUnitAnim(u, "Attack", true)
					if u.StatusCastType == "Freeze" then
						victim.FrozenUntil = now + 3.5
						broadcastVFX("MageStatusCast", { Kind = "Freeze", Origin = u.WorldPos + Vector3.new(0, 3.2, 0), Target = victim.WorldPos + Vector3.new(0, 2.2, 0), TargetUid = victim.Uid, Duration = 3.5 })
						broadcastBanner(victim.Name .. " BỊ ĐÓNG BĂNG! Dùng [LỬA] giải!", "Warning")
					elseif u.StatusCastType == "Burn" then
						victim.BurnUntil = now + 4.0; victim.BurnDps = 45; victim.BurnTickAccum = 0
						broadcastVFX("MageStatusCast", { Kind = "Burn", Origin = u.WorldPos + Vector3.new(0, 3.2, 0), Target = victim.WorldPos + Vector3.new(0, 2.2, 0), TargetUid = victim.Uid, Duration = 4.0 })
						broadcastBanner(victim.Name .. " ĐANG CHÁY! Dùng [BĂNG] dập!", "Warning")
					elseif u.StatusCastType == "Stun" then
						victim.StunnedUntil = now + 2.5
						broadcastVFX("MageStatusCast", { Kind = "Stun", Origin = u.WorldPos + Vector3.new(0, 3.2, 0), Target = victim.WorldPos + Vector3.new(0, 2.2, 0), TargetUid = victim.Uid, Duration = 2.5 })
						broadcastBanner(victim.Name .. " BỊ CHOÁNG! Dùng [HỒI MÁU] giải!", "Warning")
					end
					if #groundDrops < ProtoConfig.DROP_MAX_ON_GROUND then dropSpawnTimer = math.min(dropSpawnTimer, 2.5) end
					continue
				end
			end
		end

		-- Floor 2 Smart Taunt Aggro: Enemies within taunt radius (2 cells) OR in the 3-row frontline lane prioritize the live Tank Bastion!
		if u.Team == "Enemy" and #barricades > 0 then
			local tauntBar: BarricadeRuntime? = nil
			local bestBarD = math.huge
			for _, b in ipairs(barricades) do
				if b.HP > 0 then
					local dBar = cellDistance(u.Col, u.Row, b.Col, b.Row)
					local inFrontLane = (b.Col <= u.Col and math.abs(b.Row - u.Row) <= 1)
					if (dBar <= ProtoConfig.BARRICADE_TAUNT_RADIUS_CELLS or inFrontLane) and dBar < bestBarD then
						bestBarD = dBar; tauntBar = b
					end
				end
			end
			if tauntBar then
				local barPos = unitWorldFloorPos(tauntBar.Col, tauntBar.Row)
				u.FacingPos = barPos
				if bestBarD <= u.Range then
					u.AttackTimer -= dt
					if u.AttackTimer <= 0 then
						u.AttackTimer = u.AtkInterval
						u.LungeAlpha = 1.0; setUnitAnim(u, "Attack", true)
						local atkStyle = tostring(u.Model:GetAttribute("AttackStyle") or (if u.Range >= 3 then "Ranged" else "Melee"))
						broadcastVFX("BasicAttackStrike", { Origin = u.WorldPos + Vector3.new(0, 2.6, 0), Target = barPos + Vector3.new(0, 1.8, 0), Color = u.AccentColor, Style = atkStyle })
						damageBarricade(tauntBar, u.ATK * 2.5, u)
					end
				else
					u.MoveTimer -= dt * u.MoveSpeed
					if u.MoveTimer <= 0 then
						u.MoveTimer = 0.56
						local dc = math.clamp(tauntBar.Col - u.Col, -1, 1); local dr = math.clamp(tauntBar.Row - u.Row, -1, 1)
						local altDr = if dr == 0 then 1 else -dr
						local candidates = {
							{ u.Col + dc, u.Row + dr },
							{ u.Col + dc, u.Row },
							{ u.Col, u.Row + dr },
							{ u.Col, u.Row + altDr },
							{ u.Col + dc, u.Row + altDr },
						}
						for _, cand in ipairs(candidates) do
							local nc, nr = cand[1], cand[2]
							if (nc ~= u.Col or nr ~= u.Row) and ProtoConfig.IsValidCell(nc, nr) and getOccupant(nc, nr, u.Uid) == nil then
								local oldK = cellKey(u.Col, u.Row); if cellOccupancy[oldK] == u.Uid then cellOccupancy[oldK] = nil end
								u.Col = nc; u.Row = nr; u.ReservedCol = nc; u.ReservedRow = nr
								cellOccupancy[cellKey(nc, nr)] = u.Uid; u.TargetPos = unitWorldFloorPos(nc, nr); break
							end
						end
					end
				end
				continue
			end
		end

		local target: UnitRuntime? = nil; local bestD = math.huge
		for _, o in ipairs(units) do
			if o.Team ~= u.Team and o.HP > 0 then
				if u.Team == "Ally" and focusedEnemyUid == o.Uid and now < focusedEnemyUntil then target = o; bestD = cellDistance(u.Col, u.Row, o.Col, o.Row); break end
				local d = cellDistance(u.Col, u.Row, o.Col, o.Row)
				if d < bestD then bestD = d; target = o end
			end
		end
		if not target then continue end
		u.FacingPos = target.WorldPos

		if bestD <= u.Range then
			u.AttackTimer -= dt * (if u.Team == "Ally" then allySpdM else 1.0)
			if u.AttackTimer <= 0 then
				u.AttackTimer = u.AtkInterval
				if u.Team == "Ally" and u.Energy >= u.MaxEnergy then castAllyUltimate(u, target, now); continue end
				u.LungeAlpha = 1.0; setUnitAnim(u, "Attack", true)
				local dmg = u.ATK * (if u.Team == "Ally" then (allyAtkBase + (if now < u.AtkBonusUntil then 0.15 else 0)) else 1.0)
				local crit = u.Team == "Ally" and hasBuff("ExecutionerEdge") and math.random() < 0.35
				if crit then dmg *= 2.0 end
				local atkStyle = tostring(u.Model:GetAttribute("AttackStyle") or (if u.Range >= 3 then "Ranged" else "Martial"))
				broadcastVFX("BasicAttackStrike", { Origin = u.WorldPos + Vector3.new(0, 2.6, 0), Target = target.WorldPos + Vector3.new(0, 2.5, 0), Color = u.AccentColor, Style = atkStyle })
				applyDamage(u, target, dmg, crit)
				if u.Team == "Ally" then u.Energy = math.min(u.MaxEnergy, u.Energy + u.EnergyPerHit); updateUnitVisuals(u) end
			end
		else
			u.MoveTimer -= dt * u.MoveSpeed
			local moved = false
			if u.MoveTimer <= 0 then
				u.MoveTimer = 0.56
				local dc = math.clamp(target.Col - u.Col, -1, 1); local dr = math.clamp(target.Row - u.Row, -1, 1)
				local altDr = if dr == 0 then 1 else -dr
				local candidates = {
					{ u.Col + dc, u.Row + dr },
					{ u.Col + dc, u.Row },
					{ u.Col, u.Row + dr },
					{ u.Col, u.Row + altDr },
					{ u.Col + dc, u.Row + altDr },
				}
				for _, cand in ipairs(candidates) do
					local nc, nr = cand[1], cand[2]
					if (nc ~= u.Col or nr ~= u.Row) and ProtoConfig.IsValidCell(nc, nr) and getOccupant(nc, nr, u.Uid) == nil then
						local oldK = cellKey(u.Col, u.Row); if cellOccupancy[oldK] == u.Uid then cellOccupancy[oldK] = nil end
						u.Col = nc; u.Row = nr; u.ReservedCol = nc; u.ReservedRow = nr
						cellOccupancy[cellKey(nc, nr)] = u.Uid; u.TargetPos = unitWorldFloorPos(nc, nr); moved = true; break
					end
				end
			end
			-- Fallback Barricade Siege if blocked by an adjacent Barricade
			if u.Team == "Enemy" and not moved and #barricades > 0 then
				local adjBar: BarricadeRuntime? = nil
				local bestScore = math.huge
				for _, b in ipairs(barricades) do
					if b.HP > 0 and cellDistance(u.Col, u.Row, b.Col, b.Row) <= 1 then
						local sc = math.abs(b.Col - target.Col) + math.abs(b.Row - target.Row)
						if sc < bestScore then bestScore = sc; adjBar = b end
					end
				end
				if adjBar then
					local barPos = unitWorldFloorPos(adjBar.Col, adjBar.Row)
					u.FacingPos = barPos
					u.AttackTimer -= dt
					if u.AttackTimer <= 0 then
						u.AttackTimer = u.AtkInterval
						u.LungeAlpha = 1.0; setUnitAnim(u, "Attack", true)
						local atkStyle = tostring(u.Model:GetAttribute("AttackStyle") or "Melee")
						broadcastVFX("BasicAttackStrike", { Origin = u.WorldPos + Vector3.new(0, 2.6, 0), Target = barPos + Vector3.new(0, 1.8, 0), Color = u.AccentColor, Style = atkStyle })
						damageBarricade(adjBar, u.ATK * 2.5, u)
					end
				end
			end
		end
	end

	if enemyAlive == 0 then handleRoundVictory()
	elseif allyAlive == 0 then phase = "Defeat"; clearGroundDrops(); table.clear(shockwaves); broadcastBanner("ĐỘI HÌNH THẤT THỦ! Bấm CHƠI LẠI!", "Danger"); ProtoGridEngine.PushStateToAll() end
end

local function getLobbyFallbackCFrame(): CFrame
	local spawnPlaza = Workspace:FindFirstChild("SpawnPlaza")
	local spawnLoc = if spawnPlaza then spawnPlaza:FindFirstChild("PlazaSpawnLocation") else nil
	if spawnLoc and spawnLoc:IsA("BasePart") then
		return spawnLoc.CFrame + Vector3.new(0, 4, 0)
	end
	return CFrame.new(360, 144.8, 96)
end

local function computeSafeReturnCFrame(pPos: Vector3, hrpCF: CFrame): CFrame
	local spawnPlaza = Workspace:FindFirstChild("SpawnPlaza")
	local spawnLoc = if spawnPlaza then spawnPlaza:FindFirstChild("PlazaSpawnLocation") else nil
	local towerPortal = if spawnPlaza then spawnPlaza:FindFirstChild("TowerPortal") else nil
	if towerPortal and towerPortal:IsA("Model") and towerPortal.PrimaryPart then
		local tpCF = towerPortal.PrimaryPart.CFrame
		local tpPos = tpCF.Position
		local horizDist = Vector2.new(pPos.X - tpPos.X, pPos.Z - tpPos.Z).Magnitude
		if horizDist < 14 then
			if spawnLoc and spawnLoc:IsA("BasePart") then
				local landing = spawnLoc.Position + Vector3.new(0, 4, 0)
				local lookTarget = Vector3.new(tpPos.X, landing.Y, tpPos.Z)
				if (lookTarget - landing).Magnitude > 0.5 then
					return CFrame.lookAt(landing, lookTarget)
				end
				return spawnLoc.CFrame + Vector3.new(0, 4, 0)
			end
			local safeY = math.max(pPos.Y, 144.8)
			local safePos = Vector3.new(tpPos.X, safeY, tpPos.Z) + tpCF.LookVector * 14
			return CFrame.lookAt(safePos, Vector3.new(tpPos.X, safeY, tpPos.Z))
		end
	end
	if pPos.X > 430 and math.abs(pPos.Z) < 18 then
		return getLobbyFallbackCFrame()
	end
	if pPos.Z < -88 and math.abs(pPos.X) < 24 then
		return CFrame.new(pPos.X, math.max(pPos.Y, 24), -84)
	end
	return hrpCF
end

function ProtoGridEngine.TeleportToPrototype(player: Player)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not (hrp and hrp:IsA("BasePart")) then return end
	local wasEmpty = (next(activePlayers) == nil)
	if not activePlayers[player] then
		-- Save safe Lobby landing CFrame clear of the TowerPortal trigger so returning never re-triggers entry.
		activePlayers[player] = computeSafeReturnCFrame(hrp.Position, hrp.CFrame)
	end
	player:SetAttribute("InSeason1Floor1", true); player:SetAttribute("InFloor1Battle", true)
	if wasEmpty and currentRound == 1 and phase == "Prep" then
		deployedRoster = resolvePlayerSquad(player); resetDefaultLayout()
		tutorialEnabled = true; tutorialStep = 1; tutorialSubStep = ""; tutorialPaused = false; waveCombatElapsed = 0; table.clear(tutorialCompletedSteps)
		elementalTutIndex = 0; elementalTutStage = "None"; elementalTutSlotIndex = 0; elementalTutSpawnToken += 1
		setupRound(1, true)
	end
	hrp.CFrame = CFrame.lookAt(ProtoConfig.PLAYER_SPAWN_POS, ProtoConfig.MAP_ORIGIN + Vector3.new(0, 2, 0))
	if runStartTime == 0 then runStartTime = os.clock() end
	ProtoGridEngine.PushStateToPlayer(player); syncHotbarToAll(); syncTutorialToAll(); ProtoGridEngine.PushUnitBagToPlayer(player)
	remotes.UpdateGold:FireClient(player, totalGold, 0)
	remotes.ShowBanner:FireClient(player, "SEASON 1 — TẦNG 1: NGÔI LÀNG BỎ HOANG! Mở TÚI TƯỚNG hoặc bấm BẮT ĐẦU!", "Info")
end

function ProtoGridEngine.ReturnToLobby(player: Player)
	removeRaidTorch(player)
	local saved = activePlayers[player]; activePlayers[player] = nil
	player:SetAttribute("InSeason1Floor1", false); player:SetAttribute("InFloor1Battle", false)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		local targetCF = saved or getLobbyFallbackCFrame()
		targetCF = computeSafeReturnCFrame(targetCF.Position, targetCF)
		hrp.CFrame = targetCF
	end
	ProtoGridEngine.PushStateToPlayer(player)
end

function ProtoGridEngine.StartRound(player: Player)
	if phase ~= "Prep" then return end
	local allyCount = 0
	for _, u in ipairs(units) do if u.Team == "Ally" and u.HP > 0 then allyCount += 1 end end
	if allyCount < 1 then
		if player and player.Parent then remotes.ShowBanner:FireClient(player, "Hãy đặt ít nhất 1 Tướng lên ô Xanh trước khi Bắt Đầu!", "Warning") end
		return
	end
	enforceOccupancyInvariant(); autoAdvanceTimer = 0; phase = "Combat"; waveCombatElapsed = 0; tutorialPaused = false
	if currentFloor == 1 and currentRound == 1 then
		tutorialCompletedSteps[1] = true; tutorialCompletedSteps[2] = true; tutorialCompletedSteps[3] = true
		completeTutorialStep(4, nil, 0, true)
	elseif currentFloor == 2 and currentRound >= 2 and floor2MiniTutActive then
		floor2MiniTutActive = false; floor2BarricadeTutDone = true; syncTutorialToAll()
	elseif currentRound == ProtoConfig.TOTAL_ROUNDS then resetBossScheduler() end
	broadcastBanner(string.format("ĐỢT %d / %d BẮT ĐẦU: %s!", currentRound, ProtoConfig.TOTAL_ROUNDS, getFloorRounds()[currentRound].Title), "Info")
	ProtoGridEngine.PushStateToAll()
end

function ProtoGridEngine.ResetPrototype(player: Player)
	if player and player:IsA("Player") then deployedRoster = resolvePlayerSquad(player) end
	removeAllRaidTorches()
	table.clear(burnedStructures); burnedCount = 0; burnPhaseTimer = 0
	if currentFloor == 3 then
		mapHandles = ProtoMapBuilder.BuildMap(3)
		bindBurnableStructurePrompts()
	end
	resetDefaultLayout(); table.clear(activeBuffs); table.clear(selectedBuffOrder); table.clear(offeredBuffIds); clearGroundDrops(); clearBarricades(); table.clear(playerHotbar)
	roundsCleared = 0; totalGold = 0; runStartTime = os.clock(); tutorialPaused = false; waveCombatElapsed = 0; table.clear(tutorialCompletedSteps)
	if currentFloor == 2 then
		tutorialEnabled = false; tutorialStep = 0; tutorialSubStep = ""; floor2MiniTutActive = true; floor2BarricadeTutDone = false; floor3BurnTutActive = false; floor3BurnTutDone = false
	elseif currentFloor == 3 then
		tutorialEnabled = false; tutorialStep = 0; tutorialSubStep = ""; floor2MiniTutActive = false; floor2BarricadeTutDone = true; floor3BurnTutActive = false; floor3BurnTutDone = false
	else
		tutorialEnabled = true; tutorialStep = 1; tutorialSubStep = ""; floor2MiniTutActive = false; floor2BarricadeTutDone = false; floor3BurnTutActive = false; floor3BurnTutDone = false
	end
	elementalTutIndex = 0; elementalTutStage = "None"; elementalTutSlotIndex = 0; elementalTutSpawnToken += 1
	setupRound(1, true); syncHotbarToAll(); syncTutorialToAll(); pushUnitBagToAll(); broadcastGold(0); ProtoGridEngine.PushStateToAll()
end

function ProtoGridEngine.EnterFloor(player: Player, floorNum: any)
	local targetFloor = math.clamp(math.floor(tonumber(floorNum) or 1), 1, 3)
	if player and player:IsA("Player") then
		if not activePlayers[player] then
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then
				activePlayers[player] = computeSafeReturnCFrame(hrp.Position, hrp.CFrame)
			else
				activePlayers[player] = getLobbyFallbackCFrame()
			end
		end
		player:SetAttribute("InSeason1Floor1", true); player:SetAttribute("InFloor1Battle", true)
		deployedRoster = resolvePlayerSquad(player)
	end
	currentFloor = targetFloor
	removeAllRaidTorches()
	table.clear(burnedStructures); burnedCount = 0; burnPhaseTimer = 0
	clearUnits(); clearGroundDrops(); clearBarricades(); table.clear(shockwaves); activeQTE = nil
	table.clear(activeBuffs); table.clear(selectedBuffOrder); table.clear(offeredBuffIds); table.clear(playerHotbar); table.clear(allyCarryoverHP)
	resetBossScheduler(); comboHits = 0; broadcastCombo()
	mapHandles = ProtoMapBuilder.BuildMap(currentFloor)
	if currentFloor == 3 then
		bindBurnableStructurePrompts()
	end
	resetDefaultLayout()
	roundsCleared = 0; runStartTime = os.clock(); autoAdvanceTimer = 0; tutorialPaused = false; waveCombatElapsed = 0; table.clear(tutorialCompletedSteps)
	elementalTutIndex = 0; elementalTutStage = "None"; elementalTutSlotIndex = 0; elementalTutSpawnToken += 1
	if currentFloor == 2 then
		tutorialEnabled = false; tutorialStep = 0; tutorialSubStep = ""
		floor2MiniTutActive = true; floor2BarricadeTutDone = false
		floor3BurnTutActive = false; floor3BurnTutDone = false
	elseif currentFloor == 3 then
		tutorialEnabled = false; tutorialStep = 0; tutorialSubStep = ""
		floor2MiniTutActive = false; floor2BarricadeTutDone = true
		floor3BurnTutActive = false; floor3BurnTutDone = false
	else
		tutorialEnabled = true; tutorialStep = 1; tutorialSubStep = ""
		floor2MiniTutActive = false; floor2BarricadeTutDone = false
		floor3BurnTutActive = false; floor3BurnTutDone = false
	end
	setupRound(1, true)
	for p in pairs(activePlayers) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			hrp.CFrame = CFrame.lookAt(ProtoConfig.PLAYER_SPAWN_POS, ProtoConfig.MAP_ORIGIN + Vector3.new(0, 2, 0))
		end
	end
	syncHotbarToAll(); syncTutorialToAll(); pushUnitBagToAll(); ProtoGridEngine.PushStateToAll()
	if currentFloor == 2 then
		broadcastBanner("SEASON 1 — TẦNG 2: PHẢN CÔNG & BẢO VỆ LÀNG! Đặt 1 Rào Tank Tiền Tuyến (6,000 HP) trên Cột 2–5!", "Success")
	elseif currentFloor == 3 then
		broadcastBanner("SEASON 1 — TẦNG 3: ĐỘT KÍCH DOANH TRẠI ĐẠO TẶC! Đốt căn cứ địch sau mỗi đợt để làm yếu Vua Đạo Tặc!", "Warning")
	else
		broadcastBanner("SEASON 1 — TẦNG 1: NGÔI LÀNG BỎ HOANG! Mở TÚI TƯỚNG hoặc bấm BẮT ĐẦU!", "Info")
	end
end

function ProtoGridEngine.PlaceBarricade(player: Player, col: any, row: any)
	if phase ~= "Prep" or typeof(col) ~= "number" or typeof(row) ~= "number" then return end
	local rDef = getFloorRounds()[currentRound]
	local maxBars = if rDef then (rDef.MaxBarricades or 0) else 0
	if maxBars <= 0 then return end
	local c, r = math.floor(col), math.floor(row)
	if c < 2 or c > 5 or r < 1 or r > ProtoConfig.GRID_ROWS then
		if player and player.Parent then remotes.ShowBanner:FireClient(player, "Chỉ được đặt Rào Tank trên Cột 2–5!", "Warning") end
		return
	end
	local k = cellKey(c, r)
	if barricadeByCell[k] ~= nil then
		if player and player.Parent then remotes.ShowBanner:FireClient(player, "Rào Tank đang đặt tại ô này rồi!", "Info") end
		return
	end
	if getOccupant(c, r, nil) ~= nil then
		if player and player.Parent then remotes.ShowBanner:FireClient(player, "Ô này đã có Tướng đứng!", "Warning") end
		return
	end

	-- Reposition existing Bastion cleanly during Prep (preserving remaining HP!)
	if #barricades >= maxBars then
		local existing = barricades[1]
		if existing then
			local oldK = cellKey(existing.Col, existing.Row)
			if barricadeByCell[oldK] == existing then barricadeByCell[oldK] = nil end
			if existing.Model then existing.Model:Destroy() end
			local wPos = unitWorldFloorPos(c, r)
			local newModel, newHpFill, newHpLabel = VillageArchKit.BuildGridBarricade(mapHandles.DynamicFolder, wPos, existing.Id, existing.MaxHP)
			ensureBarricadeSmokeEmitter(newModel)
			existing.Col = c; existing.Row = r
			existing.Model = newModel; existing.HPFill = newHpFill; existing.HPLabel = newHpLabel
			barricadeByCell[k] = existing
			updateBarricadeVisuals(existing)
			broadcastVFX("BarricadeBuild", { Position = wPos + Vector3.new(0, 1.5, 0) })
			if floor2MiniTutActive and not floor2BarricadeTutDone then
				floor2BarricadeTutDone = true; floor2MiniTutActive = false; syncTutorialToAll()
			end
			broadcastBanner(string.format("🛡 ĐÃ DỜI RÀO TANK TỚI [C%d, R%d] (%d/%d HP)!", c, r, math.floor(existing.HP), existing.MaxHP), "Success")
			ProtoGridEngine.PushStateToAll()
		end
		return
	end

	local bId = nextUid("Barricade")
	local wPos = unitWorldFloorPos(c, r)
	local initHP = math.clamp(carriedBarricadeHP or ProtoConfig.BARRICADE_MAX_HP, 1, ProtoConfig.BARRICADE_MAX_HP)
	carriedBarricadeHP = nil
	local model, hpFill, hpLabel = VillageArchKit.BuildGridBarricade(mapHandles.DynamicFolder, wPos, bId, ProtoConfig.BARRICADE_MAX_HP)
	ensureBarricadeSmokeEmitter(model)
	local b: BarricadeRuntime = {
		Id = bId, Col = c, Row = r, HP = initHP, MaxHP = ProtoConfig.BARRICADE_MAX_HP,
		Model = model, HPFill = hpFill, HPLabel = hpLabel,
	}
	table.insert(barricades, b)
	barricadeByCell[k] = b
	updateBarricadeVisuals(b)
	broadcastVFX("BarricadeBuild", { Position = wPos + Vector3.new(0, 1.5, 0) })
	if floor2MiniTutActive and not floor2BarricadeTutDone then
		floor2BarricadeTutDone = true; floor2MiniTutActive = false; syncTutorialToAll()
	end
	broadcastBanner(string.format("🛡 ĐÃ ĐẶT RÀO TANK TẠI [C%d, R%d] (%d/%d HP)!", c, r, math.floor(b.HP), b.MaxHP), "Success")
	ProtoGridEngine.PushStateToAll()
end

function ProtoGridEngine.RemoveBarricade(_player: Player, col: any, row: any)
	if phase ~= "Prep" or typeof(col) ~= "number" or typeof(row) ~= "number" then return end
	local c, r = math.floor(col), math.floor(row)
	local k = cellKey(c, r)
	local b = barricadeByCell[k]
	if not b then return end
	if b.HP > 0 then carriedBarricadeHP = b.HP end
	barricadeByCell[k] = nil
	if b.Model then b.Model:Destroy() end
	for i = #barricades, 1, -1 do
		if barricades[i] == b then table.remove(barricades, i); break end
	end
	broadcastBanner(string.format("🛡 ĐÃ THU HỒI RÀO TANK TẠI [C%d, R%d] (Giữ nguyên %d HP khi đặt lại)!", c, r, math.floor(b.HP)), "Info")
	ProtoGridEngine.PushStateToAll()
end

function ProtoGridEngine.RepairBarricade(_player: Player, _barricadeId: any)
	-- Unrepairable Frontline Tank Bastion (safe no-op)
end

function ProtoGridEngine.SkipTutorial(_player: Player)
	tutorialEnabled = false; tutorialPaused = false; tutorialStep = 99; tutorialSubStep = ""
	floor2MiniTutActive = false; floor2BarricadeTutDone = true
	floor3BurnTutActive = false; floor3BurnTutDone = true
	syncTutorialToAll(); ProtoGridEngine.PushStateToAll()
end

function ProtoGridEngine.NotifyTutorialUIEvent(_player: Player, eventName: any)
	if not tutorialEnabled or typeof(eventName) ~= "string" then return end
	if eventName == "OpenedBag" and tutorialStep == 1 then
		completeTutorialStep(1, nil, 2, false)
	elseif eventName == "SelectedBagUnit" and (tutorialStep == 1 or tutorialStep == 2) then
		tutorialCompletedSteps[1] = true
		completeTutorialStep(2, nil, 3, false)
	end
end
function ProtoGridEngine.ToggleAutoMode(_player: Player) autoMode = not autoMode; if not autoMode then autoAdvanceTimer = 0 end; ProtoGridEngine.PushStateToAll() end

function ProtoGridEngine.MoveUnitToCell(_player: Player, unitUid: any, col: any, row: any)
	if phase ~= "Prep" or typeof(unitUid) ~= "string" or typeof(col) ~= "number" or typeof(row) ~= "number" then return end
	local c, r = math.floor(col), math.floor(row)
	if not ProtoConfig.IsValidCell(c, r) or ProtoConfig.GetCellZone(c) ~= "Ally" then return end
	if barricadeByCell[cellKey(c, r)] ~= nil then return end
	local mover: UnitRuntime? = nil; local occ: UnitRuntime? = nil
	for _, u in ipairs(units) do
		if u.HP > 0 then
			if u.Team == "Ally" and u.Uid == unitUid then mover = u
			elseif u.Col == c and u.Row == r then if u.Team ~= "Ally" then return end; occ = u end
		end
	end
	if not mover then return end
	local oc, orow = mover.Col, mover.Row
	mover.Col = c; mover.Row = r; mover.TargetPos = unitWorldFloorPos(c, r); mover.WorldPos = mover.TargetPos; allyLayout[mover.DefId] = { Col = c, Row = r }
	if mover.Model.PrimaryPart then local p = Vector3.new(mover.WorldPos.X, FLOOR_TOP_Y + mover.RootYOffset, mover.WorldPos.Z); mover.Model:PivotTo(CFrame.lookAt(p, p + Vector3.new(10, 0, 0))) end
	if occ then
		occ.Col = oc; occ.Row = orow; occ.TargetPos = unitWorldFloorPos(oc, orow); occ.WorldPos = occ.TargetPos; allyLayout[occ.DefId] = { Col = oc, Row = orow }
		if occ.Model.PrimaryPart then local p = Vector3.new(occ.WorldPos.X, FLOOR_TOP_Y + occ.RootYOffset, occ.WorldPos.Z); occ.Model:PivotTo(CFrame.lookAt(p, p + Vector3.new(10, 0, 0))) end
	end
	if tutorialEnabled and tutorialStep == 3 then completeTutorialStep(3, nil, 4, false) end
	rebuildCellOccupancy(); ProtoGridEngine.PushStateToAll(); pushUnitBagToAll()
end

local function removeDeployedAlly(targetUnit: UnitRuntime)
	local tk = cellKey(targetUnit.Col, targetUnit.Row)
	if cellOccupancy[tk] == targetUnit.Uid then cellOccupancy[tk] = nil end
	if targetUnit.Model then targetUnit.Model:Destroy() end
	for i = #units, 1, -1 do if units[i] == targetUnit then table.remove(units, i); break end end
	for i = #deployedRoster, 1, -1 do if deployedRoster[i].SlotKey == targetUnit.DefId then table.remove(deployedRoster, i); break end end
	allyLayout[targetUnit.DefId] = nil
end

function ProtoGridEngine.DeployBagUnit(player: Player, unitGuid: any, col: any, row: any)
	if phase ~= "Prep" or typeof(unitGuid) ~= "string" or typeof(col) ~= "number" or typeof(row) ~= "number" then return end
	local c, r = math.floor(col), math.floor(row)
	if not ProtoConfig.IsValidCell(c, r) or ProtoConfig.GetCellZone(c) ~= "Ally" then return end
	if barricadeByCell[cellKey(c, r)] ~= nil then return end
	local bag = ownedBagByPlayer[player] or buildOwnedBagForPlayer(player)
	local bagSpec: DeployedAllySpec? = nil
	for _, entry in ipairs(bag) do
		if entry.Spec.SlotKey == unitGuid then bagSpec = entry.Spec; break end
	end
	if not bagSpec then return end

	-- If already deployed on board -> move/swap cleanly via MoveUnitToCell
	for _, u in ipairs(units) do
		if u.Team == "Ally" and u.HP > 0 and u.DefId == unitGuid then
			ProtoGridEngine.MoveUnitToCell(player, u.Uid, c, r)
			return
		end
	end

	-- Reject enemy-occupied cell
	local occAlly: UnitRuntime? = nil
	local aliveAllies: { UnitRuntime } = {}
	for _, u in ipairs(units) do
		if u.HP > 0 then
			if u.Team == "Ally" then table.insert(aliveAllies, u) end
			if u.Col == c and u.Row == r then
				if u.Team ~= "Ally" then return end
				occAlly = u
			end
		end
	end

	if occAlly then
		-- Case A: Swap out the occupying Ally
		removeDeployedAlly(occAlly)
	elseif #aliveAllies >= ProtoConfig.MAX_DEPLOY_UNITS then
		-- Case C: Cap reached -> replace oldest deployed Ally
		removeDeployedAlly(aliveAllies[1])
	end

	local newSpec = table.clone(bagSpec)
	newSpec.DefaultCol = c; newSpec.DefaultRow = r
	table.insert(deployedRoster, newSpec)
	allyLayout[newSpec.SlotKey] = { Col = c, Row = r }
	spawnAllyUnit(newSpec, c, r)
	enforceOccupancyInvariant()
	if tutorialEnabled and tutorialStep <= 3 then
		tutorialCompletedSteps[1] = true; tutorialCompletedSteps[2] = true
		completeTutorialStep(3, nil, 4, false)
	end
	broadcastBanner(string.format("ĐÃ ĐẶT %s TẠI Ô [C%d, R%d]!", string.upper(newSpec.Name), c, r), "Success")
	ProtoGridEngine.PushStateToAll(); pushUnitBagToAll()
end

function ProtoGridEngine.RecallDeployedUnit(_player: Player, unitGuid: any)
	if phase ~= "Prep" or typeof(unitGuid) ~= "string" then return end
	for _, u in ipairs(units) do
		if u.Team == "Ally" and u.HP > 0 and (u.DefId == unitGuid or u.Uid == unitGuid) then
			local nm = u.Name
			removeDeployedAlly(u)
			rebuildCellOccupancy()
			broadcastBanner(string.format("ĐÃ THU HỒI %s VỀ TÚI TƯỚNG!", string.upper(nm)), "Info")
			ProtoGridEngine.PushStateToAll(); pushUnitBagToAll()
			return
		end
	end
end

function ProtoGridEngine.CastHotbarDrop(_player: Player, slotIndex: any, targetCol: any, targetRow: any)
	if phase ~= "Combat" or typeof(slotIndex) ~= "number" or typeof(targetCol) ~= "number" or typeof(targetRow) ~= "number" then return end
	local idx, col, row = math.floor(slotIndex), math.floor(targetCol), math.floor(targetRow)
	if idx < 1 or idx > #playerHotbar or not ProtoConfig.IsValidCell(col, row) then return end
	local dropId = table.remove(playerHotbar, idx); if not dropId then return end
	syncHotbarToAll()
	local def = ProtoConfig.BattleDrops[dropId]; if not def then return end
	local now = os.clock(); local cPos = unitWorldFloorPos(col, row)

	if dropId == "FireBomb" then
		broadcastVFX("CastFireBomb", { Position = cPos, Color = def.Color })
		for _, u in ipairs(units) do
			if u.HP > 0 and cellDistance(u.Col, u.Row, col, row) <= def.AoERadiusCells then
				if u.Team == "Ally" then
					if now < u.FrozenUntil then
						u.FrozenUntil = 0; u.AtkBonusUntil = now + 4.0
						broadcastVFX("AllyCleanse", { Kind = "Freeze", Position = u.WorldPos + Vector3.new(0, 3.2, 0), TargetUid = u.Uid, Text = "GIẢI BĂNG! +15% ATK", Color = def.Color })
						broadcastBanner(u.Name .. " ĐƯỢC GIẢI BĂNG! (+15% ATK 4s)", "Success")
					end
				else
					u.BurnDps = def.BurnDps or 60; u.BurnUntil = now + (def.BurnDuration or 4.0); applyDamage(nil, u, def.ImpactDamage or 320, true)
				end
			end
		end
	elseif dropId == "FrostBomb" then
		broadcastVFX("CastFrostBomb", { Position = cPos, Color = def.Color })
		for _, u in ipairs(units) do
			if u.HP > 0 and cellDistance(u.Col, u.Row, col, row) <= def.AoERadiusCells then
				if u.Team == "Ally" then
					if now < u.BurnUntil then
						u.BurnUntil = 0; u.BurnDps = 0; u.Shield = math.floor(u.MaxHP * 0.15); u.ShieldUntil = now + 4.0
						broadcastVFX("AllyCleanse", { Kind = "Burn", Position = u.WorldPos + Vector3.new(0, 3.2, 0), TargetUid = u.Uid, Text = "DẬP CHÁY! +KHIÊN", Color = def.Color })
						broadcastBanner(u.Name .. " ĐƯỢC DẬP CHÁY! (+Khiên 15% HP)", "Success")
					end
				else
					u.FrozenUntil = now + (if u.IsBoss then 1.4 else 2.5); u.VulnerableMult = 1.25; applyDamage(nil, u, def.ImpactDamage or 180, false)
				end
			end
		end
	elseif dropId == "EnergyOrb" then
		broadcastVFX("CastEnergyOrb", { Position = cPos, Color = def.Color }); orbAtkUntil = now + 5.0
		for _, a in ipairs(units) do
			if a.Team == "Ally" and a.HP > 0 then
				local wasStun = now < a.StunnedUntil; a.StunnedUntil = 0
				a.HP = math.min(a.MaxHP, a.HP + math.floor(a.MaxHP * 0.22)); a.Energy = math.min(a.MaxEnergy, a.Energy + 35); updateUnitVisuals(a)
				if wasStun then broadcastVFX("AllyCleanse", { Kind = "Stun", Position = a.WorldPos + Vector3.new(0, 3.2, 0), TargetUid = a.Uid, Text = "GIẢI CHOÁNG!", Color = def.Color }) end
			end
		end
	elseif dropId == "ThunderScroll" then
		broadcastVFX("DropCast", { DropId = "ThunderScroll", Position = cPos, Color = def.Color })
		for _, u in ipairs(units) do
			if u.Team == "Enemy" and u.HP > 0 and cellDistance(u.Col, u.Row, col, row) <= def.AoERadiusCells then
				u.StunnedUntil = math.max(u.StunnedUntil, now + (def.StunDuration or 1.5))
				applyDamage(nil, u, def.ImpactDamage or 360, true)
			end
		end
		broadcastBanner("⚡ CUỘN ẤN LÔI: Giáng Sét 3x3 + Choáng 1.5s!", "Success")
	elseif dropId == "VortexOrb" then
		broadcastVFX("DropCast", { DropId = "VortexOrb", Position = cPos, Color = def.Color })
		local pulled: { UnitRuntime } = {}
		for _, u in ipairs(units) do
			if u.Team == "Enemy" and u.HP > 0 and cellDistance(u.Col, u.Row, col, row) <= def.AoERadiusCells then
				table.insert(pulled, u)
			end
		end
		table.sort(pulled, function(a, b) return cellDistance(a.Col, a.Row, col, row) < cellDistance(b.Col, b.Row, col, row) end)
		for _, e in ipairs(pulled) do
			if e.HP > 0 then
				local oldK = cellKey(e.Col, e.Row)
				if cellOccupancy[oldK] == e.Uid then cellOccupancy[oldK] = nil end
				local nc, nr = findNearestFreeCell(col, row, nil, e.Uid)
				e.Col = nc; e.Row = nr; e.ReservedCol = nc; e.ReservedRow = nr
				cellOccupancy[cellKey(nc, nr)] = e.Uid
				e.TargetPos = unitWorldFloorPos(nc, nr)
				applyDamage(nil, e, def.ImpactDamage or 160, false)
			end
		end
		broadcastBanner("🌀 CẦU TRỌNG LỰC: Hút gom quái 5x5 + 160 DMG!", "Success")
	end
	if tutorialEnabled and not tutorialCompletedSteps[7] and elementalTutIndex >= 1 and elementalTutIndex <= #elementalTutQueue and dropId == elementalTutQueue[elementalTutIndex] then
		tutorialPaused = false
		if elementalTutIndex < #elementalTutQueue then
			elementalTutIndex += 1
			elementalTutStage = "None"
			tutorialStep = 0; tutorialSubStep = ""; syncTutorialToAll()
			elementalTutSpawnToken += 1
			local tok = elementalTutSpawnToken
			task.delay(1.2, function()
				if tok == elementalTutSpawnToken and phase == "Combat" and not tutorialCompletedSteps[7] then
					ensureElementalTutDropActive()
				end
			end)
		else
			elementalTutStage = "None"
			completeTutorialStep(7, 75, 0, true)
		end
	end
	ProtoGridEngine.PushStateToAll()
end

function ProtoGridEngine.SelectPreBossBuff(_player: Player, buffId: any)
	if phase ~= "BuffSelect" or typeof(buffId) ~= "string" then return end
	local valid = false; for _, id in ipairs(offeredBuffIds) do if id == buffId then valid = true; break end end
	if not valid then return end
	if not activeBuffs[buffId] then
		table.insert(selectedBuffOrder, buffId)
	end
	activeBuffs[buffId] = true
	if buffId == "AegisBlessing" then for k in pairs(allyCarryoverHP) do allyCarryoverHP[k] = 999999 end end
	if currentFloor == 3 and currentRound < ProtoConfig.TOTAL_ROUNDS and burnedCount < #ProtoConfig.FLOOR3_BURN_STRUCTURES then
		broadcastBanner("ĐÃ CHỌN BUFF: " .. ProtoConfig.Buffs[buffId].Title, "Success")
		enterRaidBurnPhase()
		return
	end
	setupRound(currentRound + 1, false); if autoMode then autoAdvanceTimer = if currentFloor == 2 then 5.0 else 2.5 end
	if currentFloor == 2 then
		broadcastBanner("ĐÃ CHỌN BUFF: " .. ProtoConfig.Buffs[buffId].Title .. " | NGHỈ GIỮA ĐỢT: +10% HP!", "Success")
	else
		broadcastBanner("ĐÃ CHỌN BUFF: " .. ProtoConfig.Buffs[buffId].Title, "Success")
	end
	ProtoGridEngine.PushStateToAll()
end

function ProtoGridEngine.TriggerManualBuff(_player: Player)
	-- Manual [BUFF] removed in favor of passive Pre-Boss Active Buffs (safe no-op)
end

function ProtoGridEngine.TransferEnergyTether(_player: Player, srcUid: any, tgtUid: any)
	if phase ~= "Combat" or typeof(srcUid) ~= "string" or typeof(tgtUid) ~= "string" or srcUid == tgtUid then return end
	local now = os.clock(); if now < tetherCooldownUntil then return end
	local src: UnitRuntime? = nil; local tgt: UnitRuntime? = nil
	for _, u in ipairs(units) do if u.Team == "Ally" and u.HP > 0 then if u.Uid == srcUid then src = u elseif u.Uid == tgtUid then tgt = u end end end
	if not src or not tgt then return end
	tetherCooldownUntil = now + 8.0; tgt.Energy = tgt.MaxEnergy; updateUnitVisuals(tgt)
	broadcastVFX("EnergyTether", { From = src.WorldPos + Vector3.new(0, 2.8, 0), To = tgt.WorldPos + Vector3.new(0, 2.8, 0) })
	completeTutorialStep(6, 50, 0, true)
	if tutorialEnabled and not tutorialCompletedSteps[7] and currentRound >= 2 and currentRound < ProtoConfig.TOTAL_ROUNDS then
		ensureElementalTutDropActive()
	end
	ProtoGridEngine.PushStateToAll()
end

function ProtoGridEngine.PlaceTargetFlag(_player: Player, enemyUid: any)
	if phase ~= "Combat" or typeof(enemyUid) ~= "string" then return end
	local now = os.clock(); if now < flagCooldownUntil then return end
	for _, u in ipairs(units) do
		if u.Team == "Enemy" and u.HP > 0 and u.Uid == enemyUid then
			flagCooldownUntil = now + 10.0; focusedEnemyUid = u.Uid; focusedEnemyUntil = now + 5.0
			broadcastVFX("TargetFlag", { Position = u.WorldPos + Vector3.new(0, 0.2, 0), Duration = 5.0 })
			completeTutorialStep(5, 50, 0, true); broadcastBanner("CỜ MỤC TIÊU: Dồn hỏa lực vào " .. u.Name .. " (+15% DMG)!", "Warning"); ProtoGridEngine.PushStateToAll(); return
		end
	end
end

function ProtoGridEngine.SubmitKeyQTEResult(_player: Player, qteId: any, success: any)
	if not activeQTE or activeQTE.Id ~= qteId then return end; activeQTE = nil
	local now = os.clock(); bossSpecialBusy = false; bossNextSpecialType = "Shockwave"; bossNextSpecialAt = now + ProtoConfig.BOSS_SPECIAL_MIN_GAP_SEC
	if success == true then
		for _, u in ipairs(units) do if u.IsBoss and u.HP > 0 then u.StunnedUntil = now + 2.5; applyDamage(nil, u, 950, true) end end
		broadcastBanner("PHÁ CHIÊU CUỐI BOSS THÀNH CÔNG! (-950 HP + CHOÁNG 2.5s)!", "Success")
	else
		for _, a in ipairs(units) do
			if a.Team == "Ally" and a.HP > 0 then
				if a.IsImmortal then
					a.HP = a.MaxHP
				else
					applyDamage(nil, a, 120, false)
				end
			end
		end
		broadcastBanner("PHÁ CHIÊU THẤT BẠI! Toàn đội chịu sát thương!", "Danger")
	end
	completeTutorialStep(9, if success == true then 50 else 0, 0, true)
	ProtoGridEngine.PushStateToAll()
end

function ProtoGridEngine.ClickEvolutionTarget(_player: Player, _uid: any) end
function ProtoGridEngine.ReportShockwaveDodge(player: Player) playerDodgeWindow[player] = os.clock() + 0.65 end
function ProtoGridEngine.HandlePlayerRemoving(player: Player)
	removeRaidTorch(player)
	activePlayers[player] = nil; playerDodgeWindow[player] = nil; ownedBagByPlayer[player] = nil; clearedFloorsByPlayer[player] = nil
	player:SetAttribute("InSeason1Floor1", false); player:SetAttribute("InFloor1Battle", false)
end

function ProtoGridEngine.Init(handles: ProtoMapBuilder.MapHandles, engineRemotes: EngineRemotes)
	mapHandles = handles; remotes = engineRemotes
	deployedRoster = makeFallbackRoster(); resetDefaultLayout(); setupRound(1, true)
	RunService.Heartbeat:Connect(function(dt: number)
		if next(activePlayers) == nil then return end
		local now = os.clock()
		if phase == "Prep" and autoMode and autoAdvanceTimer > 0 and not (currentFloor == 1 and tutorialEnabled and currentRound == 1 and tutorialStep >= 1 and tutorialStep <= 4) and not (currentFloor == 2 and floor2MiniTutActive and not floor2BarricadeTutDone) then
			autoAdvanceTimer -= dt
			if autoAdvanceTimer <= 0 then autoAdvanceTimer = 0; ProtoGridEngine.StartRound(next(activePlayers) :: Player) end
		elseif phase == "Combat" then
			stepCombat(dt, now)
		elseif phase == "RaidBurn" then
			burnPhaseTimer -= dt
			if burnPhaseTimer <= 0 then
				finishRaidBurnPhase()
			end
		end
		syncAccum += dt
		if syncAccum >= 0.45 then syncAccum = 0; ProtoGridEngine.PushStateToAll() end
	end)
end

return ProtoGridEngine