class_name Setup
extends RefCounted
## The start of a war: islands, carriers, and the first units.
## The order of the lines matters: each new unit takes one random number.

const AA_PADS := [2, 4] ## building places of the anti-air guns
const TOWER_PADS := [0, 3, 5, 6]


static func islands(s: Sim) -> void:
	for row: Dictionary in Rules.ISLANDS:
		var one := Island.new()
		for key: String in ["id", "name", "x", "z", "r", "res", "look", "dock"]:
			one.set(key, row[key])
		one.reach = one.r * 1.19
		one.level = Rules.ISLAND_START[one.id].level
		one.prize = Rules.PRIZES.get(one.id, {})
		for k in 8:
			var th := one.dock + PI / 8.0 + k * PI / 4.0
			var far := one.shore(th) * 0.6
			one.pads.append({"x": one.x + cos(th) * far, "z": one.z + sin(th) * far, "b": 0})
		# the command building, and old buildings near the coast
		one.solid.append({"x": one.x, "z": one.z, "r": 5.4, "a": 0.0})
		for k: int in [1, 2, 3, 5, 6, 7]:
			var th := one.dock + k * PI / 4.0
			var far := one.shore(th) * 0.82
			one.solid.append({"x": one.x + cos(th) * far, "z": one.z + sin(th) * far, "r": 4.6, "a": th})
		var out := one.shore(one.dock) + 14.0
		one.dock_at = Vector2(one.x + cos(one.dock) * out, one.z + sin(one.dock) * out)
		s.islands.append(one)


static func start(s: Sim) -> void:
	for i in 2:
		var side := Side.new()
		side.parts = 30.0 if i == 1 else 40.0
		side.fuel = 18.0 if i == 1 else 24.0
		s.sides.append(side)
	s.sides[0].carrier = _carrier(s, 0, 150.0, 830.0, -0.5)
	s.sides[1].carrier = _carrier(s, 1, 2270.0, 800.0, PI)
	for type: String in ["tank", "tank", "tank", "gunboat"]:
		CarrierRules.to_bay(s, s.add_unit(type, 0, 0.0, 0.0, 0.0))
	s.sides[0].carrier.bay[2].set_kit("robots")
	for type: String in ["tank", "tank", "gunboat"]:
		CarrierRules.to_bay(s, s.add_unit(type, 1, 0.0, 0.0, 0.0))
	FlightRules.to_deck(s, s.add_unit("scout", 0, 0.0, 0.0, 0.0))
	FlightRules.to_deck(s, s.add_unit("scout", 1, 0.0, 0.0, 0.0))
	s.add_unit("barge", 0, 110.0, 930.0, 0.0)
	for i in s.islands.size():
		_garrison(s, s.islands[i], Rules.ISLANDS[i])
	_base(s, s.island("kettle"))
	for i in s.islands.size():
		var side := int(Rules.ISLANDS[i].get("side", 2.0))
		for k in int(Rules.ISLAND_START[s.islands[i].id].aa):
			s.place("flak", side, s.islands[i], AA_PADS[k], true)
	CrewRules.start(s)
	RefitRules.start(s)
	SalvageRules.start(s)


static func _carrier(s: Sim, side: int, x: float, z: float, a: float) -> Ent:
	var c := s.add_unit("carrier", side, x, z, a)
	c.missiles = 2
	c.flares = CarrierRules.FLARES
	c.eels = TorpedoRules.TUBES
	c.pings = TorpedoRules.NOISE_MAX
	for key: String in Rules.SYSTEMS:
		c.sys[key] = {"hp": 100.0, "power": 2, "out": false, "hit_t": -99.0}
	return c


static func _garrison(s: Sim, one: Island, row: Dictionary) -> void:
	var side := int(row.get("side", 2.0))
	if side < 2:
		one.owner = side
	for i in int(row.guns):
		var tower := s.place("tower", side, one, TOWER_PADS[i], true)
		if one.id == "kettle": # the base has strong towers
			tower.hp_max *= 1.4
			tower.hp = tower.hp_max
	if side == 1:
		s.place("pump", 1, one, 1, true)
		s.add_unit("tank", 1, one.x + 8.0, one.z, 0.0)
		s.add_unit("barge", 1, one.dock_at.x, one.dock_at.y, 0.0)


## The base of the enemy has a factory, and units that always stay there.
static func _base(s: Sim, base: Island) -> void:
	s.place("factory", 1, base, 7, true)
	s.add_unit("tank", 1, base.x - 40.0, base.z - 30.0, PI).guard = true
	s.add_unit("tank", 1, base.x - 40.0, base.z + 30.0, PI).guard = true
	s.add_unit("gunboat", 1, base.dock_at.x, base.dock_at.y - 14.0, PI).guard = true
