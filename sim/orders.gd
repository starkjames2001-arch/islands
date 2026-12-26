class_name Orders
extends RefCounted
## Orders for units, routes, and the two smart orders of the player: command() and build().

const COAST := 14.0 ## metres of water between a gunboat and the coast
const NO_UNIT := "Select a unit first."


# ---------- plain orders ----------

## Gives one order to all units of the list. add: after the orders that they already have.
static func give(s: Sim, list: Array, what: Dictionary, add := false) -> void:
	if s.squads != null:
		list = s.squads.took(list, what)
	var tanks := 0
	for i in list.size():
		var u: Ent = list[i]
		var o := what.duplicate()
		if o.t == "move" and list.size() > 1:
			_ring_place(o, tanks if u.type == "tank" else i)
		if u.type == "tank":
			tanks += 1
		var why := give_one(s, u, o, add)
		if why != "" and why != NO_UNIT:
			s.say(u.side, "", why, u, "warn")


## Spreads a group in rings around the point.
static func _ring_place(o: Dictionary, k: int) -> void:
	var ring := 0 if k == 0 else (1 if k < 7 else 2)
	o.x += cos(k * 2.4) * ring * 8.0
	o.z += sin(k * 2.4) * ring * 8.0


## Returns "" or the reason why this unit cannot do it.
static func give_one(s: Sim, u: Ent, o: Dictionary, add := false) -> String:
	if o.has("x"):
		o.x = clampf(o.x, 4.0, Rules.MAP_W - 4.0)
		o.z = clampf(o.z, 4.0, Rules.MAP_H - 4.0)
	if u.type == "barge": # it works alone
		return NO_UNIT
	if o.t == "attack":
		var e := s.ent(o.target)
		if u.base.dmg <= 0.0 or e == null or not Combat.can_hit(u, e):
			return NO_UNIT # the others of the group can still do it
	if o.t == "drop":
		var no_land := _to_land(s, o)
		if no_land != "":
			return no_land
	if u.aboard:
		_launch_with(s, u, o, add)
		return ""
	if add and _add_stop(u, o):
		return ""
	var why := FlightRules.trip_error(s, u, o)
	if why != "":
		return why
	if u.hand != null and u.type != "carrier":
		s.free_hand(u)
	u.helm = null
	u.next = []
	u.loop = []
	u.waits = false
	u.order = o
	u.clear_path()
	u.stuck = 0.0
	u.repair = false
	u.task = ""
	u.aim = 0
	u.back = u.flies and not u.deck and u.app == 2 # an aircraft that is over the deck lands first
	u.auto = false
	if o.t == "move" or o.t == "go":
		u.home = Vector2(o.x, o.z)
		GroundRules.route(s, u, o.x, o.z)
	elif o.t == "hold":
		u.home = Vector2(u.x, u.z)
	return ""


## A unit inside the carrier keeps the order, drives out, and then does it.
static func _launch_with(s: Sim, u: Ent, o: Dictionary, add: bool) -> void:
	var c := s.carrier(u.side)
	if o.t == "board" or o.t == "idle" or o.t == "hold":
		u.next = []
		if c.out.has(u) and c.bay.size() < CarrierRules.bay_size(s, c.side): # changed our mind: stay inside
			c.out.erase(u)
			c.bay.append(u)
		return
	if not add:
		u.next = []
	u.next.append(o)
	CarrierRules.send_out(c, u)


## A lifter puts a tank on land only. Near the coast, move the point to the land.
static func _to_land(s: Sim, o: Dictionary) -> String:
	var at: Island = null
	var deep := -INF
	for one in s.islands:
		var here := one.depth(o.x, o.z)
		if here > deep:
			deep = here
			at = one
	if deep >= 10.0:
		return ""
	if deep < -60.0:
		return "A lifter can put a tank on land only. Choose a place on an island."
	var p := at.coast_point(o.x, o.z, -12.0)
	o.x = p.x
	o.z = p.y
	return ""


# ---------- routes: next = the orders that follow, loop = the places of a patrol ----------

## Returns true when the order goes to the end of the route.
static func _add_stop(u: Ent, o: Dictionary) -> bool:
	if u.order.t == "idle" and u.next.is_empty() and not u.waits:
		return false
	u.next.append(o)
	if not u.loop.is_empty() and o.t == "move":
		u.loop.append({"t": "move", "x": o.x, "z": o.z})
	return true


## Starts the next order of the route when the last one is done.
static func step_route(s: Sim, u: Ent) -> void:
	if u.helm != null:
		u.next = []
		u.loop = []
		u.waits = false
		return
	if u.next.is_empty() and u.loop.is_empty() or u.waits or u.hand != null:
		return
	var o := u.order
	if u.flies:
		var near: bool = not u.deck and o.t == "move" and u.dist_xz(o.x, o.z) < 60.0
		if u.ph != "" or u.back or o.t != "idle" and not near:
			return
	elif o.t != "idle":
		return
	if u.next.is_empty():
		if u.loop.size() < 2 and o.t != "idle":
			return
		for stop: Dictionary in u.loop:
			u.next.append(stop.duplicate())
	var rest := u.next
	var loop := u.loop
	var n: Dictionary = rest.pop_front()
	if n.t == "wait":
		u.waits = true
		return
	s.order([u], n)
	u.next = rest
	u.loop = loop


static func can_route(u: Ent) -> bool:
	return u.kind == "unit" and u.side == 0 and u.type != "barge" and u.squad == ""


## Patrol on or off. Returns "" or the reason why not.
static func set_loop(u: Ent, on: bool) -> String:
	if not on:
		u.loop = []
		return ""
	var stops: Array = []
	for o: Dictionary in [u.order] + u.next:
		if o.t == "move":
			stops.append({"t": "move", "x": o.x, "z": o.z})
	if stops.is_empty():
		return "Send the unit first. Then it can patrol this way."
	if stops.size() < 2 and not u.deck and not u.aboard:
		stops.push_front({"t": "move", "x": u.x, "z": u.z})
	u.loop = stops
	return ""


## Does the route end with a wait?
static func waits_last(u: Ent) -> bool:
	return u.waits if u.next.is_empty() else u.next[-1].t == "wait"


static func set_wait(u: Ent, on: bool) -> void:
	if waits_last(u) == on:
		return
	if not on:
		if u.next.is_empty():
			u.waits = false
		else:
			u.next.pop_back()
	elif u.order.t == "idle" and u.next.is_empty():
		u.waits = true
		u.led = false
	else:
		u.next.append({"t": "wait"})


## All waiting units continue. Returns how many.
static func go(s: Sim, side := 0) -> int:
	var n := 0
	for u: Ent in s.own_units[side]:
		if u.waits:
			u.waits = false
			n += 1
	return n


# ---------- the one order of the player ----------

## Looks at what is under the pointer, and gives each unit the order that makes sense for it.
static func command(s: Sim, side: int, list: Array, x: float, z: float, target: Ent, add: bool) -> String:
	var mine: Array[Ent] = []
	for u: Ent in list:
		if u != null and u.side == side and u.hp > 0.0 and u.type != "robot":
			mine.append(u)
	if mine.is_empty():
		return NO_UNIT
	if target != null and target.hp <= 0.0:
		target = null
	if target != null:
		x = target.x
		z = target.z
	x = clampf(x, 4.0, Rules.MAP_W - 4.0)
	z = clampf(z, 4.0, Rules.MAP_H - 4.0)
	if target != null and target.side != side and target.kind != "building" and s.shielded(target):
		return MissileRules.SHIELD
	var raft := SwimRules.at_place(s, x, z) if side == 0 and target == null else {}
	if not raft.is_empty() and mine.any(func(u: Ent) -> bool: return SwimRules.REACH.has(u.type)):
		return SwimRules.command(s, mine, raft, add)
	var at := s.island_at(x, z, 12.0)
	var enemy_land := at != null and at.owner != side
	if _whole_squad(s, mine, target, at if enemy_land else null, x, z, add):
		return ""
	var done := 0
	var why := ""
	for i in mine.size():
		var u := mine[i]
		var plan := _plan(s, u, x, z, target, at if enemy_land else null, i if mine.size() > 1 else 0)
		var reason: String = plan.get("why", "")
		if reason == "":
			s.squads.took([u], plan)
			reason = give_one(s, u, plan, add)
		if reason == "":
			done += 1
			if enemy_land and plan.t == "attack" and _takes_islands(u): # first this target, then the island
				u.next.append(_plan_take(s, u, at, i))
		elif why == "":
			why = reason
	if done > 0:
		return ""
	return "These units cannot do that." if why == "" or why == NO_UNIT else why


static func _takes_islands(u: Ent) -> bool:
	return u.type == "tank" or u.type == "gunboat"


## A squad that is selected as a whole gets one order as a squad.
static func _whole_squad(s: Sim, mine: Array[Ent], target: Ent, take: Island, x: float, z: float, add: bool) -> bool:
	if add or mine[0].squad == "" or target != null and target == s.carrier(mine[0].side):
		return false
	for u in mine:
		if u.squad != mine[0].squad:
			return false
	var what := {"t": "move", "x": x, "z": z}
	if target != null and target.side != mine[0].side and take == null:
		what = {"t": "attack", "target": target.id}
	elif take != null:
		what = {"t": "attack", "target": 0, "island": take.id}
	if not s.squads.took(mine, what).is_empty():
		return false
	for u in mine:
		if u.aboard: # it follows the others
			CarrierRules.send_out(s.carrier(u.side), u)
	return true


## The order for one unit, or {why}: the reason why it cannot do anything there.
static func _plan(s: Sim, u: Ent, x: float, z: float, target: Ent, take: Island, k: int) -> Dictionary:
	if target != null:
		if target == s.carrier(u.side):
			if u == target:
				return {"why": "The ship is already here."}
			return {"t": "board"} if u.type != "barge" else {"why": "A supply boat has no gun. It works alone."}
		if target.side == u.side:
			if target.type == "barge" and u.type == "gunboat":
				return {"t": "escort", "island": target.task_isle}
			if u.type == "lifter" and target.type == "tank":
				return _plan_fetch(u, target)
			target = null
	match u.type:
		"carrier":
			return _plan_carrier(s, u, x, z, target, take)
		"scout":
			return _plan_scout(x, z, target, take, k)
		"striker":
			return _plan_striker(s, u, x, z, target, take)
		"lifter":
			return _plan_lifter(s, u, x, z, take)
		"barge":
			return {"why": "A supply boat has no gun. It works alone."}
	return _plan_ground(s, u, x, z, target, take, k)


static func _near(o: Dictionary, k: int) -> Dictionary:
	_ring_place(o, k)
	return o


static func _plan_ground(s: Sim, u: Ent, x: float, z: float, target: Ent, take: Island, k: int) -> Dictionary:
	if take != null and (target == null or target.kind == "building"):
		if u.kit == "robots" and u.bots < 1.0 and not u.aboard:
			return {"why": "This tank has no robots left. Send it back to the carrier for new ones."}
		if u.spec.hits & Ent.LAND == 0 and u.kit != "robots":
			return {"why": "Torpedoes hit ships only. Use other gunboats for an island."}
		# a tower under the pointer comes first
		if target != null and Combat.can_hit(u, target) and u.kit != "robots":
			if u.type == "tank" or take.depth(target.x, target.z) <= GroundRules.BOAT_REACH:
				return {"t": "attack", "target": target.id}
		return _plan_take(s, u, take, k)
	if target != null:
		if Combat.can_hit(u, target):
			return {"t": "attack", "target": target.id}
		if u.kit == "robots":
			return {"why": "This tank has robots and no gun. Send it to an island."}
		if u.kit == "torpedo":
			return {"why": "Torpedoes hit ships only."}
		return {"why": "This weapon cannot hit that target."}
	if u.type == "gunboat":
		var p := s.nav.water_point(x, z)
		return _near({"t": "move", "x": p.x, "z": p.y}, k)
	return _near({"t": "move", "x": x, "z": z}, k)


## Tanks go to the command building and destroy the gun towers. Gunboats do the same from the water.
static func _plan_take(s: Sim, u: Ent, take: Island, k: int) -> Dictionary:
	var c := s.carrier(u.side)
	var from_x := c.x if u.aboard else u.x
	var from_z := c.z if u.aboard else u.z
	if u.type == "gunboat":
		var angle := atan2(from_z - take.z, from_x - take.x) + (k % 3 - 1) * 0.3
		var coast := take.coast_point(take.x + cos(angle), take.z + sin(angle), COAST)
		var p := s.nav.water_point(coast.x, coast.y)
		return {"t": "take", "island": take.id, "x": p.x, "z": p.y}
	return {"t": "take", "island": take.id, "x": take.x + cos(k * 2.4) * 12.0, "z": take.z + sin(k * 2.4) * 12.0}


static func _plan_carrier(s: Sim, u: Ent, x: float, z: float, target: Ent, take: Island) -> Dictionary:
	if target != null and target.cls != Ent.AIR:
		return {"t": "attack", "target": target.id}
	if take != null: # stay outside the range of the gun towers
		var p := take.coast_point(u.x, u.z, 120.0)
		x = p.x
		z = p.y
	var free := s.nav_big.water_point(x, z)
	return {"t": "move", "x": free.x, "z": free.y}


## Scouts fly circles and look.
static func _plan_scout(x: float, z: float, target: Ent, take: Island, k: int) -> Dictionary:
	if take != null:
		return {"t": "move", "x": take.x, "z": take.z, "ring": take.r + 20.0 + k * 15.0}
	return {"t": "move", "x": x, "z": z, "ring": 110.0 if target != null else 42.0 + k * 12.0}


static func _plan_striker(s: Sim, u: Ent, x: float, z: float, target: Ent, take: Island) -> Dictionary:
	if target != null and Combat.can_hit(u, target):
		return {"t": "attack", "target": target.id}
	if target != null and take == null:
		return {"why": "Torpedoes hit ships only." if u.kit == "torpedo" else "Bombs cannot hit aircraft."}
	if take == null:
		return {"t": "move", "x": x, "z": z}
	if u.spec.hits & Ent.LAND == 0:
		return {"why": "Torpedoes hit ships only. Use rockets or bombs for an island."}
	var best: Ent = null
	var near := INF
	for b in take.buildings:
		if b.side == u.side or b.spec.dmg <= 0.0 or not b.known and u.side == 0:
			continue
		var gap := Rules.dist(b.x, b.z, x, z)
		if gap < near:
			near = gap
			best = b
	if best == null:
		return {"t": "move", "x": take.x, "z": take.z, "ring": take.r}
	return {"t": "attack", "target": best.id}


## A lifter brings a tank to an island. Over the water, or without a tank, it only flies there.
static func _plan_lifter(s: Sim, u: Ent, x: float, z: float, take: Island) -> Dictionary:
	if s.island_at(x, z, 12.0) == null:
		return {"t": "move", "x": x, "z": z}
	if u.slung == null and FlightRules.tank_for_lifter(s.carrier(u.side)) == null:
		return {"why": "The lifter needs a tank on board the carrier."}
	if take != null and take.dist_xz(x, z) < 20.0: # not on the roof of the command building
		x = take.x + cos(take.dock) * take.r * 0.45
		z = take.z + sin(take.dock) * take.r * 0.45
	return {"t": "drop", "x": x, "z": z}


static func _plan_fetch(u: Ent, tank: Ent) -> Dictionary:
	if u.slung != null:
		return {"why": "The lifter already has a tank."}
	return {"t": "fetch", "target": tank.id}


# ---------- buildings ----------

## Puts a building on the best free place of an island of this side.
## The reason why this side cannot build one more of this type here now, or "".
static func why_no_build(s: Sim, side: int, at: Island, type: String) -> String:
	if at == null or not Rules.BUILDINGS.has(type):
		return "Choose an island first."
	if at.owner != side:
		return "Take this island first."
	var why := SiteRules.full(at, type)
	if why != "":
		return why
	var foe := s.besieger(at, side)
	if foe != null:
		return too_near(foe)
	var d := Spec.of(type)
	if s.sides[side].steel < d.steel:
		return "You need %d Steel." % d.steel
	if s.sides[side].men < d.men:
		return "You need %d Manpower." % d.men
	return ""


## Who stops the work, and what helps against it.
static func too_near(foe: Ent) -> String:
	var help := "Send gunboats or attack planes" if foe.type == "gunboat" else "Send your tanks"
	return "You cannot build: an enemy %s is too near. %s." % [foe.spec.low_name, help]


## to: null = the best free place, or a Vector2 that the player chose. a: the direction it faces, or null = to the sea.
static func build(s: Sim, side: int, at: Island, type: String, to = null, a = null) -> String:
	var why := why_no_build(s, side, at, type)
	if why != "":
		return why
	var spot := []
	if to != null:
		spot = [to.x, to.y, SiteRules.facing(at, to.x, to.y) if a == null else a]
		why = SiteRules.why_not(at, type, spot[0], spot[1], spot[2])
		if why != "":
			return why
	else:
		var pad := best_pad(s, side, at, type) if type != "trench" and type != "house" else -1
		if pad >= 0:
			return "" if s.place(type, side, at, pad) != null else "You cannot build there."
		spot = SiteRules.best(at, type, threat_angle(s, side, at))
		if spot.is_empty():
			return "%s is full." % at.name
	return "" if s.place_at(type, side, at, spot[0], spot[1], spot[2]) != null else "You cannot build there."


## Guns stand on the side of the threat, with some space between them. Other buildings stand behind.
static func best_pad(s: Sim, side: int, at: Island, type: String) -> int:
	var gun: bool = type == "tower" or type == "flak"
	var angle := threat_angle(s, side, at)
	var best := -1
	var score := -INF
	for i in at.pads.size():
		if at.pads[i].b != 0:
			continue
		var facing := cos(atan2(at.pads[i].z - at.z, at.pads[i].x - at.x) - angle)
		var value := facing if gun else -facing
		if gun:
			for step: int in [1, 7]:
				var next := s.ent(at.pads[(i + step) % 8].b)
				if next != null and next.type == type:
					value -= 0.55
		if value > score + 0.001:
			score = value
			best = i
	return best


## Where the enemy comes from: its carrier if we see it, or its nearest island. Else the dock.
static func threat_angle(s: Sim, side: int, at: Island) -> float:
	var foe := s.carrier(1 - side)
	if s.seen(side, foe) and at.dist_to(foe) < 700.0:
		return atan2(foe.z - at.z, foe.x - at.x)
	var near := INF
	var angle := at.dock
	for one in s.islands:
		var held: bool = one.known == 1 if side == 0 else one.owner == 0
		var gap := at.dist_xz(one.x, one.z)
		if held and gap < near:
			near = gap
			angle = atan2(one.z - at.z, one.x - at.x)
	return angle


# ---------- the helm ----------

static func sail_to(s: Sim, x: float, z: float) -> String:
	var c := s.carrier(0)
	if c.sys.engine.out:
		return "The engines are broken. The crew repairs them."
	var free := s.nav_big.water_point(x, z)
	c.helm = null
	HandRules._sync(s, c)
	return give_one(s, c, {"t": "move", "x": free.x, "z": free.y})
