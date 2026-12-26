class_name AimRules
extends RefCounted
## Guns that the player points: where the barrel stands, how the shell flies, and the first thing that it hits.
## The game gives the place under the crosshair as hand.point. World and UI read landing() to show where a shell comes down.

## at: the middle of the turret (along the ship, height of the barrel, across). long: from there to the end of the barrel.
## The same numbers as the models of the world. A test compares them.
const GUNS := {
	"carrier": {"at": Vector3(37.0, 16.1, 0.0), "long": 12.4}, # the heavy gun of the player, see DECK_GUNS. Nobody points the gun of the enemy
	"tank": {"at": Vector3(0.0, 2.8, 0.0), "long": 4.93},
	"soldiers": {"at": Vector3(0.0, 1.4, 0.0), "long": 0.6},
	"gunboat": {"at": Vector3(3.77, 2.755, 0.0), "long": 4.35},
	"striker": {"at": Vector3.ZERO, "long": 2.7},
}
## The deck gun of the player: what stands on the gun ring (RefitRules, place "bow_gun").
const DECK_GUNS := {
	"heavy_gun": {"at": Vector3(37.0, 16.1, 0.0), "long": 12.4},
	"light_gun": {"at": Vector3(37.0, 14.3, 0.0), "long": 5.6},
}
## The size of each thing for shells: boxes, with x along the thing and y = 0 at its foot. Aircraft: around the middle.
const SHAPES := {
	"carrier": [AABB(Vector3(-51, -2, -12), Vector3(98, 14.5, 24)), AABB(Vector3(-14, 12, 4), Vector3(23, 18, 13))],
	"tank": [AABB(Vector3(-3.5, -1, -2.4), Vector3(7, 5, 4.8))],
	"soldiers": [AABB(Vector3(-2.6, -0.5, -2.2), Vector3(5.2, 3.1, 4.4))],
	"gunboat": [AABB(Vector3(-9, -1, -2.6), Vector3(17.5, 7, 5.2))],
	"barge": [AABB(Vector3(-7.6, -1, -3.4), Vector3(15.2, 6.5, 6.8))],
	"scout": [AABB(Vector3(-3.2, -1.7, -4.5), Vector3(6.2, 3, 9))],
	"striker": [AABB(Vector3(-4.2, -1.7, -4.8), Vector3(9, 3.6, 9.6))],
	"lifter": [AABB(Vector3(-7, -1.8, -5), Vector3(11, 4.1, 10))],
	"missile": [AABB(Vector3(-3.8, -1, -1.6), Vector3(8, 2, 3.2))],
	"robot": [AABB(Vector3(-1, -0.5, -1.1), Vector3(2, 4.3, 2.2))],
	"tower": [AABB(Vector3(-5, -3, -5), Vector3(10, 16.5, 10))],
	"flak": [AABB(Vector3(-5, -3, -5), Vector3(10, 11, 10))],
	"pump": [AABB(Vector3(-6, -3, -6), Vector3(12, 13, 12))],
	"factory": [AABB(Vector3(-7, -3, -7), Vector3(14, 13, 14))],
	"trench": [AABB(Vector3(-3.5, -1, -12), Vector3(7, 2.6, 24))],
	"house": [AABB(Vector3(-4.5, -1, -4), Vector3(9, 8.5, 8))],
}
## The ship of the player, for its own deck gun: flight deck with all below it and the aircraft on it, front part, house, bridge, funnel, two cranes with their arms.
const OWN_SHIP := [
	AABB(Vector3(-52, -2, -12), Vector3(76, 11.6, 24)), AABB(Vector3(-31, 9, -15), Vector3(53, 10.0, 30)), AABB(Vector3(22, 12, -11.5), Vector3(9, 7.0, 23)),
	AABB(Vector3(-51, 9, -11.2), Vector3(20.2, 12.4, 22.4)), AABB(Vector3(-45, 21, -7), Vector3(17, 6, 14)), AABB(Vector3(-50.5, 21, -4), Vector3(6, 11, 8)),
	AABB(Vector3(-20, 8, -18.2), Vector3(4, 18, 3.6)), AABB(Vector3(-17, 24, -18.4), Vector3(17, 6.5, 1.6)),
	AABB(Vector3(20, 8, 14.6), Vector3(4, 18, 3.6)), AABB(Vector3(5, 24, 16.8), Vector3(16, 6.5, 1.6)),
]
const OLD_HOUSE := [AABB(Vector3(-3, -2, -3), Vector3(6, 6.5, 6))]
const COMMAND := [AABB(Vector3(-4.2, -2, -4.2), Vector3(8.4, 9.5, 8.4))]
const BLAST := {"carrier": 8.0, "bomb": 10.0, "missile": 6.0, "rocket": 5.0, "torpedo": 5.0, "aa": 1.5} ## by kit or type. Others: 3.5
const HAND_DMG := 1.35 ## the player aims better than the crew
const FAR_DMG := 0.75 ## part of the damage of the deck gun that is left at its full reach
const NOSE := 0.6 ## an aircraft can fire this far to the side of its nose
const PART := 3.0 ## metres of the way that are checked at one time
const AIR_BURST := 9.0 ## a shell to a place higher than this over the ground explodes there


# ---------- places ----------

## Height of the ground, or of the water (0).
static func surface(s: Sim, x: float, z: float) -> float:
	var one := s.island_at(x, z)
	return maxf(0.0, IslandHeight.of(one).height(x, z)) if one != null else 0.0


## The foot of a thing. Aircraft: its middle. drawn: where the picture shows it, between two steps.
static func place(s: Sim, e: Ent, drawn := false) -> Vector3:
	var k := s.alpha() if drawn and not e.live else 1.0
	var x := lerpf(e.px, e.x, k)
	var z := lerpf(e.pz, e.z, k)
	if e.flies or e.kind == "missile":
		return Vector3(x, lerpf(e.palt, e.alt, k), z)
	return Vector3(x, 0.0 if e.cls == Ent.SHIP else surface(s, x, z), z)


## Metres in one second. Buildings and things that stand: zero.
static func speed(e: Ent) -> Vector3:
	if e.kind == "building":
		return Vector3.ZERO
	var v: float = Rules.UNITS.missile.speed if e.kind == "missile" else e.v
	return Vector3(cos(e.a) * v, 0.0, sin(e.a) * v)


## Where the gun of this thing is: {at, long}. The ship of the player: the gun that stands on its gun ring.
static func gun_of(s: Sim, u: Ent) -> Dictionary:
	if u.type == "carrier" and u.side == 0 and s.sides[0].refit != null:
		return DECK_GUNS.get(s.sides[0].refit.slots.bow_gun.item, GUNS.carrier)
	return GUNS.get(u.type, {"at": Vector3.ZERO, "long": 0.0})


## The middle of the turret, at the height of the barrel.
static func pivot(s: Sim, u: Ent) -> Vector3:
	var at: Vector3 = gun_of(s, u).at
	return place(s, u) + Vector3(cos(u.a) * at.x - sin(u.a) * at.z, at.y, sin(u.a) * at.x + cos(u.a) * at.z)


## The heading from the turret to the place under the crosshair.
static func heading(s: Sim, u: Ent) -> float:
	var p = u.hand.get("point")
	if p == null:
		return u.hand.get("aim", u.ta)
	var from := pivot(s, u)
	return atan2(p.z - from.z, p.x - from.x)


## How far the gun reaches when the player points it.
static func reach(u: Ent) -> float:
	return u.spec.far if u.type == "carrier" else u.spec.range * 1.15


static func blast(type: String, kit: String) -> float:
	return BLAST.get(kit, BLAST.get(type, 3.5))


static func _time(way: float, kit: String) -> float:
	return 0.2 + way / 45.0 if kit == "bomb" else 0.15 + way / 160.0


## The place where a moving enemy will be when a shell arrives there.
static func lead(s: Sim, u: Ent, e: Ent) -> Vector3:
	var box: AABB = SHAPES[e.type][0]
	var now := place(s, e, true) + Vector3.UP * maxf(0.0, box.get_center().y)
	var from := pivot(s, u)
	var v := speed(e)
	var long: float = gun_of(s, u).long # the shell starts at the end of the barrel
	var wait := (2.0 - s.alpha()) * Sim.DT # the picture is a little late, and the gun fires in the next step
	var p := now
	for i in 4:
		p = now + v * (_time(maxf(from.distance_to(p) - long, from.distance_to(p) * 0.5), u.kit) + wait)
	return p


# ---------- the shell ----------

## The shell that leaves the gun if it fires now. It flies where the barrel points, as far as the place under the crosshair.
static func shell(s: Sim, u: Ent) -> Dictionary:
	var from := pivot(s, u)
	var far := reach(u)
	var fish := u.kit == "torpedo"
	var p = u.hand.get("point")
	if p == null:
		p = Vector3(from.x + cos(u.ta) * far, 0.0, from.z + sin(u.ta) * far)
		p.y = from.y if u.flies else surface(s, p.x, p.z)
	var want := Vector2(p.x - from.x, p.z - from.z).length()
	var d := minf(want, far)
	var to := Vector3(from.x + cos(u.ta) * d, p.y, from.z + sin(u.ta) * d)
	var ground := surface(s, to.x, to.z)
	if u.kit == "bomb" and want > far or p.y < surface(s, p.x, p.z) + 0.6 and (want <= far or not u.flies):
		to.y = ground # a gun on the ground shoots down at its full reach, a rocket flies straight on
	elif want > far:
		to.y = maxf(ground, lerpf(from.y, p.y, d / want))
	if fish: # it runs on under the water, until it hits something
		from.y = 0.3
		to = Vector3(from.x + cos(u.ta) * far, 0.3, from.z + sin(u.ta) * far)
	var long: float = gun_of(s, u).long
	from += (to - from).normalized() * minf(long, from.distance_to(to) * 0.5)
	var way := from.distance_to(to)
	return {
		"a": from, "b": to, "time": _time(way, u.kit), "k": 0.0, "fuse": fish or to.y > ground + AIR_BURST, "too_far": want > far,
		"arc": 0.0 if fish else maxf(0.0, from.y - to.y) / 4.0 if u.kit == "bomb" else way * 0.03,
		"from": u.id, "side": u.side, "type": u.type, "kit": u.kit, "gun": u.gun,
	}


static func _spec(shot: Dictionary) -> Spec:
	return Spec.of(shot.type, shot.get("gun", "") if shot.type == "carrier" else shot.kit)


static func _on_way(shot: Dictionary, k: float) -> Vector3:
	return (shot.a as Vector3).lerp(shot.b, k) + Vector3(0.0, shot.arc * 4.0 * k * (1.0 - k), 0.0)


## The first thing on the way between two parts of the flight: {k, at, e}. Empty: nothing.
## dt: seconds of this part, because the enemies move too. 0: they stand. known: only things that the player sees.
static func _trace(s: Sim, shot: Dictionary, k0: float, k1: float, dt: float, known := false) -> Dictionary:
	var way: float = (shot.a as Vector3).distance_to(shot.b)
	var p0 := _on_way(shot, k0)
	var things := _near_way(s, shot, p0, _on_way(shot, k1), known)
	var n := maxi(1, ceili((k1 - k0) * way / PART))
	for i in n:
		var ka := lerpf(k0, k1, float(i) / n)
		var kb := lerpf(k0, k1, float(i + 1) / n)
		var p1 := _on_way(shot, kb)
		var best := INF
		var found: Ent = null
		for one: Array in things:
			var v: Vector3 = one[3] * dt
			var f := _entry(one[1], _local(p0 - v * (float(i) / n), one[2], one[4]), _local(p1 - v * (float(i + 1) / n), one[2], one[4]), 0.4)
			if f < best:
				best = f
				found = one[0]
		if kb * way > 5.0 and p1.y <= surface(s, p1.x, p1.z) + 0.02: # not at once at the gun, on a slope
			var above := 0.0
			var below := 1.0
			for j in 9:
				var m := (above + below) / 2.0
				var q := _on_way(shot, lerpf(ka, kb, m))
				if q.y <= surface(s, q.x, q.z) + 0.02:
					below = m
				else:
					above = m
			if below < best:
				best = below
				found = null
		if best <= 1.0:
			var k := lerpf(ka, kb, best)
			return {"k": k, "at": _on_way(shot, k), "e": found}
		p0 = p1
	return {}


## Things near this part of the way: [Ent or null, boxes, place, speed, heading].
static func _near_way(s: Sim, shot: Dictionary, p0: Vector3, p1: Vector3, known: bool) -> Array:
	var out := []
	var a := Vector2(p0.x, p0.z)
	var b := Vector2(p1.x, p1.z)
	var hits := _spec(shot).hits
	for e in _foes(s, shot.side):
		if (hits & e.cls) == 0 or known and not _is_known(s, e):
			continue
		var at := Vector2(e.x, e.z)
		var room := (55.0 if e.type == "carrier" else 12.0) + 9.0
		if Geometry2D.get_closest_point_to_segment(at, a, b).distance_squared_to(at) < room * room:
			out.append([e, SHAPES[e.type], place(s, e), speed(e), turn_of(e)])
	for one in s.islands: # the command building and old houses stop shells too
		var mid := Vector2(one.x, one.z)
		if Geometry2D.get_closest_point_to_segment(mid, a, b).distance_to(mid) > one.reach:
			continue
		for i in one.solid.size():
			var row := one.solid[i]
			if row.has("hill"): # the ground itself stops the shell
				continue
			var at := Vector2(row.x, row.z)
			if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) < 9.0:
				out.append([null, OLD_HOUSE if i > 0 else COMMAND, Vector3(row.x, surface(s, row.x, row.z), row.z), Vector3.ZERO, one.dock if i == 0 else row.a])
	return out


static func _foes(s: Sim, side: int) -> Array[Ent]:
	var out: Array[Ent] = []
	for list: Array in [s.foe_units(side), s.foe_buildings(side), s.missiles]:
		for e: Ent in list:
			if e.side != side and e.hp > 0.0 and not e.deck:
				out.append(e)
	return out


## Guns and pumps stand straight on the map. Trenches and houses are turned.
static func turn_of(e: Ent) -> float:
	return e.a if e.kind != "building" or e.type == "trench" or e.type == "house" else 0.0


static func _is_known(s: Sim, e: Ent) -> bool:
	return e.kind == "building" and e.known or s.visible(e)


static func _local(p: Vector3, at: Vector3, a: float) -> Vector3:
	var d := p - at
	return Vector3(d.x * cos(a) + d.z * sin(a), d.y, d.z * cos(a) - d.x * sin(a))


## Where a line enters one of the boxes: 0 to 1, or INF.
static func _entry(boxes: Array, p0: Vector3, p1: Vector3, more: float) -> float:
	var best := INF
	for box: AABB in boxes:
		var big := box.grow(more)
		if big.has_point(p0):
			return 0.0
		var p = big.intersects_segment(p0, p1)
		if p != null:
			best = minf(best, p0.distance_to(p) / maxf(p0.distance_to(p1), 0.001))
	return best


## The place in the boxes that is nearest to p.
static func _into(boxes: Array, p: Vector3) -> Vector3:
	var best := p
	var least := INF
	for box: AABB in boxes:
		var q := p.clamp(box.position, box.end)
		if q.distance_to(p) < least:
			least = q.distance_to(p)
			best = q
	return best


## Does the own ship stand in the way of the deck gun?
static func is_blocked(s: Sim, u: Ent, shot: Dictionary) -> bool:
	if u.type != "carrier" or u.side != 0:
		return false
	var foot := Vector3(u.x, 0.0, u.z)
	var last: Vector3 = gun_of(s, u).at
	var way: float = (shot.a as Vector3).distance_to(shot.b)
	for i in 41: # the ship is about 100 m long
		var p := _local(_on_way(shot, minf(1.0, i * PART / maxf(way, 1.0))), foot, u.a)
		if _entry(OWN_SHIP, last, p, 0.2) <= 1.0:
			return true
		last = p
	return false


## The deck gun does not fire: the ship is in the way now, or before the place under the crosshair.
static func no_shot(s: Sim, u: Ent) -> bool:
	if is_blocked(s, u, shell(s, u)):
		return true
	if u.type != "carrier" or u.hand == null:
		return false
	var now := u.ta
	u.ta = heading(s, u)
	var out := is_blocked(s, u, shell(s, u))
	u.ta = now
	return out


## Where a shell comes down if the gun fires now: {at, e, too_far, air, blocked}. e: the enemy that it hits, or null.
static func landing(s: Sim, u: Ent) -> Dictionary:
	var shot := shell(s, u)
	var hit := _trace(s, shot, 0.0, 1.0, 0.0, true)
	if hit.is_empty() and not shot.fuse:
		hit = _trace(s, shot, 1.0, 1.4, 0.0, true)
	return {"at": hit.get("at", shot.b), "e": hit.get("e"), "too_far": shot.too_far, "air": hit.is_empty() and shot.fuse, "blocked": no_shot(s, u)}


# ---------- fire ----------

static func fire(s: Sim, u: Ent) -> void:
	var shot := shell(s, u)
	s.shots.append(shot)
	# the picture ends at the first hill or house. Enemies can still move into the way
	var hit := _trace(s, shot, 0.0, 1.0, 0.0)
	var k: float = hit.get("k", 1.0)
	var to: Vector3 = hit.get("at", shot.b)
	s.emit("shot", {
		"from": u.id, "x": to.x, "y": to.y, "z": to.z, "time": shot.time * k, "arc": shot.arc * k * k,
		"kit": u.kit, "big": u.spec.big_shot, "close": false, "hand": true,
	})


## Moves a shell for one step. True: it is gone.
static func step(s: Sim, shot: Dictionary) -> bool:
	var k0: float = shot.k
	var k1: float = k0 + Sim.DT / shot.time
	var last: bool = shot.fuse and k1 >= 1.0
	if last:
		k1 = 1.0
	shot.k = k1
	var hit := _trace(s, shot, k0, k1, (k1 - k0) * shot.time)
	if not hit.is_empty():
		_burst(s, shot, hit.at, hit.e)
		return true
	if last:
		_burst(s, shot, shot.b, null)
	return last or k1 > 6.0


## The full damage goes to the thing that it hits, and a part of it to things next to it.
static func _burst(s: Sim, shot: Dictionary, at: Vector3, e: Ent) -> void:
	var d := _spec(shot)
	var dmg := d.dmg * HAND_DMG * (0.85 + s.rnd() * 0.3)
	if shot.type == "carrier":
		var way := (shot.a as Vector3).distance_to(at)
		dmg *= lerpf(1.0, FAR_DMG, clampf((way - d.range) / (d.far - d.range), 0.0, 1.0))
	var size := blast(shot.type, shot.kit)
	var hits := 0
	for o in _foes(s, shot.side):
		if (d.hits & o.cls) == 0 or o.dist_xz(at.x, at.z) > size + 60.0:
			continue
		var k := 1.0
		if o != e:
			var p := _local(at, place(s, o), turn_of(o))
			k = 0.5 * (1.0 - p.distance_to(_into(SHAPES[o.type], p)) / size)
		if k <= 0.0:
			continue
		hits += 1
		Combat.hit(s, o, dmg * k * d.vs.get(o.type, 1.0), shot.from, at)
	s.emit("impact", {"x": at.x, "y": at.y, "z": at.z, "side": shot.side, "kit": shot.kit, "big": d.big_shot, "id": e.id if e != null else 0, "hits": hits})


# ---------- the crosshair ----------

## The land or the sea on a line of sight: metres from the eye, or INF.
static func ground_on_ray(s: Sim, eye: Vector3, dir: Vector3, far: float) -> float:
	var best := -eye.y / dir.y if dir.y < -0.00001 else INF
	best = best if best >= 0.0 and best <= far else INF
	var flat := Vector2(dir.x, dir.z)
	var fast := maxf(flat.length(), 0.0001)
	for one in s.islands:
		# the part of the line over this island
		var d := Vector2(one.x - eye.x, one.z - eye.z)
		var mid := d.dot(flat) / fast
		var off := absf(d.cross(flat)) / fast
		if off >= one.reach:
			continue
		var half := sqrt(one.reach * one.reach - off * off)
		var t := maxf(0.0, (mid - half) / fast)
		var end := minf(minf(best, far), (mid + half) / fast)
		while t < end:
			var p := eye + dir * t
			var next := t + 2.0
			if p.y <= surface(s, p.x, p.z):
				var a := maxf(0.0, t - 2.0)
				for i in 8:
					var m := (a + t) / 2.0
					p = eye + dir * m
					if p.y <= surface(s, p.x, p.z):
						t = m
					else:
						a = m
				best = minf(best, t)
				break
			t = next
	return best


## What the crosshair shows: {at: Vector3, e: Ent or null, air: bool}. eye, dir: the camera. u: the thing with the gun.
## An enemy counts from its body to the place where it will be, so the player can aim at the lead mark.
static func look(s: Sim, u: Ent, eye: Vector3, dir: Vector3, far: float) -> Dictionary:
	var from := pivot(s, u)
	var start := maxf(0.0, (from - eye).dot(dir)) # not the things between the camera and the gun
	var ground := ground_on_ray(s, eye + dir * start, dir, maxf(far, 6000.0)) + start
	var best := INF
	var found: Ent = null
	var at := Vector3.ZERO
	var side_best := INF
	for e in _foes(s, u.side):
		if e.dist_to(u) > far or not _is_known(s, e):
			continue
		var foot := place(s, e, true)
		var away := (foot - eye).dot(dir)
		var turn := turn_of(e)
		var room := 0.6 + maxf(away, 0.0) * 0.006
		var moves: bool = speed(e).length() > 2.0 and GUNS.has(u.type) and Combat.can_hit(u, e) and e.dist_to(u) < reach(u)
		if away < start - 60.0 or (foot - eye - dir * away).length() > 70.0 + room + (speed(e).length() * 5.0 if moves else 0.0):
			continue
		var boxes: Array = SHAPES[e.type]
		var middle := foot + Vector3.UP * maxf(0.0, (boxes[0] as AABB).get_center().y)
		if moves:
			var goal := lead(s, u, e)
			var t := (goal - eye).dot(dir)
			if t > start and t < best and t < ground + 3.0 and goal.distance_to(eye + dir * t) < room + 0.8:
				best = t
				found = e
				at = goal
				continue
		var line := minf(far, ground + 1.0)
		var a := _local(eye + dir * start, foot, turn)
		var b := _local(eye + dir * line, foot, turn)
		var f := _entry(boxes, a, b, room)
		if f <= 1.0:
			var t := lerpf(start, line, f)
			if t < best:
				best = t
				found = e
				at = _into(boxes, a.lerp(b, f)).rotated(Vector3.UP, -turn) + foot
		elif moves and best == INF: # on the line from the enemy to its lead mark
			var pair := Geometry3D.get_closest_points_between_segments(middle, lead(s, u, e), eye + dir * start, eye + dir * line)
			var off := pair[0].distance_to(pair[1])
			if off < room and off < side_best:
				side_best = off
				at = pair[0]
				found = e
	if found != null:
		return {"at": at, "e": found, "air": false}
	if ground < INF:
		return {"at": eye + dir * ground, "e": null, "air": false}
	return {"at": eye + dir * far, "e": null, "air": true}
