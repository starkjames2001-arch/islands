class_name Land
extends RefCounted
## The design of each island: coast, mountains, building places. No heights of points here, see IslandHeight.
## All angles are measured from the dock (0 = at the dock, PI = behind the command building).
## The islands never change, so everything is made one time and all wars share it.

## long: [angle, k] makes the island longer in this direction. bites: bays [angle, half width, depth]. horns: capes, the same.
## (width in radians, depth as a part of the radius)
## rough: small bays. back: half of the angle behind the command building that has no building places, for the mountain. front: the same at the dock.
## hill: height of the soft hills. cliff: more than 0 = more cliffs, less = more beach. house: how far out the old houses stand.
## things: landmarks that tanks drive around: [angle, part of the way to the coast, radius in metres].
## peaks: kind, at [angle, part of the way to the coast], r, h, and solid = this radius is too steep to drive.
const SPEC := {
	"cinder": {"biome": "ash", "long": [1.5, 0.05], "bites": [[1.35, 0.28, 0.25], [5.2, 0.2, 0.16]], "horns": [[3.6, 0.35, 0.12], [2.5, 0.25, 0.08]], "rough": 0.02, "back": 1.0, "hill": 7.0, "cliff": -0.1,
		"things": [[2.2, 0.83, 9.0]], "peaks": [{"kind": "volcano", "at": [PI, 0.6], "r": 46.0, "h": 37.0, "solid": 27.0}]},
	"saltmarsh": {"biome": "marsh", "long": [0.4, 0.05], "bites": [[1.2, 0.22, 0.3], [2.75, 0.2, 0.34], [4.75, 0.24, 0.26]], "horns": [[2.0, 0.4, 0.08]], "rough": 0.03, "back": 0.0, "hill": 1.6, "cliff": -9.0, "marsh": true, "things": [[5.82, 0.86, 3.5], [3.45, 0.82, 3.5]], "peaks": []},
	"foundry": {"biome": "works", "long": [2.0, 0.17], "bites": [[4.3, 0.26, 0.26], [1.1, 0.2, 0.14]], "horns": [], "rough": 0.02, "back": 0.95, "hill": 9.0, "cliff": 0.1,
		"things": [[2.42, 0.78, 9.0], [3.92, 0.8, 11.0], [2.06, 0.84, 8.0], [3.72, 0.6, 6.0]], "peaks": [{"kind": "pit", "at": [PI, 0.62], "r": 37.0, "h": 13.0, "solid": 25.0}]},
	"harrow": {"biome": "heath", "long": [1.57, 0.3], "size": 0.92, "bites": [[1.0, 0.2, 0.1], [4.9, 0.16, 0.16]], "horns": [], "rough": 0.03, "back": 0.6, "hill": 6.0, "cliff": 0.35,
		"things": [[1.58, 0.83, 10.0]], "peaks": [{"kind": "ridge", "at": [2.1, 0.8], "to": [4.15, 0.8], "r": 21.0, "h": 27.0, "solid": 7.0}]},
	"tern": {"biome": "chalk", "long": [0.3, 0.17], "bites": [[1.9, 0.26, 0.2], [4.5, 0.2, 0.18]], "horns": [[2.7, 0.3, 0.1]], "rough": 0.025, "back": 0.3, "hill": 3.0, "cliff": 0.5,
		"things": [[2.66, 0.8, 5.5], [2.86, 0.8, 5.5], [3.06, 0.8, 5.5], [3.26, 0.8, 5.5], [3.68, 0.84, 9.0]], "peaks": [{"kind": "tilt", "at": [PI, 1.0], "r": 1.0, "h": 21.0}]},
	"maren": {"biome": "palm", "long": [0.0, 0.0], "bites": [[0.0, 0.6, 0.52]], "horns": [[0.95, 0.32, 0.18], [-0.95, 0.3, 0.2]], "rough": 0.012, "back": 0.4, "front": 0.55, "hill": 6.0, "cliff": -0.6,
		"things": [[5.42, 0.86, 6.0]], "peaks": [{"kind": "cone", "at": [PI, 0.62], "r": 34.0, "h": 21.0, "solid": 12.0}]},
	"anvil": {"biome": "desert", "long": [2.7, 0.15], "bites": [[1.2, 0.3, 0.24], [5.0, 0.24, 0.2]], "horns": [], "rough": 0.03, "back": 0.95, "hill": 6.0, "cliff": 0.2,
		"things": [[2.42, 0.58, 6.0], [2.42, 0.67, 5.0], [3.86, 0.57, 5.0], [4.03, 0.59, 5.0]],
		"peaks": [{"kind": "mesa", "at": [PI, 0.6], "r": 46.0, "h": 27.0, "solid": 43.0}, {"kind": "mesa", "at": [1.95, 0.93], "r": 14.0, "h": 15.0, "solid": 13.0}, {"kind": "mesa", "at": [4.4, 0.95], "r": 12.0, "h": 20.0, "solid": 11.0}]},
	"skerry": {"biome": "skerry", "long": [0.8, 0.08], "bites": [[0.8, 0.17, 0.36], [1.65, 0.16, 0.3], [2.5, 0.19, 0.4], [3.6, 0.17, 0.32], [4.6, 0.18, 0.38], [5.5, 0.16, 0.3]], "horns": [], "rough": 0.03, "back": 0.0, "hill": 6.0, "cliff": 0.3, "house": 0.8, "things": [[4.18, 0.83, 2.5]], "peaks": []},
	"lantern": {"biome": "autumn", "long": [0.0, 0.03], "bites": [[2.35, 0.3, 0.33], [3.95, 0.34, 0.36], [1.0, 0.18, 0.13]], "horns": [[PI, 0.26, 0.24]], "rough": 0.02, "back": 0.45, "hill": 10.0, "cliff": 0.0,
		"things": [[3.41, 0.36, 4.5], [2.87, 0.37, 4.5], [3.34, 0.46, 4.5], [2.94, 0.48, 4.5], [3.30, 0.58, 4.5], [2.99, 0.60, 4.5], [3.41, 0.71, 5.0], [0.62, 0.40, 3.5], [3.14, 0.86, 5.0]],
		"peaks": [{"kind": "head", "at": [PI, 0.86], "r": 27.0, "h": 19.0, "solid": 0.0}]},
	"blacktor": {"biome": "tor", "long": [2.9, 0.16], "bites": [[1.75, 0.2, 0.2], [4.05, 0.18, 0.26], [0.75, 0.16, 0.16]], "horns": [[4.7, 0.2, 0.1]], "rough": 0.045, "back": 0.9, "hill": 8.0, "cliff": 0.4,
		"things": [[2.42, 0.40, 5.0], [3.14, 0.36, 5.0], [3.74, 0.45, 5.0], [2.27, 0.79, 5.0], [3.74, 0.76, 5.0], [2.40, 0.55, 4.0], [2.52, 0.56, 4.0], [3.95, 0.81, 3.0], [0.31, 0.86, 6.0]],
		"peaks": [{"kind": "tor", "at": [2.85, 0.56], "r": 17.0, "h": 40.0, "solid": 14.0}, {"kind": "tor", "at": [3.5, 0.68], "r": 14.0, "h": 27.0, "solid": 11.0}, {"kind": "tor", "at": [2.6, 0.84], "r": 10.0, "h": 19.0, "solid": 8.0}, {"kind": "tor", "at": [3.05, 0.86], "r": 9.0, "h": 13.0, "solid": 7.0}]},
	"redoubt": {"biome": "snow", "long": [0.7, 0.13], "bites": [[5.0, 0.24, 0.25], [1.9, 0.2, 0.2]], "horns": [], "rough": 0.03, "back": 1.0, "hill": 9.0, "cliff": 0.3,
		"things": [[3.62, 0.53, 11.0], [4.00, 0.72, 3.0], [3.98, 0.59, 3.0], [3.93, 0.48, 3.0], [3.74, 0.36, 3.0], [2.42, 0.39, 4.5], [4.20, 0.83, 5.0], [2.13, 0.88, 5.0], [0.42, 0.85, 5.0]],
		"peaks": [{"kind": "alp", "at": [PI, 0.56], "r": 45.0, "h": 47.0, "solid": 28.0}, {"kind": "alp", "at": [2.45, 0.8], "r": 22.0, "h": 22.0, "solid": 11.0}]},
	"kettle": {"biome": "caldera", "long": [0.0, 0.0], "bites": [[0.0, 0.3, 0.1]], "horns": [[1.7, 0.4, 0.05]], "rough": 0.02, "back": 0.0, "hill": 4.0, "cliff": 0.7, "house": 0.4,
		"things": [[3.14, 0.34, 10.0], [2.00, 0.29, 5.0], [4.33, 0.31, 5.0], [1.15, 0.30, 5.0], [5.12, 0.32, 5.0], [0.11, 0.85, 3.5], [-0.11, 0.85, 3.5]],
		"peaks": [{"kind": "rim", "at": [0.0, 0.0], "r": 0.13, "h": 25.0, "gaps": [[0.0, 0.34], [2.7, 0.2]]}]},
}

const PLACES := 512 ## points of the table of the coast
const CELL := 10.0 ## metres between the points of the table of distances
const SEA_TABLE := 95.0 ## the table goes this far out to sea

static var _coasts := {} ## x of the island -> Coast


class Coast:
	var id := ""
	var x := 0.0
	var z := 0.0
	var r := 0.0
	var dock := 0.0
	var far := PackedFloat32Array() ## from the middle to the coast, for PLACES angles
	var flat := PackedFloat32Array() ## how much shorter the way to the coast is than the way along the radius
	var top := 0.0
	var gap := PackedFloat32Array() ## distance to the nearest coast, more than 0 on land
	var side := 0
	var edge := 0.0

	func _init(row: Dictionary) -> void:
		id = row.id; x = row.x; z = row.z; r = row.r; dock = row.dock
		var spec: Dictionary = SPEC[id]
		var points := PackedVector2Array()
		for k in PLACES:
			var th := TAU * k / PLACES
			far.append(r * _part(spec, th - dock, th))
			points.append(Vector2.from_angle(th) * far[k])
			top = maxf(top, far[k])
		for k in PLACES:
			var slope := (far[(k + 1) % PLACES] - far[k - 1]) / (2.0 * TAU / PLACES) / far[k]
			flat.append(1.0 / sqrt(1.0 + slope * slope))
		edge = top + SEA_TABLE
		side = ceili(edge * 2.0 / CELL) + 1
		for j in side:
			for i in side:
				var p := Vector2(i * CELL - edge, j * CELL - edge)
				var d := along(p)
				if d < 0.0: # look at the coast that is on this side
					var mid := int(fposmod(p.angle(), TAU) / TAU * PLACES)
					var best := INF
					for q in range(mid - 110, mid + 111, 5):
						best = minf(best, points[posmod(q, PLACES)].distance_squared_to(p))
					d = -sqrt(best)
				gap.append(d)

	func _part(spec: Dictionary, a: float, th: float) -> float:
		var v: float = spec.get("size", 1.0) + spec.long[1] * cos(2.0 * (a - spec.long[0]))
		for q: Array in spec.bites:
			v -= q[2] * exp(-pow(absf(Rules.turn_diff(q[0], a)) / q[1], 2.6))
		for q: Array in spec.horns:
			v += q[2] * exp(-pow(absf(Rules.turn_diff(q[0], a)) / q[1], 2.6))
		v += spec.rough * (sin(7.0 * th + x) * 0.7 + sin(12.0 * th + z) * 0.6 + sin(19.0 * th + x * 0.3) * 0.4) * smoothstep(0.1, 0.35, absf(Rules.turn_diff(0.0, a)))
		return clampf(v, 0.53, 1.185)

	func shore(th: float) -> float:
		var f := fposmod(th, TAU) / TAU * PLACES
		var k := int(f)
		return lerpf(far[k % PLACES], far[(k + 1) % PLACES], f - k)

	func along(p: Vector2) -> float:
		var f := fposmod(atan2(p.y, p.x), TAU) / TAU * PLACES
		var k := int(f)
		var i := k % PLACES
		return (lerpf(far[i], far[(k + 1) % PLACES], f - k) - p.length()) * flat[i]

	func depth(px: float, pz: float) -> float:
		var d := along(Vector2(px, pz))
		if d >= 0.0:
			return d
		var u := (px + edge) / CELL
		var v := (pz + edge) / CELL
		if u < 0.0 or v < 0.0 or u >= side - 1 or v >= side - 1:
			return top - sqrt(px * px + pz * pz)
		var i := int(u)
		var j := int(v)
		u -= i
		v -= j
		var n := j * side + i
		return minf(lerpf(lerpf(gap[n], gap[n + 1], u), lerpf(gap[n + side], gap[n + side + 1], u), v), 0.0)


static func coast(x: float) -> Coast:
	if _coasts.is_empty():
		for row: Dictionary in Rules.ISLANDS:
			_coasts[row.x] = Coast.new(row)
	return _coasts[x]


static func biome(id: String) -> String:
	return SPEC[id].biome


## A point on the island from [angle from the dock, part of the way to the coast].
static func spot(c: Coast, at: Array) -> Vector2:
	var th: float = c.dock + at[0]
	return Vector2.from_angle(th) * c.shore(th) * at[1]


## The angle of a thing that would stand at angle a (from the dock). The things make room for the mountain behind.
static func _make_room(c: Coast, a: float) -> float:
	var spec: Dictionary = SPEC[c.id]
	a = wrapf(a, -PI, PI)
	return c.dock + signf(a) * lerpf(spec.get("front", 0.0), PI - spec.back, absf(a) / PI)


## The 8 building places, measured from the middle of the island.
static func pads(c: Coast) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for k in 8:
		var th := _make_room(c, PI / 8.0 + k * PI / 4.0)
		out.append(Vector2.from_angle(th) * clampf(c.shore(th) * 0.6, 36.0, 84.0))
	return out


## The 6 old houses: [place, angle].
static func houses(c: Coast) -> Array:
	var out := []
	var far: float = SPEC[c.id].get("house", 0.82)
	for k: int in [1, 2, 3, 5, 6, 7]:
		var th := _make_room(c, k * PI / 4.0)
		out.append([Vector2.from_angle(th) * c.shore(th) * far, th])
	return out


## The steep parts of the mountains and the large landmarks, that nobody can drive on: [place, radius].
static func walls(c: Coast) -> Array:
	var out := []
	for q: Array in SPEC[c.id].get("things", []):
		out.append([spot(c, q), q[2]])
	for q: Dictionary in SPEC[c.id].peaks:
		if q.get("solid", 0.0) <= 0.0:
			continue
		var a := spot(c, q.at)
		if not q.has("to"):
			out.append([a, q.solid])
			continue
		var b := spot(c, q.to)
		var n := ceili(a.distance_to(b) / (q.solid * 1.5))
		for i in n + 1:
			out.append([a.lerp(b, float(i) / n), q.solid])
	return out


## The tracks: the dock, the command building, and a way around from place to place. Lines as [from, to].
static func tracks(c: Coast) -> Array:
	var p := pads(c)
	var out := [[Vector2.ZERO, Vector2.from_angle(c.dock) * c.shore(c.dock)]]
	for k: int in [0, 1, 2, 7, 6, 5]:
		out.append([p[k], p[k + (1 if k < 4 else -1)]])
	var fork := Vector2.from_angle(c.dock) * minf(p[0].length() * 0.75, c.shore(c.dock) - 12.0)
	out.append([fork, p[0]])
	out.append([fork, p[7]])
	return out
