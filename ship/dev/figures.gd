extends Node3D
## Pictures of the body alone. gshot . res://ship/dev/figures.tscn -- <folder> <jobs,walk,run,acts...>

const ACTS := ["stand", "fold", "hips", "behind", "wipe", "gauge", "work", "wrench", "pad", "drink", "look", "talk", "salute", "wave",
	"sit", "eat", "type", "doze", "sleep", "down", "spray", "shell", "load", "guard", "aim", "squat", "jack", "pushup", "climb", "helmet"]
var cam := Camera3D.new()


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	light(self)
	var floor_ := MeshInstance3D.new()
	floor_.mesh = Kit.new().box(40, 0.2, 40, 0, -0.2, 0, 0x5b666c).mesh()
	floor_.material_override = Models.material()
	add_child(floor_)
	add_child(cam)
	cam.fov = 30
	for v: String in (a[1] if a.size() > 1 else "jobs").split(","):
		await picture(v, out)
	get_tree().quit()


static func light(to: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -140, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	to.add_child(sun)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color("93a5ae")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("c2d0d8")
	e.environment.ambient_light_energy = 0.55
	e.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	to.add_child(e)


func person(job: String, id: int, at: Vector3, turn := 0.0) -> ShipFigure:
	var p := Person.new()
	p.id = id
	p.job = job
	p.name = CrewRules.NAMES[id % CrewRules.NAMES.size()]
	var f := ShipFigure.new()
	add_child(f)
	f.setup(p)
	f.position = at
	f.rotation.y = -turn
	f.add_to_group("f")
	return f


func picture(v: String, out: String) -> void:
	for f in get_tree().get_nodes_in_group("f"):
		f.free()
	var jobs := CrewRules.JOBS.keys()
	match v:
		"jobs":
			for i in 5:
				var f := person(jobs[i], i * 5 + 2, Vector3(0, 0, (i - 2) * 0.95), 0.25)
				var b := person(jobs[i], i * 5 + 3, Vector3(-2.2, 0, (i - 2) * 1.05), PI + 0.5)
				f.act = "helmet" if i == 2 else "stand"
				run([f, b], 1.0)
			cam.look_at_from_position(Vector3(8.4, 1.7, 0.6), Vector3(0, 0.95, 0))
		"faces":
			for i in 10:
				var f := person(jobs[i % 5], i * 3 + 1, Vector3(-0.9 * (i / 5), (i / 5) * 0.45, (i % 5 - 2) * 0.55), 0.2)
				run([f], 0.4)
			cam.look_at_from_position(Vector3(4.6, 2.0, 0), Vector3(0, 1.62, 0))
		"walk", "run", "stairs", "limp":
			for i in 6:
				var f := person(jobs[i % 5], i + 2, Vector3(0, 0, (i - 2.5) * 1.35), PI / 2)
				f.limp = v == "limp"
				f.speed = 3.4 if v == "run" else 0.9 if v == "limp" else 1.3 if v == "stairs" else 1.6
				f.slope = 0.7 if v == "stairs" else 0.0
				run([f], 1.0)
				f._step = i / 6.0
				f.animate(0.0001)
			cam.look_at_from_position(Vector3(15, 1.6, 0), Vector3(0, 0.9, 0))
		_:
			var list: Array = ACTS if v == "acts" else [v]
			if v.begins_with("acts") and v.length() > 4:
				list = ACTS.slice(int(v[4]) * 10, int(v[4]) * 10 + 10)
			for i in list.size():
				var act: String = list[i]
				var job: String = "gunner" if act in ["shell", "load"] else "soldier" if act in ["guard", "aim", "pushup", "squat", "jack"] else "pilot" if act in ["helmet", "climb"] else jobs[i % 5]
				var f := person(job, i * 3 + 4, Vector3(-(i / 5) * 2.4, 0, (i % 5 - 2) * 1.5), 0.6)
				f.act = act
				if act in ["sleep"]:
					box(f, Vector3(2.0, 0.55, 0.8), Vector3(0, 0, 0))
				if act in ["sit", "eat", "type", "doze"]:
					box(f, Vector3(0.45, 0.46, 0.45), Vector3(-0.08, 0, 0))
				f.talking = act == "talk"
				run([f], 1.35)
			cam.look_at_from_position(Vector3(9.5, 4.2, 2.6), Vector3(-1.0, 0.55, 0))
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, v])


func box(f: Node3D, s: Vector3, at: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = Kit.new().box(s.x, s.y, s.z, at.x, at.y, at.z, 0x7d888e).mesh()
	m.material_override = Models.material()
	f.add_child(m)


func run(list: Array, t: float) -> void:
	for f: ShipFigure in list:
		for i in int(t * 30):
			f.animate(1.0 / 30)
