class_name Sim
extends RefCounted
## The war. It moves in fixed steps, it has its own random numbers, and it does not know nodes or drawing.
## The same level, seed and orders always give the same war.
## The rules are in the other files of this folder. They are static functions that get the Sim as `s`.

const DT := Rules.DT
const STORY := ["capture", "prize", "dead", "refit", "flee", "rescue"] ## events that WarLog hears

var level := "normal"
var numbers: Dictionary ## the row of Rules.LEVELS
var t := 0.0
var over = null ## null, or {win, t}
var sides: Array[Side] = []
var units: Array[Ent] = []
var buildings: Array[Ent] = []
var missiles: Array[Ent] = []
var torps: Array[Ent] = []
var noise: Array[Dictionary] = [] ## noisemakers in the water: id, side, x, z, life
var islands: Array[Island] = []
var wrecks: Array[Dictionary] = [] ## at sea: {id, name, x, z, steel, found: 0 to 1 = empty, known: the player has seen it}. See SalvageRules
var rafts: Array[Dictionary] = [] ## people of lost units who wait for a boat. See SwimRules
var swim := {"n": 0, "call": -99.0, "first": 0, "saved": 0, "lost": 0} ## the same: numbers of the whole war
var nature := {} ## what happens on the islands now. See Nature
var by_id := {} ## id -> Ent. Without units in the carrier, and without torpedoes
var events: Array[Dictionary] = []

var has_jobs := false ## the islands of this war have jobs. False only in an old save
var last_battle := false ## the shield is gone for good
var duel := TorpedoRules.DUEL.duplicate(true) ## the rounds of the last battle. See TorpedoRules
var marks := {} ## id -> time. The camera of a plane sees these enemies
var salvo := {} ## the deck gun fires at a far target: side, target, x, z, left, at
var shells: Array[Dictionary] = [] ## in the air: at, x, z, side
var shots: Array[Dictionary] = [] ## in the air: at, target, dmg, from, side

var story: Array[Dictionary] = [] ## the large moments: {t, do, isle and so on}. See WarLog
var harm := {} ## who hurt the ship of the player in the last attack: type -> damage
var harm_t := -999.0 ## time of the last hit on it
var clock_said := INF ## the last message about the end of the shield: seconds before it
var raid := 0 ## id of the gunboat that opens a war with a player
var rival := {} ## what the enemy commander said to the player, and what waits. See Rival
var notes := {} ## for the UI: the step of the goals. The rules do not read it

var leaders: Array[Leader] = [] ## one for each side that a computer commands
var brains: Array[Brain] = []
var squads: Squads

var nav: Nav ## for boats
var nav_big: Nav ## for carriers

## Goes up when a new target can appear out of nothing. Then all guns look again.
var version := 0
var own_units: Array[Array] = [[], [], []] ## the units of each side, in the order of `units`

var _sky := 1 ## the seed of the weather
var _dice := 1
var _next_id := 1
var _since := 0.0 ## seconds since the last step, from frame()
var _weather := {}
var _weather_t := -1.0
var _seen: Array[Dictionary] = [{}, {}]
var _foe_buildings: Array[Array] = [[], [], []]
var _own_buildings: Array[Array] = [[], [], []]
var _buildings_version := -1
var _by_name := {}


## autoplay: the computer also plays the side of the player, for tests.
## An empty level makes an empty war, only for Save.
func _init(new_level := "normal", new_seed := 1, autoplay := false) -> void:
	if new_level == "":
		return
	level = new_level
	numbers = Rules.LEVELS[level]
	_sky = new_seed
	_dice = new_seed
	squads = Squads.new(self)
	Setup.islands(self)
	make_nav()
	Setup.start(self)
	Nature.start(self)
	leaders.append(Leader.new(self, 1))
	brains.append(Brain.new(self, leaders[0], numbers))
	if autoplay:
		var plan := numbers_of_autoplay()
		leaders.push_front(Leader.new(self, 0))
		brains.append(Brain.new(self, leaders[0], plan))


static func numbers_of_autoplay() -> Dictionary:
	var plan: Dictionary = Rules.LEVELS["normal"].duplicate()
	plan.merge({"pace": 3.0, "grab": 5.0, "first": 60.0, "max": 34.0}, true)
	return plan


func make_nav() -> void:
	nav = Nav.for_margin(islands, 6.0)
	nav_big = Nav.for_margin(islands, 38.0)


# ---------- small helpers ----------

## The random numbers of the war, 0 to 1. The product is a float on purpose: the first version of the game
## was JavaScript, and a war with the same seed must stay the same.
func rnd() -> float:
	_dice = int(float(_dice) * 1103515245.0 + 12345.0) & 0x7fffffff
	return float(_dice) / 2147483647.0


func new_id() -> int:
	_next_id += 1
	return _next_id - 1


func emit(type: String, data := {}) -> void:
	data.type = type
	data.t = t
	events.append(data)
	if data.type in STORY:
		WarLog.hear(self, data)


## A text for the player. at: null, or a thing with x and z.
func say(side: int, who: String, text: String, at = null, kind := "info") -> void:
	if side != 0:
		Rival.hear(self, text, at)
		return
	var place = null
	if at is Vector2:
		place = {"x": at.x, "z": at.y}
	elif at != null:
		place = {"x": at.x, "z": at.z}
	emit("say", {"who": who, "text": text, "at": place, "kind": kind})


## 10 for each second. Work that is not needed in each step uses this.
func ticks() -> int:
	return floori(t * 10.0 + 0.5)


func island(id: String) -> Island:
	if _by_name.is_empty():
		for one in islands:
			_by_name[one.id] = one
	return _by_name.get(id)


## The island under this point, or null. margin: this far from the coast also counts.
func island_at(x: float, z: float, margin := 0.0) -> Island:
	# this runs for each tank in each step, so there is no function call for far islands
	for one in islands:
		var dx := x - one.x
		var dz := z - one.z
		var far := one.reach + margin
		if dx * dx + dz * dz < far * far and one.depth(x, z) > -margin:
			return one
	return null


func weather() -> Dictionary:
	if _weather_t != t:
		_weather = WeatherRules.at(t, _sky)
		_weather_t = t
	return _weather


func ent(id: int) -> Ent:
	return by_id.get(id)


func carrier(side: int) -> Ent:
	return sides[side].carrier


## Both sides shoot at all others. Nobody owns units on side 2.
func foe_units(side: int) -> Array:
	return own_units[1 - side] if side < 2 else units


func foe_buildings(side: int) -> Array:
	_sort_buildings()
	return _foe_buildings[side]


func own_buildings(side: int) -> Array:
	_sort_buildings()
	return _own_buildings[side]


## The lists can hold buildings that are gone (hp 0) until the next change.
func _sort_buildings() -> void:
	if _buildings_version == version:
		return
	_buildings_version = version
	for side in 3:
		_own_buildings[side] = buildings.filter(func(b: Ent) -> bool: return b.side == side)
		_foe_buildings[side] = buildings.filter(func(b: Ent) -> bool: return b.side != side)


# ---------- what a side knows ----------

## Can this side see the thing now?
func seen(side: int, e: Ent) -> bool:
	if e.side == side:
		return true
	if side == 0 and SpotRules.is_marked(self, e):
		return true
	var known = _seen[side].get(e.id)
	if known == null:
		known = _look(side, e)
		_seen[side][e.id] = known
	return known


## Does the player see it now?
func visible(e: Ent) -> bool:
	return seen(0, e)


func _look(side: int, e: Ent) -> bool:
	if Traits.lit(self, side, e):
		return true
	var hidden := Traits.hidden(self, e)
	var far: float = weather().sight * hidden
	for u: Ent in own_units[side]:
		if u.deck:
			continue
		var sight := FlightRules.sight_of(u, e) * far
		if absf(u.x - e.x) < sight and u.dist_to(e) < sight:
			return true
	for b: Ent in own_buildings(side):
		if b.hp > 0.0 and b.dist_to(e) < b.sight * hidden:
			return true
	return false


func _forget_seen() -> void:
	_seen[0].clear()
	_seen[1].clear()


## The enemy carrier has a shield while the enemy holds Kettle.
func shielded(e: Ent) -> bool:
	return e.type == "carrier" and e.side == 1 and not last_battle and island("kettle").owner == 1


func has_prize(side: int, key: String) -> bool:
	return side < 2 and sides[side].prizes.has(key)


func has_pump(place: Island) -> bool:
	for b in place.buildings:
		if b.type == "pump" and b.prog >= 1.0 and b.side == place.owner:
			return true
	return false


## Enemy tanks or soldiers are on the island or at its coast. Nobody can build in a battle. A boat out at sea does not stop the work.
func siege(place: Island, side: int) -> bool:
	for u in units:
		if _besieges(u, place, side):
			return true
	return false


## The nearest of these enemies, or null.
func besieger(place: Island, side: int) -> Ent:
	var best: Ent = null
	for u in units:
		if _besieges(u, place, side) and (best == null or place.dist_to(u) < place.dist_to(best)):
			best = u
	return best


static func _besieges(u: Ent, place: Island, side: int) -> bool:
	return u.side != side and u.lands() and u.base.dmg > 0.0 and place.dist_to(u) < place.r + 25.0


## Number of units, also those on board. type "robots" = only tanks with robots.
func count(side: int, type := "") -> int:
	var n := 0
	for u: Ent in own_units[side]:
		if u.type in ["carrier", "robot"] or u.type == "barge" and type != "barge": # supply boats belong to their island
			continue
		n += _counts(u, type)
		if u.slung != null:
			n += _counts(u.slung, type)
	var ship := carrier(side)
	for u in ship.bay:
		n += _counts(u, type)
	for u in ship.out:
		n += _counts(u, type)
	return n


func _counts(u: Ent, type: String) -> int:
	return 1 if type == "" or u.type == type or u.kit == type else 0


func queued(side: int) -> int:
	var n := 0
	for item: Dictionary in carrier(side).queue:
		if item.type != "missile":
			n += 1
	for b in buildings:
		if b.side == side:
			n += b.queue.size()
	return n


## The largest number of units, so that the computer can keep up. Manpower is the real limit.
func cap(_side: int) -> int:
	return SupplyRules.MOST


# ---------- units come and go ----------

func make_unit(type: String, side: int, x: float, z: float, a: float) -> Ent:
	var u := Ent.new()
	var d := Spec.of(type)
	u.id = new_id()
	u.type = type
	u.side = side
	u.x = x
	u.z = z
	u.a = a
	u.ta = a
	u.hp = d.hp
	u.hp_max = d.hp
	u.r = d.r
	u.cd = rnd()
	u.home = Vector2(x, z)
	u.sight = d.sight
	u.air = d.air
	u.ammo = d.ammo
	u.bots = IslandRules.ROBOTS if type == "tank" else 0.0
	u.set_kit(Rules.KITS[type].keys()[0] if Rules.KITS.has(type) else "")
	u.snapshot()
	return u


func add_unit(type: String, side: int, x: float, z: float, a: float) -> Ent:
	var u := make_unit(type, side, x, z, a)
	join(u)
	return u


## The unit is on the map from now on.
func join(u: Ent) -> void:
	units.append(u)
	own_units[u.side].append(u)
	by_id[u.id] = u
	version += 1


## The unit leaves the map, but it is not destroyed.
func leave(u: Ent) -> void:
	units.erase(u)
	own_units[u.side].erase(u)
	by_id.erase(u.id)


## Puts a building on one of the building places of an island. Returns null when it cannot. free: at the start of the war.
func place(type: String, side: int, at: Island, pad: int, free := false) -> Ent:
	if pad < 0 or pad >= at.pads.size() or at.pads[pad].b != 0:
		return null
	var x: float = at.pads[pad].x
	var z: float = at.pads[pad].z
	return place_at(type, side, at, x, z, SiteRules.facing(at, x, z), free, pad)


## Puts a building anywhere on an island. a: the direction it faces. SiteRules.why_not() tells if the ground is good, this does not.
func place_at(type: String, side: int, at: Island, x: float, z: float, a: float, free := false, pad := -1) -> Ent:
	var d := Spec.of(type)
	if not free:
		if at.owner != side or sides[side].steel < d.steel or sides[side].men < d.men or siege(at, side):
			return null
		sides[side].steel -= d.steel
		sides[side].men -= d.men
	var b := Ent.new()
	b.id = new_id()
	b.kind = "building"
	b.type = type
	b.side = side
	b.x = x
	b.z = z
	b.a = a
	b.hp_max = Traits.strength(at.id, d.hp)
	b.hp = b.hp_max if free else b.hp_max * 0.2
	b.prog = 1.0 if free else 0.0
	b.r = SiteRules.RADIUS.get(type, 8.0)
	b.sight = Traits.sight(at.id, SiteRules.SIGHT.get(type, 125.0))
	b.known = side == 0
	b.island = at.id
	b.pad = pad
	b.set_kit("aa" if type == "flak" else "")
	b.snapshot()
	at.buildings.append(b)
	SiteRules.count_pads(at)
	buildings.append(b)
	by_id[b.id] = b
	version += 1
	if not free:
		emit("place", {"id": b.id, "side": side})
	return b


# ---------- the factory ----------

## Starts to build a unit. maker: the carrier or a factory. Returns "" or the reason why not.
func train(maker: Ent, type: String) -> String:
	var side := sides[maker.side]
	var d := Spec.of(type)
	var men := RefitRules.men_for(self, maker.side, type) if maker.kind != "building" else d.men
	var fuel := RefitRules.fuel_for(self, maker.side, type) if maker.kind != "building" else d.fuel
	if type == "barge":
		return "Each island with a supply depot has its own supply boat."
	if type == "missile" and maker.kind != "building" and RefitRules.has(self, maker.side, "launcher") <= 0.0:
		return MissileRules.NO_LAUNCHER
	if type != "missile" and d.air > 0.0 and maker.kind == "building":
		return "Only the carrier builds aircraft."
	if type == "missile" and maker.kind == "building":
		return "Only the carrier builds missiles."
	if maker.queue.size() >= 6:
		return "This queue is full."
	if type == "missile":
		var coming := maker.queue.filter(func(q: Dictionary) -> bool: return q.type == type).size()
		if maker.missiles + coming >= Rules.MISSILES:
			return "The carrier can store %d missiles." % Rules.MISSILES
	elif count(maker.side) + queued(maker.side) >= cap(maker.side):
		return "You cannot have more than %d units." % SupplyRules.MOST
	if side.steel < d.steel:
		return "You need %d Steel." % d.steel
	if side.men < men:
		return "You need %d Manpower." % men
	if side.fuel < fuel:
		return "You need %d Fuel." % fuel
	side.steel -= d.steel
	side.men -= men
	side.fuel -= fuel
	maker.queue.append({"type": type, "men": men, "fuel": fuel, "left": d.time, "kit": _kit_for_new(maker.side, type)})
	return ""


## The player chooses the weapons. The enemy mixes them.
func _kit_for_new(side: int, type: String) -> String:
	if not Rules.KITS.has(type):
		return ""
	var luck := rnd() if side == 1 else 1.0
	if type == "tank" and IslandRules.wants_robots(self, side):
		return "robots"
	if side == 0:
		return sides[0].kit[type]
	var kits: Array = Rules.KITS[type].keys()
	if luck < 0.2:
		return kits[1]
	if luck < 0.35 and type != "striker":
		return kits[2] if kits.size() > 2 else ""
	return kits[0]


func cancel(maker: Ent, i: int) -> String:
	if i < 0 or i >= maker.queue.size():
		return "There is nothing to cancel."
	var d := Spec.of(maker.queue[i].type)
	sides[maker.side].steel += d.steel
	sides[maker.side].men += maker.queue[i].get("men", d.men)
	sides[maker.side].fuel += maker.queue[i].get("fuel", d.fuel)
	maker.queue.remove_at(i)
	return ""


## Weapons for new units, and for the units that are on the carrier.
func set_kit(side: int, type: String, kit: String) -> String:
	if not Rules.KITS.has(type) or not Rules.KITS[type].has(kit):
		return "This unit cannot use that."
	var ship := carrier(side)
	var was: String = sides[side].kit[type]
	sides[side].kit[type] = kit
	var here: Array[Ent] = ship.bay + ship.out
	for u: Ent in own_units[side]:
		if u.deck:
			here.append(u)
	var changed := 0
	for u in here:
		if u.type != type or u.kit == kit:
			continue
		# robots: one tank at a time. A tank with robots gets a gun when you choose the same gun again
		if kit == "robots" and changed > 0 or u.kit == "robots" and was != kit:
			continue
		u.set_kit(kit)
		u.bots = IslandRules.ROBOTS
		if u.spec.ammo > 0.0:
			u.ammo = 0.0
		changed += 1
	for item: Dictionary in ship.queue:
		if item.type == type:
			item.kit = kit
	version += 1
	return ""


## More or less power for a system. When no power is free, it comes from the system that has the most.
func set_power(side: int, key: String, by: int) -> bool:
	return CarrierRules.set_power(carrier(side), key, by)


## Goes to the next unit in the queue of a carrier or a factory. A yard ship builds the first two at the same time.
func produce(maker: Ent) -> void:
	var refit := sides[maker.side].refit if maker.kind == "unit" else null
	var k := 1.0
	if refit != null and refit.role == "yard" and maker.queue.size() > 1:
		k = lerpf(1.0, RefitRules.ROLE_YARD, refit.part) / 2.0
		_produce_one(maker, 1, k)
	if not maker.queue.is_empty():
		_produce_one(maker, 0, k)


func _produce_one(maker: Ent, i: int, k: float) -> void:
	var item: Dictionary = maker.queue[i]
	if item.type == "missile" and not RefitRules.stands(self, maker.side, "launcher"): # it was destroyed
		cancel(maker, i)
		return
	var speed := 2.0 if item.type == "missile" and has_prize(maker.side, "missiles") else 1.0
	item.left -= DT * speed * Traits.build_speed(maker) * maker.ship.get("build", 1.0) * k
	if item.left > 0.0:
		return
	maker.queue.remove_at(i)
	if item.type == "missile":
		maker.missiles += 1
		emit("made", {"id": 0, "side": maker.side, "unit": "missile"})
		return
	var x := maker.x
	var z := maker.z
	if maker.kind == "building":
		var at := island(maker.island)
		if item.type == "tank":
			x += (at.x - maker.x) * 0.4
			z += (at.z - maker.z) * 0.4
		else:
			x = at.dock_at.x + (rnd() - 0.5) * 12.0
			z = at.dock_at.y + (rnd() - 0.5) * 12.0
	var u := add_unit(item.type, maker.side, x, z, maker.a)
	if item.kit != "":
		u.set_kit(item.kit)
		u.ammo = u.spec.ammo
	if maker.kind == "unit":
		if u.flies:
			FlightRules.to_deck(self, u)
		elif not CarrierRules.to_bay(self, u):
			leave(u)
			u.aboard = true
			maker.out.append(u)
	sides[maker.side].built += 1
	if maker.rally != null:
		order([u], {"t": "move", "x": maker.rally.x, "z": maker.rally.y})
	emit("made", {"id": u.id, "side": maker.side, "unit": item.type})


# ---------- orders. The work is in orders.gd ----------

func order(list: Array, what: Dictionary, add := false) -> void:
	Orders.give(self, list, what, add)


func command(side: int, list: Array, x: float, z: float, target: Ent = null, add := false) -> String:
	return Orders.command(self, side, list, x, z, target, add)


## to: null = the best free place, or a Vector2. a: the direction it faces, or null = to the sea.
func build(side: int, at: Island, type: String, to = null, a = null) -> String:
	return Orders.build(self, side, at, type, to, a)


## "" or the reason why this side cannot build one more of this type here now. The place does not count.
func why_no_build(side: int, at: Island, type: String) -> String:
	return Orders.why_no_build(self, side, at, type)


## The job of an island: supply, hold or port. Returns "" or the reason why not.
func set_job(side: int, at: Island, job: String) -> String:
	return IsleRoles.set_job(self, side, at, job)


## The port of this side gives another good for one that is too much. Returns "" or the reason why not.
func trade(side: int, give: String, want: String) -> String:
	return SupplyRules.trade(self, side, give, want)


## The good place next to this point: [x, z, a, why not]. a: null = to the sea. reach: how many metres it may move.
func fit_place(at: Island, type: String, x: float, z: float, a, reach: float) -> Array:
	return SiteRules.near(at, type, x, z, a, reach)


## The autopilot of the player carrier.
func sail_to(x: float, z: float) -> String:
	return Orders.sail_to(self, x, z)


## Sends units out of the bay. No type: all. With a type (or "robots"): one unit. Returns how many.
func launch(side: int, type := "") -> int:
	return CarrierRules.launch(self, side, type)


func fire_missile(side: int, target_id: int) -> String:
	return MissileRules.fire(self, side, target_id)


## A missile that flies to a place. any: it also hits an enemy on its way.
func steer_missile(side: int, x: float, z: float, any := false) -> String:
	return MissileRules.fire_at_place(self, side, x, z, any)


func decoys(side: int) -> bool:
	return MissileRules.decoys(self, side)


func fire_torp(side: int, a: float) -> String:
	return TorpedoRules.fire(self, side, a)


func drop_noise(side: int) -> bool:
	return TorpedoRules.drop_noise(self, side)


## The deck gun fires at a far target that a plane sees.
func spot_fire(side: int, id: int) -> String:
	return SpotRules.fire(self, side, id)


## An order for the crew. what: repair ("" or a system), fire (free target hold), ready ("" or a type of aircraft)
func crew_order(what: String, value: String) -> String:
	return CrewRules.order(self, what, value)


## A new person for a dead one of this job.
func hire(job: String) -> String:
	return CrewRules.hire(self, job)


## This person learns another job. "" or the reason why not.
func change_job(who: int, job: String) -> String:
	return CrewRules.change_job(self, who, job)


## Sends the unit that is first at these people from a lost unit. id: of a row in rafts
func rescue(id: int) -> String:
	return SwimRules.send(self, id)


func take_hand(u: Ent) -> String:
	return HandRules.take(self, u)


func free_hand(u: Ent) -> void:
	HandRules.free_unit(self, u)


# ---------- time ----------

## Each picture: moves only the things that the player controls.
func frame(dt: float) -> void:
	if over != null or dt <= 0.0:
		return
	HandRules.frame(self, dt)
	_since += dt


## 0 to 1: how far the picture is between the last step and the next one.
func alpha() -> float:
	return clampf(_since / DT, 0.0, 1.0)


## One fixed step of the war.
func step() -> void:
	if over != null:
		return
	# without pictures (tests), the driven units still have to move
	if _since < DT * 0.5:
		frame(DT - _since)
	_since = maxf(0.0, _since - DT)
	_forget_seen()
	_snapshot()

	var before: String = weather().id
	t += DT
	var now: String = weather().id
	if now != before and WeatherRules.NEWS.has(now):
		say(0, "", WeatherRules.NEWS[now], null, "warn")

	Combat.step_shots(self)
	for i in 2:
		sides[i].trade_t = maxf(0.0, sides[i].trade_t - DT)
		sides[i].steel += SupplyRules.ON_BOARD.steel / 60.0 * _trickle(i) * DT
		sides[i].fuel += SupplyRules.ON_BOARD.fuel / 60.0 * _trickle(i) * DT
		sides[i].men += SupplyRules.ON_BOARD.men / 60.0 * _trickle(i) * DT
		produce(sides[i].carrier)
		CarrierRules.step_bay(self, sides[i].carrier)
	for b: Ent in buildings.duplicate():
		if b.hp > 0.0:
			BuildingRules.step(self, b)
	for u: Ent in units.duplicate():
		if u.hp > 0.0:
			_step_unit(u)
	for m: Ent in missiles.duplicate():
		if m.hp > 0.0:
			MissileRules.step(self, m)
	SpotRules.step(self)
	if over == null:
		TorpedoRules.step(self)
	GroundRules.spread(self)
	FlightRules.deck_radio(self)
	IslandRules.step(self)
	Nature.step(self)
	CrewRules.step(self)
	SwimRules.step(self)
	SalvageRules.step(self)
	RefitRules.step(self)
	if ticks() % 5 == 0:
		_think()
	HandRules.ride_deck(self, alpha())


func _trickle(side: int) -> float:
	return numbers.trickle * (1.0 + numbers.late * clampf((t - Rules.LATE) / Rules.LATE, 0.0, 1.0)) if side == 1 else 1.0


## The slow part of the war: two times each second.
func _think() -> void:
	_forget_seen()
	_scout()
	for leader in leaders:
		leader.think()
	for brain in brains:
		brain.think()
	squads.step()
	WarLog.step(self)


## Remember what the player has seen.
func _scout() -> void:
	for b in buildings:
		if not b.known and seen(0, b):
			b.known = true
	var far: float = weather().sight
	for one in islands:
		if one.owner != 0 and not _player_near(one, far):
			continue
		if one.known == null:
			for b in one.buildings:
				b.known = true
			emit("found", {"island": one.id})
		one.known = one.owner
		one.known_job = IsleRoles.active(self, one) if one.owner >= 0 else ""
		one.seen_t = t


func _player_near(one: Island, far: float) -> bool:
	for u: Ent in own_units[0]:
		if u.deck:
			continue
		if one.dist_to(u) < FlightRules.sight_of_land(u) * far + one.r * 0.4:
			return true
	return false


func _snapshot() -> void:
	for u in units:
		u.snapshot()
	for m in missiles:
		m.snapshot()
	for b in buildings:
		b.pta = b.ta
	for torp in torps:
		torp.snapshot()


func _step_unit(u: Ent) -> void:
	if u.flies and not u.long_air and has_prize(u.side, "fuel"):
		u.long_air = true
		u.refresh_spec()
	u.cd -= DT
	if not u.live:
		u.v = 0.0
	if u.type == "robot":
		IslandRules.step_robot(self, u)
		return
	if u.kit == "robots":
		IslandRules.step_robot_tank(self, u)
	Orders.step_route(self, u)
	if u.flies:
		FlightRules.step(self, u)
	elif u.type == "carrier":
		CarrierRules.step(self, u)
	else:
		GroundRules.step(self, u)
		if u.type == "soldiers":
			InfantryRules.step(self, u)
