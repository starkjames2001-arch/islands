class_name UiHangar
extends Control
## Left: what the ship can build. Each card has one button Build with the price, and the weapons of the next unit. Right: the queue and the units on board. The middle stays free for the view of the deck.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const BETTER := {
	"tank": "Better than soldiers on open ground and against gun towers.",
	"soldiers": "Better than a tank in trenches, behind rocks and on steep islands. They need less Steel and Fuel, but more Manpower.",
} ## which of the two takes this island? See docs/SOLDIERS.md
const BUILD := ["tank", "soldiers", "gunboat", "scout", "striker", "lifter", "missile"]

var ui: Ui
var left: PanelContainer
var right: PanelContainer
var cards := {} ## unit type -> {"build": Button, "price": the first line on it, "nums": {good: Label}, "why": Label, "name": Label, "text": Label, "ink": what has the colour of the words}
var queue_box: VBoxContainer
var queue_count: Label
var board_box: GridContainer
var board_count: Label
var chips := {} ## unit type -> {weapon -> card}
var hint: Label ## what the marked weapon means
var about: Label ## the weapon that the pointer touched last
var about_text: Label
var _about := ["tank", ""]
var bars: Array = [] ## for each unit in work: [UiBar, Label with the time]
var _chose := ["", -99.0] ## the type whose weapon the player chose last, and when
var need: Button
var _q := "-"
var _b := "-"


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	left = K.panel(Vector2(14, 12))
	right = K.panel(Vector2(14, 12))
	add_child(left)
	add_child(right)
	left.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	right.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	right.grow_horizontal = GROW_DIRECTION_BEGIN
	var list := K.col(6)
	list.size_flags_vertical = SIZE_EXPAND_FILL
	for t in BUILD:
		list.add_child(_card(t))
	hint = K.label("", 16, T.MUTED)
	left.add_child(K.col(8, [K.heading("Build", hint), K.scroll(list)]))
	queue_box = K.col(6)
	queue_count = K.label("", 16, T.MUTED)
	board_box = GridContainer.new()
	board_box.columns = 2
	board_box.add_theme_constant_override("h_separation", 6)
	board_box.add_theme_constant_override("v_separation", 6)
	board_count = K.label("", 16, T.MUTED)
	about = K.label("", 20, T.TEXT, "num")
	about_text = K.wrap("", 16)
	var all := K.col(9, [
		K.heading("In work", queue_count), queue_box, K.gap(4),
		K.heading("On board", board_count), board_box, K.gap(4),
		about, about_text])
	right.add_child(K.scroll(all))
	place()


func _card(t: String) -> Control:
	var d: Dictionary = Rules.UNITS[t]
	var price := K.row(4)
	price.alignment = BoxContainer.ALIGNMENT_CENTER
	var word := K.label("Build", 17, T.TEXT, "bold")
	price.add_child(word)
	price.add_child(K.gap(0, 4))
	var nums := {}
	var ink := [word]
	for r in ["steel", "men", "fuel"]:
		if d[r] > 0:
			var n := K.label(str(int(d[r])), 18, T.TEXT, "num")
			var i := K.icon(r, 15, T.MUTED)
			price.add_child(i)
			price.add_child(n)
			price.add_child(K.gap(0, 1))
			nums[r] = n
			ink.append(i)
	var why := K.label("", 16, Color("e8c25a"), "cond")
	why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var words := K.col(-5, [price, why])
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var build := K.button("", "", "", func() -> void:
		ui.used["train"] = true
		ui.result(ui.sim.train(ui.carrier(), t), "click"))
	build.custom_minimum_size.x = T.u(176)
	build.add_child(words)
	words.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var name := K.label(d.name, 18, T.TEXT, "bold")
	var body := K.col(3, [K.row(9, [K.icon(t, 32, T.TEXT), K.grow(name), build])])
	var text: Label
	if not Rules.KITS.has(t): # the others tell it at the right, so that all cards fit
		text = K.wrap(d.text, 16)
		body.add_child(text)
	if t == "missile": # without a launcher the button leads to its place in the ship
		need = K.button("", "", "", func() -> void: ui.go_build("launcher"))
		need.custom_minimum_size.x = T.u(176)
		need.tooltip_text = "The ship needs a missile launcher. Click: go to its place"
		need.hide()
		body.get_child(0).add_child(need)
	if Rules.KITS.has(t):
		body.add_child(_weapons(t))
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", T.box(Color(T.RAISED, 0.55), T.LINE, 1, Vector2(10, 4)))
	c.mouse_filter = MOUSE_FILTER_PASS
	c.tooltip_text = "%s\n%s" % [d.text, BETTER[t]] if BETTER.has(t) else d.text
	if Rules.KITS.has(t):
		c.mouse_entered.connect(func() -> void: _about = [t, ""]; refresh())
	c.add_child(body)
	cards[t] = {"build": build, "price": price, "nums": nums, "why": why, "name": name, "text": text, "ink": ink}
	return c


## The weapons of a type, one click each. The choice stays for all units that come after.
func _weapons(t: String) -> Control:
	var h := K.row(4)
	chips[t] = {}
	for kit in Rules.KITS[t]:
		var l := K.label(Rules.KITS[t][kit].name, 17, T.TEXT, "cond")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var c: UiCard = K.grow(UiCard.make(l, func():
			_about = [t, ""]
			_chose = [t, ui.time]
			var why = ui.sim.set_kit(0, t, kit)
			ui.result(why if why is String else "", "click"), Vector2(4, 2)))
		c.mouse_entered.connect(func(): _about = [t, kit]; refresh())
		h.add_child(c)
		chips[t][kit] = c
	return h


func left_width() -> float:
	return 420.0 * maxf(1, 1 + (T.k - 1) * 0.6)


func place() -> void:
	var y := T.u(T.TOP) + 12
	if ui.top.under_goal and ui.top.under_goal.visible: # with large text the goal stands under the top line
		y += T.u(40)
	left.offset_left = T.EDGE
	left.offset_right = T.EDGE + left_width()
	left.offset_top = y
	left.offset_bottom = -T.EDGE
	right.offset_right = -T.EDGE
	right.offset_left = -T.EDGE - 364.0 * maxf(1, 1 + (T.k - 1) * 0.6)
	right.offset_top = y
	right.offset_bottom = -T.EDGE - ui.strip.height() - 10


## The price of a unit now: a Yard ship needs fewer people, ship tanks save Fuel.
func _price(t: String, good: String) -> float:
	return RefitRules.men_for(ui.sim, 0, t) if good == "men" else RefitRules.fuel_for(ui.sim, 0, t) if good == "fuel" else Rules.UNITS[t][good]


func refresh() -> void:
	var s := ui.me()
	var c := ui.carrier()
	var goal := _goal_unit()
	for t: String in cards:
		var d: Dictionary = Rules.UNITS[t]
		var one: Dictionary = cards[t]
		var why := why_not(t)
		var main := t == goal and why == ""
		one.build.theme_type_variation = "MainButton" if main else "BuildButton" if why == "" else ""
		K.put(one.why, why)
		one.why.visible = why != ""
		for part: CanvasItem in one.ink:
			K.tint(part, T.ON_ORANGE if main else T.TEXT if why == "" else T.FAINT)
		for r: String in one.nums:
			K.put(one.nums[r], str(int(_price(t, r))))
			K.tint(one.nums[r], T.ON_ORANGE if main else T.DANGER if s.get(r) < _price(t, r) else T.TEXT if why == "" else T.FAINT)
		var full := ""
		for r: String in one.nums:
			if s.get(r) < _price(t, r):
				full += "\n" + RefitRules.short(ui.sim, r, _price(t, r))
		one.build.tooltip_text = "Build: %s%s" % [d.name.to_lower(), full]
		if t == "missile":
			var no := ui.missing("launcher")
			need.visible = no != ""
			one.build.visible = no == ""
			K.put(need, {"Not built": "Build a launcher", "In work": "Launcher: in work", "Destroyed": "Repair the launcher", "Switched off": "Launcher: is off"}.get(no, "Launcher: no power"))
			K.put(one.text, "%d of %d on board. %s" % [c.missiles, Rules.MISSILES, d.text])
	var kind: String = _chose[0]
	var chosen: bool = kind != "" and ui.time - _chose[1] < 6.0
	K.put(hint, "Next %s: %s" % [Rules.UNITS[kind].name.to_lower(), Rules.KITS[kind][s.kit.get(kind, Rules.KITS[kind].keys()[0])].name.to_lower()] if chosen else "Marked weapon: for the next unit")
	K.tint(hint, T.TEAL if chosen else T.MUTED)
	_queue(c)
	_board(c)
	_kits(s)


## How many units are in work at the same time: a Yard ship builds two.
func _works() -> int:
	return 2 if ui.refit() != null and RefitRules.role(ui.sim) == "yard" else 1


## Why the ship cannot build this now, in the few words that fit on the button, and how long. "" = it can. The rules say the same in Sim.train.
func why_not(t: String) -> String:
	var c := ui.carrier()
	var d: Dictionary = Rules.UNITS[t]
	if t == "missile":
		if c.missiles + c.queue.filter(func(q: Dictionary) -> bool: return q.type == t).size() >= Rules.MISSILES:
			return "%d is the most" % Rules.MISSILES
	elif ui.sim.count(0) + ui.sim.queued(0) >= ui.sim.cap(0):
		return "%d units is the most" % ui.sim.cap(0)
	if c.queue.size() >= 6:
		return "6 in work: wait %d s" % ceili(c.queue[0].left)
	var words := "" # the good that comes last
	var last := -1.0
	for r: String in ["steel", "men", "fuel"]:
		var gap: float = _price(t, r) - ui.me().get(r)
		if gap <= 0.0:
			continue
		var net: float = SupplyRules.flow(ui.sim, r).net
		var wait := gap / net * 60.0 if net >= 0.1 else INF
		if wait > last:
			last = wait
			words = "%d %s short: %s" % [ceili(gap), SupplyRules.NAMES[r], RefitRules.about(wait) if wait < INF else "none comes"]
	return words


## The unit that the goal wants now: its button is the orange one. "" = none.
func _goal_unit() -> String:
	var words := ui.goals.text.to_lower()
	if "build" in words:
		for t: String in BUILD:
			if Rules.UNITS[t].name.to_lower() in words:
				return t
	return ""


func _queue(c: Ent) -> void:
	var most := _works()
	var key := ",".join(c.queue.map(func(q): return "%s%s" % [q.type, q.get("kit", "")])) + str(most)
	if key != _q:
		_q = key
		K.clear(queue_box)
		bars.clear()
		K.put(queue_count, "%d of 6%s" % [c.queue.size(), ", two at a time" if most > 1 else ""] if c.queue.size() else "")
		if c.queue.is_empty():
			queue_box.add_child(K.label("Nothing. Click Build on the left.", 16, T.MUTED))
		for i in mini(most, c.queue.size()):
			queue_box.add_child(_in_work(c.queue[i], i))
		if c.queue.size() > most:
			var h := K.row(6)
			for i in range(most, c.queue.size()):
				var w: Dictionary = c.queue[i]
				var card := UiCard.make(K.row(5, [K.icon("robots" if w.get("kit", "") == "robots" else w.type, 22), K.icon("close", 9, T.FAINT)]), func(): _cancel(i), Vector2(9, 4))
				card.tooltip_text = "%s. Click to cancel it" % Rules.UNITS[w.type].name
				h.add_child(card)
			queue_box.add_child(h)
	for i in bars.size():
		var q: Dictionary = c.queue[i]
		bars[i][0].put(1.0 - q.left / Rules.UNITS[q.type].time)
		K.put(bars[i][1], "%d s" % ceili(q.left / c.ship.get("build", 1.0)))


## One unit in work: its name, the time and how far it is
func _in_work(q: Dictionary, i: int) -> Control:
	var bar := UiBar.make(6, T.TEAL)
	var left_time := K.label("", 16, T.MUTED, "num")
	bars.append([bar, left_time])
	var x := K.button("", "close", "FlatButton", func(): _cancel(i))
	x.icon = UiIcons.tex("close", 14)
	x.tooltip_text = "Cancel. You get the goods back"
	var kit: String = Rules.KITS.get(q.type, {}).get(q.get("kit", ""), {}).get("name", "")
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", T.box(T.RAISED, T.LINE, 1, Vector2(12, 3)))
	var name := K.label(Rules.UNITS[q.type].name + (", " + kit.to_lower() if kit != "" else ""), 17, T.TEXT, "medium")
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(K.row(11, [K.icon("robots" if q.get("kit", "") == "robots" else q.type, 26), K.grow(K.col(3, [K.row(6, [K.grow(name), left_time]), bar])), x]))
	return box


func _cancel(i: int) -> void:
	var why = ui.sim.cancel(ui.carrier(), i)
	ui.result(why if why is String else "", "click")


func _board(c: Ent) -> void:
	var n := {}
	var inside: int = c.bay.size() + c.out.size()
	for u in ui.mine:
		if ui.aboard.has(u.id):
			var k := UiIcons.of(u)
			n[k] = n.get(k, 0) + 1
	var key := str(n)
	K.put(board_count, "%d of %d places inside" % [inside, ui.refit().get("bay") if ui.refit() and ui.refit().get("bay") else Rules.BAY])
	if key == _b:
		return
	_b = key
	K.clear(board_box)
	if n.is_empty():
		board_box.add_child(K.label("Nothing. New units stay here until you send them.", 16, T.MUTED))
	for k in ["tank", "robots", "soldiers", "gunboat", "striker", "scout", "lifter"]:
		if not n.has(k):
			continue
		var name: String = "Robot tank" if k == "robots" else Rules.UNITS[k].name
		var l := K.label(Ui.count(name, n[k]), 17, T.TEXT, "num")
		var card: UiCard = K.grow(UiCard.make(K.row(9, [K.icon(k, 24), K.grow(K.col(-3, [l, K.label("Send them" if n[k] > 1 else "Send it", 16, T.TEAL, "medium")]))]), func(): _send(k), Vector2(10, 4)))
		card.tooltip_text = "Opens the map with these units selected. Then right click a place"
		board_box.add_child(card)


## There is no separate launch step: the units are selected on the map, and the next right click sends them.
func _send(k: String) -> void:
	var ids := []
	for u in ui.mine:
		if ui.aboard.has(u.id) and UiIcons.of(u) == k:
			ids.append(u.id)
	ui.select(ids)
	ui.station.emit("map")


func _kits(s: Object) -> void:
	for t in chips:
		var now: String = s.kit.get(t, Rules.KITS[t].keys()[0])
		for kit in chips[t]:
			chips[t][kit].selected = kit == now
	var at: String = _about[1] if _about[1] != "" else s.kit.get(_about[0], Rules.KITS[_about[0]].keys()[0])
	var kit: Dictionary = Rules.KITS[_about[0]][at]
	K.put(about, Rules.UNITS[_about[0]].name)
	K.put(about_text, "%s\n%s%s: %s" % [Rules.UNITS[_about[0]].text, BETTER[_about[0]] + "\n" if BETTER.has(_about[0]) else "", kit.name, kit.text])
