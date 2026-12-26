class_name ShipRoom
extends BridgeRoom
## The model of one room of the ship, in the coordinates of the ship. The files next to this one fill it: engine.gd, mess.gd and so on.
## It only collects shapes and lists, so it can run outside of the main thread. ShipInside makes the nodes.
## at() sets a place: from there x goes forward (into the wall, or to where a person looks), z to the right, y up from the floor.

const OCHRE := 0xb8892a
const RUST := 0x7a4530
const WOOD := 0x6e4d31
const WOOD2 := 0x4c3422
const CLOTH := [0x5c6f7c, 0x7a5a48, 0x4f6350, 0x7d7252, 0x6b4a55, 0x43566b]
const PAPER := [0xd9d2bd, 0xcfe0e6, 0xd9cfa0, 0xe0b48a, 0xc9d8b8]
const WARM := Color(1.0, 0.78, 0.52)
const PLAIN := Color(1.0, 0.90, 0.76)
const SIDES := {"x0": PI, "x1": 0.0, "z0": -PI / 2, "z1": PI / 2} ## heading to this wall
const TREAD := 0.6
const BARE := {"low": 0x50585b, "high": 0x737a78, "line": 0x5d6568, "floor": 0x454c4e, "roof": 0x5d6462, "tread": true} ## a room that nobody painted yet

var id := ""
var r := Rect2()
var y := 0.0
var h := 2.7
var thin := BridgeKit.new() ## the housings of the lamps: they make no shadow
var fill := Color(0.80, 0.72, 0.62) ## the soft light that comes back from the walls
var solids: Array[Rect2] = [] ## what stands on the floor
var lights: Array[Dictionary] = [] ## {at, color, reach, power, down: true for a spot light}
var moving: Array[Dictionary] = [] ## {k, at, kind: spin bob swing, axis, speed, size, phase, by: "" or "engine"}
var scopes: Array[Dictionary] = [] ## {xf, r}
var pads: Array[Dictionary] = [] ## holes in the wall that show the sea: {side, s, y}
var fire_at := Vector3.ZERO
var spark_at := Vector3.ZERO
var alarm_at := Vector3.ZERO
var sky := 0.5 ## light without lamps
var rust := 0.5
var dice := RandomNumberGenerator.new()
# what stands in the room now, see ShipFit
var state := "ok" ## empty junk locked build ok bad wreck
var item := ""
var step := 0
var care := 1
var beside := [] ## the passage: the looks of the port room and the starboard room
var home := Rect2() ## the room in the coordinates of the furniture
var flip := false ## the furniture was drawn for the room on the other side: all is turned by 180 degrees
var burns: Array[Vector4] = [] ## black places: middle and radius
var smokes: Array[Vector3] = []
var sparks := false
var meshes: Array[ArrayMesh] = [] ## of k, glow and thin, see bake()
var _marks: Array[Dictionary] = [] ## where each piece begins in all the lists
var _part := 0


func start(room: String, key := "") -> ShipRoom:
	id = room
	r = ShipPlan.ROOMS[room].r
	home = r
	if key == "": key = ShipFit.key(room)
	var words := key.split(", ")
	care = int(words[-1]) if words[-1].is_valid_int() else 1
	if room == "passage": beside = Array(words).slice(0, 2)
	elif ShipFit.ROOMS.has(room):
		state = ShipFit.state_of(words[0])
		item = ShipFit.item_of(words[0])
		step = int(words[0].get_slice(" ", words[0].get_slice_count(" ") - 1)) if state in ["build", "junk"] else 0
	y = ShipPlan.ROOMS[room].y
	h = ShipPlan.ROOMS[room].h if ShipPlan.closed(room) else 2.7
	dice.seed = hash(room)
	fire_at = Vector3(r.get_center().x, y, r.get_center().y)
	spark_at = fire_at + Vector3(0, 2, 0)
	alarm_at = Vector3(r.get_center().x, y + h - 0.2, r.get_center().y)
	at(0, 0)
	return self


# ---------- places ----------

func at(x: float, z: float, a := 0.0, up := 0.0) -> void:
	lean(x, z, a, up)


## The same for a thing that does not stand upright
func lean(x: float, z: float, a := 0.0, up := 0.0, back := 0.0, over := 0.0) -> void:
	if flip:
		x = 2.0 * ShipFit.MIDDLE - x
		z = -z
		a += PI
	_place(Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, back) * Basis(Vector3.RIGHT, over), Vector3(x, y + up, z)))
	_mark()


## All that comes now is built in this step (0 to 3) of the work. Also cuts the thing in pieces that can fall down.
func part(n: int) -> void:
	_part = n
	_mark()


func turn(on: bool) -> void:
	flip = on
	home = Rect2(2.0 * ShipFit.MIDDLE - r.end.x, -r.end.y, r.size.x, r.size.y) if on else r


func _mark() -> void:
	_marks.append({"part": _part, "xf": side, "k": k.pos.size(), "glow": glow.pos.size(), "thin": thin.pos.size(), "lamps": lamps.size(), "labels": labels.size(), "screens": screens.size(),
		"scopes": scopes.size(), "lights": lights.size(), "moving": moving.size(), "solids": solids.size()})


## Keeps only the pieces that `fine` says. tilt: a piece -> its movement, for things that fell over
func keep(fine: Callable, tilt := Callable()) -> void:
	_mark()
	for name: String in ["k", "glow", "thin"]:
		var old: BridgeKit = get(name)
		var new := BridgeKit.new()
		for i in _marks.size() - 1:
			var a: int = _marks[i][name]
			var b: int = _marks[i + 1][name]
			if a == b or not fine.call(i, _marks[i]): continue
			var x: Transform3D = tilt.call(i, _marks[i]) if tilt.is_valid() else Transform3D()
			new.pos.append_array(x * old.pos.slice(a, b))
			new.nor.append_array(Transform3D(x.basis, Vector3.ZERO) * old.nor.slice(a, b))
			new.col.append_array(old.col.slice(a, b))
		set(name, new)
	for name: String in ["lamps", "labels", "screens", "scopes", "lights", "moving", "solids"]:
		var old: Array = get(name)
		var new: Array = old.duplicate()
		new.clear()
		for i in _marks.size() - 1:
			if fine.call(i, _marks[i]): new.append_array(old.slice(_marks[i][name], _marks[i + 1][name]))
		set(name, new)
	_marks.clear()
	k.xf = side
	glow.xf = side
	_mark()


## These lamps are dead: no light, and the glass near them is dark.
func dead_lamps(which: Callable) -> void:
	var off: Array[Vector3] = []
	for i in lights.size():
		if which.call(i): off.append(lights[i].at)
	lights.assign(lights.filter(func(l: Dictionary) -> bool: return l.at not in off))
	for i in glow.pos.size():
		for p in off:
			if Vector2(glow.pos[i].x - p.x, glow.pos[i].z - p.z).length() < 1.35: glow.col[i] = Color(0.035, 0.035, 0.032, glow.col[i].a)


## The last step in the thread: the meshes.
func bake() -> void:
	for q: BridgeKit in [k, glow, thin]: meshes.append(q.mesh() if q.pos.size() else null)


## At a wall, s metres along the other axis. x = 0 is the wall, the room is at x < 0.
func on_wall(wall: String, s: float, up := 0.0) -> void:
	match wall:
		"x0": at(home.position.x, s, PI, up)
		"x1": at(home.end.x, s, 0.0, up)
		"z0": at(s, home.position.y, -PI / 2, up)
		"z1": at(s, home.end.y, PI / 2, up)


## Nobody walks through this rect of the present place.
func solid(x0: float, z0: float, x1: float, z1: float) -> void:
	var a := side * Vector3(x0, 0, z0)
	var b := side * Vector3(x1, 0, z1)
	var o := Vector2(minf(a.x, b.x), minf(a.z, b.z))
	solids.append(Rect2(o.snapped(Vector2.ONE * 0.01), (Vector2(maxf(a.x, b.x), maxf(a.z, b.z)) - o).snapped(Vector2.ONE * 0.01)))


func _lamp(p: Transform3D, color: int, on := 1.0, speed := 0.2, size := 0.05) -> void:
	lamps.append({"xf": side * p * Transform3D(Basis.from_scale(Vector3(size, size, 0.014)), Vector3(0, 0, 0.007)), "color": Color.hex((color << 8) | 255), "phase": dice.randf(), "on": on, "speed": speed, "always": 1.0 if on >= 1.0 else 0.0})


func _keys(t: Transform3D, nx: int, ny: int, dx := 0.075, dy := 0.075, colors := [0xffa040, 0x4fd6c6, 0x74d060]) -> void:
	var old := k.xf
	k.xf = side * t
	k.block(Vector3(nx * dx + 0.03, ny * dy + 0.03, 0.016), Vector3.ZERO, BLACK)
	for i in nx:
		for j in ny:
			var p := Vector3((i - (nx - 1) * 0.5) * dx, (j - (ny - 1) * 0.5) * dy, 0.008)
			var q := dice.randf()
			if q < 0.5: k.block(Vector3(dx * 0.68, dy * 0.68, 0.016), p + Vector3(0, 0, 0.006), 0x343d42)
			else: _lamp(t * Transform3D(Basis(), p), colors[dice.randi() % colors.size()], 1.0 if q < 0.8 else dice.randf_range(0.3, 0.8), dice.randf_range(0.12, 0.7), dx * 0.68)
	k.xf = old


func light(x: float, up: float, z: float, color := PLAIN, reach := 7.0, power := 1.6, down := false) -> void:
	lights.append({"at": side * Vector3(x, up, z), "color": color, "reach": reach, "power": power, "down": down})


## A part that moves. Fill the kit that comes back; its origin is the given point.
func move(p: Vector3, kind: String, axis: Vector3, speed: float, size := 1.0, phase := 0.0, by := "") -> BridgeKit:
	var m := BridgeKit.new()
	moving.append({"k": m, "xf": side * Transform3D(Basis(), p), "kind": kind, "axis": axis, "speed": speed, "size": size, "phase": phase, "by": by})
	return m


# ---------- floor, walls, roof ----------

## One flat piece that is seen from the side of `n` only
func sheet(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, color: int) -> void:
	k.face([a, b, c, d], (a + c) * 0.5 - n, color)


## o: {low, high: colours of the wall, dado: height of the line between them, line, floor, tread: bool, roof, beams: "x" "z" "", gap,
##     windows: [[wall, s, height of the middle]], skip: walls without a wall}
func shell(o: Dictionary) -> void:
	var turned := flip
	if flip: # the walls belong to the room, not to the furniture
		o = o.duplicate()
		o.windows = o.get("windows", []).map(func(q: Array) -> Array: return [{"x0": "x1", "x1": "x0", "z0": "z1", "z1": "z0"}[q[0]], 2.0 * ShipFit.MIDDLE - q[1] if q[0][0] == "z" else -q[1], q[2]])
		turn(false)
	if state == "build" and step < 2 and id != "engine_room": o.merge(BARE, true) # no paint yet
	var low: int = o.get("low", 0x4f6a5c)
	var high: int = o.get("high", 0xb0a98f)
	var dado: float = o.get("dado", 1.15)
	at(0, 0)
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	k.mat = TREAD if o.get("tread", false) else 0.5
	var pit: Rect2 = o.get("pit", Rect2(x1, z1, 0, 0)) # a hole in the floor
	for q: Array in [[x0, z0, x1, pit.position.y], [x0, pit.end.y, x1, z1], [x0, pit.position.y, pit.position.x, pit.end.y], [pit.end.x, pit.position.y, x1, pit.end.y]]:
		if q[2] - q[0] > 0.01 and q[3] - q[1] > 0.01: sheet(Vector3(q[0], 0, q[1]), Vector3(q[2], 0, q[1]), Vector3(q[2], 0, q[3]), Vector3(q[0], 0, q[3]), Vector3.UP, o.get("floor", 0x3a4246))
	k.mat = 0.5
	sheet(Vector3(x0, h, z0), Vector3(x1, h, z0), Vector3(x1, h, z1), Vector3(x0, h, z1), Vector3.DOWN, o.get("roof", 0x59635f))
	var plate := 2.4 if not o.has("pit") else 99.0
	for i in range(1, int((x1 - x0) / plate) + 1):
		if x0 + i * plate < x1: k.box(0.012, 0.003, z1 - z0, x0 + i * plate, 0, (z0 + z1) / 2, 0x181d20)
	for i in range(1, int((z1 - z0) / plate) + 1):
		if z0 + i * plate < z1: k.box(x1 - x0, 0.003, 0.012, (x0 + x1) / 2, 0, z0 + i * plate, 0x181d20)
	for w: String in SIDES:
		if w in o.get("skip", []): continue
		var from := z0 if w[0] == "x" else x0
		var to := z1 if w[0] == "x" else x1
		var holes: Array[Rect2] = [] # s, height
		for d: Array in ShipPlan.DOORS:
			if id not in [d[0], d[1]] or (w[0] == "x") != (d[3] == "x"): continue
			var line: float = {"x0": x0, "x1": x1, "z0": z0, "z1": z1}[w]
			if absf(d[4] - line) < 0.05 or absf(d[5] - line) < 0.05: holes.append(Rect2(d[6] - d[7] / 2, d[2] - y, d[7], ShipPlan.DOOR_H))
		for q: Array in o.get("windows", []):
			if q[0] == w:
				holes.append(Rect2(q[1] - 0.24, q[2] - 0.24, 0.48, 0.48))
				port(w, q[1], q[2])
		for q: Array in o.get("holes", []): # [wall, from, to, low, high]
			if q[0] == w: holes.append(Rect2(q[1], q[3], q[2] - q[1], q[4] - q[3]))
		wall(w, from, to, 0.0, h, holes, low, high, dado, o.get("line", OCHRE))
		_foot(w, from, to, holes)
	var beams: String = o.get("beams", "z")
	var gap: float = o.get("gap", 2.2)
	if beams:
		var along := x1 - x0 if beams == "z" else z1 - z0
		var long := z1 - z0 if beams == "z" else x1 - x0
		var n := int(along / gap)
		for i in n:
			var s := (i + 0.5) * along / n
			if beams == "z":
				k.box(0.04, 0.15, long, x0 + s, h - 0.15, (z0 + z1) / 2, 0x4b575b)
				k.box(0.13, 0.02, long, x0 + s, h - 0.17, (z0 + z1) / 2, 0x5a676b)
			else:
				k.box(long, 0.15, 0.04, (x0 + x1) / 2, h - 0.15, z0 + s, 0x4b575b)
				k.box(long, 0.02, 0.13, (x0 + x1) / 2, h - 0.17, z0 + s, 0x5a676b)
	for d: Array in ShipPlan.DOORS:
		if d[0] == id: _door(d)
	turn(turned)


## A wall with holes, from a to b along the other axis. Only the side to the room is there.
func wall(w: String, a: float, b: float, y0: float, y1: float, holes: Array[Rect2], low: int, high: int, dado: float, line: int) -> void:
	on_wall(w, 0.0)
	var sg := -1.0 if w in ["x0", "z1"] else 1.0 # the local z of a point on the wall
	var cuts := [a, b]
	for q in holes: cuts.append_array([clampf(q.position.x, a, b), clampf(q.end.x, a, b)])
	cuts.sort()
	for i in cuts.size() - 1:
		var s0: float = cuts[i]
		var s1: float = cuts[i + 1]
		if s1 - s0 < 0.001: continue
		var solid_y := [[y0, y1]]
		for q in holes:
			if q.position.x < s1 - 0.001 and q.end.x > s0 + 0.001:
				var next := []
				for v: Array in solid_y:
					if q.position.y >= v[1] or q.end.y <= v[0]:
						next.append(v)
						continue
					if q.position.y > v[0] + 0.001: next.append([v[0], q.position.y])
					if q.end.y < v[1] - 0.001: next.append([q.end.y, v[1]])
				solid_y = next
		for v: Array in solid_y:
			for band: Array in [[y0, dado, low], [dado, dado + 0.05, line], [dado + 0.05, y1, high]]:
				var u0 := maxf(v[0], band[0])
				var u1 := minf(v[1], band[1])
				if u1 - u0 > 0.001: sheet(Vector3(0, u0, s0 * sg), Vector3(0, u0, s1 * sg), Vector3(0, u1, s1 * sg), Vector3(0, u1, s0 * sg), Vector3.LEFT, band[2])


func _foot(w: String, a: float, b: float, holes: Array[Rect2]) -> void: # the black strip at the floor
	on_wall(w, 0.0)
	var sg := -1.0 if w in ["x0", "z1"] else 1.0
	var from := a
	var doors := holes.filter(func(q: Rect2) -> bool: return q.position.y < 0.05 and q.end.y > 0.1)
	doors.sort_custom(func(p: Rect2, q: Rect2) -> bool: return p.position.x < q.position.x)
	for q: Rect2 in doors + [Rect2(b, 0, 0, 0)]:
		if q.position.x - from > 0.05: k.box(0.03, 0.11, q.position.x - from, -0.015, 0, (from + q.position.x) / 2 * sg, BLACK)
		from = q.end.x


## A round window to the sea
func port(w: String, s: float, up: float) -> void:
	on_wall(w, s)
	pads.append({"side": w, "s": s, "y": up})
	for a in [-1, 1]: # the hole has eight corners
		for b in [-1, 1]: sheet(Vector3(0.002, up + a * 0.24, b * 0.24), Vector3(0.002, up + a * 0.24, b * 0.1), Vector3(0.002, up + a * 0.1, b * 0.24), Vector3(0.002, up + a * 0.1, b * 0.24), Vector3.LEFT, 0x6b7579)
	k.mat = 0.9
	k.ring(Vector3(0.0, up, 0), Vector3.RIGHT, 0.25, 0.035, BRASS, 16, 5)
	k.ring(Vector3(0.12, up, 0), Vector3.RIGHT, 0.25, 0.05, DARK, 12, 4)
	for i in 6: k.block(Vector3(0.03, 0.03, 0.03), Vector3(-0.03, up + sin(i * PI / 3 + 0.5) * 0.31, cos(i * PI / 3 + 0.5) * 0.31), LIGHT)
	k.rod(Vector3(-0.03, up + 0.3, -0.06), Vector3(-0.03, up + 0.3, 0.06), 0.02, BRASS, 6)
	k.mat = 0.5


const LEAF_OUT := ["main_deck", "flight_deck", "dock", "gun_room", "bow"] ## the open door hangs on the side of this room

## Frame, sill, signs and the open door. Local x goes through the door, from the first room to the second one.
func _door(d: Array) -> void:
	var a := 0.0 if d[3] == "x" else PI / 2
	var up: float = d[2] - y
	var w: float = d[7]
	var t: float = d[5] - d[4]
	if d[3] == "x": at(d[4], d[6], a, up)
	else: at(d[6], d[4], a, up)
	if ShipPlan.ROOMS[d[0]].r.get_center()[0 if d[3] == "x" else 1] > d[4]: # the first room lies behind the wall
		if d[3] == "x": at(d[5], d[6], PI, up)
		else: at(d[6], d[5], -PI / 2, up)
	var H := ShipPlan.DOOR_H
	var steel := 0x5d686b
	for s in [-1, 1]:
		k.box(t + 0.16, H + 0.12, 0.1, t / 2, 0, s * (w / 2 + 0.05), steel)
		k.box(t + 0.12, 0.16, 0.13, t / 2, H - 0.16, s * (w / 2 - 0.04), steel, 0.0) # the corners at the top
		k.bolts(Vector3(-0.085, 0.15, s * (w / 2 + 0.05)), Vector3(-0.085, H, s * (w / 2 + 0.05)), 8, 0.022)
	k.box(t + 0.16, 0.1, w + 0.2, t / 2, H, 0, steel)
	k.mat = 0.8
	k.box(t + 0.14, 0.018, w, t / 2, 0, 0, 0x59646a)
	k.mat = 0.5
	if t > 0.3: # the inside of a thick wall
		k.box(t, 0.02, w, t / 2, H - 0.02, 0, 0x424c50)
		for s in [-1, 1]: k.box(0.05, H, 0.02, t / 2, 0, s * (w / 2 - 0.005), 0x424c50)
	for s in [-1, 1]:
		for i in 5: k.box(0.012, 0.09, 0.09, -0.087, 0.12 + i * 0.36, s * (w / 2 + 0.05), OCHRE if i % 2 else BLACK)
	# the door itself is open, flat on the wall
	var out: bool = d[1] in LEAF_OUT
	var dir := 1.0
	var mid: float = d[6]
	if d[3] == "x": dir = -signf(mid) if absf(mid) > 0.1 else 1.0
	if (k.xf.basis * Vector3(0, 0, 1))[2 if d[3] == "x" else 0] < 0: dir = -dir
	var lx := t + 0.13 if out else -0.13
	var lz := dir * (w + 0.12)
	if d[1] not in ["sick_bay", "workshop"]: k.soft(0.06, H - 0.12, w, lx, 0.05, lz, 0x6d6a55 if d[1] in ["engine_room", "gun_room"] else 0x5f6f70, 0.02)
	if d[1] in ["sick_bay", "workshop"]: return _loose_leaf(d, dir)
	var f := lx + (0.04 if out else -0.04)
	k.mat = 0.9
	k.ring(Vector3(f + (0.05 if out else -0.05), 1.05, lz), Vector3.RIGHT, 0.17, 0.016, LIGHT, 14, 5)
	k.block(Vector3(0.02, 0.33, 0.02), Vector3(f, 1.05, lz), LIGHT)
	k.block(Vector3(0.02, 0.02, 0.33), Vector3(f, 1.05, lz), LIGHT)
	for q in [0.35, 1.7]: k.rod(Vector3(lx, q, dir * (w / 2 + 0.1)), Vector3(lx, q + 0.18, dir * (w / 2 + 0.1)), 0.03, LIGHT, 6)
	k.mat = 0.5
	_names(d)


## What is behind it, on both sides
func _names(d: Array) -> void:
	var name := _name(d, true)
	if d[1] in ["sick_bay", "workshop"]:
		var l: String = beside[0 if d[1] == "sick_bay" else 1]
		name = (RefitRules.ITEMS[ShipFit.item_of(l)] if ShipFit.state_of(l) in ["ok", "bad"] else RefitRules.SLOTS[ShipFit.ROOMS[d[1]]]).name.to_upper()
	sign_at(Vector3(-0.1, ShipPlan.DOOR_H + 0.24, 0), 0.0, name, 0.19)
	sign_at(Vector3(d[5] - d[4] + 0.1, ShipPlan.DOOR_H + 0.24, 0), PI, _name(d, false), 0.19)


## The door of a room that can be locked. It turns on its hinge, see ShipInside. Locked: bars of steel, welded over it
func _loose_leaf(d: Array, dir: float) -> void:
	var H := ShipPlan.DOOR_H
	var w: float = d[7]
	var m := move(Vector3(-0.02, 0, dir * (w / 2 + 0.06)), "leaf", Vector3.UP, 0.0, 1.0, 0.0, d[1])
	var c := dir * (w / 2 + 0.06)
	m.soft(0.06, H - 0.12, w, -0.11, 0.05, c, 0x5f6f70, 0.02)
	m.mat = 0.9
	for s: float in [-1.0, 1.0]:
		m.ring(Vector3(-0.11 + s * 0.09, 1.05, c), Vector3.RIGHT, 0.17, 0.016, LIGHT, 14, 5)
		m.block(Vector3(0.02, 0.33, 0.02), Vector3(-0.11 + s * 0.09, 1.05, c), LIGHT)
		m.block(Vector3(0.02, 0.02, 0.33), Vector3(-0.11 + s * 0.09, 1.05, c), LIGHT)
	if ShipFit.state_of(beside[0 if d[1] == "sick_bay" else 1]) == "locked":
		for q: Array in [[0.55, 0.12], [1.42, -0.1]]:
			k.mat = 0.7
			k.block(Vector3(0.03, 0.13, w + 0.3), Vector3(-0.1, q[0], 0), 0x6b5a4a, Vector3(q[1], 0, 0))
			k.mat = 0.9
			for s in [-1, 1]: # the welds
				for i in 6: k.block(Vector3(0.05, 0.03, 0.035), Vector3(-0.1, q[0] - s * q[1] * w * 0.5 - 0.07 + i * 0.027, s * (w / 2 + 0.13)), 0x8d8478, Vector3(0.5 * i, 0.3, 0.6))
		for i in 22: k.block(Vector3(0.03, 0.05, 0.03), Vector3(-0.085, 0.12 + i * 0.088, -dir * (w / 2 - 0.02) + dice.randf_range(-0.012, 0.012)), [0x8d8478, 0x3a2f28, 0x6b4a34][i % 3], Vector3(dice.randf(), 0.4, 0.5))
		k.mat = 0.5
		sign_at(Vector3(-0.135, 1.75, 0.02), 0.0, "WELDED SHUT", 0.13, 0x1a1c18, OCHRE)
	_names(d)


## The name of a place for shipbuilding on a plate, and a lamp: grey = nothing, orange = work, green = it works, red = destroyed
func slot_sign(p: Vector3, slot: String, l: String) -> void:
	var s := ShipFit.state_of(l)
	var color: int = {"build": 0xff8a1e, "ok": 0x49d65c, "bad": 0xffc22e, "wreck": 0xff2a1a}.get(s, 0x5b6164)
	k.soft(0.04, 0.34, 0.86, p.x - 0.02, p.y - 0.17, p.z, DARK, 0.012)
	k.bolts(p + Vector3(-0.045, 0.14, -0.39), p + Vector3(-0.045, 0.14, 0.39), 2, 0.022)
	k.bolts(p + Vector3(-0.045, -0.14, -0.39), p + Vector3(-0.045, -0.14, 0.39), 2, 0.022)
	var name: String = RefitRules.SLOTS[slot].name.to_upper()
	sign_at(p + Vector3(-0.045, 0.075, -0.06), 0.0, name, 0.12, CREAM, DARK)
	var item_name: String = RefitRules.ITEMS[ShipFit.item_of(l)].name.to_upper() if ShipFit.item_of(l) != "" else {"junk": "FULL OF SCRAP", "locked": "LOCKED", "empty": "FREE"}[s]
	sign_at(p + Vector3(-0.045, -0.07, -0.06), 0.0, item_name, 0.09, 0x1a1c18 if s == "empty" else CREAM, OCHRE if s == "empty" else 0x1d3a44)
	k.rod(p + Vector3(-0.03, 0.0, 0.36), p + Vector3(-0.07, 0.0, 0.36), 0.05, LIGHT, 10)
	var g: BridgeKit = glow if color != 0x5b6164 else k
	g.rod(p + Vector3(-0.07, 0.0, 0.36), p + Vector3(-0.1, 0.0, 0.36), 0.036, color, 9, 0.022)


static func _name(d: Array, behind: bool) -> String:
	var other: String = d[1] if behind else d[0]
	if other == "passage": return "PASSAGE"
	if other == "engine_room" and d[2] == ShipPlan.HOLD: return "ENGINE ROOM, DOCK"
	if other == "stairs" or other == "front_stairs": return "STAIRS"
	return ShipPlan.ROOMS[other].name.to_upper()


## A plate with words. a: 0 = it is read by somebody who looks along x
func sign_at(p: Vector3, a: float, text: String, size := 0.16, fg := CREAM, bg := 0x1d3a44) -> void:
	_label(text, Transform3D(Basis(Vector3.UP, -a), Vector3.ZERO).translated(p) * panel(Vector3.ZERO, 0.0), size, fg, bg)


# ---------- lamps ----------

## A long lamp with two tubes under the roof. on: it gives light
func tubes(x: float, z: float, along_z := false, up := -1.0) -> void:
	var a := up if up > 0 else h - 0.2
	var q := Vector3(0.22, 0.06, 1.3) if along_z else Vector3(1.3, 0.06, 0.22)
	thin.xf = k.xf
	thin.block(q, Vector3(x, a, z), 0x3a4347)
	for s in [-0.055, 0.055]:
		glow.block(Vector3(0.05, 0.03, 1.15) if along_z else Vector3(1.15, 0.03, 0.05), Vector3(x + (s if along_z else 0.0), a - 0.04, z + (0.0 if along_z else s)), 0xffe2b8)
	for s in [-1, 1]:
		if along_z: thin.box(0.24, 0.07, 0.03, x, a - 0.065, z + s * 0.6, 0x59646a)
		else: thin.box(0.03, 0.07, 0.24, x + s * 0.6, a - 0.065, z, 0x59646a)


## A round lamp in a cage, on a wall (local x to the wall)
func cage(p: Vector3, color := 0xffd9a0) -> void:
	k.rod(p, p - Vector3(0.05, 0, 0), 0.11, 0x3a4347, 10)
	glow.rod(p - Vector3(0.05, 0, 0), p - Vector3(0.13, 0, 0), 0.075, color, 8, 0.045)
	k.mat = 0.8
	k.ring(p - Vector3(0.09, 0, 0), Vector3.RIGHT, 0.1, 0.008, LIGHT, 10, 4)
	for i in 2: k.block(Vector3(0.012, 0.21, 0.012), p - Vector3(0.15, 0, 0), LIGHT, Vector3(i * PI / 2, 0, 0))
	k.mat = 0.5


## A lamp with a shade on a cable
func shade(p: Vector3, color := 0x8a4a1c, size := 0.22) -> void:
	thin.xf = k.xf
	thin.rod(Vector3(p.x, h, p.z), p + Vector3(0, 0.2, 0), 0.01, BLACK, 4)
	thin.rod(p, p + Vector3(0, 0.2, 0), size, color, 12, 0.05)
	glow.cyl(0.05, size * 0.6, 0.04, p.x, p.y - 0.01, p.z, 0xffd9a0, 10)


# ---------- things on a wall (local x = 0 is the wall) ----------

func pipe_v(z: float, color := 0x77848a, rad := 0.05, valve := 0.0) -> void:
	k.mat = 0.7
	k.rod(Vector3(-0.12, 0, z), Vector3(-0.12, h, z), rad, color, 7)
	for q in [0.5, h - 0.5]: k.rod(Vector3(-0.12, q, z), Vector3(-0.12, q + 0.08, z), rad * 1.5, 0x59646a, 7)
	k.mat = 0.5
	if valve > 0: wheel(Vector3(-0.12 - rad, valve, z), RED)


func wheel(p: Vector3, color := RED, size := 0.1) -> void: # a valve that looks to -x
	k.mat = 0.8
	k.rod(p, p - Vector3(0.12, 0, 0), 0.014, LIGHT, 5)
	k.ring(p - Vector3(0.12, 0, 0), Vector3.RIGHT, size, size * 0.14, color, 12, 4)
	for i in 2: k.block(Vector3(0.012, size * 1.9, 0.014), p - Vector3(0.12, 0, 0), color, Vector3(i * PI / 2, 0, 0))
	k.mat = 0.5


## Pipes along the wall at a height
func pipes_h(z0: float, z1: float, up: float, list: Array) -> void: # [[radius, colour], ...]
	k.mat = 0.7
	var q := up
	for p: Array in list:
		q -= p[0]
		k.rod(Vector3(-0.1 - p[0] * 0.3, q, z0), Vector3(-0.1 - p[0] * 0.3, q, z1), p[0], p[1], 7)
		var n := maxi(1, int(absf(z1 - z0) / 2.2))
		for i in n: k.box(0.14 + p[0], 0.05 + p[0] * 2, 0.05, -0.07, q - p[0] - 0.025, lerpf(z0, z1, (i + 0.5) / n), DARK)
		q -= p[0] + 0.05
	k.mat = 0.5


func lockers(z: float, n: int, color := 0x55625f, tall := 1.95) -> void: # from z to the right
	solid(-0.55, z, 0, z + n * 0.56)
	for i in n:
		var c := z + (i + 0.5) * 0.56
		k.soft(0.52, tall, 0.54, -0.27, 0.03, c, color if i % 3 != 1 else color + 0x060604, 0.02)
		for j in 3: k.box(0.012, 0.016, 0.26, -0.535, tall - 0.3 + j * 0.05, c, BLACK)
		k.mat = 0.9
		k.box(0.03, 0.12, 0.025, -0.54, 1.0, c - 0.17, LIGHT)
		k.mat = 0.5
		if dice.randf() < 0.6: k.block(Vector3(0.006, 0.09, 0.12), Vector3(-0.536, 1.35 + dice.randf() * 0.1, c + dice.randf_range(-0.05, 0.1)), PAPER[i % 5], Vector3(dice.randf_range(-0.2, 0.2), 0, 0))


## Shelves with crates, cans and boxes
func shelf(z0: float, z1: float, levels := 3, deep := 0.5, tall := 1.9) -> void:
	solid(-deep, z0, 0, z1)
	for s in [z0 + 0.03, z1 - 0.03]:
		for x in [-0.04, -deep + 0.04]: k.box(0.05, tall, 0.05, x, 0, s, 0x59646a)
	for i in levels:
		var q := 0.12 + i * (tall - 0.2) / levels
		k.box(deep, 0.04, z1 - z0, -deep / 2, q, (z0 + z1) / 2, 0x6b7579)
		stuff(z0 + 0.1, z1 - 0.1, q + 0.04, deep, (tall - 0.2) / levels - 0.1)


## A row of small things
func stuff(z0: float, z1: float, up: float, deep := 0.45, most := 0.4) -> void:
	var s := z0
	while s < z1 - 0.12:
		var w := minf(dice.randf_range(0.14, 0.5), z1 - s)
		var a := dice.randf_range(0.45, 1.0) * most
		var c := s + w / 2
		match dice.randi() % 5:
			0: k.box(deep * 0.7, a, w * 0.9, -deep / 2, up, c, [WOOD, 0x7a6a45, 0x5a6a50][dice.randi() % 3])
			1:
				k.box(deep * 0.75, a * 0.8, w * 0.9, -deep / 2, up, c, [0x8a5a2c, 0x46606a, 0x6b4a40][dice.randi() % 3])
				k.box(0.01, 0.06, w * 0.4, -deep * 0.88, up + a * 0.35, c, CREAM)
			2:
				var rad := minf(w, deep) * 0.32
				k.cyl(rad, rad, a * 0.9, -deep / 2, up, c, [RED, OCHRE, 0x4c6a7a, 0x9aa09a][dice.randi() % 4], 9)
				k.cyl(rad * 0.3, rad * 0.3, 0.02, -deep / 2, up + a * 0.9, c, BLACK, 6)
			3:
				for i in 3: k.cyl(0.045, 0.045, minf(0.16, a), -deep * (0.35 + 0.22 * i), up, c, [0xb0a98f, 0x8a3a2c, 0x5a7a5a][i], 7)
			4: k.block(Vector3(deep * 0.6, a * 0.5, w * 0.8), Vector3(-deep / 2, up + a * 0.25, c), 0x4b4f42, Vector3(0, dice.randf_range(-0.2, 0.2), 0))
		s += w + 0.04


## A work bench with a top of wood
func bench(z0: float, z1: float, deep := 0.65, top := WOOD) -> void:
	solid(-deep, z0, 0, z1)
	k.box(deep, 0.07, z1 - z0, -deep / 2, 0.84, (z0 + z1) / 2, top)
	k.box(0.025, 0.06, z1 - z0, -deep - 0.005, 0.845, (z0 + z1) / 2, 0x59646a)
	for s in [z0 + 0.05, z1 - 0.05]:
		for x in [-0.06, -deep + 0.08]: k.box(0.07, 0.84, 0.07, x, 0, s, 0x4b575b)
	k.box(deep - 0.12, 0.04, z1 - z0 - 0.1, -deep / 2, 0.22, (z0 + z1) / 2, 0x4b575b)
	stuff(z0 + 0.15, z1 - 0.15, 0.26, deep - 0.1, 0.42)


## Papers on a board
func notices(z: float, up: float, w := 1.0, tall := 0.7) -> void:
	k.box(0.03, tall, w, -0.015, up, z, 0x6b543a)
	for i in int(w * 7):
		k.mat = 0.0
		var q := Vector3(-0.035 - 0.001 * i, up + dice.randf_range(0.14, tall - 0.14), z + dice.randf_range(-0.42, 0.42) * w)
		var a := dice.randf_range(-0.12, 0.12)
		k.block(Vector3(0.003, 0.2, 0.15), q, PAPER[i % 5], Vector3(a, 0, 0))
		for j in 3: k.block(Vector3(0.002, 0.008, 0.1), q + Vector3(-0.002, 0.05 - j * 0.035, 0), 0x6a6458, Vector3(a, 0, 0))
		k.mat = 0.5
		k.block(Vector3(0.02, 0.018, 0.018), q + Vector3(-0.008, 0.085, 0), RED)


## Photos and a picture: somebody lives here
func photos(z: float, up: float, n := 4) -> void:
	k.mat = 0.0
	for i in n:
		var q := Vector3(-0.008, up + dice.randf_range(-0.12, 0.14), z + (i - n * 0.5 + 0.5) * 0.19)
		var a := dice.randf_range(-0.14, 0.14)
		k.block(Vector3(0.004, 0.14, 0.11), q, 0xddd8ca, Vector3(a, 0, 0))
		k.block(Vector3(0.004, 0.09, 0.09), q + Vector3(-0.002, 0.012, 0), [0x6a8aa0, 0xa07a58, 0x5a7a5a, 0x8a6a7a, 0xb09a60][dice.randi() % 5], Vector3(a, 0, 0))
	k.mat = 0.5


func fire_point(z: float) -> void:
	k.mat = 0.6
	k.box(0.03, 0.75, 0.5, -0.015, 0.45, z, 0x7a2018)
	k.cyl(0.08, 0.08, 0.44, -0.13, 0.5, z - 0.08, RED, 10)
	k.cyl(0.03, 0.055, 0.08, -0.13, 0.94, z - 0.08, BLACK, 7)
	k.cable(Vector3(-0.15, 0.98, z - 0.06), Vector3(-0.17, 0.6, z + 0.03), 0.08, 0.012, BLACK, 5)
	k.cyl(0.1, 0.075, 0.22, -0.13, 0.5, z + 0.14, RED, 9)
	k.mat = 0.5
	sign_at(Vector3(-0.035, 1.12, z), 0.0, "FIRE", 0.07, CREAM, 0x7a2018)


func hose(z: float, up := 1.3) -> void:
	k.mat = 0.6
	k.soft(0.12, 0.6, 0.58, -0.06, up - 0.3, z, RED, 0.02)
	k.ring(Vector3(-0.13, up, z), Vector3.RIGHT, 0.17, 0.04, CREAM, 14)
	k.ring(Vector3(-0.17, up, z), Vector3.RIGHT, 0.09, 0.035, CREAM, 10)
	k.mat = 0.5


func lifebelt(z: float, up := 1.6) -> void:
	k.mat = 0.2
	k.ring(Vector3(-0.08, up, z), Vector3.RIGHT, 0.26, 0.065, HOT, 16, 6, [HOT, HOT, HOT, 0xd8d8d0])
	k.mat = 0.5


func fuses(z: float, up := 1.2) -> void:
	k.soft(0.14, 0.62, 0.46, -0.07, up, z, 0x6b7571, 0.02)
	k.box(0.012, 0.54, 0.38, -0.143, up + 0.04, z, 0x7c8780)
	for i in 6: _lamp(panel(Vector3(-0.152, up + 0.47 - (i / 3) * 0.09, z - 0.1 + (i % 3) * 0.1), 0), [0x74d060, 0x74d060, 0xffa040][i % 3], 1.0 if i != 4 else 0.5, 0.5, 0.035)
	k.block(Vector3(0.05, 0.14, 0.03), Vector3(-0.17, up + 0.2, z), RED)
	for s in [-0.12, 0.0, 0.12]: k.rod(Vector3(-0.06, up + 0.62, z + s), Vector3(-0.06, h, z + s), 0.016, 0x2a3136, 5)


## Dials on a plate
func gauges(z: float, up: float, n: int, rows := 1, size := 0.11) -> void:
	var g := size * 2.7
	k.box(0.06, rows * g + 0.08, n * g + 0.08, -0.03, up, z, 0x3f4a4f)
	for i in n:
		for j in rows: _dial(panel(Vector3(-0.07, up + 0.04 + (j + 0.5) * g, z + (i - n * 0.5 + 0.5) * g), 0), size, dice.randf_range(0.2, 0.85))


func hooks(z: float, n := 4, up := 1.75) -> void: # coats
	k.box(0.03, 0.08, n * 0.26, -0.015, up, z, WOOD)
	for i in n:
		var q := z + (i - n * 0.5 + 0.5) * 0.26
		k.mat = 0.9
		k.rod(Vector3(-0.02, up + 0.05, q), Vector3(-0.09, up + 0.07, q), 0.01, BRASS, 5)
		k.mat = 0.0
		if dice.randf() < 0.75: k.prism([Vector2(-0.05, up + 0.03), Vector2(-0.14, up - 0.05), Vector2(-0.19, up - 0.75), Vector2(-0.02, up - 0.78)], q - 0.1, q + 0.1, [HOT, 0x34424a, 0xc79a2a, 0x4a5a3a][dice.randi() % 4])
		k.mat = 0.5


func radiator(z: float, n := 8) -> void:
	for i in n: k.soft(0.12, 0.6, 0.07, -0.1, 0.14, z + (i - n * 0.5 + 0.5) * 0.09, 0xa39c86, 0.02)
	k.rod(Vector3(-0.1, 0.1, z - n * 0.045), Vector3(-0.1, 0.0, z - n * 0.045), 0.02, 0xa39c86, 6)


func patches(w: String, list: Array) -> void: # [s, height, width, tall, colour]: sheets of steel over old holes
	for p: Array in list:
		on_wall(w, p[0])
		k.block(Vector3(0.02, p[3], p[2]), Vector3(-0.01, p[1], 0), p[4], Vector3(0, 0, 0))
		for s in [-1, 1]: k.bolts(Vector3(-0.022, p[1] + s * (p[3] / 2 - 0.05), -p[2] / 2 + 0.05), Vector3(-0.022, p[1] + s * (p[3] / 2 - 0.05), p[2] / 2 - 0.05), maxi(2, int(p[2] * 5)), 0.024)


func clock(z: float, up := 2.05) -> void:
	k.mat = 0.8
	k.rod(Vector3(0, up, z), Vector3(-0.06, up, z), 0.17, BRASS, 16)
	k.mat = 0.2
	k.rod(Vector3(-0.05, up, z), Vector3(-0.065, up, z), 0.145, 0xe2ddc8, 16)
	k.block(Vector3(0.005, 0.09, 0.012), Vector3(-0.068, up + 0.03, z + 0.025), BLACK, Vector3(0.7, 0, 0))
	k.block(Vector3(0.005, 0.12, 0.01), Vector3(-0.068, up - 0.04, z + 0.03), BLACK, Vector3(-0.6, 0, 0))
	k.mat = 0.5


# ---------- things that stand in the room (local 0 is their middle on the floor) ----------

## A bed along x, the pillow at +x. upper: a second bed over it
func bunk(color: int, upper := true, made := true) -> void:
	solid(-1.02, -0.46, 1.02, 0.46)
	var top := 1.85 if upper else 0.95
	for x in [-1.0, 1.0]:
		for z in [-0.43, 0.43]: k.box(0.05, top, 0.05, x, 0, z, 0x59646a)
		for q in ([0.7, 0.95] if not upper else [0.8, 1.6, 1.82]): k.box(0.03, 0.03, 0.86, x, q, 0, 0x59646a)
	for i in 2 if upper else 1:
		var q := i * 1.1
		k.box(2.0, 0.06, 0.88, 0, q + 0.36, 0, 0x4b575b)
		k.mat = 0.0
		k.soft(1.94, 0.14, 0.82, 0, q + 0.41, 0, 0xb9b39c, 0.04)
		k.soft(0.42, 0.1, 0.6, 0.72, q + 0.54, 0, 0xd8d4c4, 0.04)
		if made or i == 1:
			k.soft(1.4, 0.05, 0.88, -0.28, q + 0.52, 0, color if i == 0 else CLOTH[dice.randi() % 6], 0.02)
			k.box(0.16, 0.012, 0.885, 0.36, q + 0.57, 0, 0xcfcab8)
		else:
			k.block(Vector3(0.9, 0.09, 0.8), Vector3(-0.5, q + 0.57, 0.05), color, Vector3(0.06, 0.25, 0.05))
			k.block(Vector3(0.5, 0.12, 0.5), Vector3(-0.1, q + 0.57, -0.1), color, Vector3(0, -0.5, 0.12))
		k.mat = 0.5
	if upper: # ladder
		k.mat = 0.8
		for z in [-0.05, 0.25]: k.rod(Vector3(-1.05, 0, z), Vector3(-1.05, 1.8, z), 0.014, LIGHT, 5)
		for i in 5: k.rod(Vector3(-1.05, 0.3 + i * 0.32, -0.05), Vector3(-1.05, 0.3 + i * 0.32, 0.25), 0.012, LIGHT, 5)
		k.mat = 0.5
	k.box(0.7, 0.28, 0.6, -0.5, 0.02, 0, [WOOD2, 0x46525a, 0x4a4f3a][dice.randi() % 3]) # a chest under the bed


func stool(color := LEATHER) -> void:
	k.mat = 0.8
	k.cyl(0.03, 0.03, 0.4, 0, 0.02, 0, LIGHT, 7)
	k.cyl(0.05, 0.18, 0.04, 0, 0, 0, 0x4a555a, 10)
	k.mat = 0.1
	k.cyl(0.17, 0.17, 0.05, 0, ShipPlan.SEAT - 0.05, 0, color, 10)
	k.mat = 0.5


## Somebody who sits on it looks along x
func chair(color := LEATHER, steel := 0x4a555a) -> void:
	k.mat = 0.1
	k.soft(0.44, 0.06, 0.44, 0, ShipPlan.SEAT - 0.06, 0, color, 0.02)
	k.xf = side * Transform3D(Basis(Vector3(0, 0, 1), 0.12), Vector3(-0.21, ShipPlan.SEAT + 0.05, 0))
	k.soft(0.05, 0.42, 0.42, 0, 0.06, 0, color, 0.02)
	k.xf = side
	k.mat = 0.6
	for x in [-0.19, 0.19]:
		for z in [-0.18, 0.18]: k.rod(Vector3(x * 1.1, 0, z * 1.1), Vector3(x, 0.42, z), 0.016, steel, 5)
	for z in [-0.18, 0.18]: k.rod(Vector3(-0.19, 0.42, z), Vector3(-0.26, 0.9, z), 0.014, steel, 5)
	k.mat = 0.5


## A table. w along x, d along z
func table(w: float, d: float, top := WOOD, stands := true) -> void:
	if stands: solid(-w / 2, -d / 2, w / 2, d / 2)
	k.soft(w, 0.05, d, 0, 0.71, 0, top, 0.015)
	k.box(w + 0.02, 0.025, 0.02, 0, 0.725, d / 2 + 0.01, 0x59646a)
	k.box(w + 0.02, 0.025, 0.02, 0, 0.725, -d / 2 - 0.01, 0x59646a)
	for x in [-w / 2 + 0.1, w / 2 - 0.1]:
		for z in [-d / 2 + 0.08, d / 2 - 0.08]: k.box(0.05, 0.71, 0.05, x, 0, z, 0x4b575b)


func crate(x: float, z: float, s := 0.6, a := 0.0, up := 0.0, color := 0x7a6240) -> void:
	k.block(Vector3(s, s * 0.8, s), Vector3(x, up + s * 0.4, z), color, Vector3(0, a, 0))
	for i in [-1, 1]:
		k.block(Vector3(s + 0.03, 0.07, s + 0.03), Vector3(x, up + s * (0.4 + i * 0.32), z), color - 0x151008, Vector3(0, a, 0))


func barrel(x: float, z: float, color := 0x46606a, up := 0.0) -> void:
	k.cyl(0.28, 0.28, 0.85, x, up, z, color, 12)
	for q in [0.02, 0.28, 0.55, 0.82]: k.ring(Vector3(x, up + q, z), Vector3.UP, 0.28, 0.016, color - 0x101010, 12, 4)
	k.cyl(0.04, 0.04, 0.02, x + 0.12, up + 0.85, z, BLACK, 6)


func bucket(x: float, z: float, color := 0x8b979b) -> void:
	k.mat = 0.8
	k.cyl(0.15, 0.11, 0.26, x, 0, z, color, 10)
	k.mat = 0.1
	k.cyl(0.135, 0.135, 0.005, x, 0.245, z, 0x1c2225, 10)
	k.mat = 0.8
	k.line([Vector3(x - 0.14, 0.26, z), Vector3(x - 0.08, 0.33, z + 0.12), Vector3(x + 0.08, 0.33, z + 0.12), Vector3(x + 0.14, 0.26, z)], 0.006, LIGHT, 4)
	k.mat = 0.5


func toolbox(p: Vector3, a := 0.0, color := RED) -> void:
	var o := k.xf
	k.xf = k.xf * Transform3D(Basis(Vector3.UP, a), p)
	k.soft(0.22, 0.2, 0.46, 0, 0, 0, color, 0.015)
	k.mat = 0.9
	k.line([Vector3(0, 0.2, -0.14), Vector3(0, 0.27, -0.14), Vector3(0, 0.27, 0.14), Vector3(0, 0.2, 0.14)], 0.01, LIGHT, 5)
	k.mat = 0.5
	k.xf = o


func spanner(p: Vector3, a: float, long := 0.24) -> void:
	k.mat = 1.0
	k.block(Vector3(long, 0.012, 0.028), p + Vector3(0, 0.006, 0), 0x9aa5a8, Vector3(0, a, 0))
	k.block(Vector3(0.05, 0.016, 0.06), p + Basis(Vector3.UP, a) * Vector3(long / 2, 0.008, 0), 0x9aa5a8, Vector3(0, a, 0))
	k.mat = 0.5


func mug(p: Vector3, color := 0x7a8a80) -> void:
	k.mat = 0.3
	k.cyl(0.04, 0.036, 0.09, p.x, p.y, p.z, color, 8)
	k.cyl(0.034, 0.034, 0.004, p.x, p.y + 0.087, p.z, 0x1d120b, 8)
	k.ring(p + Vector3(0, 0.045, 0.05), Vector3.RIGHT, 0.024, 0.007, color, 7, 4)
	k.mat = 0.5


func books(p: Vector3, n := 7, along_x := false) -> void:
	k.mat = 0.1
	var s := 0.0
	for i in n:
		var w := dice.randf_range(0.025, 0.055)
		var q := dice.randf_range(0.17, 0.25)
		var c: int = [0x6b2f28, 0x2f4a5a, 0x4a5a3a, 0x7a6233, 0x3a3340, 0x8a7a5a][dice.randi() % 6]
		var o := p + (Vector3(s, 0, 0) if along_x else Vector3(0, 0, s))
		k.box(w if along_x else 0.16, q, 0.16 if along_x else w, o.x, o.y, o.z, c)
		s += w + 0.004
	k.mat = 0.5


func rope(x: float, z: float, up := 0.0) -> void:
	k.mat = 0.0
	for i in 3: k.ring(Vector3(x, up + 0.05 + i * 0.07, z), Vector3.UP, 0.22 - i * 0.02, 0.04, 0xa08a5c, 14, 5)
	k.mat = 0.5


## A hand rail: posts and two bars through the points. The height is over each point
func rail(p: Array, tall := 1.0, color := OCHRE, gap := 1.4) -> void:
	k.mat = 0.6
	for i in p.size() - 1:
		var a: Vector3 = p[i]
		var b: Vector3 = p[i + 1]
		for q: float in [tall, tall * 0.52]: k.rod(a + Vector3(0, q, 0), b + Vector3(0, q, 0), 0.022 if q == tall else 0.016, color if q == tall else 0x6b7579, 6)
		var n := maxi(1, roundi(a.distance_to(b) / gap))
		for j in n + (1 if i == p.size() - 2 else 0):
			var c := a.lerp(b, float(j) / n)
			k.rod(c, c + Vector3(0, tall, 0), 0.018, 0x6b7579, 6)
	k.mat = 0.5


## A flight of steps between two heights along local x, from z0 to z1. The person goes up along x
func steps(long: float, rise: float, z0: float, z1: float) -> void:
	var n := maxi(3, roundi(rise / 0.2))
	var mid := (z0 + z1) / 2
	k.mat = TREAD
	for i in n: k.box(long / n + 0.05, 0.035, z1 - z0 - 0.08, (i + 0.5) * long / n, (i + 0.5) * rise / n - 0.03, mid, 0x4b565a)
	k.mat = 0.5
	for i in n: k.box(0.02, 0.036, z1 - z0 - 0.08, i * long / n + 0.01, (i + 0.5) * rise / n - 0.03, mid, OCHRE)
	for z in [z0 + 0.03, z1 - 0.03]: # the beams at the sides
		var o := [Vector2(0, -0.2), Vector2(0, 0.12), Vector2(long, rise + 0.12), Vector2(long, rise - 0.2)]
		k.prism(o, z - 0.025, z + 0.025, 0x59646a)


## The desk with a screen of the bridge on it, for a station that works here too. The player stands 0.9 m before it.
func console(name: String, screen: String, w: float, tall: float, a := 0.62) -> void:
	k.soft(0.5, 0.8, w + 0.36, 0.86, 0.08, 0, PANEL, 0.03)
	k.box(0.42, 0.08, w + 0.26, 0.88, 0, 0, BLACK)
	k.box(0.02, 0.045, w + 0.4, 0.6, 0.82, 0, HOT)
	solid(0.6, -w / 2 - 0.18, 1.12, w / 2 + 0.18)
	for i in 2:
		k.box(0.012, 0.5, w * 0.46, 0.606, 0.2, (i - 0.5) * w * 0.5, 0x647277)
		for j in 5: k.box(0.012, 0.016, w * 0.3, 0.6, 0.34 + j * 0.05, (i - 0.5) * w * 0.5, BLACK)
	var c := Vector3(0.9, 1.0 + tall * 0.42, 0)
	var t := panel(c, a)
	var o := k.xf
	k.xf = side * t
	k.block(Vector3(w + 0.22, tall + 0.22, 0.1), Vector3(0, 0, -0.06), DARK)
	k.xf = o
	k.box(0.2, 0.14, w * 0.5, 1.04, 0.86, 0, DARK)
	_screen(screen, t, w, tall, 640)
	_keys(panel(Vector3(0.7, 0.9, -w * 0.28), 1.35), 6, 2, 0.06, 0.06)
	_keys(panel(Vector3(0.7, 0.9, w * 0.28), 1.35), 6, 2, 0.06, 0.06)
	var hood := t * Vector3(0, tall / 2 + 0.17, 0.02)
	_label(name, panel(hood, 0.2), 0.1, 0x10161a, 0xc9c2ab)

