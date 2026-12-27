class_name UiPlacer
extends RefCounted
## The player chooses where a building goes. Click a card, move the pointer over the island, click. Hold and drag to turn it.
## Near a bad place it finds a good one within a few metres, so nobody has to hunt for it. A second click on the card takes the best place.

const TURN := 12.0 ## points that the pointer moves before the building turns

var ui: Ui
var type := "" ## a key of Rules.BUILDINGS, or "" = nothing in hand
var isle := ""
var x := 0.0
var z := 0.0
var a := 0.0
var why := "" ## "" = it can stand here
var on := false ## the pointer is over the island
var held := false
var _press := Vector2.ZERO
var _was := Vector3.INF
var _look := 0.0


func active() -> bool:
	return type != ""


func start(i: Object, t: String) -> void:
	if type == t and isle == i.id: # the second click on the same card
		stop()
		ui.result(ui.sim.build(0, i, t))
		return
	var no: String = ui.sim.why_no_build(0, i, t)
	if no != "":
		stop()
		ui.result(no)
		return
	ui.armed = ""
	type = t
	isle = i.id
	on = false
	held = false
	_was = Vector3.INF
	ui.sound.emit("click")
	if ui.map.ppm < 1.6:
		ui.look_at.emit(i.x, i.z)


func stop() -> void:
	type = ""
	held = false
	on = false


func sync() -> void:
	if type == "":
		return
	var i: Object = ui.sim.island(isle)
	if i.owner != 0 or ui.isle != isle or ui.sel.size() > 0:
		stop()
		return
	var g = ui.ground(ui.map.mouse)
	if held:
		if ui.map.mouse.distance_to(_press) > TURN and g != null and Rules.dist(g.x, g.y, x, z) > 1.0:
			a = atan2(g.y - z, g.x - x)
			why = ui.sim.fit_place(i, type, x, z, a, 0.0)[3]
		return
	on = g != null and ui.map.inside and ui.island_at(g.x, g.y) == i
	if not on:
		return
	var now := Vector3(g.x, g.y, 0.0)
	_look -= 1.0
	if now.distance_squared_to(_was) < 0.04 and _look > 0.0:
		return
	_look = 30.0
	_was = now
	var spot: Array = ui.sim.fit_place(i, type, g.x, g.y, null, 9.0)
	x = spot[0]
	z = spot[1]
	a = spot[2]
	why = spot[3]


func press() -> void:
	ui.map.inside = true
	_was = Vector3.INF
	sync() # a tap on a trackpad can come without a move before it
	if on:
		held = true
		_press = ui.map.mouse


## more: Shift is down, so the player wants one more of the same.
func release(more: bool) -> void:
	if not held:
		return
	sync()
	held = false
	if type == "": # the island is lost
		return
	var i: Object = ui.sim.island(isle)
	if ui.result(ui.sim.build(0, i, type, Vector2(x, z), a)):
		ui.used["place"] = true
		_was = Vector3.INF
		if not more or ui.sim.why_no_build(0, i, type) != "":
			stop()


## For the world: a see-through model of the building.
func ghost() -> Dictionary:
	return {"type": type, "x": x, "z": z, "a": a, "ok": why == ""} if type != "" and on else {}


func words() -> Array:
	var d: Dictionary = Rules.BUILDINGS[type]
	if not on:
		return ["%s: choose a place on %s" % [d.name, ui.sim.island(isle).name], type, UiTheme.MUTED]
	return [why, type, UiTheme.DANGER] if why != "" else ["Put the %s here" % d.name.to_lower(), type, UiTheme.TEAL]


func help() -> String:
	return "Click: build.   Hold and drag: turn.   Shift: build more.   Click the card again: best place.   Esc: cancel"
