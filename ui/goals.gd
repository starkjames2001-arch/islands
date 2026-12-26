class_name UiGoals
extends RefCounted
## The one goal line. It leads a new player through the first islands, and then names the next large aim of the war.
## A step is done when the war shows it, so a loaded game finds its place again.

## text: one sentence with the key. why: the reason, one short sentence. isle: an island to point at. slot: a place of the ship, with a mark
## on the way to it. done: a test on the war. In place of text, when the player is there: near (at the place), panel (its panel is open),
## or the name of a station. wait: this step stands aside until the test is false, and the goals go on without it. It comes one time, for MOST seconds.
var steps: Array[Dictionary] = []
var now := 0 ## the step of the main line. The one on the screen is `id`: a step that stood aside comes before it
var id := ""
var text := ""
var why := ""
var isle := ""
var slot := ""
var _later: Array[Dictionary] = [] ## steps that stand aside
var _began := {} ## id of such a step -> time when it came on the screen
var _new := true

const MOST := 180.0
const AIM := "War: take Kettle, then sink the enemy carrier"


func _init() -> void:
	var room: String = RefitRules.SLOTS.port_room.name
	var small := room.to_lower()
	var fits := RefitRules.ITEMS.values().filter(func(d: Dictionary) -> bool: return "room" in d.fits).map(func(d: Dictionary) -> String: return d.name.to_lower())
	var any := "%s or %s" % [", ".join(fits.slice(0, -1)), fits[-1]]
	steps = [
		{"id": "room", "text": "Press {to_ship} to clear the %s" % small, "bridge": "Walk to the %s. Follow the orange mark" % small, "ship": "Click %s, then click Clear the scrap" % room,
			"why": "Your ship is a wreck. You need free places to build", "slot": "port_room",
			"done": func(u: Ui) -> bool: return _skip(u) or u.view.get("slot_near", "") == "port_room" or _state(u, "port_room") != "junk" or _job(u, "port_room")},
		{"id": "clear", "text": "Press {to_ship} to clear the %s" % small, "bridge": "Go to the %s and clear the scrap" % small, "near": "Press {use}, then clear the scrap", "panel": "Click Clear the scrap", "ship": "Click %s, then click Clear the scrap" % room,
			"why": "Your engineers do the work alone. The scrap gives %d Steel" % RefitRules.CLEAR.steel, "slot": "port_room",
			"done": func(u: Ui) -> bool: return _skip(u) or _state(u, "port_room") != "junk" or _job(u, "port_room")},
		{"id": "first", "text": "The %s is free. Press {to_ship} and choose what to build" % small, "bridge": "The %s is free. Go there, or press {to_ship}, and build" % small, "near": "Press {use} and choose: %s" % any, "panel": "Choose one: %s" % any, "ship": "Click %s and choose: %s" % [room, any],
			"why": "Sick bay: hurt people heal. Workshop: faster work. Bunks: 4 more people", "slot": "port_room",
			"done": func(u: Ui) -> bool: return _skip(u) or _state(u, "port_room") not in ["junk", "empty"],
			"wait": func(u: Ui) -> bool: return _state(u, "port_room") != "empty" or u.me().steel < RefitRules.ITEMS.sick_bay.steel},
		{"id": "helm", "text": "Go to the helm: press {to_helm}", "why": "Islands give you goods. Cinder is near, and it has no guns",
			"done": func(u: Ui) -> bool: return u.used.has("helm") or _own(u, "cinder")},
		{"id": "sail", "text": "At the helm (key {to_helm}), look at Cinder and press {autopilot}", "helm": "Look at Cinder and press {autopilot} to sail there", "why": "Cinder has no guns. It is a good first island", "isle": "cinder",
			"done": func(u: Ui) -> bool: return _near(u, "cinder", 230) or _own(u, "cinder")},
		{"id": "map", "text": "Open the map: press {to_map}", "why": "On the map you give orders to tanks, boats and planes",
			"done": func(u: Ui) -> bool: return u.mode == "map" or _own(u, "cinder")},
		{"id": "cinder", "text": "Open the map (key {to_map}) and send tanks to Cinder", "map": "Click Cinder, then click Send tanks", "why": "Tanks can swim. They take the island, and Cinder has Fuel", "isle": "cinder",
			"done": func(u: Ui) -> bool: return _own(u, "cinder")},
		{"id": "pump", "text": "Build a supply depot on Cinder, on the map (key {to_map})", "map": "Click Cinder and build a supply depot", "why": "Then the island works for you, and its boat brings Fuel to your ship", "isle": "cinder",
			"done": func(u: Ui) -> bool: return _pump(u, "cinder")},
		{"id": "supplies", "text": "Press {supplies} to see the Supplies list", "why": "It shows where Steel, Manpower and Fuel come from, and where they go",
			"done": func(u: Ui) -> bool: return u.used.has("supplies") or _own(u, "foundry")},
		{"id": "wreck", "text": "A wreck at sea gives Steel. Find it on the map (key {to_map})", "map": "Right click the wreck. Your ship sails there and takes the Steel", "why": "The ship stops next to it for %d seconds. Then the Steel is on board" % SalvageRules.TIME,
			"done": func(u: Ui) -> bool: return u.refit() == null or u.refit().found > 0 or _own(u, "foundry"),
			"wait": func(u: Ui) -> bool: return u.wrecks().is_empty()},
		{"id": "next", "text": "Build one more thing on your ship: press {to_ship}", "ship": "Click a free place and choose what to build", "why": "An empty place does nothing. More guns, plates or a better radar: you choose",
			"done": func(u: Ui) -> bool: return _own(u, "foundry") or u.refit() == null or _built(u) >= 2},
		{"id": "mark", "text": "Choose what your ship is for: upgrade one thing (press {to_ship})", "bridge": "Choose what your ship is for: go to the %s, or press {to_ship}", "near": "Press {use} and choose one upgrade", "panel": "Choose one of the two upgrades", "ship": "Click %s and choose one upgrade",
			"why": "%d upgrades of one colour give your ship a strong ability" % RefitRules.ROLE_AT,
			"done": func(u: Ui) -> bool: return u.refit() == null or RefitRules.marks(u.sim) > 0,
			"wait": func(u: Ui) -> bool: return _built(u) < 3 or best_mark(u) == ""},
		{"id": "train", "text": "Build 2 more tanks in the hangar: press {to_hangar}", "hangar": "Click Tank to build 2 more tanks", "why": "Foundry has a gun tower. A larger group wins the fight",
			"done": func(u: Ui) -> bool: return u.me().built >= 2 or u.sim.count(0, "tank") >= 5 or _own(u, "foundry")},
		{"id": "scout", "text": "Open the map (key {to_map}) and scout Foundry", "map": "Click Foundry, then click Scout it", "why": "The scout plane shows you the guns before your tanks go", "isle": "foundry",
			"done": func(u: Ui) -> bool: return u.sim.island("foundry").known != null or _own(u, "foundry")},
		{"id": "foundry", "text": "Take Foundry", "map": "Take Foundry: click it, then click Send tanks", "why": "Steel there unlocks the heavy gun and missiles", "isle": "foundry",
			"done": func(u: Ui) -> bool: return _own(u, "foundry")},
		{"id": "pump2", "text": "Build a supply depot on Foundry", "why": "Its boat brings Steel. Steel builds units, buildings and your ship", "isle": "foundry",
			"done": func(u: Ui) -> bool: return _pump(u, "foundry")},
		{"id": "farm", "text": "Take Saltmarsh and build a supply depot", "why": "People join you there: more Manpower for tanks and planes", "isle": "saltmarsh",
			"done": func(u: Ui) -> bool: return _own(u, "saltmarsh") and _pump(u, "saltmarsh")},
		{"id": "six", "text": "Hold 6 islands", "why": "Kettle has many guns. More islands give you the goods for a strong attack",
			"done": func(u: Ui) -> bool: return _held(u) >= 6 or _own(u, "kettle")},
		{"id": "kettle", "text": "Take Kettle", "why": "It powers the shield of the enemy carrier. Without it the shield is down", "isle": "kettle",
			"done": func(u: Ui) -> bool: return _own(u, "kettle") or not u.sim.shielded(u.sim.sides[1].carrier)},
		{"id": "sink", "text": "Sink the enemy carrier", "why": "Its shield is down. When it sinks, you win the war",
			"done": func(_u: Ui) -> bool: return false},
	]


func reset() -> void:
	now = 0
	_later.clear()
	_began.clear()
	_new = true
	id = ""
	text = ""
	why = ""
	isle = ""
	slot = ""


func update(u: Ui) -> void:
	if _new: # a loaded war with a supply depot: the player knows the list
		_new = false
		if u.sim.buildings.any(func(b: Ent) -> bool: return b.side == 0 and b.type == "pump"):
			u.used["supplies"] = true
	for i in range(now, steps.size()):
		now = i
		if steps[i].done.call(u):
			continue
		if not steps[i].has("wait"):
			break
		if steps[i] not in _later:
			_later.append(steps[i])
	var s := steps[now]
	for one: Dictionary in _later.duplicate():
		if one.done.call(u) or u.sim.t - _began.get(one.id, u.sim.t) > MOST:
			_later.erase(one)
		elif s == steps[now] and not one.wait.call(u):
			s = one
			_began.get_or_add(one.id, u.sim.t)
	why = s.why
	isle = s.get("isle", "")
	slot = s.get("slot", best_mark(u) if s.id == "mark" else "")
	var say := words(s, u, slot)
	text = Keys.fill(say % (RefitRules.SLOTS[slot].name if u.mode == "ship" else RefitRules.SLOTS[slot].name.to_lower()) if "%s" in say else say)
	if s.id == "six":
		text += ". You have %d" % _held(u)
	if s.id != id and id != "" and u.sim.t > 1:
		u.sound.emit("ready")
	id = s.id


## The words that fit to the place where the player is now.
static func words(s: Dictionary, u: Ui, at := "") -> String:
	if s.has("panel") and u.build != null and u.build.slot == at:
		return s.panel
	if s.has("near") and u.mode == "bridge" and u.view.get("slot_near", "") == at:
		return s.near
	return s.get(u.mode, s.text)


## No lessons about the ship: a war without shipbuilding, or one that goes on already
func _skip(u: Ui) -> bool:
	return u.refit() == null or _own(u, "cinder")


func _state(u: Ui, one: String) -> String:
	return u.refit().slots[one].state


func _job(u: Ui, one: String) -> bool:
	return not UiPlace.job(u.refit(), one).is_empty()


## A place whose thing can get an upgrade now, or "". The same one as before, as long as it is right.
func best_mark(u: Ui) -> String:
	if u.refit() == null or u.me().steel < RefitRules.MARK.steel and not _began.has("mark"):
		return ""
	var fits := func(at: String) -> bool:
		return u.refit().slots[at].state == "ok" and not _job(u, at) and not UiPlace.branches(u.refit().slots[at].item).is_empty()
	if slot != "" and fits.call(slot):
		return slot
	for at: String in u.refit().slots:
		if fits.call(at):
			return at
	return ""


## What the player built himself, also what is under construction
func _built(u: Ui) -> int:
	var n := 0
	for at: String in u.refit().slots:
		var one: Dictionary = u.refit().slots[at]
		n += int(one.item != "" and one.item != RefitRules.SLOTS[at].start[1])
	return n


func _own(u: Ui, one: String) -> bool:
	return u.sim.island(one).owner == 0


func _near(u: Ui, one: String, d: float) -> bool:
	var i: Object = u.sim.island(one)
	var c := u.carrier()
	return Rules.dist(c.x, c.z, i.x, i.z) < d


func _pump(u: Ui, one: String) -> bool:
	for b: Ent in u.sim.buildings:
		if b.island == one and b.type == "pump" and b.side == 0:
			return true
	return false


func _held(u: Ui) -> int:
	var n := 0
	for i in u.sim.islands:
		if i.owner == 0:
			n += 1
	return n
