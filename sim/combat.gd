class_name Combat
extends RefCounted
## Targets, shots and damage.

const CLOSING := 110.0 ## metres each second. No two things come together faster than this
const ROBOT_REACH := 22.0 ## gun towers cover the command building, so they see robots from further away

const LOOK := 0.5 ## seconds between two looks for hills
const NEAR := 5.0 ## the ground next to the gun does not stop a shot
const PART := 4.0 ## metres between two places of the line that are checked
const BARREL := {"tower": 10.7, "trench": 2.2, "carrier": 15.0} ## height of the gun over the ground. Tanks and boats: 2.8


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
	var dmg: float = k * d.dmg * d.vs.get(e.type, 1.0) * (0.85 + s.rnd() * 0.3)
	if can_dodge(gun, e):
		fire_ahead(s, gun, e, dmg)
		return
	add_shot(s, gun, e, time, dmg)
	s.emit("shot", {"from": gun.id, "to": e.id, "time": time, "kit": gun.kit, "big": d.big_shot, "close": false})


# ---------- shots at a unit that the player drives ----------

## Good driving helps a tank or a boat of the player. Aircraft and the carrier are always hit, and bombs always fall near enough.
static func can_dodge(gun: Ent, e: Ent) -> bool:
	return e.hand != null and not e.flies and e.type != "carrier" and gun.kit != "bomb"


## The gun aims at the place where the target will be with the speed of now, and guesses how much of its turn will go on.
## So an endless circle helps less than turns to both sides. The shell needs time, and it does not follow the target.
static func fire_ahead(s: Sim, gun: Ent, e: Ent, dmg: float) -> void:
	var speed := e.sp if e.live else e.v
	var turn := e.rud * s.rnd() if e.live else 0.0
	var x := e.x
	var z := e.z
	var time := 0.0
	for i in 3:
		time = ceilf((0.15 + gun.dist_xz(x, z) / Rules.AIMED_SHELL) / Sim.DT) * Sim.DT
		x = e.x + cos(e.a + turn * time / 2.0) * speed * time
		z = e.z + sin(e.a + turn * time / 2.0) * speed * time
	var y := AimRules.surface(s, x, z)
	s.shots.append({"at": s.t + time, "target": e.id, "dmg": dmg, "from": gun.id, "side": gun.side, "x": x, "y": y, "z": z, "kit": gun.kit, "big": gun.spec.big_shot})
	s.emit("shot", {"from": gun.id, "to": e.id, "x": x, "y": y + 1.5, "z": z, "time": time, "kit": gun.kit, "big": gun.spec.big_shot, "close": false, "aimed": true})


## The end of such a shell. e: null, or its target.
static func _land(s: Sim, shot: Dictionary, e: Ent) -> void:
	var there := e != null and is_there(e, shot.x, shot.z)
	s.emit("impact", {"x": shot.x, "y": shot.y, "z": shot.z, "side": shot.side, "kit": shot.kit, "big": shot.big, "id": e.id if there else 0, "hits": 1 if there else 0, "aimed": true})
	if there:
		hit(s, e, shot.dmg, shot.from)


## Is this place on the hull?
static func is_there(e: Ent, x: float, z: float) -> bool:
	var box: AABB = AimRules.SHAPES[e.type][0]
	var p := AimRules._local(Vector3(x, 0.0, z), Vector3(e.x, 0.0, e.z), e.a)
	var off := Vector2(p.x, p.z).distance_to(Vector2(clampf(p.x, box.position.x, box.end.x), clampf(p.z, box.position.z, box.end.z)))
	return off <= Rules.AIMED_ROOM


# ---------- hills ----------

## Can the gun hit this target from here, or is a hill in the way? It looks once in a second, and more often while a hill hides the target.
## Only guns on the ground and on ships. Bombs, missiles and aircraft come from above, and nobody hides in the air.
static func sees(s: Sim, gun: Ent, e: Ent) -> bool:
	if gun.flies or e.flies or e.kind == "missile":
		return true
	if gun.sight_id == e.id and s.t < gun.sight_t:
		return gun.sight_ok
	gun.sight_id = e.id
	gun.sight_ok = is_open(s, gun, e, gun.x, gun.z)
	gun.sight_t = s.t + (LOOK * 2.0 if gun.sight_ok else LOOK)
	return gun.sight_ok


## The same from any place. The line goes from the barrel to the top of the target, with the small arc of a shell.
static func is_open(s: Sim, gun: Ent, e: Ent, x: float, z: float) -> bool:
	var a := Vector2(x, z)
	var b := Vector2(e.x, e.z)
	var way := a.distance_to(b)
	var box: AABB = AimRules.SHAPES[e.type][0]
	var end := way - minf(box.size.x / 2.0, 6.0)
	if end <= NEAR:
		return true
	var fish := gun.kit == "torpedo"
	var ya: float = 0.3 if fish else AimRules.surface(s, x, z) + float(BARREL.get(gun.type, 2.8))
	var yb: float = 0.3 if fish else AimRules.place(s, e).y + box.end.y - 0.5
	var arc := 0.0 if fish else way * 0.12
	var u := (b - a) / way
	for one in s.islands:
		var v := Vector2(one.x, one.z) - a
		var mid := v.dot(u)
		var off := absf(v.cross(u))
		if off >= one.reach or mid < -one.reach or mid > way + one.reach:
			continue
		var half := sqrt(one.reach * one.reach - off * off)
		var ground := IslandHeight.of(one)
		var d := maxf(NEAR, mid - half)
		var last := minf(end, mid + half)
		while d < last:
			var k := d / way
			var p := a + u * d
			if ground.height(p.x, p.y) > lerpf(ya, yb, k) + arc * k * (1.0 - k):
				return false
			d += PART
	return true


## The same target. But when a hill hides it, the nearest one that the gun can hit, if there is one.
static func or_open(s: Sim, gun: Ent, e: Ent, reach: float) -> Ent:
	if e == null or gun.dist_to(e) - e.r > reach or sees(s, gun, e) or s.t < gun.look_t:
		return e
	gun.look_t = s.t + LOOK
	var list := []
	for all: Array in [s.foe_units(gun.side), s.foe_buildings(gun.side)]:
		for o: Ent in all:
			if o == e or not can_hit(gun, o) or o.deck or o.side == gun.side or o.hp <= 0.0 or o.type == "house":
				continue
			var gap := gun.dist_to(o) - o.r
			if gap < reach and not s.shielded(o):
				list.append([gap, o.id, o])
	list.sort()
	for row: Array in list.slice(0, 4):
		if sees(s, gun, row[2]):
			return row[2]
	return e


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
		if shot.has("x"):
			_land(s, shot, e)
		elif e != null and not TorpedoRules.in_smoke(s, e):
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
	if e.kind == "unit" and e.type != "carrier" and e.spec.air > 0.0:
		dmg *= s.carrier(e.side).ship.get("skin", 1.0)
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
	TorpedoRules.hurt_part(s, e, TorpedoRules.lucky_part(s, e, key), 10.0 + s.rnd() * 25.0, blow)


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
