extends Node
## Plays the start of a war with real key and mouse events, checks the state, and saves pictures.
## gshot . res://main/dev/play.tscn -- <folder> [parts, for example title,helm,map]. Also runs headless, without pictures.

var g: Game
var folder := "/tmp/w/play"
var parts: Array = []
var bad := 0
var headless := DisplayServer.get_name() == "headless"


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		folder = a[0]
	if a.size() > 1:
		parts = a[1].split(",")
	DirAccess.make_dir_recursive_absolute(folder)
	seed(5)
	UiSettings.file = "user://test_play.cfg" # not the settings of the player
	g = Game.new()
	g.auto_pause = false
	add_child(g)
	await _play()
	print("bad: ", bad)
	get_tree().quit(1 if bad else 0)


func want(ok: bool, what: String) -> void:
	print(("ok   " if ok else "BAD  ") + what)
	if not ok:
		bad += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Runs the war without pictures
func war(seconds: float) -> void:
	for i in int(seconds / 0.05):
		g._run(0.05)
	await frames(2)


func shot(name: String) -> void:
	if headless or parts.size() and not parts.has(name.get_slice("_", 0)):
		return
	await frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, name])


func tap(k: Key) -> void:
	for d in [true, false]:
		await hold(k, d)
	await frames(2)


func hold(k: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = on
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await frames(2)


func move(d: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = d
	e.position = Vector2(720, 405)
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func button(b: MouseButton, on: bool, at := Vector2(720, 405)) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = on
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func settle(mode: String) -> void:
	for i in 200:
		await frames(1)
		if g.mode == mode and g._next == "":
			break
	await frames(4)
	want(g.mode == mode, "mode " + mode)


func _play() -> void:
	await frames(5)
	await war(30)
	await shot("title")
	g.start("easy")
	await settle("bridge")
	await shot("bridge")
	# talk to a person of the crew, who is put in front of the camera here
	var w := g.people.walkers[0]
	var eye := g.people.global_transform.affine_inverse() * g.cam.global_transform
	var at := eye * Vector3(0, 0, -1.5)
	at.y = eye.origin.y - 1.7
	w.line = PackedVector3Array([at, at])
	w.long = PackedFloat32Array([0.0, 0.0])
	w.i = 1
	w.s = 0.0
	await frames(8)
	want(g.ui.talk.near == w.p, "the name of the person in view")
	await tap(KEY_E)
	want(g.ui.talk.with == w.p and g.mode == "bridge", "talks: " + g.ui.talk.words.text)
	await tap(KEY_2)
	want(g.sim.sides[0].crew.fix_first == "radar" and g.mode == "bridge", "key 2 is an order: " + g.ui.talk.words.text)
	await tap(KEY_2)
	await tap(KEY_E)
	want(g.ui.talk.with == null and g.people.partner == null and g.sim.sides[0].crew.fix_first == "", "leaves")
	g.people.setup(g.sim)
	# walk to the helm with the keys, and use it
	g.yaw = 0.0
	await hold(KEY_W, true)
	var end := Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < end:
		await frames(1)
		if g.near == "helm":
			break
	await hold(KEY_W, false)
	want(g.near != "", "the player looks at a console: " + g.near)
	await shot("near")
	await tap(KEY_1)
	await settle("helm")
	var c := g.sim.carrier(0)
	await tap(KEY_W)
	await tap(KEY_W)
	await tap(KEY_W)
	want(c.helm != null and c.helm.gas == 1.0, "engine lever at full")
	await hold(KEY_A, true)
	var a := c.a
	await war(6)
	want(absf(Rules.turn_diff(a, c.a)) > 0.1 and c.sp > 5, "the ship sails and turns %.2f, %.1f" % [Rules.turn_diff(a, c.a), c.sp])
	await hold(KEY_A, false)
	await shot("helm")
	var i := g.sim.island("cinder")
	g.yaw = wrapf(atan2(i.z - c.z, i.x - c.x) - c.a, -PI, PI)
	await frames(3)
	want(g.look_island() == i, "looks at Cinder")
	await shot("helm_cinder")
	await tap(KEY_F)
	want(g.autopilot_name() == "Cinder", "autopilot: " + g.autopilot_name())
	await war(20)
	# the map
	await tap(KEY_2)
	await settle("map")
	want(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE or headless, "pointer on the map")
	await shot("map")
	g._zoom_map(0.35, Vector2(720, 405))
	await frames(40)
	await shot("map_far")
	g.ui.open_island("cinder")
	await frames(3)
	await shot("map_island")
	g.ui.send_tanks(i)
	await war(70)
	want(i.owner == 0, "Cinder is ours at %d s" % g.sim.t)
	g.map_at = Vector2(i.x, i.z)
	g.map_dist = 230
	await frames(50)
	await shot("map_near")
	var why := g.sim.build(0, i, "pump")
	want(why == "", "pump " + why)
	await war(12)
	await tap(KEY_3)
	await settle("hangar")
	await shot("hangar")
	await tap(KEY_6)
	await settle("engine")
	await shot("engine")
	await tap(KEY_7)
	await settle("crew")
	await shot("crew")
	await tap(KEY_4)
	await settle("weapons")
	await shot("weapons")
	button(MOUSE_BUTTON_LEFT, true)
	await war(1.5)
	await shot("weapons_fire")
	button(MOUSE_BUTTON_LEFT, false)
	# drive a tank
	for u in g.sim.units:
		if u.side == 0 and u.type == "tank":
			g.ui.drive.emit(u)
			break
	await settle("vehicles")
	var u := g.pilot.driven()
	want(u != null and u.type == "tank" and u.live, "drives a tank")
	var p := Vector2(u.x, u.z)
	await hold(KEY_W, true)
	await war(2)
	await hold(KEY_W, false)
	want(p.distance_to(Vector2(u.x, u.z)) > 8.0, "the tank moves %.1f" % p.distance_to(Vector2(u.x, u.z)))
	await shot("tank")
	# fly the scout
	for q in g.sim.units:
		if q.side == 0 and q.type == "scout":
			g.ui.drive.emit(q)
	await frames(3)
	u = g.pilot.driven()
	want(u != null and u.type == "scout", "has the scout")
	await shot("scout_deck")
	await hold(KEY_W, true)
	for n in 60:
		if not u.deck and u.air > 25:
			break
		await war(0.5)
	await hold(KEY_W, false)
	want(not u.deck and u.live, "the scout flies by hand")
	var f := g.sim.island("foundry")
	g.yaw = atan2(f.z - u.z, f.x - u.x)
	await war(3)
	await shot("scout_fly")
	for n in 60:
		g.yaw = atan2(f.z - u.z, f.x - u.x)
		g.pitch = -0.14
		await war(0.25)
		if Rules.dist(u.x, u.z, f.x, f.z) < 330:
			break
	button(MOUSE_BUTTON_RIGHT, true)
	button(MOUSE_BUTTON_RIGHT, false)
	await frames(2)
	want(g.pilot.spotting, "camera under the plane (hull %.0f)" % u.hp)
	var foe: Ent = null
	for b in g.sim.buildings:
		if b.island == "foundry" and b.type == "tower":
			foe = b
	for n in 30:
		if g.pilot.track == 0 and foe:
			var d := g.pilot._middle(foe) - g.cam.global_position
			g.yaw = atan2(d.z, d.x)
			g.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		await war(0.2)
		await frames(1)
	want(g.pilot.track != 0, "the camera follows the tower")
	await shot("spot")
	button(MOUSE_BUTTON_RIGHT, true)
	button(MOUSE_BUTTON_RIGHT, false)
	await tap(KEY_B)
	want(u.order.t != "move" or u.back, "B brings the plane home: %s" % u.order.t)
	await tap(KEY_ESCAPE)
	await settle("bridge")
	await tap(KEY_ESCAPE)
	await settle("pause")
	await shot("pause")
	want(FileAccess.file_exists(Game.SAVE_FILE), "saved")
	var t := g.sim.t
	g.ui.main_menu.emit()
	await settle("title")
	g.ui.continue_saved.emit()
	await settle("bridge")
	want(absf(g.sim.t - t) < 1.0, "loaded the same war")
	# the end
	g.sim.over = {"win": true, "t": g.sim.t}
	await frames(4)
	want(g.mode == "over", "the end begins")
	g._over_for = 10
	await settle("end")
	await shot("end")
