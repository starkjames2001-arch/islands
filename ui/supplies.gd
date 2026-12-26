class_name UiSupplies
extends Control
## The Supplies list, under the top line: what the ship has, what comes in and goes out, and what still waits on an island.
## It opens with a key or a click on the goods in the top line, and stays open until the player closes it.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const WIDE := 400.0
const GOODS := [
	["steel", "Steel", "Builds everything: units, buildings and your ship", T.ORANGE_HI],
	["men", "Manpower", "People for units and for your ship", T.GOOD],
	["fuel", "Fuel", "Runs everything: new units, missiles and engines", Color("e8c25a")],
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


## [kind, words, number, color]. kind: an icon for the head of a good, "" for a line, "small" for more about that line, "note" for a full sentence.
func lines() -> Array:
	var out := []
	for g: Array in GOODS:
		out.append([g[0], g[1], str(int(ui.me().get(g[0]))), g[3]])
		out.append(["note", g[2], "", T.MUTED])
		var f := SupplyRules.flow(ui.sim, g[0])
		for one: Dictionary in f["in"]:
			if one.isle == "":
				out.append(["", one.name, "+%s" % _num(one.n), T.GOOD])
				continue
			if not one.pump:
				out.append(["", one.name, "needs a pump", T.ORANGE_HI])
				continue
			out.append(["", one.name, "+%s" % _num(one.n) if one.boat != null else "no boat", T.GOOD if one.boat != null else T.DANGER])
			out.append(["small", boat_words(ui, ui.sim.island(one.isle)), "", T.MUTED])
		for one: Dictionary in f.out:
			out.append(["", one.name, "-%s" % _num(one.n), T.DANGER])
		if g[0] == "steel" and ui.refit() != null:
			out.append(["note", "More at once: clear scrap on board, take new islands, stop at wrecks at sea.", "", T.MUTED])
	out.append(["note", "You have %d units. Each unit needs people. They are lost when it is destroyed." % ui.sim.count(0), "", T.MUTED])
	out.append(["note", "For each minute. A far island brings less.   %s closes this list" % Keys.label("supplies"), "", T.FAINT])
	return out


## What the supply boat of an island does now.
static func boat_words(own: Ui, i: Object) -> String:
	var u := SupplyRules.boat_of(own.sim, i)
	if u == null:
		return "A new supply boat is ready in %d s" % ceili(maxf(0.0, i.boat_t))
	var also := " and %d people" % int(u.folk) if u.folk >= 1.0 else ""
	if u.task == "home":
		return "Boat brings %d%s, here in %d s" % [int(u.load), also, ceili(SupplyRules.arrives(own.sim, u))]
	if u.dist_xz(i.dock_at.x, i.dock_at.y) > SupplyRules.AT_DOCK:
		return "Boat goes back for more. %d wait at the dock" % int(i.stock)
	return "Boat loads at the dock: %d%s" % [int(u.load), also]


static func _num(v: float) -> String:
	return "%d" % roundi(v) if v >= 5.0 or is_equal_approx(v, roundf(v)) else "%.1f" % v


func _row(r: Array) -> Control:
	if r[0] == "note":
		var note := K.wrap(r[1], 15, r[3])
		note.custom_minimum_size.x = T.u(WIDE) - 36.0 # the width first, or the list gets too high
		return note if r[3] != T.FAINT else K.col(0, [K.gap(6), note])
	if r[0] == "small":
		return K.row(8, [K.gap(0, 10), K.label(r[1], 15, r[3])])
	if r[0] == "":
		return K.row(8, [K.gap(0, 10), K.grow(K.label(r[1], 16, T.TEXT)), K.label(r[2], 17, r[3], "num")])
	return K.col(0, [K.gap(6), K.row(8, [K.icon(r[0], 20, r[3]), K.grow(K.label(r[1], 19, T.TEXT, "title")), K.label(r[2], 21, T.TEXT, "num")])])
