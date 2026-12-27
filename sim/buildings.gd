class_name BuildingRules
extends RefCounted
## What buildings do alone: grow, repair, build units and shoot.

const FLAK_FAR := 185.0 ## anti-air guns see missiles from this distance


static func step(s: Sim, b: Ent) -> void:
	var d := b.spec
	if b.prog < 1.0:
		var was := b.prog
		b.prog = minf(1.0, b.prog + Sim.DT / d.time)
		b.hp = minf(b.hp_max, b.hp + (b.prog - was) * b.hp_max * 0.8)
		if b.prog >= 1.0:
			s.emit("built", {"id": b.id, "side": b.side})
		return
	if s.t - b.hurt > 10.0:
		b.hp = minf(b.hp_max, b.hp + 2.5 * Sim.DT)
	if IsleRoles.is_silent(s, b):
		b.aim = 0
		return
	match b.type:
		"factory":
			s.produce(b)
		"flak":
			_step_flak(s, b)
		"tower", "trench":
			_step_tower(s, b)


static func _step_tower(s: Sim, b: Ent) -> void:
	b.cd -= Sim.DT
	var e := s.ent(b.aim) if b.aim != 0 else null
	if e == null or e.side == b.side or b.dist_to(e) - e.r > b.spec.range:
		e = Combat.find_target(s, b, b.spec.range) if b.cd <= 0.2 else null
	e = Combat.or_open(s, b, e, b.spec.range)
	b.aim = e.id if e != null else 0
	if e == null:
		return
	b.ta = Rules.turn_to(b.ta, b.bearing(e), 3.0 * Sim.DT)
	if b.cd <= 0.0 and Combat.sees(s, b, e):
		Combat.fire(s, b, e)


## Missiles first, from far away. Then aircraft.
static func _step_flak(s: Sim, b: Ent) -> void:
	b.cd -= Sim.DT
	var e: Ent = null
	var near := FLAK_FAR
	for m in s.missiles:
		var gap := m.dist_to(b)
		if m.side != b.side and gap < near:
			near = gap
			e = m
	if e == null:
		e = Combat.find_target(s, b, b.spec.range)
	b.aim = e.id if e != null else 0
	if e == null:
		return
	b.ta = Rules.turn_to(b.ta, b.bearing(e), 5.0 * Sim.DT)
	if b.cd > 0.0:
		return
	b.cd = b.spec.reload
	var time := 0.05 + b.dist_to(e) / 400.0
	var k := 1.0
	if e.kind == "missile":
		k = 6.0
	elif e.type == "scout":
		k = 0.6
	Combat.add_shot(s, b, e, time, b.spec.dmg * k * (0.3 + s.rnd() * 1.4))
	s.emit("shot", {"from": b.id, "to": e.id, "time": time, "kit": "aa", "big": false, "close": true})
