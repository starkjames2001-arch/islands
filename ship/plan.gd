class_name ShipPlan
extends RefCounted
## The plan of the ship of the player: decks, rooms, stairs, and the ways between them. Only data and pure functions.
## Coordinates of the ship, in metres: x to the bow, z to the right, y = 0 is the water. See docs/SHIP.md.

const HOLD := 2.4 ## heights of the floors
const GUNS := 5.5
const MAIN := 9.5
const BOW := 12.1
const MESS := 12.5
const FLIGHT := 15.5
const RADAR := 18.4
const BRIDGE := 21.4
const ENGINE := -2.0

## id -> {name, y: floor, h: height of the room (0 = open sky or open sides), r: floor as Rect2(x, z, along x, along z)}
const ROOMS := {
	"bridge": {"name": "Bridge", "y": BRIDGE, "h": 2.6, "r": Rect2(-44.5, -6, 16, 12)},
	"radar": {"name": "Radar room", "y": RADAR, "h": 2.7, "r": Rect2(-44, -10, 13, 9.8)},
	"captain": {"name": "Captain", "y": RADAR, "h": 2.7, "r": Rect2(-44, 0.2, 13, 9.8)},
	"cabins": {"name": "Cabins", "y": FLIGHT, "h": 2.7, "r": Rect2(-44, -10.4, 13, 20.8)},
	"mess": {"name": "Mess", "y": MESS, "h": 2.7, "r": Rect2(-44, -10.4, 13, 20.8)},
	"sick_bay": {"name": "Sick bay", "y": MAIN, "h": 2.7, "r": Rect2(-44, -10.4, 13, 9.2)},
	"workshop": {"name": "Workshop", "y": MAIN, "h": 2.7, "r": Rect2(-44, 1.2, 13, 9.2)},
	"passage": {"name": "", "y": MAIN, "h": 2.7, "r": Rect2(-44, -1.2, 13, 2.4)},
	"main_deck": {"name": "Main deck", "y": MAIN, "h": 0.0, "r": Rect2(-31, -11, 55, 22)}, ## under the flight deck, open at the sides
	"flight_deck": {"name": "Flight deck", "y": FLIGHT, "h": 0.0, "r": Rect2(-31, -15, 53, 30)},
	"flight_front": {"name": "Flight deck", "y": FLIGHT, "h": 0.0, "r": Rect2(22, -11, 9, 22)},
	"bow": {"name": "Bow", "y": BOW, "h": 0.0, "r": Rect2(24, -10, 10, 20)},
	"bow_front": {"name": "Bow", "y": BOW, "h": 0.0, "r": Rect2(34, -5.6, 10, 11.2)},
	"dock": {"name": "Dock", "y": HOLD, "h": 6.4, "r": Rect2(-27, -10.4, 19, 20.8)},
	"hangar": {"name": "Hangar", "y": HOLD, "h": 6.4, "r": Rect2(-8, -10.4, 20, 20.8)}, ## no wall between dock and hangar
	"barracks": {"name": "Barracks", "y": HOLD, "h": 2.9, "r": Rect2(13, -9.4, 7.5, 18.8)},
	"gun_room": {"name": "Gun room", "y": GUNS, "h": 3.6, "r": Rect2(25, -5.6, 12, 11.2)},
	"engine_room": {"name": "Engine room", "y": ENGINE, "h": 7.4, "r": Rect2(-44, -8.2, 15, 16.4)},
	"stairs": {"name": "Stairs", "y": ENGINE, "h": 26.0, "r": Rect2(-50.5, -4, 6, 8)}, ## all floors from the engine room to the bridge
	"front_stairs": {"name": "Stairs", "y": HOLD, "h": 13.0, "r": Rect2(20.5, -3, 4, 6)}, ## hold, gun room, main deck, bow, flight deck
}

## Points for people who walk: id -> place on the floor. The names say the room first.
const POINTS := {
	"bridge": Vector3(-41.5, BRIDGE, 2.6), "bridge_door": Vector3(-44.8, BRIDGE, 2.6), "bridge_front": Vector3(-32.0, BRIDGE, 2.0),
	"st_bridge": Vector3(-45.6, BRIDGE, 2.6), "st_radar": Vector3(-45.6, RADAR, 2.6), "st_flight": Vector3(-45.6, FLIGHT, 2.6), "st_mess": Vector3(-45.6, MESS, 2.6),
	"st_main": Vector3(-45.6, MAIN, 0.0), "st_hold": Vector3(-45.6, HOLD, 2.6), "st_engine": Vector3(-45.6, ENGINE, 2.6),
	"radar": Vector3(-42.5, RADAR, -2.0), "captain": Vector3(-42.5, RADAR, 2.0), "cabins": Vector3(-38, FLIGHT, 2.6), "mess": Vector3(-38, MESS, 2.6),
	"cabins_out": Vector3(-31.6, FLIGHT, 6.0), "flight_back": Vector3(-29.5, FLIGHT, 9.8), "flight_mid": Vector3(0, FLIGHT, 9.8), "flight_front": Vector3(24, FLIGHT, 8.6),
	"passage": Vector3(-38, MAIN, 0), "sick_bay": Vector3(-38, MAIN, -3), "workshop": Vector3(-38, MAIN, 3), "main_back": Vector3(-29.5, MAIN, 0), "main_mid": Vector3(-4, MAIN, 0), "main_front": Vector3(18.5, MAIN, 0),
	"engine_room": Vector3(-42.5, ENGINE, 2.6), "dock": Vector3(-25.5, HOLD, 2.6), "hangar": Vector3(0, HOLD, 2.6), "hangar_front": Vector3(11.5, HOLD, 0), "barracks": Vector3(16, HOLD, 0),
	"fr_hold": Vector3(21, HOLD, 0), "fr_guns": Vector3(24.2, GUNS, 0), "fr_main": Vector3(21, MAIN, 0), "fr_bow": Vector3(24.4, BOW, 2.2), "fr_flight": Vector3(22.5, FLIGHT, 2.2),
	"gun_room": Vector3(28, GUNS, 0), "bow": Vector3(28, BOW, 7), "bow_front": Vector3(41, BOW, 3.6),
}
## Two points with a straight way between them. Stairs: the builder of the stairs adds the points of each landing.
const LINKS := [
	["bridge", "bridge_door"], ["bridge", "bridge_front"], ["bridge_door", "st_bridge"], ["st_bridge", "st_radar"], ["st_radar", "st_flight"], ["st_flight", "st_mess"], ["st_mess", "st_main"], ["st_main", "st_hold"], ["st_hold", "st_engine"],
	["st_radar", "radar"], ["st_radar", "captain"], ["st_flight", "cabins"], ["cabins", "cabins_out"], ["cabins_out", "flight_back"], ["flight_back", "flight_mid"], ["flight_mid", "flight_front"], ["flight_front", "fr_flight"],
	["st_mess", "mess"], ["st_main", "passage"], ["passage", "sick_bay"], ["passage", "workshop"], ["passage", "main_back"], ["main_back", "main_mid"], ["main_mid", "main_front"], ["main_front", "fr_main"],
	["st_hold", "dock"], ["st_engine", "engine_room"], ["dock", "hangar"], ["hangar", "hangar_front"], ["hangar_front", "barracks"], ["barracks", "fr_hold"],
	["fr_hold", "fr_guns"], ["fr_guns", "fr_main"], ["fr_main", "fr_bow"], ["fr_bow", "fr_flight"], ["fr_guns", "gun_room"], ["fr_bow", "bow"], ["bow", "bow_front"],
]
## The places of CrewRules -> the point where people come in, and the work places in it: [x, z, heading, what]
## what: stand, sit, lie, work (hands at a machine), look (out of a window)
const PLACES := {
	"bridge": {"in": "bridge", "posts": [[-31.6, -4.0, 0.0, "work"], [-31.6, 4.4, 0.0, "look"], [-36.0, 3.0, PI, "stand"], [-40.0, -3.4, -PI / 2, "stand"]]},
	"engine_room": {"in": "engine_room", "posts": [[-40, -3.5, -PI / 2, "work"], [-34, -3.5, -PI / 2, "work"], [-40, 5.0, PI / 2, "work"], [-34, 5.0, PI / 2, "stand"], [-31, 0, 0.0, "work"], [-37, 0.5, 0.0, "stand"]]},
	"gun_room": {"in": "gun_room", "posts": [[30, -3.6, 0.0, "work"], [30, 3.6, 0.0, "work"], [33.5, -2.6, 0.0, "stand"], [33.5, 2.6, 0.0, "stand"]]},
	"radar": {"in": "radar", "posts": [[-36, -8, -PI / 2, "sit"], [-39, -8, -PI / 2, "sit"], [-33, -6, 0.0, "sit"], [-37, -4, -PI / 2, "stand"]]},
	"hangar": {"in": "hangar", "posts": [[-5, -7, -PI / 2, "work"], [2, -7, -PI / 2, "work"], [8, -6, 0.0, "work"], [-4, 6, PI / 2, "stand"], [4, 7, PI / 2, "work"], [9, 5, 0.0, "stand"]]},
	"deck": {"in": "flight_mid", "posts": [[-14, 10.6, PI / 2, "stand"], [-3, -4, -PI / 2, "work"], [6, -4, -PI / 2, "work"], [16, 10.4, 0.0, "stand"], [-22, -3, -PI / 2, "stand"], [26, -8, 0.0, "look"]]},
	"sick_bay": {"in": "sick_bay", "posts": [[-42, -8.6, 0.0, "lie"], [-39.4, -8.6, 0.0, "lie"], [-36.8, -8.6, 0.0, "lie"], [-34.2, -8.6, 0.0, "lie"], [-42, -4.4, 0.0, "lie"], [-34.2, -4.4, 0.0, "lie"]]},
	"cabins": {"in": "cabins", "posts": [[-42, -8.8, 0.0, "lie"], [-38.5, -8.8, 0.0, "lie"], [-35, -8.8, 0.0, "lie"], [-42, -5, 0.0, "lie"], [-38.5, -5, 0.0, "sit"], [-35, -5, 0.0, "sit"], [-42, 8.8, 0.0, "lie"], [-38.5, 8.8, 0.0, "lie"], [-35, 8.8, 0.0, "sit"], [-34, 0, PI, "stand"]]},
	"dock": {"in": "dock", "posts": [[-22, 8, PI / 2, "stand"], [-14, 8, PI / 2, "look"], [-22, -8, -PI / 2, "stand"], [-14, -8, -PI / 2, "stand"], [-18, 0, 0.0, "work"], [-11, 3, 0.0, "stand"]]},
	"barracks": {"in": "barracks", "posts": [[14.5, -7.6, 0.0, "lie"], [18.5, -7.6, 0.0, "sit"], [14.5, 7.6, 0.0, "lie"], [18.5, 7.6, 0.0, "sit"], [16, -3.4, PI / 2, "work"], [16, 3.4, -PI / 2, "stand"]]},
}


static var _next := {} ## point -> {goal: next point}


## The ids of the points on the shortest way, with both ends. Empty: there is no way.
static func way(from: String, to: String) -> PackedStringArray:
	if from == to:
		return PackedStringArray([from])
	if not _next.has(to):
		_next[to] = _flood(to)
	var out := PackedStringArray()
	var p := from
	while p != to:
		if not _next[to].has(p):
			return PackedStringArray()
		out.append(p)
		p = _next[to][p]
	out.append(to)
	return out


static func _flood(goal: String) -> Dictionary:
	var gap := {goal: 0.0}
	var after := {}
	var open := [goal]
	while not open.is_empty():
		open.sort_custom(func(a: String, b: String) -> bool: return gap[a] < gap[b])
		var p: String = open.pop_front()
		for l: Array in LINKS:
			if p not in l:
				continue
			var q: String = l[1] if l[0] == p else l[0]
			var d: float = gap[p] + POINTS[p].distance_to(POINTS[q])
			if d < gap.get(q, 1e9):
				gap[q] = d
				after[q] = p
				if q not in open:
					open.append(q)
	return after


## The rooms on this place. y: height of the feet.
static func room_at(p: Vector3) -> String:
	for id: String in ROOMS:
		var room: Dictionary = ROOMS[id]
		var top: float = room.y + (room.h if room.h > 0.0 else 2.8)
		if p.y > room.y - 0.4 and p.y < top and room.r.has_point(Vector2(p.x, p.z)):
			return id
	return ""
