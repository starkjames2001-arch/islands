class_name Landmarks
extends Node3D
## The special things of one island: the lighthouse, the steelworks, the huts. Not the buildings of the war (Models).
## LandmarksWest and LandmarksEast draw them, one function for each island. This class holds the parts and moves them.

const WEST := ["cinder", "saltmarsh", "foundry", "harrow", "tern", "maren"]

var isle: IslandMesh
var movers: Array[Callable] = [] ## each one gets (time in seconds, dt, night 0 to 1) in each picture near the camera
var lamps: Array = [] ## rows for World._lamp_mesh: [place in the world, colour, size, always, blink, only at night]. See World.setup
var hearths: Array[Vector3] = [] ## the same for a little smoke, from the chimneys of houses
var vents: Array = [] ## places where smoke, fire or steam comes out: [place in the world, "smoke", "fire" or "steam", size]
var time := 0.0


static func make(m: IslandMesh) -> Landmarks:
	var l := Landmarks.new()
	l.isle = m
	l.position = Vector3(m.cx, 0, m.cz)
	if m.id in WEST:
		LandmarksWest.build(l, m.id)
	else:
		LandmarksEast.build(l, m.id)
	return l


## A place on the ground from [angle from the dock, part of the way to the coast], measured from the middle of the island.
func spot(a: float, part: float) -> Vector3:
	var p := Land.spot(isle.coast, [a, part])
	return on_ground(p)


func on_ground(p: Vector2) -> Vector3:
	return Vector3(p.x, isle.height(isle.cx + p.x, isle.cz + p.y), p.y)


## A level place for a building of 2 hx by 2 hz metres that looks along th. Its floor is at the highest corner,
## and a stone base goes down to the lowest one.
func foot(k: Kit, p: Vector2, th: float, hx: float, hz: float, stone := 0x77756c, circle := false) -> Transform3D:
	var top := -INF
	var low := INF
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 0.0, 1.0]:
			var y := on_ground(p + Vector2(x * hx, z * hz).rotated(th)).y
			top = maxf(top, y)
			low = minf(low, y)
	var m := Transform3D(Basis(Vector3.UP, -th), Vector3(p.x, top + 0.15, p.y))
	k.xf = m
	if circle:
		k.cyl(hx + 0.6, hx + 1.4, top - low + 1.2, 0, low - top - 1.15, 0, stone, 12)
	else:
		k.box(hx * 2.0 + 0.4, top - low + 1.2, hz * 2.0 + 0.4, 0, low - top - 1.15, 0, stone)
	return m


## A place given in metres: angle from the dock, metres from the middle.
func metres(a: float, far: float) -> Vector3:
	return on_ground(Vector2.from_angle(isle.dock + a) * far)


## Height of the ground, measured from the middle of the island.
func ground(x: float, z: float) -> float:
	return maxf(isle.height(isle.cx + x, isle.cz + z), IslandHeight.SEA - 4.0)


## The frame of a building of w x d metres on the ground. +x looks away from the middle of the island, plus turn.
## It stands on its highest corner. k gets a foundation down to the lowest one. sink: metres under the ground.
func seat(k: Kit, a: float, far: float, turn: float, w: float, d: float, color: int, sink := 0.2) -> Transform3D:
	var p := Vector2.from_angle(isle.dock + a) * far
	var m := Transform3D(Basis(Vector3.UP, -(isle.dock + a + turn)), Vector3(p.x, 0, p.y))
	var top := -INF
	var low := INF
	for x: float in [-0.5, 0.0, 0.5]:
		for z: float in [-0.5, 0.0, 0.5]:
			var q := m * Vector3(x * w, 0, z * d)
			var y := ground(q.x, q.z)
			top = maxf(top, y)
			low = minf(low, y)
	m.origin.y = top - sink
	k.xf = m
	if color >= 0:
		k.box(w, top - low + 0.8, d, 0, low - top - 0.6 + sink, 0, color)
	return m


func vent(at: Vector3, kind: String, size := 1.0) -> void:
	vents.append([position + at, kind, size])


## A cone of light along +x. Turn the node; strength() sets how bright it is.
func light_beam(at: Vector3, long: float, wide: float, color: Color, parent: Node3D = self) -> MeshInstance3D:
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	const N := 14
	for shell in 3: # three cones inside each other make a soft edge
		var r: float = wide * [1.0, 0.7, 0.4][shell]
		for i in N:
			var a := i * TAU / N
			var b := (i + 1) * TAU / N
			var p := Vector3(0, cos(a), sin(a))
			var q := Vector3(0, cos(b), sin(b))
			for v: Vector3 in [p * 0.5, Vector3(long, 0, 0) + p * r, Vector3(long, 0, 0) + q * r, p * 0.5, Vector3(long, 0, 0) + q * r, q * 0.5]:
				pos.append(v)
				var f := 1.0 - v.x / long
				col.append(Color(color.r * f, color.g * f, color.b * f) * 0.3)
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = pos
	ar[Mesh.ARRAY_COLOR] = col
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.disable_fog = true
	var o := MeshInstance3D.new()
	o.mesh = mesh
	o.material_override = mat
	o.position = at
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.visible = false
	parent.add_child(o)
	return o


static func strength(beam: MeshInstance3D, k: float) -> void:
	beam.visible = k > 0.02
	(beam.material_override as StandardMaterial3D).albedo_color = Color(k, k, k)


## Shows a kit as one mesh. at: measured from the middle of the island.
func part(k: Kit, at := Transform3D(), parent: Node3D = self) -> MeshInstance3D:
	var o := MeshInstance3D.new()
	o.mesh = k.mesh()
	o.material_override = Models.material()
	o.transform = at
	parent.add_child(o)
	return o


func lamp(at: Vector3, color: int, size := 1.4, blink := 0.0) -> void:
	lamps.append([position + at, color, size, 0.05, 0, blink])


func sync(dt: float, night: float, eye: Vector3) -> void:
	time += dt
	if eye.distance_squared_to(position) > 1.4e6:
		return
	for f in movers:
		f.call(time, dt, night)
