extends Node3D
## Saves pictures of the rooms at the height of the eyes, and prints what each picture costs.
## gshot . res://ship/dev/shots.tscn -- <folder> [names, or all] [fire, alarm, open]
## A rough model of the cargo ship stands outside, until the real one is here.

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
	"helm": ["helm"], "weapons_eye": ["weapons"], "vehicles_eye": ["vehicles"],
}
var sim: Sim
var world := World.new()
var bridge := Bridge.new()
var inside := ShipInside.new()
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
	var ship := _stand_in()
	add_child(ship)
	cam.make_current()
	for n: String in names:
		var s: Array = SHOTS[n]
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
		RenderingServer.render_loop_enabled = false # only the last pictures are drawn
		for i in 14:
			world.sync(1.0, 0.05)
			world.set_hidden(sim.carrier(0).id, true)
			var at := world.carrier_xf()
			ship.transform = at
			bridge.transform = at * Transform3D(Basis(), Bridge.FLOOR)
			inside.transform = at
			cam.transform = at * xf
			inside.sync(0.12, {"at": feet, "night": world.night, "alarm": "alarm" in extra, "gas": 0.6})
			world.visible = inside.sees_out
			inside.tint(world.sky.env)
			ship.visible = not ShipPlan.closed(inside.here) or inside.here == "bridge"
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
		print("%-14s draw calls %4d  triangles %7d  | the room: %d meshes, %d triangles | %s%s" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), own.size(), tris, ",".join(inside.seen), "" if inside.sees_out else "  (nothing outside)"])
	get_tree().quit()


## The rough ship of world/dev/ships.gd, without its house, containers and crowd: the camera is in there.
func _stand_in() -> Node3D:
	var maker = load("res://world/dev/ships.gd").new()
	var k: Kit = maker.cargo()
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	for i in range(0, k.pos.size(), 3):
		var c := (k.pos[i] + k.pos[i + 1] + k.pos[i + 2]) / 3.0
		if c.x < -30.9 and c.y > 9.6: continue
		for j in 3:
			pos.append(k.pos[i + j])
			nrm.append(k.nrm[i + j])
			col.append(k.col[i + j])
	k.pos = pos
	k.nrm = nrm
	k.col = col
	var n := Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = k.mesh()
	m.material_override = Models.material()
	n.add_child(m)
	for p: Array in maker.props.slice(0, 4):
		var q := Models.node(p[0], 0, p[1])
		q.position = Vector3(p[2], p[3], p[4])
		q.rotation.y = p[5]
		n.add_child(q)
	maker.free()
	return n
