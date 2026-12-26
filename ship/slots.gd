class_name ShipSlots
extends RefCounted
## Where the places of RefitRules.SLOTS are on the ship. Only data.

## room: id of ShipPlan.ROOMS. box: the space for the equipment [x, floor, z, along x, height, along z]. stand: where the player stands
## to choose, in front of the sign of the place: [x, z, heading to the place]. It is on the floor of the room;
## for the port room and the starboard room it is in the passage beside the door, because the door can be locked.
const AT := {
	"port_room": {"room": "sick_bay", "box": [-37.5, 9.5, -5.8, 13.0, 2.7, 9.2], "stand": [-39.4, -0.3, -PI / 2]},
	"star_room": {"room": "workshop", "box": [-37.5, 9.5, 5.8, 13.0, 2.7, 9.2], "stand": [-39.4, 0.3, PI / 2]},
	"aft_port": {"room": "main_deck", "box": [-9.6, 9.5, -8.6, 12.0, 4.4, 2.5], "stand": [-10.5, -6.6, -PI / 2]},
	"aft_star": {"room": "main_deck", "box": [-15.0, 9.5, 8.6, 12.0, 4.4, 2.5], "stand": [-16.0, 6.6, PI / 2]},
	"fore_port": {"room": "main_deck", "box": [7.0, 9.5, -8.6, 12.8, 4.4, 2.5], "stand": [9.5, -6.6, -PI / 2]},
	"fore_star": {"room": "main_deck", "box": [5.8, 9.5, 8.6, 9.6, 4.4, 2.5], "stand": [4.0, 6.6, PI / 2]},
	"engine": {"room": "engine_room", "box": [-37.3, -2.0, -6.25, 13.4, 3.9, 3.2], "stand": [-37.0, -2.9, -PI / 2]},
	"bow_gun": {"room": "bow", "box": [37.0, 12.1, 0.0, 8.0, 6.5, 8.0], "stand": [32.3, 1.5, 0.0]},
	"bow_mount": {"room": "bow", "box": [35.0, 12.1, -7.4, 3.4, 6.0, 3.4], "stand": [35.0, -4.7, -PI / 2]},
	"deck_mount": {"room": "flight_deck", "box": [7.6, 15.5, 13.2, 7.0, 6.5, 2.8], "stand": [7.6, 11.0, PI / 2]},
	"roof_mount": {"room": "bridge", "box": [-41.5, 25.2, 0.0, 4.0, 6.5, 13.6], "stand": [-42.6, -3.4, PI]},
	"hull": {"room": "dock", "box": [-2.0, -1.0, 0.0, 104.0, 12.5, 26.0], "stand": [-9.0, 4.6, PI / 2]},
}


## The part of the floor that the equipment of this place takes: x, z.
static func rect(id: String) -> Rect2:
	var b: Array = AT[id].box
	return Rect2(b[0] - b[3] / 2, b[2] - b[5] / 2, b[3], b[5])


static func aabb(id: String) -> AABB:
	var b: Array = AT[id].box
	return AABB(Vector3(b[0] - b[3] / 2, b[1], b[2] - b[5] / 2), Vector3(b[3], b[4], b[5]))
