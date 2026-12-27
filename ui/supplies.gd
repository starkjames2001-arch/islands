class_name UiSupplies
extends Control
## The Supplies list, under the top line: what the ship has, what comes in and goes out, and what still waits on an island.
## It opens with a key or a click on the goods in the top line, and stays open until the player closes it.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const WIDE := 400.0
const LOW := {"steel": 8.0, "men": 5.0, "fuel": 8.0} ## less than this is short
const SPARE := 40.0 ## from here the list offers a trade
const MUCH := {"steel": 80.0, "men": 60.0, "fuel": 100.0} ## more than this waits for nothing
const JOB_ICON := {"supply": "barge", "hold": "armour", "port": "load"}
const GOODS := [
	["steel", "Steel", T.ORANGE_HI],
	["men", "Manpower", T.GOOD],
	["fuel", "Fuel", Color("e8c25a")],
]

var ui: Ui
var open := false
var panel: PanelContainer
var box: VBoxContainer
var scroll: ScrollContainer
var _was := []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = K.panel(Vector2(18, 14), T.PANEL_CARD)
	add_child(panel)
	box = K.col(3)
	scroll = K.scroll(box)
	panel.add_child(scroll)
	panel.hide()
	place()


func place() -> void:
	panel.position = Vector2(T.EDGE, T.u(T.TOP) + 8)
	panel.custom_minimum_size.x = T.u(WIDE)
	panel.reset_size()


func toggle() -> void:
	open = not open
	if open:
		ui.used["supplies"] = true
	_was = []
	refresh()


func refresh() -> void:
	panel.visible = open and ui.sim != null
	if not panel.visible:
		return
	var rows := lines()
	if rows == _was:
		_fit()
		return
	_was = rows
	K.clear(box)
	for r: Array in rows:
		box.add_child(_row(r))
	_fit()


## With large text and many islands the list scrolls: it never covers the cards at the bottom.
func _fit() -> void:
	var low := maxf(ui.strip.height(), ui.tray.height() if ui.mode == "map" else 0.0)
	var high := minf(box.get_combined_minimum_size().y, size.y - panel.position.y - low - T.EDGE - 36.0)
	if not is_equal_approx(scroll.custom_minimum_size.y, high):
		scroll.custom_minimum_size.y = high
	panel.reset_size()


## [kind, words, number, color, net rate]. kind: an icon for the head of a good, "" for a line, "isle" for an island (more: its id and its job),
## "small" for more about that line, "note" for a full sentence, "head" for the line over the numbers.
func lines() -> Array:
	var out := [["head", "%s closes this list" % Keys.label("supplies"), "a minute", T.FAINT]]
	for g: Array in GOODS:
		var f := SupplyRules.flow(ui.sim, g[0])
		out.append([g[0], g[1], str(int(ui.me().get(g[0]))), g[2], _signed(f.net)])
		out.append(["note"] + advice(g[0], ui.me().get(g[0]), f.net))
		if ui.me().get(g[0]) >= SPARE:
			var port: Object = IsleRoles.port_of(ui.sim, 0)
			if port != null:
				out.append(["trade", g[0], SupplyRules.why_no_trade(ui.sim, 0, g[0]), T.TEXT])
			elif ui.me().get(g[0]) >= MUCH[g[0]]:
				out.append(["small", "An island with the job Port can trade it", "", T.MUTED])
		for one: Dictionary in f["in"]:
			if one.isle == "":
				out.append(["", one.name, "+%s" % _num(one.n), T.GOOD])
				continue
			var i: Object = ui.sim.island(one.isle)
			var home: bool = one.name != i.name # people from its houses
			var bad: String = trouble(ui, i) if not home else ""
			var job: String = "  %s" % IsleRoles.NAMES[i.job] if one.pump and not home else ""
			out.append(["isle", one.name, "+%s" % _num(one.n), T.GOOD if bad == "" else T.ORANGE_HI, one.isle, job])
			if bad != "":
				out.append(["small", bad, "", T.ORANGE_HI])
		for one: Dictionary in f.out:
			out.append(["", one.name, "-%s" % _num(one.n), T.DANGER])
	return out


## One sentence that fits the moment: [words, "", colour]
func advice(good: String, have: float, net: float) -> Array:
	var name: String = SupplyRules.NAMES[good]
	var warn := Color("e8c25a")
	if have < LOW[good]:
		for i: Object in ui.sim.islands:
			if i.owner == 0 and i.res == good and not ui.sim.has_pump(i):
				return ["%s is short: build a supply depot on %s" % [name, i.name], "", warn]
		var to := UiNext.best(ui, good)
		if to != null:
			return ["%s is short: take %s" % [name, to.name] + (", or build houses" if good == "men" else ""), "", warn]
		return ["%s is short: wait with new units" % name, "", warn]
	if net < -0.05:
		return ["You use more than you get: empty in %s" % RefitRules.about(-have / net * 60.0), "", warn]
	if have >= MUCH[good]:
		match good:
			"steel":
				return ["More than you use: build on your ship" + (". The engineers wait" if ui.idle_engineers() else ", or more units"), "", T.GOOD]
			"men":
				return ["More than you use: build tanks and soldiers", "", T.GOOD]
		return ["More than you use: build planes" + (" or a large engine" if ui.refit() != null and RefitRules.has(ui.sim, 0, "big_engine") <= 0.0 else " and missiles"), "", T.GOOD]
	return ["Enough for %d tanks" % int(have / Rules.UNITS.tank[good]), "", T.MUTED]


## What is wrong with the supply of an island, or "".
static func trouble(own: Ui, i: Object) -> String:
	if not own.sim.has_pump(i):
		return "No supply depot. Click to build one"
	if i.job_t > 0.0:
		return "Nothing until the change is ready: %d s" % ceili(i.job_t)
	if i.job != "port" and SupplyRules.boat_of(own.sim, i) == null:
		return "%s. New boat in %d s" % ["The enemy sank its boat" if own.sim.t - i.lost_t < IsleRoles.RED else "No boat yet", ceili(maxf(0.0, i.boat_t))]
	return ""


## One line for the island card: "17 Steel a minute to your ship. Boat here in 5 s".
static func gives(own: Ui, i: Object) -> String:
	if i.job_t > 0.0:
		return "No %s while the job changes" % SupplyRules.NAMES[i.res]
	var n := _num(SupplyRules.brings(own.sim, i))
	var good: String = SupplyRules.NAMES[i.res]
	if i.job == "port":
		return "%s %s a minute, at once. A Port needs no boat" % [n, good]
	var port: Object = SupplyRules.unloads_at(own.sim, i)
	var line := "%s %s a minute to %s. " % [n, good, "your ship" if port == null else "the Port on " + port.name]
	var u := SupplyRules.boat_of(own.sim, i)
	if u == null:
		return "No %s now. The next boat is ready in %d s" % [good, ceili(maxf(0.0, i.boat_t))]
	if u.task == "home":
		return line + "Boat %s in %d s" % ["here" if port == null else "there", ceili(SupplyRules.arrives(own.sim, u))]
	return line + ("Boat goes back for more" if u.dist_xz(i.dock_at.x, i.dock_at.y) > SupplyRules.AT_DOCK else "Boat loads at the dock")


## The net sum of a good. A small sum shows its first decimal, so that a loss never reads as 0.
static func rate(v: float) -> String:
	return "+0/min" if absf(v) < 0.05 else "%+.1f/min" % v if absf(v) < 1.0 else "%+d/min" % roundi(v)


static func _signed(v: float) -> String:
	return rate(v).trim_suffix("/min")


static func _num(v: float) -> String:
	return "%d" % roundi(v) if v >= 5.0 or is_equal_approx(v, roundf(v)) else "%.1f" % v


func _row(r: Array) -> Control:
	if r[0] == "note":
		var note := K.wrap(r[1], 15, r[3])
		note.custom_minimum_size.x = T.u(WIDE) - 36.0 # the width first, or the list gets too high
		return note
	if r[0] == "head":
		return K.row(8, [K.grow(K.label(r[1], 15, r[3])), K.label(r[2], 16, T.MUTED, "cond")])
	if r[0] == "trade":
		return _trade(r[1], r[2])
	if r[0] == "small":
		return K.row(8, [K.gap(0, 10), K.label(r[1], 15, r[3])])
	if r[0] == "isle":
		var b := K.button("", "", "FlatButton", func(): _open(r[4]))
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS # the list is made again all the time
		b.custom_minimum_size.y = T.u(32)
		b.tooltip_text = "Open %s on the map" % ui.sim.island(r[4]).name
		var line := K.row(8, [K.gap(0, 10), K.label(r[1], 16, T.TEXT), K.grow(K.label(r[5], 16, T.MUTED)), K.label(r[2], 17, r[3], "num")])
		line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		b.add_child(line)
		return b
	if r[0] == "":
		return K.row(8, [K.gap(0, 10), K.grow(K.label(r[1], 16, T.TEXT)), K.label(r[2], 17, r[3], "num")])
	return K.col(0, [K.gap(6), K.row(8, [K.icon(r[0], 20, r[3]), K.label(r[1], 19, T.TEXT, "title"), K.grow(K.label(r[2], 21, T.TEXT, "num")), K.label(r[4], 21, T.DANGER if r[4].begins_with("-") else T.TEXT, "num")])])


## "Trade 20 for" and a button for each other good. When it is not possible now, the buttons stay, but off: so the list does not move.
func _trade(give: String, why: String) -> Control:
	var wait: float = ui.me().trade_t
	var words := "Trade %d for" % int(SupplyRules.GIVE) if why == "" else "Trade in %d s" % ceili(wait) if wait > 0.0 else "Enemies at Port"
	var line := K.row(8, [K.gap(0, 10), K.grow(K.label(words, 15, T.TEXT if why == "" else T.MUTED))])
	for g: Array in GOODS:
		if g[0] == give:
			continue
		var b := K.button("%d %s" % [int(SupplyRules.GET), g[1]], "", "", func(): ui.result(ui.sim.trade(0, give, g[0])))
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		b.disabled = why != ""
		b.tooltip_text = why
		line.add_child(b)
	return line


## The island card on the map. The camera goes there.
func _open(id: String) -> void:
	var i: Object = ui.sim.island(id)
	ui.open_island(id)
	ui.look_at.emit(i.x, i.z)
