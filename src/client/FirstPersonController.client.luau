--!strict
-- FirstPersonController.client.luau
-- Locked first-person camera with figure-8 head bob, strafe tilt, breathing sway, sprint stamina & FOV,
-- smooth crouch, material-aware stride footsteps, and Locker Hiding vent peek camera.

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

pcall(function()
	player.CameraMode = Enum.CameraMode.LockFirstPerson
end)

local mobileControl = player:FindFirstChild("ClientMobileControl") :: BindableEvent?
if not mobileControl then
	mobileControl = Instance.new("BindableEvent")
	mobileControl.Name = "ClientMobileControl"
	mobileControl.Parent = player
end

local stamina = GameConfig.Stamina.Max
local exhausted = false
local lastSprintStopTime = 0.0
local isSprinting = false
local mobileSprintActive = false
local isCrouching = false
local isHiding = false
local lockerBaseCF = CFrame.new()
local peekYaw = 0.0
local peekPitch = 0.0

local lastSentCrouch = false
local lastSentSprint = false

local stridePhase = 0.0
local lastNadirHalfCycle = -1
local currentFov = GameConfig.Movement.BaseFOV
local currentTilt = 0.0
local currentCamOffsetY = 0.0
local titleCameraAngle = 0.0

local footRayParams = RaycastParams.new()
footRayParams.FilterType = Enum.RaycastFilterType.Exclude
footRayParams.IgnoreWater = false

local function getFloorMaterialName(char: Model, rootPart: BasePart, hum: Humanoid): string
	footRayParams.FilterDescendantsInstances = { char }
	local hit = Workspace:Raycast(rootPart.Position, Vector3.new(0, -5.5, 0), footRayParams)
	if hit and hit.Instance then
		if hit.Instance.Name:sub(1, 7) == "Puddle_" or hit.Material == Enum.Material.Water then
			return "Water"
		end
		return hit.Material.Name
	end
	return hum.FloorMaterial.Name
end

local function emitFootstep(char: Model, rootPart: BasePart, hum: Humanoid)
	local footstepEvt = player:FindFirstChild("ClientFootstep")
	if footstepEvt and footstepEvt:IsA("BindableEvent") then
		footstepEvt:Fire({
			Material = getFloorMaterialName(char, rootPart, hum),
			Sprinting = isSprinting,
			Crouching = isCrouching,
		})
	end
end

PlayerUpdate.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if typeof(payload.IsHiding) == "boolean" then
		local nowHiding = payload.IsHiding
		if nowHiding and not isHiding then
			isHiding = true
			isCrouching = false
			isSprinting = false
			mobileSprintActive = false
			peekYaw = 0
			peekPitch = 0
			local char = player.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if hrp and hrp:IsA("BasePart") then
				lockerBaseCF = hrp.CFrame * CFrame.new(0, 1.85, -0.3)
			end
		elseif not nowHiding and isHiding then
			isHiding = false
			local cam = Workspace.CurrentCamera
			if cam then
				cam.CameraType = Enum.CameraType.Custom
				local hum = if player.Character then player.Character:FindFirstChildOfClass("Humanoid") else nil
				if hum then
					cam.CameraSubject = hum
				end
			end
		end
		player:SetAttribute("IsHiding", isHiding)
	end
end);

(mobileControl :: BindableEvent).Event:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local rState = player:GetAttribute("RoundState")
	if rState == "Title" or rState == "Escaped" or rState == "Failed" or player:GetAttribute("ClueOpen") == true then
		return
	end
	local action = payload.Action
	if action == "ExitLocker" then
		if isHiding then
			ClientAction:FireServer({ Type = "ExitLocker" })
		end
	elseif action == "ToggleCrouch" then
		if not isHiding then
			isCrouching = not isCrouching
			if isCrouching then
				isSprinting = false
				mobileSprintActive = false
			end
		end
	elseif action == "ToggleSprint" then
		if not isHiding then
			mobileSprintActive = not mobileSprintActive
			if mobileSprintActive then
				isCrouching = false
			end
		end
	elseif action == "SetSprint" then
		if not isHiding then
			mobileSprintActive = payload.Active == true
			if mobileSprintActive then
				isCrouching = false
			end
		end
	end
end)

UserInputService.TouchMoved:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed or not isHiding then
		return
	end
	peekYaw = math.clamp(peekYaw - input.Delta.X * 0.25, -25, 25)
	peekPitch = math.clamp(peekPitch - input.Delta.Y * 0.22, -12, 12)
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	local rState = player:GetAttribute("RoundState")
	if rState == "Title" or rState == "Escaped" or rState == "Failed" or player:GetAttribute("ClueOpen") == true then
		return
	end

	if isHiding then
		if input.KeyCode == Enum.KeyCode.E then
			ClientAction:FireServer({ Type = "ExitLocker" })
		end
		return
	end

	if gameProcessed then
		return
	end

	if input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.LeftControl then
		isCrouching = not isCrouching
		if isCrouching then
			isSprinting = false
			mobileSprintActive = false
		end
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local clampedDt = math.min(dt, 0.1)
	local rState = player:GetAttribute("RoundState")
	local isJumpscaring = player:GetAttribute("JumpscareActive") == true

	if isJumpscaring then
		return
	end

	-- Cinematic live rainstorm view on Title screen
	if rState == "Title" then
		titleCameraAngle += clampedDt * 0.08
		local focus = Vector3.new(-28, 8, -12)
		local camPos = Vector3.new(-72 + math.sin(titleCameraAngle) * 14, 19, 26 + math.cos(titleCameraAngle) * 10)
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.lookAt(camPos, focus)
		cam.FieldOfView = 68
		player:SetAttribute("Stamina", GameConfig.Stamina.Max)
		player:SetAttribute("IsCrouching", false)
		player:SetAttribute("IsSprinting", false)
		return
	end

	-- Death / Victory hold camera cleanly
	if rState == "Escaped" or rState == "Failed" then
		return
	end

	-- Locker Hiding Vent Peek Mode
	if isHiding then
		cam.CameraType = Enum.CameraType.Scriptable
		local md = UserInputService:GetMouseDelta()
		peekYaw = math.clamp(peekYaw - md.X * 0.18, -25, 25)
		peekPitch = math.clamp(peekPitch - md.Y * 0.16, -12, 12)
		local breathe = math.sin(os.clock() * 2.1) * 0.015
		cam.CFrame = lockerBaseCF
			* CFrame.new(0, breathe, 0)
			* CFrame.Angles(math.rad(peekPitch), math.rad(peekYaw), 0)
		cam.FieldOfView = currentFov + (66 - currentFov) * math.min(1, clampedDt * 8)
		currentFov = cam.FieldOfView
		player:SetAttribute("IsCrouching", true)
		player:SetAttribute("IsSprinting", false)
		return
	end

	-- Ensure Custom first-person camera is attached cleanly during active play
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not char or not hum or not hrp or not hrp:IsA("BasePart") then
		return
	end

	if cam.CameraType ~= Enum.CameraType.Custom then
		cam.CameraType = Enum.CameraType.Custom
		cam.CameraSubject = hum
	end

	local cluesBlocked = player:GetAttribute("ClueOpen") == true
	local wantsSprint = not cluesBlocked
		and (UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift) or mobileSprintActive)
	local horizontalVel = Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z)
	local speed = horizontalVel.Magnitude
	local moving = speed > 0.8 and hum.MoveDirection.Magnitude > 0.05

	if wantsSprint and moving and not exhausted and stamina > 0.5 then
		isSprinting = true
		isCrouching = false
		stamina = math.max(0, stamina - GameConfig.Stamina.DrainPerSecond * clampedDt)
		lastSprintStopTime = os.clock()
		if stamina <= 0.5 then
			exhausted = true
			isSprinting = false
			mobileSprintActive = false
		end
	else
		if isSprinting then
			lastSprintStopTime = os.clock()
		end
		isSprinting = false
		if (os.clock() - lastSprintStopTime) >= GameConfig.Stamina.RegenDelay then
			stamina = math.min(GameConfig.Stamina.Max, stamina + GameConfig.Stamina.RegenPerSecond * clampedDt)
			if exhausted and stamina >= GameConfig.Stamina.ExhaustedRecoverThreshold then
				exhausted = false
			end
		end
	end

	if cluesBlocked then
		hum.WalkSpeed = 0
	elseif isSprinting then
		hum.WalkSpeed = GameConfig.Movement.SprintSpeed
	elseif isCrouching then
		hum.WalkSpeed = GameConfig.Movement.CrouchSpeed
	else
		hum.WalkSpeed = GameConfig.Movement.WalkSpeed
	end

	if isCrouching ~= lastSentCrouch then
		lastSentCrouch = isCrouching
		ClientAction:FireServer({ Type = "SetCrouch", Crouching = isCrouching })
	end
	if isSprinting ~= lastSentSprint then
		lastSentSprint = isSprinting
		ClientAction:FireServer({ Type = "SetSprinting", Sprinting = isSprinting })
	end

	player:SetAttribute("Stamina", stamina)
	player:SetAttribute("IsCrouching", isCrouching)
	player:SetAttribute("IsSprinting", isSprinting)
	player:SetAttribute("MobileSprintActive", mobileSprintActive)

	-- Smooth crouch height + figure-8 head bob
	local targetOffsetY = if isCrouching then GameConfig.Movement.CrouchCameraOffsetY else GameConfig.Movement.StandCameraOffsetY
	currentCamOffsetY = currentCamOffsetY + (targetOffsetY - currentCamOffsetY) * math.min(1, clampedDt * 10.0)

	local bobOffset = Vector3.zero
	if moving and hum.FloorMaterial ~= Enum.Material.Air then
		local rate = if isSprinting then 13.5 elseif isCrouching then 6.5 else 9.6
		stridePhase += clampedDt * rate
		local amp = if isSprinting then 0.24 elseif isCrouching then 0.08 else 0.14
		bobOffset = Vector3.new(
			math.cos(stridePhase * 0.5) * amp * 0.65,
			math.sin(stridePhase) * amp,
			0
		)
		-- Trigger material footstep at bottom of stride cycle
		local halfCycle = math.floor((stridePhase + math.pi * 0.5) / math.pi)
		if halfCycle ~= lastNadirHalfCycle then
			lastNadirHalfCycle = halfCycle
			emitFootstep(char, hrp, hum)
		end
	else
		-- Subtle idle breathing sway
		local breath = os.clock() * 1.8
		bobOffset = Vector3.new(math.cos(breath * 0.5) * 0.015, math.sin(breath) * 0.025, 0)
	end

	hum.CameraOffset = Vector3.new(bobOffset.X, currentCamOffsetY + bobOffset.Y, 0)

	-- Strafe roll tilt & dynamic sprint FOV
	local rightDot = 0.0
	if speed > 0.5 then
		rightDot = horizontalVel.Unit:Dot(cam.CFrame.RightVector)
	end
	local targetTilt = -rightDot * (if isSprinting then 0.032 else 0.018)
	currentTilt = currentTilt + (targetTilt - currentTilt) * math.min(1, clampedDt * 10.0)
	cam.CFrame = cam.CFrame * CFrame.Angles(0, 0, currentTilt)

	local targetFov = if isSprinting then GameConfig.Movement.SprintFOV else GameConfig.Movement.BaseFOV
	currentFov = currentFov + (targetFov - currentFov) * math.min(1, clampedDt * 8.0)
	cam.FieldOfView = currentFov
end)
