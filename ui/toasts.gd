class_name UiToasts
extends Control
## Short messages at the bottom left. At most three. The same words do not come again within ten seconds.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const COLOR := {"info": T.TEAL, "good": T.GOOD, "warn": Color("e8c25a"), "danger": T.DANGER}
const ICON := {"info": "look", "good": "check", "warn": "warning", "danger": "warning"}

var ui: Ui
var box: VBoxContainer
var list: Array[Dictionary] = []
var said := {}


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box = K.col(6)
	add_child(box)
	box.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	box.grow_vertical = GROW_DIRECTION_BEGIN


var _up := 0.0
func place() -> void:
	var up := T.EDGE
	var left := T.EDGE
	if ui.mode == "map":
		up += ui.tray.height() + 10
	elif ui.mode == "hangar":
		left += ui.hangar.left_width() + 12
	elif ui.mode == "ship": # under the top line, so that the ship and the queue stay free
		up = ui.root.size.y - T.u(T.TOP) - T.u(T.BTN) - 3.0
	_up = up
	box.offset_left = left
	box.offset_right = left
	box.offset_top = -up
	box.offset_bottom = -up


## Width of the messages now
func wide() -> float:
	return list.reduce(func(most: float, q: Dictionary) -> float: return maxf(most, q.p.get_combined_minimum_size().x), 0.0)


func reset() -> void:
	list.clear()
	said.clear()
	K.clear(box)


func add(text: String, kind := "info", at: Variant = null) -> void:
	if said.has(text) and ui.time - said[text] < Ui.SAME:
		return
	said[text] = ui.time
	if said.size() > 40:
		said = {text: ui.time}
	if kind not in COLOR:
		kind = "info"
	var bg := Color(T.DANGER_BG, 0.95) if kind == "danger" else T.PANEL
	var p := PanelContainer.new()
	var low: bool = ui.mode in ["crew", "ship"] # little room: beside the strip under the orders, or between the top line and the panels
	var st := T.box(bg, COLOR[kind], 0, Vector2(14, 8 if not low else 4))
	st.border_width_left = 4
	p.add_theme_stylebox_override("panel", st)
	p.size_flags_horizontal = SIZE_SHRINK_BEGIN
	p.custom_minimum_size.y = T.u(T.BTN)
	var l := K.label(text, 17 if not low else 16, Color("ffe3de") if kind == "danger" else T.TEXT, "medium")
	var most := 380.0 * maxf(1, T.k)
	if ui.mode == "ship": # it stands left of the goal, when that is not in the top line. The reason of the goal makes room, see UiTop
		most = size.x - 2.0 * T.EDGE - 60.0 - (0.0 if ui.top.goal.visible else UiDraw.width(ui.goals.text, 17, "medium") + 80.0)
	elif low:
		most = size.x - ui.strip.width() - 3.0 * T.EDGE - 60.0
	if UiDraw.width(text, 17, "medium") > most:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = most
	var icon := K.icon("arrow" if at != null and not ui.pointer_free() else ICON[kind], 18, COLOR[kind])
	icon.pivot_offset = Vector2(9, 9)
	var h := K.row(10, [icon, l])
	p.add_child(h)
	var b: Button = null
	if at != null:
		b = K.button("Show", "", "FlatButton", func(): ui.look_at.emit(at.x, at.y))
		b.tooltip_text = "Show the place on the map"
		b.add_theme_color_override("font_color", T.TEAL)
		b.custom_minimum_size.y = T.u(38)
		h.add_child(b)
	box.add_child(p)
	list.append({"p": p, "t": 9.0 if kind == "danger" else 6.0, "at": at, "icon": icon, "b": b, "kind": kind})
	var most_rows := 1 if ui.mode in ["crew", "ship"] else 2 if ui.mode == "engine" else 3
	while list.size() > most_rows:
		list.pop_front().p.queue_free()
	if ui.mode == "ship":
		ui.top.refresh()
	if kind == "danger":
		ui.sound.emit("alarm")


func sync(dt: float) -> void:
	if ui.mode == "map" and _up != T.EDGE + ui.tray.height() + 10: # the row of units grew
		place()
	for i in range(list.size() - 1, -1, -1):
		var q := list[i]
		q.t -= dt
		if q.t <= 0:
			q.p.queue_free()
			list.remove_at(i)
			continue
		if q.t < 0.6:
			q.p.modulate.a = q.t / 0.6
		if q.at == null:
			continue
		var free := ui.pointer_free()
		q.b.visible = free
		var cam = ui.view.get("camera")
		var name: String = ICON[q.kind] if free or cam == null else "arrow"
		var tex := UiIcons.tex(name, 18)
		if q.icon.texture != tex:
			q.icon.texture = tex
			q.icon.rotation = 0
		if name == "arrow":
			# an arrow that points to the place, as seen from the camera
			var g: Vector3 = cam.global_position
			var f: Vector3 = -cam.global_basis.z
			q.icon.pivot_offset = q.icon.size / 2
			q.icon.rotation = Rules.turn_diff(atan2(f.z, f.x), atan2(q.at.y - g.z, q.at.x - g.x))
