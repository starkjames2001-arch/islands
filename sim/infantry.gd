class_name InfantryRules
extends RefCounted
## Soldiers: one unit is a team of six people with a rubber boat. They cross the water in it, leave it on the beach and fight on foot.
## They take islands like tanks do. On land they look for cover: a trench, a rock, a building. docs/SOLDIERS.md tells the numbers.

const TEAM := 6
const EACH := 15.0 ## hp of one person. The team has TEAM * EACH
const SEEK := 18.0 ## metres that they run for cover while the enemy stays in reach
const LOOK := 4.0 ## seconds between two looks for better cover
const DOWN := 1.5 ## seconds without a step: then they kneel or lie
const NEAR := 3.5 ## this near to a rock or a building they are behind it
const SHADE := 0.3 ## how much a thing must stand towards the enemy to help: 1 = exactly, 0 = beside
const BEHIND: Array[float] = [0.0, 0.6, -0.6, 1.1, -1.1] ## places around a thing, away from the enemy
const LEAST_REACH := 20.0 ## weapons with a shorter reach have no use for cover

# what is left of the damage
const BOAT := 1.3
const OPEN := 0.75 ## they lie on open ground
const ROCK := 0.5
const TRENCH := 0.35
const LEADER := 0.8 ## with a soldier of your crew as leader
const PLANE := 0.85 ## in any cover, against a plane


## People that are still alive.
static func people(u: Ent) -> int:
	return ceili(u.hp / EACH)


## A medic helps the people who are left. New people come only near the ship.
static func most(u: Ent) -> float:
	return u.hp_max if u.type != "soldiers" else minf(u.hp_max, people(u) * EACH)


static func step(s: Sim, u: Ent) -> void:
	var land := s.island_at(u.x, u.z) != null
	if land and not u.ashore:
		u.beach = [u.x, u.z, u.a]
	elif not land:
		u.beach = null
	u.ashore = land
	u.still = 0.0 if u.v > 0.5 or not land else u.still + Sim.DT
	u.dug = u.still > DOWN


## What is left of the damage. A trench takes a part of it, like for a tank.
static func cover(s: Sim, u: Ent, from: Ent, dmg: float) -> float:
	if CrewRules.leads(s, u):
		dmg *= LEADER
	var at := s.island_at(u.x, u.z)
	if at == null:
		return dmg * BOAT
	if not u.dug:
		return dmg
	if from != null and from.flies:
		return dmg * PLANE
	if from != null:
		var b := SiteRules.trench_at(at, u.x, u.z)
		if b != null and b.side == u.side:
			SiteRules.wear(s, b, from, dmg)
			return dmg * TRENCH
	return dmg * (ROCK if from != null and _behind_thing(at, u, from) else OPEN)


## A rock helps only when it stands on the side of the enemy. So an attack from the side is stronger.
static func _behind_thing(at: Island, u: Ent, from: Ent) -> bool:
	var to := Vector2.from_angle(u.bearing(from))
	for thing in _things(at):
		var way := Vector2(thing.x - u.x, thing.y - u.z)
		if way.length() < thing.z + u.r + NEAR and way.normalized().dot(to) > SHADE:
			return true
	return false


## Rocks and buildings: x, z, radius.
static func _things(at: Island) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in range(1, at.solid.size()):
		out.append(Vector3(at.solid[i].x, at.solid[i].z, at.solid[i].r))
	for b in at.buildings:
		if b.type != "trench":
			out.append(Vector3(b.x, b.z, b.r))
	return out


## The enemy is in reach: run to cover and fire from there. Returns false when they must go on like a tank.
static func fight(s: Sim, u: Ent, e: Ent) -> bool:
	var at := s.island_at(u.x, u.z)
	if at == null or u.spec.range < LEAST_REACH:
		return false
	if s.t >= u.den_t:
		u.den_t = s.t + LOOK
		u.den = _best_cover(s, at, u, e)
	u.clear_path()
	if u.den == Vector2.INF or u.dist_xz(u.den.x, u.den.y) < 1.5:
		return true
	GroundRules._drive(s, u, u.den.x, u.den.y)
	return true


## The nearest trench or thing to hide behind, from where the weapon still reaches the enemy and no hill is in the way.
static func _best_cover(s: Sim, at: Island, u: Ent, e: Ent) -> Vector2:
	var best := Vector2.INF
	var score := SEEK
	for b in at.buildings:
		if b.type != "trench" or b.side != u.side or b.prog < 1.0:
			continue
		var along := clampf((u.z - b.z) * cos(b.a) - (u.x - b.x) * sin(b.a), -SiteRules.LONG + 3.0, SiteRules.LONG - 3.0)
		var p := Vector2(b.x - sin(b.a) * along, b.z + cos(b.a) * along)
		var far := u.dist_xz(p.x, p.y) - 6.0 # a trench is better than a rock
		if far < score and _reaches(u, e, p) and Combat.is_open(s, u, e, p.x, p.y):
			score = far
			best = p
	for thing in _things(at):
		if thing.x == e.x and thing.y == e.z or u.dist_xz(thing.x, thing.y) > SEEK + thing.z + 5.0:
			continue
		var away := atan2(thing.y - e.z, thing.x - e.x)
		for turn: float in BEHIND:
			var p := Vector2(thing.x, thing.y) + Vector2.from_angle(away + turn) * (thing.z + u.r + 1.0)
			var far := u.dist_xz(p.x, p.y)
			if far < score and _reaches(u, e, p) and at.depth(p.x, p.y) > 2.0 and _free(at, p, thing) and Combat.is_open(s, u, e, p.x, p.y):
				score = far
				best = p
	return best


## No other rock or building stands there.
static func _free(at: Island, p: Vector2, but: Vector3) -> bool:
	for thing in _things(at):
		if thing != but and p.distance_to(Vector2(thing.x, thing.y)) < thing.z + 2.0:
			return false
	return true


static func _reaches(u: Ent, e: Ent, p: Vector2) -> bool:
	return e.dist_xz(p.x, p.y) - e.r < u.spec.range * 0.96
