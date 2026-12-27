class_name Setup
extends RefCounted
## The start of a war: islands, carriers, and the first units.
## The order of the lines matters: each new unit takes one random number.

const AA_PADS := [2, 4] ## building places of the anti-air guns
const TOWER_PADS := [0, 3, 5, 6]
const RAID := [330.0, 0.35] ## metres from the ship, and the angle from its bow, a little to the right


static func islands(s: Sim) -> void:
	for row: Dictionary in Rules.ISLANDS:
		var one := Island.new()
		for key: String in ["id", "name", "x", "z", "r", "res", "look", "dock"]:
			one.set(key, row[key])
		one.level = Rules.ISLAND_START[one.id].level
		one.prize = Rules.PRIZES.get(one.id, {})
		shape(one)
		s.islands.append(one)


## The places on the island: pads, houses, mountains and dock. Also for a saved war from before the islands changed.
static func shape(one: Island) -> void:
	var c := Land.coast(one.x)
	one.reach = one.r * 1.19
	var pads := Land.pads(c)
	for k in pads.size():
		if one.pads.size() <= k:
			one.pads.append({"x": 0.0, "z": 0.0, "b": 0})
		one.pads[k].x = one.x + pads[k].x
		one.pads[k].z = one.z + pads[k].y
	# the command building, old houses, and the steep parts of the mountains
	one.solid.clear()
	one.solid.append({"x": one.x, "z": one.z, "r": 5.4, "a": 0.0})
	for q: Array in Land.houses(c):
		one.solid.append({"x": one.x + q[0].x, "z": one.z + q[0].y, "r": 4.6, "a": q[1]})
	for q: Array in Land.walls(c):
		one.solid.append({"x": one.x + q[0].x, "z": one.z + q[0].y, "r": q[1], "a": 0.0, "hill": true})
	var out := one.shore(one.dock) + 14.0
	one.dock_at = Vector2(one.x + cos(one.dock) * out, one.z + sin(one.dock) * out)


static func start(s: Sim) -> void:
	for i in 2:
		var side := Side.new()
		side.steel = 30.0 if i == 1 else 40.0
		side.men = 12.0 if i == 1 else 14.0
		side.fuel = 18.0 if i == 1 else 24.0
		s.sides.append(side)
	s.sides[0].carrier = _carrier(s, 0, 150.0, 830.0, -0.5)
	s.sides[1].carrier = _carrier(s, 1, 2270.0, 800.0, PI)
	for type: String in ["tank", "tank", "tank", "gunboat", "soldiers"]:
		CarrierRules.to_bay(s, s.add_unit(type, 0, 0.0, 0.0, 0.0))
	s.sides[0].carrier.bay[2].set_kit("robots")
	for type: String in ["tank", "tank", "gunboat", "soldiers"]:
		CarrierRules.to_bay(s, s.add_unit(type, 1, 0.0, 0.0, 0.0))
	FlightRules.to_deck(s, s.add_unit("scout", 0, 0.0, 0.0, 0.0))
	FlightRules.to_deck(s, s.add_unit("scout", 1, 0.0, 0.0, 0.0))
	for i in s.islands.size():
		_garrison(s, s.islands[i], Rules.ISLANDS[i])
	_base(s, s.island("kettle"))
	for i in s.islands.size():
		var side := int(Rules.ISLANDS[i].get("side", 2.0))
		for k in int(Rules.ISLAND_START[s.islands[i].id].aa):
			s.place("flak", side, s.islands[i], AA_PADS[k], true)
	IsleRoles.start(s)
	CrewRules.start(s)
	RefitRules.start(s)
	SalvageRules.start(s)


## One gunboat comes at the ship. Game calls it in a new war with a player, so a war between two computers stays as it was.
static func raid(s: Sim) -> void:
	var c := s.carrier(0)
	var a: float = c.a + RAID[1]
	var u := s.add_unit("gunboat", 1, c.x + cos(a) * RAID[0], c.z + sin(a) * RAID[0], a + PI)
	s.order([u], {"t": "attack", "target": c.id})
	s.raid = u.id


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
		SupplyRules.new_boat(s, one)
		s.add_unit("soldiers", 1, one.x - 9.0, one.z + 6.0, one.dock).guard = true


## The base of the enemy has a factory, and units that always stay there.
static func _base(s: Sim, base: Island) -> void:
	s.place("factory", 1, base, 7, true)
	s.add_unit("tank", 1, base.x - 40.0, base.z - 30.0, PI).guard = true
	s.add_unit("tank", 1, base.x - 40.0, base.z + 30.0, PI).guard = true
	s.add_unit("gunboat", 1, base.dock_at.x, base.dock_at.y - 14.0, PI).guard = true
	for turn: float in [-0.7, 0.7]: # trenches on the side of the dock
		var spot := SiteRules.best(base, "trench", base.dock + turn)
		if not spot.is_empty():
			s.place_at("trench", 1, base, spot[0], spot[1], spot[2], true)
