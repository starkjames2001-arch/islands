class_name CarrierRules
extends RefCounted
## The carrier: its systems, engine, guns, and the bay with the units inside it.

const FLARES := 3
const FLARE_LOAD := 35.0
const EXIT_GAP := 0.7 ## seconds between two units that leave the bay
const DOCK_REACH := 40.0 ## a unit this near can drive into the carrier
const POWER_RATE := {
	"engine": [0.15, 0.7, 1.0, 1.18, 1.35],
	"radar": [90.0, 200.0, 300.0, 400.0, 500.0],
	"guns": [0.0, 0.65, 1.0, 1.3, 1.6],
	"repair": [0.0, 0.5, 1.0, 1.7, 2.6],
}


# ---------- systems ----------

## 0 = broken, 1 = no damage.
static func works(c: Ent, key: String) -> float:
	var part: Dictionary = c.sys[key]
	return 0.0 if part.out else 0.4 + 0.6 * part.hp / 100.0


## How well a system works now: power and damage together. Radar: metres. The others: 1 = normal.
static func rate(c: Ent, key: String) -> float:
	var value: float = POWER_RATE[key][c.sys[key].power] * works(c, key) * c.hands.get(key, 1.0)
	if key == "engine":
		return maxf(0.15, value)
	if key == "radar":
		return maxf(90.0, value)
	return value


static func set_power(c: Ent, key: String, by: int) -> bool:
	if not c.sys.has(key):
		return false
	var part: Dictionary = c.sys[key]
	if by > 0 and part.power >= 4 or by <= 0 and part.power <= 0:
		return false
	var used := 0
	for other: Dictionary in c.sys.values():
		used += other.power
	if by > 0 and used >= Rules.POWER:
		var rich := {}
		for name: String in c.sys:
			var other: Dictionary = c.sys[name]
			if name != key and other.power > 0 and (rich.is_empty() or other.power > rich.power):
				rich = other
		if rich.is_empty():
			return false
		rich.power -= 1
	part.power += 1 if by > 0 else -1
	return true


static func _repair_systems(s: Sim, c: Ent) -> void:
	var worst: Dictionary = c.sys.engine
	for part: Dictionary in c.sys.values():
		if part.hp < worst.hp:
			worst = part
	if worst.hp >= 100.0:
		return
	var speed := 1.0
	var doing := ""
	if s.sides[c.side].crew != null: # people do it: they choose the system, and first they have to be there
		doing = CrewRules.fix_target(s, c)
		if doing == "":
			return
		worst = c.sys[doing]
		speed = CrewRules.fix_speed(s, c)
	worst.hp = minf(100.0, worst.hp + 1.3 * speed * rate(c, "repair") * Sim.DT + 0.15 * Sim.DT)
	if doing != "" and worst.hp >= 100.0:
		s.emit("repaired", {"side": c.side, "key": doing, "name": CrewRules.fixer(s, c.side, doing)})
	for key: String in c.sys:
		if c.sys[key].out and c.sys[key].hp > 25.0:
			c.sys[key].out = false
			s.emit("fixed", {"side": c.side, "key": key, "name": CrewRules.fixer(s, c.side, key)})


# ---------- one step ----------

static func step(s: Sim, c: Ent) -> void:
	var gun := rate(c, "guns")
	c.sight = rate(c, "radar")
	c.cd -= Sim.DT * (gun - 1.0)
	if gun <= 0.0:
		c.cd = maxf(c.cd, 0.3)
	_close_guns(s, c)
	_repair_systems(s, c)
	if c.live: # Sim.frame() moves the ship
		c.order = {"t": "idle"}
		c.clear_path()
	else:
		var wheel := _autopilot(s, c)
		sail(c, wheel[0], wheel[1], Sim.DT)
	if s.t - c.hurt > 15.0:
		c.hp = minf(c.hp_max, c.hp + 3.0 * rate(c, "repair") * Sim.DT)
	if c.hand != null:
		HandRules.step_gun(s, c)
		return
	_deck_gun(s, c)


## Engine and rudder: a large ship starts, stops and turns slowly. gas: -0.3 to 1, rudder: -1 to 1.
static func sail(c: Ent, gas: float, rudder: float, dt: float) -> void:
	var top := c.spec.speed * rate(c, "engine")
	c.sp += clampf(gas * top - c.sp, -2.6 * dt, 2.2 * dt)
	c.rud += clampf(rudder - c.rud, -1.4 * dt, 1.4 * dt)
	var grip := clampf(absf(c.sp) / 6.0, 0.25, 1.0) * dt * (-1.0 if c.sp < -0.4 else 1.0)
	c.a += c.rud * 0.22 * grip
	GroundRules.move(c, c.sp, dt)


## Returns engine and rudder for the way of the ship.
static func _autopilot(s: Sim, c: Ent) -> PackedFloat64Array:
	var o := c.order
	if o.t == "attack":
		var e := s.ent(o.target)
		if e == null or s.shielded(e):
			c.order = {"t": "idle"}
			c.clear_path()
		elif c.dist_to(e) - e.r < c.spec.range * 0.8:
			c.clear_path()
		elif c.path.is_empty() or c.repath < s.t:
			GroundRules.route(s, c, e.x, e.z)
			c.repath = s.t + 4.0
	while not c.path.is_empty() and c.dist_xz(c.path[0].x, c.path[0].y) < (36.0 if c.path.size() > 1 else 20.0):
		c.path.remove_at(0)
	if c.path.is_empty():
		if o.t == "move" or o.t == "go":
			c.order = {"t": "idle"}
		return PackedFloat64Array([0.0, 0.0])
	var p := c.path[0]
	var off := Rules.turn_diff(c.a, atan2(p.y - c.z, p.x - c.x))
	var gas := clampf(1.15 - absf(off) * 0.75, 0.22, 1.0)
	if c.path.size() == 1:
		gas *= clampf(c.dist_xz(p.x, p.y) / 70.0, 0.25, 1.0)
	return PackedFloat64Array([gas, clampf(off * 3.0, -1.0, 1.0)])


static func _deck_gun(s: Sim, c: Ent) -> void:
	var attack: bool = c.order.t == "attack"
	var e := s.ent(c.order.target if attack else c.aim)
	if CrewRules.fire_rule(s, c.side) != "free":
		e = CrewRules.my_target(s, c)
	elif e == null or e.side == c.side or s.shielded(e) or c.dist_to(e) - e.r > c.spec.range or s.rnd() < 0.03 and not attack:
		e = Combat.find_target(s, c, c.spec.range)
	c.aim = e.id if e != null else 0
	if e == null:
		if not c.live:
			c.ta = Rules.turn_to(c.ta, c.a, Sim.DT)
		return
	var want := c.bearing(e)
	if not c.live:
		c.ta = Rules.turn_to(c.ta, want, 1.6 * Sim.DT)
	if c.cd <= 0.0 and absf(Rules.turn_diff(c.ta, want)) < 0.15:
		Combat.fire(s, c, e, s.numbers.gun if c.side == 1 else 1.0)


## Small guns that work alone against missiles and planes. Also the timers of the launcher and the decoys.
static func _close_guns(s: Sim, c: Ent) -> void:
	c.tube -= Sim.DT * rate(c, "guns")
	if c.flares < FLARES:
		c.flare_t += Sim.DT
		if c.flare_t > FLARE_LOAD:
			c.flares += 1
			c.flare_t = 0.0
	c.close_t -= Sim.DT
	var k := rate(c, "guns") * (1.5 if s.has_prize(c.side, "guns") else 1.0)
	if c.close_t > 0.0 or k <= 0.0:
		return
	c.close_t = 0.2
	var best: Ent = null
	var near := 125.0
	for m in s.missiles:
		if m.side != c.side and m.dist_to(c) < near:
			near = m.dist_to(c)
			best = m
	if best == null: # missiles always. Drones: only when the player allows it
		near = 110.0
		var rule := CrewRules.fire_rule(s, c.side)
		for u: Ent in s.foe_units(c.side):
			if rule == "hold" or rule == "target" and u.id != s.sides[c.side].crew.target:
				continue
			if u.flies and not u.deck and u.dist_to(c) < near:
				near = u.dist_to(c)
				best = u
	if best == null:
		return
	var time := 0.05 + near / 400.0
	var part := 1.0 if best.kind == "missile" else 0.35
	Combat.add_shot(s, c, best, time, 9.0 * k * (0.4 + s.rnd() * 1.2) * part)
	s.emit("shot", {"from": c.id, "to": best.id, "time": time, "kit": "", "big": false, "close": true})


# ---------- the bay ----------

## Takes a unit from the map into the ship. Returns false when the bay is full.
static func to_bay(s: Sim, u: Ent) -> bool:
	var c := s.carrier(u.side)
	if c.bay.size() >= Rules.BAY:
		return false
	s.leave(u)
	stow(c, u)
	CrewRules.unit_back(s, u)
	return true


static func stow(c: Ent, u: Ent) -> void:
	u.order = {"t": "idle"}
	u.next = []
	u.loop = []
	u.waits = false
	u.clear_path()
	u.led = false
	u.aboard = true
	u.live = false
	u.hand = null
	c.bay.append(u)


## A tank with robots is a type of its own here.
static func kind_of(u: Ent) -> String:
	return "robots" if u.kit == "robots" else u.type


static func launch(s: Sim, side: int, type: String) -> int:
	var c := s.carrier(side)
	var n := 0
	for u: Ent in c.bay.duplicate():
		if type != "" and kind_of(u) != type:
			continue
		send_out(c, u)
		n += 1
		if type != "":
			break
	return n


static func send_out(c: Ent, u: Ent) -> void:
	if c.bay.has(u):
		c.bay.erase(u)
		c.out.append(u)


## Repairs the units inside, and lets the next one out behind the ship.
static func step_bay(s: Sim, c: Ent) -> void:
	for u in c.bay:
		u.hp = minf(u.hp_max, u.hp + 9.0 * Sim.DT)
		IslandRules.refill(u)
	c.out_t -= Sim.DT
	if c.out.is_empty() or c.out_t > 0.0:
		return
	var first := 0
	while first < c.out.size() and not CrewRules.riders_in(s, c.out[first]):
		first += 1
	if first == c.out.size():
		return
	c.out_t = EXIT_GAP
	var u: Ent = c.out.pop_at(first)
	var side := -1 if c.out_side == 0 else -c.out_side # left and right by turns
	c.out_side = side
	var ca := cos(c.a)
	var sa := sin(c.a)
	var across := side * 9.0
	var at_x := c.x - ca * 50.0 - sa * across
	var at_z := c.z - sa * 50.0 + ca * across
	if u.type != "tank" and not s.nav.is_water(at_x, at_z):
		var free := s.nav.middle(s.nav.nearest_free(at_x, at_z))
		at_x = free.x
		at_z = free.y
	u.x = clampf(at_x, 3.0, Rules.MAP_W - 3.0)
	u.z = clampf(at_z, 3.0, Rules.MAP_H - 3.0)
	u.a = c.a + PI
	u.ta = u.a
	u.hurt = -99.0
	u.aboard = false
	u.snapshot()
	s.join(u)
	c.out_fan = (c.out_fan + 1) % 5
	var fan := 24.0 + c.out_fan * 9.0
	if u.type != "barge":
		var orders := u.next # the player gave them while the unit was still inside
		s.order([u], {"t": "go", "x": u.x - sa * side * fan - ca * 6.0, "z": u.z + ca * side * fan - sa * 6.0})
		u.next = orders
	s.emit("launch", {"id": u.id, "side": c.side})
