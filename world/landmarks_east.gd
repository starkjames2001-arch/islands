class_name LandmarksEast
extends RefCounted
## Landmarks of Anvil, Skerry, Lantern, Black Tor, Redoubt and Kettle.
## Angles are measured from the dock, places in metres from the middle of the island.

const WOOD := 0x6e5236
const PLANK := 0x8d7859
const STEEL := 0x4c5257
const RUST := 0x7a4a34
const DARK := 0x23282c
const WARM := 0xffc878
const WHITE := 0xe4e0d4


static func build(l: Landmarks, id: String) -> void:
	match id:
		"anvil": LandmarksMine.build(l)
		"skerry": _skerry(l)
		"lantern": _lantern(l)
		"blacktor": LandmarksMine.oil(l)
		"redoubt": LandmarksFort.redoubt(l)
		"kettle": LandmarksFort.kettle(l)


## A bridge of planks and rope that hangs between two places on the ground.
static func rope_bridge(k: Kit, a: Vector3, b: Vector3) -> void:
	k.xf = Transform3D()
	var side := (b - a).cross(Vector3.UP).normalized() * 0.95
	for p: Vector3 in [a, b]:
		for q: float in [-1.0, 1.0]:
			k.beam(p + side * q - Vector3(0, 3.6, 0), p + side * q + Vector3(0, 2.2, 0), 0.34, WOOD)
	var n := ceili(a.distance_to(b) / 0.8)
	var old := a
	for i in range(1, n + 1):
		var f := float(i) / n
		var p := a.lerp(b, f) - Vector3(0, sin(f * PI) * a.distance_to(b) * 0.09, 0)
		k.beam(p - side, p + side, 0.24, PLANK if i % 3 else WOOD)
		if i % 2 == 0 or i == n:
			for q: float in [-1.0, 1.0]:
				k.beam(old + side * q + Vector3(0, 1.3, 0), p + side * q + Vector3(0, 1.3, 0), 0.1, 0xa08c64)
				k.beam(p + side * q, p + side * q + Vector3(0, 1.3, 0), 0.06, 0xa08c64)
			old = p


## A long low building with a roof and windows that are lit at night. The door side is -x.
static func hut(k: Kit, w: float, d: float, h: float, wall: int, roof: int) -> void:
	k.box(w, h, d, 0, 0, 0, wall)
	k.loft([Kit.rect(-w / 2 - 0.4, w / 2 + 0.4, -d / 2 - 0.4, d / 2 + 0.4, h), Kit.rect(-0.12, 0.12, -d / 2 - 0.4, d / 2 + 0.4, h + w * 0.42)], [Kit.hex(roof)], Kit.hex(roof))
	var n := maxi(1, int(d / 2.8))
	for i in n:
		var z := (i - (n - 1) / 2.0) * 2.6
		for x: float in [-1.0, 1.0]:
			if x < 0 and i == n / 2:
				k.box(0.1, h * 0.75, 1.1, -w / 2 - 0.03, 0, z, WOOD)
			else:
				k.box(0.1, 0.95, 0.95, x * (w / 2 + 0.03), h * 0.42, z, WARM, 0, 0, 0, 0.5)


# ---------- Skerry: the oil rig, the wrecked ship ----------

static func _skerry(l: Landmarks) -> void:
	var k := Kit.new()
	# the rig stands in the sea behind the island
	var p := Vector2.from_angle(l.isle.dock + PI) * 108.0
	var rig := Transform3D(Basis(Vector3.UP, -(l.isle.dock + PI) + 0.35), Vector3(p.x, 0, p.y))
	k.xf = rig
	const Y := 13.0
	for x: float in [-9.0, 9.0]:
		for z: float in [-7.0, 7.0]:
			k.cyl(1.0, 1.2, Y + 6.0, x, -6.0, z, 0xb08a3c, 8)
			k.cyl(1.35, 1.35, 0.7, x, 1.2, z, RUST, 8)
	for y: float in [1.5, 7.0]:
		for z: float in [-7.0, 7.0]:
			k.beam(Vector3(-9, y, z), Vector3(9, y + 5.0, z), 0.4, RUST)
			k.beam(Vector3(9, y, z), Vector3(-9, y + 5.0, z), 0.4, RUST)
		for x: float in [-9.0, 9.0]:
			k.beam(Vector3(x, y, -7), Vector3(x, y + 5.0, 7), 0.4, RUST)
			k.beam(Vector3(x, y, 7), Vector3(x, y + 5.0, -7), 0.4, RUST)
	k.box(26, 1.4, 21, 0, Y, 0, 0x8b7440, 0, 0, 0, 1.0, 0x5d6064)
	k.box(20, 0.9, 16, 0, Y - 1.8, 0, STEEL)
	k.rail(PackedVector3Array([Vector3(-12.8, Y + 1.4, -10.3), Vector3(12.8, Y + 1.4, -10.3), Vector3(12.8, Y + 1.4, 10.3), Vector3(-12.8, Y + 1.4, 10.3), Vector3(-12.8, Y + 1.4, -10.3)]), 1.2, 3.2, 0xd9a93a, 0.12)
	# living block with a landing place on the roof
	k.box(8, 3.2, 9, -7.5, Y + 1.4, 4.6, 0xc9c5b6)
	k.box(8, 3.0, 9, -7.5, Y + 4.7, 4.6, 0xb9b5a6)
	for y: float in [2.6, 5.8]:
		for i in 3:
			k.box(0.1, 1.0, 1.4, -11.55, Y + y, 2.0 + i * 2.6, WARM, 0, 0, 0, 0.5)
			k.box(1.4, 1.0, 0.1, -10.0 + i * 2.5, Y + y, 9.15, WARM, 0, 0, 0, 0.5)
	k.cyl(5.4, 4.6, 0.6, -7.5, Y + 8.0, 4.6, 0x4f5a55, 8)
	k.mark(-9.1, -8.5, 2.8, 6.4, Y + 8.64, 0xe6e2d4)
	k.mark(-6.5, -5.9, 2.8, 6.4, Y + 8.64, 0xe6e2d4)
	k.mark(-8.5, -6.5, 4.3, 4.9, Y + 8.64, 0xe6e2d4)
	# the drill tower
	_tower(k, Vector3(3.0, Y + 1.4, -2.0), 3.6, 0.9, 20.0, 0xa8482f)
	k.box(3.0, 1.6, 3.0, 3.0, Y + 20.8, -2.0, STEEL)
	k.box(5.0, 2.8, 5.0, 3.0, Y + 1.4, -2.0, 0x646a6d)
	for i in 3:
		k.cyl(1.5, 1.5, 3.6, 10.2, Y + 1.4, -6.8 + i * 3.4, [0xb9bcb8, 0xa3a7a4, 0xb0633a][i], 9)
	k.tube(0.35, 9, 5.5, Y + 2.2, 6.6, 0xb08a3c)
	k.tube(0.35, 9, 5.5, Y + 2.2, 7.8, RUST)
	# the arm with the flare
	k.beam(Vector3(11, Y + 1.0, -9), Vector3(20.5, Y + 10.0, -15), 0.6, RUST)
	k.beam(Vector3(12.8, Y + 1.0, -6), Vector3(20.5, Y + 9.4, -15), 0.35, RUST)
	k.beam(Vector3(8, Y + 1.0, -10.3), Vector3(20.5, Y + 9.4, -15), 0.35, RUST)
	k.cyl(0.5, 0.35, 1.6, 20.5, Y + 9.6, -15, DARK, 6)
	l.vent(rig * Vector3(20.5, Y + 11.4, -15), "fire", 1.7)
	l.lamp(rig * Vector3(3.0, Y + 23.2, -2.0), 0xff4030, 2.0, 0.4)
	l.lamp(rig * Vector3(20.5, Y + 12.0, -15), 0xff9a40, 7.0)
	for q: float in [-1.0, 1.0]:
		l.lamp(rig * Vector3(-12.6, Y + 3.0, q * 10.0), 0xffd79a, 2.2)
		l.lamp(rig * Vector3(12.6, Y + 3.0, q * 10.0), 0xffd79a, 2.2)
	# a crane on the deck that turns
	k.cyl(0.9, 1.1, 4.5, -3.0, Y + 1.4, -8.0, 0xc9a13b, 8)
	var c := Kit.new()
	c.box(2.2, 1.8, 2.0, -0.4, 0, 0, 0xc9a13b)
	c.box(0.1, 0.9, 1.4, 0.75, 0.6, 0, WARM, 0, 0, 0, 0.5)
	c.beam(Vector3(0.6, 1.0, 0), Vector3(13, 6.5, 0), 0.5, 0xc9a13b)
	c.beam(Vector3(-1, 3.0, 0), Vector3(13, 6.5, 0), 0.12, DARK)
	c.beam(Vector3(-1, 1.6, 0), Vector3(-1, 3.0, 0), 0.4, 0xc9a13b)
	c.beam(Vector3(13, 6.5, 0), Vector3(13, 0.5, 0), 0.1, DARK)
	c.box(1.6, 1.3, 1.6, 13, -0.8, 0, RUST)
	var crane := l.part(c, rig * Transform3D(Basis(), Vector3(-3.0, Y + 5.9, -8.0)))
	var rest := crane.transform
	l.movers.append(func(t: float, _dt: float, _n: float) -> void:
		crane.transform = rest * Transform3D(Basis(Vector3.UP, 1.9 + sin(t * 0.13) * 1.1), Vector3.ZERO))

	# the wreck: a freighter in two parts on the rocks of the bay
	_wreck(l, k)
	# bridges between the fingers of rock
	rope_bridge(k, l.metres(0.47, 74.0) + Vector3(0, 2.6, 0), l.metres(1.1, 73.0) + Vector3(0, 2.6, 0))
	rope_bridge(k, l.metres(1.36, 72.0) + Vector3(0, 2.6, 0), l.metres(1.93, 64.0) + Vector3(0, 2.6, 0))
	# the beacon
	l.seat(k, 4.18, 71.0, 0.0, 4.2, 4.2, 0x77756c)
	k.cyl(1.1, 1.6, 8.0, 0, 0, 0, 0xb8442f, 8)
	k.cyl(1.42, 1.5, 2.0, 0, 2.4, 0, WHITE, 8)
	k.cyl(1.7, 1.5, 0.4, 0, 8.0, 0, STEEL, 8)
	k.cyl(0.8, 0.8, 1.3, 0, 8.4, 0, 0x8fe0c0, 8, 0.0)
	k.cyl(0.1, 1.2, 0.9, 0, 9.7, 0, 0xb8442f, 8)
	l.lamp(k.xf * Vector3(0, 9.1, 0), 0x5affc0, 5.0, 0.7)
	# barrels and a shed at the small beach
	for i in 11:
		var q := l.metres(6.05 + (i % 4) * 0.032, 57.0 + (i / 4) * 1.7)
		k.xf = Transform3D(Basis(), q)
		if i == 7:
			k.tube(0.6, 1.6, 0, 0.55, 0, 0xb08a3c, 8, 0.0, 0.7)
		else:
			k.cyl(0.6, 0.6, 1.6, 0, -0.1, 0, [0xb0502f, 0x3f6f74, 0xb08a3c][i % 3], 8)
	l.part(k)


## Four legs that come together, with cross beams. low, high: half of the width.
static func _tower(k: Kit, at: Vector3, low: float, high: float, h: float, c: int) -> void:
	var n := 4
	for i in n:
		var y0 := h * i / n
		var y1 := h * (i + 1) / n
		var r0 := lerpf(low, high, float(i) / n)
		var r1 := lerpf(low, high, float(i + 1) / n)
		for q in 4:
			var a := Vector3([-1, 1, 1, -1][q], 0, [-1, -1, 1, 1][q])
			var b := Vector3([1, 1, -1, -1][q], 0, [-1, 1, 1, -1][q])
			k.beam(at + a * r0 + Vector3(0, y0, 0), at + a * r1 + Vector3(0, y1, 0), 0.42, c)
			k.beam(at + a * r0 + Vector3(0, y0, 0), at + b * r1 + Vector3(0, y1, 0), 0.22, c)
			k.beam(at + a * r1 + Vector3(0, y1, 0), at + b * r1 + Vector3(0, y1, 0), 0.25, c)


static func _hull(k: Kit, x0: float, x1: float, bow: bool) -> void:
	var line := func(y: float, w: float, nose: float) -> PackedVector3Array:
		var tip := x1 + nose
		var end := 0.2 if bow else w
		return PackedVector3Array([Vector3(x0, y, -w), Vector3(lerpf(x0, x1, 0.55), y, -w), Vector3(tip, y, -end), Vector3(tip, y, end), Vector3(lerpf(x0, x1, 0.55), y, w), Vector3(x0, y, w)])
	k.loft([line.call(-3.0, 3.2, -2.0), line.call(1.0, 4.6, 0.0), line.call(4.6, 5.0, 1.2 if bow else 0.0)], [Kit.hex(0x5a2f25), Kit.hex(0x6b5145)], Kit.hex(0x6f5a48))


static func _wreck(l: Landmarks, k: Kit) -> void:
	var a := Vector2.from_angle(l.isle.dock + 2.44) * 72.0
	var base := Transform3D(Basis(Vector3.UP, -(l.isle.dock + 2.44) + 1.0), Vector3(a.x, 0.4, a.y))
	k.xf = base * Transform3D(Basis(Vector3(0, 0, 1), 0.16) * Basis(Vector3.RIGHT, 0.30), Vector3(9, 0, 0))
	_hull(k, -9, 12, true)
	k.box(1.0, 9, 1.0, 3, 4.6, 0, 0x7d6a52)
	k.beam(Vector3(3, 12.5, 0), Vector3(-5, 7.5, 2), 0.4, 0x7d6a52)
	k.box(5, 1.0, 5, -3, 4.6, 0, RUST)
	for i in 3: # open ribs at the break
		k.beam(Vector3(-9.0 - i * 1.3, -2, -4.2), Vector3(-9.0 - i * 1.3, 4.0 - i, -4.8), 0.35, RUST)
		k.beam(Vector3(-9.0 - i * 1.3, -2, 4.2), Vector3(-9.0 - i * 1.3, 3.0 - i, 4.8), 0.35, RUST)
	k.xf = base * Transform3D(Basis(Vector3.UP, 0.45) * Basis(Vector3.RIGHT, -0.22) * Basis(Vector3(0, 0, 1), -0.12), Vector3(-16, -0.6, -2))
	_hull(k, -9, 6, false)
	k.box(6, 3.4, 7, -4.5, 4.6, 0, 0xa89f8e)
	k.box(5, 2.6, 6, -4.8, 8.0, 0, 0x988f7e)
	for z: float in [-2.0, 0.0, 2.0]:
		k.box(0.1, 0.9, 1.1, -2.27, 8.8, z, DARK)
	k.cyl(1.1, 1.3, 4.2, -6.5, 10.6, 0, RUST, 8)


# ---------- Lantern: the lighthouse and the village ----------

static func _lantern(l: Landmarks) -> void:
	var k := Kit.new()
	l.seat(k, PI, 94.0, 0.0, 9.0, 9.0, 0x8d887a)
	var top := k.xf
	k.cyl(4.6, 5.0, 1.4, 0, 0, 0, 0x9a9484, 12)
	for i in 6: # red and white rings
		var r0 := 3.4 - i * 0.26
		k.cyl(r0 - 0.26, r0, 3.8, 0, 1.4 + i * 3.8, 0, WHITE if i % 2 else 0xb8372a, 12)
	k.cyl(3.0, 2.2, 0.7, 0, 24.2, 0, 0x3d444a, 12)
	k.rail(_ring(2.8, 24.9), 1.1, 1.4, 0x3d444a, 0.09)
	k.cyl(1.45, 1.45, 2.7, 0, 24.9, 0, 0xffe2a0, 10, 0.5)
	for i in 5:
		k.beam(Vector3(cos(i * TAU / 5) * 1.5, 24.9, sin(i * TAU / 5) * 1.5), Vector3(cos(i * TAU / 5) * 1.5, 27.6, sin(i * TAU / 5) * 1.5), 0.18, 0x3d444a)
	k.cyl(0.15, 2.1, 1.7, 0, 27.6, 0, 0xb8372a, 12)
	k.ball(0.35, 0, 29.5, 0, 0xd9a93a, 6)
	k.box(1.4, 2.4, 0.3, -3.6, 1.0, 0, WOOD, PI / 2)
	for i in 4:
		k.box(0.3, 1.0, 0.8, -3.15 + i * 0.26, 6.0 + i * 4.0, 0, WARM, 0, 0, 0, 0.5)
	# the house of the keeper
	l.seat(k, PI - 0.115, 86.0, 0.3, 5.0, 6.4, 0x8d887a)
	hut(k, 5.0, 6.4, 2.8, WHITE, 0xa8432f)
	k.box(0.8, 2.6, 0.8, 1.2, 3.0, 1.8, 0x8d5a44)
	var beams: Array[MeshInstance3D] = []
	var head := Node3D.new()
	head.position = top * Vector3(0, 26.2, 0)
	l.add_child(head)
	for i in 2:
		var b := l.light_beam(Vector3.ZERO, 170.0, 13.0, Color(1.0, 0.86, 0.55), head)
		b.basis = Basis(Vector3.UP, i * PI) * Basis(Vector3(0, 0, 1), -0.035)
		beams.append(b)
	l.lamp(top * Vector3(0, 26.2, 0), 0xffe2a0, 9.0)
	l.movers.append(func(t: float, _dt: float, night: float) -> void:
		head.rotation.y = t * 0.42
		for b in beams:
			Landmarks.strength(b, night))

	# the village: a street from the command building to the lighthouse
	const ROOFS := [0xa8432f, 0x5f6f78, 0x8c5a34, 0xa8432f, 0x6d7a4a, 0x5f6f78]
	const WALLS := [0xe0d8c2, 0xc9b48c, 0xd8c8a8, 0xb9c4c2, 0xe0d8c2, 0xd0a878]
	for i in 6:
		var far: float = [36.0, 49.0, 62.0][i / 2] + (i % 2) * 2.0
		var off := 10.0 * (-1.0 if i % 2 else 1.0)
		var w := 5.6 + (i * 7 % 3) * 0.6
		var d := 7.0 + (i * 5 % 3) * 0.9
		l.seat(k, PI + atan2(off, far), Vector2(far, off).length(), (PI / 2 if off > 0 else -PI / 2) - atan2(off, far), w, d, 0x8d887a)
		hut(k, w, d, 3.2 if i != 2 else 5.4, WALLS[i], ROOFS[i])
		k.box(0.9, 2.4, 0.9, 1.0, 4.0 if i != 2 else 6.4, d * 0.28, 0x7d6a5c)
		l.lamp(k.xf * Vector3(-w / 2 - 0.5, 2.6, 0.9), 0xffc878, 1.6)
		if i == 0 or i == 5:
			l.vent(k.xf * Vector3(1.0, 7.0 if i != 2 else 9.2, d * 0.28), "smoke", 0.22)
	# a small hall with a bell tower at the end of the street
	l.seat(k, PI + 0.27, 73.0, -PI / 2, 6.0, 9.0, 0x8d887a)
	hut(k, 6.0, 9.0, 4.2, 0xe0d8c2, 0x5f6f78)
	k.box(3.0, 9.0, 3.0, 0, 0, 5.6, 0xe0d8c2)
	k.cyl(0.05, 2.5, 4.2, 0, 9.0, 5.6, 0x5f6f78, 4)
	k.box(1.0, 1.6, 3.1, 0, 6.6, 5.6, DARK)
	# the well and the walls of the gardens, along the ground
	k.xf = Transform3D(Basis(), l.metres(PI, 43.0))
	k.cyl(1.1, 1.2, 1.0, 0, -0.2, 0, 0x9a9484, 8)
	for q: float in [-0.9, 0.9]:
		k.beam(Vector3(q, 0.6, 0), Vector3(q, 2.5, 0), 0.16, WOOD)
	k.cyl(0.1, 1.5, 0.9, 0, 2.5, 0, 0x8c5a34, 4)
	k.xf = Transform3D()
	for s: float in [-1.0, 1.0]:
		var line := [Vector2(29, 17), Vector2(43, 17.5), Vector2(56, 17.5), Vector2(69, 17)]
		for i in 3:
			ground_wall(l, k, _from_back(l, line[i] * Vector2(1, s)), _from_back(l, line[i + 1] * Vector2(1, s)), 0.9, 0.6, 0x9a9484)
			ground_wall(l, k, _from_back(l, line[i] * Vector2(1, s)), _from_back(l, line[i] * Vector2(1, s * 0.82)), 0.9, 0.6, 0x9a9484)
	# boats on the beach of the bay
	for i in 4:
		var a: float = [2.29, 2.38, 2.47, 3.98][i]
		var q := l.metres(a, l.isle.coast.shore(l.isle.dock + a) + 1.0)
		k.xf = Transform3D(Basis(Vector3.UP, -(l.isle.dock + a) + 0.2 * i - 0.3) * Basis(Vector3.RIGHT, 0.16 - 0.1 * i), Vector3(q.x, maxf(q.y, -0.6) + 0.25, q.z))
		var c: int = [0x3f6f86, 0xb8372a, 0xe0d8c2, 0x4f7a58][i]
		k.loft([_boat(0.55, 0.0), _boat(1.0, 1.1)], [Kit.hex(c)], Kit.hex(0x8d7859))
		k.beam(Vector3(0.6, 1.0, 0), Vector3(0.6, 4.6, 0), 0.14, WOOD)
	_mill(l, k)
	l.part(k)


static func _ring(r: float, y: float) -> PackedVector3Array:
	var p := Kit.circle(r, 10, y)
	p.append(p[0])
	return p


static func _boat(s: float, y: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(-2.8 * s, y, -0.9 * s), Vector3(1.2 * s, y, -1.1 * s), Vector3(3.4 * s, y + 0.2, 0), Vector3(1.2 * s, y, 1.1 * s), Vector3(-2.8 * s, y, 0.9 * s)])


## [metres behind the middle, metres to the side] -> a point on the island
static func _from_back(l: Landmarks, p: Vector2) -> Vector2:
	return p.rotated(l.isle.dock + PI)


## A wall that follows the ground in steps.
static func ground_wall(l: Landmarks, k: Kit, a: Vector2, b: Vector2, h: float, w: float, c: int, teeth := false) -> void:
	k.xf = Transform3D()
	var n := maxi(1, roundi(a.distance_to(b) / 3.2))
	var step := a.distance_to(b) / n
	for i in n:
		var p := a.lerp(b, float(i) / n)
		var q := a.lerp(b, float(i + 1) / n)
		var y0 := l.ground(p.x, p.y)
		var y1 := l.ground(q.x, q.y)
		var m := (p + q) / 2
		var low := minf(minf(y0, y1), l.ground(m.x, m.y)) - 0.8
		var top := maxf(maxf(y0, y1), l.ground(m.x, m.y)) + h
		var turn := -(b - a).angle()
		k.box(step + 0.05, top - low, w, m.x, low, m.y, c, turn)
		if teeth:
			k.box(step * 0.5, 0.8, w * 1.1, m.x, top, m.y, c, turn)


static func _mill(l: Landmarks, k: Kit) -> void:
	l.seat(k, 0.62, 37.0, PI, 6.0, 6.0, 0x8d887a)
	k.cyl(2.0, 3.0, 8.5, 0, 0, 0, WHITE, 8)
	k.cyl(0.3, 2.4, 2.4, 0, 8.5, 0, 0x8c5a34, 8)
	k.box(1.2, 2.0, 0.2, 2.75, 0, 0, WOOD, PI / 2)
	for y: float in [3.2, 6.0]:
		k.box(0.3, 1.0, 0.8, 2.75 - y * 0.12, y, 0, WARM, 0, 0, 0, 0.5)
	k.beam(Vector3(0, 8.9, 0), Vector3(3.2, 8.9, 0), 0.45, WOOD)
	var s := Kit.new()
	for i in 4:
		s.xf = Transform3D(Basis(Vector3.RIGHT, i * PI / 2), Vector3.ZERO)
		s.beam(Vector3(0, 0, 0), Vector3(0, 7.2, 0), 0.24, WOOD)
		s.box(0.12, 5.4, 1.5, 0.05, 1.6, 0.8, 0xd8ccb0)
		for y: float in [2.6, 4.2, 5.8]:
			s.box(0.18, 0.14, 1.6, 0.06, y, 0.8, WOOD)
	s.xf = Transform3D()
	s.ball(0.5, 0, 0, 0, WOOD, 6)
	var sails := l.part(s, k.xf * Transform3D(Basis(), Vector3(3.3, 8.9, 0)))
	var rest := sails.transform
	l.movers.append(func(t: float, _dt: float, _n: float) -> void:
		sails.transform = rest * Transform3D(Basis(Vector3.RIGHT, t * 0.75), Vector3.ZERO))
