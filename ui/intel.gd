class_name UiIntel
extends RefCounted
## How strong an island is, and what to send there. For the map, the island card and the goals.
## Only what the player has seen, as he saw it last: `known`, `known_job` and the buildings that he knows.

## Tanks for 0 to 6 gun towers. Measured: 4 tanks beat 3 towers without a loss, 8 tanks beat 5 towers of a stronghold with 3 losses, 6 towers mostly stop 8 tanks.
const TANKS := [2, 2, 3, 4, 6, 8, 11]
const HARD := 4 ## with this many gun towers, planes and missiles go first


## The guns that work, the oldest first. Guns above the limit of the job are silent.
static func _working(u: Ui, i: Object) -> Array[Ent]:
	var out: Array[Ent] = []
	var ours: bool = i.known == 0
	for b: Ent in u.sim.buildings:
		if b.island != i.id or not b.known or not IsleRoles.is_gun(b.type) or (b.side == 0) != ours:
			continue
		if not ours or b.prog >= 1.0 and not i.silent.has(b.id):
			out.append(b)
	if not ours:
		out.sort_custom(func(a: Ent, b: Ent) -> bool: return a.id < b.id)
		out.resize(mini(out.size(), SiteRules.MOST.tower if i.known == -1 else IsleRoles.GUNS.get(i.known_job, 3)))
	return out


## The number of guns that work, or -1 = the player has not seen the island.
static func guns(u: Ui, i: Object) -> int:
	return -1 if i.known == null else _working(u, i).size()


## Anti-air guns cannot hit tanks.
static func towers(u: Ui, i: Object) -> int:
	return _working(u, i).filter(func(b: Ent) -> bool: return b.type == "tower").size()


## Enemy tanks and soldiers on the island that the player sees now
static func foes(u: Ui, i: Object) -> int:
	return u.sim.units.filter(func(e: Ent) -> bool: return e.side == 1 and e.lands() and Rules.dist(e.x, e.z, i.x, i.z) < i.r + 25.0 and u.sim.visible(e)).size()


## So many tanks take it.
static func need(u: Ui, i: Object) -> int:
	var n := towers(u, i)
	return TANKS[n] + ceili(foes(u, i) / 2.0) + int(i.known == 1 and i.known_job == "hold" and n > 0 and n < HARD)


## What these units are worth in tanks. Robots have no gun, and rifles are weak against a tower.
static func power(u: Ui, i: Object, units: Array[Ent]) -> float:
	var n := 0.0
	for one in units:
		n += 1.0 if towers(u, i) == 0 else 0.0 if one.kit == "robots" else 0.5 if one.type == "soldiers" else 1.0
	return n


static func words(n: int) -> String:
	return "no guns" if n == 0 else "1 gun" if n == 1 else "%d guns" % n


## One sentence for the island card: [text, is it good to send these units]
static func advice(u: Ui, i: Object, units: Array[Ent]) -> Array:
	var n := guns(u, i)
	if n < 0:
		return ["You have not seen its guns. Scout it first", false]
	var most := need(u, i)
	var hard := towers(u, i) >= HARD
	var enemies := foes(u, i)
	var head := words(n)
	head = head[0].to_upper() + head.substr(1)
	if n > 0 and towers(u, i) == 0:
		head += ", only against planes"
	if enemies > 0:
		head += " and %d enemy %s" % [enemies, Ui.many("unit", enemies)]
	if n == 0 and enemies == 0 and (units.is_empty() or units.size() >= most):
		return ["No guns: 2 tanks are enough", true]
	if units.is_empty():
		return ["%s: %s" % [head, "use planes or missiles first" if hard else "send %d tanks" % most], false]
	var force := Ui.force(units).replace(", ", " and ")
	var are := "is" if units.size() == 1 else "are"
	if power(u, i, units) >= most:
		return ["%s. %s %s" % [head, force, "can take it, with losses" if hard else are + " enough"], true]
	var robots := ", robots have no gun" if towers(u, i) > 0 and units.any(func(one: Ent) -> bool: return one.kit == "robots") else ""
	return ["%s. %s %s too few%s: %s" % [head, force, are, robots, "use planes or missiles first" if hard else "send %d more" % ceili(most - power(u, i, units))], false]


## Tanks and soldiers on their way to this island, or there already
static func going(u: Ui, id: String) -> Array[Ent]:
	return u.goals.tanks(u).filter(func(one: Ent) -> bool: return u.goals.goes_to(u, one, id))
