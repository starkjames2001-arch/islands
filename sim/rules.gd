class_name Rules
extends RefCounted
## All numbers of the war, and small geometry helpers. No nodes, no drawing.
## Angles: 0 points to +x, and x = cos(a), z = sin(a). In Godot: node.rotation.y = -a.

const MAP_W := 2400.0
const MAP_H := 1600.0
const DT := 0.1 ## seconds in one step of the rules
const BAY := 12 ## how many units travel inside the carrier. For a real ship ask CarrierRules.bay_size()
const POWER := 8 ## units of power of a ship without equipment. For a real ship: Ent.power_max
const MISSILES := 6

const UNITS := {
	"tank": {"name": "Tank", "steel": 6.0, "men": 3.0, "fuel": 3.0, "time": 9.0, "hp": 110.0, "speed": 14.0, "water": 11.0, "range": 42.0, "dmg": 12.0, "reload": 1.2, "r": 2.6, "sight": 120.0, "text": "Takes and holds islands. It can swim."},
	"soldiers": {"name": "Soldiers", "steel": 3.0, "men": 6.0, "fuel": 1.0, "time": 7.0, "hp": 90.0, "speed": 7.0, "water": 13.0, "range": 34.0, "dmg": 7.0, "reload": 0.8, "r": 2.6, "sight": 100.0, "text": "Six people with a rubber boat. They land, find cover and take islands on foot."},
	"gunboat": {"name": "Gunboat", "steel": 8.0, "men": 4.0, "fuel": 5.0, "time": 12.0, "hp": 150.0, "speed": 19.0, "range": 60.0, "dmg": 14.0, "reload": 1.1, "r": 4.0, "sight": 140.0, "text": "Protects supply boats and shells the coast."},
	"barge": {"name": "Supply boat", "steel": 0.0, "men": 0.0, "fuel": 0.0, "time": 7.0, "hp": 100.0, "speed": 19.0, "range": 0.0, "dmg": 0.0, "reload": 1.0, "r": 4.0, "cap": 20.0, "sight": 60.0, "text": "Carries goods from its island to your ship. It works alone."},
	"scout": {"name": "Scout plane", "steel": 4.0, "men": 1.0, "fuel": 2.0, "time": 7.0, "hp": 40.0, "speed": 62.0, "range": 0.0, "dmg": 0.0, "reload": 1.0, "r": 3.0, "air": 95.0, "turn": 1.6, "sight": 240.0, "text": "Finds islands and enemies. Lands for fuel."},
	"striker": {"name": "Attack plane", "steel": 7.0, "men": 1.0, "fuel": 4.0, "time": 11.0, "hp": 65.0, "speed": 56.0, "range": 48.0, "dmg": 30.0, "reload": 0.5, "r": 3.0, "air": 80.0, "turn": 1.8, "ammo": 4.0, "sight": 150.0, "text": "Attacks, then lands to load again."},
	"lifter": {"name": "Lifter", "steel": 8.0, "men": 2.0, "fuel": 4.0, "time": 10.0, "hp": 95.0, "speed": 40.0, "range": 0.0, "dmg": 0.0, "reload": 1.0, "r": 4.0, "air": 110.0, "turn": 2.6, "sight": 130.0, "text": "Carries a tank or soldiers by air."},
	"carrier": {"name": "Carrier", "hp": 3000.0, "speed": 17.0, "range": 130.0, "dmg": 26.0, "reload": 0.9, "r": 28.0, "sight": 300.0},
	"missile": {"name": "Cruise missile", "steel": 6.0, "men": 0.0, "fuel": 4.0, "time": 12.0, "hp": 60.0, "dmg": 320.0, "speed": 75.0, "range": 1300.0, "r": 2.0, "air": 1.0, "text": "One large hit, far away."},
	"robot": {"name": "Robot", "hp": 60.0, "speed": 7.0, "range": 0.0, "dmg": 0.0, "reload": 1.0, "r": 1.3, "sight": 60.0, "text": "Walks to the command building and takes the island."},
}

const KITS := {
	"soldiers": {
		"rifles": {"name": "Rifles", "text": "Good against soldiers and robots. Weak against armour."},
		"rockets": {
			"name": "Rockets",
			"range": 40.0,
			"dmg": 25.0,
			"reload": 4.0,
			"only": "ground",
			"text": "Good against tanks, boats and gun towers. Slow against soldiers.",
			"vs": {"tank": 1.6, "gunboat": 1.4, "tower": 1.3, "flak": 1.3, "soldiers": 0.5, "robot": 0.6, "carrier": 0.5},
		},
		"charges": {
			"name": "Charges",
			"range": 10.0,
			"dmg": 65.0,
			"reload": 5.0,
			"only": "ground",
			"text": "Blow up gun towers and buildings. They must run very near.",
			"vs": {"tower": 1.4, "flak": 1.4, "trench": 1.6, "carrier": 0.3, "soldiers": 0.8},
		},
	},
	"tank": {
		"cannon": {"name": "Cannon", "text": "Good against everything on the ground."},
		"missile": {
			"name": "Missiles",
			"range": 72.0,
			"dmg": 40.0,
			"reload": 4.6,
			"text": "Long range and a slow rate of fire. Good against gun towers.",
			"vs": {"tower": 1.5, "carrier": 0.8, "scout": 0.3, "striker": 0.3},
		},
		"aa": {
			"name": "Anti-air gun",
			"range": 78.0,
			"dmg": 5.0,
			"reload": 0.32,
			"text": "Shoots down planes and missiles. Weak against armour.",
			"vs": {"scout": 1.8, "striker": 1.8, "missile": 3.0, "tank": 0.6, "soldiers": 1.6, "tower": 0.4, "carrier": 0.4},
		},
		"robots": {"name": "Robots", "range": 0.0, "dmg": 0.0, "text": "No gun. 4 robots walk to the command building and take the island. Gun towers that are left change to your side."},
	},
	"gunboat": {
		"cannon": {"name": "Cannon", "text": "Good against boats, and it shells the coast."},
		"torpedo": {
			"name": "Torpedoes",
			"range": 95.0,
			"dmg": 90.0,
			"reload": 7.0,
			"only": "ship",
			"text": "Large damage. They hit ships only.",
			"vs": {"carrier": 0.45},
		},
		"aa": {
			"name": "Anti-air gun",
			"range": 84.0,
			"dmg": 6.0,
			"reload": 0.32,
			"text": "Shoots down planes and missiles. Weak against armour.",
			"vs": {"scout": 1.8, "striker": 1.8, "missile": 3.0, "tank": 0.6, "soldiers": 1.6, "tower": 0.4, "carrier": 0.4},
		},
	},
	"striker": {
		"rocket": {"name": "Rockets", "text": "4 rockets for all targets."},
		"bomb": {
			"name": "Bombs",
			"range": 16.0,
			"dmg": 115.0,
			"reload": 0.5,
			"ammo": 2.0,
			"only": "ground",
			"text": "2 bombs. The plane must fly over the target.",
			"vs": {"tower": 1.2, "soldiers": 1.3},
		},
		"torpedo": {
			"name": "Torpedo",
			"range": 72.0,
			"dmg": 260.0,
			"reload": 1.0,
			"ammo": 1.0,
			"only": "ship",
			"text": "1 torpedo with large damage. It hits ships only.",
			"vs": {},
		},
	},
	"scout": {
		"camera": {"name": "Camera", "text": "Sees everything near it, on land and on water."},
		"radar": {"name": "Radar", "text": "Sees ships and aircraft from two times as far. It sees land targets only from very near."},
	},
}

const SYSTEMS := {
	"engine": {"name": "Engines", "text": "How fast the ship sails"},
	"radar": {"name": "Radar", "text": "How far the ship can see"},
	"guns": {"name": "Weapons", "text": "How fast all guns of the ship load, also those against missiles"},
	"repair": {"name": "Repair", "text": "How fast the engineers repair the hull and the systems"},
}

const BUILDINGS := {
	"pump": {"name": "Supply depot", "steel": 8.0, "time": 8.0, "hp": 200.0, "text": "The island works for you, and its boat brings the goods to your ship."},
	"factory": {"name": "Factory", "steel": 12.0, "time": 12.0, "hp": 340.0, "text": "Builds units on the island."},
	"tower": {"name": "Gun tower", "steel": 5.0, "time": 7.0, "hp": 260.0, "range": 68.0, "dmg": 15.0, "reload": 1.3, "text": "Shoots at enemy ships, tanks and planes."},
	"flak": {"name": "Anti-air gun", "steel": 5.0, "time": 7.0, "hp": 170.0, "range": 85.0, "dmg": 3.0, "reload": 0.35, "text": "Shoots down missiles and planes. It cannot hit ships or tanks."},
	"trench": {"name": "Trench", "steel": 3.0, "men": 2.0, "time": 6.0, "hp": 170.0, "range": 40.0, "dmg": 4.0, "reload": 0.8, "text": "Soldiers shoot from it at tanks and robots. Your tanks in it take less damage. Enemies cross it slowly."},
	"house": {"name": "House", "steel": 5.0, "time": 8.0, "hp": 110.0, "text": "People live here. They become Manpower, and the supply boat brings them to your ship."},
}

const ISLANDS := [{"id": "cinder", "name": "Cinder", "x": 440.0, "z": 512.0, "r": 87.0, "res": "fuel", "look": "cinder", "dock": 2.4, "guns": 0.0}, {"id": "saltmarsh", "name": "Saltmarsh", "x": 464.0, "z": 1176.0, "r": 98.0, "res": "men", "look": "saltmarsh", "dock": 3.7, "guns": 0.0}, {"id": "foundry", "name": "Foundry", "x": 744.0, "z": 848.0, "r": 103.0, "res": "steel", "look": "foundry", "dock": 3.1, "guns": 1.0}, {"id": "harrow", "name": "Harrow", "x": 800.0, "z": 280.0, "r": 87.0, "res": "steel", "look": "foundry", "dock": 2.6, "guns": 2.0}, {"id": "tern", "name": "Tern", "x": 896.0, "z": 1360.0, "r": 82.0, "res": "fuel", "look": "cinder", "dock": 3.9, "guns": 1.0}, {"id": "maren", "name": "Maren", "x": 1160.0, "z": 552.0, "r": 98.0, "res": "men", "look": "saltmarsh", "dock": 2.9, "guns": 2.0}, {"id": "anvil", "name": "Anvil", "x": 1232.0, "z": 1024.0, "r": 124.0, "res": "steel", "look": "foundry", "dock": 1.4, "guns": 3.0}, {"id": "skerry", "name": "Skerry", "x": 1544.0, "z": 256.0, "r": 79.0, "res": "fuel", "look": "cinder", "dock": 0.6, "guns": 1.0}, {"id": "lantern", "name": "Lantern", "x": 1616.0, "z": 1376.0, "r": 92.0, "res": "men", "look": "saltmarsh", "dock": 5.6, "guns": 1.0}, {"id": "blacktor", "name": "Black Tor", "x": 1664.0, "z": 768.0, "r": 100.0, "res": "fuel", "look": "kettle", "dock": 0.2, "guns": 2.0, "side": 1.0}, {"id": "redoubt", "name": "Redoubt", "x": 1984.0, "z": 408.0, "r": 98.0, "res": "steel", "look": "kettle", "dock": 1.3, "guns": 1.0, "side": 1.0}, {"id": "kettle", "name": "Kettle", "x": 2064.0, "z": 1104.0, "r": 137.0, "res": "steel", "look": "kettle", "dock": 4.9, "guns": 4.0, "side": 1.0}]

## Who holds which island at the start is in ISLANDS. This is the strength of the island: level (1 to 3) and the anti-air guns.
const ISLAND_START := {
	"cinder": {"level": 1, "aa": 0},
	"saltmarsh": {"level": 1, "aa": 0},
	"foundry": {"level": 1, "aa": 0},
	"tern": {"level": 1, "aa": 0},
	"harrow": {"level": 2, "aa": 1},
	"maren": {"level": 2, "aa": 1},
	"skerry": {"level": 2, "aa": 1},
	"lantern": {"level": 2, "aa": 1},
	"blacktor": {"level": 2, "aa": 1},
	"redoubt": {"level": 2, "aa": 1},
	"anvil": {"level": 3, "aa": 2},
	"kettle": {"level": 3, "aa": 2},
}

## The first side that takes one of these islands keeps the prize for the rest of the war.
const PRIZES := {
	"harrow": {"key": "robots", "name": "Fast robots", "text": "Your robots walk faster and take islands faster.", "foe": "Enemy robots are faster now."},
	"tern": {"key": "fuel", "name": "Large fuel tanks", "text": "Your planes fly 40% longer.", "foe": "Enemy planes fly longer now."},
	"maren": {"key": "guns", "name": "Close-range guns", "text": "The guns that protect your carrier are 50% stronger.", "foe": "The enemy carrier has stronger close-range guns now."},
	"anvil": {"key": "armour", "name": "Tank armour", "text": "Your tanks take 20% less damage.", "foe": "Enemy tanks have more armour now."},
	"lantern": {"key": "missiles", "name": "Fast missiles", "text": "Your carrier builds missiles in half the time.", "foe": "The enemy builds missiles faster now."},
}

## The enemy commander.
## grace: seconds before it attacks an island that the player has just taken. trickle: free income. pace: seconds between two build orders. grab: when it goes for empty islands.
## first, wave, need: attacks on islands. max: number of units.
## hunt, pack: first attack on the carrier of the player, with this many units. salvo: cruise missiles at one time.
## gun: damage of the gun of the enemy carrier.
const LATE := 600.0 ## seconds: from here the enemy gets more goods, all of it (`late` in LEVELS) after the same time again. So the start stays easy to learn
const LEVELS := {
	"easy": {"grace": 300.0, "trickle": 0.6, "late": 0.0, "wave": 185.0, "first": 540.0, "need": 1.5, "pace": 16.5, "grab": 250.0, "max": 19.0, "hunt": 900.0, "pack": 3, "salvo": 1, "gun": 0.6},
	"normal": {"grace": 180.0, "trickle": 1.07, "late": 0.5, "wave": 120.0, "first": 400.0, "need": 1.35, "pace": 10.0, "grab": 155.0, "max": 24.0, "hunt": 620.0, "pack": 4, "salvo": 2, "gun": 0.82},
	"hard": {"grace": 90.0, "trickle": 1.4, "late": 0.9, "wave": 90.0, "first": 280.0, "need": 1.15, "pace": 7.5, "grab": 110.0, "max": 32.0, "hunt": 480.0, "pack": 5, "salvo": 3, "gun": 1.0},
}
## The deck guns. "" is the gun of the enemy carrier. far, salvo: reach and damage by hand and at a far target (SpotRules). load: seconds between two salvos.
const SHIP_GUNS := {
	"": {"range": 130.0, "dmg": 26.0, "reload": 0.9, "far": 520.0, "salvo": 30.0},
	"light_gun": {"range": 115.0, "dmg": 19.0, "reload": 0.95, "far": 420.0, "salvo": 21.0},
	"heavy_gun": {"range": 170.0, "dmg": 54.0, "reload": 1.35, "far": 640.0, "salvo": 50.0},
	"twin_gun": {"range": 170.0, "dmg": 54.0, "reload": 1.0, "far": 640.0, "salvo": 50.0, "load": 14.8},
	"long_gun": {"range": 170.0, "dmg": 54.0, "reload": 1.5, "far": 820.0, "salvo": 70.0, "load": 22.2},
	"none": {"range": 100.0, "dmg": 0.0, "reload": 1.0, "far": 0.0, "salvo": 0.0},
}

## Wrecks at sea. They lie away from the short way to the enemy. The ship takes the goods, see SalvageRules.
const WRECKS := [
	{"id": "ferry", "name": "Old ferry", "x": 215.0, "z": 1330.0, "steel": 16.0},
	{"id": "trawler", "name": "Trawler", "x": 225.0, "z": 235.0, "steel": 16.0},
	{"id": "tanker", "name": "Tanker", "x": 1090.0, "z": 170.0, "steel": 21.0},
	{"id": "coaster", "name": "Coaster", "x": 1010.0, "z": 1185.0, "steel": 20.0},
	{"id": "frigate", "name": "Frigate", "x": 1430.0, "z": 610.0, "steel": 28.0},
	{"id": "freighter", "name": "Freighter", "x": 1390.0, "z": 1330.0, "steel": 23.0},
	{"id": "cruiser", "name": "Cruiser", "x": 1870.0, "z": 1430.0, "steel": 36.0},
]

const LAST_BATTLE := 1740.0 ## seconds. Then the shield fails and the enemy carrier attacks, so that each war ends

## Damage of the standard weapons against some targets. A kit with its own "vs" does not use this table.
const VERSUS := {
	"soldiers": {"soldiers": 1.3, "robot": 1.3, "tank": 0.5, "gunboat": 0.6, "tower": 0.6, "flak": 0.8, "pump": 0.6, "factory": 0.5, "carrier": 0.1, "striker": 0.5, "scout": 0.8},
	"tank": {"tower": 1.35, "soldiers": 0.6, "carrier": 0.6, "scout": 0.5, "striker": 0.5},
	"striker": {"tower": 0.9, "carrier": 0.7},
	"carrier": {"scout": 0.4, "striker": 0.4},
	"gunboat": {"barge": 1.3, "carrier": 0.7, "tower": 0.9, "soldiers": 0.8, "scout": 1.2, "striker": 1.2},
	"tower": {"tank": 0.9, "robot": 0.8, "soldiers": 0.6},
}

## The flight decks: the old cargo ship of the player, and the carrier of the enemy. Metres, x along the ship, y across it.
## y: height of the deck. alt: height of an aircraft that stands on it. lane: the middle of the runway. start, end: of the run.
## spots: places for aircraft. More aircraft wait below the deck, and come up on the lift.
## short: a short run to the front, and a landing straight down at touch, because the house closes the back.
## doors: places along the ship of the large doors, the same on both sides. Empty: units leave at the stern.
const DECKS: Array[Dictionary] = [
	{"y": 15.5, "alt": 15.5, "lane": 4.0, "start": -26.0, "end": 19.5, "lift": Vector2(-18, -9), "short": true, "touch": -4.0, "doors": [-22.0, 2.0],
		"spots": [Vector2(19.9, -8.6), Vector2(10.4, -9.4), Vector2(0.9, -8.6), Vector2(-8.6, -9.4), Vector2(-26.6, -8.2)]},
	{"y": 12.48, "alt": 12.5, "lane": -2.0, "start": -36.0, "end": 12.0, "lift": Vector2(-28, -6), "short": false, "touch": -40.0, "doors": [],
		"spots": [Vector2(-20, -11.5), Vector2(-11, -11.5), Vector2(-2, -11.5), Vector2(7, -11.5), Vector2(-23, 8.2), Vector2(-33, 8.2)]},
]
## Shots at a tank or boat that the player drives: a slow shell to the place where it will be. It can miss (Combat.fire_ahead).
const AIMED_SHELL := 66.0 ## metres each second. Other shells: 160
const AIMED_ROOM := 0.3 ## metres beside the hull that still count as a hit
const CRUISE_ALT := 34.0
const HAND_ALT_MIN := 12.0
const HAND_ALT_MAX := 120.0

const WEATHER := {
	"clear": {"name": "Clear", "sight": 1.0, "wind": 0.25, "cover": 0.2, "grey": 0.0, "dark": 0.0, "rain": 0.0, "haze": 1.0, "wave": 0.0, "fog": 12175052.0},
	"cloud": {"name": "Cloudy", "sight": 1.0, "wind": 0.4, "cover": 0.75, "grey": 0.6, "dark": 0.25, "rain": 0.0, "haze": 0.9, "wave": 0.15, "fog": 10727350.0},
	"rain": {"name": "Rain", "sight": 0.85, "wind": 0.6, "cover": 1.0, "grey": 0.95, "dark": 0.55, "rain": 0.6, "haze": 0.62, "wave": 0.45, "fog": 8885404.0},
	"storm": {"name": "Storm", "sight": 0.7, "wind": 1.0, "cover": 1.0, "grey": 1.0, "dark": 1.0, "rain": 1.0, "haze": 0.5, "wave": 1.0, "fog": 6714494.0},
	"fog": {"name": "Fog", "sight": 0.6, "wind": 0.1, "cover": 0.6, "grey": 1.0, "dark": 0.3, "rain": 0.0, "haze": 0.29, "wave": 0.0, "fog": 11121591.0},
}


static func deck(side: int) -> Dictionary:
	return DECKS[side]


static func dist(ax: float, az: float, bx: float, bz: float) -> float:
	return sqrt((ax - bx) * (ax - bx) + (az - bz) * (az - bz))


## Smallest signed difference from angle a to angle b.
static func turn_diff(a: float, b: float) -> float:
	return wrapf(b - a, -PI, PI)


static func turn_to(a: float, b: float, step: float) -> float:
	return a + clampf(turn_diff(a, b), -step, step)


## Distance from the middle of the island to its coast, in the direction th. The shapes are in Land.
static func shore(is_x: float, _is_z: float, _r: float, th: float) -> float:
	return Land.coast(is_x).shore(th)


## More than 0: the point is on land. The value is the distance to the coast.
static func land_depth(is_x: float, is_z: float, _r: float, x: float, z: float) -> float:
	return Land.coast(is_x).depth(x - is_x, z - is_z)
