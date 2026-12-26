extends Node3D
## Tests without pictures: godot --headless --path . res://bridge/dev/check.tscn
## Walks at random, looks at each station, and plays all events and sounds.

const Mock := preload("res://bridge/dev/mock_sim.gd")
var bad := 0


func ok(c: bool, text: String) -> void:
	if not c:
		bad += 1
		printerr("BAD: ", text)


func _ready() -> void:
	var sim = Mock.new()
	var b := Bridge.new()
	add_child(b)
	b.setup(sim)
	# stations: free to stand there, and seen from there
	ok(Bridge.STATIONS.map(func(s) -> String: return s.id) == ["helm", "map", "hangar", "weapons", "vehicles", "engine"], "order of the stations")
	for s in Bridge.STATIONS:
		ok(b.walk(s.at, Vector2.ZERO).distance_to(s.at) < 0.001, s.id + ": the place to stand is blocked")
		var eye := Vector3(s.at.x, Bridge.EYE, s.at.y)
		ok(b.facing(Bridge.view(eye, s.look)) == s.id, s.id + ": not found from its place: " + b.facing(Bridge.view(eye, s.look)))
		var flat := Vector3(s.look.x, Bridge.EYE, s.look.z)
		ok(b.facing(Bridge.view(eye, flat)) == s.id, s.id + ": not found with a level view: " + b.facing(Bridge.view(eye, flat)))
		ok(b.facing(s.eye) == s.id, s.id + ": not found from its eye")
	ok(b.facing(Bridge.view(Vector3(5, 1.7, 0), Vector3(-8, 1.7, 0))) == "", "facing: the back wall is no station")
	ok(b.walk(Bridge.START, Vector2.ZERO) == Bridge.START, "start is blocked")
	# walk: never inside of a thing, and always some way out
	var rects: Array = Bridge.SOLID + Bridge.STATIONS.map(func(s) -> Rect2: return s.block)
	var p := Bridge.START
	var far := 0.0
	seed(1)
	for i in 4000:
		var a := randf() * TAU
		for j in 12:
			var q := b.walk(p, Vector2.from_angle(a) * randf_range(0.02, 0.5))
			far += p.distance_to(q)
			p = q
			for r in rects: ok(not r.grow(Bridge.BODY - 0.01).intersection(Rect2(p, Vector2.ZERO)).has_area() and not r.has_point(p), "inside a thing at %s" % p)
	ok(far > 2000, "walk is stuck")
	# slide: diagonal against the front of the consoles still moves along them
	var s0 := b.walk(Vector2(5.6, -3), Vector2(0.0, 0.0))
	var s1 := s0
	for i in 30: s1 = b.walk(s1, Vector2(0.05, 0.05))
	ok(s1.y - s0.y > 1.3, "no slide along the consoles: %s" % (s1 - s0))
	print("walked ", int(far), " m")
	# all screens draw without data, too
	for i in 40: b.sync(0.05, {})
	b.setup(null)
	for i in 40: b.sync(0.05, {"alarm": true, "gas": 1.0, "rudder": -1.0, "night": 0.5, "chart": null})
	b.sync(0.1, {"inside": false})
	b.setup(sim)
	b.highlight("map")
	b.highlight("")
	ok(b.chart_texture() is Texture2D, "chart")
	# audio
	var a := Audio.new()
	add_child(a)
	a.sync(0.1, Transform3D(), {}) # before the setup
	a.setup(sim)
	for n in Audio.S: for f in Audio.S[n][0]: ok(a._stream(f) != null, "no file " + f)
	for n in Audio.FLAT: ok(a._stream(Audio.FLAT[n][0]) != null, "no file for " + n)
	for n in Audio.ENGINE: ok(a._stream(Audio.ENGINE[n][0]).loop_mode == AudioStreamWAV.LOOP_FORWARD, "no loop: " + n)
	for n in a.beds: ok(a.beds[n].stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and a.beds[n].stream.loop_end > 1000, "no loop: " + n)
	var c = sim.sides[0].carrier
	var foe = sim.sides[1].carrier
	var ear := Transform3D(Basis(), Vector3(c.x, 23, c.z))
	var types := ["shot", "hit", "dead", "missile", "burst", "flares", "shell", "splash", "torpedo", "noise", "torpend", "launch", "takeoff", "landed", "run", "aboard", "dropped", "made", "place", "built", "capture", "found", "underfire", "system", "fixed", "aground", "shield", "last", "over", "say", "unknown"]
	for t in types: # with much, with little, and with an id that is gone
		for e in [{"id": c.id, "side": 0, "x": c.x, "z": c.z, "from": c.id, "to": foe.id, "time": 0.2, "big": true, "kind": "hit", "unit": "tank", "island": "anvil", "old": 1}, {}, {"id": 99999, "side": 1, "from": foe.id, "to": c.id, "x": 5.0, "z": 5.0, "close": true, "text": "x", "kind": "warn", "win": true}, {"from": 99999, "to": 99999, "side": 0}, {"from": foe.id, "x": 900.0, "z": 900.0, "time": 1, "kit": "missile"}]:
			var q: Dictionary = e.duplicate()
			q.type = t
			a.event(q)
			b.event(q)
	for i in 60:
		a.sync(0.05, ear, {"inside": i % 20 < 10, "alarm": i > 5, "walk": 2.4})
		await get_tree().process_frame
	ok(a.loops.size() > 3, "engines sound: %d" % a.loops.size())
	print("voices ", a.voices.filter(func(v) -> bool: return v.p.playing).size(), " engines ", a.loops.size(), " nodes ", a.get_child_count())
	sim.sky = "storm"
	for n in ["click", "hover", "order", "no", "ready", "good", "bad", "alarm", "radio", "notch", "switch", "step", "nothing"]: a.ui(n)
	for n in ["master", "World", "room", "ui"]: a.volume(n, 0.7)
	ok(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Ui")) + 6.2) < 0.2, "volume")
	a.thunder(1.0)
	for i in 40:
		a.sync(0.5, ear, {"paused": i > 30})
		await get_tree().process_frame
	a.setup(null)
	a.sync(0.1, ear, {})
	print("OK" if bad == 0 else "%d bad" % bad)
	get_tree().quit(1 if bad else 0)
