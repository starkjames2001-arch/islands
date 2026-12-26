extends RefCounted
## The old holds: barracks, and the large room of two floors with dock and hangar.

const PIT := Rect2(-26.2, -9.5, 16.8, 5.4) ## the wet dock
const RAIL_Y := 5.15 ## the crane runs on beams at this height


static func build(o: ShipRoom) -> void:
	match o.id:
		"barracks": _barracks(o)
		"hangar": _hangar(o)
		"dock": _dock(o)


# ---------- barracks ----------

static func _barracks(o: ShipRoom) -> void:
	var k := o.k
	o.sky = 0.4
	o.rust = 0.6
	o.shell({"low": 0x4c5a3c, "high": 0x9a967c, "floor": 0x474a40, "roof": 0x6c6f5e, "line": 0x2f3a28, "beams": "z"})
	for z: float in [-7.6, 7.6]: # the soldier sleeps on the first bed, the other one sits on the edge of the second bed
		o.at(14.5, z)
		o.bunk(0x59633f, true)
		o.at(18.5, z)
		o.bunk(0x59633f, true, z > 0)
		o.at(16.5, z)
		o.solid(-0.75, -0.45, 0.75, 0.45)
		for s in [-1, 1]:
			k.soft(0.62, 1.95, 0.7, s * 0.36, 0, 0, 0x55624a, 0.02)
			k.box(0.5, 1.75, 0.02, s * 0.36, 0.12, -signf(z) * 0.36, 0x61704f)
			for j in 4: k.box(0.3, 0.018, 0.03, s * 0.36, 1.55 + j * 0.06, -signf(z) * 0.37, ShipRoom.BLACK)
			k.block(Vector3(0.14, 0.05, 0.02), Vector3(s * 0.36, 1.3, -signf(z) * 0.375), ShipRoom.CREAM)
	for w: String in ["z0", "z1"]:
		o.on_wall(w, 14.5)
		o.photos(0, 1.7, 4)
		o.on_wall(w, 18.5)
		o.photos(0.2, 1.7, 5)
	# weapons
	o.on_wall("x0", -3.4)
	o.bench(-0.9, 0.9, 0.75)
	k.box(0.03, 1.15, 1.9, -0.015, 1.1, 0, 0x3c4636)
	for i in 5: _rifle(o, Vector3(-0.08, 1.28 + i * 0.19, 0), 0.0)
	_rifle(o, Vector3(-0.4, 0.95, -0.15), PI / 2)
	for i in 5: o.spanner(Vector3(-0.55, 0.91, 0.3 + i * 0.09), 0.2 * i, 0.16)
	o.mug(Vector3(-0.2, 0.91, 0.72), 0x5a7a5a)
	o.sign_at(Vector3(-0.03, 2.34, 0), 0.0, "WEAPONS", 0.13, ShipRoom.CREAM, 0x2f3a28)
	o.on_wall("x1", -3.0) # rack with rifles that stand
	o.solid(-0.45, -1.5, 0, 1.5)
	k.box(0.42, 0.12, 3.0, -0.21, 0, 0, ShipRoom.WOOD2)
	k.box(0.06, 0.08, 3.0, -0.2, 0.86, 0, ShipRoom.WOOD2)
	for s in [-1.47, 0.0, 1.47]: k.box(0.36, 1.25, 0.06, -0.2, 0, s, ShipRoom.WOOD2)
	for i in 10:
		if i in [3, 8]: continue
		_rifle_up(o, Vector3(-0.24, 0.12, -1.28 + i * 0.28))
	for i in 4: # helmets on top
		k.mat = 0.2
		k.cyl(0.07, 0.15, 0.13, -0.2, 1.28, -1.1 + i * 0.7, [0x59633f, 0x59633f, 0x46525a, 0x59633f][i], 10)
		k.mat = 0.5
	k.box(0.4, 0.04, 3.0, -0.2, 1.24, 0, ShipRoom.WOOD2)
	# training place: mat, bag, weights, a bar
	o.at(14.8, 3.6)
	k.mat = 0.0
	k.soft(2.9, 0.05, 2.7, 0.0, 0.0, 0.2, 0x3a4f63, 0.02)
	k.soft(0.9, 0.055, 2.7, 0.1, 0.0, 0.2, 0x46606f, 0.02)
	o.solid(-1.0, -0.3, -0.4, 0.3)
	var bag := o.move(Vector3(-0.7, 2.85, 0), "swing", Vector3(0, 0, 1), 1.7, 0.035)
	bag.mat = 0.8
	for s in [-1, 1]: bag.rod(Vector3.ZERO, Vector3(s * 0.12, -0.95, 0), 0.01, ShipRoom.LIGHT, 5)
	bag.mat = 0.1
	bag.rod(Vector3(0, -0.95, 0), Vector3(0, -2.1, 0), 0.2, 0x7a2f22, 14)
	for q in [-1.05, -1.9]: bag.rod(Vector3(0, q, 0), Vector3(0, q - 0.08, 0), 0.207, 0x2a211b, 14)
	k.box(0.3, 0.05, 0.3, -0.7, 2.85, 0, 0x59646a)
	o.on_wall("x0", 5.7)
	o.solid(-0.55, -0.6, 0, 0.6)
	k.mat = 0.8
	for i in 2: k.rod(Vector3(-0.28, 0.32 + i * 0.4, -0.55), Vector3(-0.28, 0.32 + i * 0.4, 0.55), 0.018, ShipRoom.LIGHT, 6)
	for i in 2:
		for s in [-0.45, 0.45]:
			k.rod(Vector3(-0.28, 0.32 + i * 0.4, s - 0.05), Vector3(-0.28, 0.32 + i * 0.4, s + 0.05), 0.19 - i * 0.04, 0x2a3136, 14)
	for s in [-0.3, 0.3]: k.box(0.36, 0.95, 0.05, -0.28, 0, s, 0x59646a)
	k.mat = 0.5
	# a wall with orders, packs ready to go
	o.on_wall("x1", 4.6)
	o.notices(0.6, 1.1, 1.4, 0.95)
	o.hooks(-0.7, 3)
	o.on_wall("x1", 5.4)
	for i in 3:
		k.mat = 0.0
		k.soft(0.34, 0.55, 0.42, -0.24, 0, -0.5 + i * 0.5, [0x59633f, 0x6b6a45, 0x4c5a3c][i], 0.06)
		k.soft(0.12, 0.26, 0.3, -0.44, 0.05, -0.5 + i * 0.5, 0x4c5a3c, 0.04)
		k.rod(Vector3(-0.24, 0.6, -0.68 + i * 0.5), Vector3(-0.24, 0.6, -0.32 + i * 0.5), 0.07, 0x7d7252, 8)
		k.mat = 0.5
	o.solid(-0.48, -0.75, 0, 0.75)
	o.at(17.2, -4.9) # ammunition
	o.solid(-0.5, -0.35, 0.5, 0.35)
	for i in 5:
		k.soft(0.44, 0.24, 0.26, -0.25 + 0.48 * (i % 2), 0.25 * (i / 2), 0, 0x55624a, 0.01)
		k.box(0.3, 0.05, 0.27, -0.25 + 0.48 * (i % 2), 0.1 + 0.25 * (i / 2), 0, ShipRoom.OCHRE)
	for p: Array in [[16.0, -6.0], [16.4, -1.2], [16.0, 5.4]]:
		o.at(p[0], p[1])
		o.tubes(0, 0)
		o.light(0, 2.4, 0, ShipRoom.WARM, 7.0, 1.5)


static func _rifle(o: ShipRoom, p: Vector3, flat: float) -> void: # along z
	var k := o.k
	var old := k.xf
	k.xf = old * Transform3D(Basis(Vector3(0, 0, 1), flat), p)
	k.mat = 0.9
	k.block(Vector3(0.022, 0.022, 0.5), Vector3(0, 0.02, -0.45), 0x2a3136)
	k.block(Vector3(0.04, 0.07, 0.34), Vector3(0, 0, -0.05), 0x343d42)
	k.mat = 0.4
	k.block(Vector3(0.045, 0.05, 0.3), Vector3(0, -0.005, -0.36), 0x59633f)
	k.block(Vector3(0.04, 0.11, 0.3), Vector3(0, -0.03, 0.26), 0x59633f)
	k.block(Vector3(0.03, 0.15, 0.06), Vector3(0, -0.1, 0.06), 0x343d42, Vector3(0.3, 0, 0))
	k.block(Vector3(0.028, 0.16, 0.07), Vector3(0, -0.1, -0.12), 0x2a3136, Vector3(-0.2, 0, 0))
	k.xf = old
	k.mat = 0.5


static func _rifle_up(o: ShipRoom, p: Vector3) -> void:
	var old := o.k.xf
	o.k.xf = old * Transform3D(Basis(Vector3.RIGHT, PI / 2), p + Vector3(0, 0.4, 0))
	_rifle(o, Vector3.ZERO, PI / 2)
	o.k.xf = old


# ---------- both halves of the large room ----------

static func _hall(o: ShipRoom, pit := Rect2()) -> void:
	var k := o.k
	var x0 := o.r.position.x
	var x1 := o.r.end.x
	var gate: float = -22.0 if o.id == "dock" else 2.0
	var first := 0 if o.id == "dock" else 1
	o.sky = 0.45
	o.rust = 0.6
	o.fill = Color(0.85, 0.80, 0.74)
	var walls := {"low": 0x5a4a3c, "high": 0x8d8b7c, "dado": 1.4, "line": ShipRoom.OCHRE, "floor": 0x454c50, "roof": 0x4f5654, "beams": "z", "gap": 3.2, "tread": true,
		"skip": ["x1" if o.id == "dock" else "x0"], "holes": [["z0", gate - 4.2, gate + 4.2, 0.1, 5.0], ["z1", gate - 4.2, gate + 4.2, 0.1, 5.0]]}
	if pit.size.x > 0: walls["pit"] = pit
	o.shell(walls)
	# the large side doors: frame, the thickness of the side, and a shutter that rolls up. The door outside belongs to the ship model
	for i in 2:
		o.on_wall(["z0", "z1"][i], gate)
		var left := -1.0 if i == 0 else 1.0
		for s in [-1, 1]:
			k.box(0.3, 5.3, 0.35, -0.12, 0, s * 4.37, 0x59646a)
			k.box(1.3, 4.9, 0.04, 0.65, 0.1, s * 4.21, 0x3f4649)
			for j in 9: k.box(0.02, 0.28, 0.36, -0.28, 0.1 + j * 0.56, s * 4.37, ShipRoom.OCHRE if j % 2 else ShipRoom.BLACK)
		k.box(0.3, 0.4, 9.1, -0.12, 5.0, 0, 0x59646a)
		k.box(1.3, 0.04, 8.4, 0.65, 5.0, 0, 0x3f4649)
		k.mat = ShipRoom.TREAD
		k.box(1.35, 0.1, 8.4, 0.62, 0, 0, 0x4b555a)
		k.mat = 0.5
		k.rod(Vector3(0.25, 5.25, -4.3), Vector3(0.25, 5.25, 4.3), 0.24, 0x4b555a, 10)
		var d := o.move(Vector3(0.12, 5.0, 0), "roll", Vector3.UP, 0.0, 1.0, first + i * 2)
		for j in 14: d.box(0.05 + 0.03 * (j % 2), 0.352, 8.38, 0, -4.9 + j * 0.35, 0, 0x6b6f63 if j % 2 else 0x5f6459)
		d.box(0.1, 0.16, 8.38, -0.02, -4.9, 0, ShipRoom.OCHRE)
		o.sign_at(Vector3(-0.29, 5.2, 0), 0.0, ["PORT DOOR", "STARBOARD DOOR"][i] + (" 1" if o.id == "dock" else " 2"), 0.3, ShipRoom.CREAM, 0x7a2018)
		o._lamp(o.panel(Vector3(-0.3, 5.2, left * 1.6), 0), ShipRoom.RED, 0.4, 0.5, 0.12)
	o.at(0, 0) # posts at the walls, the beams for the crane, pipes
	for s in [-1, 1]:
		var z: float = s * 10.05
		var x := x0 + 0.5
		while x < x1:
			if absf(x - gate) > 4.7:
				k.box(0.3, o.h, 0.5, x, 0, s * 10.15, 0x59615f)
				k.box(0.5, 0.35, 1.2, x, RAIL_Y - 0.35, s * 9.6, 0x59615f)
			x += 3.4
		k.box(x1 - x0, 0.36, 0.28, (x0 + x1) / 2, RAIL_Y, z * 0.955, 0x8a6d2a)
		k.mat = 0.9
		k.box(x1 - x0, 0.07, 0.08, (x0 + x1) / 2, RAIL_Y + 0.36, z * 0.955, 0x7f8b90)
		k.mat = 0.7
		k.rod(Vector3(x0, 6.0, s * 9.0), Vector3(x1, 6.0, s * 9.0), 0.09, 0x77848a, 8)
		k.rod(Vector3(x0, 6.05, s * 8.7), Vector3(x1, 6.05, s * 8.7), 0.05, ShipRoom.RED, 7)
		k.mat = 0.5


static func _bay(o: ShipRoom, x: float, n: int) -> void: # the place of a tank
	var k := o.k
	o.at(x, 7.6)
	o.solid(-3.0, -1.75, 3.0, 1.75)
	for s in [-1, 1]:
		k.box(6.4, 0.004, 0.1, 0, 0.001, s * 1.95, ShipRoom.OCHRE)
		k.box(0.1, 0.004, 1.0, -3.2, 0.001, s * 1.45, ShipRoom.OCHRE)
		k.prism([Vector2(2.75, 0), Vector2(3.0, 0), Vector2(3.0, 0.2)], s * 1.0 - 0.2, s * 1.0 + 0.2, ShipRoom.OCHRE) # blocks for the wheels
	k.mat = 0.0
	k.box(1.4, 0.006, 0.9, 0.4, 0, 0.2, 0x22201d) # oil
	k.mat = 0.5
	o._label(str(n), Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(-0.6, 0.01, -2.35)), 0.5, ShipRoom.OCHRE, 0x454c50)


static func _crane(o: ShipRoom, x: float) -> void:
	var k := o.k
	o.at(x, 0)
	for s in [-0.45, 0.45]:
		k.box(0.22, 0.5, 19.0, s, RAIL_Y + 0.42, 0, 0xb8892a)
		k.box(0.3, 0.05, 19.0, s, RAIL_Y + 0.4, 0, 0x8a6d2a)
	for s in [-1, 1]:
		k.box(1.7, 0.34, 0.3, 0, RAIL_Y + 0.42, s * 9.55, ShipRoom.DARK)
		for i in 6: k.box(0.24, 0.3, 0.02, s * 0.0 - 0.7 + i * 0.28, RAIL_Y + 0.5, s * 9.38, ShipRoom.BLACK if i % 2 else ShipRoom.OCHRE)
	k.soft(1.2, 0.35, 1.0, 0, RAIL_Y + 0.2, -1.2, ShipRoom.DARK, 0.04)
	k.rod(Vector3(-0.4, RAIL_Y + 0.15, -1.2), Vector3(0.4, RAIL_Y + 0.15, -1.2), 0.18, 0x59646a, 10)
	k.mat = 0.8
	var hook := o.move(Vector3(0, RAIL_Y, -1.2), "swing", Vector3(1, 0, 0.3).normalized(), 0.8, 0.015)
	hook.mat = 0.8
	for s in [-0.09, 0.09]: hook.rod(Vector3(s, 0, 0), Vector3(s, -1.7, 0), 0.014, ShipRoom.LIGHT, 5)
	hook.mat = 0.5
	hook.soft(0.36, 0.42, 0.22, 0, -2.1, 0, 0xb8892a, 0.04)
	hook.mat = 0.9
	hook.ring(Vector3(0, -2.32, 0), Vector3(0, 0, 1), 0.13, 0.035, 0x7f8b90, 12, 5)
	k.mat = 0.5


# ---------- hangar ----------

static func _hangar(o: ShipRoom) -> void:
	var k := o.k
	_hall(o)
	_bay(o, -4.0, 3)
	_bay(o, 4.5, 4)
	_crane(o, -5.6)
	# the work benches at the port side
	o.on_wall("z0", -5.0)
	o.bench(-2.3, 2.3, 0.85)
	k.box(0.03, 1.0, 3.6, -0.02, 1.1, 0, 0x46545a)
	k.mat = 0.95
	for i in 16:
		k.block(Vector3(0.018, 0.2 + 0.06 * (i % 4), 0.035), Vector3(-0.05, 1.75 - 0.03 * (i % 4), -1.65 + i * 0.22), 0x9aa5a8)
		k.block(Vector3(0.02, 0.06, 0.09), Vector3(-0.05, 1.88, -1.65 + i * 0.22), 0x9aa5a8 if i % 3 else ShipRoom.RED)
	k.mat = 0.8
	k.soft(0.4, 0.36, 0.55, -0.42, 0.91, -0.1, 0x5f7a5f, 0.03) # a gearbox, open
	k.rod(Vector3(-0.5, 1.12, 0.17), Vector3(-0.5, 1.12, 0.36), 0.13, ShipRoom.BRASS, 14)
	k.rod(Vector3(-0.3, 1.08, 0.17), Vector3(-0.3, 1.08, 0.3), 0.08, 0x9aa5a8, 12)
	k.mat = 0.5
	o.toolbox(Vector3(-0.35, 0.91, 1.4))
	o.toolbox(Vector3(-0.35, 0.91, -1.6), 0.2, 0x46606a)
	o.shade(Vector3(-1.1, 2.5, 0), 0x3a4a45, 0.28)
	o.light(-1.1, 2.4, 0, ShipRoom.WARM, 5.5, 1.2)
	o.on_wall("z0", 9.0) # a press
	o.solid(-1.2, -0.9, 0, 0.9)
	k.box(1.1, 0.9, 1.7, -0.6, 0, 0, 0x4a6a55)
	for s in [-0.7, 0.7]: k.box(0.5, 1.7, 0.25, -0.5, 0.9, s, 0x4a6a55)
	k.soft(0.7, 0.5, 1.75, -0.5, 2.4, 0, 0x4a6a55, 0.04)
	k.mat = 0.9
	k.box(0.8, 0.08, 1.0, -0.6, 0.9, 0, 0x7f8b90)
	var ram := o.move(Vector3(-0.5, 2.0, 0), "bob", Vector3.UP, 0.9, 0.28)
	ram.mat = 0.9
	ram.cyl(0.12, 0.12, 0.9, 0, -0.1, 0, 0xb0b8ba, 12)
	ram.box(0.4, 0.16, 0.5, 0, -0.26, 0, 0x7f8b90)
	k.mat = 0.5
	k.box(0.3, 0.12, 0.35, -0.6, 0.98, 0, ShipRoom.RUST)
	o._keys(ShipRoom.panel(Vector3(-1.16, 0.7, 0.4), 0.2), 3, 3, 0.09, 0.09)
	o.sign_at(Vector3(-0.86, 2.65, 0), 0.0, "HANDS OUT", 0.13, 0x1a1c18, ShipRoom.OCHRE)
	o.shade(Vector3(-1.4, 3.2, 0), 0x3a4a45, 0.28)
	# an aircraft engine on a stand
	o.at(-6.4, -4.7)
	o.solid(-1.15, -0.85, 1.15, 0.75)
	for x: float in [-0.75, 0.75]:
		k.line([Vector3(x, 0.1, -0.7), Vector3(x, 0.85, -0.25), Vector3(x, 0.85, 0.25), Vector3(x, 0.1, 0.7)], 0.045, ShipRoom.OCHRE, 6)
		for z in [-0.7, 0.7]: k.rod(Vector3(x - 0.04, 0.09, z), Vector3(x + 0.04, 0.09, z), 0.09, ShipRoom.BLACK, 10)
	k.rod(Vector3(-0.75, 0.14, -0.7), Vector3(0.75, 0.14, -0.7), 0.035, ShipRoom.OCHRE, 6)
	k.rod(Vector3(-0.75, 0.14, 0.7), Vector3(0.75, 0.14, 0.7), 0.035, ShipRoom.OCHRE, 6)
	k.mat = 0.85
	k.rod(Vector3(-1.1, 1.2, 0), Vector3(-0.2, 1.2, 0), 0.42, 0x8b979b, 18)
	k.rod(Vector3(-0.2, 1.2, 0), Vector3(0.7, 1.2, 0), 0.42, 0x6b7579, 18, 0.3)
	k.rod(Vector3(0.7, 1.2, 0), Vector3(1.15, 1.2, 0), 0.24, 0x7a4f38, 16, 0.3)
	for x in [-1.08, -0.65, -0.2, 0.3]: k.ring(Vector3(x, 1.2, 0), Vector3.RIGHT, 0.43 if x < 0 else 0.37, 0.025, ShipRoom.LIGHT, 18, 4)
	k.rod(Vector3(-1.12, 1.2, 0), Vector3(-1.1, 1.2, 0), 0.37, 0x1a2024, 18)
	for i in 10: k.block(Vector3(0.02, 0.36, 0.05), Vector3(-1.12, 1.2 + cos(i * TAU / 10) * 0.19, sin(i * TAU / 10) * 0.19), 0x9aa5a8, Vector3(i * TAU / 10, 0, 0))
	for i in 5: k.line([Vector3(-0.9 + i * 0.3, 1.62, 0.05), Vector3(-0.8 + i * 0.3, 1.5, 0.36), Vector3(-0.7 + i * 0.3, 1.2, 0.47 - i * 0.02), Vector3(-0.6 + i * 0.3, 0.95, 0.36)], 0.018, [ShipRoom.BRASS, ShipRoom.RED, ShipRoom.LIGHT, ShipRoom.BRASS, 0x4c6a7a][i], 5)
	k.soft(0.5, 0.2, 0.3, -0.5, 1.6, 0, 0x4a5a3a, 0.03)
	k.mat = 0.5
	o.at(-7.4, -2.8)
	o.toolbox(Vector3.ZERO, 0.5)
	# parts on racks at the wall to the barracks
	o.on_wall("x1", 6.6)
	o.shelf(-2.9, 2.6, 5, 0.65, 3.2)
	o.on_wall("x1", 2.6)
	for i in 3: # tracks of the tanks on hooks
		k.mat = 0.7
		k.box(0.3, 0.05, 0.1, -0.15, 3.1, -0.9 + i * 0.6, 0x59646a)
		for j in 14:
			var f := j / 13.0
			k.block(Vector3(0.07, 0.17, 0.34), Vector3(-0.1 if j < 7 else -0.24, 3.0 - (j if j < 7 else 13 - j) * 0.19, -0.9 + i * 0.6), 0x3a4145 if j % 2 else 0x454d51)
			if f > 2: break
		k.mat = 0.5
	o.on_wall("x1", -3.0)
	o.at(10.7, -3.0)
	o.console("HANGAR", "hangar", 1.5, 0.95, 0.42)
	o.on_wall("x1", -6.0)
	o.notices(0, 1.2, 1.6, 1.0)
	o.fire_point(1.4)
	o.on_wall("x1", -8.6)
	o.lockers(-1.4, 3, 0x5f6f58)
	o.at(8.6, 8.6) # barrels and wheels
	o.solid(-0.4, -0.9, 0.7, 1.2)
	o.barrel(0, -0.5, 0x7a4530)
	o.barrel(0.05, 0.12, 0x46606a)
	o.barrel(0, 0.75, 0x46606a)
	o.barrel(0.0, 0.1, 0x8a6d2a, 0.88)
	o.at(6.9, -5.4)
	o.solid(-0.5, -0.5, 0.5, 0.5)
	for i in 4: k.ring(Vector3(0, 0.13 + i * 0.25, 0), Vector3.UP, 0.33, 0.13, 0x24292c, 16, 7)
	o.at(0, 0) # lines for the way of the tanks
	for s in [-1, 1]:
		for i in 12: k.box(0.9, 0.004, 0.09, -7.2 + i * 1.7, 0.001, s * 3.3 + 0.0, ShipRoom.OCHRE)
	o.light(-4.0, 4.6, 5.0, ShipRoom.PLAIN, 12.0, 2.2)
	o.light(4.5, 4.6, 5.0, ShipRoom.PLAIN, 12.0, 2.2)
	o.light(4.0, 4.6, -5.0, ShipRoom.PLAIN, 12.0, 2.2)
	for p: Array in [[-4.0, 5.0], [4.5, 5.0], [4.0, -5.0], [9.5, -4.4], [9.0, 2.4]]:
		o.at(p[0], p[1])
		o.shade(Vector3(0, 4.7, 0), 0x3a4a45, 0.34)
	o.fire_at = Vector3(-5.0, o.y + 0.9, -9.9)
	o.spark_at = Vector3(9.0, o.y + 2.4, -9.3)


# ---------- dock ----------

static func _dock(o: ShipRoom) -> void:
	var k := o.k
	_hall(o, PIT)
	_bay(o, -21.5, 1)
	_bay(o, -13.5, 2)
	o.at(0, 0)
	o.solid(PIT.position.x, PIT.position.y, PIT.end.x, PIT.end.y)
	var a := PIT.position
	var b := PIT.end
	var low := -4.6 # the walls of the pit go under the water
	o.sheet(Vector3(a.x, 0, a.y), Vector3(b.x, 0, a.y), Vector3(b.x, low, a.y), Vector3(a.x, low, a.y), Vector3(0, 0, 1), 0x4a4038)
	o.sheet(Vector3(a.x, 0, b.y), Vector3(b.x, 0, b.y), Vector3(b.x, low, b.y), Vector3(a.x, low, b.y), Vector3(0, 0, -1), 0x4a4038)
	o.sheet(Vector3(a.x, 0, a.y), Vector3(a.x, 0, b.y), Vector3(a.x, low, b.y), Vector3(a.x, low, a.y), Vector3(1, 0, 0), 0x4a4038)
	o.sheet(Vector3(b.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(b.x, low, b.y), Vector3(b.x, low, a.y), Vector3(-1, 0, 0), 0x4a4038)
	k.mat = 0.95 # dark water that shines
	o.sheet(Vector3(a.x, -3.35, a.y), Vector3(b.x, -3.35, a.y), Vector3(b.x, -3.35, b.y), Vector3(a.x, -3.35, b.y), Vector3.UP, 0x12343a)
	k.mat = 0.5
	for q: Array in [[a.x, b.x, a.y], [a.x, b.x, b.y]]:
		for i in int((q[1] - q[0]) / 0.6): k.box(0.3, 0.005, 0.22, q[0] + 0.3 + i * 0.6, 0.001, q[2] + (0.2 if q[2] > a.y else -0.2), ShipRoom.OCHRE if i % 2 else ShipRoom.BLACK)
	for i in 5: # tyres so the boat does not hit the wall
		k.mat = 0.0
		k.ring(Vector3(a.x + 2 + i * 3.2, -1.5, b.y - 0.12), Vector3(0, 0, 1), 0.38, 0.13, 0x202427, 14, 6)
		k.cable(Vector3(a.x + 2 + i * 3.2, -1.1, b.y - 0.1), Vector3(a.x + 2 + i * 3.2, 0.02, b.y), 0.0, 0.015, 0xa08a5c, 3)
		k.mat = 0.5
	o.rail([Vector3(a.x + 0.1, 0, b.y + 0.12), Vector3(-19.2, 0, b.y + 0.12)])
	o.rail([Vector3(-16.6, 0, b.y + 0.12), Vector3(b.x + 0.12, 0, b.y + 0.12), Vector3(b.x + 0.12, 0, a.y + 0.2)])
	k.mat = 0.8 # ladder into the pit
	for s in [-0.22, 0.22]: k.line([Vector3(-24.8 + s, -4.0, b.y - 0.08), Vector3(-24.8 + s, 0.9, b.y - 0.08), Vector3(-24.8 + s, 0.9, b.y + 0.35), Vector3(-24.8 + s, 0, b.y + 0.35)], 0.022, ShipRoom.OCHRE, 6)
	for i in 12: k.rod(Vector3(-25.02, -3.7 + i * 0.32, b.y - 0.08), Vector3(-24.58, -3.7 + i * 0.32, b.y - 0.08), 0.014, ShipRoom.LIGHT, 5)
	k.mat = 0.5
	# the slings that hold the boat
	for x: float in [-20.6, -15.0]:
		k.box(0.3, 0.3, 6.6, x, 5.9, -6.8, 0xb8892a)
		k.mat = 0.8
		for s in [-1.75, 1.75]: k.rod(Vector3(x, 5.9, -6.8 + s), Vector3(x, -2.2, -6.8 + s), 0.03, 0x7f8b90, 6)
		k.mat = 0.5
	# the winch before the third work place, bollards
	o.at(-17.5, -3.95, -PI / 2)
	k.soft(0.45, 0.7, 1.1, 0.15, 0, 0, 0x4a6a55, 0.04)
	k.mat = 0.8
	k.rod(Vector3(0.15, 0.85, -0.4), Vector3(0.15, 0.85, 0.4), 0.2, 0x8a7f6a, 14)
	for s in [-0.42, 0.42]: k.rod(Vector3(0.15, 0.85, s - 0.03), Vector3(0.15, 0.85, s + 0.03), 0.3, 0x59646a, 16)
	k.mat = 0.5
	o.wheel(Vector3(-0.06, 0.6, 0.0), ShipRoom.RED, 0.16)
	o.at(0, 0)
	for x: float in [-23.6, -11.0]:
		k.mat = 0.6
		k.cyl(0.13, 0.15, 0.4, x, 0, b.y + 0.5 - 0.2, ShipRoom.DARK, 10)
		k.cyl(0.2, 0.2, 0.07, x, 0.4, b.y + 0.5 - 0.2, ShipRoom.DARK, 10)
		k.mat = 0.0
		k.ring(Vector3(x, 0.2, b.y + 0.3), Vector3.UP, 0.17, 0.035, 0xa08a5c, 12, 5)
		k.cable(Vector3(x, 0.22, b.y + 0.25), Vector3(x + (1.8 if x < -17 else -1.8), -2.0, -5.6), 0.5, 0.025, 0xa08a5c)
		k.mat = 0.5
	# engine room side: racks, bottles, mines
	o.on_wall("x0", -1.2)
	o.shelf(-2.6, -0.2, 5, 0.6, 3.0)
	o.on_wall("x0", 7.6)
	o.shelf(-2.4, 2.4, 5, 0.65, 3.2)
	o.on_wall("x0", 0.7)
	o.fire_point(0.2)
	o.on_wall("x0", 4.4)
	o.hose(-0.4)
	o.lifebelt(0.6)
	o.on_wall("z1", -9.0)
	o.lockers(-3.4, 5, 0x5f6f58)
	o.on_wall("z1", -14.6)
	o.notices(0, 1.3, 1.6, 1.0)
	o.at(-9.0, -8.4) # torpedoes on a rack
	o.solid(-0.35, -1.9, 0.95, 1.2)
	for i in 3:
		k.mat = 0.75
		k.rod(Vector3(0.3, 0.35 + i * 0.5, -1.7), Vector3(0.3, 0.35 + i * 0.5, 0.8), 0.2, 0x5f7a5f, 14)
		k.rod(Vector3(0.3, 0.35 + i * 0.5, 0.8), Vector3(0.3, 0.35 + i * 0.5, 1.1), 0.2, ShipRoom.RED, 14, 0.09)
		k.mat = 0.5
		for z in [-1.2, 0.4]: k.box(0.62, 0.06, 0.1, 0.3, 0.09 + i * 0.5, z, 0x59646a)
	for z in [-1.2, 0.4]:
		for x in [0.0, 0.6]: k.box(0.06, 1.7, 0.08, x, 0, z, 0x59646a)
	o.at(-9.6, 0.3)
	o.crate(0.6, 0.1, 0.9, 0.2)
	o.crate(0.6, 1.0, 0.7, -0.1, 0, 0x5f6a4a)
	o.crate(0.6, 0.25, 0.55, 0.5, 0.72, 0x5f6a4a)
	o.solid(0.1, -0.45, 1.1, 1.4)
	o.at(-15.2, 0.0) # the store of steel. The engineers get their material here, see ShipSites.PILE
	o.solid(-1.35, -0.6, 1.35, 0.6)
	for s in [-0.35, 0.35]: k.box(1.4, 0.1, 0.1, -0.6, 0, s, ShipRoom.WOOD)
	k.mat = 0.95
	for i in 11: k.block(Vector3(1.35, 0.03, 1.0), Vector3(-0.6 + o.dice.randf_range(-0.03, 0.03), 0.12 + i * 0.04, 0), [0x7f8b90, 0x8b979b, 0x76828a][i % 3], Vector3(0, o.dice.randf_range(-0.04, 0.04), 0))
	k.mat = 0.5
	o.crate(0.75, -0.2, 0.62, 0.1, 0.0, 0x8a6a40)
	o.crate(0.8, -0.2, 0.5, -0.2, 0.5, 0x5f6a4a)
	o.sign_at(Vector3(0.75, 0.25, 0.14), PI / 2 + PI, "STEEL", 0.14, 0x1a1c18, ShipRoom.OCHRE)
	o.at(0, 0)
	for i in 10: k.box(0.9, 0.004, 0.09, -26.2 + i * 1.8, 0.001, 3.3, ShipRoom.OCHRE)
	o.light(-21.5, 4.6, 5.0, ShipRoom.PLAIN, 11.0, 1.7)
	o.light(-13.0, 4.6, 5.0, ShipRoom.PLAIN, 11.0, 1.5)
	o.light(-21.0, 4.4, -5.4, Color(0.80, 0.95, 0.92), 11.0, 1.6)
	o.light(-13.0, 4.4, -5.4, Color(0.80, 0.95, 0.92), 11.0, 1.4)
	for p: Array in [[-21.5, 5.0], [-13.0, 5.0], [-23.0, -2.6], [-13.0, -2.6]]:
		o.at(p[0], p[1])
		o.shade(Vector3(0, 4.7, 0), 0x3a4a45, 0.34)
	o.fire_at = Vector3(-9.0, o.y, 1.4)
	o.spark_at = Vector3(-17.5, o.y + 1.2, -4.2)
