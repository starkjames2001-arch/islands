class_name SupplyRules
extends RefCounted
## Goods: where they come from and where they go, and the supply boats that bring them.
## Each island with a pump has one boat. It loads at the dock, sails to its carrier wherever that is, and goes back.
## So a far island gives less, or it unloads at the port of its side (IsleRoles). The enemy can sink the boat: the load is lost, and the island builds a new one.

const NAMES := {"steel": "Steel", "men": "Manpower", "fuel": "Fuel"}
const ON_BOARD := {"steel": 12.0, "men": 2.0, "fuel": 6.0} ## each minute: what comes without an island
const PUMP := {"steel": 16.8, "men": 6.0, "fuel": 16.8} ## each minute: one island with a pump
const STORE := 60.0 ## goods that a dock can hold
const MOST := 40 ## units of one side

const FIRST_BOAT := 5.0 ## seconds until a new pump has its boat
const NEXT_BOAT := 45.0 ## seconds until the island has built a new one
const HANDS := 6.0 ## goods each second, in and out of a boat
const WAIT := 14.0 ## it goes after this time also when it is not full
const LEAST := 4.0 ## but not with less than this
const AT_DOCK := 13.0
const AT_SHIP := 46.0
const AT_PORT := 34.0 ## several boats can unload at one port
const GIVE := 20.0 ## a trade at the port: so much of one good
const GET := 10.0 ## for so much of another
const TRADE_TIME := 30.0 ## seconds until the next trade


# ---------- the boats ----------

## The island has a pump: it needs a boat.
static func step_dock(s: Sim, one: Island) -> void:
	var boat := boat_of(s, one)
	if boat != null and boat.side == one.owner:
		return
	if one.boat != 0: # the boat of the old owner is not ours
		one.boat = 0
		one.boat_t = FIRST_BOAT
	one.boat_t -= Sim.DT
	if one.boat_t <= 0.0:
		new_boat(s, one)


static func new_boat(s: Sim, one: Island) -> void:
	var u := s.add_unit("barge", one.owner, one.dock_at.x, one.dock_at.y, one.dock)
	u.task_isle = one.id
	u.task = "load"
	one.boat = u.id
	one.boat_t = 0.0


static func boat_of(s: Object, one: Object) -> Ent:
	return s.by_id.get(one.boat) if one.boat != 0 else null


static func boat_lost(s: Sim, u: Ent) -> void:
	var one := s.island(u.task_isle)
	if one == null or one.boat != u.id:
		return
	one.boat = 0
	one.boat_t = NEXT_BOAT
	one.lost_t = s.t
	if u.side == 0:
		s.emit("boat_lost", {"island": one.id, "load": u.load, "folk": u.folk, "good": u.cargo, "x": u.x, "z": u.z})


static func step_boat(s: Sim, u: Ent) -> void:
	if u.task_isle == "": # only in a test
		return
	var c := s.carrier(u.side)
	var one := s.island(u.task_isle)
	var ours := one != null and one.owner == u.side and one.boat == u.id
	if u.task == "load":
		if ours:
			_load(s, u, one)
			return
		u.task = "home" # the island is lost: bring what is on board, and stay with the ship
	var port := IsleRoles.port_of(s, u.side)
	if u.dist_to(c) > AT_SHIP and (port == null or u.dist_xz(port.dock_at.x, port.dock_at.y) > AT_PORT):
		if u.path.is_empty() or u.repath < s.t:
			var to := Vector2(c.x, c.z)
			if port != null and to_port(port, u.x, u.z) < to_ship(c, u.x, u.z):
				to = port.dock_at
			GroundRules.route(s, u, to.x, to.y)
			u.repath = s.t + 3.0
		GroundRules.follow(s, u)
		return
	u.clear_path()
	if u.folk > 0.0:
		var walk := minf(HANDS * Sim.DT, u.folk)
		u.folk -= walk
		s.sides[u.side].men += walk
	var give := minf(HANDS * Sim.DT, u.load)
	if give > 0.0:
		u.load -= give
		var side := s.sides[u.side]
		side.set(u.cargo, side.get(u.cargo) + give)
	if u.load <= 0.001 and u.folk <= 0.001:
		u.load = 0.0
		u.folk = 0.0
		if ours:
			u.task = "load"
			GroundRules.route(s, u, one.dock_at.x, one.dock_at.y)
		else:
			s.leave(u)


## A port needs no boat: its goods and its people are in the common store at once. Its old boat ends its work at the dock.
static func step_port(s: Sim, one: Island) -> void:
	var side := s.sides[one.owner]
	side.set(one.res, side.get(one.res) + one.stock)
	side.men += one.folk
	one.stock = 0.0
	one.folk = 0.0
	one.boat_t = FIRST_BOAT
	var u := boat_of(s, one)
	if u == null or u.side != one.owner:
		one.boat = 0
	elif u.task == "load" and u.load <= 0.0 and u.dist_xz(one.dock_at.x, one.dock_at.y) <= AT_PORT:
		one.boat = 0
		s.leave(u)
	elif u.task == "load" and u.load > 0.0:
		u.task = "home"


# ---------- where a boat unloads ----------

static func to_ship(c: Ent, x: float, z: float) -> float:
	return maxf(0.0, c.dist_xz(x, z) - AT_SHIP)


static func to_port(port: Object, x: float, z: float) -> float:
	return maxf(0.0, Rules.dist(port.dock_at.x, port.dock_at.y, x, z) - AT_PORT)


## Metres from the dock of the island to the place where its boat unloads: the ship, or this port.
static func way(s: Object, one: Object, port: Object) -> float:
	var ship := to_ship(s.carrier(one.owner), one.dock_at.x, one.dock_at.y)
	return minf(ship, to_port(port, one.dock_at.x, one.dock_at.y)) if port != null and port != one else ship


## The port where the boat of this island unloads, or null = at the ship.
static func unloads_at(s: Object, one: Object) -> Object:
	var port := IsleRoles.port_of(s, one.owner)
	return port if port != null and port != one and way(s, one, port) < way(s, one, null) else null


static func _load(s: Sim, u: Ent, one: Island) -> void:
	if u.dist_xz(one.dock_at.x, one.dock_at.y) > AT_DOCK:
		if u.path.is_empty():
			GroundRules.route(s, u, one.dock_at.x, one.dock_at.y)
		GroundRules.follow(s, u)
		return
	u.clear_path()
	var room := _room(one.job)
	u.cargo = one.res
	var take := minf(minf(HANDS * Sim.DT, one.stock), room - u.load)
	one.stock -= take
	u.load += take
	u.folk += one.folk
	one.folk = 0.0
	u.wait += Sim.DT
	if u.load >= room - 0.01 or u.wait > WAIT and u.load + u.folk * 2.0 >= LEAST:
		u.wait = 0.0
		u.task = "home"


## What a boat can carry from an island with this job: a stronghold keeps half of the goods.
static func _room(job: String) -> float:
	return Rules.UNITS.barge.cap * IsleRoles.GOODS[job]


# ---------- trade ----------

## "" or the reason why this side cannot trade this good at its port now.
static func why_no_trade(s: Object, side: int, give: String) -> String:
	var port := IsleRoles.port_of(s, side)
	if port == null:
		return "You need a Port. Give this job to one of your islands."
	if s.siege(port, side):
		return "Enemies are at your Port. Drive them away first."
	if s.sides[side].trade_t > 0.0:
		return "The next trade is possible in %d s." % ceili(s.sides[side].trade_t)
	var gap: float = GIVE - s.sides[side].get(give)
	return "%d %s short." % [ceili(gap), NAMES[give]] if gap > 0.0 else ""


## The port gives half as much of another good. It helps when one good is too much and another one is missing.
static func trade(s: Object, side: int, give: String, want: String) -> String:
	if give == want or not give in NAMES or not want in NAMES:
		return "There is no such trade."
	var why := why_no_trade(s, side, give)
	if why != "":
		return why
	var me: Object = s.sides[side]
	me.set(give, me.get(give) - GIVE)
	me.set(want, me.get(want) + GET)
	me.trade_t = TRADE_TIME
	return ""


# ---------- for the Supplies list and the map ----------

## Seconds until the boat is at the ship with its load. From the dock too: then the loading counts.
static func arrives(s: Object, u: Ent) -> float:
	var speed: float = Rules.UNITS.barge.speed
	var port := IsleRoles.port_of(s, u.side)
	if u.task == "home":
		var gap := to_ship(s.carrier(u.side), u.x, u.z)
		return (minf(gap, to_port(port, u.x, u.z)) if port != null else gap) / speed
	var one: Object = s.island(u.task_isle)
	return (u.dist_xz(one.dock_at.x, one.dock_at.y) + way(s, one, port)) / speed + 4.0


## What the island gives each minute to the ship where it is now. The way of the boat there and back counts.
## job: as if the island had this job. port: as if the port were there. null = no port, -1 = as it is.
static func brings(s: Object, one: Object, job := "", port: Variant = -1) -> float:
	var most := IsleRoles.makes(s, one, job)
	if (job if job != "" else IsleRoles.active(s, one)) == "port": # the goods are in the store at once
		return most
	var room := _room(job if job != "" else one.job)
	var time: float = way(s, one, IsleRoles.port_of(s, one.owner) if port is int else port) * 2.0 / Rules.UNITS.barge.speed
	return minf(most, room / (time + room * 2.0 / HANDS) * 60.0)


## {"in": [{name, n, isle, pump, wait, boat, new, port}], "out": [{name, n}], "net": all together}. n: each minute.
## Only for an island: isle, pump, wait: goods at the dock, boat: {load, home, time} or null, new: seconds until the next boat, port: it is the port and needs no boat.
static func flow(s: Object, good: String) -> Dictionary:
	var out := {"in": [], "out": [], "net": 0.0}
	out["in"].append({"name": "People join the ship" if good == "men" else "Made on board", "n": ON_BOARD[good], "isle": ""})
	for i: Object in s.islands:
		if i.owner != 0 or i.res != good:
			continue
		var row := {"name": i.name, "n": 0.0, "isle": i.id, "pump": s.has_pump(i), "wait": i.stock, "boat": null, "new": i.boat_t, "port": IsleRoles.active(s, i) == "port"}
		var u := boat_of(s, i)
		if u != null:
			row.boat = {"load": u.load, "home": u.task == "home", "time": arrives(s, u)}
		if u != null or row.port:
			row.n = brings(s, i) if row.pump else 0.0
		out["in"].append(row)
	if good == "men":
		for i: Object in s.islands:
			var n := SiteRules.houses(i) if i.owner == 0 else 0
			if n > 0:
				var u := boat_of(s, i)
				var port := IsleRoles.active(s, i) == "port"
				out["in"].append({"name": "%s on %s" % ["House" if n == 1 else "%d houses" % n, i.name], "n": n * SiteRules.HOUSE_MEN if u != null or port else 0.0,
					"isle": i.id, "pump": true, "wait": i.folk, "boat": {"load": u.folk, "home": u.task == "home", "time": arrives(s, u)} if u != null else null, "new": i.boat_t, "port": port})
	var r: ShipRefit = s.sides[0].get("refit") # the test war of the UI has none
	if r != null:
		for id: String in r.slots:
			var one: Dictionary = r.slots[id]
			if one.state != "ok" or not one.on or one.stop != "" or RefitRules.in_work(s, id):
				continue
			if good == "steel" and one.item == "smelter":
				out["in"].append({"name": "Smelter", "n": RefitRules.SMELT * RefitRules.works(s, id), "isle": ""})
			if good == "fuel" and RefitRules.burns(s, id) > 0.0:
				out.out.append({"name": RefitRules.ITEMS[one.item].name, "n": RefitRules.burns(s, id)})
	for one: Dictionary in out["in"]:
		out.net += one.n
	for one: Dictionary in out.out:
		out.net -= one.n
	return out
