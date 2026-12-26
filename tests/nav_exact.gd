class_name NavExact
extends Nav
## The search of the browser version, line by line. It is slow. It is only for tests/trace.gd:
## two ways can have the same length, and Nav sometimes picks the other one.


static func make(islands: Array[Island], margin: float) -> NavExact:
	return NavExact.new(islands, margin)


func _cells(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var cost := PackedFloat32Array()
	cost.resize(width * height)
	cost.fill(1e9)
	var before := PackedInt32Array()
	before.resize(width * height)
	before.fill(-1)
	var done := PackedByteArray()
	done.resize(width * height)
	var start := from.y * width + from.x
	var goal := to.y * width + to.x
	var heap: Array = [[0.0, start]]
	cost[start] = 0.0
	while not heap.is_empty():
		var n: int = _pop(heap)[1]
		if n == goal:
			break
		if done[n] != 0:
			continue
		done[n] = 1
		var i := n % width
		var j := n / width
		for dj in range(-1, 2):
			for di in range(-1, 2):
				if di == 0 and dj == 0:
					continue
				if not is_free(i + di, j + dj) or not is_free(i + di, j) or not is_free(i, j + dj):
					continue
				var m := (j + dj) * width + i + di
				var c := cost[n] + sqrt(di * di + dj * dj)
				if c < cost[m] - 1e-6:
					cost[m] = c
					before[m] = n
					_push(heap, [c + Rules.dist(m % width, m / width, to.x, to.y), m])
	var out: Array[Vector2i] = []
	var n := goal
	while n != -1 and n != start:
		out.push_front(Vector2i(n % width, n / width))
		n = before[n]
	return out


static func _push(heap: Array, e: Array) -> void:
	heap.append(e)
	var i := heap.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if heap[p][0] <= heap[i][0]:
			break
		var other: Array = heap[p]
		heap[p] = heap[i]
		heap[i] = other
		i = p


static func _pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var i := 0
	while true:
		var l := 2 * i + 1
		if l >= heap.size():
			break
		if l + 1 < heap.size() and heap[l + 1][0] < heap[l][0]:
			l += 1
		if heap[i][0] <= heap[l][0]:
			break
		var other: Array = heap[l]
		heap[l] = heap[i]
		heap[i] = other
		i = l
	return top
