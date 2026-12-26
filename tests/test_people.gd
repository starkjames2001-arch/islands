class_name TestPeople
extends RefCounted
## The bodies of the crew: the right room, no jumps, nobody inside another person.

const DT := 1.0 / 20.0

var t: Object


## The rooms that belong to a place of the rules.
static func _rooms(place: String) -> Array:
	return {"deck": ["flight_deck", "flight_front"], "cabins": ["cabins", "mess"], "hangar": ["hangar", "dock"], "dock": ["dock", "hangar"]}.get(place, [place])


## Runs the war and the bodies, and looks at every person in every picture.
func _watch(s: Sim, people: ShipPeople, seconds: float, what: String) -> void:
	var eye := Transform3D(Basis(), Vector3(0, 60, 0))
	var was := {}
	var close := {}
	var jumps := 0
	var wrong := {}
	for i in roundi(seconds / DT):
		if i % 2 == 0:
			s.step()
			s.events.clear()
		people.sync(DT, eye)
		for w in people.walkers:
			var out := w.goal in ["away", "dead"] or w.p.task == "unit"
			if was.has(w.p.id) and not out and w.late <= 20.0:
				var far: float = w.at.distance_to(was[w.p.id])
				if far > 4.6 * DT + 0.12:
					jumps += 1
					if jumps < 4:
						print("  %s jumps %.2f m, %s, %s to %s" % [w.p.name, far, w.goal, w.p.place, w.p.to])
			if out:
				was.erase(w.p.id)
			else:
				was[w.p.id] = w.at
			if w.p.to == "" and w.done() and not out and w.bearer < 0 and w.carries < 0 and w.goal not in ["", "waits"] and w.p.task != "carried":
				var room := ShipPlan.room_at(w.at + Vector3(0, 0.3, 0))
				if room not in _rooms(w.p.place):
					wrong["%s is in %s, not in %s" % [w.p.job, room, w.p.place]] = true
		if i % 20 == 0:
			for a in people.walkers:
				for b in people.walkers:
					if a.p.id < b.p.id and a.done() and b.done() and a.goal not in ["", "away", "dead", "carried", "waits"] and b.goal not in ["", "away", "dead", "carried", "waits"] and a.at.distance_to(b.at) < 0.45:
						close["%s / %s (%s, %s)" % [a.goal, b.goal, a.p.name, b.p.name]] = true
	t.same(jumps, 0, "%s: no jumps" % what)
	t.same(wrong.keys(), [], "%s: in the right room" % what)
	t.same(close.keys(), [], "%s: nobody inside another" % what)


func _people(s: Sim) -> ShipPeople:
	var people := ShipPeople.new()
	people.setup(s)
	people._rng.seed = 3
	return people


func test_people_all_day() -> void:
	var s: Sim = t.quiet()
	var people := _people(s)
	t.same(people.walkers.size(), 24, "all have a body")
	t.check(people.walkers.all(func(w: ShipPeople.Walker) -> bool: return w.done()), "at the start all are at work")
	for i in 3: # a change of the shift in each part
		s.t = CrewRules.SHIFT * (i + 1) - 5.0
		_watch(s, people, 100.0, "shift %d" % i)
	var late := people.walkers.filter(func(w: ShipPeople.Walker) -> bool: return not w.done())
	t.check(late.size() <= 3, "they arrive: %d are late" % late.size())
	people.free()


func test_people_battle() -> void:
	var s: Sim = t.quiet()
	var people := _people(s)
	var c := s.carrier(0)
	_watch(s, people, 5.0, "peace")
	c.hurt = s.t + 60.0
	_watch(s, people, 45.0, "alarm")
	c.sys.guns.hp = 40.0
	s.sides[0].crew.fires["gun_room"] = {"key": "guns", "heat": 0.8, "since": s.t}
	_watch(s, people, 30.0, "fire")
	for i in 40:
		CrewRules.hit(s, c, ["guns", "engine", "radar"][i % 3], 45.0)
		_watch(s, people, 1.5, "hits")
	_watch(s, people, 120.0, "after it")
	var hurt := s.sides[0].crew.people.filter(func(p: Person) -> bool: return p.task == "heal" and p.there())
	t.check(hurt.size() > 0, "somebody is in the sick bay")
	people.free()


## The rules change their mind all the time.
func test_people_turn_round() -> void:
	var s: Sim = t.quiet()
	var people := _people(s)
	var c := s.carrier(0)
	for i in 30:
		if i % 3 == 0:
			c.hurt = s.t if i % 2 == 0 else -99.0
		c.sys[["engine", "radar", "guns"][i % 3]].hp = 60.0 + i % 4 * 10.0
		_watch(s, people, 4.0, "change %d" % i)
	people.free()


func test_people_carry() -> void:
	var s: Sim = t.quiet()
	var people := _people(s)
	_watch(s, people, 2.0, "before")
	var p: Person = s.sides[0].crew.people[1]
	p.hp = 6.0
	var carried := false
	for i in 80:
		_watch(s, people, 1.0, "carry")
		carried = carried or people._walker(p).goal == "carried"
	t.check(carried, "somebody carries the hurt person")
	var w := people._walker(p)
	t.check(w.done() and w.what == "lie" and ShipPlan.room_at(w.at) == "sick_bay", "in a bed: %s %s" % [w.goal, w.at])
	people.rooms = ["sick_bay"]
	_watch(s, people, 1.0, "look")
	t.check(w.shown and w.body.visible, "the player sees the hurt person")
	t.check(people.walkers.all(func(q: ShipPeople.Walker) -> bool: return q.carries < 0), "the bearer is free again")
	people.free()


func test_people_fly() -> void:
	var s: Sim = t.quiet()
	var people := _people(s)
	var scout: Ent = s.own_units[0].filter(func(u: Ent) -> bool: return u.type == "scout")[0]
	s.order([scout], {"t": "move", "x": 500.0, "z": 830.0})
	_watch(s, people, 30.0, "start")
	t.check(not scout.deck, "it flies")
	var away := people.walkers.filter(func(w: ShipPeople.Walker) -> bool: return w.goal == "away")
	t.same(away.size(), 1, "the pilot is not on the ship")
	s.order([scout], {"t": "idle"})
	_watch(s, people, 120.0, "landing")
	t.check(people.walkers.all(func(w: ShipPeople.Walker) -> bool: return w.goal != "away"), "the pilot is back")
	people.free()


func test_people_talk() -> void:
	var s: Sim = t.quiet()
	var people := _people(s)
	_watch(s, people, 3.0, "before")
	var w := people.walkers[0]
	var eye := Transform3D(Basis(), w.at + Vector3(cos(w.a), 0, sin(w.a)) * 1.4 + Vector3(0, 1.7, 0)).looking_at(w.at + Vector3(0, 1.4, 0))
	people.sync(0.05, eye)
	t.same(people.facing(eye), w.p, "sees the person")
	t.same(people.facing(eye.rotated_local(Vector3.UP, PI)), null, "and nobody behind")
	var last := ""
	for i in 300: # every person has words for every moment
		var p: Person = s.sides[0].crew.people[i % 24]
		if i == 100:
			s.carrier(0).sys.radar.out = true
		if i == 200:
			s.sides[0].crew.fires["radar"] = {"key": "radar", "heat": 0.5, "since": s.t}
		var line := people.talk(p)
		t.check(line.length() > 5 and line != last and not line.contains("{") and not line.contains("  "), "a new line: " + line)
		last = line
	people.leave()
	people.free()


func test_people_are_cheap() -> void:
	var s: Sim = t.quiet()
	var people := _people(s)
	people.rooms = ShipPlan.ROOMS.keys()
	s.carrier(0).hurt = s.t
	t.run(s, 1.0)
	var eye := Transform3D(Basis(), Vector3(-10, 17, 0))
	var began := Time.get_ticks_usec()
	for i in 300:
		people.sync(1.0 / 60.0, eye)
	var cost := (Time.get_ticks_usec() - began) / 300.0 / 1000.0
	print("  %.2f ms for each picture, %d people" % [cost, people.count])
	t.check(cost < 3.0, "too slow: %.2f ms" % cost)
	people.free()
