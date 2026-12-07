--!strict
-- GameDirector.luau
-- Manages the full Blackpine Outpost mission lifecycle, player inventory/stealth state,
-- 45s extraction gate hydraulics, death/respawn, and full round resets.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local SoundCatalog = require(Modules:WaitForChild("SoundCatalog"))
local WorldLayout = require(Modules:WaitForChild("WorldLayout"))

local WorldBuilder = require(ServerScriptService:WaitForChild("WorldBuilder"))
local InteractionSystem = require(ServerScriptService:WaitForChild("InteractionSystem"))
local StalkerAI = require(ServerScriptService:WaitForChild("StalkerAI"))

local GameDirector = {}

type PlayerState = {
	HasStarted: boolean,
	IsDead: boolean,
	IsHiding: boolean,
	IsCrouching: boolean,
	FlashlightOn: boolean,
	IsSprinting: boolean,
	TimesHidden: number,
	CloseCalls: number,
	LastCloseCallTime: number,
	LockerId: string?,
	LockerExitCF: CFrame?,
}

local mapRef: Instance? = nil
local remotes: { [string]: RemoteEvent } = {}

local roundState = GameConfig.RoundState.Title
local fusesHeld = 0
local generatorsOnline = 0
local onlineGens: { [string]: boolean } = {}
local cluesRead: { [string]: boolean } = {}
local cluesCount = 0
local missionStartTime = os.clock()
local extractionTimeLeft = 0.0
local extractionToken = 0

local playerStates: { [Player]: PlayerState } = {}
local gateTween: Tween? = nil
local gateSirenSound: Sound? = nil

local function getOrCreateState(player: Player): PlayerState
	local st = playerStates[player]
	if not st then
		st = {
			HasStarted = false,
			IsDead = false,
			IsHiding = false,
			IsCrouching = false,
			FlashlightOn = true,
			IsSprinting = false,
			TimesHidden = 0,
			CloseCalls = 0,
			LastCloseCallTime = 0,
			LockerId = nil,
			LockerExitCF = nil,
		}
		playerStates[player] = st
	end
	return st
end

local function buildGameStatePayload(forPlayer: Player?): { [string]: any }
	local st = if forPlayer then getOrCreateState(forPlayer) else nil
	local effectiveState = roundState
	if st then
		if not st.HasStarted and roundState == GameConfig.RoundState.Title then
			effectiveState = GameConfig.RoundState.Title
		elseif st.IsDead then
			effectiveState = GameConfig.RoundState.Failed
		end
	end
	return {
		State = effectiveState,
		GeneratorsOnline = generatorsOnline,
		TotalGenerators = GameConfig.Mission.TotalGenerators,
		FusesHeld = fusesHeld,
		CluesFound = cluesCount,
		TotalClues = GameConfig.Mission.TotalClues,
		ExtractionTimeLeft = math.ceil(math.max(0, extractionTimeLeft)),
		ElapsedTime = math.max(0, os.clock() - missionStartTime),
		TimesHidden = if st then st.TimesHidden else 0,
		CloseCalls = if st then st.CloseCalls else 0,
	}
end

local function pushGameState(targetPlayer: Player?)
	local rem = remotes.GameState
	if not rem then
		return
	end
	if targetPlayer then
		rem:FireClient(targetPlayer, buildGameStatePayload(targetPlayer))
	else
		for _, plr in ipairs(Players:GetPlayers()) do
			rem:FireClient(plr, buildGameStatePayload(plr))
		end
	end
end

local function pushPlayerUpdate(player: Player, extra: { [string]: any }?)
	local rem = remotes.PlayerUpdate
	if not rem then
		return
	end
	local st = getOrCreateState(player)
	local payload: { [string]: any } = {
		IsHiding = st.IsHiding,
		IsCrouching = st.IsCrouching,
		FlashlightOn = st.FlashlightOn,
		FusesHeld = fusesHeld,
		GeneratorsOnline = generatorsOnline,
		CluesFound = cluesCount,
	}
	if extra then
		for k, v in pairs(extra) do
			payload[k] = v
		end
	end
	rem:FireClient(player, payload)
end

local function notify(player: Player?, text: string, color: Color3?)
	local rem = remotes.Notification
	if not rem then
		return
	end
	local payload = {
		Text = text,
		Color = color or Color3.fromRGB(225, 225, 215),
	}
	if player then
		rem:FireClient(player, payload)
	else
		rem:FireAllClients(payload)
	end
end

local function broadcastRadio(lineKey: string)
	local rem = remotes.RadioMessage
	if not rem then
		return
	end
	local line = (GameConfig.RadioLines :: { [string]: any })[lineKey]
	if line then
		rem:FireAllClients(line)
	end
end

local function setCharacterFrozen(player: Player, frozen: boolean)
	local char = player.Character
	if not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hum then
		if frozen then
			hum.WalkSpeed = 0
			hum.JumpPower = 0
		else
			hum.WalkSpeed = GameConfig.Movement.WalkSpeed
			hum.JumpPower = GameConfig.Movement.JumpPower
		end
	end
	if hrp and hrp:IsA("BasePart") then
		hrp.Anchored = frozen
	end
end

local function teleportToGuardhouse(player: Player)
	local char = player.Character
	if not char then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		hrp.Anchored = false
		hrp.CFrame = CFrame.new(WorldLayout.SpawnPosition) * CFrame.Angles(0, math.rad(180), 0)
		hrp.AssemblyLinearVelocity = Vector3.zero
	end
end

local function setGateClosedVisuals()
	if gateTween then
		gateTween:Cancel()
		gateTween = nil
	end
	if gateSirenSound then
		gateSirenSound:Stop()
	end
	if not mapRef then
		return
	end
	local ext = mapRef:FindFirstChild("Extraction")
	if not ext then
		return
	end
	local gate = ext:FindFirstChild("Gate")
	if not gate then
		return
	end
	local door = gate:FindFirstChild("BlastDoor")
	if door and door:IsA("BasePart") then
		door.CFrame = CFrame.new(WorldLayout.Extraction.GateCenter.X, 6.1, WorldLayout.Extraction.GateCenter.Z)
		door.CanCollide = true
	end
	local sl = gate:FindFirstChild("GateStatusLight")
	if sl and sl:IsA("BasePart") then
		sl.Color = Color3.fromRGB(220, 45, 45)
		local pt = sl:FindFirstChildOfClass("PointLight")
		if pt then
			pt.Color = sl.Color
		end
	end
end

local function exitLockerForPlayer(player: Player)
	local st = getOrCreateState(player)
	if not st.IsHiding then
		return
	end
	local exitCF = InteractionSystem.FreeLocker(player) or st.LockerExitCF
	st.IsHiding = false
	st.LockerId = nil
	st.LockerExitCF = nil
	StalkerAI.OnPlayerExitedLocker(player)

	local char = player.Character
	if char then
		local hrp = char:FindFirstChild("HumanoidRootPart")
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hrp and hrp:IsA("BasePart") then
			hrp.Anchored = false
			if exitCF then
				hrp.CFrame = exitCF
			end
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
		if hum then
			hum.WalkSpeed = GameConfig.Movement.WalkSpeed
			hum.JumpPower = GameConfig.Movement.JumpPower
		end
	end
	pushPlayerUpdate(player)
end

local function resetFullMission(startImmediately: boolean)
	extractionToken += 1
	fusesHeld = 0
	generatorsOnline = 0
	table.clear(onlineGens)
	table.clear(cluesRead)
	cluesCount = 0
	extractionTimeLeft = 0
	missionStartTime = os.clock()
	roundState = if startImmediately then GameConfig.RoundState.Playing else GameConfig.RoundState.Title

	setGateClosedVisuals()
	InteractionSystem.ResetAll()
	StalkerAI.SetGeneratorsOnline(0)
	StalkerAI.Reset(GameConfig.Mission.StartGracePeriod)

	for _, plr in ipairs(Players:GetPlayers()) do
		local st = getOrCreateState(plr)
		if st.IsHiding then
			exitLockerForPlayer(plr)
		end
		st.HasStarted = startImmediately
		st.IsDead = false
		st.IsCrouching = false
		st.TimesHidden = 0
		st.CloseCalls = 0
		teleportToGuardhouse(plr)
		setCharacterFrozen(plr, not startImmediately)
		pushPlayerUpdate(plr, { ResetBattery = true })
		pushGameState(plr)
	end

	if startImmediately then
		broadcastRadio("Intro")
	end
end

function GameDirector.HandleClientAction(player: Player, payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local actionType = payload.Type
	local st = getOrCreateState(player)

	if actionType == "StartGame" then
		if not st.HasStarted then
			st.HasStarted = true
			if roundState == GameConfig.RoundState.Title then
				roundState = GameConfig.RoundState.Playing
				missionStartTime = os.clock()
				StalkerAI.Reset(GameConfig.Mission.StartGracePeriod)
				broadcastRadio("Intro")
			end
			setCharacterFrozen(player, false)
			pushGameState(player)
			pushPlayerUpdate(player)
		end
	elseif actionType == "ExitLocker" then
		exitLockerForPlayer(player)
	elseif actionType == "SetFlashlight" then
		st.FlashlightOn = payload.Enabled == true
	elseif actionType == "SetCrouch" then
		st.IsCrouching = payload.Crouching == true
	elseif actionType == "SetSprinting" then
		st.IsSprinting = payload.Sprinting == true
	elseif actionType == "RespawnAtGuardhouse" then
		if st.IsDead then
			st.IsDead = false
			st.IsHiding = false
			st.IsCrouching = false
			teleportToGuardhouse(player)
			setCharacterFrozen(player, false)
			StalkerAI.RelocateFarFromSpawn()
			pushGameState(player)
			pushPlayerUpdate(player, { MinBatteryBoost = 35 })
			broadcastRadio("Respawned")
		end
	elseif actionType == "RetryRound" then
		resetFullMission(true)
	end
end

function GameDirector.OnPlayerAdded(player: Player)
	local st = getOrCreateState(player)

	local function onCharacter(char: Model)
		task.defer(function()
			local hrp = char:WaitForChild("HumanoidRootPart", 5)
			if hrp and hrp:IsA("BasePart") then
				hrp.CFrame = CFrame.new(WorldLayout.SpawnPosition) * CFrame.Angles(0, math.rad(180), 0)
			end
			if not st.HasStarted or st.IsDead then
				setCharacterFrozen(player, true)
			end
			pushGameState(player)
			pushPlayerUpdate(player)
		end)
	end

	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
	pushGameState(player)
	pushPlayerUpdate(player)
end

function GameDirector.OnPlayerRemoving(player: Player)
	local st = playerStates[player]
	if st and st.IsHiding then
		InteractionSystem.FreeLocker(player)
	end
	playerStates[player] = nil
end

function GameDirector.Init(mapFolder: Instance, remoteMap: { [string]: RemoteEvent })
	mapRef = mapFolder
	remotes = remoteMap

	-- Prepare gate siren sound
	local ext = mapFolder:FindFirstChild("Extraction")
	if ext then
		local gate = ext:FindFirstChild("Gate")
		if gate then
			local gantry = gate:FindFirstChild("Gantry")
			if gantry and gantry:IsA("BasePart") then
				gateSirenSound = SoundCatalog.CreateSound("GateSiren", gantry)
			end
		end
	end

	-- Wire InteractionSystem callbacks
	InteractionSystem.Init(mapFolder, {
		TryActivateGenerator = function(player: Player, genId: string, _genModel: Model): boolean
			local st = getOrCreateState(player)
			if not st.HasStarted or st.IsDead then
				return false
			end
			if onlineGens[genId] then
				return false
			end
			if fusesHeld <= 0 then
				notify(player, "NO FUSE HELD — Search desks and shelves for a Main Fuse!", Color3.fromRGB(255, 130, 95))
				return false
			end

			fusesHeld -= 1
			onlineGens[genId] = true
			generatorsOnline += 1
			StalkerAI.SetGeneratorsOnline(generatorsOnline)

			for _, gDef in ipairs(WorldLayout.Generators) do
				if gDef.Id == genId then
					StalkerAI.AlertToPosition(gDef.Position, 1.0)
					break
				end
			end

			if mapRef then
				if generatorsOnline >= GameConfig.Mission.TotalGenerators then
					WorldBuilder.UpdateExtractionBoard(mapRef, "GATE OVERRIDE READY", "PRESS [E] AT CONSOLE TO EXTRACT", true)
				else
					WorldBuilder.UpdateExtractionBoard(
						mapRef,
						"EXTRACTION GATE LOCKED",
						string.format("POWER REQUIRED: %d / %d GENERATORS", generatorsOnline, GameConfig.Mission.TotalGenerators),
						false
					)
				end
			end

			notify(nil, string.format("Generator %s ONLINE (%d/4)", genId, generatorsOnline), Color3.fromRGB(125, 245, 145))
			if generatorsOnline == 1 then
				broadcastRadio("Gen1")
			elseif generatorsOnline == 2 then
				broadcastRadio("Gen2")
			elseif generatorsOnline == 3 then
				broadcastRadio("Gen3")
			elseif generatorsOnline >= 4 then
				broadcastRadio("AllGensOnline")
				local extFolder = mapFolder:FindFirstChild("Extraction")
				if extFolder then
					local console = extFolder:FindFirstChild("Console")
					if console then
						local led = console:FindFirstChild("StatusLED")
						if led and led:IsA("BasePart") then
							led.Color = Color3.fromRGB(255, 190, 55)
							local pt = led:FindFirstChildOfClass("PointLight")
							if pt then
								pt.Color = led.Color
							end
						end
					end
				end
			end

			pushGameState(nil)
			pushPlayerUpdate(player)
			return true
		end,

		OnFuseCollected = function(player: Player, _fuseId: string)
			fusesHeld += 1
			notify(player, string.format("Main Fuse collected (%d in inventory)", fusesHeld), Color3.fromRGB(255, 200, 110))
			local char = player.Character
			if char and char.PrimaryPart then
				SoundCatalog.PlayOneShot("PickupChime", char.PrimaryPart, 0.9)
			end
			pushGameState(nil)
			pushPlayerUpdate(player)
		end,

		OnBatteryCollected = function(player: Player, _battId: string)
			notify(player, string.format("Spare Battery collected (+%d%%)", GameConfig.Flashlight.BatteryPickupRestore), Color3.fromRGB(115, 235, 175))
			local char = player.Character
			if char and char.PrimaryPart then
				SoundCatalog.PlayOneShot("PickupChime", char.PrimaryPart, 1.0)
			end
			pushPlayerUpdate(player, { BatteryAdd = GameConfig.Flashlight.BatteryPickupRestore })
		end,

		OnClueRead = function(player: Player, clueId: string)
			if not cluesRead[clueId] then
				cluesRead[clueId] = true
				cluesCount += 1
				pushGameState(nil)
				pushPlayerUpdate(player)
			end
			local clueData = (GameConfig.Clues :: { [string]: any })[clueId]
			if clueData and remotes.ClueOpened then
				remotes.ClueOpened:FireClient(player, clueData)
			end
		end,

		TryEnterLocker = function(player: Player, lockerId: string, insideCF: CFrame, exitCF: CFrame): boolean
			local st = getOrCreateState(player)
			if not st.HasStarted or st.IsDead or st.IsHiding then
				return false
			end
			st.IsHiding = true
			st.LockerId = lockerId
			st.LockerExitCF = exitCF
			st.TimesHidden += 1

			local char = player.Character
			if char then
				local hrp = char:FindFirstChild("HumanoidRootPart")
				local hum = char:FindFirstChildOfClass("Humanoid")
				if hrp and hrp:IsA("BasePart") then
					hrp.Anchored = true
					hrp.CFrame = insideCF
				end
				if hum then
					hum.WalkSpeed = 0
					hum.JumpPower = 0
				end
			end

			StalkerAI.OnPlayerEnteredLocker(player, insideCF.Position)
			pushPlayerUpdate(player)
			return true
		end,

		TryActivateExtraction = function(player: Player): boolean
			if roundState ~= GameConfig.RoundState.Playing then
				return false
			end
			if generatorsOnline < GameConfig.Mission.TotalGenerators then
				notify(
					player,
					string.format("INSUFFICIENT VOLTAGE — %d/4 Generators Online", generatorsOnline),
					Color3.fromRGB(255, 115, 95)
				)
				return false
			end

			roundState = GameConfig.RoundState.ExtractionCountdown
			extractionTimeLeft = GameConfig.Mission.ExtractionCountdownSeconds
			extractionToken += 1
			local myToken = extractionToken

			broadcastRadio("GateCountdownStart")
			notify(nil, "BLAST GATE LIFTING — Survive 45s until clearance!", Color3.fromRGB(255, 200, 95))
			pushGameState(nil)

			if gateSirenSound then
				gateSirenSound:Play()
			end

			-- Tween BlastDoor upward over 45s
			local extFolder = mapFolder:FindFirstChild("Extraction")
			local gate = if extFolder then extFolder:FindFirstChild("Gate") else nil
			local door = if gate then gate:FindFirstChild("BlastDoor") else nil
			local statusLight = if gate then gate:FindFirstChild("GateStatusLight") else nil

			if door and door:IsA("BasePart") then
				local targetCF = CFrame.new(WorldLayout.Extraction.GateCenter.X, 17.8, WorldLayout.Extraction.GateCenter.Z)
				gateTween = TweenService:Create(
					door,
					TweenInfo.new(GameConfig.Mission.ExtractionCountdownSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
					{ CFrame = targetCF }
				)
				gateTween:Play()
			end

			task.spawn(function()
				local halfwaySent = false
				local lastAlert = 0.0
				while roundState == GameConfig.RoundState.ExtractionCountdown and extractionToken == myToken do
					task.wait(0.25)
					extractionTimeLeft -= 0.25
					lastAlert += 0.25

					if statusLight and statusLight:IsA("BasePart") then
						local amber = (math.floor(os.clock() * 4) % 2) == 0
						statusLight.Color = if amber then Color3.fromRGB(255, 175, 45) else Color3.fromRGB(160, 40, 35)
					end

					if lastAlert >= 6.0 then
						lastAlert = 0
						StalkerAI.AlertToPosition(WorldLayout.Extraction.GateCenter + Vector3.new(12, 0, 0), 1.0)
					end

					if not halfwaySent and extractionTimeLeft <= 20 then
						halfwaySent = true
						broadcastRadio("GateHalfway")
					end

					if mapRef then
						WorldBuilder.UpdateExtractionBoard(
							mapRef,
							"HYDRAULICS ACTIVE",
							string.format("CLEARANCE IN %d SECONDS", math.ceil(math.max(0, extractionTimeLeft))),
							true
						)
					end

					pushGameState(nil)

					if extractionTimeLeft <= 0 then
						roundState = GameConfig.RoundState.GateOpen
						if door and door:IsA("BasePart") then
							door.CanCollide = false
						end
						if statusLight and statusLight:IsA("BasePart") then
							statusLight.Color = Color3.fromRGB(70, 245, 115)
							local pt = statusLight:FindFirstChildOfClass("PointLight")
							if pt then
								pt.Color = statusLight.Color
							end
						end
						if gateSirenSound then
							gateSirenSound:Stop()
						end
						if mapRef then
							WorldBuilder.UpdateExtractionBoard(mapRef, "GATE OPEN // EXTRACT!", "BOARD RESCUE APC OUTSIDE", true)
						end
						broadcastRadio("GateOpen")
						notify(nil, "WEST GATE OPEN — Sprint to the Armored Rescue APC!", Color3.fromRGB(115, 255, 150))
						pushGameState(nil)
						break
					end
				end
			end)

			return true
		end,
	})

	-- Start StalkerAI with player state query & catch callback
	StalkerAI.Init(
		function(plr: Player)
			local st = getOrCreateState(plr)
			local vulnerable = st.HasStarted
				and not st.IsDead
				and roundState ~= GameConfig.RoundState.Title
				and roundState ~= GameConfig.RoundState.Escaped
			return {
				Vulnerable = vulnerable,
				Hiding = st.IsHiding,
				Crouching = st.IsCrouching,
				FlashlightOn = st.FlashlightOn,
				Sprinting = st.IsSprinting,
			}
		end,
		function(plr: Player, headCFrame: CFrame)
			local st = getOrCreateState(plr)
			if st.IsDead then
				return
			end
			if st.IsHiding then
				exitLockerForPlayer(plr)
			end
			st.IsDead = true
			setCharacterFrozen(plr, true)
			if remotes.TriggerJumpscare then
				remotes.TriggerJumpscare:FireClient(plr, {
					HeadCFrame = headCFrame,
				})
			end
			task.delay(1.95, function()
				if plr.Parent and st.IsDead then
					pushGameState(plr)
				end
			end)
		end,
		remotes.StalkerTelemetry
	)

	-- Periodic Extraction Zone & Close Call monitor
	task.spawn(function()
		while true do
			task.wait(0.18)
			if roundState == GameConfig.RoundState.GateOpen then
				for _, plr in ipairs(Players:GetPlayers()) do
					local st = getOrCreateState(plr)
					local char = plr.Character
					local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
					if st.HasStarted and not st.IsDead and hrp and hrp:IsA("BasePart") then
						local d = (hrp.Position - WorldLayout.Extraction.ZonePosition).Magnitude
						if d <= GameConfig.Mission.ExtractionRadius then
							roundState = GameConfig.RoundState.Escaped
							setCharacterFrozen(plr, true)
							pushGameState(nil)
							break
						end
					end
				end
			end
		end
	end)

	-- Close call tracking via telemetry heartbeat
	task.spawn(function()
		local warden: Model? = nil
		while true do
			task.wait(0.4)
			if not warden or not warden.Parent then
				warden = Workspace:FindFirstChild("HollowWarden") :: Model?
			end
			local torso = if warden then warden:FindFirstChild("Torso") else nil
			if torso and torso:IsA("BasePart") then
				local now = os.clock()
				for _, plr in ipairs(Players:GetPlayers()) do
					local st = getOrCreateState(plr)
					local char = plr.Character
					local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
					if st.HasStarted and not st.IsDead and hrp and hrp:IsA("BasePart") then
						local dist = (hrp.Position - torso.Position).Magnitude
						if dist <= GameConfig.Mission.CloseCallDistance and (now - st.LastCloseCallTime) > 8.0 then
							st.LastCloseCallTime = now
							st.CloseCalls += 1
						end
					end
				end
			end
		end
	end)
end

return GameDirector
