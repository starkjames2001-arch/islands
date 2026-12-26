class_name LandmarksMine
extends RefCounted
## Landmarks of Anvil (the mine) and Black Tor (the oil field).

const WOOD := 0x6e5236
const STEEL := 0x4c5257
const RUST := 0x7a4a34
const DARK := 0x23282c
const BLACK := 0x101112
const WARM := 0xffc878


# ---------- Anvil ----------

static func build(l: Landmarks) -> void:
	var k := Kit.new()
	# the entrance, in the wall of the large mesa
	var at := l.metres(PI, 33.0)
	k.xf = Transform3D(Basis(Vector3.UP, -(l.isle.dock + PI)), at)
	k.box(17, 9.0, 13, 8.0, -2.0, 0, 0x8c4a2c, 0, 0, 0.8)
	k.box(1.0, 5.6, 6.6, -0.35, -0.2, 0, BLACK)
	for z: float in [-3.7, 3.7]:
		k.box(1.6, 6.6, 1.0, -1.2, -0.8, z, WOOD)
		k.beam(Vector3(-1.2, 3.8, z), Vector3(-1.2, 5.9, z * 0.5), 0.5, WOOD)
	k.box(1.8, 1.1, 9.6, -1.2, 5.8, 0, WOOD)
	k.box(0.3, 1.5, 5.0, -1.9, 7.0, 0, 0xc9a13b)
	for z: float in [-1.6, 0.0, 1.6]:
		k.box(0.34, 0.5, 1.0, -1.92, 7.5, z, DARK)
	for z: float in [-2.6, 2.6]:
		k.box(0.3, 0.5, 0.5, -1.5, 5.1, z, 0xffd79a, 0, 0, 0, 0.0)
		l.lamp(k.xf * Vector3(-1.9, 5.3, z), 0xffd79a, 2.4)
	# rails from the entrance to the headframe
	var line := PackedVector3Array()
	var corners := [Vector2(PI, 35.0), Vector2(PI, 30.0), Vector2(2.9, 28.0), Vector2(2.62, 35.0), Vector2(2.45, 52.0), Vector2(2.42, 70.0), Vector2(2.42, 88.0)]
	var curve := Curve3D.new()
	for i in corners.size():
		var p := l.metres(corners[i].x, corners[i].y)
		var a := l.metres(corners[maxi(i - 1, 0)].x, corners[maxi(i - 1, 0)].y)
		var b := l.metres(corners[mini(i + 1, 6)].x, corners[mini(i + 1, 6)].y)
		var t := (b - a) * 0.17
		curve.add_point(Vector3(p.x, 0, p.z), Vector3(-t.x, 0, -t.z), Vector3(t.x, 0, t.z))
	var long := curve.get_baked_length()
	for i in int(long / 1.6) + 1:
		var p := curve.sample_baked(i * 1.6)
		line.append(Vector3(p.x, l.ground(p.x, p.z) + 0.25, p.z))
	for i in 3: # no steps in the way
		for q in range(1, line.size() - 1):
			line[q].y = maxf((line[q - 1].y + line[q].y * 2.0 + line[q + 1].y) / 4.0, l.ground(line[q].x, line[q].z) + 0.12)
	k.xf = Transform3D()
	for i in line.size() - 1:
		var side := (line[i + 1] - line[i]).cross(Vector3.UP).normalized()
		k.beam(line[i] - side * 1.4 - Vector3(0, 0.1, 0), line[i] + side * 1.4 - Vector3(0, 0.1, 0), 0.34, WOOD)
		for q: float in [-0.85, 0.85]:
			k.beam(line[i] + side * q + Vector3(0, 0.12, 0), line[i + 1] + side * q + Vector3(0, 0.12, 0), 0.16, 0x8b8f92)
	# wagons
	var w := Kit.new()
	w.loft([Kit.rect(-1.1, 1.1, -0.8, 0.8, 0.5), Kit.rect(-1.5, 1.5, -1.15, 1.15, 1.9)], [Kit.hex(RUST)], Kit.hex(0xc06a34))
	for i in 4:
		w.rock(Transform3D(Basis.from_scale(Vector3.ONE * 0.55), Vector3(-0.8 + i * 0.5, 2.0, 0.3 * (i % 2 * 2 - 1))), [0xb8572c, 0xd08a4a][i % 2], i + 3)
	for x: float in [-0.8, 0.8]:
		for z: float in [-0.85, 0.85]:
			w.box(0.7, 0.7, 0.2, x, 0.05, z, DARK)
	var wagons: Array[MeshInstance3D] = []
	for i in 4:
		wagons.append(l.part(w if i == 0 else Kit.new()))
		wagons[i].mesh = wagons[0].mesh
	l.movers.append(func(t: float, _dt: float, _n: float) -> void:
		var room := (line.size() - 9) * 1.6
		var lead := pingpong(t * 2.6, room)
		for i in 4:
			var f := (lead + i * 3.7) / 1.6
			var q := clampi(int(f), 0, line.size() - 2)
			var d := line[q + 1] - line[q]
			wagons[i].transform = Transform3D(Basis(Vector3.UP, -atan2(d.z, d.x)) * Basis(Vector3(0, 0, 1), asin(clampf(d.y / d.length(), -1.0, 1.0))), line[q].lerp(line[q + 1], f - q)))
	_headframe(l, k)
	# barracks and heaps of ore
	for i in 2:
		l.seat(k, 3.86 + i * 0.17, 62.0 + (i % 2) * 5.0, 0.2, 6.0, 11.0, 0x9a6a48)
		LandmarksEast.hut(k, 6.0, 11.0, 3.0, [0xb89468, 0xa88458, 0xb89468][i], 0x6a4a3a)
		l.lamp(k.xf * Vector3(-3.6, 2.8, 0), 0xffc878, 1.8)
	for q: Array in [[2.17, 84.0, 5.5], [2.24, 96.0, 4.2], [2.68, 96.0, 4.8]]:
		k.xf = Transform3D(Basis(), l.metres(q[0], q[1]))
		k.cyl(0.4, q[2], q[2] * 0.75, 0, -0.9, 0, 0x9d4a26, 7)
	_arch(l, k)
	# ladders and planks on the mesa
	k.xf = Transform3D()
	for i in 8:
		var a := PI - 0.52 + i * 0.15
		var p := l.metres(a, 0.0)
		var c := Land.spot(l.isle.coast, [PI, 0.6])
		p = l.on_ground(c + Vector2.from_angle(l.isle.dock + 0.9 + i * 0.22) * 33.5)
		if i < 7:
			var n := l.on_ground(c + Vector2.from_angle(l.isle.dock + 1.12 + i * 0.22) * 33.5)
			var up := Vector3(0, 1.4, 0)
			k.beam(p + up, n + up, 0.5, WOOD)
			k.beam(p + up * 1.8, n + up * 1.8, 0.14, WOOD)
		k.beam(p - Vector3(0, 2.0, 0), p + Vector3(0, 2.6, 0), 0.3, WOOD)
	l.part(k)


static func _headframe(l: Landmarks, k: Kit) -> void:
	var m := l.seat(k, 2.42, 84.0, 0.0, 11.0, 11.0, 0x8c6a50)
	for z: float in [-3.6, 3.6]:
		for x: float in [-3.6, 3.6]:
			k.beam(Vector3(x, 0, z), Vector3(x * 0.45, 19, z * 0.6), 0.75, RUST)
		for i in 3:
			var y := 4.5 + i * 5.0
			var s := lerpf(3.6, 1.6, y / 19.0)
			k.beam(Vector3(-s, y, z * (1.0 - y / 48.0)), Vector3(s, y, z * (1.0 - y / 48.0)), 0.4, RUST)
			k.beam(Vector3(-s, y, z * (1.0 - y / 48.0)), Vector3(s * 0.8, y + 5.0, z * (1.0 - (y + 5.0) / 48.0)), 0.25, RUST)
	for i in 3:
		var y := 4.5 + i * 5.0
		var s := lerpf(3.6, 1.6, y / 19.0)
		for x: float in [-s, s]:
			k.beam(Vector3(x, y, -3.6 * (1.0 - y / 48.0)), Vector3(x, y, 3.6 * (1.0 - y / 48.0)), 0.4, RUST)
	k.beam(Vector3(1.0, 18.5, -2.4), Vector3(12.5, 0, -2.4), 0.7, RUST) # the leaning legs
	k.beam(Vector3(1.0, 18.5, 2.4), Vector3(12.5, 0, 2.4), 0.7, RUST)
	k.box(5.4, 0.6, 6.6, 0, 18.8, 0, STEEL)
	k.beam(Vector3(0, 21.8, -2.6), Vector3(0, 21.8, 2.6), 0.4, DARK)
	for z: float in [-2.5, 2.5]:
		k.beam(Vector3(-1.8, 19.2, z), Vector3(0, 21.8, z), 0.35, RUST)
		k.beam(Vector3(1.8, 19.2, z), Vector3(0, 21.8, z), 0.35, RUST)
	k.beam(Vector3(-2.9, 21.8, 0), Vector3(-2.2, 1, 0), 0.12, DARK)
	k.box(6, 4.2, 5, -0.5, 0, 0, 0x9a5a3a)
	k.box(3.2, 3.0, 0.2, -0.5, 0, 2.55, BLACK)
	l.lamp(m * Vector3(0, 25.2, 0), 0xff4030, 2.0, 0.6)
	# the house of the engine
	k.box(7.5, 5.0, 6.5, 14.0, -1.2, 0, 0x8c4a34, 0, 0, 0, 1.0, 0x4a4746)
	for x: float in [-2.0, 0.0, 2.0]:
		k.box(1.1, 1.4, 0.1, 14.0 + x, 1.4, 3.3, WARM, 0, 0, 0, 0.5)
		k.box(1.1, 1.4, 0.1, 14.0 + x, 1.4, -3.3, WARM, 0, 0, 0, 0.5)
	k.cyl(0.6, 0.8, 8.0, 16.4, 3.0, -1.8, 0x6b3a2c, 8)
	l.vent(m * Vector3(16.4, 11.4, -1.8), "smoke", 0.9)
	var w := Kit.new()
	for i in 12:
		var a := Vector3(cos(i * TAU / 12), sin(i * TAU / 12), 0) * 2.8
		var b := Vector3(cos((i + 1) * TAU / 12), sin((i + 1) * TAU / 12), 0) * 2.8
		w.beam(a, b, 0.42, 0xc9a13b)
		if i % 2 == 0:
			w.beam(Vector3.ZERO, a, 0.2, STEEL)
	w.box(0.8, 0.8, 0.8, 0, -0.4, 0, DARK)
	var wheel := l.part(w, m * Transform3D(Basis(), Vector3(0, 21.8, 0)))
	var rest := wheel.transform
	l.movers.append(func(t: float, _dt: float, _n: float) -> void:
		wheel.transform = rest * Transform3D(Basis(Vector3(0, 0, 1), sin(t * 0.17) * 14.0), Vector3.ZERO))


## A bow of red rock that stands in the sea.
static func _arch(l: Landmarks, k: Kit) -> void:
	var a := l.isle.dock + 3.78
	var p := Vector2.from_angle(a) * (l.isle.coast.shore(a) + 5.0)
	k.xf = Transform3D(Basis(Vector3.UP, -a + 0.5), Vector3(p.x, -2.0, p.y))
	const N := 9
	var old := Vector3(-12.0, -3.0, 0)
	for i in N:
		var f := PI * (1.0 - float(i) / (N - 1))
		var c := Vector3(cos(f) * 12.0, sin(f) * 15.0 + 1.0, sin(i * 2.3) * 0.7)
		var way := (c - old).normalized()
		k.beam(old - way * 1.1, c + way * 1.1, 5.0 + absf(cos(f)) * 1.8 + (i % 2) * 0.5, [0xa4552f, 0xb8683c, 0xc77a48][i % 3])
		old = c
	k.beam(old + Vector3(0, 1.0, 0), Vector3(12.0, -3.0, 0), 6.8, 0xa4552f)
	for q: Array in [[-12.0, 6.5], [12.0, 7.5]]:
		k.rock(Transform3D(Basis.from_scale(Vector3(q[1], 4.0, q[1] * 0.9)), Vector3(q[0], 0.8, 0)), 0xa4552f, int(q[1]))


# ---------- Black Tor ----------

static func oil(l: Landmarks) -> void:
	var k := Kit.new()
	var spots := [[2.42, 44.0, 0.4], [3.14, 40.0, 1.3], [3.74, 45.0, -0.5]]
	for i in 3:
		_pool(l, k, spots[i][0] + 0.13, spots[i][1] + 5.0, 5.0 + i % 2, i)
		_pump(l, k, spots[i][0], spots[i][1], spots[i][2], i)
	_derrick(l, k, 2.27, 80.0, true)
	_derrick(l, k, 3.74, 76.0, false)
	# a well that burns: only the broken pipe is left
	k.xf = Transform3D(Basis(), l.metres(3.95, 60.0))
	_pool(l, k, 3.95, 60.0, 6.5, 7)
	k.xf = Transform3D(Basis(), l.metres(3.95, 60.0))
	k.cyl(0.6, 0.8, 2.2, 0, -0.5, 0, DARK, 7)
	k.beam(Vector3(2, 0, 1), Vector3(5, 3.2, 3), 0.4, RUST)
	k.beam(Vector3(-2, 0, 2), Vector3(-4.5, 1.8, -1), 0.4, RUST)
	l.vent(k.xf * Vector3(0, 2.0, 0), "fire", 2.6)
	l.vent(k.xf * Vector3(0, 5.5, 0), "smoke", 2.4)
	l.lamp(k.xf * Vector3(0, 3.4, 0), 0xff7a2a, 11.0)
	# two flares
	for q: Array in [[2.13, 73.0], [2.1, 80.0]]:
		k.xf = Transform3D(Basis(), l.metres(q[0], q[1]))
		k.cyl(0.35, 0.6, 15.0, 0, -0.6, 0, RUST, 7)
		k.cyl(0.6, 0.4, 1.2, 0, 14.2, 0, DARK, 7)
		for i in 3:
			var d := Vector3(cos(i * TAU / 3), 0, sin(i * TAU / 3)) * 5.0
			k.beam(Vector3(0, 11, 0), Vector3(d.x, l.ground(k.xf.origin.x + d.x, k.xf.origin.z + d.z) - k.xf.origin.y, d.z), 0.12, STEEL)
		l.vent(k.xf * Vector3(0, 15.6, 0), "fire", 1.6)
		l.lamp(k.xf * Vector3(0, 16.2, 0), 0xff9a40, 7.0)
	# pipes along the ground, with tanks at the end
	_pipe(l, k, [Vector2(2.42, 49.0), Vector2(2.36, 60.0), Vector2(2.3, 74.0)])
	_pipe(l, k, [Vector2(3.05, 36.0), Vector2(2.72, 36.0), Vector2(2.46, 40.0)])
	_pipe(l, k, [Vector2(3.74, 50.0), Vector2(3.78, 60.0), Vector2(3.76, 71.0)])
	_pipe(l, k, [Vector2(3.24, 38.0), Vector2(3.5, 39.0), Vector2(3.7, 41.5)])
	for i in 2:
		l.seat(k, 2.4 + i * 0.12, 60.0 + i, 0.0, 8.0, 8.0, 0x3d3c38)
		k.cyl(3.6, 3.7, 4.6, 0, 0, 0, 0x4a4746, 12)
		k.cyl(0.6, 3.7, 0.8, 0, 4.6, 0, 0x3a3838, 12)
		k.cyl(3.76, 3.76, 0.4, 0, 2.6, 0, 0x7d2a22, 12)
	_bomber(l, k)
	l.part(k)


## A dark pool that lies on the ground.
static func _pool(l: Landmarks, k: Kit, a: float, far: float, r: float, sd: int) -> void:
	var mid := l.metres(a, far)
	k.xf = Transform3D()
	var ring := PackedVector3Array()
	for i in 10:
		var q := r * (0.7 + 0.3 * sin(i * 2.4 + sd))
		var x := mid.x + cos(i * TAU / 10) * q
		var z := mid.z + sin(i * TAU / 10) * q
		ring.append(Vector3(x, l.ground(x, z) + 0.16, z))
	for i in 10:
		k.face(PackedVector3Array([mid + Vector3(0, 0.2, 0), ring[i], ring[(i + 1) % 10]]), Kit.hex(0x0c0c10), mid - Vector3(0, 9, 0))


static func _pump(l: Landmarks, k: Kit, a: float, far: float, turn: float, i: int) -> void:
	var m := l.seat(k, a, far, turn, 13.0, 5.0, 0x55524c)
	for z: float in [-1.5, 1.5]: # the stand
		k.beam(Vector3(-2.2, 0, z), Vector3(0, 7.4, z * 0.4), 0.5, 0x9a3a28)
		k.beam(Vector3(2.2, 0, z), Vector3(0, 7.4, z * 0.4), 0.5, 0x9a3a28)
	k.beam(Vector3(-1.2, 3.6, 0), Vector3(1.2, 3.6, 0), 0.3, 0x9a3a28)
	k.box(3.0, 2.0, 2.4, -4.6, 0, 0, STEEL)
	k.cyl(0.45, 0.6, 1.6, 5.6, 0, 0, DARK, 7)
	k.beam(Vector3(5.6, 0.4, 0), Vector3(5.6, 0.4, 2.6), 0.4, DARK)
	var arm := Kit.new()
	arm.box(10.2, 0.9, 0.8, 0.2, -0.4, 0, 0xb0482f)
	arm.loft([PackedVector3Array([Vector3(5.0, -2.0, -0.45), Vector3(6.3, -1.4, -0.45), Vector3(6.3, 1.4, -0.45), Vector3(5.0, 1.7, -0.45)]), PackedVector3Array([Vector3(5.0, -2.0, 0.45), Vector3(6.3, -1.4, 0.45), Vector3(6.3, 1.4, 0.45), Vector3(5.0, 1.7, 0.45)])], [Kit.hex(0xc9a13b)], Kit.hex(0xc9a13b))
	arm.box(1.6, 1.5, 1.5, -4.6, -0.7, 0, STEEL)
	var crank := Kit.new()
	crank.box(1.2, 4.2, 0.4, 0, -1.4, 1.35, DARK)
	crank.box(1.2, 4.2, 0.4, 0, -1.4, -1.35, DARK)
	crank.box(1.9, 1.6, 0.5, 0, 1.6, 1.4, 0x9a3a28)
	crank.box(1.9, 1.6, 0.5, 0, 1.6, -1.4, 0x9a3a28)
	var bar := Kit.new()
	bar.box(0.12, 1.0, 0.12, 0, 0, 0, STEEL)
	var top := l.part(arm, m * Transform3D(Basis(), Vector3(0, 7.8, 0)))
	var wheel := l.part(crank, m * Transform3D(Basis(), Vector3(-4.6, 2.6, 0)))
	var rod := l.part(bar, m)
	var r0 := top.transform
	var r1 := wheel.transform
	l.movers.append(func(t: float, _dt: float, _n: float) -> void:
		var f := t * 1.15 + i * 2.1
		var tilt := sin(f) * 0.24
		top.transform = r0 * Transform3D(Basis(Vector3(0, 0, 1), tilt), Vector3.ZERO)
		wheel.transform = r1 * Transform3D(Basis(Vector3(0, 0, 1), -f), Vector3.ZERO)
		var end := 7.8 + sin(tilt) * 5.6 - 1.4
		rod.transform = m * Transform3D(Basis.from_scale(Vector3(1, maxf(end - 1.4, 0.2), 1)), Vector3(5.75, 1.4, 0)))


static func _derrick(l: Landmarks, k: Kit, a: float, far: float, works: bool) -> void:
	var m := l.seat(k, a, far, 0.4, 10.0, 10.0, 0x45433e)
	LandmarksEast._tower(k, Vector3.ZERO, 3.8, 0.9, 24.0, 0x5a5450 if works else 0x3a3533)
	k.box(3.0, 1.2, 3.0, 0, 24.0, 0, DARK)
	k.box(4.0, 3.0, 3.2, 0.4, 0, 0, STEEL)
	k.cyl(0.35, 0.35, 17.0, 0, 3.0, 0, DARK, 6)
	k.box(3.4, 2.6, 5.2, -0.4, 0, 5.2, 0x6b5a48)
	l.lamp(m * Vector3(0, 26.0, 0), 0xff4030, 2.2, 0.3 if works else 0.75)
	if works:
		l.lamp(m * Vector3(2.4, 4.0, 2.4), 0xffd79a, 2.4)
	else:
		l.vent(m * Vector3(0, 5.0, 0), "smoke", 1.4)


static func _pipe(l: Landmarks, k: Kit, way: Array) -> void:
	k.xf = Transform3D()
	for i in way.size() - 1:
		var n := ceili(l.metres(way[i].x, way[i].y).distance_to(l.metres(way[i + 1].x, way[i + 1].y)) / 4.0)
		for q in n:
			var a: Vector2 = way[i].lerp(way[i + 1], float(q) / n)
			var b: Vector2 = way[i].lerp(way[i + 1], float(q + 1) / n)
			var p := l.metres(a.x, a.y) + Vector3(0, 0.9, 0)
			k.beam(p, l.metres(b.x, b.y) + Vector3(0, 0.9, 0), 0.6, 0x1f2022)
			k.beam(p - Vector3(0, 1.4, 0), p, 0.35, RUST)


## An old bomber on the beach next to the dock. One wing is broken.
static func _bomber(l: Landmarks, k: Kit) -> void:
	const PAINT := 0x5f6650
	var p := l.metres(0.31, 96.0)
	var m := Transform3D(Basis(Vector3.UP, -(l.isle.dock + 0.31) + 2.3) * Basis(Vector3(0, 0, 1), -0.07) * Basis(Vector3.RIGHT, 0.1), p + Vector3(0, 1.0, 0))
	k.xf = m
	k.tube(1.35, 11.0, 1.5, 0.4, 0, PAINT, 8)
	k.tube(0.5, 2.6, 8.2, 0.3, 0, 0x8fa3a8, 8, 0.0, 0.0, 1.35)
	k.box(2.2, 0.9, 1.3, 4.6, 1.4, 0, 0x8fa3a8, 0, 0, 0.3)
	k.wedge([-1.0, 2.6, -11.5, 0], -0.1, [-0.6, 2.0, -11.0, 0], 0.4, PAINT)
	k.wedge([-1.0, 2.6, 0, 4.2], -0.1, [-0.6, 2.0, 0, 4.0], 0.4, PAINT)
	for z: float in [-3.6, -7.2, 3.2]:
		k.tube(0.65, 3.0, 2.2, 0.0, z, 0x4a4f42, 7)
		k.box(0.12, 3.4, 0.3, 3.8, -1.7, z, DARK, 0, 0.0)
	k.ball(0.9, 0.5, 1.5, 0, 0x3a3f38, 7)
	# the tail broke off and lies behind it
	k.xf = m * Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3(0, 0, 1), 0.12), Vector3(-9.0, 0.2, 1.6))
	k.tube(1.3, 6.0, 0, 0.2, 0, PAINT, 8, 0.0, 0.0, 0.55)
	k.wedge([-3.2, -1.0, -4.2, 4.2], 0.4, [-3.0, -1.4, -4.0, 4.0], 0.7, PAINT)
	k.wedge([-3.4, -0.8, -0.2, 0.2], 0.6, [-3.4, -2.0, -0.15, 0.15], 4.2, 0x7d2a22)
	k.xf = Transform3D(Basis(Vector3.UP, 0.9) * Basis(Vector3.RIGHT, 0.14), l.metres(0.44, 90.0) + Vector3(0, 0.35, 0))
	k.wedge([-1.3, 1.3, -3.6, 3.6], -0.1, [-1.0, 0.9, -3.4, 3.4], 0.35, PAINT)
