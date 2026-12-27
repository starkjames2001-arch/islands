class_name HandRules
extends RefCounted
## Control by the player: driving a unit, the deck gun, and the helm of the carrier.
## Things with live = true move here in each picture. Sim.step() must not move them again.

const TURN_LAG := 5.0 ## how fast an aircraft starts and stops to turn
const CLIMB := 18.0 ## metres each second
const LIFT_REACH := 14.0 ## a lifter by hand takes a tank from this distance
const LIFT_ALT := 18.0


# ---------- start and stop ----------

static func take(s: Sim, u: Ent) -> String:
	if u.side != 0:
		return "This is not your unit."
	if u.type == "barge" or u.type == "robot":
		return "This unit works alone."
	if u.aboard:
		return "This unit is still inside the carrier."
	if u.ride != 0 and not u.flies:
		return "It is at the door of the ship. Wait a moment."
	if u.app == 2 and not u.deck:
		return "It lands now. Wait until it is on the deck."
	if u.hand == null:
		u.hand = {"gas": 0.0, "rudder": 0.0, "aim": u.ta, "climb": 0.0, "fire": false}
	if u.type != "carrier":
		u.app = 0
		u.next = []
		u.loop = []
		u.waits = false
	_sync(s, u)
	return ""


static func free_unit(s: Sim, u: Ent) -> void:
	if u.hand == null:
		return
	u.hand = null
	if u.type != "carrier":
		u.rud = 0.0
		u.order = {"t": "idle"}
		if u.flies and not u.deck: # it waits here for an order, until it needs fuel
			u.order = {"t": "move", "x": u.x, "z": u.z}
		u.home = Vector2(u.x, u.z)
		u.clear_path()
	_sync(s, u)


## The rules take the control away in the middle of a step.
static func let_go(u: Ent) -> void:
	u.hand = null
	u.live = false
	u.rud = 0.0
	u.nudge = Vector2.ZERO


static func _wants_live(u: Ent) -> bool:
	if u.type == "carrier":
		return u.helm != null
	if u.hand == null:
		return false
	return not u.flies or not u.deck and not u.lock and u.air > 0.0


## Starts or stops to move this thing in each picture, without a jump.
static func _sync(s: Sim, u: Ent) -> void:
	var want := _wants_live(u)
	if want == u.live or u.ride != 0:
		return
	var alpha := s.alpha()
	if want:
		# the picture is between two steps: go on from the place that the player sees
		u.x = lerpf(u.px, u.x, alpha)
		u.z = lerpf(u.pz, u.z, alpha)
		u.a = u.pa + Rules.turn_diff(u.pa, u.a) * alpha
		u.ta = u.pta + Rules.turn_diff(u.pta, u.ta) * alpha
		u.alt = lerpf(u.palt, u.alt, alpha)
		if u.type != "carrier":
			u.sp = u.v
			u.rud = 0.0
	else:
		# put the two places of this step on its way, so that the picture shows it here now
		var way := u.sp * Sim.DT
		u.px = u.x - cos(u.a) * way * alpha
		u.pz = u.z - sin(u.a) * way * alpha
		u.x += cos(u.a) * way * (1.0 - alpha)
		u.z += sin(u.a) * way * (1.0 - alpha)
		u.palt = u.alt - u.climb * Sim.DT * alpha
		u.alt += u.climb * Sim.DT * (1.0 - alpha)
		u.pa = u.a
		u.pta = u.ta
		u.nudge = Vector2.ZERO
	u.live = want
	if u.type == "carrier":
		_sync_deck(s, u)


## The aircraft on the deck move with the ship. While the ship is live, they are live too.
static func _sync_deck(s: Sim, c: Ent) -> void:
	for u: Ent in s.own_units[c.side]:
		if not u.on_ship():
			continue
		if c.live:
			_ride(c, u, s.alpha())
			continue
		u.live = false
		var now := FlightRules.from_deck(c, u.lx, u.lz)
		u.x = now[0]
		u.z = now[1]
		u.a = c.a + u.la
		u.ta = u.a
		var back_x := c.x - c.px
		var back_z := c.z - c.pz
		u.px = u.x - back_x
		u.pz = u.z - back_z
		u.pa = u.a
		u.pta = u.a


# ---------- each picture ----------

static func frame(s: Sim, dt: float) -> void:
	for u: Ent in s.own_units[0]:
		if u.hand == null and not u.live and u.type != "carrier":
			continue
		if u.on_ship():
			continue
		_sync(s, u)
		if not u.live:
			continue
		if u.type == "carrier":
			_frame_carrier(s, u, dt)
		elif u.flies:
			_frame_air(s, u, dt)
		else:
			_frame_ground(s, u, dt)
	ride_deck(s, clampf((s._since + dt) / Sim.DT, 0.0, 1.0))


## The aircraft on the deck of a live carrier, and all that goes in and out. alpha: how far the picture is between two steps.
static func ride_deck(s: Sim, alpha: float) -> void:
	var c := s.carrier(0)
	if not c.live:
		return
	for u: Ent in s.own_units[0]:
		if u.on_ship():
			_ride(c, u, alpha)


## Puts an aircraft on the deck where the ship is now.
static func _ride(c: Ent, u: Ent, alpha: float) -> void:
	var lx := lerpf(u.plx, u.lx, alpha)
	var lz := lerpf(u.plz, u.lz, alpha)
	var place := FlightRules.from_deck(c, lx, lz)
	u.x = place[0]
	u.z = place[1]
	u.a = c.a + u.pla + Rules.turn_diff(u.pla, u.la) * alpha
	u.ta = u.a
	u.live = true


static func _frame_carrier(s: Sim, c: Ent, dt: float) -> void:
	CarrierRules.sail(c, c.helm.get("gas", 0.0), c.helm.get("rudder", 0.0), dt)
	_soft_push(c, dt)
	GroundRules.push_out(s, c, dt / Sim.DT)
	if not s.salvo.is_empty() and s.salvo.side == c.side:
		c.ta = Rules.turn_to(c.ta, atan2(s.salvo.z - c.z, s.salvo.x - c.x), 4.0 * dt)
	elif c.hand != null:
		_turn_gun(s, c, 1.6 * dt)
	else:
		var e := s.ent(c.aim)
		if e != null:
			c.ta = Rules.turn_to(c.ta, c.bearing(e), 1.6 * dt)
		else:
			c.ta = Rules.turn_to(c.ta, c.a, dt)


static func _frame_ground(s: Sim, u: Ent, dt: float) -> void:
	var h: Dictionary = u.hand
	var d := u.spec
	var tank := u.type == "tank"
	var top := d.speed
	if tank:
		var at := s.island_at(u.x, u.z)
		top = d.water if at == null else top * Traits.going(s, at, u, u.a if u.sp >= 0.0 else u.a + PI)
	u.sp += clampf(h.get("gas", 0.0) * top - u.sp, -20.0 * dt, 12.0 * dt)
	var turn := 1.7
	if not tank:
		turn = 1.1 * clampf(absf(u.sp) / 6.0, 0.15, 1.0)
	u.rud = h.get("rudder", 0.0) * turn * (-1.0 if u.sp < -0.5 else 1.0)
	u.a += u.rud * dt
	GroundRules.move(u, u.sp, dt)
	_soft_push(u, dt)
	GroundRules.push_out(s, u, dt / Sim.DT)
	_turn_gun(s, u, 3.4 * dt)


## Pushes from other units come in steps. Spread them over the pictures of one step.
static func _soft_push(u: Ent, dt: float) -> void:
	if u.nudge == Vector2.ZERO:
		return
	var part := u.nudge * minf(1.0, dt / Sim.DT)
	u.x += part.x
	u.z += part.y
	u.nudge -= part
	if u.nudge.length_squared() < 0.0001:
		u.nudge = Vector2.ZERO


## The barrel turns to the place under the crosshair. Without one, to the heading "aim".
static func _turn_gun(s: Sim, u: Ent, step: float) -> void:
	u.ta = Rules.turn_to(u.ta, AimRules.heading(s, u), step)


## steer_to: the aircraft flies to this heading. Without it, rudder turns it.
static func _frame_air(s: Sim, u: Ent, dt: float) -> void:
	var h: Dictionary = u.hand
	var d := u.spec
	var want: float = h.get("rudder", 0.0)
	var heading = h.get("steer_to")
	if heading != null:
		want = clampf(Rules.turn_diff(u.a, heading) * 3.0 / d.turn, -1.0, 1.0)
	u.rud = move_toward(u.rud, clampf(want, -1.0, 1.0), TURN_LAG * dt)
	u.a += u.rud * d.turn * dt
	var gas: float = h.get("gas", 0.0)
	var top := d.speed * (0.8 + 0.3 * clampf(gas, -0.6, 1.0))
	if not u.plane: # a lifter can also stand in the air
		top = d.speed * clampf(0.5 + 0.55 * gas, 0.0, 1.0)
	u.sp += clampf(top - u.sp, -20.0 * dt, 20.0 * dt)
	GroundRules.move(u, u.sp, dt)
	var lowest := FlightRules.HOVER_ALT if not u.plane else Rules.HAND_ALT_MIN
	var climb := clampf(h.get("climb", 0.0), -1.0, 1.0) * CLIMB
	# slow down before the lowest and the highest level
	climb = clampf(climb, (lowest - u.alt) * 1.5, maxf(0.0, Rules.HAND_ALT_MAX - u.alt) * 1.5)
	u.climb = move_toward(u.climb, climb, 40.0 * dt)
	u.alt += u.climb * dt
	u.ta = u.a
	if h.get("point") != null: # its weapon can point a little to the side
		u.ta = Rules.turn_to(u.a, AimRules.heading(s, u), AimRules.NOSE)


# ---------- each step: everything but the movement ----------

static func step_ground(s: Sim, u: Ent) -> void:
	u.order = {"t": "idle"}
	u.clear_path()
	u.home = Vector2(u.x, u.z)
	if u.hand.get("fire", false):
		Combat.fire_by_hand(s, u)


## The deck gun of the carrier.
static func step_gun(s: Sim, c: Ent) -> void:
	if not c.live:
		_turn_gun(s, c, 1.6 * Sim.DT)
	if c.hand.get("fire", false):
		Combat.fire_by_hand(s, c)


static func step_air(s: Sim, u: Ent) -> void:
	if not u.hand.get("fire", false):
		return
	if u.type != "lifter":
		Combat.fire_by_hand(s, u)
	elif u.cd <= 0.0 and u.alt < LIFT_ALT:
		_use_winch(s, u)


## A lifter by hand: the fire button puts the tank down, or takes the tank below.
static func _use_winch(s: Sim, u: Ent) -> void:
	u.cd = 1.0
	if u.slung != null:
		if s.island_at(u.x, u.z, -3.0) != null:
			FlightRules.put_down(s, u)
		return
	for tank: Ent in s.own_units[u.side]:
		if tank.type == "tank" and tank.dist_to(u) < LIFT_REACH:
			FlightRules.pick_up(s, u, tank)
			return
