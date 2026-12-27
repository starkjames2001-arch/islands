extends SceneTree
## Writes ship/solid.gd from the models of the rooms: godot --headless --path . --script ship/dev/solids.gd
## Without a word: it only says if the file is old.

const TEXT := """class_name ShipSolid
extends RefCounted
## The things in the rooms that nobody can walk through: room -> rects (x, z) on the floor of the room.
## A room for shipbuilding has one row for each look, see ShipFit.solid().
## Made by ship/dev/solids.gd from the models of the rooms. Do not write in it by hand: change the model and run that script again.

const LIST := {
%s}
"""


func _init() -> void:
	var list := {}
	var at := Bridge.FLOOR
	list["bridge"] = []
	for r: Rect2 in Bridge.SOLID + Bridge.STATIONS.map(func(s: Dictionary) -> Rect2: return s.block):
		list["bridge"].append(Rect2(r.position + Vector2(at.x, at.z), r.size))
	for id: String in ShipInside.MAKERS:
		for l in looks(id):
			var o := ShipRoom.new().start(id, l + ", 1" if id == "engine_room" else l)
			ShipInside.make(o, false)
			list[id + (":" + l if l != "" else "")] = o.solids
	var rows := ""
	for id: String in list:
		if list[id].size(): rows += "\t\"%s\": [%s],\n" % [id, ", ".join(list[id].map(func(r: Rect2) -> String: return "Rect2(%s, %s, %s, %s)" % [n(r.position.x), n(r.position.y), n(r.size.x), n(r.size.y)]))]
	var f := FileAccess.open("res://ship/solid.gd", FileAccess.WRITE)
	f.store_string(TEXT % rows)
	f.close()
	print("wrote ", rows.count("Rect2("), " things")
	quit()


## All looks of a room that stand differently on the floor. "" = only one
static func looks(id: String) -> Array:
	if not ShipFit.ROOMS.has(id): return [""]
	var out := ["empty", "junk 0", "junk 1"]
	for item: String in RefitRules.ITEMS:
		if RefitRules.SLOTS[ShipFit.ROOMS[id]].kind in RefitRules.ITEMS[item].fits:
			for i in ShipFit.STEPS: out.append("build %s %d" % [item, i])
			out.append_array(["ok " + item, "wreck " + item])
	return out


static func n(v: float) -> String: return String.num(snappedf(v, 0.01), 2)
