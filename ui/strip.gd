class_name UiStrip
extends Control
## The stations, always at the bottom right, each with its key. The last cell shows the keys of the station.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")

var ui: Ui
var panel: PanelContainer
var cells := {}
var help: UiCard
var marks := {} ## station -> Mark


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = K.panel(Vector2(4, 4), T.PANEL_SOFT)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	panel.grow_horizontal = GROW_DIRECTION_BEGIN
	panel.grow_vertical = GROW_DIRECTION_BEGIN
	var h := K.row(2)
	panel.add_child(h)
	for i in Ui.STATIONS.size():
		var s: Array = Ui.STATIONS[i]
		var num := K.label(Keys.label("to_" + s[0]), 16, T.MUTED, "num")
		var icon := K.icon(s[0], 20)
		var name := K.label(s[2], 16, T.MUTED, "cond")
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var card := UiCard.make(K.col(-1, [K.row(5, [K.grow(K.gap()), num, icon, K.grow(K.gap())]), name]), func():
			ui.sound.emit("click")
			ui.station.emit(s[0]), Vector2(3, 3))
		card.custom_minimum_size = Vector2(T.u(60), T.u(46))
		card.tooltip_text = "%s (%s)" % [s[1], Keys.label("to_" + s[0])]
		card.tab = true
		card.look()
		h.add_child(card)
		if s[0] in ["ship", "engine", "crew"]:
			marks[s[0]] = Mark.new()
			card.add_child(marks[s[0]])
		cells[s[0]] = [card, [num, icon, name]]
	var key := K.row(0, [K.grow(K.gap()), UiKeyCard.cap("{help}"), K.grow(K.gap())])
	var word := K.label("Keys", 16, T.MUTED, "cond")
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help = UiCard.make(K.col(1, [key, word]), func(): ui.show_keys(not ui.keys_on), Vector2(3, 3))
	help.custom_minimum_size = Vector2(T.u(48), T.u(46))
	help.tooltip_text = "Show the keys of this station (%s)" % Keys.label("help")
	h.add_child(help)
	place()


func look() -> void:
	help.selected = ui.keys_on
	for id in cells:
		var on: bool = id == ui.mode
		var c: Array = cells[id]
		c[0].selected = on
		for n in c[1]:
			K.tint(n, T.ON_ORANGE if on else T.TEXT if n is TextureRect else T.MUTED)


## A red number: things that are wrong there. A small orange bar on Ship: the engineers have no job.
func refresh() -> void:
	var said := {"ship": PackedStringArray(), "engine": PackedStringArray(), "crew": PackedStringArray()}
	for one in ui.problems():
		if one.bad:
			said[one.at].append(one.text)
	var idle := ui.idle_engineers()
	for s: Array in Ui.STATIONS:
		if not marks.has(s[0]):
			continue
		var m: Mark = marks[s[0]]
		var words: PackedStringArray = said[s[0]]
		var free: bool = s[0] == "ship" and idle
		if m.count != words.size() or m.free != free:
			m.count = words.size()
			m.free = free
			m.queue_redraw()
		var tip := "%s (%s)" % [s[1], Keys.label("to_" + s[0])]
		if free:
			tip += "\nThe engineers have no job. You can build something"
		for one in words:
			tip += "\n" + one
		cells[s[0]][0].tooltip_text = tip


func place() -> void:
	panel.offset_right = -T.EDGE
	panel.offset_bottom = -T.EDGE


func width() -> float:
	return panel.get_combined_minimum_size().x if panel else 0.0


func height() -> float:
	return panel.get_combined_minimum_size().y if panel else 0.0


## The number at the corner of a cell.
class Mark:
	extends Control
	var count := 0
	var free := false

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if free:
			draw_rect(Rect2(size.x * 0.5 - 13.0, -5.0, 26.0, 4.0), T.ORANGE_HI)
		if count == 0:
			return
		var r := 9.0 * maxf(1.0, T.k)
		var c := Vector2(size.x - r * 0.5, r * 0.3)
		draw_circle(c, r + 1.5, T.BG, true, -1, true)
		draw_circle(c, r, T.COUNT, true, -1, true)
		UiDraw.text(self, c, str(count), 16, Color.WHITE, "num", 0.5)
