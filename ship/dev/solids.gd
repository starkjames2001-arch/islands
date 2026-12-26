extends SceneTree
## Writes ship/solid.gd from the models of the rooms: godot --headless --path . --script ship/dev/solids.gd
## Without a word: it only says if the file is old.

const TEXT := """class_name ShipSolid
extends RefCounted
## The things in the rooms that nobody can walk through: room -> rects (x, z) on the floor of the room.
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
		var o := ShipRoom.new().start(id)
		ShipInside.MAKERS[id].build(o)
		list[id] = o.solids
	var rows := ""
	for id: String in list:
		if list[id].size(): rows += "\t\"%s\": [%s],\n" % [id, ", ".join(list[id].map(func(r: Rect2) -> String: return "Rect2(%s, %s, %s, %s)" % [n(r.position.x), n(r.position.y), n(r.size.x), n(r.size.y)]))]
	var f := FileAccess.open("res://ship/solid.gd", FileAccess.WRITE)
	f.store_string(TEXT % rows)
	f.close()
	print("wrote ", rows.count("Rect2("), " things")
	quit()


static func n(v: float) -> String: return String.num(snappedf(v, 0.01), 2)
