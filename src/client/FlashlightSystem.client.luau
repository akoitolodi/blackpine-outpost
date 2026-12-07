--!strict
-- FlashlightSystem.client.luau
-- 3D tactical flashlight viewmodel in CurrentCamera with spring-damped sway, dual SpotLights,
-- volumetric beam cone, battery drain, emergency dim fallback, and Stalker EMF flicker.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local ClientAction = Remotes:WaitForChild("ClientAction") :: RemoteEvent
local PlayerUpdate = Remotes:WaitForChild("PlayerUpdate") :: RemoteEvent

local flashlightOn = true
local battery = GameConfig.Flashlight.MaxBattery
local lastSentLit = true

local function buildViewmodel(): (Model, Part, SpotLight, SpotLight, Beam, Part)
	while not Workspace.CurrentCamera do
		task.wait()
	end
	local cam = Workspace.CurrentCamera
	local existing = cam:FindFirstChild("FlashlightViewmodel")
	if existing then
		existing:Destroy()
	end

	local vm = Instance.new("Model")
	vm.Name = "FlashlightViewmodel"

	local function part(name: string, size: Vector3, color: Color3, mat: Enum.Material, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = mat
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		if shape then
			p.Shape = shape
		end
		p.Parent = vm
		return p
	end

	-- Cylinder in Roblox is oriented along X axis, so rotate Z 90 deg or align along Z via CFrame
	local body = part("Body", Vector3.new(0.85, 0.22, 0.22), Color3.fromRGB(28, 30, 34), Enum.Material.Metal, Enum.PartType.Cylinder)
	local bezel = part("Bezel", Vector3.new(0.24, 0.30, 0.30), Color3.fromRGB(44, 48, 54), Enum.Material.Metal, Enum.PartType.Cylinder)
	local grip = part("GripRing", Vector3.new(0.45, 0.24, 0.24), Color3.fromRGB(18, 20, 22), Enum.Material.Rubber, Enum.PartType.Cylinder)
	local switchBtn = part("Switch", Vector3.new(0.08, 0.05, 0.06), Color3.fromRGB(215, 130, 45), Enum.Material.Neon)
	local lens = part("Lens", Vector3.new(0.04, 0.24, 0.24), Color3.fromRGB(255, 245, 224), Enum.Material.Neon, Enum.PartType.Cylinder)

	local emitterPart = part("LightEmitter", Vector3.new(0.15, 0.15, 0.15), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	emitterPart.Transparency = 1

	local primarySpot = Instance.new("SpotLight")
	primarySpot.Name = "PrimarySpot"
	primarySpot.Color = Color3.fromRGB(255, 244, 224)
	primarySpot.Brightness = GameConfig.Flashlight.PrimaryBrightness
	primarySpot.Range = GameConfig.Flashlight.PrimaryRange
	primarySpot.Angle = GameConfig.Flashlight.PrimaryAngle
	primarySpot.Face = Enum.NormalId.Front
	primarySpot.Shadows = true
	primarySpot.Parent = emitterPart

	local spillSpot = Instance.new("SpotLight")
	spillSpot.Name = "SpillSpot"
	spillSpot.Color = Color3.fromRGB(235, 240, 255)
	spillSpot.Brightness = GameConfig.Flashlight.SecondaryBrightness
	spillSpot.Range = GameConfig.Flashlight.SecondaryRange
	spillSpot.Angle = GameConfig.Flashlight.SecondaryAngle
	spillSpot.Face = Enum.NormalId.Front
	spillSpot.Shadows = false
	spillSpot.Parent = emitterPart

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0, -0.1)
	a0.Parent = emitterPart

	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, 0, -15.0)
	a1.Parent = emitterPart

	local beam = Instance.new("Beam")
	beam.Name = "VolumetricCone"
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 0.26
	beam.Width1 = 5.6
	beam.FaceCamera = true
	beam.LightEmission = 0.75
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 244, 224))
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.87),
		NumberSequenceKeypoint.new(0.45, 0.94),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	beam.Parent = emitterPart

	vm:SetAttribute("BodyPartsReady", true)
	vm.PrimaryPart = body
	vm.Parent = cam

	return vm, body, primarySpot, spillSpot, beam, lens
end

local vm, bodyPart, primarySpot, spillSpot, beamCone, lensPart = buildViewmodel()
local bezelPart = vm:FindFirstChild("Bezel") :: Part
local gripPart = vm:FindFirstChild("GripRing") :: Part
local switchPart = vm:FindFirstChild("Switch") :: Part
local emitterPart = vm:FindFirstChild("LightEmitter") :: Part

local function playClickSFX()
	local sfx = player:FindFirstChild("ClientSFX")
	if sfx and sfx:IsA("BindableEvent") then
		sfx:Fire({ Preset = "FlashlightClick", VolumeScale = 0.9 })
	end
end

local function toggleFlashlight()
	local rState = player:GetAttribute("RoundState")
	if rState == "Title" or rState == "Escaped" or rState == "Failed" then
		return
	end
	if player:GetAttribute("ClueOpen") == true or player:GetAttribute("IsHiding") == true then
		return
	end
	flashlightOn = not flashlightOn
	playClickSFX()
end

local mobileControl = player:FindFirstChild("ClientMobileControl") :: BindableEvent?
if not mobileControl then
	mobileControl = Instance.new("BindableEvent")
	mobileControl.Name = "ClientMobileControl"
	mobileControl.Parent = player
end

(mobileControl :: BindableEvent).Event:Connect(function(payload: any)
	if typeof(payload) == "table" and payload.Action == "ToggleFlashlight" then
		toggleFlashlight()
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.F or (input.UserInputType == Enum.UserInputType.MouseButton1 and not UserInputService.TouchEnabled) then
		toggleFlashlight()
	end
end)

PlayerUpdate.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if payload.ResetBattery == true then
		battery = GameConfig.Flashlight.MaxBattery
		flashlightOn = true
	end
	if typeof(payload.BatteryAdd) == "number" then
		battery = math.min(GameConfig.Flashlight.MaxBattery, battery + payload.BatteryAdd)
	end
	if typeof(payload.MinBatteryBoost) == "number" then
		battery = math.max(battery, payload.MinBatteryBoost)
	end
end)

local swayX = 0
local swayY = 0
local bobPhase = 0

RunService.RenderStepped:Connect(function(dt: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if vm.Parent ~= cam then
		vm.Parent = cam
	end

	local rState = player:GetAttribute("RoundState")
	local isGameplay = (rState == "Playing" or rState == "ExtractionCountdown" or rState == "GateOpen")
	local isHiding = player:GetAttribute("IsHiding") == true
	local isClueOpen = player:GetAttribute("ClueOpen") == true

	-- Drain battery while lit during active gameplay
	if isGameplay and flashlightOn and not isHiding and battery > 0 then
		battery = math.max(0, battery - GameConfig.Flashlight.DrainPerSecond * dt)
	end

	local effectivelyLit = flashlightOn and not isHiding and (isGameplay or rState == "Title")
	if effectivelyLit ~= lastSentLit then
		lastSentLit = effectivelyLit
		ClientAction:FireServer({ Type = "SetFlashlight", Enabled = effectivelyLit })
	end

	-- Calculate flicker & brightness factor
	local emf = (player:GetAttribute("StalkerEMF") :: number?) or 0
	local dimFactor = if battery <= 0 then GameConfig.Flashlight.EmergencyDimFactor else 1.0
	local flickerMult = 1.0

	if battery > 0 and battery < GameConfig.Flashlight.LowBatteryThreshold then
		if math.sin(os.clock() * 27) > 0.72 and math.cos(os.clock() * 43) > 0.25 then
			flickerMult = 0.25
		end
	end
	if emf > 0.45 then
		local chance = (emf - 0.45) * 1.4
		if math.sin(os.clock() * 38) > (1.0 - chance) then
			flickerMult = 0.1
		end
	end

	local showVM = isGameplay and not isHiding and not isClueOpen
	for _, d in ipairs(vm:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "LightEmitter" then
			d.Transparency = if showVM then 0 else 1
		end
	end

	primarySpot.Enabled = effectivelyLit
	spillSpot.Enabled = effectivelyLit
	beamCone.Enabled = effectivelyLit and showVM and (battery > 0)

	if effectivelyLit then
		local mult = dimFactor * flickerMult
		primarySpot.Brightness = GameConfig.Flashlight.PrimaryBrightness * mult
		spillSpot.Brightness = GameConfig.Flashlight.SecondaryBrightness * mult
		lensPart.Color = Color3.fromRGB(
			math.floor(255 * math.clamp(mult, 0.25, 1)),
			math.floor(244 * math.clamp(mult, 0.22, 1)),
			math.floor(224 * math.clamp(mult, 0.20, 1))
		)
	else
		lensPart.Color = Color3.fromRGB(52, 56, 62)
	end

	player:SetAttribute("FlashlightOn", effectivelyLit)
	player:SetAttribute("Battery", battery)

	-- Spring-damped viewmodel sway + movement bob
	local mDelta = UserInputService:GetMouseDelta()
	local targetSwayX = math.clamp(-mDelta.X * 0.0028, -0.08, 0.08)
	local targetSwayY = math.clamp(-mDelta.Y * 0.0028, -0.08, 0.08)
	swayX = swayX + (targetSwayX - swayX) * math.min(1, dt * 11.0)
	swayY = swayY + (targetSwayY - swayY) * math.min(1, dt * 11.0)

	local moveSpeed = 0
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		moveSpeed = Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude
	end
	if moveSpeed > 0.6 then
		bobPhase += dt * (moveSpeed * 0.65)
	else
		bobPhase += dt * 1.4
	end
	local bobAmp = if moveSpeed > 0.6 then math.clamp(moveSpeed / 18, 0.2, 1.0) * 0.025 else 0.004
	local bobX = math.cos(bobPhase) * bobAmp
	local bobY = math.sin(bobPhase * 2) * bobAmp * 0.8

	local handOffset = CFrame.new(0.68 + swayX + bobX, -0.44 + swayY + bobY, -1.05)
		* CFrame.Angles(swayY * 1.5, -swayX * 1.6 + 0.03, 0)
	local baseCF = cam.CFrame * handOffset
	-- Cylinder's axis is local X; rotate Y +90 deg so +X aims forward (-Z)
	local cylCF = baseCF * CFrame.Angles(0, math.rad(90), 0)

	bodyPart.CFrame = cylCF
	gripPart.CFrame = cylCF * CFrame.new(-0.12, 0, 0)
	bezelPart.CFrame = cylCF * CFrame.new(0.48, 0, 0)
	lensPart.CFrame = cylCF * CFrame.new(0.61, 0, 0)
	switchPart.CFrame = baseCF * CFrame.new(0, 0.13, -0.14)
	emitterPart.CFrame = baseCF * CFrame.new(0, 0, -0.66)
end)
