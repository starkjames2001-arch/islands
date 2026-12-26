class_name UiStrip
extends Control
## The seven stations, always at the bottom right. The number is the key.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")

var ui: Ui
var panel: PanelContainer
var cells := {}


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
		var num := K.label(str(i + 1), 16, T.MUTED, "num")
		var icon := K.icon(s[0], 20)
		var name := K.label(s[2], 15, T.MUTED, "cond")
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var card := UiCard.make(K.col(-1, [K.row(5, [K.grow(K.gap()), num, icon, K.grow(K.gap())]), name]), func():
			ui.sound.emit("click")
			ui.station.emit(s[0]), Vector2(3, 3))
		card.custom_minimum_size = Vector2(T.u(62), T.u(46))
		card.tooltip_text = "%s (%d)" % [s[1], i + 1]
		card.tab = true
		card.look()
		h.add_child(card)
		cells[s[0]] = [card, [num, icon, name]]
	place()


func look() -> void:
	for id in cells:
		var on: bool = id == ui.mode
		var c: Array = cells[id]
		c[0].selected = on
		for n in c[1]:
			K.tint(n, T.ON_ORANGE if on else T.TEXT if n is TextureRect else T.MUTED)


func place() -> void:
	panel.offset_right = -T.EDGE
	panel.offset_bottom = -T.EDGE


func width() -> float:
	return panel.get_combined_minimum_size().x


func height() -> float:
	return panel.get_combined_minimum_size().y
