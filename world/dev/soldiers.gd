extends Node3D
## Pictures of the soldiers on foot, and their cost:
## godot --path . --fixed-fps 60 res://world/dev/soldiers.tscn -- <folder>
## godot --headless --path . res://world/dev/soldiers.tscn -- time

var w := World.new()
var s := Sim.new("normal", 77)
var cam := Camera3D.new()
var out := ""
var at: Island


func _ready() -> void:
	out = OS.get_cmdline_user_args()[0]
	cam.far = 9000
	cam.near = 0.3
	cam.fov = 45
	add_child(cam)
	add_child(w)
	w.camera = cam
	w.set_quality(1)
	at = s.island("cinder")
	at.owner = 0
	s.sides[0].steel = 500.0
	s.sides[0].men = 100.0
	for side in 2:
		for u: Ent in s.own_units[side].duplicate():
			if u.type != "carrier":
				s.leave(u)
	for type: String in ["tower", "trench", "house"]:
		s.build(0, at, type)
	for b in at.buildings:
		b.prog = 1.0
		b.hp = b.hp_max
	s.t = 40.0
	w.setup(s)
	if out == "time":
		_time()
		return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false # there is no GPU here. It needs --fixed-fps
	await _pictures()
	get_tree().quit()


func _pictures() -> void:
	# the poses of all kits, side by side
	var flat := Vector2(at.x + cos(1.0) * at.r * 0.55, at.z + sin(1.0) * at.r * 0.55)
	var n := 0
	for side in 2:
		for kit: String in Soldiers.KITS:
			var u := _squad(side, kit, flat.x + n % 3 * 9.0, flat.y + (n / 3) * 9.0, -1.57)
			u.aim = 1 if n % 3 == 1 else 0
			u.dug = n % 3 == 2
			n += 1
	_look(flat.x + 9.0, flat.y + 3.0, -1.2, 19.0, 6.0)
	await _run(20)
	await _shot("poses")
	_look(flat.x, flat.y, -1.1, 8.0, 2.6)
	await _shot("near")
	_look(flat.x + 9.0, flat.y, -2.0, 9.0, 2.6)
	await _shot("near-fight")
	_look(flat.x + 18.0, flat.y, -1.0, 9.0, 2.2)
	await _shot("near-dug")
	_clear()
	# the picture for the UI
	var show := Models.node("soldiers", 0, "rockets")
	show.add_child(Soldiers.crew_node(0, "rockets"))
	add_child(show)
	show.position = Vector3(flat.x, w.ground_y(flat.x, flat.y) + 1.0, flat.y)
	_look(flat.x, flat.y, 0.9, 9.0, 4.0)
	await _shot("ui")
	show.queue_free()
	# they run
	var r1 := _squad(0, "rifles", flat.x, flat.y, 0.0)
	await _run(30, func() -> void: _go(r1, 7.0))
	_look(r1.x, r1.z, 1.2, 11.0, 3.0)
	await _shot("run")
	_clear()
	# at sea, landing, the empty boat
	var way := 0.35
	var sh := Rules.shore(at.x, at.z, at.r, way) if true else at.r
	var b1 := _squad(0, "rockets", at.x + cos(way) * (sh + 32.0), at.z + sin(way) * (sh + 32.0), way + PI)
	var b2 := _squad(1, "charges", at.x + cos(way) * (sh + 38.0) + 9.0, at.z + sin(way) * (sh + 38.0) - 9.0, way + PI)
	await _run(30, func() -> void: _go(b1, 13.0); _go(b2, 13.0))
	_look(b1.x, b1.z, way + 0.8, 12.0, 4.0)
	await _shot("boat")
	_look((b1.x + b2.x) / 2, (b1.z + b2.z) / 2, way + 0.5, 34.0, 12.0)
	await _shot("boats")
	while w.ground_y(b1.x, b1.z) <= Sea.Y + 0.12:
		await _run(6, func() -> void: _go(b1, 13.0); _go(b2, 13.0))
	b1.beach = [b1.x - cos(b1.a) * 1.5, b1.z - sin(b1.a) * 1.5, b1.a]
	await _run(18, func() -> void: _go(b1, 7.0); _go(b2, 13.0))
	_look(b1.x, b1.z, way + 0.9, 17.0, 6.0)
	await _shot("landing")
	await _run(90, func() -> void: _go(b1, 7.0))
	_look((b1.x + b1.beach[0]) / 2, (b1.z + b1.beach[1]) / 2, way + 0.9, 24.0, 9.0)
	await _shot("beach")
	b2.a = way
	b2.x += cos(way) * 25.0
	b2.z += sin(way) * 25.0
	await _run(5)
	s.leave(b2)
	b2.hp = 0.0
	await _run(60)
	_look(b2.x, b2.z, way + 0.6, 14.0, 6.0)
	await _shot("sinks")
	_clear()
	# in a trench, against an enemy squad with a tank
	var trench: Ent = at.buildings.filter(func(b: Ent) -> bool: return b.type == "trench")[0]
	trench.a = atan2(at.z - trench.z, at.x - trench.x) + 1.0 # to the land, so that the enemy squads stand on it
	w.setup(s)
	var f := Vector2.from_angle(trench.a)
	var d := _squad(0, "rifles", trench.x, trench.z, trench.a)
	d.dug = true
	var e1 := _squad(1, "rifles", trench.x + f.x * 30.0 - f.y * 7.0, trench.z + f.y * 30.0 + f.x * 7.0, trench.a + PI)
	var e2 := _squad(1, "rockets", trench.x + f.x * 32.0 + f.y * 9.0, trench.z + f.y * 32.0 - f.x * 9.0, trench.a + PI)
	d.aim = e1.id
	e1.aim = d.id
	e2.aim = d.id
	await _run(10)
	_fire(d, e1)
	_fire(e1, d)
	await _run(3)
	_look(trench.x, trench.z, trench.a + PI + 0.7, 15.0, 6.0)
	await _shot("trench")
	_fire(d, e1)
	_fire(e2, d)
	e1.hp = 40.0
	await _run(12)
	_fire(e1, d)
	await _run(3)
	_look(trench.x + f.x * 14, trench.z + f.y * 14, trench.a - 1.9, 40.0, 14.0)
	await _shot("battle")
	e1.hp = 0.0
	s.leave(e1)
	w.event({"type": "dead", "id": e1.id, "unit": "soldiers", "side": 1, "x": e1.x, "z": e1.z})
	await _run(50)
	_look(e1.x, e1.z, trench.a + 2.0, 12.0, 6.0)
	await _shot("fallen")
	var c1 := _squad(0, "charges", e2.x - f.x * 9.0, e2.z - f.y * 9.0, trench.a)
	c1.aim = e2.id
	await _run(10)
	_fire(c1, e2)
	await _run(14)
	_look(c1.x + f.x * 4, c1.z + f.y * 4, trench.a - 1.6, 17.0, 6.0)
	await _shot("throw")
	await _run(16)
	await _shot("blast")
	# how they look from a normal height
	_look(trench.x, trench.z, trench.a + 2.0, 110.0, 70.0)
	await _shot("far")


func _squad(side: int, kit: String, x: float, z: float, a: float) -> Ent:
	var u := s.add_unit("soldiers", side, x, z, a)
	u.set_kit(kit)
	return u


func _clear() -> void:
	for u: Ent in s.units.duplicate():
		if u.type == "soldiers":
			s.leave(u)


func _go(u: Ent, speed: float) -> void:
	u.v = speed
	u.x += cos(u.a) * speed / 60.0
	u.z += sin(u.a) * speed / 60.0


func _fire(u: Ent, e: Ent) -> void:
	w.event({"type": "shot", "from": u.id, "to": e.id, "time": 0.15 if u.kit == "rifles" else 0.5, "kit": u.kit, "big": false, "close": false})


func _look(x: float, z: float, turn: float, far: float, up: float) -> void:
	var d := Vector2.from_angle(turn) * far
	var y := maxf(w.ground_y(x, z), 0.0)
	cam.look_at_from_position(Vector3(x + d.x, maxf(y, w.ground_y(x + d.x, z + d.y)) + up, z + d.y), Vector3(x, y + 1.2, z))


func _run(frames: int, each := Callable()) -> void:
	for i in frames:
		if each.is_valid():
			each.call()
		for u in s.units:
			u.snapshot()
			if u.type == "soldiers" and u.aim:
				var e := s.ent(u.aim)
				if e != null:
					u.ta = u.bearing(e)
			elif u.type == "soldiers":
				u.ta = u.a
		w.sync(1.0, 1.0 / 60.0)
		if i % 10 == 0:
			await get_tree().process_frame


func _shot(name_: String) -> void:
	w.sync(1.0, 0.0)
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name_])
	RenderingServer.render_loop_enabled = false


## The time of 20 squads that run, and of the same squads in a fight.
func _time() -> void:
	for i in 20:
		var a := i * 2.4
		_squad(i % 2, Soldiers.KITS[i % 3], at.x + cos(a) * at.r * 0.5, at.z + sin(a) * at.r * 0.5, a)
	cam.position = Vector3(at.x, 60, at.z + 100)
	for fight: bool in [false, true]:
		var sum := 0
		for i in 400:
			for u in s.units:
				if u.type == "soldiers":
					u.aim = 1 if fight else 0
					u.v = 0.0 if fight else 7.0
					if not fight:
						u.a += 0.02
						u.x += cos(u.a) * 7.0 / 60.0
						u.z += sin(u.a) * 7.0 / 60.0
			for u in s.units:
				u.snapshot()
			w.sync(1.0, 1.0 / 60.0)
			var t := Time.get_ticks_usec()
			w.people.sync(1.0 / 60.0, 1.0, w, cam.position)
			sum += Time.get_ticks_usec() - t
		print("%s: %.2f ms for %d people" % ["fight" if fight else "run", sum / 400.0 / 1000.0, w.people.drawn])
	get_tree().quit()
