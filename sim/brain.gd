class_name Brain
extends RefCounted
## The commander of a computer side: builds bases and units, and plans the attacks.
## In a normal war only the enemy has one. With autoplay the side of the player has one too, for balance tests.

const CARRIER_PLACES: Array[Vector2] = [Vector2(2270, 800), Vector2(2230, 560), Vector2(2290, 940)]

const REST_POINTS: Array[Vector2] = [Vector2(150, 830), Vector2(180, 250), Vector2(220, 1420), Vector2(1080, 150), Vector2(1200, 1400), Vector2(1950, 150), Vector2(1900, 1450)]
const TRADE_FOR := 12.0 ## less than this of a good is missing
const TRADE_FROM := 70.0 ## more than this of a good is too much
const JOB_PAUSE := 120.0 ## seconds between two changes of island jobs
const HOLD_FROM := 4 ## with this many islands, the front island becomes a stronghold
const PORT_FROM := 5 ## with this many, one island can become the port
const PORT_GAIN := 4.0 ## goods each minute that a port must bring to be worth its price
const RAID_PAUSE := 1.2 ## time between two raids, in waves of the level
const RAIDS := 2 ## raids on one supply line before it chooses again
const LATE := 960.0 ## seconds: the test player gets ready for the last battle

var side := 1
var plan := {} ## a row of Rules.LEVELS
var leader: Leader
var jobs := "mix" ## "mix", or "supply" / "hold" for all islands. Only to compare in tests
var ship_too := true ## the side of the player: it also builds the ship. False only to compare

var _next_wave := 0.0
var _next_order := 0.0
var _next_air := -1.0
var _next_raid := 0.0
var _line := "" ## id of the island whose supply boat it hunts
var _line_n := 0 ## raids on this line
var _raider := 0 ## id of the gunboat that hunts them. The leader does not get it
var _next_job := 0.0
var _front := "" ## id of the own island nearest to the other side
var _dig_t := 0.0 ## no new trench or house before this time
var _next_hunt := -1.0
var _hunts := 0
var _next_rocket := -1.0
var _rockets_left := 0
var _next_sail := -1.0
var _leg := 0
var _last := false ## the last battle has begun
var _last_t := -99.0
var _rests := false ## the ship keeps away from the fight
var _keep_t := 0.0 ## a tank waits for the lifter until this time
var _lifted := {} ## id of an island -> time of the next lifter
var _sim: WeakRef


func _init(sim: Sim, new_leader: Leader, new_plan: Dictionary) -> void:
	attach(sim)
	if new_leader == null: # Save fills the rest
		return
	leader = new_leader
	side = leader.side
	plan = new_plan
	leader.need = plan.need
	_next_wave = plan.first


func attach(sim: Sim) -> void:
	_sim = weakref(sim)


func think() -> void:
	var s: Sim = _sim.get_ref()
	if floori(s.t * 2.0 + 0.5) % 4 != 0:
		return
	var c := s.carrier(side)
	_empty_bay(s, c)
	var saves := side == 0 and ship_too and ShipBrain.think(s)
	var mine: Array[Island] = s.islands.filter(func(one: Island) -> bool: return one.owner == side)
	var waits := _build_pumps(s, mine) # it only builds nothing else. The fight goes on
	if not waits:
		_give_jobs(s, mine)
		_trade(s)
	if not waits and not saves:
		_build_bases(s, mine)
		_build_units(s, c, mine)
	_plan_ground(s)
	_plan_air(s, c)
	_raid_barges(s)
	if side == 1:
		_hunt_player(s, mine)
		_fire_rockets(s, c)
		_move_enemy_carrier(s, c)
	else:
		for job: String in CrewRules.JOBS: # a new person for a dead one, like a player
			CrewRules.hire(s, job)
		_play_weapons(s, c)
		_move_player_carrier(s, c, mine)


func _count(at: Island, type: String) -> int:
	var n := 0
	for b in at.buildings:
		n += 1 if b.type == type else 0
	return n


## The nearest thing of a list to one place, or null.
static func _nearest(list: Array, to: Ent) -> Ent:
	var best: Ent = null
	var near := INF
	for e: Ent in list:
		var gap := e.dist_to(to)
		if gap < near:
			near = gap
			best = e
	return best


# ---------- bay and lifters ----------

## Units leave the carrier at once, but one tank waits when a lifter can bring it to an open island.
func _empty_bay(s: Sim, c: Ent) -> void:
	var lifters: Array = s.own_units[side].filter(func(u: Ent) -> bool:
		return u.type == "lifter" and u.deck and u.ph == "" and u.order.t == "idle" and u.hp > u.hp_max * 0.6)
	var open: Island = _open_island(s, c) if not lifters.is_empty() else null
	if open != null and c.bay.any(func(u: Ent) -> bool: return u.type == "tank"):
		var angle := s.rnd() * TAU
		_lifted[open.id] = s.t + 120.0
		s.order([lifters[0]], {"t": "drop", "x": open.x + cos(angle) * open.r * 0.45, "z": open.z + sin(angle) * open.r * 0.45})
		_keep_t = s.t + 20.0
	if _keep_t > s.t and lifters.any(func(u: Ent) -> bool: return u.order.t == "drop" and u.slung == null):
		return
	if c.bay.is_empty():
		return
	var one_tank := c.bay.size() < 2 and c.bay[0].type == "tank"
	if open == null or not one_tank:
		s.launch(side)


## The nearest island without a defence that this side can see.
func _open_island(s: Sim, c: Ent) -> Island:
	var best: Island = null
	var near := 1550.0
	for one in s.islands:
		if one.owner == side or side == 0 and one.known == null or _lifted.get(one.id, 0.0) >= s.t:
			continue
		if one.dist_to(c) < near and leader.threat(s, one).sum == 0.0:
			near = one.dist_to(c)
			best = one
	return best


# ---------- buildings and units ----------

func _build(s: Sim, at: Island, type: String) -> void:
	if s.siege(at, side) or s.sides[side].steel < Spec.of(type).steel:
		return
	for i in at.pads.size():
		if at.pads[i].b == 0:
			s.place(type, side, at, i)
			return
	s.build(side, at, type) # no building place is free: open ground


## Trenches and houses stand on open ground.
func _dig(s: Sim, at: Island, type: String) -> void:
	if s.t < _dig_t:
		return
	_dig_t = s.t + 20.0
	s.build(side, at, type)


## Returns true when an island still needs a pump. Then all Steel is for the pump. Not while enemy tanks stand there: nobody can build then.
func _build_pumps(s: Sim, mine: Array[Island]) -> bool:
	for one in mine:
		if _count(one, "pump") == 0 and not s.siege(one, side):
			_build(s, one, "pump")
			return true
	return false


func _build_bases(s: Sim, mine: Array[Island]) -> void:
	var me := s.sides[side]
	if s.count(side, "tank") >= 3 and me.steel > 9.0:
		for one in mine:
			if _count(one, "tower") == 0 and _gun_free(s, one):
				_build(s, one, "tower")
				break
	var spare := 10.0 if side == 0 else 0.0 # the player also builds the ship
	if me.steel > 22.0 + spare and me.men > 8.0:
		for one in mine:
			if _count(one, "tower") > 0 and _count(one, "trench") < one.level - side:
				_dig(s, one, "trench")
				break
	if me.steel > 26.0:
		for one in mine:
			var most := 5 if one.job == "hold" and me.steel > 40.0 and (one.id == "kettle" or one.id == _front) else 3
			if _count(one, "tower") < most and _gun_free(s, one) and one.pads.any(func(p: Dictionary) -> bool: return p.b == 0):
				_build(s, one, "tower")
				break
	if me.steel > 45.0:
		for one in mine:
			if _count(one, "tower") > 0 and _count(one, "house") < 1:
				_dig(s, one, "house")
				break
	if me.steel > 34.0:
		for one in mine:
			if _count(one, "factory") == 0:
				_build(s, one, "factory")
				break


## No gun above the limit of the job: it would be silent.
static func _gun_free(s: Sim, at: Island) -> bool:
	return IsleRoles.guns(at) < IsleRoles.limit(s, at)


## The island nearest to the other side becomes a stronghold, and the one that shortens most ways becomes the port.
func _give_jobs(s: Sim, mine: Array[Island]) -> void:
	if s.t < _next_job:
		return
	_next_job = s.t + 10.0
	if jobs != "mix":
		for one in mine:
			if one.job != jobs and one.job_t <= 0.0 and IsleRoles.guns(one) <= IsleRoles.GUNS[jobs] and s.set_job(side, one, jobs) == "":
				_next_job = s.t + JOB_PAUSE
				return
		return
	var front: Island = null
	var near := INF
	for one in mine:
		var gap := IsleRoles.gap_to_foe(s, one, side)
		if gap < near:
			near = gap
			front = one
	_front = front.id if front != null else ""
	if mine.size() >= HOLD_FROM and front.job != "hold" and s.set_job(side, front, "hold") == "":
		_next_job = s.t + JOB_PAUSE
		return
	for one in mine: # an old front island. With many guns it stays strong
		if one.id == "kettle" and side == 1: # the base always stays strong
			continue
		if one.job == "hold" and one.job_t <= 0.0 and (one != front or mine.size() < HOLD_FROM) and IsleRoles.guns(one) <= IsleRoles.GUNS.supply and s.set_job(side, one, "supply") == "":
			_next_job = s.t + JOB_PAUSE
			return
	if mine.size() < PORT_FROM or IsleRoles.port_of(s, side) != null or s.sides[side].steel < 20.0:
		return
	var best: Island = null
	var most := PORT_GAIN
	for one in mine:
		if one == front or one.job != "supply" or IsleRoles.why_not(s, side, one, "port") != "":
			continue
		var gain: float = IsleRoles.after(s, one, "port").others
		if gain > most:
			most = gain
			best = one
	if best != null and s.set_job(side, best, "port") == "":
		_next_job = s.t + JOB_PAUSE


## At the port: what lies there without a use, for what is missing most.
func _trade(s: Sim) -> void:
	var goods: Array = SupplyRules.NAMES.keys()
	var me := s.sides[side]
	goods.sort_custom(func(a: String, b: String) -> bool: return me.get(a) < me.get(b))
	if me.trade_t <= 0.0 and me.get(goods[0]) < TRADE_FOR and me.get(goods[2]) > TRADE_FROM:
		s.trade(side, goods[2], goods[0])


func _build_units(s: Sim, c: Ent, mine: Array[Island]) -> void:
	# a long war becomes harder, so that it ends
	var late: bool = side == 1 and s.t > plan.hunt * 1.5
	var makers: Array[Ent] = [c]
	for b in s.buildings:
		if b.side == side and b.type == "factory" and b.prog >= 1.0:
			makers.append(b)
	var maker := c
	for one in makers:
		if one.queue.size() < maker.queue.size():
			maker = one
	if maker.queue.size() >= 2 or s.t <= _next_order:
		return
	if s.count(side) >= plan.max + (s.t / 120.0 if late else 0.0):
		return
	_next_order = s.t + plan.pace * (0.35 if late and s.sides[side].steel > 150.0 else 1.0)
	s.train(maker, _next_type(s, c, maker))


func _next_type(s: Sim, c: Ent, maker: Ent) -> String:
	var tanks := s.count(side, "tank")
	if maker == c:
		if s.t > plan.grab + 60.0 and tanks > 2 and s.count(side, "lifter") == 0 and not _has_in_queue(c, "lifter"):
			return "lifter"
		if s.count(side, "striker") < minf(4.0, tanks / 3.0):
			return "striker"
	if maker == c and s.sides[side].men < Spec.of("tank").men and s.count(side, "striker") < 6: # a plane needs few people
		return "striker"
	if s.count(side, "soldiers") * 3 < tanks and s.sides[side].men > Spec.of("soldiers").men + 4.0: # people who are left over
		return "soldiers"
	return "gunboat" if s.count(side, "gunboat") * 2 < tanks else "tank"


static func _has_in_queue(maker: Ent, type: String) -> bool:
	return maker.queue.any(func(q: Dictionary) -> bool: return q.type == type)


# ---------- attacks ----------

## Gives units to the leader in waves.
func _plan_ground(s: Sim) -> void:
	var free: Array = s.own_units[side].filter(func(u: Ent) -> bool:
		return not u.led and not u.guard and u.id != _raider and (u.lands() or u.type == "gunboat"))
	var neutral := s.islands.any(func(one: Island) -> bool: return one.owner == -1)
	if s.t > (plan.grab if neutral else _next_wave):
		var keep := 0 if neutral else 1
		if free.size() > keep:
			leader.give(free.slice(keep))
		if not neutral:
			_next_wave = s.t + plan.wave
	leader.alone = neutral or s.t > plan.first


func _ready_strikers(s: Sim) -> Array:
	return s.own_units[side].filter(func(u: Ent) -> bool:
		return u.type == "striker" and u.deck and u.ph == "" and u.ammo >= u.spec.ammo)


func _plan_air(s: Sim, c: Ent) -> void:
	for u: Ent in s.own_units[side].duplicate():
		if u.type == "scout" and u.order.t != "patrol":
			s.order([u], {"t": "patrol"})
	if _next_air < 0.0:
		_next_air = plan.first * 0.8
	if s.t <= _next_air:
		return
	_next_air = s.t + plan.wave * 0.6
	var strikers := _ready_strikers(s)
	var target: Ent = null
	if leader.goal != "" and leader.phase == "attack":
		for b in s.island(leader.goal).buildings:
			if b.side != side and b.type == "tower":
				target = b
				break
	if target == null:
		var seen: Array = (s.own_units[1 - side] + s.own_buildings(1 - side)).filter(func(e: Ent) -> bool:
			return e.hp > 0.0 and e.type != "carrier" and not e.deck and e.dist_to(c) < 1250.0 and s.seen(side, e))
		target = _nearest(seen, c)
	if target != null and not strikers.is_empty():
		s.order(strikers, {"t": "attack", "target": target.id})


## One gunboat hunts the supply boats. It goes for the richest line that no gunboat protects, and stays with it for two raids.
func _raid_barges(s: Sim) -> void:
	if s.t <= _next_raid or s.t <= plan.first:
		_raider_home(s)
		return
	_next_raid = s.t + plan.wave * RAID_PAUSE
	var hunter := _find_raider(s)
	if hunter == null:
		return
	var line := s.island(_line) if _line != "" else null
	if _line_n >= RAIDS or line == null or line.owner != 1 - side or not _open_line(s, line):
		line = _richest_line(s)
		_line_n = 0
	_line = line.id if line != null else ""
	if line == null:
		return
	_line_n += 1
	var boat := SupplyRules.boat_of(s, line)
	s.order([hunter], {"t": "attack", "target": boat.id})
	s.say(1 - side, "Radio", "An enemy gunboat sails for the supply boat of %s." % line.name, boat, "warn")


## After a raid it goes back to its ship. It does not wait at the dock for the next boat.
func _raider_home(s: Sim) -> void:
	var u := s.ent(_raider) if _raider != 0 else null
	var c := s.carrier(side)
	if u != null and not u.led and u.order.t == "idle" and u.dist_to(c) > 160.0:
		s.order([u], {"t": "go", "x": c.x, "z": c.z})


## The same gunboat as long as it lives. A new one comes from the group when the side has two or more.
func _find_raider(s: Sim) -> Ent:
	var old := s.ent(_raider) if _raider != 0 else null
	if old != null and not old.led and not old.guard:
		return old
	_raider = 0
	var boats: Array = s.own_units[side].filter(func(u: Ent) -> bool: return u.type == "gunboat" and not u.guard)
	var free: Array = boats.filter(func(u: Ent) -> bool: return not u.led)
	if free.is_empty() and boats.size() > 1 and leader.phase != "attack":
		free = boats
	if free.is_empty():
		return null
	var best := _nearest(free, s.carrier(side))
	leader.take([best])
	_raider = best.id
	return best


static func _open_line(s: Sim, at: Island) -> bool:
	var boat := SupplyRules.boat_of(s, at)
	return boat != null and boat.side == at.owner and not IsleRoles.guarded(s, at, boat)


func _richest_line(s: Sim) -> Island:
	var best: Island = null
	var most := 0.0
	for one in s.islands:
		if one.owner != 1 - side or not _open_line(s, one):
			continue
		var value := SupplyRules.brings(s, one)
		if value > most:
			most = value
			best = one
	return best


## A group goes for the carrier of the player. Each group is larger than the last one.
func _hunt_player(s: Sim, mine: Array[Island]) -> void:
	if _next_hunt < 0.0:
		_next_hunt = plan.hunt
	if s.t <= _next_hunt:
		return
	var foe := s.carrier(0)
	var army: Array = s.own_units[1].filter(func(u: Ent) -> bool:
		var fights := u.type == "tank" and u.kit != "robots" or u.type == "gunboat"
		return fights and not u.guard and u.id != _raider and (not u.led or leader.phase != "attack") and u.hp > u.hp_max * 0.6)
	var size := mini(22, plan.pack + _hunts * (3 if mine.size() > 7 else 1))
	if army.size() < size + 1:
		_next_hunt = s.t + 15.0
		return
	army.sort_custom(func(a: Ent, b: Ent) -> bool: return a.dist_to(foe) < b.dist_to(foe))
	var pack := army.slice(0, size)
	leader.take(pack)
	_hunts += 1
	_next_hunt = s.t + plan.wave * 1.6
	pack.append_array(_ready_strikers(s).filter(func(u: Ent) -> bool: return u.dist_to(foe) < 1500.0))
	s.order(pack, {"t": "attack", "target": foe.id})
	s.say(0, "Radio", "An enemy group comes for your carrier. Keep units near it.", foe, "warn")


## Cruise missiles, when a scout sees the carrier of the player.
func _fire_rockets(s: Sim, c: Ent) -> void:
	if _next_rocket < 0.0:
		_next_rocket = plan.hunt * 0.9
	if s.t <= _next_rocket:
		return
	var foe := s.carrier(0)
	if foe.dist_to(c) > Rules.UNITS.missile.range or not s.seen(1, foe):
		_next_rocket = s.t + 6.0
		return
	if _rockets_left == 0:
		_rockets_left = plan.salvo
	c.missiles = maxi(c.missiles, 1)
	if s.fire_missile(1, foe.id) == "":
		_rockets_left -= 1
	_next_rocket = s.t + (4.0 if _rockets_left > 0 else plan.wave * 1.1)


## The test player also uses missiles and decoys.
func _play_weapons(s: Sim, c: Ent) -> void:
	if s.missiles.any(func(m: Ent) -> bool: return m.side == 1 and m.dist_to(c) < 220.0):
		s.decoys(0)
	var late := s.t > LATE
	if c.missiles > (3 if late and s.shielded(s.carrier(1)) else 0):
		var tower := _nearest(s.own_buildings(1).filter(func(b: Ent) -> bool:
			return b.hp > 0.0 and b.type == "tower" and b.dist_to(c) < 1200.0), c)
		if tower != null:
			s.fire_missile(0, tower.id)
		elif not s.shielded(s.carrier(1)):
			s.fire_missile(0, s.carrier(1).id)
	if c.missiles < (Rules.MISSILES if late else 2) and c.queue.is_empty() and s.sides[0].steel > (12.0 if late else 25.0):
		s.train(c, "missile")


# ---------- the carrier ----------

## It stays behind its base, and it fights the last battle.
func _move_enemy_carrier(s: Sim, c: Ent) -> void:
	if not s.last_battle and s.t > Rules.LAST_BATTLE:
		s.last_battle = true
		s.version += 1
		s.say(0, "Radio", "The shield of the enemy carrier has failed. It comes to fight you now.", c, "warn")
	var base_lost := s.island("kettle").owner != 1
	if (base_lost or s.last_battle) and s.over == null:
		if not _last:
			_last = true
			if base_lost:
				s.emit("last")
		if c.order.t != "attack" and not s.duel.away and s.t - _last_t > 6.0:
			_last_t = s.t
			s.order([c], {"t": "attack", "target": s.carrier(0).id})
		return
	_last = false
	if _next_sail < 0.0:
		_next_sail = 60.0
	if c.order.t == "attack": # the base is ours again: go back behind it
		s.order([c], {"t": "move", "x": CARRIER_PLACES[_leg].x, "z": CARRIER_PLACES[_leg].y})
	if c.order.t == "idle" and s.t > _next_sail:
		_next_sail = s.t + 100.0
		_leg = (_leg + 1) % 3
		s.order([c], {"t": "move", "x": CARRIER_PLACES[_leg].x, "z": CARRIER_PLACES[_leg].y})


## Without a gun, or with heavy damage, the ship goes away from the fight until the engineers have done their work.
func _must_rest(s: Sim, c: Ent) -> bool:
	var round_says := TorpedoRules.play_round(s)
	if round_says != 0:
		_rests = round_says > 0
		return _rests
	var weak := CarrierRules.gun_rate(c) <= 0.05 or c.hp < c.hp_max * 0.4
	if _rests and not weak and c.hp > c.hp_max * 0.7:
		_rests = false
	elif weak and not s.shielded(s.carrier(1)):
		_rests = true
	return _rests


func _flee(s: Sim, c: Ent) -> void:
	if s.t <= _next_sail:
		return
	_next_sail = s.t + 15.0
	var foe := s.carrier(1)
	var best := REST_POINTS[0]
	var score := -INF
	for p in REST_POINTS:
		var value := foe.dist_xz(p.x, p.y) - c.dist_xz(p.x, p.y) * 0.8
		if c.dist_xz(p.x, p.y) > 200.0 and value > score:
			score = value
			best = p
	s.order([c], {"t": "move", "x": best.x, "z": best.y})


func _move_player_carrier(s: Sim, c: Ent, mine: Array[Island]) -> void:
	var base := s.island("kettle")
	var foe := s.carrier(1)
	if ship_too and (_must_rest(s, c) or s.shielded(foe) and foe.dist_to(c) < 500.0):
		_flee(s, c)
		return
	if base.owner == 0 or s.last_battle:
		if c.order.t != "attack":
			s.order([c], {"t": "attack", "target": s.carrier(1).id})
		return
	if c.order.t != "idle" or s.t <= _next_sail or not SalvageRules.at_work(s).is_empty() and s.t - c.hurt > 10.0:
		return
	var wreck := ShipBrain.next_wreck(s, c) if ship_too and s.t - c.hurt > 20.0 else {}
	if not wreck.is_empty():
		_next_sail = s.t + 20.0
		s.order([c], {"t": "move", "x": wreck.x - 35.0, "z": wreck.z})
		return
	_next_sail = s.t + 60.0
	var front: Island = null
	var near := INF
	for one in mine:
		if one.dist_xz(base.x, base.z) < near:
			near = one.dist_xz(base.x, base.z)
			front = one
	if front != null and front.dist_to(c) > front.r + 140.0:
		s.order([c], {"t": "move", "x": front.x - front.r - 50.0, "z": front.z})
