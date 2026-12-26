class_name UiEngine
extends Control
## Power: the ship from the side with its four systems, and one large power bar for each of them.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const KEYS := ["engine", "repair", "radar", "guns"] ## from the stern to the bow
const ICON := {"engine": "engine", "repair": "repair", "radar": "radar", "guns": "weapons"}
const RATE := {"engine": [0.15, 0.7, 1, 1.18, 1.35], "radar": [90, 200, 300, 400, 500], "guns": [0, 0.65, 1, 1.3, 1.6], "repair": [0, 0.5, 1, 1.7, 2.6]}

var ui: Ui
var panel: PanelContainer
var ship: Ship
var cols := {}
var free: Label
var pips: HBoxContainer


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = K.panel(Vector2(24, 18))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	panel.grow_horizontal = GROW_DIRECTION_BOTH
	free = K.label("", 17, T.MUTED)
	pips = K.row(4)
	for i in Rules.POWER:
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(12, 20)
		r.size_flags_vertical = SIZE_SHRINK_CENTER
		r.mouse_filter = MOUSE_FILTER_IGNORE
		pips.add_child(r)
	ship = Ship.new()
	ship.own = self
	ship.custom_minimum_size = Vector2(1040, 250)
	var h := K.row(20)
	for k in KEYS:
		h.add_child(_col(k))
	panel.add_child(K.col(6, [K.row(12, [K.grow(K.label("Power and repair", 24, T.TEXT, "title")), free, pips]), ship, h]))
	place()


func _draw() -> void: # the console behind shows the same values: only a glow of it remains
	draw_rect(Rect2(Vector2.ZERO, size), Color(T.BG, 0.86))


func place() -> void:
	panel.offset_top = T.u(T.TOP) + 60
	panel.offset_bottom = panel.offset_top


func _col(k: String) -> Control:
	var name := K.label(Rules.SYSTEMS[k].name, 20, T.TEXT, "title")
	var value := K.label("", 26, T.TEXT, "num")
	var what := K.label(Rules.SYSTEMS[k].text, 16, T.MUTED)
	what.text = {"engine": "Top speed", "repair": "Repair speed", "radar": "The ship sees", "guns": "Loading speed"}[k]
	var bar := Power.new()
	bar.own = self
	bar.key = k
	bar.custom_minimum_size = Vector2(0, T.u(54))
	var next := K.label("", 16, T.MUTED)
	var hp := UiBar.make(6)
	var hurt := K.label("", 16, T.MUTED)
	var c := K.grow(K.col(6, [K.row(8, [K.icon(ICON[k], 20, T.TEAL), K.grow(name), value]), bar, K.row(6, [K.grow(what), next]), K.gap(2), K.row(10, [hurt, hp])]))
	c.size_flags_stretch_ratio = 1
	c.custom_minimum_size.x = 240
	cols[k] = {"bar": bar, "value": value, "next": next, "hp": hp, "hurt": hurt}
	return c


static func effect(k: String, power: int, y: Dictionary, sight: float, hands := 1.0) -> String:
	var works: float = 0.0 if y.out else 0.4 + 0.6 * y.hp / 100.0
	var v: float = RATE[k][clampi(power, 0, 4)] * works * hands
	match k:
		"engine":
			return "%d kn" % roundi(maxf(0.15, v) * Rules.UNITS.carrier.speed * 2)
		"radar":
			return "%d m" % roundi(maxf(90, v) * sight)
	return "%d%%" % roundi(v * 100)


func refresh() -> void:
	var sys: Dictionary = ui.carrier().sys
	var sight: float = ui.sim.weather().sight
	var sum := 0
	for k in KEYS:
		var y: Dictionary = sys[k]
		var hands: float = ui.carrier().hands.get(k, 1.0) # fewer people work slower
		var c: Dictionary = cols[k]
		var p := int(y.power)
		sum += p
		c.bar.put(p, y.out)
		K.put(c.value, "Broken" if y.out else effect(k, p, y, sight, hands))
		K.tint(c.value, T.DANGER if y.out else T.TEXT)
		var over: int = c.bar.hover
		var want := over if over >= 0 and over != p else p + 1
		K.put(c.next, "%d power: %s" % [want, effect(k, want, y, sight, hands)] if want <= 4 and not y.out else "")
		c.hp.put(y.hp / 100.0, K.hp_color(y.hp / 100.0))
		K.put(c.hurt, "No damage" if y.hp > 99 else "Broken, in repair" if y.out else "Damage %d%%" % roundi(100 - y.hp))
	K.put(free, "%d power is free" % (Rules.POWER - sum) if sum < Rules.POWER else "All 8 power in use. More for one system takes it from another")
	for i in pips.get_child_count():
		(pips.get_child(i) as ColorRect).color = T.ORANGE if i < sum else T.LINE
	ship.look(sys)


func set_to(k: String, want: int) -> void:
	var y: Dictionary = ui.carrier().sys[k]
	var moved := false
	for n in 4:
		var d := signi(want - int(y.power))
		if d == 0 or not ui.sim.set_power(0, k, d):
			break
		moved = true
	if moved:
		ui.used["power"] = true
		ui.sound.emit("click")
	refresh()


## Four large cells. Click or drag sets the power. A click on the last lit cell takes it away.
class Power:
	extends Control
	var own: UiEngine
	var key := ""
	var value := -1
	var out := false
	var hover := -1
	var _drag := false

	func _ready() -> void:
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		mouse_exited.connect(func(): hover = -1; own.refresh(); queue_redraw())

	func put(v: int, broken: bool) -> void:
		if v != value or broken != out:
			value = v
			out = broken
			queue_redraw()

	func _at(x: float) -> int:
		return clampi(int(floorf(x / (size.x / 4))) + 1, 0, 4)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			var h := _at(e.position.x)
			if _drag:
				own.set_to(key, h)
			if h != hover:
				hover = h
				own.refresh()
				queue_redraw()
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
			accept_event()
			if e.pressed:
				var n := _at(e.position.x)
				own.set_to(key, n - 1 if n == value else n)

	func _draw() -> void:
		var w := (size.x - 18) / 4
		for i in 4:
			var r := Rect2(i * (w + 6), 0, w, size.y)
			var on := i < value
			var c := (T.DANGER.darkened(0.3) if out else T.ORANGE) if on else T.RAISED
			if hover > 0 and i < hover:
				c = c.lightened(0.12)
			draw_rect(r, c)
			if not on:
				draw_rect(r, T.FAINT if hover > 0 and i < hover else T.LINE, false, 1)


## The side view. The bow is at the right. Each system stands over its own column.
class Ship:
	extends Control
	var own: UiEngine
	var state := ""

	func look(sys: Dictionary) -> void:
		var s := ""
		for k in KEYS:
			s += "%d%d%s" % [roundi(sys[k].hp / 5.0), sys[k].power, sys[k].out]
		if s != state:
			state = s
			queue_redraw()

	func _pts(l: Array, o: Vector2, k: float) -> PackedVector2Array:
		var p := PackedVector2Array()
		for i in range(0, l.size(), 2):
			p.append(o + Vector2(l[i], l[i + 1]) * k)
		return p

	func _draw() -> void:
		if own.ui.sim == null:
			return
		var sys: Dictionary = own.ui.carrier().sys
		var k := size.x / 1040.0
		var o := Vector2.ZERO
		var water := 196.0 * k
		draw_rect(Rect2(0, water, size.x, 1), Color(T.TEAL, 0.5))
		var steel := Color("36464f")
		var light := Color("4a5b64")
		draw_colored_polygon(_pts([36, 143, 777, 143, 777, 128, 1022, 122, 966, 222, 60, 222, 44, 196], o, k), Color("2a3840"))
		draw_colored_polygon(_pts([42, 180, 990, 180, 966, 222, 60, 222, 44, 196], o, k), Color("222e35"))
		draw_rect(Rect2(Vector2(36, 143) * k, Vector2(741, 4) * k), T.ORANGE)
		for x: float in [262, 390, 516, 642]: # posts and containers under the flight deck
			draw_rect(Rect2(Vector2(x, 112) * k, Vector2(6, 31) * k), steel)
			draw_rect(Rect2(Vector2(x + 24, 124) * k, Vector2(76, 19) * k), Color("26333a"))
		draw_colored_polygon(_pts([241, 105, 845, 105, 838, 113, 241, 113], o, k), light)
		draw_colored_polygon(_pts([46, 143, 46, 78, 241, 78, 241, 143], o, k), steel) # house, bridge, funnel, mast
		draw_colored_polygon(_pts([104, 78, 104, 58, 274, 58, 266, 78], o, k), light)
		draw_rect(Rect2(Vector2(150, 63) * k, Vector2(116, 9) * k), Color("0c1215"))
		draw_colored_polygon(_pts([52, 78, 48, 26, 86, 26, 96, 78], o, k), light)
		draw_rect(Rect2(Vector2(49, 38) * k, Vector2(40, 10) * k), T.ORANGE)
		draw_colored_polygon(_pts([166, 58, 171, 4, 175, 4, 180, 58], o, k), light)
		for y: float in [90, 104, 126]:
			for x in range(62, 236, 26):
				draw_rect(Rect2(Vector2(x, y) * k, Vector2(10, 6) * k), Color("0c1215"))
		for c: Array in [[368, 550], [757, 580]]: # cranes
			draw_rect(Rect2(Vector2(c[0] - 9, 66) * k, Vector2(18, 78) * k), steel)
			draw_line(Vector2(c[0], 68) * k, Vector2(c[1], 38) * k, steel, 4 * k)
		draw_colored_polygon(_pts([866, 125, 872, 107, 916, 107, 924, 125], o, k), steel) # deck gun
		draw_rect(Rect2(Vector2(918, 112) * k, Vector2(100, 5) * k), light)
		draw_rect(Rect2(Vector2(22, 200) * k, Vector2(8, 28) * k), light) # propeller
		draw_rect(Rect2(Vector2(30, 212) * k, Vector2(34, 5) * k), steel)
		# decks and frames, thin lines
		for x in range(140, 960, 82):
			draw_line(Vector2(x, 147) * k, Vector2(x, 216) * k, Color(1, 1, 1, 0.035), 1)
		var place := {"engine": Vector2(120, 172), "repair": Vector2(385, 160), "radar": Vector2(173, 28), "guns": Vector2(893, 92)}
		for i in KEYS.size():
			var key: String = KEYS[i]
			var y: Dictionary = sys[key]
			var p: Vector2 = place[key] * k
			var c := T.DANGER if y.out else UiKit.hp_color(y.hp / 100.0) if y.hp < 99 else T.TEAL
			var x := (size.x + 20) / 4 * i + 10 # the first icon of the column below
			var r := Rect2(p - Vector2(22, 22), Vector2(44, 44))
			var way := PackedVector2Array([p, Vector2(p.x, size.y - 14), Vector2(x, size.y - 14), Vector2(x, size.y)])
			if key == "radar": # its column is far away: over the ship and down
				way = PackedVector2Array([p, Vector2(x, p.y), Vector2(x, size.y)])
			draw_polyline(way, Color(c, 0.55), 1.5)
			draw_rect(r, T.BG)
			draw_rect(r, c, false, 2)
			UiDraw.icon(self, p, ICON[key], 26, c if y.power > 0 else T.FAINT)
