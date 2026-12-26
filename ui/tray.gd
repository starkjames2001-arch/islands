class_name UiTray
extends Control
## The units of the player along the bottom of the map: one card for each type. Click = select all of them, double click = go there.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const ORDER := ["carrier", "tank", "robots", "gunboat", "striker", "scout", "lifter", "barge"]

var ui: Ui
var flow: HFlowContainer
var cards := {}


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	flow = HFlowContainer.new()
	flow.mouse_filter = MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	add_child(flow)
	flow.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	flow.grow_vertical = GROW_DIRECTION_BEGIN
	for key in ORDER:
		_make(key)


func _make(key: String) -> void:
	var icon := K.icon(key, 26)
	var name := K.label("", 18, T.TEXT, "num")
	var sub := K.label("", 15, T.MUTED, "cond")
	var bar := UiBar.make(4)
	var card := UiCard.make(K.col(4, [K.row(9, [icon, K.col(-3, [name, sub])]), bar]), Callable(), Vector2(10, 5))
	card.custom_minimum_size.x = T.u(116)
	card.pressed.connect(func(shift: bool): _pick(key, shift))
	card.twice.connect(func(): _go(key))
	card.tooltip_text = "Click: select. Double click: go there"
	card.hide()
	flow.add_child(card)
	cards[key] = [card, name, sub, bar]


func group(key: String) -> Array[Ent]:
	var out: Array[Ent] = []
	for u in ui.mine:
		if (u.kit == "robots") == (key == "robots") and (key == "robots" or u.type == key):
			out.append(u)
	return out


func _pick(key: String, shift: bool) -> void:
	var ids := []
	for u in group(key):
		if not shift or not ui.sel.has(u.id):
			ids.append(u.id)
	if ids.size():
		ui.select(ids, shift)


func _go(key: String) -> void:
	var l := group(key)
	for u in l:
		if not ui.aboard.has(u.id):
			ui.look_at.emit(u.x, u.z)
			return
	if l.size():
		ui.look_at.emit(ui.carrier().x, ui.carrier().z)


func place() -> void:
	flow.offset_left = T.EDGE
	flow.offset_right = -T.EDGE - ui.strip.width() - 12
	flow.offset_bottom = -T.EDGE


func height() -> float:
	return flow.size.y


func refresh() -> void:
	var old := flow.size.y
	for key in cards:
		var l := group(key)
		var c: Array = cards[key]
		c[0].visible = l.size() > 0
		if l.is_empty():
			continue
		var inside := 0
		var hp := 0.0
		var on := 0
		for u in l:
			inside += int(ui.aboard.has(u.id))
			hp += u.hp / u.hp_max
			on += int(ui.sel.has(u.id))
		hp /= l.size()
		var d: String = {"robots": "Robot tank", "scout": "Scout", "striker": "Attack drone", "carrier": "Carrier"}.get(key, Rules.UNITS.get(key, {"name": ""}).name)
		K.put(c[1], d if key == "carrier" else "%d %s%s" % [l.size(), d, "" if l.size() == 1 else "s"])
		K.put(c[2], "%d kn" % roundi(absf(l[0].sp) * 2) if key == "carrier" else "%d on board" % inside if inside else _doing(l))
		c[3].put(hp, K.hp_color(hp))
		c[0].selected = on > 0
	if flow.size.y != old:
		ui.toasts.place()


static func _doing(l: Array[Ent]) -> String:
	var fight := 0
	var go := 0
	for u in l:
		fight += int(u.order.get("t", "") == "attack")
		go += int(u.order.get("t", "") not in ["idle", "hold", "attack"])
	return "fighting" if fight else "on the way" if go else "waiting"
