class_name LandmarksWest
extends RefCounted
## The landmarks of the six islands in the west. a: angle from the dock, part: 0 = middle, 1 = coast.

const WOOD := 0x7a5a3c
const PLANK := 0x8d7859
const RUST := 0x8a4a30
const IRON := 0x4a4746
const DARK := 0x3d444a
const BLACK := 0x23282c
const STEEL := 0x9aa3a8
const WHITE := 0xe4e6e2
const RED := 0xb0402c
const YELLOW := 0xd9a93a
const WARM := 0xffd79a
const GLASS := 0x1c2a33
const BRICK := 0x7d4a38
const LAVA := 0xff6a1f


static func build(l: Landmarks, id: String) -> void:
	match id:
		"cinder": _cinder(l)
		"saltmarsh": _saltmarsh(l)
		"foundry": _foundry(l)
		"harrow": _harrow(l)
		"tern": _tern(l)
		"maren": _maren(l)


# ---------- small helpers ----------

static func _p(l: Landmarks, a: float, part: float) -> Vector2:
	return Land.spot(l.isle.coast, [a, part])


static func _th(l: Landmarks, a: float) -> float:
	return l.isle.dock + a


## Turned to th, at p, at the height y.
static func _at(p: Vector2, y: float, th: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -th), Vector3(p.x, y, p.y))


## A roof with its ridge along x.
static func _roof(k: Kit, w: float, d: float, y: float, h: float, c: int, x := 0.0, z := 0.0, hip := 0.0) -> void:
	var col := Kit.hex(c)
	k.loft([Kit.rect(x - w / 2, x + w / 2, z - d / 2, z + d / 2, y), Kit.rect(x - w / 2 + hip, x + w / 2 - hip, z - 0.06, z + 0.06, y + h)], [col], col)


## Walls, a roof, a door and lit windows on the side +z. k.xf is the place.
static func _house(k: Kit, w: float, d: float, h: float, wall: int, roof: int, chimney := true) -> void:
	k.box(w, h, d, 0, 0, 0, wall)
	_roof(k, w + 0.7, d + 0.8, h - 0.05, d * 0.42, roof)
	for s: float in [-1.0, 1.0]: # the walls below the roof
		k.wedge([s * (w / 2 - 0.1) - 0.1, s * (w / 2 - 0.1) + 0.1, -d / 2, d / 2], h - 0.05, [s * (w / 2 - 0.1) - 0.1, s * (w / 2 - 0.1) + 0.1, -0.1, 0.1], h + d * 0.36, wall)
		k.box(0.06, 1.0, 1.0, s * (w / 2 + 0.02), h * 0.4, 0, WARM, 0, 0, 0, 0.5)
	for s: float in [-1.0, 1.0]:
		k.box(1.0, 2.0, 0.08, 0, 0, s * (d / 2 + 0.03), 0x5a4330)
		for x: float in [-w * 0.32, w * 0.32]:
			k.box(1.0, 1.0, 0.08, x, h * 0.4, s * (d / 2 + 0.03), WARM, 0, 0, 0, 0.5)
	if chimney:
		k.box(0.7, 1.6, 0.7, w * 0.28, h + d * 0.2, -d * 0.12, 0x8d7a68)


static func _pipe(k: Kit, pts: PackedVector3Array, w: float, c: int) -> void:
	for i in pts.size() - 1:
		k.beam(pts[i], pts[i + 1], w, c)


## Is there room for a small house? Not near building places, old houses, tracks and the coast.
static func _free(l: Landmarks, p: Vector2, room: float) -> bool:
	for q in l.isle.pads:
		if q.distance_to(p) < 11.0 + room:
			return false
	for q in l.isle.solid:
		if q.distance_to(p) < 6.0 + room:
			return false
	return l.isle.road(p) > 2.5 + room and l.isle.coast.along(p) > room


## A small open boat. Its middle is at the water line.
static func _boat(c: int, mast := false) -> Kit:
	var k := Kit.new()
	k.loft([PackedVector3Array([Vector3(-2.2, -0.5, -0.5), Vector3(1.6, -0.5, -0.4), Vector3(2.4, -0.4, 0), Vector3(1.6, -0.5, 0.4), Vector3(-2.2, -0.5, 0.5)]),
		PackedVector3Array([Vector3(-2.6, 0.55, -1.0), Vector3(1.8, 0.65, -0.95), Vector3(3.3, 0.95, 0), Vector3(1.8, 0.65, 0.95), Vector3(-2.6, 0.55, 1.0)])], [Kit.hex(c)], Kit.hex(0x5a4a38))
	for x: float in [-1.2, 0.5]:
		k.box(0.4, 0.12, 1.7, x, 0.62, 0, 0xa88c60)
	if mast:
		k.box(1.5, 1.3, 1.2, -1.2, 0.6, 0, WHITE)
		k.box(0.08, 0.5, 0.9, -0.42, 1.2, 0, GLASS)
		k.beam(Vector3(0.4, 0.6, 0), Vector3(0.4, 4.6, 0), 0.14, WOOD)
		k.beam(Vector3(0.4, 4.4, 0), Vector3(-2.4, 2.8, 0), 0.08, WOOD)
	return k


## Boats that move with the water. rows: [place, angle, colour, mast]
static func _boats(l: Landmarks, rows: Array) -> void:
	var all := []
	for q: Array in rows:
		all.append(l.part(_boat(q[2], q[3]), _at(q[0], IslandHeight.SEA + 0.1, q[1])))
	l.movers.append(func(t: float, _dt: float, _night: float) -> void:
		for i in all.size():
			var o: MeshInstance3D = all[i]
			o.position.y = IslandHeight.SEA + 0.1 + sin(t * 1.1 + i * 1.9) * 0.14
			o.rotation.x = sin(t * 0.9 + i * 2.3) * 0.07
			o.rotation.z = sin(t * 0.7 + i) * 0.03)


## A walkway of planks on posts from a to b, at the height y.
static func _walkway(k: Kit, a: Vector2, b: Vector2, y: float, w := 1.8, rail := false) -> void:
	k.xf = Transform3D()
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	var long := a.distance_to(b)
	k.xf = _at((a + b) / 2.0, y, d.angle())
	k.box(long, 0.22, w, 0, -0.22, 0, PLANK)
	for i in int(long / 1.6):
		k.mark(-long / 2 + i * 1.6, -long / 2 + i * 1.6 + 0.8, -w / 2, w / 2, 0.02, 0x7d6a4e)
	k.xf = Transform3D()
	for i in int(long / 5.0) + 1:
		for s: float in [-1.0, 1.0]:
			var q := a + d * minf(i * 5.0 + 0.4, long - 0.2) + n * s * (w / 2 - 0.1)
			k.cyl(0.16, 0.16, y + 4.2, q.x, -3.4, q.y, 0x5b4a39, 5)
	if rail:
		var o := n * (w / 2)
		k.rail(PackedVector3Array([Vector3(a.x + o.x, y, a.y + o.y), Vector3(b.x + o.x, y, b.y + o.y)]), 1.0, 3.0, WOOD)


## A lattice mast with red and white parts. k.xf is the place.
static func _mast(k: Kit, h: float, w := 1.2) -> void:
	var n := int(h / 4.0)
	for i in n:
		var c := RED if i % 2 else WHITE
		var y0 := i * h / n
		var y1 := (i + 1) * h / n
		var w0 := w * (1.0 - 0.75 * i / n)
		var w1 := w * (1.0 - 0.75 * (i + 1) / n)
		for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			k.beam(Vector3(s.x * w0, y0, s.y * w0), Vector3(s.x * w1, y1, s.y * w1), 0.2, c)
		k.beam(Vector3(-w0, y0, -w0), Vector3(w1, y1, -w1), 0.12, c)
		k.beam(Vector3(w0, y0, w0), Vector3(-w1, y1, w1), 0.12, c)


# ---------- Cinder: a volcano that people used for heat ----------

static func _cinder(l: Landmarks) -> void:
	var top := _p(l, PI, 0.6)
	var hot: Vector3 = l.on_ground(top)
	l.vents.append(l.position + hot + Vector3(0, 6, 0))
	for i in 5: # light of the lava
		var a := i * TAU / 5.0
		l.lamp(hot + Vector3(cos(a) * 4.0, 2.0, sin(a) * 4.0), LAVA, 9.0)
	var glow := OmniLight3D.new()
	glow.position = hot + Vector3(0, 9, 0)
	glow.light_color = Color(1.0, 0.42, 0.14)
	glow.omni_range = 55.0
	l.add_child(glow)
	l.movers.append(func(t: float, _dt: float, night: float) -> void:
		glow.light_energy = (0.5 + night * 5.0) * (0.85 + 0.15 * sin(t * 2.3) * sin(t * 1.1)))

	# the power station: a hall, cooling towers, and pipes up to the hot rock
	var k := Kit.new()
	var th := _th(l, 2.2)
	var p := _p(l, 2.2, 0.83)
	var m := l.foot(k, p, th + PI / 2, 9.0, 5.0)
	k.box(10, 5, 7, -3, 0, 0, 0x8f9698)
	_roof(k, 10.6, 7.6, 5, 1.8, 0x5d6467, -3)
	k.box(9, 0.5, 7.1, -3, 3.2, 0, 0xc97a2e)
	for x: float in [-6.0, -3.0, 0.0]:
		k.box(1.6, 1.2, 0.1, x, 1.4, 3.55, WARM, 0, 0, 0, 0.5)
		k.box(1.6, 1.2, 0.1, x, 1.4, -3.55, WARM, 0, 0, 0, 0.5)
	for z: float in [-2.5, 2.5]:
		k.cyl(1.5, 2.3, 3.6, 5.5, 0, z, 0xb9b6ab, 10)
		k.cyl(1.9, 1.5, 2.6, 5.5, 3.6, z, 0xa9a69b, 10)
		l.vents.append(l.position + m * Vector3(5.5, 7.0, z))
	k.xf = Transform3D()
	for j in 3: # pipes on frames
		var side := (j - 1) * 1.5
		var pts := PackedVector3Array()
		var way := (top - p).normalized()
		var n := Vector2(-way.y, way.x) * side
		for i in 8:
			var q := p.lerp(top, 0.12 + i * 0.09) + n
			var g := l.on_ground(q)
			pts.append(g + Vector3(0, 1.4, 0))
			if j == 1:
				var e := n.normalized() if side != 0.0 else Vector2(-way.y, way.x)
				for s: float in [-2.1, 2.1]:
					k.beam(g + Vector3(e.x * s, -1.5, e.y * s), g + Vector3(e.x * s, 1.3, e.y * s), 0.2, DARK)
				k.beam(g + Vector3(e.x * -2.1, 1.1, e.y * -2.1), g + Vector3(e.x * 2.1, 1.1, e.y * 2.1), 0.2, DARK)
		_pipe(k, pts, 0.7, [0xb8bdbd, 0xc97a2e, 0xb8bdbd][j])
		k.box(1.1, 1.8, 1.1, pts[-1].x, pts[-1].y - 1.0, pts[-1].z, YELLOW)

	# a village that the lava reached
	for q: Array in [[3.86, 0.76, 0.3, 0.8], [4.0, 0.88, 1.2, 1.4], [3.8, 0.92, 2.0, 0.5], [4.12, 0.77, 0.7, 1.9]]:
		p = _p(l, q[0], q[1])
		var g := l.on_ground(p)
		var x := _at(p, g.y - q[3], _th(l, q[0]) + q[2]) * Transform3D(Basis(Vector3(0, 0, 1), 0.10) * Basis(Vector3.RIGHT, 0.07), Vector3.ZERO)
		k.xf = x
		k.box(6, 3.4, 0.5, 0, 0, -2.2, 0x9a8f80)
		k.box(6, 2.4, 0.5, 0, 0, 2.2, 0x8f8475)
		k.box(0.5, 4.4, 4.6, -2.9, 0, 0, 0x9a8f80)
		k.box(0.5, 2.0, 4.6, 2.9, 0, 0, 0x8f8475)
		k.box(0.9, 5.6, 0.9, -2.6, 0, 1.0, 0x6f5f54)
		k.beam(Vector3(-2.8, 4.2, 0), Vector3(2.4, 2.6, 0), 0.3, 0x2f2622)
		k.beam(Vector3(0, 3.6, -2.2), Vector3(0.6, 2.2, 2.2), 0.25, 0x2f2622)
		k.xf = Transform3D()
		for i in 6: # black lava around and inside
			var a: float = i * 1.05 + q[2]
			var e := p + Vector2.from_angle(a) * (3.4 if i else 0.0)
			k.rock(Transform3D(Basis(Vector3.UP, a).scaled(Vector3(2.4, 1.1, 2.0)), l.on_ground(e)), 0x231f1f, i + 3)

	# the mast with a red light that warns the ships
	p = _p(l, 5.85, 0.9)
	l.foot(k, p, _th(l, 5.85), 1.8, 1.8)
	_mast(k, 20.0)
	l.lamp(k.xf * Vector3(0, 20.6, 0), 0xff3020, 2.2, 0.5)
	l.part(k)


# ---------- Saltmarsh: a village on posts ----------

static func _windmill(l: Landmarks, k: Kit, a: float, part: float, face: float) -> void:
	var m := l.foot(k, _p(l, a, part), _th(l, a) + face, 3.0, 3.0)
	k.cyl(2.0, 3.1, 9.5, 0, 0, 0, 0xd9d2c0, 8)
	k.cyl(2.1, 2.1, 0.5, 0, 9.3, 0, WOOD, 8)
	k.cyl(0.5, 2.3, 2.6, 0, 9.8, 0, 0x7b4a3a, 8)
	k.box(1.2, 2.2, 0.2, 0, 0, 2.95, WOOD)
	for y: float in [3.0, 6.0]:
		k.box(0.2, 1.0, 0.9, 2.75 - y * 0.12, y, 0, WARM, 0, 0, 0, 0.5)
	k.beam(Vector3(1.0, 10.2, 0), Vector3(3.3, 10.2, 0), 0.5, DARK)
	var s := Kit.new()
	for i in 4:
		s.xf = Transform3D(Basis(Vector3.RIGHT, i * PI / 2), Vector3.ZERO)
		s.beam(Vector3.ZERO, Vector3(0, 7.6, 0), 0.3, WOOD)
		s.box(0.12, 5.6, 1.7, 0.05, 1.7, 0.95, 0xe9e2cf)
		for y: float in [2.6, 4.4, 6.2]:
			s.box(0.2, 0.12, 1.8, 0.05, y, 0.95, WOOD)
	s.xf = Transform3D()
	s.box(0.6, 0.8, 0.8, 0.1, -0.4, 0, DARK)
	var sails := l.part(s, m * Transform3D(Basis(), Vector3(3.3, 10.2, 0)))
	var still := sails.basis
	l.movers.append(func(t: float, _dt: float, _night: float) -> void:
		sails.basis = still * Basis(Vector3.RIGHT, t * 0.7 + a))


static func _saltmarsh(l: Landmarks) -> void:
	var k := Kit.new()
	var bay := _p(l, 2.95, 0.88)
	var in_ := bay.normalized()
	var side := Vector2(-in_.y, in_.x)
	var y := 1.7
	var walls := [0xb98f5e, 0x9c6f48, 0xc7a06a, 0x8f8a74, 0xa8603f]
	var roofs := [0x9a8a4f, 0x7b4a3a, 0x8c7c48, 0x5f6b4a, 0x9a8a4f]
	# streets of planks: one to the land and three across
	_walkway(k, bay - in_ * 36.0, bay + in_ * 20.0, y, 2.4, true)
	var n := 0
	for row in 3:
		var o := bay + in_ * (row * 14.0 - 12.0)
		_walkway(k, o - side * 15.0, o + side * 15.0, y, 1.8)
		for s: float in [-13.0, -6.0, 6.0, 13.0]:
			n += 1
			if n % 5 == 0:
				continue
			var c := o + side * s + in_ * 4.3
			k.xf = Transform3D()
			for q: Vector2 in [Vector2(2.4, 1.9), Vector2(-2.4, 1.9), Vector2(2.4, -1.9), Vector2(-2.4, -1.9)]:
				var e := c + side * q.x + in_ * q.y
				k.cyl(0.2, 0.2, y + 4.4, e.x, -3.6, e.y, 0x5b4a39, 5)
			k.xf = _at(c, y, side.angle() + sin(n * 2.0) * 0.08)
			k.box(6.0, 0.3, 5.4, 0, -0.1, 0, PLANK)
			k.xf = k.xf * Transform3D(Basis(), Vector3(0, 0.2, 0))
			_house(k, 4.8, 3.8, 2.5 + n % 3 * 0.4, walls[n % 5], roofs[n % 5], n % 2 == 0)
			if n % 3 == 0:
				l.hearths.append(l.position + k.xf * Vector3(1.4, 5.6, -0.4))
	# the meeting house, higher than the others
	var hall := bay + in_ * 24.0
	k.xf = Transform3D()
	for i in 6:
		var e := hall + side * (i % 3 - 1) * 4.0 + in_ * (3.0 if i > 2 else -3.0)
		k.cyl(0.28, 0.28, y + 4.6, e.x, -3.6, e.y, 0x5b4a39, 5)
	k.xf = _at(hall, y + 0.2, side.angle())
	k.box(12, 0.3, 9, 0, -0.2, 0, PLANK)
	_house(k, 9, 6, 3.4, 0xa8603f, 0x6f7a4a, false)
	k.box(1.6, 3.4, 1.6, 0, 5.4, 0, 0xc7a06a)
	k.cyl(0.05, 1.5, 1.8, 0, 8.8, 0, 0x7b4a3a, 4)
	k.box(0.7, 0.7, 1.7, 0, 7.2, 0, WARM, 0, 0, 0, 0.0)

	# nets that dry between posts, on the land
	k.xf = Transform3D()
	for i in 3:
		var e := bay - in_ * (30.0 - i * 1.5) + side * (9.0 + i * 6.5)
		var g := l.on_ground(e)
		var h := l.on_ground(e + side * 5.0)
		k.beam(g - Vector3(0, 1, 0), g + Vector3(0, 2.8, 0), 0.2, WOOD)
		k.beam(h - Vector3(0, 1, 0), h + Vector3(0, 2.8, 0), 0.2, WOOD)
		for j in 4:
			k.beam(g + Vector3(0, 0.7 + j * 0.65, 0), h + Vector3(0, 0.7 + j * 0.65, 0), 0.06, 0x6f8f8a)
		for j in 7:
			var q := g.lerp(h, (j + 0.5) / 7.0)
			k.beam(q + Vector3(0, 0.6, 0), q + Vector3(0, 2.75, 0), 0.05, 0x6f8f8a)
	# some huts on posts on the land in front, near the dock
	for q: Array in [[0.42, 0.88], [0.62, 0.8], [0.62, 0.95], [1.75, 0.84], [1.9, 0.88], [2.1, 0.9], [5.3, 0.86], [5.2, 0.78], [6.05, 0.87], [4.35, 0.84], [4.2, 0.88]]:
		var c := _p(l, q[0], q[1])
		if not _free(l, c, 3.0):
			continue
		n += 1
		var g := l.on_ground(c).y
		k.xf = _at(c, 0, _th(l, q[0]) + PI / 2 + sin(n * 2.0) * 0.4)
		for e: Vector2 in [Vector2(2.4, 1.9), Vector2(-2.4, 1.9), Vector2(2.4, -1.9), Vector2(-2.4, -1.9)]:
			k.cyl(0.2, 0.2, 4.4, e.x, g - 3.0, e.y, 0x5b4a39, 5)
		k.box(6.0, 0.3, 5.4, 0, g + 1.3, 0, PLANK)
		k.beam(Vector3(0, g - 0.2, 4.6), Vector3(0, g + 1.5, 2.6), 0.9, PLANK) # a ramp
		k.xf = k.xf * Transform3D(Basis(), Vector3(0, g + 1.6, 0))
		_house(k, 4.8, 3.8, 2.6, walls[n % 5], roofs[n % 5], n % 2 == 0)
		if n % 2 == 0:
			l.hearths.append(l.position + k.xf * Vector3(1.4, 5.6, -0.4))
	_windmill(l, k, 5.82, 0.86, -0.7)
	_windmill(l, k, 3.45, 0.82, 2.6)
	l.part(k)
	var rows := []
	for i in 7:
		rows.append([bay + in_ * (i * 6.0 - 11.0) + side * (18.5 if i % 2 else -18.5), side.angle() + PI / 2 + sin(i * 3.0) * 0.4, [0x7a4a34, 0x3f6f78, 0x8a7a4a, 0xa04a34][i % 4], false])
	rows = rows.filter(func(q: Array) -> bool: return l.on_ground(q[0]).y < -1.0)
	rows.append([hall + in_ * 9.0, side.angle(), 0x3f6f78, true])
	_boats(l, rows)
	for i in 5:
		var e := bay + in_ * (i * 11.0 - 30.0) + side * 1.4
		l.lamp(Vector3(e.x, y + 2.6, e.y), WARM, 1.5)


# ---------- Foundry: the old steelworks ----------

static func _hall(k: Kit, w: float, d: float, h: float, c: int) -> void:
	k.box(w, h, d, 0, 0, 0, c)
	var n := roundi(w / 5.0)
	for i in n: # a roof like a saw
		var x := -w / 2 + i * w / n
		k.loft([Kit.rect(x, x + w / n, -d / 2 - 0.2, d / 2 + 0.2, h), Kit.rect(x, x + 0.25, -d / 2 - 0.2, d / 2 + 0.2, h + 2.4)], [Kit.hex(IRON)], Kit.hex(IRON))
		for s: float in [-1.0, 1.0]:
			k.box(w / n * 0.6, h * 0.35, 0.1, x + w / n / 2, h * 0.45, s * (d / 2 + 0.04), GLASS if i % 3 else WARM, 0, 0, 0, 0.5)
	k.box(3.4, h * 0.6, 0.14, 0, 0, d / 2 + 0.06, 0x2f3336)


static func _chimney(l: Landmarks, k: Kit, x: float, z: float, h: float) -> void:
	k.cyl(0.9, 1.6, h, x, 0, z, 0x84503c, 8)
	k.cyl(1.05, 1.0, 0.8, x, h - 0.6, z, IRON, 8)
	k.cyl(1.18, 1.22, 1.6, x, h * 0.72, z, 0xc9bfae, 8)
	l.vents.append(l.position + k.xf * Vector3(x, h + 0.8, z))


static func _foundry(l: Landmarks) -> void:
	var k := Kit.new()
	var pit := _p(l, PI, 0.62)
	# the blast furnace, with its ramp for the wagons
	var th := _th(l, 2.42) + PI / 2
	var m := l.foot(k, _p(l, 2.42, 0.78), th, 9.0, 6.0, 0x5f5a55)
	k.cyl(3.0, 4.2, 6.0, -2, 0, 0, RUST, 10)
	k.cyl(4.0, 3.0, 2.0, -2, 6.0, 0, 0x6f3c2a, 10)
	k.cyl(2.2, 4.0, 7.5, -2, 8.0, 0, RUST, 10)
	k.cyl(2.6, 2.6, 0.7, -2, 15.5, 0, IRON, 10)
	k.cyl(1.0, 1.4, 2.6, -2, 16.2, 0, IRON, 8)
	for y: float in [5.6, 10.0, 14.0]:
		k.cyl(4.9 - y * 0.12, 4.9 - y * 0.12, 0.25, -2, y, 0, DARK, 10)
	k.beam(Vector3(-2, 18.5, 0), Vector3(3.6, 19.5, 0), 1.1, 0x7a5a48) # the gas pipe
	k.beam(Vector3(3.6, 19.8, 0), Vector3(5.6, 11.0, 2.0), 1.1, 0x7a5a48)
	for z: float in [-3.6, 0.0, 3.6]: # the hot stoves
		k.cyl(1.4, 1.4, 11, 5.6, 0, z, 0x9d7b5a, 8)
		k.ball(1.4, 5.6, 11.0, z, 0x9d7b5a, 8)
		k.cyl(1.5, 1.5, 0.4, 5.6, 5.5, z, IRON, 8)
	k.beam(Vector3(-12, 0.4, 0), Vector3(-3, 16.4, 0), 1.0, IRON)
	k.beam(Vector3(-9, 0, 0), Vector3(-6.4, 10.4, 0), 0.4, DARK)
	k.box(1.6, 1.0, 1.2, -7.2, 9.4, 0, YELLOW, 0, 1.05)
	k.box(2.4, 1.2, 0.3, -2, 0.6, 4.1, LAVA, 0, 0, 0, 0.0) # hot iron
	k.box(1.2, 0.2, 5.0, -2, 0.05, 6.0, LAVA, 0, 0, 0, 0.0)
	l.lamp(m * Vector3(-2, 1.4, 5.0), LAVA, 5.0)
	l.lamp(m * Vector3(-2, 19.6, 0), 0xff4030, 1.6, 0.3)
	l.vents.append(l.position + m * Vector3(-2, 19.0, 0))
	# halls and chimneys
	m = l.foot(k, _p(l, 3.92, 0.8), _th(l, 3.92) + PI / 2, 11.0, 6.0, 0x5f5a55)
	_hall(k, 21, 11, 6.5, BRICK)
	m = l.foot(k, _p(l, 2.06, 0.84), _th(l, 2.06) + PI / 2, 7.5, 4.5, 0x5f5a55)
	_hall(k, 14, 8, 5.0, 0x6f6a62)
	for q: Array in [[3.66, 0.93, 24.0], [4.02, 0.93, 20.0], [2.2, 0.93, 17.0]]:
		l.foot(k, _p(l, q[0], q[1]), 0, 1.8, 1.8, 0x5f5a55)
		_chimney(l, k, 0, 0, q[2])

	# the belt from the lake up to the furnace
	var furnace := _p(l, 2.42, 0.78)
	var d := (pit - furnace).normalized()
	var from := pit - d * 13.0
	var to := furnace + d * 8.0
	k.xf = Transform3D()
	var a := Vector3(from.x, 2.0, from.y)
	var b := Vector3(to.x, l.on_ground(to).y + 9.0, to.y)
	k.beam(a, b, 1.3, 0x6b5a4a)
	k.beam(a + Vector3(0, 0.75, 0), b + Vector3(0, 0.75, 0), 0.9, 0x2c2a29)
	for i in 5:
		var q := a.lerp(b, i / 4.0)
		for s: float in [-1.0, 1.0]:
			var e := Vector2(q.x, q.z) + Vector2(-d.y, d.x) * s * 1.6
			k.beam(Vector3(e.x, l.on_ground(e).y - 0.6, e.y), Vector3(q.x, q.y, q.z), 0.3, IRON)
	k.box(3.4, 3.0, 3.4, b.x, b.y - 1.2, b.z, RUST, -d.angle())
	k.box(3.0, 2.0, 3.0, a.x, a.y - 1.4, a.z, YELLOW, -d.angle())

	# the excavator on the first step of the pit. Its wheel cuts into the wall
	var ex := _p(l, 3.72, 0.60)
	var look := (ex - pit).angle() - 1.15
	var gy := l.on_ground(ex).y
	for s: Vector2 in [Vector2(3, 3), Vector2(-3, 3), Vector2(3, -3), Vector2(-3, -3)]:
		gy = maxf(gy, l.on_ground(ex + s).y)
	k.xf = _at(ex, gy, look)
	for z: float in [-2.6, 2.6]:
		k.box(8.5, 1.6, 1.5, 0, -0.2, z, 0x2c2a29, 0, 0, 0.4)
	k.box(5.5, 1.0, 6.5, 0, 1.2, 0, IRON)
	k.cyl(2.4, 2.4, 0.8, 0, 2.2, 0, DARK, 10)
	k.box(8, 3.2, 4.4, -1.6, 3.0, 0, 0xc08a34)
	k.box(2.4, 2.2, 2.0, 2.4, 6.2, 1.2, 0xd9a93a)
	k.box(0.1, 1.2, 1.6, 3.65, 6.7, 1.2, WARM, 0, 0, 0, 0.5)
	k.beam(Vector3(-1.5, 6, 0), Vector3(-2.6, 14, 0), 0.7, 0xc08a34)
	for z: float in [-1.0, 1.0]:
		k.beam(Vector3(1.5, 5.4, z), Vector3(13.6, 7.6, z * 0.8), 0.5, 0xc08a34)
		k.beam(Vector3(-2.6, 13.8, z * 0.3), Vector3(12.0, 7.6, z * 0.8), 0.14, BLACK)
		k.beam(Vector3(-2.6, 13.8, z * 0.3), Vector3(-10.5, 6.0, z), 0.14, BLACK)
		k.beam(Vector3(-4, 5.4, z), Vector3(-11, 6.0, z), 0.5, 0xc08a34)
	k.box(3, 2.4, 3.2, -11, 4.6, 0, IRON)
	var wk := Kit.new()
	wk.tube(2.6, 0.7, 0, 0, 0, RUST, 12, 0, PI / 2)
	wk.tube(0.8, 1.6, 0, 0, 0, DARK, 8, 0, PI / 2)
	for i in 8:
		wk.xf = Transform3D(Basis(Vector3(0, 0, 1), i * TAU / 8), Vector3.ZERO)
		wk.box(1.5, 1.2, 1.5, 0, 2.5, 0, 0x5d5f60)
	var wheel := l.part(wk, k.xf * Transform3D(Basis(), Vector3(14.4, 7.6, 0)))
	var still := wheel.basis
	l.movers.append(func(t: float, _dt: float, _night: float) -> void:
		wheel.basis = still * Basis(Vector3(0, 0, 1), -t * 0.35))

	# rails between the furnace and the hall, behind the pit, with wagons
	k.xf = Transform3D()
	var pts := []
	for i in 23:
		var u := i / 22.0
		pts.append(_p(l, lerpf(2.3, 3.86, u), lerpf(0.93, 0.93, u)))
	for i in 22:
		var g := l.on_ground(pts[i]) + Vector3(0, 0.35, 0)
		var h := l.on_ground(pts[i + 1]) + Vector3(0, 0.35, 0)
		var n := Vector3(g.z - h.z, 0, h.x - g.x).normalized()
		for s: float in [-0.8, 0.8]:
			k.beam(g + n * s, h + n * s, 0.16, 0x77706a)
		for j in 2:
			var c := g.lerp(h, j * 0.5 + 0.25) - Vector3(0, 0.12, 0)
			k.beam(c - n * 1.4, c + n * 1.4, 0.24, 0x4a3b2e)
		if i in [4, 5, 6, 15, 16]:
			var c := (g + h) / 2.0
			k.xf = Transform3D(Basis(Vector3.UP, atan2(g.z - h.z, h.x - g.x)), c)
			k.wedge([-1.5, 1.5, -0.8, 0.8], 0.5, [-1.8, 1.8, -1.2, 1.2], 2.0, RUST if i % 2 else 0x5d6467, 0x3b3230)
			k.box(3.0, 0.4, 1.0, 0, 0.1, 0, BLACK)
			k.xf = Transform3D()
	l.part(k)


# ---------- Harrow: the station that built robots ----------

static func _harrow(l: Landmarks) -> void:
	var k := Kit.new()
	var th := _th(l, 1.58)
	var p := _p(l, 1.58, 0.83)
	var m := l.foot(k, p, th, 8.5, 8.5, 0x9a9c98, true)
	k.cyl(8.2, 8.4, 2.4, 0, 0, 0, 0xc9cdcc, 12)
	k.cyl(8.26, 8.3, 0.5, 0, 1.4, 0, 0xe07b2a, 12)
	k.ball(7.9, 0, 2.2, 0, WHITE, 12)
	for i in 6: # lines on the dome
		var a := i * TAU / 6
		k.beam(Vector3(cos(a) * 8.0, 2.4, sin(a) * 8.0), Vector3(cos(a) * 5.0, 8.3, sin(a) * 5.0), 0.3, 0x9aa3a8)
	k.box(3.4, 3.0, 3.6, -8.6, 0, 0, 0xc9cdcc)
	k.box(0.1, 2.2, 2.0, -10.35, 0, 0, 0x7fd0e0, 0, 0, 0, 0.5)
	for i in 8:
		var a := i * TAU / 8 + 0.4
		k.box(0.2, 0.9, 1.6, cos(a) * 8.25, 0.4, sin(a) * 8.25, 0x9fe0ea, -a, 0, 0, 0.5)
	l.lamp(m * Vector3(0, 11.0, 0), 0x66d8ff, 1.8, 0.3)

	# the radar on the ridge
	var rp := _p(l, 3.6, 0.63)
	m = l.foot(k, rp, _th(l, PI), 3.4, 3.4, 0x8b8f92)
	k.box(6.4, 3.4, 6.4, 0, 0, 0, 0xb4b9ba, 0, 0, 0.3)
	k.box(6.5, 0.7, 3.4, 0, 1.6, 0, 0x9fe0ea, 0, 0, 0, 0.5)
	k.cyl(1.0, 1.7, 4.0, 0, 3.4, 0, STEEL, 8)
	var dk := Kit.new()
	var ring := []
	for q: Array in [[0.6, 0.0], [3.6, 0.7], [6.0, 2.0], [7.8, 3.7]]:
		var c := PackedVector3Array()
		for i in 12:
			var a := i * TAU / 12
			c.append(Vector3(q[1], sin(a) * q[0], cos(a) * q[0]))
		ring.append(c)
	for i in 3:
		for j in 12:
			var u := (j + 1) % 12
			var face := PackedVector3Array([ring[i][j], ring[i][u], ring[i + 1][u], ring[i + 1][j]])
			dk.face(face, Kit.hex(0xdfe3e2 if j % 2 else 0xd2d7d7), Vector3(-30, 0, 0))
			dk.face(face, Kit.hex(0xa5adb0), Vector3(30, 0, 0))
	for i in 3:
		var a := i * TAU / 3 + PI / 2
		dk.beam(Vector3(3.6, sin(a) * 7.6, cos(a) * 7.6), Vector3(7.6, 0, 0), 0.2, STEEL)
	dk.box(1.2, 1.0, 1.0, 7.4, -0.5, 0, 0xe07b2a)
	dk.box(2.4, 2.4, 2.4, -1.0, -1.2, 0, DARK)
	var head := Node3D.new()
	head.transform = m * Transform3D(Basis(), Vector3(0, 9.0, 0))
	l.add_child(head)
	l.part(dk, Transform3D(Basis(Vector3(0, 0, 1), 0.42), Vector3(0.8, 0, 0)), head)
	l.movers.append(func(t: float, _dt: float, _night: float) -> void: head.rotation.y = t * 0.22)

	# masts on the other tops
	for q: Array in [[2.72, 0.62, 13.0], [2.2, 0.79, 11.0], [4.02, 0.79, 12.0]]:
		m = l.foot(k, _p(l, q[0], q[1]), 0.3, 1.3, 1.3, 0x8b8f92)
		_mast(k, q[2], 0.9)
		k.box(0.3, 2.2, 1.2, 1.0, q[2] * 0.62, 0, WHITE)
		l.lamp(m * Vector3(0, q[2] + 0.6, 0), 0xff4030, 1.5, 0.3)

	# two robot workshops near the dome
	for q: Array in [[1.42, 0.62 + 0.36], [4.42, 0.93]]:
		if q[1] > 0.95:
			continue
		l.foot(k, _p(l, q[0], q[1]), _th(l, q[0]) + PI / 2, 3.6, 2.4, 0x9a9c98)
		k.box(7, 2.6, 4.6, 0, 0, 0, 0xc9cdcc, 0, 0, 0.5)
		k.box(1.8, 1.8, 0.1, -1.5, 0, 2.33, DARK)
		k.box(2.0, 0.8, 0.1, 1.6, 1.0, 2.33, 0x9fe0ea, 0, 0, 0, 0.5)

	# the cable car from the coast up to the ridge
	var low := _p(l, 1.86, 0.80)
	var high := _p(l, 2.5, 0.60)
	var way := (high - low).angle()
	var ends: Array[Vector3] = []
	for i in 2:
		m = l.foot(k, [low, high][i], way, 2.6, 2.4, 0x8b8f92)
		k.box(4.8, 0.4, 4.4, 0, 0, 0, 0x6d7276)
		for x: float in [-1.9, 1.9]:
			for z: float in [-1.8, 1.8]:
				k.beam(Vector3(x, 0, z), Vector3(x, 6.4, z), 0.35, DARK)
		k.box(5.4, 0.6, 5.0, 0, 6.4, 0, 0xe07b2a)
		k.box(1.6, 1.6, 1.6, -1.0 if i == 0 else 1.0, 0.4, 0, STEEL)
		ends.append(m * Vector3(0, 6.0, 0))
	k.xf = Transform3D()
	k.beam(ends[0], ends[1], 0.12, BLACK)
	var ck := Kit.new()
	ck.beam(Vector3(0, 0, 0), Vector3(0, -1.4, 0), 0.16, DARK)
	ck.box(2.8, 2.0, 1.9, 0, -3.4, 0, RED, 0, 0, 0.25)
	ck.box(2.9, 0.7, 1.4, 0, -2.6, 0, WARM, 0, 0, 0, 0.5)
	ck.box(2.0, 0.7, 2.0, 0, -2.6, 0, WARM, 0, 0, 0, 0.5)
	var car := l.part(ck, Transform3D(Basis(Vector3.UP, -way), ends[0]))
	l.movers.append(func(t: float, _dt: float, _night: float) -> void:
		var u := smoothstep(0.08, 0.92, pingpong(t / 22.0, 1.0))
		car.position = ends[0].lerp(ends[1], u))
	l.part(k)


# ---------- Tern: fuel tanks and an old abbey on the white cliff ----------

static func _tern(l: Landmarks) -> void:
	var k := Kit.new()
	var tanks: Array[Vector3] = []
	for i in 4:
		var a := 2.66 + i * 0.2
		var m := l.foot(k, _p(l, a, 0.80), _th(l, a), 5.4, 5.4, 0x9c988c)
		k.cyl(5.2, 5.2, 7.0, 0, 0, 0, 0xe6e4da, 14)
		k.cyl(1.0, 5.3, 1.3, 0, 7.0, 0, 0xc4c6c0, 14)
		k.cyl(5.26, 5.26, 0.9, 0, 5.2, 0, 0xe07b2a if i % 2 else RED, 14)
		for s in 7: # stairs around the tank
			var b := 2.4 + s * 0.22
			var c := b + 0.22
			k.beam(Vector3(cos(b) * 5.5, s, sin(b) * 5.5), Vector3(cos(c) * 5.5, s + 1, sin(c) * 5.5), 0.35, DARK)
		k.cyl(0.4, 0.4, 0.8, 0, 8.2, 0, DARK, 6)
		tanks.append(m.origin)
		if i % 2:
			l.lamp(m * Vector3(0, 9.4, 0), 0xff4030, 1.4, 0.3)
	k.xf = Transform3D()
	for i in 3: # pipes between them, on the side of the land
		var a := tanks[i] * Vector3(0.88, 1, 0.88) + Vector3(0, 0.8, 0)
		var b := tanks[i + 1] * Vector3(0.88, 1, 0.88) + Vector3(0, 0.8, 0)
		k.beam(a, b, 0.6, 0xc97a2e)
	# the radio mast with its wires
	var p := _p(l, 3.22, 0.56)
	var m := l.foot(k, p, _th(l, PI), 2.6, 2.6, 0x9c988c)
	_mast(k, 34.0, 1.6)
	k.box(3.4, 2.6, 3.0, 0, 0, 4.0, 0xc9cdcc)
	k.box(1.0, 1.0, 0.1, 0, 1.0, 5.55, WARM, 0, 0, 0, 0.5)
	for y: float in [18.0, 25.0]:
		k.cyl(1.4, 0.5, 0.7, 1.2, y, 0.6, WHITE, 8)
	k.xf = Transform3D()
	for i in 3:
		var a := i * TAU / 3 + 0.5
		var e := p + Vector2.from_angle(a) * 13.0
		k.beam(l.on_ground(e), m * Vector3(0, 27, 0), 0.08, BLACK)
	l.lamp(m * Vector3(0, 34.8, 0), 0xff3020, 2.4, 0.5)
	l.lamp(m * Vector3(0, 20, 0), 0xff3020, 1.6, 0.5)

	# the ruin of the abbey: two walls with pointed windows, one high gable, a broken tower
	var th := _th(l, 3.68)
	l.foot(k, _p(l, 3.68, 0.84), th + PI / 2, 9.5, 4.5, 0xa7a08e)
	const ST := 0xb8b09c
	for z: float in [-4.0, 4.0]:
		for i in 6:
			var h: float = [7.0, 6.4, 6.8, 4.6, 5.0, 2.4][i] if z > 0 else [7.0, 6.6, 3.6, 5.6, 2.0, 1.2][i]
			k.box(1.1, h, 1.0, -7.8 + i * 3.1, 0, z, ST)
			if i < 5 and h > 4.0:
				k.box(2.1, 1.4, 0.7, -6.25 + i * 3.1, 0, z, 0xa7a08e)
				if (i + int(z > 0)) % 3 != 2: # the arch over a window
					k.beam(Vector3(-7.3 + i * 3.1, 4.4, z), Vector3(-6.25 + i * 3.1, 6.0, z), 0.7, ST)
					k.beam(Vector3(-5.2 + i * 3.1, 4.4, z), Vector3(-6.25 + i * 3.1, 6.0, z), 0.7, ST)
	for z: float in [-2.6, 2.6]:
		k.box(1.0, 7.0, 1.8, -8.6, 0, z, ST)
	k.beam(Vector3(-8.6, 6.4, -4.4), Vector3(-8.6, 11.6, 0), 1.1, ST)
	k.beam(Vector3(-8.6, 6.4, 4.4), Vector3(-8.6, 11.6, 0), 1.1, ST)
	k.beam(Vector3(-8.6, 6.0, -1.9), Vector3(-8.6, 8.4, 0), 0.8, ST)
	k.beam(Vector3(-8.6, 6.0, 1.9), Vector3(-8.6, 8.4, 0), 0.8, ST)
	k.box(3.6, 9.0, 3.6, 8.2, 0, -3.2, 0xaaa28f)
	k.box(3.6, 3.6, 1.0, 8.2, 9.0, -4.5, 0xaaa28f)
	k.box(1.0, 2.0, 2.6, 6.9, 9.0, -2.7, 0xaaa28f)
	for i in 6: # stones of old graves
		k.box(0.3, 1.1, 0.8, -3.0 + (i % 3) * 3.2, 0, -1.2 + (i / 3) * 2.2, 0x8f8b80, 0.1 * i)

	# steps down the cliff to a small landing place
	var a := 1.34
	var out := Vector2.from_angle(_th(l, a))
	var sh := l.isle.coast.shore(_th(l, a))
	var y1 := l.on_ground(out * (sh - 9.0)).y + 0.2
	var n := 12
	for i in n:
		var u := (i + 0.5) / n
		var q := out * lerpf(sh - 9.0, sh + 6.0, u)
		var y := lerpf(y1, 0.9, u)
		k.xf = _at(q, 0, out.angle())
		k.box(1.6, y + 4.0, 2.6, 0, -4.0, 0, 0xc2bcab)
	k.xf = Transform3D()
	k.rail(PackedVector3Array([Vector3(out.x * (sh - 9.0) - out.y * 1.3, y1, out.y * (sh - 9.0) + out.x * 1.3), Vector3(out.x * (sh + 6.0) - out.y * 1.3, 0.9, out.y * (sh + 6.0) + out.x * 1.3)]), 1.1, 2.5, DARK)
	_walkway(k, out * (sh + 5.5), out * (sh + 15.0), 0.9, 2.6)
	l.part(k)
	_boats(l, [[out * (sh + 11.0) + Vector2(-out.y, out.x) * 3.2, out.angle(), 0x3f6f78, true]])


# ---------- Maren: a fishing village around the bay ----------

static func _maren(l: Landmarks) -> void:
	var k := Kit.new()
	var walls := [0xe9dcc0, 0xd98a6a, 0x7fb0b8, 0xe8c56a, 0xc7d2b8, 0xd4a0a0, 0xf0ece0]
	var roofs := [0xb0543a, 0x9c4a34, 0xb86a44, 0x7b4a3a]
	var n := 0
	for s: float in [1.0, -1.0]: # two rows of houses on each side of the bay
		for row in 3:
			for i in 7:
				var a := s * (0.36 + i * 0.115 + row * 0.04)
				var p := _p(l, a, 1.0)
				p -= p.normalized() * (7.0 + row * 8.5)
				if not _free(l, p, 3.4):
					continue
				n += 1
				var to_bay := (_p(l, 0.0, 1.25) - p).angle()
				var w := 5.0 + n % 3 * 0.8
				l.foot(k, p, to_bay - PI / 2 + sin(n * 2.4) * 0.15, w / 2, 2.4, 0x9a8f80)
				_house(k, w, 4.6, 3.0 + (n * 5 % 3) * 1.1, walls[n * 3 % 7], roofs[n % 4], n % 2 == 0)
				if n % 5 == 0:
					l.hearths.append(l.position + k.xf * Vector3(w * 0.28, 7.0, -0.5))
	for q: Array in [[2.72, 0.86], [2.86, 0.8], [3.5, 0.87], [3.62, 0.8], [1.37, 0.86]]: # some houses at the back
		var p := _p(l, q[0], q[1])
		if _free(l, p, 3.2):
			n += 1
			l.foot(k, p, p.angle() + PI / 2, 2.8, 2.4, 0x9a8f80)
			_house(k, 5.6, 4.6, 3.2, walls[n % 7], roofs[n % 4])

	# the chapel, white, with a bell that moves
	var cp := _p(l, 5.42, 0.86)
	var m := l.foot(k, cp, (_p(l, 0, 1.2) - cp).angle(), 7.0, 3.6, 0x9a8f80)
	k.box(9, 4.6, 6, -2, 0, 0, 0xf0ece0)
	_roof(k, 9.6, 6.8, 4.55, 3.2, 0xb0543a, -2)
	for x: float in [-4.6, -2.0, 0.6]:
		for z: float in [-1.0, 1.0]:
			k.box(0.8, 2.2, 0.1, x, 1.4, z * 3.04, WARM, 0, 0, 0, 0.5)
	k.box(3.6, 9.0, 3.6, 4.4, 0, 0, 0xf4f0e4)
	k.box(1.4, 2.6, 0.1, 6.24, 0, 0, WOOD, PI / 2)
	for s: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		k.box(0.7, 2.8, 0.7, 4.4 + s.x * 1.45, 9.0, s.y * 1.45, 0xf4f0e4)
	k.box(3.9, 0.4, 3.9, 4.4, 11.8, 0, 0xf4f0e4)
	k.cyl(0.05, 2.7, 3.4, 4.4, 12.2, 0, 0xb0543a, 4)
	k.beam(Vector3(4.4, 15.4, 0), Vector3(4.4, 17.2, 0), 0.18, YELLOW)
	k.beam(Vector3(4.4, 16.5, -0.6), Vector3(4.4, 16.5, 0.6), 0.18, YELLOW)
	var bk := Kit.new()
	bk.cyl(0.35, 0.95, 1.3, 0, -1.5, 0, 0xc49a3a, 8)
	bk.beam(Vector3(0, -0.2, -1.2), Vector3(0, -0.2, 1.2), 0.2, WOOD)
	var bell := l.part(bk, m * Transform3D(Basis(), Vector3(4.4, 11.6, 0)))
	var still := bell.basis
	l.movers.append(func(t: float, _dt: float, _night: float) -> void:
		bell.basis = still * Basis(Vector3(0, 0, 1), sin(t * 2.6) * 0.5 * maxf(0.0, sin(t * 0.12))))
	l.lamp(m * Vector3(4.4, 10.6, 0), WARM, 2.2)

	# the market: umbrellas and tables next to the track
	for i in 7:
		var p := _p(l, 0.36 + (i % 3) * 0.12, 0.62 - (i / 3) * 0.1)
		if l.isle.road(p) < 2.6:
			continue
		k.xf = _at(p, l.on_ground(p).y, i)
		k.cyl(0.08, 0.08, 2.6, 0, -0.2, 0, WHITE, 5)
		k.cyl(0.05, 1.8, 0.8, 0, 2.2, 0, [RED, YELLOW, 0x3f8f9a, WHITE][i % 4], 8)
		k.box(1.8, 0.8, 0.9, 0.6, 0, 0.8, 0xa88c60)
		k.box(0.6, 0.35, 0.6, 0.4, 0.8, 0.8, [0xe08a3a, 0x6b9a3f, 0xc94a3a][i % 3])

	# piers into the bay, with boats
	var rows := []
	var mid := _p(l, 0.0, 1.0)
	for s: float in [1.0, -1.0]:
		for j in 2:
			var a := s * (0.40 + j * 0.17)
			var from := _p(l, a, 1.0)
			var goal := mid * (1.32 + j * 0.42) + mid.orthogonal().normalized() * s * -7.0
			var d := (goal - from).normalized()
			_walkway(k, from - d * 3.0, from + d * 13.0, 1.0, 2.2)
			k.xf = Transform3D()
			var end := from + d * 13.0
			l.lamp(Vector3(end.x, 3.6, end.y), WARM, 1.8)
			k.beam(Vector3(end.x, 0.8, end.y), Vector3(end.x, 3.5, end.y), 0.16, DARK)
			var e := Vector2(-d.y, d.x)
			for t in 3:
				rows.append([from + d * (5.0 + t * 3.6) + e * (3.0 if t % 2 else -3.0), d.angle() + (0.08 if t % 2 else -0.05), [0x2f7f8f, 0xc94a3a, 0xe0b040, 0xf0ece0, 0x4a6f3f][(rows.size() * 2) % 5], t != 1])
	_boats(l, rows)
	l.part(k)
