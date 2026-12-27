extends SceneTree
## Direct measurements of what the upgrades and the roles do, in small scenes. No wars, no luck with the map.
## godot --headless --path . --script tests/measure.gd [-- part of a name, or 1/3 = the first of three parts]   (one line: about 20 seconds)
## Every ship has the same equipment (SHIP). Only the upgrades are different. The first line is the ship without upgrades, in real units.
## The other lines say how many times as much: 1.35 = 35% more. For the time over 1000 m: how many times as fast.

const SHIP := {"port_room": "sick_bay", "star_room": "workshop", "aft_port": "stores", "aft_star": "generator", "fore_star": "tanks", "engine": "big_engine", "bow_gun": "heavy_gun", "deck_mount": "mast", "roof_mount": "flak"}
const POWER := ["guns", "engine", "repair", "radar", "guns", "engine", "repair", "radar"] ## who gets the units, one after the other
const MANY := 1000000000.0
const TESTS := ["near", "far", "air", "sorties", "bombs", "units", "repair", "build", "sail", "heavy", "fuel", "sight", "range"]
const HEAD := {
	"near": "deck gun, damage a minute at 110 m", "far": "salvos, damage a minute at 500 m", "air": "anti-air guns, damage a minute at 80 m",
	"sorties": "starts a minute, 4 attack planes, target at 300 m", "bombs": "damage a minute of these planes",
	"units": "tanks a minute out of the hangar", "repair": "hull repaired a minute", "build": "equipment built, jobs of 60 s in 10 minutes",
	"sail": "seconds over 1000 m", "heavy": "the same with heavy armour", "fuel": "Fuel burnt a minute", "sight": "metres that the ship sees", "range": "seconds that a scout plane can fly",
}


func _init() -> void:
	var filter := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	var rows := {"no upgrades": []}
	for key: String in RefitRules.MARKS:
		rows[key] = [key]
	for role: String in RefitRules.ROLES:
		var all: Array = ShipBrain.MARKS[role]
		rows[role + " ship, 2"] = all.slice(0, 2)
		rows[role + " ship, 3"] = all.slice(0, 3)
		rows[role + " ship, 4"] = all
	for key: String in TESTS:
		print("  %-8s %s" % [key, HEAD[key]])
	print("%-14s " % "" + " ".join(TESTS.map(func(k: String) -> String: return "%7s" % k)))
	var first := {}
	var part := filter.split("/") if filter.contains("/") else PackedStringArray()
	var n := 0
	for name: String in rows:
		n += 1
		if not first.is_empty() and (n % int(part[1]) != int(part[0]) - 1 if part.size() == 2 else filter != "" and not name.contains(filter)):
			continue
		var out := {}
		for key: String in TESTS:
			out[key] = call("_" + key, rows[name])
		if first.is_empty():
			first = out
			print("%-14s " % name + " ".join(TESTS.map(func(k: String) -> String: return "%7.1f" % out[k])))
			continue
		print("%-14s " % name + " ".join(TESTS.map(func(k: String) -> String:
			return "%7.2f" % (first[k] / out[k] if k in ["sail", "heavy"] else out[k] / first[k]))))
	quit()


## A quiet sea with one ship that has these upgrades.
func _sea(marks: Array, more := {}) -> Sim:
	var s := Sim.new("normal", 7)
	s.brains.clear()
	s.nature = {}
	_fill(s)
	var slots := s.sides[0].refit.slots
	for id: String in slots:
		var item: String = more.get(id, SHIP.get(id, ""))
		slots[id].merge({"state": "ok" if item != "" else "empty", "item": item, "hp": 100.0, "on": true, "find": "", "stop": "", "manned": true, "since": 0.0, "mark": ""}, true)
		for key: String in marks:
			if item == RefitRules.MARKS[key].item:
				slots[id].mark = key
	var c := s.carrier(0)
	var now := RefitRules.stats(s)
	var left: int = now.power - now.used
	for key: String in c.sys:
		c.sys[key].power = 0
	for key: String in POWER:
		if left > 0:
			c.sys[key].power += 1
			left -= 1
	RefitRules.refresh(s)
	c.x = 100.0
	c.z = 90.0
	c.a = 0.0
	_step(s, 5.0)
	return s


func _fill(s: Sim) -> void:
	s.sides[0].steel = 900.0
	s.sides[0].men = 900.0
	s.sides[0].fuel = 900.0


func _step(s: Sim, seconds: float, each := Callable()) -> void:
	for i in roundi(seconds / Sim.DT):
		s.step()
		if each.is_valid():
			each.call()
		s.events.clear()


## An enemy boat that does nothing and never sinks.
func _boat(s: Sim, away: float) -> Ent:
	var u := s.add_unit("barge", 1, 100.0, 90.0 + away, 0.0)
	u.hp = MANY
	u.hp_max = MANY
	return u


func _near(marks: Array) -> float:
	var s := _sea(marks)
	var u := _boat(s, 110.0)
	_step(s, 10.0)
	u.hp = MANY
	_step(s, 180.0)
	return (MANY - u.hp) / 3.0


func _far(marks: Array) -> float:
	var s := _sea(marks)
	var u := _boat(s, 500.0)
	_step(s, 600.0, func() -> void:
		s.marks[u.id] = s.t + 5.0
		s.spot_fire(0, u.id))
	return (MANY - u.hp) / 10.0


func _air(marks: Array) -> float:
	var s := _sea(marks)
	var u := s.add_unit("scout", 1, 100.0, 170.0, 0.0)
	u.hp = MANY
	u.hp_max = MANY
	var c := s.carrier(0)
	_step(s, 180.0, func() -> void:
		c.cd = 9.0 # not the deck gun
		u.x = 100.0
		u.z = 170.0
		u.air = 90.0
		u.deck = false)
	return (MANY - u.hp) / 3.0


var _last := [[""], []] ## the marks and the result of _planes

## [starts, damage] a minute
func _planes(marks: Array) -> Array:
	if _last[0] != marks:
		_last = [marks, _fly(marks)]
	return _last[1]


func _fly(marks: Array) -> Array:
	var s := _sea(marks)
	for u: Ent in s.own_units[0].duplicate():
		if u.flies:
			s.leave(u)
	var them: Array[Ent] = []
	for i in 4:
		var u := s.add_unit("striker", 0, 100.0, 90.0, 0.0)
		FlightRules.to_deck(s, u)
		u.ammo = u.spec.ammo
		u.air = u.spec.air
		them.append(u)
	var boat := _boat(s, 300.0)
	var n := [0]
	_step(s, 480.0, func() -> void:
		s.marks[boat.id] = s.t + 5.0
		s.carrier(0).aim = 0
		for u in them:
			if u.order.t != "attack":
				s.order([u], {"t": "attack", "target": boat.id})
		for e in s.events:
			n[0] += 1 if e.type == "takeoff" and e.side == 0 else 0)
	return [n[0] / 8.0, (MANY - boat.hp) / 8.0]


func _sorties(marks: Array) -> float:
	return _planes(marks)[0]


func _bombs(marks: Array) -> float:
	return _planes(marks)[1]


func _units(marks: Array) -> float:
	var s := _sea(marks)
	var c := s.carrier(0)
	var n := [0]
	_step(s, 600.0, func() -> void:
		_fill(s)
		while c.queue.size() < 4 and s.train(c, "tank") == "":
			pass
		for u: Ent in c.bay.duplicate(): # they do not fill the ship
			c.bay.erase(u)
		for e in s.events:
			n[0] += 1 if e.type == "made" and e.side == 0 else 0)
	return n[0] / 10.0


func _repair(marks: Array) -> float:
	var s := _sea(marks)
	var c := s.carrier(0)
	c.hurt = -99.0
	c.hp = 1000.0
	_step(s, 180.0)
	return (c.hp - 1000.0) / 3.0


func _build(marks: Array) -> float:
	var s := _sea(marks)
	var n := 0
	var time := 0.0
	for i in 4:
		s.sides[0].refit.slots.hull.merge({"state": "empty", "item": ""}, true)
		RefitRules.refresh(s)
		var no := RefitRules.order(s, "hull", "build", "plates")
		assert(no == "", no)
		while not s.sides[0].refit.queue.is_empty() and time < 2000.0:
			_step(s, Sim.DT)
			_fill(s)
			time += Sim.DT
		n += 1
	return n / time * 600.0


func _sail(marks: Array, more := {}) -> float:
	var s := _sea(marks, more)
	var c := s.carrier(0)
	c.order = {"t": "move", "x": 1700.0, "z": 90.0}
	c.path = PackedVector2Array([Vector2(1700.0, 90.0)])
	var began := s.t
	while c.x < 1100.0 and s.t - began < 900.0:
		s.step()
		s.events.clear()
	return s.t - began


func _heavy(marks: Array) -> float:
	return _sail(marks, {"hull": "armour"})


func _fuel(marks: Array) -> float:
	return RefitRules.stats(_sea(marks)).fuel


func _sight(marks: Array) -> float:
	return _sea(marks).carrier(0).sight


func _range(marks: Array) -> float:
	var s := _sea(marks)
	return s.own_units[0].filter(func(u: Ent) -> bool: return u.type == "scout")[0].spec.air
