extends Node3D
## Saves pictures of the bridge: godot --path . res://bridge/dev/shots.tscn -- [names, or all] [folder]
## The world outside is only a stand-in: sky, sea, the deck, two islands.

const Mock := preload("res://bridge/dev/mock_sim.gd")
const SHOTS := {
	"door": [Vector3(-6.7, 1.7, 3.1), Vector3(3.0, 1.35, -0.6), 72, {}],
	"mid": [Vector3(-2.6, 1.7, 1.9), Vector3(6.5, 1.35, 0), 72, {}],
	"helm": ["helm", null, 68, {}],
	"map": ["map", null, 55, {}],
	"hangar": ["hangar", null, 55, {}],
	"engine": ["engine", null, 55, {}],
	"weapons": ["weapons", null, 60, {}],
	"vehicles": ["vehicles", null, 60, {}],
	"left": [Vector3(1.0, 1.7, 2.2), Vector3(-1.4, 1.3, -6), 72, {}],
	"right": [Vector3(1.0, 1.7, -2.4), Vector3(-1.2, 1.3, 6), 72, {}],
	"back": [Vector3(3.6, 1.7, 0.2), Vector3(-8, 1.4, 0.4), 72, {}],
	"table": [Vector3(-2.4, 1.7, 0.8), Vector3(0.2, 0.9, 0), 65, {"hot": "map"}],
	"night": [Vector3(-3.6, 1.7, 2.2), Vector3(5.0, 1.2, -0.8), 72, {"night": 1.0}],
	"nighthelm": [Vector3(3.6, 1.7, 1.2), Vector3(7.5, 1.25, -0.6), 72, {"night": 1.0}],
	"alarm": [Vector3(-3.6, 1.7, 2.2), Vector3(5.0, 1.2, -0.8), 72, {"night": 0.75, "alarm": true, "rudder": 0.7, "gas": 1.0}],
	"rain": [Vector3(3.2, 1.7, 1.4), Vector3(8, 1.5, -0.6), 65, {"rain": 1.0, "night": 0.35, "sky": "rain"}],
}
var bridge: Bridge
var sim
var cam := Camera3D.new()
var env := Environment.new()
var sun := DirectionalLight3D.new()
var sky := ProceduralSkyMaterial.new()
var sea := StandardMaterial3D.new()


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var names: Array = SHOTS.keys() if args.is_empty() or args[0] == "all" else Array(args[0].split(","))
	var dir: String = args[1] if args.size() > 1 else "/tmp/w/bridge"
	DirAccess.make_dir_recursive_absolute(dir)
	_outside()
	sim = Mock.new()
	var t0 := Time.get_ticks_msec()
	bridge = Bridge.new()
	print("made in ", Time.get_ticks_msec() - t0, " ms")
	add_child(bridge)
	bridge.position = Bridge.FLOOR
	bridge.setup(sim)
	bridge.event({"type": "say", "text": "Tank under fire at Anvil. We need help here.", "kind": "warn"})
	add_child(cam)
	cam.near = 0.05
	cam.far = 4000
	cam.make_current()
	for n in names: await _shot(n, dir)
	print("draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()


func _shot(n: String, dir: String) -> void:
	var s: Array = SHOTS[n]
	var x: Dictionary = s[3]
	var local: Transform3D = Bridge.station(s[0]).eye if s[0] is String else Bridge.view(s[0], s[1])
	cam.transform = Transform3D(Basis(), Bridge.FLOOR) * local
	cam.fov = s[2]
	var night: float = x.get("night", 0.0)
	sky.sky_top_color = Color(0.20, 0.34, 0.50).lerp(Color(0.012, 0.018, 0.035), night)
	sky.sky_horizon_color = Color(0.66, 0.72, 0.76).lerp(Color(0.05, 0.05, 0.075), night)
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color(0.1, 0.2, 0.26) * (1.0 - night * 0.93)
	sun.light_energy = lerpf(1.35, 0.05, night)
	sea.albedo_color = Color(0.05, 0.15, 0.20).lerp(Color(0.01, 0.02, 0.035), night)
	bridge.highlight(x.get("hot", ""))
	var state := {"rudder": x.get("rudder", -0.35), "gas": x.get("gas", 0.6), "alarm": x.get("alarm", false), "night": night, "rain": x.get("rain", 0.0), "chart": null}
	for i in 16: bridge.sync(0.13, state)
	for id in bridge.screens.views: bridge.screens.refresh(id)
	for i in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])
	print(n, " facing ", bridge.facing(local))


func _outside() -> void:
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.02
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.rotation = Vector3(-0.62, 0.9, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120
	sun.light_color = Color(1, 0.93, 0.82)
	add_child(sun)
	var k := BridgeKit.new()
	k.prism([Vector2(48, 12.5), Vector2(-48, 12.5), Vector2(-48, 10.4), Vector2(48, 10.4)], -13, 13, 0x50575d)
	k.box(21, 9, 7, -1.5, 12.4, 10.4, 0x767f86)
	for i in 9: k.box(4.5, 0.06, 0.7, -36 + i * 9.3, 12.5, -2.3, 0xe07b2a)
	for s in [-1, 1]: k.box(92, 0.06, 0.4, 0, 12.5, s * 8.8, 0xe4e6e2)
	k.box(6, 3, 5, 31, 12.5, 0, 0x767f86)
	for s in [-1, 1]: k.rod(Vector3(34, 14.5, s), Vector3(43, 15.2, s), 0.5, 0x23282c)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	var q := MeshInstance3D.new()
	q.mesh = k.mesh()
	q.material_override = m
	add_child(q)
	for p in [Vector3(420, -4, -130), Vector3(560, -4, 210), Vector3(60, -4, 380), Vector3(-40, -4, -420)]:
		var i := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.bottom_radius = 95
		c.top_radius = 55
		c.height = 26
		c.radial_segments = 11
		i.mesh = c
		i.position = p
		var im := StandardMaterial3D.new()
		im.albedo_color = Color("6d6e49")
		i.material_override = im
		add_child(i)
	var w := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8000, 8000)
	w.mesh = pm
	sea.roughness = 0.28
	w.material_override = sea
	w.position.y = -0.6
	add_child(w)
