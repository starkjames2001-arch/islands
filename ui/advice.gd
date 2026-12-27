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
	var fit := _fit(u)
	if not fit.is_empty() and _fresh(g, "fit", u.sim.t):
		return fit
	if fit.is_empty() and _upgrades(g, u) and _fresh(g, "mark", u.sim.t):
		return _mark(g, u)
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


## Things on the ship wait for an upgrade, and the engineers have time. The Steel for tanks stays. Each upgrade is dearer than the one before.
static func _upgrades(g: UiGoals, u: Ui) -> bool:
	var n := RefitRules.marks(u.sim)
	return u.refit().queue.is_empty() and n < RefitRules.MARKS_MAX and u.me().steel >= RefitRules.MARK.steel + n * RefitRules.MARK_MORE.steel + KEEP \
		and u.me().men >= RefitRules.MARK.men + n * RefitRules.MARK_MORE.men and g.best_mark(u) != ""


## The step "mark". When the ship has an upgrade already, it names one of the same colour: alone they give no ability.
static func _mark(g: UiGoals, u: Ui) -> Dictionary:
	var s: Dictionary = g.steps[g._at("mark")]
	var count := RefitRules.role_count(u.sim)
	var kinds: Array = count.keys().filter(func(k: String) -> bool: return count[k] > 0)
	kinds.sort_custom(func(a: String, b: String) -> bool: return count[a] > count[b])
	for kind: String in kinds:
		for at: String in u.refit().slots:
			var one: Dictionary = u.refit().slots[at]
			if one.state != "ok" or one.get("mark", "") != "" or not one.on:
				continue
			for mark: String in UiPlace.branches(one.item):
				if RefitRules.MARKS[mark].role != kind:
					continue
				var name: String = RefitRules.MARKS[mark].name
				var place: String = RefitRules.SLOTS[at].name
				return {"id": "mark", "slot": at, "text": "Upgrade the %s to %s: press {to_ship}" % [RefitRules.ITEMS[one.item].name.to_lower(), name], "ship": "Click %s and choose %s" % [place, name],
					"near": "Press {use} and choose %s" % name, "panel": "Choose %s" % name,
					"why": "%s: you have %d of %d upgrades. With %d you get half of its ability" % [RefitRules.ROLES[kind].name, count[kind], RefitRules.ROLE_AT, RefitRules.ROLE_HALF] if count[kind] < RefitRules.ROLE_HALF else "%s: you have %d of %d upgrades" % [RefitRules.ROLES[kind].name, count[kind], RefitRules.ROLE_AT]}
	return s


## Nothing on the ship goes on with the role that began: a thing to build in a free place, whose upgrade does. {}: not needed, or not possible now.
static func _fit(u: Ui) -> Dictionary:
	var r: ShipRefit = u.refit()
	if not r.queue.is_empty() or u.me().steel < RICH or r.slots.values().any(func(one: Dictionary) -> bool: return one.state == "ok" and one.get("mark", "") == "" and UiPlace.next_mark(r, one.item) != ""):
		return {}
	for item: String in RefitRules.ITEMS:
		var mark := UiPlace.next_mark(r, item)
		if mark == "":
			continue
		for at: String in r.slots:
			if r.slots[at].state != "empty" or RefitRules.can(u.sim, at, "build", item) != "":
				continue
			var name: String = RefitRules.ITEMS[item].name
			return {"id": "fit", "slot": at, "do": "ship", "text": "Build %s on your ship: press {to_ship}" % name, "ship": "Click %s and build: %s" % [RefitRules.SLOTS[at].name, name],
				"near": "Press {use} and build: %s" % name, "panel": "Build: %s" % name,
				"why": "%s: its upgrade %s is the next one for this role" % [RefitRules.ROLES[RefitRules.MARKS[mark].role].name, RefitRules.MARKS[mark].name]}
	return {}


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
