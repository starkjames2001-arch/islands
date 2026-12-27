class_name Combat
extends RefCounted
## Targets, shots and damage.

const CLOSING := 110.0 ## metres each second. No two things come together faster than this
const ROBOT_REACH := 22.0 ## gun towers cover the command building, so they see robots from further away


static func can_hit(gun: Ent, e: Ent) -> bool:
	return (gun.spec.hits & e.cls) != 0


## The best enemy in reach, measured from the edge of the enemy. from: look from this thing, not from the gun.
static func find_target(s: Sim, gun: Ent, reach: float, from: Ent = null) -> Ent:
	if gun.spec.hits == 0:
		return null
	# The last search found the nearest enemy far away. It cannot be here yet, so do not look.
	if gun.scan_version == s.version and gun.scan_near - (s.t - gun.scan_t) * CLOSING > reach + ROBOT_REACH:
		return null
	return _search(s, gun, reach, from if from != null else gun)


static func _search(s: Sim, gun: Ent, reach: float, at: Ent) -> Ent:
	var x := at.x
	var z := at.z
	var hits := gun.spec.hits
	var limit := reach + ROBOT_REACH
	var near := INF
	var best: Ent = null
	var score := 1e9
	for e: Ent in s.foe_units(gun.side):
		if (hits & e.cls) == 0 or e.deck or e.side == gun.side:
			continue
		var dx := e.x - x
		var dz := e.z - z
		var gap := sqrt(dx * dx + dz * dz) - e.r
		if gap < near:
			near = gap
		if gap >= limit:
			continue
		var type := e.type
		var extra := 0.0
		if type == "barge":
			extra = 6.0
		elif type == "scout":
			extra = 12.0
		elif type == "carrier":
			extra = 900.0 if s.shielded(e) else 8.0
		elif type == "robot" and gun.type == "tower":
			if gap - 25.0 < score:
				score = gap - 25.0
				best = e
			continue
		if gap < reach and gap + extra < score:
			score = gap + extra
			best = e
	if (hits & Ent.LAND) != 0:
		for e: Ent in s.foe_buildings(gun.side):
			if e.hp <= 0.0 or e.type == "house" and gun.lands(): # tanks do not stop for houses without an order
				continue
			var dx := e.x - x
			var dz := e.z - z
			var gap := sqrt(dx * dx + dz * dz) - e.r
			if gap < near:
				near = gap
			if gap >= reach:
				continue
			var value := gap if e.type == "tower" else gap + (16.0 if e.type != "house" else 60.0)
			if value < score:
				score = value
				best = e
	if gun.kit == "aa":
		for e in s.missiles:
			if e.side == gun.side:
				continue
			var gap := Rules.dist(x, z, e.x, e.z) - e.r
			near = minf(near, gap)
			if gap < reach and gap - 40.0 < score:
				score = gap - 40.0
				best = e
	gun.scan_t = s.t
	gun.scan_near = near
	gun.scan_version = s.version
	if best != null and s.shielded(best):
		return null
	return best


static func add_shot(s: Sim, from: Ent, e: Ent, time: float, dmg: float) -> void:
	s.shots.append({"at": s.t + time, "target": e.id, "dmg": dmg, "from": from.id, "side": from.side})


## Fires the gun of a unit or a building. k: extra damage.
static func fire(s: Sim, gun: Ent, e: Ent, k := 1.0) -> void:
	var d := gun.spec
	gun.cd = d.reload * (0.9 + s.rnd() * 0.2)
	var time := 0.15 + gun.dist_to(e) / 160.0
	add_shot(s, gun, e, time, k * d.dmg * d.vs.get(e.type, 1.0) * (0.85 + s.rnd() * 0.3))
	s.emit("shot", {"from": gun.id, "to": e.id, "time": time, "kit": gun.kit, "big": d.big_shot, "close": false})


## A shot by hand: a shell that flies to the place under the crosshair, and hits the first thing in its way.
static func fire_by_hand(s: Sim, u: Ent) -> void:
	var d := u.spec
	if u.cd > 0.0 or d.dmg <= 0.0 or d.hits == 0 or d.ammo > 0.0 and u.ammo < 1.0:
		return
	if u.type == "carrier" and CarrierRules.gun_rate(u) <= 0.0:
		return
	if u.type == "carrier" and AimRules.no_shot(s, u):
		return
	if d.ammo > 0.0:
		u.ammo -= 1.0
	u.cd = d.reload * (0.9 + s.rnd() * 0.2)
	AimRules.fire(s, u)


static func step_shots(s: Sim) -> void:
	for i in range(s.shots.size() - 1, -1, -1):
		var shot: Dictionary = s.shots[i]
		if shot.has("k"): # a shell by hand
			if AimRules.step(s, shot):
				s.shots.remove_at(i)
			continue
		if shot.at > s.t:
			continue
		s.shots.remove_at(i)
		var e := s.ent(shot.target)
		if e != null:
			hit(s, e, shot.dmg, shot.from)


## at: null, or the place where a shell by hand hits.
static func hit(s: Sim, e: Ent, dmg: float, from_id: int, at = null) -> void:
	if s.shielded(e):
		s.emit("shield", {"id": e.id})
		return
	if e.side == 0 and s.t - e.hurt > 12.0:
		s.emit("underfire", {"id": e.id})
	var from := s.ent(from_id)
	if e.squad != "":
		dmg *= s.squads.shield(e, from)
	if from != null and from.type == "striker":
		dmg *= s.carrier(from.side).ship.get("hit", 1.0)
	if from != null and CrewRules.no_pilot(s, from):
		dmg *= CrewRules.AUTOPILOT
	if e.type == "tank" and s.has_prize(e.side, "armour"):
		dmg *= 0.8
	dmg = SiteRules.cover(s, e, from, Traits.damage(s, e, from, dmg)) * IsleRoles.damage(s, e)
	var blow := dmg # without the plates
	if e.type == "carrier":
		dmg = RefitRules.armour(s, e, dmg)
		if e.side == 0:
			WarLog.hurt(s, from, dmg)
	if at != null or from != null and from.hand != null:
		s.emit("hit", {"id": e.id, "dead": e.hp <= dmg})
	if from != null and from.type == "carrier" and from.hand != null and e.kind != "missile" and s.sides[from.side].crew != null:
		s.sides[from.side].crew.target = e.id
	e.hp -= dmg
	e.hurt = s.t
	e.from_id = from_id
	if e.type == "carrier" and not TorpedoRules.hit_part(s, e, dmg, from, at) and s.rnd() < dmg / 110.0:
		_hurt_system(s, e, blow)
	if e.hp <= 0.0:
		kill(s, e)


## A hit on the carrier can also damage one of its systems.
static func _hurt_system(s: Sim, e: Ent, blow: float) -> void:
	var keys: Array = Rules.SYSTEMS.keys()
	var key: String = keys[floori(s.rnd() * keys.size())]
	TorpedoRules.hurt_part(s, e, key, 10.0 + s.rnd() * 25.0, blow)


static func kill(s: Sim, e: Ent) -> void:
	e.hp = 0.0
	s.by_id.erase(e.id)
	if e.kind == "missile":
		s.missiles.erase(e)
		s.emit("burst", {"id": e.id, "x": e.x, "z": e.z, "alt": e.alt, "side": e.side})
		return
	if e.kind == "unit" and e.type != "robot":
		CrewRules.unit_lost(s, e, e)
	if e.slung != null:
		CrewRules.unit_lost(s, e.slung, e)
		s.sides[e.side].lost += 1
		e.slung = null
	if e.side < 2 and s.carrier(e.side).busy == e.id:
		s.carrier(e.side).busy = 0
	var big := e.kind == "building" or e.type == "carrier"
	s.emit("dead", {"id": e.id, "x": e.x, "z": e.z, "alt": e.alt, "unit": e.type, "side": e.side, "big": big})
	if e.side == 1:
		SalvageRules.sunk(s, e)
	if e.kind == "building":
		s.buildings.erase(e)
		var at := s.island(e.island)
		at.buildings.erase(e)
		SiteRules.count_pads(at)
		return
	s.leave(e)
	if e.type == "barge":
		SupplyRules.boat_lost(s, e)
	elif e.type != "robot":
		s.sides[e.side].lost += 1
	if e.type == "carrier":
		s.over = {"win": e.side == 1, "t": s.t}
		s.emit("over", {"win": e.side == 1})
