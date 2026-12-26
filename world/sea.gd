class_name Sea
extends MeshInstance3D
## The water: a round net of triangles that goes with the camera, and the white water of the ships.

const Y := -0.6

var mat := ShaderMaterial.new()
var swell := 1.0
var time := 0.0
var wake := MeshInstance3D.new()
var wmat := ShaderMaterial.new()
var _trails := {} ## id -> Array of [x, z, ax, az, born, width]
var _hulls := {}
var _t := 0.0


## Height of the waves above the sea level. The same numbers as in waves.gdshaderinc
func wave(x: float, z: float) -> float:
	return (sin(x * 0.052 + z * 0.046 + time * 0.75) * 0.34 + sin(x * -0.061 + z * 0.112 + time * 1.05) * 0.25
		+ sin(x * 0.21 + z * 0.09 + time * 1.5) * 0.15 + sin(x * -0.17 + z * 0.33 - time * 1.9) * 0.09) * swell


func setup(isles: Array, noise: Texture2D) -> void:
	mat.shader = load("res://world/sea.gdshader")
	wmat.shader = load("res://world/wake.gdshader")
	wmat.render_priority = 1
	mesh = _net()
	material_override = mat
	position.y = Y
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-9000, -200, -9000), Vector3(18000, 400, 18000))
	wake.position.y = Y
	wake.material_override = wmat
	wake.cast_shadow = SHADOW_CASTING_SETTING_OFF
	wake.custom_aabb = custom_aabb
	if wake.get_parent() == null: # a new war uses the same sea
		get_parent().add_child(wake)
	mat.set_shader_parameter("noise", noise)
	# picture of the distance to the coast: 4 m for each point, 0 to 80 m
	var w := 700
	var h := 500
	var b := PackedByteArray()
	b.resize(w * h)
	b.fill(255)
	for q: IslandMesh in isles:
		var e := q.r * 1.2 + 80.0
		for j in range(maxi(0, int((q.cz - e + 200) / 4)), mini(h, int((q.cz + e + 200) / 4))):
			for i in range(maxi(0, int((q.cx - e + 200) / 4)), mini(w, int((q.cx + e + 200) / 4))):
				var d := -Rules.land_depth(q.cx, q.cz, q.r, i * 4.0 - 198.0, j * 4.0 - 198.0)
				if d < 0.0 and q.height(i * 4.0 - 198.0, j * 4.0 - 198.0) < Y: # a lake or a marsh: no waves break there
					d = 9.0
				b[j * w + i] = mini(b[j * w + i], int(clampf(d / 80.0, 0, 1) * 255))
	mat.set_shader_parameter("coast", ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_R8, b)))


static func _net() -> ArrayMesh:
	var rs := [0.0]
	while rs[-1] < 9000.0:
		rs.append(rs[-1] + maxf(3.0, rs[-1] * 0.075))
	const N := 96
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	for i in rs.size():
		for k in N:
			var a := (k + 0.5 * (i % 2)) / N * TAU
			v.append(Vector3(cos(a) * rs[i], 0, sin(a) * rs[i]))
	for i in rs.size() - 1:
		for k in N:
			var j := (k + 1) % N
			var u := i * N
			var w := u + N
			if i % 2 == 0:
				ix.append_array([u + k, w + k, u + j, u + j, w + k, w + j])
			else:
				ix.append_array([u + k, w + k, w + j, u + k, w + j, u + j])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = ix
	var g := ArrayMesh.new()
	g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return g


func frame(cam: Vector3) -> void:
	position = Vector3(cam.x, Y, cam.z)
	for m: ShaderMaterial in [mat, wmat]:
		m.set_shader_parameter("time", time)
		m.set_shader_parameter("swell", swell)


func forget(id: int) -> void:
	_trails.erase(id)


## White water along a hull, wider when the ship is fast. L, W: half length and half width.
func hull(L: float, W: float) -> MeshInstance3D:
	var key := Vector2(L, W)
	if not _hulls.has(key):
		var big := L > 20.0
		var P := PackedVector3Array()
		var C := PackedColorArray()
		var U := PackedVector2Array()
		var ix := PackedInt32Array()
		var rows := [[1.03, 0.05], [0.9, 0.34], [0.68, 0.8], [0.3, 0.98], [-0.2, 1.0], [-0.7, 1.0], [-0.97, 0.85]]
		for i in rows.size():
			var r: Array = rows[i]
			var o: float = W * r[1]
			for q: float in [-1.0, 1.0]:
				for e in 2:
					P.append(Vector3(L * r[0], 0, q * (o - 0.5 if e == 0 else o + (2.2 if big else 0.9))))
					C.append(Color(1, 1, 1, 0.28 if e == 0 else 0.0))
					U.append(Vector2(0, 0.65 if i < 4 else 0.45) if e == 0 else Vector2(q * (1.0 + i * 0.75) * (2.2 if big else 0.7), 0))
			if i:
				for q in 2:
					var u := (i - 1) * 4 + q * 2
					ix.append_array([u, u + 1, u + 4, u + 1, u + 5, u + 4])
		var ar := []
		ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX] = P
		ar[Mesh.ARRAY_COLOR] = C
		ar[Mesh.ARRAY_TEX_UV] = U
		ar[Mesh.ARRAY_INDEX] = ix
		var g := ArrayMesh.new()
		g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
		_hulls[key] = g
	var m := MeshInstance3D.new()
	m.mesh = _hulls[key]
	m.material_override = wmat
	m.cast_shadow = SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 6.0
	return m


## ships: Array of [id, x, z, a, speed, half length, half width]. Makes one mesh for the trails of all ships.
func wakes(ships: Array, dt: float) -> void:
	_t += dt
	if _t < 0.1 and dt > 0:
		return
	_t = 0.0
	var P := PackedVector3Array()
	var C := PackedColorArray()
	var ix := PackedInt32Array()
	var live := {}
	for s: Array in ships:
		var id: int = s[0]
		live[id] = true
		var x: float = s[1]
		var z: float = s[2]
		var a: float = s[3]
		var v: float = s[4]
		var L: float = s[5]
		var W: float = s[6]
		var big := L > 20.0
		var c := cos(a)
		var n := sin(a)
		var fast := clampf(v / 14.0, 0, 1)
		var away := Vector2(x - position.x, z - position.z).length()
		if away > (3500.0 if big else 1100.0):
			live.erase(id)
			continue
		# the trail behind the ship
		var life := 22.0 if big else 7.0
		var tr: Array = _trails.get_or_add(id, [])
		var sx := x - c * L * 0.94
		var sz := z - n * L * 0.94
		if v > 0.8 and (tr.is_empty() or Vector2(tr[-1][0] - sx, tr[-1][1] - sz).length() > (7.0 if big else 3.5)):
			tr.append([sx, sz, -n, c, time, fast])
		while tr.size() and time - tr[0][4] > life:
			tr.remove_at(0)
		var m := tr.size()
		if m > 1 or (m == 1 and v > 0.8):
			var base := P.size()
			for i in m + 1:
				var q: Array = tr[i] if i < m else [sx, sz, -n, c, time, fast]
				var age := clampf((time - q[4]) / life, 0, 1)
				var w := W * (0.7 + age * (2.4 if big else 3.0))
				var al: float = (1.0 - age) * q[5]
				for k in 5: # edge, line, middle, line, edge
					var o: float = [-1.0, -0.72, 0.0, 0.72, 1.0][k]
					P.append(Vector3(q[0] + q[2] * w * o, 0, q[1] + q[3] * w * o))
					C.append(Color(1, 1, 1, al * [0.0, 0.62, 0.6 * (1.0 - age), 0.62, 0.0][k]))
			for i in m:
				for k in 4:
					var u := base + i * 5 + k
					ix.append_array([u, u + 1, u + 5, u + 1, u + 6, u + 5])
	for id: int in _trails.keys():
		if not live.has(id):
			_trails.erase(id)
	var g := wake.mesh as ArrayMesh
	if not g:
		g = ArrayMesh.new()
		wake.mesh = g
	g.clear_surfaces()
	if ix.size():
		var ar := []
		ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX] = P
		ar[Mesh.ARRAY_COLOR] = C
		ar[Mesh.ARRAY_INDEX] = ix
		g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
