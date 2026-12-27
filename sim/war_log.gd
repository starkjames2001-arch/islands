class_name WarLog
extends RefCounted
## What the captain remembers of the war: its large moments, who hurt the ship, and the clock of the last battle.
## Sim calls it. It changes nothing in the rules. The end screen and the goals read it.

const NEWS := [540.0, 240.0, 60.0] ## seconds before Rules.LAST_BATTLE: minutes 20, 25 and 28
const MOST := 7 ## moments on the end screen
const FRESH := 60.0 ## seconds without a hit: then a new attack begins
const NAMES := {"tank": "tanks", "soldiers": "soldiers", "gunboat": "gunboats", "striker": "attack planes", "tower": "gun towers", "carrier": "the enemy carrier", "missile": "cruise missiles"}
const CURE := {
	"tank": "Keep tanks and gunboats near your ship. The radio tells you when a group comes for it.",
	"soldiers": "Keep tanks and gunboats near your ship. The radio tells you when a group comes for it.",
	"tower": "Scout an island first, and keep your ship away from its gun towers.",
	"striker": "Build an anti-air gun on your ship, and keep a unit with an anti-air gun near it.",
	"missile": "Press {decoys} for decoys when a missile comes, and build an anti-air gun on your ship.",
	"carrier": "Repair the hull before the last battle, and save missiles and torpedoes for it.",
	"isles": "Build gun towers on your islands, and leave some tanks there.",
}


## Each event of the war comes here.
static func hear(s: Sim, e: Dictionary) -> void:
	Rival.event(s, e)
	match e.type:
		"capture":
			if e.side == 0:
				_note(s, "take", {"isle": e.island, "held": held(s), "first": not s.story.any(func(q: Dictionary) -> bool: return q.do == "take")})
			elif e.old == 0:
				_note(s, "lost", {"isle": e.island, "held": held(s)})
		"prize":
			if e.side == 0:
				_note(s, "prize", {"isle": e.island})
		"dead":
			if e.side == 1 and s.sides[1].lost == 0 and Rules.UNITS.has(e.unit) and e.unit not in ["carrier", "robot", "barge"]:
				_note(s, "sunk", {"unit": e.unit})
		"refit":
			if e.do in ["build", "swap"]:
				_note(s, "ship", {"item": e.item})
		"rescue":
			_note(s, "rescue", {"text": "%s saved %s %s" % ["You" if e.you else SwimRules.saver(e.by), SwimRules.several(e.names), e.where], "n": e.names.size()})
		"flee":
			_note(s, "flee", {"round": e.get("round", 0), "who": e.get("who", 1), "hull": e.get("hull", 0)})


static func _note(s: Sim, what: String, more: Dictionary) -> void:
	more.merge({"t": s.t, "do": what})
	s.story.append(more)


## Nobody runs away any more. The hull of both, in %.
static func last_round(s: Sim) -> void:
	var hull := s.sides.map(func(q: Side) -> int: return ceili(100.0 * q.carrier.hp / q.carrier.hp_max))
	_note(s, "last", {"hull": hull[0], "foe": hull[1]})


static func held(s: Sim) -> int:
	return s.islands.filter(func(one: Island) -> bool: return one.owner == 0).size()


## Seconds until the shield fails by itself. Less than 0: that is not the question any more.
static func left(s: Sim) -> float:
	return Rules.LAST_BATTLE - s.t if s.shielded(s.carrier(1)) else -1.0


## Two times each second.
static func step(s: Sim) -> void:
	var rest := left(s)
	for n: float in NEWS:
		if rest > 0.0 and rest <= n and s.clock_said > n:
			s.clock_said = n
			if rest > n - 15.0: # not in an old war that is loaded later
				s.say(0, "Radio", "The shield of the enemy carrier fails in %s. Then it comes for you." % ("%d minutes" % roundi(n / 60.0) if n > 60.0 else "1 minute"), null, "warn")
	if s.last_battle and not s.story.any(func(q: Dictionary) -> bool: return q.do == "shield"):
		_note(s, "shield", {})
	Rival.step(s)


## Something hits the ship of the player. The carrier with a shield is far away: only its missiles come here.
static func hurt(s: Sim, from: Ent, dmg: float) -> void:
	if s.t - s.harm_t > FRESH:
		s.harm.clear()
	s.harm_t = s.t
	if from == null or from.side == 0:
		return
	var who := "missile" if from.type == "carrier" and s.shielded(from) else from.type
	s.harm[who] = s.harm.get(who, 0.0) + dmg


## The islands that the enemy took from us and still has, the last one at the end.
static func gone(s: Sim) -> Array[String]:
	var out: Array[String] = []
	var r: ShipRefit = s.sides[0].refit
	if r != null: # a war from before this log knows only this
		for id: String in r.taken:
			if s.island(id).owner != 0:
				out.append(id)
	for q in s.story:
		if q.do in ["take", "lost"] and s.island(q.isle).owner != 0:
			out.erase(q.isle)
			out.append(q.isle)
	return out


# ---------- the end screen ----------

## [what sank the ship and how the islands stood, one piece of advice]
static func defeat(s: Sim) -> Array[String]:
	var who := s.harm.keys().filter(func(k: String) -> bool: return NAMES.has(k))
	who.sort_custom(func(a: String, b: String) -> bool: return s.harm[a] > s.harm[b])
	if who.size() > 1 and s.harm[who[1]] < s.harm[who[0]] * 0.4:
		who = who.slice(0, 1)
	var text := " and ".join(who.slice(0, 2).map(func(k: String) -> String: return NAMES[k])) if not who.is_empty() else "the enemy"
	text = text[0].to_upper() + text.substr(1) + " sank your ship. "
	var n := held(s)
	if n > 0:
		text += "You still held %d %s." % [n, "island" if n == 1 else "islands"]
	else:
		var since := -1.0
		for q in s.story:
			if q.do == "lost":
				since = q.t
		text += "You had no island since %d:%02d." % [int(since) / 60, int(since) % 60] if since >= 0.0 else "You had no island."
	var type: String = who[0] if not who.is_empty() else "tank"
	if type == "gunboat":
		type = "tank"
	return [text, CURE["isles" if n == 0 else type]]


## The largest moments in the order of time: [{t, text, good}]
static func moments(s: Sim) -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	var most := 0
	for q in s.story:
		most = maxi(most, q.get("held", 0))
	var peak := false
	var lost := 0
	var saved := false
	for q in s.story:
		var name: String = s.island(q.isle).name if q.has("isle") else ""
		var one := {"t": q.t, "text": "", "good": true, "worth": 0.0}
		match q.do:
			"take":
				one.text = "You took %s" % name
				one.worth = 3.0
				if q.first:
					one.text += ", your first island"
					one.worth = 9.0
				elif q.isle == "kettle":
					one.text += ". The shield is down"
					one.worth = 10.0
				elif q.held == most and not peak:
					peak = true
					one.text += " and held %d islands" % most
					one.worth = 7.0
			"lost":
				lost += 1
				one.good = false
				one.text = "The enemy took %s" % name + (", your last island" if q.held == 0 else "")
				one.worth = 8.0 if q.held == 0 else 6.0 if lost == 1 else 4.0
			"prize":
				if not all.is_empty() and all[-1].t == q.t: # the same moment as the island
					all[-1].text += ". Prize: %s" % Rules.PRIZES[q.isle].name.to_lower()
					all[-1].worth += 2.5
				continue
			"sunk":
				one.text = "You destroyed the first enemy %s" % Spec.of(q.unit).low_name
				one.worth = 5.0
			"ship":
				one.text = "New on your ship: %s" % RefitRules.ITEMS.get(q.item, {"name": q.item}).name.to_lower()
				one.worth = 2.0
			"rescue":
				one.text = q.text
				one.worth = 1.5 + 0.5 * q.n if saved else 5.5
				saved = true
			"flee":
				one.text = "The enemy carrier ran away with heavy damage" # a war from before there were rounds
				one.worth = 8.0
				if q.get("round", 0) > 0:
					one.good = q.who == 1
					one.text = "Round %d: %s with %d%% hull" % [q.round, "the enemy carrier ran away" if one.good else "you broke off", q.hull]
			"last":
				one.good = q.hull >= q.foe
				one.text = "Last round: your ship %d%% hull, the enemy carrier %d%%" % [q.hull, q.foe]
				one.worth = 6.5
			"shield":
				one.good = false
				one.text = "The shield of the enemy carrier failed. It came for you"
				one.worth = 9.0
		all.append(one)
	var best := all.duplicate()
	best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.worth > b.worth or a.worth == b.worth and a.t < b.t)
	best = best.slice(0, MOST)
	return all.filter(func(q: Dictionary) -> bool: return q in best).slice(0, MOST)


## All people who died: [{name, job, t}] in the order of time
static func dead(s: Sim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var crew := s.sides[0].crew
	if crew == null:
		return out
	for q: Dictionary in crew.lost:
		out.append({"name": q.name, "job": CrewRules.JOBS[q.job].name.to_lower(), "t": q.t})
	for p in crew.people:
		if not p.alive():
			out.append({"name": p.name, "job": CrewRules.JOBS[p.job].name.to_lower(), "t": p.since})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.t < b.t)
	return out
