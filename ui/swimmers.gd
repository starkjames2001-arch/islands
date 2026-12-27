class_name UiSwimmers
extends Control
## The people from lost units who wait for a boat (SwimRules): a mark on the map with names, the seconds that are left, and who can be there in time.
## Right click on it = the selected units save them, without a selection the nearest boat. Click = the button "Send the gunboat".
## In the 3D views it is one line of text over the raft. It also makes their messages.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const D := preload("res://ui/draw.gd")
const AMBER := Color("e8c25a")
const DOT := 30.0
const FAR := 1500.0 ## metres: no line in the 3D views for places further away
const LATE := 25.0 ## seconds: the number is red
const NAMES := {"carrier": "Your ship"}

var ui: Ui
var open := 0 ## id of the raft that shows its button
var marks := {} ## id of the raft -> Mark
var _known := {} ## id -> SwimRules.best(), fresh two times each second
var _next := 0.0


class Mark:
	var dot: Control
	var plate: PanelContainer
	var names: Label
	var left: Label
	var state: Label
	var btn: Button
	var on := false ## the pointer is on it


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	ui.look_at.connect(_look_at)


func _rafts() -> Array:
	return ui.sim.rafts if ui.sim is Sim else []


## The button "Show" of a message: the mark there opens.
func _look_at(x: float, z: float) -> void:
	for raft: Dictionary in _rafts():
		if Rules.dist(x, z, raft.x, raft.z) < 5.0:
			open = raft.id


## Who can be there first: {unit, time, busy, going}, or {}
func helper(raft: Dictionary) -> Dictionary:
	if not _known.has(raft.id):
		_known[raft.id] = SwimRules.best(ui.sim, raft)
	return _known[raft.id]


func sync() -> void:
	var list := _rafts()
	if ui.time >= _next:
		_next = ui.time + 0.5
		_known.clear()
	for id: int in marks.keys():
		if not list.any(func(r: Dictionary) -> bool: return r.id == id):
			marks[id].dot.queue_free()
			marks[id].plate.queue_free()
			marks.erase(id)
	var show := ui.mode == "map"
	for raft: Dictionary in list:
		if show and not marks.has(raft.id):
			marks[raft.id] = _make(raft.id)
			if raft.id == 1: # the first time the button is there at once
				open = raft.id
		if marks.has(raft.id):
			_put(marks[raft.id], raft, show)
	if show:
		_places()
	queue_redraw()


# ---------- the mark on the map ----------

func _make(id: int) -> Mark:
	var m := Mark.new()
	m.dot = Control.new()
	m.dot.size = Vector2(DOT, DOT) * maxf(1.0, T.k)
	m.names = K.label("", 17, T.TEXT, "bold")
	m.left = K.label("", 20, T.TEXT, "num")
	m.left.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	m.state = K.label("", 16, T.TEXT, "medium")
	m.btn = K.button("", "", "MainButton", func() -> void:
		if ui.result(ui.sim.rescue(id)):
			ui.used["order"] = true
			_next = 0.0)
	m.plate = K.panel(Vector2(10, 5), T.PANEL_CARD)
	m.plate.add_child(K.col(2, [K.row(12, [K.grow(m.names), m.left]), m.state, m.btn]))
	for c: Control in [m.dot, m.plate]:
		c.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		c.gui_input.connect(_input_at.bind(id, c))
		c.mouse_entered.connect(func() -> void: m.on = true)
		c.mouse_exited.connect(func() -> void: m.on = false)
		add_child(c)
	return m


func _put(m: Mark, raft: Dictionary, show: bool) -> void:
	var p = ui.project(raft.x, _height(raft), raft.z) if show else null
	var on: bool = p != null and Rect2(Vector2.ZERO, size).has_point(p)
	m.dot.visible = on
	m.plate.visible = on
	if not on:
		m.on = false
		return
	var free := ui.placer.active() or ui.armed != "" # the click is for something else
	m.dot.mouse_filter = MOUSE_FILTER_IGNORE if free else MOUSE_FILTER_STOP
	m.plate.mouse_filter = m.dot.mouse_filter
	m.dot.position = p - m.dot.size / 2
	var rest: float = raft.until - ui.sim.t
	K.put(m.names, "\n".join(_names(raft)))
	K.put(m.left, "%d s" % maxi(0, ceili(rest)))
	K.tint(m.left, T.DANGER if rest < LATE else T.TEXT)
	var words := state(raft)
	K.put(m.state, words[0])
	K.tint(m.state, words[1])
	var h := helper(raft)
	m.btn.visible = open == raft.id and raft.grab <= 0.0 and not h.is_empty() and not h.going and h.time <= rest
	if m.btn.visible:
		K.put(m.btn, "Send " + ("your ship" if h.unit.type == "carrier" else "the " + h.unit.base.low_name))
	m.plate.reset_size()


func _height(raft: Dictionary) -> float:
	var f = ui.view.get("height")
	return maxf(0.0, f.call(raft.x, raft.z)) + 2.0 if f is Callable and f.is_valid() else 2.0


func _names(raft: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for p in SwimRules.people(ui.sim, raft):
		out.append(p.name)
	return out if out.size() <= 2 else PackedStringArray([SwimRules.several(out)])


## Can somebody be there in time? [words, colour]
func state(raft: Dictionary) -> Array:
	if raft.grab > 0.0:
		return ["On board in a moment", T.GOOD]
	var h := helper(raft)
	if h.is_empty():
		return ["You have no boat for this", T.DANGER]
	var name: String = NAMES.get(h.unit.type, h.unit.base.name)
	var time := ceili(h.time)
	var late: bool = h.time > raft.until - ui.sim.t
	if h.going:
		return ["%s comes too late: %d s" % [name, time], T.DANGER] if late else ["%s comes: %d s" % [name, time], T.TEAL]
	if late:
		return ["Too far: %s needs %d s" % [name.to_lower(), time], T.DANGER]
	return ["%s: %d s away%s" % [name, time, ". It fights now" if h.busy else ""], AMBER if h.busy else T.TEXT]


## The plates keep clear of each other, of the units and of the names of the islands, as far as there is room.
func _places() -> void:
	var taken: Array[Rect2] = []
	for id: int in marks:
		if marks[id].dot.visible:
			taken.append(Rect2(marks[id].dot.position, marks[id].dot.size))
	for q in ui.map.marks:
		taken.append(Rect2(q.p - Vector2(16, 16), Vector2(32, 32)))
	for r: Rect2 in ui.map.labels.values():
		taken.append(r)
	var room := Rect2(T.EDGE, T.u(T.TOP) + 6.0, size.x - 2.0 * T.EDGE, size.y - T.u(T.TOP) - 12.0 - T.EDGE - ui.tray.height())
	if ui.side.panel.visible:
		room.size.x = minf(room.size.x, ui.side.panel.get_global_rect().position.x - 8.0 - room.position.x)
	for id: int in marks:
		var m: Mark = marks[id]
		if not m.plate.visible:
			continue
		var s := m.plate.size
		var c := m.dot.position + m.dot.size / 2
		var gap := m.dot.size.x / 2 + 6.0
		var best := Rect2()
		var least := INF
		for to: Vector2 in [Vector2(gap, -s.y / 2), Vector2(-gap - s.x, -s.y / 2), Vector2(-s.x / 2, gap), Vector2(-s.x / 2, -gap - s.y)]:
			var r := Rect2(c + to, s)
			r.position = r.position.clamp(room.position, (room.end - s).max(room.position))
			var bad := (r.position - c - to).length() * 20.0
			for q in taken:
				var over := r.intersection(q)
				bad += over.size.x * over.size.y
			if bad < least - 1.0:
				least = bad
				best = r
		m.plate.position = best.position.round()
		taken.append(best)


func _input_at(ev: InputEvent, id: int, c: Control) -> void:
	if ev is InputEventMouseMotion:
		ui.map.inside = false
		c.accept_event()
	elif ev is InputEventPanGesture or ev is InputEventMagnifyGesture or ev is InputEventMouseButton and ev.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		ui.map._gui_input(ev.xformed_by(c.get_transform())) # the map moves also with the pointer on a mark
	elif ev is InputEventMouseButton:
		c.accept_event()
		if not ev.pressed:
			return
		if ev.button_index == MOUSE_BUTTON_RIGHT or ev.ctrl_pressed:
			_order(id, ev.shift_pressed)
		else:
			open = 0 if open == id else id
			ui.sound.emit("click")


func _order(id: int, add: bool) -> void:
	var raft := SwimRules.find(ui.sim, id)
	if raft.is_empty():
		return
	if ui.sel.is_empty():
		ui.result(ui.sim.rescue(id))
	elif not ui.selected().any(func(u: Ent) -> bool: return SwimRules.REACH.has(u.type)):
		ui.result(SwimRules.CANNOT)
	else:
		ui.command(raft.x, raft.z, null, add)
	_next = 0.0


# ---------- drawing ----------

func _draw() -> void:
	if ui == null or ui.sim == null:
		return
	if ui.mode == "map":
		for id: int in marks:
			if marks[id].dot.visible:
				_dot(marks[id], id)
	elif ui.mode in Ui.HUD and ui.view.get("outside", true) and not ui.talk.open() and ui.build.slot == "" and ui.lift.at < 0 and not ui.view.get("top", {}).get("spot") is Dictionary:
		for raft: Dictionary in _rafts():
			_line(raft)


func _dot(m: Mark, id: int) -> void:
	var c := m.dot.position + m.dot.size / 2
	var s := m.dot.size.x
	var k := fmod(ui.time, 1.6) / 1.6
	if m.plate.visible:
		var to := c.clamp(m.plate.position, m.plate.position + m.plate.size)
		draw_line(c, to, Color(T.ORANGE_HI, 0.7), 2.0, true)
	draw_arc(c, s / 2 + k * 18.0, 0, TAU, 32, Color(T.ORANGE_HI, 1.0 - k), 2.5, true)
	draw_circle(c, s / 2, T.BG, true, -1, true)
	draw_arc(c, s / 2, 0, TAU, 32, Color.WHITE if m.on else T.ORANGE_HI, 2.0, true)
	D.icon(self, c, "swim", roundf(s * 0.7), T.ORANGE_HI)
	if m.on:
		var units := ui.selected()
		var words := "Right click: take them on board" if units.is_empty() or units.any(func(u: Ent) -> bool: return SwimRules.REACH.has(u.type)) else "Only a gunboat, a lifter or your ship can help"
		var at := m.plate.position + Vector2(m.plate.size.x / 2, m.plate.size.y + 18.0 * T.k)
		if at.y > size.y - T.EDGE - ui.tray.height() - 20.0:
			at.y = m.plate.position.y - 18.0 * T.k
		var w := D.width(words, 16, "bold") / 2 + 20.0
		D.chip(self, Vector2(clampf(at.x, w, size.x - w), at.y), words, "", T.ORANGE_HI, 16, Color(T.BG, 0.94))


## In a 3D view: names, seconds and metres over the raft
func _line(raft: Dictionary) -> void:
	var cam = ui.view.get("camera")
	if cam == null:
		return
	var y := _height(raft)
	var d := Rules.dist(cam.global_position.x, cam.global_position.z, raft.x, raft.z)
	var p = ui.project(raft.x, y + 6.0, raft.z)
	if d > FAR or p == null or p.x < 80 or p.x > size.x - 80 or ui.hud._hidden(raft.x, y + 2.0, raft.z):
		return
	var words := "%s  %d s  %d m" % [SwimRules.several(PackedStringArray(SwimRules.people(ui.sim, raft).map(func(q: Person) -> String: return q.name))), maxi(0, ceili(raft.until - ui.sim.t)), roundi(d / 10.0) * 10]
	if raft.grab > 0.0:
		words = "On board in a moment"
	var h := 28.0 * T.k
	var at := Vector2(p.x, clampf(p.y - h, T.u(T.TOP) + 80.0, size.y * 0.66))
	var w := D.width(words, 16, "bold") + 46.0
	for i in 6: # not on another name, and never on the crosshair
		var r := Rect2(at - Vector2(w, h) / 2, Vector2(w, h))
		if r.grow(30.0).has_point(size / 2):
			at.y = size.y / 2 - 32.0 - h
		elif ui.hud._rects.any(func(q: Rect2) -> bool: return q.intersects(r)):
			at.y -= h + 3.0
		else:
			break
	ui.hud._rects.append(D.chip(self, at, words, "swim", T.ORANGE_HI, 16, Color(T.BG, 0.85)))


# ---------- messages. ui.gd sends the events here ----------

func hear(e: Dictionary) -> void:
	var at := Vector2(e.x, e.z)
	match e.type:
		"swim_call":
			ui.toasts.add(e.text.trim_suffix(" s") + "\u00a0s" if e.text.ends_with(" s") else e.text, "warn", at, true) # number and unit stay on one line
			ui.sound.emit("ready")
		"rescue":
			ui.toast("%s saved %s." % ["You" if e.you else SwimRules.saver(e.by), SwimRules.several(e.names)], "good")
		"swim_lost": # yellow: a red one has the sound of the alarm
			var one: bool = e.names.size() == 1
			ui.toast(Keys.fill("Nobody reached %s in time. Hire %s ({to_crew})." % [SwimRules.several(e.names), "a new " + UiCrew._job(e.jobs[0]) if one else "new people"]), "warn", at)


# ---------- the goal line, the first time in a war ----------

## The step for the goal line while the first case of this war goes on, or {}
func goal() -> Dictionary:
	if not ui.sim is Sim or ui.sim.swim.first == 0:
		return {}
	var raft := SwimRules.find(ui.sim, ui.sim.swim.first)
	if raft.is_empty():
		return {}
	var names := _names(raft)
	var one := SwimRules.people(ui.sim, raft).size() == 1 # "Greta Vogel and 2 others" is one line, but three people
	var who := names[0] if names.size() == 1 else "%d people" % raft.who.size()
	var place := "wait%s %s" % ["s" if one else "", SwimRules.where(ui.sim, raft)] if raft.isle != "" else "%s in the water" % ("is" if one else "are")
	var out := {"id": "rescue", "text": "%s %s. Open the map (key {to_map}) and send a boat" % [who, place], "map": "%s %s. Right click the orange mark to send a boat" % [who, place],
		"why": "A gunboat, a lifter or your ship takes people on board. They come back better at their job"}
	var h := helper(raft)
	if not h.is_empty() and h.going:
		out.text = "Your %s goes to %s. It does the rest alone" % ["ship" if h.unit.type == "carrier" else h.unit.base.low_name, who]
		out.erase("map")
	elif h.is_empty() or h.time > raft.until - ui.sim.t:
		out.text = "%s %s, and no boat is near enough" % [who, place]
		out.why = "Keep a gunboat near your planes and tanks. Without an order it helps alone"
		out.erase("map")
	return out
