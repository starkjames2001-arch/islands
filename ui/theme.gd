class_name UiTheme
extends RefCounted
## Colours, fonts and the one Theme of all 2D screens. Sizes are for a screen of 1440x810; Godot scales the canvas to the window.

const BG := Color("10171b")
const PANEL := Color(0.0627, 0.0902, 0.1059, 0.9)
const PANEL_CARD := Color(0.0627, 0.0902, 0.1059, 0.95) ## over the map, where names would shine through
const PANEL_SOFT := Color(0.0627, 0.0902, 0.1059, 0.82)
const RAISED := Color("1c272d")
const RAISED_HI := Color("26353c")
const RAISED_LO := Color("0c1215")
const LINE := Color("2f4148")
const TEXT := Color("e6f2ef")
const MUTED := Color("b3d1cc")
const FAINT := Color("7f9c99")
const TEAL := Color("5cc9c0")
const ORANGE := Color("e07b2a")
const ORANGE_HI := Color("f19244")
const ORANGE_LO := Color("b85f1b")
const ON_ORANGE := Color("120b05")
const DANGER := Color("ff7a66")
const DANGER_BG := Color("4a1f1b")
const ENEMY_BG := Color("8f2a22") ## behind the largest red news
const COVER := 0.97 ## how much of the console behind a station with panels is hidden
const GOOD := Color("7ccf5e")
const ENEMY := Color("d8483c")
const COUNT := Color("c93a2e") ## the red number: white text on it has a contrast of 5.1
const NOBODY := Color("c9c2a4")

const BTN := 44.0 ## height of all things to click. 39 real pixels at 1280x720
const GAP := 8.0
const EDGE := 16.0 ## distance of the panels to the edge of the screen
const TOP := 44.0 ## height of the top line

static var k := 1.0 ## the text size setting, 0.9 to 1.4
static var _fonts := {}


## Font size after the text size setting. Nothing is smaller than 16.
static func fs(n: float) -> int:
	return maxi(16, roundi(n * k))


## A length that has to grow together with the text, for example the height of a row.
static func u(n: float) -> float:
	return roundf(n * maxf(1.0, k))


static func font(name: String) -> Font:
	if not _fonts.has(name):
		var file: String = {
			"text": "barlow-latin-400-normal",
			"medium": "barlow-latin-500-normal",
			"bold": "barlow-latin-600-normal",
			"num": "barlow-condensed-latin-600-normal",
			"title": "barlow-condensed-latin-700-normal",
			"cond": "barlow-condensed-latin-500-normal",
		}[name]
		_fonts[name] = load("res://assets/fonts/%s.woff2" % file)
	return _fonts[name]


static func box(bg: Color, border := Color.TRANSPARENT, w := 0, pad := Vector2(12, 8), radius := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.set_corner_radius_all(radius)
	s.corner_detail = 3
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	return s


static func focus_box() -> StyleBoxFlat:
	var s := box(Color.TRANSPARENT, TEAL, 2)
	s.draw_center = false
	return s


static func make() -> Theme:
	var t := Theme.new()
	t.default_font = font("text")
	t.default_font_size = fs(16)
	t.set_color("font_color", "Label", TEXT)
	t.set_constant("line_spacing", "Label", 0)
	_button(t, "Button", RAISED, RAISED_HI, RAISED_LO, TEXT, LINE)
	_button(t, "MainButton", ORANGE, ORANGE_HI, ORANGE_LO, ON_ORANGE, Color.TRANSPARENT)
	_button(t, "BuildButton", Color("2f434c"), Color("3b545f"), RAISED_LO, TEXT, FAINT) # it stands out from the choices next to it
	_button(t, "FlatButton", Color.TRANSPARENT, RAISED_HI, RAISED_LO, TEXT, Color.TRANSPARENT)
	_button(t, "DangerButton", DANGER_BG, Color("65291f"), Color("351512"), Color("ffd9d2"), Color("7c382f"))
	_button(t, "MenuButton2", Color.TRANSPARENT, RAISED_HI, RAISED_LO, TEXT, Color.TRANSPARENT)
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		var b := t.get_stylebox(state, "MenuButton2")
		b.content_margin_left = 16
	t.set_font_size("font_size", "MenuButton2", fs(22))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, Color.TRANSPARENT, 0, Vector2(16, 14)))
	t.set_stylebox("scroll", "VScrollBar", box(Color.TRANSPARENT, Color.TRANSPARENT, 0, Vector2(3, 0)))
	t.set_stylebox("grabber", "VScrollBar", box(LINE, Color.TRANSPARENT, 0, Vector2(3, 3)))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(FAINT, Color.TRANSPARENT, 0, Vector2(3, 3)))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(TEAL, Color.TRANSPARENT, 0, Vector2(3, 3)))
	t.set_stylebox("panel", "TooltipPanel", box(BG, LINE, 1, Vector2(10, 6)))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", fs(16))
	return t


static func _button(t: Theme, type: String, bg: Color, hi: Color, lo: Color, fg: Color, border: Color) -> void:
	if type != "Button":
		t.set_type_variation(type, "Button")
	var w := 1 if border.a > 0 else 0
	var pad := Vector2(14, 6)
	t.set_stylebox("normal", type, box(bg, border, w, pad))
	t.set_stylebox("hover", type, box(hi, FAINT if w else Color.TRANSPARENT, w, pad))
	t.set_stylebox("pressed", type, box(lo, TEAL if w else Color.TRANSPARENT, w, pad))
	t.set_stylebox("hover_pressed", type, box(lo, TEAL if w else Color.TRANSPARENT, w, pad))
	t.set_stylebox("disabled", type, box(Color(RAISED_LO, 0.6), Color(LINE, 0.5), 1, pad))
	t.set_stylebox("focus", type, focus_box())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		t.set_color(c, type, fg)
	t.set_color("font_disabled_color", type, FAINT)
	t.set_color("icon_disabled_color", type, FAINT)
	t.set_font("font", type, font("bold"))
	t.set_font_size("font_size", type, fs(17))
	t.set_constant("h_separation", type, 10)


static func side_color(side: Variant) -> Color:
	if side == null or side is not int and side is not float:
		return FAINT
	return ORANGE if side == 0 else ENEMY if side == 1 else NOBODY
