--!strict
-- WeatherDirector.luau
-- Drives dynamic Pacific Northwest storm lightning double-flashes and damaged lamp/bunker fluorescent flicker.

local Lighting = game:GetService("Lighting")

local WeatherDirector = {}

local BASE_BRIGHTNESS = 0.35
local BASE_EXPOSURE = -0.2
local BASE_BLOOM_INTENSITY = 0.65

local running = false

local function setLampState(lampOrPart: Instance, on: boolean, mult: number?)
	local factor = mult or 1
	if lampOrPart:IsA("Model") then
		local bulb = lampOrPart:FindFirstChild("Bulb")
		if bulb and bulb:IsA("BasePart") then
			bulb.Color = if on then Color3.fromRGB(255, 206, 145) else Color3.fromRGB(48, 42, 38)
			local spot = bulb:FindFirstChildOfClass("SpotLight")
			if spot then
				spot.Enabled = on
				spot.Brightness = 2.6 * factor
			end
			local beam = bulb:FindFirstChildOfClass("Beam")
			if beam then
				beam.Enabled = on
			end
		end
	elseif lampOrPart:IsA("BasePart") then
		local pt = lampOrPart:FindFirstChildOfClass("PointLight")
		if pt then
			pt.Enabled = on
		end
		lampOrPart.Color = if on then Color3.fromRGB(165, 65, 55) else Color3.fromRGB(48, 30, 28)
	end
end

function WeatherDirector.Start(mapFolder: Instance, weatherRemote: RemoteEvent)
	if running then
		return
	end
	running = true

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")

	-- Lightning storm loop
	task.spawn(function()
		while running do
			task.wait(11 + math.random() * 14)

			local intensity = 0.7 + math.random() * 0.5
			weatherRemote:FireAllClients({
				Type = "Lightning",
				Intensity = intensity,
				ThunderDelay = 0.6 + math.random() * 1.6,
			})

			-- Double flash
			Lighting.Brightness = BASE_BRIGHTNESS + 2.4 * intensity
			Lighting.ExposureCompensation = BASE_EXPOSURE + 0.75 * intensity
			if bloom then
				bloom.Intensity = BASE_BLOOM_INTENSITY + 0.85 * intensity
			end
			task.wait(0.08)

			Lighting.Brightness = BASE_BRIGHTNESS + 0.25
			Lighting.ExposureCompensation = BASE_EXPOSURE
			if bloom then
				bloom.Intensity = BASE_BLOOM_INTENSITY
			end
			task.wait(0.09)

			Lighting.Brightness = BASE_BRIGHTNESS + 3.1 * intensity
			Lighting.ExposureCompensation = BASE_EXPOSURE + 0.95 * intensity
			if bloom then
				bloom.Intensity = BASE_BLOOM_INTENSITY + 1.05 * intensity
			end
			task.wait(0.11)

			-- Smooth decay back to storm baseline
			for step = 1, 8 do
				local alpha = 1 - (step / 8)
				Lighting.Brightness = BASE_BRIGHTNESS + 1.8 * intensity * alpha
				Lighting.ExposureCompensation = BASE_EXPOSURE + 0.45 * intensity * alpha
				if bloom then
					bloom.Intensity = BASE_BLOOM_INTENSITY + 0.5 * intensity * alpha
				end
				task.wait(0.04)
			end

			Lighting.Brightness = BASE_BRIGHTNESS
			Lighting.ExposureCompensation = BASE_EXPOSURE
			if bloom then
				bloom.Intensity = BASE_BLOOM_INTENSITY
			end
		end
	end)

	-- Damaged streetlamps & Ops Bunker fluorescent flicker loop
	task.spawn(function()
		local flickerTargets: { Instance } = {}
		local lamps = mapFolder:FindFirstChild("Streetlamps")
		if lamps then
			for _, lamp in ipairs(lamps:GetChildren()) do
				if lamp:GetAttribute("Flickers") == true or lamp.Name == "LAMP_4" or lamp.Name == "LAMP_8" or lamp.Name == "LAMP_12" then
					table.insert(flickerTargets, lamp)
				end
			end
		end
		local buildings = mapFolder:FindFirstChild("Buildings")
		if buildings then
			for _, desc in ipairs(buildings:GetDescendants()) do
				if desc:IsA("BasePart") and (desc:GetAttribute("Flickers") == true or (desc.Name == "CeilingLamp" and desc.Parent and desc.Parent.Name == "OpsBunker")) then
					table.insert(flickerTargets, desc)
				end
			end
		end

		while running do
			task.wait(0.14 + math.random() * 0.28)
			for _, target in ipairs(flickerTargets) do
				if math.random() < 0.22 then
					setLampState(target, false, 0)
					task.delay(0.05 + math.random() * 0.14, function()
						if target.Parent then
							setLampState(target, true, 0.75 + math.random() * 0.35)
						end
					end)
				end
			end
		end
	end)
end

return WeatherDirector
