extends "res://ui/dev/shots.gd"
## Real pointer events on the map, sent through the viewport. Prints ok or FAIL for each check. Works headless:
## godot --headless --path . res://ui/dev/pointer_test.tscn

var got := {"pan": Vector2.ZERO, "zoom": 1.0, "look": 0, "station": "", "speed": -1, "drive": null, "level": "", "sounds": []}
var bad := 0


func _run() -> void:
	ui.map_pan.connect(func(d): got.pan += d)
	ui.map_zoom.connect(func(f, _p): got.zoom *= f)
	ui.look_at.connect(func(_x, _z): got.look += 1)
	ui.station.connect(func(id): got.station = id)
	ui.speed.connect(func(v): got.speed = v)
	ui.drive.connect(func(e): got.drive = e)
	ui.start.connect(func(l): got.level = l)
	above(560, 760, 760)
	ui.mode = "map"
	await tick()
	var foundry: Object = sim.island("foundry")
	var boats: Array = sim.units.filter(func(u): return u.type == "gunboat" and u.side == 0)
	var tanks: Array = sim.units.filter(func(u): return u.type == "tank" and u.side == 0)

	await click(at(boats[0].x, boats[0].z))
	check("a click on a group selects the whole group", ui.sel.size() == 2)
	await click(at(300, 1000), MOUSE_BUTTON_RIGHT)
	check("a right click on water moves", last()[0] == "command" and last()[1] == 2 and last()[3] == null)
	check("the marker shows", ui.map._fx.size() > 0)
	var barge: Ent = sim.units.filter(func(u): return u.type == "barge")[0]
	await click(at(barge.x, barge.z), MOUSE_BUTTON_LEFT, true)
	check("shift adds", ui.sel.size() == 3)
	await click(at(300, 1000))
	check("a click on water clears", ui.sel.is_empty())
	await click(at(600, 1000), MOUSE_BUTTON_RIGHT)
	check("a right click without units explains itself", ui.toasts.list.size() > 0 and "Select units" in ui.toasts.said.keys()[-1])

	await drag(at(640, 800), at(770, 900), MOUSE_BUTTON_LEFT)
	check("the box takes 4 tanks and no enemy", ui.sel.size() == 4 and tanks.all(func(u): return ui.sel.has(u.id)))
	var foe: Ent = sim.units.filter(func(u): return u.side == 1 and u.type == "tank")[0]
	await click(at(foe.x, foe.z), MOUSE_BUTTON_LEFT, false, false, true)
	check("Control and click on an enemy attacks", last()[0] == "command" and last()[3] == foe and ui.sel.size() == 4)
	await click(at(foundry.x - 40, foundry.z + 85), MOUSE_BUTTON_RIGHT, true)
	check("shift and right click adds the order", last()[4] == true)
	var c := ui.carrier()
	await click(at(c.x, c.z), MOUSE_BUTTON_RIGHT)
	check("a right click on the carrier brings them back", last()[3] == c)
	await click(at(boats[0].x, boats[0].z), MOUSE_BUTTON_LEFT, false, true)
	check("a double click takes all of the type on the screen", ui.sel.size() == 2)

	await click(at(foundry.x + 20, foundry.z + 95))
	check("a click on an island opens its card and clears the units", ui.isle == "foundry" and ui.sel.is_empty() and ui.side.panel.visible)
	await press("Send 3 tanks")
	check("Send tanks sends the tanks on board", last()[0] == "command" and last()[1] == 3 and ui.sel.size() == 3)
	ui.open_island("cinder")
	await tick()
	var n := sim.buildings.size()
	await press("Anti-air gun")
	check("the card builds", sim.buildings.size() == n + 1)
	check("Esc closes the card first", ui.back() and ui.isle == "" and not ui.back())

	var g := InputEventPanGesture.new()
	g.position = Vector2(600, 400)
	g.delta = Vector2(1, 2)
	send(g)
	check("two fingers pan", got.pan.is_equal_approx(Vector2(33, 66)))
	var m := InputEventMagnifyGesture.new()
	m.position = Vector2(600, 400)
	m.factor = 1.2
	send(m)
	check("a pinch zooms", is_equal_approx(got.zoom, 1.2))
	got.zoom = 1.0
	await click(Vector2(600, 400), MOUSE_BUTTON_WHEEL_DOWN)
	check("the wheel zooms out", got.zoom < 1)
	got.pan = Vector2.ZERO
	await drag(Vector2(600, 400), Vector2(650, 400), MOUSE_BUTTON_MIDDLE)
	check("a middle drag pans the ground with the pointer", got.pan.x < -40)
	check("a middle drag selects nothing", ui.sel.is_empty())

	await click(centre(ui.tray.cards.tank[0]))
	check("a card of the row selects the type, also on board", ui.sel.size() == 5)
	await click(centre(ui.tray.cards.gunboat[0]), MOUSE_BUTTON_LEFT, false, true)
	check("a double click on a card goes there", got.look == 1)
	await click(centre(ui.strip.cells.hangar[0]))
	check("the station strip works", got.station == "hangar")
	await click(centre(ui.top.speeds[2]))
	check("the speed buttons work", got.speed == 2)
	ui.select([tanks[0].id])
	await tick()
	await press("Drive")
	check("Drive takes one unit", got.drive == tanks[0])

	ui.select([c.id])
	await tick()
	await press("Missile")
	check("Missile waits for a target", ui.armed == "missile")
	await click(at(foe.x, foe.z))
	check("the next click fires at it", last()[0] == "missile" and last()[1] == foe.id and ui.armed == "")

	ui.mode = "hangar"
	await tick()
	sim.sides[0].parts = 40
	sim.sides[0].fuel = 40
	n = c.queue.size()
	await click(centre(ui.hangar.cards.tank[0]))
	check("a build card builds", c.queue.size() == n + 1)
	await press("Missiles")
	check("a weapon chip changes the weapon", sim.sides[0].kit.tank == "missile")
	ui.mode = "engine"
	await tick()
	var bar: Control = ui.engine.cols.engine.bar
	await click(bar.global_position + Vector2(bar.size.x * 0.9, 20))
	check("the power bar takes 4", c.sys.engine.power == 4)
	await drag(bar.global_position + Vector2(bar.size.x * 0.9, 20), bar.global_position + Vector2(bar.size.x * 0.3, 20), MOUSE_BUTTON_LEFT)
	check("a drag takes power away", c.sys.engine.power == 2)
	# the crew
	ui.mode = "crew"
	await tick()
	await click(ui.crew.picks.fire.cards.hold.get_global_rect().get_center())
	check("the guns hold fire", last() == ["crew", "fire", "hold"])
	sim.sides[0].crew.people[6].hp = 0.0
	ui.refresh()
	await tick()
	await click(ui.crew.groups.gunner.rows[0].btn.get_global_rect().get_center())
	check("a new gunner", last() == ["hire", "gunner"])

	ui.toasts.reset()
	ui.toast("Same words")
	ui.toast("Same words")
	check("the same message comes once", ui.toasts.list.size() == 1)
	for i in 5: ui.toast("Message %d" % i)
	check("never more than three messages", ui.toasts.list.size() <= 3)
	ui.mode = "title"
	ui.menu.open("levels")
	await tick()
	await click(centre(ui.menu.col.get_child(4)))
	check("a level starts a war", got.level in ["easy", "normal", "hard"])
	await _sizes()

	var t0 := Time.get_ticks_usec()
	ui.mode = "map"
	for i in 100:
		ui.sync(0.016, view)
	print("map sync without drawing: %.2f ms" % ((Time.get_ticks_usec() - t0) / 100000.0))
	print("FAILED: %d" % bad if bad else "all ok")


## All things to click must have 36 real pixels at 1280x720, that is 40.5 here.
func _sizes() -> void:
	for mode in ["map", "hangar", "engine", "pause"]:
		ui.mode = mode
		if mode == "map": ui.open_island("cinder")
		await tick()
		var small := []
		for c in ui.root.find_children("*", "", true, false):
			if (c is BaseButton or c is UiCard) and c.is_visible_in_tree() and (c.size.y < 40.5 or c.size.x < 40.5):
				small.append("%s %s" % [c.text if c is Button else c.tooltip_text, c.size])
		check("all things to click are large enough: " + mode + " " + str(small), small.is_empty())


func check(what: String, ok: bool) -> void:
	print("ok    " if ok else "FAIL  ", what)
	bad += int(not ok)


func last() -> Array:
	return sim.calls[-1] if sim.calls.size() else ["", 0, 0, 0, 0]


func at(x: float, z: float) -> Vector2:
	return cam.unproject_position(Vector3(x, 0, z))


func centre(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func tick() -> void:
	for i in 3:
		ui._tick = 0
		ui.sync(0.05, view)
		await get_tree().process_frame


func send(e: InputEvent) -> void:
	get_viewport().push_input(e, true)


func move(p: Vector2, held := 0, rel := Vector2.ZERO) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	m.relative = rel
	m.button_mask = held
	send(m)


func click(p: Vector2, button := MOUSE_BUTTON_LEFT, shift := false, twice := false, ctrl := false) -> void:
	move(p)
	for k in 2 if twice else 1:
		for down in [true, false]:
			var b := InputEventMouseButton.new()
			b.position = p
			b.global_position = p
			b.button_index = button
			b.pressed = down
			b.shift_pressed = shift
			b.ctrl_pressed = ctrl
			b.double_click = down and k == 1
			b.factor = 1
			send(b)
	await tick()


func drag(from: Vector2, to: Vector2, button: MouseButton) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = button
	b.position = from
	b.global_position = from
	b.pressed = true
	send(b)
	for i in 5:
		move(from.lerp(to, (i + 1) / 5.0), 1 << (button - 1), (to - from) / 5)
	b = b.duplicate()
	b.position = to
	b.global_position = to
	b.pressed = false
	send(b)
	await tick()


## Clicks the thing with these words on it.
func press(words: String) -> void:
	for c in ui.root.find_children("*", "", true, false):
		if (c is Button or c is Label) and c.text == words and c.is_visible_in_tree():
			await click(centre(c))
			return
	check("found the button " + words, false)
