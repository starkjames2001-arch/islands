class_name Kit
extends RefCounted
## Collects coloured blocks and makes one ArrayMesh from them, with flat faces.
## Alpha of the vertex colour: 1 = painted, 0.5 = window (light at night), 0 = lamp (always bright).

var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()
var xf := Transform3D() ## moves all blocks that come next
var seed_n := 1


static func hex(c: int, a := 1.0) -> Color:
	return Color8((c >> 16) & 255, (c >> 8) & 255, c & 255, int(a * 255.0))


static func at(x: float, y: float, z: float, ry := 0.0, rz := 0.0, rx := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, ry) * Basis(Vector3(0, 0, 1), rz) * Basis(Vector3.RIGHT, rx), Vector3(x, y, z))


func _tone(c: Color) -> Color: # each block has a slightly different paint
	seed_n = (seed_n * 1103515245 + 12345) & 0x7fffffff
	var k := 0.965 + float(seed_n >> 8 & 255) / 255.0 * 0.07
	return Color(minf(1, c.r * k), minf(1, c.g * k), minf(1, c.b * k), c.a)


func tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void: # counter clockwise from outside
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	pos.append(a); pos.append(c); pos.append(b)
	nrm.append(n); nrm.append(n); nrm.append(n)
	col.append(color); col.append(color); col.append(color)


## A flat face. It looks away from mid.
func face(p: PackedVector3Array, color: Color, mid: Vector3, m := Transform3D()) -> void:
	var t := xf * m
	var q := PackedVector3Array()
	var c := Vector3.ZERO
	for v in p:
		c += v
		q.append(t * v)
	c = t * (c / p.size())
	var n := Vector3.ZERO
	for i in range(1, q.size() - 1):
		n += (q[i] - q[0]).cross(q[i + 1] - q[0])
	var flip := n.dot(c - t * mid) < 0
	for i in range(1, q.size() - 1):
		if flip:
			tri(q[0], q[i + 1], q[i], color)
		else:
			tri(q[0], q[i], q[i + 1], color)


## Outlines above each other, all with the same number of points. colors: one for each belt.
func loft(rings: Array, colors: Array, top: Color, bottom := true, m := Transform3D()) -> Kit:
	var mid := Vector3.ZERO
	var n: int = rings[0].size()
	for r in rings:
		for v in r:
			mid += v
	mid /= n * rings.size()
	for i in rings.size() - 1:
		var a: PackedVector3Array = rings[i]
		var b: PackedVector3Array = rings[i + 1]
		var c: Color = colors[mini(i, colors.size() - 1)]
		var low := Vector3(mid.x, (a[0].y + b[0].y) / 2, mid.z)
		for k in n:
			var j := (k + 1) % n
			face(PackedVector3Array([a[k], a[j], b[j]]), c, low, m)
			face(PackedVector3Array([a[k], b[j], b[k]]), c, low, m)
	face(rings[-1], top, mid, m)
	if bottom:
		face(rings[0], colors[0], mid, m)
	return self


static func rect(x0: float, x1: float, z0: float, z1: float, y: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)])


## y is the bottom of the block. bev cuts the upper edges.
func box(w: float, h: float, d: float, x: float, y: float, z: float, c: int, ry := 0.0, rz := 0.0, bev := 0.0, a := 1.0, top := -1) -> Kit:
	var m := at(x, y + h / 2, z, ry, rz)
	var k := _tone(hex(c, a))
	var t := k if top < 0 else _tone(hex(top))
	w /= 2; h /= 2; d /= 2
	if bev > 0:
		return loft([rect(-w, w, -d, d, -h), rect(-w, w, -d, d, h - bev), rect(-w + bev, w - bev, -d + bev, d - bev, h)], [k], t, true, m)
	return loft([rect(-w, w, -d, d, -h), rect(-w, w, -d, d, h)], [k], t, true, m)


## A block with a smaller or moved top: x0 x1 z0 z1 at y0, then the same at y1.
func wedge(b: Array, y0: float, t: Array, y1: float, c: int, top := -1) -> Kit:
	var k := _tone(hex(c))
	return loft([rect(b[0], b[1], b[2], b[3], y0), rect(t[0], t[1], t[2], t[3], y1)], [k], k if top < 0 else _tone(hex(top)))


static func circle(r: float, n: int, y: float, off := 0.0) -> PackedVector3Array:
	var p := PackedVector3Array()
	for i in n:
		var a := (i + off) / n * TAU
		p.append(Vector3(cos(a) * r, y, sin(a) * r))
	return p


func cyl(rt: float, rb: float, h: float, x: float, y: float, z: float, c: int, n := 8, a := 1.0) -> Kit:
	var k := _tone(hex(c, a))
	return loft([circle(maxf(rb, 0.001), n, -h / 2), circle(maxf(rt, 0.001), n, h / 2)], [k], k, true, at(x, y + h / 2, z))


func tube(r: float, length: float, x: float, y: float, z: float, c: int, n := 6, rz := 0.0, ry := 0.0, r2 := -1.0) -> Kit: # along x
	var k := _tone(hex(c))
	return loft([circle(r2 if r2 >= 0 else r, n, -length / 2), circle(r, n, length / 2)], [k], k, true, at(x, y, z, ry, rz) * Transform3D(Basis(Vector3(0, 0, 1), PI / 2), Vector3.ZERO))


func beam(p: Vector3, q: Vector3, w: float, c: int, a := 1.0) -> Kit:
	var d := q - p
	var l := d.length()
	var u := d / l
	var s := u.cross(Vector3.UP if absf(u.y) < 0.95 else Vector3.RIGHT).normalized()
	var m := Transform3D(Basis(u, s.cross(u), s), (p + q) / 2)
	var k := hex(c, a)
	w /= 2
	return loft([rect(-l / 2, l / 2, -w, w, -w), rect(-l / 2, l / 2, -w, w, w)], [k], k, true, m)


## Only the upper side: paint on a deck.
func mark(x0: float, x1: float, z0: float, z1: float, y: float, c: int, ry := 0.0) -> Kit:
	var k := hex(c)
	var mx := (x0 + x1) / 2
	var mz := (z0 + z1) / 2
	face(rect(x0 - mx, x1 - mx, z0 - mz, z1 - mz, 0), k, Vector3(0, -1, 0), at(mx, y, mz, ry))
	return self


## An outline seen from above, as [x, z] pairs. low is the size of the bottom edge.
func slab(o: Array, y0: float, y1: float, c: int, low := 1.0, top := -1, m := Transform3D()) -> Kit:
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	for p in o:
		a.append(Vector3(p[0] * low, y0, p[1] * low))
		b.append(Vector3(p[0], y1, p[1]))
	var k := _tone(hex(c))
	return loft([a, b], [k], k if top < 0 else _tone(hex(top)), true, m)


func ball(r: float, x: float, y: float, z: float, c: int, n := 8, s := Vector3.ONE, a := 1.0) -> Kit:
	var k := _tone(hex(c, a))
	var rings := []
	for i in range(1, 5):
		var f := -PI / 2 + i * PI / 5
		rings.append(circle(cos(f) * r, n, sin(f) * r, 0.5 * (i % 2)))
	return loft(rings, [k], k, true, at(x, y, z) * Transform3D(Basis.from_scale(s), Vector3.ZERO))


## A rough stone. The shape comes from the seed.
func rock(m: Transform3D, c: int, sd: int) -> Kit:
	var rings := []
	var h := func(i: int) -> float: return fposmod(sin(i * 12.99 + sd * 78.23) * 43758.5, 1.0)
	for i in 3:
		var p := PackedVector3Array()
		var y: float = [-0.75, 0.1, 0.85][i]
		var r: float = [0.95, 1.0, 0.5][i]
		for k in 6:
			var a: float = (k + h.call(i * 7 + k) * 0.7 + i * 0.4) / 6.0 * TAU
			var q: float = r * (0.75 + h.call(i * 13 + k + 50) * 0.4)
			p.append(Vector3(cos(a) * q, y + (h.call(i * 3 + k + 90) - 0.5) * 0.45, sin(a) * q))
		rings.append(p)
	var mid := Vector3.ZERO
	for i in 2:
		for k in 6:
			var j := (k + 1) % 6
			var a: PackedVector3Array = rings[i]
			var b: PackedVector3Array = rings[i + 1]
			face(PackedVector3Array([a[k], a[j], b[j]]), _tone(hex(c)), mid, m)
			face(PackedVector3Array([a[k], b[j], b[k]]), _tone(hex(c)), mid, m)
	var top: PackedVector3Array = rings[2]
	var t := (top[0] + top[2] + top[4]) / 3 + Vector3(0, 0.1, 0)
	for k in 6:
		face(PackedVector3Array([top[k], top[(k + 1) % 6], t]), _tone(hex(c)), mid, m)
	return self


## Posts and two rails along a line of points.
func rail(p: PackedVector3Array, h: float, gap: float, c: int, w := 0.07) -> Kit:
	for i in p.size() - 1:
		var l := p[i].distance_to(p[i + 1])
		var n := maxi(1, roundi(l / gap))
		for k in n:
			var q := p[i].lerp(p[i + 1], float(k) / n)
			beam(q, q + Vector3(0, h, 0), w, c)
		for y in [h, h * 0.55]:
			beam(p[i] + Vector3(0, y, 0), p[i + 1] + Vector3(0, y, 0), w * 0.8, c)
	return self


## A number in block digits on the ground. x is up for the reader when ry = 0.
func digits(text: String, x: float, y: float, z: float, s: float, c: int, ry := 0.0) -> Kit:
	const SEG := {"0": 119, "1": 36, "2": 93, "3": 109, "4": 46, "5": 107, "6": 123, "7": 37, "8": 127, "9": 111}
	var w := s * 0.16
	var old := xf
	xf = xf * at(x, y, z, ry)
	for i in text.length():
		var g: int = SEG[text[i]]
		var o := (i - (text.length() - 1) / 2.0) * s * 0.8
		var a := s * 0.27
		var t := s / 2
		if g & 1: mark(t - w, t, o - a, o + a, 0, c)
		if g & 2: mark(0, t, o - a, o - a + w, 0, c)
		if g & 4: mark(0, t, o + a - w, o + a, 0, c)
		if g & 8: mark(-w / 2, w / 2, o - a, o + a, 0, c)
		if g & 16: mark(-t, 0, o - a, o - a + w, 0, c)
		if g & 32: mark(-t, 0, o + a - w, o + a, 0, c)
		if g & 64: mark(-t, -t + w, o - a, o + a, 0, c)
	xf = old
	return self


func add(k: Kit, m: Transform3D) -> Kit:
	for i in k.pos.size():
		pos.append(m * k.pos[i])
		nrm.append((m.basis * k.nrm[i]).normalized())
	col.append_array(k.col)
	return self


func mesh(scale := 1.0) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	if scale != 1.0:
		for i in pos.size():
			pos[i] *= scale
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_COLOR] = col
	var g := ArrayMesh.new()
	if pos.size():
		g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return g
