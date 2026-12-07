--!strict
-- GameConfig.luau
-- Shared gameplay constants, lore entries, radio lines, and state definitions for Blackpine Outpost.

local GameConfig = {}

GameConfig.GameTitle = "BLACKPINE OUTPOST"
GameConfig.Subtitle = "STATION 09 // CASCADIA TIMBERLINE"

GameConfig.RoundState = {
	Title = "Title",
	Playing = "Playing",
	ExtractionCountdown = "ExtractionCountdown",
	GateOpen = "GateOpen",
	Escaped = "Escaped",
	Failed = "Failed",
}

GameConfig.RemoteNames = {
	"GameState",
	"PlayerUpdate",
	"Notification",
	"RadioMessage",
	"ClueOpened",
	"StalkerTelemetry",
	"TriggerJumpscare",
	"WeatherEvent",
	"ClientAction",
}

GameConfig.Movement = {
	WalkSpeed = 11.0,
	SprintSpeed = 18.5,
	CrouchSpeed = 6.2,
	JumpPower = 32.0,
	BaseFOV = 72.0,
	SprintFOV = 84.0,
	CrouchCameraOffsetY = -1.65,
	StandCameraOffsetY = 0.0,
}

GameConfig.Stamina = {
	Max = 100,
	DrainPerSecond = 22.0,
	RegenPerSecond = 16.0,
	RegenDelay = 1.35,
	ExhaustedRecoverThreshold = 18.0,
}

GameConfig.Flashlight = {
	MaxBattery = 100.0,
	DrainPerSecond = 0.85,
	LowBatteryThreshold = 18.0,
	EmergencyDimFactor = 0.22,
	BatteryPickupRestore = 48.0,
	PrimaryBrightness = 3.2,
	PrimaryRange = 64,
	PrimaryAngle = 42,
	SecondaryBrightness = 1.15,
	SecondaryRange = 28,
	SecondaryAngle = 78,
}

GameConfig.Mission = {
	TotalGenerators = 4,
	TotalClues = 5,
	StartGracePeriod = 14.0,
	ExtractionCountdownSeconds = 45.0,
	ExtractionRadius = 11.5,
	CloseCallDistance = 22.0,
}

GameConfig.Stalker = {
	States = {
		PATROL = "PATROL",
		INVESTIGATE = "INVESTIGATE",
		STALK = "STALK",
		CHASE = "CHASE",
		SEARCH = "SEARCH",
	},
	Speeds = {
		PATROL = 8.4,
		INVESTIGATE = 11.2,
		STALK = 10.6,
		CHASE = 17.6,
		SEARCH = 9.8,
	},
	AggressionSpeedBonusPerGen = 0.65,
	BaseVisionRange = 54.0,
	FlashlightVisionBonus = 24.0,
	CrouchVisionMultiplier = 0.56,
	FOVCosine = 0.35, -- roughly 139 degree forward cone
	NearSenseRadius = 11.0,
	KillDistance = 5.2,
	LockerSpotDistance = 24.0,
	LoseSightSearchTime = 7.5,
	InvestigateDuration = 6.0,
	MaxTelemetryRange = 90.0,
	SprintNoiseRadius = 42.0,
	GeneratorStartNoiseRadius = 95.0,
	LockerSlamNoiseRadius = 26.0,
}

GameConfig.Clues = {
	CLUE_1 = {
		Id = "CLUE_1",
		Title = "FIELD LOG #01 — SHIFT DISPATCH",
		Location = "Guardhouse Desk",
		Author = "R. Vance, Night Watchman",
		Timestamp = "OCT 19 // 21:40",
		Body = "Power grid dropped across Sector 9 right after the squall rolled over the ridge. All four auxiliary diesel generators tripped offline and blew their main fuses.\n\nI grabbed one spare fuse from the locker, then something heavy tore open the north fence. Whatever is walking the treeline hates floodlights. Keep low in the dark, stash fuses from the outbuildings, and stay inside the steel lockers if you hear wet branches snapping nearby.",
	},
	CLUE_2 = {
		Id = "CLUE_2",
		Title = "MAINTENANCE MEMO #02 — FUSE ROUTING",
		Location = "North Maintenance Shed",
		Author = "M. Alvarez, Chief Electrician",
		Timestamp = "OCT 19 // 22:05",
		Body = "Anyone still at Blackpine: the West Blast Gate is magnetically sealed without full bus voltage. All four generators (North Shed, Ops Bunker, East Watchtower, and South Boiler House) must be online before the extraction console will unlock.\n\nIf you drop a fuse in a unit, step back—the ignition arc is loud enough to draw whatever's out in the pines.",
	},
	CLUE_3 = {
		Id = "CLUE_3",
		Title = "INCIDENT REPORT #03 — ACOUSTIC PROFILE",
		Location = "Central Operations Bunker",
		Author = "Dr. H. Sato, Forestry Acoustics",
		Timestamp = "OCT 19 // 22:28",
		Body = "Captured three minutes of bio-sonar on Tape 4B before the tower uplink shredded. Subject stands nearly ten feet tall, charred bark-like dermal plates, zero thermal signature.\n\nCrucial finding: its optic receptors react violently to direct halogen beams, yet it relies heavily on footsteps when rain masks its sightlines. Crouch (`C`) when passing lit intersections and kill your flashlight (`F`) if it enters your corridor.",
	},
	CLUE_4 = {
		Id = "CLUE_4",
		Title = "WATCHTOWER NOTE #04 — LOCKER PROTOCOL",
		Location = "East Watchtower Lookout",
		Author = "Lookout Tech K. Miller",
		Timestamp = "OCT 19 // 22:41",
		Body = "Watched it pace beneath Tower 2 for twenty minutes. It checked the stairwell twice and ignored the steel storage lockers completely—until Ramirez panicked and dove into one while the thing was staring straight down the catwalk.\n\nLesson learned: break line of sight around a corner BEFORE slipping into a locker. If it doesn't watch you climb inside, it will sweep the room and move on.",
	},
	CLUE_5 = {
		Id = "CLUE_5",
		Title = "EVACUATION ORDER #05 — FINAL EXTRACTION",
		Location = "Crashed Utility Truck",
		Author = "Cascadia Rescue Command",
		Timestamp = "OCT 19 // 22:50",
		Body = "Utility rig slid into the curb avoiding something on the west curve. Rescue APC is staged just outside the West Blast Gate on the timber road.\n\nOnce all four generators feed the grid, pull the Extraction Console lever beside the comms tower. The hydraulic gate takes 45 seconds to lift—and the alarm siren will pull that thing straight toward the gate. Hold out or hide until the clearance lights turn green, then sprint past the gate to the APC.",
	},
}

GameConfig.RadioLines = {
	Intro = {
		Speaker = "RESCUE DISPATCH",
		Text = "Blackpine actual, do you copy? Grid is dead. Find 4 fuses, restore all 4 generators, then trigger the West Gate console. Keep your light low.",
		Duration = 7.0,
	},
	Gen1 = {
		Speaker = "RESCUE DISPATCH",
		Text = "Copy one generator online. Three remaining—watch the shadows, that ignition noise carried across the yard.",
		Duration = 5.5,
	},
	Gen2 = {
		Speaker = "RESCUE DISPATCH",
		Text = "Halfway there, two of four generators restored. Acoustic sensors show movement accelerating in the timberline.",
		Duration = 5.5,
	},
	Gen3 = {
		Speaker = "RESCUE DISPATCH",
		Text = "Three generators humming. One left! Check the remaining outbuilding and conserve your flashlight cells.",
		Duration = 5.5,
	},
	AllGensOnline = {
		Speaker = "RESCUE DISPATCH",
		Text = "Grid voltage stabilized! Get to the Extraction Console by the West Radio Tower and throw the gate override!",
		Duration = 6.5,
	},
	GateCountdownStart = {
		Speaker = "OUTPOST PA // AUTOMATED",
		Text = "WARNING: West Blast Gate hydraulics cycling. Full clearance in 45 seconds. Stand clear of gate tracks.",
		Duration = 6.5,
	},
	GateHalfway = {
		Speaker = "RESCUE DISPATCH",
		Text = "20 seconds until gate clearance! The siren drew the creature toward the west yard—stay alive!",
		Duration = 5.5,
	},
	GateOpen = {
		Speaker = "RESCUE DISPATCH",
		Text = "Gate is open! Green strobes are lit—sprint through the West Gate to the Armored Rescue Vehicle NOW!",
		Duration = 6.5,
	},
	Respawned = {
		Speaker = "RESCUE DISPATCH",
		Text = "Signal reacquired inside the Guardhouse. Your restored generators remain online—push back out carefully.",
		Duration = 5.5,
	},
}

return GameConfig
