class_name IsleRoles
extends RefCounted
## The job of an island. The owner chooses it: goods for the ship, a strong defence, or a place where the boats unload.
## A job needs a working supply depot. A change takes time, and the island makes nothing until then.
## `s` and `at` are Objects here, so that the test war of the UI can use the same rules.

const LIST: Array[String] = ["supply", "hold", "port"]
const NAMES := {"supply": "Supply", "hold": "Stronghold", "port": "Port"}
const TEXT := {
	"supply": "All goods go to your ship. Good near the ship, behind the front.",
	"hold": "Good at the front: 25% less damage, 2 times as long to take. Half of the goods.",
	"port": "Good far from the ship: it needs no boat, other boats unload here, and it trades goods. Only 1 gun works. One Port only.",
}
const TIME := 45.0 ## seconds for a change
const UNDO := 5.0 ## seconds in which the player can take it back
const PRICE := {"supply": 0.0, "hold": 0.0, "port": 10.0} ## Steel
const GOODS := {"supply": 1.0, "hold": 0.5, "port": 1.0} ## part of the goods: what the island makes, and what its boat can carry
const GUNS := {"supply": 3, "hold": 6, "port": 1} ## gun towers and anti-air guns that work
const TOUGH := 0.75 ## damage to the buildings of a stronghold
const SLOW := 0.5 ## speed of the capture of a stronghold
const LOOT := 20.0 ## the most Steel, and the most Fuel, that the taker of a port gets
const RED := 120.0 ## seconds: the line of a sunk boat stays red on the map
const GUARD := 120.0 ## a gunboat this near protects a boat


# ---------- what an island does now ----------

## The job that works now: "supply", "hold", "port", or "" without a depot and during a change.
static func active(s: Object, at: Object) -> String:
	return at.job if at.job_t <= 0.0 and s.has_pump(at) else ""


## An island that nobody holds has no job: all its guns work.
static func limit(s: Object, at: Object) -> int:
	return GUNS.get(active(s, at), 3) if at.owner >= 0 else SiteRules.MOST.tower


## Goods that the island makes each minute. job: as if it had this job.
static func makes(s: Object, at: Object, job := "") -> float:
	return SupplyRules.PUMP[at.res] * GOODS.get(job if job != "" else active(s, at), 0.0)


static func is_gun(type: String) -> bool:
	return type == "tower" or type == "flak"


static func guns(at: Object) -> int:
	var n := 0
	for b: Ent in at.buildings:
		n += 1 if is_gun(b.type) and b.side == at.owner else 0
	return n


## Ids of the guns above the limit. The oldest guns work.
static func over_limit(at: Object, most: int) -> Array[int]:
	var out: Array[int] = []
	for b: Ent in at.buildings:
		if is_gun(b.type) and b.prog >= 1.0:
			out.append(b.id)
	if out.size() <= most:
		out.clear()
		return out
	out.sort()
	return out.slice(most)


static func is_silent(s: Object, b: Ent) -> bool:
	if b.kind != "building" or not is_gun(b.type):
		return false
	var at: Object = s.island(b.island)
	return at != null and at.silent.has(b.id)


## The port of a side that works now, or null.
static func port_of(s: Object, side: int) -> Object:
	for at: Object in s.islands:
		if at.owner == side and at.job == "port" and active(s, at) == "port":
			return at
	return null


## What is left of the damage of a hit on a building.
static func damage(s: Sim, e: Ent) -> float:
	if e.kind != "building":
		return 1.0
	var at := s.island(e.island)
	return TOUGH if at.job == "hold" and active(s, at) == "hold" and e.side == at.owner else 1.0


## Also without its depot: else one bomb on the depot makes the capture two times as fast.
static func capture_speed(at: Island) -> float:
	return SLOW if at.owner >= 0 and at.job == "hold" and at.job_t <= 0.0 else 1.0


## The start of a war, and an old save: no gun of the enemy is silent.
static func start(s: Sim) -> void:
	s.has_jobs = true
	for one in s.islands:
		if one.owner == 1 and guns(one) > GUNS.supply:
			one.job = "hold"


# ---------- the change ----------

## "" or the reason why this side cannot give the island this job now.
static func why_not(s: Object, side: int, at: Object, job: String) -> String:
	if not job in LIST:
		return "There is no such job."
	if at.owner != side:
		return "Take this island first."
	if not s.has_pump(at):
		return "Build a supply depot first."
	if at.job == job:
		return "%s is the job of %s." % [NAMES[job], at.name] if at.job_t <= 0.0 else "The island is changing already."
	if s.siege(at, side):
		return "Enemies are at the island. Drive them away first."
	if job == "port":
		for one: Object in s.islands: # also during its change
			if one != at and one.owner == side and one.job == "port" and s.has_pump(one):
				return "%s is your Port. Give it another job first." % one.name
	var gap: float = PRICE[job] - s.sides[side].steel
	return "" if gap <= 0.0 else "%d Steel short." % ceili(gap)


static func set_job(s: Sim, side: int, at: Island, job: String) -> String:
	var why := why_not(s, side, at, job)
	if why != "":
		return why
	s.sides[side].steel -= PRICE[job]
	if job == "port": # an old port without its depot is no port any more
		for one in s.islands:
			if one.owner == side and one.job == "port":
				one.job = "supply"
	at.job_was = at.job if at.job_t <= 0.0 else ""
	at.job = job
	at.job_t = TIME
	return ""


## The player clicked the wrong job: for some seconds the old one comes back at once, with the Steel.
static func can_undo(at: Object) -> bool:
	return at.job_was != "" and at.job_t > TIME - UNDO


static func undo(s: Object, side: int, at: Object) -> String:
	if at.owner != side or not can_undo(at):
		return "It is too late to take this back."
	if at.job_was == "port":
		for one: Object in s.islands:
			if one != at and one.owner == side and one.job == "port":
				return "%s is your Port now. Give it another job first." % one.name
	s.sides[side].steel += PRICE[at.job]
	at.job = at.job_was
	at.job_was = ""
	at.job_t = 0.0
	return ""


## Each step, for an island with an owner.
static func step(s: Sim, at: Island, pump: bool) -> void:
	if at.job_t > 0.0 and pump:
		at.job_t = maxf(0.0, at.job_t - Sim.DT)
		if at.job_t == 0.0:
			s.say(at.owner, "", "%s is a %s now." % [at.name, NAMES[at.job]] if at.job != "supply" else "%s sends all its goods to your ship now." % at.name, at, "good")
	if at.buildings.size() > 3 or not at.silent.is_empty():
		at.silent = over_limit(at, GUNS.get(at.job, 3) if pump and at.job_t <= 0.0 else 3)


## The taker of a port gets goods out of the common store of the old owner. The new owner starts with the job Supply.
static func taken(s: Sim, at: Island, old: int, side: int) -> void:
	if at.job == "port" and at.job_t <= 0.0 and old >= 0 and old != side:
		var got := {}
		for good: String in ["steel", "fuel"]:
			got[good] = minf(LOOT, s.sides[old].get(good))
			s.sides[old].set(good, s.sides[old].get(good) - got[good])
			s.sides[side].set(good, s.sides[side].get(good) + got[good])
		s.say(side, "", "%s was their Port. You got %d Steel and %d Fuel." % [at.name, got.steel, got.fuel], at, "good")
		s.say(old, "", "Your Port is lost. The enemy took %d Steel and %d Fuel." % [got.steel, got.fuel], at, "danger")
	at.job = "supply"
	at.job_t = 0.0
	at.job_was = ""
	at.lost_t = -999.0


# ---------- before the player pays ----------

## The island with another job: {goods: each minute at the ship, guns, others: goods more for other islands, boats: how many unload here}
static func after(s: Object, at: Object, job: String) -> Dictionary:
	var out := {"goods": SupplyRules.brings(s, at, job), "guns": mini(guns(at), GUNS[job]), "others": 0.0, "boats": 0}
	if job != "port" or at.owner < 0:
		return out
	for one: Object in s.islands:
		if one == at or one.owner != at.owner or not s.has_pump(one):
			continue
		var gain: float = SupplyRules.brings(s, one, "", at) - SupplyRules.brings(s, one, "", null)
		if SupplyRules.way(s, one, at) < SupplyRules.way(s, one, null):
			out.boats += 1
			out.others += maxf(0.0, gain)
	return out


# ---------- protection of the boat ----------

## The gunboat with the order to protect the boat of this island, or null.
static func guard_of(s: Object, at: Object) -> Ent:
	for u: Ent in s.units:
		if u.side == at.owner and u.order.get("t", "") == "escort" and u.order.get("island", "") == at.id:
			return u
	return null


## Gunboats that have nothing to do, also those on board.
static func free_gunboats(s: Object, side: int) -> Array[Ent]:
	var out: Array[Ent] = []
	var c: Ent = s.carrier(side)
	for list: Array in [s.units, c.bay]:
		for u: Ent in list:
			if u.side == side and u.type == "gunboat" and u.squad == "" and u.hand == null and u.order.get("t", "idle") in ["idle", "hold"]:
				out.append(u)
	return out


## Sends the nearest free gunboat. Returns "" or the reason why not.
static func protect(s: Object, side: int, at: Object) -> String:
	var free := free_gunboats(s, side)
	if free.is_empty():
		return "You have no free gunboat. Build one in the hangar."
	var boat := SupplyRules.boat_of(s, at)
	var c: Ent = s.carrier(side)
	var to: Vector2 = Vector2(boat.x, boat.z) if boat != null else at.dock_at
	var best: Ent = null
	var near := INF
	for u in free:
		var inside: bool = c.bay.has(u)
		if inside and boat == null:
			continue
		var gap: float = (c if inside else u).dist_xz(to.x, to.y)
		if gap < near:
			near = gap
			best = u
	if best == null:
		return "%s has no boat now. The next one is ready in %d s." % [at.name, ceili(maxf(0.0, at.boat_t))]
	if boat != null:
		var list: Array[Ent] = [best]
		return s.command(side, list, boat.x, boat.z, boat)
	s.order([best], {"t": "escort", "island": at.id})
	return ""


## Is a gunboat of its side near this boat, or on its way with the order to protect it?
static func guarded(s: Sim, at: Island, boat: Ent) -> bool:
	for u: Ent in s.own_units[boat.side]:
		if u.type == "gunboat" and (u.dist_to(boat) < GUARD or u.order.t == "escort" and u.order.island == at.id):
			return true
	return false


# ---------- for the computer ----------

## The distance to the nearest island of the other side, or to its ship.
static func gap_to_foe(s: Sim, at: Island, side: int) -> float:
	var near := INF
	for one in s.islands:
		if one.owner == 1 - side:
			near = minf(near, one.dist_xz(at.x, at.z))
	return near if near < INF else at.dist_to(s.carrier(1 - side))
