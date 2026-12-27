class_name TestPeople
extends RefCounted
## The bodies of the crew: the right room, no jumps, nobody inside another person.

const DT := 1.0 / 20.0

var t: Object


## The rooms that belong to a place of the rules.
static func _rooms(place: String) -> Array:
	return {"deck": ["flight_deck", "flight_front"], "cabins": ["cabins", "mess"], "bunks": ["sick_bay", "workshop"], "sick_bay": ["sick_bay", "cabins", "workshop"], "hangar": ["hangar", "dock"], "dock": ["dock", "hangar"]}.get(place, [place])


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
				if room not in _rooms(w.p.place) and not (w.p.place == "cabins" and room == ShipFit.room_with("bunks")):
					wrong["%s is in %s, not in %s" % [w.p.job, room, w.p.place]] = true
		if i % 20 == 0:
			for a in people.walkers:
				for b in people.walkers:
					if a.p.id < b.p.id and a.done() and b.done() and a.goal not in ["", "away", "dead", "carried", "waits"] and b.goal not in ["", "away", "dead", "carried", "waits"] and a.at.distance_to(b.at) < 0.45:
						var pair := "%s / %s (%s, %s)" % [a.goal, b.goal, a.p.name, b.p.name]
						close[pair] = close.get(pair, 0) + 1
	t.same(jumps, 0, "%s: no jumps" % what)
	t.same(wrong.keys(), [], "%s: in the right room" % what)
	for pair: String in close.keys(): # two people who pass each other in a door for less than 0.2 s are fine
		if close[pair] < 4:
			close.erase(pair)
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
	t.check(hurt.size() > 0, "somebody is in bed")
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
	var s := _refit({})
	var people := _people(s)
	_watch(s, people, 2.0, "before")
	var p: Person = s.sides[0].crew.people[1]
	p.hp = 6.0
	var carried := false
	for i in 115:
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


## A war with a refit that has these looks: slot -> [state, item]
func _refit(rooms: Dictionary) -> Sim:
	var s: Sim = t.quiet()
	s.sides[0].refit = ShipRefit.new()
	RefitRules.start(s, true)
	for id: String in rooms:
		s.sides[0].refit.slots[id].merge({"state": rooms[id][0], "item": rooms[id][1], "hp": 100.0}, true)
	return s


## Without a sick bay the hurt lie in the cabins, and in the other room if it stands there.
func test_people_hurt_without_sick_bay() -> void:
	for star: Array in [["junk", ""], ["ok", "sick_bay"]]:
		var s := _refit({"port_room": ["locked", ""], "star_room": star})
		var people := _people(s)
		_watch(s, people, 2.0, "before")
		var p: Person = s.sides[0].crew.people[1]
		p.hp = 6.0
		var w := people._walker(p)
		for i in 125:
			_watch(s, people, 1.0, "carry, %s" % star[0])
			if p.task == "heal" and w.done() and w.what == "lie":
				break
		var want := "cabins" if star[1] == "" else "workshop"
		t.check(w.done() and w.what == "lie" and ShipPlan.room_at(w.at + Vector3(0, 0.2, 0)) == want, "in a bed in %s: %s %s" % [want, w.goal, w.at])
		people.free()
	ShipFit.update(null)


## Engineers build at each place of the ship, and fetch steel from the dock.
func test_people_build() -> void:
	var s := _refit({})
	var people := _people(s)
	var team: Array = s.sides[0].crew.people.filter(func(p: Person) -> bool: return p.job == "engineer").slice(0, 3)
	var eye := Transform3D(Basis(), Vector3(0, 60, 0))
	for slot: String in ShipSlots.AT:
		s.sides[0].refit.slots[slot].merge({"state": "build", "item": "bunks" if slot in ["port_room", "star_room"] else s.sides[0].refit.slots[slot].item}, true)
		for p: Person in team:
			p.task = "build"
			p.thing = slot
			p.place = RefitRules.SLOTS[slot].place
			p.to = ""
			p.target = 0
			people._put_at(people._walker(p), ShipSites.door_of(slot))
		for i in 400:
			people.sync(DT, eye)
		for p: Person in team:
			var w := people._walker(p)
			t.check(w.done() and w.what == "build" and ShipSites.spots(slot).any(func(o: ShipSites.Spot) -> bool: return o.at.distance_to(w.at) < 0.2), "%s builds at %s: %s %s" % [p.name, slot, w.goal, w.at])
			t.check(people.talk(p).length() > 5, "words for the work")
	# one of them gets steel
	var p: Person = team[0]
	var w := people._walker(p)
	p.target = 1
	p.thing = "port_room"
	p.place = "dock"
	for i in 3000:
		people.sync(DT, eye)
	t.check(w.done() and w.what == "fetch", "takes steel in the dock: %s" % w.goal)
	p.target = 0
	p.place = RefitRules.SLOTS[p.thing].place
	people.sync(DT, eye)
	t.check(w.got in ["box", "sheet"], "carries it: %s" % w.got)
	for i in 3000:
		people.sync(DT, eye)
	t.check(w.got == "" and w.what == "build", "brings it to the work: %s" % w.goal)
	people.free()
	ShipFit.update(null)


## New people from the bunks come on board. The others stay where they are.
func test_people_more() -> void:
	var s := _refit({"port_room": ["ok", "bunks"]})
	var people := _people(s)
	_watch(s, people, 5.0, "before")
	var was := people.walkers.map(func(w: ShipPeople.Walker) -> Vector3: return w.at)
	for i in 4:
		var p := Person.new()
		p.id = 100 + i
		p.name = "New %d" % i
		p.job = "engineer"
		p.place = "dock"
		p.goal = "dock"
		s.sides[0].crew.people.append(p)
	_watch(s, people, 0.1, "new")
	t.same(people.walkers.size(), 28, "all have a body")
	t.check(range(24).all(func(i: int) -> bool: return people.walkers[i].at.distance_to(was[i]) < 1.0), "the others stay")
	_watch(s, people, 60.0, "28 people")
	people.free()
	ShipFit.update(null)


## The rooms change all the time while people are in them.
func test_people_rooms_change() -> void:
	var s := _refit({})
	var people := _people(s)
	for i in 24:
		for id: String in ["port_room", "star_room"]:
			var to: Array = [["ok", "sick_bay"], ["wreck", "sick_bay"], ["locked", ""], ["ok", "bunks"], ["junk", ""], ["ok", "workshop"], ["empty", ""]][(i + int(id == "star_room") * 3) % 7]
			s.sides[0].refit.slots[id].merge({"state": to[0], "item": to[1], "hp": 100.0}, true)
		if i % 5 == 0:
			s.sides[0].crew.people[i].hp = 30.0
		_watch(s, people, 6.0, "change %d" % i)
	people.free()
	ShipFit.update(null)


## A replacement looks like a building site of the new thing. A cancelled one is no news.
func test_people_replacement() -> void:
	var r := ShipRefit.new()
	r.slots = {"port_room": {"state": "ok", "item": "sick_bay", "hp": 100.0}}
	t.same(ShipFit.look(r, "port_room"), "ok sick_bay", "before")
	r.queue.append({"slot": "port_room", "do": "swap", "item": "bunks", "done": 0.0})
	t.same(ShipFit.look(r, "port_room"), "ok sick_bay", "it waits")
	r.queue[0].done = 0.6
	t.same(ShipFit.look(r, "port_room"), "build bunks 2", "the new thing grows")
