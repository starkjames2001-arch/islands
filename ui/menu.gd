class_name UiMenu
extends Control
## Title, pause, settings, keys, how to play and the end of the war. One column at the left, the 3D view behind it.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const LEVELS := [
	["easy", "Easy", "The enemy is slow. Good for your first war."],
	["normal", "Normal", "A fair fight. The enemy attacks after ten minutes."],
	["hard", "Hard", "The enemy builds fast and fires three missiles at once."],
]
const HELP := [
	["map", "Win", "Take Kettle to end the shield of the enemy carrier. Then sink it. Do not lose your own."],
	["take", "Take islands", "Tanks take an island. Build a supply depot there. Then its boat brings Steel, Manpower or Fuel to your ship."],
	["ship", "Your ship", "Every place on the ship can hold one thing. Go there and press {use}, or press {to_ship}. Weight, power and people are the limits."],
	["up", "Upgrades and roles", "Some equipment can have one of two upgrades. The ship carries %d at most, and each one costs more than the last. Upgrades of one colour make it a Gun ship, a Plane ship or a Yard ship: %d give half of a strong ability, %d all of it." % [RefitRules.MARKS_MAX, RefitRules.ROLE_HALF, RefitRules.ROLE_AT]],
	["crew", "Your crew", "A person who runs equipment does not repair, build or load planes. Experts have a star and can run two things. Press {to_crew}."],
	["move", "Give orders", "On the map, select units and right click: water, an enemy, an island or your ship."],
	["bridge", "Stations", "Keys {stations} open the stations. {use} or Esc goes back to the bridge. {help} shows the keys."],
	["vehicles", "Drive", "{forward} {left} {back} {right} moves, the mouse aims, click fires. {next} takes the next vehicle."],
	["pause", "Time", "{pause} stops the time. You can still give orders."],
]

var ui: Ui
var page := ""
var shade: Shade
var dim: ColorRect
var col: VBoxContainer
var _first: Control
var listen := "" ## the action that waits for its new key
var _want := KEY_NONE ## a key that another action has. A second press swaps the two
var _note: Label
var _keycaps := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	dim = ColorRect.new()
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dim)
	shade = Shade.new()
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 96)
	m.add_theme_constant_override("margin_top", 30)
	m.add_theme_constant_override("margin_bottom", 30)
	m.add_theme_constant_override("margin_right", 40)
	m.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(m)
	col = K.col(6)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var s := K.scroll(col)
	s.follow_focus = true
	col.size_flags_vertical = SIZE_EXPAND_FILL
	m.add_child(s)


func rebuild() -> void:
	if visible:
		open(page)


func open(p: String) -> void:
	page = p
	if not col:
		return
	K.clear(col)
	_first = null
	listen = ""
	var wide := p in ["controls", "keys"]
	dim.color = Color(T.BG, 0.9 if wide else 0.0 if ui.mode == "title" else 0.6 if ui.mode == "end" else 0.95) # the words of a console do not shine through the pause menu
	shade.visible = not wide
	shade.reach = 0.74 if p in ["", "leave"] and ui.mode != "end" else 0.92
	shade.queue_redraw()
	match p:
		"settings":
			_settings()
		"help":
			_help()
		"controls":
			_controls()
		"keys":
			_keys()
		"levels":
			_levels()
		"leave":
			_leave()
		_:
			match ui.mode:
				"pause":
					_pause()
				"end":
					_end()
				_:
					_title()
	if _first and visible:
		_take_focus.call_deferred()


func _take_focus() -> void:
	if is_instance_valid(_first) and _first.is_inside_tree():
		_first.grab_focus()
		if page == "help": # it is long with large text: begin at the top
			(col.get_parent() as ScrollContainer).set_deferred("scroll_vertical", 0)


func _btn(text: String, icon: String, act: Callable, main := false) -> Button:
	var b := K.button(text, icon, "MainButton" if main else "MenuButton2", func(): ui.sound.emit("click"); act.call())
	b.focus_mode = FOCUS_ALL
	b.custom_minimum_size = Vector2(320, T.u(54))
	b.icon = UiIcons.tex(icon, 22)
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", T.fs(21))
	b.add_theme_constant_override("h_separation", 14)
	col.add_child(b)
	if main or _first == null:
		_first = b
	return b


func _h1(text: String, size := 44.0) -> void:
	col.add_child(K.label(text, size, T.TEXT, "title"))


func _title() -> void:
	_h1("Standing Orders", 92)
	col.add_child(K.label("One old ship. Twelve islands. One enemy carrier.", 21, T.TEXT))
	col.add_child(K.gap(34))
	if ui.can_continue:
		_btn("Continue", "play", func(): ui.continue_saved.emit(), true)
	_btn("New war", "take", func(): open("levels"), not ui.can_continue)
	_btn("How to play", "map", func(): open("help"))
	_btn("Controls", "vehicles", func(): open("controls"))
	_btn("Settings", "gear", func(): open("settings"))
	_btn("Quit", "power", func(): ui.quit_game.emit())


func _levels() -> void:
	_h1("New war")
	if ui.can_continue:
		col.add_child(K.label("Your saved war ends when you start a new one.", 17, Color("e8c25a")))
	col.add_child(K.gap(12))
	for l in LEVELS:
		var b := _btn("", "", func(): ui.start.emit(l[0]), l[0] == "easy")
		b.icon = null
		b.custom_minimum_size = Vector2(520 * maxf(1, T.k), T.u(78))
		var on: bool = l[0] == "easy"
		if not on:
			b.theme_type_variation = ""
		var v := K.col(0, [K.label(l[1], 24, T.ON_ORANGE if on else T.TEXT, "title"), K.label(l[2], 17, T.ON_ORANGE if on else T.MUTED, "medium" if on else "text")])
		v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 0)
		v.offset_left = 20
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		b.add_child(v)
	col.add_child(K.gap(12))
	_back()


func _pause() -> void:
	_h1("Paused", 56)
	col.add_child(K.label(UiGoals.AIM, 19, T.MUTED))
	col.add_child(K.gap(14))
	_btn("Resume", "play", func(): ui.resume_game.emit(), true)
	_btn("Settings", "gear", func(): open("settings"))
	_btn("How to play", "map", func(): open("help"))
	_btn("Controls", "vehicles", func(): open("controls"))
	_btn("Main menu", "home", func(): open("leave"))


func _leave() -> void:
	_h1("Leave this war?")
	col.add_child(K.label("The game saves it. You can continue later.", 19, T.MUTED))
	col.add_child(K.gap(14))
	_btn("Save and leave", "home", func(): ui.main_menu.emit(), true)
	_back()


func _back(to := "") -> void:
	_btn("Back", "back", func(): open(to))


func _help() -> void:
	_h1("How to play")
	col.add_child(K.gap(8))
	for h in HELP:
		var t := K.wrap(Keys.fill(h[2]), 18, T.TEXT)
		t.custom_minimum_size.x = 860 * maxf(1, T.k * 0.9)
		var r := K.row(18, [K.icon(h[0], 30, T.ORANGE_HI), K.col(0, [K.label(h[1], 21, T.TEXT, "title"), t])])
		col.add_child(r)
	_back()


func _end() -> void:
	var o = ui.sim.over if ui.sim else null
	var win: bool = o != null and o.win
	_h1("The sea is yours" if win else "Your carrier sank", 60)
	var real: Sim = ui.sim if ui.sim is Sim else null
	if win or real == null:
		col.add_child(K.label("You sank the enemy carrier." if win else "The enemy won this war.", 20, T.TEXT))
	else:
		var words := WarLog.defeat(real)
		col.add_child(K.label(words[0], 20, T.TEXT))
		col.add_child(K.label("Next time: " + Keys.fill(words[1][0].to_lower() + words[1].substr(1)), 18, Color("e8c25a")))
	if real:
		col.add_child(K.row(10, [K.icon("radio", 22, UiToasts.VOICE), K.label("%s: \"%s\"" % [Rival.TITLE, Rival.end_words(real)], 20, UiToasts.VOICE, "medium")]))
	col.add_child(K.gap(10))
	var left := K.col(6)
	left.size_flags_vertical = SIZE_SHRINK_BEGIN
	var both := K.row(56, [left])
	col.add_child(both)
	if ui.sim:
		var held := 0
		for i in ui.sim.islands:
			held += int(i.owner == 0)
		var rows := [["Time", K.clock(o.t if o else ui.sim.t)], ["Islands that you hold", "%d of %d" % [held, ui.sim.islands.size()]], ["Units built", str(int(ui.sim.sides[0].built))], ["Units lost", str(int(ui.sim.sides[0].lost))], ["Enemy units destroyed", str(int(ui.sim.sides[1].lost))]]
		if real and real.swim.saved > 0:
			rows.insert(4, ["People saved", str(int(real.swim.saved))])
		for r in rows:
			var h := K.row(0, [K.grow(K.label(r[0], 19, T.MUTED)), K.label(r[1], 24, T.TEXT, "num")])
			h.custom_minimum_size.x = 380 * maxf(1, T.k)
			left.add_child(K.col(6, [h, K.line()]))
	left.add_child(K.gap(12))
	for b: Button in [_btn("New war", "take", func(): open("levels"), true), _btn("Main menu", "home", func(): ui.main_menu.emit())]:
		col.remove_child(b)
		left.add_child(b)
	if real:
		both.add_child(_war_log(real))


## The large moments of the war, and the people who died. It scrolls when it is long.
func _war_log(s: Sim) -> Control:
	var list := K.col(5)
	var row := func(t: float, words: String, color: Color) -> void:
		var when := K.label(K.clock(t), 18, T.MUTED, "num")
		when.custom_minimum_size.x = T.u(52)
		when.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		when.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		list.add_child(K.row(12, [when, K.wrap(words, 18, color)]))
	list.add_child(K.label("The log of the war", 21, T.ORANGE_HI, "title"))
	for q in WarLog.moments(s):
		row.call(q.t, q.text, T.TEXT if q.good else Color("ffb3a6"))
	if s.over != null:
		row.call(s.over.t, "You sank the enemy carrier" if s.over.win else "Your ship sank", T.TEXT if s.over.win else Color("ffb3a6"))
	var dead := WarLog.dead(s)
	list.add_child(K.gap(4))
	list.add_child(K.label("Those who did not come back" if not dead.is_empty() else "All your people came back", 21, T.ORANGE_HI, "title"))
	for q in dead:
		row.call(q.t, "%s, %s" % [q.name, q.job], T.TEXT)
	var m := MarginContainer.new() # the bar at the right does not cover the words
	m.add_theme_constant_override("margin_right", 14)
	m.add_child(K.grow(list))
	var scroll := K.scroll(m)
	scroll.custom_minimum_size = Vector2(520 * maxf(1, T.k), 0)
	scroll.size_flags_horizontal = SIZE_SHRINK_BEGIN
	var fit := func() -> void: scroll.custom_minimum_size.y = minf(list.get_combined_minimum_size().y, size.y - 60.0 - T.u(190))
	list.minimum_size_changed.connect(fit)
	resized.connect(fit)
	scroll.tree_exiting.connect(func() -> void: resized.disconnect(fit))
	fit.call_deferred()
	return scroll


# ---------- settings ----------
func _settings() -> void:
	_h1("Settings")
	col.add_child(K.gap(6))
	_slider("Mouse speed", "mouse", 20, 300, 10, "%d%%")
	_choice("Mouse up and down", "invert", [[false, "Normal"], [true, "Inverted"]])
	_slider("Field of view", "fov", 55, 100, 5, "%d°")
	_slider("Text size", "text", 90, 140, 10, "%d%%")
	_slider("Main volume", "vol_main", 0, 100, 5, "%d%%")
	_slider("Effects", "vol_fx", 0, 100, 5, "%d%%")
	_slider("Sound of the room", "vol_room", 0, 100, 5, "%d%%")
	_choice("Picture quality", "quality", [[0, "Low"], [1, "Medium"], [2, "High"]])
	_choice("Window", "full_screen", [[true, "Full screen"], [false, "Window"]])
	col.add_child(K.gap(10))
	_btn("Change keys", "gear", func(): open("keys"))
	_back()


## All keys of the game, in three columns.
func _controls() -> void:
	_h1("Controls")
	var h := K.row(44)
	for list in [["all", "bridge", "helm"], ["map", "weapons", "hangar"], ["vehicles", "plane", "camera"]]:
		var c := K.col(5)
		for id in list:
			c.add_child(K.label(Keys.PAGES[id][0], 21, T.ORANGE_HI, "title"))
			c.add_child(UiKeyCard.rows(id))
			c.add_child(K.gap(6))
		h.add_child(c)
	col.add_child(h)
	var b := K.row(8)
	col.add_child(b)
	_back()
	_btn("Change keys", "gear", func(): open("keys"))
	for q in col.get_children().slice(-2):
		col.remove_child(q)
		b.add_child(q)


# ---------- keys ----------
func _keys() -> void:
	_h1("Keys")
	_note = K.label("", 18, T.TEXT, "medium")
	col.add_child(_note)
	col.add_child(K.gap(8))
	_keycaps.clear()
	var h := K.row(40)
	var list := Keys.actions()
	var most := ceili(list.size() / 3.0)
	for n in 3:
		var c := K.col(6)
		for act in list.slice(n * most, (n + 1) * most):
			var name := K.label(Keys.words(act), 18)
			name.custom_minimum_size.x = 170 * maxf(1, T.k)
			var b := K.button("", "", "", func(): ui.sound.emit("click"); ask("" if listen == act else act))
			b.custom_minimum_size.x = 130 * maxf(1, T.k)
			b.clip_text = true
			c.add_child(K.row(10, [name, b]))
			_keycaps[act] = b
		h.add_child(c)
	col.add_child(h)
	col.add_child(K.gap(10))
	var row := K.row(8)
	col.add_child(row)
	var back := _btn("Back", "back", func(): open("settings"))
	var reset := _btn("Reset all keys", "", func(): Keys.own.clear(); ui.keys_changed())
	reset.icon = null
	for q in [back, reset]:
		col.remove_child(q)
		row.add_child(q)
	ask("")


## Waits for a new key of this action, or stops to wait.
func ask(act: String) -> void:
	listen = act
	_want = KEY_NONE
	if _first and act != "":
		_first.release_focus()
	_keys_look("Click a key to change it." if act == "" else "Press the new key for %s. Esc: cancel" % Keys.words(act))


func _keys_look(words: String, bad := false) -> void:
	K.put(_note, words)
	K.tint(_note, T.DANGER if bad else T.TEXT)
	for act in _keycaps:
		var b: Button = _keycaps[act]
		var other := Keys.clash(act)
		b.text = "Press a key" if act == listen else Keys.label(act)
		b.theme_type_variation = "MainButton" if act == listen else "DangerButton" if other != "" or _want != KEY_NONE and Keys.key(act) == _want else ""
		b.tooltip_text = "" if other == "" else "%s has the same key" % Keys.words(other)


## While an action waits, each key goes here and not to the game or to the buttons.
func _input(ev: InputEvent) -> void:
	if listen == "" or not is_visible_in_tree() or ev is not InputEventKey:
		return
	get_viewport().set_input_as_handled()
	if not ev.pressed or ev.echo:
		return
	var k: Key = ev.physical_keycode
	if k == KEY_ESCAPE:
		ask("")
		return
	if k in Keys.FIXED or k == KEY_NONE:
		_want = KEY_NONE
		_keys_look("This key is fixed. Press another one.", true)
		return
	var other := Keys.clash(listen, k)
	var act := listen
	if other == "":
		Keys.put(act, k)
	elif _want == k:
		Keys.swap(act, other)
	else:
		_want = k
		_keys_look("%s is the key for %s. Press it again to swap the two keys." % [Keys.name_of(k), Keys.words(other)], true)
		return
	listen = ""
	ui.sound.emit("ready")
	ui.keys_changed()


func _setting_row(name: String, c: Control) -> void:
	var l := K.label(name, 19)
	l.custom_minimum_size.x = 230 * maxf(1, T.k)
	c.custom_minimum_size = Vector2(360, T.BTN)
	if c is HBoxContainer:
		for q in c.get_children():
			q.custom_minimum_size.y = T.BTN
	var r := K.row(16, [l, c])
	r.size_flags_horizontal = SIZE_SHRINK_BEGIN
	col.add_child(r)


func _slider(name: String, key: String, lo: int, hi: int, step: int, form: String) -> void:
	var s := Slider2.new()
	s.lo = lo
	s.hi = hi
	s.step = step
	s.form = form
	s.value = ui.settings.get_value(key)
	s.live = key != "text" # the text size builds all screens again, so wait until the mouse is up
	s.moved.connect(func(v: int): ui.settings.put(key, v))
	_setting_row(name, s)


func _choice(name: String, key: String, list: Array) -> void:
	var h := K.row(4)
	for o in list:
		var l := K.label(o[1], 18, T.TEXT, "medium")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var c: UiCard = K.grow(UiCard.make(K.grow(l), Callable(), Vector2(8, 4)))
		c.accent = T.ORANGE
		c.selected = ui.settings.get_value(key) == o[0]
		c.pressed.connect(func(_s):
			ui.sound.emit("click")
			ui.settings.put(key, o[0])
			for q in h.get_children():
				q.selected = q == c)
		h.add_child(c)
	_setting_row(name, h)


class Slider2:
	extends Control
	signal moved(v: int)
	var lo := 0
	var hi := 100
	var step := 5
	var value := 50
	var form := "%d"
	var live := true
	var _drag := false

	func _ready() -> void:
		focus_mode = FOCUS_ALL
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _track() -> float:
		return size.x - 76 * T.k

	func _set_to(v: int) -> void:
		v = clampi(v, lo, hi)
		if v != value:
			value = v
			queue_redraw()
			if live or not _drag:
				moved.emit(value)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if e.pressed:
				_drag = true
				_mouse(e.position.x)
			elif _drag:
				_drag = false
				if not live:
					moved.emit(value)
		elif e is InputEventMouseMotion and _drag:
			_mouse(e.position.x)
		elif e.is_action_pressed("ui_left", true) or e.is_action_pressed("ui_right", true):
			accept_event()
			_set_to(value + (step if e.is_action_pressed("ui_right", true) else -step))

	func _mouse(x: float) -> void:
		_set_to(lo + roundi((hi - lo) * clampf((x - 8) / (_track() - 16), 0, 1) / step) * step)

	func _draw() -> void:
		var w := _track()
		var y := size.y / 2
		var x := 8 + (w - 16) * float(value - lo) / (hi - lo)
		draw_rect(Rect2(0, y - 3, w, 6), T.LINE)
		draw_rect(Rect2(0, y - 3, x, 6), T.ORANGE)
		draw_rect(Rect2(x - 7, y - 14, 14, 28), T.TEXT)
		if has_focus():
			draw_rect(Rect2(x - 10, y - 17, 20, 34), T.TEAL, false, 2)
		UiDraw.text(self, Vector2(size.x, y), form % value, 20, T.TEXT, "num", 1)


## Dark at the left, clear at the right. Drawn with corner colours, so there are no stripes.
class Shade:
	extends Control
	var reach := 0.62

	func _draw() -> void:
		var w := size.x * reach
		var x := []
		var a := []
		for i in 13:
			x.append(w * i / 12.0)
			a.append(0.94 * (1.0 - smoothstep(0.42, 1.0, i / 12.0)))
		for i in 12:
			var l := Color(T.BG, a[i])
			var r := Color(T.BG, a[i + 1])
			draw_polygon(PackedVector2Array([Vector2(x[i], 0), Vector2(x[i + 1], 0), Vector2(x[i + 1], size.y), Vector2(x[i], size.y)]), PackedColorArray([l, r, r, l]))
