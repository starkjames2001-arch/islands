class_name IsleLife
extends Node3D
## What lives and what breaks on the islands: birds, fires, burnt and fallen trees, craters.
## It only draws. It reads the Sim, and it does not change the war.

var w: World


func setup(world: World) -> void:
	w = world


func sync(_dt: float, _eye: Vector3) -> void:
	pass


## An explosion at this place. size: as in World._boom (1 = a tank shell, 4 = a missile)
func blast(_at: Vector3, _size: float) -> void:
	pass
