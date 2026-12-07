--!strict
-- AudioAtmosphere.client.luau
-- Manages layered storm audio, indoor/outdoor acoustic muffling & reverb, material footsteps,
-- dynamic proximity heartbeat, thunder cracks, and UI/SFX stingers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local Modules = ReplicatedStorage:WaitForChild("Modules")
local SoundCatalog = require(Modules:WaitForChild("SoundCatalog"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local WeatherEvent = Remotes:WaitForChild("WeatherEvent") :: RemoteEvent
local RadioMessage = Remotes:WaitForChild("RadioMessage") :: RemoteEvent
local TriggerJumpscare = Remotes:WaitForChild("TriggerJumpscare") :: RemoteEvent
local StalkerTelemetry = Remotes:WaitForChild("StalkerTelemetry") :: RemoteEvent

-- Client BindableEvents for decoupled local SFX
local footstepEvent = player:FindFirstChild("ClientFootstep") :: BindableEvent?
if not footstepEvent then
	footstepEvent = Instance.new("BindableEvent")
	footstepEvent.Name = "ClientFootstep"
	footstepEvent.Parent = player
end

local sfxEvent = player:FindFirstChild("ClientSFX") :: BindableEvent?
if not sfxEvent then
	sfxEvent = Instance.new("BindableEvent")
	sfxEvent.Name = "ClientSFX"
	sfxEvent.Parent = player
end

local audioFolder = Instance.new("Folder")
audioFolder.Name = "BlackpineAudio"
audioFolder.Parent = SoundService

-- Persistent atmospheric loops
local rainSound = SoundCatalog.CreateSound("RainLoop", audioFolder)
local windSound = SoundCatalog.CreateSound("StormWind", audioFolder)
local droneSound = SoundCatalog.CreateSound("HorrorDrone", audioFolder)
local rainEQ = rainSound:FindFirstChildOfClass("EqualizerSoundEffect")

rainSound:Play()
windSound:Play()
droneSound:Play()

-- Smooth indoor/outdoor acoustic transition
local currentIndoorAlpha = 0.0
local currentStress = 0.0
local lastBeatTime = 0.0
local wasIndoors = false

RunService.RenderStepped:Connect(function(dt: number)
	local indoors = player:GetAttribute("IsIndoors") == true
	if indoors ~= wasIndoors then
		wasIndoors = indoors
		pcall(function()
			SoundService.AmbientReverb = if indoors then Enum.ReverbType.StoneRoom else Enum.ReverbType.Forest
		end)
	end

	local targetAlpha = if indoors then 1.0 else 0.0
	currentIndoorAlpha = currentIndoorAlpha + (targetAlpha - currentIndoorAlpha) * math.min(1, dt * 5.0)

	rainSound.Volume = 0.28 * (1.0 - currentIndoorAlpha * 0.62)
	windSound.Volume = 0.16 * (1.0 - currentIndoorAlpha * 0.55)
	if rainEQ then
		rainEQ.HighGain = 3.5 - currentIndoorAlpha * 21.5
		rainEQ.MidGain = -2.0 - currentIndoorAlpha * 5.0
	end

	-- Eerie drone swells softly with Stalker tension
	droneSound.Volume = 0.12 + currentStress * 0.24

	-- Dynamic proximity heartbeat
	if currentStress > 0.22 and player:GetAttribute("RoundState") ~= "Title" and player:GetAttribute("RoundState") ~= "Escaped" then
		local interval = math.clamp(1.05 - currentStress * 0.68, 0.34, 1.05)
		local now = os.clock()
		if (now - lastBeatTime) >= interval then
			lastBeatTime = now
			local vol = math.clamp(currentStress * 0.9, 0.15, 0.95)
			SoundCatalog.PlayOneShot("Heartbeat", audioFolder, vol)
		end
	end
end)

-- Material-aware footsteps
local function resolveFootstepPreset(matName: string): string
	if matName == "Water" or matName == "Glass" then
		return "FootstepWater"
	elseif matName == "Metal" or matName == "CorrodedMetal" or matName == "DiamondPlate" then
		return "FootstepMetal"
	elseif matName == "Wood" or matName == "WoodPlanks" then
		return "FootstepWood"
	elseif matName == "Grass" or matName == "LeafyGrass" or matName == "Ground" or matName == "Mud" then
		return "FootstepGrass"
	else
		return "FootstepConcrete"
	end
end

(footstepEvent :: BindableEvent).Event:Connect(function(data: any)
	if typeof(data) ~= "table" then
		return
	end
	local matName = tostring(data.Material or "Concrete")
	local preset = resolveFootstepPreset(matName)
	local scale = if data.Crouching then 0.42 elseif data.Sprinting then 1.35 else 0.92
	SoundCatalog.PlayOneShot(preset, audioFolder, scale)
end);

(sfxEvent :: BindableEvent).Event:Connect(function(data: any)
	if typeof(data) ~= "table" or not data.Preset then
		return
	end
	SoundCatalog.PlayOneShot(tostring(data.Preset), audioFolder, data.VolumeScale)
end)

WeatherEvent.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if payload.Type == "Lightning" then
		local delaySec = tonumber(payload.ThunderDelay) or 1.0
		local intensity = tonumber(payload.Intensity) or 1.0
		task.delay(delaySec, function()
			SoundCatalog.PlayOneShot("Thunder", audioFolder, math.clamp(intensity, 0.55, 1.15))
		end)
	end
end)

RadioMessage.OnClientEvent:Connect(function()
	SoundCatalog.PlayOneShot("RadioStatic", audioFolder, 0.9)
end)

StalkerTelemetry.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) == "table" and typeof(payload.Stress) == "number" then
		currentStress = payload.Stress
	end
end)

TriggerJumpscare.OnClientEvent:Connect(function()
	SoundCatalog.PlayOneShot("JumpscareSting", audioFolder, 1.15)
end)
