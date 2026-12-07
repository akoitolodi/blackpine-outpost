--!strict
-- StalkerClientFX.client.luau
-- Drives Stalker proximity tension (edge vignette, static flicker, DOF tunnel focus, color grading, EMF)
-- and the visceral 1.8s jumpscare camera sequence when caught.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local StalkerTelemetry = Remotes:WaitForChild("StalkerTelemetry") :: RemoteEvent
local TriggerJumpscare = Remotes:WaitForChild("TriggerJumpscare") :: RemoteEvent

local playerGui = player:WaitForChild("PlayerGui")
local fxGui = Instance.new("ScreenGui")
fxGui.Name = "StalkerTensionGui"
fxGui.IgnoreGuiInset = true
fxGui.DisplayOrder = 4
fxGui.ResetOnSpawn = false
fxGui.Parent = playerGui

-- Pulsing crimson/dark edge border frame
local vignetteFrame = Instance.new("Frame")
vignetteFrame.Size = UDim2.fromScale(1, 1)
vignetteFrame.BackgroundColor3 = Color3.fromRGB(115, 10, 12)
vignetteFrame.BackgroundTransparency = 1
vignetteFrame.BorderSizePixel = 0
vignetteFrame.Parent = fxGui

local vignetteGrad = Instance.new("UIGradient")
vignetteGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.2),
	NumberSequenceKeypoint.new(0.5, 0.92),
	NumberSequenceKeypoint.new(1, 0.2),
})
vignetteGrad.Rotation = 90
vignetteGrad.Parent = vignetteFrame

local edgeStroke = Instance.new("UIStroke")
edgeStroke.Color = Color3.fromRGB(165, 16, 18)
edgeStroke.Thickness = 26
edgeStroke.Transparency = 1
edgeStroke.Parent = vignetteFrame

local staticOverlay = Instance.new("Frame")
staticOverlay.Size = UDim2.fromScale(1, 1)
staticOverlay.BackgroundColor3 = Color3.fromRGB(190, 200, 210)
staticOverlay.BackgroundTransparency = 1
staticOverlay.BorderSizePixel = 0
staticOverlay.Parent = fxGui

local jumpscareFlash = Instance.new("Frame")
jumpscareFlash.Size = UDim2.fromScale(1, 1)
jumpscareFlash.BackgroundColor3 = Color3.fromRGB(205, 18, 18)
jumpscareFlash.BackgroundTransparency = 1
jumpscareFlash.BorderSizePixel = 0
jumpscareFlash.Parent = fxGui

local targetStress = 0.0
local smoothStress = 0.0
local stalkerState = "PATROL"

StalkerTelemetry.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if typeof(payload.Stress) == "number" then
		targetStress = payload.Stress
	end
	if typeof(payload.State) == "string" then
		stalkerState = payload.State
	end
end)

TriggerJumpscare.OnClientEvent:Connect(function(payload: any)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local headCF = if typeof(payload) == "table" and typeof(payload.HeadCFrame) == "CFrame"
		then payload.HeadCFrame
		else CFrame.new(0, 8, 0)

	player:SetAttribute("JumpscareActive", true)
	cam.CameraType = Enum.CameraType.Scriptable

	-- Place temporary red flash light right in front of Stalker's face
	local scareLightPart = Instance.new("Part")
	scareLightPart.Size = Vector3.new(0.5, 0.5, 0.5)
	scareLightPart.Anchored = true
	scareLightPart.CanCollide = false
	scareLightPart.Transparency = 1
	scareLightPart.CFrame = headCF * CFrame.new(0, 0, -2.5)
	scareLightPart.Parent = Workspace

	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 65, 45)
	pl.Brightness = 5.0
	pl.Range = 18
	pl.Parent = scareLightPart

	local startTime = os.clock()
	local duration = 1.85

	while (os.clock() - startTime) < duration do
		local elapsed = os.clock() - startTime
		local alpha = elapsed / duration
		local shake = (1.0 - alpha * 0.4) * 0.35
		local jitter = Vector3.new(
			(math.random() - 0.5) * shake,
			(math.random() - 0.5) * shake,
			(math.random() - 0.5) * shake * 0.5
		)
		local camPos = (headCF * CFrame.new(0, 0.08, -2.65)).Position + jitter
		local lookAtPos = headCF.Position + Vector3.new(0, 0.1, 0)
		cam.CFrame = CFrame.lookAt(camPos, lookAtPos) * CFrame.Angles(0, 0, (math.random() - 0.5) * 0.22)
		cam.FieldOfView = if elapsed < 0.25 then 54 + elapsed * 140 else 88 - alpha * 22
		jumpscareFlash.BackgroundTransparency = if (math.floor(elapsed * 24) % 2 == 0) then 0.58 else 0.86
		RunService.RenderStepped:Wait()
	end

	jumpscareFlash.BackgroundTransparency = 1
	scareLightPart:Destroy()
	player:SetAttribute("JumpscareActive", false)
end)

RunService.RenderStepped:Connect(function(dt: number)
	local rState = player:GetAttribute("RoundState")
	local active = (rState == "Playing" or rState == "ExtractionCountdown" or rState == "GateOpen")
	local effTarget = if active then targetStress else 0.0
	smoothStress = smoothStress + (effTarget - smoothStress) * math.min(1, dt * 4.5)

	player:SetAttribute("StalkerEMF", smoothStress)

	local pulse = 0.5 + 0.5 * math.sin(os.clock() * (4.0 + smoothStress * 8.0))
	local vigIntensity = math.clamp((smoothStress - 0.15) * 1.15, 0, 1)

	vignetteFrame.BackgroundTransparency = 1.0 - vigIntensity * (0.28 + pulse * 0.18)
	edgeStroke.Transparency = 1.0 - vigIntensity * (0.55 + pulse * 0.3)

	if smoothStress > 0.38 then
		staticOverlay.BackgroundTransparency = 0.94 - (smoothStress - 0.38) * 0.08 * math.random()
	else
		staticOverlay.BackgroundTransparency = 1
	end

	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if cc then
		cc.Saturation = -0.28 - smoothStress * 0.36
		cc.Contrast = 0.16 + smoothStress * 0.14
		if stalkerState == "CHASE" and active then
			cc.TintColor = Color3.fromRGB(240, 212, 212)
		else
			cc.TintColor = Color3.fromRGB(228, 236, 248)
		end
	end

	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if dof then
		dof.FarIntensity = 0.24 + smoothStress * 0.34
		dof.InFocusRadius = 30 - smoothStress * 16
	end
end)
