class_name CrewRules
extends RefCounted
## The people who run the ship of the player: they walk, watch, repair, fight fires, load, get hurt and heal, all without an order.
## Only side 0 has people. A full healthy crew works exactly at the normal rates; fewer people work slower, and never at zero.

## The places on the ship. `way`: seconds from there to the middle of the ship, so a walk takes the two ways together.
## `part`: a hit on this system can hurt people here. This table is all that the rules know about the shape of the ship.
const PLACES := {
	"bridge": {"name": "bridge", "way": 5.0, "part": "radar"},
	"engine_room": {"name": "engine room", "way": 6.0, "part": "engine"},
	"gun_room": {"name": "gun room", "way": 6.0, "part": "guns"},
	"radar": {"name": "radar room", "way": 6.0, "part": "radar"},
	"hangar": {"name": "hangar", "way": 3.0, "part": "repair"},
	"deck": {"name": "deck", "way": 4.0, "part": "guns"},
	"sick_bay": {"name": "sick bay", "way": 3.0, "part": ""},
	"cabins": {"name": "cabins", "way": 4.0, "part": ""},
	"dock": {"name": "dock", "way": 5.0, "part": "engine"},
	"barracks": {"name": "barracks", "way": 4.0, "part": ""},
}
const HOME := {"engine": "engine_room", "radar": "radar", "guns": "gun_room", "repair": "hangar"} ## the place of each system

## watch: [place, task] for the people who are not resting. More people than places = the others rest, in turns.
## battle: the same during an alarm.
const JOBS := {
	"engineer": {"name": "Engineer", "count": 6,
		"watch": [["engine_room", "watch"], ["engine_room", "watch"], ["radar", "watch"], ["radar", "watch"]],
		"battle": [["engine_room", "watch"], ["engine_room", "watch"], ["engine_room", "watch"], ["radar", "watch"], ["radar", "watch"], ["hangar", "watch"]]},
	"gunner": {"name": "Gunner", "count": 4,
		"watch": [["gun_room", "watch"], ["deck", "watch"]],
		"battle": [["gun_room", "shoot"], ["gun_room", "shoot"], ["deck", "shoot"], ["deck", "shoot"]]},
	"pilot": {"name": "Pilot", "count": 4,
		"watch": [["hangar", "ready"], ["hangar", "ready"]],
		"battle": [["hangar", "ready"], ["hangar", "ready"], ["hangar", "ready"], ["hangar", "ready"]]},
	"soldier": {"name": "Soldier", "count": 6,
		"watch": [["barracks", "drill"], ["barracks", "drill"], ["dock", "guard"], ["dock", "guard"]],
		"battle": [["barracks", "ready"], ["barracks", "ready"], ["barracks", "ready"], ["barracks", "ready"], ["dock", "guard"], ["dock", "guard"]]},
	"deck": {"name": "Deck crew", "count": 4,
		"watch": [["deck", "watch"], ["hangar", "watch"], ["hangar", "watch"]],
		"battle": [["deck", "watch"], ["deck", "watch"], ["hangar", "watch"], ["hangar", "watch"]]},
}
const NAMES: Array[String] = [
	"Ana Duarte", "Tomasz Wilk", "Kofi Asante", "Mei Tanaka", "Lars Nygaard", "Priya Nair", "Omar Haddad", "Elena Petrova",
	"Mateo Rojas", "Freya Lund", "Chidi Okoro", "Yusuf Demir", "Linh Tran", "Pavel Novak", "Rosa Medina", "Aiko Mori",
	"Sean Doyle", "Nadia Karimi", "Hugo Lambert", "Zanele Dube", "Ivan Kolar", "Leila Amari", "Jun Park", "Greta Vogel",
	"Tariq Malik", "Marta Silva", "Dimitri Vlahos", "Sofia Bianchi", "Wanjiru Kamau", "Oskar Lind", "Noor Rahman", "Bruno Costa",
	"Hana Suzuki", "Emil Horvat", "Carmen Vidal", "Bayu Santoso", "Ingrid Moen", "Luka Babic", "Amara Diallo", "Viktor Toth",
	"Rania Saleh", "Felix Brandt", "Isla Munro", "Dawit Tesfaye", "Joana Pinto", "Arjun Mehta", "Klara Jansen", "Diego Paredes",
]

const SHIFT := 120.0 ## seconds until some people change between work and rest
const ALARM := 20.0 ## seconds after a hit
const LIMIT := 45.0 ## below this health a person must go to the sick bay
const WELL := 90.0 ## with this health a person leaves the sick bay
const HEAL_BED := 0.3 ## health each second in the sick bay
const HEAL := 0.05 ## and at work
const SAFE := 70.0 ## one hit never kills a person with this health or more
const WEAK := 1.8 ## a hit is this much worse for people with less health than that
const LAST := 5.0 ## this much is left then
const HURRY := 1.6 ## running
const LEARN := 1.0 / 480.0 ## skill for each second of real work
const FLOOR := 0.3 ## the ship still works at this rate when nobody of a job is left
const HELPER := 0.5 ## a soldier who does the work of an engineer

const FIRES := 2 ## never more at one time
const FIRE_START := 0.4
const FIRE_GROW := 0.008 ## heat each second
const FIRE_FIGHT := 0.03 ## less heat for each engineer each second
const FIRE_CREW := 3 ## people for one fire
const FIRE_HARM := 0.5 ## damage to the system each second at full heat
const FIRE_LEAVES := 15.0 ## a fire never breaks a system: it stops at this health
const FIRE_BURN := 1.2 ## health of the people there each second at full heat
const FIRE_LIFE := 90.0 ## after this time nothing is left to burn

const HIRE_TIME := 60.0
const HIRE_FOOD := 180.0 ## for this time a hired person takes the Food of one unit


# ---------- the start ----------

static func start(s: Sim) -> void:
	var crew := make(s._sky)
	crew.hull = s.carrier(0).hp
	s.sides[0].crew = crew
	_think(s, crew)
	for p in crew.people: # at the start of a war everybody is already at work
		p.place = p.goal
		p.to = ""


## All 24 people, without a ship. The seed only picks the names: it takes no random number from the war.
static func make(new_seed: int) -> ShipCrew:
	var crew := ShipCrew.new()
	var first := absi(new_seed * 7) % NAMES.size()
	for job: String in JOBS:
		for i in int(JOBS[job].count):
			var p := _person(crew, job, first)
			crew.people.append(p)
	return crew


static func _person(crew: ShipCrew, job: String, first: int) -> Person:
	var p := Person.new()
	p.id = crew.names + 1
	p.name = NAMES[(first + crew.names) % NAMES.size()]
	p.job = job
	crew.names += 1
	return p


# ---------- what the ship gets from its people ----------

## How well one person works. Hurt people in the sick bay do nothing.
static func _worth(p: Person) -> float:
	if p.hp < LIMIT or p.task == "heal" or p.task == "carried" or p.unit != 0:
		return 0.0
	return _skill(p)


static func _skill(p: Person) -> float:
	return 0.85 + 0.15 * p.skill if p.skill <= 1.0 else 1.0 + 0.1 * (p.skill - 1.0)


## One person of each job is a reserve: the others do the work of one who is hurt. From the second one on, the work is slower.
static func _rate(work: float, job: String) -> float:
	return FLOOR + (1.0 - FLOOR) * minf(1.0, work / (JOBS[job].count - 1.0))


## Speed of fuel, weapons and repair for this aircraft on the deck. 1 = normal.
static func deck_rate(s: Sim, u: Ent) -> float:
	var crew := s.sides[u.side].crew
	if crew == null:
		return 1.0
	var k: float = s.carrier(u.side).hands.get("deck", 1.0)
	if crew.ready_first == "" or not _first_waits(s, crew):
		return k
	return k * (1.5 if u.type == crew.ready_first else 0.6)


static func _first_waits(s: Sim, crew: ShipCrew) -> bool:
	for u: Ent in s.own_units[0]:
		if u.deck and u.type == crew.ready_first and needs(u) != "":
			return true
	return false


## The work that an aircraft on the deck still needs: "fuel", "arm" or "".
static func needs(u: Ent) -> String:
	if u.air < u.spec.air - 0.5 or u.hp < u.hp_max - 0.5:
		return "fuel"
	return "arm" if u.spec.ammo > 0.0 and u.ammo < u.spec.ammo - 0.01 else ""


## The system that the engineers repair now, or "". While it burns, nobody can repair it.
static func fix_target(s: Sim, c: Ent) -> String:
	var crew := s.sides[c.side].crew
	var best := ""
	for key: String in c.sys:
		if c.sys[key].hp < 100.0 and not crew.fires.has(HOME[key]) and (best == "" or _worse(c, key, best)):
			best = key
	if best == "":
		return ""
	for key: String in [crew.fix_first, crew.fixing]:
		if key == "" or c.sys[key].hp >= 100.0 or crew.fires.has(HOME[key]):
			continue
		# they finish what they began, but not while another system is much worse
		if key == crew.fix_first or c.sys[key].hp < c.sys[best].hp + 25.0 and (c.sys[key].out or not c.sys[best].out):
			return key
	return best


static func _worse(c: Ent, a: String, b: String) -> bool:
	return c.sys[a].hp < c.sys[b].hp


## Speed of the repair now. Nothing happens until the first engineer is there. Then they catch up on the time of the way,
## so that a full crew repairs as much as the numbers say.
static func fix_speed(s: Sim, c: Ent) -> float:
	var crew := s.sides[c.side].crew
	for p in crew.people:
		if p.task == "repair" and p.there():
			if crew.late > 0.0:
				crew.late -= Sim.DT
				return 2.0
			return 1.0
	crew.late = minf(15.0, crew.late + Sim.DT)
	return 0.0


## The name of the person who repairs this system.
static func fixer(s: Sim, side: int, key: String) -> String:
	var crew := s.sides[side].crew
	var best: Person = null
	if crew != null:
		for p in crew.people:
			if p.task == "repair" and p.thing == key and p.there() and (best == null or p.skill > best.skill):
				best = p
	return best.name if best != null else ""


static func fire_rule(s: Sim, side: int) -> String:
	return s.sides[side].crew.fire_rule if s.sides[side].crew != null else "free"


## The only enemy that the deck gun may shoot at when the player does not want free fire.
static func my_target(s: Sim, c: Ent) -> Ent:
	var crew := s.sides[c.side].crew
	var e := s.ent(crew.target) if crew.fire_rule == "target" else null
	if e == null or e.side == c.side or e.deck or s.shielded(e) or not Combat.can_hit(c, e) or c.dist_to(e) - e.r > c.spec.range:
		return null
	return e


# ---------- orders of the player ----------

## what: repair ("" or a system), fire (free target hold), ready ("" or a type of aircraft)
static func order(s: Sim, what: String, value: String) -> String:
	var crew := s.sides[0].crew
	if what == "repair" and (value == "" or Rules.SYSTEMS.has(value)):
		crew.fix_first = value
	elif what == "fire" and value in ["free", "target", "hold"]:
		crew.fire_rule = value
	elif what == "ready" and (value == "" or value in ["scout", "striker", "lifter"]):
		crew.ready_first = value
	else:
		return "The crew does not know this order."
	_think(s, crew)
	return ""


## How many people of this job are dead, and nobody comes for them yet.
static func missing(crew: ShipCrew, job: String) -> int:
	var n := 0
	for p in crew.people:
		if p.job == job and not p.alive() and p.relief == 0.0:
			n += 1
	return n


## A new person for a dead one. It eats the Food of one unit for some time.
static func hire(s: Sim, job: String) -> String:
	var crew := s.sides[0].crew
	if not JOBS.has(job) or missing(crew, job) == 0:
		return "Nobody is missing there."
	if s.count(0) + s.queued(0) >= s.cap(0):
		return "No Food for a new person. Each farm feeds 6 more."
	for p in crew.people:
		if p.job == job and not p.alive() and p.relief == 0.0:
			p.relief = s.t + HIRE_TIME
			crew.meals.append(s.t + HIRE_FOOD)
			break
	return ""


## Places in the unit limit that hired people take now.
static func eats(s: Sim, side: int) -> int:
	return s.sides[side].crew.meals.size() if s.sides[side].crew != null else 0


## For a later step: a pilot or a soldier goes with this unit. 0 = back to the normal work.
## The person walks to the hangar or the dock, and has the task "unit" there.
static func assign(s: Sim, p: Person, unit_id: int) -> String:
	if unit_id != 0:
		if p.job != "pilot" and p.job != "soldier":
			return "Only pilots and soldiers go with a unit."
		if _worth(p) == 0.0 and p.unit == 0:
			return "%s is not fit." % p.name
		if _unit(s, unit_id) == null:
			return "This unit is gone."
	p.unit = unit_id
	_think(s, s.sides[0].crew)
	return ""


static func _unit(s: Sim, id: int) -> Ent:
	var c := s.carrier(0)
	for u: Ent in c.bay + c.out:
		if u.id == id:
			return u
	return s.ent(id)


# ---------- hits ----------

## A system of the ship was hit, n = its damage. People near it can be hurt, and a hard hit starts a fire.
static func hit(s: Sim, c: Ent, key: String, n: float) -> void:
	var crew := s.sides[c.side].crew
	if crew == null:
		return
	var force := maxf(crew.hull - c.hp, n * 4.0 if n > 36.0 else n) # what the ship lost in this step. A torpedo: from the part
	crew.hull = c.hp
	var home: String = HOME[key]
	for p in crew.people:
		if p.walk > 0.5 or not p.alive() or PLACES[p.place].part != key: # on the way out they are still near
			continue
		if s.rnd() < (0.35 if p.place == home else 0.15):
			_wound(s, p, (12.0 + s.rnd() * 22.0 + minf(force, 300.0) * 0.06) * (1.0 if p.hp >= SAFE else WEAK))
	if force > 60.0 and not crew.fires.has(home) and crew.fires.size() < FIRES and s.rnd() < clampf((force - 40.0) / 400.0, 0.1, 0.6):
		crew.fires[home] = {"key": key, "heat": FIRE_START, "since": s.t}
		s.emit("fire", {"place": home, "key": key})
	_think(s, crew)


static func _wound(s: Sim, p: Person, n: float) -> void:
	var fit := p.hp >= LIMIT
	p.hp = maxf(LAST if p.hp >= SAFE else 0.0, p.hp - n)
	var news := {"who": p.id, "name": p.name, "job": p.job, "place": p.place}
	if p.hp <= 0.0:
		p.unit = 0
		p.to = ""
		p.goal = p.place
		_task(s, p, "dead")
		s.emit("crew_dead", news)
	elif fit and p.hp < LIMIT:
		s.emit("crew_hurt", news)


# ---------- one step ----------

static func step(s: Sim) -> void:
	var crew := s.sides[0].crew
	if crew == null:
		return
	var c := s.carrier(0)
	for p in crew.people:
		if p.to != "":
			_walk(p)
		if p.hp < 100.0 and p.hp > 0.0:
			p.hp = minf(100.0, p.hp + (HEAL_BED if p.place == "sick_bay" and p.to == "" else HEAL) * Sim.DT)
	if not crew.fires.is_empty():
		_burn(s, crew, c)
	_watch_target(s, crew, c)
	if s.ticks() % 5 == 0:
		_think(s, crew)
	crew.hull = c.hp


static func walk_time(from: String, to: String) -> float:
	return PLACES[from].way + PLACES[to].way


static func _walk(p: Person) -> void:
	var time := walk_time(p.place, p.to) / (HURRY if p.run else 1.0)
	p.walk += Sim.DT / time
	if p.walk >= 1.0:
		p.place = p.to
		p.walk = 0.0
		p.to = p.goal if p.goal != p.place else ""


static func _burn(s: Sim, crew: ShipCrew, c: Ent) -> void:
	for place: String in crew.fires.keys():
		var fire: Dictionary = crew.fires[place]
		var part: Dictionary = c.sys[fire.key]
		var hero: Person = null
		var work := 0.0
		for p in crew.people:
			if p.place != place or p.to != "" or not p.alive():
				continue
			if p.task == "fire":
				work += _worth(p) * (1.0 if p.job == "engineer" else HELPER)
				if hero == null or p.skill > hero.skill:
					hero = p
			_wound(s, p, FIRE_BURN * fire.heat * Sim.DT)
		fire.heat = minf(1.0, fire.heat + (FIRE_GROW - FIRE_FIGHT * work) * Sim.DT)
		if s.t - fire.since > FIRE_LIFE:
			fire.heat -= 0.1 * Sim.DT
		if part.hp > FIRE_LEAVES:
			part.hp = maxf(FIRE_LEAVES, part.hp - FIRE_HARM * fire.heat * Sim.DT)
		if fire.heat <= 0.0:
			crew.fires.erase(place)
			s.emit("fire_out", {"place": place, "key": fire.key, "name": hero.name if hero != null else ""})


## "My target": the ship attacks it by order, the player shot at it by hand, or a drone sees it for the deck gun.
static func _watch_target(s: Sim, crew: ShipCrew, c: Ent) -> void:
	if c.order.t == "attack":
		crew.target = c.order.target
	elif not s.salvo.is_empty() and s.salvo.side == 0:
		crew.target = s.salvo.target
	elif c.hand != null:
		for shot in s.shots:
			if shot.from == c.id and s.by_id.has(shot.target) and s.by_id[shot.target].kind != "missile":
				crew.target = shot.target


# ---------- who does what: two times each second ----------

static func _think(s: Sim, crew: ShipCrew) -> void:
	var c := s.carrier(0)
	crew.alarm = s.t - c.hurt < ALARM or c.aim != 0 or c.hand != null
	if not crew.meals.is_empty():
		crew.meals = crew.meals.filter(func(until: float) -> bool: return until > s.t)
	var free := {}
	for job: String in JOBS:
		free[job] = [] as Array[Person]
	for i in crew.people.size():
		var p := crew.people[i]
		if not p.alive():
			if p.relief > 0.0 and s.t >= p.relief:
				p = _replace(s, crew, i)
			else:
				continue
		if p.hp < LIMIT or p.hp < WELL and (p.task == "heal" or p.task == "carried"):
			var badly := p.hp < 20.0 and (p.place != "sick_bay" or p.to != "")
			_send(s, p, "carried" if badly else "heal", "sick_bay", not badly)
			continue
		if p.unit != 0:
			var u := _unit(s, p.unit)
			if u != null:
				_send(s, p, "unit", "hangar" if u.flies else "dock", true)
				continue
			p.unit = 0
		if p.task in ["repair", "fire", "shoot", "fuel", "arm"] and p.there():
			p.skill = minf(3.0, p.skill + LEARN * 0.5)
		free[p.job].append(p)
	_set_rates(crew, c, free)
	_fight_and_fix(s, crew, c, free)
	_serve_deck(s, crew, free.deck)
	for job: String in JOBS:
		_stand_watch(s, crew, job, free[job])


## The new person arrives at the dock.
static func _replace(s: Sim, crew: ShipCrew, i: int) -> Person:
	var old := crew.people[i]
	crew.lost.append({"name": old.name, "job": old.job, "t": old.since})
	var p := _person(crew, old.job, absi(s._sky * 7) % NAMES.size())
	p.skill = 0.0
	p.place = "dock"
	p.goal = "dock"
	p.since = s.t
	crew.people[i] = p
	s.emit("hired", {"who": p.id, "name": p.name, "job": p.job})
	return p


## Ent.hands: how well the people do each work now, 1 = normal. CarrierRules.rate() uses it.
static func _set_rates(crew: ShipCrew, c: Ent, free: Dictionary) -> void:
	var sum := {}
	for job: String in ["engineer", "gunner", "deck"]:
		sum[job] = 0.0
		for p: Person in free[job]:
			sum[job] += _skill(p)
	c.hands = {
		"repair": _rate(sum.engineer, "engineer"),
		"guns": _rate(sum.gunner, "gunner"),
		"deck": _rate(sum.deck, "deck"),
	}


## Fires first, then the damaged system. Soldiers help when there are not enough engineers.
static func _fight_and_fix(s: Sim, crew: ShipCrew, c: Ent, free: Dictionary) -> void:
	var team: Array[Person] = free.engineer
	crew.fixing = fix_target(s, c)
	if crew.fixing == "":
		crew.late = 0.0
	if crew.fires.is_empty() and crew.fixing == "":
		return
	var want := 2 + (2 if crew.fires.size() > 0 else 0)
	while team.size() < want and not free.soldier.is_empty():
		team.append(free.soldier.pop_back())
	for place: String in crew.fires:
		for p in _nearest(team, place, FIRE_CREW):
			_send(s, p, "fire", place, true, crew.fires[place].key)
	if crew.fixing != "":
		for p in _nearest(team, HOME[crew.fixing], 4):
			_send(s, p, "repair", HOME[crew.fixing], true, crew.fixing)
	# a soldier who was not needed goes back
	for i in range(team.size() - 1, -1, -1):
		if team[i].job == "soldier":
			free.soldier.append(team[i])
			team.remove_at(i)


## Takes the n people out of the list who are there first.
static func _nearest(team: Array[Person], place: String, n: int) -> Array[Person]:
	var out: Array[Person] = []
	while out.size() < n and not team.is_empty():
		var best := 0
		var least := INF
		for i in team.size():
			var p := team[i]
			var time := 0.0 if p.place == place and p.to == "" else walk_time(p.place, place)
			if p.to != "":
				var left := (1.0 - p.walk) * walk_time(p.place, p.to)
				time = left if p.to == place else left + walk_time(p.to, place)
			if time < least:
				least = time
				best = i
		out.append(team[best])
		team.remove_at(best)
	return out


## Fuel and weapons for the aircraft on the deck, two people for each.
static func _serve_deck(s: Sim, crew: ShipCrew, team: Array[Person]) -> void:
	var list: Array[Ent] = []
	for u: Ent in s.own_units[0]:
		if u.deck and u.ph == "" and needs(u) != "":
			if u.type == crew.ready_first:
				list.push_front(u)
			else:
				list.append(u)
	if list.is_empty():
		return
	var i := 0
	while not team.is_empty():
		var u := list[(i / 2) % list.size()]
		_send(s, team.pop_front(), needs(u), "deck", true, "", u.id)
		i += 1


## The others stand at their posts or rest. The posts move on by one person with each shift.
static func _stand_watch(s: Sim, crew: ShipCrew, job: String, team: Array[Person]) -> void:
	if team.is_empty():
		return
	var posts: Array = JOBS[job].battle if crew.alarm else JOBS[job].watch
	var turn := 0 if crew.alarm else floori(s.t / SHIFT)
	for i in team.size():
		var p := team[i]
		var n := (i + turn) % team.size()
		var place: String = posts[n][0] if n < posts.size() else "cabins"
		var task: String = posts[n][1] if n < posts.size() else "rest"
		if task == "shoot" and crew.fire_rule == "hold":
			task = "watch"
		if crew.fires.has(place):
			place = "cabins"
			task = "safe"
		_send(s, p, task, place, crew.alarm)


static func _send(s: Sim, p: Person, task: String, place: String, run := false, thing := "", target := 0) -> void:
	if task == "watch" and thing == "":
		thing = PLACES[place].part
	if p.task != task or p.thing != thing or p.target != target:
		_task(s, p, task, thing, target)
	p.goal = place
	p.run = run
	if p.to == "":
		if p.place != place:
			p.to = place
			p.walk = 0.0
	elif p.to != place and p.place == place: # turn round
		p.place = p.to
		p.to = place
		p.walk = 1.0 - p.walk


static func _task(s: Sim, p: Person, task: String, thing := "", target := 0) -> void:
	p.task = task
	p.thing = thing
	p.target = target
	p.since = s.t
