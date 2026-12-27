class_name TorpedoRules
extends RefCounted
## Torpedoes of the carriers, noisemakers, damage to parts of a carrier, and the last fight between the carriers.

const NO_TUBES := "The ship has no torpedo tubes that work. Build them on a mount."
const TUBES := 2
const SPEED := 31.0
const TURN := 0.24
const ARM := 90.0 ## metres before it can turn and explode
const LIFE := 44.0
const SEE := 300.0
const CONE := 1.15 ## it sees only to the front
const DMG := 340.0
const LOAD := 42.0
const PARTS := 4.0 ## price of one torpedo
const GAP := 3.0
const NOISE_MAX := 2
const NOISE_LOAD := 45.0
const NOISE_LIFE := 20.0
const NOISE_PULL := 260.0
const DEPTH := -1.5 ## height for the picture

## The crew of the enemy. gap: seconds between two shots. miss: how badly it aims. dodge: how often it uses a noisemaker.
const CREW := {
	"easy": {"gap": 55.0, "miss": 0.16, "dodge": 0.35},
	"normal": {"gap": 36.0, "miss": 0.09, "dodge": 0.55},
	"hard": {"gap": 28.0, "miss": 0.04, "dodge": 0.8},
}
const HEARING := 460.0 ## a carrier hears another one from this distance
## The rounds of the last battle. The times are seconds, the parts are parts of the full hull.
const DUEL := {"away": false, "until": 0.0, "round": 1, "start": -1.0, "kind": "", "x": 0.0, "z": 0.0, "isle": "",
	"there": false, "since": 0.0, "from": 0.0, "back": 0.0, "smoke": -1.0, "limit": 1.0, "run": 0.0, "open": 0.0, "power": {}}
const LAST_ROUND := 3
const BREAKS: Array[float] = [0.66, 0.33] ## she breaks off with less hull than this
const FIGHT_MOST := 300.0 ## after this time from the first hit nobody breaks off any more
const PRESS := 60.0 ## and after these she sails with all power at the ship of the player
const REST := 60.0 ## she repairs so long at her place
const REPAIR := 0.14 ## and so much
const BACK_MOST := 0.8 ## never more than this
const SMOKE := 20.0
const WAY_MOST := 1200.0
const RUN_SPEED := 20.0 ## for the time that the player reads
const FOLLOWED := 210.0 ## the player is so near to her place: she fights there
const CHASED := 0.2 ## she lost so much on her way: she turns and fights
const GUARD := 260.0
const GUARDS := 4 ## so many of her tanks and gunboats there attack the player who follows
const GROUP := 2
const WEAK := 0.5 ## a ship of the player with less hull can break off, when hers has more
const RUN := 4.0 ## it sails away from her for so long
const SHIELD := 60.0 ## after so long with her shield she is safe, and the battle is over
const WAIT := 80.0
const GO := 350.0 ## she sails so far away from it
const CREW_REPAIR := 2.0 ## in a pause the engineers of the player repair the hull this many times as fast
## Places of the systems along the ship, in metres. Stern, middle and bow. For the ship of the player and of the enemy.
const PART_PLACES: Array[Dictionary] = [{"engine": -37.0, "radar": -3.0, "guns": 37.0}, {"engine": -34.0, "radar": -3.0, "guns": 31.0}]


static func fire(s: Sim, side: int, a: float) -> String:
	var c := s.carrier(side)
	if RefitRules.has(s, side, "tubes") <= 0.0:
		return NO_TUBES
	if CarrierRules.rate(c, "guns") <= 0.0:
		return MissileRules.BROKEN
	if c.eels < 1:
		if s.sides[side].steel < PARTS and c.eel_load == 0.0:
			return "The tubes are empty. A new torpedo needs %d Steel." % PARTS
		return "The torpedo tubes are loading."
	if c.eel_wait > 0.0:
		return "Wait for the next tube."
	# it starts next to the hull
	var b := a - c.a
	var out := 1.0 / maxf(absf(cos(b)) / 52.0, absf(sin(b)) / 17.0)
	var x := c.x + cos(a) * out
	var z := c.z + sin(a) * out
	for one in s.islands:
		if one.depth(x, z) > -6.0 or one.depth(x + cos(a) * 40.0, z + sin(a) * 40.0) > -6.0:
			return "Land is too near in that direction."
	c.eels -= 1
	c.eel_wait = GAP
	var torp := Ent.new()
	torp.id = s.new_id()
	torp.kind = "torp"
	torp.type = "torpedo"
	torp.side = side
	torp.x = x
	torp.z = z
	torp.a = a
	torp.ta = a
	torp.alt = DEPTH
	torp.life = LIFE
	torp.snapshot()
	s.torps.append(torp)
	s.emit("torpedo", {"id": torp.id, "side": side, "x": x, "z": z})
	return ""


static func drop_noise(s: Sim, side: int) -> bool:
	var c := s.carrier(side)
	if c.pings < 1:
		return false
	c.pings -= 1
	var n := {"id": s.new_id(), "side": side, "x": c.x - cos(c.a) * 58.0, "z": c.z - sin(c.a) * 58.0, "life": NOISE_LIFE}
	s.noise.append(n)
	s.emit("noise", {"id": n.id, "side": side, "x": n.x, "z": n.z})
	return true


## Does the point touch the ship? The carrier is long and narrow, so the bow is a small target.
static func touches(u: Ent, x: float, z: float) -> bool:
	if u.type != "carrier":
		return u.dist_xz(x, z) < u.r + 3.0
	var local := FlightRules.to_local(u, x, z)
	return absf(local[0]) < (52.0 if u.side == 0 else 49.0) and absf(local[1]) < 12.0


# ---------- parts of a carrier ----------

## The part of the carrier e that a gun points at: engine, radar or guns.
static func part_at(from: Ent, e: Ent, angle: float) -> String:
	var best := "radar"
	var near := 9.0
	var places := PART_PLACES[e.side]
	for key: String in places:
		var x: float = e.x + cos(e.a) * places[key]
		var z: float = e.z + sin(e.a) * places[key]
		var off := absf(Rules.turn_diff(angle, atan2(z - from.z, x - from.x)))
		if off < near - 1e-6:
			near = off
			best = key
	return best


## The player aims by hand at a part of the enemy carrier.
static func hit_part(s: Sim, e: Ent, dmg: float, from: Ent, at = null) -> bool:
	if at == null and (from == null or from.hand == null) or dmg > 200.0:
		return false
	var key := ""
	if at == null:
		key = part_at(from, e, from.ta)
	else: # the part next to the place of the hit
		var along := FlightRules.to_local(e, at.x, at.z)[0]
		var places := PART_PLACES[e.side]
		for name: String in places:
			if key == "" or absf(places[name] - along) < absf(places[key] - along):
				key = name
	hurt_part(s, e, key, dmg * 0.3, dmg)
	e.sys[key].hit_t = s.t
	return true


## blow: the damage of the whole hit. along: the place on the ship, in metres to the bow, or NAN.
static func hurt_part(s: Sim, e: Ent, key: String, n: float, blow := 0.0, along := NAN) -> void:
	var part: Dictionary = e.sys[key]
	part.hp = maxf(0.0, part.hp - n)
	CrewRules.hit(s, e, key, n)
	RefitRules.hit(s, e, key, n, blow, along)
	if part.hp <= 0.0 and not part.out:
		part.out = true
		s.emit("system", {"side": e.side, "key": key})


# ---------- one step ----------

static func step(s: Sim) -> void:
	for side in s.sides:
		_load_tubes(s, side)
	for torp: Ent in s.torps.duplicate():
		_step_torp(s, torp)
		if s.over != null:
			return
	for i in range(s.noise.size() - 1, -1, -1):
		s.noise[i].life -= Sim.DT
		if s.noise[i].life <= 0.0:
			s.noise.remove_at(i)
	if s.ticks() % 5 != 0:
		return
	s._forget_seen()
	_step_duel(s)
	_step_crew(s, 1)
	for brain in s.brains:
		if brain.side == 0:
			_step_crew(s, 0)


static func _load_tubes(s: Sim, side: Side) -> void:
	var c := side.carrier
	c.eel_wait -= Sim.DT
	var tubes := RefitRules.has(s, c.side, "tubes")
	if c.eels < TUBES and tubes > 0.0:
		if c.eel_load == 0.0 and side.steel >= PARTS:
			side.steel -= PARTS
			c.eel_load = 0.001
		if c.eel_load > 0.0:
			c.eel_load += Sim.DT * CarrierRules.rate(c, "guns") * minf(tubes, 1.0)
			if c.eel_load > LOAD:
				c.eels += 1
				c.eel_load = 0.0
				s.emit("eel", {"side": c.side})
	if c.pings < NOISE_MAX:
		c.ping_t += Sim.DT
		if c.ping_t > NOISE_LOAD:
			c.pings += 1
			c.ping_t = 0.0


static func _step_torp(s: Sim, torp: Ent) -> void:
	var armed := torp.run_m > ARM
	torp.life -= Sim.DT
	torp.run_m += SPEED * Sim.DT
	if armed:
		_look(s, torp)
	torp.x += cos(torp.a) * SPEED * Sim.DT
	torp.z += sin(torp.a) * SPEED * Sim.DT
	torp.ta = torp.a
	torp.v = SPEED
	if armed:
		for u: Ent in s.foe_units(torp.side):
			if u.cls == Ent.SHIP and touches(u, torp.x, torp.z):
				_explode(s, torp, u)
				return
	for n in s.noise:
		if n.id == torp.aim and torp.dist_xz(n.x, n.z) < 7.0:
			if s.rnd() < 0.7:
				n.life = 0.0
				_end(s, torp, "noise")
				return
			torp.tried_noise = n.id
			break
	if torp.life <= 0.0 or torp.x < 0.0 or torp.z < 0.0 or torp.x > Rules.MAP_W or torp.z > Rules.MAP_H:
		_end(s, torp, "end")
	elif s.island_at(torp.x, torp.z, 2.0) != null:
		_end(s, torp, "land")


## Turns to the loudest thing in front of it.
static func _look(s: Sim, torp: Ent) -> void:
	var score := 1e9
	var aim := 0
	var aim_x := 0.0
	var aim_z := 0.0
	for u: Ent in s.foe_units(torp.side):
		if u.cls != Ent.SHIP or not _hears(torp, u.x, u.z, SEE):
			continue
		var value := torp.dist_to(u) * (0.8 if u.type == "carrier" else 1.0)
		if value < score:
			score = value
			aim = u.id
			aim_x = u.x
			aim_z = u.z
	for n in s.noise:
		if n.side == torp.side or torp.tried_noise == n.id or not _hears(torp, n.x, n.z, NOISE_PULL):
			continue
		var value := torp.dist_xz(n.x, n.z) * 0.25
		if value < score:
			score = value
			aim = n.id
			aim_x = n.x
			aim_z = n.z
	torp.aim = aim
	if aim != 0:
		torp.a = Rules.turn_to(torp.a, atan2(aim_z - torp.z, aim_x - torp.x), TURN * Sim.DT)


static func _hears(torp: Ent, x: float, z: float, reach: float) -> bool:
	var d := torp.dist_xz(x, z)
	if d > reach:
		return false
	return d <= 40.0 or absf(Rules.turn_diff(torp.a, atan2(z - torp.z, x - torp.x))) <= CONE


static func _end(s: Sim, torp: Ent, kind: String) -> void:
	s.torps.erase(torp)
	s.emit("torpend", {"id": torp.id, "side": torp.side, "x": torp.x, "z": torp.z, "kind": kind})


static func _explode(s: Sim, torp: Ent, u: Ent) -> void:
	_end(s, torp, "hit")
	var k: float = s.numbers.gun if torp.side == 1 else 1.0
	if u.type == "carrier" and not s.shielded(u):
		var along := FlightRules.to_local(u, torp.x, torp.z)[0]
		var key := "engine" if along < -16.0 else ("radar" if along < 16.0 else "guns")
		hurt_part(s, u, key, 45.0 * (0.6 + k * 0.4), DMG, along)
	Combat.hit(s, u, DMG * (k if u.type == "carrier" else 1.0), s.carrier(torp.side).id)


# ---------- the last fight ----------

## The crew of a computer carrier fires torpedoes and uses noisemakers.
static func _step_crew(s: Sim, side: int) -> void:
	var c := s.carrier(side)
	var e := s.carrier(1 - side)
	var skill: Dictionary = CREW[s.level] if side == 1 else CREW.normal
	for torp in s.torps:
		if torp.side != side and not torp.seen_by_foe and torp.dist_to(c) < 210.0:
			torp.seen_by_foe = true
			if s.rnd() < skill.dodge:
				drop_noise(s, side)
	var d := c.dist_to(e)
	if s.t < c.shoot_t or c.eels < 1 or d > 640.0 or s.duel.away or s.shielded(e):
		return
	if d > HEARING and not s.seen(side, e):
		return
	var time := d / SPEED
	var x := e.x + cos(e.a) * e.sp * time
	var z := e.z + sin(e.a) * e.sp * time
	if not s.nav.is_clear(c.x, c.z, x, z):
		c.shoot_t = s.t + 5.0
		return
	var angle: float = atan2(z - c.z, x - c.x) + (s.rnd() - 0.5) * 2.0 * skill.miss
	c.shoot_t = s.t + (skill.gap if fire(s, side, angle) == "" else 5.0)


## The last battle has up to three rounds. At the end of the first and of the second one side breaks off, and there is a pause.
## She runs to a place with islands or units of her own, or she lets the weaker ship of the player go. In the last round nobody runs.
static func _step_duel(s: Sim) -> void:
	var state := s.duel
	if not state.has("round"): # a war from before there were rounds
		state.merge(DUEL)
		state.round = 2 if state.get("fled", false) else 1
	var c := s.carrier(1)
	var me := s.carrier(0)
	if s.shielded(c):
		state.away = false
		if state.start >= 0.0 and s.t - state.open > SHIELD: # Kettle is hers again: the next battle is a new one
			state.start = -1.0
			state.round = 1
			state.limit = 1.0
		return
	state.open = s.t
	if state.start < 0.0 and (_hit_by(s, c, me) or _hit_by(s, me, c)):
		state.start = s.t
	if state.away:
		_step_pause(s, c, me)
		return
	if state.start < 0.0:
		return
	if s.t - state.start > FIGHT_MOST and state.round < LAST_ROUND:
		_last_round(s)
	if s.t - state.start > FIGHT_MOST + PRESS: # nobody runs from her for ever
		_power(c, true)
	if state.round >= LAST_ROUND:
		return
	if c.hp < c.hp_max * minf(BREAKS[state.round - 1], state.limit):
		if not c.sys.engine.out:
			_break_off(s, c, me)
		return
	# the ship of the player is the weaker one, or it has no guns, and it sails away
	var weak := me.hp < me.hp_max * WEAK and me.hp / me.hp_max < c.hp / c.hp_max or CarrierRules.gun_rate(me) <= 0.05
	var runs := weak and me.sp > 0.2 * me.spec.speed * CarrierRules.rate(me, "engine") and absf(Rules.turn_diff(me.a, c.bearing(me))) < 1.4
	state.run = state.run + 0.5 if runs else 0.0
	if state.run >= RUN:
		_let_go(s, c, me)


static func _hit_by(s: Sim, e: Ent, from: Ent) -> bool:
	return e.from_id == from.id and s.t - e.hurt < 0.55


static func _pause(s: Sim, kind: String, x: float, z: float, seconds: float) -> void:
	var state := s.duel
	state.away = true
	state.kind = kind
	state.x = x
	state.z = z
	state.there = false
	state.since = s.t
	state.until = minf(s.t + seconds, maxf(state.start + FIGHT_MOST, s.t + 20.0))
	state.run = 0.0
	var gone := s.carrier(1 if kind == "runs" else 0)
	s.emit("flee", {"round": state.round, "who": gone.side, "hull": roundi(100.0 * gone.hp / gone.hp_max)})
	state.round += 1


static func _last_round(s: Sim) -> void:
	s.duel.round = LAST_ROUND
	WarLog.last_round(s)


static func _break_off(s: Sim, c: Ent, me: Ent) -> void:
	var place := _refuge(s, c, me)
	if place.is_empty():
		_last_round(s)
		s.say(0, "Radio", "The enemy carrier has no safe place to run to. It fights to the end.", c, "warn")
		return
	s.duel.isle = place.isle
	s.duel.from = c.hp
	s.duel.back = minf(c.hp_max * BACK_MOST, c.hp + c.hp_max * REPAIR)
	_pause(s, "runs", place.x, place.z, place.way / RUN_SPEED + REST)
	_power(c, true)
	s.order([c], {"t": "move", "x": place.x, "z": place.z})
	s.duel.smoke = s.t + SMOKE
	drop_noise(s, 1)
	s.decoys(1)
	s.say(0, "Radio", "The enemy carrier runs away behind smoke, to %s. Follow it, or repair now." % _place_name(s), c, "warn")


## She sails away from the player, so that also a ship with broken engines gets its pause.
static func _let_go(s: Sim, c: Ent, me: Ent) -> void:
	s.duel.isle = ""
	s.duel.from = c.hp
	s.duel.back = c.hp
	var place := _refuge(s, c, me)
	if place.is_empty():
		var a := me.bearing(c)
		var p := s.nav_big.water_point(clampf(c.x + cos(a) * GO, 60.0, Rules.MAP_W - 60.0), clampf(c.z + sin(a) * GO, 60.0, Rules.MAP_H - 60.0))
		place = {"x": p.x, "z": p.y}
	_pause(s, "waits", place.x, place.z, WAIT)
	s.order([c], {"t": "move", "x": place.x, "z": place.z})
	s.say(0, "Radio", "The enemy carrier lets you go. It comes again in %d s. Repair now." % roundi(s.duel.until - s.t), me, "good")


## She sails to the place, repairs a little, and comes back. When the player follows her, she fights there.
static func _step_pause(s: Sim, c: Ent, me: Ent) -> void:
	var state := s.duel
	if not state.there and (c.dist_xz(state.x, state.z) < 70.0 or c.order.t == "idle"):
		state.there = true
		_power(c, false)
	if state.there and state.kind == "runs" and s.t - c.hurt > 5.0 and c.hp < state.back:
		c.hp += c.hp_max * REPAIR / REST * 0.5
	if state.kind == "runs":
		c.hp = minf(c.hp, state.back) # not more than the goal line says
	if s.ticks() % 50 == 0:
		_call_back(s, me)
	if s.t - me.hurt > 15.0: # CarrierRules does the normal part
		me.hp = minf(me.hp_max, me.hp + 3.0 * CarrierRules.rate(me, "repair") * (CREW_REPAIR - 1.0) * 0.5)
	var gap := c.dist_to(me)
	if c.sys.engine.out and not state.there and state.kind == "runs":
		_fight(s, c, "The engines of the enemy carrier are broken. It cannot run away.")
	elif state.kind == "waits":
		if s.t - state.since > 20.0 and _hit_by(s, c, me):
			_fight(s, c, "The enemy carrier fights again.")
	elif state.there and gap < FOLLOWED:
		_guards(s, me)
		_fight(s, c, "The enemy carrier fights at %s, and its units help it." % _place_name(s) if state.isle != "" else "The enemy carrier turns and fights.")
	elif not state.there and c.hp < state.from - c.hp_max * CHASED:
		_fight(s, c, "The enemy carrier cannot get away from you. It turns and fights.")
	if state.away and s.t > state.until:
		_fight(s, c, "The enemy carrier comes back with %d%% of its hull." % roundi(100.0 * c.hp / c.hp_max))


static func _fight(s: Sim, c: Ent, text: String) -> void:
	s.duel.away = false
	s.duel.smoke = -1.0
	s.duel.limit = c.hp / c.hp_max - 0.1 # no second flight at once
	_power(c, false)
	c.clear_path()
	s.order([c], {"t": "attack", "target": s.carrier(0).id})
	if s.duel.round >= LAST_ROUND:
		_last_round(s)
	s.say(0, "Radio", ("Last round. " if s.duel.round >= LAST_ROUND else "") + text, c, "warn")


## Her power: to the engines when she runs. After the first round her guns are damaged: they load slower.
static func _power(c: Ent, run: bool) -> void:
	for key: String in c.sys:
		c.sys[key].power = {"engine": 4, "guns": 1, "radar": 1, "repair": 2}[key] if run else {"engine": 2, "guns": 1, "radar": 3, "repair": 2}[key]


## The pause is for both sides: her units that attack the ship of the player, and her boats near it, come to her place.
static func _call_back(s: Sim, me: Ent) -> void:
	var list := s.own_units[1].filter(func(u: Ent) -> bool:
		return u.type != "carrier" and u.kit != "robots" and u.order.t == "attack" and u.order.get("target", 0) == me.id or u.type == "gunboat" and u.dist_to(me) < 220.0)
	if not list.is_empty():
		for leader in s.leaders:
			if leader.side == 1:
				leader.take(list)
		s.order(list, {"t": "move", "x": s.duel.x, "z": s.duel.z})


## Her tanks and gunboats at this place go for the ship of the player.
static func _guards(s: Sim, me: Ent) -> void:
	var list := near(s, s.duel.x, s.duel.z).filter(func(u: Ent) -> bool: return u.kind == "unit" and u.kit != "robots")
	if list.is_empty():
		return
	list.sort_custom(func(a: Ent, b: Ent) -> bool: return a.dist_to(me) < b.dist_to(me))
	list = list.slice(0, GUARDS)
	for leader in s.leaders:
		if leader.side == 1:
			leader.take(list)
	s.order(list, {"t": "attack", "target": me.id})


## Gun towers, tanks and gunboats of the enemy next to a place.
static func near(s: Sim, x: float, z: float) -> Array[Ent]:
	var out: Array[Ent] = []
	for u: Ent in s.own_units[1]:
		if u.type in ["tank", "gunboat"] and u.dist_xz(x, z) < GUARD:
			out.append(u)
	for b: Ent in s.own_buildings(1):
		if b.hp > 0.0 and b.type == "tower" and b.prog >= 1.0 and b.dist_xz(x, z) < GUARD:
			out.append(b)
	return out


## The place where she repairs: {x, z, isle, way}, or {} when she can reach none. Islands of her own, or a group of her units.
static func _refuge(s: Sim, c: Ent, me: Ent) -> Dictionary:
	var list: Array[Dictionary] = []
	for one in s.islands:
		if one.owner == 1:
			var a := atan2(one.z - me.z, one.x - me.x) # behind the island
			var far := one.reach + 45.0
			list.append({"x": one.x + cos(a) * far, "z": one.z + sin(a) * far, "isle": one.id})
	for u: Ent in s.own_units[1] if list.is_empty() else []:
		if u.type == "gunboat" and near(s, u.x, u.z).size() >= GROUP:
			list.append({"x": u.x, "z": u.z, "isle": ""})
	var best := {}
	var score := -INF
	for p in list:
		var at := s.nav_big.water_point(clampf(p.x, 60.0, Rules.MAP_W - 60.0), clampf(p.z, 60.0, Rules.MAP_H - 60.0))
		p.x = at.x
		p.z = at.y
		if c.dist_xz(p.x, p.z) > WAY_MOST or me.dist_xz(p.x, p.z) < FOLLOWED + 60.0:
			continue
		var way := s.nav_big.path(c.x, c.z, p.x, p.z)
		p.way = 0.0
		var from := Vector2(c.x, c.z)
		var free := true
		for q in way:
			# not past the guns of the player
			var close := Geometry2D.get_closest_point_to_segment(Vector2(me.x, me.z), from, q)
			free = free and close.distance_to(Vector2(me.x, me.z)) > minf(c.dist_to(me), 200.0) * 0.7
			p.way += from.distance_to(q)
			from = q
		if not free or p.way > WAY_MOST or p.way < 120.0:
			continue
		var value: float = minf(near(s, p.x, p.z).size(), 6.0) - p.way / 150.0
		if value > score:
			score = value
			best = p
	return best


static func _place_name(s: Sim) -> String:
	return s.island(s.duel.isle).name if s.duel.isle != "" else "its units"


## A hit that nobody aimed does not stop her engines before the last round: only a shot at the stern or a torpedo takes a round from the player.
static func lucky_part(s: Sim, e: Ent, key: String) -> String:
	return "radar" if key == "engine" and e.side == 1 and s.duel.get("round", 1) < LAST_ROUND else key


## For the picture. The UI can also show a war without rounds.
static func smokes(s: Variant) -> bool:
	return s is Sim and s.t < s.duel.get("smoke", -1.0)


## Guns do not find a ship in smoke. A shell by hand still can.
static func in_smoke(s: Sim, e: Ent) -> bool:
	return e.type == "carrier" and e.side == 1 and smokes(s) and s.rnd() < 0.9


## The computer that plays the side of the player: 1 = repair now, -1 = fight now, 0 = as always. In a pause it gives power to Repair.
static func play_round(s: Sim) -> int:
	var state := s.duel
	var me := s.carrier(0)
	var c := s.carrier(1)
	if s.shielded(c) or state.get("start", -1.0) < 0.0:
		return 0
	var rest: bool = state.away and (state.kind == "waits" or CarrierRules.gun_rate(me) <= 0.05 and state.power.is_empty() or c.hp > c.hp_max * 0.15 and (me.hp < me.hp_max * 0.75 or near(s, state.x, state.z).size() > 4))
	if rest and state.power.is_empty():
		state.power = {}
		for key: String in me.sys:
			state.power[key] = me.sys[key].power
		me.sys.guns.power = 0
		me.sys.radar.power = 0
		CarrierRules.set_power(me, "repair", 1)
		CarrierRules.set_power(me, "repair", 1)
	elif not rest and not state.power.is_empty():
		for key: String in me.sys:
			me.sys[key].power = state.power[key]
		state.power = {}
	if state.away:
		return 1 if rest else -1
	return 0
