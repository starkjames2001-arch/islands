extends "res://ui/dev/shots.gd"
## Real pointer events on the map, sent through the viewport. Prints ok or FAIL for each check. Works headless:
## godot --headless --path . res://ui/dev/pointer_test.tscn

var got := {"pan": Vector2.ZERO, "zoom": 1.0, "look": 0, "station": "", "speed": -1, "drive": null, "level": "", "sounds": []}
var bad := 0
const T_ROW := 30.0 ## the name of a card
const KEYS_OF := ["engine", "repair", "radar", "guns"]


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

	await click(centre(ui.top.fuel[2]))
	check("a click on the goods opens the Supplies list", ui.supplies.panel.visible and ui.supplies.box.get_child_count() > 8)
	check("Esc closes it", ui.back() and not ui.supplies.panel.visible)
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
	check("Send units sends the units on board", last()[0] == "command" and last()[1] == 3 and ui.sel.size() == 3)
	ui.open_island("cinder")
	await tick()
	var n := sim.buildings.size()
	await press("Anti-air gun")
	check("the card waits for a place", ui.placer.type == "flak" and sim.buildings.size() == n)
	var cinder: Object = sim.island("cinder")
	await click(at(cinder.x + 30, cinder.z + 40))
	var new: Ent = sim.buildings[-1]
	check("a click on the island builds there", sim.buildings.size() == n + 1 and Vector2(new.x - cinder.x, new.z - cinder.z).distance_to(Vector2(30, 40)) < 3.0 and not ui.placer.active())
	await press("Trench")
	await drag(at(cinder.x - 40, cinder.z), at(cinder.x - 40, cinder.z + 60), MOUSE_BUTTON_LEFT)
	new = sim.buildings[-1]
	check("a drag turns it", new.type == "trench" and absf(new.a - PI / 2) < 0.2)
	await press("House")
	check("Esc puts it away and keeps the card", ui.back() and not ui.placer.active() and ui.isle == "cinder")
	n = sim.buildings.size()
	await press("House")
	await press("House")
	check("a second click on the card takes the best place", sim.buildings.size() == n + 1 and last()[2] == null)
	await _jobs_come_late()
	await press("Stronghold")
	check("a click on a job starts the change", cinder.job == "hold" and cinder.job_t > 0.0)
	await press("Undo")
	check("Undo takes it back", cinder.job == "supply" and cinder.job_t == 0.0)
	sim.set_job(0, cinder, "hold")
	await press("Supply")
	cinder.job_t = 0.0
	await tick()
	await press("Protect its boat")
	check("one gunboat goes to the boat", last()[0] == "command" and last()[1] == 1 and last()[3].type == "barge")
	ui.supplies.toggle()
	await tick()
	got.look = 0
	await press("Saltmarsh")
	check("a click on an island in the list opens its card", ui.isle == "saltmarsh" and got.look == 1)
	ui.supplies.toggle()
	ui.open_island("cinder")
	await tick()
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
	got.look = 0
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
	sim.sides[0].steel = 40
	sim.sides[0].fuel = 40
	n = c.queue.size()
	await click(centre(ui.hangar.cards.lifter.text))
	await click(centre(ui.hangar.cards.tank.name))
	check("a click on the words of a card builds nothing", c.queue.size() == n)
	await click(centre(ui.hangar.cards.tank.build))
	check("the button Build builds", c.queue.size() == n + 1)
	n = c.queue.size()
	await click(centre(ui.hangar.chips.tank.missile))
	check("a weapon on the card changes the weapon and builds nothing", sim.sides[0].kit.tank == "missile" and c.queue.size() == n)
	check("the heading says it", "missiles" in ui.hangar.hint.text)
	await click(centre(ui.hangar.cards.tank.build))
	check("the next tank has this weapon", c.queue[-1].kit == "missile")
	ui.goals.text = ui.goals.steps.filter(func(q: Dictionary) -> bool: return q.id == "train")[0].hangar
	ui.hangar.refresh()
	check("only the unit of the goal has an orange button", UiHangar.BUILD.filter(func(t: String) -> bool: return ui.hangar.cards[t].build.theme_type_variation == "MainButton") == ["tank"])
	sim.sides[0].steel = 1
	await tick()
	check("a button that cannot build says why: " + ui.hangar.cards.tank.why.text, "5 Steel short" in ui.hangar.cards.tank.why.text and ui.hangar.cards.tank.build.theme_type_variation == "")
	for t: String in ["tank", "gunboat", "scout", "striker", "lifter", "missile"]:
		var b: Button = ui.hangar.cards[t].build
		check("the words fit on the button: %s %s" % [t, ui.hangar.cards[t].why.text], b.get_child(0).get_combined_minimum_size().x <= b.size.x and b.get_child(0).get_combined_minimum_size().y <= b.size.y + 1.0)
	sim.sides[0].steel = 40
	ui.mode = "engine"
	await tick()
	var bar: Control = ui.engine.cols.engine.bar
	var rect := bar.get_global_rect()
	for k: String in c.sys:
		c.sys[k].power = 2
	c.sys.guns.out = true
	move(bar.global_position + Vector2(bar.size.x * 0.65, 20))
	await tick()
	check("the pointer on a cell shows what loses power, first the broken system: " + ui.engine.free.text, ui.engine.cols.guns.bar.then == 1 and "Weapons" in ui.engine.free.text and c.sys.guns.power == 2)
	c.sys.guns.out = false
	move(bar.global_position + Vector2(bar.size.x * 0.9, 20))
	await tick()
	var would := KEYS_OF.map(func(k: String) -> int: return ui.engine.cols[k].bar.then)
	check("with numbers: %s, %s" % [ui.engine.free.text, ui.engine.cols.engine.value.text], "→" in ui.engine.free.text and "→" in ui.engine.cols.engine.value.text)
	check("the columns do not move under the pointer %s %s" % [bar.get_global_rect(), rect], bar.get_global_rect() == rect)
	await click(bar.global_position + Vector2(bar.size.x * 0.9, 20))
	check("the click does what it said %s" % [would], KEYS_OF.map(func(k: String) -> int: return c.sys[k].power) == would)
	await click(bar.global_position + Vector2(bar.size.x * 0.1, 20))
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
	await _messages()
	ui.mode = "title"
	ui.menu.open("levels")
	await tick()
	await click(centre(ui.menu.col.get_child(4)))
	check("a level starts a war", got.level in ["easy", "normal", "hard"])
	await _ship_station()
	await _replace()
	await _upgrades()
	await _swim()
	await _keys()
	await _groups()
	await _sizes()

	var t0 := Time.get_ticks_usec()
	ui.mode = "map"
	for i in 100:
		ui.sync(0.016, view)
	print("map sync without drawing: %.2f ms" % ((Time.get_ticks_usec() - t0) / 100000.0))
	print("FAILED: %d" % bad if bad else "all ok")


func _seen(words: String) -> bool:
	return ui.side.box.find_children("*", "", true, false).any(func(c: Node) -> bool: return (c is Button or c is Label) and words in c.text and c.is_visible_in_tree())


## The island card: the jobs come with the third island, the best place for a Port, and what to send.
func _jobs_come_late() -> void:
	check("with 2 islands no jobs", not _seen("Stronghold") and _seen("Protect its boat"))
	var salt: Object = sim.island("saltmarsh")
	salt.job = "hold"
	ui.open_island("saltmarsh")
	await tick()
	check("but always for an island with another job", _seen("Stronghold") and _seen("half goods") and _seen("6 guns"))
	check("a Stronghold with few guns says so", _seen("worth it with 4 or more"))
	salt.job = "supply"
	sim.island("tern").owner = 0
	sim.island("tern").known = 0
	sim.put("pump", 0, sim.island("tern"), 4)
	ui.open_island("tern")
	ui.side._port_t = -99.0
	var c := ui.carrier()
	var home := Vector2(c.x, c.z)
	c.x = 60.0 # far away: a Port helps
	c.z = 60.0
	await tick()
	var gain: float = ui.side._best_port(sim.island("tern"))
	check("with 3 islands the jobs are there", _seen("Stronghold") and _seen("for boats"))
	check("the best place for a Port says its gain: %.1f" % gain, gain >= UiSide.PORT_GAIN and _seen("Best place for your Port: +%d goods a minute" % roundi(gain)))
	move(centre(ui.side.box.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text == "Stronghold")[0]))
	await tick()
	check("the pointer on Stronghold says when it is worth it", _seen("Worth it with 4 guns or more. Now 0"))
	c.x = home.x
	c.z = home.y
	sim.buildings.erase(sim.island("tern").buildings.pop_back())
	sim.island("tern").owner = -1
	sim.island("tern").known = -1
	# what to send
	ui.open_island("tern")
	await tick()
	var send := func() -> Button: return ui.side.box.find_children("*", "Button", true, false)[1]
	check("advice before the button: " + send.call().text, _seen("1 gun") and send.call().text.begins_with("Send") and send.call().theme_type_variation == "MainButton")
	ui.open_island("anvil")
	await tick()
	check("an island without a scout", _seen("Scout it first") and send.call().theme_type_variation == "")
	check("? on the map, a number for the others", UiIntel.guns(ui, sim.island("anvil")) == -1 and UiIntel.guns(ui, sim.island("harrow")) == 3)
	var bay := ui.carrier().bay.duplicate()
	ui.carrier().bay.clear()
	ui.open_island("tern")
	await tick()
	check("nobody is free: grey, with the reason: " + send.call().text, send.call().disabled and send.call().text.begins_with("No free units: ") and send.call().theme_type_variation == "")
	ui.carrier().bay = bay
	ui.open_island("cinder")
	ui.used["job"] = true # he used it before: it stays
	await tick()


## The messages: what stays, what joins, and that they are never in the way.
func _messages() -> void:
	var on := func() -> Array: return ui.toasts.list.filter(func(q: Dictionary) -> bool: return q.p.visible).map(func(q: Dictionary) -> String: return q.note.text)
	ui.mode = "map"
	ui.toasts.reset()
	ui.toast("Red one.", "danger")
	for i in 4: ui.toast("Green %d." % i, "good")
	check("green messages do not push out a red one %s" % [on.call()], "Red one." in on.call() and on.call().size() == 3)
	ui.mode = "crew"
	check("a station with one line shows the red one at once %s" % [on.call()], on.call() == ["Red one."])
	ui.toast("Not enough.", "warn")
	check("the answer to a click comes first", on.call() == ["Not enough."])
	for i in 30: ui.toasts.sync(0.2)
	check("then the red one comes back %s" % [on.call()], on.call() == ["Red one."])
	ui.mode = "map"
	ui.toasts.reset()
	var tank: Ent = sim.units.filter(func(u): return u.side == 0 and u.type == "tank")[0]
	for i in 3: ui.event({"type": "dead", "side": 0, "unit": "tank", "x": 500.0 + i, "z": 700.0})
	for i in 2: ui.event({"type": "made", "side": 0, "unit": "tank", "id": tank.id})
	check("equal news joins %s" % [on.call()], on.call() == ["3 tanks lost.", "2 tanks ready."])
	ui.time += 11.0
	ui.event({"type": "dead", "side": 0, "unit": "tank", "x": 500.0, "z": 700.0})
	check("after ten seconds it is new", ui.toasts.log[-1].text == "Tank lost.")
	check("plural", UiToasts.plural("Factory") == "factories" and UiToasts.plural("Trench") == "trenches" and UiToasts.plural("Scout plane") == "scout planes")
	ui.toasts.reset()
	ui.event({"type": "capture", "side": 1, "old": 0, "island": "cinder"})
	ui.toast("Red one.", "danger")
	check("the loss of an island is larger", ui.toasts.list[0].note.big and ui.toasts.list[0].l.get_theme_font_size("font_size") > ui.toasts.list[1].l.get_theme_font_size("font_size"))
	# the enemy commander
	ui.toasts.reset()
	ui.toast("Red one.", "danger")
	for i in 3: ui.event({"type": "say", "who": "Radio", "text": "She attacks Anvil now: \"Go in %d.\" Your people there need help." % i, "at": {"x": 500.0, "z": 700.0}, "kind": Rival.RADIO})
	check("her messages do not push out a red one %s" % [on.call()], "Red one." in on.call() and on.call().size() == 3)
	check("they have a name and an own colour", ui.toasts.list[-1].name.is_visible_in_tree() and ui.toasts.list[-1].name.text == "Enemy radio" and UiToasts.COLOR[Rival.RADIO] not in [UiTheme.DANGER, UiTheme.TEAL, UiTheme.GOOD])
	ui.mode = "crew"
	check("the red one stays alone in a station with one line %s" % [on.call()], on.call() == ["Red one."])
	for i in 48: ui.toasts.sync(0.2)
	check("then she comes, with her name %s" % [on.call()], on.call().size() == 1 and (ui.toasts.list[0].name.visible or ui.toasts.list[0].l.text.begins_with("Enemy radio: ")))
	ui.mode = "map"
	# the page
	for i in 25: ui.toast("Old %d." % i)
	await click(centre(ui.top.messages))
	var page := ui.toasts.page
	check("the button opens the last 20 messages", page.panel.visible and page.box.get_child_count() == 20 and "Old 24." in page.box.get_child(0).find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	check("the page is on the screen", ui.root.get_rect().encloses(page.panel.get_global_rect()) and not page.panel.get_global_rect().intersects(ui.strip.panel.get_global_rect()))
	ui.toast("There.", "danger", Vector2(500, 700))
	await tick()
	got.look = 0
	await press_in(page.box, "Show")
	check("Show on the page goes there", got.look == 1)
	ui.supplies.toggle()
	await tick()
	check("the Supplies list takes its place", ui.supplies.panel.visible and not page.panel.visible)
	check("the messages stand beside the list", ui.toasts.list.all(func(q: Dictionary) -> bool: return not q.p.visible or not q.p.get_global_rect().intersects(ui.supplies.panel.get_global_rect())))
	ui.supplies.toggle()
	page.toggle()
	check("Esc closes the page", ui.back() and not page.panel.visible)
	# the reason of the goal
	ui.time += 20.0
	await tick()
	move(Vector2(720, 400))
	await tick()
	check("the plate with the reason goes away", not ui.top.under.visible or ui.top.under_goal.visible)
	move(centre(ui.top.mid))
	await tick()
	check("it comes back under the pointer, with the aim", ui.top.why.is_visible_in_tree() and ui.top.aim.is_visible_in_tree())
	move(Vector2(720, 400))
	await tick()
	check("and goes again", not ui.top.why.is_visible_in_tree() and not ui.top.aim.is_visible_in_tree())
	# never in the way
	var s := war()
	full(s)
	RefitRules.refresh(s)
	var foe: Object = s.island("cinder")
	for size_: Vector2i in [Vector2i(1280, 720), Vector2i(1440, 810), Vector2i(1280, 800)]:
		for text: int in [100, 120, 140]:
			get_window().size = size_
			UiTheme.k = text / 100.0
			ui._build()
			await tick()
			for m: String in ["helm", "map", "map card", "map list", "hangar", "hangar list", "engine", "crew", "ship", "weapons", "vehicles"]:
				ui.isle = ""
				ui.mode = m.get_slice(" ", 0)
				ui.supplies.open = m.ends_with("list")
				if m == "map card": ui.open_island("cinder")
				ui.toasts.reset()
				await tick()
				ui.toast("You took Cinder.", "good", foe)
				ui.toast("The enemy sank the supply boat of Cinder with 12 Fuel. A new one is ready in 40 s.", "danger", foe)
				ui.toasts.add("The enemy took Cinder.", "danger", Vector2(foe.x, foe.z), true)
				await tick()
				var name := "%s %s text %d" % [m, size_, text]
				var hit := covers()
				check("messages cover nothing: %s %s" % [name, hit], hit.is_empty() and on.call().size() > 0)
				ui.toasts.reset()
				ui.event({"type": "say", "text": "She also wants Saltmarsh: \"All units meet there. No hurry.\" Take it before she comes.", "at": {"x": foe.x, "z": foe.z}, "kind": Rival.RADIO})
				await tick()
				hit = covers()
				check("nor does the enemy radio: %s %s" % [name, hit], hit.is_empty() and on.call().size() == 1)
			ui.mode = "map"
			ui.toasts.reset()
			for i in 3: ui.toast("The enemy sank the supply boat of Cinder with %d Fuel. A new one is ready in 40 s." % i, "danger", foe)
			await tick()
			ui.mode = "hangar"
			await tick()
			got.station = ""
			await click(centre(ui.strip.cells.helm[0]))
			check("the strip works with messages from the map: %s text %d" % [size_, text], got.station == "helm" and covers().is_empty())
	ui.supplies.open = false
	get_window().size = Vector2i(1440, 810)
	UiTheme.k = 1.0
	ui._build()
	ui.mode = "map"
	ui.toasts.reset()
	await tick()
	ui.toast("Click through.", "info", Vector2(500, 700))
	await tick()
	var q: Dictionary = ui.toasts.list[0]
	ui.isle = "cinder"
	await click(centre(q.l))
	check("a click goes through a message to the map", ui.isle == "")
	got.look = 0
	await click(centre(q.b))
	check("Show takes the click", got.look == 1)
	ui.setup(sim)
	await tick()


## What the messages cover now: things to click, lists, the strip, or the edge of the screen.
func covers() -> Array:
	var out := []
	for q in ui.toasts.list:
		if not q.p.visible:
			continue
		var r: Rect2 = q.p.get_global_rect().grow(-1.0)
		if not ui.root.get_global_rect().encloses(r):
			out.append("edge")
		for n in ui.root.find_children("*", "Control", true, false):
			var c := n as Control
			if (c is BaseButton or c is UiCard or c is UiEngine.Power or c in [ui.strip.panel, ui.supplies.panel, ui.hangar.left, ui.hangar.right]) and c.is_visible_in_tree() and not ui.toasts.is_ancestor_of(c) and c.get_global_rect().intersects(r):
				var clip := c.get_global_rect()
				var up := c.get_parent()
				while up is Control: # a part of a list that is scrolled away is not on the screen
					if up is ScrollContainer: clip = clip.intersection(up.get_global_rect())
					up = up.get_parent()
				if clip.intersects(r):
					out.append("%s %s" % [c.get_class(), c.tooltip_text.left(20)])
		if ui.hud.visible and ui.hud.plate.intersects(r):
			out.append("plate")
	return out


## The Ship station on the real rules: choose, order, cancel, switch, remove, and the panel at a place.
func _ship_station() -> void:
	var s := war()
	var r: ShipRefit = s.sides[0].refit
	s.sides[0].steel = RefitRules.ITEMS.mast.steel + 2.0
	var had := s.sides[0].steel
	ui.mode = "ship"
	await tick()
	await click(centre(ui.ship.cards.deck_mount))
	check("a click on a card opens the place", ui.ship.slot == "deck_mount" and ui.ship.place_ui.rows.size() == 4)
	check("first what the player can build, then what needs an island", ui.ship.place_ui.rows.map(func(q: UiPlace.Choice) -> String: return q.item) == ["flak", "tubes", "mast", "launcher"])
	await click(ui.ship.cut.global_position + ui.ship.cut.box("engine").get_center())
	check("a click on the place in the ship opens it", ui.ship.slot == "engine")
	ui.ship.key(KEY_RIGHT)
	ui.ship.key(KEY_RIGHT)
	check("the keys go to the next place", ui.ship.slot == "aft_star")
	ui.ship.key(KEY_W)
	check("and to the other row", ui.ship.slot == "aft_port")
	await click(centre(ui.ship.cards.deck_mount))
	await click(centre(ui.ship.place_ui.rows[-1].card))
	check("a grey choice orders nothing", r.queue.is_empty())
	var mast: UiPlace.Choice = ui.ship.place_ui.rows.filter(func(q: UiPlace.Choice) -> bool: return q.item == "mast")[0]
	move(centre(mast.card))
	await tick()
	check("the totals show how it would be", ui.ship.totals.engine[0].text == "8 of 8" and "Equipment 1" in ui.ship.totals.engine[2].text)
	await click(centre(mast.card))
	check("one click orders", r.queue.size() == 1 and r.queue[0].item == "mast" and s.sides[0].steel == 2.0)
	await click(centre(ui.ship.place_ui.rows[-1].card))
	check("cancel gives the goods back", r.queue.is_empty() and s.sides[0].steel == had and r.slots.deck_mount.state == "empty")
	ui.ship.key(KEY_ENTER)
	check("Enter goes into the list first", ui.ship.place_ui.focus == 0 and r.queue.is_empty())
	check("Esc goes out of the list", ui.back() and ui.ship.place_ui.focus == -1)
	ui.ship.key(KEY_ENTER)
	ui.ship.key(KEY_ENTER)
	check("Enter orders", r.queue.size() == 1 and r.queue[0].item == "flak")
	await click(centre(ui.ship.cards.aft_star))
	await click(centre(ui.ship.place_ui.rows[0].card))
	check("a second job waits", r.queue.size() == 2 and ui.ship.chips.get_child(1) is UiCard)
	await click(ui.ship.chips.get_child(1).global_position + Vector2(40, 20))
	check("a click on its chip makes it the first", r.queue[0].slot == "aft_star")
	RefitRules.cancel(s, "aft_star")
	RefitRules.cancel(s, "deck_mount")
	await click(centre(ui.ship.cards.roof_mount))
	await click(centre(ui.ship.place_ui.rows[0].card))
	check("switch off", not r.slots.roof_mount.on)
	await click(centre(ui.ship.place_ui.rows[0].card))
	check("switch on", r.slots.roof_mount.on)
	await click(centre(ui.ship.place_ui.rows[-1].card))
	check("Remove asks one time", r.queue.is_empty() and ui.ship.place_ui.sure)
	await click(centre(ui.ship.place_ui.rows[-1].card))
	check("the second click removes", r.queue.size() == 1 and r.queue[0].do == "clear")
	RefitRules.cancel(s, "roof_mount")
	for id: String in ui.ship.cards:
		var b: Rect2 = ui.ship.cut.box(id)
		check("the place is in the picture: " + id, Rect2(Vector2.ZERO, ui.ship.cut.size).encloses(b) and not b.intersects(ui.ship.cards[id].get_rect()))
	check("the panels do not cover the strip", not ui.ship.wait.get_global_rect().intersects(ui.strip.panel.get_global_rect()) and not ui.ship.right.get_global_rect().intersects(ui.strip.panel.get_global_rect()))
	# at the place
	ui.mode = "bridge"
	view.slot_near = "deck_mount"
	ui.build.open("deck_mount")
	await tick()
	check("the panel at a place shows the pointer", ui.pointer_free() and ui.build.panel.visible)
	ui.build.key(KEY_1)
	check("a number orders", r.queue.size() == 1 and r.queue[0].item == "flak")
	await tick()
	check("the panel is on the screen", ui.root.get_rect().encloses(ui.build.panel.get_global_rect()))
	check("Esc closes it", ui.back() and not ui.build.panel.visible and not ui.pointer_free())
	view.slot_near = ""
	if "wrecks" in s: # a wreck on the map: one right click sends the ship
		var c := s.carrier(0)
		s.wrecks.assign([{"id": "a", "name": "Old ferry", "x": c.x + 150.0, "z": c.z + 40.0, "steel": 18.0, "found": 0.4, "known": true}])
		ui.mode = "map"
		above(c.x, c.z, 500)
		await tick()
		var p = ui.project(c.x + 150.0, 4.0, c.z + 40.0)
		await click(p)
		check("a click on a wreck selects the ship", ui.sel.has(c.id))
		ui.select([])
		await click(p, MOUSE_BUTTON_RIGHT)
		check("a right click on a wreck sends the ship", c.order.t in ["move", "go"])
		s.wrecks.clear()
	# from the other screens
	ui.mode = "hangar"
	await tick()
	got.station = ""
	check("all cards of the hangar fit without scrolling", ui.hangar.left.find_children("*", "ScrollContainer", true, false).all(func(c: ScrollContainer) -> bool: return c.get_child(0).get_combined_minimum_size().y <= c.size.y))
	await click(centre(ui.hangar.need))
	check("the missile card leads to the place of the launcher", got.station == "ship" and RefitRules.SLOTS[ui.ship.slot].kind == "mount" and r.slots[ui.ship.slot].state in ["empty", "build"])
	for m in ["ship", "engine"]:
		ui.mode = m
		await tick()
		var small := []
		for c in ui.root.find_children("*", "", true, false):
			if (c is BaseButton or c is UiCard) and c.is_visible_in_tree() and (c.size.y < 40.5 or c.size.x < 40.5):
				small.append("%s %s" % [c.tooltip_text, c.size])
		check("all things to click are large enough: %s %s" % [m, small], small.is_empty())
	ui.setup(sim)


## Replace a thing in one step, and the three settings of the Power screen.
func _replace() -> void:
	var s := war()
	var r: ShipRefit = s.sides[0].refit
	ui.mode = "ship"
	await tick()
	await click(centre(ui.ship.cards.engine))
	var place: UiPlace = ui.ship.place_ui
	check("the old engine offers the large one", place.rows.size() == 1 and place.rows[0].do == "swap" and place.rows[0].item == "big_engine")
	check("it needs an island: " + place.rows[0].why.text, "Fuel island" in place.rows[0].why.text and place.rows[0].card.off)
	for i in s.islands:
		if i.res == "fuel":
			i.owner = 0
	s.sides[0].steel = 60.0
	await tick()
	check("the price is less by the Steel that comes back", int(place.rows[0].cost.steel.text) == int(RefitRules.price("swap", "big_engine", r.slots.engine).steel))
	check("what is better: " + place.rows[0].text.text, place.rows[0].text.text == "Pushes 340 t, not 170 t.")
	await click(centre(place.rows[0].card))
	check("one click replaces it", r.queue.size() == 1 and r.queue[0].do == "swap" and r.queue[0].item == "big_engine")
	check("the panel names the new thing", place.get_child(0).find_children("*", "Label", true, false)[0].text == "Large engine")
	RefitRules.cancel(s, "engine")
	r.slots.fore_star = one("ok", "stores")
	RefitRules.refresh(s)
	ui.ship.open("fore_star")
	await tick()
	place.pick(place.rows.find_custom(func(q: UiPlace.Choice) -> bool: return q.do == "list"))
	await tick()
	check("Replace opens the list", place.listing and place.rows.size() > 3 and place.rows[0].do == "swap" and place.rows[-1].do == "back")
	check("Esc goes back to the thing", ui.back() and not place.listing and place.rows[0].do == "mark" and ui.mode == "ship")
	r.slots.fore_star = one("empty", "")
	r.slots.aft_port = one("ok", "workshop")
	RefitRules.refresh(s)
	ui.ship.open("fore_star")
	await tick()
	var said := place.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check("what is on board stands in one line", "Already on board: Workshop" in said and place.rows.all(func(q: UiPlace.Choice) -> bool: return q.item != "workshop"))
	# power
	var c := s.carrier(0)
	ui.mode = "engine"
	for id: String in UiEngine.PRESETS:
		await tick()
		var to := ui.engine.preset(id)
		move(centre(ui.engine.sets[id]))
		await tick()
		check("the preview shows it: " + id, ui.engine.cols.guns.bar.then == to.guns and ui.engine.cols.engine.bar.then == to.engine)
		await click(centre(ui.engine.sets[id]))
		var now := {}
		for k: String in c.sys:
			now[k] = int(c.sys[k].power)
		check("%s sets all cells: %s" % [id, now], now.engine == to.engine and now.guns == to.guns and now.radar == to.radar and now.repair == to.repair)
		await tick()
		check("and it is marked", ui.engine.sets[id].selected)
	check("no power is lost", ui.engine.preset("fight").values().reduce(func(a: int, b: int) -> int: return a + b) <= c.power_max)
	for k: String in c.sys:
		c.sys[k].power = 1
	RefitRules.refresh(s)
	move(Vector2(5, 400))
	await tick()
	check("free power is said: " + ui.engine.free.text, "free: click a system" in ui.engine.free.text and ui.engine.cols.guns.bar.spare > 0)
	for text: int in [100, 110, 120, 140]:
		UiTheme.k = text / 100.0
		ui._build()
		ui.setup(s)
		ui.mode = "engine"
		await tick()
		check("%d: the power panel is not under the strip" % text, not ui.engine.panel.get_global_rect().intersects(ui.strip.panel.get_global_rect()))
	UiTheme.k = 1.0
	ui._build()
	ui.setup(sim)
	await tick()


## Upgrades, the role of the ship, the posts and another job, on the real rules.
func _upgrades() -> void:
	var s := war()
	var r: ShipRefit = s.sides[0].refit
	full(s)
	for id: String in r.slots:
		r.slots[id].hp = 100.0
		r.slots[id].on = true
	s.sides[0].steel = 100.0
	RefitRules.refresh(s)
	ui.mode = "ship"
	ui.ship.open("star_room")
	await tick()
	var place: UiPlace = ui.ship.place_ui
	check("two upgrades, switch off and remove, nothing else fits", place.rows.size() == 4 and place.rows[0].mark == "shell_shop" and place.have == null)
	await click(centre(place.rows[0].card))
	check("a click orders the upgrade", r.queue.size() == 1 and r.queue[0].do == "mark" and s.sides[0].steel == 85.0)
	check("a lamp shows that it comes", ui.ship.lamps[0].how == "work")
	r.queue[0].done = 0.9999
	for i in 40:
		RefitRules.step(s)
	await tick()
	check("the upgrade is there", r.slots.star_room.mark == "shell_shop" and ui.ship.lamps[0].how == "on" and place.have != null and place.rows.size() == 3)
	await click(centre(place.have.card))
	check("a click on it does nothing", r.queue.is_empty())
	check("the change costs less", place.rows[0].cost.steel.text == "10")
	ui.ship.open("engine")
	ui.ship.key(KEY_ENTER)
	await tick()
	check("the totals show the upgrade", "Race engine 5" in ui.ship.totals.fuel[2].text)
	ui.ship.key(KEY_ENTER)
	check("Enter orders it", r.queue.size() == 1 and r.queue[0].item == "race_engine")
	r.queue.clear()
	r.slots.engine.mark = "race_engine"
	ui.ship.open("bow_gun")
	await tick()
	check("the card says what it makes: " + place.rows[0].makes.text, "Gun ship 3 of 3: full role" in place.rows[0].makes.text)
	s.events.clear()
	r.slots.bow_gun.mark = "twin_gun"
	RefitRules.refresh(s)
	for e in s.events:
		ui.event(e)
	await tick()
	check("the message about the role", ui.toasts.said.keys().any(func(w: String) -> bool: return "gun ship now" in w))
	check("the badge: " + ui.ship.role.text, ui.ship.role.text.begins_with("GUN SHIP"))
	check("Replace says what is lost: " + place.rows[-1].card.tooltip_text, place.rows[-1].do == "swap" and "Twin barrel" in place.rows[-1].card.tooltip_text and "half a gun ship" in place.rows[-1].card.tooltip_text)
	check("the cost of the work: " + UiPlace.during(ui, "engine"), "speed" in UiPlace.during(ui, "engine"))
	r.slots.roof_mount.on = false
	check("a thing that is off costs nothing", UiPlace.during(ui, "roof_mount") == "")
	r.slots.roof_mount.on = true
	await click(centre(ui.ship.badge))
	check("a click on the badge opens the roles", ui.ship.roles.visible)
	await click(centre(ui.ship.badge))
	check("a second click closes them", not ui.ship.roles.visible)
	await click(centre(ui.ship.badge))
	check("Esc closes them too", ui.back() and not ui.ship.roles.visible and ui.mode == "ship")
	r.slots.star_room.mark = ""
	s.sides[0].men = 50.0
	RefitRules.order(s, "star_room", "mark", "dock_shop")
	r.slots.fore_port.hp = 30.0
	r.mend = "fore_port"
	ui.ship.open("star_room")
	await tick()
	var said := place.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check("they repair another thing first: %s" % [said], "They repair the vehicle store first" in said and "It works until they come." in said)
	r.queue.clear()
	r.mend = ""
	r.slots.fore_port.hp = 100.0
	r.slots.star_room.mark = "shell_shop"
	RefitRules.refresh(s)
	r.slots.fore_port.mark = "assembly"
	ui.ship.open("bow_mount")
	await tick()
	check("the limit: no order", place.rows[0].card.off and place.rows[0].small)
	await press("Race engine")
	check("a click on a used upgrade opens its place", ui.ship.slot == "engine")
	# the crew
	ui.mode = "crew"
	await tick()
	var row: UiCrew.Row = ui.crew.groups.engineer.rows[-1]
	check("the first engineer has a post: " + ui.crew.groups.engineer.rows[0].what.text, ui.crew.groups.engineer.rows[0].what.text.begins_with("Runs"))
	var who := row.who
	await click(centre(row))
	check("a click on a person opens the choice", ui.crew.learn.who == who and ui.crew.learn.cards.size() == 4)
	check("the choice is on the screen", ui.root.get_rect().encloses(ui.crew.learn.box.get_global_rect()) and not ui.crew.learn.box.get_global_rect().intersects(ui.strip.panel.get_global_rect()))
	check("Esc closes it", ui.back() and ui.crew.learn.who == 0 and ui.mode == "crew")
	await click(centre(row))
	s.sides[0].men = 5.0
	var old: Person = s.sides[0].crew.people.filter(func(q: Person) -> bool: return q.id == who)[0]
	var was := [old.job, old.skill, old.task]
	var told: String = ui.crew.speeds(old, "gunner")
	var told_repair := int(told.get_slice("→ ", 1)) if told.begins_with("Repair") else roundi(s.carrier(0).hands.repair * 100.0)
	check("the preview changes nothing", was == [old.job, old.skill, old.task])
	await click(centre(ui.crew.learn.cards[0][1]))
	var p: Person = s.sides[0].crew.people.filter(func(q: Person) -> bool: return q.id == who)[0]
	check("the preview of the job was right: %s, %s" % [told, s.carrier(0).hands], told == "" or roundi(s.carrier(0).hands.repair * 100.0) == told_repair)
	check("one click teaches the job", p.job == "gunner" and s.sides[0].men == 4.0 and ui.crew.learn.who == 0)
	ui.crew.key(KEY_S)
	ui.crew.key(KEY_S)
	ui.crew.key(KEY_ENTER)
	check("the keys open the choice", ui.crew.learn.who == ui.crew.groups.engineer.rows[1].who)
	ui.crew.key(KEY_S)
	ui.crew.key(KEY_ENTER)
	check("and choose the job", s.sides[0].men == 3.0 and ui.crew.learn.who == 0)
	for text: int in [90, 100, 110, 120, 130, 140]:
		await _upgrades_fit(text)
	get_window().size = Vector2i(1440, 810)
	UiTheme.k = 1.0
	ui._build()
	ui.setup(sim)
	await tick()


## At 1280x720: the roles and another job are on the screen, and all choices of a place can be seen.
func _upgrades_fit(text: int) -> void:
	get_window().size = Vector2i(1280, 720)
	UiTheme.k = text / 100.0
	ui._build()
	var s := war()
	var r: ShipRefit = s.sides[0].refit
	full(s)
	for id: String in r.slots:
		r.slots[id].hp = 100.0
		r.slots[id].on = true
	for key_: String in ["repair", "radar"]: # power for all equipment
		s.carrier(0).sys[key_].power = 1
	r.slots.star_room.mark = "shell_shop"
	r.slots.engine.mark = "race_engine"
	r.slots.bow_gun.mark = "twin_gun"
	RefitRules.refresh(s)
	ui.mode = "ship"
	await tick()
	var place: UiPlace = ui.ship.place_ui
	for id: String in ["star_room", "engine", "bow_gun", "bow_mount", "fore_port"]:
		ui.ship.open(id)
		await tick()
		var list := place._scroll()
		var view_ := list.get_global_rect()
		var second: Control = place.rows[0].card if place.have and place.have.card.get_index() < place.rows[0].card.get_index() else place.rows[1].card if not place.have else place.have.card
		if text <= 100 or id in ["star_room", "engine", "bow_gun"]:
			check("%d %s: the second upgrade begins on the screen %d %d" % [text, id, second.get_global_rect().position.y, view_.end.y], second.get_global_rect().position.y + T_ROW < view_.end.y)
		if text <= 100:
			check("%d %s: both upgrades fit without scrolling, %d of %d" % [text, id, second.get_global_rect().end.y, view_.end.y], view_.grow(1.0).encloses(second.get_global_rect()))
		for i in place.rows.size():
			place.step(1)
		await tick()
		check("%d %s: the keys bring the last choice on the screen" % [text, id], view_.grow(1.0).encloses(place.rows[-1].card.get_global_rect()))
		place.leave_list()
	await click(centre(ui.ship.badge))
	await tick()
	var box: Rect2 = ui.ship.roles.box.get_global_rect()
	check("%d: the roles are on the screen and not over the strip %s" % [text, box], ui.root.get_rect().encloses(box) and not box.intersects(ui.strip.panel.get_global_rect()))
	ui.mode = "crew"
	await tick()
	check("%d: another station closes the roles" % text, not ui.ship.roles.visible)
	for job: String in ["engineer", "gunner", "soldier"]:
		ui.crew.learn.open(ui.crew.groups[job].rows[0].who, ui.crew.groups[job].rows[0])
		await tick()
		box = ui.crew.learn.box.get_global_rect()
		check("%d: another job for the %s is on the screen %s" % [text, job, box], ui.root.get_rect().encloses(box) and not box.intersects(ui.strip.panel.get_global_rect()))
		ui.crew.learn.close()


## People in the water: the mark on the map at each text size, its button and the right click.
func _swim() -> void:
	for size_: Vector2i in [Vector2i(1280, 720), Vector2i(1440, 810)]:
		for text: int in [90, 100, 140]:
			get_window().size = size_
			UiTheme.k = text / 100.0
			ui._build()
			var s := war()
			var c := s.carrier(0)
			var boat := s.add_unit("gunboat", 0, c.x, c.z + 60.0, 0.0)
			s.order(s.own_units[0].filter(func(u: Ent) -> bool: return u.type == "gunboat"), {"t": "hold"}) # so nobody goes alone
			var men: Array = s.sides[0].crew.people.filter(func(p: Person) -> bool: return p.unit == 0 and p.job in ["pilot", "soldier"])
			var plane := s.add_unit("scout", 0, c.x + 330.0, c.z + 40.0, 0.0)
			men[0].unit = plane.id
			men[1].unit = plane.id
			Combat.kill(s, plane)
			for i in 15: s.step()
			var name := "%s text %d" % [size_, text]
			if s.rafts.is_empty():
				check("two people swim: " + name, false)
				continue
			var raft: Dictionary = s.rafts[0]
			ui.mode = "map"
			ui.select([])
			above(c.x + 160.0, c.z, 620)
			await tick()
			var m: UiSwimmers.Mark = ui.swim.marks[raft.id]
			var r := m.plate.get_global_rect()
			check("the mark says who, how long and who can come: %s, %s" % [name, m.state.text], men[0].name in m.names.text and men[1].name in m.names.text and m.left.text.ends_with(" s") and " s away" in m.state.text)
			check("the plate is on the screen and covers nothing: " + name, ui.root.get_global_rect().encloses(r) and not r.intersects(ui.strip.panel.get_global_rect()) and ui.tray.cards.values().all(func(q: Array) -> bool: return not q[0].visible or not r.intersects(q[0].get_global_rect())) and not r.intersects(centre_rect(m.dot)))
			check("the first time the button is there, large enough: " + name, m.btn.visible and m.btn.size.y >= 40.5 and m.btn.icon == null)
			await click(centre(m.dot))
			check("a click on the mark closes it: " + name, not m.btn.visible)
			await click(centre(m.dot))
			check("and opens it: " + name, m.btn.visible)
			got.pan = Vector2.ZERO
			var g := InputEventPanGesture.new()
			g.position = centre(m.dot)
			g.delta = Vector2(1, 2)
			send(g)
			check("two fingers on the mark move the map: " + name, got.pan.length() > 30.0)
			await click(centre(m.btn))
			var sent: Array = s.own_units[0].filter(func(u: Ent) -> bool: return u.order.get("swim", 0) == raft.id)
			check("the button sends one: " + name, sent.size() == 1 and not m.btn.visible)
			s.order(sent, {"t": "hold"})
			ui.select([boat.id])
			await tick()
			await click(centre(m.dot), MOUSE_BUTTON_RIGHT)
			check("a right click sends the selected boat: " + name, boat.order.get("swim", 0) == raft.id)
			s.order([boat], {"t": "hold"})
			ui.open_island("cinder")
			await tick()
			check("the plate is clear of the island card: " + name, not m.plate.visible or not m.plate.get_global_rect().intersects(ui.side.panel.get_global_rect()))
			ui.isle = ""
	get_window().size = Vector2i(1440, 810)
	UiTheme.k = 1.0
	ui._build()
	ui.setup(sim)
	ui.mode = "map"
	await tick()


func centre_rect(c: Control) -> Rect2:
	return Rect2(centre(c) - Vector2(2, 2), Vector2(4, 4))


func key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = down
		send(e)
	await tick()


## The key page, and the card that H shows.
func _keys() -> void:
	ui.mode = "pause"
	ui.menu.open("keys")
	await tick()
	await click(centre(ui.menu._keycaps.home))
	await key(KEY_R)
	check("a used key is shown as a conflict", Keys.key("home") == KEY_B and "Cruise missile" in ui.menu._note.text)
	await key(KEY_ESCAPE)
	check("Esc stops the change", ui.menu.listen == "" and ui.menu.page == "keys")
	await click(centre(ui.menu._keycaps.home))
	await key(KEY_J)
	check("a key changes", Keys.key("home") == KEY_J and Keys.action(KEY_J) == "home" and Keys.action(KEY_B) == "")
	check("hints and goals show the new key", Keys.fill("{home}") == "J" and ui.menu._keycaps.home.text == "J")
	await click(centre(ui.menu._keycaps.home))
	await key(KEY_R)
	await key(KEY_R)
	check("a second press swaps the two", Keys.key("home") == KEY_R and Keys.key("missile") == KEY_J)
	var s := UiSettings.new()
	Keys.own.clear()
	s.load_file()
	check("the keys are saved", Keys.key("home") == KEY_R and Keys.key("missile") == KEY_J)
	Keys.own["home"] = KEY_V
	check("the choice of the player comes before a standard key", Keys.action(KEY_V) == "home")
	await press("Reset all keys")
	s.load_file()
	check("reset brings the standard keys back", Keys.own.is_empty() and Keys.key("home") == KEY_B)
	check("no two actions share a key", Keys.actions().all(func(a): return Keys.clash(a) == ""))
	for id in Keys.PAGES:
		for r in Keys.PAGES[id][1] + Keys.HINTS.get(id, []):
			if "{" in Keys.fill(r[0]): check("a hint names an unknown action " + r[0], false)
	for q in ui.goals.steps:
		for k: String in q:
			if q[k] is String and "{" in Keys.fill(q[k]): check("a goal names an unknown action " + q[k], false)
	for m in ["helm", "map", "hangar", "engine", "weapons", "vehicles", "crew"]:
		ui.mode = m
		ui.show_keys(true)
		await tick()
		var r: Rect2 = ui.keycard.panel.get_global_rect()
		check("the key card is on the screen: " + m, ui.keycard.visible and ui.root.get_rect().encloses(r) and not r.intersects(ui.strip.panel.get_global_rect()))
		ui.show_keys(false)
		check("the goal shows one time: " + m, ui.top.goal.visible != ui.top.under_goal.visible)
	check("the key card closes", not ui.keycard.visible)
	await click(centre(ui.strip.help))
	check("the last cell of the strip opens it", ui.keys_on and ui.keycard.visible)
	await click(centre(ui.strip.help))


## Icons do not cover each other, and each one can still be clicked.
func _groups() -> void:
	ui.mode = "map"
	ui.select([])
	above(744, 848, 700)
	await tick()
	var all: Array = ui.map.marks + ui.map.blocks
	var worst := 0.0
	for i in all.size():
		for j in i:
			var over: Vector2 = all[i].half + all[j].half - (all[i].p - all[j].p).abs()
			worst = maxf(worst, minf(over.x, over.y))
	check("no icon covers another, worst %.1f" % worst, worst < 4.0)
	for m in ui.map.marks.duplicate():
		if m.e.side == 0 and m.list.size() > 1:
			var want: int = m.list.size()
			await click(m.p)
			check("a click on a group of %d selects it" % want, ui.sel.size() == want)
	ui.select([])


## All things to click must have 36 real pixels at 1280x720, that is 40.5 here.
func _sizes() -> void:
	for mode in ["map", "hangar", "engine", "pause", "keys"]:
		ui.mode = mode if mode != "keys" else "pause"
		if mode == "keys": ui.menu.open("keys")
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


func press_in(at_: Node, words: String) -> void:
	for c in at_.find_children("*", "Button", true, false):
		if c.text == words:
			await click(centre(c))
			return
	check("found the button " + words, false)


## Clicks the thing with these words on it.
func press(words: String) -> void:
	for c in ui.root.find_children("*", "", true, false):
		if (c is Button or c is Label) and c.text == words and c.is_visible_in_tree():
			await click(centre(c))
			return
	check("found the button " + words, false)
