extends RefCounted
## The two stair wells. The large one goes from the engine room to the bridge, around the hot pipe of the funnel.

const LIST := [["Bridge", 21.4], ["Radar  Captain", 18.4], ["Cabins  Flight deck", 15.5], ["Mess", 12.5], ["Main deck  Sick bay  Workshop", 9.5], ["Dock  Hangar", 2.4], ["Engine room", -2.0]]


static func build(o: ShipRoom) -> void:
	var big := o.id == "stairs"
	var k := o.k
	o.sky = 0.4
	o.rust = 0.6
	if big: o.shell({"low": 0x4d6468, "high": 0xa9a48e, "dado": 0.0, "line": 0x4d6468, "floor": 0x30373a, "roof": 0x59635f, "beams": ""})
	else: o.shell({"low": 0x5b6a4c, "high": 0xa9a48e, "dado": 0.0, "line": 0x5b6a4c, "floor": 0x30373a, "roof": 0x59635f, "beams": ""})
	for l: Array in ShipPlan.LANDINGS:
		if l[0] != o.id: continue
		var q: Rect2 = l[2]
		o.at(q.get_center().x, q.get_center().y, 0.0, l[1] - o.y)
		k.mat = ShipRoom.TREAD
		k.box(q.size.x, 0.06, q.size.y, 0, -0.06, 0, 0x4b555a)
		k.mat = 0.5
		k.box(q.size.x, 0.12, q.size.y, 0, -0.19, 0, 0x424c50)
		_band(o, q, l[1])
	for f: Array in ShipPlan.FLIGHTS:
		if f[0] != o.id: continue
		var up := signf(f[3] - f[2])
		if f[1] == "x": o.at(f[2], (f[6] + f[7]) / 2, 0.0 if up > 0 else PI, f[4] - o.y)
		else: o.at((f[6] + f[7]) / 2, f[2], PI / 2 * up, f[4] - o.y)
		var w: float = f[7] - f[6]
		var long := absf(f[3] - f[2])
		o.steps(long, f[5] - f[4], -w / 2, w / 2)
		# a rail on the open side, a bar on the wall
		var mid := side_z(o, f)
		o.rail([Vector3(0, 0.05, mid * (w / 2 - 0.03)), Vector3(long, f[5] - f[4] + 0.05, mid * (w / 2 - 0.03))], 0.95)
		k.mat = 0.8
		k.rod(Vector3(-0.2, 0.95, -mid * (w / 2 - 0.08)), Vector3(long + 0.2, f[5] - f[4] + 0.95, -mid * (w / 2 - 0.08)), 0.022, ShipRoom.BRASS, 6)
		k.mat = 0.5
	if big: _well(o)
	else: _front(o)


## The side of the flight that is open: 1 or -1 in local z
static func side_z(o: ShipRoom, f: Array) -> float:
	var c := o.r.get_center()
	var p := o.side.affine_inverse() * Vector3(c.x, 0, c.y)
	return signf(p.z)


## A coloured band on the walls at each floor, so the floors look different
static func _band(o: ShipRoom, q: Rect2, up: float) -> void:
	for w: String in ShipRoom.SIDES:
		var a := q.position.y if w[0] == "x" else q.position.x
		var b := q.end.y if w[0] == "x" else q.end.x
		var at_wall: bool = {"x0": absf(q.position.x - o.r.position.x), "x1": absf(q.end.x - o.r.end.x), "z0": absf(q.position.y - o.r.position.y), "z1": absf(q.end.y - o.r.end.y)}[w] < 0.05
		if not at_wall: continue
		var holes := [] # leave the doors free
		for d: Array in ShipPlan.DOORS:
			if o.id in [d[0], d[1]] and absf(d[2] - up) < 0.1 and d[3] == w[0]:
				var line: float = {"x0": o.r.position.x, "x1": o.r.end.x, "z0": o.r.position.y, "z1": o.r.end.y}[w]
				if minf(absf(d[4] - line), absf(d[5] - line)) < 0.05: holes.append([d[6] - d[7] / 2 - 0.1, d[6] + d[7] / 2 + 0.1])
		holes.sort()
		o.on_wall(w, 0.0, up - o.y)
		var sg := -1.0 if w in ["x0", "z1"] else 1.0
		var from := a
		for h: Array in holes + [[b, b]]:
			if h[0] - from > 0.02:
				var m: float = (from + h[0]) / 2 * sg
				o.k.box(0.012, 1.1, h[0] - from, -0.006, 0, m, 0x4d6468 if o.id == "stairs" else 0x5b6a4c)
				o.k.box(0.016, 0.05, h[0] - from, -0.008, 1.1, m, ShipRoom.OCHRE)
				o.k.box(0.03, 0.1, h[0] - from, -0.015, 0, m, ShipRoom.BLACK)
			from = h[1]


static func _well(o: ShipRoom) -> void:
	var k := o.k
	# the trunk: the pipe of the engine goes up to the funnel, behind plates and a grille
	o.at(-47.7, 0)
	k.box(2.45, o.h, 2.6, 0.225, 0, 0, 0x6d6a58) # and the shaft of the lift, on the side of the doors
	for i in 13:
		k.box(2.06, 0.05, 2.66, 0, i * 2.0, 0, 0x59646a)
		for s in [-1, 1]:
			k.bolts(Vector3(-0.9, i * 2.0 + 0.12, s * 1.31), Vector3(0.9, i * 2.0 + 0.12, s * 1.31), 6, 0.035)
	k.mat = 0.7
	for s in [-1, 1]:
		for i in 3: k.rod(Vector3(-0.6 + i * 0.35, 0, s * 1.42), Vector3(-0.6 + i * 0.35, o.h, s * 1.42), 0.06, [0x77848a, ShipRoom.RED, 0x8a7434][i], 7)
		for i in 4: k.rod(Vector3(0.62 + i * 0.07, 0, s * 1.36), Vector3(0.62 + i * 0.07, o.h, s * 1.36), 0.028, [ShipRoom.BLACK, 0x2f3a40, 0x3d2a22, 0x20342f][i], 5)
	k.mat = 0.5
	# plates close the holes between the stairs and the trunk at the main deck, and rails close the rest
	for l: Array in ShipPlan.LANDINGS:
		if l[0] != "stairs": continue
		var q: Rect2 = l[2]
		o.at(0, 0, 0.0, l[1] - o.y)
		var door_side: bool = q.position.x > -47
		var x := q.position.x + 0.05 if door_side else q.end.x - 0.05
		if door_side:
			for s in [-1, 1]: o.rail([Vector3(x, 0, s * 1.34), Vector3(x, 0, s * 2.05)])
			if l[1] != ShipPlan.SHAFT:
				o.at(-46.25, 0, PI, l[1] - o.y)
				lift(o)
				o.at(0, 0, 0.0, l[1] - o.y)
		else: o.rail([Vector3(x, 0, -2.05), Vector3(x, 0, 2.05)])
		if door_side:
			if l[1] == ShipPlan.BRIDGE: o.rail([Vector3(x, 0, 2.05), Vector3(x, 0, 3.95)])
			if l[1] == ShipPlan.ENGINE: o.rail([Vector3(x, 0, -3.95), Vector3(x, 0, -2.05)])
		if l[1] == ShipPlan.MAIN:
			for s in [-1, 1]: k.box(3.0, 0.05, 0.78, -47.7, -0.06, s * 1.7, 0x4b555a)
			k.box(0.55, 0.05, 2.6, -46.45, -0.06, 0, 0x4b555a)
	for i in LIST.size(): # at each door: the list of all floors
		var up: float = LIST[i][1]
		o.at(-44.5, -3.2 if up != ShipPlan.RADAR else 0.55, 0.0, up - o.y)
		k.soft(0.05, 1.42, 1.5, -0.025, 0.75, 0, 0x26343a, 0.015)
		for j in LIST.size():
			var here := i == j
			o.sign_at(Vector3(-0.055, 2.05 - j * 0.185, 0), 0.0, LIST[j][0], 0.12 if not here else 0.14, 0x14191d if here else 0xb9c4bc, ShipRoom.HOT if here else 0x26343a)
		o.at(-44.5, 0)
		var z := -1.35 if up not in [ShipPlan.MAIN, ShipPlan.RADAR] else (1.6 if up == ShipPlan.MAIN else -3.2)
		if up == ShipPlan.MAIN: z = -1.5
		o.cage(Vector3(0, up - o.y + 2.35, z))
		o.at(-45.3, 0.4)
		o.light(0, up - o.y + 2.2, 0, ShipRoom.WARM, 6.0, 1.5)
		o.at(-50.5, 0, PI)
		if up < ShipPlan.BRIDGE:
			o.cage(Vector3(0, up - o.y + (3.6 if up != ShipPlan.HOLD else 3.9), 0))
	o.at(-49.8, 0)
	for up: float in [2.6, 7.4, 13.4, 19.4, 24.6]:
		o.light(0, up - o.y - 2.0 + 2.2, 0, ShipRoom.WARM, 6.5, 1.0)
	# at the main deck landing: life jackets, hose, first aid
	o.on_wall("x1", 3.2, ShipPlan.MAIN - o.y)
	o.hose(0.0, 1.4)
	o.on_wall("x1", 0.6, ShipPlan.MESS - o.y)
	o.photos(-0.9, 1.6, 5)
	o.on_wall("x1", 0.0, ShipPlan.FLIGHT - o.y)
	o.lifebelt(-0.6)
	o.on_wall("x1", 0.0, ShipPlan.HOLD - o.y)
	o.hose(-0.7, 1.3)
	o.on_wall("x1", 0.0, 0.0)
	o.fire_point(-0.6)
	o.fire_at = Vector3(-45.3, ShipPlan.MAIN, 0.6)
	o.alarm_at = Vector3(-45.3, ShipPlan.MAIN + 2.4, 0.4)


## A closed door of the lift, with the button beside it. The present place of o is a wall, see ShipRoom.on_wall().
static func lift(o: ShipRoom) -> void:
	var k := o.k
	for s in [-1, 1]:
		k.box(0.07, 2.12, 0.1, -0.035, 0, s * 0.62, 0x3a464b)
		k.box(0.03, 2.04, 0.56, -0.015, 0, s * 0.285, 0x9aa6aa)
		k.box(0.035, 0.5, 0.36, -0.0175, 1.25, s * 0.285, 0x26343a)
		k.box(0.036, 0.12, 0.56, -0.018, 0.12, s * 0.285, ShipRoom.OCHRE)
		k.box(0.05, 1.1, 0.03, -0.025, 0.7, s * 0.03, 0x59646a)
	k.box(0.07, 0.1, 1.34, -0.035, 2.06, 0, 0x3a464b)
	k.box(0.03, 0.02, 1.2, -0.015, 0, 0, 0x14191d)
	k.box(0.04, 0.26, 0.15, -0.02, 1.05, 0.86, 0x26343a)
	o.glow.block(Vector3(0.02, 0.05, 0.05), Vector3(-0.045, 1.24, 0.86), ShipRoom.HOT)
	o.glow.block(Vector3(0.02, 0.05, 0.05), Vector3(-0.045, 1.13, 0.86), 0x4fd6c6)
	o.sign_at(Vector3(-0.05, 2.3, 0), 0.0, "LIFT", 0.2, ShipRoom.HOT, 0x14191d)


static func _front(o: ShipRoom) -> void:
	var k := o.k
	var words := {ShipPlan.HOLD: "DOCK, HANGAR, BARRACKS", ShipPlan.GUNS: "GUN ROOM", ShipPlan.MAIN: "MAIN DECK", ShipPlan.BOW: "BOW, DECK GUN"}
	for l: Array in ShipPlan.LANDINGS:
		if l[0] != "front_stairs": continue
		var q: Rect2 = l[2]
		o.at(0, 0, 0.0, l[1] - o.y)
		var z := q.position.y + 0.05 if q.position.y > 0 else q.end.y - 0.05
		o.rail([Vector3(22.1, 0, z), Vector3(22.9, 0, z)])
		if l[1] == ShipPlan.HOLD: o.rail([Vector3(22.9, 0, z), Vector3(24.45, 0, z)])
		if l[1] == ShipPlan.BOW: o.rail([Vector3(22.9, 0, z), Vector3(24.45, 0, z)])
		var w := "z1" if q.position.y > 0 else "z0"
		o.on_wall(w, 22.5, l[1] - o.y)
		lift(o)
		o.sign_at(Vector3(-0.02, 2.66, 0), 0.0, words[l[1]], 0.2, 0x14191d, ShipRoom.HOT)
		o.cage(Vector3(0, 2.3, -1.1))
		o.light(-0.9, 2.3, 0, ShipRoom.WARM, 6.0, 1.6)
	o.at(22.5, 0)
	for i in 4: # pipes in the eye of the stairs
		k.rod(Vector3(-0.18 + i * 0.12, 0, 0.9), Vector3(-0.18 + i * 0.12, o.h, 0.9), 0.045, [0x77848a, ShipRoom.RED, 0x8a7434, ShipRoom.BLACK][i], 7)
	o.on_wall("x0", -2.95, 0)
	o.hose(0, 1.3)
	# the outside of the well, seen from the main deck
	o.at(0, 0, 0.0, ShipPlan.MAIN - o.y)
	var top := 5.0
	k.box(0.08, top, 2.0 + 3.6 + 0.4, 20.44, 0, -0.6, 0x7b7564) # x0, left of the door
	k.box(0.08, top, 0.1, 20.44, 0, 3.55, 0x7b7564)
	k.box(0.08, top - ShipPlan.DOOR_H, 1.1, 20.44, ShipPlan.DOOR_H, 2.95, 0x7b7564)
	for s in [-1, 1]: k.box(4.2, top, 0.08, 22.5, 0, s * 3.65, 0x7b7564)
	k.box(0.09, top - 2.6 - ShipPlan.DOOR_H, 7.2, 24.56, 2.6 + ShipPlan.DOOR_H, 0, 0x7b7564)
	k.box(0.09, ShipPlan.DOOR_H, 6.0, 24.56, 2.6, 0.6, 0x7b7564)
	k.box(0.09, ShipPlan.DOOR_H, 0.1, 24.56, 2.6, -3.55, 0x7b7564)
	o.fire_at = Vector3(22.5, ShipPlan.GUNS, -2.9)
	o.alarm_at = Vector3(22.5, ShipPlan.GUNS + 2.4, -3.2)
