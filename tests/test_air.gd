class_name TestAir
extends RefCounted
## Aircraft: take off, do the order, come home and land. Also many of them at the same time.

var t: Object


func test_cycle() -> void:
	var s: Sim = t.quiet()
	var at := s.island("foundry")
	var c := s.carrier(0)
	c.x = 400.0
	c.z = 850.0
	var u := s.add_unit("striker", 0, 0.0, 0.0, 0.0)
	u.hp_max = 400.0 # the guns of the island must not decide this test
	u.hp = 400.0
	FlightRules.to_deck(s, u)
	t.same(u.alt, Rules.deck(0).alt, "on the deck")
	var tower := at.buildings[0]
	t.same(s.command(0, [u], tower.x, tower.z, tower), "", "attack")
	t.check(t.until(s, 25.0, func() -> bool: return not u.deck) > 0.0, "take-off")
	t.near(u.alt, Rules.deck(0).alt, 1.5, "it leaves the deck at its height")
	t.run(s, 5.0)
	t.near(u.alt, Rules.CRUISE_ALT, 6.0, "cruise")
	t.check(t.until(s, 40.0, func() -> bool: return u.ammo < 1.0) > 0.0, "it fires all rockets")
	t.check(tower.hp < tower.hp_max, "the tower is hit")
	t.check(t.until(s, 90.0, func() -> bool: return u.deck) > 0.0, "it lands")
	t.near(u.alt, Rules.deck(0).alt, 2.5, "at the height of the deck")
	t.check(t.until(s, 30.0, func() -> bool: return u.deck and u.ammo >= 4.0) > 0.0, "new rockets")


func test_height_is_smooth() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	s.order([c], {"t": "move", "x": 500.0, "z": 700.0})
	var u: Ent = s.units.filter(func(e: Ent) -> bool: return e.type == "scout" and e.side == 0)[0]
	var lifter := s.add_unit("lifter", 0, 0.0, 0.0, 0.0)
	FlightRules.to_deck(s, lifter)
	s.step()
	s.order([u], {"t": "move", "x": 500.0, "z": 500.0})
	s.order([lifter], {"t": "drop", "x": 440.0, "z": 530.0})
	var steepest := 0.0
	var fastest := 0.0
	for i in 1500:
		s.step()
		for e: Ent in [u, lifter]:
			steepest = maxf(steepest, absf(e.alt - e.palt) / Sim.DT)
			fastest = maxf(fastest, Rules.dist(e.x, e.z, e.px, e.pz) / Sim.DT)
	t.check(steepest < 21.0, "up and down: %.1f m/s" % steepest)
	t.check(fastest < 90.0, "no jumps on the map: %.1f m/s" % fastest)


## Many aircraft with random orders in a sailing, turning war. No aircraft may get stuck.
func test_busy_deck() -> void:
	for k in 2:
		var s := Sim.new("normal", 131 + k * 131, true)
		var c := s.carrier(0)
		for type: String in ["lifter", "lifter", "striker", "striker", "striker", "striker", "scout", "lifter"]:
			FlightRules.to_deck(s, s.add_unit(type, 0, 0.0, 0.0, 0.0))
		var dice := RandomNumberGenerator.new()
		dice.seed = k + 5
		var since := {}
		for i in 5000:
			if s.over != null:
				break
			_random_orders(s, dice)
			s.step()
			c.hp = maxf(c.hp, 900.0)
			for e in s.events:
				if e.type == "dropped" and s.by_id.has(e.id):
					var tank := s.ent(e.id)
					t.check(s.island_at(tank.x, tank.z) != null, "tank in the sea at %.0f" % s.t)
			s.events.clear()
			_look_at_deck(s, since)


func _random_orders(s: Sim, dice: RandomNumberGenerator) -> void:
	if dice.randf() > 0.02:
		return
	var planes: Array = s.own_units[0].filter(func(u: Ent) -> bool: return u.flies)
	if planes.is_empty():
		return
	var u: Ent = planes[dice.randi() % planes.size()]
	var at := s.islands[dice.randi() % 12]
	var foes: Array = s.own_units[1] + s.buildings
	var foe: Ent = foes[dice.randi() % foes.size()]
	match dice.randi() % 4:
		0:
			s.command(0, [u], foe.x, foe.z, foe)
		1:
			s.command(0, [u], at.x + 30.0, at.z)
		2:
			s.command(0, [u], at.x + 300.0, at.z, null, true)
		3:
			s.command(0, [u], 0.0, 0.0, s.carrier(0))


func _look_at_deck(s: Sim, since: Dictionary) -> void:
	for side in 2:
		var moving := 0
		var spots := {}
		for u: Ent in s.own_units[side]:
			if not u.flies:
				continue
			t.check(is_finite(u.x + u.z + u.alt + u.a), "a number is broken")
			if u.deck and u.ph in ["taxi", "turn", "run", "stop"]:
				moving += 1
			if u.deck and u.ph == "":
				t.check(not spots.has(u.spot), "two aircraft at one place, %.0f" % s.t)
				spots[u.spot] = true
			var state := "%s %s %d %s" % [u.deck, u.ph, u.app, u.back]
			if not since.has(u.id) or since[u.id][0] != state:
				since[u.id] = [state, s.t]
			var time: float = s.t - since[u.id][1]
			t.check(not (u.deck and u.ph != "" and time > 25.0), "stuck on the deck: %s" % state)
			t.check(not (u.app == 2 and not u.deck and time > 16.0), "stuck in the approach")
			t.check(u.air > -90.0, "it flies without fuel")
		t.check(moving <= 1, "two aircraft on the runway")
