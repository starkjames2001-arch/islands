class_name UiSupplies
extends Control
## The Supplies list, under the top line: what the ship has, what comes in and goes out, and what still waits on an island.
## It opens with a key or a click on the goods in the top line, and stays open until the player closes it.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const WIDE := 400.0
const GOODS := [
	["parts", "Parts", "For units and buildings, and some for the ship", T.ORANGE_HI],
	["fuel", "Fuel", "For new units, missiles and engines", Color("e8c25a")],
	["steel", "Steel", "Only for the ship", T.TEXT],
]

var ui: Ui
var open := false
var panel: PanelContainer
var box: VBoxContainer
var _was := []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = K.panel(Vector2(18, 14), T.PANEL_CARD)
	add_child(panel)
	box = K.col(3)
	panel.add_child(box)
	panel.hide()
	place()


func place() -> void:
	panel.position = Vector2(T.EDGE, T.u(T.TOP) + 8)
	panel.custom_minimum_size.x = T.u(WIDE)
	panel.reset_size()


func toggle() -> void:
	open = not open
	_was = []
	refresh()


func refresh() -> void:
	panel.visible = open and ui.sim != null
	if not panel.visible:
		return
	var rows := lines()
	if rows == _was:
		return
	_was = rows
	K.clear(box)
	for r: Array in rows:
		box.add_child(_row(r))
	panel.reset_size()


## [kind, words, number, color]. kind: an icon for the head of a good, "" for a line, "note" for a full sentence.
func lines() -> Array:
	var out := []
	var barges := SupplyRules.barges(ui.sim)
	for g: Array in GOODS:
		if g[0] == "steel" and ui.refit() == null:
			continue
		var have: float = ui.refit().steel if g[0] == "steel" else ui.me().get(g[0])
		out.append([g[0], g[1], str(int(have)), g[3]])
		out.append(["note", g[2], "", T.MUTED])
		var f := SupplyRules.flow(ui.sim, g[0])
		for one: Dictionary in f["in"]:
			if one.n <= 0.0:
				out.append(["", one.name, "needs a pump", T.ORANGE_HI])
				continue
			var words: String = one.name
			if one.wait >= 1.0:
				words += ": %d wait for a barge" % int(one.wait)
			out.append(["", words, "+%s" % _num(one.n), T.GOOD])
		for one: Dictionary in f.out:
			out.append(["", one.name, "-%s" % _num(one.n), T.DANGER])
		if f.sea >= 1.0:
			out.append(["", "On barges, on the way", str(int(f.sea)), T.TEXT])
		if barges == 0 and f["in"].any(func(o: Dictionary) -> bool: return o.wait >= 0.0 and o.n > 0.0):
			out.append(["note", "You have no barge. Build one in the hangar, or the goods stay on the islands.", "", T.DANGER])
		if g[0] == "steel":
			out.append(["note", "More: clear scrap on board, take new islands, stop at wrecks at sea.", "", T.MUTED])
	var most := int(ui.sim.cap(0))
	out.append(["units", "Units", "%d of %d" % [ui.sim.count(0), most], T.GOOD])
	out.append(["note", "Food decides how many units you can have", "", T.MUTED])
	out.append(["", "The ship feeds", str(SupplyRules.BASE), T.TEXT])
	for i: Object in ui.sim.islands:
		if i.owner == 0 and i.res == "food":
			out.append(["", i.name, "+%d" % SupplyRules.FARM if ui.sim.has_pump(i) else "needs a pump", T.GOOD if ui.sim.has_pump(i) else T.ORANGE_HI])
	var eat: int = ui.me().crew.meals.size() if ui.me().crew != null else 0
	if eat > 0:
		out.append(["", "New people in the crew", "-%d" % eat, T.DANGER])
	out.append(["note", "+ and - are for each minute.   %s closes this list" % Keys.label("supplies"), "", T.FAINT])
	return out


static func _num(v: float) -> String:
	return "%d" % roundi(v) if v >= 5.0 or is_equal_approx(v, roundf(v)) else "%.1f" % v


func _row(r: Array) -> Control:
	if r[0] == "note":
		var note := K.wrap(r[1], 15, r[3])
		note.custom_minimum_size.x = T.u(WIDE) - 36.0 # the width first, or the list gets too high
		return note
	if r[0] == "":
		return K.row(8, [K.gap(0, 10), K.grow(K.label(r[1], 16, T.TEXT)), K.label(r[2], 17, r[3], "num")])
	return K.col(0, [K.gap(6), K.row(8, [K.icon(r[0], 20, r[3]), K.grow(K.label(r[1], 19, T.TEXT, "title")), K.label(r[2], 21, T.TEXT, "num")])])
