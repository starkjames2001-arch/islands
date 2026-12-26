extends Node3D
## Pictures of what lives and breaks on the islands, and the time that it needs:
## godot --path . --fixed-fps 60 res://world/dev/life.tscn -- <folder> [island,island]

const VIEWS := {
	"lantern": [40.0, "clear"], "maren": [40.0, "clear"], "cinder": [40.0, "clear"], "tern": [40.0, "clear"], "redoubt": [40.0, "clear"], "saltmarsh": [390.0, "clear"], "anvil": [40.0, "clear"]}

var w := World.new()
var s := MockSim.new()
var cam := Camera3D.new()


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	cam.far = 9000
	cam.near = 0.5
	cam.fov = 50
	add_child(cam)
	add_child(w)
	w.camera = cam
	w.set_quality(1)
	w.setup(s)
	RenderingServer.render_loop_enabled = false # there is no GPU here. It needs --fixed-fps
	for id: String in VIEWS:
		if a.size() > 1 and not id in a[1].split(","):
			continue
		s.t = VIEWS[id][0]
		s.sky = VIEWS[id][1]
		var one: Variant = s.island(id)
		var q: IslandMesh = w.isles[id]
		# the place with the most trees
		var best := Vector3(one.x, 0, one.z)
		var most := 0
		for p in q.plants:
			var n := w.land._trees(q, p.at.x, p.at.z, 14.0).size()
			if n > most:
				most = n
				best = p.at
		var d := Vector2(best.x - one.x, best.z - one.z).normalized()
		cam.look_at_from_position(best + Vector3(d.x * 34 + d.y * 10, 17, d.y * 34 - d.x * 10), best + Vector3(0, 2, 0))
		if id in ["tern", "redoubt", "saltmarsh"]:
			cam.look_at_from_position(best + Vector3(d.x * 50, 9 if id != "tern" else 26, d.y * 50), best + Vector3(0, 7, 0))
		if id == "tern":
			var f: Vector3 = w.land._flocks.filter(func(one2: Dictionary) -> bool: return w._isl_nodes.has("tern") and Vector2(one2.at.x - one.x, one2.at.z - one.z).length() < 100.0)[0].at
			cam.look_at_from_position(f + Vector3(-50, -7, 22), f + Vector3(0, 4, 0))
		if id == "cinder":
			cam.look_at_from_position(Vector3(one.x + cos(one.dock) * 150, 50, one.z + sin(one.dock) * 150), Vector3(one.x, 15, one.z))
		var tank: Ent = s.add("tank", 0, best.x + d.y * 22, best.z - d.x * 22, atan2(d.x, -d.y), "cannon")
		tank.v = 8.0
		await _run(20, tank)
		_cost(id + " quiet")
		await _run(60, tank)
		if id in ["lantern", "maren", "cinder"]:
			for i in 6:
				var p := best + Vector3(randf_range(-11, 11), 0, randf_range(-11, 11))
				p.y = w.ground_y(p.x, p.z)
				w._boom(p, [0.6, 1.8, 3.4][i % 3])
			await _run(150, null)
			await _shot("%s/%s-fire.png" % [a[0], id])
			_cost("%s, %d fires" % [id, w.land._fires.size()])
			await _run(600, null)
		await _shot("%s/%s-after.png" % [a[0], id])
	get_tree().quit()


func _run(n: int, tank: Ent) -> void:
	for i in n:
		if tank:
			s.old(tank)
			tank.x += cos(tank.a) * 0.5
			tank.z += sin(tank.a) * 0.5
		w.sync(1.0, 0.0667)
		if i % 20 == 0:
			await get_tree().process_frame


func _shot(path: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false


func _cost(what: String) -> void:
	var t0 := Time.get_ticks_usec()
	for i in 200:
		w.land.sync(0.0167, cam.position)
	print("%s: %.3f ms for each picture, %d trees" % [what, (Time.get_ticks_usec() - t0) / 200000.0, w.isles.values().reduce(func(n: int, q: IslandMesh) -> int: return n + q.plants.size(), 0)])
