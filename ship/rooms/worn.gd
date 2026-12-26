extends RefCounted
## How the ship itself feels in the other rooms. care 0: the wreck of the first days, 1: an old ship, 2: a home.
## Only small things at the walls: they are not in the way, and nobody has to walk round them.

const Site := preload("res://ship/rooms/site.gd")


static func add(o: ShipRoom) -> void:
	if o.care == 1 or not ShipPlan.closed(o.id):
		return
	o.at(0, 0)
	if o.care == 0:
		o.rust = minf(1.0, o.rust + 0.3)
		o.dead_lamps(func(i: int) -> bool: return i % 3 == 1)
	if o.id.ends_with("stairs"):
		return
	var spots := _corners(o)
	var walls := _walls(o)
	if o.care == 0:
		for i in mini(4 if o.r.size.x > 12.0 else 2, walls.size()):
			var w: Array = walls[i]
			var wide := o.dice.randf_range(0.7, 1.25)
			o.patches(w[0], [[w[1], o.dice.randf_range(1.45, 1.75), wide, o.dice.randf_range(0.5, 0.85), [0x6b7579, 0x7a5a42, 0x59656a, 0x86806c][i]]])
		for i in mini(2, spots.size()):
			var p: Vector2 = spots[i]
			o.at(0, 0)
			Site.water(o, [[p.x, p.y, 0.42]])
			o.at(p.x, p.y)
			o.bucket(0, 0, [0x8b979b, 0x7a4530][i])
			if o.h > 3.0: continue
			o.k.mat = 1.0 # the drops, and the wet place on the roof
			for q in 3: o.k.cyl(0.008, 0.012, 0.05, 0.01 * q, 0.7 + q * 0.62, 0, 0x7f949c, 5)
			o.k.mat = 0.3
			o.k.cyl(0.34, 0.34, 0.006, 0, o.h - 0.012, 0, 0x2f2a22, 11)
			o.k.mat = 0.5
	else:
		for i in mini(2, spots.size()):
			o.at(spots[i].x, spots[i].y)
			Site.plant(o, Vector3.ZERO, [1.9, 1.5][i])
		for i in mini(2, walls.size()):
			o.on_wall(walls[i][0], walls[i][1])
			_picture(o, i)


static func _picture(o: ShipRoom, i: int) -> void:
	var k := o.k
	k.box(0.03, 0.62, 0.86, -0.015, 1.42, 0, ShipRoom.WOOD)
	k.mat = 0.0
	k.box(0.034, 0.52, 0.76, -0.018, 1.47, 0, [0xa9c4cc, 0xe0b48a][i])
	k.box(0.037, 0.2, 0.76, -0.018, 1.47, 0, [0x3a6a7a, 0x4f6350][i])
	k.block(Vector3(0.038, 0.09, 0.26), Vector3(-0.018, 1.7, 0.1), [0xd9d2bd, 0x8a4a34][i])
	k.block(Vector3(0.039, 0.12, 0.05), Vector3(-0.018, 1.79, 0.14), ShipRoom.HOT)
	k.mat = 0.5


## Free floor beside a wall, away from doors, ways, work places and furniture
static func _corners(o: ShipRoom) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var r := o.r.grow(-0.36)
	for i in 60:
		var p := Vector2(o.dice.randf_range(r.position.x, r.end.x), r.position.y if i % 2 else r.end.y)
		if i % 4 > 1: p = Vector2(r.position.x if i % 8 > 3 else r.end.x, o.dice.randf_range(r.position.y, r.end.y))
		if _free(o, p, out): out.append(p)
		if out.size() == 2: break
	return out


static func _free(o: ShipRoom, p: Vector2, others: Array[Vector2]) -> bool:
	for q: Rect2 in o.solids:
		if q.grow(0.3).has_point(p): return false
	for d: Array in ShipPlan.DOORS:
		if absf(d[2] - o.y) < 0.5 and p.distance_to(Vector2(d[4], d[6]) if d[3] == "x" else Vector2(d[6], d[4])) < 1.7: return false
	for l: Array in ShipPlan.LINKS:
		var a: Vector3 = ShipPlan.POINTS[l[0]]
		var b: Vector3 = ShipPlan.POINTS[l[1]]
		if absf(a.y - o.y) < 0.5 and absf(b.y - o.y) < 0.5 and p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z))) < 0.8: return false
	if ShipPlan.PLACES.has(o.id):
		for q: Array in ShipPlan.PLACES[o.id].posts:
			if p.distance_to(Vector2(q[0], q[1])) < 0.8: return false
	for c: Array in ShipPlan.CONSOLES:
		if c[0] == o.id and p.distance_to(Vector2(c[2], c[3])) < 1.2: return false
	for j: Array in ShipPlan.JOINS:
		if o.id in [j[0], j[1]] and absf(p.x - j[2]) < 1.0: return false
	return not others.any(func(q: Vector2) -> bool: return q.distance_to(p) < 2.5)


## Places on the walls without a door, a window or high furniture: [wall, s]
static func _walls(o: ShipRoom) -> Array:
	var out := []
	for i in 80:
		var w: String = ["z0", "x1", "z1", "x0"][i % 4]
		if o.id == "dock" and w == "x1" or o.id == "hangar" and w == "x0": continue # no wall there
		var a := o.r.position.y if w[0] == "x" else o.r.position.x
		var b := o.r.end.y if w[0] == "x" else o.r.end.x
		var s := o.dice.randf_range(a + 0.8, b - 0.8)
		var fine := out.all(func(q: Array) -> bool: return q[0] != w or absf(q[1] - s) > 2.0)
		for d: Array in ShipPlan.DOORS:
			if o.id in [d[0], d[1]] and (w[0] == "x") == (d[3] == "x"): fine = fine and absf(d[6] - s) > 2.1
		for q in o.pads:
			if q.side == w: fine = fine and absf(q.s - s) > 0.95
		for q in o.labels: # and nothing over the signs
			var p: Vector3 = q.xf.origin
			var near := absf((p.x if w[0] == "x" else p.z) - {"x0": o.r.position.x, "x1": o.r.end.x, "z0": o.r.position.y, "z1": o.r.end.y}[w]) < 0.4
			if near: fine = fine and absf((p.z if w[0] == "x" else p.x) - s) > 1.2
		if fine: out.append([w, s])
		if out.size() == 4: break
	return out
