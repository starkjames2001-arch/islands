class_name BridgeScreens
extends Node
## The pictures on the screens of the bridge. Each one is a SubViewport that draws only when it is asked.
## Rule: little on each screen, large.

const BG := Color("07100f")
const LINE := Color("1b3b39")
const TEAL := Color("5cc9c0")
const TEXT := Color("dff5f0")
const MUTED := Color("7fb0a9")
const HOT := Color("ff8a30")
const DANGER := Color("ff5540")
const GOOD := Color("7ccf5e")
const AMBER := Color("f0b13c")
const DIM := Color("14302e")
const RES := {"steel": "Steel", "fuel": "Fuel", "men": "Manpower"}

var font: Font
var bold: Font
var views := {} ## id -> SubViewport
var pens := {} ## id -> Pen
var sim = null
var state := {}
var radio: Array[Dictionary] = [] ## {text, kind}
var time := 0.0
var shapes := {} ## island id -> [coast, shallow, deep] in pixels of the chart
var shallow := 0.0 ## distance to land in front of the ship, 0 = none


class Pen extends Control:
	var paint: Callable
	func _draw() -> void: paint.call(self)


func _init() -> void:
	font = load("res://assets/fonts/barlow-condensed-latin-600-normal.woff2")
	bold = load("res://assets/fonts/barlow-condensed-latin-700-normal.woff2")


func add(id: String, px: Vector2i, paint: Callable) -> SubViewport:
	var v := SubViewport.new()
	v.size = px
	v.disable_3d = true
	v.msaa_2d = Viewport.MSAA_4X
	v.gui_disable_input = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var p := Pen.new()
	p.size = px
	p.paint = paint
	v.add_child(p)
	add_child(v)
	views[id] = v
	pens[id] = p
	return v


func refresh(id: String) -> void:
	pens[id].queue_redraw()
	views[id].render_target_update_mode = SubViewport.UPDATE_ONCE


func start(s) -> void:
	sim = s
	radio.clear()
	shapes.clear()


func hear(e: Dictionary) -> void:
	if str(e.get("type", "")) != "say": return
	radio.push_front({"text": str(e.get("text", "")), "kind": str(e.get("kind", "info"))})
	if radio.size() > 3: radio.pop_back()


# ---------- drawing helpers ----------
## y is the middle of the letters
func txt(c: Control, s: String, x: float, y: float, size: int, col := TEXT, al := 0, wide := 0.0) -> float:
	var f := bold if size >= 50 else font
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if wide > 0.0 and w > wide: # too long: smaller
		size = int(size * wide / w)
		w = wide
	c.draw_string(f, Vector2(x - w * [0.0, 0.5, 1.0][al], y + size * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return w


func bar(c: Control, r: Rect2, k: float, col: Color, parts := 0) -> void:
	c.draw_rect(r, DIM)
	k = clampf(k, 0.0, 1.0)
	if parts == 0: c.draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), col)
	else:
		var w := r.size.x / parts
		for i in parts:
			if i < roundi(k * parts): c.draw_rect(Rect2(r.position + Vector2(i * w, 0), Vector2(w - 4, r.size.y)), col)


func back(c: Control) -> void: c.draw_rect(Rect2(Vector2.ZERO, c.size), BG)
func health(k: float) -> Color: return GOOD if k > 0.5 else AMBER if k > 0.25 else DANGER
func blink() -> bool: return fmod(time, 0.8) < 0.45


# ---------- data helpers ----------
static func v(o, key: String, def):
	if o == null: return def
	if o is Dictionary: return o.get(key, def)
	var r = o.get(key)
	return def if r == null else r


func me():
	var s = v(sim, "sides", [])
	return v(s[0], "carrier", null) if s.size() else null


func sees(u) -> bool:
	if int(v(u, "side", 0)) == 0: return true
	return sim.visible(u) if sim.has_method("visible") else true


static func course(a: float) -> int: return posmod(roundi(rad_to_deg(a)) + 90, 360)
static func unit_name(type: String) -> String: return Rules.UNITS.get(type, Rules.BUILDINGS.get(type, {"name": type.capitalize()})).name


# ---------- screens ----------
func helm(c: Control) -> void:
	back(c)
	var s = me()
	if s == null: return
	var W := c.size.x
	var H := c.size.y
	txt(c, "SPEED", 30, 34, 34, MUTED)
	txt(c, str(roundi(absf(v(s, "sp", 0.0)) * 2.0)), 24, 122, 150)
	var slow := UiHud.heavy(s) if s is Ent else []
	if slow: txt(c, "MAX %d OF %d" % slow, 30, 206, 34, AMBER)
	else: txt(c, "KNOTS", 30, 206, 34, MUTED)
	txt(c, "COURSE", W * 0.5, 34, 34, MUTED, 1)
	txt(c, "%03d°" % course(v(s, "a", 0.0)), W * 0.5 + 10, 122, 130, HOT, 1)
	# the engine order: five steps, the active one is bright
	var gas: float = state.get("gas", 0.0)
	var names := ["FULL", "HALF", "SLOW", "STOP", "BACK"]
	var at := [1.0, 0.6, 0.3, 0.0, -0.3]
	var best := 0
	for i in 5:
		if absf(at[i] - gas) < absf(at[best] - gas): best = i
	for i in 5:
		var r := Rect2(W - 190, 14 + i * 36, 170, 32) # it ends above the station bar
		c.draw_rect(r, HOT if i == best and i != 3 else Color("5f8782") if i == best else DIM)
		txt(c, names[i], W - 105, r.position.y + 17, 32, BG if i == best else MUTED, 1)
	# rudder
	var rud := clampf(state.get("rudder", 0.0), -1, 1)
	var y := H - 44
	c.draw_rect(Rect2(30, y, W - 250, 22), DIM)
	var mid := 30 + (W - 250) * 0.5
	c.draw_rect(Rect2(mid + minf(0, rud) * (W - 250) * 0.5, y, absf(rud) * (W - 250) * 0.5, 22), TEAL)
	c.draw_rect(Rect2(mid - 3, y - 8, 6, 38), TEXT)
	if shallow > 0.0:
		c.draw_rect(Rect2(20, H - 74, W - 230, 62), DANGER if blink() else Color("7a2a20"))
		txt(c, "LAND %d M" % (roundi(shallow / 10.0) * 10), mid, H - 43, 50, BG if blink() else TEXT, 1)


func tape(c: Control) -> void:
	back(c)
	var s = me()
	if s == null: return
	var W := c.size.x
	var H := c.size.y
	var a: float = fposmod(rad_to_deg(v(s, "a", 0.0)) + 90.0, 360.0)
	for d in range(-60, 61):
		var q := floorf(a) + d
		if posmod(int(q), 5): continue
		var x: float = W * 0.5 + (q - a) * 6.6
		var n := posmod(int(q), 360)
		c.draw_rect(Rect2(x - 2, 0, 4, 34 if n % 15 == 0 else 18), TEAL)
		if n % 15 == 0 and absf(x - W * 0.5) > 10:
			var name: String = {0: "N", 90: "E", 180: "S", 270: "W"}.get(n, "%03d" % n)
			txt(c, name, x, 62, 44, TEXT if n % 90 else HOT, 1)
	c.draw_rect(Rect2(W * 0.5 - 74, 34, 148, H - 34), BG)
	c.draw_colored_polygon(PackedVector2Array([Vector2(W * 0.5 - 14, 0), Vector2(W * 0.5 + 14, 0), Vector2(W * 0.5, 30)]), HOT)
	txt(c, "%03d" % course(v(s, "a", 0.0)), W * 0.5, 84, 84, HOT, 1)


func ship(c: Control) -> void:
	back(c)
	var s = me()
	if s == null: return
	var W := c.size.x
	var k: float = v(s, "hp", 1.0) / maxf(1.0, v(s, "hp_max", 1.0))
	txt(c, "HULL", 18, 38, 50, MUTED)
	bar(c, Rect2(122, 16, W - 262, 44), k, health(k), 16)
	txt(c, "%d%%" % roundi(k * 100), W - 16, 38, 56, health(k), 2)
	var fire: bool = v(sim, "t", 0.0) - v(s, "hurt", -99.0) < 6.0
	var words := "UNDER FIRE" if fire else "LAND AHEAD" if shallow > 0.0 else "DANGER" if state.get("alarm", false) else "ALL CLEAR"
	var bad := words != "ALL CLEAR"
	c.draw_rect(Rect2(12, 74, W - 24, c.size.y - 84), (DANGER if blink() else Color("7a2a20")) if bad else DIM)
	txt(c, words, W * 0.5, 74 + (c.size.y - 84) * 0.5, 50, (BG if blink() else TEXT) if bad else TEAL, 1)


func stock(c: Control) -> void:
	back(c)
	var s = v(sim, "sides", [])
	if s.size() == 0: return
	var W := c.size.x
	var t: float = v(sim, "t", 0.0)
	var q := [["STEEL", str(floori(v(s[0], "steel", 0.0))), HOT], ["FUEL", str(floori(v(s[0], "fuel", 0.0))), TEXT], ["MANPOWER", str(floori(v(s[0], "men", 0.0))), TEXT], ["TIME", "%d:%02d" % [int(t) / 60, int(t) % 60], MUTED]]
	for i in 4:
		var x := W * (i + 0.5) / 4.0
		txt(c, q[i][0], x, 27, 42, MUTED, 1, W / 4.0 - 16)
		txt(c, q[i][1], x, 90, 80, q[i][2], 1, W / 4.0 - 16)
		if i: c.draw_rect(Rect2(W * i / 4.0 - 1, 14, 2, c.size.y - 28), LINE)


func weapons(c: Control) -> void:
	back(c)
	var s = me()
	if s == null: return
	var W := c.size.x
	var H := c.size.y
	var R := H * 0.5 - 14
	var o := Vector2(R + 26, H * 0.5)
	c.draw_circle(o, R, Color("0a2221"))
	var sweep := time * 1.7
	for i in 14: # the light behind the sweep
		c.draw_colored_polygon(PackedVector2Array([o, o + Vector2.from_angle(sweep - i * 0.07) * R, o + Vector2.from_angle(sweep - (i + 1) * 0.07) * R]), Color(TEAL, 0.20 * (1.0 - i / 14.0)))
	c.draw_line(o, o + Vector2.from_angle(sweep) * R, TEAL, 3.0)
	for q in [1.0, 0.5]: c.draw_arc(o, R * q, 0, TAU, 48, Color("2f7a73"), 3.0)
	c.draw_line(o - Vector2(0, R), o + Vector2(0, R), LINE, 2.0)
	c.draw_line(o - Vector2(R, 0), o + Vector2(R, 0), LINE, 2.0)
	var far := 450.0
	var foes := 0
	for list in ["buildings", "units", "missiles", "torps"]:
		for u in v(sim, list, []):
			if u == s: continue
			var side := int(v(u, "side", 0))
			if list == "buildings" and (side != 1 or not (v(u, "type", "") in ["tower", "flak"]) or not v(u, "known", false)): continue
			if list == "units" and not sees(u): continue
			if v(u, "below", false) or v(u, "deck", false): continue
			if side == 1: foes += 1
			var d := Vector2(v(u, "x", 0.0) - v(s, "x", 0.0), v(u, "z", 0.0) - v(s, "z", 0.0))
			if d.length() > far: continue
			var p: Vector2 = o + d.rotated(-v(s, "a", 0.0) - PI / 2) / far * R
			var col := DANGER if side == 1 else HOT
			if list == "missiles" or list == "torps": c.draw_line(p, p + Vector2.from_angle(v(u, "a", 0.0) - v(s, "a", 0.0) - PI / 2) * 16.0, col, 4.0)
			else: c.draw_circle(p, 6.0 if v(u, "type", "") != "carrier" else 10.0, col)
	c.draw_colored_polygon(PackedVector2Array([o + Vector2(0, -13), o + Vector2(8, 11), o + Vector2(-8, 11)]), TEXT)
	var x := o.x + R + 40
	var q := [["MISSILES", int(v(s, "missiles", 0))], ["TORPEDOES", int(v(s, "eels", 0))], ["DECOYS", int(v(s, "flares", 0))]]
	for i in 3:
		var y := 44.0 + i * 66
		var n: int = q[i][1]
		txt(c, q[i][0], x, y, 46, MUTED if n else Color("9c5248"))
		txt(c, str(n), W - 28, y, 74, TEXT if n else DANGER, 2)
		c.draw_rect(Rect2(x, y + 33, W - x - 28, 2), LINE)
	if foes: 
		c.draw_rect(Rect2(x, H - 74, W - x - 24, 60), DANGER if blink() else Color("7a2a20"))
		txt(c, "%d ENEM%s" % [foes, "Y" if foes == 1 else "IES"], (x + W - 24) * 0.5, H - 44, 48, BG if blink() else TEXT, 1)
	else: txt(c, "NO CONTACT", (x + W - 24) * 0.5, H - 44, 48, TEAL, 1)


func vehicles(c: Control) -> void:
	back(c)
	var W := c.size.x
	var H := c.size.y
	var l := []
	for u in v(sim, "units", []):
		if int(v(u, "side", 0)) == 0 and not (v(u, "type", "") in ["carrier", "barge", "robot"]) and not v(u, "below", false): l.append(u)
	if l.is_empty():
		txt(c, "NO VEHICLES OUTSIDE", W * 0.5, H * 0.44, 60, MUTED, 1)
		txt(c, "Build and launch them in the hangar", W * 0.5, H * 0.68, 38, MUTED, 1)
		return
	txt(c, "HULL", 470, 24, 30, MUTED)
	txt(c, "FUEL", 630, 24, 30, MUTED)
	for i in mini(l.size(), 4):
		var u = l[i]
		var y := 72.0 + i * 62
		var k: float = v(u, "hp", 1.0) / maxf(1.0, v(u, "hp_max", 1.0))
		mark(c, Vector2(40, y), str(v(u, "type", "")), v(u, "side", 0), -PI / 2, 15.0)
		txt(c, unit_name(v(u, "type", "")).to_upper(), 74, y, 50, TEXT if k > 0.35 else DANGER, 0, 380)
		bar(c, Rect2(470, y - 14, 130, 28), k, health(k))
		var top: float = Rules.UNITS.get(v(u, "type", ""), {}).get("air", 0.0)
		if v(u, "deck", false): txt(c, "ON DECK", 630, y, 40, TEAL)
		elif top > 0.0: bar(c, Rect2(630, y - 14, 110, 28), v(u, "air", 0.0) / top, TEAL if v(u, "air", 0.0) / top > 0.25 else DANGER)
		else: c.draw_rect(Rect2(630, y - 2, 110, 4), LINE)
	if l.size() > 4: txt(c, "+%d" % (l.size() - 4), W - 22, 24, 36, MUTED, 2)


func hangar(c: Control) -> void:
	back(c)
	var s = me()
	if s == null: return
	var W := c.size.x
	var H := c.size.y
	var bay: Array = v(s, "bay", [])
	var places: int = CarrierRules.bay_size(sim, 0) if sim is Sim else Rules.BAY
	var high := 108.0 if places <= 12 else 81.0
	txt(c, "ON BOARD", 36, 44, 46, MUTED)
	txt(c, "%d / %d" % [bay.size(), places], W * 0.5 - 30, 44, 60, TEXT, 2)
	for i in places:
		var r := Rect2(36 + (i % 4) * 105, 86 + (i / 4) * high, 95, high - 10)
		c.draw_rect(r, DIM)
		if i < bay.size():
			c.draw_rect(r, Color("1d4a46"))
			mark(c, r.position + r.size * 0.5 - Vector2(0, 14), str(v(bay[i], "type", "")), 0, -PI / 2, 22.0)
			txt(c, unit_name(v(bay[i], "type", "")).split(" ")[0].to_upper(), r.position.x + 47, r.position.y + high - 28, 26, MUTED, 1, 88)
	var x := W * 0.5 + 16
	c.draw_rect(Rect2(x - 20, 24, 2, H - 48), LINE)
	var q: Array = v(s, "queue", [])
	txt(c, "BUILDING", x, 44, 46, MUTED)
	if q.is_empty(): txt(c, "Nothing. The hangar waits.", x, 120, 40, MUTED)
	for i in mini(q.size(), 4):
		var type := str(v(q[i], "type", ""))
		var full: float = Rules.UNITS.get(type, {}).get("time", 10.0)
		var y := 114.0 + i * 78
		txt(c, unit_name(type).to_upper(), x, y, 54 if i == 0 else 42, HOT if i == 0 else MUTED, 0, 420)
		if i == 0: bar(c, Rect2(x, y + 32, W - x - 36, 16), 1.0 - v(q[i], "left", full) / full, HOT)
	var deck := 0
	for u in v(sim, "units", []):
		if int(v(u, "side", 0)) == 0 and v(u, "deck", false) and not v(u, "below", false): deck += 1
	c.draw_rect(Rect2(36, H - 96, W - 72, 2), LINE)
	txt(c, "ON DECK  %d" % deck, 36, H - 48, 54, TEAL)
	txt(c, "MISSILES  %d / %d" % [int(v(s, "missiles", 0)), Rules.MISSILES], W - 36, H - 48, 54, TEXT, 2)


func engine(c: Control) -> void:
	back(c)
	var s = me()
	if s == null: return
	var W := c.size.x
	var H := c.size.y
	var i := 0
	for key in Rules.SYSTEMS:
		var y = v(v(s, "sys", {}), key, {})
		var hp: float = v(y, "hp", 100.0) / 100.0
		var out: bool = true if v(y, "out", false) else false
		var Y := H * (i + 0.5) / 4.0
		var col := DANGER if out else health(hp)
		if i: c.draw_rect(Rect2(36, H * i / 4.0, W - 72, 2), LINE)
		txt(c, Rules.SYSTEMS[key].name.to_upper(), 40, Y - 14, 66, DANGER if out and blink() else TEXT)
		bar(c, Rect2(40, Y + 30, 330, 14), hp, col)
		for n in 4: c.draw_rect(Rect2(430 + n * 84, Y - 34, 72, 68), HOT if n < int(v(y, "power", 0)) else DIM)
		txt(c, "BROKEN" if out else "%d%%" % roundi(hp * 100), W - 36, Y, 50 if out else 66, col, 2)
		i += 1


func radio_screen(c: Control) -> void:
	back(c)
	var W := c.size.x
	var H := c.size.y
	var loud := 0.25 + 0.75 * maxf(0.0, 1.0 - fmod(time, 6.0) / 2.5)
	var p := PackedVector2Array()
	for x in range(0, int(W) + 6, 6): p.append(Vector2(x, 30 + sin(x * 0.09 + time * 6.0) * sin(x * 0.023 + time) * 22 * loud))
	c.draw_polyline(p, Color(GOOD, 0.8), 3.0)
	if radio.is_empty(): txt(c, "Radio is quiet", W * 0.5, H * 0.65, 42, MUTED, 1)
	else: # the newest message, in up to three lines
		var m := radio[0]
		c.draw_multiline_string(font, Vector2(14, 92), m.text, HORIZONTAL_ALIGNMENT_LEFT, W - 24, 38, 3, {"info": TEXT, "good": GOOD, "warn": DANGER}.get(m.kind, TEXT))


func board(c: Control) -> void:
	back(c)
	var W := c.size.x
	var H := c.size.y
	var l: Array = v(sim, "islands", [])
	var n := 0
	for q in l: if v(q, "owner", -1) == 0: n += 1
	txt(c, "ISLANDS", 26, 38, 48, MUTED)
	txt(c, "YOU HOLD %d OF %d" % [n, l.size()], W - 26, 38, 48, HOT, 2)
	for i in l.size():
		var is_ = l[i]
		var x := 26.0 if i < 6 else W * 0.5 + 14
		var y := 104.0 + (i % 6) * 70
		var k = is_.get("known") if not is_ is Dictionary else is_.known
		var r := Rect2(x, y - 29, W * 0.5 - 40, 58)
		c.draw_rect(r, DIM)
		c.draw_rect(Rect2(x, y - 29, 16, 58), owner_color(k))
		txt(c, v(is_, "name", ""), x + 32, y, 50, TEXT if k != null else Color("6f9791"))
		txt(c, "?" if k == null else RES.get(v(is_, "res", ""), ""), r.end.x - 14, y, 40, MUTED, 2)


func owner_color(k) -> Color:
	if k == null: return Color("3d5a57")
	return Color("e07b2a") if int(k) == 0 else Color("d03a2e") if int(k) == 1 else Color("a9b7b0")


# ---------- the chart ----------
## The sign of a unit. r: half of the size
func mark(c: Control, p: Vector2, type: String, side: int, a: float, r: float) -> void:
	var col := Color("ff9638") if side == 0 else Color("ff5a48")
	var f := Vector2.from_angle(a)
	var n := f.orthogonal()
	var s: PackedVector2Array
	match type:
		"tank": s = [p + (f + n * 0.8) * r, p + (f - n * 0.8) * r, p - (f + n * 0.8) * r, p - (f - n * 0.8) * r]
		"soldiers": s = [p + (f * 0.9) * r, p + (n * 0.55 + f * 0.1) * r, p + (n * 0.75 - f * 0.7) * r, p - (n * 0.75 + f * 0.7) * r, p + (f * 0.1 - n * 0.55) * r]
		"gunboat", "barge": s = [p + f * r * 1.3, p + (f * 0.3 + n * 0.6) * r, p + (n * 0.6 - f) * r, p - (n * 0.6 + f) * r, p + (f * 0.3 - n * 0.6) * r]
		"scout", "striker", "lifter": s = [p + f * r * 1.2, p + (n * 1.1 - f * 0.8) * r, p - f * r * 0.35, p - (n * 1.1 + f * 0.8) * r]
		"missile": s = [p + f * r * 1.3, p + n * r * 0.35 - f * r, p - n * r * 0.35 - f * r]
		"carrier": s = [p + f * r * 1.7, p + (f * 0.9 + n * 0.55) * r, p + (n * 0.6 - f * 1.5) * r, p - (n * 0.6 + f * 1.5) * r, p + (f * 0.9 - n * 0.55) * r]
		_: s = [p + f * r, p + n * r, p - f * r, p - n * r]
	c.draw_colored_polygon(s, col)
	s.append(s[0])
	c.draw_polyline(s, Color("06100f"), maxf(1.5, r * 0.18), true)


func chart(c: Control) -> void:
	var K := c.size.x / Rules.MAP_W
	var font_k := c.size.x / 1200.0
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("0a2630"))
	if sim == null: return
	var l: Array = v(sim, "islands", [])
	if shapes.is_empty():
		for q in l:
			var s := [PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
			for i in 120:
				var d := Vector2.from_angle(TAU * i / 120)
				var r := Rules.shore(q.x, q.z, q.r, TAU * i / 120)
				for j in 3: s[j].append((Vector2(q.x, q.z) + d * (r + [0.0, 22.0, 60.0][j])) * K)
			shapes[q.id] = s
	for q in l: c.draw_colored_polygon(shapes[q.id][2], Color("0d303b"))
	for q in l: c.draw_colored_polygon(shapes[q.id][1], Color("134250"))
	for i in range(1, 12): c.draw_line(Vector2(i * 200 * K, 0), Vector2(i * 200 * K, c.size.y), Color(TEAL, 0.10), 1.5)
	for i in range(1, 8): c.draw_line(Vector2(0, i * 200 * K), Vector2(c.size.x, i * 200 * K), Color(TEAL, 0.10), 1.5)
	var s = me()
	for q in l:
		var k = q.known
		var col := owner_color(k)
		var p: PackedVector2Array = shapes[q.id][0]
		c.draw_colored_polygon(p, col.lerp(Color("27413f"), 0.45 if k != null else 0.6))
		var o := p.duplicate()
		o.append(o[0])
		c.draw_polyline(o, col.lightened(0.15), 4.0 * font_k, true)
		var at := Vector2(q.x, q.z) * K
		var cap: float = v(q, "cap", 0.0)
		if cap > 0.01 and cap < 0.999 and k != null:
			c.draw_arc(at, 24 * font_k, -PI / 2, -PI / 2 + TAU * cap, 32, owner_color(v(q, "cap_side", 0)), 7 * font_k, true)
	if s: # radar range, the way ahead
		var p := Vector2(v(s, "x", 0.0), v(s, "z", 0.0)) * K
		var a: float = v(s, "a", 0.0)
		var sight: float = v(s, "sight", 300.0)
		for i in 40: c.draw_arc(p, sight * K, TAU * i / 40, TAU * (i + 0.5) / 40, 4, Color(HOT, 0.55), 2.5 * font_k)
		c.draw_dashed_line(p, p + Vector2.from_angle(a) * 130 * K, Color(HOT, 0.9), 3 * font_k, 9 * font_k)
		var way: PackedVector2Array = v(s, "path", PackedVector2Array())
		var from := p
		for w in way:
			c.draw_dashed_line(from, w * K, Color(TEXT, 0.6), 3 * font_k, 8 * font_k)
			from = w * K
	for b in v(sim, "buildings", []):
		if v(b, "side", 0) == 1 and not v(b, "known", false): continue
		var p := Vector2(b.x, b.z) * K
		c.draw_rect(Rect2(p - Vector2(5, 5) * font_k, Vector2(10, 10) * font_k), Color("06100f"))
		c.draw_rect(Rect2(p - Vector2(3.5, 3.5) * font_k, Vector2(7, 7) * font_k), Color("ffd2a0") if v(b, "side", 0) == 0 else Color("ffa094"))
	for q in l: # names above the units of the land, but below the ships
		var y: float = (q.z + q.r * 1.0) * K + 26 * font_k
		var size := int(32 * font_k)
		var w := font.get_string_size(q.name, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		c.draw_string_outline(font, Vector2(q.x * K - w / 2, y), q.name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, int(9 * font_k), Color("0a2630"))
		c.draw_string(font, Vector2(q.x * K - w / 2, y), q.name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, TEXT if q.known != null else Color("8fb3ac"))
	for list in ["units", "missiles"]:
		for u in v(sim, list, []):
			if u == s or v(u, "deck", false) or v(u, "below", false) or v(u, "type", "") == "robot" or not sees(u): continue
			var big: bool = v(u, "type", "") == "carrier"
			mark(c, Vector2(u.x, u.z) * K, "missile" if list == "missiles" else str(u.type), u.side, u.a, (16.0 if big else 9.5) * font_k)
	if s: mark(c, Vector2(s.x, s.z) * K, "carrier", 0, s.a, 17 * font_k)
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("2f7a73"), false, 6 * font_k)


## Looks for land in front of the ship
func look_ahead() -> void:
	shallow = 0.0
	var s = me()
	if s == null: return
	if state.has("shallow"):
		shallow = 60.0 if state.shallow is bool and state.shallow else float(state.shallow) if not state.shallow is bool else 0.0
		return
	var back_: bool = v(s, "sp", 0.0) < -0.5
	for d in range(50, 230, 20):
		var p := Vector2(s.x, s.z) + Vector2.from_angle(s.a + (PI if back_ else 0.0)) * d
		for q in v(sim, "islands", []):
			if Rules.dist(p.x, p.y, q.x, q.z) < q.r * 1.3 + 20 and Rules.land_depth(q.x, q.z, q.r, p.x, p.y) > -14.0:
				shallow = d - 40.0
				return
