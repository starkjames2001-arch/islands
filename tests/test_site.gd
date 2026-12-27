class_name TestSite
extends RefCounted
## Places that the player chooses, trenches and houses.

var t: Object


func _own(id: String) -> Array:
	var s: Sim = t.quiet()
	var at := s.island(id)
	at.owner = 0
	for u: Ent in s.own_units[1].duplicate():
		if u.type != "carrier":
			s.leave(u)
	s.sides[0].steel = 300.0
	s.sides[0].men = 100.0
	return [s, at]


func test_site_every_island_has_room() -> void:
	for row: Dictionary in Rules.ISLANDS:
		var q := _own(row.id)
		var s: Sim = q[0]
		var at: Island = q[1]
		for b: Ent in at.buildings.duplicate():
			Combat.kill(s, b)
		for type: String in ["pump", "factory", "tower", "tower", "tower", "flak", "flak", "flak", "trench", "trench", "house", "house", "house"]:
			t.same(s.build(0, at, type), "", "%s: %s" % [row.id, type])
		for a in at.buildings:
			t.check(at.depth(a.x, a.z) > 5.0, "%s: %s is on land" % [row.id, a.type])


func test_site_the_player_chooses() -> void:
	var q := _own("cinder")
	var s: Sim = q[0]
	var at: Island = q[1]
	var spot := SiteRules.best(at, "tower", at.dock)
	t.same(s.build(0, at, "tower", Vector2(spot[0], spot[1]), 1.0), "", "tower")
	var b := at.buildings[0]
	t.near(b.x, spot[0], 0.01, "x")
	t.near(b.a, 1.0, 0.001, "turned")
	t.same(s.build(0, at, "tower", Vector2(spot[0] + 5.0, spot[1])), "Too near to another building.", "two in one place")
	t.same(s.build(0, at, "tower", Vector2(at.x, at.z)), "Something is in the way.", "command building")
	t.same(s.build(0, at, "tower", at.dock_at), "Too near to the water.", "water")
	for i in 5:
		t.same(s.build(0, at, "flak"), "", "more guns")
	t.check(s.build(0, at, "tower").contains("That is the most"), "six guns")
	var pad: Dictionary = at.pads[1]
	Combat.kill(s, s.ent(pad.b)) if pad.b != 0 else null
	t.same(s.build(0, at, "house", Vector2(pad.x, pad.z)), "", "a house on a building place")
	t.check(pad.b != 0, "the place is taken")
	Combat.kill(s, s.ent(pad.b))
	t.same(pad.b, 0, "free again")


func test_site_trench() -> void:
	var q := _own("cinder")
	var s: Sim = q[0]
	var at: Island = q[1]
	t.same(s.build(0, at, "trench"), "", "trench")
	var b := at.buildings[0]
	var foe := s.add_unit("tank", 1, b.x + cos(b.a) * 30.0, b.z + sin(b.a) * 30.0, 0.0)
	foe.order = {"t": "hold"}
	t.run(s, 3.0)
	t.near(foe.hp, foe.hp_max, 0.001, "it does not shoot before it is ready")
	b.hp = b.hp_max
	b.prog = 1.0
	t.run(s, 6.0)
	t.check(foe.hp < foe.hp_max, "soldiers shoot at the tank")
	t.check(b.hp < b.hp_max, "the tank shoots at the trench")
	b.hp = b.hp_max
	var u := s.add_unit("tank", 0, b.x, b.z, 0.0)
	u.squad = ""
	Combat.hit(s, u, 20.0, foe.id)
	t.near(u.hp, u.hp_max - 20.0 * SiteRules.COVER, 0.01, "cover")
	t.near(b.hp, b.hp_max - 20.0 * SiteRules.TAKES, 0.01, "the trench takes a part")
	t.near(SiteRules.crossing(at, 0, b.x, b.z), 1.0, 0.001, "own tanks")
	t.near(SiteRules.crossing(at, 1, b.x, b.z), SiteRules.WIRE, 0.001, "enemies are slow")
	b.hp = 1.0
	Combat.hit(s, u, 20.0, foe.id)
	t.check(not at.buildings.has(b), "destroyed")
	t.near(SiteRules.crossing(at, 1, b.x, b.z), 1.0, 0.001, "the way is free")


func test_site_house_brings_people() -> void:
	var q := _own("cinder")
	var s: Sim = q[0]
	var at: Island = q[1]
	t.same(s.build(0, at, "house"), "", "house")
	var men: float = s.sides[0].men
	t.run(s, 240.0)
	var more: float = s.sides[0].men - men - SupplyRules.ON_BOARD.men * 4.0
	t.check(more > 1.0 and more < 4.1, "the boat brought %.2f people" % more)
	t.check(SupplyRules.flow(s, "men")["in"].any(func(r: Dictionary) -> bool: return r.name == "House on Cinder" and r.n > 0.0), "in the list")
	Combat.kill(s, at.buildings[0])
	at.folk = 0.0
	t.run(s, 20.0)
	t.near(at.folk, 0.0, 0.001, "no house, no people")


func test_site_save() -> void:
	var q := _own("cinder")
	var s: Sim = q[0]
	var at: Island = q[1]
	t.same(s.build(0, at, "trench"), "", "trench")
	t.same(s.build(0, at, "house"), "", "house")
	var back := Save.unpack(JSON.parse_string(JSON.stringify(Save.pack(s))))
	var list := back.island("cinder").buildings
	for i in 2:
		t.near(list[i].x, at.buildings[i].x, 0.01, "place")
		t.near(list[i].a, at.buildings[i].a, 0.001, "direction")


func test_site_computer_digs() -> void:
	var seen := {}
	for number in [77, 154, 231]: # not each war gives both sides time for all of it
		var s := Sim.new("normal", number, true)
		while s.over == null and s.t < 1500.0 and seen.size() < 4:
			s.step()
			s.events.clear()
			for b in s.buildings:
				if b.type in ["trench", "house"]:
					seen["%s %d" % [b.type, b.side]] = true
	t.same(seen.size(), 4, "both sides dig trenches and build houses: %s" % [seen.keys()])
