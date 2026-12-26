extends Node
## Rooms get new models while people walk through them, with a real picture each frame. It finds crashes of the renderer that headless tests cannot find.
## gshot . --fixed-fps 10 --resolution 320x180 res://main/dev/rooms_test.tscn -- [seconds]

var g: Game


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var seconds := float(a[0]) if a.size() > 0 else 100.0
	seed(5)
	UiSettings.file = "user://test_rooms.cfg"
	Game.save_file = "user://test_rooms.json"
	g = Game.new()
	g.auto_pause = false
	add_child(g)
	await get_tree().process_frame
	g.start("easy")
	g.ui.opening.close() # it stops the time
	var s := g.sim
	var rebuilt := 0
	var moves := 0
	var welds := 0
	var masks := 0
	var mask := {}
	var keys := {}
	var layers := {}
	var end := s.t + seconds
	g.set_speed(2)
	while s.t < end:
		s.sides[0].steel = 500.0
		s.sides[0].men = 50.0
		g.feet = Vector3(-38, ShipPlan.MAIN, 0) # in the passage, both rooms are beside it
		for w in g.people.walkers: # or beside somebody who welds
			if w.done() and w.body.act in ["weld", "weld_low"]:
				g.feet = w.at
				break
		g.yaw += 0.05
		for id: String in RefitRules.SLOTS:
			var one: Dictionary = s.sides[0].refit.slots[id]
			for order: Array in [["clear", ""], ["build", "bunks"], ["build", "stores"], ["build", "generator"], ["build", "sick_bay"], ["build", "workshop"]]:
				if RefitRules.can(s, id, order[0], order[1]) == "" and not (order[0] == "clear" and one.state == "ok" and rebuilt % 3):
					RefitRules.order(s, id, order[0], order[1])
					break
		await get_tree().process_frame
		for id: String in g.inside.rooms:
			var body: Object = g.inside.rooms[id].body
			if body == null: # its first model is not ready
				continue
			if keys.has(id) and keys[id] != body.get_instance_id():
				rebuilt += 1
			keys[id] = body.get_instance_id()
		for n in g.people._torches:
			if n.visible:
				welds += 1
				var now: int = n.get_child(1).light_cull_mask
				if mask.get(n, now) != now:
					masks += 1
				mask[n] = now
		for w in g.people.walkers:
			if layers.has(w.p.id) and layers[w.p.id] != w.body._body.layers:
				moves += 1
			layers[w.p.id] = w.body._body.layers
	print("ok: %d rooms with a new model, %d times a person changed the room, %d pictures with a torch, its lamps changed %d times, %d s" % [rebuilt, moves, welds, masks, seconds])
	get_tree().quit()
