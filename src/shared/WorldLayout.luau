--!strict
-- WorldLayout.luau
-- Single source of truth for Blackpine Outpost geometry, buildings, interactables, streetlamps, and AI patrol graph.

local WorldLayout = {}

WorldLayout.Bounds = {
	CompoundHalfSize = 114,
	WestPocketMinX = -142,
	WestPocketMaxX = -104,
	WestPocketHalfZ = 22,
}

WorldLayout.SpawnPosition = Vector3.new(-26, 2.5, -23)

WorldLayout.Buildings = {
	Guardhouse = {
		Id = "Guardhouse",
		Label = "GUARDHOUSE SHELTER",
		Center = Vector3.new(-26, 0, -24),
		Size = Vector3.new(20, 12, 16),
		WallThickness = 2.0,
		Doors = {
			{ Side = "South", Offset = 0, Width = 6.0, Height = 8.5 },
		},
		Windows = {
			{ Side = "West", Offset = 0, Width = 5.0, Height = 4.0, SillY = 4.0 },
			{ Side = "East", Offset = 0, Width = 5.0, Height = 4.0, SillY = 4.0 },
		},
	},
	NorthShed = {
		Id = "NorthShed",
		Label = "NORTH MAINTENANCE SHED",
		Center = Vector3.new(0, 0, -82),
		Size = Vector3.new(28, 12, 20),
		WallThickness = 2.0,
		Doors = {
			{ Side = "South", Offset = 0, Width = 7.0, Height = 8.8 },
		},
		Windows = {
			{ Side = "West", Offset = 0, Width = 6.0, Height = 3.5, SillY = 4.5 },
			{ Side = "East", Offset = 0, Width = 6.0, Height = 3.5, SillY = 4.5 },
		},
	},
	OpsBunker = {
		Id = "OpsBunker",
		Label = "CENTRAL OPERATIONS BUNKER",
		Center = Vector3.new(44, 0, -34),
		Size = Vector3.new(32, 14, 26),
		WallThickness = 2.5,
		Doors = {
			{ Side = "West", Offset = 0, Width = 6.5, Height = 9.0 },
			{ Side = "South", Offset = 0, Width = 6.5, Height = 9.0 },
		},
		Windows = {
			{ Side = "North", Offset = -6, Width = 5.5, Height = 3.2, SillY = 5.5 },
			{ Side = "East", Offset = 4, Width = 5.5, Height = 3.2, SillY = 5.5 },
		},
	},
	SouthBoiler = {
		Id = "SouthBoiler",
		Label = "SOUTH BOILER HOUSE",
		Center = Vector3.new(4, 0, 80),
		Size = Vector3.new(30, 14, 22),
		WallThickness = 2.0,
		Doors = {
			{ Side = "North", Offset = 0, Width = 6.5, Height = 9.0 },
			{ Side = "East", Offset = 0, Width = 6.5, Height = 9.0 },
		},
		Windows = {
			{ Side = "West", Offset = 0, Width = 6.0, Height = 3.6, SillY = 5.2 },
		},
	},
}

WorldLayout.Watchtower = {
	Center = Vector3.new(82, 0, 14),
	PlatformY = 16.0,
	PlatformSize = Vector3.new(14, 1.5, 14),
	CabinHeight = 10.0,
	GeneratorCageCenter = Vector3.new(76, 0, 28),
	GeneratorCageSize = Vector3.new(14, 10, 12),
}

WorldLayout.CrashedTruck = {
	Position = Vector3.new(-42, 0, 34),
	YawDegrees = -24,
}

WorldLayout.Extraction = {
	GateCenter = Vector3.new(-106, 0, 0),
	GateOpeningWidth = 14,
	RadioTowerPosition = Vector3.new(-94, 0, -24),
	ConsolePosition = Vector3.new(-98, 0, -11),
	RescueVehiclePosition = Vector3.new(-124, 0, 0),
	ZonePosition = Vector3.new(-122, 3, 0),
}

WorldLayout.Generators = {
	{
		Id = "GEN_1",
		Name = "North Shed Diesel Unit",
		Building = "North Maintenance Shed",
		Position = Vector3.new(7.0, 0, -84.5),
		YawDegrees = -90,
	},
	{
		Id = "GEN_2",
		Name = "Ops Bunker Turbine",
		Building = "Central Operations Bunker",
		Position = Vector3.new(52.5, 0, -39.5),
		YawDegrees = -90,
	},
	{
		Id = "GEN_3",
		Name = "East Watchtower Aux",
		Building = "East Watchtower Cage",
		Position = Vector3.new(76.0, 0, 27.5),
		YawDegrees = 180,
	},
	{
		Id = "GEN_4",
		Name = "Boiler House Main",
		Building = "South Boiler House",
		Position = Vector3.new(-4.0, 0, 84.0),
		YawDegrees = 90,
	},
}

WorldLayout.Fuses = {
	{ Id = "FUSE_1", Location = "Guardhouse Desk", Position = Vector3.new(-20.0, 3.45, -28.0) },
	{ Id = "FUSE_2", Location = "North Maintenance Bench", Position = Vector3.new(-9.0, 3.45, -86.5) },
	{ Id = "FUSE_3", Location = "Ops Bunker Supply Rack", Position = Vector3.new(35.5, 3.45, -41.5) },
	{ Id = "FUSE_4", Location = "Watchtower Lookout Desk", Position = Vector3.new(85.0, 20.15, 11.5) },
}

WorldLayout.Batteries = {
	{ Id = "BATT_1", Location = "Guardhouse Shelf", Position = Vector3.new(-31.0, 3.35, -28.0) },
	{ Id = "BATT_2", Location = "Crashed Utility Truck Bed", Position = Vector3.new(-45.5, 2.8, 31.6) },
	{ Id = "BATT_3", Location = "Ops Bunker Radio Desk", Position = Vector3.new(34.5, 3.35, -26.5) },
	{ Id = "BATT_4", Location = "Boiler House Tool Shelf", Position = Vector3.new(12.0, 3.35, 86.5) },
}

WorldLayout.Clues = {
	{ Id = "CLUE_1", Position = Vector3.new(-23.0, 3.12, -28.0), YawDegrees = 8 },
	{ Id = "CLUE_2", Position = Vector3.new(-6.0, 3.12, -86.5), YawDegrees = -12 },
	{ Id = "CLUE_3", Position = Vector3.new(50.0, 3.12, -27.5), YawDegrees = 18 },
	{ Id = "CLUE_4", Position = Vector3.new(81.8, 19.87, 11.5), YawDegrees = -6 },
	{ Id = "CLUE_5", Position = Vector3.new(-44.2, 2.4, 34.1), YawDegrees = 22 },
}

WorldLayout.Lockers = {
	{
		Id = "LOCKER_1",
		Location = "Guardhouse",
		Position = Vector3.new(-32.2, 3.6, -20.5),
		YawDegrees = -90,
		InsidePosition = Vector3.new(-32.2, 3.15, -20.5),
		LookDirection = Vector3.new(1, 0, 0),
		ExitPosition = Vector3.new(-28.4, 3.2, -20.5),
	},
	{
		Id = "LOCKER_2",
		Location = "North Maintenance Shed",
		Position = Vector3.new(-10.2, 3.6, -77.5),
		YawDegrees = -90,
		InsidePosition = Vector3.new(-10.2, 3.15, -77.5),
		LookDirection = Vector3.new(1, 0, 0),
		ExitPosition = Vector3.new(-6.4, 3.2, -77.5),
	},
	{
		Id = "LOCKER_3",
		Location = "Central Ops Bunker",
		Position = Vector3.new(41.0, 3.6, -42.6),
		YawDegrees = 180,
		InsidePosition = Vector3.new(41.0, 3.15, -42.6),
		LookDirection = Vector3.new(0, 0, 1),
		ExitPosition = Vector3.new(41.0, 3.2, -38.8),
	},
	{
		Id = "LOCKER_4",
		Location = "South Boiler House",
		Position = Vector3.new(15.2, 3.6, 73.5),
		YawDegrees = 90,
		InsidePosition = Vector3.new(15.2, 3.15, 73.5),
		LookDirection = Vector3.new(-1, 0, 0),
		ExitPosition = Vector3.new(11.4, 3.2, 73.5),
	},
}

WorldLayout.Streetlamps = {
	{ Id = "LAMP_1", Position = Vector3.new(-88, 0, -9), YawDegrees = 0, Flickers = false },
	{ Id = "LAMP_2", Position = Vector3.new(-88, 0, 9), YawDegrees = 180, Flickers = false },
	{ Id = "LAMP_3", Position = Vector3.new(-56, 0, -9), YawDegrees = 0, Flickers = false },
	{ Id = "LAMP_4", Position = Vector3.new(-56, 0, 9), YawDegrees = 180, Flickers = true },
	{ Id = "LAMP_5", Position = Vector3.new(-20, 0, -9), YawDegrees = 0, Flickers = false },
	{ Id = "LAMP_6", Position = Vector3.new(-20, 0, 9), YawDegrees = 180, Flickers = false },
	{ Id = "LAMP_7", Position = Vector3.new(16, 0, -9), YawDegrees = 0, Flickers = false },
	{ Id = "LAMP_8", Position = Vector3.new(16, 0, 9), YawDegrees = 180, Flickers = true },
	{ Id = "LAMP_9", Position = Vector3.new(-9, 0, -42), YawDegrees = 90, Flickers = false },
	{ Id = "LAMP_10", Position = Vector3.new(-9, 0, -64), YawDegrees = 90, Flickers = false },
	{ Id = "LAMP_11", Position = Vector3.new(22, 0, -34), YawDegrees = 90, Flickers = false },
	{ Id = "LAMP_12", Position = Vector3.new(56, 0, 9), YawDegrees = 180, Flickers = true },
	{ Id = "LAMP_13", Position = Vector3.new(62, 0, 26), YawDegrees = 90, Flickers = false },
	{ Id = "LAMP_14", Position = Vector3.new(-9, 0, 44), YawDegrees = 90, Flickers = false },
}

WorldLayout.PatrolGraph = {
	Waypoints = {
		[1] = Vector3.new(-78, 0, 0),
		[2] = Vector3.new(-50, 0, 0),
		[3] = Vector3.new(-26, 0, 0),
		[4] = Vector3.new(0, 0, 0),
		[5] = Vector3.new(30, 0, 0),
		[6] = Vector3.new(60, 0, 0),
		[7] = Vector3.new(62, 0, 28),
		[8] = Vector3.new(0, 0, -36),
		[9] = Vector3.new(0, 0, -64),
		[10] = Vector3.new(20, 0, -36),
		[11] = Vector3.new(44, 0, -12),
		[12] = Vector3.new(66, 0, -36),
		[13] = Vector3.new(0, 0, 36),
		[14] = Vector3.new(4, 0, 62),
		[15] = Vector3.new(32, 0, 74),
		[16] = Vector3.new(-36, 0, 52),
	},
	Neighbors = {
		[1] = { 2 },
		[2] = { 1, 3, 16 },
		[3] = { 2, 4, 8 },
		[4] = { 3, 5, 8, 13 },
		[5] = { 4, 6, 10, 11 },
		[6] = { 5, 7, 11, 12 },
		[7] = { 6, 15 },
		[8] = { 3, 4, 9, 10 },
		[9] = { 8, 10 },
		[10] = { 5, 8, 9, 11 },
		[11] = { 5, 6, 10, 12 },
		[12] = { 6, 11 },
		[13] = { 4, 14, 16 },
		[14] = { 13, 15, 16 },
		[15] = { 7, 14 },
		[16] = { 2, 13, 14 },
	},
}

-- Bounding rectangles used to keep procedural trees/rocks clear of all structures & roads
WorldLayout.ClearZones = {
	{ MinX = -142, MaxX = -92, MinZ = -32, MaxZ = 24 }, -- West extraction complex & comms tower
	{ MinX = -108, MaxX = 88, MinZ = -12, MaxZ = 12 },  -- Main W-E asphalt road
	{ MinX = -12, MaxX = 12, MinZ = -94, MaxZ = 94 },   -- Main N-S asphalt road & Shed/Boiler
	{ MinX = -40, MaxX = -12, MinZ = -36, MaxZ = -10 }, -- Guardhouse
	{ MinX = -18, MaxX = 18, MinZ = -96, MaxZ = -68 },  -- North Maintenance Shed
	{ MinX = 22, MaxX = 64, MinZ = -52, MaxZ = -16 },   -- Ops Bunker
	{ MinX = 62, MaxX = 96, MinZ = -2, MaxZ = 38 },     -- East Watchtower & Gen Cage
	{ MinX = -16, MaxX = 24, MinZ = 64, MaxZ = 96 },    -- South Boiler House
	{ MinX = -56, MaxX = -28, MinZ = 22, MaxZ = 48 },   -- Crashed Truck
}

return WorldLayout
