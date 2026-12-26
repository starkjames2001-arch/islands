class_name BridgeRoom
extends RefCounted
## The shape of the room. It fills the kits and the lists. Bridge makes the nodes.
## x to the bow, z to the right, y = 0 is the floor.

const X := 8.0
const Z := 6.0
const H := 3.2
const SILL := 0.9 ## lower edge of the windows
const TOP := 2.68 ## upper edge
const RAKE := 0.55 ## the windows lean to the front
const POSTS := [-6.0, -3.6, -1.2, 1.2, 3.6, 6.0]

const WALL := 0x4a565a
const PANEL := 0x59666a
const DARK := 0x262d31
const BLACK := 0x14181b
const LIGHT := 0x98a5a9
const HOT := 0xe07b2a
const RED := 0xa92c22
const CREAM := 0xd9d2bd
const BRASS := 0xb08a3a
const LEATHER := 0x4c3024

var k := BridgeKit.new() ## all that does not move
var glow := BridgeKit.new() ## lamps that give light
var outline := {} ## station id -> BridgeKit
var lamps: Array[Dictionary] = [] ## {xf, color, phase, on, speed, always}
var labels: Array[Dictionary] = [] ## {text, xf, h, fg, bg}
var screens: Array[Dictionary] = [] ## {id, xf, w, h, px: Vector2i}
var side := Transform3D() ## place of the console that is built now


func build() -> void:
	_shell()
	_floor()
	_ceiling()
	_front()
	_map_table()
	_hangar()
	_engineering()
	_side_shelves()
	_back_wall()
	_chair()
	_outside()


# ---------- small helpers ----------
func _place(t: Transform3D) -> void:
	side = t
	k.xf = t
	glow.xf = t


## Local axes of a panel that the player sees when he looks along +x. lean: 0 = upright, 90 degrees = flat
static func panel(at: Vector3, lean: float) -> Transform3D:
	var up := Vector3(sin(lean), cos(lean), 0)
	var right := Vector3(0, 0, 1)
	return Transform3D(Basis(right, up, right.cross(up)), at)


func _screen(id: String, t: Transform3D, w: float, h: float, wide: int, bezel := 0.045) -> void:
	screens.append({"id": id, "xf": side * t, "w": w, "h": h, "px": Vector2i(wide, int(round(wide * h / w)))})
	var old := k.xf
	k.xf = side * t
	for s in [-1, 1]:
		k.block(Vector3(bezel, h + 2 * bezel, 0.05), Vector3(s * (w + bezel) * 0.5, 0, 0.008), BLACK)
		k.block(Vector3(w, bezel, 0.05), Vector3(0, s * (h + bezel) * 0.5, 0.008), BLACK)
		for q in [-1, 1]: k.block(Vector3(0.02, 0.02, 0.012), Vector3(s * (w + bezel) * 0.5, q * (h + bezel) * 0.5, 0.036), LIGHT, Vector3(0, 0, 0.6))
	k.xf = old


func _label(text: String, t: Transform3D, h := 0.05, fg := CREAM, bg := 0x1a2023) -> void:
	labels.append({"text": text, "xf": side * t, "h": h, "fg": fg, "bg": bg})


## A key that glows
func _lamp(at: Transform3D, color: int, on := 1.0, speed := 0.2, size := 0.05) -> void:
	lamps.append({"xf": side * at * Transform3D(Basis.from_scale(Vector3(size, size, 0.014)), Vector3(0, 0, 0.007)), "color": Color.hex((color << 8) | 255), "phase": randf(), "on": on, "speed": speed, "always": 1.0 if on >= 1.0 else 0.0})


## A field of keys on a panel. Most are dark, some are on, and a few blink
func _keys(t: Transform3D, nx: int, ny: int, dx := 0.075, dy := 0.075, colors := [0xffa040, 0x4fd6c6, 0x74d060]) -> void:
	var old := k.xf
	k.xf = side * t
	k.block(Vector3(nx * dx + 0.03, ny * dy + 0.03, 0.016), Vector3.ZERO, BLACK)
	for i in nx:
		for j in ny:
			var at := Vector3((i - (nx - 1) * 0.5) * dx, (j - (ny - 1) * 0.5) * dy, 0.008)
			var q := randf()
			if q < 0.45: k.block(Vector3(dx * 0.68, dy * 0.68, 0.016), at + Vector3(0, 0, 0.006), 0x343d42)
			else: _lamp(t * Transform3D(Basis(), at), colors[randi() % colors.size()], 1.0 if q < 0.8 else randf_range(0.3, 0.8), randf_range(0.12, 0.7), dx * 0.68)
	k.xf = old


func _outline(id: String, parts: Array) -> void: # [size, transform]
	var o := BridgeKit.new()
	for p in parts:
		o.xf = side * p[1]
		var w: float = p[0].x
		var h: float = p[0].y
		var r := 0.014
		for s in [-1, 1]:
			o.block(Vector3(w + r, r, r), Vector3(0, s * h * 0.5, 0), 0xffffff)
			o.block(Vector3(r, h + r, r), Vector3(s * w * 0.5, 0, 0), 0xffffff)
	outline[id] = o


## A gauge with a needle
func _dial(t: Transform3D, r: float, v: float) -> void:
	var old := k.xf
	k.xf = side * t
	k.mat = 0.95
	k.rod(Vector3(0, 0, -0.02), Vector3(0, 0, 0.022), r * 1.18, 0x59646a, 14)
	k.mat = 0.2
	k.rod(Vector3(0, 0, 0.018), Vector3(0, 0, 0.026), r, 0xcfc9b4, 14)
	for i in 7: k.block(Vector3(0.006, r * 0.2, 0.004), Vector3(sin(-2.1 + i * 0.7), cos(-2.1 + i * 0.7), 0) * r * 0.82 + Vector3(0, 0, 0.027), BLACK if i < 6 else RED, Vector3(0, 0, 2.1 - i * 0.7))
	var a := -2.1 + 4.2 * v
	k.block(Vector3(0.009, r * 0.85, 0.006), Vector3(sin(a), cos(a), 0) * r * 0.32 + Vector3(0, 0, 0.032), RED, Vector3(0, 0, -a))
	k.mat = 0.5
	k.xf = old


# ---------- the room ----------
func _shell() -> void:
	_place(Transform3D())
	k.box(2 * X + 0.9, 0.3, 2 * Z + 0.6, 0.15, -0.3, 0, 0x3a4246)
	for x in [-5.6, -3.2, -0.8, 1.6, 4.0]: k.box(0.012, 0.004, 2 * Z, x, 0, 0, 0x181d20) # joints of the plates
	for z in [-3.0, 3.0]: k.box(2 * X, 0.004, 0.012, 0, 0, z, 0x181d20)
	k.box(2 * X + 1.6, 0.25, 2 * Z + 0.8, 0.4, H, 0, 0x394246) # roof
	# front: a wall with a shelf, a head beam, and posts that lean
	k.box(0.3, SILL, 2 * Z, X + 0.05, 0, 0, WALL)
	k.prism([Vector2(7.72, SILL - 0.05), Vector2(8.2, SILL - 0.05), Vector2(8.2, SILL + 0.02), Vector2(7.72, SILL + 0.02)], -Z, Z, DARK)
	k.box(0.03, 0.05, 2 * Z, 7.71, SILL - 0.045, 0, HOT)
	k.prism([Vector2(X + RAKE - 0.2, TOP), Vector2(X + RAKE + 0.2, TOP), Vector2(X + RAKE + 0.3, H), Vector2(X + RAKE - 0.35, H)], -Z - 0.15, Z + 0.15, WALL)
	for z in POSTS:
		var w := 0.11 if absf(z) < 5 else 0.2
		k.prism([Vector2(X - 0.1, SILL), Vector2(X + 0.14, SILL), Vector2(X + RAKE + 0.14, TOP), Vector2(X + RAKE - 0.1, TOP)], z - w, z + w, 0x414c51)
		k.prism([Vector2(X - 0.13, SILL), Vector2(X - 0.09, SILL), Vector2(X + RAKE - 0.09, TOP), Vector2(X + RAKE - 0.13, TOP)], z - w * 0.55, z + w * 0.55, 0x586469)
		k.bolts(Vector3(X - 0.13, SILL + 0.1, z), Vector3(X + RAKE - 0.13, TOP - 0.1, z), 7, 0.03)
	for i in 5: # rubber around the panes
		var a: float = POSTS[i] + 0.12
		var b: float = POSTS[i + 1] - 0.12
		k.box(0.06, 0.035, b - a, X + 0.03, SILL + 0.02, (a + b) / 2, BLACK)
		k.box(0.06, 0.035, b - a, X + RAKE + 0.0, TOP - 0.035, (a + b) / 2, BLACK)
	# sides: windows from the front to x = -1.6, then a solid wall
	for s in [-1, 1]:
		k.box(2 * X + 0.3, SILL, 0.3, 0, 0, s * (Z + 0.15), WALL)
		k.box(9.7, 0.07, 0.34, 3.2, SILL - 0.05, s * (Z + 0.05), DARK)
		k.box(9.6, 0.05, 0.03, 3.2, SILL - 0.045, s * (Z - 0.13), HOT)
		k.box(2 * X + 0.9, H - TOP, 0.34, 0.4, TOP, s * (Z + 0.13), WALL)
		k.box(6.4, TOP - SILL, 0.3, -4.8, SILL, s * (Z + 0.15), WALL)
		for x in [-1.6, 1.6, 4.8]:
			k.box(0.2, TOP - SILL, 0.26, x, SILL, s * (Z + 0.12), 0x414c51)
			k.box(0.11, TOP - SILL, 0.05, x, SILL, s * (Z - 0.03), 0x586469)
			k.bolts(Vector3(x, SILL + 0.1, s * (Z - 0.06)), Vector3(x, TOP - 0.1, s * (Z - 0.06)), 7, 0.03)
		# ribs of the hull behind, with holes that are only dark plates
		for x in [-7.4, -6.1, -2.6]:
			k.box(0.1, H, 0.2, x, 0, s * (Z - 0.1), PANEL)
			k.box(0.26, H, 0.03, x, 0, s * (Z - 0.2), PANEL)
			k.bolts(Vector3(x - 0.08, 0.2, s * (Z - 0.22)), Vector3(x - 0.08, H - 0.2, s * (Z - 0.22)), 12, 0.03)
			k.bolts(Vector3(x + 0.08, 0.2, s * (Z - 0.22)), Vector3(x + 0.08, H - 0.2, s * (Z - 0.22)), 12, 0.03)
		k.box(6.2, 0.1, 0.03, -4.9, 1.0, s * (Z - 0.01), 0x7d4a22)
		k.box(2 * X, 0.12, 0.04, 0, 0, s * (Z - 0.02), BLACK)
		# hand rail
		k.mat = 0.95
		k.rod(Vector3(-1.4, 1.02, s * 5.78), Vector3(7.6, 1.02, s * 5.78), 0.024, LIGHT)
		for i in 6: k.rod(Vector3(-1.3 + i * 1.75, 1.02, s * 5.78), Vector3(-1.3 + i * 1.75, 0.9, s * 5.95), 0.014, LIGHT, 6)
		k.mat = 0.5
	k.box(0.3, H, 2 * Z + 0.3, -X - 0.15, 0, 0, WALL)
	k.box(0.04, 0.12, 2 * Z, -X + 0.02, 0, 0, BLACK)


## Marks and covers on the floor. All of it is flat, nobody has to walk around it
func _floor() -> void:
	_place(Transform3D())
	for s in [-1, 1]: # the way from the door to the front
		k.box(12.9, 0.003, 0.05, -1.0, 0.002, s * 2.3, 0xb8892a)
		k.box(11.6, 0.025, 0.2, 0.0, 0, s * 4.75, 0x1c2225) # cover of the cables
		for i in 9: k.box(0.02, 0.03, 0.2, -5.4 + i * 1.35, 0, s * 4.75, 0x3a4448)
	k.box(0.05, 0.003, 4.65, -7.45, 0.002, 0, 0xb8892a)
	# a hatch in the floor
	k.box(1.5, 0.02, 1.5, -4.4, 0, 0, 0x2b3236)
	k.box(1.32, 0.03, 1.32, -4.4, 0, 0, 0x465257)
	for i in 5: k.box(1.1, 0.036, 0.04, -4.4, 0, -0.44 + i * 0.22, 0x56646a)
	k.bolts(Vector3(-5.1, 0.02, -0.7), Vector3(-3.7, 0.02, -0.7), 6, 0.045)
	k.bolts(Vector3(-5.1, 0.02, 0.7), Vector3(-3.7, 0.02, 0.7), 6, 0.045)
	for i in 12: k.box(0.12, 0.003, 0.09, -5.2 + i * 0.146, 0.004, -0.83, BLACK if i % 2 else 0xb8892a, 0.0)
	for i in 12: k.box(0.12, 0.003, 0.09, -5.2 + i * 0.146, 0.004, 0.83, BLACK if i % 2 else 0xb8892a, 0.0)
	k.mat = 0.95
	k.ring(Vector3(-4.9, 0.04, 0), Vector3(0.2, 1, 0), 0.07, 0.01, LIGHT, 12)
	k.mat = 0.5


func _ceiling() -> void:
	_place(Transform3D())
	for x in [-6.8, -4.4, -2.0, 0.4, 2.8, 5.2]: # I beams
		k.box(0.05, 0.24, 2 * Z, x, H - 0.24, 0, 0x4b575b)
		k.box(0.2, 0.03, 2 * Z, x, H - 0.27, 0, 0x5a676b)
		k.bolts(Vector3(x - 0.06, H - 0.27, -5.6), Vector3(x - 0.06, H - 0.27, 5.6), 16, 0.024)
	k.mat = 0.7
	for q in [[-4.75, 0.07, 0x77848a], [-4.52, 0.045, 0x77848a], [4.7, 0.055, RED], [4.52, 0.04, 0x8b979b], [4.36, 0.03, 0x8b979b]]: # pipes with clamps
		k.rod(Vector3(-7.9, H - 0.36, q[0]), Vector3(8.2, H - 0.36, q[0]), q[1], q[2], 8)
		for x in [-5.6, -3.2, -0.8, 1.6, 4.0, 6.4]: k.box(0.06, 0.05 + q[1] * 2, q[1] * 2 + 0.05, x, H - 0.385 - q[1], q[0], DARK)
	k.mat = 0.5
	# air duct with a grille, cable tray, cables that hang
	k.box(8.6, 0.3, 0.62, -3.7, H - 0.58, 3.4, 0x56636a)
	for x in [-6.6, -4.6, -2.6, -0.6]: k.box(0.05, 0.34, 0.66, x, H - 0.6, 3.4, 0x6b797f)
	for i in 6: k.box(0.02, 0.2, 0.5, 0.62, H - 0.55 + i * 0.0, 3.17 + i * 0.09, BLACK)
	k.box(10.6, 0.02, 0.34, -2.1, H - 0.34, -2.9, 0x39444a)
	for s in [-0.17, 0.17]: k.box(10.6, 0.07, 0.015, -2.1, H - 0.34, -2.9 + s, 0x4b575b)
	k.mat = 0.1
	for i in 5: k.rod(Vector3(-7, H - 0.3, -3.02 + i * 0.06), Vector3(3.2, H - 0.3, -3.02 + i * 0.06), 0.02 + 0.006 * (i % 2), [BLACK, 0x2f3a40, 0x3d2a22, BLACK, 0x20342f][i], 5)
	for q in [[Vector3(2.8, H - 0.28, -2.9), Vector3(5.2, H - 0.2, -4.7), 0.16], [Vector3(2.8, H - 0.28, -2.95), Vector3(4.0, H - 0.1, -1.6), 0.14], [Vector3(-4.4, H - 0.28, -3.0), Vector3(-4.0, 2.4, -5.7), 0.18], [Vector3(-4.4, H - 0.28, -2.95), Vector3(-4.8, 2.4, -5.7), 0.26], [Vector3(-2.0, H - 0.28, -2.9), Vector3(0.0, 2.55, -1.75), 0.2]]: k.cable(q[0], q[1], q[2], 0.017, BLACK)
	k.mat = 0.5
	# lamps in cages
	for p in [Vector2(-5.6, 0.0), Vector2(-3.2, -1.5), Vector2(4.0, -1.6), Vector2(4.0, 1.6), Vector2(-3.2, 4.9)]:
		k.box(0.9, 0.05, 0.24, p.x, H - 0.05, p.y, DARK)
		glow.box(0.78, 0.045, 0.11, p.x, H - 0.1, p.y, 0xffd9a0)
		k.mat = 0.9
		for i in 5: k.box(0.012, 0.09, 0.2, p.x - 0.34 + i * 0.17, H - 0.135, p.y, 0x59646a)
		for s in [-0.09, 0.09]: k.box(0.82, 0.012, 0.012, p.x, H - 0.135, p.y + s, 0x59646a)
		k.mat = 0.5
	# screens above the window
	for q in [["stock", -2.95, 2.05], ["course", 0.0, 2.3], ["state", 2.95, 2.05]]:
		var t := panel(Vector3(7.62, 2.86, q[1]), -0.2)
		k.xf = t
		k.block(Vector3(q[2] + 0.12, 0.56, 0.14), Vector3(0, 0, -0.085), DARK)
		k.xf = Transform3D()
		_screen(q[0], t, q[2], 0.44, 640)
		for s in [-0.7, 0.7]: k.rod(Vector3(7.72, 3.0, q[1] + s), Vector3(7.8, H, q[1] + s), 0.025, DARK, 6)


## The three consoles below the windows
func _front() -> void:
	for q in [["helm", 0.0], ["weapons", 4.0], ["vehicles", -4.0]]:
		var t := Transform3D(Basis(), Vector3(0, 0, q[1]))
		_place(t)
		k.soft(1.2, 0.62, 2.3, 6.98, 0.1, 0, PANEL, 0.03)
		k.box(1.05, 0.1, 2.1, 7.02, 0, 0, BLACK) # foot
		k.prism([Vector2(6.12, 0.72), Vector2(7.5, 0.72), Vector2(7.5, 0.8), Vector2(6.12, 0.78)], -1.2, 1.2, DARK) # desk
		k.box(0.03, 0.05, 2.4, 6.115, 0.725, 0, HOT)
		k.prism([Vector2(6.5, 0.79), Vector2(7.02, 1.29), Vector2(7.34, 1.29), Vector2(7.5, 0.8)], -1.15, 1.15, PANEL) # the leaning face
		k.box(0.36, 0.03, 2.34, 7.17, 1.285, 0, DARK)
		for s in [-1, 1]:
			k.prism([Vector2(6.42, 0.78), Vector2(6.98, 1.34), Vector2(7.38, 1.34), Vector2(7.56, 0.78)], s * 1.15 - 0.03, s * 1.15 + 0.03, DARK)
			k.mat = 0.95
			k.line([Vector3(6.16, 0.8, s * 1.12), Vector3(6.16, 0.92, s * 1.12), Vector3(6.4, 0.92, s * 1.12), Vector3(6.44, 0.8, s * 1.12)], 0.014, LIGHT)
			k.mat = 0.5
		for i in 3: # doors with slits
			k.box(0.02, 0.44, 0.62, 6.37, 0.2, -0.72 + i * 0.72, 0x647277)
			for j in 5: k.box(0.012, 0.018, 0.42, 6.358, 0.28 + j * 0.05, -0.72 + i * 0.72, BLACK)
			k.bolts(Vector3(6.36, 0.6, -0.98 + i * 0.72), Vector3(6.36, 0.6, -0.46 + i * 0.72), 2, 0.025)
		k.mat = 0.1
		k.box(0.85, 0.02, 1.7, 5.55, 0, 0, 0x1a1f22) # mat
		for i in 7: k.box(0.8, 0.012, 0.05, 5.55, 0.02, -0.66 + i * 0.22, 0x2a3136)
		k.mat = 0.5
		var f := panel(Vector3(6.755, 1.045, 0), 0.806) # the leaning face
		_screen(q[0], f * Transform3D(Basis(), Vector3(0, 0.0, 0.012)), 1.42, 0.56, 768)
		_outline(q[0], [[Vector2(1.55, 0.68), f * Transform3D(Basis(), Vector3(0, 0, 0.045))], [Vector2(2.42, 0.1), panel(Vector3(6.09, 0.75, 0), 0)]])
		for s in [-1, 1]: _keys(f * Transform3D(Basis(), Vector3(s * 0.95, 0.12, 0.008)), 3, 4)
	var flat := PI / 2
	# helm: the wheel is a node. Here is its column, the engine telegraph and the compass
	_place(Transform3D())
	k.prism([Vector2(6.05, 0.1), Vector2(6.36, 0.1), Vector2(6.36, 0.9), Vector2(6.2, 1.12), Vector2(6.05, 1.12)], -0.14, 0.14, DARK)
	k.mat = 0.9
	k.rod(Vector3(6.25, 1.0, 0), Vector3(5.98, 1.09, 0), 0.05, LIGHT, 10)
	k.mat = 0.5
	k.soft(0.36, 0.2, 0.3, 6.28, 0.78, 0.86, DARK, 0.03) # telegraph
	k.mat = 0.8
	for s in [-0.09, 0.09]: k.rod(Vector3(6.28, 1.0, 0.86 + s - 0.012), Vector3(6.28, 1.0, 0.86 + s + 0.012), 0.15, BRASS, 20)
	k.mat = 0.5
	_label("FULL", panel(Vector3(6.105, 0.9, 0.86), 0.0), 0.05, 0xffb060)
	_label("ENGINE", panel(Vector3(6.112, 0.755, 0.86), 0.0), 0.036)
	k.cyl(0.17, 0.2, 0.12, 6.28, 0.78, -0.86, BRASS, 16)
	k.ring(Vector3(6.28, 0.905, -0.86), Vector3.UP, 0.17, 0.014, BRASS, 20)
	for s in [-1, 1]: k.cyl(0.05, 0.05, 0.11, 6.28, 0.82, -0.86 + s * 0.235, RED if s < 0 else 0x2c6a3c, 8)
	_label("COMPASS", panel(Vector3(6.112, 0.755, -0.86), 0.0), 0.036)
	for i in 4: _switch(Vector3(6.25, 0.785, -0.52 + i * 0.1), i % 2)
	for i in 3: _switch(Vector3(6.25, 0.785, 0.42 + i * 0.1), 1 - i % 2)
	_label("HELM", panel(Vector3(6.99, 1.33, 0.0), 0.0) * Transform3D(Basis(), Vector3(0, 0.02, 0.02)), 0.1, 0x10161a, 0xc9c2ab)
	# weapons: a stick with a trigger, two covers over red keys
	_place(Transform3D(Basis(), Vector3(0, 0, 4)))
	_stick(Vector3(6.3, 0.79, 0.55), HOT)
	for i in 3:
		var z := -0.75 + i * 0.27
		k.box(0.2, 0.025, 0.2, 6.3, 0.785, z, BRASS if i < 2 else 0x5f6c72)
		_lamp(panel(Vector3(6.3, 0.812, z), flat), [0xff4030, 0xff4030, 0xffa040][i], 1.0, 0.2, 0.1)
		k.mat = 0.8
		k.block(Vector3(0.1, 0.012, 0.15), Vector3(6.425, 0.865, z), RED, Vector3(0, 0, 1.15))
		k.mat = 0.5
		_label(["MISSILE", "TORPEDO", "DECOY"][i], panel(Vector3(6.17, 0.8, z), flat), 0.035)
	k.box(0.03, 0.05, 0.9, 6.11, 0.72, -0.48, 0x20262a)
	_label("WEAPONS", panel(Vector3(6.99, 1.33, 0.0), 0.0) * Transform3D(Basis(), Vector3(0, 0.02, 0.02)), 0.1, 0x10161a, 0xc9c2ab)
	# vehicles: two sticks, pedals, a headset
	_place(Transform3D(Basis(), Vector3(0, 0, -4)))
	_stick(Vector3(6.3, 0.79, -0.84), 0x2f3a40)
	_stick(Vector3(6.3, 0.79, 0.84), 0x2f3a40)
	for s in [-0.14, 0.14]: k.block(Vector3(0.22, 0.03, 0.12), Vector3(6.25, 0.13, s), LIGHT, Vector3(0, 0, 0.5))
	k.ring(Vector3(6.26, 0.82, 0.46), Vector3(0.1, 1, 0), 0.085, 0.012, BLACK, 14)
	for s in [-1, 1]: k.cyl(0.045, 0.045, 0.05, 6.26, 0.79, 0.46 + s * 0.09, 0x35302c, 8)
	for i in 4: _switch(Vector3(6.25, 0.785, -0.14 + i * 0.09), i % 2)
	_label("VEHICLES", panel(Vector3(6.99, 1.33, 0.0), 0.0) * Transform3D(Basis(), Vector3(0, 0.02, 0.02)), 0.1, 0x10161a, 0xc9c2ab)
	# narrow boxes between the consoles: telephone and warning lamps
	for s in [-1, 1]:
		_place(Transform3D(Basis(), Vector3(0, 0, s * 2.0)))
		k.soft(0.85, 1.02, 0.62, 7.25, 0, 0, 0x455156, 0.03)
		k.prism([Vector2(6.84, 1.0), Vector2(7.6, 1.0), Vector2(7.6, 1.2), Vector2(7.14, 1.2)], -0.31, 0.31, DARK)
		var f2 := panel(Vector3(6.985, 1.105, 0), 0.98)
		if s > 0: _keys(f2, 5, 3, 0.1, 0.085, [0xffa040, 0xff5040, 0xffa040, 0x4fd6c6])
		else:
			k.block(Vector3(0.1, 0.06, 0.2), Vector3(6.98, 1.15, -0.1), BLACK, Vector3(0, 0, 0.6))
			k.mat = 0.2
			k.block(Vector3(0.06, 0.05, 0.3), Vector3(6.96, 1.2, -0.1), RED, Vector3(0, 0, 0.6))
			for q in [-0.24, 0.04]: k.block(Vector3(0.09, 0.06, 0.07), Vector3(6.95, 1.17, q), RED, Vector3(0, 0, 0.6))
			k.cable(Vector3(6.94, 1.1, -0.2), Vector3(6.86, 0.7, 0.0), 0.12, 0.009, BLACK)
			k.mat = 0.5
			_keys(panel(Vector3(6.985, 1.105, 0.18), 0.98), 2, 3, 0.09, 0.085)
		for j in 6: k.box(0.012, 0.02, 0.4, 6.822, 0.3 + j * 0.06, 0, BLACK)
		k.bolts(Vector3(6.82, 0.9, -0.26), Vector3(6.82, 0.9, 0.26), 2, 0.03)
	# fans that keep the glass clear
	_place(Transform3D())
	for z in [-2.4, 2.4]:
		k.cyl(0.04, 0.05, 0.14, 7.85, SILL, z, DARK, 8)
		k.ring(Vector3(7.85, SILL + 0.24, z), Vector3(1, 0.1, 0), 0.1, 0.009, LIGHT, 16)
		for i in 3: k.block(Vector3(0.012, 0.17, 0.035), Vector3(7.85, SILL + 0.24, z), 0x59646a, Vector3(i * PI / 3, 0, 0))


func _switch(at: Vector3, up: int) -> void:
	k.box(0.05, 0.012, 0.05, at.x, at.y, at.z, BLACK)
	k.mat = 0.95
	k.rod(at, at + Vector3(0.03 if up else -0.03, 0.05, 0), 0.007, LIGHT, 5)
	k.mat = 0.5


func _stick(at: Vector3, color: int) -> void:
	k.soft(0.24, 0.05, 0.24, at.x, at.y, at.z, BLACK, 0.015)
	k.mat = 0.1
	k.rod(at + Vector3(0, 0.05, 0), at + Vector3(0, 0.1, 0), 0.06, 0x1c2124, 10, 0.03)
	k.rod(at + Vector3(0, 0.1, 0), at + Vector3(0.01, 0.17, 0), 0.02, LIGHT, 8)
	k.rod(at + Vector3(0.01, 0.16, 0), at + Vector3(0.035, 0.3, 0), 0.032, color, 8, 0.038)
	k.block(Vector3(0.05, 0.03, 0.07), at + Vector3(0.03, 0.31, 0), BLACK, Vector3(0, 0, -0.2))
	k.mat = 0.5
	k.block(Vector3(0.03, 0.035, 0.02), at + Vector3(0.065, 0.25, 0), RED)


func _map_table() -> void:
	_place(Transform3D())
	k.soft(1.7, 0.72, 2.6, 0, 0.08, 0, 0x4e5a5f, 0.04)
	k.box(1.55, 0.08, 2.45, 0, 0, 0, BLACK)
	for s in [-1, 1]:
		for i in 3: # drawers for charts
			k.box(0.02, 0.17, 1.0, s * 0.86, 0.14 + i * 0.2, -0.6, 0x647277)
			k.box(0.02, 0.17, 1.0, s * 0.86, 0.14 + i * 0.2, 0.6, 0x647277)
			for z in [-0.6, 0.6]: k.box(0.03, 0.025, 0.22, s * 0.88, 0.21 + i * 0.2, z, BRASS)
		for i in 2:
			k.box(0.62, 0.52, 0.02, -0.38 + i * 0.76, 0.16, s * 1.31, 0x647277)
			for j in 5: k.box(0.42, 0.018, 0.012, -0.38 + i * 0.76, 0.28 + j * 0.06, s * 1.322, BLACK)
	# a deep frame around the glass
	for s in [-1, 1]:
		k.soft(0.2, 0.13, 3.16, s * 1.06, 0.8, 0, DARK, 0.03)
		k.soft(1.94, 0.13, 0.2, 0, 0.8, s * 1.48, DARK, 0.03)
		k.box(0.02, 0.035, 3.1, s * 1.165, 0.83, 0, HOT)
		k.box(2.1, 0.035, 0.02, 0, 0.83, s * 1.585, HOT)
	k.box(2.0, 0.08, 2.9, 0, 0.8, 0, BLACK)
	screens.append({"id": "map", "xf": Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(0, 0.905, 0)), "w": 2.76, "h": 1.84, "px": Vector2i(1200, 800)})
	# rail
	k.mat = 0.95
	var y := 0.99
	var c := [Vector3(-1.24, y, -1.5), Vector3(-1.24, y, 1.5), Vector3(-1.08, y, 1.66), Vector3(1.08, y, 1.66), Vector3(1.24, y, 1.5), Vector3(1.24, y, -1.5), Vector3(1.08, y, -1.66), Vector3(-1.08, y, -1.66), Vector3(-1.24, y, -1.5)]
	k.line(c, 0.02, LIGHT, 8)
	for q in [Vector3(-1.24, y, -1.0), Vector3(-1.24, y, 1.0), Vector3(1.24, y, -1.0), Vector3(1.24, y, 1.0), Vector3(0.7, y, 1.66), Vector3(-0.7, y, 1.66), Vector3(0.7, y, -1.66), Vector3(-0.7, y, -1.66)]: k.rod(q, Vector3(q.x * 0.9, 0.85, q.z * (0.94 if absf(q.z) > 1.2 else 1.0)), 0.012, LIGHT, 6)
	k.mat = 0.5
	_outline("map", [[Vector2(2.82, 1.9), Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(0, 0.935, 0))]])
	# things on the frame: a mug, pencils, dividers, keys
	k.mat = 0.3
	k.cyl(0.043, 0.036, 0.1, 1.06, 0.93, -1.3, 0x7a8a80, 10)
	k.cyl(0.036, 0.036, 0.004, 1.06, 1.027, -1.3, 0x1d120b, 10)
	k.ring(Vector3(1.06, 0.98, -1.245), Vector3(1, 0, 0), 0.026, 0.007, 0x7a8a80, 8, 5)
	for i in 3: k.block(Vector3(0.012, 0.012, 0.18), Vector3(1.03 + i * 0.03, 0.937, 0.9 + i * 0.05), [HOT, 0x3e6b8a, RED][i], Vector3(0, 0.2 * i, 0))
	k.mat = 0.5
	for i in 6: _lamp(panel(Vector3(-1.07, 0.932, -0.45 + i * 0.18), PI / 2), [0x4fd6c6, 0xffa040, 0x4fd6c6, 0x74d060, 0xffa040, 0x4fd6c6][i], 1.0, 0.2, 0.05)
	_label("MAP TABLE", panel(Vector3(-1.07, 0.932, 0.95), PI / 2), 0.055)
	# two lamps with shades above the ends
	for s in [-1, 1]:
		k.mat = 0.1
		k.rod(Vector3(0, H, s * 1.75), Vector3(0, 2.62, s * 1.75), 0.01, BLACK, 5)
		k.mat = 0.6
		k.rod(Vector3(0, 2.42, s * 1.75), Vector3(0, 2.62, s * 1.75), 0.2, 0x8a4a1c, 14, 0.05)
		k.mat = 0.5
		glow.cyl(0.05, 0.13, 0.05, 0, 2.4, s * 1.75, 0xffd9a0, 12)


## A cabinet with a large upright screen at a side wall. Built as if the wall is at +x
func _cabinet(id: String, name: String, w: float, sw: float, sh: float, wide: int) -> void:
	k.soft(0.62, 0.74, w, -0.34, 0.08, 0, PANEL, 0.03)
	k.box(0.5, 0.08, w - 0.1, -0.32, 0, 0, BLACK)
	k.prism([Vector2(-0.86, 0.8), Vector2(0, 0.8), Vector2(0, 0.92), Vector2(-0.5, 0.92), Vector2(-0.86, 0.86)], -w / 2 - 0.04, w / 2 + 0.04, DARK)
	k.box(0.02, 0.045, w + 0.08, -0.865, 0.805, 0, HOT)
	var c := 0.98 + sh / 2 + 0.08
	k.box(0.34, sh + 0.3, sw + 0.3, -0.17, 0.92, 0, 0x4a565b)
	k.prism([Vector2(-0.52, c + sh / 2 + 0.1), Vector2(0, c + sh / 2 + 0.1), Vector2(0, c + sh / 2 + 0.17), Vector2(-0.56, c + sh / 2 + 0.14)], -sw / 2 - 0.2, sw / 2 + 0.2, DARK) # hood
	for s in [-1, 1]: k.prism([Vector2(-0.34, 0.92), Vector2(-0.42, 0.92), Vector2(-0.52, c + sh / 2 + 0.12), Vector2(-0.34, c + sh / 2 + 0.12)], s * (sw / 2 + 0.16) - 0.025, s * (sw / 2 + 0.16) + 0.025, DARK)
	var t := panel(Vector3(-0.36, c, 0), 0.0)
	_screen(id, t, sw, sh, wide)
	_outline(id, [[Vector2(sw + 0.13, sh + 0.13), t * Transform3D(Basis(), Vector3(0, 0, 0.045))], [Vector2(w + 0.1, 0.08), panel(Vector3(-0.89, 0.83, 0), 0)]])
	_label(name, panel(Vector3(-0.575, c + sh / 2 + 0.115, 0), 0), 0.11, 0x10161a, 0xc9c2ab)
	for i in 2:
		var z := (i - 0.5) * w * 0.48
		k.box(0.02, 0.52, w * 0.44, -0.655, 0.18, z, 0x647277)
		for j in 6: k.box(0.012, 0.018, w * 0.3, -0.668, 0.28 + j * 0.06, z, BLACK)


func _hangar() -> void:
	_place(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-4.4, 0, -Z)))
	_cabinet("hangar", "HANGAR", 2.9, 2.1, 1.18, 960)
	# key board, two rows of lamps, a printer with paper
	k.mat = 0.2
	k.block(Vector3(0.26, 0.03, 0.8), Vector3(-0.66, 0.925, -0.15), BLACK, Vector3(0, 0, 0.12))
	for i in 12:
		for j in 4: k.block(Vector3(0.044, 0.018, 0.05), Vector3(-0.75 + j * 0.058, 0.935 + j * 0.007, -0.5 + i * 0.063), 0x515e64 if (i * 7 + j) % 11 else HOT, Vector3(0, 0, 0.12))
	k.mat = 0.5
	_keys(panel(Vector3(-0.66, 0.925, 0.75), 1.45), 6, 3, 0.085, 0.085)
	k.soft(0.3, 0.16, 0.42, -0.6, 0.92, -1.08, 0x3a444a, 0.02)
	k.mat = 0.0
	k.block(Vector3(0.24, 0.004, 0.24), Vector3(-0.82, 0.99, -1.08), CREAM, Vector3(0, 0, 0.35))
	k.mat = 0.5
	# side board with toggles, and the model of a drone
	for s in [-1, 1]:
		k.box(0.12, 1.0, 0.34, -0.06, 1.2, s * 1.55, 0x3f4a4f)
		for i in 5: _lamp(panel(Vector3(-0.125, 1.35 + i * 0.17, s * 1.55 - 0.06), 0), [0x74d060, 0x74d060, 0xffa040, 0x74d060, 0xff5040][i], [1.0, 1.0, 0.5, 1.0, 0.0][i], 0.5, 0.05)
		for i in 5: k.box(0.03, 0.06, 0.03, -0.13, 1.32 + i * 0.17, s * 1.55 + 0.06, LIGHT)


func _engineering() -> void:
	_place(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-4.4, 0, Z)))
	_cabinet("engine", "ENGINEERING", 2.9, 1.9, 1.07, 960)
	# four power levers, dials, valves on pipes
	for i in 4:
		var z := -0.72 + i * 0.3
		k.box(0.3, 0.02, 0.06, -0.64, 0.92, z, BLACK)
		k.mat = 0.9
		k.rod(Vector3(-0.64, 0.92, z), Vector3(-0.72 + i * 0.05, 1.06, z), 0.011, LIGHT, 6)
		k.mat = 0.3
		k.block(Vector3(0.05, 0.05, 0.09), Vector3(-0.72 + i * 0.05, 1.07, z), HOT)
		k.mat = 0.5
	_keys(panel(Vector3(-0.66, 0.925, 0.85), 1.45), 5, 3, 0.085, 0.085, [0xffa040, 0xff5040, 0x74d060])
	for s in [-1, 1]:
		k.box(0.16, 1.15, 0.42, -0.08, 1.1, s * 1.42, 0x3f4a4f)
		for i in 3: _dial(panel(Vector3(-0.17, 1.33 + i * 0.32, s * 1.42), 0), 0.105, [0.62, 0.45, 0.7, 0.3, 0.55, 0.8][i + (3 if s > 0 else 0)])
	k.mat = 0.8
	for i in 4: # pipes from the floor to the roof
		var z := 1.86 + i * 0.17
		var col: int = [0x77848a, RED, 0x77848a, 0x8a7434][i]
		k.rod(Vector3(-0.14, 0, z), Vector3(-0.14, H, z), 0.05, col, 8)
		k.rod(Vector3(-0.14, 0.6 + i * 0.35, z), Vector3(-0.14, 0.72 + i * 0.35, z), 0.075, 0x59646a, 8)
		k.rod(Vector3(-0.14, 0.66 + i * 0.35, z), Vector3(-0.3, 0.66 + i * 0.35, z), 0.016, LIGHT, 6)
		k.ring(Vector3(-0.3, 0.66 + i * 0.35, z), Vector3(1, 0, 0), 0.085, 0.013, RED if i != 1 else BRASS, 12, 5)
		k.block(Vector3(0.012, 0.16, 0.014), Vector3(-0.3, 0.66 + i * 0.35, z), RED if i != 1 else BRASS)
	k.mat = 0.5
	_label("DANGER", panel(Vector3(-0.17, 2.36, -1.42), 0), 0.055, 0x10161a, 0xd8a62a)


## Low shelves below the side windows: the radio on the left, papers and tools on the right
func _side_shelves() -> void:
	for s in [-1, 1]:
		_place(Transform3D(Basis(Vector3.UP, -s * PI / 2), Vector3(1.6, 0, s * Z)))
		k.soft(0.5, 0.68, 5.6, -0.27, 0.06, 0, 0x4e5a5f, 0.03)
		k.box(0.42, 0.06, 5.5, -0.25, 0, 0, BLACK)
		k.box(0.6, 0.05, 5.7, -0.32, 0.74, 0, DARK)
		k.box(0.02, 0.04, 5.7, -0.625, 0.745, 0, HOT)
		for i in 6:
			k.box(0.02, 0.5, 0.84, -0.525, 0.14, -2.3 + i * 0.92, 0x647277)
			k.mat = 0.9
			k.box(0.03, 0.025, 0.2, -0.54, 0.54, -2.3 + i * 0.92, LIGHT)
			k.mat = 0.5
	# left: local z goes to the bow
	_place(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(1.6, 0, -Z)))
	k.soft(0.36, 0.42, 1.7, -0.25, 0.79, 0.1, 0x343e43, 0.02)
	var t := panel(Vector3(-0.437, 1.0, 0.1), 0)
	_screen("radio", t * Transform3D(Basis(), Vector3(-0.32, 0.0, 0.0)), 0.92, 0.32, 512, 0.03)
	for i in 3:
		k.mat = 0.8
		k.rod(Vector3(-0.43, 0.95, 0.42 + i * 0.16), Vector3(-0.47, 0.95, 0.42 + i * 0.16), 0.045 - i * 0.008, 0x1b2023, 12)
		k.mat = 0.5
	for i in 5: _lamp(t * Transform3D(Basis(), Vector3(0.32 + i * 0.09, 0.12, 0)), [0x74d060, 0xffa040, 0x74d060, 0xff5040, 0x4fd6c6][i], [1.0, 0.5, 1.0, 0.2, 0.7][i], 0.9, 0.035)
	k.mat = 0.1
	k.rod(Vector3(-0.42, 0.8, 1.15), Vector3(-0.42, 0.94, 1.12), 0.016, BLACK, 6) # microphone
	k.block(Vector3(0.05, 0.08, 0.05), Vector3(-0.42, 0.98, 1.11), 0x59646a, Vector3(0.2, 0, 0))
	k.cyl(0.05, 0.06, 0.015, -0.42, 0.79, 1.15, BLACK, 10)
	k.mat = 0.5
	_label("RADIO", panel(Vector3(-0.636, 0.765, 0.1), 0), 0.036)
	# right: log book, papers, field glasses, a small lamp
	_place(Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(1.6, 0, Z)))
	k.mat = 0.0
	k.block(Vector3(0.3, 0.012, 0.42), Vector3(-0.38, 0.8, 0.9), CREAM, Vector3(0, 0.15, 0))
	k.block(Vector3(0.28, 0.012, 0.4), Vector3(-0.36, 0.81, 0.82), 0xc6bc9c, Vector3(0, -0.12, 0))
	for s in [-1, 1]: k.block(Vector3(0.24, 0.02, 0.17), Vector3(-0.4, 0.8, 0.1 + s * 0.088), CREAM, Vector3(s * 0.06, 0, 0))
	k.block(Vector3(0.26, 0.012, 0.38), Vector3(-0.4, 0.796, 0.1), 0x26394a)
	k.rod(Vector3(-0.4, 0.835, -0.62), Vector3(-0.22, 0.835, -0.62), 0.04, BLACK, 10, 0.03)
	k.rod(Vector3(-0.4, 0.835, -0.51), Vector3(-0.22, 0.835, -0.51), 0.04, BLACK, 10, 0.03)
	k.block(Vector3(0.08, 0.03, 0.08), Vector3(-0.3, 0.84, -0.565), 0x2c3236)
	k.mat = 0.6
	k.cyl(0.08, 0.09, 0.02, -0.2, 0.79, 1.55, 0x33483f, 12)
	k.line([Vector3(-0.2, 0.8, 1.55), Vector3(-0.17, 1.02, 1.55), Vector3(-0.32, 1.16, 1.5)], 0.01, LIGHT)
	k.rod(Vector3(-0.31, 1.16, 1.5), Vector3(-0.37, 1.07, 1.47), 0.03, 0x33483f, 10, 0.08)
	k.mat = 0.5
	glow.rod(Vector3(-0.365, 1.078, 1.472), Vector3(-0.372, 1.066, 1.468), 0.05, 0xffd9a0, 10, 0.055)


func _back_wall() -> void:
	_place(Transform3D(Basis(Vector3.UP, PI), Vector3(-X, 0, 0))) # the wall is at +x, right is -z
	# island board, z from -2.75 to 0.35 in the room
	k.soft(0.1, 1.78, 3.3, -0.05, 0.86, 1.3, 0x3a454a, 0.03)
	_screen("board", panel(Vector3(-0.11, 1.75, 1.3), 0), 3.0, 1.5, 1024)
	_label("ISLANDS", panel(Vector3(-0.13, 2.6, 1.3), 0), 0.11, 0x10161a, 0xc9c2ab)
	k.box(0.42, 0.42, 2.9, -0.25, 0, 1.3, 0x3f4a4f) # bench
	k.mat = 0.05
	k.soft(0.46, 0.09, 3.0, -0.26, 0.42, 1.3, LEATHER, 0.03)
	k.mat = 0.5
	# lockers
	for i in 2:
		k.soft(0.5, 2.1, 0.66, -0.27, 0.03, 3.75 + i * 0.68, 0x55625f if i else 0x4c5a58, 0.02)
		for j in 4: k.box(0.012, 0.018, 0.34, -0.525, 1.7 + j * 0.05, 3.75 + i * 0.68, BLACK)
		k.box(0.03, 0.14, 0.03, -0.53, 1.05, 3.55 + i * 0.68, LIGHT)
	_label("FLARES", panel(Vector3(-0.53, 1.5, 3.75), 0), 0.06, CREAM, 0x7a2018)
	_label("RAFTS", panel(Vector3(-0.53, 1.5, 4.43), 0), 0.06, CREAM, 0x7a2018)
	# door at z = +3.6 in the room (local z = -3.6)
	var z := -3.6
	k.prism([Vector2(-0.1, 0), Vector2(0, 0), Vector2(0, 2.4), Vector2(-0.1, 2.4)], z - 0.66, z + 0.66, 0x647277)
	for s in [-1, 1]: k.soft(0.24, 2.6, 0.14, -0.1, 0, z + s * 0.76, DARK, 0.03)
	k.soft(0.24, 0.16, 1.66, -0.1, 2.44, z, DARK, 0.03)
	k.box(0.3, 0.12, 1.4, -0.13, 0, z, DARK)
	k.mat = 0.95
	k.ring(Vector3(-0.24, 1.15, z), Vector3(1, 0, 0), 0.23, 0.02, LIGHT, 18)
	for i in 3: k.block(Vector3(0.02, 0.46, 0.022), Vector3(-0.24, 1.15, z), LIGHT, Vector3(i * PI / 3, 0, 0))
	k.rod(Vector3(-0.08, 1.15, z), Vector3(-0.26, 1.15, z), 0.05, LIGHT)
	for q in [Vector2(0.35, 1.9), Vector2(-0.35, 1.9), Vector2(0.35, 0.45), Vector2(-0.35, 0.45)]: k.rod(Vector3(-0.13, 1.15 + (q.y - 1.15) * 0.25, z + q.x * 0.3), Vector3(-0.13, q.y, z + q.x * 1.5), 0.016, LIGHT, 6)
	for y in [0.5, 1.9]: k.rod(Vector3(-0.16, y, z + 0.67), Vector3(-0.16, y + 0.2, z + 0.67), 0.035, LIGHT, 8)
	k.mat = 0.5
	k.rod(Vector3(-0.09, 1.95, z), Vector3(-0.13, 1.95, z), 0.17, DARK, 18)
	glow.rod(Vector3(-0.12, 1.95, z), Vector3(-0.134, 1.95, z), 0.12, 0x9c7038, 18)
	for i in 9: k.box(0.14, 0.006, 0.6, -0.42 - 0.0, 0, z - 0.6 + i * 0.15, BLACK if i % 2 else 0x9c7a22, 0.6)
	# fire: extinguisher, hose, axe
	k.mat = 0.6
	k.cyl(0.085, 0.085, 0.48, -0.16, 0.5, z + 1.15, RED, 12)
	k.cyl(0.03, 0.06, 0.08, -0.16, 0.98, z + 1.15, BLACK, 8)
	k.cable(Vector3(-0.2, 1.02, z + 1.15), Vector3(-0.24, 0.6, z + 1.05), 0.1, 0.012, BLACK)
	k.soft(0.12, 0.6, 0.55, -0.06, 1.3, z + 1.17, RED, 0.02)
	k.ring(Vector3(-0.13, 1.6, z + 1.17), Vector3(1, 0, 0), 0.17, 0.035, CREAM, 16)
	k.mat = 0.5
	_label("FIRE", panel(Vector3(-0.14, 1.99, z + 1.17), 0), 0.07, CREAM, 0x7a2018)
	# life ring and clip boards on the solid walls
	for s in [-1, 1]:
		_place(Transform3D(Basis(Vector3.UP, -s * PI / 2), Vector3(-6.75, 0, s * Z)))
		if s > 0:
			k.mat = 0.2
			k.ring(Vector3(-0.08, 1.75, 0), Vector3(1, 0, 0), 0.27, 0.065, HOT, 16, 6, [HOT, HOT, HOT, 0xd8d8d0])
			k.mat = 0.5
		else:
			k.box(0.04, 0.8, 1.0, -0.03, 1.35, 0, 0x6b543a)
			k.mat = 0.0
			for q in [[-0.3, 1.5, CREAM], [0.02, 1.42, 0xcfe0e6], [0.3, 1.55, 0xd9cfa0], [-0.05, 1.8, CREAM], [0.32, 1.86, 0xe0b48a]]:
				k.block(Vector3(0.006, 0.28, 0.2), Vector3(-0.056, q[1] + 0.05, q[0]), q[2], Vector3(q[0] * 0.2, 0, 0))
				k.block(Vector3(0.02, 0.02, 0.02), Vector3(-0.065, q[1] + 0.17, q[0]), RED)
			k.mat = 0.5


func _chair() -> void:
	_place(Transform3D(Basis(), Vector3(3.15, 0, -2.45)))
	k.mat = 0.8
	k.cyl(0.32, 0.36, 0.06, 0, 0, 0, 0x4a555a, 16)
	k.cyl(0.07, 0.09, 0.5, 0, 0.05, 0, LIGHT, 12)
	k.mat = 0.1
	k.soft(0.62, 0.15, 0.62, 0, 0.55, 0, LEATHER, 0.05)
	k.xf = side * Transform3D(Basis(Vector3(0, 0, 1), 0.14), Vector3(-0.3, 0.7, 0))
	k.soft(0.13, 0.78, 0.6, 0, 0, 0, LEATHER, 0.05)
	for i in 3: k.box(0.012, 0.02, 0.5, 0.068, 0.18 + i * 0.2, 0, 0x2f1c14)
	k.soft(0.11, 0.2, 0.36, 0, 0.82, 0, 0x5a3a2c, 0.04)
	k.xf = side
	k.mat = 0.5
	for s in [-1, 1]:
		k.soft(0.5, 0.06, 0.11, 0.05, 0.86, s * 0.38, BLACK, 0.02)
		k.box(0.05, 0.28, 0.05, -0.05, 0.6, s * 0.38, LIGHT)
	k.block(Vector3(0.16, 0.04, 0.09), Vector3(0.24, 0.94, 0.38), DARK, Vector3(0, 0, 0.3))
	for i in 2: _lamp(panel(Vector3(0.2 + i * 0.06, 0.952 + i * 0.02, 0.38), PI / 2 - 0.3), [0x4fd6c6, 0xffa040][i], 1.0, 0.2, 0.035)
	k.mat = 0.9
	k.rod(Vector3(0.36, 0.2, -0.22), Vector3(0.36, 0.2, 0.22), 0.02, LIGHT)
	for s in [-0.18, 0.18]: k.rod(Vector3(0.36, 0.2, s), Vector3(0.05, 0.28, s * 0.4), 0.014, LIGHT, 5)
	k.mat = 0.5


## Walks on both sides of the room, with rails and search lights. They are seen through the side windows
func _outside() -> void:
	_place(Transform3D())
	for s in [-1, 1]:
		k.box(9.6, 0.12, 1.7, 3.2, -0.35, s * 7.15, 0x39444a)
		k.mat = 0.8
		for i in 8: k.rod(Vector3(-1.4 + i * 1.33, -0.25, s * 7.9), Vector3(-1.4 + i * 1.33, 0.78, s * 7.9), 0.022, LIGHT, 6)
		for y in [0.25, 0.78]: k.rod(Vector3(-1.5, y, s * 7.9), Vector3(8.0, y, s * 7.9), 0.022, LIGHT, 6)
		k.rod(Vector3(8.0, y_at(0), s * 7.9), Vector3(8.0, y_at(0), s * 6.4), 0.022, LIGHT, 6)
		k.cyl(0.05, 0.08, 1.0, 6.6, -0.25, s * 7.6, DARK, 8)
		k.rod(Vector3(6.4, 0.95, s * 7.6), Vector3(6.85, 1.0, s * 7.6), 0.2, 0x7b888d, 14, 0.25)
		k.mat = 0.5
	# foredeck of the bridge: a strip with two aerials
	for z in [-5.2, 5.2]:
		k.rod(Vector3(8.75, 0.3, z), Vector3(9.0, 4.6, z), 0.022, 0x2a3136, 6, 0.008)
	for z in [-4.8, -2.4, 0.0, 2.4, 4.8]: k.box(0.14, 0.09, 0.14, 8.27, SILL - 0.05, z, DARK)


func y_at(_i: int) -> float: return 0.78
