class_name NatureFx
extends Node3D
## Pictures of Nature: ash and lava, high water, falling rocks, snow, smoke and the signal fire. It only reads sim.nature.

const FAR := 1400.0
const STONES := 26

var w: World
var _water := MeshInstance3D.new()
var _wmat := StandardMaterial3D.new()
var _wood := MeshInstance3D.new()
var _bombs: Array = [] ## [from, to, start, time]
var _stones := MultiMeshInstance3D.new()
var _roll: Array = [] ## [place, speed, size, seconds left]
var _up := 0.0 ## 0 to 1: how high the tide is
var _t := 0.0


func setup(world: World) -> void:
	w = world
	add_child(_water)
	_wmat.albedo_color = Color(0.17, 0.42, 0.44, 0.72)
	_wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wmat.roughness = 0.15
	_water.material_override = _wmat
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water.hide()
	var k := Kit.new()
	for i in 6: # wood for the signal fire
		var a := i * TAU / 6.0
		k.beam(Vector3(cos(a) * 1.7, 0, sin(a) * 1.7), Vector3(-cos(a) * 0.2, 2.6, -sin(a) * 0.2), 0.28, 0x5a4330)
	k.cyl(2.2, 2.3, 0.3, 0, 0, 0, 0x4a4341, 8)
	for i in 3:
		k.box(1.0, 0.7, 0.7, 3.4 + i * 0.4, 0, -2.0 + i * 1.6, [0xc98a4b, 0x6f8a86, 0x9b6b3c][i], i * 0.5)
	_wood.mesh = k.mesh()
	_wood.material_override = Models.material()
	add_child(_wood)
	_wood.hide()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Flora.rock(0)
	mm.instance_count = STONES
	mm.visible_instance_count = 0
	_stones.multimesh = mm
	_stones.material_override = Models.material()
	add_child(_stones)


func event(e: Dictionary) -> void:
	var at := Vector3(e.x, maxf(w.ground_y(e.x, e.z), 0.0), e.z)
	match e.stage:
		"warn":
			for i in 10:
				w.fx.dust(at + Vector3(randf_range(-9, 9), 1, randf_range(-9, 9)), 2.5)
		"fall":
			_bombs.append([_crater(e.island), at, _t, e.time])
		"hit":
			match e.kind:
				"eruption":
					w._boom(at, 2.2)
					for i in 7:
						var a := randf() * TAU
						w.fx.puff(at + Vector3(0, 1, 0), Vector3(cos(a) * 6, randf_range(6, 12), sin(a) * 6), 0.5, 1.4, 0xff7a2a, 0.0, 18, Fx.GLOW)
				"rocks", "avalanche":
					_slide(e, at)
		"help":
			for i in 12:
				w.fx.puff(at + Vector3(0, 3, 0), Vector3(randf_range(-2, 2), randf_range(8, 16), randf_range(-2, 2)), 0.5, 1.6, 0xffe9b0, 0.1, 8, Fx.GLOW)


## The top of the volcano in the world.
func _crater(id: String) -> Vector3:
	var q: IslandMesh = w.isles[id]
	var p := Land.spot(q.coast, Land.SPEC[id].peaks[0].at)
	return Vector3(q.cx + p.x, q.height(q.cx + p.x, q.cz + p.y) + 6.0, q.cz + p.y)


func _slide(e: Dictionary, at: Vector3) -> void:
	var one: IslandMesh = w.isles[e.island]
	var spec: Dictionary = Land.SPEC[e.island].peaks[0]
	var top := Land.spot(one.coast, [PI, spec.at[1]])
	var from := Vector3(one.cx + top.x, 0, one.cz + top.y)
	var snow: bool = e.kind == "avalanche"
	var way := (at - from) * Vector3(1, 0, 1)
	var n := way.normalized()
	for i in (60 if snow else 26):
		var side := n.cross(Vector3.UP) * randf_range(-20, 20)
		var p := from + way * randf_range(0.35, 1.0) + side
		p.y = w.ground_y(p.x, p.z) + 1.0
		w.fx.puff(p, n * randf_range(8, 16) + Vector3(0, 2, 0), randf_range(1.4, 3.2) if snow else 1.6, randf_range(1.6, 3.4), 0xf2f5f6 if snow else 0x9a9186, 1.8, 0, Color(0, 0, 0.8, 0.3), randf() * 0.8)
	for i in 13:
		var side := n.cross(Vector3.UP) * randf_range(-18, 18)
		_roll.append([from + way * 0.45 + side, n * randf_range(11, 19), randf_range(0.6, 1.5), randf_range(2.0, 3.0), snow])
	while _roll.size() > STONES:
		_roll.pop_front()
	w.shake = maxf(w.shake, 0.8 * w._near(at))


func sync(dt: float, eye: Vector3) -> void:
	if dt <= 0.0:
		return
	_t += dt
	var n: Variant = w.sim.get("nature")
	var run: bool = n is Dictionary and n.get("stage", "") == "run"
	var kind: String = n.kind if n is Dictionary and n.get("kind", "") != "" else ""
	_tide(dt, run and kind == "tide", eye)
	_fly()
	_rolls(dt)
	_wood.visible = run and kind == "signal"
	if kind == "":
		return
	var one: IslandMesh = w.isles[n.island]
	if eye.distance_to(Vector3(one.cx, 0, one.cz)) > FAR:
		return
	var many := w.fx.level
	match kind:
		"eruption":
			var c := _crater(n.island)
			if _luck(dt, (9.0 if run else 3.0) * many):
				w.fx.puff(c, Vector3(randf_range(-2, 2), randf_range(13, 22), randf_range(-2, 2)), randf_range(4, 7), randf_range(5, 8), [0x5d5551, 0x6e6661, 0x49433f][randi() % 3], 1.9, 0, Color(0, 0, 0.18, 0.7))
			if run and _luck(dt, 22.0 * many):
				w.fx.puff(c, Vector3(randf_range(-9, 9), randf_range(14, 26), randf_range(-9, 9)), randf_range(0.7, 1.5), 2.4, 0xff7a2a, 0.0, 14, Color(4, 0, 0, 0))
			if run and _luck(dt, 1.2):
				w.fx.light(c + Vector3(0, 6, 0), 5.0, 90.0, Color(1.0, 0.45, 0.2))
			if run and _luck(dt, 6.0 * many): # ash falls
				w.fx.puff(Vector3(one.cx + randf_range(-one.r, one.r), 38, one.cz + randf_range(-one.r, one.r)), Vector3(0, -5, 0), 0.25, 6.0, 0x8b8580, 0, 0, Color(0, 0, 0, 0.6))
		"smoke":
			for i in 3:
				if _luck(dt, (3.5 if run else 0.8) * many):
					var a: float = one.dock + 1.0 + i * 1.7
					var p := Vector2.from_angle(a) * one.coast.shore(a) * 0.72
					var at := Vector3(one.cx + p.x, one.height(one.cx + p.x, one.cz + p.y) + 1.0, one.cz + p.y)
					w.fx.puff(at, Vector3(randf_range(-3, 3), randf_range(4, 8), randf_range(-3, 3)), randf_range(3.0, 5.0), randf_range(5, 8), [0x3b3735, 0x4a4542][randi() % 2], 1.8, 0, Color(0, 0, 0.3, 0.9))
					w.fx.fire(at, 1.8)
		"rocks", "avalanche":
			if not run and _luck(dt, 3.0):
				w.fx.dust(Vector3(n.x, w.ground_y(n.x, n.z) + 1.0, n.z) + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * n.r, 1.6, 0xf2f5f6 if kind == "avalanche" else 0x9a9186)
		"signal":
			var at := Vector3(n.x, w.ground_y(n.x, n.z), n.z)
			_wood.position = at
			if _luck(dt, 12.0 * many):
				w.fx.fire(at + Vector3(0, 1.4, 0), 1.7)
			if _luck(dt, 3.0 * many):
				w.fx.puff(at + Vector3(0, 3, 0), Vector3(randf_range(-0.6, 0.6), randf_range(7, 10), randf_range(-0.6, 0.6)), 1.5, 7.0, 0xd9853f, 1.6, 0, Color(0.1, 0, 0.12, 0.5))


func _luck(dt: float, each_second: float) -> bool:
	return randf() < dt * each_second


func _tide(dt: float, on: bool, eye: Vector3) -> void:
	_up = move_toward(_up, 1.0 if on else 0.0, dt / 8.0)
	_water.visible = _up > 0.01
	if not _water.visible:
		return
	var one: IslandMesh = w.isles["saltmarsh"]
	if _water.mesh == null:
		var k := Kit.new()
		for i in 96:
			var a := TAU * i / 96
			var b := TAU * (i + 1) / 96
			var p := Vector2.from_angle(a) * (one.coast.shore(a) - 1.0)
			var q := Vector2.from_angle(b) * (one.coast.shore(b) - 1.0)
			k.tri(Vector3.ZERO, Vector3(q.x, 0, q.y), Vector3(p.x, 0, p.y), Color.WHITE)
		_water.mesh = k.mesh()
	_water.position = Vector3(one.cx, lerpf(Sea.Y - 0.1, 1.35, smoothstep(0.0, 1.0, _up)) + sin(_t * 1.1) * 0.05, one.cz)
	if eye.distance_to(_water.position) < 500.0 and _luck(dt, 8.0):
		var a := randf() * TAU
		var p := Vector2.from_angle(a) * one.r * sqrt(randf()) * 0.9
		w.fx.puff(_water.position + Vector3(p.x, 0.1, p.y), Vector3.ZERO, 1.4, 1.6, 0xe8f2f2, 0.6, 0, Fx.FLAT)


## Lava bombs fly in an arc, and glow and smoke all the way.
func _fly() -> void:
	for i in range(_bombs.size() - 1, -1, -1):
		var b: Array = _bombs[i]
		var k: float = (_t - b[2]) / b[3]
		if k >= 1.0:
			_bombs.remove_at(i)
			continue
		var p: Vector3 = (b[0] as Vector3).lerp(b[1], k) + Vector3(0, 46.0 * 4.0 * k * (1.0 - k), 0)
		w.fx.puff(p, Vector3.ZERO, 1.5, 0.16, 0xff8a35, 0.2, 0, Color(5, 0, 0, 0))
		w.fx.puff(p, Vector3(0, 1, 0), 0.9, 1.6, 0x4a4240, 1.4, 0, Color(0, 0, 0.4, 0.5))


func _rolls(dt: float) -> void:
	var mm := _stones.multimesh
	for i in range(_roll.size() - 1, -1, -1):
		var q: Array = _roll[i]
		q[3] -= dt
		q[0] += q[1] * dt
		q[1] *= exp(-dt * 0.5)
		if q[3] <= 0.0:
			_roll.remove_at(i)
	mm.visible_instance_count = _roll.size()
	for i in _roll.size():
		var q: Array = _roll[i]
		var hop := absf(sin(q[3] * 7.0)) * 1.4
		var p := Vector3(q[0].x, w.ground_y(q[0].x, q[0].z) + q[2] * 0.6 + hop, q[0].z)
		var turn := Basis(Vector3(-q[1].z, 0, q[1].x).normalized() * -1.0, -q[3] * 5.0)
		mm.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * q[2] * minf(1.0, q[3] * 3.0)), p))
		mm.set_instance_color(i, Color(0.93, 0.95, 0.96) if q[4] else Color(0.43, 0.44, 0.47))
