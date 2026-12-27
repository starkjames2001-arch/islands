class_name TestInfantry
extends RefCounted
## Soldiers: the boat, the landing, cover, and who takes the island.

var t: Object


## A quiet war with one own team and an empty enemy island.
func _land(id := "foundry") -> Array:
	var s: Sim = t.quiet()
	var at := s.island(id)
	for b: Ent in at.buildings.duplicate():
		Combat.kill(s, b)
	for side in 2:
		for u: Ent in s.own_units[side].duplicate():
			if u.type != "carrier":
				s.leave(u)
	return [s, at]


func test_soldiers_land_and_take_an_island() -> void:
	var q := _land()
	var s: Sim = q[0]
	var at: Island = q[1]
	var shore := at.coast_point(at.x - 1.0, at.z, 60.0)
	var u := s.add_unit("soldiers", 0, shore.x, shore.y, 0.0)
	t.same(s.command(0, [u], at.x, at.z, null, false), "", "order")
	t.run(s, 2.0)
	t.check(u.v > 11.0, "the boat is fast")
	t.check(u.beach == null, "they are still in the boat")
	t.until(s, 30.0, func() -> bool: return u.ashore)
	t.check(u.beach != null, "the boat lies on the beach")
	t.check(at.depth(u.beach[0], u.beach[1]) < 3.0, "near the water")
	t.run(s, 1.0)
	t.check(u.v < 8.0, "people run")
	t.check(t.until(s, 90.0, func() -> bool: return at.owner == 0) < 90.0, "they take the island")
	u.beach = null
	s.order([u], {"t": "move", "x": shore.x, "z": shore.y})
	t.run(s, 40.0)
	t.check(u.beach == null and not u.ashore, "at sea again")


func test_soldiers_cannot_take_it_from_gun_towers() -> void:
	var s: Sim = t.quiet()
	var at := s.island("foundry")
	var u := s.add_unit("soldiers", 0, at.x, at.z, 0.0)
	u.hp_max = 9999.0
	u.hp = 9999.0
	s.order([u], {"t": "hold"})
	t.run(s, 10.0)
	t.same(at.cap, 0.0, "the tower holds the island")


func test_soldiers_in_cover() -> void:
	var q := _land("cinder")
	var s: Sim = q[0]
	var at: Island = q[1]
	at.owner = 0
	s.sides[0].steel = 99.0
	s.sides[0].men = 99.0
	t.same(s.build(0, at, "trench"), "", "trench")
	var b := at.buildings[0]
	b.prog = 1.0
	b.hp = b.hp_max
	var foe := s.add_unit("tank", 1, b.x + cos(b.a) * 30.0, b.z + sin(b.a) * 30.0, 0.0)
	var u := s.add_unit("soldiers", 0, b.x - cos(b.a) * 9.0, b.z - sin(b.a) * 9.0, 0.0)
	t.near(InfantryRules.cover(s, u, foe, 10.0), 10.0, 0.001, "they stand")
	t.run(s, 6.0)
	t.check(SiteRules.trench_at(at, u.x, u.z) == b, "they run to the trench")
	t.check(u.dug, "they are down")
	var was := b.hp
	t.near(InfantryRules.cover(s, u, foe, 10.0), 3.5, 0.001, "the trench helps")
	t.check(b.hp < was, "it takes a part")
	t.check(foe.hp < foe.hp_max, "they shoot")
	var plane := s.add_unit("striker", 1, u.x + 20.0, u.z, 0.0)
	t.near(InfantryRules.cover(s, u, plane, 10.0), 8.5, 0.001, "not against planes")
	u.x = at.solid[7].x - at.solid[7].r - 3.0
	u.z = at.solid[7].z
	foe.x = u.x + 60.0
	foe.z = u.z
	t.near(InfantryRules.cover(s, u, foe, 10.0), 5.0, 0.001, "a rock stops the shots")
	foe.x = u.x - 60.0
	t.near(InfantryRules.cover(s, u, foe, 10.0), 7.5, 0.001, "not from behind")
	u.x = 20.0
	u.z = 20.0
	t.near(InfantryRules.cover(s, u, foe, 10.0), 13.0, 0.001, "a rubber boat is weak")


func test_soldiers_seek_a_rock() -> void:
	var q := _land()
	var s: Sim = q[0]
	var at: Island = q[1]
	var found := 0
	for i in range(1, at.solid.size()):
		var rock = at.solid[i]
		var foe := s.add_unit("tank", 1, rock.x + rock.r + 24.0, rock.z, 0.0)
		foe.kit = "robots" # it does not shoot
		var u := s.add_unit("soldiers", 0, rock.x - 4.0, rock.z + rock.r + 6.0, 0.0)
		var p := InfantryRules._best_cover(s, at, u, foe)
		found += 1 if p != Vector2.INF else 0
		s.leave(foe)
		s.leave(u)
	t.check(found * 2 > at.solid.size() - 1, "most rocks are cover: %d of %d" % [found, at.solid.size() - 1])


func test_soldiers_kits() -> void:
	var s: Sim = t.quiet()
	var secs := {}
	for kit: String in Rules.KITS.soldiers:
		for type: String in ["tank", "tower", "soldiers"]:
			var d := Spec.of("soldiers", kit)
			secs[kit + " " + type] = Spec.of(type).hp / (d.dmg * d.vs.get(type, 1.0) / d.reload)
	t.check(secs["rockets tank"] < secs["rifles tank"], "rockets for tanks")
	t.check(secs["charges tower"] < secs["rockets tower"], "charges for towers")
	t.check(secs["rifles soldiers"] < secs["rockets soldiers"], "rifles for soldiers")
	t.same(s.sides[0].kit.soldiers, "rifles", "the first weapon")
	t.same(s.set_kit(0, "soldiers", "charges"), "", "change")
	t.same(s.sides[0].kit.soldiers, "charges", "changed")


func test_soldiers_medic_and_new_people() -> void:
	var q := _land("cinder")
	var s: Sim = q[0]
	var at: Island = q[1]
	at.owner = 0
	var u := s.add_unit("soldiers", 0, at.x + 12.0, at.z, 0.0)
	u.hp = 40.0
	t.same(InfantryRules.people(u), 3, "three are left")
	t.run(s, 30.0)
	t.near(u.hp, 45.0, 0.01, "a medic, but no new people")
	var c := s.carrier(0)
	u.x = c.x
	u.z = c.z + 45.0
	t.run(s, 15.0)
	t.same(InfantryRules.people(u), 6, "new people near the ship")


func test_soldiers_come_home_and_fly() -> void:
	var q := _land()
	var s: Sim = q[0]
	var c := s.carrier(0)
	var u := s.add_unit("soldiers", 0, c.x + 90.0, c.z + 30.0, 0.0)
	s.order([u], {"t": "board"})
	t.check(t.until(s, 60.0, func() -> bool: return u in c.bay) < 60.0, "in the ship")
	for one: Ent in c.bay.duplicate():
		if one != u:
			c.bay.erase(one)
	t.same(FlightRules.tank_for_lifter(c), u, "a lifter carries soldiers")


func test_soldiers_old_save() -> void:
	var s: Sim = t.quiet()
	s.sides[0].kit.erase("soldiers")
	var again := Save.unpack(Save.pack(s))
	t.same(again.sides[0].kit.get("soldiers"), "rifles", "a war from before the soldiers")
