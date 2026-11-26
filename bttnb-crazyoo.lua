

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")
local Workspace = game:GetService("Workspace")
local Stats = game:GetService("Stats")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	task.wait(0.05)
	LocalPlayer = Players.LocalPlayer
end

local IS_MOBILE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local function resolveUiParent()
	local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui") or LocalPlayer:FindFirstChild("PlayerGui")
	if pg then
		return pg
	end
	if typeof(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and hui then
			return hui
		end
	end
	local okCore, core = pcall(function()
		return CoreGui
	end)
	if okCore and core then
		return core
	end
	return LocalPlayer
end

local UiParent = resolveUiParent()

pcall(function()
	for _, container in ipairs({ UiParent, LocalPlayer:FindFirstChildOfClass("PlayerGui"), CoreGui }) do
		if container then
			local old = container:FindFirstChild("BttnbCrazyooFullRed")
			if old then
				old:Destroy()
			end
		end
	end
end)

--// STATE (AUTO STEAL REMOVED, ANTIFLING OFF BY DEFAULT, ESP ALL & ANTIKICK ADDED)
local State = {
	-- 01 / MOVE
	NormalSpeed = 32,
	CarrySpeed = 26,
	LaggerNormalSpeed = 15,
	LaggerCarrySpeed = 20,
	InfJump = false,
	CarrySpd = false,
	AutoLeft = false,
	AutoRight = false,
	LaggerNormal = false,
	LaggerCarry = false,

	-- 02 / COMBAT
	AntiBat = false,
	AntiFling = false,
	AntiKick = true,
	AntiRagdoll = "Off",
	AntiDie = false,
	AntiDown = false,
	Unwalk = false,
	BatBypass = false,
	BypassSpeed = 34,
	LockEnemy = false,
	LockRange = 16,
	BatCounter = false,
	BatCounterV2 = false,
	MedusaCounter = false,
	DropBrainrot = false,
	DropMode = "Fling",
	DropBr = false,
	TpBate = false,

	-- 03 / LOOK
	Background = "Scene 01",
	LockUi = false,
	HideButton = false,
	LockMobileButtons = true,
	HalloweenEffects = false,
	UiScale = 90,
	AnimPack = "Off",
	Outfit = "OFF",
	BestAvatars = "OFF",
	TitleColor = "Red",
	VividGraphics = true,
	StretchRez = false,
	AntiLag = true,
	SkyTheme = "Off",
	AxeMod = true,
	EspAll = false,

	-- UI
	Tab = "MOVE",
	Open = true,
}

local hiddenBatParts = {}
local activeAxeModels = {}
local savedAnimIds = {}
local espEntries = {}
local lastEquipTick = 0
local lastStrikeTick = 0
local lastJumpTick = 0
local lastAntiDownTick = 0
local lastAxeAudioTick = 0
local lastPerfTick = 0
local lastEspTick = 0
local antiLagDone = false

local function getChar()
	return LocalPlayer.Character
end

local function getRoot()
	local char = getChar()
	if not char then return nil end
	return char:FindFirstChild("HumanoidRootPart") or char:FindFirstChildWhichIsA("BasePart")
end

local function getHum()
	local char = getChar()
	if not char then return nil end
	return char:FindFirstChildOfClass("Humanoid")
end

local function applyAntiDieHealth(hum)
	if not hum then return end
	if State.AntiDie then
		pcall(function()
			hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
			if hum.MaxHealth ~= math.huge then
				hum.MaxHealth = math.huge
			end
			if hum.Health <= 0 or hum.Health ~= math.huge then
				hum.Health = math.huge
			end
		end)
	else
		pcall(function()
			hum:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
			if hum.MaxHealth == math.huge then
				hum.MaxHealth = 100
				if hum.Health > 100 or hum.Health == math.huge then
					hum.Health = 100
				end
			end
		end)
	end
end

local function isBatTool(tool)
	if not tool or not tool:IsA("Tool") then return false end
	local n = tool.Name:lower()
	if n:find("bat") or n:find("club") or n:find("mallet") or n:find("hammer") or n:find("axe") then
		return true
	end
	if tool:FindFirstChild("Handle") or tool:FindFirstChildWhichIsA("BasePart") then
		return true
	end
	return false
end

local function ensureBatEquipped()
	if os.clock() - lastEquipTick < 0.35 then return nil end
	local char = getChar()
	local hum = getHum()
	if not char or not hum or hum.Health <= 0 then return nil end

	for _, obj in ipairs(char:GetChildren()) do
		if isBatTool(obj) then
			return obj
		end
	end

	local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
	if not bp then return nil end

	local targetTool = nil
	for _, obj in ipairs(bp:GetChildren()) do
		if obj:IsA("Tool") then
			local low = obj.Name:lower()
			if low:find("bat") or low:find("club") or low:find("mallet") or low:find("hammer") then
				targetTool = obj
				break
			elseif not targetTool then
				targetTool = obj
			end
		end
	end

	if targetTool then
		lastEquipTick = os.clock()
		pcall(function()
			hum:EquipTool(targetTool)
		end)
		return targetTool
	end

	return nil
end

local function isCarrying()
	local char = getChar()
	if not char then return false end
	for _, obj in ipairs(char:GetChildren()) do
		if obj:IsA("Tool") then
			local low = obj.Name:lower()
			if not low:find("bat") and not low:find("axe") and not low:find("medusa") and not low:find("club") then
				return true
			end
		end
	end
	for _, v in pairs(char:GetAttributes()) do
		if type(v) == "boolean" and v == true then
			return true
		end
	end
	return false
end

--// ESP ALL (HIGHLIGHT + OVERHEAD NAME & DISTANCE FOR ALL PLAYERS)
local function clearPlayerEsp(plr)
	local entry = espEntries[plr]
	if not entry then return end
	if entry.highlight and entry.highlight.Parent then
		pcall(function() entry.highlight:Destroy() end)
	end
	if entry.billboard and entry.billboard.Parent then
		pcall(function() entry.billboard:Destroy() end)
	end
	espEntries[plr] = nil
end

local function clearAllEsp()
	for plr in pairs(espEntries) do
		clearPlayerEsp(plr)
	end
end

local function ensurePlayerEsp(plr)
	if plr == LocalPlayer then return nil end
	local char = plr.Character
	if not char or not char.Parent then
		clearPlayerEsp(plr)
		return nil
	end
	local headOrRoot = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart") or char:FindFirstChildWhichIsA("BasePart")
	if not headOrRoot then
		return nil
	end

	local entry = espEntries[plr]
	if not entry or entry.char ~= char then
		clearPlayerEsp(plr)

		local hl = Instance.new("Highlight")
		hl.Name = "BttnbEspHighlight"
		hl.Adornee = char
		hl.FillColor = Color3.fromRGB(224, 28, 50)
		hl.FillTransparency = 0.68
		hl.OutlineColor = Color3.fromRGB(255, 88, 108)
		hl.OutlineTransparency = 0.1
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = char

		local bb = Instance.new("BillboardGui")
		bb.Name = "BttnbEspTag"
		bb.Adornee = headOrRoot
		bb.Size = UDim2.new(0, 110, 0, 22)
		bb.StudsOffset = Vector3.new(0, 2.4, 0)
		bb.AlwaysOnTop = true
		bb.Parent = headOrRoot

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, 0, 1, 0)
		lbl.BackgroundColor3 = Color3.fromRGB(12, 10, 14)
		lbl.BackgroundTransparency = 0.25
		lbl.BorderSizePixel = 0
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 9
		lbl.TextColor3 = Color3.fromRGB(255, 96, 114)
		lbl.Text = plr.DisplayName
		lbl.Parent = bb
		Instance.new("UICorner", lbl).CornerRadius = UDim.new(0, 5)

		entry = {
			char = char,
			root = char:FindFirstChild("HumanoidRootPart") or headOrRoot,
			highlight = hl,
			billboard = bb,
			label = lbl,
			displayName = plr.DisplayName,
		}
		espEntries[plr] = entry
	end

	return entry
end

local function refreshEspAll()
	if not State.EspAll then
		clearAllEsp()
		return
	end

	local myRoot = getRoot()
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			local entry = ensurePlayerEsp(plr)
			if entry and entry.label then
				local distText = ""
				local tRoot = entry.root or (entry.char and (entry.char:FindFirstChild("HumanoidRootPart") or entry.char:FindFirstChildWhichIsA("BasePart")))
				if myRoot and tRoot then
					local d = math.floor((tRoot.Position - myRoot.Position).Magnitude)
					distText = string.format(" • %dm", d)
				end
				entry.label.Text = entry.displayName .. distText
			end
		end
	end

	for plr in pairs(espEntries) do
		if plr.Parent ~= Players then
			clearPlayerEsp(plr)
		end
	end
end

Players.PlayerRemoving:Connect(function(plr)
	clearPlayerEsp(plr)
end)

--// BIGGER AXE SOUND ENGINE
local SfxFolder = Instance.new("Folder")
SfxFolder.Name = "BttnbBigAxeSfx"
pcall(function()
	SfxFolder.Parent = SoundService
end)

local function makeSfx(id, vol, pitch)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol or 0.9
	s.PlaybackSpeed = pitch or 1
	s.Parent = SfxFolder
	return s
end

local AxeSwingSfx = makeSfx("rbxassetid://12222208", 0.9, 0.58)
local AxeChopSfx = makeSfx("rbxassetid://461532683", 1.0, 0.72)
local UiTapSfx = makeSfx("rbxassetid://6895079853", 0.5, 1.1)

local function playSfx(kind)
	if kind == "ui" then
		pcall(function()
			UiTapSfx.TimePosition = 0
			UiTapSfx:Play()
		end)
		return
	end
	if not State.AxeMod then return end
	if os.clock() - lastAxeAudioTick < 0.1 then return end
	lastAxeAudioTick = os.clock()
	pcall(function()
		if kind == "chop" then
			AxeChopSfx.PlaybackSpeed = 0.68 + (math.random(-5, 5) * 0.01)
			AxeChopSfx.TimePosition = 0
			AxeChopSfx:Play()
		elseif kind == "swing" then
			AxeSwingSfx.PlaybackSpeed = 0.56 + (math.random(-4, 4) * 0.01)
			AxeSwingSfx.TimePosition = 0
			AxeSwingSfx:Play()
		end
	end)
end

--// BIGGER AXE VISUALS
local function clearAxeVisuals()
	for model in pairs(activeAxeModels) do
		if model and model.Parent then
			pcall(function() model:Destroy() end)
		end
		activeAxeModels[model] = nil
	end
	for part, origTrans in pairs(hiddenBatParts) do
		if part and part.Parent then
			pcall(function() part.LocalTransparencyModifier = origTrans end)
		end
		hiddenBatParts[part] = nil
	end
end

local function attachBigAxeToTool(tool)
	if not tool or not tool:IsA("Tool") then return end
	if tool:FindFirstChild("BttnbBigAxeModel") then return end
	local handle = tool:FindFirstChild("Handle") or tool:FindFirstChildWhichIsA("BasePart")
	if not handle then return end

	for _, desc in ipairs(tool:GetDescendants()) do
		if desc:IsA("BasePart") and desc ~= handle then
			if hiddenBatParts[desc] == nil then
				hiddenBatParts[desc] = desc.LocalTransparencyModifier
			end
			pcall(function() desc.LocalTransparencyModifier = 1 end)
		elseif desc:IsA("SpecialMesh") and desc.Parent == handle then
			pcall(function() desc.Scale = Vector3.new(0.15, 0.15, 0.15) end)
		end
	end

	local axeModel = Instance.new("Model")
	axeModel.Name = "BttnbBigAxeModel"
	axeModel.Parent = tool

	local shaft = Instance.new("Part")
	shaft.Name = "BigShaft"
	shaft.Size = Vector3.new(0.32, 6.4, 0.32)
	shaft.Material = Enum.Material.Metal
	shaft.Color = Color3.fromRGB(18, 16, 20)
	shaft.CanCollide = false
	shaft.Massless = true
	shaft.Parent = axeModel

	local pommel = Instance.new("Part")
	pommel.Name = "BigPommel"
	pommel.Size = Vector3.new(0.46, 0.55, 0.46)
	pommel.Material = Enum.Material.DiamondPlate
	pommel.Color = Color3.fromRGB(175, 22, 40)
	pommel.CanCollide = false
	pommel.Massless = true
	pommel.Parent = axeModel

	local head = Instance.new("Part")
	head.Name = "BigHead"
	head.Size = Vector3.new(0.45, 1.85, 1.55)
	head.Material = Enum.Material.DiamondPlate
	head.Color = Color3.fromRGB(42, 38, 46)
	head.CanCollide = false
	head.Massless = true
	head.Parent = axeModel

	local blade = Instance.new("Part")
	blade.Name = "BigBlade"
	blade.Size = Vector3.new(0.2, 2.55, 2.35)
	blade.Material = Enum.Material.Neon
	blade.Color = Color3.fromRGB(240, 28, 52)
	blade.CanCollide = false
	blade.Massless = true
	blade.Parent = axeModel

	local spike = Instance.new("Part")
	spike.Name = "BigSpike"
	spike.Size = Vector3.new(0.28, 0.72, 1.35)
	spike.Material = Enum.Material.Metal
	spike.Color = Color3.fromRGB(190, 24, 44)
	spike.CanCollide = false
	spike.Massless = true
	spike.Parent = axeModel

	local function weld(a, b, cf)
		local w = Instance.new("Weld")
		w.Part0 = a
		w.Part1 = b
		w.C0 = cf
		w.Parent = b
	end

	weld(handle, shaft, CFrame.new(0, 0.65, 0) * CFrame.Angles(math.rad(90), 0, 0))
	weld(shaft, pommel, CFrame.new(0, -3.1, 0))
	weld(shaft, head, CFrame.new(0, 2.45, 0.55))
	weld(head, blade, CFrame.new(0, 0, 1.45) * CFrame.Angles(math.rad(10), 0, 0))
	weld(head, spike, CFrame.new(0, 0.15, -1.15) * CFrame.Angles(math.rad(-22), 0, 0))

	axeModel.PrimaryPart = shaft
	activeAxeModels[axeModel] = true
end

local function refreshAxeVisuals()
	if not State.AxeMod then
		clearAxeVisuals()
		return
	end
	local char = getChar()
	if char then
		for _, c in ipairs(char:GetChildren()) do
			if c:IsA("Tool") then attachBigAxeToTool(c) end
		end
	end
	local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
	if bp then
		for _, item in ipairs(bp:GetChildren()) do
			if item:IsA("Tool") then attachBigAxeToTool(item) end
		end
	end
end

--// FLIGHT FORCES
local function clearFlyForces(root)
	if not root then return end
	for _, name in ipairs({ "BttnbRedBV", "BttnbRedBG" }) do
		local obj = root:FindFirstChild(name)
		if obj then
			pcall(function() obj:Destroy() end)
		end
	end
end

local function ensureFlyForces(root)
	local bv = root:FindFirstChild("BttnbRedBV")
	if not bv then
		bv = Instance.new("BodyVelocity")
		bv.Name = "BttnbRedBV"
		bv.MaxForce = Vector3.new(1e5, 0, 1e5)
		bv.Velocity = Vector3.zero
		bv.Parent = root
	end
	local bg = root:FindFirstChild("BttnbRedBG")
	if not bg then
		bg = Instance.new("BodyGyro")
		bg.Name = "BttnbRedBG"
		bg.MaxTorque = Vector3.new(0, 1e5, 0)
		bg.P = 8000
		bg.CFrame = root.CFrame
		bg.Parent = root
	end
	return bv, bg
end

--// TP DOWN (STRICTLY ABOVE GROUND, NEVER UNDER GROUND)
local function tpDownAboveGround()
	local root = getRoot()
	local char = getChar()
	if not root or not char then return false end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { char }

	local hit = Workspace:Raycast(root.Position + Vector3.new(0, 1, 0), Vector3.new(0, -600, 0), rayParams)
	local safeY = hit and (hit.Position.Y + 3.2) or (root.Position.Y - 4)

	pcall(function()
		clearFlyForces(root)
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = CFrame.new(root.Position.X, safeY, root.Position.Z) * root.CFrame.Rotation
	end)
	return true
end

--// TARGETING & BYPASS STRIKE (MOBILE TOUCH SAFE)
local function getClosestOpponent(maxDist)
	local root = getRoot()
	if not root then return nil, nil, math.huge end

	local bestPlr, bestRoot, bestDist = nil, nil, math.huge
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and plr.Character then
			local hum = plr.Character:FindFirstChildOfClass("Humanoid")
			local pRoot = plr.Character:FindFirstChild("HumanoidRootPart") or plr.Character:FindFirstChildWhichIsA("BasePart")
			if pRoot and (not hum or hum.Health > 0) then
				local d = (pRoot.Position - root.Position).Magnitude
				if (not maxDist or d <= maxDist) and d < bestDist then
					bestDist = d
					bestPlr = plr
					bestRoot = pRoot
				end
			end
		end
	end
	return bestPlr, bestRoot, bestDist
end

local function triggerBypassStrike(targetRoot)
	if os.clock() - lastStrikeTick < 0.14 then return end
	lastStrikeTick = os.clock()

	local char = getChar()
	local root = getRoot()
	if not char or not root or not targetRoot then return end

	local tool = ensureBatEquipped() or char:FindFirstChildOfClass("Tool")
	if State.AxeMod and tool then
		attachBigAxeToTool(tool)
	end

	playSfx("chop")

	if tool then
		pcall(function() tool:Activate() end)
	end

	if not IS_MOBILE and typeof(mouse1click) == "function" then
		pcall(mouse1click)
	end
end

--// DUEL ANTI-KICK SMOOTHER + ANTI-DIE + ANTI-DOWN + ANTIFLING
local function runAntiDownStep()
	if os.clock() - lastAntiDownTick < 0.25 then return end
	lastAntiDownTick = os.clock()

	local char = getChar()
	local hum = getHum()
	if not char or not hum then return end

	applyAntiDieHealth(hum)

	if hum.Health <= 0 then return end

	if State.AntiDown or State.AntiRagdoll ~= "Off" then
		pcall(function()
			if hum.PlatformStand then
				hum.PlatformStand = false
			end
		end)
	end

	if State.Unwalk then
		local animator = hum:FindFirstChildOfClass("Animator")
		if animator then
			for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
				local n = (tr.Animation and tr.Animation.Name or ""):lower()
				if n:find("walk") or n:find("run") then
					pcall(function() tr:Stop(0.08) end)
				end
			end
		end
	end

	local root = getRoot()
	if root then
		local maxVel = State.AntiKick and 145 or (State.AntiFling and 260 or nil)
		if maxVel and root.AssemblyLinearVelocity.Magnitude > maxVel then
			pcall(function()
				root.AssemblyLinearVelocity = root.AssemblyLinearVelocity.Unit * (maxVel * 0.65)
			end)
		end
	end
end

UserInputService.JumpRequest:Connect(function()
	if not State.InfJump then return end
	if os.clock() - lastJumpTick < 0.2 then return end

	local hum = getHum()
	local root = getRoot()
	if not hum or not root or hum.Health <= 0 then return end

	local st = hum:GetState()
	local airborne = (st == Enum.HumanoidStateType.Freefall)
		or (st == Enum.HumanoidStateType.Jumping)
		or (hum.FloorMaterial == Enum.Material.Air)

	if airborne then
		lastJumpTick = os.clock()
		pcall(function()
			local liftVel = math.clamp(hum.JumpPower > 0 and hum.JumpPower * 0.8 or 36, 30, 42)
			root.AssemblyLinearVelocity = Vector3.new(
				root.AssemblyLinearVelocity.X,
				math.max(root.AssemblyLinearVelocity.Y * 0.4, liftVel),
				root.AssemblyLinearVelocity.Z
			)
		end)
	end
end)

--// ANIM PACK & GRAPHICS HELPERS
local AnimSets = {
	Ninja = {
		RunAnim = "rbxassetid://656118852",
		WalkAnim = "rbxassetid://656121766",
		JumpAnim = "rbxassetid://656117878",
	},
	Cartoony = {
		RunAnim = "rbxassetid://782842708",
		WalkAnim = "rbxassetid://782843345",
		JumpAnim = "rbxassetid://782847020",
	},
	Zombie = {
		RunAnim = "rbxassetid://616163682",
		WalkAnim = "rbxassetid://616168032",
		JumpAnim = "rbxassetid://616161997",
	},
}

local function applyAnimPack()
	local char = getChar()
	if not char then return end
	local animate = char:FindFirstChild("Animate")
	if not animate then return end

	if State.AnimPack == "Off" then
		for obj, origId in pairs(savedAnimIds) do
			if obj and obj.Parent then
				pcall(function() obj.AnimationId = origId end)
			end
		end
		return
	end

	local pack = AnimSets[State.AnimPack]
	if not pack then return end
	for _, desc in ipairs(animate:GetDescendants()) do
		if desc:IsA("Animation") then
			if savedAnimIds[desc] == nil then
				savedAnimIds[desc] = desc.AnimationId
			end
			local key = desc.Parent and desc.Parent.Name or ""
			if key == "Run" and pack.RunAnim then
				pcall(function() desc.AnimationId = pack.RunAnim end)
			elseif key == "Walk" and pack.WalkAnim then
				pcall(function() desc.AnimationId = pack.WalkAnim end)
			elseif key == "Jump" and pack.JumpAnim then
				pcall(function() desc.AnimationId = pack.JumpAnim end)
			end
		end
	end
end

local function applyGraphicsTuning()
	if State.AntiLag and not antiLagDone then
		antiLagDone = true
		pcall(function()
			Lighting.GlobalShadows = false
			Lighting.FogEnd = 100000
		end)
	end
	if State.VividGraphics then
		pcall(function()
			Lighting.Brightness = 2.15
			Lighting.ExposureCompensation = 0.12
		end)
	end
	pcall(function()
		if State.SkyTheme == "Nightfall" then
			Lighting.ClockTime = 0
			Lighting.Ambient = Color3.fromRGB(45, 35, 65)
		elseif State.SkyTheme == "Crimson Sky" then
			Lighting.ClockTime = 18.5
			Lighting.Ambient = Color3.fromRGB(85, 22, 30)
		else
			Lighting.ClockTime = 14
			Lighting.Ambient = Color3.fromRGB(70, 70, 75)
		end
	end)
end

applyGraphicsTuning()

--// DARK OBSIDIAN + RED MOBILE UI
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BttnbCrazyooFullRed"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = UiParent

local C_OBS = Color3.fromRGB(10, 10, 13)
local C_PANEL = Color3.fromRGB(17, 14, 18)
local C_ROW = Color3.fromRGB(24, 19, 23)
local C_RED = Color3.fromRGB(224, 28, 50)
local C_RED_DIM = Color3.fromRGB(120, 20, 34)
local C_RED_GLOW = Color3.fromRGB(255, 76, 96)
local C_TEXT = Color3.fromRGB(250, 244, 246)
local C_SUB = Color3.fromRGB(176, 156, 162)

local function styleBox(obj, bg, borderCol, rad, thick)
	obj.BackgroundColor3 = bg
	obj.BorderSizePixel = 0
	Instance.new("UICorner", obj).CornerRadius = UDim.new(0, rad or 8)
	local st = Instance.new("UIStroke")
	st.Color = borderCol
	st.Thickness = thick or 1.3
	st.Parent = obj
	return st
end

local function attachDrag(target, isLockedFn)
	local activeTouch = nil
	local originInputPos = nil
	local originFramePos = nil

	target.InputBegan:Connect(function(input)
		if isLockedFn and isLockedFn() then return end
		if activeTouch == nil and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType.MouseButton1) then
			activeTouch = input
			originInputPos = input.Position
			originFramePos = target.Position
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if activeTouch and input == activeTouch then
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType.MouseMovement then
				local delta = input.Position - originInputPos
				target.Position = UDim2.new(
					originFramePos.X.Scale,
					originFramePos.X.Offset + delta.X,
					originFramePos.Y.Scale,
					originFramePos.Y.Offset + delta.Y
				)
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if activeTouch and input == activeTouch then
			activeTouch = nil
		end
	end)
end

-- Top Status Strip
local TopStrip = Instance.new("Frame")
TopStrip.Name = "TopStrip"
TopStrip.Size = UDim2.new(0, 176, 0, 30)
TopStrip.Position = UDim2.new(1, -186, 0, 8)
TopStrip.Active = true
TopStrip.Parent = ScreenGui
styleBox(TopStrip, C_OBS, C_RED, 8, 1.35)
attachDrag(TopStrip, function() return State.LockUi end)

local TopStatus = Instance.new("TextLabel")
TopStatus.Size = UDim2.new(1, -10, 0, 14)
TopStatus.Position = UDim2.new(0, 6, 0, 2)
TopStatus.BackgroundTransparency = 1
TopStatus.Font = Enum.Font.GothamBlack
TopStatus.TextSize = 9
TopStatus.TextXAlignment = Enum.TextXAlignment.Left
TopStatus.TextColor3 = C_RED_GLOW
TopStatus.Text = "BTTNB-CRAZYOO"
TopStatus.Parent = TopStrip

local TopPerf = Instance.new("TextLabel")
TopPerf.Size = UDim2.new(1, -10, 0, 12)
TopPerf.Position = UDim2.new(0, 6, 0, 15)
TopPerf.BackgroundTransparency = 1
TopPerf.Font = Enum.Font.GothamMedium
TopPerf.TextSize = 8
TopPerf.TextXAlignment = Enum.TextXAlignment.Left
TopPerf.TextColor3 = C_SUB
TopPerf.Text = "60 FPS • PING 45 MS"
TopPerf.Parent = TopStrip

-- Right-Side 3x3 Quick Action Grid
local SideDock = Instance.new("Frame")
SideDock.Name = "SideDock"
SideDock.Size = UDim2.new(0, 168, 0, 156)
SideDock.Position = UDim2.new(1, -176, 0, 44)
SideDock.Active = true
SideDock.Parent = ScreenGui
styleBox(SideDock, C_OBS, C_RED, 9, 1.4)
attachDrag(SideDock, function() return State.LockMobileButtons end)

local sideGrid = Instance.new("UIGridLayout")
sideGrid.CellSize = UDim2.new(0, 50, 0, 46)
sideGrid.CellPadding = UDim2.new(0, 4, 0, 4)
sideGrid.FillDirectionMaxCells = 3
sideGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
sideGrid.VerticalAlignment = Enum.VerticalAlignment.Center
sideGrid.Parent = SideDock

local sideTileUpdaters = {}
local function syncAllSideTiles()
	for _, fn in ipairs(sideTileUpdaters) do
		fn()
	end
end

local function makeSideTile(title, instantOnly, getOn, onPress)
	local b = Instance.new("TextButton")
	b.Font = Enum.Font.GothamBold
	b.TextSize = 8
	b.TextWrapped = true
	b.Parent = SideDock
	local st = styleBox(b, C_ROW, C_RED_DIM, 6, 1.1)

	local function refresh()
		local on = getOn and getOn() or false
		if on then
			b.BackgroundColor3 = C_RED
			b.TextColor3 = C_TEXT
			st.Color = C_RED_GLOW
			b.Text = title .. "\nON"
		else
			b.BackgroundColor3 = C_ROW
			b.TextColor3 = C_SUB
			st.Color = C_RED_DIM
			b.Text = instantOnly and (title .. "\nGO") or (title .. "\nOFF")
		end
	end

	table.insert(sideTileUpdaters, refresh)
	refresh()
	b.MouseButton1Click:Connect(function()
		playSfx("ui")
		onPress()
		syncAllSideTiles()
	end)
end

-- Main Mobile Window
local MainWin = Instance.new("Frame")
MainWin.Name = "MainWin"
MainWin.Size = UDim2.new(0, 218, 0, 290)
MainWin.Position = UDim2.new(0, 10, 0, 12)
MainWin.Active = true
MainWin.Parent = ScreenGui
styleBox(MainWin, C_OBS, C_RED, 10, 1.5)
attachDrag(MainWin, function() return State.LockUi end)

local ReopenPill = Instance.new("TextButton")
ReopenPill.Name = "ReopenPill"
ReopenPill.Size = UDim2.new(0, 114, 0, 28)
ReopenPill.Position = UDim2.new(0, 10, 0, 12)
ReopenPill.Visible = false
ReopenPill.Font = Enum.Font.GothamBlack
ReopenPill.TextSize = 9
ReopenPill.TextColor3 = C_RED_GLOW
ReopenPill.Text = "BTTNB-CRAZYOO"
ReopenPill.Parent = ScreenGui
styleBox(ReopenPill, C_OBS, C_RED, 8, 1.4)
attachDrag(ReopenPill, function() return State.LockUi end)

local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 28)
Header.BackgroundColor3 = Color3.fromRGB(36, 10, 16)
Header.BorderSizePixel = 0
Header.Parent = MainWin
Instance.new("UICorner", Header).CornerRadius = UDim.new(0, 10)

local HeaderLbl = Instance.new("TextLabel")
HeaderLbl.Size = UDim2.new(1, -34, 1, 0)
HeaderLbl.Position = UDim2.new(0, 9, 0, 0)
HeaderLbl.BackgroundTransparency = 1
HeaderLbl.Font = Enum.Font.GothamBlack
HeaderLbl.TextSize = 10
HeaderLbl.TextXAlignment = Enum.TextXAlignment.Left
HeaderLbl.TextColor3 = C_RED_GLOW
HeaderLbl.Text = "BTTNB-CRAZYOO"
HeaderLbl.Parent = Header

local CollapseBtn = Instance.new("TextButton")
CollapseBtn.Size = UDim2.new(0, 22, 0, 20)
CollapseBtn.Position = UDim2.new(1, -26, 0, 4)
CollapseBtn.Font = Enum.Font.GothamBold
CollapseBtn.TextSize = 11
CollapseBtn.TextColor3 = C_TEXT
CollapseBtn.Text = "—"
CollapseBtn.Parent = Header
styleBox(CollapseBtn, C_RED, C_RED_GLOW, 6, 1)

local SectionLbl = Instance.new("TextLabel")
SectionLbl.Size = UDim2.new(1, -14, 0, 13)
SectionLbl.Position = UDim2.new(0, 8, 0, 29)
SectionLbl.BackgroundTransparency = 1
SectionLbl.Font = Enum.Font.GothamBold
SectionLbl.TextSize = 8
SectionLbl.TextXAlignment = Enum.TextXAlignment.Left
SectionLbl.TextColor3 = C_SUB
SectionLbl.Text = "01 / MOVEMENT"
SectionLbl.Parent = MainWin

local ScrollArea = Instance.new("ScrollingFrame")
ScrollArea.Size = UDim2.new(1, -12, 1, -72)
ScrollArea.Position = UDim2.new(0, 6, 0, 43)
ScrollArea.BackgroundTransparency = 1
ScrollArea.ScrollBarThickness = 3
ScrollArea.ScrollBarImageColor3 = C_RED
ScrollArea.CanvasSize = UDim2.new(0, 0, 0, 0)
ScrollArea.Parent = MainWin

local scrollLayout = Instance.new("UIListLayout")
scrollLayout.Padding = UDim.new(0, 4)
scrollLayout.FillDirection = Enum.FillDirection.Vertical
scrollLayout.Parent = ScrollArea

scrollLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
	ScrollArea.CanvasSize = UDim2.new(0, 0, 0, scrollLayout.AbsoluteContentSize.Y + 8)
end)

local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -12, 0, 24)
TabBar.Position = UDim2.new(0, 6, 1, -28)
TabBar.Parent = MainWin
styleBox(TabBar, C_PANEL, C_RED_DIM, 7, 1)

local tabList = Instance.new("UIListLayout")
tabList.Padding = UDim.new(0, 2)
tabList.FillDirection = Enum.FillDirection.Horizontal
tabList.HorizontalAlignment = Enum.HorizontalAlignment.Center
tabList.VerticalAlignment = Enum.VerticalAlignment.Center
tabList.Parent = TabBar

local tabMap = {}
local drawTab

local function setTab(name)
	State.Tab = name
	for k, b in pairs(tabMap) do
		local sel = (k == name)
		b.BackgroundColor3 = sel and C_RED or C_ROW
		b.TextColor3 = sel and C_TEXT or C_SUB
	end
	if drawTab then
		drawTab()
	end
end

for _, tName in ipairs({ "MOVE", "COMBAT", "LOOK", "BINDS" }) do
	local tb = Instance.new("TextButton")
	tb.Size = UDim2.new(0, 48, 0, 18)
	tb.Font = Enum.Font.GothamBold
	tb.TextSize = 7
	tb.Text = tName
	tb.Parent = TabBar
	styleBox(tb, C_ROW, C_RED_DIM, 5, 1)
	tabMap[tName] = tb
	tb.MouseButton1Click:Connect(function()
		playSfx("ui")
		setTab(tName)
	end)
end

local function clearRows()
	for _, c in ipairs(ScrollArea:GetChildren()) do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
end

local function makeToggleBtn(label, getV, setV)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 27)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 9
	btn.Parent = ScrollArea
	local st = styleBox(btn, C_ROW, C_RED_DIM, 7, 1.1)

	local function refresh()
		local on = getV()
		btn.BackgroundColor3 = on and Color3.fromRGB(145, 20, 36) or C_ROW
		btn.TextColor3 = on and C_TEXT or C_SUB
		st.Color = on and C_RED or C_RED_DIM
		btn.Text = string.format("%s : %s", label, on and "ON" or "OFF")
	end

	refresh()
	btn.MouseButton1Click:Connect(function()
		playSfx("ui")
		setV(not getV())
		refresh()
		syncAllSideTiles()
	end)
end

local function makeStepperRow(label, step, minV, maxV, getV, setV)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 27)
	row.Parent = ScrollArea
	styleBox(row, C_ROW, C_RED_DIM, 7, 1.1)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.52, -6, 1, 0)
	lbl.Position = UDim2.new(0, 7, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 9
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = C_TEXT
	lbl.Text = label
	lbl.Parent = row

	local subBtn = Instance.new("TextButton")
	subBtn.Size = UDim2.new(0, 19, 0, 19)
	subBtn.Position = UDim2.new(1, -72, 0.5, -9.5)
	subBtn.Font = Enum.Font.GothamBlack
	subBtn.TextSize = 10
	subBtn.TextColor3 = C_RED_GLOW
	subBtn.Text = "-"
	subBtn.Parent = row
	styleBox(subBtn, C_OBS, C_RED_DIM, 5, 1)

	local valLbl = Instance.new("TextLabel")
	valLbl.Size = UDim2.new(0, 30, 0, 19)
	valLbl.Position = UDim2.new(1, -51, 0.5, -9.5)
	valLbl.BackgroundTransparency = 1
	valLbl.Font = Enum.Font.GothamBold
	valLbl.TextSize = 8
	valLbl.TextColor3 = C_RED_GLOW
	valLbl.Text = tostring(getV())
	valLbl.Parent = row

	local addBtn = Instance.new("TextButton")
	addBtn.Size = UDim2.new(0, 19, 0, 19)
	addBtn.Position = UDim2.new(1, -20, 0.5, -9.5)
	addBtn.Font = Enum.Font.GothamBlack
	addBtn.TextSize = 10
	addBtn.TextColor3 = C_RED_GLOW
	addBtn.Text = "+"
	addBtn.Parent = row
	styleBox(addBtn, C_OBS, C_RED_DIM, 5, 1)

	local function adjust(d)
		playSfx("ui")
		local nv = math.clamp(getV() + d, minV, maxV)
		setV(nv)
		valLbl.Text = tostring(nv)
	end

	subBtn.MouseButton1Click:Connect(function() adjust(-step) end)
	addBtn.MouseButton1Click:Connect(function() adjust(step) end)
end

local function makeCycleRow(label, options, getV, setV)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 27)
	row.Parent = ScrollArea
	styleBox(row, C_ROW, C_RED_DIM, 7, 1.1)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.46, -6, 1, 0)
	lbl.Position = UDim2.new(0, 7, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 9
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = C_TEXT
	lbl.Text = label
	lbl.Parent = row

	local prevB = Instance.new("TextButton")
	prevB.Size = UDim2.new(0, 18, 0, 19)
	prevB.Position = UDim2.new(1, -94, 0.5, -9.5)
	prevB.Font = Enum.Font.GothamBlack
	prevB.TextSize = 10
	prevB.TextColor3 = C_RED_GLOW
	prevB.Text = "<"
	prevB.Parent = row
	styleBox(prevB, C_OBS, C_RED_DIM, 5, 1)

	local curL = Instance.new("TextLabel")
	curL.Size = UDim2.new(0, 52, 0, 19)
	curL.Position = UDim2.new(1, -74, 0.5, -9.5)
	curL.BackgroundTransparency = 1
	curL.Font = Enum.Font.GothamBold
	curL.TextSize = 8
	curL.TextColor3 = C_TEXT
	curL.Text = tostring(getV())
	curL.Parent = row

	local nextB = Instance.new("TextButton")
	nextB.Size = UDim2.new(0, 18, 0, 19)
	nextB.Position = UDim2.new(1, -20, 0.5, -9.5)
	nextB.Font = Enum.Font.GothamBlack
	nextB.TextSize = 10
	nextB.TextColor3 = C_RED_GLOW
	nextB.Text = ">"
	nextB.Parent = row
	styleBox(nextB, C_OBS, C_RED_DIM, 5, 1)

	local function stepCycle(dir)
		playSfx("ui")
		local idx = 1
		for i, v in ipairs(options) do
			if v == getV() then idx = i break end
		end
		local nIdx = ((idx - 1 + dir) % #options) + 1
		setV(options[nIdx])
		curL.Text = tostring(options[nIdx])
	end

	prevB.MouseButton1Click:Connect(function() stepCycle(-1) end)
	nextB.MouseButton1Click:Connect(function() stepCycle(1) end)
end

local function toggleBatBypass(v)
	State.BatBypass = v
	syncAllSideTiles()
	if not v then
		clearFlyForces(getRoot())
		TopStatus.Text = "BTTNB-CRAZYOO"
	else
		local eq = ensureBatEquipped()
		if State.AxeMod and eq then attachBigAxeToTool(eq) end
		playSfx("swing")
		TopStatus.Text = "BAT BYPASS ON"
	end
end

--// RIGHT SIDE 3x3 GRID
makeSideTile("DROP BR", false, function() return State.DropBr end, function()
	State.DropBr = not State.DropBr
	if State.DropBr then tpDownAboveGround() end
end)

makeSideTile("AUTO LEFT", false, function() return State.AutoLeft end, function()
	State.AutoLeft = not State.AutoLeft
	if State.AutoLeft then State.AutoRight = false end
end)

makeSideTile("BAT BYPASS", false, function() return State.BatBypass end, function()
	toggleBatBypass(not State.BatBypass)
end)

makeSideTile("AUTO RIGHT", false, function() return State.AutoRight end, function()
	State.AutoRight = not State.AutoRight
	if State.AutoRight then State.AutoLeft = false end
end)

makeSideTile("TP DOWN", true, function() return false end, function()
	if tpDownAboveGround() then
		TopStatus.Text = "TP DOWN (ABOVE GND)"
	end
end)

makeSideTile("CARRY SPD", false, function() return State.CarrySpd end, function()
	State.CarrySpd = not State.CarrySpd
end)

makeSideTile("LAGGER NORM", false, function() return State.LaggerNormal end, function()
	State.LaggerNormal = not State.LaggerNormal
end)

makeSideTile("LAGGER CARRY", false, function() return State.LaggerCarry end, function()
	State.LaggerCarry = not State.LaggerCarry
end)

makeSideTile("TP BATE", false, function() return State.TpBate end, function()
	State.TpBate = not State.TpBate
	if State.TpBate then
		ensureBatEquipped()
		local _, tRoot = getClosestOpponent()
		local root = getRoot()
		if tRoot and root then
			pcall(function()
				root.CFrame = CFrame.lookAt(tRoot.Position - tRoot.CFrame.LookVector * 3.4, Vector3.new(tRoot.Position.X, root.Position.Y, tRoot.Position.Z))
			end)
			triggerBypassStrike(tRoot)
		end
	end
end)

--// ALL TABS
drawTab = function()
	clearRows()
	local t = State.Tab

	if t == "MOVE" then
		SectionLbl.Text = "01 / MOVEMENT"
		makeStepperRow("Normal Speed", 2, 16, 80, function() return State.NormalSpeed end, function(v) State.NormalSpeed = v end)
		makeStepperRow("Carry Speed", 2, 10, 70, function() return State.CarrySpeed end, function(v) State.CarrySpeed = v end)
		makeStepperRow("Lag Norm Spd", 2, 5, 50, function() return State.LaggerNormalSpeed end, function(v) State.LaggerNormalSpeed = v end)
		makeStepperRow("Lag Carry Spd", 1, 5, 50, function() return State.LaggerCarrySpeed end, function(v) State.LaggerCarrySpeed = v end)
		makeToggleBtn("Inf Jump (SAB)", function() return State.InfJump end, function(v) State.InfJump = v end)
		makeToggleBtn("Carry Spd Boost", function() return State.CarrySpd end, function(v) State.CarrySpd = v end)
		makeToggleBtn("Auto Left", function() return State.AutoLeft end, function(v) State.AutoLeft = v; if v then State.AutoRight = false end end)
		makeToggleBtn("Auto Right", function() return State.AutoRight end, function(v) State.AutoRight = v; if v then State.AutoLeft = false end end)
		makeToggleBtn("Lagger Normal", function() return State.LaggerNormal end, function(v) State.LaggerNormal = v end)
		makeToggleBtn("Lagger Carry", function() return State.LaggerCarry end, function(v) State.LaggerCarry = v end)

	elseif t == "COMBAT" then
		SectionLbl.Text = "02 / COMBAT"
		makeToggleBtn("Anti Kick Guard", function() return State.AntiKick end, function(v)
			State.AntiKick = v
			TopStatus.Text = v and "ANTI-KICK GUARD" or "BTTNB-CRAZYOO"
		end)
		makeToggleBtn("Anti Bat", function() return State.AntiBat end, function(v) State.AntiBat = v end)
		makeToggleBtn("Anti Fling", function() return State.AntiFling end, function(v) State.AntiFling = v end)
		makeCycleRow("Anti Ragdoll", { "Off", "V1", "V2", "V3" }, function() return State.AntiRagdoll end, function(v) State.AntiRagdoll = v end)
		makeToggleBtn("Anti Die (Inf HP)", function() return State.AntiDie end, function(v)
			State.AntiDie = v
			applyAntiDieHealth(getHum())
		end)
		makeToggleBtn("Anti-Down (SAB)", function() return State.AntiDown end, function(v) State.AntiDown = v end)
		makeToggleBtn("Unwalk", function() return State.Unwalk end, function(v) State.Unwalk = v end)
		makeToggleBtn("Bat Bypass", function() return State.BatBypass end, function(v) toggleBatBypass(v) end)
		makeStepperRow("Bypass Speed", 2, 20, 75, function() return State.BypassSpeed end, function(v) State.BypassSpeed = v end)
		makeToggleBtn("Lock Enemy", function() return State.LockEnemy end, function(v) State.LockEnemy = v end)
		makeStepperRow("Lock Range", 2, 8, 50, function() return State.LockRange end, function(v) State.LockRange = v end)
		makeToggleBtn("Bat Counter", function() return State.BatCounter end, function(v) State.BatCounter = v end)
		makeToggleBtn("Bat Counter V2", function() return State.BatCounterV2 end, function(v) State.BatCounterV2 = v end)
		makeToggleBtn("Medusa Counter", function() return State.MedusaCounter end, function(v) State.MedusaCounter = v end)
		makeToggleBtn("Drop Brainrot", function() return State.DropBrainrot end, function(v) State.DropBrainrot = v; if v then tpDownAboveGround() end end)
		makeCycleRow("Drop Mode", { "Fling", "Drop" }, function() return State.DropMode end, function(v) State.DropMode = v end)
		makeToggleBtn("TP Bate", function() return State.TpBate end, function(v) State.TpBate = v end)

	elseif t == "LOOK" then
		SectionLbl.Text = "03 / APPEARANCE"
		makeToggleBtn("ESP All", function() return State.EspAll end, function(v) State.EspAll = v; refreshEspAll() end)
		makeCycleRow("Background", { "Scene 01", "Scene 02", "Scene 03" }, function() return State.Background end, function(v) State.Background = v end)
		makeToggleBtn("Lock UI", function() return State.LockUi end, function(v) State.LockUi = v end)
		makeToggleBtn("Hide Button", function() return State.HideButton end, function(v) State.HideButton = v; SideDock.Visible = not v end)
		makeToggleBtn("Lock Mobile Btns", function() return State.LockMobileButtons end, function(v) State.LockMobileButtons = v end)
		makeToggleBtn("Halloween Effects", function() return State.HalloweenEffects end, function(v) State.HalloweenEffects = v end)
		makeStepperRow("UI Scale", 5, 70, 120, function() return State.UiScale end, function(v)
			State.UiScale = v
			MainWin.Size = UDim2.new(0, math.floor(218 * (v / 100)), 0, math.floor(290 * (v / 100)))
		end)
		makeCycleRow("Anim Pack", { "Off", "Ninja", "Cartoony", "Zombie" }, function() return State.AnimPack end, function(v) State.AnimPack = v; applyAnimPack() end)
		makeCycleRow("Outfit", { "OFF", "ON" }, function() return State.Outfit end, function(v) State.Outfit = v end)
		makeCycleRow("Best Avatars", { "OFF", "ON" }, function() return State.BestAvatars end, function(v) State.BestAvatars = v end)
		makeCycleRow("Title Color", { "Red", "Orange", "Emerald" }, function() return State.TitleColor end, function(v)
			State.TitleColor = v
			local c = (v == "Orange" and Color3.fromRGB(245, 145, 45)) or (v == "Emerald" and Color3.fromRGB(85, 255, 155)) or C_RED_GLOW
			HeaderLbl.TextColor3 = c
			TopStatus.TextColor3 = c
		end)
		makeToggleBtn("Vivid Graphics", function() return State.VividGraphics end, function(v) State.VividGraphics = v; applyGraphicsTuning() end)
		makeToggleBtn("Stretch Rez", function() return State.StretchRez end, function(v) State.StretchRez = v end)
		makeToggleBtn("Anti Lag", function() return State.AntiLag end, function(v) State.AntiLag = v; applyGraphicsTuning() end)
		makeCycleRow("Sky Theme", { "Off", "Nightfall", "Crimson Sky" }, function() return State.SkyTheme end, function(v) State.SkyTheme = v; applyGraphicsTuning() end)
		makeToggleBtn("Big Axe + Sound", function() return State.AxeMod end, function(v) State.AxeMod = v; refreshAxeVisuals() end)

	elseif t == "BINDS" then
		SectionLbl.Text = "04 / QUICK BINDS"
		makeToggleBtn("Anti Kick Guard", function() return State.AntiKick end, function(v)
			State.AntiKick = v
			TopStatus.Text = v and "ANTI-KICK GUARD" or "BTTNB-CRAZYOO"
		end)
		makeToggleBtn("ESP All", function() return State.EspAll end, function(v) State.EspAll = v; refreshEspAll() end)
		makeToggleBtn("Bat Bypass", function() return State.BatBypass end, function(v) toggleBatBypass(v) end)
		makeToggleBtn("Inf Jump", function() return State.InfJump end, function(v) State.InfJump = v end)
		makeToggleBtn("TP Down", function() return false end, function() tpDownAboveGround() end)
	end
end

--// OPEN & CLOSE GUI
local function setGuiVisible(open)
	State.Open = open
	MainWin.Visible = open
	ReopenPill.Visible = not open
end

CollapseBtn.MouseButton1Click:Connect(function()
	playSfx("ui")
	setGuiVisible(false)
end)

ReopenPill.MouseButton1Click:Connect(function()
	playSfx("ui")
	setGuiVisible(true)
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if not gp and input.KeyCode == Enum.KeyCode.RightShift then
		setGuiVisible(not State.Open)
	end
end)

--// CHARACTER / TOOL HOOKS
local function hookChar(char)
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		applyAntiDieHealth(hum)
	end
	char.ChildAdded:Connect(function(child)
		if child:IsA("Humanoid") then
			applyAntiDieHealth(child)
		elseif child:IsA("Tool") and State.AxeMod then
			task.wait(0.05)
			attachBigAxeToTool(child)
			playSfx("swing")
		end
	end)
	for _, c in ipairs(char:GetChildren()) do
		if c:IsA("Tool") and State.AxeMod then
			attachBigAxeToTool(c)
		end
	end
	task.defer(applyAnimPack)
end

if LocalPlayer.Character then
	hookChar(LocalPlayer.Character)
end

LocalPlayer.CharacterAdded:Connect(function(char)
	hookChar(char)
	task.wait(0.3)
	clearFlyForces(getRoot())
	if State.AxeMod then refreshAxeVisuals() end
end)

--// MAIN LOOP
RunService.Heartbeat:Connect(function(dt)
	runAntiDownStep()

	if os.clock() - lastEspTick >= 0.25 then
		lastEspTick = os.clock()
		refreshEspAll()
	end

	if os.clock() - lastPerfTick >= 0.5 then
		lastPerfTick = os.clock()
		local fps = math.clamp(math.floor(1 / math.max(dt, 1 / 250)), 1, 250)
		local ping = 45
		pcall(function()
			ping = math.floor(Stats.Network.ServerStatsItem["Data Ping"]:GetValue())
		end)
		TopPerf.Text = string.format("%d FPS • PING %d MS", fps, ping)
	end

	local hum = getHum()
	local root = getRoot()
	if not hum or not root or hum.Health <= 0 then return end

	local carrying = isCarrying()
	local spd = carrying and State.CarrySpeed or State.NormalSpeed
	if State.CarrySpd and carrying then
		spd = math.max(spd, State.CarrySpeed)
	end
	if State.LaggerNormal and not carrying then
		spd = State.LaggerNormalSpeed
	elseif State.LaggerCarry and carrying then
		spd = State.LaggerCarrySpeed
	end

	local maxWalk = State.AntiKick and 58 or 85
	pcall(function()
		hum.WalkSpeed = math.clamp(spd, 6, maxWalk)
	end)

	if State.AutoLeft or State.AutoRight then
		local sign = State.AutoLeft and -1 or 1
		local strafeSpd = State.AntiKick and math.min(spd, 42) or spd
		pcall(function()
			local rightVec = root.CFrame.RightVector * sign * strafeSpd
			root.AssemblyLinearVelocity = Vector3.new(rightVec.X, root.AssemblyLinearVelocity.Y, rightVec.Z)
		end)
	end

	if State.BatBypass then
		ensureBatEquipped()
		local targetPlr, targetRoot = getClosestOpponent()
		if targetPlr and targetRoot then
			local bv, bg = ensureFlyForces(root)
			local delta = targetRoot.Position - root.Position
			local dist = delta.Magnitude
			if dist > 3.6 then
				local dir = delta.Unit
				local capSpd = State.AntiKick and math.min(State.BypassSpeed, 46) or State.BypassSpeed
				local moveSpd = math.min(capSpd, math.max(24, dist * 4.2))
				bv.Velocity = Vector3.new(dir.X * moveSpd, 0, dir.Z * moveSpd)
				bg.CFrame = CFrame.lookAt(root.Position, Vector3.new(targetRoot.Position.X, root.Position.Y, targetRoot.Position.Z))
			else
				bv.Velocity = Vector3.zero
				pcall(function()
					root.CFrame = CFrame.lookAt(root.Position, Vector3.new(targetRoot.Position.X, root.Position.Y, targetRoot.Position.Z))
				end)
				triggerBypassStrike(targetRoot)
			end
			TopStatus.Text = "AIM : " .. targetPlr.DisplayName
		else
			clearFlyForces(root)
			TopStatus.Text = "NO TARGET NEARBY"
		end
	else
		clearFlyForces(root)
		if State.LockEnemy or State.BatCounter or State.BatCounterV2 or State.MedusaCounter then
			local _, nearRoot, nearDist = getClosestOpponent(State.LockRange)
			if nearRoot and nearDist <= State.LockRange then
				ensureBatEquipped()
				pcall(function()
					root.CFrame = CFrame.lookAt(root.Position, Vector3.new(nearRoot.Position.X, root.Position.Y, nearRoot.Position.Z))
				end)
				if State.BatCounter or State.BatCounterV2 or State.MedusaCounter then
					triggerBypassStrike(nearRoot)
				end
			end
		end
	end
end)

setTab("MOVE")
refreshAxeVisuals()
