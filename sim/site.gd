class_name SiteRules
extends RefCounted
## Where a building may stand, and what trenches and houses do.
## The player picks any open place on an own island. The computer uses the building places of the island (Island.pads) and best().

## How many of each an island can have. Gun towers and anti-air guns count together.
const MOST := {"pump": 1, "factory": 1, "tower": 6, "flak": 6, "trench": 4, "house": 4}
const LONG := 12.0 ## half the length of a trench. It lies across the direction it faces
const WIDE := 5.0 ## half of its width, for a tank that uses it
## The ground that each type takes: circles as [metres to the side, radius].
const FOOT := {
	"pump": [[0.0, 8.0]], "factory": [[0.0, 9.0]], "tower": [[0.0, 6.5]], "flak": [[0.0, 6.5]], "house": [[0.0, 5.5]],
	"trench": [[-8.5, 4.0], [0.0, 4.0], [8.5, 4.0]],
}
const RADIUS := {"house": 5.0, "trench": 5.0} ## Ent.r. Others: 8
const SIGHT := {"house": 50.0, "trench": 90.0} ## others: 125
const COAST := 7.0 ## metres to the water
const DOCK := 15.0 ## the end of the dock stays free
const STEEP := 0.5 ## metres up for each metre of its radius
const COVER := 0.55 ## part of the damage that a tank in its own trench still takes
const TAKES := 0.3 ## part of the damage that the trench takes for it
const WIRE := 0.45 ## enemy tanks and robots cross a trench at this speed
const HOUSE_MEN := 1.0 ## Manpower each minute from one house
const WAITING := 20.0 ## people who wait at the dock for the boat


# ---------- where ----------

## The direction that a building faces when nobody turns it: out to the sea.
static func facing(at: Island, x: float, z: float) -> float:
	return atan2(z - at.z, x - at.x)


static func circles(type: String, x: float, z: float, a: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for q: Array in FOOT[type]:
		out.append(Vector3(x - sin(a) * q[0], z + cos(a) * q[0], q[1]))
	return out


## "" = this type can stand here. Else the reason, in one sentence.
static func why_not(at: Island, type: String, x: float, z: float, a: float) -> String:
	var ground := IslandHeight.of(at)
	var mine := circles(type, x, z, a)
	for c in mine:
		if at.depth(c.x, c.y) < COAST:
			return "Too near to the water."
	for rock in at.solid:
		for c in mine:
			if Rules.dist(rock.x, rock.z, c.x, c.y) < rock.r + c.z:
				return "Something is in the way."
	for b in at.buildings:
		for q in circles(b.type, b.x, b.z, b.a):
			for c in mine:
				if Rules.dist(q.x, q.y, c.x, c.y) < q.z + c.z + 1.0:
					return "Too near to another building."
	var end := Vector2(at.x, at.z) + Vector2.from_angle(at.dock) * (at.shore(at.dock) - 4.0)
	for c in mine:
		if end.distance_to(Vector2(c.x, c.y)) < DOCK:
			return "The dock must stay free."
		var low := INF
		var high := -INF
		for p: Vector2 in [Vector2.ZERO, Vector2(c.z, 0), Vector2(-c.z, 0), Vector2(0, c.z), Vector2(0, -c.z)]:
			var y := ground.height(c.x + p.x, c.y + p.y)
			low = minf(low, y)
			high = maxf(high, y)
		if low < 0.3:
			return "The ground is too wet."
		if high - low > c.z * STEEP * 2.0:
			return "The ground is too steep."
	return ""


## The nearest good place, at most `reach` metres away: [x, z, a, why not]. a: null = to the sea.
static func near(at: Island, type: String, x: float, z: float, a, reach: float) -> Array:
	var turn: float = facing(at, x, z) if a == null else a
	var why := why_not(at, type, x, z, turn)
	var far := 3.0
	while why != "" and far <= reach:
		for i in 8:
			var to := Vector2(x, z) + Vector2.from_angle(i * TAU / 8.0) * far
			var way: float = facing(at, to.x, to.y) if a == null else a
			if why_not(at, type, to.x, to.y, way) == "":
				return [to.x, to.y, way, ""]
		far += 3.0
	return [x, z, turn, why]


## "" = the island has room for one more of this type.
static func full(at: Island, type: String) -> String:
	var gun := type == "tower" or type == "flak"
	var n := 0
	for b in at.buildings:
		n += 1 if b.type == type or gun and (b.type == "tower" or b.type == "flak") else 0
	if n < MOST[type]:
		return ""
	if MOST[type] == 1:
		return "%s already has a %s." % [at.name, Spec.of(type).low_name]
	return "%s has %d %s. That is the most." % [at.name, n, "guns" if gun else {"trench": "trenches", "house": "houses"}[type]]


## A good place on open ground as [x, z, a], or [] when there is none. toward: the direction of the enemy.
## Trenches and guns go to the coast on that side. Houses go behind.
static func best(at: Island, type: String, toward: float) -> Array:
	var front := type in ["trench", "tower", "flak"]
	var want := toward if front else toward + PI
	for turn: float in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4, 1.8, -1.8, 2.2, -2.2, 2.7, -2.7, PI]:
		var th := want + turn
		var shore := at.shore(th)
		for part: float in ([0.8, 0.72, 0.64, 0.5, 0.4] if front else [0.55, 0.45, 0.65, 0.35, 0.75]):
			var x := at.x + cos(th) * shore * part
			var z := at.z + sin(th) * shore * part
			if why_not(at, type, x, z, th) == "":
				return [x, z, th]
	return []


## A building place is taken when any building covers a part of it.
static func count_pads(at: Island) -> void:
	for p in at.pads:
		p.b = 0
	for b in at.buildings:
		if b.pad >= 0:
			at.pads[b.pad].b = b.id
	for b in at.buildings:
		if b.pad >= 0:
			continue
		for q in circles(b.type, b.x, b.z, b.a):
			for p in at.pads:
				if p.b == 0 and Rules.dist(p.x, p.z, q.x, q.y) < q.z + 8.0:
					p.b = b.id


# ---------- trenches ----------

## The finished trench at this place, or null.
static func trench_at(at: Island, x: float, z: float) -> Ent:
	for b in at.buildings:
		if b.type != "trench" or b.prog < 1.0 or absf(b.x - x) > LONG + WIDE or absf(b.z - z) > LONG + WIDE:
			continue
		var dx := x - b.x
		var dz := z - b.z
		if absf(dx * cos(b.a) + dz * sin(b.a)) < WIDE and absf(dz * cos(b.a) - dx * sin(b.a)) < LONG:
			return b
	return null


## How fast this side moves over the ground here: 1, or less in a trench of the enemy.
static func crossing(at: Island, side: int, x: float, z: float) -> float:
	var b := trench_at(at, x, z)
	return WIRE if b != null and b.side != side else 1.0


## What is left of the damage for a tank. The trench takes a part of it. Bombs fall into the trench, so it does not help against planes.
static func cover(s: Sim, u: Ent, from: Ent, dmg: float) -> float:
	if u.type == "soldiers":
		return InfantryRules.cover(s, u, from, dmg)
	if u.type != "tank" or from == null or from.flies:
		return dmg
	var at := s.island_at(u.x, u.z)
	var b := trench_at(at, u.x, u.z) if at != null else null
	if b == null or b.side != u.side:
		return dmg
	wear(s, b, from, dmg)
	return dmg * COVER


## The part of the damage that the trench takes for a tank or for soldiers.
static func wear(s: Sim, b: Ent, from: Ent, dmg: float) -> void:
	b.hp -= dmg * TAKES * IsleRoles.damage(s, b)
	b.hurt = s.t
	b.from_id = from.id
	if b.hp <= 0.0:
		Combat.kill(s, b)


# ---------- houses ----------

static func houses(at: Object) -> int:
	var n := 0
	for b in at.buildings:
		n += 1 if b.type == "house" and b.prog >= 1.0 and b.side == at.owner else 0
	return n


## People go to the dock and wait for the supply boat.
static func step(at: Island) -> void:
	var n := houses(at)
	if n > 0:
		at.folk = minf(WAITING, at.folk + n * HOUSE_MEN / 60.0 * Sim.DT)
