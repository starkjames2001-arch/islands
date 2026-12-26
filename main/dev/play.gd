extends Node
## Plays the start of a war with real key and mouse events, checks the state, and saves pictures.
## gshot . res://main/dev/play.tscn -- <folder> [parts, for example title,helm,map]. Also runs headless, without pictures. Faster with --fixed-fps 60.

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
	Game.save_file = "user://test_play.json"
	g = Game.new()
	g.auto_pause = false
	add_child(g)
	RenderingServer.render_loop_enabled = false # only the pictures are drawn, see shot()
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
	RenderingServer.render_loop_enabled = true
	await frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [folder, name])
	RenderingServer.render_loop_enabled = false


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


## Walks with the keys along the points of the plan. Returns false if it stops on the way.
func walk(to: String, run := true) -> bool:
	if not headless: # the way itself is checked without pictures, that is much faster
		g.feet = ShipPlan.POINTS[to]
		await frames(3)
		return true
	var from := ""
	var least := INF
	for id: String in ShipPlan.POINTS:
		var d := g.feet.distance_to(ShipPlan.POINTS[id]) + (0.0 if ShipPlan.room_at(ShipPlan.POINTS[id]) == g.inside.here else 100.0)
		if d < least:
			least = d
			from = id
	if run:
		await hold(KEY_SHIFT, true)
	await hold(KEY_W, true)
	var ok := true
	for id: String in ShipPlan.way(from, to):
		var p: Vector3 = ShipPlan.POINTS[id]
		var n := 0
		while Vector2(p.x - g.feet.x, p.z - g.feet.z).length() > 0.35 and n < 2400:
			g.yaw = atan2(p.z - g.feet.z, p.x - g.feet.x)
			await get_tree().process_frame
			n += 1
		if n >= 2400 or absf(p.y - g.feet.y) > 0.3:
			print("     stops before %s at %s" % [id, g.feet])
			ok = false
			break
	await hold(KEY_W, false)
	await hold(KEY_SHIFT, false)
	await frames(3)
	return ok


## Looks from the feet to a place: x, height over the floor, z
func face(x: float, up: float, z: float) -> void:
	var d := Vector3(x - g.feet.x, up - Bridge.EYE, z - g.feet.z)
	g.yaw = atan2(d.z, d.x)
	g.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	await frames(3)


## Goes to a console in another room, uses it, and comes back to the same place.
func use(i: int, mode: String) -> void:
	var c: Array = ShipPlan.CONSOLES[i]
	g.feet = Vector3(c[2], ShipPlan.ROOMS[c[0]].y, c[3])
	await face(c[2] + cos(c[4]) * 0.9, 1.2, c[3] + sin(c[4]) * 0.9)
	var p := g.feet
	want(g.near == c[1], "%s: the player looks at the console %s" % [c[0], g.near])
	await shot("walk_near%d" % i)
	await tap(KEY_E)
	await settle(mode)
	await shot("walk_use%d" % i)
	await tap(KEY_E)
	await settle("bridge")
	want(g.feet.distance_to(p) < 0.1, "stands in the %s again" % c[0])


## The Ship station, and the same choice at the place itself.
func _ship() -> void:
	var r: ShipRefit = g.sim.sides[0].refit
	g.sim.sides[0].steel = 60.0
	var look := Vector2(g.yaw, g.pitch)
	await tap(KEY_8)
	await settle("ship")
	g.ui.ship.open("deck_mount")
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	want(r.queue.size() == 1 and r.queue[0].item == "flak", "Enter orders a gun for the deck mount")
	await shot("ship")
	RefitRules.cancel(g.sim, "deck_mount")
	want(r.queue.is_empty() and g.sim.sides[0].steel >= 59.0, "cancel gives all back")
	await tap(KEY_D)
	want(g.ui.ship.slot == "bow_gun" and g.mode == "ship", "D goes to the next place")
	await tap(KEY_E)
	await settle("bridge")
	# at each place: the sign can be reached, and the player who looks at it can build
	for id: String in ShipSlots.AT:
		var s: Array = ShipSlots.AT[id].stand
		g.feet = Vector3(s[0], ShipPlan.ROOMS[ShipSlots.AT[id].room].y, s[1])
		g.yaw = s[2]
		g.pitch = -0.1
		await frames(3)
		want(g.near_slot == id, "%s: at the place: %s%s" % [id, g.near_slot, g.near])
	await shot("ship_hull")
	var s0: Array = ShipSlots.AT.port_room.stand
	g.feet = Vector3(s0[0], ShipPlan.ROOMS[ShipSlots.AT.port_room.room].y, s0[1])
	g.yaw = s0[2]
	await frames(3)
	await shot("ship_place")
	await tap(KEY_E)
	want(g.ui.build.slot == "port_room", "E opens the choice at the port room")
	var at := g.feet
	await hold(KEY_W, true)
	await frames(20)
	await hold(KEY_W, false)
	want(g.feet == at, "he stays there")
	await shot("ship_panel")
	await tap(KEY_1)
	want(r.queue.size() == 1 and r.queue[0].do == "clear" and g.mode == "bridge", "key 1 clears the rests")
	await tap(KEY_ESCAPE)
	want(g.ui.build.slot == "" and g.mode == "bridge", "Esc closes the panel")
	for n in 40:
		if r.queue.is_empty():
			break
		await war(5)
	want(r.slots.port_room.state == "empty", "the engineers clear it")
	await tap(KEY_E)
	await tap(KEY_1)
	await tap(KEY_E)
	want(r.queue.size() == 1 and r.queue[0].item == "sick_bay" and g.ui.build.slot == "", "orders a sick bay there")
	await frames(16)
	want(g.ui.goals.now >= 3, "the goals go on: " + g.ui.goals.text)
	# the way from the bridge to the port room
	g.feet = Game.START
	await frames(3)
	var far: float = g.way_to("port_room").far
	want(far > 20.0 and far < 120.0, "the way from the bridge: %d m" % far)
	var lifts := 0
	for n in 40:
		var w := g.way_to("port_room")
		if w.last:
			break
		g.feet = w.at
		if w.get("lift", false):
			lifts += 1
			g.yaw = PI
			await frames(2)
			await shot("lift_door")
			await tap(KEY_E)
			want(g.ui.lift.at == 0, "E opens the lift on the bridge")
			await frames(3)
			await shot("lift_panel")
			await tap(KEY_5)
			await war(4)
			await frames(150)
			want(g.inside.here == "stairs" and absf(g.feet.y - ShipPlan.MAIN) < 0.1, "the lift goes to the main deck: %s" % g.feet)
			await shot("lift_out")
		await frames(1)
	want(g.way_to("port_room").last, "the mark leads to the port room")
	want(lifts == 1, "with the lift")
	g.feet = Vector3(-44.9, ShipPlan.BRIDGE, 2.6)
	await face(-46.25, 1.4, 0)
	await shot("view_lift")
	for stop: Array in [[4, 9, "lift_front"], [9, 6, "lift_engine"]]: # to the bow and to the engine room
		g.feet = ShipLift.STOPS[stop[0]][3]
		g.yaw = ShipLift.STOPS[stop[0]][4]
		await frames(2)
		await tap(KEY_E)
		await tap(KEY_0 if stop[1] == 9 else KEY_7)
		await frames(260)
		want(absf(g.feet.y - ShipLift.STOPS[stop[1]][3].y) < 0.1 and g._ride.is_empty() and ShipWalk.clear(g.feet), "out of the lift: %s" % g.feet)
		g.yaw = ShipLift.STOPS[stop[1]][4]
		await frames(2)
		await shot(stop[2])
	await frames(2)
	await shot("ship_way")
	g.feet = Game.START
	g.yaw = look.x
	g.pitch = look.y
	await frames(3) # the camera is back on the bridge


## The first minute: a gunboat comes, and the player fires the deck gun at it.
func _raid() -> void:
	var s := g.sim
	var c := s.carrier(0)
	want(s.ent(s.raid) != null and g.ui.goals.id == "raid", "a gunboat comes: " + g.ui.goals.text)
	await tap(KEY_4)
	await settle("weapons")
	await war(5)
	var by_hand := false
	for n in 400:
		var u := s.ent(s.raid)
		if u == null:
			break
		var d := AimRules.lead(s, c, u) - g.cam.global_position
		g.yaw = atan2(d.z, d.x)
		g.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		button(MOUSE_BUTTON_LEFT, true)
		await war(0.2)
		by_hand = by_hand or not s.shells.is_empty() or s.shots.any(func(q: Dictionary) -> bool: return q.has("k"))
		if n == 5:
			await shot("raid")
	button(MOUSE_BUTTON_LEFT, false)
	want(s.ent(s.raid) == null and by_hand, "he sinks it at %d s" % s.t)
	want(c.hp > c.hp_max * 0.95, "the hull is good: %d" % c.hp)
	await tap(KEY_E)
	await settle("bridge")
	g.feet = Game.START
	g.yaw = g.room_yaw
	g.pitch = -0.08
	await frames(3)
	want(g.ui.goals.id == "room", "then the scrap: " + g.ui.goals.text)


func _aboard() -> void:
	want(await walk("st_bridge"), "through the door of the bridge")
	want(g.inside.here == "stairs", "in the stairs: " + g.inside.here)
	want(await walk("engine_room"), "to the engine room")
	want(g.ui.view.get("room", "") == "Engine room", "the name of the room: " + g.ui.view.get("room", ""))
	await face(-34, 0.8, -2.5)
	await shot("walk_engine")
	await use(0, "engine")
	want(await walk("hangar"), "to the hangar")
	await face(9, 1.2, -5)
	await shot("walk_hangar")
	await use(1, "hangar")
	want(await walk("gun_room"), "to the gun room")
	await face(35, 1.4, 0)
	await shot("walk_guns")
	await use(2, "weapons")
	want(await walk("main_mid"), "to the main deck")
	await face(30, 1.4, 0)
	await shot("walk_main")
	want(await walk("bow"), "to the bow")
	await face(36, 1.4, -4)
	await shot("walk_bow")
	want(await walk("flight_mid"), "to the flight deck, over the open stairs")
	await face(-30, 5, 0)
	await shot("walk_flight")
	want(await walk("mess"), "to the mess")
	await use(5, "crew")
	await tap(KEY_4) # a key takes the player to the station at once, and then he is back on the bridge
	await settle("weapons")
	await tap(KEY_E)
	await settle("bridge")
	want(g.inside.here == "bridge", "back on the bridge: " + g.inside.here)


func _play() -> void:
	await frames(5)
	await war(5 if parts in [["walk"], ["ship"]] else 30)
	await shot("title")
	g.start("easy")
	await settle("bridge")
	var t0 := g.sim.t
	await frames(20)
	want(g.ui.opening.visible and g.sim.t == t0, "the opening card is open and the time stands still")
	await shot("opening")
	await tap(KEY_ENTER)
	await frames(20)
	want(not g.ui.opening.visible and g.sim.t > t0, "Enter closes it, and the war begins")
	await shot("bridge")
	await _raid()
	if parts == ["ship"]:
		await shot("ship_goal")
		await _ship()
		return
	if parts == ["walk"]: # only the rooms of the ship
		await _aboard()
		return
	await _ship()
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
	for n in 600:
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
	g.sim.sides[0].steel += 40.0
	g.sim.sides[0].men += 10.0
	for q: String in ["tower", "trench", "house"]: # the player chooses the place
		var n := i.buildings.size()
		g.ui.open_island("cinder")
		await frames(3)
		g.ui.placer.start(i, q)
		await frames(45) # the camera glides
		var spot := SiteRules.best(i, q, i.dock + 0.6)
		var point: Vector2 = g.project(spot[0], g.world.ground_y(spot[0], spot[1]), spot[1])
		g.ui.map.mouse = point
		g.ui.map.inside = true
		await frames(2)
		await shot("place_" + q)
		want(g.world.ghost.get("type", "") == q, "the %s shows on the ground" % q)
		g.ui.placer.press()
		g.ui.placer.release(false)
		want(i.buildings.size() == n + 1 and i.buildings[-1].type == q, "the %s stands there: %s" % [q, g.ui.placer.why])
	await war(12)
	await shot("place_done")
	await war(12)
	await tap(KEY_C)
	want(g.ui.supplies.panel.visible, "C opens the Supplies list")
	await shot("supplies")
	await tap(KEY_C)
	want(not g.ui.supplies.panel.visible, "C closes it")
	await tap(KEY_3)
	await settle("hangar")
	await shot("hangar")
	await tap(KEY_6)
	await settle("engine")
	await shot("engine")
	await tap(KEY_7)
	await settle("crew")
	await shot("crew")
	await tap(KEY_E)
	await settle("bridge")
	await _aboard()
	await tap(KEY_4)
	await settle("weapons")
	await shot("weapons")
	button(MOUSE_BUTTON_LEFT, true)
	await war(1.5)
	await shot("weapons_fire")
	g.yaw = c.a + PI * 0.9
	await war(4)
	await shot("weapons_blocked")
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
	g.feet = ShipPlan.POINTS.hangar
	await tap(KEY_ESCAPE)
	await settle("pause")
	await shot("pause")
	want(FileAccess.file_exists(Game.save_file), "saved")
	var t := g.sim.t
	g.ui.main_menu.emit()
	await settle("title")
	g.ui.continue_saved.emit()
	await settle("bridge")
	want(absf(g.sim.t - t) < 1.0, "loaded the same war")
	want(g.feet.distance_to(ShipPlan.POINTS.hangar) < 0.1, "stands in the hangar again")
	want(not g.ui.opening.visible, "no opening card in a loaded war")
	want(g.ui.goals.id not in ["raid", "room"] and g.ui.used.has("map"), "the goals go on: " + g.ui.goals.text)
	# the end
	WarLog.hurt(g.sim, g.sim.carrier(1), 100.0)
	g.sim.over = {"win": false, "t": g.sim.t}
	await frames(4)
	want(g.mode == "over", "the end begins")
	g._over_for = 10
	await settle("end")
	var log := " ".join(g.ui.menu.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	want("Cruise missiles sank your ship" in log and "You took Cinder, your first island" in log, "the end tells the reason and the war")
	await shot("end")
