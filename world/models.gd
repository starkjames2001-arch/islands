class_name Models
extends RefCounted
## All 3D models, made from simple blocks. There are no model files. Models point to +x. Sizes are metres.
## A model: {body, gun, gun_at, muzzle, gun_y, spin: [{mesh, at, axis, speed}], shell, scale} and more for the ships
##   gun_at: middle of the turret. muzzle: from there to the end of the barrel. gun_y: height of the barrel above the base.
##   shell: carrier only, the outside of the bridge. Hide it while the camera is inside.

const ORANGE := 0xe07b2a
const RED := 0x9c2420
const GREY := 0x7d868c
const DARK := 0x3d444a
const DECK := 0x50575d
const STEEL := 0x9aa3a8
const BLACK := 0x23282c
const WOOD := 0x7a5a3c
const WHITE := 0xe4e6e2
const YELLOW := 0xd9a93a
const GLASS := 0x1c2a33
const WARM := 0xffd79a
const MESHES := ["body", "gun", "shell", "house", "dark", "dock", "gate", "ramp"]
const MARK := [ORANGE, 0xb02a24, 0xd0b440]

## Deck of the enemy carrier, in metres. The ship of the player is in cargo_ship.gd. All numbers: Rules.deck()
const DECK_Y := 12.48
const LANE := -2.0
const START := -36.0
const LIFT := Vector2(-28, -6)
## How far the middle of an aircraft is above the deck
const GEAR := {"scout": 1.7, "striker": 1.72, "lifter": 2.42}

static var _cache := {}
static var _mat: ShaderMaterial


## The one material of all models.
static func material() -> ShaderMaterial:
	if not _mat:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://world/kit.gdshader")
	return _mat


static func get_model(type: String, side := 0, kit := "") -> Dictionary:
	var key := "%s|%d|%s" % [type, side, kit]
	if not _cache.has(key):
		var m: Dictionary
		match type:
			"tank": m = _tank(side, kit)
			"soldiers": m = Soldiers.boat(side, kit)
			"gunboat": m = _gunboat(side, kit)
			"scout": m = _scout(side, kit)
			"striker": m = _striker(side, kit)
			"lifter": m = _lifter(side)
			"barge": m = _barge(side)
			"cargo": m = _cargo()
			"carrier": m = CargoShip.model() if side == 0 else _carrier(side)
			"tower": m = _tower(side)
			"flak": m = _flak(side)
			"pump": m = _pump(side, kit)
			"factory": m = _factory(side)
			"command": m = _command(side)
			"robot": m = _robot(side)
			"missile": m = _missile(side)
			"torp": m = _torp(side)
			"trench": m = FieldModels.trench(side)
			"house": m = FieldModels.house(side, kit)
			"scaffold": m = _scaffold()
			_:
				push_error("No model: " + type)
				m = _cargo()
		_cache[key] = _pack(m)
	return _cache[key]


## A complete model as a node, for pictures in the UI. It uses the same meshes.
static func node(type: String, side := 0, kit := "") -> Node3D:
	var m := get_model(type, side, kit)
	var n := Node3D.new()
	for k: String in ["body", "gun", "shell", "house", "dark"]:
		if m.has(k):
			var i := MeshInstance3D.new()
			i.mesh = m[k]
			i.material_override = material()
			if k == "gun":
				i.position = m.gun_at
			n.add_child(i)
	if m.has("gate"):
		for j in 4:
			var i := MeshInstance3D.new()
			i.mesh = m.gate
			i.material_override = material()
			i.transform = CargoShip.gate_xf(j, 0.0)
			n.add_child(i)
	for s in m.get("spin", []):
		var i := MeshInstance3D.new()
		i.mesh = s.mesh
		i.material_override = material()
		i.position = s.at
		n.add_child(i)
	return n


static func _pack(m: Dictionary) -> Dictionary: # Kits to meshes, all numbers in metres
	var s: float = m.get("scale", 1.0)
	for k: String in MESHES:
		if m.has(k):
			m[k] = (m[k] as Kit).mesh(s)
	if m.has("gun_at"):
		m.gun_at = m.gun_at * s
		m.muzzle *= s
		m.gun_y *= s
	var done := {}
	for p in m.get("spin", []):
		if p.mesh is Kit:
			if not done.has(p.mesh):
				done[p.mesh] = (p.mesh as Kit).mesh(s)
			p.mesh = done[p.mesh]
		p.at = p.at * s
	return m


static func _ship(l: float, w: float, bow := 0.3, stern := 0.85) -> Array:
	return [[l / 2, 0], [l / 2 - l * bow * 0.45, -w * 0.33], [l / 2 - l * bow, -w / 2], [-l / 2 + 1, -w / 2], [-l / 2, -w / 2 * stern], [-l / 2, w / 2 * stern], [-l / 2 + 1, w / 2], [l / 2 - l * bow, w / 2], [l / 2 - l * bow * 0.45, w * 0.33]]


static func _missile(side: int) -> Dictionary:
	var k := Kit.new()
	k.tube(0.42, 4.6, -0.2, 0, 0, WHITE, 8)
	k.tube(0.1, 1.1, 2.65, 0, 0, MARK[side], 8, 0, 0, 0.42)
	for x in [1.4, -1.2]:
		k.tube(0.44, 0.18, x, 0, 0, MARK[side], 8)
	k.box(1, 0.08, 3.4, -0.2, -0.04, 0, STEEL)
	k.box(0.8, 1.6, 0.08, -2.3, -0.8, 0, MARK[side])
	k.box(0.8, 0.08, 1.8, -2.3, -0.04, 0, MARK[side])
	k.box(1.4, 0.3, 0.4, -0.8, -0.65, 0, DARK)
	k.ball(0.4, -2.6, 0, 0, 0xffc060, 6, Vector3.ONE, 0.0)
	return {"body": k, "scale": 1.3}


static func _torp(side: int) -> Dictionary:
	var k := Kit.new()
	k.tube(0.36, 5.0, 0, 0, 0, 0x5e6a70, 8)
	k.ball(0.36, 2.5, 0, 0, MARK[side], 8)
	k.tube(0.38, 0.3, 1.5, 0, 0, MARK[side], 8)
	k.box(0.6, 1.3, 0.08, -2.3, -0.65, 0, DARK)
	k.box(0.6, 0.08, 1.3, -2.3, -0.04, 0, DARK)
	return {"body": k, "scale": 1.3}


static func _tank(side: int, kit: String) -> Dictionary:
	var main := 0x5b3a38 if side == 1 else 0x747d72
	var low := 0x4a302f if side == 1 else 0x626b61
	var mk: int = MARK[side]
	var k := Kit.new()
	for s: float in [-1.0, 1.0]:
		# tracks with sloped ends, wheels and skirts
		var z0 := minf(s, s * 2.1)
		var z1 := maxf(s, s * 2.1)
		k.loft([Kit.rect(-2.1, 2.1, z0, z1, 0.05), Kit.rect(-2.75, 2.75, z0, z1, 0.7), Kit.rect(-2.6, 2.6, z0, z1, 1.25)], [Kit.hex(BLACK)], Kit.hex(BLACK))
		k.box(5.2, 0.14, 1.26, 0, 1.25, s * 1.55, main, 0, 0, 0.05)
		for i in range(-2, 3):
			k.add(Kit.new().cyl(0.4, 0.4, 0.16, 0, -0.08, 0, DARK, 7), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(i * 0.98, 0.5, s * 2.14)))
			k.box(0.86, 0.42, 0.1, i * 0.98, 0.92, s * 2.17, low)
		k.box(0.35, 0.25, 0.3, 2.45, 1.4, s * 1.6, STEEL)
		k.box(0.06, 0.16, 0.22, 2.64, 1.44, s * 1.6, 0xfff2cc, 0, 0, 0, 0.5)
		k.box(0.9, 0.35, 0.6, -1.7, 1.4, s * 1.75, low, 0, 0, 0.06)
		k.box(0.1, 0.12, 0.3, -2.62, 1.05, s * 1.6, 0xff4030, 0, 0, 0, 0.5)
	# hull: sloped nose, sloped back, engine grilles
	k.loft([Kit.rect(-2.3, 2.2, -1.05, 1.05, 0.45), Kit.rect(-2.8, 2.95, -1.05, 1.05, 1.05), Kit.rect(-2.6, 1.75, -1.2, 1.2, 1.9)], [Kit.hex(low), Kit.hex(main)], Kit.hex(main))
	k.box(0.8, 0.06, 2.42, -1.35, 1.89, 0, mk)
	for i in 4:
		k.box(0.1, 0.07, 1.5, -2.35 + i * 0.18, 1.89, 0, BLACK)
	k.box(0.5, 0.5, 1.7, -2.75, 0.95, 0, DARK)
	for s: float in [-0.6, 0.6]:
		k.tube(0.13, 0.5, -2.95, 1.55, s, BLACK, 6)
	k.box(0.55, 0.12, 0.6, 1.3, 1.88, 0.55, low, 0, -0.1)
	k.beam(Vector3(2.75, 0.85, -0.9), Vector3(2.75, 0.85, 0.9), 0.14, DARK)
	var t := Kit.new()
	t.loft([Kit.rect(-1.5, 1.25, -1.15, 1.15, 1.9), Kit.rect(-1.65, 1.6, -1.25, 1.25, 2.35), Kit.rect(-1.35, 0.75, -0.95, 0.95, 3.0)], [Kit.hex(low), Kit.hex(main)], Kit.hex(mk))
	match kit:
		"robots":
			t.box(3.6, 1.5, 2.5, -0.5, 2.5, 0, WHITE, 0, 0, 0.25)
			t.box(3.64, 0.32, 2.54, -0.5, 2.85, 0, mk)
			for s: float in [-0.65, 0, 0.65]:
				t.box(0.08, 1.0, 0.5, -2.32, 2.6, s, BLACK)
				t.box(0.1, 0.12, 0.3, -2.33, 3.25, s, 0x7fe6dc, 0, 0, 0, 0.0)
			t.box(1.5, 0.12, 1.9, -3.05, 1.75, 0, DARK, 0, 0.6)
			t.cyl(0.7, 0.2, 0.4, 0.8, 3.95, 0, STEEL, 8)
			for s: float in [-1.0, 1.0]:
				t.box(1.2, 0.5, 0.06, -0.3, 3.2, s * 1.27, GLASS, 0, 0, 0, 0.5)
		"missile":
			t.cyl(0.6, 0.7, 0.4, 0, 2.9, 0, DARK, 8)
			for s: float in [-1.0, 1.0]:
				t.box(3, 0.95, 1.0, 0.4, 3.0, s * 0.75, main, 0, 0.12, 0.08)
				t.box(0.1, 1.0, 1.06, 0.9, 3.05, s * 0.75, mk, 0, 0.12)
				for q: float in [-0.24, 0.24]:
					for v: float in [0.0, 0.42]:
						t.box(0.2, 0.32, 0.32, 1.86, 3.2 + v, s * 0.75 + q, BLACK, 0, 0.12)
						t.box(0.1, 0.18, 0.18, 1.95, 3.29 + v, s * 0.75 + q, ORANGE, 0, 0.12)
			t.box(0.4, 0.5, 0.4, -0.9, 3.0, 0, DARK)
		"aa":
			for s: float in [-1.0, 1.0]:
				t.box(1.4, 0.8, 0.45, 0.3, 2.6, s * 1.2, DARK, 0, 0, 0.08)
				for y: float in [2.85, 3.2]:
					t.tube(0.09, 3.2, 2.4, y, s * 1.2, BLACK)
					t.tube(0.14, 0.4, 4.0, y, s * 1.2, DARK)
			t.box(0.12, 0.5, 0.12, -0.9, 3.0, 0, DARK)
			t.add(Kit.new().cyl(0.95, 0.35, 0.35, 0, 0, 0, STEEL, 8), Kit.at(-0.8, 3.9, 0, 0, -1.1))
		_:
			t.box(0.5, 0.75, 1.0, 1.55, 2.1, 0, DARK, 0, 0, 0.12)
			t.tube(0.2, 2.8, 2.9, 2.5, 0, DARK, 8)
			t.tube(0.27, 0.7, 2.7, 2.5, 0, main, 8)
			t.box(0.55, 0.42, 0.55, 4.3, 2.29, 0, BLACK, 0, 0, 0.08)
			for s: float in [-1.0, 1.0]:
				for i in 3:
					t.box(0.18, 0.34, 0.18, 0.55 - i * 0.26, 2.7, s * 1.18, DARK, 0, 0.3)
	if kit != "robots" and kit != "missile":
		t.cyl(0.42, 0.46, 0.3, -0.45, 3, 0.4, low, 8)
		t.cyl(0.34, 0.34, 0.06, -0.45, 3.3, 0.4, DARK, 8)
		t.box(0.4, 0.3, 0.35, 0.1, 3, -0.45, DARK, 0, 0, 0.05)
		t.box(0.05, 0.16, 0.26, 0.31, 3.08, -0.45, 0x7fe6dc, 0, 0, 0, 0.5)
		t.box(0.6, 0.5, 1.7, -1.75, 2.25, 0, low)
		t.beam(Vector3(-1.2, 3, -0.7), Vector3(-1.45, 4.9, -0.75), 0.05, BLACK)
	return {"body": k, "gun": t, "gun_at": Vector3.ZERO, "muzzle": 4.4, "gun_y": 2.5, "scale": 1.12}


static func _gunboat(side: int, kit: String) -> Dictionary:
	var main := 0x54474a if side == 1 else 0x8d979c
	var dk := 0x443a3c if side == 1 else DECK
	var mk: int = MARK[side]
	var k := Kit.new()
	var o := _ship(12, 3.6, 0.42)
	k.slab(o, -0.9, 0.1, 0x3a2523 if side == 1 else 0x4b3630, 0.84)
	k.slab(_ship(12.05, 3.62, 0.42), 0.1, 0.75, main, 0.96)
	k.slab(_ship(12.1, 3.7, 0.42), 0.75, 1.0, mk, 1)
	k.slab(o, 1.0, 1.35, main, 1.0, dk)
	# wheelhouse
	k.wedge([-2.9, 0.6, -1.1, 1.1], 1.35, [-2.8, 0.1, -1.0, 1.0], 2.7, main)
	k.wedge([-2.0, 0.15, -0.95, 0.95], 2.7, [-1.9, -0.15, -0.85, 0.85], 3.75, STEEL)
	k.wedge([-1.6, 0.13, -0.98, 0.98], 3.1, [-1.6, 0.03, -0.92, 0.92], 3.5, GLASS)
	k.box(2.2, 0.14, 2.1, -0.95, 3.75, 0, mk, 0, 0, 0.05)
	for i in 3:
		k.box(0.05, 0.2, 0.4, 0.12, 3.18, (i - 1) * 0.58, WARM, 0, 0, 0, 0.5)
	for s: float in [-1.0, 1.0]:
		k.box(0.7, 0.35, 0.06, -1.5, 1.9, s * 1.05, GLASS, 0, 0, 0, 0.5)
		k.box(1.6, 0.45, 0.5, -3.2, 1.35, s * 1.3, ORANGE if side == 0 else 0x6a5a58, 0, 0, 0.14)
		k.rail(PackedVector3Array([Vector3(4.7, 1.35, s * 0.62), Vector3(1.0, 1.35, s * 1.72), Vector3(-4.8, 1.35, s * 1.72)]), 0.6, 1.1, STEEL, 0.05)
	# mast, radar, funnel, back deck
	for s: float in [-0.5, 0.5]:
		k.beam(Vector3(-1.9, 3.8, s), Vector3(-1.6, 6.0, 0), 0.12, DARK)
	k.beam(Vector3(-1.1, 3.8, 0), Vector3(-1.6, 6.8, 0), 0.12, DARK)
	k.box(0.12, 0.12, 1.7, -1.6, 5.7, 0, DARK)
	k.box(0.3, 0.3, 1.3, -1.35, 4.9, 0, WHITE)
	k.ball(0.35, -0.6, 4.15, 0.5, WHITE, 7)
	k.wedge([-3.9, -3.0, -0.4, 0.4], 1.35, [-3.95, -3.3, -0.3, 0.3], 2.9, DARK)
	k.box(0.75, 0.15, 0.7, -3.62, 2.75, 0, mk)
	k.box(1.1, 0.5, 1.5, -4.9, 1.35, 0, DARK, 0, 0, 0.08)
	k.tube(0.1, 1.2, -5.6, 1.9, 0, BLACK)
	k.box(0.3, 0.3, 0.7, 4.4, 1.35, 0, DARK)
	var t := Kit.new()
	if kit == "torpedo":
		t.cyl(0.7, 0.8, 0.4, 0, 0, 0, DARK, 8)
		for s: float in [-0.45, 0.45]:
			t.tube(0.36, 2.8, 0.2, 0.75, s, main, 8)
			t.tube(0.38, 0.2, 1.1, 0.75, s, mk, 8)
			t.tube(0.24, 0.3, 1.7, 0.75, s, ORANGE, 8)
	else:
		t.cyl(0.85, 0.95, 0.25, 0, 0, 0, DARK, 8)
		t.loft([Kit.rect(-0.8, 0.8, -0.72, 0.72, 0.2), Kit.rect(-0.75, 0.55, -0.55, 0.55, 1.0)], [Kit.hex(main)], Kit.hex(mk))
		if kit == "aa":
			for s: float in [-0.8, -0.6, 0.6, 0.8]:
				t.tube(0.07, 2.6, 1.6, 0.85, s, BLACK)
			t.box(0.7, 0.5, 1.9, 0.2, 0.55, 0, DARK)
			t.add(Kit.new().cyl(0.6, 0.2, 0.25, 0, 0, 0, STEEL, 8), Kit.at(-0.5, 1.5, 0, 0, -1.1))
		else:
			for s: float in [-0.28, 0.28]:
				t.tube(0.13, 2.5, 1.7, 0.55, s, BLACK)
				t.tube(0.19, 0.7, 1.0, 0.55, s, DARK)
	return {"body": k, "gun": t, "gun_at": Vector3(2.6, 1.3, 0), "muzzle": 3.0, "gun_y": 1.9, "scale": 1.45}


static func _scout(side: int, kit: String) -> Dictionary:
	var main := 0x6b4a48 if side else 0xc3cbcd
	var mk: int = MARK[side]
	var k := Kit.new()
	k.loft([_yz(-2.5, 0.16, 0.22), _yz(-0.8, 0.36, 0.42), _yz(1.0, 0.4, 0.45), _yz(2.35, 0.2, 0.24)], [Kit.hex(main)], Kit.hex(DARK), true, _lie())
	k.box(0.85, 0.1, 8, 0.1, 0.32, 0, main, 0, 0, 0.03)
	for s: float in [-1.0, 1.0]:
		k.box(0.87, 0.12, 1.1, 0.1, 0.31, s * 3.2, mk)
		k.box(0.24, 0.03, 2.2, -0.36, 0.42, s * 1.7, DARK)
		k.box(0.7, 0.4, 0.06, 0, 0.36, s * 4.0, main)
		k.beam(Vector3(0.1, -0.25, s * 0.3), Vector3(0.1, 0.35, s * 1.6), 0.08, DARK)
		k.beam(Vector3(0.5, -0.3, s * 0.2), Vector3(0.45, -1.05, s * 0.75), 0.08, DARK)
		k.box(0.42, 0.42, 0.12, 0.45, -1.36, s * 0.78, BLACK, 0, 0, 0.1)
		k.beam(Vector3(-2.2, 0.15, 0), Vector3(-2.4, 0.95, s * 0.9), 0.16, mk)
	k.box(0.5, 0.08, 1.9, -2.35, 0.1, 0, main)
	k.beam(Vector3(-2.1, -0.1, 0), Vector3(-2.2, -1.1, 0), 0.07, DARK)
	k.box(0.26, 0.26, 0.1, -2.2, -1.36, 0, BLACK)
	k.box(0.7, 0.22, 0.4, 0.9, 0.36, 0, GLASS)
	if kit == "radar":
		k.cyl(0.14, 0.2, 0.7, -0.5, 0.35, 0, DARK, 6)
		k.cyl(1.5, 1.35, 0.2, -0.5, 1.05, 0, DARK, 12)
		k.cyl(1, 1.5, 0.18, -0.5, 1.25, 0, DARK, 12)
		k.box(2.9, 0.06, 0.42, -0.5, 1.41, 0, WHITE)
	else:
		k.ball(0.32, 1.2, -0.55, 0, BLACK, 7)
		k.box(0.1, 0.2, 0.2, 1.5, -0.65, 0, 0x7fe6dc, 0, 0, 0, 0.0)
	var p := Kit.new()
	p.box(0.08, 1.6, 0.18, 0, -0.8, 0, BLACK)
	p.tube(0.02, 0.3, 0.12, 0, 0, mk, 6, 0, 0, 0.14)
	return {"body": k, "spin": [{"mesh": p, "at": Vector3(2.48, 0, 0), "axis": Vector3.RIGHT, "speed": 40.0}], "scale": 1.25}


# rings of a body that lies along x: loft works in y, _lie turns it
static func _yz(x: float, h: float, w: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(-h, x, -w * 0.5), Vector3(-h * 0.4, x, -w), Vector3(h * 0.5, x, -w), Vector3(h, x, -w * 0.5), Vector3(h, x, w * 0.5), Vector3(h * 0.5, x, w), Vector3(-h * 0.4, x, w), Vector3(-h, x, w * 0.5)])


static func _lie() -> Transform3D: # y -> x, x -> y
	return Transform3D(Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)), Vector3.ZERO)


static func _lifter(side: int) -> Dictionary:
	var main := 0x6b4a48 if side else 0x8b959a
	var mk: int = MARK[side]
	var k := Kit.new()
	k.loft([_yz(-3.0, 0.55, 0.45), _yz(-2.0, 0.9, 0.95), _yz(1.5, 0.95, 1.05), _yz(2.5, 0.65, 0.85), _yz(3.05, 0.3, 0.5)], [Kit.hex(main)], Kit.hex(main), true, _lie())
	k.wedge([1.55, 2.75, -0.8, 0.8], 0.05, [1.5, 2.1, -0.65, 0.65], 0.88, GLASS)
	k.beam(Vector3(2.75, 0.1, 0), Vector3(2.0, 0.92, 0), 0.1, main)
	k.beam(Vector3(-2.6, 0.3, 0), Vector3(-5.2, 0.5, 0), 0.42, main)
	k.wedge([-5.6, -4.7, -0.07, 0.07], 0.4, [-5.7, -5.1, -0.05, 0.05], 1.8, mk)
	k.box(0.6, 0.1, 2.2, -5.0, 0.45, 0, main)
	k.box(3.2, 0.12, 1.5, -0.3, 0.92, 0, mk)
	k.box(1.4, 0.3, 0.8, -0.6, 1.0, 0, DARK, 0, 0, 0.1)
	for s: float in [-1.0, 1.0]:
		k.box(0.9, 0.24, 2.6, 0.1, 0.8, s * 2, main, 0, 0, 0.06)
		k.cyl(0.42, 0.5, 1.15, 0.1, 0.5, s * 3.4, DARK, 8)
		k.cyl(0.52, 0.52, 0.16, 0.1, 1.0, s * 3.4, mk, 8)
		k.tube(0.09, 3.6, 0, -1.3, s * 1.1, DARK)
		for x: float in [-1.0, 1.0]:
			k.beam(Vector3(x, -0.6, s * 0.7), Vector3(x, -1.3, s * 1.1), 0.1, DARK)
		for x: float in [-1.4, -0.5, 0.4]:
			k.box(0.5, 0.4, 0.06, x, 0.15, s * 1.02, GLASS, 0, 0, 0, 0.5)
	k.box(0.5, 0.3, 0.5, 0, -1.15, 0, YELLOW)
	var r := Kit.new()
	for i in 3:
		r.box(2.6, 0.06, 0.34, cos(i * TAU / 3) * 1.3, 0, -sin(i * TAU / 3) * 1.3, BLACK, i * TAU / 3)
		r.box(0.3, 0.07, 0.36, cos(i * TAU / 3) * 2.4, 0, -sin(i * TAU / 3) * 2.4, YELLOW, i * TAU / 3)
	r.cyl(0.2, 0.2, 0.25, 0, -0.1, 0, STEEL, 6)
	return {"body": k, "spin": [{"mesh": r, "at": Vector3(0.1, 1.75, -3.4), "axis": Vector3.UP, "speed": -24.0}, {"mesh": r, "at": Vector3(0.1, 1.75, 3.4), "axis": Vector3.UP, "speed": 24.0}], "scale": 1.3}


static func _striker(side: int, kit: String) -> Dictionary:
	var main := 0x5b3a38 if side else 0x7f898f
	var low := 0x4a302f if side else 0x69737a
	var mk: int = MARK[side]
	var k := Kit.new()
	k.loft([_yz(-2.7, 0.36, 0.5), _yz(-1.0, 0.46, 0.68), _yz(0.6, 0.45, 0.6), _yz(2.4, 0.26, 0.3), _yz(3.7, 0.05, 0.07)], [Kit.hex(main)], Kit.hex(main), true, _lie())
	for s: float in [-1.0, 1.0]:
		k.slab([[0.9, s * 0.5], [-1.6, s * 4], [-2.5, s * 4], [-2.1, s * 0.5]], -0.05, 0.12, main)
		k.slab([[-0.7, s * 2.9], [-1.62, s * 4.02], [-2.52, s * 4.02], [-2.42, s * 2.9]], -0.07, 0.14, mk)
		k.wedge([-2.7, -1.5, s * 0.55 - 0.06, s * 0.55 + 0.06], 0.2, [-2.9, -2.2, s * 0.85 - 0.04, s * 0.85 + 0.04], 1.5, mk)
		k.box(1.5, 0.5, 0.35, 0.1, -0.35, s * 0.72, low, 0, 0, 0.1)
		k.box(0.06, 0.34, 0.24, 0.86, -0.3, s * 0.72, BLACK)
		k.beam(Vector3(-0.9, -0.3, s * 0.7), Vector3(-0.9, -1.0, s * 0.95), 0.1, DARK)
		k.box(0.44, 0.44, 0.14, -0.9, -1.27, s * 0.98, BLACK, 0, 0, 0.1)
		if kit == "bomb":
			k.tube(0.32, 1.3, -0.5, -0.4, s * 1.7, BLACK, 7)
			k.tube(0.05, 0.4, 0.35, -0.4, s * 1.7, ORANGE, 7, 0, 0, 0.32)
			k.box(0.3, 0.6, 0.6, -1.3, -0.7, s * 1.7, ORANGE)
		elif kit != "torpedo":
			for z: float in [1.7, 2.6]:
				k.tube(0.16, 1.8, -0.4 - (z - 1.7) * 0.45, -0.28, s * z, WHITE)
				k.tube(0.02, 0.35, 0.65 - (z - 1.7) * 0.45, -0.28, s * z, ORANGE, 6, 0, 0, 0.16)
	if kit == "torpedo":
		k.tube(0.3, 3.6, 0, -0.75, 0, STEEL, 8)
		k.tube(0.31, 0.4, 1.5, -0.75, 0, ORANGE, 8)
	k.beam(Vector3(2.0, -0.2, 0), Vector3(2.1, -1.0, 0), 0.08, DARK)
	k.box(0.34, 0.34, 0.12, 2.1, -1.27, 0, BLACK)
	k.wedge([0.5, 2.1, -0.32, 0.32], 0.3, [0.6, 1.4, -0.18, 0.18], 0.78, GLASS)
	k.tube(0.36, 0.5, -2.8, 0, 0, BLACK, 8)
	k.tube(0.25, 0.08, -3.06, 0, 0, 0xff9a50, 8)
	return {"body": k, "muzzle": 2.0, "gun_y": 0.0, "gun_at": Vector3.ZERO, "scale": 1.35}


static func _barge(side: int) -> Dictionary:
	var main := 0x5b3330 if side == 1 else 0x9a5f38
	var k := Kit.new()
	k.slab(_ship(10.5, 4.2, 0.2), -0.9, 0.35, 0x3a2a24, 0.88)
	k.slab(_ship(10.55, 4.25, 0.2), 0.35, 1.1, main, 0.98, 0x6e5a48)
	for s: float in [-1.0, 1.0]:
		k.box(7.4, 0.5, 0.22, 0.2, 1.1, s * 1.98, main)
		for i in 5:
			k.box(0.16, 1.0, 0.16, -2.8 + i * 1.5, 0.3, s * 2.12, DARK)
			k.cyl(0.28, 0.28, 0.3, -2.1 + i * 1.5, 0.35, s * 2.2, BLACK, 7)
	k.wedge([-4.7, -2.7, -1.35, 1.35], 1.1, [-4.7, -2.85, -1.3, 1.3], 2.8, WHITE)
	k.wedge([-4.5, -2.72, -1.1, 1.1], 2.0, [-4.5, -2.8, -1.1, 1.1], 2.5, GLASS)
	for s: float in [-0.65, 0.0, 0.65]:
		k.box(0.05, 0.3, 0.42, -2.72, 2.1, s, WARM, 0, 0, 0, 0.5)
	k.box(2.3, 0.2, 2.9, -3.7, 2.8, 0, MARK[side], 0, 0, 0.06)
	k.cyl(0.25, 0.3, 1.2, -4.5, 2.9, 0.8, DARK, 6)
	k.beam(Vector3(-3.4, 3, 0), Vector3(-3.4, 5.0, 0), 0.1, DARK)
	k.box(0.15, 0.12, 1.1, -3.4, 4.2, 0, WHITE)
	k.beam(Vector3(3.9, 1.1, 1.2), Vector3(3.9, 3.4, 1.2), 0.2, YELLOW)
	k.beam(Vector3(3.9, 3.4, 1.2), Vector3(1.6, 3.9, 0.4), 0.16, YELLOW)
	k.box(0.5, 0.3, 0.9, 4.5, 1.1, 0, DARK)
	return {"body": k, "scale": 1.45}


static func _cargo() -> Dictionary: # it stands on the barge
	var k := Kit.new()
	var i := 0
	for x: float in [-1.5, 0.3, 2.1]:
		for z: float in [-0.85, 0.85]:
			var c: int = [0xc98a4b, 0x6f8a86, 0x8c6b4a][i % 3]
			k.box(1.6, 1.2, 1.5, x, 1.1, z, c, 0, 0, 0.05)
			for q: float in [-0.5, 0.0, 0.5]:
				k.box(0.08, 1.22, 1.54, x + q, 1.1, z, 0x6a4f35 if i % 3 != 1 else 0x55706c)
			i += 1
	return {"body": k, "scale": 1.45}


static func _tower(side: int) -> Dictionary:
	var main := 0x5a4a48 if side == 1 else 0x8d9086
	var mk: int = MARK[side]
	var k := Kit.new()
	k.cyl(3.4, 4, 3.2, 0, -2, 0, 0x77756c, 8)
	k.cyl(2.2, 2.9, 4, 0, 1.2, 0, main, 8)
	k.cyl(3, 2.4, 0.9, 0, 5.2, 0, DARK, 8)
	k.cyl(3.05, 3.05, 0.3, 0, 5.7, 0, mk, 8)
	for i in 8:
		var a := (i + 0.5) / 8.0 * TAU
		var c := cos(a)
		var s := sin(a)
		k.beam(Vector3(c * 3.2, 1.2, s * 3.2), Vector3(c * 2.4, 5.2, s * 2.4), 0.3, 0x77756c)
		if i % 2:
			k.box(0.12, 0.5, 0.9, c * 2.5, 3.6, s * 2.5, WARM if i % 4 == 1 else GLASS, -a, 0, 0, 0.5)
		if i != 0:
			k.box(1.3, 0.55, 0.8, c * 4.1, 0, s * 4.1, 0x9b8d6b, -a + PI / 2, 0, 0.12)
			k.box(1.1, 0.5, 0.7, c * 4.1, 0.55, s * 4.1, 0xa89a77, -a + PI / 2 + 0.2, 0, 0.12)
	k.box(0.5, 1.9, 1.2, 2.55, 1.0, 0, DARK)
	k.rail(Kit.circle(2.9, 9, 6.0), 0.7, 3.0, DARK, 0.07)
	k.beam(Vector3(-2.6, 5.5, 1.2), Vector3(-2.6, 9.8, 1.2), 0.1, BLACK)
	var t := Kit.new()
	t.loft([Kit.rect(-1.3, 1.2, -1.05, 1.05, 0), Kit.rect(-1.4, 1.3, -1.1, 1.1, 0.8), Kit.rect(-1.0, 0.7, -0.8, 0.8, 1.4)], [Kit.hex(main)], Kit.hex(mk))
	t.box(0.3, 1.7, 2.6, 1.3, -0.1, 0, DARK, 0, 0.12)
	t.tube(0.22, 3.6, 3.1, 0.8, 0, BLACK, 8)
	t.tube(0.32, 1.1, 1.9, 0.8, 0, DARK, 8)
	t.box(0.5, 0.5, 0.5, 4.8, 0.55, 0, BLACK, 0, 0, 0.1)
	t.box(0.5, 0.35, 0.4, -0.2, 1.4, 0.45, DARK)
	return {"body": k, "gun": t, "gun_at": Vector3(0, 6.1, 0), "muzzle": 5.0, "gun_y": 6.9, "scale": 1.55}


static func _flak(side: int) -> Dictionary:
	var main := 0x5a4a48 if side == 1 else 0x8d9086
	var mk: int = MARK[side]
	var k := Kit.new()
	k.box(8, 3, 8, 0, -2, 0, 0x77756c, 0, 0, 0.3)
	k.cyl(2.5, 3, 1.7, 0, 1, 0, main, 8)
	k.cyl(2.55, 2.55, 0.3, 0, 2.2, 0, mk, 8)
	for x: float in [3.1, -3.1]:
		for z: float in [3.1, -3.1]:
			k.box(1.7, 0.55, 1.2, x, 1, z, 0x9b8d6b, 0.78 * signf(x * z), 0, 0.12)
			k.box(1.5, 0.5, 1.0, x, 1.55, z, 0xa89a77, 0.78 * signf(x * z), 0, 0.12)
	k.box(1.6, 1.1, 1, -3.2, 1, 0, 0x5f6a4a, 0, 0, 0.06)
	k.box(1.4, 0.5, 0.9, -3.2, 2.1, 0, 0x6d7a54, 0.1, 0, 0.06)
	k.box(1.1, 1.0, 1.4, 0.3, 1, 3.3, 0x5f6a4a, 0, 0, 0.06)
	var t := Kit.new()
	t.box(2, 1.5, 1.5, -0.2, 0, 0, main, 0, 0, 0.2)
	t.box(0.5, 1.7, 3.3, 0.6, 0, 0, DARK, 0, -0.3)
	for s: float in [-1.35, -0.75, 0.75, 1.35]:
		t.tube(0.1, 4.2, 2.2, 2.1, s, BLACK, 6, 0.55)
		t.tube(0.17, 0.6, 3.75, 3.05, s, DARK, 6, 0.55)
		t.tube(0.2, 1.2, 0.9, 1.3, s, DARK, 6, 0.55)
	t.add(Kit.new().cyl(1, 0.25, 0.35, 0, 0, 0, STEEL, 8), Kit.at(-1, 2.4, 0, 0, -0.8))
	t.box(0.5, 0.7, 0.5, -0.8, 1.45, 0, DARK)
	return {"body": k, "gun": t, "gun_at": Vector3(0, 2.6, 0), "muzzle": 4.0, "gun_y": 6.2, "scale": 1.4}


static func _tank_farm(k: Kit, x: float, z: float, mk: int) -> void:
	k.cyl(1.7, 1.7, 3.2, x, 0.4, z, WHITE, 12)
	k.cyl(0.4, 1.75, 0.5, x, 3.6, z, STEEL, 12)
	k.cyl(1.76, 1.76, 0.4, x, 2.4, z, mk, 12)
	k.cyl(1.76, 1.76, 0.12, x, 1.2, z, STEEL, 12)
	k.beam(Vector3(x + 1.75, 0.4, z + 0.3), Vector3(x + 1.75, 3.9, z + 0.3), 0.08, DARK)
	k.beam(Vector3(x + 1.75, 0.4, z - 0.3), Vector3(x + 1.75, 3.9, z - 0.3), 0.08, DARK)
	k.cyl(0.25, 0.25, 0.35, x, 4.05, z, DARK, 6)


static func _pump(side: int, res: String) -> Dictionary:
	var mk: int = MARK[side]
	var k := Kit.new()
	k.box(9, 2.4, 7.5, 0, -2, 0, 0x6f6c66, 0, 0, 0.12)
	match res:
		"fuel":
			for p: Vector2 in [Vector2(-2, -1.8), Vector2(2, -1.8), Vector2(-2.2, 1.9)]:
				_tank_farm(k, p.x, p.y, mk)
			k.box(2.6, 1.8, 2, 2.2, 0.4, 2, DARK, 0, 0, 0.1)
			k.box(0.06, 0.4, 1.2, 3.52, 1.3, 2, WARM, 0, 0, 0, 0.5)
			for z: float in [0.1, 0.4]:
				k.tube(0.14, 7, 0, 0.75, z, STEEL if z < 0.2 else mk)
			for x: float in [-3.0, -1.0, 1.0, 3.0]:
				k.box(0.12, 0.4, 0.7, x, 0.4, 0.25, DARK)
			k.beam(Vector3(3.6, 0.4, 3.1), Vector3(3.6, 7.5, 3.1), 0.25, STEEL) # flare
			k.cyl(0.05, 0.3, 0.9, 3.6, 7.5, 3.1, 0xff9a3a, 6, 0.0)
		"men":
			k.box(4.2, 2.4, 4.6, -1.8, 0.4, 0, 0x8c3f31)
			k.loft([Kit.rect(-4.0, 0.4, -2.4, 2.4, 2.8), Kit.rect(-3.6, 0.0, -1.5, 1.5, 3.9), Kit.rect(-3.6, 0.0, -0.1, 0.1, 4.4)], [Kit.hex(0x5b534c)], Kit.hex(0x5b534c))
			k.box(0.1, 1.7, 1.6, 0.33, 0.4, 0, WHITE)
			k.box(0.1, 0.5, 0.7, 0.33, 2.6, 0, WARM, 0, 0, 0, 0.5)
			for z: float in [-1.6, 0.9]:
				k.cyl(1.15, 1.15, 4.6 if z < 0 else 3.4, 2.6, 0.4, z, WHITE, 10)
				k.cyl(0.2, 1.2, 0.9, 2.6, 5.0 if z < 0 else 3.8, z, mk, 10)
				for y: float in [1.2, 2.3, 3.2]:
					k.cyl(1.18, 1.18, 0.1, 2.6, y, z, STEEL, 10)
			for i in 4:
				k.box(0.5, 0.5, 1.0, 1.0 + i * 0.9, 0.4, 3.1, 0xb5a04c, 0, 0, 0.12)
			k.box(0.6, 1.4, 1.4, 0.4, 0.4, 2.2, mk)
		_:
			k.box(4.6, 2.4, 5, -1.2, 0.4, 0, 0x7d4a38)
			for i in 3: # roof like a saw
				k.loft([Kit.rect(-3.5 + i * 1.53, -1.97 + i * 1.53, -2.55, 2.55, 2.8), Kit.rect(-3.5 + i * 1.53, -3.3 + i * 1.53, -2.55, 2.55, 3.8)], [Kit.hex(0x4a4746)], Kit.hex(0x4a4746))
			for z: float in [-1.6, 0.0, 1.6]:
				k.box(0.06, 0.9, 0.9, 1.13, 1.2, z, WARM, 0, 0, 0, 0.5)
				k.box(4.7, 0.2, 0.14, -1.2, 2.6, z * 1.55, mk)
			k.cyl(0.55, 0.8, 6.5, 2.6, 0.4, -2, 0x84503c, 8)
			k.cyl(0.62, 0.62, 0.6, 2.6, 6, -2, mk, 8)
			k.cyl(0.66, 0.66, 0.2, 2.6, 6.8, -2, DARK, 8)
			k.box(2, 1, 1.8, 2.7, 0.4, 1.6, 0xb87333, 0, 0, 0.08)
			k.box(1.2, 0.8, 1, 2.7, 1.4, 1.6, 0xc98a4b, 0.2, 0, 0.08)
			k.beam(Vector3(1.2, 2.3, 0.2), Vector3(3.6, 0.9, 0.2), 0.5, DARK)
	return {"body": k, "scale": 1.6}


static func _factory(side: int) -> Dictionary:
	var mk: int = MARK[side]
	var main := 0x5c4b49 if side == 1 else 0x868d88
	var k := Kit.new()
	k.box(10, 2.4, 9, 0, -2, 0, 0x6f6c66, 0, 0, 0.12)
	k.box(7.5, 3.4, 7, -0.6, 0.4, 0, main)
	for i in 3:
		k.loft([Kit.rect(-4.35 + i * 2.5, -1.85 + i * 2.5, -3.5, 3.5, 3.8), Kit.rect(-4.35 + i * 2.5, -4.0 + i * 2.5, -3.5, 3.5, 5.2)], [Kit.hex(0x4c5254)], Kit.hex(0x4c5254))
		for z: float in [-2.2, 0.0, 2.2]:
			k.box(0.05, 0.6, 1.7, -4.38 + i * 2.5, 4.2, z, GLASS, 0, 0, 0, 0.5)
	for x: float in [-4.0, -2.3, -0.6, 1.1, 2.8]:
		for s: float in [-1.0, 1.0]:
			k.box(0.3, 3.4, 0.2, x, 0.4, s * 3.55, DARK)
			if x < 2:
				k.box(0.9, 0.5, 0.06, x + 0.85, 2.7, s * 3.51, WARM, 0, 0, 0, 0.5)
	k.box(0.12, 2.6, 4, 3.18, 0.4, 0, BLACK)
	k.box(0.14, 0.25, 3.4, 3.2, 2.5, 0, WARM, 0, 0, 0, 0.0)
	for z: float in [-2.2, 2.2]:
		k.box(0.3, 2.9, 0.35, 3.25, 0.4, z, YELLOW)
	k.box(0.4, 0.5, 4.8, 3.25, 3.1, 0, mk)
	for x: float in [-3.4, -2.2]:
		k.cyl(0.4, 0.55, 3.6, x, 4, -2.6, DARK, 8)
		k.cyl(0.45, 0.45, 0.35, x, 7.0, -2.6, mk, 8)
	# yard crane
	for z: float in [-4.1, 4.1]:
		k.beam(Vector3(3.9, 0.4, z), Vector3(3.9, 6.6, z), 0.35, 0xc9a13b)
	k.beam(Vector3(3.9, 6.6, -4.2), Vector3(3.9, 6.6, 4.2), 0.45, 0xc9a13b)
	k.box(0.7, 0.4, 0.7, 3.9, 6.1, 1.5, DARK)
	k.beam(Vector3(3.9, 6.1, 1.5), Vector3(3.9, 3.9, 1.5), 0.08, BLACK)
	k.box(0.9, 0.7, 1.2, 4.3, 0.4, 3.3, 0x9b6b3c, 0.2, 0, 0.06)
	k.box(0.8, 0.6, 0.8, 4.4, 0.4, -3.4, 0x6f8a86, 0, 0, 0.06)
	return {"body": k, "scale": 1.6}


static func _command(side: int) -> Dictionary: # side 2: nobody
	var main: int = [0x8b949a, 0x5c4b49, 0x99968a][side]
	var mk: int = [ORANGE, 0xb02a24, 0xd8dad2][side]
	var k := Kit.new()
	k.box(8.4, 4, 7.4, 0, -3, 0, 0x6f6c66, 0, 0, 0.15)
	k.wedge([-3.35, 3.35, -2.95, 2.95], 1, [-3.15, 3.15, -2.75, 2.75], 4, main)
	k.box(6.55, 0.4, 5.75, 0, 3.2, 0, mk)
	k.box(6.8, 0.35, 6, 0, 4, 0, DARK, 0, 0, 0.08)
	k.wedge([-2.3, 1.1, -1.6, 1.6], 4.35, [-2.2, 0.95, -1.5, 1.5], 6.05, main)
	k.box(3.4, 0.55, 3.2, -0.6, 5.0, 0, GLASS)
	k.box(0.06, 0.4, 2.4, 1.13, 5.08, 0, WARM, 0, 0, 0, 0.5)
	k.box(3.8, 0.3, 3.6, -0.6, 6.05, 0, DARK, 0, 0, 0.08)
	for s: float in [-1.0, 1.0]:
		k.box(0.2, 1.9, 1.7, s * 3.25, 1, 0, BLACK)
		k.box(0.7, 0.25, 2.3, s * 3.5, 2.95, 0, mk)
		k.box(0.1, 0.16, 1.0, s * 3.75, 2.75, 0, WARM, 0, 0, 0, 0.0)
		for x: float in [1.9, -1.7]:
			k.box(1.1, 0.6, 0.12, x, 1.8, s * 2.88, WARM, 0, 0, 0, 0.5)
			k.box(1.5, 0.5, 0.7, x, 1.0, s * 3.4, 0x9b8d6b, 0, 0, 0.12)
		k.wedge([-3.3, -2.3, s * 2.9 - 0.25, s * 2.9 + 0.25], 1, [-3.1, -2.5, s * 2.75 - 0.1, s * 2.75 + 0.1], 4, 0x6f6c66)
	k.add(Kit.new().cyl(1.0, 0.25, 0.4, 0, 0, 0, WHITE, 10), Kit.at(2.3, 5.4, -1.9, 0, -0.5))
	k.cyl(0.12, 0.16, 1.1, 2.3, 4.35, -1.9, DARK, 5)
	k.box(1.2, 0.8, 1.2, 2.2, 4.35, 1.7, STEEL, 0, 0, 0.08)
	k.beam(Vector3(-2.6, 4.3, 2.3), Vector3(-2.6, 9.4, 2.3), 0.1, BLACK)
	k.rail(PackedVector3Array([Vector3(3.2, 4.35, -2.8), Vector3(3.2, 4.35, 2.8), Vector3(-3.2, 4.35, 2.8)]), 0.6, 1.6, STEEL, 0.06)
	return {"body": k, "scale": 1.25}


static func _robot(side: int) -> Dictionary:
	var main := 0x6b4a48 if side == 1 else 0xc3cbcd
	var k := Kit.new()
	for s: float in [-1.0, 1.0]:
		k.box(0.42, 0.7, 0.36, 0.1, 0, s * 0.42, BLACK)
		k.box(0.7, 0.18, 0.44, 0.15, 0, s * 0.42, DARK, 0, 0, 0.05)
		k.box(0.9, 0.24, 0.24, 0.35, 1.15, s * 0.74, DARK)
		k.box(0.4, 0.4, 0.34, 0, 1.3, s * 0.68, main, 0, 0, 0.08)
	k.box(0.9, 0.95, 1.05, 0, 0.7, 0, main, 0, 0, 0.12)
	k.box(0.3, 0.7, 0.75, -0.55, 0.85, 0, MARK[side], 0, 0, 0.06)
	k.box(0.6, 0.45, 0.62, 0.1, 1.72, 0, main, 0, 0, 0.1)
	k.box(0.12, 0.2, 0.5, 0.38, 1.85, 0, 0x5cc9c0, 0, 0, 0, 0.0)
	k.box(0.05, 0.7, 0.05, -0.2, 2.15, 0.2, BLACK)
	return {"body": k, "scale": 1.35}


static func _scaffold() -> Dictionary: # around a building that is not ready. Size about 14 x 14 x 9 m
	var k := Kit.new()
	var c := 0xb08a4a
	for x: float in [-6.5, 0.0, 6.5]:
		for z: float in [-6.5, 0.0, 6.5]:
			if x != 0 or z != 0:
				k.beam(Vector3(x, 0, z), Vector3(x, 9, z), 0.22, c)
	for y: float in [3.0, 6.0, 8.8]:
		for s: float in [-6.5, 6.5]:
			k.beam(Vector3(-6.7, y, s), Vector3(6.7, y, s), 0.2, c)
			k.beam(Vector3(s, y, -6.7), Vector3(s, y, 6.7), 0.2, c)
			if y < 8:
				k.box(13, 0.12, 1.1, 0, y, s, WOOD)
	for s: float in [-6.5, 6.5]:
		k.beam(Vector3(-6.5, 0, s), Vector3(0, 6, s), 0.14, c)
		k.beam(Vector3(s, 0, 6.5), Vector3(s, 6, 0), 0.14, c)
	k.beam(Vector3(7.6, 0, 7.6), Vector3(7.6, 14, 7.6), 0.6, YELLOW)
	k.beam(Vector3(10, 13.4, 9.0), Vector3(-3, 13.4, 1.4), 0.45, YELLOW)
	k.beam(Vector3(7.6, 16, 7.6), Vector3(-1, 13.6, 2.6), 0.12, DARK)
	k.box(1.8, 1.4, 1.8, 9.6, 12.4, 8.8, DARK)
	k.beam(Vector3(1.5, 13.3, 4.0), Vector3(1.5, 10, 4.0), 0.08, BLACK)
	k.box(1.6, 0.8, 0.8, 1.5, 9.2, 4.0, 0x7d4a38)
	return {"body": k}


## Old buildings and rocks near the coast. i: number on the island.
static func solid(k: Kit, look: String, i: int, m: Transform3D) -> void:
	var o := Kit.new()
	o.seed_n = i * 77 + 5
	match look:
		"saltmarsh":
			if i % 2:
				o.box(3.4, 1.8, 2.6, 0, 0, 0, 0xc8bfa8)
				o.loft([Kit.rect(-1.95, 1.95, -1.55, 1.55, 1.75), Kit.rect(-1.7, 1.7, -0.1, 0.1, 3.0)], [Kit.hex(0x7b4a3a)], Kit.hex(0x7b4a3a))
				o.box(0.5, 1.1, 0.5, 1.0, 2.1, 0.3, 0x8d7a68)
				o.box(0.7, 1.2, 0.06, 0, 0, 1.31, WOOD)
				for x: float in [-1.1, 1.1]:
					o.box(0.6, 0.5, 0.06, x, 0.8, 1.31, WARM, 0, 0, 0, 0.5)
				o.box(1.2, 1.1, 1.4, 2.4, 0, -0.4, 0xa89a77)
			else:
				for t in 3: # hay and a broken wall
					o.cyl(0.7, 0.7, 1.1, -1.4 + t * 1.6, 0, 0.9 - t * 0.5, 0xb5a04c, 9)
				o.box(3.6, 1.0, 0.4, 0, 0, -1.4, 0x9a9386)
		"cinder":
			if i % 2:
				o.cyl(2.2, 2.2, 2.8, 0, 0, 0, 0xb9bcb8, 12)
				o.cyl(0.4, 2.25, 0.6, 0, 2.8, 0, 0x8d918e, 12)
				o.cyl(2.24, 2.24, 0.25, 0, 1.6, 0, 0x8a5a3c, 12)
				o.box(1.4, 1.2, 1.2, 2.6, 0, 1.6, 0x77716a)
			else:
				o.box(2.6, 1.6, 2.2, 0, 0, 0, 0x8a8378)
				o.box(2.9, 0.25, 2.5, 0, 1.6, 0, 0x5f5a55, 0, 0.12)
		"foundry":
			if i % 2:
				o.box(4, 2.4, 3, 0, 0, 0, 0x7d4a38)
				for x: float in [-2.0, 0.0]:
					o.loft([Kit.rect(x, x + 2, -1.55, 1.55, 2.4), Kit.rect(x, x + 0.2, -1.55, 1.55, 3.4)], [Kit.hex(0x4a4746)], Kit.hex(0x4a4746))
				for x: float in [-1.2, 0.0, 1.2]:
					o.box(0.7, 0.8, 0.06, x, 0.9, 1.51, GLASS, 0, 0, 0, 0.5)
			else:
				o.cyl(0.7, 1.1, 8, 0, 0, 0, 0x84503c, 8)
				o.cyl(0.8, 0.8, 0.5, 0, 7.6, 0, 0x4a4746, 8)
				o.box(2, 1.3, 2, 1.8, 0, 1, 0x5f5a55)
				o.box(1.6, 0.9, 1.0, -1.6, 0, 1.2, 0x7d4a38, 0.4)
		_:
			var h := 3 + i % 2
			o.wedge([-2.2, 2.2, -1.9, 1.9], 0, [-2, 2, -1.7, 1.7], h, 0x5b5d5f)
			for x: float in [-1.5, 0.0, 1.5]:
				o.box(0.8, 0.8, 3.5, x, h, 0, 0x6d6f70, 0, 0, 0.08)
			o.box(1.8, 0.4, 0.1, 0, h - 1.2, 1.85, BLACK)
			if i % 2:
				o.cyl(1.6, 1.9, 6, 2.6, 0, 0, 0x55575a, 8)
				o.cyl(1.75, 1.75, 0.5, 2.6, 5.7, 0, 0x6d6f70, 8)
	k.add(o, m * Transform3D(Basis.from_scale(Vector3.ONE * 1.7), Vector3.ZERO))


# ---------- the carrier. All numbers in metres ----------
static func _outline(p: Array, y: float, grow := 0.0) -> PackedVector3Array: # one half is given, the other half is the mirror
	var o := PackedVector3Array()
	for v in p:
		o.append(Vector3(v[0], y, -v[1] - grow))
	for i in range(p.size() - 1, -1, -1):
		o.append(Vector3(p[i][0], y, p[i][1] + grow))
	return o


static func _carrier(side: int) -> Dictionary:
	var foe := side == 1
	var main := 0x4d3f42 if foe else 0x767f86
	var light := 0x5d4c4f if foe else 0x8b949a
	var low := 0x40353a if foe else 0x646d74
	var dk := 0x443a3c if foe else DECK
	var dk2 := 0x4a4042 if foe else 0x575e64
	var dk3 := 0x3e3537 if foe else 0x494f55
	var mk: int = MARK[side]
	var k := Kit.new()
	var D := DECK_Y

	# hull: belts from the keel to the deck, with a raked bow and a flare
	var keel := _outline([[38, 0.3], [24, 5.5], [0, 7.4], [-34, 7.4], [-42, 5.6]], -5.0)
	var water := _outline([[43.2, 0.4], [29, 7.6], [2, 9.4], [-38, 9.4], [-45.2, 7.6]], -0.4)
	var boot := _outline([[43.8, 0.4], [29.6, 7.8], [2, 9.55], [-38, 9.55], [-45.5, 7.75]], 0.5)
	var belt := _outline([[44.6, 0.5], [30.4, 8.1], [2, 9.7], [-38, 9.7], [-45.8, 7.95]], 1.9)
	var mid := _outline([[46.0, 0.9], [32.0, 9.0], [4, 10.3], [-39, 10.3], [-46.4, 8.3]], 6.2)
	var up := _outline([[47.6, 3.2], [33.0, 10.6], [8, 12.2], [-34, 11.6], [-47.6, 10.2]], 10.4)
	k.loft([keel, water, boot, belt, mid, up], [Kit.hex(0x5c2a26 if not foe else 0x2c2426), Kit.hex(BLACK), Kit.hex(mk), Kit.hex(main), Kit.hex(low)], Kit.hex(low))
	# flight deck
	var o := [[46.8, -6.2], [31.2, -12], [10.4, -16.1], [-23.4, -16.1], [-33.8, -12.5], [-48.4, -11.4], [-48.4, 12.5], [-23.4, 14], [28.6, 14], [46.8, 6.2]]
	k.slab(o, 10.4, 11.5, low, 0.975)
	k.slab(o, 11.5, 12.1, DARK, 1.0)
	k.slab(o, 12.1, D, light, 1.0, dk)
	# plates of the deck
	var y1 := D + 0.02
	var y2 := D + 0.05
	var y3 := D + 0.08
	for i in 15:
		for j in 5:
			var h := (i * 7 + j * 13 + i * j * 3) % 5
			if h < 2:
				var x := -46.0 + i * 6.0
				var z := -13.5 + j * 5.4
				if (x < -34 and absf(z + 2.7) > 9) or (x > 28 and absf(z + 2.7) > 6) or (x > 36 and absf(z + 2.7) > 3):
					continue
				k.mark(x + 0.1, x + 5.9, z + 0.1, z + 5.3, y1, dk2 if h else dk3)
	k.mark(-47, 45, -5.2, 1.2, y1 + 0.01, dk3) # the lane is darker
	for i in 6: # marks of wheels
		k.mark(-40 + i * 3.1, -27 + i * 4.0, -2.9 + (i % 3) * 0.8, -2.75 + (i % 3) * 0.8, y2, 0x33383d if not foe else 0x2e2628)
	for i in 10:
		k.mark(-44.5 + i * 8.4, -39.5 + i * 8.4, LANE - 0.35, LANE + 0.35, y3, mk)
	for z: float in [-8.9, 5.2]:
		k.mark(-47, 41, z - 0.22, z + 0.22, y3, WHITE)
	for i in 6: # start of the runway
		k.mark(-47.4, -43.5, -7.8 + i * 2.3, -6.6 + i * 2.3, y3, WHITE)
	for x: float in [-40.0, -36.5, -33.0]: # wires
		k.box(0.12, 0.08, 14.6, x, D, -1.9, BLACK)
		for z: float in [-9.6, 5.8]:
			k.box(0.7, 0.35, 0.6, x, D, z, YELLOW, 0, 0, 0.08)
	k.digits("07" if not foe else "66", 41.0, y3, -2.0, 6.0, WHITE)
	k.digits("07" if not foe else "66", 23.5, y3, 9.6, 3.2, mk, PI / 2)
	# lifts, with a yellow and black edge
	for c: Vector2 in [Vector2(18.2, -7.3), Vector2(-28.6, -6.8)]:
		var a := 5.1
		var b := 4.6
		k.mark(c.x - a, c.x + a, c.y - b, c.y + b, y2, 0x383e43 if not foe else 0x352c2e)
		for q: float in [-1.0, 1.0]:
			for i in 10:
				k.mark(c.x - a + i * a / 5, c.x - a + (i + 0.55) * a / 5, c.y + q * b - 0.25, c.y + q * b + 0.25, y3, YELLOW)
				k.mark(c.x + q * a - 0.25, c.x + q * a + 0.25, c.y - b + i * b / 5, c.y - b + (i + 0.55) * b / 5, y3, YELLOW)
		k.mark(c.x - 3.6, c.x + 3.6, c.y - 0.12, c.y + 0.12, y3, 0x5a6268)
		k.mark(c.x - 0.12, c.x + 0.12, c.y - 3.2, c.y + 3.2, y3, 0x5a6268)
	# places for aircraft: corners, a line for the nose wheel, tie-down points
	for i in (Rules.deck(1).spots as Array).size():
		var s: Vector2 = Rules.deck(1).spots[i]
		var w := 3.6 if s.y < 0 else 3.9
		k.mark(s.x - 3.4, s.x + 3.4, s.y - 0.1, s.y + 0.1, y2, YELLOW)
		k.mark(s.x + 2.2, s.x + 2.45, s.y - 1.1, s.y + 1.1, y2, YELLOW)
		for a: float in [-1.0, 1.0]:
			for b: float in [-1.0, 1.0]:
				k.mark(s.x + a * 3.9 - 0.55, s.x + a * 3.9 + 0.55, s.y + b * w - 0.09, s.y + b * w + 0.09, y2, WHITE)
				k.mark(s.x + a * 4.4 - 0.09, s.x + a * 4.4 + 0.09, s.y + b * (w - 0.5) - 0.5, s.y + b * (w - 0.5) + 0.5, y2, WHITE)
				k.box(0.3, 0.05, 0.3, s.x + a * 2.6, D, s.y + b * 1.9, BLACK)
	# edge of the deck: nets with posts, lamps, stairs
	for q: float in [-1.0, 1.0]:
		var e := [Vector3(44.5, 11.6, -7.6), Vector3(31.6, 11.6, -12.6), Vector3(10.6, 11.6, -16.8), Vector3(-23.4, 11.6, -16.8), Vector3(-33.6, 11.6, -13.2), Vector3(-47.5, 11.6, -12.0)] if q < 0 else [Vector3(44.5, 11.6, 7.6), Vector3(28.8, 11.6, 14.8), Vector3(-23.4, 11.6, 14.8), Vector3(-47.5, 11.6, 13.2)]
		for i in e.size() - 1:
			k.beam(e[i], e[i + 1], 0.16, STEEL if not foe else 0x6a5658)
			var n := int(e[i].distance_to(e[i + 1]) / 2.6)
			for j in n:
				var p: Vector3 = e[i].lerp(e[i + 1], (j + 0.5) / n)
				k.beam(p + Vector3(0, 0.1, 0), p + Vector3(0, -0.5, -q * 1.3), 0.1, low)
	k.rail(PackedVector3Array([Vector3(-48.9, 11.4, -10.5), Vector3(-48.9, 11.4, 11.5)]), 0.9, 2.2, STEEL, 0.08)
	k.box(0.9, 0.2, 22.5, -48.7, 11.2, 0.5, DARK)

	# sides: ribs, sponsons, boats, doors with light, pipes, portholes
	for q: float in [-1.0, 1.0]:
		var f := func(x: float, y: float) -> float: # z of the hull side
			var w := lerpf(9.75, 10.3, clampf((y - 1.9) / 4.3, 0, 1)) if y < 6.2 else lerpf(10.3, 12.0, (y - 6.2) / 4.2)
			return q * (w if x < 3 else w - (x - 3) * (0.055 + maxf(0, x - 30) * 0.03))
		for i in 13:
			var x := -40.0 + i * 5.2
			k.beam(Vector3(x, 2.1, f.call(x, 2.1) - q * 0.1), Vector3(x, 6.2, f.call(x, 6.2) - q * 0.1), 0.35, low)
			k.beam(Vector3(x, 6.2, f.call(x, 6.2) - q * 0.1), Vector3(x, 10.4, f.call(x, 10.4) - q * 0.2), 0.35, low)
		for i in 22: # portholes
			var x := -42.0 + i * 3.4
			if i % 4 != 3:
				k.box(0.5, 0.5, 0.16, x, 4.4, f.call(x, 4.6) + q * 0.02, WARM, 0, 0, 0, 0.5)
		k.box(66, 0.3, 0.3, -9, 6.1, q * 10.35, light)
		# sponsons: a box on a slope
		var list := [[-36.0, 9.0], [-14.0, 11.0], [6.0, 8.0], [22.0, 7.0]] if q < 0 else [[-34.0, 9.0], [-12.0, 12.0], [8.0, 9.0], [21.0, 7.0]]
		for s in list:
			var x: float = s[0]
			var l: float = s[1]
			var z0: float = q * 9.5
			var z1: float = q * (14.6 if x < 15 else 12.4)
			k.wedge([x - l / 2 + 1, x + l / 2 - 1, minf(z0, z0 + q * 0.6), maxf(z0, z0 + q * 0.6)], 5.2, [x - l / 2, x + l / 2, minf(z0, z1), maxf(z0, z1)], 7.6, low)
			k.wedge([x - l / 2, x + l / 2, minf(z0, z1), maxf(z0, z1)], 7.6, [x - l / 2, x + l / 2, minf(z0, z1), maxf(z0, z1)], 8.0, light, DARK)
			k.rail(PackedVector3Array([Vector3(x - l / 2, 8, z1), Vector3(x + l / 2, 8, z1)]), 1.0, 1.8, STEEL if not foe else 0x6a5658, 0.08)
			k.box(l * 0.45, 2.0, 0.2, x - l * 0.2, 8.0, q * 11.3, BLACK)
			k.box(l * 0.4, 0.16, 0.3, x - l * 0.2, 9.7, q * 11.5, WARM, 0, 0, 0, 0.0)
			if l > 8.5: # a boat hangs here
				k.wedge([x + 0.6, x + 4.6, z1 - q * 1.6 - 0.7, z1 - q * 1.6 + 0.7], 8.4, [x + 0.2, x + 5.0, z1 - q * 1.6 - 0.95, z1 - q * 1.6 + 0.95], 9.2, WHITE)
				k.wedge([x + 0.2, x + 5.0, z1 - q * 1.6 - 0.95, z1 - q * 1.6 + 0.95], 9.2, [x + 0.8, x + 4.2, z1 - q * 1.6 - 0.5, z1 - q * 1.6 + 0.5], 9.9, ORANGE)
			else:
				k.cyl(0.9, 1.1, 0.7, x + l * 0.25, 8.0, z1 - q * 1.4, light, 8)
				k.tube(0.1, 2.0, x + l * 0.25 + 1.2, 8.9, z1 - q * 1.4, BLACK)
		k.box(2.6, 1.8, 0.3, 36.5, 5.2, q * 6.6, DARK, q * 0.42) # anchor
		k.box(1.2, 1.4, 0.7, 36.8, 4.2, q * 6.55, BLACK, q * 0.42)
	# stern: the gate for boats and tanks
	k.box(0.3, 7.2, 13.0, -46.5, 0.7, 0, YELLOW)
	k.box(0.4, 6.4, 11.8, -46.6, 0.9, 0, 0x15191c)
	for z: float in [-4.0, 0.0, 4.0]:
		k.box(0.2, 0.25, 2.6, -46.85, 6.7, z, WARM, 0, 0, 0, 0.0)
	k.box(0.25, 4.0, 0.3, -46.75, 2.0, -5.2, WARM, 0, 0, 0, 0.5)
	k.box(0.25, 4.0, 0.3, -46.75, 2.0, 5.2, WARM, 0, 0, 0, 0.5)
	k.add(Kit.new().box(5.5, 0.35, 11.2, 0, 0, 0, DARK, 0, 0, 0, 1.0, 0x565d62), Kit.at(-49.0, 0.2, 0, 0, 0.24))
	for z: float in [-5.7, 5.7]:
		k.beam(Vector3(-46.6, 7.2, z), Vector3(-51.2, -0.2, z), 0.14, BLACK)
	# big number on the bow: two plates that follow the side
	for q: float in [-1.0, 1.0]:
		var d := Kit.new()
		d.digits("07" if not foe else "66", 0, 0, 0, 3.6, WHITE)
		var n := Vector3(0.40, -0.30, q).normalized()
		var rt := Vector3(-q, 0, 0.40).normalized() * -1.0
		rt = (rt - n * rt.dot(n)).normalized()
		var u := n.cross(rt) if n.cross(rt).y > 0 else rt.cross(n)
		k.add(d, Transform3D(Basis(u, n, u.cross(n)), Vector3(38.2, 7.9, q * 7.15)))

	# deck gear: guns against missiles, missile launcher, crane, tractor, boxes
	for p: Vector2 in [Vector2(20.8, 10.9), Vector2(-41.5, 10.1), Vector2(-42.5, -9.9)]:
		k.cyl(1.4, 1.8, 1.0, p.x, D, p.y, DARK, 10)
		k.box(1.6, 1.3, 2.0, p.x, D + 1.0, p.y, light, 0, 0, 0.15)
		k.cyl(0.85, 0.95, 1.3, p.x - 0.1, D + 2.2, p.y, WHITE, 10)
		k.ball(0.87, p.x - 0.1, D + 3.5, p.y, WHITE, 10)
		k.tube(0.3, 0.9, p.x + 1.1, D + 1.7, p.y, DARK, 8)
		k.tube(0.16, 1.9, p.x + 2.2, D + 1.7, p.y, BLACK, 6)
	k.box(6.8, 1.3, 4.2, 12.7, D, 10.9, DARK, 0, 0, 0.15)
	for i in 4:
		for j in 2:
			k.box(1.2, 0.12, 1.5, 10.3 + i * 1.6, D + 1.3, 10.0 + j * 1.8, mk if (i + j) % 2 == 0 else light, 0, 0, 0.05)
	k.cyl(0.9, 1.1, 1.4, 25.8, D, 12.4, YELLOW, 8)
	k.box(1.8, 1.4, 1.5, 25.8, D + 1.4, 12.4, YELLOW, 0, 0, 0.15)
	k.box(0.1, 0.7, 1.0, 26.72, D + 1.8, 12.4, GLASS)
	k.beam(Vector3(25.4, D + 2.4, 12.6), Vector3(17.2, D + 6.0, 13.0), 0.5, YELLOW)
	k.beam(Vector3(25.8, D + 4.2, 12.4), Vector3(17.2, D + 6.1, 13.0), 0.1, BLACK)
	k.beam(Vector3(25.8, D + 2.6, 12.4), Vector3(25.8, D + 4.4, 12.4), 0.25, DARK)
	k.beam(Vector3(17.3, D + 6.0, 13.0), Vector3(17.3, D + 3.6, 13.0), 0.08, BLACK)
	k.box(0.4, 0.5, 0.4, 17.3, D + 3.2, 13.0, DARK)
	for p: Vector3 in [Vector3(-15.5, 0, 12.4), Vector3(30.0, 0, 9.6)]: # tractors
		k.box(2.4, 0.7, 1.4, p.x, D + 0.35, p.z, YELLOW, 0, 0, 0.12)
		k.box(0.8, 0.6, 1.2, p.x - 0.6, D + 1.0, p.z, DARK, 0, 0, 0.1)
		for a: float in [-0.8, 0.8]:
			k.box(0.6, 0.6, 1.6, p.x + a, D, p.z, BLACK, 0, 0, 0.1)
	for i in 5:
		k.box(1.3, 0.9 + 0.3 * (i % 2), 1.0, -17.8 + (i % 3) * 1.5, D, 10.6 - (i / 3) * 1.2, [0x6f7a5a, 0x8a6a45, 0x5f6a70][i % 3], 0.1 * i, 0, 0.08)
	k.box(2.2, 0.8, 1.2, 33.5, D, -8.6, light, 0.35, 0, 0.1)

	# island: a base, then a wide part under the bridge
	k.wedge([-13.2, 8.4, 6.4, 13.6], D, [-13.0, 8.2, 6.6, 13.5], 19.0, main)
	k.box(21.4, 0.35, 7.3, -2.4, 15.6, 10.05, light)
	k.box(21.6, 0.5, 7.4, -2.4, 18.7, 10.05, mk)
	k.wedge([-10.4, 7.2, 6.6, 13.5], 19.2, [-9.4, 7.3, 4.2, 16.6], 21.3, low)
	k.wedge([-9.4, 7.3, 4.2, 16.6], 21.3, [-9.4, 7.3, 4.2, 16.6], 21.55, light, DARK)
	for x: float in [-11.0, -7.4, -3.8, -0.2, 3.4]:
		for q: float in [-1.0, 1.0]:
			k.box(1.3, 0.6, 0.12, x + 1.4, 17.1, 10.05 + q * 3.52, WARM, 0, 0, 0, 0.5)
			k.box(0.25, 6.2, 0.2, x, D, 10.05 + q * 3.6, low)
	for x: float in [-9.2, 5.4]: # doors to the deck
		k.box(1.5, 2.5, 0.15, x, D, 6.42, BLACK)
		k.box(1.9, 0.18, 0.7, x, D + 2.6, 6.2, mk)
		k.box(0.5, 0.2, 0.2, x, D + 2.85, 6.35, WARM, 0, 0, 0, 0.0)
	k.box(0.12, 1.4, 4.4, 8.4, 13.6, 10.0, DARK)
	for i in 5: # life rafts
		k.tube(0.42, 1.4, -10.6 + i * 1.9, 13.6, 14.1, WHITE, 8)
	k.rail(PackedVector3Array([Vector3(8.2, 19.2, 6.8), Vector3(8.2, 19.2, 13.3)]), 1.0, 1.4, STEEL, 0.08)
	# back part with the funnel and the radar mast. It stays when the bridge is open
	k.wedge([-13.0, -9.9, 6.8, 13.3], 19.0, [-12.9, -9.9, 7.2, 12.9], 24.6, main)
	k.loft([Kit.rect(-13.4, -9.7, 8.0, 12.1, 24.6), Kit.rect(-14.0, -10.7, 8.3, 11.8, 28.6), Kit.rect(-14.2, -11.0, 8.4, 11.7, 29.8)], [Kit.hex(low), Kit.hex(BLACK)], Kit.hex(BLACK))
	k.box(4.1, 0.6, 4.2, -12.0, 26.4, 10.05, mk, 0, 0.12)
	for i in 3:
		k.tube(0.42, 1.2, -13.2 + i * 1.1, 30.1, 10.05, DARK, 7, PI / 2 + 0.15)
	var t := Kit.new()
	t.loft([Kit.rect(-3.4, 3.0, -2.9, 2.9, 0), Kit.rect(-3.6, 3.2, -3.0, 3.0, 1.8), Kit.rect(-2.6, 2.0, -2.0, 2.0, 2.9)], [Kit.hex(light), Kit.hex(main)], Kit.hex(mk))
	t.box(1.0, 1.5, 2.6, 2.9, 0.6, 0, DARK, 0, 0, 0.2)
	for s: float in [-0.75, 0.75]:
		t.tube(0.3, 9.2, 7.9, 1.5, s, BLACK, 8)
		t.tube(0.48, 2.6, 4.2, 1.5, s, DARK, 8)
		t.tube(0.42, 0.7, 12.2, 1.5, s, DARK, 8)
	t.box(1.4, 0.6, 1.0, -1.4, 2.9, 1.0, DARK, 0, 0, 0.1)
	t.box(0.8, 0.8, 0.8, 0.8, 2.9, -1.0, STEEL, 0, 0, 0.1)
	t.box(0.1, 0.3, 0.5, 1.2, 3.2, -1.0, 0x7fe6dc, 0, 0, 0, 0.5)
	k.cyl(3.9, 4.1, 0.35, 31.2, D, 0, DARK, 14)
	for i in 14:
		k.box(0.5, 0.05, 0.7, 31.2 + cos(i * TAU / 14) * 4.7, D + 0.03, sin(i * TAU / 14) * 4.7, YELLOW, -i * TAU / 14)

	# the outside of the bridge, from the floor to the roof
	var b := Kit.new()
	b.loft([Kit.rect(-9.3, 7.35, 4.15, 16.65, 21.5), Kit.rect(-9.3, 7.55, 4.05, 16.75, 22.7)], [Kit.hex(main)], Kit.hex(main))
	b.loft([Kit.rect(-9.2, 7.4, 4.2, 16.6, 22.7), Kit.rect(-9.2, 7.9, 4.0, 16.8, 24.4)], [Kit.hex(GLASS)], Kit.hex(GLASS))
	b.box(16.95, 0.35, 12.75, -0.87, 22.35, 10.4, mk)
	for i in 6:
		b.beam(Vector3(7.5, 22.7, 4.25 + i * 2.46), Vector3(8.0, 24.4, 4.1 + i * 2.52), 0.24, main)
		if i < 5:
			b.box(0.08, 0.12, 1.6, 7.95, 24.1, 5.45 + i * 2.48, WARM, 0, 0, 0, 0.5)
		for q: float in [-1.0, 1.0]:
			b.beam(Vector3(7.4 - i * 3.3, 22.7, 10.4 + q * 6.22), Vector3(7.7 - i * 3.36, 24.4, 10.4 + q * 6.42), 0.24, main)
			if i < 5:
				b.box(2.4, 0.12, 0.08, 5.9 - i * 3.3, 24.1, 10.4 + q * 6.42, WARM, 0, 0, 0, 0.5)
	k.loft([Kit.rect(-9.6, 8.5, 3.6, 17.2, 24.75), Kit.rect(-9.6, 8.7, 3.5, 17.3, 25.05), Kit.rect(-9.3, 8.0, 4.0, 16.8, 25.35)], [Kit.hex(light)], Kit.hex(main)) # roof
	k.rail(PackedVector3Array([Vector3(7.4, 25.35, 4.4), Vector3(7.4, 25.35, 16.4), Vector3(-8.8, 25.35, 16.4)]), 0.9, 2.4, STEEL, 0.08)
	k.rail(PackedVector3Array([Vector3(7.4, 25.35, 4.4), Vector3(-8.8, 25.35, 4.4)]), 0.9, 2.4, STEEL, 0.08)
	# radar house and masts on the roof
	k.wedge([-7.4, 2.0, 6.8, 13.8], 25.35, [-7.0, 1.4, 7.4, 13.2], 28.4, main)
	for q: float in [-1.0, 1.0]: # flat radar plates
		k.add(Kit.new().box(3.4, 0.25, 2.3, 0, 0, 0, STEEL if not foe else 0x7a6668, 0, 0, 0.1), Transform3D(Basis(Vector3.RIGHT, q * 1.37), Vector3(-2.8, 26.9, 10.3 + q * 3.2)))
	k.box(0.2, 1.5, 3.4, 1.75, 26.2, 10.3, STEEL if not foe else 0x7a6668, 0, 0.18)
	k.box(9.0, 0.3, 6.8, -2.8, 28.4, 10.3, light, 0, 0, 0.1)
	k.wedge([-6.2, -1.6, 8.6, 12.0], 28.7, [-5.4, -2.4, 9.2, 11.4], 32.2, light)
	k.box(3.6, 0.3, 4.6, -3.6, 32.2, 10.3, DARK)
	for p: Vector2 in [Vector2(-7.4, 5.8), Vector2(-7.4, 14.8), Vector2(5.0, 14.9)]:
		k.cyl(0.9, 1.0, 0.8, p.x, 25.35, p.y, light, 8)
		k.ball(1.15, p.x, 27.0, p.y, WHITE, 10)
	for p: Vector2 in [Vector2(5.2, 5.9), Vector2(6.0, 10.4)]: # search lights
		k.cyl(0.15, 0.2, 0.9, p.x, 25.35, p.y, DARK, 6)
		k.tube(0.42, 0.7, p.x, 26.5, p.y, DARK, 8)
		k.tube(0.36, 0.06, p.x + 0.37, 26.5, p.y, 0xfff6dc, 8)
	for p: Vector3 in [Vector3(-5.0, 32.4, 9.3), Vector3(-5.0, 32.4, 11.3), Vector3(-2.4, 32.4, 10.3)]:
		k.beam(p, Vector3(-4.0, 41.0, 10.3), 0.28, DARK)
	for y: float in [34.5, 37.0, 39.2]:
		k.box(0.3, 0.25, 6.6 - (y - 34.5) * 0.7, -4.1, y, 10.3, DARK)
		for q: float in [-1.0, 1.0]:
			k.beam(Vector3(-4.1, y, 10.3 + q * (3.1 - (y - 34.5) * 0.35)), Vector3(-4.1, y + 1.5, 10.3 + q * (3.1 - (y - 34.5) * 0.35)), 0.12, STEEL)
	k.beam(Vector3(-4.0, 41, 10.3), Vector3(-4.0, 44.5, 10.3), 0.16, DARK)
	k.box(0.35, 0.35, 0.35, -4.0, 44.4, 10.3, 0xff5040, 0, 0, 0, 0.0)
	k.ball(0.8, -4.0, 41.2, 10.3, WHITE, 8, Vector3(1, 0.7, 1))
	for z: float in [4.6, 16.2]:
		k.beam(Vector3(-9.0, 25.3, z), Vector3(-9.6, 33.0, z), 0.1, BLACK)
	var r := Kit.new() # the radar that turns
	r.cyl(0.4, 0.5, 0.8, 0, 0, 0, DARK, 8)
	r.box(0.5, 1.7, 6.4, 0.15, 0.8, 0, light, 0, 0.12, 0.1)
	r.box(0.12, 1.3, 6.0, 0.5, 1.0, 0, mk, 0, 0.12)
	for i in 7:
		r.box(0.14, 1.72, 0.12, 0.52, 0.8, -2.7 + i * 0.9, DARK, 0, 0.12)
	var r2 := Kit.new()
	r2.box(0.35, 0.35, 3.4, 0, 0, 0, WHITE, 0, 0, 0.08)
	r2.cyl(0.2, 0.25, 0.4, 0, -0.4, 0, DARK, 6)
	return {"body": k, "shell": b, "gun": t, "gun_at": Vector3(31.2, D, 0), "muzzle": 12.5, "gun_y": 15.1 - 0.12, "scale": 1.0,
		"spin": [{"mesh": r, "at": Vector3(-2.7, 32.5, 10.3), "axis": Vector3.UP, "speed": 1.5}, {"mesh": r2, "at": Vector3(3.4, 26.6, 10.3), "axis": Vector3.UP, "speed": 3.6}],
		"small_guns": [Vector3(23.5, 14.3, 10.9), Vector3(-38.8, 14.3, 10.1), Vector3(-39.8, 14.3, -9.9)], "launcher": Vector3(12.7, 14.2, 10.9), "flares": Vector3(-3, 27, 10), "funnel": Vector3(-12.5, 31, 10),
		"fires": {"engine": Vector3(-34, 13, 0), "radar": Vector3(-3, 27, 10), "guns": Vector3(31, 13, 0)}, "burns": Vector3(-22, 13, -6)}


## Lights on the runway of the carrier: [x, z, colour, size, place in the running row (0 = always on)]
static func runway_lights() -> Array:
	var l := []
	var x := -44.0
	while x <= 40.0:
		for z: float in [-9.3, 5.6]:
			l.append([x, z, 0xffd9a0, 1.5, 0])
		x += 10.5
	for i in 9:
		l.append([-42 + i * 8, LANE, 0xffffff, 1.3, i + 1])
	for z: float in [-7.0, -4.5, 0.5, 3.0]:
		l.append([-46.5, z, 0x46ff7a, 1.8, 0])
		l.append([43.0, z * 0.75 - 0.5, 0xff4030, 1.6, 0])
	return l
