class_name Leader
extends RefCounted
## The leader of the ground units of a computer side. She takes islands with the units that the Brain gives her.
## A side that a person commands has no leader.

const WORTH := {"steel": 1.5, "men": 1.0, "fuel": 0.2} ## how much she wants an island with this good
const FUEL_MORE := 1.3 ## more for a Fuel island when the side has no Fuel
const FUEL_LOW := 15.0 ## below this, Fuel is worth more
const FUEL_PART := 0.6 ## Fuel that a unit needs for each Steel
const PORT_MORE := 0.6 ## a port that she has seen

var side := 1
var alone := true ## she may choose islands herself
var need := 1.2 ## she attacks when her power is this many times the power of the enemy
var phase := "idle" ## idle, gather, attack or defend
var goal := "" ## id of an island

var _wait := 0.0
var _start := 0.0
var _avoid := {} ## id of an island -> time. Do not try it again before
var _told := 0
var _ports := {} ## ids of islands where she has seen a port
var _refresh := false
var _rally := Vector2.ZERO
var _rally_for := ""
var _power_at_start := 0.0
var _sim: WeakRef


func _init(sim: Sim, new_side: int) -> void:
	attach(sim)
	side = new_side


func attach(sim: Sim) -> void:
	_sim = weakref(sim)


func team(s: Sim) -> Array[Ent]:
	var out: Array[Ent] = []
	for u: Ent in s.own_units[side]:
		if u.led:
			out.append(u)
	return out


func give(units: Array) -> void:
	for u: Ent in units:
		if u.lands() or u.type == "gunboat":
			u.led = true
			u.repair = false
	if phase != "attack":
		_refresh = true


func take(units: Array) -> void:
	for u: Ent in units:
		u.led = false
		u.repair = false


## How strong are the enemies there, as far as this side can see? {towers, units, sum}
func threat(s: Sim, at: Island) -> Dictionary:
	var towers := 0
	var force := 0.0
	for b in at.buildings:
		if b.side != side and b.type == "trench" and b.prog >= 1.0 and (side == 1 or b.known):
			force += 0.5
		if b.side != side and b.type == "tower" and b.prog >= 1.0 and not at.silent.has(b.id) and (side == 1 or b.known):
			towers += 1
	for u: Ent in s.foe_units(side):
		if u.base.dmg <= 0.0 or u.deck or at.dist_to(u) >= at.r + 60.0 or not s.seen(side, u) or s.shielded(u):
			continue
		force += 4.0 if u.type == "carrier" else u.hp / u.hp_max
	return {"towers": towers, "units": floori(force + 0.5), "sum": towers * 1.7 + force}


## The nearest place for repair.
func _safe_place(s: Sim, u: Ent) -> Vector2:
	var c := s.carrier(side)
	var best := Vector2(c.x - cos(c.a) * 45.0, c.z - sin(c.a) * 45.0)
	var near := u.dist_xz(best.x, best.y)
	for one in s.islands:
		if one.owner != side or threat(s, one).units >= 1:
			continue
		var p := Vector2(one.x + 12.0, one.z) if u.lands() else one.dock_at
		if u.dist_xz(p.x, p.y) < near:
			near = u.dist_xz(p.x, p.y)
			best = p
	return best


func _say(s: Sim, text: String, at: Island, kind := "info") -> void:
	s.say(side, "Vik", text, at, kind)


func think() -> void:
	var s: Sim = _sim.get_ref()
	var all := team(s)
	if all.is_empty():
		phase = "idle"
		goal = ""
		return
	_send_to_repair(s, all)
	var fit := all.filter(func(u: Ent) -> bool: return not u.repair)
	var tanks := fit.filter(func(u: Ent) -> bool: return u.lands()).size()
	var power := 0.0
	for u in fit:
		power += 0.4 + 0.6 * u.hp / u.hp_max
	if phase != "attack" and phase != "defend" and alone:
		_look_for_danger(s, fit, power)
	if phase == "defend":
		_defend(s, fit)
		return
	if phase == "idle" and not _choose_goal(s, all, fit, tanks, power):
		return
	var at := s.island(goal)
	if at.owner == side:
		_won(s, at, fit)
		return
	if side == 1 and _must_turn(s, at, fit):
		if at.owner == 0:
			for u in fit: # who is there already goes away, and does not stand on the beach
				if at.dist_to(u) < at.r + 90.0:
					var p := _safe_place(s, u)
					s.order([u], {"t": "go", "x": p.x, "z": p.y})
		phase = "idle"
		goal = ""
		_rally_for = ""
		return
	var foe := threat(s, at)
	if phase == "gather":
		_gather(s, at, fit, tanks, power, foe)
	elif phase == "attack":
		_attack(s, at, fit, power, foe)


func _send_to_repair(s: Sim, all: Array[Ent]) -> void:
	var c := s.carrier(side)
	for u in all:
		if not u.repair and u.hp < u.hp_max * 0.35 and u.dist_to(c) > 60.0:
			var p := _safe_place(s, u)
			if u.dist_xz(p.x, p.y) > 30.0:
				s.order([u], {"t": "go", "x": p.x, "z": p.y})
			u.repair = true
		if u.repair and u.hp > u.hp_max * 0.9:
			u.repair = false
			if u.order.t != "idle":
				s.order([u], {"t": "idle"})
			u.home = Vector2(u.x, u.z)
			_refresh = true


## An own island in danger comes first.
func _look_for_danger(s: Sim, fit: Array[Ent], power: float) -> void:
	for one in s.islands:
		if one.owner != side:
			continue
		var foe := threat(s, one)
		if foe.units < 1 or power < foe.units * 0.6:
			continue
		if not fit.any(func(u: Ent) -> bool: return one.dist_to(u) < 650.0):
			continue
		goal = one.id
		phase = "defend"
		_start = s.t
		s.order(fit, {"t": "move", "x": one.x, "z": one.z})
		_say(s, "%s is under attack. I go there." % one.name, one, "warn")
		return


func _defend(s: Sim, fit: Array[Ent]) -> void:
	var at := s.island(goal)
	if at.owner != side or threat(s, at).units < 1 and s.t - _start > 12.0:
		phase = "idle"
		goal = ""
		_wait = s.t + 3.0
		return
	for u in fit:
		if u.order.t == "idle" and at.dist_to(u) > at.r + 30.0:
			s.order([u], {"t": "move", "x": at.x, "z": at.z})


## Finds the easiest island. Returns false when there is none now.
func _choose_goal(s: Sim, all: Array[Ent], fit: Array[Ent], tanks: int, power: float) -> bool:
	if not alone or s.t < _wait:
		return false
	_look_for_port(s)
	var x := 0.0
	var z := 0.0
	for u in all:
		x += u.x / all.size()
		z += u.z / all.size()
	var best: Island = null
	var score := 1e9
	for one in s.islands:
		if one.owner == side or _avoid.get(one.id, 0.0) > s.t:
			continue
		if side == 1 and (one.owner == 0 and _too_soon(s, one) or _in_the_way(s, Vector2(x, z), one)):
			continue
		var foe := threat(s, one)
		if tanks < 1 or power < foe.sum * need:
			continue
		var value: float = one.dist_xz(x, z) * 0.005 + foe.sum - _worth(s, one)
		if value < score:
			score = value
			best = one
	if best == null:
		_hunt_carrier(s, fit)
		return false
	goal = best.id
	phase = "gather"
	_start = s.t
	_say(s, "I go to %s." % best.name, best)
	return true


## The enemy leaves the player some time: at the start of the war, and after each island that he takes. A counter-attack comes later.
static func _too_soon(s: Sim, one: Island) -> bool:
	return s.t < s.numbers.first or s.t < one.taken + s.numbers.grace


## The player took this island while the group was on its way, or one that lies on the way.
func _must_turn(s: Sim, at: Island, fit: Array[Ent]) -> bool:
	if at.owner == 0:
		return _too_soon(s, at)
	var mid := Vector2.ZERO
	for u in fit:
		mid += Vector2(u.x, u.z) / fit.size()
	return phase == "gather" and _in_the_way(s, mid, at)


## Tanks drive straight over the islands on their way, and shoot at all that they meet there. So the time that the player has
## after he took an island counts for these too.
static func _in_the_way(s: Sim, from: Vector2, to: Island) -> bool:
	for one in s.islands:
		if one != to and one.owner == 0 and _too_soon(s, one):
			var p := Geometry2D.get_closest_point_to_segment(Vector2(one.x, one.z), from, Vector2(to.x, to.z))
			if one.dist_xz(p.x, p.y) < one.r + 40.0 and one.dist_xz(from.x, from.y) > one.r:
				return true
	return false


func _worth(s: Sim, one: Island) -> float:
	var value: float = WORTH[one.res]
	if one.res == "fuel":
		var me := s.sides[side]
		if me.fuel < FUEL_LOW: # low, and less than the Steel can use
			value += FUEL_MORE * clampf(1.0 - me.fuel / maxf(me.steel * FUEL_PART, 1.0), 0.0, 1.0)
	return value + (PORT_MORE if _ports.has(one.id) else 0.0)


func _look_for_port(s: Sim) -> void:
	for one in s.islands:
		if one.owner != 1 - side or one.job != "port":
			_ports.erase(one.id)
		elif not _ports.has(one.id) and one.buildings.any(func(b: Ent) -> bool: return s.seen(side, b)):
			_ports[one.id] = true


## Every island is ours: go for the enemy carrier.
func _hunt_carrier(s: Sim, fit: Array[Ent]) -> void:
	if fit.size() < 5 or not s.islands.all(func(one: Island) -> bool: return one.owner == side):
		return
	for u in fit:
		if u.order.t == "idle":
			s.order([u], {"t": "attack", "target": s.carrier(1 - side).id})


func _won(s: Sim, at: Island, fit: Array[Ent]) -> void:
	_say(s, "%s is ours." % at.name, at, "good")
	goal = ""
	phase = "idle"
	_wait = s.t + 6.0
	for u in fit:
		u.clear_path()
		u.stand_down()


## The group meets near the island before the attack.
func _gather(s: Sim, at: Island, fit: Array[Ent], tanks: int, power: float, foe: Dictionary) -> void:
	if tanks < 1 or power < foe.sum * need:
		var missing := maxi(1, ceili(foe.sum * need - power))
		if _told != missing:
			_told = missing
			_say(s, "I wait. I need %d more for %s." % [missing, at.name], at, "warn")
		phase = "idle"
		goal = ""
		_wait = s.t + 5.0
		return
	if _rally_for != at.id or _refresh:
		_set_rally(s, at, fit)
	var near := 0
	for u in fit:
		if u.dist_xz(_rally.x, _rally.y) < 38.0 or at.dist_to(u) < at.r + 60.0:
			near += 1
	var waited := s.t - _start
	if near >= fit.size() * 0.8 or waited > 90.0 and near >= fit.size() * 0.5 or waited > 150.0 or at.dist_to(fit[0]) < at.r:
		phase = "attack"
		_start = s.t
		_power_at_start = power
		_rally_for = ""
		if foe.sum > 0.0:
			_say(s, "We attack %s." % at.name, at)


func _set_rally(s: Sim, at: Island, fit: Array[Ent]) -> void:
	var x := 0.0
	var z := 0.0
	for u in fit:
		x += u.x
		z += u.z
	var angle := atan2(z / fit.size() - at.z, x / fit.size() - at.x)
	var far := at.r + 82.0
	_rally = Vector2(clampf(at.x + cos(angle) * far, 8.0, Rules.MAP_W - 8.0), clampf(at.z + sin(angle) * far, 8.0, Rules.MAP_H - 8.0))
	if s.island_at(_rally.x, _rally.y, 8.0) != null:
		_rally = s.nav.middle(s.nav.nearest_free(_rally.x, _rally.y))
	_rally_for = at.id
	_refresh = false
	s.order(fit, {"t": "move", "x": _rally.x, "z": _rally.y})
	_start = s.t


func _attack(s: Sim, at: Island, fit: Array[Ent], power: float, foe: Dictionary) -> void:
	if power < _power_at_start * 0.4 and foe.sum > power:
		_say(s, "We must leave %s. They are too strong." % at.name, at, "warn")
		for u in fit:
			var p := _safe_place(s, u)
			s.order([u], {"t": "go", "x": p.x, "z": p.y})
			u.repair = true
		phase = "idle"
		_wait = s.t + 25.0
		_avoid[at.id] = s.t + 40.0
		goal = ""
		return
	if s.t - _start <= 0.0:
		return
	for u in fit:
		if u.order.t == "idle":
			_send_in(s, at, u)


## Gun towers first, then the command building.
func _send_in(s: Sim, at: Island, u: Ent) -> void:
	var tower: Ent = null
	var near := INF
	for b in at.buildings:
		if b.side != side and b.type == "tower" and b.dist_to(u) < near:
			near = b.dist_to(u)
			tower = b
	if tower != null and (u.lands() or at.depth(tower.x, tower.z) < 40.0):
		s.order([u], {"t": "attack", "target": tower.id})
	elif u.lands():
		if at.depth(u.x, u.z) < 6.0:
			var angle := u.id * 2.4
			s.order([u], {"t": "move", "x": at.x + cos(angle) * 12.0, "z": at.z + sin(angle) * 12.0})
	elif at.dist_to(u) > at.r + 40.0:
		s.order([u], {"t": "move", "x": at.x, "z": at.z})
