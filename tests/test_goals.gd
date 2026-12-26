class_name TestGoals
extends RefCounted
## The goal line of the player, the warnings on the station strip and the texts about supplies. On the real rules, without a screen.

var t: SceneTree


func _ui(s: Sim, mode := "bridge") -> Ui:
	var u := Ui.new()
	u.crew = UiCrew.new()
	u.crew.ui = u
	u.setup(s)
	u.mode = mode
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
	_goal(u, "next", "no wreck is known: no goal about it")
	s.wrecks[0].known = true
	_goal(u, "wreck", "a wreck is known")
	r.found = 1
	_goal(u, "next", "the wreck is empty")
	s.sides[0].steel = 100.0
	t.same(RefitRules.order(s, "bow_mount", "build", "tubes"), "", "a second thing")
	_goal(u, "train", "tanks")
	s.sides[0].built = 2
	_goal(u, "scout", "scout")
	s.island("foundry").known = 2
	_goal(u, "foundry", "Foundry")
	_own(s, ["foundry"])
	_goal(u, "pump2", "its depot")
	_pump(s, "foundry")
	_own(s, ["saltmarsh"])
	_goal(u, "farm", "Saltmarsh")
	_pump(s, "saltmarsh")
	_goal(u, "six", "more islands")
	t.check(u.goals.text.ends_with("You have 3"), u.goals.text)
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
	_goal(u, "next", "the player does not want the wreck")
	_free(u)


func test_goals_find_their_place() -> void:
	var s := Sim.new("easy", 7)
	_own(s, ["cinder", "foundry"])
	_pump(s, "cinder")
	_pump(s, "foundry")
	var u := _ui(s)
	_goal(u, "farm", "a loaded war")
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
	s.t += UiGoals.MOST + 1.0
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
