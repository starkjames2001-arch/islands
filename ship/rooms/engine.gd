extends RefCounted
## The engine room: an old diesel as long as a truck, two generators, a board with gauges, and a bridge of steel under the roof.

const GREEN := 0x4a6a55
const GREEN2 := 0x3d5a49
const WRAP := 0xb5ab90


static func build(o: ShipRoom) -> void:
	var k := o.k
	o.sky = 0.75
	o.rust = 0.6
	o.shell({"low": 0x5a3a33, "high": 0x7d8478, "dado": 1.5, "floor": 0x4a5257, "tread": true, "roof": 0x474f4e, "beams": "z", "gap": 2.4})
	_bed(o)
	_generators(o)
	_board(o)
	_catwalk(o)
	# ribs of the hull
	for w: String in ["z0", "z1"]:
		for i in 7:
			o.on_wall(w, -42.6 + i * 2.1)
			k.box(0.22, o.h, 0.07, -0.11, 0, 0, 0x5a615d)
			k.box(0.03, o.h, 0.2, -0.23, 0, 0, 0x646b66)
	o.on_wall("z0", -36.5)
	o.pipes_h(-7.0, 7.0, 6.2, [[0.14, RUST_PIPE], [0.09, 0x77848a], [0.06, ShipRoom.RED]])
	o.on_wall("z1", -36.5)
	o.pipes_h(-7.0, 7.0, 5.6, [[0.11, 0x77848a], [0.07, 0x8a7434], [0.07, 0x4c6a7a]])
	# back wall, left of the door: tools, valves, a place for coffee
	o.on_wall("x0", -0.6)
	for i in 5: o.pipe_v(-2.2 + i * 0.22, [0x77848a, ShipRoom.RED, 0x77848a, 0x8a7434, 0x4c6a7a][i], 0.05 + 0.02 * (i % 2), 1.0 + 0.3 * (i % 3))
	o.bench(-0.9, 0.9)
	k.box(0.03, 0.9, 1.7, -0.015, 1.15, 0, 0x4a5a52)
	for i in 7: # tools on the wall
		k.mat = 0.95
		k.block(Vector3(0.015, 0.2 + 0.05 * i, 0.03), Vector3(-0.04, 1.75 - 0.025 * i, 0.72 - i * 0.13), 0x9aa5a8)
		k.block(Vector3(0.016, 0.05, 0.07), Vector3(-0.04, 1.86, 0.72 - i * 0.13), 0x9aa5a8)
		k.mat = 0.5
	o.mug(Vector3(-0.4, 0.91, 0.6), 0xc9c2ab)
	o.mug(Vector3(-0.3, 0.91, 0.45), 0x8a3a2c)
	o.toolbox(Vector3(-0.33, 0.91, -0.3))
	k.mat = 0.8 # a pot of coffee on a hot plate
	k.box(0.3, 0.06, 0.3, -0.3, 0.91, 0.05, 0x2a3136)
	k.cyl(0.07, 0.1, 0.2, -0.3, 0.97, 0.05, 0x9aa5a8, 10)
	k.mat = 0.5
	o.on_wall("x0", -7.0)
	o.fire_point(1.4)
	o.on_wall("x0", 5.4)
	o.fuses(-0.8, 1.2)
	o.gauges(0.3, 1.3, 3, 2, 0.1)
	o.hose(1.6)
	o.on_wall("x0", 0)
	o.cage(Vector3(0, 3.6, -5.2), 0xff9a5a)
	# things on the floor
	o.at(-42.9, 0.9)
	o.bucket(0, 0)
	o.at(-42.9, 7.2)
	o.solid(-0.9, -0.5, 0.7, 0.9)
	o.barrel(-0.4, 0.3)
	o.barrel(0.3, 0.45, 0x8a4a2c)
	o.barrel(-0.1, -0.2, 0x5a5f52)
	o.at(-30.4, 7.2)
	o.solid(-0.6, -0.4, 1.3, 0.9)
	o.crate(0.8, 0.4, 0.9)
	o.crate(-0.05, 0.4, 0.7, 0.2)
	o.crate(0.75, 0.35, 0.6, -0.3, 0.72)
	o.at(0, 0) # oil that nobody cleaned
	for p: Array in [[-36.2, -3.6, 0.5], [-35.7, -3.3, 0.25], [-40.6, 3.6, 0.35], [-32.2, 3.9, 0.3]]:
		k.mat = 0.95
		k.cyl(p[2], p[2], 0.002, p[0], 0.004, p[1], 0x0c0e0f, 11)
		k.mat = 0.5
	k.box(13.4, 0.003, 0.06, -36.7, 0.003, -2.7, ShipRoom.OCHRE)
	k.box(13.4, 0.003, 0.06, -36.7, 0.003, 4.0, ShipRoom.OCHRE)
	# lamps: warm red over the engine, a little plain light over the way
	for x: float in [-40.5, -32.6]:
		o.at(x, 0.2)
		o.shade(Vector3(0, 5.9, 0), 0x59332a, 0.34)
		o.light(0, 4.9, 0, Color(1.0, 0.60, 0.36), 13.0, 4.6)
	if o.state in ["ok", "bad"]:
		o.at(-36.6, -4.2)
		o.light(0, 1.2, 0, Color(1.0, 0.30, 0.14) if o.item == "old_engine" else Color(0.45, 0.75, 1.0), 6.0, 1.1)
	o.at(-37, 5.0)
	o.light(0, 2.1, 0, Color(1.0, 0.62, 0.36), 6.5, 1.0)
	o.at(-30.6, -0.8)
	o.light(0, 2.7, 0, Color(1.0, 0.76, 0.5), 4.5, 1.0)
	o.fire_at = Vector3(-33.4, o.y, 5.2)
	if not o.sparks: o.spark_at = Vector3(-29.7, o.y + 1.8, 0.6)
	o.alarm_at = Vector3(-29.3, o.y + 5.6, -2.0)


const RUST_PIPE := 0x7a4a36
const Site := preload("res://ship/rooms/site.gd")


## The engine bed, a place for shipbuilding: what stands on it now
static func _bed(o: ShipRoom) -> void:
	var k := o.k
	match o.item:
		"old_engine": _old(o)
		"big_engine": _big(o)
	Site.after(o, Vector3(-35.4, 0, -6.2), 5.2)
	o.part(0)
	o.at(-35.4, -6.25)
	if o.state in ["empty", "junk"] or o.state == "build" and o.step == 0: _foundation(o)
	if o.state == "junk": _scrap(o)
	if o.state == "build":
		if o.step < 3:
			Site.scaffold(o, -37.9, -4.75, 3.2, 0.62, 1.9)
			Site.scaffold(o, -32.6 if o.step < 2 else -32.4, -4.75, 2.6, 0.62, 1.9)
		Site.plates(o, -30.1, -4.6, 1.3, 1.0, [9, 7, 5, 2][o.step])
		Site.lamp_stand(o, -41.2, -4.3, -0.7, 3.4, 2.1)
		if o.step < 2: Site.lamp_stand(o, -30.0, -7.2, PI, 2.4, 2.1)
		Site.cart(o, -42.6, -4.4)
	# the sign, on two legs before the bed
	o.at(-37.0, -4.4, -PI / 2)
	o.solid(-0.08, -0.45, 0.02, 0.45)
	for s in [-0.36, 0.36]: k.box(0.04, 0.86, 0.04, 0.02, 0, s, 0x59646a)
	o.slot_sign(Vector3(0, 0.98, 0), "engine", o.state + " " + o.item)
	o.at(-35.4, -6.25)
	_crane(o)


static func _old(o: ShipRoom) -> void:
	var k := o.k
	o.at(-35.4, -6.25) # x along the engine, z to the way of the people
	o.solid(-4.3, -1.6, 4.3, 1.55)
	o.part(1)
	k.box(8.7, 0.35, 3.0, 0, 0, 0, 0x2f3638)
	k.box(8.75, 0.05, 3.05, 0, 0.33, 0, 0x454d4e)
	k.soft(8.3, 1.3, 2.3, 0, 0.38, 0, GREEN, 0.06)
	k.soft(8.1, 0.75, 1.7, 0, 1.68, 0, GREEN2, 0.05)
	for i in 6:
		o.part(2 if i < 4 else 3)
		var x := -3.4 + i * 1.36
		# a door in the side for each cylinder
		k.soft(0.98, 0.9, 0.08, x, 0.55, 1.18, 0x57796a, 0.03)
		k.bolts(Vector3(x - 0.42, 0.64, 1.24), Vector3(x + 0.42, 0.64, 1.24), 4, 0.05)
		k.bolts(Vector3(x - 0.42, 1.36, 1.24), Vector3(x + 0.42, 1.36, 1.24), 4, 0.05)
		k.mat = 0.8
		k.ring(Vector3(x, 1.0, 1.29), Vector3(0, 0, 1), 0.13, 0.018, ShipRoom.RED if i % 2 else ShipRoom.BRASS, 12, 5)
		k.block(Vector3(0.25, 0.025, 0.02), Vector3(x, 1.0, 1.28), ShipRoom.LIGHT)
		k.mat = 0.5
		# head, springs, pipes
		k.soft(1.0, 0.55, 1.3, x, 2.43, 0, 0x5f6f68, 0.05)
		k.bolts(Vector3(x - 0.4, 2.99, 0.5), Vector3(x + 0.4, 2.99, 0.5), 3, 0.08)
		k.bolts(Vector3(x - 0.4, 2.99, -0.5), Vector3(x + 0.4, 2.99, -0.5), 3, 0.08)
		k.mat = 0.9
		for s in [-0.22, 0.22]:
			k.cyl(0.07, 0.07, 0.24, x + s, 2.98, 0.12, 0xa3adb0, 8)
			k.rod(Vector3(x + s, 0.6 + 1.1, 0.98), Vector3(x + s, 3.2, 0.62), 0.028, 0xa3adb0, 6)
		k.rod(Vector3(x - 0.38, 3.2, 0.36), Vector3(x + 0.38, 3.2, 0.36), 0.045, ShipRoom.BRASS, 7)
		k.mat = 0.5
		k.line([Vector3(x, 2.7, -0.62), Vector3(x, 2.75, -1.0), Vector3(x, 3.3, -1.1)], 0.14, WRAP, 8)
		k.mat = 0.8
		k.line([Vector3(x + 0.34, 1.9, 0.86), Vector3(x + 0.34, 2.3, 0.95), Vector3(x + 0.34, 2.6, 0.67)], 0.022, 0xb87a3a, 5)
		k.mat = 0.5
		for j in 2: # the arms on top go up and down
			var m := o.move(Vector3(x - 0.22 + j * 0.44, 3.25, 0.36), "swing", Vector3.RIGHT, 7.0, 0.16, i * 1.05 + j * 2.6, "engine")
			m.mat = 0.9
			m.block(Vector3(0.1, 0.07, 0.62), Vector3.ZERO, 0xc0563a if j else 0x9aa5a8)
			m.cyl(0.05, 0.05, 0.08, 0, 0.02, 0.27, ShipRoom.BRASS, 7)
	o.part(3)
	# exhaust: one large wrapped pipe to the stairs, where it goes up to the funnel
	k.rod(Vector3(-8.6, 3.45, -1.1), Vector3(3.9, 3.45, -1.1), 0.33, WRAP, 12)
	for i in 9: k.ring(Vector3(-7.4 + i * 1.36, 3.45, -1.1), Vector3.RIGHT, 0.335, 0.03, 0x59646a, 12, 4)
	k.rod(Vector3(-8.7, 3.45, -1.1), Vector3(-8.4, 3.45, -1.1), 0.5, 0x59646a, 12)
	for i in 4: k.rod(Vector3(-6.7 + i * 2.6, 3.7, -1.1), Vector3(-6.7 + i * 2.6, o.h, -1.1), 0.02, 0x2a3136, 4)
	o.part(3)
	# cooling pipes along the foot
	k.mat = 0.7
	k.rod(Vector3(-4.0, 0.46, 1.36), Vector3(4.2, 0.46, 1.36), 0.075, 0x4c6a7a, 8)
	k.rod(Vector3(-4.0, 1.78, 1.02), Vector3(4.2, 1.78, 1.02), 0.05, 0xb87a3a, 7)
	k.mat = 0.5
	o.part(3)
	# the turbo at the front end
	k.soft(0.6, 1.5, 1.6, 4.45, 0.35, 0, GREEN2, 0.05)
	k.ring(Vector3(4.55, 2.5, 0.1), Vector3.RIGHT, 0.42, 0.24, 0x6b7571, 16, 8)
	k.rod(Vector3(4.3, 2.5, 0.1), Vector3(4.85, 2.5, 0.1), 0.34, 0x4b5550, 14)
	k.rod(Vector3(4.85, 2.5, 0.1), Vector3(5.1, 2.5, 0.1), 0.26, 0x2a3136, 12, 0.34)
	k.line([Vector3(4.55, 2.9, 0.1), Vector3(4.55, 3.45, -0.3), Vector3(3.9, 3.45, -1.1)], 0.2, WRAP, 8)
	o.part(3)
	# fly wheel and shaft at the back end
	k.box(0.6, 0.5, 3.0, -4.75, 0, 0, 0x2f3638)
	o.solid(-5.2, -1.6, -4.3, 1.55)
	var w := o.move(Vector3(-4.75, 1.42, 0), "spin", Vector3.RIGHT, 5.0, 1.0, 0.0, "engine")
	w.mat = 0.75
	w.ring(Vector3.ZERO, Vector3.RIGHT, 1.16, 0.15, 0x7a857f, 30, 6)
	w.rod(Vector3(-0.2, 0, 0), Vector3(0.2, 0, 0), 0.26, 0x59646a, 12)
	for i in 6: w.block(Vector3(0.14, 1.05, 0.13), Vector3(0, cos(i * PI / 3) * 0.66, sin(i * PI / 3) * 0.66), 0x6a7570, Vector3(i * PI / 3, 0, 0))
	w.mat = 0.2
	w.block(Vector3(0.32, 0.12, 0.26), Vector3(0, 1.17, 0), ShipRoom.HOT)
	k.prism([Vector2(-5.05, 0), Vector2(-4.45, 0), Vector2(-4.45, 1.0), Vector2(-5.05, 1.0)], 1.42, 1.5, ShipRoom.OCHRE) # the guard before the wheel
	for i in 5: k.box(0.62, 0.05, 0.02, -4.75, 0.12 + i * 0.18, 1.5, 0x2a3136)
	var s := o.move(Vector3(-6.7, 1.42, 0), "spin", Vector3.RIGHT, 5.0, 1.0, 0.0, "engine")
	s.mat = 1.0
	s.rod(Vector3(-1.9, 0, 0), Vector3(1.8, 0, 0), 0.14, 0x9aa5a8, 12)
	for x: float in [-1.0, 0.7]: s.rod(Vector3(x - 0.1, 0, 0), Vector3(x + 0.1, 0, 0), 0.27, 0x6a7570, 10)
	s.mat = 0.2
	s.block(Vector3(3.6, 0.02, 0.05), Vector3(0, 0.135, 0), ShipRoom.OCHRE)
	for x: float in [-6.1, -8.1]:
		k.soft(0.4, 1.3, 0.8, x, 0, 0, GREEN2, 0.04)
		k.soft(0.5, 0.35, 0.6, x, 1.28, 0, 0x59646a, 0.05)
	k.rod(Vector3(-8.65, 1.42, 0), Vector3(-8.45, 1.42, 0), 0.5, 0x59646a, 14)
	o.solid(-8.6, -0.5, -5.2, 0.5)
	o.sign_at(Vector3(0.0, 0.2, 1.52), -PI / 2, "OLD MARTHA", 0.24, 0xe8d8a8, 0x7a2018)

## Only the steel under the engine, with bolts that wait
static func _foundation(o: ShipRoom) -> void:
	var k := o.k
	if o.state != "build": o.solid(-4.3, -1.6, 4.3, 1.55)
	k.box(8.7, 0.35, 3.0, 0, 0, 0, 0x2f3638)
	k.box(8.75, 0.05, 3.05, 0, 0.33, 0, 0x454d4e)
	for z in [-0.95, 0.95]:
		k.box(8.3, 0.16, 0.34, 0, 0.38, z, 0x59646a)
		for i in 9:
			k.mat = 1.0
			k.rod(Vector3(-3.8 + i * 0.95, 0.54, z), Vector3(-3.8 + i * 0.95, 0.72, z), 0.035, 0x9aa5a8, 6)
			k.rod(Vector3(-3.8 + i * 0.95, 0.54, z), Vector3(-3.8 + i * 0.95, 0.59, z), 0.065, 0x8d8478, 6)
			k.mat = 0.5
	Site.water(o, [[0.6, 0.0, 0.7]])
	k.mat = 0.3
	for i in 13: k.box(0.36, 0.004, 0.07, -4.0 + i * 0.67, 0.382, 0.55, ShipRoom.OCHRE)
	k.mat = 0.5
	if o.state == "build": return
	# the pipes of the old engine end here
	k.line([Vector3(-8.6, 3.45, -1.1), Vector3(-3.6, 3.45, -1.1), Vector3(-3.2, 3.4, -1.1)], 0.33, WRAP, 12)
	k.rod(Vector3(-3.25, 3.41, -1.1), Vector3(-3.2, 3.4, -1.1), 0.36, 0x59646a, 12)
	for i in 3: k.rod(Vector3(-7.9 + i * 2.0, 3.7, -1.1), Vector3(-7.9 + i * 2.0, o.h, -1.1), 0.02, 0x2a3136, 4)
	for i in 3:
		k.mat = 0.7
		k.line([Vector3(1.0 + i * 0.5, 2.6 - i * 0.2, -1.7), Vector3(1.0 + i * 0.5, 2.6 - i * 0.2, -1.2), Vector3(1.0 + i * 0.5, 2.2 - i * 0.2, -1.1)], 0.06, [0x4c6a7a, 0x8a7434, 0x7a4a36][i], 7)
		k.mat = 0.5
	k.mat = 1.0 # the shaft that turns nothing
	k.rod(Vector3(-8.5, 1.42, 0), Vector3(-5.6, 1.42, 0), 0.14, 0x8d8478, 12)
	k.rod(Vector3(-5.62, 1.42, 0), Vector3(-5.5, 1.42, 0), 0.3, 0x6a7570, 12)
	k.mat = 0.5
	for x: float in [-6.1, -8.1]:
		k.soft(0.4, 1.3, 0.8, x, 0, 0, GREEN2, 0.04)
		k.soft(0.5, 0.35, 0.6, x, 1.28, 0, 0x59646a, 0.05)
	o.solid(-8.6, -0.5, -5.2, 0.5)
	if o.state == "empty": o._label("FREE", Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(-1.6, 0.392, 0.0)), 0.75, 0xd8a83a, 0x454d4e)


static func _scrap(o: ShipRoom) -> void:
	var k := o.k
	for i in 26:
		var p := Vector3(o.dice.randf_range(-3.6, 3.6), 0.5, o.dice.randf_range(-1.0, 1.0))
		p.y += maxf(0.0, 0.8 - absf(p.x) * 0.25) * o.dice.randf()
		var a := Vector3(o.dice.randf(), o.dice.randf() * 3.0, o.dice.randf())
		var c: int = [0x6b4a34, 0x59646a, 0x4a6a55, 0x3a2f28, 0x7a4530][i % 5]
		if i % 3 == 0: k.rod(p, p + Basis.from_euler(a) * Vector3(1.2, 0.2, 0), 0.07, c, 7)
		else: k.block(Vector3(0.7, 0.24, 0.5) * o.dice.randf_range(0.6, 1.4), p, c, a)


## GOLIATH: twelve cylinders in two rows, two turbos, and windows to see the crank turn
static func _big(o: ShipRoom) -> void:
	var k := o.k
	const NAVY := 0x2c4a66
	const NAVY2 := 0x223a52
	const WHITE := 0xc8cabf
	const CHROME := 0xb9c4c8
	o.at(-35.4, -6.25)
	o.solid(-4.3, -1.6, 4.3, 1.55)
	o.solid(-5.2, -1.6, -4.3, 1.55)
	o.part(1)
	k.box(8.7, 0.35, 3.0, 0, 0, 0, 0x2f3638)
	k.box(8.75, 0.05, 3.05, 0, 0.33, 0, 0x454d4e)
	k.soft(8.4, 0.42, 2.3, 0, 0.38, 0, 0x1f2a33, 0.05)
	k.box(8.3, 0.86, 1.5, 0, 0.8, -0.35, 0x1f2a33) # behind the windows
	for i in 7: # the frames between the windows
		k.soft(0.4, 0.95, 2.4, -4.0 + i * 1.333, 0.78, 0, NAVY, 0.05)
		k.bolts(Vector3(-4.0 + i * 1.333, 0.9, 1.21), Vector3(-4.0 + i * 1.333, 1.6, 1.21), 4, 0.05)
	k.soft(8.4, 0.5, 2.4, 0, 1.7, 0, NAVY, 0.06)
	k.box(8.42, 0.07, 2.44, 0, 1.92, 0, ShipRoom.OCHRE)
	k.box(8.42, 0.05, 0.05, 0, 0.8, 1.2, ShipRoom.OCHRE)
	for i in 6: # lamps in the windows, so that the crank can be seen
		o.glow.box(0.7, 0.03, 0.03, -3.333 + i * 1.333, 1.62, 0.95, 0xbfe4ff)
	var c := o.move(Vector3(0, 1.2, 0.72), "spin", Vector3.RIGHT, 4.2, 1.0, 0.0, "engine")
	c.mat = 1.0
	c.rod(Vector3(-4.1, 0, 0), Vector3(4.1, 0, 0), 0.075, CHROME, 8)
	for i in 6:
		var a := i * TAU / 3.0 + (0.5 if i > 2 else 0.0)
		var out := Vector3(0, cos(a), sin(a))
		var x := -3.333 + i * 1.333
		for s in [-0.2, 0.2]: c.block(Vector3(0.1, 0.62, 0.2), Vector3(x + s, 0, 0) - out * 0.06, 0x7f8b90, Vector3(a, 0, 0))
		c.rod(Vector3(x - 0.17, 0, 0) + out * 0.2, Vector3(x + 0.17, 0, 0) + out * 0.2, 0.07, ShipRoom.BRASS, 8)
	# two rows of heads that lean to the sides
	for i in 6:
		o.part(2 if i < 4 else 3)
		var x := -3.4 + i * 1.36
		for s: float in [1.0, -1.0]:
			k.xf = o.side * Transform3D(Basis(Vector3.RIGHT, s * 0.5), Vector3(x, 1.95, s * 0.35))
			k.soft(1.06, 0.62, 0.86, 0, 0.0, 0, NAVY2, 0.04)
			k.soft(1.14, 0.42, 0.94, 0, 0.62, 0, WHITE, 0.05)
			for q in 4: k.box(1.16, 0.025, 0.96, 0, 0.12 + q * 0.12, 0, NAVY)
			if s < 0.0: continue
			k.mat = 1.0
			for q in [-0.36, 0.36]: k.cyl(0.055, 0.055, 0.1, q, 1.04, 0.26, CHROME, 7)
			k.cyl(0.1, 0.12, 0.16, 0, 1.04, -0.05, ShipRoom.BRASS, 9)
			k.line([Vector3(0, 1.18, -0.05), Vector3(0.12, 1.4, -0.12), Vector3(0.3, 1.32, -0.42)], 0.022, 0xb87a3a, 5)
			k.mat = 0.5
			k.soft(0.5, 0.2, 0.04, 0, 0.72, 0.47, [ShipRoom.RED, ShipRoom.OCHRE][i % 2], 0.01)
		k.xf = o.side
		o._label(str(i + 1), Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(x - 0.42, 2.6, 0.35 + 0.92 )), 0.16, ShipRoom.CREAM, 0x222a30)
		var m := o.move(Vector3(x, 3.02, 0.92), "bob", Vector3(0, 0.88, 0.48), 8.4, 0.075, i * TAU / 6.0 * 5.0, "engine")
		m.mat = 1.0
		for q in [-0.24, 0.24]:
			m.rod(Vector3(q, -0.12, -0.06), Vector3(q, 0.1, 0.06), 0.035, CHROME, 7)
			m.rod(Vector3(q, 0.1, 0.06), Vector3(q, 0.16, 0.09), 0.065, 0xc0563a, 8)
		m.rod(Vector3(-0.3, 0.02, 0.01), Vector3(0.3, 0.02, 0.01), 0.024, ShipRoom.BRASS, 6)
	# the air pipe between the rows, and the exhaust to the funnel
	o.part(3)
	k.mat = 0.95
	k.rod(Vector3(-3.9, 3.0, 0), Vector3(3.9, 3.0, 0), 0.27, CHROME, 14)
	for i in 6: k.ring(Vector3(-3.4 + i * 1.36, 3.0, 0), Vector3.RIGHT, 0.28, 0.03, 0x7f8b90, 14, 4)
	k.mat = 0.5
	o.part(3)
	k.rod(Vector3(-8.6, 3.45, -1.1), Vector3(3.9, 3.45, -1.1), 0.36, WRAP, 12)
	for i in 9: k.ring(Vector3(-7.4 + i * 1.36, 3.45, -1.1), Vector3.RIGHT, 0.365, 0.03, 0x59646a, 12, 4)
	k.rod(Vector3(-8.7, 3.45, -1.1), Vector3(-8.4, 3.45, -1.1), 0.5, 0x59646a, 12)
	for i in 4: k.rod(Vector3(-6.7 + i * 2.6, 3.7, -1.1), Vector3(-6.7 + i * 2.6, o.h, -1.1), 0.02, 0x2a3136, 4)
	# a turbo over the front end, with its wheel open to the player
	o.part(3)
	k.soft(0.6, 1.9, 1.7, 4.45, 0.35, 0, NAVY2, 0.05)
	k.mat = 0.8
	k.ring(Vector3(4.55, 2.85, 0.35), Vector3(0.5, 0, 0.87), 0.46, 0.25, 0x8b979b, 18, 8)
	k.rod(Vector3(4.47, 2.85, 0.2), Vector3(4.6, 2.85, 0.43), 0.34, 0x1a1f22, 14)
	k.ring(Vector3(4.68, 2.85, 0.58), Vector3(0.5, 0, 0.87), 0.4, 0.05, ShipRoom.OCHRE, 18, 6)
	k.line([Vector3(4.55, 3.1, 0.3), Vector3(4.4, 3.35, 0.0), Vector3(3.9, 3.0, 0)], 0.2, CHROME, 9)
	k.mat = 0.5
	var f := o.move(Vector3(4.66, 2.85, 0.54), "spin", Vector3(0.5, 0, 0.866).normalized(), 13.0, 1.0, 0.0, "engine")
	f.mat = 1.0
	var face := Basis(Vector3(0.866, 0, -0.5), Vector3.UP, Vector3(0.5, 0, 0.866))
	f.rod(face * Vector3(0, 0, -0.06), face * Vector3(0, 0, 0.09), 0.08, ShipRoom.BRASS, 8, 0.03)
	for i in 9:
		var a := i * TAU / 9.0
		f.xf = Transform3D(face * Basis(Vector3.BACK, a), Vector3.ZERO)
		f.block(Vector3(0.12, 0.29, 0.014), Vector3(0, 0.2, 0), CHROME, Vector3(0, 0.6, 0))
	f.xf = Transform3D()
	# the board of the engine, with real gauges
	o.part(3)
	k.soft(1.5, 0.62, 0.12, 3.25, 1.02, 1.33, 0x3f4a4f, 0.02)
	for i in 4: o._dial(Transform3D(Basis(), Vector3(2.72 + i * 0.35, 1.45, 1.4)), 0.12, 0.3 + 0.14 * i)
	for i in 6: o._lamp(Transform3D(Basis(), Vector3(2.65 + i * 0.24, 1.16, 1.4)), [0x74d060, 0x74d060, 0x4fd6c6, 0x74d060, 0xffa040, 0x4fd6c6][i], 1.0 if i != 4 else 0.5, 0.4, 0.07)
	# fly wheel in a yellow cage, and the shaft
	o.part(3)
	k.box(0.6, 0.5, 3.0, -4.75, 0, 0, 0x2f3638)
	var w := o.move(Vector3(-4.75, 1.5, 0), "spin", Vector3.RIGHT, 4.2, 1.0, 0.0, "engine")
	w.mat = 0.9
	w.ring(Vector3.ZERO, Vector3.RIGHT, 1.2, 0.19, 0x8b979b, 30, 6)
	w.rod(Vector3(-0.2, 0, 0), Vector3(0.2, 0, 0), 0.34, NAVY, 14)
	for i in 5: w.block(Vector3(0.16, 1.02, 0.2), Vector3(0, cos(i * TAU / 5) * 0.68, sin(i * TAU / 5) * 0.68), 0x6a7570, Vector3(i * TAU / 5, 0, 0))
	for i in 10:
		w.mat = 0.2
		w.block(Vector3(0.4, 0.13, 0.1), Vector3(0, cos(i * TAU / 10) * 1.28, sin(i * TAU / 10) * 1.28), ShipRoom.OCHRE if i % 2 else ShipRoom.BLACK, Vector3(i * TAU / 10, 0, 0))
	k.mat = 0.6
	for x in [-5.08, -4.42]: k.ring(Vector3(x, 1.5, 0), Vector3.RIGHT, 1.46, 0.03, ShipRoom.OCHRE, 26, 5)
	for i in 14: k.rod(Vector3(-5.08, 1.5 + cos(i * TAU / 14) * 1.46, sin(i * TAU / 14) * 1.46), Vector3(-4.42, 1.5 + cos(i * TAU / 14) * 1.46, sin(i * TAU / 14) * 1.46), 0.016, ShipRoom.OCHRE, 5)
	k.mat = 0.5
	var s := o.move(Vector3(-6.7, 1.42, 0), "spin", Vector3.RIGHT, 4.2, 1.0, 0.0, "engine")
	s.mat = 1.0
	s.rod(Vector3(-1.9, 0, 0), Vector3(1.8, 0, 0), 0.19, CHROME, 12)
	for x: float in [-1.0, 0.7]: s.rod(Vector3(x - 0.1, 0, 0), Vector3(x + 0.1, 0, 0), 0.31, 0x6a7570, 10)
	s.mat = 0.2
	s.block(Vector3(3.6, 0.02, 0.05), Vector3(0, 0.185, 0), ShipRoom.OCHRE)
	for x: float in [-6.1, -8.1]:
		k.soft(0.4, 1.3, 0.8, x, 0, 0, NAVY2, 0.04)
		k.soft(0.5, 0.35, 0.6, x, 1.28, 0, 0x59646a, 0.05)
	k.rod(Vector3(-8.65, 1.42, 0), Vector3(-8.45, 1.42, 0), 0.5, 0x59646a, 14)
	o.solid(-8.6, -0.5, -5.2, 0.5)
	# cooling pipes along the foot, thick as a leg
	o.part(3)
	k.mat = 0.75
	k.rod(Vector3(-4.0, 0.5, 1.38), Vector3(4.2, 0.5, 1.38), 0.1, 0x3f7f9a, 9)
	for i in 6: k.line([Vector3(-3.95 + i * 1.333, 0.5, 1.38), Vector3(-3.95 + i * 1.333, 0.74, 1.34), Vector3(-3.95 + i * 1.333, 0.8, 1.15)], 0.045, 0x3f7f9a, 6)
	k.mat = 0.5
	o.sign_at(Vector3(0.9, 2.14, 1.24), -PI / 2, "GOLIATH", 0.3, 0xe8d8a8, 0x1a2a3a)


## A crane on a rail over the engine
static func _crane(o: ShipRoom) -> void:
	var k := o.k
	k.box(11.0, 0.24, 0.12, -1.0, 6.7, 0.3, ShipRoom.OCHRE)
	k.box(11.0, 0.04, 0.3, -1.0, 6.68, 0.3, ShipRoom.OCHRE)
	k.box(0.5, 0.3, 0.36, 2.4, 6.36, 0.3, 0x3f4a4f)
	k.mat = 0.8
	for z in [0.22, 0.38]: k.rod(Vector3(2.4, 4.7, z), Vector3(2.4, 6.4, z), 0.016, 0x2a3136, 4)
	k.ring(Vector3(2.4, 4.6, 0.3), Vector3(0, 0, 1), 0.12, 0.03, 0x59646a, 10, 5)
	k.mat = 0.5


static func _generators(o: ShipRoom) -> void:
	var k := o.k
	for i in 2:
		o.at([-40.0, -34.0][i], 6.55)
		o.solid(-1.75, -0.75, 1.75, 0.8)
		var c: int = [0x46606a, 0x8a7434][i]
		k.box(3.5, 0.22, 1.5, 0, 0, 0, 0x2f3638)
		k.soft(1.6, 1.05, 1.1, -0.85, 0.24, 0, c, 0.05)
		k.soft(1.5, 0.25, 0.7, -0.85, 1.29, 0, c - 0x101010, 0.04)
		for j in 4:
			k.mat = 0.8
			k.cyl(0.05, 0.05, 0.14, -1.4 + j * 0.36, 1.54, 0.1, 0xb87a3a, 7)
			k.mat = 0.5
			k.box(0.24, 0.5, 0.03, -1.42 + j * 0.38, 0.45, -0.56, c - 0x181818)
		k.box(0.12, 1.2, 1.3, -1.7, 0.24, 0, 0x2a3136) # the cooler
		for j in 8: k.box(0.02, 0.03, 1.1, -1.77, 0.34 + j * 0.13, 0, 0x6b7579)
		k.mat = 0.7
		k.rod(Vector3(0.1, 0.8, 0), Vector3(1.5, 0.8, 0), 0.5, 0x6b7571, 14)
		for j in 6: k.ring(Vector3(0.3 + j * 0.2, 0.8, 0), Vector3.RIGHT, 0.5, 0.025, 0x59646a, 14, 4)
		k.mat = 0.5
		k.soft(0.5, 0.42, 0.5, 0.8, 1.3, 0, 0x3f4a4f, 0.03)
		o._dial(Transform3D(Basis(Vector3.UP, PI), Vector3(0.68, 1.52, -0.27)), 0.09, 0.4 + i * 0.3)
		o._dial(Transform3D(Basis(Vector3.UP, PI), Vector3(0.92, 1.52, -0.27)), 0.09, 0.7 - i * 0.2)
		k.line([Vector3(-0.85, 1.5, 0.2), Vector3(-0.85, 2.4, 0.4), Vector3(-0.85, 2.6, 1.3)], 0.09, WRAP, 7)
		k.cable(Vector3(0.8, 1.7, 0.1), Vector3(1.6, 3.4, 1.4), 0.4, 0.03, ShipRoom.BLACK)
		o.sign_at(Vector3(0.0, 1.5, -0.56) + Vector3(-0.85, -0.55, 0), PI / 2, ["GEN 1", "GEN 2"][i], 0.15)
		var f := o.move(Vector3(-1.82, 0.86, 0), "spin", Vector3.RIGHT, 9.0, 1.0, i)
		f.mat = 0.8
		for j in 5: f.block(Vector3(0.02, 0.4, 0.13), Vector3(0, cos(j * TAU / 5) * 0.26, sin(j * TAU / 5) * 0.26), 0x9aa5a8, Vector3(j * TAU / 5, 0.5, 0))
	k.mat = 0.5
	# the day tank under the roof
	o.at(-37, 7.0)
	k.rod(Vector3(-4.2, 5.9, 0), Vector3(3.6, 5.9, 0), 0.85, 0x6d5a40, 16)
	for i in 4: k.ring(Vector3(-3.4 + i * 2.1, 5.9, 0), Vector3.RIGHT, 0.86, 0.04, 0x4b575b, 16, 4)
	k.line([Vector3(-2, 5.1, 0), Vector3(-2, 3.6, 0.3), Vector3(-2, 3.6, 1.1)], 0.06, 0x8a7434, 7)
	o.sign_at(Vector3(-0.3, 5.7, -0.86), PI / 2, "FUEL", 0.34, 0x1a1c18, ShipRoom.OCHRE)


## The board at the front wall. The left part is the console of the station "Power"
static func _board(o: ShipRoom) -> void:
	var k := o.k
	o.at(-30.4, -2.0)
	o.console("POWER", "engine", 1.3, 0.73, 0.5)
	o.on_wall("x1", 0.9)
	o.solid(-0.55, -1.5, 0, 1.0)
	k.soft(0.5, 0.95, 2.5, -0.27, 0.0, -0.25, 0x4e5a5f, 0.03)
	k.prism([Vector2(-0.62, 0.95), Vector2(0, 0.95), Vector2(0, 1.12), Vector2(-0.35, 1.12)], -1.5, 1.0, ShipRoom.DARK)
	k.box(0.02, 0.05, 2.5, -0.625, 0.93, -0.25, ShipRoom.HOT)
	k.box(0.2, 1.3, 2.5, -0.1, 1.1, -0.25, 0x3f4a4f)
	for i in 7:
		for j in 2: o._dial(ShipRoom.panel(Vector3(-0.21, 1.58 + j * 0.42, -1.25 + i * 0.335), 0), 0.12, o.dice.randf_range(0.25, 0.85))
	for i in 9:
		o._lamp(ShipRoom.panel(Vector3(-0.21, 1.28, -1.3 + i * 0.26), 0), [0x74d060, 0x74d060, 0xffa040, 0x74d060, 0xff5040][i % 5], [1.0, 1.0, 0.5, 1.0, 0.1][i % 5], 0.4, 0.07)
	for i in 5: # large levers
		k.box(0.2, 0.02, 0.06, -0.48, 1.05, -1.2 + i * 0.42, ShipRoom.BLACK)
		k.mat = 0.9
		k.rod(Vector3(-0.48, 1.0, -1.2 + i * 0.42), Vector3(-0.56 + (i % 3) * 0.06, 1.3, -1.2 + i * 0.42), 0.014, ShipRoom.LIGHT, 6)
		k.mat = 0.2
		k.rod(Vector3(-0.56 + (i % 3) * 0.06, 1.28, -1.2 + i * 0.42), Vector3(-0.57 + (i % 3) * 0.06, 1.4, -1.2 + i * 0.42), 0.03, [ShipRoom.RED, ShipRoom.HOT, 0x2c6a3c][i % 3], 7)
		k.mat = 0.5
	o.sign_at(Vector3(-0.2, 2.5, -0.25), 0.0, "KEEP HER RUNNING", 0.16, 0xe8d8a8, 0x26302c)
	for i in 6:
		k.rod(Vector3(-0.1, 2.4, -1.3 + i * 0.42), Vector3(-0.1, 4.2, -1.3 + i * 0.42), 0.03, [ShipRoom.BLACK, 0x4a2a22, 0x2a3a40][i % 3], 5)
	o.on_wall("x1", 0)
	o.clock(-3.6, 2.4)
	o.fuses(-4.6, 1.3)
	o.fuses(-5.3, 1.3)
	o.lifebelt(4.9, 1.8)


static func _catwalk(o: ShipRoom) -> void:
	var k := o.k
	o.at(-36.5, 2.6, 0.0, ShipPlan.HOLD - o.y)
	k.mat = ShipRoom.TREAD
	k.box(15.0, 0.05, 1.4, 0, -0.05, 0, 0x4b5559)
	k.mat = 0.5
	for i in 20: k.box(0.05, 0.1, 1.44, -7.3 + i * 0.77, -0.15, 0, 0x39434a)
	for z in [-0.7, 0.7]:
		k.box(15.0, 0.22, 0.06, 0, -0.24, z, ShipRoom.OCHRE)
		o.rail([Vector3(-7.5, 0, z), Vector3(7.5, 0, z)])
		for i in 5: k.rod(Vector3(-6.2 + i * 3.1, 0.0, z), Vector3(-6.2 + i * 3.1, 3.0, z), 0.028, 0x59646a, 6)
	o.sign_at(Vector3(6.4, -0.45, -0.74), -PI / 2 + PI, "MIND YOUR HEAD", 0.16, 0x1a1c18, ShipRoom.OCHRE)
