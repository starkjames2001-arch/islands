class_name Flora
extends RefCounted
## The plants and stones of the islands. Each kind is one small mesh, made one time.

## kind -> true: it bends in the wind and burns
const KINDS := ["pine", "snowpine", "leaf", "autumn", "palm", "dead", "bush", "reed", "grass", "cactus", "flower", "lily"]
const SMALL := ["grass", "flower", "reed", "lily", "bush"] ## not drawn from far away, no shadow
const GREEN := [0x64803c, 0x56713a, 0x6d8842]

static var _made := {}


static func mesh_of(kind: String) -> ArrayMesh:
	if not _made.has(kind):
		var k := Kit.new()
		_draw(k, kind)
		_made[kind] = k.mesh()
	return _made[kind]


static func _draw(k: Kit, kind: String) -> void:
	match kind:
		"pine", "snowpine":
			var snow := kind == "snowpine"
			k.cyl(0.13, 0.2, 0.9, 0, -0.2, 0, 0x5a4330, 5)
			for c: Array in [[1.2, 0.55, 1.35, 0x45602f], [0.95, 1.25, 1.25, 0x4f6b36], [0.62, 1.95, 1.2, 0x5b783d]]:
				k.cyl(0.02, c[0], c[2], 0, c[1], 0, 0x3d5440 if snow else c[3], 6)
				if snow:
					k.cyl(0.02, c[0] * 0.66, c[2] * 0.72, 0, c[1] + c[2] * 0.36, 0, 0xe9eef0, 6)
		"leaf", "autumn":
			var c: Array = GREEN if kind == "leaf" else [0xc2702c, 0xd49a35, 0xa8482a]
			k.cyl(0.12, 0.2, 1.2, 0, -0.2, 0, 0x5a4330, 5)
			k.ball(0.95, 0, 1.55, 0, c[0], 6, Vector3(1.1, 0.85, 1.0))
			k.ball(0.62, 0.55, 1.25, 0.4, c[1], 5)
			k.ball(0.55, -0.5, 1.15, -0.35, c[2], 5)
		"palm":
			var p := Vector3(0, -0.2, 0)
			for i in 4: # a bent trunk
				var q := p + Vector3(0.10 + i * 0.09, 0.72, 0)
				k.beam(p, q, 0.24 - i * 0.03, 0x8a7354)
				p = q
			for i in 7:
				var d := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 7.0 + 0.3)
				var s := d.cross(Vector3.UP) * 0.24
				var a := p + d * 0.75 + Vector3(0, 0.22, 0)
				var b := p + d * 1.45 - Vector3(0, 0.42, 0)
				var c := Kit.hex([0x5d8a3a, 0x6b9a3f, 0x527c36][i % 3])
				for side in 2: # leaves have two sides
					var m := p - Vector3(0, 1, 0) if side == 0 else p + Vector3(0, 9, 0)
					k.face(PackedVector3Array([p, a + s, a - s]), c, m)
					k.face(PackedVector3Array([a + s, b, a - s]), c.darkened(0.1), m)
			for i in 3:
				k.ball(0.12, p.x + cos(i * 2.1) * 0.16, p.y - 0.12, sin(i * 2.1) * 0.16, 0x6b4a2c, 5)
		"dead":
			k.cyl(0.05, 0.17, 2.6, 0, -0.2, 0, 0x4b443d, 5)
			for i in 5:
				var a := i * 2.4
				var y := 0.9 + i * 0.3
				k.beam(Vector3(0, y, 0), Vector3(cos(a) * (1.0 - i * 0.12), y + 0.55, sin(a) * (1.0 - i * 0.12)), 0.07, 0x554d45)
		"bush":
			k.ball(0.45, 0, 0.2, 0, 0x66783c, 5, Vector3(1.2, 0.8, 1.0))
			k.ball(0.3, 0.38, 0.12, 0.2, 0x768745, 5)
		"cactus":
			k.cyl(0.17, 0.2, 2.0, 0, -0.1, 0, 0x5f7f4a, 6)
			for s: float in [-1.0, 1.0]:
				k.beam(Vector3(0, 0.8 + s * 0.15, 0), Vector3(s * 0.5, 0.9 + s * 0.15, 0), 0.2, 0x5f7f4a)
				k.beam(Vector3(s * 0.5, 0.82 + s * 0.15, 0), Vector3(s * 0.5, 1.5 + s * 0.15, 0), 0.2, 0x688a50)
		"reed", "grass", "flower":
			var n := 7 if kind == "reed" else 5
			for i in n:
				var a := i * 2.4
				var h: float = (1.5 if kind == "reed" else 0.62) * (0.75 + 0.35 * absf(sin(i * 3.7)))
				var o := Vector3(cos(a), 0, sin(a)) * (0.12 + 0.05 * i)
				var w := Vector3(-sin(a), 0, cos(a)) * 0.05
				var tip := o * 1.9 + Vector3(0, h, 0)
				var c := Kit.hex(0xffffff if kind == "grass" else [0x9a9a55, 0x84904a][i % 2] if kind == "reed" else 0x6f8a42)
				k.face(PackedVector3Array([o - w, o + w, tip]), c, o * 9.0)
				k.face(PackedVector3Array([o - w, o + w, tip]), c, -o * 9.0)
				if kind == "reed" and i % 2 == 0:
					k.beam(tip - Vector3(0, 0.1, 0), tip + Vector3(0, 0.25, 0), 0.08, 0x6b4a2c)
				if kind == "flower":
					k.ball(0.09, tip.x, tip.y, tip.z, [0xe6d9f0, 0xe8c84c, 0xc77bb8][i % 3], 4)
		"lily":
			k.mark(-0.5, 0.5, -0.4, 0.4, 0.0, 0x5f8a45)
			k.mark(0.6, 1.2, 0.2, 0.7, 0.0, 0x6c974c)


static func rock(i: int) -> ArrayMesh:
	var key := "rock%d" % i
	if not _made.has(key):
		var k := Kit.new()
		k.rock(Transform3D(), 0xffffff, i * 9 + 4)
		_made[key] = k.mesh()
	return _made[key]
