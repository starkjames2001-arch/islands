class_name SeaRafts
extends Node3D
## People from lost units who wait for a boat (Sim.rafts): an orange raft in the water, or an orange cloth on land, with orange smoke
## that can be seen from far away. At night a red flare goes up. World reads Sim.rafts and gives it to sync().

const ORANGE := 0xf07a1c
const SMOKE := 0xf58a2c
const FAR := 2600.0 ## metres: no smoke for a camera further away
const BIT := 0.45 ## seconds between two pieces of smoke
const FLARE := 9.0 ## seconds between two flares

static var _meshes := {}

var _all := {} ## id -> {n, next, flare}
var _t := 0.0


func sync(dt: float, list: Variant, w: World, eye: Vector3) -> void:
	if not list is Array or list.is_empty() and _all.is_empty():
		return
	_t += dt
	var live := {}
	for raft: Dictionary in list:
		live[raft.id] = true
		var land: bool = raft.isle != ""
		var one: Dictionary = _all.get(raft.id, {})
		if one.is_empty():
			var n := MeshInstance3D.new()
			n.material_override = Models.material()
			n.visibility_range_end = 1500.0
			add_child(n)
			one = {"n": n, "next": 0.0, "flare": 0.0, "count": -1}
			_all[raft.id] = one
		if one.count != mini(4, raft.who.size()):
			one.count = mini(4, raft.who.size())
			one.n.mesh = _mesh(land, one.count)
		var y := w.ground_y(raft.x, raft.z) if land else Sea.Y + 0.35 + w.sea.wave(raft.x, raft.z)
		var tip := 0.0 if land else 0.09 * sin(_t * 1.7 + raft.id)
		one.n.transform = Transform3D(Basis(Vector3.UP, raft.id * 1.3 + (0.0 if land else _t * 0.05)) * Basis(Vector3.RIGHT, tip), Vector3(raft.x, y, raft.z))
		if dt <= 0.0 or one.n.position.distance_to(eye) > FAR:
			continue
		var at: Vector3 = one.n.position + Vector3(0, 1.4, 0)
		if _t >= one.next:
			one.next = _t + BIT / maxf(0.5, w.fx.level)
			w.fx.puff(at, Vector3(randf_range(-0.4, 0.4), randf_range(4.5, 6.0), randf_range(-0.4, 0.4)), randf_range(1.3, 1.9), randf_range(6.0, 8.0), SMOKE, 1.5, 0, Color(0.12, 0, 0.12, 0.75))
		if w.night > 0.35 and _t >= one.flare:
			one.flare = _t + FLARE
			w.fx.puff(at, Vector3(randf_range(-1.5, 1.5), 26.0, randf_range(-1.5, 1.5)), 0.9, 5.0, 0xff5a3a, 0.1, 7.0, Color(4.0, 0, 0, 0.3))
	for id: int in _all.keys():
		if not live.has(id):
			_all[id].n.queue_free()
			_all.erase(id)


static func _mesh(land: bool, people: int) -> ArrayMesh:
	var name := "%s %d" % [land, people]
	if not _meshes.has(name):
		_meshes[name] = model(land, people).mesh()
	return _meshes[name]


static func model(land: bool, people: int) -> Kit:
	var k := Kit.new()
	if land: # a cloth on the ground, for the pilots
		k.box(3.6, 0.12, 2.4, 0, 0.1, 0, ORANGE)
		k.box(0.5, 0.14, 2.4, 0, 0.11, 0, 0xf2efe6)
	else:
		for i in 8: # the ring
			var a := i * TAU / 8.0
			var b := (i + 1) * TAU / 8.0
			k.beam(Vector3(cos(a) * 1.7, 0.2, sin(a) * 1.7), Vector3(cos(b) * 1.7, 0.2, sin(b) * 1.7), 0.62, ORANGE if i % 2 else 0xf2efe6)
		k.cyl(1.6, 1.6, 0.12, 0, 0.02, 0, 0x2f3a3f, 8)
	for i in people:
		var a := i * TAU / people + 0.6
		var r := 0.0 if people == 1 else 0.8
		var x := cos(a) * r + (0.0 if not land else 2.6)
		var z := sin(a) * r
		k.box(0.5, 0.75, 0.6, x, 0.15, z, ORANGE, -a) # the life jacket
		k.box(0.34, 0.36, 0.34, x, 0.92, z, 0xd9a878, -a)
		k.box(0.4, 0.14, 0.4, x, 1.2, z, 0x2b2a2c, -a)
		if i == 0: # one waves
			k.beam(Vector3(x, 0.75, z + 0.3), Vector3(x + 0.1, 1.7, z + 0.65), 0.16, ORANGE)
	return k
