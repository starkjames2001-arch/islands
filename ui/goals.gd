class_name UiGoals
extends RefCounted
## The one goal line. It leads a new player through the first islands, and then names the next large aim of the war.
## A step is done when the war shows it, so a loaded game finds its place again.

## text: one sentence with the key. isle: an island to point at. slot: a place of the ship, with a mark on the way to it. done: a test on the war
var steps: Array[Dictionary] = []
var now := 0
var text := ""
var isle := ""
var slot := ""
var _done := {}


func _init() -> void:
	steps = [
		{"id": "room", "text": "Your ship is a wreck. Walk to the port room", "slot": "port_room", "done": func(u: Ui) -> bool: return _skip(u) or u.view.get("slot_near", "") == "port_room" or _state(u, "port_room") != "junk" or _job(u, "port_room")},
		{"id": "clear", "text": "Press {use} and clear the scrap", "slot": "port_room", "done": func(u: Ui) -> bool: return _skip(u) or _state(u, "port_room") != "junk" or _job(u, "port_room")},
		{"id": "first", "text": "Press {use} at the port room and build a sick bay", "slot": "port_room", "done": func(u: Ui) -> bool: return _skip(u) or _state(u, "port_room") not in ["junk", "empty"]},
		{"id": "helm", "text": "Go to the helm: press {to_helm}", "done": func(u: Ui) -> bool: return u.used.has("helm") or _own(u, "cinder")},
		{"id": "sail", "text": "Look at Cinder and press {autopilot} to sail there", "isle": "cinder", "done": func(u: Ui) -> bool: return _near(u, "cinder", 230) or _own(u, "cinder")},
		{"id": "map", "text": "Open the map: press {to_map}", "done": func(u: Ui) -> bool: return u.mode == "map" or _own(u, "cinder")},
		{"id": "cinder", "text": "Click Cinder, then click Send tanks", "isle": "cinder", "done": func(u: Ui) -> bool: return _own(u, "cinder")},
		{"id": "pump", "text": "Click Cinder on the map and build a pump", "isle": "cinder", "done": func(u: Ui) -> bool: return _pump(u, "cinder")},
		{"id": "next", "text": "Build the next thing on your ship: press {to_ship}", "done": func(u: Ui) -> bool: return _own(u, "foundry") or u.refit() == null or _built(u) >= 2},
		{"id": "train", "text": "Build 2 more tanks in the hangar: press {to_hangar}", "done": func(u: Ui) -> bool: return u.me().built >= 2 or u.sim.count(0, "tank") >= 5 or _own(u, "foundry")},
		{"id": "scout", "text": "Click Foundry on the map, then click Scout it", "isle": "foundry", "done": func(u: Ui) -> bool: return u.sim.island("foundry").known != null},
		{"id": "foundry", "text": "Take Foundry. It has a gun tower and makes Steel", "isle": "foundry", "done": func(u: Ui) -> bool: return _own(u, "foundry")},
		{"id": "pump2", "text": "Build a pump on Foundry for more Steel", "isle": "foundry", "done": func(u: Ui) -> bool: return _pump(u, "foundry")},
		{"id": "farm", "text": "Take Saltmarsh and build a pump. People join you there: more Manpower", "isle": "saltmarsh", "done": func(u: Ui) -> bool: return _own(u, "saltmarsh") and _pump(u, "saltmarsh")},
		{"id": "six", "text": "", "done": func(u: Ui) -> bool: return _held(u) >= 6 or _own(u, "kettle")},
		{"id": "kettle", "text": "Take Kettle. It powers the shield of the enemy carrier", "isle": "kettle", "done": func(u: Ui) -> bool: return _own(u, "kettle") or not u.sim.shielded(u.sim.sides[1].carrier)},
		{"id": "sink", "text": "Sink the enemy carrier. Its shield is down", "done": func(_u: Ui) -> bool: return false},
	]


func reset() -> void:
	now = 0
	_done.clear()
	text = ""
	isle = ""
	slot = ""


func update(u: Ui) -> void:
	var was := now
	for i in range(now, steps.size()):
		now = i
		if not steps[i].done.call(u):
			break
	var s := steps[now]
	text = Keys.fill(s.text)
	isle = s.get("isle", "")
	slot = s.get("slot", "")
	if s.id == "first" and _state(u, "port_room") == "junk":
		text = "The engineers clear the port room"
		slot = ""
	if s.id == "six":
		text = "Hold 6 islands. You have %d" % _held(u)
	if now != was and text != "" and u.sim.t > 1:
		u.sound.emit("ready")


## No lessons about the ship: a war without shipbuilding, or one that goes on already
func _skip(u: Ui) -> bool:
	return u.refit() == null or _own(u, "cinder")


func _state(u: Ui, id: String) -> String:
	return u.refit().slots[id].state


func _job(u: Ui, id: String) -> bool:
	return not UiPlace.job(u.refit(), id).is_empty()


## What the player built himself, also what is under construction
func _built(u: Ui) -> int:
	var n := 0
	for id: String in u.refit().slots:
		var one: Dictionary = u.refit().slots[id]
		n += int(one.item != "" and one.item != RefitRules.SLOTS[id].start[1])
	return n


func _own(u: Ui, id: String) -> bool:
	return u.sim.island(id).owner == 0


func _near(u: Ui, id: String, d: float) -> bool:
	var i: Object = u.sim.island(id)
	var c := u.carrier()
	return Rules.dist(c.x, c.z, i.x, i.z) < d


func _pump(u: Ui, id: String) -> bool:
	for b: Ent in u.sim.buildings:
		if b.island == id and b.type == "pump" and b.side == 0:
			return true
	return false


func _held(u: Ui) -> int:
	var n := 0
	for i in u.sim.islands:
		if i.owner == 0:
			n += 1
	return n
