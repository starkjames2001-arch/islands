class_name SpotRules
extends RefCounted
## What the camera of a plane marks, and the deck gun that fires at a far target.

const RANGE := 520.0 ## of the normal gun. For a real ship: c.spec.far
const SHELLS := 5
const GAP := 0.45 ## seconds between two shells
const LOAD := 20.0 ## seconds between two salvos. For some guns: Rules.SHIP_GUNS.load
const BLAST := 13.0
const MARK := 10.0 ## seconds that a marked enemy stays on the map
const CAMERA := {"scout": 520.0, "striker": 340.0} ## how far the camera of each plane sees


static func is_marked(s: Sim, e: Ent) -> bool:
	return s.marks.get(e.id, -1.0) > s.t


## The camera of the player sees this enemy now.
static func mark(s: Sim, id: int) -> void:
	s.marks[id] = s.t + MARK


static func ground_foes(s: Sim, side: int) -> Array[Ent]:
	var out: Array[Ent] = []
	for u: Ent in s.foe_units(side):
		if u.side != side and not u.deck and not u.flies:
			out.append(u)
	for b: Ent in s.foe_buildings(side):
		if b.hp > 0.0:
			out.append(b)
	return out


static func fire(s: Sim, side: int, id: int) -> String:
	var c := s.carrier(side)
	var e := s.ent(id)
	if e == null or e.side == side or e.deck or e.cls == Ent.AIR or e.cls == Ent.MISSILE:
		return "The deck gun needs a target on the ground or on the water."
	if c.gun == "none":
		return CarrierRules.NO_GUN
	if CarrierRules.gun_rate(c) <= 0.0:
		return MissileRules.BROKEN
	if c.gun_load > 0.0 or not s.salvo.is_empty():
		return "The deck gun is loading."
	if s.shielded(e):
		return MissileRules.SHIELD
	if c.dist_to(e) > c.spec.far:
		return "Too far. The deck gun reaches %d m." % c.spec.far
	c.gun_load = Rules.SHIP_GUNS[c.gun].get("load", LOAD)
	c.cd = maxf(c.cd, SHELLS * GAP + 1.5)
	s.salvo = {"side": side, "target": id, "x": e.x, "z": e.z, "left": SHELLS, "at": s.t + 0.6}
	return ""


static func step(s: Sim) -> void:
	for side in s.sides:
		if side.carrier.gun_load > 0.0:
			side.carrier.gun_load = maxf(0.0, side.carrier.gun_load - Sim.DT * CarrierRules.gun_rate(side.carrier))
	if s.ticks() % 20 == 0:
		for id: int in s.marks.keys():
			if s.marks[id] < s.t:
				s.marks.erase(id)
	if not s.salvo.is_empty():
		_step_salvo(s)
	for i in range(s.shells.size() - 1, -1, -1):
		if s.shells[i].at <= s.t:
			var shell: Dictionary = s.shells[i]
			s.shells.remove_at(i)
			_burst(s, shell)


## The shells fall around the place where the target will be.
static func _step_salvo(s: Sim) -> void:
	var fight := s.salvo
	var c := s.carrier(fight.side)
	var e := s.ent(fight.target)
	if e != null:
		fight.x = e.x
		fight.z = e.z
	if not c.live:
		c.ta = Rules.turn_to(c.ta, atan2(fight.z - c.z, fight.x - c.x), 4.0 * Sim.DT)
	if s.t < fight.at:
		return
	fight.at += GAP
	var d := c.dist_xz(fight.x, fight.z)
	var time := 0.8 + d / 170.0
	var angle := s.rnd() * TAU
	var miss: float = sqrt(s.rnd()) * (4.0 + 7.0 * d / RANGE + 5.0 * s.weather().wind)
	var ahead := e.v * time if e != null and e.kind == "unit" else 0.0
	var heading := e.a if e != null else 0.0
	var x: float = fight.x + cos(heading) * ahead + cos(angle) * miss
	var z: float = fight.z + sin(heading) * ahead + sin(angle) * miss
	s.shells.append({"at": s.t + time, "x": x, "z": z, "side": fight.side})
	s.emit("shell", {"from": c.id, "side": fight.side, "x": x, "z": z, "time": time})
	fight.left -= 1
	if fight.left <= 0:
		s.salvo = {}


static func _burst(s: Sim, shell: Dictionary) -> void:
	var from := s.carrier(shell.side).id
	var hits := 0
	var dead := 0
	for e in ground_foes(s, shell.side):
		var gap := e.dist_xz(shell.x, shell.z) - e.r * 0.6
		var k := 1.0 if gap < 3.0 else 1.0 - (gap - 3.0) / (BLAST - 3.0)
		if k <= 0.0:
			continue
		hits += 1
		var part := 0.7 if e.type == "carrier" else 1.0
		Combat.hit(s, e, s.carrier(shell.side).spec.salvo * k * part * (0.85 + s.rnd() * 0.3), from)
		if e.hp <= 0.0:
			dead += 1
	s.emit("splash", {"x": shell.x, "z": shell.z, "side": shell.side, "hits": hits, "dead": dead})
