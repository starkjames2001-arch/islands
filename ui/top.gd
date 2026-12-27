class_name UiTop
extends Control
## The thin line at the top: goods, goal, time and speed. Under it one red line when there is danger.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")

const PANELS := ["engine", "crew", "ship"] ## stations with panels right under the top line
const NEWS := 12.0 ## seconds in which the reason of a new goal stands on the plate

var ui: Ui
var bar: PanelContainer
var fuel: Array
var steel: Array
var men: Array
var hull: Array
var goal: Label
var goal_icon: TextureRect
var mid: Control
var line: HBoxContainer
var warned := {} ## "fuel" and "hull": the player got the message
var clock: Label
var sky: Label
var sky_icon: TextureRect
var speeds := {}
var paused: PanelContainer
var danger: PanelContainer
var danger_text: Label
var paused_text: Label
var stack: VBoxContainer
var under: PanelContainer ## the plate under the line
var parts: BoxContainer
var under_goal: Control
var under_text: Label
var why: Label
var aim: Label
var messages: Button ## opens the page Last messages
var over := false ## the pointer is on the goal: the plate shows the reason and the aim of the war
var _goal := ""
var _new := -99.0 ## time when this goal came


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bar = K.panel(Vector2(16, 0), T.PANEL_CARD)
	bar.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	add_child(bar)
	var h := K.row(8)
	line = h
	bar.add_child(h)
	steel = _item(h, "steel", "Steel", "Steel builds everything: units, buildings and your ship", T.ORANGE_HI)
	men = _item(h, "men", "Manpower", "Manpower: recruits who wait, for units", T.GOOD)
	fuel = _item(h, "fuel", "Fuel", "Fuel: new units and missiles. The large engine, generator and smelter burn it all the time", Color("e8c25a"))
	hull = _item(h, "carrier", "Hull", "Hull of your carrier", T.TEAL)
	goal_icon = K.icon("star", 16, T.ORANGE_HI)
	goal = K.label("", 17, T.TEXT, "medium")
	mid = K.grow(K.row(8, [K.grow(K.gap()), goal_icon, goal, K.grow(K.gap())]))
	mid.clip_contents = true
	h.add_child(mid)
	messages = K.button("", "messages", "FlatButton", func() -> void:
		ui.sound.emit("click")
		ui.toasts.page.toggle())
	messages.icon = UiIcons.tex("messages", 18)
	messages.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	messages.alignment = HORIZONTAL_ALIGNMENT_CENTER
	messages.tooltip_text = "The last messages, with their time and place"
	messages.custom_minimum_size = Vector2(T.u(42), T.u(T.TOP))
	messages.add_theme_font_override("font", T.font("text"))
	messages.add_theme_font_size_override("font_size", T.fs(16))
	messages.add_theme_constant_override("h_separation", 7)
	for c in ["font_color", "icon_normal_color"]:
		messages.add_theme_color_override(c, T.MUTED)
	h.add_child(messages)
	sky_icon = K.icon("clear", 18, T.MUTED)
	sky = K.label("", 16, T.MUTED)
	h.add_child(K.row(7, [sky_icon, sky]))
	h.add_child(K.gap(0, 4))
	clock = K.label("0:00", 18, T.TEXT, "num")
	clock.custom_minimum_size.x = T.u(44)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(clock)
	h.add_child(K.gap(0, 4))
	var seg := K.row(0)
	h.add_child(seg)
	for v in [0, 1, 2, 4]:
		var b := K.button("" if v == 0 else "%dx" % v, "pause" if v == 0 else "", "FlatButton", func(): ui.sound.emit("click"); ui.speed.emit(v))
		b.custom_minimum_size = Vector2(T.u(42), T.u(T.TOP))
		b.add_theme_font_override("font", T.font("num"))
		if v == 0:
			b.icon = UiIcons.tex("pause", 16)
		b.tooltip_text = "Pause (%s)" % Keys.label("pause") if v == 0 else "Speed %dx" % v
		for s in ["normal", "hover", "pressed", "hover_pressed"]:
			var st: StyleBoxFlat = ui.root.theme.get_stylebox(s, "FlatButton").duplicate()
			st.set_corner_radius_all(0)
			st.content_margin_left = 4
			st.content_margin_right = 4
			b.add_theme_stylebox_override(s, st)
		seg.add_child(b)
		speeds[v] = b
	stack = K.col(6)
	stack.name = "stack"
	stack.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	stack.grow_horizontal = GROW_DIRECTION_BOTH
	stack.offset_top = T.u(T.TOP) + 8
	add_child(stack)
	danger = _line(stack, T.DANGER_BG)
	danger_text = K.label("", 18, Color("ffd9d2"), "bold")
	danger.add_child(K.row(9, [K.icon("warning", 20, T.DANGER), danger_text]))
	var both := K.row(8)
	both.size_flags_horizontal = SIZE_SHRINK_CENTER
	stack.add_child(both)
	paused = _line(both, T.PANEL)
	paused_text = K.label("", 17, T.TEXT, "medium")
	paused.add_child(K.row(8, [K.icon("pause", 16, T.TEXT), paused_text]))
	paused.size_flags_vertical = SIZE_SHRINK_BEGIN
	under = _line(both, T.PANEL_CARD)
	under_text = K.label("", 17, T.TEXT, "medium")
	under_goal = K.row(8, [K.icon("star", 16, T.ORANGE_HI), under_text])
	why = K.label("", 16, T.MUTED)
	aim = K.label("", 16, T.FAINT)
	parts = BoxContainer.new()
	parts.mouse_filter = MOUSE_FILTER_IGNORE
	parts.add_theme_constant_override("separation", 0)
	for l: Control in [under_goal, why, aim]:
		var m := MarginContainer.new() # the space between the parts, also when they stand under each other
		m.mouse_filter = MOUSE_FILTER_IGNORE
		m.add_theme_constant_override("margin_left", 7)
		m.add_theme_constant_override("margin_right", 7)
		m.add_child(l)
		l.visibility_changed.connect(func() -> void: m.visible = l.visible)
		parts.add_child(m)
	under.add_child(parts)


func _line(to: Control, bg: Color) -> PanelContainer:
	var p := K.panel(Vector2(14, 7), bg)
	p.size_flags_horizontal = SIZE_SHRINK_CENTER
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.hide()
	to.add_child(p)
	return p


func _item(to: Control, icon: String, name: String, tip: String, color: Color) -> Array:
	var n := K.label("", 19, T.TEXT, "num")
	var r := K.label("", 16, T.MUTED, "cond")
	var p := K.panel(Vector2(8, 0), Color.TRANSPARENT)
	p.add_child(K.row(6, [K.icon(icon, 18, color), K.label(name, 16, T.MUTED), n, r]))
	p.tooltip_text = tip + (". Click: the Supplies list" if icon != "carrier" else "")
	if icon != "carrier":
		p.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		p.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				ui.sound.emit("click")
				ui.supplies.toggle())
	to.add_child(p)
	return [n, r, p, 0]


## The pointer on the goal, in the line or on the plate. The plate itself lets clicks through to the map.
func _input(e: InputEvent) -> void:
	if e is not InputEventMouseMotion or mid == null:
		return
	var on: bool = is_visible_in_tree() and ui.pointer_free() and (mid.get_global_rect().has_point(e.position) or under_goal.is_visible_in_tree() and under.get_global_rect().has_point(e.position))
	if on != over:
		over = on
		if ui.sim:
			refresh()


## level: 0 good, 1 low (yellow), 2 very low (red plate)
func _alarm(item: Array, level: int) -> void:
	if item[3] != level:
		item[3] = level
		item[2].add_theme_stylebox_override("panel", T.box(T.DANGER_BG if level == 2 else Color.TRANSPARENT, Color.TRANSPARENT, 0, Vector2(8, 0), 0))
	K.tint(item[0], T.DANGER if level == 2 else Color("e8c25a") if level == 1 else T.TEXT)


## A message, one time, until the value is good again.
func _warn(key: String, low: bool, good: bool, words: String) -> void:
	if low and not warned.get(key, false):
		warned[key] = true
		ui.toast(Keys.fill(words), "warn")
	elif good:
		warned[key] = false


func place() -> void:
	var compass: bool = ui.mode in ["weapons", "vehicles"]
	get_node("stack").offset_top = roundf(ui.root.size.y * 0.225) if ui.mode == "helm" else T.u(T.TOP) + (52 if compass else 8) # at the helm: under the screens over the window
	bar.custom_minimum_size.y = T.u(T.TOP)


func reset() -> void:
	warned.clear()
	_goal = ""


func refresh() -> void:
	var s := ui.me()
	for a in [["steel", steel, s.steel], ["men", men, s.men], ["fuel", fuel, s.fuel]]:
		var r: float = SupplyRules.flow(ui.sim, a[0]).net # each minute, steady: the list Supplies shows the parts of it
		K.put(a[1][0], str(int(a[2])))
		K.put(a[1][1], UiSupplies.rate(r))
		K.tint(a[1][1], T.DANGER if r < -0.04 else T.MUTED)
	_alarm(steel, 1 if s.steel < 4 else 0)
	_alarm(men, 1 if s.men < 3 else 0)
	_alarm(fuel, 2 if s.fuel < 5 else 1 if s.fuel < 10 else 0)
	var makes: bool = ui.sim.islands.any(func(i: Object) -> bool: return i.owner == 0 and i.res == "fuel" and ui.sim.has_pump(i))
	_warn("fuel", s.fuel < 5 and makes, # without one, the goal line names the island: UiNext.fuel
		 s.fuel > 10, "Fuel is almost empty. Build fewer units, or take one more Fuel island.")
	var c := ui.carrier()
	var hp := c.hp / c.hp_max
	K.put(hull[0], "%d%%" % ceili(100 * maxf(0, hp)))
	hull[1].hide()
	_alarm(hull, 2 if hp < 0.35 else 1 if hp < 0.65 else 0)
	_warn("hull", hp < 0.35, hp > 0.5, "The hull is weak. Give power to Repair ({to_engine}).")
	K.put(clock, K.clock(ui.sim.t))
	var w: Dictionary = ui.sim.weather()
	K.put(sky, w.name)
	K.set_icon(sky_icon, w.id if w.id in UiIcons.D else "cloud")
	var now := int(ui.view.get("speed", 1))
	for v in speeds:
		var on: bool = v == now
		var col := T.ORANGE_HI if on else T.FAINT
		for f in ["font_color", "icon_normal_color"]:
			if speeds[v].get_theme_color(f) != col:
				speeds[v].add_theme_color_override(f, col)
	var d := threat()
	danger.visible = d != ""
	K.put(danger_text, d)
	_show_goal(now == 0)


## The goal has one place: in the line, or on the plate under it when the line has no room. The words for the weather and the messages go first.
## The reason stands on the plate for some seconds when the goal is new, and while the pointer is on the goal, then with the aim of the war:
## the plate would hide names on the map. The panels of the stations leave room for one row, the other views for two.
func _show_goal(still: bool) -> void:
	var g := ui.goals
	var need := UiDraw.width(g.text, 17, "medium") + 40
	if g.id != _goal or danger.visible or ui.opening.visible: # the time counts while the player can read it
		_goal = g.id
		_new = ui.time
	var told := over or ui.time - _new < NEWS
	var word := UiDraw.width("Messages", 16) + 7
	var room := size.x - 32 - UiDraw.width(sky.text, 16) - 7 - word
	for part: Control in line.get_children():
		if part == messages:
			room -= messages.get_combined_minimum_size().x - (word if messages.text != "" else 0.0) + 8
		elif part != mid:
			room -= (part.get_combined_minimum_size().x if part != sky.get_parent() else sky_icon.get_combined_minimum_size().x) + 8
	sky.visible = need < room
	room += UiDraw.width(sky.text, 16) + 7
	K.put(messages, "Messages" if need < room else "")
	var fits := need < room + word
	goal.visible = fits
	goal_icon.visible = fits and g.text != ""
	K.put(goal, g.text)
	K.put(why, g.why)
	K.put(aim, UiGoals.AIM)
	if under_goal.visible == fits:
		under_goal.visible = not fits
		ui.hangar.place.call_deferred() # with large text its panels leave room for the goal
	var one_row: bool = not over and (ui.mode in PANELS or ui.mode == "hangar" and not fits)
	K.put(paused_text, "Paused" if one_row else "Paused. You can still give orders")
	paused.visible = still
	# the free part of the screen under the line
	var left := T.EDGE
	var right := size.x - T.EDGE
	for list: Control in [ui.supplies.panel, ui.toasts.page.panel]:
		if list.visible:
			left = T.EDGE + list.size.x + 8
	if ui.mode == "map" and ui.side.panel.visible:
		right = size.x - T.EDGE - ui.side.panel.custom_minimum_size.x - 8
	elif ui.mode == "hangar" and fits: # between the panels
		left = maxf(left, T.EDGE + ui.hangar.left_width() + 8)
		right = size.x + ui.hangar.right.offset_left - 8
	elif ui.mode == "ship": # the messages are at the left
		left = maxf(left, 420.0)
	var free := right - left - 28 - (paused.get_combined_minimum_size().x + 8 if still else 0.0)
	K.put(under_text, g.text if one_row else "\n".join(UiDraw.lines(g.text, maxf(free - 40.0, 240.0), 17, "medium"))) # beside open lists it takes two lines
	var w := [minf(need, free) if not fits and not one_row else need if not fits else 0.0, UiDraw.width(g.why, 16) + 14, UiDraw.width(aim.text, 16) + 14]
	why.visible = told and g.why != "" and (w[0] + w[1] < free if one_row else w[1] < free)
	aim.visible = over and g.id not in ["kettle", "sink"] and (not one_row or w[0] + (w[1] if why.visible else 0.0) + w[2] < free)
	parts.vertical = not one_row and w[0] + (w[1] if why.visible else 0.0) + (w[2] if aim.visible else 0.0) > minf(free, 860.0)
	var show := (under_goal.visible or why.visible or aim.visible) and not danger.visible
	under.visible = show
	stack.offset_left = (left + right - size.x) / 2.0
	stack.offset_right = stack.offset_left


## The missiles and torpedoes that come for the carrier. Fills `from` with their directions in the world.
var from: Array[float] = []
func threat() -> String:
	from.clear()
	var c := ui.carrier()
	var best := 1e9
	var kind := ""
	for m in ui.sim.missiles:
		if m.side == 0 or not ui.sim.visible(m):
			continue
		var d := Rules.dist(m.x, m.z, c.x, c.z)
		if d < 900 and absf(Rules.turn_diff(m.a, atan2(c.z - m.z, c.x - m.x))) < 0.7:
			from.append(atan2(m.z - c.z, m.x - c.x))
			if d < best:
				best = d
				kind = "Missile"
	if ui.sim.get("torps") is Array:
		for m in ui.sim.torps:
			if m.side == 0 or not ui.sim.visible(m):
				continue
			var d := Rules.dist(m.x, m.z, c.x, c.z)
			if d < 500 and absf(Rules.turn_diff(m.a, atan2(c.z - m.z, c.x - m.x))) < 0.7:
				from.append(atan2(m.z - c.z, m.x - c.x))
				if d < best:
					best = d
					kind = "Torpedo"
	if kind == "":
		return ""
	var a := Rules.turn_diff(c.a, from[0])
	var where := "ahead" if absf(a) < 0.6 else "behind you" if absf(a) > 2.5 else "on the right" if a > 0 else "on the left"
	var help := Keys.fill("Press {decoys} for decoys") if kind == "Missile" else "Turn the ship"
	return "%s %s, %d m. %s" % [kind, where, int(best / 10) * 10, help]
