class_name ShipSites
extends RefCounted
## Where the engineers stand while they build at a place of the ship: in front of its box, on free floor, with a way to get there.
## The rooms have a table (ShipFit.SITES). At all other places the free floor is searched, so equipment and boxes on the decks can move.

const CELL := 0.5
const APART := 1.35 ## metres between two people
const MOST := 4

class Spot:
	var at: Vector3
	var turn := 0.0
	var way := PackedVector3Array() ## from the point where people come in, without that point. Ends at `at`

static var _found := {} ## slot -> [look, spots]
const PILE := [[-15.8, 1.0, -PI / 2], [-14.5, 1.0, -PI / 2]] ## the store of steel in the dock: who gets material stands here. The heap: ship/rooms/hold.gd


static func spots(slot: String) -> Array[Spot]:
	var key: String = "%s %d" % [ShipFit.looks[slot], ShipFit.version if slot in ["bow_gun", "bow_mount"] else 0]
	if not _found.has(slot) or _found[slot][0] != key:
		_found[slot] = [key, _make(slot)]
	return _found[slot][1]


## The place of the plan where people come in to this site.
static func door_of(slot: String) -> String:
	var place: String = RefitRules.SLOTS[slot].place
	return "passage" if ShipFit.shut(place) else ShipPlan.PLACES[place]["in"]


static func _make(slot: String) -> Array[Spot]:
	var out: Array[Spot] = []
	var place: String = RefitRules.SLOTS[slot].place
	var from: Vector3 = ShipPlan.POINTS[door_of(slot)]
	var list := [] # [x, z, heading]
	if ShipFit.shut(place): # they cut the door open
		var s := -1.0 if place == "sick_bay" else 1.0
		list = [[-37.5, s * 0.55, s * PI / 2], [-38.5, s * 0.55, s * PI / 2], [-39.6, s * 0.5, s * PI / 2], [-36.4, s * 0.4, s * PI / 2]]
	elif slot == "engine":
		list = ShipFit.SITES.engine
	elif place in ["sick_bay", "workshop"]:
		list = ShipFit.SITES.room
		if place == "workshop":
			list = list.map(ShipFit.turned)
	else:
		return _search(slot, from)
	for q: Array in list:
		var one := Spot.new()
		one.at = Vector3(q[0], from.y, q[1])
		one.turn = q[2]
		one.way = PackedVector3Array([Vector3(q[0], from.y, from.z), one.at])
		out.append(one)
	return out


static func _search(slot: String, from: Vector3) -> Array[Spot]:
	var at: Dictionary = ShipSlots.AT[slot]
	var stand := Vector2(at.stand[0], at.stand[1])
	var list := [] # [place, heading]
	if slot == "hull": # at both sides of the dock and of the hangar
		for z: float in [9.75, 9.3, -9.75]:
			for i in 40: list.append([Vector2(-26.4 + i * 0.9, z), signf(z) * PI / 2])
	elif slot == "roof_mount": # under it, on the bridge: they work through the roof
		for x: float in [0.0, 1.1, 2.2, -0.6]:
			for z: float in [0.0, 1.3, 2.6, -1.2]: list.append([stand + Vector2(x, z), float(at.stand[2])])
	else:
		var r := Rect2(at.box[0] - at.box[3] / 2.0, at.box[2] - at.box[5] / 2.0, at.box[3], at.box[5])
		for far: float in [0.5, 0.8, 1.2]:
			var q := r.grow(far)
			for i in int(q.size.x / 0.45): # along the box, not at its corners
				for z: float in [q.position.y, q.end.y]: list.append([Vector2(q.position.x + (i + 0.5) * 0.45, z), 0.0])
			for i in int(q.size.y / 0.45):
				for x: float in [q.position.x, q.end.x]: list.append([Vector2(x, q.position.y + (i + 0.5) * 0.45), 0.0])
		for one: Array in list:
			var p: Vector2 = one[0]
			var d := p.clamp(r.position + Vector2.ONE * 0.4, r.end - Vector2.ONE * 0.4) - p
			one[1] = d.angle()
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0].distance_squared_to(stand) < b[0].distance_squared_to(stand))
	var out: Array[Spot] = []
	var tries := 0
	for one: Array in list:
		var p := Vector3(one[0].x, from.y, one[0].y)
		if out.any(func(s: Spot) -> bool: return s.at.distance_to(p) < APART) or not ShipWalk.clear(p):
			continue
		tries += 1
		var way := path(from, p)
		if not way.is_empty():
			var s := Spot.new()
			s.at = p
			s.turn = one[1]
			s.way = way
			out.append(s)
		if out.size() == MOST or tries > 14:
			break
	return out


## A way over the free floor, round all things that stand there. Without the start. Empty: there is none.
static func path(a: Vector3, b: Vector3) -> PackedVector3Array:
	if ShipWalk.line_free(a, b):
		return PackedVector3Array([b])
	var cost := {Vector2i.ZERO: 0.0}
	var back := {}
	var free := {}
	var done := {}
	var open := {Vector2i.ZERO: 0.0}
	var goal := Vector2i(roundi((b.x - a.x) / CELL), roundi((b.z - a.z) / CELL))
	for n in 700:
		if open.is_empty():
			return PackedVector3Array()
		var c := Vector2i.ZERO
		var least := INF
		for q: Vector2i in open:
			if open[q] < least:
				least = open[q]
				c = q
		open.erase(c)
		done[c] = true
		if maxi(absi(c.x - goal.x), absi(c.y - goal.y)) <= 1 and ShipWalk.line_free(_cell(a, c), b):
			var line: Array[Vector3] = [b]
			while c != Vector2i.ZERO:
				line.push_front(_cell(a, c))
				c = back[c]
			line.push_front(a)
			return _short(line)
		for i in 8:
			var q: Vector2i = c + [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)][i]
			if done.has(q):
				continue
			if not free.has(q):
				free[q] = ShipWalk.clear(_cell(a, q))
			if not free[q]:
				continue
			var way: float = cost[c] + (1.0 if i < 4 else 1.414)
			if way < cost.get(q, INF) and _step_free(a, c, q):
				cost[q] = way
				back[q] = c
				open[q] = way + Vector2(q).distance_to(Vector2(goal))
	return PackedVector3Array()


static func _step_free(a: Vector3, c: Vector2i, q: Vector2i) -> bool:
	return ShipWalk.clear(_cell(a, c).lerp(_cell(a, q), 0.34)) and ShipWalk.clear(_cell(a, c).lerp(_cell(a, q), 0.67))


static func _cell(a: Vector3, c: Vector2i) -> Vector3:
	return a + Vector3(c.x, 0, c.y) * CELL


## Only the corners that are needed
static func _short(line: Array[Vector3]) -> PackedVector3Array:
	var out := PackedVector3Array()
	var i := 0
	while i < line.size() - 1:
		var k := line.size() - 1
		while k > i + 1 and not ShipWalk.line_free(line[i], line[k]):
			k -= 1
		out.append(line[k])
		i = k
	return out
