class_name UiTop
extends Control
## The thin line at the top: goods, goal, time and speed. Under it one red line when there is danger.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")

var ui: Ui
var bar: PanelContainer
var parts: Array
var fuel: Array
var units: Array
var hull: Array
var goal: Label
var goal_icon: TextureRect
var mid: Control
var clock: Label
var sky: Label
var sky_icon: TextureRect
var speeds := {}
var paused: PanelContainer
var danger: PanelContainer
var danger_text: Label
var under: PanelContainer
var under_text: Label
var _was := {"parts": -1.0, "fuel": -1.0}
var _gain := {"parts": [], "fuel": []}


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bar = K.panel(Vector2(16, 0), T.PANEL_CARD)
	bar.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	add_child(bar)
	var h := K.row(20)
	bar.add_child(h)
	parts = _item(h, "parts", "Parts: build units and buildings with them", T.ORANGE_HI)
	fuel = _item(h, "fuel", "Fuel: engines, drones and missiles need it", Color("e8c25a"))
	units = _item(h, "units", "Units, and the most that you can have. Farms give you more", T.GOOD)
	hull = _item(h, "carrier", "Hull of your carrier", T.TEAL)
	goal_icon = K.icon("star", 16, T.ORANGE_HI)
	goal = K.label("", 17, T.TEXT, "medium")
	mid = K.grow(K.row(8, [K.grow(K.gap()), goal_icon, goal, K.grow(K.gap())]))
	mid.clip_contents = true
	h.add_child(mid)
	sky_icon = K.icon("clear", 18, T.MUTED)
	sky = K.label("", 16, T.MUTED)
	h.add_child(K.row(7, [sky_icon, sky]))
	clock = K.label("0:00", 18, T.TEXT, "num")
	clock.custom_minimum_size.x = T.u(44)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(clock)
	var seg := K.row(0)
	h.add_child(seg)
	for v in [0, 1, 2, 4]:
		var b := K.button("" if v == 0 else "%dx" % v, "pause" if v == 0 else "", "FlatButton", func(): ui.sound.emit("click"); ui.speed.emit(v))
		b.custom_minimum_size = Vector2(T.u(42), T.u(T.TOP))
		b.add_theme_font_override("font", T.font("num"))
		if v == 0:
			b.icon = UiIcons.tex("pause", 16)
		b.tooltip_text = "Pause (Space)" if v == 0 else "Speed %dx" % v
		for s in ["normal", "hover", "pressed", "hover_pressed"]:
			var st: StyleBoxFlat = ui.root.theme.get_stylebox(s, "FlatButton").duplicate()
			st.set_corner_radius_all(0)
			st.content_margin_left = 4
			st.content_margin_right = 4
			b.add_theme_stylebox_override(s, st)
		seg.add_child(b)
		speeds[v] = b
	var stack := K.col(6)
	stack.name = "stack"
	stack.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	stack.grow_horizontal = GROW_DIRECTION_BOTH
	stack.offset_top = T.u(T.TOP) + 8
	add_child(stack)
	danger = _line(stack, T.DANGER_BG)
	danger_text = K.label("", 18, Color("ffd9d2"), "bold")
	danger.add_child(K.row(9, [K.icon("warning", 20, T.DANGER), danger_text]))
	under = _line(stack, T.PANEL)
	under_text = K.label("", 17, T.TEXT, "medium")
	under.add_child(K.row(8, [K.icon("star", 16, T.ORANGE_HI), under_text]))
	paused = _line(stack, T.PANEL)
	paused.add_child(K.row(8, [K.icon("pause", 16, T.TEXT), K.label("Paused. You can still give orders", 17, T.TEXT, "medium")]))


func _line(to: Control, bg: Color) -> PanelContainer:
	var p := K.panel(Vector2(14, 7), bg)
	p.size_flags_horizontal = SIZE_SHRINK_CENTER
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.hide()
	to.add_child(p)
	return p


func _item(to: Control, icon: String, tip: String, color: Color) -> Array:
	var n := K.label("", 19, T.TEXT, "num")
	var r := K.label("", 15, T.MUTED, "cond")
	var h := K.row(6, [K.icon(icon, 18, color), n, r])
	h.mouse_filter = MOUSE_FILTER_STOP
	h.tooltip_text = tip
	to.add_child(h)
	return [n, r, h]


func place() -> void:
	var compass: bool = ui.mode in ["weapons", "vehicles"]
	get_node("stack").offset_top = T.u(T.TOP) + (52 if compass else 8)
	bar.custom_minimum_size.y = T.u(T.TOP)


func reset() -> void:
	_was = {"parts": -1.0, "fuel": -1.0}
	_gain = {"parts": [], "fuel": []}


## What comes in, per minute of the war, measured over the last 30 seconds.
func _rate(key: String, v: float) -> float:
	var t: float = ui.sim.t
	var l: Array = _gain[key]
	if _was[key] >= 0 and v > _was[key] and v - _was[key] < 25:
		l.append([t, v - _was[key]])
	_was[key] = v
	while l.size() and l[0][0] < t - 30:
		l.pop_front()
	var sum := 0.0
	for g in l:
		sum += g[1]
	return sum * 2.0


func refresh() -> void:
	var s := ui.me()
	for a in [["parts", parts, s.parts], ["fuel", fuel, s.fuel]]:
		var r := roundi(_rate(a[0], a[2]))
		K.put(a[1][0], str(int(a[2])))
		K.put(a[1][1], "+%d" % r if r > 0 else "")
		a[1][1].visible = r > 0
		K.tint(a[1][0], T.DANGER if a[2] < 3 else T.TEXT)
	var n: int = ui.sim.count(0)
	var most := int(ui.sim.cap(0))
	K.put(units[0], "%d / %d" % [n, most])
	units[1].hide()
	K.tint(units[0], Color("e8c25a") if n >= most else T.TEXT)
	var c := ui.carrier()
	var hp := c.hp / c.hp_max
	K.put(hull[0], "%d%%" % ceili(100 * maxf(0, hp)))
	hull[1].hide()
	K.tint(hull[0], T.DANGER if hp < 0.4 else T.TEXT)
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
	paused.visible = now == 0
	# the goal moves under the line when the line has no room for it
	var fits := UiDraw.width(ui.goals.text, 17, "medium") + 30 < mid.size.x
	goal.visible = fits
	goal_icon.visible = fits and ui.goals.text != ""
	under.visible = not fits
	K.put(goal, ui.goals.text)
	K.put(under_text, ui.goals.text)
	var d := threat()
	danger.visible = d != ""
	K.put(danger_text, d)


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
	var help := "Press Z for decoys" if kind == "Missile" else "Turn the ship"
	return "%s %s, %d m. %s" % [kind, where, int(best / 10) * 10, help]
