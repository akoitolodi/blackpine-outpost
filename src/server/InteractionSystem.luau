--!strict
-- InteractionSystem.luau
-- Attaches server-validated ProximityPrompts to generators, fuses, batteries, clues, lockers,
-- and the extraction console, and handles their physical/audio state transitions.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local SoundCatalog = require(Modules:WaitForChild("SoundCatalog"))
local WorldLayout = require(Modules:WaitForChild("WorldLayout"))
local WorldBuilder = require(ServerScriptService:WaitForChild("WorldBuilder"))

local InteractionSystem = {}

export type Callbacks = {
	TryActivateGenerator: (player: Player, genId: string, genModel: Model) -> boolean,
	OnFuseCollected: (player: Player, fuseId: string) -> (),
	OnBatteryCollected: (player: Player, battId: string) -> (),
	OnClueRead: (player: Player, clueId: string) -> (),
	TryEnterLocker: (player: Player, lockerId: string, insideCFrame: CFrame, exitCFrame: CFrame) -> boolean,
	TryActivateExtraction: (player: Player) -> boolean,
}

type LockerRecord = {
	Id: string,
	Model: Model,
	Prompt: ProximityPrompt,
	OccupiedBy: Player?,
	InsideCFrame: CFrame,
	ExitCFrame: CFrame,
}

local mapRef: Instance? = nil
local callbacksRef: Callbacks? = nil
local lockerRecords: { [string]: LockerRecord } = {}
local pickupModels: { { Model: Model, Prompt: ProximityPrompt, Kind: string } } = {}
local generatorRecords: { { Id: string, Model: Model, Prompt: ProximityPrompt, HumSound: Sound? } } = {}
local consolePrompt: ProximityPrompt? = nil

local function getPromptPart(model: Instance): BasePart?
	local pp = model:FindFirstChild("PromptPart")
	if pp and pp:IsA("BasePart") then
		return pp
	end
	if model:IsA("Model") and model.PrimaryPart then
		return model.PrimaryPart
	end
	return model:FindFirstChildWhichIsA("BasePart")
end

local function makePrompt(parent: BasePart, actionText: string, objectText: string, holdTime: number, maxDist: number): ProximityPrompt
	local existing = parent:FindFirstChildOfClass("ProximityPrompt")
	if existing then
		existing:Destroy()
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = holdTime
	prompt.MaxActivationDistance = maxDist
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Default
	prompt.Parent = parent
	return prompt
end

local function setModelVisible(model: Model, visible: boolean)
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Transparency = if visible then (desc:GetAttribute("OrigTransparency") :: number? or 0) else 1
		elseif desc:IsA("Light") then
			desc.Enabled = visible
		end
	end
end

function InteractionSystem.SetGeneratorOnlineVisual(genModel: Model, online: boolean)
	local led = genModel:FindFirstChild("StatusLED")
	if led and led:IsA("BasePart") then
		led.Color = if online then Color3.fromRGB(75, 245, 115) else Color3.fromRGB(220, 45, 45)
		local pt = led:FindFirstChildOfClass("PointLight")
		if pt then
			pt.Color = led.Color
			pt.Brightness = if online then 1.9 else 1.3
		end
	end

	local areaLight = genModel:FindFirstChild("AreaLightPart")
	if areaLight and areaLight:IsA("BasePart") then
		local flood = areaLight:FindFirstChildOfClass("PointLight")
		if flood then
			flood.Enabled = online
		end
	end

	local ex = genModel:FindFirstChild("ExhaustAnchor")
	if ex and ex:IsA("BasePart") then
		local smoke = ex:FindFirstChild("ExhaustSmoke")
		if smoke and smoke:IsA("ParticleEmitter") then
			smoke.Enabled = online
		end
	end

	WorldBuilder.UpdateGeneratorLabel(genModel, online)
end

function InteractionSystem.FreeLocker(player: Player): CFrame?
	for _, rec in pairs(lockerRecords) do
		if rec.OccupiedBy == player then
			rec.OccupiedBy = nil
			rec.Prompt.Enabled = true
			local pp = getPromptPart(rec.Model)
			if pp then
				SoundCatalog.PlayOneShot("LockerClank", pp, 0.7)
			end
			return rec.ExitCFrame
		end
	end
	return nil
end

function InteractionSystem.ResetAll()
	-- Reset Generators
	for _, gRec in ipairs(generatorRecords) do
		InteractionSystem.SetGeneratorOnlineVisual(gRec.Model, false)
		gRec.Prompt.Enabled = true
		if gRec.HumSound then
			gRec.HumSound:Stop()
		end
	end

	-- Reset Pickups (Fuses & Batteries)
	for _, pRec in ipairs(pickupModels) do
		setModelVisible(pRec.Model, true)
		pRec.Prompt.Enabled = true
	end

	-- Reset Lockers
	for _, lRec in pairs(lockerRecords) do
		lRec.OccupiedBy = nil
		lRec.Prompt.Enabled = true
	end

	-- Reset Console
	if consolePrompt then
		consolePrompt.Enabled = true
	end
	if mapRef then
		local ext = mapRef:FindFirstChild("Extraction")
		if ext then
			local console = ext:FindFirstChild("Console")
			if console then
				local led = console:FindFirstChild("StatusLED")
				if led and led:IsA("BasePart") then
					led.Color = Color3.fromRGB(220, 45, 45)
					local pt = led:FindFirstChildOfClass("PointLight")
					if pt then
						pt.Color = led.Color
					end
				end
			end
		end
		WorldBuilder.UpdateExtractionBoard(mapRef, "EXTRACTION GATE LOCKED", "POWER REQUIRED: 0 / 4 GENERATORS", false)
	end
end

function InteractionSystem.Init(mapFolder: Instance, callbacks: Callbacks)
	mapRef = mapFolder
	callbacksRef = callbacks
	table.clear(lockerRecords)
	table.clear(pickupModels)
	table.clear(generatorRecords)

	-- 1. Generators
	local gensFolder = mapFolder:FindFirstChild("Generators")
	if gensFolder then
		local genById: { [string]: any } = {}
		for _, gDef in ipairs(WorldLayout.Generators) do
			genById[gDef.Id] = gDef
		end
		for _, gModel in ipairs(gensFolder:GetChildren()) do
			if gModel:IsA("Model") then
				local pp = getPromptPart(gModel)
				if pp then
					local gDef = genById[gModel.Name]
					local label = if gDef then gDef.Name else gModel.Name
					local prompt = makePrompt(pp, "Install Fuse & Start", label, 1.4, 9.5)
					local hum = SoundCatalog.CreateSound("GeneratorHum", pp)
					local rec = {
						Id = gModel.Name,
						Model = gModel,
						Prompt = prompt,
						HumSound = hum,
					}
					table.insert(generatorRecords, rec)

					prompt.Triggered:Connect(function(player)
						if callbacksRef and callbacksRef.TryActivateGenerator(player, gModel.Name, gModel) then
							prompt.Enabled = false
							InteractionSystem.SetGeneratorOnlineVisual(gModel, true)
							SoundCatalog.PlayOneShot("GeneratorStartup", pp, 1.0)
							if hum then
								hum:Play()
							end
						end
					end)
				end
			end
		end
	end

	-- 2. Fuses
	local fusesFolder = mapFolder:FindFirstChild("Fuses")
	if fusesFolder then
		for _, fModel in ipairs(fusesFolder:GetChildren()) do
			if fModel:IsA("Model") then
				for _, desc in ipairs(fModel:GetDescendants()) do
					if desc:IsA("BasePart") then
						desc:SetAttribute("OrigTransparency", desc.Transparency)
					end
				end
				local pp = getPromptPart(fModel)
				if pp then
					local prompt = makePrompt(pp, "Take Main Fuse", "Heavy-Duty Fuse", 0, 8.5)
					table.insert(pickupModels, { Model = fModel, Prompt = prompt, Kind = "Fuse" })
					prompt.Triggered:Connect(function(player)
						if not prompt.Enabled then
							return
						end
						prompt.Enabled = false
						setModelVisible(fModel, false)
						if callbacksRef then
							callbacksRef.OnFuseCollected(player, fModel.Name)
						end
					end)
				end
			end
		end
	end

	-- 3. Batteries
	local battsFolder = mapFolder:FindFirstChild("Batteries")
	if battsFolder then
		for _, bModel in ipairs(battsFolder:GetChildren()) do
			if bModel:IsA("Model") then
				for _, desc in ipairs(bModel:GetDescendants()) do
					if desc:IsA("BasePart") then
						desc:SetAttribute("OrigTransparency", desc.Transparency)
					end
				end
				local pp = getPromptPart(bModel)
				if pp then
					local prompt = makePrompt(pp, "Take Spare Battery", "Lithium Cell (+48%)", 0, 8.5)
					table.insert(pickupModels, { Model = bModel, Prompt = prompt, Kind = "Battery" })
					prompt.Triggered:Connect(function(player)
						if not prompt.Enabled then
							return
						end
						prompt.Enabled = false
						setModelVisible(bModel, false)
						if callbacksRef then
							callbacksRef.OnBatteryCollected(player, bModel.Name)
						end
					end)
				end
			end
		end
	end

	-- 4. Clues
	local cluesFolder = mapFolder:FindFirstChild("Clues")
	if cluesFolder then
		for _, cModel in ipairs(cluesFolder:GetChildren()) do
			if cModel:IsA("Model") then
				local pp = getPromptPart(cModel)
				if pp then
					local clueDef = (GameConfig.Clues :: { [string]: any })[cModel.Name]
					local title = if clueDef then clueDef.Title else "Field Note"
					local prompt = makePrompt(pp, "Read Field Note", title, 0, 8.5)
					prompt.Triggered:Connect(function(player)
						if callbacksRef then
							callbacksRef.OnClueRead(player, cModel.Name)
						end
					end)
				end
			end
		end
	end

	-- 5. Hiding Lockers
	local lockersFolder = mapFolder:FindFirstChild("Lockers")
	if lockersFolder then
		local layoutById: { [string]: any } = {}
		for _, lDef in ipairs(WorldLayout.Lockers) do
			layoutById[lDef.Id] = lDef
		end
		for _, lModel in ipairs(lockersFolder:GetChildren()) do
			if lModel:IsA("Model") then
				local pp = getPromptPart(lModel)
				if pp then
					local lDef = layoutById[lModel.Name]
					local insidePos = if lDef
						then lDef.InsidePosition
						else Vector3.new(
							(pp:GetAttribute("InsideX") :: number?) or pp.Position.X,
							(pp:GetAttribute("InsideY") :: number?) or pp.Position.Y,
							(pp:GetAttribute("InsideZ") :: number?) or pp.Position.Z
						)
					local lookDir = if lDef
						then lDef.LookDirection
						else Vector3.new(
							(pp:GetAttribute("LookX") :: number?) or 0,
							(pp:GetAttribute("LookY") :: number?) or 0,
							(pp:GetAttribute("LookZ") :: number?) or 1
						)
					local exitPos = if lDef
						then lDef.ExitPosition
						else Vector3.new(
							(pp:GetAttribute("ExitX") :: number?) or pp.Position.X,
							(pp:GetAttribute("ExitY") :: number?) or pp.Position.Y,
							(pp:GetAttribute("ExitZ") :: number?) or (pp.Position.Z + 3.8)
						)
					local insideCF = CFrame.lookAt(insidePos, insidePos + lookDir)
					local exitCF = CFrame.lookAt(exitPos, exitPos + lookDir)

					local prompt = makePrompt(pp, "Hide Inside", "Steel Storage Locker", 0, 8.0)
					local rec: LockerRecord = {
						Id = lModel.Name,
						Model = lModel,
						Prompt = prompt,
						OccupiedBy = nil,
						InsideCFrame = insideCF,
						ExitCFrame = exitCF,
					}
					lockerRecords[lModel.Name] = rec

					prompt.Triggered:Connect(function(player)
						if rec.OccupiedBy ~= nil then
							return
						end
						if callbacksRef and callbacksRef.TryEnterLocker(player, lModel.Name, insideCF, exitCF) then
							rec.OccupiedBy = player
							prompt.Enabled = false
							SoundCatalog.PlayOneShot("LockerClank", pp, 0.85)
						end
					end)
				end
			end
		end
	end

	-- 6. Extraction Console
	local ext = mapFolder:FindFirstChild("Extraction")
	if ext then
		local console = ext:FindFirstChild("Console")
		if console then
			local pp = getPromptPart(console)
			if pp then
				local prompt = makePrompt(pp, "Override West Blast Gate", "Extraction Console", 1.2, 9.5)
				consolePrompt = prompt
				prompt.Triggered:Connect(function(player)
					if callbacksRef and callbacksRef.TryActivateExtraction(player) then
						prompt.Enabled = false
						local led = console:FindFirstChild("StatusLED")
						if led and led:IsA("BasePart") then
							led.Color = Color3.fromRGB(75, 245, 115)
							local pt = led:FindFirstChildOfClass("PointLight")
							if pt then
								pt.Color = led.Color
							end
						end
					end
				end)
			end
		end
	end
end

return InteractionSystem
