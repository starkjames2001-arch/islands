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
	var home: Vector2 = Rules.deck(0).spots[scout.spot]
	_play(s, c, 0.5)
	c.helm = {"gas": 1.0, "rudder": 0.4}
	var out := [0.0]
	var fastest := _play(s, c, 20.0, func(_place: Vector3, _dt: float) -> void:
		var local := FlightRules.to_local(c, scout.x, scout.z)
		out[0] = maxf(out[0], Rules.dist(local[0], local[1], home.x, home.y)))
	t.check(c.live, "live")
	t.near(c.sp, 17.0, 0.5, "full speed")
	t.check(fastest < 18.0, "no jump: %.1f" % fastest)
	t.check(out[0] < 0.01, "the plane stands still on the deck: %.3f m" % out[0])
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
	t.near(u.alt, Rules.deck(0).alt, 3.0, "on the deck")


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


# ---------- the guns go where the crosshair points ----------

## The ship on open water, with its gun in the hand of the player. a: heading of the ship.
func _gun_ship(a := 0.7) -> Sim:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	c.x = 1150.0
	c.z = 790.0
	c.a = a
	c.ta = a
	c.snapshot()
	s.take_hand(c)
	return s


## Fires one shell at p. Returns the event of its end, with took = seconds from the shot.
func _fire_at(s: Sim, u: Ent, p: Vector3) -> Dictionary:
	u.hand.point = p
	u.hand.fire = false
	for i in 40:
		s.step()
	u.cd = 0.0
	s.events.clear()
	u.hand.fire = true
	s.step()
	u.hand.fire = false
	var began := s.t
	for i in 80:
		for e in s.events:
			if e.type == "impact":
				e.took = s.t - began
				return e
		s.step()
	return {"x": INF, "y": 0.0, "z": INF, "id": -1, "took": 0.0}


static func _off(e: Dictionary, p: Vector3) -> float:
	return Rules.dist(e.x, e.z, p.x, p.z)


func test_aim_all_around() -> void:
	var s := _gun_ship()
	var c := s.carrier(0)
	var worst := 0.0
	for far: float in [60.0, 120.0]:
		for deg: float in [0.0, 30.0, 45.0, 90.0, 110.0, -45.0, -90.0, -110.0]:
			var a := c.a + deg_to_rad(deg)
			var from := AimRules.pivot(s, c)
			var p := Vector3(from.x + cos(a) * far, 0.0, from.z + sin(a) * far)
			var off := _off(_fire_at(s, c, p), p)
			worst = maxf(worst, off)
			t.check(off < 1.0, "%d degrees, %d m: %.2f m beside the crosshair" % [deg, far, off])
	print("  largest miss: %.3f m" % worst)


func test_no_fire_into_own_ship() -> void:
	var s := _gun_ship()
	var c := s.carrier(0)
	for deg: float in [150.0, 165.0, 180.0, -165.0, -150.0]:
		var a := c.a + deg_to_rad(deg)
		var from := AimRules.pivot(s, c)
		c.hand.point = Vector3(from.x + cos(a) * 130.0, 0.0, from.z + sin(a) * 130.0)
		c.hand.fire = false
		t.run(s, 4.0)
		t.check(AimRules.landing(s, c).blocked, "%d degrees: the ship is in the way" % deg)
		c.hand.fire = true
		s.events.clear()
		t.run(s, 1.0)
		t.check(s.events.all(func(e: Dictionary) -> bool: return e.type != "impact" and e.get("from", 0) != c.id), "%d degrees: it does not fire" % deg)
	var ahead := Vector3(c.x + cos(c.a) * 200.0, 0.0, c.z + sin(c.a) * 200.0)
	t.check(_off(_fire_at(s, c, ahead), ahead) < 1.0, "to the front it fires again")


func test_aim_near_and_far() -> void:
	var s := _gun_ship(0.0)
	var c := s.carrier(0)
	var from := AimRules.pivot(s, c)
	var near := Vector3(from.x + 30.0, 0.0, from.z)
	var first := _fire_at(s, c, near)
	t.check(_off(first, near) < 1.0, "near: %.2f" % _off(first, near))
	var way := Vector2.from_angle(-0.55)
	var far := Vector3(from.x + way.x * 505.0, 0.0, from.z + way.y * 505.0)
	var second := _fire_at(s, c, far)
	t.check(_off(second, far) < 1.0, "far: %.2f" % _off(second, far))
	t.check(second.took > first.took + 2.0, "it needs time to fly: %.1f and %.1f s" % [first.took, second.took])


func test_aim_on_land() -> void:
	var s := _gun_ship()
	var c := s.carrier(0)
	var at := s.island("anvil")
	t.remove_guns(s, at)
	for i in 5:
		var side := Vector2(at.x, at.z) + (Vector2(c.x, c.z) - Vector2(at.x, at.z)).normalized().rotated((i - 2) * 0.35) * at.r * 0.7
		var p := Vector3(side.x, 0.0, side.y)
		var from := AimRules.pivot(s, c)
		var eye := from + Vector3.UP * 7.5
		p.y = AimRules.surface(s, p.x, p.z)
		var dir := (p - eye).normalized()
		p = eye + dir * AimRules.ground_on_ray(s, eye, dir, 900.0) # what the player sees there
		var off := _off(_fire_at(s, c, p), p)
		t.check(off < 1.0, "on land %d: %.2f m" % [i, off])


## Two places on an island, with high ground between them. From the middle of the island.
func _two_sides(s: Sim, at: Island, far: float) -> PackedVector2Array:
	var from := Vector2.ZERO
	var to := Vector2.ZERO
	var most := 0.0
	for i in 400:
		var a := Vector2.from_angle(i * 0.31) * (20.0 + i % 80)
		var b := a + Vector2.from_angle(i * 0.77) * far
		if b.length() > at.r * 0.8:
			continue
		var line := AimRules.surface(s, at.x + a.x, at.z + a.y) + AimRules.surface(s, at.x + b.x, at.z + b.y)
		var middle := (a + b) / 2.0
		if AimRules.surface(s, at.x + middle.x, at.z + middle.y) - line / 2.0 > most:
			most = AimRules.surface(s, at.x + middle.x, at.z + middle.y) - line / 2.0
			from = a
			to = b
	t.check(most > 5.0, "a hill: %.1f m" % most)
	return PackedVector2Array([from, to])


func test_hill_in_the_way() -> void:
	var s := _gun_ship()
	var at := s.island("anvil")
	t.remove_guns(s, at)
	var places := _two_sides(s, at, 62.0)
	var from := places[0]
	var to := places[1]
	var u := s.add_unit("tank", 0, at.x + from.x, at.z + from.y, 0.0)
	u.set_kit("missile") # 82 m
	s.take_hand(u)
	var foe := s.add_unit("tank", 1, at.x + to.x, at.z + to.y, 0.0)
	foe.order = {"t": "hold"}
	foe.hp = 5000.0
	foe.set_kit("robots")
	foe.bots = 0.0
	var p := Vector3(foe.x, AimRules.surface(s, foe.x, foe.z) + 1.0, foe.z)
	var end := _fire_at(s, u, p)
	t.same(end.id, 0, "the hill stops it")
	t.check(_off(end, p) > 10.0, "%.1f m before it" % _off(end, p))
	t.near(foe.hp, 5000.0, 0.01, "the enemy behind the hill")


func test_pointed_enemy_is_hit() -> void:
	var s := _gun_ship(0.0)
	var c := s.carrier(0)
	var near := s.add_unit("barge", 1, c.x + 130.0, c.z + 60.0, 0.0)
	var back := s.add_unit("barge", 1, c.x + 170.0, c.z + 84.3, 0.0) # behind it, on the same line
	for u: Ent in [near, back]:
		u.order = {"t": "hold"}
	var end := _fire_at(s, c, Vector3(near.x, 2.0, near.z))
	t.same(end.id, near.id, "the first one")
	t.near(back.hp, back.hp_max, 0.01, "the one behind it")
	# over the first one to the second: from the camera it is visible above it
	near.hp = near.hp_max
	near.z += 14.0
	end = _fire_at(s, c, Vector3(back.x, 2.0, back.z))
	t.same(end.id, back.id, "the one that the player points at")
	t.near(near.hp, near.hp_max, 0.01, "not the one that is nearer")


func test_out_of_reach() -> void:
	var s := _gun_ship(0.0)
	var c := s.carrier(0)
	var from := AimRules.pivot(s, c)
	c.hand.point = Vector3(from.x + 600.0, 0.0, from.z - 367.0)
	t.run(s, 3.0)
	var show := AimRules.landing(s, c)
	t.check(show.too_far, "too far")
	var end := _fire_at(s, c, c.hand.point)
	t.near(Rules.dist(from.x, from.z, end.x, end.z), SpotRules.RANGE, 2.0, "it falls into the sea at its full reach")
	t.near(_off(end, show.at), 0.0, 1.0, "the ring shows the place")


func test_lead_mark() -> void:
	for type: String in ["gunboat", "scout"]:
		var s := _gun_ship(0.0)
		var c := s.carrier(0)
		var foe := s.add_unit(type, 1, c.x + 230.0, c.z - 60.0, PI / 2.0)
		foe.set_kit("")
		foe.hp = 5000.0
		foe.alt = Rules.CRUISE_ALT if foe.flies else 0.0
		s.order([foe], {"t": "go", "x": foe.x, "z": c.z + 600.0})
		t.run(s, 3.0)
		t.check(foe.v > 10.0, "it moves")
		c.hand.fire = true
		s.events.clear()
		var hits := 0
		for i in 60:
			c.hand.point = AimRules.lead(s, c, foe)
			s.step()
		for e in s.events:
			if e.type == "impact":
				hits += 1 if e.id == foe.id else 0
		t.check(hits >= 3, "shells at the lead mark hit a %s: %d" % [type, hits])


func test_crosshair_finds_the_thing() -> void:
	var s := _gun_ship(0.0)
	var c := s.carrier(0)
	var eye := AimRules.pivot(s, c) + Vector3(-13.0, 7.5, 0.0)
	var foe := s.add_unit("barge", 1, c.x + 200.0, c.z + 5.0, 0.0)
	foe.order = {"t": "hold"}
	var seen := AimRules.look(s, c, eye, (Vector3(foe.x, 2.0, foe.z) - eye).normalized(), 1300.0)
	t.check(seen.e == foe, "the barge")
	seen = AimRules.look(s, c, eye, (Vector3(foe.x, 0.0, foe.z + 25.0) - eye).normalized(), 1300.0)
	t.check(seen.e == null and absf(seen.at.y) < 0.1 and absf(seen.at.z - foe.z - 25.0) < 0.5, "the sea next to it")
	seen = AimRules.look(s, c, eye, Vector3(1.0, 0.3, 0.0).normalized(), 1300.0)
	t.check(seen.air, "the sky")


func test_missile_comes_down_at_the_crosshair() -> void:
	for p: Vector2 in [Vector2(1290.0, 760.0), Vector2(1150.0, 850.0), Vector2(1000.0, 700.0), Vector2(1500.0, 850.0)]:
		var s := _gun_ship(0.0)
		for at in s.islands:
			t.remove_guns(s, at)
		t.same(s.steer_missile(0, p.x, p.y, true), "", "missile")
		var end := {}
		for i in 200:
			s.step()
			for e in s.events:
				if e.type == "burst":
					end = e
		t.check(not end.is_empty() and Rules.dist(end.x, end.z, p.x, p.y) < 1.0, "missile to %s: %s" % [p, end])


func test_deck_gun_is_not_stronger() -> void:
	for far: float in [60.0, 480.0]:
		var s := _gun_ship(0.0)
		var c := s.carrier(0)
		var b: Ent = s.island("anvil").buildings.filter(func(e: Ent) -> bool: return e.type == "tower")[0]
		b.hp_max = 90000.0
		b.hp = 90000.0
		b.x = c.x + 31.0 + cos(-0.55) * far # on open water, so that nothing is in the way
		b.z = c.z + sin(-0.55) * far
		b.cd = 999.0
		c.hand.point = Vector3(b.x, 6.0, b.z)
		t.run(s, 5.0)
		c.hand.fire = true
		var before := b.hp
		t.run(s, 60.0)
		var rate := (before - b.hp) / 60.0
		print("  %d m: %.1f damage each second" % [far, rate])
		t.check(rate > 24.0 and rate < 38.5, "damage at %d m: %.1f. It was 37" % [far, rate])


func test_gun_places_are_those_of_the_models() -> void:
	for type: String in AimRules.GUNS:
		var m := Models.get_model(type, 0, "")
		var gun: Dictionary = AimRules.GUNS[type]
		t.check(Vector3(m.gun_at.x, m.gun_y, m.gun_at.z).distance_to(gun.at) < 0.05, "the gun of the %s: %s %s" % [type, m.gun_at, m.gun_y])
		t.near(gun.long, m.muzzle, 0.05, "its barrel")


func test_other_guns_aim_too() -> void:
	for row: Array in [["tank", "cannon", 40.0, 12.0], ["gunboat", "cannon", 45.0, -30.0], ["striker", "rocket", 48.0, 8.0], ["striker", "bomb", 14.0, 3.0]]:
		var s := _gun_ship()
		var u := s.add_unit(row[0], 0, 1150.0, 700.0, 0.0)
		u.set_kit(row[1])
		u.ammo = 4.0
		u.alt = 20.0 if u.flies else 0.0
		s.take_hand(u)
		var p := Vector3.ZERO
		for i in 20: # the place moves with the unit, so that the gun has time to turn
			p = Vector3(u.x + row[2], 0.0, u.z + row[3])
			u.hand.point = p
			s.step()
		s.events.clear()
		u.cd = 0.0
		u.hand.point = p
		u.hand.fire = true
		s.step()
		u.hand.fire = false
		t.run(s, 2.0)
		var ends := s.events.filter(func(e: Dictionary) -> bool: return e.type == "impact")
		t.check(ends.size() == 1 and _off(ends[0], p) < 1.0, "%s with %s: %s, want %s" % [row[0], row[1], ends, p])


# ---------- the computer leads a tank ----------

func test_long_range_tank_stays_out_of_reach() -> void:
	for kit: String in ["missile", "cannon"]:
		var s: Sim = t.quiet()
		var at := s.island("foundry")
		t.remove_guns(s, at)
		var tower := s.place("tower", 1, at, 0, true)
		tower.known = true
		var way := (Vector2(tower.x, tower.z) - Vector2(at.x, at.z)).normalized()
		var from := Vector2(tower.x, tower.z) + way * 130.0
		var u := s.add_unit("tank", 0, from.x, from.y, 0.0)
		u.set_kit(kit)
		s.order([u], {"t": "attack", "target": tower.id})
		var won: float = t.until(s, 90.0, func() -> bool: return tower.hp <= 0.0 or u.hp <= 0.0)
		if kit == "missile":
			t.check(won > 0.0 and tower.hp <= 0.0 and u.hp == u.hp_max, "missiles beat the tower without a scratch: tower %.0f, tank %.0f" % [tower.hp, u.hp])
		else:
			t.check(u.hp < u.hp_max, "a short range has to go near")


# ---------- shots at the player: driving and hills help ----------

## A gun tower fires at a unit on open water for 35 s. way(seconds) gives gas and rudder. Returns the part of the shots that hit.
func _under_fire(type: String, by_hand: bool, way: Callable) -> float:
	var s: Sim = t.quiet()
	for at in s.islands:
		t.remove_guns(s, at)
	var gun := s.place("tower", 1, s.island("anvil"), 0, true)
	var u := s.add_unit(type, 0, 870.0, 700.0, 0.0)
	u.hp_max = 90000.0
	u.hp = u.hp_max
	if by_hand:
		s.take_hand(u)
	else:
		u.order = {"t": "hold"}
	s.events.clear()
	var shots := 0
	var hits := 0
	var beside := 0.0
	for i in 350:
		if by_hand:
			var h: Vector2 = way.call(s.t)
			u.hand.gas = h.x
			u.hand.rudder = h.y
		gun.x = u.x # always 50 m to the side
		gun.z = u.z + 50.0
		s.step()
		for e in s.events:
			if e.type == "shot" and e.from == gun.id:
				shots += 1
			if e.type == "impact":
				t.check(e.aimed and (e.id == u.id or e.id == 0), "the event of its end")
				beside = maxf(beside, u.dist_xz(e.x, e.z))
		s.events.clear()
		if u.hp < u.hp_max:
			hits += 1
			u.hp = u.hp_max
	t.check(shots >= 15 and beside < 45.0, "%d shots, the last ones can still fly. All fall near: %.0f m" % [shots, beside])
	return float(hits) / shots


func test_driving_well_helps() -> void:
	for type: String in ["gunboat", "tank"]:
		var still := _under_fire(type, true, func(_now: float) -> Vector2: return Vector2.ZERO)
		var straight := _under_fire(type, true, func(_now: float) -> Vector2: return Vector2(1.0, 0.0))
		var circle := _under_fire(type, true, func(_now: float) -> Vector2: return Vector2(1.0, 1.0))
		var zigzag := _under_fire(type, true, func(now: float) -> Vector2: return Vector2(1.0, 1.0 if fmod(now, 2.0) < 1.0 else -1.0))
		var crew := _under_fire(type, false, Callable())
		print("  %s: hits %d%% standing, %d%% straight, %d%% in circles, %d%% in a zigzag, %d%% with the crew" % [type, still * 100, straight * 100, circle * 100, zigzag * 100, crew * 100])
		t.check(still > 0.9 and crew > 0.9, "standing still does not help")
		t.check(circle < 0.65 and zigzag < 0.5, "turning does")
		t.check(zigzag > 0.02, "but not always")


func test_enemy_does_not_shoot_through_a_hill() -> void:
	var s: Sim = t.quiet()
	var at := s.island("anvil")
	t.remove_guns(s, at)
	var places := _two_sides(s, at, 36.0)
	var u := s.add_unit("tank", 0, at.x + places[0].x, at.z + places[0].y, 0.0)
	var foe := s.add_unit("tank", 1, at.x + places[1].x, at.z + places[1].y, 0.0)
	for one: Ent in [u, foe]:
		one.hp_max = 5000.0
		one.hp = 5000.0
		one.order = {"t": "hold"}
	t.run(s, 15.0)
	t.near(u.hp + foe.hp, 10000.0, 0.01, "nobody hits through the hill")
	s.order([foe], {"t": "attack", "target": u.id})
	t.check(t.until(s, 20.0, func() -> bool: return u.hp < 5000.0) > 0.0, "it drives to a place where it sees the target")
	# behind the hill stands a second target that it can hit
	foe.order = {"t": "hold"}
	foe.x = at.x + places[1].x
	foe.z = at.z + places[1].y
	u.x = at.x + places[0].x
	u.z = at.z + places[0].y
	foe.sight_t = -1.0
	var other := s.add_unit("tank", 0, foe.x, foe.z + 41.0, 0.0)
	other.order = {"t": "hold"}
	if Combat.is_open(s, foe, other, foe.x, foe.z):
		t.run(s, 3.0)
		t.check(foe.aim == other.id and other.hp < other.hp_max, "it takes the one that it sees")


func test_torpedo_needs_water() -> void:
	var s: Sim = t.quiet()
	var at := s.island("skerry")
	t.remove_guns(s, at)
	var u := s.add_unit("gunboat", 1, at.x - at.r - 14.0, at.z, 0.0)
	u.set_kit("torpedo")
	var foe := s.add_unit("gunboat", 0, at.x + at.r + 14.0, at.z, 0.0)
	foe.order = {"t": "hold"}
	t.check(not Combat.is_open(s, u, foe, u.x, u.z), "the island is in the way")
	t.check(Combat.is_open(s, u, foe, foe.x + 60.0, foe.z), "open water")


func test_boat_finds_a_free_line() -> void:
	var hidden := 0
	for isle: String in ["foundry", "harrow", "skerry", "blacktor", "redoubt"]:
		for pad in 8:
			var s: Sim = t.quiet()
			var at := s.island(isle)
			t.remove_guns(s, at)
			var b := s.place("tower", 1, at, pad, true)
			if b == null or at.depth(b.x, b.z) > GroundRules.BOAT_REACH:
				continue
			b.known = true
			b.cd = 9999.0
			var u := s.add_unit("gunboat", 0, 0.0, 0.0, 0.0)
			for i in 40: # a place in reach, with a hill in the way
				var p := Vector2(b.x, b.z) + Vector2.from_angle(i * 0.157) * (u.spec.range + b.r - 2.0)
				if s.nav.is_water(p.x, p.y) and not Combat.is_open(s, u, b, p.x, p.y):
					u.x = p.x
					u.z = p.y
					break
			if u.x == 0.0:
				continue
			hidden += 1
			u.snapshot()
			s.order([u], {"t": "attack", "target": b.id})
			var first: float = t.until(s, 60.0, func() -> bool: return b.hp < b.hp_max or u.order.t == "idle")
			t.check(first > 0.0, "%s %d: it hits the tower, or says that it cannot" % [isle, pad])
	t.check(hidden > 0, "%d towers behind a hill" % hidden)
