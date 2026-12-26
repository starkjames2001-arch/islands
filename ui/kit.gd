class_name UiKit
extends RefCounted
## Small builders for Controls, so that all screens use the same parts.

const T := preload("res://ui/theme.gd")


static func label(text: String, size := 16.0, color := T.TEXT, font := "text") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", T.font(font))
	l.add_theme_font_size_override("font_size", T.fs(size))
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func wrap(text: String, size := 16.0, color := T.MUTED, font := "text") -> Label:
	var l := label(text, size, color, font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 40
	return l


static func icon(name: String, size := 24.0, color := T.TEXT) -> TextureRect:
	size = roundf(size * maxf(1.0, T.k))
	var i := TextureRect.new()
	i.texture = UiIcons.tex(name, size)
	i.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	i.modulate = color
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i.set_meta("s", size)
	return i


static func set_icon(i: TextureRect, name: String) -> void:
	i.texture = UiIcons.tex(name, i.get_meta("s"))


## variant: "" normal, "MainButton", "FlatButton", "DangerButton"
static func button(text: String, icon_name := "", variant := "", act := Callable()) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = variant
	b.custom_minimum_size = Vector2(T.BTN, T.u(T.BTN))
	b.focus_mode = Control.FOCUS_NONE # Space is pause, so buttons do not take it
	if icon_name != "":
		b.icon = UiIcons.tex(icon_name, 20 * maxf(1.0, T.k))
	if text != "":
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT if icon_name != "" else HORIZONTAL_ALIGNMENT_CENTER
	else:
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if act.is_valid():
		b.pressed.connect(act)
	return b


static func row(gap := 8.0, kids: Array = []) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", int(gap))
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in kids:
		h.add_child(c)
	return h


static func col(gap := 8.0, kids: Array = []) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(gap))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in kids:
		v.add_child(c)
	return v


static func gap(h := 0.0, w := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func grow(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func line() -> ColorRect:
	var c := ColorRect.new()
	c.color = T.LINE
	c.custom_minimum_size = Vector2(0, 1)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## A panel that stops the mouse, so a click on it never reaches the map.
static func panel(pad := Vector2(16, 14), bg := T.PANEL) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", T.box(bg, Color.TRANSPARENT, 0, pad))
	return p


static func heading(text: String, right: Control = null) -> HBoxContainer:
	var h := row(8, [grow(label(text, 20, T.TEXT, "num"))])
	if right:
		h.add_child(right)
	return h


static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grow(child)
	s.add_child(child)
	return s


## Changes the text only if it is new. Labels lay out their text again on each change.
static func put(l: Control, text: String) -> void:
	if l.text != text:
		l.text = text


static func tint(l: CanvasItem, c: Color) -> void:
	if l is Label:
		if l.get_theme_color("font_color") != c:
			l.add_theme_color_override("font_color", c)
	elif l.modulate != c:
		l.modulate = c


static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


static func num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


static func clock(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


static func hp_color(k: float) -> Color:
	return T.DANGER if k < 0.35 else Color("e8c25a") if k < 0.65 else T.GOOD
