extends SceneTree
## Measures the messages of the enemy commander (Rival) in wars that the computer plays.
## godot --headless --path . --script tests/radio.gd -- <level> <first seed> <count> [ears] [words]
## The seeds are like in balance.gd. ears: the radio can always read her plans. words: prints each message.
## true = after "she looks", "she also wants" or "she attacks", a unit of hers shot at something on this island within 2 minutes.

const WITHIN := 120.0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var level := args[0] if args.size() > 0 else "normal"
	var first := int(args[1]) if args.size() > 1 else 1
	var count := int(args[2]) if args.size() > 2 else 4
	Rival.all_ears = "ears" in args
	var sum := {"weak": [0, 0, 0], "look": [0, 0, 0], "race": [0, 0, 0], "attack": [0, 0, 0]} # said, true within 2 minutes, true within 5
	var orders := 0
	var warned := []
	var starts := 0
	for k in range(first, first + count):
		var s := Sim.new(level, k * 77, true)
		var said: Array[Dictionary] = []
		var fights := [] ## the first shot of each attack on an island of the player: {isle, t}
		var last_shot := {}
		var kinds := {}
		var good := 0
		var phase := ""
		while s.over == null and s.t < 4500.0:
			s.step()
			if s.ticks() % 5 == 0 and Rival.ears(s):
				good += 1
			for e in s.events:
				if e.type == "say" and e.kind in [Rival.RADIO, Rival.SPEAKS]:
					e.isle = Rival._leader(s).goal
					said.append(e)
				elif e.type == "shot":
					var isle := _shot_at(s, e)
					if isle != "":
						if s.t - last_shot.get(isle, -999.0) > 60.0:
							fights.append({"isle": isle, "t": s.t})
						last_shot[isle] = s.t
			s.events.clear()
			var she := Rival._leader(s)
			if she.phase == "attack" and phase != "attack" and s.island(she.goal).owner == 0:
				orders += 1
			phase = she.phase
		for e in said:
			var what := _what(e)
			kinds[what] = kinds.get(what, 0) + 1
			if "words" in args:
				print("  %d:%02d  %s: %s" % [int(e.t) / 60, int(e.t) % 60, e.who, e.text])
			if sum.has(what):
				sum[what][0] += 1
				for i in 2:
					if fights.any(func(f: Dictionary) -> bool: return f.isle == e.isle and f.t >= e.t - 60.0 and f.t <= e.t + WITHIN * [1.0, 2.5][i]):
						sum[what][i + 1] += 1
		starts += fights.size()
		for f: Dictionary in fights: # the first message about this attack
			for e in said:
				if sum.has(_what(e)) and e.isle == f.isle and e.t <= f.t and e.t >= f.t - WITHIN:
					warned.append(f.t - e.t)
					break
		print("%s k %d %s %.1f min, hull %.2f / %.2f: %d messages %s, ears %d%%, %d attacks" % [level, k, "win" if s.over and s.over.win else "loss", s.t / 60.0, s.carrier(0).hp, s.carrier(1).hp, said.size(), kinds, good * 50.0 / s.t, fights.size()])
	warned.sort()
	print("%s: [said, true in 2 minutes, in 5] %s" % [level, sum])
	print("%s: she ordered %d attacks. %d times shots fell on an island of the player, %d with a warning before, median %.0f s: %s" % [
		level, orders, starts, warned.size(), warned[warned.size() / 2] if not warned.is_empty() else 0.0, warned.map(roundi)])
	quit()


static func _what(e: Dictionary) -> String:
	if e.kind == Rival.SPEAKS:
		return "speaks"
	if e.text.begins_with(Rival.WEAK):
		return "weak"
	for what: String in Rival.HEARD:
		if e.text.begins_with(Rival.HEARD[what].get_slice("{", 0)):
			return what
	return ""


## The island of the player that this shot of the enemy is about, or "".
static func _shot_at(s: Sim, e: Dictionary) -> String:
	var from: Ent = s.ent(e.get("from", 0))
	if from == null or from.side != 1 or from.flies or from.kind == "building" or from.type == "carrier":
		return ""
	var to: Ent = s.ent(e.get("to", 0))
	if to == null or to.side != 0 or to.type == "carrier":
		return ""
	for one in s.islands:
		if one.owner == 0 and (to.island == one.id if to.kind == "building" else one.dist_to(to) < one.r):
			return one.id
	return ""
