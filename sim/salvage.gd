class_name SalvageRules
extends RefCounted
## Where steel comes from outside of the ship: wrecks at sea, islands, and enemy boats that sink near the ship.
## Only the player takes it. The enemy does not look at the wrecks.

const REACH := 70.0 ## metres from the ship to the wreck
const SLOW := 5.0 ## metres each second: faster, and nobody can work there
const TIME := 12.0 ## seconds until a wreck is empty
const ISLAND := [0.0, 7.0, 11.0, 16.0] ## steel of an island by its level, the first time that the player takes it
const PUMP := 1.0 ## steel each minute from each island with Parts and a pump
const SUNK := {"gunboat": 2.0, "barge": 1.0} ## an enemy boat that sinks near the ship
const SUNK_NEAR := 230.0


static func start(s: Sim) -> void:
	for row: Dictionary in Rules.WRECKS:
		var one := row.duplicate()
		one.found = 0.0
		one.known = false
		s.wrecks.append(one)


static func _refit(s: Sim) -> ShipRefit:
	return s.sides[0].refit


## Steel comes on board, with a message. more: other fields of the event.
static func give(s: Sim, amount: float, from: String, text: String, more := {}) -> void:
	_refit(s).steel += amount
	more.merge({"amount": amount, "from": from, "text": text})
	s.emit("steel", more)


## The wreck that the ship empties now, or {}.
static func at_work(s: Sim) -> Dictionary:
	var c := s.carrier(0)
	if absf(c.sp) > SLOW:
		return {}
	for one in s.wrecks:
		if one.found < 1.0 and c.dist_xz(one.x, one.z) < REACH:
			return one
	return {}


static func step(s: Sim) -> void:
	var r := _refit(s)
	if r == null:
		return
	var one := at_work(s)
	if not one.is_empty():
		one.found = minf(1.0, one.found + Sim.DT / TIME)
		if one.found >= 1.0:
			one.known = true
			r.found += 1
			s.sides[0].parts += one.parts
			give(s, one.steel, "wreck", "%s: %d Steel and %d Parts." % [one.name, one.steel, one.parts], {"id": one.id, "parts": one.parts, "x": one.x, "z": one.z})
	if s.ticks() % 5 != 0:
		return
	_look(s)
	for at in s.islands:
		if at.owner == 0 and at.res == "parts" and s.has_pump(at):
			r.steel += PUMP / 60.0 * 0.5


## A wreck comes on the map when something of the player sees it.
static func _look(s: Sim) -> void:
	var far: float = s.weather().sight
	for one in s.wrecks:
		if one.known:
			continue
		for u: Ent in s.own_units[0]:
			if u.deck or u.dist_xz(one.x, one.z) > FlightRules.sight_of_land(u) * far:
				continue
			one.known = true
			s.emit("wreck_found", {"id": one.id, "x": one.x, "z": one.z, "text": "A wreck: %s. Stop next to it to take its Steel." % one.name.to_lower()})
			break


static func island_taken(s: Sim, at: Island) -> void:
	var r := _refit(s)
	if r == null or r.taken.has(at.id):
		return
	r.taken[at.id] = true
	var n: float = ISLAND[at.level]
	give(s, n, "island", "%d Steel from %s." % [n, at.name], {"island": at.id, "x": at.x, "z": at.z})


static func sunk(s: Sim, e: Ent) -> void:
	if _refit(s) == null or not SUNK.has(e.type) or e.dist_to(s.carrier(0)) > SUNK_NEAR:
		return
	give(s, SUNK[e.type], "sunk", "%d Steel from the sunk %s." % [SUNK[e.type], Spec.of(e.type).low_name], {"x": e.x, "z": e.z})
