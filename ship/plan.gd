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
const SHAFT := 5.95 ## only a landing of the stairs, between hold and main deck
const BED := 0.55 ## height of a mattress
const SEAT := 0.46

## id -> {name, y: floor, h: height of the room (0 = open sky or open sides), r: floor as Rect2(x, z, along x, along z)}
const ROOMS := {
	"bridge": {"name": "Bridge", "y": BRIDGE, "h": 3.2, "r": Rect2(-44.5, -6, 16, 12)},
	"radar": {"name": "Radar room", "y": RADAR, "h": 2.7, "r": Rect2(-44, -10, 13, 9.8)},
	"captain": {"name": "Captain", "y": RADAR, "h": 2.7, "r": Rect2(-44, 0.2, 13, 9.8)},
	"cabins": {"name": "Cabins", "y": FLIGHT, "h": 2.7, "r": Rect2(-44, -10.4, 13, 20.8)},
	"mess": {"name": "Mess", "y": MESS, "h": 2.7, "r": Rect2(-44, -10.4, 13, 20.8)},
	"sick_bay": {"name": "Port room", "y": MAIN, "h": 2.7, "r": Rect2(-44, -10.4, 13, 9.2)},
	"workshop": {"name": "Starboard room", "y": MAIN, "h": 2.7, "r": Rect2(-44, 1.2, 13, 9.2)},
	"passage": {"name": "", "y": MAIN, "h": 2.7, "r": Rect2(-44, -1.2, 13, 2.4)},
	"main_deck": {"name": "Main deck", "y": MAIN, "h": 0.0, "r": Rect2(-31, -11, 51.4, 22)}, ## under the flight deck, open at the sides. It ends at the front stairs
	"flight_deck": {"name": "Flight deck", "y": FLIGHT, "h": 0.0, "r": Rect2(-31, -15, 53, 30)},
	"flight_front": {"name": "Flight deck", "y": FLIGHT, "h": 0.0, "r": Rect2(22, -11, 9, 22)},
	"bow": {"name": "Bow", "y": BOW, "h": 0.0, "r": Rect2(24.6, -10, 9.4, 20)},
	"bow_front": {"name": "Bow", "y": BOW, "h": 0.0, "r": Rect2(34, -5.6, 10, 11.2)},
	"dock": {"name": "Dock", "y": HOLD, "h": 6.4, "r": Rect2(-27, -10.4, 19, 20.8)},
	"hangar": {"name": "Hangar", "y": HOLD, "h": 6.4, "r": Rect2(-8, -10.4, 20, 20.8)}, ## no wall between dock and hangar
	"barracks": {"name": "Barracks", "y": HOLD, "h": 2.9, "r": Rect2(13, -9.4, 7.5, 18.8)},
	"gun_room": {"name": "Gun room", "y": GUNS, "h": 3.6, "r": Rect2(25, -5.6, 12, 11.2)},
	"engine_room": {"name": "Engine room", "y": ENGINE, "h": 7.4, "r": Rect2(-44, -8.2, 15, 16.4)},
	"stairs": {"name": "Stairs", "y": ENGINE, "h": 26.0, "r": Rect2(-50.5, -4, 6, 8)}, ## all floors from the engine room to the bridge
	"front_stairs": {"name": "Stairs", "y": HOLD, "h": 12.2, "r": Rect2(20.5, -3.6, 4, 7.2)}, ## hold, gun room, main deck, bow
}

## Points for people who walk: id -> place on the floor. The names say the room first. up_...: the turns of the stairs, from the lower floor.
const POINTS := {
	"bridge": Vector3(-41.5, BRIDGE, 2.6), "bridge_door": Vector3(-43.8, BRIDGE, 2.6), "bridge_front": Vector3(-32.0, BRIDGE, 2.0),
	"st_bridge": Vector3(-45.4, BRIDGE, 2.6), "st_radar": Vector3(-45.4, RADAR, 2.6), "st_flight": Vector3(-45.4, FLIGHT, 2.6), "st_mess": Vector3(-45.4, MESS, 2.6),
	"st_main": Vector3(-45.4, MAIN, 0.0), "st_shaft": Vector3(-45.4, SHAFT, 0.0), "st_hold": Vector3(-45.4, HOLD, 2.6), "st_engine": Vector3(-45.4, ENGINE, 2.6),
	"up_engine_1": Vector3(-46.0, ENGINE, 2.9), "up_engine_2": Vector3(-49.5, 0.2, 2.9), "up_engine_3": Vector3(-49.5, 0.2, -2.9), "up_engine_4": Vector3(-46.0, HOLD, -2.9),
	"up_hold_1": Vector3(-46.0, HOLD, 2.9), "up_hold_2": Vector3(-49.5, 4.175, 2.9), "up_hold_3": Vector3(-49.5, 4.175, -2.9), "up_hold_4": Vector3(-46.0, SHAFT, -2.9),
	"up_shaft_1": Vector3(-46.0, SHAFT, 2.9), "up_shaft_2": Vector3(-49.5, 7.725, 2.9), "up_shaft_3": Vector3(-49.5, 7.725, -2.9), "up_shaft_4": Vector3(-46.0, MAIN, -2.9),
	"up_main_1": Vector3(-46.0, MAIN, 2.9), "up_main_2": Vector3(-49.5, 11, 2.9), "up_main_3": Vector3(-49.5, 11, -2.9), "up_main_4": Vector3(-46.0, MESS, -2.9),
	"up_mess_1": Vector3(-46.0, MESS, 2.9), "up_mess_2": Vector3(-49.5, 14, 2.9), "up_mess_3": Vector3(-49.5, 14, -2.9), "up_mess_4": Vector3(-46.0, FLIGHT, -2.9),
	"up_flight_1": Vector3(-46.0, FLIGHT, 2.9), "up_flight_2": Vector3(-49.5, 16.95, 2.9), "up_flight_3": Vector3(-49.5, 16.95, -2.9), "up_flight_4": Vector3(-46.0, RADAR, -2.9),
	"up_radar_1": Vector3(-46.0, RADAR, 2.9), "up_radar_2": Vector3(-49.5, 19.9, 2.9), "up_radar_3": Vector3(-49.5, 19.9, -2.9), "up_radar_4": Vector3(-46.0, BRIDGE, -2.9),
	"radar_door": Vector3(-45.4, RADAR, -2.0), "radar": Vector3(-42.5, RADAR, -2.0), "captain": Vector3(-42.5, RADAR, 2.6), "cabins": Vector3(-38, FLIGHT, 2.6), "mess": Vector3(-38, MESS, 2.6),
	"cabins_door": Vector3(-32, FLIGHT, 6.0), "cabins_out": Vector3(-30.2, FLIGHT, 6.0), "flight_back": Vector3(-29.5, FLIGHT, 9.8), "flight_mid": Vector3(0, FLIGHT, 9.8), "flight_front": Vector3(24, FLIGHT, 8.6), "flight_tip": Vector3(30, FLIGHT, 7.5),
	"passage": Vector3(-38, MAIN, 0), "sick_bay": Vector3(-38, MAIN, -3), "workshop": Vector3(-38, MAIN, 3), "main_back": Vector3(-29.5, MAIN, 0), "main_mid": Vector3(-4, MAIN, 0), "main_front": Vector3(18.0, MAIN, 0), "main_door": Vector3(19.4, MAIN, 2.95),
	"engine_room": Vector3(-42.5, ENGINE, 2.6), "dock": Vector3(-25.5, HOLD, 2.6), "hangar": Vector3(0, HOLD, 2.6), "hangar_front": Vector3(10.8, HOLD, 0), "barracks": Vector3(16, HOLD, 0), "barracks_door": Vector3(19.4, HOLD, 2.95),
	"fr_hold": Vector3(21.3, HOLD, 2.62), "up_guns": Vector3(21.3, GUNS, -2.62), "fr_guns": Vector3(23.7, GUNS, -2.62), "up_main": Vector3(23.7, MAIN, 2.62), "fr_main": Vector3(21.3, MAIN, 2.62), "up_bow": Vector3(21.3, BOW, -2.62), "fr_bow": Vector3(23.7, BOW, -2.62),
	"gun_door": Vector3(25.9, GUNS, -2.95), "gun_room": Vector3(28, GUNS, 0), "bow_door": Vector3(25.6, BOW, -2.95), "bow": Vector3(28, BOW, 7), "bow_side": Vector3(34.5, BOW, 5.0), "bow_front": Vector3(42, BOW, 3.6),
	"open_low": Vector3(32.0, BOW, -4.45), "open_top": Vector3(32.0, FLIGHT, -8.75), "fr_flight": Vector3(30, FLIGHT, -9.3), ## the open stairs at the front end of the flight deck
}
## Two points with a straight way between them.
const LINKS := [
	["bridge", "bridge_door"], ["bridge", "bridge_front"], ["bridge_door", "st_bridge"],
	["st_engine", "up_engine_1"], ["up_engine_1", "up_engine_2"], ["up_engine_2", "up_engine_3"], ["up_engine_3", "up_engine_4"], ["up_engine_4", "st_hold"],
	["st_hold", "up_hold_1"], ["up_hold_1", "up_hold_2"], ["up_hold_2", "up_hold_3"], ["up_hold_3", "up_hold_4"], ["up_hold_4", "st_shaft"],
	["st_shaft", "up_shaft_1"], ["up_shaft_1", "up_shaft_2"], ["up_shaft_2", "up_shaft_3"], ["up_shaft_3", "up_shaft_4"], ["up_shaft_4", "st_main"],
	["st_main", "up_main_1"], ["up_main_1", "up_main_2"], ["up_main_2", "up_main_3"], ["up_main_3", "up_main_4"], ["up_main_4", "st_mess"],
	["st_mess", "up_mess_1"], ["up_mess_1", "up_mess_2"], ["up_mess_2", "up_mess_3"], ["up_mess_3", "up_mess_4"], ["up_mess_4", "st_flight"],
	["st_flight", "up_flight_1"], ["up_flight_1", "up_flight_2"], ["up_flight_2", "up_flight_3"], ["up_flight_3", "up_flight_4"], ["up_flight_4", "st_radar"],
	["st_radar", "up_radar_1"], ["up_radar_1", "up_radar_2"], ["up_radar_2", "up_radar_3"], ["up_radar_3", "up_radar_4"], ["up_radar_4", "st_bridge"],
	["st_radar", "radar_door"], ["radar_door", "radar"], ["st_radar", "captain"], ["st_flight", "cabins"], ["cabins", "cabins_door"], ["cabins_door", "cabins_out"], ["cabins_out", "flight_back"],
	["flight_back", "flight_mid"], ["flight_mid", "flight_front"], ["flight_front", "flight_tip"], ["flight_tip", "fr_flight"],
	["st_mess", "mess"], ["st_main", "passage"], ["passage", "sick_bay"], ["passage", "workshop"], ["passage", "main_back"], ["main_back", "main_mid"], ["main_mid", "main_front"], ["main_front", "main_door"], ["main_door", "fr_main"],
	["st_hold", "dock"], ["st_engine", "engine_room"], ["dock", "hangar"], ["hangar", "hangar_front"], ["hangar_front", "barracks"], ["barracks", "barracks_door"], ["barracks_door", "fr_hold"],
	["fr_hold", "up_guns"], ["up_guns", "fr_guns"], ["fr_guns", "up_main"], ["up_main", "fr_main"], ["fr_main", "up_bow"], ["up_bow", "fr_bow"], ["fr_guns", "gun_door"], ["gun_door", "gun_room"],
	["fr_bow", "bow_door"], ["bow_door", "bow"], ["bow", "bow_side"], ["bow_side", "bow_front"], ["bow_door", "open_low"], ["open_low", "open_top"], ["open_top", "fr_flight"],
]
## The places of CrewRules (and mess, captain, workshop) -> the point where people come in, and the work places in it: [x, z, heading, what]
## what: stand, sit, lie, work (hands at a machine), look (out of a window). Lie: the heading goes from the feet to the head.
## From the point to each work place there is a straight free way, and a bed or a seat can be reached from it.
const PLACES := {
	"bridge": {"in": "bridge", "posts": [[-31.5, -4.0, 0.0, "work"], [-31.5, 4.4, 0.0, "look"], [-36.0, 3.0, PI, "stand"], [-40.9, -3.4, -PI / 2, "stand"]]},
	"engine_room": {"in": "engine_room", "posts": [[-38.5, -3.5, -PI / 2, "work"], [-33, -3.5, -PI / 2, "work"], [-40, 4.7, PI / 2, "work"], [-34, 4.7, PI / 2, "stand"], [-30.5, 0.6, 0.0, "work"], [-37, 0.5, 0.0, "stand"]]},
	"gun_room": {"in": "gun_room", "posts": [[30, -3.6, 0.0, "work"], [30, 3.6, 0.0, "work"], [33.3, -2.2, 0.0, "stand"], [33.3, 2.2, 0.0, "stand"]]},
	"radar": {"in": "radar", "posts": [[-36, -8, -PI / 2, "sit"], [-39, -8, -PI / 2, "sit"], [-33, -6, 0.0, "sit"], [-36.3, -2.6, PI / 2, "stand"]]},
	"hangar": {"in": "hangar", "posts": [[-5, -8.6, -PI / 2, "work"], [9, -8.6, -PI / 2, "work"], [-6.4, -3.0, -PI / 2, "work"], [-4, 4.6, PI / 2, "work"], [4.5, 4.6, PI / 2, "work"], [10.4, 5.4, PI, "stand"]]},
	"deck": {"in": "flight_mid", "posts": [[-14, 10.6, PI / 2, "stand"], [-3, -4, -PI / 2, "work"], [6, -4, -PI / 2, "work"], [16, 10.4, 0.0, "stand"], [-22, -3, -PI / 2, "stand"], [26, -8, 0.0, "look"]]},
	"sick_bay": {"in": "sick_bay", "posts": [[-41.6, -3.5, -PI / 2, "stand"], [-33.8, -3.5, -PI / 2, "stand"]]}, ## free in all states. With furniture: ShipFit.posts()
	"cabins": {"in": "cabins", "posts": [[-42, -8.8, 0.0, "lie"], [-38.5, -8.8, 0.0, "lie"], [-35, -8.8, 0.0, "lie"], [-42.6, -5, 0.0, "lie"], [-34.6, -4.6, 0.0, "sit"], [-32.6, -4.6, PI, "sit"], [-42, 8.8, 0.0, "lie"], [-38.5, 8.8, 0.0, "lie"], [-35, 8.8, 0.0, "sit"], [-33, 0, PI, "stand"]]},
	"dock": {"in": "dock", "posts": [[-21, 4.6, PI / 2, "stand"], [-13.5, 4.6, PI / 2, "work"], [-22, -3.4, -PI / 2, "stand"], [-13, -3.4, -PI / 2, "stand"], [-17.5, -3.4, -PI / 2, "work"], [-9.5, -1.5, PI, "stand"]]},
	"barracks": {"in": "barracks", "posts": [[14.5, -7.6, 0.0, "lie"], [18.5, -7.6, 0.0, "sit"], [14.5, 7.6, 0.0, "lie"], [18.5, 7.6, 0.0, "sit"], [14.4, -3.4, PI, "work"], [15.4, 3.6, PI, "stand"]]},
	"mess": {"in": "mess", "posts": [[-39, -8.6, -PI / 2, "work"], [-36.9, -8.6, -PI / 2, "work"], [-40, 4.3, PI / 2, "eat"], [-37, 4.3, PI / 2, "eat"], [-42.2, -1.5, -PI / 2, "eat"], [-40.6, -1.5, -PI / 2, "eat"], [-33.4, -0.8, 0.0, "stand"]]},
	"main_deck": {"in": "main_mid", "posts": [[-10.0, -3.4, -PI / 2, "stand"], [8.6, -3.0, -PI / 2, "stand"], [-9.0, 3.2, PI / 2, "stand"], [4.0, 3.2, PI / 2, "stand"]]},
	"bow": {"in": "bow", "posts": [[30.6, 4.5, 0.0, "stand"], [31.4, 5.6, 0.0, "stand"], [28.4, 4.4, 0.0, "look"]]},
	"captain": {"in": "captain", "posts": [[-34.9, 4.6, PI / 2, "sit"], [-37, 8.9, PI / 2, "look"]]},
	"workshop": {"in": "workshop", "posts": [[-33.4, 3.5, PI / 2, "stand"], [-41.2, 3.5, PI / 2, "stand"]]},
}

## The doors: [room, room, floor, "x" or "z": the way through it, from, to, middle on the other axis, width]. from to: the thickness of the wall.
const DOORS := [
	["stairs", "bridge", BRIDGE, "x", -44.5, -44.5, 2.6, 1.2],
	["stairs", "radar", RADAR, "x", -44.5, -44.0, -2.0, 1.1], ["stairs", "captain", RADAR, "x", -44.5, -44.0, 2.6, 1.1],
	["stairs", "cabins", FLIGHT, "x", -44.5, -44.0, 2.6, 1.2], ["stairs", "mess", MESS, "x", -44.5, -44.0, 2.6, 1.2], ["stairs", "passage", MAIN, "x", -44.5, -44.0, 0.0, 1.2],
	["stairs", "engine_room", HOLD, "x", -44.5, -44.0, 2.6, 1.2], ["stairs", "engine_room", ENGINE, "x", -44.5, -44.0, 2.6, 1.2],
	["passage", "sick_bay", MAIN, "z", -1.2, -1.2, -38.0, 1.3], ["passage", "workshop", MAIN, "z", 1.2, 1.2, -38.0, 1.3], ["passage", "main_deck", MAIN, "x", -31.0, -31.0, 0.0, 1.3],
	["cabins", "flight_deck", FLIGHT, "x", -31.0, -31.0, 6.0, 1.3], ["engine_room", "dock", HOLD, "x", -29.0, -27.0, 2.6, 1.3],
	["hangar", "barracks", HOLD, "x", 12.0, 13.0, 0.0, 1.4], ["barracks", "front_stairs", HOLD, "x", 20.5, 20.5, 2.95, 1.1],
	["front_stairs", "gun_room", GUNS, "x", 24.5, 25.0, -2.95, 1.1], ["main_deck", "front_stairs", MAIN, "x", 20.4, 20.5, 2.95, 1.1], ["front_stairs", "bow", BOW, "x", 24.5, 24.6, -2.95, 1.1],
]
const DOOR_H := 2.05
## Floors that go on without a wall: [room, room, x, z0, z1]
const JOINS := [["dock", "hangar", -8.0, -10.4, 10.4], ["flight_deck", "flight_front", 22.0, -11.0, 11.0], ["bow", "bow_front", 34.0, -5.6, 5.6]]
## A second floor in a room: [room, floor, r]. The bridge of steel in the engine room goes from the stairs to the dock.
const EXTRA := [["engine_room", HOLD, Rect2(-44, 1.9, 15, 1.4)]]
## Stairs: [room, "x" or "z": the way up, from, to (first the low end), floor below, floor above, side 0, side 1]
const FLIGHTS := [
	["stairs", "x", -46.2, -49.2, ENGINE, 0.2, 2.1, 3.9], ["stairs", "x", -49.2, -46.2, 0.2, HOLD, -3.9, -2.1],
	["stairs", "x", -46.2, -49.2, HOLD, 4.175, 2.1, 3.9], ["stairs", "x", -49.2, -46.2, 4.175, SHAFT, -3.9, -2.1],
	["stairs", "x", -46.2, -49.2, SHAFT, 7.725, 2.1, 3.9], ["stairs", "x", -49.2, -46.2, 7.725, MAIN, -3.9, -2.1],
	["stairs", "x", -46.2, -49.2, MAIN, 11, 2.1, 3.9], ["stairs", "x", -49.2, -46.2, 11, MESS, -3.9, -2.1],
	["stairs", "x", -46.2, -49.2, MESS, 14, 2.1, 3.9], ["stairs", "x", -49.2, -46.2, 14, FLIGHT, -3.9, -2.1],
	["stairs", "x", -46.2, -49.2, FLIGHT, 16.95, 2.1, 3.9], ["stairs", "x", -49.2, -46.2, 16.95, RADAR, -3.9, -2.1],
	["stairs", "x", -46.2, -49.2, RADAR, 19.9, 2.1, 3.9], ["stairs", "x", -49.2, -46.2, 19.9, BRIDGE, -3.9, -2.1],
	["front_stairs", "z", 2.3, -2.3, HOLD, GUNS, 20.5, 22.1], ["front_stairs", "z", -2.3, 2.3, GUNS, MAIN, 22.9, 24.5], ["front_stairs", "z", 2.3, -2.3, MAIN, BOW, 20.5, 22.1],
	["bow", "z", -4.6, -8.6, BOW, FLIGHT, 31.3, 32.7],
]
## The landings of the stairs: [room, floor, r]
const LANDINGS := [
	["stairs", ENGINE, Rect2(-46.2, -4, 1.7, 8)], ["stairs", 0.2, Rect2(-50.5, -4, 1.3, 8)],
	["stairs", HOLD, Rect2(-46.2, -4, 1.7, 8)], ["stairs", 4.175, Rect2(-50.5, -4, 1.3, 8)],
	["stairs", SHAFT, Rect2(-46.2, -4, 1.7, 8)], ["stairs", 7.725, Rect2(-50.5, -4, 1.3, 8)],
	["stairs", MAIN, Rect2(-46.2, -4, 1.7, 8)], ["stairs", 11, Rect2(-50.5, -4, 1.3, 8)],
	["stairs", MESS, Rect2(-46.2, -4, 1.7, 8)], ["stairs", 14, Rect2(-50.5, -4, 1.3, 8)],
	["stairs", FLIGHT, Rect2(-46.2, -4, 1.7, 8)], ["stairs", 16.95, Rect2(-50.5, -4, 1.3, 8)],
	["stairs", RADAR, Rect2(-46.2, -4, 1.7, 8)], ["stairs", 19.9, Rect2(-50.5, -4, 1.3, 8)],
	["stairs", BRIDGE, Rect2(-46.2, -4, 1.7, 8)],
	["front_stairs", HOLD, Rect2(20.5, 2.3, 4, 1.3)], ["front_stairs", GUNS, Rect2(20.5, -3.6, 4, 1.3)], ["front_stairs", MAIN, Rect2(20.5, 2.3, 4, 1.3)], ["front_stairs", BOW, Rect2(20.5, -3.6, 4, 1.3)],
	["bow", FLIGHT, Rect2(30.4, -10, 2.3, 1.4)],
]
## Things on the open decks that nobody can walk through: room -> rects
const DECK_SOLID := {
	"main_deck": [
		Rect2(-29.6, -9.85, 6, 2.5), Rect2(-22.4, -9.85, 6, 2.5), Rect2(14, -9.85, 6, 2.5), Rect2(-27.8, 7.35, 6, 2.5), Rect2(-5.6, 7.35, 6, 2.5), Rect2(11.4, 7.35, 6, 2.5), # containers
		Rect2(-15.6, -9.85, 12, 2.5), Rect2(-21, 7.35, 12, 2.5), Rect2(0.6, -9.85, 12.8, 2.5), Rect2(1, 7.35, 9.6, 2.5), # the bays of ShipSlots, in every state
		Rect2(-22.3, -5.8, 2.6, 2.4), Rect2(-14.2, 4.2, 2.4, 1.6), Rect2(-8.5, -5.9, 4, 1.4), Rect2(-0.5, 4.3, 1.8, 1.8), Rect2(5.7, -5.9, 1.8, 1.8), Rect2(8, 4.1, 3.2, 1.8), Rect2(16.3, 4, 2.6, 2.4), Rect2(12.4, -5.8, 3.6, 1.6), Rect2(-29.9, -6.5, 1.8, 2.2), Rect2(-30, 3.7, 1.6, 1.8), # CargoShip.THINGS
	],
	"flight_deck": [
		Rect2(-19.7, -15, 3.4, 0.6), Rect2(20.3, 14.4, 3.4, 0.6), # the feet of the cranes
		Rect2(4.1, 11.8, 7, 2.8), Rect2(-21.1, 12.2, 3, 1.6), Rect2(-14.3, 12.3, 2.6, 2.2), Rect2(-8.4, 12.6, 3.6, 1.6), Rect2(-2.2, 12.9, 2.4, 1.6), Rect2(12.7, 13.55, 2.6, 0.9), Rect2(-30.6, -14.7, 1.6, 3), Rect2(-30.6, 11.7, 1.6, 3), # CargoShip.THINGS
	],
	"bow": [Rect2(33.3, -9.1, 0.7, 3.4), Rect2(33.1, -3.7, 0.9, 7.4), Rect2(31.2, -10, 0.1, 5.4), Rect2(32.7, -10, 0.1, 5.4), Rect2(32.9, 6.4, 0.8, 1.0), Rect2(28.7, -6.8, 1.8, 2.4), Rect2(25.8, -9.4, 2.4, 2.4), Rect2(29.3, 9.3, 1.4, 0.6), Rect2(31.7, 7.8, 1.4, 1.6)], ## deck gun, sides of the open stairs, gun console, CargoShip.THINGS
	"bow_front": [Rect2(34, -3.7, 6.7, 7.4), Rect2(43.3, -1.1, 0.7, 2.2), Rect2(40.8, -5.5, 1.4, 0.6), Rect2(41.9, 5.3, 1.4, 0.3)],
}
## Consoles outside of the bridge: [room, station, x, z, heading]. The player stands there and looks at the screen, 0.9 m in front of the eyes.
const CONSOLES := [
	["engine_room", "engine", -30.4, -2.0, 0.0], ["hangar", "hangar", 10.7, -3.0, 0.0], ["gun_room", "weapons", 27.2, 4.2, PI / 2], ["bow", "weapons", 32.3, 6.9, 0.0],
	["captain", "crew", -32.15, 1.5, 0.0], ["mess", "crew", -32.0, 1.4, 0.0], ["radar", "map", -38.2, -2.5, PI / 2],
	["captain", "ship", -32.15, 4.1, 0.0], ["workshop", "ship", -33.1, 2.5, -PI / 2], ["sick_bay", "ship", -41.9, -2.5, PI / 2], ## the last two: only where the workshop stands, see ShipFit.has_console()
]
## Where the units inside the ship stand: [type, x, floor, z, heading]
const PARKING := [["gunboat", -17.8, -0.75, -6.8, 0.0], ["tank", -21.5, HOLD, 7.6, 0.0], ["tank", -13.5, HOLD, 7.6, 0.0], ["tank", -4.0, HOLD, 7.6, 0.0], ["tank", 4.5, HOLD, 7.6, 0.0]]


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


## The room at this place. y: height of the feet.
static func room_at(p: Vector3) -> String:
	for id: String in ROOMS:
		var room: Dictionary = ROOMS[id]
		var top: float = room.y + (room.h if room.h > 0.0 else 2.8)
		if p.y > room.y - 0.4 and p.y < top and room.r.has_point(Vector2(p.x, p.z)):
			return id
	return ""


## Not under the open sky, and not on a deck with open sides.
static func closed(id: String) -> bool:
	return ROOMS.has(id) and ROOMS[id].h > 0.0


## Large parts of the ship that nobody can look through: from corner, to corner
const WALLS := [
	[Vector3(-50.5, ENGINE, -4), Vector3(-44.5, BRIDGE + 3.2, 4)], # the tower of the stairs
	[Vector3(-44.6, BRIDGE, -6), Vector3(-44.4, BRIDGE + 3.2, 6)], # the back wall of the bridge
	[Vector3(-44, MAIN, -10.4), Vector3(-31, BRIDGE - 0.3, 10.4)], # the house
	[Vector3(-31, FLIGHT - 0.5, -15), Vector3(31, FLIGHT - 0.1, 15)], # the flight deck
	[Vector3(23.9, HOLD, -11), Vector3(34, BOW - 0.1, 11)], # the step up to the bow
]


## Does the ship hide the place b from an eye at a? Both in the ship. refit: the equipment in the bays counts too, or null.
static func blocks(a: Vector3, b: Vector3, refit: ShipRefit) -> bool:
	for w: Array in WALLS:
		if _between(AABB(w[0], w[1] - w[0]), a, b):
			return true
	if refit != null:
		for id: String in ["aft_port", "aft_star", "fore_port", "fore_star"]:
			if refit.slots[id].state != "empty" and _between(ShipSlots.aabb(id), a, b):
				return true
	return false


static func _between(box: AABB, a: Vector3, b: Vector3) -> bool:
	return not box.has_point(a) and box.intersects_segment(a, b) != null
