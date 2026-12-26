class_name Landmarks
extends Node3D
## The special things of one island: the lighthouse, the steelworks, the huts. Not the buildings of the war (Models).
## LandmarksWest and LandmarksEast draw them, one function for each island. This class holds the parts and moves them.

const WEST := ["cinder", "saltmarsh", "foundry", "harrow", "tern", "maren"]

var isle: IslandMesh
var movers: Array[Callable] = [] ## each one gets (time in seconds, dt, night 0 to 1) in each picture near the camera
var lamps: Array = [] ## rows for World._lamp_mesh: [place in the world, colour, size, always, blink, only at night]. See World.setup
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
