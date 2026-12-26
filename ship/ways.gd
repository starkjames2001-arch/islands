class_name ShipWays
extends RefCounted
## The ways of the people in metres: lines through the points of ShipPlan. Only pure functions. The rules take the times from here,
## so a person needs as long as the way really is.

const WALK := 1.6 ## metres each second
const RUN := 3.4
const IN_ROOM := 6.0 ## from the work place to the door, and from the door to the next work place

static var _length := {}
static var _bends := {}


## Metres from one place of CrewRules to another one.
static func length(from: String, to: String) -> float:
	if from == to:
		return IN_ROOM
	var row: Dictionary = _length.get_or_add(from, {})
	if not row.has(to):
		var ids := ShipPlan.way(ShipPlan.PLACES[from]["in"], ShipPlan.PLACES[to]["in"])
		var sum := IN_ROOM
		var line := through(ids)
		for i in line.size() - 1:
			sum += line[i].distance_to(line[i + 1])
		row[to] = sum
	return row[to]


## All corners of a way.
static func through(ids: PackedStringArray) -> PackedVector3Array:
	var line := PackedVector3Array()
	for i in ids.size():
		if i > 0:
			line.append_array(bends(ids[i - 1], ids[i]))
		line.append(ShipPlan.POINTS[ids[i]])
	return line


## The corners between two points that are linked. A plan without the landings of a stair has its floors straight above each other:
## then there is a stair with one turn between them.
static func bends(a: String, b: String) -> PackedVector3Array:
	if ShipPlan.POINTS[a].y > ShipPlan.POINTS[b].y: # up and down take the same steps
		var up := bends(b, a).duplicate()
		up.reverse()
		return up
	var key := a + ">" + b
	if not _bends.has(key):
		var p: Vector3 = ShipPlan.POINTS[a]
		var q: Vector3 = ShipPlan.POINTS[b]
		var out := PackedVector3Array()
		var flat := Vector2(q.x - p.x, q.z - p.z).length()
		if absf(q.y - p.y) > 1.0 and flat < absf(q.y - p.y) * 0.8:
			var room := ShipPlan.room_at(p)
			var r: Rect2 = ShipPlan.ROOMS[room].r if ShipPlan.ROOMS.has(room) else Rect2(p.x - 4, p.z - 4, 8, 8)
			var side := -1.0 if p.x > r.get_center().x else 1.0
			var x := (p.x + q.x) / 2.0 + side * minf(absf(q.y - p.y) * 0.6, r.size.x - 1.4)
			var y := (p.y + q.y) / 2.0
			var z := clampf(p.z - 1.1, r.position.y + 0.6, r.end.y - 0.6)
			out = PackedVector3Array([Vector3(x, y, p.z), Vector3(x, y, z), Vector3(q.x, q.y, z)])
		_bends[key] = out
	return _bends[key]
