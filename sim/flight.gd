class_name FlightRules
extends RefCounted
## Aircraft: they live on the deck, take off, do their order, and come back alone for fuel and weapons.
## Places on the deck are in the coordinates of the ship, because the ship moves and turns.

const RADAR_FAR := 2.0 ## the radar kit sees ships and aircraft from further away
const RADAR_NEAR := 0.35 ## and all other things only from near
const DITCH := 60.0 ## seconds in the air without fuel
const HOVER_ALT := 4.0 ## a lifter that takes or drops a tank
const HOVER_TIME := 2.6
# the short deck of the player: straight up and down
const TOP_ALT := 34.0 ## a plane crosses the house at this height
const TOP_LIFTER := 40.0 ## over the mast
const RISE := 18.0 ## a lifter flies away when it is so far above the deck: higher than the cranes


## Where an aircraft wants to go in this step.
class Goal:
	var x := 0.0
	var z := 0.0
	var ring := 0.0 ## more than 0: fly circles of this size around the place
	var speed := 0.0
	var alt := Rules.CRUISE_ALT
	var done := false ## the aircraft has already moved in this step

	func at(to_x: float, to_z: float) -> void:
		x = to_x
		z = to_z


# ---------- sight ----------

static func sight_of(u: Ent, e: Ent) -> float:
	if u.kit != "radar":
		return u.sight
	return u.sight * (RADAR_FAR if e.cls != Ent.LAND else RADAR_NEAR)


static func sight_of_land(u: Ent) -> float:
	return u.sight * RADAR_NEAR if u.kit == "radar" else u.sight


# ---------- the deck ----------

## A place on the deck of c, in the world.
static func from_deck(c: Ent, lx: float, lz: float) -> PackedFloat64Array:
	var ca := cos(c.a)
	var sa := sin(c.a)
	return PackedFloat64Array([c.x + ca * lx - sa * lz, c.z + sa * lx + ca * lz])


## A place in the world, along and across the ship c.
static func to_local(c: Ent, x: float, z: float) -> PackedFloat64Array:
	var ca := cos(c.a)
	var sa := sin(c.a)
	return PackedFloat64Array([(x - c.x) * ca + (z - c.z) * sa, -(x - c.x) * sa + (z - c.z) * ca])


static func _put(c: Ent, u: Ent, lx: float, lz: float) -> void:
	var ca := cos(c.a)
	var sa := sin(c.a)
	u.lx = lx
	u.lz = lz
	u.x = c.x + ca * lx - sa * lz
	u.z = c.z + sa * lx + ca * lz


static func spot_place(side: int, i: int) -> Vector2:
	var deck := Rules.deck(side)
	return deck.spots[i] if i >= 0 and i < deck.spots.size() else deck.lift


## The first place on the deck that nobody uses. A lifter that comes home keeps its place free.
static func _free_spot(s: Sim, u: Ent) -> int:
	var used := {}
	for o: Ent in s.own_units[u.side]:
		if o != u and o.flies:
			used[o.spot if o.deck else o.spot_wait] = true
	var i := 0
	while used.has(i):
		i += 1
	return i


## The aircraft stands on the deck from now on. A tank under it goes into the bay.
static func to_deck(s: Sim, u: Ent) -> void:
	var c := s.carrier(u.side)
	var new_here := u.x == 0.0 and u.z == 0.0 or u.dist_to(c) < 1.0
	u.deck = true
	u.back = false
	u.ph = ""
	u.app = 0
	u.ride = 0
	u.lock = false
	u.clear_path()
	if u.slung != null:
		var tank := u.slung
		u.slung = null
		if c.bay.size() < CarrierRules.bay_size(s, u.side):
			CarrierRules.stow(c, tank)
			CrewRules.unit_back(s, tank)
			s.emit("aboard", {"side": u.side, "unit": tank.type})
		else:
			tank.aboard = true
			c.out.append(tank)
	u.spot = u.spot_wait if u.spot_wait >= 0 else _free_spot(s, u)
	u.spot_wait = -1
	if new_here:
		var place := spot_place(u.side, u.spot)
		u.a = c.a
		u.ta = c.a
		_put(c, u, place.x, place.y)
		u.alt = Rules.deck(u.side).alt
		u.snapshot()
	else:
		join_ship(c, u)
	u.la = Rules.turn_diff(c.a, u.a)


## From now on lx, lz is its place. Also for the step before, so that the picture does not jump.
static func join_ship(c: Ent, u: Ent) -> void:
	var local := to_local(c, u.x, u.z)
	u.lx = local[0]
	u.lz = local[1]
	var was := to_local(c, u.px, u.pz)
	u.plx = was[0]
	u.plz = was[1]
	u.pla = Rules.turn_diff(c.a, u.pa)
	u.la = Rules.turn_diff(c.a, u.a)


## Rolls over the deck. Returns true at the end.
static func _taxi(c: Ent, u: Ent, tx: float, tz: float, speed: float) -> bool:
	var dx := tx - u.lx
	var dz := tz - u.lz
	var gap := sqrt(dx * dx + dz * dz)
	var way := speed * Sim.DT
	var k := minf(1.0, way / (gap if gap > 0.0 else 1.0))
	_put(c, u, u.lx + dx * k, u.lz + dz * k)
	if gap > 1.0:
		u.a = Rules.turn_to(u.a, c.a + atan2(dz, dx), 4.0 * Sim.DT)
	return gap <= way


## On the short deck the aircraft stand in a row, so they roll straight out to the runway, along it, and straight in.
static func _roll(c: Ent, u: Ent, to: Vector2, speed: float) -> bool:
	var deck := Rules.deck(c.side)
	var lane: float = deck.lane
	if not deck.short or absf(u.lx - to.x) < 0.6:
		return _taxi(c, u, to.x, to.y, speed)
	if absf(u.lz - lane) > 0.3:
		_taxi(c, u, u.lx, lane, speed * 0.75)
		return false
	return _taxi(c, u, to.x, lane, speed) and absf(to.y - lane) < 0.3


## One aircraft at a time on the runway. A lifter goes straight up.
static func _take_off(s: Sim, u: Ent) -> void:
	var c := s.carrier(u.side)
	if not u.plane:
		u.deck = false
		u.live = false
		u.below = false
		u.sp = 0.0
		if Rules.deck(u.side).short:
			u.ride = 1
			u.lock = true
		s.version += 1
		s.emit("takeoff", {"id": u.id, "side": u.side})
		return
	if _runway_busy(s, c, u):
		return
	c.busy = u.id
	u.ph = "taxi"
	u.lock = true
	u.app = 0
	u.below = false
	u.by_hand = u.hand != null
	var deck := Rules.deck(u.side)
	if u.spot >= deck.spots.size():
		_put(c, u, deck.lift.x, deck.lift.y)


static func _runway_busy(s: Sim, c: Ent, u: Ent) -> bool:
	var o := s.ent(c.busy) if c.busy != 0 else null
	return o != null and o != u and (o.ph != "" or not o.deck and o.app == 2)


static func _leave_runway(c: Ent, u: Ent) -> void:
	if c.busy == u.id:
		c.busy = 0


static func _step_deck(s: Sim, u: Ent) -> void:
	var c := s.carrier(u.side)
	if u.live: # Sim.frame() turned it with the ship
		u.a = c.a + u.la
	match u.ph:
		"taxi":
			_deck_taxi(c, u)
		"turn":
			_deck_turn(s, c, u)
		"run":
			_deck_run(s, c, u)
		"stop":
			_deck_stop(c, u)
		"park":
			_deck_park(c, u)
		_:
			_deck_wait(s, c, u)
	u.ta = u.a
	u.la = Rules.turn_diff(c.a, u.a)
	if u.deck:
		_climb_to(u, Rules.deck(u.side).alt, 8.0)


static func _stays_home(u: Ent) -> bool:
	return u.order.t == "idle" or u.order.t == "hold" or u.order.t == "board"


static func _deck_taxi(c: Ent, u: Ent) -> void:
	if not u.by_hand and (c.hold or _stays_home(u) or u.ammo < u.spec.ammo - 0.01):
		u.ph = "park"
	elif _roll(c, u, _runway(c), 30.0):
		u.ph = "turn"


## The start of the runway.
static func _runway(c: Ent) -> Vector2:
	var deck := Rules.deck(c.side)
	return Vector2(deck.start, deck.lane)


static func _deck_turn(s: Sim, c: Ent, u: Ent) -> void:
	var from := _runway(c)
	_put(c, u, from.x, from.y)
	u.a = Rules.turn_to(u.a, c.a, 5.0 * Sim.DT)
	if absf(Rules.turn_diff(c.a, u.a)) < 0.05:
		u.ph = "run"
		u.run = 0.0
		s.emit("run", {"id": u.id, "side": u.side})
		radio(s, u.side, "run", "Deck: %s, you may go." % u.base.low_name, 90.0)


static func _deck_run(s: Sim, c: Ent, u: Ent) -> void:
	u.run += 24.0 * Sim.DT
	var deck := Rules.deck(c.side)
	_put(c, u, u.lx + u.run * Sim.DT, deck.lane)
	u.a = c.a
	u.v = u.run
	if u.lx <= deck.end:
		return
	u.deck = false
	u.live = false
	u.ph = ""
	u.lock = false
	u.back = false
	u.sp = u.run
	c.busy = 0
	s.version += 1
	s.emit("takeoff", {"id": u.id, "side": u.side})


static func _deck_stop(c: Ent, u: Ent) -> void:
	u.run = maxf(8.0, u.run - 34.0 * Sim.DT)
	_put(c, u, u.lx + u.run * Sim.DT, u.lz + (Rules.deck(c.side).lane - u.lz) * 0.15)
	u.a = c.a
	if u.run <= 8.0:
		u.ph = "park"


static func _deck_park(c: Ent, u: Ent) -> void:
	var place := spot_place(u.side, u.spot)
	if _roll(c, u, place, 20.0 if Rules.deck(c.side).short else 16.0):
		u.ph = ""
		u.lock = false
		_leave_runway(c, u)
	elif absf(u.lz - Rules.deck(c.side).lane) > 5.0:
		_leave_runway(c, u)


## It stands at its place: fuel, weapons and repair. Then it goes when it has an order.
static func _deck_wait(s: Sim, c: Ent, u: Ent) -> void:
	var d := u.spec
	var place := spot_place(u.side, u.spot)
	_put(c, u, place.x, place.y)
	u.a = Rules.turn_to(u.a, c.a, 2.0 * Sim.DT)
	var spots: int = Rules.deck(u.side).spots.size()
	u.below = u.spot >= spots
	if u.below: # a free place on the deck: come up
		var i := _free_spot(s, u)
		if i < spots:
			u.spot = i
			u.below = false
			u.lock = true
			u.ph = "park"
			return
	var tanks: int = c.ship.get("air", 0)
	if (tanks == 1) != u.more_air or (tanks == 2) != u.most_air:
		u.more_air = tanks == 1
		u.most_air = tanks == 2
		u.refresh_spec()
		d = u.spec
	var dt: float = Sim.DT * CrewRules.deck_rate(s, u) * c.ship.get("planes", 1.0)
	u.hp = minf(u.hp_max, u.hp + 7.0 * dt)
	u.air = minf(d.air, u.air + 8.0 * dt)
	if d.ammo > 0.0:
		u.ammo = minf(d.ammo, u.ammo + 0.11 * d.ammo * dt)
	if u.hand != null:
		if u.hand.get("gas", 0.0) > 0.0 and u.air > d.air * 0.5 and (d.ammo <= 0.0 or u.ammo >= 1.0) and CrewRules.pilot_in(s, u):
			_take_off(s, u)
		return
	if _stays_home(u):
		_protect_ship(s, c, u)
		return
	var o := u.order
	if (o.t == "attack" or o.t == "fetch") and s.ent(o.target) == null:
		u.order = {"t": "idle"}
		return
	if u.air < d.air * 0.95 or u.ammo < d.ammo - 0.01 or u.hp < u.hp_max * 0.6:
		return
	var why := trip_error(s, u, o)
	if why != "":
		s.say(u.side, "", why, c, "warn")
		u.order = {"t": "idle"}
		return
	if not _may_fly(s, u, c) or not CrewRules.pilot_in(s, u):
		return
	if o.t == "drop" and u.slung == null and not _hang_tank(s, c, u):
		return
	_take_off(s, u)


## Attack planes protect the carrier alone.
static func _protect_ship(s: Sim, c: Ent, u: Ent) -> void:
	if c.hold or u.spec.dmg <= 0.0 or u.ammo < u.spec.ammo or u.hp <= u.hp_max * 0.7:
		return
	var e := Combat.find_target(s, u, 230.0, c)
	if e != null and e.type != "scout":
		u.order = {"t": "attack", "target": e.id}
		u.auto = true


## Takes a tank from the bay for the lifter. A tank with robots goes first.
static func _hang_tank(s: Sim, c: Ent, u: Ent) -> bool:
	var tank := tank_for_lifter(c)
	if tank == null:
		s.say(u.side, "", "The lifter needs a tank or soldiers on board the carrier.", c, "warn")
		u.order = {"t": "idle"}
		return false
	c.bay.erase(tank)
	u.slung = tank
	return true


static func tank_for_lifter(c: Ent) -> Ent:
	for tank in c.bay:
		if tank.kit == "robots" and tank.bots >= 1.0:
			return tank
	for tank in c.bay:
		if tank.type == "tank":
			return tank
	for team in c.bay:
		if team.type == "soldiers":
			return team
	return null


# ---------- in the air ----------

static func step(s: Sim, u: Ent) -> void:
	if u.deck:
		_step_deck(s, u)
		return
	var c := s.carrier(u.side)
	u.air -= Sim.DT
	if u.ride != 0:
		_step_ride(s, c, u)
		return
	if _check_fuel(s, u, c):
		return
	if u.hand != null and not u.lock and u.air > 0.0:
		u.back = false
		u.order = {"t": "move", "x": u.x, "z": u.z} # the place where it stays when the player leaves
		HandRules.step_air(s, u)
		return
	if u.hand != null:
		HandRules.let_go(u)
	if not u.back:
		u.lock = false
	_decide_to_return(s, u, c)
	var goal := Goal.new()
	goal.speed = u.spec.speed
	goal.at(c.x, c.z)
	if u.back:
		if u.plane:
			_land_plane(s, u, c, goal)
		else:
			_land_lifter(s, u, c, goal)
	else:
		match u.order.t:
			"attack", "guard":
				_attack(s, u, c, goal)
			"patrol":
				_patrol(s, u, goal)
			"drop", "fetch":
				_lift(s, u, goal)
			_:
				goal.at(u.order.get("x", u.home.x), u.order.get("z", u.home.y))
				goal.ring = u.order.get("ring", 42.0)
	if not goal.done:
		_steer(s, u, goal)


## Fuel, weapons, damage or no work: fly home. A new order can call it back.
static func _decide_to_return(s: Sim, u: Ent, c: Ent) -> void:
	var o := u.order
	var need := home_time(u, c) + 10.0
	var short := _short_trip(s, u, c)
	var no_tank: bool = o.t == "drop" and u.slung == null
	var free: bool = o.t == "board" or o.t == "idle" or no_tank
	var empty := u.spec.ammo > 0.0 and u.ammo < 1.0
	var hurt := u.hp < u.hp_max * 0.3
	if not u.back:
		var low_fuel: bool = u.air < need and not (u.slung != null and o.t == "drop") or u.air < 0.0
		if short or low_fuel or empty or hurt or free:
			u.back = true
			u.app = 0
			if o.t == "move":
				u.order = {"t": "idle"}
	if u.back and not free and not short and u.app < 2 and u.air > need + 12.0 and not hurt and not empty:
		u.back = false
		u.lock = false


static func _steer(s: Sim, u: Ent, goal: Goal) -> void:
	var dx := goal.x - u.x
	var dz := goal.z - u.z
	var want := atan2(dz, dx)
	var gap := sqrt(dx * dx + dz * dz)
	if goal.ring > 0.0 and gap < goal.ring * 1.3:
		want += PI / 2.0 * minf(1.0, (goal.ring * 1.3 - gap) / (goal.ring * 0.5) + 0.3)
	if u.pass_t < s.t or u.back:
		u.a = Rules.turn_to(u.a, want, u.spec.turn * (1.5 if u.app == 2 else 1.0) * Sim.DT)
	u.ta = u.a
	u.sp += clampf(goal.speed - u.sp, -30.0 * Sim.DT, 22.0 * Sim.DT)
	u.v = u.sp
	var way := want if not u.plane and gap < 30.0 else u.a # a lifter can move to all sides
	u.x += cos(way) * u.sp * Sim.DT
	u.z += sin(way) * u.sp * Sim.DT
	_climb_to(u, goal.alt, 20.0 if u.app == 2 else 14.0)


## Soft change of the height.
static func _climb_to(u: Ent, alt: float, fastest: float) -> void:
	var gain := 4.0 if u.app == 2 or u.deck else 1.5
	var want := clampf((alt - u.alt) * gain, -fastest, minf(fastest, 11.0))
	u.climb = move_toward(u.climb, want, 40.0 * Sim.DT)
	u.alt += u.climb * Sim.DT


# ---------- landing ----------

## A lifter flies to its place on the deck and goes down there.
static func _land_lifter(s: Sim, u: Ent, c: Ent, goal: Goal) -> void:
	if u.spot_wait < 0:
		u.spot_wait = _free_spot(s, u)
	var place := spot_place(u.side, u.spot_wait)
	var p := from_deck(c, place.x, place.y)
	var gap := u.dist_xz(p[0], p[1])
	goal.at(p[0], p[1])
	goal.speed = minf(u.spec.speed, maxf(5.0, gap * 0.9) + absf(c.sp))
	if Rules.deck(c.side).short:
		if gap < 130.0:
			goal.alt = TOP_LIFTER
		if gap < 16.0 and u.alt > TOP_LIFTER - 3.0:
			_begin_ride(c, u)
			_step_ride(s, c, u)
			goal.done = true
		return
	if gap < 90.0:
		goal.alt = Rules.deck(c.side).alt + clampf((gap - 4.0) * 0.45, 0.0, 14.0)
	if gap < 1.2:
		to_deck(s, u)
		s.emit("landed", {"id": u.id, "side": u.side})
		goal.done = true


## From here it moves with the ship.
static func _begin_ride(c: Ent, u: Ent) -> void:
	join_ship(c, u)
	u.ride = 1
	u.lock = true
	u.live = false
	u.run = u.sp * cos(u.la) - c.sp


## The short deck: a lifter goes straight up. All aircraft stop over their place, and then go straight down.
static func _step_ride(s: Sim, c: Ent, u: Ent) -> void:
	var deck := Rules.deck(c.side)
	if u.live:
		u.a = c.a + u.la
	if not u.back: # up
		_put(c, u, u.lx, u.lz)
		u.a = c.a + u.la
		u.ta = u.a
		u.v = absf(c.sp)
		_climb_to(u, deck.alt + RISE + 6.0, 14.0)
		if u.alt > deck.alt + RISE:
			u.ride = 0
			u.lock = false
			u.live = false
			u.sp = maxf(0.0, c.sp)
		return
	var place := Vector2(deck.touch, deck.lane) if u.plane else spot_place(u.side, u.spot_wait)
	var gap := place.x - u.lx
	var off := place.y - u.lz
	u.run = move_toward(u.run, clampf(gap * 1.2, -16.0, 45.0), 32.0 * Sim.DT)
	_put(c, u, u.lx + u.run * Sim.DT, u.lz + clampf(off * 1.6, -14.0, 14.0) * Sim.DT)
	u.a = Rules.turn_to(u.a, c.a, u.spec.turn * Sim.DT)
	u.ta = u.a
	u.la = Rules.turn_diff(c.a, u.a)
	u.v = absf(u.run + c.sp)
	u.sp = u.v
	var near := absf(gap) < (9.0 if u.plane else 1.0) and absf(off) < 1.0
	_climb_to(u, deck.alt if near else minf(u.alt, TOP_ALT) if u.plane else TOP_LIFTER, 13.0)
	if u.alt > deck.alt + 0.2 or absf(gap) > 0.8 or absf(off) > 0.3:
		return
	to_deck(s, u)
	s.emit("landed", {"id": u.id, "side": u.side})
	if u.plane:
		u.ph = "park"
		u.run = 0.0
		u.lock = true
		u.tries = 0
		u.tried = false
		u.miss = 0.0
		c.busy = u.id
		radio(s, u.side, "landed", "Deck: %s is down." % u.base.low_name, 90.0)


## Fly to a point behind the ship, then straight to the deck.
static func _land_plane(s: Sim, u: Ent, c: Ent, goal: Goal) -> void:
	u.app_t += Sim.DT
	if u.app == 0:
		u.app = 1
		u.app_t = 0.0
	if u.app == 1:
		_wait_behind(s, u, c, goal)
	if u.app == 2:
		_final_approach(s, u, c, goal)


static func _wait_behind(s: Sim, u: Ent, c: Ent, goal: Goal) -> void:
	var p := from_deck(c, -185.0, Rules.deck(c.side).lane)
	var gap := u.dist_xz(p[0], p[1])
	goal.at(p[0], p[1])
	if u.miss > s.t: # after a failed landing: around the ship
		var q := from_deck(c, 150.0, -45.0)
		goal.at(q[0], q[1])
		u.app_t = 0.0
		return
	if _runway_busy(s, c, u) or not _may_land(s, u, p):
		goal.ring = 45.0
		return
	var off := absf(Rules.turn_diff(u.a, atan2(p[1] - u.z, p[0] - u.x)))
	if gap < 30.0 or gap < 70.0 and off > 1.2 and u.app_t > 6.0:
		u.app = 2
		u.app_t = 0.0
		u.lock = true
		c.busy = u.id


static func _final_approach(s: Sim, u: Ent, c: Ent, goal: Goal) -> void:
	var deck := Rules.deck(c.side)
	var p := from_deck(c, -40.0, deck.lane)
	var gap := u.dist_xz(p[0], p[1])
	var local := to_local(c, u.x, u.z)
	var along := local[0]
	var across := local[1]
	var aim := from_deck(c, minf(-40.0, along + 45.0), deck.lane)
	goal.at(aim[0], aim[1])
	goal.speed = 40.0
	goal.alt = TOP_ALT if deck.short else deck.alt + maxf(0.0, u.dist_to(c) - 58.0) * 0.17
	if _go_around(s, u, c, gap):
		goal.done = true
		return
	if deck.short:
		if along > -66.0 and along < -20.0 and absf(across - deck.lane) < 12.0 and absf(Rules.turn_diff(u.a, c.a)) < 0.6 and u.alt > TOP_ALT - 4.0:
			_begin_ride(c, u)
			_step_ride(s, c, u)
			goal.done = true
			return
	elif gap < 9.0 or along > -44.0 and along < -20.0 and absf(across - deck.lane) < 8.0:
		to_deck(s, u)
		_put(c, u, maxf(-44.0, along) + 40.0 * Sim.DT, across)
		u.ph = "stop"
		u.run = 40.0
		u.lock = true
		u.tries = 0
		u.tried = false
		u.miss = 0.0
		c.busy = u.id
		goal.done = true
		s.emit("landed", {"id": u.id, "side": u.side})
		radio(s, u.side, "landed", "Deck: %s is down." % u.base.low_name, 90.0)
		return
	if along > -20.0 or u.app_t > 14.0:
		u.app = 1
		u.app_t = 0.0
		_leave_runway(c, u)


## In a storm a landing sometimes needs a second try. Never a third one, and never with little fuel.
static func _go_around(s: Sim, u: Ent, c: Ent, gap: float) -> bool:
	if u.tried or gap > 34.0:
		if gap > 60.0:
			u.tried = false
		return false
	u.tried = true
	var wind := gust(s)
	if wind <= 0.0 or u.tries > 0 or u.air < 14.0 or s.rnd() > 0.45 * wind:
		return false
	u.tries = 1
	u.app = 1
	u.app_t = 0.0
	u.miss = s.t + 4.0
	_leave_runway(c, u)
	s.emit("goaround", {"id": u.id, "side": u.side})
	radio(s, u.side, "wind", "Deck: the wind is too strong. The %s tries again." % u.base.low_name, 20.0, true)
	return true


## 0 = calm enough, 1 = a full storm.
static func gust(s: Sim) -> float:
	return clampf((s.weather().wind - 0.7) / 0.3, 0.0, 1.0)


# ---------- work in the air ----------

static func _attack(s: Sim, u: Ent, c: Ent, goal: Goal) -> void:
	var e: Ent = null
	if u.order.t == "attack":
		e = s.ent(u.order.target)
		if e == null or e.side == u.side or s.shielded(e) or e.deck:
			u.order = {"t": "idle"}
			goal.done = true
			_climb_to(u, goal.alt, 14.0)
			_coast(u)
			return
	else:
		e = _guard_target(s, u, c)
	if e == null:
		goal.ring = 85.0
		return
	goal.at(e.x, e.z)
	var gap := u.dist_to(e)
	u.aim = e.id
	u.ta = u.a
	if gap - e.r < u.spec.range and u.cd <= 0.0 and absf(Rules.turn_diff(u.a, u.bearing(e))) < 0.45:
		Combat.fire(s, u, e)
		u.ammo -= 1.0
	if gap < 20.0:
		u.pass_t = s.t + 1.3


## In the step where an order ends, the aircraft flies on straight.
static func _coast(u: Ent) -> void:
	u.v = u.sp
	u.x += cos(u.a) * u.sp * Sim.DT
	u.z += sin(u.a) * u.sp * Sim.DT


static func _guard_target(s: Sim, u: Ent, c: Ent) -> Ent:
	var e := s.ent(u.mark) if u.mark != 0 else null
	if e != null and e.dist_to(c) <= 420.0 and Combat.can_hit(u, e) and not e.deck and not s.shielded(e):
		return e
	e = null
	if s.rnd() < 0.2:
		var found := Combat.find_target(s, u, 340.0, c)
		if found != null and found.type != "scout":
			e = found
	u.mark = e.id if e != null else 0
	return e


## Flies from island to island. The one that nobody saw for the longest time comes first.
static func _patrol(s: Sim, u: Ent, goal: Goal) -> void:
	var at := s.island(u.visit) if u.visit != "" else null
	if at == null or at.dist_to(u) < at.r * 0.7:
		if at != null:
			at.visited[u.side] = s.t
		var best: Island = null
		var score := INF
		for one in s.islands:
			var value := one.visited[u.side] + one.dist_to(u) * 0.12
			if one != at and value < score:
				score = value
				best = one
		at = best
		u.visit = at.id
	goal.at(at.x, at.z)


## The lifter brings a tank to a place, or takes one from there.
static func _lift(s: Sim, u: Ent, goal: Goal) -> void:
	var fetch: bool = u.order.t == "fetch"
	var tank := s.ent(u.order.target) if fetch else null
	if fetch and (tank == null or tank.side != u.side or u.slung != null):
		u.order = {"t": "idle"}
		goal.done = true
		_coast(u)
		return
	if fetch:
		goal.at(tank.x, tank.z)
	else:
		goal.at(u.order.x, u.order.z)
	var gap := u.dist_xz(goal.x, goal.z)
	goal.speed = minf(u.spec.speed, maxf(3.0, gap * 0.8) + (tank.v if fetch else 0.0))
	if gap < 60.0: # go down on the way
		goal.alt = HOVER_ALT + clampf((gap - 8.0) * 0.6, 0.0, 30.0)
	u.low = u.low + Sim.DT if gap < 14.0 else 0.0
	if u.low <= HOVER_TIME or not fetch and s.island_at(u.x, u.z, -3.0) == null:
		return
	if fetch:
		if tank.lands():
			pick_up(s, u, tank)
	else:
		put_down(s, u)
	u.low = 0.0
	u.order = {"t": "idle"}
	goal.done = true
	_coast(u)


static func pick_up(s: Sim, u: Ent, tank: Ent) -> void:
	HandRules.let_go(tank)
	s.leave(tank)
	tank.next = []
	tank.led = false
	tank.repair = false
	tank.order = {"t": "idle"}
	tank.clear_path()
	tank.aim = 0
	u.slung = tank


static func put_down(s: Sim, u: Ent) -> void:
	var tank := u.slung
	u.slung = null
	if tank == null:
		return
	tank.x = u.x
	tank.z = u.z
	tank.a = u.a
	tank.ta = u.a
	tank.clear_path()
	tank.stand_down()
	tank.snapshot()
	tank.aboard = false
	s.join(tank)
	s.emit("dropped", {"id": tank.id, "side": u.side})


# ---------- fuel ----------

## Seconds to the carrier, also when it sails away.
static func home_time(u: Ent, c: Ent) -> float:
	var gap := u.dist_to(c)
	var away := 0.0
	if gap > 1.0:
		away = maxf(0.0, (cos(c.a) * (c.x - u.x) + sin(c.a) * (c.z - u.z)) / gap * c.sp)
	return gap / (u.spec.speed - away)


## Metres to a place, with enough fuel for the way back.
static func reach(d: Spec) -> float:
	return floorf((d.air * 0.95 - 26.0) / 2.0 * d.speed / 50.0) * 50.0


## Too far, also with full fuel? Returns the reason in words, or "".
static func trip_error(s: Sim, u: Ent, o: Dictionary) -> String:
	if not u.flies or not o.t in ["drop", "fetch", "attack"]:
		return ""
	var c := s.carrier(u.side)
	var gap := 0.0
	if o.t == "drop":
		gap = c.dist_xz(o.x, o.z)
	else:
		var e := s.ent(o.target)
		if e == null:
			return ""
		gap = c.dist_to(e)
	var far := reach(u.spec)
	if gap <= far:
		return ""
	return "Too far for the %s: %d m. It can fly %d m and come back. Sail nearer." % [u.base.low_name, roundi(gap / 10.0) * 10, int(far)]


## A lifter on its way turns back when the fuel is not enough for the way there and the way home.
static func _short_trip(s: Sim, u: Ent, c: Ent) -> bool:
	if u.plane:
		return false
	var o := u.order
	var place := PackedFloat64Array()
	if o.t == "drop" and u.slung != null:
		place = PackedFloat64Array([o.x, o.z])
	elif o.t == "fetch" and s.ent(o.target) != null:
		place = PackedFloat64Array([s.ent(o.target).x, s.ent(o.target).z])
	else:
		return false
	var speed := u.spec.speed
	var need := u.dist_xz(place[0], place[1]) / speed + 7.0 + c.dist_xz(place[0], place[1]) / speed + 9.0
	var short := u.air < need
	if short and not u.back:
		radio(s, u.side, "short", "The lifter needs more fuel for this trip. It comes back first.", 20.0, true)
	return short


## Returns true when the aircraft is lost.
static func _check_fuel(s: Sim, u: Ent, c: Ent) -> bool:
	var name := u.base.low_name
	if u.hand != null and not u.lock:
		var left := u.air - home_time(u, c) - 10.0
		if left < 0.0:
			HandRules.let_go(u)
			u.order = {"t": "idle"}
			u.back = true
			u.app = 0
			radio(s, u.side, "hand", "Low fuel. The %s flies home alone." % name, 5.0, true)
		elif left < 12.0:
			radio(s, u.side, "turn", "Fly home now. The %s has fuel for the way back only." % name, 25.0, true)
	if u.air < 0.0 and u.air + Sim.DT >= 0.0:
		var text := "The %s has no fuel left. It lands first, or it falls into the sea in %d seconds." % [name, DITCH]
		radio(s, u.side, "dry%d" % u.id, text, 5.0, true)
	if u.air > -DITCH or u.app == 2:
		return false
	s.say(u.side, "", "The %s fell into the sea. It had no fuel." % name, u, "warn")
	Combat.kill(s, u)
	return true


# ---------- traffic: landings go before take-offs, and the aircraft with the least fuel lands first ----------

static func landers(s: Sim, c: Ent) -> Array[Ent]:
	var p := from_deck(c, -185.0, Rules.deck(c.side).lane)
	var out: Array[Ent] = []
	for o: Ent in s.own_units[c.side]:
		if o.plane and not o.deck and o.back and (o.app == 2 or o.app == 1 and o.dist_xz(p[0], p[1]) < 190.0):
			out.append(o)
	return out


static func _may_fly(s: Sim, u: Ent, c: Ent) -> bool:
	return not c.hold and (not u.plane or landers(s, c).is_empty())


static func _may_land(s: Sim, u: Ent, p: PackedFloat64Array) -> bool:
	if u.air < 0.0 or u.app_t > 40.0:
		return true
	for o: Ent in s.own_units[u.side]:
		if o == u or not o.plane or not o.back or o.deck or o.app != 1 or o.miss > s.t:
			continue
		if o.air < u.air - 5.0 and o.dist_xz(p[0], p[1]) < 110.0:
			return false
	return true


## Scouts look for islands, attack planes guard the ship. Lifters need a place. Returns how many start.
static func launch_all(s: Sim, side := 0) -> int:
	var n := 0
	s.carrier(side).hold = false
	for u: Ent in s.own_units[side].duplicate():
		if u.deck and u.plane and u.order.t == "idle" and not u.waits and u.next.is_empty():
			s.order([u], {"t": "patrol" if u.type == "scout" else "guard"})
			n += 1
	return n


## Nothing takes off. Aircraft can still land.
static func set_hold(s: Sim, on: bool, side := 0) -> void:
	s.carrier(side).hold = on
	if not on:
		return
	for u: Ent in s.own_units[side]:
		if u.deck and u.auto and u.ph == "":
			u.order = {"t": "idle"}
			u.auto = false


## Short lines of the deck crew. The same line comes only after a pause, and news without danger has one pause for all.
static func radio(s: Sim, side: int, key: String, text: String, gap := 45.0, warn := false) -> void:
	if side != 0:
		return
	var said := s.carrier(0).radio
	if said.get(key, -999.0) + gap > s.t or not warn and said.get("all", -999.0) + 15.0 > s.t:
		return
	said[key] = s.t
	if not warn:
		said["all"] = s.t
	for old: String in said.keys():
		if said[old] < s.t - 200.0:
			said.erase(old)
	s.say(0, "Deck", text, null, "warn" if warn else "info")


static func deck_radio(s: Sim) -> void:
	if s.ticks() % 10 != 0:
		return
	var list := landers(s, s.carrier(0))
	var waiting := list.filter(func(u: Ent) -> bool: return u.app == 1).size()
	if waiting > 1:
		radio(s, 0, "ring", "Deck: %d aircraft wait to land. Take-offs wait." % waiting, 90.0)
	elif not list.is_empty() and gust(s) > 0.5:
		radio(s, 0, "storm", "Deck: strong wind. A landing can need a second try.", 120.0)


## What the aircraft does now, in 1 to 4 words, for the unit cards.
static func words(s: Sim, u: Ent) -> String:
	if u.deck:
		if u.ph == "taxi" or u.ph == "turn" or u.ph == "run":
			return "Taking off"
		if u.ph != "":
			return "Landing"
		if u.waits:
			return "Waits for go"
		if u.air < u.spec.air * 0.95:
			return "Taking fuel"
		if u.ammo < u.spec.ammo - 0.01:
			return "Loading weapons"
		if _stays_home(u):
			return "Below deck" if u.below else "Ready on deck"
		return "Take-offs on hold" if s.carrier(u.side).hold else "Waits for the runway"
	if u.air < 0.0:
		return "No fuel left"
	if u.back:
		return "Landing" if u.app == 2 else "Flying home"
	match u.order.t:
		"attack":
			return "Attacking"
		"guard":
			return "Guards the carrier"
		"patrol":
			return "On patrol"
		"drop":
			return "Brings a tank"
		"fetch":
			return "Picks up a tank"
	return "Flying"
