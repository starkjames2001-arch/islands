class_name UiNext
extends RefCounted
## What the goal line says between the lessons: which island comes next, and three goals that come back when they are needed:
## Fuel is almost empty, an island at the front needs a job, the engineers wait. UiGoals asks it.

const KEEP := 60.0 ## seconds: the next island does not change before
const BETTER := 1.0 ## after that, only for an island that is so many tanks easier
const LOST := 2.0 ## an island that was ours comes first
const UNSEEN := 5.0 ## an island without a scout: as if it needs so many tanks
const WAIT := 60.0 ## seconds without a job until the engineers ask for one
const STEEL := 40.0
const SHIP := ["room", "clear", "first", "mark", "next"] ## the lessons about the ship
const FUEL := 5.0
const SHOW := {"fuel": 40.0, "front": 90.0, "idle": 45.0} ## at most so long on the screen
const PAUSE := {"fuel": 180.0, "front": INF, "idle": 120.0} ## then it stays away so long

## All of it is in the save: isle, isle_t: the next island, and since when. idle: since when the engineers wait. front: the island that was attacked.
## on, on_t: the goal that shows now. ended: id -> time when it went away.
var d := {}


func _init() -> void:
	reset()


func reset() -> void:
	d = {"isle": "", "isle_t": 0.0, "idle": -1.0, "front": "", "on": "", "on_t": 0.0, "ended": {}}


## A goal that is more important now than the main line `s`, or {}
func step(u: Ui, s: Dictionary) -> Dictionary:
	_watch(u)
	if s.id in ["raid", "sink"] or u.goals.fight(u):
		d.on = ""
		return {}
	for id: String in SHOW:
		if d.on != id and u.sim.t - d.ended.get(id, -INF) < PAUSE[id]:
			continue
		var one: Dictionary = {"fuel": fuel, "front": front, "idle": idle}[id].call(u, s)
		if d.on == id and (one.is_empty() or u.sim.t - d.on_t > SHOW[id]):
			d.on = ""
			d.ended[id] = u.sim.t
		elif not one.is_empty():
			if d.on != id:
				if d.on != "": # a more important one takes its place
					d.ended[d.on] = u.sim.t
				d.on = id
				d.on_t = u.sim.t
			one.id = id
			return one
	return {}


func _watch(u: Ui) -> void:
	if not u.idle_engineers():
		d.idle = -1.0
	elif d.idle < 0.0:
		d.idle = u.sim.t
	if d.front == "" and u.sim is Sim and held(u) >= 3:
		for i: Island in u.sim.islands:
			if i.owner == 0 and i.job == "supply" and at_front(u, i) and u.sim.units.any(func(e: Ent) -> bool: return e.side == 1 and e.led and e.lands() and i.dist_to(e) < i.r + 25.0):
				d.front = i.id
				return


static func held(u: Ui) -> int:
	return u.sim.islands.filter(func(i: Object) -> bool: return i.owner == 0).size()


# ---------- the next island ----------

## The weakest near island that is not ours. It stays the same until it is ours, and at least for a minute.
func isle(u: Ui) -> String:
	var old: Object = u.sim.island(d.isle) if d.isle != "" else null
	if old != null and old.owner != 0 and (u.sim.t - d.isle_t < KEEP or not UiIntel.going(u, d.isle).is_empty()):
		return d.isle
	var new := best(u)
	if new != null and (old == null or old.owner == 0 or new != old and _cost(u, new) < _cost(u, old) - BETTER):
		d.isle = new.id
		d.isle_t = u.sim.t
	return d.isle


## good: only islands with this good
static func best(u: Ui, good := "") -> Object:
	var out: Object = null
	var least := INF
	for i: Object in u.sim.islands:
		if i.owner == 0 or i.id == "kettle" or good != "" and i.res != good:
			continue
		var cost := _cost(u, i)
		if cost < least:
			least = cost
			out = i
	return out


## Tanks that it needs, and one more for each 200 metres from the ship or from an own island
static func _cost(u: Ui, i: Object) -> float:
	var c := u.carrier()
	var far := Rules.dist(c.x, c.z, i.x, i.z)
	for one: Object in u.sim.islands:
		if one.owner == 0:
			far = minf(far, Rules.dist(one.x, one.z, i.x, i.z))
	return far / 200.0 + (UNSEEN if i.known == null else float(UiIntel.need(u, i))) - (LOST if u.goals.lost(u, i.id) else 0.0)


## "Take Tern next: no guns (key 2)", "Take Foundry back: 5 guns. Bomb it first": what, how strong, and how.
## next: one of many islands, so the text is short. It also changes the reason of the goal.
static func take(u: Ui, i: Object, next := false) -> String:
	var map := u.mode == "map"
	var lost := u.goals.lost(u, i.id)
	var end := " back" if lost else " next" if next else ""
	var name: String = "Take %s%s: " % [i.name, end]
	var key := " (key {to_map})"
	var n := UiIntel.guns(u, i)
	if lost:
		u.goals.why = "The enemy took it from you. Send more tanks than before"
	if n < 0:
		if u.sim.count(0, "scout") == 0:
			return name + ("click it, then click Send" if map else "open the map" + key + " and send tanks")
		u.goals.why = "The scout plane shows you the guns before your tanks go"
		return "Scout %s%s: " % [i.name, " next" if next else ""] + ("click it, then click Scout it" if map else "you do not know its guns" + key)
	name += UiIntel.words(n)
	var need := UiIntel.need(u, i)
	if UiIntel.power(u, i, u.goals.tanks(u)) < need and n > 0:
		if UiIntel.towers(u, i) >= UiIntel.HARD:
			u.goals.why = "Tanks alone cannot take it. Attack planes and missiles destroy the guns"
			return name + (". Bomb it first: right click a gun with attack planes" if map else ". Bomb it first" + key)
		u.goals.why = "With fewer tanks you lose them. Build tanks in the hangar ({to_hangar})"
		return name + (", send %d tanks" % need) + ("" if map else key)
	if map:
		return name + ". Click it, then click Send"
	return name + (key if next else ". Open the map" + key + " and send tanks")


# ---------- the three goals that come back. Each one is {} when it is not needed ----------

func fuel(u: Ui, s: Dictionary) -> Dictionary:
	if u.me().fuel >= (FUEL if d.on != "fuel" else FUEL * 2.0):
		return {}
	var out := {"text": "", "why": "New tanks, planes and missiles need Fuel"}
	for i: Object in u.sim.islands:
		if i.owner == 0 and i.res == "fuel":
			if u.sim.has_pump(i) or s.get("isle", "") == i.id:
				return {}
			out.isle = i.id
			out.text = "Fuel is almost empty. Build a supply depot on %s%s" % [i.name, "" if u.mode == "map" else " (key {to_map})"]
	if out.has("isle"):
		return out
	var to := best(u, "fuel")
	if to == null or s.get("isle", "") == to.id or not UiIntel.going(u, to.id).is_empty():
		return {}
	var n := UiIntel.guns(u, to)
	out.isle = to.id
	out.text = "Fuel is almost empty. %s %s: it has Fuel%s%s" % ["Scout" if n < 0 else "Take", to.name, "" if n < 0 else " and " + UiIntel.words(n), "" if u.mode == "map" else " (key {to_map})"]
	return out


## The own island nearest to an island of the enemy, as far as the player knows. A small difference does not count.
static func at_front(u: Ui, i: Object) -> bool:
	var gap := func(one: Object) -> float:
		var near := INF
		for foe: Object in u.sim.islands:
			if foe.known == 1:
				near = minf(near, Rules.dist(one.x, one.z, foe.x, foe.z))
		return near
	var mine: float = gap.call(i)
	return mine < INF and u.sim.islands.all(func(one: Object) -> bool: return one.owner != 0 or gap.call(one) > mine - 100.0)


func front(u: Ui, _s: Dictionary) -> Dictionary:
	var i: Object = u.sim.island(d.front) if d.front != "" else null
	if i == null or i.owner != 0 or i.job != "supply" or not u.sim.has_pump(i) or held(u) < 3:
		return {}
	var n := UiIntel.guns(u, i)
	return {"isle": i.id, "text": "%s is at the front. %s" % [i.name, "Click it, then click Stronghold" if u.mode == "map" else "Make it a Stronghold (key {to_map})"],
		"why": "Then 6 guns work there, not 3. But it brings half of the goods" if n >= 3 else "Then build guns there: 4 or more. Now %d" % n}


func idle(u: Ui, s: Dictionary) -> Dictionary:
	if s.id in SHIP or u.goals.waits(SHIP.slice(0, 2)): # a lesson about the same thing, and a minute after it
		d.ended["idle"] = u.sim.t - PAUSE.idle + WAIT
		return {}
	if d.idle < 0.0 or u.sim.t - d.idle < WAIT or u.me().steel <= STEEL:
		return {}
	var at := ""
	for id: String in u.refit().slots:
		if u.refit().slots[id].state == "empty" and RefitRules.ITEMS.keys().any(func(item: String) -> bool: return RefitRules.can(u.sim, id, "build", item) == ""):
			at = id
			break
	var name: String = RefitRules.SLOTS[at].name if at != "" else ""
	var head := "You have %d Steel and your engineers wait. " % int(u.me().steel)
	return {"slot": at, "text": head + ("Press {to_ship} and build" if at != "" else "Press {to_ship} and clear a place"),
		"ship": head + ("Click %s and build" % name if at != "" else "Clear a place"),
		"why": "They build alone. Each new thing helps you in the next fight"}
