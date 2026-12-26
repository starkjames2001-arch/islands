class_name Fx
extends Node3D
## Pieces that fly, shells and short lights. All from fixed pools. The CPU writes each piece once, the shader moves it.

const N := 2000
const TN := 160

var time := 0.0
var level := 1.0 ## how many pieces: 0.4 to 1.3
var wind := Vector3.ZERO
var _p := MultiMesh.new()
var _t := MultiMesh.new()
var _pm := ShaderMaterial.new()
var _tm := ShaderMaterial.new()
var _pi := 0
var _ti := 0
var _l: Array[OmniLight3D] = []
var _li := 0


func _ready() -> void:
	var k := Kit.new()
	var ico := IcosaShape.make(k)
	_pm.shader = load("res://world/puff.gdshader")
	_tm.shader = load("res://world/tracer.gdshader")
	_pool(_p, ico, N, _pm)
	var q := QuadMesh.new()
	_pool(_t, q, TN, _tm)
	for i in 5:
		var l := OmniLight3D.new()
		l.omni_range = 60
		l.omni_attenuation = 1.3
		l.light_color = Color(1.0, 0.62, 0.3)
		l.light_energy = 0
		l.visible = false
		add_child(l)
		_l.append(l)


func _pool(m: MultiMesh, mesh: Mesh, n: int, mat: Material) -> void:
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = mesh
	m.instance_count = n
	var off := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3(-1e6, 1, 0)), Vector3.ZERO)
	for i in n:
		m.set_instance_transform(i, off)
	var o := MultiMeshInstance3D.new()
	o.multimesh = m
	o.material_override = mat
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	add_child(o)


## o: glow, flat (1 = foam on the water), drag, drift
func puff(at: Vector3, v: Vector3, size: float, life: float, c: int, grow := 0.9, grav := 0.0, o := Color(0, 0, 0, 0), wait := 0.0) -> void:
	_pi = (_pi + 1) % N
	_p.set_instance_transform(_pi, Transform3D(Basis(v, Vector3(size, grow, grav), Vector3(time + wait, life, randf() * 6.28)), at))
	_p.set_instance_color(_pi, Kit.hex(c))
	_p.set_instance_custom_data(_pi, o)


func tracer(a: Vector3, b: Vector3, dur: float, thick := 0.3, length := 9.0, arc := 1.6, c := Color(1.0, 0.82, 0.45)) -> void:
	_ti = (_ti + 1) % TN
	_t.set_instance_transform(_ti, Transform3D(Basis(b - a, Vector3(thick, length, arc), Vector3(time, maxf(dur, 0.03), 0)), a))
	_t.set_instance_color(_ti, c)


func light(at: Vector3, e: float, rng := 60.0, c := Color(1.0, 0.62, 0.3)) -> void:
	_li = (_li + 1) % _l.size()
	var l := _l[_li]
	l.position = at
	l.light_energy = e
	l.omni_range = rng
	l.light_color = c
	l.visible = true


const GLOW := Color(3.2, 0, 0, 0)
const SMOKE := Color(0, 0, 0.8, 0.5)
const FLAT := Color(0, 1, 0, 0)


func smoke(at: Vector3, size := 1.0, life := 3.0, c := 0x3b3836) -> void:
	puff(at + Vector3(randf() - 0.5, 0, randf() - 0.5) * size, Vector3(randf() - 0.5, 3.0 + randf() * 2.0, randf() - 0.5) * (0.6 + size * 0.5), size * randf_range(0.7, 1.2), life * randf_range(0.7, 1.2), c, 1.9, 0, Color(0, 0, 0.25, 0.7))


func fire(at: Vector3, size := 1.0) -> void:
	puff(at + Vector3(randf() - 0.5, 0, randf() - 0.5) * size * 1.4, Vector3(0, 3.0 + randf() * 3.0, 0) * sqrt(size), size * randf_range(0.5, 0.95), randf_range(0.35, 0.7), [0xffb347, 0xff7a2a, 0xffdf8a][randi() % 3], 0.2, 0, Color(1.7, 0, 0, 0.4))


func muzzle(at: Vector3, dir: Vector3, s: float) -> void:
	for i in 3:
		puff(at + dir * i * 0.8 * s, dir * 6.0 * s, s * (0.75 - i * 0.18), 0.10 + i * 0.02, 0xffd98a, 0.5, 0, GLOW)
	for i in ceili(3 * level):
		puff(at + dir * s, dir * (5.0 + i * 4.0) + Vector3(randf() - 0.5, randf(), randf() - 0.5) * 2.0, s * 0.45, 0.8 + randf() * 0.5, 0xb9b5ab, 1.6, 0, Color(0, 0, 3.0, 0.6))
	light(at + dir * 2, 2.5 * s, 18 + 14 * s)


func boom(at: Vector3, s: float) -> void:
	var q := sqrt(s)
	puff(at + Vector3(0, 0.8, 0), Vector3.ZERO, 2.0 * q, 0.13, 0xfff0c0, 0.6, 0, Color(6, 0, 0, 0))
	for i in ceili(7 * s * level):
		var a := randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var v := (4.0 + randf() * 8.0) * q
		puff(at + Vector3(0, 1, 0), d * v + Vector3(0, 3.0 + randf() * 6.0 * q, 0), 0.85 * q * randf_range(0.6, 1.4), randf_range(0.45, 0.85), [0xffb347, 0xff6a1f, 0xffe08a][i % 3], 0.7, 0, Color(2.0, 0, 2.6, 0))
		puff(at + d * s * 0.5 + Vector3(0, 1.5, 0), d * v * 0.4 + Vector3(0, 4.0 + randf() * 4.0, 0), 0.8 * q * randf_range(0.7, 1.3), 1.8 + randf() * 1.8 * q, [0x3a3633, 0x4b4641, 0x5b554e][i % 3], 1.8, 0, Color(0.0, 0, 1.0, 0.7), 0.08)
		puff(at + Vector3(0, 1, 0), d * v * 1.7 + Vector3(0, 9.0 + randf() * 8.0, 0), 0.24 * q + 0.1, 1.0 + randf() * 0.7, 0x2b2826 if i % 3 else 0xff9a40, 0, 22, Color(0.0 if i % 3 else 2.5, 0, 0.2, 0))
	light(at + Vector3(0, 5, 0), 5.0 * q, 40 + 30 * q)


func splash(x: float, z: float, s: float) -> void:
	var q := sqrt(s)
	var at := Vector3(x, 0.0, z)
	for i in ceili((6 + 9 * s) * level):
		var a := randf() * TAU
		var k := q * (0.6 + randf() * 2.8)
		puff(at + Vector3(cos(a), 0, sin(a)) * q * 0.7, Vector3(cos(a) * k, (9.0 + randf() * 12.0) * q, sin(a) * k), randf_range(0.4, 0.95) * q, randf_range(1.0, 1.7), 0xf4f9f9 if i % 3 else 0xc4d8de, 0.8, 21, Color(0.05, 0, 0.3, 0.2))
	for i in 4:
		var a := randf() * TAU
		puff(at + Vector3(cos(a), 0.15, sin(a)) * q * 2.2, Vector3.ZERO, 2.6 * q, 2.4 + randf(), 0xe8f2f2, 0.7, 0, FLAT)


func dust(at: Vector3, s := 1.0, c := 0xb5a888) -> void:
	var a := randf() * TAU
	puff(at, Vector3(cos(a) * 1.6, 0.9 + randf(), sin(a) * 1.6), s * randf_range(0.35, 0.7), randf_range(0.7, 1.3), c, 1.8, 0, Color(0, 0, 1.2, 0.5))


func frame(dt: float) -> void:
	time += dt
	_pm.set_shader_parameter("time", time)
	_pm.set_shader_parameter("wind_v", wind)
	_tm.set_shader_parameter("time", time)
	for l in _l:
		if l.visible:
			l.light_energy *= exp(-dt * 8.0)
			if l.light_energy < 0.05:
				l.visible = false


class IcosaShape:
	static func make(k: Kit) -> ArrayMesh:
		var g := (1.0 + sqrt(5.0)) / 2.0
		var v := []
		for a: float in [-1.0, 1.0]:
			for b: float in [-g, g]:
				v.append(Vector3(0, a, b).normalized())
				v.append(Vector3(a, b, 0).normalized())
				v.append(Vector3(b, 0, a).normalized())
		for i in 12:
			for j in range(i + 1, 12):
				for q in range(j + 1, 12):
					if v[i].distance_to(v[j]) < 1.1 and v[j].distance_to(v[q]) < 1.1 and v[i].distance_to(v[q]) < 1.1:
						k.face(PackedVector3Array([v[i], v[j], v[q]]), Color.WHITE, Vector3.ZERO)
		return k.mesh()
