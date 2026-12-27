class_name GroundRules
extends RefCounted
## Tanks and gunboats: drive, fight, and keep out of each other's way.

const BIG := 9.0 ## a radius above this is a carrier: small things go around it
const ESCORT := 24.0 ## a gunboat keeps this distance to the supply boat that it protects
const BLIND := 20.0 ## seconds that a boat does not look again at a target behind a hill
const BOAT_REACH := 45.0 ## gun towers further from the coast than this are not a target for boats


static func step(s: Sim, u: Ent) -> void:
	if u.ride != 0:
		CarrierRules.step_ride(s, s.carrier(u.side), u)
		return
	if u.hand != null:
		HandRules.step_ground(s, u)
		return
	_repair(s, u)
	if u.type == "barge":
		SupplyRules.step_boat(s, u)
		return
	if u.order.t == "board":
		_step_board(s, u)
		return
	_fight(s, u)


## Near the carrier, or on an own island.
static func _repair(s: Sim, u: Ent) -> void:
	if s.t - u.hurt <= 4.0 or u.hp >= u.hp_max:
		return
	var speed := 8.0 if u.dist_to(s.carrier(u.side)) < 70.0 else 0.0
	var most := u.hp_max if speed > 0.0 else InfantryRules.most(u) # new people come only from the ship
	for one in s.islands:
		if one.owner == u.side and one.dist_to(u) < one.r + 20.0:
			speed = maxf(speed, 4.0 * Traits.repair_speed(one.id))
			break
	u.hp = minf(maxf(u.hp, most), u.hp + speed * Sim.DT)


## Back into the carrier.
static func _step_board(s: Sim, u: Ent) -> void:
	var c := s.carrier(u.side)
	if u.dist_to(c) < CarrierRules.DOCK_REACH and not Rules.deck(c.side).doors.is_empty() and c.bay.size() < CarrierRules.bay_size(s, c.side):
		CarrierRules.come_in(s, c, u)
		return
	if u.dist_to(c) < CarrierRules.DOCK_REACH:
		if CarrierRules.to_bay(s, u):
			s.emit("aboard", {"side": u.side, "unit": u.type})
		else:
			s.say(u.side, "", "The carrier is full.", c, "warn")
			u.stand_down()
		return
	if u.path.is_empty() or u.repath < s.t:
		route(s, u, c.x, c.z)
		u.repath = s.t + 2.0
	follow(s, u)


# ---------- orders with a gun ----------

static func _fight(s: Sim, u: Ent) -> void:
	var d := u.spec
	var o := u.order
	var kind: String = o.t
	var at: Island = null
	if kind == "take":
		at = s.island(o.island)
		if at.owner == u.side: # the island is ours: guard it
			_guard_new_island(s, u)
			return
	var e := _choose_target(s, u, kind)
	if kind == "attack" and e == null:
		u.clear_path()
		u.stand_down()
		return
	if e == null and at != null:
		e = _next_tower(s, u, at)
	u.aim = e.id if e != null else 0
	var gap := u.dist_to(e) - e.r if e != null else 1e9
	var hidden := gap <= d.range and not Combat.sees(s, u, e)
	if e != null:
		u.ta = Rules.turn_to(u.ta, u.bearing(e), 4.0 * Sim.DT)
		if gap <= d.range and u.cd <= 0.0 and not hidden:
			Combat.fire(s, u, e)
	else:
		u.ta = Rules.turn_to(u.ta, u.a, 2.0 * Sim.DT)

	if kind == "hold":
		return
	if kind == "go":
		if follow(s, u) and not o.has("swim"): # else it waits until the people are on board: SwimRules ends the order
			u.stand_down()
		return
	if kind == "escort":
		_escort(s, u)
		return
	# nobody drives after a plane, except with an order
	if e != null and (kind == "attack" or not e.flies and e.kind != "missile"):
		if hidden and Ent.lands(u.type): # nearer, until it is over the hill
			_drive(s, u, e.x, e.z)
		elif hidden:
			_find_view(s, u, e)
		elif not (u.type == "soldiers" and gap <= d.range and InfantryRules.fight(s, u, e)):
			_chase(s, u, e, gap, _stand_off(u, e))
		return
	if kind == "move":
		if u.path.is_empty():
			route(s, u, o.x, o.z)
		if follow(s, u):
			u.stand_down()
		return
	var post := Vector2(o.x, o.z) if at != null else u.home
	if u.dist_xz(post.x, post.y) > 9.0:
		if u.path.is_empty():
			route(s, u, post.x, post.y)
		follow(s, u)
	else:
		u.clear_path()


## Stays next to the supply boat of an island. While there is none, it waits at the dock for the next one.
static func _escort(s: Sim, u: Ent) -> void:
	var one := s.island(u.order.island)
	if one.owner != u.side:
		u.clear_path()
		u.stand_down()
		return
	var boat := SupplyRules.boat_of(s, one)
	var to := one.dock_at if boat == null else Vector2(boat.x, boat.z)
	if u.dist_xz(to.x, to.y) < ESCORT:
		u.clear_path()
		return
	if u.path.is_empty() or u.repath < s.t:
		route(s, u, to.x, to.y)
		u.repath = s.t + 2.0
	follow(s, u)


## Units that are still on their way go on to the island, but they do not have to take it.
static func _guard_new_island(s: Sim, u: Ent) -> void:
	var o := u.order
	u.clear_path()
	if u.dist_xz(o.x, o.z) < 40.0:
		u.stand_down()
		return
	u.order = {"t": "move", "x": o.x, "z": o.z}
	u.home = Vector2(o.x, o.z)
	route(s, u, o.x, o.z)


static func _choose_target(s: Sim, u: Ent, kind: String) -> Ent:
	var d := u.spec
	if kind == "attack":
		var goal := s.ent(u.order.target)
		if goal == null or goal.side == u.side or s.shielded(goal):
			return null
		return goal
	var reach := d.range if kind == "hold" or kind == "go" else d.range + 14.0
	var e := s.ent(u.aim) if u.aim != 0 else null
	if e == null or e.side == u.side or s.shielded(e) or u.dist_to(e) - e.r > reach + 2.0 or s.rnd() < 0.05:
		e = Combat.find_target(s, u, reach)
	e = Combat.or_open(s, u, e, d.range)
	if e != null and is_blind(s, u, e):
		return null
	# an idle unit does not go far from its post, but it answers fire
	if e != null and kind == "idle" and e.dist_xz(u.home.x, u.home.y) - e.r > d.range + 36.0:
		if u.dist_to(e) - e.r > d.range:
			return null
	return e


## The order "take": when no enemy is in reach, go to the next gun tower of the island.
static func _next_tower(s: Sim, u: Ent, at: Island) -> Ent:
	if u.spec.hits & Ent.LAND == 0 or at.dist_to(u) > at.r + 130.0:
		return null
	var best: Ent = null
	var near := INF
	for b in at.buildings:
		if b.side == u.side or b.type != "tower" and b.type != "flak":
			continue
		if u.type == "gunboat" and at.depth(b.x, b.z) > BOAT_REACH or is_blind(s, u, b):
			continue
		var gap := u.dist_to(b) + (0.0 if b.type == "tower" else 60.0)
		if gap < near:
			near = gap
			best = b
	return best


## How near a unit goes to its target. A tank with a longer range stays where the target cannot reach it.
## The enemy commander is not that careful: with it, normal wars were too hard.
static func _stand_off(u: Ent, e: Ent) -> float:
	var reach := u.spec.range
	if u.type != "tank":
		return reach * 0.9
	if u.side == 1 or e.spec.dmg <= 0.0 or not Combat.can_hit(e, u):
		return reach * 0.8
	var safe := e.spec.range * Traits.reach(e) + u.r - e.r + 3.0
	return safe if safe > reach * 0.8 and safe < reach - 0.5 else reach * 0.8


static func _chase(s: Sim, u: Ent, e: Ent, gap: float, want: float) -> void:
	if gap <= want:
		u.clear_path()
		return
	if u.lands():
		_drive(s, u, e.x, e.z)
		return
	if u.path.is_empty() or u.repath < s.t:
		route(s, u, e.x, e.z)
		u.repath = s.t + 1.5
	if follow(s, u) and u.order.t == "attack" and gap > u.spec.range + 1.0:
		s.say(u.side, "", "A gunboat cannot reach its target from the water.", u)
		u.stand_down()


## A hill hides the target of a boat: it goes to the nearest water with a free line. Without one, it leaves this target alone for some time.
static func _find_view(s: Sim, u: Ent, e: Ent) -> void:
	if not u.path.is_empty() and u.repath >= s.t:
		follow(s, u)
		return
	var to := view_place(s, u, e)
	if to == Vector2.INF:
		u.blind_id = e.id
		u.blind_t = s.t + BLIND
		u.clear_path()
		if u.order.t == "attack":
			s.say(u.side, "", "A %s cannot reach its target from the water." % u.base.low_name, u)
			u.stand_down()
		return
	route(s, u, to.x, to.y)
	u.repath = s.t + 4.0
	follow(s, u)


## The nearest water from which a ship can hit e over the hills, or Vector2.INF.
static func view_place(s: Sim, u: Ent, e: Ent) -> Vector2:
	var nav := s.nav_big if u.type == "carrier" else s.nav
	var best := Vector2.INF
	var near := INF
	for far: float in [0.85, 0.5]:
		for i in 12:
			var p := Vector2(e.x, e.z) + Vector2.from_angle(i * TAU / 12.0) * (u.spec.range * far + e.r)
			var way := u.dist_xz(p.x, p.y)
			if way < near and way > u.r and nav.is_water(p.x, p.y) and Combat.is_open(s, u, e, p.x, p.y):
				near = way
				best = p
		if best != Vector2.INF:
			break
	return best


static func is_blind(s: Sim, u: Ent, e: Ent) -> bool:
	return u.blind_id == e.id and s.t < u.blind_t


# ---------- movement ----------

## Tanks swim, so they go straight. Ships go around the islands.
static func route(s: Sim, u: Ent, x: float, z: float) -> void:
	if u.lands() or u.flies:
		u.set_goal_point(x, z)
	else:
		u.set_path((s.nav_big if u.type == "carrier" else s.nav).path(u.x, u.z, x, z))


## Drives along the way. Returns true when the unit arrives.
static func follow(s: Sim, u: Ent) -> bool:
	if u.path.is_empty():
		return true
	var p := u.path[0]
	var last := u.path.size() == 1
	var d := u.dist_xz(p.x, p.y)
	if d < (2.5 if last else 6.0):
		u.path.remove_at(0)
		u.best = INF
		u.stuck = 0.0
		return u.path.is_empty()
	if d < u.best - 0.4:
		u.best = d
		u.stuck = 0.0
	else:
		u.stuck += Sim.DT
	if last and u.stuck > 1.5 and d < 16.0: # a full place counts as arrived
		u.clear_path()
		u.stuck = 0.0
		return true
	if u.stuck > 6.0:
		u.stuck = 0.0
		var goal := u.path[u.path.size() - 1]
		route(s, u, goal.x, goal.y)
	if not u.path.is_empty():
		_drive(s, u, u.path[0].x, u.path[0].y)
	return false


static func _drive(s: Sim, u: Ent, x: float, z: float) -> void:
	var d := u.base
	var want := atan2(z - u.z, x - u.x)
	var tank := u.lands()
	u.a = Rules.turn_to(u.a, want, (6.0 if u.type == "soldiers" else 3.2 if tank else 2.0) * Sim.DT)
	var off := absf(Rules.turn_diff(u.a, want))
	var top := d.speed
	if tank:
		var at := s.island_at(u.x, u.z)
		top = d.water if at == null else d.speed * Traits.going(s, at, u, u.a)
	if u.pace > 0.0:
		top = minf(u.pace, top)
	move(u, top * clampf(1.25 - off * 0.8, 0.12, 1.0), Sim.DT)


static func move(u: Ent, speed: float, dt: float) -> void:
	u.v = absf(speed)
	u.x = clampf(u.x + cos(u.a) * speed * dt, 2.0, Rules.MAP_W - 2.0)
	u.z = clampf(u.z + sin(u.a) * speed * dt, 2.0, Rules.MAP_H - 2.0)


# ---------- units do not stand inside each other, inside buildings or on the wrong ground ----------

static func spread(s: Sim) -> void:
	_spread_units(s)
	for u in s.units:
		if u.flies or u.type == "robot" or u.live or u.ride != 0:
			continue
		push_out(s, u, 1.0)


static func _spread_units(s: Sim) -> void:
	var list: Array[Ent] = []
	var xs := PackedFloat64Array()
	for u in s.units:
		if not u.flies and u.ride == 0:
			list.append(u)
			xs.append(u.x)
	var n := list.size()
	for i in n:
		var a := list[i]
		var big := a.r > BIG
		for j in range(i + 1, n):
			if absf(xs[i] - xs[j]) > 40.0:
				continue
			var b := list[j]
			var dx := b.x - a.x
			var dz := b.z - a.z
			var gap := (a.r + b.r) * (0.7 if big or b.r > BIG else 1.05)
			var q := dx * dx + dz * dz
			if q >= gap * gap:
				continue
			var d := sqrt(q)
			if d < 0.01:
				dx = s.rnd() - 0.5
				dz = s.rnd() - 0.5
				d = sqrt(dx * dx + dz * dz)
				if d == 0.0:
					d = 1.0
			var push := (gap - d) * 0.35
			var nx := dx / d
			var nz := dz / d
			var weight_a := 0.0 if big else (2.0 if b.r > BIG else 1.0)
			var weight_b := 0.0 if b.r > BIG else (2.0 if big else 1.0)
			# push apart and a little to the side, so that two units can pass
			var side_x := (nx - nz * 0.35) * push
			var side_z := (nz + nx * 0.35) * push
			_shift(a, -side_x * weight_a, -side_z * weight_a)
			_shift(b, side_x * weight_b, side_z * weight_b)
			xs[i] = a.x
			xs[j] = b.x


## The player controls live units, so Sim.frame() moves them there softly.
static func _shift(u: Ent, dx: float, dz: float) -> void:
	if u.live:
		u.nudge += Vector2(dx, dz)
		return
	u.x += dx
	u.z += dz


## Pushes one unit out of rocks, buildings, land or water. steps: how much of one step of the war it is.
static func push_out(s: Sim, u: Ent, steps: float) -> void:
	if u.type == "carrier":
		for one in s.islands:
			_push_carrier(s, u, one, steps)
		return
	if u.lands():
		var at := s.island_at(u.x, u.z)
		if at != null:
			_push_tank(u, at, _part(0.6, steps))
		return
	for one in s.islands:
		var dx := u.x - one.x
		var dz := u.z - one.z
		var far := one.reach + 4.0
		var q := dx * dx + dz * dz
		if q >= far * far:
			continue
		var deep := one.depth(u.x, u.z) + 4.0
		if deep > 0.0:
			var k := deep * _part(0.5, steps) / maxf(sqrt(q), 0.001)
			u.x += dx * k
			u.z += dz * k


## A push that takes `part` of the way in each step takes this much in a shorter time.
static func _part(part: float, steps: float) -> float:
	return part if steps == 1.0 else 1.0 - pow(1.0 - part, steps)


static func _push_tank(u: Ent, at: Island, k: float) -> void:
	for b in at.buildings:
		if absf(u.x - b.x) < 12.0 and b.type != "trench":
			_push_from(u, b.x, b.z, b.r, k)
	for rock in at.solid:
		if absf(u.x - rock.x) < rock.r + u.r:
			_push_from(u, rock.x, rock.z, rock.r, k)


static func _push_from(u: Ent, x: float, z: float, r: float, k: float) -> void:
	var dx := u.x - x
	var dz := u.z - z
	var gap := r + u.r
	var q := dx * dx + dz * dz
	if q >= gap * gap:
		return
	var d := maxf(sqrt(q), 0.1)
	var push := (gap - d) * k
	var nx := dx / d
	var nz := dz / d
	# slide along it in the direction of the tank
	var way := -1.0 if cos(u.a) * -nz + sin(u.a) * nx < 0.0 else 1.0
	u.x += nx * push - nz * way * push * 0.8
	u.z += nz * push + nx * way * push * 0.8


## The bow, the middle and the stern can touch the ground.
static func _push_carrier(s: Sim, u: Ent, one: Island, steps: float) -> void:
	if one.dist_to(u) > one.r * 1.2 + 60.0:
		return
	for k: float in [44.0, 0.0, -44.0]:
		var x := u.x + cos(u.a) * k
		var z := u.z + sin(u.a) * k
		var deep := one.depth(x, z) + (22.0 if k == 0.0 else 5.0)
		if deep <= 0.0:
			continue
		var d := maxf(one.dist_xz(x, z), 0.001)
		var push := deep * _part(0.4, steps) / d
		u.x += (x - one.x) * push
		u.z += (z - one.z) * push
		if k * u.sp >= 0.0:
			u.sp *= pow(0.8 if u.helm != null else 0.93, steps)
			if absf(u.sp) < 1.5 and u.helm != null:
				u.sp = 0.0
		if s.t - u.ground > 8.0:
			s.emit("aground", {"side": u.side})
		u.ground = s.t
