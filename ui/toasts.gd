class_name UiToasts
extends Control
## Short messages at the bottom left. At most three, and only in the free part of the screen: never on a panel, a button or the station strip.
## A click goes through them, only "Show" takes it. A green or blue message never takes the place of a red one: a red one without a place waits, and so does the enemy commander (`Rival`), who has her own colour.
## The same words do not come again within ten seconds, and equal news joins: "3 tanks lost". All go to the page Last messages (`UiMessages`).

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const VOICE := Color("c9adff") ## the enemy commander: no other thing in the game has this colour
const COLOR := {"info": T.TEAL, "good": T.GOOD, "warn": Color("e8c25a"), "danger": T.DANGER, Rival.RADIO: VOICE, Rival.SPEAKS: VOICE}
const ICON := {"info": "look", "good": "check", "warn": "warning", "danger": "warning", Rival.RADIO: "radio", Rival.SPEAKS: "radio"}
const NAME := {Rival.RADIO: "Enemy radio", Rival.SPEAKS: Rival.TITLE} ## these messages have a line with a name over the words
const SHORT := {Rival.RADIO: "Enemy radio", Rival.SPEAKS: Rival.NAME} ## the same before the words, where there is only one line
const KEEP := 20 ## messages on the page Last messages
const FRESH := 4.0 ## seconds in which a new yellow message (often the answer to a click) stands before all others
const WAIT := 20.0 ## a red message without a place waits at most so long
const WIDE := 380.0

var ui: Ui
var box: VBoxContainer
var list: Array[Dictionary] = []
var said := {}
var log: Array[Dictionary] = [] ## the last messages, the newest at the end: text, kind, at, t (time of the war)
var page: UiMessages
var _area := Rect2()
var _free := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box = K.col(6)
	add_child(box)
	box.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	box.grow_vertical = GROW_DIRECTION_BEGIN
	page = UiMessages.new()
	page.ui = ui
	add_child(page)


func place() -> void:
	page.place()
	_fit()


func reset() -> void:
	list.clear()
	said.clear()
	log.clear()
	page.close()
	K.clear(box)


## The part of the screen that is free for messages in this station. They stand at its lower left corner.
func area() -> Rect2:
	var full := ui.root.size
	var left := T.EDGE
	var right := full.x - T.EDGE
	var top := T.u(T.TOP) + 60.0
	var low := full.y - T.EDGE
	var strip := full.x - T.EDGE - ui.strip.width() - 12.0
	for p: Control in [ui.supplies.panel, page.panel]:
		if p.visible:
			left = maxf(left, p.position.x + p.size.x + 8.0)
	match ui.mode:
		"map":
			low -= maxf(ui.strip.height(), ui.tray.height()) + 10.0
			if ui.side.panel.visible:
				right = ui.side.panel.get_global_rect().position.x - 10.0
		"hangar":
			left = maxf(left, T.EDGE + ui.hangar.left_width() + 12.0)
			if strip - left >= 330.0 * maxf(1.0, T.k):
				right = strip
			else: # with large text there is no room next to the strip: over it
				right = full.x + ui.hangar.right.offset_left - 12.0
				low -= ui.strip.height() + 10.0
		"engine", "crew", "ship":
			right = strip
			top = low
			if ui.mode != "ship":
				top = (ui.engine.panel if ui.mode == "engine" else ui.crew.panel).get_global_rect().end.y + 6.0
			if low - top < T.u(T.BTN): # no room at the bottom: one line under the top line
				top = T.u(T.TOP) + 2.0
				low = T.u(T.TOP) + 48.0
				right = full.x - T.EDGE
				for p: Control in [ui.top.under, ui.top.paused, ui.top.danger]:
					if p.is_visible_in_tree():
						right = minf(right, p.get_global_rect().position.x - 10.0)
		_:
			right = strip
			var plate := ui.hud.plate
			if ui.mode != "bridge" and plate.has_area() and plate.position.x < right:
				if plate.position.x - left >= 330.0 * maxf(1.0, T.k):
					right = plate.position.x - 12.0
				else:
					low = minf(low, plate.position.y - 10.0)
			if ui.talk.panel.visible:
				right = minf(right, ui.talk.panel.get_global_rect().position.x - 10.0)
	if ui.keycard.visible:
		right = minf(right, ui.keycard.panel.get_global_rect().position.x - 10.0)
	return Rect2(left, top, maxf(120.0, right - left), maxf(T.u(24.0) + 4.0, low - top))


## How many messages have a place in this station
func rows() -> int:
	return 1 if ui.mode in ["crew", "ship"] else 2 if ui.mode == "engine" else 3


## at: a place of the war, for the button Show. big: news that stands out from the others.
func add(text: String, kind := "info", at: Variant = null, big := false) -> void:
	if said.has(text) and ui.time - said[text] < Ui.SAME:
		return
	_add(text, kind, at, big)


## News about one thing, for example several("Tank", "lost.", "danger"). The next one within ten seconds joins it: "2 tanks lost."
func several(name: String, what: String, kind: String, at: Variant = null) -> void:
	var key := name + " " + what
	for q in log:
		if q.key == key and ui.time - q.born < Ui.SAME:
			q.n += 1
			q.text = "%d %s %s" % [q.n, plural(name), what]
			q.at = at
			q.t = ui.sim.t
			log.erase(q)
			log.append(q)
			var i := list.find_custom(func(m: Dictionary) -> bool: return m.note == q)
			if i < 0:
				_show(q)
			else:
				list[i].left = _life(q)
				_fit()
			page.refresh()
			return
	_add(key, kind, at, false, key)


static func plural(name: String) -> String:
	var w := name.to_lower()
	if w == "soldiers":
		return "teams of soldiers"
	if w.ends_with("y") and w[-2] not in "aeiou":
		return w.left(-1) + "ies"
	return w + ("es" if w.ends_with("ch") or w.ends_with("s") else "s")


func _add(text: String, kind: String, at: Variant, big: bool, key := "") -> void:
	said[text] = ui.time
	if said.size() > 40:
		said = {text: ui.time}
	var q := {"text": text, "kind": kind if kind in COLOR else "info", "at": at, "big": big, "key": key, "n": 1, "born": ui.time, "t": ui.sim.t if ui.sim else 0.0}
	log.append(q)
	if log.size() > KEEP:
		log.pop_front()
	_show(q)
	page.refresh()
	if kind == "danger":
		ui.sound.emit("alarm")


static func _life(note: Dictionary) -> float:
	return 14.0 if note.big else 9.0 if note.kind == "danger" or note.kind in NAME else 6.0


## The words with the name of who speaks, for one line
static func words(note: Dictionary) -> String:
	return "%s: %s" % [SHORT[note.kind], note.text] if note.kind in NAME else note.text


func _show(note: Dictionary) -> void:
	var kind: String = note.kind
	var p := PanelContainer.new()
	var st := T.box(T.ENEMY_BG if note.big and kind == "danger" else Color(T.DANGER_BG, 0.95) if kind == "danger" else T.PANEL, COLOR[kind], 2 if note.big else 0, Vector2(14, 8))
	st.border_width_left = 8 if note.big else 4
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = SIZE_SHRINK_BEGIN
	var l := K.label("", 23 if note.big else 17, Color.WHITE if note.big else Color("ffe3de") if kind == "danger" else T.TEXT, "title" if note.big else "medium")
	var icon := K.icon(ICON[kind], 24 if note.big else 18, Color.WHITE if note.big else COLOR[kind])
	var name := K.label(NAME.get(kind, ""), 16, COLOR[kind], "title")
	var both := K.col(0, [name, l])
	both.alignment = BoxContainer.ALIGNMENT_CENTER
	var h := K.row(10, [icon, both])
	p.add_child(h)
	var b := K.button("Show", "", "FlatButton", func() -> void: ui.look_at.emit(note.at.x, note.at.y))
	b.tooltip_text = "Show the place on the map"
	b.add_theme_color_override("font_color", Color.WHITE if note.big else T.TEAL)
	b.hide()
	h.add_child(b)
	box.add_child(p)
	list.append({"note": note, "p": p, "st": st, "l": l, "name": name, "icon": icon, "b": b, "left": _life(note), "age": 0.0, "wait": 0.0})
	_fit()


## Which message has a place before the others
static func _rank(q: Dictionary) -> int:
	if q.note.kind == "warn" and q.age < FRESH:
		return 5
	return 4 if q.note.big else 2 if q.note.kind == "danger" else 1 if q.note.kind == "warn" else 0


## Gives the free part of the screen to the most important messages, the newest first. A red one that has no place waits, all others go.
func _fit() -> void:
	if ui.root == null or ui.strip.panel == null:
		return
	_area = area()
	_free = ui.pointer_free()
	box.offset_left = _area.position.x
	box.offset_right = _area.position.x
	box.offset_bottom = _area.end.y - size.y
	box.offset_top = box.offset_bottom
	var order := range(list.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var x := _rank(list[a])
		var y := _rank(list[b])
		return x > y or x == y and a > b)
	var room := _area.size.y
	var free := rows()
	var gone: Array[Dictionary] = []
	for i: int in order:
		var q := list[i]
		var high := _words(q)
		var on := free > 0 and (high <= room or free == rows())
		q.p.visible = on
		if on:
			free -= 1
			room -= high + 6.0
		elif q.note.kind != "danger" and q.note.kind not in NAME:
			gone.append(q)
	for q in gone:
		_drop(q)


func _drop(q: Dictionary) -> void:
	list.erase(q)
	box.remove_child(q.p)
	q.p.queue_free()


## Puts the words in lines that fit into the area. Returns the height of the message.
func _words(q: Dictionary) -> float:
	var note: Dictionary = q.note
	var slim := _area.size.y < T.u(T.BTN) + 12.0
	var pad := 2.0 if slim else 8.0
	var b: Button = q.b
	b.visible = note.at != null and _free
	b.custom_minimum_size.y = minf(T.u(41.0), _area.size.y - 4.0)
	q.st.content_margin_top = pad
	q.st.content_margin_bottom = pad
	var font := "title" if note.big else "medium"
	var fs := 23.0 if note.big else 17.0
	var wide: float = _area.size.x - 28.0 - q.icon.get_combined_minimum_size().x - 10.0 - (b.get_combined_minimum_size().x + 10.0 if b.visible else 0.0)
	if _area.position.y > T.u(T.TOP) + 10.0:
		wide = minf(wide, WIDE * maxf(1.0, T.k))
	var line := T.font(font).get_height(T.fs(fs))
	var named: bool = note.kind in NAME
	q.name.visible = named and _area.size.y > line * 3.0 + pad * 2.0 # else the name stands before the words
	var top: float = q.name.get_combined_minimum_size().y if q.name.visible else 0.0
	var most := maxi(1, int((_area.size.y - pad * 2.0 - top) / line))
	var lines := UiDraw.lines(words(note) if named and not q.name.visible else note.text, wide, fs, font, most)
	K.put(q.l, "\n".join(lines))
	q.p.custom_minimum_size.y = minf(T.u(T.BTN), _area.size.y)
	q.p.reset_size()
	return maxf(q.p.get_combined_minimum_size().y, line * lines.size() + top + pad * 2.0)


func sync(dt: float) -> void:
	page.sync()
	if ui.mode in Ui.SHELL:
		return
	var again := false
	for q: Dictionary in list.duplicate():
		q.age += dt
		if q.p.visible:
			q.left -= dt
		else:
			q.wait += dt
			again = true
		if q.left <= 0.0 or q.wait > WAIT:
			_drop(q)
	if not list.is_empty() and (again or area() != _area or _free != ui.pointer_free()):
		_fit()
	for q in list:
		q.p.modulate.a = minf(1.0, q.left / 0.6)
		var at: Variant = q.note.at
		if at == null:
			continue
		var cam = ui.view.get("camera")
		var name: String = ICON[q.note.kind] if _free or cam == null else "arrow"
		var tex := UiIcons.tex(name, q.icon.get_meta("s"))
		if q.icon.texture != tex:
			q.icon.texture = tex
			q.icon.rotation = 0
		if name == "arrow":
			# an arrow that points to the place, as seen from the camera
			var g: Vector3 = cam.global_position
			var f: Vector3 = -cam.global_basis.z
			q.icon.pivot_offset = q.icon.size / 2
			q.icon.rotation = Rules.turn_diff(atan2(f.z, f.x), atan2(at.y - g.z, at.x - g.x))
