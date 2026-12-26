class_name MissileRules
extends RefCounted
## Cruise missiles, and the decoys against them.

const BROKEN := "The weapons have no power, or they are broken."
const NO_LAUNCHER := "The ship has no missile launcher that works. Build one on a mount."
const SHIELD := "Kettle powers the shield of the enemy carrier. Take Kettle first."
const LOAD := 3.5
const LIFE := 20.0
const FLY_ALT := 16.0


static func _why_not(s: Sim, c: Ent) -> String:
	if RefitRules.has(s, c.side, "launcher") <= 0.0:
		return NO_LAUNCHER
	if c.missiles < 1:
		return "No missiles. Build some in the hangar."
	if CarrierRules.rate(c, "guns") <= 0.0:
		return BROKEN
	if c.tube > 0.0:
		return "The missile launcher is loading."
	return ""


## A missile that follows its target.
static func fire(s: Sim, side: int, target_id: int) -> String:
	var c := s.carrier(side)
	var why := _why_not(s, c)
	if why != "":
		return why
	var e := s.ent(target_id)
	if e == null or e.side == side or e.cls == Ent.MISSILE or e.cls == Ent.AIR:
		return "Choose an enemy on the ground or on the water."
	if s.shielded(e):
		return SHIELD
	var reach: float = Rules.UNITS.missile.range
	if c.dist_to(e) > reach:
		return "Too far. A missile flies %d m." % reach
	var m := _launch(s, c)
	m.target = e.id
	if c.hand != null: # it starts to the target, so it also hits things near the ship
		m.a = c.bearing(e)
		m.snapshot()
	return ""


## A missile that flies to a place.
static func fire_at_place(s: Sim, side: int, x: float, z: float, any: bool) -> String:
	var c := s.carrier(side)
	var why := _why_not(s, c)
	if why != "":
		return why
	var reach: float = Rules.UNITS.missile.range
	if c.dist_xz(x, z) > reach + 1.0:
		return "Too far. A missile flies %d m." % reach
	for e in SpotRules.ground_foes(s, side):
		if s.shielded(e) and e.dist_xz(x, z) < 40.0:
			return SHIELD
	var m := _launch(s, c)
	m.goal = Vector2(x, z)
	m.any = any
	m.a = atan2(z - c.z, x - c.x)
	m.snapshot()
	return ""


static func _launch(s: Sim, c: Ent) -> Ent:
	var m := Ent.new()
	c.missiles -= 1
	c.tube = LOAD
	m.id = s.new_id()
	m.kind = "missile"
	m.type = "missile"
	m.side = c.side
	m.x = c.x
	m.z = c.z
	m.a = c.a
	m.ta = c.a
	m.alt = Rules.deck(c.side).alt
	m.hp = Rules.UNITS.missile.hp
	m.hp_max = m.hp
	m.r = 2.0
	m.life = LIFE
	m.hurt = s.t
	m.refresh_spec()
	m.snapshot()
	s.missiles.append(m)
	s.by_id[m.id] = m
	s.version += 1
	s.emit("missile", {"id": m.id, "side": c.side})
	return m


static func decoys(s: Sim, side: int) -> bool:
	var c := s.carrier(side)
	if c.flares < 1:
		return false
	c.flares -= 1
	s.emit("flares", {"side": side})
	for m in s.missiles:
		if m.side != side and m.dist_to(c) < 380.0 and s.rnd() < 0.75:
			m.target = 0
			m.life = minf(m.life, 1.6)
			m.a += 0.7 if s.rnd() < 0.5 else -0.7
	return true


static func _fly(m: Ent) -> void:
	var step: float = Rules.UNITS.missile.speed * Sim.DT
	m.x += cos(m.a) * step
	m.z += sin(m.a) * step
	m.ta = m.a
	m.alt = move_toward(m.alt, FLY_ALT, 6.0 * Sim.DT)


static func step(s: Sim, m: Ent) -> void:
	if m.goal != null:
		_step_steered(s, m)
		return
	var e := s.ent(m.target) if m.target != 0 else null
	m.life -= Sim.DT
	if e != null:
		m.a = Rules.turn_to(m.a, m.bearing(e), 1.7 * Sim.DT)
	elif m.target != 0:
		m.target = 0
		m.life = minf(m.life, 1.5)
	_fly(m)
	if e != null and m.dist_to(e) < minf(e.r, 14.0) + 5.0:
		Combat.kill(s, m)
		var k := 0.8 if e.type == "carrier" else 1.0
		Combat.hit(s, e, Rules.UNITS.missile.dmg * k, s.carrier(m.side).id)
	elif m.life <= 0.0:
		Combat.kill(s, m)


static func _step_steered(s: Sim, m: Ent) -> void:
	var goal: Vector2 = m.goal
	m.life -= Sim.DT
	m.a = Rules.turn_to(m.a, atan2(goal.y - m.z, goal.x - m.x), 1.9 * Sim.DT)
	_fly(m)
	var d := m.dist_xz(goal.x, goal.y)
	var past := d < 40.0 and absf(Rules.turn_diff(m.a, atan2(goal.y - m.z, goal.x - m.x))) > 1.3
	var foes := SpotRules.ground_foes(s, m.side)
	var target: Ent = null
	if m.any or d < 45.0:
		var near := INF
		for e in foes:
			var gap := m.dist_to(e)
			if gap < minf(e.r, 14.0) + 5.0 and gap < near:
				near = gap
				target = e
	if target == null and d > 7.0 and not past and m.life > 0.0:
		return
	if target == null and d <= 7.0: # it comes down exactly there
		m.x = goal.x
		m.z = goal.y
	Combat.kill(s, m)
	# the target takes the full hit, and things next to it take a part
	for e in foes:
		var gap := m.dist_to(e) - e.r * 0.6
		var k := 0.0
		if e == target:
			k = 1.0
		elif gap < 18.0:
			k = (0.35 if target != null else 0.6) * minf(1.0, 1.0 - gap / 18.0)
		if k > 0.0:
			var part := 0.8 if e.type == "carrier" else 1.0
			Combat.hit(s, e, Rules.UNITS.missile.dmg * k * part, s.carrier(m.side).id)
