--!strict
-- WorldBuilder.luau
-- Ensures OutpostMap exists (either pre-baked from .rbxlx or built procedurally for Rojo sync)
-- and attaches runtime SurfaceGui signage, volumetric lamp beams, puddle ripples, and blinking beacons.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local WorldLayout = require(Modules:WaitForChild("WorldLayout"))

local WorldBuilder = {}

local function makePart(props: {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Anchored: boolean?,
	CanCollide: boolean?,
	Transparency: number?,
	Reflectance: number?,
	CastShadow: boolean?,
	Shape: Enum.PartType?,
	Parent: Instance,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name
	p.Size = props.Size
	p.CFrame = props.CFrame
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.Concrete
	p.Anchored = if props.Anchored ~= nil then props.Anchored else true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	p.Transparency = props.Transparency or 0
	p.Reflectance = props.Reflectance or 0
	p.CastShadow = if props.CastShadow ~= nil then props.CastShadow else true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		p.Shape = props.Shape
	end
	p.Parent = props.Parent
	return p
end

local function addSurfaceSign(part: Part, face: Enum.NormalId, title: string, subtitle: string?, bgColor: Color3?, fgColor: Color3?)
	local guiName = "DiegeticGui_" .. face.Name
	if part:FindFirstChild(guiName) then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = guiName
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 36
	gui.LightInfluence = 0.7
	gui.AlwaysOnTop = false
	gui.Parent = part

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = bgColor or Color3.fromRGB(20, 24, 28)
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(72, 82, 92)
	stroke.Thickness = 2
	stroke.Parent = frame

	local label = Instance.new("TextLabel")
	label.Size = if subtitle then UDim2.fromScale(0.92, 0.56) else UDim2.fromScale(0.92, 0.85)
	label.Position = if subtitle then UDim2.fromScale(0.04, 0.08) else UDim2.fromScale(0.04, 0.07)
	label.BackgroundTransparency = 1
	label.Text = title
	label.TextColor3 = fgColor or Color3.fromRGB(224, 218, 198)
	label.Font = Enum.Font.RobotoMono
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = frame

	if subtitle then
		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.fromScale(0.92, 0.3)
		sub.Position = UDim2.fromScale(0.04, 0.64)
		sub.BackgroundTransparency = 1
		sub.Text = subtitle
		sub.TextColor3 = Color3.fromRGB(165, 175, 180)
		sub.Font = Enum.Font.RobotoMono
		sub.TextScaled = true
		sub.TextWrapped = true
		sub.Parent = frame
	end
end

local function buildWallWithOpening(
	parent: Instance,
	namePrefix: string,
	center: Vector3,
	length: number,
	height: number,
	thick: number,
	alongX: boolean,
	opening: { Offset: number, Width: number, Height: number, SillY: number? }?,
	color: Color3,
	material: Enum.Material,
	isWindow: boolean
)
	local function placeSegment(segName: string, offsetAlong: number, segLen: number, yCenter: number, segH: number)
		if segLen <= 0.05 or segH <= 0.05 then
			return
		end
		local pos = if alongX
			then Vector3.new(center.X + offsetAlong, yCenter, center.Z)
			else Vector3.new(center.X, yCenter, center.Z + offsetAlong)
		local sz = if alongX
			then Vector3.new(segLen, segH, thick)
			else Vector3.new(thick, segH, segLen)
		makePart({
			Name = segName,
			Size = sz,
			CFrame = CFrame.new(pos),
			Color = color,
			Material = material,
			Parent = parent,
		})
	end

	if not opening then
		placeSegment(namePrefix, 0, length, center.Y + height * 0.5, height)
		return
	end

	local halfLen = length * 0.5
	local openMin = opening.Offset - opening.Width * 0.5
	local openMax = opening.Offset + opening.Width * 0.5
	local leftLen = openMin - (-halfLen)
	local rightLen = halfLen - openMax
	local sillY = opening.SillY or 0
	local topOpenY = sillY + opening.Height

	placeSegment(namePrefix .. "_Left", -halfLen + leftLen * 0.5, leftLen, center.Y + height * 0.5, height)
	placeSegment(namePrefix .. "_Right", openMax + rightLen * 0.5, rightLen, center.Y + height * 0.5, height)

	if sillY > 0.05 then
		placeSegment(namePrefix .. "_Sill", opening.Offset, opening.Width, center.Y + sillY * 0.5, sillY)
	end
	local headerH = height - topOpenY
	if headerH > 0.05 then
		placeSegment(namePrefix .. "_Header", opening.Offset, opening.Width, center.Y + topOpenY + headerH * 0.5, headerH)
	end

	if isWindow then
		local glassPos = if alongX
			then Vector3.new(center.X + opening.Offset, center.Y + sillY + opening.Height * 0.5, center.Z)
			else Vector3.new(center.X, center.Y + sillY + opening.Height * 0.5, center.Z + opening.Offset)
		local glassSz = if alongX
			then Vector3.new(opening.Width - 0.3, opening.Height - 0.3, 0.22)
			else Vector3.new(0.22, opening.Height - 0.3, opening.Width - 0.3)
		makePart({
			Name = namePrefix .. "_Glass",
			Size = glassSz,
			CFrame = CFrame.new(glassPos),
			Color = Color3.fromRGB(110, 132, 146),
			Material = Enum.Material.Glass,
			Transparency = 0.55,
			Reflectance = 0.25,
			CastShadow = false,
			Parent = parent,
		})
	end
end

local function buildBuilding(parent: Instance, def: any)
	local model = Instance.new("Model")
	model.Name = def.Id
	model.Parent = parent

	local c = def.Center
	local w, h, d = def.Size.X, def.Size.Y, def.Size.Z
	local t = def.WallThickness

	-- Concrete floor slab
	makePart({
		Name = "Floor",
		Size = Vector3.new(w, 0.8, d),
		CFrame = CFrame.new(c.X, -0.32, c.Z),
		Color = Color3.fromRGB(64, 66, 68),
		Material = Enum.Material.Concrete,
		Parent = model,
	})

	-- Thick concrete/roof slab (>= 2.0 studs thick prevents Realistic lighting leaks)
	makePart({
		Name = "Roof",
		Size = Vector3.new(w + 2.2, 2.2, d + 2.2),
		CFrame = CFrame.new(c.X, h + 1.1, c.Z),
		Color = Color3.fromRGB(44, 46, 50),
		Material = Enum.Material.Slate,
		Parent = model,
	})

	local wallMat = if def.Id == "NorthShed" then Enum.Material.CorrodedMetal else Enum.Material.Concrete
	local wallColor = if def.Id == "NorthShed"
		then Color3.fromRGB(78, 84, 82)
		elseif def.Id == "SouthBoiler" then Color3.fromRGB(84, 72, 66)
		else Color3.fromRGB(86, 88, 90)

	local sides = { "North", "South", "West", "East" }
	for _, side in ipairs(sides) do
		local opening: any = nil
		local isWin = false
		if def.Doors then
			for _, door in ipairs(def.Doors) do
				if door.Side == side then
					opening = door
					isWin = false
				end
			end
		end
		if not opening and def.Windows then
			for _, win in ipairs(def.Windows) do
				if win.Side == side then
					opening = win
					isWin = true
				end
			end
		end

		if side == "North" then
			buildWallWithOpening(
				model,
				"Wall_North",
				Vector3.new(c.X, 0, c.Z - d * 0.5 + t * 0.5),
				w,
				h,
				t,
				true,
				opening,
				wallColor,
				wallMat,
				isWin
			)
		elseif side == "South" then
			buildWallWithOpening(
				model,
				"Wall_South",
				Vector3.new(c.X, 0, c.Z + d * 0.5 - t * 0.5),
				w,
				h,
				t,
				true,
				opening,
				wallColor,
				wallMat,
				isWin
			)
		elseif side == "West" then
			buildWallWithOpening(
				model,
				"Wall_West",
				Vector3.new(c.X - w * 0.5 + t * 0.5, 0, c.Z),
				d - t * 2,
				h,
				t,
				false,
				opening,
				wallColor,
				wallMat,
				isWin
			)
		else
			buildWallWithOpening(
				model,
				"Wall_East",
				Vector3.new(c.X + w * 0.5 - t * 0.5, 0, c.Z),
				d - t * 2,
				h,
				t,
				false,
				opening,
				wallColor,
				wallMat,
				isWin
			)
		end
	end

	-- Plaque & interior dim emergency bulb
	local isSouthBoiler = def.Id == "SouthBoiler"
	local plaqueCF = if isSouthBoiler
		then CFrame.new(c.X, 9.6, c.Z - d * 0.5 - 0.12)
		else CFrame.new(c.X, 9.6, c.Z + d * 0.5 + 0.12) * CFrame.Angles(0, math.pi, 0)
	local plaque = makePart({
		Name = "Plaque",
		Size = Vector3.new(5.4, 1.4, 0.2),
		CFrame = plaqueCF,
		Color = Color3.fromRGB(32, 36, 40),
		Material = Enum.Material.Metal,
		Parent = model,
	})
	plaque:SetAttribute("PlaqueText", def.Label)

	local ceilingLamp = makePart({
		Name = "CeilingLamp",
		Size = Vector3.new(3.6, 0.35, 0.9),
		CFrame = CFrame.new(c.X, h - 0.25, c.Z),
		Color = if def.Id == "Guardhouse" then Color3.fromRGB(235, 200, 130) else Color3.fromRGB(165, 65, 55),
		Material = Enum.Material.Neon,
		CastShadow = false,
		Parent = model,
	})
	local pt = Instance.new("PointLight")
	pt.Color = if def.Id == "Guardhouse" then Color3.fromRGB(255, 204, 135) else Color3.fromRGB(210, 75, 55)
	pt.Brightness = if def.Id == "Guardhouse" then 1.35 else 0.7
	pt.Range = 22
	pt.Shadows = true
	pt.Parent = ceilingLamp
	if def.Id == "OpsBunker" then
		ceilingLamp:SetAttribute("Flickers", true)
	end

	return model
end

local function buildProceduralMap()
	local mapFolder = Instance.new("Folder")
	mapFolder.Name = "OutpostMap"
	mapFolder.Parent = Workspace

	-- Compound wet dirt base
	makePart({
		Name = "CompoundGround",
		Size = Vector3.new(232, 1.2, 232),
		CFrame = CFrame.new(0, -0.68, 0),
		Color = Color3.fromRGB(38, 42, 34),
		Material = Enum.Material.Ground,
		Parent = mapFolder,
	})
	makePart({
		Name = "WestRoadGround",
		Size = Vector3.new(44, 1.2, 48),
		CFrame = CFrame.new(-124, -0.68, 0),
		Color = Color3.fromRGB(38, 40, 36),
		Material = Enum.Material.Ground,
		Parent = mapFolder,
	})

	-- Asphalt Roads
	local roads = Instance.new("Folder")
	roads.Name = "Roads"
	roads.Parent = mapFolder
	makePart({
		Name = "MainRoadWE",
		Size = Vector3.new(224, 0.24, 15),
		CFrame = CFrame.new(-24, -0.02, 0),
		Color = Color3.fromRGB(34, 36, 40),
		Material = Enum.Material.Asphalt,
		Parent = roads,
	})
	makePart({
		Name = "MainRoadNS",
		Size = Vector3.new(15, 0.24, 148),
		CFrame = CFrame.new(0, -0.01, -2),
		Color = Color3.fromRGB(34, 36, 40),
		Material = Enum.Material.Asphalt,
		Parent = roads,
	})
	makePart({
		Name = "BunkerApron",
		Size = Vector3.new(28, 0.24, 18),
		CFrame = CFrame.new(22, -0.01, -34),
		Color = Color3.fromRGB(40, 42, 46),
		Material = Enum.Material.Asphalt,
		Parent = roads,
	})
	makePart({
		Name = "WatchtowerSpur",
		Size = Vector3.new(24, 0.24, 14),
		CFrame = CFrame.new(72, -0.01, 20),
		Color = Color3.fromRGB(38, 40, 44),
		Material = Enum.Material.Asphalt,
		Parent = roads,
	})

	-- Rain Puddles
	local puddles = Instance.new("Folder")
	puddles.Name = "Puddles"
	puddles.Parent = mapFolder
	local puddleCoords = {
		Vector3.new(-66, 0.11, 2.5),
		Vector3.new(-32, 0.11, -3.0),
		Vector3.new(8, 0.11, 4.0),
		Vector3.new(44, 0.11, -2.0),
		Vector3.new(-2, 0.11, -48),
		Vector3.new(2, 0.11, 44),
	}
	for idx, pPos in ipairs(puddleCoords) do
		makePart({
			Name = "Puddle_" .. tostring(idx),
			Size = Vector3.new(8.5, 0.04, 6.0),
			CFrame = CFrame.new(pPos) * CFrame.Angles(0, idx * 0.6, 0),
			Color = Color3.fromRGB(22, 28, 34),
			Material = Enum.Material.Glass,
			Transparency = 0.35,
			Reflectance = 0.72,
			CanCollide = false,
			CastShadow = false,
			Parent = puddles,
		})
	end

	-- Buildings
	local buildingsFolder = Instance.new("Folder")
	buildingsFolder.Name = "Buildings"
	buildingsFolder.Parent = mapFolder
	for _, bDef in pairs(WorldLayout.Buildings) do
		local bm = buildBuilding(buildingsFolder, bDef)
		if bDef.Id == "Guardhouse" then
			makePart({
				Name = "Desk",
				Size = Vector3.new(7.5, 3.0, 2.8),
				CFrame = CFrame.new(-21.5, 1.5, -28.0),
				Color = Color3.fromRGB(76, 56, 42),
				Material = Enum.Material.WoodPlanks,
				Parent = bm,
			})
			makePart({
				Name = "Shelf",
				Size = Vector3.new(4.5, 3.0, 2.5),
				CFrame = CFrame.new(-31.0, 1.5, -28.0),
				Color = Color3.fromRGB(68, 74, 78),
				Material = Enum.Material.Metal,
				Parent = bm,
			})
			local radio = makePart({
				Name = "RadioTerminal",
				Size = Vector3.new(1.8, 1.2, 1.2),
				CFrame = CFrame.new(-24.2, 3.6, -28.0) * CFrame.Angles(0, math.pi, 0),
				Color = Color3.fromRGB(32, 36, 38),
				Material = Enum.Material.Metal,
				Parent = bm,
			})
			radio:SetAttribute("ScreenText", "DISPATCH CH-09\nGRID: OFFLINE\nRESTORE 4 GENS")
		elseif bDef.Id == "NorthShed" then
			makePart({
				Name = "Workbench",
				Size = Vector3.new(7.2, 3.0, 2.6),
				CFrame = CFrame.new(-7.5, 1.5, -86.5),
				Color = Color3.fromRGB(74, 58, 44),
				Material = Enum.Material.Wood,
				Parent = bm,
			})
		elseif bDef.Id == "OpsBunker" then
			makePart({
				Name = "SupplyTable",
				Size = Vector3.new(6.0, 3.0, 2.8),
				CFrame = CFrame.new(35.5, 1.5, -41.5),
				Color = Color3.fromRGB(66, 70, 74),
				Material = Enum.Material.Metal,
				Parent = bm,
			})
			makePart({
				Name = "RadioDesk",
				Size = Vector3.new(7.5, 3.0, 3.0),
				CFrame = CFrame.new(51.5, 1.5, -27.5),
				Color = Color3.fromRGB(64, 68, 72),
				Material = Enum.Material.Metal,
				Parent = bm,
			})
			makePart({
				Name = "BatteryRack",
				Size = Vector3.new(4.0, 3.0, 2.5),
				CFrame = CFrame.new(34.5, 1.5, -26.5),
				Color = Color3.fromRGB(66, 70, 74),
				Material = Enum.Material.Metal,
				Parent = bm,
			})
			local crt = makePart({
				Name = "CRTMonitor",
				Size = Vector3.new(2.2, 1.6, 1.4),
				CFrame = CFrame.new(53.2, 3.8, -27.5) * CFrame.Angles(0, math.rad(-25), 0),
				Color = Color3.fromRGB(28, 34, 38),
				Material = Enum.Material.Metal,
				Parent = bm,
			})
			crt:SetAttribute("ScreenText", "ACOUSTIC TELEMETRY\nTHREAT: ACTIVE\nLOCKERS: SECURE")
		elseif bDef.Id == "SouthBoiler" then
			makePart({
				Name = "ToolShelf",
				Size = Vector3.new(5.5, 3.0, 2.5),
				CFrame = CFrame.new(12.0, 1.5, 86.5),
				Color = Color3.fromRGB(68, 70, 74),
				Material = Enum.Material.Metal,
				Parent = bm,
			})
			makePart({
				Name = "BoilerTank",
				Size = Vector3.new(5.5, 6.5, 5.5),
				CFrame = CFrame.new(-4.5, 3.3, 75.5),
				Color = Color3.fromRGB(82, 54, 44),
				Material = Enum.Material.CorrodedMetal,
				Shape = Enum.PartType.Cylinder,
				Parent = bm,
			})
		end
	end

	-- East Watchtower & Stairs & Ground Generator Cage
	local wt = Instance.new("Model")
	wt.Name = "EastWatchtower"
	wt.Parent = buildingsFolder
	local wc = WorldLayout.Watchtower.Center
	makePart({
		Name = "TowerDeck",
		Size = WorldLayout.Watchtower.PlatformSize,
		CFrame = CFrame.new(wc.X, WorldLayout.Watchtower.PlatformY, wc.Z),
		Color = Color3.fromRGB(72, 54, 40),
		Material = Enum.Material.WoodPlanks,
		Parent = wt,
	})
	makePart({
		Name = "TowerRoof",
		Size = Vector3.new(15.5, 2.0, 15.5),
		CFrame = CFrame.new(wc.X, WorldLayout.Watchtower.PlatformY + 9.5, wc.Z),
		Color = Color3.fromRGB(46, 48, 52),
		Material = Enum.Material.Slate,
		Parent = wt,
	})
	for _, sx in ipairs({ -5.8, 5.8 }) do
		for _, sz in ipairs({ -5.8, 5.8 }) do
			makePart({
				Name = "Pillar",
				Size = Vector3.new(1.4, 24.5, 1.4),
				CFrame = CFrame.new(wc.X + sx, 12.25, wc.Z + sz),
				Color = Color3.fromRGB(58, 60, 64),
				Material = Enum.Material.Metal,
				Parent = wt,
			})
		end
	end
	-- Watchtower desk on upper platform (top at Y = 19.75)
	makePart({
		Name = "LookoutDesk",
		Size = Vector3.new(7.0, 3.0, 2.8),
		CFrame = CFrame.new(83.5, 18.25, 11.5),
		Color = Color3.fromRGB(76, 58, 42),
		Material = Enum.Material.WoodPlanks,
		Parent = wt,
	})
	-- Lower & upper switchback walkable stairs on West side of tower (clear of pillars)
	for step = 1, 10 do
		local y = step * 0.8
		local z = 20.6 - (step - 1) * 1.4
		makePart({
			Name = "StepL_" .. tostring(step),
			Size = Vector3.new(4.0, 0.8, 1.8),
			CFrame = CFrame.new(68.5, y - 0.4, z),
			Color = Color3.fromRGB(68, 72, 76),
			Material = Enum.Material.DiamondPlate,
			Parent = wt,
		})
	end
	makePart({
		Name = "MidLanding",
		Size = Vector3.new(8.5, 0.8, 5.0),
		CFrame = CFrame.new(70.5, 8.0, 6.0),
		Color = Color3.fromRGB(68, 72, 76),
		Material = Enum.Material.DiamondPlate,
		Parent = wt,
	})
	for step = 1, 10 do
		local y = 8.0 + step * 0.8
		local z = 7.5 + (step - 1) * 1.0
		makePart({
			Name = "StepU_" .. tostring(step),
			Size = Vector3.new(4.0, 0.8, 1.6),
			CFrame = CFrame.new(72.8, y - 0.4, z),
			Color = Color3.fromRGB(68, 72, 76),
			Material = Enum.Material.DiamondPlate,
			Parent = wt,
		})
	end
	makePart({
		Name = "EntryBridge",
		Size = Vector3.new(3.2, 0.8, 4.2),
		CFrame = CFrame.new(74.2, 16.35, 16.5),
		Color = Color3.fromRGB(68, 72, 76),
		Material = Enum.Material.DiamondPlate,
		Parent = wt,
	})
	-- Ground Generator Cage
	local gc = WorldLayout.Watchtower.GeneratorCageCenter
	makePart({
		Name = "CageFloor",
		Size = Vector3.new(14, 0.6, 12),
		CFrame = CFrame.new(gc.X, -0.2, gc.Z),
		Color = Color3.fromRGB(62, 64, 66),
		Material = Enum.Material.Concrete,
		Parent = wt,
	})
	makePart({
		Name = "CageRoof",
		Size = Vector3.new(14.5, 2.0, 12.5),
		CFrame = CFrame.new(gc.X, 9.8, gc.Z),
		Color = Color3.fromRGB(54, 58, 60),
		Material = Enum.Material.CorrodedMetal,
		Parent = wt,
	})

	-- Signpost at central plaza
	local signModel = Instance.new("Model")
	signModel.Name = "Signpost"
	signModel.Parent = mapFolder
	makePart({
		Name = "Post",
		Size = Vector3.new(0.7, 9.0, 0.7),
		CFrame = CFrame.new(-11, 4.5, -11),
		Color = Color3.fromRGB(66, 52, 38),
		Material = Enum.Material.Wood,
		Parent = signModel,
	})
	local board = makePart({
		Name = "DirectionBoard",
		Size = Vector3.new(4.8, 3.0, 0.4),
		CFrame = CFrame.new(-11, 7.2, -11) * CFrame.Angles(0, math.rad(45), 0),
		Color = Color3.fromRGB(32, 36, 40),
		Material = Enum.Material.Metal,
		Parent = signModel,
	})
	board:SetAttribute("SignText", "<- WEST GATE / EXTRACTION\nNORTH -> SHED\nEAST -> BUNKER & TOWER\nSOUTH -> BOILER HOUSE")

	-- Crashed Truck
	local truck = Instance.new("Model")
	truck.Name = "CrashedTruck"
	truck.Parent = mapFolder
	local tc = CFrame.new(WorldLayout.CrashedTruck.Position) * CFrame.Angles(0, math.rad(WorldLayout.CrashedTruck.YawDegrees), 0)
	makePart({
		Name = "Chassis",
		Size = Vector3.new(14, 1.8, 6.2),
		CFrame = tc * CFrame.new(0, 1.4, 0),
		Color = Color3.fromRGB(54, 62, 56),
		Material = Enum.Material.CorrodedMetal,
		Parent = truck,
	})
	makePart({
		Name = "Cab",
		Size = Vector3.new(5.0, 4.2, 5.8),
		CFrame = tc * CFrame.new(4.2, 3.8, 0),
		Color = Color3.fromRGB(58, 68, 60),
		Material = Enum.Material.CorrodedMetal,
		Parent = truck,
	})
	local hoodAnchor = makePart({
		Name = "HoodSmokeAnchor",
		Size = Vector3.new(1, 1, 1),
		CFrame = tc * CFrame.new(6.8, 2.6, 0),
		Color = Color3.fromRGB(40, 40, 40),
		Material = Enum.Material.Metal,
		Transparency = 1,
		CanCollide = false,
		Parent = truck,
	})
	hoodAnchor:SetAttribute("TruckSmoke", true)
	local headlight = makePart({
		Name = "Headlight",
		Size = Vector3.new(0.3, 0.8, 1.2),
		CFrame = tc * CFrame.new(6.9, 2.1, -2.0),
		Color = Color3.fromRGB(255, 224, 175),
		Material = Enum.Material.Neon,
		CastShadow = false,
		Parent = truck,
	})
	local sl = Instance.new("SpotLight")
	sl.Color = Color3.fromRGB(255, 224, 175)
	sl.Brightness = 3.2
	sl.Range = 54
	sl.Angle = 55
	sl.Face = Enum.NormalId.Right
	sl.Shadows = true
	sl.Parent = headlight

	-- Extraction Complex (Gate, RadioTower, Console, RescueVehicle)
	local extFolder = Instance.new("Folder")
	extFolder.Name = "Extraction"
	extFolder.Parent = mapFolder

	local gateModel = Instance.new("Model")
	gateModel.Name = "Gate"
	gateModel.Parent = extFolder
	local gcPos = WorldLayout.Extraction.GateCenter
	makePart({
		Name = "PillarNorth",
		Size = Vector3.new(4, 14, 4),
		CFrame = CFrame.new(gcPos.X, 7, gcPos.Z - 9.5),
		Color = Color3.fromRGB(58, 62, 66),
		Material = Enum.Material.Concrete,
		Parent = gateModel,
	})
	makePart({
		Name = "PillarSouth",
		Size = Vector3.new(4, 14, 4),
		CFrame = CFrame.new(gcPos.X, 7, gcPos.Z + 9.5),
		Color = Color3.fromRGB(58, 62, 66),
		Material = Enum.Material.Concrete,
		Parent = gateModel,
	})
	makePart({
		Name = "Gantry",
		Size = Vector3.new(4.2, 2.5, 23),
		CFrame = CFrame.new(gcPos.X, 13.5, gcPos.Z),
		Color = Color3.fromRGB(52, 56, 60),
		Material = Enum.Material.Metal,
		Parent = gateModel,
	})
	makePart({
		Name = "BlastDoor",
		Size = Vector3.new(1.8, 12.2, 14.2),
		CFrame = CFrame.new(gcPos.X, 6.1, gcPos.Z),
		Color = Color3.fromRGB(72, 76, 80),
		Material = Enum.Material.DiamondPlate,
		Parent = gateModel,
	})
	local statusLight = makePart({
		Name = "GateStatusLight",
		Size = Vector3.new(1.2, 1.2, 1.2),
		CFrame = CFrame.new(gcPos.X + 2.2, 13.5, gcPos.Z),
		Color = Color3.fromRGB(220, 45, 45),
		Material = Enum.Material.Neon,
		CastShadow = false,
		Parent = gateModel,
	})
	local gsl = Instance.new("PointLight")
	gsl.Name = "Light"
	gsl.Color = Color3.fromRGB(220, 45, 45)
	gsl.Brightness = 2.0
	gsl.Range = 28
	gsl.Parent = statusLight

	local towerModel = Instance.new("Model")
	towerModel.Name = "RadioTower"
	towerModel.Parent = extFolder
	local rtp = WorldLayout.Extraction.RadioTowerPosition
	makePart({
		Name = "Mast",
		Size = Vector3.new(2.2, 48, 2.2),
		CFrame = CFrame.new(rtp.X, 24, rtp.Z),
		Color = Color3.fromRGB(72, 76, 80),
		Material = Enum.Material.Metal,
		Parent = towerModel,
	})
	local beacon = makePart({
		Name = "BeaconBulb",
		Size = Vector3.new(1.6, 1.6, 1.6),
		CFrame = CFrame.new(rtp.X, 49, rtp.Z),
		Color = Color3.fromRGB(255, 40, 40),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CastShadow = false,
		Parent = towerModel,
	})
	local bpt = Instance.new("PointLight")
	bpt.Color = Color3.fromRGB(255, 45, 45)
	bpt.Brightness = 2.8
	bpt.Range = 36
	bpt.Parent = beacon

	local consoleModel = Instance.new("Model")
	consoleModel.Name = "Console"
	consoleModel.Parent = extFolder
	local cp = WorldLayout.Extraction.ConsolePosition
	local ped = makePart({
		Name = "PromptPart",
		Size = Vector3.new(3.2, 4.4, 2.4),
		CFrame = CFrame.new(cp.X, 2.2, cp.Z),
		Color = Color3.fromRGB(54, 58, 62),
		Material = Enum.Material.Metal,
		Parent = consoleModel,
	})
	local cLed = makePart({
		Name = "StatusLED",
		Size = Vector3.new(0.8, 0.8, 0.3),
		CFrame = CFrame.new(cp.X, 4.0, cp.Z + 1.25),
		Color = Color3.fromRGB(220, 45, 45),
		Material = Enum.Material.Neon,
		CastShadow = false,
		Parent = consoleModel,
	})
	local cLedPt = Instance.new("PointLight")
	cLedPt.Color = Color3.fromRGB(220, 45, 45)
	cLedPt.Brightness = 1.4
	cLedPt.Range = 12
	cLedPt.Parent = cLed
	local boardExt = makePart({
		Name = "StatusDisplay",
		Size = Vector3.new(4.4, 2.2, 0.3),
		CFrame = CFrame.new(cp.X, 5.6, cp.Z),
		Color = Color3.fromRGB(24, 28, 32),
		Material = Enum.Material.Metal,
		Parent = consoleModel,
	})
	boardExt:SetAttribute("ExtractionBoard", true)
	consoleModel.PrimaryPart = ped

	local rescueModel = Instance.new("Model")
	rescueModel.Name = "RescueVehicle"
	rescueModel.Parent = extFolder
	local rvp = WorldLayout.Extraction.RescueVehiclePosition
	makePart({
		Name = "APCBody",
		Size = Vector3.new(15, 5.4, 7.2),
		CFrame = CFrame.new(rvp.X, 3.0, rvp.Z),
		Color = Color3.fromRGB(48, 56, 50),
		Material = Enum.Material.Metal,
		Parent = rescueModel,
	})
	local apcHead = makePart({
		Name = "Headlight",
		Size = Vector3.new(0.4, 1.0, 4.6),
		CFrame = CFrame.new(rvp.X + 7.6, 2.5, rvp.Z),
		Color = Color3.fromRGB(255, 240, 200),
		Material = Enum.Material.Neon,
		CastShadow = false,
		Parent = rescueModel,
	})
	local apcSpot = Instance.new("SpotLight")
	apcSpot.Color = Color3.fromRGB(255, 238, 196)
	apcSpot.Brightness = 3.5
	apcSpot.Range = 64
	apcSpot.Angle = 55
	apcSpot.Face = Enum.NormalId.Right
	apcSpot.Shadows = true
	apcSpot.Parent = apcHead
	makePart({
		Name = "ZoneTrigger",
		Size = Vector3.new(16, 10, 14),
		CFrame = CFrame.new(WorldLayout.Extraction.ZonePosition),
		Color = Color3.fromRGB(80, 220, 120),
		Material = Enum.Material.Neon,
		Transparency = 1,
		CanCollide = false,
		CastShadow = false,
		Parent = rescueModel,
	})

	-- Generators
	local gensFolder = Instance.new("Folder")
	gensFolder.Name = "Generators"
	gensFolder.Parent = mapFolder
	for _, gDef in ipairs(WorldLayout.Generators) do
		local gm = Instance.new("Model")
		gm.Name = gDef.Id
		gm.Parent = gensFolder
		local gcf = CFrame.new(gDef.Position) * CFrame.Angles(0, math.rad(gDef.YawDegrees), 0)
		local gBase = makePart({
			Name = "PromptPart",
			Size = Vector3.new(5.6, 4.2, 3.6),
			CFrame = gcf * CFrame.new(0, 2.1, 0),
			Color = Color3.fromRGB(128, 102, 42),
			Material = Enum.Material.CorrodedMetal,
			Parent = gm,
		})
		makePart({
			Name = "ExhaustAnchor",
			Size = Vector3.new(0.8, 2.2, 0.8),
			CFrame = gcf * CFrame.new(1.8, 5.2, 0),
			Color = Color3.fromRGB(54, 56, 60),
			Material = Enum.Material.Metal,
			Parent = gm,
		})
		local led = makePart({
			Name = "StatusLED",
			Size = Vector3.new(0.7, 0.7, 0.7),
			CFrame = gcf * CFrame.new(0, 4.5, 1.4),
			Color = Color3.fromRGB(220, 45, 45),
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CastShadow = false,
			Parent = gm,
		})
		local ledPt = Instance.new("PointLight")
		ledPt.Name = "Light"
		ledPt.Color = Color3.fromRGB(220, 45, 45)
		ledPt.Brightness = 1.3
		ledPt.Range = 14
		ledPt.Parent = led
		local flood = makePart({
			Name = "AreaLightPart",
			Size = Vector3.new(0.8, 0.8, 0.8),
			CFrame = gcf * CFrame.new(0, 7.5, 0),
			Color = Color3.fromRGB(255, 220, 165),
			Material = Enum.Material.Neon,
			Transparency = 0.2,
			CanCollide = false,
			CastShadow = false,
			Parent = gm,
		})
		local fPt = Instance.new("PointLight")
		fPt.Name = "FloodLight"
		fPt.Color = Color3.fromRGB(255, 220, 165)
		fPt.Brightness = 2.6
		fPt.Range = 32
		fPt.Shadows = true
		fPt.Enabled = false
		fPt.Parent = flood
		gm.PrimaryPart = gBase
	end

	-- Fuses
	local fusesFolder = Instance.new("Folder")
	fusesFolder.Name = "Fuses"
	fusesFolder.Parent = mapFolder
	for _, fDef in ipairs(WorldLayout.Fuses) do
		local fm = Instance.new("Model")
		fm.Name = fDef.Id
		fm.Parent = fusesFolder
		local fp = makePart({
			Name = "PromptPart",
			Size = Vector3.new(1.4, 0.7, 0.7),
			CFrame = CFrame.new(fDef.Position),
			Color = Color3.fromRGB(225, 145, 45),
			Material = Enum.Material.Neon,
			CanCollide = false,
			CastShadow = false,
			Parent = fm,
		})
		local pt = Instance.new("PointLight")
		pt.Color = Color3.fromRGB(255, 175, 70)
		pt.Brightness = 1.0
		pt.Range = 8
		pt.Parent = fp
		fm.PrimaryPart = fp
	end

	-- Batteries
	local battsFolder = Instance.new("Folder")
	battsFolder.Name = "Batteries"
	battsFolder.Parent = mapFolder
	for _, bDef in ipairs(WorldLayout.Batteries) do
		local bm = Instance.new("Model")
		bm.Name = bDef.Id
		bm.Parent = battsFolder
		local bp = makePart({
			Name = "PromptPart",
			Size = Vector3.new(0.8, 1.0, 0.8),
			CFrame = CFrame.new(bDef.Position),
			Color = Color3.fromRGB(70, 195, 140),
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = bm,
		})
		local pt = Instance.new("PointLight")
		pt.Color = Color3.fromRGB(85, 225, 155)
		pt.Brightness = 0.85
		pt.Range = 7
		pt.Parent = bp
		bm.PrimaryPart = bp
	end

	-- Clues
	local cluesFolder = Instance.new("Folder")
	cluesFolder.Name = "Clues"
	cluesFolder.Parent = mapFolder
	for _, cDef in ipairs(WorldLayout.Clues) do
		local cm = Instance.new("Model")
		cm.Name = cDef.Id
		cm.Parent = cluesFolder
		local cp2 = makePart({
			Name = "PromptPart",
			Size = Vector3.new(1.5, 0.14, 1.9),
			CFrame = CFrame.new(cDef.Position) * CFrame.Angles(0, math.rad(cDef.YawDegrees), 0),
			Color = Color3.fromRGB(222, 214, 190),
			Material = Enum.Material.Plastic,
			CanCollide = false,
			Parent = cm,
		})
		local pt = Instance.new("PointLight")
		pt.Color = Color3.fromRGB(225, 215, 185)
		pt.Brightness = 0.7
		pt.Range = 6
		pt.Parent = cp2
		cm.PrimaryPart = cp2
	end

	-- Lockers (hollow cabinet walls + vent viewing slit so first-person hiding peeks out cleanly)
	local lockersFolder = Instance.new("Folder")
	lockersFolder.Name = "Lockers"
	lockersFolder.Parent = mapFolder
	for _, lDef in ipairs(WorldLayout.Lockers) do
		local lm = Instance.new("Model")
		lm.Name = lDef.Id
		lm.Parent = lockersFolder
		local lcf = CFrame.new(lDef.Position) * CFrame.Angles(0, math.rad(lDef.YawDegrees), 0)
		local lp = makePart({
			Name = "PromptPart",
			Size = Vector3.new(3.2, 7.2, 2.8),
			CFrame = lcf,
			Color = Color3.fromRGB(64, 72, 76),
			Material = Enum.Material.Metal,
			CanCollide = false,
			Transparency = 1,
			CastShadow = false,
			Parent = lm,
		})
		local lockerCol = Color3.fromRGB(58, 66, 70)
		makePart({ Name = "BasePlate", Size = Vector3.new(3.2, 0.2, 2.8), CFrame = lcf * CFrame.new(0, -3.5, 0), Color = lockerCol, Material = Enum.Material.Metal, Parent = lm })
		makePart({ Name = "RoofCap", Size = Vector3.new(3.2, 0.2, 2.8), CFrame = lcf * CFrame.new(0, 3.5, 0), Color = lockerCol, Material = Enum.Material.Metal, Parent = lm })
		makePart({ Name = "BackWall", Size = Vector3.new(3.2, 7.2, 0.2), CFrame = lcf * CFrame.new(0, 0, 1.3), Color = lockerCol, Material = Enum.Material.Metal, Parent = lm })
		makePart({ Name = "LeftWall", Size = Vector3.new(0.2, 7.2, 2.8), CFrame = lcf * CFrame.new(-1.5, 0, 0), Color = lockerCol, Material = Enum.Material.Metal, Parent = lm })
		makePart({ Name = "RightWall", Size = Vector3.new(0.2, 7.2, 2.8), CFrame = lcf * CFrame.new(1.5, 0, 0), Color = lockerCol, Material = Enum.Material.Metal, Parent = lm })
		makePart({ Name = "DoorLower", Size = Vector3.new(2.8, 4.5, 0.16), CFrame = lcf * CFrame.new(0, -1.25, -1.32), Color = lockerCol, Material = Enum.Material.Metal, Parent = lm })
		makePart({ Name = "DoorUpper", Size = Vector3.new(2.8, 1.6, 0.16), CFrame = lcf * CFrame.new(0, 2.7, -1.32), Color = lockerCol, Material = Enum.Material.Metal, Parent = lm })
		makePart({ Name = "LouverBar1", Size = Vector3.new(2.8, 0.08, 0.14), CFrame = lcf * CFrame.new(0, 1.25, -1.32), Color = Color3.fromRGB(36, 42, 46), Material = Enum.Material.Metal, Parent = lm })
		makePart({ Name = "LouverBar2", Size = Vector3.new(2.8, 0.08, 0.14), CFrame = lcf * CFrame.new(0, 1.65, -1.32), Color = Color3.fromRGB(36, 42, 46), Material = Enum.Material.Metal, Parent = lm })
		makePart({ Name = "LockerHandle", Size = Vector3.new(0.2, 0.9, 0.22), CFrame = lcf * CFrame.new(1.0, 0.2, -1.44), Color = Color3.fromRGB(120, 126, 132), Material = Enum.Material.Metal, Parent = lm })

		lp:SetAttribute("InsideX", lDef.InsidePosition.X)
		lp:SetAttribute("InsideY", lDef.InsidePosition.Y)
		lp:SetAttribute("InsideZ", lDef.InsidePosition.Z)
		lp:SetAttribute("LookX", lDef.LookDirection.X)
		lp:SetAttribute("LookY", lDef.LookDirection.Y)
		lp:SetAttribute("LookZ", lDef.LookDirection.Z)
		lp:SetAttribute("ExitX", lDef.ExitPosition.X)
		lp:SetAttribute("ExitY", lDef.ExitPosition.Y)
		lp:SetAttribute("ExitZ", lDef.ExitPosition.Z)
		lm.PrimaryPart = lp
	end

	-- Streetlamps
	local lampsFolder = Instance.new("Folder")
	lampsFolder.Name = "Streetlamps"
	lampsFolder.Parent = mapFolder
	for _, sDef in ipairs(WorldLayout.Streetlamps) do
		local sm = Instance.new("Model")
		sm.Name = sDef.Id
		sm.Parent = lampsFolder
		sm:SetAttribute("Flickers", sDef.Flickers)
		local scf = CFrame.new(sDef.Position) * CFrame.Angles(0, math.rad(sDef.YawDegrees), 0)
		makePart({
			Name = "Pole",
			Size = Vector3.new(0.65, 16, 0.65),
			CFrame = scf * CFrame.new(0, 8, 0),
			Color = Color3.fromRGB(48, 52, 56),
			Material = Enum.Material.Metal,
			Parent = sm,
		})
		makePart({
			Name = "Arm",
			Size = Vector3.new(0.5, 0.5, 3.8),
			CFrame = scf * CFrame.new(0, 15.8, 1.7),
			Color = Color3.fromRGB(48, 52, 56),
			Material = Enum.Material.Metal,
			Parent = sm,
		})
		local bulb = makePart({
			Name = "Bulb",
			Size = Vector3.new(1.1, 0.4, 1.4),
			CFrame = scf * CFrame.new(0, 15.4, 3.2),
			Color = Color3.fromRGB(255, 206, 145),
			Material = Enum.Material.Neon,
			CastShadow = false,
			Parent = sm,
		})
		local sl2 = Instance.new("SpotLight")
		sl2.Name = "SpotLight"
		sl2.Color = Color3.fromRGB(255, 200, 138)
		sl2.Brightness = 2.6
		sl2.Range = 42
		sl2.Angle = 72
		sl2.Face = Enum.NormalId.Bottom
		sl2.Shadows = true
		sl2.Parent = bulb
	end

	-- SpawnLocation inside Guardhouse
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "GuardhouseSpawn"
	spawnLoc.Size = Vector3.new(6, 0.25, 6)
	spawnLoc.CFrame = CFrame.new(WorldLayout.SpawnPosition.X, 0.2, WorldLayout.SpawnPosition.Z)
	spawnLoc.Anchored = true
	spawnLoc.CanCollide = false
	spawnLoc.Transparency = 1
	spawnLoc.Duration = 0
	spawnLoc.Parent = mapFolder

	return mapFolder
end

function WorldBuilder.AttachRuntimeDetails(mapFolder: Instance)
	-- Signpost SurfaceGui
	local signpost = mapFolder:FindFirstChild("Signpost")
	if signpost then
		local board = signpost:FindFirstChild("DirectionBoard")
		if board and board:IsA("Part") then
			local txt = (board:GetAttribute("SignText") :: string?) or "<- WEST GATE\nNORTH SHED\nOPS BUNKER\nBOILER HOUSE"
			addSurfaceSign(board, Enum.NormalId.Front, "BLACKPINE SECTOR 09", txt, Color3.fromRGB(24, 28, 30), Color3.fromRGB(230, 212, 162))
			addSurfaceSign(board, Enum.NormalId.Back, "BLACKPINE SECTOR 09", txt, Color3.fromRGB(24, 28, 30), Color3.fromRGB(230, 212, 162))
		end
	end

	-- Building Plaques & CRT Monitors
	local buildings = mapFolder:FindFirstChild("Buildings")
	if buildings then
		for _, desc in ipairs(buildings:GetDescendants()) do
			if desc:IsA("Part") then
				local plaqueTxt = desc:GetAttribute("PlaqueText")
				if typeof(plaqueTxt) ~= "string" and desc.Name == "Plaque" and desc.Parent then
					local bDef = (WorldLayout.Buildings :: { [string]: any })[desc.Parent.Name]
					if bDef then
						plaqueTxt = bDef.Label
					elseif desc.Parent.Name == "EastWatchtower" then
						plaqueTxt = "EAST WATCHTOWER"
					end
				end
				if typeof(plaqueTxt) == "string" then
					addSurfaceSign(desc, Enum.NormalId.Front, plaqueTxt, "RESTRICTED FORESTRY FACILITY", Color3.fromRGB(22, 26, 28), Color3.fromRGB(220, 210, 185))
				end
				local screenTxt = desc:GetAttribute("ScreenText")
				if typeof(screenTxt) ~= "string" then
					if desc.Name == "CRTMonitor" then
						screenTxt = "ACOUSTIC TELEMETRY\nTHREAT: ACTIVE\nLOCKERS: SECURE"
					elseif desc.Name == "RadioTerminal" then
						screenTxt = "DISPATCH CH-09\nGRID: OFFLINE\nRESTORE 4 GENS"
					end
				end
				if typeof(screenTxt) == "string" then
					addSurfaceSign(desc, Enum.NormalId.Front, "TERMINAL // ONLINE", screenTxt, Color3.fromRGB(10, 28, 20), Color3.fromRGB(110, 245, 165))
				end
			end
		end
	end

	-- Extraction Console Display Board
	local ext = mapFolder:FindFirstChild("Extraction")
	if ext then
		local console = ext:FindFirstChild("Console")
		if console then
			local board = console:FindFirstChild("StatusDisplay")
			if board and board:IsA("Part") then
				addSurfaceSign(
					board,
					Enum.NormalId.Front,
					"EXTRACTION GATE LOCKED",
					"POWER REQUIRED: 0 / 4 GENERATORS",
					Color3.fromRGB(28, 14, 14),
					Color3.fromRGB(255, 105, 95)
				)
				addSurfaceSign(
					board,
					Enum.NormalId.Back,
					"EXTRACTION GATE LOCKED",
					"POWER REQUIRED: 0 / 4 GENERATORS",
					Color3.fromRGB(28, 14, 14),
					Color3.fromRGB(255, 105, 95)
				)
			end
		end

		-- Radio Tower Aviation Beacon blink
		local tower = ext:FindFirstChild("RadioTower")
		if tower then
			local bulb = tower:FindFirstChild("BeaconBulb")
			if bulb and bulb:IsA("Part") then
				local pt = bulb:FindFirstChildOfClass("PointLight")
				task.spawn(function()
					while bulb.Parent do
						bulb.Color = Color3.fromRGB(255, 40, 40)
						bulb.Material = Enum.Material.Neon
						if pt then
							pt.Enabled = true
						end
						task.wait(0.85)
						bulb.Color = Color3.fromRGB(70, 20, 20)
						if pt then
							pt.Enabled = false
						end
						task.wait(0.85)
					end
				end)
			end
		end
	end

	-- Generator Status Labels & Exhaust Emitters
	local gens = mapFolder:FindFirstChild("Generators")
	if gens then
		for _, gModel in ipairs(gens:GetChildren()) do
			local promptPart = gModel:FindFirstChild("PromptPart")
			if promptPart and promptPart:IsA("Part") then
				addSurfaceSign(promptPart, Enum.NormalId.Front, gModel.Name, "STATUS: OFFLINE [FUSE NEEDED]", Color3.fromRGB(36, 20, 20), Color3.fromRGB(255, 130, 110))
				addSurfaceSign(promptPart, Enum.NormalId.Back, gModel.Name, "STATUS: OFFLINE [FUSE NEEDED]", Color3.fromRGB(36, 20, 20), Color3.fromRGB(255, 130, 110))
			end
			local ex = gModel:FindFirstChild("ExhaustAnchor")
			if ex and ex:IsA("Part") and not ex:FindFirstChild("ExhaustSmoke") then
				local smoke = Instance.new("ParticleEmitter")
				smoke.Name = "ExhaustSmoke"
				smoke.Enabled = false
				smoke.Rate = 24
				smoke.Lifetime = NumberRange.new(1.2, 2.2)
				smoke.Speed = NumberRange.new(3.5, 6.0)
				smoke.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.5),
					NumberSequenceKeypoint.new(1, 2.2),
				})
				smoke.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.35),
					NumberSequenceKeypoint.new(1, 1.0),
				})
				smoke.Color = ColorSequence.new(Color3.fromRGB(70, 74, 78))
				smoke.EmissionDirection = Enum.NormalId.Top
				smoke.Parent = ex
			end
		end
	end

	-- Puddle Rain Ripples
	local puddles = mapFolder:FindFirstChild("Puddles")
	if puddles then
		for _, pud in ipairs(puddles:GetChildren()) do
			if pud:IsA("Part") and not pud:FindFirstChild("RainRipples") then
				local rip = Instance.new("ParticleEmitter")
				rip.Name = "RainRipples"
				rip.Rate = 10
				rip.Lifetime = NumberRange.new(0.25, 0.45)
				rip.Speed = NumberRange.new(1.5, 3.0)
				rip.SpreadAngle = Vector2.new(45, 45)
				rip.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.08),
					NumberSequenceKeypoint.new(1, 0.25),
				})
				rip.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.3),
					NumberSequenceKeypoint.new(1, 1.0),
				})
				rip.Color = ColorSequence.new(Color3.fromRGB(165, 185, 205))
				rip.EmissionDirection = Enum.NormalId.Top
				rip.Parent = pud
			end
		end
	end

	-- Crashed Truck Hood Steam
	local truck = mapFolder:FindFirstChild("CrashedTruck")
	if truck then
		local hood = truck:FindFirstChild("HoodSmokeAnchor")
		if hood and hood:IsA("Part") and not hood:FindFirstChild("EngineSteam") then
			local steam = Instance.new("ParticleEmitter")
			steam.Name = "EngineSteam"
			steam.Rate = 14
			steam.Lifetime = NumberRange.new(1.5, 2.8)
			steam.Speed = NumberRange.new(1.2, 2.8)
			steam.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.6),
				NumberSequenceKeypoint.new(1, 2.6),
			})
			steam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.55),
				NumberSequenceKeypoint.new(1, 1.0),
			})
			steam.Color = ColorSequence.new(Color3.fromRGB(150, 158, 165))
			steam.EmissionDirection = Enum.NormalId.Top
			steam.Parent = hood
		end
	end

	-- Streetlamp Volumetric Light Cones
	local lamps = mapFolder:FindFirstChild("Streetlamps")
	if lamps then
		for _, lamp in ipairs(lamps:GetChildren()) do
			local bulb = lamp:FindFirstChild("Bulb")
			if bulb and bulb:IsA("Part") and not bulb:FindFirstChild("VolumetricBeam") then
				local a0 = Instance.new("Attachment")
				a0.Name = "ConeTop"
				a0.Position = Vector3.new(0, -0.2, 0)
				a0.Parent = bulb

				local a1 = Instance.new("Attachment")
				a1.Name = "ConeBottom"
				a1.Position = Vector3.new(0, -14.5, 0)
				a1.Parent = bulb

				local beam = Instance.new("Beam")
				beam.Name = "VolumetricBeam"
				beam.Attachment0 = a0
				beam.Attachment1 = a1
				beam.Width0 = 1.2
				beam.Width1 = 11.5
				beam.FaceCamera = true
				beam.LightEmission = 0.65
				beam.Color = ColorSequence.new(Color3.fromRGB(255, 206, 145))
				beam.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.80),
					NumberSequenceKeypoint.new(0.4, 0.90),
					NumberSequenceKeypoint.new(1, 1.0),
				})
				beam.Parent = bulb
			end
		end
	end
end

function WorldBuilder.UpdateExtractionBoard(mapFolder: Instance, title: string, subtitle: string, unlocked: boolean)
	local ext = mapFolder:FindFirstChild("Extraction")
	if not ext then
		return
	end
	local console = ext:FindFirstChild("Console")
	if not console then
		return
	end
	local board = console:FindFirstChild("StatusDisplay")
	if board and board:IsA("Part") then
		for _, ch in ipairs(board:GetChildren()) do
			if ch:IsA("SurfaceGui") and ch.Name:sub(1, 11) == "DiegeticGui" then
				ch:Destroy()
			end
		end
		local bg = if unlocked then Color3.fromRGB(14, 34, 20) else Color3.fromRGB(32, 14, 14)
		local fg = if unlocked then Color3.fromRGB(115, 248, 155) else Color3.fromRGB(255, 115, 100)
		addSurfaceSign(board, Enum.NormalId.Front, title, subtitle, bg, fg)
		addSurfaceSign(board, Enum.NormalId.Back, title, subtitle, bg, fg)
	end
end

function WorldBuilder.UpdateGeneratorLabel(genModel: Model, online: boolean)
	local promptPart = genModel:FindFirstChild("PromptPart")
	if promptPart and promptPart:IsA("Part") then
		for _, ch in ipairs(promptPart:GetChildren()) do
			if ch:IsA("SurfaceGui") and ch.Name:sub(1, 11) == "DiegeticGui" then
				ch:Destroy()
			end
		end
		if online then
			addSurfaceSign(promptPart, Enum.NormalId.Front, genModel.Name, "STATUS: ONLINE // ACTIVE", Color3.fromRGB(14, 34, 20), Color3.fromRGB(115, 248, 155))
			addSurfaceSign(promptPart, Enum.NormalId.Back, genModel.Name, "STATUS: ONLINE // ACTIVE", Color3.fromRGB(14, 34, 20), Color3.fromRGB(115, 248, 155))
		else
			addSurfaceSign(promptPart, Enum.NormalId.Front, genModel.Name, "STATUS: OFFLINE [FUSE NEEDED]", Color3.fromRGB(36, 20, 20), Color3.fromRGB(255, 130, 110))
			addSurfaceSign(promptPart, Enum.NormalId.Back, genModel.Name, "STATUS: OFFLINE [FUSE NEEDED]", Color3.fromRGB(36, 20, 20), Color3.fromRGB(255, 130, 110))
		end
	end
end

function WorldBuilder.EnsureWorld(): Instance
	local existing = Workspace:FindFirstChild("OutpostMap")
	local mapFolder = if existing then existing else buildProceduralMap()
	WorldBuilder.AttachRuntimeDetails(mapFolder)
	return mapFolder
end

return WorldBuilder
