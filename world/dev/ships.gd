extends Node3D
## Four ideas for the shape of the ship of the player. Pictures: gshot . res://world/dev/ships.tscn -- <folder> <twin,cargo,spear,arch or all> [views]

const GREY := 0x767f86
const LIGHT := 0x8b949a
const LOW := 0x646d74
const DARK := 0x3a4146
const DECK := 0x4b5358
const BLACK := 0x14191d
const ORANGE := 0xe07b2a
const YELLOW := 0xd9a72c
const WHITE := 0xe4e8e6
const GLASS := 0x16262e
const WARM := 0xffc878
const RUST := 0x8a4a34
const RUST2 := 0x9c5a3a
const VEST := [0xe07b2a, 0xd9a72c, 0x5cc9c0, 0x7ccf5e, 0xb8433a]

var w := World.new()
var s := MockSim.new()
var cam := Camera3D.new()
var props: Array = [] ## [type, kit, x, y, z, turn]


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var out: String = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var list := ["twin", "cargo", "spear", "arch"] if a.size() < 2 or a[1] == "all" else Array(a[1].split(","))
	var views := ["side", "deck", "top"] if a.size() < 3 else Array(a[2].split(","))
	cam.far = 9000
	cam.near = 0.5
	add_child(cam)
	add_child(w)
	w.camera = cam
	w.set_quality(2)
	var c: Ent = s.sides[0].carrier
	c.v = 9
	c.sp = 9
	w.setup(s)
	w.set_hidden(c.id, true)
	for name: String in list:
		props.clear()
		var k: Kit = call(name)
		var n := Node3D.new()
		add_child(n)
		var m := MeshInstance3D.new()
		m.mesh = k.mesh()
		m.material_override = Models.material()
		n.add_child(m)
		for p: Array in props:
			var q := Models.node(p[0], 0, p[1])
			q.position = Vector3(p[2], p[3], p[4])
			q.rotation.y = p[5]
			n.add_child(q)
		for v: String in views:
			for i in 30:
				s.step()
				n.global_transform = w.carrier_xf()
				_look(v, n.global_transform)
				w.sync(1.0, 0.1)
			w.set_hidden(c.id, true)
			for i in 3:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, name, v])
		n.queue_free()
	get_tree().quit()


func _look(v: String, x: Transform3D) -> void:
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 34 if v == "side" else 42
	match v:
		"side": cam.look_at_from_position(x * Vector3(92, 38, -96), x * Vector3(-2, 9, 0))
		"back": cam.look_at_from_position(x * Vector3(-112, 40, 70), x * Vector3(0, 8, 0))
		"deck": cam.look_at_from_position(x * Vector3(-62, 30, 34), x * Vector3(4, 10, -2))
		"top":
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = 70
			cam.global_transform = x * Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0, 120, 0))


# ---------- parts ----------

func _ring(cz: float, half: Array, y: float) -> PackedVector3Array:
	var o := PackedVector3Array()
	for v: Array in half:
		o.append(Vector3(v[0], y, cz - v[1]))
	for i in range(half.size() - 1, -1, -1):
		o.append(Vector3(half[i][0], y, cz + half[i][1]))
	return o


## A hull with a raked bow. hw: half width, x0 stern, x1 bow, top: height of the deck
func _hull(k: Kit, cz: float, hw: float, x0: float, x1: float, top: float, c: int, c2: int, fine := 1.0) -> void:
	var rings := []
	for r: Array in [[-5.0, 0.7, -9.0], [-0.4, 0.92, -4.0], [0.6, 0.94, -3.4], [2.0, 0.95, -2.6], [lerpf(2.0, top, 0.55), 1.0, -1.0], [top, 1.04, 0.8]]:
		var h: float = hw * r[1]
		var tip: float = x1 + r[2]
		rings.append(_ring(cz, [[tip, 0.35], [tip - 9 * fine, h * 0.55], [tip - 22 * fine, h * 0.92], [tip - 34 * fine, h], [x0 + 5, h], [x0, h * 0.84]], r[0]))
	k.loft(rings, [Kit.hex(0x5c2a26), Kit.hex(BLACK), Kit.hex(ORANGE), Kit.hex(c), Kit.hex(c2)], Kit.hex(c2))


func _gun(k: Kit, x: float, y: float, z: float, ry := 0.0, s0 := 1.0) -> void:
	var t := Kit.new()
	t.cyl(3.9, 4.1, 0.4, 0, 0, 0, DARK, 14)
	t.loft([Kit.rect(-3.4, 3.0, -2.9, 2.9, 0.4), Kit.rect(-3.6, 3.2, -3.0, 3.0, 2.2), Kit.rect(-2.6, 2.0, -2.0, 2.0, 3.3)], [Kit.hex(LIGHT), Kit.hex(GREY)], Kit.hex(ORANGE))
	for q: float in [-0.75, 0.75]:
		t.tube(0.3, 9.2, 7.9, 1.9, q, BLACK, 8, 0.06)
		t.tube(0.48, 2.6, 4.2, 1.7, q, DARK, 8, 0.06)
	k.add(t, Transform3D(Basis(Vector3.UP, ry) * s0, Vector3(x, y, z)))


func _small_gun(k: Kit, x: float, y: float, z: float, ry := 0.0) -> void:
	var t := Kit.new()
	t.cyl(1.3, 1.6, 0.9, 0, 0, 0, DARK, 10)
	t.box(1.6, 1.3, 2.0, 0, 0.9, 0, LIGHT, 0, 0, 0.15)
	t.cyl(0.8, 0.9, 1.2, -0.1, 2.1, 0, WHITE, 10)
	t.ball(0.82, -0.1, 3.3, 0, WHITE, 10)
	t.tube(0.16, 2.6, 1.9, 1.6, 0, BLACK, 6)
	k.add(t, Kit.at(x, y, z, ry))


func _boat(k: Kit, x: float, y: float, z: float) -> void:
	k.wedge([x - 2, x + 2, z - 0.7, z + 0.7], y, [x - 2.4, x + 2.4, z - 0.95, z + 0.95], y + 0.8, WHITE)
	k.wedge([x - 2.4, x + 2.4, z - 0.95, z + 0.95], y + 0.8, [x - 1.8, x + 1.6, z - 0.5, z + 0.5], y + 1.5, ORANGE)


func _man(k: Kit, x: float, y: float, z: float, job: int) -> void:
	k.box(0.3, 0.8, 0.42, x, y, z, 0x2c3238)
	k.box(0.36, 0.65, 0.56, x, y + 0.8, z, VEST[job])
	k.box(0.26, 0.28, 0.26, x, y + 1.48, z, 0xd9a88a)
	k.box(0.34, 0.14, 0.34, x, y + 1.7, z, WHITE if job == 1 else DARK)


func _crowd(k: Kit, l: Array, y: float) -> void:
	for p: Array in l:
		_man(k, p[0], y, p[1], p[2])


## Windows around a block: x0 x1 z0 z1
func _glass(k: Kit, r: Array, y: float, h: float, out := 0.4) -> void:
	k.loft([Kit.rect(r[0], r[1], r[2], r[3], y), Kit.rect(r[0], r[1] + out, r[2] - out * 0.4, r[3] + out * 0.4, y + h)], [Kit.hex(GLASS)], Kit.hex(GLASS))
	var n := int((r[3] - r[2]) / 2.4)
	for i in n + 1:
		var z := lerpf(r[2], r[3], i / float(n))
		k.beam(Vector3(r[1] + 0.05, y, z), Vector3(r[1] + out + 0.05, y + h, z), 0.22, GREY)
	n = int((r[1] - r[0]) / 2.8)
	for i in n + 1:
		var x := lerpf(r[0], r[1], i / float(n))
		for q: Array in [[r[2], -1.0], [r[3], 1.0]]:
			k.beam(Vector3(x, y, q[0] + q[1] * 0.05), Vector3(x, y + h, q[0] + q[1] * (out * 0.4 + 0.05)), 0.22, GREY)


func _ports(k: Kit, x0: float, x1: float, y: float, z: float, gap := 3.0) -> void:
	var x := x0
	while x <= x1:
		k.box(1.2, 0.55, 0.14, x, y, z, WARM, 0, 0, 0, 0.5)
		x += gap


func _mast(k: Kit, x: float, y: float, z: float, h: float) -> void:
	for p: Vector2 in [Vector2(-1.2, -1.1), Vector2(-1.2, 1.1), Vector2(1.3, 0)]:
		k.beam(Vector3(x + p.x, y, z + p.y), Vector3(x, y + h, z), 0.26, DARK)
	for i in 3:
		k.box(0.3, 0.25, 5.6 - i * 1.4, x, y + h * (0.35 + i * 0.22), z, DARK)
	k.ball(0.8, x, y + h, z, WHITE, 8)
	k.beam(Vector3(x, y + h, z), Vector3(x, y + h + 3.5, z), 0.14, DARK)
	k.box(0.35, 0.35, 0.35, x, y + h + 3.4, z, 0xff5040, 0, 0, 0, 0.0)


func _dish(k: Kit, x: float, y: float, z: float, r := 1.15) -> void:
	k.cyl(r * 0.75, r * 0.9, 0.8, x, y, z, LIGHT, 8)
	k.ball(r, x, y + 0.8 + r * 0.75, z, WHITE, 10)


func _funnel(k: Kit, x: float, y: float, z: float, h: float, c := GREY) -> void:
	k.loft([Kit.rect(x - 2, x + 2, z - 1.6, z + 1.6, y), Kit.rect(x - 2.6, x + 1.0, z - 1.4, z + 1.4, y + h), Kit.rect(x - 2.8, x + 0.8, z - 1.4, z + 1.4, y + h + 1.0)], [Kit.hex(c), Kit.hex(BLACK)], Kit.hex(BLACK))
	k.box(4.2, 0.7, 3.3, x - 0.5, y + h * 0.5, z, ORANGE)


func _plates(k: Kit, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	var i := 0
	var x := x0
	while x + 5 <= x1:
		var z := z0
		while z + 5 <= z1:
			var h := (i * 7 + int(z) * 3) % 5
			if h < 2:
				k.mark(x + 0.1, x + 4.9, z + 0.1, z + 4.9, y + 0.02, 0x575e64 if h else 0x434a50)
			z += 5
			i += 1
		x += 5
		i += 1


func _lane(k: Kit, x0: float, x1: float, z: float, hw: float, y: float) -> void:
	k.mark(x0, x1, z - hw, z + hw, y + 0.03, 0x3e4449)
	var x := x0 + 5
	while x + 4 < x1:
		k.mark(x, x + 4, z - 0.3, z + 0.3, y + 0.08, ORANGE)
		x += 7.6
	for q: float in [-1.0, 1.0]:
		k.mark(x0, x1, z + q * hw - 0.2, z + q * hw + 0.2, y + 0.08, WHITE)
	for i in 5:
		k.mark(x0 + 0.8, x0 + 4.2, z - hw + (i + 0.3) * hw * 0.4, z - hw + (i + 0.8) * hw * 0.4, y + 0.08, WHITE)


func _lift(k: Kit, x: float, z: float, a: float, b: float, y: float) -> void:
	k.mark(x - a, x + a, z - b, z + b, y + 0.05, 0x383e43)
	for q: float in [-1.0, 1.0]:
		for i in 8:
			k.mark(x - a + i * a / 4, x - a + (i + 0.55) * a / 4, z + q * b - 0.25, z + q * b + 0.25, y + 0.1, YELLOW)
			k.mark(x + q * a - 0.25, x + q * a + 0.25, z - b + i * b / 4, z - b + (i + 0.55) * b / 4, y + 0.1, YELLOW)


func _pad(k: Kit, x: float, z: float, r: float, y: float) -> void:
	for i in 28:
		var a := i * TAU / 28
		k.box(0.45, 0.04, r * 0.19, x + cos(a) * r, y + 0.06, z + sin(a) * r, WHITE, -a)
	k.mark(x - 1.8, x - 1.2, z - 1.6, z + 1.6, y + 0.1, WHITE)
	k.mark(x + 1.2, x + 1.8, z - 1.6, z + 1.6, y + 0.1, WHITE)
	k.mark(x - 1.2, x + 1.2, z - 0.3, z + 0.3, y + 0.1, WHITE)


func _fence(k: Kit, l: Array, y: float) -> void:
	var p := PackedVector3Array()
	for v: Array in l:
		p.append(Vector3(v[0], y, v[1]))
	k.rail(p, 1.0, 2.2, 0x9aa4a8, 0.08)


# ---------- the designs ----------

## Two hulls, one wide deck. The dock is open at the back.
func twin() -> Kit:
	var k := Kit.new()
	var D := 11.5
	for q: float in [-1.0, 1.0]:
		_hull(k, q * 15, 6.2, -48, 50, 9.0, GREY, LOW, 0.9)
		for i in 14:
			k.beam(Vector3(-42 + i * 5, 2.2, q * 21), Vector3(-42 + i * 5, 9, q * 21.5), 0.3, LOW)
		_ports(k, -38, 22, 5.6, q * 21.4)
	# the bridge deck between the hulls, with a slot at the back
	k.slab([[26, -21.6], [36, -20.6], [46.5, -16.2], [46.5, -13.8], [36, -9.4], [26, -9]], 8.0, D, LOW, 0.98, DECK)
	k.slab([[26, -9], [30, -9], [30, 9], [26, 9]], 7.0, D, LOW, 1.0, DECK)
	k.slab([[26, 9], [47, 9.4], [47, 20.4], [26, 21.6]], 8.0, D, LOW, 0.98, DECK)
	k.slab([[26, -21.6], [26, 21.6], [-20, 21.6], [-20, -21.6]], 7.0, D, LOW, 1.0, DECK)
	for q: float in [-1.0, 1.0]:
		k.box(30, D - 7, 13.6, -34.5, 7.0, q * 14.8, LOW, 0, 0, 0, 1.0, DECK)
		k.box(74, 0.35, 0.4, -12, D - 1.1, q * 21.7, ORANGE)
	# the dock: warm light, a floor in the water, boats
	k.box(0.3, 5, 14, -20.2, 2.0, 0, BLACK)
	for z: float in [-5.0, 0.0, 5.0]:
		k.box(0.2, 0.25, 3, -20.5, 6.2, z, WARM, 0, 0, 0, 0.0)
	k.wedge([-46, -21, -7.6, 7.6], -0.6, [-34, -21, -7.6, 7.6], 1.2, DARK)
	k.beam(Vector3(-34, D + 4, -8.4), Vector3(-34, D + 4, 8.4), 0.9, YELLOW)
	for q: float in [-1.0, 1.0]:
		k.beam(Vector3(-34, D, q * 8.6), Vector3(-34, D + 4.4, q * 8.4), 0.8, YELLOW)
	k.box(2, 1.0, 2, -34, D + 2.7, 2, DARK)
	k.beam(Vector3(-34, D + 2.8, 2), Vector3(-34, 4.5, 2), 0.1, BLACK)
	props.append(["gunboat", "cannon", -40, 0.3, -2.4, PI])
	props.append(["tank", "cannon", -27, 1.3, 3.6, PI])
	_plates(k, -20, 26, -20, 6, D)
	_lane(k, -49, 46, 14.8, 5.0, D)
	_lift(k, 4, 1, 5, 4.6, D)
	# tower on the left hull
	k.wedge([-40, -12, -21, -9.6], D, [-39.4, -12.6, -20.6, -10], D + 7, GREY)
	_ports(k, -37, -15, D + 4.4, -9.8)
	_ports(k, -37, -15, D + 4.4, -20.9)
	k.box(27.6, 0.45, 11.4, -26, D + 6.8, -15.3, ORANGE)
	k.wedge([-28, -13, -21.6, -8], D + 7.2, [-27.6, -12.6, -22.4, -6.6], D + 9.4, LOW)
	_glass(k, [-27.4, -12.8, -22.2, -6.8], D + 9.4, 2.2)
	k.box(16, 0.7, 17, -20, D + 11.6, -14.5, LIGHT, 0, 0, 0.2)
	k.wedge([-26, -17, -18, -11], D + 12.3, [-25, -18, -17, -12], D + 15, GREY)
	_mast(k, -21.5, D + 15, -14.5, 9)
	_dish(k, -15, D + 12.3, -19)
	_dish(k, -15, D + 12.3, -10)
	_funnel(k, -34, D + 7, -15.3, 5)
	_gun(k, 24, D, -14.5)
	_small_gun(k, 36, D, -15)
	_small_gun(k, -45, D, -15, PI)
	k.box(7, 1.2, 4.4, 8, D, -18, DARK, 0, 0, 0.15)
	for i in 8:
		k.box(1.2, 0.12, 1.5, 5.6 + (i % 4) * 1.6, D + 1.2, -18.9 + (i / 4) * 1.8, ORANGE if i % 2 else LIGHT)
	for x: float in [-6.0, 2.0]:
		_boat(k, x, D - 3, -22.8)
	_fence(k, [[-49, -21.4], [-41, -21.4]], D)
	_fence(k, [[-11, -21.4], [36, -20.8]], D)
	_fence(k, [[-20, -7.6], [-49, -7.6]], D)
	_fence(k, [[-20, 7.8], [-49, 7.8]], D)
	for x: float in [-10.0, 14.0]:
		props.append(["striker", "rocket", x, D + 1.35, 2.0 if x < 0 else 3.0, 0.5])
	props.append(["scout", "camera", -36, D + 1.3, 14.8, 0])
	_crowd(k, [[-12, -3, 1], [-8, -4, 1], [-5, 6, 1], [16, -3, 0], [18, -9, 4], [20, -8, 4], [-10, -8, 3], [-14, 5, 2], [11, 7, 1], [28, -9, 4], [-30, 9, 0], [30, 10, 3], [8, -5, 2], [9, -6, 2]], D)
	return k


## An old cargo ship, rebuilt for war.
func cargo() -> Kit:
	var k := Kit.new()
	var D := 9.5
	_hull(k, 0, 11.5, -52, 50, D, RUST, 0x7c4230, 1.0)
	for q: float in [-1.0, 1.0]:
		for i in 7: # plates of another colour
			k.box(6.5, 2.6, 0.12, -40 + i * 9.6, 4.4 + (i % 3) * 1.1, q * 11.75, [GREY, RUST2, 0x5f6a70, RUST2, LOW, 0x71503f, GREY][i])
		k.box(66, 0.4, 0.4, -14, D - 0.4, q * 11.9, WHITE)
		# armour and small doors
		for x: float in [-22.0, 2.0]:
			k.box(9, 4.4, 0.3, x, 2.6, q * 11.8, BLACK)
			k.box(8, 0.2, 0.4, x, 6.6, q * 11.9, WARM, 0, 0, 0, 0.0)
			k.add(Kit.new().box(8.4, 0.35, 6.5, 0, 0, 0, DARK), Kit.at(x, 1.5, q * 14.6, 0, 0, q * 0.32))
	k.slab([[24, -11.4], [33, -10.4], [45, -5.6], [50.6, -0.8], [50.6, 0.8], [45, 5.6], [33, 10.4], [24, 11.4]], D - 0.4, D + 2.6, 0x7c4230, 0.95, DECK) # high bow
	# stern house, white and tall
	k.wedge([-51, -31, -11, 11], D, [-50.6, -31.4, -10.8, 10.8], D + 6, WHITE)
	k.wedge([-49, -32, -10, 10], D + 6, [-49, -32.4, -9.6, 9.6], D + 11.5, WHITE)
	for y: float in [2.0, 4.6, 8.2]:
		for i in 7:
			k.box(0.16, 0.9, 1.0, -31.2 if y < 6 else -32.0, D + y, -8.4 + i * 2.8, WARM, 0, 0, 0, 0.5)
		for q: float in [-1.0, 1.0]:
			_ports(k, -47, -35, D + y, q * (11.0 if y < 6 else 9.95), 2.6)
	k.box(18.4, 0.4, 25, -40.4, D + 11.5, 0, 0x7c4230)
	_glass(k, [-43, -32, -8.5, 8.5], D + 11.9, 2.4)
	k.box(12.4, 0.6, 24, -37.6, D + 14.3, 0, WHITE)
	for q: float in [-1.0, 1.0]:
		k.box(6, 1.2, 3.6, -35, D + 11.9, q * 10.4, WHITE)
		_small_gun(k, -36, D + 14.9, q * 9)
		_boat(k, -42, D + 6.4, q * 11.6)
	_funnel(k, -46, D + 11.8, 0, 7, RUST)
	_mast(k, -38, D + 14.9, 0, 9)
	_dish(k, -34, D + 14.9, -4)
	# the flight deck on posts over the old holds
	var F := D + 5.0
	for x: float in [-26.0, -13.0, 0.0, 13.0, 24.0]:
		for q: float in [-1.0, 1.0]:
			k.beam(Vector3(x, D, q * 10), Vector3(x, F, q * 12.5), 0.8, LOW)
	k.slab([[31, -11], [31, 11], [22, 15], [-29.6, 15], [-29.6, -15], [22, -15]], F - 0.9, F, LOW, 0.98, DECK)
	_plates(k, -29, 24, -14.5, 14.5, F)
	_lane(k, -29, 30, 4, 4.6, F)
	_lift(k, -18, -9, 5, 4.4, F)
	_pad(k, 14, -8, 4.2, F)
	# containers under the deck: rooms
	for i in 12:
		var c: int = [0x3f6f78, RUST2, 0x6f7a5a, ORANGE, 0x5f6a70, 0x8a6a45][i % 6]
		k.box(6, 2.6, 2.5, -24 + (i % 6) * 8.5, D, (-8.6 if i < 6 else 8.6), c)
	# cranes with a gun platform
	for p: Array in [[-6.0, -17.2, 0.5], [22.0, 17.0, 2.7]]:
		var z: float = p[1]
		k.box(3, 7, 3, p[0], F - 7, z * 0.93, LOW)
		k.cyl(1.3, 1.6, 8, p[0], F, z * 0.93, YELLOW, 8)
		k.box(3.4, 2.4, 3, p[0], F + 7, z * 0.93, YELLOW, p[2], 0, 0.2)
		var tip := Vector3(p[0] + cos(p[2]) * 19, F + 16, z * 0.93 - sin(p[2]) * 19 * signf(-z))
		tip.z = z * 0.93 + (4.0 if z < 0 else -3.0)
		k.beam(Vector3(p[0], F + 8.4, z * 0.93), tip, 0.7, YELLOW)
		k.beam(Vector3(p[0], F + 12, z * 0.93), tip, 0.12, BLACK)
		k.beam(Vector3(p[0], F + 9, z * 0.93), Vector3(p[0], F + 12, z * 0.93), 0.4, YELLOW)
		k.beam(tip, tip - Vector3(0, 7, 0), 0.1, BLACK)
	_gun(k, 37, D + 2.6, 0, 0.0, 0.95)
	_fence(k, [[22, 15], [-29.6, 15]], F)
	_fence(k, [[22, -15], [-29.6, -15]], F)
	props.append(["striker", "rocket", 1, F + 1.35, -9, 0.6])
	props.append(["striker", "bomb", 24, F + 1.35, 3, 0])
	props.append(["scout", "camera", -24, F + 1.3, 4, 0])
	props.append(["lifter", "", 14, F + 1.3, -8, 0.4])
	props.append(["gunboat", "cannon", -20, 0.3, 24, 0.2])
	_crowd(k, [[-10, -7, 1], [-8, -8, 1], [-5, -10, 2], [6, -3, 1], [19, 10, 3], [20, 11, 3], [21, 9.5, 3], [-27, -4, 0], [10, 12, 1], [27, -5, 4]], F)
	_crowd(k, [[31, -4, 4], [32, 4, 4], [43, 1, 0]], D + 2.7)
	return k


## Long and narrow, with two small side hulls. Aircraft use the wide back.
func spear() -> Kit:
	var k := Kit.new()
	var D := 9.5
	_hull(k, 0, 6.6, -50, 64, D, 0x59656d, 0x4c575f, 1.5)
	for q: float in [-1.0, 1.0]:
		_hull(k, q * 20, 2.6, -50, -6, 6.0, 0x59656d, 0x4c575f, 0.5)
		k.wedge([-46, -14, q * 20 - 2.2, q * 20 + 2.2], 5.6, [-44, -20, q * 19 - 2.4, q * 19 + 2.4], D, 0x4c575f)
		k.box(34, 0.4, 0.4, -33, D - 1, q * 22.4, ORANGE)
	k.slab([[-6, -7], [-6, 7], [-20, 22], [-51, 22], [-51, -22], [-20, -22]], D - 2.4, D, 0x4c575f, 0.96, DECK)
	k.slab([[60, -1], [60, 1], [34, 6], [-6, 7], [-6, -7], [34, -6]], D - 0.6, D, 0x4c575f, 1.0, DECK)
	_plates(k, -50, -20, -20, 20, D)
	_lane(k, -50, -8, 0, 4.4, D)
	for q: float in [-1.0, 1.0]:
		_pad(k, -30, q * 13, 4.6, D)
		_small_gun(k, -47, D, q * 19, PI)
	_lift(k, -45, -11, 4.4, 4.2, D)
	# sloped tower, all faces lean in
	k.wedge([-7, 30, -6.8, 6.8], D, [-3, 22, -4.6, 4.6], D + 7, 0x66737b)
	k.wedge([-2, 19, -5.0, 5.0], D + 7, [-1, 18, -5.4, 5.4], D + 8.6, 0x59656d)
	_glass(k, [0, 18, -5.2, 5.2], D + 8.6, 2.0, -0.7)
	k.wedge([-1, 17.6, -5.2, 5.2], D + 10.6, [1, 14, -3.6, 3.6], D + 12, 0x66737b)
	k.wedge([2, 9, -2.6, 2.6], D + 12, [3.4, 6.4, -0.8, 0.8], D + 23, 0x59656d)
	for y: float in [15.0, 18.0]:
		k.box(0.4, 0.4, 7 - (y - 15) * 0.8, 5, D + y, 0, DARK)
	k.box(0.4, 0.4, 0.4, 5, D + 23.2, 0, 0xff5040, 0, 0, 0, 0.0)
	_dish(k, 12, D + 12, 0, 1.3)
	k.box(0.2, 4.2, 6, -6.0, D, 0, BLACK, 0, 0.25)
	k.box(0.2, 0.2, 5, -6.6, D + 4.4, 0, WARM, 0, 0, 0, 0.0)
	for q: float in [-1.0, 1.0]:
		k.beam(Vector3(-4, D + 6.6, q * 4.9), Vector3(20, D + 6.6, q * 4.9), 0.4, ORANGE)
		for i in 7:
			k.box(1.4, 0.5, 0.2, 0 + i * 3, D + 3.6, q * 5.75, WARM, 0, 0, 0, 0.5)
	_gun(k, 42, D, 0, 0, 0.85)
	for i in 8:
		k.box(1.3, 0.14, 1.3, 31 + (i % 4) * 1.7 - 1, D, -0.9 + (i / 4) * 1.8, ORANGE if i % 2 else LIGHT)
	# the gate at the back
	k.box(0.3, 5.6, 9, -50.3, 1.0, 0, 0x15191c)
	k.box(0.3, 0.3, 8, -50.6, 6.4, 0, WARM, 0, 0, 0, 0.0)
	k.add(Kit.new().box(6, 0.35, 8.6, 0, 0, 0, DARK), Kit.at(-53, 0.3, 0, 0, 0.24))
	_fence(k, [[-6, -7], [-20, -21.6], [-51, -21.6]], D)
	_fence(k, [[-6, 7], [-20, 21.6], [-51, 21.6]], D)
	_fence(k, [[34, -5.8], [58, -1.2]], D)
	_fence(k, [[34, 5.8], [58, 1.2]], D)
	props.append(["striker", "rocket", -30, D + 1.35, -13, 0.4])
	props.append(["lifter", "", -30, D + 1.3, 13, -0.4])
	props.append(["scout", "camera", -43, D + 1.3, 0, 0])
	props.append(["striker", "bomb", -45, D + 1.35, 12, 0])
	_crowd(k, [[-24, -7, 1], [-22, -8, 1], [-35, 6, 1], [-20, 8, 3], [-19, 9, 3], [-20, 10, 3], [-10, -3, 2], [-9, 3, 0], [35, -4, 4], [36, 4, 4], [-38, -7, 1], [52, 0.8, 0]], D)
	return k


## The bridge is at the front. A low open deck lies behind it, under a large arch crane.
func arch() -> Kit:
	var k := Kit.new()
	var D := 6.5
	_hull(k, 0, 17, -50, 46, D, GREY, LOW, 0.95)
	for q: float in [-1.0, 1.0]:
		_ports(k, -38, 8, 4.0, q * 17.5)
		for i in 11:
			k.beam(Vector3(-44 + i * 5, 2, q * 16.3), Vector3(-44 + i * 5, D, q * 17.5), 0.35, LOW)
		k.box(60, 0.4, 0.4, -18, D - 0.3, q * 17.7, ORANGE)
	k.slab([[14, -17.6], [14, 17.6], [-50.5, 17], [-50.5, -17]], D - 0.4, D, LOW, 1.0, DECK)
	_plates(k, -50, 12, -16.5, 16.5, D)
	_lane(k, -50, 12, 9, 5.0, D)
	_lift(k, 2, -9, 5, 4.6, D)
	_pad(k, -14, -9, 5, D)
	# front block with the bridge
	var front := [[12, -17.2], [27, -16.4], [38, -10.6], [45, -1.5], [45, 1.5], [38, 10.6], [27, 16.4], [12, 17.2]]
	k.slab(front, D, D + 5.6, GREY, 1.0)
	k.slab(front, D + 5.6, D + 6.1, ORANGE, 1.0)
	k.slab(front, D + 6.1, D + 7, LIGHT, 1.0, DECK)
	for y: float in [2.4]:
		for q: float in [-1.0, 1.0]:
			_ports(k, 15, 25, D + y, q * 17.0)
	for z: float in [-9.0, 9.0]: # hangar gates to the deck
		k.box(0.3, 5, 10, 12.1, D, z, BLACK)
		k.box(0.4, 0.25, 9, 11.9, D + 5.0, z, WARM, 0, 0, 0, 0.0)
	k.wedge([14, 27, -13, 13], D + 7, [14.4, 28, -14, 14], D + 10, GREY)
	_glass(k, [15, 27.6, -13.6, 13.6], D + 10, 2.4, 0.9)
	k.box(15, 0.7, 29.4, 21.4, D + 12.4, 0, LIGHT, 0, 0, 0.2)
	_mast(k, 19, D + 13, 0, 10)
	for q: float in [-1.0, 1.0]:
		_funnel(k, 16.5, D + 12.6, q * 10.5, 4.5)
		_dish(k, 25, D + 13.1, q * 6)
		_small_gun(k, 31, D + 7, q * 11)
	_gun(k, 32.4, D + 7, 0, 0, 0.9)
	# the arch: it moves on rails along the deck
	var x := -37.0
	for q: float in [-1.0, 1.0]:
		k.mark(-50, 10, q * 16.4 - 0.25, q * 16.4 + 0.25, D + 0.06, 0x9aa4a8)
		k.wedge([x - 3.4, x + 3.4, q * 16.4 - 1.1, q * 16.4 + 1.1], D, [x - 1.8, x + 1.8, q * 16 - 1.1, q * 16 + 1.1], D + 14, YELLOW)
		k.box(7.6, 1.2, 2.8, x, D, q * 16.4, DARK)
	k.box(4, 2.6, 35, x, D + 13.4, 0, YELLOW)
	k.box(4.3, 0.6, 35.4, x, D + 14.4, 0, BLACK)
	k.box(3, 2.2, 3, x + 2.6, D + 12.6, 8, GLASS)
	k.box(3, 1, 3, x, D + 12.4, -6, DARK)
	for z: float in [-8.0, -4.0]:
		k.beam(Vector3(x, D + 12.4, z), Vector3(x, D + 6.4, z), 0.1, BLACK)
	k.digits("07", x, D + 16.1, 1.5, 3.0, WHITE)
	props.append(["gunboat", "cannon", x, D + 4.0, -6, PI / 2])
	props.append(["tank", "cannon", -24, D, -12, 0])
	props.append(["tank", "aa", -30, D, -12, 0])
	props.append(["striker", "rocket", 2, D + 1.35, 9, 0])
	props.append(["scout", "camera", -46, D + 1.3, 9, 0])
	props.append(["lifter", "", -14, D + 1.3, -9, 0.4])
	k.box(0.4, 4.6, 14, -50.6, 1.2, -6, 0x15191c)
	k.add(Kit.new().box(7, 0.35, 13, 0, 0, 0, DARK), Kit.at(-53.6, 0.3, -6, 0, 0.24))
	_fence(k, [[11, -17.3], [-50, -16.9]], D)
	_fence(k, [[11, 17.3], [-50, 16.9]], D)
	_fence(k, [[44, 0], [37, -10.4], [27, -16], [14, -16.6]], D + 7)
	_crowd(k, [[-20, -4, 1], [-8, -4, 1], [-4, 3, 1], [6, 2, 0], [-26, -9, 3], [-27, -8, 3], [-25, -8, 3], [-33, 0, 2], [9, -4, 2], [-10, 14, 1]], D)
	_crowd(k, [[34, 5, 4], [29, -6, 4]], D + 7)
	return k
