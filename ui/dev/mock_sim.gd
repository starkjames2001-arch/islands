class_name UiMockSim
extends RefCounted
## A stand-in for Sim: the fields and functions of docs/ARCHITECTURE.md that the UI uses, with believable data. Only for ui/dev.

class MockSide:
	var steel := 41.0
	var men := 14.0
	var fuel := 9.0
	var carrier: Ent
	var lost := 6
	var built := 23
	var kit := {"tank": "cannon", "gunboat": "cannon", "striker": "rocket", "scout": "camera"}
	var prizes := {}
	var crew: ShipCrew

class MockSquads:
	func find(_name: String) -> Object: return null
	func dissolve(_q: Object) -> void: pass
	func make(_list: Array) -> String: return ""

class MockIsland:
	var id := ""
	var name := ""
	var x := 0.0
	var z := 0.0
	var r := 0.0
	var res := ""
	var look := ""
	var dock := 0.0
	var owner := -1
	var folk := 0.0
	var buildings: Array[Ent] = []
	var known = null
	var cap := 0.0
	var cap_side := 0
	var stock := 0.0
	var job := "supply"
	var job_t := 0.0
	var known_job := ""
	var silent: Array[int] = []
	var lost_t := -999.0
	var boat := 0
	var boat_t := 0.0
	var pads: Array = []
	var solid: Array = []
	var dock_at := Vector2.ZERO
	var level := 1
	var contest := false
	var prize := {}

var t := 754.0
var over = null
var sides: Array = [MockSide.new(), MockSide.new()]
var units: Array[Ent] = []
var buildings: Array[Ent] = []
var missiles: Array[Ent] = []
var islands: Array = []
var by_id := {}
var events: Array[Dictionary] = []
var squads := MockSquads.new()
var torps: Array = []
var noise: Array = []
var calls: Array = [] ## what the UI called, for the tests
var _id := 1
var _w := {"id": "rain", "from": "cloud", "k": 1.0, "name": "Rain", "sight": 0.85, "wind": 0.6}


func _init(fresh := false) -> void:
	for d in Rules.ISLANDS:
		var i := MockIsland.new()
		for k in ["id", "name", "x", "z", "r", "res", "look", "dock"]:
			i.set(k, d[k])
		i.level = clampi(int(d.guns), 1, 3)
		i.owner = int(d.get("side", -1))
		i.dock_at = Vector2(i.x, i.z) + Vector2.from_angle(i.dock) * (i.r + 12)
		islands.append(i)
	var c := add("carrier", 0, 250, 660, -0.4)
	var e := add("carrier", 1, 1850, 900, 3)
	for s in [c, e]:
		s.sys = {}
		for k in Rules.SYSTEMS:
			s.sys[k] = {"hp": 100.0, "power": 2, "out": false}
		s.missiles = 2
		s.flares = 3
	sides[0].carrier = c
	sides[1].carrier = e
	sides[0].crew = CrewRules.make(3)
	if fresh:
		t = 2.0
		sides[0].steel = 40.0
		sides[0].fuel = 24.0
		for ty in ["tank", "tank", "tank", "gunboat"]:
			_aboard(ty)
		add("scout", 0, c.x, c.z, 0).deck = true
		return
	c.hp = 2280
	c.sp = 9
	c.v = 9
	c.sys.engine = {"hp": 100.0, "power": 3, "out": false}
	c.sys.radar = {"hp": 46.0, "power": 2, "out": false}
	c.sys.guns = {"hp": 82.0, "power": 2, "out": false}
	c.sys.repair = {"hp": 100.0, "power": 1, "out": false}
	c.queue = [{"type": "tank", "left": 4.0, "kit": "robots"}, {"type": "striker", "left": 11.0, "kit": "bomb"}, {"type": "missile", "left": 12.0, "kit": ""}]
	for ty in ["tank", "tank", "tank", "gunboat"]:
		_aboard(ty)
	c.bay[2].kit = "robots"
	for p in [["scout", "camera", 0.8], ["striker", "rocket", 0.4], ["striker", "rocket", 1.0]]:
		var q := add(p[0], 0, c.x, c.z, 0)
		q.deck = true
		q.kit = p[1]
		q.air = Rules.UNITS[p[0]].air * p[2]
	_own("cinder", 0, ["pump", "factory", "tower"])
	_own("saltmarsh", 0, ["pump"])
	var fo = island("foundry")
	fo.owner = 1
	fo.known = 1
	fo.cap = 0.45
	fo.cap_side = 0
	put("tower", 1, fo, 0).hp = 90
	put("flak", 1, fo, 1)
	put("pump", 1, fo, 2)
	_own("harrow", 1, ["tower", "tower", "flak"])
	island("harrow").level = 3
	island("harrow").prize = {"key": "robots", "name": "Fast robots", "text": "Your robots take islands faster."}
	island("tern").known = -1
	put("tower", 2, island("tern"), 0)
	for p in [[700, 860, 0.4, "cannon", 84], [712, 872, 0.3, "cannon", 40], [690, 846, 0.1, "missile", 110], [722, 842, 0.6, "robots", 100]]:
		var q := add("tank", 0, p[0], p[1], p[2])
		q.kit = p[3]
		q.hp = p[4]
		q.order = {"t": "attack", "target": buildings[-6].id}
	for p in [[590, 770], [606, 790]]:
		var g := add("gunboat", 0, p[0], p[1], 0.7)
		g.kit = "cannon"
		g.order = {"t": "move", "x": 700.0, "z": 730.0}
		g.path = PackedVector2Array([Vector2(640, 730), Vector2(700, 730)])
	var boat := add("barge", 0, 350, 590, 2.4)
	boat.load = 14
	boat.cargo = "fuel"
	boat.task = "home"
	boat.task_isle = "cinder"
	boat.path = PackedVector2Array([Vector2(300, 640), Vector2(c.x, c.z)])
	island("cinder").boat = boat.id
	var sc := add("scout", 0, 960, 640, -0.5)
	sc.kit = "camera"
	sc.alt = 60
	sc.air = 51
	sc.v = 60
	sc.order = {"t": "patrol"}
	for p in [["gunboat", 880, 700, 2.8, 120], ["gunboat", 902, 716, 2.7, 150], ["tank", 770, 880, 3.3, 70], ["striker", 1010, 760, 2.9, 60]]:
		var q := add(p[0], 1, p[1], p[2], p[3])
		q.hp = p[4]
		q.v = 14


func add(type: String, side: int, x: float, z: float, a: float) -> Ent:
	var e := Ent.new()
	var d: Dictionary = Rules.UNITS[type]
	e.id = _id
	_id += 1
	e.type = type
	e.side = side
	e.x = x; e.z = z; e.a = a; e.ta = a
	e.px = x; e.pz = z; e.pa = a; e.pta = a
	e.hp = d.hp
	e.hp_max = d.hp
	e.r = d.r
	e.air = d.get("air", 0.0)
	e.ammo = d.get("ammo", 0.0)
	units.append(e)
	by_id[e.id] = e
	if Rules.KITS.has(type):
		e.kit = Rules.KITS[type].keys()[0]
	return e


func _aboard(type: String) -> void:
	var e := add(type, 0, 0, 0, 0)
	units.erase(e)
	by_id.erase(e.id)
	sides[0].carrier.bay.append(e)


func put(type: String, side: int, is_: Object, n: int) -> Ent:
	var b := Ent.new()
	b.id = _id
	_id += 1
	b.kind = "building"
	b.type = type
	b.side = side
	b.island = is_.id
	var a := 0.9 + n * 1.55
	b.x = is_.x + cos(a) * is_.r * 0.55
	b.z = is_.z + sin(a) * is_.r * 0.55
	b.px = b.x; b.pz = b.z
	b.hp_max = Rules.BUILDINGS[type].hp
	b.hp = b.hp_max
	b.r = 8
	b.known = true
	buildings.append(b)
	is_.buildings.append(b)
	by_id[b.id] = b
	return b


func _own(id: String, side: int, list: Array) -> void:
	var i = island(id)
	i.owner = side
	i.known = side
	i.stock = 23.0
	for n in list.size():
		put(list[n], side, i, n)
	if id == "cinder":
		buildings[-1].prog = 0.6
		buildings[-2].queue = [{"type": "tank", "left": 3.0, "kit": "cannon"}]


func step() -> void:
	t += Rules.DT
	sides[0].steel += 0.05
	for u in units:
		u.px = u.x; u.pz = u.z; u.pa = u.a
		if u.order.t == "move":
			var d := Vector2(u.order.x - u.x, u.order.z - u.z)
			if d.length() < 5:
				u.order = {"t": "idle"}
			else:
				d = d.normalized() * minf(d.length(), Rules.UNITS[u.type].speed * Rules.DT)
				u.x += d.x; u.z += d.y; u.a = d.angle()
	for q in [sides[0].carrier.queue]:
		if q.size():
			q[0].left = maxf(0.2, q[0].left - Rules.DT)


func frame(_dt: float) -> void: pass
func island(id: String) -> Object:
	for i in islands:
		if i.id == id:
			return i
	return null
func carrier(side: int) -> Ent: return sides[side].carrier
func weather() -> Dictionary: return _w
func seen(_side: int, _e: Ent) -> bool: return true
func visible(e: Ent) -> bool: return e.side == 0 or e.type != "carrier"
func shielded(e: Ent) -> bool: return e.type == "carrier" and e.side == 1
func count(side: int, type := "") -> int:
	var n := 0
	for u in units + sides[side].carrier.bay:
		if u.side == side and u.type != "carrier" and (type == "" or u.type == type):
			n += 1
	return n
func cap(_side: int) -> int: return 26
func has_pump(i: Object) -> bool:
	for b in buildings:
		if b.island == i.id and b.type == "pump" and b.prog >= 1:
			return true
	return false
func set_job(_side: int, i: Object, job: String) -> String:
	var why := IsleRoles.why_not(self, 0, i, job)
	calls.append(["job", i.id, job])
	if why == "":
		sides[0].steel -= IsleRoles.PRICE[job]
		i.job = job
		i.job_t = IsleRoles.TIME
	return why
func siege(_i: Object, _side: int) -> bool: return false
func train(maker: Ent, type: String) -> String:
	calls.append(["train", type])
	var d: Dictionary = Rules.UNITS[type]
	if sides[0].steel < d.steel:
		return "You need %d Steel." % d.steel
	if sides[0].fuel < d.fuel:
		return "You need %d Fuel." % d.fuel
	sides[0].steel -= d.steel
	sides[0].fuel -= d.fuel
	maker.queue.append({"type": type, "left": d.time, "kit": sides[0].kit.get(type, "")})
	return ""
func cancel(maker: Ent, i: int) -> String:
	maker.queue.remove_at(i)
	return ""
func set_kit(_side: int, type: String, kit: String) -> String:
	sides[0].kit[type] = kit
	return ""
func crew_order(what: String, value: String) -> String:
	sides[0].crew.set({"repair": "fix_first", "fire": "fire_rule", "ready": "ready_first"}[what], value)
	calls.append(["crew", what, value])
	return ""
func hire(job: String) -> String:
	calls.append(["hire", job])
	return ""
func set_power(side: int, key: String, d: int) -> bool:
	var y: Dictionary = sides[side].carrier.sys
	if y[key].power + d < 0 or y[key].power + d > 4:
		return false
	var sum := 0
	for k in y:
		sum += y[k].power
	if d > 0 and sum >= Rules.POWER:
		var o = null
		for k in y:
			if k != key and y[k].power > 0 and (o == null or y[k].power > o.power):
				o = y[k]
		o.power -= 1
	y[key].power += d
	return true
func why_no_build(_side: int, _i: Object, type: String) -> String:
	return "You need %d Steel." % Rules.BUILDINGS[type].steel if sides[0].steel < Rules.BUILDINGS[type].steel else ""
func fit_place(i: Object, _type: String, x: float, z: float, a, _reach: float) -> Array:
	return [x, z, atan2(z - i.z, x - i.x) if a == null else a, ""]
func build(_side: int, i: Object, type: String, to = null, a = null) -> String:
	calls.append(["build", type, to, a])
	if sides[0].steel < Rules.BUILDINGS[type].steel:
		return "You need %d Steel." % Rules.BUILDINGS[type].steel
	sides[0].steel -= Rules.BUILDINGS[type].steel
	var b := put(type, 0, i, 4)
	b.prog = 0.0
	if to != null:
		b.x = to.x
		b.z = to.y
		b.a = a
	return ""
func order(list: Array, o: Dictionary, _add := false) -> void:
	calls.append(["order", list.size(), o])
	for u in list:
		u.order = o
func command(_side: int, list: Array, x: float, z: float, target: Ent = null, add_ := false) -> String:
	calls.append(["command", list.size(), Vector2(x, z), target, add_])
	if target and shielded(target):
		return "Kettle powers the shield of the enemy carrier. Take Kettle first."
	for u in list:
		if target and target.side == 1:
			u.order = {"t": "attack", "target": target.id}
		else:
			u.order = {"t": "move", "x": x, "z": z}
			u.path = PackedVector2Array([Vector2(x, z)])
	return ""
func launch(_side: int, type := "") -> int:
	calls.append(["launch", type])
	return 1
func fire_missile(_side: int, id: int) -> String:
	calls.append(["missile", id])
	return ""
func take_hand(_e: Ent) -> void: pass
func free_hand(_e: Ent) -> void: pass
