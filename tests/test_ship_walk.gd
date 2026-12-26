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
	for c: Array in ShipPlan.CONSOLES:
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
