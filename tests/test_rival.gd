class_name TestRival
extends RefCounted
## The enemy commander: what the player hears, when, and that she changes nothing in the war.

var t: SceneTree


func _said(s: Sim) -> Array:
	return t.took_events(s, "say").filter(func(e: Dictionary) -> bool: return e.kind in [Rival.RADIO, Rival.SPEAKS])


## She wants this island now, and says it.
func _order(s: Sim, id: String, phase: String, text: String) -> void:
	s.leaders[0].goal = id if phase != "idle" else ""
	s.leaders[0].phase = phase
	s.say(1, "Vik", text, s.island(id))


## A war in which the leader does not think, so that the test says what she wants.
func _war(character := "") -> Sim:
	var s: Sim = t.quiet()
	while character != "" and Rival.character(s) != character:
		s._sky += 1
	s.leaders[0].alone = false
	s.t = 300.0
	return s


## Steps of the rival alone: Leader would change the phase.
func _wait(s: Sim, seconds: float) -> Array:
	var out := []
	for i in roundi(seconds * 2.0):
		s.t += 0.5
		Rival.step(s)
		out.append_array(_said(s))
	return out


func test_rival_knows_each_order_of_the_leader() -> void:
	var file := FileAccess.get_file_as_string("res://sim/leader.gd")
	var found := RegEx.create_from_string("_say\\(s, \"([^\"]+)\"").search_all(file)
	t.check(found.size() >= 6, "sentences of the leader: %d" % found.size())
	var kinds := {}
	for m in found:
		var text := m.get_string(1)
		kinds[Rival.kind_of(text)] = true
		t.check(Rival.kind_of(text) != "" or text.ends_with(" is ours."), "nobody hears: " + text)
	t.same(kinds.size(), 6, "all kinds")
	var s := _war()
	s.island("anvil").owner = 0
	s.t += 1.0
	_order(s, "anvil", "idle", "I wait. I need 7 more for Anvil.")
	Rival.all_ears = true
	var said := _wait(s, 1.0)
	Rival.all_ears = false
	t.check(said.size() == 1 and "7 more" in said[0].text and "Anvil" in said[0].text, str(said))


func test_rival_needs_ears_for_plans() -> void:
	var s := _war()
	var anvil := s.island("anvil")
	anvil.owner = 0
	t.check(not Rival.ears(s), "no mast, no lighthouse")
	_order(s, "anvil", "gather", "I go to Anvil.")
	var said := _wait(s, 1.0)
	t.check(said.size() == 1 and said[0].at == null and "Anvil" not in said[0].text and "mast" in said[0].text, "only that she comes, and what helps: %s" % [said])
	s.island("lantern").owner = 0
	t.check(Rival.ears(s), "the lighthouse")
	t.same(_wait(s, 60.0), [], "she said it one time")
	_order(s, "anvil", "gather", "I go to Anvil.")
	said = _wait(s, 1.0)
	t.check(said.size() == 1 and said[0].text.begins_with("She looks at Anvil") and said[0].at.x == anvil.x and said[0].who == "Radio", "the name and the place: %s" % [said])
	s.island("lantern").owner = 1
	s.sides[0].refit = ShipRefit.new()
	t.check(not Rival.ears(s), "a ship without a mast")
	s.sides[0].refit.slots["deck_mount"] = {"item": "mast", "state": "ok", "on": true, "stop": "", "hp": 100.0, "manned": true}
	t.check(Rival.ears(s), "a ship with a mast")
	s.sides[0].refit.slots["deck_mount"].on = false
	t.check(not Rival.ears(s), "the mast has no power")


func test_rival_says_only_what_is_true_and_useful() -> void:
	var s := _war()
	s.island("lantern").owner = 0
	_order(s, "tern", "gather", "I go to Tern.")
	t.same(_wait(s, 5.0), [], "an island that the player does not want")
	var tank := s.add_unit("tank", 0, 400.0, 400.0, 0.0)
	s.order([tank], {"t": "move", "x": s.island("tern").x, "z": s.island("tern").z})
	var said := _wait(s, 1.0)
	t.check(said.size() == 1 and said[0].text.begins_with("She also wants Tern"), "his tank goes there: %s" % [said])
	s.island("anvil").owner = 0
	_order(s, "anvil", "gather", "I go to Anvil.")
	s.leaders[0].goal = "maren"
	t.same(_wait(s, 60.0), [], "she changed her plan while the radio was busy")
	_order(s, "anvil", "attack", "We attack Anvil.")
	said = _wait(s, 1.0)
	t.check(said.size() == 1 and said[0].text.begins_with("She attacks Anvil now"), str(said))
	_order(s, "anvil", "idle", "We must leave Anvil. They are too strong.")
	said = _wait(s, 60.0)
	t.check(said.size() == 1 and said[0].text.begins_with("She gives up the attack on Anvil"), str(said))
	_order(s, "maren", "attack", "We attack Maren.")
	t.same(_wait(s, 5.0), [], "a fight between her and others")


func test_rival_speaks_at_moments() -> void:
	for who in Rival.CHARACTERS:
		var s := _war(who)
		Setup.raid(s)
		Combat.kill(s, s.ent(s.raid))
		t.same(_wait(s, 3.0), [], "first the news of the game")
		var said := _wait(s, 10.0)
		t.check(said.size() == 1 and said[0].text == Rival.LINES.fight[who] and said[0].who == Rival.NAME and said[0].kind == Rival.SPEAKS, "the first boat: %s" % [said])
		s.emit("capture", {"island": "maren", "side": 0, "old": -1})
		t.same(_wait(s, 60.0), [], "an island of nobody")
		s.island("maren").owner = 0
		s.emit("capture", {"island": "maren", "side": 0, "old": 1})
		said = _wait(s, 10.0)
		t.check(said.size() == 1 and said[0].text == Rival.LINES.taken[who].format({"isle": "Maren"}), str(said))
		s.t = Rival.HALF - 3.0
		said = _wait(s, 20.0)
		t.check(said.size() == 1 and "14" in said[0].text, "the clock: %s" % [said])
		s.t = 1000.0
		var pack := []
		for i in 6:
			pack.append(s.add_unit("tank", 1, 2000.0 + i * 10.0, 800.0, 0.0))
		s.order(pack, {"t": "attack", "target": s.carrier(0).id})
		t.same(_wait(s, 20.0), [], "the hunt begins")
		for u: Ent in pack.slice(0, 5):
			Combat.kill(s, u)
		said = _wait(s, 10.0)
		t.check(said.size() == 1 and said[0].text == Rival.LINES.hunt[who], "the hunt failed: %s" % [said])
		s.last_battle = true
		said = _wait(s, 60.0)
		t.check(said.size() == 1 and said[0].text == Rival.LINES.last[who], str(said))
		for win: bool in [true, false]:
			s.over = {"win": win, "t": s.t}
			t.same(Rival.end_words(s), Rival.END[who][win], "her last words")


func test_rival_has_a_limit() -> void:
	var s := _war()
	s.island("lantern").owner = 0
	var said := []
	for i in 40:
		var at := s.islands[i % 12]
		if at.id != "kettle":
			at.owner = 0
		_order(s, at.id, "attack", "We attack %s." % at.name)
		_order(s, at.id, "gather", "I go to %s." % at.name)
		_moment_all(s)
		said.append_array(_wait(s, 11.0))
	t.check(said.size() > 5, "%d messages" % said.size())
	for i in range(1, said.size()):
		t.check(said[i].t - said[i - 1].t >= Rival.GAP, "%s after %.0f s" % [said[i].text, said[i].t - said[i - 1].t])
	for e: Dictionary in said:
		t.check(e.kind not in ["danger", "warn"], "never red")


func _moment_all(s: Sim) -> void:
	for what: String in Rival.MOMENTS:
		Rival._moment(s, what, "maren")


## The text of all characters: each one has all words, and none is too long for a message.
func test_rival_words() -> void:
	var out: Array[String] = []
	for who in Rival.CHARACTERS:
		t.check(Rival.ABOUT.has(who) and Rival.END.has(who), who)
		for what: String in Rival.LINES:
			out.append(Rival.LINES[what][who].format({"isle": "Saltmarsh", "n": 14}))
		for what: String in Rival.HEARD:
			for words: String in Rival.WORDS["look" if what == "race" else what][who]:
				out.append(Rival.HEARD[what].format({"isle": "Saltmarsh", "words": words.format({"n": 12})}))
	for text in out:
		t.check(text.length() <= 130 and "{" not in text, "%d letters: %s" % [text.length(), text])
	t.same(Rival.MOMENTS.keys().size(), Rival.LINES.size(), "each moment has words")
	var seen := {}
	for i in 60:
		var s: Sim = Sim.new("")
		s._sky = i * 77 + 1
		seen[Rival.character(s)] = seen.get(Rival.character(s), 0) + 1
	t.check(seen.size() == 3 and seen.values().min() >= 8, "all three come: %s" % seen)


## The same war with her and without her.
func test_rival_changes_nothing() -> void:
	var a := Sim.new("hard", 21, true)
	var b := Sim.new("hard", 21, true)
	Rival.all_ears = true
	var said := 0
	for i in 3000:
		a.step()
		said += _said(a).size()
	Rival.all_ears = false
	for i in 3000:
		b.rival = {"last": INF, "did": {}, "wait": [], "hunt": []} # she never finds a time to speak
		b.step()
		b.events.clear()
	t.check(said > 0, "she spoke %d times" % said)
	t.same(a._dice, b._dice, "the random numbers")
	t.same(a.units.map(func(u: Ent) -> Array: return [u.id, u.x, u.z, u.hp]), b.units.map(func(u: Ent) -> Array: return [u.id, u.x, u.z, u.hp]), "all units")


func test_rival_in_a_save() -> void:
	var s := _war()
	s.island("anvil").owner = 0
	_order(s, "anvil", "attack", "We attack Anvil.")
	_wait(s, 1.0)
	s.emit("capture", {"island": "anvil", "side": 0, "old": 1})
	s.events.clear()
	var back := Save.unpack(JSON.parse_string(JSON.stringify(Save.pack(s))))
	t.same(back.rival, s.rival, "what she said and what waits")
	t.same(Rival.character(back), Rival.character(s), "the same person")
	t.check(_wait(back, 60.0).size() == 1, "she goes on")
	s.rival = {} # a war from before 0.10, late in the war
	s.t = Rival.HALF + 60.0
	s.story.clear()
	back = Save.unpack(Save.pack(s))
	t.same(_wait(back, 30.0), [], "no old news")
	t.check(Rival.character(back) in Rival.CHARACTERS, "it has a commander too")
