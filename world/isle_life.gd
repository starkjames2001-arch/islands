class_name IsleLife
extends Node3D
## What lives and what breaks on the islands: birds, fires, burnt and fallen trees, craters.
## It only draws. It reads the Sim, and it does not change the war.
## Nothing here is saved: after a saved war is opened, all trees stand again and the craters are gone.

const CRATERS := 160
const TRUNKS := 220
const CELL := 6.0 ## metres of one square of the table of trees
const FIRES := 25 ## the most trees that burn at one time
const STEPS := 4 ## a fire goes so far from tree to tree
const NEAR := 700.0 ## tanks further away do not break trees
const NO_FIRE := ["snow", "desert"]
## birds: [flocks, colour, height over the ground, radius]
const FLOCKS := {"tern": [4, 0xf2f2ee, 16.0, 34.0], "skerry": [3, 0xe4e8ea, 14.0, 38.0], "maren": [1, 0xf2f2ee, 20.0, 36.0], "saltmarsh": [2, 0xd9d2c2, 11.0, 28.0], "blacktor": [2, 0x26262a, 34.0, 20.0], "harrow": [1, 0x4a4540, 26.0, 30.0], "lantern": [1, 0xe4e8ea, 22.0, 32.0]}
const GONE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -50, 0))

enum {STANDS, BURNS, FALLEN, BURNT}

var w: World
var _grid := {} ## island id -> {Vector2i: PackedInt32Array of tree numbers}
var _state := {} ## island id -> PackedByteArray, one for each tree
var _craters := MultiMesh.new()
var _crater_i := 0
var _trunks := MultiMesh.new()
var _trunk_i := 0
var _fires: Array[Dictionary] = [] ## {q: IslandMesh, i, t, end, next, step}
var _falls: Array[Dictionary] = [] ## {q, i, t, axis, from, to}
var _birds := MultiMesh.new()
var _bird_mat := ShaderMaterial.new()
var _flocks: Array[Dictionary] = [] ## {at, first, n, scared}
var _bird_rows: Array = [] ## what each bird needs to be written again
var _shown := -1
var _unit := 0
var _time := 0.0
var _home: IslandMesh ## the island near the camera
var _look := 0.0
var _debt := 0.0


func setup(world: World) -> void:
	w = world
	var black := Flora.mesh_of("dead")
	_pool(_craters, _crater_mesh(), CRATERS, true)
	_pool(_trunks, black, TRUNKS, false)
	for id: String in w.isles:
		var q: IslandMesh = w.isles[id]
		var table := {}
		for i in q.plants.size():
			var at: Vector3 = q.plants[i].at
			var key := _cell(at.x, at.z)
			if not table.has(key):
				table[key] = PackedInt32Array()
			table[key].append(i)
		_grid[id] = table
		var state := PackedByteArray()
		state.resize(q.plants.size())
		_state[id] = state
	_make_birds()


func _pool(m: MultiMesh, mesh: Mesh, n: int, flat: bool) -> void:
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = mesh
	m.instance_count = n
	m.visible_instance_count = 0
	var o := MultiMeshInstance3D.new()
	o.multimesh = m
	o.material_override = Models.material()
	o.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(4000, 300, 3000))
	if flat:
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(o)


## A burnt dish with a rough edge of thrown out earth. Radius 1.
static func _crater_mesh() -> ArrayMesh:
	var k := Kit.new()
	var n := 11
	var ring := func(r: float, y: float, rough: float, s: float) -> PackedVector3Array:
		var p := PackedVector3Array()
		for i in n:
			var a := (i + 0.5 * fposmod(s, 2.0)) / n * TAU
			var v := fposmod(sin(i * 12.9 + s * 7.3) * 43758.5, 1.0) - 0.5
			p.append(Vector3(cos(a) * r * (1.0 + v * rough), y * (1.0 + v * 0.8), sin(a) * r * (1.0 + v * rough)))
		return p
	var rings: Array = [ring.call(1.55, -0.12, 0.35, 1.0), ring.call(0.98, 0.26, 0.18, 1.0), ring.call(0.72, 0.13, 0.14, 1.0), ring.call(0.3, 0.05, 0.1, 1.0)]
	var cols := [0x5a4f43, 0x3a332d, 0x25211f]
	for j in 3:
		for i in n:
			var h := (i + 1) % n
			var c := Kit.hex(cols[j]).lightened(0.05 * (i % 3))
			k.face(PackedVector3Array([rings[j][i], rings[j][h], rings[j + 1][h]]), c, Vector3(0, -30, 0))
			k.face(PackedVector3Array([rings[j][i], rings[j + 1][h], rings[j + 1][i]]), c, Vector3(0, -30, 0))
	k.face(rings[3], Kit.hex(0x191716), Vector3(0, -30, 0))
	return k.mesh()


static func _cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))


func _isle_at(x: float, z: float) -> IslandMesh:
	for q: IslandMesh in w.isles.values():
		var far := q.r * 1.2
		if absf(q.cx - x) < far and absf(q.cz - z) < far:
			return q
	return null


## The trees around a place that still have this state.
func _trees(q: IslandMesh, x: float, z: float, far: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var table: Dictionary = _grid[q.id]
	var state: PackedByteArray = _state[q.id]
	var a := _cell(x - far, z - far)
	var b := _cell(x + far, z + far)
	for j in range(a.y, b.y + 1):
		for i in range(a.x, b.x + 1):
			var key := Vector2i(i, j)
			if not table.has(key):
				continue
			for t: int in table[key]:
				var at: Vector3 = q.plants[t].at
				if state[t] == STANDS and (at.x - x) * (at.x - x) + (at.z - z) * (at.z - z) < far * far:
					out.append(t)
	return out


## Somebody builds here: the trees go away.
func clear(x: float, z: float, r: float) -> void:
	var q := _isle_at(x, z)
	if q == null:
		return
	for i in _trees(q, x, z, r):
		_state[q.id][i] = FALLEN
		(q.plants[i].node as MultiMesh).set_instance_transform(q.plants[i].i, GONE)


# ---------- explosions ----------

## An explosion at this place. size: as in World._boom (1 = a tank shell, 4 = a missile)
func blast(at: Vector3, size: float) -> void:
	_scare(at, 60.0 + size * 40.0)
	var q := _isle_at(at.x, at.z)
	if q == null:
		return
	var y := q.height(at.x, at.z)
	if y < IslandHeight.FORD or at.y - y > size * 4.0: # in the water, or high in the air
		return
	_crater(q, at.x, y, at.z, 1.7 * sqrt(size))
	var far := 3.0 + 3.2 * sqrt(size)
	for i in _trees(q, at.x, at.z, far):
		var p: Vector3 = q.plants[i].at
		var away := Vector2(p.x - at.x, p.z - at.z)
		var hard := 1.0 - away.length() / far
		if randf() < hard * 1.3:
			_fall(q, i, away)
			if randf() < 0.4:
				_burn(q, i, 0)
		elif randf() < 0.65:
			_burn(q, i, 0)


func _crater(q: IslandMesh, x: float, y: float, z: float, r: float) -> void:
	var up := Vector3(q.height(x - r, z) - q.height(x + r, z), 2.0 * r, q.height(x, z - r) - q.height(x, z + r)).normalized()
	if up.y < 0.6: # a wall of rock
		return
	for p in q.pads: # the plate of a building is higher than the ground
		if absf(p.x + q.cx - x) < 8.0 and absf(p.y + q.cz - z) < 8.0:
			y += 0.24
	var side := up.cross(Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)).normalized()
	_craters.set_instance_transform(_crater_i, Transform3D(Basis(side, up, side.cross(up)).scaled_local(Vector3(r, r * 0.8, r)), Vector3(x, y + 0.05, z)))
	var c := 0.8 + randf() * 0.35
	_craters.set_instance_color(_crater_i, Color(c, c, c))
	_craters.visible_instance_count = maxi(_craters.visible_instance_count, _crater_i + 1)
	_crater_i = (_crater_i + 1) % CRATERS


# ---------- trees ----------

func _local(q: IslandMesh, i: int) -> Transform3D:
	return (q.plants[i].node as MultiMesh).get_instance_transform(q.plants[i].i)


## way: the direction in which it falls, x and z.
func _fall(q: IslandMesh, i: int, way: Vector2) -> void:
	var p: Vector3 = q.plants[i].at
	way = way.normalized() if way.length_squared() > 0.01 else Vector2.from_angle(randf() * TAU)
	var size: float = q.plants[i].size
	var slope := atan2(q.height(p.x + way.x * size * 2.0, p.z + way.y * size * 2.0) - q.height(p.x, p.z), size * 2.0)
	_state[q.id][i] = FALLEN
	_falls.append({"q": q, "i": i, "t": 0.0, "axis": Vector3(way.y, 0, -way.x), "from": _local(q, i), "to": 1.46 - clampf(slope, -0.7, 0.9)})
	if w._near(p) > 0.05:
		w.fx.dust(p + Vector3(0, 0.6, 0), 1.2)


func _falling(dt: float) -> void:
	for k in range(_falls.size() - 1, -1, -1):
		var f: Dictionary = _falls[k]
		f.t += dt
		var q: IslandMesh = f.q
		var part := minf(1.0, f.t / 0.9)
		if _state[q.id][f.i] != BURNT:
			var a: float = f.to * part * part
			var from: Transform3D = f.from
			(q.plants[f.i].node as MultiMesh).set_instance_transform(q.plants[f.i].i, Transform3D(Basis(f.axis, a) * from.basis, from.origin + Vector3(0, 0.2 * part, 0)))
		if part >= 1.0:
			_falls.remove_at(k)


func _burn(q: IslandMesh, i: int, step: int) -> void:
	if _fires.size() >= (FIRES if w.quality > 0 else 10) or q.look in NO_FIRE:
		return
	if _fires.any(func(f: Dictionary) -> bool: return f.q == q and f.i == i):
		return
	if _state[q.id][i] == STANDS:
		_state[q.id][i] = BURNS
	_fires.append({"q": q, "i": i, "t": 0.0, "end": randf_range(15.0, 40.0), "next": randf_range(4.0, 8.0), "step": step})


func _burning(dt: float, eye: Vector3) -> void:
	for k in range(_fires.size() - 1, -1, -1):
		var f: Dictionary = _fires[k]
		var q: IslandMesh = f.q
		var plant: Dictionary = q.plants[f.i]
		var at: Vector3 = plant.at
		var size: float = plant.size
		var old: float = f.t
		f.t += dt
		if int(old * 2.0) != int(f.t * 2.0): # it becomes black
			var c: float = 1.0 - 0.85 * f.t / f.end
			(plant.node as MultiMesh).set_instance_color(plant.i, Color(c, c * 0.9, c * 0.85))
		if eye.distance_squared_to(at) < 1.4e6:
			var tall := 0.35 if _state[q.id][f.i] == FALLEN else 1.0
			var glow := minf(1.0, f.t / 3.0) * minf(1.0, (f.end - f.t) / 4.0)
			if randf() < dt * 11.0 * glow:
				w.fx.fire(at + Vector3(0, size * randf_range(0.5, 2.2) * tall, 0), 0.5 * size)
			if randf() < dt * 1.6:
				w.fx.smoke(at + Vector3(0, size * 2.4 * tall, 0), 0.42 * size, 3.4, [0x4a4643, 0x5c5753, 0x3b3836][randi() % 3])
		if f.t > f.next:
			f.next = f.t + randf_range(4.0, 8.0)
			if f.step < STEPS:
				var rain: String = w.sim.weather().id
				var luck := 0.1 if rain in ["rain", "storm"] else 0.5
				for i in _trees(q, at.x, at.z, 7.5):
					if randf() < luck * 0.5:
						_burn(q, i, f.step + 1)
		if f.t >= f.end:
			_char(q, f.i)
			_fires.remove_at(k)


## Only a black trunk is left.
func _char(q: IslandMesh, i: int) -> void:
	var t := _local(q, i)
	_state[q.id][i] = BURNT
	(q.plants[i].node as MultiMesh).set_instance_transform(q.plants[i].i, GONE)
	t.origin += Vector3(q.cx, 0, q.cz)
	_trunks.set_instance_transform(_trunk_i, t.scaled_local(Vector3(1.0, 0.8, 1.0)))
	_trunks.set_instance_color(_trunk_i, Color(0.32, 0.29, 0.28))
	_trunks.visible_instance_count = maxi(_trunks.visible_instance_count, _trunk_i + 1)
	_trunk_i = (_trunk_i + 1) % TRUNKS


## Tanks push trees over. Only some tanks in each picture.
func _drive(eye: Vector3) -> void:
	var n: int = w.sim.units.size()
	for k in mini(n, maxi(8, n / 6)):
		_unit = (_unit + 1) % n
		var u: Variant = w.sim.units[_unit]
		if u.type != "tank" or absf(u.v) < 1.0 or absf(u.x - eye.x) > NEAR or absf(u.z - eye.z) > NEAR:
			continue
		var q := _isle_at(u.x, u.z)
		if q == null:
			continue
		for i in _trees(q, u.x, u.z, 2.7):
			var p: Vector3 = q.plants[i].at
			_fall(q, i, Vector2.from_angle(u.a) * 2.0 + Vector2(p.x - u.x, p.z - u.z) * 0.5)


# ---------- birds ----------

func _make_birds() -> void:
	var k := Kit.new()
	var c := Color.WHITE
	k.tri(Vector3(0.42, 0, 0), Vector3(-0.35, 0, -0.09), Vector3(-0.35, 0, 0.09), c)
	for s: float in [-1.0, 1.0]:
		k.tri(Vector3(0.16, 0, 0), Vector3(-0.12, 0, 0), Vector3(0.02, 0, s * 0.5), c)
		k.tri(Vector3(0.1, 0, s * 0.4), Vector3(-0.1, 0, s * 0.36), Vector3(-0.16, 0, s * 1.0), c.darkened(0.45))
	for turn in 4: # the first flock of each island comes first, so that fewer flocks still are on all islands
		for id: String in FLOCKS:
			var row: Array = FLOCKS[id]
			if turn >= row[0] or not w.isles.has(id):
				continue
			var q: IslandMesh = w.isles[id]
			var a: float = turn * TAU / row[0] + q.dock + 2.0
			var p := Vector2.from_angle(a) * q.coast.shore(a) * (0.75 if turn else 0.45)
			var at := Vector3(q.cx + p.x, maxf(0.0, q.height(q.cx + p.x, q.cz + p.y)) + row[2] + turn * 3.0, q.cz + p.y)
			var n := 5 + (turn * 3 + id.length()) % 5
			_flocks.append({"at": at, "first": _bird_rows.size(), "n": n, "scared": -99.0})
			var speed := (0.24 + 0.05 * (turn % 3)) * (1.0 if (turn + id.length()) % 2 else -1.0)
			for i in n:
				_bird_rows.append([at + Vector3(0, randf_range(-3, 3), 0), Kit.hex(row[1]).darkened(randf() * 0.12), Color(row[3] * randf_range(0.8, 1.15), speed * randf_range(0.96, 1.04), a + i * 0.16 + randf() * 0.1, randf() * TAU), randf_range(1.6, 2.1)])
	_birds.transform_format = MultiMesh.TRANSFORM_3D
	_birds.use_colors = true
	_birds.use_custom_data = true
	_birds.mesh = k.mesh()
	_birds.instance_count = _bird_rows.size()
	for i in _bird_rows.size():
		_write_bird(i, -99.0, 0.0)
	_bird_mat.shader = load("res://world/birds.gdshader")
	var o := MultiMeshInstance3D.new()
	o.multimesh = _birds
	o.material_override = _bird_mat
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(4000, 400, 3000))
	add_child(o)


func _write_bird(i: int, since: float, flee: float) -> void:
	var row: Array = _bird_rows[i]
	_birds.set_instance_transform(i, Transform3D(Basis(Vector3(since, flee, 0), Vector3(row[3], 2.5, 0), Vector3(0, 0, 1)), row[0]))
	_birds.set_instance_color(i, row[1])
	_birds.set_instance_custom_data(i, row[2])


func _scare(at: Vector3, far: float) -> void:
	for f in _flocks:
		if _time - f.scared < 45.0 or f.at.distance_squared_to(at) > far * far:
			continue
		f.scared = _time
		for i in range(f.first, f.first + f.n):
			_write_bird(i, _time + randf() * 1.2, randf_range(22.0, 40.0))


# ---------- in the air ----------

## Small things around the camera: snow, leaves, sparks.
func _air(dt: float, eye: Vector3) -> void:
	_look -= dt
	if _look < 0.0:
		_look = 0.5
		_home = null
		for q: IslandMesh in w.isles.values():
			var far := q.r + 900.0 if q.look == "ash" else q.r + 60.0
			if Vector2(q.cx - eye.x, q.cz - eye.z).length() < far and (_home == null or q.look != "ash"):
				_home = q
	if _home == null or w.indoors:
		return
	var some := 0.4 if w.quality == 0 else 1.0
	match _home.look:
		"ash":
			var top: Vector2 = _home._peaks[0][1]
			var p := Vector3(_home.cx + top.x, _home.height(_home.cx + top.x, _home.cz + top.y) + 4.0, _home.cz + top.y)
			for i in _times(2.2 * some, dt):
				w.fx.puff(p + Vector3(randf_range(-4, 4), 3, randf_range(-4, 4)), Vector3(0, randf_range(3.5, 5.5), 0), randf_range(1.8, 2.8), randf_range(8, 12), [0x5b5552, 0x6d6662, 0x4a4543][randi() % 3], 2.4, 0, Color(0, 0, 0.12, 0.6))
			if not w.calm and randf() < dt * 5.0 * some:
				w.fx.puff(p, Vector3(randf_range(-3, 3), randf_range(6, 12), randf_range(-3, 3)), 0.22, randf_range(2, 4), 0xff8a35, 0.0, 3.0, Color(3.0, 0, 0.3, 0.4))
		"snow":
			for i in _times(32.0 * some, dt):
				_drift(eye, 15.0, 9.0, Vector3(0, -1.6, 0), 0.085, 4.3, 0xffffff, Color(0.25, 0, 0, 0.6))
		"autumn":
			for i in _times(7.0 * some, dt):
				_drift(eye, 30.0, 6.0, Vector3(0, -1.1, 0), 0.16, 5.5, [0xc2702c, 0xd49a35, 0xa8482a][randi() % 3], Color(0, 0, 0, 0.7))
		"desert":
			for i in _times(5.0 * some, dt):
				_drift(eye, 45.0, 0.0, Vector3(0, 0.25, 0), 0.24, 5.0, 0xd8a877, Color(0, 0, 0, 1.1))
		"marsh":
			if w.night > 0.5:
				for i in _times(12.0 * some, dt):
					_drift(eye, 38.0, 1.2, Vector3(randf_range(-0.6, 0.6), 0.15, randf_range(-0.6, 0.6)), 0.12, 4.5, 0xd6ff6a, Color(3.2, 0, 0, 0))


func _times(rate: float, dt: float) -> int:
	_debt += rate * minf(dt, 0.1)
	var n := int(_debt)
	_debt -= n
	return n


## One piece near the camera, over the land of the island. up: this much over the ground.
func _drift(eye: Vector3, far: float, up: float, v: Vector3, size: float, life: float, color: int, o: Color) -> void:
	var a := randf() * TAU
	var d := sqrt(randf()) * far
	var x := eye.x + cos(a) * d
	var z := eye.z + sin(a) * d
	var y := w.ground_y(x, z)
	if y < -0.3 and _home.look != "snow":
		return
	if eye.y - y > 60.0: # from high above nobody sees it
		return
	y += up * randf_range(0.5, 1.0) + 0.3
	if _home.look == "snow": # around the camera, also when it flies
		y = maxf(y, eye.y + randf_range(-2.0, 8.0))
	w.fx.puff(Vector3(x, y, z), v, size * randf_range(0.7, 1.3), life * randf_range(0.7, 1.0), color, 0.0, 0.0, o)


# ---------- each picture ----------

func sync(dt: float, eye: Vector3) -> void:
	_time += dt
	_bird_mat.set_shader_parameter("time", _time)
	if _shown != w.quality:
		_shown = w.quality
		_birds.visible_instance_count = _flocks[_flocks.size() / 2].first if w.quality == 0 and _flocks.size() > 1 else -1
	if dt <= 0.0:
		return
	_falling(dt)
	_burning(dt, eye)
	if w.sim.units.size() > 0:
		_drive(eye)
	_air(dt, eye)
