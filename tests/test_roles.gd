class_name TestRoles
extends RefCounted
## The jobs of the islands: Supply, Stronghold and Port.

var t: Object


## A war with own islands that have a finished depot and no guns. The ship stays at its place.
func _war(ids: Array) -> Sim:
	var s: Sim = t.quiet()
	s.nature.next = 1e9
	for u: Ent in s.own_units[1].duplicate():
		if u.type != "carrier":
			s.leave(u)
	for id: String in ids:
		var at := s.island(id)
		for b: Ent in at.buildings.duplicate():
			Combat.kill(s, b)
		at.owner = 0
		s.place("pump", 0, at, 1, true)
	return s


func _done(s: Sim, id: String, job: String) -> void:
	t.same(s.set_job(0, s.island(id), job), "", "%s: %s" % [id, job])
	t.run(s, IsleRoles.TIME + 0.2)


func test_job_change() -> void:
	var s := _war(["cinder", "foundry"])
	var at := s.island("cinder")
	t.same(IsleRoles.active(s, at), "supply", "at first")
	s.step()
	at.stock = 0.0
	var steel: float = s.sides[0].steel
	t.same(s.set_job(0, at, "hold"), "", "free")
	t.same(s.sides[0].steel, steel, "no Steel")
	t.run(s, 20.0)
	t.near(at.stock, 0.0, 0.001, "no goods during the change")
	t.same(IsleRoles.active(s, at), "", "no effects during the change")
	t.same(IsleRoles.limit(s, at), 3, "three guns during the change")
	t.run(s, 26.0)
	t.same(IsleRoles.active(s, at), "hold", "after 45 s")
	at.boat_t = 1e9
	if at.boat != 0:
		s.leave(s.ent(at.boat))
		at.boat = 0
	at.stock = 0.0
	at.boat_t = 1e9
	t.run(s, 60.0)
	t.near(at.stock, SupplyRules.PUMP.fuel * 0.5, 0.05, "half of the goods")
	t.same(s.set_job(0, at, "hold"), "Stronghold is the job of Cinder.", "it has this job")
	s.sides[0].steel = 4.0
	t.same(s.set_job(0, at, "port"), "6 Steel short.", "the price")
	s.sides[0].steel = 50.0
	t.same(s.set_job(0, at, "port"), "", "port")
	t.near(s.sides[0].steel, 40.0, 0.001, "10 Steel")
	t.same(s.set_job(0, s.island("foundry"), "port"), "Cinder is your Port. Give it another job first.", "one port")
	Combat.kill(s, at.buildings[0])
	t.same(IsleRoles.active(s, at), "", "no depot, no job")
	t.same(s.set_job(0, at, "supply"), "Build a supply depot first.", "no depot")
	t.same(s.set_job(0, s.island("foundry"), "port"), "", "the old port has no depot")
	t.same(at.job, "supply", "so it is no port any more")


func test_trade() -> void:
	var s := _war(["cinder", "foundry"])
	var me := s.sides[0]
	me.steel = 65.0
	me.men = 5.0
	t.check(s.trade(0, "steel", "men").begins_with("You need a Port"), "no port")
	_done(s, "cinder", "port")
	me.steel = 45.0
	me.men = 5.0
	t.same(s.trade(0, "steel", "steel"), "There is no such trade.", "the same good")
	t.same(s.trade(0, "men", "steel"), "15 Manpower short.", "too little")
	t.same(s.trade(0, "steel", "men"), "", "trade")
	t.same([me.steel, me.men], [25.0, 15.0], "20 for 10")
	t.same(s.trade(0, "steel", "men"), "The next trade is possible in 30 s.", "once in 30 s")
	t.run(s, 30.2)
	var at := s.island("cinder")
	var foe := s.add_unit("tank", 1, at.x + 30.0, at.z, 0.0)
	t.check(s.trade(0, "steel", "men").begins_with("Enemies are at your Port"), "not with enemies there")
	s.leave(foe)
	t.same(s.trade(0, "steel", "men"), "", "again")


func test_job_siege() -> void:
	var s := _war(["cinder"])
	var at := s.island("cinder")
	var foe := s.add_unit("tank", 1, at.x + 30.0, at.z, 0.0)
	t.check(s.set_job(0, at, "hold").begins_with("Enemies are at the island"), "not with enemies there")
	s.leave(foe)
	t.same(s.set_job(0, at, "hold"), "", "they are gone")
	t.same(s.set_job(1, at, "supply"), "Take this island first.", "the other side")


func test_job_silent_guns() -> void:
	var s := _war(["cinder"])
	var at := s.island("cinder")
	var guns: Array[Ent] = []
	for i in [0, 2, 3, 4, 5]:
		guns.append(s.place("tower", 0, at, i, true))
	s.step()
	t.same(at.silent, [guns[3].id, guns[4].id], "the newest two")
	var foe := s.add_unit("tank", 1, guns[4].x + 20.0, guns[4].z, 0.0)
	foe.set_kit("robots") # no gun
	foe.bots = 0.0
	foe.order = {"t": "hold"}
	s.step()
	t.same(guns[4].aim, 0, "it is silent")
	s.leave(foe)
	_done(s, "cinder", "hold")
	t.same(at.silent.size(), 0, "six guns work")
	foe = s.add_unit("tank", 1, guns[4].x + 20.0, guns[4].z, 0.0)
	foe.set_kit("robots")
	foe.bots = 0.0
	foe.order = {"t": "hold"}
	t.run(s, 3.0)
	t.same(guns[4].aim, foe.id, "now it shoots")
	Combat.kill(s, at.buildings[0])
	s.step()
	t.same(at.silent.size(), 2, "without the depot there is no job")
	Combat.kill(s, guns[0])
	s.step()
	t.same(at.silent, [guns[4].id], "the next gun takes the place of a lost one")


func test_job_start_guns_work() -> void:
	var s := Sim.new("normal", 5)
	t.same(s.island("kettle").job, "hold", "Kettle")
	s.step()
	for one in s.islands:
		t.same(one.silent.size(), 0, "%s: no silent gun at the start" % one.name)


func test_job_stronghold() -> void:
	var s := _war(["cinder", "foundry"])
	_done(s, "cinder", "hold")
	var lost := []
	var times := []
	for id: String in ["cinder", "foundry"]:
		var at := s.island(id)
		var b := at.buildings[0]
		Combat.hit(s, b, 40.0, 0)
		lost.append(b.hp_max - b.hp)
		var u := s.add_unit("tank", 1, at.x + 8.0, at.z, 0.0)
		u.set_kit("cannon")
		u.order = {"t": "hold"}
		Combat.kill(s, b) if id == "foundry" else null
		b.hp = 1e6 # the depot must stand for the job
		times.append(t.until(s, 200.0, func() -> bool: return at.owner == 1))
		s.leave(u)
	t.near(lost[0], lost[1] * 0.75, 0.01, "25% less damage")
	t.near(times[0], times[1] * 2.0, 1.0, "two times as long")
	t.same(s.island("cinder").job, "supply", "the new owner starts with Supply")


func test_job_undo() -> void:
	var s := _war(["cinder"])
	var at := s.island("cinder")
	s.sides[0].steel = 50.0
	t.same(IsleRoles.undo(s, 0, at), "It is too late to take this back.", "nothing to undo")
	s.set_job(0, at, "port")
	t.run(s, 2.0)
	var steel: float = s.sides[0].steel
	t.same(IsleRoles.undo(s, 0, at), "", "undo")
	t.same([at.job, at.job_t, IsleRoles.active(s, at)], ["supply", 0.0, "supply"], "the old job works at once")
	t.near(s.sides[0].steel - steel, 10.0, 0.001, "the Steel comes back")
	s.set_job(0, at, "hold")
	t.run(s, IsleRoles.UNDO + 0.5)
	t.check(IsleRoles.undo(s, 0, at) != "" and at.job == "hold", "too late")

	# the player gave the port away: there is only one
	s = _war(["cinder", "foundry"])
	_done(s, "cinder", "port")
	t.same(s.set_job(0, s.island("cinder"), "supply"), "", "no port any more")
	t.same(s.set_job(0, s.island("foundry"), "port"), "", "the new port")
	t.same(IsleRoles.undo(s, 0, s.island("cinder")), "Foundry is your Port now. Give it another job first.", "not two ports")
	t.same([s.island("cinder").job, s.island("foundry").job], ["supply", "port"], "nothing changed")
	t.same(IsleRoles.undo(s, 0, s.island("foundry")), "", "first the new one")
	t.same(IsleRoles.undo(s, 0, s.island("cinder")), "", "then the old one")


## Without its depot a stronghold still takes 2 times as long. During the change to it, it does not.
func test_job_stronghold_without_depot() -> void:
	var s := _war(["cinder"])
	var at := s.island("cinder")
	s.set_job(0, at, "hold")
	t.same(IsleRoles.capture_speed(at), 1.0, "during the change")
	t.run(s, IsleRoles.TIME + 0.2)
	t.same(IsleRoles.capture_speed(at), 0.5, "a stronghold")
	Combat.kill(s, at.buildings[0])
	t.same([IsleRoles.active(s, at), IsleRoles.capture_speed(at)], ["", 0.5], "no depot")


## A stronghold far from the ship also pays: its boat carries half.
func test_job_far_stronghold() -> void:
	var s := _war(["cinder"])
	var c := s.carrier(0)
	for x: float in [c.x, 2400.0]:
		c.x = x
		var full := SupplyRules.brings(s, s.island("cinder"), "supply")
		var half := SupplyRules.brings(s, s.island("cinder"), "hold")
		t.check(half < full * 0.62, "%.1f of %.1f" % [half, full])


func test_job_port() -> void:
	var s := _war(["cinder", "foundry", "tern"])
	var port := s.island("foundry")
	var tern := s.island("tern")
	s.place("house", 0, port, 3, true)
	var before := SupplyRules.brings(s, tern)
	var said := IsleRoles.after(s, port, "port")
	t.same(said.boats, 1, "only Tern is nearer to Foundry than to the ship")
	_done(s, "foundry", "port")
	t.same(SupplyRules.unloads_at(s, tern), port, "Tern")
	t.same(SupplyRules.unloads_at(s, s.island("cinder")), null, "Cinder sails to the ship")
	t.near(SupplyRules.brings(s, tern) - before, said.others, 0.01, "what the card said")
	# its own goods and people need no boat
	t.check(t.until(s, 120.0, func() -> bool: return port.boat == 0) > 0.0, "its boat ends its work")
	for id: String in ["cinder", "tern"]: # only the port gives goods now
		s.island(id).stock = 0.0
		s.leave(s.ent(s.island(id).boat)) if s.island(id).boat != 0 else null
		s.island(id).boat = 0
		s.island(id).boat_t = 1e9
	var steel: float = s.sides[0].steel
	var men: float = s.sides[0].men
	t.run(s, 60.0)
	t.near(s.sides[0].steel - steel, SupplyRules.ON_BOARD.steel + SupplyRules.PUMP.steel, 0.1, "its Steel")
	t.near(s.sides[0].men - men, SupplyRules.ON_BOARD.men + SiteRules.HOUSE_MEN, 0.05, "its people")
	var row: Dictionary = SupplyRules.flow(s, "steel")["in"].filter(func(r: Dictionary) -> bool: return r.isle == "foundry")[0]
	t.check(row.port and is_equal_approx(row.n, SupplyRules.PUMP.steel), "the list says it")
	# the boat of Tern unloads at the port
	tern.stock = 40.0
	SupplyRules.new_boat(s, tern)
	var boat := SupplyRules.boat_of(s, tern)
	t.check(t.until(s, 60.0, func() -> bool: return boat.task == "home") > 0.0, "it leaves")
	var due := SupplyRules.arrives(s, boat)
	var took: float = t.until(s, 200.0, func() -> bool: return boat.load <= 0.0)
	t.check(took > 0.0 and absf(took - due) < 12.0, "it unloads after %.0f s, said %.0f s" % [took, due])
	t.check(boat.dist_xz(port.dock_at.x, port.dock_at.y) < SupplyRules.AT_PORT + 5.0, "at the port")
	# people from houses travel with the boat to the port
	tern.folk = 5.0
	men = s.sides[0].men
	t.run(s, 120.0)
	t.near(s.sides[0].men - men, 5.0 + (SupplyRules.ON_BOARD.men + SiteRules.HOUSE_MEN) * 2.0, 0.1, "people of Tern")
	# another job: the island needs a boat again
	_done(s, "foundry", "supply")
	t.run(s, SupplyRules.FIRST_BOAT + 1.0)
	t.check(SupplyRules.boat_of(s, port) != null, "a boat again")


func test_job_plunder() -> void:
	var s := _war(["cinder"])
	_done(s, "cinder", "port")
	s.sides[0].steel = 50.0
	s.sides[0].fuel = 12.0
	var had := [s.sides[1].steel, s.sides[1].fuel]
	IslandRules._change_owner(s, s.island("cinder"), 1)
	t.near(s.sides[0].steel, 30.0, 0.001, "20 Steel")
	t.near(s.sides[0].fuel, 0.0, 0.001, "never more than there is")
	t.near(s.sides[1].steel - had[0], 20.0, 0.001, "the enemy has it")
	t.near(s.sides[1].fuel - had[1], 12.0, 0.001, "and the Fuel")
	t.same(s.island("cinder").job, "supply", "no port any more")


func test_job_save() -> void:
	var s := _war(["cinder", "foundry"])
	_done(s, "cinder", "hold")
	for i in [0, 2, 3, 4]:
		s.place("tower", 0, s.island("foundry"), i, true)
	s.set_job(0, s.island("foundry"), "port")
	t.run(s, 10.0)
	var back := Save.unpack(JSON.parse_string(JSON.stringify(Save.pack(s))))
	t.same(back.island("cinder").job, "hold", "job")
	t.near(back.island("foundry").job_t, s.island("foundry").job_t, 0.001, "the change goes on")
	t.same(back.island("foundry").silent, s.island("foundry").silent, "silent guns")


## A war from before there were jobs: all islands have the job Supply, but no gun of the enemy base becomes silent.
func test_job_old_save() -> void:
	var s := Sim.new("normal", 5)
	for one in s.islands:
		one.job = "supply"
	var d := Save.pack(s)
	var rows: Array = bytes_to_var(Marshalls.base64_to_raw(d.war).decompress(d.size, FileAccess.COMPRESSION_DEFLATE))
	for row: Array in rows:
		if row[0] == "Sim":
			row[1].erase("has_jobs")
		if row[0] == "Island":
			for name: String in ["job", "job_t", "known_job", "silent", "lost_t"]:
				row[1].erase(name)
	var bytes := var_to_bytes(rows)
	d.size = bytes.size()
	d.war = Marshalls.raw_to_base64(bytes.compress(FileAccess.COMPRESSION_DEFLATE))
	d.check = d.war.md5_text()
	var back := Save.unpack(d)
	t.check(back != null, "it opens")
	t.same(back.island("redoubt").job, "supply", "job Supply")
	t.same(back.island("kettle").job, "hold", "Kettle keeps its six guns")
	back.step()
	t.same(back.island("kettle").silent.size(), 0, "no silent gun")


func test_job_known() -> void:
	var s: Sim = t.quiet()
	var at := s.island("redoubt")
	at.job = "hold"
	s.step()
	t.same(at.known_job, "", "nobody was there")
	var u := s.add_unit("scout", 0, at.x, at.z, 0.0)
	u.alt = 60.0
	t.run(s, 1.0)
	t.same(at.known_job, "hold", "after scouting")


func test_job_protect() -> void:
	var s := _war(["cinder"])
	var at := s.island("cinder")
	for u: Ent in s.carrier(0).bay.duplicate():
		s.carrier(0).bay.erase(u)
	t.same(IsleRoles.protect(s, 0, at), "You have no free gunboat. Build one in the hangar.", "none")
	t.run(s, 6.0)
	var far := s.add_unit("gunboat", 0, 200.0, 1000.0, 0.0)
	var near := s.add_unit("gunboat", 0, 380.0, 640.0, 0.0)
	t.same(IsleRoles.protect(s, 0, at), "", "it goes")
	t.same(near.order.t, "escort", "the nearest one")
	t.same(IsleRoles.guard_of(s, at), near, "the guard")
	t.same(IsleRoles.free_gunboats(s, 0), [far] as Array[Ent], "one is left")
	t.check(IsleRoles.guarded(s, at, SupplyRules.boat_of(s, at)), "guarded")


func test_job_raids() -> void:
	var s := _war(["cinder", "foundry", "saltmarsh"])
	t.run(s, 8.0)
	var b := Brain.new(s, Leader.new(s, 1), Rules.LEVELS.normal)
	var hunter := s.add_unit("gunboat", 1, 1000.0, 700.0, 0.0)
	var rich := b._richest_line(s)
	for one in s.islands:
		if one.owner == 0:
			t.check(SupplyRules.brings(s, one) <= SupplyRules.brings(s, rich) + 0.001, "%s is not richer" % one.name)
	s.t = b.plan.first + 1.0
	b._next_raid = 0.0
	s.events.clear()
	b._raid_barges(s)
	t.same(hunter.order.get("target", 0), rich.boat, "it goes for the richest line")
	var said: Array = t.took_events(s, "say")
	t.check(said.size() == 1 and said[0].text.contains(rich.name) and said[0].at != null, "a warning with a place")
	b._next_raid = 0.0
	b._raid_barges(s)
	t.same([b._line, b._line_n], [rich.id, 2], "the second raid")
	var guard := s.add_unit("gunboat", 0, 300.0, 700.0, 0.0)
	guard.order = {"t": "escort", "island": rich.id}
	b._next_raid = 0.0
	b._raid_barges(s)
	t.check(b._line != rich.id and b._line != "", "then another one: %s" % b._line)


func test_job_leader_wants_fuel() -> void:
	var s: Sim = t.quiet()
	var l := Leader.new(s, 1)
	s.sides[1].fuel = 100.0
	var much := l._worth(s, s.island("cinder"))
	s.sides[1].fuel = 0.0
	t.check(l._worth(s, s.island("cinder")) > much + 1.0 and much > 0.0, "Fuel is worth more when it is low")


## The computer gives jobs: a stronghold at the front, a port behind it, never too many changes, and no silent guns.
func test_job_computer() -> void:
	var s := Sim.new("normal", 5, true)
	var ids := ["cinder", "saltmarsh", "foundry", "harrow", "tern", "maren", "anvil"]
	for id: String in ids:
		var at := s.island(id)
		for b: Ent in at.buildings.duplicate():
			Combat.kill(s, b)
		at.owner = 0
		s.place("pump", 0, at, 1, true)
	s.sides[0].steel = 200.0
	var brain: Brain = s.brains[1]
	var mine: Array[Island] = s.islands.filter(func(one: Island) -> bool: return one.owner == 0)
	brain._give_jobs(s, mine)
	var holds := mine.filter(func(one: Island) -> bool: return one.job == "hold")
	t.same(holds.size(), 1, "one stronghold")
	for one in mine:
		t.check(IsleRoles.gap_to_foe(s, one, 0) >= IsleRoles.gap_to_foe(s, holds[0], 0), "it is the front")
	s.t += 60.0
	brain._give_jobs(s, mine)
	t.check(not mine.any(func(one: Island) -> bool: return one.job == "port"), "only one change in 120 s")
	s.t += 61.0
	brain._give_jobs(s, mine)
	var ports := mine.filter(func(one: Island) -> bool: return one.job == "port")
	t.check(ports.size() == 1 and ports[0] != holds[0], "one port behind the front")


## An enemy tank stands on an island without a supply depot, so nobody can build there. The commander still thinks:
## before, both the last battle and every attack waited for that depot.
func test_brain_goes_on_in_a_siege() -> void:
	var s := Sim.new("normal", 7)
	s.island("skerry").owner = 1
	s.sides[1].steel = 200.0
	var had := s.count(1) + s.queued(1)
	for i in 1200:
		if i % 50 == 0 and not s.siege(s.island("skerry"), 1):
			var u := s.add_unit("tank", 0, s.island("skerry").x, s.island("skerry").z, 0.0)
			u.hp = 90000.0
			u.hp_max = 90000.0
		s.island("skerry").owner = 1 # the tank does not take it
		s.island("skerry").cap = 0.0
		s.step()
		s.events.clear()
	t.check(s.siege(s.island("skerry"), 1) and not s.has_pump(s.island("skerry")), "no depot")
	t.check(s.count(1) + s.queued(1) > had, "it builds units")
	s.t = Rules.LAST_BATTLE + 1.0
	for i in 50:
		s.island("skerry").owner = 1
		s.step()
	t.check(s.last_battle, "the last battle begins")
