class_name IslandMesh
extends IslandHeight
## The ground of the islands: the mesh of its heights, trees, rocks, docks and old buildings.
## height() reads the same triangles that the mesh has, so units stand exactly on the ground.

const LOOK := {
	"cinder": [0x7a7a45, 0x6b7040, 0x878050, 0x5f6b3b], "saltmarsh": [0x748a40, 0xa89a55, 0x5f7d39, 0x8f9350],
	"foundry": [0x74764c, 0x666f43, 0x827c58, 0x5d6a40], "kettle": [0x646b54, 0x575f4c, 0x6f6e5c, 0x515a45]}
const ROCK := {"cinder": 0x6d655c, "saltmarsh": 0x8a8070, "foundry": 0x7a6f61, "kettle": 0x5c5d5f}


func road(p: Vector2) -> float: # distance to the nearest track
	var e := Vector2.from_angle(dock) * Rules.shore(cx, cz, r, dock)
	var g := Geometry2D.get_closest_point_to_segment(p, Vector2.ZERO, e).distance_to(p)
	var th := p.angle()
	return minf(g, absf(p.length() - Rules.shore(cx, cz, r, th) * 0.6) + 1.0)


func mesh() -> ArrayMesh:
	var k := Kit.new()
	var m := RINGS.size()
	var at := func(i: int, q: int) -> Vector3:
		var p: Vector2 = dir[q] * RINGS[i]
		return Vector3(p.x, ys[i * n + q], p.y)
	for i in m - 1:
		for q in n:
			var j := (q + 1) % n
			var u0: Vector3 = at.call(i, q)
			var u1: Vector3 = at.call(i, j)
			var w0: Vector3 = at.call(i + 1, q)
			var w1: Vector3 = at.call(i + 1, j)
			if i == 0:
				_tri(k, u0, w1, w0)
			elif (i + q) % 2 == 0:
				_tri(k, u0, w1, w0)
				_tri(k, u0, u1, w1)
			else:
				_tri(k, u1, w1, w0)
				_tri(k, u0, u1, w0)
	return k.mesh()


func _tri(k: Kit, a: Vector3, b: Vector3, c: Vector3) -> void:
	var nn := (b - a).cross(c - a).normalized()
	var m := (a + b + c) / 3
	var p := Vector2(m.x, m.z)
	var h := _h(floorf(m.x * 0.7), floorf(m.z * 0.7))
	var rock: int = ROCK[look]
	var col: Color
	var cl := cliff(p.angle())
	if m.y < 0.0:
		col = Kit.hex(0x8d8468 if cl < 0.5 else rock).darkened(0.15)
	elif nn.y < 0.80 or (cl > 0.55 and m.y < 3.0):
		col = Kit.hex(rock).lightened(h * 0.1)
	elif m.y < 1.25 + h * 0.5:
		col = Kit.hex(0xcdb98a)
	else:
		var l: Array = LOOK[look]
		var pt: float
		if look == "saltmarsh": # fields
			pt = _h(floorf((p.x + p.y * 0.25 + 200) / 21.0), floorf((p.y - p.x * 0.25 + 200) / 15.0))
		else:
			pt = clampf(0.5 + 0.35 * sin(p.x * 0.06 + cx) + 0.35 * sin(p.y * 0.055 + p.x * 0.02) + (h - 0.5) * 0.35, 0, 0.999)
		col = Kit.hex(l[int(pt * 4) % 4])
		if nn.y < 0.9:
			col = col.lerp(Kit.hex(rock), 0.45)
		if look != "saltmarsh":
			col = col.lerp(Kit.hex(l[0]), 0.4)
		var way := minf(road(p), maxf(p.length() - 10.0, 0.0))
		col = col.lerp(Kit.hex(0x9c8c68), 0.85 * (1.0 - smoothstep(2.2, 5.0, way)))
	var t := 0.93 + h * 0.13
	k.tri(a, b, c, Color(col.r * t, col.g * t, col.b * t))


# ---------- things on the island ----------
static var _pine: ArrayMesh
static var _tree: ArrayMesh
static var _rock: Array[ArrayMesh] = []


static func _plants() -> void:
	var k := Kit.new()
	k.cyl(0.13, 0.2, 0.9, 0, -0.2, 0, 0x5a4330, 5)
	for c: Array in [[1.2, 0.55, 1.35, 0x45602f], [0.95, 1.25, 1.25, 0x4f6b36], [0.62, 1.95, 1.2, 0x5b783d]]:
		k.cyl(0.02, c[0], c[2], 0, c[1], 0, c[3], 6)
	_pine = k.mesh()
	k = Kit.new()
	k.cyl(0.12, 0.2, 1.2, 0, -0.2, 0, 0x5a4330, 5)
	k.ball(0.95, 0, 1.55, 0, 0x64803c, 6, Vector3(1.1, 0.85, 1.0))
	k.ball(0.62, 0.55, 1.25, 0.4, 0x56713a, 5)
	k.ball(0.55, -0.5, 1.15, -0.35, 0x6d8842, 5)
	_tree = k.mesh()
	for i in 3:
		k = Kit.new()
		k.rock(Transform3D(), 0xffffff, i * 9 + 4)
		_rock.append(k.mesh())


func build(parent: Node3D, tree_mat: Material) -> Node3D:
	if not _pine:
		_plants()
	var g := Node3D.new()
	g.position = Vector3(cx, 0, cz)
	parent.add_child(g)
	var land := MeshInstance3D.new()
	land.mesh = mesh()
	land.material_override = Models.material()
	g.add_child(land)
	var th := dock
	var sh := Rules.shore(cx, cz, r, th)

	# old buildings, plates for buildings, dock: one mesh
	var k := Kit.new()
	for i in solid.size():
		var p := solid[i]
		Models.solid(k, look, i, Transform3D(Basis(Vector3.UP, -(dock + (i + 1 + int(i > 2)) * PI / 4)), Vector3(p.x, height(cx + p.x, cz + p.y) - 0.25, p.y)))
	for i in pads.size():
		var p := pads[i]
		var y := height(cx + p.x, cz + p.y)
		var c := 0x8b877a
		k.xf = Transform3D(Basis(Vector3.UP, -p.angle()), Vector3(p.x, y - 0.55, p.y))
		k.box(15, 0.75, 15, 0, 0, 0, 0x7a776c, 0, 0, 0.12, 1.0, c)
		for a: float in [-1.0, 1.0]:
			k.mark(-7, 7, a * 6.7 - 0.12, a * 6.7 + 0.12, 0.77, YEL)
			k.mark(a * 6.7 - 0.12, a * 6.7 + 0.12, -7, 7, 0.77, YEL)
			k.mark(-7.2, 7.2, a * 2.4 - 0.05, a * 2.4 + 0.05, 0.77, 0x6b685f)
			k.mark(a * 2.4 - 0.05, a * 2.4 + 0.05, -7.2, 7.2, 0.77, 0x6b685f)
	k.xf = Transform3D(Basis(Vector3.UP, -th), Vector3.ZERO)
	k.box(24, 0.5, 5.4, sh + 1, 0.9, 0, 0x7d6a52)
	for i in 23:
		k.mark(sh - 10.5 + i, sh - 9.7 + i, -2.6, 2.6, 1.42, 0x8d7859 if i % 3 else 0x745f46)
	for x: float in [-4, 1, 6, 11]:
		for z: float in [-2.4, 2.4]:
			k.cyl(0.28, 0.28, 5, sh + x, -3.4, z, 0x5b4a39, 6)
	for x: float in [2, 7, 12]:
		for z: float in [-2.3, 2.3]:
			k.cyl(0.22, 0.26, 0.5, sh + x, 1.4, z, 0x23282c, 6)
	k.box(1.2, 0.8, 1.2, sh + 6, 1.4, 1.7, 0xc9a13b)
	k.beam(Vector3(sh + 6, 2.2, 1.7), Vector3(sh + 6, 8.2, 1.7), 0.6, 0xc9a13b)
	k.beam(Vector3(sh + 3.4, 7.6, 1.7), Vector3(sh + 14, 8.4, 1.7), 0.5, 0xc9a13b)
	k.beam(Vector3(sh + 13.4, 8.3, 1.7), Vector3(sh + 13.4, 5, 1.7), 0.1, 0x23282c)
	k.box(1, 0.9, 1, sh + 3.8, 6.6, 1.7, 0x3d444a)
	for i in 4:
		k.box(1.5, 1.2, 1.5, sh - 5.5 + (i % 2) * 1.9, 1.4 + (i / 3) * 1.2, -1.2 + (i / 2 % 2) * 2.2, [0xc98a4b, 0x6f8a86, 0x8c6b4a, 0x9b6b3c][i], 0.1 * i, 0, 0.06)
	for x: float in [-9.0, 12.0]:
		k.beam(Vector3(sh + x, 1.4, -2.4), Vector3(sh + x, 5.2, -2.4), 0.14, 0x3d444a)
		k.box(0.5, 0.2, 0.3, sh + x, 5.1, -2.2, 0xffd79a, 0, 0, 0, 0.5)
	var st := MeshInstance3D.new()
	st.mesh = k.mesh()
	st.material_override = Models.material()
	g.add_child(st)

	# trees in groups, and stones
	var pines: Array[Transform3D] = []
	var trees: Array[Transform3D] = []
	var stones: Array[Transform3D] = []
	var many: int = int(r * r * {"kettle": 0.010, "saltmarsh": 0.022, "foundry": 0.024, "cinder": 0.027}[look])
	for i in many * 2:
		var a := _h(i, 3) * TAU
		var f := sqrt(_h(i, 5) * 0.86 + 0.02)
		var p := Vector2.from_angle(a) * Rules.shore(cx, cz, r, a) * f
		var wood := sin(p.x * 0.09 + cz) + sin(p.y * 0.083 + cx) + sin((p.x + p.y) * 0.05)
		if wood < _h(i, 8) * 1.8 - 1.0 or p.length() < 15 or road(p) < 4.5:
			continue
		if pads.any(func(q: Vector2) -> bool: return q.distance_to(p) < 13.5) or solid.any(func(q: Vector2) -> bool: return q.distance_to(p) < 8.5):
			continue
		var y := height(cx + p.x, cz + p.y)
		if y < 1.6:
			continue
		var s := 1.2 + _h(i, 9) * 1.05
		var t := Transform3D(Basis(Vector3.UP, _h(i, 11) * TAU).scaled(Vector3(s, s * (0.9 + _h(i, 12) * 0.3), s)), Vector3(p.x, y - 0.1, p.y))
		if i % 9 == 0 or (look == "kettle" and i % 3 == 0):
			stones.append(t.scaled_local(Vector3.ONE * 0.7))
		elif (look == "saltmarsh") == (i % 4 != 0):
			trees.append(t)
		else:
			pines.append(t)
	for i in int(r * 1.5): # big rocks along the cliffs, some stand in the water
		var a := _h(i, 21) * TAU
		var c := cliff(a)
		if c < 0.3 and _h(i, 22) > 0.12 or absf(Rules.turn_diff(a, dock)) < 0.3:
			continue
		var p := Vector2.from_angle(a) * (Rules.shore(cx, cz, r, a) + (_h(i, 23) - 0.62) * 9.0)
		var s := 1.4 + _h(i, 24) ** 2 * 4.2 * c
		stones.append(Transform3D(Basis(Vector3.UP, i * 1.7).scaled(Vector3(s, s * (0.9 + _h(i, 25) * 0.9), s)), Vector3(p.x, maxf(height(cx + p.x, cz + p.y), -1.5) + s * 0.1, p.y)))
	_many(g, _pine, pines, tree_mat)
	_many(g, _tree, trees, tree_mat)
	for i in 3:
		var l: Array[Transform3D] = []
		for q in range(i, stones.size(), 3):
			l.append(stones[q])
		_many(g, _rock[i], l, Models.material(), Kit.hex(ROCK[look]).lightened(0.06))
	return g


const YEL := 0xb59a4c


func _many(g: Node3D, m: Mesh, l: Array[Transform3D], mat: Material, tint := Color.WHITE) -> void:
	if l.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = m
	mm.instance_count = l.size()
	for i in l.size():
		mm.set_instance_transform(i, l[i])
		var q := 0.86 + _h(i, 31) * 0.24
		mm.set_instance_color(i, Color(tint.r * q, tint.g * q, tint.b * q * 0.97, 1))
	var o := MultiMeshInstance3D.new()
	o.multimesh = mm
	o.material_override = mat
	g.add_child(o)
