class_name ShipFit
extends RefCounted
## What stands in the places of the ship now, for all who need to see it: the rooms, the walking, the people and their words.
## A look is a short text: "empty", "junk 0", "locked", "build bunks 2" (four steps), "ok bunks", "bad bunks" (damaged), "wreck bunks".
## ShipInside and ShipPeople call update(). Before the first call the ship is complete.

const ROOMS := {"sick_bay": "port_room", "workshop": "star_room", "engine_room": "engine"} ## room -> its place
const HOME := {"sick_bay": "sick_bay", "bunks": "sick_bay", "workshop": "workshop"} ## the room that the furniture was drawn for. In the other one it stands turned by 180 degrees
const MIDDLE := -37.5 ## x of the middle of both rooms: port and starboard are the same, turned around (MIDDLE, 0)
const STEPS := 4
const BAD := 50.0 ## less health than this shows
const CARE := [5, 9] ## finished places for the second and the third step of the ship

## The work places in the left room and the right room, in the coordinates of HOME. See ShipPlan.PLACES
const POSTS := {
	"sick_bay": [[-42, -8.6, 0.0, "lie"], [-39.4, -8.6, 0.0, "lie"], [-36.8, -8.6, 0.0, "lie"], [-34.2, -8.6, 0.0, "lie"], [-42, -4.4, 0.0, "lie"], [-34.2, -4.4, 0.0, "lie"]],
	"workshop": [[-41, 8.6, PI / 2, "work"], [-36, 8.6, PI / 2, "work"], [-32.6, 5, 0.0, "work"]],
	"bunks": [[-42.6, -9.25, PI / 2, "lie"], [-40.1, -9.25, PI / 2, "lie"], [-35.1, -9.25, PI / 2, "lie"], [-32.55, -5.4, PI, "lie"], [-32.55, -8.6, PI, "lie"], [-37.0, -4.72, -PI / 2, "sit"], [-38.2, -4.72, -PI / 2, "sit"], [-40.2, -4.2, 0.0, "stand"]],
	"": [[-41.6, -3.5, -PI / 2, "stand"], [-33.8, -3.5, -PI / 2, "stand"]],
}
## Where the engineers stand in these rooms while they work on them
const SITES := {
	"room": [[-42.0, -3.45, -PI / 2], [-38.9, -3.5, -PI / 2], [-33.6, -3.45, -PI / 2], [-36.3, -3.5, -PI / 2]],
	"engine": [[-38.9, -3.75, -PI / 2], [-33.4, -3.75, -PI / 2], [-35.4, -3.75, -PI / 2], [-40.4, -3.75, -PI / 2]],
}

static var looks := _full() ## id of a place -> its look
static var care := 1 ## 0 = the wreck of the first days, 1 = an old ship, 2 = a home
static var version := 0 ## changes with the looks
static var news := {} ## the last thing that was finished or lost: {about: "built" or "lost", item, t}
static var _of: ShipRefit


static func _full() -> Dictionary:
	var out := {}
	for id: String in ShipSlots.AT:
		out[id] = "ok " + RefitRules.OLD_WAR[id] if RefitRules.OLD_WAR.has(id) else "empty"
	return out


static func update(s: Sim) -> void:
	var r: ShipRefit = s.sides[0].refit if s != null else null
	var now := {}
	if r == null:
		now = _full()
	else:
		for id: String in r.slots:
			now[id] = look(r, id)
	if r != _of:
		_of = r
		news = {}
	elif r != null and now != looks:
		for id: String in now:
			var item := item_of(now[id])
			if state_of(now[id]) == "ok" and state_of(looks.get(id, "")) in ["build", "wreck"] and item_of(looks[id]) == item: # not a replacement that was cancelled
				news = {"about": "built", "item": item, "t": s.t}
			elif state_of(now[id]) == "wreck" and state_of(looks.get(id, "")) in ["ok", "bad"]:
				news = {"about": "lost", "item": item, "t": s.t}
	var full := now.values().filter(func(l: String) -> bool: return state_of(l) in ["ok", "bad"]).size()
	var nice := 1 if r == null else 0 if full < CARE[0] else 1 if full < CARE[1] else 2
	if now != looks or nice != care:
		looks = now
		care = nice
		version += 1


static func look(r: ShipRefit, id: String) -> String:
	var one: Dictionary = r.slots[id]
	var done := -1.0
	var do := ""
	var item: String = one.item
	for job in r.queue:
		if job.slot == id:
			done = job.done
			do = job.do
			if do == "swap":
				item = job.item
	var step := clampi(int(done * STEPS), 0, STEPS - 1)
	match one.state:
		"build": return "build %s %d" % [one.item, step]
		"junk": return "junk %d" % int(do == "clear" and done > 0.5)
		"ok" when do == "swap" and done > 0.0: return "build %s %d" % [item, step] # the old thing is gone, the new one grows
		"ok": return ("bad " if one.hp < BAD else "ok ") + one.item
		"wreck": return "build %s %d" % [one.item, step] if do == "repair" and step > 1 else "wreck " + one.item
	return one.state


static func state_of(l: String) -> String:
	return l.get_slice(" ", 0)


static func item_of(l: String) -> String:
	return l.get_slice(" ", 1) if state_of(l) in ["build", "ok", "bad", "wreck"] else ""


## The text that says how a room of the ship looks now. The same text = the same model.
static func key(room: String) -> String:
	if room in ["sick_bay", "workshop"]:
		return looks[ROOMS[room]]
	if room == "engine_room":
		return "%s, %d" % [looks.engine, care]
	if room == "passage":
		return "%s, %s, %d" % [looks.port_room, looks.star_room, care]
	return "%d" % care if ShipPlan.closed(room) else "open" # never "": that is a model that nobody began


## The key of a room in ShipSolid.LIST
static func solid(room: String) -> String:
	if not ROOMS.has(room):
		return room
	var l: String = looks[ROOMS[room]]
	return room + ":" + {"locked": "junk 0"}.get(l, l.replace("bad ", "ok "))


## The door of this room is welded: nobody goes in.
static func shut(room: String) -> bool:
	return room in ["sick_bay", "workshop"] and looks[ROOMS[room]] == "locked"


## The furniture in this room works. ""= there is none.
static func furniture(room: String) -> String:
	var l: String = looks[ROOMS[room]]
	return item_of(l) if state_of(l) in ["ok", "bad"] else ""


## The room where this item works now, or "".
static func room_with(item: String) -> String:
	for room: String in ["sick_bay", "workshop"]:
		if furniture(room) == item:
			return room
	return ""


## Turns a place from the coordinates of one room into the other one: [x, z, heading, ...]
static func turned(q: Array) -> Array:
	var out := q.duplicate()
	out[0] = 2.0 * MIDDLE - q[0]
	out[1] = -q[1]
	out[2] = wrapf(q[2] + PI, -PI, PI)
	return out


## The work places of a place of CrewRules, as they are now.
static func posts(place: String) -> Array:
	if place not in ["sick_bay", "workshop"]:
		return ShipPlan.PLACES[place].posts
	var item := furniture(place)
	var list: Array = POSTS.get(item, POSTS[""])
	return list if place == HOME.get(item, "sick_bay") else list.map(turned)


## The name over the door, and for the player who comes in.
static func name_of(room: String) -> String:
	if room not in ["sick_bay", "workshop"]:
		return ShipPlan.ROOMS[room].name
	var item := furniture(room)
	return RefitRules.ITEMS[item].name if item != "" else RefitRules.SLOTS[ROOMS[room]].name


## Is this row of ShipPlan.CONSOLES there now? The building console of the workshop stands where the workshop stands.
static func has_console(c: Array) -> bool:
	return c[0] not in ["sick_bay", "workshop"] or furniture(c[0]) == "workshop"
