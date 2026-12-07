--!strict
-- HorrorHUD.client.luau
-- Builds the complete atmospheric UI programmatically in PlayerGui:
-- Title screen, minimalist gameplay HUD + compass, Radio subtitles, Locker vent overlay,
-- Clue Dossier modal, Controls overlay, SIGNAL LOST death screen, and EXTRACTION COMPLETE victory screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local ClientAction = Remotes:WaitForChild("ClientAction") :: RemoteEvent
local GameState = Remotes:WaitForChild("GameState") :: RemoteEvent
local PlayerUpdate = Remotes:WaitForChild("PlayerUpdate") :: RemoteEvent
local Notification = Remotes:WaitForChild("Notification") :: RemoteEvent
local RadioMessage = Remotes:WaitForChild("RadioMessage") :: RemoteEvent
local ClueOpened = Remotes:WaitForChild("ClueOpened") :: RemoteEvent

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end)

player:SetAttribute("RoundState", "Title")
player:SetAttribute("ClueOpen", false)

local isTouch = UserInputService.TouchEnabled
local mobileControl = player:FindFirstChild("ClientMobileControl") :: BindableEvent?
if not mobileControl then
	mobileControl = Instance.new("BindableEvent")
	mobileControl.Name = "ClientMobileControl"
	mobileControl.Parent = player
end

local gui = Instance.new("ScreenGui")
gui.Name = "BlackpineHUD"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 10
gui.ResetOnSpawn = false
gui.Parent = playerGui

local function addCorner(inst: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
end

local function addStroke(inst: GuiObject, color: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.Parent = inst
	return s
end

local function makeModalBackdrop(parent: GuiObject): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = "ModalUnlock"
	btn.Size = UDim2.fromScale(1, 1)
	btn.BackgroundTransparency = 1
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.Modal = true
	btn.ZIndex = 1
	btn.Parent = parent
	return btn
end

-- ==========================================
-- 1. GAMEPLAY HUD CONTAINER
-- ==========================================
local hudFrame = Instance.new("Frame")
hudFrame.Name = "GameplayHUD"
hudFrame.Size = UDim2.fromScale(1, 1)
hudFrame.BackgroundTransparency = 1
hudFrame.Visible = false
hudFrame.Parent = gui

-- Subtle center reticle
local reticle = Instance.new("Frame")
reticle.Size = UDim2.fromOffset(4, 4)
reticle.Position = UDim2.fromScale(0.5, 0.5)
reticle.AnchorPoint = Vector2.new(0.5, 0.5)
reticle.BackgroundColor3 = Color3.fromRGB(235, 235, 225)
reticle.BackgroundTransparency = 0.45
reticle.BorderSizePixel = 0
reticle.Parent = hudFrame
addCorner(reticle, 4)

-- Top-Left Objective Panel
local objCard = Instance.new("Frame")
objCard.Size = if isTouch then UDim2.fromOffset(248, 102) else UDim2.fromOffset(330, 128)
objCard.Position = if isTouch then UDim2.fromOffset(14, 16) else UDim2.fromOffset(22, 22)
objCard.BackgroundColor3 = Color3.fromRGB(12, 14, 18)
objCard.BackgroundTransparency = 0.28
objCard.BorderSizePixel = 0
objCard.Parent = hudFrame
addCorner(objCard, 6)
addStroke(objCard, Color3.fromRGB(68, 76, 84), 1, 0.35)

local objHeader = Instance.new("TextLabel")
objHeader.Size = UDim2.new(1, -24, 0, 22)
objHeader.Position = UDim2.fromOffset(12, 8)
objHeader.BackgroundTransparency = 1
objHeader.Font = Enum.Font.RobotoMono
objHeader.TextSize = if isTouch then 11 else 13
objHeader.TextXAlignment = Enum.TextXAlignment.Left
objHeader.TextColor3 = Color3.fromRGB(220, 155, 85)
objHeader.Text = "CURRENT OBJECTIVE"
objHeader.Parent = objCard

local objText = Instance.new("TextLabel")
objText.Size = UDim2.new(1, -24, 0, 40)
objText.Position = UDim2.fromOffset(12, 28)
objText.BackgroundTransparency = 1
objText.Font = Enum.Font.GothamMedium
objText.TextSize = if isTouch then 13 else 15
objText.TextWrapped = true
objText.TextXAlignment = Enum.TextXAlignment.Left
objText.TextYAlignment = Enum.TextYAlignment.Top
objText.TextColor3 = Color3.fromRGB(236, 238, 240)
objText.Text = "Search outbuildings for Fuses & power 4 Generators."
objText.Parent = objCard

local statsLine = Instance.new("TextLabel")
statsLine.Size = UDim2.new(1, -24, 0, 22)
statsLine.Position = UDim2.fromOffset(12, 74)
statsLine.BackgroundTransparency = 1
statsLine.Font = Enum.Font.RobotoMono
statsLine.TextSize = if isTouch then 11 else 13
statsLine.TextXAlignment = Enum.TextXAlignment.Left
statsLine.TextColor3 = Color3.fromRGB(170, 182, 192)
statsLine.Text = "GENS: 0/4  |  FUSES: 0  |  NOTES: 0/5"
statsLine.Parent = objCard

local hintLine = Instance.new("TextLabel")
hintLine.Size = UDim2.new(1, -24, 0, 18)
hintLine.Position = UDim2.fromOffset(12, 100)
hintLine.BackgroundTransparency = 1
hintLine.Font = Enum.Font.RobotoMono
hintLine.TextSize = 11
hintLine.TextXAlignment = Enum.TextXAlignment.Left
hintLine.TextColor3 = Color3.fromRGB(125, 136, 146)
hintLine.Text = "[F] Light  [Shift] Sprint  [C] Crouch  [H] Controls"
hintLine.Visible = not isTouch
hintLine.Parent = objCard

-- Extraction Countdown Banner (top center)
local extBanner = Instance.new("Frame")
extBanner.Size = UDim2.fromOffset(380, 56)
extBanner.Position = UDim2.new(0.5, 0, 0, 68)
extBanner.AnchorPoint = Vector2.new(0.5, 0)
extBanner.BackgroundColor3 = Color3.fromRGB(48, 16, 16)
extBanner.BackgroundTransparency = 0.2
extBanner.Visible = false
extBanner.Parent = hudFrame
addCorner(extBanner, 6)
addStroke(extBanner, Color3.fromRGB(245, 95, 75), 1.5, 0.15)

local extBannerText = Instance.new("TextLabel")
extBannerText.Size = UDim2.fromScale(1, 1)
extBannerText.BackgroundTransparency = 1
extBannerText.Font = Enum.Font.RobotoMono
extBannerText.TextSize = 18
extBannerText.TextColor3 = Color3.fromRGB(255, 220, 180)
extBannerText.Text = "WEST GATE LIFTING // 45s"
extBannerText.Parent = extBanner

-- Top-Right Compass Strip
local compassBox = Instance.new("Frame")
compassBox.Size = UDim2.fromOffset(260, 38)
compassBox.Position = UDim2.new(1, -22, 0, 22)
compassBox.AnchorPoint = Vector2.new(1, 0)
compassBox.BackgroundColor3 = Color3.fromRGB(12, 14, 18)
compassBox.BackgroundTransparency = 0.28
compassBox.ClipsDescendants = true
compassBox.Parent = hudFrame
addCorner(compassBox, 6)
addStroke(compassBox, Color3.fromRGB(68, 76, 84), 1, 0.35)

local compassText = Instance.new("TextLabel")
compassText.Size = UDim2.fromOffset(600, 38)
compassText.Position = UDim2.fromOffset(0, 0)
compassText.BackgroundTransparency = 1
compassText.Font = Enum.Font.RobotoMono
compassText.TextSize = 15
compassText.TextColor3 = Color3.fromRGB(215, 222, 228)
compassText.Text = ""
compassText.Parent = compassBox

local compassNeedle = Instance.new("Frame")
compassNeedle.Size = UDim2.fromOffset(2, 12)
compassNeedle.Position = UDim2.new(0.5, -1, 0, 0)
compassNeedle.BackgroundColor3 = Color3.fromRGB(240, 130, 65)
compassNeedle.BorderSizePixel = 0
compassNeedle.Parent = compassBox

-- Bottom-Left Status Bars (Stamina, Battery, Stealth)
local statusCard = Instance.new("Frame")
statusCard.Size = if isTouch then UDim2.fromOffset(220, 92) else UDim2.fromOffset(270, 96)
statusCard.Position = if isTouch then UDim2.fromOffset(14, 126) else UDim2.new(0, 22, 1, -22)
statusCard.AnchorPoint = if isTouch then Vector2.new(0, 0) else Vector2.new(0, 1)
statusCard.BackgroundColor3 = Color3.fromRGB(12, 14, 18)
statusCard.BackgroundTransparency = 0.32
statusCard.Parent = hudFrame
addCorner(statusCard, 6)
addStroke(statusCard, Color3.fromRGB(68, 76, 84), 1, 0.4)

local stealthBadge = Instance.new("TextLabel")
stealthBadge.Size = UDim2.new(1, -20, 0, 20)
stealthBadge.Position = UDim2.fromOffset(10, 8)
stealthBadge.BackgroundTransparency = 1
stealthBadge.Font = Enum.Font.RobotoMono
stealthBadge.TextSize = if isTouch then 11 else 13
stealthBadge.TextXAlignment = Enum.TextXAlignment.Left
stealthBadge.TextColor3 = Color3.fromRGB(190, 200, 210)
stealthBadge.Text = "POSTURE: STANDING"
stealthBadge.Parent = statusCard

local battLabel = Instance.new("TextLabel")
battLabel.Size = UDim2.new(1, -20, 0, 16)
battLabel.Position = UDim2.fromOffset(10, 32)
battLabel.BackgroundTransparency = 1
battLabel.Font = Enum.Font.RobotoMono
battLabel.TextSize = if isTouch then 11 else 12
battLabel.TextXAlignment = Enum.TextXAlignment.Left
battLabel.TextColor3 = Color3.fromRGB(235, 208, 135)
battLabel.Text = "FLASHLIGHT: 100%"
battLabel.Parent = statusCard

local battBg = Instance.new("Frame")
battBg.Size = UDim2.new(1, -20, 0, 8)
battBg.Position = UDim2.fromOffset(10, 50)
battBg.BackgroundColor3 = Color3.fromRGB(32, 36, 42)
battBg.BorderSizePixel = 0
battBg.Parent = statusCard
addCorner(battBg, 4)

local battFill = Instance.new("Frame")
battFill.Size = UDim2.fromScale(1, 1)
battFill.BackgroundColor3 = Color3.fromRGB(240, 200, 95)
battFill.BorderSizePixel = 0
battFill.Parent = battBg
addCorner(battFill, 4)

local stamLabel = Instance.new("TextLabel")
stamLabel.Size = UDim2.new(1, -20, 0, 14)
stamLabel.Position = UDim2.fromOffset(10, 64)
stamLabel.BackgroundTransparency = 1
stamLabel.Font = Enum.Font.RobotoMono
stamLabel.TextSize = 11
stamLabel.TextXAlignment = Enum.TextXAlignment.Left
stamLabel.TextColor3 = Color3.fromRGB(140, 195, 235)
stamLabel.Text = "STAMINA"
stamLabel.Parent = statusCard

local stamBg = Instance.new("Frame")
stamBg.Size = UDim2.new(1, -20, 0, 6)
stamBg.Position = UDim2.fromOffset(10, 80)
stamBg.BackgroundColor3 = Color3.fromRGB(32, 36, 42)
stamBg.BorderSizePixel = 0
stamBg.Parent = statusCard
addCorner(stamBg, 3)

local stamFill = Instance.new("Frame")
stamFill.Size = UDim2.fromScale(1, 1)
stamFill.BackgroundColor3 = Color3.fromRGB(115, 195, 240)
stamFill.BorderSizePixel = 0
stamFill.Parent = stamBg
addCorner(stamFill, 3)

-- Mobile Touch Action Buttons (Bottom-Right above Jump button)
local mobileControls = Instance.new("Frame")
mobileControls.Name = "MobileControls"
mobileControls.Size = UDim2.fromOffset(92, 146)
mobileControls.Position = UDim2.new(1, -18, 1, -130)
mobileControls.AnchorPoint = Vector2.new(1, 1)
mobileControls.BackgroundTransparency = 1
mobileControls.Visible = isTouch
mobileControls.Parent = hudFrame

local function makeTouchButton(name: string, text: string, yOffset: number): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = UDim2.fromOffset(86, 42)
	btn.Position = UDim2.fromOffset(3, yOffset)
	btn.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
	btn.BackgroundTransparency = 0.22
	btn.Font = Enum.Font.RobotoMono
	btn.TextSize = 12
	btn.TextColor3 = Color3.fromRGB(235, 238, 242)
	btn.Text = text
	btn.Parent = mobileControls
	addCorner(btn, 8)
	addStroke(btn, Color3.fromRGB(95, 108, 122), 1.2, 0.25)
	return btn
end

local mobileLightBtn = makeTouchButton("LightBtn", "LIGHT ON", 0)
local mobileSprintBtn = makeTouchButton("SprintBtn", "SPRINT", 50)
local mobileCrouchBtn = makeTouchButton("CrouchBtn", "CROUCH", 100)

mobileLightBtn.MouseButton1Click:Connect(function()
	(mobileControl :: BindableEvent):Fire({ Action = "ToggleFlashlight" })
end)
mobileSprintBtn.MouseButton1Click:Connect(function()
	(mobileControl :: BindableEvent):Fire({ Action = "ToggleSprint" })
end)
mobileCrouchBtn.MouseButton1Click:Connect(function()
	(mobileControl :: BindableEvent):Fire({ Action = "ToggleCrouch" })
end)

-- Radio Subtitle Box (Bottom Center)
local radioBox = Instance.new("Frame")
radioBox.Size = if isTouch then UDim2.fromOffset(340, 78) else UDim2.fromOffset(580, 86)
radioBox.Position = UDim2.new(0.5, 0, 1, -28)
radioBox.AnchorPoint = Vector2.new(0.5, 1)
radioBox.BackgroundColor3 = Color3.fromRGB(10, 14, 18)
radioBox.BackgroundTransparency = 0.22
radioBox.Visible = false
radioBox.Parent = hudFrame
addCorner(radioBox, 6)
addStroke(radioBox, Color3.fromRGB(95, 140, 120), 1.2, 0.3)

local radioSpeaker = Instance.new("TextLabel")
radioSpeaker.Size = UDim2.new(1, -24, 0, 20)
radioSpeaker.Position = UDim2.fromOffset(12, 8)
radioSpeaker.BackgroundTransparency = 1
radioSpeaker.Font = Enum.Font.RobotoMono
radioSpeaker.TextSize = 12
radioSpeaker.TextXAlignment = Enum.TextXAlignment.Left
radioSpeaker.TextColor3 = Color3.fromRGB(115, 230, 165)
radioSpeaker.Text = "RESCUE DISPATCH"
radioSpeaker.Parent = radioBox

local radioText = Instance.new("TextLabel")
radioText.Size = UDim2.new(1, -24, 0, 50)
radioText.Position = UDim2.fromOffset(12, 28)
radioText.BackgroundTransparency = 1
radioText.Font = Enum.Font.Gotham
radioText.TextSize = if isTouch then 13 else 15
radioText.TextWrapped = true
radioText.TextXAlignment = Enum.TextXAlignment.Left
radioText.TextYAlignment = Enum.TextYAlignment.Top
radioText.TextColor3 = Color3.fromRGB(235, 240, 242)
radioText.Text = ""
radioText.Parent = radioBox

-- Notification Toast
local toastLabel = Instance.new("TextLabel")
toastLabel.Size = if isTouch then UDim2.fromOffset(330, 32) else UDim2.fromOffset(460, 34)
toastLabel.Position = UDim2.new(0.5, 0, 0.78, 0)
toastLabel.AnchorPoint = Vector2.new(0.5, 0.5)
toastLabel.BackgroundColor3 = Color3.fromRGB(12, 14, 18)
toastLabel.BackgroundTransparency = 0.25
toastLabel.Font = Enum.Font.RobotoMono
toastLabel.TextSize = if isTouch then 12 else 14
toastLabel.TextColor3 = Color3.fromRGB(240, 225, 180)
toastLabel.Visible = false
toastLabel.Parent = hudFrame
addCorner(toastLabel, 5)

-- Locker Vent Overlay
local lockerOverlay = Instance.new("Frame")
lockerOverlay.Name = "LockerOverlay"
lockerOverlay.Size = UDim2.fromScale(1, 1)
lockerOverlay.BackgroundTransparency = 1
lockerOverlay.Visible = false
lockerOverlay.Parent = hudFrame

local function makeVentSide(xPos: number, anchorX: number)
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(0.30, 1)
	bar.Position = UDim2.fromScale(xPos, 0)
	bar.AnchorPoint = Vector2.new(anchorX, 0)
	bar.BackgroundColor3 = Color3.fromRGB(8, 10, 12)
	bar.BackgroundTransparency = 0.12
	bar.BorderSizePixel = 0
	bar.Parent = lockerOverlay
end
makeVentSide(0, 0)
makeVentSide(1, 1)

local lockerExitBtn = Instance.new("TextButton")
lockerExitBtn.Name = "LockerExitBtn"
lockerExitBtn.Size = if isTouch then UDim2.fromOffset(250, 44) else UDim2.fromOffset(380, 38)
lockerExitBtn.Position = UDim2.new(0.5, 0, 0.84, 0)
lockerExitBtn.AnchorPoint = Vector2.new(0.5, 0.5)
lockerExitBtn.BackgroundColor3 = Color3.fromRGB(22, 26, 32)
lockerExitBtn.BackgroundTransparency = 0.18
lockerExitBtn.Font = Enum.Font.RobotoMono
lockerExitBtn.TextSize = if isTouch then 14 else 14
lockerExitBtn.TextColor3 = Color3.fromRGB(242, 225, 175)
lockerExitBtn.Text = if isTouch then "TAP TO EXIT LOCKER  (DRAG TO PEEK)" else "HIDING IN LOCKER — MOVE MOUSE TO PEEK | [E] EXIT"
lockerExitBtn.Modal = false
lockerExitBtn.Parent = lockerOverlay
addCorner(lockerExitBtn, 6)
addStroke(lockerExitBtn, Color3.fromRGB(185, 155, 95), 1.2, 0.25)

lockerExitBtn.MouseButton1Click:Connect(function()
	(mobileControl :: BindableEvent):Fire({ Action = "ExitLocker" })
end)

-- ==========================================
-- 2. TITLE SCREEN OVERLAY
-- ==========================================
local titleFrame = Instance.new("Frame")
titleFrame.Name = "TitleScreen"
titleFrame.Size = UDim2.fromScale(1, 1)
titleFrame.BackgroundColor3 = Color3.fromRGB(6, 8, 12)
titleFrame.BackgroundTransparency = 0.38
titleFrame.Visible = true
titleFrame.Parent = gui
makeModalBackdrop(titleFrame)

local titleCard = Instance.new("Frame")
titleCard.Size = UDim2.fromOffset(560, 380)
titleCard.Position = UDim2.fromScale(0.5, 0.5)
titleCard.AnchorPoint = Vector2.new(0.5, 0.5)
titleCard.BackgroundColor3 = Color3.fromRGB(12, 15, 20)
titleCard.BackgroundTransparency = 0.12
titleCard.ZIndex = 2
titleCard.Parent = titleFrame
addCorner(titleCard, 8)
addStroke(titleCard, Color3.fromRGB(145, 58, 48), 1.5, 0.2)

local tSub = Instance.new("TextLabel")
tSub.Size = UDim2.new(1, -48, 0, 22)
tSub.Position = UDim2.fromOffset(24, 28)
tSub.BackgroundTransparency = 1
tSub.Font = Enum.Font.RobotoMono
tSub.TextSize = 13
tSub.TextColor3 = Color3.fromRGB(210, 115, 85)
tSub.Text = GameConfig.Subtitle
tSub.ZIndex = 3
tSub.Parent = titleCard

local tMain = Instance.new("TextLabel")
tMain.Size = UDim2.new(1, -48, 0, 52)
tMain.Position = UDim2.fromOffset(24, 52)
tMain.BackgroundTransparency = 1
tMain.Font = Enum.Font.GothamBlack
tMain.TextSize = 38
tMain.TextColor3 = Color3.fromRGB(242, 240, 232)
tMain.Text = GameConfig.GameTitle
tMain.ZIndex = 3
tMain.Parent = titleCard

local tDesc = Instance.new("TextLabel")
tDesc.Size = UDim2.new(1, -48, 0, 150)
tDesc.Position = UDim2.fromOffset(24, 116)
tDesc.BackgroundTransparency = 1
tDesc.Font = Enum.Font.Gotham
tDesc.TextSize = 15
tDesc.TextWrapped = true
tDesc.TextYAlignment = Enum.TextYAlignment.Top
tDesc.TextColor3 = Color3.fromRGB(190, 198, 206)
tDesc.Text = "A storm has severed Sector 09 from the power grid.\n\n• Collect 4 Main Fuses & restore all 4 Generators.\n• Activate the West Blast Gate Console & survive the 45s lift.\n• Crouch [C], kill your Flashlight [F], and hide in Steel Lockers [E] when The Hollow Warden stalks nearby."
tDesc.ZIndex = 3
tDesc.Parent = titleCard

local enterBtn = Instance.new("TextButton")
enterBtn.Size = UDim2.fromOffset(260, 48)
enterBtn.Position = UDim2.new(0.5, 0, 1, -44)
enterBtn.AnchorPoint = Vector2.new(0.5, 1)
enterBtn.BackgroundColor3 = Color3.fromRGB(155, 42, 36)
enterBtn.Font = Enum.Font.RobotoMono
enterBtn.TextSize = 17
enterBtn.TextColor3 = Color3.fromRGB(248, 244, 238)
enterBtn.Text = "ENTER OUTPOST"
enterBtn.Modal = true
enterBtn.ZIndex = 4
enterBtn.Parent = titleCard
addCorner(enterBtn, 6)

enterBtn.MouseButton1Click:Connect(function()
	ClientAction:FireServer({ Type = "StartGame" })
end)

-- ==========================================
-- 3. CLUE DOSSIER MODAL
-- ==========================================
local clueModal = Instance.new("Frame")
clueModal.Name = "ClueDossier"
clueModal.Size = UDim2.fromScale(1, 1)
clueModal.BackgroundColor3 = Color3.fromRGB(4, 6, 8)
clueModal.BackgroundTransparency = 0.35
clueModal.Visible = false
clueModal.Parent = gui
makeModalBackdrop(clueModal)

local clueCard = Instance.new("Frame")
clueCard.Size = UDim2.fromOffset(540, 390)
clueCard.Position = UDim2.fromScale(0.5, 0.5)
clueCard.AnchorPoint = Vector2.new(0.5, 0.5)
clueCard.BackgroundColor3 = Color3.fromRGB(24, 23, 20)
clueCard.ZIndex = 2
clueCard.Parent = clueModal
addCorner(clueCard, 6)
addStroke(clueCard, Color3.fromRGB(165, 148, 112), 1.5, 0.25)

local clueTitle = Instance.new("TextLabel")
clueTitle.Size = UDim2.new(1, -48, 0, 30)
clueTitle.Position = UDim2.fromOffset(24, 22)
clueTitle.BackgroundTransparency = 1
clueTitle.Font = Enum.Font.RobotoMono
clueTitle.TextSize = 18
clueTitle.TextXAlignment = Enum.TextXAlignment.Left
clueTitle.TextColor3 = Color3.fromRGB(238, 212, 152)
clueTitle.ZIndex = 3
clueTitle.Parent = clueCard

local clueMeta = Instance.new("TextLabel")
clueMeta.Size = UDim2.new(1, -48, 0, 20)
clueMeta.Position = UDim2.fromOffset(24, 54)
clueMeta.BackgroundTransparency = 1
clueMeta.Font = Enum.Font.RobotoMono
clueMeta.TextSize = 12
clueMeta.TextXAlignment = Enum.TextXAlignment.Left
clueMeta.TextColor3 = Color3.fromRGB(160, 156, 142)
clueMeta.ZIndex = 3
clueMeta.Parent = clueCard

local clueBody = Instance.new("TextLabel")
clueBody.Size = UDim2.new(1, -48, 0, 230)
clueBody.Position = UDim2.fromOffset(24, 86)
clueBody.BackgroundTransparency = 1
clueBody.Font = Enum.Font.Gotham
clueBody.TextSize = 15
clueBody.TextWrapped = true
clueBody.TextXAlignment = Enum.TextXAlignment.Left
clueBody.TextYAlignment = Enum.TextYAlignment.Top
clueBody.TextColor3 = Color3.fromRGB(224, 220, 210)
clueBody.ZIndex = 3
clueBody.Parent = clueCard

local clueCloseBtn = Instance.new("TextButton")
clueCloseBtn.Size = UDim2.fromOffset(200, 38)
clueCloseBtn.Position = UDim2.new(0.5, 0, 1, -34)
clueCloseBtn.AnchorPoint = Vector2.new(0.5, 1)
clueCloseBtn.BackgroundColor3 = Color3.fromRGB(58, 54, 46)
clueCloseBtn.Font = Enum.Font.RobotoMono
clueCloseBtn.TextSize = 14
clueCloseBtn.TextColor3 = Color3.fromRGB(240, 236, 226)
clueCloseBtn.Text = "CLOSE NOTE [E / ESC]"
clueCloseBtn.Modal = true
clueCloseBtn.ZIndex = 4
clueCloseBtn.Parent = clueCard
addCorner(clueCloseBtn, 5)

local function closeClueModal()
	clueModal.Visible = false
	player:SetAttribute("ClueOpen", false)
end

clueCloseBtn.MouseButton1Click:Connect(closeClueModal)

-- ==========================================
-- 4. CONTROLS OVERLAY (H / TAB)
-- ==========================================
local controlsModal = Instance.new("Frame")
controlsModal.Name = "ControlsModal"
controlsModal.Size = UDim2.fromScale(1, 1)
controlsModal.BackgroundColor3 = Color3.fromRGB(6, 8, 12)
controlsModal.BackgroundTransparency = 0.4
controlsModal.Visible = false
controlsModal.Parent = gui
makeModalBackdrop(controlsModal)

local ctrlCard = Instance.new("Frame")
ctrlCard.Size = UDim2.fromOffset(460, 340)
ctrlCard.Position = UDim2.fromScale(0.5, 0.5)
ctrlCard.AnchorPoint = Vector2.new(0.5, 0.5)
ctrlCard.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
ctrlCard.ZIndex = 2
ctrlCard.Parent = controlsModal
addCorner(ctrlCard, 6)
addStroke(ctrlCard, Color3.fromRGB(85, 95, 110), 1.5, 0.25)

local ctrlTitle = Instance.new("TextLabel")
ctrlTitle.Size = UDim2.new(1, -40, 0, 34)
ctrlTitle.Position = UDim2.fromOffset(20, 18)
ctrlTitle.BackgroundTransparency = 1
ctrlTitle.Font = Enum.Font.RobotoMono
ctrlTitle.TextSize = 20
ctrlTitle.TextColor3 = Color3.fromRGB(232, 236, 242)
ctrlTitle.Text = "FIELD CONTROLS"
ctrlTitle.ZIndex = 3
ctrlTitle.Parent = ctrlCard

local ctrlBody = Instance.new("TextLabel")
ctrlBody.Size = UDim2.new(1, -40, 0, 210)
ctrlBody.Position = UDim2.fromOffset(20, 60)
ctrlBody.BackgroundTransparency = 1
ctrlBody.Font = Enum.Font.RobotoMono
ctrlBody.TextSize = 14
ctrlBody.TextWrapped = true
ctrlBody.TextXAlignment = Enum.TextXAlignment.Left
ctrlBody.TextYAlignment = Enum.TextYAlignment.Top
ctrlBody.TextColor3 = Color3.fromRGB(190, 200, 210)
ctrlBody.Text = "W / A / S / D       Move\nLeft Shift          Sprint (uses Stamina)\nC / Left Ctrl       Toggle Crouch (Stealth)\nF / Left Click      Toggle Flashlight\nE                   Interact / Hide / Exit Locker\nH / Tab             Toggle Controls"
ctrlBody.ZIndex = 3
ctrlBody.Parent = ctrlCard

local ctrlClose = Instance.new("TextButton")
ctrlClose.Size = UDim2.fromOffset(180, 38)
ctrlClose.Position = UDim2.new(0.5, 0, 1, -30)
ctrlClose.AnchorPoint = Vector2.new(0.5, 1)
ctrlClose.BackgroundColor3 = Color3.fromRGB(48, 56, 68)
ctrlClose.Font = Enum.Font.RobotoMono
ctrlClose.TextSize = 14
ctrlClose.TextColor3 = Color3.fromRGB(240, 244, 248)
ctrlClose.Text = "RESUME [H]"
ctrlClose.Modal = true
ctrlClose.ZIndex = 4
ctrlClose.Parent = ctrlCard
addCorner(ctrlClose, 5)

ctrlClose.MouseButton1Click:Connect(function()
	controlsModal.Visible = false
end)

-- ==========================================
-- 5. DEATH SCREEN ("SIGNAL LOST")
-- ==========================================
local deathFrame = Instance.new("Frame")
deathFrame.Name = "DeathScreen"
deathFrame.Size = UDim2.fromScale(1, 1)
deathFrame.BackgroundColor3 = Color3.fromRGB(14, 4, 6)
deathFrame.BackgroundTransparency = 0.16
deathFrame.Visible = false
deathFrame.Parent = gui
makeModalBackdrop(deathFrame)

local deathCard = Instance.new("Frame")
deathCard.Size = UDim2.fromOffset(500, 290)
deathCard.Position = UDim2.fromScale(0.5, 0.5)
deathCard.AnchorPoint = Vector2.new(0.5, 0.5)
deathCard.BackgroundColor3 = Color3.fromRGB(18, 10, 12)
deathCard.ZIndex = 2
deathCard.Parent = deathFrame
addCorner(deathCard, 8)
addStroke(deathCard, Color3.fromRGB(195, 42, 42), 1.6, 0.2)

local dTitle = Instance.new("TextLabel")
dTitle.Size = UDim2.new(1, -40, 0, 48)
dTitle.Position = UDim2.fromOffset(20, 26)
dTitle.BackgroundTransparency = 1
dTitle.Font = Enum.Font.GothamBlack
dTitle.TextSize = 34
dTitle.TextColor3 = Color3.fromRGB(235, 62, 62)
dTitle.Text = "SIGNAL LOST"
dTitle.ZIndex = 3
dTitle.Parent = deathCard

local dSub = Instance.new("TextLabel")
dSub.Size = UDim2.new(1, -40, 0, 56)
dSub.Position = UDim2.fromOffset(20, 80)
dSub.BackgroundTransparency = 1
dSub.Font = Enum.Font.Gotham
dSub.TextSize = 15
dSub.TextWrapped = true
dSub.TextColor3 = Color3.fromRGB(205, 192, 192)
dSub.Text = "The Hollow Warden overwhelmed your position.\nRespawn at the Guardhouse to keep restored generators, or restart the mission."
dSub.ZIndex = 3
dSub.Parent = deathCard

local respawnBtn = Instance.new("TextButton")
respawnBtn.Size = UDim2.fromOffset(210, 44)
respawnBtn.Position = UDim2.new(0.27, 0, 1, -46)
respawnBtn.AnchorPoint = Vector2.new(0.5, 1)
respawnBtn.BackgroundColor3 = Color3.fromRGB(58, 110, 82)
respawnBtn.Font = Enum.Font.RobotoMono
respawnBtn.TextSize = 13
respawnBtn.TextColor3 = Color3.fromRGB(242, 248, 244)
respawnBtn.Text = "RESPAWN AT GUARDHOUSE"
respawnBtn.Modal = true
respawnBtn.ZIndex = 4
respawnBtn.Parent = deathCard
addCorner(respawnBtn, 6)

local retryBtn = Instance.new("TextButton")
retryBtn.Size = UDim2.fromOffset(200, 44)
retryBtn.Position = UDim2.new(0.73, 0, 1, -46)
retryBtn.AnchorPoint = Vector2.new(0.5, 1)
retryBtn.BackgroundColor3 = Color3.fromRGB(130, 40, 40)
retryBtn.Font = Enum.Font.RobotoMono
retryBtn.TextSize = 13
retryBtn.TextColor3 = Color3.fromRGB(248, 240, 240)
retryBtn.Text = "RESTART FULL MISSION"
retryBtn.Modal = true
retryBtn.ZIndex = 4
retryBtn.Parent = deathCard
addCorner(retryBtn, 6)

respawnBtn.MouseButton1Click:Connect(function()
	ClientAction:FireServer({ Type = "RespawnAtGuardhouse" })
end)

retryBtn.MouseButton1Click:Connect(function()
	ClientAction:FireServer({ Type = "RetryRound" })
end)

-- ==========================================
-- 6. VICTORY SCREEN ("EXTRACTION COMPLETE")
-- ==========================================
local winFrame = Instance.new("Frame")
winFrame.Name = "VictoryScreen"
winFrame.Size = UDim2.fromScale(1, 1)
winFrame.BackgroundColor3 = Color3.fromRGB(6, 14, 12)
winFrame.BackgroundTransparency = 0.18
winFrame.Visible = false
winFrame.Parent = gui
makeModalBackdrop(winFrame)

local winCard = Instance.new("Frame")
winCard.Size = UDim2.fromOffset(500, 320)
winCard.Position = UDim2.fromScale(0.5, 0.5)
winCard.AnchorPoint = Vector2.new(0.5, 0.5)
winCard.BackgroundColor3 = Color3.fromRGB(12, 20, 18)
winCard.ZIndex = 2
winCard.Parent = winFrame
addCorner(winCard, 8)
addStroke(winCard, Color3.fromRGB(75, 205, 130), 1.6, 0.2)

local wTitle = Instance.new("TextLabel")
wTitle.Size = UDim2.new(1, -40, 0, 48)
wTitle.Position = UDim2.fromOffset(20, 24)
wTitle.BackgroundTransparency = 1
wTitle.Font = Enum.Font.GothamBlack
wTitle.TextSize = 30
wTitle.TextColor3 = Color3.fromRGB(115, 245, 165)
wTitle.Text = "EXTRACTION COMPLETE"
wTitle.ZIndex = 3
wTitle.Parent = winCard

local wStats = Instance.new("TextLabel")
wStats.Size = UDim2.new(1, -40, 0, 136)
wStats.Position = UDim2.fromOffset(20, 82)
wStats.BackgroundTransparency = 1
wStats.Font = Enum.Font.RobotoMono
wStats.TextSize = 15
wStats.TextColor3 = Color3.fromRGB(215, 232, 222)
wStats.Text = ""
wStats.ZIndex = 3
wStats.Parent = winCard

local playAgainBtn = Instance.new("TextButton")
playAgainBtn.Size = UDim2.fromOffset(220, 44)
playAgainBtn.Position = UDim2.new(0.5, 0, 1, -40)
playAgainBtn.AnchorPoint = Vector2.new(0.5, 1)
playAgainBtn.BackgroundColor3 = Color3.fromRGB(52, 135, 88)
playAgainBtn.Font = Enum.Font.RobotoMono
playAgainBtn.TextSize = 15
playAgainBtn.TextColor3 = Color3.fromRGB(245, 250, 246)
playAgainBtn.Text = "PLAY AGAIN"
playAgainBtn.Modal = true
playAgainBtn.ZIndex = 4
playAgainBtn.Parent = winCard
addCorner(playAgainBtn, 6)

playAgainBtn.MouseButton1Click:Connect(function()
	ClientAction:FireServer({ Type = "RetryRound" })
end)

-- ==========================================
-- EVENT BINDINGS & LIVE HUD UPDATES
-- ==========================================
local radioToken = 0
local toastToken = 0

RadioMessage.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	radioToken += 1
	local myTok = radioToken
	radioSpeaker.Text = tostring(payload.Speaker or "RESCUE DISPATCH")
	radioText.Text = tostring(payload.Text or "")
	radioBox.Visible = true
	task.delay(tonumber(payload.Duration) or 5.5, function()
		if radioToken == myTok then
			radioBox.Visible = false
		end
	end)
end)

Notification.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	toastToken += 1
	local myTok = toastToken
	toastLabel.Text = "  " .. tostring(payload.Text or "") .. "  "
	if typeof(payload.Color) == "Color3" then
		toastLabel.TextColor3 = payload.Color
	end
	toastLabel.Visible = true
	task.delay(3.5, function()
		if toastToken == myTok then
			toastLabel.Visible = false
		end
	end)
end)

ClueOpened.OnClientEvent:Connect(function(clueData: any)
	if typeof(clueData) ~= "table" then
		return
	end
	clueTitle.Text = tostring(clueData.Title or "FIELD NOTE")
	clueMeta.Text = string.format(
		"%s  |  %s  |  %s",
		tostring(clueData.Location or ""),
		tostring(clueData.Author or ""),
		tostring(clueData.Timestamp or "")
	)
	clueBody.Text = tostring(clueData.Body or "")
	clueModal.Visible = true
	player:SetAttribute("ClueOpen", true)
end)

PlayerUpdate.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if typeof(payload.IsHiding) == "boolean" then
		lockerOverlay.Visible = payload.IsHiding
	end
end)

GameState.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local state = tostring(payload.State or "Title")
	player:SetAttribute("RoundState", state)

	titleFrame.Visible = (state == "Title")
	deathFrame.Visible = (state == "Failed")
	winFrame.Visible = (state == "Escaped")
	hudFrame.Visible = (state == "Playing" or state == "ExtractionCountdown" or state == "GateOpen")

	if state ~= "Playing" and state ~= "ExtractionCountdown" and state ~= "GateOpen" then
		closeClueModal()
		controlsModal.Visible = false
	end

	local gens = tonumber(payload.GeneratorsOnline) or 0
	local totalGens = tonumber(payload.TotalGenerators) or 4
	local fuses = tonumber(payload.FusesHeld) or 0
	local notes = tonumber(payload.CluesFound) or 0
	local totalNotes = tonumber(payload.TotalClues) or 5
	local extSec = tonumber(payload.ExtractionTimeLeft) or 0

	statsLine.Text = string.format("GENS: %d/%d  |  FUSES: %d  |  NOTES: %d/%d", gens, totalGens, fuses, notes, totalNotes)

	if state == "ExtractionCountdown" then
		objText.Text = "West Blast Gate is lifting! Hide or evade The Hollow Warden."
		extBanner.Visible = true
		extBannerText.Text = string.format("WEST GATE LIFTING // %ds", extSec)
		extBanner.BackgroundColor3 = Color3.fromRGB(48, 16, 16)
	elseif state == "GateOpen" then
		objText.Text = "WEST GATE OPEN! Sprint outside to the Armored Rescue Vehicle!"
		extBanner.Visible = true
		extBannerText.Text = "EXTRACTION READY // BOARD APC OUTSIDE WEST GATE"
		extBanner.BackgroundColor3 = Color3.fromRGB(16, 48, 28)
	elseif gens >= totalGens then
		objText.Text = "All 4 Generators online! Activate the Extraction Console by the West Tower."
		extBanner.Visible = false
	else
		objText.Text = string.format("Find Main Fuses & restore Generators (%d/%d online).", gens, totalGens)
		extBanner.Visible = false
	end

	if state == "Escaped" then
		local secs = math.floor(tonumber(payload.ElapsedTime) or 0)
		local mins = math.floor(secs / 60)
		local rem = secs % 60
		wStats.Text = string.format(
			"TIME SURVIVED:   %02d:%02d\nFIELD NOTES:     %d / %d\nLOCKER HIDES:    %d\nCLOSE CALLS:     %d",
			mins,
			rem,
			notes,
			totalNotes,
			tonumber(payload.TimesHidden) or 0,
			tonumber(payload.CloseCalls) or 0
		)
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, _gp: boolean)
	if clueModal.Visible and (input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.Escape) then
		closeClueModal()
		return
	end
	local rState = player:GetAttribute("RoundState")
	if rState == "Playing" or rState == "ExtractionCountdown" or rState == "GateOpen" then
		if input.KeyCode == Enum.KeyCode.H or input.KeyCode == Enum.KeyCode.Tab then
			controlsModal.Visible = not controlsModal.Visible
		elseif controlsModal.Visible and input.KeyCode == Enum.KeyCode.Escape then
			controlsModal.Visible = false
		end
	end
end)

-- Live Compass, Stamina, Battery, and Stealth Badge update
local CARDINALS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
local function formatCompassHeading(deg: number): string
	local nearestIdx = math.floor(((deg + 22.5) % 360) / 45) + 1
	local cName = CARDINALS[nearestIdx] or "N"
	local leftIdx = ((nearestIdx - 2) % 8) + 1
	local rightIdx = (nearestIdx % 8) + 1
	return string.format("%s    ·    %s (%03d°)    ·    %s", CARDINALS[leftIdx], cName, math.floor(deg), CARDINALS[rightIdx])
end

RunService.RenderStepped:Connect(function()
	if not hudFrame.Visible then
		return
	end

	-- Compass heading
	local cam = Workspace.CurrentCamera
	if cam then
		local look = cam.CFrame.LookVector
		-- -Z is North (0 deg), +X is East (90 deg)
		local angle = (math.deg(math.atan2(look.X, -look.Z)) + 360) % 360
		compassText.Text = formatCompassHeading(angle)
		compassText.Position = UDim2.fromOffset(130 - 300, 0)
	end

	-- Battery
	local batt = (player:GetAttribute("Battery") :: number?) or 100
	local flOn = player:GetAttribute("FlashlightOn") == true
	battFill.Size = UDim2.fromScale(math.clamp(batt / 100, 0, 1), 1)
	if batt <= 0 then
		battLabel.Text = "FLASHLIGHT: EMERGENCY DIM (0%)"
		battFill.BackgroundColor3 = Color3.fromRGB(220, 75, 65)
	elseif batt < GameConfig.Flashlight.LowBatteryThreshold then
		battLabel.Text = string.format("FLASHLIGHT: %d%% [LOW]", math.ceil(batt))
		battFill.BackgroundColor3 = Color3.fromRGB(235, 130, 65)
	else
		battLabel.Text = string.format("FLASHLIGHT: %d%% %s", math.ceil(batt), if flOn then "[ON]" else "[OFF]")
		battFill.BackgroundColor3 = Color3.fromRGB(240, 200, 95)
	end

	-- Stamina
	local stam = (player:GetAttribute("Stamina") :: number?) or 100
	stamFill.Size = UDim2.fromScale(math.clamp(stam / 100, 0, 1), 1)
	local stamFade = if stam >= 99.5 then 0.65 else 0.0
	stamBg.BackgroundTransparency = stamFade
	stamFill.BackgroundTransparency = stamFade
	stamLabel.TextTransparency = stamFade

	-- Stealth / Posture badge
	local hiding = player:GetAttribute("IsHiding") == true
	local crouching = player:GetAttribute("IsCrouching") == true
	local sprinting = player:GetAttribute("IsSprinting") == true
	local mobileSprint = player:GetAttribute("MobileSprintActive") == true
	if hiding then
		stealthBadge.Text = "POSTURE: HIDDEN (LOCKER)"
		stealthBadge.TextColor3 = Color3.fromRGB(115, 240, 165)
	elseif crouching then
		stealthBadge.Text = "POSTURE: CROUCHED (STEALTH)"
		stealthBadge.TextColor3 = Color3.fromRGB(125, 215, 235)
	elseif sprinting then
		stealthBadge.Text = "POSTURE: SPRINTING (LOUD)"
		stealthBadge.TextColor3 = Color3.fromRGB(245, 150, 105)
	else
		stealthBadge.Text = "POSTURE: STANDING"
		stealthBadge.TextColor3 = Color3.fromRGB(190, 200, 210)
	end

	-- Mobile button active states
	mobileControls.Visible = isTouch and not hiding
	if mobileControls.Visible then
		mobileLightBtn.Text = if flOn then "LIGHT ON" else "LIGHT OFF"
		mobileLightBtn.BackgroundColor3 = if flOn then Color3.fromRGB(92, 72, 24) else Color3.fromRGB(18, 22, 28)
		local sprintOn = mobileSprint or sprinting
		mobileSprintBtn.BackgroundColor3 = if sprintOn then Color3.fromRGB(28, 72, 108) else Color3.fromRGB(18, 22, 28)
		mobileCrouchBtn.BackgroundColor3 = if crouching then Color3.fromRGB(28, 86, 84) else Color3.fromRGB(18, 22, 28)
	end
end)
