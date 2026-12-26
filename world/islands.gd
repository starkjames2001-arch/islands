class_name IslandMesh
extends IslandHeight
## The ground of the islands: the mesh of its heights, trees, rocks, docks and old buildings.
## height() reads the same triangles that the mesh has, so units stand exactly on the ground.

## Each landscape. ground: 4 colours, sand: the beach, rock: cliffs, path: the tracks.
## trees: kind -> how many (1 = a dense wood), small: the same for grass and bushes. grass: the colour of the grass. stones: how many.
const LOOK := {
	"ash": {"ground": [0x5e6440, 0x54583f, 0x6b6d46, 0x4d5340], "sand": 0x4b4744, "rock": 0x4a4341, "path": 0x7d6f5d, "trees": {"pine": 0.55, "leaf": 0.25, "dead": 0.12}, "small": {"grass": 0.7, "bush": 0.3}, "grass": 0x6b7340, "stones": 0.25},
	"marsh": {"ground": [0x748a40, 0xa89a55, 0x5f7d39, 0x8f9350], "sand": 0x9a8d62, "rock": 0x8a8070, "path": 0x9c8c68, "trees": {"leaf": 0.32}, "small": {"reed": 1.6, "grass": 0.6, "flower": 0.25, "lily": 0.7}, "grass": 0x8a9a45, "stones": 0.04},
	"works": {"ground": [0x74764c, 0x7c7050, 0x827c58, 0x67694a], "sand": 0xa8946e, "rock": 0x8a6a50, "path": 0x5d5650, "trees": {"pine": 0.3, "dead": 0.22, "leaf": 0.12}, "small": {"grass": 0.5, "bush": 0.35}, "grass": 0x84804c, "stones": 0.2},
	"heath": {"ground": [0x7d6f7c, 0x6f7a45, 0x87707f, 0x7c8049], "sand": 0xb8a888, "rock": 0x6d7078, "path": 0x9c8c68, "trees": {"pine": 0.18}, "small": {"flower": 1.4, "grass": 0.7, "bush": 0.4}, "grass": 0x7f8a4c, "stones": 0.45},
	"chalk": {"ground": [0x7f9250, 0x76894c, 0x8b9a5a, 0x6f8246], "sand": 0xcfc4a4, "rock": 0xd6d2c4, "path": 0xb9ad88, "trees": {"leaf": 0.13, "pine": 0.04}, "small": {"grass": 1.3, "flower": 0.7}, "grass": 0x87994f, "stones": 0.04},
	"palm": {"ground": [0x57803f, 0x658a45, 0x4b7038, 0x76924c], "sand": 0xf0dfae, "rock": 0x75695a, "path": 0xd9c493, "trees": {"palm": 1.0, "leaf": 0.35}, "small": {"grass": 0.7, "bush": 0.8, "flower": 0.35}, "grass": 0x688f45, "stones": 0.06},
	"desert": {"ground": [0xc08a55, 0xb47a48, 0xc99763, 0xa96f43], "sand": 0xdcb27a, "rock": 0xa4552f, "path": 0xd8b080, "trees": {"cactus": 0.2, "dead": 0.05}, "small": {"grass": 0.35, "bush": 0.3}, "grass": 0xb3a058, "stones": 0.3},
	"skerry": {"ground": [0x6d7a55, 0x7d8078, 0x75805a, 0x6b6f6a], "sand": 0x8e8a7e, "rock": 0x60656b, "path": 0x8c887c, "trees": {}, "small": {"grass": 1.0, "flower": 0.15}, "grass": 0x7c8f55, "stones": 1.3},
	"autumn": {"ground": [0x9a8340, 0x8a7a3c, 0xab7f3c, 0x7f7c40], "sand": 0xcdb98a, "rock": 0x7d7060, "path": 0xa28a60, "trees": {"autumn": 1.35, "pine": 0.12}, "small": {"grass": 0.8, "bush": 0.3}, "grass": 0xb09245, "stones": 0.08},
	"tor": {"ground": [0x47483e, 0x3f4039, 0x524e40, 0x3a3b38], "sand": 0x3b3a3a, "rock": 0x323338, "path": 0x6b6253, "trees": {"dead": 0.75}, "small": {"grass": 0.45, "bush": 0.08}, "grass": 0x6d6a4a, "stones": 0.7},
	"snow": {"ground": [0xe4eaec, 0xd8e0e4, 0xeef2f3, 0xcfd9de], "sand": 0x8d9296, "rock": 0x626870, "path": 0x9d958a, "trees": {"snowpine": 0.95}, "small": {"grass": 0.15}, "grass": 0xb9b48c, "stones": 0.3},
	"caldera": {"ground": [0x646b54, 0x575f4c, 0x6f6e5c, 0x515a45], "sand": 0x6e685e, "rock": 0x55504f, "path": 0x8a7f6c, "trees": {"pine": 0.16, "dead": 0.14}, "small": {"grass": 0.45, "bush": 0.2}, "grass": 0x6d7650, "stones": 0.5},
}
## Bands in the rock: [colour, colour, metres]. Red rock and chalk show them.
const BANDS := {"desert": [0xa4552f, 0xc77a48, 3.4], "chalk": [0xdedacb, 0xc2bcab, 2.6], "works": [0x8a6a50, 0x9d7b5a, 2.2]}
const SHAPE := {"ash": "cinder", "marsh": "saltmarsh", "works": "foundry", "palm": "saltmarsh", "autumn": "saltmarsh", "chalk": "cinder", "desert": "foundry", "heath": "kettle", "skerry": "cinder", "tor": "kettle", "snow": "kettle", "caldera": "kettle"}

var plants: Array[Dictionary] = [] ## all trees: {at: Vector3 in the world, kind, node: MultiMesh, i, size}. For fire and shells
var _tracks := []


func road(p: Vector2) -> float: # distance to the nearest track
	if _tracks.is_empty():
		_tracks = Land.tracks(coast)
	var g := INF
	for i in _tracks.size():
		g = minf(g, Geometry2D.get_closest_point_to_segment(p, _tracks[i][0], _tracks[i][1]).distance_to(p) + (1.0 if i else 0.0))
	return g + sin(p.x * 0.31) * sin(p.y * 0.27) * 0.5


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
	var l: Dictionary = LOOK[look]
	var col: Color
	var cl := cliff(p.angle())
	var from_sea := coast.along(p)
	if from_sea < 1.0 and m.y < 0.0:
		col = (_rock(l, m) if cl > 0.5 else Kit.hex(l.sand)).darkened(0.25)
	elif m.y < SEA + 0.1: # the ground of a lake or a marsh
		col = Kit.hex(0x4d5236 if look == "marsh" else l.rock).darkened(0.1)
	elif nn.y < 0.78 or (cl > 0.55 and m.y < 3.0 and from_sea < 9.0):
		col = _rock(l, m).lightened(h * 0.1)
	elif m.y < 1.25 + h * 0.5 and from_sea < 22.0:
		col = Kit.hex(l.sand)
	else:
		var g: Array = l.ground
		var pt: float
		if look == "marsh": # fields
			pt = _h(floorf((p.x + p.y * 0.25 + 200) / 21.0), floorf((p.y - p.x * 0.25 + 200) / 15.0))
		else:
			pt = clampf(0.5 + 0.35 * sin(p.x * 0.06 + cx) + 0.35 * sin(p.y * 0.055 + p.x * 0.02) + (h - 0.5) * 0.35, 0, 0.999)
		col = Kit.hex(g[int(pt * 4) % 4])
		if nn.y < 0.9:
			col = col.lerp(_rock(l, m), 0.45 if look != "snow" else 0.3)
		if look != "marsh":
			col = col.lerp(Kit.hex(g[0]), 0.25)
		var way := minf(road(p), maxf(p.length() - 10.0, 0.0))
		col = col.lerp(Kit.hex(l.path), 0.85 * (1.0 - smoothstep(2.2, 5.0, way)))
	col = _special(col, m, nn, p, h)
	var t := 0.93 + h * 0.13
	k.tri(a, b, c, Color(col.r * t, col.g * t, col.b * t))


func _rock(l: Dictionary, m: Vector3) -> Color:
	if BANDS.has(look):
		var b: Array = BANDS[look]
		return Kit.hex(b[int(fposmod(m.y + sin(m.x * 0.05) * 0.8, b[2] * 2.0) > b[2])])
	return Kit.hex(l.rock)


## What only one landscape has: old lava, snow by height, burnt ground.
func _special(col: Color, m: Vector3, nn: Vector3, p: Vector2, h: float) -> Color:
	match look:
		"ash":
			var v := p - (_peaks[0][1] as Vector2)
			var u: float = v.length() / _peaks[0][3]
			if u < 0.15:
				return Color(1.0, 0.36 + h * 0.2, 0.08, 1.0) # the lava in the crater, see Landmarks for its light
			if u < 1.0:
				col = col.lerp(Kit.hex(0x3b3432 if h < 0.6 else 0x4d3a34), smoothstep(1.0, 0.72, u))
				var flow := absf(Rules.turn_diff(v.angle(), dock + PI + 0.55 + sin(u * 7.0) * 0.12)) # a dark river of old lava
				if flow * u < 0.13:
					col = Kit.hex(0x231f1f)
		"snow":
			if m.y < 7.0 + h * 2.5 and nn.y > 0.78 and coast.along(p) < 26.0: # no snow on the low coast
				col = col.lerp(Kit.hex(0x79805f), 0.75)
			elif m.y > 22.0 and nn.y > 0.6:
				col = Kit.hex(0xf2f5f6)
		"tor":
			if m.y > 3.0 and h > 0.9:
				col = Kit.hex(0x5c4a3c)
		"caldera":
			if m.y > 15.0:
				col = col.lerp(Kit.hex(0x6b4a42), 0.4)
	return col


# ---------- things on the island ----------

func build(parent: Node3D, tree_mat: Material) -> Node3D:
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
		Models.solid(k, SHAPE[look], i, Transform3D(Basis(Vector3.UP, -p.angle()), Vector3(p.x, height(cx + p.x, cz + p.y) - 0.25, p.y)))
	for i in pads.size():
		var p := pads[i]
		var y := height(cx + p.x, cz + p.y)
		var c := 0x8b877a
		k.xf = Transform3D(Basis(Vector3.UP, -p.angle()), Vector3(p.x, y - 0.55, p.y))
		k.box(15, 1.5, 15, 0, -0.75, 0, 0x7a776c, 0, 0, 0.12, 1.0, c)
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

	_grow(g, tree_mat)
	return g


## May something stand here? room: extra metres to buildings.
func _open(p: Vector2, room: float) -> bool:
	if p.length() < 14 + room or road(p) < 3.0 + room:
		return false
	for q in pads:
		if q.distance_squared_to(p) < (11.5 + room) ** 2:
			return false
	for q in solid:
		if q.distance_squared_to(p) < (6.5 + room) ** 2:
			return false
	for q: Array in spec.get("things", []):
		if Land.spot(coast, q).distance_squared_to(p) < (q[2] + room) ** 2:
			return false
	return true


func _steep(p: Vector2) -> float:
	var x := cx + p.x
	var z := cz + p.y
	return Vector2(height(x + 1.5, z) - height(x - 1.5, z), height(x, z + 1.5) - height(x, z - 1.5)).length() / 3.0


func _grow(g: Node3D, tree_mat: Material) -> void:
	var l: Dictionary = LOOK[look]
	var lists := {}
	var stones: Array[Transform3D] = []
	var i := 0
	for part in 2: # first the trees, then the small plants
		var what: Dictionary = l.trees if part == 0 else l.small
		for kind: String in what:
			lists[kind] = [] as Array[Transform3D]
			for q in int(r * r * (0.055 if part == 0 else 0.075) * what[kind]):
				i += 1
				var a := _h(i, 3) * TAU
				var p := Vector2.from_angle(a) * coast.shore(a) * sqrt(_h(i, 5) * 0.93 + 0.02)
				var wood := sin(p.x * 0.09 + cz) + sin(p.y * 0.083 + cx) + sin((p.x + p.y) * 0.05)
				if part == 0 and wood < _h(i, 8) * 1.8 - 0.8:
					continue
				if part == 1 and sin(p.x * 0.21 + q % 2) + sin(p.y * 0.19 + cx) < _h(i, 8) - 0.7:
					continue
				var y := height(cx + p.x, cz + p.y)
				var wet := kind == "reed" and y > -1.1 and y < 0.7 or kind == "lily" and y < -0.7
				if kind == "reed" or kind == "lily":
					if not wet:
						continue
				elif y < (1.3 if kind == "palm" else 1.6):
					continue
				if not _open(p, 1.5 if part == 0 else 0.0) or _steep(p) > (0.75 if part == 0 else 0.9):
					continue
				var s := 1.25 + _h(i, 9) * 1.05
				if kind == "palm":
					s *= 1.25
				if kind == "lily":
					y = SEA + 0.35
				lists[kind].append(Transform3D(Basis(Vector3.UP, _h(i, 11) * TAU).scaled(Vector3(s, s * (0.9 + _h(i, 12) * 0.3), s)), Vector3(p.x, y - (0.1 if kind != "lily" else 0.0), p.y)))
	for q in int(r * r * 0.02 * l.stones):
		var a := _h(q, 41) * TAU
		var p := Vector2.from_angle(a) * coast.shore(a) * sqrt(_h(q, 42) * 0.95 + 0.03)
		if not _open(p, 1.0):
			continue
		var s := 0.5 + _h(q, 43) ** 3 * 2.6
		stones.append(Transform3D(Basis(Vector3.UP, q * 1.7).scaled(Vector3(s, s * (0.8 + _h(q, 44) * 0.6), s)), Vector3(p.x, height(cx + p.x, cz + p.y) + s * 0.1, p.y)))
	for q in int(r * (4.0 if look == "skerry" else 1.8)): # big rocks along the cliffs, some stand in the water
		var a := _h(q, 21) * TAU
		var c := maxf(cliff(a), 0.75 if look == "skerry" else 0.0)
		if c < 0.3 and _h(q, 22) > 0.12 or absf(Rules.turn_diff(a, dock)) < 0.3:
			continue
		var p := Vector2.from_angle(a) * (coast.shore(a) + (_h(q, 23) - (0.4 if look == "skerry" else 0.62)) * (24.0 if look == "skerry" else 9.0))
		if not _open(p, 2.0):
			continue
		var s := 1.4 + _h(q, 24) ** 2 * 4.2 * c
		stones.append(Transform3D(Basis(Vector3.UP, q * 1.7).scaled(Vector3(s, s * (0.9 + _h(q, 25) * 0.9), s)), Vector3(p.x, maxf(height(cx + p.x, cz + p.y), -1.5) + s * 0.1, p.y)))
	for kind: String in lists:
		var tint := Kit.hex(l.grass) if kind == "grass" else Color.WHITE
		var o := _many(g, Flora.mesh_of(kind), lists[kind], tree_mat, tint)
		if o == null:
			continue
		if kind in Flora.SMALL:
			o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			o.visibility_range_end = 420.0 + r
		else:
			for q in lists[kind].size():
				var t: Transform3D = lists[kind][q]
				plants.append({"at": g.position + t.origin, "kind": kind, "node": o.multimesh, "i": q, "size": t.basis.y.length()})
	for q in 3:
		var some: Array[Transform3D] = []
		for w in range(q, stones.size(), 3):
			some.append(stones[w])
		_many(g, Flora.rock(q), some, Models.material(), Kit.hex(l.rock).lightened(0.06))


const YEL := 0xb59a4c


func _many(g: Node3D, m: Mesh, l: Array[Transform3D], mat: Material, tint := Color.WHITE) -> MultiMeshInstance3D:
	if l.is_empty():
		return null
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
	return o
