class_name UiMessages
extends Control
## The page Last messages, under the top line, in the place of the Supplies list: the last 20 messages with their time, the newest first.
## It opens with the button Messages in the top line. A part of UiToasts, which holds the messages.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const WIDE := 440.0

var ui: Ui
var panel: PanelContainer
var box: VBoxContainer
var scroll: ScrollContainer
var ears: Label ## what the radio hears of the enemy


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = K.panel(Vector2(18, 14), T.PANEL_CARD)
	add_child(panel)
	box = K.col(4)
	scroll = K.scroll(box)
	var x := K.button("", "close", "FlatButton", close)
	x.icon = UiIcons.tex("close", 14)
	x.tooltip_text = "Close (Esc)"
	ears = K.label("", 16, T.MUTED)
	panel.add_child(K.col(6, [K.row(8, [K.grow(K.label("Last messages", 22, T.TEXT, "title")), x]), K.row(8, [K.icon("radio", 18, UiToasts.VOICE), ears]), scroll]))
	panel.hide()


func place() -> void:
	panel.position = Vector2(T.EDGE, _top())
	panel.custom_minimum_size.x = T.u(WIDE)
	_fit()


func toggle() -> void:
	if panel.visible:
		close()
		return
	if ui.supplies.open:
		ui.supplies.toggle()
	panel.show()
	refresh()
	ui.toasts.place()


func close() -> void:
	if panel.visible:
		panel.hide()
		ui.toasts.place()


## Never two lists at one time, and none in a view without a pointer.
func sync() -> void:
	if panel.visible and (ui.supplies.open or not ui.pointer_free() or ui.mode in Ui.SHELL):
		close()
	elif panel.visible and panel.position.y != _top():
		place()


## With large text the goal stands under the top line: then the page begins under it.
func _top() -> float:
	return T.u(T.TOP) + 8.0 + (T.u(36.0) if ui.top.under_goal and ui.top.under_goal.visible else 0.0)


func refresh() -> void:
	if not panel.visible:
		return
	K.clear(box)
	ears.text = "\n".join(UiDraw.lines(Rival.signal_words(ui.sim) if ui.sim is Sim else Rival.HEARS, T.u(WIDE) - 36.0 - T.u(18) - 8.0, 16))
	var all: Array[Dictionary] = ui.toasts.log
	if all.is_empty():
		box.add_child(K.label("No messages yet.", 16, T.MUTED))
	for i in range(all.size() - 1, -1, -1):
		box.add_child(_row(all[i]))
	_fit()


func _row(q: Dictionary) -> Control:
	var time := K.label(K.clock(q.t), 16, T.MUTED, "num")
	time.custom_minimum_size.x = T.u(44)
	var room := T.u(WIDE) - 36.0 - T.u(44) - T.u(18) - 24.0 - 10.0
	var h := K.row(8, [time, K.icon(UiToasts.ICON[q.kind], 18, UiToasts.COLOR[q.kind])])
	var show: Button = null
	if q.at != null:
		show = K.button("Show", "", "FlatButton", func() -> void: ui.look_at.emit(q.at.x, q.at.y))
		show.tooltip_text = "Show the place on the map"
		show.add_theme_color_override("font_color", T.TEAL)
		room -= show.get_combined_minimum_size().x
	h.add_child(K.grow(K.label("\n".join(UiDraw.lines(UiToasts.words(q), room, 16, "medium" if q.big else "text", 9)), 16, T.TEXT, "medium" if q.big else "text")))
	if show:
		h.add_child(show)
	return h


func _fit() -> void:
	var low := maxf(ui.strip.height(), ui.tray.height() if ui.mode == "map" else 0.0)
	scroll.custom_minimum_size.y = minf(box.get_combined_minimum_size().y, maxf(120.0, ui.root.size.y - panel.position.y - low - T.EDGE - T.u(T.BTN) - 56.0 - ears.get_combined_minimum_size().y))
	panel.reset_size()
