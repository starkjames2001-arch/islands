class_name TestRounds
extends RefCounted
## The rounds of the last battle: who breaks off, where she goes, when she comes back, and that it always ends.

var t: SceneTree


## Kettle is ours, both carriers are near each other, and the first hit is made. The enemy holds only Redoubt.
func _duel() -> Sim:
	var s: Sim = t.quiet()
	for one in s.islands:
		if one.id != "redoubt":
			one.owner = 0
			t.remove_guns(s, one)
	for u: Ent in s.units.duplicate():
		if u.type != "carrier":
			s.leave(u)
	var c := s.carrier(1)
	var me := s.carrier(0)
	c.x = 1850.0
	c.z = 750.0
	me.x = 1740.0
	me.z = 830.0
	me.a = PI
	me.eels = 0
	c.eels = 0
	s.order([c], {"t": "attack", "target": me.id})
	s.t += 1000.0
	Combat.hit(s, c, 100.0, me.id)
	t.run(s, 0.5)
	t.check(s.duel.start > 0.0, "the first hit")
	return s


func _set_hull(e: Ent, part: float) -> void:
	e.hp = e.hp_max * part


func _said(s: Sim) -> String:
	return " / ".join(t.took_events(s, "say").map(func(e: Dictionary) -> String: return e.text))


func test_round_she_runs_and_comes_back() -> void:
	var s := _duel()
	var c := s.carrier(1)
	var me := s.carrier(0)
	t.same(s.duel.round, 1, "round 1")
	_set_hull(c, 0.65)
	t.run(s, 1.0)
	t.check(s.duel.away and s.duel.kind == "runs" and s.duel.isle == "redoubt", "she runs to Redoubt: %s" % s.duel)
	t.check(TorpedoRules.smokes(s), "behind smoke")
	t.check("to Redoubt. Follow it, or repair now" in _said(s), "the radio says it")
	# the player stays away and repairs
	me.x = 300.0
	me.z = 800.0
	var hull := c.hp
	var time: float = t.until(s, 200.0, func() -> bool: return not s.duel.away)
	t.check(time > 40.0 and time < 110.0, "she comes back after a short time: %.0f" % time)
	t.check(c.hp > hull + 0.05 * c.hp_max and c.hp < hull + 0.3 * c.hp_max, "with a part of the hull: %.0f, %.0f" % [hull, c.hp])
	t.check("comes back with" in _said(s), "the radio says it again")
	t.same(c.order.t, "attack", "she attacks")
	t.same(s.duel.round, 2, "round 2")
	t.check(not s.story.filter(func(q: Dictionary) -> bool: return q.do == "flee" and q.round == 1).is_empty(), "in the log")
	t.check(WarLog.moments(s).any(func(q: Dictionary) -> bool: return q.text == "Round 1: the enemy carrier ran away with 65% hull"), str(WarLog.moments(s)))


func test_round_she_fights_where_she_is() -> void:
	var s := _duel()
	var c := s.carrier(1)
	var me := s.carrier(0)
	var tank := s.add_unit("tank", 1, 1984.0, 408.0, 0.0)
	_set_hull(c, 0.65)
	t.run(s, 1.0)
	t.check(t.until(s, 100.0, func() -> bool: return s.duel.there) > 0.0, "she is there")
	me.x = c.x - 150.0
	me.z = c.z
	t.run(s, 1.0)
	t.check(not s.duel.away, "the player followed: she fights")
	t.check("fights at Redoubt" in _said(s), "the radio names the place")
	t.check(tank.order.t == "attack" and tank.order.target == me.id, "her tank helps: %s" % tank.order)


func test_round_three_and_no_place() -> void:
	var s := _duel()
	var c := s.carrier(1)
	s.duel.round = 3
	_set_hull(c, 0.2)
	t.run(s, 1.0)
	t.check(not s.duel.away, "in the last round nobody runs")
	s = _duel()
	c = s.carrier(1)
	s.island("redoubt").owner = 0
	t.remove_guns(s, s.island("redoubt"))
	_set_hull(c, 0.65)
	t.run(s, 1.0)
	t.check(not s.duel.away and s.duel.round == 3, "no place: she fights to the end")
	t.check("no safe place" in _said(s), "and the radio says it")
	s = _duel()
	c = s.carrier(1)
	c.sys.engine.out = true
	c.sys.engine.hp = 0.0
	_set_hull(c, 0.65)
	t.run(s, 1.0)
	t.check(not s.duel.away, "she cannot run without engines")


func test_round_the_player_breaks_off() -> void:
	var s := _duel()
	var me := s.carrier(0)
	var c := s.carrier(1)
	_set_hull(me, 0.4)
	s.order([me], {"t": "move", "x": 900.0, "z": 830.0})
	var time: float = t.until(s, 40.0, func() -> bool: return s.duel.away)
	t.check(time > 0.0 and s.duel.kind == "waits", "she lets the weaker ship go: %.1f" % time)
	t.check("lets you go" in _said(s), "a message")
	var gap := me.dist_to(c)
	t.run(s, 20.0)
	t.check(s.duel.away and me.dist_to(c) > gap + 80.0, "the ship gets away")
	var pack := s.add_unit("gunboat", 1, me.x + 200.0, me.z, 0.0)
	s.order([pack], {"t": "attack", "target": me.id})
	t.run(s, 6.0)
	t.same(pack.order.t, "move", "her boats leave it alone too")
	t.check(t.until(s, 100.0, func() -> bool: return not s.duel.away) > 0.0, "then she comes")
	# a stronger ship that sails away gets no pause
	s = _duel()
	_set_hull(s.carrier(0), 0.8)
	s.order([s.carrier(0)], {"t": "move", "x": 900.0, "z": 830.0})
	t.run(s, 15.0)
	t.check(not s.duel.away, "no pause for a strong ship")


func test_round_always_ends() -> void:
	var s := _duel()
	s.duel.start = s.t - TorpedoRules.FIGHT_MOST - 1.0
	_set_hull(s.carrier(1), 0.6)
	t.run(s, 1.0)
	t.check(s.duel.round == 3 and not s.duel.away, "after a long time nobody runs")
	s.duel.start = s.t - TorpedoRules.FIGHT_MOST - TorpedoRules.PRESS - 1.0
	t.run(s, 1.0)
	t.same(s.carrier(1).sys.engine.power, 4, "and she uses all power to reach the player")
	# the pause itself is short, also at the end of the time
	s = _duel()
	s.duel.start = s.t - TorpedoRules.FIGHT_MOST + 5.0
	_set_hull(s.carrier(1), 0.65)
	t.run(s, 1.0)
	t.check(s.duel.away and s.duel.until - s.t < 21.0, "a short pause: %s" % s.duel)
	# Kettle is lost again: she has her shield, and the pause is over
	s.island("kettle").owner = 1
	t.run(s, 1.0)
	t.check(not s.duel.away and s.duel.start > 0.0, "shield")
	t.run(s, TorpedoRules.SHIELD + 1.0)
	t.check(s.duel.start < 0.0 and s.duel.round == 1, "after a minute the next battle is a new one")


func test_round_old_and_new_save() -> void:
	var s := _duel()
	_set_hull(s.carrier(1), 0.65)
	t.run(s, 2.0)
	var back := Save.unpack(Save.pack(s))
	t.same(back.duel, s.duel, "a pause in the save")
	t.run(back, 5.0)
	s.duel = {"away": true, "fled": true, "until": s.t + 10.0, "found": true, "broke": true} # version 0.9.0
	back = Save.unpack(Save.pack(s))
	t.run(back, 20.0)
	t.check(not back.duel.away and back.duel.round >= 2, "an old war goes on: %s" % back.duel)


func test_round_goal_line() -> void:
	var s := _duel()
	var u := Ui.new()
	u.crew = UiCrew.new()
	u.crew.ui = u
	u.setup(s)
	for mode: String in ["bridge", "map", "hangar", "weapons"]:
		u.mode = mode
		u.goals.update(u)
		t.same(u.goals.text, "Round 1 of 3: sink the enemy carrier, 140 m NE", mode)
	t.same(u.goals.foe, s.carrier(1), "a mark in the views")
	_set_hull(s.carrier(1), 0.65)
	t.run(s, 1.0)
	u.goals.update(u)
	t.check(u.goals.text.begins_with("Follow it, ") and "65% hull" in u.goals.text and "Or repair: it is back in 1:" in u.goals.text, u.goals.text)
	t.same(u.goals.isle, "redoubt", "the place")
	t.check(u.goals.text.length() < 100, "short")
	s.duel.kind = "waits"
	u.goals.update(u)
	t.check(u.goals.text.begins_with("Repair now: the enemy carrier comes in "), u.goals.text)
	s.duel.away = false
	s.duel.round = 3
	u.goals.update(u)
	t.check(u.goals.text.begins_with("Last round: sink"), u.goals.text)
	u.crew.free()
	u.free()
