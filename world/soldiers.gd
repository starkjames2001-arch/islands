class_name Soldiers
extends Node3D
## All soldiers on foot (units of the type "soldiers"), the people in their rubber boats, those who fell, and the empty boats on the beach.
## Each person is one entry in a MultiMesh, and world/men.gdshaderinc moves the legs and the arms. So a person costs one matrix and one
## colour in each picture. The unit is one Ent; the places of its six people are only for the eye, and the rules do not know them.
## World calls sync() after the units, fire() for a shot and lost() when a squad is gone.

const SIZE := 1.35 ## the same as MEN_SIZE in the shader
const EACH := 15.0 ## hp of one person
const MOST := 6
const FAR := 900.0 ## metres: people are not drawn for a camera further away
const LIES := 8.0 ## seconds that a fallen soldier stays
const KITS := ["rifles", "rockets", "charges"]
## Places in the squad: metres to the front and to the right.
const MARCH: Array[Vector2] = [Vector2(2.8, 0.2), Vector2(0.8, 2.7), Vector2(0.3, -2.9), Vector2(-2.3, 1.3), Vector2(-2.8, -1.7), Vector2(-4.9, 0.4)]
const FIGHT: Array[Vector2] = [Vector2(1.6, 0.4), Vector2(0.7, 3.2), Vector2(0.9, -3.0), Vector2(-0.6, 6.1), Vector2(-0.4, -6.0), Vector2(-2.6, -0.9)]
const TRENCH: Array[float] = [-2.9, 2.9, -5.2, 5.2, 8.7, -9.0] ## along the trench, between the soldiers of its model
const SEATS: Array[Vector3] = [Vector3(1.0, 0.0, -0.86), Vector3(1.0, 0.0, 0.86), Vector3(-0.15, 0.0, -0.95), Vector3(-0.15, 0.0, 0.95), Vector3(-1.35, 0.0, -0.95), Vector3(-1.35, 0.0, 0.95)]
const SEAT_Y := 0.10
const LOOKS := [0.0, 0.5, -0.6, 1.3, -1.4, 2.7] ## where each one looks while nothing happens

static var _meshes := {}
static var _mat: ShaderMaterial

var time := 0.0
var drawn := 0 ## people in the last picture
var _squads := {} ## id -> Team
var _fallen: Array[Fallen] = []
var _sets: Array[MultiMesh] = [] ## side * 3 + kit
var _nodes: Array[MultiMeshInstance3D] = []
var _count := PackedInt32Array([0, 0, 0, 0, 0, 0])
var _low := PackedVector3Array() ## the box around the people of each set
var _high := PackedVector3Array()


class Man:
	var slot := 0
	var x := 0.0
	var z := 0.0
	var y := NAN
	var a := 0.0
	var sx := 1e9 ## the place of the last look at the ground
	var sz := 0.0
	var ground := 0.0
	var run := 0.0
	var phase := 0.0
	var pose := 0.0
	var aim := 0.0
	var kick := 0.0
	var ready := 0.0 ## the weapon stays up until this time
	var look := 0.0 ## where it fires
	var xf := Transform3D()


class Team:
	var id := 0
	var set_no := 0
	var men: Array[Man] = []
	var boarded := 0.0 ## 1: all sit in the boat
	var seen := false ## people are in the picture
	var afloat := false
	var trench: Variant = null ## Ent
	var dug := false
	var boat: MeshInstance3D
	var beach: Variant = null


class Fallen:
	var set_no := 0
	var xf := Transform3D()
	var roll := 1.0
	var age := 0.0
	var pose := 0.0
	var water := false


func _init() -> void:
	for i in 6:
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.instance_count = 64
		m.visible_instance_count = 0
		var n := MultiMeshInstance3D.new()
		n.multimesh = m
		n.material_override = material()
		n.visible = false
		add_child(n)
		_sets.append(m)
		_nodes.append(n)
	_low.resize(6)
	_high.resize(6)


static func material() -> ShaderMaterial:
	if not _mat:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://world/men.gdshader")
	return _mat


# ---------- each picture ----------

## views: World._views. eye: the camera.
func sync(dt: float, alpha: float, w: World, eye: Vector3) -> void:
	time += dt
	var live := {}
	_count.fill(0)
	for e: Variant in w.sim.units:
		if e.type != "soldiers":
			continue
		var v: World.View = w._views.get(e.id)
		if v == null:
			continue
		live[e.id] = true
		var q: Team = _squads.get(e.id)
		if q == null:
			q = Team.new()
			q.id = e.id
			_squads[e.id] = q
		q.set_no = mini(e.side, 1) * 3 + maxi(0, KITS.find(e.kit))
		q.afloat = e.ride != 0 or not v.land
		v.body.visible = q.afloat
		_show_beach(q, e, v, w)
		var far := (v.x - eye.x) * (v.x - eye.x) + (v.z - eye.z) * (v.z - eye.z) + eye.y * eye.y > FAR * FAR
		if not v.seen or far:
			q.seen = false
			continue
		_people(q, e, v, w, dt, alpha)
	for id: int in _squads.keys():
		if not live.has(id):
			_forget(id)
	_draw_fallen(dt)
	drawn = 0
	for i in 6:
		var n := _count[i]
		drawn += n
		if _sets[i].visible_instance_count != n:
			_sets[i].visible_instance_count = n
		_nodes[i].visible = n > 0
		if n > 0:
			_nodes[i].custom_aabb = AABB(_low[i], _high[i] - _low[i]).grow(4.0)


func _people(q: Team, e: Variant, v: World.View, w: World, dt: float, alpha: float) -> void:
	var want := clampi(ceili(e.hp / EACH), 0, MOST)
	if not q.seen: # nobody looked: all are at their places at once
		q.men.clear()
		q.boarded = 1.0 if q.afloat else 0.0
	var fresh := not q.seen
	q.seen = true
	while q.men.size() < want:
		var m := Man.new()
		m.slot = _free_slot(q)
		m.x = v.x
		m.z = v.z
		m.a = v.a
		m.phase = m.slot * 1.9
		q.men.append(m)
	while q.men.size() > want:
		_fall(q, q.men.pop_at(randi() % q.men.size()), v)
	if e.dug != q.dug:
		q.dug = e.dug
		q.trench = _trench_at(e, w) if e.dug else null
	var fights: bool = e.aim != 0
	var ta: float = e.ta if e.live else e.pta + Rules.turn_diff(e.pta, e.ta) * alpha
	var moves: bool = e.v > 0.8
	var front := v.a if moves or not fights else ta
	var c := cos(front)
	var s := sin(front)
	if q.trench != null:
		front = q.trench.a
		c = cos(front)
		s = sin(front)
	var places := FIGHT if fights and not moves else MARCH
	var tight := 0.7 if q.dug and q.trench == null else 1.0
	var top := maxf(6.0, e.v * 1.5)
	if q.afloat:
		q.boarded = 1.0 if fresh or dt <= 0.0 else minf(1.0, q.boarded + dt / 0.7)
	else:
		q.boarded = 0.0
	var hide_first := not v.n.visible # the player looks through the eyes of the first one
	var soft := 1.0 - exp(-dt * 10.0) if dt > 0.0 and not fresh else 1.0
	for m in q.men:
		m.kick = maxf(0.0, m.kick - dt * 2.4)
		var how := 0.0
		var aim := 1.0 if m.ready > time else 0.0
		if q.afloat:
			var seat := v.n.transform * Transform3D(Basis(Vector3.UP, 0.35 if m.slot % 2 else -0.35), SEATS[m.slot] + Vector3(0, SEAT_Y, 0))
			if q.boarded < 1.0 and not is_nan(m.y):
				seat.origin = Vector3(m.x, m.y, m.z).lerp(seat.origin, smoothstep(0.0, 1.0, q.boarded)) + Vector3(0, sin(q.boarded * PI) * 0.5, 0)
			else:
				m.x = seat.origin.x
				m.z = seat.origin.z
				m.y = seat.origin.y
			m.a = v.a
			m.sx = 1e9
			m.run = 0.0
			m.pose = lerpf(m.pose, 2.0, soft)
			m.aim = lerpf(m.aim, aim, soft)
			m.xf = seat
		else:
			var p := places[m.slot] * tight
			var gx: float = v.x + c * p.x - s * p.y
			var gz: float = v.z + s * p.x + c * p.y
			if q.trench != null:
				gx = q.trench.x + c * 0.1 - s * TRENCH[m.slot]
				gz = q.trench.z + s * 0.1 + c * TRENCH[m.slot]
			var dx := gx - m.x
			var dz := gz - m.z
			var gap := sqrt(dx * dx + dz * dz)
			var speed := 0.0
			if fresh or gap > 40.0:
				m.x = gx
				m.z = gz
				m.sx = 1e9
				m.a = front
			elif gap > (0.15 if m.run > 0.05 else 0.9):
				speed = minf(gap * 3.5, maxf(top, gap)) # far behind: they catch up
				var go := minf(1.0, speed * dt / gap)
				m.x += dx * go
				m.z += dz * go
			m.run = move_toward(m.run, minf(1.0, speed / 5.0), dt * 5.0)
			var to := front
			if speed > 1.2:
				to = atan2(dz, dx)
				m.phase = fmod(m.phase + speed * dt * 1.9, TAU)
			elif m.ready > time:
				to = m.look
			elif not fights:
				to = front + LOOKS[m.slot] * (0.4 if q.dug else 1.0)
			if speed <= 1.2:
				if q.dug:
					how = (0.45 if fights else 1.0) if q.trench != null else 1.0 if m.slot % 2 == 0 else -1.0 # in a trench they look over the wall
				elif fights:
					how = 1.0 if m.slot % 2 == 0 else 0.0
				elif not moves and m.slot > 3:
					how = 1.0
				if fights:
					aim = 1.0
			m.a = lerp_angle(m.a, to, soft)
			m.pose = lerpf(m.pose, how, soft * 0.8 if soft < 1.0 else 1.0)
			m.aim = lerpf(m.aim, aim, soft)
			if (m.x - m.sx) * (m.x - m.sx) + (m.z - m.sz) * (m.z - m.sz) > 0.08:
				m.sx = m.x
				m.sz = m.z
				m.ground = _floor(w, m.x, m.z)
				if q.trench != null and gap < 2.0:
					m.ground = w.ground_y(q.trench.x, q.trench.z) + 0.1
			m.y = m.ground if is_nan(m.y) or fresh else lerpf(m.y, m.ground, 1.0 - exp(-dt * 14.0))
			m.xf = Transform3D(Basis(Vector3.UP, -m.a), Vector3(m.x, m.y, m.z))
		if hide_first and m.slot == q.men[0].slot:
			continue
		_put(q.set_no, m.xf, Color(m.phase, m.run, m.pose, m.aim + m.kick * (1.0 if q.set_no % 3 == 2 else 0.07)))


## The ground, or the plate for a building, which is a little higher.
func _floor(w: World, x: float, z: float) -> float:
	for q: IslandMesh in w.isles.values():
		var p := Vector2(x - q.cx, z - q.cz)
		if absf(p.x) > q.r * 1.3 or absf(p.y) > q.r * 1.3:
			continue
		for plate in q.pads:
			if plate.distance_squared_to(p) < 113.0:
				var d := (p - plate).rotated(-plate.angle())
				if absf(d.x) < 7.5 and absf(d.y) < 7.5:
					return maxf(q.height(x, z), q.height(q.cx + plate.x, q.cz + plate.y) + 0.2)
	return w.ground_y(x, z)


func _put(i: int, xf: Transform3D, how: Color) -> void:
	var n := _count[i]
	var m := _sets[i]
	if n == 0:
		if m.mesh == null:
			m.mesh = person(i / 3, KITS[i % 3])
		_low[i] = xf.origin
		_high[i] = xf.origin
	elif n >= m.instance_count: # all places are written again in each picture
		m.instance_count = n * 2
		n = 0
	else:
		_low[i] = _low[i].min(xf.origin)
		_high[i] = _high[i].max(xf.origin)
	m.set_instance_transform(n, xf)
	m.set_instance_custom_data(n, how)
	_count[i] = n + 1


func _free_slot(q: Team) -> int:
	for i in MOST:
		var used := false
		for m in q.men:
			used = used or m.slot == i
		if not used:
			return i
	return 0


func _trench_at(e: Variant, w: World) -> Variant:
	for b: Variant in w.sim.buildings:
		if b.type == "trench" and b.prog >= 1.0 and b.side == e.side and b.dist_to(e) < 15.0:
			return b
	return null


# ---------- the boat on the beach ----------

func _show_beach(q: Team, e: Variant, v: World.View, w: World) -> void:
	if e.beach == null or q.afloat:
		if q.boat:
			q.boat.visible = false
		q.beach = null
		return
	if q.boat == null:
		q.boat = MeshInstance3D.new()
		q.boat.material_override = Models.material()
		q.boat.visibility_range_end = 1500.0
		add_child(q.boat)
	q.boat.visible = v.seen
	if q.beach == e.beach:
		return
	q.beach = e.beach.duplicate()
	q.boat.mesh = Models.get_model("soldiers", e.side, e.kit).body
	var x: float = e.beach[0]
	var z: float = e.beach[1]
	var a: float = e.beach[2]
	var up := w.ground_y(x + cos(a) * 2.0, z + sin(a) * 2.0)
	var low := w.ground_y(x - cos(a) * 2.0, z - sin(a) * 2.0)
	q.boat.transform = Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3(0, 0, 1), clampf(atan2(up - low, 4.0), -0.4, 0.4)) * Basis(Vector3.RIGHT, 0.06), Vector3(x, (up + low) / 2.0 + 0.12, z))


# ---------- shots and losses ----------

## One of the squad fires at the place p. Returns where its weapon ends, or Vector3.INF when nobody is in the picture.
func fire(id: int, p: Vector3) -> Vector3:
	var q: Team = _squads.get(id)
	if q == null or not q.seen or q.men.is_empty():
		return Vector3.INF
	var m: Man = q.men[randi() % q.men.size()]
	m.kick = 1.0
	m.ready = time + 2.0
	m.look = atan2(p.z - m.z, p.x - m.x)
	m.aim = 1.0
	if not q.afloat:
		m.a = m.look
	var up := 1.38 - (0.40 if m.pose > 0.0 else 0.95) * minf(absf(m.pose), 1.0)
	return m.xf.origin + Vector3(cos(m.look) * 1.3, up * SIZE, sin(m.look) * 1.3)


## All of the squad fall.
func lost(id: int, v: World.View) -> void:
	var q: Team = _squads.get(id)
	if q == null:
		return
	if q.seen:
		q.afloat = not v.land
		for m in q.men:
			_fall(q, m, v)
	_forget(id)


func _forget(id: int) -> void:
	if _squads[id].boat:
		_squads[id].boat.queue_free()
	_squads.erase(id)


func _fall(q: Team, m: Man, v: World.View) -> void:
	if is_nan(m.y):
		return
	var f := Fallen.new()
	f.set_no = q.set_no
	f.xf = m.xf
	f.pose = m.pose
	f.water = q.afloat
	f.roll = 1.0 if randf() < 0.5 else -1.0
	if f.water: # over the side
		f.xf.origin += v.n.transform.basis.z * SEATS[m.slot].z * 1.6
	_fallen.append(f)


func _draw_fallen(dt: float) -> void:
	var gone := false
	for f in _fallen:
		f.age += dt
		var k := minf(1.0, f.age * 2.2)
		k *= k
		var stay := 3.0 if f.water else LIES
		if f.age > stay + 1.6:
			gone = true
			continue
		var xf := f.xf
		xf.basis = xf.basis * Basis(Vector3(0.35 * f.roll, 0.0, 1.0).normalized(), 1.5 * k)
		xf.origin.y = (lerpf(xf.origin.y, Sea.Y + 0.35, k) if f.water else xf.origin.y + 0.28 * k) - maxf(0.0, f.age - stay) * 0.8
		_put(f.set_no, xf, Color(1.1, 0.35 * k, lerpf(f.pose, 0.0, k), 0.3 * f.roll + 0.3))
	if gone:
		_fallen = _fallen.filter(func(f: Fallen) -> bool: return f.age <= (3.0 if f.water else LIES) + 1.6)


# ---------- models ----------

## Six people who sit in their boat, for pictures in the UI. The boat itself: Models.node("soldiers", side, kit).
static func crew_node(side: int, kit: String) -> MultiMeshInstance3D:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = person(side, kit)
	m.instance_count = MOST
	for i in MOST:
		m.set_instance_transform(i, Transform3D(Basis(Vector3.UP, 0.35 if i % 2 else -0.35), SEATS[i] + Vector3(0, SEAT_Y, 0)))
		m.set_instance_custom_data(i, Color(0, 0, 2, 0))
	var n := MultiMeshInstance3D.new()
	n.multimesh = m
	n.material_override = material()
	return n


## One person who stands and looks along +x, about 1.8 m tall. The shader makes it larger. Its parts are numbered in UV.x.
static func person(side: int, kit: String) -> ArrayMesh:
	var key := "%d %s" % [side, kit]
	if _meshes.has(key):
		return _meshes[key]
	var enemy := side == 1
	var cloth := 0x5a4038 if enemy else 0x566350
	var vest := 0x3b2f2d if enemy else 0x3b443a
	var legs := 0x3d3230 if enemy else 0x444a42
	var hat := 0x4a2f2c if enemy else 0x46523f
	var skin := 0xb98a66
	var mk: int = Models.MARK[side]
	var parts: Array[Kit] = []
	for i in 7:
		parts.append(Kit.new())
		parts[i].seed_n = i * 31 + 7
	var b := parts[0]
	b.box(0.27, 0.24, 0.36, 0, 0.84, 0, legs)
	b.wedge([-0.14, 0.14, -0.19, 0.19], 1.02, [-0.15, 0.16, -0.25, 0.25], 1.46, cloth)
	b.box(0.36, 0.34, 0.42, 0.01, 1.05, 0, vest, 0, 0, 0.04)
	for s: float in [-0.13, 0.0, 0.13]:
		b.box(0.07, 0.14, 0.1, 0.21, 1.07, s, vest)
	b.box(0.24, 0.5, 0.38, -0.27, 1.0, 0, 0x6b5f48 if not enemy else 0x4a4038, 0, 0, 0.06)
	b.box(0.26, 0.09, 0.4, -0.27, 1.36, 0, mk) # the colour of the side: on the pack and the shoulders
	b.box(0.2, 0.05, 0.54, 0.0, 1.44, 0, mk)
	b.tube(0.07, 0.42, -0.27, 1.6, 0, 0x7d7258, 6, 0, PI / 2)
	for n in 2: # left leg, then right leg
		var z := -0.12 if n == 0 else 0.12
		parts[1 + n * 2].wedge([-0.08, 0.09, z - 0.08, z + 0.08], 0.44, [-0.1, 0.1, z - 0.1, z + 0.1], 0.94, legs)
		var low := parts[2 + n * 2]
		low.wedge([-0.07, 0.07, z - 0.07, z + 0.07], 0.08, [-0.09, 0.09, z - 0.085, z + 0.085], 0.5, legs)
		low.box(0.3, 0.13, 0.17, 0.05, 0, z, Models.BLACK, 0, 0, 0.03)
		low.box(0.06, 0.12, 0.15, 0.09, 0.4, z, vest)
	var arms := parts[5]
	var grip := Vector3(0.36, 1.27, 0.08)
	var fore := Vector3(0.66, 1.32, 0.02)
	match kit:
		"charges":
			grip = Vector3(0.42, 1.2, 0.17)
			fore = Vector3(0.42, 1.2, -0.17)
			arms.box(0.24, 0.36, 0.42, 0.5, 1.04, 0, 0x7a6a45, 0, 0, 0.05)
			arms.box(0.26, 0.08, 0.44, 0.5, 1.2, 0, Models.YELLOW)
			arms.box(0.06, 0.1, 0.1, 0.5, 1.4, 0.0, 0xff5030, 0, 0, 0, 0.0)
		"rockets":
			grip = Vector3(0.42, 1.36, 0.16)
			fore = Vector3(0.62, 1.4, 0.12)
			arms.tube(0.085, 1.45, 0.12, 1.56, 0.24, 0x4c5648 if not enemy else 0x4d4543, 8)
			arms.tube(0.12, 0.2, -0.6, 1.56, 0.24, Models.BLACK, 8)
			arms.tube(0.13, 0.36, 0.98, 1.56, 0.24, mk, 8, 0, 0, 0.09)
			arms.box(0.1, 0.16, 0.06, 0.42, 1.38, 0.2, Models.BLACK)
			arms.box(0.12, 0.12, 0.05, 0.3, 1.6, 0.1, Models.BLACK)
		_:
			arms.box(0.52, 0.12, 0.07, 0.42, 1.31, 0.08, Models.BLACK)
			arms.box(0.28, 0.13, 0.06, 0.08, 1.29, 0.1, Models.BLACK)
			arms.tube(0.028, 0.5, 0.9, 1.38, 0.07, Models.BLACK, 5)
			arms.box(0.08, 0.2, 0.05, 0.48, 1.14, 0.08, Models.DARK, 0, 0.2)
			arms.box(0.16, 0.06, 0.05, 0.4, 1.44, 0.08, Models.DARK)
	for hand: Array in [[Vector3(0.0, 1.38, 0.27), grip, 0.14], [Vector3(0.0, 1.38, -0.27), fore, -0.14]]:
		var elbow: Vector3 = (hand[0] as Vector3).lerp(hand[1], 0.5) + Vector3(-0.06, -0.12, hand[2])
		arms.beam(hand[0], elbow, 0.15, cloth)
		arms.beam(elbow, hand[1], 0.12, cloth)
		arms.box(0.1, 0.1, 0.1, hand[1].x, hand[1].y - 0.05, hand[1].z, skin)
	var h := parts[6]
	h.box(0.22, 0.25, 0.21, 0.02, 1.5, 0, skin, 0, 0, 0.03)
	h.box(0.33, 0.12, 0.32, 0.0, 1.7, 0, hat, 0, 0, 0.0)
	h.box(0.27, 0.07, 0.26, -0.01, 1.82, 0, hat, 0, 0, 0.05)
	h.box(0.04, 0.05, 0.33, -0.05, 1.735, 0, mk)
	h.box(0.05, 0.07, 0.19, 0.125, 1.62, 0, Models.BLACK)
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	for i in parts.size():
		pos.append_array(parts[i].pos)
		nrm.append_array(parts[i].nrm)
		col.append_array(parts[i].col)
		for k in parts[i].pos.size():
			uv.append(Vector2(i, 0))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_TEX_UV] = uv
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_meshes[key] = out
	return out


## The rubber boat with its engine, without people. y = 0 is the water.
static func boat(side: int, _kit: String) -> Dictionary:
	var skin := 0x3c3433 if side == 1 else 0x474d4c
	var mk: int = Models.MARK[side]
	var k := Kit.new()
	var line: Array[Vector3] = [Vector3(-2.7, 0.3, 0.98), Vector3(1.3, 0.3, 0.98), Vector3(2.4, 0.46, 0.6), Vector3(2.85, 0.6, 0.0)]
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var p := line[i] * Vector3(1, 1, s)
			var q := line[i + 1] * Vector3(1, 1, s)
			_hose(k, p, q, 0.31, skin)
		k.ball(0.31, 1.3, 0.3, 0.98 * s, skin, 8)
		k.ball(0.31, 2.4, 0.46, 0.6 * s, skin, 8)
		_hose(k, Vector3(-3.05, 0.3, 0.98 * s), Vector3(-2.7, 0.3, 0.98 * s), 0.24, mk)
		for x: float in [-1.6, 0.6]: # bands in the colour of the side
			_hose(k, Vector3(x - 0.16, 0.3, 0.98 * s), Vector3(x + 0.16, 0.3, 0.98 * s), 0.325, mk)
		k.beam(Vector3(-2.3, 0.62, 1.14 * s), Vector3(1.2, 0.62, 1.14 * s), 0.05, Models.WHITE)
	k.ball(0.32, 2.85, 0.6, 0, skin, 8)
	k.box(4.6, 0.12, 1.5, -0.4, 0.1, 0, 0x5c5346)
	k.wedge([1.9, 2.5, -0.4, 0.4], 0.1, [2.0, 2.7, -0.2, 0.2], 0.55, 0x5c5346)
	k.box(0.14, 0.62, 1.5, -2.62, 0.1, 0, Models.DARK)
	k.box(0.6, 0.34, 0.6, 1.5, 0.2, 0, 0x5f6a4a, 0.2, 0, 0.05) # a box with ammunition
	# the engine
	k.box(0.5, 0.42, 0.42, -2.92, 0.78, 0, Models.BLACK, 0, 0, 0.08)
	k.box(0.52, 0.09, 0.44, -2.92, 0.9, 0, mk)
	k.box(0.2, 1.1, 0.16, -2.92, -0.3, 0, Models.DARK)
	k.beam(Vector3(-2.7, 0.98, 0), Vector3(-1.95, 1.04, 0.22), 0.07, Models.BLACK)
	return {"body": k, "gun_at": Vector3(0, 1.4, 0), "gun_y": 1.4, "muzzle": 0.6}


static func _hose(k: Kit, p: Vector3, q: Vector3, r: float, c: int) -> void:
	var u := (q - p).normalized()
	var s := u.cross(Vector3.UP).normalized()
	k.add(Kit.new().tube(r, p.distance_to(q), 0, 0, 0, c, 8), Transform3D(Basis(u, s.cross(u), s), (p + q) / 2))
