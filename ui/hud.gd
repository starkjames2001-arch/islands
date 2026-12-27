class_name UiHud
extends Control
## The thin drawing over the 3D views: bridge, helm, weapons, vehicles and the camera of a plane.

const T := preload("res://ui/theme.gd")
const D := preload("res://ui/draw.gd")
const PROMPT := 0.68 ## height on the screen of "E use": under the sign that the player looks at
const HIT := Color("f0301c") ## the vehicle of the player was hit
const GAS := [["Back", -0.3], ["Stop", 0.0], ["Slow", 0.33], ["Half", 0.66], ["Full", 1.0]]

var ui: Ui
var hit_t := 9.0
var hit_dead := false
var struck: Array = [] ## hits on the driven vehicle: [heading to the attacker, seconds since then]
var struck_t := 9.0
var _mode := ""
var _since := 0.0
var _seen := {}
var _last := 0.0
var _yaw := 0.0
var _rects: Array[Rect2] = []
var _way_at := Vector3.ZERO ## the mark on the way glides from door to door


var plate := Rect2() ## the plate at the bottom, empty when there is none. The messages keep clear of it


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func event(e: Dictionary) -> void:
	if e.type == "hit":
		hit_t = 0
		hit_dead = e.get("dead", false)
	elif e.type == "struck":
		struck_t = 0.0
		var u = ui.view.get("driven")
		if e.at != null and u != null:
			var a := atan2(e.at.y - u.z, e.at.x - u.x)
			struck = struck.filter(func(q: Array) -> bool: return absf(Rules.turn_diff(q[0], a)) > 0.3)
			struck.append([a, 0.0])


func _draw() -> void:
	if ui == null or ui.sim == null:
		return
	var dt := ui.time - _last
	_last = ui.time
	plate = Rect2()
	hit_t += dt
	struck_t += dt
	if ui.mode != _mode:
		struck.clear()
		struck_t = 9.0
		_mode = ui.mode
		_since = 0
		_seen[_mode] = _seen.get(_mode, 0) + 1
	_since += dt
	var cam = ui.view.get("camera")
	if cam:
		var f: Vector3 = -cam.global_basis.z
		_yaw = atan2(f.z, f.x)
	var c := size / 2
	var spot = ui.view.get("top", {}).get("spot")
	if not (ui.mode == "vehicles" and spot is Dictionary) and ui.view.get("outside", true) and not ui.talk.open():
		_foe()
		_islands()
		_wrecks()
	match ui.mode:
		"bridge":
			_bridge(c)
		"helm":
			_dot(c)
			_helm()
		"weapons":
			_weapons(c)
		"vehicles":
			if spot is Dictionary:
				_spot(c, spot)
			else:
				_vehicle(c)
	_threat(c)
	_struck(c, dt)
	if hit_t < 0.3:
		for s in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			draw_line(c + s * 8, c + s * 18, T.DANGER if hit_dead else Color.WHITE, 3, true)


# ---------- parts ----------
func _dot(c: Vector2) -> void:
	draw_circle(c, 3.6, Color(0, 0, 0, 0.45), true, -1, true)
	draw_circle(c, 2.2, Color(1, 1, 1, 0.9), true, -1, true)


## A key in a frame. Returns the width.
func _key(p: Vector2, s: String, size_ := 16.0) -> float:
	var w := maxf(D.width(s, size_, "num") + 14, 26 * T.k)
	var h := 26.0 * T.k
	var r := Rect2(roundf(p.x), roundf(p.y - h / 2), roundf(w), roundf(h))
	draw_rect(r, T.TEXT)
	D.text(self, r.get_center(), s, size_, T.BG, "num", 0.5)
	return w


## [[key, words], ...] on one dark plate, centred on p
func _keys(p: Vector2, list: Array) -> void:
	var w := 0.0
	list = list.map(func(k: Array) -> Array: return [Keys.fill(k[0]), k[1]])
	for k in list:
		w += maxf(D.width(k[0], 16, "num") + 14, 26 * T.k) + 8 + D.width(k[1], 16, "medium") + 22
	w -= 22
	var h := 40.0 * T.k
	draw_rect(Rect2(p.x - w / 2 - 10, p.y - h / 2, w + 20, h).abs(), T.PANEL_SOFT)
	var x := p.x - w / 2
	for k in list:
		x += _key(Vector2(x, p.y), k[0]) + 8
		x += D.text(self, Vector2(x, p.y), k[1], 16, T.TEXT, "medium") + 22


## The plate at the bottom centre. It goes a little to the left, or up, when the station strip has no room next to it.
func _plate(w: float, h: float, keys := true) -> Rect2:
	var y := size.y - T.EDGE - h
	var x := size.x / 2 - w / 2
	var over := x + w - (size.x - T.EDGE - ui.strip.width() - 12)
	if over > 90:
		y -= ui.strip.height() + 10
	elif over > 0:
		x -= over
	if ui.keycard.visible:
		x = minf(x, ui.keycard.panel.position.x - w - 12)
	var r := Rect2(roundf(x), roundf(y), roundf(w), roundf(h))
	draw_rect(r, T.PANEL)
	plate = r
	if keys and _help() and ui.view.get("aim_target") == null and Keys.HINTS.has(ui.keys_page()):
		_keys(Vector2(size.x / 2, r.position.y - 72 * T.k), Keys.HINTS[ui.keys_page()])
	return r


## The keys of a station: only the first times, and only for some seconds.
func _help() -> bool:
	return _since < 14 and _seen.get(_mode, 0) <= 3 and not ui.keys_on


## A name and a value under it. Returns the x of the next one.
func _cell(x: float, r: Rect2, name: String, value: String, w: float, color := T.TEXT, k := -1.0, bar := T.GOOD) -> float:
	var my := r.position.y
	D.text(self, Vector2(x, my + 17 * T.k), name, 16, T.MUTED)
	D.text(self, Vector2(x, my + 41 * T.k), value, 24, color, "num")
	if k >= 0:
		D.bar(self, Rect2(x, r.end.y - 12, w - 20, 4), k, bar)
	return x + w


func _islands() -> void:
	_rects.clear()
	var look = ui.view.get("look_island")
	var from = ui.view.get("camera")
	var o := Vector2(ui.carrier().x, ui.carrier().z)
	if from:
		o = Vector2(from.global_position.x, from.global_position.z)
	if look:
		_isle(look, o, true)
	var best: Object = null
	var bd := 1e9
	for i in ui.sim.islands:
		var d := Rules.dist(o.x, o.y, i.x, i.z)
		if d < bd and i != look and (ui.mode != "vehicles" or d > i.r * 1.3):
			bd = d
			best = i
	if best:
		_isle(best, o, false)
	if ui.goals.isle != "" and (look == null or ui.goals.isle != look.id) and (best == null or best.id != ui.goals.isle):
		_isle(ui.sim.island(ui.goals.isle), o, false)


## A wreck near the ship: its name, its Steel, and how much of it is on board.
func _wrecks() -> void:
	if ui.mode not in ["bridge", "helm"]:
		return
	var s := ui.carrier()
	for w: Dictionary in ui.wrecks():
		var d := Rules.dist(s.x, s.z, w.x, w.z)
		if d > 600.0:
			continue
		var p = ui.project(w.x, 16, w.z)
		if p == null or _hidden(w.x, 6, w.z) or p.x < 60 or p.x > size.x - 60:
			continue
		var got: float = w.get("found", 0.0)
		var words := "%s, %d Steel   %d m" % [w.get("name", "Wreck"), roundi(w.get("steel", 0.0)), roundi(d / 10) * 10]
		if d < 90.0:
			words = "Takes the Steel  %d%%" % int(got * 100.0) if absf(s.sp) < 5.0 else "Stop here to take %d Steel" % roundi(w.get("steel", 0.0))
		var at := Vector2(p.x, clampf(p.y, T.u(T.TOP) + 90, size.y * 0.66))
		if at.distance_to(size / 2) < 60.0:
			at.y = size.y / 2 - 70.0
		var r := D.chip(self, at, words, "steel", T.TEXT, 17, T.PANEL_SOFT)
		_rects.append(r)
		if got > 0.0:
			D.bar(self, Rect2(r.position.x, r.end.y + 2, r.size.x, 5), got, T.TEAL)


func _isle(i: Object, o: Vector2, bold: bool) -> void:
	var p = ui.project(i.x, 34, i.z)
	if p == null or p.x < 60 or p.x > size.x - 60:
		return
	var d := Rules.dist(o.x, o.y, i.x, i.z)
	if ui.mode == "vehicles" and d < i.r * 1.3 or _hidden(i.x, 12, i.z):
		return
	var far := "%d m" % (roundi(d / 10) * 10)
	var h := 28.0 * T.k
	var w := D.width(i.name, 18, "title") + D.width(far, 16, "cond") + 30
	var r := Rect2(roundf(p.x - w / 2), roundf(clampf(p.y - h - 8, T.u(T.TOP) + 60, size.y * 0.7)), w, h)
	if ui.mode == "bridge": # below the island: above it are the screens of the bridge. But not on the consoles
		var low = ui.project(i.x, 0, i.z)
		if low != null:
			r.position.y = roundf(clampf(minf(low.y + 10, _sill(i) - h - 6), T.u(T.TOP) + 60, size.y * 0.7))
	var c := size / 2
	if r.grow(36).has_point(c): # never on the crosshair
		r.position.y = roundf(c.y - 44 - h)
	for q in _rects:
		if q.intersects(r):
			return
	_rects.append(r)
	var goal: bool = ui.goals.isle == i.id
	draw_rect(r, Color(T.BG, 0.85 if bold else 0.6))
	draw_rect(Rect2(r.position, Vector2(4, h)), T.side_color(i.known))
	if goal:
		draw_rect(r.grow(2), T.ORANGE_HI, false, 1.5)
	var x := r.position.x + 12
	x += D.text(self, Vector2(x, r.position.y + h / 2), i.name, 18, T.TEXT, "title") + 8
	D.text(self, Vector2(x, r.position.y + h / 2), far, 16, T.MUTED, "cond")


func _hidden(x: float, y: float, z: float) -> bool:
	var f = ui.view.get("hidden")
	return f is Callable and f.is_valid() and f.call(x, y, z)


## On the bridge: where the consoles begin on the screen, in the direction of an island. Outside of the bridge: no limit.
func _sill(i: Object) -> float:
	var ship = ui.view.get("ship")
	var from = ui.view.get("camera")
	if not ship is Transform3D or from == null:
		return INF
	var eye: Vector3 = ship.affine_inverse() * from.global_position
	var room: Dictionary = ShipPlan.ROOMS.bridge
	if absf(eye.y - room.y - Bridge.EYE) > 0.5 or not room.r.has_point(Vector2(eye.x, eye.z)):
		return INF
	var to: Vector3 = ship.affine_inverse() * Vector3(i.x, 0, i.z) - eye
	var way := Vector2(to.x, to.z).normalized()
	var inner: Rect2 = room.r.grow(-1.0)
	var far := INF
	for k in 2:
		if absf(way[k]) > 0.001:
			far = minf(far, ((inner.end[k] if way[k] > 0 else inner.position[k]) - (eye.x if k == 0 else eye.z)) / way[k])
	far = maxf(far, 0.4)
	var at: Vector3 = ship * Vector3(eye.x + way.x * far, room.y + 1.35, eye.z + way.y * far)
	var p = ui.project(at.x, at.y, at.z)
	return p.y if p != null else INF


func _threat(c: Vector2) -> void:
	for a in ui.top.from:
		var v := Vector2.from_angle(Rules.turn_diff(_yaw, a) - PI / 2)
		var p := c + v * minf(170, size.y * 0.22)
		var s := v.orthogonal()
		var k := 0.65 + 0.35 * sin(ui.time * 9)
		draw_colored_polygon(PackedVector2Array([p + v * 22, p + s * 15, p + v * 5, p - s * 15]), Color(T.DANGER, k))


## The driven vehicle was hit: a red edge, and a red arc on the side of the attacker.
func _struck(c: Vector2, dt: float) -> void:
	if struck_t > 0.8:
		return
	var color := Color(HIT, 0.6 * (1.0 - struck_t / 0.8))
	var none := Color(HIT, 0.0)
	var w := size.y * 0.13
	var outer := [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]
	var inner := [Vector2(w, w), Vector2(size.x - w, w), size - Vector2(w, w), Vector2(w, size.y - w)]
	for i in 4:
		var j := (i + 1) % 4
		draw_polygon(PackedVector2Array([outer[i], outer[j], inner[j], inner[i]]), PackedColorArray([color, color, none, none]))
	for q: Array in struck:
		q[1] += dt
		var a := Rules.turn_diff(_yaw, q[0]) - PI / 2
		draw_arc(c, 112, a - 0.42, a + 0.42, 24, Color(0, 0, 0, 0.4 * (1.0 - q[1] / 0.8)), 15, true)
		draw_arc(c, 112, a - 0.4, a + 0.4, 24, Color(HIT, 1.0 - q[1] / 0.8), 10, true)
	struck = struck.filter(func(q: Array) -> bool: return q[1] < 0.8)


func _compass(yaw: float) -> void:
	var w := 380.0
	var y := T.u(T.TOP) + 10
	var h := 34.0
	var x0 := size.x / 2
	draw_rect(Rect2(x0 - w / 2, y, w, h), T.PANEL_SOFT)
	var deg := fposmod(rad_to_deg(yaw) + 90, 360)
	var ppd := 3.2
	for m in range(0, 360, 15):
		var d := wrapf(m - deg, -180, 180)
		var x := x0 + d * ppd
		if absf(d * ppd) > w / 2 - 16:
			continue
		var big := m % 45 == 0
		draw_line(Vector2(x, y + h - (6 if big else 4)), Vector2(x, y + h), Color(T.MUTED, 0.8), 1)
		if big and absf(d * ppd) > 24:
			D.text(self, Vector2(x, y + 15), ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][m / 45], 16, T.MUTED, "num", 0.5)
	draw_rect(Rect2(x0 - 22, y, 44, h), T.BG)
	D.text(self, Vector2(x0, y + h / 2), "%03d°" % (roundi(deg) % 360), 18, T.ORANGE_HI, "num", 0.5)


# ---------- the bridge and the helm ----------
func _bridge(c: Vector2) -> void:
	if ui.talk.open() or ui.build.slot != "" or ui.lift.at >= 0 or ui.view.get("riding", false):
		return
	_way()
	_dot(c)
	var room: String = ui.view.get("room", "")
	if room != "": # the name of the room that the player comes into
		var a := clampf(ui.view.get("room_for", 0.0) / 0.4, 0.0, 1.0)
		var w := D.width(room, 30, "num") + 44
		var y := size.y * 0.24
		draw_rect(Rect2(c.x - w / 2, y - 26 * T.k, w, 52 * T.k), Color(T.PANEL_SOFT, T.PANEL_SOFT.a * a))
		D.text(self, Vector2(c.x, y), room, 30, Color(T.TEXT, a), "num", 0.5)
	var at := Vector2(c.x, size.y * PROMPT)
	var id: String = ui.view.get("station_near", "")
	if id != "" and ui.talk.near == null:
		var name := id.capitalize()
		for s in Ui.STATIONS:
			if s[0] == id:
				name = s[1]
		_keys(at, [["{use}", name]])
	elif ui.view.get("lift_near", -1) >= 0 and ui.talk.near == null:
		_keys(at, [["{use}", "Lift"]])
	elif ui.view.get("slot_near", "") != "" and ui.talk.near == null and ui.refit():
		var slot: String = ui.view.slot_near
		_keys(at, [["{use}", "%s: %s" % [RefitRules.SLOTS[slot].name, _slot_words(slot)]]])
	elif _help():
		_keys(Vector2(size.x / 2, size.y - 100 * T.k), Keys.HINTS.bridge)


func _slot_words(id: String) -> String:
	var one: Dictionary = ui.refit().slots[id]
	var j := UiPlace.job(ui.refit(), id)
	if not j.is_empty():
		return "in work, %d%%" % int(j.done * 100.0)
	return {"empty": "build", "junk": "clear the scrap", "locked": "open the door", "wreck": "repair or clear"}.get(one.state, RefitRules.ITEMS.get(one.item, {"name": ""}).name.to_lower())


## The way to the place of the goal: a mark at the next door or stairs, with an arrow at the edge when it is out of the picture.
func _way() -> void:
	var w: Dictionary = ui.view.get("way", {})
	if w.is_empty() or w.far < 2.5 or ui.goals.slot == "":
		_way_at = Vector3.ZERO
		return
	var to: Vector3 = w.at + Vector3(0, 1.4, 0)
	_way_at = to if _way_at == Vector3.ZERO or _way_at.distance_to(to) > 25.0 else _way_at.lerp(to, 0.12)
	var ship: Transform3D = ui.view.get("ship", Transform3D())
	var q := ship * _way_at
	var words := ("%s: take the lift" if w.get("lift", false) else "%s, %d m" % ["%s", roundi(w.far)]) % RefitRules.SLOTS[ui.goals.slot].name
	_mark(q, words, T.ORANGE_HI)


## The way to the enemy carrier in the last battle. When it is near and in the picture, the ship itself is enough.
func _foe() -> void:
	var foe := ui.goals.foe
	if foe == null or foe.hp <= 0.0:
		return
	var p = ui.project(foe.x, 30.0, foe.z)
	if p != null and Rect2(Vector2.ZERO, size).has_point(p) and ui.carrier().dist_to(foe) < 250.0:
		return
	_mark(Vector3(foe.x, 30.0, foe.z), "Enemy carrier, %s" % UiGoals.way_to(ui.carrier(), foe), T.DANGER)


## A mark over a place, or an arrow at the edge when it is out of the picture.
func _mark(q: Vector3, words: String, color: Color) -> void:
	var p = ui.project(q.x, q.y, q.z)
	var edge := Rect2(Vector2.ZERO, size).grow_individual(-70, -T.u(T.TOP) - 70, -70, -130)
	if p == null or not edge.has_point(p):
		var cam: Camera3D = ui.view.get("camera")
		var v := cam.global_basis.inverse() * (q - cam.global_position)
		var d := Vector2(v.x, -v.y if v.z < 0.0 else absf(v.x) * 0.2 + 1.0).normalized()
		p = (size / 2 + d * size.length()).clamp(edge.position, edge.end)
		if p.x <= edge.position.x or p.x >= edge.end.x or v.z >= 0.0: # the messages stand at the lower left, the stations at the lower right
			p = Vector2(edge.position.x if v.x < 0.0 else edge.end.x, minf(p.y, size.y * 0.36))
			d = Vector2(signf(p.x - size.x / 2), 0)
		var s := d.orthogonal()
		draw_colored_polygon(PackedVector2Array([p + d * 26, p + s * 18, p + d * 6, p - s * 18]), color)
		D.chip(self, Vector2(clampf(p.x, 150, size.x - 150), p.y - 42 * T.k), words, "", T.TEXT, 17, T.PANEL)
		return
	var up := 4.0 * sin(ui.time * 4.0)
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, 12 + up), p + Vector2(-11, -4 + up), p + Vector2(0, 1 + up), p + Vector2(11, -4 + up)]), color)
	D.chip(self, p + Vector2(0, -24 * T.k + up), words, "", T.TEXT, 17, T.PANEL)


func _helm() -> void:
	var c := ui.carrier()
	var gas: float = ui.view.get("gas", 0.0)
	# the console shows the lever, the speed and the course: do not repeat them over it
	if ui.view.get("console", false):
		_helm_line(Vector2(size.x / 2, size.y * 0.59))
		_too_heavy(Vector2(size.x / 2, size.y * 0.59 - 40 * T.k))
		return
	var cell := roundf(maxf(54, D.width("Stop", 17, "num") + 22))
	var w := cell * 5 + 330 * T.k
	var r := _plate(w, 72 * T.k, false)
	var now := 1
	for i in GAS.size():
		if absf(GAS[i][1] - gas) < absf(GAS[now][1] - gas):
			now = i
	for i in GAS.size():
		var q := Rect2(r.position.x + 8 + i * cell, r.position.y + 8, cell - 4, r.size.y - 16)
		var on := i == now
		draw_rect(q, (T.DANGER if i == 0 else T.ORANGE) if on and i != 1 else T.TEXT if on else T.RAISED_HI)
		D.text(self, q.get_center(), GAS[i][0], 17, T.ON_ORANGE if on else T.TEXT, "num", 0.5)
	var x := r.position.x + cell * 5 + 24
	x = _cell(x, r, "Speed", "%d kn" % roundi(absf(c.sp) * 2), 78 * T.k)
	x = _cell(x, r, "Course", "%03d°" % (roundi(fposmod(rad_to_deg(c.a) + 90, 360)) % 360), 82 * T.k)
	D.text(self, Vector2(x, r.position.y + 17 * T.k), "Rudder", 16, T.MUTED)
	_rudder(Vector2(x, r.position.y + 41 * T.k), 130.0 * T.k)
	_helm_line(Vector2(size.x / 2, r.position.y - 24 * T.k))
	_too_heavy(Vector2(size.x / 2, r.position.y - 64 * T.k))


## [top speed now, top speed without the extra weight] in knots, or [] when the ship is not too heavy.
static func heavy(c: Ent) -> Array:
	var k: float = c.ship.get("engine", 1.0)
	if k > 0.995:
		return []
	var top := c.spec.speed * 2.0 # like CarrierRules.sail()
	var now := CarrierRules.rate(c, "engine")
	return [roundi(now * top), roundi(maxf(now, CarrierRules.rate(c, "engine") / k) * top)]


func _too_heavy(p: Vector2) -> void:
	var l := heavy(ui.carrier())
	if l:
		D.chip(self, p, "Too heavy: top speed %d of %d kn" % l, "weight", Color("e8c25a"), 17, T.PANEL)


## One line: land ahead, the autopilot, the island in view, or the keys.
func _helm_line(p: Vector2) -> void:
	var c := ui.carrier()
	var land := _land_ahead(c)
	var auto: String = ui.view.get("autopilot", "")
	var look = ui.view.get("look_island")
	if land > 0:
		D.chip(self, p, "Shallow water in %d m" % land, "warning", T.DANGER, 17, T.DANGER_BG)
	elif auto != "":
		D.chip(self, p, "Sails to %s" % auto, "helm", T.TEAL, 17)
	elif look:
		var list := [["{autopilot}", "Sail to %s" % look.name]]
		if _seen.get(_mode, 0) <= 3 and not ui.keys_on: # the first times: also how to do it by hand
			list.append_array(Keys.HINTS.helm.slice(0, 2))
		_keys(p, list)
	elif _help():
		_keys(p, Keys.HINTS.helm)


func _land_ahead(c: Ent) -> int:
	var back := c.sp < -0.5
	var a := c.a + (PI if back else 0.0)
	for d in [60, 90, 120, 160]:
		var x: float = c.x + cos(a) * d
		var z: float = c.z + sin(a) * d
		for i in ui.sim.islands:
			if Rules.dist(i.x, i.z, x, z) < i.r * 1.4 and Rules.land_depth(i.x, i.z, i.r, x, z) > -18:
				return maxi(10, d - 50)
	return 0


# ---------- weapons ----------
func _cross(c: Vector2, color := T.TEXT, gap := 9.0, far := 24.0) -> void:
	for v in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(c + v * (gap - 1), c + v * (far + 1), Color(0, 0, 0, 0.5), 4)
		draw_line(c + v * gap, c + v * far, color, 2)
	draw_circle(c, 1.8, color, true, -1, true)


func _ring(c: Vector2, r: float, k: float) -> void:
	draw_arc(c, r, 0, TAU, 40, Color(T.TEXT, 0.25), 3, true)
	draw_arc(c, r, -PI / 2, -PI / 2 + TAU * clampf(k, 0, 1), 40, T.ORANGE_HI, 3, true)


## Box around the target, its name, its health, and the point to aim at when it moves.
func _target(e: Ent, from: Ent, lead: bool, y_text: float) -> void:
	var g := ui.at(e)
	var h := 14.0 if e.type == "carrier" else 6.0 if e.kind == "building" else 2.0
	var y := AimRules.place(ui.sim, e, true).y + h
	var p = ui.project(g.x, y, g.y)
	var c := T.DANGER
	var d := Rules.dist(from.x, from.z, g.x, g.y)
	var gun := AimRules.pivot(ui.sim, from)
	var far: bool = lead and Rules.dist(gun.x, gun.z, g.x, g.y) - e.r * 0.7 > AimRules.reach(from)
	var at_x := size.x / 2
	var at_y := size.y / 2 + y_text
	if p != null:
		var up = ui.project(g.x, y + maxf(4, e.r), g.y)
		var k := clampf(p.distance_to(up) if up != null else 20.0, 16, 130)
		D.corners(self, p, Vector2(k * 1.25, k), c)
		at_y = clampf(p.y + k + 26 * T.k, T.u(T.TOP) + 100, size.y - 200) if y_text > 0 else at_y
		at_x = clampf(p.x, 160, size.x - 160) if y_text > 0 else at_x
		if lead and not far and AimRules.speed(e).length() > 2:
			var goal := AimRules.lead(ui.sim, from, e)
			var q = ui.project(goal.x, goal.y, goal.z)
			if q != null and q.distance_to(p) > 10:
				draw_line(p, q, Color(T.ORANGE_HI, 0.6), 1.5, true)
				draw_arc(q, 8, 0, TAU, 24, T.ORANGE_HI, 2.5, true)
	var name := "%s   %d m" % [Ui.title(e), roundi(d)]
	if far:
		name += "   too far. The gun reaches %d m" % roundi(AimRules.reach(from))
	var r := D.chip(self, Vector2(at_x, at_y), name, "", T.MUTED if far else Color("ffd9d2"), 17, T.PANEL_SOFT)
	D.bar(self, Rect2(r.position.x, r.end.y + 1, r.size.x, 5), e.hp / e.hp_max, c)


## The crosshair, a ring where the shell comes down, and a small circle where the barrel points while it still turns.
func _aim(c: Vector2, u: Ent, t: Ent) -> void:
	if u.hand == null:
		_cross(c)
		return
	var hit := AimRules.landing(ui.sim, u)
	var far: bool = hit.too_far
	var at: Vector3 = hit.at
	var blocked: bool = hit.blocked
	var ring := T.MUTED if far or blocked else T.ORANGE_HI
	if not hit.air:
		var eye: Camera3D = ui.view.get("camera")
		var r := AimRules.blast(u.type, u.kit)
		if eye: # far away it stays large enough to see
			r = maxf(r, eye.global_position.distance_to(at) * tan(deg_to_rad(eye.fov / 2)) * 0.05)
		var line := PackedVector2Array()
		for i in 33:
			var v := Vector2.from_angle(i * TAU / 32) * r
			var y := maxf(at.y, AimRules.surface(ui.sim, at.x + v.x, at.z + v.y)) if at.y < 25 else at.y
			var q = ui.project(at.x + v.x, y + 0.3, at.z + v.y)
			if q == null:
				line.clear()
				break
			line.append(q)
		if line.size() > 1:
			draw_polyline(line, Color(0, 0, 0, 0.45), 5, true)
			draw_polyline(line, ring, 2.5, true)
	_cross(c, T.MUTED if far or blocked else T.DANGER if t else T.TEXT)
	if blocked:
		D.chip(self, c + Vector2(0, 62), Keys.fill("Blocked by the ship. Turn it with {left} {right}"), "", T.ORANGE_HI, 17, T.PANEL_SOFT)
	elif far and t == null and not hit.air and u.type == "carrier":
		D.chip(self, c + Vector2(0, 62), "Too far. The gun reaches %d m" % roundi(AimRules.reach(u)), "", T.MUTED, 17, T.PANEL_SOFT)
	# the barrel
	var off := Rules.turn_diff(u.ta, AimRules.heading(ui.sim, u))
	if absf(off) < 0.01:
		return
	var p = ui.project(at.x, at.y, at.z)
	var side := -signf(off)
	if p == null or absf(off) > 1.0 or absf(p.x - c.x) > c.x - 60: # out of the picture: an arrow at the edge
		var e := Vector2(c.x + side * (c.x - 40), c.y)
		draw_colored_polygon(PackedVector2Array([e + Vector2(side * 16, 0), e + Vector2(0, -11), e + Vector2(0, 11)]), ring)
	else:
		draw_arc(p, 9, 0, TAU, 24, Color(0, 0, 0, 0.5), 5, true)
		draw_arc(p, 9, 0, TAU, 24, ring, 2.5, true)


func _weapons(c: Vector2) -> void:
	var s := ui.carrier()
	_compass(_yaw)
	var t = ui.view.get("aim_target")
	var broken: bool = s.sys.guns.out or s.sys.guns.power == 0
	if broken: # one line with the cure, and nothing else around the crosshair
		_cross(c, T.MUTED)
		D.chip(self, c + Vector2(0, 62), _cure(s), "warning", T.DANGER, 17, T.DANGER_BG)
	else:
		_aim(c, s, t)
	if s.cd > 0.05 and not broken:
		_ring(c, 33, 1 - s.cd / s.spec.reload)
	if t:
		_target(t, s, not broken, 66 if not broken else 110)
	var tubes := ui.missing("tubes")
	var list := [
		["missile", "Missiles", s.missiles, Keys.label("missile"), s.tube > 0, ui.missing("launcher").replace("Not built", "No launcher")],
		["torpedo", "Torpedoes", _num(s, "eels", 2), Keys.label("torpedo"), _num(s, "eel_wait", 0) > 0 or _num(s, "eels", 2) < 1 and _num(s, "eel_load", 0) > 0, tubes],
		["flares", "Decoys", s.flares, Keys.label("decoys"), false, ""]]
	var cw := 158.0 * T.k
	var gun := _gun()
	var gw := (maxf(D.width(gun[1], 17, "bold"), D.width(gun[2], 16)) + 66.0) if gun.size() else 0.0
	var r := _plate(cw * 3 + 12 + gw, 72 * T.k, not broken)
	_steer(s, Vector2(r.get_center().x, r.position.y - 24 * T.k))
	var my := r.get_center().y
	if gun.size():
		var gx := r.position.x + 18
		D.icon(self, Vector2(gx + 13, my), gun[0], 26, gun[3])
		D.text(self, Vector2(gx + 36, my - 11 * T.k), gun[1], 17, gun[3], "bold")
		D.text(self, Vector2(gx + 36, my + 14 * T.k), gun[2], 16, T.MUTED)
		draw_rect(Rect2(r.position.x + gw + 4, r.position.y + 12, 1, r.size.y - 24), T.LINE)
	for i in 3:
		var l: Array = list[i]
		var x := r.position.x + gw + 18 + i * cw
		var no: bool = l[5] != ""
		var none: bool = l[2] < 1 or no
		D.icon(self, Vector2(x + 13, my), l[0], 26, T.FAINT if none else T.TEXT)
		if no: # the ship cannot do it: say why, in place of the number
			D.text(self, Vector2(x + 36, my - 11 * T.k), l[1], 17, T.FAINT, "bold")
			D.text(self, Vector2(x + 36, my + 14 * T.k), l[5], 16, Color("e8c25a"))
			continue
		D.text(self, Vector2(x + 36, my - 11 * T.k), str(int(l[2])), 24, T.DANGER if none else T.TEXT, "num")
		D.text(self, Vector2(x + 36, my + 14 * T.k), "Loading" if l[4] else l[1], 16, T.ORANGE_HI if l[4] else T.MUTED)
		_key(Vector2(x + 36 + 24 * T.k, my - 11 * T.k), l[3])


## Why the guns are silent, and what to do.
func _cure(s: Ent) -> String:
	if s.sys.guns.power == 0:
		return Keys.fill("The weapons have no power. Press {to_engine}")
	var crew: ShipCrew = ui.me().crew
	var now: String = crew.fixing if crew != null else "guns"
	if now == "guns":
		var wait: float = (25.0 - s.sys.guns.hp) / (1.3 * CarrierRules.rate(s, "repair") + 0.15) # like CarrierRules._repair_systems()
		return Keys.fill("The weapons are broken. Ready in about %d s. Faster: more power for Repair ({to_engine})" % maxi(5, ceili(wait / 5.0) * 5))
	if now != "":
		return Keys.fill("The weapons are broken. The engineers repair %s first. Change it: {to_crew}" % Rules.SYSTEMS[now].name)
	return Keys.fill("The weapons are broken, and nobody repairs them. See {to_crew}")


## The ship in the weapons station, small: lever, speed and rudder.
func _steer(s: Ent, p: Vector2) -> void:
	var gas: float = ui.view.get("gas", 0.0)
	var step: Array = GAS[1]
	for one: Array in GAS:
		if absf(one[1] - gas) < absf(step[1] - gas):
			step = one
	var land := _land_ahead(s) if absf(s.sp) > 0.5 else 0
	var words := "%d kn" % roundi(absf(s.sp) * 2) if land == 0 else "Shallow water in %d m" % land
	var a := maxf(D.width("Slow", 16, "num"), D.width("Back", 16, "num")) + 14
	var bar := 84.0 * T.k
	var w := 36.0 + a + bar + 16 + maxf(D.width(words, 16, "num"), 44 * T.k) + 10
	var h := 32.0 * T.k
	var r := Rect2(roundf(p.x - w / 2), roundf(p.y - h / 2), w, h)
	draw_rect(r, T.PANEL if land == 0 else T.DANGER_BG)
	D.icon(self, Vector2(r.position.x + 19, p.y), "helm", 18, T.MUTED)
	var x := r.position.x + 36
	D.text(self, Vector2(x, p.y), step[0], 16, T.DANGER if step[1] < 0.0 else T.TEXT, "num")
	x += a
	_rudder(Vector2(x, p.y), bar)
	D.text(self, Vector2(x + bar + 16, p.y), words, 16, T.TEXT if land == 0 else T.DANGER, "num")


func _rudder(p: Vector2, w: float) -> void:
	draw_rect(Rect2(p.x, p.y - 3, w, 6), T.LINE)
	draw_rect(Rect2(p.x + w / 2 - 1, p.y - 8, 2, 16), T.MUTED)
	var x := p.x + w / 2 + clampf(ui.view.get("rudder", 0.0), -1, 1) * (w / 2 - 5)
	draw_rect(Rect2(minf(x, p.x + w / 2), p.y - 3, absf(x - p.x - w / 2), 6), T.ORANGE)
	draw_rect(Rect2(x - 4, p.y - 9, 8, 18), T.TEXT)


## The deck gun: [icon, name, range, colour]. Empty in a war without shipbuilding.
func _gun() -> Array:
	var r := ui.refit()
	if r == null:
		return []
	var one: Dictionary = r.slots.bow_gun
	if one.state != "ok":
		return ["ring", "No deck gun", "Build one ({to_ship})".replace("{to_ship}", Keys.label("to_ship")), T.FAINT]
	return [one.item, RefitRules.ITEMS[one.item].name, "Reaches %d m" % roundi(AimRules.reach(ui.carrier())), T.TEXT if one.on else T.FAINT]


static func _num(e: Object, key: String, other: float) -> float:
	var v = e.get(key)
	return float(v) if v is float or v is int else other


# ---------- vehicles ----------
func _vehicle(c: Vector2) -> void:
	_compass(_yaw)
	var u = ui.view.get("driven")
	_vehicles(u)
	if u == null:
		_lost(c)
		return
	var d := Ui.spec(u)
	var air: bool = d.get("air", 0.0) > 1
	var t = ui.view.get("aim_target")
	var gun: bool = d.get("range", 0.0) > 0
	if gun and u.hand != null and not u.deck and not u.lock:
		_aim(c, u, t)
	else:
		_cross(c, T.DANGER if t and gun else T.TEXT if gun else Color(T.TEXT, 0.6))
	if gun and u.cd > 0.1:
		_ring(c, 33, 1 - u.cd / maxf(0.1, d.reload))
	if t:
		_target(t, u, gun, 66)
	var team: bool = u.type == "soldiers"
	var cells := [["People" if team else "Hull", "%d of %d" % [InfantryRules.people(u), InfantryRules.TEAM] if team else "%d%%" % ceili(100 * u.hp / u.hp_max), u.hp / u.hp_max, UiKit.hp_color(u.hp / u.hp_max)]]
	if air:
		cells.append(["Fuel", "%d s" % int(u.air), u.air / d.air, T.DANGER if u.air < d.air * 0.25 else T.TEAL])
	if d.get("ammo", 0.0) > 0:
		cells.append([{"bomb": "Bombs", "torpedo": "Torpedo"}.get(u.kit, "Rockets"), "%d of %d" % [int(u.ammo), int(d.ammo)], u.ammo / d.ammo, T.ORANGE])
	elif gun:
		cells.append(["Gun", "Ready" if u.cd <= 0.1 else "Loading", 1 - clampf(u.cd / maxf(0.1, d.reload), 0, 1), T.ORANGE])
	if struck_t < 0.8:
		cells[0][3] = T.DANGER
	cells.append(["Speed", "%d kn" % roundi(u.v * 2), -1.0, T.TEAL])
	if air:
		cells.append(["Height", "%d m" % roundi(u.alt), -1.0, T.TEAL])
	var cw := 100.0 * T.k
	var r := _plate(cw * cells.size() + 12, 72 * T.k)
	var x := r.position.x + 16
	for q in cells:
		x = _cell(x, r, q[0], q[1], cw, T.DANGER if q[2] >= 0 and q[2] < 0.25 and q[0] != "Gun" or q[0] in ["Hull", "People"] and struck_t < 0.8 else T.TEXT, q[2], q[3])
	var state := ""
	if u.lock:
		state = "Automatic %s" % ("take-off" if u.ph in ["taxi", "turn", "run"] else "landing")
	elif u.back:
		state = "It flies home"
	elif air and u.air < d.air * 0.25:
		state = Keys.fill("Low on fuel. Press {home} to fly home")
	elif u.deck:
		state = Keys.fill("On the deck. Press {forward} to take off")
	if state != "":
		D.chip(self, Vector2(size.x / 2, r.position.y - 24 * T.k), state, "", T.ORANGE_HI, 17)


## The driven vehicle is gone: what happened, and a little later what the player can do.
func _lost(c: Vector2) -> void:
	var l: Dictionary = ui.view.get("lost", {})
	if l.is_empty():
		return
	D.chip(self, c - Vector2(0, 60), l.text, "warning" if "lost" in l.text else "", T.DANGER if "lost" in l.text else T.TEXT, 22, T.PANEL)
	if not l.ready:
		return
	var keys := [["{to_map}", "Map"], ["{use}", "leave"]]
	if l.next != null:
		keys.push_front(["{next}", "%s, %d m" % [Ui.title(l.next), roundi(l.far / 10.0) * 10]])
	else:
		var words := "No other vehicle is outside. %d in the ship: send them on the map" % l.inside if l.inside > 0 else "You have no other vehicle. Build one in the hangar"
		D.chip(self, c - Vector2(0, 16), words, "", T.TEXT, 17, T.PANEL)
		if l.inside == 0:
			keys.push_front(["{to_hangar}", "Hangar"])
	_keys(c + Vector2(0, 32), keys)


## The vehicles that the player can take, as a slim list at the left.
func _vehicles(now: Variant) -> void:
	var l: Array = ui.mine.filter(func(u): return u.type in ["tank", "soldiers", "gunboat", "scout", "striker"] and (u.deck or not ui.aboard.has(u.id)))
	if l.is_empty():
		return
	var at := l.find(now)
	var most := 8
	var first := clampi(at - 4, 0, maxi(0, l.size() - most))
	var x := T.EDGE
	var y := T.u(T.TOP) + 12
	var h := 32.0 * T.k
	var w := 178.0 * T.k
	for i in range(first, mini(l.size(), first + most)):
		var u: Ent = l[i]
		var on := i == at
		var r := Rect2(x, y, w, h)
		draw_rect(r, T.PANEL if on else T.PANEL_SOFT)
		if on:
			draw_rect(Rect2(x, y, 4, h), T.ORANGE)
		D.icon(self, Vector2(x + 22, y + h / 2), UiIcons.of(u), 19, T.TEXT if on else T.MUTED)
		D.text(self, Vector2(x + 40, y + h / 2), Ui.title(u), 16, T.TEXT if on else T.MUTED, "medium" if on else "text")
		D.bar(self, Rect2(x + w - 38, y + h / 2 - 2, 28, 4), u.hp / u.hp_max, UiKit.hp_color(u.hp / u.hp_max))
		y += h + 2
	if l.size() > 1:
		var w1 := _key(Vector2(x, y + 18 * T.k), Keys.label("next"))
		D.text(self, Vector2(x + w1 + 8, y + 18 * T.k), "next" if l.size() <= most else "next, %d in all" % l.size(), 16, T.TEXT, "medium", 0, 0.5, true)


## The camera under a plane. spot: {zoom: float, aim: 0..1, target: Ent or null, dist: float, text: String}
func _spot(c: Vector2, s: Dictionary) -> void:
	var f := Vector2(minf(size.x / 2 - 290, size.y * 0.66), size.y * 0.3)
	D.corners(self, c, f, Color(T.TEXT, 0.7))
	var u = ui.view.get("driven")
	var t: Ent = s.get("target")
	_cross(c, T.ORANGE_HI if t else T.TEXT, 11, 34)
	var text := "%.1fx" % s.get("zoom", 1.0)
	if u:
		text = "%s   %s" % [Ui.title(u), text]
	D.text(self, c + Vector2(-f.x, -f.y - 16), text, 18, T.TEXT, "num", 0, 0.5, true)
	if s.get("dist", 0.0) > 0:
		D.text(self, c + Vector2(f.x, -f.y - 16), "%d m" % roundi(s.dist), 18, T.TEXT, "num", 1, 0.5, true)
	var car := ui.carrier()
	var k: float = s.get("aim", 0.0)
	var words: String = s.get("text", "")
	if t:
		_target(t, u if u else car, false, -f.y + 26)
		D.bar(self, Rect2(c.x - 110, c.y + f.y * 0.62, 220, 9), k, T.GOOD if k >= 1 else T.ORANGE_HI)
		if words == "":
			words = "Click: fire the deck gun" if k >= 1 else "Keep it in the middle"
	elif words == "":
		words = "Look at an enemy"
	D.text(self, Vector2(c.x, c.y + f.y * 0.62 + 28), words, 18, T.TEXT, "bold", 0.5, 0.5, true)
	var cells := [["Hull", "%d%%" % ceili(100 * u.hp / u.hp_max) if u else "Lost"], ["Fuel", "%d s" % int(u.air) if u else ""], ["Missiles (%s)" % Keys.label("missile"), str(car.missiles)]]
	var cw := 116.0 * T.k
	var r := _plate(cw * 3 + 12, 72 * T.k)
	var x := r.position.x + 16
	for q in cells:
		x = _cell(x, r, q[0], q[1], cw)
