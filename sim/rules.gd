class_name Rules
extends RefCounted
## All numbers of the war, and small geometry helpers. No nodes, no drawing.
## Angles: 0 points to +x, and x = cos(a), z = sin(a). In Godot: node.rotation.y = -a.

const MAP_W := 2400.0
const MAP_H := 1600.0
const DT := 0.1 ## seconds in one step of the rules
const BAY := 12 ## how many units travel inside the carrier
const POWER := 8
const MISSILES := 6

const UNITS := {
	"tank": {"name": "Tank", "parts": 6.0, "fuel": 3.0, "time": 9.0, "hp": 110.0, "speed": 14.0, "water": 11.0, "range": 42.0, "dmg": 12.0, "reload": 1.2, "r": 2.6, "sight": 120.0, "text": "Takes and holds islands. It can swim."},
	"gunboat": {"name": "Gunboat", "parts": 8.0, "fuel": 5.0, "time": 12.0, "hp": 150.0, "speed": 19.0, "range": 60.0, "dmg": 14.0, "reload": 1.1, "r": 4.0, "sight": 140.0, "text": "Protects barges and shells the coast."},
	"barge": {"name": "Barge", "parts": 4.0, "fuel": 0.0, "time": 7.0, "hp": 100.0, "speed": 19.0, "range": 0.0, "dmg": 0.0, "reload": 1.0, "r": 4.0, "cap": 20.0, "sight": 60.0, "text": "Carries goods to your carrier. It works alone."},
	"scout": {"name": "Scout drone", "parts": 4.0, "fuel": 2.0, "time": 7.0, "hp": 40.0, "speed": 62.0, "range": 0.0, "dmg": 0.0, "reload": 1.0, "r": 3.0, "air": 95.0, "turn": 1.6, "sight": 240.0, "text": "Finds islands and enemies. It lands on the deck for fuel."},
	"striker": {"name": "Attack drone", "parts": 7.0, "fuel": 4.0, "time": 11.0, "hp": 65.0, "speed": 56.0, "range": 48.0, "dmg": 30.0, "reload": 0.5, "r": 3.0, "air": 80.0, "turn": 1.8, "ammo": 4.0, "sight": 150.0, "text": "Fires 4 rockets, then lands on the deck for more."},
	"lifter": {"name": "Lifter", "parts": 8.0, "fuel": 4.0, "time": 10.0, "hp": 95.0, "speed": 40.0, "range": 0.0, "dmg": 0.0, "reload": 1.0, "r": 4.0, "air": 110.0, "turn": 2.6, "sight": 130.0, "text": "Carries a tank from the carrier to an island by air, and can bring it back."},
	"carrier": {"name": "Carrier", "hp": 3000.0, "speed": 17.0, "range": 130.0, "dmg": 26.0, "reload": 0.9, "r": 28.0, "sight": 300.0},
	"missile": {"name": "Cruise missile", "parts": 6.0, "fuel": 4.0, "time": 12.0, "hp": 60.0, "dmg": 320.0, "speed": 75.0, "range": 1300.0, "r": 2.0, "air": 1.0, "text": "One large hit, far away. Fire it from the weapons station or the map."},
	"robot": {"name": "Robot", "hp": 60.0, "speed": 7.0, "range": 0.0, "dmg": 0.0, "reload": 1.0, "r": 1.3, "sight": 60.0, "text": "Walks to the command building and takes the island."},
}

const KITS := {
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
			"text": "Shoots down drones and missiles. Weak against armour.",
			"vs": {"scout": 1.8, "striker": 1.8, "missile": 3.0, "tank": 0.6, "tower": 0.4, "carrier": 0.4},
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
			"text": "Shoots down drones and missiles. Weak against armour.",
			"vs": {"scout": 1.8, "striker": 1.8, "missile": 3.0, "tank": 0.6, "tower": 0.4, "carrier": 0.4},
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
			"text": "2 bombs. The drone must fly over the target.",
			"vs": {"tower": 1.2},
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
	"engine": {"name": "Engines", "text": "Speed of the ship"},
	"radar": {"name": "Radar", "text": "How far the ship can see"},
	"guns": {"name": "Weapons", "text": "Loading speed, and the guns that stop missiles"},
	"repair": {"name": "Repair", "text": "Repairs the hull and damaged systems"},
}

const BUILDINGS := {
	"pump": {"name": "Pump", "parts": 8.0, "time": 8.0, "hp": 200.0, "text": "Makes the resource of the island."},
	"factory": {"name": "Factory", "parts": 12.0, "time": 12.0, "hp": 340.0, "text": "Builds units on the island."},
	"tower": {"name": "Gun tower", "parts": 5.0, "time": 7.0, "hp": 260.0, "range": 68.0, "dmg": 15.0, "reload": 1.3, "text": "Shoots at enemy ships, tanks and drones."},
	"flak": {"name": "Anti-air gun", "parts": 5.0, "time": 7.0, "hp": 170.0, "range": 85.0, "dmg": 3.0, "reload": 0.35, "text": "Shoots down missiles and drones. It cannot hit ships or tanks."},
}

const ISLANDS := [{"id": "cinder", "name": "Cinder", "x": 440.0, "z": 512.0, "r": 87.0, "res": "fuel", "look": "cinder", "dock": 2.4, "guns": 0.0}, {"id": "saltmarsh", "name": "Saltmarsh", "x": 464.0, "z": 1176.0, "r": 98.0, "res": "food", "look": "saltmarsh", "dock": 3.7, "guns": 0.0}, {"id": "foundry", "name": "Foundry", "x": 744.0, "z": 848.0, "r": 103.0, "res": "parts", "look": "foundry", "dock": 3.1, "guns": 1.0}, {"id": "harrow", "name": "Harrow", "x": 800.0, "z": 280.0, "r": 87.0, "res": "parts", "look": "foundry", "dock": 2.6, "guns": 2.0}, {"id": "tern", "name": "Tern", "x": 896.0, "z": 1360.0, "r": 82.0, "res": "fuel", "look": "cinder", "dock": 3.9, "guns": 1.0}, {"id": "maren", "name": "Maren", "x": 1160.0, "z": 552.0, "r": 98.0, "res": "food", "look": "saltmarsh", "dock": 2.9, "guns": 2.0}, {"id": "anvil", "name": "Anvil", "x": 1232.0, "z": 1024.0, "r": 124.0, "res": "parts", "look": "foundry", "dock": 1.4, "guns": 3.0}, {"id": "skerry", "name": "Skerry", "x": 1544.0, "z": 256.0, "r": 79.0, "res": "fuel", "look": "cinder", "dock": 0.6, "guns": 1.0}, {"id": "lantern", "name": "Lantern", "x": 1616.0, "z": 1376.0, "r": 92.0, "res": "food", "look": "saltmarsh", "dock": 5.6, "guns": 1.0}, {"id": "blacktor", "name": "Black Tor", "x": 1664.0, "z": 768.0, "r": 100.0, "res": "fuel", "look": "kettle", "dock": 0.2, "guns": 2.0, "side": 1.0}, {"id": "redoubt", "name": "Redoubt", "x": 1984.0, "z": 408.0, "r": 98.0, "res": "parts", "look": "kettle", "dock": 1.3, "guns": 1.0, "side": 1.0}, {"id": "kettle", "name": "Kettle", "x": 2064.0, "z": 1104.0, "r": 137.0, "res": "parts", "look": "kettle", "dock": 4.9, "guns": 4.0, "side": 1.0}]

const WEATHER := {
	"clear": {"name": "Clear", "sight": 1.0, "wind": 0.25, "cover": 0.2, "grey": 0.0, "dark": 0.0, "rain": 0.0, "haze": 1.0, "wave": 0.0, "fog": 12175052.0},
	"cloud": {"name": "Cloudy", "sight": 1.0, "wind": 0.4, "cover": 0.75, "grey": 0.6, "dark": 0.25, "rain": 0.0, "haze": 0.9, "wave": 0.15, "fog": 10727350.0},
	"rain": {"name": "Rain", "sight": 0.85, "wind": 0.6, "cover": 1.0, "grey": 0.95, "dark": 0.55, "rain": 0.6, "haze": 0.62, "wave": 0.45, "fog": 8885404.0},
	"storm": {"name": "Storm", "sight": 0.7, "wind": 1.0, "cover": 1.0, "grey": 1.0, "dark": 1.0, "rain": 1.0, "haze": 0.5, "wave": 1.0, "fog": 6714494.0},
	"fog": {"name": "Fog", "sight": 0.6, "wind": 0.1, "cover": 0.6, "grey": 1.0, "dark": 0.3, "rain": 0.0, "haze": 0.29, "wave": 0.0, "fog": 11121591.0},
}


static func dist(ax: float, az: float, bx: float, bz: float) -> float:
	return sqrt((ax - bx) * (ax - bx) + (az - bz) * (az - bz))


## Smallest signed difference from angle a to angle b.
static func turn_diff(a: float, b: float) -> float:
	return wrapf(b - a, -PI, PI)


static func turn_to(a: float, b: float, step: float) -> float:
	return a + clampf(turn_diff(a, b), -step, step)


## Distance from the middle of the island to its coast, in the direction th.
static func shore(is_x: float, is_z: float, r: float, th: float) -> float:
	var s := is_x * 0.7 + is_z
	return r * (1.0 + 0.09 * sin(2.0 * th + s) + 0.06 * sin(3.0 * th + s * 1.7) + 0.035 * sin(5.0 * th + s * 2.3))


## More than 0: the point is on land. The value is the distance to the coast.
static func land_depth(is_x: float, is_z: float, r: float, x: float, z: float) -> float:
	return shore(is_x, is_z, r, atan2(z - is_z, x - is_x)) - dist(x, z, is_x, is_z)
