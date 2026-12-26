extends Node3D
## Saves pictures of the rooms at the height of the eyes, and prints what each picture costs.
## gshot . res://ship/dev/shots.tscn -- <folder> [names, or all] [fire, alarm, open, care0, care1, care2]
## A name can carry the look of its place, see ShipFit: "sick_bay:ok bunks", "engine_room:build big_engine 2", "workshop:wreck workshop".
## "work:bow_gun": people build at this place, "fetch" and "carry": they bring the steel.

const SHOTS := { ## name: [feet, place to look at (height over the floor), angle]
	"engine_room": [Vector3(-43.2, -2, 1.2), Vector3(-34, 0.6, -2.2), 72],
	"engine_room2": [Vector3(-31.2, -2, 3.6), Vector3(-39, 0.8, -3.0), 72],
	"engine_top": [Vector3(-43.0, 2.4, 2.6), Vector3(-34, 0.0, -2.5), 72],
	"engine_board": [Vector3(-33.6, -2, -0.6), Vector3(-29, 1.4, -0.6), 65],
	"stairs": [Vector3(-45.1, 9.5, -0.5), Vector3(-49.0, 1.6, 2.6), 72],
	"stairs_low": [Vector3(-45.1, -2, 1.0), Vector3(-49.0, 1.6, 2.4), 72],
	"stairs_door": [Vector3(-49.9, 14, -2.0), Vector3(-44.5, 0.6, 1.6), 72],
	"stairs_top": [Vector3(-45.2, 21.4, -2.6), Vector3(-46.5, 1.2, 2.6), 72],
	"front_stairs": [Vector3(21.0, 9.5, 2.9), Vector3(23.4, 1.4, -2.0), 74],
	"front_guns": [Vector3(21.2, 5.5, -2.9), Vector3(24.5, 1.5, -1.6), 74],
	"radar": [Vector3(-43.4, 18.4, -1.6), Vector3(-35, 1.0, -7.4), 72],
	"radar2": [Vector3(-32.0, 18.4, -2.0), Vector3(-39, 1.0, -6.0), 72],
	"captain": [Vector3(-43.2, 18.4, 2.2), Vector3(-34, 0.9, 6.2), 72],
	"captain2": [Vector3(-32.0, 18.4, 1.2), Vector3(-40, 0.9, 7.4), 72],
	"cabins": [Vector3(-43.2, 15.5, 1.6), Vector3(-36, 0.9, -6.0), 72],
	"cabins2": [Vector3(-32.0, 15.5, 1.0), Vector3(-39, 0.9, 7.5), 72],
	"mess": [Vector3(-43.2, 12.5, 1.6), Vector3(-36, 0.9, -5.0), 72],
	"mess2": [Vector3(-32.2, 12.5, -2.2), Vector3(-39, 0.8, 5.5), 72],
	"sick_bay": [Vector3(-37.2, 9.5, -1.6), Vector3(-41, 0.6, -8.0), 72],
	"sick_bay2": [Vector3(-43.2, 9.5, -2.0), Vector3(-34, 0.6, -7.0), 72],
	"workshop": [Vector3(-38.6, 9.5, 1.7), Vector3(-34.5, 0.9, 8.4), 72],
	"workshop2": [Vector3(-32.4, 9.5, 2.0), Vector3(-41, 0.9, 7.5), 72],
	"passage": [Vector3(-43.3, 9.5, 0.2), Vector3(-34, 1.4, 0.0), 72],
	"barracks": [Vector3(13.5, 2.4, 0.4), Vector3(17.6, 0.8, -6.5), 74],
	"barracks2": [Vector3(19.8, 2.4, -1.0), Vector3(15.0, 0.8, 6.0), 74],
	"gun_room": [Vector3(25.6, 5.5, -1.2), Vector3(33, 1.1, 1.0), 72],
	"gun_room2": [Vector3(36.0, 5.5, 3.6), Vector3(28, 1.1, -2.0), 72],
	"hangar": [Vector3(-7.0, 2.4, 3.2), Vector3(6, 1.6, -3.0), 72],
	"hangar2": [Vector3(11.2, 2.4, 1.6), Vector3(-6, 1.4, 1.0), 72],
	"dock": [Vector3(-26.4, 2.4, 2.8), Vector3(-15, 0.6, -4.0), 72],
	"dock2": [Vector3(-9.0, 2.4, 2.0), Vector3(-22, 1.0, -2.0), 72],
	"main_deck": [Vector3(-28.5, 9.5, 2.0), Vector3(0, 1.0, -3.0), 72],
	"main_front": [Vector3(12.0, 9.5, -3.0), Vector3(20.5, 1.4, 2.5), 72],
	"bow": [Vector3(26.5, 12.1, 7.5), Vector3(36, 1.6, -2.0), 72],
	"bow_stairs": [Vector3(30.0, 12.1, -1.0), Vector3(32, 2.0, -8.0), 72],
	"flight_deck": [Vector3(-27.5, 15.5, 9.8), Vector3(10, 1.5, -2.0), 72],
	"flight_door": [Vector3(-24.0, 15.5, 3.0), Vector3(-31, 1.6, 6.0), 72],
	"flight_front": [Vector3(24.0, 15.5, -6.0), Vector3(32, 0.6, -9.3), 72],
	"bridge": [Vector3(-41.7, 21.4, 2.6), Vector3(-31, 1.35, -0.6), 72],
	"bridge_back": [Vector3(-32.4, 21.4, 0.2), Vector3(-44.5, 1.4, 1.4), 72],
	"bridge_front": [Vector3(-31.8, 21.4, 2.0), Vector3(-10, -3.0, 0), 72],
	"dock_sign": [Vector3(-11.0, 2.4, 2.6), Vector3(-8.5, 2.2, 5.6), 72], "roof_sign": [Vector3(-40.4, 21.4, -2.6), Vector3(-44.4, 1.7, -3.4), 72],
	"passage_port": [Vector3(-40.4, 9.5, 0.7), Vector3(-38.6, 1.3, -1.2), 74],
	"passage_star": [Vector3(-40.4, 9.5, -0.7), Vector3(-38.6, 1.3, 1.2), 74],
	"captain_ship": [Vector3(-34.0, 18.4, 3.6), Vector3(-31, 1.2, 4.1), 72],
	"helm": ["helm"], "weapons_eye": ["weapons"], "vehicles_eye": ["vehicles"],
}
var sim: Sim
var world := World.new()
var bridge := Bridge.new()
var inside := ShipInside.new()
var people := ShipPeople.new()
var cam := Camera3D.new()


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	var names: Array = SHOTS.keys() if a.size() < 2 or a[1] == "all" else Array(a[1].split(","))
	var extra := ",".join(a.slice(2))
	DirAccess.make_dir_recursive_absolute(out)
	cam.far = 9000
	cam.near = 0.05
	add_child(cam)
	add_child(world)
	world.camera = cam
	world.set_quality(1)
	sim = Sim.new("easy", 4)
	for i in 30: sim.step()
	if "fire" in extra:
		for place in ["engine_room", "gun_room", "radar", "hangar", "mess"]: sim.sides[0].crew.fires[place] = {"key": "engine", "heat": 0.8, "since": 0.0}
		for key in sim.carrier(0).sys: sim.carrier(0).sys[key].out = true
	if "open" in extra and "doors" in sim.carrier(0): # the side doors
		for i in 4: sim.carrier(0).doors[i] = 1e9
	world.setup(sim)
	add_child(bridge)
	bridge.setup(sim)
	inside.bridge = bridge
	add_child(inside)
	inside.setup(sim)
	world.sky.sun.light_cull_mask = 0xFFFFF & ~inside.dark_layers()
	people.inside = inside
	add_child(people)
	people.setup(sim)
	for i in 200: # the crew goes to work
		sim.step()
		people.sync(Sim.DT, Transform3D())
	if "fire" in extra: for f: Dictionary in sim.sides[0].crew.fires.values(): f.heat = 0.8
	cam.make_current()
	for care in 3:
		if "care%d" % care in extra:
			var full := 0
			for id: String in sim.sides[0].refit.slots:
				var one: Dictionary = sim.sides[0].refit.slots[id]
				full += 1
				if full > [3, 6, 12][care]: one.merge({"state": "empty", "item": ""}, true)
				else: one.merge({"state": "ok", "hp": 100.0, "item": one.item if one.item != "" else fitting(id)}, true)
	for name: String in names:
		var n := name.get_slice(":", 0)
		var s: Array = work(name) if n in ["work", "fetch", "carry"] else SHOTS[n]
		var feet: Vector3
		var xf: Transform3D
		if s[0] is String:
			xf = Transform3D(Basis(), Bridge.FLOOR) * Bridge.station(s[0]).eye
			feet = xf.origin - Vector3(0, 1.7, 0)
		else:
			feet = s[0]
			var eye := feet + Vector3(0, Bridge.EYE, 0)
			xf = Bridge.view(eye, Vector3(s[1].x, feet.y + s[1].y, s[1].z))
		cam.fov = s[2] if s.size() > 2 else 62.0
		if ":" in name and n != "work": look({"sick_bay": "port_room", "workshop": "star_room", "passage_port": "port_room", "passage_star": "star_room"}.get(n.trim_suffix("2"), "engine"), name.get_slice(":", 1))
		n = name.replace(":", "_").replace(" ", "_")
		ShipFit.update(sim)
		for i in 200: # the new models
			inside.sync(0.12, {"at": feet})
			await get_tree().process_frame
			if inside._new.is_empty() and inside.rooms.values().all(func(q: ShipInside.Room) -> bool: return q.task < 0 and q.key == ShipFit.key(q.id)): break
		RenderingServer.render_loop_enabled = false # only the last pictures are drawn
		for i in 14:
			world.sync(1.0, 0.05)
			var at := world.carrier_xf()
			people.transform = at
			bridge.transform = at * Transform3D(Basis(), Bridge.FLOOR)
			inside.transform = at
			cam.transform = at * xf
			inside.sync(0.12, {"at": feet, "night": world.night, "alarm": "alarm" in extra, "gas": 0.6})
			world.visible = inside.sees_out
			inside.tint(world.sky.env)
			var off := ShipInside.hidden_parts(inside.here, inside.seen)
			for part: String in ShipInside.PARTS: world.show_part(part, false if part in off else null)
			people.rooms = inside.seen
			people.sync(0.03, xf)
			bridge.visible = "bridge" in inside.seen
			bridge.sync(0.12, {"rudder": -0.2, "gas": 0.6, "alarm": "alarm" in extra, "night": world.night, "inside": bridge.visible, "also": inside.screens()})
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for id in bridge.screens.views: bridge.screens.refresh(id)
		for i in 4: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
		var own: Array = inside.rooms[inside.here].n.find_children("*", "MeshInstance3D", true, false) if inside.rooms.has(inside.here) else []
		var tris := 0
		for m: MeshInstance3D in own:
			if m.mesh is ArrayMesh:
				for i in m.mesh.get_surface_count(): tris += (m.mesh.surface_get_array_index_len(i) if m.mesh.surface_get_array_index_len(i) else m.mesh.surface_get_array_len(i)) / 3
		print("%-30s draw calls %4d  triangles %7d  | the room: %d meshes, %d triangles | %s%s" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), own.size(), tris, ",".join(inside.seen), "" if inside.sees_out else "  (nothing outside)"])
	get_tree().quit()


func fitting(slot: String) -> String:
	return RefitRules.ITEMS.keys().filter(func(i: String) -> bool: return RefitRules.SLOTS[slot].kind in RefitRules.ITEMS[i].fits)[-1]


## Four people build at a place. Returns a place for the camera in front of them.
func work(name: String) -> Array:
	var slot := name.get_slice(":", 1) if ":" in name else "port_room"
	var item := fitting(slot)
	look(slot, "build %s 2" % item)
	ShipFit.update(sim)
	var team: Array = sim.sides[0].crew.people.filter(func(p: Person) -> bool: return p.job in ["engineer", "soldier"]).slice(0, 4)
	for p: Person in team:
		p.hp = 100.0
		p.task = "build"
		p.thing = slot
		p.to = ""
		p.target = 1 if name in ["fetch", "carry"] else 0
		p.place = "dock" if p.target else RefitRules.SLOTS[slot].place
		people._put_at(people._walker(p), "dock" if p.target else ShipSites.door_of(slot))
		people._walker(p).goal = ""
	for i in 700: people.sync(0.05, Transform3D())
	if name == "carry":
		for p: Person in team:
			p.target = 0
			p.place = RefitRules.SLOTS[slot].place
		for i in 60: people.sync(0.05, Transform3D())
	var w := people._walker(team[0])
	var best := INF
	var feet := w.at
	for i in 90: # a free place with a view of the faces from the side
		var a := w.a + PI + (i % 18 - 9) * 0.17 if name != "carry" else w.a + (i % 18 - 9) * 0.1
		var p := w.at + Vector3(cos(a), 0, sin(a)) * (2.0 + i / 18 * 0.5)
		var cost := absf(absf(i % 18 - 9) * 0.17 - 1.0) + absf(i / 18 - 2) * 0.2
		if cost < best and ShipWalk.line_free(w.at, p):
			best = cost
			feet = p
	return [feet, Vector3(w.at.x + cos(w.a) * 0.4, 1.0, w.at.z + sin(w.a) * 0.4), 66]


## Puts a place of the ship in this state: a text of ShipFit
func look(slot: String, l: String) -> void:
	var r: ShipRefit = sim.sides[0].refit
	var state := ShipFit.state_of(l)
	r.queue.assign(r.queue.filter(func(job: Dictionary) -> bool: return job.slot != slot))
	r.slots[slot].merge({"state": "ok" if state == "bad" else state, "item": ShipFit.item_of(l), "hp": {"ok": 100.0, "bad": 30.0}.get(state, 0.0)}, true)
	if state in ["build", "junk"]:
		var step := int(l.get_slice(" ", l.get_slice_count(" ") - 1))
		r.queue.push_front({"slot": slot, "do": state if state == "build" else "clear", "item": ShipFit.item_of(l), "done": (step + 0.5) / ShipFit.STEPS if state == "build" else step * 0.9, "time": 1e9, "steel": 0.0, "parts": 0.0})
