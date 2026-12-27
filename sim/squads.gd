class_name Squads
extends RefCounted
## Squads of the player. They do the details alone: formation, cover, one target for all, and moving back in time.
## Units without a squad never come here.

const NAMES: Array[String] = ["Alpha", "Bravo", "Charlie", "Delta"]
const COVER := 0.8 ## damage behind a rock or a building
const BANK := 0.9 ## damage on the slope of the coast
const BACK := 0.38 ## a unit with less health goes behind the others
const AGAIN := 0.55 ## and comes back with this much
const LOST := 0.42 ## the squad moves back when this part of its strength is left
const HOPE := 1.1
const RISK := 2.4
const NEAR := 30.0
const NOWHERE := 1e9

var list: Array[Squad] = []
var side := 0
var _busy := false ## the squad itself gives an order now
var _sim: WeakRef


func _init(sim: Sim) -> void:
	attach(sim)


func attach(sim: Sim) -> void:
	_sim = weakref(sim)


# ---------- make and dissolve ----------

func find(name: String) -> Squad:
	for q in list:
		if q.name == name:
			return q
	return null


func of(u: Ent) -> Squad:
	return find(u.squad) if u != null and u.squad != "" else null


static func fits(u: Ent) -> bool:
	return u.kind == "unit" and (u.lands() or u.type == "gunboat")


## Returns "" or the reason why not.
func make(units: Array) -> String:
	var members: Array[Ent] = []
	for u: Ent in units:
		if fits(u) and u.side == side and u.hp > 0.0:
			members.append(u)
	if members.size() < 2:
		return "Select 2 or more tanks, soldiers or gunboats for a squad."
	var name := _free_name(members)
	if name == "":
		return "You have 4 squads already. Dissolve one first."
	leave(members, true)
	list = list.filter(func(q: Squad) -> bool: return q.name != name)
	var squad := Squad.new()
	squad.name = name
	squad.units = members
	squad.start = middle(members)
	for u in members:
		u.squad = name
		u.led = false
		u.next = []
	list.append(squad)
	list.sort_custom(func(a: Squad, b: Squad) -> bool: return NAMES.find(a.name) < NAMES.find(b.name))
	give(squad, {"t": "defend"}, true)
	_radio(squad, "ready, %s." % words(members))
	return ""


func _free_name(members: Array[Ent]) -> String:
	var old := of(members[0])
	if old != null and _all_in(old.units, members):
		return old.name
	for name in NAMES:
		if find(name) == null:
			return name
	for q in list:
		if _all_in(q.units, members):
			return q.name
	return ""


static func _all_in(part: Array, whole: Array) -> bool:
	return part.all(func(u: Ent) -> bool: return whole.has(u))


func leave(units: Array, quiet := false) -> void:
	for u: Ent in units.duplicate():
		var q := of(u)
		if q == null:
			continue
		u.squad = ""
		u.pace = 0.0
		q.units.erase(u)
		q.slots.erase(u.id)
		q.resting.erase(u.id)
		if not quiet:
			_radio(q, "a %s left the squad." % u.base.low_name)
		if q.units.size() < 2:
			dissolve(q)


func dissolve(q: Squad) -> void:
	var sim: Sim = _sim.get_ref()
	for u in q.units:
		u.squad = ""
		u.pace = 0.0
		if sim.by_id.has(u.id) and u.order.t != "board":
			u.clear_path()
			u.stand_down()
	q.units = []
	list.erase(q)


# ---------- orders ----------

## Orders by hand come here first. A whole squad takes it as a squad order. A single unit leaves its squad.
## Returns the units that the normal order is for.
func took(units: Array, o: Dictionary) -> Array:
	if _busy or list.is_empty() or o.t == "go":
		return units
	var rest := units
	for q: Squad in list.duplicate():
		var mine := units.filter(func(u: Ent) -> bool: return u.squad == q.name)
		if mine.is_empty() or o.t == "board":
			continue
		if mine.size() > 1 and _all_in(_ready_units(q), mine):
			if give(q, o):
				rest = rest.filter(func(u: Ent) -> bool: return not mine.has(u))
		else:
			leave(mine)
	return rest


## attack: an island or a target. defend: a place. back: the start of the attack, or the carrier.
func give(q: Squad, o: Dictionary, quiet := false) -> bool:
	var s: Sim = _sim.get_ref()
	var out := _ready_units(q)
	var here := middle(out) if not out.is_empty() else Vector2(s.carrier(side).x, s.carrier(side).z)
	var kind := "defend"
	var island := ""
	var target := 0
	var target_name := ""
	var place := Vector2(o.get("x", here.x), o.get("z", here.y))
	match o.t:
		"move":
			var at := s.island_at(place.x, place.y, 12.0)
			if at != null:
				island = at.id
				if at.owner != side:
					kind = "attack"
		"attack", "take":
			kind = "attack"
			island = o.get("island", "")
			if island == "":
				var e := s.ent(o.target)
				if e == null or e.side == side:
					return false
				target = e.id
				target_name = e.base.low_name
		"hold", "idle", "defend":
			var at := s.island_at(here.x, here.y, 20.0)
			island = at.id if at != null else ""
		"back":
			kind = "back"
		_:
			return false
	q.kind = kind
	q.place = place
	q.island = island
	q.target = target
	q.target_name = target_name
	q.after_losses = false
	if kind != "back":
		q.start = here
	q.full = power(out)
	q.count = out.size()
	q.phase = "back" if kind == "back" else "go"
	q.forget_route()
	q.goal = 0
	q.slots.clear()
	q.said = {}
	q.resting.clear()
	for u in out:
		u.next = []
		u.repair = false
	if not quiet:
		_say_order(s, q)
	return true


func _say_order(s: Sim, q: Squad) -> void:
	var at := s.island(q.island) if q.island != "" else null
	var text := "we move back."
	if q.kind == "attack":
		text = "we attack %s." % (at.name if at != null else "the " + q.target_name)
	elif q.kind == "defend":
		text = "we defend %s." % (at.name if at != null else "this place")
	_radio(q, text, at if q.kind != "back" else null)


# ---------- words and sums ----------

func _radio(q: Squad, text: String, at = null, kind := "info") -> void:
	var s: Sim = _sim.get_ref()
	s.say(side, "", "%s: %s" % [q.name, text], at if at != null else middle(q.units), kind)


func _once(q: Squad, key: String, text: String, at = null, kind := "info") -> void:
	if q.said.has(key):
		return
	q.said[key] = true
	_radio(q, text, at, kind)


static func _plural(n: int, word: String) -> String:
	if n == 1:
		return "1 " + word
	return "%d %s" % [n, "enemies" if word == "enemy" else word + "s"]


static func words(units: Array) -> String:
	var tanks := units.filter(func(u: Ent) -> bool: return u.type == "tank").size()
	var teams := units.filter(func(u: Ent) -> bool: return u.type == "soldiers").size()
	var boats := units.size() - tanks - teams
	var out := PackedStringArray()
	if tanks > 0:
		out.append(_plural(tanks, "tank"))
	if teams > 0:
		out.append(_plural(teams, "team") + " of soldiers")
	if boats > 0:
		out.append(_plural(boats, "gunboat"))
	return " and ".join(out)


static func power(units: Array) -> float:
	var sum := 0.0
	for u: Ent in units:
		sum += 0.3 + 0.7 * u.hp / u.hp_max
	return sum


static func middle(units: Array) -> Vector2:
	if units.is_empty():
		return Vector2.ZERO
	var x := 0.0
	var z := 0.0
	for u: Ent in units:
		x += u.x
		z += u.z
	return Vector2(x / units.size(), z / units.size())


## 0 to 1.
static func health(q: Squad) -> float:
	if q.units.is_empty():
		return 0.0
	var sum := 0.0
	for u in q.units:
		sum += u.hp / u.hp_max
	return sum / q.units.size()


## Forgets the dead ones. Units on the carrier or under a lifter still belong to the squad.
func _living(s: Sim, q: Squad) -> Array[Ent]:
	q.units = q.units.filter(func(u: Ent) -> bool: return u.squad == q.name and u.hp > 0.0 and _exists(s, u))
	return q.units


func _exists(s: Sim, u: Ent) -> bool:
	if s.by_id.has(u.id) or u.aboard:
		return true
	return s.own_units[side].any(func(lifter: Ent) -> bool: return lifter.slung == u)


## The units that the squad commands now.
func _ready_units(q: Squad) -> Array[Ent]:
	var s: Sim = _sim.get_ref()
	return _living(s, q).filter(func(u: Ent) -> bool: return s.by_id.has(u.id) and u.hand == null and u.order.t != "board")


# ---------- cover: only for a tank of a squad that stands still behind something ----------

## 2 = a rock or a building is between them and near the point, 1 = the slope of the coast, 0 = open.
func _behind(x: float, z: float, from: Ent, at: Island) -> int:
	if at == null:
		return 0
	var gap := maxf(from.dist_xz(x, z), 0.001)
	var nx := (from.x - x) / gap
	var nz := (from.z - z) / gap
	for i in range(1, at.solid.size()):
		if _hides(at.solid[i].x, at.solid[i].z, at.solid[i].r, x, z, nx, nz, gap):
			return 2
	for b in at.buildings:
		if b != from and b.type != "trench" and _hides(b.x, b.z, b.r, x, z, nx, nz, gap):
			return 2
	var deep := at.depth(x, z)
	if deep > -3.0 and deep < 7.0 and at.depth(x + nx * 8.0, z + nz * 8.0) > deep + 3.0:
		return 1
	return 0


static func _hides(bx: float, bz: float, r: float, x: float, z: float, nx: float, nz: float, gap: float) -> bool:
	var dx := bx - x
	var dz := bz - z
	var ahead := dx * nx + dz * nz
	return ahead > 0.0 and ahead < r + 7.0 and ahead < gap - 6.0 and absf(dx * nz - dz * nx) < r


## How much of the damage comes through, 0 to 1.
func shield(u: Ent, from: Ent) -> float:
	if from == null or u.type != "tank" or u.v > 1.0 or u.hand != null:
		return 1.0
	var s: Sim = _sim.get_ref()
	return _through(_behind(u.x, u.z, from, s.island_at(u.x, u.z, 4.0)))


static func _through(cover: int) -> float:
	return COVER if cover == 2 else (BANK if cover == 1 else 1.0)


## No rock or building is in the way, except the one that the tank stands behind.
static func _free_line(x: float, z: float, e: Ent, at: Island) -> bool:
	var gap := maxf(e.dist_xz(x, z), 0.001)
	var nx := (e.x - x) / gap
	var nz := (e.z - z) / gap
	for i in range(1, at.solid.size()):
		if _stops(at.solid[i].x - x, at.solid[i].z - z, at.solid[i].r, nx, nz, gap - e.r):
			return false
	for b in at.buildings:
		if b != e and b.type != "trench" and _stops(b.x - x, b.z - z, b.r, nx, nz, gap - e.r):
			return false
	return true


static func _stops(dx: float, dz: float, r: float, nx: float, nz: float, gap: float) -> bool:
	var ahead := dx * nx + dz * nz
	return ahead > r + 7.0 and ahead < gap and absf(dx * nz - dz * nx) < r * 0.7


static func _touches_things(at: Island, x: float, z: float, room: float) -> bool:
	for i in range(1, at.solid.size()):
		if Rules.dist(at.solid[i].x, at.solid[i].z, x, z) < at.solid[i].r + room:
			return true
	for b in at.buildings:
		if b.type != "trench" and b.dist_xz(x, z) < b.r + room:
			return true
	return false


# ---------- every half second ----------

func step() -> void:
	if list.is_empty():
		return
	_busy = true
	for q: Squad in list.duplicate():
		_think(_sim.get_ref(), q)
	_busy = false


func _think(s: Sim, q: Squad) -> void:
	if _living(s, q).is_empty():
		s.say(side, "", "%s: no answer. We lost the squad." % q.name, q.last, "warn")
		list.erase(q)
		return
	var out := _ready_units(q)
	q.last = middle(q.units)
	if out.is_empty():
		q.now = "You drive it" if q.units.any(func(u: Ent) -> bool: return u.hand != null) else "On the carrier"
		q.forget_route()
		return
	if out.size() > q.count: # units came back to the squad
		q.count = out.size()
		q.full = maxf(q.full, power(out))
		q.forget_route()
	for u in out:
		if u.order.t == "move" or u.order.t == "attack":
			u.order = {"t": "idle"}
	match q.kind:
		"attack":
			_attack(s, q, out, middle(out))
		"back":
			_move_back(s, q, out, middle(out))
		_:
			_defend(s, q, out, middle(out))


## Enemies on the ground or on the water that this side sees.
func _foes(s: Sim, x: float, z: float, reach: float) -> Array[Ent]:
	var out: Array[Ent] = []
	for e: Ent in s.foe_units(side):
		if not e.deck and not e.flies and e.dist_xz(x, z) < reach and not s.shielded(e) and s.seen(side, e):
			out.append(e)
	for b: Ent in s.foe_buildings(side):
		if b.known and b.hp > 0.0 and b.dist_xz(x, z) < reach:
			out.append(b)
	return out


## The reach of its gun against ground units, 0 = no gun.
static func _gun(e: Ent) -> float:
	if e.kind == "building":
		return e.spec.range if (e.type == "tower" or e.type == "trench") and e.prog >= 1.0 else 0.0
	return e.spec.range if e.spec.dmg > 0.0 else 0.0


## Damage in one second.
static func _bite(e: Ent) -> float:
	return e.spec.dmg / e.spec.reload if e.spec.dmg > 0.0 else 0.0


static func _with_guns(foes: Array[Ent]) -> Array[Ent]:
	return foes.filter(func(e: Ent) -> bool: return _gun(e) > 0.0)


## Tells one unit to be at a place. Returns true when it is there.
func _go(s: Sim, u: Ent, x: float, z: float, near := 4.0) -> bool:
	var o := u.order
	u.repair = false
	if u.dist_xz(x, z) < near:
		if o.t != "hold":
			s.order([u], {"t": "hold"})
		return true
	if o.t != "go" or Rules.dist(o.x, o.z, x, z) > near:
		var aim := u.aim
		s.order([u], {"t": "go", "x": x, "z": z})
		u.aim = aim
	return false


func _attack(s: Sim, q: Squad, out: Array[Ent], m: Vector2) -> void:
	var at := s.island(q.island) if q.island != "" else null
	var e := s.ent(q.target) if q.target != 0 else null
	if at != null and at.owner == side:
		_radio(q, "%s is ours. We defend it." % at.name, at, "good")
		give(q, {"t": "defend", "x": at.x, "z": at.z}, true)
		q.island = at.id
		return
	if at == null and (e == null or e.side == side or s.shielded(e)):
		var up := e != null and e.side != side
		_radio(q, "the shield is up. We wait here." if up else "the %s is gone. We wait here." % q.target_name, m, "good")
		give(q, {"t": "defend"}, true)
		return
	var goal := Vector2(at.x, at.z) if at != null else Vector2(e.x, e.z)
	var name := at.name if at != null else "the " + q.target_name
	var reach := at.r + 75.0 if at != null else 150.0
	var foes := _foes(s, goal.x, goal.y, reach)
	var close: Array[Ent] = _with_guns(_foes(s, m.x, m.y, 105.0)).filter(func(f: Ent) -> bool: return not foes.has(f))
	var all := foes + close
	var guns := _with_guns(all)
	if guns.any(func(f: Ent) -> bool: return f.dist_xz(m.x, m.y) - f.r < 125.0):
		_once(q, "contact", "contact, %s at %s." % [_plural(guns.size(), "enemy"), name], guns[0], "warn")
	if _gives_up(q, out, guns, m):
		return
	if q.phase == "go":
		if _advance(s, q, out, at, e, goal, name, not close.is_empty(), m):
			return
	if guns.is_empty() and at != null:
		_take_island(s, q, out, at)
		return
	if all.is_empty():
		if m.distance_to(goal) > reach:
			q.phase = "go"
			q.forget_route()
		else:
			for u in out:
				_go(s, u, goal.x, goal.y, 30.0)
		return
	_fight(s, q, out, guns if not guns.is_empty() else all, goal, all, e if e != null and all.has(e) else null, NOWHERE)


## Too many losses, and the enemy is still strong: move back.
func _gives_up(q: Squad, out: Array[Ent], guns: Array[Ent], m: Vector2) -> bool:
	var strength := power(out)
	var half := out.size() <= q.count / 2.0
	if half:
		_once(q, "half", "we lost half.", m, "warn")
	var theirs := 0.0
	for f in guns:
		theirs += (1.6 if f.type == "tower" else (5.0 if f.type == "carrier" else 1.0)) * f.hp / f.hp_max
	if strength >= q.full * LOST or theirs <= strength * HOPE:
		return false
	_radio(q, "%s. We move back." % ("we lost half" if half else "too much damage"), m, "warn")
	q.kind = "back"
	q.after_losses = true
	q.phase = "back"
	q.forget_route()
	q.slots.clear()
	return true


## Goes to the goal together, and stops outside the reach of the guns. Returns false when the fight begins.
func _advance(s: Sim, q: Squad, out: Array[Ent], at: Island, e: Ent, goal: Vector2, name: String, contact: bool, m: Vector2) -> bool:
	var ring := (at.r * 0.6 if at != null else e.r) + 92.0
	q.now = "Moving to " + name
	if contact or m.distance_to(goal) < ring:
		q.phase = "fight"
		return false
	if not q.moving or q.route_t < s.t and at == null:
		var angle := atan2(m.y - goal.y, m.x - goal.x)
		q.route_t = s.t + 8.0
		q.forget_route()
		q.route_end = _water(s, goal.x + cos(angle) * ring, goal.y + sin(angle) * ring)
	if _march(s, q, out, q.route_end):
		q.phase = "fight"
	return true


## To the start or to the carrier, the nearest of the two. After losses also to a place with repairs.
func _move_back(s: Sim, q: Squad, out: Array[Ent], m: Vector2) -> void:
	var c := s.carrier(side)
	var to := Vector2(c.x - cos(c.a) * 55.0, c.z - sin(c.a) * 55.0)
	var places: Array[Vector2] = []
	if q.after_losses:
		for one in s.islands:
			if one.owner == side and _foes(s, one.x, one.z, one.r + 60.0).is_empty():
				places.append(_dock_side(s, one, m, 16.0))
	if _with_guns(_foes(s, q.start.x, q.start.y, 110.0)).is_empty():
		places.append(q.start)
	for p in places:
		if p.distance_to(m) < to.distance_to(m):
			to = p
	q.now = "Moving back"
	if not q.moving or q.route_end.distance_to(to) > 45.0:
		q.forget_route()
		q.route_end = to
	if not _march(s, q, out, q.route_end, true) and m.distance_to(q.route_end) >= 24.0:
		return
	_once(q, "safe", "we are back with %s." % words(q.units), m)
	q.kind = "defend"
	q.place = middle(out)
	q.island = ""
	q.phase = "hold"
	q.forget_route()
	q.slots.clear()
	q.start = m


func _defend(s: Sim, q: Squad, out: Array[Ent], m: Vector2) -> void:
	var at := s.island(q.island) if q.island != "" else null
	var room := at.r if at != null else 30.0
	var guns := _with_guns(_foes(s, q.place.x, q.place.y, room + 95.0))
	if guns.any(func(f: Ent) -> bool: return f.type != "carrier"):
		var where := " at " + at.name if at != null else " near us"
		_once(q, "contact", "contact, %s%s." % [_plural(guns.size(), "enemy"), where], guns[0], "warn")
		q.now = "Defending"
		q.quiet_t = s.t + 8.0
		_fight(s, q, out, guns, q.place, guns, null, room + 30.0)
		return
	if q.quiet_t < s.t:
		q.said.erase("contact")
	if q.phase == "go" and m.distance_to(q.place) > (at.r if at != null else 0.0) + 45.0:
		q.now = "Moving to " + at.name if at != null else "Moving"
		if not q.moving:
			q.route_end = _dock_side(s, at, m, 16.0) if at != null else q.place
		_march(s, q, out, q.route_end)
		return
	q.phase = "hold"
	if out.any(func(u: Ent) -> bool: return u.hp < u.hp_max * 0.95):
		q.now = "Holding, repairs if near a base"
	else:
		q.now = "Defending " + at.name if at != null else "Holding here"
	_guard(s, q, out, q.place, at)


## A point in the water near the island, on the side of `from`.
func _dock_side(s: Sim, at: Island, from: Vector2, out: float) -> Vector2:
	var angle := atan2(from.y - at.z, from.x - at.x)
	var r := at.r * 1.3
	while at.depth(at.x + cos(angle) * r, at.z + sin(angle) * r) > -out:
		r += 4.0
	return _water(s, at.x + cos(angle) * r, at.z + sin(angle) * r)


static func _water(s: Sim, x: float, z: float) -> Vector2:
	return s.nav.water_point(clampf(x, 8.0, Rules.MAP_W - 8.0), clampf(z, 8.0, Rules.MAP_H - 8.0))


# ---------- a loose formation at the speed of the slowest unit ----------

## Returns true at the end of the way.
func _march(s: Sim, q: Squad, out: Array[Ent], end: Vector2, fast := false) -> bool:
	var m := middle(out)
	var slow := INF
	for u in out:
		slow = minf(slow, u.base.water if u.lands() else u.base.speed)
	if not q.moving:
		q.moving = true
		q.route = s.nav.path(m.x, m.y, end.x, end.y)
		q.at = m
		q.dir = atan2(q.route[0].y - m.y, q.route[0].x - m.x)
	var lag := 0.0
	for u in out:
		var p := _slot(s, q, out, u)
		lag = maxf(lag, u.dist_xz(p.x, p.y))
	var way := slow * (0.25 if lag > 18.0 else 0.5)
	if lag > 32.0 and not fast:
		way = 0.0
	while way > 0.0 and not q.route.is_empty():
		var p := q.route[0]
		var gap := p.distance_to(q.at)
		if gap <= way:
			q.at = p
			way -= gap
			q.route.remove_at(0)
		else:
			q.dir = atan2(p.y - q.at.y, p.x - q.at.x)
			q.at += Vector2(cos(q.dir), sin(q.dir)) * way
			way = 0.0
	for u in out:
		var p := _slot(s, q, out, u, 9.0)
		var gap := u.dist_xz(p.x, p.y)
		u.pace = 0.0 if fast else slow * clampf(0.7 + gap / 28.0, 0.7, 1.7)
		_go(s, u, p.x, p.y, 3.0)
	return q.route.is_empty() and lag < 26.0


## Gunboats, long guns and damaged units go in the second line.
static func _in_rear(u: Ent) -> bool:
	return u.type == "gunboat" or u.spec.range > 60.0 or u.hp < u.hp_max * 0.5


func _slot(s: Sim, q: Squad, out: Array[Ent], u: Ent, lead := 0.0) -> Vector2:
	var rear := _in_rear(u)
	var row := out.filter(func(v: Ent) -> bool: return _in_rear(v) == rear)
	var i := row.find(u) - (row.size() - 1) / 2.0
	var along := lead + (-12.0 if rear else 7.0) - absf(i) * 4.0
	var across := i * 13.0
	var x := clampf(q.at.x + cos(q.dir) * along - sin(q.dir) * across, 5.0, Rules.MAP_W - 5.0)
	var z := clampf(q.at.y + sin(q.dir) * along + cos(q.dir) * across, 5.0, Rules.MAP_H - 5.0)
	return _water(s, x, z) if u.type == "gunboat" else Vector2(x, z)


# ---------- the fight: one target for all, places with cover, one part moves while the other part fires ----------

## guns: enemies that can shoot. goal: the place of the fight. room: do not go further away from it than this.
func _fight(s: Sim, q: Squad, out: Array[Ent], guns: Array[Ent], goal: Vector2, all: Array[Ent], wish: Ent, room: float) -> void:
	var m := middle(out)
	var main := _main_target(s, q, out, guns, all, wish, m)
	if main == null:
		return
	if q.goal != main.id:
		q.goal = main.id
		q.slots.clear()
	if q.kind == "attack":
		q.now = "Fighting at " + s.island(q.island).name if q.island != "" else "Fighting"
	_rest_damaged(q, out, guns)
	if s.t > q.turn_t:
		q.turn_t = s.t + 4.0
		q.turn = not q.turn
	var front: Array[Ent] = []
	for u in out:
		if q.resting.has(u.id):
			_stay_behind(s, u, main, guns)
		else:
			front.append(u)
	var targets := guns + ([main] as Array[Ent])
	var firing := 0
	for u in front:
		firing += 1 if _can_fire(u, targets) else 0
	if firing > 0:
		q.join_t = 0.0
	for i in front.size():
		_fight_one(s, q, front, i, main, guns, targets, goal, room, firing, m)


static func _in_range(u: Ent, e: Ent) -> bool:
	return Combat.can_hit(u, e) and u.dist_to(e) - e.r <= u.spec.range


static func _can_fire(u: Ent, targets: Array[Ent]) -> bool:
	return targets.any(func(e: Ent) -> bool: return _in_range(u, e))


## How much damage all guns can do at this place in one second.
static func _danger(guns: Array[Ent], x: float, z: float, skip: Ent = null) -> float:
	var sum := 0.0
	for g in guns:
		if g != skip and g.dist_xz(x, z) < _gun(g) + 3.0:
			sum += _bite(g)
	return sum


func _main_target(s: Sim, q: Squad, out: Array[Ent], guns: Array[Ent], all: Array[Ent], wish: Ent, m: Vector2) -> Ent:
	var shooters := out.filter(func(u: Ent) -> bool: return u.spec.dmg > 0.0)
	var best: Ent = null
	var score := INF
	for e in guns:
		if not shooters.any(func(u: Ent) -> bool: return Combat.can_hit(u, e)):
			continue
		var value := (e.dist_xz(m.x, m.y) - e.r) * 0.9 + 60.0 * e.hp / e.hp_max * (e.hp_max / 200.0)
		value += _danger(guns, e.x, e.z, e) * 1.6
		if e.id == q.goal:
			value -= 28.0
		for u: Ent in shooters:
			if _in_range(u, e):
				value -= 9.0
		if e == wish and not guns.any(func(g: Ent) -> bool: return g != e and g.dist_xz(m.x, m.y) < 80.0):
			value -= 100.0
		if e.type != "tower":
			value -= 14.0
		if value < score:
			score = value
			best = e
	if best == null and not all.is_empty():
		return all[0]
	return best


## Damaged units go behind the others, but only while others can take over.
func _rest_damaged(q: Squad, out: Array[Ent], guns: Array[Ent]) -> void:
	var mean := 0.0
	for u in out:
		mean += u.hp / u.hp_max / out.size()
	for u in out:
		var health_now := u.hp / u.hp_max
		var strong := 0
		for v in out:
			if v != u and not q.resting.has(v.id) and v.hp / v.hp_max > health_now + 0.2:
				strong += 1
		if q.resting.has(u.id):
			var few := strong < 2 or out.size() - q.resting.size() < maxi(2, q.resting.size())
			if few or health_now > AGAIN or mean < health_now + 0.12:
				q.resting.erase(u.id)
		elif health_now < BACK and strong >= maxf(2.0, (out.size() - 1) / 2.0) and _danger(guns, u.x, u.z) > 0.0:
			q.resting[u.id] = true
			q.slots.erase(u.id)
			_once(q, "hurt", "damaged unit moves back.", u)


## Drives out of the reach of all guns.
func _stay_behind(s: Sim, u: Ent, main: Ent, guns: Array[Ent]) -> void:
	u.pace = 0.0
	var x := 0.0
	var z := 0.0
	for g in guns:
		var d := maxf(u.dist_to(g), 0.001)
		var k := maxf(0.0, _gun(g) + 14.0 - d)
		x += (u.x - g.x) / d * k
		z += (u.z - g.z) / d * k
	var n := sqrt(x * x + z * z)
	if n < 1.0:
		s.order([u], {"t": "hold"})
	else:
		var p := Vector2(clampf(u.x + x / n * 30.0, 5.0, Rules.MAP_W - 5.0), clampf(u.z + z / n * 30.0, 5.0, Rules.MAP_H - 5.0))
		if u.type == "gunboat":
			p = _water(s, p.x, p.y)
		_go(s, u, p.x, p.y, 8.0)
	_point_gun(u, main, guns)


func _fight_one(s: Sim, q: Squad, front: Array[Ent], i: int, main: Ent, guns: Array[Ent], targets: Array[Ent],
		goal: Vector2, room: float, firing: int, m: Vector2) -> void:
	var u := front[i]
	var focus := _own_target(s, u, main, targets)
	if not Combat.can_hit(u, focus) and not guns.any(func(e: Ent) -> bool: return Combat.can_hit(u, e)):
		if u.dist_xz(m.x, m.y) > 35.0: # it cannot help here: stay with the others
			_go(s, u, m.x, m.y, 12.0)
		else:
			_go(s, u, u.x, u.z)
		return
	var p = q.slots.get(u.id)
	if p == null or p.until < s.t or p.e != focus.id or focus.dist_xz(p.of.x, p.of.y) > 12.0:
		p = _best_place(s, q, u, focus, guns, goal, room)
		p.e = focus.id
		p.of = Vector2(focus.x, focus.z)
		p.until = s.t + 7.0
		q.slots[u.id] = p
	# a unit that fires now covers the others. It moves only in its own turn
	var busy := _can_fire(u, targets)
	var wait := busy and firing > 1 and (i % 2 == 0) == q.turn
	var hits := u.dist_to(focus) - focus.r <= u.spec.range
	u.pace = 0.0
	p.far = u.dist_xz(p.x, p.z)
	var good_here: bool = busy and hits and p.cover == 0 and p.far < NEAR
	if wait or good_here or _too_early(s, q, u, p, front, guns, firing):
		if u.order.t != "hold":
			s.order([u], {"t": "hold"})
	else:
		_go(s, u, p.x, p.z, 2.5)
	_point_gun(u, focus, guns)


## The first unit waits at the edge of the danger until the others are near.
func _too_early(s: Sim, q: Squad, u: Ent, p: Dictionary, front: Array[Ent], guns: Array[Ent], firing: int) -> bool:
	if firing > 0 or _danger(guns, u.x, u.z) > 0.0:
		return false
	var farthest := 0.0
	for v in front:
		if q.slots.has(v.id):
			farthest = maxf(farthest, q.slots[v.id].far)
	var d := maxf(p.far, 0.001)
	if p.far >= farthest - 14.0 or _danger(guns, u.x + (p.x - u.x) / d * 12.0, u.z + (p.z - u.z) / d * 12.0) <= 0.0:
		return false
	if q.join_t == 0.0:
		q.join_t = s.t + 12.0
	return s.t < q.join_t


## A boat does not go around the island for the target of the squad when it can hit another one here.
func _own_target(s: Sim, u: Ent, main: Ent, targets: Array[Ent]) -> Ent:
	if u.type != "gunboat" and Combat.can_hit(u, main):
		return main
	var best := main
	var score := INF
	for e in targets:
		if not Combat.can_hit(u, e):
			continue
		var value := u.dist_to(e) - (35.0 if e == main else 0.0) - (15.0 if e.id == u.mine else 0.0)
		if value < score:
			score = value
			best = e
	u.mine = best.id
	return best


## Points the gun at the target of the squad, or at the weakest enemy in range.
static func _point_gun(u: Ent, focus: Ent, guns: Array[Ent]) -> void:
	if _in_range(u, focus):
		u.aim = focus.id
		return
	var best: Ent = null
	for e in guns:
		if _in_range(u, e) and (best == null or e.hp < best.hp):
			best = e
	if best != null:
		u.aim = best.id


## The best place to fire from: {x, z, cover}.
func _best_place(s: Sim, q: Squad, u: Ent, e: Ent, guns: Array[Ent], goal: Vector2, room: float) -> Dictionary:
	var reach := u.spec.range
	var tank := u.lands()
	var spots := PackedVector2Array()
	var first := atan2(u.z - e.z, u.x - e.x)
	for k: float in [0.95, 0.78, 0.6]:
		for i in 20:
			var angle := first + i / 20.0 * TAU
			spots.append(Vector2(e.x + cos(angle) * (reach * k + e.r), e.z + sin(angle) * (reach * k + e.r)))
	var near := s.island_at(e.x, e.z, 60.0)
	if tank and near != null:
		spots.append_array(_covers(near, u, e))
	var best := {}
	var score := 1e9
	for p in spots:
		if p.x < 6.0 or p.y < 6.0 or p.x > Rules.MAP_W - 6.0 or p.y > Rules.MAP_H - 6.0:
			continue
		var gap := e.dist_xz(p.x, p.y) - e.r
		if gap > reach * 0.98 or p.distance_to(goal) > room + reach:
			continue
		var at := s.island_at(p.x, p.y, 4.0)
		if tank and at != null and _touches_things(at, p.x, p.y, u.r + 0.5) or not tank and not s.nav.is_water(p.x, p.y):
			continue
		if _taken(q, u, p):
			continue
		var risk := 0.0
		var cover := 0
		for g in guns:
			if g.dist_xz(p.x, p.y) - u.r < _gun(g) + 2.0:
				var hidden := _behind(p.x, p.y, g, at) if tank else 0
				if g == e:
					cover = hidden
				risk += _bite(g) * _through(hidden)
		var value := risk * RISK + u.dist_xz(p.x, p.y) - gap / reach * 6.0
		if tank and at != null and not _free_line(p.x, p.y, e, at):
			value += 25.0
		if value < score:
			score = value
			best = {"x": p.x, "z": p.y, "cover": cover}
	if not best.is_empty():
		return best
	var d := maxf(u.dist_to(e), 0.001)
	var far := e.r + reach * 0.9
	var p := Vector2(e.x + (u.x - e.x) / d * far, e.z + (u.z - e.z) / d * far)
	if not tank:
		p = _water(s, p.x, p.y)
	return {"x": p.x, "z": p.y, "cover": 0}


## Places behind rocks and buildings.
static func _covers(at: Island, u: Ent, e: Ent) -> PackedVector2Array:
	var spots := PackedVector2Array()
	var things: Array[Vector3] = [] # x, z, radius
	for i in range(1, at.solid.size()):
		things.append(Vector3(at.solid[i].x, at.solid[i].z, at.solid[i].r))
	for b in at.buildings:
		if b != e and b.type != "trench":
			things.append(Vector3(b.x, b.z, b.r))
	for thing in things:
		var gap := maxf(e.dist_xz(thing.x, thing.y), 0.001)
		var k := thing.z + u.r + 1.5
		spots.append(Vector2(thing.x + (thing.x - e.x) / gap * k, thing.y + (thing.y - e.z) / gap * k))
	return spots


static func _taken(q: Squad, u: Ent, p: Vector2) -> bool:
	for id: int in q.slots:
		if id != u.id and Rules.dist(q.slots[id].x, q.slots[id].z, p.x, p.y) < u.r * 2.0 + 3.0:
			return true
	return false


# ---------- hold a place ----------

## No guns are left: tanks go on land, gunboats stay near.
func _take_island(s: Sim, q: Squad, out: Array[Ent], at: Island) -> void:
	q.now = "Taking " + at.name
	q.goal = 0
	if not out.any(func(u: Ent) -> bool: return u.lands()):
		q.now = "Waits for soldiers or a tank"
		_once(q, "tank", "we need soldiers or a tank to take %s." % at.name, at, "warn")
	_guard(s, q, out, Vector2(at.x, at.z), at)


## Places on an island, or a ring in the open.
func _guard(s: Sim, q: Squad, out: Array[Ent], place: Vector2, at: Island) -> void:
	for i in out.size():
		var u := out[i]
		u.pace = 0.0
		var p = q.slots.get(u.id)
		if p == null or p.e != -1 or place.distance_to(p.of) > 5.0:
			var to := _guard_place(s, q, u, i, out.size(), place, at)
			p = {"x": to.x, "z": to.y, "e": -1, "of": place, "cover": 0, "far": 0.0, "until": 0.0}
			q.slots[u.id] = p
		_go(s, u, p.x, p.z, 6.0)


func _guard_place(s: Sim, q: Squad, u: Ent, i: int, n: int, place: Vector2, at: Island) -> Vector2:
	if at == null:
		var angle := i * TAU / n
		var far := 9.0 + n if n > 1 else 0.0
		var p := place + Vector2(cos(angle), sin(angle)) * far
		return _water(s, p.x, p.y) if u.type == "gunboat" else p
	if not u.lands():
		var angle := atan2(u.z - at.z, u.x - at.x) + (i % 3 - 1) * 0.25
		return _dock_side(s, at, Vector2(at.x + cos(angle) * 9.0, at.z + sin(angle) * 9.0), 14.0)
	var angle := atan2(u.z - at.z, u.x - at.x) + (i % 3 - 1) * 0.7
	var far := at.r * 0.42
	var p := Vector2(at.x + cos(angle) * far, at.z + sin(angle) * far)
	for k in 12:
		if not _touches_things(at, p.x, p.y, 5.0) and not _near_slot(q, p):
			break
		var turned := angle + (k + 1) * 0.45
		p = Vector2(at.x + cos(turned) * far, at.z + sin(turned) * far)
	return p


static func _near_slot(q: Squad, p: Vector2) -> bool:
	for slot: Dictionary in q.slots.values():
		if Rules.dist(slot.x, slot.z, p.x, p.y) < 9.0:
			return true
	return false
