class_name BridgeKit
extends RefCounted
## Collects coloured blocks and makes one mesh from them. Front faces are clockwise, as Godot wants it.
## The alpha of the vertex colour is the material: 0 rubber and cloth, 0.5 painted steel, 1 bare metal.

var pos := PackedVector3Array()
var nor := PackedVector3Array()
var col := PackedColorArray()
var mat := 0.5
var xf := Transform3D() ## moves all that is added now


static func rgb(hex: int, m := 0.5) -> Color:
	var c := Color.hex((hex << 8) | 255).srgb_to_linear()
	c.a = m
	return c


## A flat convex face. `inside` is a point behind the face.
func face(p: Array, inside: Vector3, color: int) -> void:
	var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
	var flip := n.dot(p[0] - inside) < 0.0
	if flip: n = -n
	var c := rgb(color, mat)
	var wn := (xf.basis * n).normalized()
	for i in range(1, p.size() - 1):
		var a: Vector3 = p[i + 1]
		var b: Vector3 = p[i]
		if flip:
			a = p[i]
			b = p[i + 1]
		for q in [p[0], a, b]:
			pos.append(xf * q)
			nor.append(wn)
			col.append(c)


## A block around the point c. rot: Euler angles
func block(size: Vector3, c: Vector3, color: int, rot := Vector3.ZERO) -> void:
	var h := size * 0.5
	var b := Basis.from_euler(rot)
	var v := []
	for i in 8: v.append(c + b * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	for q in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		face([v[q[0]], v[q[1]], v[q[2]], v[q[3]]], c, color)


## The same with y as the bottom, as in the browser game
func box(w: float, h: float, d: float, x: float, y: float, z: float, color: int, ry := 0.0, rz := 0.0) -> void:
	block(Vector3(w, h, d), Vector3(x, y + h * 0.5, z), color, Vector3(0, ry, rz))


## A block with cut edges. The edges catch the light. y is the bottom
func soft(w: float, h: float, d: float, x: float, y: float, z: float, color: int, e := 0.03) -> void:
	var c := Vector3(x, y + h * 0.5, z)
	var H := Vector3(w, h, d) * 0.5
	var pt := func(sx: int, sy: int, sz: int, axis: int) -> Vector3: # the corner on the face of this axis
		var o := H - Vector3(e, e, e)
		o[axis] += e
		return c + o * Vector3(sx, sy, sz)
	for ax in 3:
		var u := (ax + 1) % 3
		var w2 := (ax + 2) % 3
		for s in [-1, 1]:
			var f := []
			for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var g := [0, 0, 0]
				g[ax] = s
				g[u] = q[0]
				g[w2] = q[1]
				f.append(pt.call(g[0], g[1], g[2], ax))
			face(f, c, color)
			for t in [-1, 1]: # the cut edge between the faces ax and u
				var f2 := []
				for q in [[ax, -1], [ax, 1], [u, 1], [u, -1]]:
					var g := [0, 0, 0]
					g[ax] = s
					g[u] = t
					g[w2] = q[1]
					f2.append(pt.call(g[0], g[1], g[2], q[0]))
				face(f2, c, color)
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]: face([pt.call(sx, sy, sz, 0), pt.call(sx, sy, sz, 1), pt.call(sx, sy, sz, 2)], c, color)


## A convex outline in the plane x, y that goes from z0 to z1
func prism(outline: Array, z0: float, z1: float, color: int) -> void:
	var c := Vector2.ZERO
	for p in outline: c += p / outline.size()
	var mid := Vector3(c.x, c.y, (z0 + z1) * 0.5)
	for z in [z0, z1]: face(outline.map(func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, z)), mid, color)
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		face([Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1)], mid, color)


## A round bar from a to b. ra and rb: radius at the ends
func rod(a: Vector3, b: Vector3, ra: float, color: int, n := 8, rb := -1.0) -> void:
	if rb < 0.0: rb = ra
	var d := (b - a).normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := d.cross(u)
	var mid := (a + b) * 0.5
	var A := []
	var B := []
	for i in n:
		var o := u * cos(TAU * i / n) + w * sin(TAU * i / n)
		A.append(a + o * ra)
		B.append(b + o * rb)
	for i in n:
		var j := (i + 1) % n
		if ra < 0.0001: face([A[i], B[j], B[i]], mid, color)
		elif rb < 0.0001: face([A[i], A[j], B[i]], mid, color)
		else: face([A[i], A[j], B[j], B[i]], mid, color)
	if ra > 0.0001: face(A, mid, color)
	if rb > 0.0001: face(B, mid, color)


func cyl(rt: float, rb: float, h: float, x: float, y: float, z: float, color: int, n := 10) -> void:
	rod(Vector3(x, y, z), Vector3(x, y + h, z), rb, color, n, rt)


## A soft line through points: pipes with corners, cables
func line(p: Array, r: float, color: int, n := 6) -> void:
	for i in p.size() - 1: rod(p[i], p[i + 1], r, color, n)


## A cable that hangs between two points
func cable(a: Vector3, b: Vector3, sag: float, r: float, color: int, parts := 8) -> void:
	var p := []
	for i in parts + 1:
		var t := float(i) / parts
		p.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	line(p, r, color, 5)


## A ring. axis: the direction through the hole
func ring(c: Vector3, axis: Vector3, R: float, r: float, color: int, n := 20, m := 6, colors: Array = []) -> void:
	var d := axis.normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := d.cross(u)
	var at := func(i: int, j: int) -> Vector3:
		var o := u * cos(TAU * i / n) + w * sin(TAU * i / n)
		return c + o * (R + r * cos(TAU * j / m)) + d * r * sin(TAU * j / m)
	for i in n:
		var mid: Vector3 = c + (u * cos(TAU * (i + 0.5) / n) + w * sin(TAU * (i + 0.5) / n)) * R
		for j in m: face([at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)], mid, colors[i * colors.size() / n] if colors else color)


## A row of bolt heads
func bolts(a: Vector3, b: Vector3, n: int, size := 0.035, color := 0x6d797e) -> void:
	var m := mat
	mat = 0.9
	for i in n: block(Vector3.ONE * size, a.lerp(b, (i + 0.5) / n), color, Vector3(0.4, 0.5, 0.3))
	mat = m


func mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nor
	a[Mesh.ARRAY_COLOR] = col
	var m := ArrayMesh.new()
	if pos.size(): m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
