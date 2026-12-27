class_name TestGoals
extends RefCounted
## The goal line of the player, the warnings on the station strip and the texts about supplies. On the real rules, without a screen.

var t: SceneTree


## advice: with the goals of UiAdvice between the steps of the main line
func _ui(s: Sim, mode := "bridge", advice := false) -> Ui:
	var u := Ui.new()
	u.crew = UiCrew.new()
	u.crew.ui = u
	u.setup(s)
	u.mode = mode
	u.goals.advice = advice
	return u


func _free(u: Ui) -> void:
	u.crew.free()
	u.free()


func _goal(u: Ui, id: String, what: String) -> void:
	u.goals.update(u)
	t.same(u.goals.id, id, what)


func _own(s: Sim, ids: Array) -> void:
	for id: String in ids:
		s.island(id).owner = 0


func _pump(s: Sim, id: String) -> void:
	s.place("pump", 0, s.island(id), 1, true)


func test_goals_from_start_to_end() -> void:
	var s := Sim.new("easy", 7)
	var r := s.sides[0].refit
	var u := _ui(s)
	_goal(u, "room", "a new war")
	t.check("Walk" in u.goals.text and u.goals.slot == "port_room", u.goals.text)
	u.mode = "ship"
	_goal(u, "room", "on the Ship station")
	t.check("Clear the scrap" in u.goals.text and "Press" not in u.goals.text, u.goals.text)
	u.mode = "bridge"
	u.view = {"slot_near": "port_room"}
	_goal(u, "clear", "at the place")
	t.check(u.goals.text.begins_with("Press E"), u.goals.text)
	RefitRules.order(s, "port_room", "clear")
	_goal(u, "helm", "the engineers work, the goals go on")
	r.queue.clear()
	r.slots.port_room.state = "empty"
	_goal(u, "first", "the place is free: the choice comes back")
	t.check("workshop" in u.goals.text and "bunks" in u.goals.text, u.goals.text)
	t.same(RefitRules.order(s, "port_room", "build", "workshop"), "", "any of them is right")
	_goal(u, "helm", "and the goals go on")
	u.used.helm = true
	_goal(u, "sail", "sail")
	s.carrier(0).x = s.island("cinder").x - 150.0
	s.carrier(0).z = s.island("cinder").z
	_goal(u, "map", "map")
	u.mode = "map"
	_goal(u, "cinder", "send tanks")
	_own(s, ["cinder"])
	_goal(u, "pump", "supply depot")
	_pump(s, "cinder")
	_goal(u, "supplies", "the Supplies list")
	u.used.supplies = true
	_goal(u, "train", "no wreck is known: no goal about it")
	s.wrecks[0].known = true
	_goal(u, "wreck", "a wreck is known")
	r.found = 1
	_goal(u, "train", "the wreck is empty: tanks")
	s.sides[0].built = 2
	_goal(u, "scout", "scout")
	s.island("foundry").known = 2
	_goal(u, "foundry", "Foundry")
	_own(s, ["foundry"])
	_goal(u, "pump2", "its depot")
	_pump(s, "foundry")
	_goal(u, "tower", "a gun against the next attack")
	t.check("gun tower on Foundry" in u.goals.text or "Click Foundry" in u.goals.text, u.goals.text)
	s.place("tower", 0, s.island("foundry"), 3, true)
	_goal(u, "next", "the ship again")
	s.sides[0].steel = 100.0
	t.same(RefitRules.order(s, "bow_mount", "build", "tubes"), "", "a second thing")
	_own(s, ["saltmarsh"])
	_goal(u, "farm", "Saltmarsh")
	t.check(u.goals.text == "Build a supply depot on Saltmarsh", u.goals.text)
	_pump(s, "saltmarsh")
	_goal(u, "six", "more islands")
	t.check(u.goals.text.ends_with("You have 3 of 6 islands"), u.goals.text)
	_own(s, ["tern", "harrow", "maren"])
	_goal(u, "kettle", "Kettle")
	_own(s, ["kettle"])
	_goal(u, "sink", "the last goal")
	_free(u)


## A step that stood aside does not stay for ever.
func test_goals_wreck_has_an_end() -> void:
	var s := Sim.new("easy", 7)
	_own(s, ["cinder"])
	_pump(s, "cinder")
	s.wrecks[0].known = true
	var u := _ui(s)
	_goal(u, "wreck", "a loaded war with a depot: no lesson about the list")
	s.t += UiGoals.MOST + 1.0
	_goal(u, "train", "the player does not want the wreck")
	_free(u)


func test_goals_find_their_place() -> void:
	var s := Sim.new("easy", 7)
	_own(s, ["cinder", "foundry"])
	_pump(s, "cinder")
	_pump(s, "foundry")
	var u := _ui(s)
	_goal(u, "tower", "a loaded war")
	s.t += UiGoals.MOST + 1.0
	_goal(u, "next", "the gun tower does not stop the player for ever")
	s.t += 241.0
	_goal(u, "farm", "the ship does not either")
	_own(s, ["kettle", "saltmarsh"])
	_pump(s, "saltmarsh")
	_goal(u, "sink", "Kettle is ours")
	_free(u)
	u = _ui(t.quiet())
	_goal(u, "helm", "a war without shipbuilding")
	_free(u)


func test_goals_words_are_true() -> void:
	var g := UiGoals.new()
	for one: Dictionary in g.steps:
		t.check(one.get("why", "") != "", "%s has a reason" % one.id)
		for k: String in one:
			if one[k] is String:
				t.check("{" not in Keys.fill(one[k]) and one[k].length() <= 80, "%s: %s" % [one.id, one[k]])
				t.check(not one[k].to_lower().contains("pump") or k == "id", "%s names the pump: %s" % [one.id, one[k]])
		if one.has("ship"):
			t.check("{use}" not in one.ship, "E leaves the Ship station: " + one.ship)
	for item: String in ["heavy_gun", "launcher"]:
		t.same(RefitRules.ITEMS[item].needs, "steel", "Steel unlocks the " + item)
	var burn := RefitRules.ITEMS.keys().filter(func(k: String) -> bool: return RefitRules.ITEMS[k].fuel > 0.0)
	burn.sort()
	t.same(burn, ["big_engine", "generator", "smelter"], "the Supplies list names all that burns Fuel")
	t.same([UiSupplies.rate(0.0), UiSupplies.rate(-0.3), UiSupplies.rate(12.4), UiSupplies.rate(-3.0)], ["+0/min", "-0.3/min", "+12/min", "-3/min"], "net rate")


func test_warnings_of_the_strip() -> void:
	var s := Sim.new("easy", 7)
	var r := s.sides[0].refit
	var u := _ui(s)
	t.same(u.problems().filter(func(p: Dictionary) -> bool: return p.bad), [], "a new war has no problems")
	t.check(u.idle_engineers(), "there is something to clear")
	RefitRules.order(s, "port_room", "clear")
	t.check(not u.idle_engineers(), "they have a job")
	s.carrier(0).sys.radar.out = true
	r.slots.roof_mount.state = "wreck"
	for p in s.sides[0].crew.people:
		if p.job == "gunner":
			p.hp = 0.0
	RefitRules.refresh(s)
	t.same(u.crew.posts().gunner, {"need": 1, "filled": 0, "free": 0, "people": 0}, "the light gun has nobody")
	var at := u.problems().map(func(p: Dictionary) -> String: return p.at)
	t.same(at.count("engine"), 1, "the radar")
	t.same(at.count("crew"), 2, "the dead, and too few gunners")
	t.check(at.count("ship") >= 2, "the wreck, and the gun without people")
	_free(u)


func test_goal_of_the_first_upgrade() -> void:
	var s := Sim.new("easy", 7)
	var r := s.sides[0].refit
	var u := _ui(s, "ship")
	for q: Array in [["port_room", "workshop"], ["aft_port", "stores"], ["deck_mount", "flak"]]:
		r.slots[q[0]].state = "ok"
		r.slots[q[0]].item = q[1]
	_own(s, ["cinder"])
	_pump(s, "cinder")
	u.used.supplies = true
	s.sides[0].steel = 5.0
	_goal(u, "train", "no Steel for it")
	s.sides[0].steel = 50.0
	_goal(u, "mark", "3 things are built")
	t.check("Click Left room" in u.goals.text and u.goals.slot == "port_room", u.goals.text)
	u.mode = "helm"
	_goal(u, "mark", "at another station")
	t.check("press" in u.goals.text and "%" not in u.goals.text, u.goals.text)
	s.t += UiGoals.MOST - 1.0
	_goal(u, "mark", "three minutes")
	s.t += 2.0
	_goal(u, "train", "it goes away")
	_goal(u, "train", "and does not come back")
	u.goals.reset()
	t.same(RefitRules.order(s, "port_room", "mark", "dock_shop"), "", "an upgrade")
	_goal(u, "train", "the player knows it")
	_free(u)


func test_helm_too_heavy() -> void:
	var s := Sim.new("easy", 7)
	t.same(UiHud.heavy(s.carrier(0)), [], "the old ship is light enough")
	s.carrier(0).ship.engine = 0.5
	var l := UiHud.heavy(s.carrier(0))
	t.check(l.size() == 2 and absi(l[0] * 2 - l[1]) <= 1, "half of the speed: %s" % [l])


func _take(s: Sim, id: String, side: int) -> void:
	if s.island(id).known == null: # who takes an island has seen it
		s.island(id).known = -1
	IslandRules._change_owner(s, s.island(id), side)


## One gunboat comes in the first minute. A player who only looks loses nearly nothing.
func test_raid_does_no_harm() -> void:
	t.same(Sim.new("easy", 7).raid, 0, "a war between computers has no raid")
	for level: String in Save.LEVELS:
		for k in 4:
			var s := Sim.new(level, 7 + k * 77)
			Setup.raid(s)
			var c := s.carrier(0)
			var boat := s.ent(s.raid)
			t.near(boat.dist_to(c), 330.0, 1.0, "it is far")
			var sunk: float = t.until(s, 60.0, func() -> bool: return s.ent(s.raid) == null)
			t.check(sunk > 10.0 and sunk < 40.0, "%s: the ship alone sinks it after %.1f s" % [level, sunk])
			t.check(c.hp > c.hp_max * 0.97, "%s: hull %.0f" % [level, c.hp])
			t.check(s.sides[0].crew.people.all(func(p: Person) -> bool: return p.alive()), "nobody dies")


func test_goal_of_the_raid() -> void:
	var s := Sim.new("easy", 7)
	Setup.raid(s)
	var u := _ui(s)
	_goal(u, "raid", "the first goal")
	t.check(u.goals.slot == "" and "Press 4" in u.goals.text, u.goals.text)
	u.mode = "weapons"
	_goal(u, "raid", "at the gun")
	t.check("Press 4" not in u.goals.text, u.goals.text)
	u.mode = "bridge"
	Combat.kill(s, s.ent(s.raid))
	_goal(u, "room", "it is sunk")
	_free(u)


func test_goals_know_losses() -> void:
	var s := Sim.new("easy", 7)
	var u := _ui(s)
	_take(s, "cinder", 0)
	_goal(u, "pump", "ours")
	var c := s.island("cinder")
	s.add_unit("gunboat", 1, c.x + 100.0, c.z, 0.0)
	_goal(u, "pump", "an enemy boat does not stop the work")
	t.check(u.goals.text.begins_with("Build a supply depot"), u.goals.text)
	var foe := s.add_unit("tank", 1, c.x + 60.0, c.z, 0.0)
	_goal(u, "pump", "an enemy tank stops it")
	t.check("tank is near Cinder" in u.goals.text, u.goals.text)
	Combat.kill(s, foe)
	_take(s, "cinder", 1)
	_goal(u, "pump", "lost")
	t.check(u.goals.text.begins_with("Take Cinder back: no guns. Open the map (key 2)"), u.goals.text)
	u.mode = "map"
	var bay: Array[Ent] = s.carrier(0).bay.duplicate()
	s.carrier(0).bay.clear()
	_goal(u, "pump", "nobody can go")
	t.check(u.goals.text.begins_with("You have no tanks"), u.goals.text)
	s.carrier(0).bay = bay
	_goal(u, "pump", "lost, on the map")
	t.same(u.goals.text, "Take Cinder back: no guns. Click it, then click Send", "the way to do it")
	t.same(s.command(0, s.carrier(0).bay.duplicate(), c.x, c.z), "", "tanks go")
	_goal(u, "pump", "on the way")
	t.same(u.goals.text, "Your tanks swim to Cinder", "they wait in the ship")
	t.run(s, 8.0)
	_goal(u, "pump", "on the way")
	t.same(u.goals.text, "Your tanks swim to Cinder", "they are in the water")
	for id: String in ["cinder", "foundry", "saltmarsh", "tern"]:
		_take(s, id, 0)
	for id: String in ["cinder", "foundry", "saltmarsh"]:
		_pump(s, id)
	u.goals.now = u.goals._at("six")
	_goal(u, "six", "four islands")
	t.check(u.goals.text.begins_with("Scout ") and u.goals.text.ends_with("You have 4 of 6 islands"), "nothing is lost: " + u.goals.text)
	var first: String = u.goals.isle
	t.check(first != "" and first != "kettle" and s.island(first).owner != 0, "it names an island: " + first)
	_take(s, "tern", 1)
	_take(s, "foundry", 1)
	_goal(u, "six", "two are lost")
	t.same(u.goals.isle, first, "it does not change at once")
	s.t += 61.0
	s.sides[0].steel = 10.0
	_goal(u, "six", "a minute later")
	t.same(u.goals.text, "Take Foundry back: 1 gun. Click it, then click Send. You have 2 of 6 islands", "a near one that was ours")
	t.same(u.goals.isle, "foundry", "and its mark")
	_take(s, "foundry", 0)
	_goal(u, "six", "one is lost")
	t.check(u.goals.text.begins_with("Take Tern back"), u.goals.text)
	u.mode = "helm"
	_goal(u, "six", "at the helm")
	t.same(u.goals.text, "Take Tern back: 1 gun (key 2). You have 3 of 6 islands", "short, with the key")
	_free(u)


func _guns(s: Sim, id: String, towers: int, flak := 0) -> void:
	t.remove_guns(s, s.island(id))
	var i := s.island(id)
	for n in towers + flak:
		s.place("tower" if n < towers else "flak", i.owner if i.owner >= 0 else 2, i, [0, 2, 3, 4, 5, 6][n], true).known = true


## A player who takes Cinder first still learns to build on the ship, after the depot of Cinder.
func test_goals_ship_lessons_come_back() -> void:
	var s := Sim.new("easy", 7)
	var u := _ui(s)
	_goal(u, "room", "a new war")
	s.t += 400.0
	_goal(u, "room", "it waits for the player")
	_take(s, "cinder", 0)
	_goal(u, "pump", "the depot comes first")
	s.t += 30.0
	_pump(s, "cinder")
	_goal(u, "room", "then the ship")
	var tank := s.add_unit("tank", 0, s.island("foundry").x, s.island("foundry").z, 0.0)
	_goal(u, "supplies", "not in a fight")
	Combat.kill(s, tank)
	_goal(u, "supplies", "it does not blink")
	s.t += UiGoals.CALM + 1.0
	_goal(u, "room", "it comes back")
	var back := Save.unpack(JSON.parse_string(JSON.stringify(Save.pack(s))))
	var u2 := _ui(back)
	_goal(u2, "room", "also after loading")
	_free(u2)
	RefitRules.order(s, "port_room", "clear")
	_goal(u, "supplies", "the engineers work")
	s.sides[0].refit.queue.clear()
	s.sides[0].refit.slots.port_room.state = "empty"
	_goal(u, "first", "the free place")
	s.t += UiGoals.MOST - 1.0
	_goal(u, "first", "three minutes")
	s.t += 2.0
	_goal(u, "supplies", "a player who does not want it")
	_free(u)


func test_goal_of_the_engineers() -> void:
	var s := Sim.new("easy", 7)
	var u := _ui(s, "helm")
	_own(s, ["cinder", "foundry"])
	_pump(s, "cinder")
	_pump(s, "foundry")
	s.place("tower", 0, s.island("foundry"), 3, true)
	s.sides[0].refit.slots.port_room.state = "empty"
	u.goals.update(u)
	u.goals._later.clear()
	u.goals.now = u.goals._at("farm")
	s.sides[0].steel = 101.0
	_goal(u, "farm", "they stopped just now")
	s.t += 59.0
	_goal(u, "farm", "not yet")
	s.t += 2.0
	_goal(u, "idle", "a minute")
	t.same(u.goals.text, "You have 101 Steel and your engineers wait. Press 8 and build", "the words")
	t.check(u.goals.slot != "", "a mark on the way")
	u.mode = "ship"
	_goal(u, "idle", "on the Ship station")
	t.check("Press" not in u.goals.text and "Click" in u.goals.text, u.goals.text)
	var tank := s.add_unit("tank", 0, s.island("tern").x, s.island("tern").z, 0.0)
	_goal(u, "farm", "not in a fight")
	Combat.kill(s, tank)
	s.t += UiGoals.CALM + 1.0
	_goal(u, "idle", "after it")
	s.t += 46.0
	_goal(u, "farm", "not for ever")
	s.t += 121.0
	_goal(u, "idle", "but again")
	s.sides[0].steel = 40.0
	_goal(u, "farm", "too little Steel")
	s.sides[0].steel = 101.0
	s.t += 121.0
	_goal(u, "idle", "again")
	t.same(RefitRules.order(s, "port_room", "build", "workshop"), "", "they get work")
	_goal(u, "farm", "they work")
	_free(u)


func test_goal_of_the_fuel() -> void:
	var s := Sim.new("easy", 7)
	var u := _ui(s, "map")
	_take(s, "saltmarsh", 0)
	_pump(s, "saltmarsh")
	u.goals.update(u)
	u.goals._later.clear()
	u.goals.now = u.goals._at("six")
	s.island("cinder").known = -1
	s.sides[0].fuel = 4.0
	_goal(u, "fuel", "no Fuel")
	t.same([u.goals.text, u.goals.isle], ["Fuel is almost empty. Take Cinder: it has Fuel and no guns", "cinder"], "the weakest near one")
	s.sides[0].fuel = 6.0
	_goal(u, "fuel", "it does not blink")
	s.t += 41.0
	_goal(u, "six", "it goes")
	s.sides[0].fuel = 1.0
	s.sides[0].steel = 10.0
	s.t += 170.0
	_goal(u, "six", "no repeat within 3 minutes")
	s.t += 11.0
	_take(s, "cinder", 0)
	_goal(u, "fuel", "then again")
	t.same(u.goals.text, "Fuel is almost empty. Build a supply depot on Cinder", "ours, without a depot")
	_pump(s, "cinder")
	_goal(u, "six", "it works")
	_free(u)


func test_goal_of_the_front() -> void:
	var s := Sim.new("easy", 7)
	s.brains.clear()
	s.leaders.clear()
	var u := _ui(s, "map")
	for id: String in ["cinder", "saltmarsh", "foundry"]:
		t.remove_guns(s, s.island(id))
		_take(s, id, 0)
		_pump(s, id)
	u.goals.update(u)
	u.goals._later.clear()
	u.goals.now = u.goals._at("six")
	s.island("anvil").known = 1
	var foe := s.add_unit("tank", 1, s.island("foundry").x, s.island("foundry").z, 0.0)
	_goal(u, "six", "not a tank of the leader")
	foe.led = true
	_goal(u, "six", "not in the fight")
	Combat.kill(s, foe)
	s.t += UiGoals.CALM + 1.0
	_goal(u, "front", "after it")
	t.same([u.goals.text, u.goals.isle], ["Foundry is at the front. Click it, then click Stronghold", "foundry"], "the words")
	t.check("Now 0" in u.goals.why, u.goals.why)
	u.mode = "helm"
	_goal(u, "front", "at the helm")
	t.same(u.goals.text, "Foundry is at the front. Make it a Stronghold (key 2)", "with the key")
	t.same(s.set_job(0, s.island("foundry"), "hold"), "", "he does it")
	_goal(u, "six", "done")
	s.island("foundry").job = "supply"
	s.island("foundry").job_t = 0.0
	s.t += 500.0
	s.sides[0].steel = 10.0
	_goal(u, "six", "one time in a war")
	_free(u)


## What the map and the card say about an island, only from what the player knows.
func test_strength_of_an_island() -> void:
	var s := Sim.new("easy", 7)
	var u := _ui(s, "map")
	var i := s.island("harrow")
	var tanks := func(n: int) -> Array[Ent]:
		var out: Array[Ent] = []
		for k in n:
			var one := s.add_unit("tank", 0, 100.0, 100.0 + k, 0.0)
			s.leave(one)
			out.append(one)
		return out
	i.known = null
	t.same(UiIntel.guns(u, i), -1, "not seen")
	t.same(UiIntel.advice(u, i, tanks.call(8)), ["You have not seen its guns. Scout it first", false], "not seen")
	i.known = -1
	_guns(s, "harrow", 0)
	t.same(UiIntel.advice(u, i, tanks.call(2)), ["No guns: 2 tanks are enough", true], "empty")
	_guns(s, "harrow", 3)
	i.owner = 1
	i.known = 1
	t.same(UiIntel.advice(u, i, tanks.call(4)), ["3 guns. 4 tanks are enough", true], "measured: 4 tanks beat 3 towers")
	t.same(UiIntel.advice(u, i, tanks.call(2)), ["3 guns. 2 tanks are too few: send 2 more", false], "too few")
	_guns(s, "harrow", 5)
	t.same(UiIntel.guns(u, i), 3, "the job as he saw it: 3 work")
	i.known_job = "hold"
	t.same(UiIntel.advice(u, i, tanks.call(6)), ["5 guns. 6 tanks are too few: use planes or missiles first", false], "a stronghold")
	t.same(UiIntel.advice(u, i, tanks.call(8))[1], true, "measured: 8 tanks beat 5 towers")
	t.same(UiIntel.advice(u, i, tanks.call(0))[0], "5 guns: use planes or missiles first", "nobody is free")
	i.job = "port"
	i.silent.assign([i.buildings[0].id])
	t.same(UiIntel.guns(u, i), 5, "nothing leaks: he has not seen the change")
	var new := s.place("tower", 1, i, 7, true)
	t.same(UiIntel.guns(u, i), 5, "nor a new tower")
	new.known = true
	t.same(UiIntel.guns(u, i), 6, "until he sees it")
	_guns(s, "harrow", 0, 2)
	t.same(UiIntel.advice(u, i, tanks.call(2)), ["2 guns, only against planes. 2 tanks are enough", true], "anti-air guns do not stop tanks")
	_free(u)


func test_supplies_say_what_to_do() -> void:
	var s := Sim.new("easy", 7)
	var u := _ui(s)
	var list := UiSupplies.new()
	list.ui = u
	t.check(list.advice("fuel", 322.0, 10.0)[0].begins_with("More than you use: build planes or a large engine"), "much Fuel")
	t.check(list.advice("steel", 3.0, 12.0)[0].begins_with("Steel is short: take "), list.advice("steel", 3.0, 12.0)[0])
	s.island("cinder").owner = 0
	t.same(list.advice("fuel", 3.0, 6.0)[0], "Fuel is short: build a supply depot on Cinder", "ours")
	t.same(list.advice("fuel", 30.0, -6.0)[0], "You use more than you get: empty in 5 min", "it burns")
	t.same(list.advice("steel", 40.0, 12.0)[0], "Enough for 6 tanks", "quiet")
	list.free()
	_free(u)


func test_goal_of_the_autopilot() -> void:
	var s := Sim.new("easy", 7)
	RefitRules.order(s, "port_room", "clear")
	var u := _ui(s)
	u.used.helm = true
	u.mode = "helm"
	_goal(u, "sail", "sail")
	t.check("press F" in u.goals.text, u.goals.text)
	u.view = {"autopilot": "Cinder"}
	_goal(u, "sail", "it sails")
	t.check(u.goals.text.begins_with("Your ship sails to Cinder"), u.goals.text)
	_free(u)


func test_goal_to_drive() -> void:
	var s := Sim.new("easy", 7)
	_own(s, ["cinder"])
	_pump(s, "cinder")
	s.sides[0].built = 2
	s.island("foundry").known = 2
	var u := _ui(s)
	_goal(u, "foundry", "no tank is there")
	var f := s.island("foundry")
	var tank := s.add_unit("tank", 0, f.x - 200.0, f.z, 0.0)
	_goal(u, "drive", "a tank comes near")
	u.mode = "vehicles"
	u.view = {"driven": tank}
	_goal(u, "drive", "he drives")
	t.check("Drive with W, A, S, D" in u.goals.text, u.goals.text)
	s.t += 11.0
	_goal(u, "foundry", "he knows it")
	_free(u)
	u = _ui(s)
	u.goals.now = 0
	s.notes = {}
	_goal(u, "drive", "again")
	s.t += 46.0
	_goal(u, "foundry", "nobody must do it")
	_free(u)


func test_goals_go_on_after_loading() -> void:
	var s := Sim.new("easy", 7)
	var u := _ui(s)
	RefitRules.order(s, "port_room", "clear")
	u.used.helm = true
	_goal(u, "sail", "before the save")
	var back := Save.unpack(JSON.parse_string(JSON.stringify(Save.pack(s))))
	var u2 := _ui(back)
	_goal(u2, "sail", "after loading")
	t.check(u2.used.has("helm"), "what he did")
	back.sides[0].refit.queue.clear()
	back.sides[0].refit.slots.port_room.state = "empty"
	_goal(u2, "first", "a step that stood aside is still there")
	_free(u2)
	# later: Foundry was lost after its depot
	t.remove_guns(s, s.island("foundry"))
	for id: String in ["cinder", "foundry"]:
		_take(s, id, 0)
		_pump(s, id)
	u.used.supplies = true
	_goal(u, "tower", "Foundry")
	s.t += 100.0
	_take(s, "foundry", 1)
	back = Save.unpack(Save.pack(s))
	u2 = _ui(back)
	_goal(u2, "tower", "the same step")
	t.check(u2.goals.text.begins_with("Take Foundry back"), u2.goals.text)
	back.t += 81.0
	_goal(u2, "next", "its time goes on")
	_free(u2)
	back = Save.unpack(Save.pack(s))
	back.notes = {}
	u2 = _ui(back)
	_goal(u2, "pump2", "Foundry is lost")
	back.t += 301.0
	_goal(u2, "next", "it does not stand there for ever")
	_free(u2)
	# a war from 0.8: no notes, no story
	back.notes = {}
	back.story.clear()
	u2 = _ui(back)
	_goal(u2, "pump2", "a war without the step")
	t.check(u2.goals.text.begins_with("Take Foundry back"), u2.goals.text)
	_take(back, "cinder", 1)
	back.sides[0].refit.taken.erase("foundry")
	back.notes = {}
	back.story.clear()
	_free(u2)
	u2 = _ui(back)
	_goal(u2, "pump", "only Cinder was ours")
	t.check(u2.goals.text.begins_with("Take Cinder back"), u2.goals.text)
	_free(u2)
	for id: String in ["saltmarsh", "tern", "maren", "anvil"]:
		_take(back, id, 0)
	back.notes = {}
	u2 = _ui(back)
	_goal(u2, "six", "many islands, but not the first one")
	_free(u2)
	_free(u)


func test_clock_of_the_shield() -> void:
	t.check(str(int(Rules.LAST_BATTLE / 60.0)) + " minutes" in UiOpening.lines()[1][2], UiOpening.lines()[1][2])
	var s: Sim = t.quiet()
	var u := _ui(s)
	var said := []
	for at: float in [1190.0, 1490.0, 1670.0]:
		s.t = at
		t.run(s, 20.0)
		said.append_array(t.took_events(s, "say").filter(func(e: Dictionary) -> bool: return "shield" in e.text).map(func(e: Dictionary) -> String: return e.text))
	t.same(said, ["9 minutes", "4 minutes", "1 minute"].map(func(q: String) -> String: return "The shield of the enemy carrier fails in %s. Then it comes for you." % q), "three messages")
	s.t = Rules.LAST_BATTLE - 252.0
	u.goals.update(u)
	t.check(u.goals.text.ends_with("fails in 4:12"), u.goals.text)
	s.t = Rules.LAST_BATTLE - 301.0
	u.goals.update(u)
	t.check("fails in" not in u.goals.text, u.goals.text)
	s.last_battle = true
	_goal(u, "sink", "the last battle")
	s.t = 1700.0
	s.last_battle = false
	s.clock_said = INF
	t.run(s, 1.0)
	t.same(t.took_events(s, "say").filter(func(e: Dictionary) -> bool: return "shield" in e.text), [], "no old news after loading")
	_free(u)


func test_end_tells_the_reason() -> void:
	var s := Sim.new("easy", 7)
	var c := s.carrier(0)
	s.t = 100.0
	Combat.hit(s, c, 500.0, s.add_unit("striker", 1, 0.0, 0.0, 0.0).id)
	_take(s, "cinder", 0)
	s.t = 667.0
	_take(s, "cinder", 1)
	var tank := s.add_unit("tank", 1, 0.0, 0.0, 0.0)
	var boat := s.add_unit("gunboat", 1, 0.0, 0.0, 0.0)
	Combat.hit(s, c, 30.0, boat.id)
	Combat.hit(s, c, 40.0, tank.id)
	t.same(WarLog.defeat(s)[0], "Tanks and gunboats sank your ship. You had no island since 11:07.", "both")
	t.check("gun towers on your islands" in WarLog.defeat(s)[1], WarLog.defeat(s)[1])
	_take(s, "tern", 0)
	Combat.hit(s, c, 400.0, s.carrier(1).id)
	t.same(WarLog.defeat(s)[0], "Cruise missiles sank your ship. You still held 1 island.", "the carrier has its shield")
	t.check("decoys" in WarLog.defeat(s)[1], WarLog.defeat(s)[1])
	s.last_battle = true
	s.harm.clear()
	Combat.hit(s, c, 400.0, s.carrier(1).id)
	t.check(WarLog.defeat(s)[0].begins_with("The enemy carrier sank"), WarLog.defeat(s)[0])


func test_log_of_the_war() -> void:
	var s := Sim.new("easy", 7)
	Setup.raid(s)
	s.t = 20.0
	Combat.kill(s, s.ent(s.raid))
	for row: Array in [["cinder", 0], ["foundry", 0], ["harrow", 0], ["foundry", 1], ["foundry", 0], ["tern", 0], ["saltmarsh", 0], ["tern", 1], ["kettle", 0]]:
		s.t += 100.0
		_take(s, row[0], row[1])
	s.sides[0].crew.people[3].hp = 0.0
	s.sides[0].crew.people[3].since = 300.0
	s.sides[0].crew.lost.append({"name": "Jun Park", "job": "pilot", "t": 200.0})
	s = Save.unpack(Save.pack(s))
	var l := WarLog.moments(s)
	t.same(l.size(), 7, "seven moments")
	for i in range(1, l.size()):
		t.check(l[i].t >= l[i - 1].t, "in order")
	var words := " / ".join(l.map(func(q: Dictionary) -> String: return q.text))
	for part: String in ["the first enemy gunboat", "Cinder, your first island", "Harrow. Prize: fast robots", "The enemy took Foundry", "You took Kettle. The shield is down"]:
		t.check(part in words, "%s in: %s" % [part, words])
	t.same(WarLog.dead(s).map(func(q: Dictionary) -> float: return q.t), [200.0, 300.0], "the dead")
	t.same(WarLog.dead(s)[0].job, "pilot", "and their jobs")


## The ship can go to each wreck. The trawler is not on the way to Cinder: the goal about a wreck waits until the ship has seen one.
func test_wrecks_can_be_reached() -> void:
	var s := Sim.new("easy", 7)
	for w: Dictionary in s.wrecks:
		t.check(s.nav_big.water_point(w.x, w.z).distance_to(Vector2(w.x, w.z)) < SalvageRules.REACH, "the ship can go to the %s" % w.name)


## After Foundry the goals say what holds an island, before they send the tanks away.
func test_goals_hold_the_islands() -> void:
	var s := Sim.new("easy", 7)
	_own(s, ["cinder", "foundry"])
	for id: String in ["cinder", "foundry"]:
		_pump(s, id)
	s.place("tower", 0, s.island("foundry"), 3, true)
	s.sides[0].steel = 100.0
	s.sides[0].men = 40.0
	s.sides[0].fuel = 100.0
	var u := _ui(s, "map", true)
	_goal(u, "guns_foundry", "the island nearest to the enemy comes first")
	t.same(u.goals.text, "Click Foundry and build 2 gun towers", "what is missing")
	t.same(u.goals.isle, "foundry", "and its mark")
	for id: String in ["cinder", "foundry"]:
		while UiAdvice._count(s.island(id), "tower") < UiAdvice.GUNS:
			t.same(s.build(0, s.island(id), "tower"), "", "a tower on " + id)
	s.sides[0].steel = 100.0
	_goal(u, "army", "then tanks")
	var gun: Ent = s.island("cinder").buildings.filter(func(b: Ent) -> bool: return b.type == "tower")[0]
	gun.type = "flak"
	t.same(UiAdvice._missing(u, s.island("cinder")), 0, "an anti-air gun takes a place too: a tower more is silent")
	gun.type = "tower"
	t.check("press 3" in u.goals.text and "%" not in u.goals.text, u.goals.text)
	s.sides[0].men = 2.0
	_goal(u, "house_cinder", "few people: a house")
	s.sides[0].steel = 10.0
	_goal(u, "next", "no Steel for it")
	s.sides[0].steel = 100.0
	_goal(u, "house_cinder", "it comes back")
	s.t += UiAdvice.SHOWN + 1.0
	u.goals.update(u)
	t.check(u.goals.id != "house_cinder", "not for ever")
	s.t += UiAdvice.AWAY
	u.goals.update(u)
	u.goals.update(u)
	t.check(UiAdvice._fresh(u.goals, "house_cinder", s.t), "later again")
	_free(u)


func test_goals_enough_tanks_for_an_attack() -> void:
	var s := Sim.new("easy", 7)
	_own(s, ["cinder", "foundry", "saltmarsh"])
	for id: String in ["cinder", "foundry", "saltmarsh"]:
		_pump(s, id)
		for k in UiAdvice.GUNS:
			s.place("tower", 0, s.island(id), k + 2, true)
	s.sides[0].refit.queue.clear()
	s.sides[0].steel = 14.0
	s.sides[0].men = 40.0
	s.sides[0].fuel = 40.0
	var u := _ui(s, "hangar", true)
	u.goals.now = u.goals._at("six")
	u.goals._new = false
	var tern := s.island("tern")
	tern.owner = 1
	tern.known = 1
	tern.taken = s.t
	u.goals.next.d.isle = "tern"
	u.goals.next.d.isle_t = s.t
	for b in tern.buildings:
		b.known = true
		b.side = 1
	s.carrier(0).bay.clear()
	_goal(u, "tanks", "no tanks: build some first")
	t.check(u.goals.text.begins_with("On the card Tank") and "Tern" in u.goals.why, "%s | %s" % [u.goals.text, u.goals.why])
	s.sides[0].men = 1.0
	_goal(u, "tanks", "no people for them")
	t.check(u.goals.text.begins_with("Wait for Manpower"), u.goals.text)
	_free(u)


## The second upgrade goes to another thing, and has the colour of the first one. Else the ship never gets a role.
func test_goals_lead_to_a_role() -> void:
	var s := Sim.new("easy", 7)
	_own(s, ["cinder", "foundry", "saltmarsh"])
	for id: String in ["cinder", "foundry", "saltmarsh"]:
		_pump(s, id)
		for k in UiAdvice.GUNS:
			s.place("tower", 0, s.island(id), k + 2, true)
	var r := s.sides[0].refit
	r.queue.clear()
	for q: Array in [["port_room", "workshop", "dock_shop"], ["aft_port", "stores", ""], ["roof_mount", "mast", ""]]:
		r.slots[q[0]].state = "ok"
		r.slots[q[0]].item = q[1]
		r.slots[q[0]].mark = q[2]
	s.sides[0].steel = 59.0
	s.sides[0].men = 40.0
	s.sides[0].fuel = 40.0
	var u := _ui(s, "ship", true)
	u.goals.now = u.goals._at("six")
	u.goals._new = false
	_goal(u, "mark", "a second upgrade")
	t.same(u.goals.slot, "aft_port", "at the store, not at the workshop again")
	t.check("Assembly line" in u.goals.text and "%" not in u.goals.text, u.goals.text)
	t.check("Yard ship" in u.goals.why, u.goals.why)
	u.mode = "map"
	u.goals.update(u)
	t.check("Assembly line" in u.goals.text and "%" not in u.goals.text and u.goals.text.length() <= 80, u.goals.text)
	s.sides[0].steel = 40.0
	u.goals.update(u)
	t.check(u.goals.id != "mark", "the second one costs more")
	r.slots.aft_port.item = "bunks"
	r.slots.fore_port.state = "empty"
	r.slots.fore_port.item = ""
	s.sides[0].steel = 100.0
	s.sides[0].fuel = 5.0 # too little for more tanks
	u.mode = "ship"
	_goal(u, "fit", "nothing on the ship fits: build a thing that does")
	t.check("Fuel tanks" in u.goals.text and "%" not in u.goals.text, u.goals.text)
	t.check("Yard ship" in u.goals.why and "Ship tanks" in u.goals.why and u.goals.why.length() <= 80, u.goals.why)
	t.same(RefitRules.can(s, u.goals.slot, "build", "tanks"), "", "it is possible at this place")
	r.slots.aft_port.item = "stores"
	for at: String in ["aft_port", "roof_mount"]:
		r.slots[at].mark = "assembly" if at == "aft_port" else "gun_radar"
	t.same(u.goals.best_mark(u), "", "all things have an upgrade")
	_free(u)
