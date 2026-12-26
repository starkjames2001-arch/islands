class_name SkyLight
extends Node3D
## Sun, moon, sky, fog, rain, storm. The time of the day comes from sim.t, the weather from sim.weather().

signal thunder(volume: float) ## a clap is heard now

const DAY := 600.0 ## seconds

var night := 0.0
var dusk := 0.0
var now := {} ## the weather values between two kinds
var flash := 0.0
var calm := false ## no bright flashes
var env := Environment.new()
var sun := DirectionalLight3D.new()
var dome := MeshInstance3D.new()
var dmat := ShaderMaterial.new()
var rain := MeshInstance3D.new()
var rmat := ShaderMaterial.new()
var fog := Color()
var low := Color()
var high := Color()
var sun_dir := Vector3.UP
var _next := 5.0
var _claps: Array = []
var _drift := Vector2.ZERO
var _off := Vector3.ZERO


func setup(noise: Texture2D) -> void:
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	env.fog_depth_curve = 1.4
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.04
	sun.shadow_enabled = true
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 2.6
	sun.shadow_blur = 0.8
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	var s := SphereMesh.new()
	s.radius = 1.0; s.height = 2.0; s.radial_segments = 32; s.rings = 16
	dome.mesh = s
	dmat.shader = load("res://world/sky.gdshader")
	dmat.set_shader_parameter("noise", noise)
	dmat.render_priority = -100
	dome.material_override = dmat
	dome.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)
	_make_rain()


func _make_rain() -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()
	var g := RandomNumberGenerator.new()
	g.seed = 77
	for i in 2200:
		var p := Vector3(g.randf(), g.randf(), g.randf())
		var k := g.randf()
		for q in 4:
			v.append(p)
			uv.append(Vector2(q >> 1, 1 if q & 1 else -1))
			uv2.append(Vector2(k, 0))
		var b := i * 4
		ix.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	rain.mesh = m
	rmat.shader = load("res://world/rain.gdshader")
	rain.material_override = rmat
	rain.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)


static func _v(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)


func frame(dt: float, t: float, w: Dictionary, cam: Vector3, inside: bool) -> void:
	var f := fposmod(t / DAY + 0.15, 1.0)
	night = smoothstep(0.62, 0.72, f) * (1.0 - smoothstep(0.92, 0.99, f))
	dusk = maxf(smoothstep(0.50, 0.61, f) * (1.0 - smoothstep(0.66, 0.74, f)), smoothstep(0.9, 0.95, f) * (1.0 - smoothstep(0.98, 1.0, f) * 0.6) if f > 0.5 else 0.4 * (1.0 - smoothstep(0.0, 0.05, f)))
	var A: Dictionary = Rules.WEATHER[w.from]
	var B: Dictionary = Rules.WEATHER[w.id]
	for k: String in ["cover", "grey", "dark", "rain", "haze", "wave", "wind"]:
		now[k] = lerpf(A[k], B[k], w.k)
	var grey: float = now.grey
	var dark: float = now.dark

	# the way of the sun, and a moon that stands still
	var u := (f + 0.04 if f < 0.8 else f - 0.96) / 0.70
	var day := u < 1.0
	var az := -0.5 - pow(clampf(u, 0, 1), 0.6) * 2.35
	var el := deg_to_rad(2.5 + sin(clampf(u, 0, 1) * PI) * 50.0)
	var power := smoothstep(0.0, 0.10, u) * (1.0 - smoothstep(0.93, 1.0, u))
	if not day:
		az = -2.0
		el = deg_to_rad(38)
		power = smoothstep(0.68, 0.74, f) * (1.0 - smoothstep(0.90, 0.955, f))
	sun_dir = Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))
	var ld := sun_dir if sun_dir.y > 0.13 else Vector3(sun_dir.x, 0.13, sun_dir.z).normalized() # no endless shadows
	sun.look_at_from_position(Vector3.ZERO, -ld, Vector3.UP)

	# lightning
	flash = 0.0
	if dark > 0.85 and dt > 0:
		_next -= dt
		if _next < 0:
			_next = randf_range(6, 18)
			var far := randf()
			_claps.append({"q": 0.0, "wait": 0.3 + far * 2.6, "vol": 1.0 - far * 0.6, "done": false})
	for c: Dictionary in _claps:
		c.q += dt
		var q: float = c.q / 0.45
		if q < 1:
			flash = maxf(flash, (0.12 if calm else 0.55) * (1.0 if q < 0.25 else 0.35 if q < 0.4 else (1 - q) * 1.2))
		if c.q >= c.wait and not c.done:
			c.done = true
			thunder.emit(c.vol)
	_claps = _claps.filter(func(c: Dictionary) -> bool: return not c.done or c.q < 0.5)

	# colours
	low = Color(0.70, 0.80, 0.86).lerp(Color(0.88, 0.58, 0.42), dusk * 0.85).lerp(Color(0.17, 0.235, 0.32), night)
	high = Color(0.25, 0.46, 0.68).lerp(Color(0.24, 0.29, 0.46), dusk * 0.8).lerp(Color(0.05, 0.085, 0.16), night)
	var wf := Kit.hex(int(A.fog)).lerp(Kit.hex(int(B.fog)), w.k)
	wf = wf.lerp(Color(wf.r * 1.0, wf.g * 0.82, wf.b * 0.74), dusk * 0.6).lerp(Color(0.15, 0.195, 0.245).lightened((1.0 - now.haze) * (1.0 - dark) * 0.08), night)
	fog = low.lerp(wf, grey)
	var fl := Color(0.5, 0.55, 0.65) * flash * 0.5
	var sc := Color(1.0, 0.93, 0.82).lerp(Color(1.0, 0.56, 0.30), dusk).lerp(Color(0.56, 0.70, 1.0), night)
	sun.light_color = sc
	sun.light_energy = lerpf(lerpf(1.75, 1.35, dusk), 0.95, night) * power * (1.0 - minf(1.0, grey * 0.50 + dark * 0.25) * (1.0 - night * 0.4))
	sun.light_specular = 1.0 - grey * 0.8
	env.ambient_light_color = Color(0.70, 0.82, 0.95).lerp(Color(0.80, 0.70, 0.74), dusk * 0.7).lerp(Color(0.42, 0.56, 0.86), night)
	env.ambient_light_energy = lerpf(0.62 + dusk * 0.14 + grey * 0.22 - dark * 0.10, 0.62, night) + flash * 1.2
	var out := fog + fl
	env.fog_light_color = out
	env.fog_sun_scatter = 0.12 * (1.0 - grey) * (1.0 - night)
	env.background_color = out
	var hgt := maxf(0.0, cam.y - 40.0)
	var hz: float = now.haze
	env.fog_depth_begin = (260.0 + hgt * 1.1) * lerpf(hz * hz, 1.0, clampf(hgt / 500.0, 0, 0.75))
	env.fog_depth_end = lerpf(3400.0 * hz, 3400.0, clampf(hgt / 700.0, 0, 0.8)) + hgt * 1.6

	# sky
	_drift += Vector2(1.0, 0.4) * dt * (0.004 + now.wind * 0.014)
	dome.position = cam
	var s := {"low": _v(low), "high": _v(high), "fog_col": _v(out), "sun_col": _v(sc), "sun_dir": sun_dir if day or f > 0.7 else Vector3(0, -1, 0),
		"cloud_lit": _v(Color(1.0, 0.99, 0.97).lerp(Color(1.0, 0.70, 0.52), dusk).lerp(Color(0.26, 0.33, 0.44), night).lerp(wf.lightened(0.14), grey * 0.9)),
		"cloud_dark": _v(Color(0.60, 0.68, 0.76).lerp(Color(0.42, 0.34, 0.44), dusk).lerp(Color(0.10, 0.14, 0.20), night).lerp(wf.darkened(0.30), grey * 0.9)),
		"night": night, "dusk": dusk, "grey": grey, "cover": now.cover, "flash": flash, "drift": _drift}
	for k: String in s:
		dmat.set_shader_parameter(k, s[k])

	# rain
	rain.visible = now.rain > 0.02
	if rain.visible:
		var v := Vector3(now.wind * 13.0, -38.0, now.wind * 5.0)
		_off += v * dt / Vector3(70, 44, 70)
		_off = _off.posmod(1.0)
		var o := (_off - cam / Vector3(70, 44, 70)).posmod(1.0)
		rmat.set_shader_parameter("off", o)
		rmat.set_shader_parameter("vel", -v.normalized())
		rmat.set_shader_parameter("amount", now.rain)
		rmat.set_shader_parameter("inside", 15.0 if inside else 0.0)
		rmat.set_shader_parameter("color", Vector3(0.62, 0.72, 0.8) * (1.0 - night * 0.7 + flash))
