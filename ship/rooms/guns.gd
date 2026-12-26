extends RefCounted
## The gun room under the deck gun, and what stands on the open decks: the open stairs, the console at the gun, doors and lamps.



static func build(o: ShipRoom) -> void:
	match o.id:
		"gun_room": _gun_room(o)
		"bow": _bow(o)
		"main_deck": _main_deck(o)


static func _shell(k: BridgeKit, a: Vector3, d: Vector3, s := 1.0, tip := 0xb02a24) -> void: # a grenade from a in the direction d
	k.mat = 0.85
	k.rod(a, a + d * 0.42 * s, 0.075 * s, ShipRoom.BRASS, 10)
	k.rod(a, a + d * 0.02 * s, 0.085 * s, ShipRoom.BRASS, 10)
	k.mat = 0.5
	k.rod(a + d * 0.42 * s, a + d * 0.55 * s, 0.07 * s, 0x46525a, 10)
	k.rod(a + d * 0.55 * s, a + d * 0.74 * s, 0.07 * s, tip, 10, 0.012)


static func _gun_room(o: ShipRoom) -> void:
	var k := o.k
	o.sky = 0.4
	o.rust = 0.7
	o.fill = Color(0.82, 0.68, 0.55)
	o.shell({"low": 0x6b3a2c, "high": 0x9a937f, "floor": 0x40474b, "tread": true, "roof": 0x59605c, "beams": "z", "line": ShipRoom.OCHRE})
	# shells in racks on both sides
	for w: String in ["z0", "z1"]:
		var left := w == "z0"
		o.on_wall(w, 32.6)
		o.solid(-0.75, -3.4, 0, 3.4)
		for s: float in [-3.4, -1.7, 0.0, 1.7, 3.4]: k.box(0.72, 2.3, 0.06, -0.37, 0, s, 0x59646a)
		for lv in 4:
			k.box(0.7, 0.04, 6.8, -0.37, 0.12 + lv * 0.56, 0, 0x4b575b)
			k.box(0.03, 0.09, 6.8, -0.73, 0.16 + lv * 0.56, 0, ShipRoom.OCHRE)
			for i in 28:
				if o.dice.randf() < 0.12 or i % 7 == 6: continue
				_shell(k, Vector3(-0.68, 0.26 + lv * 0.56 + 0.0, -3.22 + i * 0.236), Vector3.RIGHT, 0.9, [0xb02a24, 0xb02a24, ShipRoom.OCHRE, 0x3f6f78][lv])
		o.sign_at(Vector3(-0.74, 2.42, 0), 0.0, "LIVE SHELLS" if left else "NO SMOKING", 0.2, 0x1a1c18 if left else ShipRoom.CREAM, ShipRoom.OCHRE if left else 0x7a2018)
	# the two loading machines before the first work places
	for s: float in [-1.0, 1.0]:
		o.at(30.0, s * 3.6)
		o.solid(0.5, -0.65, 1.6, 0.65)
		k.soft(1.0, 0.85, 1.25, 1.05, 0, 0, 0x4a5a50, 0.04)
		k.prism([Vector2(0.55, 0.85), Vector2(1.5, 0.85), Vector2(1.5, 1.5), Vector2(0.85, 1.5)], -0.62, 0.62, 0x5a6a5e)
		o._keys(ShipRoom.panel(Vector3(0.68, 1.2, -0.3), 0.43), 4, 4, 0.09, 0.09)
		o._dial(ShipRoom.panel(Vector3(0.68, 1.2, 0.3), 0.43), 0.14, 0.65)
		k.mat = 0.8
		for q in [-0.42, 0.0, 0.42]:
			k.rod(Vector3(0.6, 0.86, q), Vector3(0.5, 1.08, q), 0.014, ShipRoom.LIGHT, 5)
			k.rod(Vector3(0.5, 1.08, q), Vector3(0.485, 1.12, q), 0.028, ShipRoom.RED, 7)
		k.mat = 0.5
		var drum := o.move(Vector3(1.15, 1.62, 0), "spin", Vector3(0, 0, 1), 0.5 * s)
		drum.mat = 0.8
		drum.rod(Vector3(0, 0, -0.5), Vector3(0, 0, 0.5), 0.05, ShipRoom.LIGHT, 8)
		for q in [-0.4, 0.4]: drum.rod(Vector3(0, 0, q - 0.03), Vector3(0, 0, q + 0.03), 0.34, 0x59646a, 16)
		for i in 6: _shell(drum, Vector3(cos(i * TAU / 6) * 0.24, sin(i * TAU / 6) * 0.24, -0.35), Vector3(0, 0, 1), 0.85)
		for q in [-0.56, 0.56]: k.box(0.24, 0.9, 0.06, 1.15, 1.0, q, 0x4a5a50)
		# rollers to the hoist
		var to := Vector3(5.0, 0.95, -s * 2.55)
		var from := Vector3(1.6, 0.95, -s * 0.3)
		k.mat = 0.8
		for q in [-0.16, 0.16]: k.rod(from + Vector3(0, 0, q), to + Vector3(0, 0, q), 0.025, 0x8b979b, 6)
		for i in 9:
			var c := from.lerp(to, (i + 0.5) / 9)
			k.rod(c - Vector3(0, 0.0, 0.15), c + Vector3(0, 0.0, 0.15), 0.035, 0x6b7579, 7)
		k.mat = 0.5
		for f in [0.2, 0.75]: k.box(0.05, 0.93, 0.05, lerpf(from.x, to.x, f), 0, lerpf(from.z, to.z, f), 0x4b575b)
		_shell(k, from.lerp(to, 0.3) + Vector3(0, 0.1, 0), (to - from).normalized(), 0.9)
	# the hoist: a ring of steel up to the gun, with a chain that lifts the shells
	o.at(35.6, 0)
	o.solid(-1.2, -1.35, 1.4, 1.35)
	k.rod(Vector3(0, 2.7, 0), Vector3(0, o.h, 0), 1.35, 0x59646a, 22)
	k.rod(Vector3(0, 0, 0), Vector3(0, 0.22, 0), 1.3, 0x3a4347, 22)
	k.ring(Vector3(0, 2.7, 0), Vector3.UP, 1.36, 0.06, ShipRoom.OCHRE, 26, 5)
	for i in 6:
		var c := Vector3(cos(i * TAU / 6 + PI / 6), 0, sin(i * TAU / 6 + PI / 6)) * 1.18
		k.rod(c + Vector3(0, 0.2, 0), c + Vector3(0, 2.75, 0), 0.07, 0x7a4530 if i % 2 else 0x6b5a4c, 8)
	k.mat = 0.8
	k.rod(Vector3(0.3, 0.2, 0), Vector3(0.3, o.h, 0), 0.22, 0x8b979b, 14)
	k.mat = 0.5
	var lift := o.move(Vector3(-0.35, 1.5, 0), "bob", Vector3.UP, 0.7, 0.95)
	lift.box(0.5, 0.06, 0.9, 0, -0.12, 0, ShipRoom.OCHRE)
	for i in 3: _shell(lift, Vector3(0, -0.04, -0.28 + i * 0.28), Vector3.UP, 1.0)
	lift.box(0.06, 0.5, 0.9, 0.26, -0.12, 0, 0x59646a)
	k.mat = 0.8
	for z in [-0.42, 0.42]: k.rod(Vector3(-0.02, 0.2, z), Vector3(-0.02, o.h, z), 0.03, ShipRoom.LIGHT, 6)
	k.mat = 0.5
	o.sign_at(Vector3(-1.37, 3.1, 0), 0.0, "TO THE DECK GUN", 0.2, ShipRoom.CREAM, 0x7a2018)
	# the tray between the two loaders
	o.at(33.9, 0)
	var ram := o.move(Vector3(-0.5, 0.98, 0), "bob", Vector3.RIGHT, 1.1, 0.35)
	ram.mat = 0.9
	ram.rod(Vector3(-0.5, 0, 0), Vector3(0.1, 0, 0), 0.05, 0xb0b8ba, 10)
	ram.rod(Vector3(0.1, 0, 0), Vector3(0.16, 0, 0), 0.1, 0x59646a, 12)
	k.soft(1.0, 0.55, 0.5, -0.75, 0, 0, 0x4a5a50, 0.04)
	k.box(1.3, 0.05, 0.42, -0.4, 0.8, 0, 0x6b7579)
	for x in [-0.9, 0.1]: k.box(0.08, 0.8, 0.3, x, 0, 0, 0x4b575b)
	o.solid(-1.25, -0.3, 0.5, 0.3)
	# console, board, things at the door
	o.at(27.2, 4.2, PI / 2)
	o.console("DECK GUN", "weapons", 1.36, 0.86, 0.45)
	o.on_wall("x0", 1.8)
	o.notices(-0.6, 1.2, 1.2, 0.8)
	o.fire_point(1.2)
	o.on_wall("x0", 0.0)
	o.hooks(-0.2, 4)
	o.on_wall("z0", 27.4)
	o.fuses(-0.6)
	o.gauges(0.5, 1.3, 3, 2)
	o.pipe_v(1.3, ShipRoom.RED, 0.06, 1.1)
	o.on_wall("x1", 0)
	o.pipes_h(-5.4, 5.4, 3.1, [[0.07, 0x77848a], [0.05, ShipRoom.RED], [0.04, ShipRoom.BRASS]])
	o.on_wall("x1", -3.6)
	o.hose(0)
	o.on_wall("x1", 3.6)
	o.lifebelt(0)
	o.at(28.2, 1.9)
	for p: Array in [[28.0, 0.0], [32.0, 0.0]]:
		o.at(p[0], p[1])
		o.tubes(0, 0, true)
		o.light(0, 3.2, 0, Color(1.0, 0.80, 0.55), 8.5, 1.9)
	o.at(35.0, 0)
	o.light(-0.9, 2.3, 2.6, Color(1.0, 0.45, 0.25), 5.0, 1.0)
	o.light(-0.9, 2.3, -2.6, Color(1.0, 0.45, 0.25), 5.0, 1.0)
	o.fire_at = Vector3(29.6, o.y, -4.6)
	o.spark_at = Vector3(31.0, o.y + 1.7, 3.6)


# ---------- the open decks ----------

static func _bow(o: ShipRoom) -> void:
	var k := o.k
	o.sky = 1.0
	o.rust = 0.6
	# the open stairs to the front end of the flight deck
	var f: Array = ShipPlan.FLIGHTS[-1]
	var w: float = f[7] - f[6]
	o.at((f[6] + f[7]) / 2, f[2], -PI / 2)
	o.steps(absf(f[3] - f[2]), f[5] - f[4], -w / 2, w / 2)
	for s in [-1, 1]:
		o.rail([Vector3(0, 0.05, s * (w / 2 - 0.02)), Vector3(absf(f[3] - f[2]), f[5] - f[4] + 0.05, s * (w / 2 - 0.02))], 1.0)
	var q: Rect2 = ShipPlan.LANDINGS[-1][2]
	o.at(q.get_center().x, q.get_center().y, 0, ShipPlan.FLIGHT - ShipPlan.BOW)
	k.mat = ShipRoom.TREAD
	k.box(q.size.x, 0.07, q.size.y, 0, -0.07, 0, 0x4b555a)
	k.mat = 0.5
	k.box(q.size.x, 0.16, 0.06, 0, -0.22, q.size.y / 2 - 0.03, 0x59646a)
	k.box(q.size.x, 0.16, 0.06, 0, -0.22, -q.size.y / 2 + 0.03, 0x59646a)
	var e := q.size / 2
	o.rail([Vector3(-e.x + 0.6, 0, -e.y + 0.03), Vector3(e.x - 0.03, 0, -e.y + 0.03), Vector3(e.x - 0.03, 0, e.y)])
	for x: float in [31.35, 32.65]: # legs
		o.at(x, q.position.y + 0.1)
		k.box(0.12, ShipPlan.FLIGHT - ShipPlan.BOW, 0.12, 0, 0, 0, 0x59646a)
	o.at(32.0, -4.5)
	o.sign_at(Vector3(-0.72, 1.5, -0.3), 0.0, "FLIGHT DECK", 0.16)
	# the console for the deck gun, in a box against the rain
	var c: Array = ShipPlan.CONSOLES.filter(func(p: Array) -> bool: return p[0] == "bow")[0]
	o.at(c[2], c[3], c[4])
	k.prism([Vector2(0.62, 0), Vector2(1.35, 0), Vector2(1.35, 1.75), Vector2(0.62, 0.86)], -0.5, 0.5, 0x59646a)
	k.prism([Vector2(0.45, 1.72), Vector2(1.4, 1.95), Vector2(1.4, 2.02), Vector2(0.45, 1.79)], -0.56, 0.56, 0xb8892a)
	for s in [-1, 1]: k.prism([Vector2(0.62, 0.86), Vector2(1.38, 0.86), Vector2(1.38, 1.98), Vector2(0.7, 1.8)], s * 0.53 - 0.02, s * 0.53 + 0.02, 0x59646a)
	var t := ShipRoom.panel(Vector3(0.86, 1.3, 0), 0.5)
	var old := k.xf
	k.xf = o.side * t
	k.block(Vector3(0.94, 0.62, 0.06), Vector3(0, 0, -0.035), ShipRoom.BLACK)
	k.xf = old
	o._screen("weapons", t, 0.84, 0.53, 512, 0.04)
	o.sign_at(Vector3(0.44, 1.86, 0), 0.0, "DECK GUN", 0.11, 0x1a1c18, ShipRoom.OCHRE)


static func _main_deck(o: ShipRoom) -> void:
	o.sky = 0.8
	o.rust = 0.6
	for d: Array in ShipPlan.DOORS:
		if d[0] == o.id: o._door(d)
	o.h = 5.8 # the lamps hang under the flight deck
	for x: float in [-26.0, -14.0, -2.0, 10.0]:
		o.at(x, 0)
		o.shade(Vector3(0, 3.6, 0), 0x3a4a45, 0.3)
		o.light(0, 3.4, 0, ShipRoom.WARM, 11.0, 1.6)
