class_name LandmarksFort
extends RefCounted
## Landmarks of Redoubt (the fortress on the mountain) and Kettle (the base of the enemy).

const STONE := 0x6d7278
const STONE2 := 0x5b6066
const STEEL := 0x4c5257
const DARK := 0x23282c
const BLACK := 0x101112
const RED := 0x7d2a22
const WARM := 0xffc878


# ---------- Redoubt ----------

static func redoubt(l: Landmarks) -> void:
	var k := Kit.new()
	# the keep
	var m := l.seat(k, 3.62, 60.0, 0.15, 17.0, 21.0, STONE2)
	k.box(17, 7.0, 21, 0, 0, 0, STONE)
	_teeth(k, 17, 21, 7.0)
	k.box(10, 6.0, 12, 1.5, 7.0, 0, STONE2)
	_teeth(k, 10, 12, 13.0, 1.5)
	for x: float in [-8.5, 8.5]:
		for z: float in [-10.5, 10.5]:
			k.cyl(2.7, 3.0, 17.0, x, -6.0, z, STONE2, 8)
			k.cyl(3.2, 2.8, 1.4, x, 11.0, z, STONE, 8)
			k.cyl(0.2, 3.1, 3.2, x, 12.4, z, RED, 8)
	for z: float in [-6.0, -2.0, 2.0, 6.0]: # to the middle of the island
		k.box(0.2, 1.8, 0.8, -8.55, 3.6, z, WARM, 0, 0, 0, 0.5)
		k.box(0.2, 1.6, 0.8, -3.55, 9.6, z * 0.7, WARM, 0, 0, 0, 0.5)
	k.box(0.3, 4.0, 3.4, -8.55, 0, 0, BLACK)
	for z: float in [-6.0, 0.0, 6.0]:
		k.beam(Vector3(5.5, 8.2, z), Vector3(14.0, 9.8, z), 0.7, DARK)
	# the wall with towers and a gate
	var line := [Vector2(4.0, 78.0), Vector2(3.98, 64.0), Vector2(3.93, 52.0), Vector2(3.74, 40.5), Vector2(3.5, 30.0)]
	for i in 4:
		var a := _spot(l, line[i])
		var b := _spot(l, line[i + 1])
		if i == 1:
			_gate(l, k, a, b)
			continue
		LandmarksEast.ground_wall(l, k, a, b, 4.2, 1.6, STONE, true)
	for i in 5:
		_tower(l, k, line[i], 13.0 if i in [1, 2] else 10.0)
	# the way from the gate up to the keep
	k.xf = Transform3D()
	var up := _spot(l, Vector2(3.95, 58.0))
	var door := Vector2(m.origin.x, m.origin.z) + Vector2(m.basis.x.x, m.basis.x.z) * -10.0
	for i in 9:
		var p := up.lerp(door, i / 8.0)
		k.box(3.0, 1.4, 3.0, p.x, l.ground(p.x, p.y) - 0.7, p.y, 0x8a8f94, -(door - up).angle())
	# the searchlight on the roof
	var s := Kit.new()
	s.box(1.6, 0.8, 1.6, 0, -1.2, 0, STEEL)
	s.tube(1.2, 1.8, 0, 0.4, 0, STEEL, 8)
	s.tube(1.05, 0.2, 1.0, 0.4, 0, 0xeaf3ff, 8)
	var lamp := l.part(s, m * Transform3D(Basis(), Vector3(1.5, 15.4, 0)))
	var beam := l.light_beam(Vector3(1.0, 0.4, 0), 130.0, 9.0, Color(0.75, 0.88, 1.0), lamp)
	beam.basis = Basis(Vector3(0, 0, 1), -0.16)
	l.lamp(m * Vector3(1.5, 15.8, 0), 0xdfeaff, 5.0)
	var rest := lamp.transform
	l.movers.append(func(t: float, _dt: float, night: float) -> void:
		lamp.transform = rest * Transform3D(Basis(Vector3.UP, PI + sin(t * 0.21) * 1.5), Vector3.ZERO)
		Landmarks.strength(beam, night))
	_peak(l, k)
	# bunkers near the coast
	for q: Array in [[4.2, 90.0, 0.0], [2.13, 71.0, 0.2], [0.42, 92.0, 0.1]]:
		_bunker(l, k, q[0], q[1], q[2], STONE2)
	l.part(k)


static func _spot(l: Landmarks, p: Vector2) -> Vector2:
	return Vector2.from_angle(l.isle.dock + p.x) * p.y


static func _teeth(k: Kit, w: float, d: float, y: float, x0 := 0.0, c := STONE) -> void:
	for s: float in [-1.0, 1.0]:
		for i in int(w / 2.2):
			k.box(1.1, 1.0, 0.7, x0 + (i - (int(w / 2.2) - 1) / 2.0) * 2.2, y, s * (d / 2 - 0.35), c)
		for i in int(d / 2.2):
			k.box(0.7, 1.0, 1.1, x0 + s * (w / 2 - 0.35), y, (i - (int(d / 2.2) - 1) / 2.0) * 2.2, c)


static func _tower(l: Landmarks, k: Kit, p: Vector2, h: float) -> void:
	l.seat(k, p.x, p.y, 0.0, 5.0, 5.0, STONE2, 1.0)
	k.cyl(2.6, 3.1, h, 0, 0, 0, STONE2, 8)
	k.cyl(3.3, 2.7, 1.2, 0, h, 0, STONE, 8)
	for i in 8:
		var a := (i + 0.5) * TAU / 8
		k.box(1.0, 0.9, 1.0, cos(a) * 2.7, h + 1.2, sin(a) * 2.7, STONE, -a)
	k.box(6.3, 1.2, 0.5, 0, h * 0.6, 0, WARM, 0, 0, 0, 0.5)


static func _gate(l: Landmarks, k: Kit, a: Vector2, b: Vector2) -> void:
	var m := (a + b) / 2
	var turn := -(b - a).angle()
	var low := minf(l.ground(a.x, a.y), l.ground(b.x, b.y)) - 1.0
	var top := maxf(l.ground(m.x, m.y), maxf(l.ground(a.x, a.y), l.ground(b.x, b.y)))
	k.xf = Transform3D(Basis(Vector3.UP, turn), Vector3(m.x, top, m.y))
	var w := a.distance_to(b)
	for s: float in [-1.0, 1.0]:
		k.box(w / 2 - 2.4, top - low + 6.4, 2.6, s * (w / 4 + 1.2), low - top, 0, STONE)
	k.box(w, 2.8, 2.8, 0, 6.4, 0, STONE2)
	for i in 5:
		k.box(1.2, 1.0, 2.8, (i - 2) * 2.4, 9.2, 0, STONE)
	for i in 5: # bars
		k.beam(Vector3(-2.0 + i, 3.4, 0), Vector3(-2.0 + i, 6.6, 0), 0.24, DARK)
	k.box(2.0, 2.2, 0.2, 0, 6.8, 1.5, RED)
	k.box(2.0, 2.2, 0.2, 0, 6.8, -1.5, RED)
	l.lamp(k.xf * Vector3(3.0, 6.0, 1.8), 0xffc878, 2.0)
	l.lamp(k.xf * Vector3(-3.0, 6.0, -1.8), 0xffc878, 2.0)


static func _bunker(l: Landmarks, k: Kit, a: float, far: float, turn: float, c: int) -> void:
	l.seat(k, a, far, turn, 8.0, 10.0, c, 0.5)
	k.wedge([-4, 4, -5, 5], -0.2, [-3.4, 2.6, -4.2, 4.2], 3.2, c)
	k.box(7.4, 0.8, 9.6, -0.2, 3.0, 0, STONE, 0, 0, 0.3)
	k.box(0.9, 0.7, 7.0, 3.0, 1.7, 0, BLACK)
	k.beam(Vector3(2.5, 2.05, 0), Vector3(6.4, 2.3, 0), 0.5, DARK)


## The antenna on the peak and the cable lift that goes there.
static func _peak(l: Landmarks, k: Kit) -> void:
	var m := l.seat(k, PI, 55.0, 0.0, 6.0, 6.0, STONE2, 2.0)
	k.box(6.0, 3.6, 6.0, 0, 0, 0, STONE)
	k.box(6.6, 0.6, 6.6, 0, 3.6, 0, 0xe9eef0)
	k.box(0.15, 1.2, 3.6, -3.0, 1.6, 0, WARM, 0, 0, 0, 0.5)
	LandmarksEast._tower(k, Vector3(0, 4.2, 0), 1.3, 0.25, 15.0, 0xb8442f)
	k.cyl(0.08, 0.14, 5.0, 0, 19.2, 0, 0xd8d8d0, 5)
	k.xf = m * Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3(0, 0, 1), 0.9), Vector3(1.6, 9.0, 0))
	k.cyl(2.2, 0.5, 0.8, 0, 0, 0, 0xd8d8d0, 9)
	k.xf = m * Transform3D(Basis(Vector3.UP, 2.6) * Basis(Vector3(0, 0, 1), 0.9), Vector3(-1.2, 12.5, 0))
	k.cyl(1.6, 0.4, 0.6, 0, 0, 0, 0xd8d8d0, 9)
	l.lamp(m * Vector3(0, 24.4, 0), 0xff4030, 3.0, 0.3)
	# the lower station
	var s := l.seat(k, 2.42, 33.0, 0.0, 6.5, 5.5, STONE2)
	k.box(6.5, 3.4, 5.5, 0, 0, 0, 0x8c5a34)
	k.wedge([-3.8, 3.8, -3.2, 3.2], 6.4, [-3.4, 3.4, -0.3, 0.3], 8.2, 0xe9eef0)
	for x: float in [-3.0, 3.0]:
		for z: float in [-2.5, 2.5]:
			k.beam(Vector3(x, 3.4, z), Vector3(x, 6.4, z), 0.35, 0x5a4330)
	for z: float in [-1.5, 1.5]:
		k.box(0.1, 1.0, 1.0, -3.3, 1.2, z, WARM, 0, 0, 0, 0.5)
	var a := s * Vector3(0, 6.0, 0)
	var b := m * Vector3(0, 5.8, 0)
	k.xf = Transform3D()
	var side := (b - a).cross(Vector3.UP).normalized() * 1.7
	# posts keep the cable above the slope
	var posts := [a]
	for f: float in [0.42, 0.72]:
		var p := a.lerp(b, f)
		p.y = maxf(p.y, l.ground(p.x, p.z) + 7.0)
		posts.append(p)
		k.beam(Vector3(p.x, l.ground(p.x, p.z) - 1.5, p.z), p, 0.7, STEEL)
		k.beam(p - side * 1.2, p + side * 1.2, 0.45, STEEL)
	posts.append(b)
	for q: float in [-1.0, 1.0]:
		for i in 3:
			k.beam(posts[i] + side * q, posts[i + 1] + side * q, 0.14, DARK)
	var c := Kit.new()
	c.box(2.6, 2.4, 1.9, 0, -4.2, 0, 0xb8442f, 0, 0, 0.25)
	c.box(2.7, 0.9, 1.4, 0, -3.1, 0, WARM, 0, 0, 0, 0.5)
	c.beam(Vector3(0, -1.9, 0), Vector3(0, 0.1, 0), 0.2, DARK)
	c.box(1.0, 0.3, 0.3, 0, 0, 0, DARK)
	var cars := [l.part(c), l.part(Kit.new())]
	cars[1].mesh = cars[0].mesh
	var way := -atan2(b.z - a.z, b.x - a.x)
	l.movers.append(func(t: float, _dt: float, _n: float) -> void:
		var f := smoothstep(0.0, 1.0, clampf(pingpong(t / 34.0, 1.0) * 1.2 - 0.1, 0.0, 1.0))
		for i in 2:
			var g := (f if i == 0 else 1.0 - f) * 2.999
			var p: Vector3 = posts[int(g)].lerp(posts[int(g) + 1], fmod(g, 1.0)) + side * (1.0 if i == 0 else -1.0)
			cars[i].transform = Transform3D(Basis(Vector3.UP, way), p))


# ---------- Kettle ----------

const FOE := 0x4d3f42
const FOE2 := 0x3e3537
const GLOW := 0xff5a3a


static func kettle(l: Landmarks) -> void:
	var k := Kit.new()
	_generator(l, k)
	# a wall on the rim, with guns
	for part: Array in [[0.55, 2.38], [3.05, 5.72]]:
		var n := int((part[1] - part[0]) / 0.075)
		for i in n:
			var a := _rim(l, lerpf(part[0], part[1], float(i) / n))
			var b := _rim(l, lerpf(part[0], part[1], float(i + 1) / n))
			LandmarksEast.ground_wall(l, k, a, b, 1.8, 1.3, FOE, true)
	for a: float in [0.98, 2.1, 3.5, 4.3, 4.92]:
		var p := _rim(l, a)
		l.seat(k, a, p.length(), 0.0, 9.0, 9.0, FOE2, 1.5)
		k.cyl(5.0, 5.4, 4.6, 0, 0, 0, FOE, 8)
		k.cyl(4.4, 5.2, 0.7, 0, 4.6, 0, FOE2, 8)
		k.box(5.4, 2.2, 5.0, 0.2, 5.2, 0, 0x5d4c4f, 0, 0, 0.6)
		for z: float in [-1.2, 1.2]:
			k.beam(Vector3(2.4, 6.4, z), Vector3(11.0, 7.8, z), 0.75, DARK)
		k.box(0.2, 0.5, 3.0, -2.55, 6.2, 0, GLOW, 0, 0, 0, 0.5)
		l.lamp(k.xf * Vector3(0, 8.2, 0), 0xff4030, 2.2, 0.2 + a * 0.1)
	_harbour_gate(l, k)
	_pens(l, k)
	for q: Array in [[2.0, 42.0], [4.33, 42.0], [1.15, 42.0], [5.12, 42.0]]:
		l.seat(k, q[0], q[1], PI / 2, 6.0, 12.0, FOE2)
		_half_round(k, 6.0, 12.0)
		l.lamp(k.xf * Vector3(0, 2.8, -6.4), 0xffb070, 1.8)
	# steam out of the ground, with yellow stone around it
	for q: Array in [[1.57, 100.0, 1.6], [3.14, 100.0, 2.0], [4.72, 100.0, 1.5], [2.72, 106.0, 1.8], [3.95, 103.0, 1.2], [0.8, 99.0, 1.2]]:
		var p := l.metres(q[0], q[1])
		k.xf = Transform3D(Basis(), p)
		k.cyl(0.9, 2.6 * q[2], 1.5 * q[2], 0, -0.7, 0, 0xb3a24a, 7)
		k.cyl(0.8, 0.8, 0.1, 0, 1.5 * q[2] - 0.72, 0, 0x2a2422, 7)
		l.vent(p + Vector3(0, 1.5 * q[2] - 0.4, 0), "steam", q[2])
	l.part(k)


## The highest place of the rim at this angle.
static func _rim(l: Landmarks, a: float) -> Vector2:
	return Vector2.from_angle(l.isle.dock + a) * l.isle.coast.shore(l.isle.dock + a) * 0.845


## The machine that makes the shield of the enemy carrier.
static func _generator(l: Landmarks, k: Kit) -> void:
	var m := l.seat(k, PI, 47.0, 0.0, 17.0, 17.0, FOE2)
	k.cyl(9.5, 10.5, 2.2, 0, 0, 0, FOE2, 8)
	k.cyl(7.0, 7.6, 1.4, 0, 2.2, 0, FOE, 8)
	for i in 4: # four arms around the core
		var a := (i + 0.5) * TAU / 4
		var d := Vector3(cos(a), 0, sin(a))
		k.beam(d * 8.4 + Vector3(0, 1.8, 0), d * 9.6 + Vector3(0, 11.0, 0), 1.6, FOE)
		k.beam(d * 9.6 + Vector3(0, 10.6, 0), d * 5.0 + Vector3(0, 18.0, 0), 1.2, FOE)
		k.beam(d * 8.9 + Vector3(0, 3.0, 0), d * 9.9 + Vector3(0, 10.4, 0), 0.5, GLOW, 0.0)
		k.ball(0.9, d.x * 5.0, 18.2, d.z * 5.0, GLOW, 6, Vector3.ONE, 0.0)
		k.tube(0.6, 9.0, d.x * 12.5, 0.9, d.z * 12.5, DARK, 6, 0.0, -a)
	k.cyl(2.2, 3.2, 10.0, 0, 3.6, 0, DARK, 10)
	for i in 5: # the coil
		k.cyl(3.4 - i * 0.18, 3.4 - i * 0.18, 0.7, 0, 4.6 + i * 1.8, 0, GLOW if i % 2 == 0 else 0x8c5a34, 10, 0.0 if i % 2 == 0 else 1.0)
	k.cyl(1.2, 2.4, 2.0, 0, 13.6, 0, FOE, 10)
	k.box(5.0, 3.6, 7.0, -11.0, 0, 0, FOE)
	k.box(0.15, 1.0, 5.0, -13.55, 1.7, 0, GLOW, 0, 0, 0, 0.5)
	var core := Kit.new()
	core.ball(3.0, 0, 0, 0, 0xff7a4a, 9, Vector3.ONE, 0.0)
	var ball := l.part(core, m * Transform3D(Basis(), Vector3(0, 18.4, 0)))
	var rings: Array[MeshInstance3D] = []
	for q in 2:
		var r := Kit.new()
		var big := 7.0 - q * 1.7
		for i in 16:
			var a := i * TAU / 16
			var b := (i + 1) * TAU / 16
			r.beam(Vector3(cos(a), 0, sin(a)) * big, Vector3(cos(b), 0, sin(b)) * big, 0.75, GLOW if i % 4 == 0 else 0x5d4c4f, 0.0 if i % 4 == 0 else 1.0)
		rings.append(l.part(r, ball.transform))
	l.lamp(m * Vector3(0, 18.4, 0), 0xff5a3a, 14.0)
	var rest := ball.transform
	l.movers.append(func(t: float, _dt: float, _n: float) -> void:
		ball.transform = rest * Transform3D(Basis.from_scale(Vector3.ONE * (1.0 + 0.07 * sin(t * 3.1))), Vector3.ZERO)
		rings[0].transform = rest * Transform3D(Basis(Vector3.UP, t * 0.8) * Basis(Vector3.RIGHT, 0.45), Vector3.ZERO)
		rings[1].transform = rest * Transform3D(Basis(Vector3.UP, -t * 1.3) * Basis(Vector3(0, 0, 1), 1.1), Vector3.ZERO))


static func _harbour_gate(l: Landmarks, k: Kit) -> void:
	var far := l.isle.coast.shore(l.isle.dock) * 0.86
	var e := Vector2.from_angle(l.isle.dock)
	var n := e.orthogonal()
	var y := l.ground(e.x * far, e.y * far)
	k.xf = Transform3D(Basis(Vector3.UP, -l.isle.dock), Vector3(e.x * far, y, e.y * far))
	for s: float in [-1.0, 1.0]:
		k.wedge([-3.4, 3.4, s * 11.5 - 3.4, s * 11.5 + 3.4], -3.0, [-2.4, 2.4, s * 11.0 - 2.4, s * 11.0 + 2.4], 15.0, FOE)
		k.box(5.4, 1.2, 5.4, 0, 15.0, s * 11.0, FOE2)
		k.box(0.2, 6.0, 1.0, 3.0, 5.0, s * 11.2, GLOW, 0, 0, 0, 0.5)
		k.wedge([2.4, 3.3, s * 11.3 - 1.6, s * 11.3 + 1.6], 11.4, [2.2, 2.8, s * 11.2 - 1.6, s * 11.2 + 1.6], 14.4, 0xa3211d)
		l.lamp(k.xf * Vector3(3.2, 16.8, s * 11.0), 0xff4030, 2.6)
	k.box(3.0, 2.4, 18.0, 0, 11.6, 0, FOE2)
	k.box(3.4, 0.6, 18.0, 0, 14.0, 0, FOE)
	for i in 6: # the door hangs up in the gate
		k.box(0.5, 2.6, 1.5, 0, 9.2, -5.5 + i * 2.2, DARK)
	for s: float in [-1.0, 1.0]:
		LandmarksEast.ground_wall(l, k, e * far + n * s * 14.0, e * far + n * s * 25.0, 5.5, 2.0, FOE, true)


## A house for submarines at the water.
static func _pens(l: Landmarks, k: Kit) -> void:
	var a := l.isle.dock - 0.3
	var far := l.isle.coast.shore(a) - 3.0
	var p := Vector2.from_angle(a) * far
	k.xf = Transform3D(Basis(Vector3.UP, -a), Vector3(p.x, 0, p.y))
	for z: float in [-10.5, 0.0, 10.5]:
		k.box(20, 14.0, 3.0, 0, -5.0, z, FOE)
	k.box(3, 14.0, 24, -9.5, -5.0, 0, FOE2)
	k.box(22, 3.0, 26, 0, 8.0, 0, FOE, 0, 0, 0.8, 1.0, 0x5d5052)
	for z: float in [-5.2, 5.2]:
		k.box(0.6, 9.0, 7.6, 1.0, -1.2, z, BLACK)
		k.box(0.3, 1.2, 1.2, 10.1, 6.0, z * 2.0, GLOW, 0, 0, 0, 0.5)
	k.box(7, 2.4, 8, -3, 11.0, 0, FOE2)
	k.beam(Vector3(0, 12.4, -1.4), Vector3(6.5, 13.4, -1.4), 0.5, DARK)
	k.beam(Vector3(0, 12.4, 1.4), Vector3(6.5, 13.4, 1.4), 0.5, DARK)
	k.tube(1.5, 11, 9.0, -0.4, 5.2, 0x33383b, 8) # a boat comes out
	k.box(3.0, 1.8, 1.0, 8.0, 1.0, 5.2, 0x33383b, 0, 0, 0.2)
	l.lamp(k.xf * Vector3(11.2, 9.4, 0), 0xffb070, 3.0)


## A hut with a round roof.
static func _half_round(k: Kit, w: float, d: float) -> void:
	var old := k.xf
	var rings := []
	for z: float in [-d / 2, d / 2]:
		var p := PackedVector3Array()
		for i in 8:
			var a := PI * i / 7.0
			p.append(Vector3(cos(a) * w / 2, sin(a) * w * 0.52, z))
		rings.append(p)
	k.loft(rings, [Kit.hex(0x564a4c)], Kit.hex(FOE2))
	for s: float in [-1.0, 1.0]:
		k.box(1.4, 2.0, 0.15, 0, 0, s * d / 2, BLACK)
		for x: float in [-1.7, 1.7]:
			k.box(0.8, 0.8, 0.15, x, 1.0, s * d / 2, WARM, 0, 0, 0, 0.5)
	k.xf = old
