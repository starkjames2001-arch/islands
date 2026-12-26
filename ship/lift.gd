class_name ShipLift
extends RefCounted
## The lift for the player: a door at each landing of both stairs, and from each door to every other one. Only data and pure functions.
## The crew takes the stairs: the times of the rules (ShipWays) do not know the lift. Screen: ui/lift.gd. Doors: ship/rooms/stairs.gd.

const REACH := 1.9 ## metres from the feet to the place in front of the door
const COST := 8.0 ## a ride counts like this many metres for the mark that shows the way
## [name, what else is there, point of ShipPlan, place in front of the door, heading to the door]. From the top to the bottom, first the house, then the front. The last one has no number key.
const STOPS := [
	["Bridge", "", "st_bridge", Vector3(-45.4, ShipPlan.BRIDGE, 0), PI],
	["Radar room", "Captain", "st_radar", Vector3(-45.4, ShipPlan.RADAR, 0), PI],
	["Cabins", "Flight deck", "st_flight", Vector3(-45.4, ShipPlan.FLIGHT, 0), PI],
	["Mess", "", "st_mess", Vector3(-45.4, ShipPlan.MESS, 0), PI],
	["Main deck", "Port room, starboard room", "st_main", Vector3(-45.4, ShipPlan.MAIN, 0), PI],
	["Dock", "", "st_hold", Vector3(-45.4, ShipPlan.HOLD, 0), PI],
	["Engine room", "", "st_engine", Vector3(-45.4, ShipPlan.ENGINE, 0), PI],
	["Hangar", "Barracks", "fr_hold", Vector3(22.5, ShipPlan.HOLD, 2.85), PI / 2],
	["Gun room", "", "up_guns", Vector3(22.5, ShipPlan.GUNS, -2.85), -PI / 2],
	["Bow", "Deck gun", "up_bow", Vector3(22.5, ShipPlan.BOW, -2.85), -PI / 2],
	["Main deck, front", "", "fr_main", Vector3(22.5, ShipPlan.MAIN, 2.85), PI / 2],
]

static var _best := {} ## point -> [stop, metres]


## The door that somebody stands at and looks at: the number of the stop, or -1.
static func facing(feet: Vector3, look: Vector2) -> int:
	for i in STOPS.size():
		var at: Vector3 = STOPS[i][3]
		var d := Vector2(at.x - feet.x, at.z - feet.z)
		if absf(at.y - feet.y) < 0.6 and d.length() < REACH and absf((d + Vector2.from_angle(STOPS[i][4]) * 1.2).angle_to(look)) < 0.75:
			return i
	return -1


## The heading of somebody who comes out: to the door of the room.
static func out(stop: int) -> float:
	return wrapf(STOPS[stop][4] + PI, -PI, PI)


## The stop with the shortest way to a point of the plan, and how far it is: [stop, metres]
static func best(point: String) -> Array:
	if not _best.has(point):
		var found := [-1, INF]
		for i in STOPS.size():
			var line := ShipWays.through(ShipPlan.way(STOPS[i][2], point))
			var far := 0.0
			for n in range(1, line.size()):
				far += line[n - 1].distance_to(line[n])
			if far < found[1]:
				found = [i, far]
		_best[point] = found
	return _best[point]


## Seconds for a ride. Longer for more floors, but never long.
static func seconds(from: int, to: int) -> float:
	return 0.7 + 0.03 * STOPS[from][3].distance_to(STOPS[to][3])
