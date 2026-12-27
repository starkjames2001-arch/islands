class_name CarrierRules
extends RefCounted
## The carrier: its systems, engine, guns, and the bay with the units inside it.

const FLARES := 3
const FLARE_LOAD := 35.0
const EXIT_GAP := 0.7 ## seconds between two units that leave the bay
const DOOR_TIME := 1.2 ## seconds until a side door is open
const DOOR_OUT := 26.0 ## a unit that leaves by a side door is free at this distance from the middle of the ship
const DOOR_IN := 9.5 ## a unit that comes in is inside here
const RAMP_SPEED := 12.0
const DOCK_REACH := 40.0 ## a unit this near can drive into the carrier
const NO_GUN := "The ship has no deck gun. Build one at the place Deck gun, on the bow."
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
	var value: float = POWER_RATE[key][c.sys[key].power] * works(c, key) * c.hands.get(key, 1.0) * c.ship.get(key, 1.0)
	if key == "engine":
		return maxf(0.15, value)
	if key == "radar":
		return maxf(90.0, value)
	return value


## How fast the deck gun loads. 1 = normal.
static func gun_rate(c: Ent) -> float:
	return rate(c, "guns") * c.ship.get("gun", 1.0)


## How many units travel inside the ship.
static func bay_size(s: Sim, side: int) -> int:
	var r := s.sides[side].refit
	return Rules.BAY if r == null else r.bay


## The system that gives one unit of power to another when all is in use: first a broken one, it does nothing with it. Then the one that has most.
static func giver(c: Ent, key: String, power: Dictionary) -> String:
	var best := ""
	for name: String in c.sys:
		if name == key or power[name] <= 0:
			continue
		if best == "" or c.sys[name].out and not c.sys[best].out or c.sys[name].out == c.sys[best].out and power[name] > power[best]:
			best = name
	return best


## {system: power} as it would be when the player gives `want` units to a system. The screen Power shows it before the click.
static func power_after(c: Ent, key: String, want: int) -> Dictionary:
	var out := {}
	var used := 0
	for name: String in c.sys:
		out[name] = int(c.sys[name].power)
		used += out[name]
	while out[key] < clampi(want, 0, 4):
		if used >= c.power_max:
			var from := giver(c, key, out)
			if from == "":
				break
			out[from] -= 1
			used -= 1
		out[key] += 1
		used += 1
	out[key] = mini(out[key], maxi(0, want))
	return out


static func set_power(c: Ent, key: String, by: int) -> bool:
	if not c.sys.has(key):
		return false
	var part: Dictionary = c.sys[key]
	if by > 0 and part.power >= 4 or by <= 0 and part.power <= 0:
		return false
	var now: int = part.power
	var after := power_after(c, key, now + (1 if by > 0 else -1))
	if after[key] == now:
		return false
	for name: String in after:
		c.sys[name].power = after[name]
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
	var gun := gun_rate(c)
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
		elif c.dist_to(e) - e.r < c.spec.range * 0.8 and Combat.sees(s, c, e):
			c.clear_path()
		elif c.path.is_empty() or c.repath < s.t:
			var to := Vector2(e.x, e.z)
			if c.dist_to(e) - e.r < c.spec.range and not Combat.sees(s, c, e): # a hill is in the way: around it
				to = GroundRules.view_place(s, c, e)
				if to == Vector2.INF:
					s.say(c.side, "", "A hill hides the target from the deck gun.", c)
					c.order = {"t": "idle"}
					return PackedFloat64Array([0.0, 0.0])
			GroundRules.route(s, c, to.x, to.y)
			c.repath = s.t + 4.0
	while not c.path.is_empty() and c.dist_xz(c.path[0].x, c.path[0].y) < (36.0 if c.path.size() > 1 else 20.0):
		c.path.remove_at(0)
	if c.path.is_empty():
		if (o.t == "move" or o.t == "go") and not o.has("swim"):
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
	if not attack and CrewRules.fire_rule(s, c.side) == "free":
		e = Combat.or_open(s, c, e, c.spec.range)
	c.aim = e.id if e != null else 0
	if e == null or c.spec.hits == 0:
		if not c.live:
			c.ta = Rules.turn_to(c.ta, c.a, Sim.DT)
		return
	var want := c.bearing(e)
	if not c.live:
		c.ta = Rules.turn_to(c.ta, want, 1.6 * Sim.DT)
	if c.cd <= 0.0 and absf(Rules.turn_diff(c.ta, want)) < 0.15 and Combat.sees(s, c, e):
		Combat.fire(s, c, e, s.numbers.gun if c.side == 1 else 1.0)


## Small guns that work alone against missiles and planes. Also the timers of the launcher and the decoys.
static func _close_guns(s: Sim, c: Ent) -> void:
	c.tube -= Sim.DT * rate(c, "guns") * minf(1.0, RefitRules.has(s, c.side, "launcher"))
	if c.flares < FLARES:
		c.flare_t += Sim.DT
		if c.flare_t > FLARE_LOAD:
			c.flares += 1
			c.flare_t = 0.0
	c.close_t -= Sim.DT
	var k: float = rate(c, "guns") * c.ship.get("flak", 1.0) * (1.5 if s.has_prize(c.side, "guns") else 1.0)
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
	if c.bay.size() >= bay_size(s, u.side):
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
	u.ride = 0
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


# ---------- the side doors ----------

## A door: x along the ship, y = -1 left or 1 right. i: 0 to 3
static func door(c: Ent, i: int) -> Vector2:
	return Vector2(Rules.deck(c.side).doors[i % 2], -1.0 if i < 2 else 1.0)


## The door for the next unit: left and right by turns, but only one with water in front of it. -1: land is on both sides.
static func _pick_door(s: Sim, c: Ent) -> int:
	c.out_fan = (c.out_fan + 1) % 4
	for k in 4:
		var i: int = [0, 2, 1, 3][(c.out_fan + k) % 4]
		var at := door(c, i)
		var free := true
		for z: float in [16.0, DOOR_OUT, DOOR_OUT + 8.0]:
			var p := FlightRules.from_deck(c, at.x, at.y * z)
			free = free and s.nav.is_water(p[0], p[1])
		if free:
			return i
	return -1


## The first unit that does not wait for its soldiers. -1: all of them wait.
static func _ready_out(s: Sim, c: Ent) -> int:
	for i in c.out.size():
		if CrewRules.riders_in(s, c.out[i]):
			return i
	return -1


## Lets the next unit out over the ramp of a side door.
static func _step_doors(s: Sim, c: Ent) -> void:
	if c.out.is_empty():
		return
	if c.gate < 0:
		var first := _ready_out(s, c)
		if first < 0:
			return
		c.out.push_front(c.out.pop_at(first))
		c.gate = _pick_door(s, c)
		if c.gate < 0:
			c.out_t = EXIT_GAP
			_leave_at_land(s, c, c.out.pop_front())
			return
		if c.doors[c.gate] < s.t:
			c.out_t = maxf(c.out_t, DOOR_TIME)
	c.doors[c.gate] = s.t + 2.0
	if c.out_t > 0.0:
		return
	c.out_t = EXIT_GAP
	var u: Ent = c.out.pop_front()
	var at := door(c, c.gate)
	u.ride = c.gate + 1
	c.gate = -1
	var p := FlightRules.from_deck(c, at.x, at.y * DOOR_IN)
	_come_out(s, c, u, p[0], p[1], c.a + at.y * PI / 2.0)
	FlightRules.join_ship(c, u)
	u.sp = 3.0


static func _come_out(s: Sim, c: Ent, u: Ent, x: float, z: float, a: float) -> void:
	u.x = clampf(x, 3.0, Rules.MAP_W - 3.0)
	u.z = clampf(z, 3.0, Rules.MAP_H - 3.0)
	u.a = a
	u.ta = a
	u.hurt = -99.0
	u.aboard = false
	u.snapshot()
	s.join(u)
	s.emit("launch", {"id": u.id, "side": c.side})


## Land on both sides: the unit starts on the nearest water.
static func _leave_at_land(s: Sim, c: Ent, u: Ent) -> void:
	var p := FlightRules.from_deck(c, -58.0, 0.0)
	if not u.lands() and not s.nav.is_water(p[0], p[1]):
		var free := s.nav.middle(s.nav.nearest_free(p[0], p[1]))
		p = PackedFloat64Array([free.x, free.y])
	_come_out(s, c, u, p[0], p[1], c.a + PI)
	u.stand_down()


## Starts the way into the ship.
static func come_in(s: Sim, c: Ent, u: Ent) -> void:
	FlightRules.join_ship(c, u)
	var doors: Array = Rules.deck(c.side).doors
	var near := 0 if absf(u.lx - doors[0]) < absf(u.lx - doors[1]) else 1
	u.ride = -1 - near - (0 if u.lz < 0.0 else 2)
	u.live = false
	u.clear_path()
	step_ride(s, c, u)


## Over the ramp. The unit moves with the ship.
static func step_ride(s: Sim, c: Ent, u: Ent) -> void:
	var i := absi(u.ride) - 1
	var at := door(c, i)
	var out := u.lz * at.y # metres from the middle of the ship to this side
	if u.live:
		u.a = c.a + u.la
	if u.ride < 0 and u.order.t != "board": # a new order: turn back
		u.ride = -u.ride
	if u.ride > 0 or out < DOOR_OUT:
		c.doors[i] = maxf(c.doors[i], s.t + 1.5)
	var goal := Vector2(at.x, at.y * (DOOR_OUT + 2.0))
	if u.ride < 0 and absf(u.lx - at.x) < 1.0:
		goal.y = 0.0
	var way := goal - Vector2(u.lx, u.lz)
	u.sp = move_toward(u.sp, RAMP_SPEED, 12.0 * Sim.DT)
	u.v = u.sp
	var by := way.limit_length(u.sp * Sim.DT)
	u.lx += by.x
	u.lz += by.y
	u.la = Rules.turn_to(u.la, way.angle(), 4.0 * Sim.DT)
	var p := FlightRules.from_deck(c, u.lx, u.lz)
	u.x = p[0]
	u.z = p[1]
	u.a = c.a + u.la
	u.ta = u.a
	out = u.lz * at.y
	if u.ride > 0 and out >= DOOR_OUT:
		_set_free(s, c, u, i)
	elif u.ride < 0 and out <= DOOR_IN:
		if to_bay(s, u):
			s.emit("aboard", {"side": u.side, "unit": u.type})
		else:
			s.say(u.side, "", "The carrier is full.", c, "warn")
			u.stand_down()
			u.ride = i + 1


## The unit is on the water: it goes a little away, so that the next one has room.
static func _set_free(s: Sim, c: Ent, u: Ent, i: int) -> void:
	u.ride = 0
	u.live = false
	if u.order.t != "idle":
		return
	var at := door(c, i)
	var fan := DOOR_OUT + 8.0 + (u.id % 5) * 8.0
	var p := FlightRules.from_deck(c, at.x - 6.0 + (u.id % 3) * 6.0, at.y * fan)
	if u.type != "barge":
		var orders := u.next # the player gave them while the unit was still inside
		s.order([u], {"t": "go", "x": p[0], "z": p[1]})
		u.next = orders


## Repairs the units inside, and lets the next one out behind the ship.
static func step_bay(s: Sim, c: Ent) -> void:
	for u in c.bay:
		u.hp = minf(u.hp_max, u.hp + 9.0 * Sim.DT)
		IslandRules.refill(u)
	c.out_t -= Sim.DT
	if not Rules.deck(c.side).doors.is_empty():
		_step_doors(s, c)
		return
	if c.out.is_empty() or c.out_t > 0.0:
		return
	var first := _ready_out(s, c)
	if first < 0:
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
	if not u.lands() and not s.nav.is_water(at_x, at_z):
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
