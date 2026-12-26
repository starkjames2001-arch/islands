class_name Game
extends Node3D
## Joins the war, the 3D world, the bridge, the sound and the UI. Owns the input, the camera and the state.

const INDOOR := ["bridge", "helm", "engine", "crew", "ship"] ## the camera is in a room of the ship. "bridge" is: the player is on foot, anywhere on the ship
const LOOK := ["bridge", "helm", "weapons", "vehicles"] ## the mouse turns the view
const STEER := ["helm", "weapons"] ## W, S, A and D move the lever and the rudder of the ship
const SHORT := 0.25 ## seconds. A right click that is shorter keeps the zoom on
const GAS: Array[float] = [-0.3, 0.0, 0.33, 0.66, 1.0] ## steps of the engine lever
static var save_file := "user://war.json" ## tests use another one
const GLIDE := 0.32 ## seconds of the way between the player and a console
const GLIDE_FAR := 14.0 ## a console further away: the picture is dark for a moment instead
const TURN := 0.0022 ## radians for one point of mouse movement
const ENGINE_NOISE := {"engine_room": 1.0, "dock": 0.35, "hangar": 0.2, "stairs": 0.2} ## how loud the engine is in a room
const START := Bridge.FLOOR + Vector3(Bridge.START.x, 0, Bridge.START.y)
const MAP_FOV := 42.0
const MAP_NEAR := 90.0
const MAP_FAR := 2150.0

var sim: Sim
var demo := true ## the war behind the title
var mode := "title"
var world := World.new()
var bridge := Bridge.new()
var inside := ShipInside.new() ## the other rooms of the ship
var people := ShipPeople.new() ## the crew, in the coordinates of the ship
var audio := Audio.new()
var ui := Ui.new()
var cam := Camera3D.new()
var veil := ColorRect.new() ## a short dark moment when the camera changes its place
var pilot: Pilot

# the player on foot
var feet := START ## in the coordinates of the ship
var yaw := 0.0 ## on foot: from the bow. Outside: heading in the world
var pitch := -0.06
var room_yaw := 0.0
var walk_speed := Vector2.ZERO
var bob := 0.0
var near := "" ## the station of the console that the player looks at
var _fit := -1 ## the version of ShipFit that the feet know
var near_desk: Array = [] ## that console, if it is not on the bridge: a row of ShipPlan.CONSOLES
var near_lift := -1 ## the door of the lift that the player looks at, a stop of ShipLift
var _ride := {} ## in the lift: {to, left}
var near_slot := "" ## the place for equipment that the player looks at, a key of ShipSlots.AT
var desk: Array = [] ## the console that is in use now, if it is not on the bridge
var _back := {} ## where the player stood when he used a console with the hand: {feet, yaw, pitch}. Empty: he goes back to the bridge
var _room := "" ## the name of the room that was shown last
var _room_for := 0.0 ## seconds that the name still stays on the screen

# the camera
var zoom := 0.0 ## 0 to 1: how far the view is zoomed in
var zoomed: bool:
	get:
		return zoom > 0.04
	set(on):
		zoom = 1.0 if on else 0.0
var _zoom_button := 0 ## the mouse button that holds the zoom
var _zoom_held := 0.0
var _pinch := Vector2.ZERO ## the last gesture: number of the picture, factor
var _zoom_was := false ## the zoom was on before this click
var _to_goal := false ## at the helm: the view turns to the island of the goal
var _from_map := false ## the player came to the vehicle from the map, and goes back there
var fov := 62.0
var _from := Transform3D() ## the start of a glide, in the ship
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
	inside.bridge = bridge
	add_child(inside)
	world.sky.sun.light_cull_mask = 0xFFFFF & ~inside.dark_layers()
	people.inside = inside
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
	ui.ride.connect(ride)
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
	ui.pointer.connect(func(free: bool) -> void:
		if mode == "bridge":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if free else Input.MOUSE_MODE_CAPTURED)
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
	inside.setup(s)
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
	ui.can_continue = FileAccess.file_exists(save_file)
	speed = 1
	_set_mode("title")


func start(level: String) -> void:
	demo = false
	var war := Sim.new(level, randi() % 1000000 + 1)
	Setup.raid(war)
	_use(war)
	_begin()
	ui.opening.show_card()


func load_war() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_file)) if FileAccess.file_exists(save_file) else null
	var s: Sim = Save.unpack(data) if data is Dictionary else null
	if s == null:
		ui.toast("This saved war cannot be read.", "warn")
		ui.can_continue = false
		return
	demo = false
	_use(s)
	_begin()
	var walk = data.get("walk")
	if walk is Array and walk.size() == 4:
		var p := ShipWalk.on_floor(Vector3(walk[0], walk[1], walk[2]))
		if ShipWalk.clear(p):
			feet = p
			yaw = walk[3]


func _begin() -> void:
	var c := sim.carrier(0)
	feet = START
	desk = []
	_back = {}
	_room = "Bridge"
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
	var f := FileAccess.open(save_file + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	var data := Save.pack(sim)
	data.walk = [feet.x, feet.y, feet.z, yaw if mode == "bridge" else 0.0]
	f.store_string(JSON.stringify(data))
	f.close()
	DirAccess.rename_absolute(save_file + ".tmp", save_file)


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


## Go to a station, or back on foot. The camera glides through the room, so the player knows the place.
## by_hand: the player uses the console that he looks at, and later he stands there again. Else he comes back to the bridge.
func enter(id: String, by_hand := false) -> void:
	if sim == null or demo or sim.over != null or mode in ["title", "end", "over"]:
		return
	if mode == "pause":
		resume()
	if id == mode and _next == "" or id == _next:
		return
	audio.ui("click")
	_end_ride()
	pilot.leave(mode)
	if mode in INDOOR and _next == "":
		_from = _ship_cam()
		_glide = 0.0
		if id == "bridge":
			_stand_at(mode)
		else:
			desk = near_desk if by_hand else []
			_back = {"feet": feet, "yaw": yaw, "pitch": pitch} if by_hand else {}
		_next = id
		if _from.origin.distance_to(_eye(id).origin) > GLIDE_FAR or absf(_from.origin.y - _eye(id).origin.y) > 1.5:
			veil.modulate.a = 1.0
			_arrive()
		return
	if id != "bridge":
		desk = []
		_back = {}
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
		_to_goal = true
	if id == "vehicles":
		_from_map = old == "map"
	if id == "map" and old != "map":
		if not map_moved: # until the player moves the map, it shows the ship and the sea ahead of it
			var c := sim.carrier(0)
			map_at = Vector2(c.x, c.z).lerp(Vector2(Rules.MAP_W, Rules.MAP_H) / 2.0, 0.22)
		_at = map_at
		_dist = map_dist * 1.12
	if not pilot.start(id, old):
		id = "map" if old == "map" else "bridge"
		if id == "bridge":
			_stand_at("vehicles")
	_set_mode(id)


## The player stands where he was before he used the console, or on the bridge in front of the station.
func _stand_at(id: String) -> void:
	desk = []
	if _back:
		feet = _back.feet
		yaw = _back.yaw
		pitch = _back.pitch
		_back = {}
		return
	var s := Bridge.station(id)
	if s.is_empty():
		return
	var at := bridge.walk(s.at, Vector2.ZERO)
	feet = Bridge.FLOOR + Vector3(at.x, 0, at.y)
	_room = "Bridge"
	var d: Vector3 = s.look - Vector3(at.x, Bridge.EYE, at.y)
	yaw = atan2(d.z, d.x)
	pitch = -0.12


func _set_mode(m: String) -> void:
	mode = m
	zoomed = false
	_zoom_button = 0
	pilot.tap = 0.0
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
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _zoom_button != MOUSE_BUTTON_LEFT and _next == "" and _hold_fire <= 0.0


var _hold_fire := 0.0 ## a click on a button of the UI does not fire the gun


func _input(ev: InputEvent) -> void:
	if (ui.build.slot != "" or ui.lift.at >= 0 or ui.opening.visible) and ev is not InputEventKey: # the pointer belongs to the panel
		return
	if ev is InputEventMouseMotion and mode in LOOK and _next == "":
		var k := TURN * mouse * cam.fov / 62.0
		if ev.relative.length() > 3.0: # the player looks for himself
			_to_goal = false
		if not pilot.look(ev.relative * k * Vector2(1, -1.0 if invert else 1.0)):
			yaw = wrapf(yaw + ev.relative.x * k, -PI, PI)
			pitch = clampf(pitch - ev.relative.y * k * (-1.0 if invert else 1.0), -1.3, 1.1)
	elif ev is InputEventMouseButton and mode in LOOK:
		if not ev.pressed and ev.button_index == _zoom_button: # after a short click the zoom stays on, until the next one
			_zoom_button = 0
			zoomed = _zoom_held < SHORT and not _zoom_was
		elif ev.pressed and (ev.button_index == MOUSE_BUTTON_RIGHT or ev.button_index == MOUSE_BUTTON_LEFT and ev.ctrl_pressed):
			if not pilot.second_button():
				_zoom_button = ev.button_index
				_zoom_held = 0.0
				_zoom_was = zoomed
				zoomed = true
		elif ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			if mode == "bridge" and ui.talk.use():
				_hold_fire = 0.3
			elif mode == "bridge" and near != "":
				enter(near, true)
				_hold_fire = 0.3
			elif mode == "bridge" and near_lift >= 0:
				ui.lift.open(near_lift)
			elif mode == "bridge" and near_slot != "":
				ui.build.open(near_slot)
			else:
				pilot.click()
		elif ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom_by(1.16 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 0.86)
	elif ev is InputEventMagnifyGesture and mode in LOOK and _next == "":
		var now := Vector2(Engine.get_process_frames(), ev.factor)
		if now == _pinch: # Godot sends each gesture two times
			_pinch = Vector2.ZERO
		else:
			_pinch = now
			_zoom_by(ev.factor)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if _key(ev.physical_keycode):
			get_viewport().set_input_as_handled()


## A pinch, or the wheel. More than 1 = nearer.
func _zoom_by(factor: float) -> void:
	if pilot.spotting:
		pilot.zoom_by(factor)
	else:
		zoom = clampf(zoom + log(maxf(0.1, factor)) * 1.2, 0.0, 1.0)


## The width of the view, when the zoom of this station goes to `least`.
func lens(least: float) -> float:
	return base_fov * pow(least / base_fov, zoom)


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
			enter(_way_out())
		return true
	if mode in ["title", "pause", "end", "over"]:
		return false
	if ui.opening.visible:
		ui.opening.key(k)
		return true
	if ui.talk.key(k) or ui.build.key(k) or ui.lift.key(k):
		return true
	if mode == "ship" and _next == "" and ui.ship.key(k) or mode == "crew" and _next == "" and ui.crew.key(k):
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
				enter(_way_out())
			elif ui.talk.use():
				pass
			elif near != "":
				enter(near, true)
			elif near_lift >= 0:
				ui.lift.open(near_lift)
			elif near_slot != "":
				ui.build.open(near_slot)
			else:
				audio.ui("no")
			return true
		"decoys":
			pilot.defend()
			return true
		"supplies":
			ui.supplies.toggle()
			return true
		"forward", "back":
			if mode in STEER:
				_lever(1 if act == "forward" else -1)
				return true
		"zoom":
			if mode in LOOK:
				if pilot.spotting:
					pilot.zoom_key()
				else:
					zoomed = not zoomed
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


## Where E and Esc go from a station
func _way_out() -> String:
	return "map" if mode == "vehicles" and _from_map else "bridge"


# ---------- the helm, also from the weapons station ----------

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
	if mode == "helm" and ui.goals.isle != "": # the goal says "look at it and press F", so it comes first
		var goal := sim.island(ui.goals.isle)
		var p = project(goal.x, 34.0, goal.z)
		if p != null and Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).grow(-60.0).has_point(p):
			return goal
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
	var stop := mode == "pause" or mode == "end" and not demo or ui.opening.visible
	var game_dt := 0.0 if stop else dt * (1 if demo or mode == "over" else speed)
	_zoom_held += dt
	if mode == "helm" and _to_goal:
		_turn_to_goal(dt)
	if mode in STEER and _next == "":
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
	world.ghost = ui.placer.ghost() if mode == "map" and not demo else {}
	world.sync(sim.alpha(), game_dt)
	if _next != "":
		_glide += dt / GLIDE
		if _glide >= 1.0:
			_arrive()
	_camera(dt)
	people.global_transform = world.carrier_xf()
	people.rooms = inside.seen if mode in INDOOR or _next != "" else null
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


## The first look at the helm goes to the island of the goal.
func _turn_to_goal(dt: float) -> void:
	var goal := sim.island(ui.goals.isle) if ui.goals.isle != "" else null
	if goal == null:
		_to_goal = false
		return
	var c := sim.carrier(0)
	var off := Rules.turn_diff(yaw, atan2(goal.z - c.z, goal.x - c.x) - c.a)
	yaw = wrapf(yaw + off * (1.0 - exp(-dt * 7.0)), -PI, PI)
	_to_goal = absf(off) > 0.01


func _run(dt: float) -> void:
	if dt <= 0.0:
		_events()
		return
	sim.frame(dt)
	_acc += dt
	while _acc >= Rules.DT:
		_acc -= Rules.DT
		sim.step()
		pilot.stepped()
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
	if FileAccess.file_exists(save_file):
		DirAccess.remove_absolute(save_file)
	pilot.leave(mode)
	_next = ""
	veil.modulate.a = 1.0
	_set_mode("over")


func _walk(dt: float) -> void:
	_ride_on(dt)
	var k := keys() if ui.build.slot == "" and ui.lift.at < 0 and not ui.opening.visible and _ride.is_empty() else Vector2.ZERO # a panel is open: he stays there
	var top := 4.6 if Keys.down("run") else 3.0
	var want := Vector2(cos(yaw), sin(yaw)) * k.y + Vector2(-sin(yaw), cos(yaw)) * k.x
	walk_speed = walk_speed.lerp(want.limit_length(1.0) * top, 1.0 - exp(-dt * 12.0))
	var before := feet
	if _fit != ShipFit.version: # something was built where he stands
		_fit = ShipFit.version
		feet = ShipWalk.freed(feet)
	feet = ShipWalk.move(feet, walk_speed * dt, _on_deck())
	bob += before.distance_to(feet)
	var eye := _ship_cam()
	near_desk = []
	near = bridge.facing(Transform3D(eye.basis, eye.origin - Bridge.FLOOR)) if inside.here == "bridge" else ""
	if near == "":
		near_desk = _facing_desk(eye)
		if near_desk:
			near = near_desk[1]
	near_lift = ShipLift.facing(feet, Vector2.from_angle(yaw)) if near == "" and _ride.is_empty() else -1
	near_slot = _facing_slot(eye) if near == "" and near_lift < 0 else ""
	# the name of a room that the player comes into
	var name := ShipFit.name_of(inside.here)
	if name != "" and name != _room:
		_room = name
		_room_for = 2.4
	_room_for -= dt


## In the lift: it gets dark, and the player comes out at another door.
func ride(stop: int) -> void:
	if near_lift < 0 or mode != "bridge" or _next != "" or not _ride.is_empty():
		return
	_ride = {"to": stop, "left": ShipLift.seconds(near_lift, stop)}
	near_lift = -1
	audio.ui("thud2")


func _ride_on(dt: float) -> void:
	if _ride.is_empty():
		return
	_ride.left -= dt
	if _ride.left <= 0.0:
		_end_ride()


func _end_ride() -> void:
	if _ride.is_empty():
		return
	var to: int = _ride.to
	_ride = {}
	feet = ShipWalk.freed(ShipLift.STOPS[to][3])
	yaw = ShipLift.out(to)
	pitch = -0.05
	walk_speed = Vector2.ZERO
	_room = ""
	audio.ui("switch")


## The aircraft on the flight deck, for the feet: [height, Rect2]
func _on_deck() -> Array:
	var out := []
	if feet.y < ShipPlan.FLIGHT - 1.0 or feet.y > ShipPlan.FLIGHT + 1.0:
		return out
	for u in sim.units:
		if u.side == 0 and u.deck and not u.below:
			var half := Vector2(absf(cos(u.la)) * 3.2 + absf(sin(u.la)) * 1.1, absf(sin(u.la)) * 3.2 + absf(cos(u.la)) * 1.1)
			out.append([ShipPlan.FLIGHT, Rect2(Vector2(u.lx, u.lz) - half, half * 2.0)])
	return out


## The console in another room that the player looks at, or an empty list
func _facing_desk(eye: Transform3D) -> Array:
	var f := Vector2(-eye.basis.z.x, -eye.basis.z.z).normalized()
	for c: Array in ShipPlan.CONSOLES:
		if absf(ShipPlan.ROOMS[c[0]].y - feet.y) > 0.6 or not ShipFit.has_console(c):
			continue
		var d := Vector2(c[2] + cos(c[4]) * 0.9 - feet.x, c[3] + sin(c[4]) * 0.9 - feet.z)
		if d.length() < 2.4 and absf(d.angle_to(f)) < 0.7 and absf(d.angle_to(Vector2.from_angle(c[4]))) < 1.2:
			return c
	return []


## The place for equipment that the player stands at and looks at, or "". Consoles and people come first.
func _facing_slot(eye: Transform3D) -> String:
	if sim.sides[0].refit == null:
		return ""
	var f := Vector2(-eye.basis.z.x, -eye.basis.z.z).normalized()
	var best := ""
	var least := 2.0
	for id: String in ShipSlots.AT:
		var s: Array = ShipSlots.AT[id].stand
		var here := Vector2(s[0] - feet.x, s[1] - feet.z)
		if here.length() > least or absf(ShipPlan.ROOMS[ShipSlots.AT[id].room].y - feet.y) > 0.6:
			continue
		if absf((here + Vector2.from_angle(s[2]) * 1.6).angle_to(f)) < 0.8:
			best = id
			least = here.length()
	return best


## Where the player has to go now on his way to a place, in the ship: the next door, or turn of the stairs. to: how far it is.
func way_to(id: String) -> Dictionary:
	var s: Array = ShipSlots.AT[id].stand
	var goal := Vector3(s[0], ShipPlan.ROOMS[ShipSlots.AT[id].room].y, s[1])
	var from := ""
	var least := INF
	for p: String in ShipPlan.POINTS:
		var q: Vector3 = ShipPlan.POINTS[p]
		var d := feet.distance_to(q) + absf(q.y - feet.y) * 4.0 + (0.0 if ShipPlan.room_at(q) == inside.here else 30.0)
		if d < least:
			least = d
			from = p
	var end: String = ShipPlan.PLACES[RefitRules.SLOTS[id].place]["in"]
	var foot := _line(from, end, goal)
	var a := ShipLift.best(from)
	var b := ShipLift.best(end)
	if a[0] == b[0]:
		return foot
	var door := _line(from, ShipLift.STOPS[a[0]][2], ShipLift.STOPS[a[0]][3])
	var far: float = door.far + ShipLift.COST + b[1]
	if far >= foot.far:
		return foot
	return {"at": door.at, "last": false, "far": far, "lift": door.last}


## The way on foot from a point of the plan to another one, and from there to a place.
func _line(from: String, end: String, goal: Vector3) -> Dictionary:
	var l := PackedVector3Array()
	for p in ShipPlan.way(from, end):
		l.append(ShipPlan.POINTS[p])
	if l.size() > 1 and l[-2].distance_to(goal) < l[-1].distance_to(goal): # the sign is outside of the door
		l.remove_at(l.size() - 1)
	l.append(goal)
	# not back to the first point when the second one is as near
	while l.size() > 1 and (feet.distance_to(l[0]) < 1.3 or feet.distance_to(l[1]) < l[0].distance_to(l[1])):
		l.remove_at(0)
	var far := feet.distance_to(l[0])
	for i in range(1, l.size()):
		far += l[i - 1].distance_to(l[i])
	return {"at": l[0], "last": l.size() == 1, "far": far}


## The view of the player while he uses a station, in the ship
func _eye(id: String) -> Transform3D:
	if id == "bridge":
		return Transform3D(_look(yaw, pitch), feet + Vector3(0, Bridge.EYE, 0))
	if desk and desk[1] == id:
		var d := Vector3(cos(desk[4]), 0, sin(desk[4]))
		var at := Vector3(desk[2], ShipPlan.ROOMS[desk[0]].y, desk[3])
		return Bridge.view(at + Vector3(0, 1.66, 0) - d * 0.2, at + Vector3(0, 0.95 if id == "map" else 1.28, 0) + d * 0.9)
	return Transform3D(Basis(), Bridge.FLOOR) * Bridge.station(id).eye


## The camera in a room, in the ship
func _ship_cam() -> Transform3D:
	var t := _eye(mode)
	if mode == "bridge":
		t.origin.y += sin(bob * 4.4) * 0.018 * clampf(walk_speed.length() / 3.0, 0.0, 1.0)
	elif mode == "helm":
		t.basis = _look(yaw, pitch)
	return t


## A camera that looks along a heading of our rules (0 = +x)
static func _look(head: float, up: float) -> Basis:
	return Basis(Vector3.UP, -head - PI / 2.0) * Basis(Vector3.RIGHT, up)


func _camera(dt: float) -> void:
	var ship := world.carrier_xf()
	bridge.global_transform = ship * Transform3D(Basis(), Bridge.FLOOR)
	inside.global_transform = ship
	var want_fov := base_fov
	var smooth := 12.0
	cam.near = 0.5
	if _next != "": # on the way to a console
		var k := smoothstep(0.0, 1.0, _glide)
		cam.global_transform = ship * _from.interpolate_with(_eye(_next), k)
		cam.near = 0.05
		want_fov = Bridge.FOV if _next in ["map", "hangar", "engine", "crew", "ship"] else base_fov
	elif mode in INDOOR:
		cam.global_transform = ship * _ship_cam()
		cam.near = 0.05
		if mode in ["engine", "crew", "ship"]:
			want_fov = Bridge.FOV
		elif zoomed:
			want_fov = lens(24.0)
	elif mode == "map" or mode == "pause" and _paused_mode == "map":
		want_fov = MAP_FOV
		smooth = 60.0
		_map_camera(dt)
	elif mode == "hangar" or mode == "pause" and _paused_mode == "hangar":
		var eye := ship * Vector3(66, 50, -78)
		cam.global_transform = Transform3D(Basis(), eye).looking_at(ship * Vector3(-6, 10, 0))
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
	veil.modulate.a = move_toward(veil.modulate.a, 1.0 if _ride else 0.0, dt * 4.5)


func _show_camera(ship: Transform3D) -> void:
	var a := 0.75 + sin(world.time * 0.035) * 0.4 - ship.basis.get_euler().y
	cam.global_position = ship.origin + Vector3(cos(a) * 120, 25, sin(a) * 120)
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


## Is there steel of the ship between the eye and this place? Only for a player on foot.
func hidden(x: float, y: float, z: float) -> bool:
	if not aboard_on_foot():
		return false
	var to_ship := inside.global_transform.affine_inverse()
	return ShipPlan.blocks(to_ship * cam.global_position, to_ship * Vector3(x, y, z), sim.sides[0].refit)


func aboard_on_foot() -> bool:
	return mode == "bridge" and _next == ""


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

## Hides the parts of the ship model that are in the way, and the whole world while no window and no open door can be seen.
func _open_ship(on: bool) -> void:
	world.indoors = on and ShipPlan.closed(inside.here)
	world.visible = not on or inside.sees_out
	inside.tint(world.sky.env)
	var off := ShipInside.hidden_parts(inside.here, inside.seen) if on else PackedStringArray()
	if world.has_method("show_part"):
		for part: String in ShipInside.PARTS:
			world.call("show_part", part, false if part in off else null)
	elif on or _ship_off: # the old model has no such parts
		_ship_off = on and ShipPlan.closed(inside.here) and inside.here != "bridge"
		world.set_hidden(sim.carrier(0).id, _ship_off)


var _ship_off := false



func _feed(dt: float, stop: bool) -> void:
	var c := sim.carrier(0)
	var aboard := mode in INDOOR or _next != "" ## the camera is on the ship, at the height of the eyes
	var shown := aboard or mode == "pause" and _paused_mode in INDOOR
	bridge.highlight(near if mode == "bridge" and _next == "" and near_desk.is_empty() else "")
	if mode != "bridge":
		near = ""
		near_desk = []
		near_slot = ""
		near_lift = -1
	var alarm := not demo and sim.t - c.hurt < 7.0
	for m in sim.missiles:
		alarm = alarm or m.side == 1 and not demo and sim.visible(m) and m.dist_to(c) < 700.0
	var gas: float = c.helm.gas if c.helm != null else c.sp / Rules.UNITS.carrier.speed
	inside.sync(dt, {"on": shown, "decks": world.has_method("show_part"), "at": world.carrier_xf().affine_inverse() * cam.global_position - Vector3(0, Bridge.EYE, 0), "night": world.night, "alarm": alarm, "gas": gas})
	bridge.visible = shown and "bridge" in inside.seen
	_open_ship(shown)
	var indoor := aboard and ShipPlan.closed(inside.here)
	if not demo:
		bridge.sync(dt, {"rudder": c.rud, "gas": gas, "alarm": alarm, "chart": null, "night": world.night, "inside": bridge.visible, "also": inside.screens() if shown else PackedStringArray()})
	audio.sync(dt, cam.global_transform, {"inside": indoor, "deck": aboard and not indoor, "engine": ENGINE_NOISE.get(inside.here, 0.0) if aboard else 0.0, "alarm": alarm and mode != "title", "walk": walk_speed.length() if mode == "bridge" and _next == "" else 0.0, "paused": stop or demo or speed == 0})
	ui.sync(dt, {
		"camera": cam, "people": people, "driven": pilot.driven(), "lost": pilot.lost_view(), "aim_target": pilot.aimed, "look_island": look_island() if not demo else null,
		"gas": gas, "rudder": c.rud, "zoom": zoomed, "speed": speed, "console": mode == "helm" and not zoomed and absf(yaw) < 0.45 and pitch < 0.12, "station_near": near if _next == "" else "", "lift_near": near_lift if _next == "" else -1, "riding": not _ride.is_empty(), "slot_near": near_slot if _next == "" else "", "way": way_to(ui.goals.slot) if mode == "bridge" and ui.goals.slot != "" and not demo else {}, "ship": people.global_transform, "room": _room if _room_for > 0.0 else "", "room_for": _room_for, "outside": not indoor or inside.here == "bridge", "autopilot": autopilot_name() if not demo else "",
		"ground": ground, "project": project, "hidden": hidden, "height": world.ground_y, "top": {"spot": pilot.spot_view()},
	})
