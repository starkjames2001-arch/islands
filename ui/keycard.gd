class_name UiKeyCard
extends Control
## The keys of the present station. The key H, or the last cell of the station strip, shows and hides it.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")

var ui: Ui
var panel: PanelContainer
var _page := ""


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = K.panel(Vector2(16, 12), T.PANEL_CARD)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	panel.grow_horizontal = GROW_DIRECTION_BEGIN
	panel.grow_vertical = GROW_DIRECTION_BEGIN


## A key like it is on the keyboard. The names of actions become keys here.
static func cap(text: String, size := 16.0) -> Control:
	var h := K.row(4)
	for one in [text] if not text.begins_with("{") or text == "{stations}" else text.split(" "):
		var p := PanelContainer.new()
		var real: bool = text.begins_with("{") or text == "Esc"
		p.add_theme_stylebox_override("panel", T.box(T.TEXT if real else T.RAISED_HI, Color.TRANSPARENT, 0, Vector2(7, 1)))
		p.mouse_filter = MOUSE_FILTER_IGNORE
		p.size_flags_vertical = SIZE_SHRINK_CENTER
		var l := K.label(Keys.fill(one), size, T.BG if real else T.TEXT, "num")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size.x = T.u(12)
		p.add_child(l)
		h.add_child(p)
	return h


## The rows of one page of Keys.PAGES
static func rows(id: String, first := 0.0, size := 16.0) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 5)
	g.mouse_filter = MOUSE_FILTER_IGNORE
	for r in Keys.PAGES[id][1]:
		var c := cap(r[0], size)
		c.custom_minimum_size.x = first
		g.add_child(c)
		g.add_child(K.label(r[1], size, T.TEXT))
	return g


func refresh() -> void:
	visible = ui.keys_on and ui.mode not in Ui.SHELL
	if not visible:
		_page = ""
		return
	var id := ui.keys_page()
	if id != _page:
		_page = id
		K.clear(panel)
		var box := K.col(8)
		panel.add_child(box)
		if Keys.PAGES.has(id):
			box.add_child(K.heading(Keys.PAGES[id][0]))
			box.add_child(rows(id, T.u(104)))
			box.add_child(K.line())
		box.add_child(rows("all", T.u(104)))
		panel.reset_size()
	place()


## At the right over the strip. In the hangar and next to a card of the map it stands left of them.
func place() -> void:
	var x := -T.EDGE
	var up := T.EDGE + ui.strip.height() + 10
	if ui.mode == "hangar":
		x = ui.hangar.right.offset_left - 10
		up = T.EDGE + ui.strip.height() + 10
	elif ui.mode == "map":
		up = T.EDGE + maxf(ui.strip.height(), ui.tray.height()) + 10
		if ui.side.panel.visible:
			x -= ui.side.panel.size.x + 10
	panel.offset_right = x
	panel.offset_left = x
	panel.offset_bottom = -up
	panel.offset_top = -up
