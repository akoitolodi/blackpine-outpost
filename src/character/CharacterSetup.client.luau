--!strict
-- CharacterSetup.client.luau
-- Placed in StarterCharacterScripts: hides head/accessories in first person and silences default footsteps.

local RunService = game:GetService("RunService")

local character = script.Parent :: Model
local rootPart = character:WaitForChild("HumanoidRootPart", 5)

-- Silence Roblox's default Running sound so material-aware footsteps handle audio
task.spawn(function()
	if rootPart then
		local running = rootPart:WaitForChild("Running", 4)
		if running and running:IsA("Sound") then
			running.Volume = 0
			running:Stop()
		end
	end
end)

local function hideHeadPart(inst: Instance)
	if inst:IsA("BasePart") and (inst.Name == "Head" or inst:FindFirstAncestorOfClass("Accessory")) then
		inst.LocalTransparencyModifier = 1
	elseif inst:IsA("Decal") and inst.Parent and inst.Parent.Name == "Head" then
		inst.Transparency = 1
	end
end

local conn: RBXScriptConnection
conn = RunService.RenderStepped:Connect(function()
	if not character.Parent then
		conn:Disconnect()
		return
	end
	for _, desc in ipairs(character:GetDescendants()) do
		hideHeadPart(desc)
	end
end)
