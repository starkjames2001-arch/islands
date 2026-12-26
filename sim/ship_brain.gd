class_name ShipBrain
extends RefCounted
## How the computer builds the ship when it plays the side of the player: only for tests, and to see if the prices are right.

## The equipment, in this order. It waits for the Steel of the first one that is possible.
const PLANS := {
	"none": [
		["port_room", "sick_bay"], ["bow_mount", "tubes"], ["deck_mount", "launcher"], ["star_room", "workshop"], ["hull", "plates"], ["aft_star", "generator"],
		["engine", "big_engine"], ["bow_gun", "heavy_gun"], ["fore_star", "magazine"], ["aft_port", "stores"], ["fore_port", "bunks"], ["hull", "armour"], # when the plates are gone, see below
	],
	"gun": [
		["port_room", "sick_bay"], ["bow_mount", "tubes"], ["star_room", "workshop"], ["deck_mount", "mast"], ["hull", "plates"], ["aft_star", "generator"],
		["engine", "big_engine"], ["bow_gun", "heavy_gun"], ["fore_star", "magazine"], ["fore_port", "bunks"], ["aft_port", "stores"], ["hull", "armour"],
	],
	"plane": [
		["port_room", "sick_bay"], ["bow_mount", "tubes"], ["aft_port", "stores"], ["deck_mount", "mast"], ["star_room", "workshop"], ["hull", "plates"], ["aft_star", "generator"],
		["engine", "big_engine"], ["bow_gun", "heavy_gun"], ["fore_star", "magazine"], ["fore_port", "tanks"], ["hull", "armour"],
	],
	"yard": [
		["port_room", "sick_bay"], ["bow_mount", "tubes"], ["star_room", "workshop"], ["deck_mount", "launcher"], ["hull", "plates"], ["aft_port", "stores"], ["aft_star", "generator"],
		["engine", "big_engine"], ["bow_gun", "heavy_gun"], ["fore_star", "magazine"], ["fore_port", "stores"], ["hull", "armour"],
	],
}
## The upgrades of each plan, the best first. It buys them with Steel that it does not need for units.
const MARKS := {
	"none": [],
	"gun": ["shell_shop", "twin_gun", "gun_radar", "race_engine"],
	"plane": ["flight_store", "search_radar", "long_gun", "plane_tanks"],
	"yard": ["dock_shop", "assembly", "tug_engine", "ship_tanks"],
}
const PLANES := 6 ## attack planes of a plane ship
const SPARE_STEEL := 14.0 ## stays after an upgrade
## Who gets the next unit of power, after one for each system.
const POWER_FIGHT := ["guns", "engine", "guns", "repair", "guns", "repair", "repair", "engine", "radar", "radar", "engine", "radar"]
const POWER_CALM := ["engine", "repair", "guns", "radar", "repair", "guns", "repair", "radar", "engine", "guns", "radar", "engine"]
const TEACH := {"gunner": ["soldier", "pilot"], "engineer": ["soldier", "pilot"], "deck": ["soldier"]} ## who learns the job that is short
const SPARE := {"soldier": 5, "pilot": 3} ## so many stay
const FAR := 750.0 ## it does not go further for a wreck
const DANGER := 420.0 ## an enemy this near to the wreck


## Returns true when it saves Steel for the ship: then it builds no units.
static func think(s: Sim) -> bool:
	var r := s.sides[0].refit
	if r == null:
		return false
	_teach(s)
	_power(s)
	_fire_far(s)
	_use_role(s)
	if not r.queue.is_empty(): # the new thing needs Steel as soon as the old one is gone
		return r.queue[0].do == "clear" and r.queue[0].item != ""
	var fight := s.t > Rules.LAST_BATTLE - 150.0 or not s.shielded(s.carrier(1)) # no time to change the gun or the engine
	for id: String in r.slots: # what is lost comes first
		if r.slots[id].state == "wreck":
			return _want(s, id, "repair", "")
	if _upgrade(s, fight):
		return false
	for row: Array in PLANS[plan_of(s)]:
		var one: Dictionary = r.slots[row[0]]
		if one.state == "ok" and (one.item == row[1] or one.item == "armour"):
			continue
		if one.state == "locked":
			return _want(s, row[0], "open", "")
		if one.state == "junk":
			return _want(s, row[0], "clear", "")
		var d: Dictionary = RefitRules.ITEMS[row[1]]
		if d.needs != "" and not s.islands.any(func(i: Island) -> bool: return i.owner == 0 and i.res == d.needs):
			continue
		if row[1] == "armour" and RefitRules.stats(s, "hull", "armour").speed < 0.6:
			continue
		if one.state == "ok": # something older stands there: it goes when all is ready for the new one
			if fight:
				continue
			if s.sides[0].steel + RefitRules.scrap(one) < d.steel + 1.0 or s.t - s.carrier(0).hurt < 30.0:
				return false
			return _want(s, row[0], "clear", "")
		if row[1] == "plates" and RefitRules.stats(s, "hull", "armour").speed >= 0.6 and RefitRules.can(s, "hull", "build", "armour") == "":
			return _want(s, "hull", "build", "armour")
		return _want(s, row[0], "build", row[1])
	return false


## The plan for this war: one for each role. "none" buys no upgrades, "gun0" builds the same things as "gun" without upgrades.
static func plan_of(s: Sim) -> String:
	var plan := s.sides[0].refit.plan.trim_suffix("0")
	return plan if PLANS.has(plan) else RefitRules.ROLES.keys()[absi(hash(s._sky)) % RefitRules.ROLES.size()]


## Returns true when the engineers got a new upgrade to do.
static func _upgrade(s: Sim, fight: bool) -> bool:
	var slots := s.sides[0].refit.slots
	if s.sides[0].refit.plan.ends_with("0"):
		return false
	for key: String in MARKS[plan_of(s)]:
		var item: String = RefitRules.MARKS[key].item
		if fight and item in ["heavy_gun", "big_engine"]:
			continue
		for id: String in slots:
			if slots[id].item != item or slots[id].state != "ok" or slots[id].mark == key:
				continue
			if s.sides[0].steel >= RefitRules.price("mark", key, slots[id], RefitRules.marks(s)).steel + SPARE_STEEL and RefitRules.order(s, id, "mark", key) == "":
				return true
	return false


## The systems share their power like a careful player does it.
static func _power(s: Sim) -> void:
	var c := s.carrier(0)
	var left: int = c.power_max - c.sys.size()
	for id: String in RefitRules.SLOTS: # equipment that stopped gets its units back
		var one: Dictionary = s.sides[0].refit.slots[id]
		if one.stop == "power" and one.state == "ok":
			left -= int(RefitRules._num("power", one.item, one.mark))
	if left < 0:
		return
	var now := {}
	for key: String in c.sys:
		now[key] = 1
	for key: String in POWER_FIGHT if s.t - c.hurt < 20.0 or c.aim != 0 or s.last_battle else POWER_CALM:
		if left > 0 and now[key] < 4:
			now[key] += 1
			left -= 1
	for key: String in c.sys:
		c.sys[key].power = now[key]


## Salvos at far targets that somebody sees, like a player does it on the map.
static func _fire_far(s: Sim) -> void:
	var c := s.carrier(0)
	if c.gun_load > 0.0 or c.aim != 0 or c.gun == "none" or not s.salvo.is_empty():
		return
	var best: Ent = null
	for e in SpotRules.ground_foes(s, 0):
		if e.type in ["carrier", "tower", "flak", "gunboat", "tank"] and c.dist_to(e) < c.spec.far and not s.shielded(e) and s.seen(0, e) \
				and (best == null or (e.type == "carrier") > (best.type == "carrier") or best.type != "carrier" and c.dist_to(e) < c.dist_to(best)):
			best = e
	if best != null:
		s.spot_fire(0, best.id)


## A plane ship has more attack planes and sends them again as soon as they are ready. A yard ship keeps its queue full.
static func _use_role(s: Sim) -> void:
	var c := s.carrier(0)
	var plan := plan_of(s)
	var me := s.sides[0]
	if plan == "yard" and s.sides[0].refit.role == "yard" and c.queue.size() < 2 and me.steel > 45.0 and s.count(0) < SupplyRules.MOST - 8:
		s.train(c, "gunboat" if s.count(0, "gunboat") * 2 < s.count(0, "tank") else "tank")
	if plan != "plane" or RefitRules.count(s.sides[0].refit, "stores") == 0:
		return
	if s.count(0, "striker") + c.queue.filter(func(q: Dictionary) -> bool: return q.type == "striker").size() < PLANES and c.queue.size() < 2 and me.steel > 16.0:
		s.train(c, "striker")
	var ready: Array = s.own_units[0].filter(func(u: Ent) -> bool: return u.type == "striker" and u.deck and u.ph == "" and u.order.t == "idle" and u.ammo >= u.spec.ammo)
	if ready.size() < 2:
		return
	var best: Ent = null
	for e in s.foe_units(0): # no buildings: their guns cost too many planes
		if not e.flies and not e.deck and c.dist_to(e) < 600.0 and not s.shielded(e) and s.seen(0, e) and (best == null or c.dist_to(e) < c.dist_to(best)):
			best = e
	var foe := s.carrier(1)
	if not s.shielded(foe) and c.dist_to(foe) < 900.0 and s.seen(0, foe):
		best = foe
	if best != null:
		s.order(ready, {"t": "attack", "target": best.id})


## Too few people for the equipment: somebody from another job learns it.
static func _teach(s: Sim) -> void:
	var crew := s.sides[0].crew
	if crew == null or s.sides[0].men < 8.0 or crew.people.any(func(p: Person) -> bool: return p.learns > 0.0):
		return
	var all := CrewRules.posts(s)
	for job: String in TEACH:
		if all[job].need <= all[job].filled or CrewRules.missing(crew, job) > 0 or crew.people.any(func(p: Person) -> bool: return p.job == job and p.alive() and not CrewRules.fit(p)):
			continue
		for from: String in TEACH[job]:
			if all[from].people <= SPARE[from]:
				continue
			for p in crew.people:
				if p.job == from and CrewRules.change_job(s, p.id, job) == "":
					return


static func _want(s: Sim, slot: String, do: String, item: String) -> bool:
	var no := RefitRules.order(s, slot, do, item)
	return "Steel short" in no


## A wreck that is worth the way now, or {}.
static func next_wreck(s: Sim, c: Ent) -> Dictionary:
	var best := {}
	var near := FAR
	for one in s.wrecks:
		if not one.known or one.found >= 1.0 or c.dist_xz(one.x, one.z) >= near:
			continue
		var safe := true
		for u: Ent in s.own_units[1]:
			if u.base.dmg > 0.0 and not u.deck and u.dist_xz(one.x, one.z) < DANGER and s.seen(0, u):
				safe = false
				break
		if safe:
			near = c.dist_xz(one.x, one.z)
			best = one
	return best
