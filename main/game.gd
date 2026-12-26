class_name Game
extends Node3D
## Joins the war, the 3D world, the bridge, the sound and the UI. Owns the input, the camera and the state.

const INDOOR := ["bridge", "helm", "engine", "crew"] ## the camera is in the room
const LOOK := ["bridge", "helm", "weapons", "vehicles"] ## the mouse turns the view
const GAS: Array[float] = [-0.3, 0.0, 0.33, 0.66, 1.0] ## steps of the engine lever
const SAVE_FILE := "user://war.json"
const GLIDE := 0.32 ## seconds of the way between the bridge and a console
const TURN := 0.0022 ## radians for one point of mouse movement
const MAP_FOV := 42.0
const MAP_NEAR := 90.0
const MAP_FAR := 2150.0

var sim: Sim
var demo := true ## the war behind the title
var mode := "title"
var world := World.new()
var bridge := Bridge.new()
var people := ShipPeople.new() ## the crew, in the coordinates of the ship
var audio := Audio.new()
var ui := Ui.new()
var cam := Camera3D.new()
var veil := ColorRect.new() ## a short dark moment when the camera changes its place
var pilot: Pilot

# the player on the bridge
var feet := Bridge.START
var yaw := 0.0 ## in the room: from the bow. Outside: heading in the world
var pitch := -0.06
var room_yaw := 0.0
var walk_speed := Vector2.ZERO
var bob := 0.0
var near := "" ## the console that the player looks at

# the camera
var zoomed := false
var fov := 62.0
var _from := Transform3D() ## the start of a glide, in the room
var _glide := 1.0
var _next := "" ## the mode after the glide
var map_at := Vector2.ZERO
var map_dist := 1000.0
var map_moved := false
var _at := Vector2.ZERO
var _dist := 700.0

# time
var speed := 1
var _speed_before := 1
var _acc := 0.0
var _save_in := 60.0
var _over_for := 0.0
var _last_sight := Vector3.ZERO
var _was_hurt := -99.0

# settings
var mouse := 1.0
var invert := false
var base_fov := 62.0

var auto_pause := true ## tests turn this off


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	pilot = Pilot.new(self)
	add_child(world)
	add_child(bridge)
	add_child(people)
	add_child(audio)
	add_child(cam)
	cam.far = 9000.0
	cam.make_current()
	world.camera = cam
	var layer := CanvasLayer.new()
	layer.layer = 5 # over the world, under the UI
	add_child(layer)
	veil.color = Color("0a1114")
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.modulate.a = 0.0
	layer.add_child(veil)
	add_child(ui)
	world.thunder.connect(audio.thunder)
	ui.sound.connect(func(s: String) -> void: audio.ui(s))
	ui.station.connect(enter)
	ui.start.connect(start)
	ui.resume_game.connect(resume)
	ui.continue_saved.connect(load_war)
	ui.main_menu.connect(to_title)
	ui.quit_game.connect(func() -> void: get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST); get_tree().quit())
	ui.speed.connect(set_speed)
	ui.drive.connect(func(u: Ent) -> void:
		if pilot.take(u):
			enter("vehicles"))
	ui.look_at.connect(func(x: float, z: float) -> void:
		map_at = Vector2(x, z)
		map_moved = true
		map_dist = minf(map_dist, 420.0)
		enter("map"))
	ui.map_pan.connect(func(d: Vector2) -> void:
		map_moved = true
		map_at += d * _metres_per_point())
	ui.map_zoom.connect(_zoom_map)
	ui.setting.connect(_setting)
	ui.send_settings()
	get_tree().auto_accept_quit = true
	to_title()


func _setting(key: String, value: Variant) -> void:
	match key:
		"mouse":
			mouse = value / 100.0
		"invert":
			invert = value
		"fov":
			base_fov = value * 0.88
		"vol_main":
			audio.volume("master", value / 100.0)
		"vol_fx":
			audio.volume("world", value / 100.0)
			audio.volume("ui", value / 100.0)
		"vol_room":
			audio.volume("room", value / 100.0)
		"quality":
			world.set_quality(value)
		"full_screen":
			if DisplayServer.get_name() != "headless" and auto_pause:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)


# ---------- start, stop, save ----------

func _use(s: Sim) -> void:
	sim = s
	world.setup(s)
	bridge.setup(s)
	people.setup(s)
	audio.setup(s)
	ui.setup(s)
	pilot.reset()
	_acc = 0.0
	_over_for = 0.0
	_was_hurt = s.t
	_glide = 1.0
	_next = ""


func to_title() -> void:
	if not demo:
		save_war()
	demo = true
	_use(Sim.new("easy", 4, true))
	ui.can_continue = FileAccess.file_exists(SAVE_FILE)
	speed = 1
	_set_mode("title")


func start(level: String) -> void:
	demo = false
	_use(Sim.new(level, randi() % 1000000 + 1))
	_begin()


func load_war() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_FILE)) if FileAccess.file_exists(SAVE_FILE) else null
	var s: Sim = Save.unpack(data) if data is Dictionary else null
	if s == null:
		ui.toast("This saved war cannot be read.", "warn")
		ui.can_continue = false
		return
	demo = false
	_use(s)
	_begin()


func _begin() -> void:
	var c := sim.carrier(0)
	feet = Bridge.START
	room_yaw = -0.35
	pitch = -0.08
	map_at = Vector2(c.x, c.z)
	map_dist = 1000.0
	map_moved = false
	_at = map_at
	_dist = map_dist
	set_speed(1)
	yaw = room_yaw
	_set_mode("bridge")
	veil.modulate.a = 1.0


func save_war() -> void:
	if demo or sim == null or sim.over != null:
		return
	var f := FileAccess.open(SAVE_FILE + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(Save.pack(sim)))
	f.close()
	DirAccess.rename_absolute(SAVE_FILE + ".tmp", SAVE_FILE)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			save_war()
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			if auto_pause and sim and not demo and mode not in ["pause", "end", "over"]:
				pause()


# ---------- modes ----------

func set_speed(v: int) -> void:
	if v > 0:
		_speed_before = v
	speed = v


var _paused_mode := "bridge"


func pause() -> void:
	if mode in ["pause", "title", "end", "over"]:
		return
	if _next != "":
		_arrive()
	_paused_mode = mode
	save_war()
	_set_mode("pause")


func resume() -> void:
	if mode == "pause":
		_set_mode(_paused_mode)


## Go to a station, or back to the bridge. The camera glides through the room, so the player knows the place.
func enter(id: String) -> void:
	if sim == null or demo or sim.over != null or mode in ["title", "end", "over"]:
		return
	if mode == "pause":
		resume()
	if id == mode and _next == "" or id == _next:
		return
	audio.ui("click")
	pilot.leave(mode)
	if mode in INDOOR and _next == "":
		_from = _room_cam()
		_glide = 0.0
		_next = id
		if id == "bridge":
			_stand_at(mode)
		return
	_next = id
	_arrive()


func _arrive() -> void:
	var id := _next
	_next = ""
	_glide = 1.0
	var old := mode
	if id not in INDOOR or old not in INDOOR:
		veil.modulate.a = 1.0
	if id == "bridge" and old not in INDOOR:
		_stand_at(old)
	if id == "helm":
		yaw = 0.0
		pitch = -0.1
	if id == "map" and old != "map":
		if not map_moved: # until the player moves the map, it shows the ship and the sea ahead of it
			var c := sim.carrier(0)
			map_at = Vector2(c.x, c.z).lerp(Vector2(Rules.MAP_W, Rules.MAP_H) / 2.0, 0.22)
		_at = map_at
		_dist = map_dist * 1.12
	if not pilot.start(id, old):
		id = "bridge"
		_stand_at("vehicles")
	_set_mode(id)


## The player stands in front of the console that was in use.
func _stand_at(id: String) -> void:
	var s := Bridge.station(id)
	if s.is_empty():
		return
	feet = bridge.walk(s.at, Vector2.ZERO)
	var d: Vector3 = s.look - Vector3(feet.x, Bridge.EYE, feet.y)
	yaw = atan2(d.z, d.x)
	pitch = -0.12


func _set_mode(m: String) -> void:
	mode = m
	zoomed = false
	walk_speed = Vector2.ZERO
	ui.visible = m != "over"
	if m != "over":
		ui.mode = m
	var pointer := ui.pointer_free() and m != "over"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if pointer else Input.MOUSE_MODE_CAPTURED


# ---------- input ----------

## x: left and right, y: forward and back
func keys() -> Vector2:
	return Vector2(float(Keys.down("right")) - float(Keys.down("left")), float(Keys.down("forward")) - float(Keys.down("back")))


func firing() -> bool:
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _next == "" and _hold_fire <= 0.0


var _hold_fire := 0.0 ## a click on a button of the UI does not fire the gun


func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and mode in LOOK and _next == "":
		var k := TURN * mouse * cam.fov / 62.0
		if not pilot.look(ev.relative * k * Vector2(1, -1.0 if invert else 1.0)):
			yaw = wrapf(yaw + ev.relative.x * k, -PI, PI)
			pitch = clampf(pitch - ev.relative.y * k * (-1.0 if invert else 1.0), -1.3, 1.1)
	elif ev is InputEventMouseButton and mode in LOOK:
		if ev.button_index == MOUSE_BUTTON_RIGHT or ev.button_index == MOUSE_BUTTON_LEFT and ev.ctrl_pressed:
			if not (ev.pressed and pilot.second_button()):
				zoomed = ev.pressed
		elif ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			if mode == "bridge" and ui.talk.use():
				_hold_fire = 0.3
			elif mode == "bridge" and near != "":
				enter(near)
				_hold_fire = 0.3
			else:
				pilot.click()
		elif ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			pilot.wheel(1.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if _key(ev.physical_keycode):
			get_viewport().set_input_as_handled()


## True: the key is used up, so the buttons of the UI do not get it.
func _key(k: Key) -> bool:
	if k == KEY_ESCAPE:
		if mode == "over":
			return true
		if ui.back():
			return true
		if mode == "pause":
			resume()
		elif mode == "bridge":
			pause()
		elif mode not in ["title", "end"]:
			enter("bridge")
		return true
	if mode in ["title", "pause", "end", "over"]:
		return false
	if ui.talk.key(k):
		return true
	var act := Keys.action(k)
	if act.begins_with("to_"):
		enter(act.trim_prefix("to_"))
		return true
	match act:
		"":
			return false
		"pause":
			set_speed(0 if speed else _speed_before)
			return true
		"help":
			ui.show_keys(not ui.keys_on)
			return true
		"use":
			if mode != "bridge":
				enter("bridge")
			elif ui.talk.use():
				pass
			elif near != "":
				enter(near)
			else:
				audio.ui("no")
			return true
		"decoys":
			pilot.defend()
			return true
		"forward", "back":
			if mode == "helm":
				_lever(1 if act == "forward" else -1)
				return true
		"autopilot":
			if mode == "helm":
				_autopilot()
				return true
		"next":
			if mode == "vehicles":
				pilot.next()
			else:
				enter("vehicles")
			return true
	return pilot.key(act)


# ---------- the helm ----------

func _helm() -> Dictionary:
	var c := sim.carrier(0)
	if c.helm == null:
		c.helm = {"gas": 0.0, "rudder": 0.0}
		var want := c.sp / Rules.UNITS.carrier.speed
		for g in GAS:
			if absf(g - want) < absf(c.helm.gas - want):
				c.helm.gas = g
	return c.helm


func _lever(by: int) -> void:
	var h := _helm()
	var i := 0
	for j in GAS.size():
		if absf(GAS[j] - h.gas) < absf(GAS[i] - h.gas):
			i = j
	i = clampi(i + by, 0, GAS.size() - 1)
	h.gas = GAS[i]
	audio.ui("notch")


func _autopilot() -> void:
	var i := look_island()
	if i == null:
		ui.toast("Look at an island first.", "info")
		return
	var c := sim.carrier(0)
	# stop next to the island, on the side of the ship
	var d := Vector2(c.x - i.x, c.z - i.z).normalized() * (i.r + 95.0)
	ui.result(sim.sail_to(i.x + d.x, i.z + d.y), "ready")


func autopilot_name() -> String:
	var c := sim.carrier(0)
	if c.helm != null or c.order.get("t", "idle") not in ["move", "go"]:
		return ""
	var best := "the place on the map"
	for i in sim.islands:
		if Rules.dist(i.x, i.z, c.order.x, c.order.z) < i.r + 150.0:
			best = i.name
	return best


## The island in the middle of the view
func look_island() -> Island:
	if mode not in LOOK:
		return null
	var f := -cam.global_basis.z
	var head := atan2(f.z, f.x)
	var best: Island = null
	var least := 0.16
	for i in sim.islands:
		var d := Vector2(i.x - cam.global_position.x, i.z - cam.global_position.z)
		var off := maxf(0.0, absf(Rules.turn_diff(head, d.angle())) - atan2(i.r, d.length()) * 0.8) + d.length() * 0.00002
		if off < least:
			least = off
			best = i
	return best


# ---------- each picture ----------

func _process(real: float) -> void:
	if sim == null:
		return
	var dt := minf(real, 0.1)
	_hold_fire -= dt
	var stop := mode == "pause" or mode == "end" and not demo
	var game_dt := 0.0 if stop else dt * (1 if demo or mode == "over" else speed)
	if mode == "helm" and _next == "":
		var side := keys().x
		var c := sim.carrier(0)
		if side != 0.0 or c.helm != null:
			_helm().rudder = side
	elif sim.carrier(0).helm != null:
		sim.carrier(0).helm.rudder = 0.0
	pilot.control(dt)
	_run(game_dt)
	if mode == "bridge" and _next == "":
		_walk(dt)
	world.sync(sim.alpha(), game_dt)
	if _next != "":
		_glide += dt / GLIDE
		if _glide >= 1.0:
			_arrive()
	_camera(dt)
	people.global_transform = world.carrier_xf()
	people.sync(game_dt, people.global_transform.affine_inverse() * cam.global_transform)
	_feed(dt, stop)
	if not demo and mode != "over" and mode != "end":
		_save_in -= dt
		if _save_in < 0.0:
			_save_in = 60.0
			save_war()
		if sim.over != null:
			_finish()
	if mode == "over":
		_over_for += dt
		if _over_for > 6.0:
			_set_mode("end")
	elif demo and (sim.over != null or sim.t > 1500.0):
		_use(Sim.new("easy", 4, true))


func _run(dt: float) -> void:
	if dt <= 0.0:
		_events()
		return
	sim.frame(dt)
	_acc += dt
	while _acc >= Rules.DT:
		_acc -= Rules.DT
		sim.step()
		_events()


func _events() -> void:
	if sim.events.is_empty():
		return
	var list := sim.events.duplicate()
	sim.events.clear()
	for e in list:
		world.event(e)
		if demo:
			continue
		audio.event(e)
		bridge.event(e)
		ui.event(e)
		pilot.event(e)
	var c := sim.carrier(0)
	if speed > 1 and not demo and c.hurt > _was_hurt + 20.0: # danger: back to normal time
		set_speed(1)
		ui.toast("Normal speed again: the carrier is in danger.", "warn")
	_was_hurt = maxf(_was_hurt, c.hurt)


func _finish() -> void:
	var loser := sim.carrier(1 if sim.over.win else 0)
	_last_sight = Vector3(loser.x, 0.0, loser.z)
	if FileAccess.file_exists(SAVE_FILE):
		DirAccess.remove_absolute(SAVE_FILE)
	pilot.leave(mode)
	_next = ""
	veil.modulate.a = 1.0
	_set_mode("over")


func _walk(dt: float) -> void:
	var k := keys()
	var top := 4.6 if Keys.down("run") else 3.0
	var want := Vector2(cos(yaw), sin(yaw)) * k.y + Vector2(-sin(yaw), cos(yaw)) * k.x
	walk_speed = walk_speed.lerp(want.limit_length(1.0) * top, 1.0 - exp(-dt * 12.0))
	var before := feet
	feet = bridge.walk(feet, walk_speed * dt)
	bob += before.distance_to(feet)
	near = bridge.facing(_room_cam())


func _room_cam() -> Transform3D:
	if mode == "bridge":
		var lift := sin(bob * 4.4) * 0.018 * clampf(walk_speed.length() / 3.0, 0.0, 1.0)
		return Transform3D(_look(yaw, pitch), Vector3(feet.x, Bridge.EYE + lift, feet.y))
	if mode == "helm":
		return Transform3D(_look(yaw, pitch), Bridge.station("helm").eye.origin)
	return Bridge.station(mode).eye


## A camera that looks along a heading of our rules (0 = +x)
static func _look(head: float, up: float) -> Basis:
	return Basis(Vector3.UP, -head - PI / 2.0) * Basis(Vector3.RIGHT, up)


func _camera(dt: float) -> void:
	var ship := world.carrier_xf()
	var room := ship * Transform3D(Basis(), Bridge.FLOOR)
	bridge.global_transform = room
	var want_fov := base_fov
	var smooth := 12.0
	cam.near = 0.5
	if _next != "": # on the way to a console
		var k := smoothstep(0.0, 1.0, _glide)
		var goal: Transform3D = Bridge.station(_next).eye if _next != "bridge" else Transform3D(_look(yaw, pitch), Vector3(feet.x, Bridge.EYE, feet.y))
		var from := _from
		cam.global_transform = room * from.interpolate_with(goal, k)
		cam.near = 0.05
		want_fov = Bridge.FOV if _next in ["map", "hangar", "engine", "crew"] else base_fov
	elif mode in INDOOR:
		cam.global_transform = room * _room_cam()
		cam.near = 0.05
		if mode in ["engine", "crew"]:
			want_fov = Bridge.FOV
		elif zoomed:
			want_fov = 24.0
	elif mode == "map" or mode == "pause" and _paused_mode == "map":
		want_fov = MAP_FOV
		smooth = 60.0
		_map_camera(dt)
	elif mode == "hangar" or mode == "pause" and _paused_mode == "hangar":
		var eye := ship * Vector3(-78, 44, -58)
		cam.global_transform = Transform3D(Basis(), eye).looking_at(ship * Vector3(-4, 8, 0))
		want_fov = 46.0
	elif mode == "title" or mode == "end":
		_show_camera(ship)
		want_fov = 44.0
	elif mode == "over":
		var a := _over_for * 0.16 + 0.7
		cam.global_position = _last_sight + Vector3(cos(a) * 170, 44, sin(a) * 170)
		cam.look_at(_last_sight + Vector3(0, 8, 0))
		want_fov = 48.0
	elif mode == "pause" and _paused_mode in INDOOR:
		pass # the picture stands still
	else:
		var f := pilot.camera(dt)
		if f > 0.0:
			want_fov = f
	if world.shake > 0.01 and mode not in ["map", "title", "pause"]:
		var s := world.shake * (0.006 if mode in INDOOR else 0.014)
		cam.rotate_object_local(Vector3.RIGHT, randf_range(-s, s))
		cam.rotate_object_local(Vector3.UP, randf_range(-s, s))
	cam.fov = want_fov if veil.modulate.a > 0.9 else lerpf(cam.fov, want_fov, 1.0 - exp(-dt * smooth))
	veil.modulate.a = move_toward(veil.modulate.a, 0.0, dt * 4.5)


func _show_camera(ship: Transform3D) -> void:
	var a := 2.35 + sin(world.time * 0.035) * 0.5 - ship.basis.get_euler().y
	cam.global_position = ship.origin + Vector3(cos(a) * 118, 27, sin(a) * 118)
	cam.look_at(ship.origin + Vector3(0, 15, 0))
	cam.rotate_object_local(Vector3.UP, 0.2) # the ship is right of the menu


# ---------- the map camera ----------

func _metres_per_point() -> float:
	return 2.0 * _dist * tan(deg_to_rad(MAP_FOV / 2.0)) / maxf(1.0, get_viewport().get_visible_rect().size.y)


func _zoom_map(factor: float, at: Vector2) -> void:
	map_moved = true
	var p = ground(at)
	var to := clampf(map_dist / maxf(0.1, factor), MAP_NEAR, MAP_FAR)
	if p != null and factor > 1.0:
		map_at = p + (map_at - p) * (to / map_dist)
	map_dist = to


func _map_camera(dt: float) -> void:
	if mode == "map":
		var k := keys()
		map_moved = map_moved or k != Vector2.ZERO
		map_at += Vector2(k.x, -k.y) * _dist * 0.85 * dt
	map_at = map_at.clamp(Vector2.ZERO, Vector2(Rules.MAP_W, Rules.MAP_H))
	var s := 1.0 - exp(-dt * 13.0)
	_at = _at.lerp(map_at, s)
	_dist = lerpf(_dist, map_dist, s)
	var far := clampf(log(_dist / MAP_NEAR) / log(MAP_FAR / MAP_NEAR), 0.0, 1.0)
	var down := deg_to_rad(lerpf(42.0, 80.0, far))
	var y := maxf(0.0, world.ground_y(_at.x, _at.y))
	cam.global_position = Vector3(_at.x, y + sin(down) * _dist, _at.y + cos(down) * _dist)
	cam.global_basis = _look(-PI / 2.0, -down)


func project(x: float, y: float, z: float) -> Variant:
	var p := Vector3(x, y, z)
	return null if cam.is_position_behind(p) else cam.unproject_position(p)


## The place of the sea or the land under a point of the screen
func ground(at: Vector2) -> Variant:
	return ground_ray(cam.project_ray_origin(at), cam.project_ray_normal(at), 6000.0)


func ground_ray(o: Vector3, d: Vector3, far: float) -> Variant:
	if d.y > -0.0005:
		return null
	var step := far
	var t := 0.0
	# land is at most 60 m high. Go there at once, then in small steps
	if o.y > 60.0:
		t = (o.y - 60.0) / -d.y
	step = clampf(6.0 / maxf(0.12, -d.y), 6.0, 24.0)
	while t < far:
		var p := o + d * t
		if p.y <= maxf(0.0, world.ground_y(p.x, p.z)):
			var a := t - step
			for i in 6:
				var m := (a + t) / 2.0
				p = o + d * m
				if p.y <= maxf(0.0, world.ground_y(p.x, p.z)):
					t = m
				else:
					a = m
			p = o + d * t
			return Vector2(p.x, p.z)
		t += step
	return null


# ---------- what the others need to know ----------

func _feed(dt: float, stop: bool) -> void:
	var c := sim.carrier(0)
	var indoor := mode in INDOOR or _next != ""
	bridge.visible = indoor or mode == "pause" and _paused_mode in INDOOR
	bridge.highlight(near if mode == "bridge" and _next == "" else "")
	if mode != "bridge":
		near = ""
	var alarm := not demo and sim.t - c.hurt < 7.0
	for m in sim.missiles:
		alarm = alarm or m.side == 1 and not demo and sim.visible(m) and m.dist_to(c) < 700.0
	var gas: float = c.helm.gas if c.helm != null else c.sp / Rules.UNITS.carrier.speed
	if not demo:
		bridge.sync(dt, {"rudder": c.rud, "gas": gas, "alarm": alarm, "chart": null, "night": world.night, "inside": bridge.visible})
	audio.sync(dt, cam.global_transform, {"inside": indoor, "alarm": alarm and mode != "title", "walk": walk_speed.length() if mode == "bridge" and _next == "" else 0.0, "paused": stop or demo or speed == 0})
	ui.sync(dt, {
		"camera": cam, "people": people, "driven": pilot.driven(), "aim_target": pilot.aimed, "look_island": look_island() if not demo else null,
		"gas": gas, "rudder": c.rud, "zoom": zoomed, "speed": speed, "console": mode == "helm" and not zoomed and absf(yaw) < 0.45 and pitch < 0.12, "station_near": near if _next == "" else "", "autopilot": autopilot_name() if not demo else "",
		"ground": ground, "project": project, "height": world.ground_y, "top": {"spot": pilot.spot_view()},
	})
