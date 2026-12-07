--!strict
-- Bootstrap.server.luau
-- Main server entry point for Blackpine Outpost.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local SoundService = game:GetService("SoundService")
local StarterPlayer = game:GetService("StarterPlayer")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))

local TerrainBuilder = require(ServerScriptService:WaitForChild("TerrainBuilder"))
local WorldBuilder = require(ServerScriptService:WaitForChild("WorldBuilder"))
local WeatherDirector = require(ServerScriptService:WaitForChild("WeatherDirector"))
local GameDirector = require(ServerScriptService:WaitForChild("GameDirector"))

-- 1. Enforce Unified Realistic Lighting & Post-Processing
pcall(function()
	Lighting.LightingStyle = Enum.LightingStyle.Realistic
end)
pcall(function()
	Lighting.PrioritizeLightingQuality = true
end)

Lighting.GlobalShadows = true
Lighting.ShadowSoftness = 0.28
Lighting.ClockTime = 22.85
Lighting.Brightness = 0.35
Lighting.EnvironmentDiffuseScale = 0.85
Lighting.EnvironmentSpecularScale = 1.0
Lighting.ExposureCompensation = -0.2
Lighting.Ambient = Color3.fromRGB(16, 20, 26)
Lighting.OutdoorAmbient = Color3.fromRGB(24, 30, 38)
Lighting.ColorShift_Top = Color3.fromRGB(38, 48, 66)
Lighting.ColorShift_Bottom = Color3.fromRGB(12, 16, 20)

local function ensureLightingEffect(className: string, name: string, setupFn: (any) -> ())
	local existing = Lighting:FindFirstChild(name) or Lighting:FindFirstChildOfClass(className)
	if not existing then
		local ok, inst = pcall(Instance.new, className)
		if ok and inst then
			inst.Name = name
			setupFn(inst)
			inst.Parent = Lighting
		end
	else
		setupFn(existing)
	end
end

ensureLightingEffect("Atmosphere", "StormAtmosphere", function(atmo)
	atmo.Density = 0.48
	atmo.Offset = 0.12
	atmo.Color = Color3.fromRGB(36, 44, 54)
	atmo.Decay = Color3.fromRGB(20, 25, 32)
	atmo.Glare = 0.18
	atmo.Haze = 2.6
end)

ensureLightingEffect("BloomEffect", "CinematicBloom", function(bloom)
	bloom.Enabled = true
	bloom.Intensity = 0.65
	bloom.Size = 26
	bloom.Threshold = 1.05
end)

ensureLightingEffect("ColorCorrectionEffect", "HorrorGrading", function(cc)
	cc.Enabled = true
	cc.Brightness = -0.04
	cc.Contrast = 0.16
	cc.Saturation = -0.28
	cc.TintColor = Color3.fromRGB(228, 236, 248)
end)

ensureLightingEffect("DepthOfFieldEffect", "CinematicDOF", function(dof)
	dof.Enabled = true
	dof.FarIntensity = 0.24
	dof.FocusDistance = 24
	dof.InFocusRadius = 30
	dof.NearIntensity = 0.08
end)

ensureLightingEffect("BlurEffect", "TensionBlur", function(blur)
	blur.Enabled = true
	blur.Size = 0
end)

-- 2. Configure First-Person StarterPlayer & SoundService defaults
pcall(function()
	StarterPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
	StarterPlayer.CameraMinZoomDistance = 0.5
	StarterPlayer.CameraMaxZoomDistance = 0.5
	StarterPlayer.EnableMouseLockOption = false
	StarterPlayer.CharacterWalkSpeed = GameConfig.Movement.WalkSpeed
	StarterPlayer.CharacterUseJumpPower = true
	StarterPlayer.CharacterJumpPower = GameConfig.Movement.JumpPower
end)

pcall(function()
	SoundService.AmbientReverb = Enum.ReverbType.Forest
end)

-- 3. Ensure ReplicatedStorage.Remotes
local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "Remotes"
	remotesFolder.Parent = ReplicatedStorage
end

local remoteMap: { [string]: RemoteEvent } = {}
for _, remoteName in ipairs(GameConfig.RemoteNames) do
	local existing = remotesFolder:FindFirstChild(remoteName)
	local rem: RemoteEvent
	if existing and existing:IsA("RemoteEvent") then
		rem = existing
	else
		rem = Instance.new("RemoteEvent")
		rem.Name = remoteName
		rem.Parent = remotesFolder
	end
	remoteMap[remoteName] = rem
end

-- 4. Build Terrain & World Map
TerrainBuilder.Build()
local mapFolder = WorldBuilder.EnsureWorld()

-- 5. Start Weather, GameDirector, and StalkerAI
WeatherDirector.Start(mapFolder, remoteMap.WeatherEvent)
GameDirector.Init(mapFolder, remoteMap)

-- 6. Connect Remote & Player events
remoteMap.ClientAction.OnServerEvent:Connect(function(player: Player, payload: any)
	GameDirector.HandleClientAction(player, payload)
end)

Players.PlayerAdded:Connect(function(player: Player)
	GameDirector.OnPlayerAdded(player)
end)

Players.PlayerRemoving:Connect(function(player: Player)
	GameDirector.OnPlayerRemoving(player)
end)

for _, existingPlayer in ipairs(Players:GetPlayers()) do
	GameDirector.OnPlayerAdded(existingPlayer)
end
