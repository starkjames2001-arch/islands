class_name RefitDecks
extends Node3D
## What stands in the places of the ship that are on the open decks and on the hull. A part of the carrier in World, in the coordinates of
## the ship. The shapes (RefitModels) are made in worker threads. All things that do not move are three meshes, so they cost few draw calls.

const GROUPS := {"bays": ["aft_port", "aft_star", "fore_port", "fore_star"], "tops": ["bow_gun", "bow_mount", "deck_mount", "roof_mount"], "hull": ["hull"]}
const LAYERS := 3 ## 2: the lamps of the main deck shine on it
const LOOK_AGAIN := 0.15 ## seconds
const NEAR := 90.0 ## small things and lights only when the camera is nearer
const PEOPLE := 1 << 19

static var _kits := {} ## text of RefitModels.key() -> Kit. They stay for the next war
static var _meshes := {} ## things that move -> mesh

var refit: ShipRefit
var calm := false ## no light that flickers
var changed := true ## World reads it, takes the gun from here, and makes it false
var gun := {} ## the gun that works: {mesh, at, gun_y, muzzle}, or empty
var nodes: Array[MeshInstance3D] = [] ## all large parts, for flash and burn

var _keys := {} ## place -> text of the model that is shown
var _tasks := {} ## text -> [task, box for the Kit]
var _dirty := {} ## groups that need a new mesh
var _groups := {} ## group -> MeshInstance3D
var _flaks: Array[Dictionary] = []
var _heads := MultiMeshInstance3D.new()
var _mast := MeshInstance3D.new()
var _mast_on := false
var _lid := MeshInstance3D.new()
var _lid_at := Transform3D()
var _lid_open := 9.0 ## seconds since a missile left
var _fans: Array[MeshInstance3D] = []
var _signs: Array[RefitSign] = []
var _weld := OmniLight3D.new()
var _glow := OmniLight3D.new()
var _look_in := 0.0
var _t := 0.0


## r = null: a ship from before there was shipbuilding.
func setup(r: ShipRefit) -> RefitDecks:
	refit = r if r != null else old_ship()
	for id: String in GROUPS:
		_groups[id] = _part(id != "tops")
	for id: String in ["flak", "mast", "lid", "fan"]:
		if not _meshes.has(id):
			_meshes[id] = {"flak": RefitModels.flak_head, "mast": RefitModels.mast_head, "lid": RefitModels.lid, "fan": RefitModels.fan}[id].call().mesh()
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = _meshes.flak
	m.instance_count = 4
	_heads.multimesh = m
	_heads.material_override = Models.material()
	_heads.custom_aabb = AABB(Vector3(-45, 12, -9), Vector3(84, 20, 26))
	_heads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_heads)
	for q: Array in [[_mast, "mast"], [_lid, "lid"]]:
		q[0].mesh = _meshes[q[1]]
		q[0].material_override = Models.material()
		add_child(q[0])
	for i in 2:
		var f := _part(true)
		f.mesh = _meshes.fan
		f.visibility_range_end = 40.0
		_fans.append(f)
	for l: OmniLight3D in [_weld, _glow]:
		l.light_cull_mask = 2 | PEOPLE
		l.visible = false
		add_child(l)
	_weld.light_color = Color(0.7, 0.88, 1.0)
	_weld.omni_range = 11.0
	_glow.light_color = Color(1.0, 0.5, 0.18)
	_glow.omni_range = 7.5
	for id: String in RefitModels.OUTSIDE:
		if id != "hull" and id != "roof_mount": # their signs are in rooms: ShipInside
			_signs.append(RefitSign.new().setup(id, LAYERS))
			add_child(_signs[-1])
	# the first time all at once: the picture is black then
	var all := []
	for id: String in RefitModels.OUTSIDE:
		_keys[id] = RefitModels.key(refit, id)
		if not _kits.has(_keys[id]):
			all.append(_keys[id])
	var out := []
	out.resize(all.size())
	if not all.is_empty():
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int) -> void: out[i] = RefitModels.make(all[i]), all.size()))
	for i in all.size():
		_kits[all[i]] = out[i]
	for id: String in GROUPS:
		_merge(id)
	_moving_parts()
	return self


static func old_ship() -> ShipRefit:
	var r := ShipRefit.new()
	for id: String in RefitRules.SLOTS:
		var item: String = RefitRules.OLD_WAR.get(id, "")
		r.slots[id] = {"state": "ok" if item != "" else "empty", "item": item, "hp": 100.0, "on": true, "find": ""}
	return r


func _exit_tree() -> void:
	for q: Array in _tasks.values():
		WorkerThreadPool.wait_for_task_completion(q[0])
	_tasks.clear()


func _part(no_shadow: bool) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.material_override = Models.material()
	n.layers = LAYERS
	if no_shadow: # under the flight deck, and flat on the hull
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	nodes.append(n)
	return n


func _merge(group: String) -> void:
	var all := Kit.new()
	for id: String in GROUPS[group]:
		var k: Kit = _kits[_keys[id]]
		all.pos.append_array(k.pos)
		all.nrm.append_array(k.nrm)
		all.col.append_array(k.col)
	_groups[group].mesh = all.mesh()


# ---------- what is where ----------

func _moving_parts() -> void:
	changed = true
	_flaks.clear()
	_mast_on = false
	_lid.visible = false
	gun = {}
	var fans := 0
	for id: String in RefitModels.OUTSIDE:
		var p: PackedStringArray = _keys[id].split("|")
		if p[1] != "ok" and p[1] != "bad":
			continue
		var frames: Array = RefitModels.places(id, p[2]) if id != "hull" else []
		match p[2]:
			"heavy_gun", "light_gun":
				if not _meshes.has(p[2]):
					_meshes[p[2]] = RefitModels.gun_head(p[2]).mesh()
				var g: Dictionary = AimRules.DECK_GUNS[p[2]]
				gun = {"mesh": _meshes[p[2]], "at": g.at - Vector3(0, RefitModels.BARREL[p[2]], 0), "gun_y": g.at.y, "muzzle": g.long}
			"flak":
				for f: Array in frames:
					var at: Vector3 = f[0] * RefitModels.FLAK_HEAD
					var rest := PI / 2 * signf(at.z) + (0.5 if at.x < 0 else -0.5) * signf(at.z)
					_flaks.append({"slot": id, "at": at, "rest": rest, "yaw": rest, "aim": rest, "hot": 0.0, "bad": p[1] == "bad"})
			"mast":
				_mast_on = true
				_mast.position = frames[0][0] * Vector3(0, RefitModels.MAST_HEAD, 0)
			"launcher":
				var c := RefitModels.cell(frames[0][1], 0, 0)
				_lid_at = frames[0][0] * Transform3D(Basis(), c + Vector3(-0.62, 0.06, 0))
				_lid.transform = _lid_at
				_lid.visible = true
			"generator":
				if fans < 2:
					_fans[fans].transform = RefitModels.fan_at(id)
					_fans[fans].set_meta("slot", id)
					fans += 1
	for i in 2:
		_fans[i].visible = i < fans
	_mast.visible = _mast_on
	_heads.multimesh.visible_instance_count = _flaks.size()
	_heads.visible = not _flaks.is_empty()


## An anti-air gun turns to this place and fires. Returns the end of its barrels, or null: there is no such gun.
func fire_flak(at: Vector3) -> Variant:
	var best := {}
	var most := -INF
	for f in _flaks:
		if not refit.slots[f.slot].on:
			continue
		var d: Vector3 = at - f.at
		# the gun on the side of the enemy, and not always the same one
		var good := Vector2(d.x, d.z).normalized().dot(Vector2(f.at.x * 0.2, f.at.z).normalized()) + randf() * 0.9
		if good > most:
			most = good
			best = f
	if best.is_empty():
		return null
	best.aim = atan2(at.z - best.at.z, at.x - best.at.x)
	best.yaw = lerp_angle(best.yaw, best.aim, 0.7)
	best.hot = 1.6
	return best.at + Basis(Vector3.UP, -best.yaw) * RefitModels.FLAK_MUZZLE


## A missile leaves.
func open_lid() -> void:
	_lid_open = 0.0


## The top of the tube that a missile leaves, or null: there is no launcher.
func lid_top() -> Variant:
	return _lid_at * Vector3(0.62, 0.4, 0) if _lid.visible else null


## Where the torpedo tubes are, or null.
func tubes_at() -> Variant:
	for id: String in _keys:
		var p: PackedStringArray = _keys[id].split("|")
		if p[2] == "tubes" and p[1] in ["ok", "bad"]:
			return RefitModels.places(id, "tubes")[0][0] * Vector3(0, 1.2, 0)
	return null


# ---------- each picture ----------

## at: the place of the ship in the world. eye: the camera in the world
func sync(dt: float, at: Transform3D, eye: Vector3, fx: Fx, now: float) -> void:
	_look_in -= dt
	if _look_in <= 0.0:
		_look_in = LOOK_AGAIN
		_look()
	for text: String in _tasks:
		if WorkerThreadPool.is_task_completed(_tasks[text][0]):
			WorkerThreadPool.wait_for_task_completion(_tasks[text][0])
			_kits[text] = _tasks[text][1][0]
			_tasks.erase(text)
			_look_in = 0.0
			break
	if not _dirty.is_empty(): # one mesh in each picture
		var group: String = _dirty.keys()[0]
		_dirty.erase(group)
		_merge(group)
	_t += dt
	var away := eye.distance_to(at.origin)
	_turn_things(dt)
	if away < NEAR:
		for s in _signs:
			s.show_refit(refit)
	if fx != null and dt > 0.0:
		_work(dt, at, away, fx)
		_smoke(dt, at, away, fx)
	_glow.visible = _glow.visible and away < NEAR
	if _glow.visible:
		_glow.light_energy = 1.7 + 0.25 * sin(now * 7.0) + 0.15 * sin(now * 17.0)


func _look() -> void:
	var other := false
	for id: String in _keys:
		var text := RefitModels.key(refit, id)
		if text == _keys[id]:
			continue
		if _kits.has(text):
			_keys[id] = text
			other = true
			for group: String in GROUPS:
				if id in GROUPS[group]:
					_dirty[group] = true
		elif not _tasks.has(text):
			var box := [null]
			_tasks[text] = [WorkerThreadPool.add_task(func() -> void: box[0] = RefitModels.make(text)), box]
	if other:
		_moving_parts()
	_glow.visible = false
	for id: String in GROUPS.bays:
		if refit.slots[id].item == "smelter" and refit.slots[id].state == "ok" and refit.slots[id].on:
			_glow.visible = true
			_glow.position = RefitModels.places(id)[0][0] * Vector3(-RefitModels.places(id)[0][1].x * 0.2, 1.3, 1.9)


func _turn_things(dt: float) -> void:
	for i in _flaks.size():
		var f := _flaks[i]
		f.hot -= dt
		if f.hot < 0.0 and refit.slots[f.slot].on:
			f.aim = f.rest + 0.7 * sin(_t * 0.35 + i * 2.0)
		f.yaw += clampf(Rules.turn_diff(f.yaw, f.aim), -dt * (6.0 if f.hot > 0.0 else 0.5), dt * (6.0 if f.hot > 0.0 else 0.5))
		_heads.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -f.yaw), f.at))
		_heads.multimesh.set_instance_color(i, Color(0.45, 0.42, 0.4) if f.bad else Color.WHITE)
	if _mast_on:
		_mast.rotate_y(dt * 1.3 * float(_runs("mast")))
	for f in _fans:
		if f.visible and refit.slots[f.get_meta("slot")].on:
			f.rotate_object_local(Vector3.BACK, dt * 14.0)
	if _lid_open < 5.0:
		_lid_open += dt
		var k := smoothstep(0.0, 0.18, _lid_open) * (1.0 - smoothstep(2.0, 3.2, _lid_open))
		_lid.transform = _lid_at * Transform3D(Basis(Vector3.BACK, 1.9 * k), Vector3.ZERO)


func _runs(item: String) -> bool:
	for one: Dictionary in refit.slots.values():
		if one.item == item and one.state == "ok" and one.on:
			return true
	return false


## Sparks and a blue light where the engineers work now: the first job.
func _work(dt: float, at: Transform3D, away: float, fx: Fx) -> void:
	_weld.visible = false
	if refit.queue.is_empty() or not refit.queue[0].slot in RefitModels.OUTSIDE or away > 700.0:
		return
	if fmod(_t, 3.4) > 2.6: # the welder takes a new rod
		return
	var p := RefitModels.weld_at(refit.queue[0].slot, int(_t / 1.7))
	if randf() < dt * 22.0:
		for i in 2:
			fx.puff(at * p, Vector3(randf_range(-2.4, 2.4), randf_range(0.5, 3.4), randf_range(-2.4, 2.4)), randf_range(0.03, 0.06), 0.55, 0xffe2a0 if i else 0xbfe4ff, 0, 11, Color(5, 0, 0, 0))
	if randf() < dt * 9.0:
		fx.puff(at * p, Vector3.ZERO, 0.16, 0.08, 0xdff2ff, 0.4, 0, Color(8, 0, 0, 0))
	if randf() < dt * 2.0:
		fx.puff(at * p, Vector3(0, 0.8, 0), 0.12, 1.4, 0xb9bdbf, 2.2, 0, Color(0, 0, 0.8, 0.3))
	if away < NEAR:
		_weld.visible = true
		_weld.position = p + (Vector3(0, 0.3, signf(p.z) * 0.5) if refit.queue[0].slot == "hull" else Vector3(0, 0.3, 0))
		_weld.light_energy = 2.0 if calm else randf_range(1.2, 4.5)


func _smoke(dt: float, at: Transform3D, away: float, fx: Fx) -> void:
	if away > 1500.0:
		return
	for id: String in RefitModels.OUTSIDE:
		var one: Dictionary = refit.slots[id]
		var bay: bool = id in GROUPS.bays
		var hurt: float = 3.0 if one.state == "wreck" else 0.9 if one.state == "ok" and one.hp < RefitModels.DAMAGED else 0.0
		if id != "hull" and hurt > 0.0 and randf() < dt * hurt:
			var f: Array = RefitModels.places(id, one.item)[0]
			var p: Vector3 = f[0] * Vector3(randf_range(-0.4, 0.4) * f[1].x, 1.6, 0)
			if bay: # it goes out at the side of the ship
				fx.puff(at * Vector3(p.x, 12.6, signf(p.z) * 13.0), at.basis * Vector3(0, 2.6, signf(p.z) * 4.0), randf_range(0.6, 1.1) if away > NEAR else 0.35, randf_range(2.0, 3.4) if away > NEAR else 1.4, 0x2f2c2a, 1.9, 0, Color(0, 0, 0.3, 0.7))
				if away < NEAR:
					fx.puff(at * p, Vector3(0, 0.7, 0), 0.3, 1.6, 0x4a4643, 2.0, 0, Color(0, 0, 0.5, 0.1))
			else:
				fx.smoke(at * p, 0.8 if away > NEAR else 0.22, 3.0 if away > NEAR else 1.6, 0x3a3634)
		if bay and one.state == "ok" and one.on and one.item in ["generator", "smelter"] and randf() < dt * 3.0:
			var f: Array = RefitModels.places(id)[0]
			var x: float = -f[1].x / 2 + 0.15 + 2.1 + (f[1].x - 0.3) * 0.38 if one.item == "generator" else -(f[1].x / 2 - 0.1) * 0.42 - 0.1
			fx.puff(at * (f[0] * Vector3(x, 3.7, -1.5)), at.basis * (f[0].basis * Vector3(0, 0.4, -7.0)), 0.18, 0.9, 0x5b5856 if one.item == "generator" else 0x8f8a84, 2.4, 0, Color(0, 0, 1.0, 0.7))
