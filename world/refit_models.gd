class_name RefitModels
extends RefCounted
## The models of shipbuilding on the open decks and on the hull: each item of RefitRules in each state of a place.
## Only shapes, in the coordinates of the ship, so that worker threads can make them. Nodes: ship/refit_decks.gd.
## In a bay: x along the ship, z = 0 in the middle, +z to somebody who walks on the deck. All stays in the box of ShipSlots.
## A model is made in steps 1 to 4: the building site shows the steps before the last one.

const RUST := CargoShip.RUST
const RUST_LOW := CargoShip.RUST_LOW
const STREAK := CargoShip.STREAK
const WHITE := CargoShip.WHITE
const CREAM := CargoShip.CREAM
const GREY := CargoShip.GREY
const LIGHT := CargoShip.LIGHT
const LOW := CargoShip.LOW
const DARK := CargoShip.DARK
const BLACK := CargoShip.BLACK
const RAIL := CargoShip.RAIL
const YELLOW := CargoShip.YELLOW
const ORANGE := CargoShip.ORANGE
const WARM := CargoShip.WARM
const RED := 0xa03028
const BLUE := 0x3f6f78
const OLIVE := 0x5f6a4a
const OLIVE_LOW := 0x515b3e
const BRASS := 0xb08a3a
const WOOD := 0x8a6a45
const PRIMER := 0x8c4a38 ## the first paint on new steel
const NAVY := 0x59646c ## heavy armour
const HOT := 0xff8a30

const OUTSIDE := ["aft_port", "aft_star", "fore_port", "fore_star", "bow_gun", "bow_mount", "deck_mount", "roof_mount", "hull"] ## the places of these models
const BARREL := {"heavy_gun": 1.7, "light_gun": 1.3} ## height of the barrel over the foot of the turret
const FLAK_HEAD := Vector3(0, 1.15, 0) ## the part of an anti-air gun that turns, over its place
const FLAK_MUZZLE := Vector3(2.0, 1.55, 0) ## from there to the end of the barrels
const MAST_HEAD := 4.7 ## height of the radar that turns
const LID := Vector3(-0.72, 1.62, 0.0) ## the hinge of the lid of the missile launcher
const DAMAGED := 50.0 ## less health: the thing looks damaged
const PAINTS := [0x8b9298, 0x6f777d, 0x9aa0a2, 0x7a5a48, 0x5f6a70, 0xa08a50, 0x7d3f33, 0x5f6a4a, 0x858c90, 0x717a80] ## of steel plates from many places


# ---------- what a place looks like ----------

## A short text for the look of a place: "place|look|item|step". The same text = the same model.
## look: empty, junk, locked, build, fix (scaffold at a wreck), ok, bad (damaged), wreck
static func key(r: ShipRefit, slot: String) -> String:
	var one: Dictionary = r.slots[slot]
	var job := {}
	for q in r.queue:
		if q.slot == slot:
			job = q
	var done: float = job.get("done", 0.0)
	var look: String = one.state
	var n := 0
	match look:
		"build":
			n = clampi(int(done * 4.0), 0, 3)
		"wreck":
			if job.get("do", "") == "repair":
				look = "fix" if done < 0.25 else "build"
				n = 0 if done < 0.25 else clampi(int(done * 4.0), 1, 3)
		"junk", "locked":
			n = int(done > 0.5)
		"ok":
			look = "bad" if one.hp < DAMAGED else "ok"
	return "|".join([slot, look, one.item, str(n)])


## The model for this text, without the parts that move.
static func make(text: String) -> Kit:
	var p := text.split("|")
	var out := Kit.new()
	if p[0] == "hull":
		_hull(out, p[1], p[2], int(p[3]))
		return out
	var kind: String = RefitRules.SLOTS[p[0]].kind
	var frames := places(p[0], p[2])
	for i in frames.size():
		var k := Kit.new()
		k.seed_n = absi(hash(p[0] + str(i))) & 0xffffff
		_one(k, kind, frames[i][1], p[1], p[2], int(p[3]), frames[i][0])
		_fit(k, frames[i][1])
		out.add(k, frames[i][0])
	return out


## Where the models of a place stand: [Transform3D, size]. The anti-air gun on the roof has two barrels at two sides.
static func places(slot: String, item := "") -> Array:
	var b: Array = ShipSlots.AT[slot].box
	var foot := Vector3(b[0], b[1], b[2])
	var size := Vector3(b[3], b[4], b[5])
	if slot == "roof_mount":
		size = Vector3(3.6, b[4], 3.4)
		var star := [Transform3D(Basis(Vector3.UP, PI), foot + Vector3(0, 0, 5.1)), size]
		return [[Transform3D(Basis(), foot - Vector3(0, 0, 5.1)), size], star] if item in ["", "flak"] else [star]
	return [[Transform3D(Basis(Vector3.UP, PI if b[2] > 0.1 else 0.0), foot), size]]


static func _one(k: Kit, kind: String, s: Vector3, look: String, item: String, n: int, at: Transform3D) -> void:
	var bay := kind == "bay"
	if bay:
		_floor_marks(k, s)
	elif kind == "mount":
		_mount_ring(k, s)
	match look:
		"empty":
			if bay: _empty_bay(k, s)
			else: _empty_mount(k, s, at)
		"junk":
			if bay: _junk_bay(k, s, n > 0)
			else: _junk_mount(k, s, n > 0)
		"locked":
			if bay: _locked_bay(k, s, n > 0)
			else: _locked_mount(k, s, n > 0)
		"build":
			_site(k, s, kind, n)
			if n > 0: _item(k, item, s, n, at)
		"fix":
			var t := Kit.new()
			_item(t, item, s, 4, at)
			_ruin(t, 1.0, s, 3.0)
			k.add(t, Transform3D())
			_site(k, s, kind, 0)
		"ok":
			_item(k, item, s, 4, at)
		"bad":
			var t := Kit.new()
			_item(t, item, s, 4, at)
			_ruin(t, 0.35, s, 1.0)
			k.add(t, Transform3D())
		"wreck":
			var t := Kit.new()
			_item(t, item, s, 4, at)
			if kind == "gun":
				t.add(gun_head(item), Transform3D(Basis(Vector3(0.2, 0, 1).normalized(), -0.10), Vector3(0, foot_of(item) - 0.2, 0)))
			elif item == "flak":
				t.add(flak_head(), Transform3D(Basis(Vector3(0, 0, 1), -0.5), FLAK_HEAD))
			elif item == "mast":
				t.add(mast_head(), Transform3D(Basis(Vector3.RIGHT, 1.1), Vector3(0.2, 2.6, 0.5)))
			_ruin(t, 1.0, s, 3.0)
			k.add(t, Transform3D())
			_ashes(k, s)


## The finished thing, or the first n of its 4 steps.
static func _item(k: Kit, item: String, s: Vector3, n: int, at: Transform3D) -> void:
	match item:
		"bunks": _bunks(k, s, n)
		"generator": _generator(k, s, n)
		"tanks": _tanks(k, s, n)
		"magazine": _magazine(k, s, n)
		"workshop": _workshop(k, s, n)
		"stores": _stores(k, s, n)
		"smelter": _smelter(k, s, n)
		"heavy_gun", "light_gun": _gun_foot(k, item, n)
		"flak": _flak_foot(k, s, n)
		"launcher": _launcher(k, s, n)
		"tubes": _tubes(k, s, n, signf(at.basis.x.x))
		"mast": _mast(k, s, n)


# ---------- helpers ----------

static func _r(i: float, j: float) -> float: # 0 to 1, always the same for the same numbers
	return fposmod(sin(i * 12.99 + j * 78.23) * 43758.5, 1.0)


## A bent thing: moves the points, and makes them black. by: 1 = burnt out. All stays in the box.
static func _ruin(k: Kit, by: float, s: Vector3, start: float) -> void:
	for i in range(0, k.pos.size(), 3):
		var mid := (k.pos[i] + k.pos[i + 1] + k.pos[i + 2]) / 3.0
		for j in 3:
			var p := k.pos[i + j]
			var up := clampf(p.y / 1.5, 0.0, 1.0)
			p += Vector3(sin(p.y * 1.7 + p.z * 1.3 + start), 0.7 * sin(p.x * 1.4 + p.z * 1.9 + start * 2.0), sin(p.x * 1.1 + p.y * 1.6 + start)) * 0.36 * by * up
			if by > 0.8: # it fell together
				p.y *= 0.70 - 0.24 * sin(p.x * 0.55 + start)
			k.pos[i + j] = p.clamp(Vector3(-s.x / 2, 0, -s.z / 2), Vector3(s.x / 2, s.y, s.z / 2))
		var n := (k.pos[i + 2] - k.pos[i]).cross(k.pos[i + 1] - k.pos[i])
		if n.length_squared() > 1e-10:
			n = n.normalized()
			for j in 3:
				k.nrm[i + j] = n
		var spot := 0.5 + 0.5 * sin(mid.x * 1.3 + start) * sin(mid.y * 1.9 + mid.z + start) + 0.25 * (_r(floorf(mid.x * 2.0), floorf(mid.y * 2.0 + mid.z)) - 0.5)
		var c := k.col[i]
		var black := Kit.hex(0x2a2522 if spot > 0.45 else 0x44332b)
		if by > 0.8:
			c = c.lerp(black, 0.7 + 0.25 * spot)
			c.a = 1.0
		else:
			c = c.lerp(black, clampf((spot - 0.56) * 3.0, 0.0, 0.8))
			c.a = 1.0 if k.col[i].a > 0.9 or spot > 0.5 else k.col[i].a
		for j in 3:
			k.col[i + j] = c


static func _ashes(k: Kit, s: Vector3) -> void: # what lies around a wreck, with some red heat in it
	for i in 9:
		var x := (_r(i, 3) - 0.5) * (s.x - 1.2)
		var z := (_r(i, 5) - 0.5) * (s.z - 0.9)
		k.box(0.3 + _r(i, 7) * 0.5, 0.12, 0.3, x, 0.02, z, 0x26211e, _r(i, 9) * 3.0)
		if i % 3 == 0:
			k.box(0.22, 0.06, 0.16, x + 0.1, 0.13, z, 0xd8481c, i, 0, 0, 0.0)
	k.mark(-s.x / 2, s.x / 2, -s.z / 2, s.z / 2, 0.012, 0x2a2220)


## Text on a flat place. m: its middle, x to the right, y up, z to the reader
static func _text(k: Kit, text: String, h: float, c: int, m: Transform3D) -> void:
	CargoShip._text(k, text, h, c, m)


static func _on_floor(p: Vector3, right := Vector3.RIGHT) -> Transform3D: # text for somebody who looks down on it
	return Transform3D(Basis(right, -right.cross(Vector3.DOWN), Vector3.UP), p)


## Yellow and black boards one after the other
static func _hazard(k: Kit, x0: float, x1: float, y: float, z: float, h := 0.16, d := 0.06) -> void:
	var n := maxi(2, roundi((x1 - x0) / 0.42))
	for i in n:
		k.box((x1 - x0) / n, h, d, x0 + (i + 0.5) * (x1 - x0) / n, y, z, YELLOW if i % 2 else BLACK)


## Posts and beams around a box, without walls
static func _frame(k: Kit, x0: float, x1: float, z0: float, z1: float, h: float, w: float, c: int, posts := 2) -> void:
	for z: float in [z0, z1]:
		for i in posts:
			k.box(w, h, w, lerpf(x0 + w / 2, x1 - w / 2, float(i) / (posts - 1)), 0, z, c)
		k.box(x1 - x0, w, w, (x0 + x1) / 2, h - w, z, c)
	for i in posts:
		k.box(w, w, z1 - z0, lerpf(x0 + w / 2, x1 - w / 2, float(i) / (posts - 1)), h - w, (z0 + z1) / 2, c)


## A round thing that stands on its side: its axis goes along z.
static func _disc(k: Kit, r: float, d: float, x: float, y: float, z: float, c: int, n := 10, a := 1.0) -> void:
	k.add(Kit.new().cyl(r, r, d, 0, -d / 2, 0, c, n, a), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, y, z)))


static func _window(k: Kit, x: float, y: float, z: float, w := 1.0, h := 0.7) -> void: # on both sides of a wall at z
	var q := signf(z)
	k.box(w + 0.2, h + 0.2, 0.06, x, y - h / 2 - 0.1, z + q * 0.01, DARK)
	k.box(w, h, 0.08, x, y - h / 2, z + q * 0.02, WARM, 0, 0, 0, 0.5)


## A pipe for smoke: up at the back of the bay, then out over the side of the ship.
static func _chimney(k: Kit, x: float, y0: float, s: Vector3, r: float, c: int) -> void:
	var z := -s.z / 2 + r + 0.12
	k.cyl(r, r, s.y - r - y0 - 0.1, x, y0, z, c, 8)
	k.cyl(r * 1.25, r * 1.25, 0.16, x, lerpf(y0, s.y, 0.45), z, DARK, 8)
	k.box(r * 2.3, r * 1.9, r * 2 + 0.2, x, s.y - r * 2.1, z - 0.1 + 0.08, BLACK)


# ---------- a bay without equipment ----------

static func _floor_marks(k: Kit, s: Vector3) -> void:
	var x := s.x / 2
	var z := s.z / 2
	k.mark(-x, x, -z, z, 0.022, 0x4d4744)
	for i in roundi(s.x / 0.8):
		var w := s.x / roundi(s.x / 0.8)
		k.mark(-x + i * w, -x + (i + 0.55) * w, z - 0.14, z, 0.055, YELLOW)
	for q: float in [-1.0, 1.0]:
		k.mark(q * (x - 0.07) - 0.07, q * (x - 0.07) + 0.07, -z, z, 0.05, YELLOW)


static func _empty_bay(k: Kit, s: Vector3) -> void:
	var x := s.x / 2
	var z := s.z / 2
	_text(k, "FREE", 1.15, CREAM, _on_floor(Vector3(0, 0.05, 0.05)))
	for q: float in [-1.0, 1.0]: # corners
		for e: float in [-1.0, 1.0]:
			k.mark(q * (x - 0.75) - 0.45, q * (x - 0.75) + 0.45, e * (z - 0.42) - 0.05, e * (z - 0.42) + 0.05, 0.05, CREAM)
			k.mark(q * (x - 0.32) - 0.05, q * (x - 0.32) + 0.05, e * (z - 0.62) - 0.2, e * (z - 0.62) + 0.2, 0.05, CREAM)
	for i in 6: # plates with bolts, for the next thing
		for e: float in [-1.0, 1.0]:
			var a := lerpf(-x + 1.2, x - 1.2, i / 5.0)
			k.box(0.42, 0.05, 0.34, a, 0.02, e * (z - 0.36), LOW)
			for u: float in [-0.13, 0.13]:
				k.cyl(0.035, 0.035, 0.1, a + u, 0.06, e * (z - 0.36), RAIL, 5)
	for i in 5: # old rust shows where the last thing stood
		k.mark(-x + 0.6 + i * 2.1, -x + 1.5 + i * 2.1, -0.75 + 0.3 * (i % 3), -0.5 + 0.35 * (i % 3), 0.035, [0x5b3a2c, 0x63422f][i % 2], i * 0.7)
	# a box for power with its cable
	k.box(0.5, 1.15, 0.3, x - 0.4, 0, -z + 0.2, LOW, 0, 0, 0.05)
	k.box(0.36, 0.3, 0.05, x - 0.4, 0.65, -z + 0.37, YELLOW)
	for i in 5:
		k.box(0.09, 0.07, 0.34, x - 1.0 - i * 0.16, 0.02, -z + 0.4 + 0.12 * (i % 2), BLACK, 0.5 + i * 0.6)


static func _crate(k: Kit, w: float, x: float, y: float, z: float, c: int, ry := 0.0, rz := 0.0) -> void:
	k.box(w, w * 0.8, w * 0.9, x, y, z, c, ry, rz)
	for e: float in [0.02, 0.66]:
		k.box(w + 0.05, w * 0.12, w * 0.95, x, y + w * e, z, CargoShip._darker(c, 0.22), ry, rz)


## Rests: bent steel, broken boxes, half a container.
static func _junk_bay(k: Kit, s: Vector3, half: bool) -> void:
	var x := s.x / 2
	var t := Kit.new()
	t.seed_n = 77
	# half a container, open and crushed
	if not half:
		var l := minf(4.6, s.x * 0.4)
		var a := x - l / 2 - 0.25
		t.box(l, 0.14, 2.1, a, 0, 0, RUST_LOW)
		for i in 9:
			if i != 4 and i != 5:
				t.box(l / 9 - 0.06, 2.1 - 0.12 * (i % 3), 0.09, a - l / 2 + (i + 0.5) * l / 9, 0.1, -0.98, BLUE if i % 2 else 0x365f67, 0.05 * (i % 3 - 1), 0.05 * (i % 2))
		t.box(0.1, 2.0, 2.0, a + l / 2, 0.1, 0, 0x365f67, 0, 0.1)
		t.box(l * 0.72, 0.1, 2.0, a + 0.4, 1.75, 0.05, BLUE, 0.03, 0.17)
		for e: Array in [[-0.95, 0.12], [0.95, -0.35]]:
			t.beam(Vector3(a - l / 2, 0.1, e[0]), Vector3(a - l / 2 + e[1], 2.0, e[0] * 0.9), 0.16, RUST)
		_crate(t, 0.8, a - 0.5, 0.14, 0.2, WOOD, 0.5)
		t.box(0.9, 0.5, 0.6, a + 0.8, 0.14, 0.3, 0x4a4f50, 0.2, 0.2)
	# a heap of steel
	for i in 15 if half else 30:
		var f := _r(i, 1)
		var px := lerpf(-x + 0.7, 0.4, f)
		var h := sin(clampf((px + x) / (x + 0.6), 0, 1) * PI) * 1.15
		var c: int = [RUST, RUST_LOW, STREAK, LOW, 0x6b5a4c, PRIMER, 0x4d5558][i % 7]
		t.box(0.4 + _r(i, 2) * 1.3, 0.07 + 0.12 * _r(i, 3), 0.3 + _r(i, 4) * 0.7, px, h * _r(i, 5), (_r(i, 6) - 0.5) * 1.5, c, _r(i, 7) * 3.0, (_r(i, 8) - 0.5) * 1.1)
	for i in 4 if half else 7: # bent beams stand out of it
		var a := Vector3(lerpf(-x + 1.0, 0.0, _r(i, 11)), 0.1, (_r(i, 12) - 0.5) * 1.4)
		var b := a + Vector3((_r(i, 13) - 0.5) * 1.6, 1.0 + _r(i, 14) * 0.9, (_r(i, 15) - 0.5) * 0.7)
		t.beam(a, b, 0.13, RUST if i % 2 else LOW)
		t.beam(b, b + Vector3((_r(i, 16) - 0.3) * 1.5, 0.35, (_r(i, 17) - 0.5) * 0.4), 0.12, RUST if i % 2 else LOW)
	_crate(t, 0.85, -x + 0.8, 0.0, 0.55, WOOD, 0.3, 0.12)
	_crate(t, 0.7, 0.55, 0.0, 0.65, 0x7a5a3c, -0.4)
	for i in 3:
		t.box(1.0, 0.05, 0.16, 0.3 + i * 0.16, 0.05 + i * 0.05, 0.2 - i * 0.3, WOOD, 0.6 + i * 0.7, 0.1)
	t.cyl(0.3, 0.3, 0.95, -x + 1.75, 0, 0.75, BLUE, 8)
	t.tube(0.3, 0.95, -0.7, 0.3, 0.85, YELLOW, 8, 0, 0.4)
	for i in 2:
		t.cyl(0.52, 0.52, 0.26, -x + 0.75, 0.02 + i * 0.27, -0.5, 0x202427, 9)
	_fit(t, s)
	k.add(t, Transform3D())


static func _fit(k: Kit, s: Vector3) -> void: # nothing stands out of the box
	for i in k.pos.size():
		k.pos[i] = k.pos[i].clamp(Vector3(-s.x / 2, 0, -s.z / 2), Vector3(s.x / 2, s.y, s.z / 2))


## A bulkhead between old containers, with a stuck door and chains on it. half: the door is half open.
static func _locked_bay(k: Kit, s: Vector3, half: bool) -> void:
	var x := s.x / 2
	var w := 3.0
	var l := (s.x - w) / 2 - 0.12
	for q: float in [-1.0, 1.0]:
		var t := Kit.new()
		CargoShip._container(t, 0, 0, 0, l, 0x7d5140 if q < 0 else 0x6b6f5a)
		k.add(t, Transform3D(Basis.from_scale(Vector3(1, 1, 0.92)), Vector3(q * (x - l / 2 - 0.1), 0, 0)))
		for i in 4: # rust runs down
			k.box(0.16 + 0.1 * (i % 2), 0.9 + 0.3 * (i % 3), 0.03, q * (x - 0.6 - i * 0.95), 1.1 - 0.15 * (i % 3), 1.17, STREAK)
		# old things under a cloth on the top
		k.wedge([q * (x - l / 2) - l * 0.42, q * (x - l / 2) + l * 0.42, -0.95, 0.95], 2.5, [q * (x - l / 2) - l * 0.3, q * (x - l / 2) + l * 0.36, -0.55, 0.6], 3.5 + 0.25 * q, 0x6f7a5a if q < 0 else 0x5f6f78)
		for e: float in [-0.25, 0.2]:
			k.beam(Vector3(q * (x - l / 2) + e * l, 2.5, 1.02), Vector3(q * (x - l / 2) + e * l, 3.45 + 0.25 * q, 0.62), 0.06, 0x8d8468)
	# the wall with the door
	k.box(w + 0.2, 3.1, 0.25, 0, 0, -0.9, RUST_LOW)
	k.box(w + 0.3, 0.6, 2.2, 0, 2.6, 0, LOW)
	for q: float in [-1.0, 1.0]:
		k.box(0.62, 2.7, 0.2, q * 1.25, 0, 0.98, LOW)
		_hazard(k, q * 1.25 - 0.3, q * 1.25 + 0.3, 0.05, 1.1, 0.3, 0.05)
	_hazard(k, -1.55, 1.55, 2.62, 1.14, 0.22, 0.05)
	k.box(1.9, 2.6, 0.1, 0, 0, 0.5, BLACK)
	k.box(1.72, 2.3, 0.14, 0.32 if half else 0.02, 0.06, 0.95, 0x7a3a2c, 0.35 if half else 0.0, 0.05)
	for y: float in [0.5, 1.9]:
		k.box(1.4, 0.12, 0.08, 0.02, y, 1.05, STREAK, 0, 0.05)
	_disc(k, 0.24, 0.08, 0.42, 1.15, 1.08, YELLOW, 8)
	_disc(k, 0.14, 0.09, 0.42, 1.15, 1.09, DARK, 8)
	if not half:
		for q: float in [-1.0, 1.0]: # two chains and a lock
			for i in 13:
				var f := (i + 0.5) / 13.0
				k.box(0.2, 0.1, 0.07 if i % 2 else 0.12, lerpf(-1.25, 1.25, f), 1.35 + q * (f - 0.5) * 1.5 - 0.25 * sin(f * PI), 1.14, RAIL, 0, q * 0.5)
		k.box(0.32, 0.36, 0.14, 0.0, 0.95, 1.16, BRASS, 0, 0, 0.04)
		k.box(0.2, 0.16, 0.08, 0.0, 1.29, 1.16, RAIL)
	_text(k, "STUCK", 0.3, RED, Transform3D(Basis(Vector3.BACK, 0.05), Vector3(-0.12, 2.05, 1.05)))


# ---------- a building site ----------

## Scaffold, plates, a lamp for the welder. The thing itself grows in it.
static func _site(k: Kit, s: Vector3, kind: String, n: int) -> void:
	var x := s.x / 2 - 0.08
	var z := s.z / 2 - 0.08
	var h := minf(s.y - 0.1, 4.2) if kind != "gun" else 3.4
	if kind == "gun":
		x = 3.2
		z = 3.2
	var many := maxi(2, roundi(x * 2 / 2.7) + 1)
	for q: float in [-1.0, 1.0]:
		for i in many:
			var a := lerpf(-x, x, float(i) / (many - 1))
			k.beam(Vector3(a, 0, q * z), Vector3(a, h, q * z), 0.08, YELLOW)
			k.box(0.2, 0.05, 0.16, a, 0, q * (z - 0.04), DARK)
			if i > 0 and (i + int(q)) % 2 == 0:
				k.beam(Vector3(a, 0.1, q * z), Vector3(a - 2 * x / (many - 1), h * 0.52, q * z), 0.05, RAIL)
		for y: float in [h * 0.52, h - 0.1]:
			k.beam(Vector3(-x, y, q * z), Vector3(x, y, q * z), 0.07, YELLOW)
	for i in many:
		var a := lerpf(-x, x, float(i) / (many - 1))
		k.beam(Vector3(a, h * 0.52, -z), Vector3(a, h * 0.52, z), 0.06, RAIL)
		k.beam(Vector3(a, h - 0.1, -z), Vector3(a, h - 0.1, z), 0.06, RAIL)
	for i in many - 1: # boards to walk on, at the back
		if (i + n) % 3 != 2:
			var a := lerpf(-x, x, (i + 0.5) / (many - 1))
			k.box(2 * x / (many - 1) - 0.1, 0.05, 0.42, a, h * 0.52 + 0.04, -z + 0.25, WOOD, 0.02 * (i % 2))
	for e: float in [-0.17, 0.17]: # a ladder
		k.beam(Vector3(x - 0.5 + e, 0, z - 0.02), Vector3(x - 0.5 + e, h * 0.52 + 0.7, z - 0.1), 0.05, ORANGE)
	for i in 8:
		k.box(0.32, 0.04, 0.05, x - 0.5, 0.2 + i * 0.3, z - 0.03 - i * 0.008, ORANGE)
	# steel that waits. It gets less
	if kind == "bay":
		for i in 5 - n:
			k.box(1.5, 0.06, 1.0, -x + 1.0 + 0.05 * (i % 2), 0.03 + i * 0.07, 0.35, PAINTS[i], 0.05 * i)
		for i in 4 - n:
			k.beam(Vector3(-x + 2.2, 0.1 + 0.14 * (i / 2), 0.55 + 0.2 * (i % 2)), Vector3(-x + 4.6, 0.1 + 0.14 * (i / 2), 0.45 + 0.2 * (i % 2)), 0.13, PRIMER)
	else:
		for i in 4 - n:
			k.box(0.8, 0.05, 0.6, x - 0.55, 0.05 + i * 0.06, -0.3, PAINTS[i], 0.1 * i)
	# gas bottles, and the lamp
	for i in 2:
		k.cyl(0.11, 0.11, 0.95, -x + 0.2 + i * 0.25, 0, -z + 0.2, [RED, BLUE][i], 7)
	k.beam(Vector3(0.1, h - 0.1, 0), Vector3(0.1, h - 0.5, 0), 0.03, BLACK)
	k.cyl(0.08, 0.24, 0.16, 0.1, h - 0.66, 0, YELLOW, 8)
	k.cyl(0.15, 0.15, 0.05, 0.1, h - 0.7, 0, 0xfff2cc, 8, 0.0)


# ---------- things in the bays ----------

## A cabin on two floors: warm windows, a small balcony, washing on a line.
static func _bunks(k: Kit, s: Vector3, n: int) -> void:
	var x := s.x / 2 - 0.1
	var h := 2.1
	k.box(x * 2, 0.16, 2.3, 0, 0, 0, DARK)
	_frame(k, -x, x, -1.05, 1.0, h, 0.14, PRIMER if n < 3 else CREAM, 4)
	if n < 2:
		return
	var walls := func(x0: float, x1: float, y: float, c: int, z1: float) -> void:
		k.box(x1 - x0, h - 0.2, 0.08, (x0 + x1) / 2, y + 0.1, -1.08, c)
		k.box(x1 - x0, h - 0.2, 0.08, (x0 + x1) / 2, y + 0.1, z1, c)
		for e: float in [x0, x1]:
			k.box(0.08, h - 0.2, z1 + 1.08, e, y + 0.1, (z1 - 1.08) / 2, c)
		for i in int((x1 - x0) / 0.55): # the sides of a container
			for q: float in [-1.12, z1 + 0.04]:
				k.box(0.2, h - 0.5, 0.05, x0 + (i + 0.5) * 0.55, y + 0.25, q, CargoShip._darker(c, 0.1))
	walls.call(-x, x, 0.0, 0x4f7a80, 1.0)
	k.box(x * 2 + 0.1, 0.12, 2.36, 0, h, 0, LIGHT)
	if n < 3:
		return
	var x1 := x - 2.6 # the upper floor is shorter: a balcony
	var g := x + x1
	_frame(k, -x, x1, -1.05, 0.62, h + h, 0.12, CREAM, 3)
	walls.call(-x, x1, h, 0xc9a45a, 0.62)
	k.box(g + 0.2, 0.1, 2.1, (x1 - x) / 2, h * 2 + 0.02, -0.16, WHITE)
	if n < 4:
		return
	for i in 4:
		var a := lerpf(-x + 1.1, x - 1.0, i / 3.0)
		_window(k, a, 1.35, -1.12)
		if i != 2:
			_window(k, a, 1.35, 1.07)
			k.box(0.3, 0.72, 0.04, a - 0.42, 0.98, 1.17, RED if i % 2 else WHITE) # a curtain
		else: # the door, and a step
			k.box(0.95, 1.8, 0.08, a, 0.16, 1.08, RUST)
			k.box(0.4, 0.4, 0.09, a, 1.3, 1.1, WARM, 0, 0, 0, 0.5)
			k.box(0.5, 0.1, 0.1, a, 1.98, 1.14, WARM, 0, 0, 0, 0.0)
	for i in 3:
		var a := lerpf(-x + 0.9, x1 - 0.8, i / 2.0)
		_window(k, a, h + 1.35, -1.12, 0.8, 0.6)
		_window(k, a, h + 1.35, 0.68, 0.8, 0.6)
		k.box(0.9, 0.14, 0.2, a, h + 0.78, 0.78, WOOD) # plants under the windows
		for j in 4:
			k.box(0.16, 0.16, 0.16, a - 0.3 + j * 0.2, h + 0.92, 0.78, [0x5b783d, 0x6d8842, 0xc0523c, 0x5b783d][j], j)
	# balcony
	k.rail(PackedVector3Array([Vector3(x1 + 0.1, h + 0.12, 1.08), Vector3(x, h + 0.12, 1.08), Vector3(x, h + 0.12, -1.08), Vector3(x1 + 0.1, h + 0.12, -1.08)]), 0.95, 1.1, WHITE, 0.06)
	k.box(0.5, 0.45, 0.5, x - 0.5, h + 0.12, -0.6, WOOD)
	k.box(0.45, 0.06, 0.45, x - 1.5, h + 0.55, -0.3, RED)
	for q: float in [-0.18, 0.18]:
		k.box(0.05, 0.45, 0.4, x - 1.5 + q, h + 0.12, -0.3, DARK)
	k.beam(Vector3(x1, h + 1.75, 0.95), Vector3(x, h + 1.6, 0.95), 0.03, WHITE)
	k.beam(Vector3(x - 0.04, h + 0.12, 0.95), Vector3(x - 0.04, h + 1.65, 0.95), 0.07, RAIL)
	for i in 5: # washing
		k.box(0.32, 0.5 - 0.08 * (i % 2), 0.03, x1 + 0.35 + i * 0.45, h + 1.17 + 0.08 * (i % 2), 0.95, [ORANGE, WHITE, BLUE, WHITE, RED][i])
	for i in 2:
		k.box(0.7, 0.5, 0.35, -x + 1.0 + i * 2.6, h * 2 - 0.55, -1.02, LIGHT, 0, 0, 0.05) # cold air
		_disc(k, 0.17, 0.03, -x + 1.0 + i * 2.6, h * 2 - 0.3, -1.2, DARK, 8)


## Where the fan of a generator turns, for this place.
static func fan_at(slot: String) -> Transform3D:
	var p: Array = places(slot)[0]
	return p[0] * Transform3D(Basis(Vector3.UP, 0.0), Vector3(-p[1].x / 2 + 1.35, 1.45, 1.02))


static func fan() -> Kit:
	var k := Kit.new()
	for i in 6:
		k.add(Kit.new().box(0.28, 0.72, 0.03, 0, 0.12, 0, YELLOW if i == 0 else RAIL, 0.5), Transform3D(Basis(Vector3.BACK, i * TAU / 6), Vector3.ZERO))
	_disc(k, 0.16, 0.12, 0, 0, 0, DARK, 8)
	return k


## A large diesel with a radiator, a dynamo and a pipe for the smoke.
static func _generator(k: Kit, s: Vector3, n: int) -> void:
	var x := s.x / 2 - 0.15
	var long := x * 2
	k.box(long, 0.3, 1.9, 0, 0, 0, DARK)
	for q: float in [-1.0, 1.0]:
		_hazard(k, -x, x, 0.3, q * 0.96, 0.12, 0.08)
	if n < 2:
		return
	var a := -x + 2.5 # the engine starts here, behind the radiator
	var b := a + long * 0.38
	k.box(b - a, 1.0, 1.25, (a + b) / 2, 0.42, 0, 0x4f7058, 0, 0, 0.12)
	k.wedge([a + 0.1, b - 0.1, -0.5, 0.5], 1.42, [a + 0.25, b - 0.25, -0.8, 0.8], 1.95, 0x5b7f64)
	if n < 3:
		return
	var many := int((b - a) / 0.62)
	for i in many:
		for q: float in [-1.0, 1.0]:
			var c := lerpf(a + 0.5, b - 0.5, float(i) / (many - 1))
			k.box(0.44, 0.34, 0.5, c, 1.9, q * 0.48, LIGHT, 0, 0, 0.08)
			k.box(0.1, 0.5, 0.1, c, 1.2, q * 0.7, BRASS)
	k.beam(Vector3(a, 2.38, 0), Vector3(b + 0.2, 2.38, 0), 0.3, RUST) # exhaust
	k.box(2.1, 2.3, 1.75, -x + 1.1, 0.3, 0, YELLOW, 0, 0, 0.1) # radiator
	for q: float in [-1.0, 1.0]:
		_disc(k, 0.92, 0.1, -x + 1.35, 1.45, q * 0.88, DARK, 12)
		_disc(k, 0.8, 0.06, -x + 1.35, 1.45, q * 0.92, BLACK, 12)
	k.tube(0.78, 1.7, b + 1.0, 1.2, 0, BLUE, 12) # dynamo
	for i in 4:
		k.tube(0.83, 0.12, b + 0.45 + i * 0.38, 1.2, 0, 0x335a62, 12)
	if n < 4:
		return
	_chimney(k, b - 0.4, 2.3, s, 0.24, RUST_LOW)
	k.tube(0.4, 1.7, (a + b) / 2, 2.85, -0.55, LIGHT, 8) # it makes the noise less
	k.beam(Vector3((a + b) / 2 + 0.8, 2.85, -0.55), Vector3(b - 0.4, 2.85, -0.8), 0.3, RUST_LOW)
	for q: float in [-1.0, 1.0]: # a grid before the fan
		for i in 5:
			k.box(0.04, 1.7, 0.04, -x + 0.65 + i * 0.35, 0.6, q * 1.13, DARK)
		k.box(1.7, 0.05, 0.05, -x + 1.35, 1.42, q * 1.14, DARK)
	# the box with the switches
	var c := x - 0.62
	k.box(1.0, 2.1, 1.1, c, 0.3, 0.1, LIGHT, 0, 0, 0.06)
	for i in 3:
		k.box(0.14, 0.14, 0.05, c - 0.28 + i * 0.28, 1.95, 0.68, [0x5fe07a, 0x5fe07a, 0xffb040][i], 0, 0, 0, 0.0)
		k.box(0.2, 0.24, 0.05, c - 0.28 + i * 0.28, 1.5, 0.68, BLACK)
	k.box(0.6, 0.3, 0.05, c, 0.95, 0.68, YELLOW)
	for i in 4: # cables
		k.beam(Vector3(b + 1.6, 0.9 + i * 0.1, 0.3 - i * 0.15), Vector3(c - 0.5, 0.45 + i * 0.12, 0.3 - i * 0.15), 0.09, BLACK if i % 2 else ORANGE)
	k.cyl(0.3, 0.3, 0.85, x - 0.4, 0.3, -0.75, RED, 8)


## Two tanks with stripes, one above the other, in a steel wall that holds what runs out.
static func _tanks(k: Kit, s: Vector3, n: int) -> void:
	var x := s.x / 2 - 0.12
	for q: float in [-1.0, 1.0]:
		k.box(x * 2, 0.55, 0.1, 0, 0, q * 1.12, LOW)
		k.box(0.1, 0.55, 2.3, q * x, 0, 0, LOW)
		_hazard(k, -x, x, 0.42, q * 1.15, 0.14, 0.1)
	for i in 4:
		var a := lerpf(-x + 0.9, x - 0.9, i / 3.0)
		k.box(0.24, 0.62, 1.9, a, 0, 0, DARK)
		for q: float in [-1.0, 1.0]:
			k.box(0.16, 2.5 if n > 1 else 1.6, 0.16, a, 0.3, q * 1.02, PRIMER if n < 3 else DARK)
	if n < 2:
		return
	var tank := func(l: float, r: float, a: float, y: float, z: float, c: int) -> void:
		var many := 7
		for i in many:
			k.tube(r, l / many, a - l / 2 + (i + 0.5) * l / many, y, z, c if i % 2 else CREAM, 12)
		for q: float in [-1.0, 1.0]:
			k.tube(r if q > 0 else r * 0.55, 0.35, a + q * (l / 2 + 0.17), y, z, c, 12, 0, 0, r * 0.55 if q > 0 else r)
			k.tube(r + 0.03, 0.12, a + q * l * 0.29, y, z, DARK, 12)
	tank.call(x * 2 - 1.4, 0.88, 0.0, 1.5, 0.0, RED)
	if n < 3:
		return
	tank.call(x * 2 - 3.4, 0.62, -0.7, 3.12, -0.3, ORANGE)
	for i in 3:
		k.box(0.2, 0.3, 1.5, lerpf(-x + 1.9, x - 3.0, i / 2.0), 2.3, -0.2, DARK)
	if n < 4:
		return
	# pipes with red wheels
	k.beam(Vector3(-x + 0.8, 0.75, 1.02), Vector3(x - 0.8, 0.75, 1.02), 0.14, YELLOW)
	for i in 4:
		var a := lerpf(-x + 1.6, x - 1.6, i / 3.0)
		k.beam(Vector3(a, 0.75, 1.02), Vector3(a, 1.1, 0.75), 0.12, YELLOW)
		_disc(k, 0.2, 0.05, a, 0.78, 1.17, RED, 8)
	k.beam(Vector3(x - 1.8, 1.0, 1.0), Vector3(x - 1.8, 3.1, 0.7), 0.12, YELLOW)
	k.beam(Vector3(x - 1.8, 3.1, 0.7), Vector3(x - 2.5, 3.15, -0.3), 0.12, YELLOW)
	# a way on the top, with a ladder
	k.box(2.3, 0.07, 1.0, x - 1.3, 2.55, 0.1, RAIL)
	k.rail(PackedVector3Array([Vector3(x - 2.4, 2.6, 0.6), Vector3(x - 0.2, 2.6, 0.6), Vector3(x - 0.2, 2.6, -0.4)]), 0.85, 1.1, YELLOW, 0.06)
	for q: float in [-0.18, 0.18]:
		k.beam(Vector3(x - 0.55 + q, 0.55, 1.08), Vector3(x - 0.55 + q, 3.3, 0.66), 0.05, RAIL)
	for i in 8:
		k.box(0.34, 0.04, 0.05, x - 0.55, 0.75 + i * 0.3, 1.05 - i * 0.045, RAIL)
	for q: float in [-1.0, 1.0]: # FUEL, to both sides
		k.box(2.2, 0.62, 0.05, -0.7, 1.35, q * 0.93, WHITE)
		_text(k, "FUEL", 0.42, RED, Transform3D(Basis(Vector3.UP, 0.0 if q > 0 else PI), Vector3(-0.7, 1.66, q * 0.97)))
	k.box(0.3, 0.7, 0.22, -x + 0.35, 0.6, 1.0, RED, 0, 0, 0.05) # against fire


static func _grenade(k: Kit, x: float, y: float, z: float, h: float, tip: int) -> void:
	k.cyl(0.13, 0.13, h * 0.5, x, y, z, BRASS, 6)
	k.cyl(0.12, 0.13, h * 0.25, x, y + h * 0.5, z, OLIVE, 6)
	k.cyl(0.02, 0.12, h * 0.25, x, y + h * 0.75, z, tip, 6)


## Shells behind thick walls. The roof is light: an explosion must go up.
static func _magazine(k: Kit, s: Vector3, n: int) -> void:
	var x := s.x / 2 - 0.08
	var wall := 0x8f8a7c
	k.box(x * 2, 0.12, 2.3, 0, 0, 0, DARK)
	k.wedge([-x, x, -1.22, -0.7], 0.0, [-x, x, -1.22, -0.92], 2.7, wall)
	if n < 2:
		return
	for q: float in [-1.0, 0.0, 1.0]:
		var w := 0.32
		k.wedge([q * (x - w) - w, q * (x - w) + w, -1.1, 1.2], 0.0, [q * (x - w) - w * 0.7, q * (x - w) + w * 0.7, -1.1, 0.95], 2.7, wall)
		_hazard(k, q * (x - w) - 0.3, q * (x - w) + 0.3, 0.2, 1.2, 0.3, 0.06)
	for i in 7:
		k.box(0.05, 2.5, 0.06, -x + 1.0 + i * (x * 2 - 2.0) / 6, 0.1, -1.22, 0x77735f)
	if n < 3:
		return
	k.box(x * 2, 0.1, 2.3, 0, 2.9, 0, OLIVE, 0, 0.0)
	k.box(x * 2 + 0.04, 0.14, 0.08, 0, 2.86, 1.16, YELLOW)
	for q: float in [-1.0, 1.0]:
		for i in 4:
			k.box(0.1, 0.25, 0.1, q * (0.7 + i * (x - 1.4) / 3), 2.68, 0.85, DARK)
		k.box(x - 0.8, 0.07, 1.1, q * x / 2, 0.62, -0.1, LOW) # racks
		k.box(x - 0.8, 0.07, 0.9, q * x / 2, 1.62, -0.3, LOW)
	if n < 4:
		return
	var many := int((x - 1.0) / 0.32)
	for q: float in [-1.0, 1.0]:
		for i in many:
			var a := q * (0.68 + i * 0.32)
			_grenade(k, a, 0.69, 0.25, 0.86, RED if q > 0 else YELLOW)
			if i % 2 == 0:
				_grenade(k, a, 0.69, -0.12, 0.86, RED)
			if (i + int(q)) % 3:
				_grenade(k, a, 1.69, 0.0, 0.86, RED if q < 0 else YELLOW)
			k.tube(0.13, 0.7, a, 0.28, 0.0, OLIVE, 6, 0, PI / 2)
	k.box(x * 2 - 1.0, 0.09, 0.09, 0, 1.0, 0.45, RAIL)
	# a rail with a hook brings the shells out
	k.box(x * 2 - 0.4, 0.16, 0.12, 0, 3.05, 0.75, YELLOW)
	k.box(0.5, 0.34, 0.34, -x * 0.35, 3.2, 0.75, DARK, 0, 0, 0.05)
	k.beam(Vector3(-x * 0.35, 3.1, 1.12), Vector3(-x * 0.35, 1.9, 1.12), 0.05, BLACK)
	k.tube(0.16, 0.9, -x * 0.35, 1.75, 1.05, OLIVE, 7, 0, 0, 0.03)
	for i in 6: # bags with sand on the roof
		k.box(0.75, 0.24, 0.45, -x + 0.8 + i * 0.8, 3.0, -0.75, 0x9c8c68, 0.06 * (i % 3), 0, 0.08)
		if i < 5:
			k.box(0.75, 0.24, 0.45, -x + 1.2 + i * 0.8, 3.24, -0.77, 0x8f8060, 0.05, 0, 0.08)
	for q: float in [-1.0, 1.0]: # a sign that everybody understands
		k.add(Kit.new().box(0.62, 0.62, 0.05, 0, -0.31, 0, YELLOW), Transform3D(Basis(Vector3.BACK, PI / 4), Vector3(q * (x - 0.32), 1.75, 1.13)))
		k.box(0.1, 0.34, 0.07, q * (x - 0.32), 1.68, 1.14, BLACK)
		k.box(0.1, 0.09, 0.07, q * (x - 0.32), 1.52, 1.14, BLACK)
	_text(k, "SHELLS", 0.42, CREAM, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.7, -1.27)))


## A shed with an open front: benches, a lathe, an engine on a hook.
static func _workshop(k: Kit, s: Vector3, n: int) -> void:
	var x := s.x / 2 - 0.1
	k.box(x * 2, 0.1, 2.3, 0, 0, 0, 0x5a5148)
	_frame(k, -x, x, -1.08, 1.08, 2.9, 0.16, PRIMER if n < 3 else DARK, 4)
	if n < 2:
		return
	k.box(x * 2, 2.6, 0.08, 0, 0.1, -1.12, 0x4f6a5a)
	for i in int(x * 2 / 0.6):
		k.box(0.2, 2.5, 0.05, -x + 0.3 + i * 0.6, 0.15, -1.17, 0x44604f)
	if n < 3:
		return
	for i in int(x * 2 / 0.8): # a roof of tin, in two colours
		var w := x * 2 / int(x * 2 / 0.8)
		k.add(Kit.new().box(w, 0.07, 2.36, 0, 0, 0, ORANGE if i % 2 else CREAM), Transform3D(Basis(Vector3.RIGHT, -0.13), Vector3(-x + (i + 0.5) * w, 3.1, 0)))
	k.box(x * 0.95, 0.1, 0.75, -x / 2 - 0.1, 0.95, -0.65, WOOD) # bench
	for i in 3:
		k.box(0.1, 0.9, 0.65, -x + 0.3 + i * x * 0.44, 0.1, -0.65, DARK)
	if n < 4:
		return
	k.box(x * 0.9, 0.9, 0.04, -x / 2 - 0.1, 1.45, -1.05, CREAM) # tools on the wall
	for i in 8:
		k.box(0.09 + 0.05 * (i % 3), 0.35 + 0.1 * (i % 4), 0.05, -x + 0.55 + i * x * 0.1, 1.6, -1.01, [RED, RAIL, YELLOW, DARK][i % 4], 0, 0.1 * (i % 3 - 1))
	k.box(0.4, 0.28, 0.3, -x + 0.9, 1.05, -0.5, RED, 0.2, 0, 0.04)
	k.box(0.3, 0.32, 0.3, -x * 0.35, 1.05, -0.5, BLUE, 0, 0, 0.05) # vice
	k.tube(0.16, 0.8, -x * 0.65, 1.2, -0.55, RAIL, 8)
	k.box(1.0, 1.15, 0.6, -x + 0.75, 0.1, 0.1, RED, 0, 0, 0.04) # drawers
	for i in 4:
		k.box(0.86, 0.04, 0.04, -x + 0.75, 0.32 + i * 0.25, 0.42, RAIL)
	# lathe
	k.box(2.0, 0.7, 0.7, x - 1.5, 0.1, -0.6, 0x3f6f58, 0, 0, 0.06)
	k.box(0.6, 0.6, 0.62, x - 2.2, 0.8, -0.6, 0x4a7f66, 0, 0, 0.08)
	k.tube(0.13, 1.1, x - 1.4, 1.1, -0.6, RAIL, 8)
	k.tube(0.26, 0.14, x - 1.85, 1.1, -0.6, DARK, 8)
	k.box(0.3, 0.5, 0.5, x - 0.7, 0.8, -0.6, 0x4a7f66, 0, 0, 0.05)
	# an engine hangs on a hook
	k.box(x * 1.7, 0.18, 0.14, 0, 2.62, 0.35, YELLOW)
	k.box(0.4, 0.3, 0.3, 0.5, 2.4, 0.35, DARK)
	k.beam(Vector3(0.5, 2.4, 0.35), Vector3(0.5, 1.7, 0.35), 0.05, BLACK)
	k.tube(0.3, 1.3, 0.5, 1.4, 0.35, RAIL, 9)
	k.tube(0.36, 0.2, 0.05, 1.4, 0.35, ORANGE, 9)
	k.tube(0.32, 0.25, 1.25, 1.4, 0.35, BLACK, 9, 0, 0, 0.2)
	k.box(1.5, 0.35, 0.7, 0.5, 0.1, 0.4, LOW)
	for i in 3: # lamps
		k.box(1.0, 0.07, 0.24, lerpf(-x + 1.2, x - 1.2, i / 2.0), 2.72, -0.2, WARM, 0, 0, 0, 0.0)
	k.cyl(0.13, 0.13, 1.2, x - 0.3, 0.1, 0.75, BLUE, 7)
	k.cyl(0.13, 0.13, 1.2, x - 0.6, 0.1, 0.78, RED, 7)
	_text(k, "WORKSHOP", 0.34, WHITE, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 2.0, -1.21)))


static func _track(k: Kit, x: float, y: float, z: float, r: float) -> void: # a rolled track of a tank
	for i in 10:
		var a := i * TAU / 10
		k.add(Kit.new().box(r * 0.62, 0.1, 0.5, 0, -0.05, 0, LOW if i % 2 else DARK), Transform3D(Basis(Vector3.BACK, a + PI / 2), Vector3(x + cos(a) * r, y + r + sin(a) * r, z)))


## High racks: tracks, wheels, boxes, and the blades of a rotor on the top.
static func _stores(k: Kit, s: Vector3, n: int) -> void:
	var x := s.x / 2 - 0.1
	var posts := 5
	for q: float in [-1.0, 1.0]:
		for i in posts:
			k.box(0.14, 3.2, 0.14, lerpf(-x + 0.07, x - 0.07, float(i) / (posts - 1)), 0, q * 1.05, BLUE if n > 2 else PRIMER)
	for y: float in [0.14, 1.6]:
		for q: float in [-1.0, 1.0]:
			k.box(x * 2, 0.16, 0.1, 0, y, q * 1.05, ORANGE if n > 1 else PRIMER)
	if n < 2:
		return
	for y: float in [0.3, 1.76]:
		k.box(x * 2 - 0.2, 0.06, 2.0, 0, y, 0, WOOD)
	k.box(x * 2, 0.16, 0.1, 0, 3.1, 1.05, ORANGE)
	k.box(x * 2, 0.16, 0.1, 0, 3.1, -1.05, ORANGE)
	if n < 3:
		return
	var cell := x * 2 / (posts - 1)
	var c := func(i: int) -> float: return -x + (i + 0.5) * cell
	for q: float in [-0.6, 0.05, 0.7]:
		_track(k, c.call(0), 0.36, q, 0.52)
	for i in 3:
		for j in 2:
			_disc(k, 0.48, 0.3, c.call(1) - 0.55 + j * 1.05, 0.85, -0.7 + i * 0.62, 0x202427, 10)
			_disc(k, 0.22, 0.34, c.call(1) - 0.55 + j * 1.05, 0.85, -0.7 + i * 0.62, OLIVE, 8)
	_crate(k, 1.1, c.call(2), 0.36, 0.3, OLIVE, 0.1)
	_crate(k, 0.8, c.call(2) - 0.3, 0.36, -0.65, WOOD)
	k.box(1.7, 0.75, 1.1, c.call(3), 0.36, 0.1, OLIVE, 0, 0, 0.1) # a spare engine in its box
	k.box(1.2, 0.3, 0.8, c.call(3), 1.1, 0.1, DARK, 0, 0, 0.08)
	if n < 4:
		return
	for i in 6: # cans
		k.box(0.2, 0.5, 0.36, c.call(0) - 0.75 + i * 0.28, 1.82, 0.6, RED if i % 3 == 0 else OLIVE, 0, 0, 0.05)
		k.box(0.2, 0.5, 0.36, c.call(0) - 0.75 + i * 0.28, 1.82, -0.6, OLIVE, 0, 0, 0.05)
	_crate(k, 0.95, c.call(1) - 0.4, 1.82, 0.35, WOOD, 0.1)
	_crate(k, 0.7, c.call(1) + 0.5, 1.82, 0.5, BLUE, -0.2)
	_crate(k, 0.9, c.call(1) + 0.3, 1.82, -0.6, 0x7a5a3c)
	k.tube(0.42, cell * 0.8, c.call(2), 2.25, 0.0, LIGHT, 9) # an engine of a plane
	k.tube(0.46, 0.18, c.call(2) - cell * 0.36, 2.25, 0.0, ORANGE, 9)
	for i in 3:
		for j in 2:
			k.tube(0.12, 1.5, c.call(3), 1.95 + j * 0.27, 0.2 + i * 0.28, OLIVE, 6, 0, 0, 0.04)
	# spare blades of a rotor, tied on the top
	for i in 4:
		k.box(x * 1.86, 0.07, 0.3, 0.1 * i, 3.34 + 0.12 * i, 0.55 - i * 0.36, DARK if i % 2 else GREY, 0.015 * (i - 1))
		k.box(0.5, 0.08, 0.31, 0.1 * i + x * 0.8, 3.34 + 0.12 * i, 0.55 - i * 0.36, ORANGE, 0.015 * (i - 1))
	for i in 3:
		k.box(0.12, 0.62, 1.7, (i - 1) * x * 0.6, 3.26, 0, WOOD)
	_track(k, x - 0.95, 3.26, 0.0, 0.42)
	k.box(cell * 0.7, 0.5, 0.05, c.call(1), 2.62, 1.1, YELLOW)
	_text(k, "PARTS", 0.3, BLACK, Transform3D(Basis(), Vector3(c.call(1), 2.87, 1.14)))
	_text(k, "PARTS", 0.3, YELLOW, Transform3D(Basis(Vector3.UP, PI), Vector3(c.call(1), 1.68, -1.13)))


## A furnace. Its mouth glows, and hot steel runs into the forms.
static func _smelter(k: Kit, s: Vector3, n: int) -> void:
	var x := s.x / 2 - 0.1
	var a := -x * 0.42 # the middle of the furnace
	k.box(x * 2, 0.16, 2.3, 0, 0, 0, 0x4a4440)
	k.cyl(1.0, 1.1, 0.9 if n < 2 else 1.5, a, 0.16, -0.05, 0x7d5a48, 12)
	if n < 2:
		return
	k.cyl(0.62, 1.0, 0.9, a, 1.66, -0.05, 0x6f5142, 12)
	for y: float in [0.3, 1.0, 1.6]:
		k.cyl(1.1 if y > 0.5 else 1.14, 1.1 if y > 0.5 else 1.14, 0.12, a, y, -0.05, DARK, 12)
	if n < 3:
		return
	k.cyl(0.7, 0.62, 0.3, a, 2.56, -0.05, DARK, 12)
	_chimney(k, a - 0.1, 2.8, s, 0.32, RUST_LOW)
	k.beam(Vector3(a, 2.8, -0.05), Vector3(a - 0.1, 3.3, -0.75), 0.4, RUST_LOW)
	_hazard(k, -x, x, 0.02, 1.13, 0.14, 0.08)
	k.box(2.0, 0.5, 1.2, x - 1.3, 0.16, -0.4, 0x5a524c) # the table with the forms
	if n < 4:
		return
	k.box(0.95, 0.95, 0.24, a, 0.45, 0.98, DARK, 0, 0, 0.06)
	k.box(0.66, 0.66, 0.14, a, 0.58, 1.06, 0xffa040, 0, 0, 0, 0.0)
	k.box(0.4, 0.3, 0.15, a, 0.62, 1.07, 0xffe0a0, 0, 0, 0, 0.0)
	k.box(0.6, 0.05, 0.5, a, 1.72, 0.92, HOT, 0, 0, 0, 0.0) # hot rim
	# the channel, the ladle, the forms
	k.beam(Vector3(a + 0.95, 1.12, -0.2), Vector3(x - 2.4, 0.84, -0.4), 0.34, DARK)
	k.beam(Vector3(a + 0.95, 1.27, -0.2), Vector3(x - 2.4, 0.99, -0.4), 0.16, HOT, 0.0)
	for i in 4:
		for j in 2:
			k.box(0.36, 0.13, 0.42, x - 2.0 + i * 0.46, 0.66, -0.68 + j * 0.55, [HOT, HOT, 0xc8481c, 0x7a3a28][i], 0, 0, 0, [0.0, 0.0, 0.0, 1.0][i])
	for i in 6: # new steel
		k.box(0.62, 0.15, 0.26, x - 0.75 - 0.7 * (i % 2), 0.16 + 0.16 * (i / 2), 0.7, RAIL, 0.04 * i, 0, 0.03)
	# scrap that waits, and the hook for it
	for i in 14:
		k.box(0.3 + 0.5 * _r(i, 31), 0.09, 0.3, -x + 0.3 + _r(i, 32) * 1.1, 0.16 + 0.55 * _r(i, 33), (_r(i, 34) - 0.5) * 1.3, [RUST, STREAK, LOW, BLUE, YELLOW][i % 5], i, (_r(i, 35) - 0.5) * 0.9)
	k.box(0.08, 0.85, 1.7, -x + 0.05, 0.16, 0, LOW)
	k.box(0.08, 0.85, 1.7, -x + 1.55, 0.16, 0, LOW)
	for e: float in [-x + 0.2, x - 0.2]:
		k.box(0.16, 3.7, 0.16, e, 0.1, 0.3, YELLOW)
	k.box(x * 2 - 0.2, 0.22, 0.18, 0, 3.7, 0.3, YELLOW)
	k.box(0.5, 0.35, 0.4, a + 1.7, 3.4, 0.3, DARK)
	k.beam(Vector3(a + 1.7, 3.4, 0.3), Vector3(a + 1.7, 2.5, 0.3), 0.05, BLACK)
	k.cyl(0.42, 0.32, 0.6, a + 1.7, 1.95, 0.3, DARK, 9)
	k.cyl(0.34, 0.34, 0.04, a + 1.7, 2.52, 0.3, HOT, 9, 0.0)
	k.box(1.1, 1.5, 0.06, a + 1.75, 0.16, 1.05, LIGHT, 0.1) # a wall against the heat
	k.box(0.4, 0.24, 0.07, a + 1.75, 1.2, 1.07, 0x7fe6dc, 0.1, 0, 0, 0.5)


# ---------- mounts and guns ----------

static func _mount_ring(k: Kit, s: Vector3) -> void:
	var r := minf(s.x, s.z) / 2
	k.cyl(r - 0.12, r, 0.3, 0, 0, 0, DARK, 12)
	if s.x > 5.0:
		k.box(s.x, 0.12, s.z, 0, 0, 0, LOW)
		for q: float in [-1.0, 1.0]:
			_hazard(k, -s.x / 2, s.x / 2, 0.02, q * (s.z / 2 - 0.03), 0.12, 0.05)


static func _empty_mount(k: Kit, s: Vector3, at: Transform3D) -> void:
	var gun := s.x > 7.5
	var r := 3.4 if gun else minf(s.x, s.z) / 2 - 0.25
	var y := 0.3
	if gun:
		k.cyl(3.7, 3.9, 0.35, 0, 0, 0, DARK, 16)
		k.cyl(3.0, 3.0, 0.04, 0, 0.35, 0, LOW, 16)
		y = 0.35
	for i in 16 if gun else 10: # bolts all round
		var a := i * TAU / (16 if gun else 10)
		k.cyl(0.07, 0.07, 0.14, cos(a) * (r - 0.1), y, sin(a) * (r - 0.1), RAIL, 5)
		k.box(0.3, 0.03, 0.16, cos(a) * (r - 0.4), y, sin(a) * (r - 0.4), YELLOW if i % 2 else BLACK, -a)
	k.cyl(0.3, 0.3, 0.08, 0, y, r * 0.55, BLACK, 8)
	for i in 4: # cables come out of the deck
		k.box(0.07, 0.07, 0.5, -0.2 + i * 0.13, y + 0.02, r * 0.55 + 0.15, [ORANGE, BLACK, BLUE, BLACK][i], 0.4 * (i - 1))
	# readable from the side where the player stands
	var up := at.basis.inverse() * (Vector3.RIGHT if gun else Vector3(0, 0, -signf(at.origin.z)) if at.origin.y < 14.0 else Vector3(0, 0, signf(at.origin.z)))
	var right := up.cross(Vector3.UP)
	_text(k, "FREE", 1.1 if gun else 0.46, CREAM, Transform3D(Basis(right, up, Vector3.UP), Vector3(0, y + (0.05 if gun else 0.01), 0)))


static func _junk_mount(k: Kit, s: Vector3, half: bool) -> void:
	var r := minf(s.x, s.z) / 2 - 0.2
	var t := Kit.new()
	t.seed_n = 31
	for i in 7 if half else 16:
		t.box(0.3 + _r(i, 41) * r * 0.7, 0.08, 0.25 + _r(i, 42) * 0.4, (_r(i, 43) - 0.5) * r * 1.3, 0.3 + _r(i, 44) * 0.7, (_r(i, 45) - 0.5) * r * 1.3, [RUST, STREAK, LOW, RUST_LOW, 0x4d5558][i % 5], i, (_r(i, 46) - 0.5) * 1.2)
	if not half:
		t.cyl(r * 0.45, r * 0.6, 0.8, 0, 0.3, 0, RUST_LOW, 9)
		t.tube(0.13, r * 1.7, r * 0.1, 1.15, 0.1, BLACK, 7, -0.3, 0.6)
	_fit(t, s)
	k.add(t, Transform3D())


static func _locked_mount(k: Kit, s: Vector3, half: bool) -> void:
	var r := minf(s.x, s.z) / 2 - 0.25
	k.wedge([-r, r, -r, r], 0.3, [-r * 0.6, r * 0.7, -r * 0.7, r * 0.6], 1.9, 0x6f7a5a) # something under a cloth
	if half:
		return
	for q: float in [-1.0, 1.0]:
		for i in 9:
			var f := (i + 0.5) / 9.0
			k.box(0.2, 0.09, 0.09, lerpf(-r * 0.7, r * 0.7, f), 1.9, q * lerpf(-r * 0.6, r * 0.6, f), RAIL, -q * 0.75)
	k.box(0.3, 0.3, 0.3, 0, 1.94, 0, BRASS, 0, 0, 0.05)


## Height of the foot of the turret over the deck.
static func foot_of(item: String) -> float:
	return AimRules.DECK_GUNS[item].at.y - BARREL[item] - ShipSlots.AT.bow_gun.box[1]


static func _gun_foot(k: Kit, item: String, n: int) -> void:
	var y := foot_of(item)
	k.cyl(3.7, 3.9, 0.35, 0, 0, 0, DARK, 16)
	if item == "heavy_gun":
		k.cyl(3.15, 3.5, (y - 0.35) * (0.5 if n < 2 else 1.0), 0, 0.35, 0, LOW if n > 3 else PRIMER, 16)
		if n < 2:
			return
		for i in 16: # plates around the high foot
			var a := (i + 0.5) * TAU / 16
			k.add(Kit.new().box(0.95, y - 0.7, 0.14, 0, 0, 0, NAVY if i % 2 else 0x66727a, 0, 0, 0.04), Transform3D(Basis(Vector3.UP, PI / 2 - a), Vector3(cos(a) * 3.36, 0.42, sin(a) * 3.36)) * Transform3D(Basis(Vector3.RIGHT, -0.13), Vector3.ZERO))
		k.cyl(3.0, 3.0, 0.1, 0, y - 0.1, 0, BLACK, 16)
		if n > 2 and n < 4: # the turret without barrels
			k.loft([Kit.rect(-3.3, 2.9, -2.7, 2.7, y), Kit.rect(-3.3, 2.9, -2.7, 2.7, y + 1.2)], [Kit.hex(PRIMER)], Kit.hex(BLACK))
		if n < 4:
			return
		for q: float in [-1.0, 1.0]: # doors for the shells
			k.box(1.0, 1.4, 0.14, -1.2, 0.4, q * 3.3, YELLOW, q * 0.35)
			k.box(0.8, 1.2, 0.16, -1.2, 0.5, q * 3.32, DARK, q * 0.35)
			for i in 5:
				k.cyl(0.13, 0.13, 0.8, 0.2 + i * 0.32, 0.36, q * (3.66 - i * 0.12), BRASS if i % 2 else OLIVE, 6)
	else:
		k.cyl(2.0, 2.2, 0.2, 0, 0.35, 0, LOW, 12)
		if n < 2:
			return
		k.cyl(0.55, 0.9, y - 0.5, 0, 0.5, 0, 0x5b6a58, 9)
		if n < 4:
			return
		for i in 13: # a low wall of sand bags, open at the back
			var a := -2.35 + i * 4.7 / 12
			k.box(0.8, 0.26, 0.42, cos(a) * 3.3, 0.35, sin(a) * 3.3, 0x9c8c68, PI / 2 - a, 0, 0.08)
			if i % 3 != 1:
				k.box(0.75, 0.24, 0.4, cos(a + 0.18) * 3.3, 0.6, sin(a + 0.18) * 3.3, 0x8f8060, PI / 2 - a - 0.18, 0, 0.08)
		for q: float in [-1.0, 1.0]:
			k.box(1.0, 0.45, 0.55, -2.2, 0.35, q * 1.7, OLIVE, q * 0.5, 0, 0.05)
			for i in 4:
				k.tube(0.08, 0.7, -2.2, 0.86, q * 1.7 - 0.2 + i * 0.13, BRASS, 6, 0, q * 0.5)


## The turret of a deck gun, around its axis. It looks along +x.
static func gun_head(item: String) -> Kit:
	var t := Kit.new()
	var y: float = BARREL[item]
	if item == "light_gun": # old, open, with a shield
		t.cyl(1.0, 1.1, 0.25, 0, 0, 0, DARK, 10)
		for q: float in [-1.0, 1.0]:
			t.wedge([-0.6, 0.6, q * 0.42 - 0.08, q * 0.42 + 0.08], 0.25, [-0.25, 0.35, q * 0.42 - 0.08, q * 0.42 + 0.08], y + 0.25, 0x5b6a58)
			t.box(0.09, 1.75, 0.95, 1.15, 0.35, q * 0.82, 0x6b7a62, 0, 0.12) # the shield, in two halves
			t.box(0.1, 0.12, 0.5, 1.12, 1.35, q * 0.75, BLACK, 0, 0.12)
			t.box(0.07, 1.3, 0.7, 0.95, 0.4, q * 1.45, 0x6b7a62, q * 0.7, 0.12)
			t.box(0.4, 0.08, 0.4, -0.75, 0.55, q * 0.95, DARK) # seats
			t.box(0.08, 0.45, 0.4, -0.95, 0.6, q * 0.95, DARK)
			t.beam(Vector3(-0.7, 0.25, q * 0.5), Vector3(-0.7, 0.55, q * 0.95), 0.08, DARK)
			t.add(Kit.new().cyl(0.26, 0.26, 0.05, 0, 0, 0, YELLOW, 8), Transform3D(Basis(Vector3(0, 0, 1), PI / 2 + 0.3), Vector3(-0.2, y - 0.15, q * 0.8)))
		t.box(0.09, 0.4, 0.75, 1.2, 0.35, 0, 0x6b7a62, 0, 0.12)
		t.box(1.5, 0.42, 0.42, -0.2, y - 0.21, 0, DARK, 0, 0, 0.06)
		t.tube(0.17, 2.0, 1.4, y, 0, 0x4b5553, 8)
		t.tube(0.1, 3.4, 3.8, y, 0, BLACK, 8)
		t.tube(0.15, 0.4, 5.4, y, 0, DARK, 8)
		t.tube(0.07, 2.1, 1.2, y + 0.27, 0, RAIL, 6)
		t.box(0.5, 0.16, 0.16, -0.3, y + 0.25, 0.3, BRASS)
		t.box(0.4, 0.5, 0.06, 1.17, 1.5, 0.75, RUST, PI / 2, 0.12) # a patch
		return t
	t.cyl(2.95, 3.0, 0.2, 0, 0, 0, BLACK, 16)
	var foot := [Vector2(3.0, -1.7), Vector2(3.0, 1.7), Vector2(1.5, 2.9), Vector2(-3.0, 2.9), Vector2(-3.7, 2.0), Vector2(-3.7, -2.0), Vector2(-3.0, -2.9), Vector2(1.5, -2.9)]
	var ring := func(h: float, k: float, dx: float) -> PackedVector3Array:
		var p := PackedVector3Array()
		for v: Vector2 in foot:
			p.append(Vector3(v.x * k + dx, h, v.y * k))
		return p
	t.loft([ring.call(0.2, 0.96, 0.0), ring.call(0.9, 1.0, 0.0), ring.call(2.25, 0.88, -0.25), ring.call(2.75, 0.68, -0.6)], [Kit.hex(LOW), Kit.hex(LIGHT), Kit.hex(GREY)], Kit.hex(ORANGE))
	for q: float in [-1.0, 1.0]: # extra plates, bolted on
		t.box(2.0, 1.15, 0.16, -1.9, 0.75, q * 2.82, NAVY, 0, 0, 0.05)
		t.box(1.9, 1.0, 0.16, 0.4, 0.82, q * 2.8, 0x66727a, 0, 0, 0.05)
		for i in 5:
			t.box(0.12, 0.12, 0.1, -2.7 + i * 0.95, 0.95 + 0.7 * (i % 2), q * 2.92, RAIL)
		t.box(0.7, 0.45, 0.8, -0.9, 1.75, q * 2.75, DARK, 0, 0, 0.1) # it measures the distance
		t.box(0.08, 0.28, 0.5, -0.53, 1.84, q * 2.8, 0x7fe6dc, 0, 0, 0, 0.5)
		t.box(0.9, 1.5, 1.15, 2.75, y - 0.75, q * 0.95, DARK, 0, 0, 0.18)
		t.tube(0.34, 8.9, 7.1, y, q * 0.95, BLACK, 9)
		t.tube(0.54, 2.7, 4.2, y, q * 0.95, DARK, 9)
		t.tube(0.45, 1.0, 7.6, y, q * 0.95, LOW, 9)
		t.tube(0.5, 1.0, 11.9, y, q * 0.95, DARK, 9)
		t.tube(0.52, 0.16, 10.7, y, q * 0.95, ORANGE, 9)
		t.beam(Vector3(-3.3, 2.5, q * 0.9), Vector3(-3.5, 4.6, q * 0.9), 0.06, BLACK)
	t.box(1.0, 0.5, 1.2, -1.7, 2.7, 0.8, DARK, 0, 0, 0.1)
	t.box(0.9, 0.9, 0.9, 0.0, 2.6, -0.9, LIGHT, 0, 0, 0.1)
	t.box(0.1, 0.35, 0.6, 0.46, 2.9, -0.9, 0x7fe6dc, 0, 0, 0, 0.5)
	t.box(0.12, 1.4, 1.1, -3.72, 0.35, 0, DARK)
	for i in 4:
		t.box(0.1, 0.06, 0.5, -3.75, 0.5 + i * 0.42, 1.4, RAIL)
	return t


static func _flak_foot(k: Kit, s: Vector3, n: int) -> void:
	k.cyl(0.95 if n > 1 else 1.15, 1.25, 0.85 if n > 1 else 0.3, 0, 0.3, 0, LOW if n > 2 else PRIMER, 10)
	if n < 3:
		return
	if n < 4:
		k.box(1.2, 0.8, 1.3, 0, 1.15, 0, PRIMER, 0, 0, 0.1)
		return
	# boxes with belts, and a low shield at the outside
	for q: float in [-1.0, 1.0]:
		k.box(0.65, 0.42, 0.45, -1.1, 0.3, q * 1.0, OLIVE, q * 0.7, 0, 0.05)
		k.box(0.67, 0.08, 0.47, -1.1, 0.55, q * 1.0, YELLOW, q * 0.7)
	if s.x > 5.0:
		for q: float in [-1.0, 1.0]:
			for i in 2:
				k.box(1.2, 0.5, 0.7, q * 2.5, 0.12 + i * 0.52, -0.5, OLIVE, 0.05 * i, 0, 0.05)
			k.box(0.9, 0.5, 0.6, q * 2.6, 0.12, 0.7, WOOD, 0.2 * q)
			for i in 5:
				k.cyl(0.06, 0.07, 0.62, q * 2.2 + i * 0.16, 0.62, 0.7, BRASS, 5)


## The part of the anti-air gun that turns: two pairs of barrels that look up, a radar, a shield.
static func flak_head() -> Kit:
	var k := Kit.new()
	k.cyl(0.85, 0.95, 0.2, 0, 0, 0, DARK, 10)
	for q: float in [-1.0, 1.0]:
		k.box(1.3, 1.05, 0.24, -0.05, 0.2, q * 0.72, LIGHT, 0, 0, 0.12)
		k.cyl(0.36, 0.36, 0.3, -0.2, 0.85, q * 1.0, OLIVE, 8) # drum
		for e: float in [-0.12, 0.12]:
			var a := Vector3(0.1, 0.78, q * 0.42 + e)
			var b := Vector3(FLAK_MUZZLE.x, FLAK_MUZZLE.y, q * 0.42 + e)
			k.beam(a, b, 0.11, BLACK)
			k.beam(a.lerp(b, 0.86), b + (b - a) * 0.04, 0.18, DARK)
	k.box(1.2, 0.5, 1.1, -0.1, 0.5, 0, DARK, 0, 0.36, 0.08)
	k.cyl(0.42, 0.5, 0.7, -0.75, 0.75, 0, WHITE, 9)
	k.ball(0.43, -0.75, 1.45, 0, WHITE, 9)
	k.box(0.12, 0.16, 0.5, -0.36, 1.05, 0, 0x7fe6dc, 0, 0, 0, 0.5)
	k.box(1.32, 0.14, 0.26, -0.05, 1.26, 0.72, ORANGE)
	k.box(1.32, 0.14, 0.26, -0.05, 1.26, -0.72, ORANGE)
	return k


## Tubes for cruise missiles in an old container. The lid of the first one is a part that moves.
static func _launcher(k: Kit, s: Vector3, n: int) -> void:
	var long := minf(s.x - 0.2, 6.8)
	var many := 4 if s.x > 5.0 else 2
	var y := 0.3
	k.box(long, 0.25, 2.5, 0, y, 0, DARK)
	if n < 2:
		_frame(k, -long / 2, long / 2, -1.1, 1.1, 1.5, 0.14, PRIMER, 3)
		return
	k.box(long, 1.05, 2.5, 0, y + 0.25, 0, OLIVE, 0, 0, 0.08)
	if n < 3:
		return
	for i in int(long / 0.7):
		for q: float in [-1.0, 1.0]:
			k.box(0.18, 0.85, 0.07, -long / 2 + 0.4 + i * 0.7, y + 0.33, q * 1.26, OLIVE_LOW)
	for i in many:
		for j in 2:
			var c := cell(s, i, j)
			k.box(1.28, 0.1, 1.05, c.x, c.y - 0.08, c.z, BLACK)
			for q: float in [-1.0, 1.0]: # the edge of the tube
				k.box(1.34, 0.12, 0.08, c.x, c.y - 0.05, c.z + q * 0.52, DARK)
				k.box(0.08, 0.12, 1.1, c.x + q * 0.64, c.y - 0.05, c.z, DARK)
			if n > 3 and (i > 0 or j > 0):
				k.add(lid(), Transform3D(Basis(), c + Vector3(-0.62, 0.06, 0)))
	if n < 4:
		return
	k.box(0.35, 0.7, 0.7, long / 2 - 0.05, y + 0.3, 0.5, YELLOW, 0, 0, 0.05)
	k.box(0.06, 0.14, 0.14, long / 2 + 0.14, y + 0.7, 0.5, 0x5fe07a, 0, 0, 0, 0.0)
	for q: float in [-1.0, 1.0]:
		k.box(minf(2.2, long * 0.7), 0.5, 0.05, 0, y + 0.55, q * 1.31, WHITE)
		_text(k, "07", 0.4, RED, Transform3D(Basis(Vector3.UP, 0.0 if q > 0 else PI), Vector3(0, y + 0.8, q * 1.35)))
	if s.x > 5.0: # a small crane that loads it
		k.cyl(0.14, 0.18, 2.2, -long / 2 + 0.2, y, -1.0, YELLOW, 7)
		k.beam(Vector3(-long / 2 + 0.2, 2.45, -1.0), Vector3(-0.8, 3.1, -0.7), 0.16, YELLOW)
		k.beam(Vector3(-0.8, 3.1, -0.7), Vector3(-0.8, 2.5, -0.7), 0.04, BLACK)


## The top of a missile tube, in its box.
static func cell(s: Vector3, i: int, j: int) -> Vector3:
	var many := 4 if s.x > 5.0 else 2
	return Vector3((i - (many - 1) / 2.0) * 1.5, 1.68, -0.6 + j * 1.2)


## The lid of a missile tube. Its hinge is at 0.
static func lid() -> Kit:
	return Kit.new().box(1.26, 0.1, 1.02, 0.62, 0, 0, ORANGE, 0, 0, 0.03).box(0.5, 0.05, 0.1, 0.62, 0.1, 0, DARK)


## Tubes for torpedoes. fwd: 1 when +x of this place looks to the bow
static func _tubes(k: Kit, s: Vector3, n: int, fwd: float) -> void:
	var long := minf(s.x - 0.12, 5.6)
	var t := Kit.new()
	t.cyl(1.0, 1.2, 0.35, 0, 0.3, 0, DARK, 10)
	t.box(long * 0.66, 0.2, 1.9, 0, 0.62, 0, PRIMER if n < 3 else LOW)
	if n > 1:
		for i in 3:
			var z := -0.72 + i * 0.72
			var up := 1.18
			if i == 2 and n < 3:
				continue
			t.tube(0.33, long * 0.86, -long * 0.05, up, z, LIGHT if n > 2 else PRIMER, 10)
			if n > 3:
				for e: float in [-0.36, -0.05, 0.3]:
					t.tube(0.37, 0.12, long * e, up, z, DARK, 10)
				t.tube(0.27, 0.04, long * 0.39, up, z, BLACK, 10)
				t.tube(0.25, 0.3, long * 0.43, up, z, ORANGE if i != 1 else YELLOW, 10, 0, 0, 0.07) # the nose of a torpedo
				t.tube(0.36, 0.16, -long * 0.47, up, z, RED if i == 1 else DARK, 10)
				_disc(t, 0.13, 0.05, -long * 0.3, up + 0.35, z, BRASS, 6)
	if n > 3:
		t.box(long * 0.3, 0.45, 0.5, -long * 0.15, 1.55, 0, 0x5b6a58, 0, 0, 0.08)
		t.box(0.06, 0.2, 0.3, -long * 0.15 + long * 0.15 + 0.02, 1.68, 0, 0x7fe6dc, 0, 0, 0, 0.5)
		t.beam(Vector3(-long * 0.42, 0.7, -0.9), Vector3(-long * 0.42, 2.7, -0.9), 0.14, YELLOW) # it lifts them in
		t.beam(Vector3(-long * 0.42, 2.7, -0.9), Vector3(long * 0.1, 3.0, -0.2), 0.12, YELLOW)
		t.beam(Vector3(long * 0.1, 3.0, -0.2), Vector3(long * 0.1, 2.3, -0.2), 0.04, BLACK)
	k.add(t, Transform3D(Basis(Vector3.UP, 0.0 if fwd > 0.0 else PI), Vector3.ZERO))


## A small tower of steel. The radar on it turns.
static func _mast(k: Kit, s: Vector3, n: int) -> void:
	var h := MAST_HEAD - 0.35
	var top := h * (0.45 if n < 2 else 0.75 if n < 3 else 1.0)
	var c := PRIMER if n < 3 else YELLOW
	for q: float in [-1.0, 1.0]:
		for e: float in [-1.0, 1.0]:
			var a := Vector3(q * 0.85, 0.3, e * 0.85)
			var b := Vector3(q * 0.4, h, e * 0.4)
			k.beam(a, a.lerp(b, top / h), 0.15, c)
	for i in 5:
		var f0 := i / 5.0
		var f1 := (i + 1) / 5.0
		if f1 * h > top + 0.1:
			break
		for q in 4:
			var a := Vector3(0.85, 0.3, 0.85).lerp(Vector3(0.4, h, 0.4), f0)
			var b := Vector3(0.85, 0.3, -0.85).lerp(Vector3(0.4, h, -0.4), f1)
			var turn := Basis(Vector3.UP, q * PI / 2)
			k.beam(turn * a, turn * b, 0.07, c)
			k.beam(turn * Vector3(b.x, b.y, -b.z), turn * b, 0.07, c)
	if n < 4:
		return
	k.box(1.5, 0.12, 1.5, 0, h, 0, DARK)
	k.rail(PackedVector3Array([Vector3(-0.72, h, -0.72), Vector3(0.72, h, -0.72), Vector3(0.72, h, 0.72), Vector3(-0.72, h, 0.72), Vector3(-0.72, h, -0.72)]), 0.45, 0.8, WHITE, 0.05)
	k.cyl(0.2, 0.26, 0.4, 0, h, 0, DARK, 8)
	k.box(0.75, 1.3, 0.6, -1.15, 0.3, 0.55, LIGHT, 0, 0, 0.05) # its box
	k.box(0.05, 0.14, 0.3, -0.76, 1.2, 0.55, 0x5fe07a, 0, 0, 0, 0.0)
	k.beam(Vector3(-1.0, 1.6, 0.55), Vector3(-0.5, h, 0.42), 0.07, BLACK)
	k.box(0.3, 0.6, 0.9, 0.75, 2.6, 0, WHITE, 0, 0, 0.06) # small aerials
	k.box(0.3, 0.6, 0.9, -0.75, 3.1, 0, WHITE, 0, 0, 0.06)
	k.beam(Vector3(0.68, h, -0.68), Vector3(0.68, minf(s.y - 0.1, h + 1.9), -0.68), 0.05, BLACK)
	k.box(0.12, 0.12, 0.12, 0.68, minf(s.y - 0.22, h + 1.8), -0.68, 0xff5040, 0, 0, 0, 0.0)


static func mast_head() -> Kit:
	var k := Kit.new()
	k.cyl(0.16, 0.16, 0.5, 0, -0.25, 0, DARK, 7)
	for i in 5: # a net that is a part of a bowl
		var a := (i - 2) * 0.26
		k.box(0.09, 0.95 - 0.09 * absi(i - 2), 0.42, 0.62 - cos(a) * 0.4 - 0.1, 0.1 + 0.045 * absi(i - 2), sin(a) * 1.55, ORANGE if i % 2 == 0 else LIGHT, a * 0.9, 0.12)
	k.box(0.12, 0.1, 2.5, 0.0, 0.5, 0, DARK)
	k.beam(Vector3(0.0, 0.2, 0), Vector3(0.85, 0.45, 0), 0.08, DARK)
	k.box(0.2, 0.2, 0.3, 0.88, 0.4, 0, WHITE)
	return k


# ---------- the sides of the hull ----------

## [x0, x1, y0, y1, side or 0]: no plate covers it. Doors with their frames, windows of the barracks, number, anchor
const KEEP := [[-27.0, -17.0, 2.0, 7.9, 0], [-3.0, 7.0, 2.0, 7.9, 0], [12.0, 21.6, 3.8, 5.0, 0], [31.0, 38.6, 3.2, 7.2, 0], [40.4, 44.6, 4.8, 9.6, 0]]
## Shells came in here: side -> [x, y, size]
const HOLES := {-1.0: [[-37.5, 5.7, 1.25], [-11.6, 5.3, 0.9], [9.8, 6.0, 1.05], [26.2, 6.2, 1.3], [-46.0, 3.6, 0.7]], 1.0: [[-41.0, 4.3, 1.0], [-9.4, 5.9, 1.3], [16.6, 6.5, 0.75], [27.4, 3.9, 1.0], [-31.4, 6.1, 0.8]]}


static func _hull(k: Kit, look: String, item: String, n: int) -> void:
	k.seed_n = 5
	var share := 0
	match look:
		"ok", "bad": share = 4
		"wreck", "fix": share = 2
		"build": share = n
	for q: float in [-1.0, 1.0]:
		if share < 4:
			_battle(k, q)
		if look == "build" or look == "fix":
			_stages(k, q)
	var t := Kit.new()
	t.seed_n = 9
	if share > 0:
		for q: float in [-1.0, 1.0]:
			if item == "armour":
				_belts(t, q, share)
			else:
				_patchwork(t, q, share)
	if look == "bad" or look == "wreck" or look == "fix": # only soot: bent plates would go through the skin
		for i in range(0, t.pos.size(), 3):
			var p := t.pos[i]
			var spot := sin(p.x * 0.31 + 1.0) * sin(p.y * 0.8 + p.x * 0.13)
			if spot > (0.45 if look == "bad" else -0.2):
				for j in 3:
					t.col[i + j] = t.col[i + j].lerp(Color(0.1, 0.09, 0.08, 1), 0.75)
	k.add(t, Transform3D())


static func _skin(x: float, y: float, q: float, out: float) -> Vector3:
	return Vector3(x, y, q * (CargoShip.half(x, y) + out))


## A steel plate on the skin, without a back. thin: how much smaller its front is.
static func _plate(k: Kit, x0: float, x1: float, y0: float, y1: float, q: float, d: float, c: int, thin := 0.03, bolts := 0.0) -> void:
	var color := k._tone(Kit.hex(c))
	var side := k._tone(Kit.hex(CargoShip._darker(c, 0.3)))
	var many := 1 if x1 < 14.0 and x0 > -43.0 else maxi(1, ceili((x1 - x0) / 2.0))
	for i in many:
		var a := lerpf(x0, x1, float(i) / many)
		var b := lerpf(x0, x1, float(i + 1) / many)
		var fa := a + (thin if i == 0 else 0.0)
		var fb := b - (thin if i == many - 1 else 0.0)
		var p := [_skin(fa, y0 + thin, q, d), _skin(fb, y0 + thin, q, d), _skin(fb, y1 - thin, q, d), _skin(fa, y1 - thin, q, d)]
		var o := [_skin(a, y0, q, -0.02), _skin(b, y0, q, -0.02), _skin(b, y1, q, -0.02), _skin(a, y1, q, -0.02)]
		CargoShip._quad(k, p[0], p[1], p[2], p[3], color, Vector3(0, 0, q))
		CargoShip._quad(k, o[0], o[1], p[1], p[0], side, Vector3.DOWN)
		CargoShip._quad(k, o[3], o[2], p[2], p[3], color, Vector3.UP)
		if i == 0:
			CargoShip._quad(k, o[0], o[3], p[3], p[0], side, Vector3.LEFT)
		if i == many - 1:
			CargoShip._quad(k, o[1], o[2], p[2], p[1], side, Vector3.RIGHT)
	if bolts <= 0.0:
		return
	var e := 0.2 + thin
	var nx := maxi(2, roundi((x1 - x0) / 0.95))
	var head := Kit.hex(CargoShip._darker(c, 0.45))
	for i in nx:
		var x := lerpf(x0 + e, x1 - e, float(i) / (nx - 1))
		for y: float in [y0 + e, y1 - e]:
			_bolt(k, _skin(x, y, q, d), q, bolts, head)
	if y1 - y0 > 1.8:
		for x: float in [x0 + e, x1 - e]:
			_bolt(k, _skin(x, (y0 + y1) / 2, q, d), q, bolts, head)


static func _bolt(k: Kit, p: Vector3, q: float, r: float, c: Color) -> void: # a small pyramid
	var tip := p + Vector3(0, 0, q * r * 0.8)
	for i in 4:
		var a := i * PI / 2
		k.face(PackedVector3Array([p + Vector3(cos(a), sin(a), 0) * r, p + Vector3(-sin(a), cos(a), 0) * r, tip]), c, p - Vector3(0, 0, q))


static func _free(x0: float, x1: float, y0: float, y1: float, q: float, keep := KEEP) -> bool:
	for v: Array in keep:
		if (v[4] == 0 or v[4] == q) and x1 > v[0] and x0 < v[1] and y1 > v[2] and y0 < v[3]:
			return false
	return true


## Plates from many old ships, each with another colour. share: 1 to 4 quarters are ready.
static func _patchwork(k: Kit, q: float, share: int) -> void:
	var rows := [[2.55, 4.65], [4.8, 7.25], [7.68, 9.05]]
	for r in rows.size():
		var x := -50.4 + r * 0.7
		var i := 0
		while x < 45.0:
			var w := 2.0 + _r(i + r * 40, 51 + q) * 2.6
			var x1 := minf(x + w, 46.0)
			var y0: float = rows[r][0] + (_r(i, 53 + r) - 0.5) * 0.3
			var y1: float = rows[r][1] + (_r(i, 55 + r) - 0.5) * (0.3 if r < 2 else 0.1)
			if r == 0 and x1 > 12.0 and x < 21.6: # under the windows
				y1 = 3.75
			elif r == 1 and x1 > 12.0 and x < 21.6:
				y0 = 5.05
			for v: Array in KEEP: # up to the edge of a door
				if v[1] - v[0] > 9.0 and v[2] == 2.0 and y0 < v[3] and x < v[0] and x1 > v[0]:
					x1 = v[0]
				if v[2] == 2.0 and y0 < v[3] and x >= v[0] and x < v[1]:
					x = v[1]
					x1 = x + w
			var c: int = PAINTS[int(_r(i + r * 9, 57 + q * 3.0) * 10.0) % 10]
			if x1 - x > 0.7 and i % 4 < share and _free(x, x1, y0, y1, q) and (r < 2 or _r(i, 61 + q) > 0.35):
				_plate(k, x, x1 - 0.06, y0, y1, q, 0.12 + 0.07 * (i % 3), c, 0.03, 0.085)
				if i % 5 == 1 and r == 1: # it has the paint of its old ship
					_plate(k, x + 0.3, x1 - 0.4, (y0 + y1) / 2 - 0.2, (y0 + y1) / 2 + 0.25, q, 0.2 + 0.07 * (i % 3), [ORANGE, WHITE, YELLOW][i % 3], 0.0)
			x = x1
			i += 1


## Thick belts of steel from end to end, a wall along the main deck, and a steel nose.
static func _belts(k: Kit, q: float, share: int) -> void:
	var x := -50.0 # low: at the water, under the doors too
	var i := 0
	while x < 44.0:
		if i % 4 < share:
			_plate(k, x, x + 4.6, 0.35, 2.15, q, 0.36, NAVY if i % 2 else 0x525d65, 0.16, 0.13)
		x += 4.7
		i += 1
	for part: Array in [[-49.6, -27.1, 5], [-16.9, -3.1, 3], [7.1, 12.0, 1], [12.1, 21.6, -2], [21.7, 46.0, 6]]:
		var many := absi(part[2])
		for j in many:
			var a := lerpf(part[0], part[1], float(j) / many)
			var b := lerpf(part[0], part[1], float(j + 1) / many) - 0.1
			if (i + j) % 4 >= share:
				continue
			var c: int = [NAVY, 0x525d65, 0x616d75][(i + j) % 3]
			if part[2] < 0: # the windows of the barracks stay open
				_plate(k, a, b, 2.4, 3.75, q, 0.5, c, 0.14, 0.13)
				_plate(k, a, b, 5.05, 7.3, q, 0.5, c, 0.16, 0.13)
			else:
				_plate(k, a, b, 2.4, 7.3, q, 0.55, c, 0.2, 0.14)
				_plate(k, a + 0.35, b - 0.35, 4.5, 5.3, q, 0.72, 0x6c7880, 0.12)
		i += many
	for j in 14: # over the belt: thin plates at the edge of the deck
		var a := -49.0 + j * 5.2
		if j % 4 < share and _free(a, a + 5.0, 7.7, 9.0, q):
			_plate(k, a, a + 5.1, 7.68, 9.05, q, 0.2, 0x616d75, 0.06, 0.09)
	for j in 11: # the wall that protects the bays, with gaps to look out
		var a := -29.6 + j * 4.45
		if j % 4 >= share or a > 19.0:
			continue
		var z0 := q * (minf(CargoShip.half(a, 9.5), CargoShip.half(a + 4.2, 9.5)) - 0.02)
		k.box(4.15, 1.25, 0.16, a + 2.1, 9.35, z0, NAVY if j % 2 else 0x616d75, 0, 0, 0.05)
		for e: float in [0.5, 2.1, 3.7]:
			k.box(0.22, 1.1, 0.12, a + e, 9.4, z0 + q * 0.12, 0x4a545b)
		k.box(3.0, 0.14, 0.18, a + 2.1, 10.05, z0 + q * 0.02, BLACK)
	if share > 2:
		for j in 2: # the number is on the armour again
			CargoShip._letter(k, "07"[j], 3.1, WHITE, CargoShip.skin(34.6 + q * (j - 0.5) * 3.72, 5.0, q, 0.86))


## Holes with torn edges, black from fire, and boards over some of them.
static func _battle(k: Kit, q: float) -> void:
	for h: Array in HOLES[q]:
		var t := Kit.new()
		var r: float = h[2]
		var soot := PackedVector3Array()
		var hole := PackedVector3Array()
		for i in 11:
			var a := i * TAU / 11
			var w := r * (1.35 + 0.5 * _r(i, h[0]))
			soot.append(Vector3(cos(a) * w, sin(a) * w * 1.05 + 0.25 * r, 0.0))
			w = r * (0.62 + 0.3 * _r(i, h[1]))
			hole.append(Vector3(cos(a) * w, sin(a) * w, 0.03))
		t.face(soot, Kit.hex(0x3a2620), Vector3(0, 0, -1))
		t.face(hole, Kit.hex(0x0d0b0b), Vector3(0, 0, -1))
		for i in 2: # ribs behind it
			t.box(0.13, r * 1.25, 0.03, (i - 0.5) * r * 0.62, -r * 0.62, 0.05, STREAK, 0, 0.12 * i)
		for i in 11: # steel bent to the outside
			if _r(i, h[0] + 3.0) < 0.2:
				continue
			var a := hole[i]
			var b := hole[(i + 1) % 11]
			var tip := (a + b) / 2 * (1.25 + 0.35 * _r(i, 71)) + Vector3(0, 0, 0.18 + 0.4 * r * _r(i, 73))
			var c := Kit.hex(RUST if i % 3 else LOW)
			t.face(PackedVector3Array([a, b, tip]), c, Vector3(0, 0, -1))
			t.face(PackedVector3Array([a, b, tip]), Kit.hex(STREAK), (a + b) * 2.0 + Vector3(0, 0, 0.6))
		if r < 1.0: # boards
			for i in 3:
				t.box(r * 2.7, 0.24, 0.07, 0.1 * i, -0.55 * r + i * 0.5 * r, 0.12, WOOD if i % 2 else 0x7a5a3c, 0, 0.16 * (i - 1) + 0.05)
		t.add(Kit.new().box(0.3, 1.5 * r, 0.02, 0, 0, 0, STREAK), Transform3D(Basis(), Vector3(0.2 * r, -2.5 * r, 0.01)))
		k.add(t, CargoShip.skin(h[0], h[1], q, 0.09))
	# a plate that hangs on its last bolts
	var p := Kit.new()
	p.box(2.4, 1.7, 0.08, 0.9, -1.6, 0.25, GREY, 0, 0.22)
	p.box(0.2, 0.2, 0.3, 0.0, -0.2, 0.1, BLACK)
	k.add(p, CargoShip.skin(-34.4 if q < 0 else 23.6, 7.0 if q < 0 else 6.6, q, 0.1))


## Boards on ropes at the side, for the people who weld.
static func _stages(k: Kit, q: float) -> void:
	for x: float in [-38.0, -11.0, 11.4, 25.0]:
		var y := 4.2 if x < 0 else 5.4
		var z := q * (CargoShip.half(x, 9.5) + 0.75)
		k.box(3.4, 0.09, 0.7, x, y, z, WOOD)
		for e: float in [-1.5, 1.5]:
			k.beam(Vector3(x + e, y, z), Vector3(x + e, 9.7, z), 0.06, 0x8d8468)
			k.beam(Vector3(x + e, 9.7, z), Vector3(x + e, 9.7, q * (CargoShip.half(x, 9.5) - 0.2)), 0.12, YELLOW)
		k.beam(Vector3(x - 1.6, y + 0.9, z + q * 0.3), Vector3(x + 1.6, y + 0.9, z + q * 0.3), 0.05, YELLOW)
		k.cyl(0.11, 0.11, 0.8, x + 1.1, y + 0.09, z, RED, 6)
		k.box(0.5, 0.3, 0.35, x - 0.9, y + 0.09, z, BLUE)
		k.box(0.25, 0.25, 0.25, x, y + 3.9, z, 0xfff2cc, 0, 0, 0, 0.0)


## Where the welders work, in the coordinates of the ship. n: a number that changes with time
static func weld_at(slot: String, n: int) -> Vector3:
	if slot == "hull":
		var q := 1.0 if n % 2 else -1.0
		var x: float = [-38.0, -11.0, 11.4, 25.0][n / 2 % 4] + (_r(n, 5) - 0.5) * 2.6
		var y := (4.8 if x < 0 else 6.0) + _r(n, 6) * 1.2
		return Vector3(x, y, q * (CargoShip.half(x, y) + 0.3))
	var p: Array = places(slot, "")[0]
	var s: Vector3 = p[1]
	return p[0] * Vector3((_r(n, 7) - 0.5) * minf(s.x - 1.0, 6.0 if s.x > 8.5 else 4.0), 0.6 + _r(n, 8) * 1.6, minf(s.z / 2 - 0.3, 2.0) * (0.5 + 0.5 * _r(n, 9)))
