class_name UiTalk
extends Control
## Talking to the crew: the name of the person in view, one line of words, and the orders that fit the job. Keys 1 to 3 give an order.

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")
const D := preload("res://ui/draw.gd")
## job -> [question, order, [[value, words, answer about this system]]]
const ASK := {
	"engineer": ["Repair this first", "repair", [["engine", "Engines", "engine"], ["radar", "Radar", "radar"], ["guns", "Weapons", "guns"]]],
	"gunner": ["The guns shoot at", "fire", [["free", "All enemies", ""], ["target", "My target only", ""], ["hold", "Missiles only", ""]]],
	"deck": ["Make this ready first", "ready", [["scout", "Scout planes", ""], ["striker", "Attack planes", ""], ["lifter", "Lifters", ""]]],
}

var ui: Ui
var with: Person ## the panel is open for this person
var near: Person ## the player looks at this person
var panel: PanelContainer
var name_l: Label
var job_l: Label
var words: Label
var ask: Label
var rows: VBoxContainer
var bye: Label
var _cards: Array[UiCard] = []
var _face: UiCrew.Face
var _letters := 0.0
var _people: ShipPeople


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = K.panel(Vector2(18, 14))
	panel.visible = false
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = GROW_DIRECTION_BOTH
	panel.grow_vertical = GROW_DIRECTION_BEGIN
	panel.custom_minimum_size.x = 560
	_face = UiCrew.Face.new()
	_face.custom_minimum_size = Vector2(34, 38)
	_face.size_flags_vertical = SIZE_SHRINK_CENTER
	name_l = K.label("", 21, T.TEXT, "title")
	job_l = K.label("", 16, T.MUTED)
	words = K.wrap("", 20, T.TEXT, "medium")
	words.custom_minimum_size = Vector2(520, T.u(30))
	ask = K.label("", 16, T.MUTED)
	rows = K.col(6)
	bye = K.label("", 16, T.FAINT)
	panel.add_child(K.col(10, [K.row(12, [_face, K.grow(K.col(-2, [name_l, job_l])), bye]), words, ask, rows]))


func place() -> void:
	panel.offset_bottom = -T.EDGE - ui.strip.height() - 14
	panel.offset_top = panel.offset_bottom


func open() -> bool:
	return with != null


## The key E. True: it was for a person.
func use() -> bool:
	if with != null:
		close()
		return true
	if near == null or _people == null:
		return false
	with = near
	_say(_people.talk(with))
	name_l.text = with.name
	bye.text = Keys.fill("{use}  leave")
	_face.put(with, false)
	_list()
	panel.visible = true
	ui.sound.emit("click")
	return true


func close() -> void:
	if with == null:
		return
	with = null
	panel.visible = false
	if _people != null and is_instance_valid(_people):
		_people.leave()


## A key while the panel is open. True: it was an order.
func key(k: Key) -> bool:
	if with == null or not ASK.has(with.job):
		return false
	var i := k - KEY_1
	if i < 0 or i >= ASK[with.job][2].size():
		return false
	_order(i)
	return true


func _order(i: int) -> void:
	var a: Array = ASK[with.job]
	var o: Array = a[2][i]
	var value: String = o[0]
	if value == _now(a[1]) and a[1] != "fire": # the same order again takes it back
		value = ""
	if ui.result(ui.sim.crew_order(a[1], value), "order"):
		_say(ShipLines.agree(with, o[2] if value != "" else "", _people._rng))
		_people._held = 0.75 # the person talks again


func _now(order: String) -> String:
	var crew: ShipCrew = ui.me().crew
	return {"repair": crew.fix_first, "fire": crew.fire_rule, "ready": crew.ready_first}[order]


func _say(line: String) -> void:
	words.text = line
	_letters = 0.0


func _list() -> void:
	K.clear(rows)
	_cards.clear()
	var has := ASK.has(with.job)
	ask.visible = has
	rows.visible = has
	if not has:
		return
	ask.text = ASK[with.job][0]
	var list: Array = ASK[with.job][2]
	var line := K.row(8)
	for i in list.size():
		var key_l := K.label(str(i + 1), 16, T.BG, "num")
		key_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_l.custom_minimum_size.x = T.u(12)
		var cap := PanelContainer.new()
		cap.add_theme_stylebox_override("panel", T.box(T.TEXT, Color.TRANSPARENT, 0, Vector2(7, 1)))
		cap.mouse_filter = MOUSE_FILTER_IGNORE
		cap.size_flags_vertical = SIZE_SHRINK_CENTER
		cap.add_child(key_l)
		var c: UiCard = K.grow(UiCard.make(K.row(9, [cap, K.label(list[i][1], 17, T.TEXT, "medium")]), _order.bind(i), Vector2(10, 7)))
		line.add_child(c)
		_cards.append(c)
	rows.add_child(line)


func sync(dt: float) -> void:
	var v = ui.view.get("people")
	_people = v if is_instance_valid(v) else null
	var cam = ui.view.get("camera")
	near = null
	if _people == null or cam == null or ui.mode != "bridge":
		close()
		queue_redraw()
		return
	if with != null:
		if _people.partner != with: # too far away, or there is work
			close()
		else:
			K.put(job_l, "%s.  %s" % [CrewRules.JOBS[with.job].name, UiCrew.does(with)])
			_letters += dt * 55.0
			words.visible_characters = mini(int(_letters), words.text.length())
			for i in _cards.size():
				_cards[i].selected = ASK[with.job][2][i][0] == _now(ASK[with.job][1])
	else:
		near = _people.facing(_people.global_transform.affine_inverse() * (cam as Camera3D).global_transform)
	queue_redraw()


## The name plate over the head
func _draw() -> void:
	if near == null or _people == null:
		return
	var at := _people.global_transform * _people.head_of(near)
	var p = ui.project(at.x, at.y, at.z)
	if p == null:
		return
	var work := UiCrew.does(near)
	var job := "%s.  %s" % [CrewRules.JOBS[near.job].name, work]
	var hint := Keys.label("use")
	var w := maxf(D.width(near.name, 20, "title"), D.width(job, 16)) + 26
	var h := 50.0 * T.k
	var key_w := maxf(D.width(hint, 16, "num") + 14, 26 * T.k)
	var all := w + key_w + 14
	var r := Rect2(roundf(clampf(p.x - all / 2, T.EDGE, size.x - all - T.EDGE)), roundf(clampf(p.y - h - 6, T.TOP + 60, size.y * 0.72)), roundf(all), roundf(h))
	draw_rect(r, T.PANEL)
	draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color(UiCrew.Face.HAT[near.job]))
	D.text(self, Vector2(r.position.x + 14, r.position.y + 16 * T.k), near.name, 20, T.TEXT, "title")
	D.text(self, Vector2(r.position.x + 14, r.position.y + 36 * T.k), job, 16, T.DANGER if near.hp < CrewRules.LIMIT else T.MUTED)
	var kr := Rect2(roundf(r.end.x - key_w - 10), roundf(r.get_center().y - 13 * T.k), roundf(key_w), roundf(26 * T.k))
	draw_rect(kr, T.TEXT)
	D.text(self, kr.get_center(), hint, 16, T.BG, "num", 0.5)
