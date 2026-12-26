class_name RefitRules
extends RefCounted
## Shipbuilding: the player starts with a wreck and fills its places with equipment. Only side 0 has it (sides[0].refit);
## the enemy has null and always works at the normal rates. Design: docs/REFIT.md. Where the places are on the ship: ship/slots.gd.

## kind: what fits. place: where the engineers stand, a key of CrewRules.PLACES. part: a hit on this system can damage it.
## start: [state, item] at the beginning of a war.
const SLOTS := {
	"port_room": {"name": "Port room", "kind": "room", "place": "sick_bay", "part": "repair", "start": ["junk", ""]},
	"star_room": {"name": "Starboard room", "kind": "room", "place": "workshop", "part": "repair", "start": ["locked", ""]},
	"aft_port": {"name": "Aft bay, port", "kind": "bay", "place": "main_deck", "part": "engine", "start": ["empty", ""]},
	"aft_star": {"name": "Aft bay, starboard", "kind": "bay", "place": "main_deck", "part": "engine", "start": ["junk", ""]},
	"fore_port": {"name": "Forward bay, port", "kind": "bay", "place": "main_deck", "part": "guns", "start": ["locked", ""]},
	"fore_star": {"name": "Forward bay, starboard", "kind": "bay", "place": "main_deck", "part": "guns", "start": ["empty", ""]},
	"engine": {"name": "Engine bed", "kind": "engine", "place": "engine_room", "part": "engine", "start": ["ok", "old_engine"]},
	"bow_gun": {"name": "Gun ring", "kind": "gun", "place": "bow", "part": "guns", "start": ["ok", "light_gun"]},
	"bow_mount": {"name": "Bow mount", "kind": "mount", "place": "bow", "part": "guns", "start": ["empty", ""]},
	"deck_mount": {"name": "Deck mount", "kind": "mount", "place": "deck", "part": "guns", "start": ["empty", ""]},
	"roof_mount": {"name": "Roof mount", "kind": "mount", "place": "bridge", "part": "radar", "start": ["ok", "flak"]},
	"hull": {"name": "Hull sides", "kind": "hull", "place": "dock", "part": "", "start": ["empty", ""]},
}

## fits: kinds of places. steel, parts: the price. time: seconds for 2 engineers. weight: tonnes. power: units of power that it takes
## (less than 0: it gives power). crew: {job: people} who must work there. needs: "" or the kind of an island that you must hold.
## fuel: used each minute. max: how many on the ship.
const ITEMS := {
	"sick_bay": {"name": "Sick bay", "fits": ["room"], "steel": 8.0, "parts": 4.0, "time": 30.0, "weight": 10.0, "power": 0, "crew": {}, "needs": "", "fuel": 0.0, "max": 1, "text": "Hurt people get well 6 times faster. Without it they lie in their cabins."},
	"workshop": {"name": "Workshop", "fits": ["room", "bay"], "steel": 12.0, "parts": 6.0, "time": 40.0, "weight": 20.0, "power": 1, "crew": {"engineer": 1}, "needs": "", "fuel": 0.0, "max": 1, "text": "Engineers build and repair 50% faster."},
	"bunks": {"name": "Bunks", "fits": ["room", "bay"], "steel": 14.0, "parts": 4.0, "time": 35.0, "weight": 12.0, "power": 0, "crew": {}, "needs": "food", "fuel": 0.0, "max": 1, "text": "4 more people: an engineer, a gunner, a pilot and a soldier."},
	"generator": {"name": "Generator", "fits": ["bay"], "steel": 14.0, "parts": 6.0, "time": 40.0, "weight": 35.0, "power": -3, "crew": {}, "needs": "fuel", "fuel": 1.5, "max": 2, "text": "3 more units of power. It burns Fuel."},
	"tanks": {"name": "Fuel tanks", "fits": ["bay"], "steel": 10.0, "parts": 2.0, "time": 30.0, "weight": 40.0, "power": 0, "crew": {}, "needs": "fuel", "fuel": 0.0, "max": 1, "text": "Planes fly 30% longer. The tanks burn when they are hit."},
	"magazine": {"name": "Magazine", "fits": ["bay"], "steel": 12.0, "parts": 6.0, "time": 35.0, "weight": 40.0, "power": 0, "crew": {"gunner": 1}, "needs": "parts", "fuel": 0.0, "max": 1, "text": "All guns load 25% faster. It explodes when it is destroyed."},
	"stores": {"name": "Vehicle store", "fits": ["bay"], "steel": 12.0, "parts": 4.0, "time": 35.0, "weight": 30.0, "power": 0, "crew": {"deck": 1}, "needs": "", "fuel": 0.0, "max": 2, "text": "Room for 4 more units on board, and planes are ready faster."},
	"smelter": {"name": "Smelter", "fits": ["bay"], "steel": 10.0, "parts": 8.0, "time": 45.0, "weight": 45.0, "power": 2, "crew": {"engineer": 1}, "needs": "parts", "fuel": 1.0, "max": 1, "text": "Makes 4 Steel each minute from scrap. It burns Fuel."},
	"old_engine": {"name": "Old engine", "fits": ["engine"], "steel": 10.0, "parts": 6.0, "time": 40.0, "weight": 60.0, "power": 0, "crew": {}, "needs": "", "fuel": 0.0, "max": 1, "text": "It runs. That is all that anybody can say about it."},
	"big_engine": {"name": "Large engine", "fits": ["engine"], "steel": 34.0, "parts": 16.0, "time": 90.0, "weight": 90.0, "power": 1, "crew": {"engineer": 1}, "needs": "fuel", "fuel": 3.0, "max": 1, "text": "Pushes much more weight. It burns a lot of Fuel."},
	"light_gun": {"name": "Light gun", "fits": ["gun"], "steel": 12.0, "parts": 6.0, "time": 45.0, "weight": 30.0, "power": 0, "crew": {"gunner": 1}, "needs": "", "fuel": 0.0, "max": 1, "text": "An old deck gun. It hits less hard than the gun of the enemy carrier."},
	"heavy_gun": {"name": "Heavy gun", "fits": ["gun"], "steel": 34.0, "parts": 14.0, "time": 90.0, "weight": 90.0, "power": 1, "crew": {"gunner": 2}, "needs": "parts", "fuel": 0.0, "max": 1, "text": "Large shells with a long range. Very heavy."},
	"flak": {"name": "Anti-air gun", "fits": ["mount"], "steel": 10.0, "parts": 5.0, "time": 30.0, "weight": 12.0, "power": 0, "crew": {"gunner": 1}, "needs": "", "fuel": 0.0, "max": 3, "text": "Shoots down missiles and planes near the ship."},
	"launcher": {"name": "Missile launcher", "fits": ["mount"], "steel": 20.0, "parts": 10.0, "time": 50.0, "weight": 25.0, "power": 1, "crew": {}, "needs": "parts", "fuel": 0.0, "max": 1, "text": "Lets the ship build and fire cruise missiles."},
	"tubes": {"name": "Torpedo tubes", "fits": ["mount"], "steel": 16.0, "parts": 8.0, "time": 45.0, "weight": 22.0, "power": 0, "crew": {}, "needs": "", "fuel": 0.0, "max": 1, "text": "Lets the ship fire torpedoes."},
	"mast": {"name": "Radar mast", "fits": ["mount"], "steel": 14.0, "parts": 8.0, "time": 40.0, "weight": 8.0, "power": 1, "crew": {}, "needs": "", "fuel": 0.0, "max": 1, "text": "The ship sees 35% further."},
	"plates": {"name": "Steel plates", "fits": ["hull"], "steel": 18.0, "parts": 0.0, "time": 60.0, "weight": 60.0, "power": 0, "crew": {}, "needs": "", "fuel": 0.0, "max": 1, "text": "The ship takes 20% less damage."},
	"armour": {"name": "Heavy armour", "fits": ["hull"], "steel": 40.0, "parts": 6.0, "time": 110.0, "weight": 150.0, "power": 0, "crew": {}, "needs": "parts", "fuel": 0.0, "max": 1, "text": "The ship takes 40% less damage. It makes a weak engine very slow."},
}
## The old ship of a war from before there was shipbuilding.
const OLD_WAR := {"port_room": "sick_bay", "star_room": "workshop", "engine": "big_engine", "bow_gun": "heavy_gun", "deck_mount": "launcher", "bow_mount": "tubes", "roof_mount": "flak"}

const START_STEEL := 16.0
const LIFT := {"old_engine": 170.0, "big_engine": 340.0} ## tonnes of equipment that an engine pushes at full speed. Each tonne more: slower
const CLEAR := {"time": 20.0, "steel": 5.0} ## rests give steel
const OPEN := {"time": 15.0}
const REPAIR := 0.5 ## part of the price for the same thing again


static func start(s: Sim, old_war := false) -> void:
	var r := ShipRefit.new()
	r.steel = START_STEEL
	for id: String in SLOTS:
		var first: Array = SLOTS[id].start
		if old_war:
			first = ["ok", OLD_WAR[id]] if OLD_WAR.has(id) else ["empty", ""]
		r.slots[id] = {"state": first[0], "item": first[1], "hp": 100.0 if first[0] == "ok" else 0.0, "on": true, "find": ""}
	s.sides[0].refit = r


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


## 0 to 1: how well the thing in this place works now.
static func works(s: Sim, id: String) -> float:
	var one: Dictionary = of(s, 0).slots[id]
	if one.state != "ok" or not one.on:
		return 0.0
	return 0.5 + 0.5 * one.hp / 100.0


## The numbers of the ship. With slot and item: as if this item stood there.
## {weight, lift, speed: 0 to 1, power: all units of power, used: by equipment, fuel: each minute, crew: {job: people}}
static func stats(s: Sim, slot := "", item := "") -> Dictionary:
	var out := {"weight": 0.0, "lift": 80.0, "speed": 1.0, "power": Rules.POWER, "used": 0, "fuel": 0.0, "crew": {}}
	var r := of(s, 0)
	for id: String in r.slots:
		var one: Dictionary = r.slots[id]
		var key: String = item if id == slot else one.item
		var runs: bool = id == slot or one.state == "ok" and one.on
		if key == "":
			continue
		var d: Dictionary = ITEMS[key]
		out.weight += d.weight
		if not runs:
			continue
		if d.power < 0:
			out.power -= d.power
		out.used += maxi(d.power, 0)
		out.fuel += d.fuel
		out.lift = maxf(out.lift, LIFT.get(key, 0.0))
		for job: String in d.crew:
			out.crew[job] = out.crew.get(job, 0) + d.crew[job]
	out.speed = clampf(out.lift / maxf(out.weight, 1.0), 0.35, 1.0)
	return out


static func price(do: String, item: String) -> Dictionary:
	match do:
		"build":
			return {"steel": ITEMS[item].steel, "parts": ITEMS[item].parts, "time": ITEMS[item].time}
		"repair":
			return {"steel": ceilf(ITEMS[item].steel * REPAIR), "parts": ceilf(ITEMS[item].parts * REPAIR), "time": ITEMS[item].time * REPAIR}
		"clear":
			return {"steel": 0.0, "parts": 0.0, "time": CLEAR.time}
	return {"steel": 0.0, "parts": 0.0, "time": OPEN.time}


## "" = the player can order this now. Else a short sentence for the player.
## do: build (item) | repair | clear (rests, a wreck, or a thing that works: some steel comes back) | open
static func can(s: Sim, slot: String, do: String, item := "") -> String:
	var r := of(s, 0)
	var one: Dictionary = r.slots[slot]
	for job in r.queue:
		if job.slot == slot:
			return "Engineers work there already."
	match do:
		"open":
			return "" if one.state == "locked" else "This door is open."
		"clear":
			return "" if one.state in ["junk", "wreck", "ok"] else "There is nothing to clear."
		"repair":
			if one.state != "wreck":
				return "There is nothing to repair."
			item = one.item
		"build":
			if one.state != "empty":
				return {"junk": "Clear the rests first.", "locked": "Open the door first.", "wreck": "Clear the wreck first.", "ok": "Remove the old equipment first."}.get(one.state, "This place is not free.")
			var d: Dictionary = ITEMS[item]
			if SLOTS[slot].kind not in d.fits:
				return "It does not fit here."
			if count(r, item) >= d.max:
				return "The ship has it already." if d.max == 1 else "The ship can carry only %d." % d.max
			if d.needs != "" and not s.islands.any(func(i: Island) -> bool: return i.owner == 0 and i.res == d.needs):
				return "Take a %s island first." % {"food": "Food", "fuel": "Fuel", "parts": "Parts"}[d.needs]
	var cost := price(do, item)
	if r.steel < cost.steel:
		return "Not enough Steel."
	if s.sides[0].parts < cost.parts:
		return "Not enough Parts."
	return ""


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
	r.steel -= cost.steel
	s.sides[0].parts -= cost.parts
	if do == "build":
		one.state = "build"
		one.item = item
		one.hp = 0.0
	r.queue.append({"slot": slot, "do": do, "item": item, "done": 0.0, "time": cost.time, "steel": cost.steel, "parts": cost.parts})
	return ""


## Stops a job. The goods that are not used come back.
static func cancel(s: Sim, slot: String) -> void:
	var r := of(s, 0)
	for job in r.queue:
		if job.slot == slot:
			r.steel += floorf(job.steel * (1.0 - job.done))
			s.sides[0].parts += floorf(job.parts * (1.0 - job.done))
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
	of(s, 0).slots[slot].on = on


# ---------- one step ----------

static func step(s: Sim) -> void:
	var r := of(s, 0)
	if r == null or r.queue.is_empty():
		return
	var job := r.queue[0]
	job.done += Sim.DT / job.time # TODO: only when engineers are there, and with their speed
	if job.done >= 1.0:
		r.queue.pop_front()
		_finish(s, r, job)


static func _finish(s: Sim, r: ShipRefit, job: Dictionary) -> void:
	var one: Dictionary = r.slots[job.slot]
	match job.do:
		"build", "repair":
			one.state = "ok"
			one.hp = 100.0
			one.on = true
		"clear":
			r.steel += CLEAR.steel if one.item == "" else floorf(ITEMS[one.item].steel * (0.6 if one.state == "ok" else 0.3))
			one.state = "empty"
			one.item = ""
			one.hp = 0.0
		"open":
			one.state = "junk"
	s.emit("refit", {"slot": job.slot, "do": job.do, "item": job.item})
