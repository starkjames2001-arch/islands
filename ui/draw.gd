class_name UiDraw
extends RefCounted
## Drawing helpers for the layers that paint by hand (map and HUD).

const T := preload("res://ui/theme.gd")


## Text around a point. ax, ay: 0 = the point is left / top, 0.5 = middle, 1 = right / bottom. Returns the width.
static func text(c: CanvasItem, p: Vector2, s: String, size: float, color := T.TEXT, font := "text", ax := 0.0, ay := 0.5, shadow := false) -> float:
	var f := T.font(font)
	var n := T.fs(size)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	var asc := f.get_ascent(n)
	var h := asc + f.get_descent(n)
	var q := Vector2(roundf(p.x - w * ax), roundf(p.y - h * ay + asc))
	if shadow:
		c.draw_string_outline(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, n, 5, Color(0.03, 0.06, 0.08, 0.75 * color.a))
	c.draw_string(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, n, color)
	return w


static func width(s: String, size: float, font := "text") -> float:
	return T.font(font).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, T.fs(size)).x


## Breaks a text into lines of this width. The last line that is allowed ends with "…" when there is more.
static func lines(s: String, wide: float, size: float, font := "text", most := 99) -> PackedStringArray:
	var out: PackedStringArray = []
	var now := ""
	for word in s.split(" ", false):
		var next := word if now == "" else now + " " + word
		if now == "" or width(next, size, font) <= wide:
			now = next
			continue
		if out.size() == most - 1:
			while now.contains(" ") and width(now + "…", size, font) > wide:
				now = now.left(now.rfind(" "))
			out.append(now + "…")
			return out
		out.append(now)
		now = word
	out.append(now)
	return out


static func icon(c: CanvasItem, p: Vector2, name: String, size: float, color := T.TEXT) -> void:
	c.draw_texture_rect(UiIcons.tex(name, size), Rect2((p - Vector2(size, size) / 2).round(), Vector2(size, size)), false, color)


static func bar(c: CanvasItem, r: Rect2, k: float, color: Color) -> void:
	c.draw_rect(r.grow(1), Color(0.03, 0.05, 0.06, 0.8 * color.a))
	c.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(k, 0, 1), r.size.y)), color)


## A small dark plate with an icon and text, centred on p. Returns its rect.
static func chip(c: CanvasItem, p: Vector2, s: String, ic := "", color := T.TEXT, size := 16.0, bg := T.PANEL, ax := 0.5) -> Rect2:
	var w := width(s, size, "bold")
	var i := roundf(size * 1.15 * T.k) if ic != "" else 0.0
	var h := roundf(size * 1.75 * T.k)
	var full := w + 20 + (i + 7 if ic != "" else 0.0)
	var r := Rect2((p - Vector2(full * ax, h / 2)).round(), Vector2(full, h))
	c.draw_rect(r, bg)
	var x := r.position.x + 10
	if ic != "":
		icon(c, Vector2(x + i / 2, r.position.y + h / 2), ic, i, color)
		x += i + 7
	text(c, Vector2(x, r.position.y + h / 2), s, size, color, "bold")
	return r


## Four corners of a box around a target.
static func corners(c: CanvasItem, p: Vector2, h: Vector2, color: Color, w := 2.0) -> void:
	var l := minf(h.x, h.y) * 0.5
	for s in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		var q: Vector2 = p + h * s
		c.draw_line(q, q - Vector2(l * s.x, 0), color, w)
		c.draw_line(q, q - Vector2(0, l * s.y), color, w)
