class_name IslandRules
extends RefCounted
## Who holds an island: the command building, the robots that take it, and the prizes.

const ROBOTS := 4.0 ## in one tank
const HOLD := 9.0 ## seconds that all 4 need inside the command building
const DOOR := 7.4 ## this near, a robot is inside
const AUTO := 42.0 ## a tank this near to the command building opens alone
const FAR := 110.0 ## by hand it can open from further away


# ---------- what the player knows ----------

## The guns that the player knows on this island: {tower, flak}.
static func defences(one: Island) -> Dictionary:
	var n := {"tower": 0, "flak": 0}
	for b in one.buildings:
		if b.known and n.has(b.type) and b.side != 0:
			n[b.type] += 1
	return n


## 0 to 3 shields for the map.
static func strength(one: Island) -> int:
	if one.known == null:
		return one.level
	if one.known == 0:
		return 0
	var n := defences(one)
	if n.flak > 1 or n.flak > 0 and n.tower > 2:
		return 3
	return 2 if n.flak > 0 or n.tower > 1 else 1


## "2 gun towers, 1 anti-air gun" or "No guns".
static func words(one: Island) -> String:
	var n := defences(one)
	var out := PackedStringArray()
	if n.tower > 0:
		out.append("%d gun tower%s" % [n.tower, "s" if n.tower > 1 else ""])
	if n.flak > 0:
		out.append("%d anti-air gun%s" % [n.flak, "s" if n.flak > 1 else ""])
	return ", ".join(out) if out.size() > 0 else "No guns"


# ---------- robots ----------

## A tank gets a new robot each 5 seconds, in the carrier or at an own island.
static func refill(u: Ent) -> void:
	if u.kit == "robots" and u.bots < ROBOTS:
		u.bots = minf(ROBOTS, u.bots + Sim.DT / 5.0)


## The enemy island under this tank, when the command building is near.
static func _foe_island(s: Sim, u: Ent, far: float) -> Island:
	for one in s.islands:
		if one.dist_to(u) < one.r * 1.2 and one.depth(u.x, u.z) > 3.0:
			return one if one.owner != u.side and one.dist_to(u) < far else null
	return null


## The robots leave the tank and walk to the command building.
static func release(s: Sim, u: Ent, far := FAR) -> String:
	if u.kit != "robots":
		return "This tank has no robots."
	if u.bots < 1.0:
		return "No robots left. Go back to the carrier for new ones."
	var at := _foe_island(s, u, far)
	if at == null:
		return "Drive to an island that is not yours first."
	var n := floori(u.bots)
	u.bots = 0.0
	for i in n:
		var angle := u.a + PI + (i - (n - 1) / 2.0) * 0.5
		var bot := s.add_unit("robot", u.side, u.x + cos(angle) * 4.5, u.z + sin(angle) * 4.5, angle)
		bot.isle = at.id
	for b in at.buildings: # the gun towers see them
		if b.side != u.side:
			b.aim = 0
	s.emit("robots", {"id": u.id, "side": u.side, "island": at.id})
	if u.order.t == "take": # its work is done
		u.clear_path()
		u.stand_down()
	return ""


static func step_robot_tank(s: Sim, u: Ent) -> void:
	if u.bots < ROBOTS and _can_refill(s, u):
		refill(u)
	if u.bots < 1.0:
		return
	var far := AUTO
	var kind: String = u.order.t
	if u.hand != null:
		if not u.hand.get("fire", false):
			return
		far = FAR
	elif kind == "board":
		return
	elif u.squad != "":
		var at := _foe_island(s, u, FAR) # in a squad, the tank waits until the gun towers are gone
		if at == null or _has_tower(at, u.side, 0.0):
			return
		far = FAR
	elif kind == "go" or kind == "hold":
		return
	if _foe_island(s, u, far) != null:
		release(s, u, far)


static func _can_refill(s: Sim, u: Ent) -> bool:
	if u.dist_to(s.carrier(u.side)) < 70.0:
		return true
	for one in s.islands:
		if one.owner == u.side and one.dist_to(u) < one.r:
			return true
	return false


static func step_robot(s: Sim, u: Ent) -> void:
	var at := s.island(u.isle)
	if at.owner == u.side: # the work is done: they stay in the building
		s.leave(u)
		return
	u.inside = at.dist_to(u) < DOOR
	if u.inside:
		return
	u.a = atan2(at.z - u.z, at.x - u.x)
	u.ta = u.a
	u.v = u.spec.speed * (1.4 if s.has_prize(u.side, "robots") else 1.0)
	u.v *= SiteRules.crossing(at, u.side, u.x, u.z)
	u.x += cos(u.a) * u.v * Sim.DT
	u.z += sin(u.a) * u.v * Sim.DT
	for b in at.buildings:
		if b.type != "trench":
			_around(u, b.x, b.z, b.r)
	for i in range(1, at.solid.size()):
		_around(u, at.solid[i].x, at.solid[i].z, at.solid[i].r)


static func _around(u: Ent, x: float, z: float, r: float) -> void:
	var dx := u.x - x
	var dz := u.z - z
	var gap := r + u.r
	var q := dx * dx + dz * dz
	if q >= gap * gap:
		return
	var d := maxf(sqrt(q), 0.1)
	var way := -1.0 if cos(u.a) * -dz + sin(u.a) * dx < 0.0 else 1.0
	u.x += (dx - dz * way) / d * (gap - d)
	u.z += (dz + dx * way) / d * (gap - d)


## Does a computer commander need one more tank with robots?
static func wants_robots(s: Sim, side: int) -> bool:
	if not s.brains.any(func(b: Brain) -> bool: return b.side == side):
		return false
	var c := s.carrier(side)
	var tanks := 0
	var robots := 0
	for list: Array in [s.own_units[side], c.bay, c.out]:
		for u: Ent in list:
			if u.type == "tank":
				tanks += 1
				robots += 1 if u.kit == "robots" else 0
	for item: Dictionary in c.queue:
		robots += 1 if item.kit == "robots" else 0
	for b: Ent in s.own_buildings(side):
		for item: Dictionary in b.queue:
			robots += 1 if item.kit == "robots" else 0
	return tanks >= 3 and robots < 1 + floori(tanks / 8.0)


# ---------- who takes the island? ----------
# Robots work also when gun towers are left. Tanks must destroy the towers first, and they are slower.

static func step(s: Sim) -> void:
	# count all tanks and robots one time, not one time for each island
	var tanks := {}
	var robots := {}
	for u in s.units:
		if u.type == "robot":
			if u.inside:
				_add(robots, s.island(u.isle), u.side)
		elif u.type == "tank":
			var at := s.island_at(u.x, u.z)
			if at != null:
				_add(tanks, at, u.side)
	for one in s.islands:
		if one.owner >= 0:
			var pump := s.has_pump(one)
			IsleRoles.step(s, one, pump)
			if pump and one.job_t <= 0.0:
				one.stock = minf(SupplyRules.STORE, one.stock + SupplyRules.PUMP[one.res] * IsleRoles.GOODS[one.job] / 60.0 * Sim.DT)
			SiteRules.step(one)
			if pump and one.job == "port" and one.job_t <= 0.0:
				SupplyRules.step_port(s, one)
			elif pump or one.folk >= 1.0:
				SupplyRules.step_dock(s, one)
		_capture(s, one, tanks.get(one, [0, 0]), robots.get(one, [0, 0]))


static func _add(sums: Dictionary, one: Island, side: int) -> void:
	if not sums.has(one):
		sums[one] = [0, 0]
	sums[one][side] += 1


## The only side that is here, or -1.
static func _only_side(n: Array) -> int:
	if n[0] > 0 and n[1] == 0:
		return 0
	return 1 if n[1] > 0 and n[0] == 0 else -1


## Is a finished gun tower here that is not of this side? Silent ones stop nobody.
static func _has_tower(one: Island, side: int, prog := 1.0) -> bool:
	for b in one.buildings:
		if b.side != side and b.type == "tower" and b.prog >= prog and not one.silent.has(b.id):
			return true
	return false


static func _capture(s: Sim, one: Island, tanks: Array, robots: Array) -> void:
	var taker := _only_side(tanks)
	var bots := _only_side(robots)
	var guarded := taker >= 0 and _has_tower(one, taker)
	one.contest = taker >= 0 and taker != one.owner and guarded and bots < 0
	if guarded or taker == one.owner:
		taker = -1
	var speed := 0.0
	if taker >= 0 and (bots < 0 or bots == taker):
		speed = (0.5 + 0.5 * mini(tanks[taker], 3)) / 40.0 # 1 tank: 40 s, 2: 27 s, 3 or more: 20 s
	else:
		taker = -1
	if bots >= 0 and bots != one.owner:
		taker = bots
		speed += robots[bots] / ROBOTS / HOLD * (1.4 if s.has_prize(bots, "robots") else 1.0)
	if taker < 0:
		if one.cap > 0.0:
			one.cap = maxf(0.0, one.cap - Sim.DT / 6.0)
		return
	if one.cap_side != taker:
		one.cap_side = taker
		one.cap = 0.0
	one.cap += speed * IsleRoles.capture_speed(s, one) * Sim.DT
	if one.cap >= 1.0:
		_change_owner(s, one, taker)


static func _change_owner(s: Sim, one: Island, side: int) -> void:
	var old := one.owner
	var guns := 0
	one.owner = side
	one.taken = s.t
	one.cap = 0.0
	one.cap_side = -1
	for b: Ent in one.buildings.duplicate():
		if b.side != side and b.prog >= 1.0 and b.spec.dmg > 0.0:
			guns += 1
		b.side = side
		b.queue = []
		b.rally = null
		b.aim = 0
		if side == 0:
			b.known = true
		if b.prog < 1.0:
			Combat.kill(s, b)
	if one.known != null and (side == 0 or old == 0):
		one.known = side
	IsleRoles.taken(s, one, old, side)
	s.version += 1
	if side == 0:
		SalvageRules.island_taken(s, one)
	s.emit("capture", {"island": one.id, "side": side, "old": old, "guns": guns})
	if not one.prize.is_empty() and not s.sides[side].prizes.has(one.prize.key):
		s.sides[side].prizes[one.prize.key] = true
		s.emit("prize", {"island": one.id, "side": side})
