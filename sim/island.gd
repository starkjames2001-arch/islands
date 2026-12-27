class_name Island
extends RefCounted
## One island. The coast comes from Land.

var id := ""
var name := ""
var x := 0.0
var z := 0.0
var r := 0.0
var res := "" ## steel, fuel or men
var look := ""
var dock := 0.0 ## the direction of the dock
var dock_at := Vector2.ZERO ## the place in the water where the supply boat loads
var level := 1 ## strength at the start, 1 to 3
var prize := {} ## empty, or a row of Rules.PRIZES

var owner := -1 ## -1 = nobody
var known = null ## null = the player has not seen it, or the owner that the player saw last
var seen_t := -999.0
var taken := -999.0 ## when this owner took it
var cap := 0.0 ## 0 to 1 while somebody takes it
var cap_side := -1
var contest := false ## tanks are here, but gun towers still stop them
var stock := 0.0 ## goods at the dock
var folk := 0.0 ## people from the houses, who wait at the dock for the boat
var boat := 0 ## id of the supply boat of this island, or 0
var boat_t := 0.0 ## while there is no boat: seconds until the next one is ready
var job := "supply" ## supply, hold or port. See IsleRoles
var job_t := 0.0 ## seconds until a change of the job is done
var job_was := "" ## the job before this change, for IsleRoles.undo
var known_job := "" ## the job that the player saw last. "" = none
var silent: Array[int] = [] ## ids of the guns above the limit of the job
var lost_t := -999.0 ## when the enemy sank its boat
var pads: Array[Dictionary] = [] ## places for buildings: x, z, b (id of the building that covers it, or 0)
var solid: Array[Dictionary] = [] ## things that tanks drive around: x, z, r, a. The first one is the command building. hill: a steep mountain, not a house
var buildings: Array[Ent] = []
var visited: Array[float] = [0.0, 0.0] ## when the patrol of each side was here

## A point that is further away than this is in the water.
var reach := 0.0


func shore(angle: float) -> float:
	return Rules.shore(x, z, r, angle)


## More than 0: the point is on land. The value is the distance to the coast.
func depth(at_x: float, at_z: float) -> float:
	return Rules.land_depth(x, z, r, at_x, at_z)


func dist_xz(to_x: float, to_z: float) -> float:
	return Rules.dist(x, z, to_x, to_z)


func dist_to(e: Ent) -> float:
	return Rules.dist(x, z, e.x, e.z)


## The point on this side of the island, `out` metres from the coast. Less than 0 is on land.
func coast_point(from_x: float, from_z: float, out: float) -> Vector2:
	var angle := atan2(from_z - z, from_x - x)
	var far := shore(angle) + out
	return Vector2(x + cos(angle) * far, z + sin(angle) * far)
