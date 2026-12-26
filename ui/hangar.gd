class_name UiHangar
extends Control
## Left: what the ship can build. Right: the queue, the units on board and their weapons. The middle stays free for the view of the deck.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const BUILD := ["tank", "gunboat", "barge", "scout", "striker", "lifter", "missile"]
const ARMED := ["tank", "gunboat", "striker", "scout"]
const KIT_ICON := {"cannon": "tower", "missile": "missile", "aa": "flak", "robots": "robots", "torpedo": "torpedo", "rocket": "missile", "bomb": "load", "camera": "camera", "radar": "radar"}

var ui: Ui
var left: PanelContainer
var right: PanelContainer
var cards := {}
var queue_box: VBoxContainer
var queue_count: Label
var board_box: GridContainer
var board_count: Label
var tabs := {}
var chips: GridContainer
var kit_text: Label
var arm := "tank"
var bar: UiBar
var left_time: Label
var _q := "-"
var _b := "-"
var _k := "-"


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
	left.add_child(K.col(10, [K.heading("Build"), K.scroll(list)]))
	queue_box = K.col(6)
	queue_count = K.label("", 16, T.MUTED)
	board_box = GridContainer.new()
	board_box.columns = 2
	board_box.add_theme_constant_override("h_separation", 6)
	board_box.add_theme_constant_override("v_separation", 6)
	board_count = K.label("", 16, T.MUTED)
	var tab_row := K.row(4)
	for t in ARMED:
		var c: UiCard = K.grow(UiCard.make(K.row(0, [K.grow(K.gap()), K.icon(t, 24), K.grow(K.gap())]), func(): arm = t; ui.sound.emit("click"); refresh(), Vector2(4, 6)))
		c.tooltip_text = Rules.UNITS[t].name
		tab_row.add_child(c)
		tabs[t] = c
	chips = GridContainer.new()
	chips.columns = 2
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	kit_text = K.wrap("", 16)
	kit_text.custom_minimum_size.y = T.u(42)
	kit_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var all := K.col(9, [
		K.heading("In work", queue_count), queue_box, K.gap(4),
		K.heading("On board", board_count), board_box, K.gap(4),
		K.heading("Weapons"), tab_row, chips, kit_text])
	right.add_child(K.scroll(all))
	place()


func _card(t: String) -> UiCard:
	var d: Dictionary = Rules.UNITS[t]
	var cost := K.row(4)
	var nums := {}
	for r in ["parts", "fuel"]:
		if d[r] > 0:
			var n := K.label(str(int(d[r])), 18, T.TEXT, "num")
			cost.add_child(K.icon(r, 15, T.ORANGE_HI if r == "parts" else Color("e8c25a")))
			cost.add_child(n)
			cost.add_child(K.gap(0, 3))
			nums[r] = n
	var name := K.row(8, [K.grow(K.label(d.name, 18, T.TEXT, "bold")), cost])
	var text := K.wrap(d.text, 15)
	text.add_theme_constant_override("line_spacing", -2)
	var c := UiCard.make(K.row(14, [K.icon(t, 38, T.TEXT), K.grow(K.col(0, [name, text]))]), func():
		ui.used["train"] = true
		ui.result(ui.sim.train(ui.carrier(), t), "click"), Vector2(14, 8))
	c.custom_minimum_size.y = T.u(82)
	c.size_flags_vertical = SIZE_EXPAND_FILL
	cards[t] = [c, nums, name.get_child(0)]
	return c


func left_width() -> float:
	return 392.0 * maxf(1, 1 + (T.k - 1) * 0.6)


func place() -> void:
	var y := T.u(T.TOP) + 12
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
		cards[t][0].off = not ok
		K.tint(cards[t][2], T.TEXT if ok else T.MUTED)
		if t == "missile":
			K.put(cards[t][2], "Cruise missile, %d of %d" % [c.missiles, Rules.MISSILES])
	_queue(c)
	_board(c)
	_kits(s)


func _queue(c: Ent) -> void:
	var key := ",".join(c.queue.map(func(q): return "%s%s" % [q.type, q.get("kit", "")]))
	if key != _q:
		_q = key
		K.clear(queue_box)
		bar = null
		K.put(queue_count, "%d of 6" % c.queue.size() if c.queue.size() else "")
		if c.queue.is_empty():
			queue_box.add_child(K.label("Nothing. Click a card on the left.", 16, T.MUTED))
		else:
			var q: Dictionary = c.queue[0]
			bar = UiBar.make(6, T.TEAL)
			left_time = K.label("", 16, T.MUTED, "num")
			var x := K.button("", "close", "FlatButton", func(): _cancel(0))
			x.icon = UiIcons.tex("close", 14)
			x.tooltip_text = "Cancel. You get the goods back"
			var kit: String = Rules.KITS.get(q.type, {}).get(q.get("kit", ""), {}).get("name", "")
			var first := PanelContainer.new()
			first.add_theme_stylebox_override("panel", T.box(T.RAISED, T.LINE, 1, Vector2(12, 3)))
			var name := K.label(Rules.UNITS[q.type].name + (", " + kit.to_lower() if kit != "" else ""), 17, T.TEXT, "medium")
			name.clip_text = true
			name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			first.add_child(K.row(11, [K.icon("robots" if q.get("kit", "") == "robots" else q.type, 26), K.grow(K.col(3, [K.row(6, [K.grow(name), left_time]), bar])), x]))
			queue_box.add_child(first)
			if c.queue.size() > 1:
				var h := K.row(6)
				for i in range(1, c.queue.size()):
					var w: Dictionary = c.queue[i]
					var card := UiCard.make(K.row(5, [K.icon("robots" if w.get("kit", "") == "robots" else w.type, 22), K.icon("close", 9, T.FAINT)]), func(): _cancel(i), Vector2(9, 4))
					card.tooltip_text = "%s. Click to cancel it" % Rules.UNITS[w.type].name
					h.add_child(card)
				queue_box.add_child(h)
	if bar and c.queue.size():
		var q: Dictionary = c.queue[0]
		bar.put(1.0 - q.left / Rules.UNITS[q.type].time)
		K.put(left_time, "%d s" % ceili(q.left))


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
	K.put(board_count, "%d of %d places inside" % [inside, Rules.BAY])
	if key == _b:
		return
	_b = key
	K.clear(board_box)
	if n.is_empty():
		board_box.add_child(K.label("Nothing. New units stay here until you send them.", 16, T.MUTED))
	for k in ["tank", "robots", "gunboat", "striker", "scout", "lifter", "barge"]:
		if not n.has(k):
			continue
		var name: String = "Robot tank" if k == "robots" else "Drone" if k == "striker" else "Scout" if k == "scout" else Rules.UNITS[k].name
		var l := K.label("%d %s%s" % [n[k], name, "s" if n[k] > 1 else ""], 17, T.TEXT, "num")
		var card: UiCard = K.grow(UiCard.make(K.row(9, [K.icon(k, 24), K.grow(K.col(-3, [l, K.label("Send them" if n[k] > 1 else "Send it", 15, T.TEAL, "medium")]))]), func(): _send(k), Vector2(10, 4)))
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
	for t in tabs:
		tabs[t].selected = t == arm
	var now: String = s.kit.get(arm, Rules.KITS[arm].keys()[0])
	var key := arm + now
	if key == _k:
		return
	_k = key
	K.clear(chips)
	for kit in Rules.KITS[arm]:
		var on: bool = kit == now
		var c: UiCard = K.grow(UiCard.make(K.row(8, [K.icon(KIT_ICON.get(kit, "weapons"), 18, T.TEAL if on else T.MUTED), K.label(Rules.KITS[arm][kit].name, 16, T.TEXT, "medium")]), func():
			var why = ui.sim.set_kit(0, arm, kit)
			ui.result(why if why is String else "", "click"), Vector2(10, 4)))
		c.selected = on
		c.tooltip_text = Rules.KITS[arm][kit].text
		chips.add_child(c)
	K.put(kit_text, "%s: %s" % [Rules.UNITS[arm].name, Rules.KITS[arm][now].text])
