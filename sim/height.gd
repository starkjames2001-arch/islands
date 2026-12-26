class_name IslandHeight
extends RefCounted
## The heights of the ground of one island. The world draws the same triangles, so the rules and the picture agree.

const RINGS := [0.0, 0.09, 0.16, 0.23, 0.3, 0.365, 0.43, 0.49, 0.55, 0.605, 0.66, 0.71, 0.76, 0.805, 0.85, 0.885, 0.915, 0.94, 0.96, 0.98, 1.0, 1.02, 1.05, 1.1]
const SEA := -0.6
const FORD := -0.75 ## the ground of a marsh below this is under water, and a tank is slow there

static var _made := {} ## id -> IslandHeight. The islands are the same in each war

var id := ""
var cx := 0.0
var cz := 0.0
var r := 0.0
var look := "" ## the landscape, see Land.SPEC
var dock := 0.0
var coast: Land.Coast
var spec: Dictionary
var n := 96
var pads: Array[Vector2] = []
var solid: Array[Vector2] = [] ## the old houses
var ang := PackedFloat32Array()
var dir := PackedVector2Array() ## the point on the coast for each sector
var ys := PackedFloat32Array() ## heights, ring by ring
var flat_at: Array = [] ## [place, inner radius, outer radius, height]
var _peaks: Array = [] ## [kind, place, second place, radius, height]


func _init(is_: Variant) -> void:
	id = is_.id; cx = is_.x; cz = is_.z; r = is_.r; dock = is_.dock
	coast = Land.coast(cx)
	spec = Land.SPEC[id]
	look = spec.biome
	n = clampi(int(r * 1.6), 128, 208)
	for q: Dictionary in spec.peaks:
		var a := Land.spot(coast, q.at)
		_peaks.append([q.kind, a, Land.spot(coast, q.to) if q.has("to") else a, q.r, q.h, q.get("gaps", [])])
	pads = Land.pads(coast)
	for q: Array in Land.houses(coast):
		solid.append(q[0])
	for p in pads:
		flat_at.append([p, 10.5, 22.0, maxf(_raw(p.x, p.y), 1.5)])
	for p in solid:
		flat_at.append([p, 4.0, 10.0, maxf(_raw(p.x, p.y), 1.2)])
	flat_at.append([Vector2.ZERO, 11.0, 28.0, maxf(_raw(0.0, 0.0), 1.8)])
	for k in n:
		var a := (k + (_h(k, 3) - 0.5) * 0.45) / n * TAU
		ang.append(a)
		dir.append(Vector2.from_angle(a) * coast.shore(a))
	for i in RINGS.size():
		for k in n:
			var p: Vector2 = dir[k] * RINGS[i]
			ys.append(_full(p.x, p.y) if i else flat_at[-1][3])


func _h(a: float, b: float) -> float:
	return fposmod(sin(a * 127.1 + b * 311.7 + cx) * 43758.5, 1.0)


## 0 = beach, 1 = cliff
func cliff(th: float) -> float:
	var s := cx * 0.013 + cz * 0.017
	var v: float = sin(2.0 * th + s) * 0.6 + sin(3.0 * th + s * 2.1) * 0.45 + sin(7.0 * th + s) * 0.12 + spec.cliff
	return smoothstep(0.05, 0.4, v) * smoothstep(0.35, 0.65, absf(Rules.turn_diff(th, dock)))


func _raw(x: float, z: float) -> float: # height without the flat places
	var p := Vector2(x, z)
	var th := atan2(z, x)
	var d := coast.along(p)
	var c := cliff(th)
	if d <= 0:
		return SEA + maxf(-4.5, d * lerpf(0.3, 1.1, c))
	var beach := 3.2 * smoothstep(0.0, 17.0, d) + 2.6 * smoothstep(12.0, 38.0, d)
	var high := 7.4 * smoothstep(-1.0, 5.5, d) + 1.6 * smoothstep(5.0, 12.0, d) - 3.2 * smoothstep(10.0, 38.0, d) # inland they have the same height
	var y := SEA + lerpf(beach, high, c)
	var w := 0.5 + 0.3 * sin(x * 0.047 + cz) * cos(z * 0.052 + cx) + 0.2 * sin(x * 0.021 - z * 0.034 + cx)
	w += 0.16 * sin(x * 0.13 + z * 0.05) * sin(z * 0.12 - x * 0.04)
	y += (spec.hill as float) * w * w * smoothstep(4.0, 30.0, d) * lerpf(0.35, 1.0, smoothstep(12.0, 52.0, p.length()))
	if spec.has("marsh"):
		var v := sin(x * 0.055 + sin(z * 0.04 + 1.0) * 1.7) + sin(z * 0.062 + sin(x * 0.05) * 1.5)
		y = lerpf(minf(y, 1.5 + w * 0.5), -1.25, 1.0 - smoothstep(0.16, 0.42, absf(v)))
	for q: Array in _peaks:
		y = _peak(q, p, y, d, th)
	return y


## Adds one mountain (or a hole) to the height y. d: metres to the coast.
func _peak(q: Array, p: Vector2, y: float, d: float, th: float) -> float:
	var top: float = q[4]
	if q[0] == "tilt": # the whole island goes up to a high coast at the back
		var up := -p.dot(Vector2.from_angle(dock)) / coast.shore(dock + PI)
		return y + top * smoothstep(-0.35, 0.95, up) * smoothstep(0.0, 5.0, d)
	if q[0] == "rim": # a wall around the island, with gaps
		var f := p.length() / coast.shore(th)
		var k := clampf(1.0 - absf(f - 0.845) / (q[3] as float), 0.0, 1.0)
		if k <= 0.0:
			return y
		for gap: Array in q[5]:
			k *= smoothstep(gap[1] * 0.6, gap[1] * 1.25, absf(Rules.turn_diff(gap[0] + dock, th)))
		return y + top * pow(k, 0.8) * (0.86 + 0.2 * sin(th * 5.0 + cx) + 0.1 * sin(th * 13.0))
	var near := Geometry2D.get_closest_point_to_segment(p, q[1], q[2]) if q[1] != q[2] else q[1] as Vector2
	var v := p - near
	var u: float = v.length() / q[3]
	var a := v.angle()
	if q[0] == "alp":
		u *= 1.0 + 0.16 * sin(a * 5.0 + cx) + 0.07 * sin(a * 11.0)
	elif q[0] in ["mesa", "tor", "pit"]:
		u *= 1.0 + 0.05 * sin(a * 4.0 + cx) + 0.05 * sin(a * 9.0 + cz)
	if u >= 1.0:
		return y
	var more := 0.0
	match q[0]:
		"volcano":
			more = top * pow(1.0 - maxf(u, 0.2), 1.45) * (1.0 + 0.05 * sin(a * 9.0) * smoothstep(0.2, 0.4, u))
			more -= 7.5 * (1.0 - smoothstep(0.08, 0.2, u))
		"cone":
			more = top * pow(1.0 - u, 1.5) + 1.5 * sin(a * 6.0) * u * (1.0 - u)
		"alp":
			more = top * pow(1.0 - u, 1.3)
		"mesa":
			more = top * (0.3 * (1.0 - smoothstep(0.84, 1.0, u)) + 0.4 * (1.0 - smoothstep(0.76, 0.83, u)) + 0.3 * (1.0 - smoothstep(0.62, 0.69, u)))
		"tor": # columns of rock
			more = top * (1.0 - smoothstep(0.35, 1.0, u)) * (0.8 + 0.4 * _h(floorf(p.x / 5.0), floorf(p.y / 5.0)))
		"ridge":
			var along := (near - (q[1] as Vector2)).length()
			more = top * pow(1.0 - u, 1.15) * (0.78 + 0.24 * sin(along * 0.16 + cx) + 0.1 * sin(along * 0.43))
		"head":
			more = top * (1.0 - smoothstep(0.5, 1.0, u))
		"pit": # steps down to a lake
			var floor_y := 6.5
			floor_y = lerpf(floor_y, 3.0, 1.0 - smoothstep(0.76, 0.81, u))
			floor_y = lerpf(floor_y, 0.6, 1.0 - smoothstep(0.58, 0.63, u))
			floor_y = lerpf(floor_y, -2.8, 1.0 - smoothstep(0.40, 0.46, u))
			return lerpf(y + 3.0 * smoothstep(1.0, 0.93, u), floor_y, 1.0 - smoothstep(0.92, 0.97, u))
	return y + more * smoothstep(0.0, 6.0, d)


func _full(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var y := _raw(x, z)
	var most := 0.0
	var sum := 0.0
	var mix := 0.0
	for f: Array in flat_at:
		var g := p.distance_to(f[0])
		if g < f[2]:
			var k := 1.0 - smoothstep(f[1], f[2], g)
			most = maxf(most, k)
			k = k / (1.0001 - k) # the nearest flat place is much stronger than the next one
			sum += k
			mix += k * f[3]
	if sum > 0.0:
		y = lerpf(y, mix / sum, most)
	# the track to the dock goes up slowly
	var e := Vector2.from_angle(dock)
	var u := p.dot(e)
	var side := absf(p.cross(e))
	var end := coast.shore(dock) - 14.0
	if u > 9.0 and u < end and side < 13.0:
		y = lerpf(y, lerpf(flat_at[-1][3], 2.2, smoothstep(9.0, end, u)), 1.0 - smoothstep(4.0, 13.0, side))
	return y


## How fast a tank drives here, 0.4 to 1: slower in shallow water and on steep ground. a: the way it goes.
func going(wx: float, wz: float, a: float) -> float:
	var y := height(wx, wz)
	if y < FORD:
		return 0.55
	var up := (height(wx + cos(a) * 3.0, wz + sin(a) * 3.0) - y) / 3.0
	return clampf(1.12 - maxf(up, -up * 0.4) * 0.8, 0.4, 1.0) if y > -50.0 else 1.0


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
