class_name Audio
extends Node
## All sound. The files come from tools/make_sounds.py.
## Buses: Master, World (guns, engines, sea), Room (the bridge), Ui. World gets a low-pass filter while the player is inside.
## It reads the sim with _v(), so a field that is not there is silent and not an error.

const DIR := "res://assets/sounds/"
const VOICES := 24
const LOOPS := 8 ## engines of units that sound at the same time
const SOUND_SPEED := 600.0 ## m/s. Faster than real, so that the sound still belongs to the flash

## name -> [files, loudness in dB, distance in metres where it has this loudness, shortest pause between two of them]
const S := {
	"gun_big": [["gun_big_1", "gun_big_2", "gun_big_3"], 2.0, 70.0, 0.06],
	"gun_small": [["gun_small_1", "gun_small_2", "gun_small_3"], -3.0, 34.0, 0.05],
	"rifles": [["rifles_1", "rifles_2", "rifles_3"], -5.0, 28.0, 0.09],
	"ciws": [["ciws"], -1.0, 45.0, 0.45],
	"boom": [["boom_near_1", "boom_near_2"], 3.0, 75.0, 0.07],
	"boom_far": [["boom_far"], 6.0, 150.0, 0.12],
	"boom_huge": [["boom_huge"], 6.0, 220.0, 0.8],
	"splash": [["splash"], -2.0, 32.0, 0.07],
	"splash_big": [["splash_big"], 1.0, 60.0, 0.1],
	"dirt": [["dirt"], 0.0, 30.0, 0.07],
	"launch": [["missile_launch"], 2.0, 70.0, 0.2],
	"torpedo": [["torpedo"], 0.0, 40.0, 0.2],
	"flares": [["flares"], 0.0, 60.0, 0.5],
	"metal": [["metal_1", "metal_2", "metal_3"], 2.0, 40.0, 0.1],
	"thunder": [["thunder"], 6.0, 500.0, 1.0],
	"groan": [["groan"], 0.0, 60.0, 3.0],
}
## Sounds without a place: name -> [file, loudness, bus, shortest pause]
const FLAT := {
	"click": ["ui_click", -6.0, "Ui", 0.03], "hover": ["ui_hover", -12.0, "Ui", 0.04], "order": ["ui_order", -6.0, "Ui", 0.08], "no": ["ui_no", -8.0, "Ui", 0.2],
	"ready": ["ui_ready", -6.0, "Ui", 0.4], "good": ["ui_good", -4.0, "Ui", 0.8], "bad": ["ui_bad", -4.0, "Ui", 0.8], "radio": ["ui_radio", -9.0, "Ui", 1.0],
	"alarm": ["alarm", -9.0, "Room", 3.0], "sonar": ["sonar", -6.0, "Room", 0.25], "notch": ["ui_notch", -5.0, "Room", 0.05], "switch": ["ui_switch", -5.0, "Room", 0.05],
	"hit": ["hit", -5.0, "Ui", 0.05], "kill": ["kill", -3.0, "Ui", 0.1],
	"groan": ["groan", -5.0, "Room", 3.0], "thud": ["metal_2", -3.0, "Room", 0.12], "thud2": ["metal_1", -6.0, "Room", 0.12],
	"step1": ["step_1", -9.0, "Room", 0.1], "step2": ["step_2", -9.0, "Room", 0.1], "step3": ["step_3", -9.0, "Room", 0.1], "step4": ["step_4", -9.0, "Room", 0.1],
}
## Engines: type -> [file, loudness, distance, pitch when it stands, pitch at full speed]
const ENGINE := {
	"soldiers": ["boat_loop", -10.0, 16.0, 1.05, 1.5], "tank": ["tank_loop", -5.0, 20.0, 0.72, 1.18], "gunboat": ["boat_loop", -4.0, 24.0, 0.7, 1.2], "barge": ["boat_loop", -6.0, 22.0, 0.55, 0.85],
	"scout": ["prop_loop", -6.0, 26.0, 0.8, 1.15], "striker": ["prop_loop", -3.0, 30.0, 0.62, 0.95], "lifter": ["rotor_loop", -2.0, 30.0, 0.9, 1.08],
	"carrier": ["ship_loop", 2.0, 60.0, 0.8, 1.25], "missile": ["missile_loop", 0.0, 38.0, 1.0, 1.0], "torp": ["prop_loop", -10.0, 12.0, 1.5, 1.6],
}

var sim = null
var listener := Transform3D()
var streams := {}
var voices: Array[Dictionary] = [] ## {p, loud, till}
var flats: Array[AudioStreamPlayer] = []
var beds := {} ## the loops without a place: ship, sea, wind, rain, room
var loops := {} ## id of the unit -> player
var ears: AudioListener3D
var _low: AudioEffectLowPassFilter
var _amp: AudioEffectAmplify
var _last := {}
var _queue: Array = [] ## sounds that are still on their way: [time, name, position, gain, pitch]
var _now := 0.0
var _in := 0.0 ## 0 outside, 1 inside the bridge
var _pick := 0.0
var _ping := 0.0
var _thunder := 12.0
var _alarm := false
var _near := 0.0 ## the engine room
var _open := 0.0 ## on an open deck
var _foot := 0.0
var _foot_i := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	ears = AudioListener3D.new()
	add_child(ears)
	for i in VOICES:
		var p := _voice()
		voices.append({"p": p, "loud": -99.0, "till": 0.0})
	for i in 8:
		var q := AudioStreamPlayer.new()
		add_child(q)
		flats.append(q)
	for b in [["ship", "ship_loop", "Room"], ["sea", "sea_loop", "World"], ["wind", "wind_loop", "World"], ["rain", "rain_loop", "World"], ["room", "room_loop", "Room"]]:
		var q := AudioStreamPlayer.new()
		q.stream = _stream(b[1])
		q.bus = b[2]
		q.volume_db = -80.0
		add_child(q)
		beds[b[0]] = q


func setup(s) -> void:
	sim = s
	_queue.clear()
	_last.clear()
	_alarm = false
	for id in loops: loops[id].queue_free()
	loops.clear()
	for v in voices: v.p.stop()
	if is_inside_tree(): ears.make_current()


## 0 to 1. Buses: Master, World, Room, Ui
func volume(bus: String, v: float) -> void:
	_make_buses()
	var i := AudioServer.get_bus_index(bus.capitalize())
	if i < 0: return
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, v * v))) # the ear hears v * v as an even scale
	AudioServer.set_bus_mute(i, v <= 0.001)


## Sound without a place: click hover order no ready good bad radio alarm sonar notch switch step groan
func ui(name: String, gain := 0.0) -> void:
	if name == "step":
		_foot_i = (_foot_i + 1 + randi() % 2) % 4
		name = "step%d" % (_foot_i + 1)
	if not FLAT.has(name) or not is_inside_tree(): return
	var f: Array = FLAT[name]
	if not _may(name, f[3]): return
	var q: AudioStreamPlayer = flats[0]
	for p in flats:
		if not p.playing:
			q = p
			break
	q.stream = _stream(f[0])
	q.bus = f[2]
	q.volume_db = f[1] + gain
	q.pitch_scale = randf_range(0.93, 1.07) if name.begins_with("step") or name.begins_with("thud") else 1.0
	q.play()


## Sound at a place in the world. It starts later if it is far away.
func at(name: String, pos: Vector3, gain := 0.0, wait := 0.0) -> void:
	var d := pos.distance_to(listener.origin)
	var late := wait + minf(d / SOUND_SPEED, 2.5)
	if late < 0.03: _play(name, pos, gain)
	elif _queue.size() < 120: _queue.append([_now + late, name, pos, gain])


## A flash of lightning: near is 0 to 1
func thunder(near := 0.5) -> void:
	_thunder = 25.0
	var a := randf() * TAU
	at("thunder", listener.origin + Vector3(cos(a), 0.3, sin(a)) * lerpf(1500.0, 300.0, near), lerpf(-6.0, 3.0, near))


## state: {inside: bool, deck: on an open deck, engine: 0..1 how near the engine of the ship is, gas, alarm: bool, walk: speed of the player on foot in m/s, paused: bool, rain, wind: 0..1 or missing (then from the weather)}
func sync(dt: float, ear: Transform3D, state: Dictionary) -> void:
	listener = ear
	if not is_inside_tree(): return
	ears.global_transform = ear.orthonormalized()
	_now += dt
	var paused: bool = state.get("paused", false)
	var inside: bool = state.get("inside", false)
	_in = move_toward(_in, 1.0 if inside else 0.0, dt * 4.0)
	_low.cutoff_hz = 20500.0 * pow(850.0 / 20500.0, _in)
	_amp.volume_db = -5.0 * _in
	for i in range(_queue.size() - 1, -1, -1):
		if _queue[i][0] <= _now:
			var q: Array = _queue[i]
			_queue.remove_at(i)
			_play(q[1], q[2], q[3])
	var me = _carrier(0)
	var fast := clampf(absf(_v(me, "sp", 0.0)) / 17.0, 0.0, 1.2) if me else 0.0
	var away := 1.0
	if me: away = clampf(1.15 - Vector2(_v(me, "x", 0.0) - ear.origin.x, _v(me, "z", 0.0) - ear.origin.z).length() / 260.0, 0.0, 1.0) * clampf(1.2 - ear.origin.y / 260.0, 0.0, 1.0)
	var low := clampf(1.1 - ear.origin.y / 700.0, 0.12, 1.0) # high above the sea it is quiet
	var sky := _weather(state)
	var on := 0.0 if paused or sim == null else 1.0
	_near = move_toward(_near, state.get("engine", 0.0), dt * 1.5)
	_open = move_toward(_open, 1.0 if state.get("deck", false) else 0.0, dt * 2.0)
	_bed("ship", dt, on * away * (0.13 + 0.19 * fast) * lerpf(0.8, 1.0, _in) * (1.0 + 1.6 * _near), 0.78 + 0.5 * fast)
	_bed("sea", dt, on * low * (0.17 + 0.24 * sky.y + 0.09 * fast * away), 1.0)
	_bed("wind", dt, on * (0.03 + 0.07 * _open + 0.42 * sky.y * sky.y + 0.08 * clampf(ear.origin.y / 200.0, 0.0, 1.0)), 0.85 + 0.35 * sky.y)
	_bed("rain", dt, on * low * 0.42 * sky.x, 1.0)
	_bed("room", dt, (0.20 if sim else 0.0) * _in, 1.0)
	if paused:
		for id in loops: loops[id].volume_db = -80.0
		return
	_engines(dt)
	_dangers(dt, state, me)
	if sky.x > 0.85 and sky.y > 0.85:
		_thunder -= dt
		if _thunder < 0.0:
			thunder(randf())
			_thunder = randf_range(9.0, 26.0)
	var walk: float = state.get("walk", 0.0)
	if walk > 0.4:
		_foot += walk * dt
		if _foot > 1.45:
			_foot = 0.0
			ui("step")
	else: _foot = 1.2 # the first step comes at once


## One event of the sim. See docs/ARCHITECTURE.md
func event(e: Dictionary) -> void:
	if not is_inside_tree(): return
	var mine: bool = int(e.get("side", 0)) == 0
	match str(e.get("type", "")):
		"shot": _shot(e)
		"shell":
			at("gun_big", _from(e, 8.0), 0.0)
			at("splash_big", _to(e, 0.0), 0.0, e.get("time", 1.0))
		"splash": at("splash_big" if e.get("hits", 0) else "splash", _to(e, 0.0), 2.0)
		"impact": # a shell of the player comes down
			var wet: bool = not e.id and e.y < 1.0
			if e.get("aimed"): _aimed(e, wet)
			elif e.kit != "aa": at("splash" if wet else "boom", _to(e, 0.0), -5.0 if e.big else -10.0)
		"hit": ui("kill" if e.get("dead", false) else "hit")
		"dead":
			var p := _to(e, 3.0)
			if str(e.get("unit", "")) == "carrier": at("boom_huge", p, 3.0)
			elif p.distance_to(listener.origin) > 420.0: at("boom_far", p, 3.0 if e.get("big", false) else 0.0)
			else: at("boom", p, 3.0 if e.get("big", false) else -1.0)
		"missile": at("launch", _to(e, 10.0), 0.0)
		"burst": at("boom", _to(e, 30.0), 0.0)
		"flares": at("flares", _ship_pos(e.get("side", 0)), 0.0)
		"torpedo": at("torpedo", _to(e, 0.0), 0.0)
		"noise": at("splash", _to(e, 0.0), 1.0)
		"torpend":
			var kind := str(e.get("kind", ""))
			if kind in ["hit", "ship", "carrier", "boom", "land"]:
				at("boom", _to(e, 0.0), 4.0)
				at("splash_big", _to(e, 0.0), 4.0, 0.08)
			elif kind != "end": at("splash", _to(e, 0.0))
		"launch":
			if mine: at("metal", _to(e, 4.0), -8.0)
		"takeoff", "run": if mine: at("splash" if str(e.get("unit", "")) in ["tank", "gunboat", "soldiers"] else "metal", _to(e, 12.0), -10.0)
		"landed", "aboard": if mine: at("metal", _to(e, 12.0), -9.0)
		"dropped": if mine: at("metal", _to(e, 2.0), -4.0)
		"made", "built": if mine: ui("ready")
		"place": if mine: ui("order")
		"capture":
			if mine: ui("good")
			elif int(e.get("old", -1)) == 0: ui("bad")
		"found": ui("ready", -3.0)
		"underfire":
			if e.get("id", -1) == _v(_carrier(0), "id", -2): ui("alarm")
			else: ui("radio")
		"system": if mine:
			ui("thud")
			ui("bad", -3.0)
		"fixed", "eel": if mine: ui("ready")
		"aground": if mine:
			ui("thud")
			ui("groan", 4.0)
		"shield": ui("switch")
		"last": ui("alarm")
		"nature": _nature(e)
		"over": ui("good" if e.get("win", false) else "bad", 3.0)
		"say": ui("bad" if str(e.get("kind", "")) == "warn" else "radio", -6.0 if str(e.get("kind", "")) == "warn" else 0.0)


# ---------- inside ----------
func _nature(e: Dictionary) -> void:
	var p := _to(e, 3.0)
	var falls: bool = e.kind in ["rocks", "avalanche"]
	match str(e.stage):
		"warn": at("thunder" if e.kind != "tide" else "splash_big", p, -8.0)
		"start":
			if e.kind == "eruption": at("boom_huge", p, 0.0)
			elif e.kind == "smoke": at("boom_far", p, 0.0)
		"hit":
			if e.kind == "eruption": at("boom", p, 0.0)
			elif falls: at("thunder", p, 0.0)
		"help": if int(e.get("side", 1)) == 0: ui("good")


func _shot(e: Dictionary) -> void:
	var me = _carrier(0)
	var from := _from(e, 4.0)
	var to := _to(e, 1.0)
	var wait: float = e.get("time", 0.0)
	var near: bool = me != null and Vector2(from.x - _v(me, "x", 0.0), from.z - _v(me, "z", 0.0)).length() < 60.0
	if e.get("close", false):
		at("ciws", from, 0.0)
		return
	var kit := str(e.get("kit", ""))
	if kit in ["missile", "rocket"]: at("launch", from, -5.0)
	elif kit == "torpedo": at("torpedo", from)
	elif kit == "rifles": at("rifles", from)
	elif kit == "rockets": at("launch", from, -9.0)
	elif kit not in ["bomb", "charges"]: at("gun_big" if e.get("big", false) else "gun_small", from, 0.0)
	if e.get("hand") or e.get("aimed"): return # the sound of its end comes with "impact"
	var id = e.get("to", null)
	if me and typeof(id) in [TYPE_INT, TYPE_FLOAT] and int(id) == _v(me, "id", -1): # it hits our ship
		get_tree().create_timer(wait).timeout.connect(func() -> void:
			ui("thud" if e.get("big", false) else "thud2")
			if e.get("big", false) and randf() < 0.3: ui("groan"))
		at("boom", to, -4.0, wait)
	elif e.get("big", false) or kit in ["missile", "rocket", "bomb", "rockets", "charges"]:
		at("splash" if id == null else "boom", to, -6.0 if near else -4.0, wait)
	elif id != null: at("metal", to, -12.0, wait)


## A shell at the unit that the player drives comes down. It hits the hull, the water or the ground.
func _aimed(e: Dictionary, wet: bool) -> void:
	var gain := -12.0 if e.kit == "aa" else 0.0
	if e.id: at("metal", _to(e, 1.0), gain - 4.0)
	else: at("splash" if wet else "dirt", _to(e, 0.0), gain)


func _engines(dt: float) -> void:
	_pick -= dt
	if _pick < 0.0: # which ones are loudest
		_pick = 0.25
		var l := []
		var own = _carrier(0)
		for list in ["units", "missiles"]:
			for u in _v(sim, list, []):
				if u == own or _v(u, "below", false): continue
				var type := str(_v(u, "type", ""))
				if list == "missiles": type = "missile"
				if not ENGINE.has(type) or (_v(u, "deck", false) and str(_v(u, "ph", "")) in ["park", "stop", ""]): continue
				var d := _pos(u).distance_to(listener.origin)
				if d < 700.0: l.append([ENGINE[type][1] - 20.0 * log(maxf(1.0, d / ENGINE[type][2])) / log(10.0), u, type])
		l.sort_custom(func(a, b) -> bool: return a[0] > b[0])
		var keep := {}
		for q in l.slice(0, LOOPS):
			var id = _v(q[1], "id", 0)
			keep[id] = true
			if not loops.has(id):
				var p := _voice()
				p.stream = _stream(ENGINE[q[2]][0])
				p.unit_size = ENGINE[q[2]][2]
				p.volume_db = -40.0
				p.set_meta("type", q[2])
				p.position = _pos(q[1])
				p.play(randf() * 1.5)
				loops[id] = p
			loops[id].set_meta("unit", q[1])
		for id in loops.keys():
			if not keep.has(id):
				loops[id].queue_free()
				loops.erase(id)
	for id in loops:
		var p: AudioStreamPlayer3D = loops[id]
		var u = p.get_meta("unit")
		var k: Array = ENGINE[p.get_meta("type")]
		var top: float = Rules.UNITS.get(_v(u, "type", ""), {}).get("speed", 20.0)
		var q := clampf(absf(_v(u, "v", 0.0)) / top, 0.0, 1.3)
		p.position = _pos(u)
		p.pitch_scale = lerpf(p.pitch_scale, lerpf(k[3], k[4], q), minf(1.0, dt * 4.0))
		p.volume_db = lerpf(p.volume_db, k[1] + lerpf(-5.0, 0.0, q), minf(1.0, dt * 6.0))


## Torpedo near the ship: pings, faster when it is nearer. The alarm sounds two times when a danger starts.
func _dangers(dt: float, state: Dictionary, me) -> void:
	_ping -= dt
	if me:
		var best := 720.0
		for t in _v(sim, "torps", []):
			if int(_v(t, "side", 0)) == 1: best = minf(best, Vector2(_v(t, "x", 0.0) - _v(me, "x", 0.0), _v(t, "z", 0.0) - _v(me, "z", 0.0)).length())
		if best < 720.0 and _ping < 0.0:
			ui("sonar")
			_ping = clampf(best / 260.0, 0.3, 1.8)
	var a: bool = state.get("alarm", false)
	if a and not _alarm: ui("alarm", 2.0)
	_alarm = a


func _bed(name: String, dt: float, gain: float, pitch: float) -> void:
	var p: AudioStreamPlayer = beds[name]
	var now := db_to_linear(p.volume_db)
	now = lerpf(now, gain, minf(1.0, dt * 3.0))
	p.volume_db = linear_to_db(maxf(now, 0.0001))
	p.pitch_scale = lerpf(p.pitch_scale, pitch, minf(1.0, dt * 1.5))
	if now > 0.002 and not p.playing: p.play()
	elif now <= 0.0015 and gain <= 0.0 and p.playing: p.stop()


func _weather(state: Dictionary) -> Vector2: # rain, wind
	var r := 0.0
	var w := 0.25
	if sim and sim.has_method("weather"):
		var q = sim.weather()
		if q:
			var a: Dictionary = Rules.WEATHER.get(_v(q, "from", ""), Rules.WEATHER.clear)
			var b: Dictionary = Rules.WEATHER.get(_v(q, "id", ""), Rules.WEATHER.clear)
			var k: float = _v(q, "k", 1.0)
			r = lerpf(a.rain, b.rain, k)
			w = lerpf(a.wind, b.wind, k)
	return Vector2(state.get("rain", r), state.get("wind", w))


func _play(name: String, pos: Vector3, gain: float) -> void:
	if not S.has(name) or not is_inside_tree(): return
	var s: Array = S[name]
	var d := maxf(1.0, pos.distance_to(listener.origin) / s[2])
	var loud: float = s[1] + gain - 20.0 * log(d) / log(10.0)
	if loud < -38.0 or not _may(name, s[3]): return
	var best: Dictionary = voices[0]
	for v in voices: # a free voice, or the one that is quietest now
		var n: float = v.loud if v.p.playing else -999.0
		if n < (best.loud if best.p.playing else -999.0): best = v
	if best.p.playing and best.loud > loud: return
	var p: AudioStreamPlayer3D = best.p
	best.loud = loud
	p.stream = _stream(s[0][randi() % s[0].size()])
	p.unit_size = s[2]
	p.volume_db = s[1] + gain
	p.pitch_scale = randf_range(0.92, 1.08)
	p.position = pos
	p.play()


func _may(name: String, gap: float) -> bool:
	var t := Time.get_ticks_msec() * 0.001
	if t - _last.get(name, -99.0) < gap: return false
	_last[name] = t
	return true


func _voice() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = "World"
	p.max_db = 6.0
	p.max_distance = 4000.0
	p.attenuation_filter_cutoff_hz = 3500.0
	p.attenuation_filter_db = -18.0
	p.panning_strength = 0.85
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	add_child(p)
	return p


func _stream(file: String) -> AudioStream:
	if not streams.has(file):
		var s = load(DIR + file + ".wav") if ResourceLoader.exists(DIR + file + ".wav") else null
		if s is AudioStreamWAV and file.ends_with("_loop") and s.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(round(s.get_length() * s.mix_rate))
		streams[file] = s
	return streams[file]


func _make_buses() -> void:
	for n in ["World", "Room", "Ui"]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var w := AudioServer.get_bus_index("World")
	if AudioServer.get_bus_effect_count(w) == 0:
		AudioServer.add_bus_effect(w, AudioEffectLowPassFilter.new())
		AudioServer.add_bus_effect(w, AudioEffectAmplify.new())
	_low = AudioServer.get_bus_effect(w, 0)
	_low.resonance = 0.4
	_amp = AudioServer.get_bus_effect(w, 1)
	if AudioServer.get_bus_effect_count(0) == 0: # many guns together must not clip
		var l := AudioEffectHardLimiter.new()
		l.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, l)


func _carrier(side: int):
	var s = _v(sim, "sides", [])
	return _v(s[side], "carrier", null) if s.size() > side else null


func _ship_pos(side) -> Vector3:
	var c = _carrier(int(side))
	return _pos(c) + Vector3(0, 20, 0) if c else listener.origin


func _pos(u) -> Vector3:
	return Vector3(_v(u, "x", 0.0), maxf(_v(u, "alt", 0.0), 2.0), _v(u, "z", 0.0))


func _from(e: Dictionary, y: float) -> Vector3: return _spot(e, e.get("from", null), y)


func _to(e: Dictionary, y: float) -> Vector3:
	if e.has("to"): return _spot(e, e.to, y)
	return _spot(e, null, y)


## A place from an id, an Ent, a Dictionary or a Vector2, or from x and z of the event
func _spot(e: Dictionary, q, y: float) -> Vector3:
	if q == null:
		if e.has("x") and e.has("z"): return Vector3(e.x, e.get("alt", y), e.z)
		q = e.get("id", null)
	if q is int or q is float: q = _v(sim, "by_id", {}).get(int(q), null)
	if q is Vector2: return Vector3(q.x, y, q.y)
	if q is Vector3: return q
	if q == null: return _ship_pos(e.get("side", 0)) if e.has("side") else (Vector3(e.x, y, e.z) if e.has("x") and e.has("z") else listener.origin)
	return Vector3(_v(q, "x", 0.0), maxf(y, _v(q, "alt", 0.0)), _v(q, "z", 0.0))


static func _v(o, key: String, def):
	if o == null: return def
	if o is Dictionary: return o.get(key, def)
	var r = o.get(key)
	return def if r == null else r
