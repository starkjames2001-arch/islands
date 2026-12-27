extends Node3D
## The crew at work on simple floors from ShipPlan, without the real rooms.
## Pictures: gshot . res://ship/dev/people.tscn -- <folder> <views, or all>. Headless with the view "cost": time for each picture.

const VIEWS := ["engine", "radar", "guns", "deck", "takeoff", "hangar", "dock", "cabins", "mess", "barracks", "fire", "fire_run", "hurt", "carry", "sick", "stairs", "talk"]

var sim: Sim
var people := ShipPeople.new()
var cam := Camera3D.new()
var out := "/tmp/w/people"


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	preload("res://ship/dev/figures.gd").light(self)
	_floors()
	add_child(people)
	add_child(cam)
	cam.fov = 62
	cam.near = 0.05
	var list := VIEWS if a.size() < 2 or a[1] == "all" else Array(a[1].split(","))
	for v: String in list:
		seed(4)
		people._rng.seed = 4
		sim = Sim.new("easy", 7)
		sim.brains.clear()
		sim.sides[0].steel = 500.0
		people.clock = 0.0
		people.setup(sim)
		if v == "cost":
			await _cost()
		else:
			await _view(v)
	get_tree().quit()


func look(from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(from, to)


## Runs the war and the people together.
func go(seconds: float) -> void:
	for i in roundi(seconds * 30.0):
		if i % 3 == 0:
			sim.step()
			sim.events.clear()
		people.sync(1.0 / 30.0, cam.transform)


func shot(name: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])


## The camera of a player who stands next to this person. side: angle from its face.
func near(p: Person, far: float, side: float, high := 1.7) -> void:
	var w := people._walker(p)
	var a := w.a + side
	look(w.at + Vector3(cos(a) * far, high, sin(a) * far), w.at + Vector3(0, 0.95, 0))
	go(0.4)


func doing(task: String) -> Array:
	return sim.sides[0].crew.people.filter(func(p: Person) -> bool: return p.task == task)


func of(job: String) -> Array:
	return sim.sides[0].crew.people.filter(func(p: Person) -> bool: return p.job == job)


func burn(key: String) -> void:
	sim.carrier(0).hurt = sim.t
	sim.sides[0].crew.fires[CrewRules.HOME[key]] = {"key": key, "heat": 0.9, "since": sim.t}


func _view(v: String) -> void:
	var P := ShipPlan
	match v:
		"engine":
			look(Vector3(-38.5, P.ENGINE + 1.7, 1.6), Vector3(-37.5, P.ENGINE + 0.8, -4))
			go(24)
		"radar":
			look(Vector3(-43, P.RADAR + 1.7, -2.0), Vector3(-36, P.RADAR + 0.8, -6.5))
			go(14)
		"guns":
			sim.carrier(0).hurt = sim.t + 60
			look(Vector3(26, P.GUNS + 1.7, 1.0), Vector3(31, P.GUNS + 0.9, 0))
			go(40)
		"deck":
			look(Vector3(-20, P.FLIGHT + 1.7, 9.0), Vector3(4, P.FLIGHT + 0.6, 6))
			go(20)
			near(doing("ready")[0], 3.6, 0.9)
		"takeoff":
			var u: Ent = sim.own_units[0].filter(func(e: Ent) -> bool: return e.type == "scout")[0]
			look(Vector3(-15.5, P.FLIGHT + 1.7, -4.0), Vector3(-19.5, P.FLIGHT + 1.1, -10.0))
			_plane(u)
			go(4)
			sim.order([u], {"t": "move", "x": 500.0, "z": 830.0})
			go(1.3)
			near(doing("unit")[0], 4.6, 2.2)
		"hangar":
			look(Vector3(-7, P.HOLD + 1.7, 1.0), Vector3(3, P.HOLD + 0.8, -4))
			go(18)
		"dock":
			look(Vector3(-10, P.HOLD + 1.7, 0.0), Vector3(-19, P.HOLD + 0.8, 5))
			go(12)
		"cabins":
			look(Vector3(-32.5, P.FLIGHT + 1.7, -2.0), Vector3(-40, P.FLIGHT + 0.5, -7))
			go(6)
			for p: Person in doing("rest"):
				if people._walker(p).what == "lie" and p.place == "cabins":
					near(p, 2.6, 0.9)
		"mess":
			look(Vector3(-37.2, P.MESS + 1.8, -1.6), Vector3(-40.6, P.MESS + 0.6, -4.6))
			for i in 100:
				go(2)
				var full := people.walkers.filter(func(w: ShipPeople.Walker) -> bool: return w.what == "eat" and w.done())
				if full.size() > 1:
					near(full[0].p, 2.6, 0.8)
					break
		"barracks":
			look(Vector3(15.0, P.HOLD + 1.7, 0.4), Vector3(16.6, P.HOLD + 0.6, -4.2))
			for i in 4:
				people.clock = [3.0, 16.0, 26.0, 40.0][i] - 5.0 + 98.0
				go(5)
				await shot("barracks_%d" % i)
			return
		"fire", "fire_run":
			go(4)
			burn("engine")
			look(Vector3(-42.8, P.ENGINE + 1.7, 2.8), Vector3(-37, P.ENGINE + 0.9, -2.5))
			if v == "fire_run":
				sim.sides[0].crew.fires.clear()
				burn("radar")
				look(Vector3(-45.0, P.RADAR + 1.7, 0.6), Vector3(-46.4, P.RADAR - 0.8, 3.2))
			if v == "fire_run":
				for i in 200:
					go(0.1)
					var on := people.walkers.filter(func(w: ShipPeople.Walker) -> bool: return w.p.task == "fire" and w.body.slope > 0.2)
					if on.size() > 0:
						near(on[0].p, 3.2, 0.8, 1.2)
						break
			else:
				go(7.5)
		"hurt", "carry", "sick":
			go(3)
			var p: Person = of("engineer")[1]
			CrewRules._wound(sim, p, 95.0)
			p.hp = 9.0
			var w := people._walker(p)
			look(w.at + Vector3(1.2, 1.7, 2.4), w.at + Vector3(0, 0.2, 0))
			go(3.0)
			if v == "carry":
				for i in 900:
					go(0.1)
					if w.goal == "carried":
						break
				go(2.2)
				var b := people.walkers[w.bearer]
				look(b.at + Vector3(cos(b.a) * 2.6 - sin(b.a) * 1.6, 1.6, sin(b.a) * 2.6 + cos(b.a) * 1.6), b.at + Vector3(0, 1.0, 0))
				go(0.2)
			elif v == "sick":
				var q: Person = of("gunner")[0]
				q.hp = 30.0
				look(Vector3(-36, P.MAIN + 1.7, -2.6), Vector3(-41, P.MAIN + 0.6, -7))
				go(75)
				near(p, 3.0, 0.5)
		"stairs":
			look(Vector3(-45.4, P.MAIN + 1.7, 0.6), Vector3(-47.6, P.MESS - 1.2, 2.6))
			for p in of("deck") + of("pilot"):
				p.place = "hangar"
			people.setup(sim)
			for i in 900:
				go(0.1)
				if people.walkers.any(func(w: ShipPeople.Walker) -> bool: return w.body.slope > 0.2):
					break
			go(0.8)
			for w in people.walkers:
				if w.body.slope > 0.2:
					near(w.p, 3.4, 1.6, 0.6)
					break
		"talk":
			await _talk()
			return
	await shot(v)


func _talk() -> void:
	var ui := Ui.new()
	UiSettings.file = "user://test_people.cfg"
	add_child(ui)
	ui.setup(sim)
	ui.mode = "bridge"
	ui.time = 60.0
	go(8)
	for job: String in ["engineer", "gunner"]:
		var p: Person = of(job).filter(func(q: Person) -> bool: return q.task != "rest" and people._walker(q).what in ["work", "stand"])[0]
		var w := people._walker(p)
		var f := Vector3(cos(w.a), 0, sin(w.a))
		look(w.at - f * 1.5 + Vector3(f.z * 0.7, 1.7, -f.x * 0.7), w.at + Vector3(0, 1.3, 0))
		go(0.2)
		for step in 3:
			var view := {"camera": cam, "people": people, "project": func(x: float, y: float, z: float) -> Variant: return null if cam.is_position_behind(Vector3(x, y, z)) else cam.unproject_position(Vector3(x, y, z))}
			if step == 1:
				ui.talk.use()
			if step == 2:
				ui.talk.key(KEY_2)
			go(1.6)
			for i in 3:
				ui.sync(0.5, view)
				await get_tree().process_frame
			await shot("talk_%s_%d" % [job, step])
		ui.talk.close()
	ui.queue_free()


func _cost() -> void:
	go(8)
	var near := {"far": 0.0}
	for v: String in ["all near", "in the engine room"]:
		look(Vector3(-43.2, ShipPlan.ENGINE + 1.7, 2.4), Vector3(-34, ShipPlan.ENGINE + 0.9, 0))
		if v == "all near": # the worst case: all are in the picture and walk
			for w in people.walkers:
				w.p.place = "engine_room"
				w.p.to = "gun_room"
				w.p.goal = "gun_room"
				w.p.walk = 0.0
			people.setup(sim)
			people.rooms = ShipPlan.ROOMS.keys()
		else:
			people.rooms = null
		people.sync(0.016, cam.transform)
		var most := 0
		var sum := 0
		for i in 600:
			var t := Time.get_ticks_usec()
			people.sync(0.016, cam.transform)
			t = Time.get_ticks_usec() - t
			sum += t
			most = maxi(most, t)
			if v == "all near":
				for w in people.walkers:
					w.p.walk = minf(0.99, w.p.walk + 0.0003)
		print("%s: %d people in the picture, %.2f ms for each picture, most %.2f ms" % [v, people.count, sum / 600.0 / 1000.0, most / 1000.0])
	await get_tree().process_frame


func _part(k: Kit) -> void:
	var m := MeshInstance3D.new()
	m.mesh = k.mesh()
	m.material_override = Models.material()
	add_child(m)


func _plane(u: Ent) -> void:
	var n := Models.node("scout", 0, "camera")
	n.position = Vector3(u.lx, ShipPlan.FLIGHT + 1.7, u.lz)
	add_child(n)


## Floors, low walls, beds, tables and machines, so that the places can be seen.
func _floors() -> void:
	var k := Kit.new()
	for id: String in ShipPlan.ROOMS:
		var room: Dictionary = ShipPlan.ROOMS[id]
		var r: Rect2 = room.r
		if id in ["stairs", "front_stairs"]:
			continue
		var c := r.get_center()
		k.box(r.size.x, 0.12, r.size.y, c.x, room.y - 0.12, c.y, 0x6d767b if room.h > 0.0 else 0x4b5358)
		if room.h > 0.0:
			k.box(r.size.x, minf(room.h, 3.0), 0.1, c.x, room.y, r.position.y, 0x9aa5a8)
			k.box(r.size.x, minf(room.h, 3.0), 0.1, c.x, room.y, r.end.y, 0x9aa5a8)
			k.box(0.1, minf(room.h, 3.0), r.size.y, r.end.x, room.y, c.y, 0x8b979b)
	for place: String in ShipPlan.PLACES.keys() + ["mess"]:
		var home := ShipPeople.place_of(place)
		var y: float = ShipPlan.POINTS[home["in"]].y
		for q: Array in home.posts:
			var f := Vector3(cos(q[2]), 0, sin(q[2]))
			match q[3]:
				"lie":
					k.box(2.0, 0.55, 0.85, q[0], y, q[1], 0xb9c4c6, -q[2], 0, 0, 1.0, 0x4f6f89)
				"sit", "eat":
					k.box(0.42, 0.46, 0.42, q[0] - f.x * 0.06, y, q[1] - f.z * 0.06, 0x5a4632, -q[2])
					k.box(0.5, 0.05, 1.2, q[0] + f.x * 0.62, y + 0.78, q[1] + f.z * 0.62, 0x7d6a50, -q[2])
				"work":
					k.box(0.7, 1.25, 1.3, q[0] + f.x * 0.85, y, q[1] + f.z * 0.85, 0x5d7a76, -q[2], 0, 0.1)
	for l: Array in ShipPlan.LINKS: # stairs
		var line := ShipWays.through(PackedStringArray(l))
		for i in line.size() - 1:
			var d := line[i + 1] - line[i]
			if absf(d.y) < 0.4:
				if line.size() > 2:
					k.beam(line[i] - Vector3(0, 0.07, 0), line[i + 1] - Vector3(0, 0.07, 0) + Vector3(0.01, 0, 0), 0.1, 0x8a9498)
					k.box(1.0, 0.06, 1.0, line[i + 1].x, line[i + 1].y - 0.08, line[i + 1].z, 0x7d888d)
				continue
			var n := ceili(absf(d.y) / 0.2)
			for s in n:
				var p := line[i] + d * ((s + 0.5) / n)
				k.box(maxf(0.28, absf(d.x) / n), 0.05, maxf(0.85, absf(d.z) / n), p.x, p.y - 0.05, p.z, 0x8a9498)
	_part(k)
