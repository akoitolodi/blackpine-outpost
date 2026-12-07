--!strict
-- StalkerAI.luau
-- Builds The Hollow Warden procedural horror rig and runs its 5-state Pathfinding + PatrolGraph AI.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local SoundCatalog = require(Modules:WaitForChild("SoundCatalog"))
local WorldLayout = require(Modules:WaitForChild("WorldLayout"))

local StalkerAI = {}

export type PlayerQueryFn = (player: Player) -> {
	Vulnerable: boolean,
	Hiding: boolean,
	Crouching: boolean,
	FlashlightOn: boolean,
	Sprinting: boolean,
}

export type CatchCallback = (player: Player, headCFrame: CFrame) -> ()

local States = GameConfig.Stalker.States

local model: Model? = nil
local rootPart: Part? = nil
local headPart: Part? = nil
local leftArm: Part? = nil
local rightArm: Part? = nil
local leftLeg: Part? = nil
local rightLeg: Part? = nil
local raspSound: Sound? = nil

local currentState = States.PATROL
local currentPosition = WorldLayout.PatrolGraph.Waypoints[12] + Vector3.new(0, 4.75, 0)
local currentYaw = 0
local currentWaypointIdx = 12
local targetWaypointIdx = 11
local generatorsOnline = 0
local graceUntil = 0
local pausedUntil = 0
local stateTimer = 0
local searchOrigin: Vector3? = nil
local investigateTarget: Vector3? = nil
local activeTargetPlayer: Player? = nil
local spottedInLocker: { [Player]: boolean } = {}
local lastCatchTime: { [Player]: number } = {}

local cachedPathWaypoints: { Vector3 } = {}
local cachedPathIndex = 1
local lastPathComputeTime = 0
local lastPathGoal: Vector3? = nil

local queryPlayerFn: PlayerQueryFn? = nil
local onCatchFn: CatchCallback? = nil
local telemetryRemote: RemoteEvent? = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function makeLimb(name: string, size: Vector3, color: Color3, mat: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function buildStalkerRig(): Model
	local existing = Workspace:FindFirstChild("HollowWarden")
	if existing then
		existing:Destroy()
	end

	local rig = Instance.new("Model")
	rig.Name = "HollowWarden"

	local barkDark = Color3.fromRGB(24, 22, 20)
	local barkChar = Color3.fromRGB(36, 30, 26)
	local boneGray = Color3.fromRGB(78, 72, 66)

	local torso = makeLimb("Torso", Vector3.new(2.2, 3.6, 1.3), barkDark, Enum.Material.Slate, rig)
	torso.CFrame = CFrame.new(currentPosition)
	rig.PrimaryPart = torso

	-- Gaunt ribcage & spine plates
	for i = -1, 1 do
		local rib = makeLimb("Rib_" .. tostring(i + 2), Vector3.new(2.5, 0.32, 1.5), boneGray, Enum.Material.Basalt, rig)
		rib.CFrame = torso.CFrame * CFrame.new(0, i * 0.85, 0)
		rib:SetAttribute("OffsetY", i * 0.85)
	end

	local head = makeLimb("Head", Vector3.new(1.35, 1.75, 1.45), barkChar, Enum.Material.Slate, rig)
	head.CFrame = torso.CFrame * CFrame.new(0, 2.75, -0.15)

	-- Pinprick glowing eyes
	for _, side in ipairs({ -0.32, 0.32 }) do
		local eye = makeLimb("Eye_" .. (if side < 0 then "L" else "R"), Vector3.new(0.18, 0.14, 0.18), Color3.fromRGB(255, 55, 40), Enum.Material.Neon, rig)
		eye.CastShadow = false
		eye.CFrame = head.CFrame * CFrame.new(side, 0.18, -0.72)
	end
	local eyeLight = Instance.new("PointLight")
	eyeLight.Color = Color3.fromRGB(255, 48, 36)
	eyeLight.Brightness = 1.4
	eyeLight.Range = 16
	eyeLight.Parent = head

	-- Antler-like twisted branches
	local antlerOffsets = {
		{ Pos = Vector3.new(-0.7, 1.15, 0.1), Rot = Vector3.new(0.25, 0, 0.45), Sz = Vector3.new(0.26, 2.4, 0.26) },
		{ Pos = Vector3.new(0.7, 1.15, 0.1), Rot = Vector3.new(0.25, 0, -0.45), Sz = Vector3.new(0.26, 2.4, 0.26) },
		{ Pos = Vector3.new(-1.25, 2.0, 0.2), Rot = Vector3.new(-0.2, 0, 0.85), Sz = Vector3.new(0.18, 1.6, 0.18) },
		{ Pos = Vector3.new(1.25, 2.0, 0.2), Rot = Vector3.new(-0.2, 0, -0.85), Sz = Vector3.new(0.18, 1.6, 0.18) },
	}
	for idx, ant in ipairs(antlerOffsets) do
		local b = makeLimb("Antler_" .. tostring(idx), ant.Sz, barkDark, Enum.Material.Wood, rig)
		b:SetAttribute("RelX", ant.Pos.X)
		b:SetAttribute("RelY", ant.Pos.Y)
		b:SetAttribute("RelZ", ant.Pos.Z)
		b:SetAttribute("RotX", ant.Rot.X)
		b:SetAttribute("RotY", ant.Rot.Y)
		b:SetAttribute("RotZ", ant.Rot.Z)
	end

	-- Elongated arms and legs
	local lArm = makeLimb("LeftArm", Vector3.new(0.52, 4.6, 0.52), barkChar, Enum.Material.Slate, rig)
	local rArm = makeLimb("RightArm", Vector3.new(0.52, 4.6, 0.52), barkChar, Enum.Material.Slate, rig)
	local lLeg = makeLimb("LeftLeg", Vector3.new(0.62, 4.7, 0.62), barkDark, Enum.Material.Slate, rig)
	local rLeg = makeLimb("RightLeg", Vector3.new(0.62, 4.7, 0.62), barkDark, Enum.Material.Slate, rig)

	-- Ash ember particle aura
	local ash = Instance.new("ParticleEmitter")
	ash.Name = "AshAura"
	ash.Rate = 22
	ash.Lifetime = NumberRange.new(1.0, 2.0)
	ash.Speed = NumberRange.new(0.8, 2.2)
	ash.SpreadAngle = Vector2.new(180, 180)
	ash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(1, 0.04),
	})
	ash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	ash.Color = ColorSequence.new(Color3.fromRGB(45, 32, 28), Color3.fromRGB(140, 50, 35))
	ash.Parent = torso

	local rasp = SoundCatalog.CreateSound("StalkerRasp", torso)
	rasp:Play()

	rig.Parent = Workspace
	model = rig
	rootPart = torso
	headPart = head
	leftArm = lArm
	rightArm = rArm
	leftLeg = lLeg
	rightLeg = rLeg
	raspSound = rasp

	rayParams.FilterDescendantsInstances = { rig }
	return rig
end

local function updateRigPose(t: number, moveSpeed: number)
	if not model or not rootPart or not headPart or not leftArm or not rightArm or not leftLeg or not rightLeg then
		return
	end
	local stride = math.clamp(moveSpeed / 10.0, 0, 1.6)
	local walkCycle = t * (4.5 + stride * 3.5)
	local bobY = math.abs(math.sin(walkCycle)) * 0.22 * stride
	local leanPitch = if currentState == States.CHASE then -0.16 else -0.07

	local baseCF = CFrame.new(currentPosition + Vector3.new(0, bobY, 0))
		* CFrame.Angles(0, currentYaw, 0)
		* CFrame.Angles(leanPitch, 0, math.sin(walkCycle) * 0.035 * stride)
	rootPart.CFrame = baseCF

	-- Ribs
	for i = 1, 3 do
		local rib = model:FindFirstChild("Rib_" .. tostring(i))
		if rib and rib:IsA("BasePart") then
			local oy = (rib:GetAttribute("OffsetY") :: number?) or 0
			rib.CFrame = baseCF * CFrame.new(0, oy, 0)
		end
	end

	-- Twitching gaunt head
	local twitch = math.sin(t * 2.3) * 0.08 + (if math.sin(t * 11.7) > 0.92 then math.sin(t * 41) * 0.22 else 0)
	local headCF = baseCF * CFrame.new(0, 2.75, -0.22) * CFrame.Angles(0.08, twitch * 0.4, twitch)
	headPart.CFrame = headCF

	local eyeL = model:FindFirstChild("Eye_L")
	if eyeL and eyeL:IsA("BasePart") then
		eyeL.CFrame = headCF * CFrame.new(-0.32, 0.18, -0.72)
	end
	local eyeR = model:FindFirstChild("Eye_R")
	if eyeR and eyeR:IsA("BasePart") then
		eyeR.CFrame = headCF * CFrame.new(0.32, 0.18, -0.72)
	end

	for i = 1, 4 do
		local ant = model:FindFirstChild("Antler_" .. tostring(i))
		if ant and ant:IsA("BasePart") then
			local rx = (ant:GetAttribute("RelX") :: number?) or 0
			local ry = (ant:GetAttribute("RelY") :: number?) or 1
			local rz = (ant:GetAttribute("RelZ") :: number?) or 0
			local ax = (ant:GetAttribute("RotX") :: number?) or 0
			local ay = (ant:GetAttribute("RotY") :: number?) or 0
			local az = (ant:GetAttribute("RotZ") :: number?) or 0
			ant.CFrame = headCF * CFrame.new(rx, ry, rz) * CFrame.Angles(ax, ay, az)
		end
	end

	local armSwing = math.sin(walkCycle) * 0.42 * stride
	local legSwing = math.sin(walkCycle) * 0.52 * stride
	leftArm.CFrame = baseCF * CFrame.new(-1.45, -0.45, 0) * CFrame.Angles(armSwing, 0, 0.12) * CFrame.new(0, -1.6, 0)
	rightArm.CFrame = baseCF * CFrame.new(1.45, -0.45, 0) * CFrame.Angles(-armSwing, 0, -0.12) * CFrame.new(0, -1.6, 0)
	leftLeg.CFrame = baseCF * CFrame.new(-0.62, -1.75, 0) * CFrame.Angles(-legSwing, 0, 0) * CFrame.new(0, -2.15, 0)
	rightLeg.CFrame = baseCF * CFrame.new(0.62, -1.75, 0) * CFrame.Angles(legSwing, 0, 0) * CFrame.new(0, -2.15, 0)
end

local function findNearestWaypoint(pos: Vector3): number
	local bestIdx = 1
	local bestDist = math.huge
	for i, wp in ipairs(WorldLayout.PatrolGraph.Waypoints) do
		local d = (Vector3.new(wp.X, 0, wp.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
		if d < bestDist then
			bestDist = d
			bestIdx = i
		end
	end
	return bestIdx
end

local function bfsNextWaypoint(fromIdx: number, toIdx: number): number
	if fromIdx == toIdx then
		return toIdx
	end
	local queue = { fromIdx }
	local visited: { [number]: boolean } = { [fromIdx] = true }
	local parent: { [number]: number } = {}

	local head = 1
	while head <= #queue do
		local cur = queue[head]
		head += 1
		if cur == toIdx then
			local step = cur
			while parent[step] and parent[step] ~= fromIdx do
				step = parent[step]
			end
			return step
		end
		local neighbors = WorldLayout.PatrolGraph.Neighbors[cur] or {}
		for _, nxt in ipairs(neighbors) do
			if not visited[nxt] then
				visited[nxt] = true
				parent[nxt] = cur
				table.insert(queue, nxt)
			end
		end
	end
	return toIdx
end

local function computeRouteTo(goalPos: Vector3)
	local now = os.clock()
	if lastPathGoal and (lastPathGoal - goalPos).Magnitude < 4.5 and (now - lastPathComputeTime) < 0.75 and cachedPathIndex <= #cachedPathWaypoints then
		return
	end
	lastPathComputeTime = now
	lastPathGoal = goalPos

	local startPos = Vector3.new(currentPosition.X, 1.0, currentPosition.Z)
	local endPos = Vector3.new(goalPos.X, 1.0, goalPos.Z)

	local path = PathfindingService:CreatePath({
		AgentRadius = 2.2,
		AgentHeight = 9.0,
		AgentCanJump = false,
		WaypointSpacing = 6.0,
	})
	local ok = pcall(function()
		path:ComputeAsync(startPos, endPos)
	end)
	if ok and path.Status == Enum.PathStatus.Success then
		local wps = path:GetWaypoints()
		if #wps >= 2 then
			local pts: { Vector3 } = {}
			for i = 2, #wps do
				table.insert(pts, wps[i].Position)
			end
			cachedPathWaypoints = pts
			cachedPathIndex = 1
			return
		end
	end

	-- Reliable fallback via PatrolGraph BFS
	local curWp = findNearestWaypoint(currentPosition)
	local goalWp = findNearestWaypoint(goalPos)
	local nextWp = bfsNextWaypoint(curWp, goalWp)
	cachedPathWaypoints = {
		WorldLayout.PatrolGraph.Waypoints[nextWp],
		goalPos,
	}
	cachedPathIndex = 1
end

local function hasLineOfSight(fromPos: Vector3, toPos: Vector3, targetChar: Model?): boolean
	local filterList: { Instance } = {}
	if model then
		table.insert(filterList, model)
	end
	if targetChar then
		table.insert(filterList, targetChar)
	end
	rayParams.FilterDescendantsInstances = filterList

	local dir = toPos - fromPos
	local result = Workspace:Raycast(fromPos, dir, rayParams)
	return result == nil
end

local function steerToward(goalPos: Vector3, speed: number, dt: number)
	local flatCur = Vector3.new(currentPosition.X, 0, currentPosition.Z)
	local flatGoal = Vector3.new(goalPos.X, 0, goalPos.Z)
	local delta = flatGoal - flatCur
	local dist = delta.Magnitude
	if dist < 0.15 then
		return
	end
	local dir = delta.Unit
	local step = math.min(dist, speed * dt)
	local nextFlat = flatCur + dir * step
	currentPosition = Vector3.new(nextFlat.X, 4.75, nextFlat.Z)

	-- Smoothly rotate toward movement direction (-Z is front of rig)
	local desiredYaw = math.atan2(-dir.X, -dir.Z)
	local diff = math.atan2(math.sin(desiredYaw - currentYaw), math.cos(desiredYaw - currentYaw))
	currentYaw = currentYaw + diff * math.min(1, dt * 8.0)
end

local function moveAlongGoal(goalPos: Vector3, speed: number, dt: number)
	local eyePos = currentPosition + Vector3.new(0, 2.5, 0)
	local directTarget = Vector3.new(goalPos.X, 2.5, goalPos.Z)
	if (goalPos - currentPosition).Magnitude < 28 and hasLineOfSight(eyePos, directTarget, nil) then
		steerToward(goalPos, speed, dt)
		return
	end

	computeRouteTo(goalPos)
	if cachedPathIndex <= #cachedPathWaypoints then
		local wp = cachedPathWaypoints[cachedPathIndex]
		local d = (Vector3.new(wp.X, 0, wp.Z) - Vector3.new(currentPosition.X, 0, currentPosition.Z)).Magnitude
		if d < 2.8 then
			cachedPathIndex += 1
		end
		if cachedPathIndex <= #cachedPathWaypoints then
			steerToward(cachedPathWaypoints[cachedPathIndex], speed, dt)
			return
		end
	end
	steerToward(goalPos, speed, dt)
end

function StalkerAI.AlertToPosition(pos: Vector3, urgency: number)
	if currentState == States.CHASE then
		return
	end
	investigateTarget = pos
	if urgency >= 0.9 and currentState ~= States.STALK then
		currentState = States.INVESTIGATE
		stateTimer = GameConfig.Stalker.InvestigateDuration + 2.5
	elseif currentState == States.PATROL or currentState == States.SEARCH then
		currentState = States.INVESTIGATE
		stateTimer = GameConfig.Stalker.InvestigateDuration
	end
end

function StalkerAI.SetGeneratorsOnline(count: number)
	generatorsOnline = count
end

function StalkerAI.OnPlayerEnteredLocker(player: Player, lockerPos: Vector3)
	if not model or not headPart then
		return
	end
	local headPos = headPart.Position
	local dist = (headPos - lockerPos).Magnitude
	if dist <= GameConfig.Stalker.LockerSpotDistance and hasLineOfSight(headPos, lockerPos + Vector3.new(0, 1.5, 0), player.Character) then
		spottedInLocker[player] = true
		investigateTarget = lockerPos
		activeTargetPlayer = player
		currentState = States.CHASE
	else
		spottedInLocker[player] = false
	end
end

function StalkerAI.OnPlayerExitedLocker(player: Player)
	spottedInLocker[player] = false
end

function StalkerAI.Reset(graceSeconds: number?)
	currentState = States.PATROL
	currentWaypointIdx = 12
	targetWaypointIdx = 11
	currentPosition = WorldLayout.PatrolGraph.Waypoints[12] + Vector3.new(0, 4.75, 0)
	currentYaw = 0
	activeTargetPlayer = nil
	investigateTarget = nil
	searchOrigin = nil
	table.clear(spottedInLocker)
	table.clear(cachedPathWaypoints)
	cachedPathIndex = 1
	lastPathGoal = nil
	graceUntil = os.clock() + (graceSeconds or GameConfig.Mission.StartGracePeriod)
	pausedUntil = 0
	generatorsOnline = 0
	if rootPart then
		updateRigPose(os.clock(), 0)
	end
end

function StalkerAI.RelocateFarFromSpawn()
	currentState = States.PATROL
	currentWaypointIdx = 15
	targetWaypointIdx = 7
	currentPosition = WorldLayout.PatrolGraph.Waypoints[15] + Vector3.new(0, 4.75, 0)
	activeTargetPlayer = nil
	investigateTarget = nil
	searchOrigin = nil
	table.clear(cachedPathWaypoints)
	pausedUntil = os.clock() + 3.0
end

function StalkerAI.Init(playerQuery: PlayerQueryFn, onCatch: CatchCallback, telemetryRem: RemoteEvent)
	queryPlayerFn = playerQuery
	onCatchFn = onCatch
	telemetryRemote = telemetryRem

	buildStalkerRig()
	StalkerAI.Reset(GameConfig.Mission.StartGracePeriod)

	local lastTelemetryTime = 0

	RunService.Heartbeat:Connect(function(dt: number)
		local now = os.clock()
		local clampedDt = math.min(dt, 0.1)

		local forwardVec = (CFrame.Angles(0, currentYaw, 0)).LookVector
		local eyePos = currentPosition + Vector3.new(0, 2.5, 0)
		local moveSpeed = 0

		if now >= graceUntil and now >= pausedUntil and queryPlayerFn then
			-- Detect best visible or heard player
			local seenPlayer: Player? = nil
			local seenDist = math.huge
			local seenPos: Vector3? = nil

			for _, plr in ipairs(Players:GetPlayers()) do
				local status = queryPlayerFn(plr)
				local char = plr.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
				if status.Vulnerable and hrp and hrp:IsA("BasePart") then
					local pPos = hrp.Position
					local canTarget = (not status.Hiding) or (spottedInLocker[plr] == true)
					if canTarget then
						local toPlayer = pPos - eyePos
						local dist = toPlayer.Magnitude
						local visRange = GameConfig.Stalker.BaseVisionRange
							+ (if status.FlashlightOn then GameConfig.Stalker.FlashlightVisionBonus else 0)
						if status.Crouching then
							visRange = visRange * GameConfig.Stalker.CrouchVisionMultiplier
						end

						if dist <= visRange and dist > 0.01 then
							local dirUnit = toPlayer.Unit
							local inCone = forwardVec:Dot(dirUnit) >= GameConfig.Stalker.FOVCosine
							local nearSense = dist <= GameConfig.Stalker.NearSenseRadius
							if (inCone or nearSense) and hasLineOfSight(eyePos, pPos + Vector3.new(0, 1.2, 0), char) then
								if dist < seenDist then
									seenDist = dist
									seenPlayer = plr
									seenPos = pPos
								end
							end
						end

						-- Sprinting sound alert
						if status.Sprinting and dist <= GameConfig.Stalker.SprintNoiseRadius and not status.Hiding then
							StalkerAI.AlertToPosition(pPos, 0.75)
						end
					end
				end
			end

			if seenPlayer and seenPos then
				activeTargetPlayer = seenPlayer
				searchOrigin = seenPos
				if seenDist > 38 and currentState == States.PATROL then
					currentState = States.STALK
					stateTimer = 2.0
				else
					currentState = States.CHASE
				end
			elseif currentState == States.CHASE or currentState == States.STALK then
				if activeTargetPlayer then
					local st = queryPlayerFn(activeTargetPlayer)
					if st.Hiding and spottedInLocker[activeTargetPlayer] ~= true then
						activeTargetPlayer = nil
						currentState = States.SEARCH
						stateTimer = GameConfig.Stalker.LoseSightSearchTime
					end
				end
				if currentState == States.CHASE then
					currentState = States.SEARCH
					stateTimer = GameConfig.Stalker.LoseSightSearchTime
				elseif currentState == States.STALK then
					stateTimer -= clampedDt
					if stateTimer <= 0 then
						currentState = States.SEARCH
						stateTimer = GameConfig.Stalker.LoseSightSearchTime
					end
				end
			end

			-- Execute active state
			if currentState == States.CHASE and activeTargetPlayer then
				local char = activeTargetPlayer.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
				if hrp and hrp:IsA("BasePart") then
					local targetPos = hrp.Position
					moveSpeed = GameConfig.Stalker.Speeds.CHASE + generatorsOnline * GameConfig.Stalker.AggressionSpeedBonusPerGen
					moveAlongGoal(targetPos, moveSpeed, clampedDt)

					local flatDist = (Vector3.new(targetPos.X, 0, targetPos.Z) - Vector3.new(currentPosition.X, 0, currentPosition.Z)).Magnitude
					local heightDiff = math.abs(targetPos.Y - currentPosition.Y)
					if flatDist <= GameConfig.Stalker.KillDistance and heightDiff < 8.5 then
						local lastTime = lastCatchTime[activeTargetPlayer] or 0
						if (now - lastTime) > 4.0 and onCatchFn and headPart then
							lastCatchTime[activeTargetPlayer] = now
							pausedUntil = now + 3.2
							local caught = activeTargetPlayer
							activeTargetPlayer = nil
							currentState = States.PATROL
							onCatchFn(caught, headPart.CFrame)
						end
					end
				else
					currentState = States.SEARCH
					stateTimer = GameConfig.Stalker.LoseSightSearchTime
				end
			elseif currentState == States.STALK and activeTargetPlayer then
				local char = activeTargetPlayer.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
				if hrp and hrp:IsA("BasePart") then
					moveSpeed = GameConfig.Stalker.Speeds.STALK
					moveAlongGoal(hrp.Position, moveSpeed, clampedDt)
				end
			elseif currentState == States.INVESTIGATE and investigateTarget then
				moveSpeed = GameConfig.Stalker.Speeds.INVESTIGATE
				moveAlongGoal(investigateTarget, moveSpeed, clampedDt)
				local dist = (Vector3.new(investigateTarget.X, 0, investigateTarget.Z) - Vector3.new(currentPosition.X, 0, currentPosition.Z)).Magnitude
				stateTimer -= clampedDt
				if dist < 4.5 or stateTimer <= 0 then
					currentState = States.SEARCH
					searchOrigin = investigateTarget
					investigateTarget = nil
					stateTimer = 5.0
				end
			elseif currentState == States.SEARCH then
				stateTimer -= clampedDt
				if searchOrigin then
					moveSpeed = GameConfig.Stalker.Speeds.SEARCH
					local orbitAngle = now * 0.9
					local searchGoal = searchOrigin + Vector3.new(math.cos(orbitAngle) * 10, 0, math.sin(orbitAngle) * 10)
					moveAlongGoal(searchGoal, moveSpeed, clampedDt)
				end
				if stateTimer <= 0 then
					currentState = States.PATROL
					currentWaypointIdx = findNearestWaypoint(currentPosition)
					local neigh = WorldLayout.PatrolGraph.Neighbors[currentWaypointIdx]
					targetWaypointIdx = neigh[math.random(1, #neigh)]
				end
			else
				-- PATROL
				currentState = States.PATROL
				local wpPos = WorldLayout.PatrolGraph.Waypoints[targetWaypointIdx]
				moveSpeed = GameConfig.Stalker.Speeds.PATROL + generatorsOnline * 0.35
				moveAlongGoal(wpPos, moveSpeed, clampedDt)
				local dist = (Vector3.new(wpPos.X, 0, wpPos.Z) - Vector3.new(currentPosition.X, 0, currentPosition.Z)).Magnitude
				if dist < 3.5 then
					local prev = currentWaypointIdx
					currentWaypointIdx = targetWaypointIdx
					local neighbors = WorldLayout.PatrolGraph.Neighbors[currentWaypointIdx]
					if #neighbors > 1 then
						local filtered = {}
						for _, n in ipairs(neighbors) do
							if n ~= prev then
								table.insert(filtered, n)
							end
						end
						targetWaypointIdx = if #filtered > 0 then filtered[math.random(1, #filtered)] else neighbors[1]
					else
						targetWaypointIdx = neighbors[1]
					end
				end
			end
		end

		updateRigPose(now, moveSpeed)

		if raspSound then
			raspSound.PlaybackSpeed = if currentState == States.CHASE then 0.56 else 0.38
			raspSound.Volume = if currentState == States.CHASE then 0.68 else 0.42
		end

		-- Broadcast Stalker telemetry to players every 0.12s
		if telemetryRemote and (now - lastTelemetryTime) >= 0.12 then
			lastTelemetryTime = now
			for _, plr in ipairs(Players:GetPlayers()) do
				local char = plr.Character
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
				if hrp and hrp:IsA("BasePart") then
					local d = (hrp.Position - currentPosition).Magnitude
					local stress = math.clamp(1.0 - (d / GameConfig.Stalker.MaxTelemetryRange), 0, 1)
					if currentState == States.CHASE and activeTargetPlayer == plr then
						stress = math.max(stress, 0.72)
					end
					telemetryRemote:FireClient(plr, {
						Distance = d,
						State = currentState,
						StalkerPosition = currentPosition,
						Stress = stress,
					})
				end
			end
		end
	end)
end

return StalkerAI
