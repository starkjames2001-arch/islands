extends RefCounted
## The rooms in the white house at the back of the ship where people live: radar room, captain, cabins, mess, sick bay, workshop, passage.


static func build(o: ShipRoom) -> void:
	match o.id:
		"radar": _radar(o)
		"captain": _captain(o)
		"cabins": _cabins(o)
		"mess": _mess(o)
		"sick_bay", "workshop": preload("res://ship/rooms/site.gd").build(o)
		"passage": _passage(o)


# ---------- radar room ----------

static func _radar(o: ShipRoom) -> void:
	var k := o.k
	o.sky = 0.5
	o.fill = Color(0.95, 1.2, 1.2)
	o.shell({"low": 0x2f3f49, "high": 0x55656c, "floor": 0x2c3438, "roof": 0x3a4448, "line": 0x4f9a92, "beams": "z"})
	# the row of consoles at the port wall. People sit at x -39 and -36
	o.on_wall("z0", -37.5)
	for i in 3:
		var z := -2.9 + i * 2.9 - 0.05
		var w := 2.7
		o.at(-37.5 + z, o.r.position.y, -PI / 2)
		o.solid(-1.4, -w / 2, 0, w / 2)
		k.soft(0.9, 0.7, w, -0.5, 0.05, 0, 0x46545a, 0.03)
		k.prism([Vector2(-1.4, 0.7), Vector2(-0.4, 0.7), Vector2(-0.4, 0.82), Vector2(-1.4, 0.75)], -w / 2, w / 2, ShipRoom.DARK)
		k.box(0.02, 0.05, w, -1.41, 0.69, 0, 0x4f9a92)
		k.prism([Vector2(-0.95, 0.78), Vector2(-0.72, 1.55), Vector2(0, 1.55), Vector2(0, 0.78)], -w / 2, w / 2, 0x46545a)
		k.box(0.75, 0.75, w, -0.36, 1.55, 0, 0x3a464c)
		var f := ShipRoom.panel(Vector3(-0.835, 1.16, 0), 0.29)
		if i == 0: # the radio
			for j in 3:
				k.soft(0.1, 0.3, 0.74, -0.72, 1.62, -0.86 + j * 0.86, 0x59666a, 0.02)
				o._dial(ShipRoom.panel(Vector3(-0.78, 1.8, -1.05 + j * 0.86), 0), 0.07, 0.3 + 0.2 * j)
				o._keys(ShipRoom.panel(Vector3(-0.77, 1.78, -0.74 + j * 0.86), 0), 3, 2, 0.08, 0.08)
			o._screen("radio", f * Transform3D(Basis(), Vector3(-0.45, 0.05, 0.02)), 1.2, 0.42, 512, 0.03)
			o._keys(f * Transform3D(Basis(), Vector3(0.75, 0.05, 0.01)), 5, 4, 0.09, 0.09)
			k.mat = 0.1
			k.ring(Vector3(-1.15, 0.85, 0.7), Vector3(0.1, 1, 0), 0.085, 0.014, ShipRoom.BLACK, 12)
			for s in [-1, 1]: k.cyl(0.045, 0.045, 0.05, -1.15, 0.8, 0.7 + s * 0.09, 0x35302c, 8)
			k.mat = 0.5
		else: # a round screen before each person
			var s := 0.28 if i == 1 else 0.32
			_scope(o, f * Transform3D(Basis(), Vector3(s - 0.0, 0.04, 0.03)), 0.3)
			o._keys(f * Transform3D(Basis(), Vector3(s + 0.62, 0.05, 0.01)), 4, 5, 0.085, 0.085, [0x74d060, 0x4fd6c6, 0xffa040])
			o._keys(f * Transform3D(Basis(), Vector3(s - 0.66, 0.05, 0.01)), 4, 5, 0.085, 0.085, [0x74d060, 0x4fd6c6, 0x74d060])
			for j in 5: o._dial(ShipRoom.panel(Vector3(-0.735, 1.92, -0.95 + j * 0.47), 0), 0.12, o.dice.randf())
			o._keys(ShipRoom.panel(Vector3(-1.1, 0.785, s), 1.5), 8, 2, 0.07, 0.07)
		o.sign_at(Vector3(-0.75, 2.16, 0), 0.0, ["RADIO", "SURFACE", "AIR"][i], 0.12, 0xcfe8e0, 0x20343a)
	for x: float in [-39.0, -36.0, -41.0]:
		o.at(x, -8.0, -PI / 2)
		o.chair(0x35302c)
	# a third place, at the front wall
	o.at(-32.45, -6.0)
	o.solid(0, -1.2, 1.45, 1.2)
	k.soft(0.9, 0.7, 2.4, 0.95, 0.05, 0, 0x46545a, 0.03)
	k.prism([Vector2(0.02, 0.7), Vector2(1.0, 0.7), Vector2(1.0, 0.82), Vector2(0.02, 0.75)], -1.2, 1.2, ShipRoom.DARK)
	k.prism([Vector2(0.5, 0.78), Vector2(0.75, 1.6), Vector2(1.45, 1.6), Vector2(1.45, 0.78)], -1.2, 1.2, 0x3f4d53)
	var g := ShipRoom.panel(Vector3(0.62, 1.2, 0), 0.29)
	_scope(o, g * Transform3D(Basis(), Vector3(0, 0.02, 0.03)), 0.32)
	for s in [-1, 1]: o._keys(g * Transform3D(Basis(), Vector3(s * 0.75, 0.03, 0.01)), 5, 5, 0.09, 0.09, [0xff5040, 0xffa040, 0x74d060])
	o.sign_at(Vector3(0.74, 1.72, 0), 0.0, "TORPEDO WATCH", 0.12, 0xcfe8e0, 0x20343a)
	o.at(-33, -6.0)
	o.chair(0x35302c)
	# the plot table, at the wall to the captain. It is the console of the station "Map"
	o.at(-37.5, o.r.end.y - 0.85, PI / 2)
	o.solid(-0.65, -1.55, 0.85, 1.55)
	k.soft(1.3, 0.75, 2.9, 0.1, 0.05, 0, 0x46545a, 0.03)
	var top := Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)) * Basis(Vector3.RIGHT, 0.22), Vector3(-0.0, 1.02, 0))
	var old := k.xf
	k.xf = o.side * top
	k.block(Vector3(3.0, 1.35, 0.1), Vector3(0, 0, -0.06), ShipRoom.DARK)
	k.block(Vector3(3.04, 0.03, 0.12), Vector3(0, -0.67, -0.05), 0x4f9a92)
	k.xf = old
	k.prism([Vector2(-0.55, 0.78), Vector2(0.8, 0.78), Vector2(0.8, 1.08), Vector2(-0.55, 0.84)], -1.45, 1.45, 0x3a464c)
	o._screen("map", top, 1.74, 1.16, 640, 0.04)
	k.mat = 0.0
	k.xf = o.side * top
	k.block(Vector3(0.42, 0.55, 0.01), Vector3(-1.2, 0.1, 0.0), ShipRoom.CREAM, Vector3(0, 0, 0.1))
	k.block(Vector3(0.36, 0.5, 0.01), Vector3(1.2, 0.0, 0.0), 0xcfe0e6, Vector3(0, 0, -0.15))
	k.block(Vector3(0.012, 0.3, 0.014), Vector3(1.15, 0.05, 0.012), ShipRoom.HOT, Vector3(0, 0, 0.6))
	k.xf = old
	k.mat = 0.5
	o.sign_at(Vector3(0.82, 1.55, 0), 0.0, "WHERE WE ARE", 0.13, 0xcfe8e0, 0x20343a)
	o.at(-37.5, -1.5)
	o.shade(Vector3(-0.8, 2.05, 0.2), 0x2c4a48, 0.2)
	o.shade(Vector3(0.8, 2.05, 0.2), 0x2c4a48, 0.2)
	o.light(0, 1.95, 0.0, Color(1.0, 0.84, 0.6), 4.2, 0.9)
	# racks with electronics
	o.on_wall("x0", -7.6)
	o.solid(-0.7, -0.1, 0, 2.3)
	for i in 3:
		k.soft(0.65, 2.1, 0.72, -0.34, 0.03, 0.35 + i * 0.75, 0x3a464c, 0.02)
		for j in 5:
			var q := ShipRoom.panel(Vector3(-0.675, 0.4 + j * 0.38, 0.35 + i * 0.75), 0)
			if (i + j) % 3 == 0: o._dial(q, 0.09, o.dice.randf())
			else: o._keys(q, 6, 3, 0.09, 0.08, [0x74d060, 0xffa040, 0x74d060, 0x4fd6c6])
	o.on_wall("x0", -4.2)
	o.fuses(0.0)
	o.hooks(1.2, 3)
	o.on_wall("x1", -2.2)
	o.notices(0.4, 1.2, 1.3, 0.8)
	o.on_wall("x1", -3.9)
	o.shelf(-0.55, 0.55, 3, 0.4, 1.6)
	o.on_wall("z1", -42.0)
	o.pipes_h(-1.6, 1.6, 2.4, [[0.05, 0x77848a], [0.04, ShipRoom.RED]])
	o.on_wall("z1", -33.2)
	o.lockers(-1.0, 3, 0x46545a, 1.8)
	o.at(0, 0) # trays with cables under the roof
	for z: float in [-8.8, -8.4]:
		k.box(12.6, 0.06, 0.3, -37.5, 2.36, z, 0x2a3338)
		for i in 4: k.rod(Vector3(-43.8, 2.44, z - 0.1 + i * 0.06), Vector3(-31.2, 2.44, z - 0.1 + i * 0.06), 0.022, [ShipRoom.BLACK, 0x2f3a40, 0x3d2a22, 0x20342f][i], 5)
	k.cable(Vector3(-41.5, 2.4, -8.4), Vector3(-43.6, 2.1, -6.4), 0.25, 0.018, ShipRoom.BLACK)
	k.cable(Vector3(-33.5, 2.4, -8.4), Vector3(-31.8, 1.7, -6.6), 0.2, 0.018, ShipRoom.BLACK)
	o.mug(Vector3(-37.4, 0.8, -8.7), 0xc9c2ab)
	o.mug(Vector3(-32.2, 0.78, -5.2), 0x8a3a2c)
	o.tubes(-41.5, -4.4, true)
	o.light(-41.2, 2.3, -4.0, Color(0.75, 0.95, 0.90), 6.0, 0.8)
	for x: float in [-39.0, -36.0]: o.light(x, 1.4, -8.3, Color(0.35, 1.0, 0.55), 3.2, 0.9)
	o.light(-32.6, 1.4, -6.0, Color(0.35, 1.0, 0.55), 3.0, 0.8)
	o.light(-34.6, 2.3, -4.2, Color(0.75, 0.95, 0.90), 5.0, 0.6)
	o.fire_at = Vector3(-42.6, o.y, -7.6)
	o.spark_at = Vector3(-41.2, o.y + 1.7, -9.0)


static func _scope(o: ShipRoom, t: Transform3D, r: float) -> void:
	var old := o.k.xf
	o.k.xf = o.side * t
	o.k.mat = 0.7
	o.k.ring(Vector3.ZERO, Vector3(0, 0, 1), r + 0.02, 0.03, 0x6b7579, 24, 6)
	o.k.mat = 0.5
	o.k.xf = old
	o.scopes.append({"xf": o.side * t * Transform3D(Basis(), Vector3(0, 0, 0.004)), "r": r})


# ---------- captain ----------

static func _captain(o: ShipRoom) -> void:
	var k := o.k
	o.sky = 0.6
	o.rust = 0.25
	o.shell({"low": 0x5d402a, "high": 0xb7ab8c, "dado": 1.2, "line": 0x3f2a1b, "floor": 0x4a3625, "roof": 0x8d876f, "beams": "x", "gap": 2.6,
		"windows": [["z1", -41.6, 1.6], ["z1", -39.0, 1.6], ["z1", -36.4, 1.6], ["z1", -33.8, 1.6], ["x1", 3.0, 1.6], ["x1", 5.4, 1.6], ["x1", 7.8, 1.6]]})
	for w: String in ["x0", "x1", "z0", "z1"]: # boards of dark wood on the lower wall, not at the door
		var from: float = o.r.position.y if w[0] == "x" else o.r.position.x
		var to: float = o.r.end.y if w[0] == "x" else o.r.end.x
		for i in int((to - from) / 0.62):
			var s := from + 0.4 + i * 0.62
			if w == "x0" and absf(s - 2.6) < 0.95: continue
			o.on_wall(w, s)
			k.box(0.025, 0.78, 0.44, -0.012, 0.22, 0, 0x6b4a31)
	o.at(-37.4, 5.2) # a carpet
	k.mat = 0.0
	k.box(5.4, 0.012, 3.4, 0, 0, 0, 0x6b2b27)
	k.box(5.0, 0.014, 3.0, 0, 0, 0, 0x7d3a2f)
	k.box(4.5, 0.016, 2.5, 0, 0, 0, 0x5a2622)
	for i in 5: k.block(Vector3(0.5, 0.004, 0.5), Vector3(-1.9 + i * 0.95, 0.017, 0), 0xb08a4a, Vector3(0, PI / 4, 0))
	k.mat = 0.5
	# the crew list at the front wall, and the large desk
	o.at(-32.15, 1.5)
	o.console("CREW", "state", 1.36, 0.42, 0.55)
	o.at(-34.9, 5.4, -PI / 2)
	o.solid(-0.4, -0.95, 0.4, 0.95)
	k.soft(0.85, 0.07, 1.95, 0, 0.72, 0, 0x5a3b25, 0.015)
	for s in [-0.68, 0.68]:
		k.box(0.7, 0.7, 0.5, 0, 0, s, 0x4c3120)
		for j in 3:
			k.box(0.02, 0.18, 0.42, 0.36, 0.08 + j * 0.21, s, 0x6b4a31)
			k.box(0.03, 0.02, 0.1, 0.375, 0.17 + j * 0.21, s, ShipRoom.BRASS)
	k.box(0.03, 0.5, 0.9, -0.3, 0.2, 0, 0x4c3120)
	k.mat = 0.0
	k.block(Vector3(0.34, 0.01, 0.46), Vector3(0.05, 0.796, -0.1), 0x26394a, Vector3(0, 0.1, 0))
	for s in [-1, 1]: k.block(Vector3(0.3, 0.02, 0.2), Vector3(0.05, 0.805, -0.1 + s * 0.105), ShipRoom.CREAM, Vector3(s * 0.05, 0.1, 0))
	k.block(Vector3(0.012, 0.012, 0.16), Vector3(0.16, 0.825, 0.05), ShipRoom.HOT, Vector3(0, 0.6, 0))
	k.mat = 0.6
	k.cyl(0.07, 0.09, 0.02, -0.12, 0.79, 0.72, ShipRoom.BRASS, 12) # a green lamp
	k.rod(Vector3(-0.12, 0.8, 0.72), Vector3(-0.12, 1.1, 0.72), 0.01, ShipRoom.BRASS, 6)
	k.rod(Vector3(-0.12, 1.12, 0.56), Vector3(-0.12, 1.12, 0.88), 0.075, 0x2c6a4a, 10)
	k.mat = 0.5
	o.glow.rod(Vector3(-0.12, 1.07, 0.6), Vector3(-0.12, 1.07, 0.84), 0.035, 0xffe2b0, 6)
	o.mug(Vector3(0.2, 0.79, 0.6), 0x2f4a5a)
	k.mat = 0.8 # a small ship in brass
	k.prism([Vector2(-0.16, 0.86), Vector2(0.16, 0.86), Vector2(0.22, 0.93), Vector2(-0.18, 0.93)], -0.78, -0.7, ShipRoom.BRASS)
	k.box(0.08, 0.07, 0.06, -0.08, 0.93, -0.74, ShipRoom.CREAM)
	k.box(0.3, 0.05, 0.1, 0, 0.79, -0.74, 0x3f2a1b)
	k.mat = 0.5
	o.light(-0.1, 1.35, 0.6, Color(1.0, 0.82, 0.52), 3.6, 1.1)
	o.at(-34.9, 4.6, PI / 2)
	o.chair(0x5a2a22)
	# bed at the window
	o.at(-41.9, 9.4)
	o.bunk(0x2f4a5a, false)
	k.box(2.2, 0.5, 0.06, 0, 0.1, 0.5, 0x5a3b25)
	o.at(-40.5, 9.5)
	o.solid(-0.22, -0.3, 0.22, 0.35)
	k.soft(0.42, 0.55, 0.45, 0, 0, 0.05, 0x5a3b25, 0.02)
	k.box(0.02, 0.2, 0.36, -0.22, 0.28, 0.05, 0x6b4a31)
	o.books(Vector3(-0.05, 0.55, -0.1), 4)
	# books and a safe
	o.on_wall("x0", 6.4)
	o.solid(-0.42, -1.9, 0, 1.9)
	k.box(0.4, 0.04, 3.8, -0.2, 0.04, 0, 0x4c3120)
	for s in [-1.88, -0.62, 0.62, 1.88]: k.box(0.4, 2.1, 0.05, -0.2, 0, s, 0x4c3120)
	for j in 5:
		k.box(0.38, 0.04, 3.76, -0.2, 0.4 + j * 0.42, 0, 0x5a3b25)
		if j < 4:
			for i in 3: o.books(Vector3(-0.2, 0.44 + j * 0.42, -1.75 + i * 1.25), 10 + (i + j) % 6)
	k.soft(0.42, 0.34, 0.5, -0.22, 0.05, 0.0, 0x34423f, 0.02) # safe
	k.mat = 0.8
	k.rod(Vector3(-0.42, 0.24, 0.1), Vector3(-0.47, 0.24, 0.1), 0.05, ShipRoom.BRASS, 10)
	k.mat = 0.5
	# a sofa and a small table
	o.on_wall("z0", -37.0)
	o.solid(-0.85, -1.05, 0, 1.05)
	k.mat = 0.1
	k.soft(0.75, 0.3, 2.0, -0.42, 0.12, 0, 0x4a2a22, 0.05)
	k.soft(0.6, 0.14, 0.92, -0.5, 0.4, -0.47, 0x5a3429, 0.05)
	k.soft(0.6, 0.14, 0.92, -0.5, 0.4, 0.47, 0x5a3429, 0.05)
	k.soft(0.2, 0.5, 2.0, -0.12, 0.4, 0, 0x5a3429, 0.06)
	for s in [-1, 1]: k.soft(0.75, 0.32, 0.16, -0.42, 0.35, s * 0.97, 0x4a2a22, 0.05)
	k.block(Vector3(0.12, 0.34, 0.4), Vector3(-0.32, 0.72, 0.6), 0x8a6a2a, Vector3(0.1, 0, 0.3))
	k.mat = 0.5
	o._place(o.side)
	k.box(0.03, 0.8, 1.7, -0.02, 1.35, 0, 0x3f2a1b) # a picture of the ship when she was young
	k.mat = 0.0
	k.box(0.035, 0.68, 1.58, -0.022, 1.41, 0, 0x8fb0b8)
	k.box(0.04, 0.24, 1.58, -0.022, 1.41, 0, 0x2f5566)
	k.prism([Vector2(0, 0), Vector2(0.001, 0), Vector2(0.001, 0.001)], 0, 0.001, 0x2f5566)
	k.block(Vector3(0.042, 0.1, 0.9), Vector3(-0.022, 1.68, 0), 0x8a4a34)
	k.block(Vector3(0.043, 0.16, 0.2), Vector3(-0.022, 1.81, -0.3), 0xe4e8e6)
	k.block(Vector3(0.043, 0.14, 0.05), Vector3(-0.022, 1.92, -0.32), ShipRoom.HOT)
	for s in [0.0, 0.3]: k.block(Vector3(0.043, 0.2, 0.02), Vector3(-0.022, 1.82, s), ShipRoom.OCHRE)
	k.mat = 0.5
	o.sign_at(Vector3(-0.04, 1.27, 0), 0.0, "M.V. MARTHA 1961", 0.07, 0x3f2a1b, ShipRoom.BRASS)
	o.on_wall("z0", -33.4)
	o.solid(-0.6, -0.65, 0, 0.65)
	k.soft(0.58, 1.95, 1.25, -0.3, 0.02, 0, 0x5a3b25, 0.02) # wardrobe
	for s in [-1, 1]:
		k.box(0.02, 1.7, 0.54, -0.595, 0.14, s * 0.3, 0x6b4a31)
		k.box(0.03, 0.14, 0.02, -0.61, 1.0, s * 0.05, ShipRoom.BRASS)
	o.on_wall("z0", -41.0)
	o.notices(0.0, 1.15, 1.5, 1.0)
	o.hooks(1.6, 3)
	o.at(-32.15, 4.1) # the plan of the ship, on the station "ship"
	o.console("SHIP", "ship", 1.3, 0.73, 0.55)
	o.on_wall("x1", 4.2)
	o.clock(0, 2.3)
	o.on_wall("x1", 6.6)
	o.photos(0, 1.55, 4)
	o.on_wall("z1", -37.0) # a sea chest and a globe
	o.solid(-0.6, -0.6, 0, 0.6)
	k.soft(0.5, 0.45, 1.1, -0.3, 0, 0, 0x5a3b25, 0.03)
	for s in [-0.35, 0.35]: k.box(0.52, 0.47, 0.06, -0.3, 0, s, ShipRoom.BRASS)
	k.mat = 0.6
	k.cyl(0.1, 0.13, 0.04, -0.3, 0.46, 0.2, ShipRoom.BRASS, 10)
	for i in 4: k.rod(Vector3(-0.3, 0.56 + i * 0.07, 0.2), Vector3(-0.3, 0.63 + i * 0.07, 0.2), [0.09, 0.15, 0.15, 0.09][i], [0x3a6a7a, 0x3a6a7a, 0x7a8a4a, 0x3a6a7a][i], 12, [0.15, 0.165, 0.09, 0.02][i])
	k.mat = 0.5
	o.at(-38.6, 4.9)
	o.shade(Vector3(0, 2.05, 0), 0x2c5a44, 0.28)
	o.light(0, 1.95, 0, Color(1.0, 0.82, 0.56), 7.5, 2.0)
	o.at(-42.2, 2.6)
	o.light(0, 2.3, 0, ShipRoom.WARM, 4.5, 0.8)


# ---------- cabins ----------

static func _cabins(o: ShipRoom) -> void:
	var k := o.k
	o.sky = 0.6
	o.rust = 0.4
	o.shell({"low": 0x3f646a, "high": 0xb5ad93, "floor": 0x4b4a42, "roof": 0x8d8a78, "beams": "z",
		"windows": [["z0", -40.2, 1.65], ["z0", -36.8, 1.65], ["z0", -33.4, 1.65], ["z1", -40.2, 1.65], ["z1", -36.8, 1.65], ["z1", -33.0, 1.65], ["x1", -7.6, 1.6], ["x1", -3.0, 1.6], ["x1", 0.6, 1.6], ["x1", 9.0, 1.6]]})
	for p: Array in [[-42, -8.8, 0, true], [-38.5, -8.8, 1, false], [-35, -8.8, 2, true], [-42.6, -5, 3, false], [-42, 8.8, 4, true], [-38.5, 8.8, 5, true]]:
		o.at(p[0], p[1])
		o.bunk(ShipRoom.CLOTH[p[2]], true, p[3])
	for p: Array in [[-40.3, -8.8], [-36.8, -8.8], [-40.25, 8.8]]: # between the beds: a curtain and a small cupboard
		o.at(p[0], p[1])
		o.solid(-0.24, -0.3, 0.24, 0.4)
		k.soft(0.4, 0.62, 0.5, 0, 0, 0.1, 0x6b7a72, 0.02)
		k.box(0.3, 0.02, 0.4, 0, 0.62, 0.1, ShipRoom.WOOD)
		if p[1] < 0: o.mug(Vector3(0.05, 0.64, 0.1), 0x8a5a2c)
		else: o.books(Vector3(-0.1, 0.64, 0.1), 4, true)
	for p: Array in [[-42, -8.35, 0], [-38.5, -8.35, 1], [-35, -8.35, 2], [-42, 8.35, 4]]: # curtains, half open
		o.at(p[0], p[1])
		k.mat = 0.0
		for i in 5: k.box(0.09, 1.15, 0.05 + 0.03 * (i % 2), -0.95 + i * 0.1, 0.62, 0, ShipRoom.CLOTH[(p[2] + 2) % 6])
		k.mat = 0.8
		k.rod(Vector3(-1, 1.79, 0), Vector3(1, 1.79, 0), 0.01, ShipRoom.LIGHT, 5)
		k.mat = 0.5
	# a table for cards
	o.at(-33.6, -4.6)
	o.table(1.0, 1.0)
	k.mat = 0.0
	for i in 9: k.block(Vector3(0.09, 0.004, 0.06), Vector3(o.dice.randf_range(-0.38, 0.38), 0.763 + i * 0.001, o.dice.randf_range(-0.36, 0.36)), 0xe8e4d8 if i % 3 else 0xa04a3a, Vector3(0, i * 0.8, 0))
	k.mat = 0.5
	o.mug(Vector3(-0.3, 0.76, 0.3), 0x5a7a5a)
	o.mug(Vector3(0.32, 0.76, -0.25), 0xc9c2ab)
	o.shade(Vector3(0, 1.95, 0), 0x8a4a1c)
	o.light(0, 1.8, 0, Color(1.0, 0.76, 0.48), 5.5, 1.5)
	for x: float in [-34.6, -32.6]:
		o.at(x, -4.6, 0.0 if x < -34 else PI)
		o.chair(0x4f6350)
	o.at(-33.6, -5.7, PI / 2)
	o.stool()
	# somebody writes a letter here
	o.at(-35, 8.8)
	o.chair(0x6b4a55)
	o.at(-34.25, 8.95)
	o.table(0.6, 1.1, ShipRoom.WOOD2)
	k.mat = 0.0
	k.block(Vector3(0.21, 0.004, 0.28), Vector3(-0.05, 0.764, 0), ShipRoom.CREAM, Vector3(0, 0.1, 0))
	k.mat = 0.5
	o.books(Vector3(0.1, 0.76, 0.28), 4)
	o.light(0, 1.3, 0.1, Color(1.0, 0.8, 0.5), 3.2, 0.8)
	k.mat = 0.6
	k.line([Vector3(0.2, 0.76, -0.4), Vector3(0.2, 1.1, -0.4), Vector3(0.02, 1.22, -0.3)], 0.01, ShipRoom.LIGHT, 5)
	k.rod(Vector3(0.03, 1.21, -0.3), Vector3(-0.03, 1.13, -0.28), 0.03, 0x33483f, 8, 0.07)
	k.mat = 0.5
	# lockers, washing, shoes, a guitar
	o.on_wall("x0", -1.6)
	o.lockers(-1.6, 5, 0x4f7074)
	o.on_wall("x0", 5.6)
	o.lockers(-1.4, 4, 0x4f7074)
	o.on_wall("x1", 3.2)
	o.lockers(-1.1, 3, 0x4f7074)
	o.on_wall("x1", -9.3)
	o.radiator(0.3, 9)
	o.photos(0, 1.5, 5)
	o.on_wall("z0", -35.0)
	o.photos(0, 1.35, 4)
	o.on_wall("z0", -42.0)
	o.photos(0.2, 1.38, 5)
	o.on_wall("z1", -42.0)
	o.photos(-0.1, 1.38, 4)
	o.on_wall("x1", -0.8)
	o.notices(0, 1.1, 1.2, 0.9)
	o.on_wall("x1", 7.4)
	o.hooks(0.2, 4)
	o.at(0, 0) # a line with washing
	k.mat = 0.0
	k.cable(Vector3(-43.6, 2.3, 6.6), Vector3(-36.4, 2.3, 7.0), 0.12, 0.008, 0xcfcab8, 6)
	for i in 6:
		var x := -42.9 + i * 1.0
		k.block(Vector3([0.4, 0.3, 0.12, 0.45, 0.35, 0.12][i], [0.5, 0.42, 0.3, 0.55, 0.4, 0.3][i], 0.02), Vector3(x, 1.96 - (0.05 if i in [2, 3] else 0.0), 6.65 + i * 0.05), [0xcfcab8, 0x7a5a48, 0xb5533a, 0x5c6f7c, 0xcfcab8, 0xb5533a][i], Vector3(0.05, 0, 0.03 * (i % 3 - 1)))
	k.mat = 0.1
	for p: Array in [[-41.2, -8.1], [-37.9, -8.05], [-43.2, -4.3], [-37.8, 8.1]]:
		for s in [-0.07, 0.07]:
			k.box(0.24, 0.08, 0.09, p[0], 0, p[1] + s, 0x2a211b)
			k.box(0.1, 0.16, 0.09, p[0] - 0.07, 0, p[1] + s, 0x2a211b)
	k.mat = 0.6 # the guitar leans on a bed
	k.xf = Transform3D(Basis.from_euler(Vector3(0.22, 0.3, 0.0)), Vector3(-40.55, o.y + 0.02, -4.75))
	k.rod(Vector3(0, 0.2, -0.05), Vector3(0, 0.2, 0.05), 0.2, 0xa0662e, 14)
	k.rod(Vector3(0, 0.46, -0.05), Vector3(0, 0.46, 0.05), 0.15, 0xa0662e, 12)
	k.rod(Vector3(0, 0.3, -0.055), Vector3(0, 0.3, -0.052), 0.05, 0x1c120b, 10)
	k.block(Vector3(0.05, 0.62, 0.025), Vector3(0, 0.85, -0.05), 0x3a2416)
	k.block(Vector3(0.08, 0.14, 0.02), Vector3(0, 1.2, -0.05), 0x3a2416)
	k.mat = 0.5
	o.at(-38, 1.4)
	k.mat = 0.0
	k.box(1.6, 0.012, 0.9, 3.6, 0, 4.6, 0x5a4a3a) # mat at the door to the deck
	k.mat = 0.5
	for p: Array in [[-40.8, -2.6], [-36.0, 2.6], [-40.8, 5.0]]:
		o.at(p[0], p[1])
		o.tubes(0, 0)
		o.light(0, 2.35, 0, ShipRoom.WARM, 7.0, 1.4)


# ---------- mess ----------

static func _mess(o: ShipRoom) -> void:
	var k := o.k
	o.sky = 0.65
	o.rust = 0.35
	o.shell({"low": 0x8a6a34, "high": 0xc2b894, "floor": 0x55524a, "roof": 0x97927c, "line": 0x6b2f28, "beams": "z",
		"windows": [["z1", -42.4, 1.6], ["z1", -40.0, 1.6], ["z1", -37.6, 1.6], ["z1", -35.2, 1.6], ["z1", -32.8, 1.6], ["z0", -42.6, 1.7], ["x1", 4.0, 1.6], ["x1", 6.4, 1.6], ["x1", 8.8, 1.6]]})
	for i in 11: # a floor like a chess board in the kitchen
		for j in 5:
			if (i + j) % 2: o.at(-43.4 + i * 1.18, -9.8 + j * 1.18); k.box(1.18, 0.004, 1.18, 0, 0, 0, 0x7a7566)
	# kitchen: stoves, pots, sink
	o.on_wall("z0", -37.4)
	o.solid(-0.8, -3.6, 0, 6.2)
	for i in 2:
		var z := -2.4 + i * 1.3
		k.soft(0.78, 0.86, 1.24, -0.4, 0.0, z, 0x2f3538, 0.02)
		k.mat = 0.8
		k.box(0.76, 0.03, 1.22, -0.4, 0.86, z, 0x59646a)
		k.box(0.03, 0.03, 1.0, -0.83, 0.76, z, ShipRoom.LIGHT)
		k.mat = 0.5
		k.box(0.02, 0.5, 0.94, -0.795, 0.16, z, 0x3f484c)
		for q in 4:
			var c := Vector3(-0.22 - 0.36 * (q % 2), 0.89, z - 0.3 + 0.6 * (q / 2))
			k.cyl(0.13, 0.13, 0.01, c.x, c.y, c.z, ShipRoom.BLACK, 12)
			if q == 1 and i == 0: o.glow.cyl(0.11, 0.11, 0.004, c.x, c.y + 0.01, c.z, 0xff5a24, 12)
			o._dial(ShipRoom.panel(Vector3(-0.8, 0.8, z - 0.42 + q * 0.2), 0), 0.025, 0.5)
	k.mat = 0.8
	for p: Array in [[-0.55, -2.7, 0.2, 0.3], [-0.24, -2.1, 0.15, 0.2], [-0.5, -1.4, 0.24, 0.36], [-0.25, -0.8, 0.13, 0.16]]:
		k.cyl(p[2], p[2] * 0.95, p[3], p[0], 0.9, p[1], 0x9aa5a8, 14)
		k.cyl(p[2] * 0.96, p[2] * 0.96, 0.02, p[0], 0.9 + p[3], p[1], 0x7f8b90, 14)
		k.cyl(0.025, 0.025, 0.04, p[0], 0.92 + p[3], p[1], ShipRoom.BLACK, 6)
		for s in [-1, 1]: k.ring(Vector3(p[0], 0.9 + p[3] * 0.7, p[1] + s * (p[2] + 0.03)), Vector3.UP, 0.035, 0.009, 0x7f8b90, 8, 4)
	k.prism([Vector2(-0.85, 1.9), Vector2(-0.1, 1.9), Vector2(-0.05, 2.3), Vector2(-0.45, 2.3)], -3.1, -0.4, 0x7f8b90) # hood
	k.box(0.4, 0.4, 0.7, -0.25, 2.3, -1.75, 0x7f8b90)
	k.mat = 0.5
	k.box(0.75, 0.86, 5.5, -0.38, 0, 3.2, 0x8f8a74) # counters, sink
	k.box(0.78, 0.05, 5.5, -0.39, 0.86, 3.2, 0xb0aa98)
	for i in 7:
		k.box(0.02, 0.62, 0.68, -0.765, 0.14, 0.86 + i * 0.77, 0xa09a82)
		k.mat = 0.9
		k.box(0.03, 0.02, 0.16, -0.78, 0.66, 0.86 + i * 0.77, ShipRoom.LIGHT)
		k.mat = 0.5
	k.mat = 0.8
	k.box(0.5, 0.012, 0.95, -0.4, 0.905, 4.6, 0x59646a)
	k.line([Vector3(-0.12, 0.9, 4.6), Vector3(-0.12, 1.2, 4.6), Vector3(-0.32, 1.24, 4.6), Vector3(-0.32, 1.14, 4.6)], 0.018, ShipRoom.LIGHT, 6)
	k.mat = 0.5
	for i in 6: # plates in a rack, bread, a knife
		k.mat = 0.3
		k.rod(Vector3(-0.35, 1.04, 5.2 + i * 0.06), Vector3(-0.35, 1.04, 5.22 + i * 0.06), 0.12, 0xd8d4c4, 12)
	k.mat = 0.0
	k.soft(0.3, 0.02, 0.45, -0.42, 0.91, 1.0, ShipRoom.WOOD, 0.005)
	k.soft(0.13, 0.11, 0.3, -0.42, 0.93, 1.0, 0xa87038, 0.04)
	for i in 5: k.rod(Vector3(-0.45 + (i % 2) * 0.12, 0.95, 1.7 + i * 0.1), Vector3(-0.45 + (i % 2) * 0.12, 1.02, 1.7 + i * 0.1), 0.05, [0xb5533a, 0xc79a2a, 0x7a8a3a][i % 3], 8, 0.035)
	k.mat = 0.5
	for lv: float in [1.45, 1.85]: # shelves over the counter
		k.box(0.32, 0.03, 4.6, -0.16, lv, 3.1, ShipRoom.WOOD)
		o.stuff(0.9, 5.3, lv + 0.03, 0.28, 0.26)
	k.mat = 0.8 # pans on hooks
	k.rod(Vector3(-0.95, 2.1, 0.8), Vector3(-0.95, 2.1, 5.2), 0.015, ShipRoom.LIGHT, 5)
	for i in 6:
		var z := 1.2 + i * 0.68
		var rad := 0.1 + 0.03 * (i % 3)
		k.rod(Vector3(-0.95, 2.08, z), Vector3(-0.95, 1.82, z), 0.01, ShipRoom.BLACK, 5)
		k.rod(Vector3(-0.97, 1.82 - rad, z), Vector3(-0.92, 1.82 - rad, z), rad, [0x3a4246, 0xb87a3a, 0x7f8b90][i % 3], 12)
	k.mat = 0.5
	# the counter between kitchen and tables, with a second pot for the soup
	o.at(-34.3, -6.55)
	o.solid(-2.2, -0.45, 2.4, 0.45)
	k.box(4.6, 0.92, 0.85, 0.1, 0, 0, 0x8a6a34)
	k.box(4.7, 0.05, 0.98, 0.1, 0.92, 0, 0xb0aa98)
	for i in 9: k.box(0.44, 0.7, 0.02, -1.9 + i * 0.5, 0.1, 0.43, 0x9a7a40)
	k.mat = 0.8
	k.cyl(0.26, 0.24, 0.34, -0.6, 0.97, 0, 0x9aa5a8, 16)
	k.cyl(0.23, 0.23, 0.01, -0.6, 1.28, 0, 0x8a4a20, 16)
	k.rod(Vector3(-0.55, 1.2, 0.05), Vector3(-0.3, 1.55, 0.2), 0.012, ShipRoom.LIGHT, 5)
	k.cyl(0.13, 0.15, 0.36, 1.5, 0.97, 0.05, 0x9aa5a8, 12) # coffee
	k.rod(Vector3(1.5, 1.05, 0.2), Vector3(1.5, 1.05, 0.28), 0.02, ShipRoom.BLACK, 6)
	k.mat = 0.3
	for i in 5: k.cyl(0.11, 0.07, 0.03, 0.25, 0.97 + i * 0.022, 0.0, 0xd8d4c4, 12)
	k.mat = 0.5
	for i in 4: o.mug(Vector3(1.85 + (i % 2) * 0.12, 0.97, -0.12 + (i / 2) * 0.16), [0xc9c2ab, 0x8a3a2c, 0x5a7a5a, 0x46606a][i])
	o.sign_at(Vector3(0.1, 0.5, 0.455), -PI / 2, "HOT FOOD ALL DAY", 0.18, 0xe8d8a8, 0x6b2f28)
	# long tables with benches
	for p: Array in [[-38.5, 5.35, 5.0], [-38.5, 8.6, 5.0], [-41.4, -2.4, 2.8]]:
		o.at(p[0], p[1])
		var w: float = p[2]
		o.table(w, 0.8, 0x8a5a34)
		for s in [-1, 1]:
			k.box(w - 0.2, 0.05, 0.34, 0, ShipPlan.SEAT - 0.05, s * 0.9, 0x7a4e2e)
			for x in [-w / 2 + 0.4, w / 2 - 0.4]: k.box(0.06, 0.41, 0.28, x, 0, s * 0.9, 0x4b575b)
		if p[1] > 8 or p[1] < 0: # the other benches have no work place
			o.solid(-w / 2, -1.08, w / 2, 1.08 if p[1] > 0 else 0.4)
		k.mat = 0.3
		for i in int(w * 1.4):
			var q := Vector3(-w / 2 + 0.4 + i * 0.68, 0.76, 0.22 if i % 2 else -0.22)
			if o.dice.randf() < 0.3: continue
			k.cyl(0.12, 0.08, 0.022, q.x, q.y, q.z, 0xd8d4c4, 12)
			if i % 3: k.cyl(0.075, 0.07, 0.02, q.x, q.y + 0.018, q.z, [0xa87038, 0x7a8a3a, 0xb5533a][i % 3], 9)
			o.mug(q + Vector3(0.2, 0, 0.03), [0xc9c2ab, 0x8a3a2c, 0x46606a][i % 3])
		for i in 2: k.cyl(0.025, 0.03, 0.14, i * 0.08, 0.76, 0, [0xb5533a, 0xd8d4c4][i], 7)
		k.mat = 0.5
		o.shade(Vector3(-w * 0.26, 1.95, 0), 0x6b2f28, 0.2)
		o.shade(Vector3(w * 0.26, 1.95, 0), 0x6b2f28, 0.2)
		o.light(0, 1.85, 0, Color(1.0, 0.80, 0.52), 6.0, 1.7)
	o.at(-34.4, -3.6) # chess and tea
	o.table(1.1, 1.1, 0x8a5a34)
	for i in 8:
		for j in 8:
			if (i + j) % 2: k.box(0.05, 0.004, 0.05, -0.175 + i * 0.05, 0.762, -0.175 + j * 0.05, 0x2c1c12)
	for i in 9: k.cyl(0.012, 0.018, 0.05 + 0.02 * (i % 3), -0.175 + (i * 5 % 8) * 0.05, 0.765, -0.175 + (i * 3 % 8) * 0.05, 0xe8e0c8 if i % 2 else 0x3a2416, 6)
	o.mug(Vector3(0.38, 0.76, 0.2), 0xc9c2ab)
	o.mug(Vector3(-0.36, 0.76, -0.3), 0x5a7a5a)
	o.solid(-0.95, -0.4, 0.95, 0.4)
	o.shade(Vector3(0, 1.95, 0), 0x6b2f28, 0.2)
	for s in [-1, 1]:
		o.at(-34.4 + s * 0.8, -3.6, 0.0 if s < 0 else PI)
		o.chair(0x6b4a55)
	# the list of the crew
	o.at(-32.0, 1.4)
	o.console("CREW", "state", 1.36, 0.42, 0.5)
	o.on_wall("x1", 0.0)
	o.notices(-0.1, 1.05, 1.9, 1.05)
	o.sign_at(Vector3(-0.05, 2.2, -0.1), 0.0, "WHO DOES WHAT TODAY", 0.13, 0xe8d8a8, 0x6b2f28)
	o.on_wall("x1", -3.2)
	o.solid(-0.7, -0.75, 0, 0.75)
	k.soft(0.68, 1.95, 1.4, -0.35, 0.02, 0, 0xb9b39c, 0.04) # two old refrigerators
	k.box(0.02, 1.9, 0.02, -0.7, 0.05, 0, ShipRoom.BLACK)
	k.mat = 0.9
	for s in [-1, 1]: k.box(0.05, 0.34, 0.03, -0.72, 1.0, s * 0.08, ShipRoom.LIGHT)
	k.mat = 0.5
	o.photos(0.0, 1.6, 1)
	o.sign_at(Vector3(-0.71, 1.62, -0.4), 0.0, "NOT YOUR CAKE", 0.07, 0x26302c, 0xe8d8a8)
	o.on_wall("x0", -4.6)
	o.shelf(-1.0, 1.0, 4, 0.5, 2.1)
	o.on_wall("x0", 6.2)
	o.solid(-0.5, -0.7, 0, 0.7)
	k.soft(0.45, 0.8, 1.3, -0.24, 0, 0, ShipRoom.WOOD2, 0.02) # a radio that plays old songs
	k.soft(0.3, 0.36, 0.62, -0.24, 0.8, 0, 0x7a4e2e, 0.05)
	for i in 6: k.box(0.012, 0.02, 0.3, -0.392, 0.86 + i * 0.04, -0.12, 0x2c1c12)
	o._dial(ShipRoom.panel(Vector3(-0.4, 1.0, 0.18), 0), 0.07, 0.6)
	o.photos(0, 1.6, 5)
	o.on_wall("x0", 8.6)
	o.radiator(0, 9)
	o.on_wall("x1", 5.2)
	o.clock(0, 1.8)
	o.on_wall("x1", 9.8)
	o.fire_point(0)
	o.on_wall("z0", -37.4)
	o.tubes(0, 0)
	o.at(-39.0, -8.3)
	o.tubes(0, 0)
	o.light(0, 2.3, 0, Color(1.0, 0.88, 0.7), 6.5, 1.8)
	o.at(-34.0, -8.3)
	o.tubes(0, 0)
	o.light(0, 2.3, 0, Color(1.0, 0.88, 0.7), 5.5, 1.1)
	o.at(-34.4, 2.0)
	o.light(0, 2.2, 0, ShipRoom.WARM, 6.0, 1.0)
	o.fire_at = Vector3(-39.4, o.y + 0.8, -9.8)


# ---------- sick bay ----------

static func sick_bay(o: ShipRoom) -> void:
	var k := o.k
	o.sky = 0.8
	o.rust = 0.2
	o.shell({"low": 0x7fa396, "high": 0xcfcdbd, "floor": 0x6b736f, "roof": 0xa9a894, "line": 0xe4e6e2, "beams": "z",
		"windows": [["z0", -40.7, 1.6], ["z0", -38.1, 1.6], ["z0", -35.5, 1.6], ["z0", -32.6, 1.6]]})
	for i in 6: # six beds: steel frames, white sheets
		var p: Array = ShipFit.POSTS.sick_bay[i]
		o.part(1 if i < 4 else 2)
		o.at(p[0], p[1])
		o.solid(-1.02, -0.46, 1.02, 0.46)
		k.mat = 0.7
		for x in [-1.0, 1.0]:
			k.line([Vector3(x, 0, -0.42), Vector3(x, 0.95 if x > 0 else 0.75, -0.42), Vector3(x, 0.95 if x > 0 else 0.75, 0.42), Vector3(x, 0, 0.42)], 0.02, 0xb9c0bc, 6)
			for j in 4: k.rod(Vector3(x, 0.4, -0.25 + j * 0.17), Vector3(x, 0.95 if x > 0 else 0.75, -0.25 + j * 0.17), 0.01, 0xb9c0bc, 5)
		k.box(2.0, 0.05, 0.86, 0, 0.36, 0, 0x8f9894)
		k.mat = 0.0
		k.soft(1.94, 0.15, 0.82, 0, 0.4, 0, 0xd8d6ca, 0.04)
		k.soft(0.42, 0.1, 0.6, 0.72, 0.54, 0, 0xe8e6dc, 0.04)
		k.soft(1.35, 0.05, 0.88, -0.3, 0.52, 0, [0x8fb0a8, 0x9aa9b8][i % 2], 0.02)
		k.block(Vector3(0.02, 0.24, 0.18), Vector3(-1.03, 0.62, 0.1), ShipRoom.CREAM) # the paper of the patient
		k.mat = 0.8
		if i in [1, 4]: # a bottle on a stand
			k.rod(Vector3(0.9, 0, -0.62), Vector3(0.9, 1.8, -0.62), 0.012, ShipRoom.LIGHT, 5)
			k.block(Vector3(0.02, 0.02, 0.3), Vector3(0.9, 1.78, -0.62), ShipRoom.LIGHT)
			k.mat = 0.3
			k.cyl(0.05, 0.05, 0.18, 0.9, 1.54, -0.52, 0xc9d8d0, 8)
			k.cable(Vector3(0.9, 1.54, -0.52), Vector3(0.5, 0.64, -0.3), 0.1, 0.005, 0xb5533a, 5)
		k.mat = 0.5
		k.mat = 0.7 # rail and curtain
		k.rod(Vector3(-1.18, 2.1, -0.5), Vector3(-1.18, 2.1, 1.0 if p[1] < -5 else 0.8), 0.012, ShipRoom.LIGHT, 5)
		k.mat = 0.0
		for j in 5: k.box(0.05 + 0.03 * (j % 2), 1.6, 0.1, -1.18, 0.5, -0.45 + j * 0.1, 0xb9d0c4)
		k.mat = 0.5
	o.part(3)
	for x: float in [-40.7, -38.1, -35.5]: # small tables between the beds
		o.at(x, -9.2)
		k.soft(0.34, 0.6, 0.34, 0, 0, -0.2, 0xb9c0bc, 0.02)
		o.mug(Vector3(0, 0.6, -0.2), 0xd8d4c4)
	o.part(2)
	# operating lamp and table of the doctor
	o.at(-38.1, -5.2)
	o.solid(-1.0, -0.4, 1.0, 0.4)
	k.mat = 0.8
	k.box(0.4, 0.7, 0.3, 0, 0, 0, 0x8f9894)
	k.box(2.0, 0.06, 0.7, 0, 0.72, 0, 0xb9c0bc)
	k.mat = 0.1
	k.soft(1.9, 0.07, 0.62, 0, 0.78, 0, 0x4f6a62, 0.02)
	k.mat = 0.8
	k.rod(Vector3(0, 2.7, 0), Vector3(0, 2.3, 0), 0.03, 0xb9c0bc, 8)
	o.thin.xf = k.xf
	o.thin.rod(Vector3(0, 2.3, 0), Vector3(0, 2.14, 0), 0.12, 0xb9c0bc, 14, 0.38)
	k.mat = 0.5
	for i in 5: o.glow.cyl(0.07, 0.07, 0.02, cos(i * TAU / 5) * 0.22, 2.12, sin(i * TAU / 5) * 0.22, 0xfff2dc, 8)
	o.light(0, 2.05, 0, Color(1.0, 0.95, 0.86), 5.5, 1.9)
	o.part(3)
	# desk, cupboards with glass, sink
	o.on_wall("x1", -6.0)
	o.bench(-1.1, 1.1, 0.6, 0xb0aa98)
	k.mat = 0.8
	k.box(0.4, 0.012, 0.5, -0.32, 0.912, 0.6, 0x59646a)
	k.line([Vector3(-0.1, 0.9, 0.6), Vector3(-0.1, 1.15, 0.6), Vector3(-0.28, 1.18, 0.6)], 0.015, ShipRoom.LIGHT, 6)
	k.mat = 0.5
	k.box(0.3, 0.75, 2.0, -0.15, 1.35, 0, 0xcfcdbd)
	for i in 3:
		k.box(0.02, 0.62, 0.58, -0.305, 1.41, -0.64 + i * 0.64, 0x8fb0b0)
		for j in 5: k.cyl(0.035, 0.035, 0.1 + 0.03 * (j % 3), -0.325, 1.43 + 0.3 * (j % 2), -0.84 + i * 0.64 + j * 0.1, [0x8a5a2c, 0xe4e6e2, 0x46606a, 0xb5533a, 0x7a8a3a][j], 7)
	o.sign_at(Vector3(-0.31, 2.2, 0), 0.0, "WASH YOUR HANDS", 0.1, 0x26302c, 0xe4e6e2)
	o.on_wall("x1", -3.0)
	o.lockers(-0.8, 3, 0xb9c0bc)
	o.on_wall("x0", -6.4) # a large red cross
	k.box(0.02, 0.9, 0.9, -0.01, 1.25, 0, 0xe4e6e2)
	k.box(0.03, 0.7, 0.22, -0.012, 1.35, 0, 0xb02a24)
	k.box(0.03, 0.22, 0.7, -0.012, 1.59, 0, 0xb02a24)
	o.on_wall("x0", -2.4)
	o.shelf(-0.8, 0.8, 4, 0.45, 2.0)
	o.on_wall("z1", -41.0)
	o.notices(0, 1.1, 1.2, 0.9)
	o.hooks(1.3, 4)
	o.on_wall("z1", -35.0)
	o.lifebelt(-0.6)
	o.clock(0.4, 1.9)
	o.at(-36.4, -2.0)
	k.mat = 0.6 # stretcher on the wall side
	k.mat = 0.5
	for p: Array in [[-41.4, -6.4], [-34.4, -6.6]]:
		o.at(p[0], p[1])
		o.tubes(0, 0)
		o.light(0, 2.35, 0, Color(0.95, 0.97, 0.9), 6.5, 1.5)
	o.at(-38, -2.4)
	o.light(0, 2.3, 0, Color(0.95, 0.97, 0.9), 4.5, 0.8)


# ---------- workshop ----------

static func workshop(o: ShipRoom) -> void:
	var k := o.k
	o.sky = 0.6
	o.rust = 0.6
	o.shell({"low": 0x515c60, "high": 0x9d9a86, "floor": 0x3e4549, "tread": true, "roof": 0x6d6f64, "beams": "z",
		"windows": [["z1", -38.5, 1.8], ["z1", -33.2, 1.8]]})
	o.part(1)
	# the long bench at the side of the ship: vices, a torpedo motor, a board with tools
	o.on_wall("z1", -38.5)
	o.bench(-4.6, 5.2, 0.8)
	o.part(3)
	k.box(0.04, 0.75, 3.6, -0.02, 1.05, -2.6, 0x46545a)
	for i in 14:
		k.mat = 0.95
		var z := -4.2 + i * 0.25
		k.block(Vector3(0.016, 0.16 + 0.05 * (i % 5), 0.028), Vector3(-0.05, 1.6 - 0.025 * (i % 5), z), 0x9aa5a8)
		k.block(Vector3(0.018, 0.05, 0.07 if i % 2 else 0.12), Vector3(-0.05, 1.7, z), 0x9aa5a8 if i % 3 else ShipRoom.RED)
		k.mat = 0.5
	for z: float in [-2.5, 2.5]: # vices before the work places
		k.mat = 0.8
		k.box(0.2, 0.12, 0.16, -0.6, 0.91, z, 0x46606a)
		k.box(0.06, 0.1, 0.24, -0.68, 1.03, z, 0x59646a)
		k.box(0.06, 0.1, 0.24, -0.52, 1.03, z, 0x59646a)
		k.rod(Vector3(-0.72, 1.0, z), Vector3(-0.92, 1.0, z), 0.018, ShipRoom.LIGHT, 6)
		k.rod(Vector3(-0.9, 1.0, z - 0.1), Vector3(-0.9, 1.0, z + 0.1), 0.01, ShipRoom.LIGHT, 5)
		k.mat = 0.5
		k.line([Vector3(-0.1, 0.92, z + 0.6), Vector3(-0.12, 1.4, z + 0.6), Vector3(-0.5, 1.62, z + 0.35)], 0.014, ShipRoom.LIGHT, 5)
		k.rod(Vector3(-0.5, 1.63, z + 0.35), Vector3(-0.56, 1.52, z + 0.3), 0.04, ShipRoom.HOT, 9, 0.1)
		o.glow.rod(Vector3(-0.56, 1.525, z + 0.3), Vector3(-0.565, 1.515, z + 0.298), 0.08, 0xffe2b0, 9)
	k.mat = 0.75
	k.rod(Vector3(-0.42, 1.12, -1.3), Vector3(-0.42, 1.12, 0.6), 0.2, 0x5f7a5f, 16)
	k.rod(Vector3(-0.42, 1.12, 0.6), Vector3(-0.42, 1.12, 0.95), 0.2, 0x59646a, 16, 0.07)
	for i in 4: k.block(Vector3(0.02, 0.22, 0.13), Vector3(-0.42 + cos(i * PI / 2) * 0.0, 1.12, 0.96) + Vector3(0, 0, 0), ShipRoom.BRASS, Vector3(0.3, 0, i * PI / 4))
	k.mat = 0.5
	for z: float in [-0.9, 0.3]: k.prism([Vector2(-0.62, 0.91), Vector2(-0.22, 0.91), Vector2(-0.3, 1.0), Vector2(-0.54, 1.0)], z - 0.05, z + 0.05, ShipRoom.WOOD)
	for i in 6: o.spanner(Vector3(-0.35 - 0.05 * (i % 3), 0.915, 1.3 + i * 0.13), 0.3 * i)
	o.toolbox(Vector3(-0.3, 0.91, 3.9))
	k.mat = 0.8
	for i in 3: k.ring(Vector3(-0.35, 0.95 + i * 0.03, 4.6), Vector3.UP, 0.14, 0.02, 0xb87a3a, 14, 5) # wire
	k.mat = 0.5
	o.part(2)
	# drill at the front wall
	o.on_wall("x1", 5.0)
	o.solid(-0.95, -0.45, 0, 0.45)
	k.box(0.8, 0.1, 0.8, -0.48, 0, 0, 0x2f3638)
	k.mat = 0.8
	k.cyl(0.06, 0.06, 1.8, -0.2, 0.1, 0, ShipRoom.LIGHT, 10)
	k.mat = 0.5
	k.soft(0.7, 0.34, 0.34, -0.42, 1.55, 0, 0x4a6a55, 0.04)
	k.soft(0.3, 0.3, 0.3, -0.15, 1.85, 0, 0x4a6a55, 0.04)
	k.mat = 0.8
	k.cyl(0.05, 0.03, 0.3, -0.62, 1.26, 0, ShipRoom.LIGHT, 8)
	k.cyl(0.012, 0.012, 0.18, -0.62, 1.1, 0, 0x9aa5a8, 6)
	k.box(0.45, 0.05, 0.45, -0.6, 0.86, 0, 0x59646a)
	for i in 3: k.rod(Vector3(-0.45, 1.66, 0.2), Vector3(-0.45 + cos(i * TAU / 3) * 0.24, 1.66 + sin(i * TAU / 3) * 0.24, 0.24), 0.012, ShipRoom.LIGHT, 5)
	k.mat = 0.5
	o.sign_at(Vector3(-0.78, 1.72, 0), 0.0, "EYES!", 0.09, 0x1a1c18, ShipRoom.OCHRE)
	o.part(2)
	# lathe in the middle
	o.at(-38.3, 5.4)
	o.solid(-1.5, -0.42, 1.5, 0.42)
	for x: float in [-1.0, 1.0]: k.box(0.5, 0.75, 0.6, x, 0, 0, 0x4a6a55)
	k.soft(3.0, 0.16, 0.6, 0, 0.75, 0, 0x4a6a55, 0.03)
	k.soft(0.7, 0.5, 0.6, -1.1, 0.9, 0, 0x4a6a55, 0.05)
	k.mat = 0.9
	for z in [-0.14, 0.14]: k.box(2.1, 0.05, 0.06, 0.4, 0.9, z, 0x9aa5a8)
	k.rod(Vector3(1.4, 1.17, 0), Vector3(0.95, 1.17, 0), 0.06, 0x9aa5a8, 9, 0.02)
	k.box(0.3, 0.28, 0.3, 1.25, 0.92, 0, 0x59646a)
	k.box(0.3, 0.14, 0.5, 0.2, 0.94, 0.05, 0x59646a)
	k.mat = 0.5
	var c := o.move(Vector3(-0.68, 1.17, 0), "spin", Vector3.RIGHT, 7.0)
	c.mat = 0.9
	c.rod(Vector3(-0.08, 0, 0), Vector3(0.06, 0, 0), 0.17, 0x7f8b90, 14)
	for i in 3: c.block(Vector3(0.06, 0.12, 0.05), Vector3(0.08, cos(i * TAU / 3) * 0.1, sin(i * TAU / 3) * 0.1), 0x59646a, Vector3(i * TAU / 3, 0, 0))
	c.rod(Vector3(0.05, 0, 0), Vector3(1.6, 0, 0), 0.05, 0xb0b8ba, 10)
	o.sign_at(Vector3(-1.1, 1.25, -0.305), PI / 2, "LATHE", 0.1)
	o.part(3)
	# steel, gas bottles, crates
	o.on_wall("x0", 3.4)
	o.solid(-0.6, -2.0, 0, -0.6)
	for i in 3:
		k.mat = 0.6
		k.cyl(0.13, 0.14, 1.35, -0.3, 0.02, -1.8 + i * 0.4, [0x7a2018, 0x2f4a5a, 0x2f4a5a][i], 12)
		k.cyl(0.05, 0.12, 0.14, -0.3, 1.37, -1.8 + i * 0.4, [0x7a2018, 0x2f4a5a, 0x2f4a5a][i], 10)
		k.cyl(0.04, 0.04, 0.12, -0.3, 1.5, -1.8 + i * 0.4, ShipRoom.BRASS, 7)
		k.mat = 0.5
	k.mat = 0.8
	k.rod(Vector3(-0.46, 1.0, -2.0), Vector3(-0.46, 1.0, -0.8), 0.012, ShipRoom.LIGHT, 5)
	k.mat = 0.5
	o.on_wall("x0", 6.6)
	o.shelf(-1.6, 1.6, 4, 0.6, 2.2)
	o.on_wall("z0", -42.2)
	o.solid(-0.6, -0.9, 0, 1.3)
	for i in 9: # rods and pipes that lean on the wall
		k.mat = 0.8
		k.rod(Vector3(-0.42 + 0.03 * (i % 3), 0, -0.6 + i * 0.18), Vector3(-0.05, 2.1 - 0.12 * (i % 4), -0.62 + i * 0.18), 0.02 + 0.01 * (i % 3), [0x9aa5a8, 0x7a4530, 0xb87a3a][i % 3], 7)
	k.mat = 0.5
	o.at(-33.1, 2.5, -PI / 2) # the plan of the ship, on the station "ship"
	o.console("SHIP", "ship", 1.3, 0.73, 0.5)
	o.on_wall("z0", -33.1)
	k.box(0.02, 0.62, 1.7, -0.01, 1.78, 0, 0x27485c)
	k.mat = 0.0
	for i in 4: k.box(0.004, 0.012, 1.5 - 0.1 * (i % 2), -0.022, 1.9 + i * 0.11, 0, 0xb9d3dc)
	for i in 7: k.box(0.004, 0.3, 0.012, -0.022, 1.92, -0.66 + i * 0.22, 0x8fb4c2)
	k.mat = 0.5
	o.at(-41.4, 5.2)
	o.solid(-0.6, -0.6, 0.6, 0.6)
	o.crate(0, 0, 0.95, 0.15)
	o.crate(0.05, -0.05, 0.6, 0.6, 0.76, 0x5f6a4a)
	o.at(-34.2, 3.6)
	o.bucket(0.4, 0.4, 0x7a4530)
	o.rope(-0.2, 0.1)
	for p: Array in [[-41.0, 7.4], [-36.0, 7.4]]:
		o.at(p[0], p[1])
		o.tubes(0, 0)
		o.light(0, 2.35, 0, ShipRoom.PLAIN, 6.5, 1.7)
	o.at(-37.6, 3.4)
	o.tubes(0, 0)
	o.light(0, 2.35, 0, ShipRoom.PLAIN, 6.5, 1.3)


# ---------- the passage of the main deck ----------

static func _passage(o: ShipRoom) -> void:
	var k := o.k
	o.sky = 0.6
	o.rust = 0.5
	o.shell({"low": 0x4f6a5c, "high": 0xb5ad93, "floor": 0x4a5257, "tread": true, "roof": 0x7d7f70, "beams": ""})
	o.on_wall("z0", -41.4)
	o.hose(-1.2)
	o.fire_point(0.4)
	o.on_wall("z0", -34.0)
	o.notices(-0.4, 1.2, 1.4, 0.75)
	o.lifebelt(1.6)
	o.on_wall("z1", -41.2)
	o.hooks(0.2, 7, 1.8)
	o.sign_at(Vector3(-0.03, 2.05, 0.2), 0.0, "LIFE JACKETS", 0.1, ShipRoom.CREAM, 0x7a2018)
	o.on_wall("z0", -39.4) # the signs of the two rooms, see ShipSlots
	o.slot_sign(Vector3(0, 1.62, 0), "port_room", o.beside[0])
	o.on_wall("z1", -39.4)
	o.slot_sign(Vector3(0, 1.62, 0), "star_room", o.beside[1])
	o.on_wall("z1", -34.0)
	o.fuses(0.6)
	o.photos(-0.8, 1.6, 6)
	o.at(0, 0)
	k.mat = 0.7
	for q: Array in [[-0.95, 0.07, 0x77848a], [-0.76, 0.045, ShipRoom.RED], [0.95, 0.06, 0x8a7434], [0.79, 0.035, 0x4c6a7a]]:
		k.rod(Vector3(-44, 2.5, q[0]), Vector3(-31, 2.5, q[0]), q[1], q[2], 7)
		for i in 6: k.box(0.06, 0.06 + q[1] * 2, q[1] * 2 + 0.05, -42.8 + i * 2.1, 2.47 - q[1], q[0], ShipRoom.DARK)
	k.mat = 0.5
	for i in 24: k.box(0.26, 0.003, 0.05, -43.5 + i * 0.52, 0.002, 0, ShipRoom.OCHRE)
	k.mat = 0.8
	for s in [-1, 1]:
		for q: Array in [[-43.8, -39.0], [-35.4, -31.8]] if s < 0 else [[-43.8, -39.0], [-35.4, -31.8]]: k.rod(Vector3(q[0], 0.95, s * 1.1), Vector3(q[1], 0.95, s * 1.1), 0.02, ShipRoom.BRASS, 6)
	k.mat = 0.5
	for x: float in [-41.4, -34.4]:
		o.at(x, 0)
		o.tubes(0, 0)
		o.light(0, 2.35, 0, ShipRoom.WARM, 6.5, 1.8)
