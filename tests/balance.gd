extends SceneTree
## Lets the computer play both sides and prints who wins.
## godot --headless --path . --script tests/balance.gd -- <level> <first seed> <count>
## A fourth argument "supply" or "hold": the computer in the place of the player gives this job to all its islands. "mix" = like the enemy.
## Level "bare_normal" (easy, hard): the computer in the place of the player does not build the ship.
## "normal@gun" (plane, yard, none): the ship gets the upgrades of this role, or none. "normal@gun0": the same things without upgrades. Without it the seed chooses. See ShipBrain.PLANS.
## At the end: the goods that the player has not spent, each 5 minutes. "dry": minutes with less than 3 Fuel. "full": minutes with as many units as the computer wants.
## The seeds are k * 77, like in the browser version. Level "idle" = easy, and the player does nothing.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var name := args[0] if args.size() > 0 else "normal"
	var level := name.get_slice("@", 0)
	var plan := name.get_slice("@", 1) if "@" in name else ""
	var first := int(args[1]) if args.size() > 1 else 1
	var count := int(args[2]) if args.size() > 2 else 4
	var wins := 0
	var goods := {} # minute -> [[steel, men, fuel] of each war that still goes on]
	for k in range(first, first + count):
		var idle := level == "idle"
		var bare := level.begins_with("bare_")
		var s := Sim.new("easy" if idle else level.trim_prefix("bare_"), k * 77, not idle)
		if args.size() > 3 and not idle:
			s.brains[1].jobs = args[3]
		if bare:
			s.brains[1].ship_too = false
		s.sides[0].refit.plan = plan
		var role_t := 0.0 # minutes with a full role
		var first_mark := 0.0 # minute of the first upgrade that is ready
		var role_at := 0.0 # minute when the ship got its full role
		var dry := 0.0 # minutes without Fuel for a tank
		var full := 0.0 # minutes with as many units as the computer wants
		var began := Time.get_ticks_usec()
		var steps := 0
		var most := 0
		while s.over == null and s.t < 4500.0:
			s.step()
			s.events.clear()
			steps += 1
			role_t += Sim.DT / 60.0 if s.sides[0].refit.part >= 1.0 else 0.0
			most = maxi(most, s.units.size())
			dry += Sim.DT / 60.0 if s.sides[0].fuel < 3.0 else 0.0
			if steps % 50 == 0:
				full += Sim.DT * 50.0 / 60.0 if s.count(0) + s.queued(0) >= (s.brains[1].plan.max if s.brains.size() > 1 else SupplyRules.MOST) else 0.0
				if first_mark == 0.0 and s.sides[0].refit.slots.values().any(func(one: Dictionary) -> bool: return one.mark != ""):
					first_mark = s.t / 60.0
				if role_at == 0.0 and s.sides[0].refit.part >= 1.0:
					role_at = s.t / 60.0
			if steps % 3000 == 0:
				goods.get_or_add(steps / 600, []).append([s.sides[0].steel, s.sides[0].men, s.sides[0].fuel])
		var win: bool = s.over != null and s.over.win
		wins += 1 if win else 0
		var result := "win " if win else ("loss" if s.over != null else "open")
		var cost := (Time.get_ticks_usec() - began) / 1000.0 / steps
		var ok := PackedStringArray()
		for one: Dictionary in s.sides[0].refit.slots.values():
			if one.state == "ok":
				ok.append(one.item if one.mark == "" else one.mark.to_upper())
		var r := s.sides[0].refit
		print("%s k %d %s %5.1f min, %.2f ms each step, most units %d, lost %d / %d, ship %d / %d, %d places, %d wrecks, %d steel, %d men, %s %.1f min, plan %s, first upgrade %.1f, role %.1f, dry %.1f, full %.1f: %s" % [
			name, k, result, s.t / 60.0, cost, most, s.sides[0].lost, s.sides[1].lost, s.carrier(0).hp, s.carrier(1).hp, ok.size(), r.found, s.sides[0].steel, s.sides[0].men, ("half " if r.part < 1.0 else "") + r.role if r.role != "" else "no role", role_t, ShipBrain.plan_of(s), first_mark, role_at, dry, full, " ".join(ok)])
	for m: int in goods:
		var sum := [0.0, 0.0, 0.0]
		for row: Array in goods[m]:
			for i in 3:
				sum[i] += row[i] / goods[m].size()
		print("minute %d: %d wars, unspent on average %.0f Steel, %.0f Manpower, %.0f Fuel" % [m, goods[m].size(), sum[0], sum[1], sum[2]])
	print("%s: %d of %d won" % [name, wins, count])
	quit()
