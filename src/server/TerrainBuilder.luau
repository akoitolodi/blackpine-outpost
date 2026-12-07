--!strict
-- TerrainBuilder.luau
-- Sculpts the surrounding Pacific Northwest forested ravine, rocky bluffs, and flooded drainage creek
-- while keeping the playable compound [-114, 114] and West extraction pocket cleanly below Y = -0.6.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local WorldLayout = require(Modules:WaitForChild("WorldLayout"))

local TerrainBuilder = {}

local function noise2D(x: number, z: number): number
	local n1 = math.sin(x * 0.037 + z * 0.023) * math.cos(z * 0.041 - x * 0.019)
	local n2 = 0.5 * math.sin(x * 0.079 - z * 0.067 + 1.3)
	local n3 = 0.25 * math.cos(x * 0.13 + z * 0.11 - 0.7)
	return (n1 + n2 + n3) / 1.75
end

local function isInFlatCompound(x: number, z: number): boolean
	local half = WorldLayout.Bounds.CompoundHalfSize
	if math.abs(x) <= half and math.abs(z) <= half then
		return true
	end
	if
		x >= WorldLayout.Bounds.WestPocketMinX
		and x <= WorldLayout.Bounds.WestPocketMaxX
		and math.abs(z) <= WorldLayout.Bounds.WestPocketHalfZ
	then
		return true
	end
	return false
end

function TerrainBuilder.Build()
	local terrain = Workspace.Terrain
	if terrain:GetAttribute("BlackpineSculpted") then
		return
	end

	-- Realistic dark Pacific Northwest terrain palette & wet water optics
	pcall(function()
		terrain.Decoration = true
		terrain.WaterColor = Color3.fromRGB(22, 34, 38)
		terrain.WaterReflectance = 0.85
		terrain.WaterTransparency = 0.35
		terrain.WaterWaveSize = 0.16
		terrain.WaterWaveSpeed = 14
		terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(36, 52, 34))
		terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(32, 46, 28))
		terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(46, 38, 30))
		terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(48, 42, 35))
		terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(62, 65, 68))
		terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(46, 50, 56))
	end)

	-- Solid deep earth foundation strictly below compound floor level (top at Y = -1.2)
	terrain:FillBlock(CFrame.new(0, -11, 0), Vector3.new(440, 19.6, 440), Enum.Material.Mud)

	-- Sculpt surrounding ravine ridges and dense forest slopes outside the flat compound
	for x = -208, 208, 12 do
		for z = -208, 208, 12 do
			if not isInFlatCompound(x, z) then
				-- Keep East drainage creek corridor carved out
				local isCreek = (x >= 108 and x <= 128 and math.abs(z) <= 136)
				if not isCreek then
					local edgeDistX = math.max(0, math.abs(x) - 114)
					local edgeDistZ = math.max(0, math.abs(z) - 114)
					if x < -104 and math.abs(z) <= 26 then
						edgeDistX = math.max(0, -142 - x)
					end
					local distOut = math.sqrt(edgeDistX * edgeDistX + edgeDistZ * edgeDistZ)
					if distOut > 2 then
						local n = noise2D(x, z)
						local ridgeHeight = math.clamp(distOut * 0.42 + n * 10.0 + 4.0, 2.0, 44.0)
						local radius = 10.5
						local mat = Enum.Material.LeafyGrass
						if ridgeHeight > 26 then
							mat = Enum.Material.Slate
						elseif ridgeHeight > 18 then
							mat = Enum.Material.Rock
						elseif n < -0.15 then
							mat = Enum.Material.Ground
						end
						terrain:FillBall(Vector3.new(x, ridgeHeight * 0.48, z), radius, mat)
						if ridgeHeight > 10 then
							terrain:FillCylinder(
								CFrame.new(x, ridgeHeight * 0.45 - 2, z),
								ridgeHeight,
								8.5,
								mat
							)
						end
					end
				end
			end
		end
	end

	-- Flooded drainage creek along the East outer ravine (X in [108, 126])
	terrain:FillBlock(CFrame.new(117, -4.5, 0), Vector3.new(18, 7.0, 250), Enum.Material.Air)
	terrain:FillBlock(CFrame.new(117, -7.5, 0), Vector3.new(20, 2.5, 252), Enum.Material.Mud)
	terrain:FillBlock(CFrame.new(117, -3.2, 0), Vector3.new(18, 4.4, 248), Enum.Material.Water)
	-- Rocky creek banks on East side
	for z = -124, 124, 14 do
		local jitter = noise2D(128, z) * 4
		terrain:FillBall(Vector3.new(129 + jitter, 2.5, z), 7.5, Enum.Material.Rock)
	end

	-- Ensure compound interior and West extraction pocket stay cleanly clear above Y = -0.8
	terrain:FillBlock(CFrame.new(0, 14, 0), Vector3.new(224, 29.6, 224), Enum.Material.Air)
	terrain:FillBlock(CFrame.new(-123, 14, 0), Vector3.new(38, 29.6, 44), Enum.Material.Air)

	terrain:SetAttribute("BlackpineSculpted", true)
end

return TerrainBuilder
