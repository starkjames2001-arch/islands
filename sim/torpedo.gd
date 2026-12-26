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
const FLEE_POINTS: Array[Vector2] = [Vector2(2280, 800), Vector2(2200, 180), Vector2(2250, 1430), Vector2(1420, 1450), Vector2(1300, 120)]
## Places of the systems along the ship, in metres. Stern, middle and bow. For the ship of the player and of the enemy.
const PART_PLACES: Array[Dictionary] = [{"engine": -37.0, "radar": -3.0, "guns": 37.0}, {"engine": -34.0, "radar": -3.0, "guns": 31.0}]


static func fire(s: Sim, side: int, a: float) -> String:
	var c := s.carrier(side)
	if RefitRules.has(s, side, "tubes") <= 0.0:
		return NO_TUBES
	if CarrierRules.rate(c, "guns") <= 0.0:
		return MissileRules.BROKEN
	if c.eels < 1:
		if s.sides[side].parts < PARTS and c.eel_load == 0.0:
			return "The tubes are empty. A new torpedo needs %d Parts." % PARTS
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
		if c.eel_load == 0.0 and side.parts >= PARTS:
			side.parts -= PARTS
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


## The enemy carrier leaves the fight one time, to repair.
static func _step_duel(s: Sim) -> void:
	var state := s.duel
	var c := s.carrier(1)
	if not s.shielded(c):
		if not state.found and s.seen(0, c):
			state.found = true
		if c.sys.guns.out or c.hp < c.hp_max * 0.6:
			state.broke = true
		if not state.fled and c.hp < c.hp_max * 0.33 and not c.sys.engine.out:
			_flee(s, c)
	if not state.away:
		return
	if s.t - c.hurt > 5.0:
		c.hp = minf(c.hp_max * 0.55, c.hp + 14.0 * 0.5)
	if s.t > state.until or c.hp >= c.hp_max * 0.549 or c.sys.engine.out:
		state.away = false
		c.order = {"t": "idle"}
		c.clear_path()
		if c.sys.engine.out:
			s.say(0, "Radio", "The engines of the enemy carrier are broken. It cannot run away.", c, "warn")
		else:
			s.say(0, "Radio", "The enemy carrier comes back to fight.", c, "warn")


static func _flee(s: Sim, c: Ent) -> void:
	var me := s.carrier(0)
	var best := FLEE_POINTS[0]
	var score := -INF
	for p in FLEE_POINTS:
		var own := c.dist_xz(p.x, p.y)
		var value := me.dist_xz(p.x, p.y) - own * 0.6
		if own > 350.0 and value > score:
			score = value
			best = p
	s.duel.fled = true
	s.duel.away = true
	s.duel.until = s.t + 75.0
	s.order([c], {"t": "move", "x": best.x, "z": best.y})
	drop_noise(s, 1)
	s.decoys(1)
	s.emit("flee", {"x": c.x, "z": c.z})
	s.say(0, "Radio", "The enemy carrier runs away to repair. Follow it, and hit its stern to stop the engines.", c, "warn")
