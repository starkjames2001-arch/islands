extends RefCounted
## A small war that does not move, with the fields of docs/ARCHITECTURE.md. Only for pictures and tests of the bridge.

class Side:
	var parts := 42.0
	var fuel := 27.0
	var carrier: Ent
class Island:
	var id := ""
	var name := ""
	var x := 0.0
	var z := 0.0
	var r := 0.0
	var res := ""
	var owner := -1
	var known = null
	var cap := 0.0
	var cap_side := 0

var t := 734.0
var over = null
var sides: Array = [Side.new(), Side.new()]
var units: Array[Ent] = []
var buildings: Array[Ent] = []
var missiles: Array[Ent] = []
var islands: Array = []
var by_id := {}
var events: Array[Dictionary] = []
var torps: Array = []
var noise: Array = []
var sky := "cloud"
var next_id := 1


func _init() -> void:
	for q in Rules.ISLANDS:
		var i := Island.new()
		for k in ["id", "name", "x", "z", "r", "res"]: i.set(k, q[k])
		islands.append(i)
	for q in [[0, 0], [1, 0], [2, 0], [3, 1], [4, -1], [6, -1], [5, 1]]:
		islands[q[0]].owner = q[1]
		islands[q[0]].known = q[1]
	islands[6].cap = 0.6
	var c := make("carrier", 0, 980, 900, -0.55)
	c.hp = 2350
	c.sp = 12.0
	c.v = 12.0
	c.missiles = 2
	c.flares = 3
	c.sys = {"engine": {"hp": 100.0, "power": 3, "out": false}, "radar": {"hp": 74.0, "power": 1, "out": false}, "guns": {"hp": 0.0, "power": 2, "out": true}, "repair": {"hp": 100.0, "power": 2, "out": false}}
	for q in ["tank", "tank", "tank", "gunboat", "striker"]: c.bay.append(make(q, 0, 0, 0, 0, false))
	c.queue = [{"type": "striker", "left": 4.0, "kit": "rocket"}, {"type": "tank", "left": 9.0, "kit": "cannon"}]
	sides[0].carrier = c
	sides[1].carrier = make("carrier", 1, 1500, 620, 2.6)
	make("tank", 0, 1180, 1000, 0.2).hp = 40
	make("tank", 0, 1165, 1025, 0.1)
	make("gunboat", 0, 1080, 930, 0.3).hp = 70
	var s := make("scout", 0, 1190, 780, -0.9)
	s.alt = 60
	s.air = 22
	make("striker", 0, 980, 900, 0).deck = true
	make("barge", 0, 640, 900, 0.1)
	make("gunboat", 1, 1290, 820, 2.4)
	make("tank", 1, 1250, 1040, 3.0)
	make("striker", 1, 1130, 760, 2.2)
	for q in [["tower", 1, 1255, 1000], ["flak", 1, 1215, 1050], ["pump", 0, 440, 500], ["factory", 0, 750, 850], ["tower", 0, 720, 800]]:
		var b := make(q[0], q[1], q[2], q[3], 0, false)
		b.kind = "building"
		b.known = true
		buildings.append(b)


func make(type: String, side: int, x: float, z: float, a: float, add := true) -> Ent:
	var e := Ent.new()
	e.id = next_id
	next_id += 1
	e.type = type
	e.side = side
	e.x = x
	e.z = z
	e.a = a
	var u: Dictionary = Rules.UNITS.get(type, Rules.BUILDINGS.get(type, {}))
	e.hp_max = u.get("hp", 100.0)
	e.hp = e.hp_max
	e.air = u.get("air", 0.0)
	e.sight = u.get("sight", 0.0)
	e.v = u.get("speed", 0.0) * 0.8
	by_id[e.id] = e
	if add: units.append(e)
	return e


func island(id: String): return islands.filter(func(i) -> bool: return i.id == id)[0]
func visible(e: Ent) -> bool: return e.side == 0 or e.type != "carrier"
func seen(_side: int, e: Ent) -> bool: return visible(e)
func count(_side: int, _type := "") -> int: return 14
func cap(_side: int) -> int: return 20
func weather() -> Dictionary: return {"id": sky, "from": sky, "k": 1.0, "name": sky, "sight": 1.0, "wind": 0.4}
