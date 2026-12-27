class_name TestRefit
extends RefCounted
## Shipbuilding: places, jobs, what each thing does, steel, and damage.

var t: Object


## A war without the enemy commander, on the wreck of the start.
static func _wreck(steel := 400.0) -> Sim:
	var s := Sim.new("normal", 7)
	s.brains.clear()
	var r := s.sides[0].refit
	s.sides[0].steel = steel
	s.sides[0].fuel = 200.0
	return s


## The Steel without what the ship made alone since the start.
static func _bought(s: Sim) -> float:
	return s.sides[0].steel - s.t * SupplyRules.ON_BOARD.steel / 60.0


## All islands that a thing needs.
static func _hold(s: Sim, ids: Array) -> void:
	for id: String in ids:
		s.island(id).owner = 0


## Puts a thing there at once.
static func _put(s: Sim, slot: String, item: String, mark := "") -> void:
	var one: Dictionary = s.sides[0].refit.slots[slot]
	one.state = "ok"
	one.item = item
	one.mark = mark
	one.hp = 100.0
	one.on = true
	RefitRules._plug_in(s, one)
	RefitRules.refresh(s)


static func _slot(s: Sim, id: String) -> Dictionary:
	return s.sides[0].refit.slots[id]


func test_next_mark() -> void:
	var s := _wreck()
	var r := s.sides[0].refit
	t.same(UiPlace.next_mark(r, "mast"), "", "no upgrade yet: no advice")
	_put(s, "star_room", "workshop", "shell_shop")
	t.same(UiPlace.next_mark(r, "mast"), "gun_radar", "one for a gun ship")
	t.same(UiPlace.next_mark(r, "stores"), "", "stores have none for a gun ship")
	_put(s, "bow_mount", "mast", "search_radar")
	t.same([UiPlace.next_mark(r, "big_engine"), UiPlace.next_mark(r, "stores")], ["race_engine", "flight_store"], "one of each: both go on")


func test_refit_start() -> void:
	var s := Sim.new("normal", 7)
	var r := s.sides[0].refit
	t.check(s.sides[1].refit == null, "the enemy has a normal ship")
	for id: String in RefitRules.SLOTS:
		t.same([r.slots[id].state, r.slots[id].item], RefitRules.SLOTS[id].start, id)
		t.check(RefitRules.SLOTS[id].place in CrewRules.PLACES, "%s: a real place" % id)
		t.check(id in RefitRules.FIRST, "%s gets people" % id)
	t.same(s.carrier(0).gun, "light_gun", "the old gun")
	t.check(s.carrier(1).spec.dmg > s.carrier(0).spec.dmg, "weaker than the gun of the enemy")
	# one useful thing at once, and one more after the first rests are gone
	t.same(RefitRules.order(s, "fore_star", "build", "workshop"), "", "a workshop at once")
	t.check(RefitRules.can(s, "bow_mount", "build", "tubes") != "", "not both")
	t.same(RefitRules.order(s, "port_room", "clear"), "", "clear")
	t.check(t.until(s, 200.0, func() -> bool: return r.queue.is_empty()) > 0.0, "both are done")
	t.same(RefitRules.order(s, "port_room", "build", "sick_bay"), "", "the second thing")


func test_refit_first_job() -> void:
	for row: Array in [["port_room", "clear", ""], ["fore_star", "build", "workshop"], ["bow_mount", "build", "tubes"], ["star_room", "open", ""], ["hull", "build", "plates"]]:
		var s := _wreck()
		t.run(s, 20.0)
		t.same(RefitRules.order(s, row[0], row[1], row[2]), "", row[0])
		var time: float = t.until(s, 200.0, func() -> bool: return s.sides[0].refit.queue.is_empty())
		print("  %s %s: %.0f s" % [row[1], row[2], time])
		t.check(time > 15.0 and time < 75.0, "%s %s takes %.0f s" % [row[0], row[1], time])
		var done: Array = t.took_events(s, "refit")
		t.check(done.size() == 1 and done[0].slot == row[0] and done[0].text != "", "one message")


func test_refit_people_build() -> void:
	var s := _wreck()
	RefitRules.order(s, "bow_mount", "build", "tubes")
	var r := s.sides[0].refit
	t.run(s, 5.0)
	var team := s.sides[0].crew.people.filter(func(p: Person) -> bool: return p.task == "build")
	t.check(team.size() == RefitRules.TEAM and team.all(func(p: Person) -> bool: return p.job == "engineer" and p.thing == "bow_mount"), "engineers go there")
	var slow := r.queue[0].done as float
	t.near(slow, 5.0 / 45.0 * RefitRules.ALONE, 0.005, "slow before they are there")
	var carried := false
	while not r.queue.is_empty() and s.t < 200.0:
		s.step()
		carried = carried or s.sides[0].crew.people.any(func(p: Person) -> bool: return p.task == "build" and p.target == 1)
	t.check(carried, "somebody gets steel from the dock")
	# nobody is left: the work goes on, but slowly
	s = _wreck()
	for p in s.sides[0].crew.people:
		if p.job in ["engineer", "soldier"]:
			p.hp = 0.0
			p.task = "dead"
	RefitRules.order(s, "bow_mount", "build", "tubes")
	var time: float = t.until(s, 400.0, func() -> bool: return s.sides[0].refit.queue.is_empty())
	t.near(time, 45.0 / RefitRules.ALONE, 2.0, "slow without engineers")


func test_refit_fire_first() -> void:
	var s := _wreck()
	RefitRules.order(s, "bow_mount", "build", "tubes")
	t.run(s, 1.0)
	var c := s.carrier(0)
	c.sys.engine.hp = 10.0
	c.sys.engine.out = true
	s.sides[0].crew.fires["gun_room"] = {"key": "guns", "heat": 0.4, "since": s.t}
	t.run(s, 1.0)
	var tasks := s.sides[0].crew.people.map(func(p: Person) -> String: return p.task)
	t.check(tasks.count("fire") >= 3 and tasks.count("repair") >= 3 and tasks.count("build") == 0, "the fire and the engine first")


func test_refit_workshop() -> void:
	var s := _wreck()
	t.near(RefitRules.work_speed(s, "bow_mount"), RefitRules.ALONE, 0.001, "nobody")
	_put(s, "star_room", "workshop")
	t.near(RefitRules.work_speed(s, "bow_mount"), RefitRules.ALONE * 1.5, 0.001, "50% faster")
	var c := s.carrier(0)
	var rate: float = CarrierRules.rate(c, "repair") / CarrierRules.POWER_RATE.repair[c.sys.repair.power]
	t.near(rate, 1.5, 0.001, "repairs too")


func test_refit_weight_and_engine() -> void:
	var s := _wreck()
	var c := s.carrier(0)
	t.near(c.ship.engine, 1.0, 0.001, "a light ship is fast")
	_put(s, "hull", "armour")
	t.near(c.ship.engine, 170.0 / 252.0, 0.001, "heavy")
	t.near(RefitRules.stats(s).speed, c.ship.engine, 0.001, "stats")
	t.near(RefitRules.stats(s, "engine", "big_engine").speed, 1.0, 0.001, "as if the large engine stood there")
	s.sail_to(900.0, 700.0)
	t.run(s, 40.0)
	var slow := c.sp
	_put(s, "engine", "big_engine")
	t.run(s, 15.0)
	t.check(c.sp > slow * 1.1, "the large engine pushes more: %.1f, then %.1f" % [slow, c.sp])
	# no Fuel: like the old engine
	s.sides[0].fuel = -50.0
	s.sides[0].fuel = 0.0
	RefitRules.refresh(s)
	t.same(_slot(s, "engine").stop, "fuel", "no Fuel")
	t.near(RefitRules.stats(s).lift, 170.0, 0.001, "like the old one")
	s.sides[0].fuel = 50.0
	RefitRules.refresh(s)
	t.near(RefitRules.stats(s).lift, 340.0, 0.001, "and back")
	_slot(s, "engine").state = "wreck"
	RefitRules.refresh(s)
	t.near(RefitRules.stats(s).lift, RefitRules.NO_ENGINE, 0.001, "no engine")


func test_refit_fuel() -> void:
	var s := _wreck()
	_put(s, "aft_star", "generator")
	_put(s, "engine", "big_engine")
	var before := s.sides[0].fuel
	t.run(s, 60.0)
	t.near(before + SupplyRules.ON_BOARD.fuel - s.sides[0].fuel, 4.5, 0.05, "Fuel each minute")
	t.near(RefitRules.stats(s).fuel, 4.5, 0.001, "stats")


func test_refit_power() -> void:
	var s := _wreck()
	var c := s.carrier(0)
	t.same(RefitRules.stats(s).power, 8, "8 units")
	_put(s, "deck_mount", "launcher")
	t.same([RefitRules._system_power(c), c.power_max], [7, 7], "a system gives one unit")
	t.check(RefitRules.works(s, "deck_mount") > 0.99, "the launcher has power")
	t.check(s.set_power(0, "engine", 1), "more for the engine")
	t.same(RefitRules._system_power(c), 7, "it comes from another system")
	_put(s, "aft_star", "generator")
	t.same(c.power_max, 10, "a generator")
	for key: String in ["guns", "guns", "radar", "repair"]:
		if RefitRules._system_power(c) < 10:
			s.set_power(0, key, 1)
	t.same(RefitRules._system_power(c), 10, "all in use")
	s.events.clear()
	# the generator stops: the launcher too, and the systems share the rest
	RefitRules.switch(s, "aft_star", false)
	t.same(_slot(s, "deck_mount").stop, "power", "no power for the launcher")
	t.same(t.took_events(s, "power_out").size(), 1, "one message")
	t.same(RefitRules._system_power(c), 8, "the systems")
	s.set_power(0, "guns", -1)
	RefitRules.refresh(s)
	t.same(_slot(s, "deck_mount").stop, "", "one unit is free again")
	# the newest thing stops first
	_put(s, "aft_star", "generator")
	s.t += 5.0
	_put(s, "bow_mount", "mast")
	while RefitRules._system_power(c) < c.power_max:
		s.set_power(0, "repair" if c.sys.repair.power < 4 else "engine", 1)
	c.sys.radar.power += 1 # by force
	RefitRules.refresh(s)
	t.same([_slot(s, "deck_mount").stop, _slot(s, "bow_mount").stop], ["", "power"], "the newest one")


## What the screen says before the player pays is what really happens: for each thing, in each place, on different ships.
func test_refit_preview() -> void:
	var checked := 0
	for ship in ["start", "full", "low", "dry", "hurt"]:
		for slot: String in RefitRules.SLOTS:
			for item: String in RefitRules.ITEMS.keys() + [""]:
				if item != "" and RefitRules.SLOTS[slot].kind not in RefitRules.ITEMS[item].fits:
					continue
				var s := _ship_for(ship)
				_slot(s, slot).state = "empty"
				_slot(s, slot).item = ""
				RefitRules.refresh(s)
				if item == "":
					s = _ship_for(ship)
				var before := [str(s.carrier(0).sys), str(s.sides[0].refit.slots), s.events.size()]
				var said := RefitRules.after(s, slot, item)
				t.same([str(s.carrier(0).sys), str(s.sides[0].refit.slots), s.events.size()], before, "it changes nothing")
				if item != "":
					_put(s, slot, item)
				else:
					_slot(s, slot).state = "empty"
					_slot(s, slot).item = ""
					RefitRules.refresh(s)
				_same_ship(s, said, "%s: %s in %s" % [ship, item, slot])
				checked += 1
	t.check(checked > 200, "%d cases" % checked)
	# switch off and on, also a damaged thing
	for slot: String in RefitRules.SLOTS:
		var s := _ship_for("hurt")
		var one := _slot(s, slot)
		if one.state != "ok":
			continue
		var said := RefitRules.after(s, slot, one.item, one.hp, true)
		RefitRules.switch(s, slot, false)
		_same_ship(s, said, "off: " + slot)
		s.t += 3.0
		said = RefitRules.after(s, slot, one.item, one.hp)
		RefitRules.switch(s, slot, true)
		_same_ship(s, said, "on: " + slot)


static func _ship_for(kind: String) -> Sim:
	var s := _wreck()
	if kind == "start":
		return s
	for q: Array in [["port_room", "sick_bay"], ["star_room", "workshop"], ["aft_port", "generator"], ["aft_star", "magazine"], ["engine", "big_engine"], ["bow_gun", "heavy_gun"], ["bow_mount", "mast"], ["deck_mount", "launcher"], ["hull", "armour"], ["fore_port", "smelter"]]:
		s.t += 1.0
		_put(s, q[0], q[1])
	var c := s.carrier(0)
	match kind:
		"low": # each system has one unit, some things already stand still
			for key: String in c.sys:
				c.sys[key].power = 2 if key == "radar" else 1
			_slot(s, "aft_port").on = false
		"dry":
			s.sides[0].fuel = 0.0
		"hurt":
			for id: String in ["aft_port", "bow_gun", "engine", "bow_mount"]:
				_slot(s, id).hp = 40.0
			c.sys.repair.hp = 50.0
			for p in s.sides[0].crew.people:
				if p.job == "gunner" and p.id % 2 == 0:
					p.hp = 10.0
	RefitRules.refresh(s)
	return s


func _same_ship(s: Sim, said: Dictionary, text: String) -> void:
	var c := s.carrier(0)
	t.same(said.sys, RefitRules._units(c), text + ", power")
	t.same(said.power - said.gear, c.power_max, text + ", for the systems")
	t.check(said.free >= 0 and said.gear + RefitRules._sum(said.sys) <= said.power, text + ": never 9 of 8")
	var stops := []
	for id: String in RefitRules.SLOTS:
		if _slot(s, id).stop == "power":
			stops.append(id)
		t.same(said.manned[id], _slot(s, id).manned, "%s, people of %s" % [text, id])
	said.stops.sort()
	stops.sort()
	t.same(said.stops, stops, text + ", what stops")
	t.near(said.weight, RefitRules.stats(s).weight, 0.001, text + ", weight")
	t.near(said.fuel, RefitRules.stats(s).fuel, 0.001, text + ", Fuel")
	t.near(said.ship.engine, c.ship.engine, 0.001, text + ", speed")
	for key: String in said.rate:
		var real := CarrierRules.rate(c, key)
		t.near(maxf(said.rate[key], {"engine": 0.15, "radar": 90.0}.get(key, 0.0)), real, 0.001, "%s, %s" % [text, key])


## The message at the end says what is better and what is worse.
func test_refit_done_words() -> void:
	var s := _wreck()
	RefitRules.order(s, "bow_mount", "build", "mast")
	t.until(s, 200.0, func() -> bool: return s.sides[0].refit.queue.is_empty())
	t.same(t.took_events(s, "refit")[0].text, "Radar mast ready: the ship sees 300 → 405 m. Repair is slower: 100% → 50%.", "the mast")
	RefitRules.order(s, "deck_mount", "build", "flak")
	t.until(s, 200.0, func() -> bool: return s.sides[0].refit.queue.is_empty())
	t.same(t.took_events(s, "refit")[0].text, "Anti-air gun ready: it shoots down missiles and planes near the ship.", "a gun without power")
	for item: String in RefitRules.ITEMS:
		t.check(RefitRules.LOST.has(item) and (RefitRules.DONE.has(item) or item in ["mast", "magazine"]), item + " has its words")


func test_refit_short() -> void:
	var s := _wreck(8.0)
	t.same(RefitRules.short(s, "steel", 22.0), "14 Steel short: about 70 s", "with the income")
	t.same(RefitRules.short(s, "steel", 8.0), "", "enough")
	t.same(RefitRules.short(s, "men", 34.0), "20 Manpower short: about 10 min", "minutes")
	s.sides[0].fuel = 0.5
	_put(s, "aft_star", "generator")
	_put(s, "engine", "big_engine", "race_engine")
	_put(s, "fore_star", "smelter")
	t.same(RefitRules.short(s, "fuel", 2.0), "2 Fuel short. Take a Fuel island", "nothing comes in")
	t.same(RefitRules.blocks(s, "deck_mount", "build", "launcher"), PackedStringArray(["Needs a Steel island, for example Foundry", "26 Steel short: about 90 s"]), "all that is missing")
	_hold(s, ["foundry"])
	t.same(RefitRules.example(s, "steel"), "Harrow", "the next one")


func test_refit_problems() -> void:
	var s := _wreck()
	t.same(RefitRules.problems(s).size(), 0, "the old ship works")
	_put(s, "deck_mount", "launcher")
	_put(s, "hull", "armour")
	RefitRules.hurt(s, "deck_mount", 500.0)
	s.carrier(0).sys.radar.hp = 80.0
	s.carrier(0).sys.guns.out = true
	for p in s.sides[0].crew.people:
		if p.job == "gunner":
			p.hp = 0.0
			p.task = "dead"
	RefitRules.refresh(s)
	var list := RefitRules.problems(s)
	var bad := list.map(func(p: Dictionary) -> int: return p.bad)
	var sorted := bad.duplicate()
	sorted.sort()
	sorted.reverse()
	t.same(bad, sorted, "the worst first")
	t.same([list[0].slot, list[0].text], ["deck_mount", "Missile launcher: destroyed"], "a wreck")
	t.check(list.any(func(p: Dictionary) -> bool: return p.system == "guns" and p.bad == 2), "a broken system")
	t.check(list.any(func(p: Dictionary) -> bool: return p.system == "radar" and p.bad == 0), "a small damage")
	t.check(list.any(func(p: Dictionary) -> bool: return "too heavy" in p.text), "too heavy")
	t.check(list.any(func(p: Dictionary) -> bool: return p.slot == "bow_gun" and p.go == "crew"), "nobody at the gun")
	t.check(list.any(func(p: Dictionary) -> bool: return p.text == "4 people are dead"), "the dead")
	for p in list:
		for key: String in ["slot", "system", "text", "effect", "cure"]:
			t.check(p[key] is String and (p[key] != "" or key in ["slot", "system"]), "%s has %s" % [p.text, key])
	t.check(RefitRules.trouble(s, "deck_mount").begins_with("Destroyed. Repair it for 17 Steel"), "trouble() names the cure")
	s.sides[0].refit = null
	t.check(RefitRules.problems(s).size() > 0, "a war without shipbuilding")


func test_refit_people_needed() -> void:
	var s := _wreck()
	_put(s, "bow_gun", "heavy_gun")
	t.near(RefitRules.works(s, "bow_gun"), 1.0, 0.001, "two gunners")
	var c := s.carrier(0)
	t.near(c.hands.get("guns", 1.0), 1.0, 0.001, "they count for the weapons too")
	_put(s, "bow_mount", "flak")
	_put(s, "deck_mount", "flak")
	t.near(RefitRules.has(s, 0, "flak"), 3.0, 0.001, "4 gunners fill 5 posts: one is an expert")
	_put(s, "fore_star", "magazine")
	t.same(_slot(s, "bow_mount").manned, true, "the guns come first")
	t.same(_slot(s, "fore_star").manned, false, "nobody is left for the magazine")
	s.sides[0].crew.people.filter(func(p: Person) -> bool: return p.job == "gunner")[0].skill = 1.0
	RefitRules.refresh(s)
	t.same(_slot(s, "bow_mount").manned, false, "5 gunners are needed, there are 4")
	t.near(RefitRules.works(s, "deck_mount") + RefitRules.works(s, "bow_mount") + RefitRules.works(s, "roof_mount"), 2.5, 0.001, "one works at half")
	t.run(s, 40.0)
	t.check(s.sides[0].crew.people.any(func(p: Person) -> bool: return p.job == "gunner" and p.place == "bow"), "a gunner stands at the bow")
	RefitRules.switch(s, "deck_mount", false)
	t.near(RefitRules.has(s, 0, "flak"), 2.0, 0.001, "without it all have people")


func test_refit_guns() -> void:
	var s := _wreck()
	var c := s.carrier(0)
	var foe := s.add_unit("gunboat", 1, c.x + 90.0, c.z, 0.0)
	foe.hp_max = 90000.0
	foe.hp = foe.hp_max
	var dealt := {}
	for gun: String in ["light_gun", "heavy_gun"]:
		_put(s, "bow_gun", gun)
		t.same(c.spec.dmg, Rules.SHIP_GUNS[gun].dmg, "damage")
		s.take_hand(c)
		c.hand.point = Vector3(foe.x, 1.0, foe.z)
		t.near(AimRules.reach(c), Rules.SHIP_GUNS[gun].far, 0.001, "reach by hand")
		s.free_hand(c)
		c.a = 0.0
		c.ta = 0.0
		c.cd = 0.0
		var hp := foe.hp
		t.run(s, 20.0)
		dealt[gun] = hp - foe.hp
	t.check(dealt.heavy_gun > dealt.light_gun * 1.6, "the heavy gun hits harder: %s" % dealt)
	_slot(s, "bow_gun").state = "wreck"
	RefitRules.refresh(s)
	t.check(s.spot_fire(0, foe.id) == CarrierRules.NO_GUN, "no gun")
	s.shots.clear()
	t.run(s, 3.0)
	t.check(not s.shots.any(func(q: Dictionary) -> bool: return q.from == c.id and q.dmg > 15.0), "no shots")
	t.same(s.carrier(1).spec.dmg, 26.0, "the gun of the enemy stays")


## Damage of one shell by hand.
func test_refit_hand_gun() -> void:
	var dealt := []
	for gun: String in ["light_gun", "heavy_gun"]:
		var s := _wreck()
		s.units = s.units.filter(func(u: Ent) -> bool: return u.type == "carrier")
		var c := s.carrier(0)
		_put(s, "bow_gun", gun)
		var foe := s.add_unit("gunboat", 1, c.x + 200.0, c.z, 0.0)
		foe.hp_max = 900.0
		foe.hp = 900.0
		foe.kit = "aa"
		c.a = 0.0
		c.ta = 0.0
		s.take_hand(c)
		c.hand.point = Vector3(foe.x, 1.0, foe.z)
		s.step()
		c.hand.point = AimRules.lead(s, c, foe)
		c.cd = 0.0
		Combat.fire_by_hand(s, c)
		t.run(s, 3.0)
		dealt.append(900.0 - foe.hp)
	t.check(dealt[0] > 10.0 and dealt[1] > dealt[0] * 2.0, "by hand: %s" % [dealt])


func test_refit_weapons() -> void:
	var s := _wreck()
	var c := s.carrier(0)
	t.same(s.train(c, "missile"), MissileRules.NO_LAUNCHER, "no launcher, no missiles")
	t.same(s.steer_missile(0, 600.0, 830.0), MissileRules.NO_LAUNCHER, "none to fire")
	t.same(s.fire_torp(0, 0.0), TorpedoRules.NO_TUBES, "no torpedoes")
	var steel := s.sides[0].steel
	t.run(s, 50.0)
	t.check(c.eels == 0 and s.sides[0].steel > steel, "nothing is loaded")
	_put(s, "deck_mount", "launcher")
	t.same(s.train(c, "missile"), "", "build one")
	t.same(s.steer_missile(0, 600.0, 830.0), "", "fire one")
	_put(s, "bow_mount", "tubes")
	t.check(t.until(s, 60.0, func() -> bool: return c.eels > 0) > 0.0, "a torpedo")
	t.same(s.fire_torp(0, 0.0), "", "fire it")
	# the launcher is lost: the Steel comes back
	c.queue.clear()
	s.train(c, "missile")
	steel = s.sides[0].steel
	RefitRules.hurt(s, "deck_mount", 500.0)
	s.step()
	t.check(c.queue.is_empty() and s.sides[0].steel > steel + 1.0, "the Steel comes back")


func test_refit_other_things() -> void:
	var s := _wreck()
	var c := s.carrier(0)
	# mast
	var sight := CarrierRules.rate(c, "radar")
	_put(s, "bow_mount", "mast")
	c.sys.radar.power = 2
	t.near(CarrierRules.rate(c, "radar") / sight, 1.35, 0.001, "35% further")
	# magazine
	var guns := CarrierRules.rate(c, "guns")
	var power: int = c.sys.guns.power
	_put(s, "fore_star", "magazine")
	c.sys.guns.power = power
	t.near(CarrierRules.rate(c, "guns") / guns, 1.25, 0.001, "25% faster")
	# plates
	s.carrier(0).hp = 3000.0
	t.near(RefitRules.armour(s, c, 100.0), 100.0, 0.001, "no plates")
	_put(s, "hull", "plates")
	t.near(RefitRules.armour(s, c, 100.0), 80.0, 0.001, "20% less")
	_put(s, "hull", "armour")
	t.near(RefitRules.armour(s, c, 100.0), 65.0, 0.001, "35% less")
	t.near(_slot(s, "hull").hp, 97.5, 0.001, "they wear off")
	# flak: Maren still helps
	var one: float = c.ship.flak
	_put(s, "deck_mount", "flak")
	t.near(c.ship.flak, one * 2.0, 0.001, "two guns")
	# stores
	t.same(CarrierRules.bay_size(s, 0), RefitRules.BAY, "places without a store")
	t.same(CarrierRules.bay_size(s, 1), Rules.BAY, "the enemy")
	_put(s, "aft_port", "stores")
	t.same(CarrierRules.bay_size(s, 0), RefitRules.BAY + 4, "4 more")
	# smelter
	_put(s, "aft_star", "smelter")
	c.sys.engine.power = 1
	c.sys.repair.power = 1
	RefitRules.refresh(s)
	var steel := s.sides[0].steel
	t.run(s, 60.0)
	t.near(s.sides[0].steel - steel - SupplyRules.ON_BOARD.steel, 6.0, 0.1, "6 Steel each minute")


func test_refit_tanks() -> void:
	var s := _wreck()
	_put(s, "aft_star", "tanks")
	t.run(s, 2.0)
	var scout: Ent = s.own_units[0].filter(func(u: Ent) -> bool: return u.type == "scout")[0]
	t.near(scout.spec.air, 95.0 * 1.3, 0.001, "30% longer")
	t.run(s, 10.0)
	t.near(scout.air, 95.0 * 1.3, 0.001, "full")
	var c := s.carrier(0)
	for i in 30:
		RefitRules.hit(s, c, "engine", 10.0, 10.0, NAN)
		if not s.sides[0].crew.fires.is_empty():
			break
	t.check(s.sides[0].crew.fires.has("main_deck"), "the tanks burn")


func test_refit_sick_bay_and_bunks() -> void:
	var times := []
	for bed: bool in [true, false]:
		var s := _wreck()
		if bed:
			_put(s, "port_room", "sick_bay")
		var p := s.sides[0].crew.people[0]
		CrewRules._wound(s, p, 500.0)
		t.run(s, 1.0)
		t.same(p.goal, "sick_bay" if bed else "cabins", "where they lie")
		t.run(s, 60.0)
		var hp := p.hp
		t.run(s, 30.0)
		times.append(p.hp - hp)
	t.near(times[0] / times[1], 6.0, 0.05, "6 times faster")
	var s := _wreck()
	var crew := s.sides[0].crew
	s.sides[0].men = 3.0
	t.same(RefitRules.can(s, "fore_star", "build", "bunks"), "1 Manpower short: about 30 s.", "bunks need people")
	s.sides[0].men = 4.0
	_hold(s, ["saltmarsh"])
	t.same(RefitRules.order(s, "fore_star", "build", "bunks"), "", "bunks")
	t.check(t.until(s, 200.0, func() -> bool: return s.sides[0].refit.queue.is_empty()) > 0.0, "built")
	t.same(crew.people.size(), 28, "4 more people")
	t.same(t.took_events(s, "hired").size(), 4, "messages")
	t.run(s, 60.0)
	t.near(s.carrier(0).hands.repair, 1.0, 0.001, "they work well")
	CrewRules._wound(s, crew.people[27], 500.0)
	CrewRules._wound(s, crew.people[27], 500.0)
	t.same(s.hire("soldier"), "", "a new one for the 28th")
	RefitRules.hurt(s, "fore_star", 500.0)
	t.run(s, 5.0)
	t.same(crew.people.size(), 28, "nobody dies with the bunks")
	t.near(s.carrier(0).hands.repair, CrewRules.TIRED, 0.001, "but they are tired")
	RefitRules.order(s, "fore_star", "repair")
	t.until(s, 200.0, func() -> bool: return s.sides[0].refit.queue.is_empty())
	t.same(crew.people.size(), 28, "not 4 more again")


func test_refit_steel() -> void:
	var s := _wreck(0.0)
	var r := s.sides[0].refit
	RefitRules.order(s, "star_room", "open")
	t.until(s, 200.0, func() -> bool: return r.queue.is_empty())
	t.same(_slot(s, "star_room").state, "junk", "rests behind the door")
	RefitRules.order(s, "star_room", "clear")
	t.until(s, 200.0, func() -> bool: return r.queue.is_empty())
	t.check(s.sides[0].steel >= 5.0 and _slot(s, "star_room").state == "empty", "steel from the rests")
	var finds := {}
	for i in 40:
		s._sky = i
		finds[RefitRules._find(s, "star_room")] = true
	t.same(finds.size(), RefitRules.FINDS.size() + 1, "all finds, and sometimes nothing")
	# islands
	s.sides[0].steel = 0.0
	s.events.clear()
	IslandRules._change_owner(s, s.island("harrow"), 0)
	t.near(s.sides[0].steel, 8.0, 0.001, "an island of level 2")
	t.same(t.took_events(s, "steel").size(), 1, "one message")
	IslandRules._change_owner(s, s.island("harrow"), 1)
	IslandRules._change_owner(s, s.island("harrow"), 0)
	t.near(s.sides[0].steel, 8.0, 0.001, "only the first time")
	# a boat that sinks near the ship
	var boat := s.add_unit("gunboat", 1, s.carrier(0).x + 100.0, s.carrier(0).z, 0.0)
	Combat.kill(s, boat)
	t.near(s.sides[0].steel, 10.0, 0.001, "steel from the boat")


func test_refit_wrecks_at_sea() -> void:
	var s := _wreck(0.0)
	var c := s.carrier(0)
	t.same(s.wrecks.size(), 7, "wrecks")
	for one in s.wrecks:
		var p := s.nav_big.path(c.x, c.z, one.x, one.z)
		t.check(s.nav_big.is_water(one.x, one.z) and p[-1].distance_to(Vector2(one.x, one.z)) < 1.0, "the ship can reach the %s" % one.name)
		t.check(s.island_at(one.x, one.z, 60.0) == null, "%s: open water" % one.name)
	var one := s.wrecks[0]
	t.check(not one.known, "nobody has seen it")
	c.x = one.x + 200.0
	c.z = one.z
	t.run(s, 1.0)
	t.check(one.known, "now it is on the map")
	t.same(t.took_events(s, "wreck_found").size(), 1, "one message")
	c.x = one.x + 50.0
	c.sp = 12.0
	c.helm = {"gas": 1.0, "rudder": 0.0}
	c.live = true
	t.run(s, 1.0)
	t.check(one.found < 0.05, "too fast")
	c.helm = null
	c.live = false
	c.x = one.x + 50.0
	c.z = one.z
	c.sp = 0.0
	t.run(s, 13.0)
	t.near(one.found, 1.0, 0.001, "empty")
	t.near(_bought(s), one.steel, 0.1, "its steel")
	t.same(s.sides[0].refit.found, 1, "counted")
	t.run(s, 20.0)
	t.near(_bought(s), one.steel, 0.1, "only one time")


func test_refit_damage() -> void:
	var s := _wreck()
	var c := s.carrier(0)
	_put(s, "bow_mount", "tubes")
	for i in 200: # small hits never destroy a good thing at once
		for id: String in RefitRules.SLOTS:
			_slot(s, id).hp = 100.0
		TorpedoRules.hurt_part(s, c, "guns", 34.0, 40.0)
		c.sys.guns.hp = 100.0
		t.check(_slot(s, "bow_mount").state == "ok" and _slot(s, "bow_gun").state == "ok", "still there")
	t.check(minf(_slot(s, "bow_mount").hp, _slot(s, "bow_gun").hp) < 80.0, "but damaged")
	_slot(s, "bow_mount").hp = 40.0
	t.near(RefitRules.works(s, "bow_mount"), 0.7, 0.001, "works less well")
	# the engineers repair it without an order
	s.sides[0].crew.fires.clear()
	_slot(s, "bow_gun").hp = 100.0
	var time: float = t.until(s, 300.0, func() -> bool: return _slot(s, "bow_mount").hp >= 99.0)
	t.check(time > 30.0 and time < 200.0, "repaired for free after %.0f s" % time)
	# a torpedo at the bow
	s = _wreck()
	c = s.carrier(0)
	_put(s, "deck_mount", "launcher")
	var lost := false
	for i in 20:
		TorpedoRules.hurt_part(s, c, "guns", 45.0, TorpedoRules.DMG, 40.0)
		t.near(_slot(s, "deck_mount").hp, 100.0, 0.001, "not the launcher in the middle")
		c.sys.guns.hp = 100.0
		if _slot(s, "bow_gun").state == "wreck":
			lost = true
			break
	t.check(lost, "the gun is a wreck")
	var news: Array = t.took_events(s, "refit_lost")
	t.check(news.size() == 1 and news[0].slot == "bow_gun" and news[0].item == "light_gun", "one message")
	# repair costs half
	var steel := s.sides[0].steel
	t.same(RefitRules.order(s, "bow_gun", "repair"), "", "repair")
	t.near(steel - s.sides[0].steel, 9.0, 0.001, "half of the price")
	c.sys.guns.out = false
	s.sides[0].crew.fires.clear()
	t.check(t.until(s, 300.0, func() -> bool: return _slot(s, "bow_gun").state == "ok") > 0.0, "it works again")


func test_refit_explosion() -> void:
	var s := _wreck()
	_put(s, "fore_star", "magazine")
	t.run(s, 75.0)
	var c := s.carrier(0)
	var hp := c.hp
	RefitRules.hurt(s, "fore_star", 500.0)
	t.near(hp - c.hp, RefitRules.BLAST, 0.001, "damage to the ship")
	t.check(s.sides[0].crew.fires.has("main_deck"), "a fire")
	t.check(s.sides[0].crew.people.any(func(p: Person) -> bool: return p.hp < 90.0), "hurt people")
	t.check(t.until(s, 200.0, func() -> bool: return s.sides[0].crew.fires.is_empty()) > 0.0, "they put it out")


func test_refit_cancel_and_clear() -> void:
	var s := _wreck(100.0)
	var r := s.sides[0].refit
	RefitRules.order(s, "bow_mount", "build", "tubes")
	RefitRules.order(s, "fore_star", "build", "workshop")
	RefitRules.hurry(s, "fore_star")
	t.same(r.queue[0].slot, "fore_star", "first")
	RefitRules.cancel(s, "fore_star")
	RefitRules.cancel(s, "bow_mount")
	t.near(s.sides[0].steel, 100.0, 0.001, "all back")
	t.same(_slot(s, "bow_mount").state, "empty", "free")
	RefitRules.order(s, "roof_mount", "clear")
	t.until(s, 200.0, func() -> bool: return r.queue.is_empty())
	t.near(_bought(s), 109.0, 0.1, "some steel back")
	t.near(s.carrier(0).ship.flak, 0.0, 0.001, "no anti-air gun")


func test_refit_save() -> void:
	var s := _wreck()
	RefitRules.order(s, "bow_mount", "build", "tubes")
	RefitRules.order(s, "star_room", "open")
	_put(s, "aft_star", "generator")
	s.wrecks[0].found = 0.4
	s.wrecks[0].known = true
	t.run(s, 20.0)
	s.events.clear()
	var back := Save.unpack(JSON.parse_string(JSON.stringify(Save.pack(s))))
	t.same(back.wrecks, s.wrecks, "the wrecks")
	t.same(back.carrier(0).spec.dmg, s.carrier(0).spec.dmg, "the gun")
	t.same(TestCrew._play(back), TestCrew._play(s), "the same 100 s later")
	t.same(back.sides[0].refit.slots, s.sides[0].refit.slots, "the same ship")
	# a war from before there was shipbuilding
	s = t.quiet()
	s.wrecks.clear()
	back = Save.unpack(Save.pack(s))
	for id: String in RefitRules.OLD_WAR:
		t.same([_slot(back, id).state, _slot(back, id).item, _slot(back, id).stop], ["ok", RefitRules.OLD_WAR[id], ""], id)
	t.same(back.wrecks.size(), 7, "it gets the wrecks")
	t.same(back.carrier(0).eels, TorpedoRules.TUBES, "and keeps its torpedoes")
	t.run(back, 2.0)


## The computer in the place of the player builds its ship, and the queue never stands still for ever.
func test_refit_computer_builds() -> void:
	var s := Sim.new("easy", 154, true)
	while s.t < 420.0 and s.over == null:
		s.step()
		s.events.clear()
	var full := s.sides[0].refit.slots.values().filter(func(one: Dictionary) -> bool: return one.state == "ok").size()
	t.check(full >= 5, "%d places after 7 minutes" % full)


# ---------- upgrades and roles ----------

## The places for all upgrades of a role that fit at the same time.
const ROLE_SHIP := {
	"gun": [["star_room", "workshop", "shell_shop"], ["engine", "big_engine", "race_engine"], ["bow_gun", "heavy_gun", "twin_gun"], ["bow_mount", "mast", "gun_radar"]],
	"plane": [["aft_port", "stores", "flight_store"], ["fore_star", "tanks", "plane_tanks"], ["bow_gun", "heavy_gun", "long_gun"], ["bow_mount", "mast", "search_radar"]],
	"yard": [["star_room", "workshop", "dock_shop"], ["engine", "big_engine", "tug_engine"], ["aft_port", "stores", "assembly"], ["fore_star", "tanks", "ship_tanks"]],
}


static func _done(s: Sim) -> bool:
	return s.sides[0].refit.queue.is_empty()


func test_refit_mark_table() -> void:
	var per_item := {}
	for key: String in RefitRules.MARKS:
		var m: Dictionary = RefitRules.MARKS[key]
		t.check(RefitRules.ITEMS.has(m.item) and RefitRules.ROLES.has(m.role) and m.name != "" and m.good.ends_with(".") and m.bad.ends_with("."), key)
		per_item[m.item] = per_item.get(m.item, 0) + 1
	t.same(per_item.values(), [2, 2, 2, 2, 2, 2], "two for each thing")


func test_refit_mark_order() -> void:
	var s := _wreck()
	t.check(RefitRules.can(s, "star_room", "mark", "dock_shop") != "", "nothing stands there")
	_put(s, "star_room", "workshop")
	t.check(RefitRules.can(s, "star_room", "mark", "race_engine") != "", "for another thing")
	for n in 4: # each one that the ship has makes the next one dearer
		t.same(RefitRules.price("mark", "dock_shop", {}, n), {"men": 3.0 + 5.0 * n, "steel": 15.0 + 10.0 * n, "time": 40.0}, "price of upgrade %d" % (n + 1))
	s.sides[0].men = 2.0
	t.check("Manpower" in RefitRules.can(s, "star_room", "mark", "dock_shop"), "it needs people")
	s.sides[0].men = 10.0
	var c := s.carrier(0)
	var steel := s.sides[0].steel
	t.same(RefitRules.order(s, "star_room", "mark", "dock_shop"), "", "order")
	t.near(steel - s.sides[0].steel, 15.0, 0.001, "15 Steel")
	t.near(s.sides[0].men, 7.0, 0.001, "3 Manpower")
	t.same([RefitRules.works(s, "star_room"), c.ship.repair], [0.0, 1.0], "it stands still")
	t.check(RefitRules.trouble(s, "star_room").begins_with("In work"), "and says why")
	t.same(RefitRules.marks(s), 1, "the job counts")
	t.check(RefitRules.can(s, "star_room", "mark", "shell_shop") != "", "one job")
	var time: float = t.until(s, 200.0, _done.bind(s))
	t.check(time > 20.0 and time < 75.0, "it takes %.0f s" % time)
	t.same([_slot(s, "star_room").mark, c.ship.repair], ["dock_shop", 2.5], "it works")
	var news: Array = t.took_events(s, "refit")
	t.check(news.size() == 1 and news[0].do == "mark" and news[0].item == "dock_shop" and news[0].text.begins_with("Dock workshop ready."), "one message")
	t.check(RefitRules.can(s, "star_room", "mark", "dock_shop") != "", "it has it already")
	# the other one costs less
	t.same(RefitRules.price("mark", "shell_shop", _slot(s, "star_room")), {"men": 0.0, "steel": 10.0, "time": 20.0}, "the second price")
	steel = s.sides[0].steel
	RefitRules.order(s, "star_room", "mark", "shell_shop")
	t.near(steel - s.sides[0].steel, 10.0, 0.001, "10 Steel")
	RefitRules.cancel(s, "star_room")
	t.same([_slot(s, "star_room").mark, s.sides[0].steel, c.ship.repair], ["dock_shop", steel, 2.5], "cancel: the old one stays")
	RefitRules.order(s, "star_room", "mark", "shell_shop")
	t.until(s, 200.0, _done.bind(s))
	t.same(_slot(s, "star_room").mark, "shell_shop", "changed")
	t.same(RefitRules.marks(s), 1, "still one")


func test_refit_mark_limit() -> void:
	var s := _wreck()
	for q: Array in ROLE_SHIP.gun.slice(0, 3):
		_put(s, q[0], q[1], q[2])
	_put(s, "bow_mount", "mast")
	_put(s, "aft_port", "stores")
	_put(s, "aft_star", "stores")
	t.same(RefitRules.marks(s), 3, "three")
	var steel := s.sides[0].steel
	s.sides[0].men = 50.0
	t.same(RefitRules.order(s, "aft_port", "mark", "assembly"), "", "the fourth waits in the queue")
	t.same([steel - s.sides[0].steel, s.sides[0].men], [45.0, 32.0], "it costs most")
	t.same(RefitRules.marks(s), RefitRules.MARKS_MAX, "it counts")
	t.same(RefitRules.can(s, "aft_star", "mark", "flight_store"), "The ship can carry only 4 upgrades.", "no fifth")
	t.same(RefitRules.can(s, "engine", "mark", "tug_engine"), "", "a change is possible")
	RefitRules.cancel(s, "aft_port")
	t.same([s.sides[0].steel, s.sides[0].men], [steel, 50.0], "all goods come back")
	t.same(RefitRules.can(s, "aft_star", "mark", "flight_store"), "", "free again")
	RefitRules.order(s, "bow_gun", "clear")
	t.until(s, 200.0, _done.bind(s))
	t.same([_slot(s, "bow_gun").mark, RefitRules.marks(s)], ["", 2], "clearing loses it")
	RefitRules.order(s, "aft_star", "mark", "assembly")
	RefitRules.hurt(s, "aft_star", 500.0)
	t.same(RefitRules.marks(s), 2, "the job is gone with the thing")
	s.events.clear()
	RefitRules.hurt(s, "engine", 500.0)
	t.check("race engine" in t.took_events(s, "refit_lost")[0].text, "the message names it")
	t.same([_slot(s, "engine").mark, RefitRules.marks(s)], ["", 1], "destroying loses it")
	t.check(RefitRules.can(s, "engine", "mark", "tug_engine") != "", "not on a wreck")
	RefitRules.order(s, "engine", "repair")
	t.until(s, 400.0, _done.bind(s))
	t.same([_slot(s, "engine").state, _slot(s, "engine").mark], ["ok", ""], "repaired without it")


func test_refit_roles() -> void:
	for role: String in ROLE_SHIP:
		var s := _wreck()
		_put(s, "aft_star", "generator")
		s.events.clear()
		for i in 4:
			var q: Array = ROLE_SHIP[role][i]
			_put(s, q[0], q[1], q[2])
			t.same([RefitRules.role(s), RefitRules.role_part(s)], [role if i >= 1 else "", [0.0, 0.5, 1.0, 1.0][i]], "%s with %d" % [role, i + 1])
			t.same(RefitRules.role_count(s)[role], i + 1, "count")
		var news: Array = t.took_events(s, "role")
		t.same(news.map(func(e: Dictionary) -> Array: return [e.role, e.part]), [[role, 0.5], [role, 1.0]], "two messages")
		t.check(news[0].text.contains(RefitRules.ROLES[role].half) and news[1].text.ends_with(RefitRules.ROLES[role].text), "they say what it does")
		_slot(s, ROLE_SHIP[role][3][0]).mark = ""
		# neither power nor people end it
		for p in s.sides[0].crew.people:
			p.hp = 0.0
		for id: String in RefitRules.SLOTS:
			_slot(s, id).stop = "power"
		t.same(RefitRules.role(s), role, "it stays without people and power")
		s = _wreck()
		_put(s, "aft_star", "generator")
		for q: Array in ROLE_SHIP[role].slice(0, 3):
			_put(s, q[0], q[1], q[2])
		s.events.clear()
		var first: String = ROLE_SHIP[role][0][0]
		var other: String = {"gun": "dock_shop", "plane": "assembly", "yard": "shell_shop"}[role]
		RefitRules.order(s, first, "mark", other)
		t.same([RefitRules.role(s), RefitRules.role_part(s)], [role, 0.5], "half while one is in work")
		RefitRules.cancel(s, first)
		t.same([RefitRules.role(s), RefitRules.role_part(s)], [role, 1.0], "back")
		s.events.clear()
		RefitRules.hurt(s, first, 500.0)
		news = t.took_events(s, "role")
		t.check(news.size() == 1 and news[0].part == 0.5 and "only half" in news[0].text, "a wreck takes half of it")
		RefitRules.hurt(s, ROLE_SHIP[role][1][0], 500.0)
		t.same([RefitRules.role(s), RefitRules.role_part(s)], ["", 0.0], "the next one ends it")
		news = t.took_events(s, "role")
		t.check(news.size() == 1 and news[0].role == "", "one message at the end")


## Two roles with the same number: the present one stays. The larger number wins.
func test_refit_role_tie() -> void:
	var s := _wreck()
	_put(s, "aft_star", "generator")
	for mark: Array in [["star_room", "workshop", "shell_shop"], ["aft_port", "stores", "flight_store"], ["bow_mount", "mast", "gun_radar"]]:
		_put(s, mark[0], mark[1], mark[2])
	t.same(RefitRules.role(s), "gun", "2 against 1")
	t.check(not RefitRules.role_hopeless(s), "the fourth can give all of it")
	_put(s, "fore_star", "tanks")
	s.sides[0].men = 50.0
	t.same(RefitRules.order(s, "fore_star", "mark", "plane_tanks"), "", "the fourth for the other role")
	t.check(RefitRules.role_hopeless(s), "2 and 2, also in the queue")
	t.until(s, 200.0, _done.bind(s))
	t.same([RefitRules.role(s), RefitRules.role_part(s)], ["gun", 0.5], "2 and 2: it stays")
	RefitRules.order(s, "star_room", "clear")
	t.check(not RefitRules.role_hopeless(s), "one goes: there is hope")
	t.until(s, 200.0, _done.bind(s))
	t.same([RefitRules.role(s), RefitRules.role_part(s)], ["plane", 0.5], "1 against 2")
	# nothing was there before
	s.sides[0].refit.role = ""
	_slot(s, "star_room").merge({"state": "ok", "item": "workshop", "mark": "shell_shop", "hp": 100.0, "on": true}, true)
	t.same([RefitRules.role(s), RefitRules.role_part(s)], ["", 0.0], "a tie at first: none")
	# one of each
	s = _wreck()
	t.check(not RefitRules.role_hopeless(s), "an empty ship")
	_put(s, "star_room", "workshop", "shell_shop")
	_put(s, "aft_port", "stores", "flight_store")
	t.check(not RefitRules.role_hopeless(s), "1 and 1")
	_put(s, "engine", "big_engine", "tug_engine")
	t.check(RefitRules.role_hopeless(s), "1, 1 and 1")


## Each upgrade counts once, and the ship takes it only once.
func test_refit_mark_once() -> void:
	var s := _wreck()
	s.sides[0].men = 50.0
	_put(s, "aft_port", "stores")
	_put(s, "aft_star", "stores")
	RefitRules.order(s, "aft_port", "mark", "flight_store")
	var no := "The ship has this upgrade already, and each one counts only once."
	t.same(RefitRules.can(s, "aft_star", "mark", "flight_store"), no, "it is in the queue")
	t.until(s, 200.0, _done.bind(s))
	t.same(RefitRules.order(s, "aft_star", "mark", "flight_store"), no, "it is there")
	t.same(RefitRules.can(s, "aft_star", "mark", "assembly"), "", "the other one")
	_put(s, "aft_star", "stores", "flight_store") # an old war can have it
	t.same(RefitRules.role_count(s).plane, 1, "it counts once")
	t.same(RefitRules.role(s), "", "no role")
	t.same(RefitRules.after(s, "aft_star", "stores", 100.0, false, "flight_store").role, "", "the preview too")


## A new thing takes the place of an old one in one job.
func test_refit_swap() -> void:
	var s := _wreck(200.0)
	var c := s.carrier(0)
	var me := s.sides[0]
	me.men = 50.0
	t.same(RefitRules.swaps(s, "bow_gun"), ["heavy_gun"] as Array[String], "guns")
	t.same(RefitRules.swaps(s, "bow_mount"), [] as Array[String], "an empty place")
	t.check("Steel island" in RefitRules.can(s, "bow_gun", "swap", "heavy_gun"), "it needs an island")
	_hold(s, ["foundry", "cinder"])
	t.same(RefitRules.price("swap", "heavy_gun", _slot(s, "bow_gun")), {"steel": 58.0 - 10.0, "men": 0.0, "time": 110.0}, "the price")
	t.same(RefitRules.price("swap", "old_engine", {"state": "ok", "item": "big_engine"}).steel, 0.0, "never below 0")
	for row: Array in [["bow_gun", "light_gun", "It stands there already."], ["bow_gun", "flak", "It does not fit here."], ["bow_mount", "tubes", "There is nothing to replace."]]:
		t.same(RefitRules.can(s, row[0], "swap", row[1]), row[2], row[1])
	me.steel = 40.0
	t.check(RefitRules.can(s, "bow_gun", "swap", "heavy_gun").begins_with("8 Steel short"), "Steel")
	me.steel = 200.0
	# it waits: the old gun works
	RefitRules.order(s, "bow_mount", "build", "tubes")
	var steel: float = me.steel
	t.same(RefitRules.order(s, "bow_gun", "swap", "heavy_gun"), "", "order")
	t.near(steel - me.steel, 48.0, 0.001, "paid")
	t.check(RefitRules.works(s, "bow_gun") > 0.99 and CarrierRules.gun_rate(c) > 0.0, "the old gun fires")
	RefitRules.hurry(s, "bow_gun")
	t.check(RefitRules.in_work(s, "bow_gun") and CarrierRules.gun_rate(c) <= 0.0, "in work: it stands still")
	t.same(RefitRules.problem(s, "bow_gun").cure, "The engineers replace it", "it says why")
	_put(s, "fore_star", "stores")
	_slot(s, "fore_star").hp = 10.0
	t.run(s, 0.6)
	t.check(not RefitRules.in_work(s, "bow_gun") and CarrierRules.gun_rate(c) > 0.0, "a repair comes first: it fires again")
	_slot(s, "fore_star").hp = 100.0
	steel = me.steel
	RefitRules.cancel(s, "bow_gun")
	t.near(me.steel - steel, 48.0, 1.01, "the goods come back")
	t.same([_slot(s, "bow_gun").state, _slot(s, "bow_gun").item, c.gun], ["ok", "light_gun", "light_gun"], "the old gun stays")
	RefitRules.cancel(s, "bow_mount")
	# to the end
	var said := RefitRules.after(s, "bow_gun", "heavy_gun")
	s.events.clear()
	_slot(s, "bow_gun").hp = 70.0
	RefitRules.order(s, "bow_gun", "swap", "heavy_gun")
	t.check(t.until(s, 400.0, _done.bind(s)) > 0.0, "done")
	t.same([_slot(s, "bow_gun").state, _slot(s, "bow_gun").item, _slot(s, "bow_gun").hp, _slot(s, "bow_gun").on, _slot(s, "bow_gun").mark, c.gun], ["ok", "heavy_gun", 100.0, true, "", "heavy_gun"], "the new gun")
	_same_ship(s, said, "the preview")
	var news: Array = t.took_events(s, "refit")
	t.check(news.size() == 1 and news[0].do == "swap" and news[0].item == "heavy_gun" and news[0].text.begins_with("Heavy gun ready"), "one message")


func test_refit_swap_more() -> void:
	# destroyed on the way: goods back, also Manpower
	var s := _wreck(200.0)
	var me := s.sides[0]
	me.men = 50.0
	_put(s, "star_room", "workshop", "dock_shop")
	RefitRules.order(s, "star_room", "swap", "bunks")
	t.near(me.men, 46.0, 0.001, "4 Manpower for the bunks")
	t.same(RefitRules.can(s, "fore_star", "build", "bunks"), "The ship has it already.", "one that comes counts")
	s.step()
	s.events.clear()
	var steel: float = me.steel
	RefitRules.hurt(s, "star_room", 500.0)
	t.check(me.steel - steel >= 7.0 and absf(me.men - 50.0) < 0.1, "the goods come back")
	t.check("bunks stops: 7 Steel and its Manpower come back" in t.took_events(s, "refit_lost")[0].text, "and the message says it")
	t.same([_slot(s, "star_room").state, _slot(s, "star_room").item, me.refit.queue.size()], ["wreck", "workshop", 0], "a wreck of the old thing")
	# people come with the bunks, once, and the upgrade is gone
	_put(s, "star_room", "workshop", "dock_shop")
	RefitRules.order(s, "star_room", "swap", "bunks")
	t.until(s, 200.0, _done.bind(s))
	t.same([me.crew.people.size(), _slot(s, "star_room").mark, RefitRules.marks(s)], [28, "", 0], "4 more people")
	t.run(s, 1.0)
	t.check(not me.crew.tired, "they have beds")
	RefitRules.order(s, "star_room", "swap", "sick_bay")
	t.until(s, 200.0, _done.bind(s))
	t.run(s, 1.0)
	t.check(me.crew.people.size() == 28 and me.crew.tired, "without bunks they stay, and are tired")
	# a generator: the power is right at the end, and the job survives a save
	_put(s, "aft_star", "generator")
	RefitRules.order(s, "aft_star", "swap", "stores")
	t.run(s, 5.0)
	s.events.clear()
	var back := Save.unpack(JSON.parse_string(JSON.stringify(Save.pack(s))))
	t.same(TestCrew._play(back), TestCrew._play(s), "the same 100 s later")
	t.same([_slot(back, "aft_star").item, s.carrier(0).power_max], ["stores", 8], "no generator")


## Whoever stops a building job has a free place, and no Steel out of nothing.
func test_refit_cancel_leaves_no_scrap() -> void:
	var s := _wreck()
	RefitRules.order(s, "fore_star", "build", "workshop")
	s.sides[0].refit.queue[0].done = 0.75
	var steel := s.sides[0].steel
	RefitRules.cancel(s, "fore_star")
	t.same([_slot(s, "fore_star").state, _slot(s, "fore_star").item], ["empty", ""], "free")
	t.near(s.sides[0].steel - steel, 5.0, 0.001, "25% comes back")


## A unit costs 1 Fuel less with ship tanks, and never more comes back than was paid.
func test_refit_unit_fuel() -> void:
	var s := _wreck()
	var c := s.carrier(0)
	var me := s.sides[0]
	me.men = 50.0
	t.same(RefitRules.fuel_for(s, 0, "tank"), 3.0, "without")
	_put(s, "fore_star", "tanks", "ship_tanks")
	t.same([RefitRules.fuel_for(s, 0, "tank"), RefitRules.fuel_for(s, 0, "soldiers"), RefitRules.fuel_for(s, 0, "barge"), RefitRules.fuel_for(s, 1, "tank")], [2.0, 0.0, 0.0, 3.0], "with ship tanks")
	me.fuel = 2.0
	t.same(s.train(c, "tank"), "", "2 Fuel are enough")
	t.near(me.fuel, 0.0, 0.001, "paid")
	RefitRules.switch(s, "fore_star", false)
	t.same(RefitRules.fuel_for(s, 0, "tank"), 3.0, "switched off")
	s.cancel(c, 0)
	t.near(me.fuel, 2.0, 0.001, "what was paid comes back")


## Each upgrade changes the number that the war uses.
func test_refit_mark_effects() -> void:
	var s := _wreck()
	var c := s.carrier(0)
	_put(s, "aft_star", "generator")
	_put(s, "star_room", "workshop", "shell_shop")
	t.near(c.ship.guns, 1.15, 0.001, "shell workshop: weapons")
	t.near(c.ship.repair, 1.2, 0.001, "shell workshop: repair")
	t.near(RefitRules.work_speed(s, "hull"), RefitRules.ALONE * 1.2, 0.001, "shell workshop: building")
	_put(s, "star_room", "workshop", "dock_shop")
	t.near(c.ship.repair, 2.5, 0.001, "dock workshop")
	t.same(CrewRules.posts(s).engineer.need, 2, "dock workshop: people")
	_put(s, "star_room", "workshop")
	_put(s, "engine", "big_engine", "race_engine")
	t.near(c.ship.engine, 1.2, 0.001, "race engine")
	t.near(CarrierRules.rate(c, "engine") / CarrierRules.POWER_RATE.engine[c.sys.engine.power], 1.2, 0.001, "race engine: the real speed")
	t.near(RefitRules.stats(s).fuel, 6.5, 0.001, "race engine: Fuel")
	var fuel := s.sides[0].fuel
	t.run(s, 60.0)
	t.near(fuel + SupplyRules.ON_BOARD.fuel - s.sides[0].fuel, 6.5, 0.05, "race engine: burns it")
	_put(s, "engine", "big_engine", "tug_engine")
	t.near(c.ship.engine, 1.0, 0.001, "tug engine: speed")
	t.near(RefitRules.stats(s).fuel, 5.5, 0.001, "tug engine: Fuel")
	t.near(RefitRules.stats(s).lift, 560.0, 0.001, "tug engine: lift")
	_put(s, "engine", "big_engine")
	var weight: float = RefitRules.stats(s, "bow_gun", "heavy_gun").weight
	_put(s, "bow_gun", "heavy_gun", "twin_gun")
	t.near(c.spec.reload, 1.0, 0.001, "twin barrel")
	t.near(SpotRules.LOAD / Rules.SHIP_GUNS.twin_gun.load, 1.35, 0.005, "twin barrel: far salvos too")
	t.near(Rules.SHIP_GUNS.long_gun.load / SpotRules.LOAD, 1.5 / 1.35, 0.005, "long barrel: far salvos too")
	t.same([CrewRules.posts(s).gunner.need, RefitRules.stats(s).weight - weight], [4, 30.0], "twin barrel: people and weight")
	_put(s, "bow_gun", "heavy_gun", "long_gun")
	t.same([c.spec.far, c.spec.salvo, c.spec.reload], [820.0, 70.0, 1.5], "long barrel")
	_put(s, "bow_gun", "light_gun")
	_put(s, "bow_mount", "mast", "gun_radar")
	t.near(c.ship.flak, RefitRules.FLAK * 1.4, 0.001, "gun radar: anti-air")
	t.near(c.ship.radar, 1.15, 0.001, "gun radar: sight")
	var used: int = RefitRules.stats(s).used
	_put(s, "bow_mount", "mast", "search_radar")
	t.near(c.ship.radar, 1.6, 0.001, "search radar")
	t.near(c.ship.flak, RefitRules.FLAK * 0.8, 0.001, "search radar: anti-air")
	t.same(RefitRules.stats(s).used, used, "search radar: no more power")
	_put(s, "bow_mount", "mast") # else it is half a plane ship
	_put(s, "aft_port", "stores", "flight_store")
	t.near(c.ship.planes, 1.6, 0.001, "flight store")
	t.near(c.ship.hit, 1.25, 0.001, "flight store: damage")
	t.same(CarrierRules.bay_size(s, 0), RefitRules.BAY, "flight store: no room")
	_put(s, "aft_port", "stores", "assembly")
	t.same([c.ship.planes, c.ship.hit], [1.0, 1.0], "assembly line: no help for planes")
	t.same(CarrierRules.bay_size(s, 0), RefitRules.BAY + 4, "assembly line: room")
	s.train(c, "tank")
	var left: float = c.queue[0].left
	s.produce(c)
	t.near(left - c.queue[0].left, Sim.DT * 1.35, 0.0001, "assembly line: builds faster")
	var burnt: float = RefitRules.stats(s).fuel
	weight = RefitRules.stats(s).weight
	_put(s, "fore_star", "tanks", "ship_tanks")
	t.near(RefitRules.stats(s).fuel, burnt * 0.6, 0.001, "ship tanks: Fuel")
	t.near(RefitRules.burns(s, "engine"), 1.8, 0.001, "ship tanks: the engine")
	fuel = s.sides[0].fuel
	t.run(s, 60.0)
	t.near(fuel + SupplyRules.ON_BOARD.fuel - s.sides[0].fuel, burnt * 0.6, 0.05, "ship tanks: burns less")
	var scout: Ent = s.own_units[0].filter(func(u: Ent) -> bool: return u.type == "scout")[0]
	t.near(scout.spec.air, 95.0, 0.001, "ship tanks: no help for planes")
	_put(s, "fore_star", "tanks", "plane_tanks")
	t.run(s, 1.0)
	t.near(scout.spec.air, 95.0 * 1.6, 0.001, "plane tanks")
	t.near(RefitRules.stats(s).weight - weight, 60.0, 0.001, "plane tanks: weight")


func test_refit_role_effects() -> void:
	# gun
	var s := _wreck()
	var c := s.carrier(0)
	_put(s, "aft_star", "generator")
	for q: Array in ROLE_SHIP.gun.slice(0, 2):
		_put(s, q[0], q[1], q[2])
	_put(s, "bow_mount", "mast")
	var was: float = c.ship.guns
	_put(s, "bow_mount", "mast", "gun_radar")
	t.near(c.ship.guns / was, 1.25 / 1.125, 0.001, "from half a gun ship to a gun ship")
	# plane
	s = _wreck()
	c = s.carrier(0)
	_put(s, "aft_star", "generator")
	for q: Array in ROLE_SHIP.plane.slice(0, 3):
		_put(s, q[0], q[1], q[2])
	var scout: Ent = s.own_units[0].filter(func(u: Ent) -> bool: return u.type == "scout")[0]
	t.run(s, 1.0)
	scout.air = 10.0
	t.run(s, 1.0)
	t.near(scout.air - 10.0, 8.0 * 1.6, 0.1, "a plane ship")
	var foe: Ent = s.island("kettle").buildings[0]
	for type: String in ["striker", "tank"]:
		var u := s.add_unit(type, 0, 900.0, 700.0, 0.0)
		foe.hp = 5000.0
		Combat.hit(s, foe, 100.0, u.id)
		var with_it := 5000.0 - foe.hp
		c.ship.hit = 1.0
		foe.hp = 5000.0
		Combat.hit(s, foe, 100.0, u.id)
		t.near(with_it / (5000.0 - foe.hp), 1.25 * 1.5 if type == "striker" else 1.0, 0.001, "damage of a %s" % type)
		RefitRules.refresh(s)
	var scout_hp := scout.hp
	Combat.hit(s, scout, 10.0, foe.id)
	t.near(scout_hp - scout.hp, 7.0, 0.01, "planes of a plane ship take less damage")
	# half a role
	s = _wreck()
	c = s.carrier(0)
	_put(s, "star_room", "workshop")
	_put(s, "bow_mount", "mast", "gun_radar")
	_put(s, "star_room", "workshop", "shell_shop")
	t.near(c.ship.guns, 1.15 * 1.125, 0.001, "half a gun ship")
	s = _wreck()
	c = s.carrier(0)
	_put(s, "aft_port", "stores", "flight_store")
	_put(s, "fore_star", "tanks", "plane_tanks")
	t.near(c.ship.skin, 0.85, 0.001, "half a plane ship: planes take less damage")
	t.near(c.ship.hit, 1.25 * 1.25, 0.001, "half a plane ship: damage")
	# yard
	s = _wreck()
	c = s.carrier(0)
	s.sides[0].men = 90.0
	_put(s, "aft_star", "generator")
	for type: String in ["tank", "gunboat", "tank"]:
		t.same(s.train(c, type), "", type)
	var left: Array = c.queue.map(func(q: Dictionary) -> float: return q.left)
	s.step()
	t.near(left[1] - c.queue[1].left, 0.0, 0.0001, "one after the other")
	_put(s, "star_room", "workshop", "dock_shop")
	_put(s, "fore_star", "tanks", "ship_tanks")
	left = c.queue.map(func(q: Dictionary) -> float: return q.left)
	s.step()
	for i in 3:
		t.near(left[i] - c.queue[i].left, Sim.DT * 0.6 if i < 2 else 0.0, 0.0001, "half a yard ship, %d" % i)
	_put(s, "fore_star", "tanks")
	for q: Array in ROLE_SHIP.yard.slice(0, 3):
		_put(s, q[0], q[1], q[2])
	left = c.queue.map(func(q: Dictionary) -> float: return q.left)
	s.step()
	for i in 3:
		t.near(left[i] - c.queue[i].left, Sim.DT * 1.35 * 0.7 if i < 2 else 0.0, 0.0001, "yard ship, %d" % i)
	var n := s.count(0)
	c.queue[0].left = 0.05
	c.queue[1].left = 0.05
	s.step()
	t.same([c.queue.size(), s.count(0)], [1, n + 2], "both are ready in one step")


## after() with an upgrade says what really happens.
func test_refit_mark_preview() -> void:
	for ship: String in ["start", "full", "low", "dry", "hurt"]:
		for mark: String in RefitRules.MARKS:
			var item: String = RefitRules.MARKS[mark].item
			for slot: String in RefitRules.SLOTS:
				if RefitRules.SLOTS[slot].kind not in RefitRules.ITEMS[item].fits:
					continue
				for old: String in ["", "other"]:
					var s := _ship_for(ship)
					for q: Array in ROLE_SHIP[RefitRules.MARKS[mark].role]: # the last one makes the role
						if q[0] != slot and _slot(s, q[0]).item == q[1]:
							_slot(s, q[0]).mark = q[2]
					var others := RefitRules.MARKS.keys().filter(func(k: String) -> bool: return RefitRules.MARKS[k].item == item and k != mark)
					_put(s, slot, item, others[0] if old != "" else "")
					var hp: float = _slot(s, slot).hp
					var said := RefitRules.after(s, slot, item, hp, false, mark)
					_slot(s, slot).mark = mark
					RefitRules._make_room(s)
					RefitRules.refresh(s)
					var text := "%s: %s in %s" % [ship, mark, slot]
					_same_ship(s, said, text)
					t.same([said.role, said.role_part], [RefitRules.role(s), RefitRules.role_part(s)], text + ", role")
					t.same(said.ship, s.carrier(0).ship, text + ", all effects")
					said = RefitRules.after(s, slot, item, hp)
					_same_ship(s, said, text + ", the same mark")


## While the engineers repair something else first, the thing works. A hit gives the goods of the upgrade back.
func test_refit_mark_waits_and_comes_back() -> void:
	var s := _wreck()
	_put(s, "star_room", "workshop")
	_put(s, "aft_port", "stores")
	s.sides[0].steel = 100.0
	s.sides[0].men = 20.0
	_slot(s, "aft_port").hp = 10.0
	s.step()
	t.same(RefitRules.order(s, "star_room", "mark", "dock_shop"), "", "order")
	s.step()
	t.check(not RefitRules.in_work(s, "star_room") and RefitRules.works(s, "star_room") > 0.4, "the store comes first")
	_slot(s, "aft_port").hp = 100.0
	s.step()
	s.step()
	t.check(RefitRules.in_work(s, "star_room"), "now they work on it")
	var steel := s.sides[0].steel
	var men := s.sides[0].men
	RefitRules.hurt(s, "star_room", 500.0)
	t.check(s.sides[0].steel - steel >= 14.0 and s.sides[0].men - men == 3.0, "the goods come back")
	t.check(s.sides[0].refit.queue.is_empty() and RefitRules.marks(s) == 0, "no job is left")


## A radar mast does not take its power from the radar, and the preview says the same.
func test_refit_mast_keeps_the_radar() -> void:
	var s := _wreck()
	var c := s.carrier(0)
	c.sys.radar.power = 3
	c.sys.engine.power = 2
	c.sys.guns.power = 2
	c.sys.repair.power = 1
	var said := RefitRules.after(s, "bow_mount", "mast")
	_put(s, "bow_mount", "mast")
	t.same(c.sys.radar.power, 3, "radar")
	t.same(said.sys.radar, 3, "preview")


func test_refit_role_switched_off() -> void:
	var s := _wreck()
	for q: Array in ROLE_SHIP.yard.slice(0, 3):
		_put(s, q[0], q[1], q[2])
	t.same(RefitRules.role(s), "yard", "a yard ship")
	t.same(RefitRules.men_for(s, 0, "tank"), 2.0, "fewer people for a tank")
	s.sides[0].men = 5.0
	s.sides[0].steel = 100.0
	s.train(s.carrier(0), "tank")
	t.near(s.sides[0].men, 3.0, 0.001, "2 Manpower")
	RefitRules.switch(s, "star_room", false)
	t.same(RefitRules.role_part(s), 0.5, "a thing that is off does not count")
	t.same(RefitRules.men_for(s, 0, "tank"), 3.0, "half a yard ship saves no people")
	s.cancel(s.carrier(0), 0)
	t.near(s.sides[0].men, 5.0, 0.001, "never more back than it cost")


func test_refit_mark_save() -> void:
	var s := _wreck()
	_put(s, "aft_star", "generator")
	for q: Array in ROLE_SHIP.yard.slice(0, 3):
		_put(s, q[0], q[1], q[2])
	_put(s, "fore_star", "tanks")
	s.sides[0].men = 60.0
	t.same(RefitRules.order(s, "fore_star", "mark", "ship_tanks"), "", "the fourth")
	t.same(CrewRules.change_job(s, s.sides[0].crew.people[12].id, "gunner"), "", "somebody learns")
	t.run(s, 10.0)
	s.events.clear()
	var back := Save.unpack(JSON.parse_string(JSON.stringify(Save.pack(s))))
	t.same(back.sides[0].refit.slots, s.sides[0].refit.slots, "upgrades")
	t.same([RefitRules.role(back), RefitRules.marks(back)], ["yard", 4], "role and limit")
	t.same(back.sides[0].crew.posts, s.sides[0].crew.posts, "posts")
	t.same(TestCrew._play(back), TestCrew._play(s), "the same 100 s later")
	# a war from before there were half roles
	s.sides[0].refit.part = 0.0
	back = Save.unpack(Save.pack(s))
	t.run(back, 1.0)
	t.check(t.took_events(back, "role").is_empty() and back.sides[0].refit.part == 1.0, "a full role, no message")
	# a war from before there were upgrades
	s = _wreck()
	_put(s, "star_room", "workshop")
	for one: Dictionary in s.sides[0].refit.slots.values():
		one.erase("mark")
	var crew := s.sides[0].crew
	crew.experts = false
	crew.posts = {"gunner": [["bow", "shoot"], ["bridge", "shoot"]]}
	for p in crew.people:
		p.skill = 1.2
	back = Save.unpack(Save.pack(s))
	t.check(back != null, "it opens")
	t.same([RefitRules.marks(back), RefitRules.role(back)], [0, ""], "no upgrades")
	t.same([CrewRules.posts(back).gunner.filled, CrewRules.posts(back).engineer.filled], [2, 1], "posts")
	t.same(back.sides[0].crew.people.filter(CrewRules.expert).size(), 3, "three experts")
	t.run(back, 5.0)


## Each plan of the computer buys the upgrades of its role.
func test_refit_computer_plans() -> void:
	for plan: String in ShipBrain.PLANS:
		var s := _wreck(2000.0)
		s.sides[0].refit.plan = plan
		s.sides[0].men = 60.0
		for one in s.islands:
			if one.res != "men":
				one.owner = 0
		s.island("kettle").owner = 1
		while s.t < 1700.0 and RefitRules.marks(s) < (4 if plan != "none" else 9):
			s.sides[0].steel = 500.0
			s.sides[0].fuel = 200.0
			s.sides[0].men = 60.0
			ShipBrain.think(s)
			t.run(s, 2.0)
			s.events.clear()
			if plan == "none" and s.t > 600.0:
				break
		t.same(RefitRules.role(s), plan if plan != "none" else "", plan)
		t.same(RefitRules.marks(s), 4 if plan != "none" else 0, plan + ", upgrades")


# ---------- the Supplies list ----------

## What the list says is what comes in, as long as nothing else happens.
func test_supply_flow() -> void:
	var s := _wreck()
	_hold(s, ["cinder", "saltmarsh"])
	var cinder := s.island("cinder")
	var said := SupplyRules.flow(s, "fuel")
	t.near(said.net, SupplyRules.ON_BOARD.fuel, 0.001, "an island without a pump gives nothing")
	t.same(said["in"].size(), 2, "but it is in the list")
	for id: String in ["cinder", "saltmarsh"]:
		s.sides[0].steel = 200.0
		t.same(s.build(0, s.island(id), "pump"), "", "pump")
	for b: Ent in s.buildings:
		if b.side == 0:
			b.prog = 1.0
	_put(s, "aft_star", "generator")
	s.step()
	t.run(s, 60.0) # the first boat is on its way
	var before: float = s.sides[0].fuel + cinder.stock
	t.run(s, 600.0)
	said = SupplyRules.flow(s, "fuel")
	t.near((s.sides[0].fuel + cinder.stock - before) / 10.0, said.net, 3.0, "what the list says comes in")
	t.same(said.out.size(), 1, "the generator burns Fuel")


## Names of islands do not shine through the steel of the ship.
func test_ship_hides() -> void:
	var eye := Vector3(0, ShipPlan.MAIN + 1.7, 0)
	t.check(ShipPlan.blocks(eye, Vector3(500, 12, 0), null), "the wall at the front of the main deck")
	t.check(not ShipPlan.blocks(eye, Vector3(0, 12, 500), null), "the open side")
	t.check(not ShipPlan.blocks(Vector3(-36, ShipPlan.BRIDGE + 1.7, 0), Vector3(500, 12, 0), null), "the windows of the bridge")
	t.check(ShipPlan.blocks(Vector3(-36, ShipPlan.BRIDGE + 1.7, 0), Vector3(-500, 12, 0), null), "the back wall of the bridge")


## The boat of an island: it brings goods, a far ship gets less, the enemy can sink it, and the island builds a new one.
func test_supply_boat() -> void:
	var s := _wreck(0.0)
	var at := s.island("foundry")
	for b: Ent in at.buildings.duplicate():
		Combat.kill(s, b)
	at.owner = 0
	t.run(s, 10.0)
	t.check(SupplyRules.boat_of(s, at) == null, "no pump, no boat")
	s.place("pump", 0, at, 1, true)
	t.run(s, SupplyRules.FIRST_BOAT + 1.0)
	var boat := SupplyRules.boat_of(s, at)
	t.check(boat != null and boat.task_isle == "foundry", "a boat")
	var units := s.count(0)
	s.order([boat], {"t": "board"})
	t.check(boat.task != "", "it takes no orders")
	var near := SupplyRules.brings(s, at)
	t.check(t.until(s, 200.0, func() -> bool: return boat.task == "home" and boat.load > 3.0) > 0.0, "it sails")
	var had := _bought(s)
	var due := SupplyRules.arrives(s, boat)
	var took: float = t.until(s, 200.0, func() -> bool: return boat.load < 0.1)
	t.check(took > 0.0 and absf(took - due) < 12.0, "it arrives: %.0f s, said %.0f s" % [took, due])
	t.check(_bought(s) > had + 3.0, "Steel")
	t.same(s.count(0), units, "a boat is not a unit of the limit")
	s.carrier(0).x = 150.0
	s.carrier(0).z = 1500.0
	var far := SupplyRules.brings(s, at)
	s.carrier(0).x = 600.0
	s.carrier(0).z = 950.0
	t.check(far < SupplyRules.brings(s, at) and near > 0.0, "a far ship gets less")
	# a gunboat protects it, then the enemy sinks it
	var gun := s.add_unit("gunboat", 0, boat.x + 60.0, boat.z, 0.0)
	t.same(s.command(0, [gun], boat.x, boat.z, boat), "", "protect")
	t.same(gun.order.t, "escort", "the order")
	t.run(s, 30.0)
	t.check(gun.dist_to(boat) < 70.0, "it stays near: %.0f m" % gun.dist_to(boat))
	s.events.clear()
	Combat.kill(s, boat)
	t.same(t.took_events(s, "boat_lost").size(), 1, "a message")
	t.run(s, 20.0)
	t.check(SupplyRules.boat_of(s, at) == null, "it takes time")
	t.run(s, SupplyRules.NEXT_BOAT)
	t.check(SupplyRules.boat_of(s, at) != null and gun.order.t == "escort", "a new boat, and the gunboat waits for it")
	boat = SupplyRules.boat_of(s, at)
	IslandRules._change_owner(s, at, 1)
	t.run(s, 1.0)
	t.run(s, SupplyRules.FIRST_BOAT)
	t.check(at.boat != boat.id, "the old boat does not work for the enemy")
	t.check(t.until(s, 300.0, func() -> bool: return not s.units.has(boat)) > 0.0, "it goes to the ship")
