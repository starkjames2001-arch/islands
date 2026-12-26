class_name GroundRules
extends RefCounted
## Tanks, gunboats and barges: drive, fight, carry goods, and keep out of each other's way.

const BIG := 9.0 ## a radius above this is a carrier: small things go around it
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
		_step_barge(s, u)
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
	for one in s.islands:
		if one.owner == u.side and one.dist_to(u) < one.r + 20.0:
			speed = maxf(speed, 4.0 * Traits.repair_speed(one.id))
			break
	u.hp = minf(u.hp_max, u.hp + speed * Sim.DT)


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
		e = _next_tower(u, at)
	u.aim = e.id if e != null else 0
	var gap := u.dist_to(e) - e.r if e != null else 1e9
	if e != null:
		u.ta = Rules.turn_to(u.ta, u.bearing(e), 4.0 * Sim.DT)
		if gap <= d.range and u.cd <= 0.0:
			Combat.fire(s, u, e)
	else:
		u.ta = Rules.turn_to(u.ta, u.a, 2.0 * Sim.DT)

	if kind == "hold":
		return
	if kind == "go":
		if follow(s, u):
			u.stand_down()
		return
	# nobody drives after a plane, except with an order
	if e != null and (kind == "attack" or not e.flies and e.kind != "missile"):
		_chase(s, u, e, gap, d.range * (0.8 if u.type == "tank" else 0.9))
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
	# an idle unit does not go far from its post, but it answers fire
	if e != null and kind == "idle" and e.dist_xz(u.home.x, u.home.y) - e.r > d.range + 36.0:
		if u.dist_to(e) - e.r > d.range:
			return null
	return e


## The order "take": when no enemy is in reach, go to the next gun tower of the island.
static func _next_tower(u: Ent, at: Island) -> Ent:
	if u.spec.hits & Ent.LAND == 0 or at.dist_to(u) > at.r + 130.0:
		return null
	var best: Ent = null
	var near := INF
	for b in at.buildings:
		if b.side == u.side or b.type != "tower" and b.type != "flak":
			continue
		if u.type == "gunboat" and at.depth(b.x, b.z) > BOAT_REACH:
			continue
		var gap := u.dist_to(b) + (0.0 if b.type == "tower" else 60.0)
		if gap < near:
			near = gap
			best = b
	return best


static func _chase(s: Sim, u: Ent, e: Ent, gap: float, want: float) -> void:
	if gap <= want:
		u.clear_path()
		return
	if u.type == "tank":
		_drive(s, u, e.x, e.z)
		return
	if u.path.is_empty() or u.repath < s.t:
		route(s, u, e.x, e.z)
		u.repath = s.t + 1.5
	if follow(s, u) and u.order.t == "attack" and gap > u.spec.range + 1.0:
		s.say(u.side, "", "A %s cannot reach its target from the water." % u.base.low_name, u)
		u.stand_down()


# ---------- movement ----------

## Tanks swim, so they go straight. Ships go around the islands.
static func route(s: Sim, u: Ent, x: float, z: float) -> void:
	if u.type == "tank" or u.flies:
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
	var tank := u.type == "tank"
	u.a = Rules.turn_to(u.a, want, (3.2 if tank else 2.0) * Sim.DT)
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


# ---------- barges ----------

static func _step_barge(s: Sim, u: Ent) -> void:
	if u.order.t == "idle":
		_supply(s, u)
	elif follow(s, u) and u.order.t != "hold":
		u.order = {"t": "hold"}


## Barges work alone: go to the fullest island, load, and bring it home.
static func _supply(s: Sim, u: Ent) -> void:
	var c := s.carrier(u.side)
	if u.task == "":
		if u.load > 0.0:
			u.task = "home"
		else:
			var best := _best_dock(s, u, c)
			if best == null:
				if u.dist_to(c) > 75.0:
					_go_home(s, u, c)
				return
			u.task = "load"
			u.task_isle = best.id
			route(s, u, best.dock_at.x, best.dock_at.y)
	if u.task == "load":
		_load(s, u)
	else:
		_unload(s, u, c)


static func _go_home(s: Sim, u: Ent, c: Ent) -> void:
	if u.path.is_empty() or u.repath < s.t:
		route(s, u, c.x, c.z)
		u.repath = s.t + 3.0
	follow(s, u)


static func _best_dock(s: Sim, u: Ent, c: Ent) -> Island:
	var best: Island = null
	var score := 2.0
	for one in s.islands:
		if one.owner != u.side or one.res == "food" or not s.has_pump(one):
			continue
		var taken := 0
		for o: Ent in s.own_units[u.side]:
			if o != u and o.type == "barge" and o.task == "load" and o.task_isle == one.id:
				taken += 1
		var have: float = s.sides[u.side].get(one.res)
		var need := 14.0 if have < 12.0 else (-26.0 if have > 60.0 else 0.0)
		var value := one.stock + 14.0 - taken * 14.0 + need - (one.dist_to(u) + one.dist_to(c)) * 0.008
		if value > score:
			score = value
			best = one
	return best


static func _load(s: Sim, u: Ent) -> void:
	var at := s.island(u.task_isle)
	if at.owner != u.side:
		u.task = ""
		u.clear_path()
		return
	if u.dist_xz(at.dock_at.x, at.dock_at.y) > 13.0:
		if u.path.is_empty():
			route(s, u, at.dock_at.x, at.dock_at.y)
		follow(s, u)
		return
	var room: float = Rules.UNITS.barge.cap
	u.clear_path()
	u.cargo = at.res
	var take := minf(minf(6.0 * Sim.DT, at.stock), room - u.load)
	at.stock -= take
	u.load += take
	u.wait += Sim.DT
	if u.load >= room - 0.01 or u.wait > 14.0 and u.load >= 4.0:
		u.wait = 0.0
		u.task = "home"


static func _unload(s: Sim, u: Ent, c: Ent) -> void:
	if u.dist_to(c) > 46.0:
		_go_home(s, u, c)
		return
	u.clear_path()
	var give := minf(6.0 * Sim.DT, u.load)
	u.load -= give
	var side := s.sides[u.side]
	side.set(u.cargo, side.get(u.cargo) + give)
	if u.load <= 0.001:
		u.load = 0.0
		u.task = ""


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
	if u.type == "tank":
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
		if absf(u.x - b.x) < 12.0:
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
