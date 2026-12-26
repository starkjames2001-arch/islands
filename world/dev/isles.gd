extends Node3D
## Pictures of each island, for a check by eye:
## godot --path . --fixed-fps 60 res://world/dev/isles.tscn -- <folder> <island,island or all> [view: air, low, top] [time of the day in seconds]

var w := World.new()
var s := MockSim.new()
var cam := Camera3D.new()


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var views := Array(a[2].split(",")) if a.size() > 2 else ["air"]
	cam.far = 9000
	cam.near = 0.5
	cam.fov = 50
	add_child(cam)
	add_child(w)
	w.camera = cam
	w.set_quality(1)
	s.t = float(a[3]) if a.size() > 3 else 40.0
	for one: Variant in s.islands: # some buildings, to see the size
		var side: int = 1 if one.known == 1 else 0
		for q: Array in [["pump", 1], ["tower", 0], ["flak", 4], ["factory", 7]]:
			if one.id != "saltmarsh" or q[1] < 2:
				s.build(q[0], side, one.id, q[1])
	var t0 := Time.get_ticks_msec()
	w.setup(s)
	print("setup ", Time.get_ticks_msec() - t0, " ms")
	RenderingServer.render_loop_enabled = false # there is no GPU here. It needs --fixed-fps
	for one: Variant in s.islands:
		if a.size() > 1 and a[1] != "all" and not one.id in a[1].split(","):
			continue
		for v: String in views:
			_place(one, v)
			for i in 40:
				w.sync(1.0, 0.1)
				await get_tree().process_frame
			RenderingServer.render_loop_enabled = true
			for i in 3:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s-%s.png" % [out, one.id, v])
			var info := func(x: int) -> int: return RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, x)
			print(one.id, " ", v, ": draw calls ", info.call(RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), ", triangles ", info.call(RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
			RenderingServer.render_loop_enabled = false
	get_tree().quit()


func _place(one: Variant, v: String) -> void:
	var d := Vector2.from_angle(one.dock + 0.45)
	match v:
		"top": cam.look_at_from_position(Vector3(one.x + 1, one.r * 3.1, one.z), Vector3(one.x, 0, one.z))
		"low":
			var p := Vector2.from_angle(one.dock) * 17.0
			cam.look_at_from_position(Vector3(one.x + p.x, w.ground_y(one.x + p.x, one.z + p.y) + 5.0, one.z + p.y), Vector3(one.x - p.x * 3, 8, one.z - p.y * 3))
		_: cam.look_at_from_position(Vector3(one.x + d.x * one.r * 1.75, one.r * 0.75, one.z + d.y * one.r * 1.75), Vector3(one.x, 4, one.z))
