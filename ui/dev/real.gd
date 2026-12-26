extends "res://ui/dev/shots.gd"
## The UI on the real Sim, when sim/sim.gd is in the project: a short war, all modes and all events, headless.

func _ready() -> void:
	if not ResourceLoader.exists("res://sim/sim.gd"):
		print("no sim/sim.gd here")
		get_tree().quit()
		return
	var real = load("res://sim/sim.gd").new("easy", 7)
	cam = Camera3D.new()
	add_child(cam)
	cam.far = 6000
	ui = Ui.new()
	add_child(ui)
	ui.setup(real)
	view = {"camera": cam, "speed": 1, "project": func(x: float, y: float, z: float) -> Variant:
			var p := Vector3(x, y, z)
			return null if cam.is_position_behind(p) else cam.unproject_position(p)}
	view.ground = func(s: Vector2) -> Variant: return Vector2(cam.position.x, cam.position.z)
	above(1200, 800, 1750)
	var cinder = real.island("cinder")
	var said := {}
	var goals := []
	for i in 6000:
		if i == 50: real.sail_to(cinder.dock_at.x, cinder.dock_at.y)
		if i == 300: ui.mode = "map"; ui.send_tanks(cinder)
		if i == 1500:
			ui.open_island("cinder")
			ui.result(real.build(0, cinder, "pump"))
		if i == 1600: ui.select(ui.mine.map(func(u): return u.id))
		if i % 400 == 0: ui.result(real.train(ui.carrier(), ["tank", "scout", "gunboat", "striker"][i / 400 % 4]))
		if i > 1800 and i % 100 == 0:
			ui.mode = ["map", "hangar", "engine", "helm", "weapons", "vehicles"][i / 100 % 6]
			view.driven = ui.mine[0]
			for e in real.units:
				if e.side == 1: view.aim_target = e
			if ui.mode == "map":
				var l: Array = real.islands
				ui.open_island(l[i / 600 % l.size()].id)
				ui.send_tanks(l[i / 600 % l.size()])
				if i % 1200 == 0: ui.select([ui.mine[i % ui.mine.size()].id])
		real.frame(0.1)
		real.step()
		for e in real.events: ui.event(e)
		real.events.clear()
		ui.sync(0.1, view)
		for q in ui.toasts.said: said[q] = true
		if goals.is_empty() or goals[-1] != ui.goals.text: goals.append(ui.goals.text)
		if i % 20 == 0: await get_tree().process_frame
	print("goals: ", "\n  ".join(goals))
	print("messages:\n  ", "\n  ".join(said.keys()))
	get_tree().quit()
