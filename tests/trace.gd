extends SceneTree
## Prints the state of a war, to compare with the browser version (tests/trace.mjs).
## At the end of the port, wars were the same for 5 to 10 minutes, and whole duels to the last digit. Since then three
## small things differ on purpose, so a war drifts earlier: an aircraft does not stop for one step when its order ends
## or when it touches the deck, and a lifter lands softly.
## godot --headless --path . --script tests/trace.gd -- <level> <seed> <every n steps> <last step> [first step] [duel]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var s := Sim.new(args[0], int(args[1]), true)
	s.nav = NavExact.make(s.islands, 6.0)
	s.nav_big = NavExact.make(s.islands, 38.0)
	var first := int(args[4]) if args.size() > 4 else 0
	if args.size() > 5 and args[5] == "duel": # the carriers start near each other, without the shield
		s.island("kettle").owner = 0
		s.carrier(0).x = 1400.0
		s.carrier(0).z = 1250.0
		s.carrier(1).x = 1800.0
		s.carrier(1).z = 1180.0
		for side in s.sides:
			side.carrier.missiles = 4
	for i in range(1, int(args[3]) + 1):
		if s.over != null:
			break
		s.step()
		s.events.clear()
		if i % int(args[2]) == 0 and i >= first:
			_print_state(s, i)
	print("over ", JSON.stringify(s.over))
	quit()


func _n(value: float) -> String:
	return "%.6f" % (0.0 if absf(value) < 5e-7 else value)


func _print_state(s: Sim, i: int) -> void:
	var goods := PackedStringArray()
	for side in s.sides:
		goods.append("%s %s %d %d bay %d" % [_n(side.steel), _n(side.fuel), side.lost, side.built, side.carrier.bay.size()])
	var owners := PackedStringArray()
	for one in s.islands:
		owners.append(str(one.owner))
	print("# %d dice %d units %d buildings %d shots %d | %s | %s" % [i, s._dice, s.units.size(), s.buildings.size(), s.shots.size(), " | ".join(goods), ",".join(owners)])
	for u: Ent in s.units + s.buildings + s.missiles + s.torps:
		var order: String = u.order.t if u.kind == "unit" else ""
		var kit := "" if u.type == "flak" and u.kit == "" else u.kit
		print("%d %d %s %d %s %s %s hp %s %s cd %s aim %d %s" % [i, u.id, u.type, u.side, _n(u.x), _n(u.z), _n(u.a), _n(0.0 if u.kind == "torp" else u.hp), order, _n(u.cd), u.aim, kit])
