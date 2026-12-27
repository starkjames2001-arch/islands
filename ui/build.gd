class_name UiBuild
extends Control
## The choice for one place, right there: the player walks to it, presses E, and picks with a number. The view stays behind it.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")

signal opened(on: bool) ## Game shows the pointer while the panel is open

var ui: Ui
var panel: PanelContainer
var place_ui: UiPlace
var scroll: ScrollContainer
var bye: Label
var steel: Label
var slot := "" ## the panel is open for this place


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = K.panel(Vector2(18, 14), T.PANEL_CARD)
	panel.visible = false
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
	panel.grow_horizontal = GROW_DIRECTION_BEGIN
	panel.grow_vertical = GROW_DIRECTION_BOTH
	place_ui = UiPlace.new()
	place_ui.ui = ui
	place_ui.numbers = true
	scroll = K.scroll(place_ui)
	bye = K.label("", 16, T.FAINT)
	panel.add_child(K.col(10, [UiPlace.More.over(scroll), bye]))
	place()


func place() -> void:
	panel.custom_minimum_size.x = 470.0 * maxf(1.0, 1.0 + (T.k - 1.0) * 0.7)
	panel.offset_right = -T.EDGE - 40.0
	panel.offset_left = panel.offset_right


func open(id: String) -> void:
	slot = id
	place_ui.open(id)
	bye.text = Keys.fill("Esc or {use}: leave")
	panel.visible = true
	_fit()
	ui.sound.emit("click")
	opened.emit(true)


func close() -> void:
	if slot == "":
		return
	slot = ""
	panel.visible = false
	opened.emit(false)


## True: the key was for the panel.
func key(k: Key) -> bool:
	if slot == "":
		return false
	var act := Keys.action(k)
	if act == "use":
		close()
	elif k >= KEY_1 and k <= KEY_9:
		place_ui.pick(k - KEY_1)
	elif act in ["forward", "back"]:
		place_ui.step(1 if act == "back" else -1)
	elif k in [KEY_ENTER, KEY_KP_ENTER]:
		if place_ui.focus < 0:
			place_ui.step(1)
		else:
			place_ui.pick(place_ui.focus)
	elif act in ["pause", "help"]:
		return false
	return true


func refresh() -> void:
	if slot == "":
		return
	if ui.mode != "bridge" or ui.refit() == null:
		close()
		return
	place_ui.refresh()
	_fit()


## The panel is as high as its words, but it never covers the top line and the strip.
func _fit() -> void:
	var room := size.y - 2.0 * (T.u(T.TOP) + 40.0 + ui.strip.height())
	scroll.custom_minimum_size.y = minf(place_ui.get_combined_minimum_size().y, room)
	panel.offset_top = 0.0
	panel.offset_bottom = 0.0
