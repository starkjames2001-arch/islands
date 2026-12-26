class_name Nav
extends RefCounted
## Finds a way for ships around the islands, on a grid of water cells.

const CELL := 12.0

var width := ceili(Rules.MAP_W / CELL)
var height := ceili(Rules.MAP_H / CELL)
var _blocked := PackedByteArray()
var _grid := AStarGrid2D.new()

static var _known := {}


## The islands never change, so all wars share the same grids.
static func for_margin(islands: Array[Island], margin: float) -> Nav:
	if not _known.has(margin):
		_known[margin] = Nav.new(islands, margin)
	return _known[margin]


func _init(islands: Array[Island], margin: float) -> void:
	_blocked.resize(width * height)
	_grid.region = Rect2i(0, 0, width, height)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_grid.update()
	for island in islands:
		_block(island, margin)


func _block(island: Island, margin: float) -> void:
	var far := island.reach + margin + CELL
	var low := cell(island.x - far, island.z - far)
	var high := cell(island.x + far, island.z + far)
	for j in range(low.y, high.y + 1):
		for i in range(low.x, high.x + 1):
			if island.depth((i + 0.5) * CELL, (j + 0.5) * CELL) > -margin:
				_blocked[j * width + i] = 1
				_grid.set_point_solid(Vector2i(i, j))


func cell(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(floori(x / CELL), 0, width - 1), clampi(floori(z / CELL), 0, height - 1))


func middle(at: Vector2i) -> Vector2:
	return Vector2((at.x + 0.5) * CELL, (at.y + 0.5) * CELL)


func is_free(i: int, j: int) -> bool:
	return i >= 0 and j >= 0 and i < width and j < height and _blocked[j * width + i] == 0


func is_water(x: float, z: float) -> bool:
	var at := cell(x, z)
	return _blocked[at.y * width + at.x] == 0


func nearest_free(x: float, z: float) -> Vector2i:
	var from := cell(x, z)
	if is_free(from.x, from.y):
		return from
	for ring in range(1, 24):
		var found := from
		var best := INF
		for j in range(from.y - ring, from.y + ring + 1):
			for i in range(from.x - ring, from.x + ring + 1):
				if maxi(absi(i - from.x), absi(j - from.y)) != ring or not is_free(i, j):
					continue
				var gap := Rules.dist((i + 0.5) * CELL, (j + 0.5) * CELL, x, z)
				if gap < best:
					best = gap
					found = Vector2i(i, j)
		if best < INF:
			return found
	return from


## This point if it is in the water, or the middle of the nearest water cell.
func water_point(x: float, z: float) -> Vector2:
	if is_water(x, z):
		return Vector2(x, z)
	return middle(nearest_free(x, z))


## Is there only water on the straight line?
func is_clear(ax: float, az: float, bx: float, bz: float) -> bool:
	var steps := ceili(Rules.dist(ax, az, bx, bz) / 4.0)
	var full := float(maxi(steps, 1))
	var dx := bx - ax
	var dz := bz - az
	for k in steps + 1:
		var i := clampi(floori((ax + dx * k / full) / CELL), 0, width - 1)
		var j := clampi(floori((az + dz * k / full) / CELL), 0, height - 1)
		if _blocked[j * width + i] != 0:
			return false
	return true


## The corners of the way from a to b. The last one is b, or the nearest water.
func path(ax: float, az: float, bx: float, bz: float) -> PackedVector2Array:
	var to := nearest_free(bx, bz)
	var goal := Vector2(bx, bz) if is_water(bx, bz) else middle(to)
	if is_clear(ax, az, goal.x, goal.y):
		return PackedVector2Array([goal])
	var from := nearest_free(ax, az)
	var points := PackedVector2Array([Vector2(ax, az)])
	for at in _cells(from, to):
		points.append(middle(at))
	points.append(goal)
	return _corners(points)


## The cells after `from`, up to `to`. Only `to` when there is no way.
func _cells(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var cells := _grid.get_id_path(from, to)
	if cells.is_empty():
		return [to]
	cells.remove_at(0)
	return cells


func _corners(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var last := points.size() - 1
	var i := 0
	while i < last:
		var j := last
		while j > i + 1 and not is_clear(points[i].x, points[i].y, points[j].x, points[j].y):
			j -= 1
		out.append(points[j])
		i = j
	return out
