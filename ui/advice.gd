class_name UiAdvice
extends RefCounted
## The goals after the first lessons. They say what an island needs before the next attack, and which island comes next.
## Without them a new player keeps his Steel, sends all tanks to the strongest enemy, and loses every island (docs/UX.md).

const GUNS := 3 ## gun towers on each island
const HOUSES := 2 ## houses on each island, while people are missing
const FEW_MEN := 12.0 ## less Manpower than this is few
const KEEP := 20.0 ## Steel that stays for tanks before houses come
const LEAST := 4 ## tanks and teams of soldiers for an attack
const FULL := 10 ## and nobody has to wait for more than these
const MORE := 1.3 ## our strength against theirs
const HIDDEN := 2.0 ## strength of the units there, when the player does not see them now
const OLD := 150.0 ## seconds after that a look at an island is too old for an attack
const RICH := 60.0 ## so much Steel must work: more tanks, more on the ship
const ARMY := 10 ## tanks and teams, when there is enough of all
const SHOWN := 100.0 ## seconds that one advice stays
const AWAY := 200.0 ## and then the player does not hear it again for this time
const STEPS := ["next", "farm", "six", "kettle"]


## The advice in place of this step, or the step itself, with its island.
static func look(g: UiGoals, s: Dictionary, u: Ui) -> Dictionary:
	if not u.sim is Sim or s.id not in STEPS:
		return s
	for one: Dictionary in [_guns(u), _army(g, u), _houses(u)]:
		if not one.is_empty() and _fresh(g, one.id, u.sim.t):
			return one
	if s.id == "next":
		return s
	for one: Dictionary in [_upgrade(g, u), _ship(u)]:
		if not one.is_empty() and _fresh(g, one.id, u.sim.t):
			return one
	var at := target(s, u)
	if at == null or at.owner == 0:
		return s
	var need := wants(u, at)
	var army := g._tanks(u)
	var on_way := army.filter(func(q: Ent) -> bool: return g._goes_to(u, q, at.id)).size()
	if on_way < LEAST:
		if _dark(u, at) and u.sim.count(0, "scout") > 0 and _fresh(g, "scout_" + at.id, u.sim.t):
			return {"id": "scout_" + at.id, "isle": at.id, "do": "scout", "text": "Scout %s before you attack: open the map (key {to_map})" % at.name, "map": "Click %s, then click Scout it" % at.name,
				"why": "You do not know its guns and tanks. A scout plane shows them"}
		if army.size() < need:
			var one := _tanks(u, at, army.size(), need)
			if _fresh(g, "tanks", u.sim.t):
				return one
	var out := s.duplicate()
	out.isle = at.id
	if s.id != "kettle" and at.id != s.get("isle", ""):
		out.text = "Take %s next" % at.name
		out.map = "Take %s next: click it, then click Send" % at.name
	var foe := strength(u, at)
	if foe > 0.0 and army.size() > 0:
		out.why = "%s. You have %d units for it" % [_about(u, at), army.size()]
	return out


## One advice does not stay for ever, and comes back later.
static func _fresh(g: UiGoals, id: String, t: float) -> bool:
	var since: float = t - g._began.get(id, t)
	if since > SHOWN + AWAY:
		g._began.erase(id)
		return true
	return since <= SHOWN


## The island without enough guns that is nearest to the enemy.
static func _guns(u: Ui) -> Dictionary:
	var best: Island = null
	for i: Island in u.sim.islands:
		if i.owner == 0 and _count(u, i, "tower") < GUNS and u.sim.why_no_build(0, i, "tower") == "" and (best == null or i.x > best.x):
			best = i
	if best == null:
		return {}
	var n := GUNS - _count(u, best, "tower")
	var what := "a gun tower" if n == 1 else "%d gun towers" % n
	return {"id": "guns_" + best.id, "isle": best.id, "do": "tower", "text": "Build %s on %s, on the map (key {to_map})" % [what, best.name], "map": "Click %s and build %s" % [best.name, what],
		"why": "You have %d Steel. A gun tower takes %d and needs no people" % [u.me().steel, Rules.BUILDINGS.tower.steel]}


static func _houses(u: Ui) -> Dictionary:
	var me: Object = u.me()
	if me.men >= FEW_MEN or me.steel < KEEP:
		return {}
	for i: Island in u.sim.islands:
		if i.owner == 0 and _count(u, i, "pump") > 0 and _count(u, i, "house") < HOUSES and u.sim.why_no_build(0, i, "house") == "":
			return {"id": "house_" + i.id, "isle": i.id, "do": "house", "text": "Build a house on %s, on the map (key {to_map})" % i.name, "map": "Click %s and build a house" % i.name,
				"why": "You have only %d Manpower. Each house gives %d more each minute" % [me.men, SiteRules.HOUSE_MEN]}
	return {}


## Things on the ship wait for an upgrade. The Steel for tanks stays.
static func _upgrade(g: UiGoals, u: Ui) -> Dictionary:
	if u.refit() == null or not u.refit().queue.is_empty() or u.me().steel < RefitRules.MARK.steel + KEEP or RefitRules.marks(u.sim) >= RefitRules.MARKS_MAX or g.best_mark(u) == "":
		return {}
	return g.steps[g._at("mark")]


## Much Steel, and a free place on the ship
static func _ship(u: Ui) -> Dictionary:
	if u.refit() == null or not u.refit().queue.is_empty() or u.me().steel < RICH or not u.refit().slots.values().any(func(q: Dictionary) -> bool: return q.state == "empty"):
		return {}
	return {"id": "ship", "do": "ship", "text": "Build one more thing on your ship: press {to_ship}", "ship": "Click a free place and choose what to build",
		"why": "You have %d Steel, and there is a free place on your ship" % u.me().steel}


## Enough of all for two more tanks now
static func _rich(u: Ui) -> bool:
	var d: Dictionary = Rules.UNITS.tank
	return u.me().steel >= RICH and u.me().men >= 2 * d.men and u.me().fuel >= 2 * d.fuel


## More tanks come before more things on the ship: they hold the islands.
static func _army(g: UiGoals, u: Ui) -> Dictionary:
	var n := ARMY - g._tanks(u).size() - u.carrier().queue.size()
	if not _rich(u) or n <= 0:
		return {}
	var what := "%d more %s" % [n, Ui.many("tank", n)]
	return {"id": "army", "do": "army", "text": "Build %s in the hangar: press {to_hangar}" % what, "hangar": "On the card Tank, click Build: you need %s" % what,
		"why": "You have %d Steel and %d Manpower. The enemy comes back with a larger group" % [u.me().steel, u.me().men]}


static func _tanks(u: Ui, at: Island, have: int, need: int) -> Dictionary:
	var d: Dictionary = Rules.UNITS.tank
	var n := need - have
	var what := "%d more %s" % [n, Ui.many("tank", n)]
	var one := {"id": "tanks", "isle": at.id, "text": "Build %s in the hangar: press {to_hangar}" % what, "hangar": "On the card Tank, click Build: you need %s" % what,
		"why": "%s. Send at least %d" % [_about(u, at), need]}
	for good: Array in [["men", "Manpower"], ["fuel", "Fuel"], ["steel", "Steel"]]:
		if u.me()[good[0]] < d[good[0]]:
			one.text = "Wait for %s, then build %s" % [good[1], what]
			one.erase("hangar")
			break
	return one


## "Saltmarsh has 2 gun towers and 3 units"
static func _about(u: Ui, at: Island) -> String:
	var guns := _towers(u, at)
	var units := _units(u, at).size()
	var words: Array[String] = []
	if guns > 0:
		words.append("%d gun %s" % [guns, Ui.many("tower", guns)])
	if units > 0:
		words.append("%d %s" % [units, Ui.many("unit", units)])
	return "%s has %s" % [at.name, " and ".join(words) if words.size() else "guns that you do not see" if _dark(u, at) else "no guns"]


## The next island: the one of this step, as long as the player can win there. Else the easiest one near his ship and his islands.
static func target(s: Dictionary, u: Ui) -> Island:
	var own: Array = u.sim.islands.filter(func(i: Island) -> bool: return i.owner == 0)
	if s.id == "kettle":
		return u.sim.island("kettle")
	var first: Island = u.sim.island(s.isle) if s.get("isle", "") != "" else null
	if first != null and (first.owner == 0 or own.size() > 0 and wants(u, first) <= LEAST + 2):
		return first
	var gone := WarLog.gone(u.sim)
	var c := u.carrier()
	var best: Island = null
	var score := INF
	for i: Island in u.sim.islands:
		if i.owner == 0 or i.id == "kettle":
			continue
		var way := i.dist_to(c)
		for q: Island in own:
			way = minf(way, i.dist_xz(q.x, q.z))
		var value := strength(u, i) + way * 0.006 - (1.0 if i.id in gone else 0.0)
		if value < score:
			score = value
			best = i
	return best


static func wants(u: Ui, at: Island) -> int:
	return clampi(ceili(strength(u, at) * MORE), LEAST, FULL)


## What the player knows of the enemies there. A gun tower counts as in Leader.threat.
static func strength(u: Ui, at: Island) -> float:
	var out := 0.0
	for q in _units(u, at):
		out += q.hp / q.hp_max
	if at.known == 1 or _dark(u, at):
		out = maxf(out, HIDDEN)
	return out + _towers(u, at) * 1.7


## Nobody of ours looked at this island for a long time.
static func _dark(u: Ui, at: Island) -> bool:
	return at.known == null or u.sim.t - at.seen_t > OLD


static func _towers(u: Ui, at: Island) -> int:
	return at.buildings.filter(func(b: Ent) -> bool: return b.side != 0 and b.type == "tower" and b.known and not at.silent.has(b.id)).size()


static func _units(u: Ui, at: Island) -> Array:
	return u.sim.foe_units(0).filter(func(q: Ent) -> bool: return q.base.dmg > 0.0 and not q.deck and not q.flies and q.type != "carrier" and at.dist_to(q) < at.r + 60.0 and u.sim.seen(0, q))


static func _count(u: Ui, at: Island, type: String) -> int:
	return at.buildings.filter(func(b: Ent) -> bool: return b.side == 0 and b.type == type).size()
