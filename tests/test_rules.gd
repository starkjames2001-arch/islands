class_name TestRules
extends RefCounted
## The start of a war, goods, weapons, islands and ships.

var t: Object


func test_same_random_numbers_as_browser() -> void:
	var s := Sim.new("")
	s._dice = 77
	for i in 5:
		s.rnd()
	t.same(s._dice, 1752987648, "after 5")
	for i in 995:
		s.rnd()
	t.same(s._dice, 85109248, "after 1000")


func test_same_weather_as_browser() -> void:
	for row: Array in [
		[200.0, 77, "clear", "clear", 1.0, 0.25],
		[500.0, 77, "cloud", "clear", 1.0, 0.4],
		[900.0, 154, "fog", "cloud", 0.6, 0.1],
		[1300.0, 231, "cloud", "cloud", 1.0, 0.4],
		[777.7, 99, "cloud", "clear", 1.0, 0.338668171081892],
		[1500.0, 3, "clear", "rain", 1.0, 0.25],
	]:
		var w := WeatherRules.at(row[0], row[1])
		t.same([w.id, w.from], [row[2], row[3]], "weather at %s" % row[0])
		t.near(w.sight, row[4], 1e-9, "sight")
		t.near(w.wind, row[5], 1e-9, "wind")


func test_start() -> void:
	var s := Sim.new("normal", 7)
	t.same(s.islands.size(), 12, "islands")
	t.same(s.count(0), 6, "own units")
	t.same(s.count(0, "robots"), 1, "robot tanks")
	t.same(s.carrier(0).bay.size(), 5, "in the bay")
	t.check(s.shielded(s.carrier(1)), "the enemy carrier has a shield")
	t.same(s.leaders.size(), 1, "the side of the player has no leader")
	for one in s.islands:
		t.same(one.pads.size(), 8, "pads")


func test_no_crew_for_player() -> void:
	var s := Sim.new("hard", 21)
	var spoke := 0
	for i in 4000:
		s.step()
		for e in s.events:
			if e.type == "say" and e.who == "Vik":
				spoke += 1
		s.events.clear()
	t.same(spoke, 0, "lines of the leader")
	t.same(s.units.filter(func(u: Ent) -> bool: return u.side == 0 and u.led).size(), 0, "units with a leader")
	t.same(s.carrier(0).bay.size(), 5, "nobody launched the units of the player")


func test_train_and_cancel() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	t.same(s.train(c, "tank"), "", "train")
	t.near(s.sides[0].steel, 494.0, 0.001, "price")
	t.same(s.cancel(c, 0), "", "cancel")
	t.near(s.sides[0].steel, 500.0, 0.001, "money back")
	s.train(c, "tank")
	t.run(s, 9.5)
	t.same(c.bay.size(), 6, "the tank is in the bay")
	s.sides[0].steel = 1.0
	t.same(s.train(c, "tank"), "You need 6 Steel.", "no steel")
	s.sides[0].steel = 500.0
	for i in 6:
		s.train(c, "missile")
	t.same(s.train(c, "tank"), "", "4 missiles are the limit")
	t.check(s.train(c, "missile") != "", "missile store is full")
	var factory := s.place("factory", 0, s.island("cinder"), 0, true)
	t.same(s.train(factory, "scout"), "Only the carrier builds aircraft.", "no planes in a factory")


func test_manpower() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	s.sides[0].men = 4.0
	t.same(s.train(c, "tank"), "", "a tank")
	t.near(s.sides[0].men, 1.0, 0.001, "3 people")
	t.same(s.train(c, "tank"), "You need 3 Manpower.", "nobody is left")
	t.same(s.train(c, "scout"), "", "one person can fly")
	s.cancel(c, 0)
	t.near(s.sides[0].men, 3.0, 0.001, "the people of the tank are back")
	var camp := s.island("saltmarsh")
	camp.owner = 0
	s.place("pump", 0, camp, 0, true)
	t.run(s, 180.0)
	t.check(s.sides[0].men > 3.0 + 6.0 + 4.0, "people came by boat: %.1f" % s.sides[0].men)
	for i in SupplyRules.MOST:
		s.add_unit("tank", 0, 200.0 + i * 9.0, 700.0, 0.0)
	t.check(s.train(c, "tank").contains("more than"), "limit")


func test_kits_and_power() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	s.set_kit(0, "tank", "robots")
	t.same(c.bay.filter(func(u: Ent) -> bool: return u.kit == "robots").size(), 2, "one more robot tank each time")
	s.set_kit(0, "gunboat", "torpedo")
	t.same(c.bay[3].spec.range, 95.0, "range of torpedoes")
	t.check(s.set_kit(0, "tank", "bomb") != "", "wrong kit")
	t.check(s.set_power(0, "engine", 1), "more power")
	t.same(c.sys.engine.power, 3, "engine")
	var sum := 0
	for part: Dictionary in c.sys.values():
		sum += part.power
	t.same(sum, Rules.POWER, "the sum stays")
	# a broken system gives first, also when others have more. What the screen says before the click is what happens
	for key: String in c.sys:
		c.sys[key].power = {"engine": 3, "repair": 1, "radar": 2, "guns": 2}[key]
	c.sys.guns.out = true
	var said := CarrierRules.power_after(c, "repair", 4)
	t.same(said, {"engine": 2, "repair": 4, "radar": 2, "guns": 0}, "two from the broken weapons, then one from the engine")
	for i in 3:
		s.set_power(0, "repair", 1)
	t.same(c.sys.keys().map(func(k: String) -> int: return c.sys[k].power), c.sys.keys().map(func(k: String) -> int: return said[k]), "as it said")
	t.check(not s.set_power(0, "repair", 1), "4 is the most")
	t.same(CarrierRules.power_after(c, "repair", 3).repair, 3, "less takes nothing from others")


func test_tanks_take_island() -> void:
	var s: Sim = t.quiet()
	var at := s.island("cinder")
	s.add_unit("tank", 0, at.x + 15.0, at.z, 0.0)
	var time: float = t.until(s, 60.0, func() -> bool: return at.owner == 0)
	t.near(time, 40.0, 1.0, "one tank needs 40 s")
	t.same(at.known, 0, "the player knows it")


func test_robots_take_island_with_towers() -> void:
	var s: Sim = t.quiet()
	var at := s.island("foundry")
	var u := s.add_unit("tank", 0, at.x + 30.0, at.z + 5.0, 0.0)
	u.set_kit("robots")
	u.hp_max = 5000.0
	u.hp = 5000.0
	s.step()
	t.same(s.units.filter(func(r: Ent) -> bool: return r.type == "robot").size(), 4, "4 robots")
	for r in s.units:
		if r.type == "robot":
			r.hp = 5000.0
	var time: float = t.until(s, 40.0, func() -> bool: return at.owner == 0)
	t.check(time > 8.0 and time < 20.0, "robots need 8 to 20 s, got %.1f" % time)
	t.check(at.buildings.any(func(b: Ent) -> bool: return b.type == "tower" and b.side == 0), "the tower changes its side")


func test_prize() -> void:
	var s: Sim = t.quiet()
	var at := s.island("tern")
	t.remove_guns(s, at)
	for i in 3:
		s.add_unit("tank", 0, at.x + 15.0, at.z + i * 7.0 - 7.0, 0.0)
	t.check(t.until(s, 40.0, func() -> bool: return at.owner == 0) > 0.0, "tern is ours")
	t.check(s.sides[0].has_prize("fuel"), "the prize")
	s.step()
	for u in s.units:
		if u.type == "scout" and u.side == 0:
			t.near(u.spec.air, 95.0 * 1.4, 0.01, "more fuel")


func test_barge_brings_goods() -> void:
	var s: Sim = t.quiet()
	var at := s.island("cinder")
	at.owner = 0
	s.place("pump", 0, at, 0, true)
	at.stock = 40.0
	s.sides[0].fuel = 0.0
	t.run(s, 120.0)
	t.check(s.sides[0].fuel > 25.0, "fuel after 2 minutes: %.1f" % s.sides[0].fuel)


func test_missile_and_decoys() -> void:
	var s: Sim = t.quiet()
	var tower := s.island("foundry").buildings[0]
	t.same(s.fire_missile(0, s.carrier(1).id), MissileRules.SHIELD, "shield")
	t.same(s.fire_missile(0, tower.id), "", "fire")
	t.same(s.fire_missile(0, tower.id), "The missile launcher is loading.", "loading")
	t.check(t.until(s, 20.0, func() -> bool: return tower.hp <= 0.0) > 0.0, "the tower is gone")
	t.same(s.steer_missile(0, 740.0, 850.0), "", "steer")
	var m := s.missiles[0]
	t.run(s, 1.0)
	t.check(m.px != m.x and m.alt > 12.5, "the missile has a last place and climbs")
	t.check(s.decoys(0), "decoys")


func test_spot_fire() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	var boat := s.add_unit("gunboat", 1, c.x + 400.0, c.z, 0.0)
	t.same(s.spot_fire(0, boat.id), "", "fire")
	t.same(s.spot_fire(0, boat.id), "The deck gun is loading.", "loading")
	t.run(s, 8.0)
	t.check(boat.hp < boat.hp_max, "the boat is hit")


func test_torpedo_hits_ship() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	var barge := s.add_unit("barge", 1, c.x + 20.0, c.z - 330.0, 0.0)
	t.same(s.fire_torp(0, c.bearing(barge)), "", "fire")
	t.same(s.torps.size(), 1, "in the water")
	t.check(t.until(s, 30.0, func() -> bool: return barge.hp <= 0.0) > 0.0, "the barge is gone")
	t.check(s.drop_noise(0), "noisemaker")
	t.same(s.noise.size(), 1, "noise")


func test_ships_go_around_islands() -> void:
	var s: Sim = t.quiet()
	var way := s.nav.path(330.0, 512.0, 560.0, 512.0) # Cinder is between
	t.check(way.size() >= 2, "corners")
	var from := Vector2(330.0, 512.0)
	for p in way:
		t.check(s.nav.is_clear(from.x, from.y, p.x, p.y), "water on each part")
		from = p
	t.same(way[-1], Vector2(560.0, 512.0), "the end")


func test_seen_is_not_everything() -> void:
	var s: Sim = t.quiet()
	t.check(not s.visible(s.carrier(1)), "the enemy carrier is far away")
	t.check(s.visible(s.carrier(0)), "own ship")
	SpotRules.mark(s, s.carrier(1).id)
	t.check(s.visible(s.carrier(1)), "marked by a camera")


func test_squad_takes_island() -> void:
	var s: Sim = t.quiet("normal", 138)
	var at := s.island("harrow")
	at.owner = 1
	for b in at.buildings:
		b.side = 1
		b.known = true
	s.version += 1
	var members: Array[Ent] = []
	for i in 6:
		var type := "tank" if i < 4 else "gunboat"
		members.append(s.add_unit(type, 0, 560.0 + (i % 3) * 9.0, 280.0 + floorf(i / 3.0) * 9.0, 0.0))
	t.same(s.squads.make(members), "", "make")
	t.same(members[0].squad, "Alpha", "name")
	t.same(s.command(0, members, at.x, at.z), "", "one order for the squad")
	t.same(s.squads.find("Alpha").kind, "attack", "the squad attacks")
	t.check(t.until(s, 300.0, func() -> bool: return at.owner == 0) > 0.0, "the squad takes Harrow")
	t.same(s.squads.make([members[0]]), "Select 2 or more tanks, soldiers or gunboats for a squad.", "too few")


func test_no_leaks() -> void:
	var s := Sim.new("normal", 5, true)
	t.run(s, 60.0)
	var ref: WeakRef = weakref(s)
	var unit: WeakRef = weakref(s.units[0])
	s = null
	t.check(ref.get_ref() == null, "the war is free")
	t.check(unit.get_ref() == null, "its units are free")


func test_speed() -> void:
	var s := Sim.new("hard", 9, true)
	t.run(s, 200.0)
	# a large battle: 110 units
	for i in 80:
		var side := i % 2
		var type: String = ["tank", "gunboat", "tank", "striker"][i / 2 % 4]
		var at := s.islands[i % 12]
		var u := s.add_unit(type, side, at.dock_at.x + i % 7 * 5.0, at.dock_at.y + i % 5 * 5.0, 0.0)
		if u.flies:
			u.order = {"t": "guard"}
	var units := s.units.size()
	var began := Time.get_ticks_usec()
	for i in 300:
		s.step()
	var cost := (Time.get_ticks_usec() - began) / 300000.0
	print("  %d units, %.2f ms each step" % [units, cost])
	t.check(cost < 8.0, "a step takes %.2f ms" % cost)
