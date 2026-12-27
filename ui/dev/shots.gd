extends Node3D
## Shows each screen with believable data over a simple sea, and saves pictures.
## gshot <project> res://ui/dev/shots.tscn -- out=/tmp/w/ui only=map,hangar text=100

var ui: Ui
var sim: UiMockSim
var cam: Camera3D
var out := "/tmp/w/ui"
var only: PackedStringArray = []
var tag := ""
var view := {}
var boxes := {}


func _ready() -> void:
	var text := 100
	for a in OS.get_cmdline_user_args():
		var p := a.split("=")
		if p[0] == "out": out = p[1]
		if p[0] == "only": only = p[1].split(",")
		if p[0] == "text": text = int(p[1])
		if p[0] == "tag": tag = p[1]
		if p[0] == "size":
			var s := p[1].split("x")
			get_window().mode = Window.MODE_WINDOWED
			get_window().size = Vector2i(int(s[0]), int(s[1]))
	DirAccess.make_dir_recursive_absolute(out)
	UiSettings.file = "user://test_ui.cfg" # not the settings of the player
	DirAccess.remove_absolute(UiSettings.file)
	sim = UiMockSim.new()
	_world()
	ui = Ui.new()
	add_child(ui)
	if text != 100:
		UiTheme.k = text / 100.0
		ui._build()
	ui.setup(sim)
	ui.goals.now = ui.goals.steps.find_custom(func(q: Dictionary) -> bool: return q.id == "foundry")
	for i in 80: # some income, for the rates in the top line
		sim.step()
		if i % 20 == 0: ui.refresh()
	view = {"camera": cam, "speed": 1, "gas": 0.66, "rudder": 0.3, "autopilot": "", "station_near": "", "driven": null, "aim_target": null, "look_island": null, "top": {},
		"project": func(x: float, y: float, z: float) -> Variant:
			var p := Vector3(x, y, z)
			return null if cam.is_position_behind(p) else cam.unproject_position(p),
		"height": func(x: float, z: float) -> float: return 8.0 if ui.island_at(x, z) else 0.0,
		"ground": func(s: Vector2) -> Variant:
			var o := cam.project_ray_origin(s)
			var d := cam.project_ray_normal(s)
			if d.y >= -0.001: return null
			var q := o - d * (o.y / d.y)
			return Vector2(q.x, q.z)}
	await _run()
	get_tree().quit()


func _world() -> void:
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color("a9c0cc")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("8fa5b0")
	add_child(e)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	_mesh(PlaneMesh.new(), Color("2c5a72"), Vector3(1200, 0, 800), Vector3(4500, 1, 4500))
	for i in sim.islands:
		var c := CylinderMesh.new()
		c.top_radius = i.r * 0.8
		c.bottom_radius = i.r * 1.02
		c.height = 12
		c.radial_segments = 14
		_mesh(c, Color("8d9a63"), Vector3(i.x, 3, i.z))
		var h := CylinderMesh.new()
		h.top_radius = i.r * 0.12
		h.bottom_radius = i.r * 0.4
		h.height = 26
		h.radial_segments = 7
		_mesh(h, Color("7d7f6a"), Vector3(i.x - i.r * 0.2, 16, i.z - i.r * 0.2))
	for u in sim.units:
		if u.deck: continue
		var b := BoxMesh.new()
		b.size = Vector3(100, 14, 26) if u.type == "carrier" else Vector3(u.r * 2, 2.5, u.r * 1.2)
		var m := _mesh(b, Color("8b949a") if u.side == 0 else Color("6b4a48"), Vector3(u.x, u.alt + (7 if u.type == "carrier" else 9 if u.type == "tank" else 1), u.z))
		m.rotation.y = -u.a
		boxes[u.id] = m
	for b in sim.buildings:
		var q := BoxMesh.new()
		q.size = Vector3(9, 9, 9)
		_mesh(q, Color("9a9488"), Vector3(b.x, 12, b.z))
	cam = Camera3D.new()
	cam.far = 6000
	add_child(cam)


func _mesh(m: PrimitiveMesh, c: Color, at: Vector3, s := Vector3.ONE) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	i.mesh = m
	i.material_override = mat
	i.position = at
	i.scale = s if m is not PlaneMesh else s / 2
	add_child(i)
	return i


func above(x: float, z: float, h: float) -> void:
	cam.fov = 50
	cam.position = Vector3(x, h, z + h * 0.35)
	cam.look_at(Vector3(x, 0, z))


func eye(p: Vector3, a: float, pitch := -0.05, fov := 65.0) -> void:
	cam.fov = fov
	cam.position = p
	cam.look_at(p + Vector3(cos(a) * cos(pitch), sin(pitch), sin(a) * cos(pitch)))


func shot(name: String, mouse := Vector2(-1, -1)) -> void:
	if only.size() and name not in only and only[0] != "ship": return
	ui.map.inside = mouse.x >= 0
	if mouse.x >= 0: ui.map.mouse = mouse
	for i in 4:
		ui.sync(0.05, view)
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out, name, tag])


## Jobs of islands: a stronghold, a port, a change, silent guns, a sunk boat.
func _jobs() -> void:
	var cinder: Object = sim.island("cinder")
	var salt: Object = sim.island("saltmarsh")
	var harrow: Object = sim.island("harrow")
	var had := sim.buildings.duplicate()
	ui.used["job"] = true # else the jobs come with the third island
	ui.open_island("saltmarsh")
	ui.side._tip = func(): return ui.side._job_words(salt, "port")
	ui.refresh()
	above(560, 1000, 760)
	await shot("map_jobs_tip")
	ui.side._tip = func(): return ui.side._job_words(salt, "hold")
	await shot("map_jobs_tip2")
	for n in 4:
		sim.put("flak", 0, cinder, 5 + n)
	cinder.silent.assign(IsleRoles.over_limit(cinder, 3))
	salt.job = "port"
	cinder.lost_t = sim.t - 30.0
	harrow.known_job = "hold"
	ui.open_island("cinder")
	above(560, 760, 760)
	await shot("map_jobs")
	var c := ui.carrier()
	var home := Vector2(c.x, c.z)
	c.px = 1050.0; c.x = 1050.0; c.pz = 1200.0; c.z = 1200.0
	cinder.lost_t = -999.0
	above(1000, 800, 1400)
	ui.supplies.toggle()
	await shot("map_jobs_port")
	ui.supplies.toggle()
	c.px = home.x; c.x = home.x; c.pz = home.y; c.z = home.y
	cinder.job = "hold"
	cinder.job_t = 32.0
	above(1200, 800, 1750)
	await shot("map_jobs_change")
	ui.open_island("harrow")
	await shot("map_jobs_enemy")
	# nobody is free: grey, with the reason
	var bay := c.bay.duplicate()
	c.bay.clear()
	ui.open_island("harrow")
	await shot("map_send_none")
	c.bay = bay
	ui.open_island("skerry")
	await shot("map_send_unseen")
	# the best place for a Port, far from the ship
	salt.job = "supply"
	var tern: Object = sim.island("tern")
	var was: Array = [tern.owner, tern.known]
	tern.owner = 0
	tern.known = 0
	sim.put("pump", 0, tern, 3)
	c.px = 60.0; c.x = 60.0; c.pz = 60.0; c.z = 60.0
	ui.goals.now = ui.goals._at("six")
	ui.side._port_t = -99.0
	ui.open_island("tern")
	await shot("map_jobs_best")
	ui.goals.now = ui.goals._at("foundry")
	c.px = home.x; c.x = home.x; c.pz = home.y; c.z = home.y
	sim.buildings.erase(tern.buildings.pop_back())
	tern.owner = was[0]
	tern.known = was[1]
	for b in sim.buildings.filter(func(q: Ent) -> bool: return not had.has(q)):
		sim.buildings.erase(b)
		cinder.buildings.erase(b)
	cinder.job = "supply"
	cinder.job_t = 0.0
	cinder.silent.clear()
	salt.job = "supply"
	cinder.lost_t = -999.0
	harrow.known_job = ""


## The crew at a quiet moment, and in a battle with a fire, hurt people and a dead one.
func _crew(c: Ent) -> void:
	var crew: ShipCrew = sim.sides[0].crew
	var was: Dictionary = c.sys.duplicate(true)
	for k in c.sys: c.sys[k].hp = 100.0
	ui.mode = "crew"
	for kind in ["watch", "battle"]:
		var n := {}
		for p in crew.people:
			var i: int = n.get(p.job, 0)
			n[p.job] = i + 1
			var posts: Array = CrewRules.JOBS[p.job][kind]
			p.place = posts[i][0] if i < posts.size() else "cabins"
			p.goal = p.place
			p.task = posts[i][1] if i < posts.size() else "rest"
		if kind == "watch":
			for i in crew.people.size(): crew.people[i].skill = [1.0, 2.3, 1.4, 0.2, 3.0][i % 5]
			await shot("crew")
	c.sys = was
	c.sys.guns.hp = 0.0
	c.sys.guns.out = true
	crew.fires = {"radar": {"key": "radar", "heat": 0.5, "since": sim.t}}
	crew.fixing = "guns"
	crew.fire_rule = "target"
	var them := crew.people
	for i in 3:
		them[i].task = "fire"; them[i].goal = "radar"; them[i].place = "radar"; them[i].thing = "radar"
	them[2].place = "engine_room"; them[2].to = "radar"; them[2].run = true
	them[4].task = "repair"; them[4].thing = "guns"; them[4].place = "gun_room"; them[4].goal = "gun_room"
	them[5].task = "heal"; them[5].hp = 31.0; them[5].place = "sick_bay"; them[5].goal = "sick_bay"
	them[7].task = "carried"; them[7].hp = 12.0; them[7].to = "sick_bay"; them[7].goal = "sick_bay"
	them[8].task = "dead"; them[8].hp = 0.0
	them[9].task = "dead"; them[9].hp = 0.0; them[9].relief = sim.t + 40.0
	them[11].hp = 58.0
	ui.event({"type": "crew_hurt", "name": them[5].name})
	ui.event({"type": "crew_hurt", "name": them[7].name})
	ui.time += 1.0
	ui.refresh()
	await get_tree().process_frame
	ui.refresh()
	await shot("crew_battle")
	for p in them: p.hp = 100.0; p.task = "rest"; p.to = ""
	crew.fires = {}
	c.sys.guns.out = false
	c.sys.guns.hp = 82.0
	ui.toasts.reset()


## The Ship station in the states of a war, on the real rules: the mock has no shipbuilding.
func _ship() -> void:
	var s := war()
	var r: ShipRefit = s.sides[0].refit
	ui.goals.now = 0
	eye(Vector3(200, 30, 700), -0.55)
	# the first minute
	ui.mode = "bridge"
	view.slot_near = "port_room"
	await shot("ship_near")
	ui.opening.show_card()
	await shot("ship_opening")
	ui.opening.close()
	ui.toasts.reset()
	ui.toast("Tank lost.", "danger", Vector2(500, 700))
	ui.event({"type": "say", "text": Rival.LINES.fight.patient, "at": null, "kind": Rival.SPEAKS})
	ui.event({"type": "say", "text": "She looks at Anvil: \"All units meet there. No hurry.\" Send units there, or build a gun tower.", "at": {"x": 1200.0, "z": 700.0}, "kind": Rival.RADIO})
	await shot("ship_rival")
	ui.mode = "map"
	ui.toasts.page.toggle()
	await shot("ship_rival_page")
	ui.toasts.page.close()
	ui.toasts.reset()
	ui.mode = "bridge"
	ui.build.open("port_room")
	await shot("ship_e_rests")
	r.slots.fore_star.state = "empty"
	ui.build.open("fore_star")
	ui.build.place_ui.step(1)
	await shot("ship_e_bay")
	ui.build.close()
	view.slot_near = ""
	ui.mode = "ship"
	ui.ship.open("port_room")
	await shot("ship_start")
	# a free place, the keys are on the second choice
	s.island("cinder").owner = 0
	s.island("cinder").known = 0
	ui.ship.open("bow_mount")
	ui.ship.place_ui.step(1)
	ui.ship.place_ui.step(1)
	await shot("ship_free")
	ui.ship.place_ui.leave_list()
	# the old engine is too weak: what can stand there in its place
	r.slots.hull = one("ok", "plates")
	r.slots.fore_star = one("ok", "tanks")
	r.slots.aft_port = one("ok", "stores")
	RefitRules.refresh(s)
	ui.ship.open("engine")
	await shot("ship_replace_island")
	s.island("cinder").owner = 0
	s.sides[0].steel = 60.0
	await shot("ship_replace")
	r.slots.engine.hp = 40.0
	RefitRules.refresh(s)
	await shot("ship_engine_hurt")
	r.slots.engine.hp = 100.0
	RefitRules.refresh(s)
	ui.ship.open("bow_gun")
	await shot("ship_replace_gun")
	ui.ship.open("aft_port")
	await shot("ship_place")
	ui.ship.place_ui.pick(ui.ship.place_ui.rows.find_custom(func(c: UiPlace.Choice) -> bool: return c.do == "list"))
	await shot("ship_replace_bay")
	ui.ship.place_ui.leave_list()
	ui.ship.open("engine")
	ui.ship.place_ui.pick(0)
	ui.refresh()
	await shot("ship_replace_work")
	r.queue.clear()
	r.slots.hull = one("empty", "")
	r.slots.fore_star = one("empty", "")
	r.slots.aft_port = one("empty", "")
	# work, and a queue
	s.sides[0].steel = 90.0
	r.slots.port_room = one("empty", "")
	RefitRules.order(s, "port_room", "build", "sick_bay")
	RefitRules.order(s, "aft_star", "clear")
	RefitRules.order(s, "star_room", "open")
	RefitRules.order(s, "bow_mount", "build", "tubes")
	r.queue[0].done = 0.44
	ui.event({"type": "refit", "slot": "aft_star", "do": "build", "item": "mast", "text": "Radar mast ready: the ship sees 300 → 405 m. Repair is slower: 100% → 50%."})
	ui.ship.open("star_room")
	await shot("ship_work")
	ui.toasts.reset()
	full(s)
	ui.ship.open("aft_star")
	ui.ship.place_ui.step(1)
	ui.ship.place_ui.pick(0)
	ui.ship.place_ui.step(1)
	await shot("ship_full")
	await _marks(s)
	full(s)
	ui.ship.open("deck_mount")
	await shot("ship_wreck")
	r.slots.aft_port = one("empty", "")
	for i in s.islands:
		if i.id in ["foundry", "saltmarsh", "kettle", "tern", "harrow"]:
			i.owner = 0
	RefitRules.refresh(s)
	ui.ship.open("aft_port")
	await shot("ship_bay")
	ui.ship.open("bow_gun")
	await shot("ship_stop")
	r.slots.engine = one("ok", "old_engine")
	r.slots.aft_port = one("ok", "generator")
	for id: String in ["deck_mount", "bow_mount"]:
		r.slots[id] = one("ok", "flak")
	s.sides[0].crew.people.filter(func(p: Person) -> bool: return p.job == "gunner")[0].hp = 0.0
	RefitRules.refresh(s)
	ui.ship.open("bow_mount")
	await shot("ship_few")
	r.slots.engine = one("ok", "big_engine")
	r.slots.bow_mount = one("empty", "")
	r.slots.aft_port = one("empty", "")
	RefitRules.refresh(s)
	# the other screens
	r.slots.deck_mount = one("empty", "")
	var more := CrewRules.make(9).people # four more people live in the bunks
	for i: int in [0, 6, 14, 18]:
		more[i].id = 100 + i
		s.sides[0].crew.people.append(more[i])
	for m in ["engine", "hangar", "crew", "weapons"]:
		ui.mode = m
		await shot("ship_" + m)
	ui.mode = "engine" # free power, and the pointer on Fight
	s.carrier(0).sys.engine.power = 1
	s.carrier(0).sys.guns.power = 1
	r.slots.star_room.on = false
	RefitRules.refresh(s)
	await shot("ship_engine_free")
	ui.engine.sets.fight.hot = true
	ui.refresh()
	await shot("ship_engine_fight")
	ui.engine.sets.fight.hot = false
	ui.engine.use("sail")
	await shot("ship_engine_sail")
	r.slots.star_room.on = true
	RefitRules.refresh(s)
	if "wrecks" in s and ui.wrecks().is_empty():
		s.wrecks.assign([{"id": "a", "name": "Old ferry", "x": 420.0, "z": 610.0, "steel": 18.0, "found": 0.4, "known": true}])
	ui.mode = "helm"
	r.slots.hull = one("ok", "armour")
	RefitRules.refresh(s)
	await shot("ship_helm")
	ui.mode = "crew"
	await shot("ship_crew_few")
	ui.mode = "map"
	above(s.carrier(0).x, s.carrier(0).z, 500)
	await shot("ship_map")
	s.over = {"win": true, "t": 1500.0}
	ui.mode = "end"
	await shot("ship_end")
	ui.mode = "map"
	ui.setup(sim)


## Upgrades and roles on the Ship station, the posts of the crew, and another job for a person.
func _marks(s: Sim) -> void:
	var r: ShipRefit = s.sides[0].refit
	var side := s.sides[0]
	for id: String in r.slots:
		r.slots[id].hp = 100.0
		r.slots[id].on = true
	r.slots.deck_mount = one("ok", "launcher")
	r.slots.fore_star = one("empty", "")
	for q: Array in [["engine", 2], ["repair", 1], ["radar", 1], ["guns", 2]]:
		s.carrier(0).sys[q[0]].power = q[1]
	side.steel = 64.0
	RefitRules.refresh(s)
	s.events.clear()
	# no upgrade yet: two cards. Then the keys are on the first one
	ui.ship.open("star_room")
	await shot("ship_mark_choice")
	ui.ship.open("engine")
	await shot("ship_mark_engine")
	ui.ship.open("star_room")
	ui.ship.key(KEY_ENTER)
	await shot("ship_mark_keys")
	ui.ship.place_ui.leave_list()
	# a free place shows what can be upgraded
	ui.ship.open("fore_star")
	await shot("ship_mark_plan")
	r.slots.star_room.mark = "dock_shop" # the list shows what fits it
	RefitRules.refresh(s)
	ui.ship.open("engine")
	ui.ship.open("fore_star")
	await shot("ship_mark_fits")
	# two of three, the next one makes the role
	r.slots.star_room.mark = "shell_shop"
	r.slots.engine.mark = "race_engine"
	RefitRules.refresh(s)
	ui.ship.open("bow_gun")
	await shot("ship_mark_two")
	ui.ship.roles.open()
	await shot("ship_roles")
	r.slots.fore_port.mark = "flight_store"
	r.slots.bow_mount.mark = "search_radar"
	RefitRules.refresh(s)
	ui.ship.roles.hide()
	await shot("ship_hopeless")
	r.slots.fore_port.mark = ""
	r.slots.bow_mount.mark = ""
	RefitRules.refresh(s)
	ui.ship.roles.hide()
	# in work: a hidden lamp
	RefitRules.order(s, "bow_gun", "mark", "twin_gun")
	r.queue[0].done = 0.4
	await shot("ship_mark_work")
	r.slots.fore_port.hp = 30.0
	r.mend = "fore_port"
	ui.refresh()
	await shot("ship_mark_mend")
	r.slots.fore_port.hp = 100.0
	r.mend = ""
	r.queue.clear()
	r.slots.bow_gun.mark = "twin_gun"
	s.events.clear()
	RefitRules.refresh(s)
	for e in s.events:
		ui.event(e)
	s.events.clear()
	ui.ship.open("star_room")
	await shot("ship_mark_role")
	ui.toasts.reset()
	ui.ship.open("bow_mount")
	await shot("ship_mark_mast")
	ui.ship.open("fore_port") # the longest cards
	await shot("ship_mark_long")
	# four of four: another thing cannot have one
	r.slots.fore_port.mark = "assembly"
	RefitRules.refresh(s)
	ui.ship.open("bow_mount")
	await shot("ship_mark_limit")
	ui.mode = "bridge"
	view.slot_near = "star_room"
	ui.build.open("star_room")
	await shot("ship_mark_place")
	ui.build.close()
	view.slot_near = ""
	# a yard ship builds two units
	for q: Array in [["star_room", "dock_shop"], ["engine", "tug_engine"], ["bow_gun", ""]]:
		r.slots[q[0]].mark = q[1]
	RefitRules.refresh(s)
	s.carrier(0).queue.assign([{"type": "tank", "left": 4.0, "kit": "robots"}, {"type": "striker", "left": 11.0, "kit": "bomb"}, {"type": "scout", "left": 8.0, "kit": "camera"}])
	ui.mode = "hangar"
	await shot("ship_mark_yard")
	s.carrier(0).queue.clear()
	# the crew with its posts
	CrewRules.step(s)
	ui.mode = "crew"
	await shot("ship_posts")
	var p: Person = ui.crew.groups.engineer.rows[3].own._sorted(side.crew).filter(func(q: Person) -> bool: return q.job == "soldier")[1]
	ui.crew.learn.open(p.id, ui.crew.groups.soldier.rows[1])
	ui.crew.learn.step(1)
	await shot("ship_learn")
	side.men = 0.0
	ui.crew.learn.open(ui.crew.groups.gunner.rows[0].who, ui.crew.groups.gunner.rows[0])
	await shot("ship_learn_no")
	side.men = 14.0
	ui.crew.learn.close()
	CrewRules.change_job(s, p.id, "gunner")
	ui.event({"type": "refit", "slot": "aft_star", "do": "build", "item": "mast", "text": "Radar mast ready: the ship sees 300 → 405 m. Repair is slower: 100% → 50%. Guns load slower: 100% → 65%."})
	await shot("ship_learns")
	ui.toasts.reset()
	for id: String in r.slots:
		r.slots[id].mark = ""
	# the goal that teaches it
	for i in s.islands:
		if i.id in ["cinder", "foundry"]:
			i.owner = 0
	ui.goals.reset()
	s.place("pump", 0, s.island("cinder"), 1, true)
	for m in ["bridge", "ship"]:
		ui.mode = m
		ui.ship.open("aft_star")
		await shot("ship_mark_goal_" + m)
	ui.mode = "pause"
	ui.menu.open("help")
	await shot("ship_help")
	ui.menu.open("")
	ui.mode = "ship"


func one(state: String, item: String, hp := 100.0) -> Dictionary:
	return {"mark": "", "state": state, "item": item, "hp": hp if state == "ok" else 0.0, "on": true, "find": "", "stop": "", "manned": true, "since": 0.0}


## A real war at its start, on the screen instead of the mock
func war() -> Sim:
	var s := Sim.new("easy", 7)
	ui.setup(s)
	s.events.clear()
	return s


## A ship after half an hour of war: much is built, some things are hurt.
func full(s: Sim) -> void:
	var r: ShipRefit = s.sides[0].refit
	r.queue.clear()
	s.sides[0].steel = 31.0
	r.slots.port_room = one("ok", "sick_bay")
	r.slots.star_room = one("ok", "workshop")
	r.slots.aft_port = one("ok", "generator")
	r.slots.aft_star = one("ok", "magazine", 58.0)
	r.slots.fore_port = one("ok", "stores")
	r.slots.fore_star = one("ok", "bunks")
	r.slots.engine = one("ok", "big_engine")
	r.slots.bow_gun = one("ok", "heavy_gun", 30.0)
	r.slots.bow_mount = one("ok", "mast")
	r.slots.bow_mount.on = false
	r.slots.deck_mount = one("wreck", "launcher")
	r.slots.hull = one("ok", "plates")


func _run() -> void:
	var c := ui.carrier()
	var cinder: Object = sim.island("cinder")
	var foundry: Object = sim.island("foundry")
	if only.size() == 0 or only[0].begins_with("ship"):
		await _ship()
		if only.size():
			return
	# title and menus
	eye(Vector3(120, 45, 820), -0.7, -0.12)
	ui.can_continue = true
	ui.mode = "title"
	await shot("title")
	for p in ["levels", "settings", "help", "controls", "keys"]:
		ui.menu.open(p)
		await shot(p)
	ui.menu.ask("home")
	ui.menu._want = KEY_R
	ui.menu._keys_look("R is the key for Cruise missile. Press it again to swap the two keys.", true)
	await shot("keys_clash")
	ui.mode = "pause"
	await shot("pause")
	sim.over = {"win": true, "t": 2310.0}
	ui.mode = "end"
	await shot("end")
	sim.over = null
	# bridge
	var good := [c.hp, sim.sides[0].fuel]
	c.hp = 900
	sim.sides[0].fuel = 3
	ui.mode = "map"
	above(560, 760, 760)
	await shot("alarm")
	c.hp = good[0]
	sim.sides[0].fuel = good[1]
	ui.toasts.reset()
	eye(Vector3(c.x, 30, c.z), -0.55)
	ui.mode = "bridge"
	view.station_near = "map"
	view.look_island = cinder
	await shot("bridge")
	view.station_near = ""
	ui.mode = "helm"
	await shot("helm")
	ui.show_keys(true)
	await shot("helm_keys")
	ui.show_keys(false)
	# map
	ui.mode = "map"
	ui.supplies.toggle()
	await shot("supplies")
	var was: Array = [cinder.job, cinder.job_t, sim.sides[0].steel]
	cinder.job = "port"
	cinder.job_t = 0.0
	sim.sides[0].steel = 96.0
	await shot("supplies_trade")
	sim.sides[0].trade_t = 12.0
	await shot("supplies_trade_wait")
	sim.sides[0].trade_t = 0.0
	cinder.job = was[0]
	cinder.job_t = was[1]
	sim.sides[0].steel = was[2]
	ui.supplies.toggle()
	above(1200, 800, 1750)
	await shot("map_far")
	ui.toast("Your carrier is under fire.", "danger")
	ui.toast("Supply depot ready on Saltmarsh.", "good", sim.island("saltmarsh"))
	above(560, 760, 760)
	ui.open_island("cinder")
	await shot("map_ours")
	ui.toasts.add("The enemy took Cinder.", "danger", Vector2(440, 512), true)
	ui.toasts.page.toggle()
	await shot("map_messages")
	ui.toasts.page.close()
	ui.open_island("foundry")
	await shot("map_enemy")
	await _jobs()
	ui.show_keys(true)
	await shot("map_keys")
	ui.show_keys(false)
	var ids := []
	for u in ui.mine:
		if u.type == "tank" and not ui.aboard.has(u.id): ids.append(u.id)
	ui.select(ids)
	await shot("map_units", cam.unproject_position(Vector3(foundry.x + 30, 0, foundry.z + 50)))
	ui.select([ids[1]])
	await shot("map_one", Vector2(600, 600))
	above(720, 850, 130)
	ui.select(ids)
	await shot("map_near", Vector2(560, 300))
	ui.select([])
	ui.select([c.id])
	above(c.x, c.z, 400)
	await shot("map_carrier")
	ui.select([])
	ui.toasts.reset()
	# hangar
	ui.mode = "hangar"
	eye(Vector3(c.x - 100, 60, c.z + 80), -0.75, -0.35)
	await shot("hangar")
	var had := [sim.sides[0].steel, sim.sides[0].fuel]
	sim.sides[0].steel = 5.0
	sim.sides[0].fuel = 2.0
	ui.toasts.reset()
	ui.toasts.add("The enemy took Cinder.", "danger", Vector2(440, 512), true)
	ui.goals.steps[ui.goals.now].hangar = "On the card Scout plane, click Build"
	ui.refresh()
	ui.toast("The enemy sank the supply boat of Cinder with 12 Fuel. A new one is ready in 40 s.", "danger", sim.island("cinder"))
	await shot("hangar_short")
	sim.sides[0].steel = had[0]
	sim.sides[0].fuel = had[1]
	ui.show_keys(true)
	await shot("hangar_keys")
	ui.show_keys(false)
	ui.mode = "engine"
	await shot("engine")
	sim.sides[0].carrier.sys.guns.out = true
	var cell: UiEngine.Power = ui.engine.cols.repair.bar # the pointer on its last cell
	cell.hover = 4
	ui.refresh()
	await shot("engine_takes")
	cell.hover = -1
	sim.sides[0].carrier.sys.guns.out = false
	await _crew(c)
	# weapons
	ui.mode = "weapons"
	var foe: Ent = null
	for u in sim.units:
		if u.side == 1 and u.type == "gunboat": foe = u
	eye(Vector3(foe.x - 130, 22, foe.z + 60), atan2(-60, 130) + 0.03, -0.11, 40)
	view.aim_target = null # targets need a real war: see main/dev/play.gd
	view.look_island = null
	c.cd = 0.4
	var m := Ent.new()
	m.kind = "missile"; m.side = 1; m.x = c.x + 420; m.z = c.z - 260; m.a = atan2(260, -420)
	sim.missiles.append(m)
	await shot("weapons")
	sim.missiles.clear()
	# vehicles
	ui.mode = "vehicles"
	var tank := ui.ent(ids[0])
	view.driven = tank
	tank.ta = -0.2
	tank.cd = 0.5
	view.aim_target = null
	eye(Vector3(tank.x - 16, 20, tank.z + 6), -0.3, -0.12, 60)
	await shot("vehicles")
	var scout: Ent = null
	for u in sim.units:
		if u.type == "scout" and u.alt > 0: scout = u
	view.driven = scout
	eye(Vector3(scout.x - 24, 68, scout.z + 10), -0.5, -0.12, 60)
	await shot("drone")
	view.top = {"spot": {"zoom": 4.2, "aim": 0.7, "target": null, "dist": 312.0}}
	eye(Vector3(foe.x + 110, 60, foe.z - 60), atan2(60, -110), -0.44, 26)
	await shot("camera")
