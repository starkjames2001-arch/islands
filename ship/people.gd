class_name ShipPeople
extends Node3D
## The people on the ship of the player, in the coordinates of the ship. CrewRules says who goes where and when. Here each person gets
## a body, a work place that belongs to nobody else, a way along ShipPlan, and small things to do.
## A body always walks on from the place where it is, so it never jumps, also when the rules change their mind.

const NEAR := 2.5 ## the player can talk to people from this distance
const FAR_OUT := 130.0 ## people on the open decks are drawn from this distance
const LANE := 4.0 ## the runway, see docs/SHIP.md
const LANE_HALF := 4.2
const TURN := 7.0
const OFF := 0.42 ## a step to the side

## Pilots who are ready wait here, near the aircraft: [x, z, heading]
const PILOTS := [[-14.0, -3.0, 0.4], [-12.3, -2.4, 2.9], [-9.6, -3.2, 0.2], [-8.0, -2.7, 3.3]]
const DRILL := [["pushup", 9.0], ["stand", 3.0], ["squat", 9.0], ["stand", 2.0], ["jack", 8.0], ["hips", 5.0], ["aim", 7.0], ["guard", 6.0]]
## What people do at a work place: [act, seconds]
const DOES := {
	"work": [["work", 9.0], ["gauge", 6.0], ["work", 7.0], ["wipe", 4.5], ["pad", 7.0], ["gauge", 5.0], ["wrench", 8.0]],
	"stand": [["stand", 6.0], ["fold", 7.0], ["pad", 7.0], ["behind", 7.0], ["hips", 6.0], ["drink", 8.0], ["wipe", 4.0]],
	"look": [["look", 7.0], ["behind", 8.0], ["stand", 5.0], ["look", 6.0], ["pad", 5.0]],
	"sit": [["type", 9.0], ["sit", 5.0], ["type", 11.0], ["sit", 4.0]],
	"eat": [["eat", 14.0], ["sit", 5.0], ["eat", 9.0]],
	"lie": [["sleep", 60.0]],
	"repair": [["wrench", 7.0], ["work", 8.0], ["wrench", 9.0], ["gauge", 3.0]],
	"shoot": [["load", 12.6], ["work", 5.0], ["load", 8.4]],
	"deck_gun": [["work", 6.0], ["look", 4.0], ["work", 7.0]],
	"plane": [["work", 6.0], ["wrench", 7.0], ["pad", 4.0], ["work", 5.0]],
	"guard": [["guard", 14.0], ["stand", 5.0], ["guard", 11.0], ["fold", 6.0]],
	"ready": [["helmet", 11.0], ["fold", 7.0], ["helmet", 9.0], ["hips", 6.0], ["stand", 5.0]],
	"rest": [["doze", 16.0], ["sit", 7.0], ["eat", 8.0]],
	"free": [["drink", 9.0], ["fold", 8.0], ["stand", 6.0], ["hips", 5.0]],
	"hurt": [["lie", 30.0]],
	"fire": [["spray", 20.0]],
	"build": [["weld", 9.0], ["hammer", 5.0], ["weld_low", 8.0], ["measure", 5.0], ["weld", 7.0], ["plan", 5.0], ["hammer", 6.0], ["wrench", 5.0]],
	"open": [["weld", 11.0], ["hammer", 3.0]],
	"fetch": [["lift", 30.0]],
}
const TORCHES := 3 ## so many welders at one time have sparks and a light
const URGENT := ["fire", "repair", "carried", "unit", "build"]
const CHATTY := ["stand", "fold", "hips", "behind", "drink", "sit", "eat", "helmet", "pad"]


## One person with its body and its way.
class Walker:
	var p: Person
	var body: ShipFigure
	var line := PackedVector3Array() ## the way: corners
	var names := PackedStringArray() ## the point of ShipPlan at each corner, or ""
	var long := PackedFloat32Array() ## metres from the start to each corner
	var s := 0.0 ## metres that are done
	var i := 1 ## the next corner
	var goal := "" ## the key of the work place, for example "deck 3"
	var turn := 0.0 ## heading at the end of the way
	var what := "stand" ## stand sit lie work look eat: the work place at the end
	var final := true ## stops at the end of the way
	var at := Vector3.ZERO
	var a := 0.0 ## heading
	var v := 0.0
	var off := Vector2.ZERO ## steps aside
	var want_off := 0.0
	var top := INF ## not faster than the person in front
	var push := Vector2.ZERO
	var next := 0 ## the next small thing to do
	var left := 0.0 ## seconds until then
	var mate := -1 ## talks with this person
	var bearer := -1 ## who carries this person
	var carries := -1 ## carries this person
	var late := 0.0 ## seconds since the rules say that this person is there
	var shown := false
	var got := "" ## material from the dock: "" box sheet
	var skipped := 0.0 ## time without a new pose
	var greet := 0.0

	func done() -> bool:
		return s >= long[-1] - 0.01


var sim: Sim
var walkers: Array[Walker] = []
var inside: ShipInside ## the rooms: people take the light of the room where they are
var rooms: Variant = null ## null: the people decide alone what can be seen. Or a list of room ids: only people in these rooms are shown
var partner: Person ## talks with the player
var clock := 0.0
var count := 0 ## people in the picture now, for tests

var _spots := {} ## key of a work place -> number of the walker
var _extra := {} ## place -> more places to stand, when all posts are taken
var _rng := RandomNumberGenerator.new() ## not the numbers of the war
var _eye := Transform3D()
var _feet := Vector3(0, -99, 0) ## of the player
var _busy_lane := false
var _held := 0.0
var _frame := 0
var _clouds := MultiMesh.new() ## white powder of the extinguishers
var _puffs: Array[Vector4] = [] ## place and age
var _flies := PackedVector3Array()
var _puff_in := 0.0
var _torches: Array[Node3D] = [] ## sparks and light, for the welders that the player sees
var _fit := -1 ## the version of ShipFit that the people know


func _init() -> void:
	_clouds.transform_format = MultiMesh.TRANSFORM_3D
	_clouds.mesh = Kit.new().box(0.2, 0.2, 0.2, 0, -0.1, 0, 0xe8eef0).mesh()
	_clouds.instance_count = 48
	_clouds.visible_instance_count = 0
	var m := MultiMeshInstance3D.new()
	m.multimesh = _clouds
	m.material_override = Models.material()
	m.custom_aabb = AABB(Vector3(-60, -10, -20), Vector3(120, 50, 40))
	add_child(m)
	for i in TORCHES:
		_torches.append(_torch())
		add_child(_torches[-1])
	_puffs.resize(48)
	_flies.resize(48)
	for i in 48:
		_puffs[i] = Vector4(0, 0, 0, 9)


func setup(new_sim: Sim) -> void:
	sim = new_sim
	partner = null
	ShipFit.update(sim)
	_fit = ShipFit.version
	_extra.clear()
	_spots.clear()
	var crew := sim.sides[0].crew
	var n := crew.people.size() if crew != null else 0
	while walkers.size() > n:
		walkers.pop_back().body.free()
	for i in n:
		if i == walkers.size():
			var w := Walker.new()
			w.body = ShipFigure.new()
			add_child(w.body)
			walkers.append(w)
		walkers[i].p = null
	for i in n:
		_arrive(i, crew.people[i])


## A person who was not here before stands at once at the right place.
func _arrive(i: int, p: Person) -> void:
	var w := walkers[i]
	w.p = p
	w.body.setup(p)
	_free(i)
	w.bearer = -1
	w.carries = -1
	w.mate = -1
	w.got = ""
	w.body.load = ""
	w.next = p.id * 3
	w.left = 0.0
	w.push = Vector2.ZERO
	w.off = Vector2.ZERO
	w.v = 0.0
	w.late = 0.0
	var from := door_of(_where(p, p.place))
	w.line = PackedVector3Array([ShipPlan.POINTS[from], ShipPlan.POINTS[from]])
	w.names = PackedStringArray([from, from])
	w.long = PackedFloat32Array([0.0, 0.0])
	w.s = 0.0
	w.i = 1
	w.goal = ""
	w.at = w.line[0]
	_choose(i)
	if p.to != "":
		w.s = w.long[-1] * p.walk
	else:
		w.s = w.long[-1]
	_place(w, 1.0)
	if w.done():
		w.a = w.turn
	_behave(i, 0.0)
	w.body.animate(0.01)
	w.body.cut()
	w.body.animate(0.01)


static func place_of(place: String) -> Dictionary:
	return ShipPlan.PLACES[place]


## Where people come in. They stay in the passage before a room that is locked.
static func door_of(place: String) -> String:
	return "passage" if ShipFit.shut(place) else place_of(place)["in"]


## The place of the body. The rules say "sick_bay" and mean the beds of the sick bay, where it stands now. Without it, the hurt lie in the cabins.
func _where(p: Person, place: String) -> String:
	if place == "sick_bay" and p.task in ["heal", "carried"]:
		var room := ShipFit.room_with("sick_bay")
		return room if room != "" else "cabins"
	if place == "cabins" and p.task == "rest" and p.id % 4 == 1 and ShipFit.room_with("bunks") != "":
		return ShipFit.room_with("bunks")
	return place


# ---------- each picture ----------

## dt: seconds of the war, also when the time runs faster. eye: the camera in the coordinates of the ship.
func sync(dt: float, eye: Transform3D) -> void:
	var crew := sim.sides[0].crew
	if crew == null or walkers.size() > crew.people.size():
		if crew != null:
			setup(sim)
		return
	while walkers.size() < crew.people.size(): # new people come on board
		var w := Walker.new()
		w.body = ShipFigure.new()
		add_child(w.body)
		walkers.append(w)
		_arrive(walkers.size() - 1, crew.people[walkers.size() - 1])
	ShipFit.update(sim)
	if _fit != ShipFit.version:
		_fit = ShipFit.version
		_extra.clear()
	clock += dt
	_frame += 1
	_eye = eye
	_feet = eye.origin - Vector3(0, 1.7, 0)
	_busy_lane = _runway_in_use()
	count = 0
	if partner != null:
		_held += dt
		var w := _walker(partner)
		if w == null or not partner.alive() or w.at.distance_to(_feet) > 3.6 or partner.task in URGENT and _held > 5.0:
			partner = null
	for i in walkers.size():
		var w := walkers[i]
		if w.p != crew.people[i]:
			_arrive(i, crew.people[i])
		_choose(i)
		if (_frame + i) % 3 == 0:
			_look_out(i)
		_move(i, dt)
		_behave(i, dt)
	for i in walkers.size():
		var w := walkers[i]
		if w.bearer >= 0 and walkers[w.bearer].body.load == "man":
			_on_shoulders(w, walkers[w.bearer])
		_show(i, dt)
	_powder(dt)
	_weld(dt)


func _runway_in_use() -> bool:
	for u: Ent in sim.own_units[0]:
		if u.plane and (u.deck and u.ph != "" or not u.deck and u.app == 2):
			return true
	return false


# ---------- where to ----------

## The work place that fits to what the rules say now. A new one = a new way from here.
func _choose(i: int) -> void:
	var w := walkers[i]
	var p := w.p
	if not p.alive():
		if w.goal != "dead":
			_drop_load(i)
			_stop_here(i, "dead")
		return
	if CrewRules.away(sim, p):
		_drop_load(i)
		_free(i)
		w.goal = "away"
		return
	if w.goal == "away": # back from the unit: next to the aircraft, or in the dock
		_arrive_from_unit(i)
	if p.task == "carried" and w.bearer < 0:
		if w.goal != "waits":
			_stop_here(i, "waits")
		_call_bearer(i)
		if w.bearer >= 0 or p.place != p.goal:
			return
	if w.bearer >= 0: # the other one brings this person
		_check_bearer(i)
		return
	if w.carries >= 0:
		return
	var place := _where(p, p.to if p.to != "" else p.place)
	var last := p.to == "" or p.to == p.goal
	if p.task == "rest" and p.to == "" and place == "cabins" and _hungry(p):
		place = "mess"
	var kind := _kind(p) if last else "pass"
	if p.task != "build":
		w.got = ""
	elif w.final and w.done() and w.goal.contains("fetch"): # what the hands took from the heap comes along
		w.got = "sheet" if (p.id + int(clock / 40.0)) % 2 else "box"
	var key := _key(place, kind)
	if w.goal == key and (kind != "plane" or not w.done() or _still_there(w)):
		return
	_free(i)
	w.goal = key
	w.mate = -1
	w.left = 0.0
	w.late = 0.0
	w.final = last
	if not last:
		_go(w, door_of(place), PackedVector3Array())
		w.what = "stand"
		return
	_go_to_post(i, place, kind)


## The name of a goal. In the rooms for shipbuilding a new look is a new goal: other furniture has other work places.
static func _key(place: String, kind: String) -> String:
	if place in ["sick_bay", "workshop"]:
		return "%s %s, %s" % [place, kind, ShipFit.solid(place)]
	return "%s %s" % [place, kind]


## In turns, one third of the people who rest are in the mess.
func _hungry(p: Person) -> bool:
	return fposmod(clock / 100.0 + p.id * 0.37, 1.0) < 0.38


## Which kind of work place this person needs.
func _kind(p: Person) -> String:
	match p.task:
		"fuel", "arm":
			return "plane %d" % p.target
		"unit":
			return "unit %d" % p.unit
		"fire":
			return "fire"
		"carried":
			return "heal"
		"build":
			return "fetch" if p.target == 1 and p.thing != "hull" else "build " + p.thing
		"repair", "shoot", "heal", "drill", "ready", "guard", "rest", "safe":
			return p.task
	return "watch"


## Better kinds of posts first.
const LIKES := {
	"repair": ["work", "stand"], "shoot": ["work", "look", "stand"], "heal": ["lie", "sit"], "drill": ["stand", "work"], "ready": ["stand", "work", "sit"],
	"guard": ["look", "stand"], "rest": ["lie", "eat", "sit", "stand"], "safe": ["stand", "sit"], "watch": ["work", "sit", "look", "stand"],
}


func _go_to_post(i: int, place: String, kind: String) -> void:
	var w := walkers[i]
	var home := place_of(place)
	var posts: Array = ShipFit.posts(place)
	if kind.begins_with("build") and ShipFit.looks.has(w.p.thing):
		var spots := ShipSites.spots(w.p.thing)
		for k in spots.size():
			if not _spots.has("site %s %d" % [w.p.thing, k]):
				_take(i, "site %s %d" % [w.p.thing, k], spots[k].at, spots[k].turn, "build", place, spots[k].way)
				return
	if kind == "fetch":
		for k in ShipSites.PILE.size():
			var q: Array = ShipSites.PILE[k]
			if not _spots.has("pile %d" % k):
				_take(i, "pile %d" % k, Vector3(q[0], ShipPlan.HOLD, q[1]), q[2], "fetch", "dock")
				return
	if ShipFit.shut(place):
		for k in 6: # they wait in the passage
			if not _spots.has("passage %d" % k):
				_take(i, "passage %d" % k, Vector3(-42.4 + k * 1.9, ShipPlan.MAIN, 0.62 if k % 2 else -0.62), k * 1.3, "stand", place)
				return
		_go(w, "passage", PackedVector3Array())
		return
	var u: Ent = null
	if kind.begins_with("plane") or kind.begins_with("unit"):
		u = CrewRules._unit(sim, int(kind.get_slice(" ", 1)))
	if place == "deck" and u != null and u.flies and not u.below:
		for k in 4: # at the side of the aircraft, away from the runway
			var spot := "air %d %d" % [u.id, k]
			if _spots.has(spot):
				continue
			var side := 1.0 if absf(u.lz + 2.7 - LANE) > absf(u.lz - 2.7 - LANE) else -1.0
			if kind.begins_with("plane"):
				side = 1.0 if u.lz < LANE else -1.0
			var z := u.lz + side * (2.3 if k < 2 else 2.9)
			if absf(z - LANE) < LANE_HALF:
				z = u.lz - side * 2.3
			var x: float = u.lx + ([1.6, -1.4, 0.3, -2.8] if kind.begins_with("plane") else [1.2, 0.0, -1.0, 2.0])[k]
			_take(i, spot, Vector3(clampf(x, -29.5, 29.5), ShipPlan.FLIGHT, clampf(z, -13.8, 13.8)), PI / 2 if u.lz > z else -PI / 2, "plane", place)
			return
	if kind == "fire":
		var f := fire_at(place)
		var from: Vector3 = ShipPlan.POINTS[home["in"]]
		var base := Vector2(from.x - f.x, from.z - f.z).angle()
		for k in 8:
			var spot := "%s fire %d" % [place, k]
			if _spots.has(spot):
				continue
			var a: float = base + [0.0, 0.62, -0.62, 1.15, -1.15, 0.3, -0.3, 1.6][k]
			var far := 2.1 if k < 5 else 3.1
			var at := _inside(place, Vector3(f.x + cos(a) * far, from.y, f.z + sin(a) * far))
			_take(i, spot, at, Vector2(f.x - at.x, f.z - at.z).angle(), "fire", place)
			return
	if place == "dock" and kind.begins_with("unit"): # at the door of the tank
		for k in 4:
			var spot := "dock tank %d" % k
			if not _spots.has(spot):
				_take(i, spot, Vector3(-20.0 + k * 1.3, ShipPlan.HOLD, 6.6), PI / 2, "stand", place)
				return
	if place == "deck" and kind == "ready":
		for k in PILOTS.size():
			if not _spots.has("deck pilot %d" % k):
				_take(i, "deck pilot %d" % k, Vector3(PILOTS[k][0], ShipPlan.FLIGHT, PILOTS[k][1]), PILOTS[k][2], "stand", place)
				return
	var likes: Array = LIKES.get(kind, LIKES.watch)
	var best := -1
	var least := INF
	for k in posts.size():
		if _spots.has("%s %d" % [place, k]):
			continue
		var like := likes.find(posts[k][3])
		var cost := like * 10.0 if like >= 0 else 100.0 if posts[k][3] in ["lie", "sit"] else 60.0
		cost += float((k + w.p.id) % posts.size()) * 0.5
		if cost < least:
			least = cost
			best = k
	if best >= 0 and (least < 60.0 or kind == "heal"):
		var q: Array = posts[best]
		_take(i, "%s %d" % [place, best], Vector3(q[0], ShipPlan.POINTS[home["in"]].y, q[1]), q[2], q[3], place)
		return
	var more := _more(place)
	for k in more.size():
		if not _spots.has("%s more %d" % [place, k]):
			_take(i, "%s more %d" % [place, k], more[k], w.p.id * 2.4, "stand", place)
			return
	_go(w, door_of(place), PackedVector3Array())


func _still_there(w: Walker) -> bool:
	var u := sim.ent(w.p.target)
	return u == null or Vector2(u.lx - w.at.x, u.lz - w.at.z).length() < 6.0


## Free floor in the room, for more people than posts. Not on the ways, not on the runway, and not at a post.
func _more(place: String) -> PackedVector3Array:
	if _extra.has(place):
		return _extra[place]
	var home := place_of(place)
	var from: Vector3 = ShipPlan.POINTS[home["in"]]
	var room: Dictionary = ShipPlan.ROOMS[ShipPlan.room_at(from)]
	var r: Rect2 = (room.r as Rect2).grow(-1.2)
	var list: Array = []
	var x := r.position.x
	while x <= r.end.x:
		var z := r.position.y
		while z <= r.end.y:
			var p := Vector2(x, z)
			var fine := not (place == "deck" and absf(z - LANE) < LANE_HALF + 1.5)
			fine = fine and ShipWalk.clear(Vector3(x, from.y, z)) # nothing stands there, and there is a way to it
			for q: Array in ShipFit.posts(place):
				fine = fine and p.distance_to(Vector2(q[0], q[1])) > (1.7 if q[3] in ["lie", "sit", "eat"] else 1.25)
			for l: Array in ShipPlan.LINKS:
				var a: Vector3 = ShipPlan.POINTS[l[0]]
				var b: Vector3 = ShipPlan.POINTS[l[1]]
				if absf(a.y - from.y) < 0.5 and absf(b.y - from.y) < 0.5:
					fine = fine and p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z))) > 0.9
			var bend := Vector3(x, from.y, from.z) if (room.r as Rect2).size.x >= room.r.size.y or place == "deck" else Vector3(from.x, from.y, z)
			if fine and ShipWalk.line_free(bend, Vector3(x, from.y, z)) and ShipWalk.line_free(from, bend):
				list.append(Vector3(x, from.y, z))
			z += 1.3
		x += 1.3
	list.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(from) < b.distance_squared_to(from))
	_extra[place] = PackedVector3Array(list.slice(0, 24))
	return _extra[place]


func _inside(place: String, p: Vector3) -> Vector3:
	var from: Vector3 = ShipPlan.POINTS[door_of(place)]
	var r: Rect2 = (ShipPlan.ROOMS[ShipPlan.room_at(from)].r as Rect2).grow(-0.6)
	return Vector3(clampf(p.x, r.position.x, r.end.x), p.y, clampf(p.z, r.position.y, r.end.y))


## Where a fire burns: at the machine in front of the first work post. For the flames in the room.
static func fire_at(place: String) -> Vector3:
	var home: Dictionary = ShipPlan.PLACES[place]
	var q: Array = home.posts[0]
	for one: Array in home.posts:
		if one[3] == "work":
			q = one
			break
	return Vector3(q[0] + cos(q[2]) * 0.9, ShipPlan.POINTS[home["in"]].y, q[1] + sin(q[2]) * 0.9)


func _free(i: int) -> void:
	for key: String in _spots.keys():
		if _spots[key] == i:
			_spots.erase(key)


## This work place belongs to the walker now. The way in the room: along the middle, then to the side.
## way: if it is known. It ends at `at`.
func _take(i: int, key: String, at: Vector3, turn: float, what: String, place: String, way := PackedVector3Array()) -> void:
	_spots[key] = i
	var w := walkers[i]
	w.turn = turn
	w.what = what
	if not way.is_empty():
		_go(w, door_of(place), way)
		return
	var from: Vector3 = ShipPlan.POINTS[door_of(place)]
	var r: Rect2 = ShipPlan.ROOMS[ShipPlan.room_at(from)].r
	var side := at
	if what == "lie":
		side = at + Vector3(cos(turn), 0, sin(turn)) * 1.45
	elif what in ["sit", "eat"]:
		side = at + Vector3(-sin(turn), 0, cos(turn)) * (0.75 if (from.x - at.x) * -sin(turn) + (from.z - at.z) * cos(turn) > 0.0 else -0.75)
	var corner := Vector3(side.x, from.y, from.z) if r.size.x >= r.size.y or place == "deck" else Vector3(from.x, from.y, side.z)
	var tail := PackedVector3Array([corner, side])
	if side != at:
		tail.append(at)
	_go(w, door_of(place), tail)


## A new way: from here back or forward to the nearest point of the plan, along the plan to `to`, and then the tail.
func _go(w: Walker, to: String, tail: PackedVector3Array) -> void:
	var line := PackedVector3Array([w.at - Vector3(w.push.x, 0, w.push.y)])
	var names := PackedStringArray([""])
	# back or forward on the old way
	var best := INF
	var ids := PackedStringArray()
	var walk: Array = []
	for dir: int in [-1, 1]:
		var k := w.i - 1 if dir < 0 else w.i
		var far := 0.0
		var last := w.at
		var list: Array = []
		while k >= 0 and k < w.line.size():
			far += last.distance_to(w.line[k])
			last = w.line[k]
			list.append(k)
			if w.names[k] != "":
				break
			k += dir
		if k < 0 or k >= w.line.size():
			continue
		var on := ShipPlan.way(w.names[k], to)
		var corners := ShipWays.through(on)
		for c in corners.size() - 1:
			far += corners[c].distance_to(corners[c + 1])
		if on.size() > 0 and far < best:
			best = far
			ids = on
			walk = list
	if ids.is_empty():
		push_error("No way for %s to %s" % [w.p.name, to])
		return
	for k: int in walk:
		if line[-1].distance_to(w.line[k]) > 0.05 or w.names[k] != "":
			line.append(w.line[k])
			names.append(w.names[k])
	# the old end can be on the way already: then the person does not go back to the point itself
	var first: Vector3 = ShipPlan.POINTS[ids[0]]
	if line[-1].distance_to(first) > 0.05:
		var after: Vector3 = ShipPlan.POINTS[ids[1]] if ids.size() > 1 else tail[0] if tail.size() > 0 else first
		if _off_line(line[-1], first, after) > 0.8:
			line.append(first)
			names.append(ids[0])
	for k in range(1, ids.size()):
		for b in ShipWays.bends(ids[k - 1], ids[k]):
			line.append(b)
			names.append("")
		line.append(ShipPlan.POINTS[ids[k]])
		names.append(ids[k])
	if tail.size() > 0:
		if line.size() > 2 and names[-1] == ids[-1] and _off_line(tail[0], line[-2], line[-1]) < 0.8:
			line[-1] = tail[0]
		else:
			line.append(tail[0])
			names.append(ids[-1])
		for k in range(1, tail.size()):
			line.append(tail[k])
			names.append("")
	var long := PackedFloat32Array([0.0])
	for k in line.size() - 1:
		long.append(long[k] + line[k].distance_to(line[k + 1]))
	w.line = line
	w.names = names
	w.long = long
	w.s = 0.0
	w.i = 1
	w.off = Vector2.ZERO # it is in the first corner already


static func _off_line(p: Vector3, a: Vector3, b: Vector3) -> float:
	return p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b))


func _stop_here(i: int, why: String) -> void:
	var w := walkers[i]
	_free(i)
	w.goal = why
	w.s = minf(w.s + 0.3, w.long[-1])
	# the end of the way is here now. The last point of the plan stays in it for the next way
	var back := w.i - 1
	w.line.resize(back + 1)
	w.names.resize(back + 1)
	w.long.resize(back + 1)
	w.line.append(w.at)
	w.names.append("")
	w.long.append(w.long[-1] + w.line[-2].distance_to(w.at))
	w.s = w.long[-1]
	w.i = w.line.size() - 1
	w.turn = w.a
	w.what = "floor"


func _arrive_from_unit(i: int) -> void:
	var w := walkers[i]
	var from := "dock"
	if w.p.job == "pilot" and w.p.place == "deck":
		from = "deck"
	_put_at(w, place_of(from)["in"])
	if from == "deck" and w.body.has_meta("unit"):
		var u := CrewRules._unit(sim, w.body.get_meta("unit"))
		if u != null and u.deck and not u.below:
			w.line[1] = Vector3(u.lx, ShipPlan.FLIGHT, u.lz + (2.3 if u.lz < LANE else -2.3))
			w.line[0] = Vector3(w.line[1].x, ShipPlan.FLIGHT, ShipPlan.POINTS["flight_mid"].z)
			w.names[1] = ""
			w.at = w.line[1]
			w.long[1] = w.line[0].distance_to(w.at)
			w.s = w.long[1]
	w.goal = ""


func _put_at(w: Walker, point: String) -> void:
	var p: Vector3 = ShipPlan.POINTS[point]
	w.line = PackedVector3Array([p, p])
	w.names = PackedStringArray([point, point])
	w.long = PackedFloat32Array([0.0, 0.0])
	w.s = 0.0
	w.i = 1
	w.at = p
	w.v = 0.0


# ---------- somebody carries a person who is badly hurt ----------

func _call_bearer(i: int) -> void:
	var hurt := walkers[i]
	var best := -1
	var least := 60.0
	for k in walkers.size():
		var w := walkers[k]
		if k == i or w.carries >= 0 or w.bearer >= 0 or not _can_carry(w.p) or w.goal == "away":
			continue
		var cost := w.at.distance_to(hurt.at) + absf(w.at.y - hurt.at.y) * 2.0 + (0.0 if w.p.job == "soldier" else 8.0)
		if cost < least:
			least = cost
			best = k
	if best < 0:
		return
	hurt.bearer = best
	var w := walkers[best]
	w.carries = i
	w.mate = -1
	_free(best)
	w.goal = "lifts"
	w.what = "stand"
	w.final = true
	w.turn = hurt.a
	_go(w, _last_point(hurt), PackedVector3Array([hurt.at + Vector3(cos(hurt.a), 0, sin(hurt.a)) * 0.2]))


func _can_carry(p: Person) -> bool:
	return p.alive() and p.hp >= CrewRules.LIMIT and p.unit == 0 and p.back == 0.0 and p.task in ["rest", "watch", "drill", "guard", "ready", "safe"]


static func _last_point(w: Walker) -> String:
	for k in range(w.i - 1, -1, -1):
		if w.names[k] != "":
			return w.names[k]
	for k in range(w.i, w.names.size()):
		if w.names[k] != "":
			return w.names[k]
	return "main_mid"


func _check_bearer(i: int) -> void:
	var hurt := walkers[i]
	var w := walkers[hurt.bearer]
	if not _can_carry(w.p) or w.carries != i:
		_drop_load(hurt.bearer)
		return
	if w.goal == "lifts" and w.done():
		w.goal = "carries"
		w.body.load = "man"
		hurt.goal = "carried"
		var home := _where(hurt.p, "sick_bay")
		var y: float = ShipPlan.POINTS[door_of(home)].y
		var posts: Array = ShipFit.posts(home)
		for k in posts.size():
			if posts[k][3] == "lie" and not _spots.has("%s %d" % [home, k]):
				_take(hurt.bearer, "%s %d" % [home, k], Vector3(posts[k][0], y, posts[k][1]), posts[k][2], "lie", home)
				break
		if w.goal == "carries" and w.what != "lie":
			_go(w, door_of(home), PackedVector3Array())
		elif w.line.size() > 3: # the last piece is the bed: only the hurt person goes there
			w.line.remove_at(w.line.size() - 1)
			w.names.remove_at(w.names.size() - 1)
			w.long.remove_at(w.long.size() - 1)
			w.turn += PI
	elif w.goal == "carries" and w.done():
		var bed := -1
		var home := _where(hurt.p, "sick_bay")
		for key: String in _spots:
			if _spots[key] == hurt.bearer and key.begins_with(home):
				bed = int(key.get_slice(" ", 1))
		w.carries = -1
		w.body.load = ""
		w.goal = ""
		_free(hurt.bearer)
		hurt.bearer = -1
		_put_at(hurt, door_of(home))
		hurt.names[1] = ""
		hurt.line[1] = w.at
		hurt.at = w.at
		hurt.long[1] = hurt.line[0].distance_to(w.at)
		hurt.s = hurt.long[1]
		hurt.goal = ""
		if bed >= 0: # the last step to this bed
			var q: Array = ShipFit.posts(home)[bed]
			hurt.goal = _key(home, "heal")
			hurt.final = true
			_take(i, "%s %d" % [home, bed], Vector3(q[0], w.at.y, q[1]), q[2], q[3], home)
			hurt.line = PackedVector3Array([ShipPlan.POINTS[door_of(home)], hurt.line[-2], w.at, hurt.line[-1]])
			hurt.names = PackedStringArray([door_of(home), "", "", ""])
			hurt.long = PackedFloat32Array([0.0])
			for k in 3:
				hurt.long.append(hurt.long[k] + hurt.line[k].distance_to(hurt.line[k + 1]))
			hurt.s = hurt.long[2]
			hurt.i = 3


## The bearer has other work now, or the person who is carried does not need it any more.
func _drop_load(i: int) -> void:
	var w := walkers[i]
	if w.carries >= 0:
		var hurt := walkers[w.carries]
		hurt.bearer = -1
		if w.body.load == "man":
			_copy_way(w, hurt)
			hurt.goal = ""
		w.carries = -1
		w.body.load = ""
		w.goal = ""
	if w.bearer >= 0:
		var other := walkers[w.bearer]
		other.carries = -1
		other.body.load = ""
		other.goal = ""
		w.bearer = -1


static func _copy_way(from: Walker, to: Walker) -> void:
	to.line = from.line.duplicate()
	to.names = from.names.duplicate()
	to.long = from.long.duplicate()
	to.s = from.s
	to.i = from.i
	to.at = from.at
	to.a = from.a


func _on_shoulders(hurt: Walker, w: Walker) -> void:
	var b := w.body
	hurt.at = w.at
	hurt.a = w.a + PI / 2.0
	hurt.body.act = "carried"
	hurt.body.speed = 0.0
	hurt.body.position = b.position + Vector3(cos(w.a) * -0.02, 1.5 * b.tall, sin(w.a) * -0.02)
	hurt.body.rotation.y = -hurt.a


# ---------- walking ----------

## Is somebody in the way? People go to the right side, and nobody walks into the back of another one.
func _look_out(i: int) -> void:
	var w := walkers[i]
	w.want_off = 0.0
	w.top = INF
	if w.v < 0.1 or w.goal == "away":
		return
	var f := Vector2(cos(w.a), sin(w.a))
	var right := Vector2(-f.y, f.x)
	for k in walkers.size() + 1:
		var other: Walker = walkers[k] if k < walkers.size() else null
		var at := other.at if other != null else _feet
		if k == i or absf(at.y - w.at.y) > 1.0 or other != null and (other.goal == "away" or other.bearer >= 0 and other.goal == "carried" or w.carries == k):
			continue
		var d := Vector2(at.x - w.at.x, at.z - w.at.z)
		var ahead := d.dot(f)
		if ahead < -0.2 or ahead > 2.4:
			continue
		var side := d.dot(right) + w.off.dot(right)
		if absf(side) > 0.75:
			continue
		var same := other != null and other.v > 0.3 and Vector2(cos(other.a), sin(other.a)).dot(f) > 0.4
		if same:
			if ahead > 0.1 and ahead < 1.1:
				w.top = minf(w.top, maxf(0.5, other.v * 0.9))
		elif other != null and other.v > 0.3:
			w.want_off = OFF
		else:
			w.want_off = -OFF if side > 0.0 else OFF
			if ahead < 0.7 and other == null:
				w.top = 0.6


func _move(i: int, dt: float) -> void:
	var w := walkers[i]
	if w.goal == "away" or w.goal == "carried" or dt <= 0.0:
		return
	var left := w.long[-1] - w.s
	var p := w.p
	if left > 0.01:
		var want := _pace(w, left)
		if p == partner:
			want = 0.0
		want = minf(want, w.top)
		if _busy_lane and _at_lane(w):
			want = 0.0
		var grip := 6.0 if want > 2.4 or w.v > 2.4 else 3.2
		if w.final:
			want = minf(want, sqrt(2.0 * grip * 0.7 * left) + 0.15)
		w.v = move_toward(w.v, want, grip * dt)
		w.s = minf(w.s + w.v * dt, w.long[-1])
		if p.to == "" and w.goal != "lifts" and w.goal != "carries":
			w.late += dt
			if w.late > 20.0 and not w.shown: # nobody sees it
				w.s = w.long[-1]
	else:
		w.v = move_toward(w.v, 0.0, 8.0 * dt)
		w.late = 0.0
	_place(w, dt)


## The speed that fits to the time of the rules.
func _pace(w: Walker, left: float) -> float:
	var p := w.p
	if w.goal == "lifts":
		return ShipWays.RUN
	if w.goal == "carries":
		return 1.75
	if p.task == "unit" and p.to == "":
		return ShipWays.RUN * 1.25
	if p.hp < CrewRules.LIMIT:
		return 1.15
	var normal := ShipWays.RUN if p.run else ShipWays.WALK
	if p.to == "": # the rules are there already
		return normal * (1.25 if left > 3.0 or p.run else 1.0) if p.task != "rest" else normal * 0.9
	var time := (1.0 - p.walk) * CrewRules.walk_time(p.place, p.to) / (CrewRules.HURRY if p.run else 1.0)
	return clampf(left / maxf(time, 0.3), normal * 0.82, normal * 1.3)


## The next metres go over the runway, and the person is not on it yet.
func _at_lane(w: Walker) -> bool:
	if absf(w.at.y - ShipPlan.FLIGHT) > 0.3 or absf(w.at.x) > 31.0 or absf(w.at.z - LANE) < LANE_HALF - 0.6:
		return false
	var p := _point(w, w.s + 1.4)
	return absf(p.z - LANE) < LANE_HALF - 0.3


func _point(w: Walker, s: float) -> Vector3:
	var n := w.long.size()
	var k := w.i
	while k < n - 1 and w.long[k] < s:
		k += 1
	while k > 1 and w.long[k - 1] > s:
		k -= 1
	var part := w.long[k] - w.long[k - 1]
	return w.line[k] if part < 0.001 else w.line[k - 1].lerp(w.line[k], clampf((s - w.long[k - 1]) / part, 0.0, 1.0))


## Puts the body at its part of the way. Corners become round, because the place is the middle of two points on the way.
func _place(w: Walker, dt: float) -> void:
	var n := w.long.size()
	while w.i < n - 1 and w.long[w.i] < w.s:
		w.i += 1
	var here := _point(w, w.s)
	var gap := minf(0.35, minf(w.s, w.long[-1] - w.s))
	var a := _point(w, w.s - gap)
	var b := _point(w, w.s + maxf(gap, 0.2))
	var moving := w.v > 0.05
	if gap > 0.02:
		here = (a + _point(w, w.s + gap)) * 0.5
	var flat := Vector2(b.x - a.x, b.z - a.z)
	var goal := w.a
	var turning := TURN * (1.4 if w.v > 2.4 else 1.0)
	if moving and flat.length() > 0.03:
		goal = flat.angle()
	elif w.done():
		goal = _wants_to_face(w)
		turning = 3.2
	var diff := Rules.turn_diff(w.a, goal)
	w.a = wrapf(w.a + clampf(diff * minf(1.0, dt * 9.0), -turning * dt, turning * dt), -PI, PI)
	var stairs := flat.length() > 0.01 and absf(b.y - a.y) > 0.05
	var aside := w.want_off * (0.45 if stairs else 1.0) if moving and w.long[-1] - w.s > 0.8 else 0.0
	w.off = w.off.move_toward(Vector2(-sin(w.a), cos(w.a)) * aside, 1.2 * dt)
	# somebody who stands makes room for the player
	var push := Vector2.ZERO
	if not moving and w.what not in ["lie", "sit", "eat"] and absf(_feet.y - w.at.y) < 1.0:
		var d := Vector2(here.x - _feet.x, here.z - _feet.z)
		if d.length() < 0.75:
			push = d.normalized() * (0.75 - d.length()) if d.length() > 0.01 else Vector2(0.4, 0)
	w.push = w.push.move_toward(push, 1.4 * dt)
	w.at = here + Vector3(w.off.x + w.push.x, 0, w.off.y + w.push.y)
	var body := w.body
	var steps := w.v * (flat.length() / maxf(0.01, a.distance_to(b)) if stairs else 1.0)
	if not moving and absf(diff) > 0.25 and w.done() and w.what not in ["lie", "sit", "eat", "floor"]:
		steps = 0.45 # small steps to turn round
	body.speed = steps if steps > 0.12 else 0.0
	body.slope = clampf((b.y - a.y) / flat.length(), -1.0, 1.0) if stairs else 0.0


func _wants_to_face(w: Walker) -> float:
	if w.what in ["lie", "sit", "eat", "floor"]:
		return w.turn
	if w.p == partner:
		return atan2(_feet.z - w.at.z, _feet.x - w.at.x)
	if w.mate >= 0:
		var m := walkers[w.mate]
		return atan2(m.at.z - w.at.z, m.at.x - w.at.x)
	return w.turn


# ---------- what they do there ----------

func _behave(i: int, dt: float) -> void:
	var w := walkers[i]
	var b := w.body
	var p := w.p
	if w.goal == "away" or w.goal == "carried":
		return
	b.limp = p.hp < CrewRules.LIMIT
	b.talking = false
	if w.goal == "dead" or w.goal == "waits":
		b.act = "down"
		return
	if not w.done():
		w.left = 0.0
		if w.carries < 0:
			b.load = "extinguisher" if p.task == "fire" else "shell" if p.task == "arm" else w.got if p.task == "build" else ""
		b.act = "helmet" if p.job == "pilot" and p.task == "ready" else "guard" if p.task == "guard" else "stand"
		_mind_player(w, dt)
		return
	if w.carries < 0:
		b.load = ""
	if w.what == "build":
		w.got = "" # it goes into the work
	if p == partner:
		_answer(w)
		return
	w.left -= dt
	if w.mate >= 0:
		var m := walkers[w.mate]
		if m.mate != i or not m.done() or m.p == partner:
			w.mate = -1
			w.left = 0.0
		elif w.left > 0.0:
			var mine := (int(w.left / 3.6) + (1 if i > w.mate else 0)) % 2 == 0
			if w.what not in ["sit", "eat"]:
				b.act = "talk" if mine else "listen"
			b.talking = mine
			_look_at(b, w, m.at + Vector3(0, 1.55, 0))
			return
	_mind_player(w, dt)
	if p.task == "drill" and w.what != "lie": # all together, by one clock
		var k := fposmod(clock, 49.0)
		for one: Array in DRILL:
			k -= one[1]
			if k < 0.0:
				b.act = one[0]
				return
	if p.task == "unit":
		b.act = "climb" if p.there() else "helmet" if p.job == "pilot" else "stand"
		return
	if w.left > 0.0:
		return
	w.mate = -1
	var list: Array = DOES[_scene(w)]
	w.next = (w.next + 1 + _rng.randi() % 2) % list.size()
	b.act = list[w.next][0]
	if w.what in ["lie", "sit", "eat"] and b.act not in ShipFigure.SITS and b.act not in ShipFigure.LIES:
		b.act = "sit"
	w.left = list[w.next][1] * _rng.randf_range(0.75, 1.3)
	if b.act in CHATTY:
		_find_mate(i)


func _scene(w: Walker) -> String:
	var p := w.p
	if p.task == "heal":
		return "hurt" if w.what == "lie" else "rest" if w.what == "sit" else "free"
	if w.what == "lie":
		return "lie"
	match p.task:
		"build":
			return "fetch" if w.what == "fetch" else "open" if ShipFit.state_of(ShipFit.looks.get(p.thing, "")) == "locked" else "build"
		"fire":
			return "fire"
		"repair":
			return "repair" if w.what != "sit" else "sit"
		"shoot":
			return "deck_gun" if p.place == "deck" else "shoot"
		"fuel", "arm":
			return "plane"
		"guard", "ready":
			return p.task
		"rest", "safe":
			return "eat" if w.what == "eat" else "rest" if w.what == "sit" else "free"
	return w.what if DOES.has(w.what) else "stand"


## Two people who stand near each other talk for a while.
func _find_mate(i: int) -> void:
	var w := walkers[i]
	if w.p.task in URGENT or _rng.randf() > 0.6:
		return
	for k in walkers.size():
		var m := walkers[k]
		if k == i or m.mate >= 0 or m.p == partner or not m.done() or m.goal in ["away", "dead", "waits", "carried"] or m.body.act not in CHATTY:
			continue
		if m.p.task in URGENT or absf(m.at.y - w.at.y) > 0.5 or m.at.distance_to(w.at) > 3.2 or m.at.distance_to(w.at) < 0.7:
			continue
		w.mate = k
		m.mate = i
		w.left = _rng.randf_range(10.0, 18.0)
		m.left = w.left
		return


## People look at the player who comes near, for a moment.
func _mind_player(w: Walker, dt: float) -> void:
	var near := w.shown and w.at.distance_to(_feet) < 2.8 and w.body.act not in ["sleep", "doze"]
	w.greet = minf(w.greet + dt, 2.6) if near else maxf(0.0, w.greet - dt * 0.3)
	w.body.watch = near and w.greet < 2.5
	if w.body.watch:
		_look_at(w.body, w, _eye.origin)


func _look_at(b: ShipFigure, w: Walker, to: Vector3) -> void:
	var d := to - (w.at + Vector3(0, 1.58 if b.act not in ShipFigure.SITS else 1.2, 0))
	b.watch = true
	b.look = Vector2(Rules.turn_diff(w.a, atan2(d.z, d.x)), atan2(d.y, Vector2(d.x, d.z).length()))
	if absf(b.look.x) > 2.0:
		b.watch = false


# ---------- the picture ----------

func _sees(w: Walker) -> bool:
	if w.goal == "away" or w.p.task == "unit" and CrewRules.aboard(sim, w.p) and (w.done() or _rolls(w.p)):
		return false
	if w.goal == "dead" and (w.p.thing == "sea" or sim.t - w.p.since > 40.0):
		return false
	var room := ShipPlan.room_at(w.at + Vector3(0, 0.2, 0))
	if rooms != null:
		return room in rooms
	var far := w.at.distance_to(_eye.origin)
	var open: bool = room == "" or ShipPlan.ROOMS[room].h == 0.0
	if open:
		return far < FAR_OUT
	return absf(w.at.y + 1.0 - _eye.origin.y) < 6.5 and far < 34.0


## The aircraft of this person moves already.
func _rolls(p: Person) -> bool:
	var u := sim.ent(p.unit)
	return u != null and u.deck and u.ph != ""


func _show(i: int, dt: float) -> void:
	var w := walkers[i]
	if w.p.unit != 0:
		w.body.set_meta("unit", w.p.unit)
	var on := _sees(w)
	if on != w.shown:
		w.shown = on
		w.body.visible = on
		if on:
			w.body.cut()
	if not on:
		w.skipped += dt
		return
	count += 1
	w.body.light(inside.light_of(ShipPlan.room_at(w.at + Vector3(0, 0.2, 0))) if inside else 1)
	if w.goal != "carried":
		w.body.position = w.at
		w.body.rotation.y = -w.a
	# people who are far away, or behind the player, move their arms and legs less often
	var d := w.at - _eye.origin
	var far := d.length()
	var every := 1 if far < 9.0 else 2 if far < 20.0 else 4
	if far > 2.5 and d.dot(-_eye.basis.z) < 0.0:
		every = 6
	w.skipped += dt
	if (_frame + i) % every == 0:
		w.body.animate(minf(w.skipped, 0.5))
		w.skipped = 0.0


## The extinguishers blow small white blocks at the fire.
func _powder(dt: float) -> void:
	_puff_in -= dt
	if _puff_in <= 0.0:
		_puff_in = 0.045
		for w in walkers:
			if w.shown and w.body.act == "spray" and w.body.speed == 0.0 and w.done():
				_blow(w)
	var n := 0
	for k in _puffs.size():
		var q := _puffs[k]
		if q.w > 0.8:
			continue
		var fly := _flies[k]
		var slow := 1.0 - q.w
		q = Vector4(q.x + fly.x * dt * slow, q.y + (fly.y * slow + q.w * 0.5) * dt, q.z + fly.z * dt * slow, q.w + dt)
		_puffs[k] = q
		var size := (0.25 + q.w * 2.6) * (1.0 - smoothstep(0.5, 0.8, q.w))
		_clouds.set_instance_transform(n, Transform3D(Basis(Vector3.UP, k * 1.3 + q.w * 2.0).scaled(Vector3.ONE * maxf(size, 0.01)), Vector3(q.x, q.y, q.z)))
		n += 1
	if n != _clouds.visible_instance_count:
		_clouds.visible_instance_count = n


func _blow(w: Walker) -> void:
	for k in _puffs.size():
		if _puffs[k].w > 0.8:
			var at := w.body.transform * w.body.nozzle()
			_puffs[k] = Vector4(at.x, at.y, at.z, 0.0)
			_flies[k] = Vector3(cos(w.a), -0.32, sin(w.a)) * 3.6 + Vector3(_rng.randf() - 0.5, _rng.randf() - 0.5, _rng.randf() - 0.5) * 0.9
			return


## Sparks, smoke and the blue light of a torch
static func _torch() -> Node3D:
	var n := Node3D.new()
	var c := ShipInside._puffs(26, 0.55, 0.035, 2.4, [Color(1.0, 0.97, 0.8), Color(1.0, 0.65, 0.25), Color(1.0, 0.25, 0.05, 0.0)], true)
	c.emission_box_extents = Vector3.ONE * 0.02
	c.gravity = Vector3(0, -6.0, 0)
	c.spread = 75.0
	c.local_coords = false
	n.add_child(c)
	var l := OmniLight3D.new()
	l.omni_range = 5.0
	l.light_color = Color(0.62, 0.82, 1.0)
	n.add_child(l)
	var star := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.34
	var m: StandardMaterial3D = c.mesh.material.duplicate()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = false
	m.albedo_color = Color(0.75, 0.9, 1.0)
	quad.material = m
	star.mesh = quad
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(star)
	n.visible = false
	return n


## The nearest welders in the picture get the sparks. A weld takes a second or two, then the torch goes on to the next place.
func _weld(_dt: float) -> void:
	if not is_inside_tree():
		return
	var list: Array[Walker] = []
	for w in walkers:
		if w.shown and w.body.act in ["weld", "weld_low"] and w.done() and w.body.speed == 0.0 and w.p != partner:
			list.append(w)
	if list.size() > TORCHES:
		list.sort_custom(func(a: Walker, b: Walker) -> bool: return a.at.distance_squared_to(_eye.origin) < b.at.distance_squared_to(_eye.origin))
	for i in TORCHES:
		var n := _torches[i]
		var on := i < list.size() and fposmod(clock + list[i].p.id * 0.7, 2.3) < 1.7
		n.visible = i < list.size()
		if not n.visible:
			continue
		var w := list[i]
		n.position = w.body.transform * w.body.torch()
		var sparks: CPUParticles3D = n.get_child(0)
		var l: OmniLight3D = n.get_child(1)
		var beat := 0.65 + 0.35 * sin(clock * 47.0 + i) * sin(clock * 29.0)
		sparks.emitting = on
		sparks.direction = Vector3(-cos(w.a), 0.5, -sin(w.a))
		l.light_energy = 2.6 * beat if on else 0.0
		var mask := (inside.light_of(ShipPlan.room_at(w.at + Vector3(0, 0.2, 0))) | ShipInside.PEOPLE) if inside else 0xFFFFF
		if l.light_cull_mask != mask: # hidden for the change, see ShipFigure.light()
			RenderingServer.instance_set_visible(l.get_instance(), false)
			l.light_cull_mask = mask
			RenderingServer.instance_set_visible(l.get_instance(), l.is_visible_in_tree())
		n.get_child(2).visible = on
		n.get_child(2).scale = Vector3.ONE * (0.7 + 0.5 * beat)


# ---------- talking ----------

func _walker(p: Person) -> Walker:
	for w in walkers:
		if w.p == p:
			return w
	return null


## The person that the player looks at, near enough to talk. Or null.
func facing(eye: Transform3D) -> Person:
	var best: Person = null
	var least := 0.42
	var look := -eye.basis.z
	for w in walkers:
		if not w.shown or not w.p.alive() or w.goal == "carried":
			continue
		var low := 0.75 if w.what == "lie" or w.goal == "waits" else 1.25
		var d := w.at + Vector3(0, low, 0) - eye.origin
		if d.length() > NEAR + 0.4 or Vector2(d.x, d.z).length() > NEAR:
			continue
		var along := d.dot(look)
		if along < 0.15:
			continue
		var off := d - look * along
		off.y = maxf(0.0, absf(off.y) - 0.55) # a person is taller than wide
		var miss := off.length() + along * 0.03
		if miss < least:
			least = miss
			best = w.p
	return best


## The place over the head, for the name.
func head_of(p: Person) -> Vector3:
	var w := _walker(p)
	if w == null:
		return Vector3.ZERO
	return w.body.position + Vector3(0, 1.12 if w.what == "lie" or w.goal == "waits" else 1.5 if w.what in ["sit", "eat"] and w.done() else 1.98, 0)


## The person stops, turns to the player and says one line.
func talk(p: Person) -> String:
	var w := _walker(p)
	if w == null or not p.alive():
		return ""
	partner = p
	_held = 0.0
	w.mate = -1
	return ShipLines.say(sim, p, _rng)


func leave() -> void:
	partner = null


func _answer(w: Walker) -> void:
	var b := w.body
	_look_at(b, w, _eye.origin)
	b.talking = _held > 0.7 and _held < 3.2
	if w.what in ["lie", "floor"]:
		b.act = "lie" if w.what == "lie" else b.act
	elif w.what in ["sit", "eat"]:
		b.act = "sit"
	elif _held < 1.0:
		b.act = "salute"
	else:
		b.act = "talk" if _held < 3.2 else "stand"
	w.left = 1.0
