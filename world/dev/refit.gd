extends Node3D
## Pictures of shipbuilding on the open decks, and of the wrecks at sea:
## gshot . res://world/dev/refit.tscn -- <folder> <view,view or all> [quality]
## A view is the name of a ship (SHIPS), then where the camera is (EYES): "start.side", "heavy.front@night". Or bay.<look|item>, mount.<look|item>, sea.<kind>[.empty]

const LISTED := ["start.side", "start.front", "start.port", "start.main", "start.main2", "middle.side", "middle.front", "middle.main", "heavy.front", "heavy.side", "heavy.bow", "rocket.front", "rocket.high", "rocket.bow", "rocket.roof", "heavy.front@night", "middle.main@night"]
const SHIPS := {
	"start": {},
	"middle": {"aft_port": "ok|generator", "aft_star": "build|stores|60", "fore_port": "ok|bunks", "fore_star": "ok|smelter", "bow_mount": "ok|flak", "deck_mount": "build|launcher|55", "hull": "build|plates|60"},
	"heavy": {"bow_gun": "ok|heavy_gun", "bow_mount": "ok|flak", "deck_mount": "ok|flak", "roof_mount": "ok|flak", "hull": "ok|armour", "aft_port": "ok|magazine", "aft_star": "ok|generator", "fore_port": "ok|tanks", "fore_star": "ok|smelter"},
	"rocket": {"bow_gun": "ok|light_gun", "bow_mount": "ok|tubes", "deck_mount": "ok|launcher", "roof_mount": "ok|mast", "hull": "ok|plates", "aft_port": "ok|bunks", "aft_star": "ok|stores", "fore_port": "ok|generator", "fore_star": "ok|workshop"},
	"burnt": {"bow_gun": "wreck|heavy_gun", "bow_mount": "wreck|flak", "deck_mount": "wreck|launcher", "roof_mount": "wreck|mast", "hull": "bad|armour", "aft_port": "wreck|bunks", "aft_star": "wreck|tanks", "fore_port": "bad|generator", "fore_star": "wreck|workshop"},
}
const EYES := {
	"side": [Vector3(4, 16, 84), Vector3(-1, 11, 0)], "port": [Vector3(-4, 14, -84), Vector3(-1, 11, 0)], "front": [Vector3(84, 25, 58), Vector3(4, 10, 0)], "bow": [Vector3(66, 24, -30), Vector3(34, 13, -2)], "high": [Vector3(38, 44, 52), Vector3(-2, 13, 0)],
	"main": [Vector3(-29, 11.2, 0.4), Vector3(10, 10.9, 0.2)], "main2": [Vector3(18, 11.2, -0.8), Vector3(-14, 10.9, 1.0)], "roof": [Vector3(-24, 33, 20), Vector3(-41, 26, 0)], "bow_eye": [Vector3(27.5, 13.8, 6.8), Vector3(42, 13.6, -1.6)], "deck_eye": [Vector3(2.0, 17.2, 7.2), Vector3(8.4, 16.4, 13.2)],
	"near_side": [Vector3(14, 8, 34), Vector3(4, 8, 8)], "near_port": [Vector3(-26, 8, -36), Vector3(-6, 8, -8)],
}

var w := World.new()
var s := MockSim.new()
var cam := Camera3D.new()
var out := "/tmp/refit"
var refit: ShipRefit


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var list := LISTED if a.size() < 2 or a[1] == "all" else Array(a[1].split(","))
	cam.far = 9000
	cam.near = 0.1
	add_child(cam)
	add_child(w)
	w.camera = cam
	w.set_quality(int(a[2]) if a.size() > 2 else 1)
	s.sides[0].carrier.v = 9
	for v: String in list:
		RenderingServer.render_loop_enabled = false # only the pictures are drawn
		var t0 := Time.get_ticks_usec()
		await _view(v)
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, v.replace("|", "_")])
		var rid := get_viewport().get_viewport_rid()
		var c := func(x: int) -> int: return RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, x) + RenderingServer.viewport_get_render_info(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, x)
		print(v, ": draw calls ", c.call(RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), ", triangles ", c.call(RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), ", ", (Time.get_ticks_usec() - t0) / 1000, " ms")
	get_tree().quit()


## One ship. what: place -> "look|item|percent"
func ship(what: Dictionary) -> ShipRefit:
	var r := ShipRefit.new()
	for id: String in RefitRules.SLOTS:
		var first: Array = RefitRules.SLOTS[id].start
		r.slots[id] = {"state": first[0], "item": first[1], "hp": 100.0, "on": true, "find": ""}
	for id: String in what:
		var p: PackedStringArray = what[id].split("|")
		r.slots[id].state = "ok" if p[0] == "bad" else "wreck" if p[0] == "fix" else p[0]
		r.slots[id].item = p[1] if p.size() > 1 else ""
		r.slots[id].hp = 30.0 if p[0] == "bad" else 0.0 if p[0] == "wreck" else 100.0
		if p[0] == "build" or p[0] == "fix":
			r.queue.append({"slot": id, "do": "build" if p[0] == "build" else "repair", "item": p[1], "done": float(p[2]) / 100.0 if p.size() > 2 else 0.1, "time": 60.0})
	return r


func _view(v: String) -> void:
	s.t = 40.0
	if v.ends_with("@night"):
		s.t = 390.0
	var p := v.trim_suffix("@night").split(".")
	var c := Vector3.ZERO
	var eye: Array = EYES.get(p[1], EYES.side)
	cam.fov = 50
	s.wrecks = []
	match p[0]:
		"sea":
			refit = ship(SHIPS.middle)
			var kinds := SeaWrecks.KINDS if p[1] == "all" else [p[1]]
			for i in kinds.size():
				s.wrecks.append({"id": "w%d" % i, "name": "", "x": 420.0 + i * 130.0, "z": 1040.0 + 40.0 * (i % 2), "a": 0.5 + i * 0.4, "found": 1.0 if p.size() > 2 else 0.2, "kind": kinds[i]})
			eye = [Vector3(420, 22, 1130), Vector3(420, 5, 1040)] if p[1] != "all" else [Vector3(560, 60, 1330), Vector3(615, 0, 1050)]
		"bay", "mount":
			var id := "aft_port" if p[0] == "bay" else "deck_mount"
			var id2 := "fore_star" if p[0] == "bay" else "bow_mount"
			refit = ship({id: p[1], id2: p[1]})
			refit.queue.sort_custom(func(x: Dictionary, _y: Dictionary) -> bool: return x.slot == id)
			eye = [Vector3(-13.4, 11.2, -0.6), Vector3(-9.4, 11.5, -8.6)] if p[0] == "bay" else [Vector3(3.6, 17.2, 7.0), Vector3(7.8, 16.9, 13.2)]
			cam.fov = 74
		_:
			refit = ship(SHIPS[p[0]])
	s.sides[0].refit = refit
	w.setup(s)
	for i in 40:
		s.step()
		if p[0] != "sea":
			c = w.carrier_xf() * eye[0]
			cam.look_at_from_position(c, w.carrier_xf() * eye[1])
		else:
			cam.look_at_from_position(eye[0], eye[1])
		w.sync(1.0, 0.1)
	await get_tree().process_frame
	w.sync(1.0, 0.01)
