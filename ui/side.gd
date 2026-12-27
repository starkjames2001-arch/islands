class_name UiSide
extends Control
## The one card at the right of the map: the selected units, or the island that the player clicked. Never both.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const WIDE := 344.0

var ui: Ui
var panel: PanelContainer
var box: VBoxContainer
var scroll: ScrollContainer
var live: Array[Callable] = [] ## each one refreshes a part of the card
var _key := ""
var _tip := Callable() ## while the pointer is on a job or a building: gives [text, color] for the line under the jobs


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = K.panel(Vector2(16, 14), T.PANEL_CARD)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	panel.grow_horizontal = GROW_DIRECTION_BEGIN
	panel.hide()
	place()


func place() -> void:
	panel.custom_minimum_size.x = WIDE * maxf(1, 1 + (T.k - 1) * 0.7)
	panel.offset_right = -T.EDGE
	panel.offset_left = -T.EDGE
	panel.offset_top = T.u(T.TOP) + 12
	panel.offset_bottom = panel.offset_top
	fit()


## The card ends above the stations. With large text its content scrolls.
func fit() -> void:
	if ui == null or not is_instance_valid(scroll):
		return
	var room := size.y - panel.offset_top - ui.strip.height() - T.EDGE - 40.0
	var need := box.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = minf(need, maxf(160.0, room))
	if panel.size.y != panel.get_combined_minimum_size().y:
		panel.reset_size()


func refresh() -> void:
	var key := ""
	if ui.sel.size():
		key = "u" + ",".join(ui.selected().map(func(u): return "%d%s%s%d" % [u.id, u.kit, u.squad, int(ui.aboard.has(u.id))]))
	elif ui.isle != "":
		var i: Object = ui.sim.island(ui.isle)
		key = "i%s%s" % [i.id, i.known]
		for b in _buildings(i):
			key += "%d.%d;" % [b.id, int(b.prog >= 1)]
			key += str(b.queue.size())
		if i.known == 0:
			key += "%s%s" % [i.job, i.job_t > 0.0]
		else:
			key += i.known_job
	if key != _key:
		_key = key
		_fill()
	for f in live:
		f.call()
	fit()


func _fill() -> void:
	live.clear()
	_tip = Callable()
	K.clear(panel)
	panel.visible = _key != ""
	if _key == "":
		return
	box = K.col(10)
	scroll = K.scroll(box)
	panel.add_child(scroll)
	if ui.sel.size():
		_units()
	else:
		_island()
	place.call_deferred()


func _head(icon: String, title: String, sub: Label, color := T.TEXT) -> void:
	var x := K.button("", "close", "FlatButton", func(): ui.select([]))
	x.icon = UiIcons.tex("close", 14)
	x.tooltip_text = "Close (Esc)"
	x.size_flags_vertical = SIZE_SHRINK_BEGIN
	box.add_child(K.row(12, [K.icon(icon, 32, color), K.grow(K.col(-2, [K.label(title, 24, T.TEXT, "title"), sub])), x]))


# ---------- units ----------
func _units() -> void:
	var l := ui.selected()
	var types := {}
	var kits := {}
	for u in l:
		types[u.type] = types.get(u.type, 0) + 1
		kits[UiIcons.of(u)] = true
	var one := l.size() == 1
	var type: String = l[0].type
	var title := Ui.title(l[0]) if one else Ui.count(Ui.title(l[0]) if kits.size() == 1 else Rules.UNITS[type].name, l.size()) if types.size() == 1 else "%d units" % l.size()
	var sub := K.label("", 16, T.MUTED)
	_head(UiIcons.of(l[0]) if types.size() == 1 else "units", title, sub, T.ORANGE_HI)
	var u0 := l[0]
	if one:
		live.append(func(): K.put(sub, status(u0)))
		_one(u0)
	else:
		var parts := []
		for t in types:
			parts.append("%d %s" % [types[t], Ui.many(Rules.UNITS[t].name.to_lower(), types[t])])
		sub.text = ", ".join(parts) if types.size() > 1 else "Click one to select only this one"
		var rows := K.col(4)
		for u in l.slice(0, 7 if T.k < 1.2 else 5):
			rows.add_child(_row(u))
		if l.size() > rows.get_child_count():
			rows.add_child(K.label("and %d more" % (l.size() - rows.get_child_count()), 16, T.MUTED))
		box.add_child(rows)
	_actions(l, types)


func _row(u: Ent) -> Control:
	var bar := UiBar.make(5)
	bar.custom_minimum_size.x = 56
	bar.size_flags_horizontal = SIZE_SHRINK_END
	var s := K.label("", 16, T.MUTED, "text")
	s.clip_text = true
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var c := UiCard.make(K.row(10, [K.icon(UiIcons.of(u), 20), K.grow(s), bar]), func(): ui.select([u.id]), Vector2(10, 4))
	live.append(func():
		K.put(s, "%s%s" % [status(u), ", " + kit_name(u).to_lower() if kit_name(u) != "" else ""])
		bar.put(u.hp / u.hp_max, K.hp_color(u.hp / u.hp_max)))
	return c


func _one(u: Ent) -> void:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 7)
	box.add_child(g)
	if u.type == "soldiers":
		_meter(g, "People", func(): return [u.hp / u.hp_max, "%d of %d" % [InfantryRules.people(u), InfantryRules.TEAM]], true)
	else:
		_meter(g, "Hull", func(): return [u.hp / u.hp_max, "%d%%" % ceili(100 * u.hp / u.hp_max)], true)
	var d := Ui.spec(u)
	if d.get("air", 0.0) > 1:
		_meter(g, "Fuel", func(): return [u.air / d.air, "%d s" % int(u.air)])
	if d.get("ammo", 0.0) > 0:
		_meter(g, {"bomb": "Bombs", "torpedo": "Torpedo"}.get(u.kit, "Rockets"), func(): return [u.ammo / d.ammo, "%d of %d" % [int(u.ammo), int(d.ammo)]])
	if u.type == "barge":
		_meter(g, "Load", func(): return [u.load / d.cap, "%d" % int(u.load)])
	if u.type == "carrier":
		_meter(g, "Missiles", func(): return [u.missiles / float(Rules.MISSILES), "%d of %d" % [u.missiles, Rules.MISSILES]])
	var kit := kit_name(u)
	if kit != "":
		box.add_child(K.wrap("%s. %s" % [kit, d.text], 16))
	elif u.type != "carrier":
		box.add_child(K.wrap(d.get("text", ""), 16))


func _meter(g: GridContainer, name: String, read: Callable, health := false) -> void:
	var b := UiBar.make(6, T.TEAL)
	var v := K.label("", 17, T.TEXT, "num")
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.custom_minimum_size.x = T.u(46)
	g.add_child(K.label(name, 16, T.MUTED))
	g.add_child(b)
	g.add_child(v)
	live.append(func():
		var r: Array = read.call()
		b.put(r[0], K.hp_color(r[0]) if health else T.TEAL)
		K.put(v, r[1]))


func _actions(l: Array[Ent], types: Dictionary) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	box.add_child(g)
	var add := func(text: String, icon: String, act: Callable, main := false) -> Button:
		var b: Button = K.grow(K.button(text, icon, "MainButton" if main else "", act))
		g.add_child(b)
		return b
	if types.size() == 1 and types.has("carrier"):
		var c := l[0]
		add.call("Take the helm", "helm", func(): ui.station.emit("helm"), true)
		var b: Button = add.call("Missile", "missile", ui.arm_missile)
		b.tooltip_text = Keys.fill("Then click an enemy ({missile})")
		add.call("Stop", "stop", func(): ui.order_all({"t": "hold"}))
		return
	if types.size() == 1 and types.has("barge"):
		return # it works alone
	if l.size() == 1 and l[0].type != "lifter":
		add.call("Lead" if l[0].type == "soldiers" else "Drive" if Rules.UNITS[l[0].type].get("air", 0.0) == 0 else "Fly", "vehicles", func(): ui.used["drive"] = true; ui.drive.emit(l[0]), true)
	if types.size() == 1 and types.has("scout"):
		add.call("Find islands", "look", func(): ui.order_all({"t": "patrol"}))
	if types.size() == 1 and types.has("striker"):
		add.call("Guard ship", "shield", func(): ui.order_all({"t": "guard"}))
	var ground := true
	var out := 0
	var squad := l[0].squad
	for u in l:
		ground = ground and Squads.fits(u)
		out += int(not ui.aboard.has(u.id))
		if u.squad != squad:
			squad = ""
	var squads = ui.sim.get("squads")
	if l.size() > 1 and ground and squads:
		if squad != "":
			add.call("End squad", "squad", func():
				squads.dissolve(squads.find(squad))
				ui.result(""))
		else:
			add.call("Make squad", "squad", func(): ui.result(squads.make(l), "ready"))
	if out:
		add.call("Return", "home", ui.come_back)
		if ground:
			add.call("Stop", "stop", func(): ui.order_all({"t": "hold"}))
	else: # there is no launch step: the next right click on the map sends them
		box.add_child(K.wrap("On board. Right click a place on the map to send %s." % ("it" if l.size() == 1 else "them"), 16, T.TEXT))
	if g.get_child_count() == 0:
		g.queue_free()


static func kit_name(u: Ent) -> String:
	return Rules.KITS.get(u.type, {}).get(u.kit, {}).get("name", "")


func status(u: Ent) -> String:
	if u.type == "carrier":
		return "%d knots" % roundi(absf(u.sp) * 2)
	var d := Ui.spec(u)
	var o: String = u.order.get("t", "idle")
	if ui.aboard.has(u.id) and not u.deck:
		return "On board"
	if u.ph in ["stop", "park"]:
		return "Landed"
	if u.ph != "":
		return "Takes off"
	if u.deck:
		if u.air < d.get("air", 0.0) * 0.95:
			return "Gets fuel"
		if u.ammo < d.get("ammo", 0.0) - 0.01:
			return "Loads weapons"
		return "Ready on deck" if o in ["idle", "board"] else "Waits for the runway"
	if u.back or o == "board":
		return "Comes back"
	if u.hand != null:
		return "You control it"
	var words := {"move": "Moves", "go": "Moves", "hold": "Holds its place", "attack": "Attacks", "patrol": "Finds islands", "guard": "Guards the ship", "drop": "Carries a unit", "fetch": "Picks up a unit"}
	if u.type == "barge":
		return "Brings %d %s, %d s" % [int(u.load), SupplyRules.NAMES[u.cargo], int(SupplyRules.arrives(ui.sim, u))] if u.task == "home" and u.load >= 1.0 else "Loads at %s" % ui.sim.island(u.task_isle).name if u.task_isle != "" else "Works alone"
	if o == "escort":
		return "Protects the boat of %s" % ui.sim.island(u.order.island).name
	return words.get(o, "Waits") if u.squad == "" else "Squad %s" % u.squad


# ---------- island ----------
func _buildings(i: Object) -> Array[Ent]:
	var out: Array[Ent] = []
	for b: Ent in ui.sim.buildings:
		if b.island == i.id and b.known:
			out.append(b)
	return out


func _island() -> void:
	var i: Object = ui.sim.island(ui.isle)
	var ours: bool = i.known == 0
	var who := "Ours" if ours else "Held by the enemy" if i.known == 1 else "Not seen yet" if i.known == null else "Free"
	var sub := K.label(who, 16, T.side_color(i.known).lightened(0.15) if i.known != null else T.MUTED, "medium")
	_head(i.res, i.name, sub, T.TEXT)
	var makes: String = {"fuel": "Makes Fuel", "steel": "Makes Steel", "men": "People join you here"}[i.res]
	if ours:
		var l := K.wrap("", 16, T.TEXT)
		box.add_child(l)
		live.append(func(): K.put(l, "%s, but it needs a supply depot." % makes if not ui.sim.has_pump(i) else UiSupplies.gives(ui, i)))
		if ui.sim.has_pump(i):
			_jobs(i)
	else:
		box.add_child(K.label(makes, 16, T.MUTED))
		_guns(i)
		if i.known == 1 and i.known_job in ["hold", "port"]:
			var words: String = "Stronghold: 6 guns work, buildings are harder to destroy, and you need twice the time to take it." if i.known_job == "hold" else "Port: their boats unload here. Take it and get up to 20 Steel and 20 Fuel."
			box.add_child(K.row(10, [K.icon(UiSupplies.JOB_ICON[i.known_job], 20, T.ENEMY.lightened(0.2)), K.wrap(words, 16, T.TEXT)]))
	var rule := Traits.of(i.id)
	if rule.name != "" and ours and T.k > 1.2: # large text: only the name, or the card gets too high
		var small := K.row(8, [K.icon("nature", 16, T.TEAL), K.label(rule.name, 16, T.MUTED)])
		small.mouse_filter = MOUSE_FILTER_STOP
		small.tooltip_text = rule.text
		box.add_child(small)
	elif rule.name != "":
		box.add_child(K.row(10, [K.icon("nature", 20, T.TEAL), K.grow(K.col(0, [K.label(rule.name, 16, T.TEXT, "bold"), K.wrap(rule.text, 16)]))]))
	var cap := UiBar.make(7, T.ORANGE)
	var cap_text := K.label("", 16, T.TEXT, "medium")
	var cap_box := K.col(5, [cap_text, cap])
	box.add_child(cap_box)
	live.append(func():
		var on: bool = i.cap > 0.01 and i.cap < 1
		if cap_box.visible != on:
			cap_box.visible = on
			place.call_deferred()
		if on:
			var we: bool = i.cap_side == 0
			K.put(cap_text, "%s %d%%" % ["Your units take it:" if we else "The enemy takes it:", int(i.cap * 100)])
			cap.put(i.cap, T.ORANGE if we else T.ENEMY))
	var prize = i.get("prize")
	if prize is Dictionary and prize.size() and not ours and not ui.me().prizes.has(prize.key):
		var p := [prize.name, prize.text]
		box.add_child(K.row(10, [K.icon("star", 20, Color("e8c25a")), K.grow(K.col(0, [K.label("Prize: " + p[0], 16, Color("f2dc94"), "bold"), K.wrap(p[1], 16)]))]))
	if ours:
		_builds(i)
	else:
		var b := K.button("Send units", "take", "MainButton", func(): ui.send_tanks(i))
		b.custom_minimum_size.y = T.u(52)
		live.append(func():
			var free := ui.free_tanks()
			K.put(b, "Send " + Ui.force(free) if free.size() else "Send units: none are free"))
		box.add_child(b)
		box.add_child(K.button("Scout it", "scout", "", func(): ui.scout_it(i)))


func _guns(i: Object) -> void:
	var n := {}
	for b in _buildings(i):
		n[b.type] = n.get(b.type, 0) + 1
	var h := K.row(3)
	var s := ui.map.shields(i)
	for k in 3:
		h.add_child(K.icon("shield", 16, Color("e8c25a") if k < s else T.LINE))
	var words := []
	for t in ["tower", "flak", "trench", "pump", "factory", "house"]:
		if n.has(t):
			words.append("%d %s%s" % [n[t], Rules.BUILDINGS[t].name.to_lower(), ("es" if t == "trench" else "s") if n[t] > 1 else ""])
	if i.silent.size() > 0 and words.size():
		words.append("%d guns silent" % i.silent.size() if i.silent.size() > 1 else "1 gun silent")
	h.add_child(K.gap(0, 5))
	h.add_child(K.wrap(", ".join(words) if words.size() else "Send a scout to see its guns" if i.known == null else "No guns", 16, T.TEXT))
	box.add_child(h)


## The job of the island: three buttons, and one line that says what the job, or the thing under the pointer, does.
func _jobs(i: Object) -> void:
	var h := K.row(6, [K.label("Job", 16, T.MUTED)])
	for job in IsleRoles.LIST:
		var name := K.label(IsleRoles.NAMES[job], 16, T.TEXT, "bold" if i.job == job else "medium")
		var c: UiCard = UiCard.make(K.row(5, [K.icon(UiSupplies.JOB_ICON[job], 15), name]), func(): _take_job(i, job), Vector2(7, 4))
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		c.custom_minimum_size.y = T.u(T.BTN)
		c.selected = i.job == job
		c.tooltip_text = IsleRoles.TEXT[job]
		_explain(c, func(): return _job_words(i, job))
		h.add_child(c)
	var tip := K.wrap("", 16)
	tip.custom_minimum_size.y = T.fs(16) * 3.65 # three lines, so that nothing jumps under the pointer
	var bar := UiBar.make(6, T.TEAL)
	bar.visible = i.job_t > 0.0
	var undo := K.button("Undo", "", "", func():
		ui.result(IsleRoles.undo(ui.sim, 0, i)))
	undo.tooltip_text = "The old job comes back at once, with the Steel"
	undo.custom_minimum_size.y = T.u(T.BTN)
	box.add_child(K.col(5, [h, bar, K.row(6, [K.grow(tip), undo])]))
	live.append(func():
		undo.visible = IsleRoles.can_undo(i)
		bar.put(1.0 - i.job_t / IsleRoles.TIME)
		var now: Array = _tip.call() if _tip.is_valid() else _now(i)
		K.put(tip, now[0])
		K.tint(tip, now[1]))
	var guard := K.button("Protect its boat", "shield", "", func(): ui.result(IsleRoles.protect(ui.sim, 0, i)))
	guard.custom_minimum_size.y = T.u(T.BTN)
	box.add_child(guard)
	live.append(func():
		var show: bool = IsleRoles.active(ui.sim, i) != "port" and i.cap < 0.01 # the bar of the capture needs the room
		if guard.visible != show:
			guard.visible = show
			place.call_deferred()
		var there := IsleRoles.guard_of(ui.sim, i) != null
		guard.disabled = there
		K.put(guard, "A gunboat protects its boat" if there else "Protect its boat" if IsleRoles.free_gunboats(ui.sim, 0).size() else "Protect its boat: no gunboat is free"))


func _take_job(i: Object, job: String) -> void:
	if i.job != job:
		ui.result(ui.sim.set_job(0, i, job))


## While the pointer is on this card, the line under the jobs says what it does.
func _explain(c: UiCard, words: Callable) -> void:
	c.mouse_entered.connect(func():
		_tip = words
		for f in live:
			f.call())
	c.mouse_exited.connect(func():
		if _tip == words:
			_tip = Callable())


## The guns now, or the change that runs.
func _now(i: Object) -> Array:
	if i.job_t > 0.0:
		return ["%s is ready in %d s. The island makes nothing until then." % [IsleRoles.NAMES[i.job], ceili(i.job_t)], T.TEXT]
	var most := IsleRoles.limit(ui.sim, i)
	var n: int = IsleRoles.guns(i)
	if n > most:
		return ["Guns: %d of %d work, the others are silent.%s" % [most, n, " A Stronghold uses 6." if most < 6 else ""], T.ORANGE_HI]
	var more := " Room for %d more." % (most - n) if n < most else " That is all for this job." if most < 6 else ""
	return [("No guns." if n == 0 else "1 gun works." if n == 1 else "%d guns work." % n) + more, T.MUTED]


## What changes with another job, before the player pays: "17 → 8 Steel a minute. Guns 3 → 6. No goods for 45 s."
func _job_words(i: Object, job: String) -> Array:
	if i.job == job:
		return _now(i) if i.job_t > 0.0 else [IsleRoles.TEXT[job], T.TEXT]
	var why := IsleRoles.why_not(ui.sim, 0, i, job)
	if why != "" and not why.contains("short"):
		return [why, T.ORANGE_HI]
	var was: float = SupplyRules.brings(ui.sim, i)
	var then := IsleRoles.after(ui.sim, i, job)
	var words := "%d → %d %s a minute." % [roundi(was), roundi(then.goods), SupplyRules.NAMES[i.res]]
	if job == "port":
		words += " %s %s." % [{0: "No boat unloads", 1: "1 boat unloads"}.get(then.boats, "%d boats unload" % then.boats), "here" if then.others < 0.5 else "here: +%d" % roundi(then.others)]
	var most := IsleRoles.limit(ui.sim, i)
	if most != IsleRoles.GUNS[job]:
		words += " Guns %d → %d." % [most, IsleRoles.GUNS[job]]
	if job == "hold":
		words += " 25% less damage, 2 times as long to take."
	if IsleRoles.PRICE[job] > 0.0:
		words += " %d Steel." % int(IsleRoles.PRICE[job]) if why == "" else " " + why
	return [words + " No goods for %d s." % int(IsleRoles.TIME), T.TEXT if why == "" else T.ORANGE_HI]


## Two columns. The line under the jobs says what the building under the pointer does.
func _builds(i: Object) -> void:
	var have := {}
	for b in _buildings(i):
		if not have.has(b.type):
			have[b.type] = []
		have[b.type].append(b)
	var list := K.col(6)
	box.add_child(list)
	var pair: HBoxContainer
	for t in ["pump", "factory", "tower", "flak", "trench", "house"]:
		var d: Dictionary = Rules.BUILDINGS[t]
		var l: Array = have.get(t, [])
		var once: bool = t in ["pump", "factory"] and l.size() > 0
		var work: Ent = null
		for b: Ent in l:
			if b.prog < 1:
				work = b
		var first: bool = t == "pump" and not once
		var name := K.label(d.name, 16, T.ON_ORANGE if first else T.TEXT, "bold")
		var low := K.row(4)
		var cost: Label = null
		if once and not work:
			low.add_child(K.icon("check", 14, T.GOOD))
			low.add_child(K.label("Built", 16, T.MUTED, "cond"))
		else:
			cost = K.label("%d" % int(d.steel), 17, T.TEXT, "num")
			low.add_child(cost)
			low.add_child(K.icon("steel", 14, T.ON_ORANGE if first else T.ORANGE_HI))
			var men := int(d.get("men", 0.0))
			if men > 0:
				var people := K.label("%d" % men, 17, T.TEXT, "num")
				low.add_child(people)
				low.add_child(K.icon("men", 14, T.GOOD))
				live.append(func(): K.tint(people, T.DANGER if ui.me().men < men else T.TEXT))
			if work:
				var b := UiBar.make(5, T.TEAL)
				low.add_child(b)
				live.append(func(): b.put(work.prog))
			elif l.size():
				low.add_child(K.label("%d here" % l.size(), 16, T.MUTED, "cond"))
		var c := UiCard.make(K.row(8, [K.icon(t, 22, T.ON_ORANGE if first else T.TEXT), K.grow(K.col(-3, [name, low]))]), Callable(), Vector2(9, 4))
		c.size_flags_horizontal = SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = 1.0
		c.tooltip_text = "%s. %s" % [_does(i, t), d.text]
		_explain(c, func(): return ["%s: %s." % [d.name, _does(i, t)], T.TEXT])
		if first:
			c.tab = true
			c.selected = true
		if once and not work:
			c.off = true
		else:
			c.pressed.connect(func(_s): ui.placer.start(i, t))
			live.append(func():
				c.selected = first or ui.placer.type == t)
			live.append(func(): K.tint(cost, (Color("7a1f10") if first else T.DANGER) if ui.me().steel < d.steel else T.ON_ORANGE if first else T.TEXT))
		if pair == null or pair.get_child_count() == 2:
			pair = K.row(6)
			list.add_child(pair)
		pair.add_child(c)
		if t == "factory" and once and not work and l[0].side == 0:
			list.add_child(_factory(l[0]))


## What a building does, in a few words.
func _does(i: Object, t: String) -> String:
	match t:
		"pump":
			return "Up to %d %s each minute, by boat" % [roundi(SupplyRules.PUMP[i.res]), SupplyRules.NAMES[i.res]]
		"factory":
			return "Builds tanks, soldiers, boats"
		"tower":
			return "Hits ships, tanks, planes"
		"flak":
			return "Hits missiles and planes"
		"trench":
			return "Cover for soldiers and tanks"
	return "%d Manpower each minute" % int(SiteRules.HOUSE_MEN)


func _factory(f: Ent) -> Control:
	var h := K.row(6)
	for t in ["tank", "soldiers", "gunboat"]:
		var d: Dictionary = Rules.UNITS[t]
		var n := 0
		for q in f.queue:
			n += int(q.type == t)
		var name := K.label(d.name, 16, T.TEXT, "cond")
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var top := K.row(4, [K.grow(K.gap()), K.icon(t, 22), K.label("+%d" % n if n else "", 16, T.TEAL, "num"), K.grow(K.gap())])
		var c: UiCard = K.grow(UiCard.make(K.col(0, [top, name]), func(): ui.result(ui.sim.train(f, t), "click"), Vector2(4, 5)))
		c.tooltip_text = "%s: %d Steel, %d Manpower, %d Fuel" % [d.name, int(d.steel), int(d.men), int(d.fuel)]
		h.add_child(c)
	var box2 := K.col(5, [h])
	if f.queue.size():
		var b := UiBar.make(5, T.TEAL)
		box2.add_child(b)
		live.append(func(): b.put(1.0 - f.queue[0].left / Rules.UNITS[f.queue[0].type].time if f.queue.size() else 0.0))
	return box2
