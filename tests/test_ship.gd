class_name TestShip
extends RefCounted
## The ship of the player: its deck, its side doors, and the model around the rooms.

var t: Object


func _ship(x: float, z: float, a := 0.4) -> Sim:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	c.x = x
	c.z = z
	c.a = a
	c.snapshot()
	s.step()
	return s


# ---------- the flight deck ----------

func test_places_have_room() -> void:
	var d := Rules.deck(0)
	for i in d.spots.size():
		var p: Vector2 = d.spots[i]
		t.check(p.y + 5.4 < d.lane - 1.0 and p.y - 5.4 > -15.0, "place %d is on the deck and beside the runway" % i)
		for j in i:
			t.check(p.distance_to(d.spots[j]) > 8.4, "places %d and %d" % [i, j])
	t.check(d.end < CargoShip.HATCH.position.x, "the wheels leave the deck before the stairs")


## Up and home again, several times, and the places on the way.
func test_short_start_and_straight_landing() -> void:
	for type: String in ["striker", "scout", "lifter"]:
		var s := _ship(400.0, 850.0)
		var c := s.carrier(0)
		for e: Ent in s.units.filter(func(o: Ent) -> bool: return o.side == 0 and o.flies):
			e.hold = true
		s.order([c], {"t": "move", "x": 900.0, "z": 900.0})
		for at in s.islands:
			t.remove_guns(s, at)
		var u := s.add_unit(type, 0, 0.0, 0.0, 0.0)
		FlightRules.to_deck(s, u)
		t.run(s, 1.0)
		for round_ in 3:
			s.command(0, [u], c.x + 180.0, c.z - 160.0)
			var last := Vector2.ZERO
			var up := -1.0
			for i in 400:
				s.step()
				if not u.deck:
					up = i / 10.0
					break
				last = Vector2(u.lx, u.lz)
			t.check(up >= 0.0, "%s: take-off %d after %.1f s" % [type, round_, up])
			if type != "lifter":
				t.check(last.x > 10.0 and last.x < CargoShip.HATCH.position.x and absf(last.y - Rules.deck(0).lane) < 0.8, "%s leaves at %s" % [type, last])
			t.run(s, 12.0)
			t.check(u.alt > 25.0, "%s flies: %.1f" % [type, u.alt])
			u.air = 40.0
			t.same(s.command(0, [u], 0.0, 0.0, c), "", "come home")
			var down := -1.0
			var rode := false
			for i in 1200:
				s.step()
				rode = rode or u.ride == 1
				if u.ride == 1 and u.alt < 24.0: # it does not come down through a crane, the house or the edge
					t.check(u.lx > -31.0 and u.lx < 22.0 and absf(u.lz) < 11.0, "%s comes down on the deck: %.1f %.1f" % [type, u.lx, u.lz])
				if u.deck:
					down = i / 10.0
					break
			t.check(down > 0.0 and rode, "%s: lands %d after %.1f s" % [type, round_, down])
			t.check(t.until(s, 60.0, func() -> bool: return u.deck and u.ph == "" and u.air >= u.spec.air * 0.94) > 0.0, "%s: full tank %d: %s %.1f %s" % [type, round_, u.deck, u.air, u.ph])


# ---------- the side doors ----------

func test_units_leave_and_come_back() -> void:
	var s := _ship(560.0, 860.0)
	var c := s.carrier(0)
	var l: Array[Ent] = []
	for u in c.bay:
		if u.type in ["tank", "gunboat"]:
			l.append(u)
	t.check(l.size() > 1, "units in the bay")
	s.order([c], {"t": "move", "x": 900.0, "z": 900.0})
	t.same(s.command(0, l, c.x + 120.0, c.z + 60.0, null), "", "go out")
	var opened := false
	for i in 300:
		s.step()
		opened = opened or c.doors.max() > s.t
		for u in l:
			if not u.aboard and u.ride == 0:
				t.check(u.dist_to(c) > 20.0, "free only beside the ship: %.1f" % u.dist_to(c))
	t.check(opened, "a door opens")
	for u in l:
		t.check(not u.aboard and u.ride == 0, "%s is outside" % u.type)
	t.check(c.doors.max() < s.t, "the doors are closed again")
	s.order([c], {"t": "idle"})
	t.same(s.command(0, l, c.x, c.z, c), "", "come home")
	var back: float = t.until(s, 120.0, func() -> bool: return l.all(func(u: Ent) -> bool: return u.aboard))
	t.check(back > 0.0, "all are inside after %.0f s" % back)


func test_land_beside_the_ship() -> void:
	var s: Sim = t.quiet()
	var c := s.carrier(0)
	var at := s.island("cinder")
	# as near to the beach as the ship can be, with one side to it
	var out := Vector2.from_angle(2.0)
	for i in 200:
		var p := Vector2(at.x, at.z) + out * (at.r * 0.6 + i)
		var free := true
		for k in range(-50, 51, 10):
			var q := p + out.orthogonal() * k
			free = free and s.nav.is_water(q.x, q.y)
		if free:
			c.x = p.x + out.x * 12.0
			c.z = p.y + out.y * 12.0
			break
	c.a = out.orthogonal().angle()
	c.snapshot()
	var l: Array[Ent] = []
	l.assign(c.bay.filter(func(u: Ent) -> bool: return u.type in ["tank", "gunboat"]))
	s.command(0, l, c.x + out.x * 90.0, c.z + out.y * 90.0, null)
	t.run(s, 40.0)
	for u in l:
		t.check(not u.aboard and u.ride == 0, "%s is outside" % u.type)
		t.check(u.type == "tank" or s.nav.is_water(u.x, u.z), "%s swims" % u.type)


# ---------- the model ----------

## No wall or block of the outside goes through a room.
func test_model_leaves_the_rooms_free() -> void:
	var m := Models.get_model("carrier", 0)
	for part: String in ["body", "house", "shell"]:
		var p: PackedVector3Array = (m[part] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for id: String in ShipPlan.ROOMS:
			var room: Dictionary = ShipPlan.ROOMS[id]
			if room.h <= 0.0:
				continue
			var r: Rect2 = room.r
			var box := AABB(Vector3(r.position.x, room.y, r.position.y), Vector3(r.size.x, room.h, r.size.y)).grow(-0.12)
			var planes := [Plane(Vector3.RIGHT, box.end.x), Plane(Vector3.LEFT, -box.position.x), Plane(Vector3.UP, box.end.y), Plane(Vector3.DOWN, -box.position.y), Plane(Vector3.BACK, box.end.z), Plane(Vector3.FORWARD, -box.position.z)]
			var bad := 0
			var where := Vector3.ZERO
			for i in range(0, p.size(), 3):
				var lo := p[i].min(p[i + 1]).min(p[i + 2])
				var hi := p[i].max(p[i + 1]).max(p[i + 2])
				if lo.x > box.end.x or lo.y > box.end.y or lo.z > box.end.z or hi.x < box.position.x or hi.y < box.position.y or hi.z < box.position.z:
					continue
				var rest := PackedVector3Array([p[i], p[i + 1], p[i + 2]])
				for plane: Plane in planes:
					rest = Geometry3D.clip_polygon(rest, plane)
					if rest.size() < 3:
						break
				if rest.size() >= 3:
					bad += 1
					where = rest[0]
			t.check(bad == 0, "%s: %d triangles in the room %s, for example at %s" % [part, bad, id, where])


## Each thing in each state stays in the box of its place, and out of the rooms.
func test_refit_models_stay_in_their_boxes() -> void:
	for slot: String in RefitModels.OUTSIDE:
		var kind: String = RefitRules.SLOTS[slot].kind
		var texts := ["empty||0", "junk||0", "junk||1", "locked||0", "locked||1"]
		for item: String in RefitRules.ITEMS:
			if kind in RefitRules.ITEMS[item].fits:
				for look: String in ["ok", "bad", "wreck", "fix"]:
					texts.append("%s|%s|0" % [look, item])
				for n in 4:
					texts.append("build|%s|%d" % [item, n])
		var box := ShipSlots.aabb(slot).grow(0.01)
		for text: String in texts:
			var k := RefitModels.make(slot + "|" + text)
			t.check(k.pos.size() > 0 or slot == "hull" and text.contains("|0"), "%s %s: there is a model" % [slot, text])
			var lo := Vector3.INF
			var hi := -Vector3.INF
			for p in k.pos:
				lo = lo.min(p)
				hi = hi.max(p)
			t.check(k.pos.is_empty() or box.has_point(lo) and box.has_point(hi), "%s %s: %s to %s" % [slot, text, lo, hi])
			if slot == "hull":
				var bad := 0
				for p in k.pos: # nothing on the skin goes through it, and the side doors can open
					bad += int(absf(p.z) < CargoShip.half(p.x, p.y) - 0.4 and p.y < 9.0)
					for x: float in Rules.deck(0).doors:
						bad += int(absf(p.x - x) < CargoShip.DOOR and p.y > CargoShip.DOOR_Y0 - 0.2 and p.y < CargoShip.DOOR_Y1)
				t.check(bad == 0, "hull %s: %d points in the way" % [text, bad])


## The boxes of the places are solid, and the player can walk to each place where he chooses.
func test_refit_places_can_be_reached() -> void:
	var from := {"main_deck": Vector3(-4, ShipPlan.MAIN, 0), "bow": Vector3(28, ShipPlan.BOW, 4), "flight_deck": Vector3(0, ShipPlan.FLIGHT, 9.8)}
	for slot: String in RefitModels.OUTSIDE:
		var at: Dictionary = ShipSlots.AT[slot]
		if not from.has(at.room):
			continue
		var stand := Vector3(at.stand[0], from[at.room].y, at.stand[1])
		t.check(ShipWalk.clear(stand), "%s: somebody can stand at %s" % [slot, stand])
		var ahead := stand
		for i in 40:
			ahead = ShipWalk.move(ahead, Vector2.from_angle(at.stand[2]) * 0.1)
		t.check(not ShipSlots.rect(slot).has_point(Vector2(ahead.x, ahead.z)), "%s is solid" % slot)
	# to the mount at the bow: between the stairs and the gun
	var p := Vector3(28, ShipPlan.BOW, -1.0)
	for goal: Vector2 in [Vector2(32.0, -4.1), Vector2(33.6, -4.5), Vector2(35.0, -4.7)]:
		for i in 60:
			p = ShipWalk.move(p, (goal - Vector2(p.x, p.z)).limit_length(0.2))
		t.check(goal.distance_to(Vector2(p.x, p.z)) < 0.1, "the way to the bow mount: %s, want %s" % [p, goal])


## The numbers of the rules and the turrets of the models are the same.
func test_deck_guns() -> void:
	for item: String in AimRules.DECK_GUNS:
		var hi := -INF
		for p in RefitModels.gun_head(item).pos:
			hi = maxf(hi, p.x)
		t.near(hi, AimRules.DECK_GUNS[item].long, 0.05, "the barrel of the " + item)
		t.check(RefitModels.foot_of(item) > 0.3, "it stands on something")


## People who walk from point to point do not run into the things on the decks.
func test_ways_on_deck_are_free() -> void:
	var floors := {ShipPlan.MAIN: "main", ShipPlan.BOW: "bow", ShipPlan.FLIGHT: "flight"}
	for l: Array in ShipPlan.LINKS:
		var a: Vector3 = ShipPlan.POINTS[l[0]]
		var b: Vector3 = ShipPlan.POINTS[l[1]]
		if a.y != b.y or not floors.has(a.y) or minf(a.x, b.x) < -31.7:
			continue
		for i in 41:
			var p := a.lerp(b, i / 40.0)
			for r: Rect2 in CargoShip.blocks(floors[a.y]):
				t.check(not r.grow(0.35).has_point(Vector2(p.x, p.z)), "%s to %s: a thing stands at %s" % [l[0], l[1], p])
