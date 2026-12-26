extends RefCounted
## The port room and the starboard room in all their states: empty, full of rests, a building site, finished, damaged, burnt out.
## All is in the coordinates of the port room (x -44 to -31, z -10.4 to -1.2, the door at x -38). For the other room ShipRoom turns it.
## Always free: the floor from z -3.8 to -2.7, and the way to the door. People and the player walk there in every state.

const House := preload("res://ship/rooms/house.gd")
const WINDOWS := [["z0", -40.7, 1.6], ["z0", -34.6, 1.6]]
const ASH := 0x1a1715


static func build(o: ShipRoom) -> void:
	o.sky = 0.6
	match o.state:
		"empty": _empty(o)
		"junk", "locked": _junk(o)
		_:
			o.turn(o.id != ShipFit.HOME[o.item])
			match o.item:
				"sick_bay": House.sick_bay(o)
				"workshop": House.workshop(o)
				"bunks": _bunks(o)
			o.turn(o.id != "sick_bay")
			after(o)
			if o.state == "build": _site(o)


## What fire, shells and unfinished work do to the finished model. Also for the engine: ship/rooms/engine.gd
static func after(o: ShipRoom, middle := Vector3(-37.5, 0, -6.5), wide := 7.5) -> void:
	if o.flip:
		middle = Vector3(2.0 * ShipFit.MIDDLE - middle.x, 0, -middle.z)
	middle.y = o.y
	match o.state:
		"build":
			o.keep(func(_i: int, m: Dictionary) -> bool: return m.part <= o.step)
		"bad":
			o.dead_lamps(func(i: int) -> bool: return i % 3 != 1)
			o.burns.append(Vector4(middle.x - wide * 0.35, o.y + 0.9, middle.z - 0.6, wide * 0.42))
			o.burns.append(Vector4(middle.x + wide * 0.5, o.y + 2.0, middle.z + 1.2, wide * 0.3))
			o.smokes.append(middle + Vector3(-wide * 0.3, 1.2, 0))
			o.sparks = true
			o.spark_at = middle + Vector3(-wide * 0.3, 1.5, 0.4)
		"wreck":
			o.dead_lamps(func(_i: int) -> bool: return true)
			if ShipPlan.ROOMS[o.id].h < 4.0: _rests_of_fire(o)
			o.sparks = true
			o.spark_at = middle + Vector3(wide * 0.3, 2.0, 0.5)
			o.burns.append(Vector4(middle.x, o.y + 0.8, middle.z, wide * 1.5))
			o.smokes.append_array([middle + Vector3(-wide * 0.34, 0.5, 0.3), middle + Vector3(wide * 0.36, 0.4, -0.5)])
			var gone := {}
			var fall := {}
			for i in 400:
				gone[i] = o.dice.randf() < 0.22
				fall[i] = Vector3(o.dice.randf_range(-0.14, 0.14), o.dice.randf_range(-0.2, 0.2), o.dice.randf_range(-0.14, 0.14))
			for m in o.moving: m.kind = "still"
			o.keep(func(i: int, m: Dictionary) -> bool: return m.part == 0 or not gone[i % 400],
				func(i: int, m: Dictionary) -> Transform3D:
					if m.part == 0 or m.solids == o.solids.size() and i % 3: return Transform3D()
					var p: Vector3 = m.xf.origin
					return Transform3D(Basis(), p) * Transform3D(Basis.from_euler(fall[i % 400] as Vector3), Vector3(0, -0.05, 0)) * Transform3D(Basis(), -p))
			o.labels.assign(o.labels.filter(func(l: Dictionary) -> bool: return l.xf.origin.distance_to(middle) > wide))
			o.screens.assign(o.screens.filter(func(l: Dictionary) -> bool: return l.xf.origin.distance_to(middle) > wide))
			o.lamps.assign(o.lamps.filter(func(l: Dictionary) -> bool: return l.xf.origin.distance_to(middle) > wide))


## What lies on the floor after a fire, and one lamp that somebody brought
static func _rests_of_fire(o: ShipRoom) -> void:
	var k := o.k
	var was := o.flip
	o.turn(o.id != "sick_bay")
	o.part(0)
	for i in 34:
		o.at(o.dice.randf_range(-43.4, -31.6), o.dice.randf_range(-10.0, -4.0), o.dice.randf() * TAU)
		k.block(Vector3(0.5, 0.05, 0.14) * o.dice.randf_range(0.4, 1.6), Vector3(0, 0.04, 0), [0x2a2420, 0x3a332e, 0x59524c][i % 3], Vector3(o.dice.randf_range(-0.3, 0.3), 0, o.dice.randf_range(-0.2, 0.2)))
	for p: Array in [[-40.2, -5.2, 0.35], [-34.4, -6.4, -0.6]]: # beams of the roof came down
		o.lean(p[0], p[1], p[2], 1.25, 0.72)
		k.box(3.4, 0.14, 0.05, 0, -0.07, 0, 0x4b4744)
		k.box(3.4, 0.02, 0.15, 0, 0.07, 0, 0x5a5450)
	lamp_stand(o, -43.4, -3.5, 0.45, 1.9, 1.3)
	o.turn(was)


## Paint is off, the plates are bare, and the light is one bulb on a cable.
static func _shell(o: ShipRoom) -> void:
	o.rust = 0.95
	var s := ShipRoom.BARE.duplicate()
	s.merge({"beams": "z", "windows": WINDOWS})
	o.turn(o.id != "sick_bay")
	o.shell(s)


static func _bulb(o: ShipRoom, x: float, z: float, power := 1.4) -> void:
	o.at(x, z)
	o.thin.xf = o.k.xf
	o.thin.rod(Vector3(0, o.h, 0), Vector3(0, 2.12, 0), 0.008, ShipRoom.BLACK, 4)
	o.thin.cyl(0.03, 0.03, 0.07, 0, 2.06, 0, 0x2a3136, 7)
	o.glow.rod(Vector3(0, 2.06, 0), Vector3(0, 1.95, 0), 0.03, 0xffdca0, 8, 0.045)
	o.light(0, 1.98, 0, ShipRoom.WARM, 8.0, power)


## Cables that end in the air
static func _wires(o: ShipRoom, list: Array) -> void:
	var k := o.k
	for p: Array in list:
		o.at(p[0], p[1])
		k.box(0.26, 0.1, 0.2, 0, o.h - 0.1, 0, 0x4b575b)
		for i in 4:
			var a: float = i * 1.7 + p[0]
			var end := Vector3(cos(a) * 0.22, 1.55 + 0.16 * (i % 3), sin(a) * 0.22)
			var c: int = [ShipRoom.BLACK, 0x7a2018, 0x2a3a5a, 0x8a7434][i]
			k.line([Vector3(cos(a) * 0.06, o.h - 0.08, sin(a) * 0.05), Vector3(cos(a) * 0.1, 2.1, sin(a) * 0.12), end], 0.011, c, 4)
			k.mat = 1.0
			k.rod(end, end - Vector3(0, 0.05, 0), 0.005, 0xc08040, 4)
			k.mat = 0.5


static func water(o: ShipRoom, list: Array) -> void:
	var k := o.k
	k.mat = 0.99
	for p: Array in list: # [x, z, radius]
		var rim := []
		for i in 24:
			var a := i * TAU / 24.0
			var far: float = p[2] * (0.72 + 0.28 * sin(a * 3.0 + p[0]) * cos(a * 2.0 + p[1]))
			rim.append(Vector3(p[0] + cos(a) * far * 1.3, 0.006, p[1] + sin(a) * far))
		k.face(rim, Vector3(p[0], -1, p[1]), 0x465a62)
	k.mat = 0.5


# ---------- empty ----------

static func _empty(o: ShipRoom) -> void:
	var k := o.k
	_shell(o)
	o.at(0, 0)
	# lines of paint: here fits something
	var x0 := -42.9
	var x1 := -32.1
	var z0 := -9.6
	var z1 := -4.3
	k.mat = 0.3
	for z: float in [z0, z1]:
		for i in 12: k.box(0.62, 0.004, 0.09, x0 + 0.45 + i * 0.9, 0.002, z, ShipRoom.OCHRE)
	for x: float in [x0, x1]:
		for i in 6: k.box(0.09, 0.004, 0.62, x, 0.002, z0 + 0.45 + i * 0.88, ShipRoom.OCHRE)
	for x: float in [x0, x1]:
		for z: float in [z0, z1]:
			k.box(0.9, 0.005, 0.13, x - signf(x + 37.5) * 0.4, 0.002, z, 0xd8d2b8)
			k.box(0.13, 0.005, 0.9, x, 0.002, z + (0.4 if z == z0 else -0.4), 0xd8d2b8)
	for x: float in [-40.2, -37.5, -34.8]: # crosses of chalk where the bolts go
		for z: float in [-8.4, -5.6]:
			for a: float in [0.785, -0.785]: k.block(Vector3(0.42, 0.004, 0.035), Vector3(x, 0.004, z), 0xcfcabc, Vector3(0, a, 0))
	k.mat = 0.5
	o._label("FREE", Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(-37.5, 0.006, -7.0)), 1.1, 0xd8a83a, 0x454c4e)
	o.on_wall("z0", -37.6)
	o.sign_at(Vector3(-0.03, 1.55, 0), 0.0, "FREE", 0.42, 0x1a1c18, ShipRoom.OCHRE)
	_wires(o, [[-41.6, -7.6], [-34.0, -6.2], [-37.9, -8.8]])
	# stubs of pipes where the last furniture was
	o.on_wall("z0", -42.6)
	o.pipe_v(-0.2, 0x7a4a36, 0.05, 1.2)
	k.mat = 0.8
	k.line([Vector3(-0.1, 0.5, 0.5), Vector3(-0.3, 0.5, 0.5), Vector3(-0.3, 0.62, 0.5)], 0.035, 0x7a4a36, 7)
	k.mat = 0.5
	o.on_wall("x1", -7.4)
	k.block(Vector3(0.02, 0.9, 1.1), Vector3(-0.01, 1.3, 0), 0x6b7579)
	k.bolts(Vector3(-0.022, 1.7, -0.5), Vector3(-0.022, 1.7, 0.5), 5, 0.028)
	k.bolts(Vector3(-0.022, 0.9, -0.5), Vector3(-0.022, 0.9, 0.5), 5, 0.028)
	o.at(-43.4, -2.0) # somebody swept the floor
	o.bucket(0.1, 0.25)
	k.rod(Vector3(-0.45, 0.05, -0.1), Vector3(-0.56, 1.5, -0.25), 0.014, ShipRoom.WOOD, 6)
	k.block(Vector3(0.08, 0.1, 0.4), Vector3(-0.44, 0.06, -0.1), 0x8a7434)
	_bulb(o, -39.8, -6.0, 2.3)
	_bulb(o, -34.6, -4.6, 1.5)


# ---------- rests ----------

static func _junk(o: ShipRoom) -> void:
	var k := o.k
	_shell(o)
	var all := o.step == 0
	o.at(0, 0)
	water(o, [[-39.6, -4.4, 1.5], [-34.2, -3.0, 1.0], [-42.2, -2.4, 0.7]] if all else [[-39.6, -4.4, 0.9]])
	# broken bunks: one stands, one lies on its side, one leans on the others
	o.lean(-42.3, -9.4, 0.0, 0.0, 0.0, 0.06)
	_old_bunk(o, 0x6a4a36)
	if all:
		o.lean(-39.0, -8.6, 0.35, 0.42, 0.0, 1.35)
		_old_bunk(o, 0x59646a)
		o.lean(-40.7, -7.3, -0.5, 0.25, 0.32, 0.2)
		_old_bunk(o, 0x7a4530)
	o.at(-40.2, -8.2)
	o.solid(-2.6, -1.7, 2.4, 1.6) if all else o.solid(-3.1, -1.7, -1.0, 0.0)
	k.mat = 0.0 # mattresses that nobody wants
	for i in 4 if all else 1: k.soft(1.85, 0.15, 0.8, 1.6 + 0.12 * (i % 2), 0.02 + i * 0.15, 1.05 + 0.1 * (i % 3), [0x7d745c, 0x6a6a58, 0x857a66, 0x5f5a4c][i], 0.05)
	k.block(Vector3(0.5, 0.12, 0.7), Vector3(0.3, 0.5, 0.6), 0x8a8270, Vector3(0.5, 0.6, 0.2))
	k.mat = 0.5
	# pipes, and a heap of sheets
	o.at(-35.4, -7.6)
	o.solid(-1.7, -1.6, 1.8, 1.2)
	for i in 15 if all else 6:
		k.mat = 0.7
		var z := -1.0 + (i % 6) * 0.3
		var h := 0.08 + int(i / 6) * 0.17
		k.rod(Vector3(-1.5 + o.dice.randf() * 0.4, h, z + o.dice.randf_range(-0.2, 0.2)), Vector3(1.6 - o.dice.randf() * 0.5, h + o.dice.randf_range(0.0, 0.25), z + o.dice.randf_range(-0.3, 0.3)), 0.05 + 0.03 * (i % 3), [0x7a4a36, 0x77848a, 0x6b3a2a, 0x59646a][i % 4], 7)
	k.mat = 0.5
	if all:
		for i in 4: k.block(Vector3(1.1, 0.03, 0.8), Vector3(0.5 - i * 0.3, 0.55 + i * 0.09, 0.2 + 0.12 * i), [0x6b5a4a, 0x59646a, 0x7a4530, 0x6b7579][i], Vector3(0.2 * i - 0.3, 0.5 * i, 0.25))
	# crates, a barrel on its side, a locker that fell over
	o.at(-32.6, -5.4)
	o.solid(-0.7, -0.9, 1.5, 1.2)
	o.crate(0.5, 0.4, 1.0, 0.12)
	o.crate(0.4, -0.5, 0.75, -0.3)
	if all:
		o.crate(0.45, 0.35, 0.7, 0.5, 0.8, 0x5f6a4a)
		o.crate(-0.25, 0.75, 0.5, 0.8, 0.0, 0x8a6a40)
		o.lean(-32.3, -8.9, 0.4, 0.3, 0.0, PI / 2)
		o.barrel(0, 0, 0x8a4a2c)
		o.at(-32.1, -8.9)
		o.solid(-1.0, -1.0, 1.0, 1.0)
		o.lean(-43.2, -5.6, 0.2, 0.3, 0.0, 1.5)
		k.soft(0.5, 1.8, 0.54, 0, -0.9, 0, 0x55625f, 0.02)
		for j in 3: k.box(0.012, 0.016, 0.26, -0.26, 0.5 + j * 0.05, 0, ShipRoom.BLACK)
		o.at(-43.2, -5.6)
		o.solid(-0.6, -1.0, 0.6, 1.0)
		o.at(-38.4, -4.9) # bent lockers, a chair without a leg
		o.bucket(0.2, 0.0, 0x7a4530)
		# a plate of the roof hangs down
		o.lean(-36.4, -5.3, 0.3, 2.2, 0.5, 0.15)
		k.block(Vector3(1.5, 0.03, 1.1), Vector3.ZERO, 0x59635f)
	_wires(o, [[-41.0, -5.6], [-35.4, -5.4], [-33.4, -8.4]])
	o.sparks = all
	o.spark_at = Vector3(-35.4, o.y + 1.6, -5.4) if o.home == o.r else Vector3(-39.6, o.y + 1.6, 5.4)
	_bulb(o, -38.3, -5.2, 2.2)
	_bulb(o, -33.2, -7.2, 0.9)


static func _old_bunk(o: ShipRoom, color: int) -> void:
	var k := o.k
	k.mat = 0.65
	for x in [-1.0, 1.0]:
		for z in [-0.43, 0.43]: k.box(0.05, 1.8, 0.05, x, 0, z, color)
		for q in [0.8, 1.6]: k.box(0.03, 0.03, 0.86, x, q, 0, color)
	for q in [0.38, 1.45]:
		for z in [-0.42, 0.42]: k.box(2.0, 0.06, 0.04, 0, q, z, color)
		for i in 7: # some of the slats are left
			if o.dice.randf() < 0.65: k.box(0.05, 0.02, 0.84, -0.85 + i * 0.28, q + 0.02, 0, 0x59646a)
	k.mat = 0.5


# ---------- the building site ----------

static func _site(o: ShipRoom) -> void:
	o.rust = 0.95 - o.step * 0.2
	o.dead_lamps(func(i: int) -> bool: return o.step < 3 or i % 2 == 0)
	o.part(0)
	if o.step < 3:
		scaffold(o, -41.4, -6.7, 2.9, 1.15, 1.45, o.step > 0)
		scaffold(o, -38.4 if o.step < 2 else -38.2, -6.7, 2.9, 1.15, 1.45, true)
	plates(o, -35.1, -1.7, 1.5, 0.75, [9, 7, 4, 2][o.step])
	cart(o, -40.3, -4.45)
	lamp_stand(o, -43.55, -3.95, 0.35, 2.6)
	if o.step < 2: lamp_stand(o, -33.6, -6.8, PI - 0.6, 1.8)
	else: _bulb(o, -34.4, -5.6, 1.0)
	var k := o.k
	o.at(0, 0) # chips, chalk, and a cable to the lamps
	for i in 26: k.block(Vector3(0.07, 0.006, 0.02), Vector3(o.dice.randf_range(-42.8, -32.4), 0.005, o.dice.randf_range(-6.0, -2.4)), [0x9aa5a8, 0x8a7434, 0x3a2f28][i % 3], Vector3(0, o.dice.randf() * 3.0, 0))
	k.line([Vector3(-43.5, 0.02, -4.0), Vector3(-42.6, 0.02, -4.5), Vector3(-41.2, 0.02, -4.1), Vector3(-39.4, 0.02, -4.6), Vector3(-36.2, 0.02, -4.2), Vector3(-34.0, 0.02, -4.9)], 0.014, 0xb0502a, 4)
	o.on_wall("z1", -41.3)
	paper(o, 0.0, 1.55)


## A frame of pipes with boards on it. x, z: the middle
static func scaffold(o: ShipRoom, x: float, z: float, w: float, d: float, tall: float, boards := true) -> void:
	var k := o.k
	o.at(x, z)
	o.solid(-w / 2, -d / 2, w / 2, d / 2)
	k.mat = 0.8
	for sx in [-1, 1]:
		for sz in [-1, 1]: k.rod(Vector3(sx * w / 2, 0, sz * d / 2), Vector3(sx * w / 2, tall + 0.62, sz * d / 2), 0.026, 0xb8a050 if sx * sz > 0 else 0x98a5a9, 6)
		k.rod(Vector3(sx * w / 2, 0.3, -d / 2), Vector3(sx * w / 2, tall, d / 2), 0.018, 0x98a5a9, 5)
		for q in [0.32, tall]: k.rod(Vector3(sx * w / 2, q, -d / 2), Vector3(sx * w / 2, q, d / 2), 0.02, 0x98a5a9, 5)
	for sz in [-1, 1]:
		for q in [tall, tall + 0.55]: k.rod(Vector3(-w / 2 - 0.15, q, sz * d / 2), Vector3(w / 2 + 0.15, q, sz * d / 2), 0.02, 0x98a5a9, 5)
		k.rod(Vector3(-w / 2 * sz, 0.25, sz * d / 2), Vector3(w / 2 * sz, tall, sz * d / 2), 0.018, 0x98a5a9, 5)
	k.mat = 0.2
	if boards:
		for i in 4: k.box(w + 0.3, 0.045, d / 4 - 0.03, 0.04 * (i % 2), tall + 0.02, (i - 1.5) * d / 4, [0x9a7a48, 0x8a6a3c, 0xa58450, 0x90703f][i])
		k.mat = 0.5
		o.toolbox(Vector3(w * 0.28, tall + 0.065, 0.1), 0.4, 0x2f4a5a)
		k.cyl(0.13, 0.12, 0.2, -w * 0.3, tall + 0.065, -0.1, 0x8a4a2c, 9)
	k.mat = 0.5


## New steel, not painted
static func plates(o: ShipRoom, x: float, z: float, w: float, d: float, n: int) -> void:
	var k := o.k
	o.at(x, z)
	o.solid(-w / 2, -d / 2, w / 2, d / 2)
	for s in [-0.32, 0.32]: k.box(0.09, 0.09, d, s * w, 0, 0, ShipRoom.WOOD)
	k.mat = 0.95
	for i in n: k.block(Vector3(w, 0.026, d), Vector3(o.dice.randf_range(-0.03, 0.03), 0.105 + i * 0.034, o.dice.randf_range(-0.02, 0.02)), [0x7f8b90, 0x8b979b, 0x76828a][i % 3], Vector3(0, o.dice.randf_range(-0.03, 0.03), 0))
	k.mat = 0.5


static func cart(o: ShipRoom, x: float, z: float, a := 0.0) -> void:
	var k := o.k
	o.at(x, z, a)
	o.solid(-0.42, -0.27, 0.42, 0.27)
	for q in [0.16, 0.5, 0.82]: k.box(0.78, 0.04, 0.48, 0, q, 0, 0xa03428)
	for sx in [-0.37, 0.37]:
		for sz in [-0.22, 0.22]:
			k.box(0.03, 0.78, 0.03, sx, 0.08, sz, 0x59646a)
			k.rod(Vector3(sx, 0.05, sz - 0.02), Vector3(sx, 0.05, sz + 0.02), 0.05, ShipRoom.BLACK, 8)
	k.mat = 0.8
	k.line([Vector3(0.38, 0.84, -0.2), Vector3(0.5, 1.0, -0.2), Vector3(0.5, 1.0, 0.2), Vector3(0.38, 0.84, 0.2)], 0.014, ShipRoom.LIGHT, 5)
	k.mat = 0.5
	for i in 4: o.spanner(Vector3(-0.22 + i * 0.1, 0.865, 0.08), 1.3 + 0.1 * i, 0.22)
	k.box(0.2, 0.09, 0.1, 0.18, 0.86, -0.12, 0xe0a030) # a drill
	k.rod(Vector3(0.05, 0.92, -0.12), Vector3(0.1, 0.92, -0.12), 0.02, ShipRoom.LIGHT, 6)
	k.cyl(0.06, 0.06, 0.15, -0.2, 0.54, 0, 0x4c6a7a, 8)
	k.cyl(0.05, 0.05, 0.2, 0.05, 0.54, 0.08, ShipRoom.OCHRE, 8)
	o.mug(Vector3(0.28, 0.86, 0.12), 0xc9c2ab)
	for i in 5: k.rod(Vector3(-0.3, 0.22 + 0.02 * i, -0.18 + i * 0.08), Vector3(0.3, 0.22, -0.18 + i * 0.08), 0.012, 0x8a7434, 4)


## Two flood lights on a stand
static func lamp_stand(o: ShipRoom, x: float, z: float, a: float, power: float, tall := 1.75) -> void:
	var k := o.k
	o.at(x, z, a)
	o.solid(-0.2, -0.2, 0.2, 0.2)
	k.mat = 0.7
	for i in 3: k.rod(Vector3(cos(i * TAU / 3) * 0.32, 0, sin(i * TAU / 3) * 0.32), Vector3(0, 0.55, 0), 0.014, 0x2a3136, 5)
	k.rod(Vector3(0, 0.4, 0), Vector3(0, tall, 0), 0.02, ShipRoom.OCHRE, 6)
	k.rod(Vector3(0, tall, -0.3), Vector3(0, tall, 0.3), 0.016, 0x2a3136, 5)
	k.mat = 0.5
	for s in [-0.22, 0.22]:
		k.block(Vector3(0.1, 0.2, 0.28), Vector3(0.0, tall + 0.12, s), ShipRoom.OCHRE, Vector3(0, 0, -0.2))
		o.glow.block(Vector3(0.01, 0.15, 0.23), Vector3(0.056, tall + 0.108, s), 0xfff0d0, Vector3(0, 0, -0.2))
	o.light(0.5, tall + 0.1, 0, Color(1.0, 0.93, 0.80), 9.0, power)


## A drawing on the wall
static func paper(o: ShipRoom, z: float, up: float) -> void:
	var k := o.k
	k.mat = 0.0
	k.block(Vector3(0.004, 0.62, 0.9), Vector3(-0.012, up, z), 0x2a5068, Vector3(0.03, 0, 0))
	for i in 3: k.block(Vector3(0.003, 0.01, 0.76), Vector3(-0.016, up - 0.2 + i * 0.19, z), 0xb9d3dc, Vector3(0.03, 0, 0))
	for i in 4: k.block(Vector3(0.003, 0.42, 0.01), Vector3(-0.016, up - 0.01, z - 0.36 + i * 0.24), 0xb9d3dc, Vector3(0.03, 0, 0))
	k.mat = 0.5
	for s in [-1, 1]: k.block(Vector3(0.02, 0.03, 0.03), Vector3(-0.02, up + 0.28, z + s * 0.41), ShipRoom.HOT)


# ---------- bunks ----------

static func _bunks(o: ShipRoom) -> void:
	var k := o.k
	o.rust = 0.3
	o.shell({"low": 0x3f5a6b, "high": 0xc2b794, "floor": 0x4d5250, "roof": 0x8b8670, "line": 0xd9d2bd, "beams": "z",
		"windows": [["z0", -41.35, 1.75], ["z0", -38.85, 1.75], ["z0", -36.35, 1.75], ["z0", -33.4, 1.75]]})
	# four high beds with the head to the way, and one at each side
	for i in 4:
		o.part(1 if i < 3 else 2)
		o.at(-42.6 + i * 2.5, -9.25, PI / 2)
		o.bunk(ShipRoom.CLOTH[i], true, i % 2 == 0)
		o.part(3)
		o.at(-42.6 + i * 2.5, -10.4, -PI / 2)
		o.photos(-0.1, 1.05, 3)
		# a reading lamp, boots, and a bag at the end of the bed
		k.rod(Vector3(-0.02, 1.0, 0.36), Vector3(-0.16, 1.02, 0.36), 0.012, ShipRoom.BRASS, 5)
		k.rod(Vector3(-0.17, 1.05, 0.36), Vector3(-0.2, 0.94, 0.36), 0.03, [0x8a4a1c, 0x2c5a44, 0x6b2f28, 0x2f4a5a][i], 8, 0.07)
		o.glow.cyl(0.045, 0.03, 0.02, -0.2, 0.93, 0.36, 0xffdca0, 8)
		k.mat = 0.1
		for s in [-0.06, 0.08]:
			k.box(0.26, 0.09, 0.1, -2.42, 0, -0.2 + s, 0x2a2420)
			k.box(0.12, 0.2, 0.1, -2.48, 0.05, -0.2 + s, 0x2a2420)
		k.mat = 0.5
	for i in 3: # lockers between the beds, with things on them
		o.part(2)
		o.at(-41.35 + i * 2.5, -9.95)
		o.solid(-0.36, -0.42, 0.36, 0.42)
		k.soft(0.7, 1.05, 0.8, 0, 0.02, 0, [0x55706a, 0x6a6250, 0x5a6470][i], 0.02)
		for s in [-1, 1]:
			k.box(0.31, 0.92, 0.02, s * 0.17, 0.1, 0.405, [0x5f7a74, 0x746c5a, 0x646e7a][i])
			k.mat = 0.9
			k.box(0.02, 0.1, 0.03, s * 0.05, 0.55, 0.42, ShipRoom.LIGHT)
			k.mat = 0.5
		o.part(3)
		match i:
			0: # a radio and books
				k.soft(0.36, 0.22, 0.2, 0.1, 1.07, 0.1, 0x7a4e2e, 0.03)
				for j in 4: k.box(0.18, 0.012, 0.01, 0.04, 1.12 + j * 0.035, 0.205, 0x2c1c12)
				k.rod(Vector3(0.26, 1.29, 0.05), Vector3(0.38, 1.75, 0.05), 0.005, ShipRoom.LIGHT, 4)
				o.books(Vector3(-0.3, 1.07, -0.1), 4)
			1: # a bear that everybody knows and nobody owns
				k.mat = 0.0
				k.soft(0.18, 0.2, 0.15, 0, 1.07, 0.1, 0x9a6a3a, 0.05)
				k.soft(0.16, 0.14, 0.14, 0, 1.25, 0.11, 0xa5743f, 0.045)
				for s in [-1, 1]:
					k.soft(0.05, 0.05, 0.04, s * 0.07, 1.36, 0.1, 0x9a6a3a, 0.015)
					k.soft(0.06, 0.06, 0.15, s * 0.07, 1.07, 0.2, 0x9a6a3a, 0.02)
					k.block(Vector3(0.018, 0.018, 0.01), Vector3(s * 0.035, 1.33, 0.185), ShipRoom.BLACK)
				k.mat = 0.5
				o.mug(Vector3(0.25, 1.07, 0.0), 0x8a3a2c)
			2: # a plant in a tin
				plant(o, Vector3(0.05, 1.07, 0.05), 0.75)
	for s in [0, 1]: # single beds at the ends of the table
		o.part(2)
		o.at(-32.55, [-5.4, -8.6][s], PI)
		o.bunk(ShipRoom.CLOTH[4 + s], s == 0, true)
	# the table: cards, tea, a letter home
	o.part(1)
	o.at(-37.6, -5.6)
	o.table(2.6, 0.85, 0x8a5a34)
	k.box(2.3, 0.05, 0.32, 0, ShipPlan.SEAT - 0.05, 0.9, 0x7a4e2e)
	for x in [-0.95, 0.95]: k.box(0.06, 0.41, 0.26, x, 0, 0.9, 0x4b575b)
	o.part(3)
	for i in 14: k.block(Vector3(0.09, 0.004, 0.065), Vector3(-0.5 + (i % 5) * 0.14 + o.dice.randf() * 0.03, 0.765 + 0.001 * i, -0.18 + (i % 3) * 0.16), [0xe8e0c8, 0xe8e0c8, 0x7a2018][i % 3], Vector3(0, o.dice.randf_range(-0.6, 0.6), 0))
	for i in 3: o.mug(Vector3([0.45, -0.85, 0.75][i], 0.76, [0.2, 0.1, -0.2][i]), [0xc9c2ab, 0x5a7a5a, 0x46606a][i])
	k.block(Vector3(0.2, 0.004, 0.27), Vector3(0.95, 0.764, 0.12), 0xe8e2d0, Vector3(0, 0.3, 0))
	for x: float in [-0.7, 0.75]: o.shade(Vector3(x, 1.95, 0), 0x6b2f28, 0.2)
	o.light(0, 1.85, 0, Color(1.0, 0.80, 0.52), 7.5, 2.3)
	# lockers and the wall at the door
	o.part(2)
	o.on_wall("z1", -41.6)
	o.lockers(-1.2, 4, 0x3f5a6b)
	o.part(3)
	o.on_wall("z1", -34.0)
	o.shelf(-1.0, 1.0, 3, 0.4, 1.5)
	o.hooks(0.0, 6, 1.9)
	o.on_wall("x0", -5.6)
	o.notices(-0.3, 1.15, 1.6, 0.9)
	o.sign_at(Vector3(-0.03, 2.2, -0.3), 0.0, "LIGHTS OUT AT TEN", 0.11, 0xe8d8a8, 0x6b2f28)
	o.on_wall("x0", -3.4)
	o.radiator(0, 9)
	o.clock(0.0, 1.9)
	_guitar(o)
	o.on_wall("x1", -3.2)
	o.lifebelt(0.0, 1.7)
	# socks and shirts on a line
	o.at(-37.6, -7.55)
	k.cable(Vector3(-5.4, 2.35, 0), Vector3(4.6, 2.35, 0), 0.28, 0.008, 0xd9d2bd, 10)
	k.mat = 0.0
	for i in 11:
		var x := -4.6 + i * 0.78
		if i in [3, 7]: continue
		var up := 2.35 - 0.28 * (1.0 - pow((x + 0.4) / 5.0, 2.0))
		var c: int = [0xd9d2bd, 0x5c6f7c, 0xb5533a, 0x7a8a6a, 0xc9a24a][i % 5]
		if i % 3 == 0:
			k.box(0.42, 0.5, 0.02, x, up - 0.5, 0, c)
			for s in [-1, 1]: k.block(Vector3(0.16, 0.2, 0.02), Vector3(x + s * 0.26, up - 0.13, 0), c, Vector3(0, 0, s * 0.5))
		else:
			for s in [-0.08, 0.08]:
				k.box(0.08, 0.24, 0.02, x + s, up - 0.24, 0, c)
				k.box(0.14, 0.07, 0.02, x + s + 0.03, up - 0.3, 0, c)
	k.mat = 0.5
	for p: Array in [[-41.3, -4.6], [-34.0, -6.9]]:
		o.at(p[0], p[1])
		o.tubes(0, 0)
		o.light(0, 2.35, 0, ShipRoom.WARM, 7.0, 1.6)


static func _guitar(o: ShipRoom) -> void:
	var k := o.k
	o.on_wall("x0", -7.4)
	var old := k.xf
	k.xf = k.xf * Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(-0.1, 1.0, 0))
	k.mat = 0.4
	k.rod(Vector3(-0.04, 0.0, 0), Vector3(0.04, 0.0, 0), 0.19, 0xa8672c, 14)
	k.rod(Vector3(-0.04, 0.27, 0), Vector3(0.04, 0.27, 0), 0.145, 0xa8672c, 14)
	k.rod(Vector3(-0.045, 0.14, 0), Vector3(-0.04, 0.14, 0), 0.05, 0x1d120b, 12)
	k.box(0.03, 0.62, 0.05, -0.035, 0.38, 0, 0x3a2416)
	k.box(0.03, 0.14, 0.08, -0.035, 0.98, 0, 0x4c3120)
	k.mat = 0.5
	k.xf = old


static func plant(o: ShipRoom, p: Vector3, size := 1.0) -> void:
	var k := o.k
	k.cyl(0.13 * size, 0.1 * size, 0.2 * size, p.x, p.y, p.z, 0x9a5a34, 10)
	k.mat = 0.1
	k.cyl(0.115 * size, 0.115 * size, 0.01, p.x, p.y + 0.185 * size, p.z, 0x2c1c12, 9)
	for i in 9:
		var a := i * 2.4
		var tip := p + Vector3(cos(a) * 0.26, 0.42 + 0.09 * (i % 4), sin(a) * 0.26) * size
		var mid := p + Vector3(cos(a) * 0.1, 0.42 + 0.04 * (i % 3), sin(a) * 0.1) * size
		var out := Vector3(-sin(a), 0, cos(a)) * 0.055 * size
		var c: int = [0x4f7a3a, 0x5f8a44, 0x3f6a34][i % 3]
		for up in [1.0, -1.0]: # both sides of a leaf
			k.face([p + Vector3(0, 0.19 * size, 0), mid + out, tip, mid - out], mid - Vector3(0, up, 0), c)
	k.mat = 0.5
