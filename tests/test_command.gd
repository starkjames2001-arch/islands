class_name TestCommand
extends RefCounted
## The one order of the player, and the building place that the game picks.

var t: Object


func test_move_and_group() -> void:
	var s: Sim = t.quiet()
	var units: Array[Ent] = []
	for i in 5:
		units.append(s.add_unit("tank", 0, 300.0 + i * 8.0, 700.0, 0.0))
	t.same(s.command(0, units, 420.0, 700.0), "", "move")
	t.same(units[0].order.t, "move", "order")
	t.run(s, 25.0)
	for u in units:
		t.check(u.dist_xz(420.0, 700.0) < 25.0, "near the place: %.0f" % u.dist_xz(420.0, 700.0))
	t.same(s.command(0, [], 0.0, 0.0), "Select a unit first.", "nothing selected")


func test_units_in_the_bay_launch_alone() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	var at := s.island("cinder")
	c.x = 300.0
	c.z = 660.0
	var tank := c.bay[0]
	var boat := c.bay[3]
	t.same(s.command(0, [tank, boat], at.x, at.z), "", "take the island")
	t.same(tank.next.size(), 1, "the order waits")
	t.run(s, 3.0)
	t.check(not tank.aboard and s.by_id.has(tank.id), "outside")
	t.same(c.bay.size(), 2, "the others stay inside")
	t.check(t.until(s, 150.0, func() -> bool: return at.owner == 0) > 0.0, "the island is ours")
	t.run(s, 5.0)
	t.same(tank.order.t, "idle", "the tank guards it")
	t.check(at.depth(tank.x, tank.z) > 0.0, "on land")


func test_change_of_mind_in_the_bay() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	var all: Array = c.bay.duplicate()
	s.command(0, all, 440.0, 512.0)
	s.step()
	t.same(s.command(0, all.slice(2), c.x, c.z, c), "", "back")
	t.check(all[3].aboard and all[3].next.is_empty() and c.bay.has(all[3]), "it stays inside")


func test_take_island_with_towers() -> void:
	var s: Sim = t.quiet()
	var at := s.island("foundry")
	var units: Array[Ent] = []
	for i in 4:
		units.append(s.add_unit("tank", 0, at.x - 170.0, at.z - 12.0 + i * 8.0, 0.0))
	units.append(s.add_unit("gunboat", 0, at.x - 180.0, at.z + 30.0, 0.0))
	t.same(s.command(0, units, at.x + 20.0, at.z), "", "take it")
	t.same(units[0].order.t, "take", "order")
	t.check(t.until(s, 150.0, func() -> bool: return at.owner == 0) > 0.0, "ours")


func test_gunboat_attacks_towers_from_the_coast() -> void:
	var s: Sim = t.quiet()
	var at := s.island("harrow")
	var boats: Array[Ent] = []
	for i in 4:
		boats.append(s.add_unit("gunboat", 0, at.x - 190.0, at.z - 15.0 + i * 10.0, 0.0))
	t.same(s.command(0, boats, at.x, at.z), "", "attack from the water")
	t.run(s, 70.0)
	var towers := at.buildings.filter(func(b: Ent) -> bool: return b.type == "tower").size()
	t.check(towers < 2, "towers that are left: %d" % towers)
	for u in boats:
		t.check(at.depth(u.x, u.z) < 1.0, "boats stay in the water")


func test_robot_tank_goes_to_the_command_building() -> void:
	var s: Sim = t.quiet()
	var at := s.island("cinder")
	var u := s.add_unit("tank", 0, at.x - 120.0, at.z, 0.0)
	u.set_kit("robots")
	t.same(s.command(0, [u], at.x - 40.0, at.z), "", "go")
	t.check(t.until(s, 40.0, func() -> bool: return at.owner == 0) > 0.0, "robots take it fast")
	at.owner = 1
	t.check(s.command(0, [u], at.x, at.z).begins_with("This tank has no robots left"), "empty")


func test_attack_and_board() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	var u := s.add_unit("tank", 0, c.x + 90.0, c.z, 0.0)
	var foe := s.add_unit("tank", 1, c.x + 160.0, c.z, 0.0)
	t.same(s.command(0, [u], foe.x, foe.z, foe), "", "attack")
	t.same(u.order, {"t": "attack", "target": foe.id}, "order")
	t.same(s.command(0, [u], c.x, c.z, c), "", "come back")
	t.check(t.until(s, 20.0, func() -> bool: return u.aboard) > 0.0, "inside again")


func test_enemy_tower_then_the_island() -> void:
	var s: Sim = t.quiet()
	var at := s.island("foundry")
	var u := s.add_unit("tank", 0, at.x - 150.0, at.z, 0.0)
	var tower := at.buildings[0]
	t.same(s.command(0, [u], tower.x, tower.z, tower), "", "attack the tower")
	t.same(u.order.t, "attack", "first the tower")
	t.same(u.next[0].t, "take", "then the island")


func test_scouts_and_strikers() -> void:
	var s: Sim = t.quiet()
	var at := s.island("harrow")
	var scout := s.add_unit("scout", 0, 500.0, 400.0, 0.0)
	var striker := s.add_unit("striker", 0, 500.0, 420.0, 0.0)
	t.same(s.command(0, [scout, striker], at.x, at.z), "", "fly there")
	t.same(scout.order.t, "move", "the scout looks")
	t.same(striker.order.t, "move", "no known target: the striker looks too")
	at.buildings[0].known = true
	s.command(0, [striker], at.x, at.z)
	t.same(striker.order.t, "attack", "the striker attacks a known tower")
	striker.set_kit("torpedo")
	t.check(s.command(0, [striker], at.x, at.z).begins_with("Torpedoes hit ships only"), "wrong weapon")


func test_shield_and_barges() -> void:
	var s: Sim = t.quiet()
	var foe := s.carrier(1)
	var boat := s.add_unit("gunboat", 0, 600.0, 640.0, 0.0)
	t.same(s.command(0, [boat], foe.x, foe.z, foe), MissileRules.SHIELD, "shield")
	var barge := s.add_unit("barge", 0, 600.0, 660.0, 0.0)
	t.check(s.command(0, [barge], 800.0, 280.0) != "", "a barge takes no island")
	t.same(s.command(0, [barge, boat], 800.0, 280.0), "", "but the gunboat does")
	t.same(boat.order.t, "take", "gunboat")
	t.same(barge.order.t, "idle", "the barge works on")


func test_lifter() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	var at := s.island("cinder")
	var u := s.add_unit("lifter", 0, 0.0, 0.0, 0.0)
	FlightRules.to_deck(s, u)
	t.same(s.command(0, [u], at.x + 30.0, at.z), "", "bring a tank")
	t.same(u.order.t, "drop", "order")
	var low := [99.0]
	var time: float = t.until(s, 60.0, func() -> bool:
		if not u.deck:
			low[0] = minf(low[0], u.alt)
		return s.events.any(func(e: Dictionary) -> bool: return e.type == "dropped"))
	t.check(time > 0.0, "the tank is there")
	t.check(low[0] < 6.0, "it goes down to the ground: %.1f" % low[0])
	var tank: Ent = s.ent(s.events.filter(func(e: Dictionary) -> bool: return e.type == "dropped")[0].id)
	t.same(tank.kit, "robots", "robots go first")
	t.check(s.command(0, [u], 200.0, 200.0) == "", "over the water it only flies")
	s.command(0, [tank], tank.x + 5.0, tank.z)
	t.same(s.command(0, [u], tank.x, tank.z, tank), "", "bring it back")
	t.check(t.until(s, 120.0, func() -> bool: return u.deck and u.slung == null and tank.aboard) > 0.0, "both are home")
	c.bay.clear()
	t.same(s.command(0, [u], at.x, at.z), "The lifter needs a tank on board the carrier.", "no tank")


func test_too_far() -> void:
	var s: Sim = t.quiet()
	var u := s.add_unit("lifter", 0, 0.0, 0.0, 0.0)
	FlightRules.to_deck(s, u)
	s.step()
	t.check(s.command(0, [u], 2064.0, 1104.0).begins_with("Too far for the lifter"), "reason in words")
	t.same(u.order.t, "idle", "no order")


func test_carrier() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	var at := s.island("harrow")
	t.same(s.command(0, [c], at.x, at.z), "", "sail there")
	t.same(c.order.t, "move", "it does not drive on land")
	t.check(at.dist_xz(c.order.x, c.order.z) > at.r + 80.0, "it stops before the guns")


func test_add_makes_a_route() -> void:
	var s: Sim = t.quiet()
	var u := s.add_unit("gunboat", 0, 300.0, 700.0, 0.0)
	s.command(0, [u], 340.0, 700.0)
	s.command(0, [u], 340.0, 740.0, null, true)
	t.same(u.next.size(), 1, "one more place")
	t.run(s, 9.0)
	t.near(u.z, 740.0, 4.0, "the second place")


func test_squad_in_the_bay() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	var all: Array = c.bay.duplicate()
	t.same(s.squads.make(all), "", "a squad on board")
	t.same(s.command(0, all, 440.0, 512.0), "", "one order")
	t.check(t.until(s, 250.0, func() -> bool: return s.island("cinder").owner == 0) > 0.0, "it takes Cinder")
	t.check(c.bay.is_empty(), "all went out")


func test_build() -> void:
	var s: Sim = t.quiet()
	var at := s.island("cinder")
	t.same(s.build(0, at, "pump"), "Take this island first.", "not ours")
	at.owner = 0
	t.same(s.build(0, at, "pump"), "", "pump")
	t.same(s.build(0, at, "pump"), "Cinder already has a supply depot.", "one pump")
	t.same(s.build(0, at, "tower"), "", "tower")
	t.same(s.build(0, at, "tower"), "", "second tower")
	var towers := at.buildings.filter(func(b: Ent) -> bool: return b.type == "tower")
	t.check(towers[0].dist_to(towers[1]) > 50.0, "space between them")
	t.check(towers[0].dist_xz(at.dock_at.x, at.dock_at.y) < at.buildings[0].dist_xz(at.dock_at.x, at.dock_at.y), "towers stand at the front")
	t.run(s, 9.0)
	t.near(at.buildings[0].prog, 1.0, 0.001, "ready")
	s.sides[0].steel = 2.0
	t.same(s.build(0, at, "factory"), "You need 12 Steel.", "no steel")
	s.sides[0].steel = 200.0
	s.add_unit("tank", 1, at.x, at.z + 40.0, 0.0)
	t.same(s.build(0, at, "factory"), "You cannot build: an enemy tank is too near. Send your tanks.", "battle")
	t.check("gunboats" in Orders.too_near(s.add_unit("gunboat", 1, at.x + 90.0, at.z, 0.0)), "a gunboat needs another answer")
