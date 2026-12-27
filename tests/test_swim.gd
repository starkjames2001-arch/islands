class_name TestSwim
extends RefCounted
## People from lost planes and tanks who wait for a boat.

var t: Object

const SEA := Vector2(900, 830) ## open water


static func _crew(s: Sim) -> ShipCrew:
	return s.sides[0].crew


static func _of(s: Sim, job: String) -> Array:
	return _crew(s).people.filter(func(p: Person) -> bool: return p.job == job)


## The ship is far away, and nobody else is there.
func _war() -> Sim:
	var s: Sim = t.quiet()
	for u: Ent in s.own_units[0].duplicate() + s.own_units[1].duplicate():
		if u.type != "carrier":
			s.leave(u)
	_place(s.carrier(0), 300.0, 1450.0)
	t.run(s, 1.0)
	return s


static func _place(u: Ent, x: float, z: float) -> void:
	u.x = x
	u.z = z
	u.home = Vector2(x, z)
	u.order = {"t": "idle"}
	u.clear_path()
	u.snapshot()


## Shoots down a plane with this pilot (or a tank with these soldiers).
func _lose(s: Sim, at: Vector2, who: Array) -> void:
	var u := s.add_unit("scout" if who[0].job == "pilot" else "tank", 0, at.x, at.y, 0.0)
	if u.type == "scout":
		u.alt = 30.0
	for p: Person in who:
		p.unit = u.id
	Combat.kill(s, u)


func test_swim_time_out() -> void:
	var s := _war()
	var p: Person = _of(s, "pilot")[0]
	_lose(s, SEA, [p])
	t.same([s.rafts.size(), p.task, p.alive()], [1, "swim", true], "swims")
	t.check(CrewRules.away(s, p), "not on the ship")
	t.run(s, 2.0)
	var call: Array = t.took_events(s, "swim_call")
	t.same(call.size(), 1, "one call")
	t.check(call[0].text.begins_with(p.name + " is in the water near ") and call[0].text.ends_with(" 88 s") or call[0].text.ends_with(" 89 s"), call[0].text)
	# such a person cannot do anything else
	var scout := s.add_unit("scout", 0, 100.0, 100.0, 0.0)
	t.check(CrewRules.assign(s, p, scout.id) != "", "gets no unit")
	t.check(s.hire("pilot") != "", "nobody is hired for the living")
	t.check(not _crew(s).people.any(func(q: Person) -> bool: return q != p and q.id == p.id), "exists one time")
	var well := p.hp
	for i in 3:
		CrewRules.hit(s, s.carrier(0), "guns", 45.0)
	t.same(p.hp, well, "a hit on the ship does not hurt the swimmer")
	t.run(s, SwimRules.TIME - 5.0)
	t.check(p.alive() and p.unit == 0 and p.task == "swim", "still there: " + p.task)
	s.events.clear()
	t.run(s, 5.0)
	t.same([p.alive(), p.task, p.back, s.rafts.size()], [false, "dead", 0.0, 0], "too late")
	t.same(t.took_events(s, "swim_lost").size(), 1, "one message")
	t.same([s.swim.saved, s.swim.lost], [0, 1], "counted")
	t.check(WarLog.dead(s).any(func(q: Dictionary) -> bool: return q.name == p.name), "in the list of the dead")
	t.same(s.hire("pilot"), "", "now a new one can come")
	t.run(s, 61.0)
	t.same(_of(s, "pilot").size(), 4, "four pilots")


func test_swim_each_type_saves() -> void:
	for type: String in SwimRules.REACH:
		var s := _war()
		var p: Person = _of(s, "pilot")[0]
		p.skill = 2.5
		_lose(s, SEA, [p])
		var u := s.carrier(0) if type == "carrier" else s.add_unit(type, 0, 0.0, 0.0, 0.0)
		_place(u, SEA.x - 300.0, SEA.y)
		if type == "lifter":
			u.alt = 30.0
			_place(s.carrier(0), 600.0, 700.0)
		t.same(s.command(0, [u], SEA.x + 5.0, SEA.y), "", type)
		t.same(u.order.get("swim"), s.rafts[0].id, "%s: a right click next to the mark" % type)
		var time := SwimRules.time_to(s, u, s.rafts[0])
		var real: float = t.until(s, 90.0, func() -> bool: return s.rafts.is_empty())
		t.check(real > 3.0 and absf(real - time) < maxf(4.0, real * 0.3), "%s: %.0f s, and it said %.0f s" % [type, real, time])
		var done: Array = t.took_events(s, "rescue")
		t.check(done.size() == 1 and done[0].by == type and done[0].names[0] == p.name, "one message")
		t.same([p.task, p.saved_by, p.skill], ["saved", type, 3.0], "saved, better, but never more than 3")
		t.check(not u.order.has("swim"), "the order is done")
		t.run(s, CrewRules.SAVE_TIME + 1.0)
		t.check(p.back == 0.0 and p.alive() and p.goal == "sick_bay" and p.hp < 50.0, "back on the ship, hurt")
		t.check(s.story.any(func(q: Dictionary) -> bool: return q.do == "rescue"), "in the log of the war")
		t.check(WarLog.moments(s).any(func(q: Dictionary) -> bool: return " saved " + p.name in q.text), "and on the end screen")


func test_swim_near_boat_saves_at_once() -> void:
	var s := _war()
	var p: Person = _of(s, "pilot")[0]
	s.add_unit("gunboat", 0, SEA.x + 100.0, SEA.y, 0.0)
	_lose(s, SEA, [p])
	t.same([s.rafts.size(), p.task, p.skill, s.swim.saved], [0, "saved", 1.0, 1], "like before")


func test_swim_orders() -> void:
	var s := _war()
	var p: Person = _of(s, "pilot")[0]
	_lose(s, SEA, [p])
	var tank := s.add_unit("tank", 0, SEA.x - 350.0, SEA.y, 0.0)
	var boat := s.add_unit("gunboat", 0, SEA.x - 600.0, SEA.y + 20.0, 0.0)
	var raft := s.rafts[0]
	t.same(s.command(0, [tank], raft.x, raft.z), "", "a tank only drives there")
	t.check(not tank.order.has("swim") and SwimRules.command(s, [tank] as Array[Ent], raft, false) == SwimRules.CANNOT, "it cannot save")
	s.order([tank], {"t": "idle"})
	t.same(s.command(0, [tank, boat], raft.x, raft.z), "", "a group")
	t.check(boat.order.has("swim") and tank.order.t == "idle", "only the boat of a group goes")
	s.order([boat], {"t": "hold"})
	t.run(s, 3.0)
	t.same(boat.order.t, "hold", "a new order counts")
	t.same(s.rescue(raft.id), "", "the button")
	t.check(boat.order.has("swim"), "sends the boat")
	t.check(s.rescue(77) != "", "nobody there")
	# after the rescue the rest of the route
	s.command(0, [boat], SEA.x, SEA.y + 300.0, null, true)
	t.check(t.until(s, 60.0, func() -> bool: return s.rafts.is_empty()) > 0.0, "saved")
	t.run(s, 1.0)
	t.near(boat.order.get("z", 0.0), SEA.y + 300.0, 1.0, "then it goes on")
	t.check(boat.squad == "", "no squad")


func test_swim_squad_boat() -> void:
	var s := _war()
	var boats: Array[Ent] = []
	for i in 3:
		boats.append(s.add_unit("gunboat", 0, SEA.x - 500.0, SEA.y + i * 20.0, 0.0))
	s.squads.make(boats)
	_lose(s, SEA, [_of(s, "pilot")[0]])
	t.run(s, 5.0)
	t.check(not boats.any(func(u: Ent) -> bool: return u.order.has("swim")), "too far, and a squad stays together")
	s.rescue(s.rafts[0].id)
	t.same(boats.filter(func(u: Ent) -> bool: return u.squad == "").size(), 1, "one boat leaves the squad")
	t.check(t.until(s, 60.0, func() -> bool: return s.rafts.is_empty()) > 0.0, "and saves")


func test_swim_boats_help_alone() -> void:
	for row: Array in [["idle", 350.0, true], ["hold", 350.0, false], ["move", 350.0, false], ["idle", 600.0, false]]:
		var s := _war()
		var boat := s.add_unit("gunboat", 0, SEA.x - row[1], SEA.y, 0.0)
		if row[0] == "hold":
			s.order([boat], {"t": "hold"})
		elif row[0] == "move":
			s.order([boat], {"t": "move", "x": SEA.x - 900.0, "z": SEA.y})
		_lose(s, SEA, [_of(s, "pilot")[0]])
		t.run(s, 2.0)
		t.same(boat.order.has("swim"), row[2], "%s, %d m" % [row[0], row[1]])
		var call: Array = t.took_events(s, "swim_call")
		t.same(call[0].text.contains("A gunboat goes there"), row[2], "the call says it")
		if row[2]:
			t.run(s, 60.0)
			t.check(s.rafts.is_empty(), "saved")
			t.near(boat.x, SEA.x - row[1], 20.0, "and back at its place")


func test_swim_calls_join() -> void:
	var s := _war()
	var men := _of(s, "soldier")
	_lose(s, SEA, [men[0], men[1]])
	_lose(s, SEA + Vector2(30, 0), [_of(s, "pilot")[0]])
	t.same(s.rafts.size(), 1, "one place")
	_lose(s, SEA + Vector2(400, 0), [_of(s, "pilot")[1]])
	t.same(s.rafts.size(), 2, "two places")
	t.run(s, 3.0)
	var calls: Array = t.took_events(s, "swim_call")
	t.same(calls.size(), 1, "one call for all of this moment")
	t.check(calls[0].text.begins_with("4 people wait for a boat near"), calls[0].text)
	var times: Array[float] = []
	for i in 6: # a loss each 5 seconds
		_lose(s, Vector2(500.0 + i * 100.0, 800.0), [(_of(s, "pilot") + men)[2 + i]])
		for k in 50:
			s.step()
			for e in s.events:
				if e.type == "swim_call":
					times.append(s.t)
			s.events.clear()
	t.check(times.size() >= 1 and times.size() <= 2, "few calls: %d" % times.size())
	for i in range(1, times.size()):
		t.check(times[i] - times[i - 1] >= SwimRules.CALL, "not more than one each 20 s")
	# the same place later: more time for all
	s = _war()
	_lose(s, SEA, [_of(s, "pilot")[0]])
	t.run(s, 60.0)
	_lose(s, SEA, [_of(s, "pilot")[1]])
	t.run(s, 60.0)
	t.same([s.rafts.size(), s.rafts[0].who.size()], [1, 2], "one mark for one place")


func test_swim_on_land() -> void:
	var s := _war()
	var one := s.island("maren")
	t.remove_guns(s, one)
	var men := _of(s, "soldier").slice(0, 2)
	_lose(s, Vector2(one.x, one.z), men)
	var raft := s.rafts[0]
	t.same(raft.isle, "maren", "on land")
	t.check(s.nav.is_water(raft.boat_x, raft.boat_z), "a boat stops in the water")
	t.run(s, 2.0)
	t.check(" hide on Maren. " in t.took_events(s, "swim_call")[0].text, "the words")
	var boat := s.add_unit("gunboat", 0, raft.boat_x, raft.boat_z + 500.0, 0.0)
	s.rescue(raft.id)
	t.check(t.until(s, 80.0, func() -> bool: return s.rafts.is_empty()) > 0.0, "they come to the coast")
	t.check(men.all(func(p: Person) -> bool: return p.task == "saved") and boat.hp > 0.0, "both are saved")


func test_swim_save() -> void:
	var s := _war()
	RefitRules.start(s, true)
	var boat := s.add_unit("gunboat", 0, SEA.x - 300.0, SEA.y, 0.0)
	_lose(s, SEA, [_of(s, "pilot")[0]])
	_lose(s, SEA + Vector2(700, 0), [_of(s, "pilot")[1]])
	t.run(s, 5.0)
	t.check(boat.order.has("swim"), "a boat is on its way")
	s.events.clear()
	var back := Save.unpack(JSON.parse_string(JSON.stringify(Save.pack(s))))
	t.same(back.rafts, s.rafts, "the same people")
	t.same(TestSave._play(back, 1500), TestSave._play(s, 1500), "the same 150 s later")
	t.same([back.swim.saved, back.swim.lost], [1, 1], "one saved, one lost")


## A war that was saved before 0.9 has no word of this.
func test_swim_old_save() -> void:
	var s := _war()
	RefitRules.start(s, true)
	var old := JSON.stringify(Save.pack(s))
	for word: String in ["rafts", "swim", "saved_by"]:
		t.check('"%s"' % word not in old, "not in a save without a case: " + word)
	var back := Save.unpack(JSON.parse_string(old))
	t.check(back.rafts.is_empty() and back.swim.first == 0, "nobody is in the water")
	_lose(back, SEA, [_of(back, "pilot")[0]])
	t.run(back, 95.0)
	t.same(back.swim.lost, 1, "the rules work in it")


func test_swim_goal_line() -> void:
	var s := _war()
	var u := Ui.new()
	u.swim = UiSwimmers.new()
	u.swim.ui = u
	u.setup(s)
	u.mode = "map"
	var boat := s.add_unit("gunboat", 0, SEA.x - 300.0, SEA.y, 0.0)
	s.order([boat], {"t": "hold"}) # so it does not go alone
	u.goals.update(u)
	var before: String = u.goals.id
	_lose(s, SEA, [_of(s, "pilot")[0]])
	t.run(s, 2.0)
	u.swim._known.clear()
	u.goals.update(u)
	t.check(u.goals.id == "rescue" and "Right click the orange mark" in u.goals.text, u.goals.text)
	s.rescue(s.rafts[0].id)
	u.swim._known.clear()
	u.goals.update(u)
	t.check("goes to" in u.goals.text, u.goals.text)
	t.run(s, 60.0)
	u.goals.update(u)
	t.same(u.goals.id, before, "the old goal comes back")
	_lose(s, SEA, [_of(s, "pilot")[1]])
	t.run(s, 2.0)
	u.goals.update(u)
	t.same(u.goals.id, before, "only the first time in a war")
	s.swim.first = 0
	s.order([boat], {"t": "hold"})
	_lose(s, SEA - Vector2(0, 330), [_of(s, "soldier")[0], _of(s, "soldier")[1], _of(s, "soldier")[2]])
	t.run(s, 2.0)
	u.swim._known.clear()
	for raft: Dictionary in s.rafts:
		if raft.who.size() == 3:
			s.swim.first = raft.id
	var words: String = u.swim.goal().get("text", "") # at sea, too far for the boat
	t.check("2 others are in the water" in words, "three people: " + words)
	u.swim.free()
	u.free()


func test_swim_words() -> void:
	var s := _war()
	var rng := RandomNumberGenerator.new()
	var p: Person = _of(s, "pilot")[0]
	var friend: Person = _of(s, "pilot")[1]
	_lose(s, SEA, [p])
	t.run(s, 1.0)
	t.same(ShipLines.moment(s, friend, {"friend": ""}), "friend_swim", "a friend asks for help")
	s.add_unit("gunboat", 0, SEA.x, SEA.y, 0.0)
	t.run(s, 4.0)
	t.same(p.task, "saved", "saved")
	t.check(ShipLines.moment(s, friend, {"friend": ""}) not in ["friend_hurt", "friend_hurt_bed", "friend_swim"], "not in bed yet")
	t.run(s, CrewRules.SAVE_TIME + 20.0)
	var words := ShipLines.say(s, p, rng)
	t.check("unboat" in words, "tells who came: " + words)
	t.check(ShipLines.moment(s, p, {"me": p.name}) != "saved", "one time")
	var other: Person = _of(s, "pilot")[2]
	_lose(s, SEA + Vector2(500, 0), [other])
	t.run(s, 95.0)
	var about := []
	for i in 8:
		s.t += 20.0
		about.append(ShipLines.moment(s, friend, {"friend": ""}))
	t.check("friend_sea" in about, "a comrade misses him: %s" % [about])


func test_swim_computer_player() -> void:
	var s := Sim.new("normal", 77, true)
	t.run(s, 40.0)
	s.rafts.clear()
	var boat := s.add_unit("gunboat", 0, 0.0, 0.0, 0.0)
	var at := s.carrier(0)
	_place(boat, at.x + 420.0, at.z)
	boat.led = true
	_lose(s, Vector2(at.x + 750.0, at.z), [_of(s, "soldier")[0]])
	t.run(s, 2.0)
	t.check(SwimRules._going(s, s.rafts[-1]).size() == 1, "it sends somebody")
