--!strict
-- SoundCatalog.luau
-- Built-in rbxasset://sounds/ catalog shaped with DSP SoundEffects so all audio works reliably offline/online
-- with zero asset permission errors. CustomOverrides lets creators drop in Creator Store IDs later.

local SoundCatalog = {}

export type SoundPreset = {
	Asset: string,
	Volume: number,
	PlaybackSpeed: number,
	Looped: boolean?,
	PitchRange: { number }?,
	RollOffMinDistance: number?,
	RollOffMaxDistance: number?,
	Effects: { { Class: string, Props: { [string]: number } } }?,
}

-- Optional Creator Store overrides: replace nil with "rbxassetid://YOUR_ID" to swap any sound
SoundCatalog.CustomOverrides = {
	RainLoop = nil :: string?,
	StormWind = nil :: string?,
	HorrorDrone = nil :: string?,
	Thunder = nil :: string?,
	Heartbeat = nil :: string?,
	FlashlightClick = nil :: string?,
	FootstepConcrete = nil :: string?,
	FootstepMetal = nil :: string?,
	FootstepWood = nil :: string?,
	FootstepGrass = nil :: string?,
	FootstepWater = nil :: string?,
	GeneratorHum = nil :: string?,
	GeneratorStartup = nil :: string?,
	LockerClank = nil :: string?,
	RadioStatic = nil :: string?,
	StalkerRasp = nil :: string?,
	JumpscareSting = nil :: string?,
	PickupChime = nil :: string?,
	GateSiren = nil :: string?,
}

SoundCatalog.Presets = {
	RainLoop = {
		Asset = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.28,
		PlaybackSpeed = 0.42,
		Looped = true,
		Effects = {
			{
				Class = "EqualizerSoundEffect",
				Props = { LowGain = -8.0, MidGain = -2.0, HighGain = 3.5 },
			},
			{
				Class = "ReverbSoundEffect",
				Props = { DecayTime = 1.6, DryLevel = 0, WetLevel = -8 },
			},
		},
	},
	StormWind = {
		Asset = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.16,
		PlaybackSpeed = 0.24,
		Looped = true,
		Effects = {
			{
				Class = "EqualizerSoundEffect",
				Props = { LowGain = 3.0, MidGain = -4.0, HighGain = -18.0 },
			},
			{
				Class = "TremoloSoundEffect",
				Props = { Frequency = 0.35, Depth = 0.55, Duty = 0.6 },
			},
		},
	},
	HorrorDrone = {
		Asset = "rbxasset://sounds/bass.wav",
		Volume = 0.14,
		PlaybackSpeed = 0.32,
		Looped = true,
		Effects = {
			{
				Class = "EqualizerSoundEffect",
				Props = { LowGain = 6.0, MidGain = -12.0, HighGain = -24.0 },
			},
			{
				Class = "ReverbSoundEffect",
				Props = { DecayTime = 3.2, DryLevel = -4, WetLevel = -3 },
			},
		},
	},
	Thunder = {
		Asset = "rbxasset://sounds/impact_explosion_03.mp3",
		Volume = 0.65,
		PlaybackSpeed = 0.34,
		Looped = false,
		PitchRange = { 0.28, 0.44 },
		Effects = {
			{
				Class = "EqualizerSoundEffect",
				Props = { LowGain = 9.0, MidGain = -4.0, HighGain = -16.0 },
			},
			{
				Class = "ReverbSoundEffect",
				Props = { DecayTime = 4.2, DryLevel = -2, WetLevel = -2 },
			},
		},
	},
	Heartbeat = {
		Asset = "rbxasset://sounds/bass.wav",
		Volume = 0.45,
		PlaybackSpeed = 0.62,
		Looped = false,
		Effects = {
			{
				Class = "EqualizerSoundEffect",
				Props = { LowGain = 10.0, MidGain = -16.0, HighGain = -40.0 },
			},
		},
	},
	FlashlightClick = {
		Asset = "rbxasset://sounds/switch.wav",
		Volume = 0.48,
		PlaybackSpeed = 1.18,
		Looped = false,
		PitchRange = { 1.12, 1.24 },
	},
	FootstepConcrete = {
		Asset = "rbxasset://sounds/action_footsteps_plastic.mp3",
		Volume = 0.26,
		PlaybackSpeed = 0.92,
		Looped = false,
		PitchRange = { 0.85, 0.98 },
		Effects = {
			{
				Class = "EqualizerSoundEffect",
				Props = { LowGain = 3.0, MidGain = 0.5, HighGain = -6.0 },
			},
		},
	},
	FootstepMetal = {
		Asset = "rbxasset://sounds/impact_generic.mp3",
		Volume = 0.24,
		PlaybackSpeed = 1.48,
		Looped = false,
		PitchRange = { 1.38, 1.58 },
		Effects = {
			{
				Class = "EqualizerSoundEffect",
				Props = { LowGain = -4.0, MidGain = 4.0, HighGain = 3.0 },
			},
			{
				Class = "ReverbSoundEffect",
				Props = { DecayTime = 0.7, DryLevel = 0, WetLevel = -12 },
			},
		},
	},
	FootstepWood = {
		Asset = "rbxasset://sounds/impact_generic.mp3",
		Volume = 0.25,
		PlaybackSpeed = 0.78,
		Looped = false,
		PitchRange = { 0.72, 0.86 },
		Effects = {
			{
				Class = "EqualizerSoundEffect",
				Props = { LowGain = 5.0, MidGain = -2.0, HighGain = -12.0 },
			},
		},
	},
	FootstepGrass = {
		Asset = "rbxasset://sounds/action_footsteps_plastic.mp3",
		Volume = 0.20,
		PlaybackSpeed = 0.68,
		Looped = false,
		PitchRange = { 0.62, 0.76 },
		Effects = {
			{
				Class = "EqualizerSoundEffect",
				Props = { LowGain = -6.0, MidGain = -3.0, HighGain = 2.0 },
			},
		},
	},
	FootstepWater = {
		Asset = "rbxasset://sounds/impact_water.mp3",
		Volume = 0.34,
		PlaybackSpeed = 1.15,
		Looped = false,
		PitchRange = { 1.05, 1.28 },
		Effects = {
			{
				Class = "EqualizerSoundEffect",
				Props = { LowGain = -4.0, MidGain = 2.0, HighGain = 4.0 },
			},
		},
	},
	GeneratorHum = {
		Asset = "rbxasset://sounds/bass.wav",
		Volume = 0.36,
		PlaybackSpeed = 0.56,
		Looped = true,
		RollOffMinDistance = 8,
		RollOffMaxDistance = 58,
		Effects = {
			{
				Class = "EqualizerSoundEffect",
				Props = { LowGain = 5.0, MidGain = 2.0, HighGain = -12.0 },
			},
			{
				Class = "DistortionSoundEffect",
				Props = { Level = 0.42 },
			},
			{
				Class = "TremoloSoundEffect",
				Props = { Frequency = 14.0, Depth = 0.32, Duty = 0.5 },
			},
		},
	},
	GeneratorStartup = {
		Asset = "rbxasset://sounds/impact_explosion_03.mp3",
		Volume = 0.58,
		PlaybackSpeed = 0.72,
		Looped = false,
		RollOffMinDistance = 12,
		RollOffMaxDistance = 95,
		Effects = {
			{
				Class = "EqualizerSoundEffect",
				Props = { LowGain = 6.0, MidGain = 3.0, HighGain = -4.0 },
			},
			{
				Class = "DistortionSoundEffect",
				Props = { Level = 0.35 },
			},
		},
	},
	LockerClank = {
		Asset = "rbxasset://sounds/impact_generic.mp3",
		Volume = 0.52,
		PlaybackSpeed = 0.92,
		Looped = false,
		PitchRange = { 0.85, 0.98 },
		Effects = {
			{
				Class = "ReverbSoundEffect",
				Props = { DecayTime = 1.1, DryLevel = 0, WetLevel = -10 },
			},
		},
	},
	RadioStatic = {
		Asset = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.25,
		PlaybackSpeed = 0.85,
		Looped = false,
		Effects = {
			{
				Class = "DistortionSoundEffect",
				Props = { Level = 0.48 },
			},
			{
				Class = "EqualizerSoundEffect",
				Props = { LowGain = -12.0, MidGain = 4.0, HighGain = -6.0 },
			},
		},
	},
	PickupChime = {
		Asset = "rbxasset://sounds/button.wav",
		Volume = 0.34,
		PlaybackSpeed = 1.05,
		Looped = false,
	},
	StalkerRasp = {
		Asset = "rbxasset://sounds/action_falling.mp3",
		Volume = 0.48,
		PlaybackSpeed = 0.38,
		Looped = true,
		RollOffMinDistance = 6,
		RollOffMaxDistance = 54,
		Effects = {
			{
				Class = "PitchShiftSoundEffect",
				Props = { Octave = 0.55 },
			},
			{
				Class = "DistortionSoundEffect",
				Props = { Level = 0.65 },
			},
			{
				Class = "EqualizerSoundEffect",
				Props = { LowGain = 6.0, MidGain = 2.0, HighGain = -8.0 },
			},
		},
	},
	JumpscareSting = {
		Asset = "rbxasset://sounds/impact_explosion_03.mp3",
		Volume = 0.85,
		PlaybackSpeed = 1.35,
		Looped = false,
		Effects = {
			{
				Class = "DistortionSoundEffect",
				Props = { Level = 0.82 },
			},
			{
				Class = "EqualizerSoundEffect",
				Props = { LowGain = 8.0, MidGain = 8.0, HighGain = 6.0 },
			},
			{
				Class = "ReverbSoundEffect",
				Props = { DecayTime = 2.4, DryLevel = 0, WetLevel = -4 },
			},
		},
	},
	GateSiren = {
		Asset = "rbxasset://sounds/electronicpingshort.wav",
		Volume = 0.38,
		PlaybackSpeed = 0.52,
		Looped = true,
		RollOffMinDistance = 16,
		RollOffMaxDistance = 135,
		Effects = {
			{
				Class = "DistortionSoundEffect",
				Props = { Level = 0.45 },
			},
			{
				Class = "ReverbSoundEffect",
				Props = { DecayTime = 2.6, DryLevel = 0, WetLevel = -6 },
			},
		},
	},
}

function SoundCatalog.ResolveAsset(presetName: string): string
	local override = (SoundCatalog.CustomOverrides :: { [string]: string? })[presetName]
	if override and override ~= "" then
		return override
	end
	local preset = (SoundCatalog.Presets :: { [string]: SoundPreset })[presetName]
	if preset then
		return preset.Asset
	end
	return "rbxasset://sounds/switch.wav"
end

function SoundCatalog.CreateSound(presetName: string, parent: Instance): Sound
	local preset = (SoundCatalog.Presets :: { [string]: SoundPreset })[presetName]
	local sound = Instance.new("Sound")
	sound.Name = presetName
	sound.SoundId = SoundCatalog.ResolveAsset(presetName)
	if preset then
		sound.Volume = preset.Volume
		sound.PlaybackSpeed = preset.PlaybackSpeed
		sound.Looped = preset.Looped == true
		if preset.RollOffMinDistance then
			sound.RollOffMinDistance = preset.RollOffMinDistance
		end
		if preset.RollOffMaxDistance then
			sound.RollOffMaxDistance = preset.RollOffMaxDistance
		end
		if preset.Effects then
			for i, fxDef in ipairs(preset.Effects) do
				local ok, fx = pcall(Instance.new, fxDef.Class)
				if ok and fx then
					fx.Name = fxDef.Class .. "_" .. tostring(i)
					for propName, propVal in pairs(fxDef.Props) do
						pcall(function()
							(fx :: any)[propName] = propVal
						end)
					end
					fx.Parent = sound
				end
			end
		end
	end
	sound.Parent = parent
	return sound
end

function SoundCatalog.PlayOneShot(presetName: string, parent: Instance, volumeScale: number?)
	local preset = (SoundCatalog.Presets :: { [string]: SoundPreset })[presetName]
	local sound = SoundCatalog.CreateSound(presetName, parent)
	if volumeScale then
		sound.Volume = sound.Volume * volumeScale
	end
	if preset and preset.PitchRange then
		local minP = preset.PitchRange[1]
		local maxP = preset.PitchRange[2]
		sound.PlaybackSpeed = minP + math.random() * (maxP - minP)
	end
	sound.Looped = false
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	task.delay(8, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
	return sound
end

return SoundCatalog
