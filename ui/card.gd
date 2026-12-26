class_name UiCard
extends PanelContainer
## A large thing to click that holds other Controls. States: normal, hover, pressed, selected, disabled.

signal pressed(shift: bool)
signal twice

var selected := false: set = _sel
var off := false: set = _off
var hot := false
var held := false
var pad := Vector2(12, 10)
var accent := UiTheme.TEAL
var tab := false ## a tab: no frame, and orange when it is selected


static func make(kids: Control, act := Callable(), pad_ := Vector2(12, 10)) -> UiCard:
	var c := UiCard.new()
	c.pad = pad_
	c.add_child(kids)
	c.custom_minimum_size.y = UiTheme.u(UiTheme.BTN)
	if act.is_valid():
		c.pressed.connect(func(_s: bool): act.call())
	c.look()
	return c


func _ready() -> void:
	mouse_entered.connect(func(): hot = true; look())
	mouse_exited.connect(func(): hot = false; held = false; look())
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _sel(v: bool) -> void:
	if v != selected:
		selected = v
		look()


func _off(v: bool) -> void:
	if v != off:
		off = v
		look()


func look() -> void:
	var bg := UiTheme.RAISED
	var line := UiTheme.LINE
	if off:
		bg = Color(UiTheme.RAISED_LO, 0.55)
		line = Color(UiTheme.LINE, 0.5)
	if selected:
		bg = Color("1f3a3b")
		line = accent
	if hot:
		bg = bg.lightened(0.06)
		line = accent if selected else UiTheme.FAINT
	if held and not off:
		bg = UiTheme.RAISED_LO
		line = accent
	if tab:
		line = Color.TRANSPARENT
		bg = (UiTheme.ORANGE_HI if hot else UiTheme.ORANGE) if selected else UiTheme.RAISED_LO if held else UiTheme.RAISED_HI if hot else Color.TRANSPARENT
	add_theme_stylebox_override("panel", UiTheme.box(bg, line, 0 if tab else 1, pad))


func _gui_input(e: InputEvent) -> void:
	var b := e as InputEventMouseButton
	if b == null or b.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if b.pressed and b.double_click:
		twice.emit()
	elif b.pressed:
		held = true
		look()
	elif held:
		held = false
		look()
		if Rect2(Vector2.ZERO, size).has_point(b.position):
			pressed.emit(b.shift_pressed)
