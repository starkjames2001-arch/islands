class_name IslandHeight
extends RefCounted
## The heights of the ground of one island. The world draws the same triangles, so the rules and the picture agree.

const RINGS := [0.0, 0.09, 0.16, 0.23, 0.3, 0.365, 0.43, 0.49, 0.55, 0.605, 0.66, 0.71, 0.76, 0.805, 0.85, 0.885, 0.915, 0.94, 0.96, 0.98, 1.0, 1.02, 1.05, 1.1]
const HILL := {"cinder": 14.5, "saltmarsh": 5.5, "foundry": 11.5, "kettle": 16.5}
const SEA := -0.6

static var _made := {} ## id -> IslandHeight. The islands are the same in each war

var id := ""
var cx := 0.0
var cz := 0.0
var r := 0.0
var look := ""
var dock := 0.0
var n := 96
var pads: Array[Vector2] = []
var solid: Array[Vector2] = []
var ang := PackedFloat32Array()
var dir := PackedVector2Array() ## the point on the coast for each sector
var ys := PackedFloat32Array() ## heights, ring by ring
var flat_at: Array = [] ## [place, inner radius, outer radius, height]


func _init(is_: Variant) -> void:
	id = is_.id; cx = is_.x; cz = is_.z; r = is_.r; look = is_.look; dock = is_.dock
	n = clampi(int(r * 1.1), 88, 144)
	for k in 8:
		var th := dock + PI / 8 + k * PI / 4
		pads.append(Vector2.from_angle(th) * Rules.shore(cx, cz, r, th) * 0.6)
	for k: int in [1, 2, 3, 5, 6, 7]:
		var th := dock + k * PI / 4
		solid.append(Vector2.from_angle(th) * Rules.shore(cx, cz, r, th) * 0.82)
	for p in pads:
		flat_at.append([p, 10.5, 23.0, _raw(p.x, p.y)])
	for p in solid:
		flat_at.append([p, 4.0, 10.0, _raw(p.x, p.y)])
	flat_at.append([Vector2.ZERO, 11.0, 30.0, _raw(0.0, 0.0)])
	for k in n:
		var a := (k + (_h(k, 3) - 0.5) * 0.45) / n * TAU
		ang.append(a)
		dir.append(Vector2.from_angle(a) * Rules.shore(cx, cz, r, a))
	for i in RINGS.size():
		for k in n:
			var p: Vector2 = dir[k] * RINGS[i]
			ys.append(_full(p.x, p.y) if i else flat_at[-1][3])


func _h(a: float, b: float) -> float:
	return fposmod(sin(a * 127.1 + b * 311.7 + cx) * 43758.5, 1.0)


## 0 = beach, 1 = cliff
func cliff(th: float) -> float:
	var s := cx * 0.013 + cz * 0.017
	var v := sin(2.0 * th + s) * 0.6 + sin(3.0 * th + s * 2.1) * 0.45 + sin(7.0 * th + s) * 0.12 + (0.25 if look == "kettle" else -0.25 if look == "saltmarsh" else 0.05)
	return smoothstep(0.05, 0.4, v) * smoothstep(0.35, 0.65, absf(Rules.turn_diff(th, dock)))


func _raw(x: float, z: float) -> float: # height without the flat places
	var th := atan2(z, x)
	var d := Rules.shore(cx, cz, r, th) - sqrt(x * x + z * z)
	var c := cliff(th)
	if d <= 0:
		return SEA + maxf(-4.5, d * lerpf(0.3, 1.1, c))
	var y := SEA + lerpf(3.2 * smoothstep(0.0, 17.0, d), 7.4 * smoothstep(-1.0, 5.5, d) + 1.6 * smoothstep(5.0, 12.0, d), c)
	var w := 0.5 + 0.3 * sin(x * 0.047 + cz) * cos(z * 0.052 + cx) + 0.2 * sin(x * 0.021 - z * 0.034 + cx)
	w += 0.16 * sin(x * 0.13 + z * 0.05) * sin(z * 0.12 - x * 0.04)
	return y + (HILL[look] as float) * w * w * smoothstep(4.0, 30.0, d)


func _full(x: float, z: float) -> float:
	var y := _raw(x, z)
	for f: Array in flat_at:
		var g := Vector2(x, z).distance_to(f[0])
		if g < f[2]:
			y = lerpf(y, f[3], 1.0 - smoothstep(f[1], f[2], g))
	# the track to the dock goes up slowly
	var e := Vector2.from_angle(dock)
	var u := Vector2(x, z).dot(e)
	var side := absf(Vector2(x, z).cross(e))
	var end := Rules.shore(cx, cz, r, dock) - 14.0
	if u > 9.0 and u < end and side < 13.0:
		y = lerpf(y, lerpf(flat_at[-1][3], 2.2, smoothstep(9.0, end, u)), 1.0 - smoothstep(4.0, 13.0, side))
	return y


## Height of the ground at a place in the world. -100: not on this island
func height(wx: float, wz: float) -> float:
	var p := Vector2(wx - cx, wz - cz)
	if absf(p.x) > r * 1.35 or absf(p.y) > r * 1.35:
		return -100.0
	var th := fposmod(atan2(p.y, p.x), TAU)
	var k := int(th / TAU * n)
	var a := 0.0
	var b := 0.0
	var j := 0
	for try_ in 3: # the sectors are not equal: look next to the first guess
		k = posmod(k, n)
		j = (k + 1) % n
		var A := dir[k]
		var B := dir[j]
		var det := A.cross(B)
		a = p.cross(B) / det
		b = A.cross(p) / det
		if b < 0:
			k -= 1
		elif a < 0:
			k += 1
		else:
			break
	a = maxf(a, 0)
	b = maxf(b, 0)
	k = posmod(k, n)
	var f := a + b
	var last: int = RINGS.size() - 1
	if f >= RINGS[last]:
		return -100.0
	var i := 0
	while f > RINGS[i + 1]:
		i += 1
	var f0: float = RINGS[i]
	var f1: float = RINGS[i + 1]
	var v := (f - f0) / (f1 - f0)
	var u0 := i * n + k
	var u1 := i * n + j
	var w0 := (i + 1) * n + k
	var w1 := (i + 1) * n + j
	if i == 0:
		return ys[0] * (1.0 - v) + v * lerpf(ys[w0], ys[w1], b / maxf(f, 1e-6))
	# two triangles. (b runs along the ring: 0 .. f)
	if (i + k) % 2 == 0: # split from u0 to w1
		var bb := b
		var t := (f - f0) / (f1 - f0)
		if bb <= t * f1: # u0 w1 w0
			return ys[u0] * (1.0 - t) + ys[w1] * (bb / f1) + ys[w0] * (t - bb / f1)
		var c1 := (bb - t * f1) / f0
		return ys[w1] * t + ys[u1] * c1 + ys[u0] * (1.0 - t - c1)
	else: # split from u1 to w0
		var t2 := (f - f0) / (f1 - f0)
		if b >= (1.0 - t2) * f0: # u1 w1 w0
			var c2 := (b - (1.0 - t2) * f0) / f1
			return ys[u1] * (1.0 - t2) + ys[w1] * c2 + ys[w0] * (t2 - c2)
		var c3 := b / f0
		return ys[w0] * t2 + ys[u1] * c3 + ys[u0] * (1.0 - t2 - c3)


## The heights of an island, made one time.
static func of(one: Island) -> IslandHeight:
	if not _made.has(one.id):
		_made[one.id] = IslandHeight.new(one)
	return _made[one.id]
