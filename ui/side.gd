class_name UiSide
extends Control
## The one card at the right of the map: the selected units, or the island that the player clicked. Never both.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const WIDE := 344.0

var ui: Ui
var panel: PanelContainer
var box: VBoxContainer
var live: Array[Callable] = [] ## each one refreshes a part of the card
var _key := ""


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
	if key != _key:
		_key = key
		_fill()
	for f in live:
		f.call()


func _fill() -> void:
	live.clear()
	K.clear(panel)
	panel.visible = _key != ""
	if _key == "":
		return
	box = K.col(10)
	panel.add_child(box)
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
		var l := K.label("", 16, T.MUTED)
		box.add_child(l)
		live.append(func(): K.put(l, "Needs a supply depot. " + makes if not ui.sim.has_pump(i) else "%s. %s" % [makes, UiSupplies.boat_words(ui, i)]))
	else:
		box.add_child(K.label(makes, 16, T.MUTED))
		_guns(i)
	var rule := Traits.of(i.id)
	if rule.name != "":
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
	h.add_child(K.gap(0, 5))
	h.add_child(K.wrap(", ".join(words) if words.size() else "Send a scout to see its guns" if i.known == null else "No guns", 16, T.TEXT))
	box.add_child(h)


func _builds(i: Object) -> void:
	var have := {}
	for b in _buildings(i):
		if not have.has(b.type):
			have[b.type] = []
		have[b.type].append(b)
	var list := K.col(6)
	box.add_child(list)
	for t in ["pump", "factory", "tower", "flak", "trench", "house"]:
		if not Rules.BUILDINGS.has(t):
			continue
		var d: Dictionary = Rules.BUILDINGS[t]
		var l: Array = have.get(t, [])
		var once: bool = t in ["pump", "factory"] and l.size() > 0
		var work: Ent = null
		for b: Ent in l:
			if b.prog < 1:
				work = b
		var first: bool = t == "pump" and not once
		var name := K.label(d.name, 17, T.ON_ORANGE if first else T.TEXT, "bold")
		var right: Control
		var cost: Label = null
		if once and not work:
			right = K.row(6, [K.label("Built", 16, T.MUTED), K.icon("check", 16, T.GOOD)])
		else:
			cost = K.label("%d" % int(d.steel), 18, T.TEXT, "num")
			right = K.row(5, [cost, K.icon("steel", 16, T.ON_ORANGE if first else T.ORANGE_HI)])
			var men := int(d.get("men", 0.0))
			if men > 0:
				var people := K.label("%d" % men, 18, T.TEXT, "num")
				right.add_child(people)
				right.add_child(K.icon("men", 16, T.GOOD))
				live.append(func(): K.tint(people, T.DANGER if ui.me().men < men else T.TEXT))
			if l.size() and not once:
				right.add_child(K.label("%d here" % l.size(), 16, T.MUTED, "cond"))
				right.move_child(right.get_child(-1), 0)
		var c := UiCard.make(K.row(10, [K.icon(t, 24, T.ON_ORANGE if first else T.TEXT), K.grow(K.col(-2, [name, K.label(_does(i, t), 15, T.ON_ORANGE if first else T.MUTED)])), right]), Callable(), Vector2(12, 6))
		c.tooltip_text = d.text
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
		list.add_child(c)
		if work:
			var b := UiBar.make(5, T.TEAL)
			list.add_child(b)
			live.append(func(): b.put(work.prog))
		if t == "factory" and once and not work and l[0].side == 0:
			list.add_child(_factory(l[0]))


## What a building does, in a few words.
func _does(i: Object, t: String) -> String:
	match t:
		"pump":
			return "%d %s each minute, by boat" % [roundi(SupplyRules.PUMP[i.res]), SupplyRules.NAMES[i.res]]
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
