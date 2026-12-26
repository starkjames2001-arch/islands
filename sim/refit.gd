class_name RefitRules
extends RefCounted
## Shipbuilding: the player starts with a wreck and fills its places with equipment. Only side 0 has it (sides[0].refit);
## the enemy has null and always works at the normal rates. Design: docs/REFIT.md. Where the places are on the ship: ship/slots.gd.

## name: left and right as seen by somebody who looks to the front (the bow). kind: what fits. place: where the engineers stand, a key of CrewRules.PLACES. part: a hit on this system can damage it.
## start: [state, item] at the beginning of a war.
const SLOTS := {
	"port_room": {"name": "Left room", "kind": "room", "place": "sick_bay", "part": "repair", "start": ["junk", ""]},
	"star_room": {"name": "Right room", "kind": "room", "place": "workshop", "part": "repair", "start": ["locked", ""]},
	"aft_port": {"name": "Back left bay", "kind": "bay", "place": "main_deck", "part": "engine", "start": ["empty", ""]},
	"aft_star": {"name": "Back right bay", "kind": "bay", "place": "main_deck", "part": "engine", "start": ["junk", ""]},
	"fore_port": {"name": "Front left bay", "kind": "bay", "place": "main_deck", "part": "guns", "start": ["locked", ""]},
	"fore_star": {"name": "Front right bay", "kind": "bay", "place": "main_deck", "part": "guns", "start": ["empty", ""]},
	"engine": {"name": "Engine bed", "kind": "engine", "place": "engine_room", "part": "engine", "start": ["ok", "old_engine"]},
	"bow_gun": {"name": "Front gun", "kind": "gun", "place": "bow", "part": "guns", "start": ["ok", "light_gun"]},
	"bow_mount": {"name": "Bow deck", "kind": "mount", "place": "bow", "part": "guns", "start": ["empty", ""]},
	"deck_mount": {"name": "Flight deck side", "kind": "mount", "place": "deck", "part": "guns", "start": ["empty", ""]},
	"roof_mount": {"name": "Bridge roof", "kind": "mount", "place": "bridge", "part": "radar", "start": ["ok", "flak"]},
	"hull": {"name": "Hull sides", "kind": "hull", "place": "dock", "part": "", "start": ["empty", ""]},
}

## fits: kinds of places. steel: the price. time: seconds for 2 engineers. weight: tonnes. power: units of power that it takes
## (less than 0: it gives power). crew: {job: people} who must work there. needs: "" or the kind of an island that you must hold.
## fuel: used each minute. max: how many on the ship.
const ITEMS := {
	"sick_bay": {"name": "Sick bay", "fits": ["room"], "steel": 12.0, "time": 30.0, "weight": 10.0, "power": 0, "crew": {}, "needs": "", "fuel": 0.0, "max": 1, "text": "Hurt people get well 6 times faster. Without it they lie in their cabins."},
	"workshop": {"name": "Workshop", "fits": ["room", "bay"], "steel": 20.0, "time": 40.0, "weight": 20.0, "power": 1, "crew": {"engineer": 1}, "needs": "", "fuel": 0.0, "max": 1, "text": "Equipment is built and repaired 50% faster. Hull and systems too, if Repair keeps its power."},
	"bunks": {"name": "Bunks", "fits": ["room", "bay"], "steel": 20.0, "time": 35.0, "weight": 12.0, "power": 0, "crew": {}, "needs": "", "men": 4.0, "fuel": 0.0, "max": 1, "text": "Beds for 4 more people: an engineer, a gunner, a pilot and a soldier."},
	"generator": {"name": "Generator", "fits": ["bay"], "steel": 22.0, "time": 40.0, "weight": 35.0, "power": -3, "crew": {}, "needs": "fuel", "fuel": 1.5, "max": 2, "text": "Gives 3 more power for systems and equipment. It burns Fuel."},
	"tanks": {"name": "Fuel tanks", "fits": ["bay"], "steel": 12.0, "time": 30.0, "weight": 40.0, "power": 0, "crew": {}, "needs": "fuel", "fuel": 0.0, "max": 1, "text": "Planes fly 30% longer. The tanks burn when they are hit."},
	"magazine": {"name": "Magazine", "fits": ["bay"], "steel": 22.0, "time": 35.0, "weight": 40.0, "power": 0, "crew": {"gunner": 1}, "needs": "steel", "fuel": 0.0, "max": 1, "text": "All guns load 25% faster. It explodes when it is destroyed."},
	"stores": {"name": "Vehicle store", "fits": ["bay"], "steel": 18.0, "time": 35.0, "weight": 30.0, "power": 0, "crew": {"deck": 1}, "needs": "", "fuel": 0.0, "max": 2, "text": "Room for 4 more units on board, and planes are ready faster."},
	"smelter": {"name": "Smelter", "fits": ["bay"], "steel": 18.0, "time": 45.0, "weight": 45.0, "power": 2, "crew": {"engineer": 1}, "needs": "steel", "fuel": 1.0, "max": 1, "text": "Makes 6 Steel each minute from scrap. It burns Fuel."},
	"old_engine": {"name": "Old engine", "fits": ["engine"], "steel": 16.0, "time": 40.0, "weight": 60.0, "power": 0, "crew": {}, "needs": "", "fuel": 0.0, "max": 1, "text": "It pushes 170 t at full speed. It burns no Fuel."},
	"big_engine": {"name": "Large engine", "fits": ["engine"], "steel": 54.0, "time": 90.0, "weight": 90.0, "power": 1, "crew": {"engineer": 1}, "needs": "fuel", "fuel": 3.0, "max": 1, "text": "Pushes 340 t at full speed, two times as much as the old engine. It burns a lot of Fuel."},
	"light_gun": {"name": "Light gun", "fits": ["gun"], "steel": 18.0, "time": 45.0, "weight": 30.0, "power": 0, "crew": {"gunner": 1}, "needs": "", "fuel": 0.0, "max": 1, "text": "An old deck gun. It hits less hard than the gun of the enemy carrier."},
	"heavy_gun": {"name": "Heavy gun", "fits": ["gun"], "steel": 58.0, "time": 90.0, "weight": 90.0, "power": 1, "crew": {"gunner": 2}, "needs": "steel", "fuel": 0.0, "max": 1, "text": "Large shells with a long range. Very heavy."},
	"flak": {"name": "Anti-air gun", "fits": ["mount"], "steel": 15.0, "time": 30.0, "weight": 12.0, "power": 0, "crew": {"gunner": 1}, "needs": "", "fuel": 0.0, "max": 3, "text": "Shoots down missiles and planes near the ship."},
	"launcher": {"name": "Missile launcher", "fits": ["mount"], "steel": 34.0, "time": 50.0, "weight": 25.0, "power": 1, "crew": {}, "needs": "steel", "fuel": 0.0, "max": 1, "text": "Lets the ship build and fire cruise missiles."},
	"tubes": {"name": "Torpedo tubes", "fits": ["mount"], "steel": 24.0, "time": 45.0, "weight": 22.0, "power": 0, "crew": {}, "needs": "", "fuel": 0.0, "max": 1, "text": "Lets the ship fire torpedoes."},
	"mast": {"name": "Radar mast", "fits": ["mount"], "steel": 22.0, "time": 40.0, "weight": 8.0, "power": 1, "crew": {}, "needs": "", "fuel": 0.0, "max": 1, "text": "The ship sees 35% further."},
	"plates": {"name": "Steel plates", "fits": ["hull"], "steel": 20.0, "time": 60.0, "weight": 60.0, "power": 0, "crew": {}, "needs": "", "fuel": 0.0, "max": 1, "text": "The ship takes 20% less damage."},
	"armour": {"name": "Heavy armour", "fits": ["hull"], "steel": 56.0, "time": 110.0, "weight": 150.0, "power": 0, "crew": {}, "needs": "steel", "fuel": 0.0, "max": 1, "text": "The ship takes 35% less damage. It makes a weak engine very slow."},
}
## The old ship of a war from before there was shipbuilding.
const OLD_WAR := {"port_room": "sick_bay", "star_room": "workshop", "engine": "big_engine", "bow_gun": "heavy_gun", "deck_mount": "launcher", "bow_mount": "tubes", "roof_mount": "flak", "aft_star": "generator"}

const NO_ENGINE := 45.0 ## tonnes: the small engines of the ship alone
const LIFT := {"old_engine": 170.0, "big_engine": 340.0} ## tonnes of equipment that an engine pushes at full speed. Each tonne more: slower
const SLOWEST := 0.25
const CLEAR := {"time": 20.0, "steel": 5.0} ## rests give steel
const OPEN := {"time": 15.0}
const REPAIR := 0.5 ## part of the price for the same thing again
const BACK := 0.6 ## part of the steel that comes back when a thing that works is taken apart. From a wreck: half of it
## What can lie behind a stuck door. name: for the player. Then the goods.
const FINDS := {
	"tools": {"name": "a stack of steel plates", "steel": 8.0, "fuel": 0.0},
	"spares": {"name": "crates full of tools", "steel": 10.0, "fuel": 0.0},
	"drums": {"name": "full fuel drums", "steel": 0.0, "fuel": 14.0},
}

# people at the building site
const TEAM := 4 ## not more engineers at one job
const PAIR := 2.0 ## the times in ITEMS are for this many
const ALONE := 0.2 ## speed when nobody is there: the work never stops
const FETCH := 18.0 ## seconds at work before somebody gets new steel from the dock
const MEND := 0.8 ## health each second that 2 engineers give back to a damaged thing
const BEDS := 24 ## without bunks
const BUNKS := ["engineer", "gunner", "pilot", "soldier"]

# what the things do
const WORKSHOP := 0.5
const MAGAZINE := 0.25
const MAST := 0.35
const STORES_BAY := 4
const STORES_RATE := 0.25
const BAY := 8 ## units inside the ship without a vehicle store
const FLAK := 0.8 ## one anti-air gun of the player against the guns of the enemy carrier
const SMELT := 6.0 ## steel each minute
const HULL := {"plates": 0.2, "armour": 0.35}
const FUEL_BACK := 2.0 ## Fuel must reach this before a thing that stopped runs again
const FIRST := ["engine", "bow_gun", "roof_mount", "deck_mount", "bow_mount", "port_room", "star_room", "aft_port", "aft_star", "fore_port", "fore_star", "hull"] ## who gets people first

# damage
const BLOW := 200.0 ## a hit this hard (cruise missile, torpedo) can destroy a thing at once
const MOST := 60.0 ## a smaller hit never takes more health than this
const TOUGH := {"old_engine": 0.7, "big_engine": 0.7, "light_gun": 0.7, "heavy_gun": 0.7} ## these take only a part of the damage
const WEAR := 0.025 ## health that the plates lose for each point of damage to the ship
const BLAST := 350.0 ## the magazine explodes: damage to the ship. The tanks: a third of it


static func start(s: Sim, old_war := false) -> void:
	var r := ShipRefit.new()
	for id: String in SLOTS:
		var first: Array = SLOTS[id].start
		if old_war:
			first = ["ok", OLD_WAR[id]] if OLD_WAR.has(id) else ["empty", ""]
		r.slots[id] = {"state": first[0], "item": first[1], "hp": 100.0 if first[0] == "ok" else 0.0, "on": true, "find": "", "stop": "", "manned": true, "since": 0.0}
	s.sides[0].refit = r
	if old_war:
		for one: Dictionary in r.slots.values():
			if one.state == "ok":
				_plug_in(s, one)
	else: # no tubes
		s.carrier(0).eels = 0
	refresh(s)


static func of(s: Sim, side: int) -> ShipRefit:
	return s.sides[side].refit


# ---------- questions ----------

## How well all things of this kind work together: 0 = there is none, 1 = one good one, 2 = two.
## The enemy, and the player in a test without shipbuilding, get `without`.
static func has(s: Sim, side: int, item: String, without := 1.0) -> float:
	var r := of(s, side)
	if r == null:
		return without
	var sum := 0.0
	for id: String in r.slots:
		if r.slots[id].item == item:
			sum += works(s, id)
	return sum


## Is there one that is not destroyed? It can be switched off.
static func stands(s: Sim, side: int, item: String) -> bool:
	var r := of(s, side)
	return r == null or r.slots.values().any(func(one: Dictionary) -> bool: return one.item == item and one.state == "ok")


## 0 to 1: how well the thing in this place works now.
static func works(s: Sim, id: String) -> float:
	var one: Dictionary = of(s, 0).slots[id]
	if one.state != "ok" or not one.on or one.stop != "":
		return 0.0
	return (0.5 + 0.5 * one.hp / 100.0) * (1.0 if one.manned else 0.5)


## Why a thing does not work well and what helps, in words for the player. "" = all is fine.
static func trouble(s: Sim, id: String) -> String:
	var p := problem(s, id)
	return "" if p.is_empty() else "%s. %s." % [p.why, p.cure]


## The numbers of the ship. With slot and item: as if this item stood there.
## {weight, lift, speed: 0 to 1, power: all units of power, used: by equipment, fuel: each minute, crew: {job: people}}
static func stats(s: Sim, slot := "", item := "") -> Dictionary:
	var out := {"weight": 0.0, "lift": NO_ENGINE, "speed": 1.0, "power": Rules.POWER, "used": 0, "fuel": 0.0, "crew": {}}
	var r := of(s, 0)
	for id: String in r.slots:
		var one: Dictionary = r.slots[id]
		var key: String = item if id == slot else one.item
		if key == "":
			continue
		var d: Dictionary = ITEMS[key]
		out.weight += d.weight
		if LIFT.has(key):
			out.lift = maxf(out.lift, LIFT[key] if id == slot else _lift(s, id))
		if id != slot and (one.state != "ok" or not one.on):
			continue
		if d.power < 0:
			out.power += -d.power if id == slot else _gives(s, id)
		out.used += maxi(d.power, 0)
		out.fuel += d.fuel
		for job: String in d.crew:
			out.crew[job] = out.crew.get(job, 0) + d.crew[job]
	out.speed = clampf(out.lift / maxf(out.weight, 1.0), SLOWEST, 1.0)
	return out


static func _lift(s: Sim, id: String) -> float:
	var one: Dictionary = of(s, 0).slots[id]
	if one.state == "ok" and one.on and one.stop == "fuel": # it goes on slowly with the rest in the tanks
		return LIFT.old_engine * (0.5 + 0.5 * one.hp / 100.0)
	return LIFT[one.item] * works(s, id)


## Units of power from this generator.
static func _gives(s: Sim, id: String) -> int:
	return roundi(-ITEMS[of(s, 0).slots[id].item].power * works(s, id))


static func price(do: String, item: String) -> Dictionary:
	match do:
		"build":
			return {"steel": ITEMS[item].steel, "men": ITEMS[item].get("men", 0.0), "time": ITEMS[item].time}
		"repair":
			return {"men": 0.0, "steel": ceilf(ITEMS[item].steel * REPAIR), "time": ITEMS[item].time * REPAIR}
		"clear":
			return {"men": 0.0, "steel": 0.0, "time": CLEAR.time}
	return {"men": 0.0, "steel": 0.0, "time": OPEN.time}


## Steel that comes back when this place is cleared.
static func scrap(one: Dictionary) -> float:
	if one.item == "":
		return CLEAR.steel
	return floorf(ITEMS[one.item].steel * (BACK if one.state == "ok" else BACK / 2.0))


## Seconds until this job is ready when the engineers go on like now. Only for the first job, for the others the time of the job.
static func left(s: Sim, job: Dictionary) -> float:
	var r := of(s, 0)
	var speed := r.speed if not r.queue.is_empty() and r.queue[0] == job else 1.0
	return job.time * (1.0 - job.done) / maxf(speed, ALONE)


## "" = the player can order this now. Else a short sentence for the player.
## do: build (item) | repair | clear (rests, a wreck, or a thing that works: some steel comes back) | open
static func can(s: Sim, slot: String, do: String, item := "") -> String:
	var no := blocks(s, slot, do, item)
	return "" if no.is_empty() else no[0] + "."


## All that is missing for this order, each a short sentence without a full stop. Empty: the player can order it.
static func blocks(s: Sim, slot: String, do: String, item := "") -> PackedStringArray:
	var r := of(s, 0)
	var one: Dictionary = r.slots[slot]
	if has_job(r, slot):
		return ["Engineers work there already"]
	var out: PackedStringArray = []
	match do:
		"open":
			if one.state != "locked":
				return ["This door is open"]
		"clear":
			if one.state not in ["junk", "wreck", "ok"]:
				return ["There is nothing to clear"]
		"repair":
			if one.state != "wreck":
				return ["There is nothing to repair"]
			item = one.item
		"build":
			if one.state != "empty":
				return [{"junk": "Clear the scrap first", "locked": "Open the door first", "wreck": "Clear the wreck first", "ok": "Remove the old equipment first"}.get(one.state, "This place is not free")]
			var d: Dictionary = ITEMS[item]
			if SLOTS[slot].kind not in d.fits:
				return ["It does not fit here"]
			if count(r, item) >= d.max:
				return ["The ship has it already" if d.max == 1 else "The ship can carry only %d" % d.max]
			if d.needs != "" and not s.islands.any(func(i: Island) -> bool: return i.owner == 0 and i.res == d.needs):
				var near := example(s, d.needs)
				out.append("Needs a %s island%s" % [SupplyRules.NAMES[d.needs], ", for example " + near if near != "" else ""])
	var cost := price(do, item)
	for good: String in ["steel", "men"]:
		var few := short(s, good, cost[good])
		if few != "":
			out.append(few)
	return out


## The name of an island that is easy to take and makes this: the weakest, then the nearest.
static func example(s: Object, good: String) -> String:
	var best: Object = null
	var c: Ent = s.carrier(0)
	for i: Object in s.islands:
		if i.res == good and i.owner != 0 and (best == null or i.level < best.level or i.level == best.level and c.dist_xz(i.x, i.z) < c.dist_xz(best.x, best.z)):
			best = i
	return best.name if best != null else ""


## "14 Steel short: about 70 s", with what comes in now. "" = there is enough. good: steel | men | fuel
static func short(s: Object, good: String, need: float) -> String:
	var gap: float = need - s.sides[0].get(good)
	if gap <= 0.0:
		return ""
	var words := "%d %s short" % [ceili(gap), SupplyRules.NAMES[good]]
	var net: float = SupplyRules.flow(s, good).net
	if net < 0.1:
		return words + ". Take a %s island" % SupplyRules.NAMES[good]
	return words + ": about " + about(gap / net * 60.0)


## "70 s", "4 min"
static func about(time: float) -> String:
	return "%d s" % maxi(5, ceili(time / 5.0) * 5) if time <= 100.0 else "%d min" % maxi(2, roundi(time / 60.0))


static func has_job(r: ShipRefit, slot: String) -> bool:
	return r.queue.any(func(job: Dictionary) -> bool: return job.slot == slot)


## How many of this kind stand on the ship or are under construction.
static func count(r: ShipRefit, item: String) -> int:
	var n := 0
	for one: Dictionary in r.slots.values():
		n += int(one.item == item)
	return n


# ---------- orders ----------

static func order(s: Sim, slot: String, do: String, item := "") -> String:
	var no := can(s, slot, do, item)
	if no != "":
		return no
	var r := of(s, 0)
	var one: Dictionary = r.slots[slot]
	if do == "repair":
		item = one.item
	var cost := price(do, item)
	s.sides[0].steel -= cost.steel
	s.sides[0].men -= cost.men
	if do == "build":
		one.state = "build"
		one.item = item
		one.hp = 0.0
	r.queue.append({"slot": slot, "do": do, "item": one.item, "done": 0.0, "time": cost.time, "steel": cost.steel, "men": cost.men})
	return ""


## Stops a job. The goods that are not used come back.
static func cancel(s: Sim, slot: String) -> void:
	var r := of(s, 0)
	for job in r.queue:
		if job.slot == slot:
			s.sides[0].steel += floorf(job.steel * (1.0 - job.done))
			s.sides[0].men += job.get("men", 0.0) # nobody came yet
			if job.do == "build":
				r.slots[slot].state = "junk" if job.done > 0.3 else "empty"
				r.slots[slot].item = ""
			r.queue.erase(job)
			return


## This job comes first.
static func hurry(s: Sim, slot: String) -> void:
	var r := of(s, 0)
	for job in r.queue:
		if job.slot == slot:
			r.queue.erase(job)
			r.queue.push_front(job)
			return


static func switch(s: Sim, slot: String, on: bool) -> void:
	var one: Dictionary = of(s, 0).slots[slot]
	if one.on == on:
		return
	one.on = on
	if on:
		_plug_in(s, one)
	refresh(s)


## A new thing takes its power from the system that has the most. The last unit of a system stays.
static func _plug_in(s: Sim, one: Dictionary) -> void:
	one.since = s.t
	one.stop = ""
	var c := s.carrier(0)
	var now := stats(s)
	while _system_power(c) + now.used > now.power:
		var rich := _rich(_units(c))
		if c.sys[rich].power < 2:
			return
		c.sys[rich].power -= 1


## The system with the most power. When two have the same, the engine keeps its power.
static func _rich(units: Dictionary) -> String:
	var rich := "repair"
	for key: String in ["radar", "guns", "engine"]:
		if units[key] > units[rich]:
			rich = key
	return rich


## {system: its units of power}
static func _units(c: Ent) -> Dictionary:
	var out := {}
	for key: String in c.sys:
		out[key] = int(c.sys[key].power)
	return out


static func _system_power(c: Ent) -> int:
	return _sum(_units(c))


static func _sum(units: Dictionary) -> int:
	var n := 0
	for v: int in units.values():
		n += v
	return n


# ---------- what the equipment does for the ship ----------

## Puts people, Fuel and power to the things, and writes what the ship can do now. Two times each second, and after each change.
static func refresh(s: Sim) -> void:
	var r := of(s, 0)
	var c := s.carrier(0)
	_share_people(s, r)
	for one: Dictionary in r.slots.values():
		var runs: bool = one.state == "ok" and one.on
		if not runs or one.stop == "fuel" and s.sides[0].fuel >= FUEL_BACK:
			one.stop = ""
		if runs and ITEMS[one.item].fuel > 0.0 and s.sides[0].fuel <= 0.0:
			one.stop = "fuel"
	_share_power(s, r, c)
	c.ship = {
		"engine": stats(s).speed,
		"radar": 1.0 + MAST * has(s, 0, "mast"),
		"repair": 1.0 + WORKSHOP * has(s, 0, "workshop"),
		"guns": 1.0 + MAGAZINE * has(s, 0, "magazine"),
		"flak": FLAK * has(s, 0, "flak"),
		"gun": works(s, "bow_gun"),
	}
	r.bay = BAY + STORES_BAY * ceili(has(s, 0, "stores"))
	var gun: String = r.slots.bow_gun.item if r.slots.bow_gun.state == "ok" else "none"
	if c.gun != gun:
		c.gun = gun
		c.refresh_spec()
	var crew := s.sides[0].crew
	if crew != null:
		var alive := crew.people.filter(func(p: Person) -> bool: return p.alive()).size()
		crew.tired = alive > BEDS and has(s, 0, "bunks") <= 0.0


## Things without their people work at half. Hurt people and people out there do not count. The guns and the engine come first.
static func _share_people(s: Sim, r: ShipRefit) -> void:
	if s.sides[0].crew == null:
		return
	var who := _people(s, "", "")
	for id: String in r.slots:
		r.slots[id].manned = who.manned[id]
	s.sides[0].crew.posts = who.posts


## Who works at the equipment, with `item` in `slot` ("" = as it is). It changes nothing.
## {manned: {slot: enough people}, need: {job: people}, fit: {job: people who can work now}, posts: for ShipCrew.posts}
static func _people(s: Sim, slot: String, item: String) -> Dictionary:
	var out := {"manned": {}, "need": {}, "fit": {}, "posts": {}}
	var crew := s.sides[0].crew
	if crew != null:
		for p in crew.people:
			if CrewRules._worth(p) > 0.0 and p.back == 0.0:
				out.fit[p.job] = out.fit.get(p.job, 0) + 1
	for id: String in FIRST:
		out.manned[id] = true
		var one: Dictionary = of(s, 0).slots[id]
		var key: String = item if id == slot else one.item
		if key == "" or id != slot and (one.state != "ok" or not one.on):
			continue
		var d: Dictionary = ITEMS[key]
		for job: String in d.crew:
			out.need[job] = out.need.get(job, 0) + d.crew[job]
			if crew != null and out.need[job] > out.fit.get(job, 0):
				out.manned[id] = false
			for i in int(d.crew[job]):
				out.posts.get_or_add(job, []).append([SLOTS[id].place, "shoot" if key in ["light_gun", "heavy_gun", "flak"] else "watch"])
	return out


## The systems keep their power. What is left goes to the equipment, the oldest first.
static func _share_power(s: Sim, r: ShipRefit, c: Ent) -> void:
	var all := Rules.POWER
	var list := []
	for id: String in r.slots:
		var one: Dictionary = r.slots[id]
		if one.state != "ok" or not one.on or one.stop == "fuel":
			continue
		if ITEMS[one.item].power < 0:
			all += _gives(s, id)
		elif ITEMS[one.item].power > 0:
			list.append(id)
	while _system_power(c) > all: # a generator is gone
		c.sys[_rich(_units(c))].power -= 1
	list.sort_custom(func(a: String, b: String) -> bool:
		return r.slots[a].since < r.slots[b].since or r.slots[a].since == r.slots[b].since and a < b)
	var free := all - _system_power(c)
	c.power_max = all
	for id: String in list:
		var one: Dictionary = r.slots[id]
		var need: int = ITEMS[one.item].power
		if need <= free:
			free -= need
			c.power_max -= need
			one.stop = ""
		elif one.stop != "power":
			one.stop = "power"
			s.emit("power_out", {"slot": id, "item": one.item, "text": "Too little power: the %s stops. Take %d from a system on the Power screen." % [ITEMS[one.item].name.to_lower(), need]})


# ---------- what would change ----------

## The whole ship now, or as if `item` stood in `slot` ("" = nothing stands there). It goes through the same steps as _plug_in
## and _share_power, and it changes nothing. hp: health of the item. off: it stands there, but it is switched off.
## {weight, lift, speed: 0 to 1, fuel: each minute, power: all units, sys: {system: units}, gear: units of the equipment that runs, free: units,
## stops: places without power, manned, need, fit: see _people, rate: {system: what it does, see CarrierRules.rate}}
static func after(s: Sim, slot := "", item := "", hp := 100.0, off := false) -> Dictionary:
	var c := s.carrier(0)
	var slots := of(s, 0).slots
	var stands := "" if off else item
	var out := stats(s, slot, stands)
	if off and slot != "":
		out.weight += ITEMS[item].weight
	var dry: bool = s.sides[0].fuel <= 0.0 and stands != "" and ITEMS[stands].fuel > 0.0
	# the units: first the new thing takes some from the systems, then all share
	var units := _units(c)
	var all := Rules.POWER ## without the generators that have no Fuel
	var most := Rules.POWER ## what the new thing counts on
	var list := []
	for id: String in slots:
		var one: Dictionary = slots[id]
		var key: String = stands if id == slot else one.item
		if key == "" or id != slot and (one.state != "ok" or not one.on):
			continue
		var takes: int = ITEMS[key].power
		if takes < 0:
			var gives := roundi(-takes * _health(hp)) if id == slot else _gives(s, id)
			most += gives
			all += 0 if id == slot and dry else gives
		elif takes > 0 and not (dry if id == slot else one.stop == "fuel"):
			list.append(id)
	if stands != "":
		while _sum(units) + out.used > most:
			var rich := _rich(units)
			if units[rich] < 2:
				break
			units[rich] -= 1
	while _sum(units) > all:
		units[_rich(units)] -= 1
	var since := func(id: String) -> float: return s.t if id == slot else slots[id].since
	list.sort_custom(func(a: String, b: String) -> bool: return since.call(a) < since.call(b) or since.call(a) == since.call(b) and a < b)
	var free := all - _sum(units)
	var stops := []
	var gear := 0
	for id: String in list:
		var takes: int = ITEMS[stands if id == slot else slots[id].item].power
		if takes <= free:
			free -= takes
			gear += takes
		else:
			stops.append(id)
	out.merge({"power": all, "sys": units, "gear": gear, "free": free, "stops": stops}, true)
	out.merge(_people(s, slot, stands), true)
	# what the ship does with it
	var does := {}
	out.lift = NO_ENGINE
	for id: String in slots:
		var one: Dictionary = slots[id]
		var key: String = stands if id == slot else one.item
		if key == "" or id != slot and (one.state != "ok" or not one.on):
			continue
		var full := _health(hp if id == slot else one.hp)
		var stop: bool = dry if id == slot else one.stop == "fuel"
		var k: float = 0.0 if stop or id in stops else full * (1.0 if out.manned[id] else 0.5)
		does[key] = does.get(key, 0.0) + k
		if LIFT.has(key):
			out.lift = maxf(out.lift, LIFT.old_engine * full if stop else LIFT[key] * k)
	out.speed = clampf(out.lift / maxf(out.weight, 1.0), SLOWEST, 1.0)
	var ship := {"engine": out.speed, "radar": 1.0 + MAST * does.get("mast", 0.0), "repair": 1.0 + WORKSHOP * does.get("workshop", 0.0), "guns": 1.0 + MAGAZINE * does.get("magazine", 0.0)}
	out.rate = {}
	for key: String in units:
		out.rate[key] = CarrierRules.POWER_RATE[key][units[key]] * CarrierRules.works(c, key) * c.hands.get(key, 1.0) * ship[key]
	return out


static func _health(hp: float) -> float:
	return 0.5 + 0.5 * hp / 100.0


## What a system does, for the player: the same numbers as on the Power screen. engine: knots, radar: metres, the others: %.
static func number(s: Object, key: String, rate: float) -> int:
	match key:
		"engine":
			return roundi(maxf(0.15, rate) * Rules.UNITS.carrier.speed * 2.0)
		"radar":
			return roundi(maxf(90.0, rate) * s.weather().sight)
	return roundi(rate * 100.0)


## "100% → 50%", "300 → 405 m", "34 → 24 kn"
static func step_words(key: String, a: int, b: int) -> String:
	return {"engine": "%d → %d kn", "radar": "%d → %d m"}.get(key, "%d%% → %d%%") % [a, b]


## Weight and top speed in words. now: from after()
static func weight_words(s: Sim, now: Dictionary) -> String:
	if now.weight <= now.lift:
		return "%d t free. Above %d t the ship gets slower" % [floori(now.lift - now.weight), now.lift]
	return "%d t too heavy: top speed %d of %d kn" % [ceili(now.weight - now.lift), number(s, "engine", now.rate.engine), number(s, "engine", now.rate.engine / now.speed)]


# ---------- what is wrong ----------

## What the ship misses when this thing does not work
const LOST := {
	"sick_bay": "Hurt people get well slowly", "workshop": "Building and repair are slower", "bunks": "People without a bed work slower",
	"generator": "The ship has less power", "tanks": "Planes fly for a shorter time", "magazine": "The guns load slower",
	"stores": "Less room for units", "smelter": "It makes no Steel", "old_engine": "The ship is very slow", "big_engine": "The ship is very slow",
	"light_gun": "The deck gun cannot fire", "heavy_gun": "The deck gun cannot fire", "flak": "Missiles and planes hit the ship more often",
	"launcher": "No cruise missiles", "tubes": "No torpedoes", "mast": "The ship does not see so far", "plates": "The ship takes more damage", "armour": "The ship takes more damage",
}
const MANY := {"engineer": "engineers", "gunner": "gunners", "pilot": "pilots", "soldier": "soldiers", "deck": "deck hands"}


## Everything that is wrong on the ship, the worst first. Equipment, the four systems, weight and people.
## slot: a place of the ship or "". system: a key of Rules.SYSTEMS or "". text: what is wrong. effect: what it does. cure: what helps.
## bad: 2 = something does not work, 1 = it works badly, 0 = small, or it is in work. go: the station that helps: "ship" "engine" "crew" "".
static func problems(sim: Object) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var refit: ShipRefit = sim.sides[0].get("refit")
	if refit != null: # the test war of the UI has none
		for id: String in refit.slots:
			var p := problem(sim, id)
			if not p.is_empty():
				p.text = "%s: %s" % [ITEMS[refit.slots[id].item].name, p.why.substr(0, 1).to_lower() + p.why.substr(1)]
				out.append(p)
		if refit.slots.engine.item == "":
			out.append(_wrong("engine", "", "The ship has no engine", "It is very slow", "Build an engine in the engine bed", 2, "ship"))
		var now := after(sim)
		if now.speed < 0.9 and refit.slots.engine.state == "ok" and problem(sim, "engine").get("bad", 0) < 2:
			var top := "Top speed %d of %d kn" % [number(sim, "engine", now.rate.engine), number(sim, "engine", now.rate.engine / now.speed)]
			var big: bool = refit.slots.engine.item == "big_engine"
			out.append(_wrong("engine", "", "The ship is %d t too heavy" % ceili(now.weight - now.lift), top, "Remove heavy equipment" if big else "Remove heavy equipment, or build a large engine", 2 if now.speed < 0.5 else 1, "ship"))
	var sys: Dictionary = sim.carrier(0).sys
	for key: String in sys:
		var name: String = Rules.SYSTEMS[key].name
		var effect: String = {"engine": "The ship is very slow", "radar": "The ship sees only what is near", "guns": "No gun of the ship fires", "repair": "Nobody repairs the hull and the systems"}[key]
		if sys[key].out:
			out.append(_wrong("", key, name + ": broken", effect, "The engineers repair it. More power for Repair makes them faster", 2, "engine"))
		elif sys[key].power <= 0:
			out.append(_wrong("", key, name + ": no power", effect, "Give it power on the Power screen", 2, "engine"))
		elif sys[key].hp < 99.0:
			out.append(_wrong("", key, name + ": damaged", "It works at %d%%" % roundi(40.0 + 0.6 * sys[key].hp), "The engineers repair it", int(sys[key].hp < 50.0), "engine"))
	var crew: ShipCrew = sim.sides[0].crew
	if crew != null:
		var dead := crew.people.filter(func(p: Person) -> bool: return not p.alive() and p.relief == 0.0).size()
		if dead > 0:
			out.append(_wrong("", "", "1 person is dead" if dead == 1 else "%d people are dead" % dead, "Fewer people work slower", "Hire new people, 1 Manpower each", 1, "crew"))
	var order_of := range(out.size())
	order_of.sort_custom(func(a: int, b: int) -> bool: return out[a].bad > out[b].bad or out[a].bad == out[b].bad and a < b)
	var sorted: Array[Dictionary] = []
	for i: int in order_of:
		sorted.append(out[i])
	return sorted


## What is wrong with the thing in this place, or {}. Like in problems(), and why: the short form of text.
static func problem(s: Sim, id: String) -> Dictionary:
	var r := of(s, 0)
	var one: Dictionary = r.slots[id]
	if one.state not in ["ok", "wreck"]:
		return {}
	var d: Dictionary = ITEMS[one.item]
	var lost: String = LOST[one.item]
	if one.state == "wreck":
		if has_job(r, id):
			return _wrong(id, "", "Destroyed", lost, "It is in the queue of the engineers", 0, "ship")
		return _wrong(id, "", "Destroyed", lost, "Repair it for %d Steel, or clear it" % price("repair", one.item).steel, 2, "ship")
	if not one.on:
		return _wrong(id, "", "Switched off", lost, "Switch it on", 0, "ship")
	if one.stop == "fuel":
		return _wrong(id, "", "No Fuel", "It pushes only as much as the old engine" if one.item == "big_engine" else lost, "Wait for a supply boat, or switch something off" if s.islands.any(func(i: Island) -> bool: return i.owner == 0 and i.res == "fuel") else "Take a Fuel island and build a supply depot", 2, "ship")
	if one.stop == "power":
		return _wrong(id, "", "No power", lost, "Take %d power from a system" % d.power, 2, "engine")
	if not one.manned:
		var job: String = d.crew.keys()[0]
		var cure := "Switch off other equipment that needs %s" % MANY[job]
		var go := "ship"
		var them := s.sides[0].crew.people.filter(func(p: Person) -> bool: return p.job == job)
		if them.any(func(p: Person) -> bool: return not p.alive() and p.relief == 0.0):
			cure = "Hire new people"
			go = "crew"
		elif them.any(func(p: Person) -> bool: return not p.alive()):
			cure = "New people are on the way"
		elif them.any(func(p: Person) -> bool: return CrewRules._worth(p) == 0.0 or p.back > 0.0):
			cure = "Wait until the %s are well and back" % MANY[job]
		return _wrong(id, "", "Too few %s" % MANY[job], "It works at half", cure, 1, go)
	if one.hp < 99.0:
		return _wrong(id, "", "Damaged", "It works at %d%%" % roundi(_health(one.hp) * 100.0), "The engineers repair it for free", int(one.hp < CrewRules.BAD), "ship")
	return {}


static func _wrong(slot: String, system: String, text: String, effect: String, cure: String, bad: int, go: String) -> Dictionary:
	return {"slot": slot, "system": system, "text": text, "why": text, "effect": effect, "cure": cure, "bad": bad, "go": go}


# ---------- one step ----------

static func step(s: Sim) -> void:
	var r := of(s, 0)
	if r == null:
		return
	if s.ticks() % 5 == 0:
		refresh(s)
	var me := s.sides[0]
	for one: Dictionary in r.slots.values():
		if one.state == "ok" and one.on and one.stop == "" and ITEMS[one.item].fuel > 0.0:
			me.fuel = maxf(0.0, me.fuel - ITEMS[one.item].fuel / 60.0 * Sim.DT)
	me.steel += SMELT / 60.0 * Sim.DT * has(s, 0, "smelter")
	_step_site(s, r)


## The place where the engineers work now, or "". Badly damaged things first, then the first job, then small damage.
static func site(s: Sim) -> String:
	var r := of(s, 0)
	if r == null:
		return ""
	if r.mend != "" and (r.slots[r.mend].state != "ok" or r.slots[r.mend].hp >= 100.0):
		r.mend = ""
	if r.mend == "" or r.slots[r.mend].hp > CrewRules.BAD and not r.queue.is_empty():
		r.mend = ""
		for id: String in r.slots:
			var one: Dictionary = r.slots[id]
			if one.state == "ok" and not has_job(r, id) and one.hp < (CrewRules.BAD if not r.queue.is_empty() else 99.0) and (r.mend == "" or one.hp < r.slots[r.mend].hp):
				r.mend = id
	if r.mend != "":
		return r.mend
	return r.queue[0].slot if not r.queue.is_empty() else ""


static func takes_steel(s: Sim, id: String) -> bool:
	var r := of(s, 0)
	return r.mend == "" and not r.queue.is_empty() and r.queue[0].slot == id and r.queue[0].do in ["build", "repair"]


## Speed of the work at this place: how many people are there, how good they are, and the workshop.
static func work_speed(s: Sim, id: String) -> float:
	var sum := 0.0
	var crew := s.sides[0].crew
	if crew == null:
		return 1.0
	for p in crew.people:
		if p.task == "build" and p.thing == id and p.target == 0 and p.there():
			sum += CrewRules._worth(p) * (1.0 if p.job == "engineer" else CrewRules.HELPER)
	return maxf(ALONE, sum / PAIR * (CrewRules.TIRED if crew.tired else 1.0)) * (1.0 + WORKSHOP * has(s, 0, "workshop"))


static func _step_site(s: Sim, r: ShipRefit) -> void:
	var id := site(s)
	r.speed = 0.0
	if id == "":
		return
	var speed := work_speed(s, id)
	if r.mend != "":
		var one: Dictionary = r.slots[id]
		one.hp = minf(100.0, one.hp + MEND * speed * Sim.DT)
		return
	r.speed = speed
	var job := r.queue[0]
	job.done += Sim.DT * speed / job.time
	if job.done >= 1.0:
		job.done = 1.0
		r.queue.pop_front()
		_finish(s, r, job)


static func _finish(s: Sim, r: ShipRefit, job: Dictionary) -> void:
	var one: Dictionary = r.slots[job.slot]
	var place: String = SLOTS[job.slot].name
	var text := ""
	var was := after(s)
	match job.do:
		"build", "repair":
			one.state = "ok"
			one.hp = 100.0
			one.on = true
			_plug_in(s, one)
			if one.item == "bunks" and s.sides[0].crew.people.size() <= BEDS:
				CrewRules.add_people(s, BUNKS)
		"clear":
			var steel := scrap(one)
			text = "%s: the place is free. %d Steel." % [place, steel]
			if one.find != "":
				var goods: Dictionary = FINDS[one.find]
				steel += goods.steel
				s.sides[0].fuel += goods.fuel
				text = "%s: the place is free, and there were %s." % [place, goods.name]
			one.state = "empty"
			one.item = ""
			one.hp = 0.0
			one.find = ""
			SalvageRules.give(s, steel, "ship", "", {"slot": job.slot})
		"open":
			one.state = "junk"
			one.find = _find(s, job.slot)
			text = "%s: the door is open." % place
			text += " Scrap, and %s. Clear them." % FINDS[one.find].name if one.find != "" else " Only scrap. Clear them."
	refresh(s)
	if job.do in ["build", "repair"]:
		text = _done_words(s, job.slot, was)
	s.emit("refit", {"slot": job.slot, "do": job.do, "item": job.item, "text": text})


const DONE := {
	"sick_bay": "hurt people get well 6 times faster", "workshop": "equipment is built and repaired 50% faster", "bunks": "4 more people live on board",
	"generator": "3 more power. Give it to a system on the Power screen", "tanks": "planes fly 30% longer", "stores": "room for 4 more units, and planes are ready faster",
	"smelter": "it makes 6 Steel a minute", "old_engine": "it pushes 170 t at full speed", "big_engine": "it pushes 340 t at full speed",
	"light_gun": "the ship can shoot again", "heavy_gun": "large shells with a long range", "flak": "it shoots down missiles and planes near the ship",
	"launcher": "build cruise missiles in the Hangar", "tubes": "the ship can fire torpedoes", "plates": "the ship takes 20% less damage", "armour": "the ship takes 35% less damage",
}


## The message when a thing is ready: what the ship can do now, and what works less well for it. was: after() before that.
static func _done_words(s: Sim, slot: String, was: Dictionary) -> String:
	var one: Dictionary = of(s, 0).slots[slot]
	var name: String = ITEMS[one.item].name
	var now := after(s)
	if one.stop == "power":
		return "%s ready, but it has no power. Take some from a system on the Power screen." % name
	if one.stop == "fuel":
		return "%s ready, but there is no Fuel for it." % name
	var better: PackedStringArray = []
	var worse: PackedStringArray = []
	for key: String in now.rate:
		var a := number(s, key, was.rate[key])
		var b := number(s, key, now.rate[key])
		if a != b:
			var words: Array = {"engine": ["the ship is faster:", "The ship is slower:"], "radar": ["the ship sees", "The ship sees less:"], "guns": ["the guns load faster:", "The guns load slower:"], "repair": ["repair is faster:", "Repair is slower:"]}[key]
			(better if b > a else worse).append("%s %s" % [words[int(b < a)], step_words(key, a, b)])
	if DONE.has(one.item):
		better.insert(0, DONE[one.item])
	var out := name + " ready"
	for i in better.size():
		out += ": " + better[i] if i == 0 else ". " + better[i].substr(0, 1).to_upper() + better[i].substr(1)
	for words in worse:
		out += ". " + words
	if not one.manned:
		out += ". It works at half: too few %s" % MANY[ITEMS[one.item].crew.keys()[0]]
	return out + "."


## What lies behind the door: fixed for each war, and it takes no random number from it.
static func _find(s: Sim, slot: String) -> String:
	var keys: Array = FINDS.keys() + [""]
	return keys[absi(hash("%s %d" % [slot, s._sky])) % keys.size()]


# ---------- damage ----------

## The damage that is left after the plates. They wear off.
static func armour(s: Sim, c: Ent, dmg: float) -> float:
	var r := of(s, c.side)
	if r == null or not HULL.has(r.slots.hull.item) or r.slots.hull.state != "ok":
		return dmg
	var item: String = r.slots.hull.item
	var out: float = dmg * (1.0 - HULL[item] * works(s, "hull"))
	hurt(s, "hull", dmg * WEAR)
	return out


## A hit on a system also hits one of the things next to it. blow: damage of the whole hit. along: the place of the hit, or NAN.
static func hit(s: Sim, c: Ent, key: String, n: float, blow: float, along: float) -> void:
	var r := of(s, c.side)
	if r == null:
		return
	var near: Array[String] = []
	for id: String in r.slots:
		if SLOTS[id].part == key and r.slots[id].state == "ok":
			near.append(id)
	if near.is_empty():
		return
	var id := near[mini(floori(s.rnd() * near.size()), near.size() - 1)]
	if not is_nan(along):
		for other in near:
			if absf(ShipSlots.AT[other].box[0] - along) < absf(ShipSlots.AT[id].box[0] - along):
				id = other
	hurt(s, id, 45.0 + s.rnd() * 75.0 if blow >= BLOW else minf(n * 1.2, MOST))


static func hurt(s: Sim, id: String, n: float) -> void:
	var one: Dictionary = of(s, 0).slots[id]
	if one.state != "ok":
		return
	one.hp -= n * TOUGH.get(one.item, 1.0)
	if one.hp <= 0.0:
		_lose(s, id)
	elif one.item == "tanks" and n > 5.0:
		_set_fire(s, SLOTS[id].place, SLOTS[id].part)


## A fire at this place. It never destroys a thing.
static func burn(s: Sim, place: String, heat: float) -> void:
	var r := of(s, 0)
	if r == null:
		return
	for id: String in r.slots:
		var one: Dictionary = r.slots[id]
		if one.state == "ok" and SLOTS[id].place == place and one.hp > CrewRules.FIRE_LEAVES:
			one.hp = maxf(CrewRules.FIRE_LEAVES, one.hp - CrewRules.FIRE_HARM * heat * Sim.DT)


static func _set_fire(s: Sim, place: String, key: String) -> void:
	var crew := s.sides[0].crew
	if crew == null or crew.fires.has(place):
		return
	crew.fires[place] = {"key": key, "heat": CrewRules.FIRE_START, "since": s.t}
	s.emit("fire", {"place": place, "key": key})


static func _lose(s: Sim, id: String) -> void:
	var one: Dictionary = of(s, 0).slots[id]
	var item: String = one.item
	one.state = "wreck"
	one.hp = 0.0
	one.stop = ""
	var r := of(s, 0)
	for job in r.queue.duplicate(): # somebody took it apart just now
		if job.slot == id:
			r.queue.erase(job)
	var text := "%s: %s destroyed. %s." % [SLOTS[id].name, ITEMS[item].name.to_lower(), LOST[item]]
	if item == "magazine" or item == "tanks":
		text = "%s: the %s!" % [SLOTS[id].name, "magazine explodes" if item == "magazine" else "fuel tanks explode"]
		var c := s.carrier(0)
		c.hp -= BLAST if item == "magazine" else BLAST / 3.0
		_set_fire(s, SLOTS[id].place, SLOTS[id].part)
		if s.sides[0].crew != null:
			for p in s.sides[0].crew.people:
				if p.place == SLOTS[id].place and p.to == "" and p.alive() and not CrewRules.away(s, p):
					CrewRules._wound(s, p, 25.0 + s.rnd() * 30.0)
	s.emit("refit_lost", {"slot": id, "item": item, "text": text})
	refresh(s)
