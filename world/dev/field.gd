extends Node3D
## Pictures of placed guns, trenches and houses in a real war, and of a battle for them:
## godot --path . --fixed-fps 60 res://world/dev/field.tscn -- <folder> [island]

var w := World.new()
var s := Sim.new("normal", 77)
var cam := Camera3D.new()
var out := ""


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	cam.far = 9000
	cam.near = 0.5
	cam.fov = 50
	add_child(cam)
	add_child(w)
	w.camera = cam
	w.set_quality(1)
	var at := s.island(a[1] if a.size() > 1 else "cinder")
	at.owner = 0
	s.sides[0].steel = 500.0
	s.sides[0].men = 100.0
	for u: Ent in s.own_units[1].duplicate():
		if u.type != "carrier":
			s.leave(u)
	for type: String in ["pump", "tower", "tower", "flak", "trench", "trench", "trench", "house", "house", "house"]:
		print(type, " ", s.build(0, at, type))
	for b in at.buildings:
		b.prog = 1.0
		b.hp = b.hp_max
	s.t = 40.0
	w.setup(s)
	RenderingServer.render_loop_enabled = false # there is no GPU here. It needs --fixed-fps
	var trench: Ent = at.buildings.filter(func(b: Ent) -> bool: return b.type == "trench")[0]
	var house: Ent = at.buildings.filter(func(b: Ent) -> bool: return b.type == "house")[0]
	_look(trench, 0.5, 30.0, 13.0)
	await _shot("trench-front")
	_look(trench, PI, 13.0, 9.0)
	await _shot("trench-back")
	_look(house, 0.6, 30.0, 12.0)
	await _shot("house")
	w.ghost = {"type": "trench", "x": at.x + 25.0, "z": at.z + 25.0, "a": 0.8, "ok": true}
	cam.look_at_from_position(Vector3(at.x + 1, at.r * 2.0, at.z + at.r * 0.9), Vector3(at.x, 0, at.z))
	await _shot("above")
	w.ghost = {}
	var f := Vector2.from_angle(trench.a)
	for i in 4:
		var u := s.add_unit("tank", 1, trench.x + f.x * 34.0 - f.y * (i * 9 - 14), trench.z + f.y * 34.0 + f.x * (i * 9 - 14), trench.a + PI)
		u.order = {"t": "hold"}
	s.add_unit("tank", 0, trench.x, trench.z, trench.a).order = {"t": "hold"}
	_look(trench, PI - 0.6, 40.0, 20.0)
	await _shot("battle", 40)
	Combat.kill(s, trench)
	Combat.kill(s, house)
	await _shot("ruin", 20)
	_look(house, 0.6, 30.0, 12.0)
	await _shot("ruin-house", 5)
	get_tree().quit()


func _look(b: Ent, turn: float, far: float, up: float) -> void:
	var d := Vector2.from_angle(b.a + turn) * far
	var y := w.ground_y(b.x, b.z)
	cam.look_at_from_position(Vector3(b.x + d.x, maxf(y, w.ground_y(b.x + d.x, b.z + d.y)) + up, b.z + d.y), Vector3(b.x, y + 1.5, b.z))


func _shot(name_: String, steps := 0) -> void:
	for i in maxi(steps, 4):
		if steps:
			s.step()
			for e: Dictionary in s.events:
				w.event(e)
		s.events.clear()
		w.sync(1.0, 0.1)
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name_])
	RenderingServer.render_loop_enabled = false
