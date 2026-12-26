extends Node3D
## Pictures of the world for a check by eye:
## godot --path . res://world/dev/shots.tscn -- <folder> <view,view or all> [quality]

var w := World.new()
var s := MockSim.new()
var cam := Camera3D.new()
var out := "/tmp/shots"
const VIEWS := ["carrier", "far", "bow", "island", "battle", "night", "storm", "map", "dusk", "deck", "models", "build", "sink", "fog", "fx", "inside", "side", "back", "stern", "front", "top", "flight_eye", "flight_eye2", "runway_eye", "main_eye", "main_eye2", "bow_eye", "house_eye", "dock", "dock_near", "landing", "title", "sunk"]


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var list := VIEWS if a.size() < 2 or a[1] == "all" else Array(a[1].split(","))
	cam.far = 9000
	cam.near = 0.5
	cam.fov = 50
	add_child(cam)
	add_child(w)
	w.camera = cam
	w.set_quality(int(a[2]) if a.size() > 2 else 1)
	var t0 := Time.get_ticks_msec()
	_fill()
	w.setup(s)
	print("setup ", Time.get_ticks_msec() - t0, " ms")
	for v: String in list:
		_view(v)
		for i in (90 if v == "sunk" else 45): # let the effects and the wakes live a little
			s.step()
			if v == "battle" and i > 20:
				_fight(i)
			_ride(v, i)
			if v == "sunk" and i == 5:
				w.event({"type": "dead", "id": s.sides[0].carrier.id, "x": 0, "z": 0, "unit": "carrier", "side": 0, "big": true})
			if v == "sink" and i == 5:
				w.event({"type": "dead", "id": s.sides[1].carrier.id, "x": 0, "z": 0, "unit": "carrier", "side": 1, "big": true})
			if v == "fx" and i > 38:
				_fight(i)
				if i == 41:
					w.event({"type": "splash", "x": s.island("harrow").x - 50, "z": s.island("harrow").z + 28, "hits": 1})
				if i == 40:
					w.fx.splash(s.island("harrow").x - 84, s.island("harrow").z + 46, 3)
			_place(v)
			w.sync(1.0, 0.1)
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, v])
		var c := func(x: int) -> int: return RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, x) + RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, x)
		print(v, ": draw calls ", c.call(RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), ", triangles ", c.call(RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
	t0 = Time.get_ticks_usec()
	for i in 200:
		w.sync(1.0, 0.016)
	print("sync ", (Time.get_ticks_usec() - t0) / 200.0, " us, ", s.by_id.size(), " Ents")
	get_tree().quit()


func _fill() -> void:
	var c: Ent = s.sides[0].carrier
	c.v = 14; c.sp = 14
	s.sides[1].carrier.v = 10
	for i in 5:
		s.deck(["scout", "striker", "striker", "lifter", "scout"][i], 0, i, ["camera", "rocket", "bomb", "", "radar"][i])
	s.island("foundry").known = 0
	s.island("foundry").owner = 0
	s.island("cinder").known = 0
	s.island("harrow").cap = 0.35
	s.island("harrow").cap_side = 0
	for p: Array in [["pump", 0, "cinder", 1], ["pump", 0, "cinder", 2], ["tower", 0, "cinder", 0], ["flak", 0, "cinder", 6], ["pump", 0, "foundry", 1], ["factory", 0, "foundry", 2], ["tower", 0, "foundry", 0], ["flak", 0, "foundry", 7], ["pump", 0, "foundry", 5],
			["tower", 1, "kettle", 0], ["tower", 1, "kettle", 3], ["tower", 1, "kettle", 5], ["flak", 1, "kettle", 7], ["factory", 1, "kettle", 1], ["pump", 1, "kettle", 2], ["tower", 2, "harrow", 0], ["tower", 2, "harrow", 3], ["pump", 0, "saltmarsh", 1], ["tower", 0, "saltmarsh", 0]]:
		s.build(p[0], p[1], p[2], p[3])
	s.build("factory", 0, "cinder", 4, 0.55)
	var h := s.island("harrow")
	for i in 5:
		var u := s.add("tank", 0, h.x - 48 + i * 7, h.z + 26 + (i % 2) * 13, -0.35, ["cannon", "missile", "aa", "robots", "cannon"][i])
		u.v = 1.5
		u.ta = -0.5 + i * 0.1
	for i in 3:
		s.add("tank", 1, h.x + 22 + i * 9, h.z - 14 - i * 9, 2.8, ["cannon", "aa", "cannon"][i]).hp = [30, 100, 15][i]
	for i in 4:
		s.add("robot", 0, h.x - 26 + i * 3, h.z + 14 - i * 3, -0.5).v = 1
	s.add("gunboat", 0, h.x - 135, h.z + 80, -0.6, "cannon").v = 9
	s.add("gunboat", 0, h.x - 118, h.z + 112, -0.4, "torpedo").v = 9
	s.add("striker", 0, h.x - 40, h.z + 10, -0.3, "rocket").alt = 32
	s.add("lifter", 0, h.x - 70, h.z + 30, -0.3).alt = 24
	s.units[-1].slung = s.add("tank", 0, -900, -900, 0, "cannon")
	s.add("gunboat", 0, 110, 880, -0.5, "aa").v = 14
	s.add("barge", 0, 90, 790, -0.5).v = 14
	s.units[-1].load = 5
	var a := s.add("striker", 0, 170, 800, -0.6, "torpedo")
	a.alt = 34; a.v = 30; a.rud = -0.8
	s.add("missile", 1, 360, 700, 2.6, "", "missile").alt = 25


func _fight(i: int) -> void:
	var h := s.island("harrow")
	var mine := s.units.filter(func(e: Ent) -> bool: return e.side == 0 and e.type in ["tank", "gunboat", "striker"] and Rules.dist(e.x, e.z, h.x, h.z) < 160)
	var foe := s.units.filter(func(e: Ent) -> bool: return e.side == 1 and e.type == "tank" and Rules.dist(e.x, e.z, h.x, h.z) < 160)
	for q in 2:
		var u: Ent = mine[(i + q * 3) % mine.size()]
		var f: Ent = foe[(i + q) % foe.size()]
		u.ta = atan2(f.z - u.z, f.x - u.x)
		w.event({"type": "shot", "from": u.id, "to": f.id, "time": 0.4, "kit": u.kit})
		f.ta = atan2(u.z - f.z, u.x - f.x)
		w.event({"type": "shot", "from": f.id, "to": u.id, "time": 0.4, "kit": f.kit})
	if i == 38:
		w.event({"type": "dead", "id": foe[0].id, "x": foe[0].x, "z": foe[0].z, "unit": "tank", "side": 1})
		s.units.erase(foe[0])
	if i % 9 == 0:
		w.event({"type": "splash", "x": h.x - 90 + i, "z": h.z + 70, "hits": 0})


## Units on the way in and out of the ship.
func _ride(v: String, i: int) -> void:
	var c: Ent = s.sides[0].carrier
	if v == "dock" or v == "dock_near":
		c.doors[2] = s.t + 1.0
		c.doors[3] = s.t + 1.0
	if i == 0:
		for u: Ent in _guests:
			s.units.erase(u)
			s.by_id.erase(u.id)
		_guests.clear()
		match v:
			"dock", "dock_near":
				_guests = [_guest("tank", -22, 13.6, PI / 2, "cannon"), _guest("gunboat", 2, 15.0, PI / 2, "cannon"), _guest("tank", -22, 26, PI / 2, "robots")]
			"landing":
				_guests = [_guest("striker", -4, 4, 0, "rocket"), _guest("lifter", 18, -4, 0, "")]
	for u: Ent in _guests:
		var p := Vector2(u.lx, u.lz).rotated(c.a)
		u.x = c.x + p.x
		u.z = c.z + p.y
		u.a = c.a + u.la
		s.old(u)


var _guests: Array = []


func _guest(type: String, x: float, z: float, a: float, kit: String) -> Ent:
	var u := s.add(type, 0, 0, 0, 0, kit)
	u.lx = x
	u.lz = z
	u.la = a
	u.ride = 1
	u.plane = type == "striker"
	u.alt = 22.0 if type == "striker" else 28.0
	return u


func _view(v: String) -> void:
	w._hidden.clear()
	s.sky = {"storm": "storm", "fog": "fog", "dusk": "cloud"}.get(v, "clear")
	s.t = {"night": 390.0, "dusk": 272.0, "sink": 60.0}.get(v, 40.0)
	cam.fov = 50


func _place(v: String) -> void:
	var c := w.carrier_xf()
	var h := s.island("harrow")
	var look := func(p: Vector3, t: Vector3) -> void: cam.look_at_from_position(p, t)
	match v:
		"carrier": look.call(c * Vector3(78, 34, -62), c * Vector3(2, 9, 0))
		"icon": # the middle 1:1 part becomes assets/icon.png
			cam.fov = 21
			look.call(c * Vector3(190, 60, -165), c * Vector3(1, 13, 0))
			for e: Ent in s.units:
				w.set_hidden(e.id, not e.deck and e.type != "carrier")
			w.set_hidden(s.missiles[0].id, true)
		"inside": look.call(c * Vector3(-32, 23.1, 0), c * Vector3(40, 14, 0))
		"side": look.call(c * Vector3(-4, 14, 92), c * Vector3(-2, 12, 0))
		"back": look.call(c * Vector3(-94, 22, 34), c * Vector3(-20, 14, 0))
		"stern": look.call(c * Vector3(-84, 40, -44), c * Vector3(-24, 14, 0))
		"front": look.call(c * Vector3(92, 26, 48), c * Vector3(6, 11, 0))
		"top": look.call(c * Vector3(-1, 96, 1), c * Vector3(0, 12, 0))
		"flight_eye": look.call(c * Vector3(26, 17.2, 7), c * Vector3(-30, 18, 0)) # eyes of somebody who walks
		"flight_eye2": look.call(c * Vector3(-14, 17.2, 10.6), c * Vector3(20, 16, -4))
		"runway_eye": look.call(c * Vector3(-29.5, 17.2, 6), c * Vector3(20, 15.6, 2))
		"main_eye": look.call(c * Vector3(-29, 11.2, 0.4), c * Vector3(10, 10.6, 0.6))
		"main_eye2": look.call(c * Vector3(17, 11.2, -1.4), c * Vector3(-14, 10.8, 5))
		"bow_eye": look.call(c * Vector3(26.4, 13.8, 6.8), c * Vector3(46, 13, -1))
		"house_eye": look.call(c * Vector3(-20, 11.2, -1.0), c * Vector3(-31, 11.0, 1.5))
		"dock": look.call(c * Vector3(-2, 9, 46), c * Vector3(-10, 6, 6))
		"dock_near": look.call(c * Vector3(14, 3, 26), c * Vector3(0, 5, 8))
		"landing": look.call(c * Vector3(20, 25, 34), c * Vector3(-6, 20, 2))
		"title": look.call(c * Vector3(84, 15, -58), c * Vector3(0, 13, 0))
		"fx": look.call(Vector3(h.x - 70, 30, h.z - 20), Vector3(h.x - 20, 6, h.z + 8))
		"night": look.call(c * Vector3(-92, 36, -58), c * Vector3(0, 10, 0))
		"far": look.call(c * Vector3(-190, 62, -120), c * Vector3(60, 6, 10))
		"bow": look.call(c * Vector3(74, 5, 30), c * Vector3(10, 13, 0))
		"deck": look.call(c * Vector3(-27, 28, 15), c * Vector3(6, 14, -3))
		"storm": look.call(c * Vector3(-120, 26, 66), c * Vector3(20, 12, 0))
		"fog": look.call(c * Vector3(-110, 30, -50), c * Vector3(20, 12, 0))
		"dusk": look.call(c * Vector3(105, 22, 62), c * Vector3(0, 12, 0))
		"island": look.call(Vector3(330, 62, 640), Vector3(446, 0, 505))
		"battle": look.call(Vector3(h.x - 62, 44, h.z + 58), Vector3(h.x + 0, 5, h.z - 6))
		"build":
			var p: Dictionary = s.island("cinder").pads[4]
			look.call(Vector3(p.x + 40, 34, p.z + 10), Vector3(p.x, 9, p.z))
		"sunk": look.call(Vector3(s.sides[0].carrier.x + 100, 40, s.sides[0].carrier.z + 70), Vector3(s.sides[0].carrier.x, 8, s.sides[0].carrier.z))
		"map": look.call(Vector3(640, 900, 1010), Vector3(640, 0, 660))
		"sink":
			look.call(Vector3(2215 - 130, 34, 800 + 100), Vector3(2215, 10, 800))
		"models": look.call(Vector3(h.x - 66, 16, h.z + 50), Vector3(h.x - 34, 4, h.z + 24))
