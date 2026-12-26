class_name MockSim
extends RefCounted
## A small stand-in for Sim, only for pictures of the world. No rules.

class MockIsland:
	var id := ""; var name := ""; var x := 0.0; var z := 0.0; var r := 0.0; var res := ""; var look := ""; var dock := 0.0
	var owner := -1; var known: Variant = null; var cap := 0.0; var cap_side := -1
	var pads := []; var solid := []; var dock_at := Vector2.ZERO

class MockSide:
	var carrier: Ent
	var refit: ShipRefit

var t := 0.0
var over: Variant = null
var sides := []
var units: Array[Ent] = []
var buildings: Array[Ent] = []
var missiles: Array[Ent] = []
var torps: Array[Ent] = []
var noise := []
var wrecks := []
var islands := []
var by_id := {}
var sky := "clear"
var _n := 0


func _init() -> void:
	for d: Dictionary in Rules.ISLANDS:
		var i := MockIsland.new()
		i.id = d.id; i.name = d.name; i.x = d.x; i.z = d.z; i.r = d.r; i.res = d.res; i.look = d.look; i.dock = d.dock
		if d.has("side"):
			i.owner = 1
			i.known = 1
		for k in 8:
			var th: float = d.dock + PI / 8 + k * PI / 4
			var s := Rules.shore(d.x, d.z, d.r, th) * 0.6
			i.pads.append({"x": d.x + cos(th) * s, "z": d.z + sin(th) * s, "b": 0})
		islands.append(i)
	for s in 2:
		var q := MockSide.new()
		q.carrier = add("carrier", s, 150 if s == 0 else 2270, 830 if s == 0 else 800, -0.5 if s == 0 else PI)
		q.carrier.sys = {"engine": {"out": false}, "radar": {"out": false}, "guns": {"out": false}}
		sides.append(q)


func add(type: String, side: int, x: float, z: float, a := 0.0, kit := "", kind := "unit") -> Ent:
	var e := Ent.new()
	_n += 1
	e.id = _n; e.type = type; e.kit = kit; e.side = side; e.x = x; e.z = z; e.a = a; e.ta = a; e.kind = kind
	e.hp = 100; e.hp_max = 100; e.known = true
	old(e)
	by_id[_n] = e
	(units if kind == "unit" else buildings if kind == "building" else torps if kind == "torp" else missiles).append(e)
	return e


func deck(type: String, side: int, spot: int, kit := "") -> Ent:
	var c: Ent = sides[side].carrier
	var s: Vector2 = (Rules.deck(side).spots[spot] as Vector2).rotated(c.a)
	var e := add(type, side, c.x + s.x, c.z + s.y, c.a, kit)
	e.deck = true
	return e


func build(type: String, side: int, isl: String, pad: int, prog := 1.0) -> Ent:
	var i: MockIsland = island(isl)
	var e := add(type, side, i.pads[pad].x, i.pads[pad].z, randf() * 6, "", "building")
	e.island = isl; e.prog = prog
	return e


func old(e: Ent) -> void:
	e.px = e.x; e.pz = e.z; e.pa = e.a; e.pta = e.ta; e.palt = e.alt


func step() -> void: # all things go straight on
	t += Rules.DT
	for l: Array in [units, missiles, torps]:
		for e: Ent in l:
			old(e)
			if not e.deck:
				e.x += cos(e.a) * e.v * Rules.DT
				e.z += sin(e.a) * e.v * Rules.DT
				e.a += e.rud * Rules.DT
	var c: Ent = sides[0].carrier
	for e in units:
		if e.deck and e.side == 0:
			e.x += cos(c.a) * c.v * Rules.DT
			e.z += sin(c.a) * c.v * Rules.DT


func island(id: String) -> MockIsland:
	for i: MockIsland in islands:
		if i.id == id:
			return i
	return null


func visible(_e: Ent) -> bool:
	return true


func weather() -> Dictionary:
	return {"id": sky, "from": sky, "k": 1.0, "name": sky, "sight": 1.0, "wind": Rules.WEATHER[sky].wind}
