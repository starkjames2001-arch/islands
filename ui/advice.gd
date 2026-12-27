class_name UiAdvice
extends RefCounted
## The goals after the first lessons that say what holds an island: gun towers, enough tanks, houses, upgrades. UiNext chooses the island.
## Without them a new player keeps his Steel, sends all tanks to the strongest enemy, and loses every island (docs/UX.md).

const GUNS := 3 ## gun towers on each island. More do not work there without a Stronghold
const HOUSES := 2 ## houses on each island, while people are missing
const FEW_MEN := 12.0 ## less Manpower than this is few
const KEEP := 20.0 ## Steel that stays for tanks before houses and upgrades come
const RICH := 60.0 ## so much Steel must work: more tanks
const ARMY := 10 ## tanks and teams, when there is enough of all
const LEAST := 4 ## for an attack
const EASY := 6 ## a lesson goes on only when its island needs no more tanks than this
const SHOWN := 100.0 ## seconds that one advice stays
const AWAY := 200.0 ## and then the player does not hear it again for this time
const STEPS := ["next", "farm", "six", "kettle"]
const LONG := 120.0 ## seconds. A lesson that takes longer needs help too: the first attack on Foundry failed
const HARD := ["foundry", "pump2"]


## The advice in place of this step, or the step itself.
static func look(g: UiGoals, s: Dictionary, u: Ui) -> Dictionary:
	var stuck: bool = s.id in HARD and u.sim.t - g._began.get(s.id, u.sim.t) > LONG
	if not u.sim is Sim or s.id not in STEPS and not stuck or u.sim.sides[0].refit == null:
		return s
	for one: Dictionary in [_guns(u), _army(u), _houses(u)]:
		if not one.is_empty() and _fresh(g, one.id, u.sim.t):
			return one
	if s.id == "next" or stuck:
		return s
	if _upgrades(g, u) and _fresh(g, "mark", u.sim.t):
		return g.steps[g._at("mark")]
	if s.id == "farm":
		var isle: Island = u.sim.island(s.isle)
		if isle.owner != 0 and UiIntel.need(u, isle) > EASY: # another island first
			s = g.steps[g._at("six")]
	var at: Island = u.sim.island(s.isle if s.has("isle") else g.next.isle(u))
	if at == null or at.owner == 0 or UiIntel.guns(u, at) < 0 or UiIntel.going(u, at.id).size() >= LEAST:
		return s
	var need := clampi(UiIntel.need(u, at), LEAST, ARMY)
	var have := u.goals.tanks(u).size()
	if have < need and _fresh(g, "tanks", u.sim.t):
		return _tanks(u, at, need - have, need)
	return s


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
		if i.owner == 0 and i.job != "port" and _missing(u, i) > 0 and u.sim.why_no_build(0, i, "tower") == "" and (best == null or i.x > best.x):
			best = i
	if best == null:
		return {}
	var n := _missing(u, best)
	var what := "a gun tower" if n == 1 else "%d gun towers" % n
	return {"id": "guns_" + best.id, "isle": best.id, "do": "tower", "text": "Build %s on %s, on the map (key {to_map})" % [what, best.name], "map": "Click %s and build %s" % [best.name, what],
		"why": "You have %d Steel. A gun tower takes %d and needs no people" % [u.me().steel, Rules.BUILDINGS.tower.steel]}


## Gun towers that still have work there. Anti-air guns count for the limit of the island too.
static func _missing(u: Ui, i: Island) -> int:
	return mini(GUNS - _count(i, "tower"), IsleRoles.limit(u.sim, i) - IsleRoles.guns(i))


## More tanks come before more things on the ship: they hold the islands. Only with enough of all for two of them now.
static func _army(u: Ui) -> Dictionary:
	var me: Object = u.me()
	var d: Dictionary = Rules.UNITS.tank
	var n := ARMY - u.goals.tanks(u).size() - u.carrier().queue.size()
	if n <= 0 or me.steel < RICH or me.men < 2 * d.men or me.fuel < 2 * d.fuel:
		return {}
	var what := "%d more %s" % [n, Ui.many("tank", n)]
	return {"id": "army", "do": "tank", "text": "Build %s in the hangar: press {to_hangar}" % what, "hangar": "On the card Tank, click Build: you need %s" % what,
		"why": "You have %d Steel and %d Manpower. The enemy comes back with a larger group" % [me.steel, me.men]}


static func _houses(u: Ui) -> Dictionary:
	var me: Object = u.me()
	if me.men >= FEW_MEN or me.steel < KEEP:
		return {}
	for i: Island in u.sim.islands:
		if i.owner == 0 and u.sim.has_pump(i) and _count(i, "house") < HOUSES and u.sim.why_no_build(0, i, "house") == "":
			return {"id": "house_" + i.id, "isle": i.id, "do": "house", "text": "Build a house on %s, on the map (key {to_map})" % i.name, "map": "Click %s and build a house" % i.name,
				"why": "You have only %d Manpower. Each house gives %d more each minute" % [me.men, SiteRules.HOUSE_MEN]}
	return {}


## Things on the ship wait for an upgrade, and the engineers have time. The Steel for tanks stays.
static func _upgrades(g: UiGoals, u: Ui) -> bool:
	var r: ShipRefit = u.refit()
	return r.queue.is_empty() and u.me().steel >= RefitRules.MARK.steel + KEEP and RefitRules.marks(u.sim) < RefitRules.MARKS_MAX and g.best_mark(u) != ""


static func _tanks(u: Ui, at: Island, n: int, need: int) -> Dictionary:
	var d: Dictionary = Rules.UNITS.tank
	var what := "%d more %s" % [n, Ui.many("tank", n)]
	var one := {"id": "tanks", "isle": at.id, "do": "tank", "text": "Build %s in the hangar: press {to_hangar}" % what, "hangar": "On the card Tank, click Build: you need %s" % what,
		"why": "%s: %s. Send at least %d tanks" % [at.name, UiIntel.words(UiIntel.guns(u, at)), need]}
	for good: Array in [["men", "Manpower"], ["fuel", "Fuel"], ["steel", "Steel"]]:
		if u.me()[good[0]] < d[good[0]]:
			one.text = "Wait for %s, then build %s" % [good[1], what]
			one.erase("hangar")
			break
	return one


static func _count(at: Island, type: String) -> int:
	return at.buildings.filter(func(b: Ent) -> bool: return b.side == 0 and b.type == type).size()
