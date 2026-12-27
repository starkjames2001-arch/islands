class_name UiMap
extends Control
## The transparent layer over the 3D view from above: marks, names, routes, and all pointer work of the map.
## Far away it is a chart with icons. Near, the icons fade and the models show.

const T := preload("res://ui/theme.gd")
const D := preload("res://ui/draw.gd")
const DRAG := 7.0 ## pixels before a click becomes a drag
const PAN := 33.0 ## Godot gives two-finger movement in steps of 0.03 of a pixel on a Mac

var ui: Ui
var ppm := 1.0 ## pixels for one metre in the middle of the screen
var near := 0.0 ## 0 = chart, 1 = the models are large enough to read
var mouse := Vector2(-1, -1)
var inside := false
var hover: Ent = null
var hover_isle: Object = null
var hover_wreck := {}
var marks: Array[Dictionary] = [] ## own and enemy things on the screen now: {e, p, n, list}
var blocks: Array[Dictionary] = [] ## buildings with an icon now: {b, p, p0}
var labels := {} ## island id -> Rect2

var _press := Vector2.ZERO
var _held := false
var _box := false
var _twice := false
var _mid := false
var _shift := false
var _fx: Array[Dictionary] = []
var _pings: Array[Dictionary] = []
var _coast := {}
var _hint := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_NONE
	mouse_entered.connect(func(): inside = true)
	mouse_exited.connect(func(): inside = false)


func sync(dt: float) -> void:
	_scale()
	for l in [_fx, _pings]:
		for i in range(l.size() - 1, -1, -1):
			l[i].t += dt
			if l[i].t > l[i].life:
				l.remove_at(i)
	_collect()
	if inside and not _box:
		_find()
	else:
		hover = null
		hover_isle = null
		hover_wreck = {}
	ui.placer.sync()
	queue_redraw()


func _scale() -> void:
	var g = ui.ground(size / 2)
	if g == null:
		return
	var p = ui.project(g.x, 0, g.y)
	var a = ui.project(g.x + 40, 0, g.y)
	var b = ui.project(g.x, 0, g.y + 40)
	if p != null and a != null and b != null:
		ppm = maxf(p.distance_to(a), p.distance_to(b)) / 40.0
		near = smoothstep(2.4, 5.0, ppm)


# ---------- what is on the screen ----------
func _collect() -> void:
	marks.clear()
	var join := 34.0 * (1.0 - near)
	var screen := Rect2(Vector2.ZERO, size).grow(30)
	for e: Ent in ui.sim.units:
		if e.deck or e.below or e.type == "robot" or e.side == 1 and not ui.sim.visible(e):
			continue
		var g := ui.at(e)
		var p = ui.project(g.x, ui.height(e) + 2.0, g.y)
		if p == null or not screen.has_point(p):
			continue
		var into = null
		if e.type != "carrier":
			for m in marks:
				if m.e.side == e.side and m.e.type != "carrier" and m.p0.distance_squared_to(p) < join * join:
					into = m
					break
		if into:
			into.list.append(e)
		else:
			marks.append({"e": e, "p": p, "p0": p, "list": [e]})
	for m in marks:
		if m.list.size() > 1: # the middle of the group, and the icon of the most common type
			var sum := Vector2.ZERO
			var n := {}
			for e: Ent in m.list:
				var g := ui.at(e)
				var p = ui.project(g.x, ui.height(e) + 2.0, g.y)
				sum += p if p != null else m.p0
				n[e.type] = n.get(e.type, 0) + 1
			m.p = sum / m.list.size()
			for e: Ent in m.list:
				if n[e.type] > n[m.e.type]:
					m.e = e
	for i in range(marks.size() - 1, 0, -1): # two groups that came too near to each other become one
		var m := marks[i]
		for j in i:
			var o := marks[j]
			if o.e.side == m.e.side and o.e.type != "carrier" and m.e.type != "carrier" and o.p.distance_to(m.p) < join:
				o.p = (o.p * o.list.size() + m.p * m.list.size()) / (o.list.size() + m.list.size())
				o.list.append_array(m.list)
				marks.remove_at(i)
				break
	_spread()


## Icons that would cover each other move apart, until the models are large enough to read. A thin line shows the true place.
func _spread() -> void:
	blocks.clear()
	for m in marks:
		m.p0 = m.p
		m.half = Vector2(21, 26) if m.e.type == "carrier" else Vector2(18, 22)
	if ppm > 0.75:
		for b: Ent in ui.sim.buildings:
			if not b.known:
				continue
			var p = ui.project(b.x, ui.height(b) + 4 + 8 * near, b.z)
			if p != null and Rect2(Vector2.ZERO, size).grow(30).has_point(p):
				blocks.append({"b": b, "p": p, "p0": p, "half": Vector2(12, 14)})
	if near > 0.98:
		return
	var all: Array = marks + blocks
	var pairs := []
	for i in all.size():
		for j in i:
			if all[i].p0.distance_squared_to(all[j].p0) < 8100.0:
				pairs.append([all[i], all[j]])
	for n in 12:
		var still := true
		for q: Array in pairs:
			var a: Dictionary = q[0]
			var b: Dictionary = q[1]
			var d: Vector2 = a.p - b.p
			var over: Vector2 = a.half + b.half - d.abs()
			if over.x <= 0.5 or over.y <= 0.5:
				continue
			still = false
			var push := Vector2((1.0 if d.x >= 0 else -1.0) * over.x, 0) if over.x < over.y else Vector2(0, (1.0 if d.y >= 0 else -1.0) * over.y)
			# buildings and the carrier hold their place better than units
			var ka := 0.25 if a.has("b") or a.e.type == "carrier" else 0.75
			var kb := 0.25 if b.has("b") or b.e.type == "carrier" else 0.75
			a.p += push * ka / (ka + kb)
			b.p -= push * kb / (ka + kb)
		if still:
			break
	for m in all:
		m.p = m.p0.lerp(m.p0 + (m.p - m.p0).limit_length(80), 1.0 - near)


func _reach(e: Ent) -> float:
	return maxf(20.0 if e.type != "carrier" else 26.0, e.r * ppm * (1.6 if e.type == "carrier" else 1.2))


## The thing under the pointer. Units first, then buildings, then islands.
func _find() -> void:
	hover = null
	hover_isle = null
	hover_wreck = {}
	var best := 1.0
	for m in marks:
		var d: float = m.p.distance_to(mouse) / _reach(m.e)
		if d < best:
			best = d
			hover = m.e
	if hover:
		return
	for q in blocks:
		if ppm >= 0.9 and q.p.distance_to(mouse) < maxf(14, q.b.r * ppm):
			hover = q.b
			return
	for w: Dictionary in ui.wrecks():
		var p = ui.project(w.x, 4.0, w.z)
		if p != null and p.distance_to(mouse) < 24.0:
			hover_wreck = w
			return
	for id in labels:
		if labels[id].has_point(mouse):
			hover_isle = ui.sim.island(id)
			hover = null
			return
	var g = ui.ground(mouse)
	if g != null:
		hover_isle = ui.island_at(g.x, g.y)


func mark(x: float, z: float, red: bool, list: Array) -> void:
	var from := PackedVector2Array()
	for e: Ent in list:
		var q := ui.at(e if not ui.aboard.has(e.id) else ui.carrier())
		if not from.has(q) and from.size() < 12:
			from.append(q)
	_fx.append({"x": x, "z": z, "red": red, "from": from, "t": 0.0, "life": 1.3})


func ping(x: float, z: float) -> void:
	for p in _pings:
		if Rules.dist(p.x, p.z, x, z) < 40:
			return
	_pings.append({"x": x, "z": z, "t": 0.0, "life": 3.0})


# ---------- pointer ----------
func _gui_input(ev: InputEvent) -> void:
	if ui.sim == null:
		return
	if ev is InputEventPanGesture:
		ui.map_pan.emit(ev.delta * PAN)
		accept_event()
	elif ev is InputEventMagnifyGesture:
		ui.map_zoom.emit(ev.factor, ev.position)
		accept_event()
	elif ev is InputEventMouseMotion:
		mouse = ev.position
		inside = true
		if _mid:
			ui.map_pan.emit(-ev.relative)
		elif _held and _press.distance_to(mouse) > DRAG:
			_box = true
	elif ev is InputEventMouseButton:
		mouse = ev.position
		_button(ev)
		accept_event()


func _button(b: InputEventMouseButton) -> void:
	match b.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if b.pressed:
				var f := 1.0 + 0.16 * (b.factor if b.factor > 0 else 1.0)
				ui.map_zoom.emit(f if b.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / f, mouse)
		MOUSE_BUTTON_MIDDLE:
			_mid = b.pressed
		MOUSE_BUTTON_RIGHT:
			if b.pressed:
				_order(b.shift_pressed)
		MOUSE_BUTTON_LEFT:
			if b.pressed and b.ctrl_pressed: # Control and click is a right click on a Mac
				_order(b.shift_pressed)
			elif b.pressed and ui.placer.active():
				ui.placer.press()
			elif ui.placer.held:
				ui.placer.release(b.shift_pressed)
			elif b.pressed:
				_held = true
				_box = false
				_press = mouse
				_shift = b.shift_pressed
				_twice = b.double_click
			elif _held:
				_held = false
				if _box:
					_box = false
					_select_box(Rect2(_press, Vector2.ZERO).expand(mouse), b.shift_pressed or _shift)
				else:
					_click(b.shift_pressed or _shift)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_held = false
		_box = false
		_mid = false
		ui.placer.held = false


func _click(add: bool) -> void:
	_collect()
	_find()
	if ui.armed == "missile":
		if hover and hover.side != 0:
			var target := hover
			if ui.result(ui.sim.fire_missile(0, target.id)):
				ui.armed = ""
				mark(target.x, target.z, true, [ui.carrier()])
				ui.toast("Missile on its way to the %s." % Ui.title(target).to_lower(), "info", target)
		else:
			ui.result("Click an enemy.")
		return
	if hover and hover.side == 0 and hover.kind == "unit":
		var ids := []
		if _twice:
			for e: Ent in ui.sim.units:
				if e.side == 0 and e.type == hover.type and not e.deck and _on_screen(e):
					ids.append(e.id)
			ui.select(ids, add)
			return
		for m in marks:
			if m.e == hover:
				for e in m.list:
					ids.append(e.id)
		ui.select(ids, add)
	elif hover and hover.kind == "building":
		ui.open_island(hover.island)
	elif hover_isle:
		ui.open_island(hover_isle.id)
	elif hover_wreck: # the ship is what goes there: select it, then a right click sends it
		ui.select([ui.carrier().id])
	elif not add:
		ui.select([])


func _on_screen(e: Ent) -> bool:
	var p = ui.project(e.x, ui.height(e), e.z)
	return p != null and Rect2(Vector2.ZERO, size).has_point(p)


func _select_box(r: Rect2, add: bool) -> void:
	var ids := []
	var ship := 0
	for e: Ent in ui.sim.units:
		if e.side != 0 or e.deck or e.below or e.type in ["robot", "barge"]:
			continue
		var p = ui.project(e.x, ui.height(e) + 2.0, e.z)
		if p != null and r.has_point(p):
			if e.type == "carrier":
				ship = e.id
			else:
				ids.append(e.id)
	if ids.is_empty() and ship: # the ship goes into a box only when it is alone there
		ids.append(ship)
	if add: # a box adds, it never takes away
		ids = ids.filter(func(id): return not ui.sel.has(id))
		if ids.is_empty():
			return
	ui.select(ids, add)


func _order(add: bool) -> void:
	if ui.placer.active():
		ui.placer.stop()
		return
	if ui.armed != "":
		ui.armed = ""
		return
	if ui.sel.is_empty():
		_collect()
		_find()
		if hover_wreck and hover == null: # only the ship can use a wreck
			_sail(hover_wreck)
			return
		ui.result("Select units first: click them, or drag a box.")
		return
	_collect()
	_find()
	var g = ui.ground(mouse)
	if hover:
		ui.command(hover.x, hover.z, hover, add)
	elif hover_isle and (g == null or labels.has(hover_isle.id) and labels[hover_isle.id].has_point(mouse)):
		ui.command(hover_isle.x, hover_isle.z, null, add)
	elif hover_wreck and ui.sel.has(ui.carrier().id):
		_sail(hover_wreck)
	elif g != null:
		ui.command(g.x, g.y, null, add)


## The ship stops next to the wreck, on its own side of it.
func _sail(w: Dictionary) -> void:
	var c := ui.carrier()
	var d := Vector2(c.x - w.x, c.z - w.z).limit_length(38.0)
	if ui.result(ui.sim.sail_to(w.x + d.x, w.z + d.y)):
		ui.used["order"] = true
		mark(w.x, w.z, false, [c])


## What a right click does here: [text, icon, colour]
func intent() -> Array:
	if ui.placer.active():
		return ui.placer.words()
	if ui.armed == "missile":
		if hover and hover.side != 0:
			return ["Fire at the %s" % Ui.title(hover).to_lower(), "missile", T.DANGER]
		return ["Click an enemy", "missile", T.MUTED]
	var l := ui.selected()
	if hover_wreck and hover == null and (l.is_empty() or ui.sel.has(ui.carrier().id)):
		return ["Right click: sail there, about %d Steel" % roundi(hover_wreck.get("steel", 0.0)), "steel", T.TEAL]
	if l.is_empty():
		return []
	var air := false
	var lift := false
	var tank := false
	var ship := false
	var all_ship := true
	for u in l:
		air = air or u.type in ["scout", "striker"]
		lift = lift or u.type == "lifter"
		tank = tank or u.lands()
		ship = ship or u.type == "carrier"
		all_ship = all_ship and u.type == "carrier"
	if hover:
		if hover.side == 0:
			if hover.type == "carrier" and not all_ship:
				return ["Return to carrier", "home", T.TEAL]
			if hover.type == "barge" and l.any(func(u: Ent) -> bool: return u.type == "gunboat"):
				return ["Protect this supply boat", "shield", T.TEAL]
			if lift and hover.lands():
				return ["Pick up the %s" % Ui.title(hover).to_lower(), "lifter", T.TEAL]
			if tank and hover.type == "trench":
				return ["Take cover in the trench", "trench", T.TEAL]
		elif ui.sim.shielded(hover):
			return ["Shield is on. Take Kettle first", "shield", T.MUTED]
		else:
			return ["Attack %s" % Ui.title(hover).to_lower(), "attack", T.DANGER]
	var i := hover_isle
	if i:
		if tank and i.known != 0:
			return ["Take %s" % i.name, "take", T.ORANGE_HI]
		if lift:
			return ["Land a unit on %s" % i.name, "lifter", T.ORANGE_HI]
		if air:
			return ["Fly to %s" % i.name, "move", T.TEAL]
		if not tank:
			return ["Go near %s" % i.name, "move", T.TEAL]
		return ["Move to %s" % i.name, "move", T.TEAL]
	return ["Sail here" if all_ship else "Fly here" if air and not tank else "Move here", "move", T.TEAL]


# ---------- drawing ----------
func _draw() -> void:
	if ui == null or ui.sim == null or not ui.view.has("project"):
		return
	_grid()
	labels.clear()
	for i in ui.sim.islands:
		_island(i)
	_lines()
	for q in blocks:
		_tie(q)
	for m in marks:
		_tie(m)
	for q in blocks:
		_building(q.b, q.p)
	for w: Dictionary in ui.wrecks():
		_wreck(w)
	_boats()
	_selected()
	for i in ui.sim.islands:
		_label(i)
	for m in ui.sim.missiles:
		if m.side == 0 or ui.sim.visible(m):
			_shot(m, T.ORANGE_HI if m.side == 0 else T.DANGER)
	if ui.sim.get("torps") is Array:
		for m in ui.sim.torps:
			if m.side == 0 or ui.sim.visible(m):
				_shot(m, T.ORANGE_HI if m.side == 0 else T.DANGER)
	for m in marks:
		_mark(m)
	_effects()
	_place()
	if _box:
		var r := Rect2(_press, Vector2.ZERO).expand(mouse)
		draw_rect(r, Color(T.TEAL, 0.12))
		draw_rect(r, T.TEAL, false, 1.5)
	elif inside:
		_pointer()
	_nature()
	_help()


func _grid() -> void:
	var a := 0.10 * (1.0 - smoothstep(0.8, 2.0, ppm))
	if a < 0.01:
		return
	for i in range(0, 7):
		var p = ui.project(i * 400.0, 0, 0)
		var q = ui.project(i * 400.0, 0, Rules.MAP_H)
		if p != null and q != null:
			draw_line(p, q, Color(T.TEXT, a * (2.0 if i in [0, 6] else 1.0)), 1)
	for i in range(0, 5):
		var p = ui.project(0, 0, i * 400.0)
		var q = ui.project(Rules.MAP_W, 0, i * 400.0)
		if p != null and q != null:
			draw_line(p, q, Color(T.TEXT, a * (2.0 if i in [0, 4] else 1.0)), 1)


## The thing that happens on an island now: the marked zone, the places where lava falls, and a name with the seconds.
func _nature() -> void:
	var n = ui.sim.get("nature")
	if not n is Dictionary or n.get("kind", "") == "":
		return
	var good: bool = n.kind == "signal"
	var c := T.ORANGE_HI if good else T.DANGER
	var one: Object = ui.sim.island(n.island)
	if n.r > 0.0:
		_ring(n.x, n.z, n.r, Color(c, 0.6 + 0.35 * sin(ui.time * 5.0)), 2.5, 44, ui.view.height.call(n.x, n.z) if ui.view.has("height") else 0.5)
	for f: Dictionary in n.falls:
		var y: float = ui.view.height.call(f.x, f.z) if ui.view.has("height") else 0.5
		_ring(f.x, f.z, Nature.BOMB_R, Color(T.DANGER, 0.9), 2.0, 24, y)
		_ring(f.x, f.z, Nature.BOMB_R * clampf((f.at - ui.sim.t) / Nature.BOMB_TIME, 0.05, 1.0), Color(T.DANGER, 0.6), 1.5, 24, y)
	if labels.has(one.id):
		var r: Rect2 = labels[one.id]
		var left: float = n.at + Nature.WARN - ui.sim.t if n.stage == "warn" else n.end - ui.sim.t
		var row: Dictionary = Nature.KINDS[n.kind]
		var text := ("%s in %d s" if n.stage == "warn" else "%s, %d s") % [row.name, maxi(0, ceili(left))]
		D.chip(self, Vector2(r.get_center().x, r.position.y - 11 * T.k), text, "nature" if not good else "star", c, 16, Color(T.BG, 0.9))


func _ring(x: float, z: float, r: float, color: Color, w := 1.5, n := 44, y := 0.5) -> void:
	var pts := PackedVector2Array()
	for k in n + 1:
		var p = ui.project(x + cos(TAU * k / n) * r, y, z + sin(TAU * k / n) * r)
		if p == null:
			return
		pts.append(p)
	draw_polyline(pts, color, w, true)


func _island(i: Object) -> void:
	if not _coast.has(i.id):
		var l := PackedVector2Array()
		for k in 96:
			var th := TAU * k / 96
			l.append(Vector2(i.x, i.z) + Vector2.from_angle(th) * (Rules.shore(i.x, i.z, i.r, th) + 3))
		_coast[i.id] = l
	var pts := PackedVector2Array()
	var y := 1e9
	var low := -1e9
	for q in _coast[i.id]:
		var p = ui.project(q.x, 0, q.y)
		if p == null:
			return
		pts.append(p)
		y = minf(y, p.y)
		low = maxf(low, p.y)
	i.set_meta("bottom", low)
	i.set_meta("top", y) # the name stands above the north coast
	var c := T.side_color(i.known)
	var open: bool = ui.isle == i.id
	var hot: bool = hover_isle == i
	var a := 0.75 if open or hot else 0.5 * (1.0 - near)
	if a > 0.02:
		draw_colored_polygon(pts, Color(c, 0.13 * (1.0 - near) + (0.08 if hot or open else 0.0)))
		pts.append(pts[0])
		draw_polyline(pts, Color(T.TEXT if open else c, a), 2.0 if open or hot else 1.5, true)
	if open or hot and ui.sel.size():
		for b: Ent in ui.sim.buildings: # how far its guns reach
			if b.island == i.id and b.known and b.side != 0 and b.type in ["tower", "flak", "trench"] and not i.silent.has(b.id):
				_ring(b.x, b.z, Rules.BUILDINGS[b.type].range * Traits.reach(b), Color(T.DANGER, 0.55))


## The building in the hand of the player: the ground that it takes, how far it shoots, and the direction it faces.
func _place() -> void:
	var q := ui.placer
	if not q.active() or not q.on:
		return
	var c := T.TEAL if q.why == "" else T.DANGER
	var y: float = ui.view.height.call(q.x, q.z) + 0.4 if ui.view.has("height") else 0.5
	for f in SiteRules.circles(q.type, q.x, q.z, q.a):
		_ring(f.x, f.y, f.z, Color(c, 0.9), 2.0, 28, y)
	var reach: float = Rules.BUILDINGS[q.type].get("range", 0.0)
	if reach > 0.0:
		_ring(q.x, q.z, reach, Color(c, 0.6), 1.5, 60)
		for b: Ent in ui.sim.buildings: # what the other guns here already cover
			if b.island == q.isle and b.side == 0 and Rules.BUILDINGS[b.type].get("range", 0.0) > 0.0:
				_ring(b.x, b.z, Rules.BUILDINGS[b.type].range * Traits.reach(b), Color(T.TEXT, 0.25), 1.2)
	var from = ui.project(q.x, y, q.z)
	var to = ui.project(q.x + cos(q.a) * 13.0, y, q.z + sin(q.a) * 13.0)
	if from != null and to != null and q.type in ["trench", "house"] and from.distance_to(to) > 8.0:
		var way: Vector2 = (to - from).normalized()
		draw_line(from, to, Color(c, 0.9), 2.5, true)
		draw_colored_polygon(PackedVector2Array([to + way * 9, to + way.orthogonal() * 6, to - way.orthogonal() * 6]), c)


func shields(i: Object) -> int:
	if i.known == null:
		return i.level
	if i.known == 0:
		return 0
	var tower := 0
	var flak := 0
	for b: Ent in ui.sim.buildings:
		if b.island == i.id and b.known and b.side != 0:
			tower += int(b.type == "tower")
			flak += int(b.type == "flak")
	return 3 if flak > 1 or flak and tower > 2 else 2 if flak or tower > 1 else 1


func _label(i: Object) -> void:
	var p = ui.project(i.x, 0, i.z)
	if p == null or not i.has_meta("top"):
		return
	var c := T.side_color(i.known)
	var n := shields(i)
	var is_goal: bool = ui.goals.isle == i.id
	var w := D.width(i.name, 18, "title")
	var ih := 16.0 * T.k
	var h := roundf(27 * T.k)
	var job := _badge(i)
	var bw := ih + 12 if job != "" else 0.0
	var full := roundf(w + ih + 25 + n * 13 + (4 if n else 0) + bw)
	var y := maxf(float(i.get_meta("top")) - h - 6, T.u(T.TOP) + 6)
	if near > 0.5 and not Rect2(Vector2.ZERO, size).has_point(p) and float(i.get_meta("top")) < 0:
		if p.x < -i.r * ppm or p.x > size.x + i.r * ppm or p.y < -i.r * ppm:
			return
	var r := Rect2(roundf(p.x - full / 2), roundf(y), full, h)
	var r2 := Rect2(r.position.x, float(i.get_meta("bottom")) + 8, full, h)
	var under: bool = i.get_meta("under", false) # the name changes to the other side of the island when units stand on it
	if near < 0.1 and _busy(r2 if under else r) and not _busy(r if under else r2):
		under = not under
		i.set_meta("under", under)
	if under and near < 0.1:
		r = r2
	if ui.side.panel.visible and r.intersects(ui.side.panel.get_rect()): # not half under the card
		if p.x > ui.side.panel.position.x:
			labels.erase(i.id)
			return
		r.position.x = ui.side.panel.position.x - full - 6
	labels[i.id] = r.grow_individual(0, 6, 0, 6)
	var hot: bool = hover_isle == i or ui.isle == i.id
	draw_rect(r, Color(T.RAISED_HI if hot else T.BG, 0.94 if hot else 0.8))
	draw_rect(Rect2(r.position, Vector2(4, h)), c)
	if is_goal:
		draw_rect(r.grow(3), Color(T.ORANGE_HI, 0.6 + 0.4 * sin(ui.time * 4)), false, 2)
	var my := r.position.y + h / 2
	D.icon(self, Vector2(r.position.x + 11 + ih / 2, my), i.res, ih, T.MUTED)
	D.text(self, Vector2(r.position.x + 18 + ih, my), i.name, 18, T.TEXT, "title")
	if job != "": # what the island does: a stronghold or a port
		var at := Vector2(r.position.x + 21 + ih + w + ih / 2 + 7, my)
		draw_rect(Rect2(at - Vector2(ih, ih) / 2 - Vector2(3, 3), Vector2(ih + 6, ih + 6)), Color(c, 0.35 if i.known == 0 and i.job_t > 0.0 else 0.9))
		D.icon(self, at, UiSupplies.JOB_ICON[job], ih, T.ON_ORANGE if i.known == 0 else Color.WHITE)
	for k in n:
		D.icon(self, Vector2(r.end.x - 12 - k * 13, my), "shield", 11, Color("e8c25a") if i.known != null else T.FAINT)
	if i.cap > 0.01 and i.cap < 1:
		var cc := T.ORANGE if i.cap_side == 0 else T.ENEMY
		D.bar(self, Rect2(r.position.x, r.end.y + 2, full, 5), i.cap, cc)


## "hold" or "port" for the sign next to the name, or "". The job of an enemy island as the player saw it last.
func _badge(i: Object) -> String:
	var job: String = i.known_job if i.known != 0 else i.job if ui.sim.has_pump(i) else ""
	return job if job == "hold" or job == "port" else ""


## One thin line from each own island to the place where its boat unloads. Red for a while after the enemy sank its boat.
func _lines() -> void:
	var c := ui.at(ui.carrier())
	for i in ui.sim.islands:
		if i.known != 0 or i.owner != 0 or IsleRoles.active(ui.sim, i) in ["", "port"]:
			continue
		var port: Object = SupplyRules.unloads_at(ui.sim, i)
		var from = ui.project(i.dock_at.x, 0, i.dock_at.y)
		var to = ui.project(c.x, 0, c.y) if port == null else ui.project(port.dock_at.x, 0, port.dock_at.y)
		if from == null or to == null:
			continue
		var bad: bool = ui.sim.t - i.lost_t < IsleRoles.RED
		draw_line(from, to, Color(T.DANGER, 0.95) if bad else Color(T.ORANGE_HI, 0.5), 2.5 if bad else 1.5, true)


func _busy(r: Rect2) -> bool:
	var big := r.grow(13)
	for m in marks:
		if big.has_point(m.p):
			return true
	return r.end.y > size.y - T.EDGE - ui.tray.height()


## The line from an icon that moved aside to its true place
func _tie(q: Dictionary) -> void:
	if near < 0.9 and q.p.distance_to(q.p0) > 9 and (q.has("e") or ppm > 0.9):
		var c := Color(T.TEXT, 0.7 * (1.0 - near))
		draw_line(q.p, q.p0, Color(0, 0, 0, 0.35 * (1.0 - near)), 3.5, true)
		draw_line(q.p, q.p0, c, 1.5, true)
		draw_circle(q.p0, 2.5, c, true, -1, true)


func _building(b: Ent, p: Vector2) -> void:
	var a := smoothstep(0.75, 1.1, ppm) * (1.0 - near)
	var hurt := b.hp < b.hp_max * 0.98
	var work := b.prog < 1
	if a < 0.05 and not (near > 0.5 and (hurt or work or hover == b)):
		return
	var c := T.side_color(b.side)
	if a > 0.05:
		var s := 20.0
		var r := Rect2((p - Vector2(s, s) / 2).round(), Vector2(s, s))
		var silent := IsleRoles.is_silent(ui.sim, b)
		draw_rect(r, Color(T.BG, 0.85 * a))
		draw_rect(r, Color(c if not silent else T.FAINT, a), false, 1.5)
		D.icon(self, p, b.type, 14, Color(T.TEXT if not silent else T.FAINT, a))
		if silent: # crossed out
			draw_line(r.position + Vector2(2, s - 2), r.position + Vector2(s - 2, 2), Color(T.DANGER, a), 2.0, true)
	if work:
		D.bar(self, Rect2(p.x - 13, p.y + 13, 26, 4), b.prog, T.TEAL)
	elif hurt:
		D.bar(self, Rect2(p.x - 13, p.y + 13, 26, 4), b.hp / b.hp_max, UiKit.hp_color(b.hp / b.hp_max))


func _wreck(w: Dictionary) -> void:
	var p = ui.project(w.x, 4.0, w.z)
	if p == null or not Rect2(Vector2.ZERO, size).grow(30).has_point(p):
		return
	var hot: bool = not hover_wreck.is_empty() and hover_wreck.x == w.x and hover_wreck.z == w.z
	var r := Rect2((p - Vector2(13, 13)).round(), Vector2(26, 26))
	draw_rect(r, Color(T.BG, 0.9))
	draw_rect(r, T.TEXT if hot else T.MUTED, false, 1.5)
	D.icon(self, p, "wreck", 18, T.TEXT)
	var got: float = w.get("found", 0.0)
	if got > 0.0:
		D.bar(self, Rect2(p.x - 13, p.y + 16, 26, 5), got, T.TEAL)
	if ppm > 0.55 or hot:
		var y: float = p.y + (32.0 if got > 0.0 else 26.0)
		D.text(self, Vector2(p.x, y), w.get("name", "Wreck"), 16, T.TEXT, "cond", 0.5, 0.5, true)
		D.text(self, Vector2(p.x, y + 17 * T.k), "about %d Steel" % roundi(w.get("steel", 0.0)), 16, T.MUTED, "cond", 0.5, 0.5, true)


func _shot(m: Variant, c: Color) -> void:
	var p = ui.project(m.x, 20, m.z)
	var q = ui.project(m.x + cos(m.a) * 20, 20, m.z + sin(m.a) * 20)
	if p == null or q == null or p.distance_to(q) < 0.1:
		return
	var f: Vector2 = (q - p).normalized()
	draw_line(p - f * 16, p, Color(c, 0.6), 2)
	draw_colored_polygon(PackedVector2Array([p + f * 10, p + f.orthogonal() * 5 - f * 4, p - f.orthogonal() * 5 - f * 4]), c)


func _mark(m: Dictionary) -> void:
	var e: Ent = m.e
	var p: Vector2 = m.p
	var c := T.ORANGE if e.side == 0 else T.ENEMY
	var on := false
	var hp := 0.0
	for u: Ent in m.list:
		on = on or ui.sel.has(u.id)
		hp += u.hp / u.hp_max
	hp /= m.list.size()
	var n: int = m.list.size()
	var hot: bool = hover != null and m.list.has(hover)
	var ship := e.type == "carrier"
	var a := 1.0 - (smoothstep(1.2, 2.4, ppm) if ship else near)
	var s := 34.0 if ship else 27.0
	if a > 0.05:
		var r := Rect2((p - Vector2(s, s) / 2).round(), Vector2(s, s))
		# a small point shows where it goes
		var q = ui.project(e.x + cos(e.a) * 30, ui.height(e) + 2, e.z + sin(e.a) * 30)
		if q != null and n == 1 and m.p0.distance_to(q) > 0.5:
			var f: Vector2 = (q - m.p0).normalized()
			var k := s / 2 / maxf(absf(f.x), absf(f.y)) + 1
			draw_colored_polygon(PackedVector2Array([p + f * (k + 6), p + f * k + f.orthogonal() * 6, p + f * k - f.orthogonal() * 6]), Color(c, a))
		draw_rect(r, Color(c, a))
		draw_rect(r.grow(-2), Color(T.BG if not on else Color("2b1a0d"), 0.88 * a))
		D.icon(self, p, UiIcons.of(e), s - 9, Color(T.TEXT if e.side == 0 else Color("ffc9c2"), a))
		if on or hot:
			draw_rect(r.grow(3), Color(Color.WHITE if on else T.TEXT, a if on else 0.5 * a), false, 2)
		if n > 1:
			var w := D.width(str(n), 15, "num") + 9
			var b := Rect2(Vector2(r.end.x - w + 9, r.position.y - 9).round(), Vector2(w, 18 * T.k))
			draw_rect(b, c)
			D.text(self, b.get_center(), str(n), 16, T.ON_ORANGE if e.side == 0 else Color.WHITE, "num", 0.5)
	if a < 0.95:
		if on:
			for u: Ent in m.list:
				if ui.sel.has(u.id):
					var g := ui.at(u)
					_ring(g.x, g.y, u.r * (1.7 if u.type != "carrier" else 1.9), Color(1, 1, 1, 0.9 * (1 - a)), 2, 28, ui.height(u))
		else:
			var up := p - Vector2(0, maxf(12, e.r * ppm * 0.9))
			draw_colored_polygon(PackedVector2Array([up, up + Vector2(-6, -9), up + Vector2(6, -9)]), Color(c, 1 - a))
	if hp < 0.98 or on or hot:
		var y := p.y + s / 2 + 4 if a > 0.5 else p.y - maxf(12, e.r * ppm * 0.9) - 17
		D.bar(self, Rect2(roundf(p.x - 15), roundf(y), 30, 4), hp, UiKit.hp_color(hp))


## The load of each supply boat of the player, under it.
func _boats() -> void:
	for u: Ent in ui.sim.units:
		if u.type != "barge" or u.side != 0:
			continue
		var g := ui.at(u)
		var p = ui.project(g.x, 1.0, g.y)
		if p == null:
			continue
		if u.load >= 1.0:
			D.text(self, p + Vector2(0, 24 * T.k), "%d %s" % [int(u.load), SupplyRules.NAMES[u.cargo]], 16, T.TEXT, "cond", 0.5, 0.5, true)


## Routes and gun range of the selected units.
func _selected() -> void:
	var l := ui.selected()
	for u in l:
		var g := ui.at(u)
		var in_ship: bool = ui.aboard.has(u.id)
		if in_ship:
			continue
		var d := Ui.spec(u)
		if d.get("range", 0.0) > 0 and l.size() <= 2:
			_ring(g.x, g.y, d.range, Color(T.TEXT, 0.35), 1.2)
		var pts := PackedVector2Array()
		var p0 = ui.project(g.x, ui.height(u), g.y)
		if p0 == null:
			continue
		pts.append(p0)
		for q in u.path:
			var p = ui.project(q.x, 0, q.y)
			if p != null:
				pts.append(p)
		var red := false
		var at = _goal(u.order)
		if at != null:
			red = u.order.t == "attack"
			var p = ui.project(at.x, 0, at.y)
			if p != null and p.distance_to(pts[-1]) > 4:
				pts.append(p)
		var c := T.DANGER if red else T.TEAL
		if pts.size() > 1:
			draw_polyline(pts, Color(c, 0.55), 1.5, true)
			draw_circle(pts[-1], 3.5, c)
		for o in u.next:
			at = _goal(o)
			var p = ui.project(at.x, 0, at.y) if at != null else null
			if p != null:
				draw_line(pts[-1], p, Color(T.TEAL, 0.35), 1.5, true)
				draw_circle(p, 3.5, T.TEAL)
				pts.append(p)


func _goal(o: Dictionary) -> Variant:
	if o.has("target") and o.target is int:
		var e := ui.ent(o.target)
		return Vector2(e.x, e.z) if e else null
	return Vector2(o.x, o.z) if o.has("x") and o.has("z") else null


func _effects() -> void:
	for f in _fx:
		var k: float = f.t / f.life
		var c := T.DANGER if f.red else T.TEAL
		var p = ui.project(f.x, 0, f.z)
		if p == null:
			continue
		for q in f.from:
			var a = ui.project(q.x, 0, q.y)
			if a != null:
				draw_line(a, p, Color(c, 0.5 * (1 - k)), 2, true)
		var r := lerpf(26, 9, minf(1, k * 3))
		draw_arc(p, r, 0, TAU, 28, Color(c, 1 - k * k), 3, true)
		if f.red:
			for d in 4:
				var v := Vector2.from_angle(TAU * d / 4)
				draw_line(p + v * r * 0.6, p + v * (r + 8), Color(c, 1 - k * k), 3)
		else:
			draw_circle(p, 3.5, Color(c, 1 - k * k))
	for f in _pings:
		var p = ui.project(f.x, 0, f.z)
		if p != null:
			var k := fmod(f.t, 1.0)
			draw_arc(p, 14 + k * 30, 0, TAU, 32, Color(T.DANGER, 1 - k), 3, true)


func _pointer() -> void:
	var w := intent()
	if w.size():
		var at := mouse + Vector2(18, 26)
		var full := D.width(w[0], 16, "bold") + 50
		at.x = minf(at.x, size.x - full - 6)
		at.y = minf(at.y, size.y - 24)
		D.chip(self, at, w[0], w[1], w[2], 16, Color(T.BG, 0.92), 0.0)
		return
	if hover: # nothing is selected: say what it is
		var text := "%s, %d%%" % [Ui.title(hover), ceili(100 * hover.hp / hover.hp_max)]
		if IsleRoles.is_silent(ui.sim, hover):
			text += ", silent: too many guns for this island"
		for m in marks:
			if m.e == hover and m.list.size() > 1:
				text = "%d units" % m.list.size()
		if hover.side == 1:
			text = "Enemy " + text.to_lower() if not text[0].is_valid_int() else text.replace("units", "enemy units")
		D.chip(self, mouse + Vector2(18, 26), text, "", T.TEXT, 16, Color(T.BG, 0.92), 0.0)


## One line of help, only while it is needed.
func _help() -> void:
	var s := ""
	if ui.placer.active():
		s = ui.placer.help()
	elif ui.armed != "":
		s = "Click an enemy to fire. Esc: cancel"
	elif ui.sel.size() and not ui.used.has("order"):
		s = "Right click a place, an enemy or an island"
	elif ui.sel.is_empty() and ui.isle == "" and not ui.used.has("order"):
		s = "Click an island, or select units: click or drag"
	if s != "":
		D.chip(self, Vector2(size.x / 2, size.y - T.EDGE - ui.tray.height() - 26), s, "", T.TEXT, 16, T.PANEL_SOFT)
