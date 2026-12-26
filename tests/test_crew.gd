class_name TestCrew
extends RefCounted
## The people on the ship of the player.

var t: Object


static func _crew(s: Sim) -> ShipCrew:
	return s.sides[0].crew


static func _of(s: Sim, job: String) -> Array:
	return _crew(s).people.filter(func(p: Person) -> bool: return p.job == job)


## A fire like after a hard hit.
static func _burn(s: Sim, key: String) -> void:
	_crew(s).fires[CrewRules.HOME[key]] = {"key": key, "heat": CrewRules.FIRE_START, "since": s.t}


func test_crew_start() -> void:
	var s := Sim.new("normal", 7)
	t.same(_crew(s).people.size(), 24, "people")
	t.check(s.sides[1].crew == null, "the enemy has no people")
	var names := {}
	for p in _crew(s).people:
		names[p.name] = true
	t.same(names.size(), 24, "all names are different")
	t.run(s, 130.0)
	var rest := _crew(s).people.filter(func(p: Person) -> bool: return p.task == "rest")
	t.check(rest.size() >= 8, "some rest: %d" % rest.size())


func test_crew_full_is_normal() -> void:
	var s: Sim = t.quiet()
	t.run(s, 5.0)
	for key: String in Rules.SYSTEMS:
		t.near(CarrierRules.rate(s.carrier(0), key), CarrierRules.rate(s.carrier(1), key), 0.0001, key)
	t.near(CrewRules.deck_rate(s, s.carrier(0)), 1.0, 0.0001, "deck")
	# the same damage is repaired in the same time as on the enemy ship, with the way to it
	var time := [0.0, 0.0]
	for c: Ent in [s.carrier(0), s.carrier(1)]:
		c.sys.guns.hp = 20.0
	for i in 1200:
		s.step()
		for side in 2:
			if s.carrier(side).sys.guns.hp < 100.0:
				time[side] = s.t
	t.near(time[0], time[1], 1.5, "time of the repair")


func test_crew_repair() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	c.sys.radar.hp = 0.0
	c.sys.radar.out = true
	t.run(s, 1.0)
	t.check(_of(s, "engineer").any(func(p: Person) -> bool: return p.task == "repair" and p.thing == "radar"), "engineers go to the radar")
	t.check(t.until(s, 60.0, func() -> bool: return not c.sys.radar.out) > 0.0, "it works again")
	var fixed: Array = t.took_events(s, "fixed")
	t.check(fixed.size() == 1 and fixed[0].name != "", "somebody did it")
	t.check(t.until(s, 90.0, func() -> bool: return c.sys.radar.hp >= 100.0) > 0.0, "like new")
	t.same(t.took_events(s, "repaired").size(), 1, "one message")


func test_crew_slower_with_less_people() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	for p: Person in _of(s, "engineer") + _of(s, "gunner"):
		p.hp = 0.0
		p.task = "dead"
	t.run(s, 1.0)
	t.near(CarrierRules.rate(c, "guns"), CrewRules.FLOOR, 0.001, "guns")
	t.near(CarrierRules.rate(c, "engine"), 1.0, 0.001, "the engines go on")
	c.sys.engine.hp = 50.0
	t.run(s, 40.0)
	t.check(_of(s, "soldier").any(func(p: Person) -> bool: return p.task == "repair"), "soldiers help")
	t.check(c.sys.engine.hp > 56.0 and c.sys.engine.hp < 100.0, "slow repair: %.0f" % c.sys.engine.hp)


func test_crew_fire() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	var seen := false
	for i in 40: # hard hits start fires, never more than two
		CrewRules.hit(s, c, "guns", 45.0)
		seen = seen or not _crew(s).fires.is_empty()
		t.check(_crew(s).fires.size() <= CrewRules.FIRES, "not too many")
	t.check(seen, "a fire")
	s = t.quiet()
	c = s.carrier(0)
	_burn(s, "guns")
	var time: float = t.until(s, 60.0, func() -> bool: return _crew(s).fires.is_empty())
	t.check(time > 5.0 and time < 30.0, "it is out after %.0f s" % time)
	t.check(c.sys.guns.hp < 99.0 and c.sys.guns.hp > 80.0, "some damage: %.0f" % c.sys.guns.hp)
	t.same(t.took_events(s, "fire_out").size(), 1, "one message")
	# nobody can help: it ends alone, and it breaks nothing
	for p in _crew(s).people:
		p.hp = 0.0
		p.task = "dead"
	_burn(s, "radar")
	time = t.until(s, 200.0, func() -> bool: return _crew(s).fires.is_empty())
	t.check(time > 60.0, "a long fire: %.0f s" % time)
	t.check(c.sys.radar.hp > 10.0 and not c.sys.radar.out, "the radar still works")


func test_crew_hurt_and_well() -> void:
	var s: Sim = t.quiet()
	var p: Person = _of(s, "engineer")[0]
	CrewRules._wound(s, p, 500.0)
	t.near(p.hp, CrewRules.LAST, 0.001, "one hit does not kill")
	t.same(t.took_events(s, "crew_hurt").size(), 1, "message")
	t.run(s, 1.0)
	t.same(p.task, "carried", "carried")
	t.near(s.carrier(0).hands.repair, 1.0, 0.001, "the others do the work of one")
	CrewRules._wound(s, _of(s, "engineer")[1], 500.0)
	t.run(s, 1.0)
	t.check(s.carrier(0).hands.repair < 0.95, "without two they are slower")
	t.run(s, 50.0)
	t.same([p.place, p.to], ["sick_bay", ""], "in the sick bay")
	var time: float = t.until(s, 400.0, func() -> bool: return p.task != "heal" and s.carrier(0).hands.repair > 0.999)
	t.check(time > 120.0, "heals slowly: %.0f s" % time)


func test_crew_death_and_hire() -> void:
	var s: Sim = t.quiet()
	t.check(s.hire("gunner") != "", "nobody is missing")
	var p: Person = _of(s, "gunner")[0]
	CrewRules._wound(s, p, 500.0)
	CrewRules._wound(s, p, 500.0)
	t.same(t.took_events(s, "crew_dead").size(), 1, "message")
	t.run(s, 300.0)
	t.same([p.hp, p.task], [0.0, "dead"], "dead for good")
	t.same(s.hire("pilot") != "", true, "no pilot is missing")
	var men := s.sides[0].men
	t.same(s.hire("gunner"), "", "hire")
	t.check(s.hire("gunner") != "", "only one")
	t.check(s.sides[0].men < men, "it costs Manpower")
	t.run(s, 61.0)
	t.same(t.took_events(s, "hired").size(), 1, "on board")
	t.check(not _crew(s).people.has(p) and _of(s, "gunner").size() == 4, "a new gunner")
	t.same(_crew(s).lost.size(), 1, "the dead one is remembered")
	s.sides[0].men = 0.0
	CrewRules._wound(s, _of(s, "gunner")[1], 500.0)
	CrewRules._wound(s, _of(s, "gunner")[1], 500.0)
	t.check(s.hire("gunner") != "", "no Manpower left")


func test_crew_orders() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	t.check(s.crew_order("fire", "party") != "", "wrong order")
	c.sys.radar.hp = 90.0
	c.sys.guns.hp = 10.0
	t.same(CrewRules.fix_target(s, c), "guns", "the worst")
	s.crew_order("repair", "radar")
	t.same(CrewRules.fix_target(s, c), "radar", "the player chose")
	# guns
	var foes: Array[Ent] = []
	for i in 2:
		foes.append(s.add_unit("tank", 1, c.x + 60.0 + i * 25.0, c.z, 0.0))
	s.crew_order("fire", "hold")
	t.run(s, 1.0) # shots of the enemy do not count
	t.check(not s.shots.any(func(q: Dictionary) -> bool: return q.from == c.id), "hold fire")
	s.crew_order("fire", "target")
	t.run(s, 5.0)
	t.same(foes[0].hp, foes[0].hp_max, "no target, no shot")
	c.order = {"t": "attack", "target": foes[1].id}
	t.run(s, 12.0)
	t.check(foes[1].hp < foes[1].hp_max and foes[0].hp == foes[0].hp_max, "only the target")
	# aircraft
	s.crew_order("ready", "scout")
	var scout: Ent = s.own_units[0].filter(func(u: Ent) -> bool: return u.type == "scout")[0]
	scout.air = 20.0
	t.near(CrewRules.deck_rate(s, scout), 1.5, 0.05, "faster")
	t.run(s, 1.0)
	t.check(_of(s, "deck").any(func(p: Person) -> bool: return p.task == "fuel" and p.target == scout.id), "fuel for the scout")


func test_crew_assign() -> void:
	var s: Sim = t.quiet()
	var tank := s.carrier(0).bay[0]
	t.check(CrewRules.assign(s, _of(s, "gunner")[0], tank.id) != "", "not a gunner")
	var p: Person = _of(s, "soldier")[0]
	t.same(CrewRules.assign(s, p, tank.id), "", "a soldier")
	t.run(s, 20.0)
	t.same([p.task, p.place, p.there()], ["unit", "dock", true], "waits at the dock")
	CrewRules.assign(s, p, 0)
	t.check(p.task != "unit", "back")


func test_crew_walks_without_jumps() -> void:
	var s := Sim.new("hard", 21, true)
	var was := {}
	for i in 3000:
		s.step()
		if i % 400 == 0:
			CrewRules.hit(s, s.carrier(0), ["radar", "engine", "guns"][i / 400 % 3], 45.0)
		s.events.clear()
		for p in _crew(s).people:
			var now := [p.place, p.to, p.walk]
			var old: Array = was.get(p.id, now)
			if old[0] != now[0] and p.back == 0.0 and p.thing != "sea": # it arrived there, or it turned round
				t.check(old[1] == now[0], "%s jumps from %s to %s" % [p.name, old[0], now[0]])
			was[p.id] = now


func test_crew_save() -> void:
	var s: Sim = t.quiet()
	RefitRules.start(s, true)
	var c := s.carrier(0)
	for i in 6:
		CrewRules.hit(s, c, ["guns", "radar"][i % 2], 45.0)
	s.launch(0, "robots")
	s.crew_order("fire", "target")
	CrewRules._wound(s, _of(s, "deck")[0], 500.0)
	CrewRules._wound(s, _of(s, "deck")[0], 500.0)
	s.hire("deck")
	t.run(s, 3.0)
	s.events.clear()
	var back := Save.unpack(JSON.parse_string(JSON.stringify(Save.pack(s))))
	t.same(_crew(back).fire_rule, "target", "the order")
	t.same(_play(back), _play(s), "the same 100 s later")
	# a save from before there were people
	s = t.quiet()
	s.sides[0].crew = null
	s.carrier(0).hands = {}
	back = Save.unpack(Save.pack(s))
	t.check(back != null and _crew(back) != null and _crew(back).people.size() == 24, "an old war gets a crew")
	t.run(back, 2.0)


static func _play(s: Sim) -> String:
	var log := PackedStringArray()
	for i in 1000:
		s.step()
		for e in s.events:
			log.append(var_to_str(e))
		s.events.clear()
	for p in s.sides[0].crew.people:
		log.append("%s %.6f %s %s %.6f %s %.6f" % [p.name, p.hp, p.place, p.to, p.walk, p.task, p.skill])
	log.append(str(s._dice))
	return "\n".join(log)


func test_crew_same_seed() -> void:
	var ends := []
	for i in 2:
		var s := Sim.new("hard", 5, true)
		CrewRules.hit(s, s.carrier(0), "engine", 45.0)
		ends.append(_play(s))
	t.same(ends[0] == ends[1], true, "the same war")


func test_crew_is_cheap() -> void:
	var s: Sim = t.quiet()
	s.carrier(0).sys.guns.hp = 1.0
	_burn(s, "radar")
	t.run(s, 1.0)
	var began := Time.get_ticks_usec()
	for i in 1000:
		s.t += Sim.DT
		CrewRules.step(s)
	var cost := (Time.get_ticks_usec() - began) / 1000.0 / 1000.0
	print("  %.3f ms for each step" % cost)
	t.check(cost < 0.15, "too slow: %.3f ms" % cost)


static func _pilots_in(s: Sim, id: int) -> Array:
	return _of(s, "pilot").filter(func(p: Person) -> bool: return p.unit == id)


func test_crew_pilot_flies() -> void:
	var s: Sim = t.quiet()
	t.run(s, 2.0)
	var scout: Ent = s.own_units[0].filter(func(u: Ent) -> bool: return u.type == "scout")[0]
	s.order([scout], {"t": "move", "x": 500.0, "z": 830.0})
	t.run(s, 1.0)
	t.same(_pilots_in(s, scout.id).size(), 1, "a pilot goes to it")
	t.check(scout.deck and scout.ph == "", "the plane waits for the pilot")
	var time: float = t.until(s, 40.0, func() -> bool: return not scout.deck)
	t.check(time > 0.0 and time < 25.0, "it starts after %.0f s" % time)
	var p: Person = _pilots_in(s, scout.id)[0]
	t.check(CrewRules.away(s, p), "the pilot is away")
	for i in 60:
		CrewRules.hit(s, s.carrier(0), "guns", 45.0)
	t.same(p.hp, 100.0, "a hit on the ship does not hurt the pilot")
	s.order([scout], {"t": "idle"})
	t.check(t.until(s, 150.0, func() -> bool: return p.unit == 0) > 0.0, "climbs out")
	t.check(scout.deck and scout.ph == "", "after the landing")


func test_crew_no_pilot() -> void:
	var s: Sim = t.quiet()
	for p: Person in _of(s, "pilot"):
		p.hp = 0.0
		p.task = "dead"
	var scout: Ent = s.own_units[0].filter(func(u: Ent) -> bool: return u.type == "scout")[0]
	s.order([scout], {"t": "move", "x": 500.0, "z": 830.0})
	t.run(s, 2.0)
	t.check(scout.deck, "it waits")
	t.check(t.until(s, 40.0, func() -> bool: return not scout.deck) > 0.0, "then it flies alone")
	var said: Array = t.took_events(s, "say").filter(func(e: Dictionary) -> bool: return e.text.contains("no pilot"))
	t.same(said.size(), 1, "one message")


func test_crew_lost_with_the_plane() -> void:
	for near: bool in [false, true]:
		var s: Sim = t.quiet()
		var scout := s.add_unit("scout", 0, 900.0, 830.0, 0.0)
		scout.alt = 30.0
		scout.order = {"t": "move", "x": 900.0, "z": 830.0}
		var p: Person = _of(s, "pilot")[0]
		CrewRules.assign(s, p, scout.id)
		t.run(s, 0.5)
		if near:
			s.add_unit("gunboat", 0, 1000.0, 830.0, 0.0)
		s.events.clear()
		Combat.kill(s, scout)
		if not near:
			t.same([p.hp, p.task], [0.0, "dead"], "lost")
			t.same(t.took_events(s, "crew_dead").size(), 1, "message")
			continue
		t.same(t.took_events(s, "crew_saved").size(), 1, "saved")
		t.run(s, 10.0)
		t.check(CrewRules.away(s, p), "still in the boat")
		t.run(s, CrewRules.SAVE_TIME)
		t.check(p.back == 0.0 and p.alive() and p.goal == "sick_bay", "back on the ship, to the sick bay")


func test_crew_soldiers_ride() -> void:
	var s: Sim = t.quiet()
	t.same(s.launch(0, "robots"), 1, "a tank with robots")
	var tank: Ent = s.carrier(0).out[0]
	t.check(t.until(s, 20.0, func() -> bool: return not tank.aboard) > CrewRules.CLIMB_IN, "it waits for the soldiers")
	var riders := _of(s, "soldier").filter(func(p: Person) -> bool: return p.unit == tank.id)
	t.same(riders.size(), CrewRules.RIDERS, "soldiers in the tank")
	t.check(CarrierRules.to_bay(s, tank), "it comes back")
	t.run(s, 1.0)
	t.check(riders.all(func(p: Person) -> bool: return p.unit == 0 and p.alive()), "they climb out")


func test_crew_ways() -> void:
	for a: String in CrewRules.PLACES:
		for b: String in CrewRules.PLACES:
			t.near(ShipWays.length(a, b), ShipWays.length(b, a), 0.01, "%s - %s" % [a, b])
			t.check(ShipWays.length(a, b) < 190.0 and (a == b or ShipWays.length(a, b) > 8.0), "%s to %s: %.0f m" % [a, b, ShipWays.length(a, b)])
			t.check(CrewRules.walk_time(a, b) / CrewRules.HURRY <= CrewRules.CATCH_UP + 2.0, "a short enough run")


# ---------- posts and jobs ----------

func test_crew_experts() -> void:
	var s := Sim.new("normal", 7)
	for job: String in CrewRules.JOBS:
		t.same(_of(s, job).filter(CrewRules.expert).size(), 1 if job in ["engineer", "gunner", "deck"] else 0, job)


func test_crew_posts() -> void:
	var s := TestRefit._wreck()
	var crew := _crew(s)
	t.same(CrewRules.posts(s).gunner, {"need": 2, "filled": 2, "free": 3, "people": 4}, "the expert runs two guns")
	t.same(CrewRules.posts(s).engineer, {"need": 0, "filled": 0, "free": 6, "people": 6}, "engineers")
	t.near(s.carrier(0).hands.repair, 1.0, 0.001, "the start is normal")
	TestRefit._put(s, "star_room", "workshop")
	TestRefit._put(s, "deck_mount", "launcher")
	var one: Person = _of(s, "engineer").filter(func(p: Person) -> bool: return CrewRules.post_of(s, p) == "star_room")[0]
	t.check(not CrewRules.expert(one), "for one post the expert stays free")
	for key: String in ["repair", "guns", "deck"]:
		t.check(s.carrier(0).hands[key] > 0.9, "a usual ship is normal: " + key)
	# who has a post does not build and does not repair
	RefitRules.order(s, "bow_mount", "build", "flak")
	s.carrier(0).sys.guns.hp = 40.0
	for i in 60:
		t.run(s, 0.5)
		for p in crew.people:
			if crew.posts.has(p.id):
				t.check(p.task in ["watch", "shoot", "rest", "safe"], "%s has a post: %s" % [p.name, p.task])
	t.same([one.goal, one.task], ["workshop", "watch"], "at the machine")
	# but everybody fights fires
	for p: Person in _of(s, "engineer") + _of(s, "soldier"):
		if p != one:
			p.hp = 20.0
	_burn(s, "repair")
	t.run(s, 1.0)
	t.same(one.task, "fire", "a fire comes first")
	t.until(s, 200.0, func() -> bool: return crew.fires.is_empty())
	t.run(s, 1.0)
	t.same([one.task, CrewRules.post_of(s, one)], ["watch", "star_room"], "and then back")
	# hurt: nobody is left, soldiers do the work
	for p: Person in _of(s, "soldier"):
		p.hp = 100.0
	CrewRules._wound(s, one, 60.0)
	t.run(s, 1.0)
	t.same([CrewRules.post_of(s, one), CrewRules.posts(s).engineer.filled], ["", 0], "no post in bed")
	t.same(s.sides[0].refit.slots.star_room.manned, false, "nobody in the workshop")
	t.check(_of(s, "soldier").any(func(p: Person) -> bool: return p.task in ["repair", "build"]), "soldiers help")


func test_crew_hungry_ship() -> void:
	var s := TestRefit._wreck()
	for q: Array in [["aft_star", "generator", ""], ["engine", "big_engine", ""], ["star_room", "workshop", "dock_shop"], ["fore_star", "smelter", ""], ["bow_gun", "heavy_gun", "twin_gun"], ["deck_mount", "launcher", ""], ["bow_mount", "tubes", ""], ["fore_port", "magazine", ""]]:
		TestRefit._put(s, q[0], q[1], q[2])
	t.near(s.carrier(0).hands.repair, 0.72, 0.02, "3 engineers are left for repair")
	var all := CrewRules.posts(s)
	t.same([all.engineer.need, all.engineer.filled, all.engineer.free], [4, 4, 3], "engineers")
	t.same([all.gunner.need, all.gunner.filled, all.gunner.free], [7, 5, 0], "gunners")
	t.same([s.sides[0].refit.slots.bow_mount.manned, s.sides[0].refit.slots.fore_port.manned], [false, false], "two things work at half")


func test_crew_change_job() -> void:
	var s := TestRefit._wreck()
	var crew := _crew(s)
	var pilots := _of(s, "pilot")
	var p: Person = pilots[0]
	var men := s.sides[0].men
	t.check(CrewRules.can_change(s, p.id, "pilot") != "", "the same job")
	t.check(CrewRules.can_change(s, 999, "gunner") != "", "nobody")
	t.same(CrewRules.can_change(s, p.id, "gunner"), "", "possible")
	t.near(s.sides[0].men, men, 0.001, "only a question")
	t.same(s.change_job(p.id, "gunner"), "", "a pilot becomes a gunner")
	t.near(s.sides[0].men, men - 1.0, 0.001, "1 Manpower")
	t.same([p.job, p.skill, p.task], ["gunner", 0.0, "learn"], "learns")
	t.check(CrewRules.can_change(s, p.id, "pilot") != "", "not while learning")
	t.same(CrewRules.posts(s).gunner.free, 3, "does no work")
	t.run(s, 55.0)
	t.same(p.task, "learn", "a minute")
	t.run(s, 7.0)
	t.check(p.task != "learn" and CrewRules.fit(p), "ready")
	t.same(CrewRules.posts(s).gunner.people, 5, "5 gunners")
	t.same(t.took_events(s, "learned").size(), 1, "one message")
	t.same(CrewRules.change_job(s, pilots[1].id, "engineer"), "", "the second")
	t.check(CrewRules.can_change(s, pilots[2].id, "engineer") != "", "2 must stay")
	var hurt: Person = _of(s, "soldier")[0]
	CrewRules._wound(s, hurt, 500.0)
	t.check(CrewRules.can_change(s, hurt.id, "gunner") != "", "hurt")
	CrewRules._wound(s, hurt, 500.0)
	t.check(CrewRules.can_change(s, hurt.id, "gunner") != "", "dead")
	var rider: Person = _of(s, "soldier")[1]
	CrewRules.assign(s, rider, s.carrier(0).bay[0].id)
	t.check(CrewRules.can_change(s, rider.id, "gunner") != "", "away with a unit")
	s.sides[0].men = 0.0
	t.check(CrewRules.can_change(s, _of(s, "soldier")[2].id, "gunner") != "", "no Manpower")
	t.same(crew.people.size(), 24, "nobody is lost")
