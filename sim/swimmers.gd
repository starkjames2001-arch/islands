class_name SwimRules
extends RefCounted
## People from a lost plane or tank do not die at once: they swim, or hide on the island, and wait for a boat.
## A gunboat, a lifter or the ship that comes near takes them on board. Nobody shoots at them. Only the player has people.
## Data: Sim.rafts, one row for each place: {id, x, z, isle, boat_x, boat_z, who, fresh, born, until, grab}
## isle: "" = in the water. boat_x, boat_z: the water next to it, for boats. who: ids of Person. fresh: those the player has not heard of.
## Sim.swim: {n: the last id, call: time of the last call, first: id of the first case, saved, lost}

const TIME := 90.0 ## seconds until it is too late
const JOIN := 90.0 ## metres. Who is lost here later holds on to the same raft
const REACH := {"gunboat": 45.0, "lifter": 45.0, "carrier": 90.0} ## metres. These units take people on board
const PICK := 3.0 ## seconds next to them
const CALL := 20.0 ## seconds between two calls
const MOMENT := 1.0 ## a call waits so long: who is lost at the same moment comes into the same call
const HELP := 400.0 ## a gunboat without an order goes alone when it is so near
const CLICK := 25.0 ## an order so near to the place is an order to save them
const LIFTER_START := 14.0 ## seconds until a lifter is off the deck, with its pilot
const BOAT_START := 8.0 ## and a gunboat out of the ship
const CANNOT := "Only a gunboat, a lifter or your ship can take people on board."


# ---------- people are lost, and come back ----------

## CrewRules.unit_lost: nobody was near. `at`: the lost unit.
static func lost(s: Sim, p: Person, at: Ent) -> void:
	var raft := {}
	for one in s.rafts:
		if at.dist_xz(one.x, one.z) < JOIN:
			raft = one
	s.emit("swim", {"names": [p.name], "new": raft.is_empty()})
	if raft.is_empty():
		raft = _new_raft(s, at)
	raft.until = s.t + TIME
	raft.who.append(p.id)
	raft.fresh.append(p.id)
	p.back = INF # so all other rules know that this person is not on the ship
	p.hp = minf(p.hp, CrewRules.SAVE_HP)
	CrewRules._task(s, p, "swim", "sea")


static func _new_raft(s: Sim, at: Ent) -> Dictionary:
	var isle := s.island_at(at.x, at.z)
	var p := Vector2(at.x, at.z)
	if isle != null: # they come down to the coast when a boat is there
		p = isle.coast_point(at.x, at.z, Orders.COAST)
	p = s.nav.water_point(p.x, p.y)
	s.swim.n += 1
	var raft := {"id": s.swim.n, "x": at.x, "z": at.z, "isle": isle.id if isle != null else "", "boat_x": p.x, "boat_z": p.y,
		"who": [], "fresh": [], "born": s.t, "until": 0.0, "grab": 0.0}
	s.rafts.append(raft)
	return raft


## This person was saved, also by a unit that was near at once, and has something to tell. Only who waited out there gets better at the job.
static func thank(s: Sim, p: Person, by: String, waited := false) -> void:
	if waited:
		p.skill = minf(3.0, p.skill + 1.0)
	p.saved = s.t
	p.saved_by = by
	s.swim.saved += 1


static func people(s: Sim, raft: Dictionary) -> Array[Person]:
	return s.sides[0].crew.people.filter(func(p: Person) -> bool: return p.id in raft.who)


static func find(s: Sim, id: int) -> Dictionary:
	for raft in s.rafts:
		if raft.id == id:
			return raft
	return {}


## The case at this place of the map, or {}
static func at_place(s: Sim, x: float, z: float) -> Dictionary:
	for raft in s.rafts:
		if Rules.dist(x, z, raft.x, raft.z) < CLICK:
			return raft
	return {}


# ---------- one step ----------

static func step(s: Sim) -> void:
	if s.rafts.is_empty():
		return
	for raft: Dictionary in s.rafts.duplicate():
		var by := _near(s, raft)
		raft.grab = raft.grab + Sim.DT / PICK if by != null else 0.0
		if raft.grab >= 1.0:
			_end(s, raft, by)
		elif by == null and s.t >= raft.until:
			_end(s, raft, null)
	if s.ticks() % 5 == 0:
		_help(s)
		_call(s)


## The own unit that takes them on board now, or null.
static func _near(s: Sim, raft: Dictionary) -> Ent:
	for u: Ent in s.own_units[0]:
		if not REACH.has(u.type) or u.deck or u.hp <= 0.0:
			continue
		var far: float = REACH[u.type]
		if u.dist_xz(raft.x, raft.z) < far or not u.flies and u.dist_xz(raft.boat_x, raft.boat_z) < far:
			return u
	return null


## by: null = too late.
static func _end(s: Sim, raft: Dictionary, by: Ent) -> void:
	s.rafts.erase(raft)
	var names := PackedStringArray()
	var jobs := PackedStringArray()
	for p in people(s, raft):
		names.append(p.name)
		jobs.append(p.job)
		p.hp = minf(p.hp, CrewRules.SAVE_HP)
		if by != null:
			p.back = s.t + CrewRules.SAVE_TIME
			CrewRules._task(s, p, "saved")
			thank(s, p, by.type, true)
		else:
			p.hp = 0.0
			p.back = 0.0
			CrewRules._task(s, p, "dead", "sea")
			s.swim.lost += 1
	var news := {"raft": raft.id, "names": names, "jobs": jobs, "x": raft.x, "z": raft.z, "where": where(s, raft)}
	if by != null:
		news.merge({"by": by.type, "you": by.hand != null})
	s.emit("rescue" if by != null else "swim_lost", news)
	for u: Ent in _going(s, raft):
		_let_go(s, u, raft)


## Its work is done. Who came alone goes back to its place. The next orders of a route follow.
static func _let_go(s: Sim, u: Ent, raft: Dictionary) -> void:
	u.next = u.next.filter(func(o: Dictionary) -> bool: return o.get("swim", 0) != raft.id)
	if u.order.get("swim", 0) != raft.id:
		return
	var home = u.order.get("home")
	u.clear_path()
	u.stand_down()
	if home != null:
		s.order([u], {"t": "go", "x": home.x, "z": home.y})


# ---------- who goes there ----------

## The units with an order to save these people.
static func _going(s: Sim, raft: Dictionary) -> Array[Ent]:
	var out: Array[Ent] = []
	for u: Ent in s.own_units[0] + s.carrier(0).out + s.carrier(0).bay:
		if u.order.get("swim", 0) == raft.id or u.next.any(func(o: Dictionary) -> bool: return o.get("swim", 0) == raft.id):
			out.append(u)
	return out


## The order for one unit: go there, or {why}.
static func plan(u: Ent, raft: Dictionary) -> Dictionary:
	if not REACH.has(u.type):
		return {"why": CANNOT}
	if u.flies:
		return {"t": "move", "x": raft.x, "z": raft.z, "ring": 10.0, "swim": raft.id}
	return {"t": "go", "x": raft.boat_x, "z": raft.boat_z, "swim": raft.id}


## An order of the player. Those of the units that can save people go there.
static func command(s: Sim, units: Array[Ent], raft: Dictionary, add: bool) -> String:
	var why := CANNOT
	for u in units:
		var o := plan(u, raft)
		if o.has("why"):
			continue
		if u.type == "carrier":
			var free := s.nav_big.water_point(o.x, o.z)
			o.x = free.x
			o.z = free.y
		var no := _give(s, u, o, add)
		why = "" if no == "" or why == "" else no
	if why == "": # who came alone is free again
		for u in _going(s, raft):
			if u not in units and u.order.has("home"):
				_let_go(s, u, raft)
	return why


static func _give(s: Sim, u: Ent, o: Dictionary, add := false) -> String:
	s.squads.leave([u], true)
	return Orders.give_one(s, u, o, add)


## The button of the player: the unit that is there first. Returns "" or the reason why not.
static func send(s: Sim, id: int) -> String:
	var raft := find(s, id)
	if raft.is_empty():
		return "It is over."
	var one := best(s, raft)
	if one.is_empty():
		return "You have no gunboat and no lifter for this."
	return command(s, [one.unit] as Array[Ent], raft, false)


## Who can be there first: {unit, time, busy: it fights now}, or {}. Someone who is on the way already comes first. The ship only when nobody else can.
static func best(s: Sim, raft: Dictionary, idle := false) -> Dictionary:
	var going := _going(s, raft)
	var list: Array[Ent] = going.duplicate()
	if list.is_empty():
		list.assign((s.own_units[0] + s.carrier(0).bay + s.carrier(0).out).filter(func(u: Ent) -> bool:
			return u.type in ["gunboat", "lifter"] and u.hand == null and not (idle and (busy(s, u) or u.repair or u.hp < u.hp_max * 0.35))))
		list.sort_custom(func(a: Ent, b: Ent) -> bool: return _guess(s, a, raft) < _guess(s, b, raft))
		list = list.slice(0, 3) # a way over the sea costs time to find
	var out := {}
	for u in list:
		var time := time_to(s, u, raft)
		if time < INF and (out.is_empty() or time < out.time):
			out = {"unit": u, "time": time, "busy": busy(s, u), "going": not going.is_empty()}
	if not idle and going.is_empty() and (out.is_empty() or out.time > raft.until - s.t):
		var c := s.carrier(0)
		var time := time_to(s, c, raft)
		if out.is_empty() or time <= raft.until - s.t:
			out = {"unit": c, "time": time, "busy": busy(s, c), "going": false}
	return out


static func _guess(s: Sim, u: Ent, raft: Dictionary) -> float:
	var from := s.carrier(0) if u.aboard else u
	return from.dist_xz(raft.x, raft.z) / u.base.speed + _start(u)


static func _start(u: Ent) -> float:
	if u.aboard:
		return BOAT_START
	if u.deck:
		return LIFTER_START + maxf(0.0, u.spec.air * 0.95 - u.air) / 8.0
	return 0.0


## Seconds until this unit has them on board, about. INF: it cannot.
static func time_to(s: Sim, u: Ent, raft: Dictionary) -> float:
	var c := s.carrier(0)
	if u.type == "lifter":
		var gap := c.dist_xz(raft.x, raft.z)
		var away := u.dist_xz(raft.x, raft.z) / u.base.speed
		if gap > FlightRules.reach(u.spec) or not u.deck and u.air < away + gap / u.base.speed + 14.0:
			return INF
		return _start(u) + away + PICK
	var from := c if u.aboard else u
	var way := (s.nav_big if u.type == "carrier" else s.nav).path(from.x, from.z, raft.boat_x, raft.boat_z)
	var p := Vector2(from.x, from.z)
	var far := 0.0
	for q in way:
		far += p.distance_to(q)
		p = q
	var speed: float = u.base.speed * (CarrierRules.rate(u, "engine") if u.type == "carrier" else 1.0)
	return _start(u) + maxf(0.0, far - REACH[u.type] * 0.8) / maxf(0.1, speed) * 1.1 + PICK + (6.0 if u.type == "carrier" else 0.0)


## It fights, or it has an order to attack.
static func busy(s: Sim, u: Ent) -> bool:
	return u.aim != 0 or u.slung != null or s.t - u.hurt < 5.0 or u.order.t in ["attack", "take"]


## Gunboats that have no order go alone. A computer in the place of the player sends the nearest free gunboat or lifter.
static func _help(s: Sim) -> void:
	var bot: Leader = null
	for one in s.leaders:
		bot = one if one.side == 0 else bot
	for raft in s.rafts:
		if raft.grab > 0.0 or not _going(s, raft).is_empty():
			continue
		if bot != null:
			var one := best(s, raft, true)
			if not one.is_empty() and one.time < raft.until - s.t:
				bot.take([one.unit])
				command(s, [one.unit] as Array[Ent], raft, false)
			continue
		var near: Ent = null
		for u: Ent in s.own_units[0]:
			if u.type == "gunboat" and _free(u) and u.dist_xz(raft.x, raft.z) < (HELP if near == null else near.dist_xz(raft.x, raft.z)):
				near = u
		if near != null and time_to(s, near, raft) < raft.until - s.t:
			var o := plan(near, raft)
			o["home"] = near.home
			_give(s, near, o)


## No order of the player: not even "stay here".
static func _free(u: Ent) -> bool:
	return u.order.t == "idle" and u.next.is_empty() and u.loop.is_empty() and not u.waits and not u.led and u.hand == null and u.squad == "" and u.ride == 0


# ---------- words ----------

## One call for all who are new, not more often than each CALL seconds.
static func _call(s: Sim) -> void:
	var list: Array[Dictionary] = s.rafts.filter(func(r: Dictionary) -> bool: return not r.fresh.is_empty())
	if list.is_empty() or s.t - s.swim.call < CALL or not list.any(func(r: Dictionary) -> bool: return s.t - r.born >= MOMENT):
		return
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.until < b.until)
	var raft := list[0]
	var left := ceili(raft.until - s.t)
	var text := ""
	if list.size() == 1:
		var names := PackedStringArray()
		for p in people(s, raft):
			if p.id in raft.fresh:
				names.append(p.name)
		text = "%s %s. %d s" % [several(names), ("hides " if names.size() == 1 else "hide ") + where(s, raft) if raft.isle != "" else ("is" if names.size() == 1 else "are") + " in the water " + where(s, raft), left]
	else:
		var n := 0
		var places := PackedStringArray()
		for r in list:
			n += r.fresh.size()
			if where(s, r) not in places:
				places.append(where(s, r))
		text = "%d people wait for a boat %s. %d s" % [n, " and ".join(places), left]
	if not _going(s, raft).is_empty():
		text += ". A %s goes there" % _going(s, raft)[0].base.low_name
	if s.swim.first == 0:
		s.swim.first = raft.id
	s.swim.call = s.t
	for r in list:
		r.fresh = []
	s.emit("swim_call", {"raft": raft.id, "text": text, "x": raft.x, "z": raft.z})


## "on Maren" or "near Maren"
static func where(s: Sim, raft: Dictionary) -> String:
	if raft.isle != "":
		return "on " + s.island(raft.isle).name
	var best_isle := s.islands[0]
	for one in s.islands:
		if one.dist_xz(raft.x, raft.z) - one.r < best_isle.dist_xz(raft.x, raft.z) - best_isle.r:
			best_isle = one
	return "near " + best_isle.name


static func several(names: PackedStringArray) -> String:
	match names.size():
		0:
			return "Nobody"
		1:
			return names[0]
		2:
			return "%s and %s" % [names[0], names[1]]
	return "%s and %d others" % [names[0], names.size() - 1]


## Who did it, for a message
static func saver(by: String) -> String:
	return {"carrier": "Your ship"}.get(by, "The " + Spec.of(by).low_name)
