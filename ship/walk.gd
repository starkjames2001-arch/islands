class_name ShipWalk
extends RefCounted
## Walking on the ship, on the data of ShipPlan. Only pure functions, no physics engine.
## The middle of the body stays on the floors: rooms and landings without the edge that the body needs, doors, and stairs as smooth ramps.
## A place that is on no floor moves to the nearest one. So walls, the edges of the decks and the open sides of the stairs stop everybody.

const BODY := 0.3 ## radius
const STEP := 0.45 ## a floor that is higher or lower than this is another floor
const PART := 0.1 ## a long way is made in parts of this length

## One floor. A ramp goes from y0 at the start of its axis to y1 at its end; a flat floor has the same height everywhere.
class Floor:
	var r: Rect2 ## where the middle of the body can be
	var y0 := 0.0
	var y1 := 0.0
	var axis := 0 ## 0: the ramp goes along x, 1: along z
	var from := 0.0
	var to := 1.0
	var room := ""
	var door := "" ## a door to this room, if that room can be locked
	var flat := true

	func height(p: Vector2) -> float:
		return y0 if flat else lerpf(y0, y1, clampf((p[axis] - from) / (to - from), 0.0, 1.0))


static var _floors: Array[Floor] = []
static var _solid := {} ## room -> Array of Rect2


## One movement on foot. p: the feet, in the coordinates of the ship. by: x and z. more: other things in the way now, [height, Rect2].
static func move(p: Vector3, by: Vector2, more: Array = []) -> Vector3:
	if not _fits(p):
		p = to_free(p)
	var n := maxi(1, ceili(by.length() / PART))
	for i in n:
		p = _part(p, by / n, more)
	return p


## The same place with the feet on the floor. A place outside of all floors stays as it is.
static func on_floor(p: Vector3) -> Vector3:
	var f := _at(Vector2(p.x, p.z), p.y, 1.2)
	return Vector3(p.x, f.height(Vector2(p.x, p.z)), p.z) if f else p


## Can somebody stand here?
static func clear(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	var f := _at(q, p.y, STEP)
	return f != null and _out(q, f, []) == q


## False: something stands here now that was not here before, or this room was locked.
static func _fits(p: Vector3) -> bool:
	var q := Vector2(p.x, p.z)
	var f := _at(q, p.y, STEP)
	return not ShipFit.shut(ShipPlan.room_at(p)) and (f == null or _out(q, f, []).distance_squared_to(q) < 0.0001)


## The nearest free floor, for somebody who stands in a thing that was just built, or behind a door that is welded now.
static func to_free(p: Vector3) -> Vector3:
	var room := ShipPlan.room_at(p)
	if ShipFit.shut(room):
		return Vector3(ShipPlan.POINTS[room].x, ShipPlan.MAIN, 0.0)
	for i in range(1, 60):
		var far := i * 0.15
		for k in 16:
			var q := p + Vector3(cos(k * TAU / 16), 0, sin(k * TAU / 16)) * far
			if ShipPlan.room_at(q) == room and clear(q) and (not ShipPlan.PLACES.has(room) or _open(q, ShipPlan.POINTS[ShipPlan.PLACES[room]["in"]])):
				return on_floor(q)
	return ShipPlan.POINTS[ShipPlan.PLACES[room]["in"]] if ShipPlan.PLACES.has(room) else p


## For the player when the things in the ship changed: out of them, and out of a corner that they closed.
static func freed(p: Vector3) -> Vector3:
	var room := ShipPlan.room_at(p)
	if not _fits(p):
		return to_free(p)
	return to_free(p) if ShipFit.ROOMS.has(room) and ShipSites.path(ShipPlan.POINTS[room], p).is_empty() else p


## Not a small hole between furniture: from here there is a way to the middle of the room, straight or round one corner.
static func _open(p: Vector3, to: Vector3) -> bool:
	return line_free(p, to) or line_free(p, Vector3(p.x, p.y, to.z)) and line_free(Vector3(p.x, p.y, to.z), to) or line_free(p, Vector3(to.x, p.y, p.z)) and line_free(Vector3(to.x, p.y, p.z), to)


## Can somebody walk straight from a to b on one floor?
static func line_free(a: Vector3, b: Vector3) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 0.2))
	for i in n + 1:
		if not clear(a.lerp(b, float(i) / n)):
			return false
	return true


static func _part(p: Vector3, by: Vector2, more: Array) -> Vector3:
	var q := Vector2(p.x, p.z) + by
	for i in 4:
		var f := _at(q, p.y, STEP)
		if f == null:
			f = _near(q, p.y)
			if f == null:
				return p
			q = q.clamp(f.r.position, f.r.end)
		var q2 := _out(q, f, more)
		if q2 == q:
			if q.distance_to(Vector2(p.x, p.z)) > by.length() * 3.0 + 0.3: # never a jump, for example through a thin wall
				return p
			return Vector3(q.x, f.height(q), q.y)
		q = q2
	return p


## The floor under this place. On two floors at the same time the ramp wins, so nobody walks through the first steps.
static func _at(q: Vector2, y: float, room: float) -> Floor:
	var best: Floor = null
	var least := room
	for f in floors():
		if q.x < f.r.position.x or q.y < f.r.position.y or q.x > f.r.end.x or q.y > f.r.end.y:
			continue
		if ShipFit.shut(f.door):
			continue
		var d := absf(f.height(q) - y) - (0.0 if f.flat else 0.2)
		if d < least:
			least = d
			best = f
	return best


## The floor with the shortest way back to it
static func _near(q: Vector2, y: float) -> Floor:
	var best: Floor = null
	var least := INF
	for f in floors():
		if ShipFit.shut(f.door):
			continue
		var c := q.clamp(f.r.position, f.r.end)
		var d := c.distance_squared_to(q)
		if d < least and absf(f.height(c) - y) < STEP:
			least = d
			best = f
	return best


## Out of all things that stand on this floor
static func _out(q: Vector2, f: Floor, more: Array) -> Vector2:
	if not f.flat:
		return q
	for r: Rect2 in _solid.get(ShipFit.solid(f.room), []):
		if absf(f.y0 - ShipPlan.ROOMS[f.room].y) < 0.1:
			q = _push(q, r)
	for m: Array in more:
		if absf(m[0] - f.y0) < 1.0:
			q = _push(q, m[1])
	return q


static func _push(q: Vector2, r: Rect2) -> Vector2:
	var c := q.clamp(r.position, r.end)
	var d := q - c
	var l := d.length()
	if l >= BODY - 0.0005:
		return q
	if l > 0.0001:
		return c + d / l * BODY
	# inside of it: out through the nearest side
	var gaps := [q.x - r.position.x, r.end.x - q.x, q.y - r.position.y, r.end.y - q.y]
	match gaps.find(gaps.min()):
		0: return Vector2(r.position.x - BODY, q.y)
		1: return Vector2(r.end.x + BODY, q.y)
		2: return Vector2(q.x, r.position.y - BODY)
	return Vector2(q.x, r.end.y + BODY)


## All floors, made one time from the plan.
static func floors() -> Array[Floor]:
	if not _floors.is_empty():
		return _floors
	for id: String in ShipPlan.ROOMS:
		if not id.ends_with("stairs"):
			_flat(id, ShipPlan.ROOMS[id].y, ShipPlan.ROOMS[id].r.grow(-BODY))
	for l: Array in ShipPlan.EXTRA + ShipPlan.LANDINGS:
		_flat(l[0], l[1], l[2].grow(-BODY))
	for j: Array in ShipPlan.JOINS:
		_flat(j[0], ShipPlan.ROOMS[j[0]].y, Rect2(j[2] - 0.5, j[3] + BODY, 1.0, j[4] - j[3] - 2.0 * BODY))
	for d: Array in ShipPlan.DOORS:
		var half: float = d[7] / 2.0 - BODY
		var r := Rect2(d[4] - 0.4, d[6] - half, d[5] - d[4] + 0.8, half * 2.0)
		_flat("", d[2], r if d[3] == "x" else Rect2(r.position.y, r.position.x, r.size.y, r.size.x))
		if d[1] in ["sick_bay", "workshop"]:
			_floors[-1].door = d[1]
	for s: Array in ShipPlan.FLIGHTS:
		var f := Floor.new()
		f.room = s[0]
		f.flat = false
		f.axis = 0 if s[1] == "x" else 1
		f.from = s[2]
		f.to = s[3]
		f.y0 = s[4]
		f.y1 = s[5]
		var a := minf(f.from, f.to) - 0.4 # the ends lie on the landings
		var l := absf(f.to - f.from) + 0.8
		var w: float = s[7] - s[6] - 2.0 * BODY
		f.r = Rect2(a, s[6] + BODY, l, w) if f.axis == 0 else Rect2(s[6] + BODY, a, w, l)
		_floors.append(f)
	for list: Dictionary in [ShipSolid.LIST, ShipPlan.DECK_SOLID]:
		for id: String in list:
			_solid[id] = list[id]
	return _floors


static func _flat(room: String, y: float, r: Rect2) -> void:
	var f := Floor.new()
	f.room = room
	f.y0 = y
	f.y1 = y
	f.r = r
	_floors.append(f)
