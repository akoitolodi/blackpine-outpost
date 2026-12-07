--!strict
-- RainAndAtmosphere.client.luau
-- Camera-following rain canopy, roof-occlusion indoor detection, drifting ground mist,
-- indoor dust motes, and subtle lightning sky flash.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local WeatherEvent = Remotes:WaitForChild("WeatherEvent") :: RemoteEvent

-- Build local camera-tracking VFX anchor parts
local vfxFolder = Instance.new("Folder")
vfxFolder.Name = "ClientWeatherVFX"
vfxFolder.Parent = Workspace

local function makeAnchor(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.CastShadow = false
	p.Parent = vfxFolder
	return p
end

-- Overhead rain canopy (paused when indoors)
local nearRainPart = makeAnchor("NearRainCanopy", Vector3.new(28, 0.5, 28))
local nearRain = Instance.new("ParticleEmitter")
nearRain.Name = "RainStreaks"
nearRain.Orientation = Enum.ParticleOrientation.VelocityParallel
nearRain.Rate = 280
nearRain.Lifetime = NumberRange.new(0.42, 0.56)
nearRain.Speed = NumberRange.new(44, 54)
nearRain.SpreadAngle = Vector2.new(4, 4)
nearRain.Acceleration = Vector3.new(6, -18, 2)
nearRain.EmissionDirection = Enum.NormalId.Bottom
nearRain.Size = NumberSequence.new(0.09)
nearRain.Squash = NumberSequence.new(2.6)
nearRain.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.52),
	NumberSequenceKeypoint.new(0.8, 0.62),
	NumberSequenceKeypoint.new(1, 1.0),
})
nearRain.Color = ColorSequence.new(Color3.fromRGB(175, 192, 210))
nearRain.LightEmission = 0.2
nearRain.Parent = nearRainPart

-- Outer yard rain ring (stays active so rain remains visible through doorways & windows!)
local outerRainPart = makeAnchor("OuterRainCanopy", Vector3.new(68, 0.5, 68))
local outerRain = nearRain:Clone()
outerRain.Name = "OuterRainStreaks"
outerRain.Rate = 220
outerRain.Lifetime = NumberRange.new(0.5, 0.68)
outerRain.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.62),
	NumberSequenceKeypoint.new(1, 1.0),
})
outerRain.Parent = outerRainPart

-- Low drifting storm mist plumes
local mistPart = makeAnchor("GroundMistAnchor", Vector3.new(48, 2, 48))
local mistEmitter = Instance.new("ParticleEmitter")
mistEmitter.Name = "GroundMist"
mistEmitter.Rate = 10
mistEmitter.Lifetime = NumberRange.new(4.5, 7.0)
mistEmitter.Speed = NumberRange.new(1.5, 3.2)
mistEmitter.SpreadAngle = Vector2.new(35, 35)
mistEmitter.EmissionDirection = Enum.NormalId.Right
mistEmitter.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 4.5),
	NumberSequenceKeypoint.new(0.5, 9.0),
	NumberSequenceKeypoint.new(1, 12.0),
})
mistEmitter.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1.0),
	NumberSequenceKeypoint.new(0.35, 0.88),
	NumberSequenceKeypoint.new(1, 1.0),
})
mistEmitter.Color = ColorSequence.new(Color3.fromRGB(110, 125, 140))
mistEmitter.Parent = mistPart

-- Subtle indoor floating dust motes
local dustPart = makeAnchor("IndoorDustAnchor", Vector3.new(14, 6, 14))
local dustEmitter = Instance.new("ParticleEmitter")
dustEmitter.Name = "IndoorDust"
dustEmitter.Enabled = false
dustEmitter.Rate = 18
dustEmitter.Lifetime = NumberRange.new(3.0, 5.0)
dustEmitter.Speed = NumberRange.new(0.2, 0.6)
dustEmitter.SpreadAngle = Vector2.new(180, 180)
dustEmitter.Size = NumberSequence.new(0.05)
dustEmitter.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1.0),
	NumberSequenceKeypoint.new(0.5, 0.65),
	NumberSequenceKeypoint.new(1, 1.0),
})
dustEmitter.Color = ColorSequence.new(Color3.fromRGB(210, 200, 178))
dustEmitter.Parent = dustPart

-- Subtle screen flash frame for lightning
local playerGui = player:WaitForChild("PlayerGui")
local flashGui = Instance.new("ScreenGui")
flashGui.Name = "WeatherFlashGui"
flashGui.IgnoreGuiInset = true
flashGui.DisplayOrder = 2
flashGui.ResetOnSpawn = false
flashGui.Parent = playerGui

local flashFrame = Instance.new("Frame")
flashFrame.Size = UDim2.fromScale(1, 1)
flashFrame.BackgroundColor3 = Color3.fromRGB(195, 215, 245)
flashFrame.BackgroundTransparency = 1
flashFrame.BorderSizePixel = 0
flashFrame.Parent = flashGui

WeatherEvent.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" or payload.Type ~= "Lightning" then
		return
	end
	if player:GetAttribute("IsIndoors") == true then
		return
	end
	local intensity = tonumber(payload.Intensity) or 1.0
	flashFrame.BackgroundTransparency = math.clamp(0.92 - 0.12 * intensity, 0.72, 0.94)
	TweenService:Create(
		flashFrame,
		TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 1 }
	):Play()
end)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local lastCheck = 0
RunService.RenderStepped:Connect(function()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	nearRainPart.CFrame = CFrame.new(camPos.X, camPos.Y + 18, camPos.Z)
	outerRainPart.CFrame = CFrame.new(camPos.X, camPos.Y + 21, camPos.Z)
	mistPart.CFrame = CFrame.new(camPos.X, math.max(1.5, camPos.Y - 2.5), camPos.Z)
	dustPart.CFrame = CFrame.new(camPos)

	local now = os.clock()
	if (now - lastCheck) >= 0.12 then
		lastCheck = now
		local excludeList: { Instance } = { vfxFolder }
		if player.Character then
			table.insert(excludeList, player.Character)
		end
		rayParams.FilterDescendantsInstances = excludeList

		local result = Workspace:Raycast(camPos, Vector3.new(0, 32, 0), rayParams)
		local indoors = result ~= nil and result.Instance.CanCollide
		player:SetAttribute("IsIndoors", indoors)
		nearRain.Enabled = not indoors
		mistEmitter.Enabled = not indoors
		dustEmitter.Enabled = indoors
	end
end)
