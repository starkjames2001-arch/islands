class_name UiHangar
extends Control
## Left: what the ship can build, with the weapon of the next unit on its card. Right: the queue and the units on board. The middle stays free for the view of the deck.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const BUILD := ["tank", "gunboat", "scout", "striker", "lifter", "missile"]

var ui: Ui
var left: PanelContainer
var right: PanelContainer
var cards := {}
var queue_box: VBoxContainer
var queue_count: Label
var board_box: GridContainer
var board_count: Label
var chips := {} ## unit type -> {weapon -> card}
var about: Label ## the weapon that the pointer touched last
var about_text: Label
var _about := ["tank", ""]
var bars: Array = [] ## for each unit in work: [UiBar, Label with the time]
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
	left.add_child(K.col(8, [K.heading("Build", K.label("The marked weapon is for the next unit", 16, T.MUTED)), K.scroll(list)]))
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


func _card(t: String) -> UiCard:
	var d: Dictionary = Rules.UNITS[t]
	var cost := K.row(4)
	var nums := {}
	for r in ["steel", "men", "fuel"]:
		if d[r] > 0:
			var n := K.label(str(int(d[r])), 18, T.TEXT, "num")
			cost.add_child(K.icon(r, 15, T.ORANGE_HI if r == "steel" else T.GOOD if r == "men" else Color("e8c25a")))
			cost.add_child(n)
			cost.add_child(K.gap(0, 3))
			nums[r] = n
	var name := K.row(8, [K.grow(K.label(d.name, 18, T.TEXT, "bold")), cost])
	var text := K.wrap(d.text, 16)
	text.add_theme_constant_override("line_spacing", -2)
	var words := K.col(0, [name, text])
	var body := K.col(6, [K.row(12, [K.icon(t, 34, T.TEXT), K.grow(words)])])
	if t == "missile": # the ship needs its launcher first
		need = K.button("Build a missile launcher first", "launcher", "", func() -> void: ui.go_build("launcher"))
		need.add_theme_color_override("font_color", T.ORANGE_HI)
		need.add_theme_color_override("icon_normal_color", T.ORANGE_HI)
		need.hide()
		body.add_child(need)
	if Rules.KITS.has(t):
		body.add_child(_weapons(t))
	var c := UiCard.make(body, func():
		ui.used["train"] = true
		ui.result(ui.sim.train(ui.carrier(), t), "click"), Vector2(12, 6))
	c.custom_minimum_size.y = T.u(62)
	c.size_flags_vertical = SIZE_EXPAND_FILL
	cards[t] = [c, nums, name.get_child(0), text]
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
			var why = ui.sim.set_kit(0, t, kit)
			ui.result(why if why is String else "", "click"), Vector2(4, 2)))
		c.accent = T.ORANGE
		c.mouse_entered.connect(func(): _about = [t, kit]; refresh())
		h.add_child(c)
		chips[t][kit] = c
	return h


func left_width() -> float:
	return 420.0 * maxf(1, 1 + (T.k - 1) * 0.6)


func place() -> void:
	var y := T.u(T.TOP) + 12
	if ui.top.under and ui.top.under.visible: # with large text the goal stands under the top line
		y += T.u(40)
	left.offset_left = T.EDGE
	left.offset_right = T.EDGE + left_width()
	left.offset_top = y
	left.offset_bottom = -T.EDGE
	right.offset_right = -T.EDGE
	right.offset_left = -T.EDGE - 364.0 * maxf(1, 1 + (T.k - 1) * 0.6)
	right.offset_top = y
	right.offset_bottom = -T.EDGE - ui.strip.height() - 10


func refresh() -> void:
	var s := ui.me()
	var c := ui.carrier()
	for t in cards:
		var d: Dictionary = Rules.UNITS[t]
		var ok := true
		for r in cards[t][1]:
			var enough: bool = s.get(r) >= d[r]
			ok = ok and enough
			K.tint(cards[t][1][r], T.TEXT if enough else T.DANGER)
		if t == "missile":
			var no := ui.missing("launcher")
			ok = ok and no == ""
			need.visible = no != ""
			K.put(need, {"Not built": "Build a missile launcher first", "In work": "The missile launcher is in work", "Destroyed": "Repair the missile launcher first", "Switched off": "Switch the missile launcher on"}.get(no, "The missile launcher has no power"))
		var few := "" # the good that comes last
		var last := -1.0
		for r in cards[t][1]:
			var net: float = SupplyRules.flow(ui.sim, r).net
			var wait: float = (d[r] - s.get(r)) / net if net >= 0.1 else INF
			if s.get(r) < d[r] and wait > last:
				last = wait
				few = RefitRules.short(ui.sim, r, d[r])
		K.put(cards[t][3], few if few != "" else d.text)
		K.tint(cards[t][3], Color("e8c25a") if few != "" else T.MUTED)
		cards[t][0].tooltip_text = d.text if few != "" else ""
		cards[t][0].off = not ok
		K.tint(cards[t][2], T.TEXT if ok else T.MUTED)
		if t == "missile":
			K.put(cards[t][2], "Cruise missile, %d of %d" % [c.missiles, Rules.MISSILES])
	_queue(c)
	_board(c)
	_kits(s)


## How many units are in work at the same time: a Yard ship builds two.
func _works() -> int:
	return 2 if ui.refit() != null and RefitRules.role(ui.sim) == "yard" else 1


func _queue(c: Ent) -> void:
	var most := _works()
	var key := ",".join(c.queue.map(func(q): return "%s%s" % [q.type, q.get("kit", "")])) + str(most)
	if key != _q:
		_q = key
		K.clear(queue_box)
		bars.clear()
		K.put(queue_count, "%d of 6%s" % [c.queue.size(), ", two at a time" if most > 1 else ""] if c.queue.size() else "")
		if c.queue.is_empty():
			queue_box.add_child(K.label("Nothing. Click a card on the left.", 16, T.MUTED))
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
	for k in ["tank", "robots", "gunboat", "striker", "scout", "lifter"]:
		if not n.has(k):
			continue
		var name: String = "Robot tank" if k == "robots" else Rules.UNITS[k].name
		var l := K.label("%d %s%s" % [n[k], name, "s" if n[k] > 1 else ""], 17, T.TEXT, "num")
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
	K.put(about, "%s: %s" % [Rules.UNITS[_about[0]].name, Rules.KITS[_about[0]][at].name.to_lower()])
	K.put(about_text, Rules.KITS[_about[0]][at].text)
