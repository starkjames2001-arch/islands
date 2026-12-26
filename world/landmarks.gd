class_name Landmarks
extends Node3D
## The special things of one island: the lighthouse, the steelworks, the huts. Not the buildings of the war (Models).
## LandmarksWest and LandmarksEast draw them, one function for each island. This class holds the parts and moves them.

const WEST := ["cinder", "saltmarsh", "foundry", "harrow", "tern", "maren"]

var isle: IslandMesh
var movers: Array[Callable] = [] ## each one gets (time in seconds, dt, night 0 to 1) in each picture near the camera
var lamps: Array = [] ## rows for World._lamp_mesh: [place in the world, colour, size, always, blink, only at night]. See World.setup
var vents: Array[Vector3] = [] ## places in the world where much smoke or steam comes out: volcano, chimneys. World makes the smoke
var hearths: Array[Vector3] = [] ## the same for a little smoke, from the chimneys of houses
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
