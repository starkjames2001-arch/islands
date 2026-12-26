class_name TestShipWalk
extends RefCounted
## Walking on the ship: all ways of the plan are free, and nobody leaves the floors.

var t: Object


## Walks straight to a place, with small steps, as the player does with one key. Returns how far away it stops.
static func _go(p: Vector3, to: Vector3) -> Array:
	var still := 0
	var best := INF
	for i in 4000:
		var d := Vector2(to.x - p.x, to.z - p.z)
		if d.length() < 0.06 and absf(p.y - to.y) < 0.3:
			break
		p = ShipWalk.move(p, d.limit_length(0.05))
		if d.length() < best - 0.005:
			best = d.length()
			still = 0
		else:
			still += 1
			if still > 40:
				break
	return [Vector2(to.x - p.x, to.z - p.z).length() + absf(to.y - p.y), p]


func test_ship_points_stand_on_floors() -> void:
	for id: String in ShipPlan.POINTS:
		t.check(ShipWalk.clear(ShipPlan.POINTS[id]), "the point %s is not free" % id)
	for l: Array in ShipPlan.LINKS:
		for id: String in l:
			t.check(ShipPlan.POINTS.has(id), "a link names an unknown point " + id)


## Each link on foot in both ways, so each stair goes up and down. With all links free, all ways are free.
func test_ship_every_link() -> void:
	for l: Array in ShipPlan.LINKS:
		for way: Array in [l, [l[1], l[0]]]:
			var end := _go(ShipPlan.POINTS[way[0]], ShipPlan.POINTS[way[1]])
			t.check(end[0] < 0.2, "%s to %s stops %.2f m before the end at %s" % [way[0], way[1], end[0], end[1]])


func test_ship_every_way() -> void:
	var ids: Array = ShipPlan.POINTS.keys()
	var p: Vector3
	for a: String in ids:
		for b: String in ids:
			t.check(not ShipPlan.way(a, b).is_empty(), "no way from %s to %s" % [a, b])
	# the longest ways in one go, with the small errors that add up
	for pair: Array in [["bridge", "bow_front"], ["bow_front", "engine_room"], ["engine_room", "fr_flight"], ["fr_flight", "sick_bay"], ["sick_bay", "gun_room"], ["gun_room", "radar"], ["radar", "barracks"], ["barracks", "captain"]]:
		p = ShipPlan.POINTS[pair[0]]
		var way := ShipPlan.way(pair[0], pair[1])
		for id in way:
			var end := _go(p, ShipPlan.POINTS[id])
			p = end[1]
			t.check(end[0] < 0.2, "%s to %s is stuck at %s, %s" % [pair[0], pair[1], id, p])


## The walk follows the straight line between two points in height too, so people who slide along the line do not float.
func test_ship_lines_lie_on_floors() -> void:
	for l: Array in ShipPlan.LINKS:
		var a: Vector3 = ShipPlan.POINTS[l[0]]
		var b: Vector3 = ShipPlan.POINTS[l[1]]
		for i in 21:
			var p := a.lerp(b, i / 20.0)
			t.check(absf(ShipWalk.on_floor(p).y - p.y) < 0.26, "%s to %s: %.2f m above the floor" % [l[0], l[1], p.y - ShipWalk.on_floor(p).y])


func test_ship_work_places() -> void:
	for id: String in ShipPlan.PLACES:
		var from: Vector3 = ShipPlan.POINTS[ShipPlan.PLACES[id]["in"]]
		for post: Array in ShipPlan.PLACES[id].posts:
			var to := Vector3(post[0], from.y, post[1])
			var end := _go(from, to)
			t.check(end[0] < (1.4 if post[3] in ["sit", "lie"] else 0.2), "%s: the way to %s stops %.2f m before it" % [id, post, end[0]])
	for c: Array in ShipPlan.CONSOLES.filter(ShipFit.has_console):
		t.check(ShipWalk.clear(Vector3(c[2], ShipPlan.ROOMS[c[0]].y, c[3])), "%s in %s: no place to stand" % [c[1], c[0]])


func test_ship_random_walks() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var seen := {}
	var far := 0.0
	for id: String in ["bridge", "engine_room", "st_main", "hangar", "fr_guns", "main_mid", "flight_mid", "bow", "mess", "sick_bay"]:
		var p: Vector3 = ShipPlan.POINTS[id]
		var a := dice.randf() * TAU
		for i in 1500:
			if i % 12 == 0:
				a = dice.randf() * TAU
			var q := ShipWalk.move(p, Vector2.from_angle(a) * dice.randf_range(0.02, 0.6))
			far += p.distance_to(q)
			if not ShipWalk.clear(q):
				t.check(false, "from %s: off the floor at %s" % [id, q])
				break
			if absf(q.y - p.y) > 0.75:
				t.check(false, "from %s: falls from %s to %s" % [id, p, q])
				break
			p = q
			seen[ShipPlan.room_at(p)] = true
	t.check(far > 3000.0, "the walkers move, %d m" % far)
	print("  %d m in %d rooms" % [far, seen.size()])


## With one key held, diagonal to the wall, the player gets along the wall and past the doors.
func test_ship_slides() -> void:
	var p := Vector3(-36.5, ShipPlan.MAIN, 0.7)
	for i in 400:
		p = ShipWalk.move(p, Vector2(0.03, -0.004))
	t.check(p.x > -31.0, "slides along the passage and out of the door: %s" % p)
	p = ShipPlan.POINTS["st_main"] + Vector3(0, 0, 1.2)
	for i in 400:
		p = ShipWalk.move(p, Vector2(0.03, -0.02))
	t.check(p.x > -43.0, "finds the door from the side: %s" % p)
	p = ShipWalk.move(Vector3(10, ShipPlan.FLIGHT, 14), Vector2(0, 500))
	t.check(p.z < 15.0 and p.y == ShipPlan.FLIGHT, "nobody falls off the deck: %s" % p)
	p = ShipWalk.move(Vector3(5, ShipPlan.HOLD, 2.6), Vector2(0.0, 0.5), [[ShipPlan.HOLD, Rect2(4, 3, 2, 2)]])
	t.check(p.z <= 2.71, "a thing that stands there now: %s" % p)


## All looks of a room for shipbuilding
static func _looks(room: String) -> Array:
	var out := ["empty"] if room == "engine_room" else ["empty", "junk 0", "junk 1", "locked"]
	for item: String in (["old_engine", "big_engine"] if room == "engine_room" else ["sick_bay", "workshop", "bunks"]):
		out.append_array(["ok " + item, "bad " + item, "wreck " + item])
		for k in ShipFit.STEPS:
			out.append("build %s %d" % [item, k])
	return out


static func _dress(look: String, rooms: Array) -> void:
	for room: String in rooms:
		ShipFit.looks[ShipFit.ROOMS[room]] = look
	ShipFit.version += 1


## Each room with each thing in each state: the ways, the work places, the consoles, and the places of the engineers are free.
func test_ship_rooms_in_all_states() -> void:
	var n := 0
	for rooms: Array in [["sick_bay", "workshop"], ["engine_room"]]:
		for look: String in _looks(rooms[0]):
			ShipFit.update(null)
			_dress(look, rooms)
			for room: String in rooms:
				n += 1
				var what := "%s, %s" % [room, look]
				var slot: String = ShipFit.ROOMS[room]
				for id: String in ShipPlan.POINTS:
					if ShipPlan.room_at(ShipPlan.POINTS[id]) in [room, "passage"]:
						t.check(ShipWalk.clear(ShipPlan.POINTS[id]), "%s: the point %s" % [what, id])
				for l: Array in ShipPlan.LINKS:
					if ShipPlan.room_at(ShipPlan.POINTS[l[0]]) == room or ShipPlan.room_at(ShipPlan.POINTS[l[1]]) == room:
						var ends := [_go(ShipPlan.POINTS[l[0]], ShipPlan.POINTS[l[1]])[0], _go(ShipPlan.POINTS[l[1]], ShipPlan.POINTS[l[0]])[0]]
						if ShipFit.shut(room):
							t.check(ends.max() > 0.5, "%s: one can walk through the door" % what)
						else:
							t.check(ends.max() < 0.2, "%s: %s stops %s before the end" % [what, l, ends])
				var at: Array = ShipSlots.AT[slot].stand
				var spots := ShipSites.spots(slot)
				var from: Vector3 = ShipPlan.POINTS[ShipSites.door_of(slot)]
				t.check(ShipWalk.clear(Vector3(at[0], from.y, at[1])), "%s: the place of the captain is not free" % what)
				t.check(spots.size() >= 4, "%s: only %d engineers can work" % [what, spots.size()])
				_sites(what, from, spots)
				if ShipFit.shut(room):
					continue
				for post: Array in ShipFit.posts(room):
					var end := _go(from, Vector3(post[0], from.y, post[1]))
					t.check(end[0] < (1.7 if post[3] in ["sit", "lie"] else 0.2), "%s: the way to %s stops %.2f m before it" % [what, post, end[0]])
				for c: Array in ShipPlan.CONSOLES:
					if c[0] == room and ShipFit.has_console(c):
						t.check(ShipWalk.clear(Vector3(c[2], from.y, c[3])), "%s: no place at the console %s" % [what, c[1]])
	ShipFit.update(null)
	print("  %d rooms and states" % n)


func _sites(what: String, from: Vector3, spots: Array[ShipSites.Spot]) -> void:
	for a in spots:
		t.check(ShipWalk.clear(a.at) and a.way[-1] == a.at, "%s: an engineer stands in a thing at %s" % [what, a.at])
		var p := from
		for q in a.way:
			t.check(ShipWalk.line_free(p, q), "%s: the way to %s is not free at %s" % [what, a.at, p])
			p = q
		for b in spots:
			t.check(a == b or a.at.distance_to(b.at) > 0.9, "%s: two engineers at %s" % [what, a.at])


## At every place of the ship there is room for engineers.
func test_ship_sites() -> void:
	for look: String in ["empty", "junk 0", "build", "wreck", "ok"]:
		ShipFit.update(null)
		for slot: String in ShipSlots.AT:
			var item: String = RefitRules.ITEMS.keys().filter(func(i: String) -> bool: return RefitRules.SLOTS[slot].kind in RefitRules.ITEMS[i].fits)[0]
			ShipFit.looks[slot] = look if look in ["empty", "junk 0"] else "%s %s%s" % [look, item, " 2" if look == "build" else ""]
		ShipFit.version += 1
		for slot: String in ShipSlots.AT:
			var spots := ShipSites.spots(slot)
			t.check(spots.size() >= 2, "%s, %s: only %d engineers can work" % [slot, look, spots.size()])
			_sites("%s, %s" % [slot, look], ShipPlan.POINTS[ShipSites.door_of(slot)], spots)
	ShipFit.update(null)


## A room changes while somebody stands in it: he comes out, wherever he stands.
func test_ship_nobody_gets_stuck() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 8
	var far := 0.0
	var stuck := 0
	for rooms: Array in [["sick_bay", "workshop"], ["engine_room"]]:
		var list := _looks(rooms[0])
		for look: String in list:
			for i in 24:
				var room: String = rooms[i % rooms.size()]
				_dress("empty", rooms)
				var r: Rect2 = ShipPlan.ROOMS[room].r
				var p := Vector3(dice.randf_range(r.position.x + 0.4, r.end.x - 0.4), ShipPlan.ROOMS[room].y, dice.randf_range(r.position.y + 0.4, r.end.y - 0.4))
				if not ShipWalk.clear(p):
					continue
				_dress(look, rooms)
				var q := ShipWalk.move(ShipWalk.freed(p), Vector2(0.01, 0))
				far = maxf(far, p.distance_to(q))
				var door: Vector3 = ShipPlan.POINTS["passage" if ShipFit.shut(room) else room]
				if not ShipWalk.clear(q) or ShipSites.path(door, q).is_empty() and door.distance_to(q) > 0.1:
					stuck += 1
					if stuck < 6:
						print("  %s, %s: stuck at %s (was %s)" % [room, look, q, p])
	ShipFit.update(null)
	t.same(stuck, 0, "somebody is stuck")
	print("  moved at most %.1f m" % far)
