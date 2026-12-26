class_name CargoShip
extends RefCounted
## The outside of the ship of the player: an old cargo ship, rebuilt for war. Sizes: docs/SHIP.md, rooms: ship/plan.gd.
## Hull and house are only skins that look to the outside, because the rooms are in them.
## Parts that the world can hide: see World.show_part().

const NAME := "SECOND WIND"
const HOME := "CINDER"

const RUST := 0x8a4a34
const RUST_LOW := 0x7c4230
const PATCH := 0x9c5a3a
const STREAK := 0x5e3123
const KEEL := 0x5c2a26
const WHITE := 0xdfe2dc
const CREAM := 0xc9ccc4 ## old white paint
const GREY := 0x767f86
const LIGHT := 0x8b949a
const LOW := 0x646d74
const DARK := 0x3a4146
const BLACK := 0x1a1f23
const DECK := 0x4b5358
const DECK2 := 0x545c62
const DECK3 := 0x444b50
const FLOOR := 0x5f4a40 ## the old main deck
const RAIL := 0x9aa4a8
const YELLOW := 0xd9a72c
const ORANGE := Models.ORANGE
const WARM := Models.WARM
const GLASS := Models.GLASS
const TYRE := 0x202427

## The hull: [x at the main deck, half width there, how far it leans to the front, how much narrower it gets below]
const RIBS := [
	[-52.0, 9.9, 0.05, 0.25], [-48.5, 11.3, 0.02, 0.12], [-43.0, 11.85, 0.0, 0.0], [-35.0, 11.85, 0.0, 0.0], [-26.2, 11.85, 0.0, 0.0], [-17.8, 11.85, 0.0, 0.0], [-10.0, 11.85, 0.0, 0.0],
	[-2.2, 11.85, 0.0, 0.0], [6.2, 11.85, 0.0, 0.0], [14.0, 11.85, 0.0, 0.0], [20.0, 11.7, 0.0, 0.03], [24.0, 11.4, 0.02, 0.08], [29.0, 10.8, 0.08, 0.17], [35.0, 9.2, 0.22, 0.3], [41.0, 6.7, 0.38, 0.42], [46.5, 3.5, 0.5, 0.5], [50.0, 0.45, 0.56, 0.5],
]
const LEVELS := [-5.0, -1.2, -0.3, 0.55, 1.75, 2.5, 7.4, 9.5, 12.1, 13.15] ## the last two only at the bow
const FULL := [0.7, 0.88, 0.913, 0.922, 0.935, 0.944, 0.99, 1.0, 1.025, 1.035]
const BOW_RIB := 11 ## the high bow starts at this rib
const WALL_RIB := 13 ## and here its solid rail

## Side doors: half width, lower and upper edge. Their places are in Rules.deck(0).doors
const DOOR := 4.2
const DOOR_Y0 := 2.5
const DOOR_Y1 := 7.4
const DOOR_LEAN := 0.112 ## the side of the hull leans out
const RAMP := 2.6 ## the second part of the ramp slides out so far
const OPEN := PI / 2 + 0.44

const HATCH := Rect2(20.5, -3, 4, 6) ## the front stairs, through flight deck, main deck and bow deck
const HOUSE_X := -30.75 ## the front wall of the house
const ROOF := 24.62 ## under the roof of the bridge
const GUN := Vector3(37, 13.0, 0)
const SMALL_GUNS := [Vector3(-41.5, 25.2, -5.1), Vector3(-41.5, 25.2, 5.1), Vector3(33.4, 12.1, -7.9)]

## On the main deck: [x, z, length, how many above each other, colour]
const CONTAINERS := [
	[-26.6, -8.6, 6.0, 2, 0x3f6f78], [-19.4, -8.6, 6.0, 1, 0x8a6a45], [-9.6, -8.6, 12.0, 2, 0x6f7a5a], [3.6, -8.6, 6.0, 1, ORANGE], [10.4, -8.6, 6.0, 2, 0x5f6a70], [17.0, -8.6, 6.0, 1, 0x3f6f78],
	[-24.8, 8.6, 6.0, 1, ORANGE], [-15.0, 8.6, 12.0, 2, 0x8a4a34], [-2.6, 8.6, 6.0, 1, 0x5f6a70], [4.0, 8.6, 6.0, 2, 0x3f6f78], [14.4, 8.6, 6.0, 2, 0x8a6a45],
]
## Smaller things: floor -> [kind, x, z, size x, size z, turn]
const THINGS := {
	"main": [["crates", -21.0, -4.6, 2.6, 2.4, 0.0], ["drums", -13.0, 5.0, 2.4, 1.6, 0.0], ["bench", -6.5, -5.2, 4.0, 1.4, 0.0], ["reel", 0.4, 5.2, 1.8, 1.8, 0.0], ["tyres", 6.6, -5.0, 1.8, 1.8, 0.0],
		["forklift", 9.6, 5.0, 3.2, 1.8, 0.2], ["crates", 17.6, 5.2, 2.6, 2.4, 0.1], ["bombs", 14.2, -5.0, 3.6, 1.6, 0.0], ["winch", -29.0, -5.4, 1.8, 2.2, 0.0], ["reel", -29.2, 4.6, 1.6, 1.8, 0.0]],
	"flight": [["launcher", 7.6, 13.2, 7.0, 2.8, 0.0], ["tractor", -19.6, 13.0, 3.0, 1.6, 0.0], ["crates", -13.0, 13.4, 2.6, 2.2, 0.1], ["bombs", -6.6, 13.4, 3.6, 1.6, 0.0], ["drums", -1.0, 13.7, 2.4, 1.6, 0.0], ["bottles", 14.0, 14.0, 2.6, 0.9, 0.0],
		["locker", -29.8, -13.2, 1.6, 3.0, 0.0], ["locker", -29.8, 13.2, 1.6, 3.0, 0.0]],
	"bow": [["winch", 29.6, -5.6, 1.8, 2.4, 0.0], ["winch", 44.2, 0.0, 1.8, 2.2, 0.0], ["bollard", 41.5, -5.2, 1.4, 0.6, -0.5], ["bollard", 42.6, 5.6, 1.4, 0.6, 0.5], ["bollard", 30.0, 9.6, 1.4, 0.6, 0.15], ["crates", 27.0, -8.2, 2.4, 2.4, 0.0], ["reel", 32.4, 8.6, 1.4, 1.6, 0.2]],
}
const POSTS := [-27.0, -14.0, -1.0, 12.0, 25.6] ## under the flight deck


## Places on a floor where nobody can walk: main, flight or bow.
static func blocks(floor_id: String) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for t: Array in THINGS[floor_id]:
		var s := Vector2(t[3], t[4])
		out.append(Rect2(Vector2(t[1], t[2]) - s / 2, s))
	match floor_id:
		"main":
			for c: Array in CONTAINERS:
				out.append(Rect2(c[0] - c[2] / 2, c[1] - 1.25, c[2], 2.5))
			for x: float in POSTS:
				for q: float in [-1.0, 1.0]:
					if x < 24.0:
						out.append(Rect2(x - 0.4, q * 10.9 - 0.4, 0.8, 0.8))
		"bow":
			out.append(Rect2(GUN.x - 4.0, -4.0, 8.0, 8.0))
			out.append(Rect2(SMALL_GUNS[2].x - 1.7, SMALL_GUNS[2].z - 1.7, 3.4, 3.4))
	return out


# ---------- the shape of the hull ----------

## A point of the skin: rib i, height of level j. Without the side: z is the half width.
static func _point(i: int, j: int) -> Vector3:
	var r: Array = RIBS[i]
	var up: float = LEVELS[j] - 9.5
	return Vector3(r[0] + up * r[2], LEVELS[j], r[1] * FULL[j] * (1.0 + minf(up, 0.0) * 0.1 * r[3]))


## Half width of the hull at a place.
static func half(x: float, y: float) -> float:
	var j := 0
	while j < LEVELS.size() - 2 and y > LEVELS[j + 1]:
		j += 1
	var k := inverse_lerp(LEVELS[j], LEVELS[j + 1], y)
	var last := _point(0, j).lerp(_point(0, j + 1), k)
	for i in range(1, RIBS.size()):
		var p := _point(i, j).lerp(_point(i, j + 1), k)
		if x <= p.x:
			return lerpf(last.z, p.z, clampf(inverse_lerp(last.x, p.x, x), 0.0, 1.0))
		last = p
	return 0.0


## A place on the skin. x along the hull to the right of somebody who looks at it, y up, z away from the hull.
static func skin(x: float, y: float, q: float, out := 0.05) -> Transform3D:
	var p := Vector3(x, y, q * half(x, y))
	var along := (Vector3(x + 0.5, y, q * half(x + 0.5, y)) - Vector3(x - 0.5, y, q * half(x - 0.5, y))).normalized() * q
	var up := Vector3(0, 0.4, q * (half(x, y + 0.2) - half(x, y - 0.2))).normalized()
	var n := along.cross(up).normalized()
	return Transform3D(Basis(along, n.cross(along), n), p + n * out)


# ---------- small helpers ----------

static func _quad(k: Kit, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, out: Vector3) -> void:
	k.face(PackedVector3Array([a, b, c, d]), color, (a + b + c + d) / 4.0 - out)


## Flat paint on the skin of the hull.
static func _paint(k: Kit, x0: float, x1: float, y0: float, y1: float, q: float, c: int, out := 0.05) -> void:
	var p := PackedVector3Array()
	for v: Array in [[x0, y0], [x1, y0], [x1, y1], [x0, y1]]:
		p.append(Vector3(v[0], v[1], q * (half(v[0], v[1]) + out)))
	k.face(p, Kit.hex(c), Vector3((x0 + x1) / 2, (y0 + y1) / 2, 0))


## A block on the skin. w along the hull, h up, d out of it.
static func _stud(k: Kit, x: float, y: float, q: float, w: float, h: float, d: float, c: int, a := 1.0) -> void:
	var t := Kit.new()
	t.box(w, h, d, 0, -h / 2, 0, c, 0, 0, 0, a)
	k.add(t, skin(x, y, q, d * 0.4))


## A floor from rows of [x, half width], with a hole. low: height of the lower side, or NAN for only the upper side.
static func _floor(k: Kit, rows: Array, y: float, c: int, hole := Rect2(), low := NAN, under := 0) -> void:
	var xs := []
	for r: Array in rows:
		xs.append(r[0])
	for x: float in [hole.position.x, hole.end.x]:
		if hole.has_area() and x > rows[0][0] and x < rows[-1][0]:
			xs.append(x)
	xs.sort()
	var wide := func(x: float) -> float:
		for i in rows.size() - 1:
			if x <= rows[i + 1][0]:
				return lerpf(rows[i][1], rows[i + 1][1], inverse_lerp(rows[i][0], rows[i + 1][0], x))
		return rows[-1][1]
	for i in xs.size() - 1:
		var a: float = xs[i]
		var b: float = xs[i + 1]
		if b - a < 0.001:
			continue
		var wa: float = wide.call(a)
		var wb: float = wide.call(b)
		var cut := hole.has_area() and (a + b) / 2 > hole.position.x and (a + b) / 2 < hole.end.x
		for part: Array in ([[-wa, -wb, hole.position.y, hole.position.y], [hole.end.y, hole.end.y, wa, wb]] if cut else [[-wa, -wb, wa, wb]]):
			_quad(k, Vector3(a, y, part[0]), Vector3(b, y, part[1]), Vector3(b, y, part[3]), Vector3(a, y, part[2]), Kit.hex(c), Vector3.UP)
			if not is_nan(low):
				_quad(k, Vector3(a, low, part[0]), Vector3(b, low, part[1]), Vector3(b, low, part[3]), Vector3(a, low, part[2]), Kit.hex(under), Vector3.DOWN)
		if not is_nan(low):
			for q: float in [-1.0, 1.0]:
				_quad(k, Vector3(a, low, q * wa), Vector3(b, low, q * wb), Vector3(b, y, q * wb), Vector3(a, y, q * wa), Kit.hex(LOW), Vector3(0, 0, q))
	if is_nan(low):
		return
	for e: Array in [[rows[0], -1.0], [rows[-1], 1.0]]:
		_quad(k, Vector3(e[0][0], low, -e[0][1]), Vector3(e[0][0], low, e[0][1]), Vector3(e[0][0], y, e[0][1]), Vector3(e[0][0], y, -e[0][1]), Kit.hex(LOW), Vector3(e[1], 0, 0))
	if hole.has_area():
		_rim(k, hole, low, y, DARK)


## The inner sides of a hole in a floor.
static func _rim(k: Kit, r: Rect2, y0: float, y1: float, c: int) -> void:
	var m := Vector3(r.get_center().x, 0, r.get_center().y)
	var o := [Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y)]
	for i in 4:
		var a: Vector3 = o[i]
		var b: Vector3 = o[(i + 1) % 4]
		_quad(k, a + Vector3.UP * y0, b + Vector3.UP * y0, b + Vector3.UP * y1, a + Vector3.UP * y1, Kit.hex(c), m - (a + b) / 2)


## An upright wall that looks to one side, with holes [from, to, y0, y1]. at: x or z of the wall, from u0 to u1.
static func _wall(k: Kit, axis_x: bool, at: float, out: float, u0: float, u1: float, y0: float, y1: float, c: int, holes := []) -> void:
	var put := func(a: float, b: float, lo: float, hi: float) -> void:
		var p := []
		for v: Vector2 in [Vector2(a, lo), Vector2(b, lo), Vector2(b, hi), Vector2(a, hi)]:
			p.append(Vector3(at, v.y, v.x) if axis_x else Vector3(v.x, v.y, at))
		_quad(k, p[0], p[1], p[2], p[3], Kit.hex(c), Vector3(out, 0, 0) if axis_x else Vector3(0, 0, out))
	var u := u0
	for h: Array in holes:
		put.call(u, h[0], y0, y1)
		if h[2] > y0:
			put.call(h[0], h[1], y0, h[2])
		put.call(h[0], h[1], h[3], y1)
		u = h[1]
	put.call(u, u1, y0, y1)


## Four thin boards around the outside of a house: x0 x1 z0 z1.
static func _band(k: Kit, r: Array, y: float, h: float, t: float, c: int) -> void:
	for q: int in [0, 1]:
		var s := -1.0 if q == 0 else 1.0
		k.box(t, h, r[3] - r[2] + t * 2, r[q] + s * t / 2, y, (r[2] + r[3]) / 2, c)
		k.box(r[1] - r[0], h, t, (r[0] + r[1]) / 2, y, r[2 + q] + s * t / 2, c)


static func _line(l: Array, y: float) -> PackedVector3Array:
	var p := PackedVector3Array()
	for v: Array in l:
		p.append(Vector3(v[0], y, v[1]))
	return p


static func _fence(k: Kit, l: Array, y: float, c := RAIL) -> void:
	k.rail(_line(l, y), 1.05, 2.2, c, 0.075)


static func _darker(c: int, by: float) -> int:
	return Color.hex((c << 8) | 255).darkened(by).to_rgba32() >> 8


# ---------- letters ----------

const FONT := {
	"A": [14, 17, 31, 17, 17], "C": [15, 16, 16, 16, 15], "D": [30, 17, 17, 17, 30], "E": [31, 16, 30, 16, 31], "I": [14, 4, 4, 4, 14], "N": [17, 25, 21, 19, 17],
	"O": [14, 17, 17, 17, 14], "R": [30, 17, 30, 18, 17], "S": [15, 16, 14, 1, 30], "W": [17, 17, 21, 27, 17], "T": [31, 4, 4, 4, 4], "0": [14, 17, 17, 17, 14], "7": [31, 1, 2, 4, 4],
}


## One letter in the plane z = 0, around the middle. h: its height.
static func _letter(k: Kit, text: String, h: float, c: int, m: Transform3D) -> void:
	var s := h / 5.0
	var rows: Array = FONT[text]
	for y in 5:
		var x := 0
		while x < 5:
			var x0 := x
			while x < 5 and int(rows[y]) >> (4 - x) & 1:
				x += 1
			if x > x0:
				var a := (x0 - 2.5) * s
				var b := (x - 2.5) * s
				var top := (2.5 - y) * s
				k.face(PackedVector3Array([Vector3(a, top - s, 0), Vector3(b, top - s, 0), Vector3(b, top, 0), Vector3(a, top, 0)]), Kit.hex(c), Vector3(0, 0, -1), m)
			x += 1


## Text on a flat wall. m: its middle, x to the right, y up, z to the reader.
static func _text(k: Kit, text: String, h: float, c: int, m: Transform3D) -> void:
	for i in text.length():
		if text[i] != " ":
			_letter(k, text[i], h, c, m * Transform3D(Basis(), Vector3((i - (text.length() - 1) / 2.0) * h * 1.2, 0, 0)))


## Text that follows the side of the hull.
static func _hull_text(k: Kit, text: String, x: float, y: float, q: float, h: float, c: int) -> void:
	for i in text.length():
		if text[i] != " ":
			_letter(k, text[i], h, c, skin(x + q * (i - (text.length() - 1) / 2.0) * h * 1.2, y, q, 0.09 if h < 2.0 else 0.24))


# ---------- the ship ----------

static func model() -> Dictionary:
	var k := Kit.new()
	_hull(k)
	_sides(k)
	_main_deck(k)
	_bow(k)
	_flight_deck(k)
	for c: Array in [[-18.0, -16.4, 1.0], [22.0, 16.4, -1.0]]:
		_crane(k, c[0], c[1], c[2])
	_roof(k)
	_funnel(k)
	var g := _gate()
	return {
		"body": k, "house": _house(), "shell": _shell(), "dark": _dark(), "dock": _dock(), "gate": g[0], "ramp": g[1],
		"gun": _gun(), "gun_at": GUN, "muzzle": 12.0, "gun_y": GUN.y + 1.5, "turn": 2.05, "scale": 1.0,
		"spin": [{"mesh": _radar(), "at": Vector3(-34.0, 26.7, 1.4), "axis": Vector3.UP, "speed": 1.5}, {"mesh": _small_radar(), "at": Vector3(-38.4, 31.6, -4.4), "axis": Vector3.UP, "speed": 3.6}],
		"small_guns": SMALL_GUNS.map(func(p: Vector3) -> Vector3: return p + Vector3(2.4, 1.8, 0)),
		"launcher": Vector3(7.6, 17.2, 13.2), "flares": Vector3(-38, 27, 0), "funnel": Vector3(-49.2, 32.2, 0),
		"fires": {"engine": Vector3(-46, 26, 6), "radar": Vector3(-36, 27, 0), "guns": Vector3(34, 14, 0)}, "burns": Vector3(-8, 16, -8),
	}


static func _hull(k: Kit) -> void:
	var belts := [KEEL, KEEL, BLACK, ORANGE, RUST, RUST, RUST_LOW, RUST_LOW, RUST_LOW]
	for q: float in [-1.0, 1.0]:
		var side := Vector3(1, 1, q)
		for i in RIBS.size() - 1:
			for j in LEVELS.size() - 1:
				if j == 7 and i < BOW_RIB or j == 8 and i < WALL_RIB:
					continue
				if j == 5 and (i == 4 or i == 7): # the doors
					continue
				var a := _point(i, j) * side
				var b := _point(i + 1, j) * side
				var c := _point(i + 1, j + 1) * side
				var d := _point(i, j + 1) * side
				var color := k._tone(Kit.hex(belts[j]))
				var mid := Vector3(minf((a.x + b.x) / 2, 30.0), a.y, 0)
				k.face(PackedVector3Array([a, b, c]), color, mid)
				k.face(PackedVector3Array([a, c, d]), color, mid)
				if j == 8: # the solid rail, seen from the deck
					_quad(k, a, b, c, d, Kit.hex(CREAM), Vector3(-0.6, 0, -q))
			if i >= WALL_RIB:
				k.beam(_point(i, 9) * side, _point(i + 1, 9) * side, 0.24, WHITE)
			var low := _point(i, 0) * side
			var low2 := _point(i + 1, 0) * side
			_quad(k, low, low2, Vector3(low2.x, -5, 0), Vector3(low.x, -5, 0), Kit.hex(KEEL), Vector3.DOWN)
	# the flat stern and the stem
	for j in 7:
		var a := _point(0, j)
		var b := _point(0, j + 1)
		_quad(k, Vector3(a.x, a.y, -a.z), a, b, Vector3(b.x, b.y, -b.z), k._tone(Kit.hex(belts[j])), Vector3(-1, 0, 0))
	for j in 9:
		var a := _point(RIBS.size() - 1, j)
		var b := _point(RIBS.size() - 1, j + 1)
		_quad(k, Vector3(a.x, a.y, -a.z), a, b, Vector3(b.x, b.y, -b.z), Kit.hex(belts[j]), Vector3(1, 0, 0))
	# rudder and propeller
	k.box(3.0, 4.2, 0.4, -53.6, -5.2, 0, KEEL)
	k.tube(0.5, 1.6, -52.6, -3.4, 0, DARK, 8)
	for i in 4:
		k.add(Kit.new().box(0.2, 2.0, 1.0, 0, 0.3, 0, 0xb08a3a, 0.5), Transform3D(Basis(Vector3.RIGHT, i * PI / 2), Vector3(-53.0, -3.4, 0)))


## All that is on the skin of the hull: plates, seams, rust, doors, fenders, anchors, name.
static func _sides(k: Kit) -> void:
	for q: float in [-1.0, 1.0]:
		# old plates of other colours
		for p: Array in [[-49.5, -45.0, 3.4, 6.4, PATCH], [-42.4, -36.0, 5.0, 7.3, LOW], [-34.4, -29.0, 2.8, 4.8, PATCH], [-16.6, -11.4, 4.2, 7.0, 0x71503f], [-9.4, -4.4, 2.7, 5.0, LOW], [7.6, 13.4, 3.0, 5.6, PATCH], [14.4, 19.4, 5.2, 7.2, GREY], [25.0, 28.6, 3.0, 6.0, 0x71503f]]:
			if q > 0 or p[0] != -9.4:
				_paint(k, p[0], p[1], p[2], p[3], q, p[4], 0.05)
				for x: float in [p[0], p[1]]: # welds
					_paint(k, x - 0.07, x + 0.07, p[2], p[3], q, STREAK, 0.07)
				for y: float in [p[2], p[3]]:
					_paint(k, p[0], p[1], y - 0.06, y + 0.06, q, STREAK, 0.07)
		# seams of the plates
		for x: float in [-47.0, -39.0, -32.0, -13.8, -6.4, 10.2, 17.0, 23.0, 32.0, 38.4]:
			_paint(k, x - 0.05, x + 0.05, 2.5, 7.4, q, RUST_LOW, 0.03)
			_paint(k, x - 0.05, x + 0.05, 7.4, 9.0, q, STREAK, 0.03)
		# frames press through the old plates
		for i in 9:
			var x: float = [-44.4, -41.0, -33.4, -30.2, -12.6, -7.4, 8.8, 15.8, 21.6][i]
			k.beam(Vector3(x, 1.9, q * (half(x, 1.9) + 0.02)), Vector3(x, 7.4, q * (half(x, 7.4) + 0.02)), 0.2, RUST_LOW)
			k.beam(Vector3(x, 7.4, q * (half(x, 7.4) + 0.02)), Vector3(x, 9.3, q * (half(x, 9.3) + 0.02)), 0.2, RUST_LOW)
		# a beam that protects the side, and a white line at the deck
		for r: Array in [[-51.0, -48.5], [-48.5, -43.0], [-43.0, 14.0], [14.0, 20.0], [20.0, 24.0]]:
			k.beam(Vector3(r[0], 9.3, q * (half(r[0], 9.3) + 0.12)), Vector3(r[1], 9.3, q * (half(r[1], 9.3) + 0.12)), 0.36, WHITE)
			k.beam(Vector3(r[0], 7.62, q * (half(r[0], 7.62) + 0.05)), Vector3(r[1], 7.62, q * (half(r[1], 7.62) + 0.05)), 0.22, STREAK)
		for i in range(BOW_RIB, RIBS.size() - 1):
			k.beam((_point(i, 7) + Vector3(0, 0, 0.05)) * Vector3(1, 1, q), (_point(i + 1, 7) + Vector3(0, 0, 0.05)) * Vector3(1, 1, q), 0.24, STREAK)
		# water runs out here, with rust under it
		for i in 17:
			var x := -46.0 + i * 5.1
			if absf(x + 22.0) < 5.0 or absf(x - 2.0) < 5.0:
				continue
			_stud(k, x, 8.75, q, 0.7, 0.3, 0.14, BLACK)
			var long := 1.2 + fposmod(i * 1.7 + q, 2.3)
			_paint(k, x - 0.26, x + 0.2, 8.6 - minf(long, 1.1), 8.6, q, STREAK, 0.04)
			_paint(k, x - 0.16, x + 0.08, 7.4 - long, 7.4, q, STREAK, 0.045)
		for x: float in [-49.0, -36.8, -15.4, 13.0, 27.0, 37.0]: # and over the water line
			_paint(k, x - 0.7, x + 0.9, 1.75, 2.35, q, STREAK, 0.03)
		# round windows
		for x: float in [-46.6, -43.6, -40.6, -37.6, -34.6, -31.6, 12.4, 15.2, 18.0, 20.8]:
			for y: float in [8.2, 4.4]:
				if y < 5.0 and (x < 12.0 or q < 0 and x < 13.0):
					continue
				var t := Kit.new()
				t.add(Kit.new().cyl(0.48, 0.48, 0.12, 0, 0, 0, LOW, 8), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
				t.add(Kit.new().cyl(0.33, 0.33, 0.14, 0, 0, 0, WARM, 8, 0.5), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
				k.add(t, skin(x, y, q, 0.0))
		# tyres on ropes
		for x: float in [-38.4, -29.0, -14.2, -8.4, 9.4, 15.0, 24.4]:
			var t := Kit.new()
			for i in 8:
				var a := i * TAU / 8
				t.box(0.42, 0.62, 0.5, cos(a) * 0.72, sin(a) * 0.72 - 0.31, 0.25, TYRE, 0, a)
			t.beam(Vector3(0, 0.9, 0.2), Vector3(0, 9.2 - 3.6, -0.3), 0.07, 0x8d8468)
			k.add(t, skin(x, 3.4, q, 0.02))
		# marks for the depth
		for x: float in [-50.0, 44.0]:
			for i in 5:
				_stud(k, x if x < 0 else x + (i - 2) * 0.3, 1.0 + i * 0.7, q, 0.45, 0.16, 0.04, WHITE)
		# doors: a yellow frame, and the thickness of the side
		for x: float in Rules.deck(0).doors:
			var t0 := half(x, DOOR_Y0)
			var t1 := half(x, DOOR_Y1)
			for s: float in [-1.0, 1.0]:
				k.beam(Vector3(x + s * (DOOR + 0.18), DOOR_Y0 - 0.2, q * (t0 + 0.06)), Vector3(x + s * (DOOR + 0.18), DOOR_Y1 + 0.2, q * (t1 + 0.06)), 0.36, YELLOW)
				for i in 5:
					k.beam(Vector3(x + s * (DOOR + 0.18), DOOR_Y0 + 0.35 + i, q * (lerpf(t0, t1, (i + 0.35) / 4.9) + 0.08)), Vector3(x + s * (DOOR + 0.18), DOOR_Y0 + 0.85 + i, q * (lerpf(t0, t1, (i + 0.85) / 4.9) + 0.08)), 0.38, BLACK)
				_quad(k, Vector3(x + s * DOOR, DOOR_Y0, q * 10.45), Vector3(x + s * DOOR, DOOR_Y0, q * t0), Vector3(x + s * DOOR, DOOR_Y1, q * t1), Vector3(x + s * DOOR, DOOR_Y1, q * 10.45), Kit.hex(LOW), Vector3(-s, 0, 0))
				k.box(0.3, 0.22, 0.3, x + s * 2.6, DOOR_Y1 + 0.3, q * (t1 + 0.2), 0xffb040, 0, 0, 0, 0.0)
			k.box(DOOR * 2 + 0.7, 0.3, 0.4, x, DOOR_Y1, q * (t1 + 0.1), YELLOW)
			_quad(k, Vector3(x - DOOR, DOOR_Y0, q * 10.45), Vector3(x + DOOR, DOOR_Y0, q * 10.45), Vector3(x + DOOR, DOOR_Y0, q * t0), Vector3(x - DOOR, DOOR_Y0, q * t0), Kit.hex(DARK), Vector3.UP)
			_quad(k, Vector3(x - DOOR, DOOR_Y1, q * 10.45), Vector3(x + DOOR, DOOR_Y1, q * 10.45), Vector3(x + DOOR, DOOR_Y1, q * t1), Vector3(x - DOOR, DOOR_Y1, q * t1), Kit.hex(DARK), Vector3.DOWN)
		# anchor
		var an := Kit.new()
		an.box(2.0, 2.0, 0.2, 0, -0.4, 0, RUST_LOW, 0, 0, 0.1)
		an.box(0.35, 2.4, 0.35, 0, -1.6, 0.25, BLACK)
		an.box(2.2, 0.4, 0.4, 0, -1.8, 0.28, BLACK)
		for s: float in [-1.0, 1.0]:
			an.box(0.35, 1.0, 0.35, s * 1.0, -1.7, 0.3, BLACK, 0, -s * 0.4)
		k.add(an, skin(42.4, 8.4, q, 0.05))
		_paint(k, 42.0, 42.5, 3.6, 6.4, q, STREAK, 0.04)
		# name and number
		_hull_text(k, NAME, 33.8, 10.7, q, 1.1, WHITE)
		_hull_text(k, "07", 34.6, 5.2, q, 3.1, WHITE)
	var stern := Transform3D(Basis(Vector3(0, 0, 1), Vector3(0.05, 1, 0), Vector3(-1, 0.05, 0)), Vector3(-52.18, 7.6, 0))
	_text(k, NAME, 1.2, WHITE, stern)
	_text(k, HOME, 0.8, WHITE, stern.translated_local(Vector3(0, -1.7, 0)))
	for z: float in [-6.8, 6.8]:
		k.box(0.3, 1.0, 1.0, -52.25, 4.8, z, BLACK)
		k.box(0.12, 2.6, 0.5, -52.36, 2.2, z, STREAK)


# ---------- main deck and bow ----------

static func _container(k: Kit, x: float, y: float, z: float, l: float, c: int) -> void:
	var h := 2.5
	k.box(l, h - 0.1, 2.34, x, y + 0.05, z, c)
	var low := _darker(c, 0.16)
	var n := int(l / 0.75)
	for q: float in [-1.0, 1.0]:
		for i in n:
			k.box(0.32, h - 0.5, 0.08, x - l / 2 + (i + 0.5) * l / n, y + 0.25, z + q * 1.19, low)
		for e: float in [-1.0, 1.0]:
			k.box(0.2, h, 0.2, x + e * (l / 2 - 0.1), y, z + q * 1.15, low)
		k.box(l, 0.18, 0.12, x, y, z + q * 1.19, low)
		k.box(l, 0.18, 0.12, x, y + h - 0.18, z + q * 1.19, low)
		for e: float in [-1.0, 1.0]: # doors at the ends
			k.box(0.06, h - 0.5, 0.95, x + e * (l / 2 + 0.02), y + 0.25, z + q * 0.52, low)
			k.box(0.06, h - 0.3, 0.07, x + e * (l / 2 + 0.07), y + 0.15, z + q * 0.3, RAIL)


static func _main_deck(k: Kit) -> void:
	var y := 9.5
	var rows := []
	for x: float in [-52.0, -50.0, -48.5, -43.0, -20.0]:
		rows.append([x, half(x, y) - 0.02])
	_floor(k, rows, y, FLOOR, Rect2(-51, -11, HOUSE_X + 51, 22))
	_floor(k, [rows[-1], [14.0, half(14, y) - 0.02], [20.0, half(20, y) - 0.02], [24.0, half(24, y) - 0.02]], y, FLOOR, HATCH)
	# plates, the lids of the old holds, and a walk way
	var y1 := y + 0.015
	for i in 9:
		for j in 4:
			var h := (i * 5 + j * 7 + i * j) % 5
			if h < 3:
				k.mark(-30.5 + i * 5.5, -25.1 + i * 5.5, -11.0 + j * 5.5, -5.6 + j * 5.5, y1, [0x66503f, 0x584339, 0x6a4c3e][h])
	for x: float in [-23.0, -6.0, 11.0]:
		for s: float in [-1.0, 1.0]:
			k.mark(x - 6.5, x + 6.5, s * 3.2 - 0.12, s * 3.2 + 0.12, y + 0.03, STREAK)
			k.mark(x + s * 6.5 - 0.12, x + s * 6.5 + 0.12, -3.2, 3.2, y + 0.03, STREAK)
		for i in 4:
			k.mark(x - 5.0 + i * 3.3, x - 4.9 + i * 3.3, -3.0, 3.0, y + 0.03, 0x503a30)
	for s: float in [-1.0, 1.0]:
		for i in 16:
			k.mark(-30.0 + i * 3.1, -28.4 + i * 3.1, s * 2.3 - 0.06, s * 2.3 + 0.06, y + 0.045, YELLOW)
	for i in CONTAINERS.size():
		var c: Array = CONTAINERS[i]
		for n in int(c[3]):
			_container(k, c[0] + n * 0.12, y + n * 2.52, c[1], c[2], c[4] if n == 0 else CONTAINERS[(i + 3) % CONTAINERS.size()][4])
	# in some of them people work: light through a window
	for v: Array in [[-9.6, -7.38], [4.0, 7.38], [-15.0, 7.38]]:
		for e: float in [-1.6, 1.6]:
			k.box(1.3, 0.8, 0.1, v[0] + e, y + 1.1, v[1], DARK)
			k.box(1.1, 0.6, 0.12, v[0] + e, y + 1.2, v[1], WARM, 0, 0, 0, 0.5)
	_things(k, "main", y)
	for q: float in [-1.0, 1.0]:
		_fence(k, [[23.9, q * 11.1], [20, q * 11.4], [14, q * 11.55], [-43, q * 11.55], [-48.4, q * 11.0], [-51.7, q * 9.7]], y)
		for x: float in [-46.0, -27.6, -5.8, 7.4]: # rings that save people
			_ring(k, Transform3D(Basis(), Vector3(x, y + 0.62, q * 11.62)))
	_fence(k, [[-51.7, -9.7], [-51.7, 9.7]], y)
	# the step up to the bow
	var w := half(24, 9.5)
	_wall(k, true, 24.0, -1.0, -w, w, y, 12.1, RUST_LOW, [[-3.0, 3.0, y, 12.1]])
	_wall(k, true, 24.52, -1.0, -3.0, 3.0, y, 12.1, LOW)
	for q: float in [-1.0, 1.0]:
		for z: float in [4.6, 7.2, 9.8]:
			k.box(0.16, 2.6, 0.2, 23.95, y, q * z, STREAK)
		k.box(0.12, 1.0, 1.4, 23.92, y + 0.8, q * 5.9, [0x7a2c24, 0x3f6f78][int(q > 0)], 0, 0, 0.04)
		k.box(0.14, 0.24, 1.6, 23.9, 11.7, q * 5.9, WARM, 0, 0, 0, 0.0)


static func _bow(k: Kit) -> void:
	var y := 12.1
	var rows := []
	for i in range(BOW_RIB, RIBS.size()):
		var p := _point(i, 8)
		rows.append([p.x, p.z - 0.02])
	rows[0] = [24.0, half(24, y) - 0.02]
	_floor(k, rows, y, DECK, Rect2(24, -3, 0.5, 6))
	for i in 5:
		for j in 4:
			var x := 24.8 + i * 4.0
			var z := -9.6 + j * 4.8
			if (i * 3 + j * 5) % 4 < 2 and half(x + 4.0, y) > absf(z + 2.4) + 2.5:
				k.mark(x + 0.06, x + 3.94, z + 0.06, z + 4.74, y + 0.015, DECK2 if j % 2 else DECK3)
	for i in 28: # stay away from the gun
		var a := i * TAU / 28
		k.box(0.55, 0.05, 0.55, GUN.x + cos(a) * 4.7, y, sin(a) * 4.7, YELLOW if i % 2 else BLACK, -a)
	k.cyl(3.9, 4.1, 0.45, GUN.x, y, 0, DARK, 16)
	k.cyl(3.0, 3.3, 0.5, GUN.x, y + 0.42, 0, LOW, 16)
	for q: float in [-1.0, 1.0]:
		var l := []
		for i in range(BOW_RIB, WALL_RIB + 1):
			l.append([rows[i - BOW_RIB][0], q * (rows[i - BOW_RIB][1] - 0.22)])
		_fence(k, l, y)
		# ribs that hold the solid rail
		for i in range(WALL_RIB, RIBS.size() - 1):
			for f: float in [0.0, 0.5]:
				var a := _point(i, 8).lerp(_point(i + 1, 8), f)
				var b := _point(i, 9).lerp(_point(i + 1, 9), f)
				k.beam(Vector3(a.x - 0.35, y, q * maxf(a.z - 0.45, 0.0)), Vector3(b.x - 0.1, 13.0, q * maxf(b.z - 0.1, 0.0)), 0.12, CREAM)
	_small_gun(k, SMALL_GUNS[2])
	_things(k, "bow", y)
	for q: float in [-1.0, 1.0]: # chains of the anchors
		for i in 9:
			k.box(0.36, 0.14, 0.2, 43.2 - i * 0.12 + 0.6, y + 0.02, q * (1.3 + i * 0.36), BLACK, i * 0.7)
	k.beam(Vector3(49.0, y, 0), Vector3(49.4, 17.0, 0), 0.16, WHITE)
	k.box(0.3, 0.3, 0.3, 49.4, 17.0, 0, 0xfff2d6, 0, 0, 0, 0.0)
	for i in 2: # the gun has its ammunition here
		k.box(1.7, 0.9, 0.9, 27.6 + i * 2.0, y, 5.2, 0x5f6a4a, 0, 0, 0.06)
		k.box(1.72, 0.12, 0.92, 27.6 + i * 2.0, y + 0.55, 5.2, YELLOW)


# ---------- flight deck ----------

static func _flight_deck(k: Kit) -> void:
	var d := Rules.deck(0)
	var y: float = d.y
	var lane: float = d.lane
	var low := 14.72
	_floor(k, [[HOUSE_X, 15.0], [22.0, 15.0], [31.0, 11.0]], y, DECK, HATCH, low, 0x7c868c)
	# plates, seams, paint
	var y1 := y + 0.015
	for i in 12:
		for j in 6:
			var h := (i * 7 + j * 13 + i * j * 3) % 7
			var x := -30.7 + i * 5.1
			var z := -14.9 + j * 5.0
			if h > 3 or x > 15 and (absf(z + 2.5) > 9 or x < 25.0 and absf(z + 2.5) < 5.5):
				continue
			k.mark(x + 0.05, x + 5.05, z + 0.05, z + 4.75, y1, [DECK2, DECK3, 0x50595f, 0x484f52][h])
	k.mark(-30.2, 30.6, lane - 4.6, lane - 1.05, y1 + 0.01, DECK3)
	k.mark(-30.2, 30.6, lane - 1.0, lane + 4.6, y1 + 0.01, DECK3)
	for i in 7: # marks of wheels
		k.mark(-26 + i * 4.1, -9 + i * 4.3, lane - 1.3 + (i % 4) * 0.8, lane - 1.15 + (i % 4) * 0.8, y + 0.03, 0x30363a)
	var y3 := y + 0.05
	for i in 8:
		k.mark(-23.0 + i * 6.6, -19.4 + i * 6.6, lane - 0.25, lane + 0.25, y3, ORANGE)
	for z: float in [lane - 4.6, lane + 4.6]:
		k.mark(-30.2, 30.6, z - 0.16, z + 0.16, y3, WHITE)
	for i in 5: # start of the run
		k.mark(-29.8, -27.2, lane - 3.9 + i * 1.65, lane - 3.0 + i * 1.65, y3, WHITE)
	_ring_mark(k, d.touch, lane, 4.0, y3, WHITE, 28)
	k.digits("07", 27.6, y3, lane + 0.1, 4.2, WHITE)
	for i in 12: # the end of the deck
		k.mark(30.62, 30.98, -10.8 + i * 1.8, -9.9 + i * 1.8, y3, YELLOW)
	for q: float in [-1.0, 1.0]: # not nearer to the edge
		for i in 21:
			k.mark(-30.4 + i * 2.5, -28.9 + i * 2.5, q * 14.35 - 0.07, q * 14.35 + 0.07, y3, YELLOW)
	# lift
	var c: Vector2 = d.lift
	k.mark(c.x - 5, c.x + 5, c.y - 4.4, c.y + 4.4, y + 0.03, 0x383e43)
	for q: float in [-1.0, 1.0]:
		for i in 10:
			k.mark(c.x - 5 + i, c.x - 4.45 + i, c.y + q * 4.4 - 0.2, c.y + q * 4.4 + 0.2, y3, YELLOW)
			k.mark(c.x + q * 5 - 0.2, c.x + q * 5 + 0.2, c.y - 4.4 + i * 0.88, c.y - 3.92 + i * 0.88, y3, YELLOW)
	k.mark(c.x - 3.4, c.x + 3.4, c.y - 0.1, c.y + 0.1, y3, 0x5a6268)
	k.mark(c.x - 0.1, c.x + 0.1, c.y - 3.0, c.y + 3.0, y3, 0x5a6268)
	# places for aircraft: a line for the nose wheel, corners, rings in the deck
	for s: Vector2 in d.spots:
		k.mark(s.x - 3.4, s.x + 3.4, s.y - 0.08, s.y + 0.08, y3, YELLOW)
		k.mark(s.x + 2.3, s.x + 2.5, s.y - 1.0, s.y + 1.0, y3, YELLOW)
		k.mark(s.x - 0.08, s.x + 0.08, s.y + 1.4, lane - 4.8, y3, YELLOW) # the way to the runway
		for a: float in [-1.0, 1.0]:
			for b: float in [-1.0, 1.0]:
				k.mark(s.x + a * 3.9 - 0.5, s.x + a * 3.9 + 0.5, s.y + b * 3.6 - 0.08, s.y + b * 3.6 + 0.08, y3, WHITE)
				k.mark(s.x + a * 4.3 - 0.08, s.x + a * 4.3 + 0.08, s.y + b * 3.1 - 0.5, s.y + b * 3.1 + 0.5, y3, WHITE)
				k.box(0.3, 0.05, 0.3, s.x + a * 2.6, y, s.y + b * 1.9, BLACK)
	# the front stairs: a rim, and rails on three sides
	for q: float in [-1.0, 1.0]:
		k.box(4.4, 0.1, 0.2, HATCH.get_center().x, y, q * 3.1, YELLOW)
		k.box(0.2, 0.1, 6.4, HATCH.get_center().x + q * 2.1, y, 0, YELLOW)
	_fence(k, [[20.35, 2.0], [20.35, -3.15], [24.65, -3.15], [24.65, 2.0]], y, YELLOW)
	# edge: rails, nets and lamps
	for q: float in [-1.0, 1.0]:
		_fence(k, [[HOUSE_X + 0.1, q * 14.8], [22.0, q * 14.8], [30.8, q * 10.9]], y)
		for i in 26:
			var x := -30.0 + i * 2.4
			var z := 15.0 if x < 22 else 15.0 - (x - 22) * 0.444
			k.beam(Vector3(x, y - 0.3, q * z), Vector3(x, y - 0.75, q * (z + 1.2)), 0.1, LOW)
		k.beam(Vector3(-30.0, y - 0.75, q * 16.2), Vector3(22.0, y - 0.75, q * 16.2), 0.1, RAIL)
		k.beam(Vector3(22.0, y - 0.75, q * 16.2), Vector3(30.4, y - 0.75, q * 12.5), 0.1, RAIL)
		k.beam(Vector3(-30.0, y - 0.55, q * 15.6), Vector3(22.0, y - 0.55, q * 15.6), 0.06, RAIL)
		k.beam(Vector3(HOUSE_X, y - 0.2, q * 15.03), Vector3(22.0, y - 0.2, q * 15.03), 0.16, ORANGE)
		k.beam(Vector3(22.0, y - 0.2, q * 15.03), Vector3(31.0, y - 0.2, q * 11.03), 0.16, ORANGE)
	_fence(k, [[30.8, -10.9], [30.8, lane - 5.2]], y)
	_fence(k, [[30.8, lane + 5.2], [30.8, 10.9]], y)
	for i in 8: # a net in front of the runway
		k.beam(Vector3(31.0, y - 0.3, lane - 4.9 + i * 1.4), Vector3(32.6, y - 0.7, lane - 4.9 + i * 1.4), 0.09, LOW)
	for x: float in [31.8, 32.6]:
		k.beam(Vector3(x, y - 0.5 - (x - 31.8) * 0.25, lane - 4.9), Vector3(x, y - 0.5 - (x - 31.8) * 0.25, lane + 4.9), 0.07, RAIL)
	# below: steel beams, posts, pipes, lamps
	for i in 9:
		var x := -28.0 + i * 6.4
		if absf(x - 22.5) > 2.4:
			k.box(0.35, 0.62, 27.4 if x < 20 else 23.0, x, low - 0.62, 0, LOW)
			for z: float in [-9.0, 0.0, 9.0]:
				k.box(0.5, 0.12, 1.8, x, low - 0.76, z, WARM, 0, 0, 0, 0.0)
	for z: float in [-12.6, -6.0, 6.0, 12.6]:
		k.box(50.0, 0.4, 0.25, -5.5, low - 0.4, z, LOW)
	for v: Array in [[-3.9, RUST], [-3.5, RAIL], [4.0, YELLOW]]:
		k.beam(Vector3(-30.6, low - 0.75, v[0]), Vector3(20.0, low - 0.75, v[0]), 0.16, v[1])
	for x: float in POSTS:
		for q: float in [-1.0, 1.0]:
			if x < 24.0:
				k.beam(Vector3(x, 9.5, q * 10.9), Vector3(x, low, q * 12.9), 0.55, LOW)
				k.box(1.0, 0.16, 1.0, x, 9.5, q * 10.9, DARK)
				if x < 10.0: # a cross of thin steel
					k.beam(Vector3(x, 9.7, q * 11.1), Vector3(x + 13.0, low - 0.3, q * 12.9), 0.14, RAIL)
					k.beam(Vector3(x + 13.0, 9.7, q * 11.1), Vector3(x, low - 0.3, q * 12.9), 0.14, RAIL)
			else:
				k.beam(Vector3(x, 12.1, q * 9.6), Vector3(x, low, q * 11.0), 0.5, LOW)
				k.beam(Vector3(30.4, 12.1, q * 9.4), Vector3(30.4, low, q * 9.8), 0.4, LOW)
	_things(k, "flight", y)


static func _ring_mark(k: Kit, x: float, z: float, r: float, y: float, c: int, n: int) -> void:
	for i in n:
		var a := i * TAU / n
		k.mark(x + cos(a) * r - 0.16, x + cos(a) * r + 0.16, z + sin(a) * r - r * 0.075, z + sin(a) * r + r * 0.075, y, c, -a)


static func _ring(k: Kit, m: Transform3D) -> void: # orange and white, in the plane of m
	var t := Kit.new()
	for i in 8:
		var a := i * TAU / 8
		t.box(0.14, 0.3, 0.12, cos(a) * 0.3, sin(a) * 0.3 - 0.15, 0, WHITE if i % 4 == 0 else 0xe0562a, 0, a)
	k.add(t, m)


## Boxes, machines and tools, from THINGS.
static func _things(k: Kit, floor_id: String, y: float) -> void:
	for v: Array in THINGS[floor_id]:
		var t := Kit.new()
		t.seed_n = int(absf(v[1] * 31 + v[2] * 7)) + 1
		match v[0]:
			"crates": _thing_crates(t)
			"drums": _thing_drums(t)
			"bench": _thing_bench(t)
			"reel": _thing_reel(t)
			"tyres": _thing_tyres(t)
			"forklift": _thing_forklift(t)
			"bombs": _thing_bombs(t)
			"winch": _thing_winch(t)
			"bollard": _thing_bollard(t)
			"tractor": _thing_tractor(t)
			"bottles": _thing_bottles(t)
			"locker": _thing_locker(t)
			"launcher": _thing_launcher(t)
		k.add(t, Kit.at(v[1], y, v[2], v[5]))


static func _thing_crates(t: Kit) -> void:
	for p: Array in [[-0.6, 0.0, -0.55, 1.1], [0.6, 0.0, -0.5, 1.0], [-0.5, 0.0, 0.6, 1.0], [0.65, 0.0, 0.6, 0.9], [-0.45, 1.05, 0.0, 0.85]]:
		var c: int = [0x8a6a45, 0x6f7a5a, 0x7a5a3c][int(absf(p[0] * 10 + p[2] * 7)) % 3]
		t.box(p[3], p[3] * 0.9, p[3], p[0], p[1], p[2], c, 0.05 * p[2])
		for e: float in [-0.4, 0.4]:
			t.box(p[3] + 0.04, 0.1, p[3] + 0.04, p[0], p[1] + p[3] * (0.45 + e * 0.9), p[2], _darker(c, 0.2), 0.05 * p[2])


static func _thing_drums(t: Kit) -> void:
	for i in 6:
		var x := -0.75 + (i % 3) * 0.75
		var z := -0.36 + (i / 3) * 0.72
		var c: int = [0x3f6f78, RUST, 0x3f6f78, YELLOW, 0x3f6f78, RUST][i]
		t.cyl(0.32, 0.32, 1.0, x, 0, z, c, 8)
		t.cyl(0.345, 0.345, 0.06, x, 0.34, z, _darker(c, 0.25), 8)
		t.cyl(0.345, 0.345, 0.06, x, 0.66, z, _darker(c, 0.25), 8)


static func _thing_bench(t: Kit) -> void:
	t.box(3.9, 0.12, 1.2, 0, 0.9, 0, 0x7a5a3c)
	for x: float in [-1.8, 1.8]:
		t.box(0.12, 0.9, 1.1, x, 0, 0, DARK)
	t.box(1.4, 0.7, 0.9, 1.0, 0.1, 0, 0x7a2c24, 0, 0, 0.05)
	t.tube(0.34, 1.7, -0.7, 1.36, 0, RAIL, 8) # an engine of a plane
	t.tube(0.4, 0.2, -1.2, 1.36, 0, ORANGE, 8)
	t.tube(0.22, 0.5, 0.35, 1.36, 0, BLACK, 8)
	t.box(0.5, 0.35, 0.35, 1.4, 1.02, 0.1, YELLOW, 0.3)


static func _thing_reel(t: Kit) -> void:
	for q: float in [-1.0, 1.0]:
		t.add(Kit.new().cyl(0.8, 0.8, 0.12, 0, 0, 0, 0x7a5a3c, 10), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.82, q * 0.55 - 0.06)))
	t.add(Kit.new().cyl(0.55, 0.55, 1.0, 0, -0.5, 0, BLACK, 10), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.82, 0)))


static func _thing_tyres(t: Kit) -> void:
	for i in 4:
		t.cyl(0.6, 0.6, 0.3, -0.35 + 0.04 * i, i * 0.33, -0.3, TYRE, 10)
		t.cyl(0.3, 0.3, 0.02, -0.35 + 0.04 * i, i * 0.33 + 0.3, -0.3, LOW, 8)
	for i in 2:
		t.cyl(0.6, 0.6, 0.3, 0.45, i * 0.33, 0.5, TYRE, 10)


static func _thing_forklift(t: Kit) -> void:
	t.box(2.0, 0.8, 1.3, -0.4, 0.35, 0, YELLOW, 0, 0, 0.12)
	t.box(0.7, 0.7, 1.2, -1.1, 1.1, 0, DARK, 0, 0, 0.1)
	for x: float in [-1.0, 0.3]:
		t.box(0.62, 0.62, 1.5, x, 0, 0, BLACK, 0, 0, 0.12)
	for z: float in [-0.5, 0.5]:
		t.beam(Vector3(0.75, 0.2, z), Vector3(0.75, 2.6, z), 0.12, DARK)
		t.beam(Vector3(-0.9, 1.7, z), Vector3(0.1, 2.3, z), 0.09, DARK)
		t.box(1.0, 0.08, 0.14, 1.3, 0.12, z * 0.7, RAIL)
	t.box(1.3, 0.1, 1.1, -0.35, 2.25, 0, YELLOW)


static func _thing_bombs(t: Kit) -> void:
	t.box(3.3, 0.16, 1.3, 0, 0.45, 0, YELLOW)
	for x: float in [-1.1, 1.1]:
		t.box(0.5, 0.5, 1.45, x, 0, 0, BLACK, 0, 0, 0.1)
	for i in 3:
		var z := -0.42 + i * 0.42
		t.tube(0.18, 2.0, 0, 0.8, z, 0x5f6a4a, 7)
		t.tube(0.04, 0.35, 1.17, 0.8, z, ORANGE, 7, 0, 0, 0.18)
		t.box(0.3, 0.42, 0.42, -1.0, 0.59, z, ORANGE)


static func _thing_winch(t: Kit) -> void:
	t.box(1.6, 0.25, 2.1, 0, 0, 0, DARK)
	for q: float in [-0.75, 0.75]:
		t.box(1.1, 1.1, 0.2, 0, 0.2, q, 0x3f6f78, 0, 0, 0.12)
	t.add(Kit.new().cyl(0.42, 0.42, 1.4, 0, -0.7, 0, 0x8d8468, 9), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.85, 0)))
	t.box(0.7, 0.7, 0.5, 0, 0.25, 1.05, YELLOW, 0, 0, 0.08)


static func _thing_bollard(t: Kit) -> void:
	t.box(1.4, 0.12, 0.6, 0, 0, 0, DARK)
	for x: float in [-0.4, 0.4]:
		t.cyl(0.2, 0.2, 0.7, x, 0.1, 0, BLACK, 8)
		t.cyl(0.28, 0.28, 0.1, x, 0.75, 0, BLACK, 8)
	t.cyl(0.32, 0.32, 0.22, 0.4, 0.2, 0, 0x8d8468, 8)


static func _thing_tractor(t: Kit) -> void:
	t.box(2.6, 0.6, 1.4, 0, 0.35, 0, YELLOW, 0, 0, 0.12)
	t.box(0.9, 0.55, 1.2, -0.6, 0.95, 0, DARK, 0, 0, 0.1)
	t.box(0.1, 0.4, 0.4, 0.3, 0.95, 0, BLACK, 0, 0.4)
	for a: float in [-0.85, 0.85]:
		t.box(0.62, 0.62, 1.6, a, 0, 0, BLACK, 0, 0, 0.1)
	for z: float in [-0.45, 0.45]:
		t.box(0.06, 0.18, 0.24, 1.32, 0.6, z, 0xfff2cc, 0, 0, 0, 0.5)
	t.box(0.2, 0.2, 0.2, -0.6, 1.5, 0.4, 0xffa030, 0, 0, 0, 0.0)


static func _thing_bottles(t: Kit) -> void:
	t.box(2.6, 0.12, 0.8, 0, 0, 0, DARK)
	for i in 7:
		t.cyl(0.14, 0.14, 1.3, -1.05 + i * 0.35, 0.1, 0, [0x3f6f78, 0x7a2c24, WHITE][i % 3], 7)
	t.beam(Vector3(-1.3, 1.0, 0.2), Vector3(1.3, 1.0, 0.2), 0.08, RAIL)


static func _thing_locker(t: Kit) -> void:
	t.box(1.5, 2.0, 2.9, 0, 0, 0, 0x7a2c24, 0, 0, 0.06)
	for z: float in [-0.95, 0.0, 0.95]:
		t.box(0.06, 1.6, 0.8, 0.76, 0.2, z, 0x8c3a30)
		t.box(0.08, 0.3, 0.06, 0.78, 0.95, z + 0.25, RAIL)


## Eight tubes for missiles in an old container.
static func _thing_launcher(t: Kit) -> void:
	t.box(6.8, 1.35, 2.7, 0, 0, 0, 0x5f6a4a, 0, 0, 0.12)
	for i in 9:
		for q: float in [-1.0, 1.0]:
			t.box(0.2, 1.0, 0.08, -3.1 + i * 0.77, 0.15, q * 1.36, 0x515b3e)
	for i in 4:
		for j in 2:
			t.box(1.35, 0.12, 1.05, -2.4 + i * 1.6, 1.35, -0.62 + j * 1.24, ORANGE if (i + j) % 2 == 0 else LIGHT, 0, 0, 0.04)
	t.box(0.3, 0.7, 0.7, 3.4, 0.4, 0.4, YELLOW)


# ---------- cranes, roof, funnel ----------

## Over the edge of the deck. to: 1 = the arm lies to the bow, -1 = to the stern
static func _crane(k: Kit, x: float, z: float, to: float) -> void:
	var q := signf(z)
	var t := Kit.new()
	var side := half(x, 9.0)
	# the foot stands on the side of the ship
	t.wedge([-1.2, 1.2, q * side - 0.3 - z, q * side + 0.3 - z], 7.7, [-1.6, 1.6, -1.6, 1.6], 10.4, RUST_LOW)
	t.box(3.2, 5.4, 3.2, 0, 10.4, 0, GREY)
	for y: float in [11.6, 13.6]:
		t.box(3.4, 0.25, 3.4, 0, y, 0, LOW)
	t.box(3.8, 0.3, 3.8, 0, 15.6, 0, LOW)
	t.cyl(1.25, 1.55, 6.0, 0, 15.9, 0, YELLOW, 10)
	for i in 3: # stripes of a warning
		t.cyl(1.52 - i * 0.05, 1.56 - i * 0.05, 0.4, 0, 16.4 + i * 0.9, 0, BLACK, 10)
	for i in 13: # ladder
		t.box(0.08, 0.06, 0.6, -to * 1.62, 10.8 + i * 0.8, 0, RAIL)
	for e: float in [-0.3, 0.3]:
		t.beam(Vector3(-to * 1.7, 10.5, e), Vector3(-to * 1.66, 21.4, e), 0.07, RAIL)
	t.cyl(1.7, 1.7, 0.4, 0, 21.7, 0, DARK, 12)
	t.box(3.6, 2.6, 2.6, -to * 0.5, 22.1, 0, YELLOW, 0, 0, 0.2)
	t.box(1.3, 1.9, 1.3, to * 1.4, 22.2, -q * 1.5, YELLOW, 0, 0, 0.1)
	t.box(1.34, 0.9, 1.34, to * 1.42, 22.9, -q * 1.5, GLASS)
	t.box(1.2, 1.6, 2.8, -to * 2.4, 22.3, 0, DARK, 0, 0, 0.12)
	# the arm: three long beams with zigzag steel
	var a := Vector3(to * 1.2, 23.4, 0)
	var b := Vector3(to * 19.0, 29.0, q * 1.1)
	var up := (b - a).normalized().cross(Vector3(0, 0, 1)) * to
	var chords := [[a + Vector3(0, 0, 0.7), b + Vector3(0, 0, 0.22)], [a - Vector3(0, 0, 0.7), b - Vector3(0, 0, 0.22)], [a + up * 1.2, b + up * 0.3]]
	for c: Array in chords:
		t.beam(c[0], c[1], 0.24, YELLOW)
	for i in 9:
		var f := i / 9.0
		var g := (i + 0.5) / 9.0
		for c: int in [0, 1]:
			t.beam((chords[c][0] as Vector3).lerp(chords[c][1], f), (chords[2][0] as Vector3).lerp(chords[2][1], g), 0.11, YELLOW)
			t.beam((chords[2][0] as Vector3).lerp(chords[2][1], g), (chords[c][0] as Vector3).lerp(chords[c][1], f + 1.0 / 9.0), 0.11, YELLOW)
	t.box(1.0, 0.7, 0.8, b.x, b.y - 0.3, b.z, DARK)
	var top := Vector3(-to * 0.8, 27.6, 0)
	for e: float in [-0.8, 0.8]:
		t.beam(Vector3(-to * 1.4, 24.6, e), top, 0.26, YELLOW)
	t.beam(top, b + up * 0.3, 0.08, BLACK)
	t.beam(top, a.lerp(b, 0.55) + up * 0.7, 0.08, BLACK)
	t.beam(b, b - Vector3(0, 4.2, 0), 0.08, BLACK)
	t.box(0.5, 0.7, 0.5, b.x, b.y - 4.9, b.z, ORANGE, 0, 0, 0.08)
	t.box(0.12, 0.5, 0.3, b.x, b.y - 5.4, b.z, BLACK)
	t.box(0.3, 0.3, 0.3, b.x, b.y + 0.5, b.z, 0xff5040, 0, 0, 0, 0.0)
	k.add(t, Transform3D(Basis(), Vector3(x, 0, z)))


static func _small_gun(k: Kit, p: Vector3) -> void:
	k.cyl(1.4, 1.7, 0.9, p.x, p.y, p.z, DARK, 10)
	k.box(1.6, 1.3, 2.0, p.x, p.y + 0.9, p.z, LIGHT, 0, 0, 0.15)
	k.cyl(0.85, 0.95, 1.2, p.x - 0.1, p.y + 2.1, p.z, WHITE, 10)
	k.ball(0.87, p.x - 0.1, p.y + 3.3, p.z, WHITE, 10)
	k.box(0.5, 0.2, 1.0, p.x - 0.1, p.y + 2.6, p.z, ORANGE)
	k.tube(0.3, 0.9, p.x + 1.1, p.y + 1.6, p.z, DARK, 8)
	k.tube(0.16, 1.9, p.x + 2.2, p.y + 1.6, p.z, BLACK, 6)


## The roof over the bridge, with masts and radars. It stays when the bridge is open.
static func _roof(k: Kit) -> void:
	k.loft([Kit.rect(-45.2, -27.3, -7.1, 7.1, ROOF), Kit.rect(-45.2, -27.1, -7.2, 7.2, ROOF + 0.3), Kit.rect(-45.0, -27.7, -6.8, 6.8, ROOF + 0.58)], [Kit.hex(WHITE)], Kit.hex(CREAM))
	var y := ROOF + 0.58
	_fence(k, [[-28.1, -6.5], [-28.1, 6.5], [-44.7, 6.5]], y, WHITE)
	_fence(k, [[-28.1, -6.5], [-44.7, -6.5]], y, WHITE)
	for p: Vector3 in SMALL_GUNS.slice(0, 2):
		_small_gun(k, p)
	# foot of the turning radar
	k.wedge([-35.6, -32.4, -0.2, 3.0], y, [-35.0, -33.0, 0.4, 2.4], y + 1.0, WHITE)
	k.cyl(0.35, 0.45, 0.6, -34.0, y + 1.0, 1.4, DARK, 8)
	# mast: three legs, arms, lamps. It stands left of the way of the planes that land
	var top := Vector3(-38.4, 35.4, -4.4)
	for p: Vector2 in [Vector2(-39.7, -5.6), Vector2(-39.7, -3.2), Vector2(-36.6, -4.4)]:
		k.beam(Vector3(p.x, y, p.y), top + Vector3((p.x + 38.4) * 0.1, 0, (p.y + 4.4) * 0.1), 0.24, YELLOW)
	for i in 4:
		var f := 0.2 + i * 0.2
		var h := lerpf(y, top.y, f)
		for v: Array in [[Vector2(-39.7, -5.6), Vector2(-39.7, -3.2)], [Vector2(-39.7, -3.2), Vector2(-36.6, -4.4)], [Vector2(-36.6, -4.4), Vector2(-39.7, -5.6)]]:
			var m := Vector2(-38.4, -4.4)
			var a: Vector2 = (v[0] as Vector2).lerp(m, f * 0.9)
			var b: Vector2 = (v[1] as Vector2).lerp(m, f * 0.9)
			k.beam(Vector3(a.x, h, a.y), Vector3(b.x, h, b.y), 0.12, YELLOW)
	for v: Array in [[29.4, 4.6], [32.6, 3.8], [34.4, 2.6]]:
		k.box(0.22, 0.2, v[1], -38.5, v[0], -4.4, DARK)
		for q: float in [-1.0, 1.0]:
			k.beam(Vector3(-38.5, v[0], -4.4 + q * (v[1] / 2 - 0.2)), Vector3(-38.5, v[0] + 1.3, -4.4 + q * (v[1] / 2 - 0.2)), 0.1, RAIL)
	k.box(1.6, 0.16, 1.6, -38.4, 31.0, -4.4, DARK)
	k.beam(top, top + Vector3(0, 2.0, 0), 0.12, DARK)
	k.box(0.32, 0.32, 0.32, top.x, top.y + 2.0, top.z, 0xff5040, 0, 0, 0, 0.0)
	# white balls, lamps, aerials, horn
	for p: Vector3 in [Vector3(-31.2, y, -4.6), Vector3(-43.2, y, 0.6)]:
		k.cyl(0.8, 0.95, 0.7, p.x, p.y, p.z, LIGHT, 8)
		k.ball(1.05, p.x, p.y + 1.5, p.z, WHITE, 10)
	for q: float in [-1.0, 1.0]:
		k.cyl(0.14, 0.2, 0.8, -29.2, y, q * 5.4, DARK, 6)
		k.tube(0.42, 0.7, -29.2, y + 1.1, q * 5.4, DARK, 8)
		k.tube(0.36, 0.06, -28.82, y + 1.1, q * 5.4, 0xfff6dc, 8)
	k.beam(Vector3(-44.4, y, 6.2), Vector3(-44.9, y + 5.5, 6.2), 0.09, BLACK)
	k.beam(Vector3(-30.0, y, 3.6), Vector3(-29.8, y + 4.6, 3.8), 0.08, BLACK)
	k.box(1.7, 0.9, 1.3, -39.4, y, 1.8, LIGHT, 0, 0, 0.08)
	k.cyl(0.42, 0.42, 0.06, -39.4, y + 0.9, 1.8, DARK, 8)
	k.tube(0.1, 1.0, -36.0, y + 0.5, -1.6, 0xb08a3a, 7, 0, 0, 0.3)
	# the roof of the house: a walk way around the bridge
	_floor(k, [[-50.9, 11.4], [-28.3, 11.4]], 21.34, FLOOR, Rect2(-50.5, -4, 6, 8), 21.13, CREAM)
	_band(k, [-50.9, -28.3, -11.4, 11.4], 21.1, 0.3, 0.12, RUST)
	for q: float in [-1.0, 1.0]:
		for x: float in [-29.0, -30.4]: # it stands out over the deck
			k.beam(Vector3(HOUSE_X, 19.2, q * 9.8), Vector3(-28.5, 21.1, q * 9.8), 0.24, WHITE)
		k.box(15.2, 1.05, 0.12, -36.0, 21.34, q * 11.25, WHITE) # the solid rail of the two wings
		k.box(0.12, 1.05, 4.0, -28.4, 21.34, q * 9.25, WHITE)
		k.box(15.4, 0.12, 0.24, -36.0, 22.38, q * 11.25, RUST)
		_fence(k, [[-43.6, q * 11.2], [-50.7, q * 11.2]], 21.34, WHITE)
		_ring(k, Transform3D(Basis(), Vector3(-37.6, 21.85, q * 11.38)))
		_ring(k, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-28.28, 21.85, q * 9.2)))
		_text(k, NAME, 0.62, RUST, Transform3D(Basis(Vector3.UP, 0.0 if q > 0 else PI), Vector3(-32.6, 21.86, q * 11.33)))
		k.cyl(0.07, 0.1, 1.1, -30.0, 21.34, q * 10.4, DARK, 6)
		k.tube(0.3, 0.5, -30.0, 22.6, q * 10.4, LIGHT, 8)
		for x: float in [-47.4, -44.2]: # air for the engines
			k.cyl(0.4, 0.4, 1.3, x, 21.34, q * 8.6, WHITE, 8)
			k.tube(0.62, 0.7, x + 0.25, 22.9, q * 8.6, WHITE, 8, 0, 0, 0.5)
			k.tube(0.52, 0.08, x + 0.6, 22.9, q * 8.6, RUST, 8)
	_fence(k, [[-50.7, -11.2], [-50.7, 11.2]], 21.34, WHITE)
	_boats(k)


static func _boats(k: Kit) -> void:
	for q: float in [-1.0, 1.0]:
		var x := -41.4
		var z := q * 12.9
		var y := 13.6
		k.wedge([x - 2.6, x + 2.6, z - 0.75, z + 0.75], y, [x - 3.4, x + 3.4, z - 1.15, z + 1.15], y + 1.1, 0xe0702c)
		k.loft([Kit.rect(x - 3.4, x + 3.4, z - 1.15, z + 1.15, y + 1.1), Kit.rect(x - 2.9, x + 2.9, z - 1.0, z + 1.0, y + 1.8), Kit.rect(x - 2.3, x + 2.3, z - 0.5, z + 0.5, y + 2.2)], [Kit.hex(0xe88038)], Kit.hex(0xe88038))
		k.box(6.9, 0.16, 2.4, x, y + 1.02, z, WHITE)
		for i in 4:
			k.box(0.7, 0.34, 0.06, x - 1.9 + i * 1.25, y + 1.3, z + q * 1.12, GLASS, 0, 0, 0, 0.5)
		for e: float in [-1.0, 1.0]:
			k.beam(Vector3(x + e * 2.4, 15.4, q * 11.05), Vector3(x + e * 2.4, 17.6, q * 11.9), 0.24, YELLOW)
			k.beam(Vector3(x + e * 2.4, 17.6, q * 11.9), Vector3(x + e * 2.4, 17.7, z), 0.22, YELLOW)
			k.beam(Vector3(x + e * 2.4, 17.6, z), Vector3(x + e * 2.4, y + 1.9, z), 0.07, BLACK)
		for i in 3: # rafts in white barrels
			k.tube(0.36, 1.2, -48.6 + i * 1.5 if i < 2 else -34.6, 12.2, q * 11.5, WHITE, 8)


static func _funnel(k: Kit) -> void:
	# the top of the main stairs, and the funnel on it
	var r := [-50.75, -44.62, -4.2, 4.2]
	for q: int in [0, 1]:
		var s := -1.0 if q == 0 else 1.0
		if q == 0:
			_wall(k, true, r[0], s, r[2], r[3], 21.34, 24.3, CREAM)
		_wall(k, false, r[2 + q], s, r[0], r[1], 21.34, 24.3, CREAM)
		k.box(1.5, 0.6, 0.1, -47.0, 22.6, r[2 + q] + s * 0.05, WARM, 0, 0, 0, 0.5)
	k.box(6.7, 0.3, 9.0, -47.9, 24.3, 0, WHITE)
	k.loft([Kit.rect(-50.3, -45.8, -2.3, 2.3, 24.6), Kit.rect(-51.0, -47.0, -2.0, 2.0, 30.2), Kit.rect(-51.2, -47.3, -1.95, 1.95, 31.6)], [Kit.hex(RUST), Kit.hex(BLACK)], Kit.hex(BLACK))
	k.loft([Kit.rect(-50.75, -46.3, -2.24, 2.24, 26.6), Kit.rect(-50.95, -46.7, -2.14, 2.14, 28.4)], [Kit.hex(ORANGE)], Kit.hex(ORANGE))
	for q: float in [-1.0, 1.0]:
		_text(k, "07", 1.35, WHITE, Transform3D(Basis(Vector3.UP, 0.0 if q > 0 else PI) * Basis(Vector3.RIGHT, -0.05), Vector3(-48.7, 27.5, q * 2.27)))
		k.beam(Vector3(-45.9, 24.6, q * 1.4), Vector3(-46.9, 30.0, q * 1.2), 0.18, RAIL)
	for i in 3:
		k.tube(0.4, 1.2, -50.3 + i * 1.1, 31.9, 0, DARK, 7, PI / 2 + 0.15)
	k.box(0.06, 1.8, 0.5, -50.84, 25.0, 0.9, STREAK, 0, 0.12)


## The walls of the lower floors, with doors and windows.
static func _house() -> Kit:
	var k := Kit.new()
	var low := [-51.0, HOUSE_X, -11.0, 11.0]
	var high := [-50.8, HOUSE_X, -10.6, 10.6]
	for v: Array in [[low, 9.5, 18.3, WHITE], [high, 18.3, 21.13, CREAM]]:
		var r: Array = v[0]
		_wall(k, true, r[0], -1.0, r[2], r[3], v[1], v[2], v[3])
		_wall(k, true, r[1], 1.0, r[2], r[3], v[1], v[2], v[3], [[-0.75, 0.75, 9.5, 11.75], [5.25, 6.75, 15.5, 17.75]] if v[1] < 10 else [])
		for q: int in [0, 1]:
			_wall(k, false, r[2 + q], -1.0 if q == 0 else 1.0, r[0], r[1], v[1], v[2], v[3])
	_rim_step(k, low, high, 18.3)
	_band(k, low, 9.5, 0.45, 0.1, RUST)
	_band(k, low, 12.3, 0.16, 0.08, CREAM)
	_band(k, low, 15.2, 0.22, 0.1, RUST)
	_band(k, low, 18.2, 0.2, 0.3, RUST)
	# doors: the leaf stands open
	for d: Array in [[0.0, 9.5], [6.0, 15.5]]:
		var z: float = d[0]
		var y: float = d[1]
		for s: float in [-1.0, 1.0]:
			_quad(k, Vector3(-31, y, z + s * 0.75), Vector3(HOUSE_X, y, z + s * 0.75), Vector3(HOUSE_X, y + 2.25, z + s * 0.75), Vector3(-31, y + 2.25, z + s * 0.75), Kit.hex(CREAM), Vector3(0, 0, -s))
			k.box(0.16, 2.45, 0.14, HOUSE_X + 0.05, y, z + s * 0.84, YELLOW)
		_quad(k, Vector3(-31, y + 2.25, z - 0.75), Vector3(HOUSE_X, y + 2.25, z - 0.75), Vector3(HOUSE_X, y + 2.25, z + 0.75), Vector3(-31, y + 2.25, z + 0.75), Kit.hex(CREAM), Vector3.DOWN)
		_quad(k, Vector3(-31, y + 0.005, z - 0.75), Vector3(HOUSE_X, y + 0.005, z - 0.75), Vector3(HOUSE_X, y + 0.005, z + 0.75), Vector3(-31, y + 0.005, z + 0.75), Kit.hex(DARK), Vector3.UP)
		k.box(0.16, 0.16, 1.86, HOUSE_X + 0.05, y + 2.3, z, YELLOW)
		k.box(0.1, 2.2, 1.45, HOUSE_X + 0.1, y + 0.02, z + 1.72, RUST)
		k.box(0.12, 0.5, 0.5, HOUSE_X + 0.13, y + 1.4, z + 1.72, GLASS)
		k.box(0.14, 0.1, 0.4, HOUSE_X + 0.16, y + 1.0, z + 1.3, RAIL)
		k.box(0.7, 0.1, 2.0, HOUSE_X + 0.35, y + 2.75, z, WHITE)
		k.box(0.22, 0.2, 0.5, HOUSE_X + 0.14, y + 2.5, z, WARM, 0, 0, 0, 0.0)
	# windows
	for v: Array in [[16.9, [-8.6, -6.2, -3.8, -1.4, 1.0, 9.4], HOUSE_X], [19.7, [-8.4, -5.6, -2.8, 2.8, 5.6, 8.4], HOUSE_X], [10.9, [-8.8, -6.4, -3.6, 3.6, 6.4, 8.8], HOUSE_X], [13.4, [-8.8, -6.0, -3.0, 0.0, 3.0, 6.0, 8.8], HOUSE_X]]:
		for z: float in v[1]:
			k.box(0.08, 1.0, 1.3, HOUSE_X + 0.04, v[0] - 0.5, z, LOW)
			k.box(0.1, 0.76, 1.06, HOUSE_X + 0.05, v[0] - 0.38, z, WARM, 0, 0, 0, 0.5)
			k.box(0.06, 0.7, 0.22, HOUSE_X + 0.03, v[0] - 1.2, z + 0.4, 0xb9b5a6)
	for q: float in [-1.0, 1.0]:
		for y: float in [10.7, 13.4, 16.6, 19.7]:
			var z := q * (11.0 if y < 18 else 10.6)
			for i in 6:
				var x := -48.6 + i * 3.2
				if y > 13.0 and y < 17.0 and absf(x + 41.4) < 4.6 and i != 2:
					continue
				k.box(1.3, 1.0, 0.08, x, y - 0.5, z + q * 0.04, LOW)
				k.box(1.06, 0.76, 0.1, x, y - 0.38, z + q * 0.05, WARM, 0, 0, 0, 0.5)
				if (i + int(y)) % 3 == 0:
					k.box(0.26, 1.1, 0.05, x - 0.3, y - 1.65, z + q * 0.02, 0xb08a70) # rust runs down
		for y: float in [10.7, 13.4, 16.6, 19.7]:
			k.box(0.1, 0.7, 1.0, -51.04 if y < 18 else -50.84, y - 0.35, q * 7.4, WARM, 0, 0, 0, 0.5)
		# a pipe and a ladder
		k.beam(Vector3(-32.0, 9.6, q * 11.14), Vector3(-32.0, 21.0, q * 11.14), 0.22, CREAM)
		for i in 26:
			k.box(0.5, 0.05, 0.05, -50.0, 9.9 + i * 0.44, q * 11.28, RAIL)
		for e: float in [-0.28, 0.28]:
			k.beam(Vector3(-50.0 + e, 9.6, q * 11.28), Vector3(-50.0 + e, 21.4, q * 11.28), 0.07, RAIL)
	# the wall at the runway: number, hose, ring, box, dirt of the engines
	_text(k, "07", 1.5, RUST, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(HOUSE_X + 0.03, 19.75, 0)))
	k.box(0.24, 0.9, 0.9, HOUSE_X + 0.12, 16.2, 10.4, 0xa03028, 0, 0, 0.05)
	k.box(0.3, 1.1, 0.7, HOUSE_X + 0.15, 16.0, 3.6, LIGHT, 0, 0, 0.05)
	k.box(0.32, 0.12, 0.12, HOUSE_X + 0.16, 16.7, 3.6, 0x5fe07a, 0, 0, 0, 0.0)
	k.beam(Vector3(HOUSE_X + 0.1, 17.1, 3.6), Vector3(HOUSE_X + 0.1, 21.0, 3.6), 0.1, LOW)
	_ring(k, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(HOUSE_X + 0.1, 17.1, 8.3)))
	k.box(0.05, 1.3, 2.6, HOUSE_X + 0.03, 15.75, 2.6, 0xa9a49a)
	k.box(0.24, 0.9, 0.9, HOUSE_X + 0.12, 10.3, -1.9, 0xa03028, 0, 0, 0.05)
	_ring(k, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(HOUSE_X + 0.1, 10.9, 2.6)))
	for z: float in [-10.2, -4.9, 4.9, 10.2]:
		k.box(0.12, 5.1, 0.2, HOUSE_X + 0.04, 9.6, z, CREAM)
	return k


## The small roof between a lower and a smaller upper floor.
static func _rim_step(k: Kit, a: Array, b: Array, y: float) -> void:
	for q: int in [0, 1]:
		_quad(k, Vector3(a[0], y, a[2 + q]), Vector3(a[1], y, a[2 + q]), Vector3(a[1], y, b[2 + q]), Vector3(a[0], y, b[2 + q]), Kit.hex(CREAM), Vector3.UP)
	_quad(k, Vector3(a[0], y, a[2]), Vector3(b[0], y, a[2]), Vector3(b[0], y, a[3]), Vector3(a[0], y, a[3]), Kit.hex(CREAM), Vector3.UP)


## The outside of the bridge, from the floor to the roof. The middle of the room is Bridge.FLOOR.
static func _shell() -> Kit:
	var k := Kit.new()
	var y := 21.4
	k.xf = Transform3D(Basis(), Vector3(-36.5, y, 0))
	# only sides: the room behind them stays empty
	for v: Array in [[Vector3(8.35, -0.05, 6.25), Vector3(8.55, 1.0, 6.35), WHITE], [Vector3(8.4, 1.0, 6.2), Vector3(8.95, ROOF - y, 6.4), GLASS]]:
		var a: Vector3 = v[0]
		var b: Vector3 = v[1]
		_quad(k, Vector3(a.x, a.y, -a.z), a, b, Vector3(b.x, b.y, -b.z), Kit.hex(v[2]), Vector3(1, 0, 0))
		for q: float in [-1.0, 1.0]:
			_quad(k, Vector3(-8.0, a.y, q * a.z), Vector3(a.x, a.y, q * a.z), Vector3(b.x, b.y, q * b.z), Vector3(-8.0, b.y, q * b.z), Kit.hex(v[2]), Vector3(0, 0, q))
	k.box(0.1, 0.26, 12.8, 8.55, 0.72, 0, RUST)
	for q: float in [-1.0, 1.0]:
		k.box(16.4, 0.26, 0.1, 0.35, 0.72, q * 6.35, RUST)
	var top := ROOF - y
	for i in 6:
		var z := -6.15 + i * 2.46
		k.beam(Vector3(8.5, 1.0, z), Vector3(9.02, top, z * 1.03), 0.24, WHITE)
		if i < 5:
			k.box(0.08, 0.12, 1.6, 8.98, top - 0.3, z + 1.22, WARM, 0, 0, 0, 0.5)
		for q: float in [-1.0, 1.0]:
			k.beam(Vector3(8.4 - i * 3.2, 1.0, q * 6.26), Vector3(8.7 - i * 3.26, top, q * 6.46), 0.24, WHITE)
			if i < 5:
				k.box(2.4, 0.12, 0.08, 6.9 - i * 3.3, top - 0.3, q * 6.44, WARM, 0, 0, 0, 0.5)
	for q: float in [-1.0, 1.0]: # the back: closed, with a door to each wing
		k.box(3.2, top - 0.9, 0.12, -6.4, 0.9, q * 6.44, WHITE)
		k.box(0.1, top, 2.2, -8.05, 0.0, q * 5.3, WHITE)
		k.box(1.1, 2.1, 0.1, -6.9, 0.0, q * 6.5, RUST)
	k.xf = Transform3D()
	return k


## Black places in the doors and stairs, for a look from far away. Not shown while somebody walks on the ship.
static func _dark() -> Kit:
	var k := Kit.new()
	var b := Kit.hex(0x0f1315)
	for d: Array in [[0.0, 9.5], [6.0, 15.5]]:
		_quad(k, Vector3(-31.02, d[1], d[0] - 0.75), Vector3(-31.02, d[1], d[0] + 0.75), Vector3(-31.02, d[1] + 2.25, d[0] + 0.75), Vector3(-31.02, d[1] + 2.25, d[0] - 0.75), b, Vector3(1, 0, 0))
	_quad(k, Vector3(20.5, 9.45, -3), Vector3(24.5, 9.45, -3), Vector3(24.5, 9.45, 3), Vector3(20.5, 9.45, 3), b, Vector3.UP)
	return k


## The dock through an open door, for a look from outside. The real rooms are in ship/rooms.
static func _dock() -> Kit:
	var k := Kit.new()
	var x0 := -26.95
	var x1 := 11.95
	var z := 10.42
	_quad(k, Vector3(x0, 2.44, -z), Vector3(x1, 2.44, -z), Vector3(x1, 2.44, z), Vector3(x0, 2.44, z), Kit.hex(0x3b4247), Vector3.UP)
	_quad(k, Vector3(x0, 8.75, -z), Vector3(x1, 8.75, -z), Vector3(x1, 8.75, z), Vector3(x0, 8.75, z), Kit.hex(0x2a3034), Vector3.DOWN)
	for q: float in [-1.0, 1.0]:
		_wall(k, false, q * z, -q, x0, x1, 2.44, 8.75, 0x565d5f, Rules.deck(0).doors.map(func(x: float) -> Array: return [x - DOOR, x + DOOR, DOOR_Y0, DOOR_Y1]))
		for i in 6:
			k.box(0.4, 6.2, 0.3, [-27.0, -16.6, -12.0, -7.6, -3.4, 7.6][i], 2.44, q * 10.3, LOW)
	for i in 5:
		k.box(1.8, 0.14, 0.5, -22.0 + i * 7.6, 8.5, 0, WARM, 0, 0, 0, 0.0)
	k.box(5.0, 2.0, 2.0, -12.0, 2.44, -2.0, 0x5f6a4a)
	k.box(3.0, 1.4, 2.0, -8.0, 2.44, 3.0, 0x8a6a45)
	for e: Array in [[x0, 1.0], [x1, -1.0]]:
		_quad(k, Vector3(e[0], 2.44, -z), Vector3(e[0], 2.44, z), Vector3(e[0], 8.75, z), Vector3(e[0], 8.75, -z), Kit.hex(0x565d5f), Vector3(e[1], 0, 0))
	return k


## A side door, seen from its hinge: x along the ship, y up when it is closed, z to the outside. And the ramp that slides out of it.
static func _gate() -> Array:
	var k := Kit.new()
	var h := DOOR_Y1 - DOOR_Y0 - 0.06
	var w := DOOR * 2 - 0.08
	k.box(w, h, 0.22, 0, 0.03, 0.02, RUST_LOW)
	for i in 5:
		k.box(0.26, h - 0.5, 0.14, -w / 2 + 0.5 + i * (w - 1.0) / 4, 0.25, 0.18, RUST)
	for y: float in [0.5, h / 2, h - 0.5]:
		k.box(w - 0.4, 0.24, 0.12, 0, y - 0.1, 0.17, RUST)
	k.box(w, 0.35, 0.16, 0, h - 0.4, 0.2, YELLOW)
	for i in 6:
		k.box(0.6, 0.36, 0.17, -w / 2 + 0.7 + i * 1.4, h - 0.4, 0.2, BLACK)
	k.box(1.2, 0.8, 0.05, 2.4, 1.2, 0.15, STREAK)
	for i in 11: # the inner side has bars for the wheels
		k.box(w - 0.5, 0.1, 0.06, 0, 0.3 + i * 0.42, -0.11, RAIL)
	for q: float in [-1.0, 1.0]:
		k.box(0.14, h - 0.2, 0.08, q * (w / 2 - 0.12), 0.1, -0.12, YELLOW)
	var r := Kit.new()
	r.box(w - 0.5, RAMP + 1.6, 0.14, 0, -RAMP - 1.6, 0.03, DARK)
	for i in 6:
		r.box(w - 0.9, 0.1, 0.05, 0, -0.3 - i * 0.45, -0.06, RAIL)
	r.box(w - 0.5, 0.22, 0.2, 0, -0.22, 0, YELLOW)
	return [k, r]


## The place of side door i (0 to 3, as in Ent.doors). open: 0 to 1
static func gate_xf(i: int, open: float) -> Transform3D:
	var q := -1.0 if i < 2 else 1.0
	var x: float = Rules.deck(0).doors[i % 2]
	return Transform3D(Basis(Vector3.UP, 0.0 if q > 0 else PI) * Basis(Vector3.RIGHT, lerpf(DOOR_LEAN, OPEN, open)), Vector3(x, DOOR_Y0, q * half(x, DOOR_Y0)))


static func ramp_xf(open: float) -> Transform3D:
	return Transform3D(Basis(), Vector3(0, DOOR_Y1 - DOOR_Y0 - 0.1 + RAMP * open, 0))


## Height of the way through an open door. z: metres from the middle of the ship
static func ramp_y(z: float) -> float:
	var z0 := half(0.0, DOOR_Y0)
	return DOOR_Y0 - maxf(0.0, z - z0) * tan(OPEN - PI / 2) + 0.1


static func _gun() -> Kit:
	var t := Kit.new()
	t.loft([Kit.rect(-3.2, 2.8, -2.7, 2.7, 0), Kit.rect(-3.4, 3.0, -2.8, 2.8, 1.8), Kit.rect(-2.5, 1.9, -1.9, 1.9, 2.9)], [Kit.hex(LIGHT), Kit.hex(GREY)], Kit.hex(ORANGE))
	t.box(1.0, 1.5, 2.6, 2.7, 0.6, 0, DARK, 0, 0, 0.2)
	for s: float in [-0.75, 0.75]:
		t.tube(0.3, 9.0, 7.5, 1.5, s, BLACK, 8)
		t.tube(0.48, 2.6, 4.0, 1.5, s, DARK, 8)
		t.tube(0.42, 0.7, 11.7, 1.5, s, DARK, 8)
	t.box(1.4, 0.6, 1.0, -1.4, 2.9, 1.0, DARK, 0, 0, 0.1)
	t.box(0.8, 0.8, 0.8, 0.8, 2.9, -1.0, LIGHT, 0, 0, 0.1)
	t.box(0.1, 0.3, 0.5, 1.2, 3.2, -1.0, 0x7fe6dc, 0, 0, 0, 0.5)
	t.box(0.14, 1.5, 1.1, -3.45, 0.2, 0, DARK) # its door
	for q: float in [-1.0, 1.0]:
		for i in 4:
			t.box(0.5, 0.06, 0.12, -2.4, 0.3 + i * 0.42, q * 2.84, RAIL)
	return t


static func _radar() -> Kit:
	var r := Kit.new()
	r.box(0.4, 1.5, 5.4, 0.1, 0.2, 0, LIGHT, 0, 0.12, 0.1)
	r.box(0.12, 1.1, 5.0, 0.4, 0.4, 0, ORANGE, 0, 0.12)
	for i in 6:
		r.box(0.14, 1.52, 0.12, 0.42, 0.2, -2.3 + i * 0.92, DARK, 0, 0.12)
	r.box(1.0, 0.16, 0.16, 0.9, 0.3, 0, DARK)
	return r


static func _small_radar() -> Kit:
	var r := Kit.new()
	r.box(0.3, 0.3, 2.8, 0, 0, 0, WHITE, 0, 0, 0.08)
	r.cyl(0.2, 0.25, 0.4, 0, -0.4, 0, DARK, 6)
	return r


## Lamps that shine at night and a little by day: [place, colour, size, light by day, place in the running row, blink]
static func lamps() -> Array:
	var d := Rules.deck(0)
	var y: float = d.y + 0.3
	var l := []
	for i in 7:
		for z: float in [-4.7, 4.7]:
			l.append([Vector3(-28.0 + i * 9.6, y, d.lane + z), 0xffd9a0, 1.1, 0.02, 0, 0])
	for i in 8:
		l.append([Vector3(-24.0 + i * 6.6, y, d.lane), 0xffffff, 1.0, 0.02, i + 1, 0])
	for z: float in [-3.4, -1.2, 1.2, 3.4]:
		l.append([Vector3(-30.0, y, d.lane + z), 0x46ff7a, 1.3, 0.02, 0, 0])
		l.append([Vector3(30.8, y, d.lane + z), 0xff4030, 1.3, 0.02, 0, 0])
	l.append_array([[Vector3(-38.4, 37.6, -4.4), 0xff5040, 3.0, 0.1, 0, 0.2], [Vector3(-38.5, 30.2, -6.6), 0xffffff, 1.4, 0, 0, 0], [Vector3(-38.5, 30.2, -2.2), 0xffffff, 1.4, 0, 0, 0],
		[Vector3(-28.3, 23.0, -11.5), 0xff3a2a, 1.8, 0.05, 0, 0], [Vector3(-28.3, 23.0, 11.5), 0x3aff62, 1.8, 0.05, 0, 0], [Vector3(49.4, 17.4, 0), 0xfff2d6, 2.2, 0.05, 0, 0],
		[Vector3(-28.7, 26.3, -5.4), 0xfff2d6, 2.6, 0.0, 0, 0], [Vector3(-28.7, 26.3, 5.4), 0xfff2d6, 2.6, 0.0, 0, 0],
		[Vector3(1.0, 29.8, -17.5), 0xff5040, 2.2, 0.1, 0, 0.2], [Vector3(3.0, 29.8, 17.5), 0xff5040, 2.2, 0.1, 0, 0.2]])
	for q: float in [-1.0, 1.0]:
		for x: float in d.doors:
			for e: float in [-2.6, 2.6]:
				l.append([Vector3(x + e, DOOR_Y1 + 0.4, q * 12.1), 0xffb040, 1.6, 0.1, 0, 0])
	return l
