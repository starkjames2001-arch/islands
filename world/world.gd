class_name World
extends Node3D
## Draws the war: islands, sea, sky, units, buildings and effects. It reads the Sim and never changes it.
## Each frame: Game calls event(e) for all events, then sync(alpha, dt).

signal thunder(volume: float) ## a clap of thunder is heard now

const AFLOAT := {"carrier": [47.5, 9.4], "carrier0": [50.0, 11.0], "gunboat": [8.7, 2.6], "barge": [7.6, 3.1], "soldiers": [2.9, 1.3]} ## half length and width on the water
const AIR := ["scout", "striker", "lifter"]
const FLAG := [Color("e07b2a"), Color("a3211d"), Color("e6e6df")]
const ROOM := AABB(Vector3(-44.8, 21.0, -6.2), Vector3(16.8, 4.0, 12.4)) ## the bridge room in the carrier
const HULL := AABB(Vector3(-51.0, -3.0, -15.5), Vector3(103.0, 28.0, 31.0)) ## where somebody can walk

var sim: Variant ## Sim
var camera: Camera3D
var night := 0.0
var shake := 0.0
var time := 0.0
var calm := false: ## less flashing
	set(v):
		calm = v
		sky.calm = v
var bridge_open := -1 ## -1: the outside of the bridge is hidden while the camera is in the room. 0 or 1: never or always hidden
var indoors := false ## Game: the camera is in a closed room of the ship, so there is no rain
var quality := 1
var parts := {} ## parts of the ship of the player that the game shows or hides: see show_part()
var isles := {} ## id -> IslandMesh
var marks := {} ## island id -> Landmarks
var land: IsleLife ## birds, fires, burnt trees and craters on the islands
var sea := Sea.new()
var sky := SkyLight.new()
var fx := Fx.new()
var decks: RefitDecks ## what is built in the places of the ship of the player, outside
var wrecks: SeaWrecks ## old ships that stick out of the sea

var people: Soldiers ## soldiers on foot and in their boats
var rafts: SeaRafts ## people from lost units who wait for a boat
var nature: NatureFx ## eruptions, tides and falling rocks

var ghost := {} ## the building that the player is about to place: {type, x, z, a, ok}. Game writes it

const FIELD := ["trench", "house"] ## the player turns them
var _ghost: Node3D
var _ghost_type := ""
var _ghost_mat := StandardMaterial3D.new()
var _views := {} ## id -> View
var _hidden := {}
var _wrecks: Array[View] = []
var _hits: Array = [] ## shells in the air: [time, at, id, size, kind]
var _isl_nodes := {} ## id -> {cmd, flag, side, y}
var _root: Node3D ## all that belongs to this war
var _cut := ShaderMaterial.new()
var _tree_mat := ShaderMaterial.new()
var _flag_mat := ShaderMaterial.new()
var _lamp_mat := ShaderMaterial.new()
var _lamps := {} ## type -> MultiMesh
var _noise: ImageTexture
var _dt := 0.0
var _sees_all := false


class View:
	var e: Variant ## Ent
	var id := 0
	var m: Dictionary
	var n: Node3D
	var body: MeshInstance3D
	var gun: MeshInstance3D
	var shell: MeshInstance3D
	var house: MeshInstance3D
	var dark: MeshInstance3D
	var dock: MeshInstance3D
	var gates: Array[MeshInstance3D] = []
	var ramps: Array[MeshInstance3D] = []
	var open := [0.0, 0.0, 0.0, 0.0] ## how far each side door is open
	var cargo: MeshInstance3D
	var sling: Node3D
	var lamps: MultiMeshInstance3D
	var scaf: MeshInstance3D
	var foam: MeshInstance3D ## white water. Not a child: it stays flat
	var fast := -1.0
	var spin: Array[MeshInstance3D] = []
	var kit := ""
	var side := 0
	var x := 0.0
	var z := 0.0
	var a := 0.0
	var ta := 0.0
	var y := NAN
	var off := 0.0 ## difference that fades: deck to air
	var was := 0 ## 1 deck, 2 air
	var bank := 0.0
	var climb := 0.0
	var tilt := Vector2.ZERO
	var at := Vector2(1e9, 0)
	var rec := 0.0
	var turn := 0.0 ## speed of the propellers 0..1
	var lift := 1.0
	var flash := 0.0
	var seen := true
	var ph := ""
	var smoke := 0.0
	var gone := 0.0
	var fall := Vector3.ZERO
	var land := false
	var size := 1.0
	var done := false


func _ready() -> void:
	_init_nodes()


func _init_nodes() -> void:
	if _noise:
		return
	var f := FastNoiseLite.new()
	f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	f.frequency = 0.012
	f.fractal_octaves = 5
	f.seed = 7
	var im := f.get_seamless_image(256, 256)
	im.generate_mipmaps()
	_noise = ImageTexture.create_from_image(im)
	add_child(sky)
	sky.setup(_noise)
	sky.thunder.connect(func(v: float) -> void: thunder.emit(v))
	add_child(fx)
	add_child(sea)
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	_cut.shader = load("res://world/kit_cut.gdshader")
	_tree_mat.shader = load("res://world/kit_tree.gdshader")
	_flag_mat.shader = load("res://world/flag.gdshader")
	_lamp_mat.shader = load("res://world/lamp.gdshader")
	_lamp_mat.render_priority = 2
	set_quality(quality)


## Starts to draw a war. It can be called again for a new war.
func setup(s: Variant) -> void:
	_init_nodes()
	sim = s
	if _root:
		_root.queue_free()
		_ghost = null
		_ghost_type = ""
	_views.clear(); _wrecks.clear(); _hits.clear(); _isl_nodes.clear(); _hidden.clear(); isles.clear(); marks.clear()
	_sees_all = false
	shake = 0.0
	decks = null
	_root = Node3D.new()
	add_child(_root)
	wrecks = SeaWrecks.new()
	_root.add_child(wrecks)
	people = Soldiers.new()
	_root.add_child(people)
	rafts = SeaRafts.new()
	_root.add_child(rafts)
	var pts := []
	for is_: Variant in sim.islands:
		var q := IslandMesh.new(is_)
		isles[is_.id] = q
		q.build(_root, _tree_mat)
		var mark := Landmarks.make(q)
		marks[is_.id] = mark
		_root.add_child(mark)
		var y := q.height(q.cx, q.cz)
		var cmd := MeshInstance3D.new()
		cmd.material_override = Models.material()
		cmd.position = Vector3(q.cx, y - 0.1, q.cz)
		cmd.rotation.y = -q.dock
		_root.add_child(cmd)
		var k := Kit.new()
		k.cyl(0.14, 0.26, 20, 0, 0, 0, 0xd8d8d0, 6)
		k.ball(0.35, 0, 20.2, 0, 0xd9a93a, 6)
		k.box(1.4, 0.8, 1.4, 0, 0, 0, 0x77756c)
		var pole := MeshInstance3D.new()
		pole.mesh = k.mesh()
		pole.material_override = Models.material()
		var out := Vector2.from_angle(q.dock + 2.2) * 9.5
		pole.position = Vector3(q.cx + out.x, q.height(q.cx + out.x, q.cz + out.y) - 0.3, q.cz + out.y)
		_root.add_child(pole)
		var fl := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.orientation = PlaneMesh.FACE_Z
		pm.size = Vector2(9, 5)
		pm.subdivide_width = 8
		pm.center_offset = Vector3(4.6, 0, 0)
		fl.mesh = pm
		fl.material_override = _flag_mat
		pole.add_child(fl)
		_isl_nodes[q.id] = {"cmd": cmd, "flag": fl, "pole": pole, "side": -1, "is": is_, "raise": 1.0}
		var sh := Rules.shore(q.cx, q.cz, q.r, q.dock)
		var c := cos(q.dock)
		var n := sin(q.dock)
		for x: float in [-9.0, 12.0]:
			pts.append([Vector3(q.cx + c * (sh + x) + n * 2.2, 5.2, q.cz + n * (sh + x) - c * 2.2), 0xffd79a, 1.4, 0.05, 0, 0])
		pts.append([pole.position + Vector3(0, 20.7, 0), 0xff4030, 1.2, 0.05, 0, 0.3])
	for mark: Landmarks in marks.values():
		pts.append_array(mark.lamps)
	_root.add_child(_lamp_node(_lamp_mesh(pts)))
	land = IsleLife.new()
	_root.add_child(land)
	land.setup(self)
	nature = NatureFx.new()
	_root.add_child(nature)
	nature.setup(self)
	sea.setup(isles.values(), _noise)
	sync(1.0, 0.0)


# ---------- the contract ----------

## Height of the ground, or of the sea (-0.6)
func ground_y(x: float, z: float) -> float:
	for q: IslandMesh in isles.values():
		if absf(q.cx - x) < q.r * 1.3 and absf(q.cz - z) < q.r * 1.3:
			return maxf(q.height(x, z), Sea.Y)
	return Sea.Y


## The place where an Ent is drawn now. Without scale. The model looks along +x of this transform.
func view_pos(id: int) -> Transform3D:
	var v: View = _views.get(id)
	if v:
		return v.n.transform
	var e: Variant = sim.by_id.get(id) if sim else null
	return Transform3D(Basis(Vector3.UP, -e.a), Vector3(e.x, ground_y(e.x, e.z), e.z)) if e else Transform3D()


## The turret of an Ent: its middle, looking along the barrel. For ships and towers with a gun.
func gun_pos(id: int) -> Transform3D:
	var v: View = _views.get(id)
	return v.n.transform * v.gun.transform if v and v.gun else view_pos(id)


func carrier_xf() -> Transform3D:
	return view_pos(sim.sides[0].carrier.id)


func set_hidden(id: int, on: bool) -> void:
	if on:
		_hidden[id] = true
	else:
		_hidden.erase(id)
	var v: View = _views.get(id)
	if v:
		v.n.visible = v.seen and not on


## Shows or hides a part of the ship of the player: "shell" (outside of the bridge), "house" (the floors below it), "dark" (black doorways),
## "dock" (what a look through an open side door shows), "hull". on = null: the world decides again.
func show_part(part: String, on: Variant) -> void:
	if on == null:
		parts.erase(part)
	else:
		parts[part] = on


## 0 = fast, 1 = normal, 2 = beautiful
func set_quality(q: int) -> void:
	quality = clampi(q, 0, 2)
	fx.level = [0.5, 1.0, 1.3][quality]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][quality], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][quality])
	sky.sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][quality]
	sky.env.ssao_enabled = quality == 2
	sky.env.ssao_radius = 2.0
	sky.env.ssao_intensity = 1.6
	sky.env.glow_enabled = quality == 2
	sky.env.glow_intensity = 0.5
	sky.env.glow_bloom = 0.02
	sky.env.glow_hdr_threshold = 1.1
	if is_inside_tree():
		var vp := get_viewport()
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X][quality]
		# a screen with very many points gets a smaller picture. On a Mac with 3024 points the full size took 17 ms
		var w := float(vp.get_visible_rect().size.x)
		if vp is Window:
			w = (vp as Window).size.x
		vp.scaling_3d_scale = clampf([1300.0, 1900.0, 2400.0][quality] / maxf(w, 1.0), 0.5, 1.0)


# ---------- each frame ----------

func sync(alpha: float, dt: float) -> void:
	if not sim:
		return
	time += dt
	_dt = dt
	if not is_instance_valid(camera):
		camera = get_viewport().get_camera_3d() if is_inside_tree() else null
	var cam := camera.global_position if camera else Vector3(0, 100, 0)
	sea.time = time
	_sees_all = sim.over != null
	var w: Dictionary = sim.weather()
	shake *= exp(-dt * 5.0)

	# the carriers first: the aircraft stand on them
	var all: Array = []
	for s: Variant in sim.sides:
		if s.carrier:
			all.append(s.carrier)
	for e: Variant in sim.units:
		if e.type != "carrier":
			all.append(e)
	var live := {}
	var ships := []
	for e: Variant in all:
		if e.type == "carrier" and e.hp <= 0 and _views.has(e.id):
			continue
		live[e.id] = true
		var v := _view(e)
		_unit(v, e, alpha, dt)
		if v.n.visible and not v.land and AFLOAT.has(e.type):
			var h := _size(e)
			ships.append([e.id, v.x, v.z, v.a, absf(e.sp) if e.sp else e.v, h[0], h[1]])
			_foam(v, e.v)
		elif v.n.visible and e.type == "tank" and not v.land:
			ships.append([e.id, v.x, v.z, v.a, e.v, 3.0, 1.9])
			_foam(v, e.v)
		elif v.foam:
			v.foam.visible = false
	for l: Variant in [sim.missiles, sim.torps]:
		for e: Variant in l:
			live[e.id] = true
			_missile(e, alpha, dt)
	for e: Variant in sim.buildings:
		live[e.id] = true
		_building(_view(e), e, alpha, dt)
	for id: int in _views.keys():
		if not live.has(id):
			var v: View = _views[id]
			if v.e.hp <= 0 and v.seen and v.e.kind != "missile" and v.e.kind != "torp" and not v.e.deck:
				_wreck(v)
			else:
				_views.erase(id)
				_hidden.erase(id)
				_drop(v)
	people.sync(dt, alpha, self, cam)
	for v in _wrecks:
		_sink(v, dt)
		if AFLOAT.has(v.e.type) and v.gone < 8.0:
			var h := _size(v)
			ships.append([v.id, v.x, v.z, v.a, 3.0, h[0], h[1] * 1.3])
	_wrecks = _wrecks.filter(func(v: View) -> bool:
		if v.done:
			_drop(v)
		return not v.done)
	for q: Variant in sim.noise:
		if dt > 0 and randf() < dt * 16.0:
			var a := randf() * TAU
			var r := randf() * 5.0
			fx.puff(Vector3(q.x + cos(a) * r, 0.2, q.z + sin(a) * r), Vector3(0, 5.0 + randf() * 3.0, 0), 0.7, 0.7, 0xeaf6f6, 0.6, 12)
			if randf() < 0.3:
				fx.puff(Vector3(q.x, 0.2, q.z), Vector3.ZERO, 6.0, 1.5, 0xd9eef0, 0.3, 0, Fx.FLAT)
	_show_ghost()
	_islands(dt)
	for mark: Landmarks in marks.values():
		mark.sync(dt, night, cam)
		_vents(mark, dt, cam)
	land.sync(dt, cam)
	nature.sync(dt, cam)
	_shells()
	wrecks.sync(dt, sim.get("wrecks"), sea, fx, cam)
	rafts.sync(dt, sim.get("rafts"), self, cam)

	# light, water, effects
	var inside := false
	var me: View = _views.get(sim.sides[0].carrier.id) if sim.sides[0].carrier else null
	if me:
		var at := me.n.transform.affine_inverse() * cam
		inside = ROOM.grow(0.4).has_point(at)
		var walks := HULL.has_point(at)
		me.shell.visible = parts.get("shell", not (inside if bridge_open < 0 else bridge_open == 1))
		me.house.visible = parts.get("house", true)
		me.body.visible = parts.get("hull", true)
		if decks:
			decks.visible = me.body.visible
		me.dark.visible = parts.get("dark", not walks)
		me.dock.visible = parts.get("dock", not walks and me.open.max() > 0.0)
	sky.frame(dt, sim.t, w, cam, inside or indoors)
	night = sky.night
	var now := sky.now
	sea.swell = 1.0 + now.wave * 1.5
	sea.frame(cam)
	sea.wakes(ships, dt)
	fx.wind = Vector3(2.0 + now.wind * 7.0, 0, 1.0 + now.wind * 3.0)
	fx.frame(dt)
	var lit := clampf(maxf(night, maxf(now.dark * 0.6, (1.0 - now.haze) * 0.8)), sky.dusk * 0.5, 1.0)
	for m: ShaderMaterial in [Models.material(), _cut, _tree_mat]:
		m.set_shader_parameter("night", lit)
	_tree_mat.set_shader_parameter("time", time)
	_tree_mat.set_shader_parameter("wind", now.wind)
	_flag_mat.set_shader_parameter("time", time)
	_flag_mat.set_shader_parameter("wind", now.wind)
	_lamp_mat.set_shader_parameter("time", time)
	_lamp_mat.set_shader_parameter("glow_night", lit)
	_lamp_mat.set_shader_parameter("far", maxf(900.0, sky.env.fog_depth_end))
	var sm := sea.mat
	sm.set_shader_parameter("sky_low", SkyLight._v(sky.fog.lerp(sky.low, 0.5)))
	sm.set_shader_parameter("sky_high", SkyLight._v(sky.high.lerp(sky.fog, now.grey)))
	sm.set_shader_parameter("storm", now.wave)
	sm.set_shader_parameter("cover", now.cover)
	var hgt := maxf(0.0, cam.y)
	sky.sun.directional_shadow_max_distance = clampf(200.0 + hgt * 1.7, 260.0, 1500.0) if not inside else 180.0
	sky.sun.directional_shadow_split_1 = 0.22


## Half length and width on the water. e: an Ent or a View
func _size(e: Variant) -> Array:
	var type: String = e.e.type if e is View else e.type
	return AFLOAT["carrier0" if type == "carrier" and e.side == 0 else type]


func _drop(v: View) -> void:
	v.n.queue_free()
	if v.foam:
		v.foam.queue_free()


func _foam(v: View, speed: float) -> void:
	if not v.foam:
		var h: Array = _size(v) if AFLOAT.has(v.e.type) else [3.4, 2.1]
		v.foam = sea.hull(h[0], h[1])
		_root.add_child(v.foam)
	v.foam.visible = true
	v.foam.transform = Transform3D(Basis(Vector3.UP, -v.a), Vector3(v.x, Sea.Y, v.z))
	var f := snappedf(clampf(speed / 14.0, 0, 1), 0.05)
	if f != v.fast:
		v.fast = f
		v.foam.set_instance_shader_parameter("fast", f)


func _ang(e: Variant, alpha: float) -> float:
	return e.a if e.live else e.pa + Rules.turn_diff(e.pa, e.a) * alpha


func _view(e: Variant) -> View:
	var v: View = _views.get(e.id)
	if v and (v.kit != e.kit or v.side != e.side):
		_drop(v)
		_views.erase(e.id)
		v = null
	if v:
		return v
	v = View.new()
	v.e = e; v.id = e.id; v.kit = e.kit; v.side = e.side; v.x = e.x; v.z = e.z
	var res: String = e.kit
	if e.type == "pump" and isles.has(e.island):
		res = sim.island(e.island).res
	elif e.type == "house":
		res = str(e.id % 3)
	v.m = Models.get_model("torp" if e.kind == "torp" else e.type, e.side, res)
	v.n = Node3D.new()
	v.body = _part(v.n, v.m.body)
	if v.m.has("shell"):
		v.shell = _part(v.n, v.m.shell)
	for k: String in ["house", "dark", "dock"]:
		if v.m.has(k):
			v.set(k, _part(v.n, v.m[k]))
	if v.m.has("gate"):
		for i in 4:
			v.gates.append(_part(v.n, v.m.gate))
			v.ramps.append(_part(v.gates[i], v.m.ramp))
			_gate(v, i)
	if v.m.has("gun"):
		v.gun = _part(v.n, v.m.gun, v.m.gun_at)
	for s: Dictionary in v.m.get("spin", []):
		v.spin.append(_part(v.n, s.mesh, s.at))
	if e.type == "barge":
		v.cargo = _part(v.n, Models.get_model("cargo").body)
	if e.type == "lifter":
		v.sling = Node3D.new()
		v.sling.position.y = -7.0
		v.n.add_child(v.sling)
		var k := Kit.new()
		for a: float in [-1.0, 1.0]:
			for b: float in [-1.0, 1.0]:
				k.beam(Vector3(0, 5.4, 0), Vector3(a * 1.8, 2.0, b * 1.2), 0.1, 0x14191d)
		_part(v.sling, k.mesh())
	var l := _lamp_type("carrier0" if e.type == "carrier" and e.side == 0 else e.type)
	if l:
		v.lamps = _lamp_node(l)
		v.n.add_child(v.lamps)
	if e.type == "carrier" and e.side == 0: # work lights on the deck at night
		for p: Array in [[Vector3(-19, 24, 3), 36.0], [Vector3(12, 24, 2), 36.0], [Vector3(33, 18, -3), 22.0], [Vector3(-20, 11.9, 0), 21.0], [Vector3(8, 11.9, 0), 21.0]]:
			var o := OmniLight3D.new()
			o.position = p[0]
			o.omni_range = p[1]
			o.light_color = Color(1.0, 0.80, 0.55)
			o.omni_attenuation = 0.9
			o.add_to_group("deck_light")
			if p[0].y < 13.0: # only the ship itself (layer 2), or the light would go through the floors into the rooms
				o.light_cull_mask = 2
			v.n.add_child(o)
		for part: MeshInstance3D in [v.body, v.house]:
			part.layers = 3
		decks = RefitDecks.new().setup(sim.sides[0].get("refit"))
		v.n.add_child(decks)
		v.m = v.m.duplicate() # the gun changes
	v.size = {"carrier": 3.0, "tank": 1.0, "robot": 0.6, "scout": 0.8, "striker": 0.9}.get(e.type, 1.3)
	_root.add_child(v.n)
	_views[e.id] = v
	return v


func _part(p: Node3D, m: Mesh, at := Vector3.ZERO) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = Models.material()
	i.position = at
	p.add_child(i)
	return i


func _unit(v: View, e: Variant, alpha: float, dt: float) -> void:
	v.e = e
	var q := 1.0 if e.live else alpha
	v.x = lerpf(e.px, e.x, q)
	v.z = lerpf(e.pz, e.z, q)
	v.a = _ang(e, alpha)
	v.seen = e.side == 0 or _sees_all or sim.visible(e)
	var show: bool = v.seen and not _hidden.has(e.id)
	if v.flash > 0:
		v.flash -= dt
		_param(v, "flash", 0.28 if v.flash > 0 else 0.0)
	if AIR.has(e.type):
		_fly(v, e, alpha, dt, show)
		return
	v.n.visible = show
	if e.ride and sim.sides[e.side].carrier:
		_over_ramp(v, e, dt)
		return
	if e.type == "carrier" and not v.gates.is_empty():
		for i in 4:
			var want := 1.0 if e.doors[i] > sim.t else 0.0
			if v.open[i] != want:
				v.open[i] = move_toward(v.open[i], want, dt / 1.2 if dt > 0 else 1.0)
				_gate(v, i)
	if not v.seen: # nothing more to do for a unit that nobody sees
		v.y = NAN
		return
	var foot: bool = e.type == "tank" or e.type == "robot" or e.type == "soldiers"
	var b := Basis(Vector3.UP, -v.a)
	if foot and ground_y(v.x, v.z) > Sea.Y + 0.12:
		v.land = true
		var p := Vector2(v.x, v.z)
		if p.distance_squared_to(v.at) > 0.04 or is_nan(v.y): # the slope under the unit
			v.at = p
			var c := cos(v.a) * 2.4
			var s := sin(v.a) * 2.4
			var want := Vector2(ground_y(p.x + c, p.y + s) - ground_y(p.x - c, p.y - s), ground_y(p.x - s, p.y + c) - ground_y(p.x + s, p.y - c)).clampf(-3.0, 3.0) / 4.8
			var g := maxf(ground_y(p.x, p.y), 0.0)
			var k := 1.0 if is_nan(v.y) else 1.0 - exp(-dt * 10.0)
			v.tilt = v.tilt.lerp(want, k)
			v.y = g if is_nan(v.y) else lerpf(v.y, g, minf(1.0, k * 2.0))
		if e.type == "robot":
			b *= Basis(Vector3.RIGHT, sin(time * 9.0 + e.id) * 0.13 if e.v > 0.1 else 0.0)
		else:
			b *= Basis(Vector3(0, 0, 1), atan(v.tilt.x)) * Basis(Vector3.RIGHT, -atan(v.tilt.y))
	else:
		v.land = false
		var h: Array = AFLOAT.get(e.type, [3.0, 1.8])
		var L: float = h[0] * 0.8
		var W: float = h[1]
		var c := cos(v.a)
		var s := sin(v.a)
		var bow := sea.wave(v.x + c * L, v.z + s * L)
		var stern := sea.wave(v.x - c * L, v.z - s * L)
		var rt := sea.wave(v.x - s * W, v.z + c * W)
		var lf := sea.wave(v.x + s * W, v.z - c * W)
		var big: bool = e.type == "carrier"
		var ty := (bow + stern + rt + lf) * (0.10 if big else 0.22) - (0.9 if e.type == "tank" else 0.0)
		v.y = ty if is_nan(v.y) else lerpf(v.y, ty, 1.0 - exp(-dt * (3.0 if big else 9.0)))
		var fast := clampf(e.v / 19.0, 0, 1)
		var tl := Vector2((bow - stern) / (2 * L) * (0.7 if big else 0.8) + (0.0 if big else fast * 0.035), (rt - lf) / (2 * W) * (0.10 if big else 0.6))
		if big: # a slow roll, and the ship leans out of a turn
			tl.y += sin(time * 0.42) * 0.006 * sea.swell - e.rud * fast * 0.028
		v.tilt = v.tilt.lerp(tl, 1.0 if dt == 0 else 1.0 - exp(-dt * (1.5 if big else 5.0)))
		b *= Basis(Vector3(0, 0, 1), v.tilt.x) * Basis(Vector3.RIGHT, v.tilt.y)
	v.n.transform = Transform3D(b, Vector3(v.x, v.y, v.z))
	if decks and v.e == sim.sides[0].carrier:
		_gear(v, dt)
	if v.gun:
		v.ta = e.ta if e.live else e.pta + Rules.turn_diff(e.pta, e.ta) * alpha
		_gun(v, dt)
	if v.cargo:
		v.cargo.visible = e.load > 1
	_turn(v, dt, 1.0)
	if e.type == "carrier" and e.side == 0:
		for o in v.n.get_children():
			if o is OmniLight3D:
				var under: bool = o.light_cull_mask == 2 # under the flight deck they shine by day too, when somebody is near
				o.light_energy = maxf(night * 3.0, 1.5) if under else night * 3.0
				o.visible = quality > 0 and (night > 0.03 or under and camera and not ROOM.has_point(v.n.transform.affine_inverse() * camera.global_position) and camera.global_position.distance_squared_to(v.n.position) < 14400.0)
	if dt <= 0 or not show:
		return
	if e.type == "soldiers": # no dust like a tank, and no fire
		return
	if v.land and e.v > 1 and _every(v, dt * e.v * 0.3):
		fx.dust(v.n.transform * Vector3(-2.6, 0.4, 1.6 if randf() < 0.5 else -1.6), 1.1, 0x9c9078)
	if e.hp < e.hp_max * 0.4 and e.type != "robot":
		if e.type == "carrier":
			_carrier_fire(v, e, dt)
		elif randf() < dt * 7:
			var p := v.n.transform * Vector3(-1, 2.4, 0)
			fx.smoke(p, 0.7 * v.size, 2.4)
			if e.hp < e.hp_max * 0.22 and randf() < 0.7:
				fx.fire(p, 0.8 * v.size)
	elif e.type == "carrier":
		_carrier_fire(v, e, dt)


## The equipment of the ship of the player. When the gun changes, its model and its numbers change too.
func _gear(v: View, dt: float) -> void:
	decks.calm = calm
	decks.sync(dt, v.n.transform, camera.global_position if camera else v.n.position, fx, time)
	if not decks.changed:
		return
	decks.changed = false
	v.gun.visible = not decks.gun.is_empty()
	if v.gun.visible:
		v.gun.mesh = decks.gun.mesh
		v.m.gun_at = decks.gun.at
		v.m.gun_y = decks.gun.gun_y
		v.m.muzzle = decks.gun.muzzle


func _gate(v: View, i: int) -> void: # the door comes down first, then the ramp slides out
	var k: float = v.open[i]
	v.gates[i].transform = CargoShip.gate_xf(i, smoothstep(0.0, 0.8, k))
	v.ramps[i].transform = CargoShip.ramp_xf(smoothstep(0.6, 1.0, k))


## A tank or boat on the ramp of a side door. A boat is drawn smaller in the ship, or its mast would go through the deck.
func _over_ramp(v: View, e: Variant, dt: float) -> void:
	var c: View = _views.get(sim.sides[e.side].carrier.id)
	if not c or not v.seen:
		return
	var d := Vector2(v.x - c.x, v.z - c.z).rotated(-c.a)
	var out := absf(d.y)
	var boat: bool = e.type != "tank"
	var k := smoothstep(17.0, 22.0, out) # 1: it swims
	var small := lerpf(0.5, 1.0, smoothstep(11.0, 23.0, out)) if boat else 1.0
	var y := (c.n.transform * Vector3(d.x, maxf(CargoShip.ramp_y(out), -1.0) + (1.3 * small if boat else 0.0), d.y)).y
	var tilt := -atan(CargoShip.ramp_y(2.0) - CargoShip.ramp_y(3.0)) if out < 11.0 else -0.4 * smoothstep(11.0, 14.0, out) * (1.0 - smoothstep(15.0, 20.0, out))
	if (d.y > 0) != (sin(v.a - c.a) > 0): # it comes in, nose first
		tilt = -tilt
	v.y = lerpf(y, sea.wave(v.x, v.z) * 0.8 - (0.0 if boat else 0.9), k)
	v.tilt = Vector2.ZERO
	v.at = Vector2(1e9, 0)
	v.land = false
	v.n.transform = Transform3D((Basis(Vector3.UP, -v.a) * Basis(Vector3(0, 0, 1), tilt)).scaled_local(Vector3.ONE * small), Vector3(v.x, v.y, v.z))
	if v.gun:
		v.ta = v.a
		_gun(v, dt)
	if v.cargo:
		v.cargo.visible = e.load > 1
	if dt > 0 and k > 0.0 and k < 1.0 and _every(v, dt * 14.0): # it splashes into the water
		fx.puff(Vector3(v.x, 0, v.z) + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), Vector3(0, 4, 0), 0.6, 0.6, 0xeaf6f6, 0.8, 10)


func _every(v: View, k: float) -> bool:
	v.smoke += k
	if v.smoke > 1:
		v.smoke = 0
		return true
	return false


func _carrier_fire(v: View, e: Variant, dt: float) -> void:
	if e.v > 1 and randf() < dt * 5: # funnel
		fx.smoke(v.n.transform * v.m.funnel, 0.75, 3.2, 0x5f6162)
	if e.side == 1 and TorpedoRules.smokes(sim) and randf() < dt * 30: # she breaks off, and hides behind smoke
		fx.smoke(v.n.transform * Vector3(randf_range(-52, -20), 4.0, randf_range(-14, 14)), 3.6, 6.0, [0x55585a, 0x66696b, 0x777b7d][randi() % 3])
	for k: String in v.m.fires:
		if e.sys.has(k) and e.sys[k].out and randf() < dt * 9:
			var p: Vector3 = v.n.transform * (v.m.fires[k] + Vector3(randf_range(-3, 3), 0, 0.0 if k == "radar" else randf_range(-4, 4)))
			fx.smoke(p, 1.6, 3.2)
			if randf() < 0.6:
				fx.fire(p, 1.5)
	if e.hp < e.hp_max * 0.35 and randf() < dt * 16:
		var p: Vector3 = v.n.transform * (v.m.burns + Vector3(randf_range(-8, 8), 0, randf_range(-3, 3)))
		fx.fire(p, 2.0)
		fx.smoke(p + Vector3(0, 3, 0), 2.2, 4.0, 0x2f2c2b)


func _gun(v: View, dt: float) -> void:
	v.rec = maxf(0.0, v.rec - dt * 4.0)
	var d := _shown_turn(v)
	var back: float = v.rec * v.rec * (1.3 if v.size > 2 else 0.6)
	v.gun.transform = Transform3D(Basis(Vector3.UP, -d), v.m.gun_at - Vector3(cos(d), 0, sin(d)) * back)


## The turret against the ship. The house stands behind the gun of the player: it does not turn so far.
func _shown_turn(v: View) -> float:
	var far: float = v.m.get("turn", 0.0)
	return clampf(Rules.turn_diff(v.a, v.ta), -far, far) if far else v.ta - v.a


func _turn(v: View, dt: float, want: float) -> void:
	v.turn = move_toward(v.turn, want, dt * 0.7)
	for i in v.spin.size():
		var s: Dictionary = v.m.spin[i]
		v.spin[i].rotate_object_local(s.axis, s.speed * v.turn * dt)


func _fly(v: View, e: Variant, alpha: float, dt: float, show: bool) -> void:
	var c: View = _views.get(sim.sides[e.side].carrier.id) if sim.sides[e.side].carrier else null
	var gear: float = Models.GEAR[e.type]
	if e.deck and c:
		v.lift = move_toward(v.lift, 0.0 if e.below and e.ph == "" else 1.0, dt * 0.8 if dt > 0 else 1.0)
		var d := Vector2(v.x - c.x, v.z - c.z).rotated(-c.a)
		var drop := v.off
		var y: float = Rules.deck(e.side).y + gear - (1.0 - v.lift) * 7.0
		if v.was == 2: # just landed: go down softly, with smoke at the wheels
			drop = v.n.position.y - (c.n.transform * Vector3(d.x, y, d.y)).y
		v.was = 1
		v.off = drop * exp(-dt * 7.0)
		v.climb = lerpf(v.climb, 0.05 * v.off, 1.0 - exp(-dt * 6.0))
		v.bank = lerpf(v.bank, 0.0, 1.0 - exp(-dt * 6.0))
		v.n.transform = c.n.transform * Transform3D(Basis(Vector3.UP, -(v.a - c.a)) * Basis(Vector3(0, 0, 1), v.climb) * Basis(Vector3.RIGHT, v.bank), Vector3(d.x, y + v.off, d.y))
		v.y = v.n.position.y
		show = show and v.lift > 0.02
		_turn(v, dt, 1.0 if e.ph != "" and e.ph != "park" else 0.0)
		if dt > 0 and show:
			if e.ph == "stop" and v.ph != "stop":
				for i in 8:
					fx.puff(v.n.transform * Vector3(-1.0 - i * 0.5, -1.4, 1.2 if i % 2 else -1.2), Vector3(randf_range(-1, 1), 1.0, randf_range(-1, 1)), 0.35, 0.9, 0xc9c9c4, 1.8, 0, Color(0, 0, 1, 0.6))
			if e.ph == "run" and e.type == "striker":
				fx.puff(v.n.transform * Vector3(-4.6, 0, 0), v.n.transform.basis.x * -9.0, 0.4, 0.22, 0xffa050, 0.3, 0, Color(2.5, 0, 0, 0))
		v.ph = e.ph
	else:
		var want: float = e.alt if e.live and not e.ride else lerpf(e.palt, e.alt, alpha)
		if e.ride and c: # straight up or down: near the deck it moves with the ship
			var deck := Rules.deck(e.side)
			var d := Vector2(v.x - c.x, v.z - c.z).rotated(-c.a)
			want = lerpf((c.n.transform * Vector3(d.x, deck.y + gear, d.y)).y + want - deck.alt, want, smoothstep(2.0, 14.0, want - deck.alt))
		if is_nan(v.y) or v.was == 0:
			v.off = 0.0
		elif v.was == 1:
			v.off = v.y - want
		v.was = 2
		v.ph = ""
		v.lift = 1.0
		v.off *= exp(-dt * 1.6)
		var y := want + v.off
		# lean into the turn, nose up and down with the way it flies
		if dt > 0:
			var rate: float = Rules.turn_diff(e.pa, e.a) / Rules.DT
			if e.live:
				rate = Rules.turn_diff(v.tilt.x, v.a) / dt
			v.tilt.x = v.a
			var lifter: bool = e.type == "lifter"
			var bank := clampf(rate * (0.28 if lifter else 0.75), -1.0, 1.0)
			var vy := (y - v.y) / dt if not is_nan(v.y) else 0.0
			var climb := clampf(atan2(vy, maxf(18.0, e.v)), -0.6, 0.6) * 0.85
			if e.ride:
				climb = 0.07 if e.plane else 0.0
				bank = 0.0
				if show and e.plane and want < 26.0 and randf() < dt * 22: # the jets blow on the deck
					var turn := randf() * TAU
					fx.puff(Vector3(v.x, Rules.deck(e.side).y + 0.6, v.z) + Vector3(cos(turn), 0, sin(turn)) * 2.5, Vector3(cos(turn) * 9, 0.6, sin(turn) * 9), 0.45, 0.7, 0xd5d8d6, 1.2, 0, Color(0, 0, 1.5, 0))
			elif lifter:
				climb = -clampf(e.v / 40.0, 0, 1) * 0.16
			var gust: float = maxf(0.0, sky.now.get("wind", 0.0) - 0.5) * 0.16
			v.bank = lerpf(v.bank, bank + sin(time * 2.3 + e.id) * gust, 1.0 - exp(-dt * 4.0))
			v.climb = lerpf(v.climb, climb, 1.0 - exp(-dt * 4.0))
		v.y = y
		v.n.transform = Transform3D(Basis(Vector3.UP, -v.a) * Basis(Vector3(0, 0, 1), v.climb) * Basis(Vector3.RIGHT, v.bank), Vector3(v.x, y, v.z))
		_turn(v, dt, 1.0)
		if dt > 0 and show:
			if e.type == "striker" and _every(v, dt * 14.0):
				fx.puff(v.n.transform * Vector3(-4.4, 0, 0), v.n.transform.basis.x * -6.0, 0.24, 0.8, 0xcdd2d2, 1.8, 0, Color(0, 0, 1, 0.3))
			if absf(v.bank) > 0.6 and e.type != "lifter" and randf() < dt * 24:
				for s: float in [-5.2, 5.2]:
					fx.puff(v.n.transform * Vector3(-1.8, 0.1, s), Vector3.ZERO, 0.17, 0.8, 0xe9eef0, 1.6)
			if e.type == "lifter" and randf() < dt * 26:
				var g := ground_y(v.x, v.z)
				if y - g < 15:
					var a := randf() * TAU
					fx.puff(Vector3(v.x + cos(a) * 6, g + 0.7, v.z + sin(a) * 6), Vector3(cos(a) * 10, 0.8, sin(a) * 10), 0.7, 0.9, 0xb5a888 if g > 0 else 0xe8f0f0, 1.2, 0, Color(0, 0, 1.5, 0))
			if e.hp < e.hp_max * 0.4 and randf() < dt * 14:
				fx.smoke(Vector3(v.x, y, v.z), 0.6, 1.8)
	v.n.visible = show
	if v.lamps:
		v.lamps.visible = not e.deck or e.ph != ""
	if v.sling:
		v.sling.visible = e.slung != null and not e.deck
		if v.sling.visible and v.sling.get_child_count() < 2:
			var t := Models.get_model(e.slung.type, e.side, e.slung.kit)
			_part(v.sling, t.body)
			if t.has("gun"):
				_part(v.sling, t.gun)


func _missile(e: Variant, alpha: float, dt: float) -> void:
	var v: View = _views.get(e.id)
	var fish: bool = e.kind == "torp"
	if not v:
		v = _view(e)
		v.y = 0.0 if fish else 14.0
		var tube: Variant = decks.lid_top() if decks and e.side == 0 and not fish else null
		if tube != null: # the picture starts at the launcher, the rules in the middle of the ship
			v.fall = carrier_xf() * (tube as Vector3) - Vector3(e.x, e.alt, e.z)
			v.y = e.alt + v.fall.y
			v.gone = 0.001
	v.e = e
	v.x = lerpf(e.px, e.x, alpha)
	v.z = lerpf(e.pz, e.z, alpha)
	v.a = _ang(e, alpha)
	v.seen = e.side == 0 or _sees_all or sim.visible(e)
	v.n.visible = v.seen and not _hidden.has(e.id)
	var y := 0.35 - 0.6 + sea.wave(v.x, v.z) * 0.5
	if not fish:
		y = e.alt if e.live else lerpf(e.palt, e.alt, alpha)
		if y <= 0.0: # the rules give no height: fly low, and down at the target
			var t: Variant = sim.by_id.get(e.aim if e.aim else e.order.get("target", 0))
			var want := 30.0
			if t:
				want = minf(42.0, 5.0 + maxf(0.0, Rules.dist(e.x, e.z, t.x, t.z) - 20.0) * 0.45)
			y = v.y + clampf(want - v.y, -40.0 * dt, 22.0 * dt)
		if v.gone > 0.0: # up out of its tube first
			v.gone += dt
			var k := exp(-v.gone * 1.5)
			v.x += v.fall.x * k
			v.z += v.fall.z * k
			y += v.fall.y * k + 16.0 * k * (1.0 - exp(-v.gone * 3.0))
			if v.gone > 4.0:
				v.gone = 0.0
		if dt > 0:
			v.climb = lerpf(v.climb, atan2(y - v.y, 75.0 * dt), 1.0 - exp(-dt * 8.0))
	v.y = y
	var f := Vector3(cos(v.a), 0, sin(v.a))
	v.n.transform = Transform3D(Basis(Vector3.UP, -v.a) * Basis(Vector3(0, 0, 1), v.climb), Vector3(v.x, y, v.z))
	if dt <= 0 or not v.n.visible:
		return
	if fish:
		v.smoke -= dt
		if v.smoke < 0:
			v.smoke = 0.08
			fx.puff(Vector3(v.x, 0.05, v.z) - f * 5.0 + Vector3(-f.z, 0, f.x) * randf_range(-0.7, 0.7), Vector3.ZERO, 1.7, 5.5, 0xf4f9f9, 0.3, 0, Fx.FLAT)
			fx.puff(Vector3(v.x, 0.1, v.z) - f * 3.0, Vector3(0, 2, 0), 0.45, 0.5, 0xffffff, 0.8, 6)
	else:
		v.smoke += dt * 40.0
		while v.smoke > 1:
			v.smoke -= 1
			var p := v.n.position - v.n.transform.basis.x * (4.0 + randf() * 2.0)
			fx.puff(p, -f * 3.0, 0.55, 2.0, 0xd9d6cc, 2.0, 0, Color(0, 0, 1, 0.5))
			fx.puff(p + f * 0.8, -f * 6.0, 0.6, 0.1, 0xffb347, 0.1, 0, Fx.GLOW)


## The place of a building. A trench lies on the slope of the ground, all others stand straight.
func _stand(type: String, x: float, z: float, a: float) -> Transform3D:
	var at := Vector3(x, ground_y(x, z) + 0.1, z)
	var turn := Basis(Vector3.UP, -a)
	if type != "trench":
		return Transform3D(turn, at)
	var f := Vector2.from_angle(a)
	var along := Vector3(-f.y * 18.0, ground_y(x - f.y * 9.0, z + f.x * 9.0) - ground_y(x + f.y * 9.0, z - f.x * 9.0), f.x * 18.0).normalized()
	var ahead := Vector3(f.x * 6.0, ground_y(x + f.x * 3.0, z + f.y * 3.0) - ground_y(x - f.x * 3.0, z - f.y * 3.0), f.y * 6.0).normalized()
	var up := along.cross(ahead).normalized()
	at.y = maxf(at.y, (ground_y(x - f.y * 9.0, z + f.x * 9.0) + ground_y(x + f.y * 9.0, z - f.x * 9.0)) * 0.5 - 0.3)
	return Transform3D(Basis(up.cross(along).normalized(), up, along), at)


## A see-through building at the place that the player points at. ghost: {type, x, z, a, ok}, or empty.
func _show_ghost() -> void:
	var key: String = ghost.get("type", "")
	if key != _ghost_type:
		_ghost_type = key
		if _ghost:
			_ghost.queue_free()
			_ghost = null
		if key != "":
			_ghost = Node3D.new()
			var m := Models.get_model(key, 0, {"pump": "steel", "house": "0"}.get(key, ""))
			for part: String in ["body", "gun"]:
				if m.has(part):
					var i := _part(_ghost, m[part], m.gun_at if part == "gun" else Vector3.ZERO)
					i.material_override = _ghost_mat
					i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_root.add_child(_ghost)
	if _ghost == null:
		return
	_ghost_mat.albedo_color = Color(0.36, 0.95, 0.9, 0.5) if ghost.ok else Color(1.0, 0.3, 0.22, 0.5)
	_ghost.transform = _stand(key, ghost.x, ghost.z, ghost.a if key in FIELD else 0.0)


func _building(v: View, e: Variant, alpha: float, dt: float) -> void:
	v.e = e
	v.seen = e.side == 0 or e.known or _sees_all
	v.n.visible = v.seen
	if is_nan(v.y): # first time
		var q: IslandMesh = isles.get(e.island)
		v.y = ground_y(e.x, e.z) + 0.1
		v.x = e.x
		v.z = e.z
		v.a = e.a if e.type in FIELD else 0.0 if v.gun or not q else atan2(q.cz - e.z, q.cx - e.x)
		v.n.transform = _stand(e.type, e.x, e.z, v.a)
		if land:
			for c in SiteRules.circles(e.type, e.x, e.z, v.a):
				land.clear(c.x, c.y, c.z + 1.0)
		if e.prog < 1:
			v.scaf = _part(v.n, Models.get_model("scaffold").body)
			v.scaf.visible = e.type != "trench"
			v.scaf.scale = Vector3(0.75, 1, 0.75) if e.type == "house" else Vector3.ONE
			v.body.material_override = _cut
	if not v.seen:
		return
	if v.scaf:
		if e.prog >= 1:
			v.scaf.queue_free()
			v.scaf = null
			v.body.material_override = Models.material()
			for i in 14:
				fx.dust(v.n.position + Vector3(randf_range(-7, 7), 0.6, randf_range(-7, 7)), 2.0)
		else:
			var top := v.body.mesh.get_aabb().end.y
			v.body.set_instance_shader_parameter("cut", 0.4 + e.prog * top)
			v.scaf.scale.y = clampf(0.35 + e.prog * 0.9, 0.35, 1.0)
	if v.flash > 0:
		v.flash -= dt
		_param(v, "flash", 0.28 if v.flash > 0 else 0.0)
	v.ta = e.ta
	if v.gun:
		v.gun.visible = e.prog >= 1
		v.ta = e.pta + Rules.turn_diff(e.pta, e.ta) * alpha
		_gun(v, dt)
	if dt <= 0:
		return
	if e.prog < 1:
		if randf() < dt * 6:
			fx.dust(v.n.position + Vector3(randf_range(-7, 7), 0.6, randf_range(-7, 7)), 1.5)
		if randf() < dt * 3: # welding
			var p := v.n.position + Vector3(randf_range(-5, 5), 1.0 + e.prog * 7.0, randf_range(-5, 5))
			for i in 4:
				fx.puff(p, Vector3(randf_range(-3, 3), randf_range(1, 4), randf_range(-3, 3)), 0.12, 0.5, 0xbfe4ff, 0, 12, Color(4, 0, 0, 0))
		return
	if e.type == "house" and randf() < dt * 0.8:
		fx.smoke(v.n.transform * Vector3(-1.8, 7.4 if e.id % 3 != 1 else 9.0, 1.3), 0.4, 4.0, 0xc9cbca)
	elif e.type == "factory" and randf() < dt * (4.0 if e.queue.size() else 0.8):
		fx.smoke(v.n.transform * Vector3(-5.4 if randf() < 0.5 else -3.5, 12, -4.1), 1.0, 4.0, 0x8b8f92)
	elif e.type == "pump" and v.n.position.distance_squared_to(camera.global_position if camera else Vector3.ZERO) < 640000.0 and randf() < dt * 2.0:
		var r := v.m
		if sim.island(e.island).res == "steel":
			fx.smoke(v.n.transform * Vector3(4.2, 11.6, -3.2), 0.9, 4.0, 0x7d7a78)
		elif sim.island(e.island).res == "fuel":
			fx.fire(v.n.transform * Vector3(5.8, 12.8, 5.0), 0.7)
	if e.hp < e.hp_max * 0.5 and randf() < dt * 8:
		var p := v.n.position + Vector3(randf_range(-2, 2), 7, randf_range(-2, 2))
		fx.smoke(p, 1.6, 3.6)
		if e.hp < e.hp_max * 0.28:
			fx.fire(p - Vector3(0, 1, 0), 1.6)


## Smoke, fire and steam of the landmarks.
func _vents(mark: Landmarks, dt: float, cam: Vector3) -> void:
	if dt <= 0.0 or cam.distance_squared_to(mark.position) > 640000.0:
		return
	for q: Array in mark.vents:
		if q[1] == "fire":
			if randf() < dt * 7.0:
				fx.fire(q[0], q[2])
		elif randf() < dt * 2.5 * fx.level:
			fx.smoke(q[0], 0.9 * q[2], 5.0, 0xe4e8e8 if q[1] == "steam" else 0x6f7072)
	for at in mark.hearths:
		if randf() < dt * 1.2 * fx.level:
			fx.smoke(at, 0.4, 4.0, 0xc9cbca)


func _islands(dt: float) -> void:
	for d: Dictionary in _isl_nodes.values():
		var is_: Variant = d.is
		var s: int = 2 if is_.known == null or is_.known < 0 else is_.known
		if d.side != s:
			d.side = s
			d.cmd.mesh = Models.get_model("command", s).body
		# the flag goes down while somebody takes the island, and comes up in the new colour
		var cap: float = is_.cap if is_.cap_side >= 0 and is_.cap_side != s else 0.0
		var col: Color = FLAG[is_.cap_side] if cap > 0.5 else FLAG[s]
		d.raise = move_toward(d.raise, absf(1.0 - 2.0 * cap) if cap > 0 else 1.0, dt * 0.6 if dt > 0 else 1.0)
		d.flag.position = Vector3(0, 4.5 + 12.5 * d.raise, 0)
		d.flag.rotation.y = -0.38
		if d.get("col") != col:
			d.col = col
			d.flag.set_instance_shader_parameter("cloth", col)
		if cap > 0.02 and dt > 0 and randf() < dt * 3:
			var a := randf() * TAU
			fx.dust(d.cmd.position + Vector3(cos(a) * 8, 0.6, sin(a) * 8), 1.2)


# ---------- the end of things ----------

func _param(v: View, k: String, x: float) -> void:
	var all: Array = [v.body, v.gun, v.shell, v.house] + v.gates
	if decks and is_instance_valid(decks) and decks.get_parent() == v.n:
		all += decks.nodes
	for m: MeshInstance3D in all:
		if m:
			m.set_instance_shader_parameter(k, x)


func _wreck(v: View) -> void:
	_views.erase(v.id)
	_hidden.erase(v.id)
	v.gone = 0.0
	v.n.visible = v.seen
	if v.e.type == "soldiers":
		people.lost(v.id, v)
		if v.land: # no boat here that could sink
			_drop(v)
			return
	if v.foam and (v.e.type == "tank" or v.e.type == "soldiers"):
		v.foam.visible = false
	if v.lamps:
		v.lamps.visible = false
	if v.scaf:
		v.scaf.visible = false
	_param(v, "burn", 1.0 if v.size < 2 else 0.35)
	_param(v, "flash", 0.0)
	if v.sling:
		v.sling.visible = false
	v.fall = v.n.transform.basis.x * maxf(8.0, v.e.v) * 0.7
	_wrecks.append(v)


func _sink(v: View, dt: float) -> void:
	v.gone += dt
	var t := v.gone
	var e: Variant = v.e
	if dt <= 0:
		return
	if e.kind == "building":
		v.n.position.y = v.y - minf(1.0, t * 0.9) * v.body.mesh.get_aabb().end.y * 0.62 # it falls together
		v.n.rotation = Vector3(0.10, -v.a, 0.12) * minf(1.0, t * 1.4) + Vector3(0, -v.a * maxf(0.0, 1.0 - t * 1.4), 0)
		if t < 16 and randf() < dt * 9 * (1.0 - t / 16):
			var p := Vector3(v.x + randf_range(-4, 4), v.y + 2.5, v.z + randf_range(-4, 4))
			fx.smoke(p, 1.8, 3.6)
			if t < 9:
				fx.fire(p, 1.8)
		if t > 22:
			v.n.position.y -= (t - 22) * 1.2
		v.done = t > 28
	elif e.type == "carrier":
		_sink_carrier(v, t, dt)
	elif AIR.has(e.type) and v.was == 2 and not v.land:
		v.fall.y -= 14.0 * dt
		v.n.position += v.fall * dt
		v.n.basis = v.n.basis.orthonormalized() * Basis(Vector3.RIGHT, dt * 3.2) * Basis(Vector3(0, 0, 1), -dt * 0.7)
		if randf() < dt * 40:
			fx.smoke(v.n.position, 0.9, 2.0)
			fx.fire(v.n.position, 0.9)
		var g := ground_y(v.n.position.x, v.n.position.z)
		if v.n.position.y < g + 0.6:
			if g > 0:
				fx.boom(v.n.position, 1.3)
			else:
				fx.splash(v.n.position.x, v.n.position.z, 1.6)
			v.done = true
	elif v.land:
		if t < 12 and randf() < dt * 10 * (1.0 - t / 12):
			var p := v.n.position + Vector3(randf_range(-0.8, 0.8), 2, randf_range(-0.8, 0.8))
			fx.smoke(p, 1.0, 2.8)
			if t < 8:
				fx.fire(p, 1.1)
		if v.gun and t < 0.7: # the turret jumps off
			v.gun.position.y += (6.0 - t * 17.0) * dt
			v.gun.rotate_object_local(Vector3.RIGHT, dt * 0.9)
		if t > 18:
			v.n.position.y -= dt * 0.6
		v.done = t > 24
	else: # boats, and tanks in the water
		v.n.position.y -= dt * (0.25 + t * 0.12)
		v.n.basis = v.n.basis.orthonormalized() * Basis(Vector3(0, 0, 1), dt * 0.09) * Basis(Vector3.RIGHT, dt * 0.13)
		if t < 6 and e.type != "soldiers" and randf() < dt * 12:
			var p := v.n.position + Vector3(0, 3, 0)
			fx.smoke(p, 1.1, 2.6)
			if p.y > 1:
				fx.fire(p, 1.1)
		if randf() < dt * 5:
			fx.puff(Vector3(v.x + randf_range(-4, 4), 0.1, v.z + randf_range(-4, 4)), Vector3.ZERO, 2.0, 2.0, 0xe8f0f0, 0.8, 0, Fx.FLAT)
		v.done = t > 9


func _sink_carrier(v: View, t: float, dt: float) -> void:
	const SINK := 20.0
	var k := minf(1.0, t / SINK)
	var d := 1.0 if v.side else -1.0
	var f := Vector3(cos(v.a), 0, sin(v.a))
	var m := minf(t, 6.0) * 1.2
	v.n.transform = Transform3D(Basis(Vector3.UP, -v.a) * Basis(Vector3(0, 0, 1), 0.34 * k * k) * Basis(Vector3.RIGHT, d * (0.12 * minf(1.0, t / 4) + 0.5 * k * k)),
		Vector3(v.x + f.x * m, -2.0 * minf(1.0, t / 5) - 66.0 * pow(k, 3.3), v.z + f.z * m))
	if t < SINK:
		for p: Vector3 in [Vector3(-26, -5, 1), Vector3(-4, 6, 0.35), Vector3(14, -4, 1.3), Vector3(32, 3, 0.45)]:
			var q := v.n.transform * Vector3(p.x + randf_range(-5, 5), Rules.deck(v.side).y + 1.5, p.y + randf_range(-3, 3))
			if q.y > 0.5:
				if randf() < dt * 16 * p.z:
					fx.fire(q, 2.8)
				if randf() < dt * 10 * p.z:
					fx.smoke(q + Vector3(0, 4, 0), 3.0, 5.0, 0x2f2c2b)
			elif randf() < dt * 8:
				fx.splash(q.x, q.z, 0.5)
	if k > 0.2 and k < 1.0 and randf() < dt * 10:
		var a := randf_range(-45, 45)
		var b := randf_range(-17, 17)
		fx.puff(Vector3(v.x + f.x * a - f.z * b, 0.1, v.z + f.z * a + f.x * b), Vector3.ZERO, 5.0, 3.4, 0xe8f0f0, 0.3, 0, Fx.FLAT)
	if t < 11 and randf() < dt * 0.55:
		fx.boom(v.n.transform * Vector3(randf_range(-35, 35), 13, randf_range(-6, 6)), randf_range(2.2, 3.8))
	v.done = t > SINK + 1


# ---------- events ----------

func _near(p: Vector3) -> float: # how strong the camera feels it: 0 to 1
	return maxf(0.0, 1.0 - p.distance_to(camera.global_position) / 500.0) if camera else 0.0


## Hits on the ship: full strength on board, and none far away with a tank or a plane.
func _on_ship(p: Vector3) -> float:
	return clampf(1.0 - (p.distance_to(camera.global_position) - 60.0) / 440.0, 0.0, 1.0) if camera else 0.0


func _boom(p: Vector3, s: float) -> void:
	if land:
		land.blast(p, s)
	fx.boom(p, s)
	if s > 1.5:
		shake = maxf(shake, minf(1.5, s * 0.3) * _near(p))


func _muzzle_of(v: View) -> Vector3:
	var g: Vector3 = v.m.get("gun_at", Vector3.ZERO)
	var p := v.n.transform * Vector3(g.x, v.m.get("gun_y", 2.0), g.z)
	var a := v.a + _shown_turn(v)
	return p + Vector3(cos(a), 0, sin(a)) * (v.m.get("muzzle", 2.0) as float)


func _middle(v: View) -> Vector3:
	var up: float = {"carrier": 9.0, "tower": 6.0, "factory": 5.0, "pump": 5.0, "flak": 4.0, "house": 3.0, "trench": 1.0, "soldiers": 1.1}.get(v.e.type, 0.0 if AIR.has(v.e.type) or v.e.kind == "missile" else 1.8)
	return v.n.position + Vector3(0, up, 0)


func event(e: Dictionary) -> void:
	match e.type:
		"nature":
			nature.event(e)
		"shot":
			_shot(e)
		"shell":
			_shell(e)
		"hit":
			var v: View = _views.get(e.id)
			if v:
				_flash(v)
		"dead":
			_dead(e)
		"burst":
			var v: View = _views.get(e.id)
			var y := v.y if v else 6.0
			if not v or v.seen:
				_boom(Vector3(e.x, maxf(1.5, y - 1.0), e.z), 3.4)
		"flares":
			var c: View = _views.get(sim.sides[e.side].carrier.id)
			if c and c.seen:
				for i in 26:
					var a := i / 26.0 * TAU
					var q := randf_range(12, 26)
					fx.puff(c.n.transform * (c.m.flares as Vector3), Vector3(cos(a) * q, randf_range(12, 20), sin(a) * q), 0.7, randf_range(1.6, 2.6), 0xffe9b0 if i % 3 else 0xffffff, 0.1, 9, Color(5, 0, 0.6, 0.3))
				fx.light(c.n.transform * (c.m.flares + Vector3(0, 13, 0)), 8, 160, Color(1, 0.9, 0.7))
		"splash":
			if ground_y(e.x, e.z) < 0:
				fx.splash(e.x, e.z, 1.4 if e.get("hits") else 1.0)
			else:
				_boom(Vector3(e.x, ground_y(e.x, e.z), e.z), 1.8)
		"impact":
			_impact(e)
		"torpedo", "noise":
			var c2: View = _views.get(sim.sides[e.get("side", 0)].carrier.id)
			if e.has("x"):
				fx.splash(e.x, e.z, 1.0)
			elif c2 and c2.seen:
				var p := c2.n.transform * Vector3(20, 0, -16)
				fx.splash(p.x, p.z, 1.0)
			var tubes: Variant = decks.tubes_at() if decks and e.type == "torpedo" and e.get("side", 0) == 0 and e.has("x") else null
			if tubes != null and c2: # it jumps out of its tube into the water
				var a := c2.n.transform * (tubes as Vector3)
				var way := Vector3(e.x, 0, e.z) - a
				var long := 0.8 + a.y * 0.02
				fx.puff(a, Vector3(way.x / long, way.y / long + 10.0 * long, way.z / long), 0.5, long, 0x9aa0a2, 0, 20)
				for i in 8:
					fx.puff(a, way.normalized() * randf_range(3, 9) + Vector3(randf_range(-2, 2), randf_range(0, 3), randf_range(-2, 2)), 0.5, randf_range(0.6, 1.3), 0xd9dcdc, 1.8, 0, Color(0, 0, 2.0, 0.5))
		"torpend":
			if e.get("kind") != "end":
				var hit: bool = e.get("kind") == "hit"
				fx.splash(e.x, e.z, 3.4 if hit else 2.0)
				_boom(Vector3(e.x, 1, e.z), 3.0 if hit else 1.4)
		"missile":
			var m: View = _views.get(sim.sides[e.get("side", 0)].carrier.id)
			if m and m.seen:
				if decks and m.side == 0 and decks.lid_top() != null:
					m.m.launcher = decks.lid_top()
					decks.open_lid()
				for i in 16:
					fx.puff(m.n.transform * (m.m.launcher as Vector3), Vector3(randf_range(-6, 6), randf_range(1, 9), randf_range(-6, 6)), 1.2, randf_range(1.2, 2.4), 0xd9d6cc, 1.8, 0, Color(0, 0, 1.4, 0.6))
				fx.light(m.n.transform * (m.m.launcher + Vector3(0, 5, 0)), 6, 70)
		"shield":
			var v3: View = _views.get(e.id)
			if v3:
				for i in 12:
					var a := i / 12.0 * TAU
					fx.puff(_middle(v3) + Vector3(cos(a), 0.4, sin(a)) * 8, Vector3(0, 3, 0), 0.5, 0.5, 0x7fe6dc, 0.2, 0, Color(4, 0, 0, 0))
		"launch":
			var u: View = _views.get(e.get("id", -1))
			if u and u.seen:
				fx.splash(u.x, u.z, 0.8)


func _flash(v: View) -> void:
	v.flash = 0.10
	_param(v, "flash", 0.28)


func _shot(e: Dictionary) -> void:
	var f: View = _views.get(e.from)
	if not f:
		return
	var to: View = _views.get(e.get("to", 0) if e.get("to") != null else 0)
	var p: Vector3
	if to and not e.get("aimed"):
		p = _middle(to)
	elif e.get("x") != null:
		p = Vector3(e.x, e.y if e.has("y") else maxf(ground_y(e.x, e.z), 0.0), e.z)
	else:
		return
	if not f.seen and not (to and to.seen):
		return
	var dur: float = e.get("time", 0.2)
	if f.e.type == "soldiers":
		_squad_shot(f, e, p, dur, to)
		return
	if e.get("close") and f.e.type == "carrier": # the small guns of the carrier
		var g: Variant = decks.fire_flak(f.n.transform.affine_inverse() * p) if decks and f.side == 0 else f.m.small_guns[randi() % 3]
		if g == null: # nothing stands there that could fire
			return
		var a := f.n.transform * (g as Vector3)
		for i in 2:
			fx.tracer(a, p + Vector3(randf_range(-3, 3), randf_range(-2, 2), randf_range(-3, 3)), dur * randf_range(0.8, 1.1), 0.22, 14, 0)
		if randf() < 0.4:
			fx.puff(a, Vector3.ZERO, 0.6, 0.07, 0xffd98a, 0.5, 0, Fx.GLOW)
		return
	f.rec = 1.0
	var a2 := _muzzle_of(f)
	if f.e.type == "trench": # one of the soldiers
		a2 = f.n.transform * Vector3(2.3, 1.7, [-7.0, -1.4, 0.0, 1.4, 7.0, 10.0].pick_random())
	var dir := (p - a2).normalized()
	var big: bool = e.get("big", false)
	var kit: String = e.get("kit", f.kit)
	var aa: bool = kit == "aa" or f.e.type == "flak"
	var rocket := kit == "missile" or kit == "rocket"
	var bomb := kit == "bomb"
	var s := 2.2 if f.e.type == "carrier" else 1.3 if big else 0.55 if aa else 1.0
	if f.seen and not _hidden.has(f.id):
		if bomb:
			pass
		elif kit == "torpedo":
			fx.splash(a2.x + dir.x * 3, a2.z + dir.z * 3, 0.6)
		else:
			fx.muzzle(a2, dir, s)
	if kit == "torpedo":
		p.y = 0.0
		var n := maxi(4, int(a2.distance_to(p) / 5))
		for i in n: # a white line in the water
			fx.puff(Vector3(lerpf(a2.x, p.x, float(i) / n), 0.1, lerpf(a2.z, p.z, float(i) / n)), Vector3.ZERO, 1.2, 3.0, 0xf4f9f9, 0.3, 0, Fx.FLAT, dur * i / n)
	elif bomb:
		fx.puff(a2 - Vector3(0, 1, 0), (p - a2) / maxf(dur, 0.1) + Vector3(0, 5.0 * dur, 0), 0.5, dur, 0x23282c, 0, 10)
	elif rocket:
		fx.tracer(a2, p, dur, 0.6, 5, e.get("arc", 3.0), Color(1.0, 0.75, 0.4))
		var n := clampi(int(a2.distance_to(p) / 4), 3, 22)
		for i in n:
			var k := float(i) / n
			fx.puff(a2.lerp(p, k) + Vector3(0, sin(k * PI) * e.get("arc", 3.0), 0), Vector3(0, 0.4, 0), 0.32, 1.1, 0xd9d6cc, 1.8, 0, Color(0, 0, 0, 0.5), dur * k)
	elif aa:
		fx.tracer(a2, p, dur, 0.2, 12, e.get("arc", 0.3), Color(1.0, 0.75, 0.35))
	else:
		fx.tracer(a2, p, dur, 0.34 * s, 8.0 + 4.0 * s, e.get("arc", 1.2 + dur * 2.0))
	if e.get("hand") and f.e.type == "carrier": # the deck gun kicks
		shake = maxf(shake, 0.3 * _on_ship(f.n.position))
	if e.get("hand") or e.get("aimed"): # its "impact" comes later
		return
	_hits.append([time + dur, p, to.id if to else 0, 0.35 if aa else 2.0 if bomb else 1.6 if big or rocket or f.e.type == "carrier" else 0.8, kit])


## Soldiers: short bursts of rifles, a rocket with its white trail, or a bag that somebody throws.
func _squad_shot(f: View, e: Dictionary, p: Vector3, dur: float, to: View) -> void:
	var kit: String = e.get("kit", f.kit)
	var a := people.fire(f.id, p) if f.seen else Vector3.INF
	if a == Vector3.INF: # nobody is drawn there
		a = f.n.transform * Vector3(0, 1.8, 0)
	var dir := (p - a).normalized()
	match kit:
		"rockets":
			fx.muzzle(a, dir, 0.5)
			for i in 4: # the gas behind the tube
				fx.puff(a - dir * 2.0, -dir * randf_range(4, 9) + Vector3(0, randf_range(0, 1.5), 0), 0.4, randf_range(0.5, 1.0), 0xcfc9bb, 1.8, 0, Color(0, 0, 2.4, 0.5))
			fx.tracer(a, p, dur, 0.36, 3, 1.0, Color(1.0, 0.75, 0.4))
			var n := clampi(int(a.distance_to(p) / 3), 3, 16)
			for i in n:
				var k := float(i) / n
				fx.puff(a.lerp(p, k) + Vector3(0, sin(k * PI), 0), Vector3(0, 0.4, 0), 0.22, 0.9, 0xd9d6cc, 1.8, 0, Color(0, 0, 0, 0.5), dur * k)
		"charges":
			dur = maxf(dur, 0.45)
			fx.puff(a, (p - a) / dur + Vector3(0, 7.0 * dur, 0), 0.3, dur, 0x6a5c3e, 0, 14)
		_:
			fx.puff(a, dir * 2.0, 0.28, 0.07, 0xffd98a, 0.5, 0, Fx.GLOW)
			for i in 3:
				fx.tracer(a, p + Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)), dur * (1.0 + i * 0.25), 0.10, 4.0, 0.0, Color(1.0, 0.8, 0.45))
	if not e.get("hand"):
		_hits.append([time + dur, p, to.id if to else 0, {"rockets": 1.5, "charges": 2.4}.get(kit, 0.3), kit])


func _impact(e: Dictionary) -> void: # a shell of the player comes down
	var p := Vector3(e.x, e.y, e.z)
	if e.get("aimed"):
		_aimed(e, p)
	elif e.kit == "aa" or e.kit == "rifles":
		fx.puff(p, Vector3(0, 1, 0), 0.5, 0.15, 0xffc870, 0.8, 0, Fx.GLOW)
		fx.puff(p, Vector3(0, 1.5, 0), 0.4, 0.8, 0x4b4641, 1.6, 0, Fx.SMOKE)
	elif e.kit == "torpedo" or not e.id and p.y < 1.0 and ground_y(p.x, p.z) < 0.0:
		fx.splash(p.x, p.z, 2.2 if e.kit == "torpedo" else 1.6 if e.big else 0.8)
	else:
		_boom(p, 1.8 if e.kit == "bomb" or e.kit == "charges" else 1.2 if e.big else 0.6)


## A shell at the unit that the player drives comes down: on its hull, or as a column of water or earth next to it.
func _aimed(e: Dictionary, p: Vector3) -> void:
	var s := 0.35 if e.kit == "aa" else 1.6 if e.big or e.kit == "missile" or e.kit == "rocket" else 0.8
	if e.id:
		var v: View = _views.get(e.id)
		if v:
			_burst_at(_middle(v), s)
			if s > 0.4:
				_flash(v)
	elif p.y < 1.0 and ground_y(p.x, p.z) < 0.0:
		fx.splash(p.x, p.z, 0.3 if e.kit == "aa" else 1.4 * s)
	else:
		p.y = maxf(p.y, ground_y(p.x, p.z))
		for k in ceili((3.0 if e.kit == "aa" else 14.0) * fx.level): # earth goes up and falls down
			var a := randf() * TAU
			var out := randf_range(0.5, 4.0)
			fx.puff(p, Vector3(cos(a) * out, randf_range(6.0, 13.0), sin(a) * out), randf_range(0.2, 0.5), randf_range(0.8, 1.4), 0x6b5f4e if k % 2 else 0x8d8064, 0.8, 20, Color(0, 0, 0.3, 0.2))
			fx.dust(p + Vector3(cos(a), 0.3, sin(a)) * s, 1.6 * s)
		if e.kit != "aa":
			fx.puff(p + Vector3(0, 0.5, 0), Vector3.ZERO, 0.8 * s, 0.12, 0xffe0a0, 0.8, 0, Fx.GLOW)


func _shell(e: Dictionary) -> void: # a shell of the carrier gun flies high
	var f: View = _views.get(e.from)
	if not f or not f.seen:
		return
	f.rec = 1.0
	var a := _muzzle_of(f)
	var p := Vector3(e.x, maxf(ground_y(e.x, e.z), 0.0), e.z)
	fx.muzzle(a, ((p - a) + Vector3(0, a.distance_to(p) * 0.5, 0)).normalized(), 2.6)
	fx.tracer(a, p, e.get("time", 2.0), 0.7, 12, a.distance_to(p) * 0.22)


func _shells() -> void: # shells that arrive now
	var i := 0
	while i < _hits.size():
		var h: Array = _hits[i]
		if h[0] > time:
			i += 1
			continue
		_hits.remove_at(i)
		var v: View = _views.get(h[2])
		var p: Vector3 = h[1]
		var s: float = h[3]
		var water := ground_y(p.x, p.z) < 0
		if v:
			p = _middle(v) if v.size < 2 else p
			if v.seen and s > 0.4:
				_flash(v)
			if v.e.type == "carrier":
				if v.side == 0:
					shake = maxf(shake, (0.3 + s * 0.3) * _on_ship(v.n.position))
				if randf() < 0.4: # some fall next to the ship
					var q := v.n.transform * Vector3(randf_range(-40, 40), 0, (22.0 + randf() * 12.0) * signf(randf() - 0.5))
					fx.splash(q.x, q.z, 1.0)
				p = v.n.transform * Vector3(randf_range(-38, 34), randf_range(5, 13), randf_range(-9, 9))
		if s >= 0.4 and (not v and water or h[4] == "torpedo"):
			fx.splash(p.x, p.z, s if h[4] != "torpedo" else 2.2)
		else:
			_burst_at(p, s)
			if h[4] == "charges":
				_boom(p, 1.8)


## A shell bursts on a hull or on the ground. s below 0.4: a small one.
func _burst_at(p: Vector3, s: float) -> void:
	if s < 0.4:
		fx.puff(p, Vector3(0, 1, 0), 0.5, 0.15, 0xffc870, 0.8, 0, Fx.GLOW)
		fx.puff(p, Vector3(0, 1.5, 0), 0.4, 0.8, 0x4b4641, 1.6, 0, Fx.SMOKE)
		return
	fx.puff(p, Vector3.ZERO, 0.9 * s, 0.14, 0xffe0a0, 0.8, 0, Fx.GLOW)
	for k in ceili(4 * s * fx.level):
		fx.puff(p, Vector3(randf_range(-7, 7), randf_range(2, 9), randf_range(-7, 7)), 0.2 + 0.1 * s, 0.7, 0x6b5f4e if k % 2 else 0xffa445, 0, 20, Color(0 if k % 2 else 2, 0, 0, 0))
	for k in ceili(2 * s):
		fx.smoke(p, 0.7 * s, 1.6, 0x57524c)
	if s > 1:
		fx.light(p + Vector3(0, 3, 0), 3, 30)


func _dead(e: Dictionary) -> void:
	var v: View = _views.get(e.id)
	if not v:
		for w in _wrecks:
			if w.id == e.id:
				v = w
	if v and not v.seen and e.get("side", 0) == 1:
		return
	if not v and e.get("side", 0) == 1:
		return
	var u: String = e.get("unit", v.e.type if v else "tank")
	var p := v.n.position if v else Vector3(e.x, ground_y(e.x, e.z), e.z)
	if u == "soldiers":
		for i in 5 if p.y > 0.0 else 0:
			fx.dust(p + Vector3(randf_range(-2, 2), 0.3, randf_range(-2, 2)), 1.0)
	else:
		_boom(p + Vector3(0, 1 if not v or v.size < 2 else 14, 0), 9.0 if u == "carrier" else 3.6 if e.get("big") or v and v.e.kind == "building" else 1.9 if u != "robot" else 0.6)
	if u == "carrier":
		shake = 1.5
	if p.y < 0.5 and not AIR.has(u):
		fx.splash(p.x, p.z, 2.0)
	if v and _views.has(v.id) and not v.e.deck:
		v.e = {"hp": 0, "kind": v.e.kind, "type": v.e.type, "v": v.e.v, "deck": false, "id": v.id}
		_wreck(v)


# ---------- lamps ----------

static func _lamp_mesh(p: Array) -> MultiMesh: # p: [place, colour, size, light by day, place in the row, blink]
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	var q := QuadMesh.new()
	m.mesh = q
	m.instance_count = p.size()
	for i in p.size():
		m.set_instance_transform(i, Transform3D(Basis(), p[i][0]))
		m.set_instance_color(i, Kit.hex(p[i][1]))
		m.set_instance_custom_data(i, Color(p[i][2], p[i][3], p[i][4], p[i][5]))
	return m


func _lamp_node(m: MultiMesh) -> MultiMeshInstance3D:
	var o := MultiMeshInstance3D.new()
	o.multimesh = m
	o.material_override = _lamp_mat
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	o.extra_cull_margin = 4.0
	return o


func _lamp_type(type: String) -> MultiMesh:
	if _lamps.has(type):
		return _lamps[type]
	var p := []
	match type:
		"scout":
			p = [[Vector3(0.1, 0.5, -5.1), 0xff3a2a, 1.3, 0.12, 0, 0], [Vector3(0.1, 0.5, 5.1), 0x3aff62, 1.3, 0.12, 0, 0], [Vector3(-3.0, 1.6, 0), 0xffffff, 2.4, 0.3, 0, 0.5]]
		"striker":
			p = [[Vector3(-2.8, 0.1, -5.5), 0xff3a2a, 1.3, 0.12, 0, 0], [Vector3(-2.8, 0.1, 5.5), 0x3aff62, 1.3, 0.12, 0, 0], [Vector3(-3.2, 1.9, 0), 0xffffff, 2.4, 0.3, 0, 0.5],
				[Vector3(-4.4, 0, 0), 0xff8a3a, 3.4, 0.7, 0, 0], [Vector3(-5.2, 0, 0), 0xff5a20, 2.2, 0.5, 0, 0]]
		"lifter":
			p = [[Vector3(0.1, 1.6, -5.4), 0xff3a2a, 1.4, 0.12, 0, 0], [Vector3(0.1, 1.6, 5.4), 0x3aff62, 1.4, 0.12, 0, 0], [Vector3(-7, 2.4, 0), 0xffffff, 2.4, 0.3, 0, 0.5], [Vector3(3.4, -1.0, 0), 0xeaf3ff, 2.6, 0.2, 0, 0]]
		"gunboat":
			p = [[Vector3(-2.3, 10.0, 0), 0xffffff, 1.1, 0.0, 0, 0], [Vector3(-1.3, 5.6, -1.6), 0xff3a2a, 0.8, 0, 0, 0], [Vector3(-1.3, 5.6, 1.6), 0x3aff62, 0.8, 0, 0, 0]]
		"barge":
			p = [[Vector3(-4.9, 7.5, 0), 0xffe0b0, 1.2, 0.0, 0, 0]]
		"carrier0":
			p = CargoShip.lamps()
		"carrier":
			for r: Array in Models.runway_lights():
				p.append([Vector3(r[0], Models.DECK_Y + 0.35, r[1]), r[2], r[3] * 0.8, 0.02, r[4], 0])
			p.append_array([[Vector3(-4, 44.8, 10.3), 0xff5040, 3.0, 0.1, 0, 0.2], [Vector3(-4.1, 37.3, 7.4), 0xffffff, 1.4, 0, 0, 0], [Vector3(-4.1, 37.3, 13.2), 0xffffff, 1.4, 0, 0, 0],
				[Vector3(8.8, 24, 3.6), 0xff3a2a, 1.8, 0.05, 0, 0], [Vector3(8.8, 24, 17.2), 0x3aff62, 1.8, 0.05, 0, 0],
				[Vector3(5.8, 26.5, 5.9), 0xfff2d6, 3.0, 0.0, 0, 0], [Vector3(6.6, 26.5, 10.4), 0xfff2d6, 3.0, 0.0, 0, 0]])
			for z: float in [-4.0, 0.0, 4.0]:
				p.append([Vector3(-47.2, 6.6, z), 0xffc070, 3.2, 0.1, 0, 0])
	_lamps[type] = _lamp_mesh(p) if p.size() else null
	return _lamps[type]
