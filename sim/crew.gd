class_name CrewRules
extends RefCounted
## The people who run the ship of the player: they walk, watch, repair, fight fires, load, get hurt and heal, all without an order.
## Only side 0 has people. A full healthy crew works exactly at the normal rates; fewer people work slower, and never at zero.

## The places on the ship. `part`: a hit on this system can hurt people here. The ways between them are in ShipWays.
const PLACES := {
	"bridge": {"name": "bridge", "part": "radar"},
	"engine_room": {"name": "engine room", "part": "engine"},
	"gun_room": {"name": "gun room", "part": "guns"},
	"radar": {"name": "radar room", "part": "radar"},
	"hangar": {"name": "hangar", "part": "repair"},
	"deck": {"name": "deck", "part": "guns"},
	"sick_bay": {"name": "sick bay", "part": ""},
	"cabins": {"name": "cabins", "part": ""},
	"dock": {"name": "dock", "part": "engine"},
	"barracks": {"name": "barracks", "part": ""},
	"workshop": {"name": "starboard room", "part": "repair"},
	"main_deck": {"name": "main deck", "part": "guns"},
	"bow": {"name": "bow", "part": "guns"},
}
const HOME := {"engine": "engine_room", "radar": "radar", "guns": "gun_room", "repair": "hangar"} ## the place of each system

## watch: [place, task] for the people who are not resting. More people than places = the others rest, in turns.
## battle: the same during an alarm. rest: where they sleep.
const JOBS := {
	"engineer": {"name": "Engineer", "count": 6, "rest": "cabins",
		"watch": [["engine_room", "watch"], ["engine_room", "watch"], ["radar", "watch"], ["radar", "watch"]],
		"battle": [["engine_room", "watch"], ["engine_room", "watch"], ["engine_room", "watch"], ["radar", "watch"], ["radar", "watch"], ["hangar", "watch"]]},
	"gunner": {"name": "Gunner", "count": 4, "rest": "barracks",
		"watch": [["gun_room", "watch"], ["deck", "watch"]],
		"battle": [["gun_room", "shoot"], ["gun_room", "shoot"], ["deck", "shoot"], ["deck", "shoot"]]},
	"pilot": {"name": "Pilot", "count": 4, "rest": "cabins",
		"watch": [["deck", "ready"], ["deck", "ready"]],
		"battle": [["deck", "ready"], ["deck", "ready"], ["deck", "ready"], ["deck", "ready"]]},
	"soldier": {"name": "Soldier", "count": 6, "rest": "barracks",
		"watch": [["barracks", "drill"], ["barracks", "drill"], ["dock", "guard"], ["dock", "guard"]],
		"battle": [["barracks", "ready"], ["barracks", "ready"], ["barracks", "ready"], ["barracks", "ready"], ["dock", "guard"], ["dock", "guard"]]},
	"deck": {"name": "Deck crew", "count": 4, "rest": "cabins",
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

const SHIFT := 300.0 ## seconds until some people change between work and rest
const ALARM := 20.0 ## seconds after a hit
const LIMIT := 45.0 ## below this health a person must go to the sick bay
const WELL := 90.0 ## with this health a person leaves the sick bay
const HEAL_BED := 0.3 ## health each second in the sick bay
const HEAL := 0.05 ## and at work
const SAFE := 70.0 ## one hit never kills a person with this health or more
const WEAK := 1.8 ## a hit is this much worse for people with less health than that
const LAST := 5.0 ## this much is left then
const HURRY := ShipWays.RUN / ShipWays.WALK ## running
const CATCH_UP := 54.0 ## seconds: the longest way that the engineers run, see fix_speed()
const HASTE := 2.5 ## and how much faster they work until then
const LEARN := 1.0 / 480.0 ## skill for each second of real work
const FLOOR := 0.3 ## the ship still works at this rate when nobody of a job is left
const TIRED := 0.88 ## people without a bed sleep badly, and all work at this rate
const HELPER := 0.5 ## a soldier who does the work of an engineer

const CLIMB_IN := 2.5 ## seconds until a pilot or a soldier sits in the unit: the last steps, and up
const NO_PILOT := 12.0 ## an aircraft waits this long for its pilot. Then it flies without
const RIDERS := 2 ## soldiers for each tank with robots
const RIDERS_WAIT := 12.0 ## the tank waits this long for them
const RIDE := ["pilot", "soldier"] ## jobs that go with units
const NOBODY := 3.0 ## the wait when nobody is on the way to it
const GUARDS := 2 ## this many soldiers always stay on the ship
const SAVE_NEAR := 250.0 ## a lifter, a gunboat or the ship itself saves people of a lost unit from this distance
const SAVE_TIME := 45.0 ## seconds until they are on board again
const SAVE_HP := 40.0

const FIRES := 2 ## never more at one time
const FIRE_START := 0.4
const FIRE_GROW := 0.008 ## heat each second
const FIRE_FIGHT := 0.03 ## less heat for each engineer each second
const FIRE_CREW := 3 ## people for one fire
const FIRE_HARM := 0.5 ## damage to the system each second at full heat
const FIRE_LEAVES := 15.0 ## a fire never breaks a system: it stops at this health
const FIRE_BURN := 1.2 ## health of the people there each second at full heat
const FIRE_LIFE := 90.0 ## after this time nothing is left to burn

const BAD := 50.0 ## a system with less health comes before the building site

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


## 4 more people come on board with the first bunks.
static func add_people(s: Sim, jobs: Array) -> void:
	var crew := s.sides[0].crew
	for job: String in jobs:
		var p := _person(crew, job, absi(s._sky * 7) % NAMES.size())
		p.place = "dock"
		p.goal = "dock"
		p.since = s.t
		crew.people.append(p)
		s.emit("hired", {"who": p.id, "name": p.name, "job": p.job})


## Where hurt people lie: in the sick bay, or in their cabins when there is none.
static func ward(s: Sim) -> String:
	return "sick_bay" if RefitRules.has(s, 0, "sick_bay") > 0.0 else "cabins"


## Health each second for this person.
static func heal_rate(s: Sim, p: Person) -> float:
	if p.place != "sick_bay" or p.to != "":
		return HEAL
	return lerpf(HEAL, HEAL_BED, minf(1.0, RefitRules.has(s, 0, "sick_bay")))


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
				crew.late -= Sim.DT * (HASTE - 1.0)
				return HASTE
			return 1.0
	crew.late = minf(CATCH_UP, crew.late + Sim.DT)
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


## A new person for a dead one. It eats the Food of one unit for some time. Pilots and soldiers do not:
## the unit that was lost with them left its Food.
static func hire(s: Sim, job: String) -> String:
	var crew := s.sides[0].crew
	if not JOBS.has(job) or missing(crew, job) == 0:
		return "Nobody is missing there."
	if s.count(0) + s.queued(0) >= s.cap(0):
		return "No Food for a new person. Each farm feeds 6 more."
	for p in crew.people:
		if p.job == job and not p.alive() and p.relief == 0.0:
			p.relief = s.t + HIRE_TIME
			if job not in RIDE:
				crew.meals.append(s.t + HIRE_FOOD)
			break
	return ""


## Places in the unit limit that hired people take now.
static func eats(s: Sim, side: int) -> int:
	return s.sides[side].crew.meals.size() if s.sides[side].crew != null else 0


## A pilot or a soldier goes with this unit. 0 = back to the normal work.
## The person walks to the deck or the dock, and has the task "unit" there and in the unit.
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
	var u := s.ent(id)
	if u != null:
		return u
	for list: Array[Ent] in [c.bay, c.out]:
		for one in list:
			if one.id == id:
				return one
	for one: Ent in s.own_units[0]:
		if one.slung != null and one.slung.id == id:
			return one.slung
	return null


# ---------- pilots and soldiers in their units ----------

## This person sits in the unit, on the ship or out there.
static func aboard(s: Sim, p: Person) -> bool:
	return p.unit != 0 and p.there() and s.t - p.since >= CLIMB_IN


## This person is not on the ship now.
static func away(s: Sim, p: Person) -> bool:
	if p.back > 0.0:
		return true
	var u := _unit(s, p.unit) if p.unit != 0 else null
	return u != null and not u.deck and not u.aboard


## May this aircraft start? It waits for its pilot, but not for ever.
static func pilot_in(s: Sim, u: Ent) -> bool:
	return _manned(s, u, NO_PILOT)


## The same for a tank with robots and its soldiers.
static func riders_in(s: Sim, u: Ent) -> bool:
	return u.kit != "robots" or _manned(s, u, RIDERS_WAIT)


static func _manned(s: Sim, u: Ent, limit: float) -> bool:
	var crew := s.sides[u.side].crew
	if crew == null:
		return true
	var n := 0
	var ready := true
	for p in crew.people:
		if p.unit == u.id:
			n += 1
			ready = ready and aboard(s, p)
	if n > 0 and ready:
		crew.calls.erase(u.id)
		return true
	if not crew.calls.has(u.id):
		crew.calls[u.id] = s.t
	if s.t - crew.calls[u.id] < (limit if n > 0 else NOBODY):
		return false
	crew.calls.erase(u.id)
	for p in crew.people: # too late
		if p.unit == u.id:
			p.unit = 0
	return true


static func _has_people(crew: ShipCrew, id: int) -> bool:
	for p in crew.people:
		if p.unit == id:
			return true
	return false


static func _leaves_soon(c: Ent, u: Ent) -> bool:
	if not u.flies or not u.deck or u.ph != "" or c.hold:
		return false
	return u.hand != null or not FlightRules._stays_home(u)


static func _board(s: Sim, p: Person, u: Ent) -> void:
	p.unit = u.id
	_send(s, p, "unit", "deck" if u.flies else "dock", true)


## Sends pilots to the aircraft that go soon, and soldiers to the tanks with robots.
static func _man_units(s: Sim, crew: ShipCrew, c: Ent, free: Dictionary) -> void:
	var short: Ent = null
	for u: Ent in s.own_units[0]:
		if not _leaves_soon(c, u) or _has_people(crew, u.id):
			continue
		if u.air < u.spec.air * 0.95 - 80.0 or u.ammo < u.spec.ammo * 0.4: # it needs a longer time for fuel and weapons
			continue
		if free.pilot.is_empty():
			short = u if short == null and needs(u) == "" else short
			continue
		_board(s, _nearest(free.pilot, "deck", 1)[0], u)
	if short != null:
		FlightRules.radio(s, 0, "pilot", "Deck: no pilot is free. The %s flies on autopilot." % short.base.low_name, 60.0, true)
	for u in c.out:
		if u.kit == "robots" and not _has_people(crew, u.id) and free.soldier.size() >= RIDERS + GUARDS:
			for p in _nearest(free.soldier, "dock", RIDERS):
				_board(s, p, u)
	for id: int in crew.calls.keys(): # it does not wait any more
		var u := _unit(s, id)
		if u == null or u.flies and not _leaves_soon(c, u) or not u.flies and not c.out.has(u):
			crew.calls.erase(id)


## The unit is in the bay again: its people climb out.
static func unit_back(s: Sim, u: Ent) -> void:
	var crew := s.sides[u.side].crew
	if crew == null:
		return
	for p in crew.people:
		if p.unit == u.id:
			p.unit = 0


## A unit is lost, and its people with it. A lifter, a gunboat or the ship saves them when it is near.
static func unit_lost(s: Sim, u: Ent, at: Ent) -> void:
	var crew := s.sides[u.side].crew if u.side < s.sides.size() else null
	if crew == null:
		return
	for p in crew.people:
		if p.unit != u.id:
			continue
		p.unit = 0
		if at.deck or at.aboard:
			continue
		var by := ""
		for o: Ent in s.own_units[u.side]:
			if o != at and o.hp > 0.0 and not o.deck and o.type in ["lifter", "gunboat", "carrier"] and o.dist_to(at) < SAVE_NEAR:
				by = o.type
				break
		p.place = "dock"
		p.goal = "dock"
		p.to = ""
		if by == "":
			p.hp = 0.0
			_task(s, p, "dead", "sea")
			s.emit("crew_dead", {"who": p.id, "name": p.name, "job": p.job, "place": p.place})
		else:
			p.hp = minf(p.hp, SAVE_HP)
			p.back = s.t + SAVE_TIME
			_task(s, p, "saved")
			s.emit("crew_saved", {"who": p.id, "name": p.name, "job": p.job, "by": by})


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
		if p.unit != 0 and away(s, p) or p.back > 0.0:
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
			_walk(s, p)
		if p.hp < 100.0 and p.hp > 0.0:
			p.hp = minf(100.0, p.hp + heal_rate(s, p) * Sim.DT)
	if not crew.fires.is_empty():
		_burn(s, crew, c)
	_watch_target(s, crew, c)
	if s.ticks() % 5 == 0:
		_think(s, crew)
	crew.hull = c.hp


static func walk_time(from: String, to: String) -> float:
	return ShipWays.length(from, to) / ShipWays.WALK


static func _walk(s: Sim, p: Person) -> void:
	var time := walk_time(p.place, p.to) / (HURRY if p.run else 1.0)
	p.walk += Sim.DT / time
	if p.walk >= 1.0:
		p.place = p.to
		p.walk = 0.0
		p.to = p.goal if p.goal != p.place else ""
		if p.task == "unit" and p.to == "":
			p.since = s.t # now they climb in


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
		RefitRules.burn(s, place, fire.heat)
		fire.heat = minf(1.0, fire.heat + (FIRE_GROW - FIRE_FIGHT * work) * Sim.DT)
		if s.t - fire.since > FIRE_LIFE:
			fire.heat -= 0.1 * Sim.DT
		if part.hp > FIRE_LEAVES:
			part.hp = maxf(FIRE_LEAVES, part.hp - FIRE_HARM * fire.heat * Sim.DT)
		if fire.heat <= 0.0:
			crew.fires.erase(place)
			s.emit("fire_out", {"place": place, "key": fire.key, "name": hero.name if hero != null else ""})


## "My target": the ship attacks it by order, or an aircraft sees it for the deck gun. Combat.hit() adds what the player hits by hand.
static func _watch_target(s: Sim, crew: ShipCrew, c: Ent) -> void:
	if c.order.t == "attack":
		crew.target = c.order.target
	elif not s.salvo.is_empty() and s.salvo.side == 0:
		crew.target = s.salvo.target


# ---------- who does what: two times each second ----------

static func _think(s: Sim, crew: ShipCrew) -> void:
	var c := s.carrier(0)
	crew.alarm = s.t - c.hurt < ALARM or c.aim != 0 or c.hand != null
	if not crew.meals.is_empty():
		crew.meals = crew.meals.filter(func(until: float) -> bool: return until > s.t)
	var free := {}
	for job: String in JOBS:
		free[job] = [] as Array[Person]
	var beds := ward(s)
	for i in crew.people.size():
		var p := crew.people[i]
		if not p.alive():
			if p.relief > 0.0 and s.t >= p.relief:
				p = _replace(s, crew, i)
			else:
				continue
		if p.back > s.t:
			continue
		p.back = 0.0
		if p.unit != 0:
			var u := _unit(s, p.unit)
			if u != null and p.hp >= LIMIT and not (u.deck and not _leaves_soon(c, u) and u.ph == ""):
				_board(s, p, u)
				continue
			p.unit = 0
		if p.hp < LIMIT or p.hp < WELL and (p.task == "heal" or p.task == "carried"):
			var badly := p.hp < 20.0 and (p.place != beds or p.to != "")
			_send(s, p, "carried" if badly else "heal", beds, not badly)
			continue
		if p.task in ["repair", "build", "fire", "shoot", "fuel", "arm"] and p.there():
			p.skill = minf(3.0, p.skill + LEARN * 0.5)
		free[p.job].append(p)
	_set_rates(crew, c, free)
	_man_units(s, crew, c, free)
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
	var k := TIRED if crew.tired else 1.0
	c.hands = {
		"repair": _rate(sum.engineer, "engineer") * k,
		"guns": _rate(sum.gunner, "gunner") * k,
		"deck": _rate(sum.deck, "deck") * k,
	}


## Fires first, then the damaged system, then the building site. Soldiers help when there are not enough engineers, and when they are nearer to the fire.
static func _fight_and_fix(s: Sim, crew: ShipCrew, c: Ent, free: Dictionary) -> void:
	var team: Array[Person] = free.engineer
	crew.fixing = fix_target(s, c)
	if crew.fixing == "":
		crew.late = 0.0
	var site := RefitRules.site(s)
	if crew.fires.is_empty() and crew.fixing == "" and site == "":
		return
	var want := 2 + (2 if crew.fires.size() > 0 else 0)
	while team.size() < want and not free.soldier.is_empty():
		team.append(free.soldier.pop_back())
	for place: String in crew.fires:
		var far := 0.0
		for p in _nearest(team, place, FIRE_CREW):
			far = maxf(far, _time_to(p, place))
			_send(s, p, "fire", place, true, crew.fires[place].key)
		for p in _nearest(free.soldier, place, 2):
			if _time_to(p, place) < far * 0.5 or p.task == "fire" and p.there():
				_send(s, p, "fire", place, true, crew.fires[place].key)
			else:
				free.soldier.append(p)
	if crew.fixing != "":
		var bad: bool = c.sys[crew.fixing].out or c.sys[crew.fixing].hp < BAD
		for p in _nearest(team, HOME[crew.fixing], 4 if bad or site == "" else 2):
			_send(s, p, "repair", HOME[crew.fixing], true, crew.fixing)
	if site != "":
		_build(s, team, site)
	# a soldier who was not needed goes back
	for i in range(team.size() - 1, -1, -1):
		if team[i].job == "soldier":
			free.soldier.append(team[i])
			team.remove_at(i)


## They work at the place. One of them at a time gets steel from the dock.
static func _build(s: Sim, free: Array[Person], site: String) -> void:
	var place: String = RefitRules.SLOTS[site].place
	var team: Array[Person] = []
	for i in range(free.size() - 1, -1, -1): # who began the work goes on, also the one who is at the dock now
		if team.size() < RefitRules.TEAM and free[i].task == "build" and free[i].thing == site:
			team.append(free.pop_at(i))
	team.append_array(_nearest(free, place, RefitRules.TEAM - team.size()))
	var carries := team.size() >= 3 and place != "dock" and RefitRules.takes_steel(s, site)
	var carrier: Person = null
	for p in team:
		if p.task != "build" or p.thing != site:
			continue
		if p.target == 1 and carries and not (p.there() and s.t - p.since > 1.0 and p.place == "dock"):
			carrier = p
			break
	if carrier == null and carries: # who is here for the longest time goes next
		for p in team:
			if p.task == "build" and p.thing == site and p.target == 0 and p.there() and s.t - p.since > RefitRules.FETCH and (carrier == null or p.since < carrier.since):
				carrier = p
	for p in team:
		_send(s, p, "build", "dock" if p == carrier else place, true, site, 1 if p == carrier else 0)


## Takes the n people out of the list who are there first.
static func _nearest(team: Array[Person], place: String, n: int) -> Array[Person]:
	var out: Array[Person] = []
	while out.size() < n and not team.is_empty():
		var best := 0
		var least := INF
		for i in team.size():
			var time := _time_to(team[i], place)
			if time < least:
				least = time
				best = i
		out.append(team[best])
		team.remove_at(best)
	return out


static func _time_to(p: Person, place: String) -> float:
	if p.to == "":
		return 0.0 if p.place == place else walk_time(p.place, place)
	var left := (1.0 - p.walk) * walk_time(p.place, p.to)
	return left if p.to == place else left + walk_time(p.to, place)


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
	var more: Array = crew.posts.get(job, [])
	if not more.is_empty(): # the equipment first
		posts = (more + posts).slice(0, maxi(more.size(), posts.size()))
	var turn := 0 if crew.alarm else floori(s.t / SHIFT)
	for i in team.size():
		var p := team[i]
		var n := (i + turn) % team.size()
		var place: String = posts[n][0] if n < posts.size() else JOBS[job].rest
		var task: String = posts[n][1] if n < posts.size() else "rest"
		if task == "shoot" and not crew.alarm:
			task = "watch"
		if task == "shoot" and crew.fire_rule == "hold":
			task = "watch"
		if crew.fires.has(place):
			place = JOBS[job].rest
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
	elif p.to != place and p.place == place and p.walk == 0.0: # not one step yet
		p.to = ""
	elif p.to != place and p.place == place: # turn round
		p.place = p.to
		p.to = place
		p.walk = 1.0 - p.walk


static func _task(s: Sim, p: Person, task: String, thing := "", target := 0) -> void:
	p.task = task
	p.thing = thing
	p.target = target
	p.since = s.t
