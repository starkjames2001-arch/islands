class_name Bridge
extends Node3D
## The room on the carrier where the player stands. x to the bow, z to the right, the floor is y = 0.
## Room shape: room.gd. Pictures on the screens: screens.gd.

const FLOOR := Vector3(-1, 21.6, 10.4) ## the place of the floor on the ship
const EYE := 1.7 ## height of the eyes of the player
const START := Vector2(-5.2, 2.6) ## good first place, near the door
const REACH := 3.2
const BODY := 0.3 ## radius of the player
const FOV := 55.0 ## with this vertical angle the screens of map, hangar and engine fill the picture

## Keys 1 to 6 in this order. at: where to stand (x, z). look: middle of the console. half: half of its width, along the wall.
## block: x0, z0, x1, z1 that nobody can walk through. eye: local place of the camera when the station is in use
static var STATIONS: Array[Dictionary] = [
	{"id": "helm", "key": 1, "name": "Helm", "text": "Steer the carrier", "at": Vector2(5.0, 0), "look": Vector3(6.7, 1.05, 0), "half": Vector3(0, 0, 0.8), "block": Rect2(5.95, -1.7, 2.05, 3.4), "eye": view(Vector3(5.1, 1.95, 0), Vector3(7.5, 1.40, 0))},
	{"id": "map", "key": 2, "name": "Map table", "text": "Send units and build on islands", "at": Vector2(-1.75, 0), "look": Vector3(0, 0.9, 0), "half": Vector3(0, 0, 0.9), "block": Rect2(-1.26, -1.68, 2.52, 3.36), "eye": view(Vector3(-0.34, 2.74, 0), Vector3(-0.02, 0.9, 0))},
	{"id": "hangar", "key": 3, "name": "Hangar", "text": "Build units and choose weapons", "at": Vector2(-4.4, -4.3), "look": Vector3(-4.4, 1.5, -5.6), "half": Vector3(0.8, 0, 0), "block": Rect2(-5.95, -6, 3.1, 0.86), "eye": view(Vector3(-4.4, 1.65, -4.38), Vector3(-4.4, 1.65, -5.64))},
	{"id": "weapons", "key": 4, "name": "Weapons", "text": "Gun, missiles, torpedoes and decoys", "at": Vector2(5.0, 4), "look": Vector3(6.7, 1.05, 4), "half": Vector3(0, 0, 0.8), "block": Rect2(5.95, 1.7, 2.05, 4.3), "eye": view(Vector3(5.5, 1.62, 4), Vector3(6.9, 1.05, 4))},
	{"id": "vehicles", "key": 5, "name": "Vehicles", "text": "Drive a tank, boat or drone", "at": Vector2(5.0, -4), "look": Vector3(6.7, 1.05, -4), "half": Vector3(0, 0, 0.8), "block": Rect2(5.95, -6, 2.05, 4.3), "eye": view(Vector3(5.5, 1.62, -4), Vector3(6.9, 1.05, -4))},
	{"id": "engine", "key": 6, "name": "Engineering", "text": "Power and repair", "at": Vector2(-4.4, 4.3), "look": Vector3(-4.4, 1.5, 5.6), "half": Vector3(0.8, 0, 0), "block": Rect2(-6.8, 5.14, 3.95, 0.86), "eye": view(Vector3(-4.4, 1.6, 4.5), Vector3(-4.4, 1.6, 5.64))},
]
## Other things in the way: shelves, bench, lockers, chair
const SOLID := [Rect2(-1.3, -6, 5.8, 0.64), Rect2(-1.3, 5.36, 5.8, 0.64), Rect2(-8, -2.8, 0.55, 3.0), Rect2(-8, -5.15, 0.58, 1.75), Rect2(2.78, -2.82, 0.75, 0.74)]
const PERIOD := {"helm": 0.2, "course": 0.2, "weapons": 0.2, "radio": 0.25, "map": 0.34, "state": 0.4, "vehicles": 0.5, "hangar": 0.5, "engine": 0.5, "stock": 0.5, "board": 1.0}

var screens: BridgeScreens
var night := 0.0
var sim = null
var _mat := {} ## screen id -> ShaderMaterial
var _due := {} ## screen id -> time of the next picture
var _steel: ShaderMaterial
var _lampmat: ShaderMaterial
var _glass: ShaderMaterial
var _glowmat: StandardMaterial3D
var _lamps: Array[OmniLight3D] = []
var _spots: Array[SpotLight3D] = []
var _shine: Array[OmniLight3D] = [] ## light of the screens
var _wheel: Node3D
var _lever: Node3D
var _compass: Node3D
var _beacon: Node3D
var _beam: SpotLight3D
var _red: OmniLight3D
var _bulb: StandardMaterial3D
var _wipers: MultiMesh
var _wipe := 0.0
var _outline := {} ## station id -> [MeshInstance3D, material, brightness]
var _hint: OmniLight3D
var _hot := ""
var _wait_chart := 0.0


static func view(from: Vector3, to: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(to - from, Vector3.UP), from)


static func station(id: String) -> Dictionary:
	if id == "crew": id = "engine" # the crew list is on the screen of Engineering, until the ship has its own place for it
	for s in STATIONS: if s.id == id: return s
	return {}


func _init() -> void:
	seed(4) # the keys blink the same way each time
	var r := BridgeRoom.new()
	r.build()
	screens = BridgeScreens.new()
	add_child(screens)
	_steel = ShaderMaterial.new()
	_steel.shader = load("res://bridge/room.gdshader")
	var rects := PackedVector4Array()
	for q in SOLID: rects.append(Vector4(q.position.x, q.position.y, q.end.x, q.end.y))
	for s in STATIONS: rects.append(Vector4(s.block.position.x, s.block.position.y, s.block.end.x, s.block.end.y))
	rects[5] = Vector4(6.4, -1.05, 7.5, 1.05) # the real feet of the consoles
	rects[8] = Vector4(6.4, 2.95, 7.5, 5.05)
	rects[9] = Vector4(6.4, -5.05, 7.5, -2.95)
	rects[6] = Vector4(-0.8, -1.25, 0.8, 1.25)
	_steel.set_shader_parameter("rects", rects)
	_add(r.k.mesh(), _steel)
	_glowmat = StandardMaterial3D.new()
	_glowmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glowmat.vertex_color_use_as_albedo = true
	_add(r.glow.mesh(), _glowmat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_make_glass()
	_make_screens(r)
	_make_labels(r)
	_make_lamps(r)
	_make_moving()
	_make_lights()
	for id in r.outline:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(1.0, 0.62, 0.25, 0)
		var n := _add(r.outline[id].mesh(), m)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		_outline[id] = [n, m, 0.0]
	randomize()


func setup(s) -> void:
	sim = s
	screens.start(s)
	for id in _due: _due[id] = 0.0


## Only "say" events: the radio screen shows them
func event(e: Dictionary) -> void: screens.hear(e)


## The live chart, 1200 x 800. The small map of the UI can use it. It is new 3 times per second
func chart_texture() -> Texture2D: return screens.views["map"].get_texture()


## state: {rudder: -1..1, gas: -0.3..1, alarm: bool, chart: Texture2D or null, night: 0..1, inside := true, rain: 0..1 (or from the weather), shallow: metres to land (or it looks itself)}
func sync(dt: float, state: Dictionary) -> void:
	screens.time += dt
	screens.state = state
	var inside: bool = state.get("inside", true)
	_wait_chart -= dt
	if not inside: # only the chart lives on, for the UI
		if _wait_chart < 0.0 and sim:
			_wait_chart = 0.34
			screens.refresh("map")
		return
	var t := screens.time
	var k := 1.0 - exp(-dt * 9.0)
	night = state.get("night", 0.0)
	_wheel.rotation.z = lerpf(_wheel.rotation.z, -clampf(state.get("rudder", 0.0), -1, 1) * 2.4, k)
	_lever.rotation.z = lerpf(_lever.rotation.z, 0.75 - clampf(state.get("gas", 0.0), -0.3, 1.0) * 1.35, k)
	_compass.rotation.y = PI / 2 + BridgeScreens.v(screens.me(), "a", 0.0)
	# light
	var alarm: bool = state.get("alarm", false)
	var beat := 0.5 + 0.5 * sin(t * 5.2) if alarm else 0.0
	var warm := lerpf(1.0, 0.55, night) * (0.45 if alarm else 1.0)
	for l in _lamps: l.light_energy = lerpf(l.light_energy, 2.6 * warm, k)
	for l in _spots: l.light_energy = lerpf(l.light_energy, 4.0 * warm, k)
	for l in _shine: l.light_energy = lerpf(0.35, 1.3, night) * l.get_meta("k")
	_glowmat.albedo_color = Color.WHITE * lerpf(1.7, 1.0, night) * (0.5 if alarm else 1.0)
	_steel.set_shader_parameter("sky", lerpf(0.8, 0.75, night))
	_lampmat.set_shader_parameter("power", lerpf(0.62, 0.5, night))
	for id in _mat: _mat[id].set_shader_parameter("power", lerpf(0.92, 0.72, night))
	_beam.visible = alarm
	_red.visible = alarm
	_red.light_energy = 0.35 + 1.5 * beat
	_beacon.rotation.y = t * 5.2
	_bulb.albedo_color = Color(2.6, 0.22, 0.12) if alarm else Color(0.16, 0.02, 0.015)
	# rain and wipers
	var rain: float = state.get("rain", _rain())
	_glass.set_shader_parameter("rain", rain)
	if rain > 0.1 or fmod(_wipe, TAU) > 0.15:
		_wipe += dt * (2.0 + 2.4 * rain)
		_set_wipers()
	# the console that the player looks at
	var pulse := 0.75 + 0.25 * sin(t * 4.0)
	for id in _outline:
		var o: Array = _outline[id]
		o[2] = move_toward(o[2], 1.0 if id == _hot else 0.0, dt * 6.0)
		o[0].visible = o[2] > 0.01
		o[1].albedo_color = Color(1.15, 0.62, 0.24, 0.8 * o[2] * pulse)
	_hint.light_energy = move_toward(_hint.light_energy, 0.9 if _hot else 0.0, dt * 6.0)
	# new pictures: at most two in one frame
	if state.get("chart", null) != null: _mat["map"].set_shader_parameter("pic", state.chart)
	else: _mat["map"].set_shader_parameter("pic", chart_texture())
	if sim == null: return
	var n := 0
	for id in _due:
		if t >= _due[id]:
			_due[id] = t + PERIOD.get(id, 0.5)
			if id == "helm": screens.look_ahead()
			screens.refresh(id)
			n += 1
			if n == 2: break


## A soft light on the console with this id. "" = none
func highlight(id: String) -> void:
	if id == _hot: return
	_hot = id
	if id: _hint.position = station(id).look + (Vector3(station(id).at.x, 1.9, station(id).at.y) - station(id).look) * 0.45


## One movement on foot, x and z. Slides along walls and round corners
func walk(pos: Vector2, move: Vector2) -> Vector2:
	var n := maxi(1, ceili(move.length() / 0.12))
	for i in n:
		pos += move / n
		for j in 3:
			var hit := false
			for q in SOLID:
				var p := _out(pos, q)
				hit = hit or p != pos
				pos = p
			for s in STATIONS:
				var p := _out(pos, s.block)
				hit = hit or p != pos
				pos = p
			pos = pos.clamp(Vector2(-7.55, -5.6), Vector2(7.5, 5.6))
			if not hit: break
	return pos


static func _out(p: Vector2, r: Rect2) -> Vector2:
	var c := p.clamp(r.position, r.end)
	var d := p - c
	var l := d.length()
	if l > 0.0001: return c + d / l * BODY if l < BODY else p
	# inside the box: to the nearest side that is not a wall of the room
	var best := INF
	var o := p
	for q in [Vector2(r.position.x - BODY, p.y), Vector2(r.end.x + BODY, p.y), Vector2(p.x, r.position.y - BODY), Vector2(p.x, r.end.y + BODY)]:
		if absf(q.x) < 7.6 and absf(q.y) < 5.65 and p.distance_to(q) < best:
			best = p.distance_to(q)
			o = q
	return o


## The station nearest to the middle of the view, not further away than REACH. "" = none. cam: place of the camera in the room
func facing(cam: Transform3D) -> String:
	var f := -cam.basis.z.normalized()
	var best := ""
	var least := 0.80 # about 46 degrees
	for s in STATIONS:
		var near := INF
		var off := INF
		for i in 5:
			var d: Vector3 = s.look + s.half * (i - 2) * 0.5 - cam.origin
			near = minf(near, d.length())
			off = minf(off, d.angle_to(f))
			d.y = 0.0 # to look over a console is good enough
			off = minf(off, d.angle_to(Vector3(f.x, 0, f.z)) + 0.12 + maxf(0.0, absf(f.y) - 0.75))
		if near <= REACH and off < least:
			least = off
			best = s.id
	return best


# ---------- making of the nodes ----------
func _add(m: Mesh, material: Material, parent: Node3D = self) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = material
	parent.add_child(n)
	return n


func _make_glass() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void: # a b at the bottom
		var n := (b - a).cross(d - a).normalized()
		var w := a.distance_to(b)
		var h := a.distance_to(d)
		var u0 := absf(a.x + a.z) * 1.37
		for q in [[a, 0.0, 0.0], [b, w, 0.0], [c, w, h], [a, 0.0, 0.0], [c, w, h], [d, 0.0, h]]:
			st.set_normal(n)
			st.set_uv(Vector2(u0 + q[1], q[2]))
			st.add_vertex(q[0])
	var x := BridgeRoom.X + 0.03
	for i in 5:
		var a: float = BridgeRoom.POSTS[i] + 0.1
		var b: float = BridgeRoom.POSTS[i + 1] - 0.1
		quad.call(Vector3(x, BridgeRoom.SILL, a), Vector3(x, BridgeRoom.SILL, b), Vector3(x + BridgeRoom.RAKE, BridgeRoom.TOP, b), Vector3(x + BridgeRoom.RAKE, BridgeRoom.TOP, a))
	for s in [-1, 1]:
		for q in [[-1.5, 1.5], [1.7, 4.7], [4.9, 7.95]]:
			var z: float = s * (BridgeRoom.Z + 0.12)
			quad.call(Vector3(q[0], BridgeRoom.SILL, z), Vector3(q[1], BridgeRoom.SILL, z), Vector3(q[1] + (0.5 if q[1] > 7 else 0.0), BridgeRoom.TOP, z), Vector3(q[0], BridgeRoom.TOP, z))
	_glass = ShaderMaterial.new()
	_glass.shader = load("res://bridge/glass.gdshader")
	_add(st.commit(), _glass).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _make_screens(r: BridgeRoom) -> void:
	var paint := {"helm": screens.helm, "course": screens.tape, "state": screens.ship, "stock": screens.stock, "weapons": screens.weapons, "vehicles": screens.vehicles, "hangar": screens.hangar, "engine": screens.engine, "radio": screens.radio_screen, "board": screens.board, "map": screens.chart}
	var i := 0
	for s in r.screens:
		var v := screens.add(s.id, s.px, paint[s.id])
		var m := ShaderMaterial.new()
		m.shader = load("res://bridge/screen.gdshader")
		m.set_shader_parameter("pic", v.get_texture())
		m.set_shader_parameter("curve", 0.0 if s.id == "map" else 1.0)
		var q := QuadMesh.new()
		q.size = Vector2(s.w, s.h)
		var n := _add(q, m)
		n.transform = s.xf
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mat[s.id] = m
		_due[s.id] = 0.05 * i
		i += 1


## All words on the consoles in one picture and one mesh
func _make_labels(r: BridgeRoom) -> void:
	var font: Font = screens.bold
	var W := 1024
	var row := 64
	var places := []
	var x := 0
	var y := 0
	for l in r.labels:
		var w := int(font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x) + 36
		if x + w > W:
			x = 0
			y += row
		places.append(Rect2(x, y, w, row - 4))
		x += w
	var H := y + row
	var v := screens.add("labels", Vector2i(W, H), func(c: Control) -> void:
		for i in places.size():
			var l: Dictionary = r.labels[i]
			c.draw_rect(places[i], Color.hex((l.bg << 8) | 255))
			c.draw_rect(places[i].grow(-4), Color.hex((l.fg << 8) | 90), false, 2)
			c.draw_string(font, places[i].position + Vector2(18, 48), l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 50, Color.hex((l.fg << 8) | 255)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in places.size():
		var l: Dictionary = r.labels[i]
		var p: Rect2 = places[i]
		var h: float = l.h
		var w: float = h * p.size.x / p.size.y
		for q in [[-1, 1], [1, 1], [1, -1], [-1, 1], [1, -1], [-1, -1]]: # clockwise
			st.set_normal((l.xf.basis * Vector3(0, 0, 1)).normalized())
			st.set_uv(Vector2((p.position.x + p.size.x * (0.5 + q[0] * 0.5)) / W, (p.position.y + p.size.y * (0.5 - q[1] * 0.5)) / H))
			st.add_vertex(l.xf * Vector3(q[0] * w * 0.5, q[1] * h * 0.5, 0.003))
	var m := StandardMaterial3D.new()
	m.albedo_texture = v.get_texture()
	m.roughness = 0.6
	m.emission_enabled = true
	m.emission_texture = v.get_texture()
	m.emission_energy_multiplier = 0.12
	_add(st.commit(), m).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _make_lamps(r: BridgeRoom) -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = box
	mm.instance_count = r.lamps.size()
	for i in r.lamps.size():
		var l: Dictionary = r.lamps[i]
		mm.set_instance_transform(i, l.xf)
		mm.set_instance_color(i, l.color.srgb_to_linear())
		mm.set_instance_custom_data(i, Color(l.phase, l.on, l.speed, l.always))
	_lampmat = ShaderMaterial.new()
	_lampmat.shader = load("res://bridge/lamp.gdshader")
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = _lampmat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


func _make_moving() -> void:
	# the wheel turns around its own z axis, which points to the player
	var k := BridgeKit.new()
	k.mat = 0.25
	k.ring(Vector3.ZERO, Vector3(0, 0, 1), 0.215, 0.022, 0x20262a, 28, 8)
	k.mat = 0.9
	for i in 3: k.block(Vector3(0.42, 0.034, 0.018), Vector3.ZERO, 0x7f8b90, Vector3(0, 0, i * PI / 3))
	k.rod(Vector3(0, 0, -0.03), Vector3(0, 0, 0.03), 0.055, 0x59646a, 14)
	k.mat = 0.2
	k.block(Vector3(0.05, 0.05, 0.05), Vector3(0, 0.215, 0), BridgeRoom.HOT) # the mark of the middle
	var hub := Node3D.new()
	hub.transform = BridgeRoom.panel(Vector3(5.97, 1.095, 0), 0.32)
	add_child(hub)
	_wheel = Node3D.new()
	hub.add_child(_wheel)
	_add(k.mesh(), _steel, _wheel)
	k = BridgeKit.new()
	k.mat = 0.95
	for z in [-0.115, 0.115]: k.rod(Vector3(0, 0, z), Vector3(0, 0.27, z), 0.012, 0x98a5a9, 8)
	k.mat = 0.2
	k.rod(Vector3(0, 0.28, -0.15), Vector3(0, 0.28, 0.15), 0.026, BridgeRoom.RED, 10)
	_lever = Node3D.new()
	_lever.position = Vector3(6.28, 1.0, 0.86)
	add_child(_lever)
	_add(k.mesh(), _steel, _lever)
	# the compass card. North on the card is at +x of the node
	var f: Font = screens.bold
	var v := screens.add("card", Vector2i(256, 256), func(c: Control) -> void:
		c.draw_circle(Vector2(128, 128), 127, Color("e2ddc8"))
		for i in 36:
			var d := Vector2.from_angle(TAU * i / 36 - PI / 2)
			c.draw_line(Vector2(128, 128) + d * 124, Vector2(128, 128) + d * (96 if i % 9 == 0 else 110), Color("14191d"), 5 if i % 9 == 0 else 3)
		for i in 4:
			c.draw_set_transform(Vector2(128, 128), i * PI / 2)
			c.draw_string(f, Vector2(-14, -52), "NESW"[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 54, Color("b02a24") if i == 0 else Color("14191d"))
		c.draw_set_transform(Vector2(128, 128), 0)
		c.draw_colored_polygon(PackedVector2Array([Vector2(0, -44), Vector2(9, 0), Vector2(-9, 0)]), Color("b02a24"))
		c.draw_colored_polygon(PackedVector2Array([Vector2(0, 44), Vector2(9, 0), Vector2(-9, 0)]), Color("14191d")))
	var m := StandardMaterial3D.new()
	m.albedo_texture = v.get_texture()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.emission_enabled = true
	m.emission_texture = v.get_texture()
	m.emission_energy_multiplier = 0.25
	var q := QuadMesh.new()
	q.size = Vector2(0.33, 0.33)
	_compass = Node3D.new()
	_compass.position = Vector3(6.28, 0.906, -0.86)
	add_child(_compass)
	_add(q, m, _compass).transform = Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3.ZERO)
	# wipers: one mesh, five times
	k = BridgeKit.new()
	k.mat = 0.2
	k.block(Vector3(0.02, 0.75, 0.02), Vector3(0, 0.38, 0.03), 0x14181b)
	k.block(Vector3(0.022, 0.95, 0.022), Vector3(0, 0.9, 0.015), 0x0c0f11)
	_wipers = MultiMesh.new()
	_wipers.transform_format = MultiMesh.TRANSFORM_3D
	_wipers.mesh = k.mesh()
	_wipers.instance_count = 5
	var wn := MultiMeshInstance3D.new()
	wn.multimesh = _wipers
	wn.material_override = _steel
	add_child(wn)
	_set_wipers()
	# alarm lamp
	_beacon = Node3D.new()
	_beacon.position = Vector3(4.6, 2.86, 0.0)
	add_child(_beacon)
	k = BridgeKit.new()
	k.cyl(0.11, 0.13, 0.05, 0, 0.06, 0, 0x262d31, 14)
	_add(k.mesh(), _steel, _beacon)
	k = BridgeKit.new()
	k.cyl(0.095, 0.07, 0.14, 0, -0.08, 0, 0xffffff, 12)
	_bulb = StandardMaterial3D.new()
	_bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add(k.mesh(), _bulb, _beacon)


func _set_wipers() -> void:
	var up := Vector3(BridgeRoom.RAKE, BridgeRoom.TOP - BridgeRoom.SILL, 0).normalized()
	var a := 1.28 * cos(_wipe) # they rest on one side
	for i in 5:
		var z: float = (BridgeRoom.POSTS[i] + BridgeRoom.POSTS[i + 1]) * 0.5
		var b := Basis(Vector3(0, 0, 1), up, Vector3(0, 0, 1).cross(up)) * Basis(Vector3(0, 0, 1), a)
		_wipers.set_instance_transform(i, Transform3D(b.scaled_local(Vector3(1, 0.8, 1)), Vector3(8.13, BridgeRoom.SILL + 0.01, z)))


func _light(at: Vector3, color: Color, reach: float, parent: Node3D = self) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.light_specular = 0.35
	parent.add_child(l)
	return l


func _make_lights() -> void:
	var warm := Color(1.0, 0.80, 0.56)
	for p in [Vector3(-4.6, 2.55, 0), Vector3(3.2, 2.55, 0)]: _lamps.append(_light(p, warm, 9.0))
	for z in [-1.75, 1.75]:
		var s := SpotLight3D.new()
		s.position = Vector3(0, 2.4, z)
		s.rotation.x = -PI / 2
		s.spot_angle = 52
		s.spot_range = 3.4
		s.light_color = warm
		s.light_specular = 0.2
		add_child(s)
		_spots.append(s)
	for q in [[Vector3(0, 1.25, 0), 3.0, 1.3], [Vector3(6.0, 1.45, 0), 2.6, 1.0], [Vector3(6.0, 1.45, 4), 2.6, 1.0], [Vector3(6.0, 1.45, -4), 2.6, 1.0], [Vector3(-4.4, 1.6, -4.9), 3.0, 1.2], [Vector3(-4.4, 1.6, 4.9), 3.0, 1.0], [Vector3(-7.1, 1.8, -1.3), 2.8, 0.9]]:
		var l := _light(q[0], Color(0.42, 0.95, 0.88) if q[0].x != -4.4 or q[0].z < 0 else Color(1.0, 0.72, 0.42), q[1])
		l.set_meta("k", q[2])
		_shine.append(l)
	_hint = _light(Vector3.ZERO, Color(1.0, 0.72, 0.4), 2.2)
	_hint.light_energy = 0.0
	_red = _light(Vector3(4.6, 2.5, 0), Color(1.0, 0.12, 0.06), 9.0)
	_red.visible = false
	_beam = SpotLight3D.new()
	_beam.spot_angle = 38
	_beam.spot_range = 11
	_beam.light_energy = 7.0
	_beam.light_color = Color(1.0, 0.13, 0.07)
	_beam.rotation.x = -0.3
	_beam.visible = false
	_beacon.add_child(_beam)


func _rain() -> float:
	if sim == null or not sim.has_method("weather"): return 0.0
	var w = sim.weather()
	var v := func(id: String) -> float: return Rules.WEATHER.get(id, Rules.WEATHER.clear).rain
	return lerpf(v.call(str(BridgeScreens.v(w, "from", "clear"))), v.call(str(BridgeScreens.v(w, "id", "clear"))), BridgeScreens.v(w, "k", 1.0)) if w else 0.0
