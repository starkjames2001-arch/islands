class_name TestSave
extends RefCounted
## A saved war must go on exactly like the war that was never saved.

var t: Object


static func _play(s: Sim, steps: int) -> String:
	var log := PackedStringArray()
	for i in steps:
		s.step()
		for e in s.events:
			log.append(var_to_str(e))
		s.events.clear()
	for u: Ent in s.units + s.buildings + s.missiles:
		log.append("%d %s %.9f %.9f %.9f %.9f" % [u.id, u.type, u.x, u.z, u.a, u.hp])
	log.append("%d %.9f %.9f" % [s._dice, s.sides[0].steel, s.sides[1].fuel])
	return "\n".join(log).md5_text()


## A war with squads, a route, units that leave the bay, shells and torpedoes.
func _busy_war(new_seed: int, seconds: float) -> Sim:
	var s := Sim.new("hard", new_seed, true)
	t.run(s, seconds)
	var tanks: Array = s.own_units[0].filter(func(u: Ent) -> bool: return u.type == "tank" or u.type == "gunboat")
	s.squads.make(tanks.slice(0, 3))
	s.command(0, tanks.slice(0, 3), 1160.0, 552.0)
	var c := s.carrier(0)
	c.bay.append(s.make_unit("tank", 0, 0.0, 0.0, 0.0))
	c.bay[-1].aboard = true
	s.command(0, [c.bay[-1]], 440.0, 512.0)
	s.fire_torp(0, 1.0)
	s.drop_noise(0)
	c.missiles = 2
	c.tube = 0.0
	s.steer_missile(0, c.x + 500.0, c.z)
	t.run(s, 0.3)
	s.events.clear()
	return s


func test_goes_on_exactly() -> void:
	for row: Array in [[77, 30.0], [154, 260.0], [231, 420.0]]:
		var s := _busy_war(row[0], row[1])
		if s.over != null:
			continue
		var text := JSON.stringify(Save.pack(s))
		var back := Save.unpack(JSON.parse_string(text))
		t.check(back != null, "it opens")
		if back == null:
			continue
		t.same(Save.pack(back), Save.pack(s), "pack, unpack, pack")
		t.same(_play(back, 900), _play(s, 900), "90 s later, seed %d" % row[0])
		print("  %d KB, %d units" % [text.length() / 1024, s.units.size()])


func test_bad_saves() -> void:
	var good := Save.pack(Sim.new("easy", 3))
	t.check(Save.unpack(good) != null, "a good one")
	t.check(Save.unpack({}) == null, "empty")
	var bad := good.duplicate()
	bad.war = bad.war.replace("a", "b")
	t.check(Save.unpack(bad) == null, "damaged")
	bad = good.duplicate()
	bad.format = 99
	t.check(Save.unpack(bad) == null, "other version")


func test_menu_data() -> void:
	var s := Sim.new("easy", 3)
	t.run(s, 2.0)
	var d := Save.pack(s)
	t.same(d.level, "easy", "level")
	t.near(d.t, 2.0, 0.001, "time")


func test_nobody_drives_after_loading() -> void:
	var s: Sim = t.quiet()
	var u := s.add_unit("gunboat", 0, 600.0, 640.0, 0.0)
	s.take_hand(u)
	s.carrier(0).helm = {"gas": 0.5, "rudder": 0.0}
	t.run(s, 1.0)
	var back := Save.unpack(Save.pack(s))
	t.check(back.ent(u.id).hand == null and not back.ent(u.id).live, "the boat is free")
	t.same(back.carrier(0).helm.gas, 0.5, "the engine lever stays")
	t.run(back, 2.0)
