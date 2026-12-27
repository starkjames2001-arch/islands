class_name UiEngine
extends Control
## Power: the ship from the side with its four systems, and one large power bar for each of them.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const KEYS := ["engine", "repair", "radar", "guns"] ## from the stern to the bow
const ICON := {"engine": "engine", "repair": "repair", "radar": "radar", "guns": "weapons"}
const WHAT := {"engine": "Top speed", "repair": "Repair speed", "radar": "The ship sees", "guns": "Loading speed"}
const RATE := {"engine": [0.15, 0.7, 1, 1.18, 1.35], "radar": [90, 200, 300, 400, 500], "guns": [0, 0.65, 1, 1.3, 1.6], "repair": [0, 0.5, 1, 1.7, 2.6]}

const WARN := Color("e8c25a")
## Three settings for all cells: [name, what it does, icon]
const PRESETS := {
	"fight": ["Fight", "The weapons first, then the engines", "weapons"],
	"sail": ["Sail", "The engines first, then the radar", "helm"],
	"repair": ["Repair", "Repair first, then the engines", "repair"],
}
## Who gets the next unit of power, after one for each system
const NEXT := {
	"fight": ShipBrain.POWER_FIGHT,
	"sail": ["engine", "engine", "radar", "repair", "engine", "radar", "guns", "radar", "repair", "guns", "repair", "guns"],
	"repair": ["repair", "repair", "engine", "repair", "guns", "engine", "radar", "guns", "engine", "radar", "guns", "radar"],
}

var ui: Ui
var panel: PanelContainer
var ship: Ship
var cols := {}
var sets := {} ## preset -> UiCard
var free: Label
var pips: HBoxContainer
var gear: HFlowContainer ## the equipment that takes or gives power. A click switches it
var _gear := "-"


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = K.panel(Vector2(24, 18))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	panel.grow_horizontal = GROW_DIRECTION_BOTH
	free = K.label("", 17, T.MUTED)
	pips = K.row(4)
	for i in Rules.POWER + 6: # two generators give 6 more
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(12, 20)
		r.size_flags_vertical = SIZE_SHRINK_CENTER
		r.mouse_filter = MOUSE_FILTER_IGNORE
		pips.add_child(r)
	ship = Ship.new()
	ship.own = self
	panel.custom_minimum_size.x = 1088.0 * maxf(1.0, 1.0 + (T.k - 1.0) * 0.5)
	ship.custom_minimum_size = Vector2(1040, 250) * maxf(1.0, 1.0 + (T.k - 1.0) * 0.5) # so wide that the columns do not move when the words change
	var h := K.row(20)
	for k in KEYS:
		h.add_child(_col(k))
	gear = HFlowContainer.new()
	gear.add_theme_constant_override("h_separation", 8)
	gear.add_theme_constant_override("v_separation", 6)
	var three := K.row(8)
	for id: String in PRESETS:
		var c: UiCard = K.grow(UiCard.make(K.row(10, [K.icon(PRESETS[id][2], 24), K.col(-3, [K.label(PRESETS[id][0], 19, T.TEXT, "bold"), K.label(PRESETS[id][1], 16, T.MUTED)])]), func() -> void: use(id), Vector2(14, 4)))
		c.mouse_entered.connect(refresh)
		c.mouse_exited.connect(refresh)
		sets[id] = c
		three.add_child(c)
	panel.add_child(K.col(6, [K.row(12, [K.grow(K.label("Power", 24, T.TEXT, "title")), free, pips]), three, ship, h, gear]))
	place()


func _draw() -> void: # the console behind has the same values in large words: nobody should read them there
	draw_rect(Rect2(Vector2.ZERO, size), Color(T.BG, T.COVER))


func place() -> void:
	panel.offset_top = T.u(T.TOP) + 60
	panel.offset_bottom = panel.offset_top
	ship.visible = T.k < 1.15 # large words need its room


func _col(k: String) -> Control:
	var name := K.label(Rules.SYSTEMS[k].name, 20, T.TEXT, "title")
	var value := K.label("", 26, T.TEXT, "num")
	value.custom_minimum_size.y = T.u(36) # the arrow comes from a higher font
	var what := K.label(WHAT[k], 16, T.MUTED)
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


## What the equipment of the ship does for a system: 1 = nothing
func gear_rate(k: String) -> float:
	var d = ui.carrier().get("ship")
	return d.get(k, 1.0) if d is Dictionary else 1.0


func refresh() -> void:
	var sys: Dictionary = ui.carrier().sys
	var sight: float = ui.sim.weather().sight
	var sum := 0
	var after := _after() # what a click at the pointer would do
	var spare := ui.carrier().power_max as int
	var takes := PackedStringArray()
	for k in KEYS:
		var y: Dictionary = sys[k]
		var hands: float = ui.carrier().hands.get(k, 1.0) * gear_rate(k) # fewer people work slower, and the equipment helps
		var c: Dictionary = cols[k]
		var p := int(y.power)
		sum += p
		spare -= p
		var then := int(after.get(k, p))
		var lost := then < p
		var now := effect(k, p, y, sight, hands)
		var new := effect(k, then, y, sight, hands)
		K.put(c.value, "Broken" if y.out else now if then == p or now == new else _change(now, new))
		K.tint(c.value, T.DANGER if y.out else WARN if lost else T.GOOD if then > p else T.TEXT)
		K.put(c.next, "No use: broken" if y.out and then > p else "Loses %d power" % (p - then) if lost else "%d power" % then if then > p else
			"%d power: %s" % [p + 1, effect(k, p + 1, y, sight, hands)] if after.is_empty() and p < 4 and not y.out else "")
		K.tint(c.next, WARN if lost or y.out else T.MUTED)
		if lost and c.bar.hover < 0:
			var name: String = Rules.SYSTEMS[k].name
			takes.append("%s: %s" % [name, "broken, it loses nothing now" if y.out else _change(now, new)])
		c.hp.put(y.hp / 100.0, K.hp_color(y.hp / 100.0))
		K.put(c.hurt, "Health %d%%" % ceili(y.hp))
	var all := Rules.POWER
	var stopped := ""
	if ui.refit():
		var now := RefitRules.after(ui.sim)
		all = now.power
		sum = all - now.free
		if not now.stops.is_empty():
			stopped = RefitRules.ITEMS[ui.refit().slots[now.stops[0]].item].name
	for k: String in KEYS:
		cols[k].bar.put(int(sys[k].power), sys[k].out, int(after.get(k, sys[k].power)), maxi(0, spare) if after.is_empty() else 0)
	for id: String in sets:
		var to := preset(id)
		sets[id].selected = KEYS.all(func(k: String) -> bool: return to[k] == int(sys[k].power))
		sets[id].tooltip_text = _effect(to)
	K.put(free, "A click takes power. %s" % ", ".join(takes) if not takes.is_empty() else "No power for the %s: take some from a system" % stopped.to_lower() if stopped != "" else "%d power is free: click a system" % (all - sum) if sum < all else "All %d power is in use" % all)
	K.tint(free, WARN if not takes.is_empty() else T.DANGER if stopped != "" else T.GOOD if sum < all else T.MUTED)
	for i in pips.get_child_count():
		(pips.get_child(i) as ColorRect).visible = i < maxi(all, sum)
		(pips.get_child(i) as ColorRect).color = T.GOOD.darkened(0.35) if i >= sum else T.ORANGE
	_equipment()
	ship.look(sys)


## "40 → 34 kn"
static func _change(now: String, new: String) -> String:
	return "%s → %s" % [now.get_slice(" ", 0), new]


## {system: power} after a click at the pointer. Empty when it is on no cell.
func _after() -> Dictionary:
	for k: String in KEYS:
		var bar: Power = cols[k].bar
		if bar.hover > 0:
			return CarrierRules.power_after(ui.carrier(), k, bar.target(bar.hover))
	for id: String in sets:
		if sets[id].hot:
			return preset(id)
	return {}


## {system: power} of one of the three settings. Equipment without power gets its units first. A broken system gets one unit, not more.
func preset(id: String) -> Dictionary:
	var c := ui.carrier()
	var left: int = c.power_max
	if ui.refit():
		for one: Dictionary in ui.refit().slots.values():
			if one.state == "ok" and one.on and one.stop == "power" and left > KEYS.size():
				left -= UiPlace.numbers_of(one.item, one.mark).power
	var out := {}
	for k: String in KEYS:
		out[k] = 0
	var first: Array = [] # the first unit of each, the most important system before the others
	for k: String in NEXT[id]:
		if k not in first:
			first.append(k)
	for k: String in first + NEXT[id].filter(func(q: String) -> bool: return not c.sys[q].out):
		if left > 0 and out[k] < 4:
			out[k] += 1
			left -= 1
	return out


## What changes with these units: "Top speed 24 → 31 kn"
func _effect(to: Dictionary) -> String:
	var out: PackedStringArray = []
	for k: String in KEYS:
		var y: Dictionary = ui.carrier().sys[k]
		var hands: float = ui.carrier().hands.get(k, 1.0) * gear_rate(k)
		var a := effect(k, int(y.power), y, ui.sim.weather().sight, hands)
		var b := effect(k, to[k], y, ui.sim.weather().sight, hands)
		if a != b:
			out.append("%s %s" % [WHAT[k], _change(a, b)])
	return "\n".join(out) if out.size() else "The ship has this setting now"


## Sets all cells at once: first the systems give, then they take.
func use(id: String) -> void:
	var to := preset(id)
	for by: int in [-1, 1]:
		for k: String in KEYS:
			while signi(to[k] - int(ui.carrier().sys[k].power)) == by and ui.sim.set_power(0, k, by):
				pass
	ui.used["power"] = true
	ui.sound.emit("click")
	refresh()


## One card for each thing on the ship that takes or gives power.
func _equipment() -> void:
	var r := ui.refit()
	var key := ""
	if r:
		for id: String in r.slots:
			var one: Dictionary = r.slots[id]
			if one.state == "ok" and RefitRules.ITEMS[one.item].power != 0:
				key += "%s %s %s %s %s," % [id, one.item, one.on, one.get("stop", ""), one.get("mark", "")]
	if key == _gear:
		return
	_gear = key
	K.clear(gear)
	gear.visible = key != ""
	if key == "":
		return
	gear.add_child(K.label("Equipment", 17, T.MUTED))
	for part in key.split(",", false):
		var l := part.split(" ")
		var id := l[0]
		var units: int = UiPlace.numbers_of(l[1], l[4]).power
		var on: bool = l[2] == "true"
		var stop := l[3] != ""
		var word := "off" if not on else "no Fuel" if l[3] == "fuel" else "no power" if stop else "%d" % units if units > 0 else "+%d" % -units
		var c := UiCard.make(K.row(8, [K.icon(l[1], 20, T.FAINT if not on else T.DANGER if stop else T.TEXT), K.label(RefitRules.MARKS[l[4]].name if l[4] != "" else RefitRules.ITEMS[l[1]].name, 17, T.TEXT if on else T.FAINT, "medium"),
			K.icon("engine", 14, T.ORANGE_HI if on and not stop else T.FAINT), K.label(word, 17, T.DANGER if stop and on else T.TEXT if on else T.FAINT, "num")]), func() -> void:
				RefitRules.switch(ui.sim, id, not on)
				ui.result("", "click"), Vector2(12, 4))
		c.tooltip_text = "Click: switch it %s" % ("off" if on else "on")
		gear.add_child(c)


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


## Four large cells. While the pointer is on one, the cells that a click would light or put out, in all systems, have a mark. Click or drag sets the power. A click on the last lit cell takes it away.
class Power:
	extends Control
	var own: UiEngine
	var key := ""
	var value := -1
	var out := false
	var then := -1 ## the power after a click at the pointer, maybe on another bar
	var spare := 0 ## units that nobody uses: the next cells have a mark
	var hover := -1
	var _drag := false

	func _ready() -> void:
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		mouse_exited.connect(func(): hover = -1; own.refresh(); queue_redraw())

	func put(v: int, broken: bool, next: int, more: int) -> void:
		if v != value or broken != out or next != then or more != spare:
			spare = more
			value = v
			out = broken
			then = next
			queue_redraw()

	## What a click on cell n does: the last lit cell goes out.
	func target(n: int) -> int:
		return n - 1 if n == value and not _drag else n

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
			else:
				own.refresh()

	func _draw() -> void:
		var w := (size.x - 18) / 4
		for i in 4:
			var r := Rect2(i * (w + 6), 0, w, size.y)
			var on := i < value
			var c := (T.DANGER.darkened(0.3) if out else T.ORANGE) if on else T.RAISED
			draw_rect(r, c)
			if on and i >= then: # it goes out
				draw_rect(r, Color(T.BG, 0.72))
				draw_rect(r.grow(-1.5), WARN, false, 3)
				draw_line(r.position + Vector2(w * 0.35, r.size.y / 2), r.position + Vector2(w * 0.65, r.size.y / 2), WARN, 4)
			elif not on and i < then: # it lights
				draw_rect(r, Color(T.ORANGE, 0.35))
				draw_rect(r.grow(-1.0), T.ORANGE_HI, false, 2)
			elif i == value and spare > 0 and not out: # a free unit can go here
				draw_rect(r.grow(-1.0), T.GOOD, false, 2)
				draw_line(r.get_center() - Vector2(8, 0), r.get_center() + Vector2(8, 0), T.GOOD, 3)
				draw_line(r.get_center() - Vector2(0, 8), r.get_center() + Vector2(0, 8), T.GOOD, 3)
			elif not on:
				draw_rect(r, T.LINE, false, 1)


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
