class_name SeaWrecks
extends Node3D
## Old ships that lie half under the sea. They have steel for the ship of the player. World reads Sim.wrecks and gives it to sync().
## Four kinds: a broken bow that stands up, a hull upside down, a burnt tanker, a lost frigate. An empty one is cut open down to its ribs.

const KINDS := ["bow", "hull", "tanker", "frigate"]
const SIZE := {"bow": [15.0, 10.0], "hull": [41.0, 9.0], "tanker": [54.0, 9.5], "frigate": [44.0, 7.0]} ## half length and half width of the foam
const EMPTY := 0.99 ## of "found": nothing is left
const SMOKE_FAR := 2600.0

const RUST := CargoShip.RUST
const LOW := CargoShip.RUST_LOW
const STREAK := CargoShip.STREAK
const DARK := CargoShip.DARK
const BLACK := CargoShip.BLACK
const NAVY := 0x7c878d
const NAVY2 := 0x67727a
const BURNT := 0x443b36
const SOOT := 0x57483f
const WEED := 0x4a5637 ## what grows at the water line

static var _meshes := {}

var _all := {} ## id -> {kind, n, foam, birds, bare, x, z, a}
var _t := 0.0


## list: Array of Dictionary {id, x, z, found 0 to 1, kind (it can be missing)} or null
func sync(dt: float, list: Variant, sea: Sea, fx: Fx, eye: Vector3) -> void:
	if list == null:
		return
	_t += dt
	var i := 0
	for row: Dictionary in list:
		var one: Dictionary = _all.get(row.id, {})
		var bare: bool = row.get("found", 0.0) >= EMPTY
		if one.is_empty():
			one = _make(row, i, sea)
			_all[row.id] = one
		if one.bare != bare:
			one.bare = bare
			one.n.mesh = mesh(one.kind, bare)
			one.birds.visible = not bare and one.kind != "tanker"
		one.n.position.y = -0.5 + sea.wave(one.x, one.z) * 0.12
		one.birds.rotation.y = _t * 0.16 + i
		one.birds.scale.y = 1.0 + 1.3 * sin(_t * 7.0 + i)
		_effects(dt, one, fx, eye)
		i += 1


func _make(row: Dictionary, i: int, sea: Sea) -> Dictionary:
	var kind: String = row.get("kind", KINDS[i % KINDS.size()])
	if kind not in KINDS:
		kind = KINDS[i % KINDS.size()]
	var a: float = row.get("a", fposmod(i * 2.4 + row.x * 0.01, TAU))
	var n := MeshInstance3D.new()
	n.material_override = Models.material()
	n.transform = Transform3D(Basis(Vector3.UP, -a), Vector3(row.x, -0.5, row.z))
	n.visibility_range_end = 4200.0
	add_child(n)
	var foam := sea.hull(SIZE[kind][0], SIZE[kind][1])
	foam.transform = Transform3D(Basis(Vector3.UP, -a), Vector3(row.x, Sea.Y, row.z))
	foam.visibility_range_end = 900.0
	foam.set_instance_shader_parameter("fast", 0.35) # the waves break on it
	add_child(foam)
	var birds := MeshInstance3D.new()
	birds.mesh = _bird_mesh()
	birds.material_override = Models.material()
	birds.position = Vector3(row.x, 25.0 if kind == "bow" else 18.0, row.z)
	birds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	birds.visibility_range_end = 500.0
	add_child(birds)
	birds.visible = kind != "tanker"
	n.mesh = mesh(kind, false)
	return {"kind": kind, "n": n, "foam": foam, "birds": birds, "bare": false, "x": row.x, "z": row.z, "a": a}


func _effects(dt: float, one: Dictionary, fx: Fx, eye: Vector3) -> void:
	if fx == null or dt <= 0.0:
		return
	var at: Vector3 = one.n.position
	var away := at.distance_to(eye)
	if one.kind == "tanker" and not one.bare and away < SMOKE_FAR and randf() < dt * 3.0: # its oil still burns
		fx.puff(one.n.transform * Vector3(8.0 + randf_range(-2, 2), 4.0, randf_range(-2, 2)), Vector3(randf_range(-0.5, 0.5), 5.5, randf_range(-0.5, 0.5)), randf_range(1.0, 1.7), randf_range(6.0, 10.0), 0x3a3635, 0.9, 0, Color(0, 0, 0.12, 0.7))
	if away < 600.0:
		if one.kind == "tanker" and not one.bare and randf() < dt * 5.0:
			fx.fire(one.n.transform * Vector3(8.0 + randf_range(-1.5, 1.5), 3.4, randf_range(-1.5, 1.5)), 1.0)
		if randf() < dt * 1.5: # a wave breaks
			var s: Array = SIZE[one.kind]
			var p: Vector3 = one.n.transform * Vector3(randf_range(-0.9, 0.9) * s[0], 0.4, s[1] * (0.9 if randf() < 0.5 else -0.9))
			for i in 3:
				fx.puff(p, Vector3(randf_range(-1, 1), randf_range(2, 4.5), randf_range(-1, 1)), 0.4, 0.8, 0xf0f6f6, 0.8, 9)


# ---------- models ----------

static func mesh(kind: String, bare: bool) -> ArrayMesh:
	var text := kind + str(bare)
	if not _meshes.has(text):
		_meshes[text] = model(kind, bare).mesh()
	return _meshes[text]


static func model(kind: String, bare: bool) -> Kit:
	var k := Kit.new()
	k.seed_n = 11
	match kind:
		"bow": _bow(k, bare)
		"hull": _upside_down(k, bare)
		"tanker": _tanker(k, bare)
		"frigate": _frigate(k, bare)
	if bare: # a buoy that says: nothing here
		k.cyl(0.9, 0.7, 1.2, 0, 0.0, 15.5, 0x8d9498, 8)
		k.beam(Vector3(0, 1.0, 15.5), Vector3(0, 4.2, 15.5), 0.14, DARK)
		k.box(1.3, 0.8, 0.06, 0.7, 3.4, 15.5, 0xc9ccc4)
	return k


## A ship from its ribs. rows: [x, half width at the deck, half width at the keel, height of the deck]. Without the plates in the open part.
## cut: [from, to]: between these x only the ribs are left.
static func _body(rows: Array, keel: float, colors: Array, deck: int, cut := []) -> Kit:
	var k := Kit.new()
	var levels := [0.0, 0.3, 0.62, 1.0]
	var p := func(i: int, j: int, q: float) -> Vector3:
		var r: Array = rows[i]
		var f: float = levels[j]
		return Vector3(r[0], lerpf(keel, r[3], f), q * lerpf(r[2], r[1], sqrt(f)))
	for i in rows.size() - 1:
		var open: bool = not cut.is_empty() and rows[i][0] >= cut[0] - 0.1 and rows[i + 1][0] <= cut[1] + 0.1
		var mid := Vector3((rows[i][0] + rows[i + 1][0]) / 2, (keel + rows[i][3]) / 2, 0)
		for q: float in [-1.0, 1.0]:
			for j in 3:
				if open and j > 0:
					continue
				var a: Vector3 = p.call(i, j, q)
				var b: Vector3 = p.call(i + 1, j, q)
				var c: Vector3 = p.call(i + 1, j + 1, q)
				var d: Vector3 = p.call(i, j + 1, q)
				var col := k._tone(Kit.hex(colors[j]))
				k.face(PackedVector3Array([a, b, c]), col, mid)
				k.face(PackedVector3Array([a, c, d]), k._tone(Kit.hex(colors[j])), mid)
				if open: # the inner side
					k.face(PackedVector3Array([a, b, c, d]), Kit.hex(STREAK), a * 2 - mid)
			if open: # ribs
				for f: float in [0.0, 0.5]:
					for j in range(1, 3):
						var a: Vector3 = (p.call(i, j, q) as Vector3).lerp(p.call(i + 1, j, q), f)
						var b: Vector3 = (p.call(i, j + 1, q) as Vector3).lerp(p.call(i + 1, j + 1, q), f)
						k.beam(a, b, 0.34, LOW if f > 0.0 else RUST)
				k.beam(p.call(i, 3, q), p.call(i + 1, 3, q), 0.3, RUST)
		if not open:
			k.face(PackedVector3Array([p.call(i, 3, -1.0), p.call(i + 1, 3, -1.0), p.call(i + 1, 3, 1.0), p.call(i, 3, 1.0)]), k._tone(Kit.hex(deck)), Vector3(0, -100, 0))
			k.face(PackedVector3Array([p.call(i, 0, -1.0), p.call(i + 1, 0, -1.0), p.call(i + 1, 0, 1.0), p.call(i, 0, 1.0)]), k._tone(Kit.hex(colors[0])), Vector3(0, 100, 0))
		else:
			k.beam(p.call(i, 3, -1.0), p.call(i, 3, 1.0), 0.3, LOW)
	for e in [0, rows.size() - 1]:
		var out := Vector3(rows[e][0] * 2.0 - rows[1 if e == 0 else e - 1][0] * 1.0, 0, 0)
		var o := PackedVector3Array()
		for j in 4:
			o.append(p.call(e, j, -1.0))
		for j in range(3, -1, -1):
			o.append(p.call(e, j, 1.0))
		k.face(o, Kit.hex(BLACK), Vector3(2.0 * rows[e][0] - out.x, (keel + rows[e][3]) / 2, 0))
	return k


## Half a cargo ship: it stands on its broken end, with the bow in the air.
static func _bow(k: Kit, bare: bool) -> void:
	var rows := [[-24.0, 9.0, 8.0, 7.0], [-17.0, 9.2, 8.0, 7.0], [-10.0, 9.2, 7.6, 7.0], [-3.0, 9.0, 6.8, 7.2], [4.0, 8.2, 5.4, 7.6], [11.0, 6.6, 3.4, 8.4], [17.0, 4.2, 1.6, 9.4], [22.5, 0.5, 0.3, 10.6]]
	var t := _body(rows, -6.0, [0x5c2a26, RUST, 0x3f5a63], 0x5a4a42, [-24.0, 4.0] if bare else [-24.0, -10.0])
	for q: float in [-1.0, 1.0]: # anchor with its chain, rails, dirt
		t.box(1.8, 2.4, 0.5, 12.5, 3.4, q * 5.7, BLACK, -q * 0.3)
		t.beam(Vector3(12.5, 3.4, q * 5.9), Vector3(10.0, -9.0, q * 9.0), 0.3, DARK)
		if not bare:
			t.rail(PackedVector3Array([Vector3(-9.0, 7.0, q * 9.0), Vector3(-3.0, 7.2, q * 8.8), Vector3(4.0, 7.6, q * 8.0), Vector3(11.0, 8.4, q * 6.4), Vector3(17.0, 9.4, q * 4.0)]), 1.1, 2.6, 0x9aa4a8, 0.12)
		for i in 5:
			t.box(0.5, 4.0 + i % 3, 0.1, -6.0 + i * 4.0, 1.5 - i % 2, q * (8.75 - i * 0.62), STREAK, 0)
	if not bare:
		t.box(7.0, 1.4, 9.0, -4.0, 7.1, 0, LOW)
		t.box(6.4, 0.3, 8.4, -4.0, 8.5, 0, STREAK)
		t.box(2.4, 1.5, 3.4, 8.5, 8.0, 0, 0x4d5558, 0, 0, 0.2)
	t.beam(Vector3(5.5, 7.7, 0), Vector3(5.0, 19.0, 0.6), 0.55, 0xc9a13b)
	t.beam(Vector3(5.2, 15.0, 0.4), Vector3(-2.0, 18.0, 3.0), 0.35, 0xc9a13b)
	for i in 9: # torn plates at the end that is under the water
		t.box(3.0, 0.2, 2.2, -25.0 + (i % 3), -5.0 + i * 1.3, (i % 5 - 2) * 3.4, LOW if i % 2 else STREAK, i, 0.5 - 0.1 * i)
	k.add(t, Transform3D(Basis(Vector3.RIGHT, 0.22) * Basis(Vector3.BACK, 0.72), Vector3(-1.0, 3.0, 0)))
	# a mast and boxes swim beside it
	k.add(Kit.new().box(6.0, 2.4, 2.4, 0, -1.2, 0, 0xc9793f), Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, 0.3), Vector3(6.0, 0.2, 21.0)))
	k.add(Kit.new().box(6.0, 2.4, 2.4, 0, -1.2, 0, 0x3f6f78), Transform3D(Basis(Vector3.UP, -0.3) * Basis(Vector3.BACK, 0.35), Vector3(-9.0, -0.2, -19.0)))


## The keel looks to the sky.
static func _upside_down(k: Kit, bare: bool) -> void:
	var rows := [[-42.0, 5.0, 1.5, 6.0], [-37.0, 8.0, 5.0, 6.0], [-28.0, 9.0, 7.6, 6.0], [-17.0, 9.0, 8.0, 6.0], [-6.0, 9.0, 8.0, 6.0], [5.0, 9.0, 8.0, 6.0], [16.0, 9.0, 7.6, 6.0], [27.0, 8.0, 5.6, 6.0], [35.0, 5.4, 2.8, 6.0], [42.0, 0.6, 0.4, 6.0]]
	var t := Kit.new()
	var shell := _body(rows, -5.0, [0x7a3a30, 0x7a3a30, 0x4a2a26], BLACK)
	t.add(shell, Transform3D())
	# seen from the keel: weed, seams, shells
	for i in 24:
		var x := -34.0 + i * 2.9
		var z := (RefitModels._r(i, 3) - 0.5) * 9.0
		t.box(1.5 + 2.5 * RefitModels._r(i, 4), 0.08, 1.0 + 1.6 * RefitModels._r(i, 5), x, -5.12, z, [WEED, 0x8a8272, LOW, 0x56402f][i % 4], 0.2 * (i % 3))
	for x: float in [-28.0, -17.0, -6.0, 5.0, 16.0, 27.0]:
		t.box(0.2, 0.1, 13.0 if absf(x) < 20.0 else 9.0, x, -5.1, 0, STREAK)
	t.box(70.0, 0.5, 0.5, -2.0, -5.5, 0, 0x5c2a26)
	for q: float in [-1.0, 1.0]:
		t.box(30.0, 0.9, 0.3, -2.0, -5.0, q * 7.9, LOW, 0, 0)
	# rudder, shaft and propeller
	t.box(4.0, 6.0, 0.6, -40.6, -9.6, 0, 0x5c2a26)
	t.tube(0.6, 8.0, -35.5, -6.6, 0, DARK, 8)
	if not bare: # the bronze is worth something
		for i in 4:
			t.add(Kit.new().box(0.35, 3.0, 1.5, 0, 0.4, 0, 0xb08a3a, 0.5), Transform3D(Basis(Vector3.RIGHT, i * PI / 2 + 0.4), Vector3(-39.0, -6.6, 0)))
	t.add(Kit.new().box(5.0, 0.2, 3.4, 0, 0, 0, 0x0f0d0d), Transform3D(Basis(Vector3.UP, 0.3), Vector3(10.0, -5.2, 1.0))) # the hole that sank it
	for i in 9:
		var a := i * TAU / 9
		t.box(1.0, 0.9, 0.12, 10.0 + cos(a) * 2.6, -5.8, 1.0 + sin(a) * 1.8, LOW, PI / 2 - a, 0.4)
	if bare: # cut open: dark fields with straight edges, ribs in them
		for j in 5:
			var x := -29.0 + j * 11.0
			t.box(8.6, 0.1, 9.0, x, -5.2, 0, 0x14110f)
			for i in 5:
				t.box(0.35, 0.5, 9.4, x - 3.6 + i * 1.8, -5.4, 0, RUST)
			for q: float in [-1.0, 1.0]:
				t.box(9.0, 0.14, 0.2, x, -5.3, q * 4.6, CargoShip.ORANGE)
	k.add(t, Transform3D(Basis(Vector3.RIGHT, PI + 0.16) * Basis(Vector3.BACK, 0.035), Vector3(0, -0.6, 0)))


static func _tanker(k: Kit, bare: bool) -> void:
	var rows := [[-54.0, 8.0, 4.0, 5.0], [-46.0, 9.6, 8.6, 4.4], [-32.0, 9.8, 9.4, 4.0], [-18.0, 9.8, 9.4, 3.8], [-6.0, 9.8, 9.4, 3.6], [6.0, 9.8, 9.4, 3.6], [20.0, 9.8, 9.2, 3.8], [34.0, 9.4, 7.6, 4.2], [44.0, 7.0, 4.0, 5.2], [54.0, 0.6, 0.4, 6.6]]
	var t := _body(rows, -7.0, [0x4a2621, 0x4a2621, SOOT], BURNT, [-18.0, 34.0] if bare else [])
	for q: float in [-1.0, 1.0]:
		for i in 12:
			t.box(3.6 + 2.0 * RefitModels._r(i, 21), 1.6, 0.1, -40.0 + i * 6.4, 1.2 + 0.8 * RefitModels._r(i, 22), q * 9.84, [RUST, LOW, BURNT, 0x6b4a3a][i % 4])
	# pipes along the deck, bent by the heat
	if not bare:
		for z: float in [-2.0, -0.8, 0.8, 2.0]:
			for i in 9:
				t.beam(Vector3(-26.0 + i * 7.0, 4.9 + 0.3 * sin(i * 1.7 + z), z), Vector3(-19.0 + i * 7.0, 4.9 + 0.3 * sin((i + 1) * 1.7 + z), z), 0.4, RUST if z > 0 else SOOT)
		for i in 6:
			t.box(0.5, 1.6, 6.0, -24.0 + i * 10.0, 3.8, 0, BURNT)
		# the deck burst open here
		t.cyl(4.6, 5.4, 0.2, 8.0, 3.62, 0, 0x0d0b0a, 11)
		t.cyl(2.2, 2.6, 0.1, 8.0, 3.8, 0, 0xc8481c, 9, 0.0)
		for i in 11:
			var a := i * TAU / 11
			t.add(Kit.new().box(2.6, 3.0 + 2.2 * RefitModels._r(i, 23), 0.2, 0, 0, 0, SOOT if i % 2 else LOW), Transform3D(Basis(Vector3.UP, PI / 2 - a) * Basis(Vector3.RIGHT, 0.55), Vector3(8.0 + cos(a) * 4.9, 3.5, sin(a) * 4.9)))
	# the house at the back
	if bare:
		for y: float in [4.4, 7.4, 10.4]:
			for x: float in [-49.0, -44.0, -39.0]:
				for q: float in [-1.0, 1.0]:
					t.box(0.5, 3.0, 0.5, x, y, q * 7.0, RUST)
			t.box(10.5, 0.3, 0.4, -44.0, y + 2.9, -7.0, LOW)
			t.box(10.5, 0.3, 0.4, -44.0, y + 2.9, 7.0, LOW)
			t.box(0.4, 0.3, 14.0, -49.0, y + 2.9, 0, LOW)
			t.box(0.4, 0.3, 14.0, -39.0, y + 2.9, 0, LOW)
	else:
		t.box(11.0, 3.2, 16.0, -44.0, 4.2, 0, 0x4a403b)
		t.box(10.4, 3.0, 14.4, -44.2, 7.4, 0, 0x5b4d45)
		t.box(9.0, 2.8, 14.0, -44.4, 10.4, 0, BURNT)
		t.box(6.0, 2.6, 17.0, -43.6, 13.2, 0, 0x40352f, 0, 0.05)
		for y: float in [5.4, 8.6, 11.4]:
			for i in 7:
				t.box(0.16, 1.1, 1.2, -38.4 if y < 6 else -38.9 if y < 9 else -39.8, y, -6.0 + i * 2.0, 0x0c0a0a)
				if i % 2:
					t.box(0.14, 1.5, 1.0, -38.35 if y < 6 else -38.86 if y < 9 else -39.76, y + 1.0, -6.0 + i * 2.0, 0x1c1715) # soot over a window
		for i in 6:
			t.box(0.16, 1.4, 1.9, -40.55, 13.9, -7.0 + i * 2.8, 0x0c0a0a, 0, 0.05)
		t.loft([Kit.rect(-52.0, -48.0, -2.4, 2.4, 4.4), Kit.rect(-53.0, -49.6, -2.0, 2.0, 17.0)], [Kit.hex(BURNT)], Kit.hex(BLACK))
		t.beam(Vector3(-43.0, 15.8, 0), Vector3(-39.0, 23.0, 2.6), 0.4, SOOT)
		t.beam(Vector3(-40.6, 20.0, -1.0), Vector3(-39.6, 21.4, 5.0), 0.3, SOOT)
	t.beam(Vector3(30.0, 4.0, 0), Vector3(31.0, 13.0, 0), 0.5, RUST) # a mast in front
	t.beam(Vector3(30.5, 9.0, -3.0), Vector3(30.5, 9.0, 3.0), 0.3, RUST)
	k.add(t, Transform3D(Basis(Vector3.RIGHT, -0.13) * Basis(Vector3.BACK, 0.04), Vector3(0, -1.4, 0)))


static func _frigate(k: Kit, bare: bool) -> void:
	var rows := [[-46.0, 5.6, 4.0, 5.0], [-38.0, 6.6, 5.4, 5.0], [-24.0, 7.2, 6.0, 5.2], [-10.0, 7.3, 6.0, 5.6], [4.0, 7.2, 5.4, 6.2], [18.0, 6.2, 3.8, 7.0], [30.0, 4.4, 2.2, 8.0], [40.0, 2.2, 0.9, 9.0], [46.0, 0.4, 0.3, 9.8]]
	var t := _body(rows, -4.0, [0x5c2a26, NAVY2, NAVY], 0x59636a, [-24.0, 18.0] if bare else [])
	for q: float in [-1.0, 1.0]:
		for i in 7: # rust eats it
			t.box(0.5 + 1.2 * RefitModels._r(i, 25), 1.4 + 2.4 * RefitModels._r(i, 26), 0.08, -36.0 + i * 9.0, 0.6, q * (6.95 - 0.35 * maxf(0.0, i - 4.0) ** 1.6), [LOW, RUST, STREAK][i % 3], q * maxf(0.0, i - 4.0) * 0.1)
		CargoShip._text(t, "70", 3.2, CargoShip.WHITE, Transform3D(Basis(Vector3.UP, (0.0 if q > 0 else PI) + 0.2), Vector3(31.0, 4.0, q * 4.2)))
	if bare:
		for x: float in [-14.0, -8.0, -2.0, 4.0]:
			for q: float in [-1.0, 1.0]:
				t.box(0.4, 5.0, 0.4, x, 5.6, q * 4.4, RUST)
			t.box(0.4, 0.4, 9.0, x, 10.4, 0, LOW)
		t.box(18.4, 0.4, 0.4, -5.0, 10.4, 4.4, LOW)
		t.box(18.4, 0.4, 0.4, -5.0, 10.4, -4.4, LOW)
	else:
		t.wedge([-18.0, 10.0, -6.0, 6.0], 5.4, [-17.0, 7.0, -4.8, 4.8], 9.6, NAVY)
		t.wedge([-4.0, 8.0, -4.6, 4.6], 9.6, [-3.0, 5.4, -3.8, 3.8], 12.8, 0x8b959b)
		for i in 5:
			t.box(0.3, 0.9, 1.1, 6.3, 11.2, -3.2 + i * 1.6, 0x10181c, 0, 0.7)
		t.wedge([-13.5, -8.5, -2.2, 2.2], 9.6, [-13.0, -9.4, -1.6, 1.6], 14.6, NAVY2)
		t.box(3.4, 0.6, 3.0, -11.2, 14.6, 0, BLACK)
		# the mast, broken in the middle
		for q: float in [-1.0, 1.0]:
			t.beam(Vector3(-2.0, 12.8, q * 1.6), Vector3(-1.2, 19.0, q * 0.5), 0.35, NAVY2)
		t.beam(Vector3(2.4, 12.8, 0), Vector3(-1.0, 19.0, 0), 0.35, NAVY2)
		t.beam(Vector3(-1.0, 19.0, 0), Vector3(-7.0, 17.6, 4.2), 0.32, NAVY2)
		t.box(0.4, 1.4, 4.2, -0.8, 17.6, 0, CargoShip.ORANGE, 0.5, 0.3)
		# gun, turned away; a hole in the side of the house
		t.cyl(2.4, 2.7, 0.6, 19.0, 6.9, 0, DARK, 10)
		t.add(Kit.new().wedge([-2.4, 2.2, -1.9, 1.9], 0.0, [-1.6, 1.0, -1.2, 1.2], 2.6, NAVY).tube(0.24, 6.0, 4.6, 1.0, 0, BLACK, 7, -0.22), Transform3D(Basis(Vector3.UP, 0.8) * Basis(Vector3.RIGHT, 0.08), Vector3(19.0, 7.4, 0)))
		for q: float in [-1.0, 1.0]:
			t.box(6.0, 2.6, 0.3, -12.0, 6.2, q * 5.75, 0x171412, 0, 0.1)
			t.box(5.0, 1.0, 0.36, -11.6, 8.4, q * 5.3, SOOT, 0, 0.14)
			t.box(4.6, 1.1, 1.4, -25.0, 5.2, q * 4.4, 0xc9793f if q > 0 else NAVY2, 0.1, 0, 0.3)
			t.rail(PackedVector3Array([Vector3(10.0, 6.6, q * 6.4), Vector3(18.0, 7.0, q * 5.9), Vector3(30.0, 8.0, q * 4.1), Vector3(40.0, 9.0, q * 2.0)]), 1.1, 3.0, 0x9aa4a8, 0.12)
	t.box(12.0, 0.1, 9.0, -37.0, 5.1, 0, 0x4a5359) # a place for a helicopter
	for i in 10:
		var a := i * TAU / 10
		t.box(1.2, 0.14, 0.35, -37.0 + cos(a) * 3.6, 5.12, sin(a) * 3.6, CargoShip.WHITE, PI / 2 - a)
	k.add(t, Transform3D(Basis(Vector3.RIGHT, 0.36) * Basis(Vector3.BACK, 0.10), Vector3(0, -2.4, 0)))


static func _bird_mesh() -> ArrayMesh:
	if not _meshes.has("birds"):
		var k := Kit.new()
		for i in 7:
			var a := i * 1.9
			var r := 7.0 + 1.9 * (i % 4)
			var p := Vector3(cos(a) * r, 0, sin(a) * r)
			var f := Vector3(sin(a), 0, -cos(a)) # it flies around the middle
			var out := Vector3(cos(a), 0, sin(a))
			for q: float in [-1.0, 1.0]:
				var wing := [p + f * 0.45, p - f * 0.35, p + out * q * 1.15 + Vector3(0, 0.32, 0) - f * 0.2]
				k.tri(wing[0], wing[1], wing[2], Kit.hex(0xf0f2ee))
				k.tri(wing[0], wing[2], wing[1], Kit.hex(0xd9dcd8))
			k.beam(p + f * 0.75, p - f * 0.7, 0.2, 0xf0f2ee)
		_meshes["birds"] = k.mesh()
	return _meshes["birds"]
