class_name TestIsles
extends RefCounted
## The ground, the special rule of each island, and the things that happen there.

var t: Object


func _own(s: Sim, id: String, side: int) -> Island:
	var one := s.island(id)
	t.remove_guns(s, one)
	one.owner = side
	return one


## A war where nothing happens alone.
func _calm() -> Sim:
	var s: Sim = t.quiet()
	s.nature.next = 1e9
	return s


func test_isle_ground() -> void:
	var s := _calm()
	for one in s.islands:
		t.check(Traits.of(one.id).name != "", "%s has a rule" % one.name)
		t.check(s.nav.is_water(one.dock_at.x, one.dock_at.y), "%s: the dock is in the water" % one.name)
		var way := s.nav.path(one.dock_at.x, one.dock_at.y, 150.0, 830.0)
		t.check(way[-1].distance_to(Vector2(150.0, 830.0)) < 1.0, "%s: boats can leave the dock" % one.name)
		for i in 8:
			var p := one.pads[i]
			t.check(one.depth(p.x, p.z) > 8.0, "%s: place %d is on land" % [one.name, i])
			for k in range(i + 1, 8):
				t.check(Rules.dist(p.x, p.z, one.pads[k].x, one.pads[k].z) > 17.0, "%s: places %d and %d are apart" % [one.name, i, k])
			for q in one.solid:
				if q.get("hill", false): # a building can stand next to a mountain
					continue
				t.check(Rules.dist(p.x, p.z, q.x, q.z) > q.r + 6.0, "%s: place %d is free" % [one.name, i])


func test_isle_factory() -> void:
	var s := _calm()
	var times := []
	for id: String in ["foundry", "anvil"]:
		var f := s.place("factory", 0, _own(s, id, 0), 7, true)
		s.train(f, "tank")
		times.append(t.until(s, 60.0, func() -> bool: return f.queue.is_empty()))
	t.near(times[0] * 1.5, times[1], 0.3, "50% faster")


func test_isle_buildings() -> void:
	var s := _calm()
	var towers := {}
	for id: String in ["foundry", "tern", "anvil", "redoubt", "kettle"]:
		towers[id] = s.place("tower", 1, _own(s, id, 1), 0, true)
	t.near(towers.tern.sight, towers.foundry.sight * 1.6, 0.01, "Tern sees further")
	t.near(towers.anvil.spec.range, towers.foundry.spec.range * 1.15, 0.01, "Anvil reaches further")
	t.near(towers.redoubt.hp_max, towers.foundry.hp_max * 1.3, 0.01, "Redoubt is stronger")
	IslandRules._change_owner(s, s.island("redoubt"), 0)
	t.near(towers.redoubt.hp_max, towers.foundry.hp_max * 1.3, 0.01, "the same after a change of owner")
	var c := s.carrier(0)
	for id: String in ["foundry", "kettle"]:
		towers[id].hp = 200.0
		Combat.hit(s, towers[id], 40.0, c.id)
	t.near(200.0 - towers.foundry.hp, 40.0, 0.01, "full damage")
	t.near(200.0 - towers.kettle.hp, 30.0, 0.01, "the wall of Kettle")
	var back := Save.unpack(JSON.parse_string(JSON.stringify(Save.pack(s))))
	back = Save.unpack(JSON.parse_string(JSON.stringify(Save.pack(back))))
	t.near(back.ent(towers.redoubt.id).hp_max, towers.redoubt.hp_max, 0.01, "the same after two saves")
	t.near(back.ent(towers.anvil.id).spec.range, towers.anvil.spec.range, 0.01, "the reach after a save")


func test_isle_repair() -> void:
	var s := _calm()
	var gain := []
	for id: String in ["maren", "anvil"]:
		var one := _own(s, id, 0)
		var u := s.add_unit("tank", 0, one.x + 16.0, one.z, 0.0)
		u.hp = 20.0
		t.run(s, 3.0)
		gain.append(u.hp - 20.0)
	t.near(gain[0], gain[1] * 3.0, 0.1, "3 times as fast")


func test_isle_sight() -> void:
	var s := _calm()
	var skerry := _own(s, "skerry", 1)
	var hides := s.add_unit("tank", 1, skerry.x + 14.0, skerry.z, 0.0)
	var eye := s.add_unit("tank", 0, hides.x, hides.z + 100.0, 0.0)
	s._forget_seen()
	t.check(not s.seen(0, hides), "hidden at 100 m")
	eye.z = hides.z + 65.0
	s._forget_seen()
	t.check(s.seen(0, hides), "seen at 65 m")
	var lantern := _own(s, "lantern", 1)
	var boat := s.add_unit("gunboat", 1, lantern.x + 300.0, lantern.z, 0.0)
	s._forget_seen()
	t.check(not s.seen(0, boat), "nobody sees the boat")
	lantern.owner = 0
	s._forget_seen()
	t.check(s.seen(0, boat), "the lighthouse shows the boat")
	var tor := s.island("blacktor")
	var hurt := []
	for x: float in [tor.x, tor.x + 300.0]:
		var plane := s.add_unit("striker", 0, x, tor.z, 0.0)
		plane.hp = 60.0
		Combat.hit(s, plane, 20.0, 0)
		hurt.append(60.0 - plane.hp)
	t.near(hurt[0], hurt[1] * 0.6, 0.01, "smoke protects planes")


func test_isle_eruption() -> void:
	var s := _calm()
	var one := _own(s, "cinder", 0)
	var tanks: Array[Ent] = []
	for i in 12:
		tanks.append(s.add_unit("tank", 0, one.x + cos(i) * (18.0 + i * 3.0), one.z + sin(i) * (18.0 + i * 3.0), 0.0))
	Nature.begin(s, "eruption")
	t.run(s, 19.0)
	t.same(s.nature.stage, "warn", "first a warning")
	t.check(tanks.all(func(u: Ent) -> bool: return u.hp == u.hp_max), "no damage in the warning")
	s.events.clear()
	var least := 0.0
	var hits := 0
	for i in 500:
		var was := tanks.map(func(u: Ent) -> float: return u.hp)
		s.step()
		hits += t.took_events(s, "nature").filter(func(e: Dictionary) -> bool: return e.stage == "hit").size()
		for k in tanks.size():
			least = maxf(least, was[k] - tanks[k].hp)
	t.check(hits > 25, "lava falls: %d" % hits)
	t.check(least > 1.0 and least <= tanks[0].hp_max * 0.51, "at most two bombs in one step: %.0f" % least)
	t.same(s.nature.kind, "", "it ends")
	t.check(s.nature.next > s.t + 170.0, "then it is quiet")
	t.near(s.carrier(0).hp, s.carrier(0).hp_max, 0.1, "the carrier is safe")


func test_isle_tide() -> void:
	var s := _calm()
	var one := _own(s, "saltmarsh", 0)
	var u := s.add_unit("tank", 0, one.x + 12.0, one.z, 0.0)
	Nature.begin(s, "tide")
	t.near(Traits.going(s, one, u, 0.0), 1.0, 0.15, "normal before the tide")
	t.run(s, 25.0)
	t.near(Traits.going(s, one, u, 0.0), 0.45, 0.01, "slow at high tide")
	t.run(s, 60.0)
	t.near(Traits.going(s, one, u, 0.0), 1.0, 0.15, "normal again")


func test_isle_slides() -> void:
	for kind: String in ["rocks", "avalanche"]:
		var s := _calm()
		var one := _own(s, Nature.KINDS[kind].island, 0)
		for u in s.units.duplicate(): # no guards: only the rocks do damage
			if u.side == 1 and u.dist_xz(one.x, one.z) < one.r + 60.0:
				Combat.kill(s, u)
		Nature.begin(s, kind)
		t.check(one.depth(s.nature.x, s.nature.z) > 5.0, "%s: the zone is on land" % kind)
		t.run(s, 20.0)
		var u := s.add_unit("tank", 0, s.nature.x, s.nature.z, 0.0)
		t.run(s, 2.5)
		t.check(u.hp <= 0.76 * u.hp_max and u.hp > 0.7 * u.hp_max, "%s: one hit takes a quarter, left %.0f" % [kind, u.hp])
		t.run(s, 8.0)
		t.check(u.hp > 0.0, "%s: a full tank lives" % kind)
		t.same(s.nature.kind, "", "%s: it ends" % kind)


func test_isle_smoke() -> void:
	var s := _calm()
	var one := _own(s, "blacktor", 1)
	var foe := s.add_unit("tank", 1, one.x + 14.0, one.z, 0.0)
	s.add_unit("scout", 0, one.x + 90.0, one.z, 0.0).alt = 34.0
	Nature.begin(s, "smoke")
	s._forget_seen()
	t.check(s.seen(0, foe), "seen before")
	t.run(s, 20.5)
	t.near(Traits.hidden(s, foe), 0.35, 0.001, "smoke hides it")


func test_isle_signal() -> void:
	var s := _calm()
	Nature.begin(s, "signal", "foundry")
	var one := s.island("foundry")
	t.check(one.depth(s.nature.x, s.nature.z) > 8.0, "the fire is on land")
	t.remove_guns(s, one)
	t.run(s, 5.0)
	t.same(s.nature.kind, "signal", "nobody came")
	var before := s.count(0)
	s.add_unit("tank", 0, s.nature.x, s.nature.z, 0.0)
	t.run(s, 0.3)
	t.same(s.count(0), before + 2, "one more tank")
	t.same(s.nature.kind, "", "the fire is out")
	while s.count(0) < s.cap(0):
		s.add_unit("tank", 0, 100.0, 100.0, 0.0)
	Nature.begin(s, "signal", "foundry")
	s.own_units[0][-1].x = s.nature.x
	s.own_units[0][-1].z = s.nature.z
	var unknown := s.islands.filter(func(i: Island) -> bool: return i.known == null).size()
	var had := s.count(0)
	t.run(s, 0.1)
	t.same(s.count(0), had, "no tank above the limit")
	t.check(s.islands.filter(func(i: Island) -> bool: return i.known == null).size() <= unknown - 2, "they show two islands")


func test_isle_events_come_alone() -> void:
	var kinds := {}
	for new_seed in [3, 4]:
		var s: Sim = t.quiet("normal", new_seed)
		var first := -1.0
		for i in 12000:
			s.step()
			for e in t.took_events(s, "nature"):
				if first < 0.0:
					first = s.t
				kinds[e.kind] = true
		t.check(first >= 240.0 and first <= 271.0, "the first after 4 minutes: %.0f" % first)
	t.check(kinds.size() >= 3, "different things: %s" % ", ".join(kinds.keys()))


func test_isle_save_in_an_event() -> void:
	for kind: String in Nature.KINDS:
		var s := Sim.new("normal", 11, true)
		t.run(s, 40.0)
		Nature.begin(s, kind)
		t.run(s, 31.0)
		s.events.clear()
		var back := Save.unpack(JSON.parse_string(JSON.stringify(Save.pack(s))))
		t.check(back != null, "it opens")
		t.same(TestSave._play(s, 600), TestSave._play(back, 600), "%s goes on exactly" % kind)
	var old := Save.pack(Sim.new("normal", 5))
	var again := Save.unpack(old)
	again.nature = {}
	again = Save.unpack(Save.pack(again))
	t.check(again.nature.has("next"), "a war from before gets events")
