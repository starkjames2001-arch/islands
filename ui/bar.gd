class_name UiBar
extends Control
## A thin bar for health, progress or fuel.

var value := 1.0
var color := UiTheme.GOOD


static func make(h := 5.0, c := UiTheme.GOOD) -> UiBar:
	var b := UiBar.new()
	b.custom_minimum_size = Vector2(20, h)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.color = c
	return b


func put(v: float, c := color) -> void:
	v = clampf(v, 0, 1)
	if absf(v - value) > 0.004 or c != color or v == 0 and value != 0:
		value = v
		color = c
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(0, 0, size.x * value, size.y), color)
