class_name UiGoals
extends RefCounted
## The one goal line. It leads a new player through the first islands, and then names the next large aim of the war.
## A step is done when the war shows it, so a loaded game finds its place again.

## text: one sentence with the key. why: the reason, one short sentence. isle: an island to point at. slot: a place of the ship, with a mark
## on the way to it. done: a test on the war. In place of text, when the player is there: near (at the place), panel (its panel is open),
## or the name of a station. wait: this step stands aside until the test is false, and the goals go on without it. It comes one time.
## most: after so many seconds on the screen the goals go on without it (a step with wait: MOST).
## fresh: while this test is true, that time does not count. So the first work on the ship comes back after a player has taken Cinder first.
## The words can change: a lost island, tanks on their way, the autopilot, an enemy who stops the work. See _tell().
var steps: Array[Dictionary] = []
var now := 0 ## the step of the main line. The one on the screen is `id`: a step that stood aside comes before it
var id := ""
var text := ""
var why := ""
var next := UiNext.new() ## the next island, and the goals that come back
var isle := ""
var slot := ""
var advice := true ## false: only the main line, for tests
var foe: Ent = null ## the enemy carrier in the last battle: the views show the way to it
var _later: Array[Dictionary] = [] ## steps that stand aside
var _began := {} ## id of a step -> time when it came on the screen
var _new := true
var _fight_t := -INF ## the last moment with a fight for an island

const MOST := 180.0
const CALM := 15.0 ## seconds after a fight
const COUNT := 300.0 ## the last seconds of the shield stand in the goal
const LESSONS := ["cinder", "foundry", "saltmarsh"]
const AIM := "War: take Kettle, then sink the enemy carrier"


func _init() -> void:
	var room: String = RefitRules.SLOTS.port_room.name
	var small := room.to_lower()
	var fits := RefitRules.ITEMS.values().filter(func(d: Dictionary) -> bool: return "room" in d.fits).map(func(d: Dictionary) -> String: return d.name.to_lower())
	var any := "%s or %s" % [", ".join(fits.slice(0, -1)), fits[-1]]
	steps = [
		{"id": "raid", "text": "An enemy gunboat comes. Press {to_weapons} and fire", "weapons": "Turn to the enemy gunboat and hold the click to fire", "why": "It shoots at your ship. Your deck gun shoots farther", "most": MOST,
			"done": func(u: Ui) -> bool: return not _raid(u)},
		{"id": "room", "text": "Press {to_ship} to clear the %s" % small, "bridge": "Walk to the %s. Follow the orange mark" % small, "ship": "Click %s, then click Clear the scrap" % room,
			"why": "Your ship needs repair, and free places for new things", "slot": "port_room",
			"done": func(u: Ui) -> bool: return _skip(u) or u.view.get("slot_near", "") == "port_room" or _state(u, "port_room") != "junk" or _job(u, "port_room"),
			"wait": _aside, "fresh": func(u: Ui) -> bool: return not _own(u, "cinder")},
		{"id": "clear", "text": "Press {to_ship} to clear the %s" % small, "bridge": "Go to the %s and clear the scrap" % small, "near": "Press {use}, then clear the scrap", "panel": "Click Clear the scrap", "ship": "Click %s, then click Clear the scrap" % room,
			"why": "Your engineers do the work alone. The scrap gives %d Steel" % RefitRules.CLEAR.steel, "slot": "port_room",
			"done": func(u: Ui) -> bool: return _skip(u) or _state(u, "port_room") != "junk" or _job(u, "port_room"),
			"wait": _aside, "fresh": func(u: Ui) -> bool: return not _own(u, "cinder")},
		{"id": "first", "text": "The %s is free. Press {to_ship} and choose what to build" % small, "bridge": "The %s is free. Go there, or press {to_ship}, and build" % small, "near": "Press {use} and choose: %s" % any, "panel": "Choose one: %s" % any, "ship": "Click %s and choose: %s" % [room, any],
			"why": "Sick bay: hurt people heal. Workshop: faster work. Bunks: 4 more people", "slot": "port_room",
			"done": func(u: Ui) -> bool: return _skip(u) or _state(u, "port_room") not in ["junk", "empty"],
			"wait": func(u: Ui) -> bool: return _aside(u) or _state(u, "port_room") != "empty" or u.me().steel < RefitRules.ITEMS.sick_bay.steel},
		{"id": "helm", "text": "Go to the helm: press {to_helm}", "why": "Islands give you goods. Cinder is near, and it has no guns",
			"done": func(u: Ui) -> bool: return u.used.has("helm") or _own(u, "cinder")},
		{"id": "sail", "text": "At the helm (key {to_helm}), look at Cinder and press {autopilot}", "helm": "Look at Cinder and press {autopilot} to sail there", "why": "Cinder has no guns. It is a good first island", "isle": "cinder",
			"done": func(u: Ui) -> bool: return _near(u, "cinder", 230) or _own(u, "cinder")},
		{"id": "map", "text": "Open the map: press {to_map}", "why": "On the map you give orders to tanks, boats and planes",
			"done": func(u: Ui) -> bool: return u.mode == "map" or _own(u, "cinder")},
		{"id": "cinder", "text": "Open the map (key {to_map}) and send tanks to Cinder", "map": "Click Cinder, then click Send", "why": "Tanks can swim. They take the island, and Cinder has Fuel", "isle": "cinder",
			"done": func(u: Ui) -> bool: return _own(u, "cinder")},
		{"id": "pump", "text": "Build a supply depot on Cinder, on the map (key {to_map})", "map": "Click Cinder and build a supply depot", "why": "Then the island works for you, and its boat brings Fuel to your ship", "isle": "cinder",
			"done": func(u: Ui) -> bool: return _pump(u, "cinder")},
		{"id": "supplies", "text": "Press {supplies} to see the Supplies list", "why": "It shows where Steel, Manpower and Fuel come from, and where they go",
			"done": func(u: Ui) -> bool: return u.used.has("supplies") or _own(u, "foundry")},
		{"id": "wreck", "text": "A wreck at sea gives Steel. Find it on the map (key {to_map})", "map": "Right click the wreck. Your ship sails there and takes the Steel", "why": "The ship stops next to it for %d seconds. Then the Steel is on board" % SalvageRules.TIME,
			"done": func(u: Ui) -> bool: return u.refit() == null or u.refit().found > 0 or _own(u, "foundry"),
			"wait": func(u: Ui) -> bool: return u.wrecks().is_empty()},
		{"id": "mark", "text": "Choose what your ship is for: upgrade one thing (press {to_ship})", "bridge": "Choose what your ship is for: go to the %s, or press {to_ship}", "near": "Press {use} and choose one upgrade", "panel": "Choose one of the two upgrades", "ship": "Click %s and choose one upgrade",
			"why": "%d upgrades of one colour give your ship half of a strong ability, %d all of it" % [RefitRules.ROLE_HALF, RefitRules.ROLE_AT],
			"again": "ship", # after its time it still stands in this station
			"done": func(u: Ui) -> bool: return u.refit() == null or RefitRules.marks(u.sim) > 0,
			"wait": func(u: Ui) -> bool: return _built(u) < 3 or best_mark(u) == ""},
		{"id": "train", "text": "Build 2 more tanks in the hangar: press {to_hangar}", "hangar": "On the card Tank, click Build: you need 2 more tanks", "why": "Foundry has a gun tower. A larger group wins the fight",
			"done": func(u: Ui) -> bool: return u.me().built >= 2 or u.sim.count(0, "tank") >= 5 or _own(u, "foundry")},
		{"id": "scout", "text": "Open the map (key {to_map}) and scout Foundry", "map": "Click Foundry, then click Scout it", "why": "The scout plane shows you the guns before your tanks go", "isle": "foundry",
			"done": func(u: Ui) -> bool: return u.sim.island("foundry").known != null or _own(u, "foundry")},
		{"id": "drive", "text": "Your tanks reach Foundry. Drive one yourself: press {to_vehicles}", "vehicles": "Drive with {forward}, {left}, {back}, {right}. Aim with the mouse, click to fire", "why": "If you like: the tanks also fight alone", "most": 45.0,
			"done": func(u: Ui) -> bool: return _own(u, "foundry") or u.used.has("tank"),
			"wait": func(u: Ui) -> bool: return not _tank_at(u, "foundry", 230.0)},
		{"id": "foundry", "text": "Take Foundry", "map": "Take Foundry: click it, then click Send", "why": "Steel there unlocks the heavy gun and missiles", "isle": "foundry",
			"done": func(u: Ui) -> bool: return _own(u, "foundry")},
		{"id": "pump2", "text": "Build a supply depot on Foundry", "why": "Its boat brings Steel. Steel builds units, buildings and your ship", "isle": "foundry", "most": 300.0,
			"done": func(u: Ui) -> bool: return _pump(u, "foundry")},
		{"id": "tower", "text": "The enemy will come back. Build a gun tower on Foundry", "map": "Click Foundry and build a gun tower. The enemy will come back", "why": "A gun tower holds the island while your tanks are away", "isle": "foundry", "most": MOST,
			"done": func(u: Ui) -> bool: return _gun(u, "foundry") or not _own(u, "foundry") and _long(steps[_at("pump2")], u)},
		{"id": "next", "text": "Build one more thing on your ship: press {to_ship}", "ship": "Click a free place and choose what to build", "why": "Steel from Foundry unlocks the heavy gun and missiles. You choose", "most": 240.0,
			"done": func(u: Ui) -> bool: return u.refit() == null or _built(u) >= 2},
		{"id": "farm", "text": "Take Saltmarsh and build a supply depot", "why": "People join you there: more Manpower for tanks and planes", "isle": "saltmarsh",
			"done": func(u: Ui) -> bool: return _own(u, "saltmarsh") and _pump(u, "saltmarsh")},
		{"id": "six", "text": "Hold 6 islands", "why": "Kettle has many guns. More islands give you the goods for a strong attack",
			"done": func(u: Ui) -> bool: return UiNext.held(u) >= 6 or _own(u, "kettle")},
		{"id": "kettle", "text": "Take Kettle", "why": "It powers the shield of the enemy carrier. Without it the shield is down", "isle": "kettle",
			"done": func(u: Ui) -> bool: return _own(u, "kettle") or not u.sim.shielded(u.sim.sides[1].carrier)},
		{"id": "sink", "text": "Sink the enemy carrier", "why": "Its shield is down. When it sinks, you win the war",
			"done": func(_u: Ui) -> bool: return false},
	]


func reset() -> void:
	now = 0
	_later.clear()
	_began = {}
	_new = true
	_fight_t = -INF
	next.reset()
	id = ""
	text = ""
	why = ""
	isle = ""
	slot = ""
	foe = null


func update(u: Ui) -> void:
	foe = null
	if _new:
		_new = false
		_remember(u)
	_drives(u)
	for one in steps:
		if one.has("fresh") and not one.done.call(u) and (one.fresh.call(u) or one.wait.call(u)):
			_began.erase(one.id)
	var open: bool = not u.sim.shielded(u.sim.sides[1].carrier)
	if open: # the last battle does not wait for the lessons
		now = _at("sink")
		_later.clear()
	elif steps[now].id == "sink": # Kettle is lost again
		now = _at("kettle")
	for i in range(now, steps.size()):
		now = i
		if steps[i].done.call(u) or not steps[i].has("wait") and _long(steps[i], u):
			continue
		if not steps[i].has("wait"):
			break
		if steps[i] not in _later:
			_later.append(steps[i])
	var s := steps[now]
	for one: Dictionary in _later.duplicate():
		if one.done.call(u) or _long(one, u) and not one.has("again"):
			_later.erase(one)
		elif _long(one, u) and u.mode != one.again:
			continue
		elif s == steps[now] and not one.wait.call(u):
			s = one
	var more := next.step(u, s)
	if not more.is_empty():
		s = more
	var help := u.swim.goal() if u.swim != null else {}
	if s.id == "sink" and u.sim is Sim: # its rounds are more urgent than people in the water
		s = _round(s, u)
	elif s.id != "raid" and not help.is_empty(): # people in the water, the first time in this war
		s = help
	elif advice and s == steps[now] and not fight(u):
		s = UiAdvice.look(self, s, u)
	_began.get_or_add(s.id, u.sim.t)
	why = s.why
	isle = s.get("isle", "")
	slot = s.get("slot", best_mark(u) if s.id == "mark" else "")
	text = Keys.fill(_tell(s, u))
	why = Keys.fill(why)
	var left := WarLog.left(u.sim) if u.sim is Sim else -1.0
	if left > 0.0 and left <= COUNT:
		text += ". Its shield fails in %s" % UiKit.clock(left) if s.id == "kettle" else ". Enemy shield fails in %s" % UiKit.clock(left)
	if s.id != id and id != "" and u.sim.t > 1:
		u.sound.emit("ready")
	id = s.id
	if u.sim is Sim: # for the save
		u.sim.notes = {"step": steps[now].id, "later": _later.map(func(q: Dictionary) -> String: return q.id), "began": _began, "used": u.used, "next": next.d}


## A loaded war: the step from the save. A war from before 0.9 has none: then the islands that were taken show the place.
func _remember(u: Ui) -> void:
	var notes = u.sim.get("notes")
	if notes is Dictionary and notes.has("step"):
		now = maxi(0, _at(notes.step))
		for one: Dictionary in steps:
			if one.id in notes.get("later", []):
				_later.append(one)
		_began = notes.get("began", {})
		next.d.merge(notes.get("next", {}), true)
		u.used.merge(notes.get("used", {}))
		return
	if u.sim.buildings.any(func(b: Ent) -> bool: return b.side == 0 and b.type == "pump"): # the player knows the list
		u.used["supplies"] = true
	for i in LESSONS.size():
		if _own(u, LESSONS[i]) or lost(u, LESSONS[i]):
			now = _at(["pump", "pump2", "farm"][i])
	if UiNext.held(u) >= 4:
		now = _at("six")


func _at(step: String) -> int:
	return steps.find_custom(func(q: Dictionary) -> bool: return q.id == step)


## This step was on the screen long enough.
func _long(s: Dictionary, u: Ui) -> bool:
	return (s.has("most") or s.has("wait")) and u.sim.t - _began.get(s.id, u.sim.t) > s.get("most", MOST)


## The last battle in its rounds (TorpedoRules). In a pause the line gives both sides of the choice. The place of the enemy is always in it.
func _round(s: Dictionary, u: Ui) -> Dictionary:
	var duel: Dictionary = u.sim.duel
	foe = u.sim.carrier(1)
	var way := way_to(u.carrier(), foe)
	var hull := ceili(100.0 * foe.hp / foe.hp_max)
	var wait := UiKit.clock(maxf(0.0, duel.until - u.sim.t))
	if duel.away and duel.get("kind", "") == "runs":
		var n := TorpedoRules.near(u.sim, duel.x, duel.z).size()
		return {"id": "follow%d" % duel.round, "text": "Follow it, %s: %d%% hull, %s there. Or repair: it is back in %s with %d%%" % [way, hull, "%d guns" % n if n != 1 else "1 gun", wait, maxi(hull, ceili(100.0 * duel.back / foe.hp_max))],
			"why": Keys.fill("To repair, sail away from it and give power to Repair ({to_engine}). Missiles and torpedoes load too"), "isle": duel.isle}
	if duel.away and duel.get("kind", "") == "waits":
		return {"id": "breath%d" % duel.round, "text": "Repair now: the enemy carrier comes in %s with %d%% hull. It is %s" % [wait, hull, way],
			"why": Keys.fill("It sails away now. Give power to Repair ({to_engine}). If you shoot at it, it fights")}
	var now_round: int = duel.get("round", 1)
	if duel.get("start", -1.0) < 0.0:
		return {"id": "sink", "text": "%s: %s" % [s.text, way], "why": s.why}
	if now_round >= TorpedoRules.LAST_ROUND:
		return {"id": "sink3", "text": "Last round: sink the enemy carrier, %s" % way, "why": "Nobody runs away now. One of the two ships sinks"}
	return {"id": "sink%d" % now_round, "text": "Round %d of %d: sink the enemy carrier, %s" % [now_round, TorpedoRules.LAST_ROUND, way],
		"why": "At %d%% hull it runs away to repair. Is your hull under %d%%? Sail away, and it lets you go" % [roundi(TorpedoRules.BREAKS[now_round - 1] * 100.0), roundi(TorpedoRules.WEAK * 100.0)]}


## "620 m NE": like the compass of the weapons.
static func way_to(from: Ent, to: Ent) -> String:
	var side := roundi(fposmod(rad_to_deg(from.bearing(to)) + 90.0, 360.0) / 45.0) % 8
	return "%d m %s" % [roundi(from.dist_to(to) / 10.0) * 10, ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][side]]


## The words for what the war shows now. It can also change `isle` and `why`.
func _tell(s: Dictionary, u: Ui) -> String:
	if s.id == "sail" and u.view.get("autopilot", "") == u.sim.island(isle).name:
		return "Your ship sails to %s. Wait, or look around" % u.sim.island(isle).name
	if s.id == "drive" and u.mode == "vehicles":
		var unit = u.view.get("driven")
		if unit == null or unit.type != "tank":
			return "Press {next} until you drive a tank"
	var more := ""
	if s.id == "six":
		isle = next.isle(u)
		more = ". You have %d of 6 islands" % UiNext.held(u)
	if isle == "" or s.id in ["sail", "fuel", "front"] or foe != null or s.has("do"):
		return _words(s, u) + more
	var at: Object = u.sim.island(isle)
	if at.owner != 0:
		var way := UiIntel.going(u, isle)
		if way.any(func(one: Ent) -> bool: return not one.aboard and Rules.dist(one.x, one.z, at.x, at.z) < at.r):
			return "Your tanks are on %s. Wait until it is yours" % at.name + more
		if not way.is_empty():
			return ("Your tanks swim to %s" if u.mode == "map" else "Your tanks swim to %s. You see them on the map (key {to_map})") % at.name + more
		if tanks(u).is_empty():
			why = "Only tanks and soldiers can take %s" % at.name
			return ("On the card Tank, click Build" if u.mode == "hangar" else "You have no tanks. Build some in the hangar: press {to_hangar}") + more
		if s.id not in ["cinder", "scout"] or lost(u, isle):
			return UiNext.take(u, at, s.id == "six") + more
		if at.owner == 1 and at.known == 1:
			why = "The enemy holds it now. Send all your tanks"
	elif s.id in ["pump", "pump2", "farm", "tower"]:
		var foe: Ent = u.sim.besieger(at, 0) if u.sim is Sim else null
		if foe != null:
			why = "Nobody can build while enemies are near"
			return "An enemy %s is near %s. Send your %s" % [foe.spec.low_name, at.name, "gunboat" if foe.type == "gunboat" else "tanks"]
		if s.id == "farm":
			return "Build a supply depot on %s" % at.name
	return _words(s, u) + more


func _words(s: Dictionary, u: Ui) -> String:
	var say := words(s, u, slot)
	if "%s" not in say:
		return say
	var name: String = RefitRules.SLOTS[slot].name
	return say % (name if u.mode == "ship" else name.to_lower())


## The words that fit to the place where the player is now.
static func words(s: Dictionary, u: Ui, at := "") -> String:
	if s.has("panel") and u.build != null and u.build.slot == at:
		return s.panel
	if s.has("near") and u.mode == "bridge" and u.view.get("slot_near", "") == at:
		return s.near
	return s.get(u.mode, s.text)


## No lessons about the ship: a war without shipbuilding
func _skip(u: Ui) -> bool:
	return u.refit() == null


## The work on the ship waits: Cinder needs its depot first, or there is a fight.
func _aside(u: Ui) -> bool:
	return lost(u, "cinder") or _own(u, "cinder") and not _pump(u, "cinder") or fight(u)


## One of these steps stands aside now.
func waits(ids: Array) -> bool:
	return _later.any(func(q: Dictionary) -> bool: return q.id in ids)


## Tanks of one side are on an island of the other side, or were there some seconds ago: the goals do not blink.
func fight(u: Ui) -> bool:
	if _fights(u):
		_fight_t = u.sim.t
	return u.sim.t - _fight_t < CALM and u.sim.t >= _fight_t


func _fights(u: Ui) -> bool:
	var out := tanks(u).filter(func(one: Ent) -> bool: return not one.aboard)
	for i: Object in u.sim.islands:
		if i.owner == 0:
			if u.sim is Sim and u.sim.besieger(i, 0) != null:
				return true
		elif out.any(func(one: Ent) -> bool: return Rules.dist(one.x, one.z, i.x, i.z) < i.r + 30.0):
			return true
	return false


func _state(u: Ui, one: String) -> String:
	return u.refit().slots[one].state


func _job(u: Ui, one: String) -> bool:
	return not UiPlace.job(u.refit(), one).is_empty()


## A place whose thing has no upgrade and can get one now, or "". The same one as before, as long as it is right.
func best_mark(u: Ui) -> String:
	if u.refit() == null or u.me().steel < RefitRules.MARK.steel and not _began.has("mark"):
		return ""
	var fits := func(at: String) -> bool:
		return u.refit().slots[at].state == "ok" and u.refit().slots[at].get("mark", "") == "" and not _job(u, at) and not UiPlace.branches(u.refit().slots[at].item).is_empty()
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


## The gunboat of the first minute still comes.
func _raid(u: Ui) -> bool:
	var boat = u.sim.get("raid")
	return boat is int and boat > 0 and u.sim.by_id.has(boat)


## The enemy, or nobody, has an island now that was ours.
func lost(u: Ui, one: String) -> bool:
	return u.sim is Sim and one in WarLog.gone(u.sim)


func _gun(u: Ui, one: String) -> bool:
	return u.sim.buildings.any(func(b: Ent) -> bool: return b.island == one and b.type == "tower" and b.side == 0)


## All tanks of the player, also those that still wait in the ship.
func tanks(u: Ui) -> Array[Ent]:
	var out: Array[Ent] = []
	var c := u.carrier()
	for one: Ent in u.sim.units + c.bay + c.out:
		if one.side == 0 and one.lands() and one not in out:
			out.append(one)
	return out


func goes_to(u: Ui, tank: Ent, one: String) -> bool:
	if tank.squad != "" and u.sim is Sim:
		var q: Squad = u.sim.squads.of(tank)
		return q != null and q.kind == "attack" and q.island == one
	return ([tank.order] + tank.next).any(func(o: Dictionary) -> bool: return o.get("t", "") == "take" and o.get("island", "") == one)


## A tank with a gun is outside and near this island.
func _tank_at(u: Ui, one: String, d: float) -> bool:
	var i: Object = u.sim.island(one)
	return tanks(u).any(func(q: Ent) -> bool: return not q.aboard and q.kit != "robots" and Rules.dist(q.x, q.z, i.x, i.z) < d)


## He knows how to drive after 10 seconds in a tank.
func _drives(u: Ui) -> void:
	var unit = u.view.get("driven")
	if u.mode == "vehicles" and unit is Ent and unit.type == "tank":
		if u.sim.t - _began.get_or_add("in a tank", u.sim.t) > 10.0:
			u.used["tank"] = true
