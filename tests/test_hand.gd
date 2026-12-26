class_name TestHand
extends RefCounted
## Driving in each picture: right speed, no jumps, and the rest of the rules still work.

var t: Object


## Plays the war like the game does: pictures of dt, and steps between them.
## Calls look(place, dt) with the place of u in the picture. Returns the longest way between two pictures, as a speed.
func _play(s: Sim, u: Ent, seconds: float, look := Callable()) -> float:
	var dt := 1.0 / 60.0
	var fastest := 0.0
	var last := _drawn(u, s.alpha())
	for i in roundi(seconds * 60.0):
		var steps_due := s._since + dt
		s.frame(dt)
		while steps_due >= Sim.DT:
			s.step()
			steps_due -= Sim.DT
		var now := _drawn(u, s.alpha())
		fastest = maxf(fastest, now.distance_to(last) / dt)
		last = now
		if look.is_valid():
			look.call(now, dt)
	return fastest


static func _drawn(u: Ent, alpha: float) -> Vector3:
	if u.live:
		return Vector3(u.x, u.alt, u.z)
	return Vector3(lerpf(u.px, u.x, alpha), lerpf(u.palt, u.alt, alpha), lerpf(u.pz, u.z, alpha))


func test_drive_tank() -> void:
	var s: Sim = t.quiet()
	var at := s.island("cinder")
	at.owner = 0
	var u := s.add_unit("tank", 0, at.x + 10.0, at.z - 40.0, PI / 2.0)
	s.order([u], {"t": "move", "x": at.x + 10.0, "z": at.z + 60.0})
	_play(s, u, 1.03)
	t.same(s.take_hand(u), "", "take")
	u.hand.gas = 1.0
	var from := Vector2(u.x, u.z)
	var fastest := _play(s, u, 2.0)
	var way := from.distance_to(Vector2(u.x, u.z))
	t.check(way > 22.0 and way < 29.0, "2 s at 14 m/s, got %.1f m" % way)
	t.check(fastest < 16.0, "no jump while driving: %.1f" % fastest)
	s.free_hand(u)
	t.check(not u.live, "not live")
	t.check(_play(s, u, 0.5) < 16.0, "no jump after the release")
	t.same(u.order.t, "idle", "it stays here")


func test_no_jump_when_taking_control() -> void:
	var s: Sim = t.quiet()
	var u := s.add_unit("gunboat", 0, 600.0, 640.0, 0.0)
	s.order([u], {"t": "move", "x": 900.0, "z": 640.0})
	var fastest := 0.0
	for i in 12:
		fastest = maxf(fastest, _play(s, u, 0.137 + i * 0.011))
		s.take_hand(u)
		u.hand.gas = 1.0
		var before := _drawn(u, s.alpha())
		fastest = maxf(fastest, _play(s, u, 0.21))
		s.free_hand(u)
		t.check(before.distance_to(_drawn(u, s.alpha())) < 8.0, "it stays near")
		s.order([u], {"t": "move", "x": 900.0, "z": 640.0})
	t.check(fastest < 40.0, "largest speed in a picture: %.1f (19 is normal)" % fastest)


func test_steps_alone_also_move_it() -> void:
	var s: Sim = t.quiet()
	var u := s.add_unit("gunboat", 0, 600.0, 640.0, 0.0)
	s.take_hand(u)
	u.hand.gas = 1.0
	t.run(s, 5.0)
	t.check(u.x > 670.0, "it moves without frame(): %.1f" % u.x)


func test_gun_by_hand() -> void:
	var s: Sim = t.quiet()
	var u := s.add_unit("gunboat", 0, 600.0, 640.0, 0.0)
	var foe := s.add_unit("barge", 1, 640.0, 650.0, 0.0)
	foe.hp = 5000.0
	foe.order = {"t": "hold"}
	s.take_hand(u)
	u.hand.aim = u.bearing(foe)
	u.hand.fire = true
	s.events.clear()
	_play(s, u, 11.0)
	var shots := s.events.filter(func(e: Dictionary) -> bool: return e.type == "shot" and e.from == u.id).size()
	t.check(shots >= 9 and shots <= 12, "one shot in 1.1 s, got %d" % shots)
	t.check(s.events.any(func(e: Dictionary) -> bool: return e.type == "hit"), "the event for the player")
	t.near(u.ta, u.bearing(foe), 0.05, "the gun follows the mouse")


func test_helm() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	var scout: Ent = s.units.filter(func(u: Ent) -> bool: return u.type == "scout" and u.side == 0)[0]
	_play(s, c, 0.5)
	c.helm = {"gas": 1.0, "rudder": 0.4}
	var out := [0.0]
	var fastest := _play(s, c, 20.0, func(_place: Vector3, _dt: float) -> void:
		var local := FlightRules.to_local(c, scout.x, scout.z)
		out[0] = maxf(out[0], Rules.dist(local[0], local[1], -20.0, -11.5)))
	t.check(c.live, "live")
	t.near(c.sp, 17.0, 0.5, "full speed")
	t.check(fastest < 18.0, "no jump: %.1f" % fastest)
	t.check(out[0] < 0.01, "the drone stands still on the deck: %.3f m" % out[0])
	c.helm = null
	t.check(_play(s, c, 1.0) < 18.5, "no jump after the helm")
	t.same(s.sail_to(300.0, 900.0), "", "autopilot")
	t.same(c.order.t, "move", "it sails")
	c.helm = {"gas": 0.0, "rudder": 0.0}
	_play(s, c, 0.2)
	t.same(c.order.t, "idle", "the helm ends the autopilot")


func test_helm_has_same_speed_as_autopilot() -> void:
	var far := []
	for live in [true, false]:
		var s: Sim = t.quiet()
		var c := s.carrier(0)
		c.a = 0.0
		c.z = 700.0
		c.snapshot()
		if live:
			c.helm = {"gas": 1.0, "rudder": 0.0}
		else:
			s.sail_to(800.0, 700.0)
		_play(s, c, 15.0)
		far.append(c.x)
	t.near(far[0], far[1], 3.0, "way in 15 s")


func test_fly_by_hand() -> void:
	var s: Sim = t.quiet()
	for at in s.islands:
		t.remove_guns(s, at)
	var u: Ent = s.units.filter(func(e: Ent) -> bool: return e.type == "scout" and e.side == 0)[0]
	s.take_hand(u)
	_play(s, u, 2.0)
	t.check(u.deck, "it waits on the deck")
	u.hand.gas = 1.0
	var fastest := _play(s, u, 9.0)
	t.check(not u.deck and u.live, "in the air, by hand")
	t.check(fastest < 75.0, "no jump at the take-off: %.1f" % fastest)
	u.hand.steer_to = 1.2
	u.hand.climb = 1.0
	fastest = _play(s, u, 9.0)
	t.near(Rules.turn_diff(u.a, 1.2), 0.0, 0.03, "it flies to the heading")
	t.check(u.alt > 110.0 and u.alt <= 120.0, "highest level: %.1f" % u.alt)
	t.check(fastest < 75.0, "smooth: %.1f" % fastest)
	u.hand.climb = -1.0
	_play(s, u, 9.0)
	t.check(u.alt >= 12.0 and u.alt < 14.0, "lowest level: %.1f" % u.alt)
	t.check(u.air < 80.0, "it uses fuel: %.1f" % u.air)
	t.same(s.command(0, [u], 0.0, 0.0, s.carrier(0)), "", "come home")
	t.check(u.hand == null, "the player let go")
	t.check(_play(s, u, 0.5) < 75.0, "no jump")
	t.check(t.until(s, 90.0, func() -> bool: return u.deck) > 0.0, "it lands")
	t.near(u.alt, Rules.DECK_ALT, 3.0, "on the deck")


func test_low_fuel_takes_control_away() -> void:
	var s: Sim = t.quiet()
	var u := s.add_unit("striker", 0, 900.0, 830.0, 0.0)
	u.alt = 34.0
	u.air = 30.0
	s.take_hand(u)
	u.hand.gas = 1.0
	t.check(t.until(s, 30.0, func() -> bool: return u.hand == null) > 0.0, "it flies home alone")
	t.check(u.back and not u.live, "on the way home")


func test_lifter_by_hand() -> void:
	var s: Sim = t.quiet()
	var at := s.island("cinder")
	at.owner = 0
	var tank := s.add_unit("tank", 0, at.x + 20.0, at.z, 0.0)
	var u := s.add_unit("lifter", 0, at.x + 20.0, at.z + 4.0, 0.0)
	u.alt = 34.0
	s.take_hand(u)
	u.hand.gas = -1.0
	u.hand.climb = -1.0
	_play(s, u, 5.0)
	u.hand.fire = true
	_play(s, u, 0.3)
	t.check(u.slung == tank, "the tank hangs under the lifter")
	t.check(not s.by_id.has(tank.id), "it is not on the map")
	u.hand.fire = false
	_play(s, u, 1.5)
	u.hand.fire = true
	_play(s, u, 0.3)
	t.check(u.slung == null and s.by_id.has(tank.id), "and down again")


func test_who_can_be_driven() -> void:
	var s: Sim = t.quiet()
	t.check(s.take_hand(s.carrier(0).bay[0]) != "", "not inside the carrier")
	t.check(s.take_hand(s.carrier(1)) != "", "not the enemy")
	t.same(s.take_hand(s.carrier(0)), "", "the deck gun")
	t.check(not s.carrier(0).live, "the gun alone does not move the ship")
	s.free_hand(s.carrier(0))
	t.check(s.carrier(0).hand == null, "free")
