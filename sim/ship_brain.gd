class_name ShipBrain
extends RefCounted
## How the computer builds the ship when it plays the side of the player: only for tests, and to see if the prices are right.

## In this order. It waits for the Steel of the first one that is possible.
const PLAN := [
	["port_room", "sick_bay"], ["bow_mount", "tubes"], ["deck_mount", "launcher"], ["star_room", "workshop"], ["hull", "plates"], ["aft_star", "generator"],
	["bow_gun", "heavy_gun"], ["engine", "big_engine"], ["fore_star", "magazine"], ["aft_port", "stores"], ["fore_port", "bunks"], ["hull", "armour"], # when the plates are gone, see below
]
const FAR := 750.0 ## it does not go further for a wreck
const DANGER := 420.0 ## an enemy this near to the wreck


## Returns true when it needs Parts for the ship: then it builds no units.
static func think(s: Sim) -> bool:
	var r := s.sides[0].refit
	if r == null:
		return false
	if not r.queue.is_empty(): # the new thing needs Parts as soon as the old one is gone
		return r.queue[0].do == "clear" and r.queue[0].item != ""
	var fight := s.t > Rules.LAST_BATTLE - 150.0 or not s.shielded(s.carrier(1)) # no time to change the gun or the engine
	for id: String in r.slots: # what is lost comes first
		if r.slots[id].state == "wreck":
			return _want(s, id, "repair", "")
	for row: Array in PLAN:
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
		if one.state == "ok": # something older stands there: it goes when all is ready for the new one
			if fight:
				continue
			if r.steel + RefitRules.scrap(one) < d.steel + 1.0 or s.t - s.carrier(0).hurt < 30.0:
				return false
			if s.sides[0].parts < d.parts:
				return true
			return _want(s, row[0], "clear", "")
		if row[1] == "plates" and RefitRules.can(s, "hull", "build", "armour") == "":
			return _want(s, "hull", "build", "armour")
		return _want(s, row[0], "build", row[1])
	return false


static func _want(s: Sim, slot: String, do: String, item: String) -> bool:
	var no := RefitRules.order(s, slot, do, item)
	return no == "Not enough Parts."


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
