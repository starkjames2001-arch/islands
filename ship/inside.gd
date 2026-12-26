class_name ShipInside
extends Node3D
## The rooms of the ship of the player, in the coordinates of the ship. Game puts it on the carrier. The shapes: ship/rooms/*.gd.
## There is one child for each room, with the id of the room as its name. Only rooms that can be seen from the eye are visible.

const MAKERS := {
	"engine_room": preload("res://ship/rooms/engine.gd"), "stairs": preload("res://ship/rooms/stairs.gd"), "front_stairs": preload("res://ship/rooms/stairs.gd"),
	"radar": preload("res://ship/rooms/house.gd"), "captain": preload("res://ship/rooms/house.gd"), "cabins": preload("res://ship/rooms/house.gd"), "mess": preload("res://ship/rooms/house.gd"),
	"sick_bay": preload("res://ship/rooms/house.gd"), "workshop": preload("res://ship/rooms/house.gd"), "passage": preload("res://ship/rooms/house.gd"),
	"barracks": preload("res://ship/rooms/hold.gd"), "hangar": preload("res://ship/rooms/hold.gd"), "dock": preload("res://ship/rooms/hold.gd"),
	"gun_room": preload("res://ship/rooms/guns.gd"), "bow": preload("res://ship/rooms/guns.gd"), "main_deck": preload("res://ship/rooms/guns.gd"),
}
const Worn := preload("res://ship/rooms/worn.gd")
const PEOPLE := 1 << 19 ## render layer for people: the lamps of all rooms and the sun shine on it
const PARTS := ["shell", "house", "hull_sides", "dock"] ## parts of the model of the ship that cut through the rooms. dock: what a look through an open side door shows
const HOUSE := ["bridge", "radar", "captain", "cabins", "mess", "sick_bay", "workshop", "passage", "stairs"] ## rooms in the white house at the back
const FAR := 26.0 ## from an open deck, a room further away is not shown through its door
const SCALE := 0.85 ## of the units in the hangar
const PLACE_ROOM := {"deck": "flight_deck"} ## places of CrewRules that are not the id of a room

class Room:
	var id := ""
	var o: ShipRoom
	var key := "" ## the look that this model shows, see ShipFit
	var task := -1
	var n: Node3D ## stays: people, units and fires can stand in it
	var body: Node3D ## the model, its lamps and lights. A new look = a new body
	var wait := 0 ## pictures until the words of a new body are drawn
	var steel: ShaderMaterial
	var glow: StandardMaterial3D
	var lamp: ShaderMaterial
	var lights: Array[Light3D] = []
	var moving: Array[Dictionary] = []
	var scopes: Array[ShaderMaterial] = []
	var red: OmniLight3D
	var fire: Node3D
	var sparks: CPUParticles3D
	var smokes: Array[CPUParticles3D] = []
	var spark_in := 0.0
	var layer := 1
	var windows := false

var sim = null
var bridge: Bridge ## its screens also show on the consoles in the other rooms
var rooms := {} ## id -> Room
var seen: Array[String] = [] ## the rooms that are visible now
var here := "bridge" ## the room of the player
var sees_out := true ## false: no window and no open door to the sea can be seen, so the world outside needs no picture
var open_doors: Array[float] = [0.0, 0.0, 0.0, 0.0] ## the side doors, in the order of Ent.doors (left back, left front, right back, right front): 0 closed to 1 open
var time := 0.0
var _engine := 0.0 ## the angle of the engine
var _units := {} ## number in ShipPlan.PARKING -> [kit, node]
var _look_in := 0.0
var _signs: Array[RefitSign] = [] ## of the places of shipbuilding whose sign hangs in a closed room
var _new := {} ## id -> Room: a new look that is not shown yet
var _leaf := {"sick_bay": 1.0, "workshop": 1.0} ## the doors that can be locked: 0 closed, 1 open
var _swing := {"sick_bay": 0.0, "workshop": 0.0} ## speed of them
var _falls := {"sick_bay": 9.0, "workshop": 9.0} ## seconds since the door was cut free


func _init() -> void:
	var i := 0
	for id: String in MAKERS:
		var q := Room.new()
		q.id = id
		q.layer = 1
		if ShipPlan.closed(id):
			i += 1
			q.layer = 1 << i
		q.n = Node3D.new()
		q.n.name = id
		q.n.visible = false
		add_child(q.n)
		rooms[id] = q
	if rooms.has("hangar"): rooms.hangar.layer = rooms.dock.layer


## Makes the model of one room, outside of the main thread.
static func make(o: ShipRoom, meshes := true) -> void:
	MAKERS[o.id].build(o)
	Worn.add(o)
	if meshes: o.bake()


func _begin(q: Room, key: String) -> void:
	q.key = key # a task that nobody waits for crashes the program when it ends: begin a room only one time
	q.o = ShipRoom.new().start(q.id, key)
	q.task = WorkerThreadPool.add_task(make.bind(q.o))


func _exit_tree() -> void:
	for q: Room in rooms.values() + _new.values():
		if q.task >= 0: WorkerThreadPool.wait_for_task_completion(q.task)
		q.task = -1


func setup(s) -> void:
	sim = s
	for q: Array in _units.values(): q[1].queue_free()
	_units.clear()
	_look_in = 0.0
	ShipFit.update(sim)
	for q: Room in rooms.values():
		if q.key == "": _begin(q, ShipFit.key(q.id)) # the first war
		if q.fire: q.fire.queue_free()
		q.fire = null
	for id: String in ["hull", "roof_mount"]: # the other signs outside: RefitDecks
		if _signs.size() < 2:
			_signs.append(RefitSign.new().setup(id, layers_of(ShipSlots.AT[id].room)))
			room(ShipSlots.AT[id].room).add_child(_signs[-1]) if room(ShipSlots.AT[id].room) else add_child(_signs[-1])


## The node of a room, or null. People and other things can stand in it.
func room(id: String) -> Node3D:
	return rooms[id].n if rooms.has(id) else null


## Render layers for a thing in this room, so that only its lamps shine on it.
func layers_of(id: String) -> int:
	return rooms[id].layer | PEOPLE if rooms.has(id) else 1


## The render layers of a person in this room.
func light_of(id: String) -> int:
	if rooms.has(id) and ShipPlan.closed(id):
		return rooms[id].layer
	return PEOPLE | 3 # 2: the lamps of the main deck


## All layers of closed rooms: the sun does not shine on them.
func dark_layers() -> int:
	var out := 0
	for q: Room in rooms.values():
		if ShipPlan.closed(q.id): out |= q.layer
	return out


## The names of the parts of the ship model that are in the way when somebody stands here.
## visible: the ids of the rooms that he sees.
static func hidden_parts(id: String, visible: Array = []) -> PackedStringArray:
	var out := PackedStringArray(["dock"])
	if ShipPlan.closed(id):
		if id == "bridge" or "bridge" in visible or id in HOUSE: out.append("shell")
		if id in HOUSE and id != "bridge": out.append("house")
		if id not in HOUSE: out.append("hull_sides")
	return out


## In rooms without a view of the sky the light between the lamps is warm and always the same. Call it after World.sync().
func tint(env: Environment) -> void:
	if sees_out: return
	env.ambient_light_color = Color(0.92, 0.84, 0.74)
	env.ambient_light_energy = 0.4


# ---------- each picture ----------

## state: {on: the player is on foot or at a console, at: Vector3 the feet, night, alarm, gas}
func sync(dt: float, state: Dictionary) -> void:
	time += dt
	var on: bool = state.get("on", true)
	ShipFit.update(sim)
	_renew()
	_doors(dt)
	_look_in -= dt
	if on:
		rooms_near(state.get("at", Vector3.ZERO))
	else:
		var decks: Array[String] = []
		if state.get("decks", false): decks.append("bow")
		_show(decks)
	if _look_in < 0.0 and sim:
		_look_in = 0.4
		if on: _park()
		if on and sim.sides[0].get("refit"):
			for one in _signs:
				if one.is_visible_in_tree(): one.show_refit(sim.sides[0].refit)
	var gas := absf(float(state.get("gas", 0.0)))
	_engine += dt * (0.22 + 0.78 * gas)
	var alarm: bool = state.get("alarm", false)
	var night: float = state.get("night", 0.0)
	var fires: Dictionary = sim.sides[0].crew.fires if sim and sim.sides[0].get("crew") else {}
	for i in 4:
		open_doors[i] = move_toward(open_doors[i], 1.0 if sim and _leaves(i) else 0.0, dt / 1.2)
	for id in seen:
		if rooms.has(id): _room(rooms[id], dt, alarm, night, fires)


## New models. One is made at a time, in a thread, and the old one stays until the new one is complete.
func _renew() -> void:
	for q: Room in rooms.values(): # the first models that are ready, one in each picture
		if q.task >= 0:
			if not WorkerThreadPool.is_task_completed(q.task): continue
			_finish(q)
			return
	for id: String in _new:
		var q: Room = _new[id]
		if q.task >= 0:
			if WorkerThreadPool.is_task_completed(q.task): _finish(q)
			return
		q.wait -= 1
		if q.wait > 0: return
		var old: Room = rooms[id]
		_new.erase(id)
		rooms[id] = q
		q.body.visible = true
		q.fire = old.fire
		old.body.queue_free()
		for s in old.smokes: s.emitting = false
		_shadows(q)
		return
	var next: Room = null
	for q: Room in rooms.values(): # what the player sees comes first
		if q.key != "" and q.key != ShipFit.key(q.id) and (next == null or q.id in seen and next.id not in seen): next = q
	if next:
		var q := Room.new()
		q.id = next.id
		q.n = next.n
		q.layer = next.layer
		_new[q.id] = q
		_begin(q, ShipFit.key(q.id))


## The doors of the port room and the starboard room: when the welds are cut, the door falls open.
func _doors(dt: float) -> void:
	var o: ShipRoom = rooms.passage.o if rooms.has("passage") else null
	if o == null: return
	for i in 2:
		var id: String = ["sick_bay", "workshop"][i]
		var shut := ShipFit.state_of(o.beside[i]) == "locked"
		if shut:
			_leaf[id] = 0.0
			_swing[id] = 0.0
			_falls[id] = 0.0
		elif _falls[id] < 4.0:
			if _falls[id] == 0.0 and "passage" in seen: _spark(rooms.passage, Vector3(ShipPlan.POINTS[id].x + 0.55, o.y + 1.2, -1.2 if i == 0 else 1.2))
			_falls[id] += dt
			if _falls[id] > 0.35:
				_swing[id] += dt * 5.0
				_leaf[id] += _swing[id] * dt
				if _leaf[id] > 1.0: # it hits the wall
					_leaf[id] = 1.0
					_swing[id] *= -0.32


func _room(q: Room, dt: float, alarm: bool, night: float, fires: Dictionary) -> void:
	var t := time
	for m in q.moving:
		var a: float = (_engine if m.by == "engine" else t) * m.speed + m.phase
		var x: Transform3D = m.xf
		match m.kind:
			"spin": m.n.transform = x * Transform3D(Basis(m.axis, fmod(a, TAU)), Vector3.ZERO)
			"swing": m.n.transform = x * Transform3D(Basis(m.axis, sin(a) * m.size), Vector3.ZERO)
			"bob": m.n.transform = x * Transform3D(Basis(), m.axis * sin(a) * m.size)
			"leaf": m.n.transform = x * Transform3D(Basis(Vector3.UP, (1.0 - _leaf[m.by]) * PI * (1.0 if x.basis.z.dot(m.n.get_meta("side")) > 0.0 else -1.0)), Vector3.ZERO)
			"roll": m.n.transform = x * Transform3D(Basis.from_scale(Vector3(1, 1.0 - 0.95 * open_doors[int(m.phase)], 1)), Vector3.ZERO)
	var heat := 0.0
	var burns: Vector3 = q.o.fire_at
	for place: String in fires:
		if PLACE_ROOM.get(place, place) == q.id:
			heat = fires[place].heat
			burns = ShipPeople.fire_at(place) # there the crew fights it
	var beat := 0.5 + 0.5 * sin(t * 5.2)
	var k := 1.0 - exp(-dt * 8.0)
	var dim := 0.5 if alarm else 1.0
	if heat > 0.0: dim *= 0.55
	for l in q.lights: l.light_energy = lerpf(l.light_energy, l.get_meta("power") * dim * (1.0 if ShipPlan.closed(q.id) else 0.25 + night), k)
	q.glow.albedo_color = Color.WHITE * 1.5 * dim
	q.steel.set_shader_parameter("fill", q.o.fill * dim if ShipPlan.closed(q.id) else Color.BLACK)
	q.red.visible = alarm or heat > 0.0
	q.red.light_energy = 0.3 + 1.7 * beat
	if q.o.scopes: _scopes(q)
	# fire: smoke, flames, and a light that is never still
	if heat > 0.0 and q.fire == null: _make_fire(q)
	if heat > 0.0: q.fire.position = burns
	if q.fire:
		var flame: CPUParticles3D = q.fire.get_child(0)
		var smoke: CPUParticles3D = q.fire.get_child(1)
		var l: OmniLight3D = q.fire.get_child(2)
		flame.emitting = heat > 0.0
		smoke.emitting = heat > 0.0
		flame.scale = Vector3.ONE * (0.6 + heat)
		smoke.scale = Vector3.ONE * (0.8 + heat * 0.7)
		l.light_energy = (1.5 + heat * 3.0) * (0.75 + 0.15 * sin(t * 17.0) + 0.1 * sin(t * 31.0)) if heat > 0.0 else 0.0
	# a damaged system throws sparks in its room
	q.spark_in -= dt
	if q.spark_in < 0.0:
		q.spark_in = randf_range(0.7, 2.6)
		if sim and (q.o.sparks or _broken(q.id)): _spark(q, q.o.spark_at)


func _broken(id: String) -> bool:
	var c = sim.sides[0].carrier
	for key: String in CrewRules.HOME:
		if CrewRules.HOME[key] == id and c.sys.has(key) and (c.sys[key].out or c.sys[key].hp < 50.0): return true
	return false


func _leaves(i: int) -> bool:
	var c = sim.sides[0].carrier
	return "doors" in c and c.doors[i] > sim.t


# ---------- what can be seen ----------

## Shows the rooms that can be seen from this place through the open doors, and returns their ids.
func rooms_near(p: Vector3) -> Array[String]:
	var id := ShipPlan.room_at(p)
	if id != "": here = id
	var out: Array[String] = [here]
	_through(here, Vector2(p.x, p.z), p.y, [], out, 0)
	for id_out in out.duplicate():
		if not ShipPlan.closed(id_out) or id_out == "bridge": # from one deck, all decks
			for deck: String in ["main_deck", "flight_deck", "bow"]:
				if deck not in out: out.append(deck)
	_show(out)
	return out


## Follows the view through all doors of a room. view: the angles from..to that are still free; empty = all round.
func _through(id: String, eye: Vector2, y: float, view: Array, out: Array[String], deep: int) -> void:
	if deep > 4: return
	for d: Array in ShipPlan.DOORS:
		if id not in [d[0], d[1]] or _leaf.get(d[1], 1.0) < 0.02: continue
		var other: String = d[1] if d[0] == id else d[0]
		if other in out or absf(d[2] - y) > (5.0 if not id.ends_with("stairs") else 3.2 if deep == 0 else 1.0): continue
		var half: float = d[7] / 2
		var next := view
		for s: float in [d[4], d[5]]:
			var a := Vector2(s, d[6] - half) if d[3] == "x" else Vector2(d[6] - half, s)
			var b := Vector2(s, d[6] + half) if d[3] == "x" else Vector2(d[6] + half, s)
			next = _clip(eye, a, b, next)
			if next == [0.0, 0.0]: break
		if next == [0.0, 0.0]: continue
		if not ShipPlan.closed(id) and ShipPlan.closed(other) and eye.distance_to(Vector2(d[4], d[6]) if d[3] == "x" else Vector2(d[6], d[4])) > FAR: continue
		out.append(other)
		_through(other, eye, y, next, out, deep + 1)
	for j: Array in ShipPlan.JOINS:
		if id in [j[0], j[1]]:
			var other: String = j[1] if j[0] == id else j[0]
			if other in out: continue
			out.append(other)
			_through(other, eye, y, view, out, deep + 1)


## The part of a view that goes through the gap a..b. [0, 0]: nothing
static func _clip(eye: Vector2, a: Vector2, b: Vector2, view: Array) -> Array:
	if Geometry2D.get_closest_point_to_segment(eye, a, b).distance_to(eye) < 0.7: return view # in the door
	var u := (a - eye).angle()
	var v := u + wrapf((b - eye).angle() - u, -PI, PI)
	var gap := [minf(u, v), maxf(u, v)]
	if view.is_empty(): return gap
	var shift := roundf(((view[0] + view[1]) - (gap[0] + gap[1])) / 2 / TAU) * TAU
	var from := maxf(view[0], gap[0] + shift)
	var to := minf(view[1], gap[1] + shift)
	return [from, to] if to > from + 0.002 else [0.0, 0.0]


func _show(list: Array[String]) -> void:
	sees_out = "bridge" in list
	for id in list:
		sees_out = sees_out or not ShipPlan.closed(id) or rooms.has(id) and rooms[id].windows
		if id in ["dock", "hangar"]: sees_out = sees_out or open_doors.max() > 0.0
		if rooms.has(id) and rooms[id].key == "": _begin(rooms[id], ShipFit.key(id))
		if rooms.has(id) and rooms[id].task >= 0: _finish(rooms[id])
	if list == seen: return
	seen = list
	for q: Room in rooms.values():
		q.n.visible = q.id in list
		_shadows(q)


func _shadows(q: Room) -> void:
	var shade := 2 if q.id == here else 0 # only two lamps in the room of the player make shadows
	for l in q.lights:
		l.shadow_enabled = shade > 0 and l.get_meta("power") > 1.2
		if l.shadow_enabled: shade -= 1


# ---------- making of the nodes ----------

func _finish(q: Room) -> void:
	WorkerThreadPool.wait_for_task_completion(q.task)
	q.task = -1
	var o := q.o
	q.body = Node3D.new()
	q.body.visible = rooms[q.id] == q
	q.wait = 3
	q.n.add_child(q.body)
	q.windows = not o.pads.is_empty()
	q.steel = ShaderMaterial.new()
	q.steel.shader = load("res://ship/room.gdshader")
	q.steel.set_shader_parameter("sky", o.sky)
	q.steel.set_shader_parameter("rust", o.rust)
	var open := 0.0 if ShipPlan.closed(q.id) else 40.0
	q.steel.set_shader_parameter("lo", Vector3(o.r.position.x - open, o.y - open, o.r.position.y - open))
	q.steel.set_shader_parameter("hi", Vector3(o.r.end.x + open, o.y + o.h + open, o.r.end.y + open))
	var feet := PackedVector4Array()
	for r in o.solids.slice(0, 28): feet.append(Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
	feet.resize(28)
	q.steel.set_shader_parameter("rects", feet)
	q.steel.set_shader_parameter("feet", mini(28, o.solids.size()))
	var black := PackedVector4Array(o.burns)
	black.resize(4)
	q.steel.set_shader_parameter("burn", black)
	q.steel.set_shader_parameter("burns", mini(4, o.burns.size()))
	_add(q, o.meshes[0], q.steel)
	if o.meshes[2]: _add(q, o.meshes[2], q.steel).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.glow = StandardMaterial3D.new()
	q.glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.glow.vertex_color_use_as_albedo = true
	if o.meshes[1]: _add(q, o.meshes[1], q.glow).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in o.moving:
		var d := m.duplicate()
		d.n = _add(q, m.k.mesh(), q.steel)
		d.n.transform = m.xf
		if m.kind == "leaf": d.n.set_meta("side", Vector3(1, 0, 0))
		q.moving.append(d)
	if o.lamps: _make_lamps(q)
	if o.labels: _make_labels(q)
	for s in o.screens: _make_screen(q, s)
	for s in o.scopes:
		var m := ShaderMaterial.new()
		m.shader = load("res://ship/scope.gdshader")
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * s.r * 2.0
		var n := _add(q, quad, m)
		n.transform = s.xf
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.scopes.append(m)
	for l in o.lights:
		var n: Light3D
		if l.down:
			var s := SpotLight3D.new()
			s.rotation.x = -PI / 2
			s.spot_angle = 62
			s.spot_range = l.reach
			n = s
		else:
			var s := OmniLight3D.new()
			s.omni_range = l.reach
			s.omni_attenuation = 0.6
			n = s
		var at: Vector3 = l.at
		if ShipPlan.closed(q.id) and o.h < 4.0: at.y = minf(at.y, o.y + o.h - 0.75) # not too near to the roof
		_light(q, n, at, l.color, l.power)
		q.lights.append(n)
	q.red = OmniLight3D.new()
	q.red.omni_range = 9.0
	_light(q, q.red, o.alarm_at, Color(1.0, 0.12, 0.06), 0.0)
	q.red.visible = false
	for p in o.smokes:
		var c := _puffs(12, 4.5, 1.5, 0.75, [Color(0.10, 0.10, 0.10, 0.0), Color(0.09, 0.088, 0.085, 0.34), Color(0.06, 0.06, 0.06, 0.0)], false)
		c.position = p
		c.preprocess = 4.0
		q.body.add_child(c)
		q.smokes.append(c)
	o.meshes.clear()
	o.k = null # the lists are large
	o.glow = null
	o.thin = null
	o.lamps.clear()


func _light(q: Room, n: Light3D, p: Vector3, color: Color, power: float) -> void:
	n.position = p
	n.light_color = color
	n.light_energy = power
	n.light_specular = 0.35
	n.shadow_bias = 0.06
	n.shadow_blur = 1.4
	n.shadow_opacity = 0.75
	n.light_cull_mask = (q.layer if ShipPlan.closed(q.id) else 0xFFFFF) | PEOPLE
	n.set_meta("power", power)
	q.body.add_child(n)


func _add(q: Room, m: Mesh, material: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = material
	n.layers = q.layer
	q.body.add_child(n)
	return n


func _make_lamps(q: Room) -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = box
	mm.instance_count = q.o.lamps.size()
	for i in q.o.lamps.size():
		var l: Dictionary = q.o.lamps[i]
		mm.set_instance_transform(i, l.xf)
		mm.set_instance_color(i, l.color.srgb_to_linear())
		mm.set_instance_custom_data(i, Color(l.phase, l.on, l.speed, l.always))
	q.lamp = ShaderMaterial.new()
	q.lamp.shader = load("res://bridge/lamp.gdshader")
	q.lamp.set_shader_parameter("power", 0.6)
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = q.lamp
	n.layers = q.layer
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.body.add_child(n)


class Words extends Control:
	var font: Font
	var list: Array
	var places: Array

	func _draw() -> void:
		for i in list.size():
			var l: Dictionary = list[i]
			draw_rect(places[i], Color.hex((l.bg << 8) | 255))
			draw_rect(places[i].grow(-4), Color.hex((l.fg << 8) | 90), false, 2)
			draw_string(font, places[i].position + Vector2(18, 48), l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 50, Color.hex((l.fg << 8) | 255))


## All words of a room in one picture and one mesh
func _make_labels(q: Room) -> void:
	var c := Words.new()
	c.font = load("res://assets/fonts/barlow-condensed-latin-700-normal.woff2")
	c.list = q.o.labels
	var W := 1024
	var row := 64
	var x := 0
	var y := 0
	for l in c.list:
		var w := int(c.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x) + 36
		if x + w > W:
			x = 0
			y += row
		c.places.append(Rect2(x, y, w, row - 4))
		x += w
	var H := y + row
	c.size = Vector2(W, H)
	var v := SubViewport.new()
	v.size = Vector2i(W, H)
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	v.add_child(c)
	q.body.add_child(v)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in c.places.size():
		var l: Dictionary = c.list[i]
		var p: Rect2 = c.places[i]
		var w: float = l.h * p.size.x / p.size.y
		for e in [[-1, 1], [1, 1], [1, -1], [-1, 1], [1, -1], [-1, -1]]: # clockwise
			st.set_normal((l.xf.basis * Vector3(0, 0, 1)).normalized())
			st.set_uv(Vector2((p.position.x + p.size.x * (0.5 + e[0] * 0.5)) / W, (p.position.y + p.size.y * (0.5 - e[1] * 0.5)) / H))
			st.add_vertex(l.xf * Vector3(e[0] * w * 0.5, e[1] * l.h * 0.5, 0.003))
	var m := StandardMaterial3D.new()
	m.albedo_texture = v.get_texture()
	m.roughness = 0.6
	m.emission_enabled = true
	m.emission_texture = v.get_texture()
	m.emission_energy_multiplier = 0.12
	_add(q, st.commit(), m).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _make_screen(q: Room, s: Dictionary) -> void:
	if bridge == null: return
	if s.id == "ship" and not bridge.screens.views.has("ship"): s.id = "state"
	if not bridge.screens.views.has(s.id): return
	var m := ShaderMaterial.new()
	m.shader = load("res://bridge/screen.gdshader")
	m.set_shader_parameter("pic", bridge.screens.views[s.id].get_texture())
	m.set_shader_parameter("curve", 0.0 if s.id == "map" else 1.0)
	m.set_shader_parameter("power", 0.85)
	var quad := QuadMesh.new()
	quad.size = Vector2(s.w, s.h)
	var n := _add(q, quad, m)
	n.transform = s.xf
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The screens of the bridge that are shown in a visible room now. Game tells the bridge to keep them fresh.
func screens() -> PackedStringArray:
	var out := PackedStringArray()
	for id in seen:
		if rooms.has(id):
			for s in rooms[id].o.screens:
				if s.id not in out: out.append(s.id)
	return out


# ---------- radar, units, fire ----------

func _scopes(q: Room) -> void:
	var c = sim.sides[0].carrier if sim else null
	var points := PackedVector3Array()
	if c:
		for u in sim.units:
			if points.size() == 16: break
			if u == c or u.side == 1 and not sim.visible(u): continue
			var d := Vector2(u.x - c.x, u.z - c.z).rotated(-c.a) / 900.0
			if d.length() < 0.97: points.append(Vector3(d.y, -d.x, float(u.side == 1))) # the bow is up
	var n := points.size()
	points.resize(16)
	for i in q.scopes.size():
		q.scopes[i].set_shader_parameter("turn", fmod(time * (1.1 + i * 0.13), TAU))
		q.scopes[i].set_shader_parameter("count", n)
		q.scopes[i].set_shader_parameter("points", points)


## The units that are inside the ship stand in the dock and the hangar.
func _park() -> void:
	if not rooms.has("hangar"): return
	var list: Array = sim.sides[0].carrier.bay.duplicate()
	for i in ShipPlan.PARKING.size():
		var p: Array = ShipPlan.PARKING[i]
		var kit := ""
		for u in list:
			if u.type == p[0]:
				kit = u.kit if u.kit != "" else "-"
				list.erase(u)
				break
		if _units.has(i) and _units[i][0] == kit: continue
		if _units.has(i):
			_units[i][1].queue_free()
			_units.erase(i)
		if kit == "": continue
		var n := Models.node(p[0], 0, "" if kit == "-" else kit)
		n.transform = Transform3D(Basis(Vector3.UP, -p[4]).scaled(Vector3.ONE * SCALE), Vector3(p[1], p[2], p[3]))
		for m in n.get_children():
			if m is MeshInstance3D: m.layers = rooms.hangar.layer
		rooms["dock" if p[1] < ShipPlan.ROOMS.hangar.r.position.x else "hangar"].n.add_child(n)
		_units[i] = [kit, n]


static func _puffs(n: int, life: float, size: float, up: float, colors: Array, add: bool) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = n
	c.lifetime = life
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.emission_box_extents = Vector3(0.5, 0.1, 0.4)
	c.direction = Vector3.UP
	c.spread = 14.0
	c.gravity = Vector3(0, 0.4, 0)
	c.initial_velocity_min = up * 0.6
	c.initial_velocity_max = up
	c.angle_max = 360.0
	c.scale_amount_min = size * 0.6
	c.scale_amount_max = size
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.35))
	curve.add_point(Vector2(0.35 if add else 1.0, 1.0))
	if add: curve.add_point(Vector2(1, 0.1))
	c.scale_amount_curve = curve
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	c.color_ramp = g
	var quad := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft()
	quad.material = m
	c.mesh = quad
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return c


static var _dot: GradientTexture2D

static func _soft() -> GradientTexture2D:
	if _dot == null:
		_dot = GradientTexture2D.new()
		_dot.width = 64
		_dot.height = 64
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
		_dot.gradient = Gradient.new()
		_dot.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		_dot.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	return _dot


func _make_fire(q: Room) -> void:
	q.fire = Node3D.new()
	q.fire.position = q.o.fire_at
	q.n.add_child(q.fire)
	q.fire.add_child(_puffs(26, 0.8, 0.9, 1.9, [Color(1.0, 0.75, 0.3, 0.9), Color(1.0, 0.35, 0.08, 0.7), Color(0.4, 0.05, 0.02, 0.0)], true))
	var smoke := _puffs(26, 3.2, 2.0, 1.1, [Color(0.10, 0.09, 0.08, 0.0), Color(0.09, 0.08, 0.075, 0.5), Color(0.06, 0.06, 0.06, 0.0)], false)
	smoke.position.y = 0.8
	q.fire.add_child(smoke)
	var l := OmniLight3D.new()
	l.position.y = 0.9
	l.omni_range = 9.0
	l.light_color = Color(1.0, 0.45, 0.15)
	l.light_cull_mask = (q.layer if ShipPlan.closed(q.id) else 0xFFFFF) | PEOPLE
	q.fire.add_child(l)


func _spark(q: Room, p: Vector3) -> void:
	if q.sparks == null:
		var c := _puffs(22, 0.7, 0.05, 3.0, [Color(1.0, 0.95, 0.7), Color(1.0, 0.6, 0.2), Color(1.0, 0.25, 0.05, 0.0)], true)
		c.emission_box_extents = Vector3(0.05, 0.05, 0.05)
		c.gravity = Vector3(0, -7.0, 0)
		c.spread = 70.0
		c.one_shot = true
		c.explosiveness = 0.9
		q.body.add_child(c)
		q.sparks = c
	q.sparks.position = p
	q.sparks.restart()
