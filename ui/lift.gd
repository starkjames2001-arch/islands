class_name UiLift
extends Control
## The buttons of the lift: all stops with the rooms there. A number or a click takes the player there. Rules: ship/lift.gd

const T := preload("res://ui/theme.gd")
const K := preload("res://ui/kit.gd")

signal opened(on: bool) ## Game shows the pointer while the panel is open
signal go(stop: int)

var ui: Ui
var panel: PanelContainer
var bye: Label
var at := -1 ## the panel is open at this stop
var goal := -1 ## the stop near the place of the present goal
var focus := -1
var rows: Array[Button] = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel = K.panel(Vector2(18, 14), T.PANEL_CARD)
	panel.visible = false
	add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
	panel.grow_horizontal = GROW_DIRECTION_BEGIN
	panel.grow_vertical = GROW_DIRECTION_BOTH
	var list := K.col(4)
	for i in ShipLift.STOPS.size():
		if i == 7:
			list.add_child(K.gap(4))
			list.add_child(K.label("Front of the ship", 15, T.FAINT))
		var b := K.button("", "", "", pick.bind(i))
		b.custom_minimum_size.y = T.u(38)
		var line := K.row(12, [K.label(digit(i), 17, T.MUTED, "num"), K.label(ShipLift.STOPS[i][0], 18), K.label(ShipLift.STOPS[i][1], 15, T.MUTED)])
		line.get_child(0).custom_minimum_size.x = T.u(16)
		line.mouse_filter = MOUSE_FILTER_IGNORE
		for c: Control in line.get_children():
			c.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(line)
		line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		line.offset_left = 12
		rows.append(b)
		list.add_child(b)
	bye = K.label("", 16, T.FAINT)
	panel.add_child(K.col(10, [K.heading("Lift"), list, bye]))
	place()


## The key of a stop. The last one has none: there are only ten digits.
static func digit(i: int) -> String:
	return str((i + 1) % 10) if i < 10 else ""


func place() -> void:
	panel.custom_minimum_size.x = 400.0 * maxf(1.0, 1.0 + (T.k - 1.0) * 0.7)
	panel.offset_right = -T.EDGE - 40.0
	panel.offset_left = panel.offset_right


func open(stop: int) -> void:
	at = stop
	focus = -1
	goal = ShipLift.best(ShipPlan.PLACES[RefitRules.SLOTS[ui.goals.slot].place]["in"])[0] if ui.goals.slot != "" else -1
	bye.text = Keys.fill("Esc or {use}: leave")
	_look()
	panel.visible = true
	ui.sound.emit("click")
	opened.emit(true)


func close() -> void:
	if at < 0:
		return
	at = -1
	panel.visible = false
	opened.emit(false)


func pick(i: int) -> void:
	if at < 0 or i == at:
		return
	close()
	go.emit(i)


func _look() -> void:
	for i in rows.size():
		var line: Node = rows[i].get_child(0)
		rows[i].disabled = i == at
		rows[i].theme_type_variation = "MainButton" if i == focus else ""
		(line.get_child(1) as Label).add_theme_color_override("font_color", T.TEXT if i == focus else T.FAINT if i == at else T.ORANGE_HI if i == goal else T.TEXT)
		K.put(line.get_child(2), "You are here" if i == at else ("Your goal. " if i == goal else "") + ShipLift.STOPS[i][1])


## True: the key was for the panel.
func key(k: Key) -> bool:
	if at < 0:
		return false
	var act := Keys.action(k)
	if act == "use":
		close()
	elif k >= KEY_0 and k <= KEY_9:
		pick((k - KEY_1 + 10) % 10)
	elif act in ["forward", "back"]:
		var by := 1 if act == "back" else -1
		focus = posmod(focus + by if focus >= 0 or by > 0 else -1, rows.size())
		if focus == at:
			focus = posmod(focus + by, rows.size())
		_look()
	elif k in [KEY_ENTER, KEY_KP_ENTER]:
		pick(focus if focus >= 0 else goal if goal >= 0 else at)
	elif act in ["pause", "help"]:
		return false
	return true


func refresh() -> void:
	if at >= 0 and ui.mode != "bridge":
		close()
