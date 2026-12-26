class_name Nature
extends RefCounted
## Things that happen on the islands: eruptions, tides, falling rocks, smoke, and people who ask for help.
## There is one event at a time. It has its own random numbers, so the rest of the war does not change.
## Sim.nature: {dice, next, kind ("" = nothing), island, stage ("warn", "run"), at (start of the stage), end, x, z, r (the marked zone, r 0 = the whole island), falls [{x, z, at}], shots}

const WARN := 20.0 ## seconds between the warning and the start
const FIRST := 240.0
const GAP := [180.0, 300.0]
const TIDE := 0.45 ## speed of tanks at high tide
const ASH := 0.6 ## part of the normal distance from which others see things on the island
const SMOKE := 0.35
const BOMB_R := 10.0
const BOMB_TIME := 2.5 ## a lava bomb is marked this long before it hits
const HELP_R := 14.0

## time: how long it runs. part: damage to a unit, a part of its full strength.
const KINDS := {
	"eruption": {"island": "cinder", "name": "Eruption", "time": 40.0, "part": 0.25, "warn": "Cinder shakes. The volcano erupts soon: move your units away.", "start": "The volcano on Cinder erupts."},
	"tide": {"island": "saltmarsh", "name": "High tide", "time": 60.0, "warn": "The water rises at Saltmarsh. Tanks there are very slow soon.", "start": "High tide at Saltmarsh. Tanks are very slow."},
	"rocks": {"island": "harrow", "name": "Rockfall", "time": 8.0, "part": 0.25, "warn": "Rocks move on the ridge of Harrow. Leave the marked place.", "start": "Rocks fall on Harrow."},
	"avalanche": {"island": "redoubt", "name": "Avalanche", "time": 8.0, "part": 0.25, "warn": "The snow moves on Redoubt. Leave the marked place.", "start": "An avalanche on Redoubt."},
	"smoke": {"island": "blacktor", "name": "Oil fire", "time": 60.0, "warn": "An oil well on Black Tor is about to burn.", "start": "Oil burns on Black Tor. The smoke hides everything there."},
	"signal": {"island": "", "name": "Signal fire", "time": 150.0, "warn": "", "start": "People on %s light a signal fire. Drive a tank to it."},
}


static func start(s: Sim) -> void:
	s.nature = {"dice": s._sky * 7919 + 13, "next": 0.0, "kind": "", "island": "", "stage": "", "at": 0.0, "end": 0.0, "x": 0.0, "z": 0.0, "r": 0.0, "falls": [], "shots": 0}
	s.nature.next = s.t + FIRST + _rnd(s) * 30.0


## Its own random numbers, 0 to 1.
static func _rnd(s: Sim) -> float:
	s.nature.dice = (int(s.nature.dice) * 1103515245 + 12345) & 0x7fffffff
	return float(int(s.nature.dice) >> 8) / float(0x7fffff + 1)


static func runs(s: Sim, kind: String) -> bool:
	return s.nature.get("kind", "") == kind and s.nature.stage == "run"


static func hidden(s: Sim, e: Ent) -> float:
	if s.nature.get("stage", "") != "run":
		return 1.0
	if s.nature.kind == "eruption" and Traits.on(s, e, s.nature.island):
		return ASH
	return SMOKE if s.nature.kind == "smoke" and Traits.on(s, e, s.nature.island) else 1.0


static func step(s: Sim) -> void:
	var n := s.nature
	if n.is_empty():
		return
	if n.kind == "":
		if s.t >= n.next:
			_choose(s)
		return
	if n.stage == "warn":
		if s.t >= n.at + WARN:
			_run(s)
		return
	match n.kind:
		"eruption":
			_erupt(s)
		"rocks", "avalanche":
			if n.shots < 2 and s.t >= n.at + 1.5 + n.shots * 3.0:
				n.shots += 1
				_slide(s)
		"signal":
			if _found(s):
				return
	if s.t >= n.end and n.falls.is_empty():
		stop(s)


static func _choose(s: Sim) -> void:
	var list: Array = ["eruption", "tide", "rocks", "avalanche", "smoke", "signal", "signal"]
	begin(s, list[int(_rnd(s) * list.size())])


## Starts an event now, with its warning. at: only for the signal fire, "" = by chance.
static func begin(s: Sim, kind: String, at := "") -> void:
	var n := s.nature
	var row: Dictionary = KINDS[kind]
	n.kind = kind
	n.stage = "warn"
	n.at = s.t
	n.shots = 0
	n.falls = []
	n.island = row.island if row.island != "" else at
	if n.island == "":
		var free := s.islands.filter(func(i: Island) -> bool: return i.owner != 0 and i.id != "kettle")
		if free.is_empty():
			stop(s)
			return
		n.island = free[int(_rnd(s) * free.size())].id
	var one := s.island(n.island)
	var c := Land.coast(one.x)
	var p := Vector2.ZERO
	n.r = 0.0
	match kind:
		"rocks":
			p = Land.spot(c, [PI + (_rnd(s) - 0.5) * 1.4, 0.56])
			n.r = 21.0
		"avalanche":
			p = Land.spot(c, [PI + (_rnd(s) - 0.5) * 1.6, 0.17])
			n.r = 24.0
		"signal":
			p = _open_place(s, one, c)
			n.r = HELP_R
	n.x = one.x + p.x
	n.z = one.z + p.y
	if kind == "signal":
		_run(s)
		return
	s.say(0, "", row.warn, Vector2(n.x, n.z), "warn")
	_tell(s, "warn", n.x, n.z)


## A place near the coast without buildings, houses and mountains.
static func _open_place(s: Sim, one: Island, c: Land.Coast) -> Vector2:
	var p := Vector2.ZERO
	for i in 40:
		p = Land.spot(c, [_rnd(s) * TAU, 0.5 + _rnd(s) * 0.35])
		var ok := one.depth(one.x + p.x, one.z + p.y) > 8.0
		for q in one.solid:
			ok = ok and Rules.dist(q.x, q.z, one.x + p.x, one.z + p.y) > q.r + 9.0
		for q in one.pads:
			ok = ok and Rules.dist(q.x, q.z, one.x + p.x, one.z + p.y) > 15.0
		if ok:
			break
	return p


static func _run(s: Sim) -> void:
	var n := s.nature
	var row: Dictionary = KINDS[n.kind]
	n.stage = "run"
	n.at = s.t
	n.end = s.t + row.time
	n.shots = 0
	var text: String = row.start
	if n.kind == "signal":
		text = text % s.island(n.island).name
	s.say(0, "", text, Vector2(n.x, n.z), "info" if n.kind == "signal" else "warn")
	_tell(s, "start", n.x, n.z)
	_forget(s)


static func stop(s: Sim) -> void:
	var n := s.nature
	if n.stage == "run":
		_tell(s, "end", n.x, n.z)
	n.kind = ""
	n.stage = ""
	n.falls = []
	n.next = s.t + lerpf(GAP[0], GAP[1], _rnd(s))
	_forget(s)


## What the sides see can change at once.
static func _forget(s: Sim) -> void:
	s._forget_seen()


static func _tell(s: Sim, stage: String, x: float, z: float, more := {}) -> void:
	more.merge({"kind": s.nature.kind, "stage": stage, "island": s.nature.island, "x": x, "z": z})
	s.emit("nature", more)


# ---------- the effects ----------

static func _erupt(s: Sim) -> void:
	var n := s.nature
	var one := s.island(n.island)
	if s.t < n.end and s.t >= n.at + n.shots * 1.2:
		n.shots += 1
		var a := _rnd(s) * TAU
		var far := one.shore(a) * sqrt(_rnd(s)) * 0.97
		var f := {"x": one.x + cos(a) * far, "z": one.z + sin(a) * far, "at": s.t + BOMB_TIME}
		n.falls.append(f)
		_tell(s, "fall", f.x, f.z, {"time": BOMB_TIME})
	while not n.falls.is_empty() and s.t >= n.falls[0].at:
		var f: Dictionary = n.falls.pop_front()
		_tell(s, "hit", f.x, f.z)
		_hurt(s, f.x, f.z, BOMB_R, KINDS.eruption.part, true)


static func _slide(s: Sim) -> void:
	var n := s.nature
	_tell(s, "hit", n.x, n.z)
	_hurt(s, n.x, n.z, n.r, KINDS[n.kind].part, false)


## Damage around a place. It never hits the carrier, aircraft and units inside a ship.
static func _hurt(s: Sim, x: float, z: float, r: float, part: float, houses: bool) -> void:
	for u: Ent in s.units.duplicate():
		if u.type == "carrier" or u.flies or u.ride != 0 or u.hp <= 0.0 or u.dist_xz(x, z) > r + u.r:
			continue
		_take(s, u, u.hp_max * part)
	if not houses:
		return
	for b: Ent in s.buildings.duplicate():
		if b.hp > 0.0 and b.dist_xz(x, z) < r + b.r * 0.6:
			_take(s, b, b.hp_max * part * 0.5)


static func _take(s: Sim, e: Ent, dmg: float) -> void:
	e.hp -= dmg
	e.hurt = s.t
	if e.hp <= 0.0:
		Combat.kill(s, e)


# ---------- the signal fire ----------

## The first tank at the fire. The owner of the island does not get help: the people hide from it.
static func _found(s: Sim) -> bool:
	var n := s.nature
	var one := s.island(n.island)
	for u in s.units:
		if u.type != "tank" or u.side == one.owner or u.ride != 0 or u.dist_xz(n.x, n.z) > n.r + u.r:
			continue
		_thank(s, u)
		_tell(s, "help", n.x, n.z, {"side": u.side})
		stop(s)
		return true
	return false


static func _thank(s: Sim, u: Ent) -> void:
	var n := s.nature
	var at := Vector2(n.x, n.z)
	if s.count(u.side) + s.queued(u.side) < s.cap(u.side):
		var gift := s.add_unit("tank", u.side, n.x, n.z, u.a)
		s.say(u.side, "", "The people had a hidden tank. It is yours now.", at, "good")
		s.emit("gift", {"id": gift.id, "side": u.side})
		return
	var shown := PackedStringArray()
	if u.side == 0:
		for one in s.islands:
			if one.known == null and shown.size() < 2:
				one.known = one.owner
				one.seen_t = s.t
				for b in one.buildings:
					b.known = true
				shown.append(one.name)
	if shown.size() > 0:
		s.say(0, "", "The people show you the guns on %s." % " and ".join(shown), at, "good")
		return
	for o in s.units:
		if o.side == u.side and o.type != "carrier" and o.dist_xz(n.x, n.z) < 100.0:
			o.hp = o.hp_max
	s.say(u.side, "", "The people repaired your units.", at, "good")
