class_name ShipBrain
extends RefCounted
## How the computer builds the ship when it plays the side of the player: only for tests, and to see if the prices are right.

## In this order. It waits for the Steel of the first one that is possible. [place, thing] or [place, "mark", upgrade].
const PLANS := {
	"none": [
		["port_room", "sick_bay"], ["bow_mount", "tubes"], ["deck_mount", "launcher"], ["star_room", "workshop"], ["hull", "plates"], ["aft_star", "generator"],
		["bow_gun", "heavy_gun"], ["engine", "big_engine"], ["fore_star", "magazine"], ["aft_port", "stores"], ["fore_port", "bunks"], ["hull", "armour"], # when the plates are gone, see below
	],
	"gun": [
		["port_room", "sick_bay"], ["bow_mount", "tubes"], ["deck_mount", "launcher"], ["star_room", "workshop"], ["hull", "plates"], ["aft_star", "generator"],
		["bow_gun", "heavy_gun"], ["bow_gun", "mark", "twin_gun"], ["star_room", "mark", "shell_shop"], ["engine", "big_engine"], ["engine", "mark", "race_engine"],
		["fore_star", "magazine"], ["fore_port", "bunks"], ["aft_port", "stores"], ["aft_port", "mark", "assembly"], ["hull", "armour"],
	],
	"plane": [
		["port_room", "sick_bay"], ["aft_port", "stores"], ["deck_mount", "launcher"], ["aft_port", "mark", "flight_store"], ["bow_mount", "mast"], ["star_room", "workshop"], ["hull", "plates"], ["aft_star", "generator"],
		["bow_mount", "mark", "search_radar"], ["bow_gun", "heavy_gun"], ["bow_gun", "mark", "long_gun"], ["engine", "big_engine"], ["fore_star", "tanks"], ["fore_star", "mark", "plane_tanks"], ["fore_port", "bunks"], ["hull", "armour"],
	],
	"yard": [
		["port_room", "sick_bay"], ["bow_mount", "tubes"], ["star_room", "workshop"], ["star_room", "mark", "dock_shop"], ["deck_mount", "launcher"], ["aft_port", "stores"], ["aft_port", "mark", "assembly"], ["hull", "plates"], ["aft_star", "generator"],
		["bow_gun", "heavy_gun"], ["engine", "big_engine"], ["engine", "mark", "tug_engine"], ["fore_star", "tanks"], ["fore_star", "mark", "ship_tanks"], ["fore_port", "bunks"], ["hull", "armour"],
	],
}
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
	if not r.queue.is_empty(): # the new thing needs Steel as soon as the old one is gone
		return r.queue[0].do == "clear" and r.queue[0].item != ""
	var fight := s.t > Rules.LAST_BATTLE - 150.0 or not s.shielded(s.carrier(1)) # no time to change the gun or the engine
	for id: String in r.slots: # what is lost comes first
		if r.slots[id].state == "wreck":
			return _want(s, id, "repair", "")
	for row: Array in PLANS[plan_of(s)]:
		var one: Dictionary = r.slots[row[0]]
		if row[1] == "mark":
			if one.item != RefitRules.MARKS[row[2]].item or one.state != "ok" or one.mark == row[2] or fight and one.item in ["heavy_gun", "big_engine"]:
				continue
			return _want(s, row[0], "mark", row[2])
		if one.state == "ok" and (one.item == row[1] or one.item == "armour"):
			continue
		if one.state == "locked":
			return _want(s, row[0], "open", "")
		if one.state == "junk":
			return _want(s, row[0], "clear", "")
		var d: Dictionary = RefitRules.ITEMS[row[1]]
		if d.needs != "" and not s.islands.any(func(i: Island) -> bool: return i.owner == 0 and i.res == d.needs):
			continue
		if one.state == "ok": # something older stands there: it goes when all is ready for the new one
			if fight:
				continue
			if s.sides[0].steel + RefitRules.scrap(one) < d.steel + 1.0 or s.t - s.carrier(0).hurt < 30.0:
				return false
			return _want(s, row[0], "clear", "")
		if row[1] == "plates" and RefitRules.can(s, "hull", "build", "armour") == "":
			return _want(s, "hull", "build", "armour")
		return _want(s, row[0], "build", row[1])
	return false


## The plan for this war: one for each role. "none" buys no upgrades.
static func plan_of(s: Sim) -> String:
	var plan := s.sides[0].refit.plan
	return plan if PLANS.has(plan) else RefitRules.ROLES.keys()[absi(hash(s._sky)) % RefitRules.ROLES.size()]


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
